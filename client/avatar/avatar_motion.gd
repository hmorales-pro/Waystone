class_name AvatarMotion
extends RefCounted
## Animations du Passeur (jalon 7), procédurales et déduites du mouvement :
## fonctions pures, testées. Rien de tout cela ne passe par le réseau :
## chaque machine regarde la vitesse d'un personnage, s'il touche le sol, s'il
## est dans l'eau ou à la barre d'un radeau, et en tire la même allure.
##
## Une pose est un dictionnaire : pivot (voir PasseurMesh.LAYOUT) -> rotation
## (Vector3, radians, ordre de Godot YXZ), plus "root" (décalage du corps,
## blocs) et "root_rot" (rotation du corps autour du bassin).
## Signes : x > 0 porte un membre pendant vers l'avant (bras, cuisse) ; un
## genou plié est négatif, un coude plié positif ; le tronc penché en avant
## est négatif (comme le regard vers le bas). "out" (z) écarte un membre du
## corps : Passeur le reflète à gauche.
##
## Émotes (jalon 8, emote_pose) : poses amples, lisibles de loin, mêlées à
## l'allure du moment. Celles qui ne bouclent pas (saluer, montrer,
## applaudir) ne prennent que le haut du corps (on salue en marchant) ;
## celles en boucle (s'asseoir, regarder les étoiles) prennent tout le corps,
## jusqu'au premier pas (emote_should_stop).

enum State { IDLE, WALK, RUN, AIR, SWIM, HELM, CLIMB }

## Pivots animés (les autres restent à leur place).
const JOINTS: Array[String] = ["hips", "spine", "head", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r",
	"hip_l", "hip_r", "knee_l", "knee_r"]

# --- Repos : respiration, poids d'une jambe sur l'autre, regard qui flâne.
const IDLE_BREATH_PERIOD := 3.8
const IDLE_BREATH := 0.03
const IDLE_SHIFT_PERIOD := 7.3
const IDLE_SHIFT := 0.04
const IDLE_ARM_OUT := 0.1
const IDLE_ELBOW := 0.2
const IDLE_KNEE := 0.07
const IDLE_LOOK := 0.1
const IDLE_LOOK_PERIOD := 9.1
## Bras porteur un peu plié quand la main tient un bloc.
const HOLD_ELBOW := 0.55
const HOLD_SHOULDER := 0.12

# --- Marche (amplitudes en radians, rebond en blocs).
const WALK_LEG := 0.55
const WALK_KNEE := 0.85
const WALK_KNEE_BASE := 0.08
const WALK_ARM := 0.42
const WALK_ELBOW := 0.25
const WALK_ELBOW_SWING := 0.3
const WALK_ARM_OUT := 0.08
const WALK_BOB := 0.045
const WALK_LEAN := -0.07
const WALK_TWIST := 0.12
const WALK_SWAY := 0.045
## Allure minimale (fraction de la vitesse de marche) : un pas lent reste un pas.
const WALK_MIN_AMPLITUDE := 0.35

# --- Course.
const RUN_LEG := 0.85
const RUN_KNEE := 1.45
const RUN_KNEE_BASE := 0.3
const RUN_ARM := 0.75
const RUN_ELBOW := 1.4
const RUN_ARM_OUT := 0.14
const RUN_BOB := 0.08
const RUN_LEAN := -0.22
const RUN_TWIST := 0.2

# --- En l'air : on monte (jambes repliées, bras levés), on tombe (bras
# écartés qui battent, jambes qui cherchent le sol).
const AIR_TUCK_HIP := Vector2(0.75, 0.35)
const AIR_TUCK_KNEE := 1.15
const AIR_ARMS_UP := 0.65
const AIR_ARMS_OUT := 0.4
const FALL_ARMS_UP := 0.85
const FALL_ARMS_OUT := 0.75
const FALL_ELBOW := 0.7
const FALL_FLAIL := 0.2
const FALL_FLAIL_RATE := 7.0
const FALL_LEG := Vector2(0.3, -0.1)
const FALL_KNEE := 0.45

# --- Nage : crawl (corps à plat, bras alternés, battements de jambes) et
# surplace (droit, bras qui godillent, jambes qui pédalent). Un joueur qui
# nage a les pieds à environ 0,8 bloc sous la surface : le corps descend
# (SWIM_RISE, TREAD_RISE négatifs) pour avoir le dos, ou les épaules, à fleur
# d'eau.
const SWIM_PITCH := -1.25
const SWIM_RISE := -0.25
const SWIM_BACK := 0.4
const SWIM_HEAD_UP := 0.95
const SWIM_ARM_HIGH := 2.95
const SWIM_ARM_LOW := -0.25
const SWIM_ARM_OUT := 0.9
const SWIM_ELBOW := 1.3
const SWIM_KICK := 0.32
const SWIM_KICKS_PER_STROKE := 3.0
const SWIM_KNEE := 0.35
const SWIM_ROLL := 0.3
## Le corps suit sa trace : jusqu'à la verticale en plongeant (x) comme en remontant (y).
const SWIM_PITCHES := Vector2(-2.7, -0.1)
const TREAD_RATE := 1.4
const TREAD_RISE := -0.5
const TREAD_BOB := 0.05
const TREAD_ARM_OUT := 1.0
const TREAD_ARM := Vector2(0.55, 0.3)
const TREAD_ELBOW := 0.8
const TREAD_LEG := Vector2(0.45, 0.35)
const TREAD_KNEE := Vector2(0.9, 0.45)

# --- Se hisser hors de l'eau : bras (épaule, coude) et genou levé (hanche, genou).
const CLIMB_LEAN := -0.5
const CLIMB_ARM := Vector2(1.0, 0.7)
const CLIMB_KNEE := Vector2(1.45, -1.7)

