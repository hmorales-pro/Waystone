class_name SoundField
extends Node3D
## Ce qui s'entend, au bon endroit : des voix réutilisées pour les sons brefs, et des
## nappes (`Nappe`) pour ce qui dure. Affichage seul. En journal (tests, sans écran),
## aucun lecteur : `heard` garde ce qui se serait entendu.

## Au-delà de tant de voix prises, la plus ancienne s'arrête.
const FLAT_VOICES := 8
const JOURNAL_MOST := 400
const PITCH_SPREAD := 0.045
const GAIN_SPREAD := 1.6
const PEAK_DB := 1.012 # les échantillons gardés culminent à SoundSynth.PEAK


## Une nappe : une boucle dont le volume glisse vers `level` (0 à 1).
class Nappe:
	var key := ""
	var level := 0.0
	var shown := 0.0
	var fade := WS.SOUND_BED_FADE
	var boost_db := 0.0
	var pitch := 1.0
	var place: Variant = null # Vector3 : placée ; null : tout autour
	var player: Node = null


## [clé, place ou null, ms] des derniers sons.
var heard: Array = []
var beds: Array[Nappe] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _flats: Array[AudioStreamPlayer] = []
var _since := {} # voix -> ms de départ
var _recent := {} # clé -> [ms, place]
var _most := 14


func _ready() -> void:
	_most = VisualSettings.get_value("sound_voices")
	if SoundSettings.is_on():
		SoundMixer.ensure()
		SoundKeeper.ensure(get_tree())


## Où sont les oreilles : la caméra.
func ear() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam != null else Vector3.INF


## Joue `key` en `at`. Muet s'il est trop loin, inconnu, pas encore prêt, ou s'il vient
## de se dire au même endroit. Vrai s'il s'entend.
func play(key: String, at: Vector3, boost_db := 0.0) -> bool:
	var def: Dictionary = SoundCatalog.shared().sounds.get(key, {})
	if def.is_empty() or SoundSettings.mode() == SoundSettings.Mode.NON:
		return false
	var e := ear()
	if e.is_finite() and e.distance_to(at) > def["range"] or _just_said(key, at):
		return false
	if not SoundSettings.is_on():
		return _note(key, at)
	var stream := SoundBank.pick(key) if is_inside_tree() else null # la scène s'en va : plus un son
	if stream == null:
		return false
	var v := _free(_voices, _most, func() -> Node: return AudioStreamPlayer3D.new()) as AudioStreamPlayer3D
	_place(v, def)
	v.stream = stream
	v.volume_db = def["peak"] + PEAK_DB + boost_db + randf_range(-GAIN_SPREAD, GAIN_SPREAD) * 0.5
	v.max_db = v.volume_db # tout près, jamais plus fort que son niveau
	v.pitch_scale = 1.0 + randf_range(-PITCH_SPREAD, PITCH_SPREAD)
	v.global_position = at
	v.play()
	return _note(key, at)


## Joue `key` dans la tête du joueur : ses pas, ses gestes, l'interface.
func play_flat(key: String, boost_db := 0.0) -> bool:
	var def: Dictionary = SoundCatalog.shared().sounds.get(key, {})
	if def.is_empty() or SoundSettings.mode() == SoundSettings.Mode.NON or _just_said(key, Vector3.INF):
		return false
	if not SoundSettings.is_on():
		return _note(key, null)
	var stream := SoundBank.pick(key) if is_inside_tree() else null # la scène s'en va : plus un son
	if stream == null:
		return false
	var v := _free(_flats, FLAT_VOICES, func() -> Node: return AudioStreamPlayer.new()) as AudioStreamPlayer
	v.bus = SoundMixer.BUS[def["bus"]]
	v.stream = stream
	v.volume_db = def["peak"] + PEAK_DB + boost_db + randf_range(-GAIN_SPREAD, GAIN_SPREAD) * 0.5
	v.pitch_scale = 1.0 + randf_range(-PITCH_SPREAD, PITCH_SPREAD)
	v.play()
	return _note(key, null)


## Une nappe de plus ; son volume suit `level`, elle ne coûte rien à zéro.
func add_bed(key: String, placed := false) -> Nappe:
	var b := Nappe.new()
	b.key = key
	b.place = Vector3.ZERO if placed else null
	beds.append(b)
	return b


func drop_bed(b: Nappe) -> void:
	if b.player != null:
		b.player.queue_free()
	beds.erase(b)


func voices_in_use() -> int:
	return _voices.filter(func(v: AudioStreamPlayer3D) -> bool: return v.playing).size()


func _process(delta: float) -> void:
	for b in beds:
		b.shown = lerpf(b.shown, b.level, 1.0 - exp(-delta * 3.0 / maxf(b.fade, 0.05)))
		if absf(b.shown - b.level) < 0.002:
			b.shown = b.level
		if SoundSettings.is_on():
			_drive(b)


func _drive(b: Nappe) -> void:
	if b.shown <= 0.002:
		if b.player != null:
			b.player.queue_free()
			b.player = null
		return
	var def: Dictionary = SoundCatalog.shared().sounds.get(b.key, {})
	if b.player == null:
		var stream := SoundBank.pick(b.key)
		if stream == null:
			return
		b.player = AudioStreamPlayer3D.new() if b.place != null else AudioStreamPlayer.new()
		if b.place != null:
			_place(b.player as AudioStreamPlayer3D, def)
		else:
			b.player.bus = SoundMixer.BUS[def["bus"]]
		b.player.stream = stream
		add_child(b.player)
		# Deux nappes pareilles ne partent jamais du même endroit de la boucle.
		b.player.play(randf() * def["loop"])
	b.player.volume_db = def["peak"] + PEAK_DB + b.boost_db + linear_to_db(b.shown)
	b.player.pitch_scale = b.pitch
	if b.place != null:
		b.player.max_db = b.player.volume_db
		b.player.global_position = b.place


static func _place(v: AudioStreamPlayer3D, def: Dictionary) -> void:
	v.bus = SoundMixer.BUS[def["bus"]]
	v.unit_size = def["unit"]
	v.max_distance = def["range"]
	v.attenuation_filter_cutoff_hz = 6000.0
	v.attenuation_filter_db = -14.0
	v.panning_strength = 0.8


func _free(pool: Array, most: int, make: Callable) -> Node:
	var oldest: Node = null
	for v: Node in pool:
		if not v.playing:
			oldest = v
			break
		if oldest == null or _since[v] < _since[oldest]:
			oldest = v
	if (oldest == null or oldest.playing) and pool.size() < most:
		oldest = make.call()
		add_child(oldest)
		pool.append(oldest)
	_since[oldest] = Time.get_ticks_msec()
	return oldest


func _just_said(key: String, at: Vector3) -> bool:
	var now := Time.get_ticks_msec()
	var last: Array = _recent.get(key, [])
	if not last.is_empty() and now - last[0] < WS.SOUND_SAME_MS and (at == last[1] or at.distance_to(last[1]) < 1.5):
		return true
	_recent[key] = [now, at]
	return false


func _note(key: String, at: Variant) -> bool:
	heard.append([key, at, Time.get_ticks_msec()])
	if heard.size() > JOURNAL_MOST:
		heard.pop_front()
	return true


## Clés entendues depuis le dernier `heard.clear()`, dans l'ordre (tests).
func keys_heard(start := "") -> Array[String]:
	var out: Array[String] = []
	for h: Array in heard:
		if (h[0] as String).begins_with(SoundCatalog.PREFIX + start):
			out.append(h[0])
	return out
