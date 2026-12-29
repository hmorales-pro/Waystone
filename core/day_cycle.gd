class_name DayCycle
extends RefCounted
## Cycle jour/nuit : fonctions pures de l'heure du monde `t`, en jours écoulés
## (un flottant : 3,6 = quatrième jour, 14 h 24). Le serveur fait avancer
## l'heure ; les clients s'en servent pour le ciel, le soleil, la lune et les
## lumières (client/sky_controller.gd, client/block_lights.gd).
##
## La nuit est courte, claire et sans menace. Une seule règle en dépend : on y dort, et
## quand tous dorment, elle passe (core/night_rest.gd).

const HOURS_PER_DAY := 24
const MINUTES_PER_HOUR := 60
## Pas de la recherche de la tombée de la nuit (précision 2^-40 jour).
const NIGHTFALL_SEARCH_STEPS := 40

static var _nightfall_phase := -1.0


## Moment de la journée, de 0 à 1 : 0 = minuit, 0,25 = lever, 0,5 = midi,
## 0,75 = coucher.
static func phase(t: float) -> float:
	return fposmod(t, 1.0)


## Hauteur du soleil (sinus de son élévation, de -1 à 1) : 0 au lever et au
## coucher, 1 à midi, -1 à minuit. La lune est à l'opposé.
static func sun_elevation(t: float) -> float:
	return sin((phase(t) - 0.25) * TAU)


## Direction vers le soleil (unitaire) : lever à l'est (+X), midi au sud
## (course inclinée de WS.SUN_TILT), coucher à l'ouest.
static func sun_direction(t: float) -> Vector3:
	var angle := (phase(t) - 0.25) * TAU
	return Vector3(cos(angle), sin(angle) * cos(WS.SUN_TILT), sin(angle) * sin(WS.SUN_TILT))


## Direction vers la lune (unitaire) : à l'opposé du soleil, relevée vers le
## zénith de WS.MOON_LIFT. Au crépuscule, elle éclaire donc déjà le sol d'en
## haut (rasante, elle le laisserait presque noir juste après le coucher).
static func moon_direction(t: float) -> Vector3:
	return (-sun_direction(t) + Vector3.UP * WS.MOON_LIFT).normalized()


## « Haut » des lumières du ciel (pour Basis.looking_at) : perpendiculaire à
## la course du soleil, jamais parallèle à sa direction ni à celle de la lune.
static func sky_up() -> Vector3:
	return Vector3(0.0, -sin(WS.SUN_TILT), cos(WS.SUN_TILT))


## Niveau de jour, de 0 (nuit pleine) à 1 (plein jour), continu.
static func daylight(t: float) -> float:
	return smoothstep(WS.DAY_BIAS - WS.TWILIGHT, WS.DAY_BIAS + WS.TWILIGHT, sun_elevation(t))


## Énergie de la lumière ambiante : jamais sous WS.NIGHT_AMBIENT.
static func ambient_energy(t: float) -> float:
	return lerpf(WS.NIGHT_AMBIENT, WS.DAY_AMBIENT, daylight(t))


## Part du soleil dans la lumière directe, de 0 (sous l'horizon) à 1 (un peu
## au-dessus, à partir de WS.SUN_RISE_FULL de hauteur).
static func sun_factor(t: float) -> float:
	return smoothstep(WS.SUN_RISE_START, WS.SUN_RISE_FULL, sun_elevation(t))


## Énergie du soleil : nulle sous l'horizon, pleine un peu au-dessus.
static func sun_energy(t: float) -> float:
	return WS.SUN_ENERGY * sun_factor(t)


## Part de la lumière de nuit (lune, couleur d'ambiance de nuit) : tout ce
## que le soleil n'éclaire pas encore. Le crépuscule reste ainsi éclairé
## comme la nuit, jusqu'à ce que le soleil prenne le relais.
static func night_factor(t: float) -> float:
	return 1.0 - sun_factor(t)


## Énergie de la lune : pleine tant que le soleil est couché, elle s'efface
## quand il se lève.
static func moon_energy(t: float) -> float:
	return WS.MOON_ENERGY * night_factor(t)


