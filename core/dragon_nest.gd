class_name DragonNest
extends RefCounted
## Le dragon endormi à son nid, dans le monde : la seule réponse, chez le serveur comme
## chez les joueurs, pour marcher dessus, le viser, refuser un coup de pioche ou un bloc,
## tenir une base à distance (docs/plan_creatures.md §5.4). Un relevé de son dos
## (DragonBody.top) au pas de STEP, fait une fois : `lay` peut tourner dans un fil.

const HALF := 7.0
## Roulé, sa tête est de ce côté (cap, radians, dans son repère).
const HEAD_YAW := 0.5
const STEP := 0.25
const SIDE := 57 # points par côté : 2 x HALF / STEP + 1
## Ce qui dépasse de moins du sol ne porte ni n'arrête rien.
const LEAST := 0.02
const RAY_STEP := 0.12

var place := Transform3D.IDENTITY
var body: DragonBody
var _tops := PackedFloat32Array()
var _floors := PackedFloat32Array()
var _inverse := Transform3D.IDENTITY
var _row := 0 # rang du sol qui reste à relever


## Relevé d'un trait ; en jeu, `begin`, `survey` à chaque image, puis `lay` dans un fil.
static func make(p_place: Transform3D, floor_at: Callable) -> DragonNest:
	var n := begin(p_place)
	while not n.survey(floor_at):
		pass
	n._curl()
	return n


static func begin(p_place: Transform3D) -> DragonNest:
	var n := DragonNest.new()
	n.place = p_place
	n._inverse = p_place.affine_inverse()
	n._floors.resize(SIDE * SIDE)
	return n


## Relève un rang de sol, sur le fil principal ; vrai une fois au bout. Un point sur deux,
## le reste entre eux : il est uni à cette échelle. `floor_at` : Callable(x, z) du monde ->
## hauteur du sol montré.
func survey(floor_at: Callable) -> bool:
	if _row < SIDE:
		for a in range(0, SIDE, 2):
			var p := place * Vector3(a * STEP - HALF, 0, _row * STEP - HALF)
			var y: float = floor_at.call(p.x, p.z)
			_floors[_row * SIDE + a] = (y if is_finite(y) else place.origin.y) - place.origin.y
		_row += 2
	return _row >= SIDE


func _curl() -> void:
	for i in SIDE * SIDE:
		var a := i % SIDE
		var b := i / SIDE
		if a % 2 == 1 or b % 2 == 1:
			var a0 := a - a % 2
			var b0 := b - b % 2
			_floors[i] = (_floors[b0 * SIDE + a0] + _floors[(b0 + b % 2 * 2) * SIDE + a0 + a % 2 * 2]) * 0.5
	body = DragonBody.asleep(ground)


## Relève le dos ; ne lit que ce que `survey` a gardé.
func lay() -> DragonNest:
	if body == null:
		_curl()
	var tops := PackedFloat32Array()
	tops.resize(SIDE * SIDE)
	for i in SIDE * SIDE:
		var t := body.top((i % SIDE) * STEP - HALF, (i / SIDE) * STEP - HALF)
		tops[i] = maxf(t, _floors[i] - 0.3) # à côté de lui : sous le sol
	_tops = tops
	return self


func is_laid() -> bool:
	return not _tops.is_empty()


static func _read(a: PackedFloat32Array, x: float, z: float) -> float:
	var u := clampf((x + HALF) / STEP, 0.0, SIDE - 1.001)
	var v := clampf((z + HALF) / STEP, 0.0, SIDE - 1.001)
	var i := int(u)
	var j := int(v)
	var k := j * SIDE + i
	u -= i
	v -= j
	# Les deux triangles de la case, comme dans `faces`.
	if u + v <= 1.0:
		return a[k] + (a[k + 1] - a[k]) * u + (a[k + SIDE] - a[k]) * v
	return a[k + SIDE + 1] + (a[k + SIDE] - a[k + SIDE + 1]) * (1.0 - u) + (a[k + 1] - a[k + SIDE + 1]) * (1.0 - v)


## Sol sous lui, dans son repère.
func ground(x: float, z: float) -> float:
	return _read(_floors, x, z)


## Hauteur (monde) de son dos au point (x, z), -INF à côté de lui.
func top_at(x: float, z: float) -> float:
	var l := _inverse * Vector3(x, place.origin.y, z)
	if _tops.is_empty() or absf(l.x) >= HALF or absf(l.z) >= HALF:
		return -INF
	var t := _read(_tops, l.x, l.z)
	return place.origin.y + t if t > ground(l.x, l.z) + LEAST else -INF


