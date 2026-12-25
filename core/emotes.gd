class_name Emotes
extends RefCounted
## Émotes du Passeur (jalon 8, touche G) : règles partagées par le client
## (qui joue l'émote tout de suite) et le serveur (qui la vérifie avant de la
## relayer aux autres). Chaque émote est désignée par sa clé texte
## (WS.EMOTES, « waystone:wave »), jamais par un indice. Purement visuelles,
## sauf une : qui s'allonge (WS.REST_EMOTE) dans un vrai lit, la nuit, dort (NightKeeper).

## Raisons d'un refus (affichées au joueur pour la barre seulement).
const REFUSAL_UNKNOWN := "émote inconnue"
const REFUSAL_TOO_SOON := "une émote à la fois"
const REFUSAL_HELM := "pas à la barre"


static func is_known(key: Variant) -> bool:
	return key is String and WS.EMOTES.has(key)


## Vrai pour une émote qui dure jusqu'au premier pas (s'asseoir…).
static func is_loop(key: String) -> bool:
	return is_known(key) and bool(WS.EMOTES[key]["loop"])


## Durée (s) d'une émote qui ne boucle pas ; 0 sinon (ou inconnue).
static func duration(key: String) -> float:
	return float(WS.EMOTES[key]["duration"]) if is_known(key) else 0.0


## Nom affiché (« Saluer »), "" si la clé est inconnue.
static func name_of(key: String) -> String:
	return str(WS.EMOTES[key]["name"]) if is_known(key) else ""


static func allowed_at_helm(key: String) -> bool:
	return is_known(key) and bool(WS.EMOTES[key]["helm"])


## Clés des émotes de la roue, dans l'ordre (touches 1 à 5).
static func keys() -> Array:
	return WS.EMOTES.keys().filter(func(key: String) -> bool: return WS.EMOTES[key].get("wheel", true))


## "" si l'émote `key` peut être jouée, sinon la raison du refus.
## `since_last` : secondes depuis la dernière émote acceptée (INF : aucune) ;
## `at_helm` : le joueur tient la barre d'un radeau ; `min_interval` :
## intervalle minimal (WS.EMOTE_MIN_INTERVAL, un peu moins pour le serveur).
static func refusal(key: Variant, since_last: float, at_helm: bool, min_interval: float) -> String:
	if not is_known(key):
		return REFUSAL_UNKNOWN
	if is_nan(since_last) or since_last < min_interval:
		return REFUSAL_TOO_SOON
	if at_helm and not allowed_at_helm(key):
		return REFUSAL_HELM
	return ""
