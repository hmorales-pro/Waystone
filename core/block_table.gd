class_name BlockTable
extends RefCounted
## Table des blocs d'un monde (champ « blocks » de world.json, format 2) :
## { clé texte « waystone:stone » -> id du bloc dans les chunks }. Logique
## pure, sans fichier.
##
## Elle dit sous quel id chaque bloc a été écrit dans les chunks du monde.
## Les ids du jeu de base n'ont jamais bougé : un monde du format 1, sans
## table, a la table de ce jeu (identité) et la reçoit à sa première écriture.
## Une clé que ce jeu ne connaît pas (bloc d'une version plus récente, d'un
## pack absent) est gardée telle quelle et réécrite. Une table qui contredit
## ce jeu (un bloc connu sous un autre id, un id du jeu donné à un autre bloc)
## est un conflit : le monde ne s'ouvre pas, pour ne rien abîmer. Le
## remappage des ids viendra avec les packs (point d'accroche : check).


## Vérifie la table lue dans world.json (`stored`, null si absente).
## Renvoie {"ok": bool, "conflicts": Array[String] (lisibles), "unknown":
## { clé inconnue -> id }}. Une entrée dont l'id n'est pas un entier de 0 à
## WS.BLOCK_ID_MAX est ignorée (push_warning).
static func check(stored: Variant) -> Dictionary:
	var conflicts: Array[String] = []
	var unknown := {}
	var result := {"ok": true, "conflicts": conflicts, "unknown": unknown}
	if stored == null:
		return result # format 1 : la table est celle de ce jeu
	if not stored is Dictionary:
		push_warning("Table des blocs illisible dans world.json : remplacée par celle de ce jeu.")
		return result
	var taken := {} # id -> clé texte qui le prend (blocs inconnus)
	for key: Variant in stored:
		var text := str(key)
		var v: Variant = stored[key]
		var whole: bool = v is int or (v is float and is_finite(v) and v == floorf(v))
		if not whole or int(v) < 0 or int(v) > WS.BLOCK_ID_MAX:
			push_warning("Table des blocs : id illisible pour « %s » (%s), entrée ignorée." % [text, v])
			continue
		var id := int(v)
		var known := Blocks.id_of(text)
		if known >= 0:
			if known != id:
				conflicts.append("« %s » a l'id %d dans le monde, %d dans le jeu" % [text, id, known])
		elif Blocks.is_valid(id):
			conflicts.append("« %s » a l'id %d dans le monde, celui de « %s » dans le jeu"
				% [text, id, Blocks.text_key(id)])
		elif taken.has(id):
			conflicts.append("« %s » et « %s » ont le même id %d dans le monde" % [taken[id], text, id])
		else:
			taken[id] = text
			unknown[text] = id
	result["ok"] = conflicts.is_empty()
	return result


## Table à écrire dans world.json : celle de ce jeu (Blocks.name_table), plus
## les entrées inconnues lues dans `stored` (voir check), sans jamais écraser
## une clé ni un id du jeu.
static func merged(stored: Variant) -> Dictionary:
	var table := Blocks.name_table()
	var unknown: Dictionary = check(stored)["unknown"]
	for text: String in unknown:
		if not table.has(text) and not Blocks.is_valid(unknown[text]):
			table[text] = unknown[text]
	return table
