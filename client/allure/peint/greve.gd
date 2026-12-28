extends Node3D
## La grève : ce que la mer, ou quelqu'un, a laissé sur le sable. Partout, de
## loin en loin, une souche blanchie, un long tronc, des flotteurs de pêche et
## leur cordage. Sur la plage la plus proche de l'arrivée, un accueil : une
## perche à rubans d'un côté, la souche et les flotteurs de l'autre.
##
## Jamais de rocher ni de tas de pierres seul : ceux-là veulent dire quelque
## chose (le filon). Rien près d'une pierre de chemin ne le trahit non plus : la
## perche n'est qu'à l'arrivée. Décor sans collision, jamais dans le monde ni
## dans la sauvegarde ; fonction pure de la seed, calculée dans un thread ; tout
## s'efface où l'on creuse ou bâtit.

const Roches := preload("res://client/allure/peint/roches.gd")
const Contact := preload("res://client/allure/peint/contact.gd")
const Filon := preload("res://client/allure/peint/filon.gd")

enum Sorte { SOUCHE, TRONC, FLOTTEURS, PERCHE }
const RAYON_TRONC := 2.0
const BOUTS: Array[float] = [-2.0, 2.2] # bouts d'un tronc couché, le long

const CASE := 44 # une trouvaille au plus par carré de ce côté (blocs)
const PART := 72 # pour cent des carrés qui en ont une, s'ils ont du sable
const PORTEE := 100.0 # autour du joueur
const ESSAIS := 14
const ROCHER := 1.9 # demi-longueur d'un rocher de filon : rien ne le touche
const RIVAGE_MAX := 96 # l'arrivée est plus loin de la mer : pas d'accueil
const ARRIVEE := Vector2i(1 << 24, 0) # clé de l'accueil, parmi celles des carrés
## [sorte, le long de l'eau, vers la terre] depuis le bord de l'eau le plus
## proche de l'arrivée.
const ACCUEIL := [[Sorte.PERCHE, 6.0, 4.5], [Sorte.SOUCHE, -5.0, 3.0], [Sorte.FLOTTEURS, -8.5, 4.5], [Sorte.TRONC, 11.0, 2.5]]
const HAUT_MIN := 0.85 # au-dessus de la mer
const HAUT_MAX := 3.4
const PENTE_MAX := 0.95 # dénivelé à 1,6 bloc
const BLANCHI: Array[Color] = [Color("dccfb8"), Color("d2c4ae"), Color("e2d3ba")]
const RUBANS: Array[Color] = [Color("e6705a"), Color("f3e3c4"), Color("5f9fa8")]
const VERRES: Array[Color] = [Color("e0703c"), Color("5fa396"), Color("f0e0c0"), Color("d9954a"), Color("4f8791")]

var world: World
var player: Node3D
var rochers: VeinField # les rochers des filons montrés autour du joueur
var matiere: Material
var matiere_etoffe: Material
var matiere_contact: Material
var _tache := -1
var _pieces: Array = [] # résultat de la tâche en cours
var _cle := Vector2i.ZERO
var _accueil: Array = [] # lieux_accueil, écrits une fois par la première tâche
var _faits := {} # Vector2i -> Node3D


func _ready() -> void:
	world.block_changed.connect(_on_block_changed)
	if rochers != null:
		rochers.rocks_changed.connect(_revoir_tout)


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


func prete() -> bool:
	return _tache < 0 and player != null and _manquante() == Vector2i.MAX


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_montrer(_cle, _pieces)
	for k: Vector2i in _faits.keys():
		if k != ARRIVEE and _loin(k) > PORTEE * 1.3:
			(_faits[k] as Node).queue_free()
			_faits.erase(k)
	var k := _manquante()
	if k == Vector2i.MAX:
		return
	_cle = k
	_pieces = []
	var out := _pieces
	var shape := world.shape
	var lieux := _accueil
	_tache = WorkerThreadPool.add_task(func() -> void:
		if k == ARRIVEE:
			lieux.append_array(lieux_accueil(shape))
		calculer(out, shape, k, lieux))


func _loin(k: Vector2i) -> float:
	return Vector2(player.global_position.x, player.global_position.z).distance_to((Vector2(k) + Vector2(0.5, 0.5)) * CASE)


