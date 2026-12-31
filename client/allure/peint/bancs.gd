extends MultiMeshInstance3D
## Petits bancs de poissons : des argentins au large, des dorés et des rayés dans chaque
## jardin (carte.gd : jardin). Toujours aux mêmes endroits d'un même monde (fonction pure de
## la seed et des coordonnées), et à la même place au même instant chez tous (horloge) ;
## dessinés d'un seul geste, poisson.gdshader les fait nager. Du décor, comme les lucioles :
## ni bêtes du serveur, ni dans le monde, ni dans la sauvegarde ; rien à prendre, rien à
## chasser. Qui reste immobile les voit venir ; qui se presse les écarte, et ils se
## referment derrière.

enum Sorte { ARGENTIN, DORE, RAYE }

const Carte := preload("res://client/allure/peint/carte.gd")
const CASE := 22 # un banc de chaque sorte de lieu, au plus, par carré de ce côté (blocs)
const PART := 74 # pour cent des carrés du large qui ont le leur
const FOND_MIN := 2.6 # blocs d'eau
const LARGE := 7.0 # … et là où vont les argentins
const PAS := 3.0 # déplacement du joueur avant de recompter les bancs
const MARGE := 10.5 # au-delà de la portée : la plus grande boucle, et PAS
const MAX := 460 # poissons posés
const GENS := 4
## La tortue-île les écarte de tout son corps : son milieu sous l'eau, et un rayon (blocs).
const TORTUE := Vector2(-1.5, 10.5)
const PAR_IMAGE := 4 # carrés nouveaux comptés par image : moins d'une milliseconde
## Par sorte : poissons, ampleur de la boucle, vitesse, taille, écart à plat, écart en hauteur,
## longueur du banc (blocs).
const BANCS := {
	Sorte.ARGENTIN: [26, 3.0, 1.15, 0.52, 1.20, 0.55, 2.0],
	Sorte.DORE: [12, 2.1, 0.62, 0.56, 0.95, 0.42, 1.2],
	Sorte.RAYE: [8, 1.7, 0.44, 0.60, 0.80, 0.34, 0.9],
}
const MOINS := 5 # poissons d'un banc, même en « basse »
## Rayon de fuite (blocs) : immobile depuis CALME s, à la nage, en plongée ou en pleine nage.
const FUITE := Vector3(0.6, 1.5, 3.0)
const CALME := 3.0
const NAGE := 2.8 # blocs/s : au-delà, on se presse (la nage ordinaire en fait 2,7)
const VITE := 3.0
const RETARD := 0.25 # s : le temps de prendre peur, et celui de se refermer
const RASSURES := 1.4
const SAUT := 6.0 # s de retard : au-delà, l'horloge ne se rattrape pas, elle se remet
const CORPS := Vector2(0.15, 1.65) # du pied à la tête, depuis les pieds
## Un tour de boucle a dix périodes (poisson.gdshader, boucle) : une vitesse d'angle est un
## nombre entier de fois ce pas, et le pli de l'horloge tombe juste.
const PAS_ANGLE := TAU * 10.0 / WS.FISH_CYCLE
const COTE_A_COTE := deg_to_rad(20.0) # ce qu'un poisson s'écarte du cap de son banc

var jeu: Node
var portee := 34.0
var part := 1.0
var matiere: ShaderMaterial
var fonds: Node3D # les herbiers, que les nageurs écartent aussi
var suivent: Array[ShaderMaterial] = []
var _ici := Vector2(INF, INF)
var _avant := {} # qui -> [place, vitesse lissée, depuis quand immobile, rayon]
var _heure := NAN
var _la := 1.0 # 0 : effacés
var _cases := {} # Vector2i -> Array[Dictionary] : les bancs des carrés d'alentour
var _bruits: Array[FastNoiseLite] = []


func _ready() -> void:
	material_override = matiere
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-WS.WORLD_SIZE, 0, -WS.WORLD_SIZE), Vector3(WS.WORLD_SIZE * 3, 200, WS.WORLD_SIZE * 3))
	matiere.set_shader_parameter("portee", portee)
	_bruits = Carte.bruits(jeu.world.shape)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = poisson()
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	visible = false
	jeu.world.block_changed.connect(func(p: Vector3i, _id: int) -> void:
		if visible and p.y < WS.SEA_LEVEL:
			_ici = Vector2(INF, INF))


