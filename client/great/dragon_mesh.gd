class_name DragonMesh
extends RefCounted
## Le corps du dragon des cimes : un seul maillage, fait dans la pose de vol
## (DragonPose.flying), dont chaque sommet suit un ou deux os (dragon_os.gdshaderinc).
## Tout est modelé ici. Pur : se calcule dans un fil.
##   CUSTOM0 : os, second os, part du second, matière (Kind)
##   CUSTOM1 : lauze : place sur elle (large, long) et son numéro ; mousse : son milieu, et
##             quand elle tombe (STAYS : jamais) ; œil : place sur l'iris

enum Kind { STONE, LAUZE, HEAD, EYE, LID, MOSS, FLOWER, WING_BONE }

## Côtés d'un fuseau, tours entre deux anneaux, détails, côtés et rangs des yeux et des
## paupières, du jardin ; par finesse : loin, basse, moyenne, haute.
const FINE := [
	{"sides": 4, "skip": 3, "small": false, "moss": 0, "flowers": 0, "eyes": [8, 3], "garden": [8, 2]},
	{"sides": 9, "skip": 1, "small": true, "moss": 10, "flowers": 10, "eyes": [10, 4], "garden": [14, 5]},
	{"sides": 14, "skip": 1, "small": true, "moss": 20, "flowers": 30, "eyes": [14, 5], "garden": [14, 5]},
	{"sides": 20, "skip": 1, "small": true, "moss": 26, "flowers": 46, "eyes": [20, 5], "garden": [14, 5]},
]
## Mousse qui ne tombe pas à son réveil.
const STAYS := 2.0
const HEAD_LOFT := [[1.0, -0.02, 0.42, 0.44], [0.66, 0.04, 0.78, 0.78], [0.2, 0.1, 0.98, 0.98], [-0.3, 0.09, 0.98, 0.96],
	[-0.72, -0.02, 0.86, 0.80], [-1.1, -0.13, 0.76, 0.66], [-1.5, -0.17, 0.73, 0.60], [-1.84, -0.17, 0.62, 0.52], [-2.06, -0.17, 0.40, 0.34], [-2.16, -0.17, 0.14, 0.12]]
const PETALS: Array[Color] = [Color("fbf3dc"), Color("f0c85a"), Color("b79ad6"), Color("e79a86")]

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _a := PackedFloat32Array()
var _b := PackedFloat32Array()
var _i := PackedInt32Array()
var _rest: Array[Transform3D] = []
var _bone := Vector3(0, 0, 0) # os, second, part
var _kind := Kind.STONE
var _tint := Color.WHITE
var _fine: Dictionary
var _rng := RandomNumberGenerator.new()


## Finesse 0 (au loin) à 3 (haute).
static func build(fine: int) -> ArrayMesh:
	var m := DragonMesh.new()
	m._fine = FINE[fine]
	m._rng.seed = 7
	m._make()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = m._p
	a[Mesh.ARRAY_NORMAL] = m._n
	a[Mesh.ARRAY_COLOR] = m._c
	a[Mesh.ARRAY_CUSTOM0] = m._a
	a[Mesh.ARRAY_CUSTOM1] = m._b
	a[Mesh.ARRAY_INDEX] = m._i
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	out.custom_aabb = AABB(Vector3(-15, -6, -16), Vector3(30, 18, 32)) # dans toutes ses poses
	return out


static func rest() -> Array[Transform3D]:
	return DragonPose.flying().bones(0.0)


func _vertex(p: Vector3, n: Vector3, aux := Vector4.ZERO) -> int:
	_p.append(p)
	_n.append(n.normalized())
	_c.append(_tint)
	_a.append_array([_bone.x, _bone.y, _bone.z, float(_kind)])
	_b.append_array([aux.x, aux.y, aux.z, aux.w])
	return _p.size() - 1


func _quad(a: int, b: int, c: int, d: int) -> void:
	_i.append_array([a, b, c, a, c, d])


