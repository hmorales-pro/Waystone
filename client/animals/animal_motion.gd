class_name AnimalMotion
extends RefCounted
## Animations des bêtes (jalon 10), procédurales et déduites du mouvement
## affiché, comme celles du Passeur (AvatarMotion) : fonctions pures, testées.
## Rien ne passe par le réseau : l'instantané ne donne que l'activité
## (AnimalBrain.Activity), chaque machine en tire la même allure.
##
## Chaque attitude se lit par la posture et le mouvement, jamais par une
## couleur (docs/plan_jalon10.md §3.4), quel que soit l'archétype.
##
## Une pose est un dictionnaire : pièce (AnimalMesh.PIECES) -> rotation autour
## de son pivot (Vector3, radians, ordre de Godot YXZ), plus :
## - "root" (décalage du corps, blocs) et "root_rot" (rotation du corps autour
##   de son centre) ;
## - "squash" : écrasement (0 : aucun ; 0,3 : un tiers moins haut, plus large) ;
## - "tuck" : part des pattes rentrée sous le corps ;
## - "head_off" : décalage de la tête (cou tendu ou rentré, blocs) ;
## - "swell" : gonflement de la poche de la gorge.
## Tout est un écart à la pose de repos : deux poses se mêlent en les ajoutant,
## chacune à son poids (add).
##
## Signes : l'avant est vers -z ; x > 0 lève la tête et porte une patte qui
## pend vers l'avant ; z > 0 penche vers la gauche de la bête.

enum State { STAND, WALK, RUN, GRAZE, ALERT, LOOK, LIE, SWIM, HOP, STARTLE, HAPPY, EAT }
enum Gait { WALK, HOP, SWIM }

# --- Allures : amplitudes des pattes (rad), et longueur d'une foulée (blocs par
# cycle) au moins égale à une part de la longueur du corps.
const WALK_LEG := 0.48
const RUN_LEG := 0.92
const WALK_STRIDE_MIN := 0.55
const RUN_STRIDE_MIN := 1.5
const RUN_STRIDE := 1.5
const HOP_STRIDE := 2.1
const SWIM_STRIDE := 1.7
## Bonds hors de l'eau d'un corps de nageuse (leaps) : sans cesse au-dessus de
## LEAP_SPEED (blocs/s, elle file), un cycle sur LEAP_EVERY en croisière ; un
## bond dure ce qu'il dure, quelle que soit la vitesse : cycles par seconde.
const LEAP_SPEED := 4.0
const LEAP_EVERY := 3
const LEAP_RATE := 1.0
## Une bête qui nage ondule même sur place : cycles par seconde.
const SWIM_IDLE_RATE := 0.35
## Hauteur d'un bond (parts de la hauteur de la bête ; bond de joie).
const HOP_HEIGHT := 0.9
const HAPPY_HOP := 0.2
## Bonds de joie : cadence (rad/s).
const HAPPY_RATE := 10.0
## Sursaut : le recul est à son plus fort après STARTLE_PEAK secondes.
const STARTLE_PEAK := 0.12
## Elle regarde, la tête penchée (rad), quand un cou la porte : la pièce tourne
## à la base du cou, davantage le ferait paraître cassé.
const LOOK_TILT := 0.27
## Respiration (secondes par souffle) : debout, couchée.
const BREATH := 3.2
const SLEEP_BREATH := 5.0


## Allure d'une espèce : sa façon d'avancer, ou celle de son corps.
static func gait_of(def: Dictionary) -> Gait:
	if def["moves"] == "swim":
		return Gait.SWIM
	if def["moves"] == "hop" or def["body"] == AnimalMesh.HOPPER:
		return Gait.HOP
	return Gait.WALK


## Attitude à montrer : l'activité reçue, sauf quand le mouvement affiché la
## dément (elle glisse encore vers sa place, ou elle est déjà arrêtée).
## `speed` : vitesse affichée (blocs/s) ; `moving` : elle avançait déjà (marge
## contre le va-et-vient au seuil) ; `leaping` : une nageuse bondit hors de l'eau
## pendant ce cycle (leaps).
static func choose_state(speed: float, activity: AnimalBrain.Activity, gait: Gait, moving := false, leaping := false) -> State:
	# Une réponse au joueur se voit tout de suite, même en mouvement.
	match activity:
		AnimalBrain.Activity.STARTLE:
			return State.STARTLE
		AnimalBrain.Activity.HAPPY:
			return State.HAPPY
		AnimalBrain.Activity.EAT:
			return State.EAT
	if speed > (WS.ANIMAL_WALK_STOP_SPEED if moving else WS.ANIMAL_WALK_MIN_SPEED):
		match gait:
			Gait.SWIM:
				return State.RUN if leaping else State.SWIM
			Gait.HOP:
				return State.HOP
		return State.RUN if activity == AnimalBrain.Activity.RUN else State.WALK
	match activity:
		AnimalBrain.Activity.GRAZE:
			return State.GRAZE
		AnimalBrain.Activity.ALERT:
			return State.ALERT
		AnimalBrain.Activity.LOOK:
			return State.LOOK
		AnimalBrain.Activity.LIE:
			return State.LIE
	return State.SWIM if gait == Gait.SWIM else State.STAND


