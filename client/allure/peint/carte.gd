extends Node
## Carte des hauteurs autour du joueur, un point par bloc, lue par l'eau, la prairie, le
## sol, les arbres et les fonds. Fabriquée en tâche de fond à partir de la seed et des
## blocs changés ; affichage seulement. Ses quatre canaux, et nulle part ailleurs :
##
##    | à terre                                   | dans l'eau (r négatif, g à -1 ou plus)
##  r | hauteur du sol montré au-dessus de la mer | la même, négative : la profondeur
##    | (terre remuée : à sec même sous la mer)   |
##  g | 0 à 1, densité de l'herbe ; SUR_MOTTE,    | 0 à -1, densité de l'herbier
##    | une motte d'herbe posée ; REMUE, la       |
##    | terre remuée                              |
##  b | 1 en forêt, 0 ailleurs                    | 0 à 1, densité des massifs ; négative
##    |                                           | en eau douce (DOUCE au plus : galets)
##  a | 1 sur une dune (oyats), 0 ailleurs        | distance au rivage, en blocs, négative
##
## Une densité négative dit donc deux choses : ni g ni b ne se lisent à la main. Ici :
## pre, foret, remue, noye, herbier, massif, douce (brin pour une motte) ; dans un shader :
## les mêmes, ca_… de carte.gdshaderinc (pe_motte pour une motte ; accord testé), après
## ca_net, car un shader lit entre les points. S'écrivent
## par `mer` sous l'eau, et par REMUE et SUR_MOTTE à terre.
signal refaite # la carte montrée est neuve

const COTE := 256
const PAS_LARGE := 8 # blocs par point de la carte du monde entier
const OYATS_LARGE := 7.0 # largeur du haut de plage que les oyats gagnent
const OYATS_SEC := 1.9 # hauteur au-dessus de la mer où le sable reste sec
const APLANI_MAX := 2 # blocs ôtés au sommet sans que l'herbe s'en aille
## Terre remuée : l'herbe d'à côté s'éclaircit et s'arrête où commence la lèvre d'un trou,
## qui recule sous elle, ou le pied d'une butte (densité négative : elle s'annule à un
## tiers de bloc de son milieu) ; jusque-là, elle suit ce que le sol montré descend ou
## monte (blocs, ramenés au milieu de la case remuée).
const REMUE := -2.0
const PENTE_TROU := 0.35
const PENTE_BUTTE := 0.45
## Une motte d'herbe posée garde ses brins, un bloc plus haut que ceux d'autour, et rien
## sur ses flancs : la carte n'a qu'un point par bloc, c'est herbe.gdshader qui coupe entre
## les deux (pe_motte ; au-delà de 1, ce n'est plus une densité).
const SUR_MOTTE := 5.0
const HAUT_MOTTE := 0.91
const MOTTES_LUES := 300 # dans une pente, celles dont on lit le vrai dessus (un tiers de ms chacune)
const AU_MUR := 0.25 # densité de l'herbe dans la case d'un mur
const MARAIS := 0.75 # densité des îlots d'herbe sur la boue
const RIVAGE_MAX := 60.0 # au-delà, c'est le large
const MARGE := 28.0 # avance du joueur avant une carte neuve
## Après un bloc changé : la case est retouchée tout de suite, la carte entière
## refaite DELAI secondes plus tard (jamais repoussée par les blocs suivants).
const DELAI := 0.25
const LOIN_DU_BATI := 2 # cases : rien ne pousse sous l'eau si près d'un ouvrage
const DOUCE := -0.02 # massifs en eau douce : au plus ceci, jamais 0 (les shaders la reconnaissent)
const LISIERE := -1.0 # densité : plus bas, c'est de la terre remuée, pas un herbier
const FOND := -0.5 # hauteur : plus haut, rien ne pousse sous l'eau
const FONDU := 0.8 # blocs : l'herbe s'éclaircit de part et d'autre de WS.VEIN_CLEARING

var world: World
var player: Node3D
var rochers: VeinField # rien ne pousse au pied des rochers des filons montrés
var texture := ImageTexture.new()
## Tout le monde, à grands pas : r hauteur au-dessus de la mer, g distance au
## rivage. La mer au loin garde ainsi ses nappes claires le long des côtes.
var texture_large := ImageTexture.new()
var _tache_large := -1
var coin := Vector2i(1 << 30, 0)
var _tache := -1
var _out := {}
var _out_large := {}
var _sale := false
var _attente := 0.0
var _image: Image # la carte montrée, à retoucher sur place
var _depuis: Array[Vector3i] = [] # blocs changés pendant qu'une carte se refait