## Le point `p` (monde) est-il dans son corps ? Sous le sol qui le porte, non : on peut y
## avoir une galerie.
func fills(p: Vector3) -> bool:
	if p.y >= top_at(p.x, p.z):
		return false
	var l := _inverse * p
	return l.y > ground(l.x, l.z) - 0.5


## Le bloc `cell` est-il à lui : dans son corps, ou jusqu'à WS.GREAT_KEEP_BELOW blocs sous
## le sol qui le porte ?
func keeps(cell: Vector3i) -> bool:
	var top := -INF
	for d: Vector2 in [Vector2(0.5, 0.5), Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		top = maxf(top, top_at(cell.x + d.x, cell.z + d.y))
	if top <= cell.y:
		return false
	var l := _inverse * Vector3(cell.x + 0.5, place.origin.y, cell.z + 0.5)
	return cell.y + 1.0 > place.origin.y + ground(l.x, l.z) - WS.GREAT_KEEP_BELOW


## Distance de `from` au corps le long de `dir` (unitaire), INF s'il n'est pas touché avant
## `length`.
func ray(from: Vector3, dir: Vector3, length: float) -> float:
	if from.distance_to(place.origin) > length + HALF * 1.5 + 4.0:
		return INF
	var d := 0.0
	while d <= length:
		if fills(from + dir * d):
			return d
		d += RAY_STEP
	return INF


## Le bloc `cell` est-il là où il s'étendrait, couché en `at` ? Tant qu'il vole, rien ne s'y
## prend ni ne s'y pose ; où l'on a bâti avant, il ne vient pas (GreatKeeper.is_bed_free).
static func awaits(at: Vector3, cell: Vector3i) -> bool:
	return cell.y >= at.y - WS.GREAT_NEST_DROP_MOST - WS.GREAT_KEEP_BELOW \
		and Vector2(cell.x + 0.5 - at.x, cell.z + 0.5 - at.z).length() <= WS.GREAT_NEST_HALF + 0.5


## Colonnes qu'il couvre : aucune base ne les prend.
func columns() -> Rect2i:
	var at := Vector2i(floori(place.origin.x), floori(place.origin.z))
	return Rect2i(at - Vector2i.ONE * WS.GREAT_NEST_HALF, Vector2i.ONE * (2 * WS.GREAT_NEST_HALF + 1))


## Par où l'on y grimpe à pied et par petits sauts : du sol au plus haut point que l'on
## atteint, dans le monde. Pour les essais : ni le jeu ni le joueur n'en ont besoin.
func climb() -> PackedVector3Array:
	var high := func(c: Vector2i) -> float: return maxf(_tops[c.y * SIDE + c.x], _floors[c.y * SIDE + c.x])
	var parent := {}
	var next: Array[Vector2i] = []
	for i in range(1, SIDE - 1):
		for c: Vector2i in [Vector2i(i, 1), Vector2i(i, SIDE - 2), Vector2i(1, i), Vector2i(SIDE - 2, i)]:
			parent[c] = c
			next.append(c)
	var best := next[0]
	var n := 0
	while n < next.size():
		var c := next[n]
		n += 1
		if high.call(c) - _floors[c.y * SIDE + c.x] > high.call(best) - _floors[best.y * SIDE + best.x]:
			best = c
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var to := c + Vector2i(dx, dy)
				if parent.has(to) or to.x < 1 or to.y < 1 or to.x > SIDE - 2 or to.y > SIDE - 2 or high.call(to) - high.call(c) > 1.0:
					continue
				var slope := Vector2(high.call(to + Vector2i.RIGHT) - high.call(to + Vector2i.LEFT), high.call(to + Vector2i.DOWN) - high.call(to + Vector2i.UP)) / (2.0 * STEP)
				if slope.length() < 1.0:
					parent[to] = c
					next.append(to)
	var out := PackedVector3Array([place * _at(best, high.call(best))])
	while parent[best] != best:
		best = parent[best]
		out.append(place * _at(best, high.call(best)))
	out.reverse()
	return out


static func _at(c: Vector2i, y: float) -> Vector3:
	return Vector3(c.x * STEP - HALF, y, c.y * STEP - HALF)


## Triangles du dos, dans son repère, pour que le Passeur marche dessus.
func faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	for j in SIDE - 1:
		for i in SIDE - 1:
			var k := j * SIDE + i
			var over := false
			for c: int in [k, k + 1, k + SIDE, k + SIDE + 1]:
				over = over or _tops[c] > _floors[c]
			if over:
				var a := _point(k)
				var b := _point(k + 1)
				var c := _point(k + SIDE)
				var d := _point(k + SIDE + 1)
				out.append_array([a, b, c, b, d, c])
	return out


func _point(k: int) -> Vector3:
	return Vector3((k % SIDE) * STEP - HALF, _tops[k], (k / SIDE) * STEP - HALF)