# --- À la barre : assis sur le pont, genoux relevés, tourné vers la rame
# de gouverne (à droite, posée sur la poupe) qui balaie selon le virage du
# radeau. Passeur place la main droite sur le manche et la gauche sur le
# genou (bras calculés à partir des mains) ; les bras ci-dessous ne servent
# qu'au fondu d'entrée.
const SIT_DROP := -0.79
const SIT_HIP := 2.05
const SIT_KNEE := -1.2
const SIT_SPLAY := 0.2
const SIT_LEAN := -0.12
const HELM_ARM_R := Vector3(0.75, 0.0, 0.25)
const HELM_ARM_L := Vector3(1.15, 0.0, -0.45)
const HELM_ELBOW := Vector2(1.0, 0.75)
const HELM_SWEEP := 0.3
const HELM_TWIST := 0.25
## Torsion du tronc vers la rame, sans virage.
const HELM_TWIST_BASE := -0.4
const HELM_BREATH := 0.03

# --- Gestes (bras droit) : creuser (on lève, on frappe vers le bloc visé),
# poser (on tend le bras vers la place visée), approcher la main d'une bête
# (penché vers elle, le bras tendu, une caresse, puis on se redresse), manger
# (la main à la bouche, quelques bouchées, la tête à peine baissée).
const DIG_RAISE := 2.7
const DIG_RAISE_ELBOW := 1.4
const DIG_STRIKE_ELBOW := 0.15
const DIG_LEAN := -0.18
const DIG_TWIST := -0.2
const PLACE_ELBOW := Vector2(0.7, 0.1)
const PLACE_LEAN := -0.08
const PLACE_TWIST := -0.12
## Moments (fraction du geste) : fin de l'élan, du coup ; début du retour.
const DIG_KEYS := Vector3(0.38, 0.62, 0.72)
const PLACE_KEYS := Vector2(0.45, 0.6)
const TEND_KEYS := Vector2(0.32, 0.7)
const TEND_ELBOW := Vector2(0.8, 0.3)
const TEND_LEAN := -0.24
const TEND_TWIST := -0.14
## Caresse : amplitude du va-et-vient de l'avant-bras (rad), et nombre de
## passages pendant le geste.
const TEND_STROKE := 0.12
const TEND_STROKES := 2.0
## Manger : fin de la montée de la main, début de la descente ; épaule (devant,
## rentrée vers la bouche) et coude pliés, tronc à peine penché ; bouchées
## (va-et-vient de l'avant-bras, rad, et leur nombre).
const EAT_KEYS := Vector2(0.24, 0.8)
const EAT_SHOULDER := Vector2(0.3, 1.12)
const EAT_SHOULDER_IN := 0.72
const EAT_ELBOW := Vector2(0.6, 1.95)
const EAT_LEAN := -0.05
const EAT_BITE := 0.14
const EAT_BITES := 2.0
## Part du chemin de la main vers la bouche où le bloc tenu finit d'être rangé.
const EAT_HELD_AWAY := 0.3
## Fondu d'entrée et de sortie du geste (fraction du geste).
const GESTURE_FADE_IN := 0.1

# --- Émotes : fondu d'entrée et de sortie (s).
const EMOTE_FADE_IN := 0.3
const EMOTE_FADE_OUT := 0.35
## Saluer : bras levé haut sur le côté (x : vers l'avant, y : écarté, rad),
## qui balance (rad, fois par seconde) ; coude un peu plié qui suit ; le
## tronc penche de l'autre côté.
const WAVE_RAISE := Vector2(0.3, 2.45)
const WAVE_SWING := 0.32
const WAVE_RATE := 2.0
const WAVE_ELBOW := 0.45
const WAVE_ELBOW_SWING := 0.2
const WAVE_LEAN := 0.08
## Montrer : bras tendu dans l'axe du regard (borné : jamais dans le corps),
## tronc tourné pour avancer l'épaule ; le bras se tend en EMOTE_FADE_IN puis
## pique un peu vers l'avant (POINT_JAB, rad, à POINT_JAB_AT s).
const POINT_AIM_MARGIN := 0.3
const POINT_TWIST := 0.2
const POINT_ELBOW := Vector2(0.3, 0.04)
const POINT_JAB := 0.12
const POINT_JAB_AT := 0.5
const POINT_JAB_TIME := 0.25
## Applaudir : bras devant, coudes pliés, mains qui se rejoignent (rotation
## des épaules vers le centre : écartées, jointes) CLAP_RATE fois par seconde.
const CLAP_RAISE := 1.35
const CLAP_APART := 0.08
const CLAP_TOGETHER := 0.52
const CLAP_ELBOW := 1.25
const CLAP_RATE := 2.5
## S'asseoir en tailleur : bassin presque au sol, cuisses à plat, écartées
## sur le côté et vers l'avant (z : à l'horizontale ; y : vers l'avant),
## genoux pliés à plat (la jambe revient sous l'autre), mains sur les genoux.
const TAILOR_DROP := -0.8
const TAILOR_HIP := Vector3(0.12, 0.72, 1.45)
const TAILOR_KNEE := 2.35
const TAILOR_KNEE_GAP := 0.12
const TAILOR_ARM := Vector3(0.6, 0.0, 0.22)
const TAILOR_ELBOW := 0.8
const TAILOR_LEAN := -0.1
## Regarder les étoiles : allongé sur le dos (corps basculé en arrière,
## autour du bassin), une jambe repliée, mains croisées sous la tête (bras
## vers la tête, coudes écartés et pliés), menton un peu levé.
const STARGAZE_DROP := -0.8
const STARGAZE_TILT := 1.5
const STARGAZE_ARM := Vector3(2.7, 0.0, 0.6)
const STARGAZE_ELBOW := 2.25
const STARGAZE_KNEE_UP := Vector2(0.8, -1.5)
const STARGAZE_CHIN := 0.15
## Se reposer (WS.REST_EMOTE ; Player._lie_down) : couché sur le côté, la tête sur
## l'oreiller, à droite de son regard d'avant, les genoux ramenés et les mains près du
## visage : pelotonné ainsi, il tient entre le chevet et le pied d'une couchette
## (OuvrageMesh.LIT_…), sans les traverser.
const REST_ROOT := Vector3(-0.345, -1.10, -0.24) # la hanche sur le matelas (OuvrageMesh.LIT_MATELAS)
const REST_TURN := Vector3(0.0, PI, PI / 2.0 - 0.10)
const REST_HIP := Vector2(1.86, 1.86) # jambe du dessous, du dessus
const REST_KNEE := Vector2(-2.5, -2.5)
const REST_ARM := Vector2(1.2, 1.5)
const REST_ELBOW := Vector2(2.0, 1.9)
const REST_SPINE := -0.59
const REST_CHIN := -0.44
## Respiration des poses en boucle (rad).
const EMOTE_BREATH := 0.03

