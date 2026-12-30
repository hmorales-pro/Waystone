class_name GiantSites
extends RefCounted
## Où le géant de mousse peut poser les pieds : les coins des cellules d'arbres, jamais dans
## un tronc, sur un sol à peu près plat, au sec, libre de tout ce qu'on a bâti. Et son chemin
## d'un coin à l'autre. Pur (seed, coordonnées, `free`) : se calcule dans un fil, après
## ShownGround.prepare_tables().

const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var shape: WorldShape
## Rect2i (colonnes) -> vrai si rien n'y est bâti ni gardé ; sans elle, tout est libre.
var free := Callable()
## Ce qu'on a bâti et abattu, pour ce qui se voit ; null : le pays de la graine.
var edits: ChunkEdits
## La partie se ferme : toute recherche en cours s'arrête là, sans chemin.
var stopped := false
var _tight := {} # ligne entre deux coins -> ce qu'elle coûte
var _feet := {} # coin -> hauteur, NAN s'il n'y a pas de place


static func make(p_shape: WorldShape, p_free := Callable(), p_edits: ChunkEdits = null) -> GiantSites:
	var s := GiantSites.new()
	s.shape = p_shape
	s.free = p_free
	s.edits = p_edits
	return s


## Hauteur d'un pied au coin `c`, NAN s'il n'y tient pas.
func foot(c: Vector2i) -> float:
	if not _feet.has(c):
		_feet[c] = _measure(c)
	return _feet[c]


## Son pied y est, ou il y va déjà : il en repart, quoi qu'on y ait posé depuis.
func stand(at: Vector3) -> void:
	_feet[corner_near(Vector2(at.x, at.z))] = at.y


## Tout ce que ses jambes balaient autour du coin `c` : ces colonnes doivent être libres.
static func around(c: Vector2i) -> Rect2i:
	return Rect2i(c * WS.TREE_CELL - Vector2i.ONE * (WS.TREE_CELL / 2), Vector2i.ONE * WS.TREE_CELL)


func _measure(c: Vector2i) -> float:
	var at := c * WS.TREE_CELL
	if at.x < WS.TREE_CELL or at.y < WS.TREE_CELL or at.x > WS.WORLD_SIZE - WS.TREE_CELL or at.y > WS.WORLD_SIZE - WS.TREE_CELL:
		return NAN
	var low := INF
	var high := -INF
	for i in 9:
		var p := Vector2(at) + (Vector2.ZERO if i == 8 else Vector2.from_angle(TAU * i / 8.0) * WS.GREAT_GIANT_FOOT)
		var y := ShownGround.surface_y(shape, p.x, p.y)
		low = minf(low, y)
		high = maxf(high, y)
	if high - low > WS.GREAT_GIANT_UNEVEN or low < WS.SEA_LEVEL + 0.2:
		return NAN
	if free.is_valid() and not free.call(around(c)):
		return NAN
	return minf((low + high) * 0.5, low + WS.GREAT_GIANT_FLOAT)


## Ce que coûtent les troncs tout près de la ligne qui part du coin `c` : il préfère passer
## là où ses jambes ont de la place, surtout en pente, où il plie les genoux.
func tight(c: Vector2i, side: int) -> float:
	var a := Vector2i(mini(c.x, c.x + SIDES[side].x), mini(c.y, c.y + SIDES[side].y))
	var key := Vector3i(a.x, a.y, side % 2)
	if not _tight.has(key):
		var out := 0.0
		for back in 2:
			var tree := WorldFeatures.tree_cell(shape, a.x - (back if side % 2 == 1 else 0), a.y - (back if side % 2 == 0 else 0))
			if tree.w > 0:
				var gap := absf(tree.y + 0.5 - a.y * WS.TREE_CELL) if side % 2 == 0 else absf(tree.x + 0.5 - a.x * WS.TREE_CELL)
				if gap < WS.TREE_CELL * 0.5:
					out += WS.GREAT_GIANT_TIGHT * (1.0 + absf(foot(a) - foot(a + SIDES[side % 2])))
		_tight[key] = out
	return _tight[key]


func point(c: Vector2i) -> Vector3:
	return Vector3(c.x * WS.TREE_CELL, foot(c), c.y * WS.TREE_CELL)


static func corner_near(at: Vector2) -> Vector2i:
	return Vector2i((at / WS.TREE_CELL).round())


## Chemin de `from` à `to`, à moins de `near` coins près, avec le moins de virages ; vide
## s'il n'y en a pas. Les virages se comptent : il va droit devant lui tant qu'il peut.
## `heading` : le sens d'où il arrive en `from` (rang dans SIDES), 4 : d'aucun.
func way(from: Vector2i, to: Vector2i, near := 0, heading := 4) -> PackedVector3Array:
	var out := PackedVector3Array()
	if is_nan(foot(from)):
		return out
	var cost := {}
	var before := {}
	var open := [] # [estimation, rang, état] ; état : coin et sens d'arrivée (4 : aucun)
	var first := Vector3i(from.x, from.y, heading)
	cost[first] = 0.0
	_push(open, [0.0, 0, first])
	var count := 0
	while not stopped and not open.is_empty() and count < WS.GREAT_GIANT_LOOKS:
		var s: Vector3i = _pop(open)[2]
		var c := Vector2i(s.x, s.y)
		if absi(c.x - to.x) + absi(c.y - to.y) <= near:
			while before.has(s):
				out.append(point(Vector2i(s.x, s.y)))
				s = before[s]
			out.append(point(from))
			out.reverse()
			return out
		var spent: float = cost[s]
		for d in 4:
			if s.z < 4 and d == (s.z + 2) % 4: # jamais demi-tour
				continue
			var n := c + SIDES[d]
			var y := foot(n)
			if is_nan(y) or absf(y - foot(c)) > WS.GREAT_GIANT_RISE:
				continue
			var next := Vector3i(n.x, n.y, d)
			var c2 := spent + 1.0 + (WS.GREAT_GIANT_TURN if s.z < 4 and s.z != d else 0.0) + absf(y - foot(c)) * 0.25 + tight(c, d)
			if c2 >= cost.get(next, INF):
				continue
			cost[next] = c2
			before[next] = s
			count += 1
			_push(open, [c2 + absi(n.x - to.x) + absi(n.y - to.y), count, next])
	return out


static func _less(a: Array, b: Array) -> bool:
	return a[0] < b[0] or a[0] == b[0] and a[1] > b[1]


static func _push(heap: Array, e: Array) -> void:
	heap.append(e)
	var i := heap.size() - 1
	while i > 0 and _less(heap[i], heap[(i - 1) / 2]):
		var up := (i - 1) / 2
		var k: Array = heap[i]
		heap[i] = heap[up]
		heap[up] = k
		i = up


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i := 0
	while true:
		var c := i * 2 + 1
		if c >= heap.size():
			break
		if c + 1 < heap.size() and _less(heap[c + 1], heap[c]):
			c += 1
		if not _less(heap[c], heap[i]):
			break
		var k: Array = heap[i]
		heap[i] = heap[c]
		heap[c] = k
		i = c
	return top
