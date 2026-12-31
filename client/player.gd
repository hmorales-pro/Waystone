class_name Player
extends CharacterBody3D
## Joueur local. Vue à la première personne par défaut ; V : troisième
## personne (automatique à la barre), P : mode photo (CameraRig).
## Contrôles : ZQSD/WASD (touches physiques), espace = sauter / nager vers le
## haut / se hisser hors de l'eau, C = plonger, Maj = courir, F = vol libre (Espace
## et C pour monter et descendre ; seulement si les règles du monde le permettent),
## R = manger (seulement là où l'appétit compte), Échap = pause.

signal landed_first_time
## Il vient de se hisser hors de l'eau.
signal hoisted
## Message à afficher au joueur (le HUD s'y abonne) : vol refusé, rien à
## manger…
signal notice_requested(text: String)
## Une émote jouée par ce joueur (son, GameSounds).
signal emoted(key: String)
## Il demande à fabriquer.
signal crafting
## Ce qu'il porte sur lui a changé (Equipment, tel que le serveur le confirme).
signal worn_changed

@export var world: World
## Serveur à qui envoyer la position (même nœud sur tous les pairs).
var server: GameServer
## Copie locale de l'inventaire (le serveur fait foi).
var inventory: Inventory
## Nœud qui contient les radeaux (pour trouver le plus proche).
var vehicles_root: Node3D
## Pseudo du joueur local (pour reconnaître son propre radeau).
var nickname := ""
## Apparence de son Passeur, vérifiée par le serveur (world_info, jalon 8) ;
## vide : l'allure de son pseudo. À régler avant d'entrer dans l'arbre.
var appearance := {}
## Radeau dont on tient la barre (confirmé par le serveur), sinon null.
var driving_raft: Raft
## Radeaux affichés (id -> Raft), ceux de la partie : on dit au serveur sur
## lequel on se tient (les autres nous y affichent).
var rafts: Dictionary = {}
## Les autres joueurs affichés (id -> RemotePlayer), ceux de la partie.
var others: Dictionary = {}
## Bases connues (même dictionnaire que la scène de partie) : id -> données.
var bases: Dictionary = {}
## Colonne du point de départ du monde : on ne fonde pas de base autour.
var world_start := Vector2i.ZERO
## Pierres de chemin reçues du serveur (même objet que la scène de partie) :
## pas de prédiction dans une zone protégée (le serveur y refuse tout).
## Les grandes créatures de ce monde, ou null.
var great_field: GreatField
var waystones := Waystones.from_network(null)
## Ce qu'il sait des pierres de passage, donné par la partie ; et la case de celle à côté de
## laquelle un passage vient de le poser (null : aucun).
var passages: PassageBook
var landing: Variant = null
## La pierre où l'on a demandé d'aller, jusqu'au prochain déplacement par le serveur.
var _asked_travel: Variant = null

## E en visant un totem : ouvrir le panneau de sa base.
signal base_panel_requested(base_id: int)
## E en visant une pierre de passage qui mène à plusieurs lieux (sa case) : la liste.
## `from` : la case d'une pierre de passage, ou la clé d'une pierre de chemin.
signal places_requested(from: Variant)
## E en visant une pierre de chemin rallumée (relire son fragment) ou la
## Pierre-Mère (l'écouter) : une carte de texte, chez soi seulement.
signal text_card_requested(title: String, text: String)

## Relecture d'une pierre rallumée autrefois (adoptée : son fragment n'est
## pas connu).
const FADED_FRAGMENT_TEXT := "Rallumée autrefois. Les mots gravés se sont effacés."
## Touche « eat » sans rien à manger dans le sac.
const NOTHING_TO_EAT := "Rien à manger dans ton sac."
const TOTEM_NEAR_BASE := "Trop près de « %s » pour un autre totem."
const TOTEM_NEAR_STONE := "Trop près d'une pierre de chemin pour un totem."
const TOTEM_ON_RAFT := "Un radeau est là : pas de place pour un totem."
const PASSAGE_ON_RAFT := "Un radeau est là : pas de place pour une pierre."
const TOTEM_ENOUGH := "Tu as déjà %d bases : retire un totem pour en fonder une autre."

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interaction: BlockInteraction = $Head/Camera3D/BlockInteraction

## Son propre Passeur : invisible en vue subjective, il ne projette que son
## ombre (on se voit à l'ombre du soir) ; visible en troisième personne et en
## photo (CameraRig). Animé comme les autres, d'après le mouvement du joueur ;
## ses gestes et ses émotes partent dès la demande au serveur.
var avatar: Passeur
## Caméras : la caméra de tête (camera) reste l'œil ; CameraRig a la sienne
## pour la troisième personne et le mode photo.
var camera_rig: CameraRig
## Bras droit en vue subjective (enfant de la caméra de tête).
var arms: FirstPersonArms
## Ciel du joueur (soleil, lune) : lu pour la lumière des bras.
var sky: SkyController
## Lumière autour de l'œil (light_exposure) : relevée de temps en temps pour
## éclairer les bras, qui ne reçoivent pas d'ombre.
var _exposure := {"sun_visible": true, "covered": false}
var _cover_timer := 0.0
var flying := false
## Règles du monde reçues du serveur (set_rules) : Balade tant qu'on ne les
## connaît pas. Le serveur fait foi (il bride aussi la vitesse sans vol libre).
var rules := WorldRules.new()
## Appétit reçu du serveur (receive_body) : le ventre vide, on ne court plus
## (can_sprint). Sans effet dans un monde où il ne compte pas.
var appetite: float = WS.BODY_APPETITE_MAX
## Dernier refus du vol affiché (ms) : pas un message par appui sur F.
var _fly_refused_ms := -1
var in_water := false
## Il a plongé : l'eau ne le ramène plus à la surface d'elle-même (_swim).
var diving := false
## Depuis quand il regarde le fond en avançant, à la surface (s).
var _dive_hold := 0.0
## Il se hisse hors de l'eau, null sinon ; le bord devant lui, s'il y en a un à prendre
## (l'aide le dit), cherché de temps en temps.
var hoist: Hoist = null
## Ses bottes de marche, s'il en porte (affichage et geste chez lui seul).
var boots := Boots.new()
const BOOTS_OPTION := "bottes"
var ledge: Hoist = null
var _ledge_timer := 0.0
var _ledge_for := 0.0 # depuis combien de secondes un bord se prend (_time_ledge)
var _no_ledge_for := 0.0 # et depuis combien aucun, les pieds dans l'eau
## Le radeau où Espace vient de le faire monter, encore à une brassée : il y nage, pendant
## _boarding_left secondes au plus. Espace, tenu depuis le pont d'où il saute, n'y ramène pas.
var _boarding: MobileStructure = null
var _boarding_left := 0.0
var _up_in_water := false
## Espace tenu pendant qu'il se hisse : il ne saute pas en arrivant, tant qu'on ne l'a pas lâché.
var _jump_spent := false
var _pushing := 0.0
## Son souffle, et s'il n'y a que de l'eau entre lui et la surface.
var breath := Breath.new()
## La pause est ouverte (Hud).
var paused := false
var _clear_above := true
var _above_timer := 0.0
## Tant que le terrain sous le joueur n'est pas chargé, il reste figé en l'air.
var waiting_for_terrain := true
## Radeau où le serveur nous a posés (null : à terre), et notre place à bord, le temps
## que le terrain soit là.
var _berth_raft: MobileStructure = null
var _berth := Vector3.ZERO
var _landed_once := false
## Radeau qui le portait encore au dernier pas : qui en saute, ou descend d'un toit,
## garde son élan jusqu'en bas.
var _carrier: MobileStructure = null
var _off_ticks := 0 # pas de suite, debout ailleurs que sur lui (_stands_elsewhere)
## Lit où il est couché (son adresse, core/bed.gd ; vide : debout), où il était avant
## (repère de ce lit ; null : nulle part où revenir), depuis quand, et s'il s'y est
## pelotonné.
var _bed := []
var _bed_from: Variant = null
var _bed_yaw := 0.0
var _rest_time := 0.0
var _curled := false
## Son chez-soi à bord, d'après la partie : [id du radeau (0 : à terre), couchette].
var home_getter: Callable
var _report_timer := 0.0
## Dernières consignes envoyées au serveur quand on tient la barre.
var _sent_throttle := 0.0
var _sent_turn := 0.0
var _input_resend_timer := 0.0
## À la barre : la lâcher maintenant, c'est se laisser porter (il avance, la touche tenue),
## sinon jeter l'ancre. L'aide le dit, E l'envoie : une seule réponse pour les deux.
var lets_drift := false
var _headway := 0.0 # vitesse vue vers l'avant, lissée : un état en retard ne la coupe pas
const HEADWAY_FOLLOW := 6.0
const WALK_KEYS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back"]
## Les touches de déplacement tenues à la barre. Lâcher la barre en avançant, c'est garder le
## doigt sur l'une d'elles : si elle le faisait marcher aussitôt, il irait droit à l'eau.
var _helm_keys: Array[StringName] = []
## Cap du radeau à la barre à l'image précédente, et virage lissé (avatar).
var _helm_last_yaw := 0.0
var _helm_turn := 0.0
var _was_at_helm := false
## Regard (tangage, cap) laissé à l'image d'avant en se tournant vers la proue ; infini :
## il ne tourne pas (_look_ahead).
var _look_turned := Vector2.INF
## Dernière émote jouée (ms ; -1 : aucune) : au plus une par
## WS.EMOTE_MIN_INTERVAL, comme le vérifie le serveur.
var _last_emote_ms := -1
## Roue des émotes du HUD (Hud.setup) : ouverte, ni casser ni poser.
var emote_wheel: EmoteWheel
## Commandes ignorées jusqu'à cette heure (ms ; pause_controls) : écran de
## l'évanouissement.
var _controls_paused_until_ms := -1
## Le voile de l'arrivée cache le pays (scenes/game.gd) : rien à faire à l'aveugle.
var veiled := false
## Offrandes demandées au serveur (tests).
var offers_sent := 0
## Pente trop raide pour monter : dit, une fois de temps en temps.
const STEEP_TEXT := "Trop raide pour monter : contourne, ou creuse-toi des marches."
var _steep := SteepWatch.new()


