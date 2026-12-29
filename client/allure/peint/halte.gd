extends Node3D
## Ce qui fait qu'on s'arrête quelque part : autour d'une construction, des
## pierres et des fougères au pied des murs, un battant à la porte, des bûches
## contre le mur, un peu de linge ; près d'un feu, un banc, un panier, la terre
## foulée jusqu'à l'entrée. Rien n'est posé dans le monde : ni bloc, ni
## collision, ni sauvegarde, ni message. Fonction pure de la seed et des blocs
## bâtis ; tout se refait quand on bâtit ou qu'on creuse, dans un thread.

const Roches := preload("res://client/allure/peint/roches.gd")
const Contact := preload("res://client/allure/peint/contact.gd")

const RAYON := 56 # blocs autour du joueur
const LOINTAIN := 144 # portes et volets : aussi loin que se voit une maison
const PAS := 20.0 # le joueur a bougé d'autant : à refaire
const DELAI := 0.25 # après un bloc changé (s), jamais repoussé
const RAIDE := 1.1 # dénivelé par bloc où plus rien ne se pose au pied d'un mur
const MURS: Array[int] = [Blocks.PLANKS, Blocks.BRICKS, Blocks.CUT_STONE, Blocks.LOG, Blocks.GLASS]
const COTES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
const PIEDS_MAX := 84 # bords de mur garnis (qualité haute)
const TALUS_MAX := 28
const MASSIFS := 9 # massifs de fleurs autour du foyer
const PORTES_MAX := 24 # les plus proches
const VOLETS_MAX := 48
const FEUX_MAX := 4
const LUEURS_MAX := 3
const TOIT := 8 # blocs au-dessus où l'on cherche un toit
const ETOFFES: Array[Color] = [Color("f3e6cf"), Color("d9765a"), Color("7fa3b5"), Color("e9b866")]
const PORTE_PEINTE := Color("b4573f") # rouge de grange, un peu passé
const PIERRES: Array[Color] = [Color("b9ae9e"), Color("a99e92"), Color("c2ad98")]

## Part des pierres et des plantes gardée par la qualité choisie.
var part := 1.0
var allure: Allure
var world: World
var player: Node3D
var matiere_roche: Material
var matiere_etoffe: Material
var matiere_vegetal: Material
var matiere_fleur: Material
var matiere_contact: Material
var matiere_seuil: Material
var fougere: Mesh
var fleur: Mesh
## Matières qui montrent la terre foulée (uniformes foulees, nombre_foulees).
var sols: Array[ShaderMaterial] = []
## Lueur des fenêtres au sol, dehors (places ; allure.gd les allume le soir).
var lueurs: Array[OmniLight3D] = []

var _tache := -1
var _travail: Travail
var _centre := Vector2.INF
var _attente := -1.0


class Travail:
	var bois: OuvrageMesh # son maillage prend ses matières sur le thread principal
	var huis: OuvrageMesh # portes et volets, jusqu'au loin
	var seuils: ArrayMesh # le dedans, peint derrière chaque ouverture
	var pierres: ArrayMesh
	var linge: ArrayMesh
	var contact: ArrayMesh
	var fougeres: Array[Transform3D] = []
	var fleurs: Array[Transform3D] = []
	var teintes: Array[Color] = []
	var foulees := PackedVector4Array()
	var lueurs: Array[Vector3] = []
	var portes: Array[Vector3i] = []


func _ready() -> void:
	world.block_changed.connect(_on_block_changed)
	for i in LUEURS_MAX:
		var l := OmniLight3D.new()
		l.light_color = Color("ffb566")
		l.omni_range = 5.0
		l.light_specular = 0.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		lueurs.append(l)


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


func prete() -> bool:
	return _tache < 0 and _attente < 0.0 and _centre != Vector2.INF


func _on_block_changed(pos: Vector3i, _id: int) -> void:
	if _attente < 0.0 and maxf(absf(pos.x - _centre.x), absf(pos.z - _centre.y)) < LOINTAIN + 4:
		_attente = DELAI


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_montrer(_travail)
		_travail = null
	var ici := Vector2(player.global_position.x, player.global_position.z)
	if _attente >= 0.0:
		_attente -= delta
	elif _centre.distance_to(ici) < PAS:
		return
	if _attente > 0.0:
		return
	_attente = -1.0
	_centre = ici
	_travail = Travail.new()
	var t := _travail
	var shape := world.shape
	var edits := world.edits
	ShownGround.prepare_tables() # jamais depuis le thread
	var c := Vector2i(floori(ici.x), floori(ici.y))
	var garde := part
	_tache = WorkerThreadPool.add_task(func() -> void: calculer(t, shape, edits, c, allure, garde))


func _montrer(t: Travail) -> void:
	for n in get_children():
		if not n is OmniLight3D:
			n.queue_free()
	if t.bois != null:
		_poser(t.bois.maillage(allure), null, "Bois")
	if t.huis != null:
		_poser(t.huis.maillage(allure), null, "Huis")
	var seuils := _poser(t.seuils, matiere_seuil, "Seuils")
	if seuils != null:
		seuils.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_poser(t.pierres, matiere_roche, "Pierres")
	_poser(t.linge, matiere_etoffe, "Linge")
	var ombre := _poser(t.contact, matiere_contact, "Contact")
	if ombre != null:
		ombre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_semer(fougere, matiere_vegetal, t.fougeres, [], "Fougeres")
	_semer(fleur, matiere_fleur, t.fleurs, t.teintes, "Fleurs")
	var f := t.foulees.duplicate()
	var n := mini(f.size(), 8)
	f.resize(8)
	for m in sols:
		m.set_shader_parameter("foulees", f)
		m.set_shader_parameter("nombre_foulees", n)
	for i in LUEURS_MAX:
		lueurs[i].set_meta("place", i < t.lueurs.size())
		if i < t.lueurs.size():
			lueurs[i].position = t.lueurs[i]


func _poser(m: ArrayMesh, matiere: Material, nom: String) -> MeshInstance3D:
	if m == null or m.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = m
	if matiere != null:
		mi.material_override = matiere
	add_child(mi)
	return mi


