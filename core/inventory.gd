class_name Inventory
extends RefCounted
## Inventaire minimal : un nombre par type de bloc.
## Le serveur fait foi ; le client en garde une copie pour l'affichage.

signal changed

var _counts := {} # id de bloc (int) -> quantité (int)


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


func is_empty() -> bool:
	return _counts.is_empty()


## Format d'échange (RPC et JSON) : clés en texte, car JSON n'a pas de clés entières.
func to_dict() -> Dictionary:
	var d := {}
	for id: int in _counts:
		d[str(id)] = _counts[id]
	return d


func load_dict(d: Dictionary) -> void:
	_counts.clear()
	for key in d:
		var id := str(key).to_int()
		var n := int(d[key])
		if Blocks.is_placeable(id) and n > 0:
			_counts[id] = mini(n, WS.STACK_MAX)
	changed.emit()
