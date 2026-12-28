class_name TargetMarker
extends MeshInstance3D
## Repère de ce que fera le prochain clic (BlockInteraction), tracé à la craie sur ce
## que l'on vise, jamais en cage autour :
## - ce qui sera pris : le bord de la face visée d'un bloc, ou le contour de ce que
##   le sol montre du bloc (ReliefMesh.contour, au ras de l'herbe), sans trait au travers
##   de ses rondeurs ; en pointillé s'il ne se prend pas (une pierre de chemin, la base
##   d'un autre, le fond du monde) ;
## - où ira le bloc tenu, s'il peut s'y poser : un lavis ocre sur la face visée, plus
##   dense vers son bord : au bord d'un trou, le dessus ou la paroi, jamais les deux ;
##   quand la case libre ne touche pas cette face, le bas de cette case en pointillé ;
## - au bord d'un pont (show_edge) : le dessus de la case qui le prolongerait, en
##   pointillé (il n'y a encore rien à prendre), peint du même lavis ;
## - un charbon : ses pierres cachent le contour du sol, un liseré clair les cerne et un
##   voile de la même couleur les éclaire (celles des voisins cachent le liseré ;
##   ReliefMesh.coque).
## Le trait se devine au travers des herbes et du feuillage (seconde surface), sauf là où
## c'est le bloc qui se cache lui-même : ce trait-là barrerait son dessus. Jamais
## la couleur seule : un trait plein, un pointillé, une surface peinte. À bord d'un
## radeau, il se tient dans son repère (`base`) et le suit. Le maillage n'est refait que
## quand l'une de ces choses change ; affichage seul.

const SHADER := preload("res://client/target_marker.gdshader")
const HIDDEN_SHADER := preload("res://client/target_marker_hidden.gdshader")
const SOLID := 0.0
const DOTTED := 1.0
const WASH := 2.0
## Le repère se tient un cheveu devant ce qu'il borde (blocs).
const LIFT := 0.004
## Liseré et voile d'un charbon (blocs).
const RIM := 0.028
const VEIL := 0.004
const VEIL_FORCE := 0.06
## Coins ronds d'une face, comme ceux d'un trait fait à la main.
const CORNER := 0.09
const CORNER_STEPS := 3

static var _materials := {} # shader -> matière
static var _rim: StandardMaterial3D
static var _veil: StandardMaterial3D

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


## L'envers des pierres gonflées : leur bord seulement.
static func rim_material() -> StandardMaterial3D:
	if _rim == null:
		_rim = StandardMaterial3D.new()
		_rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_rim.albedo_color = UiStyle.COAL_RIM
		_rim.cull_mode = BaseMaterial3D.CULL_FRONT
	return _rim


static func veil_material() -> StandardMaterial3D:
	if _veil == null:
		_veil = StandardMaterial3D.new()
		_veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_veil.albedo_color = Color(UiStyle.COAL_RIM, VEIL_FORCE)
	return _veil


## Montre le bloc `pos`, touché par sa face `side` (ReliefMesh.DIRS) : il se prend
## (`take`) ou non ; `place` : la case où ira le bloc tenu, ou null ; `ground` : le
## carré de sol montré où l'on vise un bloc naturel, ou null ; `base` : le repère où se
## comptent les cases (le monde, ou MobileStructure.cells_transform).
func show_target(pos: Vector3i, side: Vector3i, take: bool, place: Variant, ground: ReliefMesh = null, base := Transform3D.IDENTITY) -> void:
	visible = true
	var at := base * Transform3D(Basis.IDENTITY, Vector3(pos))
	if global_transform != at:
		global_transform = at
	var wanted := [pos, side, take, place, ground]
	if wanted == _shown:
		return
	_shown = wanted
	var lines := PackedVector3Array()
	var sides := PackedVector3Array() # la face que borde chaque trait
	var wash := [PackedVector3Array(), PackedFloat32Array()]
	var rim := PackedVector3Array()
	var veil := PackedVector3Array()
	if ground != null:
		var corner := Vector3i(ground.x0, 0, ground.z0)
		var pieces := ground.reperes(pos - corner)
		var ring := ReliefContour.tour(pieces)
		if ring.is_empty(): # rien ne touche ce bloc, il se voit de partout : la face visée
			ring = ReliefContour.tour(facing(ground, pieces, side))
		for edge: Array in ring:
			var up: Vector3 = edge[2]
			lines.append_array([edge[0] + up * LIFT, edge[1] + up * LIFT])
			sides.append(up)
		lines = shifted(lines, corner - pos)
		if place != null:
			var to := Vector3i(place) - pos
			wash = ground_wash(facing(ground, pieces, to if ReliefMesh.DIRS.has(to) else side))
			wash[0] = shifted(wash[0], corner - pos)
		rim = shifted(ground.coque(pos - corner, RIM), corner - pos)
		veil = shifted(ground.coque(pos - corner, VEIL), corner - pos)
	if lines.is_empty() and rim.is_empty():
		lines = face_outline(side)
		wash = face_wash(side) if place != null else []
	var cell := PackedVector3Array()
	if place != null and Vector3i(place) - pos != side and ground == null:
		cell = shifted(face_outline(Vector3i.DOWN), Vector3i(place) - pos)
		wash = []
	mesh = build(lines, take, wash, cell, rim, veil, sides)


