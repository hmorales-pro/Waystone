class_name AnimalBrain
extends RefCounted
## Décisions d'une bête (jalon 10). Logique pure : fonctions statiques, des
## valeurs en entrée et en sortie, ni nœud, ni serveur, ni aléa (un hachage
## décide à la place) : mêmes entrées, même décision. Appelée par le serveur
## seul (AnimalKeeper), deux fois par seconde et par bête, et tout de suite
## sur une alerte ou un coup.
##
## Elle ne dit que ce que la bête VEUT : une activité, un but, une vitesse.
## Le chemin (colonne après colonne, sol, zones interdites) est l'affaire du
## gardien. Un joueur n'y est que sa position, sa vitesse mesurée et ce que la
## bête pense de lui : jamais son émote, son apparence ni ce qu'il tient.
##
## Bête (`beast`, voir new_beast) :
## - "pos" : Vector3 (pieds) ; "rank" : rang dans le troupeau (les places et
##   les fuites de chacune diffèrent) ; "activity", "goal" : la décision
##   précédente ; "hold" : secondes qui restent à l'occupation en cours ;
## - "alert" : ALERT_NONE, ou secondes qui restent à l'alerte (0 : finie, elle
##   fuit) ; "startle" : secondes qui restent au sursaut ; "flee" : secondes
##   qui restent à la fuite, devant "threat" (clé du joueur, vu en dernier en
##   "threat_pos") ;
## - "alarm" : clé du joueur que fuit une autre bête du troupeau, ou "" ;
## - "stuck" : bloquée WS.ANIMAL_BLOCKED_MAX décisions de suite, elle change
##   de but.
## Joueur proche (`near`) : {"key", "pos" : Vector3, "speed" : blocs/s,
## "wary" : elle se méfie de lui, "chased" : il l'a chassée aujourd'hui,
## "followed" : il l'a nourrie, elle le suit}.
##
## Décision : {"activity", "goal" : Vector2 (x, z), "speed", "face" : point à
## regarder (Vector2.INF : devant elle), "hold", "alert", "flee", "threat",
## "threat_pos"} ; les cinq derniers sont à rendre à la décision suivante.

## Activités (4 bits de l'instantané envoyé aux joueurs) : ne pas réordonner.
enum Activity { REST, WALK, RUN, GRAZE, ALERT, LOOK, LIE, SWIM, HOP, STARTLE, HAPPY, EAT }

const ALERT_NONE := -1.0
const NOWHERE := Vector2.INF

const SHY := "waystone:shy"
const CURIOUS := "waystone:curious"
const PLACID := "waystone:placid"

## Fuite : directions essayées autour de l'ancre, décalage d'une bête à
## l'autre (radians), marge au bord de la laisse, poids d'une direction qui
## mène vers la menace, prime au but déjà pris, et distance à laquelle le but
## est atteint.
const FLEE_DIRECTIONS := 12
const FLEE_RANK_ANGLE := 0.09
const FLEE_EDGE := 1.0
const FLEE_TOWARD_WEIGHT := 2.0
const FLEE_KEEP_BONUS := 2.0
const REACHED := 1.0
## Curieuse : arrêtée à « stop » + STOP_SLACK (elle avance d'une colonne à la
## fois) ; chacune arrive sous un angle un peu différent (radians par rang).
const STOP_SLACK := 0.6
const LOOK_RANK_ANGLE := 0.5
## Nourrie, elle suit : chacune un peu de côté (radians par rang ; plus grand,
## elle tournerait autour d'un joueur qui marche), à l'allure qui la mène à sa
## place en FOLLOW_STRIDE secondes (plus qu'entre deux décisions : elle ne
## s'arrête pas entre les deux), « en courant » au-delà de FOLLOW_RUN fois son
## pas.
const FOLLOW_RANK_ANGLE := 0.12
const FOLLOW_STRIDE := 0.6
const FOLLOW_RUN := 2.0
## Placide bousculée : elle s'écarte de STEP_ASIDE blocs.
const STEP_ASIDE := 2.0
## Couchée : à moins de BED_RADIUS blocs de l'ancre, à une place à elle
## (angle d'or d'un rang à l'autre).
const BED_RADIUS := 3.0
const BED_FIRST := 1.0
const BED_RANK_STEP := 0.7
const GOLDEN_ANGLE := 2.399963
## Occupations calmes, en pour cent (le reste : flâner dans la laisse) et leur
## durée (secondes : minimum, étendue).
const GRAZE_PERCENT := 40
const REST_PERCENT := 25
const HOLD_MIN := 2.0
const HOLD_SPREAD := 4.0
## Une flânerie qui n'aboutit pas s'arrête d'elle-même.
const WANDER_HOLD := 10.0