## La bête bondit-elle hors de l'eau pendant son cycle de nage numéro `cycle` ?
## Décidé au début du cycle, pour tout le cycle : jamais un bond à moitié. `m` :
## mesures du corps (une autre bête qui nage ne bondit pas).
static func leaps(speed: float, cycle: int, m: Dictionary) -> bool:
	return m["body"] == AnimalMesh.SWIMMER and speed > WS.ANIMAL_WALK_MIN_SPEED \
		and (speed > LEAP_SPEED or cycle % LEAP_EVERY == 0)


## Vrai si l'attitude fait avancer le corps.
static func is_moving(state: State) -> bool:
	return state == State.WALK or state == State.RUN or state == State.HOP or state == State.SWIM


## Blocs parcourus pendant un cycle : les pieds ne glissent pas.
static func stride(state: State, m: Dictionary) -> float:
	var length: float = (m["size"] as Vector3).z
	var legs: float = m["legs"]
	match state:
		State.RUN:
			return maxf(4.0 * legs * sin(RUN_LEG) * RUN_STRIDE, length * RUN_STRIDE_MIN)
		State.HOP:
			return length * HOP_STRIDE
		State.SWIM:
			return length * SWIM_STRIDE
	return maxf(4.0 * legs * sin(WALK_LEG), length * WALK_STRIDE_MIN)


## Avance de la phase (rad) pendant `delta` secondes à cette vitesse.
static func phase_step(state: State, speed: float, delta: float, m: Dictionary) -> float:
	if state == State.RUN and m["body"] == AnimalMesh.SWIMMER:
		return LEAP_RATE * delta * TAU
	var cycles := speed * delta / stride(state, m)
	if state == State.SWIM:
		cycles += SWIM_IDLE_RATE * delta
	return cycles * TAU


## Pose de l'attitude `state`. `clock` : secondes, en continu ; `since` : depuis
## le début de l'attitude ; `phase` : du cycle de pas (rad, périodique) ; `m` :
## mesures du corps (AnimalMesh.measures).
static func pose(state: State, clock: float, since: float, phase: float, m: Dictionary) -> Dictionary:
	match m["body"]:
		AnimalMesh.WALKER_BIRD:
			return _bird(state, clock, since, phase, m)
		AnimalMesh.HOPPER:
			return _hopper(state, clock, since, phase, m)
		AnimalMesh.CRAWLER:
			return _crawler(state, clock, since, phase, m)
		AnimalMesh.SWIMMER:
			return _swimmer(state, clock, since, phase, m)
	return _quadruped(state, clock, since, phase, m)


## Ajoute `weight` × `p` à la pose `into`.
static func add(into: Dictionary, p: Dictionary, weight: float) -> void:
	for key: String in p:
		if into.has(key):
			into[key] += p[key] * weight
		else:
			into[key] = p[key] * weight


## Repère du corps dans celui de la bête (origine au sol).
static func root_transform(p: Dictionary, m: Dictionary) -> Transform3D:
	var center: Vector3 = m["center"]
	var s: float = p.get("squash", 0.0)
	var turn := Transform3D(Basis.from_euler(p.get("root_rot", Vector3.ZERO)), Vector3.ZERO)
	var scale := Transform3D(Basis.from_scale(Vector3(1.0 + s * 0.4, 1.0 - s, 1.0 + s * 0.4)), Vector3.ZERO)
	return Transform3D(Basis.IDENTITY, p.get("root", Vector3.ZERO)) * scale * Transform3D(Basis.IDENTITY, center) * turn \
		* Transform3D(Basis.IDENTITY, -center)