func _semer(m: Mesh, matiere: Material, places: Array[Transform3D], donnees: Array, nom: String) -> void:
	if places.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		mm.set_instance_custom_data(i, donnees[i] if i < donnees.size() else Color(1, 1, 1, 1))
	var mi := MultiMeshInstance3D.new()
	mi.name = nom
	mi.multimesh = mm
	mi.material_override = matiere
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	add_child(mi)


# --- Calcul (thread) ----------------------------------------------------------------

## Les blocs autour, lus une fois ; le reste vient de la seed.
class Lieu:
	var shape: WorldShape
	var b: Dictionary # modifications des colonnes
	var graine := 0
	var emprise := {} # Vector2i -> vrai : colonnes bâties
	var edits: ChunkEdits
	var _haut := {} # Vector2i -> dessus du sol (blocs)
	var _sols := {} # Vector2i -> ShownGround
	const FENETRE := 8

	func id(p: Vector3i) -> int:
		var v: int = b.get(p, -1)
		return v if v >= 0 else shape.block_at(p.x, p.y, p.z)

	func mur(p: Vector3i) -> bool:
		return MURS.has(b.get(p, -1))

	## Dessus du sol naturel ou creusé (sans les murs), en blocs.
	func haut(x: int, z: int) -> int:
		var k := Vector2i(x, z)
		if _haut.has(k):
			return _haut[k]
		var y := shape.column(x, z).x
		while y > 1 and b.get(Vector3i(x, y - 1, z), -1) == Blocks.AIR:
			y -= 1
		while ReliefMesh.is_relief(b.get(Vector3i(x, y, z), -1)):
			y += 1
		_haut[k] = y
		return y

	## Hauteur montrée du sol en un point, terrassements compris (ShownGround, par
	## fenêtres gardées le temps du calcul ; une colonne de plus de chaque côté :
	## un pan peut déborder chez sa voisine).
	func sol(x: float, z: float) -> float:
		var h := haut(floori(x), floori(z))
		var k := Vector2i(floori(x / FENETRE), floori(z / FENETRE))
		var g: ShownGround = _sols.get(k)
		if g == null:
			g = ShownGround.new()
			g.read(shape, edits, k.x * FENETRE - 1, k.y * FENETRE - 1, FENETRE + 2)
			g.build_faces()
			_sols[k] = g
		var y := g.floor_below(x, z, h + 1.5)
		return float(h) if is_nan(y) else y

	func couvert(x: int, y: int, z: int) -> bool:
		for k in range(0, TOIT):
			if mur(Vector3i(x, y + k, z)):
				return true
		return false

	## Rien de dressé au-dessus du sol : ni mur, ni arbre, ni eau.
	func libre(x: int, z: int) -> bool:
		var h := haut(x, z)
		return h > WS.SEA_LEVEL and not emprise.has(Vector2i(x, z)) and id(Vector3i(x, h, z)) == Blocks.AIR and id(Vector3i(x, h + 1, z)) == Blocks.AIR

	## Dénivelé du sol montré, sur un bloc, à cet endroit.
	func pente(p: Vector2) -> float:
		return Vector2(sol(p.x + 0.5, p.y) - sol(p.x - 0.5, p.y), sol(p.x, p.y + 0.5) - sol(p.x, p.y - 0.5)).length()

	func degage(p: Vector2, r: float, denivele: float) -> bool:
		var h := sol(p.x, p.y)
		for z in range(floori(p.y - r), floori(p.y + r) + 1):
			for x in range(floori(p.x - r), floori(p.x + r) + 1):
				if not libre(x, z) or absf(sol(x + 0.5, z + 0.5) - h) > denivele:
					return false
		return true

	func tirage(a: int, c: int) -> int:
		return WorldFeatures.hash2(graine, a, c)


## Les blocs d'un radeau, pour y trouver portes et fenêtres comme à terre : ni
## relief ni seed, ses cases seulement.
class ABord extends Lieu:
	func id(p: Vector3i) -> int:
		return b.get(p, Blocks.AIR)


## Portes et volets d'un radeau (`blocs` : case du radeau -> id montré), ajoutés à
## ses ouvrages `bois`. Rend le dedans peint derrière chaque porte, ou null. Le
## reste de la halte reste à terre : il déborderait du pont.
static func huis_a_bord(blocs: Dictionary, bois: OuvrageMesh) -> ArrayMesh:
	var l := ABord.new()
	l.b = blocs
	var murs: Array[Vector3i] = []
	var feux: Array[Vector3i] = []
	var lampes: Array[Vector3i] = []
	var cases := blocs.keys()
	cases.sort()
	for p: Vector3i in cases:
		var id: int = blocs[p]
		if MURS.has(id):
			murs.append(p)
		if id == Blocks.CAMPFIRE:
			feux.append(p)
		if id == Blocks.CAMPFIRE or id == Blocks.LANTERN:
			lampes.append(p)
	var portes := _portes(l, murs)
	for e: Array in portes:
		_battant(l, bois, e, feux)
	_volets(l, bois, murs, portes)
	# Dans l'embrasure où l'on barre, pas de toile : elle cacherait le Passeur, à sa
	# propre vue de derrière comme aux autres.
	var barre := RaftShape.seat_cell_in(blocs) + Vector3i.UP
	return _seuils(portes.filter(func(e: Array) -> bool: return e[0] != barre), lampes)


