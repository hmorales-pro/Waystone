class_name GiantMesh
extends RefCounted
## Le corps du géant de mousse : un seul maillage, fait dans la pose de fabrication
## (GiantPose.rest), dont chaque sommet suit un ou deux os (geant_os.gdshaderinc). Des
## jambes d'écorce en échasses, un petit buste voûté, de longs bras, et de la mousse qui
## pend de partout. Tout est modelé ici. Pur : se calcule dans un fil.
##   CUSTOM0 : os, second os, part du second, matière (Kind)
##   CUSTOM1 : mousse qui pend : son attache (xyz) et la part de sa longueur (w) ; creux
##             des yeux : place dedans
##   COLOR : r ombre (0 au creux, 1 dehors), g hasard, a ce que le poids tire d'une mousse

enum Kind { BARK, MOSS, FRINGE, HOLLOW, LEAF }

## Côtés d'un tube, anneaux sautés, longues mousses, petites choses ; par finesse : loin, basse, moyenne, haute.
const FINE := [
	{"sides": 5, "skip": 2, "fringe": 0.10, "small": false},
	{"sides": 6, "skip": 1, "fringe": 0.2, "small": true},
	{"sides": 8, "skip": 1, "fringe": 0.8, "small": true},
	{"sides": 11, "skip": 1, "fringe": 1.7, "small": true},
]

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _a := PackedFloat32Array()
var _b := PackedFloat32Array()
var _i := PackedInt32Array()
var _rest: Array[Transform3D] = []
var _fine: Dictionary
var _kind := Kind.MOSS
var _rng := RandomNumberGenerator.new()


## Finesse 0 (au loin) à 3 (haute).
static func build(fine: int) -> ArrayMesh:
	var m := GiantMesh.new()
	m._fine = FINE[fine]
	m._rng.seed = 11
	m._make()
	return m._finish()


func _finish() -> ArrayMesh:
	_face_out()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _p
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_CUSTOM0] = _a
	a[Mesh.ARRAY_CUSTOM1] = _b
	a[Mesh.ARRAY_INDEX] = _i
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	out.custom_aabb = AABB(Vector3(-8, -5, -9), Vector3(16, 20, 18)) # dans toutes ses poses
	return out


## La butte : son milieu et ses demi-axes ; et ce qui arrête le joueur, à flanc droit
## (on n'y grimpe pas : le serveur ne la connaît pas).
const MOUND_AT := Vector3(0, -0.6, 0.3)
const MOUND := Vector3(4.3, 5.6, 5.0)
const MOUND_DEEP := 2.0 # sous son pied, plus bas, la terre est à qui y creuse
const MOUND_LOW := 1.95 # jusqu'où son dessin descend, du sommet (radians)


static func is_in_mound(p: Vector3, margin := 1.0) -> bool:
	return ((p - MOUND_AT) / (MOUND * margin)).length_squared() < 1.0


## Où le rayon touche la butte, INF sinon (dans son repère ; `dir` de longueur 1).
static func mound_ray(from: Vector3, dir: Vector3, length: float) -> float:
	var o := (from - MOUND_AT) / MOUND
	var d := dir / MOUND
	var a := d.length_squared()
	var b := o.dot(d)
	var root := b * b - a * (o.length_squared() - 1.0)
	if root < 0.0:
		return INF
	var at := (-b - sqrt(root)) / a
	return at if at >= 0.0 and at <= length and from.y + dir.y * at > -MOUND_DEEP else INF


static func mound_wall() -> ConvexPolygonShape3D:
	var points := PackedVector3Array()
	for k in 14:
		var d := Vector2.from_angle(TAU * k / 14.0)
		for y: float in [-MOUND_DEEP, 2.4]: # de là à la pointe, trop raide pour y tenir
			points.append(Vector3(MOUND_AT.x + d.x * MOUND.x * 0.97, y, MOUND_AT.z + d.y * MOUND.z * 0.97))
	points.append(MOUND_AT + Vector3.UP * 12.0) # qui tombe d'un arbre dessus glisse au pied
	var out := ConvexPolygonShape3D.new()
	out.points = points
	return out