func _ready() -> void:
	texture.set_image(Image.create(COTE, COTE, false, Image.FORMAT_RGBAH))
	var n := WS.WORLD_SIZE / PAS_LARGE
	var large := Image.create(n, n, false, Image.FORMAT_RGH)
	large.fill(Color(-9.0, RIVAGE_MAX, 0.0))
	texture_large.set_image(large)
	world.block_changed.connect(_on_block_changed)
	if rochers != null:
		rochers.rocks_changed.connect(_on_rocher)


## Un rocher est apparu ou s'est effacé : l'herbe s'écarte, ou revient. La carte
## qui se calcule (la première, à l'arrivée) est partie sans lui : à refaire aussi.
func _on_rocher(r: Dictionary) -> void:
	var p: Vector3i = r["pos"]
	var ou: Vector2i = _out["coin"] if _tache >= 0 else coin
	if not _sale and ou.x != 1 << 30 and Rect2i(ou, Vector2i.ONE * COTE).has_point(Vector2i(p.x, p.z)):
		_sale = true
		_attente = DELAI


func _on_block_changed(p: Vector3i, _id: int) -> void:
	var x := p.x - coin.x
	var z := p.z - coin.y
	if coin.x == 1 << 30 or x < 0 or z < 0 or x >= COTE or z >= COTE:
		return # hors de la carte : rien à y changer
	if not _sale:
		_sale = true
		_attente = DELAI
	if _tache >= 0:
		_depuis.append(p)
	if _retoucher(p):
		texture.update(_image)


## Tout de suite, sans attendre la carte refaite : plus un brin là où le dessus
## du sol vient d'être creusé ou couvert (jamais d'herbe en l'air). Vrai si une
## case a changé.
func _retoucher(p: Vector3i) -> bool:
	var x := p.x - coin.x
	var z := p.z - coin.y
	if _image == null or x < 0 or z < 0 or x >= COTE or z >= COTE:
		return false
	var c := _image.get_pixel(x, z)
	if herbier(c) > 0.0 or massif(c) > 0.0:
		if absf(float(p.y) - WS.SEA_LEVEL - c.r) > 2.6:
			return false
		for dz in range(-1, 2): # sous l'eau, tout autour du bloc
			for dx in range(-1, 2):
				if x + dx >= 0 and z + dz >= 0 and x + dx < COTE and z + dz < COTE:
					var v := _image.get_pixel(x + dx, z + dz)
					if v.r < FOND and not remue(v):
						_image.set_pixel(x + dx, z + dz, mer(v.r, Vector2.ZERO, v.a))
		return true
	if c.g <= 0.0 or absf(float(p.y) - WS.SEA_LEVEL - c.r) > 1.6:
		return false # rien n'y pousse, ou le bloc est loin du dessus
	var pente := 0.0
	var dense := REMUE
	if world.get_block(p) == Blocks.AIR:
		pente = -PENTE_TROU
	elif ShownGround.is_relief(world.get_block(p)):
		pente = PENTE_BUTTE
		if world.get_block(p) == Blocks.GRASS:
			var y := world.shown_floor(p.x + 0.5, p.z + 0.5, p.y + 1.6)
			pente = HAUT_MOTTE if is_nan(y) else y - WS.SEA_LEVEL - c.r
			dense = SUR_MOTTE
	_image.set_pixel(x, z, Color(c.r + pente, dense, c.b, c.a))
	return true


func prete() -> bool:
	return coin.x != 1 << 30 and _tache < 0 and _tache_large == -2