# --- Écharpe : pans qui pendent, se soulèvent avec la vitesse et flottent.
const SCARF_LIFT := 1.25
const SCARF_LIFT_GROWTH := 0.25
const SCARF_FLUTTER := 0.22
const SCARF_FLUTTER_RATE := 9.0
const SCARF_BREEZE := 0.06
const SCARF_BREEZE_RATE := 1.7
const SCARF_SIDE := 0.6
const SCARF_FALL_LIFT := 1.1
## Marches en biais : les jambes se tournent vers le déplacement, jusqu'à cet
## angle ; au-delà de BACKWARD_ANGLE, on marche à reculons.
const STRAFE_MAX := 0.75
const BACKWARD_ANGLE := 1.9


## Allure d'un personnage d'après son mouvement (vitesses en blocs/s) et son
## allure précédente `previous` : marcher, courir et s'arrêter ont chacun leur
## seuil (WS.AVATAR_WALK_MIN_SPEED…), avec une marge pour ne pas osciller.
static func choose_state(speed: float, vertical_speed: float, on_ground: bool, in_water: bool,
		at_helm: bool, previous: State = State.IDLE) -> State:
	if at_helm:
		return State.HELM
	if in_water:
		return State.SWIM
	# Sorti de l'eau par le haut, sans rien sous les pieds : il se hisse (Hoist).
	if (not on_ground or vertical_speed > WS.AVATAR_RISE_MIN_SPEED) and (previous == State.SWIM or previous == State.CLIMB) \
			and vertical_speed > WS.AVATAR_CLIMB_SPEEDS.x and vertical_speed < WS.AVATAR_CLIMB_SPEEDS.y:
		return State.CLIMB
	if not on_ground or vertical_speed > WS.AVATAR_RISE_MIN_SPEED:
		return State.AIR
	var run_from := WS.AVATAR_RUN_STOP_SPEED if previous == State.RUN else WS.AVATAR_RUN_MIN_SPEED
	if speed >= run_from:
		return State.RUN
	var walking := previous == State.WALK or previous == State.RUN
	if speed >= (WS.AVATAR_WALK_STOP_SPEED if walking else WS.AVATAR_WALK_MIN_SPEED):
		return State.WALK
	return State.IDLE


## Le corps traîne derrière le regard (caps en rad, monde) : il ne bouge pas
## tant que l'écart reste sous WS.AVATAR_BODY_TURN_THRESHOLD et qu'on ne se
## déplace pas (`moving`) ; sinon il rattrape le regard (`catching`) jusqu'à
## WS.AVATAR_BODY_TURN_DONE près. L'écart ne dépasse jamais `max_gap` (ce que
## la tête peut tourner). Rend Vector2(nouveau cap du corps, 1 s'il rattrape
## encore, 0 sinon).
static func follow_look(body: float, look: float, moving: bool, catching: bool, delta: float,
		max_gap: float) -> Vector2:
	var gap := angle_difference(body, look)
	if moving or absf(gap) > WS.AVATAR_BODY_TURN_THRESHOLD:
		catching = true
	if catching:
		gap *= exp(-WS.AVATAR_BODY_TURN_SMOOTHING * delta)
		if absf(gap) < WS.AVATAR_BODY_TURN_DONE and not moving:
			catching = false
	gap = clampf(gap, -max_gap, max_gap)
	return Vector2(wrapf(look - gap, -PI, PI), 1.0 if catching else 0.0)


## Distance d'un cycle (pas ou brasse) pour l'allure `state`, 0 si l'allure ne
## dépend pas de la distance parcourue.
static func stride_of(state: State) -> float:
	match state:
		State.WALK:
			return WS.AVATAR_STRIDE_WALK
		State.RUN:
			return WS.AVATAR_STRIDE_RUN
		State.SWIM:
			return WS.AVATAR_STRIDE_SWIM
	return 0.0


## Repère des jambes pour une vitesse `local_velocity` (dans le repère du
## personnage : x à droite, z vers l'arrière) : [rotation des hanches (rad),
## sens du pas (1 en avant, -1 à reculons)].
static func stride_frame(local_velocity: Vector3) -> Array:
	var flat := Vector2(local_velocity.x, -local_velocity.z)
	if flat.length() < WS.AVATAR_WALK_MIN_SPEED:
		return [0.0, 1.0]
	var angle := atan2(flat.x, flat.y) # 0 : devant, > 0 : à droite
	var direction := 1.0
	if absf(angle) > BACKWARD_ANGLE:
		direction = -1.0
		angle -= signf(angle) * PI
	return [-clampf(angle, -STRAFE_MAX, STRAFE_MAX), direction]