## Repère d'une pièce dans celui du corps.
static func piece_transform(piece: String, p: Dictionary, m: Dictionary) -> Transform3D:
	var at: Vector3 = m["pivots"][piece]
	var size := Vector3.ONE
	match piece:
		AnimalMesh.HEAD:
			at += p.get("head_off", Vector3.ZERO)
		"sac":
			size *= 1.0 + float(p.get("swell", 0.0))
		"leg_fl", "leg_fr", "leg_bl", "leg_br":
			size.y = 1.0 - clampf(p.get("tuck", 0.0), 0.0, 0.9)
	return Transform3D(Basis.from_euler(p.get(piece, Vector3.ZERO)).scaled_local(size), at)


## Applique la pose aux nœuds : le corps `root`, et `nodes` (pièce -> nœud ; le
## présent, porté par une autre pièce, suit la sienne).
static func apply(p: Dictionary, m: Dictionary, root: Node3D, nodes: Dictionary) -> void:
	root.transform = root_transform(p, m)
	for piece: String in nodes:
		if piece != AnimalMesh.GIFT and piece != AnimalMesh.BODY:
			(nodes[piece] as Node3D).transform = piece_transform(piece, p, m)


# --- Aides ------------------------------------------------------------------------------

## De 0 à 1 et retour, en douceur : un recul, puis on se reprend à moitié.
static func _recoil(since: float) -> float:
	if since < STARTLE_PEAK:
		return smoothstep(0.0, STARTLE_PEAK, since)
	return lerpf(1.0, 0.55, smoothstep(STARTLE_PEAK, STARTLE_PEAK * 4.0, since))


## Regard qui se pose d'un côté, reste, puis passe à l'autre (-1 à 1).
static func _glance(clock: float, period: float) -> float:
	return clampf(sin(clock * TAU / period) * 3.0, -1.0, 1.0)


static func _breath(clock: float, period: float) -> float:
	return sin(clock * TAU / period)


## Pattes par quatre au même angle : avant, arrière.
static func _legs(p: Dictionary, front: Vector2, back: Vector2) -> void:
	p["leg_fl"] = Vector3(front.x, 0, -front.y)
	p["leg_fr"] = Vector3(front.x, 0, front.y)
	p["leg_bl"] = Vector3(back.x, 0, -back.y)
	p["leg_br"] = Vector3(back.x, 0, back.y)


# --- Quadrupèdes ------------------------------------------------------------------------

