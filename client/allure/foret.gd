class_name ForetView
extends Node3D
## Arbres entiers, à toutes les distances où le terrain est montré : un
## maillage par essence et variante, instancié par région. Une fonction pure de
## la seed (les mêmes arbres que les blocs) ; un arbre entamé par un joueur
## montre ses blocs restants, un par un (tronc mince et boules). Les feuilles
## posées aussi, à toutes les distances : leur cube n'est jamais dessiné.

const REGION := 48 # multiple de WS.TREE_CELL
const MORCEAU_TRONC := Vector3(0.36, 1.0, 0.36) # sur PropMeshes.Kind.TRUNK
const TAILLE_MOYENNE := 5.0 # hauteur du tronc des maillages (blocs)
const CLE_BOULE := 1000
const CLE_TRONC := 1001
const CLE_FEUILLE := 1003 # feuille posée par un joueur

var world: World
var player: Node3D
var allure: Allure
var _jobs_max: int = VisualSettings.get_value("relief_jobs")
var _regions := {} # Vector2i -> Node3D
var _jobs := {}
var _dirty := {}
var arbres := 0


func _ready() -> void:
	world.block_changed.connect(_on_block_changed)


func _exit_tree() -> void:
	for k: Vector2i in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()


static func cle(x: int, z: int) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(x, REGION), WorldFeatures.cell_of(z, REGION))


func is_idle() -> bool:
	return _jobs.is_empty() and _dirty.is_empty()