## Pose de l'allure `state`. `p` : phase (cycle de pas, 0 à 1), time (s),
## speed (blocs/s), vspeed (blocs/s, > 0 en montant), turn (-1 à 1, virage du
## radeau), holding (un bloc en main), hip_yaw (stride_frame).
static func pose(state: State, p: Dictionary) -> Dictionary:
	var out := {}
	pose_into(out, state, p)
	return out


## Comme pose, mais écrite dans `out` (réutilisé d'une image à l'autre : pas
## de nouveau dictionnaire).
static func pose_into(out: Dictionary, state: State, p: Dictionary) -> void:
	_reset(out)
	var phase: float = p.get("phase", 0.0)
	var time: float = p.get("time", 0.0)
	var speed: float = p.get("speed", 0.0)
	var a := TAU * phase
	match state:
		State.IDLE:
			_idle(out, time)
		State.WALK:
			var amp := clampf(speed / WS.PLAYER_WALK_SPEED, WALK_MIN_AMPLITUDE, 1.0)
			_gait(out, a, amp, WALK_LEG, WALK_KNEE, WALK_KNEE_BASE, WALK_ARM, WALK_ELBOW, WALK_ELBOW_SWING,
				WALK_ARM_OUT, WALK_BOB, WALK_LEAN, WALK_TWIST)
			out["hips"].z = WALK_SWAY * amp * sin(a)
		State.RUN:
			_gait(out, a, 1.0, RUN_LEG, RUN_KNEE, RUN_KNEE_BASE, RUN_ARM, RUN_ELBOW, 0.0, RUN_ARM_OUT, RUN_BOB,
				RUN_LEAN, RUN_TWIST)
		State.AIR:
			_air(out, float(p.get("vspeed", 0.0)), time)
		State.SWIM:
			var vspeed: float = p.get("vspeed", 0.0)
			if Vector2(speed, vspeed).length() >= WS.AVATAR_SWIM_MIN_SPEED:
				_crawl(out, a, atan2(vspeed, speed))
			else:
				_tread(out, time)
		State.HELM:
			_helm(out, float(p.get("turn", 0.0)), time)
		State.CLIMB:
			_climb(out)
	if p.get("holding", false) and (state == State.IDLE or state == State.WALK):
		out["elbow_r"].x += HOLD_ELBOW
		out["shoulder_r"].x += HOLD_SHOULDER
	var hip_yaw: float = p.get("hip_yaw", 0.0)
	if hip_yaw != 0.0 and (state == State.WALK or state == State.RUN):
		out["hips"].y += hip_yaw
		out["spine"].y -= hip_yaw * 0.7
		out["head"].y -= hip_yaw * 0.3


## Mélange de poses pondérées (poids de somme 1).
static func blend(poses: Array, weights: Array) -> Dictionary:
	var out := {}
	blend_into(out, poses, weights, poses.size())
	return out


## Comme blend, dans `out`, avec les `count` premières poses seulement.
static func blend_into(out: Dictionary, poses: Array, weights: Array, count: int) -> void:
	_reset(out)
	for i in count:
		var w: float = weights[i]
		var pose_i: Dictionary = poses[i]
		for key: String in out:
			out[key] += pose_i[key] * w


## Bras droit (et tronc) d'un geste `gesture` (WS.GESTURES) arrivé à `t`
## (fraction, 0 à 1), le regard incliné de `look_pitch` : {pivot: rotation,
## "weight": part du geste dans la pose finale}.
static func gesture_pose(gesture: int, t: float, look_pitch: float) -> Dictionary:
	t = clampf(t, 0.0, 1.0)
	# Le bras visé : à l'horizontale (PI / 2) quand on regarde droit devant.
	var aim := PI / 2.0 + look_pitch
	var out := {"weight": smoothstep(0.0, GESTURE_FADE_IN, t) * (1.0 - smoothstep(0.75, 1.0, t))}
	var shoulder := 0.0
	var elbow := 0.0
	var lean := 0.0
	var twist := 0.0
	var inward := 0.0
	if gesture == WS.GESTURE_DIG:
		if t < DIG_KEYS.x:
			var k := smoothstep(0.0, DIG_KEYS.x, t)
			shoulder = lerpf(aim * 0.5, DIG_RAISE, k)
			elbow = lerpf(0.4, DIG_RAISE_ELBOW, k)
			lean = lerpf(0.0, -DIG_LEAN * 0.3, k)
		else:
			var k := smoothstep(DIG_KEYS.x, DIG_KEYS.y, t)
			shoulder = lerpf(DIG_RAISE, aim - 0.25, k)
			elbow = lerpf(DIG_RAISE_ELBOW, DIG_STRIKE_ELBOW, k)
			lean = lerpf(-DIG_LEAN * 0.3, DIG_LEAN, k)
			twist = DIG_TWIST * k
	elif gesture == WS.GESTURE_PLACE:
		var k := smoothstep(0.0, PLACE_KEYS.x, t) * (1.0 - smoothstep(PLACE_KEYS.y, 1.0, t))
		shoulder = lerpf(0.3, aim, k)
		elbow = lerpf(PLACE_ELBOW.x, PLACE_ELBOW.y, k)
		lean = PLACE_LEAN * k
		twist = PLACE_TWIST * k
	elif gesture == WS.GESTURE_TEND:
		var k := tend_reach(t)
		shoulder = lerpf(0.3, aim, k)
		elbow = lerpf(TEND_ELBOW.x, TEND_ELBOW.y, k) + tend_stroke(t) * TEND_STROKE
		lean = TEND_LEAN * k
		twist = TEND_TWIST * k
	elif gesture == WS.GESTURE_EAT:
		var k := eat_reach(t)
		shoulder = lerpf(EAT_SHOULDER.x, EAT_SHOULDER.y, k)
		inward = EAT_SHOULDER_IN * k
		elbow = lerpf(EAT_ELBOW.x, EAT_ELBOW.y, k) - eat_bite(t) * EAT_BITE
		lean = EAT_LEAN * k
	else:
		out["weight"] = 0.0
	out["shoulder_r"] = Vector3(shoulder, inward, 0.08)
	out["elbow_r"] = Vector3(elbow, 0.0, 0.0)
	out["spine"] = Vector3(lean, twist, 0.0)
	return out