func _make() -> void:
	_rest = rest()
	_spine()
	_wings()
	_legs()
	_head()
	if _fine["small"]:
		_back()
	_moss()
	# Le devant de chaque triangle du côté de ses normales : le moteur retourne les autres.
	for t in range(0, _i.size(), 3):
		var a := _p[_i[t]]
		var out := _n[_i[t]] + _n[_i[t + 1]] + _n[_i[t + 2]]
		if (a - _p[_i[t + 2]]).cross(a - _p[_i[t + 1]]).dot(out) < 0.0:
			var k := _i[t + 1]
			_i[t + 1] = _i[t + 2]
			_i[t + 2] = k


# --- Formes ------------------------------------------------------------------------------

## Tube : [milieu, axe x, axe y (demi-tailles comprises), os (Vector3)] par anneau, de
## l'arrière vers l'avant, fermé aux deux bouts.
func _tube(rings: Array, sides: int, aux := Vector4.ZERO) -> void:
	var before := -1
	for r in rings.size():
		var ring: Array = rings[r]
		_bone = ring[3]
		var x: Vector3 = ring[1]
		var y: Vector3 = ring[2]
		var prev: Array = rings[maxi(r - 1, 0)]
		var next: Array = rings[mini(r + 1, rings.size() - 1)]
		var ahead: Vector3 = next[0] - prev[0]
		var slope := ((next[1] as Vector3).length() - (prev[1] as Vector3).length()) / maxf(ahead.length(), 0.01)
		var first := _p.size()
		for k in sides + 1:
			var t := TAU * k / sides
			var n := x.normalized() * cos(t) / maxf(x.length(), 0.01) + y.normalized() * sin(t) / maxf(y.length(), 0.01)
			_vertex(ring[0] + x * cos(t) + y * sin(t), n.normalized() - ahead.normalized() * slope, aux)
		if before >= 0:
			for k in sides:
				_quad(before + k, first + k, first + k + 1, before + k + 1)
		if r == 0 or r == rings.size() - 1:
			var tip := _vertex(ring[0], ahead * (-1.0 if r == 0 else 1.0), aux)
			for k in sides:
				if r == 0:
					_i.append_array([tip, first + k, first + k + 1])
				else:
					_i.append_array([tip, first + k + 1, first + k])
		before = first


func _ball(o: Vector3, b: Basis, h: Vector3, n: int, m: int, aux := Vector4.ZERO, half := false) -> void:
	var first := _p.size()
	for i in m + 1:
		var f := PI * (0.5 if half else 1.0) * i / m
		for j in n + 1:
			var t := TAU * j / n
			var d := Vector3(sin(f) * cos(t), cos(f), sin(f) * sin(t))
			_vertex(o + b * (d * h), b * (d / h), aux)
	for i in m:
		for j in n:
			var a := first + i * (n + 1) + j
			_quad(a, a + 1, a + n + 2, a + n + 1)


## Lauze taillée : contour (x, z) dans le repère `f`, épaisseur le long de y ; le dessus se
## bombe un peu et le chant est abattu.
func _slate(f: Transform3D, outline: Array, thick: float, aux := Vector4.ZERO) -> void:
	var mid := Vector2.ZERO
	for q: Vector2 in outline:
		mid += q / outline.size()
	for side: float in ([1.0, -1.0] if _fine["small"] else [1.0]):
		var n := f.basis.y.normalized() * side
		var c := _vertex(f * Vector3(mid.x, 0, mid.y) + n * thick, n, aux)
		var first := _p.size()
		for q: Vector2 in outline:
			var out := (f.basis * Vector3(q.x - mid.x, 0, q.y - mid.y)).normalized()
			_vertex(f * Vector3(lerpf(mid.x, q.x, 0.9), 0, lerpf(mid.y, q.y, 0.9)) + n * thick * 0.75, n + out * 0.45, aux)
			_vertex(f * Vector3(q.x, 0, q.y), out + n * 0.35, aux)
		var count := outline.size()
		for k in count:
			var a := first + k * 2
			var b := first + (k + 1) % count * 2
			if side > 0.0:
				_i.append_array([c, b, a])
				_quad(a, b, b + 1, a + 1)
			else:
				_i.append_array([c, a, b])
				_quad(b, a, a + 1, b + 1)


# --- Morceaux -----------------------------------------------------------------------------