static func calculer(t: Travail, shape: WorldShape, edits: ChunkEdits, c: Vector2i, allure: Allure, garde := 1.0) -> void:
	var l := Lieu.new()
	l.shape = shape
	l.edits = edits
	l.graine = WorldShape.derive_seed(shape.world_seed, WS.HALT_DECOR_SALT)
	l.b = edits.collect_columns(c - Vector2i.ONE * LOINTAIN, c + Vector2i.ONE * LOINTAIN)
	var feux: Array[Vector3i] = []
	var lampes: Array[Vector3i] = []
	var murs: Array[Vector3i] = []
	var tous_feux: Array[Vector3i] = [] # et ceux du lointain
	var tous_murs: Array[Vector3i] = []
	var toutes_lampes: Array[Vector3i] = []
	var cases := l.b.keys()
	cases.sort() # l'ordre d'un dictionnaire ne compte jamais
	for p: Vector3i in cases:
		var id: int = l.b[p]
		var pres := maxi(absi(p.x - c.x), absi(p.z - c.y)) <= RAYON
		if id == Blocks.CAMPFIRE:
			tous_feux.append(p)
			if pres:
				feux.append(p)
		if id == Blocks.CAMPFIRE or id == Blocks.LANTERN:
			toutes_lampes.append(p)
			if pres:
				lampes.append(p)
		if MURS.has(id) and p.y >= l.haut(p.x, p.z) - 1 and p.y <= l.haut(p.x, p.z) + 2:
			tous_murs.append(p)
			if pres:
				l.emprise[Vector2i(p.x, p.z)] = true
				murs.append(p)
	if tous_murs.is_empty() and feux.is_empty():
		return
	# Les plus proches d'abord : au plafond, ce sont les plus lointains qui manquent.
	var ordre := func(p: Vector3i, q: Vector3i) -> bool:
		var dp := Vector2i(p.x, p.z).distance_squared_to(c)
		var dq := Vector2i(q.x, q.z).distance_squared_to(c)
		return dp < dq if dp != dq else p < q
	tous_murs.sort_custom(ordre)
	var huis := OuvrageMesh.new()
	huis._allure = allure
	var toutes_portes := _portes(l, tous_murs)
	var portes := []
	for e: Array in toutes_portes:
		_battant(l, huis, e, tous_feux)
		if maxi(absi(e[0].x - c.x), absi(e[0].z - c.y)) <= RAYON:
			portes.append(e)
			t.portes.append(e[0])
	portes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]) # le décor ne suit pas le joueur
	t.seuils = _seuils(toutes_portes, toutes_lampes)
	_volets(l, huis, tous_murs, toutes_portes)
	if not huis.est_vide():
		t.huis = huis
	if murs.is_empty() and feux.is_empty():
		return
	var bois := OuvrageMesh.new()
	bois._allure = allure
	var pierres := Roches.new(l.graine & 0xFFFF)
	pierres.haut = 0.8
	var ombres := Contact.new()
	_pieds(t, l, pierres, ombres, portes, c, roundi(PIEDS_MAX * garde))
	_talus(l, pierres, c, roundi(TALUS_MAX * garde))
	var foyers := 0
	for f in feux:
		if foyers >= FEUX_MAX or l.couvert(f.x, f.y + 1, f.z):
			continue
		foyers += 1
		_foyer(t, l, bois, pierres, ombres, f, portes)
	if not portes.is_empty():
		_buches(l, bois, ombres, portes, feux)
		t.linge = _linge(l, bois, portes, feux)
	_massifs(t, l, feux, portes, garde)
	_fenetres(t, l, lampes)
	t.bois = bois
	if not pierres.pos.is_empty():
		t.pierres = pierres.maillage()
	t.contact = ombres.maillage()


## Une porte : deux cases d'air sous un linteau, entre deux montants, dont un
## seul côté est dehors. [case du bas, vers dehors, montant] ; _battant ajoute le côté des gonds.
static func _portes(l: Lieu, murs: Array[Vector3i]) -> Array:
	var out := []
	for m in murs:
		for haut in 4: # le linteau peut être plus haut que l'emprise : on part aussi du seuil
			var q := m + Vector3i(0, haut, 0)
			if out.size() >= PORTES_MAX:
				return out
			if not l.mur(q):
				continue
			var bas := q - Vector3i(0, 2, 0)
			if l.id(bas) != Blocks.AIR or l.id(bas + Vector3i.UP) != Blocks.AIR or l.id(bas + Vector3i.DOWN) == Blocks.AIR:
				continue
			for t: Vector3i in [COTES[0], COTES[1]]:
				if not (l.mur(bas + t) and l.mur(bas - t) and l.mur(bas + t + Vector3i.UP) and l.mur(bas - t + Vector3i.UP)):
					continue
				var n := Vector3i(t.z, 0, t.x)
				var devant := l.couvert(bas.x + n.x, bas.y + 1, bas.z + n.z)
				var derriere := l.couvert(bas.x - n.x, bas.y + 1, bas.z - n.z)
				if devant == derriere:
					continue
				var deja := false
				for e: Array in out:
					deja = deja or e[0] == bas
				if not deja:
					out.append([bas, -n if devant else n, t])
	return out