## La butte de mousse qui le recouvre, assis : pleine taille, l'origine au sol. Une épaule, un
## creux, et le pied qui s'évase dans l'herbe.
static func mound(fine: int) -> ArrayMesh:
	var m := GiantMesh.new()
	m._fine = FINE[fine]
	m._rng.seed = 5
	var n := 13 + fine * 3
	var rows := 7 + fine * 2
	for i in rows + 1:
		for j in n + 1:
			var at := _mound_at(MOUND_LOW * i / rows, TAU * (j % n) / n)
			m._vertex(at[0], at[1], Vector3.ZERO)
	for i in rows:
		for j in n:
			var a := i * (n + 1) + j
			m._i.append_array([a, a + 1, a + n + 2, a, a + n + 2, a + n + 1])
	for k in 8 + fine * 7: # couchées, effilées des deux bouts
		var at := _mound_at(lerpf(0.5, 1.35, m._rng.randf()), k * 2.399)
		m._tongue([at[0], at[1], Vector3.ZERO], 0.9 + m._rng.randf() * 1.0, 0.30 + m._rng.randf() * 0.15, 0.15)
	m._kind = Kind.LEAF
	for q: Array in [[0.22, 0.32, 0.85, 0.6], [0.40, -0.06, 0.6, 0.45], [0.58, -2.57, 0.7, 0.5], [0.42, 1.92, 0.55, 0.4], [0.89, -0.63, 0.6, 0.45]]:
		m._ball(_mound_at(q[0], q[1])[0], Basis.IDENTITY, Vector3(q[2], q[3], q[2]), 5 + fine, 4, 0, 0.06)
	return m._finish()


## Un point de la butte et sa normale : `down`, 0 au sommet ; `turn`, autour.
static func _mound_at(down: float, turn: float) -> Array:
	var p := _mound_point(down, turn)
	if down < 0.01:
		return [p, Vector3.UP]
	return [p, (_mound_point(down - 0.05, turn) - _mound_point(down + 0.05, turn)).cross(_mound_point(down, turn + 0.05) - _mound_point(down, turn - 0.05)).normalized()]


static func _mound_point(down: float, turn: float) -> Vector3:
	var d := Vector3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn))
	var p := MOUND_AT + Basis(Vector3.RIGHT, 0.12) * (d * MOUND)
	var side := Vector3(cos(turn), 0, sin(turn))
	p += side * (0.60 * cos(turn - 0.9) + 0.40 * cos(2.0 * turn + 1.4)) * smoothstep(1.2, 3.2, p.y) * sin(down)
	p += side * (1.2 * pow(clampf((1.7 - p.y) / 1.7, 0.0, 1.0), 2.0) + 0.5 * maxf(-p.y, 0.0))
	return p + (side + Vector3.UP) * _bump(p * 0.6) * 0.24 * sin(down)


func _vertex(p: Vector3, n: Vector3, bone: Vector3, aux := Vector4.ZERO, tint := Color(1, 0.5, 0, 0)) -> int:
	_p.append(p)
	_n.append(n.normalized())
	_c.append(tint)
	_a.append_array([bone.x, bone.y, bone.z, float(_kind)])
	_b.append_array([aux.x, aux.y, aux.z, aux.w])
	return _p.size() - 1


func _make() -> void:
	_rest = GiantPose.rest().bones()
	_trunk()
	_head()
	for f in 2:
		_leg(f)
		_arm(f)
	_garden() # de loin aussi : c'est sa silhouette


func _face_out() -> void:
	for t in range(0, _i.size(), 3): # le devant de chaque triangle du côté de ses normales
		var a := _p[_i[t]]
		var out := _n[_i[t]] + _n[_i[t + 1]] + _n[_i[t + 2]]
		if (a - _p[_i[t + 2]]).cross(a - _p[_i[t + 1]]).dot(out) < 0.0:
			var k := _i[t + 1]
			_i[t + 1] = _i[t + 2]
			_i[t + 2] = k


# --- Formes ------------------------------------------------------------------------------

## Bosses d'une surface de mousse ou d'écorce : jamais un tube lisse.
static func _bump(p: Vector3) -> float:
	return sin(p.x * 2.3 + p.y * 1.1) * sin(p.y * 1.7 - p.z * 2.1 + 0.6) + 0.5 * sin(p.z * 4.1 + p.x * 3.3 + p.y * 2.9)


