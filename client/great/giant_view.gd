class_name GiantView
extends Node3D
## Le géant de mousse à l'écran : son corps, ses lucioles et la lueur qu'elles font. Il ne
## décide de rien : on lui donne une pose (GiantPose) et sa place.

const FINE := {"basse": 1, "moyenne": 2, "haute": 3}
const FLIES := {"basse": 24, "moyenne": 60, "haute": 120}
const LIGHT := Color(1.0, 0.76, 0.36)
const TRAIL_EVERY := 0.8 # secondes entre deux places du sillage

static var _meshes := {}
static var _rest_inverse: Array[Transform3D] = []

var body := MeshInstance3D.new()
var flies := MeshInstance3D.new()
var light := OmniLight3D.new()
var mound := MeshInstance3D.new()
var material: ShaderMaterial
var _swarm: ShaderMaterial
var _rows := PackedVector4Array()
var _trail := PackedVector4Array()
var _since := 0.0


## Prépare ce qui coûte ; à appeler dans un fil.
static func prepare(level: String) -> void:
	if _rest_inverse.is_empty():
		var inverse: Array[Transform3D] = []
		for b in GiantPose.rest().bones():
			inverse.append(b.affine_inverse())
		_rest_inverse = inverse
	for f: int in [0, FINE[level]]:
		if not _meshes.has(f):
			_meshes[f] = GiantMesh.build(f)
		if not _meshes.has(["butte", f]):
			_meshes[["butte", f]] = GiantMesh.mound(f)
	if not _meshes.has(level):
		_meshes[level] = _flies(FLIES[level])


static func _flies(count: int) -> ArrayMesh:
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i in count:
		var luck := fmod(i * 0.61803, 1.0)
		var far := 0.0 if i % 5 < 3 else fmod(i * 0.7549, 1.0) # trois sur cinq dans ses mains
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			pos.append(Vector3.ZERO)
			uv.append(q)
			uv2.append(Vector2(luck, far))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	out.custom_aabb = AABB(Vector3(-20, -6, -20), Vector3(40, 26, 40))
	return out


## De quoi préparer la carte graphique derrière le voile (Prechauffe) : ses deux matières.
static func specimens(allure: Allure) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = [MeshInstance3D.new(), MeshInstance3D.new()]
	out[0].mesh = GiantMesh.build(0)
	out[0].material_override = allure.matiere_geant()
	out[1].mesh = _flies(6)
	var swarm := ShaderMaterial.new()
	swarm.shader = preload("res://client/great/essaim.gdshader")
	out[1].material_override = swarm
	out[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


func _init() -> void:
	_rows.resize(GiantPose.BONES * 3)
	add_child(body)
	add_child(flies)
	add_child(light)
	add_child(mound)
	mound.visible = false
	flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.light_color = LIGHT
	light.omni_range = 16.0
	light.omni_attenuation = 1.3
	light.light_energy = 2.4
	light.light_specular = 0.0
	light.shadow_enabled = false


func dress(allure: Allure, level: String) -> void:
	material = allure.matiere_geant()
	body.material_override = material
	body.mesh = _meshes[FINE[level]]
	var still: ShaderMaterial = material.duplicate()
	_rows.fill(Vector4.ZERO)
	for i in GiantPose.BONES:
		_rows[i * 3].x = 1.0
		_rows[i * 3 + 1].y = 1.0
		_rows[i * 3 + 2].z = 1.0
	still.set_shader_parameter("os", _rows)
	still.set_shader_parameter("butte", 1.0)
	mound.material_override = still
	mound.mesh = _meshes[["butte", FINE[level]]]
	_swarm = ShaderMaterial.new()
	_swarm.shader = preload("res://client/great/essaim.gdshader")
	flies.material_override = _swarm
	flies.mesh = _meshes[level]


func set_fineness(level: String, far: bool) -> void:
	body.mesh = _meshes[0 if far else FINE[level]]
	mound.mesh = _meshes[["butte", 0 if far else FINE[level]]]


## `place` : GiantWalk.body ; `sway` : l'élan de ses mousses (de côté, en long) ; `out` :
## les lucioles sorties de ses mains (0 à 1), autour de chacun de `people` ; `seat` : assis,
## la mousse le recouvre et ses lucioles s'éteignent.
func show_pose(pose: GiantPose, place: Transform3D, delta: float, sway := Vector2.ZERO, out := 0.0, people: Array[Vector3] = [], seat := 0.0) -> void:
	global_transform = place
	var bones := pose.bones()
	for i in GiantPose.BONES:
		var t := bones[i] * _rest_inverse[i]
		var b := t.basis
		_rows[i * 3] = Vector4(b.x.x, b.y.x, b.z.x, t.origin.x)
		_rows[i * 3 + 1] = Vector4(b.x.y, b.y.y, b.z.y, t.origin.y)
		_rows[i * 3 + 2] = Vector4(b.x.z, b.y.z, b.z.z, t.origin.z)
	material.set_shader_parameter("os", _rows)
	material.set_shader_parameter("elan", sway)
	light.position = pose.cup() + Vector3(0, 0.35, 0)
	var hands := place * pose.cup()
	if _trail.is_empty() or Vector3(_trail[0].x, _trail[0].y, _trail[0].z).distance_to(hands) > 8.0:
		_trail.resize(12)
		_trail.fill(Vector4(hands.x, hands.y, hands.z, 0))
	_since += delta
	var part := _since / TRAIL_EVERY
	if part >= 1.0:
		_since = fmod(_since, TRAIL_EVERY)
		for i in range(11, 1, -1):
			_trail[i] = _trail[i - 1]
		_trail[1] = _trail[0]
	_trail[0] = Vector4(hands.x, hands.y, hands.z, 0)
	_swarm.set_shader_parameter("sillage", _trail)
	_swarm.set_shader_parameter("sortie", out)
	_swarm.set_shader_parameter("eteint", smoothstep(0.2, 0.9, seat))
	var around := PackedVector3Array(people)
	_swarm.set_shader_parameter("combien", around.size())
	around.resize(4)
	_swarm.set_shader_parameter("gens", around)
	light.light_energy = 2.4 * (1.0 - smoothstep(0.2, 0.9, seat))
	light.visible = seat < 0.9
	flies.visible = seat < 0.95
	# La butte monte de terre autour de lui ; il n'est plus dessiné une fois couvert.
	var cover := smoothstep(0.35, 1.0, seat)
	mound.visible = cover > 0.0
	body.visible = cover < 1.0
	mound.scale = Vector3(lerpf(0.75, 1.0, cover), lerpf(0.25, 1.0, cover), lerpf(0.75, 1.0, cover))
	mound.position.y = -1.6 * (1.0 - cover)