## Battant de planches, rabattu contre le mur, et son encadrement.
static func _battant(l: Lieu, bois: OuvrageMesh, e: Array, feux: Array[Vector3i]) -> void:
	var bas: Vector3i = e[0]
	var n := Vector3(e[1])
	var h := l.tirage(bas.x, bas.z * 3 + bas.y)
	var tt: Vector3i = e[2]
	# Les gonds du côté du feu : de là, la porte rabattue ne mord sur aucune vitre.
	var s := 1.0 if h & 1 else -1.0
	var pres := INF
	for f in feux:
		var vers := f - bas
		if Vector2(vers.x, vers.z).length() < minf(pres, 14.0) and vers.x * tt.x + vers.z * tt.z != 0:
			pres = Vector2(vers.x, vers.z).length()
			s = signf(vers.x * tt.x + vers.z * tt.z)
	# Rabattue, elle couvre une case de mur : jamais une fenêtre, ni un bloc devant.
	if _gene(l, e, int(s)) > _gene(l, e, -int(s)):
		s = -s
	var plaquee := _gene(l, e, int(s)) == 0
	e.append(s) # côté des gonds : pas de volet là
	var a := Vector3(e[2]) * s
	var gond := Vector3(bas) + Vector3(0.5, 0, 0.5) + a * (0.52 if plaquee else 0.47) + n * (0.61 if plaquee else 0.53)
	var poutre := bois._couleur(OuvrageMesh.Genre.POUTRE, Blocks.PLANKS)
	var planche := PORTE_PEINTE.srgb_to_linear()
	var metal := bois._couleur(OuvrageMesh.Genre.METAL, Blocks.LANTERN)
	# Encadrement : deux montants, un linteau un peu long, un seuil usé.
	var cadre := OuvrageMesh.new()
	cadre._allure = bois._allure
	# Peint comme la porte : de loin et de biais, c'est lui qu'on voit rouge.
	var rouge := planche * 0.86
	rouge.a = 0.0
	cadre._boite(Vector3(-0.60, 0.0, -0.03), Vector3(-0.47, 2.02, 0.09), 1, rouge, OuvrageMesh.Genre.POUTRE)
	cadre._boite(Vector3(0.47, 0.0, -0.03), Vector3(0.60, 2.0, 0.09), 1, rouge, OuvrageMesh.Genre.POUTRE)
	cadre._boite(Vector3(-0.72, 1.94, -0.03), Vector3(0.70, 2.10, 0.12), 0, rouge, OuvrageMesh.Genre.POUTRE)
	cadre._boite(Vector3(-0.52, 0.0, -0.42), Vector3(0.52, 0.045, 0.16), 0, poutre, OuvrageMesh.Genre.POUTRE)
	var u := Vector3(e[2])
	var repere := Basis(u, Vector3.UP, u.cross(Vector3.UP))
	if repere.z.dot(n) < 0.0:
		repere = Basis(-u, Vector3.UP, (-u).cross(Vector3.UP))
	_joindre(bois, cadre, Transform3D(repere, Vector3(bas) + Vector3(0.5, 0, 0.5) + n * 0.5))
	# Le battant, planches le long de +x à partir du gond.
	var v := OuvrageMesh.new()
	v._allure = bois._allure
	var x := 0.03
	for i in 4:
		var large: float = [0.25, 0.20, 0.24, 0.21][i]
		var ton := 0.90 + 0.16 * float((h >> (4 + i * 3)) & 7) / 7.0
		v._boite(Vector3(x, 0.05 + 0.012 * (i % 2), -0.028), Vector3(x + large - 0.012, 1.88 - 0.02 * ((i * 3) % 4), 0.028), 1,
			Color(planche.r * ton, planche.g * ton, planche.b * ton, 0.0), OuvrageMesh.Genre.POUTRE)
		x += large
	for y: float in [0.34, 1.46]:
		v._boite(Vector3(0.02, y, -0.060), Vector3(0.88, y + 0.12, 0.060), 0, poutre, OuvrageMesh.Genre.POUTRE)
		v._boite(Vector3(0.0, y + 0.035, -0.068), Vector3(0.46, y + 0.085, 0.068), 0, metal, OuvrageMesh.Genre.METAL)
	v._boite(Vector3(0.79, 0.94, -0.115), Vector3(0.825, 1.10, 0.115), 1, metal, OuvrageMesh.Genre.METAL)
	var ouvre := deg_to_rad((163.0 if plaquee else 98.0) + 8.0 * float((h >> 16) & 0xFF) / 255.0)
	var d := (-a) * cos(ouvre) + n * sin(ouvre) # du gond vers le bord du battant
	_joindre(bois, v, Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), gond))


## Ce qui empêche de rabattre le battant de la porte `e` du côté `s` (1 ou -1) :
## 0 rien, plus il y en a, plus c'est à éviter.
static func _gene(l: Lieu, e: Array, s: int) -> int:
	var mur: Vector3i = (e[0] as Vector3i) + (e[2] as Vector3i) * s
	var g := 0
	for y in 2:
		if l.b.get(mur + Vector3i(0, y, 0), -1) == Blocks.GLASS:
			g += 2
		if l.id(mur + Vector3i(0, y, 0) + (e[1] as Vector3i)) != Blocks.AIR:
			g += 1
	return g


## Le dedans d'une maison, tel qu'un peintre le laisse deviner par la porte
## ouverte : sombre et doré (seuil.gdshader). Une toile par ouverture, au ras
## de l'embrasure, tournée vers dehors ; COLOR.r : une lampe est là.
static func _seuils(portes: Array, lampes: Array[Vector3i]) -> ArrayMesh:
	if portes.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Array in portes:
		var n := Vector3(e[1])
		var droite := Vector3.UP.cross(n) # vue de dehors
		var o := Vector3(e[0]) + Vector3(0.5, 0.0, 0.5) + n * 0.27 # plus loin, on ne verrait de biais que les planches du mur
		var pres := INF
		for p in lampes:
			pres = minf(pres, Vector3(p - (e[0] as Vector3i)).length())
		st.set_normal(n)
		st.set_color(Color(1.0 if pres < 6.0 else 0.0, 0.0, 0.0))
		var c := func(x: float, y: float) -> void:
			st.set_uv(Vector2(x, y))
			st.add_vertex(o + droite * (x - 0.5) + Vector3.UP * y * 2.0)
		for q: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
			c.call(q.x, q.y)
	return st.commit()


## Ajoute les pièces de `de`, placées par `t`.
static func _joindre(a: OuvrageMesh, de: OuvrageMesh, t: Transform3D) -> void:
	for i in de.p0.size():
		a.p0.append(t * de.p0[i])
		a.n0.append(t.basis * de.n0[i])
	a.c0.append_array(de.c0)
	a.u0.append_array(de.u0)
	a.k0.append_array(de.k0)


