class_name OfferingSources
extends RefCounted
## Où trouver, autour d'une pierre de chemin, les matières qu'elle peut demander.
## Fonction pure de la seed et des coordonnées, qui ne lit que WorldShape : ni les
## constructions, ni un voxel. L'instance ne garde que les colonnes déjà lues, le
## temps d'une pose (WaystoneKeeper) ; elle ne se partage pas entre deux fils.
##
## On lit une colonne tous les WS.OFFERING_SCAN_STEP blocs, en carrés de plus en
## plus grands autour de la pierre ; là où la contrée donne la matière, on compte
## ce qui se voit vraiment, et ce qu'une veine de charbon donne en la suivant depuis
## ses pierres noires. Une matière « se trouve » à la distance où il y en a
## de quoi payer la plus grosse offrande.

## Tronc que donne au moins un arbre (blocs).
const TREE_YIELD := WS.TREE_TRUNK_MIN

var shape: WorldShape
var _seen := {} # carré (Vector2i) -> {matière (clé) -> [nombre, colonne]}


func _init(p_shape: WorldShape) -> void:
	shape = p_shape


## Distance à plat (blocs) de la pierre `pos` à de quoi payer en `key` (clé de
## bloc), INF s'il n'y en a pas à `reach` blocs ou moins.
func distance(pos: Vector3i, key: String, reach := float(WS.OFFERING_REACH)) -> float:
	var here := Vector2i(WorldFeatures.cell_of(pos.x, WS.OFFERING_SCAN_STEP), WorldFeatures.cell_of(pos.z, WS.OFFERING_SCAN_STEP))
	var hits: Array[Vector2] = [] # distance, nombre
	for r in ceili(reach / WS.OFFERING_SCAN_STEP) + 1:
		for c in _ring(here, r):
			var found: Array = _square(c).get(key, [])
			if not found.is_empty():
				hits.append(Vector2(Vector2(found[1] - Vector2i(pos.x, pos.z)).length(), found[0]))
		hits.sort()
		var count := 0
		for hit in hits:
			count += int(hit.y)
			if count >= WS.WAYSTONE_OFFERING_CEIL:
				# Plus loin que les carrés lus tout autour, il peut y en avoir de plus près.
				if hit.x <= minf(r * WS.OFFERING_SCAN_STEP, reach):
					return hit.x
				break
	return INF


## Offrande de la `rank`-ième pierre du biome `biome`, posée en `pos` : le même tour
## de rôle que WaystoneSites.offering_of, sans les matières à plus de
## WS.OFFERING_REACH blocs ; toutes trop loin : la plus proche.
func offering_near(biome: int, rank: int, pos: Vector3i) -> String:
	var turn: Array[String] = []
	for i in WaystoneSites.offerings_for(biome).size():
		turn.append(WaystoneSites.offering_of(shape.world_seed, biome, rank + i))
		if distance(pos, turn[i]) < INF:
			return turn[i]
	var far := turn.map(func(key: String) -> float: return distance(pos, key, WS.WORLD_SIZE))
	return "" if turn.is_empty() else turn[far.find(far.min())]


static func _ring(c: Vector2i, r: int) -> Array[Vector2i]:
	if r == 0:
		return [c]
	var out: Array[Vector2i] = []
	for i in range(-r, r):
		out.append(c + Vector2i(i, -r))
		out.append(c + Vector2i(r, i))
		out.append(c + Vector2i(-i, r))
		out.append(c + Vector2i(-r, -i))
	return out


## Ce que donne le carré `c` de OFFERING_SCAN_STEP de côté : {matière : [nombre de
## blocs, colonne où l'on en voit]}. La contrée se lit en son milieu.
func _square(c: Vector2i) -> Dictionary:
	if _seen.has(c):
		return _seen[c]
	var out := {}
	var step := WS.OFFERING_SCAN_STEP
	var o := c * step
	var mid := shape.column(o.x + step / 2, o.y + step / 2)
	if mid.x > WS.SEA_LEVEL:
		var id := Biomes.resource_of(mid.y)
		var n := 0
		var at := Vector2i.ZERO
		match id:
			Blocks.LOG:
				for tz in range(ceili(o.y / float(WS.TREE_CELL)), (o.y + step) / WS.TREE_CELL):
					for tx in range(ceili(o.x / float(WS.TREE_CELL)), (o.x + step) / WS.TREE_CELL):
						var tree := WorldFeatures.tree_cell(shape, tx, tz)
						if tree != WorldFeatures.NONE:
							n += TREE_YIELD
							at = Vector2i(tree.x, tree.y)
			Blocks.COAL_ORE:
				for oz in range(o.y / WS.ORE_CELL, (o.y + step) / WS.ORE_CELL):
					for ox in range(o.x / WS.ORE_CELL, (o.x + step) / WS.ORE_CELL):
						var outcrop := WorldFeatures.ore_outcrop(shape, ox, oz)
						if outcrop.z > 0:
							n += outcrop.z
							at = Vector2i(outcrop.x, outcrop.y)
			_ when id >= 0:
				for z in range(o.y, o.y + step, WS.OFFERING_SCAN_FINE):
					for x in range(o.x, o.x + step, WS.OFFERING_SCAN_FINE):
						var col := shape.column(x, z)
						if col.z == id and col.x >= WS.SEA_LEVEL:
							n += 1
							at = Vector2i(x, z)
		if n > 0:
			out[Blocks.text_key(id)] = [n, at]
	_seen[c] = out
	return out
