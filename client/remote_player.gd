class_name RemotePlayer
extends Node3D
## Un autre joueur, tel qu'on le voit : le Passeur (client/avatar/), avec son
## pseudo au-dessus. Sa position et son regard arrivent du serveur
## WS.PLAYER_SYNC_RATE fois par seconde ; on les suit en douceur.
##
## Ses animations de déplacement sont déduites ici, de ce qu'on voit : sa
## vitesse (positions reçues), le sol sous ses pieds et l'eau (le monde
## local), la barre d'un radeau (driver_peer des radeaux). Rien de plus ne
## passe par le réseau pour marcher, sauter ou nager. Seuls le bloc qu'il tient
## (5e valeur de son état) et ses gestes acceptés par le serveur
## (play_gesture) arrivent en plus.

var peer_id := 0
var nickname := ""
## Monde local (sol, eau) et radeaux affichés (id -> Raft), ceux de la partie.
var world: World
var rafts: Dictionary = {}
var avatar: Passeur
## Bloc tenu (validé : posable, ou AIR).
var held_block := Blocks.AIR
## Gestes reçus (geste -> nombre), pour les tests.
var gesture_counts := {}
var _target_position := Vector3.ZERO
var _target_yaw := 0.0
var _target_pitch := 0.0
var _pitch := 0.0
var _label: Label3D
var _has_state := false
var _velocity := Vector3.ZERO
var _last_position := Vector3.ZERO
## Radeau sous ses pieds ou à sa barre : dernière position et cap vus (pour
## retirer sa vitesse et lire son virage), virage lissé.
var _support: Raft
var _support_last := Transform3D.IDENTITY
var _turn := 0.0
var _far := false
var _shadow := true


func setup(p_peer_id: int, p_nickname: String, p_world: World = null, p_rafts: Dictionary = {}) -> void:
	peer_id = p_peer_id
	nickname = p_nickname
	world = p_world
	rafts = p_rafts
	name = "Distant_%d" % peer_id
	_build()


func _build() -> void:
	avatar = Passeur.new()
	avatar.name = "Passeur"
	avatar.setup(Appearance.from_nickname(nickname))
	add_child(avatar)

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


## Nouvel état reçu : [peer_id, position, yaw, pitch, bloc tenu].
func set_state(state: Array) -> void:
	if state.size() < 4:
		return
	_target_position = state[1]
	_target_yaw = state[2]
	_target_pitch = state[3]
	if state.size() >= 5:
		set_held(int(state[4]))
	# Premier état, ou saut trop grand (téléportation) : on y va directement.
	if not _has_state or position.distance_to(_target_position) > WS.REMOTE_PLAYER_SNAP_DISTANCE:
		position = _target_position
		rotation.y = _target_yaw
		_pitch = _target_pitch
		_velocity = Vector3.ZERO
		_last_position = position
	_has_state = true


## Bloc tenu, s'il est valide (sinon main vide) : ce qui arrive du réseau
## n'est jamais affiché sans vérification.
func set_held(id: int) -> void:
	held_block = id if is_valid_held(id) else Blocks.AIR
	avatar.set_held(held_block)


## Vrai si `id` peut être tenu en main (AIR, ou un bloc qu'on pose).
static func is_valid_held(id: int) -> bool:
	return id == Blocks.AIR or (Blocks.is_valid(id) and (Blocks.is_placeable(id) or Blocks.is_unlimited(id)))


## Geste accepté par le serveur (WS.GESTURES) ; un geste inconnu est ignoré.
func play_gesture(gesture: int) -> void:
	if not WS.GESTURES.has(gesture):
		return
	gesture_counts[gesture] = int(gesture_counts.get(gesture, 0)) + 1
	avatar.play_gesture(gesture)


func get_label_text() -> String:
	return _label.text if _label != null else ""


