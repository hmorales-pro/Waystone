class_name TurtleMesh
extends RefCounted
## Le corps de la tortue-île et de ses trois petits : un seul maillage pour la famille, dans
## la pose de fabrication (TurtlePose.rest), chacun à la taille de la mère : ses os le
## placent et le réduisent. Le dos part de GreatShape, la nageoire droite aussi : on marche
## sur ce que l'on voit. Tout est modelé ici. Pur : se calcule dans un fil.
##   CUSTOM0 : os, second os, part du second, matière (Kind)
##   CUSTOM1 : œil : place dedans (x devant, y haut) ; tête : place sur elle ; plante : son
##             pied (xyz) et la part de sa hauteur (w)
##   COLOR : r ombre (0 au creux, 1 dehors), g hasard, b qui (0 la mère, puis 1 à 3, sur 3)

enum Kind { SHELL, BELLY, SKIN, HEAD, EYE, BARK, LEAF, GRASS }

const FAMILY := 4
## Par finesse : de loin, à mi-distance, basse, moyenne, haute ; la mère, puis un petit.
## shell : côtés, rangs du dos, rangs du ventre ; head : côtés ; fin : côtés et rangs ;
## leaf : côtés et rangs d'une boule de feuilles ; grass : touffes.
const FINE := [
	[{"shell": [9, 2, 0], "head": 4, "rings": 4, "fin": [], "leaf": [4, 2], "leaves": 1, "grass": 0}, {"shell": [6, 1, 0], "head": 0, "rings": 0, "fin": [], "leaf": [4, 2], "leaves": 1, "grass": 0}],
	[{"shell": [13, 4, 1], "head": 5, "rings": 2, "fin": [4, 3], "leaf": [4, 3], "leaves": 2, "grass": 0}, {"shell": [6, 2, 1], "head": 4, "rings": 3, "fin": [4, 2], "leaf": [5, 2], "leaves": 1, "grass": 0}],
	[{"shell": [20, 8, 3], "head": 9, "rings": 1, "fin": [8, 6], "leaf": [6, 4], "leaves": 3, "grass": 3}, {"shell": [10, 3, 1], "head": 6, "rings": 2, "fin": [4, 3], "leaf": [5, 3], "leaves": 1, "grass": 0}],
	[{"shell": [28, 11, 3], "head": 11, "rings": 1, "fin": [9, 7], "leaf": [9, 5], "leaves": 5, "grass": 40}, {"shell": [13, 4, 1], "head": 7, "rings": 2, "fin": [5, 3], "leaf": [6, 3], "leaves": 2, "grass": 0}],
	[{"shell": [36, 13, 4], "head": 13, "rings": 1, "fin": [10, 8], "leaf": [10, 6], "leaves": 5, "grass": 70}, {"shell": [15, 5, 1], "head": 8, "rings": 2, "fin": [5, 4], "leaf": [7, 4], "leaves": 2, "grass": 0}],
]
## Ses écailles : milieu (de -1 à 1, en travers et en long) et rayon (blocs). Le shader les
## peint d'après les mêmes (ECAILLES, tortue_os.gdshaderinc ; testé).
const SCUTES: Array[Vector3] = [Vector3(0, -0.70, 1.35), Vector3(0.02, -0.36, 1.55), Vector3(-0.02, 0.02, 1.70), Vector3(0.02, 0.40, 1.55), Vector3(0, 0.73, 1.25),
	Vector3(-0.47, -0.55, 1.30), Vector3(0.47, -0.55, 1.30), Vector3(-0.56, -0.16, 1.50), Vector3(0.56, -0.16, 1.50),
	Vector3(-0.56, 0.24, 1.50), Vector3(0.56, 0.24, 1.50), Vector3(-0.45, 0.61, 1.25), Vector3(0.45, 0.61, 1.25)]
## Leurs arbustes, à la taille de la mère : hauteur, et de quel côté chacun penche.
const TALL: Array[float] = [3.1, 4.1, 3.7, 4.4]
const LEAN: Array[Vector3] = [Vector3(0.5, 0, 1.0), Vector3(-0.3, 0, 1.1), Vector3(0.5, 0, 0.7), Vector3(-0.4, 0, 0.9)]
const BULGE := 0.20 # ce dont une écaille se bombe
const SINK := 0.07 # ce dont le joint est en creux

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _a := PackedFloat32Array()
var _b := PackedFloat32Array()
var _i := PackedInt32Array()
var _outward := {} # premier indice des triangles déjà tournés vers dehors
var _rest := TurtlePose.rest()
var _fine: Dictionary
var _kind := Kind.SHELL
var _who := 0
var _rng := RandomNumberGenerator.new()