## Bête au réveil, en `pos` : rien ne l'occupe encore.
static func new_beast(pos: Vector3, rank := 0) -> Dictionary:
	return {"pos": pos, "rank": rank, "activity": Activity.REST, "goal": Vector2(pos.x, pos.z), "hold": 0.0,
		"alert": ALERT_NONE, "startle": 0.0, "flee": 0.0, "threat": "", "threat_pos": NOWHERE, "alarm": "",
		"stuck": false}


## Vrai si l'espèce est dans ses heures (« active ») à la phase `phase` du
## jour (0 : minuit). Comportement et image seulement.
static func awake_hours(def: Dictionary, phase: float) -> bool:
	match def["active"]:
		"day":
			return DayCycle.daylight(phase) >= 0.5
		"night":
			return DayCycle.daylight(phase) < 0.5
	return true


## Vrai si un joueur qui va à `speed` blocs/s est calme.
static func is_calm(speed: float) -> bool:
	return speed <= WS.ANIMAL_CALM_SPEED


## Distance à laquelle le joueur `p` (entrée de `near`) menace une bête de
## l'espèce : 0 s'il ne la menace pas.
## - chassée par lui aujourd'hui : WS.ANIMAL_SHOO_DISTANCE, à toute vitesse ;
## - nourrie par lui, elle le suit : jamais, même s'il court ;
## - craintive : « flee » (ou « alarm » si elle est plus grande) s'il n'est
##   pas calme ou si elle se méfie de lui ;
## - les autres : WS.ANIMAL_WARY_DISTANCE si elles se méfient de lui.
static func threat_distance(def: Dictionary, p: Dictionary) -> float:
	if p["chased"]:
		return WS.ANIMAL_SHOO_DISTANCE
	if p["followed"]:
		return 0.0
	if def["temper"] == SHY:
		if p["wary"] or not is_calm(p["speed"]):
			return maxf(def["senses"]["flee"], def["senses"]["alarm"])
		return 0.0
	return WS.ANIMAL_WARY_DISTANCE if p["wary"] else 0.0


## Joueur qui menace la bête (le plus proche ; égalité : par clé), ou {} :
## {"key", "pos", "at_once" : elle fuit sans s'être figée}. Une craintive
## alarmée par une autre du troupeau (« alarm ») craint aussi ce joueur-là,
## où qu'il soit, sauf si elle le suit. Sans se figer : une bête chassée ou
## méfiante, sauf une craintive au-delà de « alarm ».
static func threat(beast: Dictionary, def: Dictionary, near: Array) -> Dictionary:
	var out := {}
	var best := INF
	var pos: Vector3 = beast["pos"]
	var shy: bool = def["temper"] == SHY
	for p: Dictionary in near:
		var d := pos.distance_to(p["pos"])
		var alarmed: bool = shy and beast["alarm"] == p["key"] and not p["followed"]
		var reach := threat_distance(def, p)
		if not alarmed and (reach <= 0.0 or d > reach):
			continue
		if d < best or (d == best and p["key"] < out["key"]):
			best = d
			var at_once: bool = p["chased"] or not shy or d <= float(def["senses"]["alarm"])
			out = {"key": p["key"], "pos": p["pos"], "at_once": at_once}
	return out


