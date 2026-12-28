class_name AnimalPath
extends RefCounted
## Le chemin d'une bête d'une colonne à une autre (A*, pur) : 8 voisines, jamais
## en coupant un coin. Borné (nombre de colonnes dépliées) et déterministe : à
## coût égal, la colonne mise en file la première passe la première.

## Coûts d'un pas droit et d'un pas en diagonale.
const STRAIGHT := 10
const DIAGONAL := 14


## Chemin de la colonne `start` (pieds en `feet`) vers `goal`. `probe` :
## (colonne) -> hauteur des pieds, AnimalGround.CLOSED ou PENDING. Arrivé à
## `near` colonnes de `goal` ; au plus `max_nodes` colonnes dépliées. Rend
## {"path": colonnes à suivre (sans le départ), "reached": bool, "pending":
## vrai si une colonne n'est pas encore calculée}. Sans arriver, le chemin va à
## la colonne la plus proche du but que l'on ait atteinte, si elle l'est plus
## que le départ ; sinon il est vide.
static func find(start: Vector2i, feet: int, goal: Vector2i, probe: Callable, max_nodes: int, near := 0) -> Dictionary:
	var path: Array[Vector2i] = []
	var heights := {start: feet}
	var cost := {start: 0}
	var from := {}
	var done := {}
	var open: Array = [] # tas de [estimation, rang d'entrée, colonne]
	var order := 0
	var best := start
	var best_h := _estimate(start, goal)
	var reached := false
	_push(open, [best_h, order, start])
	while not open.is_empty() and done.size() < max_nodes:
		var c: Vector2i = _pop(open)[2]
		if done.has(c):
			continue
		done[c] = true
		var h := _estimate(c, goal)
		if h < best_h:
			best = c
			best_h = h
		if maxi(absi(c.x - goal.x), absi(c.y - goal.y)) <= near:
			best = c
			reached = true
			break
		var here: int = heights[c]
		for k in AnimalKeeper.NEIGHBOURS.size():
			var n := c + AnimalKeeper.NEIGHBOURS[k]
			if done.has(n):
				continue
			var y: int = probe.call(n)
			if y == AnimalGround.PENDING:
				return {"path": path, "reached": false, "pending": true}
			if y < 0 or not AnimalKeeper._step_ok(here, y):
				continue
			if k % 2 == 1:
				var open_sides := true
				for side: int in [(k + 7) & 7, (k + 1) & 7]:
					var s: int = probe.call(c + AnimalKeeper.NEIGHBOURS[side])
					if s == AnimalGround.PENDING:
						return {"path": path, "reached": false, "pending": true}
					open_sides = open_sides and s >= 0 and AnimalKeeper._step_ok(here, s)
				if not open_sides:
					continue
			var g: int = cost[c] + (DIAGONAL if k % 2 == 1 else STRAIGHT)
			if g >= int(cost.get(n, 0x7FFFFFFF)):
				continue
			cost[n] = g
			from[n] = c
			heights[n] = y
			order += 1
			_push(open, [g + _estimate(n, goal), order, n])
	var at := best
	while at != start:
		path.append(at)
		at = from[at]
	path.reverse()
	return {"path": path, "reached": reached, "pending": false}


static func _estimate(a: Vector2i, b: Vector2i) -> int:
	var x := absi(a.x - b.x)
	var y := absi(a.y - b.y)
	return STRAIGHT * maxi(x, y) + (DIAGONAL - STRAIGHT) * mini(x, y)


static func _before(a: Array, b: Array) -> bool:
	return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])


static func _push(heap: Array, item: Array) -> void:
	var i := heap.size()
	heap.append(item)
	while i > 0:
		var up := (i - 1) >> 1
		if not _before(item, heap[up]):
			break
		heap[i] = heap[up]
		i = up
	heap[i] = item


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	var i := 0
	while true:
		var child := 2 * i + 1
		if child >= heap.size():
			break
		if child + 1 < heap.size() and _before(heap[child + 1], heap[child]):
			child += 1
		if not _before(heap[child], last):
			break
		heap[i] = heap[child]
		i = child
	heap[i] = last
	return top