## Finesse 0 (de loin) à 4 (haute).
static func build(fine: int) -> ArrayMesh:
	var m := TurtleMesh.new()
	for who in FAMILY:
		m._who = who
		m._fine = FINE[fine][mini(who, 1)]
		m._rng.seed = 31 + who
		m._make()
	return m._finish()


func _finish() -> ArrayMesh:
	for t in range(0, _i.size(), 3): # le devant de chaque triangle du côté de ses normales
		if _outward.has(t) or int(_a[_i[t] * 4 + 3]) == Kind.GRASS: # un brin se voit des deux côtés
			continue
		_turn(t, _n[_i[t]] + _n[_i[t + 1]] + _n[_i[t + 2]])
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
	out.custom_aabb = AABB(Vector3(-34, -5, -34), Vector3(68, 13, 68)) # la famille, où qu'elle soit
	return out


## Le triangle `t` (son premier indice) montre son devant du côté de `out`.
func _turn(t: int, out: Vector3) -> void:
	var a := _p[_i[t]]
	if (a - _p[_i[t + 2]]).cross(a - _p[_i[t + 1]]).dot(out) < 0.0:
		var k := _i[t + 1]
		_i[t + 1] = _i[t + 2]
		_i[t + 2] = k


func _vertex(p: Vector3, n: Vector3, bone: Vector3, aux := Vector4.ZERO, shade := 1.0, luck := 0.5) -> int:
	_p.append(p)
	_n.append(n.normalized())
	_c.append(Color(shade, luck, _who / 3.0))
	_a.append_array([_who * TurtlePose.BONES + bone.x, _who * TurtlePose.BONES + bone.y, bone.z, float(_kind)])
	_b.append_array([aux.x, aux.y, aux.z, aux.w])
	return _p.size() - 1


func _make() -> void:
	_shell()
	if _fine["head"] > 0:
		_head()
	if not (_fine["fin"] as Array).is_empty():
		for f in 2:
			_fin(f)
			_rear(f)
	_bush()
	_grass()


## Ce que les écailles ajoutent au dos, en (x, z).
static func relief(x: float, z: float) -> float:
	var out := -SINK
	for s in SCUTES:
		var d := Vector2(x - s.x * 6.0, z - s.y * 7.6).length() / s.z
		out = maxf(out, lerpf(-SINK, BULGE, (1.0 - pow(minf(d, 1.0), 3.0))))
	var edge := Vector2(x / 6.0, z / 7.6).length()
	return out * (1.0 - smoothstep(0.88, 1.0, edge))


## Un point du dos : `down`, 0 au sommet, 1 au bord ; au-delà, le ventre.
static func _back(down: float, turn: float) -> Vector3:
	var o: Vector3 = GreatShape.TURTLE[0][0]
	var h: Vector3 = GreatShape.TURTLE[0][1]
	var f := down * PI * 0.5
	var p := o + Vector3(sin(f) * cos(turn) * h.x, cos(f) * (h.y if down <= 1.0 else float(GreatShape.TURTLE[0][2])), sin(f) * sin(turn) * h.z)
	if down < 1.0:
		p.y += relief(p.x, p.z)
	else:
		p.y = maxf(p.y, o.y - 1.75) # le ventre est plat
	return p


static func _back_normal(down: float, turn: float) -> Vector3:
	if down < 0.02:
		return Vector3.UP
	return (_back(down + 0.03, turn) - _back(down - 0.03, turn)).cross(_back(down, turn - 0.05) - _back(down, turn + 0.05)).normalized()


func _shell() -> void:
	var n: int = _fine["shell"][0]
	var ups: int = _fine["shell"][1]
	var downs: int = _fine["shell"][2]
	var downs_at := []
	for i in ups + 1:
		downs_at.append(pow(float(i) / ups, 0.85))
	for i in downs:
		downs_at.append(1.0 + float(i + 1) / downs)
	var first := _p.size()
	for i in downs_at.size():
		_kind = Kind.SHELL if i <= ups else Kind.BELLY
		for j in n + 1:
			var turn := TAU * (j % n) / n + 0.05 * (i % 2)
			var p := _back(downs_at[i], turn)
			_vertex(p, _back_normal(downs_at[i], turn), Vector3.ZERO, Vector4.ZERO, smoothstep(-SINK, BULGE * 0.6, relief(p.x, p.z)))
	for i in downs_at.size() - 1:
		for j in n:
			var a := first + i * (n + 1) + j
			if i > 0:
				_i.append_array([a, a + 1, a + n + 2])
			if i < downs_at.size() - 2 or downs == 0:
				_i.append_array([a, a + n + 2, a + n + 1])


