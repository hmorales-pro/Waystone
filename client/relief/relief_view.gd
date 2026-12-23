class_name ReliefView
extends Node3D
## ESSAI : affiche le relief à facettes autour du joueur et porte ses
## collisions (près de lui). Calcul dans des threads.

const LAYER := 1
const AIM_LAYER := 1 << 9
const COLLISION_RADIUS := 2
const JOBS_MAX := 6
const APPLY_PER_FRAME := 6

static var material: ShaderMaterial
static var water: ShaderMaterial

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
	if material == null:
		material = ShaderMaterial.new()
		material.shader = preload("res://client/relief/relief.gdshader")
		material.set_shader_parameter("variation_noise", MidPolyStyle.noise_texture())
		material.set_shader_parameter("warm_tint", WS.STYLE_WARM_TINT)
		material.set_shader_parameter("cool_tint", WS.STYLE_COOL_TINT)
		water = MidPolyStyle.water_material()


func _exit_tree() -> void:
	for k: Vector2i in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()


func _on_block_changed(pos: Vector3i, _id: int) -> void:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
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
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(0, material)
		if not job.wpos.is_empty():
			var w := []
			w.resize(Mesh.ARRAY_MAX)
			var up := PackedVector3Array()
			up.resize(job.wpos.size())
			up.fill(Vector3.UP)
			w[Mesh.ARRAY_VERTEX] = job.wpos
			w[Mesh.ARRAY_NORMAL] = up
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w)
			mesh.surface_set_material(1, water)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		node.add_child(mi)
	add_child(node)
	var had_body := false
	if _chunks.has(k):
		had_body = _chunks[k]["body"] != null
		_chunks[k]["node"].queue_free()
	_chunks[k] = {"node": node, "body": null, "relief": job}
	if had_body:
		_add_body(_chunks[k])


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


## Bloc naturel visé : {position, previous, distance, relief} ou {}.
func aim(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length, AIM_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or int(hit.get("face_index", -1)) < 0:
		return {}
	var job: ReliefMesh = hit["collider"].get_meta("relief")
	var code := job.cells[int(hit["face_index"])]
	var cell := Vector3i(job.x0 + (code & 15), (code >> 8) & 0xFF, job.z0 + ((code >> 4) & 15))
	return {"position": cell, "previous": cell + ReliefMesh.DIRS[code >> 16], "distance": from.distance_to(hit["position"]),
		"relief": job, "point": hit["position"]}