func _process(delta: float) -> void:
	if jeu == null or not is_instance_valid(jeu) or jeu.local_player == null or not is_instance_valid(jeu.local_player):
		return
	var p: Vector3 = jeu.local_player.global_position
	var a := Vector2(p.x, p.z)
	if (not is_finite(_ici.x) or a.distance_to(_ici) > PAS) and _compter(a):
		_ici = a
		_placer()
	if visible:
		_a_l_heure(delta)
	else:
		_heure = NAN
	if visible or (fonds != null and not fonds.vide()):
		_nageurs(delta)


## Une nuit passée en dormant avance l'heure de bien plus qu'on ne peut rattraper : les
## bancs s'effacent, et reparaissent là où tous les voient. L'heure arrêtée (une image que
## l'on prend) n'y fait rien : ils nagent.
func _a_l_heure(delta: float) -> void:
	var loin: bool = jeu.sky.running and not is_nan(_heure) and absf(retard(_heure, jeu.sky.time)) > SAUT
	_la = move_toward(_la, 0.0 if loin else 1.0, delta * 2.0)
	_heure = a_l_heure(NAN if loin and _la == 0.0 else _heure, jeu.sky.time, delta)
	matiere.set_shader_parameter("heure", _heure)
	matiere.set_shader_parameter("la", _la)


## Les bancs des carrés autour de `ici`, quelques carrés nouveaux par image. Vrai quand
## tous sont comptés.
func _compter(ici: Vector2) -> bool:
	var c := Vector2i(floori(ici.x / CASE), floori(ici.y / CASE))
	var r := ceili((portee + MARGE) / CASE)
	var reste := PAR_IMAGE
	for z in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var k := Vector2i(x, z)
			if _cases.has(k):
				continue
			if reste == 0:
				return false
			reste -= 1
			_cases[k] = bancs_de(jeu.world.shape, _bruits, k)
	for k: Vector2i in _cases.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > r + 2:
			_cases.erase(k)
	return true


## L'heure des poissons (s), d'après celle du monde (jours), repliée à WS.FISH_CYCLE.
static func horloge(world_time: float) -> float:
	return fposmod(world_time * WS.DAY_LENGTH, WS.FISH_CYCLE)


## Ce que l'horloge `now` a de retard (s) sur celle du monde, par le plus court.
static func retard(now: float, world_time: float) -> float:
	return wrapf(horloge(world_time) - now, -WS.FISH_CYCLE / 2.0, WS.FISH_CYCLE / 2.0)


## L'horloge que l'on montre : tout de suite la bonne quand on arrive (`now` : NAN), puis
## elle rattrape celle du monde sans jamais presser les bancs de plus d'un cinquième.
static func a_l_heure(now: float, world_time: float, delta: float) -> float:
	if is_nan(now):
		return horloge(world_time)
	now += delta
	return fposmod(now + clampf(retard(now, world_time), -WS.SWELL_CATCHUP * delta, WS.SWELL_CATCHUP * delta), WS.FISH_CYCLE)


## Rayon de fuite de qui va à `vitesse` (blocs/s), immobile depuis `calme` secondes.
static func fuite(vitesse: float, calme: float) -> float:
	if vitesse < 0.3:
		return lerpf(FUITE.y, FUITE.x, clampf(calme / CALME, 0.0, 1.0))
	return lerpf(FUITE.y, FUITE.z, smoothstep(NAGE, VITE, vitesse))


