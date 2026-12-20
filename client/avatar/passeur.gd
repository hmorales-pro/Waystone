class_name Passeur
extends Node3D
## Le Passeur (jalon 7) : avatar d'un joueur, voyageur arrivé par la mer.
## Pièces rigides (PasseurMesh) accrochées à des pivots que les animations
## procédurales (AvatarMotion) font tourner : ni squelette, ni peau.
##
## Le propriétaire (RemotePlayer pour les autres, Player pour son ombre) lui
## donne chaque image ce qu'il sait du mouvement (update_motion) : vitesse, au
## sol, dans l'eau, à la barre, regard. Tout le reste se déduit ici, sur
## chaque machine. Seuls l'objet tenu (set_held) et les gestes acceptés par le
## serveur (play_gesture) viennent du réseau.
##
## Origine : entre les pieds ; avant vers -Z.

## Parent de chaque pivot ("" : le corps).
const PARENTS := {
	"hips": "", "spine": "hips", "head": "spine",
	"shoulder_l": "spine", "shoulder_r": "spine", "elbow_l": "shoulder_l", "elbow_r": "shoulder_r",
	"hand_l": "elbow_l", "hand_r": "elbow_r",
	"hip_l": "hips", "hip_r": "hips", "knee_l": "hip_l", "knee_r": "hip_r",
}
## Bloc tenu : position dans la main droite (devant la paume) et inclinaison.
const HELD_OFFSET := Vector3(0.0, -0.075, -0.07)
const HELD_TILT := Vector3(0.2, 0.5, 0.0)
## Rame du barreur, dans le repère des pieds : poignée, orientation (le
## manche descend vers l'arrière et la droite jusque dans l'eau), balayage
## (rad) selon le virage.
const OAR_GRIP := Vector3(0.3, 0.47, -0.22)
const OAR_ROTATION := Vector3(-0.85, 0.0, 0.32)
const OAR_SWEEP := 0.35
## Part de l'allure « à la barre » à partir de laquelle la rame paraît (et
## le bloc tenu disparaît : les mains sont sur la rame).
const OAR_SHOW_WEIGHT := 0.5
## Rotation maximale de la tête par rapport au corps (rad).
const HEAD_YAW_MAX := 1.3
## Part de l'inclinaison du regard prise par le tronc (le reste : la tête).
const LOOK_SPINE_SHARE := 0.2
## Un geste identique qui arrive après cette part du précédent le relance
## (coups répétés en gardant le bouton) ; avant, il est ignoré.
const GESTURE_RESTART := 0.55
## Pas de temps maximal du ressort de l'écharpe (s) : stable même à 20 i/s.
const SCARF_MAX_STEP := 1.0 / 60.0

var appearance := {}
var state: AvatarMotion.State = AvatarMotion.State.IDLE
var held := Blocks.AIR
var far := false
## Nombre de pièces affichées et triangles (mesures et tests).
var part_count := 0

var _body: Node3D
var _pivots := {}
var _parts: Array = [] # [MeshInstance3D, nom de pièce]
var _held: MeshInstance3D
var _oar: Node3D
var _weights := {}
var _phase := 0.0
var _time := 0.0
var _gesture := 0
var _gesture_t := 1.0
var _scarf_angle := {}
var _scarf_speed := {}
var _shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
var _pose := {}


func setup(a: Dictionary) -> void:
	appearance = a
	for s in AvatarMotion.State.values():
		_weights[s] = 1.0 if s == AvatarMotion.State.IDLE else 0.0
	_build()
	update_motion(0.0, {})