## Le prochain carré à remplir : l'accueil, puis le plus proche.
func _manquante() -> Vector2i:
	if not _faits.has(ARRIVEE):
		return ARRIVEE
	var c := Vector2i(floori(player.global_position.x / CASE), floori(player.global_position.z / CASE))
	var r := ceili(PORTEE / CASE)
	var mieux := Vector2i.MAX
	var d2 := PORTEE
	for z in range(-r, r + 1):
		for x in range(-r, r + 1):
			var k := c + Vector2i(x, z)
			if not _faits.has(k) and _loin(k) < d2:
				d2 = _loin(k)
				mieux = k
	return mieux


func _montrer(k: Vector2i, pieces: Array) -> void:
	var n := Node3D.new()
	for e: Dictionary in pieces:
		var o := Node3D.new()
		o.position = e["place"]
		o.rotation.y = e["tour"]
		o.set_meta("rayon", e["rayon"])
		for m: Array in [[e["maillage"], matiere, true], [e["etoffe"], matiere_etoffe, true], [e["ombre"], matiere_contact, false]]:
			if m[0] == null:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = m[0]
			mi.material_override = m[1]
			mi.visibility_range_end = PORTEE
			if not m[2]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.transform = o.transform.affine_inverse() # l'ombre est déjà à sa place
			o.add_child(mi)
		n.add_child(o)
	add_child(n)
	_faits[k] = n
	_revoir(n)


func _revoir_tout(_rocher: Dictionary) -> void:
	for k: Vector2i in _faits:
		_revoir(_faits[k])


## Vrai si le sol est d'origine sous toute la pièce posée en `t` : couché, un tronc dépasse
## de son rond, et son bout serait en l'air au-dessus d'un trou.
static func repose(edits: ChunkEdits, shape: WorldShape, t: Transform3D, rayon: float) -> bool:
	return Filon.intact(edits, shape, t.origin, rayon) and (rayon < RAYON_TRONC
		or BOUTS.all(func(x: float) -> bool: return Filon.intact(edits, shape, t * Vector3(x, 0, 0), 0.5)))


## Une chose se voit si rien n'a été pris ni posé là, et si aucun rocher d'un
## filon n'y est déjà.
func _revoir(n: Node3D) -> void:
	for o: Node3D in n.get_children():
		var rayon: float = o.get_meta("rayon")
		var libre := repose(world.edits, world.shape, o.transform, rayon)
		if rochers != null:
			for c: Vector2i in rochers.nodes:
				libre = libre and (Vector2(c) + Vector2(0.5, 0.5)).distance_to(Vector2(o.position.x, o.position.z)) > rayon + ROCHER
		o.visible = libre


func _on_block_changed(pos: Vector3i, _id: int) -> void:
	for k: Vector2i in _faits:
		if k != ARRIVEE and maxf(absf(pos.x - (k.x + 0.5) * CASE), absf(pos.z - (k.y + 0.5) * CASE)) > CASE:
			continue # bien plus loin que ses trouvailles : à chaque bloc qui change, cela compte
		for o: Node3D in (_faits[k] as Node).get_children():
			if Vector2(o.position.x - pos.x - 0.5, o.position.z - pos.z - 0.5).length() < float(o.get_meta("rayon")) + 1.5:
				_revoir(_faits[k])
				break


# --- Calcul (thread) ----------------------------------------------------------------

## Trouvailles du carré `k` (ou de l'accueil) : fonction pure de la seed.
## `accueil` : lieux_accueil(shape), cherchés une seule fois.
static func calculer(out: Array, shape: WorldShape, k: Vector2i, accueil: Array) -> void:
	var graine := WorldShape.derive_seed(shape.world_seed, WS.SHORE_DECOR_SALT)
	if k == ARRIVEE:
		for i in accueil.size():
			out.append(_piece(shape, accueil[i][0], accueil[i][1], WorldFeatures.hash2(graine, i, 77)))
		return
	var h := WorldFeatures.hash2(graine, k.x, k.y)
	if h % 100 >= PART:
		return
	for i in ESSAIS:
		var g := WorldFeatures.hash2(graine + 1 + i, k.x, k.y)
		var p := (Vector2(k) + Vector2(float(g & 0xFFFF) / 65536.0, float((g >> 16) & 0xFFFF) / 65536.0)) * CASE
		if not bon(shape, p):
			continue
		for e: Array in accueil:
			if (e[1] as Vector2).distance_to(p) < 14.0:
				return # l'accueil suffit
		out.append(_piece(shape, [Sorte.SOUCHE, Sorte.TRONC, Sorte.FLOTTEURS][(h >> 8) % 3], p, g))
		return