static func _quadruped(state: State, clock: float, since: float, phase: float, m: Dictionary) -> Dictionary:
	var h: float = (m["size"] as Vector3).y
	var length: float = (m["size"] as Vector3).z
	var legs: float = m["legs"]
	var p := {}
	match state:
		State.STAND:
			p["squash"] = 0.008 * _breath(clock, BREATH)
			p["head"] = Vector3(0.03 * _breath(clock, BREATH), 0.32 * _glance(clock, 9.0), 0)
			p["tail"] = Vector3(0, 0.35 * sin(clock * 5.0) * maxf(0.0, sin(clock * 0.8)), 0)
		State.WALK, State.HOP, State.SWIM:
			var s := WALK_LEG * sin(phase)
			p["leg_fl"] = Vector3(s, 0, 0)
			p["leg_br"] = Vector3(s, 0, 0)
			p["leg_fr"] = Vector3(-s, 0, 0)
			p["leg_bl"] = Vector3(-s, 0, 0)
			p["head"] = Vector3(-0.1 + 0.06 * sin(2.0 * phase), 0, 0)
			p["root"] = Vector3(0, 0.018 * h * cos(2.0 * phase), 0)
			p["root_rot"] = Vector3(0, 0, 0.025 * sin(phase))
			p["tail"] = Vector3(0, 0.2 * sin(phase), 0)
		State.RUN:
			# Galop : l'avant puis l'arrière, le corps bascule ; tête basse.
			p["leg_fl"] = Vector3(RUN_LEG * sin(phase), 0, 0)
			p["leg_fr"] = Vector3(RUN_LEG * sin(phase - 0.5), 0, 0)
			p["leg_bl"] = Vector3(RUN_LEG * sin(phase + PI - 0.3), 0, 0)
			p["leg_br"] = Vector3(RUN_LEG * sin(phase + PI - 0.8), 0, 0)
			p["root"] = Vector3(0, 0.07 * h * (0.5 + 0.5 * sin(phase + 0.6)), 0)
			p["root_rot"] = Vector3(0.11 * cos(phase), 0, 0)
			p["head"] = Vector3(-0.62 - 0.1 * cos(phase), 0, 0)
			p["head_off"] = Vector3(0, -0.02 * h, -0.02 * length)
			p["tail"] = Vector3(0.9, 0, 0)
		State.GRAZE:
			# Tête au ras du sol, un petit pas de temps en temps.
			var step := 0.16 * sin(clock * 0.9)
			_legs(p, Vector2(step, 0.05), Vector2(-step * 0.6, 0))
			p["head"] = Vector3(float(m["graze"]) + 0.07 * sin(clock * 5.5), 0.12 * _glance(clock, 7.0), 0)
			p["head_off"] = Vector3(0, -0.06 * h, -0.03 * length)
			p["root_rot"] = Vector3(-0.08, 0, 0)
			p["tail"] = Vector3(0, 0.4 * sin(clock * 4.0) * maxf(0.0, sin(clock * 0.7)), 0)
		State.ALERT:
			# Figée : rien ne bouge, le cou tendu, la queue levée.
			_legs(p, Vector2(-0.07, 0.06), Vector2(0.1, 0.06))
			p["head"] = Vector3(0.3, 0, 0)
			p["head_off"] = Vector3(0, 0.05 * h, 0)
			p["tail"] = Vector3(1.1, 0, 0)
		State.LOOK:
			p["head"] = Vector3(0.08, 0, LOOK_TILT * _glance(clock, 5.0))
			p["head_off"] = Vector3(0, 0, -0.03 * length)
			p["root_rot"] = Vector3(-0.03, 0, 0)
			p["tail"] = Vector3(0.3, 0.5 * sin(clock * 9.0), 0)
			p["squash"] = 0.008 * _breath(clock, BREATH)
		State.LIE:
			# Pattes repliées sous elle, tête basse, souffle lent.
			p["tuck"] = 0.45
			_legs(p, Vector2(1.4, 0.05), Vector2(1.4, 0.12))
			p["root"] = Vector3(0, -legs * 0.86, 0)
			p["head"] = Vector3(-0.42 + 0.03 * _breath(clock, SLEEP_BREATH), 0.35, 0)
			p["squash"] = 0.03 * _breath(clock, SLEEP_BREATH)
		State.STARTLE:
			var k := _recoil(since)
			_legs(p, Vector2(0.45 * k, 0.16 * k), Vector2(0.25 * k, 0.12 * k))
			p["squash"] = 0.24 * k
			p["root"] = Vector3(0, 0, 0.14 * length * k)
			p["root_rot"] = Vector3(0.12 * k, 0, 0)
			p["head"] = Vector3(-0.15 * k, 0, 0)
			p["head_off"] = Vector3(0, -0.03 * h, 0.03 * length) * k
			p["tail"] = Vector3(-0.4 * k, 0, 0)
		State.HAPPY:
			var up := absf(sin(since * HAPPY_RATE * 0.5))
			_legs(p, Vector2(0.4 * up, 0.0), Vector2(-0.4 * up, 0.0))
			p["root"] = Vector3(0, HAPPY_HOP * h * up, 0)
			p["root_rot"] = Vector3(0.1 * up, 0, 0)
			p["head"] = Vector3(0.36, 0, 0.12 * sin(since * HAPPY_RATE))
			p["head_off"] = Vector3(0, 0.03 * h, 0)
			p["tail"] = Vector3(0.7, 0.7 * sin(since * 16.0), 0)
		State.EAT:
			# Le museau tendu à hauteur de main, la mâchoire qui travaille.
			p["head"] = Vector3(-0.72 + 0.09 * sin(clock * 11.0), 0, 0.05 * sin(clock * 5.5))
			p["head_off"] = Vector3(0, -0.02 * h, -0.06 * length)
			p["root_rot"] = Vector3(-0.05, 0, 0)
			p["tail"] = Vector3(0.2, 0.45 * sin(clock * 7.0), 0)
	return p


# --- Oiseaux qui marchent ----------------------------------------------------------------

## Ailes ouvertes de `open` (rad) et ramenées en croix de `spread`.
static func _wings(p: Dictionary, open: float, spread: float) -> void:
	p["wing_l"] = Vector3(0, -spread, -open)
	p["wing_r"] = Vector3(0, spread, open)