func _ready() -> void:
	head.position.y = WS.PLAYER_EYE_HEIGHT
	$VoxelViewer.view_distance = WS.VIEW_DISTANCE
	var capsule: CapsuleShape3D = $CollisionShape3D.shape
	capsule.radius = WS.PLAYER_RADIUS
	capsule.height = WS.PLAYER_HEIGHT
	$CollisionShape3D.position.y = WS.PLAYER_HEIGHT / 2.0
	interaction.player = self
	if VisualSettings.relief():
		floor_max_angle = deg_to_rad(WS.RELIEF_FLOOR_ANGLE)
		floor_snap_length = WS.RELIEF_FLOOR_SNAP
	avatar = Passeur.new()
	avatar.name = "Passeur"
	avatar.setup(Appearance.sanitize(appearance, nickname))
	avatar.set_shadow_mode(GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	add_child(avatar)
	interaction.action_sent.connect(avatar.play_gesture)
	arms = FirstPersonArms.new()
	arms.setup(avatar.appearance)
	camera.add_child(arms)
	interaction.action_sent.connect(func(gesture: int) -> void: arms.play_gesture(gesture, interaction.gesture_tool))
	interaction.selection_changed.connect(func(_slot: int) -> void: arms.start_switch())
	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	camera_rig.player = self
	add_child(camera_rig)
	camera_rig.load_preferences()
	var session := get_node_or_null("/root/Session")
	boots.on = session == null or session.get_option(BOOTS_OPTION, true) != false
	set_mouse_captured(true)


## Vrai en mode photo : le Passeur ne bouge plus, les touches du jeu sont
## gardées par CameraRig.
func is_photo_mode() -> bool:
	return camera_rig != null and camera_rig.mode == CameraRig.Mode.PHOTO


## Évanoui (Game.receive_fainted) : pendant `seconds`, toutes les commandes du
## jeu sont ignorées (déplacement, saut, regard, casser, poser, barre, panneaux,
## vues) ; une touche ou un bouton tenu ne fait rien. Il tombe encore s'il est
## en l'air, et sa position part toujours au serveur. Seule la pause reste.
func pause_controls(seconds: float) -> void:
	_controls_paused_until_ms = Time.get_ticks_msec() + int(ceilf(maxf(seconds, 0.0) * 1000.0))


## Vrai tant que les commandes sont ignorées (pause_controls, ou le voile de
## l'arrivée devant les yeux).
func controls_paused() -> bool:
	return veiled or Time.get_ticks_msec() < _controls_paused_until_ms


## Anime son Passeur et ses bras d'après son propre mouvement ; à la barre,
## la troisième personne est forcée.
func _process(delta: float) -> void:
	if avatar == null or delta <= 0.0:
		return
	var at_helm := driving_raft != null and is_instance_valid(driving_raft)
	camera_rig.set_reason(CameraRig.REASON_HELM, at_helm)
	# Assis, allongé : on se voit, en troisième personne, jusqu'au premier pas
	# (le Passeur arrête lui-même l'émote : AvatarMotion.emote_should_stop).
	camera_rig.set_reason(CameraRig.REASON_EMOTE, avatar.current_loop_emote() != "")
	var raft_yaw := 0.0
	if at_helm:
		# Assis à la place du barreur, à chaque image, comme les autres le
		# voient (RemotePlayer._process) : le radeau a pu bouger depuis le
		# dernier pas de physique du joueur (_drive), et le Passeur, la
		# caméra et son ombre resteraient en arrière, à l'eau derrière la poupe.
		global_position = driving_raft.seat_global_position()
		raft_yaw = driving_raft.global_rotation.y
		if not _was_at_helm:
			_helm_last_yaw = raft_yaw
		_look_ahead(raft_yaw, delta)
		_helm_turn = lerpf(_helm_turn, clampf(angle_difference(_helm_last_yaw, raft_yaw) / delta
			/ WS.AVATAR_HELM_FULL_TURN, -1.0, 1.0), 1.0 - exp(-WS.AVATAR_VELOCITY_SMOOTHING * delta))
		_helm_last_yaw = raft_yaw
	else:
		_helm_turn = 0.0
	_was_at_helm = at_helm
	_ride(delta)
	avatar.set_held(interaction.held_entry())
	var edge := hoist.hands() if hoist != null else PackedVector3Array()
	avatar.update_motion(delta, {
		"velocity": Vector3.ZERO if at_helm or waiting_for_terrain else velocity,
		"on_ground": waiting_for_terrain or is_resting() or is_on_floor(),
		"in_water": in_water,
		"climbs": hoist != null,
		"edge": edge,
		"at_helm": at_helm,
		"look_pitch": head.rotation.x,
		"look_yaw": rotation.y,
		"helm_yaw": raft_yaw,
		"turn": _helm_turn,
	})
	if arms.is_visible_in_tree():
		_cover_timer -= delta
		if _cover_timer <= 0.0:
			_cover_timer = WS.FP_ARMS_COVER_INTERVAL
			_exposure = light_exposure()
		arms.set_held(interaction.held_entry())
		arms.update_motion(delta, {
			"velocity": Vector3.ZERO if at_helm or waiting_for_terrain else velocity,
			"on_ground": waiting_for_terrain or is_on_floor(),
			"in_water": in_water,
			"flying": flying,
			"hoist": hoist.part() if hoist != null else 0.0,
			"edge": edge,
			"view": camera.global_transform,
			"look": camera_rig.look_far,
			"sun_direction": sun_direction(),
			"sun_visible": _exposure["sun_visible"],
			"covered": _exposure["covered"],
		})


## Ce dont la houle écarte de sa place le radeau où l'on est (MobileStructure.lift_at),
## suivi en douceur : on ne saute pas en montant à bord. L'œil monte et descend avec le
## pont mais ne penche JAMAIS : l'horizon reste droit, c'est le radeau qui bouge dessous.
## La caméra de troisième personne, elle, ne suit pas (CameraRig._follow part de head).
var _lift := Vector3.ZERO

func _ride(delta: float) -> void:
	var raft: MobileStructure = driving_raft if driving_raft != null and is_instance_valid(driving_raft) \
		else (rafts.get(_bed[0]) if is_resting() else carrier_under())
	var wanted := Vector3.ZERO
	var lying := false
	var follow := 1.0 - exp(-WS.SWELL_FOLLOW * delta)
	if hoist != null and hoist.aboard and is_instance_valid(hoist.raft):
		# Il se hisse : à la fin du geste, ses pieds sont sur le bois tel qu'il se voit.
		wanted = hoist.raft.lift_at(hoist.landing())
		follow = maxf(follow, hoist.part())
	elif raft != null and is_instance_valid(raft):
		wanted = raft.lift_at(raft.global_transform.affine_inverse() * global_position)
		lying = is_resting() or driving_raft != null
	_lift = _lift.lerp(wanted, follow)
	if _lift.length_squared() < 1e-8 and wanted == Vector3.ZERO:
		_lift = Vector3.ZERO
	var here := global_basis.inverse()
	avatar.position = here * _lift
	camera.position = head.basis.inverse() * (here * _lift)
	# Couché ou assis à la barre, il penche avec son lit ou son banc ; debout, il se tient droit.
	avatar.lean(here * (raft.global_basis * raft.sway.basis * raft.global_basis.inverse()) * global_basis if lying else Basis.IDENTITY)


## La barre prise, souvent en regardant la poupe : le regard se tourne vers la proue, une
## fois. Qui le tourne pendant ce temps le garde.
func _look_ahead(raft_yaw: float, delta: float) -> void:
	var look := Vector2(head.rotation.x, rotation.y)
	if not _was_at_helm:
		_look_turned = look
	# Au passage du demi-tour, Godot relit le même cap avec l'autre signe.
	if not is_equal_approx(look.x, _look_turned.x) or absf(angle_difference(look.y, _look_turned.y)) > WS.RAFT_HELM_LOOK_KEPT:
		_look_turned = Vector2.INF
		return
	var w := 1.0 - exp(-WS.RAFT_HELM_LOOK_TURN * delta)
	look = Vector2(lerpf(look.x, WS.RAFT_HELM_PITCH, w), lerp_angle(look.y, raft_yaw, w))
	head.rotation.x = look.x
	rotation.y = look.y
	var there := absf(angle_difference(look.y, raft_yaw)) < 0.01 and absf(look.x - WS.RAFT_HELM_PITCH) < 0.01
	_look_turned = Vector2.INF if there else look


## Direction vers le soleil (monde) : celle de la lumière du ciel.
func sun_direction() -> Vector3:
	if sky != null and sky.sun != null:
		return sky.sun.global_basis.z.normalized()
	return Vector3.UP


## Lumière que le monde reçoit à l'œil, pour les bras : sun_visible (aucun
## bloc ne cache le soleil à l'œil, ou le soleil ne fait pas d'ombre en ce
## moment : le sol non plus n'en reçoit pas) et covered (is_covered).
func light_exposure() -> Dictionary:
	var sun_visible := true
	if sky != null and sky.sun != null and sky.sun.visible and sky.sun.shadow_enabled:
		sun_visible = not is_blocked_towards(sun_direction(), WS.FP_ARMS_COVER_HEIGHT)
	return {"sun_visible": sun_visible, "covered": is_covered()}


## Vrai si un bloc qui fait de l'ombre (plein, pas transparent) est sur le
## rayon partant de l'œil dans la direction `dir`, à moins de `length` blocs.
func is_blocked_towards(dir: Vector3, length: float) -> bool:
	if world == null or not world.is_ready_for_play() or dir.length_squared() < 0.000001:
		return false
	var eye := head.global_position
	var step := dir.normalized() * WS.FP_ARMS_RAY_STEP
	var last := Vector3i(eye.floor())
	for i in range(1, int(length / WS.FP_ARMS_RAY_STEP) + 1):
		var cell := Vector3i((eye + step * i).floor())
		if cell == last:
			continue
		last = cell
		var id := world.get_block(cell)
		if Blocks.is_solid(id) and not Blocks.get_def(id)["transparent"]:
			return true
	return false


## Vrai si un bloc plein est au-dessus de l'œil (au plus
## WS.FP_ARMS_COVER_HEIGHT blocs) : toit, voûte, feuillage.
func is_covered() -> bool:
	if world == null or not world.is_ready_for_play():
		return false
	var eye := Vector3i(head.global_position.floor())
	for dy in range(1, WS.FP_ARMS_COVER_HEIGHT + 1):
		if Blocks.is_solid(world.get_block(eye + Vector3i(0, dy, 0))):
			return true
	return false


## Ce dont la souris tourne le regard (radians), en pixels de l'écran : la taille
## de l'interface (ScreenScale) n'y change rien.
static func look_turn(event: InputEventMouseMotion) -> Vector2:
	return event.screen_relative * WS.PLAYER_MOUSE_SENSITIVITY


func _unhandled_input(event: InputEvent) -> void:
	if is_photo_mode() or controls_paused():
		return
	if event is InputEventMouseMotion and is_mouse_captured():
		var turn := look_turn(event) * camera_rig.look_scale()
		rotate_y(-turn.x)
		head.rotate_x(-turn.y)
		head.rotation.x = clampf(head.rotation.x, -PI / 2.0 + 0.01, PI / 2.0 - 0.01)
		return
	if not keys_active():
		return
	if event.is_action_pressed("toggle_fly"):
		toggle_fly()
	elif event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("summon_raft"):
		summon_raft()
	elif event.is_action_pressed("go_home"):
		go_home()
	elif event.is_action_pressed("eat"):
		eat()


## Règles du monde reçues : sans vol libre, on se pose.
func set_rules(r: WorldRules) -> void:
	rules = r if r != null else WorldRules.new()
	if not rules.free_flight():
		flying = false


## F : vol libre, si les règles du monde le permettent ; sinon un message
## (au plus un par WS.NOTIFICATION_DURATION). Renvoie vrai si le vol a changé.
func toggle_fly() -> bool:
	if not rules.free_flight():
		flying = false
		var now := Time.get_ticks_msec()
		if _fly_refused_ms < 0 or now - _fly_refused_ms >= WS.NOTIFICATION_DURATION * 1000.0:
			_fly_refused_ms = now
			notice_requested.emit(flight_refused_text(rules))
		return false
	flying = not flying
	return true


## Message quand F est refusé : « Le vol libre n'est pas permis dans ce
## monde (règles : Voyage). »
static func flight_refused_text(r: WorldRules) -> String:
	return "Le vol libre n'est pas permis dans ce monde (règles : %s)." % r.display_name()


## E : lâcher la barre, sinon gérer la base du totem visé, sinon la pierre
## de chemin visée (offrande, relecture, écoute), sinon la pierre de passage visée,
## sinon approcher la main de la bête visée, sinon s'allonger sur la couchette visée (à bord, en faire d'abord son
## chez-soi), sinon prendre la barre que l'on a sous la main (même ordre que l'aide du
## HUD, Hud.hint_text).
func interact() -> void:
	if hoist != null:
		return # ses mains sont prises : la barre, un lit, une bête attendent qu'il soit monté
	if is_resting():
		_get_up()
		return
	if driving_raft == null:
		var base := targeted_base()
		if not base.is_empty():
			base_panel_requested.emit(int(base["id"]))
			return
		if interact_with_stone() or interact_with_passage():
			return
		if interaction.tend_beast():
			return
		var aimed := aimed_bed()
		if not aimed.is_empty() and rests_there(aimed):
			var bed := free_bed(aimed)
			if bed.is_empty():
				notice_requested.emit(bed_refusal(aimed))
			else:
				_lie_down(bed)
			return
		if not aimed.is_empty():
			server.request_home_aboard.rpc_id(WS.SERVER_PEER_ID, aimed[0], aimed[1], global_position)
			return
	toggle_helm()


# --- Se coucher ------------------------------------------------------------------------------
# Ici, il s'allonge (l'émote WS.REST_EMOTE), rien de plus. S'il dort, si la nuit passe, et ce
# qu'on lui en dit : le serveur, qui regarde lui-même où il est (NightKeeper). Un lit se
# désigne par son adresse (core/bed.gd), à terre comme à bord.

## Le lit visé, [] si l'on n'en vise pas.
func aimed_bed() -> Array:
	var raft := interaction.target_raft
	var bed := [Bed.ASHORE, interaction.target] if raft == null else [raft.raft_id, interaction.raft_cell]
	return bed if server != null and bed[1] != null and Blocks.is_home(_blocks_by(bed).call(bed[1])) else []


## Vrai si, visant ce lit, on s'allonge : à terre, toujours ; à bord, sur son chez-soi, ou
## sur celui d'un radeau dont on n'est pas de l'équipage. Un autre devient d'abord son
## chez-soi.
func rests_there(bed: Array) -> bool:
	return bed[0] == Bed.ASHORE or not is_crew_of(rafts[bed[0]]) or home_getter.is_valid() and home_getter.call() == bed


func is_resting() -> bool:
	return not _bed.is_empty()


## Ce que porte chaque case autour du lit `bed`, dans son repère.
func _blocks_by(bed: Array) -> Callable:
	return world.get_block if bed[0] == Bed.ASHORE else (rafts[bed[0]] as Raft).structure.get_block


## Le repère de ses cases : le monde, ou celles du radeau, là où il est à ce pas.
func _frame_of(bed: Array) -> Transform3D:
	if bed[0] == Bed.ASHORE:
		return Transform3D.IDENTITY
	var raft: Raft = rafts[bed[0]]
	return raft.next_transform.translated_local(raft.cell_offset())


## Où l'on se couche quand on vise le lit `bed` : deux bout à bout n'ont qu'un oreiller, à
## l'avant ; quelqu'un y est, l'autre bout est encore une place. [] : nulle part.
func free_bed(bed: Array) -> Array:
	for cell: Vector3i in [bed[1] + Vector3i.FORWARD, bed[1]]:
		if Bed.is_open(cell, _blocks_by(bed)) and sleeper_in([bed[0], cell]) == "":
			return [bed[0], cell]
	return []


## Pourquoi l'on ne peut pas s'y coucher ("" : on le peut).
func bed_refusal(bed: Array) -> String:
	if not free_bed(bed).is_empty():
		return ""
	var there := sleeper_in(bed)
	return NightRest.TAKEN_TEXT % there if there != "" else Bed.COVERED_TEXT


## Pseudo de qui est déjà couché dans le lit `bed`, ou "".
func sleeper_in(bed: Array) -> String:
	for id: int in others:
		if (others[id] as RemotePlayer).bed() == bed:
			return others[id].nickname
	return ""


func _lie_down(bed: Array) -> void:
	flying = false
	in_water = false
	_bed_from = _frame_of(bed).affine_inverse() * global_position
	if bed[0] == Bed.ASHORE:
		if carrier_under() != null: # le temps de dormir, il aura pu dériver
			_bed_from = null
		_carrier = null
	_bed = bed
	_bed_yaw = _frame_of(bed).basis.get_euler().y
	_rest_time = 0.0
	_curled = false
	head.position.y = WS.REST_EYE_HEIGHT
	# Il dort la tête à l'avant ; on le regarde de là où la caméra a la place.
	var from := clear_side(_is_full_by.bind(bed), bed[1])
	rotation.y = _bed_yaw + atan2(from.x, from.z)
	head.rotation.x = WS.REST_PITCH
	avatar.turn_body(_bed_yaw + PI / 2.0)


## Vrai si la case `cell`, près du lit `bed`, se voit pleine.
func _is_full_by(cell: Vector3i, bed: Array) -> bool:
	return world.is_solid_seen(Vector3(cell) + Vector3.ONE * 0.5) if bed[0] == Bed.ASHORE \
		else Blocks.is_solid(_blocks_by(bed).call(cell))


## D'où regarder qui est couché en `bed` : le côté le plus dégagé à la hauteur de ses
## yeux, au-dessus du lit (un établi contre lui n'y gêne pas) ; d'un flanc plutôt que des
## pieds ou de la tête, à égalité. `is_full(case)` : ce qui bouche la vue.
static func clear_side(is_full: Callable, bed: Vector3i) -> Vector3i:
	var best := Vector3i.RIGHT
	var most := -1
	for side: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD]:
		var clear := 0
		while clear < WS.REST_CLEAR_CELLS and not is_full.call(bed + Vector3i.UP + side * (clear + 1)):
			clear += 1
		if clear > most:
			best = side
			most = clear
	return best


