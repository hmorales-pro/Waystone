class_name ReliefView
extends Node3D
## Affiche le relief sans cubes et les ouvrages des joueurs autour du joueur
## local, et porte les collisions du sol (près de lui). Calcul dans des threads.
## Les matériaux viennent de l'allure (client/allure/).

const LAYER := 1
const AIM_LAYER := 1 << 9
const COLLISION_RADIUS := 2
const JOBS_MAX := 6
const APPLY_PER_FRAME := 6

## Format des trois données de sommet du terrain (voir ReliefMesh).
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
	| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
	| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)

var allure: Allure
var world: World
var player: Node3D
var radius := WS.VIEW_DISTANCE / ReliefMesh.SIZE
var _chunks := {} # Vector2i -> {node, body, relief}
var _jobs := {}
var _dirty := {}
var usec_total := 0
var usec_max := 0
var built := 0
var tris := 0


func _ready() -> void:
	ReliefMesh.prepare()
	world.block_changed.connect(_on_block_changed)
	if allure == null:
		allure = VisualSettings.allure()
	# Tout est dessiné par les allures : le terrain voxel (sol, eau, blocs, un
	# maillage par cube) ne sert plus qu'aux collisions et à la visée.
	world.visible = not allure.terrain_cache()


func _exit_tree() -> void:
	for k: Vector2i in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()


func _on_block_changed(pos: Vector3i, _id: int) -> void:
	# Un ouvrage dépend des blocs jusqu'à OuvrageMesh.PORTEE colonnes de lui.
	var r := OuvrageMesh.PORTEE
	for dz: int in [-r, 0, r]:
		for dx: int in [-r, 0, r]:
			var k := key_of(pos.x + dx, pos.z + dz)
			if _chunks.has(k) or _jobs.has(k):
				_dirty[k] = true


static func key_of(x: int, z: int) -> Vector2i:
	return Vector2i(floori(x / 16.0), floori(z / 16.0))


func is_ready_at(p: Vector3) -> bool:
	for d: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
		var k := key_of(floori(p.x + d.x), floori(p.z + d.y))
		if WorldShape.is_inside(k.x * 16, k.y * 16) and (not _chunks.has(k) or _chunks[k]["body"] == null):
			return false
	return true


