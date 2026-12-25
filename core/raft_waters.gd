class_name RaftWaters
extends RefCounted
## Ce que le monde offre à un radeau, colonne par colonne (serveur, et le joueur qui
## bâtit à bord : il ne vise que ce qui se pose) : de l'eau
## au niveau de la mer, et jusqu'où l'air est libre au-dessus. Chaque colonne
## est lue une fois, gardée, et oubliée quand un de ses blocs change.
##
## Jamais de voxel lu : un radeau peut naviguer loin de l'hôte, où rien n'est
## chargé. Le relief et les arbres viennent de la seed, le reste de ChunkEdits ;
## c'est exactement ce que dirait World.get_block (testé), en bien moins cher.

const NEEDS_WATER := "il faut de l'eau dessous"
const NEEDS_AIR := "le terrain gêne ici"

const CS := WS.CHUNK_SIZE
## Niveau du monde du bit 0 : la surface de la mer.
const LEVEL := WS.SEA_LEVEL - 1
## Bits lus : l'eau, puis un niveau de plus que le plus haut rang d'un radeau.
const LEVELS := WS.RAFT_GRID_MAX.y + 2
## Colonne du large : de l'eau, et rien au-dessus.
const OPEN := (1 << LEVELS) - 1

var world: World
## Colonnes calculées (banc, tests).
var columns_read := 0
## Change avec chaque bloc à portée d'un radeau.
var version := 0
## Vector2i(x + 1, z + 1) -> masque (voir RaftShape). Le décalage d'un bloc rend les
## points positifs jusqu'au dehors du monde : les tronquer, bien moins cher que
## les arrondir vers le bas, donne alors la bonne case.
var _known := {}
var _trees := {} # cellule d'arbre (Vector2i) -> WorldFeatures.tree_cell


func _init(p_world: World) -> void:
	world = p_world
	if world != null:
		world.block_changed.connect(_on_block_changed)


func _on_block_changed(pos: Vector3i, _block_id: int) -> void:
	if pos.y >= LEVEL and pos.y < LEVEL + LEVELS:
		_known.erase(Vector2i(pos.x + 1, pos.z + 1))
		version += 1


## Vrai si un radeau de forme `shape` tient en `pos`, cap `yaw`. `whole` : tout
## ce qu'il couvre est vérifié (pour l'y poser) ; sinon son contour seulement
## (il avance : le dedans était libre au pas d'avant, et personne n'y bâtit).
func fits(shape: RaftShape, pos: Vector3, yaw: float, whole: bool) -> bool:
	var plan := RaftShape.plan_at(pos + Vector3(1.0, 0.0, 1.0), yaw)
	var by_need := shape.grid if whole else shape.rim
	for need: int in by_need:
		if not _all_have(need, plan * (by_need[need] as PackedVector2Array)):
			return false
	return true


## Vrai si un radeau de forme `shape` tiendrait sur l'eau à `reach` blocs ou moins de
## `from`, la poupe vers lui.
func has_room_near(shape: RaftShape, from: Vector3, reach: float) -> bool:
	for i in WS.RAFT_SHORE_LOOKS:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / WS.RAFT_SHORE_LOOKS)
		for step in range(1, int(reach / WS.RAFT_SHORE_STEP) + 1):
			var at := from + dir * step * WS.RAFT_SHORE_STEP
			if column(floori(at.x), floori(at.z)) & 1 == 1 and fits(shape, at, atan2(-dir.x, -dir.z), true):
				return true
	return false


## Points d'un radeau de forme `shape`, tout ce qu'il couvre, que le monde arrête.
func blocked_points(shape: RaftShape, pos: Vector3, yaw: float) -> int:
	var at: PackedVector2Array = RaftShape.plan_at(pos, yaw) * shape.points
	var n := 0
	for i in at.size():
		if column(floori(at[i].x), floori(at[i].y)) & shape.point_needs[i] != shape.point_needs[i]:
			n += 1
	return n