## Montre la case `cell`, au ras de l'eau, où le bloc tenu prolongerait un pont.
func show_edge(cell: Vector3i, base: Transform3D) -> void:
	show_target(cell, Vector3i.UP, false, cell + Vector3i.UP, null, base)


## La face d'un bloc par laquelle on le touche, venant de la case `from` ; celle qui
## regarde le joueur (`forward` : son regard) si cette case ne la touche pas.
static func side_of(pos: Vector3i, from: Variant, forward: Vector3) -> Vector3i:
	if from != null:
		var d := Vector3i(from) - pos
		if absi(d.x) + absi(d.y) + absi(d.z) == 1:
			return d
	var axis := forward.abs().max_axis_index()
	var out := Vector3i.ZERO
	out[axis] = -1 if forward[axis] > 0.0 else 1
	return out


## Ceux des morceaux (ReliefMesh.reperes) par lesquels on touche le bloc du côté `side` ;
## tous, si aucun n'est tourné par là.
static func facing(ground: ReliefMesh, pieces: Array, side: Vector3i) -> Array:
	var out := pieces.filter(func(m: Array) -> bool:
		return ground.case_visee(m[2], ReliefMesh._milieu(m[0]), m[1])[1] == side)
	return pieces if out.is_empty() else out


## Maillage du repère, par rapport au bloc : `lines` deux points par trait, en
## pointillé si le bloc ne se prend pas ; `wash` la surface peinte (face_wash,
## ground_wash), ou [] ; `cell` : la case d'à côté, toujours en pointillé ; `rim` et
## `veil` : les pierres d'un charbon, en triangles ; `sides` : la normale de la face que
## borde chaque trait, si l'on ne veut pas le deviner quand elle tourne le dos à l'œil.
static func build(lines: PackedVector3Array, take: bool, wash := [], cell := PackedVector3Array(),
		rim := PackedVector3Array(), veil := PackedVector3Array(), sides := PackedVector3Array()) -> ArrayMesh:
	var out := ArrayMesh.new()
	for stones: Array in [[rim, rim_material()], [veil, veil_material()]]:
		if (stones[0] as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = stones[0]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, stones[1])
	var painted: PackedVector3Array = wash[0] if not wash.is_empty() else PackedVector3Array()
	if lines.is_empty() and painted.is_empty() and cell.is_empty():
		return out
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in painted.size():
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(wash[1][i], 0.0))
		st.set_uv2(Vector2(1.0, WASH))
		st.add_vertex(painted[i])
	_ribbons(st, lines, SOLID if take else DOTTED)
	_ribbons(st, cell, DOTTED)
	st.commit(out)
	out.surface_set_material(out.get_surface_count() - 1, material())
	if not lines.is_empty():
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_color(Color.TRANSPARENT) # aucune face à regarder
		_ribbons(st, lines, SOLID if take else DOTTED, sides)
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, material(HIDDEN_SHADER))
	return out


static func shifted(points: PackedVector3Array, by: Vector3i) -> PackedVector3Array:
	return Transform3D(Basis.IDENTITY, Vector3(by)) * points


