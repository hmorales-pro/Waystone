class_name ChunkEdits
extends RefCounted
## Les modifications des joueurs, stockées comme une différence avec le monde
## généré par la seed : pour chaque chunk modifié, la liste des voxels changés.
##
## - Le générateur les réapplique quand un chunk est (re)généré : une
##   modification survit donc au déchargement des chunks lointains.
## - Le serveur les sauvegarde dans chunks/x_y_z.bin (seuls les chunks modifiés).
## - Un joueur qui rejoint les reçoit avec la seed.
##
## Thread-safe : le générateur lit depuis ses threads pendant que le jeu écrit.

const FORMAT_VERSION := 1
const _CS := WS.CHUNK_SIZE

var _mutex := Mutex.new()
var _chunks := {} # Vector3i (coord. du chunk) -> Dictionary { index local (int) -> id de bloc (int) }
var _dirty := {}  # Vector3i -> true : chunks modifiés depuis la dernière sauvegarde


static func chunk_of(pos: Vector3i) -> Vector3i:
	# Division arrondie vers le bas (correcte aussi pour les négatifs).
	return Vector3i(floori(pos.x / float(_CS)), floori(pos.y / float(_CS)), floori(pos.z / float(_CS)))


static func local_index(pos: Vector3i) -> int:
	var lx := posmod(pos.x, _CS)
	var ly := posmod(pos.y, _CS)
	var lz := posmod(pos.z, _CS)
	return lx + lz * _CS + ly * _CS * _CS


static func index_to_local(index: int) -> Vector3i:
	return Vector3i(index % _CS, index / (_CS * _CS), (index / _CS) % _CS)


static func chunk_key(chunk: Vector3i) -> String:
	return "%d_%d_%d" % [chunk.x, chunk.y, chunk.z]


static func parse_chunk_key(key: String) -> Variant:
	var parts := key.split("_")
	if parts.size() != 3:
		return null
	for p in parts:
		if not p.is_valid_int():
			return null
	return Vector3i(parts[0].to_int(), parts[1].to_int(), parts[2].to_int())


## Enregistre le bloc `block_id` en `pos`. Si c'est le bloc d'origine du monde
## (`natural_id`), l'entrée est supprimée : la sauvegarde ne garde que les
## vraies différences.
func set_block(pos: Vector3i, block_id: int, natural_id: int) -> void:
	var chunk := chunk_of(pos)
	var index := local_index(pos)
	_mutex.lock()
	var entries: Dictionary = _chunks.get(chunk, {})
	if block_id == natural_id:
		entries.erase(index)
	else:
		entries[index] = block_id
	if entries.is_empty():
		_chunks.erase(chunk)
	else:
		_chunks[chunk] = entries
	_dirty[chunk] = true
	_mutex.unlock()


## Bloc modifié en `pos`, ou -1 si ce voxel n'a pas été modifié.
func get_block(pos: Vector3i) -> int:
	_mutex.lock()
	var entries: Dictionary = _chunks.get(chunk_of(pos), {})
	var v: int = entries.get(local_index(pos), -1)
	_mutex.unlock()
	return v


func has_chunk(chunk: Vector3i) -> bool:
	_mutex.lock()
	var r := _chunks.has(chunk)
	_mutex.unlock()
	return r


func get_chunk_count() -> int:
	_mutex.lock()
	var n := _chunks.size()
	_mutex.unlock()
	return n


func get_edit_count() -> int:
	_mutex.lock()
	var n := 0
	for c in _chunks:
		n += _chunks[c].size()
	_mutex.unlock()
	return n


## Applique les modifications d'un chunk à un buffer fraîchement généré.
## Appelé depuis les threads du générateur. `origin` doit être aligné sur 16.
func apply_to_buffer(buffer: VoxelBuffer, origin: Vector3i, channel: int) -> void:
	var chunk := chunk_of(origin)
	_mutex.lock()
	var entries: Dictionary = _chunks.get(chunk, {}).duplicate()
	_mutex.unlock()
	for index: int in entries:
		var l := index_to_local(index)
		buffer.set_voxel(entries[index], l.x, l.y, l.z, channel)


# --- Sérialisation ---------------------------------------------------------------

## Format binaire d'un chunk : u8 version, u16 nombre d'entrées, puis pour
## chaque entrée u16 index local et u16 id de bloc (petit-boutiste).
func encode_chunk(chunk: Vector3i) -> PackedByteArray:
	_mutex.lock()
	var entries: Dictionary = _chunks.get(chunk, {}).duplicate()
	_mutex.unlock()
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_u8(FORMAT_VERSION)
	buf.put_u16(entries.size())
	var keys := entries.keys()
	keys.sort() # sortie stable : même contenu = mêmes octets
	for index: int in keys:
		buf.put_u16(index)
		buf.put_u16(entries[index])
	return buf.data_array


## Remplace le contenu d'un chunk par les données encodées. Renvoie false si
## les données sont invalides (rien n'est modifié dans ce cas).
func decode_chunk(chunk: Vector3i, data: PackedByteArray) -> bool:
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = data
	if data.size() < 3 or buf.get_u8() != FORMAT_VERSION:
		return false
	var count := buf.get_u16()
	if data.size() != 3 + count * 4:
		return false
	var entries := {}
	for i in count:
		var index := buf.get_u16()
		var block := buf.get_u16()
		if index >= _CS * _CS * _CS or not Blocks.is_valid(block):
			return false
		entries[index] = block
	_mutex.lock()
	if entries.is_empty():
		_chunks.erase(chunk)
	else:
		_chunks[chunk] = entries
	_mutex.unlock()
	return true


## Remarque de nouveau des chunks à sauvegarder (après un échec d'écriture).
func mark_dirty(chunks: Array[Vector3i]) -> void:
	_mutex.lock()
	for c in chunks:
		_dirty[c] = true
	_mutex.unlock()


## Liste des chunks modifiés depuis la dernière sauvegarde, et remise à zéro.
func take_dirty_chunks() -> Array[Vector3i]:
	_mutex.lock()
	var out: Array[Vector3i] = []
	for c: Vector3i in _dirty:
		out.append(c)
	_dirty.clear()
	_mutex.unlock()
	return out


## Toutes les modifications, pour un joueur qui rejoint : { "x_y_z": octets }.
func to_network() -> Dictionary:
	_mutex.lock()
	var chunks := _chunks.keys()
	_mutex.unlock()
	var d := {}
	for c: Vector3i in chunks:
		d[chunk_key(c)] = encode_chunk(c)
	return d


func load_network(d: Dictionary) -> bool:
	var ok := true
	for key in d:
		var chunk: Variant = parse_chunk_key(str(key))
		if chunk == null or not d[key] is PackedByteArray or not decode_chunk(chunk, d[key]):
			ok = false
	return ok
