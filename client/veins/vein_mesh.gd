class_name VeinMesh
extends RefCounted
## Le rocher d'un filon et ses fleurs, en formes simples : l'allure de base.
## Une autre allure donne les siennes (Allure.maillage_filon, matiere_filon…),
## avec le même dessin : les brins viennent de VeinMarks, jamais d'ailleurs.
##
## Repère d'un rocher : x vers la source (VeinField tourne le nœud), z en
## travers, y = 0 au sol. Le rocher s'enfonce sous 0 pour les pentes. Fonctions
## pures ; les maillages sont gardés par l'allure.

## Demi-axes du rocher selon son aspect (VeinSites.Form : le plus riche est le
## plus gros) et hauteur de son centre ; le sommet dépasse le sol de
## WS.VEIN_ROCK_HEIGHT au plus.
const AXES: Array[Vector3] = [Vector3(1.85, 0.95, 1.15), Vector3(1.65, 0.9, 1.05), Vector3(1.45, 0.85, 0.98)]
const CENTER_Y := 0.12
## Facettes : tours et étages ; le bas s'arrête à LOWEST (sinus de l'angle).
const SIDES := 18
const RINGS := 9
const LOWEST := -0.75
## Bosses de la roche (part du rayon).
const LUMPS := 0.05
## Veines : au-dessus de la roche (blocs), liseré sombre autour (fois la largeur),
## grossissement des demi-largeurs de VeinMarks, pas le long d'un brin.
const VEIN_LIFT := 0.035
const EDGE_WIDTH := 1.75
const VEIN_WIDEN := 1.15
const STEPS := 5

const ROCK := Color("a79d8e")
const ROCK_LOW := Color("857b6e")
const VEIN := Color("e2a63c")
const VEIN_LIT := Color("ffd98a")
const EDGE := Color("463728")
const PETAL := Color("fff3d6")
const HEART := Color("f2b544")
const STEM := Color("7fa35a")

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()


## Rocher d'aspect `form` ; `mirror` : dessin retourné en travers ; `lit` : l'or
## éclairci d'un filon éveillé.
static func rock(form: int, mirror: bool, lit: bool) -> ArrayMesh:
	var m := VeinMesh.new()
	m._stone(form)
	for strand in VeinMarks.strands(form, mirror):
		m._strand(form, strand, EDGE_WIDTH, 0.0, Color(EDGE, 0.0))
		m._strand(form, strand, 1.0, VEIN_LIFT, Color(VEIN_LIT if lit else VEIN, 1.0))
	return m._mesh()


## Fleurs d'un filon éveillé : de hautes tiges claires le long des brins et au
## pied du rocher, une silhouette qu'aucun rocher endormi n'a. `foot` : où sort
## une tige dans une direction (celle d'une autre roche que celle-ci).
static func flowers(form: int, mirror: bool, foot := Callable()) -> ArrayMesh:
	var m := VeinMesh.new()
	var n := 0
	for strand in VeinMarks.strands(form, mirror):
		for i in range(0, strand.size(), 1 if form != VeinSites.Form.RICH else 2):
			var h := WorldFeatures.hash2(WS.VEIN_SALT, n, form)
			var d := _direction(strand[i])
			var at: Vector3 = foot.call(d) if foot.is_valid() else _surface(form, d)
			m._flower(at, 0.5 + 0.35 * float(h & 0xFF) / 255.0, 0.19 + 0.08 * float((h >> 8) & 0xFF) / 255.0,
				Vector2.from_angle(TAU * float((h >> 16) & 0xFF) / 255.0) * 0.16)
			n += 1
	return m._mesh()


## Points de la coque d'un rocher (collision) : les mêmes que la roche.
static func hull(form: int) -> PackedVector3Array:
	var out := PackedVector3Array([_surface(form, Vector3.UP)])
	for k in range(1, RINGS):
		for i in SIDES:
			out.append(_ring_point(form, k, i))
	return out


## Point de la roche dans la direction `d` (unitaire, depuis le centre).
static func _surface(form: int, d: Vector3, lift := 0.0) -> Vector3:
	var lump := 1.0 + LUMPS * (sin(d.x * 5.1 + form * 1.7) * cos(d.z * 6.3 + 0.6) + 0.5 * sin(d.y * 7.0 + d.x * 3.0))
	return Vector3(0.0, CENTER_Y, 0.0) + AXES[form] * d * lump + _normal(form, d) * lift


## Direction (unitaire) du centre du rocher vers le point `p` de sa surface.
static func direction_of(form: int, p: Vector3) -> Vector3:
	return ((p - Vector3(0.0, CENTER_Y, 0.0)) / AXES[form]).normalized()


static func _normal(form: int, d: Vector3) -> Vector3:
	return (d / AXES[form]).normalized()


## Direction d'un point de VeinMarks (x vers la source, y en travers) : posé sur
## le dessus et les flancs de la roche.
static func _direction(p: Vector3) -> Vector3:
	var flat := Vector2(p.x * 0.95, p.y * 0.92).limit_length(0.97)
	return Vector3(flat.x, sqrt(1.0 - flat.length_squared()), flat.y).normalized()


static func _ring_point(form: int, k: int, i: int) -> Vector3:
	var low := asin(LOWEST)
	var a := lerpf(PI / 2.0, low, float(k) / (RINGS - 1))
	var t := TAU * (i + 0.5 * (k % 2)) / SIDES
	return _surface(form, Vector3(cos(a) * cos(t), sin(a), cos(a) * sin(t)))