## Tour de la face `side` d'un bloc : un carré aux coins ronds.
static func _ring(side: Vector3i) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := Vector3(side)
	var ax := side.abs().max_axis_index()
	var u := Vector3.ZERO
	u[(ax + 1) % 3] = 1.0
	var v := Vector3.ZERO
	v[(ax + 2) % 3] = 1.0
	var middle := Vector3.ONE * 0.5 + n * (0.5 + LIFT)
	for quarter in 4:
		var turn := PI * 0.5 * quarter
		var center := Vector2(0.5 - CORNER, 0.5 - CORNER).rotated(turn)
		for k in CORNER_STEPS + 1:
			var p := center + Vector2.from_angle(turn + PI * 0.5 * k / CORNER_STEPS) * CORNER
			out.append(middle + u * p.x + v * p.y)
	return out


static func face_outline(side: Vector3i) -> PackedVector3Array:
	var ring := _ring(side)
	var out := PackedVector3Array()
	for i in ring.size():
		out.append(ring[i])
		out.append(ring[(i + 1) % ring.size()])
	return out


## Le lavis d'une face de bloc, comme ground_wash.
static func face_wash(side: Vector3i) -> Array:
	return _wash([_ring(side)], Vector3.ZERO)


## Le lavis de ce que le sol montre d'une case (ReliefMesh.reperes) : [points, trois par
## triangle ; profondeur de chacun, de 0 au bord à 1 au milieu]. Le sol montre souvent
## une face en plusieurs triangles : ils ne font qu'une surface, relevée d'un seul tenant
## et dense à ses seuls bords (ceux du trait), jamais le long d'une couture.
static func ground_wash(pieces: Array, lift := LIFT) -> Array:
	var faces := {} # face -> [contours, normale]
	for piece: Array in pieces:
		var face: Array = faces.get_or_add(piece[2], [[], Vector3.ZERO])
		face[0].append(piece[0])
		face[1] += piece[1]
	var out := [PackedVector3Array(), PackedFloat32Array()]
	for face: Array in faces.values():
		var part := _wash(face[0], (face[1] as Vector3).normalized() * lift)
		out[0].append_array(part[0])
		out[1].append_array(part[1])
	return out


## Surface d'un ou de plusieurs contours convexes qui se touchent : chacun en triangles
## autour de son milieu. Le milieu d'un bord que deux contours partagent est au milieu de
## la surface, et un sommet qu'aucun vrai bord n'atteint aussi.
static func _wash(rings: Array, lift: Vector3) -> Array:
	var points := PackedVector3Array()
	var depths := PackedFloat32Array()
	var seams: Array[bool] = [] # de chaque côté de chaque contour
	var rim := PackedVector3Array() # bouts des vrais bords
	for i in rings.size():
		var ring: PackedVector3Array = rings[i]
		for k in ring.size():
			var a := ring[k]
			var b := ring[(k + 1) % ring.size()]
			seams.append(range(rings.size()).any(func(j: int) -> bool: return j != i and ReliefContour.a_ce_bord(rings[j], a, b)))
			if not seams[-1]:
				rim.append_array([a, b])
	var n := 0
	for ring: PackedVector3Array in rings:
		var middle := Vector3.ZERO
		var deep := PackedFloat32Array()
		for p in ring:
			middle += p / ring.size()
			deep.append(0.0 if Array(rim).any(func(q: Vector3) -> bool: return q.distance_to(p) < ReliefContour.BORD_MIN) else 1.0)
		for k in ring.size():
			var l := (k + 1) % ring.size()
			var a := ring[k]
			var b := ring[l]
			if seams[n + k]:
				var half := (a + b) * 0.5
				points.append_array([a + lift, half + lift, middle + lift, half + lift, b + lift, middle + lift])
				depths.append_array([deep[k], 1.0, 1.0, 1.0, deep[l], 1.0])
			else:
				points.append_array([a + lift, b + lift, middle + lift])
				depths.append_array([deep[k], deep[l], 1.0])
		n += ring.size()
	return [points, depths]


## Un ruban par trait, que le shader tourne vers l'œil. La couleur dit la face qu'il borde
## (`sides`).
static func _ribbons(st: SurfaceTool, lines: PackedVector3Array, kind: float, sides := PackedVector3Array()) -> void:
	for i in range(0, lines.size(), 2):
		var a := lines[i]
		var b := lines[i + 1]
		var long := a.distance_to(b)
		if long < 0.01:
			continue
		if not sides.is_empty():
			var n := sides[i / 2] * 0.5 + Vector3.ONE * 0.5
			st.set_color(Color(n.x, n.y, n.z, 1.0))
		for e: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_normal((b - a) / long)
			st.set_uv(e)
			st.set_uv2(Vector2(long, kind))
			st.add_vertex(a if e.y == 0.0 else b)