## Au pied des murs, dehors : pierres rondes, fougères, grandes fleurs.
static func _pieds(t: Travail, l: Lieu, r: Roches, ombres: Contact, portes: Array, ici: Vector2i, nombre: int) -> void:
	var bords := []
	for k: Vector2i in l.emprise:
		for d in COTES:
			var n := k + Vector2i(d.x, d.z)
			if not l.libre(n.x, n.y) or l.couvert(n.x, l.haut(n.x, n.y), n.y):
				continue
			var passage := false
			for e: Array in portes:
				var sortie := Vector2(e[0].x, e[0].z) + Vector2(e[1].x, e[1].z) * 2.0
				passage = passage or sortie.distance_to(Vector2(n)) < 1.6
			if not passage:
				bords.append([n, d])
	bords.sort_custom(func(a: Array, b: Array) -> bool:
		var da := (a[0] as Vector2i).distance_squared_to(ici)
		var db := (b[0] as Vector2i).distance_squared_to(ici)
		return da < db if da != db else (a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])))
	for i in mini(bords.size(), nombre):
		var n: Vector2i = bords[i][0]
		var d := Vector2(bords[i][1].x, bords[i][1].z)
		var h := l.tirage(n.x * 4 + int(d.x) + 2 * int(d.y), n.y)
		var g := float(h & 0xFF) / 255.0
		var j := float((h >> 8) & 0xFF) / 255.0
		var au_mur := Vector2(n) + Vector2(0.5, 0.5) - d * 0.5 + d.orthogonal() * (j - 0.5) * 0.6
		if l.pente(au_mur) > RAIDE: # rien ne tient contre une paroi
			continue
		var sorte := (h >> 16) % 100
		if sorte < 52:
			var taille := lerpf(0.17, 0.34, g * g)
			for q in 1 + (h >> 24) % 3:
				var p := au_mur + d * (0.10 + taille * 0.45 + 0.16 * q) + d.orthogonal() * (q - 0.6) * lerpf(0.30, 0.46, j)
				if l.pente(p) > RAIDE: # la lèvre d'un trou
					continue
				var s: float = taille * [1.0, 0.72, 0.5][q]
				r.bloc(Vector3(p.x, l.sol(p.x, p.y) + s * 0.22, p.y), Vector3(s * 1.15, s * 0.80, s), 9, 1, PIERRES[(h >> 20) % 3], 0.74)
				if q == 0:
					ombres.nappe(p, Vector2(s, s) * 1.75, 0.0, l.sol)
		elif sorte < 76:
			var p := au_mur + d * 0.34
			if l.pente(p) > RAIDE:
				continue
			t.fougeres.append(Transform3D(Basis(Vector3.UP, g * TAU).scaled(Vector3.ONE * lerpf(0.75, 1.15, j)), Vector3(p.x, l.sol(p.x, p.y) - 0.04, p.y)))
		elif sorte < 90:
			for q in 4:
				var p := au_mur + d * (0.26 + 0.20 * (q % 2)) + d.orthogonal() * (q - 1.5) * 0.19
				if l.pente(p) > RAIDE:
					continue
				t.fleurs.append(Transform3D(Basis(Vector3.UP, g * TAU + q * 2.1).scaled(Vector3.ONE * lerpf(0.85, 1.15, j)), Vector3(p.x, l.sol(p.x, p.y), p.y)))
				t.teintes.append(Color(2.0, fposmod(g + q * 0.37, 1.0), fposmod(j + q * 0.61, 1.0), g))


## Des massifs de grandes fleurs et de fougères à quelques pas du feu (ou de
## l'entrée), dans l'herbe seulement, jamais sur le passage.
static func _massifs(t: Travail, l: Lieu, feux: Array[Vector3i], portes: Array, garde: float) -> void:
	if feux.is_empty() and portes.is_empty():
		return
	var c: Vector3i = feux[0] if not feux.is_empty() else (portes[0][0] as Vector3i) + (portes[0][1] as Vector3i) * 4
	var milieu := Vector2(c.x + 0.5, c.z + 0.5)
	var n := roundi(MASSIFS * garde)
	for i in n:
		var h := l.tirage(c.x * 31 + i, c.z)
		var a := TAU * (i + float(h & 0xFF) / 255.0 * 0.7) / n
		var p := milieu + Vector2(cos(a), sin(a)) * lerpf(4.6, 7.8, float((h >> 8) & 0xFF) / 255.0)
		if not l.degage(p, 0.7, 1.3) or l.shape.column(floori(p.x), floori(p.y)).z != Blocks.GRASS:
			continue
		var gene := false
		for f in t.foulees:
			gene = gene or Geometry2D.get_closest_point_to_segment(p, Vector2(f.x, f.y), Vector2(f.z, f.w)).distance_to(p) < 2.0
		if gene:
			continue
		var ton := float((h >> 16) & 0xFF) / 255.0
		var ou := p + Vector2(cos(a), sin(a)) * 0.35
		t.fougeres.append(Transform3D(Basis(Vector3.UP, ton * TAU).scaled(Vector3.ONE * lerpf(0.9, 1.3, ton)), Vector3(ou.x, l.sol(ou.x, ou.y) - 0.04, ou.y)))
		for q in 7:
			var hq := l.tirage(h & 0xFFFF, q)
			var r := 0.16 + 0.50 * sqrt(float(hq & 0xFF) / 255.0)
			var o := p + Vector2.from_angle(q * 2.4 + ton * TAU) * r
			var g := float((hq >> 8) & 0xFF) / 255.0
			if l.pente(o) > RAIDE:
				continue
			t.fleurs.append(Transform3D(Basis(Vector3.UP, g * TAU).scaled(Vector3.ONE * lerpf(0.95, 1.30, g)), Vector3(o.x, l.sol(o.x, o.y), o.y)))
			t.teintes.append(Color(2.0, g, float((hq >> 16) & 0xFF) / 255.0, ton))


## La terre entaillée près d'un mur montre quelques pierres, au pied de la paroi et, une
## fois sur deux, près du bord : posées sur le sol qui se voit, assez petites et rares pour
## que la tranchée reste une tranchée.
static func _talus(l: Lieu, r: Roches, ici: Vector2i, nombre: int) -> void:
	var vus := {}
	var n := 0
	for k: Vector2i in l.emprise:
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				vus[k + Vector2i(dx, dz)] = true
	var cases := vus.keys()
	cases.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := a.distance_squared_to(ici)
		var db := b.distance_squared_to(ici)
		return da < db if da != db else a < b)
	for c: Vector2i in cases:
		var bas := l.haut(c.x, c.y)
		if bas >= l.shape.column(c.x, c.y).x or l.emprise.has(c):
			continue # pas creusée
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var h := l.haut(c.x + d.x, c.y + d.y)
			if h - bas < 1 or h - bas > 4 or l.emprise.has(c + d):
				continue
			if n >= nombre:
				return
			n += 1
			var cote := Vector2(d).orthogonal()
			var g := l.tirage(c.x * 4 + d.x + 2 * d.y, c.y + 7000)
			var pied := Vector2(c) + Vector2(0.5, 0.5) + Vector2(d) * 0.5
			for q in 1 + (g >> 28) % 2:
				var s := lerpf(0.17, 0.33, float((g >> (q * 7)) & 0x7F) / 127.0)
				var p := pied + cote * lerpf(-0.34, 0.34, float((g >> (14 + q * 5)) & 0x1F) / 31.0) + Vector2(d) * (-0.08 - s * 0.6 if q == 0 else 0.40 + s * 0.5)
				if l.pente(p) <= RAIDE:
					r.bloc(Vector3(p.x, l.sol(p.x, p.y) + s * 0.22, p.y), Vector3(s * 1.15, s * 0.80, s), 10, 1, PIERRES[(g >> 21) % 3], 0.76)