func _spine() -> void:
	_kind = Kind.STONE
	var rings := []
	for i in range(0, DragonPose.N, _fine["skip"]):
		var f := _rest[i]
		rings.append([f.origin, f.basis.x, f.basis.y, Vector3(i, i, 0)])
	_tube(rings, _fine["sides"])
	# Bout de queue : trois lauzes en feuille.
	_kind = Kind.LAUZE
	_bone = Vector3.ZERO
	var tail := _rest[0].origin
	for k in 3 if _fine["small"] else 1:
		var turn := (k - 1) * 0.5 if _fine["small"] else 0.0
		var f := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, turn * 0.4), tail + Vector3(0, 0.05 * k, -0.5))
		_slate(f, [Vector2(-0.2, 0), Vector2(0.2, 0), Vector2(0.62, 0.9), Vector2(0.5, 1.7), Vector2(0.0, 2.3), Vector2(-0.45, 1.6), Vector2(-0.55, 0.8)],
			0.09, Vector4(0.5, 0.5, 30 + k, 0))


## Chaque lauze : une bande pliée en son milieu, large, au bout arrondi.
func _wings() -> void:
	const ROWS := [[0.0, 0.0, 1.0], [0.5, -0.03, 1.02], [1.0, -0.02, 1.0], [1.5, 0.0, 0.97], [1.82, 0.08, 0.86], [2.0, 0.27, 0.66]]
	for l in 2 * DragonPose.LAUZES:
		var one := DragonPose.BONE_WING + l * 2
		var right := l >= DragonPose.LAUZES
		_kind = Kind.LAUZE
		for side: float in [1.0, -1.0]:
			var up := side * (1.0 if right else -1.0) # le dessus en vol
			var first := _p.size()
			for r: Array in ROWS:
				var t: float = r[0]
				var far := t > 1.0
				var f := _rest[one + int(far)]
				_bone = Vector3(one, one + 1, clampf((t - 0.75) * 2.0, 0.0, 1.0))
				var lift := f.basis.y * side
				for e: Array in [[r[1], 0.35, -0.55], [lerpf(r[1], r[2], 0.12), 1.0, -0.1], [lerpf(r[1], r[2], 0.88), 1.0, 0.1], [r[2], 0.35, 0.55]]:
					var p := f * Vector3(e[0], 0, t - 1.0 if far else t) + lift * 0.12 * float(e[1])
					var n := lift + f.basis.x.normalized() * float(e[2])
					if t >= 2.0:
						n += f.basis.z.normalized() * 0.6
					_vertex(p, n, Vector4(e[0], t, l, up))
			for r in ROWS.size() - 1:
				for k in 3:
					var a := first + r * 4 + k
					if side > 0.0:
						_quad(a, a + 1, a + 5, a + 4)
					else:
						_quad(a, a + 4, a + 5, a + 1)
	# L'os du bord d'attaque.
	_kind = Kind.WING_BONE
	for s in 2:
		var rings := []
		for l in DragonPose.LAUZES + 1:
			var one := DragonPose.BONE_WING + (s * DragonPose.LAUZES + mini(l, DragonPose.LAUZES - 1)) * 2
			var f := _rest[one]
			var at := f * Vector3(0.0 if l < DragonPose.LAUZES else 0.95, 0, 0.03)
			var g := lerpf(0.56, 0.15, float(l) / DragonPose.LAUZES)
			var along := f.basis.x.normalized()
			var y := f.basis.y.normalized()
			var z := along.cross(y)
			rings.append([at, z * g, y * g, Vector3(one, one, 0)])
		_tube(rings, maxi(_fine["sides"] / 2, 4))