## Vrai si le monde laisse à la colonne `col` d'un radeau en `pos`, cap `yaw`, les
## niveaux `need` : sous tous ses points (WS.RAFT_FOOTPRINT_STEP), bords compris.
func column_fits(col: Vector2i, need: int, pos: Vector3, yaw: float) -> bool:
	var at := PackedVector2Array()
	for i in RaftShape.STEPS + 1:
		for j in RaftShape.STEPS + 1:
			at.append(RaftShape.point(col * RaftShape.STEPS + Vector2i(i, j)))
	return need == 0 or _all_have(need, RaftShape.plan_at(pos + Vector3(1.0, 0.0, 1.0), yaw) * at)


## Pourquoi le bloc `block_id` ne tiendrait pas dans la case `cell` d'un radeau de
## forme `shape`, là où il est, "" s'il y tient. On ne regarde que ce qu'il demande de
## plus : un radeau déjà mal pris peut encore se bâtir de l'autre côté.
func room_refusal(shape: RaftShape, cell: Vector3i, block_id: int, pos: Vector3, yaw: float) -> String:
	var col := Vector2i(cell.x, cell.z)
	if column_fits(col, shape.need_with(cell, block_id) & ~int(shape.needs.get(col, 0)), pos, yaw):
		return ""
	return NEEDS_WATER if cell.y == 0 else NEEDS_AIR


## Vrai si toute colonne sous `points` (repère du radeau) est du large (OPEN).
func all_open(points: PackedVector2Array, pos: Vector3, yaw: float) -> bool:
	var at: PackedVector2Array = RaftShape.plan_at(pos + Vector3(1.0, 0.0, 1.0), yaw) * points
	for p in at:
		var c := Vector2i(p)
		if _known.get(c, 0) != OPEN and column(c.x - 1, c.y - 1) != OPEN:
			return false
	return true


## Vrai si toute colonne sous `at` (monde, décalé d'un bloc) a les bits `need`.
func _all_have(need: int, at: PackedVector2Array) -> bool:
	for p in at:
		var c := Vector2i(p)
		var mask: int = _known.get(c, 0)
		if mask & need != need and column(c.x - 1, c.y - 1) & need != need: # pas encore lue, ou fermée
			return false
	return true


## Masque de la colonne (x, z) : bit 0, de l'eau à la surface ; bit i, rien de
## plein au niveau LEVEL + i. Hors du monde : rien n'est permis.
func column(x: int, z: int) -> int:
	if not WorldShape.is_inside(x, z):
		return 0
	var key := Vector2i(x + 1, z + 1)
	var mask: int = _known.get(key, -1)
	if mask < 0:
		if _known.size() >= WS.RAFT_WATERS_CACHE_MAX:
			_known.clear()
			_trees.clear()
		mask = _read(x, z)
		columns_read += 1
		_known[key] = mask
	return mask


func _read(x: int, z: int) -> int:
	var h := world.shape.surface_height(x, z)
	var cell := Vector2i(x / WS.TREE_CELL, z / WS.TREE_CELL)
	if not _trees.has(cell):
		_trees[cell] = WorldFeatures.tree_cell(world.shape, cell.x, cell.y)
	var tree := WorldFeatures.tree_span_in(_trees[cell], x, z, h)
	# Le sol jusqu'à h, le tronc, les feuilles ; de l'eau au niveau LEVEL s'il est libre.
	var mask := OPEN & ~(_bits(0, h) | _bits(tree.x, tree.y) | _bits(tree.z, tree.w))
	# Ce qu'on a bâti ou creusé.
	for cy in range(floori(float(LEVEL) / CS), floori(float(LEVEL + LEVELS - 1) / CS) + 1):
		if not world.edits.has_chunk(ChunkEdits.chunk_of(Vector3i(x, cy * CS, z))):
			continue
		for y in range(maxi(LEVEL, cy * CS), mini(LEVEL + LEVELS, (cy + 1) * CS)):
			var id := world.edits.get_block(Vector3i(x, y, z))
			if id < 0:
				continue
			var bit := 1 << (y - LEVEL)
			var free := id == Blocks.WATER if y == LEVEL else not Blocks.is_solid(id)
			mask = mask | bit if free else mask & ~bit
	return mask


## Bits des niveaux du monde `from` à `to`, fin exclue.
static func _bits(from: int, to: int) -> int:
	return (1 << clampi(to - LEVEL, 0, LEVELS)) - (1 << clampi(from - LEVEL, 0, LEVELS)) if to > from else 0