## Autour d'un feu en plein air : la terre foulée jusqu'à la porte, un banc du
## côté le plus dégagé, un panier.
static func _foyer(t: Travail, l: Lieu, bois: OuvrageMesh, r: Roches, ombres: Contact, f: Vector3i, portes: Array) -> void:
	var feu := Vector2(f.x + 0.5, f.z + 0.5)
	var but := feu
	var d2 := 16.0
	for e: Array in portes:
		var p := Vector2(e[0].x + 0.5, e[0].z + 0.5) + Vector2(e[1].x, e[1].z) * 0.6
		if p.distance_to(feu) < d2:
			d2 = p.distance_to(feu)
			but = p
	t.foulees.append(Vector4(feu.x, feu.y, but.x, but.y))
	var vers := (but - feu).normalized() if but != feu else Vector2.RIGHT.rotated(float(l.tirage(f.x, f.z) & 0xFF) / 255.0 * TAU)
	var mieux := Vector2(NAN, 0)
	var note := -INF
	for i in 8:
		var a := vers.rotated(TAU * i / 8.0)
		if a.dot(vers) > 0.5:
			continue # le passage reste libre
		var p := feu + a * 2.25
		if not l.degage(p, 0.9, 0.55):
			continue
		var n := -absf(a.dot(vers))
		for q in 3: # le plus loin des murs
			var c := Vector2i((p + a * (q + 1.0) * 1.5).floor())
			n += 0.0 if l.emprise.has(c) else 0.35
		if n > note + 0.001:
			note = n
			mieux = p
	if is_nan(mieux.x):
		return
	var dehors := (mieux - feu).normalized()
	var tour := atan2(-dehors.orthogonal().y, dehors.orthogonal().x)
	var y := l.sol(mieux.x, mieux.y)
	var banc := OuvrageMesh.new()
	banc._allure = bois._allure
	var rondin := bois._couleur(OuvrageMesh.Genre.POUTRE, Blocks.LOG)
	var clair := bois._couleur(OuvrageMesh.Genre.PLANCHE, Blocks.PLANKS)
	banc._cylindre(Vector3(-0.62, -0.4, 0.0), Vector3(-0.62, 0.30, 0.0), 0.19, 0.17, 9, rondin, OuvrageMesh.Genre.POUTRE)
	banc._cylindre(Vector3(0.60, -0.4, 0.03), Vector3(0.60, 0.29, 0.03), 0.18, 0.16, 9, rondin, OuvrageMesh.Genre.POUTRE)
	banc._boite(Vector3(-1.02, 0.29, -0.19), Vector3(1.0, 0.385, 0.17), 0, clair * Color(0.95, 0.86, 0.76, 1.0), OuvrageMesh.Genre.POUTRE)
	_joindre(bois, banc, Transform3D(Basis(Vector3.UP, tour), Vector3(mieux.x, y, mieux.y)))
	ombres.nappe(mieux, Vector2(1.35, 0.62), tour, l.sol)
	# Le panier, au bout du banc.
	for s: float in [1.0, -1.0]:
		var p := mieux + dehors.orthogonal() * 1.42 * s - dehors * 0.12
		if not l.degage(p, 0.3, 0.4) or p.distance_to(feu + vers * 2.0) < 1.2:
			continue
		_panier(bois, Vector3(p.x, l.sol(p.x, p.y), p.y), l.tirage(f.x + 3, f.z))
		ombres.nappe(p, Vector2(0.46, 0.46), 0.0, l.sol)
		break


static func _panier(bois: OuvrageMesh, o: Vector3, h: int) -> void:
	var osier := Color("c08a4e").srgb_to_linear()
	osier.a = 0.0
	var fonce := Color("99683a").srgb_to_linear()
	fonce.a = 0.0
	for i in 4: # tressé : des tours qui s'évasent
		bois._cylindre(o + Vector3(0, i * 0.072, 0), o + Vector3(0, i * 0.072 + 0.074, 0), 0.185 + i * 0.020 + 0.012, 0.185 + i * 0.020 + 0.004, 12, osier if i % 2 == 0 else fonce, OuvrageMesh.Genre.POUTRE)
	var pre := o + Vector3(-0.25, 0.27, 0)
	for i in 7: # l'anse
		var a := PI * (i + 1) / 7.0
		var suite := o + Vector3(-cos(a) * 0.25, 0.27 + sin(a) * 0.27, 0)
		bois._cylindre(pre, suite, 0.018, 0.018, 5, fonce, OuvrageMesh.Genre.POUTRE)
		pre = suite
	var fruits: Array[Color] = [Color("d8553c"), Color("e6a23c"), Color("c9433a"), Color("dfb850")]
	for i in 6:
		var a := i * 2.4 + float(h & 0xF)
		var k := fruits[i % 4].srgb_to_linear()
		k.a = 0.0
		bois._caillou(o + Vector3(cos(a) * 0.12, 0.295 + 0.03 * (i % 2), sin(a) * 0.12), Vector3.ONE * 0.068, a, k)


