class_name WorldGenerator
extends VoxelGeneratorScript
## Générateur de voxels de Voxel Tools : remplit chaque chunk de 16³ à partir
## de WorldShape. Appelé depuis des threads de travail : ne touche à aucun nœud
## de la scène, ne modifie aucun état partagé.

const _CHANNEL := VoxelBuffer.CHANNEL_TYPE

var shape: WorldShape
## Modifications des joueurs, réappliquées sur chaque chunk généré (peut être null).
var edits: ChunkEdits
## Par bloc du dessus, tirés une fois de WorldShape (lecture seule ensuite) :
## sous-sol, épaisseur du sous-sol, et blocs entre le dessus et la pierre.
var _sub_of := PackedInt32Array()
var _sub_depth := PackedInt32Array()
var _stone_gap := PackedInt32Array()


func _init(p_shape: WorldShape = null, p_edits: ChunkEdits = null) -> void:
	shape = p_shape
	edits = p_edits
	var probe_h := WS.WORLD_HEIGHT / 2
	for id in Blocks.COUNT:
		_sub_of.append(WorldShape.subsoil_of(id))
		_sub_depth.append(WorldShape.subsoil_depth(id))
		_stone_gap.append(probe_h - 1 - WorldShape.stone_top(probe_h, id))


func _get_used_channels_mask() -> int:
	return 1 << _CHANNEL


func _generate_block(buffer: VoxelBuffer, origin: Vector3i, lod: int) -> void:
	# VoxelTerrain (sans LOD) demande toujours lod = 0.
	if lod != 0 or shape == null:
		return
	_generate_natural(buffer, origin)
	# Les constructions des joueurs peuvent être n'importe où, même en plein
	# ciel : on les applique après le terrain naturel, sans condition.
	if edits != null:
		edits.apply_to_buffer(buffer, origin, _CHANNEL)