## Vrai si le radeau du lit où il est couché n'est plus là.
func _bed_is_gone() -> bool:
	return _bed[0] != Bed.ASHORE and not is_instance_valid(rafts.get(_bed[0]))


## Allongé, il reste sur son lit (et suit son radeau) jusqu'au premier pas, ou au premier
## geste, qui arrête l'émote ; ou si le lit s'en va, ou si l'on pose quelque chose dessus.
func _rest(captured: bool, delta: float) -> void:
	if _bed_is_gone() or not Bed.is_open(_bed[1], _blocks_by(_bed)) \
			or captured and (Input.get_vector("move_left", "move_right", "move_forward", "move_back") != Vector2.ZERO
				or Input.is_action_pressed("jump")) \
			or _curled and avatar.current_loop_emote() != WS.REST_EMOTE:
		_get_up()
		return
	var frame := _frame_of(_bed)
	velocity = Vector3.ZERO
	global_position = frame * Bed.lying_in(_bed[1])
	var yaw := frame.basis.get_euler().y
	rotation.y += angle_difference(_bed_yaw, yaw)
	_bed_yaw = yaw
	avatar.turn_body(yaw + PI / 2.0)
	_rest_time += delta
	if not _curled and _rest_time >= WS.REST_SETTLE:
		_curled = emote(WS.REST_EMOTE) == ""
		_rest_time = 0.0 if _curled else _rest_time
	elif _curled and _rest_time >= WS.REST_REPEAT:
		_rest_time = 0.0
		server.request_emote.rpc_id(WS.SERVER_PEER_ID, WS.REST_EMOTE)


## Debout, là où il était avant s'il y tient encore, sinon au plus près du lit.
func _get_up() -> void:
	if _bed[0] == Bed.ASHORE:
		global_position = _place_ashore()
	elif not _bed_is_gone():
		var raft: Raft = rafts[_bed[0]]
		var from: Vector3 = _bed_from + raft.cell_offset()
		var place: Variant = raft.shape.place_at(from)
		global_position = raft.next_transform * (place if place != null else from)
	_leave_bed()