## Bûches fendues contre un mur plein, sous le débord du toit.
static func _buches(l: Lieu, bois: OuvrageMesh, ombres: Contact, portes: Array, feux: Array[Vector3i]) -> void:
	var autour := Vector2(feux[0].x, feux[0].z) if not feux.is_empty() else Vector2(portes[0][0].x, portes[0][0].z)
	var mieux := []
	var note := INF
	var cles := l.emprise.keys()
	cles.sort()
	for k: Vector2i in cles:
		for d in COTES:
			var d2 := Vector2i(d.x, d.z)
			var t := Vector2i(-d2.y, d2.x)
			var n := k + d2
			var ok := true
			var y := l.haut(n.x, n.y)
			for i in 2:
				var m := n + t * i
				ok = ok and l.libre(m.x, m.y) and absi(l.haut(m.x, m.y) - y) == 0 and not l.couvert(m.x, y, m.y)
				# Un vrai mur derrière : deux blocs pleins, pas une vitre ni un perron.
				for q in 2:
					ok = ok and l.mur(Vector3i(m.x - d2.x, y + q, m.y - d2.y)) and (q > 0 or l.b.get(Vector3i(m.x - d2.x, y + q, m.y - d2.y), -1) != Blocks.GLASS)
			if not ok:
				continue
			var p := Vector2(n) + Vector2(0.5, 0.5) + Vector2(t) * 0.5
			for e: Array in portes:
				ok = ok and p.distance_to(Vector2(e[0].x + 0.5, e[0].z + 0.5)) > 2.6
			if ok and p.distance_to(autour) < note - 0.01:
				note = p.distance_to(autour)
				mieux = [p, Vector2(d2), Vector2(t), y]
	if mieux.is_empty() or note > 24.0:
		return
	var d: Vector2 = mieux[1]
	var t: Vector2 = mieux[2]
	var y := l.sol((mieux[0] as Vector2).x, (mieux[0] as Vector2).y)
	var ecorce := bois._couleur(OuvrageMesh.Genre.POUTRE, Blocks.LOG)
	var coupe := Color("e2c08c").srgb_to_linear()
	coupe.a = 0.0
	for rang in 4:
		for i in 7 - rang:
			var h := l.tirage(rang * 16 + i, floori((mieux[0] as Vector2).x) * 7 + floori((mieux[0] as Vector2).y))
			var s := float(h & 0xFF) / 255.0
			var ray := lerpf(0.105, 0.135, s)
			var p: Vector2 = mieux[0] + t * ((i - (6 - rang) * 0.5) * 0.262) - d * 0.46
			var a := Vector3(p.x, y + 0.12 + rang * 0.215, p.y)
			var bout := a + Vector3(d.x, 0, d.y) * lerpf(0.50, 0.60, float((h >> 8) & 0xFF) / 255.0)
			bois._cylindre(a, bout, ray, ray * 0.96, 7, ecorce, OuvrageMesh.Genre.POUTRE)
			var dir := (bout - a).normalized()
			bois._cylindre(bout, bout + dir * 0.012, ray * 0.84, ray * 0.80, 7, coupe * Color(0.9 + 0.2 * s, 0.9 + 0.2 * s, 0.9 + 0.2 * s, 1.0), OuvrageMesh.Genre.POUTRE)
	var cote := Vector3(t.x, 0, t.y)
	for s: float in [-1.0, 1.0]: # deux piquets tiennent le tas
		var p: Vector2 = mieux[0] - d * 0.22
		var o := Vector3(p.x, y - 0.4, p.y) + cote * 0.98 * s
		bois._cylindre(o, o + Vector3(0, 1.36, 0) + cote * 0.05 * s, 0.045, 0.035, 6, ecorce, OuvrageMesh.Genre.POUTRE)
	# Le billot et deux bûches fendues, un peu devant.
	var b: Vector2 = mieux[0] + d * 1.05 + t * 0.55
	if l.degage(b, 0.35, 0.45):
		var o := Vector3(b.x, l.sol(b.x, b.y), b.y)
		bois._cylindre(o - Vector3(0, 0.3, 0), o + Vector3(0, 0.38, 0), 0.27, 0.24, 11, ecorce, OuvrageMesh.Genre.POUTRE)
		bois._cylindre(o + Vector3(0, 0.38, 0), o + Vector3(0, 0.392, 0), 0.215, 0.205, 11, coupe, OuvrageMesh.Genre.POUTRE)
		bois._cylindre(o + Vector3(0.34, 0.07, 0.30), o + Vector3(0.72, 0.09, 0.12), 0.085, 0.080, 6, ecorce, OuvrageMesh.Genre.POUTRE)
		ombres.nappe(b, Vector2(0.52, 0.52), 0.0, l.sol)
	ombres.nappe(mieux[0], Vector2(1.25, 0.75) if absf(t.x) > 0.5 else Vector2(0.75, 1.25), 0.0, l.sol)


