class_name WorldSave
extends RefCounted
## Sauvegarde d'un monde, côté serveur uniquement.
##
## Structure (dans WS.SAVES_DIR/<nom du monde>/) :
##   world.json          seed, taille, versions, dates   (jalon 1)
##                       heure du monde                  (jalon 6)
##   chunks/x_y_z.bin    chunks modifiés seulement (voir ChunkEdits)
##   rafts.json          radeaux                          (jalon 4)
##   bases.json          bases (totems, zones, invités)   (jalon 5)
##   players/<id>.json   inventaire, position

var world_name: String
var world_seed: int = 0
var size := Vector3i(WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE)
var format_version: int = WS.SAVE_FORMAT_VERSION
var worldgen_version: int = WS.WORLDGEN_VERSION
var created_at: String = ""
var last_played_at: String = ""
## Identifiant aléatoire du monde. Les joueurs s'y identifient par une preuve
## propre à ce monde (PlayerToken.proof) : un hôte n'apprend jamais leur jeton.
var uid: String = ""
## Heure du monde en jours écoulés (voir DayCycle). Champ facultatif de
## world.json : un monde d'avant le cycle jour/nuit commence au matin.
var world_time: float = WS.NEW_WORLD_TIME


func _init(p_world_name: String) -> void:
	world_name = p_world_name


static func world_dir(p_world_name: String) -> String:
	return WS.SAVES_DIR.path_join(p_world_name)


static func exists(p_world_name: String) -> bool:
	return FileAccess.file_exists(world_dir(p_world_name).path_join("world.json"))


## Version du générateur avec laquelle le monde a été créé (sans le charger
## ni afficher d'avertissement), ou -1 s'il est absent ou illisible.
static func stored_worldgen_version(p_world_name: String) -> int:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(
		world_dir(p_world_name).path_join("world.json")))
	if not data is Dictionary:
		return -1
	return int(data.get("worldgen_version", WS.WORLDGEN_VERSION))


## Avertissement pour un monde créé avec une autre version du générateur
## (`v` : version stockée dans world.json). "" si c'est la version actuelle.
static func version_notice(v: int) -> String:
	if v < WS.WORLDGEN_VERSION:
		return "Il vient d'une ancienne version : le relief a changé autour de tes constructions."
	if v > WS.WORLDGEN_VERSION:
		return "Il a été créé par une version plus récente du jeu : le relief sera celui de cette version-ci, différent autour de tes constructions. Mets le jeu à jour."
	return ""


func get_dir() -> String:
	return world_dir(world_name)


## Charge le monde s'il existe, sinon le crée avec la seed donnée
## (ou une seed aléatoire si p_seed est null).
static func load_or_create(p_world_name: String, p_seed: Variant) -> WorldSave:
	var save := WorldSave.new(p_world_name)
	if exists(p_world_name):
		var err := save.load_from_disk()
		if err != OK:
			push_error("Monde « %s » illisible (erreur %d)" % [p_world_name, err])
			return null
	else:
		save.world_seed = p_seed if p_seed != null else SeedUtil.random_seed()
		save.created_at = Time.get_datetime_string_from_system(true)
	if save.uid.is_empty(): # nouveau monde, ou monde d'avant les identifiants
		save.uid = PlayerToken.generate()
	save.last_played_at = Time.get_datetime_string_from_system(true)
	if save.store_to_disk() != OK:
		return null
	return save


func to_dict() -> Dictionary:
	return {
		# La seed est stockée en texte : JSON lit les nombres en flottants et
		# perdrait la précision d'un entier 64 bits.
		"seed": str(world_seed),
		"size": [size.x, size.y, size.z],
		"format_version": format_version,
		"worldgen_version": worldgen_version,
		"created_at": created_at,
		"last_played_at": last_played_at,
		"uid": uid,
		"world_time": world_time,
	}


