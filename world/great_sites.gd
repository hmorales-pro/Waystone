class_name GreatSites
extends RefCounted
## Les lieux des grandes créatures (docs/plan_creatures.md §3 et §5) : nid du dragon,
## où il se pose devant sa pierre, boucle et mouillage de la tortue. Fonctions pures de
## la seed, des pierres réellement posées et de ce que `free` dit du monde tel qu'il est
## (bases, pierres, constructions) : ni aléa, ni nœud, ni état gardé. La seed propose, le
## serveur décide une fois (GreatKeeper), la sauvegarde fait foi.
##
## `free` : Callable(Rect2i en colonnes) -> bool ; un Callable vide : monde vierge.

const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)]


static func _is_free(free: Callable, at: Vector2i, half: int) -> bool:
	return not free.is_valid() or free.call(Rect2i(at - Vector2i.ONE * half, Vector2i.ONE * (2 * half + 1)))


# --- Le nid du dragon ------------------------------------------------------------------

## Le nid : {"nest": Vector3i (au-dessus du sol le plus haut sous le corps), "stone": rang
## de sa pierre dans `stones`, -1 sans pierre, "drop", "seen": vu de sa pierre}, ou {} si
## rien ne convient. Dans l'ordre : à GREAT_NEST_FAR de sa pierre, puis à
## GREAT_NEST_FAR_MOST, puis un sol moins plat (GREAT_NEST_DROP_MOST).
static func nest(shape: WorldShape, spawn: Vector3, stones: Array[Vector3i], free := Callable()) -> Dictionary:
	var seen := {}
	for step: Vector2i in [Vector2i(WS.GREAT_NEST_FAR, WS.GREAT_NEST_DROP),
			Vector2i(WS.GREAT_NEST_FAR_MOST, WS.GREAT_NEST_DROP),
			Vector2i(WS.GREAT_NEST_FAR_MOST, WS.GREAT_NEST_DROP_MOST)]:
		var all := nests(shape, spawn, stones, free, step.x, step.y, seen)
		for n in all:
			if n["stone"] < 0 or sees(shape, stones[n["stone"]], Vector3(n["nest"]) + Vector3(0.5, WS.GREAT_NEST_TOP, 0.5)):
				n["seen"] = true
				return n
		if not all.is_empty():
			return all[0]
	return {}