## Où se relever d'un lit à terre ; sur lui, s'il n'y a de place nulle part.
func _place_ashore() -> Vector3:
	if _bed_from != null:
		if world.get_block(Vector3i((_bed_from as Vector3).floor())) == Blocks.WATER:
			return _bed_from # il nageait
		var y := _footing(_bed_from)
		var back := Vector3(_bed_from.x, y, _bed_from.z)
		if not is_nan(y) and _has_room(back):
			return back
	var cell: Variant = Bed.way_out(_bed[1], world.get_block)
	return Vector3(cell.x + 0.5, world.feet_y(cell.x + 0.5, cell.z + 0.5, cell.y), cell.z + 0.5) if cell != null else global_position


## Hauteur de ce qui le portait en `at` : le sol sous le milieu du corps ou, au bord d'un
## étage ou d'un ponton, ce que ses pieds touchent encore. NAN : rien.
func _footing(at: Vector3) -> float:
	var best := NAN
	var r := WS.PLAYER_RADIUS * WS.BODY_FOOT_SPREAD
	for off: Vector3 in [Vector3.ZERO, Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(-r, 0, r), Vector3(r, 0, r)]:
		var y := world.nearest_stand(at + off)
		if y <= at.y + WS.RELIEF_HALF_STEP and (is_nan(best) or y > best + WS.RELIEF_HALF_STEP):
			best = y
	return best


## Vrai si le corps tient debout, les pieds en `feet` : rien de plein à ses flancs ni à sa
## tête (en bas, la pente a le droit de le toucher).
func _has_room(feet: Vector3) -> bool:
	var r := WS.PLAYER_RADIUS * WS.BODY_FOOT_SPREAD
	for y: float in [WS.PLAYER_HEIGHT * 0.5, WS.PLAYER_HEIGHT]:
		for x: float in [-r, r]:
			for z: float in [-r, r]:
				if world.is_solid_seen(feet + Vector3(x, y, z)):
					return false
	return true


func _leave_bed() -> void:
	if not is_resting():
		return
	_bed = []
	head.position.y = WS.PLAYER_EYE_HEIGHT
	avatar.stop_emote()
	# Debout au même endroit, sur son lit, rien d'autre ne le dirait au serveur.
	if _curled and server != null:
		server.request_emote.rpc_id(WS.SERVER_PEER_ID, "")


## Pierre de chemin dont on vise la colonne (socle compris) : sa clé ;
## WS.MOTHER_KEY pour un bloc de la Pierre-Mère (fondation sous le socle
## comprise) ; "" sinon.
func targeted_stone() -> String:
	var t: Variant = interaction.target
	if t == null or waystones == null:
		return ""
	var key := waystones.stone_at_column(t)
	if key.is_empty() and (waystones.is_mother_block(t) or (waystones.is_under_mother(t)
			and world != null and world.get_block(t) == Blocks.WAYSTONE_FOOT)):
		return WS.MOTHER_KEY
	return key


## E sur une pierre visée : endormie, l'offrande (demandée au serveur, rien
## de prédit) ; rallumée, relire son fragment ; la Pierre-Mère, l'écouter
## (read_stone) ; ou, si elle mène à une autre (option du monde), « Où aller ? ». Un bloc de pierre absent de la
## liste reçue (pierres sans état chez l'hôte, pierre d'un pack absent) part
## aussi au serveur, qui explique. Vrai si une pierre était visée.
func interact_with_stone() -> bool:
	var t: Variant = interaction.target
	if t == null:
		return false
	var key := targeted_stone()
	if key.is_empty():
		if world != null and Waystones.is_stone_block(world.get_block(t)):
			offer(t)
			return true
		return false
	if key != WS.MOTHER_KEY and not (waystones.stones[key] as Waystones.Stone).lit:
		offer(t)
	elif stone_leads_on(key):
		places_requested.emit(key)
	else:
		read_stone(key)
	return true


## Vrai si la pierre de chemin `key` mène à une autre (PassageBook.stone_places).
func stone_leads_on(key: String) -> bool:
	return passages != null and not passages.stone_places(key).is_empty()


## Relire la pierre rallumée `key`, ou écouter la Pierre-Mère (cartes de texte, chez soi
## seulement).
func read_stone(key: String) -> void:
	if key == WS.MOTHER_KEY:
		text_card_requested.emit(CarnetContent.name_of(Journal.PIERRES, WS.MOTHER_KEY), waystones.mother_words())
		return
	var s: Waystones.Stone = waystones.stones[key]
	if s.fragment.is_empty():
		text_card_requested.emit(Waystones.stone_name(s), FADED_FRAGMENT_TEXT)
	else:
		text_card_requested.emit(CarnetContent.name_of(Journal.FRAGMENTS, s.fragment),
			CarnetContent.text_of(Journal.FRAGMENTS, s.fragment))


## Offrande à la pierre dont la colonne contient `cell` : on se lève (fin de
## l'émote), puis le serveur décide. Pas de prédiction : l'inventaire et la
## pierre changent à sa réponse ; le geste se joue s'il l'accepte
## (play_offer_gesture).
func offer(cell: Vector3i) -> void:
	if avatar != null:
		avatar.stop_emote()
	offers_sent += 1
	if server != null:
		server.request_offer.rpc_id(WS.SERVER_PEER_ID, cell, global_position)


## L'offrande est acceptée (receive_waystone(…, "lit") à son nom) : le
## Passeur et ses bras posent.
func play_offer_gesture() -> void:
	if avatar != null:
		avatar.play_gesture(WS.GESTURE_PLACE)
	if arms != null:
		arms.play_gesture(WS.GESTURE_PLACE)


## La pierre de passage visée (sa case), null si l'on n'en vise pas.
func targeted_passage() -> Variant:
	var t: Variant = interaction.target
	return t if t != null and world != null and passages != null and Blocks.is_passage(world.get_block(t)) else null


## E sur une pierre de passage visée : on part, s'il n'y a qu'un lieu où aller ; sinon la
## liste. Celle qui ne mène nulle part ne fait rien, l'aide dit pourquoi
## (PassageBook.at_stone). Vrai si une pierre était visée.
func interact_with_passage() -> bool:
	var from: Variant = targeted_passage()
	if from == null:
		return false
	var answer := passages.at_stone(from, eye_position())
	if answer.has("go"):
		travel(from, answer["go"])
	elif answer.has("choose"):
		places_requested.emit(from)
	return true


func eye_position() -> Vector3:
	return global_position + Vector3.UP * WS.PLAYER_EYE_HEIGHT


## Passer de la pierre `from` (sa case, ou la clé d'une pierre de chemin) au lieu `place`
## (Passages) : seulement une demande, le serveur
## vérifie tout, puis nous pose là-bas (teleport) ou dit pourquoi non.
func travel(from: Variant, place: Dictionary) -> void:
	if avatar != null:
		avatar.stop_emote()
	if server == null:
		return
	_asked_travel = place["at"] # avant de demander : chez l'hôte, la réponse vient aussitôt
	if place["kind"] == Passages.KIND_STONE:
		server.request_waystone_travel.rpc_id(WS.SERVER_PEER_ID, from, place["key"], global_position)
	else:
		server.request_passage.rpc_id(WS.SERVER_PEER_ID, from, place["id"], global_position)


## Un passage demandé, refusé ou tu, n'a plus de réponse à attendre : le déplacement qui vient
## n'est pas le sien, même s'il pose tout près de cette pierre.
func forget_travel() -> void:
	_asked_travel = null


## Base dont on vise le totem, ou {}.
func targeted_base() -> Dictionary:
	var t: Variant = interaction.target
	if t == null:
		return {}
	for id: int in bases:
		if bases[id]["totem"] == t:
			return bases[id]
	return {}


## Base dont la zone contient la position du joueur, ou {}.
func current_base() -> Dictionary:
	return base_at(floori(global_position.x), floori(global_position.z))


## Base dont la zone contient la colonne (x, z), ou {}.
func base_at(x: int, z: int) -> Dictionary:
	for id: int in bases:
		if BaseZone.contains(bases[id]["totem"], x, z):
			return bases[id]
	return {}


## Pourquoi un totem ne tiendrait pas en `pos`, autant que ce joueur le sait
## (GameServer.handle_place et BaseManager.creation_refusal décident) ; "" : une base
## peut s'y fonder.
func totem_refusal(pos: Vector3i) -> String:
	if raft_fills(pos):
		return TOTEM_ON_RAFT
	var steps := BaseZone.steps_from_spawn(pos, world_start)
	if steps > 0:
		return GameServer.refusal_text(BaseZone.too_close_text(steps))
	if bases.values().filter(is_owner_of).size() >= WS.BASE_MAX_PER_PLAYER:
		return TOTEM_ENOUGH % WS.BASE_MAX_PER_PLAYER
	for id: int in bases:
		if BaseZone.overlaps(bases[id]["totem"], pos):
			return TOTEM_NEAR_BASE % bases[id]["name"]
	var zone := BaseZone.rect(pos)
	if great_field != null:
		for kept: Array in great_field.kept_columns():
			if zone.intersects(kept[0]):
				return GameServer.refusal_text(kept[1])
	for g in waystones.guard_rects():
		if zone.intersects(g):
			return TOTEM_NEAR_STONE
	return ""


## Pourquoi le bloc `id` ne tiendrait pas en `pos`, quand il demande plus que la place d'un
## bloc (un totem, une pierre de passage), autant que ce joueur le sait ; "" : il s'y pose.
func placement_refusal(id: int, pos: Vector3i) -> String:
	if id == Blocks.TOTEM:
		return totem_refusal(pos)
	if not Blocks.is_passage(id) or passages == null:
		return ""
	return PASSAGE_ON_RAFT if raft_fills(pos) else passages.placement_refusal(pos)


## Vrai si un radeau remplit la case `cell` du monde : rien ne s'y pose
## (VehicleManager.occupies_block, vu d'ici).
func raft_fills(cell: Vector3i) -> bool:
	for id: int in rafts:
		var raft: Raft = rafts[id]
		if is_instance_valid(raft) and Raft.fills(raft.next_transform.origin, raft.next_transform.basis.get_euler().y, raft.shape, cell):
			return true
	return false


## Vrai si le joueur local est propriétaire ou invité de la base `base`.
func is_member_of(base: Dictionary) -> bool:
	if is_owner_of(base):
		return true
	var key := Nickname.key_of(nickname)
	for g: String in base.get("guests", []):
		if Nickname.key_of(g) == key:
			return true
	return false