## Ceux qui sont dans l'eau : les poissons s'en écartent, de tout leur corps. La tortue-île
## d'abord, si elle est là.
func _nageurs(delta: float) -> void:
	var gens: Array[Node3D] = [jeu.local_player]
	for id: int in jeu.remote_players:
		gens.append(jeu.remote_players[id])
	var ici: Vector3 = jeu.local_player.global_position
	gens = gens.filter(func(n: Node3D) -> bool: return n.global_position.y < WS.SEA_LEVEL and n.global_position.distance_to(ici) < portee)
	gens.sort_custom(func(x: Node3D, y: Node3D) -> bool: return x.global_position.distance_squared_to(ici) < y.global_position.distance_squared_to(ici))
	var l := PackedVector4Array()
	var suite := {}
	var ile: Node3D = jeu.great_field.turtle if jeu.get("great_field") != null else null
	if ile != null:
		var la: Vector3 = ile.moment.place.origin
		if la.distance_to(ici) < portee + TORTUE.y:
			l.append(Vector4(la.x, la.y + TORTUE.x, la.z, TORTUE.y))
	for n: Node3D in gens.slice(0, GENS - l.size()):
		var c := n.global_position
		var e: Array = _avant.get(n, [c, 0.0, 0.0, FUITE.y])
		var vite := minf((c - (e[0] as Vector3)).length() / maxf(delta, 0.001), VITE * 1.5)
		vite = lerpf(e[1], vite, 1.0 - exp(-delta / RETARD))
		var calme: float = e[2] + delta if vite < 0.3 else 0.0
		var veut := fuite(vite, calme)
		var rayon: float = lerpf(e[3], veut, 1.0 - exp(-delta / (RETARD if veut > e[3] else RASSURES)))
		suite[n] = [c, vite, calme, rayon]
		l.append(Vector4(c.x, c.y + CORPS.x, c.z, rayon))
	_avant = suite # qui est sorti de l'eau, ou parti, ne se garde pas
	l.resize(GENS)
	matiere.set_shader_parameter("nageurs", l)
	for m in suivent:
		m.set_shader_parameter("nageurs", l)


func _placer() -> void:
	var n := 0
	for b: Dictionary in _a_portee(_cases.values(), jeu.world.edits, _ici, portee + MARGE):
		var nombre := combien(b, part)
		if n + nombre > MAX:
			break # jamais un banc coupé ; les plus proches d'abord
		for i in nombre:
			var h := WorldFeatures.hash2(b["tirage"], i, 3)
			multimesh.set_instance_transform(n, _instance(b, h))
			multimesh.set_instance_custom_data(n, Color(float(i) / nombre, float((h >> 24) & 0x7F) / 127.0, b["sorte"], b["phase"]))
			n += 1
	multimesh.visible_instance_count = n
	visible = n > 0


## Ce que le shader lit d'un poisson du banc `b`, tiré par `h` : [0] ampleur, vitesse
## d'angle, taille ; [1] son écart ; [2] son retard (rad de boucle, au plus) ; [3] le milieu.
static func _instance(b: Dictionary, h: int) -> Transform3D:
	var d: Array = BANCS[b["sorte"]]
	var g := Vector3(float(h & 0xFF), float((h >> 8) & 0xFF), float((h >> 16) & 0xFF)) / 127.5 - Vector3.ONE
	return Transform3D(Basis(Vector3(b["ampleur"], tour(b), float(d[3]) * float(b["taille"])),
		Vector3(g.x * d[4], g.y * d[5], g.z * d[4]), Vector3(float(d[6]) / float(b["ampleur"]), 0.0, 0.0)), b["milieu"])


## Vitesse d'angle du banc `b` (rad/s) sur sa boucle, d'un côté ou de l'autre.
static func tour(b: Dictionary) -> float:
	return maxf(roundf(float(BANCS[b["sorte"]][2]) / float(b["ampleur"]) / PAS_ANGLE), 1.0) * PAS_ANGLE * (1.0 if int(b["tirage"]) & 0x400 else -1.0)


## La boucle d'un banc, et le sens où il va : comme dans poisson.gdshader (testé, et relu
## par tools/vues_eau.gd).
static func boucle(u: float, ph: float) -> Vector3:
	return Vector3(sin(u) + 0.22 * sin(2.1 * u + ph) + 0.45 * sin(0.3 * u + 2.0 * ph), 0.13 * sin(1.7 * u + 2.0 * ph),
		cos(u) + 0.20 * sin(1.6 * u - ph) + 0.45 * cos(0.4 * u + 3.0 * ph))


static func allant(u: float, ph: float) -> Vector3:
	return Vector3(cos(u) + 0.462 * cos(2.1 * u + ph) + 0.135 * cos(0.3 * u + 2.0 * ph), 0.221 * cos(1.7 * u + 2.0 * ph),
		-sin(u) + 0.32 * cos(1.6 * u - ph) - 0.18 * sin(0.4 * u + 3.0 * ph))