## Où se posent les choses de l'accueil : [sorte, place (x, z)] ; vide si la mer
## est trop loin de l'arrivée.
static func lieux_accueil(shape: WorldShape) -> Array:
	var out := []
	var depart := shape.find_spawn_point()
	var rive := AllureOutils.rivage(shape, depart, RIVAGE_MAX)
	if is_nan(rive.x):
		return out
	var bord := Vector2(rive.x, rive.z)
	var terre := (Vector2(depart.x, depart.z) - bord).normalized()
	for e: Array in ACCUEIL:
		var but := bord + terre.orthogonal() * float(e[1]) + terre * float(e[2])
		var mieux := Vector2(NAN, 0)
		for i in 40: # en spirale autour de la place voulue
			var p := but + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 0.85
			var libre := bon(shape, p) and p.distance_to(Vector2(depart.x, depart.z)) > 3.0
			for f: Array in out:
				libre = libre and p.distance_to(f[1]) > 3.2
			if libre:
				mieux = p
				break
		if not is_nan(mieux.x):
			out.append([e[0], mieux])
	return out


## Vrai sur du sable sec, presque plat, à découvert, au bord de la mer.
static func bon(shape: WorldShape, p: Vector2) -> bool:
	var c := shape.column(floori(p.x), floori(p.y))
	if c.z != Blocks.SAND or c.x > WS.SEA_LEVEL + ceili(HAUT_MAX):
		return false
	var h := ReliefMesh.surface_y(shape, p.x, p.y)
	if h < WS.SEA_LEVEL + HAUT_MIN or h > WS.SEA_LEVEL + HAUT_MAX:
		return false
	return Filon._pente(shape, p) <= PENTE_MAX and shape.block_at(floori(p.x), c.x + 1, floori(p.y)) == Blocks.AIR


static func _piece(shape: WorldShape, sorte: Sorte, p: Vector2, h: int) -> Dictionary:
	var g := float(h & 0xFF) / 255.0
	# Le bois se couche en travers de la pente, comme l'eau l'a roulé.
	var pente := Vector2(ReliefMesh.surface_y(shape, p.x + 1.5, p.y) - ReliefMesh.surface_y(shape, p.x - 1.5, p.y),
		ReliefMesh.surface_y(shape, p.x, p.y + 1.5) - ReliefMesh.surface_y(shape, p.x, p.y - 1.5))
	var tour := -pente.angle() + PI * 0.5 + lerpf(-0.45, 0.45, g) + (PI if h & 0x100 else 0.0)
	var rayon: float = {Sorte.SOUCHE: 1.6, Sorte.TRONC: RAYON_TRONC, Sorte.FLOTTEURS: 1.0, Sorte.PERCHE: 0.8}[sorte]
	var axes: Vector2 = {Sorte.SOUCHE: Vector2(2.1, 1.0), Sorte.TRONC: Vector2(2.7, 0.75), Sorte.FLOTTEURS: Vector2(1.05, 0.9), Sorte.PERCHE: Vector2(0.75, 0.7)}[sorte]
	return {"sorte": sorte, "place": Vector3(p.x, ReliefMesh.surface_y(shape, p.x, p.y) - 0.04, p.y), "tour": tour, "rayon": rayon,
		"maillage": maillage(sorte, h), "etoffe": _rubans() if sorte == Sorte.PERCHE else null,
		"ombre": Filon._ombre(shape, p, axes, tour)}


