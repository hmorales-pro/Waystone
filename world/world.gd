class_name World
extends VoxelTerrain
## Le terrain voxel. Configuré à partir de la seed (et des modifications)
## reçues du serveur : client et serveur génèrent le même monde chacun de leur
## côté, puis appliquent les mêmes modifications.

signal setup_done
## Émis à chaque bloc changé (par le serveur ou reçu du serveur).
signal block_changed(pos: Vector3i, block_id: int)

var shape: WorldShape
## Relief sans cubes (client, ReliefView), ou null.
var relief: Node3D
var edits := ChunkEdits.new()
var _tool: VoxelTool
## Blocs modifiés alors que leur chunk n'était pas chargé : s'il était en cours
## de génération (le thread a déjà copié les modifications), il arrive sans ce
## changement. On le réapplique quand le chunk apparaît. pos -> heure (ms).
var _pending := {}


func setup(world_seed: int, p_edits: ChunkEdits = null) -> void:
	shape = WorldShape.new(world_seed)
	if p_edits != null:
		edits = p_edits
	generator = WorldGenerator.new(shape, edits)

	var mesher_blocky := VoxelMesherBlocky.new()
	mesher_blocky.library = BlockLibrary.get_world_library()
	mesher = mesher_blocky

	# Monde fini : rien n'est généré en dehors de ces bornes.
	bounds = AABB(Vector3.ZERO, Vector3(WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE))
	max_view_distance = WS.VIEW_DISTANCE
	generate_collisions = true

	_tool = get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_TYPE
	setup_done.emit()


func is_ready_for_play() -> bool:
	return shape != null


static func is_inside_world(pos: Vector3i) -> bool:
	return pos.x >= 0 and pos.z >= 0 and pos.y >= 0 \
		and pos.x < WS.WORLD_SIZE and pos.z < WS.WORLD_SIZE and pos.y < WS.WORLD_HEIGHT


## Hauteur des pieds pour se tenir dans la colonne (x, z) : premier y, en
## partant de la surface, avec deux blocs non solides (pieds et tête). Évite
## les troncs et feuillages générés et les constructions. Les blocs non chargés
## sont déduits de la seed et des modifications (get_block).
func standing_y(x: int, z: int) -> int:
	var y := shape.surface_height(x, z)
	while y < WS.WORLD_HEIGHT - 1:
		var feet := Vector3i(x, y, z)
		if not Blocks.is_solid(get_block(feet)) and not Blocks.is_solid(get_block(feet + Vector3i.UP)):
			return y
		y += 1
	return WS.WORLD_HEIGHT - 1


## Vrai si le terrain autour de `pos` est chargé et maillé (collisions prêtes).
func is_area_loaded(pos: Vector3, radius: int = 2) -> bool:
	var r := Vector3(radius, radius, radius)
	return is_area_meshed(AABB(pos - r, r * 2.0)) and (relief == null or relief.is_ready_at(pos))


## Vrai si le voxel est chargé en mémoire (on peut le lire et le modifier).
func is_block_loaded(pos: Vector3i) -> bool:
	return _tool != null and _tool.is_area_editable(AABB(Vector3(pos), Vector3.ONE))


## Bloc en `pos`. S'il n'est pas chargé, on le déduit de la seed et des
## modifications (toujours juste, juste plus lent).
func get_block(pos: Vector3i) -> int:
	if not is_inside_world(pos) or shape == null:
		return Blocks.AIR
	if is_block_loaded(pos):
		return _tool.get_voxel(pos)
	var edited := edits.get_block(pos)
	return edited if edited >= 0 else shape.block_at(pos.x, pos.y, pos.z)


## Change un bloc : enregistre la modification (pour la sauvegarde et les
## chunks rechargés plus tard) puis met à jour le terrain affiché.
## N'effectue AUCUNE validation : c'est le rôle du serveur. Un id inconnu est
## gardé tel quel dans le registre et montré comme Blocks.UNKNOWN.
func apply_block_change(pos: Vector3i, block_id: int) -> void:
	if not is_inside_world(pos) or shape == null:
		return
	# D'abord le registre : si le chunk est en cours de génération dans un
	# thread, il lira déjà la nouvelle valeur.
	edits.set_block(pos, block_id, shape.block_at(pos.x, pos.y, pos.z))
	var shown := Blocks.shown(block_id)
	if is_block_loaded(pos):
		_tool.set_voxel(pos, shown)
		_pending.erase(pos)
	else:
		_pending[pos] = Time.get_ticks_msec()
	block_changed.emit(pos, shown)


func _process(_delta: float) -> void:
	if not _pending.is_empty():
		_apply_pending()


## Réapplique les modifications faites pendant la génération de leur chunk.
## Un chunk qui ne se charge pas : la génération lira le registre, on oublie.
func _apply_pending() -> void:
	var now := Time.get_ticks_msec()
	for pos: Vector3i in _pending.keys():
		if is_block_loaded(pos):
			var wanted := edits.get_block(pos)
			if wanted < 0:
				wanted = shape.block_at(pos.x, pos.y, pos.z)
			if _tool.get_voxel(pos) != wanted:
				_tool.set_voxel(pos, wanted)
			_pending.erase(pos)
		elif now - int(_pending[pos]) > int(WS.PENDING_EDIT_TIMEOUT * 1000.0):
			_pending.erase(pos)


func get_pending_count() -> int:
	return _pending.size()
