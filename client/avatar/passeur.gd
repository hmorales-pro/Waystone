class_name Passeur
extends Node3D
## Le Passeur (jalon 7) : avatar d'un joueur, voyageur arrivé par la mer.
## Pièces rigides (PasseurMesh) accrochées à des pivots que les animations
## procédurales (AvatarMotion) font tourner : ni squelette, ni peau.
##
## Le propriétaire (RemotePlayer pour les autres, Player pour son ombre) lui
## donne chaque image ce qu'il sait du mouvement (update_motion) : vitesse, au
## sol, dans l'eau, à la barre, regard. Tout le reste se déduit ici, sur
## chaque machine. Seuls l'objet tenu (set_held), les gestes acceptés par le
## serveur (play_gesture) et les émotes (play_emote, jalon 8) viennent du
## réseau. Une émote en boucle (assis…) s'arrête d'elle-même au premier pas
## (AvatarMotion.emote_should_stop), sur chaque machine.
##
## Le propriétaire tourne avec le regard ; le corps (ce nœud) traîne derrière
## (AvatarMotion.follow_look) et la tête prend l'écart.
##
## Origine : entre les pieds ; avant vers -Z.

## Parent de chaque pivot ("" : le corps).
const PARENTS := {
	"hips": "", "spine": "hips", "head": "spine",
	"shoulder_l": "spine", "shoulder_r": "spine", "elbow_l": "shoulder_l", "elbow_r": "shoulder_r",
	"hand_l": "elbow_l", "hand_r": "elbow_r",
	"hip_l": "hips", "hip_r": "hips", "knee_l": "hip_l", "knee_r": "hip_r",
}
## Matière tenue : position dans la main droite (devant la paume) et tour sur
## elle-même ; elle reste droite quand l'avant-bras se lève (_process).
const HELD_OFFSET := Vector3(0.0, -0.075, -0.07)
const HELD_TURN := 0.5
## Un outil dans le poing (ToolMesh) : au creux de la main, le manche en travers de
## l'avant-bras et redressé de FIST_TILT (rad) ; le coup part du côté des doigts.
const FIST_AT := Vector3(0.0, -0.055, -0.015)
const FIST_BASIS := Basis(Vector3(0.0, 0.0, -1.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
const FIST_TILT := 0.45
## Rame de gouverne du barreur, dans le repère des pieds (assis à la barre ;
## z > 0 vers l'arrière) : elle s'appuie sur la poupe, à droite (x, hauteur
## au-dessus du pont ; la poupe est à RAFT_LENGTH / 2 - RAFT_SEAT_BACK
## derrière le siège), son manche monte vers l'avant (inclinaison, rad :
## assez raide pour que la pale plonge juste derrière la poupe), à peine vers
## la gauche (cap, rad) : il passe le long de la hanche droite, à l'écart du
## tronc ; il balaie selon le virage (rad). La main droite le tient à cette
## distance de l'appui, le long du manche (avant son bout,
## PasseurMesh.OAR_INBOARD). La rame, à peine plus longue qu'un adulte, ne
## remonte pas jusqu'à l'avant du corps (son bout reste derrière les
## hanches) : la main gauche ne la tient pas (elle passerait derrière le
## dos), elle se pose sur le genou gauche (KNEE_HAND).
const OAR_REST := Vector2(0.5, 0.05)
const OAR_PITCH := 0.8
const OAR_YAW := 0.1
const OAR_SWEEP := 0.08
const OAR_HAND_R := 0.62
## Main gauche du barreur : posée au-dessus du genou gauche (décalage depuis
## le genou, repère des pieds).
const KNEE_HAND := Vector3(0.0, 0.08, 0.0)
## Vers où pointent les coudes à la barre (repère des pieds) : le droit en
## bas et en dehors, le gauche en arrière et un peu en dehors.
const ELBOW_POLE_R := Vector3(1.0, -1.0, 0.3)
const ELBOW_POLE_L := Vector3(-0.5, -0.4, 1.0)
## Part de la longueur du bras qu'une main tend au plus pour tenir la rame
## (un bras jamais tout à fait raide).
const ARM_REACH := 0.97
## Se hisser : les mains à plat sur le bord (épaisseur d'une paume), tant que le bras y va ;
## coudes en dehors et en arrière ; temps pour le prendre et pour le lâcher (s) ; le corps
## pend à ses bras, tiré vers le bord, s'il s'en faut de peu (blocs).
const EDGE_PALM := 0.025
const EDGE_POLE := Vector3(1.0, -0.2, 0.6)
const EDGE_TIMES := Vector2(0.05, 0.12)
const EDGE_HANG := 0.15
const EDGE_SIDES: Array[String] = ["l", "r"]
## Se hisser est bref : on s'y met d'autant plus vite que dans une autre allure.
const CLIMB_HASTE := 2.0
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
## Pas de temps maximal pris d'un coup (s) : un Passeur qui n'a pas été animé
## un moment (hors de l'écran) reprend sans à-coup.
const MAX_STEP := 0.25

var appearance := {}
var state: AvatarMotion.State = AvatarMotion.State.IDLE
var held: Variant = Blocks.AIR
var far := false
## Appels de dessin des pièces affichées (une surface chacun, hors rame et
## bloc tenu) : comparé à WS.AVATAR_PARTS_MAX par les tests.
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
## Émotes (jalon 8) : en boucle (tout le corps) et ponctuelle (haut du corps,
## par-dessus : on salue assis), temps écoulé de chacune ; l'émote en boucle
## qui s'arrête s'efface (fondu de sortie, _loop_fade de 1 à 0).
var _loop_emote := ""
var _loop_t := 0.0
var _loop_fade := 1.0
var _loop_stopping := false
var _shot_emote := ""
var _shot_t := 0.0
## Part de l'émote ponctuelle dans la pose de cette image (bras levés de la
## rame à la barre : _hold_oar).
var _shot_weight := 0.0
var _shot_both_arms := false
## Hauteur de la tête debout, au repos (repère des pieds), et de combien
## l'émote en boucle la baisse à cette image (0 ou négatif) : le pseudo d'un
## joueur assis ou allongé descend d'autant (RemotePlayer).
var _rest_head_y := 0.0
var _emote_drop := 0.0
## Pans de l'écharpe : pivots, pan et segment de chacun, angle et vitesse.
var _scarf_pivots: Array[Node3D] = []
var _scarf_chain := PackedInt32Array()
var _scarf_segment := PackedInt32Array()
var _scarf_angle := PackedVector2Array()
var _scarf_speed := PackedVector2Array()
var _shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
## Le bord où il se hisse, tel que reçu en dernier (monde : la main gauche, la droite), et la
## part de chaque main posée dessus.
var _edge := PackedVector3Array()
var _grips := Vector2.ZERO
## Tête affichée (cachée quand la caméra de son propre joueur en est trop près).
var _head_shown := true
## Effacement en fondu (set_fade).
var _fade := 0.0
## Cap du corps (monde), s'il rattrape le regard.
var _body_yaw := 0.0
var _body_yaw_set := false
var _lean := Basis.IDENTITY
var _catching := false
var _retained := false
## Ce qu'il porte sur lui (place -> clé d'objet).
var worn := {}
var _look := {} # son apparence, et ce qu'il porte (Appearance.WORN)
## Dictionnaires réutilisés d'une image à l'autre (pas d'allocation).
var _pose := {}
var _params := {}
var _state_poses := {}
var _pose_list: Array = []
var _weight_list: Array = []


func setup(a: Dictionary) -> void:
	appearance = a
	_look = a
	PasseurMesh.retain(_look)
	_retained = true
	for s in AvatarMotion.State.values():
		_weights[s] = 1.0 if s == AvatarMotion.State.IDLE else 0.0
		_state_poses[s] = {}
		_pose_list.append({})
		_weight_list.append(0.0)
	_build()
	update_motion(0.0, {})


## Montre ce qu'il porte sur lui (Equipment.worn) : fondu dans ses pièces, comme un souvenir.
func set_worn(pieces: Dictionary) -> void:
	worn = pieces
	var shown := Equipment.look(pieces)
	if shown == _look.get(Appearance.WORN, ""):
		return
	var look := appearance.duplicate()
	look[Appearance.WORN] = shown
	PasseurMesh.retain(look)
	PasseurMesh.release(_look)
	_look = look
	_apply_meshes()


## Où éclaire la lanterne qu'il porte (monde).
func lamp_place() -> Vector3:
	return _pivots["hips"].global_transform * WS.CARRIED_LAMP_AT


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _retained:
		_retained = false
		PasseurMesh.release(_look)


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
			_scarf_pivots.append(_pivots[joint])
			_scarf_chain.append(c)
			_scarf_segment.append(s)
			_scarf_angle.append(Vector2.ZERO)
			_scarf_speed.append(Vector2.ZERO)
	_oar = Node3D.new()
	_oar.name = "oar"
	add_child(_oar)
	_pivots["oar"] = _oar
	for joint: String in PasseurMesh.LAYOUT:
		for part: String in PasseurMesh.LAYOUT[joint]:
			var mi := MeshInstance3D.new()
			# Matériaux portés par les surfaces (PasseurMesh.set_surface_materials) :
			# le tronc au brin de mousse luisante a le sien.
			mi.name = part
			_pivots[joint].add_child(mi)
			_parts.append([mi, part])
	_held = MeshInstance3D.new()
	_held.name = "held"
	_held.position = HELD_OFFSET
	_held.visible = false
	_pivots["hand_r"].add_child(_held)
	_apply_meshes()
	_rest_head_y = joint_transform("head").origin.y


func _add_pivot(joint: String, parent: String, offset: Vector3) -> void:
	var n := Node3D.new()
	n.name = joint
	n.position = offset
	_pivots[parent].add_child(n)
	_pivots[joint] = n


func _apply_meshes() -> void:
	var meshes := PasseurMesh.parts(_look, far)
	part_count = 0
	for entry: Array in _parts:
		var mi: MeshInstance3D = entry[0]
		mi.mesh = meshes[entry[1]]
		mi.cast_shadow = _part_shadow(entry[1])
		# Pièce vide (pans de l'écharpe au loin) : masquée, pas d'appel de dessin.
		mi.visible = mi.mesh.get_surface_count() > 0
		if mi.visible and entry[1] != "oar":
			part_count += mi.mesh.get_surface_count()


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
		(entry[0] as MeshInstance3D).cast_shadow = _part_shadow(entry[1])
	_held.cast_shadow = _part_shadow("held")


func get_shadow_mode() -> GeometryInstance3D.ShadowCastingSetting:
	return _shadow


## Tête (et cheveux) affichée ou cachée : son propre Passeur, quand la
## caméra en est trop près (CameraRig). Son ombre reste.
func set_head_shown(shown: bool) -> void:
	if shown == _head_shown:
		return
	_head_shown = shown
	for entry: Array in _parts:
		if entry[1] == "head":
			(entry[0] as MeshInstance3D).cast_shadow = _part_shadow("head")


## Ombre de la pièce `part` : celle du Passeur, sauf la tête cachée (ombre seule).
func _part_shadow(part: String) -> GeometryInstance3D.ShadowCastingSetting:
	if _shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and (_fade >= 1.0
			or (part == "head" and not _head_shown)):
		return GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return _shadow


func is_head_shown() -> bool:
	return _head_shown


## Effacement (0 : opaque, 1 : effacé, son ombre reste) : son propre
## Passeur, quand la caméra de la troisième personne est poussée contre lui
## par un mur, avant qu'il ne couvre la barre de blocs (CameraRig.avatar_fade).
## Fondu par la transparence de chaque pièce.
func set_fade(f: float) -> void:
	f = clampf(f, 0.0, 1.0)
	if is_equal_approx(f, _fade):
		return
	var hidden_changed := (f >= 1.0) != (_fade >= 1.0)
	_fade = f
	for entry: Array in _parts:
		(entry[0] as MeshInstance3D).transparency = f
	_held.transparency = f
	if hidden_changed:
		for entry: Array in _parts:
			(entry[0] as MeshInstance3D).cast_shadow = _part_shadow(entry[1])
		_held.cast_shadow = _part_shadow("held")


func get_fade() -> float:
	return _fade


## Ce qu'il tient en main droite : id de bloc ou clé d'objet (Blocks.AIR : main vide).
## Il finit d'abord sa bouchée.
func set_held(entry: Variant) -> void:
	if Items.same_entry(entry, held) or _eats_held():
		return
	held = entry
	if is_holding():
		_held.mesh = ItemMesh.of(entry)
		_held.cast_shadow = _part_shadow("held")


func is_holding() -> bool:
	return not Hotbar.is_empty_entry(held)


## Il mange, et c'est ce qu'il tient.
func _eats_held() -> bool:
	return current_gesture() == WS.GESTURE_EAT and held is String and Items.food_value(held) > 0


## Geste `gesture` (WS.GESTURES), joué sur le bras droit. Il met fin à une
## émote en boucle (on se lève pour creuser).
func play_gesture(gesture: int) -> void:
	if AvatarMotion.gesture_time(gesture) <= 0.0:
		return
	stop_emote()
	if gesture == _gesture and _gesture_t < GESTURE_RESTART:
		return
	_gesture = gesture
	_gesture_t = 0.0


## Émote `key` (WS.EMOTES) ; une clé inconnue est ignorée. Une émote en
## boucle remplace celle en cours ; une émote ponctuelle se joue par-dessus.
## `already` : en boucle déjà en cours (un joueur qui arrive voit l'autre
## assis tout de suite, sans fondu).
func play_emote(key: String, already := false) -> void:
	if not Emotes.is_known(key):
		return
	if Emotes.is_loop(key):
		_loop_emote = key
		_loop_t = AvatarMotion.EMOTE_FADE_IN if already else 0.0
		_loop_fade = 1.0
		_loop_stopping = false
	else:
		_shot_emote = key
		_shot_t = 0.0


## Tourne le corps d'un coup vers le cap `yaw` (monde), sans le regard : couché, il suit
## son lit.
func turn_body(yaw: float) -> void:
	_body_yaw = yaw
	_body_yaw_set = true


## Penche tout le corps (repère de son porteur) : couché, ou assis à la barre, il suit la
## houle avec ce qui le porte.
func lean(tilt: Basis) -> void:
	_lean = tilt


## Arrête l'émote en boucle en cours (fondu de sortie) ; rien sinon.
func stop_emote() -> void:
	if _loop_emote != "":
		_loop_stopping = true


## Émote en boucle en cours ("" : aucune, ou elle s'arrête).
func current_loop_emote() -> String:
	return _loop_emote if not _loop_stopping else ""


## Émote en cours : la ponctuelle si elle se joue, sinon celle en boucle
## ("" : aucune).
func current_emote() -> String:
	if _shot_emote != "":
		return _shot_emote
	return current_loop_emote()


## De combien l'émote en boucle baisse la tête (0 ou négatif, en blocs) :
## assis, allongé ; suit les fondus d'entrée et de sortie.
func emote_drop() -> float:
	return _emote_drop


## Vrai si le bloc tenu est affiché dans la main.
func is_held_shown() -> bool:
	return _held.visible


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
		n += PasseurMesh.mesh_triangles(_held.mesh)
	return n


## Pose courante (pivot -> rotation appliquée), pour les tests.
func get_pose() -> Dictionary:
	return _pose


## Pivot `joint` (tests, captures).
func get_pivot(joint: String) -> Node3D:
	return _pivots.get(joint)


## Écart (rad) entre le corps et le regard : ce que la tête a tourné.
func head_turn() -> float:
	return -rotation.y


## Transformation du pivot `joint` dans le repère de ce nœud (les pieds).
func joint_transform(joint: String) -> Transform3D:
	var n: Node3D = _pivots[joint]
	var xf := Transform3D.IDENTITY
	while n != self:
		xf = n.transform * xf
		n = n.get_parent()
	return xf


## Direction du manche de la rame (de l'appui vers les mains, repère des
## pieds) pour le virage `turn` (-1 à 1).
static func oar_direction(turn: float) -> Vector3:
	var yaw := OAR_YAW - OAR_SWEEP * clampf(turn, -1.0, 1.0)
	return Vector3(-sin(yaw) * cos(OAR_PITCH), sin(OAR_PITCH), -cos(yaw) * cos(OAR_PITCH))


## Appui de la rame sur la poupe (repère des pieds du barreur).
static func oar_rest() -> Vector3:
	return Vector3(OAR_REST.x, OAR_REST.y, WS.RAFT_LENGTH / 2.0 - WS.RAFT_SEAT_BACK)


## Rame affichée : nœud (origine à l'appui, +Y vers les mains).
func get_oar() -> Node3D:
	return _oar


## Une image d'animation. `m` : velocity (Vector3, monde), on_ground,
## in_water, at_helm, look_yaw (cap du regard, monde : celui du parent),
## helm_yaw (cap du radeau à la barre), look_pitch (rad), turn (virage du
## radeau, -1 à 1), climbs (il se hisse, on le sait), edge (où ses mains tiennent le bord :
## Hoist.hands).
func update_motion(delta: float, m: Dictionary) -> void:
	delta = clampf(delta, 0.0, MAX_STEP)
	_time += delta
	var velocity: Vector3 = m.get("velocity", Vector3.ZERO)
	var at_helm: bool = m.get("at_helm", false)
	var on_ground: bool = m.get("on_ground", true)
	var in_water: bool = m.get("in_water", false)
	var turn: float = m.get("turn", 0.0)
	var look_yaw: float = m.get("look_yaw", 0.0)
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	# Corps : face à l'avant du radeau à la barre ; sinon il traîne derrière
	# le regard et le rattrape d'un petit pas sur place.
	if not _body_yaw_set:
		_body_yaw = look_yaw
		_body_yaw_set = true
	var old_body := _body_yaw
	# Couché, le serveur dit quand il se relève : d'un bond dans son lit, sa vitesse, chez
	# les autres, est encore celle du bond quand l'émote arrive.
	if _loop_emote != "" and _loop_emote != WS.REST_EMOTE and not _loop_stopping \
			and AvatarMotion.emote_should_stop(flat_speed, velocity.y, on_ground, in_water, at_helm):
		stop_emote()
	var edge: PackedVector3Array = m.get("edge", PackedVector3Array())
	if at_helm:
		_body_yaw = float(m.get("helm_yaw", look_yaw))
		_catching = false
	elif edge.size() == 2:
		# Face au bord qu'il tient, d'où qu'il regarde.
		var to := Vector3.UP.cross(edge[1] - edge[0])
		_body_yaw = AvatarMotion.follow_look(_body_yaw, atan2(-to.x, -to.z), true, true, delta, PI).x
		_body_yaw = look_yaw + clampf(angle_difference(look_yaw, _body_yaw), -HEAD_YAW_MAX, HEAD_YAW_MAX)
	elif _loop_emote != "" and not _loop_stopping:
		# Assis, allongé : le corps ne tourne pas, la tête suit le regard.
		_catching = false
	else:
		# Une émote ponctuelle (montrer…) se fait face au regard.
		var f := AvatarMotion.follow_look(_body_yaw, look_yaw, flat_speed >= WS.AVATAR_WALK_STOP_SPEED
			or _shot_emote != "", _catching, delta, HEAD_YAW_MAX)
		_body_yaw = f.x
		_catching = f.y > 0.5
	var turn_speed := absf(angle_difference(old_body, _body_yaw)) / delta if delta > 0.0 and not at_helm else 0.0
	rotation = Vector3(0.0, angle_difference(look_yaw, _body_yaw), 0.0)
	var around := rotation.y
	var local := global_basis.orthonormalized().inverse() * velocity if is_inside_tree() \
		else Basis(Vector3.UP, around).inverse() * velocity
	var speed := Vector2(local.x, local.z).length()
	if on_ground and not in_water:
		speed = maxf(speed, turn_speed * WS.AVATAR_TURN_STEP)
	state = AvatarMotion.State.CLIMB if m.get("climbs", false) \
		else AvatarMotion.choose_state(speed, velocity.y, on_ground, in_water, at_helm, state)
	# Fondu des allures : poids qui glissent vers l'allure choisie.
	var haste := CLIMB_HASTE if state == AvatarMotion.State.CLIMB else 1.0
	var k := 1.0 - exp(-WS.AVATAR_STATE_BLEND * haste * delta) if delta > 0.0 else 1.0
	var total := 0.0
	for s: int in _weights:
		_weights[s] = lerpf(_weights[s], 1.0 if s == state else 0.0, k)
		total += _weights[s]
	var frame := AvatarMotion.stride_frame(local)
	var stride := AvatarMotion.stride_of(state)
	if stride > 0.0:
		var pace: float = frame[1] * speed if state != AvatarMotion.State.SWIM else Vector2(speed, velocity.y).length()
		_phase = fposmod(_phase + pace * delta / stride, 1.0)
	_params["phase"] = _phase
	_params["time"] = _time
	_params["speed"] = speed
	_params["vspeed"] = velocity.y
	_params["turn"] = turn
	_params["holding"] = is_holding()
	_params["hip_yaw"] = frame[0]
	var count := 0
	for s: int in _weights:
		if _weights[s] > 0.001:
			AvatarMotion.pose_into(_state_poses[s], s as AvatarMotion.State, _params)
			_pose_list[count] = _state_poses[s]
			_weight_list[count] = _weights[s] / total
			count += 1
	AvatarMotion.blend_into(_pose, _pose_list, _weight_list, count)
	var pose := _pose
	var helm: float = _weights[AvatarMotion.State.HELM] / total
	var pitch: float = m.get("look_pitch", 0.0)
	var lying := _apply_emotes(pose, delta, pitch)
	_apply_gesture(pose, delta, pitch, helm)
	# Le regard incline le tronc et la tête (moins quand on est assis ou
	# allongé : la pose de l'émote garde le dessus).
	var look := pitch * (1.0 - lying)
	pose["spine"].x += look * LOOK_SPINE_SHARE
	if _lean != Basis.IDENTITY:
		basis = _lean * basis
	var turned := clampf(-around, -HEAD_YAW_MAX, HEAD_YAW_MAX) * (1.0 - lying if _loop_emote == WS.REST_EMOTE else 1.0)
	pose["head"] += Vector3(look * (1.0 - LOOK_SPINE_SHARE), turned, 0.0)
	_body.position = Vector3(0.0, PasseurMesh.HIPS_HEIGHT, 0.0) + pose["root"]
	_body.rotation = pose["root_rot"]
	for joint: String in AvatarMotion.JOINTS:
		var r: Vector3 = pose[joint]
		_pivots[joint].rotation = Vector3(r.x, -r.y, -r.z) if joint.ends_with("_l") else r
	_update_scarf(delta, local, pose)
	_hold_oar(helm, turn)
	_hold_edge(edge, delta)
	# Mains sur la rame, sur un bord, posées (assis, allongé) ou portées à la bouche.
	# Rien en main, sauf ce qu'il mange.
	var share := 1.0 if _eats_held() else AvatarMotion.held_share(current_gesture(), _gesture_t)
	_held.visible = is_holding() and share > 0.0 and helm < OAR_SHOW_WEIGHT and lying < 0.5 \
		and state != AvatarMotion.State.CLIMB
	if share > 0.0 and ItemMesh.in_fist(held):
		_held.position = FIST_AT
		_held.basis = Basis(Vector3.RIGHT, FIST_TILT) * FIST_BASIS * Basis.from_scale(Vector3.ONE * WS.AVATAR_TOOL_SCALE * share)
	elif share > 0.0:
		_held.position = HELD_OFFSET
		var side := WS.AVATAR_ITEM_SIZE if held is String else WS.AVATAR_HELD_SIZE
		var raised: float = pose["shoulder_r"].x + pose["elbow_r"].x
		_held.basis = Basis(Vector3.RIGHT, -raised + ItemMesh.lean(held)) * Basis(Vector3.UP, HELD_TURN) * Basis.from_scale(Vector3.ONE * side * share)
	_emote_drop = minf(joint_transform("head").origin.y - _rest_head_y, 0.0) if _loop_emote != "" else 0.0


## Mêle les émotes en cours à la pose : celle en boucle (tout le corps), puis
## la ponctuelle (ses pivots seulement). Revient la part de l'émote en
## boucle (0 à 1).
func _apply_emotes(pose: Dictionary, delta: float, look_pitch: float) -> float:
	var loop_weight := 0.0
	if _loop_emote != "":
		_loop_t += delta
		if _loop_stopping:
			_loop_fade = maxf(_loop_fade - delta / AvatarMotion.EMOTE_FADE_OUT, 0.0) \
				if delta > 0.0 else _loop_fade
		var e := AvatarMotion.emote_pose(_loop_emote, _loop_t, look_pitch)
		if _loop_emote == WS.REST_EMOTE and not VisualSettings.relief():
			e["root"] += Vector3.UP * (1.0 - OuvrageMesh.LIT_MATELAS) # en cubes, son lit en est un : dessus
		loop_weight = float(e["weight"]) * _loop_fade
		_blend_emote(pose, e, loop_weight)
		if _loop_stopping and _loop_fade <= 0.0:
			_loop_emote = ""
			_loop_stopping = false
	_shot_weight = 0.0
	_shot_both_arms = false
	if _shot_emote != "":
		_shot_t += delta
		if _shot_t >= Emotes.duration(_shot_emote):
			_shot_emote = ""
		else:
			var e := AvatarMotion.emote_pose(_shot_emote, _shot_t, look_pitch)
			_shot_weight = float(e["weight"])
			_shot_both_arms = e.has("shoulder_l")
			_blend_emote(pose, e, _shot_weight)
	return loop_weight


static func _blend_emote(pose: Dictionary, e: Dictionary, w: float) -> void:
	if w <= 0.0:
		return
	for joint: String in e:
		if joint != "weight" and pose.has(joint):
			pose[joint] = (pose[joint] as Vector3).lerp(e[joint], w)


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


## À la barre (part `helm` de l'allure) : la rame s'appuie sur la poupe, la
## main droite tient son manche, la gauche se pose sur le genou (bras
## calculés à partir des mains), en fondu avec la pose d'entrée.
func _hold_oar(helm: float, turn: float) -> void:
	_oar.visible = helm >= OAR_SHOW_WEIGHT
	if helm <= 0.001:
		return
	var u := oar_direction(turn)
	var rest := oar_rest()
	var across := Vector3.UP.cross(u).normalized()
	_oar.transform = Transform3D(Basis(across, u, across.cross(u)), rest)
	var spine := joint_transform("spine")
	var reach := (PasseurMesh.UPPER_ARM + PasseurMesh.FOREARM) * ARM_REACH
	var shoulder := spine * (_pivots["shoulder_r"] as Node3D).position
	var along := grip_along(rest, u, OAR_HAND_R, shoulder, reach)
	# Une émote permise à la barre (saluer…) lève la main de la rame (ou du
	# genou, si elle prend les deux bras).
	_reach("r", rest + u * along, ELBOW_POLE_R, spine, helm * (1.0 - _shot_weight))
	var knee := joint_transform("knee_l").origin + KNEE_HAND
	_reach("l", knee, ELBOW_POLE_L, spine, helm * (1.0 - (_shot_weight if _shot_both_arms else 0.0)))


## Il se hisse : chaque main se pose sur le bord et y reste tant que le bras y va, pendant
## que le corps monte ; ensuite elle a poussé, et le lâche.
func _hold_edge(edge: PackedVector3Array, delta: float) -> void:
	if edge.size() == 2:
		_edge = edge
	if _edge.is_empty() or not is_inside_tree():
		return
	var at := global_transform.affine_inverse() * _edge
	var spine := joint_transform("spine")
	var reach := (PasseurMesh.UPPER_ARM + PasseurMesh.FOREARM) * ARM_REACH
	var pull := Vector3.ZERO
	for i in 2:
		at[i] += Vector3.UP * EDGE_PALM
		var to := at[i] - spine * (_pivots["shoulder_" + EDGE_SIDES[i]] as Node3D).position
		var lack := to.length() - reach
		var holds := edge.size() == 2 and lack <= EDGE_HANG
		_grips[i] = move_toward(_grips[i], 1.0 if holds else 0.0, delta / (EDGE_TIMES.x if holds else EDGE_TIMES.y))
		var hangs := to.normalized() * clampf(lack, 0.0, EDGE_HANG) * smoothstep(0.0, 1.0, _grips[i])
		if hangs.length() > pull.length():
			pull = hangs
	_body.position += pull
	spine = joint_transform("spine")
	for i in 2:
		if _grips[i] > 0.0:
			_reach(EDGE_SIDES[i], at[i], EDGE_POLE * Vector3(1.0 if i == 1 else -1.0, 1.0, 1.0), spine, smoothstep(0.0, 1.0, _grips[i]))
	if _grips == Vector2.ZERO:
		_edge = PackedVector3Array()


## Où la main tient le manche (distance à l'appui `rest`, le long de `u`) :
## à `wanted` si l'épaule `shoulder` l'atteint (bras de longueur `reach`),
## sinon au point atteignable du manche le plus proche (au pire, le plus
## proche de l'épaule) : la main glisse sur le manche, elle ne le lâche pas.
static func grip_along(rest: Vector3, u: Vector3, wanted: float, shoulder: Vector3, reach: float) -> float:
	var q := rest - shoulder
	if (q + u * wanted).length() <= reach:
		return wanted
	var b := q.dot(u)
	var disc := b * b - (q.length_squared() - reach * reach)
	if disc < 0.0:
		return -b
	var t0 := -b - sqrt(disc)
	var t1 := -b + sqrt(disc)
	return t0 if absf(t0 - wanted) < absf(t1 - wanted) else t1


## Place la main `side` ("l", "r") sur `target` (repère des pieds) : bras à
## deux segments, coude du côté de `pole`, mélangé à la pose actuelle selon
## `weight`. `spine` : repère du tronc (parent des épaules).
func _reach(side: String, target: Vector3, pole: Vector3, spine: Transform3D, weight: float) -> void:
	var shoulder: Node3D = _pivots["shoulder_" + side]
	var elbow: Node3D = _pivots["elbow_" + side]
	var a := PasseurMesh.UPPER_ARM
	var b := PasseurMesh.FOREARM
	var s := spine * shoulder.position
	var to := target - s
	var d := clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
	var dir := to.normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var e := s + dir * x + bend * sqrt(maxf(a * a - x * x, 0.0))
	var y_axis := (s - e).normalized()
	var v := s + dir * d - e
	var v_perp := v - y_axis * v.dot(y_axis)
	var z_axis := -v_perp.normalized()
	var upper := Basis(y_axis.cross(z_axis), y_axis, z_axis)
	var local := (spine.basis.inverse() * upper).orthonormalized()
	shoulder.basis = shoulder.basis.orthonormalized().slerp(local, weight)
	var angle := atan2(v_perp.length(), -v.dot(y_axis))
	elbow.rotation = Vector3(lerpf(elbow.rotation.x, angle, weight), 0.0, 0.0)


## Pans de l'écharpe : chaque segment suit l'angle voulu par un ressort amorti
## (ils traînent, rebondissent et flottent au lieu de suivre d'un bloc).
func _update_scarf(delta: float, local_velocity: Vector3, pose: Dictionary) -> void:
	var parent_pitch: float = pose["root_rot"].x + pose["hips"].x + pose["spine"].x
	var steps := maxi(ceili(delta / SCARF_MAX_STEP), 1)
	var dt := delta / steps
	for i in _scarf_pivots.size():
		var target := AvatarMotion.scarf_target(local_velocity, parent_pitch, _time, _scarf_chain[i], _scarf_segment[i])
		var angle := _scarf_angle[i]
		var speed := _scarf_speed[i]
		if delta <= 0.0:
			angle = target
		for j in steps:
			speed += ((target - angle) * WS.AVATAR_SCARF_STIFFNESS - speed * WS.AVATAR_SCARF_DAMPING) * dt
			angle += speed * dt
		_scarf_angle[i] = angle
		_scarf_speed[i] = speed
		_scarf_pivots[i].rotation = Vector3(angle.x, 0.0, angle.y)