static func maillage(sorte: Sorte, h: int) -> ArrayMesh:
	var a := ArbreMesh.new(40 + sorte * 7 + (h >> 12) % 3)
	var r := Roches.new(90 + sorte)
	r.haut = 1.6
	match sorte:
		Sorte.SOUCHE:
			_souche(a, BLANCHI[(h >> 9) % BLANCHI.size()])
		Sorte.TRONC:
			_tronc(a, BLANCHI[(h >> 9) % BLANCHI.size()])
		Sorte.FLOTTEURS:
			_flotteurs(a, r, h)
		Sorte.PERCHE:
			_perche(a, r)
	for i in a.pos.size():
		r._s(a.pos[i], a.nrm[i], a.col[i], Vector2.ZERO)
	return r.maillage()


## Une souche renversée, ses racines en l'air : de loin, une main ouverte.
static func _souche(a: ArbreMesh, bois: Color) -> void:
	a.tige([Vector3(-1.35, 0.20, -0.12), Vector3(-1.30, 0.26, -0.11), Vector3(-0.55, 0.33, 0.0), Vector3(0.30, 0.42, 0.05), Vector3(0.85, 0.50, 0.08), Vector3(1.02, 0.52, 0.10)],
		[0.02, 0.25, 0.29, 0.34, 0.44, 0.05], 9, bois)
	a.tige([Vector3(-0.60, 0.38, 0.0), Vector3(-0.85, 0.85, 0.22), Vector3(-0.98, 1.10, 0.38)], [0.10, 0.06, 0.015], 5, bois)
	for k in 8:
		var t := TAU * (k + a.rng.randf() * 0.5) / 8.0
		var d := Vector3(0.0, sin(t), cos(t))
		var l := a.rng.randf_range(0.62, 1.15) * (0.55 if d.y < -0.2 else 1.0)
		var o := Vector3(0.82, 0.52, 0.09)
		var fuite := Vector3(a.rng.randf_range(0.15, 0.45), 0.0, 0.0)
		a.tige([o, o + d * l * 0.42 + fuite * 0.4, o + d * l * 0.78 + fuite + Vector3(0, 0.05, 0), o + d * l + fuite * 0.7 + Vector3(0, 0.02, a.rng.randf_range(-0.14, 0.14))],
			[0.22, 0.13, 0.075, 0.015], 6, bois.lerp(Color("b59f86"), 0.25))


## Un long tronc poli, ses branches cassées.
static func _tronc(a: ArbreMesh, bois: Color) -> void:
	a.tige([Vector3(-2.25, 0.02, 0.20), Vector3(-2.10, 0.12, 0.17), Vector3(-1.0, 0.19, -0.04), Vector3(0.2, 0.22, 0.05), Vector3(1.4, 0.20, -0.08), Vector3(2.15, 0.34, -0.22), Vector3(2.55, 0.62, -0.30)],
		[0.02, 0.20, 0.24, 0.21, 0.16, 0.10, 0.02], 9, bois)
	a.tige([Vector3(0.35, 0.30, 0.02), Vector3(0.62, 0.78, 0.22), Vector3(0.72, 1.20, 0.30), Vector3(0.95, 1.42, 0.26)], [0.10, 0.07, 0.045, 0.012], 6, bois)
	a.tige([Vector3(1.05, 0.26, -0.05), Vector3(1.40, 0.62, -0.36), Vector3(1.55, 0.92, -0.62)], [0.08, 0.05, 0.012], 5, bois)
	a.tige([Vector3(-0.75, 0.24, 0.0), Vector3(-1.02, 0.42, 0.48), Vector3(-1.05, 0.30, 0.92)], [0.08, 0.05, 0.012], 5, bois)


## Flotteurs de pêche, à demi pris dans le sable, et leur cordage en rond.
static func _flotteurs(a: ArbreMesh, r: Roches, h: int) -> void:
	var places: Array = [[0.62, 0.10, 0.27], [0.18, 0.62, 0.21], [-0.52, -0.42, 0.19], [0.98, 0.58, 0.15], [-0.18, -0.72, 0.13]]
	for i in places.size():
		var e: Array = places[i]
		_boule(r, Vector3(e[0], float(e[2]) * 0.62, e[1]), float(e[2]), VERRES[(i + h % 5) % VERRES.size()])
	var corde := Color("d0b07a")
	var pts: Array[Vector3] = []
	for i in 30: # lové, puis il file vers les flotteurs
		var u := float(i) / 29.0
		var t := u * TAU * 2.6
		var ray := lerpf(0.42, 0.24, u)
		pts.append(Vector3(-0.28 + cos(t) * ray, 0.045 + 0.075 * floorf(u * 2.6), 0.18 + sin(t) * ray))
	pts.append(Vector3(0.20, 0.06, 0.02))
	pts.append(Vector3(0.52, 0.05, 0.16))
	var rayons: Array[float] = []
	for i in pts.size():
		rayons.append(0.034)
	a.tige(pts, rayons, 4, corde)


