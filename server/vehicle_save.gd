class_name VehicleSave
extends RefCounted
## Contenu de vehicles.json : les blocs de chaque radeau (rafts.json, inchangé,
## garde où ils sont ; une version plus ancienne du jeu le lit toujours). Logique
## pure, sans fichier.
##
##   {"format": 1, "vehicles": [{"kind": "waystone:raft", "id", "owner_key",
##     "owner_name", "position": [x, y, z], "yaw",
##     "palette": ["waystone:planks", …], "cells": [[x, y, z, rang dans la palette], …]}]}
##
## Rien n'est perdu : un bloc que ce jeu ne connaît pas garde sa clé (block_names) ;
## une entrée qui ne se lit pas toute entière n'est pas lue à moitié, elle est
## gardée et réécrite telle quelle (VehicleManager).

const FORMAT := 1
const KIND_RAFT := "waystone:raft"
## Champs lus par cette version, du fichier et d'un radeau.
const KNOWN_FILE_KEYS: Array[String] = ["format", "vehicles"]
const KNOWN_KEYS: Array[String] = ["kind", "id", "owner_key", "owner_name", "position", "yaw", "palette", "cells"]

## Blocs que ce jeu ne connaît pas : clé texte -> id donné dans cette partie,
## et l'inverse.
var block_ids := {}
var block_names := {}
var _next_free := WS.BLOCK_ID_MAX


## `unknown` : les blocs inconnus de la table du monde (WorldSave.blocks_unknown),
## clé -> id : le même bloc a le même id à terre et à bord.
func _init(unknown := {}) -> void:
	for key: String in unknown:
		_name_block(key, unknown[key])


func _name_block(key: String, id: int) -> void:
	block_ids[key] = id
	block_names[id] = key


## Vrai si `data` (JSON relu) est un contenu que cette version sait lire.
static func is_readable(data: Variant) -> bool:
	if not data is Dictionary or not data.get("vehicles") is Array:
		return false
	var format := SaveData.int_of(data.get("format"))
	return format >= 1 and format <= FORMAT


## Blocs d'une entrée (Vector3i -> id), ou null si elle ne se lit pas toute
## entière, ou si ce radeau ne tiendrait pas selon les règles de cette version
## (abîmé à la main, ou plus grand, d'une version plus récente).
func read_cells(entry: Dictionary) -> Variant:
	var palette: Variant = entry.get("palette")
	var cells: Variant = entry.get("cells")
	if not palette is Array or not cells is Array or cells.size() > WS.RAFT_MAX_BLOCKS:
		return null
	var ids: Array[int] = []
	for key: Variant in palette:
		if not key is String or key == "" or Blocks.id_of(key) == Blocks.AIR:
			return null
		ids.append(_id_of(key))
	var out := {}
	for c: Variant in cells:
		if not SaveData.is_numbers(c, 4):
			return null
		var cell := Vector3i(int(c[0]), int(c[1]), int(c[2]))
		var rank := int(c[3])
		if out.has(cell) or not RaftShape.in_grid(cell) or rank < 0 or rank >= ids.size():
			return null
		out[cell] = ids[rank]
	for cell: Vector3i in RaftShape.original().cells:
		if not out.has(cell):
			return null
	return out if RaftShape.holds_together(out) else null


## Id du bloc de clé `key` ; un inconnu en reçoit un que rien d'autre ne prend.
func _id_of(key: String) -> int:
	var id := Blocks.id_of(key)
	if id >= 0:
		return id
	if not block_ids.has(key):
		while block_names.has(_next_free):
			_next_free -= 1
		_name_block(key, _next_free)
	return block_ids[key]


## Champs « palette » et « cells » des blocs `blocks` (Vector3i -> id), toujours
## dans le même ordre.
func write_cells(blocks: Dictionary) -> Dictionary:
	var order := blocks.keys()
	order.sort()
	var palette: Array[String] = []
	var cells: Array = []
	for c: Vector3i in order:
		var id: int = blocks[c]
		var key: String = Blocks.text_key(id) if Blocks.is_valid(id) else block_names.get(id, "")
		if not palette.has(key):
			palette.append(key)
		cells.append([c.x, c.y, c.z, palette.find(key)])
	return {"palette": palette, "cells": cells}
