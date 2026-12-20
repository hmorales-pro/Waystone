class_name Inventory
extends RefCounted
## Inventaire minimal : un nombre par type de bloc.
## Le serveur fait foi ; le client en garde une copie pour l'affichage.
##
## Entrées inconnues d'une sauvegarde (bloc d'une version plus récente ou d'un
## pack absent, clé qu'on ne sait pas lire) : gardées telles quelles, à part,
## et réécrites à la sauvegarde. On ne les montre pas et on ne s'en sert pas.

signal changed

var _counts := {} # id de bloc (int) -> quantité (int)
var _unknown := {} # clé lue (String) -> valeur lue, intacte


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
	var before := get_count(block_id)
	var after := mini(before + amount, WS.STACK_MAX)
	_counts[block_id] = after
	if after != before:
		changed.emit()
	return after - before


## Retire des blocs. Renvoie false (et ne change rien) s'il n'y en a pas assez.
func remove(block_id: int, amount: int = 1) -> bool:
	if amount <= 0 or not has(block_id, amount):
		return false
	_counts[block_id] = get_count(block_id) - amount
	if _counts[block_id] == 0:
		_counts.erase(block_id)
	changed.emit()
	return true


## Vrai s'il n'y a aucun bloc connu (les entrées inconnues ne comptent pas).
func is_empty() -> bool:
	return _counts.is_empty()


## Entrées inconnues gardées telles quelles (clé lue -> valeur lue).
func get_unknown() -> Dictionary:
	return _unknown.duplicate()


## Contenu à sauvegarder (fichier du joueur, format 2) : chaque bloc par sa
## clé texte (« "waystone:stone": 12 », Blocks.text_key), plus les entrées
## inconnues lues, intactes.
func to_save() -> Dictionary:
	var d := _unknown.duplicate()
	for id: int in _counts:
		d[Blocks.text_key(id)] = _counts[id]
	return d


## Contenu envoyé au joueur (RPC) : ids en texte (« "1": 12 »), seulement les
## blocs connus. Inchangé depuis le jalon 2 : le réseau garde les ids.
func to_network() -> Dictionary:
	var d := {}
	for id: int in _counts:
		d[str(id)] = _counts[id]
	return d


## Remplace le contenu. Un bloc connu mais non stockable (eau, air…) ou une
## quantité nulle ou négative sont des données invalides : ignorés. Un bloc
## s'écrit par son id (« "1": 5 », réseau et format 1) ou par sa clé texte
## (« "waystone:stone": 12 », format 2, voir Blocks.id_of_saved) : si les deux
## formes sont là, on les additionne. Une clé qui n'est pas un bloc connu (id
## inconnu, pack absent) est gardée telle quelle (voir to_save).
func load_dict(d: Dictionary) -> void:
	_counts.clear()
	_unknown.clear()
	for key in d:
		var text := str(key)
		var id := Blocks.id_of_saved(text.to_int() if text.is_valid_int() else text)
		if id < 0:
			_unknown[text] = as_read(d[key])
			continue
		var n := int(d[key]) if (d[key] is int or d[key] is float) else 0
		if Blocks.is_placeable(id) and n > 0:
			_counts[id] = mini(get_count(id) + n, WS.STACK_MAX)
	changed.emit()


## Valeur gardée telle quelle (voir SaveData.as_read).
static func as_read(v: Variant) -> Variant:
	return SaveData.as_read(v)
