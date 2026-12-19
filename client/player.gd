class_name Player
extends CharacterBody3D
## Joueur local, vue à la première personne.
## Contrôles : ZQSD/WASD (touches physiques), espace = sauter / nager vers le
## haut, Maj = courir, F = vol libre (espace/Ctrl pour monter/descendre),
## Échap = pause.

signal landed_first_time

@export var world: World
## Serveur à qui envoyer la position (même nœud sur tous les pairs).
var server: GameServer
## Copie locale de l'inventaire (le serveur fait foi).
var inventory: Inventory

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interaction: BlockInteraction = $Head/Camera3D/BlockInteraction

var flying := false
var in_water := false
## Tant que le terrain sous le joueur n'est pas chargé, il reste figé en l'air.
var waiting_for_terrain := true
var _landed_once := false
var _report_timer := 0.0


func _ready() -> void:
	head.position.y = WS.PLAYER_EYE_HEIGHT
	$VoxelViewer.view_distance = WS.VIEW_DISTANCE
	var capsule: CapsuleShape3D = $CollisionShape3D.shape
	capsule.radius = WS.PLAYER_RADIUS
	capsule.height = WS.PLAYER_HEIGHT
	$CollisionShape3D.position.y = WS.PLAYER_HEIGHT / 2.0
	interaction.player = self
	set_mouse_captured(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and is_mouse_captured():
		rotate_y(-event.relative.x * WS.PLAYER_MOUSE_SENSITIVITY)
		head.rotate_x(-event.relative.y * WS.PLAYER_MOUSE_SENSITIVITY)
		head.rotation.x = clampf(head.rotation.x, -PI / 2.0 + 0.01, PI / 2.0 - 0.01)
	elif event.is_action_pressed("toggle_fly") and is_mouse_captured():
		flying = not flying


func is_mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func set_mouse_captured(captured: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if waiting_for_terrain:
		velocity = Vector3.ZERO
		# On attend que le terrain soit maillé (donc avec ses collisions).
		# Pas de délai max : relâcher le joueur au-dessus du vide le ferait
		# tomber sans fin.
		if world != null and world.is_ready_for_play() and world.is_area_loaded(global_position):
			waiting_for_terrain = false
			if not _landed_once:
				_landed_once = true
				landed_first_time.emit()
		return

	var captured := is_mouse_captured() or DisplayServer.get_name() == "headless"
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if captured else Vector2.ZERO
	var dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var jump := captured and Input.is_action_pressed("jump")
	in_water = _is_in_water()

	if flying:
		var vertical := Input.get_axis("descend", "jump") if captured else 0.0
		velocity = (dir + Vector3.UP * vertical) * WS.PLAYER_FLY_SPEED
	elif in_water:
		var speed := WS.PLAYER_WALK_SPEED * WS.SWIM_SPEED_FACTOR
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		if jump:
			velocity.y = WS.SWIM_UP_SPEED
		else:
			velocity.y = maxf(velocity.y - WS.PLAYER_GRAVITY * WS.SWIM_GRAVITY_FACTOR * delta, -WS.SWIM_MAX_SINK_SPEED)
	else:
		var sprint := captured and Input.is_action_pressed("sprint")
		var speed := WS.PLAYER_SPRINT_SPEED if sprint else WS.PLAYER_WALK_SPEED
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		if is_on_floor():
			if jump:
				velocity.y = WS.PLAYER_JUMP_VELOCITY
		else:
			velocity.y -= WS.PLAYER_GRAVITY * delta

	move_and_slide()
	_keep_inside_world()
	_report_position(delta)


## Vrai si le corps du joueur (à mi-hauteur) est dans l'eau.
func _is_in_water() -> bool:
	if world == null or not world.is_ready_for_play():
		return false
	var p := global_position + Vector3.UP * (WS.PLAYER_HEIGHT * 0.4)
	return world.get_block(Vector3i(p.floor())) == Blocks.WATER


## Le monde est fini : on bloque le joueur aux bords. S'il passe sous le
## monde, on le remonte à la surface et on attend que le terrain y soit chargé.
func _keep_inside_world() -> void:
	var p := WorldShape.clamp_to_world(global_position)
	if p.y < WS.FALL_RESCUE_Y and world != null and world.is_ready_for_play():
		p.y = world.shape.surface_height(floori(p.x), floori(p.z)) + 1.0
		velocity = Vector3.ZERO
		waiting_for_terrain = true
	if p != global_position:
		global_position = p


func _report_position(delta: float) -> void:
	_report_timer -= delta
	if _report_timer > 0.0 or server == null:
		return
	_report_timer = 1.0 / WS.POSITION_REPORT_RATE
	server.report_position.rpc_id(WS.SERVER_PEER_ID, global_position, rotation.y, head.rotation.x)


## Boîte englobante du corps (pour ne pas poser un bloc sur soi).
func body_aabb() -> AABB:
	var r := WS.PLAYER_RADIUS
	return AABB(global_position - Vector3(r, 0.0, r), Vector3(r * 2.0, WS.PLAYER_HEIGHT, r * 2.0))