## Point et normale d'un tube au rang `s` (réel) et à l'angle `a`. Un anneau : [milieu,
## axe x, axe y (demi-tailles comprises), os (Vector3), bosses].
static func _on(rings: Array, s: float, a: float) -> Array:
	var i := clampi(floori(s), 0, rings.size() - 2)
	var k := s - i
	var one: Array = rings[i]
	var two: Array = rings[i + 1]
	var x := (one[1] as Vector3).lerp(two[1], k)
	var y := (one[2] as Vector3).lerp(two[2], k)
	var n := (x.normalized() * cos(a) / maxf(x.length(), 0.01) + y.normalized() * sin(a) / maxf(y.length(), 0.01)).normalized()
	var ahead: Vector3 = two[0] - one[0]
	var slope := ((two[1] as Vector3).length() - (one[1] as Vector3).length()) / maxf(ahead.length(), 0.01)
	n = (n - ahead.normalized() * slope).normalized()
	var p: Vector3 = (one[0] as Vector3).lerp(two[0], k) + x * cos(a) + y * sin(a)
	return [p + n * _bump(p) * lerpf(one[4], two[4], k), n, one[3] if k < 0.5 else two[3]]


func _tube(rings: Array, sides := 0) -> void:
	sides = _fine["sides"] if sides == 0 else sides
	var kept := []
	for i in range(0, rings.size() - 1, _fine["skip"]):
		kept.append(rings[i])
	kept.append(rings[-1])
	var before := -1
	for r in kept.size():
		var first := _p.size()
		for k in sides + 1:
			var q := _on(kept, r, TAU * (k % sides) / sides)
			_vertex(q[0], q[1], kept[r][3])
		if before >= 0:
			for k in sides:
				_i.append_array([before + k, first + k, first + k + 1, before + k, first + k + 1, before + k + 1])
		if r == 0 or r == kept.size() - 1:
			var ahead: Vector3 = kept[1][0] - kept[0][0] if r == 0 else kept[-2][0] - kept[-1][0]
			var tip := _vertex(kept[r][0], -ahead, kept[r][3])
			for k in sides:
				_i.append_array([tip, first + k, first + k + 1])
		before = first


func _ball(o: Vector3, b: Basis, h: Vector3, n: int, m: int, bone: int, bumps := 0.0, aux := false) -> void:
	var first := _p.size()
	for i in m + 1:
		var f := PI * i / m
		for j in n + 1:
			var t := TAU * (j % n) / n
			var d := Vector3(sin(f) * cos(t), cos(f), sin(f) * sin(t))
			var out := (b * (d / h)).normalized()
			var p := o + b * (d * h)
			_vertex(p + out * _bump(p) * bumps, out, Vector3(bone, bone, 0), Vector4(d.x, d.y, d.z, 0) if aux else Vector4.ZERO)
	for i in m:
		for j in n:
			var a := first + i * (n + 1) + j
			if i > 0:
				_i.append_array([a, a + 1, a + n + 2])
			if i < m - 1:
				_i.append_array([a, a + n + 2, a + n + 1])


## Une longue mousse qui pend : une langue de quatre rangs, bombée, qui finit en pointe.
## `root_wide` : sa largeur à l'attache.
func _tongue(at: Array, long: float, large: float, root_wide := 0.9) -> void:
	var n: Vector3 = at[1]
	var down := (Vector3.DOWN - n * Vector3.DOWN.dot(n))
	var free := clampf(down.length() * 1.3 - 0.2, 0.0, 1.0) # au sommet du dos, elle est couchée
	down = down.normalized() if down.length() > 0.05 else Vector3.BACK
	var side := n.cross(down).normalized()
	var luck := _rng.randf()
	var skew := (_rng.randf() - 0.5) * 0.5
	var root: Vector3 = at[0] - n * 0.06
	var kind := _kind
	_kind = Kind.FRINGE
	var rows := [[0.0, root_wide], [0.55, 0.85], [1.0, 0.0]] if _fine["small"] else [[0.0, 1.0], [1.0, 0.0]]
	var before := []
	for r: Array in rows:
		var t: float = r[0]
		var mid := root + down * long * t + n * (0.10 + 0.22 * sin(PI * minf(t * 1.2, 1.0))) * minf(long, 1.2) + side * skew * long * t * t
		var now := []
		for s: float in ([-1.0, 0.0, 1.0] if t < 1.0 and _fine["small"] else [-1.0, 1.0] if t < 1.0 else [0.0]):
			now.append(_vertex(mid + side * s * large * r[1] + n * (0.10 if s == 0.0 else 0.0) * large, n + side * s * 0.6 + Vector3.UP * 0.25,
				at[2], Vector4(root.x, root.y, root.z, t), Color(0.45 + 0.55 * t, luck, 0, free)))
		for k in before.size() - 1:
			if now.size() > 1:
				_i.append_array([before[k], now[k], now[k + 1], before[k], now[k + 1], before[k + 1]])
			else:
				_i.append_array([before[k], now[0], before[k + 1]])
		before = now
	_kind = kind