## Une perche plantée dans quelques galets ; ses rubans sont à part (_rubans).
static func _perche(a: ArbreMesh, r: Roches) -> void:
	var bois := Color("cbb596")
	a.tige([Vector3(0, -0.5, 0), Vector3(0.0, 0.0, 0), Vector3(0.05, 1.15, 0.03), Vector3(-0.02, 2.30, 0.0), Vector3(0.10, 3.45, 0.04), Vector3(0.12, 3.55, 0.05)],
		[0.085, 0.080, 0.068, 0.055, 0.040, 0.005], 7, bois)
	a.tige([Vector3(0.05, 2.78, 0.0), Vector3(0.05, 2.90, 0.0)], [0.075, 0.075], 7, Color("d0b07a")) # la ligature
	var teintes: Array[Color] = [Color("cdbfae"), Color("b8b0a5"), Color("dccdb6")]
	for i in 6:
		var t := TAU * i / 6.0 + 0.4
		var g := 0.20 + 0.055 * ((i * 5) % 4)
		var o := Vector3(cos(t) * 0.27, g * 0.30, sin(t) * 0.27)
		_boule(r, o, g, teintes[i % 3], Vector3(1.15, 0.62, 0.95), t)


static func _boule(r: Roches, o: Vector3, rayon: float, c: Color, axes := Vector3.ONE, tour := 0.0) -> void:
	var ico: Array = PropMeshes._icosphere(1)
	var b := Basis(Vector3.UP, tour)
	var k := c.srgb_to_linear()
	k.a = 0.0
	for f: Variant in ico[1]:
		var t: Array[Vector3] = []
		for i in 3:
			t.append((ico[0][f[i]] as Vector3).normalized())
		if (t[2] - t[0]).cross(t[1] - t[0]).dot(t[0]) < 0.0:
			t = [t[0], t[2], t[1]]
		for d in t:
			r._s(o + b * (d * axes * rayon), (b * (d / axes)).normalized(), k, Vector2.ZERO)


## Trois rubans passés au haut de la perche, que le vent porte (etoffe.gdshader).
static func _rubans() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const PANS := 10
	for q in RUBANS.size():
		var vers := Vector3(1.0, 0.0, 0.28 * (q - 1)).normalized()
		var l: float = [1.45, 1.10, 1.30][q]
		var large: float = [0.115, 0.095, 0.105][q]
		var attache := Vector3(0.10, 3.32 - q * 0.21, 0.04)
		var pt := func(i: int, s: float) -> Vector3:
			var u := float(i) / PANS
			var p := attache + vers * l * (0.86 * u) - Vector3(0, l * (0.10 * u + 0.42 * u * u), 0)
			p += vers.cross(Vector3.UP) * 0.10 * u * sin(u * 7.0 + q * 2.0)
			return p + Vector3(0.0, 1.0, 0.0).slerp(vers.cross(Vector3.UP), 0.25 + 0.25 * sin(u * 4.0 + q)) * s * large
		st.set_color(RUBANS[q])
		st.set_uv2(Vector2.ZERO)
		for i in PANS:
			var n: Vector3 = ((pt.call(i + 1, 0.0) as Vector3) - pt.call(i, 0.0)).cross((pt.call(i, 1.0) as Vector3) - pt.call(i, -1.0)).normalized()
			st.set_normal(n)
			for v: Vector2 in [Vector2(0, -1), Vector2(1, 1), Vector2(0, 1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 1)]:
				st.set_uv(Vector2(v.y * 0.5 + 0.5, float(i + v.x) / PANS))
				st.add_vertex(pt.call(i + int(v.x), v.y))
	return st.commit()