func _stone(form: int) -> void:
	var top := _surface(form, Vector3.UP)
	for k in RINGS - 1:
		for i in SIDES:
			var a := top if k == 0 else _ring_point(form, k, i)
			var b := top if k == 0 else _ring_point(form, k, i + 1)
			var c := _ring_point(form, k + 1, i)
			var d := _ring_point(form, k + 1, i + 1)
			if k % 2 == 0:
				_facet(a, d, c)
				if k > 0:
					_facet(a, b, d)
			else:
				_facet(a, b, c)
				_facet(b, d, c)


## Une facette : une seule normale, une seule teinte (plus sombre vers le bas).
func _facet(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-9:
		return
	n = n.normalized()
	var mid := (a + b + c) / 3.0
	if n.dot(mid - Vector3(0.0, CENTER_Y, 0.0)) < 0.0:
		n = -n
	var shade := ROCK_LOW.lerp(ROCK, clampf(0.35 + mid.y * 0.7, 0.0, 1.0))
	shade = shade.lightened(0.07 * absf(sin(mid.x * 9.0 + mid.z * 13.0)))
	shade.a = 0.0
	_triangle([a, b, c], [n, n, n], [shade, shade, shade])


## Un brin en ruban posé sur la roche ; un brin de flanc sort de terre, le tronc
## (qui atteint x = 1) y replonge.
func _strand(form: int, strand: PackedVector3Array, widen: float, lift: float, color: Color) -> void:
	var dirs := PackedVector3Array()
	var halves := PackedFloat32Array()
	if absf(strand[0].y) > 0.9:
		var low := Vector2(strand[0].x * 0.95, strand[0].y * 0.92).limit_length(0.97)
		for y: float in [-0.3, -0.1, 0.08]:
			dirs.append(Vector3(low.x, y, low.y).normalized())
			halves.append(strand[0].z)
	for i in range(1, strand.size()):
		for j in STEPS:
			var q := strand[i - 1].lerp(strand[i], float(j) / STEPS)
			dirs.append(_direction(q))
			halves.append(q.z)
	var last := strand[strand.size() - 1]
	dirs.append(_direction(last))
	halves.append(last.z)
	if last.x > 0.99:
		for y: float in [0.1, -0.05, -0.2, -0.35]:
			dirs.append(Vector3(1.0, y, 0.0).normalized())
			halves.append(last.z)
	# Trois points en travers, chacun ramené sur la roche : un ruban plat, large
	# sur une forme ronde, dépasserait de sa silhouette.
	var across: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var normals: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in dirs.size():
		var here := _surface(form, dirs[i])
		var ahead := _surface(form, dirs[mini(i + 1, dirs.size() - 1)]) - _surface(form, dirs[maxi(i - 1, 0)])
		var side := ahead.cross(_normal(form, dirs[i])).normalized() * halves[i] * AXES[form].x * VEIN_WIDEN * widen
		for k in 3:
			var d := direction_of(form, here + side * (1 - k))
			across[k].append(_surface(form, d, VEIN_LIFT + lift))
			normals[k].append(_normal(form, d))
	var colors := [color, color, color]
	for k in 2:
		var a := across[k]
		var b := across[k + 1]
		var na := normals[k]
		var nb := normals[k + 1]
		for i in dirs.size() - 1:
			_triangle([a[i], a[i + 1], b[i]], [na[i], na[i + 1], nb[i]], colors)
			_triangle([b[i], a[i + 1], b[i + 1]], [nb[i], na[i + 1], nb[i + 1]], colors)


## Une fleur : une tige penchée et une corolle en coupe.
func _flower(foot: Vector3, height: float, size: float, lean: Vector2) -> void:
	var head := foot + Vector3(lean.x, height, lean.y)
	var stem := Color(STEM, 0.0)
	for turn in 2:
		var w := Vector3(0.022, 0.0, 0.0).rotated(Vector3.UP, turn * PI / 2.0)
		var n := w.cross(Vector3.UP).normalized()
		_triangle([foot - w, foot + w, head + w], [n, n, n], [stem, stem, stem])
		_triangle([foot - w, head + w, head - w], [n, n, n], [stem, stem, stem])
	var petal := Color(PETAL, 1.0)
	for k in 5:
		# Corolle dressée en coupe : elle se voit de côté, à hauteur d'œil.
		var a := TAU * k / 5.0
		var out := Vector3(cos(a), 0.7, sin(a)).normalized()
		var tip := head + Vector3(cos(a), 0.95, sin(a)) * size
		var l := head + Vector3(cos(a - 0.6), 0.55, sin(a - 0.6)) * size * 0.8
		var r := head + Vector3(cos(a + 0.6), 0.55, sin(a + 0.6)) * size * 0.8
		_triangle([head, l, tip], [out, out, out], [Color(HEART, 1.0), petal, petal])
		_triangle([head, tip, r], [out, out, out], [Color(HEART, 1.0), petal, petal])


## Un triangle, tourné du côté de sa normale (sens des aiguilles d'une montre).
func _triangle(p: Array, n: Array, c: Array) -> void:
	var facing: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
	for i: int in ([0, 1, 2] if facing.dot(n[0]) >= 0.0 else [0, 2, 1]):
		pos.append(p[i])
		nrm.append(n[i])
		col.append(c[i])


func _mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
