class_name Appearance
extends RefCounted
## Apparence du Passeur (avatar d'un joueur) : un dictionnaire à clés texte
## (WS.AVATAR_KEYS), partagé par le client (qui l'affiche) et le serveur (qui
## vérifie celle choisie par le joueur dans son profil, sanitize).
## Chaque valeur est une clé texte avec espace de noms (« waystone:… »),
## jamais un indice : c'est ce dictionnaire qui est enregistré dans le profil
## local du joueur (section [apparence], Session.set_appearance).
##
##   build    : carrure neutre, dans WS.AVATAR_BUILDS ;
##   haircut  : coupe, dans WS.AVATAR_HAIRCUTS ;
##   skin     : teinte de peau, clé de WS.AVATAR_SKIN_TONES ;
##   hair     : couleur des cheveux, clé de WS.AVATAR_HAIR_COLORS ;
##   coat, scarf, trousers : couleurs, clés de la palette WS.AVATAR_PALETTE ;
##   souvenir : souvenir porté (jalon 9), WS.SOUVENIR_NONE ou une valeur de
##   WS.SOUVENIRS ; jamais tiré du pseudo (on le rapporte d'une contrée,
##   Souvenirs) ; le serveur vérifie seulement que c'est un choix connu.
##
## Tant que le joueur n'a rien choisi (« Mon Passeur », menu principal),
## l'apparence est une fonction pure du pseudo (from_nickname), comme la
## couleur d'un joueur sur la carte ; l'écharpe est à la couleur de son
## pseudo. Ce qu'il choisit passe toujours par sanitize : seuls des choix
## connus (choices_of), le reste vient de son pseudo.

## Sels du hachage du pseudo, un par choix (indépendants les uns des autres).
const _SALT_BUILD := 11
const _SALT_HAIRCUT := 23
const _SALT_SKIN := 37
const _SALT_HAIR := 41
const _SALT_COAT := 53
const _SALT_TROUSERS := 67

## Ce que le Passeur porte (Equipment.look), rangé avec son apparence pour le dessiner :
## jamais envoyé ni choisi ici (sanitize l'écarte).
const WORN := "worn"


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
		"souvenir": WS.SOUVENIR_NONE,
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


## Apparence reçue (profil d'un joueur, request_join) rendue valide : chaque clé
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
		"souvenir":
			return [WS.SOUVENIR_NONE] + WS.SOUVENIRS.values()
	return []


## Nom français d'un choix (« Sapin »), d'après WS.AVATAR_CHOICE_NAMES ; la
## clé elle-même si elle n'a pas de nom (choix d'un mod sans traduction).
static func name_of(choice: String) -> String:
	return str(WS.AVATAR_CHOICE_NAMES.get(choice, choice))