static func _bird(state: State, clock: float, since: float, phase: float, m: Dictionary) -> Dictionary:
	var h: float = (m["size"] as Vector3).y
	var length: float = (m["size"] as Vector3).z
	var legs: float = m["legs"]
	var p := {}
	match state:
		State.STAND:
			# La tête tourne par à-coups, comme celle d'un oiseau.
			p["head"] = Vector3(0, 0.55 * _glance(clock, 4.6), 0)
			p["squash"] = 0.012 * _breath(clock, BREATH)
			p["tail"] = Vector3(0.12 * maxf(0.0, sin(clock * 1.7)), 0, 0)
		State.WALK, State.HOP, State.SWIM:
			var s := (WALK_LEG + 0.12) * sin(phase)
			p["leg_fl"] = Vector3(s, 0, 0)
			p["leg_fr"] = Vector3(-s, 0, 0)
			# La tête avance par à-coups à chaque pas.
			p["head_off"] = Vector3(0, 0, -0.05 * length * sin(2.0 * phase))
			p["head"] = Vector3(-0.05, 0, 0)
			p["root"] = Vector3(0, 0.02 * h * absf(cos(phase)), 0)
			p["root_rot"] = Vector3(0, 0, 0.07 * sin(phase))
		State.RUN:
			# Penchée en avant, cou tendu, ailes entrouvertes qui battent.
			p["leg_fl"] = Vector3(RUN_LEG * sin(phase), 0, 0)
			p["leg_fr"] = Vector3(-RUN_LEG * sin(phase), 0, 0)
			p["root"] = Vector3(0, 0.05 * h * absf(cos(phase)), 0)
			p["root_rot"] = Vector3(-0.22, 0, 0.08 * sin(phase))
			p["head"] = Vector3(-0.35, 0, 0)
			p["head_off"] = Vector3(0, -0.03 * h, -0.04 * length)
			_wings(p, 0.95 + 0.4 * sin(2.0 * phase), 0.75)
			p["tail"] = Vector3(0.25, 0, 0)
		State.GRAZE:
			var step := 0.22 * sin(clock * 1.1)
			p["leg_fl"] = Vector3(step, 0, 0)
			p["leg_fr"] = Vector3(-step, 0, 0)
			# Des coups de bec au sol.
			p["head"] = Vector3(float(m["graze"]) + 0.28 * maxf(0.0, sin(clock * 6.5)), 0.15 * _glance(clock, 5.0), 0)
			p["head_off"] = Vector3(0, -0.05 * h, -0.04 * length)
			p["root_rot"] = Vector3(-0.3, 0, 0)
			p["tail"] = Vector3(0.2, 0, 0)
		State.ALERT:
			# Toute droite, le cou étiré, immobile.
			p["root_rot"] = Vector3(0.22, 0, 0)
			p["leg_fl"] = Vector3(-0.22, 0, 0)
			p["leg_fr"] = Vector3(-0.22, 0, 0)
			p["head"] = Vector3(0.0, 0, 0)
			p["head_off"] = Vector3(0, 0.07 * h, 0)
			p["tail"] = Vector3(-0.3, 0, 0)
		State.LOOK:
			p["head"] = Vector3(0.12, 0, LOOK_TILT * _glance(clock, 3.6))
			p["head_off"] = Vector3(0, 0.01 * h, -0.04 * length)
			p["root_rot"] = Vector3(-0.06, 0, 0)
			p["squash"] = 0.012 * _breath(clock, BREATH)
		State.LIE:
			# Posée au sol, la tête rentrée dans les épaules.
			p["tuck"] = 0.8
			p["root"] = Vector3(0, -legs * 0.92, 0)
			p["head"] = Vector3(-0.2 + 0.02 * _breath(clock, SLEEP_BREATH), 0.5, 0)
			p["head_off"] = Vector3(0, -0.12 * h, 0.05 * length)
			p["squash"] = 0.04 * _breath(clock, SLEEP_BREATH)
		State.STARTLE:
			var k := _recoil(since)
			_wings(p, 1.5 * k, 1.0 * k)
			p["squash"] = 0.22 * k
			p["root"] = Vector3(0, 0, 0.16 * length * k)
			p["root_rot"] = Vector3(0.25 * k, 0, 0)
			p["head"] = Vector3(-0.2 * k, 0, 0)
			p["head_off"] = Vector3(0, -0.04 * h, 0.04 * length) * k
			p["leg_fl"] = Vector3(0.4 * k, 0, 0)
			p["leg_fr"] = Vector3(0.4 * k, 0, 0)
		State.HAPPY:
			var up := absf(sin(since * HAPPY_RATE * 0.5))
			_wings(p, 0.8 + 0.6 * sin(since * 24.0), 0.6)
			p["root"] = Vector3(0, HAPPY_HOP * h * up, 0)
			p["root_rot"] = Vector3(0.12, 0, 0)
			p["head"] = Vector3(0.3, 0, 0)
			p["head_off"] = Vector3(0, 0.04 * h, 0)
			p["tail"] = Vector3(0.4, 0.4 * sin(since * 16.0), 0)
		State.EAT:
			p["head"] = Vector3(-0.8 + 0.3 * maxf(0.0, sin(clock * 9.0)), 0, 0)
			p["head_off"] = Vector3(0, -0.02 * h, -0.05 * length)
			p["root_rot"] = Vector3(-0.12, 0, 0)
	return p


