class_name SoundMixer
extends RefCounted
## Les bus du son, créés par le code : Master (limiteur, mono) ← Monde (étouffé sous
## l'eau) ← Effets, Ambiance, Betes, Pierres ; et Interface, droit vers Master.

const WORLD := "Monde"
## Famille du catalogue -> son bus.
const BUS := {"effets": "Effets", "ambiance": "Ambiance", "betes": "Betes", "pierres": "Pierres", "interface": "Interface"}
const CEILING_DB := -1.0
## Les sons sont réglés entre eux ; ceci les amène ensemble au niveau d'un jeu calme, sur
## les haut-parleurs d'un portable.
const LIFT_DB := 9.0
const OPEN_HZ := 18000.0
const UNDER_HZ := 750.0
const MUFFLE_SPEED := 6.0

static var _low: AudioEffectLowPassFilter
static var _mono: AudioEffectStereoEnhance
static var _under := 0.0
static var _away := false


static func ensure() -> void:
	if AudioServer.get_bus_index(WORLD) >= 0:
		return
	_mono = AudioEffectStereoEnhance.new()
	_mono.pan_pullout = 0.0
	AudioServer.add_bus_effect(0, _mono)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = CEILING_DB
	AudioServer.add_bus_effect(0, limiter)
	_add(WORLD, "Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(WORLD), LIFT_DB)
	_low = AudioEffectLowPassFilter.new()
	_low.cutoff_hz = OPEN_HZ
	_low.resonance = 0.4
	AudioServer.add_bus_effect(AudioServer.get_bus_index(WORLD), _low)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(WORLD), 0, false)
	for key: String in BUS:
		_add(BUS[key], "Master" if key == "interface" else WORLD)
	apply()


static func _add(bus_name: String, to: String) -> void:
	var i := AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, to)


## Les volumes du joueur.
static func apply() -> void:
	if AudioServer.get_bus_index(WORLD) < 0:
		return
	AudioServer.set_bus_volume_linear(0, SoundSettings.gain(SoundSettings.value("general")))
	AudioServer.set_bus_mute(0, SoundSettings.value("muet") or (_away and not SoundSettings.value("arriere_plan")))
	AudioServer.set_bus_effect_enabled(0, 0, SoundSettings.value("mono"))
	for key: String in BUS:
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(BUS[key]), SoundSettings.gain(SoundSettings.value(key)) * (db_to_linear(LIFT_DB) if key == "interface" else 1.0))


## La fenêtre n'est plus devant : le jeu se tait, sauf si le joueur veut l'entendre.
static func set_away(away: bool) -> void:
	_away = away
	apply()


## La tête sous l'eau, tout s'étouffe en douceur ; dehors, le filtre ne coûte rien.
static func follow_water(under: bool, delta: float) -> void:
	var to := 1.0 if under else 0.0
	if _low == null or _under == to:
		return
	_under = move_toward(_under, to, delta * MUFFLE_SPEED)
	_low.cutoff_hz = OPEN_HZ * pow(UNDER_HZ / OPEN_HZ, _under)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(WORLD), 0, _under > 0.0)
