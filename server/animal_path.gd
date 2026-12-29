class_name AnimalPath
extends RefCounted
## Le chemin d'une bête d'une colonne à une autre (A*, pur) : 8 voisines, jamais
## en coupant un coin. Borné (nombre de colonnes dépliées) et déterministe : à
## coût égal, la colonne mise en file la première passe la première.
##
## Une recherche se fait par morceaux (`advance`), pour ne jamais tenir le fil
## principal le temps d'une image ; une colonne pas encore calculée la suspend, et
## elle reprend là où elle en était. `find` la fait d'un trait.

## Coûts d'un pas droit et d'un pas en diagonale.
const STRAIGHT := 10
const DIAGONAL := 14

var start: Vector2i
var goal: Vector2i
## Fini : `path` et `reached` sont la réponse.
var finished := false
## Arrivé à `near` colonnes du but (Tchebychev).
var reached := false
## Colonnes à suivre, sans le départ. Sans arriver : jusqu'à la colonne la plus
## proche du but que l'on ait atteinte, si elle l'est plus que le départ ; sinon vide.
var path: Array[Vector2i] = []
## Colonnes dépliées jusqu'ici.
var expanded := 0

var _probe: Callable
var _max: int
var _near: int
var _feet := {} # colonne -> hauteur des pieds, AnimalGround.CLOSED : la réponse de _probe
var _cost := {}
var _from := {}
var _done := {}
var _open: Array = [] # tas de [estimation, rang d'entrée, colonne]
var _order := 0
var _best: Vector2i
var _best_h: int


## De la colonne `p_start` (pieds en `feet`) vers `p_goal`. `probe` : (colonne) ->
## hauteur des pieds, AnimalGround.CLOSED ou PENDING. Arrivé à `near` colonnes du
## but (une au moins s'il est fermé : on s'arrête à côté) ; au plus `max_nodes`
## colonnes dépliées.
func _init(p_start: Vector2i, feet: int, p_goal: Vector2i, probe: Callable, max_nodes: int, near := 0) -> void:
	start = p_start
	goal = p_goal
	_probe = probe
	_max = max_nodes
	_near = near
	_feet[start] = feet
	_cost[start] = 0
	_best = start
	_best_h = _estimate(start, goal)
	_push(_open, [_best_h, 0, start])


## La recherche entière, d'un trait : {"path", "reached", "pending" (une colonne
## n'est pas encore calculée : rien n'est su)}.
static func find(from: Vector2i, feet: int, to: Vector2i, probe: Callable, max_nodes: int, near := 0) -> Dictionary:
	var search := AnimalPath.new(from, feet, to, probe, max_nodes, near)
	search.advance(max_nodes)
	return {"path": search.path, "reached": search.reached, "pending": not search.finished}


## Déplie `nodes` colonnes au plus ; s'arrête à une colonne pas encore calculée.
## Rend le nombre de colonnes dépliées.
func advance(nodes: int) -> int:
	if finished:
		return 0
	if _near == 0:
		var at_goal := _at(goal)
		if at_goal == AnimalGround.PENDING:
			return 0
		_near = 1 if at_goal < 0 else 0
	var before := expanded
	while expanded - before < nodes:
		if _open.is_empty() or expanded >= _max:
			_finish()
			break
		var top := _pop(_open)
		var c: Vector2i = top[2]
		if _done.has(c):
			continue
		var h := _estimate(c, goal)
		if maxi(absi(c.x - goal.x), absi(c.y - goal.y)) <= _near:
			_best = c
			reached = true
			_finish()
			break
		if not _unfold(c):
			_push(_open, top) # à la même place : elle repassera la première
			break
		_done[c] = true
		expanded += 1
		if h < _best_h:
			_best = c
			_best_h = h
	if not finished and expanded >= _max:
		_finish()
	return expanded - before


## Met en file les voisines de `c` où l'on peut passer. Faux si l'une n'est pas
## encore calculée : à refaire (ce qui est déjà en file n'y revient pas).
func _unfold(c: Vector2i) -> bool:
	var here: int = _feet[c]
	for k in AnimalKeeper.NEIGHBOURS.size():
		var n := c + AnimalKeeper.NEIGHBOURS[k]
		if _done.has(n):
			continue
		var diagonal := k % 2 == 1
		var g: int = _cost[c] + (DIAGONAL if diagonal else STRAIGHT)
		if g >= int(_cost.get(n, 0x7FFFFFFF)):
			continue
		var y := _at(n)
		if y == AnimalGround.PENDING:
			return false
		if y < 0 or not AnimalKeeper._step_ok(here, y):
			continue
		if diagonal:
			var open_sides := true
			for side: int in [(k + 7) & 7, (k + 1) & 7]:
				var s := _at(c + AnimalKeeper.NEIGHBOURS[side])
				if s == AnimalGround.PENDING:
					return false
				open_sides = open_sides and s >= 0 and AnimalKeeper._step_ok(here, s)
			if not open_sides:
				continue
		_cost[n] = g
		_from[n] = c
		_order += 1
		_push(_open, [g + _estimate(n, goal), _order, n])
	return true


## Hauteur des pieds sur la colonne, demandée une seule fois.
func _at(c: Vector2i) -> int:
	var y: int = _feet.get(c, AnimalGround.PENDING)
	if y == AnimalGround.PENDING:
		y = _probe.call(c)
		if y != AnimalGround.PENDING:
			_feet[c] = y
	return y


func _finish() -> void:
	finished = true
	var at := _best
	while at != start:
		path.append(at)
		at = _from[at]
	path.reverse()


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