## Ce que veut la bête (voir l'en-tête). `anchor` : ancre du troupeau (x, z) ;
## `leash` : sa laisse (blocs), × WS.ANIMAL_FLEE_LEASH_FACTOR en fuite,
## × WS.ANIMAL_FOLLOW_LEASH_FACTOR quand elle suit quelqu'un (ou jusqu'à
## beast["lure"] blocs, la pierre à énigme qui l'attend) ;
## `phase` : phase du jour ; `h` : hachage de cette décision.
static func decide(beast: Dictionary, def: Dictionary, near: Array, anchor: Vector2, leash: float, phase: float,
		h: int) -> Dictionary:
	var here := _flat(beast["pos"])
	var out := {"activity": Activity.REST, "goal": here, "speed": 0.0, "face": NOWHERE, "hold": 0.0,
		"alert": ALERT_NONE, "flee": 0.0, "threat": "", "threat_pos": NOWHERE}
	# 1. Touchée : elle sursaute, puis fuit (le gardien a posé la fuite).
	if beast["startle"] > 0.0:
		out["activity"] = Activity.STARTLE
		_keep_flight(out, beast)
		out["face"] = beast["threat_pos"]
		return out
	# 2. Menacée : figée un instant, puis en fuite.
	var danger := threat(beast, def, near)
	var fleeing: bool = beast["flee"] > 0.0
	if not danger.is_empty():
		var alert: float = beast["alert"]
		out["threat"] = danger["key"]
		out["threat_pos"] = _flat(danger["pos"])
		if not fleeing and not danger["at_once"] and alert != 0.0:
			out["alert"] = WS.ANIMAL_ALERT_SECONDS if alert < 0.0 else alert
			out["activity"] = Activity.ALERT
			out["face"] = out["threat_pos"]
			return out
		out["flee"] = WS.ANIMAL_FLEE_SECONDS
		return _run_away(out, beast, def, anchor, leash)
	if beast["alert"] > 0.0:
		# La menace s'est calmée : elle finit de guetter.
		out["alert"] = beast["alert"]
		out["activity"] = Activity.ALERT
		out["face"] = beast["threat_pos"]
		out["threat_pos"] = beast["threat_pos"]
		return out
	if fleeing:
		_keep_flight(out, beast)
		return _run_away(out, beast, def, anchor, leash)
	# 3. Nourrie : elle suit ce joueur-là.
	for p: Dictionary in near:
		if p["followed"]:
			return _follow(out, beast, def, p, anchor, leash)
	# 4. Des joueurs calmes tout près.
	match def["temper"]:
		CURIOUS:
			if _approach(out, beast, def, near, anchor, leash):
				return out
		PLACID:
			if _step_aside(out, beast, def, near, anchor, leash, h):
				return out
	# 5. Sortie de sa laisse (après une fuite, ou pour avoir suivi quelqu'un) :
	# elle rentre, au pas. Si elle n'a pas pu (bloquée), elle reste d'abord à ce
	# qui l'occupe, ou couchée.
	var lying: bool = beast["activity"] == Activity.LIE and not awake_hours(def, phase)
	if here.distance_to(anchor) > leash and not beast["stuck"] and beast["hold"] <= 0.0 and not lying:
		return go(out, def, bed_of(beast, anchor), Activity.WALK)
	# 6. Hors de ses heures : couchée près de l'ancre.
	if not awake_hours(def, phase):
		var bed := bed_of(beast, anchor)
		if beast["stuck"] or lying or here.distance_to(bed) <= REACHED:
			out["activity"] = Activity.LIE
			return out
		return go(out, def, bed, Activity.WALK)
	# 7. Craintive qu'un joueur calme approche : elle reste et broute.
	if def["temper"] == SHY and _calm_within(beast, near, def["senses"]["flee"]) != null:
		out["activity"] = _rest_activity(def, Activity.GRAZE)
		return out
	return _idle(out, beast, def, anchor, leash, h)


## Place où se couche la bête, à elle dans le troupeau.
static func bed_of(beast: Dictionary, anchor: Vector2) -> Vector2:
	var rank: int = beast["rank"]
	return anchor + Vector2.from_angle(rank * GOLDEN_ANGLE) * minf(BED_FIRST + rank * BED_RANK_STEP, BED_RADIUS)


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


static func _keep_flight(out: Dictionary, beast: Dictionary) -> void:
	out["flee"] = beast["flee"]
	out["threat"] = beast["threat"]
	out["threat_pos"] = beast["threat_pos"]


## Aller vers `goal`, au pas (ou en courant), selon l'allure de l'espèce.
static func go(out: Dictionary, def: Dictionary, goal: Vector2, activity: Activity) -> Dictionary:
	out["goal"] = goal
	out["speed"] = def["speed"]["run" if activity == Activity.RUN else "walk"]
	match def["moves"]:
		"swim":
			activity = Activity.SWIM
		"hop":
			activity = Activity.HOP
	out["activity"] = activity
	return out


