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
##
## Ids inconnus (monde d'une version plus récente, pack absent) : gardés tels
## quels (get_raw_block, sauvegarde, réseau), montrés comme Blocks.UNKNOWN
## (get_block, terrain généré). Le serveur refuse de les casser ou de les
## remplacer : ils ne disparaissent jamais d'une sauvegarde.

const FORMAT_VERSION := 1
const _CS := WS.CHUNK_SIZE

var _mutex := Mutex.new()
var _chunks := {} # Vector3i (coord. du chunk) -> Dictionary { index local (int) -> id de bloc d'origine (int) }
var _dirty := {}  # Vector3i -> true : chunks modifiés depuis la dernière sauvegarde
## Index des sources de lumière posées (lanterne, feu de camp, totem) :
## Vector3i (chunk) -> { index local -> id de bloc }, tenu à jour avec
## _chunks. BlockLights y cherche les sources sans parcourir toutes les
## modifications (un grand chantier en compte des dizaines de milliers).
var _lights := {}
var _light_ids: Array[int] = Blocks.light_sources()
## Chunks sauvegardés dans un format plus récent que celui-ci (Vector3i ->
## true) : on ne sait pas les lire, on les garde donc tels quels. Le serveur
## y refuse toute modification et ne réécrit jamais leur fichier.
var _locked := {}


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
## Écrire Blocks.UNKNOWN sur un id inconnu ne change rien : l'id d'origine
## reste (un client qui reçoit « bloc inconnu » du serveur ne l'oublie pas).
func set_block(pos: Vector3i, block_id: int, natural_id: int) -> void:
	var chunk := chunk_of(pos)
	var index := local_index(pos)
	_mutex.lock()
	var entries: Dictionary = _chunks.get(chunk, {})
	if block_id == Blocks.UNKNOWN and not Blocks.is_valid(entries.get(index, Blocks.AIR)):
		_mutex.unlock()
		return
	if block_id == natural_id:
		entries.erase(index)
	else:
		entries[index] = block_id
	if entries.is_empty():
		_chunks.erase(chunk)
	else:
		_chunks[chunk] = entries
	var lights: Dictionary = _lights.get(chunk, {})
	if block_id != natural_id and _light_ids.has(block_id):
		lights[index] = block_id
	else:
		lights.erase(index)
	if lights.is_empty():
		_lights.erase(chunk)
	else:
		_lights[chunk] = lights
	_dirty[chunk] = true
	_mutex.unlock()


## Bloc modifié en `pos` tel qu'on le montre (Blocks.UNKNOWN pour un id
## inconnu), ou -1 si ce voxel n'a pas été modifié.
func get_block(pos: Vector3i) -> int:
	var v := get_raw_block(pos)
	return v if v < 0 else Blocks.shown(v)


## Id d'origine du bloc modifié en `pos` (même inconnu de ce jeu), ou -1.
func get_raw_block(pos: Vector3i) -> int:
	_mutex.lock()
	var entries: Dictionary = _chunks.get(chunk_of(pos), {})
	var v: int = entries.get(local_index(pos), -1)
	_mutex.unlock()
	return v


## Nombre de blocs dont l'id est inconnu de ce jeu (gardés tels quels).
func get_unknown_count() -> int:
	_mutex.lock()
	var n := 0
	for c in _chunks:
		for index: int in _chunks[c]:
			if not Blocks.is_valid(_chunks[c][index]):
				n += 1
	_mutex.unlock()
	return n


## Verrouille un chunk qu'on ne sait pas lire (format plus récent) : voir
## _locked.
func lock_chunk(chunk: Vector3i) -> void:
	_mutex.lock()
	_locked[chunk] = true
	_mutex.unlock()


func is_locked(chunk: Vector3i) -> bool:
	_mutex.lock()
	var r := _locked.has(chunk)
	_mutex.unlock()
	return r


## Vrai si le bloc en `pos` est dans un chunk verrouillé.
func is_locked_at(pos: Vector3i) -> bool:
	return is_locked(chunk_of(pos))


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