func _process(delta: float) -> void:
	if _tache >= 0:
		if WorkerThreadPool.is_task_completed(_tache):
			WorkerThreadPool.wait_for_task_completion(_tache)
			_tache = -1
			_image = _out["image"]
			coin = _out["coin"]
			for p in _depuis: # changés depuis le départ de la tâche
				_retoucher(p)
			_depuis.clear()
			texture.set_image(_image)
			RenderingServer.global_shader_parameter_set("peint_carte", Vector4(coin.x, coin.y, COTE, 1.0))
			refaite.emit()
		return
	if player == null or not is_instance_valid(player):
		return
	if _tache_large == -1 and coin.x != 1 << 30: # une fois, après la première carte
		var sl := world.shape
		var ol := _out_large
		_tache_large = WorkerThreadPool.add_task(func() -> void: _peindre_large(sl, ol))
	elif _tache_large >= 0 and WorkerThreadPool.is_task_completed(_tache_large):
		WorkerThreadPool.wait_for_task_completion(_tache_large)
		_tache_large = -2
		texture_large.set_image(_out_large["image"])
		_out_large.clear()
	_attente -= delta
	var c := Vector2(player.global_position.x, player.global_position.z)
	var loin := c.distance_to(Vector2(coin) + Vector2.ONE * COTE * 0.5) > MARGE
	if loin or (_sale and _attente <= 0.0):
		_sale = false
		var o := Vector2i(c) / 8 * 8 - Vector2i.ONE * (COTE / 2)
		var out := {"coin": o}
		_out = out
		var s := world.shape
		var e := world.edits
		var pres: Array[Dictionary] = []
		if rochers != null:
			pres = rochers.rocks_near(Rect2i(o, Vector2i.ONE * COTE))
		_tache = WorkerThreadPool.add_task(func() -> void: _peindre(s, e, o, out, pres))


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
	if _tache_large >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache_large)
		_tache_large = -2


static func _peindre_large(s: WorldShape, out: Dictionary) -> void:
	var n := WS.WORLD_SIZE / PAS_LARGE
	var h := PackedFloat32Array()
	var rive := PackedFloat32Array()
	h.resize(n * n)
	rive.resize(n * n)
	for z in n:
		for x in n:
			var c := s.column((x * 2 + 1) * PAS_LARGE / 2, (z * 2 + 1) * PAS_LARGE / 2)
			h[z * n + x] = c.x - WS.SEA_LEVEL
			rive[z * n + x] = 0.0 if c.x >= WS.SEA_LEVEL else RIVAGE_MAX / PAS_LARGE
	_distances(rive, n)
	var data := PackedFloat32Array()
	data.resize(n * n * 2)
	for i in n * n:
		data[i * 2] = h[i]
		# Le rivage passe entre les deux points, pas sur le dernier point de terre.
		data[i * 2 + 1] = maxf(rive[i] - 0.5, 0.0) * PAS_LARGE
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGF, data.to_byte_array())
	img.convert(Image.FORMAT_RGH)
	out["image"] = img