## Main tendue vers une bête, à `t` (fraction du geste) : 0 contre soi, 1 au
## plus près d'elle ; et la caresse, de -1 à 1, seulement main tendue.
static func tend_reach(t: float) -> float:
	return smoothstep(0.0, TEND_KEYS.x, t) * (1.0 - smoothstep(TEND_KEYS.y, 1.0, t))


static func tend_stroke(t: float) -> float:
	return sin(TAU * TEND_STROKES * t) * tend_reach(t)


## Main portée à la bouche, à `t` (fraction du geste) : 0 en bas, 1 à la
## bouche ; et la bouchée, de 0 (à la bouche) à 1 (un peu écartée).
static func eat_reach(t: float) -> float:
	return smoothstep(0.0, EAT_KEYS.x, t) * (1.0 - smoothstep(EAT_KEYS.y, 1.0, t))


static func eat_bite(t: float) -> float:
	var u := clampf((t - EAT_KEYS.x) / (EAT_KEYS.y - EAT_KEYS.x), 0.0, 1.0)
	return 0.5 - 0.5 * cos(TAU * EAT_BITES * u)


## Part affichée du bloc tenu à `t` (fraction du geste `gesture`) : 1, entier.
## Pour manger, il est rangé dès que la main monte (il rapetisse, puis 0) et
## revient quand elle redescend : on ne porte jamais une pierre à sa bouche.
static func held_share(gesture: int, t: float) -> float:
	if gesture != WS.GESTURE_EAT:
		return 1.0
	return 1.0 - clampf(eat_reach(t) / EAT_HELD_AWAY, 0.0, 1.0)


## Durée (s) du geste `gesture`, 0 s'il est inconnu.
static func gesture_time(gesture: int) -> float:
	match gesture:
		WS.GESTURE_DIG:
			return WS.AVATAR_DIG_TIME
		WS.GESTURE_PLACE:
			return WS.AVATAR_PLACE_TIME
		WS.GESTURE_TEND:
			return WS.AVATAR_TEND_TIME
		WS.GESTURE_EAT:
			return WS.AVATAR_EAT_TIME
	return 0.0


## Pose de l'émote `key` (WS.EMOTES) `t` secondes après son début, le regard
## incliné de `look_pitch` (rad) : {pivot: rotation, …, "weight": part de
## l'émote dans la pose finale (fondus d'entrée et de sortie)}. Seuls les
## pivots que l'émote anime y sont ; une émote en boucle a aussi "root" et
## "root_rot" (tout le corps). Clé inconnue : weight 0, aucun pivot.
## Toujours fini, quels que soient `t` et `look_pitch`.
static func emote_pose(key: String, t: float, look_pitch: float) -> Dictionary:
	var out := {"weight": 0.0}
	if not Emotes.is_known(key):
		return out
	t = maxf(t, 0.0) if is_finite(t) else 0.0
	look_pitch = clampf(look_pitch, -PI / 2.0, PI / 2.0) if is_finite(look_pitch) else 0.0
	var w := smoothstep(0.0, EMOTE_FADE_IN, t)
	var duration := Emotes.duration(key)
	if not Emotes.is_loop(key):
		w *= 1.0 - smoothstep(duration - EMOTE_FADE_OUT, duration, t)
	out["weight"] = w
	var breath := sin(TAU * t / IDLE_BREATH_PERIOD)
	match key:
		"waystone:wave":
			var a := TAU * WAVE_RATE * t
			out["shoulder_r"] = Vector3(WAVE_RAISE.x, 0.0, WAVE_RAISE.y + WAVE_SWING * sin(a))
			out["elbow_r"] = Vector3(WAVE_ELBOW + WAVE_ELBOW_SWING * sin(a + 0.8), 0.0, 0.0)
			out["spine"] = Vector3(0.02, 0.0, WAVE_LEAN)
			out["head"] = Vector3(0.05, 0.0, -WAVE_LEAN * 0.5)
		"waystone:point":
			var aim := clampf(PI / 2.0 + look_pitch, POINT_AIM_MARGIN, PI - POINT_AIM_MARGIN)
			var jab := exp(-pow((t - POINT_JAB_AT) / POINT_JAB_TIME, 2.0)) * POINT_JAB
			var k := smoothstep(0.0, EMOTE_FADE_IN, t)
			out["shoulder_r"] = Vector3(aim + jab, -POINT_TWIST, 0.06)
			out["elbow_r"] = Vector3(lerpf(POINT_ELBOW.x, POINT_ELBOW.y, k), 0.0, 0.0)
			out["spine"] = Vector3(-0.04, POINT_TWIST, 0.0)
		"waystone:clap":
			var together := pow(0.5 + 0.5 * cos(TAU * CLAP_RATE * t), 2.0)
			for side: String in ["l", "r"]:
				out["shoulder_" + side] = Vector3(CLAP_RAISE, lerpf(CLAP_APART, CLAP_TOGETHER, together), 0.1)
				out["elbow_" + side] = Vector3(CLAP_ELBOW, 0.0, 0.0)
			out["spine"] = Vector3(0.04, 0.0, 0.0)
			out["head"] = Vector3(0.1, 0.0, 0.0)
		"waystone:sit":
			out["root"] = Vector3(0.0, TAILOR_DROP, 0.0)
			out["root_rot"] = Vector3.ZERO
			out["hips"] = Vector3.ZERO
			out["spine"] = Vector3(TAILOR_LEAN + EMOTE_BREATH * breath, 0.0, 0.0)
			out["head"] = Vector3(0.06 - EMOTE_BREATH * 0.5 * breath, 0.0, 0.0)
			out["hip_r"] = TAILOR_HIP
			out["hip_l"] = TAILOR_HIP - Vector3(TAILOR_KNEE_GAP, 0.0, 0.0)
			out["knee_r"] = Vector3(TAILOR_KNEE, 0.0, 0.0)
			out["knee_l"] = Vector3(TAILOR_KNEE - TAILOR_KNEE_GAP, 0.0, 0.0)
			for side: String in ["l", "r"]:
				out["shoulder_" + side] = TAILOR_ARM + Vector3(EMOTE_BREATH * 0.5 * breath, 0.0, 0.0)
				out["elbow_" + side] = Vector3(TAILOR_ELBOW, 0.0, 0.0)
		"waystone:stargaze":
			out["root"] = Vector3(0.0, STARGAZE_DROP, 0.0)
			out["root_rot"] = Vector3(STARGAZE_TILT, 0.0, 0.0)
			out["hips"] = Vector3.ZERO
			out["spine"] = Vector3(EMOTE_BREATH * breath, 0.0, 0.0)
			out["head"] = Vector3(STARGAZE_CHIN, 0.0, 0.0)
			out["hip_r"] = Vector3(0.06, 0.0, 0.06)
			out["knee_r"] = Vector3(-0.08, 0.0, 0.0)
			out["hip_l"] = Vector3(STARGAZE_KNEE_UP.x, 0.0, 0.08)
			out["knee_l"] = Vector3(STARGAZE_KNEE_UP.y, 0.0, 0.0)
			for side: String in ["l", "r"]:
				out["shoulder_" + side] = STARGAZE_ARM
				out["elbow_" + side] = Vector3(STARGAZE_ELBOW, 0.0, 0.0)
		WS.REST_EMOTE:
			out["root"] = REST_ROOT
			out["root_rot"] = REST_TURN
			out["hips"] = Vector3.ZERO
			out["spine"] = Vector3(REST_SPINE + EMOTE_BREATH * breath, 0.0, 0.0)
			out["head"] = Vector3(REST_CHIN, 0.0, 0.0)
			out["hip_l"] = Vector3(REST_HIP.x, 0.0, 0.0)
			out["hip_r"] = Vector3(REST_HIP.y, 0.0, 0.0)
			out["knee_l"] = Vector3(REST_KNEE.x, 0.0, 0.0)
			out["knee_r"] = Vector3(REST_KNEE.y, 0.0, 0.0)
			out["shoulder_l"] = Vector3(REST_ARM.x, 0.0, 0.0)
			out["shoulder_r"] = Vector3(REST_ARM.y, 0.0, 0.0)
			out["elbow_l"] = Vector3(REST_ELBOW.x, 0.0, 0.0)
			out["elbow_r"] = Vector3(REST_ELBOW.y, 0.0, 0.0)
	return out