## Un tube : anneaux [milieu, demi-largeur, demi-hauteur, os (Vector3)], le long de -z ;
## fermé devant. Sa section est un peu carrée en haut : un crâne, pas un tuyau.
func _tube(rings: Array, sides: int, step: int, aux := false) -> void:
	var kept := []
	for i in range(0, rings.size() - 1, step):
		kept.append(rings[i])
	kept.append(rings[-1])
	var before := -1
	for r in kept.size():
		var first := _p.size()
		var one: Array = kept[r]
		var ahead: Array = kept[mini(r + 1, kept.size() - 1)]
		var behind: Array = kept[maxi(r - 1, 0)]
		var long := maxf((behind[0] as Vector3).z - (ahead[0] as Vector3).z, 0.01)
		for k in sides + 1:
			var t := TAU * (k % sides) / sides
			var d := Vector3(cos(t), sin(t), 0)
			var p: Vector3 = one[0] + d * Vector3(one[1], one[2], 0)
			var slope := (float(ahead[1]) - float(behind[1])) / long
			var n := Vector3(d.x / one[1], d.y / one[2], 0).normalized() + Vector3(0, 0, slope)
			var local := p - _rest[TurtlePose.HEAD].origin
			_vertex(p, n, one[3], Vector4(local.x, local.y, local.z, 1) if aux else Vector4.ZERO)
		if before >= 0:
			for k in sides:
				_i.append_array([before + k, first + k, first + k + 1, before + k, first + k + 1, before + k + 1])
		before = first
	var tip: Vector3 = kept[-1][0]
	var local := tip - _rest[TurtlePose.HEAD].origin
	var end := _vertex(tip + Vector3(0, 0, -0.04), Vector3.FORWARD, kept[-1][3], Vector4(local.x, local.y, local.z, 1) if aux else Vector4.ZERO)
	for k in sides:
		_i.append_array([end, before + k, before + k + 1])


func _head() -> void:
	var sides: int = _fine["head"]
	var step: int = _fine["rings"]
	var o := _rest[TurtlePose.HEAD].origin
	_kind = Kind.SKIN
	var rings := []
	for r: Array in [[1.2, 1.25, 1.00, TurtlePose.BODY, TurtlePose.NECK, 0.6], [0.4, 1.14, 0.95, TurtlePose.BODY, TurtlePose.NECK, 0.9], [-0.5, 1.00, 0.86, TurtlePose.NECK, TurtlePose.NAPE, 0.0],
			[-1.3, 0.90, 0.80, TurtlePose.NECK, TurtlePose.NAPE, 0.2], [-1.9, 0.85, 0.77, TurtlePose.NECK, TurtlePose.NAPE, 0.5], [-2.5, 0.82, 0.76, TurtlePose.NECK, TurtlePose.NAPE, 0.85],
			[-3.2, 0.86, 0.80, TurtlePose.NAPE, TurtlePose.HEAD, 0.2], [-3.8, 0.92, 0.84, TurtlePose.NAPE, TurtlePose.HEAD, 0.6], [-4.3, 0.80, 0.74, TurtlePose.HEAD, TurtlePose.HEAD, 0.0]]:
		rings.append([TurtlePose.NECK_AT + Vector3(0, 0, r[0]), r[1], r[2], Vector3(r[3], r[4], r[5])])
	_tube(rings, sides, step)
	_kind = Kind.HEAD
	var bone := Vector3(TurtlePose.HEAD, TurtlePose.HEAD, 0)
	rings = []
	for r: Array in [[0.35, 0.05, 0.62, 0.55], [0.05, 0.08, 0.98, 0.86], [-0.45, 0.11, 1.14, 1.02], [-1.0, 0.10, 1.19, 1.05], [-1.55, 0.03, 1.12, 0.96],
			[-2.05, -0.09, 0.98, 0.78], [-2.45, -0.18, 0.74, 0.58], [-2.72, -0.24, 0.42, 0.34]]:
		rings.append([o + Vector3(0, r[1], r[0]), r[2], r[3], bone])
	_tube(rings, sides + 1, step, true)
	if step > 2:
		return
	_kind = Kind.EYE
	for f in 2: # l'œil : une lentille posée sur la joue, sous une paupière lourde (peinte)
		var s := f * 2.0 - 1.0
		var out := Vector3(s * 0.80, 0.20, -0.66).normalized()
		var ahead := (Vector3.FORWARD - out * Vector3.FORWARD.dot(out)).normalized()
		var up := ahead.cross(out) * s
		var at := o + Vector3(s * 0.88, 0.26, -1.76)
		var n := 8 if sides < 12 else 12
		var middle := _vertex(at + out * 0.17, out, bone)
		var first := _p.size()
		for ring: Array in [[0.62, 0.13], [1.0, 0.0]]:
			for k in n + 1:
				var t := TAU * (k % n) / n
				var d := (ahead * cos(t) + up * sin(t))
				_vertex(at + d * 0.37 * float(ring[0]) + out * float(ring[1]), out + d * 0.5 * float(ring[0]), bone, Vector4(cos(t) * ring[0], sin(t) * ring[0], 0, 0))
		for k in n:
			_i.append_array([middle, first + k, first + k + 1])
			var a := first + k
			_i.append_array([a, a + n + 1, a + n + 2, a, a + n + 2, a + 1])