## Apparence tirée au hasard parmi tous les choix (choices_of), avec une
## écharpe qui se détache du manteau (contrasts) et un pantalon d'une autre
## couleur que l'un et l'autre (« Au hasard » de Mon Passeur). Le souvenir
## n'est pas tiré (aucun) : on ne porte que ce qu'on a rapporté.
static func random_contrasted(rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	for key: String in WS.AVATAR_KEYS:
		if key == "souvenir":
			out[key] = WS.SOUVENIR_NONE
			continue
		var choices := choices_of(key)
		out[key] = choices[rng.randi_range(0, choices.size() - 1)]
	var palette: Array = choices_of("coat")
	var scarves: Array = palette.filter(func(c: String) -> bool:
		return c != out["coat"] and contrasts(WS.AVATAR_PALETTE[out["coat"]], WS.AVATAR_PALETTE[c]))
	if scarves.is_empty(): # aucune couleur ne se détache : un manteau des choix sûrs
		out["coat"] = WS.AVATAR_COAT_CHOICES[rng.randi_range(0, WS.AVATAR_COAT_CHOICES.size() - 1)]
		scarves = palette.filter(func(c: String) -> bool:
			return c != out["coat"] and contrasts(WS.AVATAR_PALETTE[out["coat"]], WS.AVATAR_PALETTE[c]))
	out["scarf"] = scarves[rng.randi_range(0, scarves.size() - 1)]
	var trousers: Array = palette.filter(func(c: String) -> bool: return c != out["coat"] and c != out["scarf"])
	if not trousers.has(out["trousers"]):
		out["trousers"] = trousers[rng.randi_range(0, trousers.size() - 1)]
	return out


## Vrai si l'écharpe de l'apparence `a` (valide) se voit sur son manteau. Plus large
## que `contrasts`, qui choisit des paires sûres : une écharpe rouille sur un manteau
## ocre n'en est pas une, elle se voit pourtant très bien.
static func scarf_visible(a: Dictionary) -> bool:
	var coat: Color = WS.AVATAR_PALETTE[a["coat"]]
	var scarf: Color = WS.AVATAR_PALETTE[a["scarf"]]
	return contrasts(coat, scarf) or color_distance(coat, scarf) >= WS.AVATAR_SCARF_DISTANCE


## Écart entre deux couleurs tel que l'œil le voit (distance dans OKLab : 0 pour deux
## couleurs égales, 1 du noir au blanc).
static func color_distance(a: Color, b: Color) -> float:
	return _oklab(a).distance_to(_oklab(b))


static func _oklab(c: Color) -> Vector3:
	var k := c.srgb_to_linear()
	var l := pow(0.4122214708 * k.r + 0.5363325363 * k.g + 0.0514459929 * k.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * k.r + 0.6806995451 * k.g + 0.1073969566 * k.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * k.r + 0.2817188376 * k.g + 0.6299787005 * k.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


## Couleurs de l'apparence (déjà valide) : {skin, hair, coat, scarf, trousers}.
static func colors_of(a: Dictionary) -> Dictionary:
	return {
		"skin": WS.AVATAR_SKIN_TONES[a["skin"]],
		"hair": WS.AVATAR_HAIR_COLORS[a["hair"]],
		"coat": WS.AVATAR_PALETTE[a["coat"]],
		"scarf": WS.AVATAR_PALETTE[a["scarf"]],
		"trousers": WS.AVATAR_PALETTE[a["trousers"]],
	}


## Rapport de contraste entre deux couleurs (luminances relatives, comme
## pour la lisibilité d'un texte : 1 pour deux couleurs égales, 21 pour le
## noir sur le blanc).
static func contrast_ratio(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance()
	var lb := b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + WS.FACE_CONTRAST_FLARE) / (minf(la, lb) + WS.FACE_CONTRAST_FLARE)


## Couleurs du visage pour une peau `skin` et des cheveux `hair` : pupille,
## blanc de l'œil et sourcils. Lisibles sur toutes les peaux : l'œil (pupille
## sur son blanc) se détache de la peau d'au moins WS.FACE_EYE_CONTRAST par
## l'un des deux, la pupille de son blanc d'au moins WS.FACE_PUPIL_CONTRAST ;
## les sourcils (la couleur des cheveux) sont assombris jusqu'à se détacher
## de la peau d'au moins WS.FACE_BROW_CONTRAST (cheveux gris sur peau claire,
## cheveux noirs sur peau ébène).
static func face_colors(skin: Color, hair: Color) -> Dictionary:
	var brow := hair
	var k := 0.0
	while contrast_ratio(brow, skin) < WS.FACE_BROW_CONTRAST and k < 1.0:
		k += WS.FACE_BROW_STEP
		brow = hair.darkened(k)
	return {"pupil": WS.FACE_PUPIL_COLOR, "eye_white": WS.FACE_EYE_WHITE, "brow": brow}


## Couleur du revers de la manche, entre le manteau `coat` et la main
## `skin` : le manteau assombri de `shade`, puis encore assombri ou éclairci
## (du plus petit pas qui suffit) jusqu'à se détacher de la peau d'au moins
## WS.AVATAR_CUFF_CONTRAST : la main ne se fond jamais dans la manche (manteau
## de lin sur peau claire, manteau noisette sur peau ébène), en troisième
## personne comme en vue subjective.
static func cuff_color(coat: Color, skin: Color, shade: float) -> Color:
	var base := coat.darkened(shade)
	if contrast_ratio(base, skin) >= WS.AVATAR_CUFF_CONTRAST:
		return base
	var k := 0.0
	while k < 1.0:
		k = minf(k + WS.AVATAR_CUFF_STEP, 1.0)
		var dark := base.darkened(k)
		if contrast_ratio(dark, skin) >= WS.AVATAR_CUFF_CONTRAST:
			return dark
		var light := base.lightened(k)
		if contrast_ratio(light, skin) >= WS.AVATAR_CUFF_CONTRAST:
			return light
	return base


## Texte stable qui identifie l'apparence (cache des maillages).
static func cache_key(a: Dictionary) -> String:
	var parts := PackedStringArray([str(a.get(WORN, ""))])
	for key: String in WS.AVATAR_KEYS:
		parts.append(str(a.get(key, "")))
	return "|".join(parts)


## Choix de 0 à n - 1 tiré du pseudo (clé) et du sel : FNV-1a 64 bits
## (SeedUtil.hash_text), stable d'une machine et d'une version à l'autre.
static func _pick(key: String, salt: int, n: int) -> int:
	var h := SeedUtil.hash_text("%s#%d" % [key, salt])
	return posmod(h ^ (h >> 29), n)