## Où est le poisson `i` sur `nombre` du banc `b` à l'heure `t` (s), et le cap qu'il a :
## [place, cap]. Sans nageur ni sol : ce que tous voient pareil. `i` : -1, le milieu du banc.
static func place(b: Dictionary, i: int, nombre: int, t: float) -> Array:
	var h := WorldFeatures.hash2(b["tirage"], maxi(i, 0), 3)
	var m := _instance(b, h)
	var ph := float(b["phase"])
	var y := float((h >> 24) & 0x7F) / 127.0
	var u := t * m.basis.x.y + ph * TAU
	var retard := 0.0 if i < 0 else (float(i) / nombre - 0.5) * m.basis.z.x
	var sens := signf(m.basis.x.y)
	var f := allant(u, ph * 17.0) * sens
	var g := allant(u - retard * sens, ph * 17.0) * sens
	var a := clampf(Vector2(f.x, f.z).angle_to(Vector2(g.x, g.z)), -COTE_A_COTE, COTE_A_COTE)
	var ecart := Vector3.ZERO
	if i >= 0:
		ecart = m.basis.y * (1.0 + 0.22 * sin(t * _onde(2406) + y * 21.0)) \
			+ Vector3(sin(t * _onde(3094) + y * 40.0), sin(t * _onde(3781) + y * 31.0), cos(t * _onde(2750) + y * 27.0)) * 0.12
	return [m.origin + boucle(u - retard * sens, ph * 17.0) * m.basis.x.x + ecart, Vector2(f.x, f.z).normalized().rotated(a)]


## Vitesse d'angle (rad/s) de qui fait `n` tours par WS.FISH_CYCLE.
static func _onde(n: int) -> float:
	return TAU * n / WS.FISH_CYCLE


## Les poissons du banc `b`, au réglage `part`.
static func combien(b: Dictionary, part_: float) -> int:
	return maxi(roundi(float(BANCS[b["sorte"]][0]) * part_ * float(b["part"])), MOINS)


## Les bancs à moins de `loin` blocs de `ici` (x, z), le plus proche d'abord.
static func autour(shape: WorldShape, edits: ChunkEdits, ici: Vector2, loin: float) -> Array[Dictionary]:
	var f := Carte.bruits(shape)
	var tous := []
	var c := Vector2i(floori(ici.x / CASE), floori(ici.y / CASE))
	var r := ceili(loin / CASE)
	for z in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			tous.append(bancs_de(shape, f, Vector2i(x, z)))
	return _a_portee(tous, edits, ici, loin)


## Parmi les bancs `tous` (par carré), ceux à portée, loin de ce qu'on a bâti dans l'eau.
static func _a_portee(tous: Array, edits: ChunkEdits, ici: Vector2, loin: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for case: Array in tous:
		for b: Dictionary in case:
			if Vector2(b["milieu"].x, b["milieu"].z).distance_to(ici) > loin:
				continue
			var q := Vector2i(floori(b["milieu"].x), floori(b["milieu"].z))
			var bati := false
			for p: Vector3i in edits.collect_columns(q - Vector2i(3, 3), q + Vector2i(4, 4)):
				bati = bati or p.y < WS.SEA_LEVEL
			if not bati:
				out.append(b)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2(a["milieu"].x, a["milieu"].z).distance_squared_to(ici) < Vector2(b["milieu"].x, b["milieu"].z).distance_squared_to(ici))
	return out


## Les bancs du carré `k` : celui de son jardin, celui de son large.
static func bancs_de(shape: WorldShape, f: Array[FastNoiseLite], k: Vector2i) -> Array:
	return [du_jardin(shape, f, k), du_large(shape, k)].filter(func(b: Dictionary) -> bool: return not b.is_empty())


## Ce que le carré `k` tire de la seed ; `de` : le large (0) ou le jardin (1).
static func _tirage(shape: WorldShape, k: Vector2i, de: int) -> int:
	return WorldFeatures.hash2(WorldShape.derive_seed(shape.world_seed, WS.FISH_SALT) + de, k.x, k.y)


