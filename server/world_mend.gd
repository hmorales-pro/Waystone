class_name WorldMend
extends RefCounted
## Raccommode un monde avant de l'ouvrir : un fichier du jeu dont le contenu ne se lit
## plus (coupure de courant) est repris, lui seul, de la copie la plus récente où il est
## bon. L'abîmé est d'abord gardé en « .corrompu ». Le reste du jeu ne voit qu'un monde
## sain. Un format plus récent n'est pas abîmé : on n'y touche pas.

const ROOT_FILES: Array[String] = [WorldSave.WORLD_FILE, WorldSave.RAFTS_FILE, WorldSave.VEHICLES_FILE, WorldSave.BASES_FILE,
	WorldSave.WAYSTONES_FILE, WorldSave.GREAT_FILE]


## Vrai pour un fichier que ce jeu écrit dans un monde (chemin relatif au monde).
static func is_known(rel: String) -> bool:
	return rel in ROOT_FILES or _is_chunk(rel) or _is_player(rel)


static func _is_chunk(rel: String) -> bool:
	return rel.get_base_dir() == WorldSave.CHUNKS and rel.ends_with(".bin") and ChunkEdits.parse_chunk_key(rel.get_file().get_basename()) != null


static func _is_player(rel: String) -> bool:
	return rel.get_base_dir() == WorldSave.PLAYERS and WorldSave.is_player_file(rel.get_file())


## Vrai si `bytes` est un contenu que ce jeu sait lire pour ce fichier, ou celui d'une
## version plus récente.
static func is_good(rel: String, bytes: PackedByteArray) -> bool:
	if _is_chunk(rel):
		return ChunkEdits.is_newer_format(bytes) or ChunkEdits.new().decode_chunk(Vector3i.ZERO, bytes)
	var data: Variant = SafeFile.parse(bytes)
	match rel:
		WorldSave.WORLD_FILE:
			return data is Dictionary and (SaveData.int_of(data.get("format_version")) > WS.SAVE_FORMAT_VERSION or str(data.get("seed", "")).is_valid_int())
		WorldSave.RAFTS_FILE, WorldSave.BASES_FILE:
			return data is Array or data is Dictionary
	return data is Dictionary


## Fichiers du jeu de `files` à reprendre : contenu qui ne se lit pas, ou `world.json`
## absent.
static func hurt(files: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for rel: String in files:
		if is_known(rel) and not is_good(rel, files[rel]):
			out.append(rel)
	if not files.is_empty() and not files.has(WorldSave.WORLD_FILE):
		out.append(WorldSave.WORLD_FILE)
	return out


## Raccommode le monde `dir`, dont `files` est le contenu, tenu à jour. `folder` : ses
## copies. Rend {repaired: {fichier -> fiche de la copie}, lost: [fichiers que rien ne
## remplace]}.
static func mend(dir: String, files: Dictionary, folder: String) -> Dictionary:
	var cut := _take_tmps(dir, files)
	var lost := hurt(files)
	var bad := lost + cut
	var out := {"repaired": {}, "lost": lost}
	if bad.is_empty():
		return out
	var copies := WorldBackups.entries(folder).filter(func(e: Dictionary) -> bool: return e["state"] == OK)
	# Les copies d'un temps que le joueur a quitté servent en dernier.
	var ordinary := copies.filter(func(e: Dictionary) -> bool: return not WorldBackups.FOREVER.has(e["why"]))
	for e: Dictionary in ordinary + copies.filter(func(e: Dictionary) -> bool: return WorldBackups.FOREVER.has(e["why"])):
		if bad.is_empty():
			break
		var copy := WorldBackups.check(WorldBackups.root().path_join(folder).path_join(e["id"]))
		if not copy["ok"]:
			continue
		for rel: String in bad.duplicate():
			if copy["files"].has(rel) and is_good(rel, copy["files"][rel]) and _keep_aside(dir, files, rel) \
					and SafeFile.store(dir.path_join(rel), copy["files"][rel]) == OK:
				files[rel] = copy["files"][rel]
				out["repaired"][rel] = e["about"]
				bad.erase(rel)
				lost.erase(rel)
	# Un morceau de pays perdu reste à côté : le dire une fois suffit.
	for rel: String in lost:
		if _is_chunk(rel) and _keep_aside(dir, files, rel) and SafeFile.remove(dir.path_join(rel)) == OK:
			files.erase(rel)
	return out


## Les « .tmp » d'une écriture coupée. Complet à côté d'un fichier abîmé ou absent
## (Windows efface l'ancien d'abord) : il prend sa place. Coupé et seul : ce fichier
## n'avait encore jamais été écrit, sauf si une copie l'a ; mis de côté, sinon le jeu
## refuserait l'entrée à un joueur dont la toute première sauvegarde a été coupée. Rend
## les fichiers de cette dernière sorte à chercher dans les copies (pas un morceau de
## pays : il a pu revenir à l'origine depuis).
static func _take_tmps(dir: String, files: Dictionary) -> Array[String]:
	var cut: Array[String] = []
	for tmp: String in files.keys():
		var rel := tmp.trim_suffix(SafeFile.TMP)
		if rel == tmp or not is_known(rel) or (files.has(rel) and is_good(rel, files[rel])):
			continue
		if is_good(rel, files[tmp]):
			if _keep_aside(dir, files, rel) and SafeFile.take_tmp(dir.path_join(rel)) == OK:
				files[rel] = files[tmp]
				files.erase(tmp)
		elif not files.has(rel) and _keep_aside(dir, files, tmp, rel) and SafeFile.remove(dir.path_join(tmp)) == OK:
			files.erase(tmp)
			if not _is_chunk(rel) and rel != WorldSave.WORLD_FILE: # celui-là manque déjà, dit hurt
				cut.append(rel)
	return cut


## Garde le contenu de `rel` (s'il est là) en « .corrompu ». Faux si le disque refuse.
static func _keep_aside(dir: String, files: Dictionary, rel: String, as_rel := rel) -> bool:
	if not files.has(rel):
		return true
	if SafeFile.store(dir.path_join(as_rel + WorldSave.HURT), files[rel]) != OK:
		return false
	files[as_rel + WorldSave.HURT] = files[rel]
	return true
