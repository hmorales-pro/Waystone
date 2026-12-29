class_name WorldRules
extends RefCounted
## Règles d'un monde (jalon 8) : un préréglage (« waystone:balade »,
## « waystone:voyage ») et d'éventuels réglages explicites (`overrides`).
## Logique pure : ni nœud, ni fichier, ni réseau.
##
## On stocke le préréglage, pas les valeurs : un monde Voyage recevra les
## règles qu'on ajoutera plus tard à Voyage. Tout ce qu'on ne connaît pas
## (préréglage, réglage ou champ d'une version plus récente) est gardé tel
## quel et réécrit à l'identique ; un préréglage inconnu s'applique comme
## WS.RULES_DEFAULT (Balade).

## Noms affichés des préréglages connus.
const DISPLAY_NAMES := {
	WS.RULES_BALADE: "Balade",
	WS.RULES_VOYAGE: "Voyage",
}

## Les réglages que le joueur change dans un monde qui existe, monde fermé
## (WorldShelf.set_options) : oui ou non, écrits dans `overrides`. Leurs mots :
## WorldTexts.OPTIONS.
const OPTIONS: Array[String] = [WS.RULE_GREAT_BEASTS, WS.RULE_WAYSTONE_TRAVEL]
## Celles qui sont cochées d'avance quand on commence un monde.
const NEW_WORLD := {WS.RULE_GREAT_BEASTS: true}

## Clé du préréglage (peut être inconnue de cette version).
var preset: String = WS.RULES_DEFAULT
## Réglages explicites : clé -> valeur (priment sur le préréglage). Les clés
## inconnues sont gardées.
var overrides := {}
## Réglages de session (jalon 10) : clé -> valeur, priment sur `overrides` et
## sur le préréglage, le temps d'une partie. Posés à chaque démarrage
## (GameServer.start), JAMAIS écrits (absents de to_dict) : un monde existant
## peut tourner une fois sans bêtes (tests, captures) sans que rien n'en reste.
## Dans la copie d'un joueur : les bêtes absentes de la partie (game.gd, rules_of).
var session_overrides := {}
## Champs inconnus du dictionnaire lu (version plus récente), réécrits tels quels.
var extra := {}


## Règles avec le préréglage `p_preset` (texte), sans réglage explicite.
static func with_preset(p_preset: String) -> WorldRules:
	var r := WorldRules.new()
	r.preset = p_preset if not p_preset.is_empty() else WS.RULES_DEFAULT
	r._warn_if_unknown()
	return r


## Règles lues d'une sauvegarde (champ « rules » de world.json) : absent,
## null ou illisible = Balade. Préréglage inconnu : gardé, appliqué comme
## Balade (avec un avertissement, sauf `warn` faux : lecture pour le menu,
## refaite à chaque frappe). Réglages et champs inconnus : gardés.
static func from_dict(v: Variant, warn := true) -> WorldRules:
	var r := WorldRules.new()
	if not v is Dictionary:
		return r
	var d: Dictionary = v
	for k: Variant in d:
		if k != "preset" and k != "overrides":
			r.extra[k] = d[k]
	var p: Variant = d.get("preset")
	if p is String and not (p as String).is_empty():
		r.preset = p
	var o: Variant = d.get("overrides")
	if o is Dictionary:
		r.overrides = (o as Dictionary).duplicate(true)
	if warn:
		r._warn_if_unknown()
	return r


## Dictionnaire écrit dans world.json : {"preset", "overrides"} et les
## champs inconnus lus.
func to_dict() -> Dictionary:
	var d := extra.duplicate(true)
	d["preset"] = preset
	d["overrides"] = overrides.duplicate(true)
	return d


## Vrai si cette version connaît le préréglage.
func is_known_preset() -> bool:
	return WS.RULES_PRESETS.has(preset)


## Valeur d'un réglage : réglage de session, sinon réglage explicite, sinon
## celle du préréglage, sinon celle de Balade (préréglage inconnu), sinon null.
func value(key: String) -> Variant:
	if session_overrides.has(key):
		return session_overrides[key]
	if overrides.has(key):
		return overrides[key]
	var values: Dictionary = WS.RULES_PRESETS.get(preset, WS.RULES_PRESETS[WS.RULES_DEFAULT])
	if values.has(key):
		return values[key]
	return WS.RULES_PRESETS[WS.RULES_DEFAULT].get(key)