# --- Sauteurs (grenouilles) ----------------------------------------------------------------

static func _hopper(state: State, clock: float, since: float, phase: float, m: Dictionary) -> Dictionary:
	var h: float = (m["size"] as Vector3).y
	var length: float = (m["size"] as Vector3).z
	var p := {}
	# La gorge bat dès qu'elle est tranquille.
	var throat := 0.55 * maxf(0.0, sin(clock * 4.2))
	match state:
		State.STAND:
			p["swell"] = throat
			p["squash"] = 0.02 * _breath(clock, BREATH)
			p["head"] = Vector3(0, 0.2 * _glance(clock, 6.0), 0)
		State.WALK, State.RUN, State.HOP, State.SWIM:
			# Un bond par cycle : détente, vol, réception.
			var up := absf(sin(phase * 0.5))
			p["root"] = Vector3(0, HOP_HEIGHT * h * up, 0)
			p["root_rot"] = Vector3(0.32 * sin(phase), 0, 0)
			p["squash"] = 0.2 * (1.0 - up)
			_legs(p, Vector2(0.9 * up, 0.0), Vector2(-1.5 * up, 0.0))
			p["head"] = Vector3(0.12 * up, 0, 0)
		State.GRAZE:
			# À l'affût d'un moucheron : museau bas, coup de tête.
			p["head"] = Vector3(-0.3 + 0.4 * maxf(0.0, sin(clock * 2.6)) * maxf(0.0, sin(clock * 9.0)), 0.3 * _glance(clock, 5.0), 0)
			p["root_rot"] = Vector3(-0.16, 0, 0)
			p["swell"] = throat * 0.4
		State.ALERT:
			# Dressée sur les pattes de devant, la gorge immobile.
			p["root_rot"] = Vector3(0.3, 0, 0)
			p["root"] = Vector3(0, 0.12 * h, 0)
			p["leg_fl"] = Vector3(-0.3, 0, 0)
			p["leg_fr"] = Vector3(-0.3, 0, 0)
			p["head"] = Vector3(0.12, 0, 0)
		State.LOOK:
			p["root_rot"] = Vector3(0.14, 0, 0)
			p["head"] = Vector3(0.12, 0, 0.36 * _glance(clock, 4.0))
			p["swell"] = throat * 0.6
		State.LIE:
			# Aplatie, la tête posée, la gorge qui bat à peine.
			p["tuck"] = 0.4
			p["squash"] = 0.3 + 0.03 * _breath(clock, SLEEP_BREATH)
			p["head"] = Vector3(-0.14, 0, 0)
			p["head_off"] = Vector3(0, -0.06 * h, 0)
			p["swell"] = 0.12 * _breath(clock, SLEEP_BREATH)
		State.STARTLE:
			var k := _recoil(since)
			p["squash"] = 0.42 * k
			p["root"] = Vector3(0, 0, 0.25 * length * k)
			p["head"] = Vector3(-0.2 * k, 0, 0)
			_legs(p, Vector2(0.5 * k, 0.4 * k), Vector2(0, 0.35 * k))
		State.HAPPY:
			var up := absf(sin(since * HAPPY_RATE * 0.5))
			p["root"] = Vector3(0, HAPPY_HOP * 2.4 * h * up, 0)
			p["root_rot"] = Vector3(0.2, 0, 0)
			p["head"] = Vector3(0.3, 0, 0)
			p["swell"] = 0.9
			_legs(p, Vector2(0.3 * up, 0.2 * up), Vector2(-0.5 * up, 0.1))
		State.EAT:
			p["root_rot"] = Vector3(0.1, 0, 0)
			p["head"] = Vector3(0.18 + 0.16 * sin(clock * 10.0), 0, 0)
			p["head_off"] = Vector3(0, 0, -0.05 * length)
			p["swell"] = 0.25 + 0.25 * sin(clock * 10.0)
	return p


# --- Crabes --------------------------------------------------------------------------------

## Un crabe avance de côté : son corps se tourne de CRAB_TURN sur son chemin.
const CRAB_TURN := 1.25


