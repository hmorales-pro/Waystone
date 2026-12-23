class_name BlockStructure
extends RefCounted
## Petite grille de blocs qui n'appartient pas au terrain : la base des
## structures mobiles (radeau, puis radeau agrandissable, chariot…).
## Les blocs sont affichés avec la même bibliothèque que le terrain (même
## atlas, mêmes matériaux) et ont leurs propres collisions. Coordonnées
## locales : la cellule (x, y, z) occupe le cube [x, x+1] × [y, y+1] × [z, z+1].

var _blocks := {} # Vector3i -> id de bloc


func set_block(cell: Vector3i, block_id: int) -> void:
	if block_id == Blocks.AIR:
		_blocks.erase(cell)
	else:
		_blocks[cell] = block_id


func get_block(cell: Vector3i) -> int:
	return _blocks.get(cell, Blocks.AIR)


func get_block_count() -> int:
	return _blocks.size()


## Boîte englobante des cellules occupées (coordonnées locales).
func get_bounds() -> AABB:
	if _blocks.is_empty():
		return AABB()
	var lo := Vector3i(1 << 30, 1 << 30, 1 << 30)
	var hi := -lo
	for c: Vector3i in _blocks:
		lo = lo.min(c)
		hi = hi.max(c)
	return AABB(Vector3(lo), Vector3(hi - lo + Vector3i.ONE))


## Maillage des blocs (faces cachées retirées par le mesher de Voxel Tools).
func build_mesh() -> Mesh:
	var bounds := get_bounds()
	if bounds.size == Vector3.ZERO:
		return null
	var lo := Vector3i(bounds.position)
	var size := Vector3i(bounds.size)
	if VisualSettings.relief():
		var ouvrage := OuvrageMesh.new()
		if ouvrage.construire_radeau(_blocks, size, VisualSettings.allure()):
			return ouvrage.maillage(VisualSettings.allure())
	# Le mesher demande une bordure d'une cellule vide autour des données.
	var buffer := VoxelBuffer.new()
	buffer.create(size.x + 2, size.y + 2, size.z + 2)
	for c: Vector3i in _blocks:
		var p := c - lo + Vector3i.ONE
		buffer.set_voxel(_blocks[c], p.x, p.y, p.z, VoxelBuffer.CHANNEL_TYPE)
	var mesher := VoxelMesherBlocky.new()
	mesher.library = BlockLibrary.get_shared_library()
	var mesh := mesher.build_mesh(buffer, BlockLibrary.get_structure_materials())
	return mesh


## Décalage à appliquer au maillage pour qu'il tombe sur les cellules locales.
## Le mesher retire lui-même la bordure : son maillage commence à la première
## cellule de données, c'est-à-dire au coin bas de get_bounds().
func mesh_offset() -> Vector3:
	return get_bounds().position


## Formes de collision : une boîte par bloc solide.
func build_collision_shapes() -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for c: Vector3i in _blocks:
		if not Blocks.is_solid(_blocks[c]):
			continue
		var shape := BoxShape3D.new()
		shape.size = Vector3.ONE
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = Vector3(c) + Vector3.ONE * 0.5
		out.append(cs)
	return out
