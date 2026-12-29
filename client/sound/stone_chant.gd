class_name StoneChant
extends Node
## Les pierres de chemin : endormie, un souffle, là où on peut la trouver ; rallumée, une
## note tenue, celle de sa contrée. Les cinq notes vont ensemble, et chaque pierre
## rallumée les fait toutes chanter un peu plus. Rien n'y dit où est une pierre que la
## carte ne sait pas.

const LOOK_EVERY := 0.5
const MOTHER := "mère"

var field: SoundField
var game: Node
var _beds := {} # clé de pierre -> Nappe
var _wakes := {} # clé de pierre -> ms où son chant commence
var _blooms: Array = [] # [ms, où]
var _look := 0.0


## La pierre `key` (ou MOTHER) se rallume, son haut en `top` : elle monte avec la
## spirale, s'ouvre avec la lueur, puis chante.
func wake(key: String, top: Vector3) -> void:
	var now := Time.get_ticks_msec()
	field.play(SoundCatalog.PREFIX + "stone.rise", top)
	_blooms.append([now + roundi(WS.IGNITE_SPIRAL_SECONDS * 1000.0), top])
	_wakes[key] = now + roundi((WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS * 0.5) * 1000.0)
	if _beds.has(key):
		_beds[key].level = 0.0
		_beds[key].fade = 0.8


## Ce que chante une pierre. Pur (testé).
static func key_of(biome: String, lit: bool) -> String:
	var chant := SoundCatalog.PREFIX + "stone." + biome.trim_prefix(SoundCatalog.PREFIX)
	return SoundCatalog.PREFIX + "stone.asleep" if not lit else (chant if SoundCatalog.shared().has(chant) else SoundCatalog.PREFIX + "stone.mountains")


static func growth_db(lit: int) -> float:
	return WS.SOUND_STONE_GROWTH_DB * (1.0 - exp(-lit / WS.SOUND_STONE_GROWTH_COUNT))


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	for b: Array in _blooms.duplicate():
		if now >= b[0]:
			_blooms.erase(b)
			field.play(SoundCatalog.PREFIX + "stone.bloom", b[1])
	_look -= delta
	if _look > 0.0 or game.local_player == null:
		return
	_look = LOOK_EVERY
	var ear := field.ear()
	var near := []
	var lit := 0
	var w: Waystones = game.waystones
	for key: String in w.stones:
		var s: Waystones.Stone = w.stones[key]
		lit += 1 if s.lit else 0
		near.append([Vector3(s.top()) + Vector3.ONE * 0.5, s.lit, s.biome, key])
	if w.mother != null and w.mother.placed:
		near.append([Vector3(w.mother.heart()) + Vector3.ONE * 0.5, w.mother.lit, "mountains", MOTHER])
	var ranked := near.filter(func(n: Array) -> bool:
		return ear.is_finite() and ear.distance_to(n[0]) < (WS.SOUND_STONE_DISTANCE if n[1] else WS.WAYSTONE_FOUND_DISTANCE))
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return ear.distance_squared_to(a[0]) < ear.distance_squared_to(b[0]))
	ranked = ranked.slice(0, WS.SOUND_STONES_MAX)
	var kept := {}
	for n: Array in ranked:
		if now < _wakes.get(n[3], 0):
			continue
		var sound := key_of(n[2], n[1])
		var bed: SoundField.Nappe = _beds.get(n[3])
		if bed != null and bed.key != sound:
			field.drop_bed(bed)
			bed = null
		if bed == null:
			bed = field.add_bed(sound, true)
			_beds[n[3]] = bed
		bed.place = n[0]
		bed.level = 1.0
		bed.fade = 3.0
		bed.boost_db = growth_db(lit) if n[1] else 0.0
		kept[n[3]] = true
	for key: String in _beds.keys():
		if not kept.has(key):
			_beds[key].level = 0.0
			if _beds[key].shown <= 0.0:
				field.drop_bed(_beds[key])
				_beds.erase(key)