## Nageoire de devant : la boule de GreatShape.QUAY, son bout tiré vers l'arrière.
func _fin(f: int) -> void:
	_kind = Kind.SKIN
	var s := f * 2.0 - 1.0
	var o: Vector3 = GreatShape.QUAY[0]
	var h: Vector3 = GreatShape.QUAY[1]
	var n: int = _fine["fin"][0]
	var rows: int = _fine["fin"][1]
	var bone := TurtlePose.FIN + f * 2
	var before := -1
	for i in rows + 1:
		var u := -cos(PI * i / rows) # de l'épaule au bout
		var r := sqrt(maxf(1.0 - u * u, 0.0))
		var root := smoothstep(-0.2, -0.8, u) # l'épaule reste épaisse, dans le corps
		var first := _p.size()
		for k in n + 1:
			var t := TAU * (k % n) / n
			var y := sin(t)
			var tall: float = h.y if y > 0.0 else lerpf(0.42, float(GreatShape.QUAY[2]), smoothstep(-0.7, 0.1, u))
			var p := o + Vector3(u * h.x, y * tall * maxf(r, 0.55 * root), cos(t) * h.z * maxf(r, 0.62 * root) + 0.15 * maxf(u, 0.0) * maxf(u, 0.0))
			var normal := Vector3(u / h.x, y / tall, cos(t) * r / h.z)
			_vertex(p * Vector3(s, 1, 1), normal * Vector3(s, 1, 1), Vector3(bone, bone + 1, smoothstep(7.5, 9.7, p.x)))
		if before >= 0:
			for k in n:
				_i.append_array([before + k, first + k, first + k + 1, before + k, first + k + 1, before + k + 1])
		before = first


func _rear(f: int) -> void:
	_kind = Kind.SKIN
	var s := f * 2.0 - 1.0
	var way := Vector3(s * 0.62, -0.10, 0.78).normalized()
	var side := way.cross(Vector3.UP).normalized()
	var up := side.cross(way)
	_ball(_rest[TurtlePose.REAR + f].origin + way * 1.35, Basis(side, up, way), Vector3(0.95, 0.34, 1.9), _fine["fin"][0], maxi(int(_fine["fin"][1]) / 2, 3), TurtlePose.REAR + f)


func _ball(o: Vector3, b: Basis, h: Vector3, n: int, m: int, bone: int, foot := Vector4.ZERO, bump := 0.0) -> void:
	var first := _p.size()
	var from := _i.size()
	for i in m + 1:
		var f := PI * i / m
		for j in n + 1:
			var t := TAU * (j % n) / n + 0.4 * i
			var d := Vector3(sin(f) * cos(t), cos(f), sin(f) * sin(t))
			var normal := b * (d / h)
			var p := o + b * (d * h)
			p += normal.normalized() * bump * sin(p.x * 3.1 + p.y * 2.3) * sin(p.z * 2.9 - p.y * 1.7)
			_vertex(p, normal, Vector3(bone, bone, 0), foot, 0.5 + 0.5 * d.y)
	for i in m:
		for j in n:
			var a := first + i * (n + 1) + j
			if i > 0:
				_i.append_array([a, a + 1, a + n + 2])
			if i < m - 1:
				_i.append_array([a, a + n + 2, a + n + 1])
	# Le dehors d'une boule se juge de son milieu : très plate, ses normales trompent au bout.
	for t in range(from, _i.size(), 3):
		_turn(t, (_p[_i[t]] + _p[_i[t + 1]] + _p[_i[t + 2]]) / 3.0 - o)
		_outward[t] = true


