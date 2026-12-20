class_name SkyController
extends Node
## Ciel du joueur local : horloge, soleil, lune, couleurs du ciel, brouillard
## et lumière ambiante, d'après l'heure du monde (DayCycle).
##
## L'heure vient du serveur (world_info["time"], puis receive_time toutes les
## WS.TIME_SYNC_INTERVAL secondes). Entre deux, l'horloge avance seule ; à
## chaque heure reçue elle se recale d'un coup si l'écart dépasse
## WS.TIME_SNAP, sinon elle rattrape en douceur. Rien de tout cela ne change
## une règle de jeu : la nuit est seulement plus sombre (mais reste claire).

## Annonces « Le soleil se lève » et « La nuit tombe » (affichées par le HUD).
signal announced(text: String)

const DAWN_TEXT := "Le soleil se lève."
const NIGHTFALL_TEXT := "La nuit tombe."

@export var sun: DirectionalLight3D
@export var moon: DirectionalLight3D
@export var world_environment: WorldEnvironment

## Heure affichée, en jours écoulés (voir DayCycle).
var time: float = WS.NEW_WORLD_TIME
## Niveau de jour actuel (0 : nuit pleine, 1 : plein jour).
var daylight := 1.0
## Faux tant qu'aucune heure n'a été reçue du serveur.
var running := false
## Écart restant à rattraper en douceur (jours).
var _catch_up := 0.0
## Nuit en cours (pour les annonces) ; inconnu avant la première heure.
var _is_night := false
var _period_known := false


## Heure reçue du serveur.
func sync_time(t: float) -> void:
	t = DayCycle.sanitize(t, time)
	var gap := t - time
	if not running or absf(gap) > WS.TIME_SNAP:
		time = t
		_catch_up = 0.0
	else:
		_catch_up = gap
	running = true
	apply()


func _process(delta: float) -> void:
	if not running:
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


## Règle le ciel, le soleil, la lune et l'ambiance pour l'heure `time`.
func apply() -> void:
	daylight = DayCycle.daylight(time)
	var elevation := DayCycle.sun_elevation(time)
	var up := DayCycle.sky_up()
	if sun != null:
		var energy := DayCycle.sun_energy(time)
		sun.basis = Basis.looking_at(-DayCycle.sun_direction(time), up)
		sun.light_energy = energy
		sun.visible = energy > 0.0
		sun.shadow_enabled = daylight >= WS.SHADOW_MIN_DAYLIGHT
		var high := WS.MIDPOLY_SUN_HIGH_COLOR if VisualSettings.midpoly() else WS.SUN_HIGH_COLOR
		sun.light_color = WS.SUN_LOW_COLOR.lerp(high,
			clampf(elevation / WS.SUN_WHITE_ELEVATION, 0.0, 1.0))
	if moon != null:
		var moon_energy := DayCycle.moon_energy(time)
		moon.basis = Basis.looking_at(-DayCycle.moon_direction(time), up)
		moon.light_energy = moon_energy
		moon.light_color = WS.MOON_COLOR
		moon.visible = moon_energy > 0.0
	if world_environment != null and world_environment.environment != null:
		_apply_environment(world_environment.environment)
	_update_period()


func _apply_environment(env: Environment) -> void:
	var dusk := DayCycle.dusk_weight(time)
	var top := WS.SKY_NIGHT_TOP.lerp(WS.SKY_DAY_TOP, daylight).lerp(WS.SKY_DUSK_TOP, dusk)
	var horizon := WS.SKY_NIGHT_HORIZON.lerp(WS.SKY_DAY_HORIZON, daylight).lerp(WS.SKY_DUSK_HORIZON, dusk)
	var mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if mat != null:
		mat.sky_top_color = top
		mat.sky_horizon_color = horizon
		mat.ground_bottom_color = top
		mat.ground_horizon_color = horizon
	env.fog_light_color = horizon
	env.ambient_light_energy = DayCycle.ambient_energy(time) * ambient_factor()
	# Couleur d'ambiance de nuit tant que le soleil n'éclaire pas : le sol
	# reste lisible au crépuscule (le ciel y est déjà presque celui du jour).
	var night := DayCycle.night_factor(time)
	# Style mid-poly : ambiance de jour plus chaude et moins tirée du ciel
	# (sinon les ombres virent au bleu).
	var day_color := WS.MIDPOLY_DAY_AMBIENT_COLOR if VisualSettings.midpoly() else WS.DAY_AMBIENT_COLOR
	var day_sky := WS.MIDPOLY_DAY_SKY_CONTRIBUTION if VisualSettings.midpoly() else WS.DAY_SKY_CONTRIBUTION
	env.ambient_light_color = day_color.lerp(WS.NIGHT_AMBIENT_COLOR, night)
	env.ambient_light_sky_contribution = lerpf(day_sky, WS.NIGHT_SKY_CONTRIBUTION, night)
	if VisualSettings.midpoly():
		# Lueur des blocs lumineux : discrète le jour, pleine la nuit.
		MidPolyStyle.set_night_factor(night)


## Renfort de la lumière ambiante (style mid-poly, jalon 7 ; 1 sinon).
static func ambient_factor() -> float:
	return WS.MIDPOLY_AMBIENT_FACTOR if VisualSettings.midpoly() else 1.0


## Luminance minimale du sol le plus sombre (la boue) au crépuscule et la
## nuit, selon le style (vérifiée par tools/screenshot.gd).
static func night_min_luminance() -> float:
	return WS.MIDPOLY_NIGHT_MIN_LUMINANCE if VisualSettings.midpoly() else WS.NIGHT_MIN_LUMINANCE


## Annonce le lever du soleil et la tombée de la nuit, une fois par passage
## (avec une marge : un léger recalage ne la répète pas).
func _update_period() -> void:
	if not _period_known:
		_is_night = daylight < WS.DAWN_DAYLIGHT
		_period_known = true
		return
	if _is_night and daylight > WS.DAWN_DAYLIGHT + WS.DAYLIGHT_HYSTERESIS:
		_is_night = false
		announced.emit(DAWN_TEXT)
	elif not _is_night and daylight < WS.DAWN_DAYLIGHT - WS.DAYLIGHT_HYSTERESIS:
		_is_night = true
		announced.emit(NIGHTFALL_TEXT)
