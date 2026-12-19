class_name PlayerToken
extends RefCounted
## Jeton aléatoire qui identifie un joueur auprès des serveurs qu'il rejoint
## (sauvegarde de son inventaire et de sa position). Provisoire : le jalon 3
## le remplacera par un pseudo. Il sert de nom de fichier côté serveur, d'où
## la validation stricte.


static func is_valid(token: String) -> bool:
	if token.length() < WS.PLAYER_TOKEN_MIN_LENGTH or token.length() > WS.PLAYER_TOKEN_MAX_LENGTH:
		return false
	for c in token:
		if not ((c >= "a" and c <= "z") or (c >= "0" and c <= "9")):
			return false
	return true


static func generate() -> String:
	return Crypto.new().generate_random_bytes(WS.PLAYER_TOKEN_MIN_LENGTH).hex_encode()
