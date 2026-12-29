class_name Equipment
extends RefCounted
## Ce que l'on porte sur soi (jalon 11, lot 11c) : une pièce par place (WS.EQUIP_SLOTS : la
## ceinture, les pieds). Une pièce est un objet (Items, réglage « wear » : sa place) qui
## reste dans l'inventaire : la porter la montre, rien de plus. Pur ; lu par le serveur, qui
## garde le choix de chacun, et par les joueurs, qui le montrent.


## Ce que `chosen` (place -> clé d'objet) montre vraiment : une pièce connue, à sa place, et
## que `inventory` contient (null : on ne regarde pas).
static func worn(chosen: Variant, inventory: Inventory = null) -> Dictionary:
	var out := {}
	if chosen is Dictionary:
		for slot in WS.EQUIP_SLOTS:
			var key: Variant = chosen.get(slot)
			if key is String and refusal(slot, key, inventory).is_empty():
				out[slot] = key
	return out


## Pourquoi `key` ne se porte pas à la place `slot` ; "" si elle s'y porte, ou si `key` est
## vide (on l'ôte).
static func refusal(slot: Variant, key: Variant, inventory: Inventory = null) -> String:
	if not slot is String or not WS.EQUIP_SLOTS.has(slot) or not key is String:
		return "place inconnue"
	if key.is_empty():
		return ""
	var reg: Variant = inventory.items_registry if inventory != null else null
	if Items.wear_of(key, reg) != slot:
		return "ça ne se porte pas là"
	if inventory != null and inventory.get_item(key) <= 0:
		return "il faut l'avoir"
	return ""


## Entrées d'une sauvegarde que ce jeu ne sait pas porter (place ou objet inconnus) : gardées
## telles quelles.
static func unknown_entries(saved: Variant, reg: Variant = null) -> Dictionary:
	var out := {}
	if saved is Dictionary:
		for slot: Variant in saved:
			var key: Variant = saved[slot]
			if not WS.EQUIP_SLOTS.has(slot) or not key is String or Items.wear_of(key, reg) != slot:
				out[slot] = SaveData.as_read(key)
	return out


## Formes de ce qui est porté, pour le dessin (PasseurMesh) : « waystone:lantern,waystone:boots ».
static func look(pieces: Dictionary) -> String:
	var out := PackedStringArray()
	for slot in WS.EQUIP_SLOTS:
		if pieces.has(slot):
			out.append(Items.def(pieces[slot])["icon"]["shape"])
	return ",".join(out)


## Part de la lumière d'une lanterne que donne ce qui est porté (0 : aucune).
static func light(pieces: Dictionary) -> float:
	var best := 0.0
	for slot: String in pieces:
		best = maxf(best, Items.def(pieces[slot])["light"])
	return best


## Vrai si ce qui est porté fait monter une marche d'un bloc sans sauter.
static func climbs(pieces: Dictionary) -> bool:
	for slot: String in pieces:
		if Items.def(pieces[slot])["effect"] == WS.WEAR_EFFECT_STEP:
			return true
	return false
