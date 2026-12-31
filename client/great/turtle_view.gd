class_name TurtleView
extends Node3D
## La tortue-île et ses trois petits à l'écran : un maillage pour toute la famille, et l'eau
## qui l'ourle. Elle ne décide de rien : on lui donne leurs poses (TurtlePose) et leurs places.

## Finesse de près par réglage de qualité (TurtleMesh.FINE) ; MIDDLE plus loin, puis 0.
const FINE := {"basse": 2, "moyenne": 3, "haute": 4}
const MIDDLE := 1
const FRINGE_AT := 0.02 # au-dessus de l'eau

static var _meshes := {}
static var _fringe: ArrayMesh
static var _rest_inverse: Array[Transform3D] = []

var body := MeshInstance3D.new()
var fringe := MeshInstance3D.new()
var material: ShaderMaterial
var water: ShaderMaterial
var _rows := PackedVector4Array()
var _fine := -1


## Prépare ce qui coûte ; à appeler dans un fil.
static func prepare(level: String) -> void:
	if _rest_inverse.is_empty():
		var inverse: Array[Transform3D] = []
		for b in TurtlePose.rest():
			inverse.append(b.affine_inverse())
		_rest_inverse = inverse
	for f: int in [0, MIDDLE, FINE[level]]:
		if not _meshes.has(f):
			_meshes[f] = TurtleMesh.build(f)
	if _fringe == null:
		_fringe = _plate()


## Un rectangle d'eau par tortue, dans son repère : son bord, et son sillage derrière.
static func _plate() -> ArrayMesh:
	var p := PackedVector3Array()
	var c := PackedFloat32Array()
	for who in TurtleMesh.FAMILY:
		for q: Vector2 in [Vector2(-13, -14), Vector2(13, -14), Vector2(13, 26), Vector2(-13, -14), Vector2(13, 26), Vector2(-13, 26)]:
			p.append(Vector3(q.x, FRINGE_AT, q.y))
			c.append_array([who * TurtlePose.BONES, 0.0, 0.0, 0.0])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_CUSTOM0] = c
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	out.custom_aabb = AABB(Vector3(-46, -1, -46), Vector3(92, 2, 92))
	return out


## De quoi préparer la carte graphique derrière le voile (Prechauffe) : ses deux matières.
static func specimens(allure: Allure) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = [MeshInstance3D.new(), MeshInstance3D.new()]
	out[0].mesh = TurtleMesh.build(0)
	out[0].material_override = allure.matiere_tortue()
	out[1].mesh = _plate()
	out[1].material_override = allure.matiere_frange()
	out[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


func _init() -> void:
	_rows.resize(TurtleMesh.FAMILY * TurtlePose.BONES * 3)
	add_child(body)
	add_child(fringe)
	fringe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fringe.sorting_offset = 40.0 # après la mer, dont elle est l'écume


func dress(allure: Allure) -> void:
	material = allure.matiere_tortue()
	body.material_override = material
	water = allure.matiere_frange()
	water.render_priority = 1
	fringe.material_override = water
	fringe.mesh = _fringe


## `step` : 0 de près, 1 à mi-distance, 2 de loin.
func set_fineness(level: String, step: int) -> void:
	var f: int = [FINE[level], MIDDLE, 0][step]
	if f != _fine:
		_fine = f
		body.mesh = _meshes[f]
		fringe.visible = step < 2


## `poses` : la mère, puis ses petits ; `places` : où sont les petits, taille comprise, dans le
## monde ; `eyes` : de 0 (fermés) à 1 ; `swim` : l'élan ; `stir` : l'eau qui frémit ;
## `quay` : la nageoire posée, négative à gauche.
func show_family(place: Transform3D, poses: Array[TurtlePose], places: Array[Transform3D], eyes: Vector4, swim: float, stir: float, quay := 0.0) -> void:
	global_transform = place
	var into := place.affine_inverse()
	for who in TurtleMesh.FAMILY:
		var at := Transform3D.IDENTITY if who == 0 else into * places[who - 1]
		var bones := poses[who].bones()
		for i in TurtlePose.BONES:
			var t := at * bones[i] * _rest_inverse[i]
			var b := t.basis
			var k := (who * TurtlePose.BONES + i) * 3
			_rows[k] = Vector4(b.x.x, b.y.x, b.z.x, t.origin.x)
			_rows[k + 1] = Vector4(b.x.y, b.y.y, b.z.y, t.origin.y)
			_rows[k + 2] = Vector4(b.x.z, b.y.z, b.z.z, t.origin.z)
	material.set_shader_parameter("os", _rows)
	material.set_shader_parameter("yeux", eyes)
	water.set_shader_parameter("os", _rows)
	water.set_shader_parameter("avance", swim)
	water.set_shader_parameter("fremit", stir)
	water.set_shader_parameter("quai", quay)


## `gone` : ce qui est effacé des feuilles de la mère, de 0 à 1 ; elles se referment sur leur
## cœur.
func bare(gone: float) -> void:
	var heart: Vector3 = TurtleMesh.leaves(0)[0][0]
	material.set_shader_parameter("couronne", Vector4(heart.x, heart.y, heart.z, gone))
