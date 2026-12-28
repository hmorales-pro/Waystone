class_name BeastVoices
extends Node
## La voix des bêtes que l'on voit : un appel de loin en loin, un petit bruit content, et
## le froissement de celle qui part. Jamais un cri : une bête fuit, elle ne souffre pas.

const DISTANCE := 44.0

var field: SoundField
var game: Node
var _was := {} # view -> activité
var _next := {} # view -> quand elle peut appeler (s)
var _clock := 0.0
var _gap := 2.0


## Le son d'une bête qui passe à l'activité `to`, "" si rien ne se dit. Pur (testé).
static func on_change(def: Dictionary, to: AnimalBrain.Activity) -> String:
	match to:
		AnimalBrain.Activity.STARTLE:
			return def.get("rustle", Animals.RUSTLE_DEFAULT)
		AnimalBrain.Activity.HAPPY:
			return SoundCatalog.PREFIX + "voice.happy"
	return ""


## Une bête occupée à fuir, à écouter ou à dormir n'appelle pas, ni hors de ses heures.
static func may_call(def: Dictionary, activity: AnimalBrain.Activity, phase: float) -> bool:
	return AnimalBrain.awake_hours(def, phase) and activity in [AnimalBrain.Activity.REST, AnimalBrain.Activity.WALK, AnimalBrain.Activity.GRAZE, AnimalBrain.Activity.LOOK,
		AnimalBrain.Activity.SWIM, AnimalBrain.Activity.HOP, AnimalBrain.Activity.EAT]


func _process(delta: float) -> void:
	_clock += delta
	_gap -= delta
	var ear := field.ear()
	if not ear.is_finite():
		return
	for v: Variant in _was.keys(): # sans type : une bête partie ne s'affecte plus
		if not is_instance_valid(v):
			_was.erase(v)
			_next.erase(v)
	var ready: Array[AnimalView] = []
	var phase: float = fposmod(game.sky.time, 1.0)
	for v: AnimalView in game.animal_field.views.values():
		if v.leaving or not v.visible or v.global_position.distance_to(ear) > DISTANCE:
			continue
		if not _was.has(v):
			_next[v] = _clock + randf_range(2.0, WS.SOUND_VOICE_EVERY.y)
		elif _was[v] != v.activity:
			var key := on_change(v.def, v.activity)
			if not key.is_empty():
				field.play(key, _mouth(v))
		_was[v] = v.activity
		if _clock >= _next[v] and may_call(v.def, v.activity, phase) and v.def.get("voice", "") != "":
			ready.append(v)
	if ready.is_empty() or _gap > 0.0:
		return
	var who: AnimalView = ready.pick_random()
	field.play(who.def["voice"], _mouth(who))
	_next[who] = _clock + randf_range(WS.SOUND_VOICE_EVERY.x, WS.SOUND_VOICE_EVERY.y)
	_gap = WS.SOUND_VOICE_GAP * randf_range(0.8, 2.0)


static func _mouth(v: AnimalView) -> Vector3:
	return v.global_position + Vector3.UP * (v.def.get("size", Vector3.ONE) as Vector3).y * 0.8