## `count` mousses sur un tube, entre deux rangs et deux angles.
func _fringe(rings: Array, count: int, from: Vector2, to: Vector2, long: Vector2, large := 0.34) -> void:
	for k in roundi(count * float(_fine["fringe"])):
		var s := lerpf(from.x, to.x, _rng.randf())
		var a := lerpf(from.y, to.y, (k + _rng.randf()) / maxf(count * float(_fine["fringe"]), 1.0))
		_tongue(_on(rings, s, a), lerpf(long.x, long.y, _rng.randf()) * 1.2, large * (0.5 + 0.4 * _rng.randf()) * (1.0 if _fine["small"] else 2.2))


# --- Morceaux -----------------------------------------------------------------------------

## Du bassin aux épaules : une grosse motte penchée en avant.
func _trunk() -> void:
	_kind = Kind.MOSS
	var h := GiantPose.HIP
	var low := Vector3(GiantPose.PELVIS, GiantPose.CHEST, 0)
	var rings := []
	for r: Array in [[-1.15, 0.45, 0.75, 0.70, 0.0], [-0.85, 0.45, 1.35, 1.15, 0.0], [-0.2, 0.55, 1.75, 1.45, 0.25], [0.55, 0.62, 1.95, 1.65, 0.7],
			[1.2, 0.45, 2.35, 1.80, 1.0], [1.72, -0.05, 2.55, 1.75, 1.0], [2.0, -0.85, 2.40, 1.55, 1.0], [1.95, -1.65, 1.85, 1.25, 1.0], [1.7, -2.25, 1.0, 0.8, 1.0]]:
		var lean := smoothstep(0.4, 2.0, r[0]) if r[1] > -0.8 else lerpf(1.0, 1.5, (-0.85 - r[1]) / 1.4)
		var y := Vector3(0, sin(lean * 0.9), -cos(lean * 0.9)) * float(r[3]) # l'anneau se couche avec le dos
		rings.append([Vector3(0, h + r[0], r[1]), Vector3.RIGHT * float(r[2]), -y, Vector3(low.x, low.y, r[4]), 0.10])
	_tube(rings, int(_fine["sides"]) + 3)
	_fringe(rings, 34, Vector2(3.6, 0), Vector2(7.2, TAU), Vector2(0.9, 1.9), 0.42) # manteau
	_fringe(rings, 20, Vector2(1.6, 0), Vector2(2.6, TAU), Vector2(1.0, 2.0), 0.40) # ceinture


## La tête : une bosse de mousse à peine sortie des épaules, deux creux d'ombre, un nez.
func _head() -> void:
	var o := _rest[GiantPose.HEAD].origin
	_kind = Kind.MOSS
	var small: bool = _fine["small"]
	var n: int = _fine["sides"]
	_ball(o + Vector3(0, 0.05, -0.35), Basis(Vector3.RIGHT, 0.25), Vector3(1.38, 1.12, 1.22), n, maxi(n / 2, 3), GiantPose.HEAD, 0.05)
	if not small:
		return
	_kind = Kind.BARK
	_ball(o + Vector3(0, -0.28, -1.52), Basis(Vector3.RIGHT, 0.5), Vector3(0.21, 0.30, 0.24), 7, 4, GiantPose.HEAD, 0.02)
	_kind = Kind.HOLLOW
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s * 0.42, 0.02, -1.0).normalized()
		_ball(o + Vector3(s * 0.54, -0.02, -1.31), Basis.looking_at(out) * Basis(Vector3.BACK, -s * 0.30), Vector3(0.36, 0.27, 0.16), 10, 5, GiantPose.HEAD, 0.0, true)
	_kind = Kind.MOSS
	for k in roundi(15 * float(_fine["fringe"])): # sourcils et barbe
		var a := lerpf(-1.25, 1.25, (k + 0.5) / roundi(15 * float(_fine["fringe"])))
		var d := Vector3(sin(a), 0.42, -cos(a)).normalized()
		_tongue([o + Vector3(0, 0.05, -0.35) + d * Vector3(1.38, 1.12, 1.22) * 0.98, Vector3(d.x, 0.15, d.z).normalized(), Vector3(GiantPose.HEAD, GiantPose.HEAD, 0)],
			(0.50 if absf(a) < 0.75 else 1.05) + 0.2 * _rng.randf(), 0.20)
	for k in roundi(14 * float(_fine["fringe"])):
		var a := lerpf(-1.3, 1.3, (k + 0.5) / roundi(14 * float(_fine["fringe"])))
		var d := Vector3(sin(a), -0.55, -cos(a)).normalized()
		_tongue([o + Vector3(0, 0.05, -0.35) + d * Vector3(1.38, 1.12, 1.22) * 0.95, Vector3(d.x, -0.1, d.z).normalized(), Vector3(GiantPose.HEAD, GiantPose.HEAD, 0)],
			0.8 + 0.7 * _rng.randf() + 0.4 * cos(a), 0.22)