## `filons` : leurs rochers montrés autour (VeinField.rocks_near) ; l'herbe s'en
## écarte, à fondu doux, pour que la veine se voie.
static func _peindre(s: WorldShape, e: ChunkEdits, o: Vector2i, out: Dictionary, filons: Array[Dictionary] = []) -> void:
	var n := COTE + 1
	var v := PackedFloat32Array()
	var cols: Array[Vector3i] = []
	v.resize(n * n)
	cols.resize(n * n)
	var i := 0
	for z in n:
		for x in n:
			var c := s.column_f(o.x + x - 1, o.y + z - 1)
			v[i] = c.x + c.w
			cols[i] = Vector3i(int(c.x), int(c.y), int(c.z))
			i += 1
	# Ce qui est bâti chasse l'herbe alentour.
	var bati := {}
	var murs := {} # colonnes bâties plus haut qu'un brin
	var nues := {} # colonnes creusées, dont le dessus est de la terre
	var buttes := {} # colonnes où du sol est posé : densité de l'herbe dessus
	var ed := e.collect_columns(o, o + Vector2i(COTE, COTE))
	var changees := {} # colonnes modifiées
	for p: Vector3i in ed:
		changees[Vector2i(p.x, p.z)] = true
	for co: Vector2i in changees:
		var k := (co.y - o.y + 1) * n + co.x - o.x + 1
		if k < 0 or k >= cols.size():
			continue
		var h := cols[k].x
		var ote := creuse(ed, co, h)
		# Un autre dessus que le sol d'origine : planches, pierres, dalle...
		# Creusé, le sol montre sa terre nue : rien n'y pousse.
		var dessus: int = ed.get(Vector3i(co.x, h - 1 - ote, co.y), Blocks.GRASS if ote == 0 else Blocks.DIRT)
		if ote > APLANI_MAX or ote > 0 and dessus != Blocks.GRASS:
			bati[co] = true
			if ShownGround.is_relief(dessus):
				nues[co] = true
		if ote > 0 and ote <= APLANI_MAX and (dessus == Blocks.GRASS or h - ote <= WS.SEA_LEVEL):
			v[k] -= float(ote) # le sol est descendu : l'herbe, ou l'eau, le suit
		elif dessus != Blocks.AIR and dessus != Blocks.GRASS:
			bati[co] = true
		for y in range(h, h + 4):
			if ed.get(Vector3i(co.x, y, co.y), Blocks.AIR) != Blocks.AIR:
				bati[co] = true
				if y >= h + 1:
					murs[co] = true
					nues.erase(co)
		var pose: int = ed.get(Vector3i(co.x, h, co.y), Blocks.AIR)
		if ote == 0 and ShownGround.is_relief(pose):
			buttes[co] = SUR_MOTTE if pose == Blocks.GRASS and not murs.has(co) else REMUE
	# Dans une pente, la case creusée ne porte plus le pré d'en bas : elle n'y monte plus.
	var tenu := v.duplicate()
	for co: Vector2i in nues:
		var k := (co.y - o.y + 1) * n + co.x - o.x + 1
		if k >= n and k < n * n - n:
			var bas := minf(minf(v[k - 1], v[k + 1]), minf(v[k - n], v[k + n]))
			tenu[k] = minf(v[k], maxf(maxf(bas, v[k] - APLANI_MAX), WS.SEA_LEVEL + 1.0))
	var pres := PackedFloat32Array() # distance à l'herbe
	var rive := PackedFloat32Array() # distance à la terre
	pres.resize(n * n)
	rive.resize(n * n)
	for k in n * n:
		pres[k] = 0.0 if cols[k].z == Blocks.GRASS else 99.0
		rive[k] = 0.0 if v[k] - 0.5 > WS.SEA_LEVEL else RIVAGE_MAX
	_distances(pres, n)
	_distances(rive, n)
	var nappes := FastNoiseLite.new()
	nappes.seed = 41
	nappes.frequency = 0.13
	nappes.fractal_octaves = 2
	var fonds := bruits(s)
	var jardins := {}
	var pres_du_bati := _alentours(bati)
	var data := PackedFloat32Array()
	data.resize(COTE * COTE * 4)
	var lues := 0 # mottes
	var j := 0
	for z in COTE:
		for x in COTE:
			# Pixel : centre de la case (o + x). Les coins montrés sont les moyennes
			# de quatre colonnes ; au centre, la moyenne des quatre coins.
			var a := (z + 1) * n + x + 1
			var hx := v[a]
			if x < COTE - 1 and z < COTE - 1:
				hx = (tenu[a] * 4.0 + (tenu[a - 1] + tenu[a + 1] + tenu[a - n] + tenu[a + n]) * 2.0
					+ tenu[a - n - 1] + tenu[a - n + 1] + tenu[a + n - 1] + tenu[a + n + 1]) / 16.0
			var c := cols[a]
			var dense := 0.0
			var p := Vector2i(o.x + x, o.y + z)
			var bosse := 0.0
			if c.z == Blocks.GRASS or c.z == Blocks.CLAY:
				dense = 1.0 if c.z == Blocks.GRASS else 0.35
				if x < COTE - 1 and z < COTE - 1:
					var pente := maxf(absf(v[a + 1] - v[a - 1]), absf(v[a + n] - v[a - n])) * 0.5
					dense *= 1.0 - smoothstep(0.90, 1.35, pente)
				if not bati.is_empty():
					if buttes.has(p):
						dense = buttes[p]
						bosse = HAUT_MOTTE if dense > 0.0 else PENTE_BUTTE
						if dense > 0.0 and lues < MOTTES_LUES and _penche(v, a, n):
							# Dans une pente, son dessus n'est pas à un bloc du pré.
							var y := ShownGround.floor_at(s, e, p.x + 0.5, p.y + 0.5, c.x + 1.6)
							bosse = HAUT_MOTTE if is_nan(y) else y - hx + 0.5
							lues += 1
					elif nues.has(p):
						dense = REMUE
						bosse = -PENTE_TROU
					elif bati.has(p):
						# Au pied d'un mur, quelques brins montent jusqu'aux planches ; plus
						# serrés, ils perceraient le plancher.
						dense *= AU_MUR if murs.has(p) and _au_bord(bati, p) else 0.0
					else:
						for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
							if bati.has(p + d) and not nues.has(p + d) and not buttes.has(p + d):
								dense *= 0.80
								break
			elif c.z == Blocks.MUD and not bati.has(p) and hx - WS.SEA_LEVEL > 0.6:
				# Marais : des îlots de laîches, la boue nue entre eux.
				dense = MARAIS * smoothstep(-0.10, 0.22, nappes.get_noise_2d(p.x * 0.8, p.y * 0.8))
			elif nues.has(p):
				dense = REMUE # le pré d'à côté s'arrête là aussi
			var dune := -rive[a]
			if c.z == Blocks.SAND and hx - WS.SEA_LEVEL > OYATS_SEC and not bati.has(p):
				# Oyats : par bouquets, de plus en plus serrés vers la prairie.
				dune = 1.0
				var d := pres[a]
				dense = smoothstep(0.02, 0.34, nappes.get_noise_2d(p.x, p.y) + 0.42 * (1.0 - d / OYATS_LARGE) - 0.10) * float(d <= OYATS_LARGE)
			var haut := hx - 0.5 - WS.SEA_LEVEL
			var k := Color(haut + bosse, dense, 1.0 if c.y == Biomes.FOREST else 0.0, dune)
			if c.x < WS.SEA_LEVEL:
				k = mer(haut, Vector2.ZERO, dune)
				if x < COTE - 1 and z < COTE - 1 and not pres_du_bati.has(p):
					var pente := maxf(absf(v[a + 1] - v[a - 1]), absf(v[a + n] - v[a - n])) * 0.5
					var ici := jardin(fonds, p, c, -haut, pente)
					k = mer(haut, ici, dune)
					if ici != Vector2.ZERO:
						var carre := Vector2i(floori(p.x / 16.0), floori(p.y / 16.0))
						jardins[carre] = (jardins.get(carre, Vector3.ZERO) as Vector3).max(Vector3(ici.x, absf(ici.y), float(ici.y < 0.0)))
			data[j] = k.r
			data[j + 1] = k.g
			data[j + 2] = k.b
			data[j + 3] = k.a
			j += 4
	var r := ceili(VeinRocks.BODY[0].x + WS.VEIN_CLEARING + FONDU)
	for rocher in filons:
		var m: Vector3i = rocher["pos"]
		for z in range(maxi(m.z - o.y - r, 0), mini(m.z - o.y + r + 1, COTE)):
			for x in range(maxi(m.x - o.x - r, 0), mini(m.x - o.x + r + 1, COTE)):
				var ecart := VeinRocks.gap(rocher, Vector2(o.x + x + 0.5, o.y + z + 0.5))
				var g := (z * COTE + x) * 4 + 1
				if data[g] > 0.0: # REMUE reste REMUE
					data[g] *= smoothstep(WS.VEIN_CLEARING - FONDU, WS.VEIN_CLEARING + FONDU, ecart)
	var img := Image.create_from_data(COTE, COTE, false, Image.FORMAT_RGBAF, data.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	out["image"] = img
	out["jardins"] = jardins


# --- Lire et écrire un point -----------------------------------------------------

## Densité de l'herbe à terre, 0 à 1.
static func pre(k: Color) -> float:
	return clampf(k.g, 0.0, 1.0)


static func foret(k: Color) -> float:
	return clampf(k.b, 0.0, 1.0) if k.r > -0.05 else 0.0


## Vrai là où l'on a creusé ou posé.
static func remue(k: Color) -> bool:
	return k.g < LISIERE - 0.01


## Vrai dans l'eau ; faux à terre, et dans un trou à sec plus bas que la mer.
static func noye(k: Color) -> bool:
	return k.r <= -0.05 and not remue(k)


## Densité de l'herbier, 0 à 1.
static func herbier(k: Color) -> float:
	return clampf(-k.g, 0.0, 1.0) * _au_fond(k)


## Densité des massifs, 0 à 1 (en eau douce, des galets).
static func massif(k: Color) -> float:
	return clampf(absf(k.b), 0.0, 1.0) * _au_fond(k)


static func douce(k: Color) -> bool:
	return k.b <= -0.01 and k.r <= -0.05


## Ce qu'il faut d'eau pour qu'on y pousse, en douceur : au rivage, un shader lit la carte
## entre deux points, l'un à terre et l'autre dans l'eau.
static func _au_fond(k: Color) -> float:
	return 0.0 if remue(k) else 1.0 - smoothstep(FOND - 0.3, FOND, k.r)


## Un point du fond : `pousse`, ce que dit `jardin`.
static func mer(hauteur: float, pousse: Vector2, rivage: float) -> Color:
	return Color(hauteur, -pousse.x, pousse.y, rivage)


# --- Sous la mer -----------------------------------------------------------------

## Les bruits des jardins : où pousse l'herbier, où sont les massifs.
static func bruits(s: WorldShape) -> Array[FastNoiseLite]:
	var out: Array[FastNoiseLite] = []
	for k in 2:
		var f := FastNoiseLite.new()
		f.seed = WorldShape.derive_seed(s.world_seed, WS.SEABED_SALT) + k
		f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		f.frequency = [0.045, 0.060][k]
		f.fractal_octaves = 2
		out.append(f)
	return out


## Ce qui pousse au fond de la colonne `p` (WorldShape.column `c`), `prof` blocs sous la
## mer : densité de l'herbier, puis des massifs (coraux, éponges, galets ; négative en
## eau douce, où il n'y a que des galets). Des jardins et du sable nu : fonction pure de
## la seed et des coordonnées.
static func jardin(f: Array[FastNoiseLite], p: Vector2i, c: Vector3i, prof: float, pente: float) -> Vector2:
	var plat := 1.0 - smoothstep(1.0, 1.9, pente)
	if plat <= 0.0 or prof < 0.7 or prof > 22.0:
		return Vector2.ZERO
	var n := f[0].get_noise_2d(p.x, p.y)
	if c.y != Biomes.OCEAN and c.y != Biomes.BEACH: # mare ou étang : l'eau dort, l'herbe est rare
		return Vector2(smoothstep(-0.05, 0.35, n) * smoothstep(0.7, 1.4, prof) * 0.55 * plat, minf(-0.7 * smoothstep(0.05, 0.35, -n) * plat, DOUCE))
	var herbe := smoothstep(0.02, 0.26, n) * smoothstep(1.5, 2.6, prof) * (1.0 - smoothstep(9.0, 14.0, prof)) * plat
	var massif := smoothstep(0.06, 0.32, f[1].get_noise_2d(p.x, p.y)) * smoothstep(2.0, 3.4, prof) * (1.0 - smoothstep(14.0, 22.0, prof))
	return Vector2(herbe, massif * plat)


## Les cases à LOIN_DU_BATI ou moins d'un ouvrage ou d'un trou.
static func _alentours(bati: Dictionary) -> Dictionary:
	var out := {}
	for p: Vector2i in bati:
		for dz in range(-LOIN_DU_BATI, LOIN_DU_BATI + 1):
			for dx in range(-LOIN_DU_BATI, LOIN_DU_BATI + 1):
				out[p + Vector2i(dx, dz)] = true
	return out


## Ce que l'herbe lit d'un point `c` de la carte : (densité, hauteur), comme pe_motte
## (motte.gdshaderinc). Pour les essais.
static func brin(c: Color) -> Vector2:
	if c.g <= 1.0:
		return Vector2(c.g, c.r)
	var m := clampf((c.g - 1.0) / (SUR_MOTTE - 1.0), 0.0, 1.0)
	var dessus := 1.0 if m >= 0.5 else 0.0
	return Vector2(-1.0 if m > 0.20 and m < 0.68 else lerpf(1.0, 0.9, dessus), c.r + (dessus - m) * HAUT_MOTTE - dessus * (1.0 - m) * 0.4)


## Blocs ôtés à la colonne `co` depuis son dessus (hauteur `h`), sans en sauter
## un : une galerie qui passe dessous laisse le pré intact.
static func creuse(ed: Dictionary, co: Vector2i, h: int) -> int:
	var n := 0
	while n <= APLANI_MAX and ed.get(Vector3i(co.x, h - 1 - n, co.y), -1) == Blocks.AIR:
		n += 1
	return n


## Vrai si le sol d'origine penche autour du point `a` de la grille `v`, large de `n`.
static func _penche(v: PackedFloat32Array, a: int, n: int) -> bool:
	for k: int in [a - 1, a + 1, a - n, a + n]:
		if k >= 0 and k < v.size() and absf(v[k] - v[a]) > 0.3:
			return true
	return false


static func _au_bord(bati: Dictionary, p: Vector2i) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not bati.has(p + d):
			return true
	return false


## Étend des distances en blocs (0 : la source) à toute la carte, en deux
## passes ; approchées, assez pour des nappes et des lignes au pinceau.
static func _distances(d: PackedFloat32Array, n: int) -> void:
	for z in range(1, n):
		for x in range(1, n - 1):
			var i := z * n + x
			d[i] = minf(d[i], minf(minf(d[i - 1], d[i - n]) + 0.96, minf(d[i - n - 1], d[i - n + 1]) + 1.36))
	for z in range(n - 2, -1, -1):
		for x in range(n - 2, 0, -1):
			var i := z * n + x
			d[i] = minf(d[i], minf(minf(d[i + 1], d[i + n]) + 0.96, minf(d[i + n + 1], d[i + n - 1]) + 1.36))
