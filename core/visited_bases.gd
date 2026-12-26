class_name VisitedBases
extends RefCounted
## Les bases où un joueur est déjà venu (jalon 11) : le serveur l'y a vu (TravelKeeper).
## Champ « visited_bases » de sa sauvegarde : {"12": [x, y, z]}, le numéro d'une base et son
## totem. Le totem, parce qu'un numéro peut resservir quand bases.json est repris d'une copie
## plus ancienne : une autre base, où l'on n'est jamais venu.

var _totems := {} # id -> Vector3i
## Entrées que cette version ne sait pas lire, réécrites telles quelles ; ou le champ entier,
## d'une forme inconnue : il compte comme « jamais venu », et ce qu'on note alors ne vaut que
## pour cette partie.
var _unread := {}
var _unread_whole: Variant = null


## Il est venu dans la base `id`, de totem `totem`. Vrai si c'est nouveau.
func note(id: int, totem: Vector3i) -> bool:
	if has(id, totem):
		return false
	_totems[id] = totem
	return true


func has(id: int, totem: Vector3i) -> bool:
	return _totems.get(id) == totem


func forget(id: int) -> void:
	_totems.erase(id)


## Oublie les bases qui ne sont plus dans `ids`. À ne demander que si bases.json s'est lu.
func keep_only(ids: Array) -> void:
	for id: int in _totems.keys():
		if not ids.has(id):
			_totems.erase(id)


func load_save(v: Variant) -> void:
	_totems.clear()
	_unread.clear()
	_unread_whole = null if v is Dictionary else SaveData.as_read(v)
	if not v is Dictionary:
		return
	for key: Variant in v:
		if str(key).is_valid_int() and int(str(key)) > 0 and SaveData.is_numbers(v[key], 3):
			_totems[int(str(key))] = Vector3i(SaveData.vector_of(v[key]))
		else:
			_unread[key] = SaveData.as_read(v[key])


## Pour la sauvegarde : {} s'il n'est venu nulle part, jamais rien (l'absence du champ veut
## dire « monde d'avant les passages », TravelKeeper.settle).
func to_save() -> Variant:
	if _unread_whole != null:
		return _unread_whole
	var out := _unread.duplicate(true)
	for id: int in _totems:
		var totem: Vector3i = _totems[id]
		out[str(id)] = [totem.x, totem.y, totem.z]
	return out
