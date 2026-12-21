class_name Souvenirs
extends RefCounted
## Souvenirs par contrée (jalon 9), logique pure : une petite pièce que le
## Passeur rapporte de chaque contrée terrestre (WS.SOUVENIRS), gagnée chez
## le client quand la contrée entre dans son carnet (receive_journal_entry,
## ou world_info pour un joueur qui en avait déjà vu), gardée dans son profil
## local (Session, section [souvenirs] : clé -> jour du monde du gain), donc
## d'un monde à l'autre. Il en porte un seul (clé d'apparence « souvenir »,
## choisie dans « Mon Passeur » parmi ceux de son profil), que le serveur ne
## fait que vérifier (Appearance.sanitize : choix connu). Aucune règle de jeu
## n'en dépend : un profil retouché à la main n'y gagne rien.


## Souvenir de la contrée `region` ("" : elle n'en donne pas).
static func of_region(region: String) -> String:
	return str(WS.SOUVENIRS.get(region, ""))


## Contrée d'où l'on rapporte le souvenir `key` ("" : inconnu, ou aucun).
static func region_of(key: String) -> String:
	for region: String in WS.SOUVENIRS:
		if WS.SOUVENIRS[region] == key:
			return region
	return ""


## Vrai pour un souvenir du jeu (pas « aucun »).
static func is_known(key: String) -> bool:
	return not region_of(key).is_empty()


## Souvenirs gagnés par le carnet `journal` qui manquent au profil `owned`
## (clé -> jour, comme Session.get_souvenirs) : clé -> jour du monde où la
## contrée a été notée, dans l'ordre de WS.SOUVENIRS.
static func missing(journal: Journal, owned: Dictionary) -> Dictionary:
	var out := {}
	if journal == null:
		return out
	for region: String in WS.SOUVENIRS:
		var key: String = WS.SOUVENIRS[region]
		if journal.has(Journal.CONTREES, region) and not owned.has(key):
			out[key] = Journal.entry_day(journal.entry_of(Journal.CONTREES, region))
	return out


## Souvenirs connus du profil `owned` (clé -> jour), du plus ancien au plus
## récent (à jour égal, dans l'ordre de WS.SOUVENIRS) ; les clés inconnues
## (pack absent, version plus récente) restent dans le profil mais pas ici.
## Ordre du message des souvenirs gagnés d'un coup (Game._check_souvenirs).
static func ordered(owned: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for region: String in WS.SOUVENIRS:
		if owned.has(WS.SOUVENIRS[region]):
			out.append(WS.SOUVENIRS[region])
	var rank: Array = WS.SOUVENIRS.values()
	out.sort_custom(func(a: String, b: String) -> bool:
		var da := day_of(owned, a)
		var db := day_of(owned, b)
		return da < db if da != db else rank.find(a) < rank.find(b))
	return out


## Jour du monde où le souvenir `key` a été gagné, d'après le profil `owned`
## (0 : absent ou illisible).
static func day_of(owned: Dictionary, key: String) -> int:
	var d: Variant = owned.get(key)
	return maxi(int(d), 0) if (d is int or d is float) and is_finite(float(d)) else 0


## Nom d'un souvenir en minuscules, dans une phrase (« collier de
## coquillages »).
static func name_in_text(key: String) -> String:
	return Appearance.name_of(key).to_lower()


## Message des souvenirs gagnés d'un coup (`keys` dans l'ordre) : « Souvenir :
## collier de coquillages (Mon Passeur). », « Souvenirs : gland de bois et
## chapeau de paille (Mon Passeur). » ; "" sans souvenir.
static func notice(keys: Array) -> String:
	if keys.is_empty():
		return ""
	var names := PackedStringArray()
	for key: String in keys:
		names.append(name_in_text(key))
	return "%s : %s (Mon Passeur)." % ["Souvenir" if keys.size() == 1 else "Souvenirs", Journal.join_and(names)]


## Carnet, page d'une contrée : le souvenir qu'on en rapporte (« Souvenir
## rapporté : collier de coquillages. ») ; "" si elle n'en donne pas.
static func region_text(region: String) -> String:
	var key := of_region(region)
	return "" if key.is_empty() else "Souvenir rapporté : %s." % name_in_text(key)
