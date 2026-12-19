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
## est remplie par tranches (pierre, terre, sous-sol, dessus, eau) et doit
## donner exactement WorldShape.column_block (vérifié par les tests).
func _generate_natural(buffer: VoxelBuffer, origin: Vector3i) -> void:
	var size := buffer.get_size()
	var oy := origin.y

	# Chunk entièrement au-dessus du relief et de la mer : rien à faire
	# (le buffer est déjà rempli d'air = 0).
	if oy >= WS.TERRAIN_MAX_Y and oy >= WS.SEA_LEVEL:
		return
	# Hors du monde (en dessous ou sur les côtés) : laisser vide.
	if oy + size.y <= 0 or oy >= WS.WORLD_HEIGHT:
		return

	var sy := size.y
	var top_y := oy + sy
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
			if h <= oy and WS.SEA_LEVEL <= oy:
				continue # ni terrain ni eau dans ce chunk
			var top := col.z
			var y_stone := maxi(0, h - 1 - _stone_gap[top])
			if y_stone >= top_y: # chunk entièrement dans la pierre
				buffer.fill_area(Blocks.STONE, Vector3i(lx, 0, lz), Vector3i(lx + 1, sy, lz + 1), _CHANNEL)
				continue
			var y_sub := maxi(y_stone, h - 1 - _sub_depth[top])
			# Tranches [début, fin[ : pierre, terre, sous-sol, dessus, eau
			# (déroulées : un tableau par colonne coûterait plus cher).
			var a := 0
			var b := clampi(y_stone - oy, 0, sy)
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