## Occupation sur place : une bête qui nage ne fait que nager.
static func _rest_activity(def: Dictionary, activity: Activity) -> Activity:
	return Activity.SWIM if def["moves"] == "swim" else activity


## Fuite devant out["threat_pos"] : le point du bord de la laisse de fuite le
## plus loin de la menace, sans passer devant elle. Arrivée au bout, elle fait
## face, à l'arrêt.
static func _run_away(out: Dictionary, beast: Dictionary, def: Dictionary, anchor: Vector2, leash: float) -> Dictionary:
	var here := _flat(beast["pos"])
	var from: Vector2 = out["threat_pos"]
	if not from.is_finite():
		from = anchor
	var radius := maxf(leash * WS.ANIMAL_FLEE_LEASH_FACTOR - FLEE_EDGE, 0.0)
	var to_threat := (from - here).normalized()
	var kept: Vector2 = beast["goal"] if beast["flee"] > 0.0 else NOWHERE
	var best := -INF
	var goal := here
	for i in FLEE_DIRECTIONS:
		var a := i * TAU / FLEE_DIRECTIONS + int(beast["rank"]) * FLEE_RANK_ANGLE
		var q := anchor + Vector2.from_angle(a) * radius
		var score := q.distance_to(from) - radius * FLEE_TOWARD_WEIGHT * maxf((q - here).normalized().dot(to_threat), 0.0)
		if kept.is_finite() and q.distance_squared_to(kept) <= REACHED:
			score += -radius if beast["stuck"] else FLEE_KEEP_BONUS
		if score > best:
			best = score
			goal = q
	if here.distance_to(goal) <= REACHED:
		out["goal"] = goal
		out["activity"] = Activity.ALERT
		out["face"] = from
		return out
	return go(out, def, goal, Activity.RUN)


## Joueur calme (ni méfiance, ni chasse) le plus proche à `distance` blocs ou
## moins (égalité : par clé), ou null.
static func _calm_within(beast: Dictionary, near: Array, distance: float) -> Variant:
	var out: Variant = null
	var best := INF
	var pos: Vector3 = beast["pos"]
	for p: Dictionary in near:
		if p["wary"] or p["chased"] or not is_calm(p["speed"]):
			continue
		var d := pos.distance_to(p["pos"])
		if d <= distance and (d < best or (d == best and p["key"] < out["key"])):
			best = d
			out = p
	return out


## Curieuse : va vers le joueur calme le plus proche, s'arrête à « stop » et
## le regarde, sans sortir de sa laisse. Faux s'il n'y en a pas, ou si elle est
## hors de sa laisse : elle y rentre d'abord.
static func _approach(out: Dictionary, beast: Dictionary, def: Dictionary, near: Array, anchor: Vector2,
		leash: float) -> bool:
	if _flat(beast["pos"]).distance_to(anchor) > leash:
		return false
	var p: Variant = _calm_within(beast, near, def["senses"]["approach"])
	if p == null:
		return false
	_come_near(out, beast, def, _flat(p["pos"]), def["senses"]["stop"], LOOK_RANK_ANGLE, anchor, leash)
	return true


## Nourrie : reste à WS.ANIMAL_FOLLOW_GAP blocs du joueur `p`, d'autant plus vite
## qu'il est loin, dans sa longue laisse ; au bout, elle s'arrête et le regarde.
static func _follow(out: Dictionary, beast: Dictionary, def: Dictionary, p: Dictionary, anchor: Vector2,
		leash: float) -> Dictionary:
	_come_near(out, beast, def, _flat(p["pos"]), WS.ANIMAL_FOLLOW_GAP, FOLLOW_RANK_ANGLE, anchor,
		maxf(leash * WS.ANIMAL_FOLLOW_LEASH_FACTOR, beast.get("lure", 0.0)))
	if out["speed"] <= 0.0:
		return out
	var walk: float = def["speed"]["walk"]
	var pace := clampf(_flat(beast["pos"]).distance_to(out["goal"]) / FOLLOW_STRIDE, walk, def["speed"]["run"])
	out["speed"] = pace
	if out["activity"] == Activity.WALK and pace > walk * FOLLOW_RUN:
		out["activity"] = Activity.RUN
	return out


