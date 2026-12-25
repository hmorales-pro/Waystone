class_name SkyController
extends Node
## Ciel du joueur local : horloge, soleil, lune, couleurs du ciel, brouillard
## et lumière ambiante, d'après l'heure du monde (DayCycle).
##
## L'heure vient du serveur (world_info["time"], puis receive_time toutes les
## WS.TIME_SYNC_INTERVAL secondes). Entre deux, l'horloge avance seule ; à
## chaque heure reçue elle se recale d'un coup si l'écart dépasse
## WS.TIME_SNAP, sinon elle rattrape en douceur. Quand tout le monde a dormi
## (receive_night_passed), la nuit file en quelques secondes (pass_night). Rien de tout
## cela ne change une règle de jeu : la nuit est seulement plus sombre (mais reste claire).

## Annonce « La nuit tombe » (notification du HUD).
signal announced(text: String)
## Le soleil se lève (lever franchi par l'horloge, une fois même après un
## saut de plusieurs jours) : le HUD montre la carte de l'aube (jalon 8).
signal dawn(day: int)

## Ligne de la carte de l'aube, sous « Jour N ».
const DAWN_TEXT := "Le soleil se lève."
const NIGHTFALL_TEXT := "La nuit tombe."

@export var sun: DirectionalLight3D
@export var moon: DirectionalLight3D
@export var world_environment: WorldEnvironment
## Allure qui reprend le ciel et la lumière après ce nœud (client/allure/), ou null.
var allure: Allure

## Heure affichée, en jours écoulés (voir DayCycle).
var time: float = WS.NEW_WORLD_TIME
## Niveau de jour affiché (0 : nuit pleine, 1 : plein jour) : celui de
## l'heure, assombri par `dim`.
var daylight := 1.0
## Ciel assombri (0 à 1) : « Revoir l'aurore » (client/aurora.gd), chez soi
## seulement, quelle que soit l'heure. Le niveau de jour affiché, le soleil, la
## lune et l'ambiance vont vers ceux de la nuit ; l'heure, ses annonces et la
## carte de l'aube n'en dépendent pas.
var dim := 0.0
## Faux tant qu'aucune heure n'a été reçue du serveur.
var running := false
## Écart restant à rattraper en douceur (jours).
var _catch_up := 0.0
## Nuit en cours (pour les annonces) ; inconnu avant la première heure.
var _is_night := false
var _period_known := false
## Heure jusqu'où l'aube a été cherchée (DayCycle.dawn_crossed) ; ne recule
## pas quand l'horloge se recale un peu en arrière (pas de seconde carte).
var _dawn_checked := 0.0
## La nuit file (pass_night) : partie de `_night_from`, il est déjà `_night_to` chez le
## serveur ; depuis `_night_seconds`, ou -1 quand elle ne file pas.
var _night_from := 0.0
var _night_to := 0.0
var _night_seconds := -1.0


## Tout le monde a dormi, il est déjà `morning` : l'image y va en WS.NIGHT_PASS_SECONDS, la
## lune puis l'aube, par les mêmes réglages qu'à toute heure (la carte de l'aube paraît au
## lever, comme les autres matins). Le Passeur, lui, fait ce qu'il veut pendant ce temps.
func pass_night(morning: float) -> void:
	morning = DayCycle.sanitize(morning, time)
	if not running or morning <= time or morning - time > 1.0:
		sync_time(morning)
		return
	_night_from = time
	_night_to = morning
	_night_seconds = 0.0
	_catch_up = 0.0


func is_night_passing() -> bool:
	return _night_seconds >= 0.0


## Un pas de la nuit qui file : lente à s'endormir, lente à se lever.
func _run_night(delta: float) -> void:
	_night_seconds += minf(delta, WS.NIGHT_PASS_STEP)
	_night_to += delta / WS.DAY_LENGTH
	var k := _night_seconds / WS.NIGHT_PASS_SECONDS
	time = lerpf(_night_from, _night_to, smoothstep(0.0, 1.0, k))
	if k >= 1.0:
		_night_seconds = -1.0


## Heure reçue du serveur.
func sync_time(t: float) -> void:
	t = DayCycle.sanitize(t, time)
	if is_night_passing():
		if absf(t - _night_to) <= WS.TIME_SNAP:
			_night_to = t
			return
		if t >= _night_from - WS.TIME_SNAP and t < _night_to:
			return # une heure d'avant, arrivée après
		_night_seconds = -1.0
	var gap := t - time
	if not running or absf(gap) > WS.TIME_SNAP:
		if not running or gap < 0.0:
			# Première heure reçue, ou grand retour en arrière : pas d'aube.
			_dawn_checked = t
		time = t
		_catch_up = 0.0
	else:
		_catch_up = gap
	running = true
	apply()


func _process(delta: float) -> void:
	if not running:
		return
	if is_night_passing():
		_run_night(delta)
		apply()
		return
	time += delta / WS.DAY_LENGTH
	if _catch_up != 0.0:
		var step := _catch_up * minf(1.0, delta / WS.TIME_CATCHUP)
		time += step
		_catch_up -= step
	apply()


func clock_text() -> String:
	return DayCycle.clock_text(time)


func is_night() -> bool:
	return _is_night


