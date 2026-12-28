class_name SoundCatalog
extends RefCounted
## Le catalogue des sons (jalon 12) : `content/waystone/sons.json`, lu une fois puis
## figé. Un son est désigné par sa clé texte (« waystone:step.grass »), jamais par un
## numéro. Une valeur fausse reprend son défaut avec un avertissement ; une clé inconnue
## est muette (SoundField). Le jeu ne réécrit jamais ce fichier.
##
## Un son : `bus`, `variants`, `dur` ou `loop` (secondes), `rate`, `peak` (crête en dB
## quand il est joué à sa distance de référence), `range` et `unit` (blocs), `space`
## (un peu d'écho), `soft` (aigus arrondis au-dessus, en Hz), `wide` (boucle étalée
## entre les deux oreilles), `seen` (ce qui le dit aussi à l'écran ; vide : décor),
## `title` (son nom dans la planche d'écoute) et ses `layers` (SoundSynth).

const PATH := "res://content/waystone/sons.json"
const VERSION := 1
const PREFIX := WS.BASE_NAMESPACE

## Familles : leur bus, et la crête la plus haute permise (dB).
const BUSES := {"effets": -3.0, "ambiance": -8.0, "betes": -8.0, "pierres": -6.0, "interface": -9.0}

## Ce qui, à l'écran, dit la même chose qu'un son (rien ne s'apprend par le son seul).
const SEEN: Array[String] = ["", "bloc", "arbre", "joueur", "eau", "pierre", "bete", "message", "radeau", "feu", "geste"]

## Réglages d'un son : [défaut, plus petit, plus grand].
const FIELDS := {"variants": [1, 1, 6], "dur": [0.2, 0.02, 6.0], "loop": [0.0, 0.0, 14.0], "rate": [22050, 11025, 32000],
	"peak": [-20.0, -60.0, 0.0], "range": [24.0, 1.0, 128.0], "unit": [4.0, 0.5, 40.0], "space": [0.0, 0.0, 1.0],
	"soft": [7000.0, 500.0, 11000.0]}

## Réglages de chaque couche, avec leur défaut ; un tableau a toujours cette forme-là,
## sauf ceux de FREE, de longueur libre.
const KINDS := {
	"noise": {"at": 0.0, "amp": 1.0, "band": [200.0, 2000.0], "band_to": [0.0, 0.0], "attack": 0.004, "hold": 0.0, "decay": 0.1,
		"crunch": [0.0, 0.0], "gust": 0.0, "waves": 0},
	"grains": {"at": 0.0, "amp": 1.0, "n": 8, "hz": [800.0, 2400.0], "len": 0.012, "spread": 0.1},
	"modes": {"at": 0.0, "amp": 1.0, "hz": [300.0], "decays": [0.1], "amps": [], "strike": 0.002},
	"tone": {"at": 0.0, "amp": 1.0, "notes": [], "partials": [1.0], "formants": [], "attack": 0.01, "release": 0.3, "ring": 0.0,
		"vibrato": [0.0, 0.0], "tremor": [0.0, 0.0], "breath": 0.0, "breath_hz": 40.0, "beat": 2, "steady": false},
	"drip": {"at": 0.0, "amp": 1.0, "n": 4, "hz": [400.0, 1000.0], "len": 0.06, "rise": 1.6, "spread": 0.2},
	"creak": {"at": 0.0, "amp": 1.0, "hold": 0.5, "hz": [300.0], "decays": [0.03], "rates": [20.0, 40.0], "glide": 1.0, "strike": 0.001},
	"trill": {"amp": 1.0, "hz": [1700.0, 1900.0], "pulses": [3, 5], "len": 0.03, "gap": 0.055, "every": [0.9, 2.4]},
}
const FREE: Array[String] = ["hz", "decays", "amps", "notes", "partials", "formants"]

static var _shared: SoundCatalog

## clé -> définition entière, bornée.
var sounds := {}
var warnings := PackedStringArray()


static func shared() -> SoundCatalog:
	if _shared == null:
		_shared = load_path(PATH)
		for w in _shared.warnings:
			push_warning("Sons : " + w)
	return _shared