## Pattes d'un crabe : `lift` les lève (rad), `sweep` les porte vers l'avant ;
## les deux groupes d'un côté sont en opposition.
static func _crab_legs(p: Dictionary, lift: Vector2, sweep: Vector2) -> void:
	p["leg_fl"] = Vector3(0, -sweep.x, -lift.x)
	p["leg_fr"] = Vector3(0, sweep.y, lift.y)
	p["leg_bl"] = Vector3(0, -sweep.y, -lift.y)
	p["leg_br"] = Vector3(0, sweep.x, lift.x)


static func _crawler(state: State, clock: float, since: float, phase: float, m: Dictionary) -> Dictionary:
	var h: float = (m["size"] as Vector3).y
	var length: float = (m["size"] as Vector3).z
	var low: float = m["belly_y"]
	var p := {}
	match state:
		State.STAND:
			# Les yeux tournent, une pince s'ouvre et se referme.
			p["head"] = Vector3(0.1 * sin(clock * 1.3), 0.4 * _glance(clock, 5.0), 0)
			p["claws"] = Vector3(0.08 * sin(clock * 1.6), 0, 0)
			p["squash"] = 0.015 * _breath(clock, BREATH)
		State.WALK, State.HOP, State.SWIM:
			_crab_legs(p, Vector2(0.4 * maxf(0.0, cos(phase)), 0.4 * maxf(0.0, -cos(phase))), Vector2(0.35 * sin(phase), -0.35 * sin(phase)))
			p["root_rot"] = Vector3(0, CRAB_TURN, 0.04 * sin(phase))
			p["root"] = Vector3(0, 0.05 * h * absf(sin(phase)), 0)
			p["head"] = Vector3(-0.1, -0.5, 0)
		State.RUN:
			# Pinces levées, le corps haut sur ses pattes.
			_crab_legs(p, Vector2(0.65 * maxf(0.0, cos(phase)), 0.65 * maxf(0.0, -cos(phase))), Vector2(0.55 * sin(phase), -0.55 * sin(phase)))
			p["root_rot"] = Vector3(0, CRAB_TURN, 0.09 * sin(phase))
			p["root"] = Vector3(0, h * (0.1 + 0.08 * absf(sin(phase))), 0)
			p["claws"] = Vector3(0.7, 0, 0)
			p["head"] = Vector3(-0.35, -0.5, 0)
		State.GRAZE:
			# Il porte le sable à sa bouche, une pince après l'autre.
			p["root_rot"] = Vector3(-0.2, 0, 0)
			p["claws"] = Vector3(-0.35 + 0.25 * sin(clock * 4.0), 0, 0.22 * sin(clock * 2.0))
			p["head"] = Vector3(-0.2, 0, 0)
			_crab_legs(p, Vector2.ZERO, Vector2(0.12 * sin(clock * 1.2), -0.12 * sin(clock * 1.2)))
		State.ALERT:
			# Pinces hautes, yeux dressés, plus rien ne bouge.
			p["claws"] = Vector3(0.75, 0, 0)
			p["root"] = Vector3(0, 0.16 * h, 0)
			p["root_rot"] = Vector3(0.12, 0, 0)
			p["head_off"] = Vector3(0, 0.08 * h, 0)
			_crab_legs(p, Vector2(-0.2, -0.2), Vector2.ZERO)
		State.LOOK:
			p["root_rot"] = Vector3(0.1, 0, 0.16 * _glance(clock, 4.4))
			p["head"] = Vector3(0, 0, 0.5 * _glance(clock, 4.4))
			p["claws"] = Vector3(0.12, 0, 0)
		State.LIE:
			# Posé sur le ventre, yeux couchés, pinces ramenées.
			p["tuck"] = 0.45
			p["root"] = Vector3(0, -low * 0.9, 0)
			p["head"] = Vector3(-1.2, 0, 0)
			p["claws"] = Vector3(-0.12, 0, 0)
			p["squash"] = 0.04 * _breath(clock, SLEEP_BREATH)
			_crab_legs(p, Vector2(0.45, 0.45), Vector2.ZERO)
		State.STARTLE:
			var k := _recoil(since)
			p["squash"] = 0.3 * k
			p["root"] = Vector3(0, 0, 0.25 * length * k)
			p["claws"] = Vector3(1.1 * k, 0, 0)
			p["head"] = Vector3(-0.9 * k, 0, 0)
			_crab_legs(p, Vector2(0.3, 0.3) * k, Vector2.ZERO)
		State.HAPPY:
			# Il fait danser ses pinces.
			var up := absf(sin(since * HAPPY_RATE * 0.5))
			p["root"] = Vector3(0, HAPPY_HOP * 1.6 * h * up, 0)
			p["claws"] = Vector3(0.85, 0, 0.35 * sin(since * HAPPY_RATE))
			p["root_rot"] = Vector3(0.1, 0, 0.12 * sin(since * HAPPY_RATE))
			p["head_off"] = Vector3(0, 0.05 * h, 0)
		State.EAT:
			p["claws"] = Vector3(0.35 + 0.3 * sin(clock * 10.0), 0, 0)
			p["head"] = Vector3(0.25, 0, 0)
			p["root_rot"] = Vector3(0.16, 0, 0)
	return p