## Règle le ciel, le soleil, la lune et l'ambiance pour l'heure `time`
## (assombris par `dim`).
func apply() -> void:
	var real := DayCycle.daylight(time)
	daylight = lerpf(real, 0.0, dim)
	var elevation := DayCycle.sun_elevation(time)
	var up := DayCycle.sky_up()
	if sun != null:
		var energy := DayCycle.sun_energy(time) * (1.0 - dim)
		sun.basis = Basis.looking_at(-DayCycle.sun_direction(time), up)
		sun.light_energy = energy
		sun.visible = energy > 0.0
		sun.shadow_enabled = daylight >= WS.SHADOW_MIN_DAYLIGHT
		var high := WS.MIDPOLY_SUN_HIGH_COLOR if VisualSettings.midpoly() else WS.SUN_HIGH_COLOR
		sun.light_color = WS.SUN_LOW_COLOR.lerp(high,
			clampf(elevation / WS.SUN_WHITE_ELEVATION, 0.0, 1.0))
	if moon != null:
		var moon_energy := lerpf(DayCycle.moon_energy(time), WS.MOON_ENERGY, dim)
		# Assombri : la lune de minuit (de jour, la vraie est sous l'horizon).
		var moon_dir := DayCycle.moon_direction(time).lerp(DayCycle.moon_direction(floorf(time)), dim).normalized()
		moon.basis = Basis.looking_at(-moon_dir, up)
		moon.light_energy = moon_energy
		moon.light_color = WS.MOON_COLOR
		moon.visible = moon_energy > 0.0
	if world_environment != null and world_environment.environment != null:
		_apply_environment(world_environment.environment)
		if allure != null:
			allure.appliquer_heure(self, world_environment.environment)
	_update_period(real)
	_check_dawn()


## Carte de l'aube : une fois par lever franchi depuis la dernière vérification.
func _check_dawn() -> void:
	if not running:
		return
	if DayCycle.dawn_crossed(_dawn_checked, time):
		dawn.emit(DayCycle.day_number(time))
	_dawn_checked = maxf(_dawn_checked, time)


func _apply_environment(env: Environment) -> void:
	var dusk := DayCycle.dusk_weight(time) * (1.0 - dim)
	var top := WS.SKY_NIGHT_TOP.lerp(WS.SKY_DAY_TOP, daylight).lerp(WS.SKY_DUSK_TOP, dusk)
	var horizon := WS.SKY_NIGHT_HORIZON.lerp(WS.SKY_DAY_HORIZON, daylight).lerp(WS.SKY_DUSK_HORIZON, dusk)
	var mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if mat != null:
		mat.sky_top_color = top
		mat.sky_horizon_color = horizon
		mat.ground_bottom_color = top
		mat.ground_horizon_color = horizon
	env.fog_light_color = horizon
	env.ambient_light_energy = lerpf(DayCycle.ambient_energy(time), WS.NIGHT_AMBIENT, dim) * ambient_factor()
	# Couleur d'ambiance de nuit tant que le soleil n'éclaire pas : le sol
	# reste lisible au crépuscule (le ciel y est déjà presque celui du jour).
	var night := lerpf(DayCycle.night_factor(time), 1.0, dim)
	# Style mid-poly : ambiance de jour plus chaude et moins tirée du ciel
	# (sinon les ombres virent au bleu).
	var day_color := WS.MIDPOLY_DAY_AMBIENT_COLOR if VisualSettings.midpoly() else WS.DAY_AMBIENT_COLOR
	var day_sky := WS.MIDPOLY_DAY_SKY_CONTRIBUTION if VisualSettings.midpoly() else WS.DAY_SKY_CONTRIBUTION
	env.ambient_light_color = day_color.lerp(WS.NIGHT_AMBIENT_COLOR, night)
	env.ambient_light_sky_contribution = lerpf(day_sky, WS.NIGHT_SKY_CONTRIBUTION, night)
	# Couleurs un peu éteintes la nuit (l'œil voit moins les couleurs dans le
	# noir) : l'herbe n'y a plus le vert franc du jour.
	env.adjustment_enabled = true
	env.adjustment_saturation = night_saturation(night)
	if VisualSettings.midpoly():
		# Lueur des blocs lumineux : discrète le jour, pleine la nuit.
		MidPolyStyle.set_night_factor(night)


## Saturation de l'image (réglage de l'environnement) : 1 de jour,
## WS.NIGHT_SATURATION en pleine nuit (night : DayCycle.night_factor).
static func night_saturation(night: float) -> float:
	return lerpf(1.0, WS.NIGHT_SATURATION, clampf(night, 0.0, 1.0))


## Renfort de la lumière ambiante (style mid-poly, jalon 7 ; 1 sinon).
static func ambient_factor() -> float:
	return WS.MIDPOLY_AMBIENT_FACTOR if VisualSettings.midpoly() else 1.0


## Luminance minimale du sol le plus sombre (la boue) au crépuscule et la
## nuit, selon le style (vérifiée par tools/screenshot.gd).
static func night_min_luminance() -> float:
	return WS.MIDPOLY_NIGHT_MIN_LUMINANCE if VisualSettings.midpoly() else WS.NIGHT_MIN_LUMINANCE


## Annonce la tombée de la nuit, une fois par passage (avec une marge : un
## léger recalage ne la répète pas). Le lever du soleil a sa carte (dawn).
## `real` : niveau de jour de l'heure (un ciel assombri n'annonce rien).
func _update_period(real: float) -> void:
	if not _period_known:
		_is_night = real < WS.DAWN_DAYLIGHT
		_period_known = true
		return
	if _is_night and real > WS.DAWN_DAYLIGHT + WS.DAYLIGHT_HYSTERESIS:
		_is_night = false
	elif not _is_night and real < WS.DAWN_DAYLIGHT - WS.DAYLIGHT_HYSTERESIS:
		_is_night = true
		if not is_night_passing(): # endormi dès la tombée : le matin est déjà là
			announced.emit(NIGHTFALL_TEXT)
