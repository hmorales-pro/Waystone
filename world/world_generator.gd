class_name WorldGenerator
extends VoxelGeneratorScript
## Générateur de voxels de Voxel Tools : remplit chaque chunk de 16³ à partir
## de WorldShape. Appelé depuis des threads de travail : ne touche à aucun nœud
## de la scène, ne modifie aucun état partagé.

const _CHANNEL := VoxelBuffer.CHANNEL_TYPE

var shape: WorldShape
## Modifications des joueurs, réappliquées sur chaque chunk généré (peut être null).
var edits: ChunkEdits


func _init(p_shape: WorldShape = null, p_edits: ChunkEdits = null) -> void:
	shape = p_shape
	edits = p_edits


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


## Terrain d'origine, calculé à partir de la seed uniquement.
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

	for lz in size.z:
		var z := origin.z + lz
		for lx in size.x:
			var x := origin.x + lx
			if not WorldShape.is_inside(x, z):
				continue
			var h := shape.surface_height(x, z)
			_fill_column(buffer, lx, lz, oy, size.y, h)


## Remplit une colonne du buffer par tranches (pierre, terre, surface, eau)
## plutôt que voxel par voxel : beaucoup plus rapide en GDScript.
func _fill_column(buffer: VoxelBuffer, lx: int, lz: int, oy: int, sy: int, h: int) -> void:
	var top := WorldShape.surface_block_for_height(h)
	var sub := WorldShape.column_block(h, h - 2) # bloc sous la surface
	# Tranches [début, fin[ en coordonnées monde, avec leur type.
	var y_sub := maxi(0, h - 1 - WS.DIRT_DEPTH)
	_fill_span(buffer, lx, lz, oy, sy, 0, y_sub, Blocks.STONE)
	_fill_span(buffer, lx, lz, oy, sy, y_sub, h - 1, sub)
	_fill_span(buffer, lx, lz, oy, sy, h - 1, h, top)
	_fill_span(buffer, lx, lz, oy, sy, h, WS.SEA_LEVEL, Blocks.WATER)


func _fill_span(buffer: VoxelBuffer, lx: int, lz: int, oy: int, sy: int,
		y0: int, y1: int, block: int) -> void:
	var a := clampi(y0 - oy, 0, sy)
	var b := clampi(y1 - oy, 0, sy)
	if b > a:
		buffer.fill_area(block, Vector3i(lx, a, lz), Vector3i(lx + 1, b, lz + 1), _CHANNEL)
