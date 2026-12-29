class_name GreatBeasts
extends RefCounted
## Registre des grandes créatures (content/waystone/great_beasts.json), lu une fois puis
## figé, comme celui des bêtes (Animals) dont elles ne font pas partie : elles ont leur
## gardien (GreatKeeper), leur page du carnet (Journal.GRANDES), et « toutes les bêtes »
## ne les compte pas. Une créature inconnue (version plus récente, pack absent) n'est
## jamais une erreur : beast() rend {} et ce qui est écrit d'elle reste tel quel.

const DRAGON := "waystone:peak_dragon"
const TURTLE := "waystone:island_turtle"
const GIANT := "waystone:moss_giant"
## Celles que l'on peut rencontrer dans cette version : le carnet ne laisse deviner qu'elles.
## La tortue et le géant s'y ajoutent le jour où ils se montrent (étapes G5 et G6).
const MET_HERE: Array[String] = [DRAGON]

## Celles qui se montrent avant l'heure, dans cette partie seulement : un essai, un test.
static var early: Array[String] = []
static var _registry := {}
static var _loaded := false


## Clé → {"key", "name", "speed", "turn", "seen"}. Le premier appel se fait sur le fil
## principal ; ensuite, sûr partout.
static func registry() -> Dictionary:
	if not _loaded:
		_loaded = true
		_registry = parse(FileAccess.get_file_as_string(WS.GREAT_CONTENT_PATH))
		if _registry.is_empty():
			push_error("Grandes créatures : %s absent ou illisible" % WS.GREAT_CONTENT_PATH)
		Animals.freeze(_registry)
	return _registry


## Se montre-t-elle dans cette partie ?
static func is_met(key: String) -> bool:
	return MET_HERE.has(key) or early.has(key)


static func beast(key: String) -> Dictionary:
	return registry().get(key, {})


## Les créatures d'un texte JSON ; {} s'il est illisible. Une valeur absente ou qui n'est
## pas un nombre positif prend celle de WS.GREAT_DEFAULTS.
static func parse(text: String) -> Dictionary:
	var out := {}
	var data: Variant = SafeFile.parse(text.to_utf8_buffer())
	var raw: Variant = data.get("beasts") if data is Dictionary else null
	if not raw is Dictionary:
		return out
	for key: Variant in raw:
		if not (key is String and Animals.is_namespaced(key) and raw[key] is Dictionary):
			push_warning("Grandes créatures : « %s » ignorée" % str(key))
			continue
		var def := {"key": key, "name": str(raw[key].get("name", key))}
		for k: String in WS.GREAT_DEFAULTS:
			var v: Variant = raw[key].get(k)
			def[k] = float(v) if (v is float or v is int) and is_finite(v) and v >= 0 else float(WS.GREAT_DEFAULTS[k])
		out[key] = def
	return out
