class_name Appearance
extends RefCounted
## Apparence du Passeur (avatar d'un joueur) : un dictionnaire à clés texte
## (WS.AVATAR_KEYS), partagé par le client (qui l'affiche) et, plus tard, le
## serveur (qui vérifiera celle choisie par le joueur dans son profil).
##
##   build    : carrure neutre, un texte de WS.AVATAR_BUILDS ;
##   haircut  : coupe, un texte de WS.AVATAR_HAIRCUTS ;
##   skin     : indice dans WS.AVATAR_SKIN_TONES ;
##   hair     : indice dans WS.AVATAR_HAIR_COLORS ;
##   coat, scarf, trousers : indices dans la palette WS.AVATAR_PALETTE.
##
## Pas encore de personnalisation : l'apparence est une fonction pure du
## pseudo (from_nickname), comme la couleur d'un joueur sur la carte ;
## l'écharpe est à la couleur de son pseudo. La personnalisation (jalon « Le
## Passeur et son carnet ») passera par sanitize : seuls des choix connus.

## Sels du hachage du pseudo, un par choix (indépendants les uns des autres).
const _SALT_BUILD := 11
const _SALT_HAIRCUT := 23
const _SALT_SKIN := 37
const _SALT_HAIR := 41
const _SALT_COAT := 53
const _SALT_TROUSERS := 67


## Apparence tirée du pseudo : toujours la même pour un même joueur
## (insensible à la casse, comme sa sauvegarde), sur toutes les machines.
static func from_nickname(nickname: String) -> Dictionary:
	var key := Nickname.key_of(nickname)
	var scarf := scarf_for_hue(Nickname.color_of(nickname).h)
	var coat_choices := WS.AVATAR_COAT_CHOICES.filter(func(i: int) -> bool: return i != scarf)
	var coat: int = coat_choices[_pick(key, _SALT_COAT, coat_choices.size())]
	var trousers_choices := WS.AVATAR_TROUSERS_CHOICES.filter(func(i: int) -> bool: return i != coat and i != scarf)
	return {
		"build": WS.AVATAR_BUILDS[_pick(key, _SALT_BUILD, WS.AVATAR_BUILDS.size())],
		"haircut": WS.AVATAR_HAIRCUTS[_pick(key, _SALT_HAIRCUT, WS.AVATAR_HAIRCUTS.size())],
		"skin": _pick(key, _SALT_SKIN, WS.AVATAR_SKIN_TONES.size()),
		"hair": _pick(key, _SALT_HAIR, WS.AVATAR_HAIR_COLORS.size()),
		"coat": coat,
		"scarf": scarf,
		"trousers": trousers_choices[_pick(key, _SALT_TROUSERS, trousers_choices.size())],
	}


## Couleur de la palette (parmi WS.AVATAR_SCARF_CHOICES) dont la teinte est
## la plus proche de `hue` (0 à 1, sur le cercle des teintes).
static func scarf_for_hue(hue: float) -> int:
	var best := WS.AVATAR_SCARF_CHOICES[0]
	var best_d := INF
	for i: int in WS.AVATAR_SCARF_CHOICES:
		var d := absf(hue - WS.AVATAR_PALETTE[i].h)
		d = minf(d, 1.0 - d)
		if d < best_d:
			best_d = d
			best = i
	return best


## Apparence reçue (profil d'un joueur, plus tard) rendue valide : chaque clé
## connue dont la valeur est un choix connu est gardée, le reste vient de
## l'apparence tirée de `nickname`. Les clés inconnues sont ignorées.
static func sanitize(value: Variant, nickname: String) -> Dictionary:
	var out := from_nickname(nickname)
	if not value is Dictionary:
		return out
	var d: Dictionary = value
	for key: String in WS.AVATAR_KEYS:
		if not d.has(key):
			continue
		var v: Variant = d[key]
		match key:
			"build":
				if v is String and WS.AVATAR_BUILDS.has(v):
					out[key] = v
			"haircut":
				if v is String and WS.AVATAR_HAIRCUTS.has(v):
					out[key] = v
			"skin":
				if _is_index(v, WS.AVATAR_SKIN_TONES.size()):
					out[key] = int(v)
			"hair":
				if _is_index(v, WS.AVATAR_HAIR_COLORS.size()):
					out[key] = int(v)
			_:
				if _is_index(v, WS.AVATAR_PALETTE.size()):
					out[key] = int(v)
	return out


## Couleurs de l'apparence (déjà valide) : {skin, hair, coat, scarf, trousers}.
static func colors_of(a: Dictionary) -> Dictionary:
	return {
		"skin": WS.AVATAR_SKIN_TONES[int(a["skin"])],
		"hair": WS.AVATAR_HAIR_COLORS[int(a["hair"])],
		"coat": WS.AVATAR_PALETTE[int(a["coat"])],
		"scarf": WS.AVATAR_PALETTE[int(a["scarf"])],
		"trousers": WS.AVATAR_PALETTE[int(a["trousers"])],
	}


## Texte stable qui identifie l'apparence (cache des maillages).
static func cache_key(a: Dictionary) -> String:
	var parts := PackedStringArray()
	for key: String in WS.AVATAR_KEYS:
		parts.append(str(a.get(key, "")))
	return "|".join(parts)


static func _is_index(v: Variant, size: int) -> bool:
	return (v is int or (v is float and v == floorf(v))) and int(v) >= 0 and int(v) < size


## Choix de 0 à n - 1 tiré du pseudo (clé) et du sel : FNV-1a 64 bits
## (SeedUtil.hash_text), stable d'une machine et d'une version à l'autre.
static func _pick(key: String, salt: int, n: int) -> int:
	var h := SeedUtil.hash_text("%s#%d" % [key, salt])
	return posmod(h ^ (h >> 29), n)