# --- Bêtes qui nagent ----------------------------------------------------------------------

## Creux et sommet de l'ondulation (parts de la hauteur) autour de sa place à
## la surface (WS.ANIMAL_SWIM_RISE).
const SWIM_ARC := 0.42


static func _swimmer(state: State, clock: float, since: float, phase: float, m: Dictionary) -> Dictionary:
	var h: float = (m["size"] as Vector3).y
	var rise: float = m["lift"]
	var p := {"root": Vector3(0, rise, 0)}
	match state:
		State.STAND, State.WALK, State.HOP, State.SWIM:
			# Elle roule d'un creux à l'autre : le dos sort, puis replonge.
			p["root"] = Vector3(0, rise + SWIM_ARC * h * sin(phase), 0)
			p["root_rot"] = Vector3(0.26 * cos(phase), 0, 0.12 * sin(phase))
			p["tail"] = Vector3(0.42 * sin(phase - 0.9), 0, 0)
			_legs(p, Vector2(0.0, 0.15 * sin(phase)), Vector2.ZERO)
			p.erase("leg_bl")
			p.erase("leg_br")
		State.RUN:
			# Bond hors de l'eau.
			p["root"] = Vector3(0, rise + 1.1 * h * sin(phase), 0)
			p["root_rot"] = Vector3(0.6 * cos(phase), 0, 0.1 * sin(phase))
			p["tail"] = Vector3(0.6 * sin(phase - 0.9), 0, 0)
		State.GRAZE:
			# Elle fouille : nez vers le fond, la queue à la surface.
			p["root_rot"] = Vector3(-0.75 + 0.1 * sin(clock * 2.0), 0, 0)
			p["tail"] = Vector3(0.35 + 0.15 * sin(clock * 3.0), 0, 0)
		State.ALERT:
			# À plat, figée, la queue relevée.
			p["root"] = Vector3(0, rise + 0.22 * h, 0)
			p["tail"] = Vector3(0.6, 0, 0)
		State.LOOK:
			# Debout dans l'eau, la tête dehors, penchée vers toi.
			p["root"] = Vector3(0, rise + 0.7 * h + 0.06 * h * sin(clock * 2.2), 0)
			p["root_rot"] = Vector3(1.05, 0, 0.32 * _glance(clock, 5.0))
			p["tail"] = Vector3(-0.35 + 0.2 * sin(clock * 5.0), 0, 0)
		State.LIE:
			# Une bûche qui dort, à fleur d'eau.
			p["root"] = Vector3(0, rise + 0.08 * h + 0.05 * h * _breath(clock, SLEEP_BREATH), 0)
			p["root_rot"] = Vector3(0, 0, 0.1 * _breath(clock, SLEEP_BREATH * 2.0))
			p["tail"] = Vector3(-0.45, 0, 0)
		State.STARTLE:
			var k := _recoil(since)
			p["root"] = Vector3(0, rise - 0.35 * h * k, 0.12 * (m["size"] as Vector3).z * k)
			p["root_rot"] = Vector3(-0.35 * k, 0, 0.3 * k)
			p["squash"] = 0.2 * k
			p["tail"] = Vector3(0.8 * k, 0, 0)
		State.HAPPY:
			var up := absf(sin(since * HAPPY_RATE * 0.5))
			p["root"] = Vector3(0, rise + 1.2 * h * up, 0)
			p["root_rot"] = Vector3(0.7 * cos(since * HAPPY_RATE * 0.5), 0, 0.3 * sin(since * HAPPY_RATE))
			p["tail"] = Vector3(0.6 * sin(since * 14.0), 0, 0)
		State.EAT:
			p["root"] = Vector3(0, rise + 0.35 * h, 0)
			p["root_rot"] = Vector3(0.5 + 0.1 * sin(clock * 9.0), 0, 0)
			p["tail"] = Vector3(-0.2 + 0.15 * sin(clock * 6.0), 0, 0)
	return p
