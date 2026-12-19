class_name BlockInteraction
extends Node3D
## Visée et actions sur les blocs (clic gauche = casser, clic droit = poser,
## 1 à 5 ou molette = choisir le bloc, le 5 étant le totem). Attaché à la caméra.
##
## Le client ne modifie jamais le monde de lui-même : il demande au serveur
## (RPC). Un client distant applique quand même le changement tout de suite
## (prédiction) pour que ce soit fluide ; le serveur le corrige s'il refuse.

signal selection_changed(slot: int)

var player: Player
## Index dans Blocks.HOTBAR du bloc à poser.
var selected_slot := 0
## Bloc visé (position) et case libre devant lui, ou null.
var target: Variant = null
var target_place: Variant = null

var _highlight: MeshInstance3D
var _repeat_timer := 0.0


func _ready() -> void:
	_highlight = MeshInstance3D.new()
	_highlight.mesh = _make_box_lines()
	_highlight.top_level = true
	_highlight.visible = false
	add_child(_highlight)


func get_selected_block() -> int:
	return Blocks.HOTBAR[selected_slot]


func select_slot(slot: int) -> void:
	selected_slot = posmod(slot, Blocks.HOTBAR.size())
	selection_changed.emit(selected_slot)


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not player.is_mouse_captured():
		return
	for i in Blocks.HOTBAR.size():
		if event.is_action_pressed("slot_%d" % (i + 1)):
			select_slot(i)
	if event.is_action_pressed("hotbar_next"):
		select_slot(selected_slot + 1)
	elif event.is_action_pressed("hotbar_prev"):
		select_slot(selected_slot - 1)
	elif event.is_action_pressed("break_block"):
		try_break()
		_repeat_timer = WS.BLOCK_ACTION_REPEAT
	elif event.is_action_pressed("place_block"):
		try_place()
		_repeat_timer = WS.BLOCK_ACTION_REPEAT


func _physics_process(delta: float) -> void:
	_update_target()
	if player == null or not player.is_mouse_captured():
		return
	# Bouton maintenu : on répète l'action à intervalle régulier.
	var holding_break := Input.is_action_pressed("break_block")
	var holding_place := Input.is_action_pressed("place_block")
	if holding_break or holding_place:
		_repeat_timer -= delta
		if _repeat_timer <= 0.0:
			_repeat_timer = WS.BLOCK_ACTION_REPEAT
			if holding_break:
				try_break()
			else:
				try_place()


func _update_target() -> void:
	target = null
	target_place = null
	var world := _world()
	if world == null or player.waiting_for_terrain:
		_highlight.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_highlight.visible = false
		return
	var origin := cam.global_position
	var forward := -cam.global_transform.basis.z
	var hit := world.get_voxel_tool().raycast(origin, forward, WS.PLAYER_REACH)
	if hit != null:
		target = hit.position
		target_place = hit.previous_position
	_highlight.visible = target != null
	if target != null:
		_highlight.global_transform = Transform3D(Basis(), Vector3(target))


## Demande au serveur de casser le bloc visé. Renvoie false si rien à casser.
func try_break() -> bool:
	if target == null:
		return false
	var pos: Vector3i = target
	if pos.y < WS.MIN_BREAKABLE_Y:
		return false
	var current := _world().get_block(pos)
	if not Blocks.is_unlimited(current) and not player.inventory.can_add(Blocks.drop_of(current)):
		return false # inventaire plein : le serveur refuserait
	_predict(pos, Blocks.AIR)
	player.server.request_break.rpc_id(WS.SERVER_PEER_ID, pos, player.global_position)
	return true


## Demande au serveur de poser le bloc choisi devant le bloc visé.
func try_place() -> bool:
	if target_place == null:
		return false
	var pos: Vector3i = target_place
	var block := get_selected_block()
	if not Blocks.is_unlimited(block) and not player.inventory.has(block):
		return false
	if player.body_aabb().intersects(AABB(Vector3(pos), Vector3.ONE)):
		return false # on ne s'emmure pas soi-même
	_predict(pos, block)
	player.server.request_place.rpc_id(WS.SERVER_PEER_ID, pos, block, player.global_position)
	return true


## Prédiction locale. Sur le serveur (solo, hôte) on ne prédit pas : le
## serveur modifie lui-même ce monde, immédiatement.
func _predict(pos: Vector3i, block: int) -> void:
	if not multiplayer.is_server():
		_world().apply_block_change(pos, block)


func _world() -> World:
	if player == null or player.world == null or not player.world.is_ready_for_play():
		return null
	return player.world


## Arêtes d'un cube légèrement plus grand qu'un bloc.
static func _make_box_lines() -> ImmediateMesh:
	const M := 0.002
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0, 0, 0, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var a := Vector3(-M, -M, -M)
	var b := Vector3(1 + M, 1 + M, 1 + M)
	var c := [
		Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z),
		Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z),
	]
	var edges := [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]]
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for e in edges:
		mesh.surface_add_vertex(c[e[0]])
		mesh.surface_add_vertex(c[e[1]])
	mesh.surface_end()
	return mesh