func _legs() -> void:
	for leg in 4:
		var bone := DragonPose.BONE_LEG + leg * 3
		var hip := _rest[bone].origin
		var knee := _rest[bone + 1].origin
		var foot := _rest[bone + 2].origin
		var r := 0.55 if leg < 2 else 0.66
		_kind = Kind.STONE
		var rings := []
		for e: Array in [[hip.lerp(knee, -0.15), 1.15, Vector3(bone, bone, 0)], [hip.lerp(knee, 0.3), 1.2, Vector3(bone, bone, 0)], [hip.lerp(knee, 0.72), 0.9, Vector3(bone, bone + 1, 0.12)],
				[knee, 0.76, Vector3(bone, bone + 1, 0.5)], [knee.lerp(foot, 0.4), 0.62, Vector3(bone, bone + 1, 0.95)], [knee.lerp(foot, 0.88), 0.6, Vector3(bone + 1, bone + 1, 0)]]:
			rings.append([e[0], Vector3.RIGHT * r * float(e[1]), Vector3.ZERO, e[2]])
		for k in rings.size():
			var d: Vector3 = (rings[mini(k + 1, rings.size() - 1)][0] - rings[maxi(k - 1, 0)][0]).normalized()
			rings[k][2] = d.cross(Vector3.LEFT).normalized() * (rings[k][1] as Vector3).length() * 1.12
		_tube(rings, maxi(_fine["sides"] * 2 / 3, 4))
		_bone = Vector3(bone + 2, bone + 2, 0)
		var n: int = maxi(_fine["sides"] * 2 / 3, 5)
		_ball(foot + Vector3(0, 0.24, -0.15), Basis.IDENTITY, Vector3(r * 1.12, 0.36, r * 1.35), n, 4)
		if _fine["small"]:
			for t in 3: # trois orteils ronds
				_ball(foot + Vector3((t - 1) * r * 0.66, 0.17, -0.15 - r * (1.25 if t == 1 else 1.08)), Basis.IDENTITY, Vector3(r * 0.38, 0.24, r * 0.46), maxi(n - 3, 5), 3)


func _head() -> void:
	var bone := DragonPose.BONE_HEAD
	var h := _rest[bone]
	_kind = Kind.HEAD
	var sides: int = maxi(_fine["sides"], 6)
	var rings := []
	for e: Array in HEAD_LOFT:
		rings.append([h * Vector3(0, e[1], e[0]), h.basis.x * float(e[2]), h.basis.y * float(e[3]), Vector3(bone, bone, 0)])
	_tube(rings, sides)
	for s in 2:
		var x := -1.0 if s == 0 else 1.0
		_kind = Kind.LAUZE
		_bone = Vector3(bone + 1 + s, bone + 1 + s, 0)
		var ear := _rest[bone + 1 + s] * Transform3D(Basis(Vector3.UP, 0.42 * x) * Basis(Vector3.RIGHT, 0.42) * Basis(Vector3.BACK, -0.5 * x), Vector3.ZERO)
		_slate(ear, [Vector2(-0.18, 0), Vector2(0.18, 0), Vector2(0.4, 0.55), Vector2(0.36, 1.15), Vector2(0.06, 1.75), Vector2(-0.26, 1.2), Vector2(-0.34, 0.5)], 0.08, Vector4(0.5, 0.5, 40 + s, 0))
		var n: int = _fine["eyes"][0]
		var rows: int = _fine["eyes"][1]
		var lid := _rest[DragonPose.BONE_LID + s]
		_kind = Kind.EYE
		_bone = Vector3(bone, bone, 0)
		_eyeball(lid, DragonPose.EYE_SIZE, n, rows)
		_kind = Kind.LID
		_bone = Vector3(DragonPose.BONE_LID + s, DragonPose.BONE_LID + s, 0)
		# Ses pans plats passent au large de l'œil : moins il y en a, plus elle est grande.
		var wide := 1.02 / (cos(PI / n) * cos(PI / 4.0 / rows))
		_ball(lid.origin, lid.basis * Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ONE * DragonPose.EYE_SIZE * wide, n, rows, Vector4.ZERO, true)


## L'œil : une demi-boule dont l'iris se peint d'après l'écart à son axe.
func _eyeball(f: Transform3D, r: float, n: int, rows: int) -> void:
	var first := _p.size()
	for i in rows + 1:
		var a := PI * 0.5 * i / rows
		for j in n + 1:
			var t := TAU * j / n
			var d := Vector3(sin(a) * cos(t), sin(a) * sin(t), -cos(a))
			_vertex(f.origin + f.basis * d * r, f.basis * d, Vector4(d.x, d.y, 0, 0))
	for i in rows:
		for j in n:
			var a := first + i * (n + 1) + j
			_quad(a, a + n + 1, a + n + 2, a + 1)