func is_idle() -> bool:
	return _jobs.is_empty() and _dirty.is_empty()


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return
	var center := key_of(floori(player.global_position.x), floori(player.global_position.z))
	var applied := 0
	for k: Vector2i in _jobs.keys():
		if applied < APPLY_PER_FRAME and WorkerThreadPool.is_task_completed(_jobs[k][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
			_apply(k, _jobs[k][1])
			_jobs.erase(k)
			applied += 1
	for k: Vector2i in _chunks.keys():
		if _far(k, center) > radius + 1:
			_chunks[k]["node"].queue_free()
			_chunks.erase(k)
	for k: Vector2i in _dirty.keys():
		if not _jobs.has(k):
			_dirty.erase(k)
			_start(k)
	for r in radius + 1:
		if _jobs.size() >= JOBS_MAX:
			break
		for z in range(-r, r + 1):
			for x in ([-r, r] if absi(z) != r else range(-r, r + 1)):
				var k := center + Vector2i(x, z)
				if _jobs.size() < JOBS_MAX and x * x + z * z <= (radius + 0.5) * (radius + 0.5) and not _chunks.has(k) \
						and not _jobs.has(k) and WorldShape.is_inside(k.x * 16, k.y * 16):
					_start(k)
	for z in range(-COLLISION_RADIUS, COLLISION_RADIUS + 1):
		for x in range(-COLLISION_RADIUS, COLLISION_RADIUS + 1):
			var k := center + Vector2i(x, z)
			if _chunks.has(k) and _chunks[k]["body"] == null:
				_add_body(_chunks[k])


static func _far(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _start(k: Vector2i) -> void:
	var job := ReliefMesh.new()
	var shape := world.shape
	var edits := world.edits
	_jobs[k] = [WorkerThreadPool.add_task(func() -> void: job.build(shape, edits, k)), job]


func _apply(k: Vector2i, job: ReliefMesh) -> void:
	usec_total += job.usec
	usec_max = maxi(usec_max, job.usec)
	built += 1
	var node := Node3D.new()
	node.position = Vector3(k.x * 16, 0, k.y * 16)
	if not job.pos.is_empty():
		var mesh := ArrayMesh.new()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = job.pos
		a[Mesh.ARRAY_NORMAL] = job.nrm
		a[Mesh.ARRAY_COLOR] = job.col
		a[Mesh.ARRAY_TEX_UV] = job.uv
		a[Mesh.ARRAY_CUSTOM0] = job.cu0.to_byte_array()
		a[Mesh.ARRAY_CUSTOM1] = job.cu1.to_byte_array()
		a[Mesh.ARRAY_CUSTOM2] = job.cu2.to_byte_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, FORMAT)
		mesh.surface_set_material(0, allure.matiere_relief())
		var denivele := mesh.get_aabb().size.y
		if not job.wpos.is_empty():
			var w := []
			w.resize(Mesh.ARRAY_MAX)
			var up := PackedVector3Array()
			up.resize(job.wpos.size())
			up.fill(Vector3.UP)
			w[Mesh.ARRAY_VERTEX] = job.wpos
			w[Mesh.ARRAY_NORMAL] = up
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w)
			mesh.surface_set_material(1, allure.matiere_eau())
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if not allure.ombre_du_relief(denivele):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	if job.ouvrage != null:
		var m := job.ouvrage.maillage(allure)
		if m != null:
			var mo := MeshInstance3D.new()
			mo.name = "Ouvrages"
			mo.mesh = m
			node.add_child(mo)
		for f in job.ouvrage.foyers:
			var fumee := allure.fumee(f)
			if fumee != null:
				node.add_child(fumee)
		if allure.terrain_cache():
			var cubes := _cubes(job)
			if cubes != null:
				node.add_child(cubes)
		job.ouvrage = null
	# Les tableaux du dessin ne servent plus (la carte graphique a sa copie).
	job.liberer_dessin()
	add_child(node)
	var had_body := false
	if _chunks.has(k):
		had_body = _chunks[k]["body"] != null
		_chunks[k]["node"].queue_free()
	_chunks[k] = {"node": node, "body": null, "relief": job}
	if had_body:
		_add_body(_chunks[k])


## Blocs du carré qu'aucune allure ne redessine (totem, établi, pierres de
## chemin, feutre, bloc inconnu…), avec les mêmes cubes que le terrain voxel.
func _cubes(job: ReliefMesh) -> MeshInstance3D:
	var la := {}
	var bas := WS.WORLD_HEIGHT
	var haut := 0
	for p: Vector3i in job.ed:
		var c := p - Vector3i(job.x0, 0, job.z0)
		if c.x < 0 or c.z < 0 or c.x >= ReliefMesh.SIZE or c.z >= ReliefMesh.SIZE or not en_cube(job.ed[p]):
			continue
		la[c] = job.ed[p]
		bas = mini(bas, p.y)
		haut = maxi(haut, p.y)
	if la.is_empty():
		return null
	# Le mesher demande une bordure d'une case vide autour des données.
	var cases := VoxelBuffer.new()
	cases.create(ReliefMesh.SIZE + 2, haut - bas + 3, ReliefMesh.SIZE + 2)
	for c: Vector3i in la:
		cases.set_voxel(la[c], c.x + 1, c.y - bas + 1, c.z + 1, VoxelBuffer.CHANNEL_TYPE)
	var mesher := VoxelMesherBlocky.new()
	mesher.library = BlockLibrary.get_shared_library()
	var mi := MeshInstance3D.new()
	mi.name = "Cubes"
	mi.mesh = mesher.build_mesh(cases, BlockLibrary.get_shared_materials())
	mi.position.y = bas
	return mi


## Vrai pour un bloc que seul son cube montre.
static func en_cube(id: int) -> bool:
	return Blocks.is_solid(id) and id != Blocks.LEAVES and not ReliefMesh.is_relief(id) and not OuvrageMesh.DESSINES.has(id)


func _add_body(c: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER | AIM_LAYER
	body.collision_mask = 0
	var job: ReliefMesh = c["relief"]
	if not job.pos.is_empty():
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(job.pos)
		var cs := CollisionShape3D.new()
		cs.shape = sh
		body.add_child(cs)
	body.set_meta("relief", job)
	c["node"].add_child(body)
	c["body"] = body


## Hauteur montrée du sol en (x, z) quand la grille y met un sol à `y_bloc`
## (dessus d'un bloc) : la surface dessinée si c'est le sol d'origine intact,
## sinon `y_bloc`. Affichage seulement (bêtes, traces, objets posés).
func montre_y(x: float, z: float, y_bloc: float) -> float:
	var c: Variant = _chunks.get(key_of(floori(x), floori(z)))
	if c == null:
		return y_bloc
	var job: ReliefMesh = c["relief"]
	if job.hauteur(floori(x) - job.x0, floori(z) - job.z0) != roundi(y_bloc):
		return y_bloc
	var y := job.montre_y(x, z)
	return y_bloc if is_nan(y) else y


## Hauteur montrée du sol d'origine en (x, z), ou NAN (pas encore dessiné, ou
## modifié tout près).
func sol(x: float, z: float) -> float:
	var c: Variant = _chunks.get(key_of(floori(x), floori(z)))
	return NAN if c == null else (c["relief"] as ReliefMesh).montre_y(x, z)


## Bloc naturel visé : {position, previous, distance, relief} ou {}.
func aim(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length, AIM_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or int(hit.get("face_index", -1)) < 0:
		return {}
	var job: ReliefMesh = hit["collider"].get_meta("relief")
	var code := job.cells[int(hit["face_index"])]
	var cell := Vector3i(job.x0 + (code & 15), (code >> 8) & 0xFF, job.z0 + ((code >> 4) & 15))
	var side := ReliefMesh.DIRS[code >> 16]
	if side == Vector3i.UP:
		# Dans une pente raide, une seule face couvre plusieurs blocs : celui
		# qu'on vise est à la hauteur du point touché, ouvert sur le côté.
		var point: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		var top := cell
		var best := normal.y * 0.5
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var low := job.hauteur(top.x + d.x - job.x0, top.z + d.z - job.z0)
			var y := maxi(floori(point.y), low)
			var facing := normal.dot(Vector3(d))
			if y < top.y and facing > best and job.visable(Vector3i(top.x, y, top.z), d):
				best = facing
				side = d
				cell = Vector3i(top.x, y, top.z)
	return {"position": cell, "previous": cell + side, "distance": from.distance_to(hit["position"]),
		"relief": job, "point": hit["position"]}
