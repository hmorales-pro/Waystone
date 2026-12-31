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
## (5e valeur de son état), le radeau sur lequel il se tient (6e et 7e), ses
## gestes acceptés par le serveur (play_gesture), son apparence (vérifiée par
## le serveur, à son arrivée) et ses émotes (play_emote) arrivent en plus.
##
## Sur un radeau, il est tenu au radeau tel qu'on le voit : à la barre, à la
## place du barreur ; passager, à sa position dans le repère du radeau. Sa
## position dans le monde a toujours du retard sur le radeau (elle fait
## l'aller-retour par le serveur) : la suivre le laisserait derrière.

## Le serveur l'a déplacé d'un coup, trop loin pour y aller en marchant.
signal jumped(from: Vector3, to: Vector3)

## Points sondés sous ses pieds (fois WS.PLAYER_RADIUS * PROBE_SPREAD) : le
## centre et le bord de son corps.
const PROBE_DIRS: Array[Vector3] = [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
const PROBE_SPREAD := 0.8
## Ce que dure le geste de se hisser, une fois hors de l'eau (s).
const CLIMB_SECONDS := 0.5

var peer_id := 0
var nickname := ""
## Monde local (sol, eau) et radeaux affichés (id -> Raft), ceux de la partie.
var world: World
var rafts: Dictionary = {}
var avatar: Passeur
## Bloc (id) ou objet (clé) tenu (validé : Hotbar.held_of ; AIR : rien).
var held: Variant = Blocks.AIR
## Gestes reçus (geste -> nombre), pour les tests.
var gesture_counts := {}
## Les grandes créatures de ce monde, ou null.
var great_field: GreatField
## Émotes reçues (clé -> nombre), pour les tests.
var emote_counts := {}
var _target_position := Vector3.ZERO
var _target_yaw := 0.0
var _target_pitch := 0.0
var _pitch := 0.0
var _label: Label3D
var _has_state := false
var _velocity := Vector3.ZERO
## Horloge locale (s) et positions reçues pour estimer sa vitesse :
## [position, heure d'arrivée], dans le repère du radeau qui le porte s'il y
## en a un. Une position répétée une fois (le serveur n'avait rien de neuf)
## est sautée : la suivante rattrape l'écart.
var _clock := 0.0
var _samples: Array = []
var _repeated := false
## Radeau, ou tortue-île, qui le porte (passager) : position visée et affichée dans son repère.
var _carrier: MobileStructure
var _local_target := Vector3.ZERO
var _local_pos := Vector3.ZERO
## Radeau à sa barre : dernier cap vu, virage lissé.
var _helm: Raft
var _helm_last_yaw := 0.0
var _turn := 0.0
var _far := false
var _shadow := true
## Sol et eau sous ses pieds : cellules sondées et résultat, sondés de nouveau
## quand elles changent ou qu'un état arrive (un bloc a pu changer).
var _probe_valid := false
var _probe_center := Vector3i.ZERO
var _probe_box := Vector4i.ZERO
var _probe_water_y := 0
var _ground := true
var _ground_blocks := true
## Écart (blocs) entre ses pieds et le sol tel qu'il est affiché ici.
var _foot_shift := 0.0
var _foot := 0.0 # suivi en douceur
## Ce dont la houle écarte de sa place le radeau qui le porte, à ses pieds (monde).
var _lift := Vector3.ZERO
## La mer telle qu'elle se soulève (Swell.waves), vide : elle est plate. Il en prend une part
## quand il nage (WS.SWIMMER_BOB) ; affichage seul, ses mains et son sac n'en savent rien.
var sea := PackedVector4Array()
var _water := false
## Il flottait ; le bord où on le voit se hisser (Hoist.seen), cherché une fois par sortie de
## l'eau, et ce qu'il lui reste de ce geste (s).
var _afloat := false
var _edge: Hoist
var _climb_left := 0.0
var _notifier: VisibleOnScreenNotifier3D
## Temps écoulé depuis sa dernière image d'animation (cadence réduite).
var _anim_wait := 0.0
var _motion := {}


## `appearance` : reçue du serveur (son profil, déjà vérifié), vérifiée de
## nouveau ici (Appearance.sanitize : l'allure de son pseudo pour ce qui
## manque ou est inconnu).
func setup(p_peer_id: int, p_nickname: String, p_world: World = null, p_rafts: Dictionary = {},
		appearance: Variant = null) -> void:
	peer_id = p_peer_id
	nickname = p_nickname
	world = p_world
	rafts = p_rafts
	name = "Distant_%d" % peer_id
	_build(Appearance.sanitize(appearance, nickname))


## Ce qu'il porte sur lui, reçu du serveur, vérifié ici aussi.
func set_worn(worn: Variant) -> void:
	avatar.set_worn(Equipment.worn(worn))


func _build(appearance: Dictionary) -> void:
	avatar = Passeur.new()
	avatar.name = "Passeur"
	avatar.setup(appearance)
	add_child(avatar)

	# Boîte assez grande pour la rame de gouverne et l'ombre portée proche.
	_notifier = VisibleOnScreenNotifier3D.new()
	var reach := PasseurMesh.OAR_INBOARD + PasseurMesh.OAR_OUTBOARD
	_notifier.aabb = AABB(Vector3(-reach, -reach, -reach), Vector3(reach, WS.PLAYER_HEIGHT + reach, reach) * 2.0)
	add_child(_notifier)

	_label = Label3D.new()
	_label.text = nickname
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true # lisible même derrière un bloc
	_label.fixed_size = true
	_label.pixel_size = WS.REMOTE_LABEL_PIXEL_SIZE
	_label.font_size = WS.REMOTE_LABEL_FONT_SIZE
	_label.outline_size = WS.REMOTE_LABEL_FONT_SIZE / 4
	UiStyle.world_sign(_label)
	_label.position.y = WS.PLAYER_HEIGHT + WS.REMOTE_LABEL_OFFSET
	add_child(_label)


## Nouvel état reçu : [peer_id, position, yaw, pitch, ce qu'il tient, radeau sous
## ses pieds, position dans le repère de ce radeau] (les trois derniers
## facultatifs).
func set_state(state: Array) -> void:
	if state.size() < 4 or not state[1] is Vector3 or not (state[1] as Vector3).is_finite():
		return
	_target_position = state[1]
	_target_yaw = float(state[2])
	_target_pitch = float(state[3])
	if state.size() >= 5:
		set_held(state[4])
	var carrier := _carrier_of(state)
	if carrier != _carrier:
		_samples.clear()
		_repeated = false
		if carrier != null:
			_local_pos = carrier.global_transform.affine_inverse() * position
		_carrier = carrier
	if carrier != null:
		_local_target = state[6]
	var shown := carrier.global_transform * _local_target if carrier != null else _target_position
	# Premier état, ou saut trop grand (téléportation) : on y va directement.
	if not _has_state or position.distance_to(shown) > WS.REMOTE_PLAYER_SNAP_DISTANCE:
		if _has_state:
			jumped.emit(position, shown)
		position = shown
		_local_pos = _local_target
		rotation.y = _target_yaw
		_pitch = _target_pitch
		_velocity = Vector3.ZERO
		_samples.clear()
	_has_state = true
	_add_sample(_local_target if carrier != null else _target_position)
	_probe_valid = false


## Le lit où il est couché (son adresse, core/bed.gd), ou null : ce qu'en dirait le serveur
## (NightKeeper.bed_of).
func bed() -> Variant:
	if avatar.current_loop_emote() != WS.REST_EMOTE:
		return null
	if is_instance_valid(_carrier):
		var aboard: Variant = _carrier.bed_under(_local_target)
		return [_carrier.carrier_id(), aboard] if aboard != null else null
	var ashore: Variant = Bed.under(_target_position, world.get_block) if world != null else null
	return [Bed.ASHORE, ashore] if ashore != null else null


## Radeau affiché, ou tortue-île, à bord duquel l'état `state` le place (6e et 7e valeurs,
## vérifiées), ou null.
func _carrier_of(state: Array) -> MobileStructure:
	if state.size() < 7 or not state[5] is int or not state[6] is Vector3:
		return null
	var id: int = state[5]
	var by: MobileStructure = rafts.get(id) if id > 0 else null
	if id == WS.ABOARD_TURTLE and great_field != null:
		by = great_field.turtle
		# Sa nageoire peut n'être plus posée ici, ou pas encore : il est quand même du voyage.
		return by if is_instance_valid(by) else null
	return by if is_instance_valid(by) and by.carries(state[6]) else null


func _add_sample(p: Vector3) -> void:
	if not _samples.is_empty() and _samples[-1][0] == p:
		if not _repeated:
			_repeated = true
			return
		# Répétée deux fois : il est arrêté, on oublie son élan.
		var last: Array = _samples[-1]
		_samples.clear()
		_samples.append(last)
	_repeated = false
	_samples.append([p, _clock])
	if _samples.size() > WS.AVATAR_SPEED_SAMPLES:
		_samples.pop_front()


## Vitesse d'après les positions reçues `samples` ([position, heure]) à
## l'heure `now` : écart entre la première et la dernière divisé par le temps
## entre leurs arrivées ; nulle sans position récente (WS.AVATAR_SPEED_STALE_TIME).
static func estimate_velocity(samples: Array, now: float) -> Vector3:
	if samples.size() < 2:
		return Vector3.ZERO
	var first: Array = samples[0]
	var last: Array = samples[-1]
	var dt: float = last[1] - first[1]
	if now - float(last[1]) > WS.AVATAR_SPEED_STALE_TIME or dt <= 0.0:
		return Vector3.ZERO
	return (last[0] - first[0]) / dt


## Vitesse estimée (lissée), pour les tests.
func get_velocity() -> Vector3:
	return _velocity


## Horloge locale (s), pour les tests.
func clock() -> float:
	return _clock


## Ce qu'il tient, s'il se tient (sinon main vide) : ce qui arrive du réseau
## n'est jamais affiché sans vérification.
func set_held(entry: Variant) -> void:
	held = Hotbar.held_of(entry)
	avatar.set_held(held)


## Geste accepté par le serveur (WS.GESTURES) ; un geste inconnu est ignoré.
func play_gesture(gesture: int) -> void:
	if not WS.GESTURES.has(gesture):
		return
	gesture_counts[gesture] = int(gesture_counts.get(gesture, 0)) + 1
	avatar.play_gesture(gesture)


## Émote relayée par le serveur (clé texte de WS.EMOTES) ; une clé inconnue
## est ignorée. `already` : une émote en boucle déjà en cours à son arrivée
## (on le voit tout de suite assis, sans transition). Clé vide : il se lève
## (le serveur a mis fin à son émote en boucle : action, barre, retour à la
## base, lit quitté ; GameServer._end_emote).
func play_emote(key: String, already := false) -> void:
	if key.is_empty():
		avatar.stop_emote()
		return
	if not Emotes.is_known(key):
		return
	emote_counts[key] = int(emote_counts.get(key, 0)) + 1
	avatar.play_emote(key, already)


## Hauteur du pseudo au-dessus de ses pieds : au-dessus de sa tête, plus
## bas quand il est assis ou allongé (Passeur.emote_drop).
func get_label_height() -> float:
	return _label.position.y


## Pseudo affiché ou masqué (mode photo, N).
func set_label_shown(shown: bool) -> void:
	_label.visible = shown


func is_label_shown() -> bool:
	return _label.visible


func get_label_text() -> String:
	return _label.text if _label != null else ""


## Radeau qui le porte (passager), ou null.
func is_grounded() -> bool:
	return _ground


func is_in_water() -> bool:
	return _water


func get_carrier() -> MobileStructure:
	return _carrier


func _process(delta: float) -> void:
	if not _has_state or delta <= 0.0:
		return
	_clock += delta
	var t := 1.0 - exp(-WS.REMOTE_PLAYER_SMOOTHING * delta)
	var helm := _driven_raft()
	if _carrier != null and not is_instance_valid(_carrier):
		_carrier = null
		_samples.clear()
	if helm != null:
		position = helm.seat_global_position()
	elif _carrier != null:
		_local_pos = _local_pos.lerp(_local_target, t)
		position = _carrier.global_transform * _local_pos
	else:
		position = position.lerp(_target_position, t)
	rotation.y = lerp_angle(rotation.y, _target_yaw, t)
	_pitch = lerpf(_pitch, _target_pitch, t)

	# Vitesse propre (celle du radeau qui le porte n'y est pas : ses positions
	# sont dans le repère du radeau).
	var k := 1.0 - exp(-WS.AVATAR_VELOCITY_SMOOTHING * delta)
	if helm != null:
		_velocity = Vector3.ZERO
	else:
		var raw := estimate_velocity(_samples, _clock)
		if _carrier != null:
			raw = _carrier.global_basis * raw
		_velocity = _velocity.lerp(raw, k)
	var yaw_rate := 0.0
	if helm != null:
		if helm == _helm:
			yaw_rate = angle_difference(_helm_last_yaw, helm.global_rotation.y) / delta
		_helm_last_yaw = helm.global_rotation.y
	_helm = helm
	var in_bed: Variant = bed()
	if in_bed != null: # la tête sur l'oreiller, même s'il s'est couché avant qu'on arrive
		avatar.turn_body((0.0 if in_bed[0] == Bed.ASHORE else _carrier.global_rotation.y) + PI / 2.0)
	_turn = lerpf(_turn, clampf(yaw_rate / WS.AVATAR_HELM_FULL_TURN, -1.0, 1.0), k)
	if helm == null and _carrier == null:
		_probe(position)
	else:
		_foot_shift = 0.0
	var under := helm if helm != null else _carrier
	var lift := Vector3.ZERO
	if under != null:
		lift = under.lift_at(under.global_transform.affine_inverse() * position)
	elif _water and position.y > WS.SEA_LEVEL - WS.PLAYER_HEIGHT: # la tête hors de l'eau : il flotte
		lift = Vector3.UP * Swell.height(Vector2(position.x, position.z), sea) * WS.SWIMMER_BOB
	_lift = _lift.lerp(lift, 1.0 - exp(-WS.SWELL_FOLLOW * delta))
	_foot = lerpf(_foot, _foot_shift, t)
	avatar.position = global_basis.inverse() * _lift + Vector3.UP * _foot
	avatar.lean(global_basis.inverse() * (under.global_basis * under.sway.basis * under.global_basis.inverse()) * global_basis
		if helm != null or under != null and avatar.current_loop_emote() != "" else Basis.IDENTITY)
	_update_detail()
	_animate(helm)
	_label.position.y = WS.PLAYER_HEIGHT + WS.REMOTE_LABEL_OFFSET + avatar.emote_drop() + _lift.y


## Anime son Passeur : à chaque image de près et à l'écran ; au loin, ou
## hors de l'écran mais avec son ombre, WS.AVATAR_FAR_UPDATE_RATE fois par
## seconde ; hors de l'écran sans ombre, pas du tout.
func _animate(helm: Raft) -> void:
	_anim_wait += get_process_delta_time()
	var on_screen := _is_on_screen()
	if not on_screen and not _shadow:
		return
	if (_far or not on_screen) and _anim_wait < 1.0 / WS.AVATAR_FAR_UPDATE_RATE:
		return
	var step := _anim_wait
	_anim_wait = 0.0
	var carried := helm != null or _carrier != null
	_motion["velocity"] = _velocity
	_motion["on_ground"] = carried or _ground
	_motion["in_water"] = not carried and _water
	_motion["at_helm"] = helm != null
	_motion["look_pitch"] = _pitch
	_motion["look_yaw"] = rotation.y
	_motion["helm_yaw"] = helm.global_rotation.y if helm != null else 0.0
	_motion["turn"] = _turn
	_look_climb(step, _motion["in_water"])
	_motion["climbs"] = _edge != null
	_motion["edge"] = _edge.hands() if _edge != null else PackedVector3Array()
	avatar.update_motion(step, _motion)


## Se hisse-t-il hors de l'eau ? Rien n'en arrive : il flottait, le voilà plus haut qu'on ne
## flotte, et il monte encore, ou le voilà à bord. On cherche alors le bord qu'il a devant
## lui, pour ses mains.
func _look_climb(step: float, in_water: bool) -> void:
	_climb_left -= step
	if in_water:
		_afloat = true
		_edge = null
	elif _afloat and _helm == null and (_carrier != null or _velocity.y > WS.AVATAR_CLIMB_SPEEDS.x):
		_afloat = false
		_climb_left = CLIMB_SECONDS
		_edge = Hoist.seen(get_world_3d().direct_space_state, global_position, -global_basis.z, WS.SEA_LEVEL) if not _far else null
	else:
		_afloat = _afloat and not _ground
		if _climb_left <= 0.0:
			_edge = null


func _is_on_screen() -> bool:
	# Sans affichage (tests), rien n'est jamais « à l'écran » : tout est animé.
	return DisplayServer.get_name() == "headless" or _notifier.is_on_screen()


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


## Sol (bloc solide, ou pont d'un radeau) et eau sous ses pieds en `p`. Le
## monde n'est lu que si les cellules sondées ont changé ou qu'un état est
## arrivé depuis. Sans monde (tests), toujours au sol.
func _probe(p: Vector3) -> void:
	if world == null or not world.is_ready_for_play():
		_ground = true
		_water = false
		return
	var r := WS.PLAYER_RADIUS * PROBE_SPREAD
	# Le sol montré (relief sans cubes) peut être à côté de la grille : il porte
	# aussi, quel que soit l'affichage de ce joueur-là.
	var shown := world.shown_floor(p.x, p.z, p.y + WS.AVATAR_GROUND_PROBE)
	var foot := p - Vector3(0.0, WS.AVATAR_GROUND_PROBE, 0.0)
	var center := Vector3i(foot.floor())
	var box := Vector4i(floori(foot.x - r), floori(foot.x + r), floori(foot.z - r), floori(foot.z + r))
	var water_y := floori(p.y + WS.PLAYER_HEIGHT * 0.4)
	var on_raft := false
	for id: int in rafts:
		var raft: Raft = rafts[id]
		on_raft = on_raft or is_instance_valid(raft) and Raft.deck_contains(raft.global_transform.affine_inverse() * p, raft.shape)
	if not _probe_valid or center != _probe_center or box != _probe_box or water_y != _probe_water_y:
		_probe_valid = true
		_probe_center = center
		_probe_box = box
		_probe_water_y = water_y
		_ground_blocks = false
		for dir: Vector3 in PROBE_DIRS:
			_ground_blocks = _ground_blocks or Blocks.is_solid(world.get_block(Vector3i((foot + dir * r).floor())))
		_water = world.get_block(Vector3i(center.x, water_y, center.z)) == Blocks.WATER
	var on_shown := not is_nan(shown) and p.y - shown <= WS.AVATAR_GROUND_PROBE
	var on_back := great_field != null and great_field.carries(p) # le dragon couché
	_ground = _ground_blocks or on_raft or on_shown or on_back
	_foot_shift = 0.0 if on_raft or on_back or not _ground else _shift_to_seen_ground(p, on_shown)


## Ce qui sépare ses pieds, en `p`, du sol tel qu'il est affiché ICI : il joue
## peut-être sur les anciens cubes (pieds sur la grille) et nous sur le relief
## sans cubes, ou l'inverse. Affichage seulement ; 0 quand les deux s'accordent.
func _shift_to_seen_ground(p: Vector3, on_shown: bool) -> float:
	var face := roundi(p.y)
	if absf(p.y - face) <= WS.SHOWN_TOUCH:
		if Blocks.is_solid(world.get_block(Vector3i(floori(p.x), face, floori(p.z)))):
			return 0.0
		return world.feet_y(p.x, p.z, face) - p.y
	if world.relief != null or not on_shown:
		return 0.0
	var stand := world.nearest_stand(p)
	return 0.0 if is_nan(stand) else stand - p.y