## Positions des blocs modifiés dont l'id est dans `ids` (des blocs connus :
## un id inconnu n'y est jamais), dans le cube de
## côté 2 × radius + 1 centré sur `center` (distance de Tchebychev ≤ radius).
## Ne trouve que des blocs posés par des joueurs (établi, totem, lanterne…),
## jamais ceux du relief généré. Un seul verrouillage ; on ne regarde que les
## chunks qui recoupent le cube, et dans chacun on parcourt soit ses entrées,
## soit les cases du cube, selon ce qui est le plus court.
func find_blocks_near(center: Vector3i, radius: int, ids: Array[int]) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if radius < 0 or ids.is_empty():
		return out
	var lo := center - Vector3i(radius, radius, radius)
	var hi := center + Vector3i(radius, radius, radius)
	var c_lo := chunk_of(lo)
	var c_hi := chunk_of(hi)
	var range_count := (c_hi.x - c_lo.x + 1) * (c_hi.y - c_lo.y + 1) * (c_hi.z - c_lo.z + 1)
	_mutex.lock()
	var chunks: Array[Vector3i] = []
	if range_count <= _chunks.size():
		for cx in range(c_lo.x, c_hi.x + 1):
			for cy in range(c_lo.y, c_hi.y + 1):
				for cz in range(c_lo.z, c_hi.z + 1):
					var c := Vector3i(cx, cy, cz)
					if _chunks.has(c):
						chunks.append(c)
	else:
		for c: Vector3i in _chunks:
			if c.x >= c_lo.x and c.x <= c_hi.x and c.y >= c_lo.y and c.y <= c_hi.y \
					and c.z >= c_lo.z and c.z <= c_hi.z:
				chunks.append(c)
	for c in chunks:
		var entries: Dictionary = _chunks[c]
		var origin := c * _CS
		# Partie du cube dans ce chunk.
		var b_lo := lo.clamp(origin, origin + Vector3i(_CS - 1, _CS - 1, _CS - 1))
		var b_hi := hi.clamp(origin, origin + Vector3i(_CS - 1, _CS - 1, _CS - 1))
		var size := b_hi - b_lo + Vector3i.ONE
		if size.x * size.y * size.z < entries.size():
			for x in range(b_lo.x, b_hi.x + 1):
				for y in range(b_lo.y, b_hi.y + 1):
					for z in range(b_lo.z, b_hi.z + 1):
						var pos := Vector3i(x, y, z)
						if ids.has(entries.get(local_index(pos), -1)):
							out.append(pos)
		else:
			for index: int in entries:
				if not ids.has(entries[index]):
					continue
				var pos := origin + index_to_local(index)
				if pos.x >= lo.x and pos.x <= hi.x and pos.y >= lo.y and pos.y <= hi.y \
						and pos.z >= lo.z and pos.z <= hi.z:
					out.append(pos)
	_mutex.unlock()
	return out


## Vrai si au moins un voxel modifié (bloc posé, trou, id inconnu) est dans
## le cube de côté 2 × radius + 1 centré sur `center`.
func has_edits_near(center: Vector3i, radius: int, spared := Callable()) -> bool:
	return has_edits_in(center - Vector3i(radius, radius, radius), center + Vector3i(radius, radius, radius), spared)


## Vrai si au moins un voxel modifié est dans la boîte [lo, hi] (comprise).
## Un seul verrouillage ; seuls les chunks qui recoupent la boîte sont lus.
## `spared` (facultatif) : Callable(position, id d'origine) -> bool, ce qui ne compte pas.
func has_edits_in(lo: Vector3i, hi: Vector3i, spared := Callable()) -> bool:
	var c_lo := chunk_of(lo)
	var c_hi := chunk_of(hi)
	var span := c_hi - c_lo + Vector3i.ONE
	_mutex.lock()
	var found := false
	if span.x * span.y * span.z <= _chunks.size():
		# Petite boîte, beaucoup de chunks modifiés : seulement ceux de la boîte.
		for i in span.x * span.y * span.z:
			var c := c_lo + Vector3i(i % span.x, i / span.x % span.y, i / (span.x * span.y))
			if _chunks.has(c) and _chunk_has_edits_in(c, lo, hi, spared):
				found = true
				break
	else:
		for c: Vector3i in _chunks:
			if c.x >= c_lo.x and c.x <= c_hi.x and c.y >= c_lo.y and c.y <= c_hi.y and c.z >= c_lo.z and c.z <= c_hi.z \
					and _chunk_has_edits_in(c, lo, hi, spared):
				found = true
				break
	_mutex.unlock()
	return found


## (Verrou pris.) Vrai si le chunk modifié `c` a un voxel modifié dans la
## boîte [lo, hi], sans ceux que `spared` écarte.
func _chunk_has_edits_in(c: Vector3i, lo: Vector3i, hi: Vector3i, spared: Callable) -> bool:
	var origin := c * _CS
	for index: int in _chunks[c]:
		var pos := origin + index_to_local(index)
		if pos.x >= lo.x and pos.x <= hi.x and pos.y >= lo.y and pos.y <= hi.y \
				and pos.z >= lo.z and pos.z <= hi.z \
				and not (spared.is_valid() and spared.call(pos, _chunks[c][index])):
			return true
	return false


## Positions de tous les blocs modifiés dont l'id d'origine est dans `ids`
## (tout le monde : un parcours des seules modifications), triées.
func find_blocks_of(ids: Array[int]) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	_mutex.lock()
	for c: Vector3i in _chunks:
		var origin := c * _CS
		for index: int in _chunks[c]:
			if ids.has(_chunks[c][index]):
				out.append(origin + index_to_local(index))
	_mutex.unlock()
	out.sort()
	return out


