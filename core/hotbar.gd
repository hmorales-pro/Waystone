class_name Hotbar
extends RefCounted
## Barre de blocs : WS.HOTBAR_SIZE cases (touches 1 à 9), réglable par le
## joueur depuis le sac (Tab). Logique pure, partagée par le client (qui
## l'arrange) et le serveur (qui la sauvegarde avec le joueur).
##
## Blocks.AIR signifie « case vide ». La dernière case garde toujours le totem.
## Une case dont le bloc retombe à 0 le garde (grisé) : rien ne se décale, sauf pour
## faire place à un bloc nouveau quand la barre est pleine (auto_fill).
## C'est une préférence d'affichage : pour poser, le serveur vérifie
## l'inventaire, jamais la barre.

## Case réservée au totem (la dernière, touche 9).
const TOTEM_SLOT := WS.HOTBAR_SIZE - 1
## Barre d'un nouveau joueur.
const DEFAULT: Array[int] = [Blocks.STONE, Blocks.DIRT, Blocks.GRASS, Blocks.SAND,
	Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.TOTEM]

var slots := PackedInt32Array(DEFAULT)
## Blocs possédés au dernier auto_fill (null : aucun encore).
var _owned: Variant = null


## Range chaque bloc possédé qui n'est pas encore dans la barre dans la
## première case vide (dans l'ordre de Blocks.PLACEABLE). Sans case vide, un bloc
## qu'on vient d'avoir prend celle d'un bloc épuisé : fabriqué, il se pose tout de
## suite. Renvoie true si la barre a changé.
func auto_fill(inv: Inventory) -> bool:
	var changed := false
	var owned := {}
	for id: int in Blocks.PLACEABLE:
		if inv.get_count(id) > 0:
			owned[id] = true
	var before: Dictionary = owned if _owned == null else _owned
	_owned = owned
	for id: int in Blocks.PLACEABLE:
		if inv.get_count(id) <= 0 or slots.has(id):
			continue
		var empty := slots.find(Blocks.AIR)
		if empty < 0 or empty >= TOTEM_SLOT:
			empty = _spent_slot(inv) if not before.has(id) else -1
		if empty < 0:
			continue
		slots[empty] = id
		changed = true
	return changed


## Première case dont le bloc est épuisé, -1 s'il n'y en a pas.
func _spent_slot(inv: Inventory) -> int:
	for i in TOTEM_SLOT:
		if not Blocks.is_unlimited(slots[i]) and inv.get_count(slots[i]) <= 0:
			return i
	return -1


## Met le bloc `id` (posable, ou AIR pour vider) dans la case `slot`. S'il est
## déjà dans une autre case, les deux cases s'échangent. La case du totem ne
## change pas. Renvoie true si la barre a changé.
func assign(slot: int, id: int) -> bool:
	if slot < 0 or slot >= TOTEM_SLOT or not (id == Blocks.AIR or Blocks.is_placeable(id)):
		return false
	if slots[slot] == id:
		return false
	var other := slots.find(id) if id != Blocks.AIR else -1
	if other >= 0:
		slots[other] = slots[slot]
	slots[slot] = id
	return true


## Barre reçue d'un client ou lue dans une sauvegarde, rendue valide : taille
## WS.HOTBAR_SIZE, des ids posables ou AIR (le reste devient AIR), aucun
## doublon (on garde le premier) et le totem dans la dernière case. Un bloc
## peut être écrit par son id ou sa clé texte (Blocks.id_of_saved). Ce qui
## n'est pas un tableau donne la barre par défaut.
static func sanitize(value: Variant) -> PackedInt32Array:
	if not (value is Array or value is PackedInt32Array or value is PackedInt64Array):
		return PackedInt32Array(DEFAULT)
	var out := PackedInt32Array()
	out.resize(WS.HOTBAR_SIZE)
	out.fill(Blocks.AIR)
	out[TOTEM_SLOT] = Blocks.TOTEM
	var n := mini(value.size(), TOTEM_SLOT)
	for i in n:
		var id := Blocks.id_of_saved(value[i])
		if id >= 0 and Blocks.is_placeable(id) and not out.has(id):
			out[i] = id
	return out


## Barre en ids (tableau).
func to_array() -> Array:
	return Array(slots)


## Entrées d'une barre lue dans une sauvegarde que sanitize ne garde pas :
## blocs inconnus (version plus récente, pack absent, valeur illisible), blocs
## réservés (Blocks.is_reserved) et toute case au-delà de WS.HOTBAR_SIZE, même
## un bloc connu (barre plus longue d'une version plus récente) : { case (int)
## -> valeur lue }. Le serveur les garde à part et les remet à la sauvegarde
## (to_save) : rien de ce qu'on ne sait pas lire n'est perdu. Ce qui n'est pas
## un tableau n'a pas d'entrée.
static func unknown_entries(value: Variant) -> Dictionary:
	var out := {}
	if not (value is Array or value is PackedInt32Array or value is PackedInt64Array):
		return out
	for i in value.size():
		var v: Variant = value[i]
		var id := Blocks.id_of_saved(v)
		if i < WS.HOTBAR_SIZE and id >= 0 and not Blocks.is_reserved(id):
			continue
		out[i] = Inventory.as_read(v)
	return out


## Barre `bar` (valide) en ids, avec les entrées inconnues (unknown_entries)
## remises dans leur case si elle est toujours vide, sinon dans la première
## case vide (hors totem), sinon après la dernière case (sanitize ignore ce
## qui dépasse). Toujours le même résultat pour les mêmes données.
static func with_unknown(bar: PackedInt32Array, unknown: Dictionary) -> Array:
	return _merge_unknown(Array(bar), unknown, Blocks.AIR)


## Barre à sauvegarder (fichier du joueur, format 2) : comme with_unknown,
## mais chaque bloc connu écrit par sa clé texte (Blocks.text_key). Une case
## vide s'écrit « waystone:air », relu comme AIR, qui n'est pas posable : la
## case reste vide sans cas particulier ; la dernière est « waystone:totem ».
static func to_save(bar: PackedInt32Array, unknown: Dictionary) -> Array:
	var out := []
	for id in bar:
		out.append(Blocks.text_key(id))
	return _merge_unknown(out, unknown, Blocks.text_key(Blocks.AIR))


## Remet les entrées inconnues dans `out` (voir with_unknown) ; `empty` est
## la valeur d'une case vide dans `out` (AIR ou sa clé texte). Une entrée
## inconnue d'une case de la barre n'est jamais un bloc connu : elle ne peut
## pas être prise pour une case vide.
static func _merge_unknown(out: Array, unknown: Dictionary, empty: Variant) -> Array:
	var homeless := []
	var keys := unknown.keys()
	keys.sort()
	for i: int in keys:
		if i >= out.size():
			while out.size() < i:
				out.append(empty)
			out.append(unknown[i])
		elif i < TOTEM_SLOT and _is_empty(out[i], empty):
			out[i] = unknown[i]
		else:
			homeless.append(unknown[i])
	for v: Variant in homeless:
		var free := -1
		for i in TOTEM_SLOT:
			if _is_empty(out[i], empty):
				free = i
				break
		if free >= 0:
			out[free] = v
		else:
			out.append(v)
	return out


static func _is_empty(v: Variant, empty: Variant) -> bool:
	return typeof(v) == typeof(empty) and v == empty