## Petites lauzes dressées sur l'échine.
func _back() -> void:
	_kind = Kind.LAUZE
	for i in range(5, 21, 2):
		var f := _rest[i]
		_bone = Vector3(i, i, 0)
		var k := sin(PI * (i - 3.0) / 19.0)
		var up := f.basis.y.normalized()
		var back := f.basis.z.normalized()
		var lean := (up + back * 1.1).normalized()
		var side := f.basis.x.normalized()
		var g := Transform3D(Basis(back, side, lean), f.origin + f.basis.y * 0.84)
		var s := 0.4 + 0.6 * k
		_slate(g, [Vector2(-0.55, 0) * s, Vector2(0.6, 0) * s, Vector2(0.5, 0.75) * s, Vector2(0.12, 1.05) * s, Vector2(-0.35, 0.7) * s], 0.13, Vector4(0.5, 0.5, 20 + i, 0))


## Mousse posée sur lui pendant qu'il dormait (elle tombe au réveil), et fleurs qui restent.
func _moss() -> void:
	_kind = Kind.MOSS
	for k in int(_fine["moss"]):
		var i := _rng.randi_range(4, 21)
		var t := _rng.randf_range(0.18, 0.82) * PI
		var o := _on_ring(i, t)
		var up: Vector3 = o[1]
		var s := _rng.randf_range(0.45, 1.0) * (0.35 + _rest[i].basis.x.length() * 0.45)
		var b := Basis(Quaternion(Vector3.UP, up))
		_ball(o[0], b, Vector3(s, s * 0.34, s * _rng.randf_range(0.8, 1.2)), 7, 3, Vector4(o[0].x, o[0].y, o[0].z, _rng.randf()))
	# Le jardin du creux : on y marche, il reste.
	_bone = Vector3(DragonPose.BONE_GARDEN, DragonPose.BONE_GARDEN, 0)
	_ball(Vector3.ZERO, Basis.IDENTITY, DragonBody.GARDEN[1], _fine["garden"][0], _fine["garden"][1], Vector4(0, 0, 0, STAYS), true)
	_kind = Kind.FLOWER
	for k in int(_fine["flowers"]):
		_tint = PETALS[k % PETALS.size()]
		var o: Array
		if k % 3 == 0:
			var t := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * 0.8
			var h: Vector3 = DragonBody.GARDEN[1]
			var p := Vector3(cos(t) * r * h.x, h.y * sqrt(1.0 - r * r), sin(t) * r * h.z)
			o = [p, (p / h / h).normalized()]
			_bone = Vector3(DragonPose.BONE_GARDEN, DragonPose.BONE_GARDEN, 0)
		else:
			o = _on_ring(_rng.randi_range(5, 22), _rng.randf_range(0.25, 0.75) * PI)
		_flower(o[0] + o[1] * 0.1, o[1], _rng.randf_range(0.1, 0.17))
	_tint = Color.WHITE


## Point du dos, et vers où il regarde ; l'os suivi est réglé.
func _on_ring(i: int, t: float) -> Array:
	var f := _rest[i]
	_bone = Vector3(i, i, 0)
	var p := f.origin + f.basis.x * cos(t) + f.basis.y * sin(t)
	return [p, (f.basis.x.normalized() * cos(t) + f.basis.y.normalized() * sin(t)).normalized()]


func _flower(o: Vector3, up: Vector3, s: float) -> void:
	var b := Basis(Quaternion(Vector3.UP, up))
	var c := _vertex(o + up * s * 0.3, up, Vector4(0, 0, 0, 0))
	var first := _p.size()
	for k in 10:
		var r := s if k % 2 == 0 else s * 0.55
		_vertex(o + b * Vector3(cos(TAU * k / 10.0) * r, 0, sin(TAU * k / 10.0) * r), up, Vector4(1, 0, 0, 0))
	for k in 10:
		_i.append_array([c, first + k, first + (k + 1) % 10])