## Tous les nids possibles, du meilleur au moins bon, la vue à part : la pierre la plus
## proche de l'arrivée, puis le plus plat, puis le plus près de sa pierre.
static func nests(shape: WorldShape, spawn: Vector3, stones: Array[Vector3i], free: Callable, far: int, drop: int,
		columns := {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var from := Vector2(spawn.x, spawn.z)
	var step := WS.GREAT_NEST_STEP
	var margin := WS.GREAT_NEST_CLEAR + 1
	# Sans pierre, le replat le plus proche de l'arrivée, où qu'il soit.
	for z in range(margin, WS.WORLD_SIZE - margin, step):
		for x in range(margin, WS.WORLD_SIZE - margin, step):
			var here := Vector2(x, z)
			var home := here.distance_to(from)
			if home <= WS.GREAT_NEST_SPAWN_CLEARANCE:
				continue
			var stone := -1
			var near := INF
			for k in stones.size():
				var d := here.distance_to(Vector2(stones[k].x, stones[k].z))
				if d < near:
					near = d
					stone = k
			if stone >= 0 and (near < WS.GREAT_NEST_NEAR or near > far):
				continue
			var at := Vector2i(x, z)
			if not columns.has(at):
				columns[at] = shape.column(x, z)
			if (columns[at] as Vector3i).y != Biomes.MOUNTAINS:
				continue
			var ground := flat_ground(shape, at, WS.GREAT_NEST_HALF, drop)
			if ground.x < 0 or has_tree(shape, at, WS.GREAT_NEST_CLEAR) or not _is_free(free, at, WS.GREAT_NEST_CLEAR):
				continue
			var order := home if stone < 0 else Vector2(stones[stone].x, stones[stone].z).distance_to(from)
			out.append({"nest": Vector3i(x, ground.y, z), "stone": stone, "drop": ground.y - ground.x, "seen": false,
				"order": [order, ground.y - ground.x, near if stone >= 0 else 0.0, z, x]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["order"] < b["order"])
	return out


## Sol le plus bas et le plus haut dans le disque de rayon `half` : Vector2i, ou (-1, -1)
## s'il descend de plus de `drop` ou s'il est sous l'eau.
static func flat_ground(shape: WorldShape, at: Vector2i, half: int, drop: int) -> Vector2i:
	var lo := 1 << 30
	var hi := 0
	# Du bord vers le milieu : une pente se voit dès les premiers points.
	for r in range(half, -1, -1):
		for i in range(-r, r + 1):
			for d: Vector2i in ([Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)] if r > 0 else [Vector2i.ZERO]):
				if d.length_squared() > half * half + 1:
					continue
				var h := shape.surface_height(at.x + d.x, at.y + d.y)
				lo = mini(lo, h)
				hi = maxi(hi, h)
				if hi - lo > drop or lo <= WS.SEA_LEVEL:
					return Vector2i(-1, -1)
	return Vector2i(lo, hi)


## Un tronc à `reach` blocs ou moins (en plan) ? Les branches n'en dépassent pas la cellule.
static func has_tree(shape: WorldShape, at: Vector2i, reach: int) -> bool:
	var size := WS.TREE_CELL
	for cz in range(WorldFeatures.cell_of(at.y - reach, size), WorldFeatures.cell_of(at.y + reach, size) + 1):
		for cx in range(WorldFeatures.cell_of(at.x - reach, size), WorldFeatures.cell_of(at.x + reach, size) + 1):
			var t := WorldFeatures.tree_cell(shape, cx, cz)
			if t != WorldFeatures.NONE and Vector2(t.x - at.x, t.y - at.y).length() <= reach:
				return true
	return false


# --- Devant la pierre --------------------------------------------------------------------

## Voit-on `target` en se tenant au pied de la pierre `stone`, du côté où il est ? Relief
## et arbres comptés.
static func sees(shape: WorldShape, stone: Vector3i, target: Vector3) -> bool:
	return HerdSites.sight_clear(shape, eye_at(shape, stone, target), target)


## L'œil de qui se tient à GREAT_WATCH_STEP blocs de la pierre, tourné vers `target`.
static func eye_at(shape: WorldShape, stone: Vector3i, target: Vector3) -> Vector3:
	var base := Vector2(stone.x + 0.5, stone.z + 0.5)
	var p := base + (Vector2(target.x, target.z) - base).normalized() * WS.GREAT_WATCH_STEP
	return Vector3(p.x, shape.surface_height(floori(p.x), floori(p.y)) + WS.PLAYER_EYE_HEIGHT, p.y)


## Où le dragon ouvre les yeux devant la pierre : {"pos": Vector3 du corps, "lands": vrai
## s'il se pose sur un replat libre et en vue, faux s'il plane tout près}, ou {} si rien
## ne se voit de là. `eyes` : les yeux de ceux qui sont là ; il prend la première place d'où
## tous le voient, tête levée, sinon celle que le plus d'entre eux voient. Personne : la
## vue du pied de la pierre.
static func stage(shape: WorldShape, stone: Vector3i, free := Callable(), eyes: Array[Vector3] = []) -> Dictionary:
	var most := 0
	var best := {}
	var turn := draw(shape, Vector2i(stone.x, stone.z)) % WS.GREAT_STAGE_SIDES
	for r in range(WS.GREAT_PERCH_NEAR, WS.GREAT_PERCH_FAR + 1, WS.GREAT_PERCH_STEP):
		for i in WS.GREAT_STAGE_SIDES:
			var way := Vector2.from_angle(TAU * (i + turn) / WS.GREAT_STAGE_SIDES)
			var at := Vector2i(roundi(stone.x + way.x * r), roundi(stone.z + way.y * r))
			var ground := flat_ground(shape, at, WS.GREAT_PERCH_HALF, WS.GREAT_NEST_DROP)
			if ground.x < 0 or has_tree(shape, at, WS.GREAT_PERCH_HALF + 1) or not _is_free(free, at, WS.GREAT_PERCH_HALF):
				continue
			var pos := Vector3(at.x + 0.5, ground.y, at.y + 0.5)
			if eyes.is_empty():
				if sees(shape, stone, pos + Vector3.UP * WS.GREAT_NEST_TOP):
					return {"pos": pos, "lands": true}
				continue
			var n := 0
			for eye in eyes:
				n += int(_sees_head(shape, eye, pos) and not _behind(stone, eye, pos))
			if n > most:
				most = n
				best = {"pos": pos, "lands": true}
				if n == eyes.size():
					return best
	if not best.is_empty():
		return best
	for up in range(WS.GREAT_HOVER_LOW, WS.GREAT_HOVER_HIGH + 1, 2):
		for i in WS.GREAT_STAGE_SIDES:
			var way := Vector2.from_angle(TAU * (i + turn) / WS.GREAT_STAGE_SIDES) * WS.GREAT_HOVER_AWAY
			var pos := Vector3(stone.x + 0.5 + way.x, 0.0, stone.z + 0.5 + way.y)
			pos.y = maxi(stone.y, shape.surface_height(floori(pos.x), floori(pos.z))) + up
			if sees(shape, stone, pos):
				return {"pos": pos, "lands": false}
	return {}


## Où il se couche le soir près de `stone` : un replat libre, en vue d'elle s'il se peut ;
## (-1, -1, -1) : rien.
static func perch(shape: WorldShape, stone: Vector3i, free := Callable()) -> Vector3i:
	var out := -Vector3i.ONE
	var turn := draw(shape, Vector2i(stone.x, stone.z)) % WS.GREAT_STAGE_SIDES
	for r in range(WS.GREAT_PERCH_NEAR, WS.GREAT_PERCH_FAR + 1, WS.GREAT_PERCH_STEP):
		for i in WS.GREAT_STAGE_SIDES:
			var way := Vector2.from_angle(TAU * (i + turn) / WS.GREAT_STAGE_SIDES)
			var at := Vector2i(roundi(stone.x + way.x * r), roundi(stone.z + way.y * r))
			var ground := flat_ground(shape, at, WS.GREAT_NEST_HALF, WS.GREAT_NEST_DROP)
			if ground.x < 0 or has_tree(shape, at, WS.GREAT_NEST_HALF + 1) or not _is_free(free, at, WS.GREAT_NEST_HALF):
				continue
			var spot := Vector3i(at.x, ground.y, at.y)
			if sees(shape, stone, Vector3(spot) + Vector3(0.5, WS.GREAT_NEST_TOP, 0.5)):
				return spot
			if out.x < 0:
				out = spot
	return out


## La pierre elle-même est-elle entre cet œil et lui ?
static func _behind(stone: Vector3i, eye: Vector3, pos: Vector3) -> bool:
	var at := Vector2(stone.x + 0.5, stone.z + 0.5)
	var from := Vector2(eye.x, eye.z)
	return Geometry2D.get_closest_point_to_segment(at, from, Vector2(pos.x, pos.z)).distance_to(at) < minf(2.5, from.distance_to(at) * 0.9)


## Voit-on d'ici son poitrail et sa tête levée, s'il se pose en `pos` tourné vers nous ?
static func _sees_head(shape: WorldShape, eye: Vector3, pos: Vector3) -> bool:
	var to := eye - pos
	to.y = 0.0
	return HerdSites.sight_clear(shape, eye, pos + Vector3.UP * WS.GREAT_NEST_TOP) \
		and HerdSites.sight_clear(shape, eye, pos + to.normalized() * WS.GREAT_HEAD_AHEAD + Vector3.UP * WS.GREAT_HEAD_HIGH)


## De combien il s'élève au-dessus de son nid pour qu'on le voie depuis sa pierre.
static func rise(shape: WorldShape, stone: Vector3i, at: Vector3) -> float:
	var up := WS.GREAT_WAKE_RISE
	while up < WS.GREAT_WAKE_RISE_MOST and not sees(shape, stone, at + Vector3.UP * up):
		up += 6.0
	return up


# --- La boucle de la tortue ----------------------------------------------------------------

## Le tour de l'île en eau profonde, au plus court : points du milieu du corps, le dernier
## rejoint le premier ; vide si l'eau ne fait pas le tour. Balayage au pas de
## GREAT_LOOP_CELL, puis contrôle au pas de GREAT_LOOP_CHECK : ce qui bute ferme sa case
## et l'on recommence.
static func loop(shape: WorldShape, free := Callable()) -> PackedVector2Array:
	var cell := WS.GREAT_LOOP_CELL
	var side := WS.WORLD_SIZE / cell
	var open := PackedByteArray()
	open.resize(side * side)
	for cz in range(2, side - 2):
		for cx in range(2, side - 2):
			var at := _cell_middle(cx, cz)
			open[cz * side + cx] = int(is_deep(shape, at.x, at.y) and _is_free(free, at, WS.GREAT_TURTLE_HALF + WS.GREAT_TURTLE_ROOM))
	var known := {}
	for attempt in WS.GREAT_LOOP_TRIES:
		var cells := _way_round(open, side)
		if cells.is_empty():
			return PackedVector2Array()
		var shut := 0
		for i in cells.size():
			var a := _cell_middle(cells[i] % side, cells[i] / side)
			var b := _cell_middle(cells[(i + 1) % cells.size()] % side, cells[(i + 1) % cells.size()] / side)
			for k in 4:
				var p := a + (b - a) * k / 4
				if not known.has(p):
					known[p] = deep_around(shape, p)
				if not known[p]:
					# Entre deux cases, la plus proche de ce qui bute se ferme.
					open[cells[(i + int(k >= 2)) % cells.size()]] = 0
					shut += 1
		if shut == 0:
			var out := PackedVector2Array()
			for c in cells:
				out.append(Vector2(_cell_middle(c % side, c / side)))
			return out
	return PackedVector2Array()


static func _cell_middle(cx: int, cz: int) -> Vector2i:
	return Vector2i(cx, cz) * WS.GREAT_LOOP_CELL + Vector2i.ONE * (WS.GREAT_LOOP_CELL / 2)


static func is_deep(shape: WorldShape, x: int, z: int) -> bool:
	return shape.surface_height(x, z) <= WS.SEA_LEVEL - WS.GREAT_TURTLE_DEPTH


## L'eau est-elle assez profonde sous tout le corps, dans quelque sens qu'il soit ?
static func deep_around(shape: WorldShape, at: Vector2i) -> bool:
	var half := WS.GREAT_TURTLE_HALF
	for dz in range(-half, half + 1, WS.GREAT_LOOP_CHECK):
		for dx in range(-half, half + 1, WS.GREAT_LOOP_CHECK):
			if dx * dx + dz * dz <= half * half and not is_deep(shape, at.x + dx, at.y + dz):
				return false
	return true


## Le plus court tour du milieu du monde par les cases ouvertes, dans le sens des angles
## qui montent ; vide s'il n'y en a pas. On coupe le pays d'un trait, du milieu au bord
## +x : un tour en franchit le trait une fois de plus dans un sens que dans l'autre.
static func _way_round(open: PackedByteArray, side: int) -> PackedInt32Array:
	var mid := side / 2
	var best := PackedInt32Array()
	# Le tour le plus court passe par la première case ouverte du trait qui en a un.
	for sx in range(mid, side):
		var start := mid * side + sx
		if open[start] == 0:
			continue
		var from := PackedInt32Array()
		from.resize(side * side * 3)
		from.fill(-1)
		# Étage 1 au départ : franchir le trait en montant mène au 2, en descendant au 0.
		var queue := PackedInt32Array([start + side * side])
		from[queue[0]] = queue[0]
		var goal := start + side * side * 2
		var head := 0
		while head < queue.size() and from[goal] < 0:
			var s := queue[head]
			head += 1
			var c := s % (side * side)
			var floor_of := s / (side * side)
			var x := c % side
			var z := c / side
			for d in SIDES:
				var n := (z + d.y) * side + x + d.x
				if open[n] == 0 or (d.x != 0 and d.y != 0 and (open[z * side + x + d.x] == 0 or open[(z + d.y) * side + x] == 0)):
					continue
				var f := floor_of
				if x + d.x >= mid and x >= mid:
					if z == mid - 1 and d.y == 1:
						f += 1
					elif z == mid and d.y == -1:
						f -= 1
				if f < 0 or f > 2:
					continue
				var t := n + f * side * side
				if from[t] < 0:
					from[t] = s
					queue.append(t)
		if from[goal] < 0:
			continue
		var s := goal
		while from[s] != s:
			s = from[s]
			best.append(s % (side * side))
		best.reverse()
		return best
	return best


## Son mouillage : rang dans `way` du point le plus proche de l'arrivée d'où une terre est
## assez près pour qu'on la voie ; à défaut, le plus proche tout court.
static func mooring(shape: WorldShape, spawn: Vector3, way: PackedVector2Array) -> int:
	var order := range(way.size())
	var from := Vector2(spawn.x, spawn.z)
	order.sort_custom(func(a: int, b: int) -> bool:
		var da := way[a].distance_squared_to(from)
		var db := way[b].distance_squared_to(from)
		return da < db if da != db else a < b)
	for i: int in order:
		for k in WS.GREAT_STAGE_SIDES:
			for r in range(WS.GREAT_TURTLE_ROOM, WS.GREAT_SHORE_FAR + 1, WS.GREAT_LOOP_CELL / 2):
				var p := way[i] + Vector2.from_angle(TAU * k / WS.GREAT_STAGE_SIDES) * r
				if shape.surface_height(floori(p.x), floori(p.y)) > WS.SEA_LEVEL:
					return i
	return order[0] if not order.is_empty() else -1


## Cap (radians) d'une créature qui dort là.
static func facing(shape: WorldShape, at: Vector2i) -> float:
	return TAU * (draw(shape, at) % 64) / 64.0


static func draw(shape: WorldShape, at: Vector2i) -> int:
	return luck(shape.world_seed, at.x, at.y)


## Le seul tirage des grandes créatures (un sel, un tirage). Un lieu y a ses coordonnées,
## toujours positives ; une nuit, un second nombre négatif (GiantNight.comes) : jamais les mêmes.
static func luck(seed_: int, a: int, b: int) -> int:
	return WorldFeatures.hash2(WorldShape.derive_seed(seed_, WS.GREAT_SALT), a, b)
