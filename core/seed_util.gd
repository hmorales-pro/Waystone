class_name SeedUtil
extends RefCounted
## Conversion entre la seed saisie par le joueur et la seed entière du monde.


## Texte vide = null (seed aléatoire). Nombre entier = cette valeur.
## Autre texte = hash stable du texte (comme « Minecraft »).
static func parse(text: String) -> Variant:
	var t := text.strip_edges()
	if t.is_empty():
		return null
	if t.is_valid_int() and fits_int64(t):
		return t.to_int()
	# Texte, ou nombre trop grand pour 64 bits : hash (deux grands nombres
	# différents donnent ainsi deux mondes différents).
	return hash_text(t)


## Vrai si la chaîne d'entier tient dans un entier signé 64 bits.
static func fits_int64(t: String) -> bool:
	var negative := t.begins_with("-")
	var digits := t.trim_prefix("-").trim_prefix("+").lstrip("0")
	if digits.length() != 19:
		return digits.length() < 19
	# Même longueur : la comparaison de chaînes suffit.
	return digits <= ("9223372036854775808" if negative else "9223372036854775807")


## Hash FNV-1a 64 bits sur l'UTF-8 : stable d'une version de Godot à l'autre,
## contrairement à String.hash().
static func hash_text(t: String) -> int:
	var h := -3750763034362895579 # 0xcbf29ce484222325 en entier signé
	for b in t.to_utf8_buffer():
		h = (h ^ b) * 1099511628211
	return h


static func random_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# 62 bits aléatoires, toujours positifs.
	return (int(rng.randi()) << 30) ^ int(rng.randi())