## Vrai si une émote en boucle doit s'arrêter : le personnage se déplace
## (vitesse horizontale `speed` au-dessus du seuil de marche, ou verticale
## `vertical_speed` d'un saut ou d'une chute), quitte le sol, est dans l'eau
## ou prend la barre. Chaque machine en décide d'après ce qu'elle voit, sans
## message « fin d'émote ».
static func emote_should_stop(speed: float, vertical_speed: float, on_ground: bool, in_water: bool,
		at_helm: bool) -> bool:
	if not is_finite(speed) or not is_finite(vertical_speed):
		return true
	return speed >= WS.AVATAR_WALK_MIN_SPEED or absf(vertical_speed) > WS.AVATAR_RISE_MIN_SPEED \
		or not on_ground or in_water or at_helm


## Angle visé d'un segment de pan d'écharpe (rotation x, z relative au
## segment précédent). `local_velocity` : vitesse dans le repère du tronc
## (z vers l'arrière), `parent_pitch` : inclinaison du tronc (négative penché
## en avant), `chain` : pan (0 ou 1), `segment` : 0 au cou.
static func scarf_target(local_velocity: Vector3, parent_pitch: float, time: float, chain: int,
		segment: int) -> Vector2:
	var forward := maxf(-local_velocity.z, 0.0)
	var lift := clampf(forward / WS.AVATAR_SCARF_FULL_SPEED, 0.0, 1.0) \
		+ clampf(-local_velocity.y / WS.AVATAR_SCARF_FULL_SPEED, 0.0, 1.0) * SCARF_FALL_LIFT / SCARF_LIFT
	lift = minf(lift, 1.0)
	var flutter := sin(time * SCARF_FLUTTER_RATE + segment * 1.3 + chain * 2.1) * SCARF_FLUTTER * lift
	var breeze := sin(time * SCARF_BREEZE_RATE + segment * 0.9 + chain * 1.7) * SCARF_BREEZE
	var segments := float(PasseurMesh.SCARF_SEGMENTS)
	var x := -(SCARF_LIFT * lift / segments) * (1.0 + SCARF_LIFT_GROWTH * segment) - flutter - absf(breeze)
	if segment == 0:
		# Penché en arrière, le pan pend droit (gravité) ; penché en avant, il
		# suit le dos (jamais dedans).
		x -= maxf(parent_pitch, 0.0)
	var side := clampf(-local_velocity.x / WS.AVATAR_SCARF_FULL_SPEED, -1.0, 1.0) * SCARF_SIDE / segments \
		+ breeze * 0.5
	return Vector2(minf(x, 0.0), side)