## Un membre : anneaux [part de la longueur (0 à 1 le premier os, 1 à 2 le second), rayon,
## place de côté, place en avant], dans la pose de fabrication.
func _limb_rings(first: int, one: float, two: float, list: Array, bumps: float) -> Array:
	var out := []
	for r: Array in list:
		var s: float = r[0]
		var k := clampf((s - 1.0) / 0.24 + 0.5, 0.0, 1.0) # le pli se partage entre les deux os
		var f := _rest[first + int(s > 1.0)]
		var o := f * Vector3(r[2], -(s * one if s <= 1.0 else (s - 1.0) * two), -float(r[3]))
		out.append([o, f.basis.x * float(r[1]), f.basis.z * float(r[1]), Vector3(first, first + 1, k), bumps])
	return out


func _leg(f: int) -> void:
	var first := GiantPose.THIGH + f * 3
	var s := f * 2.0 - 1.0
	_kind = Kind.BARK
	var rings := _limb_rings(first, GiantPose.LEG_UP, GiantPose.LEG_LOW, [[-0.10, 0.80, 0, 0], [0.12, 0.98, 0, 0], [0.38, 0.86, 0, 0.05], [0.66, 0.64, s * 0.05, 0.06], [0.88, 0.56, 0, 0.04],
		[1.0, 0.62, 0, 0.12], [1.12, 0.55, 0, 0.06], [1.35, 0.47, s * -0.04, -0.06], [1.62, 0.43, 0, 0], [1.84, 0.50, 0, 0], [2.02, 0.62, 0, 0.05]], 0.055)
	_tube(rings)
	_kind = Kind.MOSS
	_fringe(rings, 22, Vector2(0.6, 0), Vector2(2.6, TAU), Vector2(1.1, 2.3), 0.40)
	_fringe(rings, 8, Vector2(4.6, 0), Vector2(5.2, TAU), Vector2(0.6, 1.2), 0.26)
	var g := _rest[first + 2]
	var bone := first + 2
	_kind = Kind.MOSS
	if _fine["small"]: # un peu de mousse sur la cheville
		_fringe(rings, 8, Vector2(8.3, 0), Vector2(9.2, TAU), Vector2(0.45, 0.8), 0.26)
	_kind = Kind.BARK
	_ball(g * Vector3(0, 0.42, -0.05), g.basis, Vector3(0.68, 0.50, 0.78), int(_fine["sides"]), 5 if _fine["small"] else 3, bone, 0.04)
	for q: Array in [[-0.62, 0.95, 0.25], [0.0, 1.12, 0.29], [0.60, 0.95, 0.25], [2.55, 0.85, 0.24], [-2.6, 0.80, 0.22]].slice(0, 5 if _fine["small"] else 3): # orteils : des racines
		var way := Vector3(sin(q[0]), 0, -cos(q[0]))
		var toe := []
		for r: Array in [[0.25, 0.42, 1.25], [0.62, 0.36, 1.1], [0.88, 0.16, 0.8], [1.05, 0.02, 0.35]]:
			var w := way.cross(Vector3.UP)
			toe.append([g * (way * float(r[0]) * float(q[1]) + Vector3.UP * float(r[1])), g.basis * w * float(q[2]) * float(r[2]), g.basis * Vector3.UP * float(q[2]) * float(r[2]),
				Vector3(bone, bone, 0), 0.0])
		_tube(toe, 5 if _fine["sides"] > 6 else 4 if _fine["small"] else 3)


