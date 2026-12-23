class_name Inventory
extends RefCounted
## Inventaire : un nombre par type de bloc et, depuis le jalon 10, par objet
## qui n'est pas un bloc (Items : provisions, matières, outils).
## Le serveur fait foi ; le client en garde une copie pour l'affichage.
##
## Une « entrée » est un id de bloc (int) ou une clé d'objet (String) :
## count_of, can_add_entry, add_entry et remove_entry prennent l'un ou l'autre
## (recettes).
##
## Entrées inconnues d'une sauvegarde (bloc ou objet d'une version plus
## récente ou d'un pack absent, clé ou valeur qu'on ne sait pas lire) : gardées
## telles quelles, à part, et réécrites à la sauvegarde. On ne les montre pas et
## on ne s'en sert pas. Un objet connu dont la valeur est illisible (une hache
## avec son usure, écrite par une version plus récente) ne se gagne donc plus
## (is_kept_as_is) : le nouveau compte prendrait sa place dans la sauvegarde.

signal changed

## Registre des objets (null : celui du jeu). Les tests y mettent {} pour se
## comporter comme un jeu qui ne connaît aucun objet.
var items_registry: Variant = null

var _counts := {} # id de bloc (int) -> quantité (int)
var _items := {} # clé d'objet connu (String) -> quantité (int)
var _unknown := {} # clé lue (String) -> valeur lue, intacte


# --- Blocs ---------------------------------------------------------------------------

func get_count(block_id: int) -> int:
	return _counts.get(block_id, 0)


func has(block_id: int, amount: int = 1) -> bool:
	return get_count(block_id) >= amount


## Vrai si `amount` blocs peuvent être ajoutés sans dépasser WS.STACK_MAX.
func can_add(block_id: int, amount: int = 1) -> bool:
	return Blocks.is_placeable(block_id) and get_count(block_id) + amount <= WS.STACK_MAX


## Ajoute des blocs. Renvoie la quantité réellement ajoutée (limite WS.STACK_MAX).
func add(block_id: int, amount: int = 1) -> int:
	if not Blocks.is_placeable(block_id) or amount <= 0:
		return 0
	return _add_to(_counts, block_id, amount, WS.STACK_MAX)


## Retire des blocs. Renvoie false (et ne change rien) s'il n'y en a pas assez.
func remove(block_id: int, amount: int = 1) -> bool:
	return _remove_from(_counts, block_id, amount)


# --- Objets --------------------------------------------------------------------------

func get_item(key: String) -> int:
	return _items.get(key, 0)


func has_item(key: String, amount: int = 1) -> bool:
	return get_item(key) >= amount


## Vrai si la sauvegarde a, pour la clé `key`, une valeur que ce jeu ne sait
## pas lire (gardée telle quelle).
func is_kept_as_is(key: String) -> bool:
	return _unknown.has(key)


## Vrai si `amount` objets `key` (connus) peuvent être ajoutés sans dépasser ce
## qu'on peut en porter (Items.max_of).
func can_add_item(key: String, amount: int = 1) -> bool:
	return Items.is_known(key, items_registry) and not is_kept_as_is(key) \
		and get_item(key) + amount <= Items.max_of(key, items_registry)


## Ajoute des objets. Renvoie la quantité réellement ajoutée (0 pour un objet
## inconnu ou gardé tel quel ; limite Items.max_of).
func add_item(key: String, amount: int = 1) -> int:
	if amount <= 0 or not Items.is_known(key, items_registry) or is_kept_as_is(key):
		return 0
	return _add_to(_items, key, amount, Items.max_of(key, items_registry))


## Retire des objets. Renvoie false (et ne change rien) s'il n'y en a pas assez.
func remove_item(key: String, amount: int = 1) -> bool:
	return _remove_from(_items, key, amount)


## Clés des objets possédés, dans l'ordre du registre.
func item_keys() -> Array[String]:
	var out: Array[String] = []
	for k in Items.keys(items_registry):
		if _items.has(k):
			out.append(k)
	return out


# --- Entrées : un bloc ou un objet -----------------------------------------------------

func count_of(entry: Variant) -> int:
	return get_count(entry) if entry is int else get_item(str(entry))


