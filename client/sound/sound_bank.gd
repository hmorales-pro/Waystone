class_name SoundBank
extends RefCounted
## Tous les sons du catalogue, calculés une fois (SoundSynth), puis gardés dans
## `user://cache/sons.bin`. Ce fichier n'est qu'un raccourci : effacé, abîmé ou d'une autre
## recette, il se refait. Un son pas encore prêt est muet : le jeu n'attend jamais la banque.
##
## Le calcul dure des secondes : il a son propre fil (SoundKeeper le lance et l'attend), jamais
## la file de travaux du moteur. Il y retiendrait le relief et les icônes, que l'écran attend,
## et le moteur ne se ferme plus s'il y reste des travaux.

const CACHE := "user://cache/sons.bin"
## À augmenter quand SoundSynth calcule autrement.
const VERSION := 1
const HASH := 32
## Ce qui sert dès les premiers pas passe devant.
const FIRST: Array[String] = ["ui.", "step.", "place.", "break.", "tree.", "water."]

static var _started := false
static var _streams := {} # clé -> Array d'AudioStreamWAV, ou null si pas encore prêt
static var _bytes := {}
static var _lock := Mutex.new()
static var _jobs: Array = []
static var _thread: Thread = null
static var _stopping := false
static var _last := {}
static var ready_ms := -1 # temps mis, pour les mesures
static var from_cache := false


## Appelé plusieurs fois sans dommage ; rien ne se calcule quand le son est coupé.
static func start() -> void:
	if _started or not SoundSettings.is_on():
		return
	_started = true
	ready_ms = -Time.get_ticks_msec()
	SoundSynth.prepare()
	var all := SoundCatalog.shared().sounds
	for key: String in all:
		var n: int = all[key]["variants"]
		var row := []
		row.resize(n)
		_streams[key] = row
		for v in n:
			_jobs.append([_rank(key), key, v])
	_jobs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_thread = Thread.new()
	if _thread.start(_work, Thread.PRIORITY_LOW) != OK:
		_thread = null


## Le jeu se ferme : le fil finit le son en cours, et l'on attend qu'il s'arrête.
static func stop() -> void:
	if _thread == null:
		return
	_lock.lock()
	_stopping = true
	_lock.unlock()
	_thread.wait_to_finish()
	_thread = null


static func _is_stopping() -> bool:
	_lock.lock()
	var s := _stopping
	_lock.unlock()
	return s


static func is_ready() -> bool:
	return ready_ms >= 0


## Une variante de ce son, jamais deux fois de suite la même ; null s'il n'est pas prêt
## ou n'existe pas.
static func pick(key: String) -> AudioStreamWAV:
	var row: Array = _streams.get(key, [])
	if row.is_empty():
		return null
	var v := randi() % row.size()
	if row.size() > 1 and v == _last.get(key, -1):
		v = (v + 1 + randi() % (row.size() - 1)) % row.size()
	_lock.lock()
	var s: AudioStreamWAV = row[v]
	_lock.unlock()
	if s != null:
		_last[key] = v
	return s


static func _rank(key: String) -> int:
	for i in FIRST.size():
		if key.begins_with(SoundCatalog.PREFIX + FIRST[i]):
			return i
	return FIRST.size()


static func signature() -> PackedByteArray:
	return ("%d/%d/" % [VERSION, SoundCatalog.VERSION] + FileAccess.get_file_as_string(SoundCatalog.PATH)).sha256_buffer()


static func _work() -> void:
	if not _read_cache():
		for i in _jobs.size():
			if _is_stopping():
				return
			_render(i)
		_store()
	_done.call_deferred()


## Vrai si le fichier gardé avait tous les sons.
static func _read_cache() -> bool:
	var kept := decode(FileAccess.get_file_as_bytes(CACHE) if FileAccess.file_exists(CACHE) else PackedByteArray(), signature())
	for job: Array in _jobs:
		var row: Variant = kept.get(job[1])
		if not row is Array or row.size() <= job[2] or not row[job[2]] is PackedByteArray:
			return false
	for job: Array in _jobs:
		_put(job[1], job[2], kept[job[1]][job[2]])
	from_cache = true
	return true


static func _render(i: int) -> void:
	var key: String = _jobs[i][1]
	var def: Dictionary = SoundCatalog.shared().sounds[key]
	var b := SoundSynth.to_bytes(SoundSynth.render(def, key, _jobs[i][2]), def["wide"])
	_put(key, _jobs[i][2], b)
	if not _bytes.has(key):
		var row := []
		row.resize(def["variants"])
		_bytes[key] = row
	_bytes[key][_jobs[i][2]] = b


static func _store() -> void:
	DirAccess.make_dir_recursive_absolute(CACHE.get_base_dir())
	if SafeFile.store(CACHE, encode(_bytes, signature())) != OK:
		push_warning("Sons : pas gardés, ils se recalculeront au prochain lancement")
	_bytes = {}


static func _done() -> void:
	ready_ms += Time.get_ticks_msec()
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


## Le fichier : la signature des recettes, l'empreinte de ce qui suit, les sons.
static func encode(sounds: Dictionary, sign: PackedByteArray) -> PackedByteArray:
	var body := var_to_bytes(sounds)
	return sign + _digest(body) + body


static func decode(data: PackedByteArray, sign: PackedByteArray) -> Dictionary:
	if data.size() <= HASH * 2 or data.slice(0, HASH) != sign:
		return {}
	var body := data.slice(HASH * 2)
	if data.slice(HASH, HASH * 2) != _digest(body):
		return {}
	var out: Variant = bytes_to_var(body)
	return out if out is Dictionary else {}


static func _digest(body: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(body)
	return h.finish()


static func _put(key: String, variant: int, b: PackedByteArray) -> void:
	var def: Dictionary = SoundCatalog.shared().sounds[key]
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = def["rate"]
	s.stereo = def["wide"]
	s.data = b
	if def["loop"] > 0.0:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = b.size() / (4 if def["wide"] else 2)
	_lock.lock()
	_streams[key][variant] = s
	_lock.unlock()