## Sources de lumière posées (Blocks.light_sources) dans le cube de côté
## 2 × radius + 1 centré sur `center`, comme find_blocks_near(center, radius,
## Blocks.light_sources()), mais en ne parcourant que l'index des sources :
## le coût dépend du nombre de sources, pas du nombre de modifications.
func find_lights_near(center: Vector3i, radius: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if radius < 0:
		return out
	var lo := center - Vector3i(radius, radius, radius)
	var hi := center + Vector3i(radius, radius, radius)
	var c_lo := chunk_of(lo)
	var c_hi := chunk_of(hi)
	_mutex.lock()
	for c: Vector3i in _lights:
		if c.x < c_lo.x or c.x > c_hi.x or c.y < c_lo.y or c.y > c_hi.y or c.z < c_lo.z or c.z > c_hi.z:
			continue
		var origin := c * _CS
		for index: int in _lights[c]:
			var pos := origin + index_to_local(index)
			if pos.x >= lo.x and pos.x <= hi.x and pos.y >= lo.y and pos.y <= hi.y \
					and pos.z >= lo.z and pos.z <= hi.z:
				out.append(pos)
	_mutex.unlock()
	return out


## Nombre de sources de lumière dans l'index (pour les tests).
func get_light_count() -> int:
	_mutex.lock()
	var n := 0
	for c in _lights:
		n += _lights[c].size()
	_mutex.unlock()
	return n


## Applique les modifications d'un chunk à un buffer fraîchement généré (un
## id inconnu y devient Blocks.UNKNOWN : le terrain n'a de modèle que pour les
## blocs connus). Appelé depuis les threads du générateur. `origin` doit être
## aligné sur 16.
func apply_to_buffer(buffer: VoxelBuffer, origin: Vector3i, channel: int) -> void:
	var chunk := chunk_of(origin)
	_mutex.lock()
	var entries: Dictionary = _chunks.get(chunk, {}).duplicate()
	_mutex.unlock()
	for index: int in entries:
		var l := index_to_local(index)
		buffer.set_voxel(Blocks.shown(entries[index]), l.x, l.y, l.z, channel)


# --- Sérialisation ---------------------------------------------------------------

## Format binaire d'un chunk : u8 version, u16 nombre d'entrées, puis pour
## chaque entrée u16 index local et u16 id de bloc (petit-boutiste). Les ids
## inconnus sont écrits tels qu'ils ont été lus.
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


## Vrai si les données d'un chunk sont d'un format plus récent que celui de
## ce jeu (decode_chunk les refuse) : à garder telles quelles, pas à traiter
## comme un fichier abîmé.
static func is_newer_format(data: PackedByteArray) -> bool:
	return data.size() >= 1 and data[0] > FORMAT_VERSION


## Remplace le contenu d'un chunk par les données encodées. Renvoie false si
## les données sont invalides (rien n'est modifié dans ce cas). Un id de bloc
## inconnu ne les rend pas invalides : il est gardé tel quel (avant l'étape
## « sauvegardes sûres », tout le chunk était ignoré, puis écrasé à la
## modification suivante).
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
		if index >= _CS * _CS * _CS:
			return false
		entries[index] = block
	var lights := {}
	for index: int in entries:
		if _light_ids.has(entries[index]):
			lights[index] = entries[index]
	_mutex.lock()
	if entries.is_empty():
		_chunks.erase(chunk)
	else:
		_chunks[chunk] = entries
	if lights.is_empty():
		_lights.erase(chunk)
	else:
		_lights[chunk] = lights
	_mutex.unlock()
	return true


## Remarque de nouveau des chunks à sauvegarder (après un échec d'écriture).
func mark_dirty(chunks: Array[Vector3i]) -> void:
	_mutex.lock()
	for c in chunks:
		_dirty[c] = true
	_mutex.unlock()


## Vrai s'il reste des chunks à sauvegarder.
func is_dirty() -> bool:
	_mutex.lock()
	var left := not _dirty.is_empty()
	_mutex.unlock()
	return left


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


## Modifications (id montré) des colonnes [lo, hi] (comprises), en un seul
## verrouillage : ce que lit le sol montré (ShownGround), aussi dans un thread.
func collect_columns(lo: Vector2i, hi: Vector2i) -> Dictionary:
	var out := {}
	var c_lo := chunk_of(Vector3i(lo.x, 0, lo.y))
	var c_hi := chunk_of(Vector3i(hi.x, 0, hi.y))
	_mutex.lock()
	if not _chunks.is_empty():
		for cz in range(c_lo.z, c_hi.z + 1):
			for cx in range(c_lo.x, c_hi.x + 1):
				for cy in WS.WORLD_HEIGHT / _CS:
					var c := Vector3i(cx, cy, cz)
					if not _chunks.has(c):
						continue
					var origin := c * _CS
					var e: Dictionary = _chunks[c]
					for index: int in e:
						var p := origin + index_to_local(index)
						if p.x >= lo.x and p.x <= hi.x and p.z >= lo.y and p.z <= hi.y:
							out[p] = Blocks.shown(e[index])
	_mutex.unlock()
	return out
