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
## Un nom démesuré (envoyé par un client) n'est lu que sur sa première partie.
static func clean_name(raw: String) -> String:
	var out := ""
	for c in raw.substr(0, WS.BASE_NAME_MAX_LENGTH * 4).strip_edges():
		if c.unicode_at(0) >= 32:
			out += c
			if out.length() >= WS.BASE_NAME_MAX_LENGTH:
				break
	return out.strip_edges()


## Vrai si une base fondée en `totem` serait trop près du point d'apparition
## du monde (colonne `spawn`).
static func too_close_to_spawn(totem: Vector3i, spawn: Vector2i) -> bool:
	return steps_from_spawn(totem, spawn) > 0


## Refus d'un totem posé `steps` blocs trop près du départ : la même phrase sous le
## viseur (Player.totem_refusal) et chez le serveur (BaseManager).
static func too_close_text(steps: int) -> String:
	return "trop près du départ pour un totem : encore %s, et ce sera bon" % ("un pas" if steps == 1 else "%d pas" % steps)


## Blocs dont il faut encore s'éloigner du point d'apparition pour fonder une base ;
## 0 : on est assez loin.
static func steps_from_spawn(totem: Vector3i, spawn: Vector2i) -> int:
	return maxi(0, WS.BASE_ZONE_HALF + WS.BASE_SPAWN_CLEARANCE + 1
		- maxi(absi(totem.x - spawn.x), absi(totem.z - spawn.y)))