## Va au pas jusqu'à `stop` blocs du joueur en `at`, s'y arrête et le regarde ;
## chacune arrive sous un angle à elle (`rank_angle` par rang). Jamais à plus de
## `reach` blocs de l'ancre.
static func _come_near(out: Dictionary, beast: Dictionary, def: Dictionary, at: Vector2, stop: float, rank_angle: float,
		anchor: Vector2, reach: float) -> void:
	var here := _flat(beast["pos"])
	out["face"] = at
	var goal := here
	if here.distance_to(at) > stop + STOP_SLACK:
		var rank: int = beast["rank"]
		var side := (rank + 1) / 2 * rank_angle * (1.0 if rank % 2 == 1 else -1.0)
		goal = at + (here - at).normalized().rotated(side) * stop
		goal = anchor + (goal - anchor).limit_length(maxf(reach - FLEE_EDGE, 0.0))
	var looking: bool = beast["activity"] == Activity.LOOK and beast["hold"] > 0.0
	if here.distance_to(goal) <= REACHED or beast["stuck"] or looking:
		out["activity"] = Activity.LOOK
		# Pas de chemin vers lui : elle le regarde d'où elle est, un moment.
		out["hold"] = HOLD_MIN if beast["stuck"] else maxf(beast["hold"], 0.0)
		return
	go(out, def, goal, Activity.WALK)


## Placide : s'écarte d'un pas d'un joueur à « bump » blocs ou moins (calme ou
## non : elle ne fuit pas). Faux si personne ne la bouscule.
static func _step_aside(out: Dictionary, beast: Dictionary, def: Dictionary, near: Array, anchor: Vector2,
		leash: float, h: int) -> bool:
	var pos: Vector3 = beast["pos"]
	var by: Variant = null
	var best: float = def["senses"]["bump"]
	for p: Dictionary in near:
		var d := pos.distance_to(p["pos"])
		if d < best or (d == best and (by == null or p["key"] < by["key"])):
			best = d
			by = p
	if by == null:
		return false
	var here := _flat(pos)
	var away := (here - _flat(by["pos"])).normalized()
	if away == Vector2.ZERO or beast["stuck"]:
		away = Vector2.from_angle((h % 360) * TAU / 360.0)
	var goal := here + away * STEP_ASIDE
	if goal.distance_to(anchor) > leash:
		# Au bord de sa laisse : de côté, vers l'intérieur.
		var side := away.orthogonal()
		goal = here + (side if (here + side).distance_to(anchor) < (here - side).distance_to(anchor) else -side) * STEP_ASIDE
	go(out, def, goal, Activity.WALK)
	return true


## Rien ne la presse : elle continue ce qu'elle faisait, ou brouter, se
## reposer, flâner dans sa laisse, tiré du hachage.
static func _idle(out: Dictionary, beast: Dictionary, def: Dictionary, anchor: Vector2, leash: float, h: int) -> Dictionary:
	var here := _flat(beast["pos"])
	var hold: float = beast["hold"]
	var goal: Vector2 = beast["goal"]
	var going := here.distance_to(goal) > REACHED
	if hold > 0.0 and not beast["stuck"]:
		var act: Activity = beast["activity"]
		if act == Activity.GRAZE or act == Activity.REST or (act == Activity.SWIM and not going):
			out["activity"] = act
			out["hold"] = hold
			return out
		if going and (act == Activity.WALK or act == Activity.SWIM or act == Activity.HOP):
			out["hold"] = hold
			return go(out, def, goal, Activity.WALK)
	var roll := h % 100
	if roll >= GRAZE_PERCENT + REST_PERCENT:
		var r := sqrt(float((h >> 8) % 1000) / 1000.0) * maxf(leash - FLEE_EDGE, 0.0)
		var a := float((h >> 18) % 360) * TAU / 360.0
		out["hold"] = WANDER_HOLD
		return go(out, def, anchor + Vector2.from_angle(a) * r, Activity.WALK)
	out["hold"] = HOLD_MIN + HOLD_SPREAD * float((h >> 8) % 1000) / 1000.0
	out["activity"] = _rest_activity(def, Activity.GRAZE if roll < GRAZE_PERCENT else Activity.REST)
	return out