## Vol libre (F) permis ? Une valeur explicite qui n'est pas un booléen
## compte comme celle du préréglage.
func free_flight() -> bool:
	var v: Variant = value(WS.RULE_FREE_FLIGHT)
	if v is bool:
		return v
	return bool(WS.RULES_PRESETS[WS.RULES_DEFAULT][WS.RULE_FREE_FLIGHT])


## Pierres de chemin dans ce monde (jalon 9) ? Une valeur explicite qui
## n'est pas un booléen compte comme celle du préréglage.
func waystones_enabled() -> bool:
	var v: Variant = value(WS.RULE_WAYSTONES)
	if v is bool:
		return v
	return bool(_preset_value(WS.RULE_WAYSTONES))


## Corps du Passeur (jalon 10 : forces, chutes, évanouissement) ? Jamais
## avec le vol libre. Une valeur explicite qui n'est pas un booléen compte
## comme celle du préréglage.
func body_enabled() -> bool:
	return _bool_setting(WS.RULE_BODY) and not free_flight()


## Appétit doux (jalon 10) ? Jamais sans le corps. Une valeur explicite qui
## n'est pas un booléen compte comme celle du préréglage.
func appetite_enabled() -> bool:
	return _bool_setting(WS.RULE_APPETITE) and body_enabled()


## Bêtes (jalon 10) ? Vrai dans les deux préréglages ; faux seulement par un
## réglage explicite ou de session. Une valeur qui n'est pas un booléen compte
## comme celle du préréglage.
func animals_enabled() -> bool:
	return _bool_setting(WS.RULE_ANIMALS)


## Grandes créatures ? Une valeur qui n'est pas un booléen compte comme celle du
## préréglage.
func great_beasts_enabled() -> bool:
	return _bool_setting(WS.RULE_GREAT_BEASTS)


## Voyager entre pierres de chemin rallumées (jalon 11) ? Jamais sans les pierres. Une
## valeur qui n'est pas un booléen compte comme celle du préréglage.
func waystone_travel() -> bool:
	return _bool_setting(WS.RULE_WAYSTONE_TRAVEL) and waystones_enabled()


# --- Options d'un monde ---------------------------------------------------------------

## Pourquoi `options` (clé -> bool) ne peut pas s'écrire dans `current`, le champ « rules »
## tel qu'il est lu (null : monde d'avant les règles) ; Why.NONE si tout se peut. Tout ou
## rien. Ce que cette version ne sait pas lire n'est jamais réécrit.
static func option_refusal(options: Dictionary, current: Variant) -> WorldShelf.Why:
	if current != null and not (current is Dictionary and current.get("preset", "") is String and current.get("overrides", {}) is Dictionary):
		return WorldShelf.Why.NEWER
	var r := from_dict(current, false)
	for key: Variant in options:
		if not OPTIONS.has(key) or not options[key] is bool or not r.overrides.get(key, false) is bool:
			return WorldShelf.Why.NEWER
		if key == WS.RULE_WAYSTONE_TRAVEL and options[key] and not r.waystones_enabled():
			return WorldShelf.Why.NO_STONES
	return WorldShelf.Why.NONE


## Le champ « rules » avec ces options, que option_refusal a permises : une option à sa
## valeur du préréglage n'y est pas écrite.
static func with_options(options: Dictionary, current: Variant) -> Dictionary:
	var r := from_dict(current, false)
	for key: String in options:
		if options[key] == r._preset_value(key):
			r.overrides.erase(key)
		else:
			r.overrides[key] = options[key]
	return r.to_dict()


## Les options d'un monde qu'on va commencer, tant qu'on n'y touche pas : clé -> bool.
static func new_world_options() -> Dictionary:
	return options_of(null).merged(NEW_WORLD, true)


## Ce que vaut chaque option dans `current` : clé -> bool.
static func options_of(current: Variant) -> Dictionary:
	var r := from_dict(current, false)
	var out := {}
	for key: String in OPTIONS:
		out[key] = r._bool_setting(key)
	return out


## Réglage booléen : la valeur explicite si c'est un booléen, sinon celle du
## préréglage (de Balade pour un préréglage inconnu).
func _bool_setting(key: String) -> bool:
	var v: Variant = value(key)
	if v is bool:
		return v
	return bool(_preset_value(key))