func can_add_entry(entry: Variant, amount: int = 1) -> bool:
	return can_add(entry, amount) if entry is int else can_add_item(str(entry), amount)


func add_entry(entry: Variant, amount: int = 1) -> int:
	return add(entry, amount) if entry is int else add_item(str(entry), amount)


func remove_entry(entry: Variant, amount: int = 1) -> bool:
	return remove(entry, amount) if entry is int else remove_item(str(entry), amount)


func _add_to(counts: Dictionary, entry: Variant, amount: int, limit: int) -> int:
	var before: int = counts.get(entry, 0)
	var after := maxi(mini(before + amount, limit), before)
	if after != before:
		counts[entry] = after
		changed.emit()
	return after - before


func _remove_from(counts: Dictionary, entry: Variant, amount: int) -> bool:
	var before: int = counts.get(entry, 0)
	if amount <= 0 or before < amount:
		return false
	if before == amount:
		counts.erase(entry)
	else:
		counts[entry] = before - amount
	changed.emit()
	return true


# --- Tout l'inventaire ---------------------------------------------------------------

## Vrai s'il n'y a ni bloc ni objet connus (les entrées inconnues ne comptent
## pas).
func is_empty() -> bool:
	return _counts.is_empty() and _items.is_empty()


## Entrées inconnues gardées telles quelles (clé lue -> valeur lue).
func get_unknown() -> Dictionary:
	return _unknown.duplicate()


## Contenu à sauvegarder (fichier du joueur, format 2), en un seul
## dictionnaire : chaque bloc et chaque objet par sa clé texte
## (« "waystone:stone": 12, "waystone:berries": 3 » ; aucune clé d'objet n'est
## une clé de bloc), plus les entrées inconnues lues, intactes. Un bloc dont
## la clé porte une valeur gardée telle quelle s'écrit par son id (relu de
## même, voir load_dict).
func to_save() -> Dictionary:
	var d := _unknown.duplicate()
	for id: int in _counts:
		var key := Blocks.text_key(id)
		d[str(id) if is_kept_as_is(key) else key] = _counts[id]
	for key: String in _items:
		d[key] = _items[key]
	return d


## Contenu envoyé au joueur (RPC) : les blocs par id en texte (« "1": 12 »,
## comme depuis le jalon 2), les objets par clé texte (« "waystone:berries":
## 3 »). Seulement les entrées connues.
func to_network() -> Dictionary:
	var d := {}
	for id: int in _counts:
		d[str(id)] = _counts[id]
	for key: String in _items:
		d[key] = _items[key]
	return d


## Remplace le contenu. Un bloc connu mais non stockable (eau, air…) ou une
## quantité nulle ou négative sont des données invalides : ignorés. Un bloc
## s'écrit par son id (« "1": 5 », réseau et format 1) ou par sa clé texte
## (« "waystone:stone": 12 », format 2, voir Blocks.id_of_saved) : si les deux
## formes sont là, on les additionne. Un objet s'écrit toujours par sa clé
## texte ; s'il y en a plus que Items.max_of (réglé autrement par une autre
## version), ils sont gardés, on ne peut seulement plus en ajouter. Une clé qui
## n'est ni un bloc ni un objet connus (id inconnu, pack absent), un bloc
## réservé (Blocks.is_reserved) ou une valeur qui n'est pas un nombre (version
## plus récente) sont gardés tels quels (voir to_save).
func load_dict(d: Dictionary) -> void:
	_counts.clear()
	_items.clear()
	_unknown.clear()
	for key in d:
		var text := str(key)
		var entry: Variant = Items.entry_of_saved(text, items_registry)
		var reserved: bool = entry is int and Blocks.is_reserved(entry)
		if entry == null or reserved or not (d[key] is int or d[key] is float):
			_unknown[text] = as_read(d[key])
			continue
		var n := int(d[key])
		if n <= 0:
			continue
		if entry is String:
			_items[entry] = mini(n, WS.STACK_MAX)
		elif Blocks.is_placeable(entry):
			_counts[entry] = mini(get_count(entry) + n, WS.STACK_MAX)
	changed.emit()


## Valeur gardée telle quelle (voir SaveData.as_read).
static func as_read(v: Variant) -> Variant:
	return SaveData.as_read(v)