func _process(delta: float) -> void:
	if not _has_state or delta <= 0.0:
		return
	var t := 1.0 - exp(-WS.REMOTE_PLAYER_SMOOTHING * delta)
	position = position.lerp(_target_position, t)
	rotation.y = lerp_angle(rotation.y, _target_yaw, t)
	_pitch = lerpf(_pitch, _target_pitch, t)

	var helm := _driven_raft()
	var support := helm if helm != null else _raft_under()
	# Vitesse propre : celle que l'on voit, moins celle du radeau qui le porte.
	var carried := Vector3.ZERO
	var yaw_rate := 0.0
	if support != null and support == _support:
		var last := _support_last
		carried = (support.global_position - last.origin) / delta
		yaw_rate = angle_difference(last.basis.get_euler().y, support.global_rotation.y) / delta
	_support = support
	_support_last = support.global_transform if support != null else Transform3D.IDENTITY
	var raw := (position - _last_position) / delta - carried
	_last_position = position
	_velocity = _velocity.lerp(raw, 1.0 - exp(-WS.AVATAR_VELOCITY_SMOOTHING * delta))
	_turn = lerpf(_turn, clampf(yaw_rate / WS.AVATAR_HELM_FULL_TURN, -1.0, 1.0),
		1.0 - exp(-WS.AVATAR_VELOCITY_SMOOTHING * delta))

	var body_yaw := 0.0
	if helm != null:
		# Assis face à l'avant du radeau ; la tête suit le regard.
		body_yaw = angle_difference(rotation.y, helm.global_rotation.y)
	avatar.update_motion(delta, {
		"velocity": _velocity,
		"on_ground": support != null or _on_ground(position),
		"in_water": _in_water(position),
		"at_helm": helm != null,
		"look_pitch": _pitch,
		"body_yaw": body_yaw,
		"head_yaw": -body_yaw,
		"turn": _turn,
	})
	_update_detail()


## Version simplifiée au loin, ombre seulement de près (réglage de qualité),
## avec une marge pour ne pas basculer sans cesse au seuil.
func _update_detail() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var d := cam.global_position.distance_to(global_position)
	var lod: float = VisualSettings.get_value("avatar_lod_distance")
	var shadow: float = VisualSettings.get_value("avatar_shadow_distance")
	var m := WS.AVATAR_LOD_HYSTERESIS
	if _far and d < lod - m or not _far and d > lod + m:
		_far = not _far
		avatar.set_far(_far)
	if _shadow and d > shadow + m or not _shadow and d < shadow - m:
		_shadow = not _shadow
		avatar.set_shadow_mode(GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadow
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


## Radeau dont ce joueur tient la barre (connu de tous : driver_peer), ou null.
func _driven_raft() -> Raft:
	for id: int in rafts:
		var raft: Raft = rafts[id]
		if is_instance_valid(raft) and raft.driver_peer == peer_id:
			return raft
	return null


## Radeau sous ses pieds (debout sur le pont), ou null.
func _raft_under() -> Raft:
	for id: int in rafts:
		var raft: Raft = rafts[id]
		if not is_instance_valid(raft):
			continue
		var p := raft.to_local(position)
		var r := WS.PLAYER_RADIUS
		if absf(p.x) <= WS.RAFT_WIDTH / 2.0 + r and absf(p.z) <= WS.RAFT_LENGTH / 2.0 + r \
				and p.y >= 1.0 - WS.AVATAR_GROUND_PROBE and p.y <= 1.0 + WS.AVATAR_GROUND_PROBE:
			return raft
	return null


## Vrai si un bloc solide est juste sous ses pieds (au centre ou sous le bord
## de son corps). Sans monde (tests), toujours au sol.
func _on_ground(p: Vector3) -> bool:
	if world == null or not world.is_ready_for_play():
		return true
	var r := WS.PLAYER_RADIUS * 0.8
	for o: Vector3 in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		var cell := Vector3i((p + o - Vector3(0.0, WS.AVATAR_GROUND_PROBE, 0.0)).floor())
		if Blocks.is_solid(world.get_block(cell)):
			return true
	return false


## Vrai si son corps (à mi-hauteur) est dans l'eau, comme Player._is_in_water.
func _in_water(p: Vector3) -> bool:
	if world == null or not world.is_ready_for_play():
		return false
	return world.get_block(Vector3i((p + Vector3.UP * (WS.PLAYER_HEIGHT * 0.4)).floor())) == Blocks.WATER