func _build() -> void:
	var skel := PasseurMesh.skeleton(appearance)
	_body = Node3D.new()
	_body.name = "Corps"
	_body.position = skel["hips"]
	add_child(_body)
	var hips := Node3D.new()
	hips.name = "hips"
	_body.add_child(hips)
	_pivots["hips"] = hips
	for joint: String in PARENTS:
		if joint == "hips":
			continue
		_add_pivot(joint, PARENTS[joint], skel[joint])
	_pivots["head"].scale = Vector3.ONE * PasseurMesh.HEAD_SCALE
	for c in PasseurMesh.SCARF_ANCHORS.size():
		for s in PasseurMesh.SCARF_SEGMENTS:
			var joint := "tail_%d_%d" % [c, s]
			_add_pivot(joint, "spine" if s == 0 else "tail_%d_%d" % [c, s - 1], skel[joint])
			_scarf_angle[joint] = Vector2.ZERO
			_scarf_speed[joint] = Vector2.ZERO
	_oar = Node3D.new()
	_oar.name = "oar"
	_oar.position = OAR_GRIP
	_oar.rotation = OAR_ROTATION
	add_child(_oar)
	_pivots["oar"] = _oar
	var bag := PasseurMesh.BAG_AT * Vector3(PasseurMesh.BUILD_WIDTH.get(appearance.get("build", ""), 1.0), 1.0, 1.0)
	for joint: String in PasseurMesh.LAYOUT:
		for part: String in PasseurMesh.LAYOUT[joint]:
			var mi := MeshInstance3D.new()
			mi.name = part
			mi.material_override = PasseurMesh.material()
			if part == "bag":
				mi.position = bag
				mi.rotation.y = PasseurMesh.BAG_YAW
			_pivots[joint].add_child(mi)
			_parts.append([mi, part])
	_held = MeshInstance3D.new()
	_held.name = "held"
	_held.position = HELD_OFFSET
	_held.rotation = HELD_TILT
	_held.visible = false
	_pivots["hand_r"].add_child(_held)
	_apply_meshes()


func _add_pivot(joint: String, parent: String, offset: Vector3) -> void:
	var n := Node3D.new()
	n.name = joint
	n.position = offset
	_pivots[parent].add_child(n)
	_pivots[joint] = n


func _apply_meshes() -> void:
	var meshes := PasseurMesh.parts(appearance, far)
	part_count = 0
	for entry: Array in _parts:
		var mi: MeshInstance3D = entry[0]
		mi.mesh = meshes[entry[1]]
		mi.cast_shadow = _shadow
		if mi.mesh.get_surface_count() > 0:
			part_count += 1


## Version simplifiée (loin) ou détaillée.
func set_far(value: bool) -> void:
	if value == far:
		return
	far = value
	_apply_meshes()