func is_owner_of(base: Dictionary) -> bool:
	return Nickname.key_of(str(base.get("owner_name", ""))) == Nickname.key_of(nickname)


## Vrai si l'on est de l'équipage de `raft` (BaseManager.is_crew, vu d'ici) : on peut
## bâtir à bord. Seulement pour l'affichage : le serveur décide.
func is_crew_of(raft: Raft) -> bool:
	var owner_key := Nickname.key_of(raft.owner_name)
	return owns(raft) or bases.values().any(func(base: Dictionary) -> bool:
		return Nickname.key_of(str(base.get("owner_name", ""))) == owner_key and is_member_of(base))


func owns(raft: Raft) -> bool:
	return Nickname.key_of(raft.owner_name) == Nickname.key_of(nickname)


## H : retourner chez soi (le serveur nous y replace).
func go_home() -> void:
	forget_travel()
	if server != null:
		server.request_go_home.rpc_id(WS.SERVER_PEER_ID)


## Vrai si le poste `station` (Recipes.STATIONS : établi ou totem, feu de
## camp) est à portée pour l'artisanat. Même calcul que le serveur
## (Recipes.station_near), sur les modifications connues ici : seulement pour
## l'affichage, le serveur fait foi.
func is_near_craft_station(station: String) -> bool:
	if world == null or not world.is_ready_for_play():
		return false
	var eye := eye_position()
	return Recipes.station_near(world.edits, eye, station) or rafts.values().any(func(raft: Raft) -> bool:
		return is_instance_valid(raft) and Recipes.station_aboard(raft.shape, raft.next_transform.affine_inverse() * eye, station))


## Demande au serveur de fabriquer `times` fois la recette `key` (sac). Pas de
## prédiction : l'inventaire arrive du serveur (receive_inventory).
func craft(key: String, times: int) -> void:
	if avatar != null:
		avatar.stop_emote()
	crafting.emit()
	if server != null:
		server.request_craft.rpc_id(WS.SERVER_PEER_ID, key, times, global_position)


## Ce qu'il porte sur lui (place -> clé d'objet).
func worn() -> Dictionary:
	return avatar.worn if avatar != null else {}


## Reçu du serveur.
func set_worn(pieces: Variant) -> void:
	avatar.set_worn(Equipment.worn(pieces))
	worn_changed.emit()


## Les bottes montent les marches d'elles-mêmes, ou pas (case de « Sur moi », profil).
func set_boots(on: bool) -> void:
	boots.on = on
	var session := get_node_or_null("/root/Session")
	if session != null:
		session.set_option(BOOTS_OPTION, on)


## Demande à porter `key` à sa place, ou à l'ôter s'il l'a déjà sur lui.
func toggle_worn(key: String) -> void:
	var slot := Items.wear_of(key)
	if server != null and not slot.is_empty():
		server.request_equip.rpc_id(WS.SERVER_PEER_ID, slot, "" if worn().get(slot) == key else key)


## Manger (touche « eat » : la nourriture du sac qui comble le mieux le creux ;
## bouton « Manger » du sac : `key`, celle qu'on a choisie). Seulement une
## demande : le serveur vérifie, et le Passeur mâche quand receive_body le dit
## (play_eat_gesture). Rien du tout, pas même un message, dans un monde où
## l'appétit ne compte pas.
func eat(key := "") -> void:
	if not rules.appetite_enabled() or server == null:
		return
	if key.is_empty():
		var gap := int(WS.BODY_APPETITE_MAX) - Body.appetite_pips(appetite)
		# Le ventre plein, on demande quand même : le serveur le dit.
		key = Items.best_food(inventory, maxi(gap, 1))
	if key.is_empty():
		notice_requested.emit(NOTHING_TO_EAT)
		return
	if avatar != null:
		avatar.stop_emote()
	server.request_eat.rpc_id(WS.SERVER_PEER_ID, key)


## Le serveur a accepté la bouchée (receive_body, « eat ») : le Passeur et ses
## bras mangent.
func play_eat_gesture() -> void:
	interaction.ate()
	if avatar != null:
		avatar.play_gesture(WS.GESTURE_EAT)
	if arms != null:
		arms.play_gesture(WS.GESTURE_EAT)


## Vrai si la course est permise : toujours, sauf le ventre vide dans un monde
## où l'appétit compte (le serveur bride alors la vitesse, ServerPlayer).
func can_sprint() -> bool:
	return not (rules.appetite_enabled() and Body.too_hungry_to_run(appetite))


## G (roue des émotes) : joue l'émote `key` (WS.EMOTES) tout de suite sur
## son Passeur, puis la demande au serveur (request_emote), qui la relaie
## aux autres s'il l'accepte. Mêmes refus que le serveur (Emotes.refusal) :
## une émote par WS.EMOTE_MIN_INTERVAL, pas d'émote en boucle à la barre
## (expliqué). Revient "" si elle est jouée, sinon la raison du refus.
func emote(key: String) -> String:
	var now := Time.get_ticks_msec()
	var since := INF if _last_emote_ms < 0 else (now - _last_emote_ms) / 1000.0
	var at_helm := driving_raft != null and is_instance_valid(driving_raft)
	var refusal := Emotes.refusal(key, since, at_helm, WS.EMOTE_MIN_INTERVAL)
	if refusal == Emotes.REFUSAL_HELM:
		notice_requested.emit("%s : %s." % [Emotes.name_of(key), refusal])
	if not refusal.is_empty():
		return refusal
	_last_emote_ms = now
	if avatar != null:
		avatar.play_emote(key)
	emoted.emit(key)
	if server != null:
		server.request_emote.rpc_id(WS.SERVER_PEER_ID, key)
	return ""


## Replacé par le serveur : on attend que le terrain soit chargé là-bas. À bord de
## `raft`, pieds en `local` dans son repère : on y reste, même s'il avance.
func teleport(pos: Vector3, raft: MobileStructure = null, local := Vector3.ZERO) -> void:
	if avatar != null:
		avatar.stop_emote()
	_leave_bed()
	_carrier = null
	hoist = null
	ledge = null
	_boarding = null
	diving = false
	breath.refill()
	driving_raft = null
	velocity = Vector3.ZERO
	global_position = pos
	_berth_raft = raft
	_berth = local
	waiting_for_terrain = true
	_hold_berth()
	landing = _asked_travel if raft == null and _asked_travel != null and _is_beside(pos, _asked_travel) else null
	_asked_travel = null
	if landing != null:
		_look_at_stone(landing)


## Vrai si un passage vers la pierre `stone` pose les pieds en `feet` (Standing.nearest).
static func _is_beside(feet: Vector3, stone: Vector3i) -> bool:
	var off := (Vector3i(feet.floor()) - stone).abs()
	return off[off.max_axis_index()] <= WS.BASE_RESPAWN_SEARCH


## Où l'on regarde une pierre de chemin en arrivant (blocs, depuis son pied), et de quelle part
## de sa demi-largeur on s'en écarte : assez pour voir le pays à côté, sans cesser de la viser.
const STONE_LOOK := Vector3(0.5, 1.5, 0.5)
const STONE_LOOK_ASIDE := 0.7


## Arrivé par la pierre `stone`, on regarde l'eau d'où l'on vient ; ou la pierre de chemin, qui
## remplirait l'écran, et ce qu'il y a à sa droite.
func _look_at_stone(stone: Vector3i) -> void:
	var on_way := waystones != null and (not waystones.stone_at_column(stone).is_empty() or waystones.is_mother_block(stone))
	var way := Vector3(stone) + (STONE_LOOK if on_way else Blocks.light_place(Blocks.PASSAGE_STONE)) - eye_position()
	rotation.y = atan2(-way.x, -way.z)
	head.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())
	if on_way:
		rotation.y -= STONE_LOOK_ASIDE * half_width_of(stone, eye_position())


## Demi-largeur (radians) de la colonne d'un bloc en `cell`, vue de `eye` : jusqu'au plus proche
## de ses deux bords.
static func half_width_of(cell: Vector3i, eye: Vector3) -> float:
	var middle := Vector2(cell.x + 0.5 - eye.x, cell.z + 0.5 - eye.z)
	var left := 0.0
	var right := 0.0
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5)]:
		var turn := middle.angle_to(middle + corner)
		left = minf(left, turn)
		right = maxf(right, turn)
	return minf(-left, right)


## Ce qui le porte vient d'être posé d'un coup, de là où il était (`was`) : il y reste, au même
## endroit, tourné de même.
func follow_set_down(by: MobileStructure, was: Transform3D) -> void:
	if waiting_for_terrain or _carrier != by:
		return
	_berth_raft = by
	_berth = was.affine_inverse() * global_position
	rotation.y += angle_difference(was.basis.get_euler().y, by.next_transform.basis.get_euler().y)
	velocity = Vector3.ZERO
	waiting_for_terrain = true
	_hold_berth()
	# La physique le croit encore debout sur elle, et l'enverrait aussi loin qu'elle vient d'aller.
	var layers := platform_floor_layers
	platform_floor_layers = 0
	move_and_slide()
	platform_floor_layers = layers


func _hold_berth() -> void:
	if is_instance_valid(_berth_raft):
		global_position = _berth_raft.next_transform * _berth


## Le temps de nager jusqu'au radeau où Espace fait monter (s).
const BOARDING_SECONDS := 2.0
## Et de combien de blocs du bord, le même pour un petit radeau et pour un grand.
const BOARDING_REACH := 2.0
const HELM_ELSEWHERE := "La barre est à l'arrière du pont : mets-toi à sa place, ou tourne-toi vers elle."


## E : prendre la barre que l'on a sous la main, ou la lâcher, comme le dit l'aide.
func toggle_helm() -> void:
	if server == null:
		return
	if driving_raft != null:
		server.request_stop_driving.rpc_id(WS.SERVER_PEER_ID, lets_drift)
		return
	var raft := nearest_raft()
	var full := raft_to_board() if raft == null else null
	if raft != null:
		server.request_drive.rpc_id(WS.SERVER_PEER_ID, raft.raft_id)
	elif full != null:
		_board(full)
	elif raft_under() != null and can_take_helm(raft_under()):
		notice_requested.emit(HELM_ELSEWHERE)


## B : appeler son radeau sur l'eau visée.
func summon_raft() -> void:
	if server != null:
		server.request_summon_raft.rpc_id(WS.SERVER_PEER_ID, summon_point(), rotation.y)