## Poids de la palette du crépuscule : 1 au milieu de la transition, 0 en
## plein jour et en pleine nuit.
static func dusk_weight(t: float) -> float:
	return 1.0 - absf(2.0 * daylight(t) - 1.0)


## Minutes écoulées depuis le début du monde, arrondies (0,3 jour donne bien
## 7 h 12 et non 7 h 11, malgré l'arrondi des flottants).
static func total_minutes(t: float) -> int:
	return roundi(maxf(t, 0.0) * HOURS_PER_DAY * MINUTES_PER_HOUR)


## Numéro du jour, à partir de 1 (un monde neuf est au jour 1).
static func day_number(t: float) -> int:
	return total_minutes(t) / (HOURS_PER_DAY * MINUTES_PER_HOUR) + 1


## Numéro de la nuit : d'une aube à l'autre, celui du jour où elle a commencé.
static func night_number(t: float) -> int:
	return floori(maxf(t, 0.0) - WS.DAWN_PHASE) + 1


## Texte de l'horloge : « Jour 4, 14:24 ».
static func clock_text(t: float) -> String:
	var minutes := total_minutes(t) % (HOURS_PER_DAY * MINUTES_PER_HOUR)
	return "Jour %d, %02d:%02d" % [day_number(t), minutes / MINUTES_PER_HOUR, minutes % MINUTES_PER_HOUR]


## Moment de la journée en clair (« aube », « matin », « midi »,
## « après-midi », « soir », « nuit »), d'après la phase et WS.DAY_MOMENTS.
## Compté en minutes arrondies, comme l'horloge : 3,30 est bien le matin
## (fposmod(3,30, 1) donne 0,2999…), et le moment change avec le jour.
static func moment_name(t: float) -> String:
	var minutes := total_minutes(t) % (HOURS_PER_DAY * MINUTES_PER_HOUR)
	var moment := WS.DAY_MOMENT_NIGHT
	for m: Array in WS.DAY_MOMENTS:
		if minutes >= roundi(float(m[0]) * HOURS_PER_DAY * MINUTES_PER_HOUR):
			moment = str(m[1])
	return moment


## Texte du compteur de jours : « Jour 4 · matin » (pas d'heure exacte).
static func day_line_text(t: float) -> String:
	return "Jour %d · %s" % [day_number(t), moment_name(t)]


## Vrai si le lever du soleil (phase WS.DAWN_PHASE) a été franchi entre
## `t_prev` (exclu) et `t_now` (inclus). Une seule réponse même si plusieurs
## jours ont passé d'un coup : la carte de l'aube ne s'affiche qu'une fois.
## Faux si l'heure recule.
static func dawn_crossed(t_prev: float, t_now: float) -> bool:
	if not (t_now > t_prev):
		return false
	return floorf(t_now - WS.DAWN_PHASE) > floorf(t_prev - WS.DAWN_PHASE)


## Phase de la tombée de la nuit : le niveau de jour passe sous
## WS.DAWN_DAYLIGHT en descendant (entre midi et minuit). Calculée une fois.
static func nightfall_phase() -> float:
	if _nightfall_phase < 0.0:
		var lo := 0.5
		var hi := 1.0
		for i in NIGHTFALL_SEARCH_STEPS:
			var mid := (lo + hi) / 2.0
			if daylight(mid) >= WS.DAWN_DAYLIGHT:
				lo = mid
			else:
				hi = mid
		_nightfall_phase = hi
	return _nightfall_phase


## Vrai si la nuit est tombée (nightfall_phase) entre `t_prev` (exclu) et
## `t_now` (inclus) : une seule fois même après un saut de plusieurs jours,
## jamais si l'heure recule (comme dawn_crossed).
static func nightfall_crossed(t_prev: float, t_now: float) -> bool:
	if not (t_now > t_prev):
		return false
	var p := nightfall_phase()
	return floorf(t_now - p) > floorf(t_prev - p)


## Heure valide lue d'une sauvegarde ou reçue du réseau : un nombre fini et
## positif, sinon `fallback`.
static func sanitize(value: Variant, fallback: float = WS.NEW_WORLD_TIME) -> float:
	if not (value is float or value is int):
		return fallback
	var t := float(value)
	if is_nan(t) or is_inf(t) or t < 0.0:
		return fallback
	return t