func from_dict(d: Dictionary) -> Error:
	if not d.has("seed") or not str(d["seed"]).is_valid_int():
		return ERR_INVALID_DATA
	world_seed = str(d["seed"]).to_int()
	var s: Array = d.get("size", [WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE])
	size = Vector3i(int(s[0]), int(s[1]), int(s[2]))
	format_version = int(d.get("format_version", WS.SAVE_FORMAT_VERSION))
	worldgen_version = int(d.get("worldgen_version", WS.WORLDGEN_VERSION))
	created_at = str(d.get("created_at", ""))
	last_played_at = str(d.get("last_played_at", ""))
	uid = str(d.get("uid", ""))
	if not PlayerToken.is_valid(uid):
		uid = ""
	world_time = DayCycle.sanitize(d.get("world_time"))
	var expected := Vector3i(WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE)
	if size != expected:
		push_warning("Monde de taille %s, jeu en %s : le terrain non modifié peut différer." % [size, expected])
	if worldgen_version != WS.WORLDGEN_VERSION:
		push_warning("Monde créé avec le générateur v%d, jeu en v%d : le terrain non modifié peut différer."
			% [worldgen_version, WS.WORLDGEN_VERSION])
	return OK


func load_from_disk() -> Error:
	var path := get_dir().path_join("world.json")
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return FileAccess.get_open_error()
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		return ERR_PARSE_ERROR
	return from_dict(data)


func store_to_disk() -> Error:
	var err := DirAccess.make_dir_recursive_absolute(get_dir())
	if err != OK:
		return err
	var f := FileAccess.open(get_dir().path_join("world.json"), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	# Pleine précision : l'heure (flottant) est relue à l'identique.
	f.store_string(JSON.stringify(to_dict(), "\t", true, true))
	f.close()
	return OK


# --- Chunks modifiés ----------------------------------------------------------------

func chunks_dir() -> String:
	return get_dir().path_join("chunks")


## Charge toutes les modifications (chunks/x_y_z.bin). Les blocs inconnus de
## ce jeu (version plus récente, pack absent) sont gardés tels quels (voir
## ChunkEdits). Les fichiers illisibles sont signalés et ignorés, et on en
## garde une copie « .corrompu » avant qu'une modification du chunk ne les
## écrase.
func load_chunk_edits() -> ChunkEdits:
	var edits := ChunkEdits.new()
	var dir := chunks_dir()
	if not DirAccess.dir_exists_absolute(dir):
		return edits
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".bin"):
			continue
		var chunk: Variant = ChunkEdits.parse_chunk_key(f.get_basename())
		var data := FileAccess.get_file_as_bytes(dir.path_join(f))
		if chunk == null or not edits.decode_chunk(chunk, data):
			push_warning("Chunk sauvegardé illisible, ignoré (copie gardée en .corrompu) : %s" % f)
			DirAccess.copy_absolute(dir.path_join(f), dir.path_join(f) + ".corrompu")
	edits.take_dirty_chunks() # tout vient d'être chargé : rien à réécrire
	var unknown := edits.get_unknown_count()
	if unknown > 0:
		push_warning("Monde « %s » : %d bloc(s) inconnu(s) de cette version (version plus récente du jeu ou pack absent), gardés tels quels."
			% [world_name, unknown])
	return edits


## Écrit les chunks modifiés depuis la dernière sauvegarde. Un chunk revenu à
## son état d'origine voit son fichier supprimé.
func store_chunk_edits(edits: ChunkEdits) -> Error:
	var dirty := edits.take_dirty_chunks()
	if dirty.is_empty():
		return OK
	var err := DirAccess.make_dir_recursive_absolute(chunks_dir())
	if err != OK:
		edits.mark_dirty(dirty) # on réessaiera à la prochaine sauvegarde
		return err
	for i in dirty.size():
		var chunk := dirty[i]
		var path := chunks_dir().path_join(ChunkEdits.chunk_key(chunk) + ".bin")
		if not edits.has_chunk(chunk):
			if FileAccess.file_exists(path):
				err = DirAccess.remove_absolute(path)
				if err != OK:
					edits.mark_dirty(dirty.slice(i))
					return err
			continue
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			# Les chunks pas encore écrits restent à sauvegarder.
			edits.mark_dirty(dirty.slice(i))
			return FileAccess.get_open_error()
		f.store_buffer(edits.encode_chunk(chunk))
		err = f.get_error() # disque plein, etc.
		f.close()
		if err != OK:
			edits.mark_dirty(dirty.slice(i))
			return err
	return OK