## Vrai si personne d'autre ne tient la barre de `raft`, ou si c'est le nôtre
## (le propriétaire peut reprendre la barre).
func can_take_helm(raft: Raft) -> bool:
	if raft.driver_peer == 0 or raft.driver_peer == multiplayer.get_unique_id():
		return true
	return owns(raft)


## Radeau dont on peut prendre la barre d'ici, ou null : à portée, et l'on est à la place
## du barreur ou presque, ou on la regarde, sans rien de bâti devant. À l'eau, il suffit
## d'en toucher la coque ou presque : E y remonte toujours, même quand aucun bord ne se
## prend (Espace). Le plus proche.
func nearest_raft() -> Raft:
	if vehicles_root == null:
		return null
	var best: Raft = null
	var best_d := INF
	var afloat := has_feet_in_water()
	for child in vehicles_root.get_children():
		var raft := child as Raft
		if raft == null or not can_take_helm(raft):
			continue
		var in_reach := Raft.helm_in_reach(raft.global_transform, raft.shape, global_position, WS.RAFT_BOARD_DISTANCE)
		if not in_reach and not (afloat and Raft.hull_in_reach(raft.global_transform, raft.shape, global_position)):
			continue
		var seat := raft.seat_global_position()
		var d := Vector2(global_position.x, global_position.z).distance_to(Vector2(seat.x, seat.z))
		var gaze := (seat + Vector3.UP * WS.PLAYER_EYE_HEIGHT * 0.5 - camera.global_position).normalized()
		if d < best_d and (afloat or (d <= WS.RAFT_HELM_AT_HAND or gaze.dot(-camera.global_transform.basis.z) >= WS.RAFT_HELM_LOOK) \
				and _sees_helm(raft)):
			best = raft
			best_d = d
	return best


## À l'eau contre un radeau dont un autre tient la barre : E y fait monter, là où il reste
## de la place. null : aucun, ou il est trop loin.
func raft_to_board() -> Raft:
	if vehicles_root == null or not has_feet_in_water():
		return null
	for child in vehicles_root.get_children():
		var raft := child as Raft
		if raft != null and not can_take_helm(raft) and Raft.hull_in_reach(raft.global_transform, raft.shape, global_position):
			return raft
	return null


## Par le bord qu'il a devant lui, sinon à la place la plus proche, murs ou pas : il ne
## reste jamais à l'eau contre un radeau.
func _board(raft: Raft) -> void:
	if ledge != null and ledge.raft == raft:
		_climb(ledge)
	else:
		var local := raft.global_transform.affine_inverse() * global_position
		var place: Variant = raft.shape.place_near(Vector3i((local - raft.cell_offset()).floor()))
		if place == null:
			return
		var to: Vector3 = raft.global_transform * (place as Vector3)
		hoist = Hoist.make(raft, global_position, Vector3(global_position.x, to.y + WS.HOIST_LEAST, global_position.z), to, false)
	ledge = null
	diving = false


## Vrai si les pieds sont dans l'eau : qui remonte à la surface y reste (_is_in_water, à
## mi-corps, dit non un instant sur deux).
func has_feet_in_water() -> bool:
	return world != null and world.is_ready_for_play() and world.get_block(Vector3i(global_position.floor())) == Blocks.WATER


## Vrai si rien de bâti ne cache la place du barreur : par-dessus un muret, on y prend
## encore la barre ; à travers une cloison, non.
func _sees_helm(raft: Raft) -> bool:
	var from := raft.global_transform.affine_inverse() * camera.global_position - raft.cell_offset()
	for up: float in [0.5, 1.0]:
		var way := raft.shape.seat + Vector3.UP * WS.PLAYER_EYE_HEIGHT * up - raft.cell_offset() - from
		if way.length() < 0.01 or raft.structure.raycast(from, way.normalized(), way.length()).is_empty():
			return true
	return false


## Point de la surface de l'eau visé (là où le regard croise le niveau de la mer), ou un
## peu devant soi si l'on regarde au loin : le serveur le ramène à portée, et cherche à
## côté si le radeau n'y tient pas.
func summon_point() -> Vector3:
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z
	if dir.y < -0.01 and origin.y > WS.SEA_LEVEL:
		var at := origin + dir * ((WS.SEA_LEVEL - origin.y) / dir.y)
		if origin.distance_to(at) <= WS.RAFT_SUMMON_REACH:
			return at
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	var p := global_position + flat * (WS.RAFT_LENGTH + 1.0)
	return Vector3(p.x, WS.SEA_LEVEL, p.z)


## Vrai si les touches et clics du jeu agissent (casser, poser, barre) :
## souris prise (toujours, sans affichage : tests), hors du mode photo, roue
## des émotes fermée (elle garde la souris et les touches 1 à 5), commandes
## non suspendues (évanouissement).
func takes_game_input() -> bool:
	return keys_active() and not is_photo_mode() and not (emote_wheel != null and emote_wheel.visible) \
		and not controls_paused()


## Vrai si les touches vont au jeu : souris prise (toujours, sans affichage :
## tests, où la souris ne se prend pas).
func keys_active() -> bool:
	return is_mouse_captured() or DisplayServer.get_name() == "headless"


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
		_hold_berth()
		if world != null and world.is_ready_for_play() and world.is_area_loaded(global_position):
			_watch_ground()
			# Le serveur place sur la grille ; le sol montré ici peut être plus haut.
			if not is_instance_valid(_berth_raft):
				_rise_to_ground(0.0)
			_berth_raft = null
			waiting_for_terrain = false
			if not _landed_once:
				_landed_once = true
				landed_first_time.emit()
		return

	# En mode photo ou évanoui, le Passeur ne bouge plus (il retombe s'il
	# était en l'air) mais sa position part toujours au serveur.
	var captured := keys_active() and not is_photo_mode() and not controls_paused()
	_breathe(delta)
	if driving_raft != null:
		hoist = null # la barre demandée juste avant arrive pendant qu'il se hisse
		_drive(captured, delta)
		_report_position(delta)
		return
	if is_resting():
		_rest(captured, delta)
		_report_position(delta)
		return
	if not _ground_can_be_touched():
		# Figé, plutôt que de tomber à travers un sol pas encore calculé.
		velocity = Vector3.ZERO
		_report_position(delta)
		return
	var input_dir := _walk_input() if captured else Vector2.ZERO
	var dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	# Un appui plus court qu'une image compte aussi : l'ordinateur peut peiner.
	var jump := captured and (Input.is_action_pressed("jump") or Input.is_action_just_pressed("jump"))
	_jump_spent = jump and (_jump_spent or hoist != null)
	in_water = _is_in_water()
	_time_ledge(delta)
	if flying or not in_water:
		ledge = null
		_boarding = null
		_up_in_water = false
		diving = false
	if hoist != null:
		if flying or not hoist.step(self, delta):
			hoist = null
			velocity = Vector3.ZERO
		elif hoist.is_done():
			_carrier = hoist.raft
			hoist = null
			velocity = Vector3.ZERO
			hoisted.emit()
		_report_position(delta)
		return
	var aboard: MobileStructure = null
	var own := Vector2.ZERO # sa vitesse à lui, sans celle du radeau

	if flying:
		var vertical := Input.get_axis("descend", "jump") if captured else 0.0
		velocity = (dir + Vector3.UP * vertical) * WS.PLAYER_FLY_SPEED
	elif in_water:
		var down := captured and Input.is_action_pressed("descend")
		if _seize_ledge(dir, jump, down, delta):
			_report_position(delta)
			return
		_swim(input_dir, jump, down, delta)
	else:
		var sprint := captured and Input.is_action_pressed("sprint") and can_sprint()
		var speed := WS.PLAYER_SPRINT_SPEED if sprint else WS.PLAYER_WALK_SPEED
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		if great_field != null and great_field.turtle != null:
			velocity += great_field.turtle.off_tree(global_position)
		if is_on_floor():
			if jump and not _jump_spent:
				velocity.y = WS.PLAYER_JUMP_VELOCITY
			elif Equipment.climbs(worn()):
				velocity.y = maxf(velocity.y, boots.lift(self, dir, delta, world))
		else:
			velocity.y -= WS.PLAYER_GRAVITY * delta
		# Qui saute à bord garde l'élan du radeau : il retombe où il a sauté, et une
		# cloison ne le rattrape pas. Debout, la physique le porte déjà, à peu près.
		aboard = carrier_under()
		if aboard != null and _stands_elsewhere(aboard):
			aboard = null # le radeau passe sous un pont où il est resté
		if aboard != null:
			own = Vector2(velocity.x, velocity.z)
			var carried := aboard.carry_lag_at(global_position) if is_on_floor() else aboard.velocity_at(global_position)
			carried += _back_to_stance(aboard, own) / delta
			velocity.x += carried.x
			velocity.z += carried.z

	_carrier = aboard
	if world != null and world.relief != null:
		world.relief.hold_leaves(global_position)
	move_and_slide()
	if aboard != null and not is_on_floor(): # il saute, il ne court pas : son Passeur le montre
		velocity.x = own.x
		velocity.z = own.y
	if _steep.update(global_position, Vector3.ZERO if flying or in_water else dir, _against_slope(dir), delta):
		notice_requested.emit(STEEP_TEXT)
	if world != null and world.relief != null and not flying and not in_water and not is_on_floor():
		_rise_to_ground(WS.RELIEF_SUNK)
	_keep_inside_world()
	_report_position(delta)


# --- Dans l'eau ----------------------------------------------------------------------------

