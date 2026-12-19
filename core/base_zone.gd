class_name BaseZone
extends RefCounted
## Géométrie des zones revendiquées par les totems (partagée client / serveur).
## Une zone est un carré de côté 2 × WS.BASE_ZONE_HALF + 1 centré sur le totem,
## sur toute la hauteur du monde.


## Vrai si la colonne (x, z) est dans la zone du totem `totem`.
static func contains(totem: Vector3i, x: int, z: int) -> bool:
	return absi(x - totem.x) <= WS.BASE_ZONE_HALF and absi(z - totem.z) <= WS.BASE_ZONE_HALF


## Vrai si les zones de deux totems se chevauchent.
static func overlaps(a: Vector3i, b: Vector3i) -> bool:
	return absi(a.x - b.x) <= 2 * WS.BASE_ZONE_HALF and absi(a.z - b.z) <= 2 * WS.BASE_ZONE_HALF


## Rectangle de la zone (en blocs, x et z), pour l'affichage sur la carte.
static func rect(totem: Vector3i) -> Rect2i:
	return Rect2i(totem.x - WS.BASE_ZONE_HALF, totem.z - WS.BASE_ZONE_HALF,
		2 * WS.BASE_ZONE_HALF + 1, 2 * WS.BASE_ZONE_HALF + 1)


## Nom de base nettoyé (espaces en trop, caractères de contrôle, longueur), ou
## "" s'il est vide.
static func clean_name(raw: String) -> String:
	var out := ""
	for c in raw.strip_edges():
		if c.unicode_at(0) >= 32:
			out += c
	return out.substr(0, WS.BASE_NAME_MAX_LENGTH).strip_edges()
