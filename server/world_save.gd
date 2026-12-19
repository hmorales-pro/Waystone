class_name WorldSave
extends RefCounted
## Sauvegarde d'un monde, côté serveur uniquement.
##
## Structure (dans WS.SAVES_DIR/<nom du monde>/) :
##   world.json          seed, taille, versions, dates   (jalon 1)
##   chunks/x_y_z.bin    chunks modifiés seulement        (jalon 2)
##   bases.json          bases                            (jalon 5)
##   players/<id>.json   inventaire, position             (jalon 2+)

var world_name: String
var world_seed: int = 0
var size := Vector3i(WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE)
var format_version: int = WS.SAVE_FORMAT_VERSION
var worldgen_version: int = WS.WORLDGEN_VERSION
var created_at: String = ""
var last_played_at: String = ""


func _init(p_world_name: String) -> void:
	world_name = p_world_name


static func world_dir(p_world_name: String) -> String:
	return WS.SAVES_DIR.path_join(p_world_name)


static func exists(p_world_name: String) -> bool:
	return FileAccess.file_exists(world_dir(p_world_name).path_join("world.json"))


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
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return OK
