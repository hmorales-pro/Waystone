class_name DragonView
extends MeshInstance3D
## Le dragon des cimes à l'écran : un maillage, une matière, ses os donnés au shader. Il ne
## décide de rien : on lui donne une pose (DragonPose) et l'état de ses yeux, de sa veine et
## de sa mousse.

## Finesse de près par réglage de qualité ; au-delà de `great_lod_distance`, celle de loin.
const FINE := {"basse": 1, "moyenne": 2, "haute": 3}

static var _meshes := {}
static var _rest_inverse: Array[Transform3D] = []

var material: ShaderMaterial
var _rows := PackedVector4Array()


func _init() -> void:
	_rows.resize(DragonPose.BONES * 3)
	extra_cull_margin = 2.0


## Prépare ce qui coûte ; à appeler dans un fil.
static func prepare(level: String) -> void:
	if _rest_inverse.is_empty():
		var inverse: Array[Transform3D] = []
		for b in DragonMesh.rest():
			inverse.append(b.affine_inverse())
		_rest_inverse = inverse
	for f: int in [0, FINE[level]]:
		if not _meshes.has(f):
			_meshes[f] = DragonMesh.build(f)


func dress(allure: Allure) -> void:
	material = allure.matiere_dragon()
	material.set_shader_parameter("tete", DragonMesh.rest()[DragonPose.BONE_HEAD].origin)
	material_override = material


func set_fineness(level: String, far: bool) -> void:
	mesh = _meshes[0 if far else FINE[level]]


## `eyes` : 0 fermés à 1 ouverts ; `vein`, `shed` (mousse tombée) : 0 à 1 ; `grown` : son
## jardin, en `garden`, de rien à tout entier.
func show_pose(pose: DragonPose, eyes: float, vein: float, shed: float, garden: Vector3, open: float, grown := 1.0) -> void:
	var bones := pose.bones(eyes, garden, grown)
	for i in DragonPose.BONES:
		var t := bones[i] * _rest_inverse[i]
		var b := t.basis
		_rows[i * 3] = Vector4(b.x.x, b.y.x, b.z.x, t.origin.x)
		_rows[i * 3 + 1] = Vector4(b.x.y, b.y.y, b.z.y, t.origin.y)
		_rows[i * 3 + 2] = Vector4(b.x.z, b.y.z, b.z.z, t.origin.z)
	material.set_shader_parameter("os", _rows)
	material.set_shader_parameter("veine", vein)
	material.set_shader_parameter("mousse_tombee", shed)
	material.set_shader_parameter("ailes", open)