static func _on_back(x: float, z: float) -> Vector3:
	return Vector3(x, GreatShape.top(GreatShape.TURTLE, x, z) + relief(x, z), z)


## Le pied de son arbuste, un seul, que le vent du large a couché vers l'arrière.
static func _bush_foot() -> Vector3:
	return _on_back(-0.7, 1.75) - Vector3(0, 0.12, 0)


## Ses boules de feuilles, dans le repère de chacun, à la taille de la mère : [milieu,
## demi-tailles], comme un corps de GreatShape.
static func leaves(who: int) -> Array:
	var tall := TALL[who]
	var top := _bush_foot() + Vector3.UP * tall * 0.68 + LEAN[who] * tall * 0.34
	var wide := tall * (1.0 if who == 0 else 1.5)
	return [[0.10, 0.12, 0.10, 0.36, 0.20], [0.30, -0.02, 0.36, 0.27, 0.15], [-0.22, 0.02, -0.10, 0.25, 0.15], [-0.02, 0.27, 0.12, 0.22, 0.14], [0.05, -0.08, 0.52, 0.18, 0.11]].map(
		func(q: Array) -> Array: return [top + Vector3(q[0], q[1], q[2]) * wide, Vector3(q[3], q[4], q[3]) * wide])


func _bush() -> void:
	var lean := LEAN[_who]
	var tall := TALL[_who]
	var foot := _bush_foot()
	var small: bool = _fine["shell"][1] < 3
	var sides := 3 if _who > 0 or small else 6
	_kind = Kind.BARK
	var before := -1
	for r: Array in ([[0.0, 0.15], [1.0, 0.05]] if small else [[0.0, 0.30], [0.12, 0.17], [0.5, 0.12], [1.0, 0.06]]):
		var k: float = r[0]
		var at := foot + Vector3.UP * tall * 0.66 * sin(k * 1.35) / sin(1.35) + lean * tall * 0.34 * k * k
		var first := _p.size()
		for j in sides + 1:
			var t := TAU * (j % sides) / sides
			var d := Vector3(cos(t), 0, sin(t))
			_vertex(at + d * float(r[1]) * (1.0 if _who == 0 else 1.9), d + Vector3.UP * 0.1, Vector3.ZERO, Vector4(foot.x, foot.y, foot.z, k * 0.6), k)
		if before >= 0:
			for j in sides:
				_i.append_array([before + j, first + j, first + j + 1, before + j, first + j + 1, before + j + 1])
		before = first
	_kind = Kind.LEAF
	for ball: Array in leaves(_who).slice(0, _fine["leaves"]):
		_ball(ball[0], Basis(Vector3.RIGHT, 0.12), ball[1], _fine["leaf"][0], _fine["leaf"][1], TurtlePose.BODY, Vector4(foot.x, foot.y, foot.z, 1.0), 0.06 * tall / 3.0)


## L'herbe rase : quelques touffes dans les joints, là où la terre s'est posée.
func _grass() -> void:
	_kind = Kind.GRASS
	var left: int = _fine["grass"]
	while left > 0:
		var x := _rng.randf_range(-4.6, 4.6)
		var z := _rng.randf_range(-6.0, 6.2)
		if Vector2(x / 6.0, z / 7.6).length() > 0.80 or relief(x, z) > 0.03:
			continue
		left -= 1
		var foot := _on_back(x, z)
		var luck := _rng.randf()
		for k in 3:
			var t := _rng.randf() * TAU
			var d := Vector3(cos(t), 0, sin(t))
			var high := _rng.randf_range(0.13, 0.27)
			var root := foot + d * 0.10
			var f := Vector4(root.x, root.y, root.z, 0)
			var a := _vertex(root + d.cross(Vector3.UP) * 0.07, Vector3.UP + d * 0.4, Vector3.ZERO, f, 0.0, luck)
			_vertex(root - d.cross(Vector3.UP) * 0.06, Vector3.UP + d * 0.4, Vector3.ZERO, f, 0.0, luck)
			f.w = 1.0
			_vertex(root + d * high * 0.75 + Vector3.UP * high, Vector3.UP + d * 0.4, Vector3.ZERO, f, 1.0, luck)
			_i.append_array([a, a + 1, a + 2, a, a + 2, a + 1])