## Terrain d'origine, calculé à partir de la seed uniquement. Chaque colonne
## est remplie par tranches (pierre, charbon, terre, sous-sol, dessus, eau,
## bois, feuilles) et doit donner exactement WorldShape.block_at (vérifié par
## les tests).
func _generate_natural(buffer: VoxelBuffer, origin: Vector3i) -> void:
	var size := buffer.get_size()
	var oy := origin.y

	# Chunk entièrement au-dessus du relief, de la mer et des arbres : rien à
	# faire (le buffer est déjà rempli d'air = 0). FEATURE_MAX_Y <= TERRAIN_MAX_Y
	# (vérifié par les tests).
	if oy >= WS.TERRAIN_MAX_Y and oy >= WS.SEA_LEVEL:
		return
	# Hors du monde (en dessous ou sur les côtés) : laisser vide.
	if oy + size.y <= 0 or oy >= WS.WORLD_HEIGHT:
		return

	var sy := size.y
	var top_y := oy + sy
	# Caches locaux à cet appel (jamais partagés entre threads) : l'arbre de
	# chaque cellule d'arbre et le gisement de chaque cellule de minerai que
	# touche le chunk, calculés à la première colonne qui en a besoin.
	# Pour chaque lx (lz), indice de sa cellule dans le cache.
	var tcx0 := WorldFeatures.cell_of(origin.x, WS.TREE_CELL)
	var tcz0 := WorldFeatures.cell_of(origin.z, WS.TREE_CELL)
	var ocx0 := WorldFeatures.cell_of(origin.x, WS.ORE_CELL)
	var ocz0 := WorldFeatures.cell_of(origin.z, WS.ORE_CELL)
	var t_ix := PackedInt32Array()
	var o_ix := PackedInt32Array()
	for lx in size.x:
		t_ix.append(WorldFeatures.cell_of(origin.x + lx, WS.TREE_CELL) - tcx0)
		o_ix.append(WorldFeatures.cell_of(origin.x + lx, WS.ORE_CELL) - ocx0)
	var t_iz := PackedInt32Array()
	var o_iz := PackedInt32Array()
	for lz in size.z:
		t_iz.append(WorldFeatures.cell_of(origin.z + lz, WS.TREE_CELL) - tcz0)
		o_iz.append(WorldFeatures.cell_of(origin.z + lz, WS.ORE_CELL) - ocz0)
	var t_nx := t_ix[size.x - 1] + 1
	var o_nx := o_ix[size.x - 1] + 1
	var tree_cells := []
	tree_cells.resize(t_nx * (t_iz[size.z - 1] + 1))
	var ore_cells := []
	ore_cells.resize(o_nx * (o_iz[size.z - 1] + 1))
	# Les arbres sont au-dessus de SEA_LEVEL + BEACH_HEIGHT et sous FEATURE_MAX_Y.
	var trees_here := oy < WS.FEATURE_MAX_Y and top_y > WS.SEA_LEVEL + WS.BEACH_HEIGHT + 1

	for lz in size.z:
		var z := origin.z + lz
		for lx in size.x:
			var x := origin.x + lx
			if x < 0 or z < 0 or x >= WS.WORLD_SIZE or z >= WS.WORLD_SIZE:
				continue
			# Tout est écrit en ligne (pas d'appel de fonction par tranche) :
			# un appel GDScript coûte plus cher que le remplissage lui-même.
			var col := shape.column(x, z)
			var h := col.x
			var top := col.z
			var a := 0
			var b := 0
			if h > oy or WS.SEA_LEVEL > oy: # terrain ou eau dans ce chunk
				var y_stone := maxi(0, h - 1 - _stone_gap[top])
				if y_stone >= top_y: # chunk entièrement dans la pierre
					buffer.fill_area(Blocks.STONE, Vector3i(lx, 0, lz), Vector3i(lx + 1, sy, lz + 1), _CHANNEL)
				else:
					var y_sub := maxi(y_stone, h - 1 - _sub_depth[top])
					# Tranches [début, fin[ : pierre, terre, sous-sol, dessus, eau
					# (déroulées : un tableau par colonne coûterait plus cher).
					b = clampi(y_stone - oy, 0, sy)
					if b > a:
						buffer.fill_area(Blocks.STONE, Vector3i(lx, a, lz), Vector3i(lx + 1, b, lz + 1), _CHANNEL)
					a = b
					b = clampi(y_sub - oy, 0, sy)
					if b > a:
						buffer.fill_area(Blocks.DIRT, Vector3i(lx, a, lz), Vector3i(lx + 1, b, lz + 1), _CHANNEL)
					a = b
					b = clampi(h - 1 - oy, 0, sy)
					if b > a:
						buffer.fill_area(_sub_of[top], Vector3i(lx, a, lz), Vector3i(lx + 1, b, lz + 1), _CHANNEL)
					a = b
					b = clampi(h - oy, 0, sy)
					if b > a:
						buffer.fill_area(top, Vector3i(lx, a, lz), Vector3i(lx + 1, b, lz + 1), _CHANNEL)
					a = b
					b = clampi(WS.SEA_LEVEL - oy, 0, sy)
					if b > a:
						buffer.fill_area(Blocks.WATER, Vector3i(lx, a, lz), Vector3i(lx + 1, b, lz + 1), _CHANNEL)
				# Charbon, par-dessus la pierre (ne remplace qu'elle).
				if y_stone > oy:
					var oi := o_ix[lx] + o_iz[lz] * o_nx
					var oc: Variant = ore_cells[oi]
					if oc == null:
						oc = WorldFeatures.ore_cell(shape, ocx0 + o_ix[lx], ocz0 + o_iz[lz])
						ore_cells[oi] = oc
					if oc.z > 0:
						var ore := WorldFeatures.ore_span_in(oc, x, z, h, col.y, top)
						a = clampi(ore.x - oy, 0, sy)
						b = clampi(ore.y - oy, 0, sy)
						if b > a:
							buffer.fill_area(Blocks.COAL_ORE, Vector3i(lx, a, lz), Vector3i(lx + 1, b, lz + 1), _CHANNEL)
			# Arbre : bois puis feuilles, dans l'air au-dessus de la colonne.
			if trees_here and h < top_y:
				var ti := t_ix[lx] + t_iz[lz] * t_nx
				var tc: Variant = tree_cells[ti]
				if tc == null:
					tc = WorldFeatures.tree_cell(shape, tcx0 + t_ix[lx], tcz0 + t_iz[lz])
					tree_cells[ti] = tc
				if tc.w > 0:
					var tree := WorldFeatures.tree_span_in(tc, x, z, h)
					a = clampi(tree.x - oy, 0, sy)
					b = clampi(tree.y - oy, 0, sy)
					if b > a:
						buffer.fill_area(Blocks.LOG, Vector3i(lx, a, lz), Vector3i(lx + 1, b, lz + 1), _CHANNEL)
					a = clampi(tree.z - oy, 0, sy)
					b = clampi(tree.w - oy, 0, sy)
					if b > a:
						buffer.fill_area(Blocks.LEAVES, Vector3i(lx, a, lz), Vector3i(lx + 1, b, lz + 1), _CHANNEL)
