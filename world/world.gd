class_name World
extends VoxelTerrain
## Le terrain voxel. Configuré à partir de la seed reçue du serveur :
## client et serveur génèrent le même monde chacun de leur côté.

signal setup_done

var shape: WorldShape


func setup(world_seed: int) -> void:
	shape = WorldShape.new(world_seed)
	generator = WorldGenerator.new(shape)

	var mesher_blocky := VoxelMesherBlocky.new()
	mesher_blocky.library = BlockLibrary.build_library()
	mesher = mesher_blocky

	# Monde fini : rien n'est généré en dehors de ces bornes.
	bounds = AABB(Vector3.ZERO, Vector3(WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE))
	max_view_distance = WS.VIEW_DISTANCE
	generate_collisions = true
	setup_done.emit()


func is_ready_for_play() -> bool:
	return shape != null


## Vrai si le terrain autour de `pos` est chargé et maillé (collisions prêtes).
func is_area_loaded(pos: Vector3, radius: int = 2) -> bool:
	var r := Vector3(radius, radius, radius)
	return is_area_meshed(AABB(pos - r, r * 2.0))
