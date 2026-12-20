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

## Clé du préréglage (peut être inconnue de cette version).
var preset: String = WS.RULES_DEFAULT
## Réglages explicites : clé -> valeur (priment sur le préréglage). Les clés
## inconnues sont gardées.
var overrides := {}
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


## Valeur d'un réglage : réglage explicite, sinon celle du préréglage, sinon
## celle de Balade (préréglage inconnu), sinon null.
func value(key: String) -> Variant:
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


## Envoyé aux joueurs (world_info["rules"]) : le préréglage et la valeur
## résolue de chaque réglage connu.
func to_network() -> Dictionary:
	var values := {}
	for key: String in WS.RULES_PRESETS[WS.RULES_DEFAULT]:
		values[key] = value(key)
	values[WS.RULE_FREE_FLIGHT] = free_flight()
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


## Résumé en clair : « vol libre permis » ou « sans vol libre ».
func summary() -> String:
	return "vol libre permis" if free_flight() else "sans vol libre"


func _warn_if_unknown() -> void:
	if not is_known_preset():
		push_warning("Règles du monde : préréglage « %s » inconnu de cette version (plus récente ?), gardé tel quel et appliqué comme « %s »."
			% [preset, DISPLAY_NAMES[WS.RULES_DEFAULT]])
