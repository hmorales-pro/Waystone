class_name Hotbar
extends RefCounted
## Barre : WS.HOTBAR_SIZE cases (touches 1 à 9), réglable par le joueur depuis
## le sac (Tab). Logique pure, partagée par le client (qui l'arrange) et le
## serveur (qui la sauvegarde avec le joueur).
##
## Une case est Blocks.AIR (vide), l'id d'un bloc posable, ou la clé d'un objet
## qui se tient (Items.goes_in_bar : provision, outil, longue-vue) : une entrée,
## à comparer par Items.same_entry. La dernière garde toujours le totem. Un objet
## n'y va que si le joueur l'y met ; resté dans le sac, il sert autant.
## Une case dont le compte retombe à 0 garde son entrée (grisée) : rien ne se
## décale, sauf pour faire place à un bloc nouveau quand la barre est pleine
## (auto_fill).
## C'est une préférence d'affichage : pour poser, le serveur vérifie
## l'inventaire, jamais la barre.

## Case réservée au totem (la dernière, touche 9).
const TOTEM_SLOT := WS.HOTBAR_SIZE - 1
## Barre d'un nouveau joueur.
const DEFAULT := [Blocks.STONE, Blocks.DIRT, Blocks.GRASS, Blocks.SAND,
	Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.TOTEM]

var slots := DEFAULT.duplicate()
## Blocs possédés au dernier auto_fill (null : aucun encore).
var _owned: Variant = null


## Range chaque bloc possédé qui n'est pas encore dans la barre dans la
## première case vide (dans l'ordre de Blocks.PLACEABLE). Sans case vide, un bloc
## qu'on vient d'avoir prend celle d'un bloc épuisé : fabriqué, il se pose tout de
## suite. Jamais un objet : lui, c'est le joueur qui le range. Renvoie true si la
## barre a changé.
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


## Première case dont le bloc ou l'objet est épuisé, -1 s'il n'y en a pas.
func _spent_slot(inv: Inventory) -> int:
	for i in TOTEM_SLOT:
		if slots[i] is String and inv.get_item(slots[i]) <= 0 \
				or slots[i] is int and not Blocks.is_unlimited(slots[i]) and inv.get_count(slots[i]) <= 0:
			return i
	return -1


## Met `entry` (bloc posable, objet qui se tient, ou AIR pour vider) dans la case
## `slot`. S'il est déjà dans une autre case, les deux cases s'échangent. La case
## du totem ne change pas. Renvoie true si la barre a changé.
func assign(slot: int, entry: Variant, reg: Variant = null) -> bool:
	if slot < 0 or slot >= TOTEM_SLOT or not (is_empty_entry(entry) or accepts(entry, reg)):
		return false
	if Items.same_entry(slots[slot], entry):
		return false
	var other := find(entry) if not is_empty_entry(entry) else -1
	if other >= 0:
		slots[other] = slots[slot]
	slots[slot] = entry
	return true


## Case de `entry`, -1 s'il n'est pas dans la barre.
func find(entry: Variant) -> int:
	for i in slots.size():
		if Items.same_entry(slots[i], entry):
			return i
	return -1


## Vrai si `entry` est une case vide.
static func is_empty_entry(entry: Variant) -> bool:
	return entry is int and entry == Blocks.AIR


## Vrai si `entry` peut aller dans une case choisie par le joueur : un bloc posable,
## ou un objet qui se tient en main.
static func accepts(entry: Variant, reg: Variant = null) -> bool:
	return Blocks.is_placeable(entry) if entry is int else entry is String and Items.goes_in_bar(entry, reg)


## Ce que montre une main à qui l'on dit `v` (reçu d'un client, ou du serveur) : un bloc
## posable ou illimité (le totem), un objet qui se tient ; AIR pour toute autre valeur.
static func held_of(v: Variant, reg: Variant = null) -> Variant:
	var entry: Variant = _entry_of(v, reg)
	if entry is int and Blocks.is_unlimited(entry) or accepts(entry, reg):
		return entry
	return Blocks.AIR


