class_name RemotePlayer
extends Node3D
## Un autre joueur, tel qu'on le voit : un personnage simple en blocs (corps,
## tête qui suit le regard) avec son pseudo au-dessus. Sa position arrive du
## serveur WS.PLAYER_SYNC_RATE fois par seconde ; on la suit en douceur.

var peer_id := 0
var nickname := ""
var _target_position := Vector3.ZERO
var _target_yaw := 0.0
var _target_pitch := 0.0
var _head: Node3D
var _label: Label3D
var _has_state := false


func setup(p_peer_id: int, p_nickname: String) -> void:
	peer_id = p_peer_id
	nickname = p_nickname
	name = "Distant_%d" % peer_id
	_build()


func _build() -> void:
	var color := Nickname.color_of(nickname)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = color
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = color.lightened(0.45)

	var body_h := WS.PLAYER_EYE_HEIGHT - WS.REMOTE_HEAD_SIZE / 2.0
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(WS.PLAYER_RADIUS * 2.0, body_h, WS.PLAYER_RADIUS * 1.2)
	body_mesh.material = body_mat
	body.mesh = body_mesh
	body.position.y = body_h / 2.0
	add_child(body)

	_head = Node3D.new()
	_head.position.y = WS.PLAYER_EYE_HEIGHT
	add_child(_head)
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3.ONE * WS.REMOTE_HEAD_SIZE
	head_mesh.material = skin_mat
	head.mesh = head_mesh
	_head.add_child(head)
	# Les yeux : un bandeau sombre sur la face avant (-Z), pour voir où il regarde.
	var eyes := MeshInstance3D.new()
	var eyes_mesh := BoxMesh.new()
	eyes_mesh.size = Vector3(WS.REMOTE_HEAD_SIZE * 0.7, WS.REMOTE_HEAD_SIZE * 0.15, 0.02)
	var eyes_mat := StandardMaterial3D.new()
	eyes_mat.albedo_color = Color(0.1, 0.1, 0.12)
	eyes_mesh.material = eyes_mat
	eyes.mesh = eyes_mesh
	eyes.position = Vector3(0.0, WS.REMOTE_HEAD_SIZE * 0.08, -WS.REMOTE_HEAD_SIZE / 2.0 - 0.01)
	_head.add_child(eyes)

	_label = Label3D.new()
	_label.text = nickname
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true # lisible même derrière un bloc
	_label.fixed_size = true
	_label.pixel_size = WS.REMOTE_LABEL_PIXEL_SIZE
	_label.font_size = WS.REMOTE_LABEL_FONT_SIZE
	_label.outline_size = WS.REMOTE_LABEL_FONT_SIZE / 4
	_label.position.y = WS.PLAYER_HEIGHT + WS.REMOTE_LABEL_OFFSET
	add_child(_label)


## Nouvel état reçu : [peer_id, position, yaw, pitch].
func set_state(state: Array) -> void:
	if state.size() < 4:
		return
	_target_position = state[1]
	_target_yaw = state[2]
	_target_pitch = state[3]
	# Premier état, ou saut trop grand (téléportation) : on y va directement.
	if not _has_state or position.distance_to(_target_position) > WS.REMOTE_PLAYER_SNAP_DISTANCE:
		position = _target_position
		rotation.y = _target_yaw
		if _head != null:
			_head.rotation.x = _target_pitch
	_has_state = true


func get_label_text() -> String:
	return _label.text if _label != null else ""


func _process(delta: float) -> void:
	if not _has_state:
		return
	var t := 1.0 - exp(-WS.REMOTE_PLAYER_SMOOTHING * delta)
	position = position.lerp(_target_position, t)
	rotation.y = lerp_angle(rotation.y, _target_yaw, t)
	_head.rotation.x = lerpf(_head.rotation.x, _target_pitch, t)