static func load_path(path: String) -> SoundCatalog:
	return parse(FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "")


static func parse(text: String) -> SoundCatalog:
	var c := SoundCatalog.new()
	var json := JSON.new()
	var data: Variant = json.data if json.parse(text) == OK else null
	if not data is Dictionary or not (data as Dictionary).get("sounds") is Dictionary:
		c.warnings.append("catalogue absent ou illisible, le jeu continue sans un bruit")
		return c
	for key: String in data["sounds"]:
		var raw: Variant = data["sounds"][key]
		if not key.contains(":") or not raw is Dictionary:
			c.warnings.append("%s : entrée ignorée" % key)
			continue
		var def := c._read(key, raw)
		if not def.is_empty():
			c.sounds[key] = def
	return c


func has(key: String) -> bool:
	return sounds.has(key)


## Les clés d'une famille (« step. »), dans l'ordre du fichier.
func family(start: String) -> Array[String]:
	var out: Array[String] = []
	for key: String in sounds:
		if key.begins_with(PREFIX + start):
			out.append(key)
	return out


func _read(key: String, raw: Dictionary) -> Dictionary:
	var def := {"bus": raw.get("bus", "effets"), "seen": raw.get("seen", ""), "title": str(raw.get("title", "")),
		"wide": raw.get("wide") == true, "layers": []}
	if not BUSES.has(def["bus"]):
		warnings.append("%s : famille inconnue « %s »" % [key, def["bus"]])
		def["bus"] = "effets"
	if not SEEN.has(def["seen"]):
		warnings.append("%s : « seen » inconnu « %s »" % [key, def["seen"]])
		def["seen"] = ""
	for field: String in FIELDS:
		var f: Array = FIELDS[field]
		var v: Variant = raw.get(field, f[0])
		if not (v is float or v is int) or not is_finite(v):
			warnings.append("%s : %s n'est pas un nombre" % [key, field])
			v = f[0]
		if v < f[1] or v > f[2]:
			warnings.append("%s : %s hors bornes (%s)" % [key, field, v])
		def[field] = int(clampf(v, f[1], f[2])) if f[0] is int else clampf(v, f[1], f[2])
	var most: float = BUSES[def["bus"]]
	if def["peak"] > most:
		warnings.append("%s : trop fort (%s dB, %s au plus)" % [key, def["peak"], most])
		def["peak"] = most
	var layers: Variant = raw.get("layers")
	for l: Variant in layers if layers is Array else []:
		if not l is Dictionary or not KINDS.has((l as Dictionary).get("kind")):
			warnings.append("%s : couche inconnue, ignorée" % key)
			continue
		def["layers"].append(_layer(key, l))
	if def["layers"].is_empty():
		warnings.append("%s : aucune couche, son ignoré" % key)
		return {}
	return def


func _layer(key: String, raw: Dictionary) -> Dictionary:
	var kind: String = raw["kind"]
	var out := {"kind": kind}
	for field: String in KINDS[kind]:
		var base: Variant = KINDS[kind][field]
		var v: Variant = raw.get(field, base)
		if not _same_shape(v, base, field):
			warnings.append("%s : %s.%s mal écrit" % [key, kind, field])
			v = base
		out[field] = int(v) if base is int else (float(v) if base is float else v)
	if kind == "noise" and out["band_to"][1] <= 0.0:
		out["band_to"] = out["band"]
	for field: String in raw:
		if field != "kind" and not KINDS[kind].has(field):
			warnings.append("%s : %s.%s n'existe pas" % [key, kind, field])
	return out


static func _same_shape(v: Variant, base: Variant, field: String) -> bool:
	if base is bool:
		return v is bool
	if not base is Array:
		return (v is float or v is int) and is_finite(v)
	if not v is Array or (field not in FREE and v.size() != base.size()) or (v.is_empty() and not base.is_empty()):
		return false
	var row := {"notes": 5, "formants": 3}
	for x: Variant in v:
		if row.has(field):
			if not x is Array or x.size() != row[field] or not x.all(func(y: Variant) -> bool: return y is float or y is int):
				return false
		elif not (x is float or x is int):
			return false
	return true