## Ce qu'on voit en main quand la case choisie contient `entry` : lui, si `inv` en a (ou
## s'il est illimité), sinon AIR. La même règle pour soi et pour les autres.
static func shown_in_hand(entry: Variant, inv: Inventory) -> Variant:
	if inv == null or is_empty_entry(entry):
		return Blocks.AIR
	return entry if entry is int and Blocks.is_unlimited(entry) or inv.count_of(entry) > 0 else Blocks.AIR


## Barre reçue d'un client ou lue dans une sauvegarde, rendue valide : taille
## WS.HOTBAR_SIZE, des entrées permises (accepts) ou AIR (le reste devient AIR),
## aucun doublon (on garde le premier) et le totem dans la dernière case. Un bloc
## peut être écrit par son id ou sa clé texte (Blocks.id_of_saved), un objet par sa
## clé : une barre d'avant les objets se lit telle quelle. Ce qui n'est pas un
## tableau donne la barre par défaut.
static func sanitize(value: Variant, reg: Variant = null) -> Array:
	if not (value is Array or value is PackedInt32Array or value is PackedInt64Array):
		return DEFAULT.duplicate()
	var out := []
	out.resize(WS.HOTBAR_SIZE)
	out.fill(Blocks.AIR)
	out[TOTEM_SLOT] = Blocks.TOTEM
	var n := mini(value.size(), TOTEM_SLOT)
	for i in n:
		var entry: Variant = _entry_of(value[i], reg)
		if entry != null and accepts(entry, reg) and not out.has(entry):
			out[i] = entry
	return out


## Entrée lue ou reçue : id de bloc, clé d'un objet connu, ou null.
static func _entry_of(v: Variant, reg: Variant) -> Variant:
	var id := Blocks.id_of_saved(v)
	if id >= 0:
		return id
	return v if v is String and Items.is_known(v, reg) else null


## Entrées d'une barre lue dans une sauvegarde que sanitize ne garde pas :
## blocs et objets inconnus (version plus récente, pack absent, valeur illisible),
## objets qui ne se tiennent pas dans ce jeu, blocs réservés (Blocks.is_reserved) et toute case au-delà de WS.HOTBAR_SIZE, même
## un bloc connu (barre plus longue d'une version plus récente) : { case (int)
## -> valeur lue }. Le serveur les garde à part et les remet à la sauvegarde
## (to_save) : rien de ce qu'on ne sait pas lire n'est perdu. Ce qui n'est pas
## un tableau n'a pas d'entrée.
static func unknown_entries(value: Variant, reg: Variant = null) -> Dictionary:
	var out := {}
	if not (value is Array or value is PackedInt32Array or value is PackedInt64Array):
		return out
	for i in value.size():
		var v: Variant = value[i]
		var entry: Variant = _entry_of(v, reg)
		if i < WS.HOTBAR_SIZE and (entry is int and not Blocks.is_reserved(entry) or entry is String and accepts(entry, reg)):
			continue
		out[i] = Inventory.as_read(v)
	return out


## Barre `bar` (valide), avec les entrées inconnues (unknown_entries)
## remises dans leur case si elle est toujours vide, sinon dans la première
## case vide (hors totem), sinon après la dernière case (sanitize ignore ce
## qui dépasse). Toujours le même résultat pour les mêmes données.
static func with_unknown(bar: Array, unknown: Dictionary) -> Array:
	return _merge_unknown(bar.duplicate(), unknown, Blocks.AIR)


## Barre à sauvegarder (fichier du joueur, format 2) : comme with_unknown,
## mais chaque entrée connue écrite par sa clé texte (Items.entry_save_key). Une case
## vide s'écrit « waystone:air », relu comme AIR, qui n'est pas posable : la
## case reste vide sans cas particulier ; la dernière est « waystone:totem ».
static func to_save(bar: Array, unknown: Dictionary) -> Array:
	var out := bar.map(Items.entry_save_key)
	return _merge_unknown(out, unknown, Blocks.text_key(Blocks.AIR))


## Remet les entrées inconnues dans `out` (voir with_unknown) ; `empty` est
## la valeur d'une case vide dans `out` (AIR ou sa clé texte). Une entrée
## inconnue d'une case de la barre n'est jamais une entrée connue : elle ne peut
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
