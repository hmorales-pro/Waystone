class_name TargetMarker
extends MeshInstance3D
## Repère de ce que fera le prochain clic (BlockInteraction) :
## - le bloc qui sera pris : ses arêtes, avec une équerre claire à chaque coin ;
##   en pointillé, sans équerre, s'il ne se prend pas (une pierre de chemin, le
##   fond du monde) ;
## - la case où ira le bloc tenu, s'il peut s'y poser : la face éclaircie, du
##   côté de cette case ; ou la case elle-même en pointillé quand elle ne touche
##   pas une face du bloc visé.
## Les bords de la face visée se devinent au travers des herbes et du feuillage
## (seconde surface) : on sait toujours quel bloc est visé.
## Jamais la couleur seule : la forme change. Refait seulement quand l'une de ces
## choses change ; affichage seul.

const SHADER := preload("res://client/target_marker.gdshader")
const HIDDEN_SHADER := preload("res://client/target_marker_hidden.gdshader")
const SOLID := 0.0
const DOTTED := 1.0
const FACE := 2.0
## Le repère entoure le bloc d'un cheveu (blocs).
const GROW := 0.004

static var _materials := {} # shader -> matière

var _shown := [] # ce qu'il montre


func _init() -> void:
	top_level = true
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func material(shader := SHADER) -> ShaderMaterial:
	if not _materials.has(shader):
		var m := ShaderMaterial.new()
		m.shader = shader
		_materials[shader] = m
	return _materials[shader]


## Coins d'un bloc entier, par rapport à lui : le coin k est en
## (k & 1, k >> 1 & 1, k >> 2), un peu en dehors.
static func cube_corners() -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in 8:
		out.append(Vector3(k & 1, (k >> 1) & 1, k >> 2) * (1.0 + 2.0 * GROW) - Vector3.ONE * GROW)
	return out


## Montre le bloc `pos`, aux coins `corners` (par rapport à lui, rangés comme
## ceux de cube_corners), qui se prend (`take`) ou non, touché du côté de la case
## `beside` (null : aucune case libre contre lui) ; `place` : le bloc tenu s'y
## posera.
func show_target(pos: Vector3i, corners: PackedVector3Array, take: bool, beside: Variant, place: bool) -> void:
	visible = true
	var wanted := [pos, corners, take, beside, place]
	if wanted == _shown:
		return
	_shown = wanted
	mesh = build(corners, take, Vector3i.ZERO if beside == null else Vector3i(beside) - pos, place and beside != null)
	global_transform = Transform3D(Basis.IDENTITY, Vector3(pos))


## Maillage du repère ; `side` : du bloc visé à la case d'où on le touche (zéro :
## aucune) ;
## `place` : le bloc tenu s'y posera. Seconde surface : les bords de cette face,
## vus au travers de ce qui les cache.
static func build(corners: PackedVector3Array, take: bool, side: Vector3i, place: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kind := SOLID if take else DOTTED
	_edges(st, corners, kind)
	var face := face_of(side)
	if place and face.is_empty():
		var there := cube_corners()
		for k in 8:
			there[k] += Vector3(side)
		_edges(st, there, DOTTED)
	elif place:
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(side))
			st.set_uv(Vector2(1.0 if i == 1 or i == 2 else 0.0, i >> 1))
			st.set_uv2(Vector2(1.0, FACE))
			st.add_vertex(corners[face[i]])
	var out := st.commit()
	out.surface_set_material(0, material())
	if not face.is_empty():
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_edges(st, corners, kind, face)
		st.commit(out)
		out.surface_set_material(1, material(HIDDEN_SHADER))
	return out


## Les quatre coins de la face tournée vers `side`, dans l'ordre ([] si ce n'est
## pas la direction d'une face).
static func face_of(side: Vector3i) -> Array[int]:
	if absi(side.x) + absi(side.y) + absi(side.z) != 1:
		return []
	var ax := side.abs().max_axis_index()
	var at := (1 << ax) if side[ax] > 0 else 0
	var u := 1 << ((ax + 1) % 3)
	var v := 1 << ((ax + 2) % 3)
	return [at, at | u, at | u | v, at | v]


## Les arêtes du bloc aux coins `c` ; `only` : celles qui joignent ces coins-là
## seulement (vide : toutes).
static func _edges(st: SurfaceTool, c: PackedVector3Array, kind: float, only: Array[int] = []) -> void:
	for k in 8:
		for ax in 3:
			if (k >> ax) & 1 == 1 or not (only.is_empty() or (only.has(k) and only.has(k | (1 << ax)))):
				continue
			var a := c[k]
			var b := c[k | (1 << ax)]
			var long := a.distance_to(b)
			if long < 0.01:
				continue
			for e: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
				st.set_normal((b - a) / long)
				st.set_uv(e)
				st.set_uv2(Vector2(long, kind))
				st.add_vertex(a if e.y == 0.0 else b)