## Le banc d'argentins du carré `k`, ou rien : jamais là où l'eau manque.
static func du_large(shape: WorldShape, k: Vector2i) -> Dictionary:
	var h := _tirage(shape, k, 0)
	if h % 100 >= PART:
		return {}
	var p := (Vector2(k) + Vector2(0.2 + 0.6 * float((h >> 8) & 0xFF) / 255.0, 0.2 + 0.6 * float((h >> 16) & 0xFF) / 255.0)) * CASE
	var moins := _eau_autour(shape, Vector2i(p.floor()))
	return {} if moins <= LARGE else _banc(Sorte.ARGENTIN, p, moins, h)


## Le banc du jardin du carré `k` : des dorés ou des rayés, là où l'herbier ou les massifs
## sont denses sous FOND_MIN blocs d'eau ; rien s'il n'y a pas de tel endroit. On tire un
## point après l'autre, et le premier où l'eau est assez profonde tout autour l'emporte.
static func du_jardin(shape: WorldShape, f: Array[FastNoiseLite], k: Vector2i) -> Dictionary:
	const GRILLE := 7 # points par côté
	var h := _tirage(shape, k, 1)
	var mieux := Vector2i.ZERO
	var moins := 0.0
	var corail := false
	for i in GRILLE * GRILLE:
		var n := (i * 23 + h % (GRILLE * GRILLE)) % (GRILLE * GRILLE) # 23 et 49 : chaque point une fois, jamais deux voisins de suite
		var p := k * CASE + Vector2i(n % GRILLE, n / GRILLE) * 3 + Vector2i(1 + (h >> 8) % 2, 1 + (h >> 9) % 2)
		var c := shape.column(p.x, p.y)
		var prof := float(WS.SEA_LEVEL - c.x)
		if prof < FOND_MIN or prof > 22.0 or c.z == Blocks.AIR:
			continue
		var j := Carte.jardin(f, p, c, prof, 0.0) # sans la pente, qui coûte : elle ne peut qu'en ôter
		if maxf(j.x, j.y) < 0.5:
			continue
		var pente := 0.0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			pente = maxf(pente, absf(shape.surface_height(p.x + d.x, p.y + d.y) - shape.surface_height(p.x - d.x, p.y - d.y)) * 0.5)
		j = Carte.jardin(f, p, c, prof, pente)
		if maxf(j.x, j.y) < 0.5:
			continue
		var eau := _eau_autour(shape, p)
		if eau > moins or moins == 0.0:
			mieux = p
			moins = maxf(eau, 0.1)
			corail = j.y > j.x
		if eau >= 3.0:
			break
	if moins == 0.0:
		return {}
	var tire := float((h >> 16) & 0x7F) / 127.0
	return _banc(Sorte.RAYE if tire < (0.62 if corail else 0.28) else Sorte.DORE, Vector2(mieux) + Vector2(0.5, 0.5), moins, h)


## Le moins d'eau (blocs) au point `p` et à trois pas de lui.
static func _eau_autour(shape: WorldShape, p: Vector2i) -> float:
	var c := shape.column(p.x, p.y)
	if c.z == Blocks.AIR:
		return 0.0
	var moins := float(WS.SEA_LEVEL - c.x)
	for d: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
		moins = minf(moins, WS.SEA_LEVEL - shape.surface_height(p.x + d.x, p.y + d.y))
	return moins


static func _banc(sorte: int, p: Vector2, moins: float, h: int) -> Dictionary:
	var tire := float((h >> 24) & 0x7F) / 127.0
	var haut: float = {Sorte.ARGENTIN: lerpf(1.6, minf(moins * 0.42, 4.5), fposmod(tire * 7.3, 1.0)),
		Sorte.DORE: clampf(moins - lerpf(1.1, 1.9, fposmod(tire * 5.1, 1.0)), 1.0, 9.0), Sorte.RAYE: clampf(moins - 1.1, 1.0, 9.0)}[sorte]
	return {"milieu": Vector3(p.x, WS.SEA_LEVEL - haut, p.y), "sorte": sorte, "tirage": h, "phase": fposmod(float(h & 0xFFFF) / 977.0, 1.0),
		"ampleur": float(BANCS[sorte][1]) * clampf(moins / 5.0, 0.55, 1.15), "taille": lerpf(0.88, 1.15, fposmod(tire * 3.7, 1.0)), "part": lerpf(0.75, 1.1, fposmod(tire * 11.9, 1.0))}