## Un fil tendu d'un coin de mur à un piquet, trois étoffes qui sèchent.
static func _linge(l: Lieu, bois: OuvrageMesh, portes: Array, feux: Array[Vector3i]) -> ArrayMesh:
	var autour := Vector2(feux[0].x, feux[0].z) if not feux.is_empty() else Vector2(portes[0][0].x, portes[0][0].z)
	var mieux := []
	var note := INF
	var cles := l.emprise.keys()
	cles.sort()
	for k: Vector2i in cles:
		for d in COTES:
			var d2 := Vector2i(d.x, d.z)
			var n := k + d2
			var y := l.haut(n.x, n.y)
			if not l.mur(Vector3i(k.x, y + 1, k.y)) or l.b.get(Vector3i(k.x, y + 1, k.y), -1) == Blocks.GLASS:
				continue
			# Un coin : le mur ne continue que d'un côté.
			var t := Vector2i(-d2.y, d2.x)
			if l.mur(Vector3i(k.x + t.x, y + 1, k.y + t.y)) == l.mur(Vector3i(k.x - t.x, y + 1, k.y - t.y)):
				continue
			var ok := true
			for i in 5:
				var m := n + d2 * i
				ok = ok and l.libre(m.x, m.y) and absi(l.haut(m.x, m.y) - y) <= 1
			var bout := Vector2(k) + Vector2(0.5, 0.5) + Vector2(d2) * 4.6
			for f in feux:
				for i in 5:
					ok = ok and (Vector2(k) + Vector2(0.5, 0.5) + Vector2(d2) * i).distance_to(Vector2(f.x + 0.5, f.z + 0.5)) > 3.2
			for e: Array in portes:
				ok = ok and bout.distance_to(Vector2(e[0].x + 0.5, e[0].z + 0.5)) > 3.0 and Vector2(k).distance_to(Vector2(e[0].x, e[0].z)) > 1.5
			var milieu := Vector2(k) + Vector2(d2) * 2.5
			if ok and milieu.distance_to(autour) < note - 0.01:
				note = milieu.distance_to(autour)
				mieux = [Vector2(k) + Vector2(0.5, 0.5) + Vector2(d2) * 0.52, bout, y]
	if mieux.is_empty() or note > 24.0:
		return null
	var a2: Vector2 = mieux[0]
	var b2: Vector2 = mieux[1]
	var pied := l.sol(b2.x, b2.y)
	var a := Vector3(a2.x, float(mieux[2]) + 1.86, a2.y)
	var b := Vector3(b2.x, pied + 1.78, b2.y)
	var bois_ := bois._couleur(OuvrageMesh.Genre.POUTRE, Blocks.LOG)
	bois._cylindre(Vector3(b.x, pied - 0.4, b.z), b + Vector3(0, 0.12, 0), 0.055, 0.045, 7, bois_, OuvrageMesh.Genre.POUTRE)
	var fil := Color("e8dcc4").srgb_to_linear()
	fil.a = 0.0
	var pt := func(s: float) -> Vector3:
		return a.lerp(b, s) - Vector3(0, sin(s * PI) * 0.20, 0)
	for i in 8:
		bois._cylindre(pt.call(i / 8.0), pt.call((i + 1) / 8.0), 0.011, 0.011, 4, fil, OuvrageMesh.Genre.POUTRE)
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var normale := (b - a).cross(Vector3.UP).normalized()
	var h := l.tirage(floori(a.x), floori(a.z))
	for q in 3:
		var s0: float = [0.13, 0.42, 0.68][q]
		var s1: float = [0.36, 0.62, 0.90][q]
		var tombe: float = [0.98, 0.70, 0.86][q]
		var c := ETOFFES[(h + q) % ETOFFES.size()]
		var p := func(i: int, j: int) -> Vector3:
			var s := lerpf(s0, s1, i / 6.0)
			return pt.call(s) - Vector3(0, tombe * j / 5.0 * (1.0 + 0.03 * sin(i * 2.0)), 0) + normale * sin(i * 1.7 + q) * 0.035 * j / 5.0
		for j in 5:
			for i in 6:
				for v: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					pos.append(p.call(v.x, v.y))
					nrm.append(normale)
					col.append(c)
					uv.append(Vector2(v.x / 6.0, v.y / 5.0))
					uv2.append(Vector2.ZERO)
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = pos
	ar[Mesh.ARRAY_NORMAL] = nrm
	ar[Mesh.ARRAY_COLOR] = col
	ar[Mesh.ARRAY_TEX_UV] = uv
	ar[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return m


## Volets de bois peint, rabattus de part et d'autre des fenêtres qui donnent
## dehors.
static func _volets(l: Lieu, bois: OuvrageMesh, murs: Array[Vector3i], portes: Array) -> void:
	var peint := Color("6f938d").srgb_to_linear()
	peint.a = 0.0
	var poses := 0
	for p in murs:
		if l.b[p] != Blocks.GLASS or l.b.get(p + Vector3i.DOWN, -1) == Blocks.GLASS:
			continue
		for t: Vector3i in [COTES[0], COTES[1], COTES[2], COTES[3]]:
			var n := Vector3i(t.z, 0, -t.x)
			var q := p + t
			# Au bout de la fenêtre, un mur ; devant, le dehors.
			if not l.mur(q) or l.b[q] == Blocks.GLASS or not l.mur(p - t):
				continue
			for s: int in [1, -1]:
				var d := n * s
				if l.id(p + d) != Blocks.AIR or l.id(q + d) != Blocks.AIR or l.couvert(p.x + d.x, p.y, p.z + d.z) or not l.couvert(p.x - d.x, p.y, p.z - d.z):
					continue
				var battant := false
				for e: Array in portes:
					battant = battant or (e[1] == d and q == (e[0] as Vector3i) + (e[2] as Vector3i) * int(e[3]) + Vector3i(0, q.y - e[0].y, 0))
				if battant:
					continue
				if poses >= VOLETS_MAX:
					return
				poses += 1
				var haut := 1.0
				if l.b.get(p + Vector3i.UP, -1) == Blocks.GLASS:
					haut = 2.0
				var v := OuvrageMesh.new()
				v._allure = bois._allure
				for i in 2:
					var ton := 0.92 + 0.14 * i
					v._boite(Vector3(0.02 + i * 0.215, 0.03, 0.0), Vector3(0.225 + i * 0.215, haut - 0.03, 0.045), 1, Color(peint.r * ton, peint.g * ton, peint.b * ton, 0.0), OuvrageMesh.Genre.POUTRE)
				for y: float in [0.16, haut - 0.27]:
					v._boite(Vector3(0.035, y, 0.045), Vector3(0.425, y + 0.09, 0.07), 0, Color(peint.r * 0.86, peint.g * 0.86, peint.b * 0.86, 0.0), OuvrageMesh.Genre.POUTRE)
				var x := Vector3(t)
				var z := Vector3(d)
				# Un rien entrebâillé : rien n'est tiré au cordeau.
				var a := 0.10 + 0.16 * float(l.tirage(q.x * 5 + t.x, q.z * 5 + p.y + s) & 0xFF) / 255.0
				var o := Vector3(p) + Vector3(0.5, 0, 0.5) + x * 0.5 + z * 0.53
				var bx := (x * cos(a) + z * sin(a)).normalized()
				_joindre(bois, v, Transform3D(Basis(bx, Vector3.UP, z * cos(a) - x * sin(a)), o))


## Dehors, sous une fenêtre éclairée : là où sa lueur tombe.
static func _fenetres(t: Travail, l: Lieu, lampes: Array[Vector3i]) -> void:
	var places := []
	for p: Vector3i in l.b:
		if l.b[p] != Blocks.GLASS or not l.emprise.has(Vector2i(p.x, p.z)):
			continue
		var pres := INF
		for q in lampes:
			pres = minf(pres, Vector3(p).distance_to(Vector3(q)))
		if pres > 5.0:
			continue
		for d in COTES:
			if l.id(p + d) == Blocks.AIR and not l.couvert(p.x + d.x, p.y, p.z + d.z) and l.couvert(p.x - d.x, p.y, p.z - d.z):
				places.append([pres, Vector3(p) + Vector3(0.5, -0.15, 0.5) + Vector3(d) * 1.35])
	places.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	for e: Array in places:
		if t.lueurs.size() >= LUEURS_MAX:
			return
		var loin := true
		for q in t.lueurs:
			loin = loin and q.distance_to(e[1]) > 2.6
		if loin:
			t.lueurs.append(e[1])