## La nage. À la surface, il flotte ; il plonge là où il regarde, et l'eau le porte où il
## s'arrête. Regarder le fond en nageant n'est pas plonger : à la surface, il faut baisser
## les yeux pour de bon, un instant. Qui n'a pas plongé (il est tombé à l'eau) remonte de
## lui-même.
func _swim(input_dir: Vector2, up: bool, down: bool, delta: float) -> void:
	var speed := WS.PLAYER_WALK_SPEED * WS.SWIM_SPEED_FACTOR
	var pitch := head.rotation.x
	var ahead := -input_dir.y
	var float_at := WS.SEA_LEVEL - WS.SWIM_FLOAT + (WS.SWIM_LIFT if up else 0.0)
	var under := float_at - global_position.y
	var looks_down := ahead > 0.0 and pitch < -(WS.SWIM_DIVE_PITCH if diving else WS.SWIM_DIVE_TOP_PITCH)
	_dive_hold = _dive_hold + delta if looks_down else 0.0
	if down or looks_down and (diving or _dive_hold >= WS.SWIM_DIVE_HOLD):
		diving = true
	elif under < WS.SWIM_SURFACE or paused and not holds_breath():
		diving = false # en pause à plusieurs, le temps passe : il remonte seul
	var level := cos(pitch) if diving else 1.0
	var want := transform.basis * Vector3(input_dir.x, 0.0, input_dir.y * level) * speed
	if diving:
		want.y = ahead * sin(pitch) * speed
		if up:
			want.y = WS.SWIM_UP_SPEED
		elif down:
			want.y = -WS.SWIM_DOWN_SPEED
		want.y = minf(want.y, maxf(under * WS.SWIM_SETTLE, 0.0)) # pas de bond hors de l'eau
	else:
		want.y = clampf(under * WS.SWIM_SETTLE, -WS.SWIM_DOWN_SPEED, WS.SWIM_UP_SPEED if up else WS.SWIM_RISE_SPEED)
	if _boarding != null:
		var pull := _way_to(_boarding).normalized() * speed + _boarding.velocity_at(global_position)
		want = Vector3(pull.x, want.y, pull.z).limit_length(WS.PLAYER_WALK_SPEED)
	if breath.is_out() and _clear_above:
		want.y = maxf(want.y, minf(WS.BREATH_UP_SPEED, under * WS.SWIM_SETTLE))
	velocity.y = maxf(velocity.y, -WS.SWIM_PLUNGE)
	velocity = velocity.lerp(want, 1.0 - exp(-WS.SWIM_GLIDE * delta))


## Se hisse sur le bord devant lui, s'il pousse contre lui ou s'il le regarde avec Espace ;
## sur un radeau tout près, avec Espace, d'où qu'il regarde. Vrai si c'est parti. Le bord
## trouvé reste dans `ledge` : l'aide le dit.
func _seize_ledge(dir: Vector3, up: bool, down: bool, delta: float) -> bool:
	_pushing = _pushing + delta if dir != Vector3.ZERO and _is_against(dir) else 0.0
	var pressed := up and Input.is_action_just_pressed("jump")
	_up_in_water = up and (_up_in_water or pressed)
	_ledge_timer = _ledge_timer - delta if not pressed else 0.0
	_boarding_left -= delta
	if _boarding != null and (not is_instance_valid(_boarding) or _boarding_left <= 0.0 or down or not _goes_to(_boarding, dir)):
		_boarding = null
	if _ledge_timer > 0.0:
		return false
	_ledge_timer = WS.HOIST_SEARCH_EVERY
	ledge = _find_ledge(dir) if global_position.y >= WS.SEA_LEVEL - WS.HOIST_DEEPEST else null
	if ledge != null and (_boarding != null or (_up_in_water if ledge.beside else up or _pushing >= WS.HOIST_PUSH_SECONDS)):
		_climb(ledge)
	return hoist != null


## Compte depuis quand un bord se prend, ou aucun : au bord de l'eau, contre une rive en
## pente, il paraît et disparaît d'une recherche à l'autre.
func _time_ledge(delta: float) -> void:
	var wet := hoist == null and has_feet_in_water()
	_ledge_for = _ledge_for + delta if wet and ledge != null else 0.0
	_no_ledge_for = _no_ledge_for + delta if wet and ledge == null else 0.0


## Vrai si un bord se prend, et que cela dure : l'aide peut le dire.
func has_sure_ledge() -> bool:
	return ledge != null and _ledge_for >= WS.HOIST_TELL_AFTER


## Vrai si E est, ici, la seule façon de monter : à terre ou à bord, toujours ; dans l'eau,
## la tête dehors, quand aucun bord ne se prend et que cela dure.
func needs_helm_hint() -> bool:
	return not has_feet_in_water() or not breath.under and _no_ledge_for >= WS.HOIST_TELL_AFTER


## Le bord qu'il a devant lui ; sinon, celui du radeau le plus proche, ou de la nageoire que
## lui tend la tortue-île, s'il est à portée et qu'il ne nage pas ailleurs.
func _find_ledge(dir: Vector3) -> Hoist:
	var found := Hoist.look(self, dir if dir != Vector3.ZERO else -transform.basis.z, WS.SEA_LEVEL)
	if found != null or vehicles_root == null:
		return found
	var near: Array[MobileStructure] = []
	for child in vehicles_root.get_children():
		if child is Raft and _can_reach(child):
			near.append(child)
	var turtle := great_field.turtle if great_field != null else null
	if turtle != null and turtle.has_quay() and _way_to(turtle).length() <= BOARDING_REACH:
		if _way_to(turtle) == Vector3.ZERO:
			return _lifted_by(turtle)
		near.append(turtle)
	var best: MobileStructure = null
	for by in near:
		if _goes_to(by, dir) and (best == null or _way_to(by).length() < _way_to(best).length()):
			best = by
	if best == null:
		return null
	var way := _way_to(best)
	if way == Vector3.ZERO:
		return null # dessous
	var left := maxf(way.length() - WS.PLAYER_RADIUS - WS.HOIST_FORWARD[0] * 0.8, 0.0)
	var shift := way.normalized() * left
	found = Hoist.look(self, _way_to(best, shift, WS.PLAYER_RADIUS).normalized(), WS.SEA_LEVEL, shift)
	if found == null or found.raft != best:
		return null
	found.beside = true
	found.gap = left
	return found


## Il est sous la nageoire qu'elle vient de poser : il l'attendait là. Elle le soulève.
func _lifted_by(turtle: TurtleBody) -> Hoist:
	var to := turtle.global_transform.affine_inverse() * global_position
	to += turtle.way_to_quay(to, WS.PLAYER_RADIUS)
	to.y = GreatShape.top(TurtleRules.solid(turtle.moment), to.x, to.z)
	var up := turtle.global_transform * to
	return Hoist.make(turtle, global_position, up, up, false)


## Vrai si `raft` est à portée : partout où E le serait (nearest_raft), et d'une brassée de
## plus autour d'un grand pont ; s'il file plus vite que l'on ne nage, il faut en toucher la
## coque ou presque : de plus loin, on le manquerait.
func _can_reach(raft: Raft) -> bool:
	if Raft.hull_in_reach(raft.global_transform, raft.shape, global_position):
		return true
	if raft.velocity_at(global_position).length() > WS.PLAYER_WALK_SPEED * WS.SWIM_SPEED_FACTOR:
		return false
	return _way_to(raft).length() <= BOARDING_REACH \
		or Raft.helm_in_reach(raft.global_transform, raft.shape, global_position, WS.RAFT_BOARD_DISTANCE)


## Ce qui le sépare du bord de `by`, un radeau ou la nageoire de la tortue-île, à plat (blocs,
## monde) ; zéro s'il est dessous. `shift` : une fois avancé d'autant ; `inside` : d'une place
## à autant du bord, au moins.
func _way_to(by: MobileStructure, shift := Vector3.ZERO, inside := 0.0) -> Vector3:
	var local := by.global_transform.affine_inverse() * (global_position + shift)
	var turtle := by as TurtleBody
	if turtle != null:
		return turtle.global_basis * turtle.way_to_quay(local, inside) if turtle.has_quay() else Vector3.ZERO
	var raft := by as Raft
	var p := Vector2(local.x, local.z)
	var best := Vector2.INF
	for col: Vector2i in raft.shape.needs:
		var corner := Vector2(col) + Vector2(RaftShape.OFFSET.x, RaftShape.OFFSET.z)
		var to := p.clamp(corner + Vector2.ONE * inside, corner + Vector2.ONE * (1.0 - inside)) - p
		if to.length_squared() < best.length_squared():
			best = to
	return raft.global_basis * Vector3(best.x, 0.0, best.y) if best.is_finite() else Vector3.ZERO


## Vrai s'il va vers le bord de `by`, ou s'il ne va nulle part.
func _goes_to(by: MobileStructure, dir: Vector3) -> bool:
	return dir == Vector3.ZERO or dir.dot(_way_to(by).normalized()) > WS.HOIST_ASKEW


## Vrai s'il nage vers le bord d'un radeau, ou d'une nageoire, pour y monter : Espace vient de
## le demander.
func is_boarding() -> bool:
	return _boarding != null


## Se hisse sur le bord `to`, ou y nage d'abord (`ledge` reste : l'aide ne change pas en route).
func _climb(to: Hoist) -> void:
	diving = false
	_pushing = 0.0
	if to.gap <= 0.0:
		ledge = null
		hoist = to
		_boarding = null
	elif _boarding != to.raft:
		_boarding = to.raft
		_boarding_left = BOARDING_SECONDS


## Vrai si quelque chose vient de l'arrêter, allant vers `dir`.
func _is_against(dir: Vector3) -> bool:
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().dot(dir) < -WS.HOIST_ASKEW:
			return true
	return false


## Le souffle, compté ici pour la jauge et pour remonter seul ; le serveur compte le sien,
## et le retient avec lui.
func _breathe(delta: float) -> void:
	var under := world != null and world.is_ready_for_play() and not flying and Breath.is_under(eye_position(), world.get_block)
	var held := holds_breath()
	if server != null:
		server.breath_held = held
	breath.under = under
	if not (held and under):
		breath.step(delta, under)
	if is_photo_mode() and needs_air():
		camera_rig.leave_photo()
	_above_timer -= delta
	if under and breath.is_low() and _above_timer <= 0.0:
		_above_timer = WS.BREATH_LOOK_EVERY
		_clear_above = _is_clear_above()
	if breath.is_out() and is_resting():
		_get_up() # une couchette sous l'eau


## Vrai si le temps s'arrête pour lui : en pause quand il est seul dans son monde, et en
## mode photo là où le souffle ne coûte rien. À plusieurs, le monde continue.
func holds_breath() -> bool:
	return paused and server != null and server.players.size() == 1 or is_photo_mode() and not rules.body_enabled()


## Vrai s'il doit remonter respirer, et que cela compte : le mode photo le rend au jeu.
func needs_air() -> bool:
	return breath.under and breath.is_low() and rules.body_enabled() and not holds_breath()


## Vrai si, à bout de souffle, il remonte seul.
func can_surface() -> bool:
	return _clear_above