func _on_block_changed(p: Vector3i, _id: int) -> void:
	var r := WS.TREE_CROWN_RADIUS
	for dx: int in [-r, r]:
		for dz: int in [-r, r]:
			var k := cle(p.x + dx, p.z + dz)
			if _regions.has(k) or _jobs.has(k):
				_dirty[k] = true


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return
	for k: Vector2i in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[k][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
			_montrer(k, _jobs[k][1])
			_jobs.erase(k)
	# Filet de sécurité : jamais d'arbre là où le terrain n'est pas dessiné (le
	# shader les fait pousser bien avant, voir al_pousse).
	var at := Vector2(player.global_position.x, player.global_position.z)
	for k: Vector2i in _regions:
		var o: Vector3 = _regions[k].position
		_regions[k].visible = at.distance_to(Vector2(o.x, o.z)) < WS.VIEW_DISTANCE + REGION * 0.5
	var c := cle(floori(player.global_position.x), floori(player.global_position.z))
	var rayon := ceili(float(WS.VIEW_DISTANCE) / REGION)
	for k: Vector2i in _regions.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > rayon + 1:
			_regions[k].queue_free()
			_regions.erase(k)
	for k: Vector2i in _dirty.keys():
		if not _jobs.has(k) and _jobs.size() < _jobs_max + 2:
			_dirty.erase(k)
			_lancer(k)
	for r in rayon + 1:
		for z in range(-r, r + 1):
			for x in ([-r, r] if absi(z) != r else range(-r, r + 1)):
				var k := c + Vector2i(x, z)
				if _jobs.size() < _jobs_max and not _regions.has(k) and not _jobs.has(k):
					_lancer(k)


func _lancer(k: Vector2i) -> void:
	var out := {}
	var shape := world.shape
	var edits := world.edits
	var a := allure
	_jobs[k] = [WorkerThreadPool.add_task(func() -> void: planter(shape, edits, a, k, out)), out]


## Arbres de la région `k` : clé (essence × 2 + variante, ou CLE_…) -> tampon.
static func planter(shape: WorldShape, edits: ChunkEdits, a: Allure, k: Vector2i, out: Dictionary) -> void:
	var travail := {}
	var n := REGION / WS.TREE_CELL
	var r := WS.TREE_CROWN_RADIUS
	for cz in range(k.y * n, k.y * n + n):
		for cx in range(k.x * n, k.x * n + n):
			var t := WorldFeatures.tree_cell(shape, cx, cz)
			if t.w == 0:
				continue
			var lo := Vector3i(t.x - r, t.z, t.y - r)
			var hi := Vector3i(t.x + r, t.w + 1, t.y + r)
			if edits.has_edits_in(lo, hi) and _entame(shape, edits, t, travail):
				continue
			var h := WorldFeatures.hash2(WS.PROPS_SEED_SALT, t.x, t.y)
			var h2 := WorldFeatures.hash2(WS.PROPS_SEED_SALT + 1, t.x, t.y)
			var contree := shape.column(t.x, t.y).y
			var e := a.essence(contree, h & 0xFFFF)
			var taille := float(t.w - t.z) / TAILLE_MOYENNE
			var large := taille * lerpf(0.90, 1.14, float(h2 & 0xFF) / 255.0)
			var penche := lerpf(0.0, 0.09, float((h2 >> 8) & 0xFF) / 255.0)
			var vers := float((h2 >> 16) & 0xFF) / 255.0 * TAU
			var b := Basis(Vector3(cos(vers), 0.0, sin(vers)), penche) \
				* Basis(Vector3.UP, float((h >> 10) & 0x3FF) / 1024.0 * TAU).scaled(Vector3(large, taille, large))
			var x := t.x + 0.5
			var z := t.y + 0.5
			_ajouter(travail, e * 2 + (h2 >> 24) % 2, Transform3D(b, Vector3(x, ReliefMesh.surface_y(shape, x, z), z)),
				a.teinte_arbre(contree, h2))
	var posees := {}
	var coin := k * REGION
	var modifs := edits.collect_columns(coin, coin + Vector2i.ONE * (REGION - 1))
	for p: Vector3i in modifs:
		if modifs[p] == Blocks.LEAVES:
			SurfaceProps._append_blob(SurfaceProps.seed_of(shape), p, posees)
	if not posees.is_empty():
		travail[CLE_FEUILLE] = posees[PropMeshes.Kind.LEAF_BLOB]
	for cle_: int in travail:
		out[cle_] = PackedFloat32Array(travail[cle_])


## Arbre touché par une modification : vrai s'il manque un de ses blocs, et
## alors ses blocs restants sont ajoutés un par un.
static func _entame(shape: WorldShape, edits: ChunkEdits, t: Vector4i, travail: Dictionary) -> bool:
	var restes: Array[Vector3i] = []
	var manque := false
	var r := WS.TREE_CROWN_RADIUS
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var span := WorldFeatures.tree_span_in(t, t.x + dx, t.y + dz, 0)
			for y in range(span.x, span.y):
				var p := Vector3i(t.x + dx, y, t.y + dz)
				if SurfaceProps._block(shape, edits, p) == Blocks.LOG:
					restes.append(p)
				else:
					manque = true
			for y in range(span.z, span.w):
				var p := Vector3i(t.x + dx, y, t.y + dz)
				var attendu := shape.block_at(p.x, p.y, p.z) == Blocks.LEAVES
				if not attendu:
					continue
				if SurfaceProps._block(shape, edits, p) == Blocks.LEAVES:
					restes.append(p)
				else:
					manque = true
	if not manque:
		return false
	for p in restes:
		if p.x == t.x and p.z == t.y and p.y < t.w:
			_ajouter(travail, CLE_TRONC, Transform3D(Basis.from_scale(MORCEAU_TRONC), Vector3(p.x + 0.5, p.y, p.z + 0.5)),
				Color(1, 1, 1, 1))
		elif (p.x + p.y + p.z) % 2 == 0:
			_ajouter(travail, CLE_BOULE, Transform3D(Basis.from_scale(Vector3.ONE * 0.95), Vector3(p) + Vector3.ONE * 0.5),
				Color(0, 0, 0, 1))
	return true


static func _ajouter(out: Dictionary, k: int, t: Transform3D, c: Color) -> void:
	if not out.has(k):
		out[k] = []
	SurfaceProps._append(out, k, t, c)


func _montrer(k: Vector2i, plan: Dictionary) -> void:
	if _regions.has(k):
		_regions[k].queue_free()
	var node := Node3D.new()
	node.position = Vector3((k.x + 0.5) * REGION, WS.SEA_LEVEL, (k.y + 0.5) * REGION)
	add_child(node)
	_regions[k] = node
	var loin := allure.distance_arbre_loin()
	for c: int in plan:
		var tampon: PackedFloat32Array = plan[c]
		# Origines ramenées à celle de la région (précision et tri).
		for i in range(0, tampon.size(), SurfaceProps.FLOATS_PER_INSTANCE):
			tampon[i + 3] -= node.position.x
			tampon[i + 7] -= node.position.y
			tampon[i + 11] -= node.position.z
		if c == CLE_FEUILLE:
			_instances(node, tampon, allure.maillage_vegetal(PropMeshes.Kind.LEAF_BLOB), allure.matiere_vegetaux(), 0.0, loin)
			_instances(node, tampon, allure.maillage_vegetal(PropMeshes.Kind.LEAF_BLOB_FAR), allure.matiere_vegetaux(), loin, 0.0)
			continue
		if c >= CLE_BOULE:
			_instances(node, tampon, allure.maillage_vegetal(PropMeshes.Kind.LEAF_BLOB_FAR if c == CLE_BOULE
				else PropMeshes.Kind.TRUNK), allure.matiere_vegetaux(), 0.0, 0.0)
			continue
		arbres += tampon.size() / SurfaceProps.FLOATS_PER_INSTANCE
		var mm := _instances(node, tampon, allure.maillage_arbre(c / 2, c % 2, false), allure.matiere_arbre(), 0.0, loin)
		_instances(node, tampon, allure.maillage_arbre(c / 2, c % 2, true), allure.matiere_arbre(), loin, 0.0)
		mm.name = "Arbres_%d" % c


func _instances(node: Node3D, tampon: PackedFloat32Array, mesh: Mesh, mat: Material, debut: float, fin: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = tampon.size() / SurfaceProps.FLOATS_PER_INSTANCE
	mm.buffer = tampon
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_begin = debut
	mmi.visibility_range_end = fin
	node.add_child(mmi)
	return mmi