# --- Radeaux -------------------------------------------------------------------------

func load_rafts() -> Array:
	var data: Variant = _load_json("rafts.json")
	return data if data is Array else []


func store_rafts(data: Array) -> Error:
	return _store_json("rafts.json", data)


# --- Bases -------------------------------------------------------------------------

## Contenu de bases.json (voir BaseManager.load_save), ou null.
func load_bases() -> Variant:
	return _load_json("bases.json")


func store_bases(data: Dictionary) -> Error:
	return _store_json("bases.json", data)


## Lit un fichier JSON du monde. Absent : null. Illisible (écriture
## interrompue…) : null aussi, mais on en garde une copie « .corrompu » avant
## qu'une sauvegarde ne l'écrase, pour pouvoir le réparer à la main.
## Si l'écriture a été coupée pendant le renommage (Windows efface l'ancien
## fichier avant de déplacer le nouveau), on reprend le « .tmp » complet.
func _load_json(file_name: String) -> Variant:
	var path := get_dir().path_join(file_name)
	var data: Variant = _parse_json_file(path)
	if data == null:
		var from_tmp: Variant = _parse_json_file(path + ".tmp")
		if from_tmp != null:
			push_warning("Sauvegarde reprise depuis %s.tmp" % path)
			if FileAccess.file_exists(path):
				DirAccess.copy_absolute(path, path + ".corrompu")
			DirAccess.rename_absolute(path + ".tmp", path)
			return from_tmp
	if data == null and FileAccess.file_exists(path):
		push_warning("Sauvegarde illisible : %s (copie gardée en .corrompu)" % path)
		DirAccess.copy_absolute(path, path + ".corrompu")
	return data


func has_file(file_name: String) -> bool:
	return FileAccess.file_exists(get_dir().path_join(file_name))


## Contenu JSON du fichier, ou null (absent ou illisible).
static func _parse_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null


## Écrit un fichier JSON du monde d'un coup : dans un fichier temporaire, puis
## renommé par-dessus l'ancien (un arrêt brutal ne laisse pas un fichier coupé).
func _store_json(file_name: String, data: Variant) -> Error:
	var path := get_dir().path_join(file_name)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var written := f.store_string(JSON.stringify(data, "\t"))
	var err := f.get_error()
	f.close()
	if not written or err != OK:
		# Disque plein… : on garde l'ancien fichier intact.
		DirAccess.remove_absolute(tmp)
		return err if err != OK else ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(tmp, path)


# --- Joueurs -----------------------------------------------------------------------

func players_dir() -> String:
	return get_dir().path_join("players")


func load_player(key: String) -> Dictionary:
	var path := players_dir().path_join(key.validate_filename() + ".json")
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


## Met de côté la sauvegarde d'un joueur (players/<clé>.json →
## <clé>.migre.json) : elle ne sera plus chargée.
func archive_player(key: String) -> Error:
	var path := players_dir().path_join(key.validate_filename() + ".json")
	if not FileAccess.file_exists(path):
		return OK
	return DirAccess.rename_absolute(path, path.get_basename() + ".migre.json")


func store_player(key: String, data: Dictionary) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(players_dir())
	if err != OK:
		return err
	var f := FileAccess.open(players_dir().path_join(key.validate_filename() + ".json"), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return OK
