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


## Vrai si `v` est une liste de `count` nombres finis : une position lue dans un
## fichier que n'importe qui a pu abîmer.
static func is_numbers(v: Variant, count: int) -> bool:
	return v is Array and v.size() == count and v.all(func(n: Variant) -> bool: return is_number(n))


static func is_number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(v)


## Vecteur d'un tableau de trois nombres (is_numbers).
static func vector_of(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))


## Nombre entier lu dans un fichier, `fallback` si ce n'en est pas un.
static func int_of(v: Variant, fallback := 0) -> int:
	return int(v) if is_number(v) else fallback


## Vrai si `v` est vrai, et rien d'autre : comparer un texte à un booléen arrête la fonction.
static func is_true(v: Variant) -> bool:
	return v is bool and v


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
