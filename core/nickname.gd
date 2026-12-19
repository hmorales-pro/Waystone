class_name Nickname
extends RefCounted
## Pseudo d'un joueur : affiché au-dessus de son personnage et clé de sa
## sauvegarde sur chaque monde (players/<clé>.json).
## Lettres (accents compris), chiffres, espace, « - » et « _ ».

static var _allowed: RegEx


## Pseudo nettoyé (espaces en trop retirés), ou "" s'il n'est pas valide.
static func normalize(text: String) -> String:
	var n := " ".join(text.strip_edges().split(" ", false))
	if n.length() < WS.NICKNAME_MIN_LENGTH or n.length() > WS.NICKNAME_MAX_LENGTH:
		return ""
	if _allowed == null:
		_allowed = RegEx.create_from_string("^[\\p{L}\\p{N} _-]+$")
	return n if _allowed.search(n) != null else ""


static func is_valid(text: String) -> bool:
	return not normalize(text).is_empty() and normalize(text) == text


## Clé de sauvegarde : insensible à la casse et aux espaces (« Léa » et
## « léa » sont le même joueur). Sûre comme nom de fichier.
static func key_of(nickname: String) -> String:
	return "j_" + normalize(nickname).to_lower().replace(" ", "_")


## Couleur stable tirée du pseudo (pour distinguer les joueurs).
static func color_of(nickname: String) -> Color:
	var h := float(absi(key_of(nickname).hash()) % 360) / 360.0
	return Color.from_hsv(h, 0.55, 0.85)


## Pseudo proposé au premier lancement.
static func random_default() -> String:
	return "%s %d" % [WS.DEFAULT_NICKNAME, randi_range(100, 999)]
