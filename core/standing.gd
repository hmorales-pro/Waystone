class_name Standing
extends RefCounted
## Où l'on tient debout, et par où l'on y va : la place que l'on atteint de proche en proche
## sans traverser un bloc. Logique pure, la même pour se relever d'un lit (Bed.way_out) et
## pour rentrer chez soi (GameServer.home_position).
##
## `block_at(case)` dit le bloc d'une case : World.get_block (hors du monde, de l'air : on
## n'y tient pas), ou les cases d'un radeau.

## Autour d'une case, dans l'ordre où l'on cherche : ses côtés d'abord.
const SIDES: Array[Vector3i] = [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD, Vector3i.DOWN, Vector3i.UP]


## Vrai si l'on tient debout en `c` (la case des pieds) : deux cases d'air sur un sol plein,
## la tête sous le plafond du monde.
static func holds(c: Vector3i, block_at: Callable) -> bool:
	return c.y + 1 < WS.WORLD_HEIGHT and block_at.call(c) == Blocks.AIR and block_at.call(c + Vector3i.UP) == Blocks.AIR \
		and Blocks.is_solid(block_at.call(c + Vector3i.DOWN))


## La première place debout que l'on atteint depuis `start` sans traverser un bloc, à
## `reach` cases au plus de tous côtés, et qui plaît à `also(case)`. `start` lui-même n'en
## est pas une, et peut être plein (un totem). null : aucune.
static func nearest(start: Vector3i, block_at: Callable, also := Callable(), reach := WS.BASE_RESPAWN_SEARCH) -> Variant:
	# Une même case se regarde de tous ses côtés, et un bloc du monde coûte à lire : une fois
	# suffit (haut contre un mur, une base entière de cases y passe).
	var read := {}
	var once := func(c: Vector3i) -> int:
		if not read.has(c):
			read[c] = block_at.call(c)
		return read[c]
	var seen := {start: true}
	var next: Array[Vector3i] = [start]
	var i := 0
	while i < next.size():
		var c := next[i]
		i += 1
		if c != start and holds(c, once) and (not also.is_valid() or also.call(c)):
			return c
		for d in SIDES:
			var to := c + d
			var off := (to - start).abs()
			if not seen.has(to) and maxi(off.x, maxi(off.y, off.z)) <= reach and not Blocks.is_solid(once.call(to)):
				seen[to] = true
				next.append(to)
	return null