## Un poisson, nez vers +z, long d'un bloc : corps à six pans, queue, nageoires. UV : du
## nez (0) à la queue (1), du ventre (0) au dos (1).
static func poisson() -> ArrayMesh:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var coupes: Array = [[0.0, 0.008, 0.020], [0.09, 0.034, 0.088], [0.27, 0.058, 0.158], [0.50, 0.050, 0.146], [0.70, 0.026, 0.078], [0.84, 0.010, 0.034]]
	const PANS := 6
	for i in coupes.size() - 1:
		for k in PANS:
			var f: Array = []
			for e: Array in [[i, k], [i + 1, k + 1], [i + 1, k], [i, k], [i, k + 1], [i + 1, k + 1]]:
				var q: Array = coupes[e[0]]
				var t: float = TAU * (int(e[1]) % PANS) / PANS + TAU / 12.0
				f.append([Vector3(cos(t) * q[1], sin(t) * q[2], 0.5 - q[0]), Vector3(cos(t) / q[1], sin(t) / q[2], 0.0).normalized(), Vector2(q[0], 0.5 + 0.5 * sin(t))])
			for s: Array in f:
				pos.append(s[0])
				nrm.append(s[1])
				uv.append(s[2])
	var plat := func(a: Array, n: Vector3) -> void:
		for s: Array in a:
			pos.append(s[0])
			nrm.append(n)
			uv.append(s[1])
	# Queue : deux grands lobes arrondis ; le creux entre eux est à 0,94 (poisson.gdshader le
	# remplit ou l'ouvre selon la sorte). Puis la nageoire du dos, celle du ventre, les côtés.
	for c: float in [1.0, -1.0]:
		var pied := [Vector3(0, 0.0, -0.29), Vector2(0.84, 0.5)]
		var bord := [Vector3(0, 0.118 * c, -0.41), Vector2(0.91, 0.5 + 0.09 * c)]
		var pointe := [Vector3(0, 0.215 * c, -0.60), Vector2(1.0, 0.5 + 0.14 * c)]
		var dedans := [Vector3(0, 0.095 * c, -0.555), Vector2(0.98, 0.5 + 0.06 * c)]
		var fond := [Vector3(0, 0.0, -0.46), Vector2(0.94, 0.5)]
		for f: Array in [[pied, bord, fond], [bord, dedans, fond], [bord, pointe, dedans]]:
			plat.call(f, Vector3.RIGHT)
	_eventail(plat, [Vector3(0, 0.075, -0.20), Vector2(0.88, 0.80)], [[Vector3(0, 0.140, 0.25), Vector2(0.87, 0.80)], [Vector3(0, 0.222, 0.13), Vector2(0.95, 0.94)],
		[Vector3(0, 0.250, 0.0), Vector2(0.97, 1.0)], [Vector3(0, 0.185, -0.17), Vector2(0.97, 0.94)]], Vector3.RIGHT)
	_eventail(plat, [Vector3(0, -0.130, 0.04), Vector2(0.87, 0.20)], [[Vector3(0, -0.065, -0.20), Vector2(0.88, 0.20)], [Vector3(0, -0.185, -0.17), Vector2(0.97, 0.06)],
		[Vector3(0, -0.225, -0.07), Vector2(0.97, 0.0)]], Vector3.RIGHT)
	for c: float in [-1.0, 1.0]:
		_eventail(plat, [Vector3(0.050 * c, -0.02, 0.22), Vector2(0.88, 0.45)], [[Vector3(0.118 * c, -0.050, 0.08), Vector2(0.955, 0.42)], [Vector3(0.135 * c, -0.105, 0.05), Vector2(0.955, 0.38)],
			[Vector3(0.050 * c, -0.065, 0.13), Vector2(0.88, 0.4)]], Vector3(c, 0.4, 0.0).normalized())
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = pos
	t[Mesh.ARRAY_NORMAL] = nrm
	t[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


## Une nageoire : ses points `bord`, dans l'ordre, tous reliés à `pied`.
static func _eventail(plat: Callable, pied: Array, bord: Array, n: Vector3) -> void:
	for i in bord.size() - 1:
		plat.call([pied, bord[i], bord[i + 1]], n)
