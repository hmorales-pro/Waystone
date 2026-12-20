class_name Appearance
extends RefCounted
## Apparence du Passeur (avatar d'un joueur) : un dictionnaire à clés texte
## (WS.AVATAR_KEYS), partagé par le client (qui l'affiche) et, plus tard, le
## serveur (qui vérifiera celle choisie par le joueur dans son profil).
## Chaque valeur est une clé texte avec espace de noms (« waystone:… »),
## jamais un indice : c'est ce dictionnaire qui sera enregistré.
##
##   build    : carrure neutre, dans WS.AVATAR_BUILDS ;
##   haircut  : coupe, dans WS.AVATAR_HAIRCUTS ;
##   skin     : teinte de peau, clé de WS.AVATAR_SKIN_TONES ;
##   hair     : couleur des cheveux, clé de WS.AVATAR_HAIR_COLORS ;
##   coat, scarf, trousers : couleurs, clés de la palette WS.AVATAR_PALETTE.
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
	var scarf_color: Color = WS.AVATAR_PALETTE[scarf]
	# Un manteau qui laisse voir l'écharpe (teinte et luminance assez loin).
	var coat_choices: Array = WS.AVATAR_COAT_CHOICES.filter(func(c: String) -> bool:
		return c != scarf and contrasts(WS.AVATAR_PALETTE[c], scarf_color))
	var coat: String = coat_choices[_pick(key, _SALT_COAT, coat_choices.size())]
	var trousers_choices: Array = WS.AVATAR_TROUSERS_CHOICES.filter(func(c: String) -> bool:
		return c != coat and c != scarf)
	var skins: Array = WS.AVATAR_SKIN_TONES.keys()
	var hairs: Array = WS.AVATAR_HAIR_COLORS.keys()
	return {
		"build": WS.AVATAR_BUILDS[_pick(key, _SALT_BUILD, WS.AVATAR_BUILDS.size())],
		"haircut": WS.AVATAR_HAIRCUTS[_pick(key, _SALT_HAIRCUT, WS.AVATAR_HAIRCUTS.size())],
		"skin": skins[_pick(key, _SALT_SKIN, skins.size())],
		"hair": hairs[_pick(key, _SALT_HAIR, hairs.size())],
		"coat": coat,
		"scarf": scarf,
		"trousers": trousers_choices[_pick(key, _SALT_TROUSERS, trousers_choices.size())],
	}


## Couleur de la palette (parmi WS.AVATAR_SCARF_CHOICES) dont la teinte est
## la plus proche de `hue` (0 à 1, sur le cercle des teintes).
static func scarf_for_hue(hue: float) -> String:
	var best: String = WS.AVATAR_SCARF_CHOICES[0]
	var best_d := INF
	for c: String in WS.AVATAR_SCARF_CHOICES:
		var d := hue_distance(hue, (WS.AVATAR_PALETTE[c] as Color).h)
		if d < best_d:
			best_d = d
			best = c
	return best


## Écart de deux teintes sur le cercle (0 à 0,5).
static func hue_distance(a: float, b: float) -> float:
	var d := absf(a - b)
	return minf(d, 1.0 - d)


## Vrai si `a` et `b` se distinguent bien l'une de l'autre : luminances
## écartées, et teintes écartées si les deux sont colorées (voir
## WS.AVATAR_CONTRAST_HUE).
static func contrasts(a: Color, b: Color) -> bool:
	if absf(a.get_luminance() - b.get_luminance()) < WS.AVATAR_CONTRAST_LUMA:
		return false
	if minf(a.s, b.s) < WS.AVATAR_CONTRAST_SATURATION:
		return true
	return hue_distance(a.h, b.h) >= WS.AVATAR_CONTRAST_HUE


## Apparence reçue (profil d'un joueur, plus tard) rendue valide : chaque clé
## connue dont la valeur est un choix connu est gardée, le reste vient de
## l'apparence tirée de `nickname`. Les clés inconnues sont ignorées.
static func sanitize(value: Variant, nickname: String) -> Dictionary:
	var out := from_nickname(nickname)
	if not value is Dictionary:
		return out
	var d: Dictionary = value
	for key: String in WS.AVATAR_KEYS:
		var v: Variant = d.get(key)
		if v is String and choices_of(key).has(v):
			out[key] = v
	return out


## Choix possibles (clés texte) pour la clé d'apparence `key`.
static func choices_of(key: String) -> Array:
	match key:
		"build":
			return WS.AVATAR_BUILDS
		"haircut":
			return WS.AVATAR_HAIRCUTS
		"skin":
			return WS.AVATAR_SKIN_TONES.keys()
		"hair":
			return WS.AVATAR_HAIR_COLORS.keys()
		"coat", "scarf", "trousers":
			return WS.AVATAR_PALETTE.keys()
	return []


## Couleurs de l'apparence (déjà valide) : {skin, hair, coat, scarf, trousers}.
static func colors_of(a: Dictionary) -> Dictionary:
	return {
		"skin": WS.AVATAR_SKIN_TONES[a["skin"]],
		"hair": WS.AVATAR_HAIR_COLORS[a["hair"]],
		"coat": WS.AVATAR_PALETTE[a["coat"]],
		"scarf": WS.AVATAR_PALETTE[a["scarf"]],
		"trousers": WS.AVATAR_PALETTE[a["trousers"]],
	}


## Texte stable qui identifie l'apparence (cache des maillages).
static func cache_key(a: Dictionary) -> String:
	var parts := PackedStringArray()
	for key: String in WS.AVATAR_KEYS:
		parts.append(str(a.get(key, "")))
	return "|".join(parts)


## Choix de 0 à n - 1 tiré du pseudo (clé) et du sel : FNV-1a 64 bits
## (SeedUtil.hash_text), stable d'une machine et d'une version à l'autre.
static func _pick(key: String, salt: int, n: int) -> int:
	var h := SeedUtil.hash_text("%s#%d" % [key, salt])
	return posmod(h ^ (h >> 29), n)