## Remet `out` à la pose de repos (toutes les rotations nulles).
static func _reset(out: Dictionary) -> void:
	out["root"] = Vector3.ZERO
	out["root_rot"] = Vector3.ZERO
	for j in JOINTS:
		out[j] = Vector3.ZERO


static func _idle(out: Dictionary, time: float) -> void:
	var breath := sin(TAU * time / IDLE_BREATH_PERIOD)
	var shift := sin(TAU * time / IDLE_SHIFT_PERIOD)
	out["spine"] = Vector3(IDLE_BREATH * breath, 0.0, -shift * IDLE_SHIFT * 0.5)
	out["hips"] = Vector3(0.0, 0.0, shift * IDLE_SHIFT)
	out["root"] = Vector3(shift * IDLE_SHIFT * 0.6, -0.006 * (breath + 1.0), 0.0)
	out["head"] = Vector3(-IDLE_BREATH * breath * 0.5, IDLE_LOOK * sin(TAU * time / IDLE_LOOK_PERIOD)
		* sin(TAU * time / (IDLE_LOOK_PERIOD * 0.43)), 0.0)
	for side: String in ["l", "r"]:
		out["shoulder_" + side] = Vector3(0.03 * breath, 0.0, IDLE_ARM_OUT + 0.02 * breath)
		out["elbow_" + side] = Vector3(IDLE_ELBOW, 0.0, 0.0)
	# La jambe qui porte le poids est tendue, l'autre fléchie.
	out["knee_l"] = Vector3(-IDLE_KNEE * (1.0 + shift), 0.0, 0.0)
	out["knee_r"] = Vector3(-IDLE_KNEE * (1.0 - shift), 0.0, 0.0)
	out["hip_l"] = Vector3(IDLE_KNEE * 0.5 * (1.0 + shift), 0.0, 0.03)
	out["hip_r"] = Vector3(IDLE_KNEE * 0.5 * (1.0 - shift), 0.0, 0.03)


## Cycle de pas (marche ou course) à l'angle `a` : cuisses en opposition,
## genou plié pendant que la jambe revient, bras en balancier opposé,
## rebond du corps (bas quand les jambes sont écartées), torsion des épaules.
static func _gait(out: Dictionary, a: float, amp: float, leg: float, knee: float, knee_base: float, arm: float,
		elbow: float, elbow_swing: float, arm_out: float, bob: float, lean: float, twist: float) -> void:
	var s := sin(a)
	var c := cos(a)
	out["hip_l"] = Vector3(leg * amp * s, 0.0, 0.0)
	out["hip_r"] = Vector3(-leg * amp * s, 0.0, 0.0)
	# Jambe qui avance (dérivée de l'angle positive) : genou plié.
	out["knee_l"] = Vector3(-(knee_base + knee * amp * maxf(0.0, c) ** 1.5), 0.0, 0.0)
	out["knee_r"] = Vector3(-(knee_base + knee * amp * maxf(0.0, -c) ** 1.5), 0.0, 0.0)
	out["shoulder_l"] = Vector3(-arm * amp * s, 0.0, arm_out)
	out["shoulder_r"] = Vector3(arm * amp * s, 0.0, arm_out)
	out["elbow_l"] = Vector3(elbow + elbow_swing * amp * maxf(0.0, -s), 0.0, 0.0)
	out["elbow_r"] = Vector3(elbow + elbow_swing * amp * maxf(0.0, s), 0.0, 0.0)
	out["root"] = Vector3(0.0, -bob * amp * s * s + bob * amp * 0.5, 0.0)
	out["hips"] = Vector3(0.0, twist * amp * s, 0.0)
	out["spine"] = Vector3(lean * amp, -twist * amp * s * 1.4, 0.0)
	out["head"] = Vector3(-lean * amp * 0.6, twist * amp * s * 0.4, 0.0)


static func _air(out: Dictionary, vspeed: float, time: float) -> void:
	var r := clampf(vspeed / WS.PLAYER_JUMP_VELOCITY, -1.0, 1.0)
	var rise := maxf(r, 0.0)
	var fall := maxf(-r, 0.0)
	var flail := sin(time * FALL_FLAIL_RATE) * FALL_FLAIL * fall
	out["hip_l"] = Vector3(AIR_TUCK_HIP.x * rise + FALL_LEG.x * fall, 0.0, 0.04)
	out["hip_r"] = Vector3(AIR_TUCK_HIP.y * rise + FALL_LEG.y * fall, 0.0, 0.04)
	out["knee_l"] = Vector3(-AIR_TUCK_KNEE * rise - FALL_KNEE * fall - 0.15, 0.0, 0.0)
	out["knee_r"] = Vector3(-AIR_TUCK_KNEE * 0.6 * rise - FALL_KNEE * 0.5 * fall - 0.1, 0.0, 0.0)
	var up := AIR_ARMS_UP * rise + FALL_ARMS_UP * fall
	var spread := AIR_ARMS_OUT * rise + FALL_ARMS_OUT * fall + 0.15
	var elbow := 0.5 * rise + FALL_ELBOW * fall + 0.3
	out["shoulder_l"] = Vector3(up + flail, 0.0, spread - flail * 0.5)
	out["shoulder_r"] = Vector3(up - flail, 0.0, spread + flail * 0.5)
	out["elbow_l"] = Vector3(elbow - flail, 0.0, 0.0)
	out["elbow_r"] = Vector3(elbow + flail, 0.0, 0.0)
	out["spine"] = Vector3(-0.1 * rise + 0.06 * fall, 0.0, 0.0)
	out["head"] = Vector3(0.05 * rise - 0.12 * fall, 0.0, 0.0)


