class_name SaveData
extends RefCounted
## Outils communs aux fichiers de sauvegarde : garder tel quel ce qu'une
## version plus récente du jeu y a écrit et que celle-ci ne comprend pas.


## Champs de `d` absents de `known` : { clé -> valeur lue, intacte }.
static func unknown_fields(d: Dictionary, known: Array[String]) -> Dictionary:
	var out := {}
	for key: Variant in d:
		if not known.has(str(key)):
			out[key] = as_read(d[key])
	return out


## Valeur gardée telle quelle. JSON relit tous les nombres en flottants : un
## nombre entier redevient entier, jusque dans les tableaux et dictionnaires,
## pour être réécrit à l'identique (« 12 », pas « 12.0 »).
static func as_read(v: Variant) -> Variant:
	if v is float and is_finite(v) and v == floorf(v) and absf(v) <= float(1 << 53):
		return int(v)
	if v is Array:
		var out := []
		for item: Variant in v:
			out.append(as_read(item))
		return out
	if v is Dictionary:
		var out := {}
		for key: Variant in v:
			out[key] = as_read(v[key])
		return out
	return v