func _arm(f: int) -> void:
	var first := GiantPose.ARM + f * 3
	_kind = Kind.BARK
	var rings := _limb_rings(first, GiantPose.ARM_UP, GiantPose.ARM_LOW, [[-0.05, 0.40, 0, 0], [0.06, 0.62, 0, 0], [0.30, 0.66, 0, 0], [0.62, 0.50, 0, 0], [0.88, 0.44, 0, 0],
		[1.0, 0.48, 0, -0.08], [1.12, 0.44, 0, 0], [1.40, 0.38, 0, 0], [1.72, 0.32, 0, 0], [1.92, 0.33, 0, 0], [2.0, 0.34, 0, 0]], 0.045)
	_tube(rings)
	_kind = Kind.MOSS
	_ball(_rest[first] * Vector3(0, 0.05, 0), _rest[first].basis, Vector3(1.08, 1.15, 1.08), int(_fine["sides"]), 5 if _fine["small"] else 3, first, 0.08)
	_fringe(rings, 22, Vector2(0.4, 0), Vector2(3.6, TAU), Vector2(0.9, 2.1), 0.34)
	_fringe(rings, 14, Vector2(5.0, 0), Vector2(8.6, TAU), Vector2(0.5, 1.3), 0.24)
	var g := _rest[first + 2]
	var bone := first + 2
	_kind = Kind.BARK
	_ball(g * Vector3(0, -0.05, -0.42), g.basis, Vector3(0.56, 0.28, 0.64), 8, 4, bone, 0.02)
	if not _fine["small"]:
		return
	var s := f * 2.0 - 1.0
	for q: Array in [[-0.46, 0.92], [-0.02, 1.05], [0.42, 0.92], [-s * 1.45, 0.72]]: # trois gros doigts et un pouce, en coupe
		var thumb := absf(q[0]) > 1.0
		var way := Vector3(sin(q[0]), 0, -cos(q[0]))
		var w := way.cross(Vector3.UP)
		var base := Vector3(0.36 * sin(q[0]), 0.0, -0.25) if thumb else Vector3(0.75 * sin(q[0]), -0.04, -0.62)
		var finger := []
		for r: Array in [[0.0, -0.02, 0.21], [0.40, -0.02, 0.20], [0.72, 0.08, 0.18], [0.92, 0.24, 0.16], [1.0, 0.36, 0.12], [1.02, 0.42, 0.05]]:
			finger.append([g * (base + way * float(r[0]) * float(q[1]) * 0.95 + Vector3.UP * float(r[1])), g.basis * w * float(r[2]), g.basis * Vector3.UP * float(r[2]), Vector3(bone, bone, 0), 0.0])
		_tube(finger, 5 if _fine["sides"] > 6 else 3)


## Ce qui a poussé sur son dos : un arbuste penché, quelques touffes.
func _garden() -> void:
	var bone := Vector3(GiantPose.CHEST, GiantPose.CHEST, 0)
	var o := Vector3(0.75, GiantPose.HIP + 2.45, 0.1)
	var rings := []
	for r: Array in [[0.0, 0.0, 0.15], [0.10, 0.5, 0.11], [0.32, 0.95, 0.09], [0.42, 1.35, 0.06]]:
		rings.append([o + Vector3(r[0], r[1], r[0] * 0.7), Vector3.RIGHT * float(r[2]), Vector3.BACK * float(r[2]), bone, 0.0])
	_kind = Kind.BARK
	_tube(rings, 6 if _fine["small"] else 3)
	_kind = Kind.LEAF
	for q: Array in [[0.45, 1.55, 0.35, 0.72, 0.46], [0.95, 1.25, 0.55, 0.48, 0.32], [0.02, 1.25, 0.05, 0.50, 0.32], [0.45, 1.95, 0.25, 0.42, 0.28]]:
		_ball(o + Vector3(q[0], q[1], q[2]), Basis.IDENTITY, Vector3(q[3], q[4], q[3]), int(_fine["sides"]) - 1, 5 if _fine["small"] else 3, GiantPose.CHEST, 0.06)
	for q: Array in [[-1.1, 2.72, 0.25, 0.62, 0.40], [-0.2, 3.1, -1.1, 0.52, 0.34], [1.5, 2.55, -1.0, 0.50, 0.36], [-1.5, 2.45, -1.2, 0.46, 0.32]]:
		_ball(Vector3(q[0], GiantPose.HIP + q[1], q[2]), Basis.IDENTITY, Vector3(q[3], q[4], q[3]), 8 if _fine["small"] else 4, 4 if _fine["small"] else 3, GiantPose.CHEST, 0.06)