## Ombre des pièces : ON (proche), OFF (loin), SHADOWS_ONLY (son propre
## personnage, en vue subjective : on ne voit que son ombre).
func set_shadow_mode(mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if mode == _shadow:
		return
	_shadow = mode
	for entry: Array in _parts:
		(entry[0] as MeshInstance3D).cast_shadow = mode
	_held.cast_shadow = mode


func get_shadow_mode() -> GeometryInstance3D.ShadowCastingSetting:
	return _shadow


## Bloc tenu en main droite (Blocks.AIR : main vide).
func set_held(id: int) -> void:
	if id == held:
		return
	held = id
	if id != Blocks.AIR:
		_held.mesh = PasseurMesh.held_mesh(id)
		_held.cast_shadow = _shadow


## Geste `gesture` (WS.GESTURES), joué sur le bras droit.
func play_gesture(gesture: int) -> void:
	if AvatarMotion.gesture_time(gesture) <= 0.0:
		return
	if gesture == _gesture and _gesture_t < GESTURE_RESTART:
		return
	_gesture = gesture
	_gesture_t = 0.0


## Geste en cours (0 : aucun).
func current_gesture() -> int:
	return _gesture if _gesture_t < 1.0 else 0


## Triangles affichés (version courante, bloc tenu compris s'il y en a un).
func triangle_count() -> int:
	var n := 0
	for entry: Array in _parts:
		var mi: MeshInstance3D = entry[0]
		if mi.is_visible_in_tree():
			n += PasseurMesh.mesh_triangles(mi.mesh)
	if _held.is_visible_in_tree():
		n += PasseurMesh.HELD_TRIANGLES
	return n


## Pose courante (pivot -> rotation appliquée), pour les tests.
func get_pose() -> Dictionary:
	return _pose


## Pivot `joint` (tests, captures).
func get_pivot(joint: String) -> Node3D:
	return _pivots.get(joint)


## Une image d'animation. `m` : velocity (Vector3, monde), on_ground,
## in_water, at_helm, look_pitch (rad), head_yaw et body_yaw (rad, par
## rapport au parent), turn (virage du radeau, -1 à 1).
func update_motion(delta: float, m: Dictionary) -> void:
	_time += delta
	rotation.y = float(m.get("body_yaw", 0.0))
	var velocity: Vector3 = m.get("velocity", Vector3.ZERO)
	var local := global_basis.orthonormalized().inverse() * velocity if is_inside_tree() else velocity
	var speed := Vector2(local.x, local.z).length()
	state = AvatarMotion.choose_state(speed, velocity.y, m.get("on_ground", true), m.get("in_water", false),
		m.get("at_helm", false))
	# Fondu des allures : poids qui glissent vers l'allure choisie.
	var k := 1.0 - exp(-WS.AVATAR_STATE_BLEND * delta) if delta > 0.0 else 1.0
	var total := 0.0
	for s: int in _weights:
		_weights[s] = lerpf(_weights[s], 1.0 if s == state else 0.0, k)
		total += _weights[s]
	var frame := AvatarMotion.stride_frame(local)
	var stride := AvatarMotion.stride_of(state)
	if stride > 0.0:
		_phase = fposmod(_phase + frame[1] * speed * delta / stride, 1.0)
	var params := {"phase": _phase, "time": _time, "speed": speed, "vspeed": velocity.y,
		"turn": m.get("turn", 0.0), "holding": held != Blocks.AIR, "hip_yaw": frame[0]}
	var poses: Array = []
	var weights: Array = []
	for s: int in _weights:
		if _weights[s] > 0.001:
			poses.append(AvatarMotion.pose(s as AvatarMotion.State, params))
			weights.append(_weights[s] / total)
	var pose := AvatarMotion.blend(poses, weights)
	var helm: float = _weights[AvatarMotion.State.HELM] / total
	_apply_gesture(pose, delta, float(m.get("look_pitch", 0.0)), helm)
	var pitch: float = m.get("look_pitch", 0.0)
	pose["spine"].x += pitch * LOOK_SPINE_SHARE
	pose["head"] += Vector3(pitch * (1.0 - LOOK_SPINE_SHARE),
		clampf(float(m.get("head_yaw", 0.0)), -HEAD_YAW_MAX, HEAD_YAW_MAX), 0.0)
	_pose = pose
	_body.position = Vector3(0.0, PasseurMesh.HIPS_HEIGHT, 0.0) + pose["root"]
	_body.rotation = pose["root_rot"]
	for joint: String in AvatarMotion.JOINTS:
		var r: Vector3 = pose[joint]
		_pivots[joint].rotation = Vector3(r.x, -r.y, -r.z) if joint.ends_with("_l") else r
	_update_scarf(delta, local, pose)
	_oar.visible = helm >= OAR_SHOW_WEIGHT
	_oar.rotation = OAR_ROTATION + Vector3(0.0, -OAR_SWEEP * clampf(float(m.get("turn", 0.0)), -1.0, 1.0), 0.0)
	_held.visible = held != Blocks.AIR and helm < OAR_SHOW_WEIGHT


func _apply_gesture(pose: Dictionary, delta: float, look_pitch: float, helm: float) -> void:
	if _gesture_t >= 1.0:
		return
	_gesture_t = minf(_gesture_t + delta / AvatarMotion.gesture_time(_gesture), 1.0)
	if helm >= OAR_SHOW_WEIGHT:
		return
	var g := AvatarMotion.gesture_pose(_gesture, _gesture_t, look_pitch)
	var w: float = g["weight"]
	pose["shoulder_r"] = pose["shoulder_r"].lerp(g["shoulder_r"], w)
	pose["elbow_r"] = pose["elbow_r"].lerp(g["elbow_r"], w)
	pose["spine"] += g["spine"] * w


## Pans de l'écharpe : chaque segment suit l'angle voulu par un ressort amorti
## (ils traînent, rebondissent et flottent au lieu de suivre d'un bloc).
func _update_scarf(delta: float, local_velocity: Vector3, pose: Dictionary) -> void:
	var parent_pitch: float = pose["root_rot"].x + pose["hips"].x + pose["spine"].x
	var steps := maxi(ceili(delta / SCARF_MAX_STEP), 1)
	var dt := delta / steps
	for c in PasseurMesh.SCARF_ANCHORS.size():
		for s in PasseurMesh.SCARF_SEGMENTS:
			var joint := "tail_%d_%d" % [c, s]
			var target := AvatarMotion.scarf_target(local_velocity, parent_pitch, _time, c, s)
			var angle: Vector2 = _scarf_angle[joint]
			var speed: Vector2 = _scarf_speed[joint]
			if delta <= 0.0:
				angle = target
			for i in steps:
				speed += ((target - angle) * WS.AVATAR_SCARF_STIFFNESS - speed * WS.AVATAR_SCARF_DAMPING) * dt
				angle += speed * dt
			_scarf_angle[joint] = angle
			_scarf_speed[joint] = speed
			_pivots[joint].rotation = Vector3(angle.x, 0.0, angle.y)