## Crawl : corps à plat (pivoté autour du bassin), bras qui passent devant la
## tête puis tirent jusqu'à la hanche, et reviennent écartés et pliés.
## `slope` : la pente de sa trace dans l'eau (rad, > 0 : il remonte).
static func _crawl(out: Dictionary, a: float, slope: float = 0.0) -> void:
	out["root"] = Vector3(0.0, SWIM_RISE, SWIM_BACK)
	out["root_rot"] = Vector3(clampf(SWIM_PITCH + slope, SWIM_PITCHES.x, SWIM_PITCHES.y), 0.0, SWIM_ROLL * sin(a))
	out["head"] = Vector3(SWIM_HEAD_UP, 0.0, -SWIM_ROLL * sin(a) * 0.7)
	var mid := (SWIM_ARM_HIGH + SWIM_ARM_LOW) * 0.5
	var half := (SWIM_ARM_HIGH - SWIM_ARM_LOW) * 0.5
	for side: String in ["l", "r"]:
		var b := a + (PI if side == "r" else 0.0)
		# b de 0 à PI : traction sous l'eau ; de PI à 2 PI : retour par-dessus.
		var recovery := maxf(0.0, -sin(b))
		out["shoulder_" + side] = Vector3(mid + half * cos(b), 0.0, 0.12 + SWIM_ARM_OUT * recovery)
		out["elbow_" + side] = Vector3(0.2 + SWIM_ELBOW * recovery, 0.0, 0.0)
	var k := sin(a * SWIM_KICKS_PER_STROKE)
	out["hip_l"] = Vector3(-0.1 + SWIM_KICK * k, 0.0, 0.05)
	out["hip_r"] = Vector3(-0.1 - SWIM_KICK * k, 0.0, 0.05)
	out["knee_l"] = Vector3(-SWIM_KNEE * maxf(0.0, k) - 0.1, 0.0, 0.0)
	out["knee_r"] = Vector3(-SWIM_KNEE * maxf(0.0, -k) - 0.1, 0.0, 0.0)


## Surplace : droit, la tête hors de l'eau, bras qui godillent, jambes qui pédalent.
static func _tread(out: Dictionary, time: float) -> void:
	var a := TAU * TREAD_RATE * time
	out["root"] = Vector3(0.0, TREAD_RISE + TREAD_BOB * sin(a * 2.0), 0.0)
	out["root_rot"] = Vector3(-0.15, 0.0, 0.0)
	out["head"] = Vector3(0.12, 0.0, 0.0)
	out["shoulder_l"] = Vector3(TREAD_ARM.x + TREAD_ARM.y * sin(a), 0.0, TREAD_ARM_OUT)
	out["shoulder_r"] = Vector3(TREAD_ARM.x + TREAD_ARM.y * sin(a + PI), 0.0, TREAD_ARM_OUT)
	out["elbow_l"] = Vector3(TREAD_ELBOW, 0.0, 0.0)
	out["elbow_r"] = Vector3(TREAD_ELBOW, 0.0, 0.0)
	out["hip_l"] = Vector3(TREAD_LEG.x + TREAD_LEG.y * sin(a), 0.0, 0.1)
	out["hip_r"] = Vector3(TREAD_LEG.x + TREAD_LEG.y * sin(a + PI), 0.0, 0.1)
	out["knee_l"] = Vector3(-TREAD_KNEE.x - TREAD_KNEE.y * cos(a), 0.0, 0.0)
	out["knee_r"] = Vector3(-TREAD_KNEE.x - TREAD_KNEE.y * cos(a + PI), 0.0, 0.0)


## Se hisser : penché sur le bord, les deux mains à plat qui poussent, un genou déjà dessus.
static func _climb(out: Dictionary) -> void:
	out["root"] = Vector3(0.0, -0.1, 0.0)
	out["spine"] = Vector3(CLIMB_LEAN, 0.0, 0.0)
	out["head"] = Vector3(-CLIMB_LEAN * 0.7, 0.0, 0.0)
	for side: String in ["l", "r"]:
		out["shoulder_" + side] = Vector3(CLIMB_ARM.x, 0.0, 0.25)
		out["elbow_" + side] = Vector3(CLIMB_ARM.y, 0.0, 0.0)
	out["hip_r"] = Vector3(CLIMB_KNEE.x, 0.0, 0.2)
	out["knee_r"] = Vector3(CLIMB_KNEE.y, 0.0, 0.0)
	out["hip_l"] = Vector3(-0.15, 0.0, 0.05)
	out["knee_l"] = Vector3(-0.35, 0.0, 0.0)


static func _helm(out: Dictionary, turn: float, time: float) -> void:
	var breath := sin(TAU * time / IDLE_BREATH_PERIOD)
	turn = clampf(turn, -1.0, 1.0)
	out["root"] = Vector3(0.0, SIT_DROP, 0.0)
	out["hip_l"] = Vector3(SIT_HIP, 0.0, SIT_SPLAY)
	out["hip_r"] = Vector3(SIT_HIP, 0.0, SIT_SPLAY)
	out["knee_l"] = Vector3(SIT_KNEE, 0.0, 0.0)
	out["knee_r"] = Vector3(SIT_KNEE, 0.0, 0.0)
	out["spine"] = Vector3(SIT_LEAN + HELM_BREATH * breath, HELM_TWIST_BASE - HELM_TWIST * turn, 0.0)
	out["head"] = Vector3(-SIT_LEAN * 0.5, -(HELM_TWIST_BASE - HELM_TWIST * turn) * 0.8, 0.0)
	out["shoulder_r"] = HELM_ARM_R + Vector3(-HELM_SWEEP * turn, 0.0, 0.0)
	out["shoulder_l"] = HELM_ARM_L + Vector3(HELM_SWEEP * 0.6 * turn, 0.0, 0.0)
	out["elbow_r"] = Vector3(HELM_ELBOW.x, 0.0, 0.0)
	out["elbow_l"] = Vector3(HELM_ELBOW.y, 0.0, 0.0)