## Vrai si rien ne le sépare de la surface : ni roche, ni planches, ni radeau.
func _is_clear_above() -> bool:
	var up := WS.SEA_LEVEL - WS.SWIM_FLOAT - global_position.y
	return up <= 0.0 or not test_move(global_transform, Vector3.UP * up)


## Debout sans bouger sur ce qui avance : sa place dans son repère. À mille blocs de l'origine
## du monde, l'arrondi de chaque pas le ferait glisser d'un doigt par minute.
var _stance := Vector3.INF
const STANCE_SLIP := 0.01 # au-delà, d'un pas à l'autre, il a vraiment bougé

## Ce qui le ramène, à plat (monde), là où il se tient sur `by` ; `own` : sa vitesse à lui.
func _back_to_stance(by: MobileStructure, own: Vector2) -> Vector3:
	var here := by.global_transform.affine_inverse() * global_position
	if not is_on_floor() or own != Vector2.ZERO or by != _carrier:
		_stance = Vector3.INF
	elif not _stance.is_finite() or _stance.distance_to(here) > STANCE_SLIP:
		_stance = here
	else:
		return by.global_basis * (_stance - here).slide(Vector3.UP)
	return Vector3.ZERO


## Vrai si le joueur est debout sur autre chose que `by`, depuis plus d'un instant : au
## bord d'un toit, le radeau a déjà avancé d'un pas quand il le quitte.
func _stands_elsewhere(by: MobileStructure) -> bool:
	var off := is_on_floor() and not by.carries(by.global_transform.affine_inverse() * global_position)
	_off_ticks = _off_ticks + 1 if off else 0
	return _off_ticks > WS.RAFT_OFF_TICKS


## Vrai si ce qui vient d'arrêter le joueur, allant vers `dir`, est un flanc trop
## raide (ni un sol, ni un mur) ; une carapace n'est pas une pente.
func _against_slope(dir: Vector3) -> bool:
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_collider() is MobileStructure:
			continue
		var n := get_slide_collision(i).get_normal()
		if n.y > WS.STEEP_NORMAL_MIN and n.y < cos(floor_max_angle) and dir.dot(n) < 0.0:
			return true
	return false


# --- Le sol montré (relief sans cubes) ---------------------------------------------

## Vrai si le sol se touche là où l'on est (toujours, avec les cubes : le
## terrain garde ses collisions tant qu'il est chargé). En vol ou sur ce qui nous porte,
## on n'en a pas besoin.
func _ground_can_be_touched() -> bool:
	return world == null or world.relief == null or flying or world.relief.is_ready_at(global_position) \
		or carrier_under() != null


func _watch_ground() -> void:
	if not world.block_changed.is_connected(_on_block_changed):
		world.block_changed.connect(_on_block_changed)
	if world.relief != null and not world.relief.square_changed.is_connected(_on_square_changed):
		world.relief.square_changed.connect(_on_square_changed)


## Pieds dans le sol (ou dans un bloc) de plus de `more_than` blocs : remis sur
## la place debout juste au-dessus (World.nearest_stand). Vrai s'ils ont bougé.
## Jamais à travers du vide : un pont au-dessus de soi n'est pas un sol.
func _rise_to_ground(more_than: float) -> bool:
	if world == null or not world.is_ready_for_play():
		return false
	var feet := global_position
	var stand := world.nearest_stand(feet)
	var rise := stand - feet.y
	if is_nan(stand) or rise <= more_than:
		return false
	if rise > WS.SHOWN_TOUCH and not (world.is_solid_seen(feet + Vector3(0.0, WS.SHOWN_TOUCH * 0.5, 0.0))
			and world.is_solid_seen(feet + Vector3(0.0, rise * 0.5, 0.0))):
		return false
	global_position.y = stand
	velocity.y = maxf(velocity.y, 0.0)
	return true


## Un bloc vient de se poser (ou de changer) dans la colonne des pieds : on se
## tient dessus. On ne tombe pas ici : c'est l'affaire de la physique.
func _on_block_changed(pos: Vector3i, _id: int) -> void:
	if waiting_for_terrain or flying or driving_raft != null or is_resting():
		return
	if body_aabb().intersects(AABB(Vector3(pos), Vector3.ONE)):
		_rise_to_ground(WS.SHOWN_TOUCH)


## Le sol montré a été refait après un changement tout près : il a pu monter sous
## les pieds (le sol reprend sa grille autour d'un bloc posé, une falaise
## entamée ses étages).
func _on_square_changed(key: Vector2i) -> void:
	if waiting_for_terrain or flying or driving_raft != null or is_resting():
		return
	var here := ReliefView.key_of(floori(global_position.x), floori(global_position.z))
	if maxi(absi(key.x - here.x), absi(key.y - here.y)) <= 1:
		_rise_to_ground(WS.SHOWN_TOUCH)


## Vrai si le corps du joueur (à mi-hauteur) est dans l'eau.
func _is_in_water() -> bool:
	if world == null or not world.is_ready_for_play():
		return false
	var p := global_position + Vector3.UP * (WS.PLAYER_HEIGHT * 0.4)
	return world.get_block(Vector3i(p.floor())) == Blocks.WATER


## Le monde est fini : on bloque le joueur aux bords. S'il passe sous le
## monde, on le remonte à la surface (à une place libre) et on attend que le
## terrain y soit chargé.
func _keep_inside_world() -> void:
	var p := WorldShape.clamp_to_world(global_position)
	if p.y < WS.FALL_RESCUE_Y and world != null and world.is_ready_for_play():
		# Au-dessus de la surface, hors des troncs et feuillages (arbres générés).
		p.y = world.standing_y(floori(p.x), floori(p.z))
		velocity = Vector3.ZERO
		waiting_for_terrain = true
	if p != global_position:
		global_position = p


## Où les touches le mènent (x : à droite, y : en arrière) : sans celles qui menaient encore
## le radeau quand il a lâché la barre (_helm_keys), tant qu'il ne les a pas relâchées.
func _walk_input() -> Vector2:
	if _helm_keys.is_empty():
		return Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_helm_keys = _helm_keys.filter(func(key: StringName) -> bool: return Input.is_action_pressed(key))
	var pull := func(key: StringName) -> float: return 0.0 if _helm_keys.has(key) else Input.get_action_strength(key)
	return Vector2(pull.call(&"move_right") - pull.call(&"move_left"), pull.call(&"move_back") - pull.call(&"move_forward")).limit_length()


## À la barre : le joueur reste à sa place à l'arrière du radeau, et ses
## touches de déplacement deviennent les consignes envoyées au serveur.
func _drive(captured: bool, delta: float) -> void:
	if not is_instance_valid(driving_raft):
		driving_raft = null
		return
	velocity = Vector3.ZERO
	global_position = driving_raft.seat_global_position()
	_helm_keys = WALK_KEYS.filter(func(key: StringName) -> bool: return Input.is_action_pressed(key))
	_headway = lerpf(_headway, driving_raft.headway_seen(), 1.0 - exp(-HEADWAY_FOLLOW * delta))
	lets_drift = captured and Input.is_action_pressed("move_forward") and _headway >= WS.DRIFT_LEAVE_SPEED
	var throttle := Input.get_axis("move_back", "move_forward") if captured else 0.0
	var turn := Input.get_axis("move_right", "move_left") if captured else 0.0
	# Envoyées à chaque changement, et répétées régulièrement : sans nouvelle
	# consigne pendant WS.RAFT_INPUT_TIMEOUT, le serveur coupe les gaz.
	_input_resend_timer -= delta
	if throttle != _sent_throttle or turn != _sent_turn or _input_resend_timer <= 0.0:
		_input_resend_timer = 1.0 / WS.POSITION_REPORT_RATE
		_sent_throttle = throttle
		_sent_turn = turn
		server.request_raft_input.rpc_id(WS.SERVER_PEER_ID, throttle, turn)


func _report_position(delta: float) -> void:
	_report_timer -= delta
	if _report_timer > 0.0 or server == null:
		return
	_report_timer = 1.0 / WS.POSITION_REPORT_RATE
	var raft: MobileStructure = rafts.get(_bed[0]) if is_resting() else carrier_under()
	var local := Vector3.ZERO
	if driving_raft != null and is_instance_valid(driving_raft):
		raft = driving_raft
		local = driving_raft.shape.seat
	elif raft != null:
		local = raft.next_transform.affine_inverse() * global_position
	# Tant qu'il se couche, les autres le voient tourné comme il va dormir.
	var yaw := _bed_yaw + PI / 2.0 if is_resting() and not _curled else rotation.y
	server.report_position.rpc_id(WS.SERVER_PEER_ID, global_position, yaw, head.rotation.x,
		raft.carrier_id() if raft != null else 0, local)


## Radeau à bord duquel on est, ou null : debout sur lui, en l'air le temps d'un saut,
## ou de plus haut si l'on en vient (en vol, il ne nous porte pas).
func raft_under() -> Raft:
	for id: int in rafts:
		var raft: Raft = rafts[id]
		if not is_instance_valid(raft):
			continue
		var local := raft.global_transform.affine_inverse() * global_position
		if Raft.deck_contains(local, raft.shape) \
				or not flying and (raft.carries(local) or raft == _carrier and raft.shape.is_above(local)):
			return raft
	return null


## Ce qui le porte, radeau ou tortue-île : celui d'avant tant qu'il porte encore, sinon un
## radeau, sinon elle. À la nage au-dessus de sa carapace, il nage.
func carrier_under() -> MobileStructure:
	var turtle := great_field.turtle if great_field != null and not flying and not in_water else null
	var on_her := false
	if turtle != null:
		var local := turtle.global_transform.affine_inverse() * global_position
		on_her = turtle.carries(local) or turtle == _carrier and turtle.is_above(local)
	if on_her and turtle == _carrier:
		return turtle
	var raft := raft_under()
	return raft if raft != null else turtle if on_her else null


## Boîte englobante du corps (pour ne pas poser un bloc sur soi).
func body_aabb() -> AABB:
	return body_box(global_position)


## De même pour un corps, les pieds en `feet`.
static func body_box(feet: Vector3) -> AABB:
	var r := WS.PLAYER_RADIUS
	return AABB(feet - Vector3(r, 0.0, r), Vector3(r * 2.0, WS.PLAYER_HEIGHT, r * 2.0))