## Quantité demandée par une offrande (jalon 9) : Vector2i(min, max). Une
## valeur explicite qui n'est pas une liste de deux entiers min ≤ max compte
## comme celle du préréglage ; le résultat est toujours borné à
## [WAYSTONE_OFFERING_FLOOR, WAYSTONE_OFFERING_CEIL].
func offering_range() -> Vector2i:
	var r: Variant = _range_of(value(WS.RULE_OFFERING_RANGE))
	if r == null:
		r = _range_of(_preset_value(WS.RULE_OFFERING_RANGE))
	if r == null:
		r = _range_of(WS.RULES_PRESETS[WS.RULES_DEFAULT][WS.RULE_OFFERING_RANGE])
	var lo := WS.WAYSTONE_OFFERING_FLOOR
	var hi := WS.WAYSTONE_OFFERING_CEIL
	var v: Vector2i = r
	return Vector2i(clampi(v.x, lo, hi), clampi(v.y, lo, hi))


## Liste [a, b] de deux entiers (les nombres relus du JSON sont des flottants
## entiers) avec a ≤ b : Vector2i(a, b) ; sinon null.
static func _range_of(v: Variant) -> Variant:
	if not (v is Array or v is PackedInt32Array or v is PackedInt64Array or v is PackedFloat64Array) \
			or v.size() != 2:
		return null
	var out: Array[int] = []
	for x: Variant in v:
		if x is int:
			out.append(x)
		elif x is float and is_finite(x) and x == floorf(x) and absf(x) < 1e9:
			out.append(int(x))
		else:
			return null
	if out[0] > out[1]:
		return null
	return Vector2i(out[0], out[1])


## Valeur du préréglage (sans les réglages explicites), celle de Balade pour
## un préréglage inconnu.
func _preset_value(key: String) -> Variant:
	var values: Dictionary = WS.RULES_PRESETS.get(preset, WS.RULES_PRESETS[WS.RULES_DEFAULT])
	return values.get(key, WS.RULES_PRESETS[WS.RULES_DEFAULT].get(key))


## Envoyé aux joueurs (world_info["rules"]) : le préréglage et la valeur
## résolue de chaque réglage connu (réglages de session compris : le client
## applique ce que le serveur a décidé).
func to_network() -> Dictionary:
	var values := {}
	for key: String in WS.RULES_PRESETS[WS.RULES_DEFAULT]:
		values[key] = value(key)
	values[WS.RULE_FREE_FLIGHT] = free_flight()
	values[WS.RULE_WAYSTONES] = waystones_enabled()
	values[WS.RULE_BODY] = body_enabled()
	values[WS.RULE_APPETITE] = appetite_enabled()
	values[WS.RULE_ANIMALS] = animals_enabled()
	values[WS.RULE_GREAT_BEASTS] = great_beasts_enabled()
	values[WS.RULE_WAYSTONE_TRAVEL] = waystone_travel()
	var r := offering_range()
	values[WS.RULE_OFFERING_RANGE] = [r.x, r.y]
	return {"preset": preset, "values": values}


## Règles reçues du serveur (to_network) : le préréglage, et les valeurs
## résolues par le serveur deviennent des réglages explicites (le client
## applique ce que le serveur a décidé, même pour un préréglage qu'il ne
## connaît pas). Absent ou illisible : Balade.
static func from_network(v: Variant) -> WorldRules:
	var r := WorldRules.new()
	if not v is Dictionary:
		return r
	var p: Variant = (v as Dictionary).get("preset")
	if p is String and not (p as String).is_empty():
		r.preset = p
	var values: Variant = (v as Dictionary).get("values")
	if values is Dictionary:
		for key: Variant in values:
			if key is String:
				r.overrides[key] = values[key]
	return r


## Nom affiché : « Balade », « Voyage », sinon la clé elle-même.
func display_name() -> String:
	return DISPLAY_NAMES.get(preset, preset)


## Résumé en clair, d'après les valeurs résolues (pas le nom du
## préréglage) : « vol libre permis », « sans vol libre », et avec le corps du
## Passeur (jalon 10) « sans vol libre · forces et appétit » (sans appétit :
## « · forces »), puis les options allumées : « · grandes créatures », « · voyage entre
## pierres » (jalon 11).
func summary() -> String:
	return _body_summary() + (" · grandes créatures" if great_beasts_enabled() else "") \
		+ (" · voyage entre pierres" if waystone_travel() else "")


func _body_summary() -> String:
	if free_flight():
		return "vol libre permis"
	if not body_enabled():
		return "sans vol libre"
	return "sans vol libre · forces et appétit" if appetite_enabled() else "sans vol libre · forces"


func _warn_if_unknown() -> void:
	if not is_known_preset():
		push_warning("Règles du monde : préréglage « %s » inconnu de cette version (plus récente ?), gardé tel quel et appliqué comme « %s »."
			% [preset, DISPLAY_NAMES[WS.RULES_DEFAULT]])
