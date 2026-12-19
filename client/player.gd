class_name Player
extends CharacterBody3D
## Joueur local, vue à la première personne.
## Contrôles : ZQSD/WASD (touches physiques), espace = sauter, Maj = courir,
## F = vol libre (espace/Ctrl pour monter/descendre), Échap = libérer la souris.

signal landed_first_time

@export var world: World

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D

var flying := false
## Tant que le terrain sous le joueur n'est pas chargé, il reste figé en l'air.
var waiting_for_terrain := true
var _wait_time := 0.0


func _ready() -> void:
	head.position.y = WS.PLAYER_EYE_HEIGHT
	$VoxelViewer.view_distance = WS.VIEW_DISTANCE
	_capture_mouse(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * WS.PLAYER_MOUSE_SENSITIVITY)
		head.rotate_x(-event.relative.y * WS.PLAYER_MOUSE_SENSITIVITY)
		head.rotation.x = clampf(head.rotation.x, -PI / 2.0 + 0.01, PI / 2.0 - 0.01)
	elif event.is_action_pressed("release_mouse"):
		_capture_mouse(false)
	elif event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_capture_mouse(true)
	elif event.is_action_pressed("toggle_fly"):
		flying = not flying


func _capture_mouse(captured: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if waiting_for_terrain:
		_wait_time += delta
		velocity = Vector3.ZERO
		if world != null and (world.is_area_loaded(global_position) or _wait_time > WS.SPAWN_WAIT_TIMEOUT):
			waiting_for_terrain = false
			landed_first_time.emit()
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if flying:
		var vertical := Input.get_axis("descend", "jump")
		velocity = (dir + Vector3.UP * vertical) * WS.PLAYER_FLY_SPEED
	else:
		var speed := WS.PLAYER_SPRINT_SPEED if Input.is_action_pressed("sprint") else WS.PLAYER_WALK_SPEED
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		if is_on_floor():
			if Input.is_action_pressed("jump"):
				velocity.y = WS.PLAYER_JUMP_VELOCITY
		else:
			velocity.y -= WS.PLAYER_GRAVITY * delta

	move_and_slide()
	_keep_inside_world()


## Le monde est fini : on bloque le joueur aux bords et on le remonte s'il
## passe sous le monde.
func _keep_inside_world() -> void:
	var p := global_position
	var lo := WS.PLAYER_BORDER_MARGIN
	var hi := WS.WORLD_SIZE - WS.PLAYER_BORDER_MARGIN
	p.x = clampf(p.x, lo, hi)
	p.z = clampf(p.z, lo, hi)
	if p.y < -16.0 and world != null and world.shape != null:
		p.y = world.shape.surface_height(int(p.x), int(p.z)) + 1.0
		velocity = Vector3.ZERO
	p.y = minf(p.y, WS.WORLD_HEIGHT + 32.0)
	if p != global_position:
		global_position = p


## Bloc sous les pieds (pour l'affichage de debug).
func get_feet_block_position() -> Vector3i:
	return Vector3i(floori(global_position.x), floori(global_position.y - 0.1), floori(global_position.z))
