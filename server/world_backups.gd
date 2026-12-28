class_name WorldBackups
extends RefCounted
## Copies de secours d'un monde : un .zip ordinaire par copie, dans copies/<dossier>/, à
## côté de saves/. Le dossier est noté dans le monde (LINK) : il suit un monde renommé ou
## mis à la corbeille. Une copie est entière ou n'existe pas : écrite à côté, relue,
## comparée, puis renommée.
##
## En partie, une copie se fait du reflet du monde (WorldSave.mirror), jamais du disque :
## elle est d'un seul instant, et ne gêne pas la partie. Quand la faire : WorldGuard.

const LINK := "copies.json"
## La fiche d'une copie, en tête de l'archive ; puis les fichiers du monde, sous INSIDE.
const MANIFEST := "copie.json"
const INSIDE := "monde/"
const EXTENSION := ".zip"
## Le nom du monde jeté et le jour (WorldShelf).
const TRASH_TAG := "corbeille.json"
## Ce qui n'appartient qu'à cet ordinateur, ou à personne : dans aucune copie ni double.
const OURS: Array[String] = [WorldHold.DIR, LINK, LINK + SafeFile.TMP, TRASH_TAG, TRASH_TAG + SafeFile.TMP]
const OUR_DIRS: Array[String] = [WorldSave.CHUNKS, WorldSave.PLAYERS]
const JUNK: Array[String] = [".DS_Store", "Thumbs.db", "desktop.ini"]
const FORMAT := 1
const ID_DIGITS := 6

## Pourquoi une copie a été faite : à l'ouverture ; avant de passer à une autre version du
## jeu ; en jouant ; avant un retour en arrière ; pour un monde repris par un autre jeu.
const OPENED := "ouverture"
const VERSION := "version"
const PLAYED := "partie"
const BEFORE_RETURN := "retour"
const CUT := "interrompue"
## Gardées tant que le joueur ne les efface pas : rien d'autre n'a ce qu'elles ont.
const FOREVER: Array[String] = [BEFORE_RETURN, CUT]


static func root() -> String:
	return WorldSave.saves_root.get_base_dir().path_join(WS.COPIES_FOLDER)


## Au-delà, un fichier inconnu reste hors des copies (les tests le raccourcissent).
static var file_max := WS.BACKUP_FILE_MAX


# --- Lire un monde ----------------------------------------------------------------------

## Tous les fichiers du monde `dir` (chemin -> octets), cachés et inconnus compris, sans
## OURS ni JUNK. null si un fichier du jeu ne s'ouvre pas : un autre programme le tient. Un
## lien se suit s'il mène à ce que le jeu lit (`chunks` posé sur un autre disque).
## `left_out` reçoit ce qui reste de côté : les autres liens, un fichier inconnu qui ne
## s'ouvre pas ou trop gros pour tenir en mémoire (file_max).
static func read_all(dir: String, left_out: Array = []) -> Variant:
	var out := {}
	var todo: Array[String] = [""]
	while not todo.is_empty():
		var rel: String = todo.pop_back()
		var d := DirAccess.open(dir.path_join(rel))
		if d == null:
			if rel.is_empty() or rel in OUR_DIRS:
				return null
			left_out.append(rel)
			continue
		d.include_hidden = true
		for name in d.get_directories():
			if rel.is_empty() and OURS.has(name):
				continue
			if not is_plain(name) or (d.is_link(name) and not rel.path_join(name) in OUR_DIRS):
				left_out.append(rel.path_join(name))
			else:
				todo.append(rel.path_join(name))
		for name in d.get_files():
			var file := rel.path_join(name)
			if JUNK.has(name) or OURS.has(file):
				continue
			var ours := WorldMend.is_known(file)
			var takes := ours or (is_plain(name) and not d.is_link(name) and FileAccess.get_size(dir.path_join(file)) <= file_max)
			var bytes: Variant = SafeFile.read(dir.path_join(file)) if takes else null
			if bytes != null:
				out[file] = bytes
			elif ours and FileAccess.file_exists(dir.path_join(file)):
				return null
			else:
				left_out.append(file)
	return out


## Vrai si `name` est un nom et non un chemin, et que ce système-ci l'accepte : sur un Mac
## ou Linux, « 12:30.txt » en est un.
static func is_plain(name: String) -> bool:
	return not name in ["", ".", ".."] and not name.contains("/") and not name.contains("\\") and (OS.get_name() != "Windows" or is_safe(name))


## Vrai si `name` peut être le nom d'un fichier sur les trois systèmes.
static func is_safe(name: String) -> bool:
	for c in name:
		if c.unicode_at(0) < 32 or c in ":\\/?*\"|<>":
			return false
	return not name.is_empty() and not name.ends_with(".") and not name.ends_with(" ")


## Vrai si le chemin `rel` d'une archive reste dans le dossier du monde, et peut s'écrire ici.
static func is_inside(rel: String) -> bool:
	return Array(rel.split("/")).all(is_plain)


## Empreinte de tout le contenu : chemins, tailles et octets, dans l'ordre des chemins.
static func print_of(files: Dictionary) -> String:
	var names := files.keys()
	names.sort()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	for name: String in names:
		var bytes: PackedByteArray = files[name]
		h.update(("%s\n%d\n" % [name, bytes.size()]).to_utf8_buffer())
		if not bytes.is_empty():
			h.update(bytes)
	return h.finish().hex_encode()


## La même sans la date de la dernière partie ni l'heure du monde, qui changent dès qu'on
## l'ouvre : un monde ouvert puis refermé ne fait pas une copie de plus.
static func sameness(files: Dictionary) -> String:
	var world := _world_of(files)
	if world.is_empty():
		return print_of(files)
	world.erase("last_played_at")
	world.erase("world_time")
	var slim := files.duplicate()
	slim[WorldSave.WORLD_FILE] = JSON.stringify(world, "", true, true).to_utf8_buffer()
	return print_of(slim)


static func _world_of(files: Dictionary) -> Dictionary:
	var data: Variant = SafeFile.parse(files[WorldSave.WORLD_FILE]) if files.has(WorldSave.WORLD_FILE) else null
	return data if data is Dictionary else {}


static func uid_of(files: Dictionary) -> String:
	return str(_world_of(files).get("uid", ""))


static func size_of(files: Dictionary) -> int:
	var n := 0
	for b: PackedByteArray in files.values():
		n += b.size()
	return n


# --- Une copie ------------------------------------------------------------------------------

## La fiche de `files`, faite pour `why` maintenant. `missing` : ce qui n'y est pas.
static func describe(files: Dictionary, world_name: String, why: String, missing: Array = []) -> Dictionary:
	var world := _world_of(files)
	var zone := int(Time.get_time_zone_from_system()["bias"])
	var now := int(Time.get_unix_time_from_system())
	return {"format": FORMAT, "monde": world_name, "raison": why,
		"quand": Time.get_datetime_string_from_unix_time(now), "jour_local": floori((now + zone * 60) / 86400.0),
		"jour": DayCycle.day_number(DayCycle.sanitize(world.get("world_time"))),
		"regles": world.get("rules"), "uid": str(world.get("uid", "")),
		"jeu": str(ProjectSettings.get_setting("application/config/version", "")), "sauvegarde": WS.SAVE_FORMAT_VERSION,
		"protocole": WS.PROTOCOL_VERSION, "relief": WS.WORLDGEN_VERSION,
		"nombre": files.size(), "octets": size_of(files), "empreinte": print_of(files), "pareil": sameness(files), "manque": missing}


## Écrit une copie. ERR_OUT_OF_MEMORY : il ne resterait pas `reserve` octets sur le disque.
static func pack(files: Dictionary, path: String, about: Dictionary, reserve := WS.BACKUP_SPACE_KEPT) -> Error:
	var d := DirAccess.open(path.get_base_dir())
	if d == null:
		return ERR_CANT_OPEN
	if d.get_space_left() < size_of(files) + reserve:
		return ERR_OUT_OF_MEMORY
	var all := {MANIFEST: JSON.stringify(about, "\t").to_utf8_buffer()}
	var names := files.keys()
	names.sort()
	for name: String in names:
		all[INSIDE + name] = files[name]
	var z := ZipFast.pack(all, [MANIFEST])
	# Défaite avant d'être écrite, puis relue du disque (SafeFile) : ce qui y est se relira.
	if not _open(z)["ok"]:
		return ERR_FILE_CORRUPT
	return SafeFile.store(path, z)


## Relit une copie en entier : {ok, about, files, left}. `left` : ce qu'elle contient et que
## ce système ne peut pas écrire (un « 12:30.txt » du Mac, sous Windows) ; il y reste.
static func check(path: String) -> Dictionary:
	var bytes: Variant = SafeFile.read(path)
	return _open(bytes if bytes != null else PackedByteArray())


static func _open(z: PackedByteArray) -> Dictionary:
	var out := {"ok": false, "about": {}, "files": {}, "left": []}
	var all: Variant = ZipFast.unpack(z)
	if all == null:
		return out
	for name: String in all:
		if name == MANIFEST:
			var about: Variant = SafeFile.parse(all[name])
			out["about"] = about if about is Dictionary else {}
		elif name.begins_with(INSIDE):
			out["files"][name.trim_prefix(INSIDE)] = all[name]
	out["ok"] = SaveData.int_of(out["about"].get("format")) == FORMAT and str(out["about"].get("empreinte")) == print_of(out["files"])
	for name: String in out["files"].keys():
		if not is_inside(name):
			out["files"].erase(name)
			out["left"].append(name)
	return out


## La fiche seule, sans défaire l'archive (elle est en tête, en clair) ; {} si le fichier
## n'est pas une copie écrite jusqu'au bout.
static func about(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
	if f == null or f.get_length() < ZipFast.END_SIZE + ZipFast.SEAL_SIZE:
		return {}
	var head := f.get_buffer(ZipFast.LOCAL_SIZE + MANIFEST.length())
	head.append_array(f.get_buffer(mini(head.decode_u32(ZipFast.PACKED_AT), f.get_length())))
	f.seek(f.get_length() - ZipFast.END_SIZE - ZipFast.SEAL_SIZE)
	if not ZipFast.has_end(f.get_buffer(ZipFast.END_SIZE + ZipFast.SEAL_SIZE)):
		return {}
	var data: Variant = SafeFile.parse(ZipFast.first_file(head, MANIFEST))
	return data if data is Dictionary else {}


# --- Les copies d'un monde ---------------------------------------------------------------------

## Copies du dossier `folder`, la plus récente d'abord : {id (nom du fichier), n, why,
## about, state}. `state` : OK, ERR_FILE_CORRUPT (ne se lit pas), ERR_UNAVAILABLE (d'une
## version plus récente du jeu). L'ordre est celui des numéros, jamais celui de l'heure,
## qui peut reculer.
static func entries(folder: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if folder.is_empty():
		return out
	var dir := root().path_join(folder)
	for f in SafeFile.files(dir):
		var parts := f.trim_suffix(EXTENSION).split("_")
		if not f.ends_with(EXTENSION) or parts.size() < 3 or not parts[0].is_valid_int():
			continue
		var card := about(dir.path_join(f))
		var state := ERR_FILE_CORRUPT if card.is_empty() else (OK if SaveData.int_of(card.get("format")) == FORMAT else ERR_UNAVAILABLE)
		out.append({"id": f, "n": parts[0].to_int(), "why": str(card.get("raison", parts[2])), "about": card, "state": state})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["n"] > b["n"] if a["n"] != b["n"] else a["id"] > b["id"])
	return out


## Fait une copie de `files` dans `folder` pour `why`, sauf si rien n'a changé depuis : la
## dernière copie (pour une FOREVER, une des FOREVER) est déjà la même et se relit. Rend
## {err, id, made}. Les copies en trop s'effacent ensuite, jamais avant, et jamais pour une
## FOREVER : un retour en arrière tient peut-être celle qui partirait.
static func keep(folder: String, files: Dictionary, world_name: String, why: String, missing: Array = [],
		reserve := WS.BACKUP_SPACE_KEPT) -> Dictionary:
	var dir := root().path_join(folder)
	var err := SafeFile.make_dir(dir) if not folder.is_empty() else ERR_FILE_CANT_WRITE
	if err != OK:
		return {"err": err, "id": "", "made": false}
	var about := describe(files, world_name, why, missing)
	var all := entries(folder)
	var readable := all.filter(func(e: Dictionary) -> bool: return e["state"] == OK)
	var same: Array = readable.slice(0, 1) if why in [OPENED, PLAYED] else []
	if FOREVER.has(why):
		same = readable.filter(func(e: Dictionary) -> bool: return FOREVER.has(e["why"]))
	for e: Dictionary in same:
		if e["about"].get("pareil") == about["pareil"] and check(dir.path_join(e["id"]))["ok"]:
			return {"err": OK, "id": e["id"], "made": false}
	_sweep(dir)
	var n := 1
	for f in SafeFile.files(dir):
		n = maxi(n, f.get_slice("_", 0).to_int() + 1)
	var id := "%s_%s_%s_%s%s" % [str(n).pad_zeros(ID_DIGITS),
		Time.get_datetime_string_from_system().replace(":", "-"), why, random_tag(2), EXTENSION]
	err = pack(files, dir.path_join(id), about, reserve)
	if err != OK:
		return {"err": err, "id": "", "made": false}
	if not FOREVER.has(why):
		_rotate(folder)
	return {"err": OK, "id": id, "made": true}


static func _rotate(folder: String) -> void:
	var known := entries(folder).filter(func(e: Dictionary) -> bool: return e["state"] == OK)
	var stay := kept(known.map(func(e: Dictionary) -> Dictionary:
		return {"n": e["n"], "day": SaveData.int_of(e["about"].get("jour_local")), "why": e["why"]}))
	for e: Dictionary in known:
		if not stay.has(e["n"]):
			SafeFile.remove(root().path_join(folder).path_join(e["id"]))


## Numéros des copies à garder parmi `all` ([{n, day, why}], day : jour de l'ordinateur) :
## les dernières ; la première de chacun des derniers jours et des dernières semaines où
## l'on a joué ; les dernières d'avant une nouvelle version. Se compte en jours joués et
## par numéro, jamais « il y a tant de jours » : ni une longue absence, ni une horloge qui
## recule n'en efface une. Une raison inconnue reste.
static func kept(all: Array) -> Array[int]:
	var sorted := all.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["n"] > b["n"])
	var out := {}
	var plain: Array = sorted.filter(func(c: Dictionary) -> bool: return c["why"] in [OPENED, PLAYED, VERSION])
	for c: Dictionary in sorted.filter(func(c: Dictionary) -> bool: return not plain.has(c)) + plain.slice(0, WS.BACKUP_RECENT) \
			+ plain.filter(func(c: Dictionary) -> bool: return c["why"] == VERSION).slice(0, WS.BACKUP_VERSIONS):
		out[c["n"]] = true
	for rule: Array in [[1, WS.BACKUP_DAYS], [7, WS.BACKUP_WEEKS]]:
		var first := {}
		for c: Dictionary in plain:
			var label := floori(float(c["day"]) / rule[0])
			if first.has(label) or first.size() < rule[1]:
				first[label] = c["n"] # de la plus récente à la plus ancienne : reste la première du jour
		for n: int in first.values():
			out[n] = true
	var numbers: Array[int] = []
	numbers.assign(out.keys())
	numbers.sort()
	return numbers


## Restes d'une copie coupée. Un autre jeu écrit peut-être la sienne : on attend une heure.
static func _sweep(dir: String) -> void:
	for f in SafeFile.files(dir):
		if f.ends_with(EXTENSION + SafeFile.TMP) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(dir.path_join(f)) > WS.BACKUP_TMP_AGE:
			SafeFile.remove(dir.path_join(f))


## Signes au hasard (`bytes` × 2) : un nom de dossier ou de copie ne sert qu'une fois.
static func random_tag(bytes: int) -> String:
	return Crypto.new().generate_random_bytes(bytes).hex_encode()


## Vrai si ce jeu n'a encore rien copié ici : pas de copie, ou la dernière vient d'un format,
## d'un protocole ou d'un relief plus ancien.
static func is_first_of_version(folder: String) -> bool:
	for e in entries(folder):
		if e["state"] == OK:
			var a: Dictionary = e["about"]
			return SaveData.int_of(a.get("sauvegarde")) < WS.SAVE_FORMAT_VERSION or SaveData.int_of(a.get("protocole")) < WS.PROTOCOL_VERSION \
				or SaveData.int_of(a.get("relief")) < WS.WORLDGEN_VERSION
	return true


## Pourquoi copier le monde avant d'y toucher (VERSION, OPENED), et s'il faut attendre que ce
## soit fait : [raison, attendre]. `bare` : il n'avait pas de lien (LINK), il vient d'un jeu
## qui ne faisait pas de copies. La première d'un double s'attend aussi, mais elle ne se dit
## pas « d'avant la mise à jour ». WorldGuard, à l'ouverture, et WorldShelf.set_options.
static func reason_for_opening(folder: String, bare: bool) -> Array:
	var first := is_first_of_version(folder)
	var updated := first and (bare or entries(folder).any(func(e: Dictionary) -> bool: return e["state"] == OK))
	return [VERSION if updated else OPENED, first]


# --- À qui sont les copies -----------------------------------------------------------------------

## Dossier de copies que désigne le monde `dir`, "" sans lien lisible.
static func folder_of(dir: String) -> String:
	var said: Variant = SafeFile.read_json(dir.path_join(LINK), true).get("dossier")
	return said if said is String and is_plain(said) else ""


## Dossiers que désignent les mondes, rangés ou jetés, autres que `but` : {dossier ->
## chemin du monde}. `unsure` reçoit ceux dont le lien ne se lit pas : on ne sait pas.
static func designated(but := "", unsure: Array = []) -> Dictionary:
	var out := {}
	for shelf: String in [WorldSave.saves_root, WorldShelf.trash()]:
		for w in SafeFile.dirs(shelf):
			var dir := shelf.path_join(w)
			if dir == but:
				continue
			var folder := folder_of(dir)
			if not folder.is_empty():
				out[folder] = dir
			elif FileAccess.file_exists(dir.path_join(LINK)):
				unsure.append(dir)
	return out


## Vrai si les copies `folder` sont peut-être à l'un des mondes `unsure` (designated) : elles
## portent son identifiant, ou l'on ne sait pas lire celui des uns ou des autres.
static func is_in_doubt(folder: String, unsure: Array) -> bool:
	if unsure.is_empty():
		return false
	var uids := entries(folder).map(func(e: Dictionary) -> String: return str(e["about"].get("uid", "")) if e["state"] == OK else "")
	return uids.is_empty() or uids.has("") or unsure.any(func(dir: String) -> bool:
		var uid := str(SafeFile.read_json(dir.path_join(WorldSave.WORLD_FILE), true).get("uid", ""))
		return uid.is_empty() or uids.has(uid))


## Le dossier de copies du monde `dir` : celui de son lien ; sans lien, celui qui l'attend
## encore. "" sans l'un ni l'autre. `files` : le contenu du monde, lu ici s'il le faut.
static func known_folder(dir: String, files: Variant = null) -> String:
	var linked := folder_of(dir)
	return linked if not linked.is_empty() else _lost(dir, files)


## Le même, pour y écrire, le monde étant tenu : noté dans le monde, et à lui seul. Un
## neuf s'il n'en avait pas, ou, avec les mêmes copies, si un autre monde le désigne aussi
## (double fait à la main). "" si le disque refuse.
static func own_folder(dir: String, files: Variant = null) -> String:
	var linked := folder_of(dir)
	if not linked.is_empty() and not designated(dir).has(linked):
		return linked
	var folder := _lost(dir, files) if linked.is_empty() else ""
	if folder.is_empty():
		folder = WorldShelf.once(dir.get_file())
		if not linked.is_empty() and not _copy_folder(linked, folder):
			return ""
	return folder if link(dir, folder) == OK else ""


## Note dans le monde `dir` que ses copies sont dans `folder`.
static func link(dir: String, folder: String) -> Error:
	return SafeFile.store_json(dir.path_join(LINK), {"format": FORMAT, "dossier": folder})


## Le dossier de copies de ce monde que plus aucun monde ne désigne, le plus récent. Son nom
## ne suffit pas, un autre monde a pu le porter : c'est l'identifiant qui le dit, ou, s'il ne
## se lit plus (`world.json` abîmé lui aussi), le reste du monde (_is_another).
static func _lost(dir: String, files: Variant) -> String:
	var best := ""
	var when := ""
	var others := {}
	for folder in SafeFile.dirs(root()):
		var known := entries(folder).filter(func(e: Dictionary) -> bool: return e["state"] == OK)
		if known.is_empty() or folder.ends_with(SafeFile.TMP) \
				or not dir.get_file() in [WorldShelf.stem_of(folder), str(known[0]["about"].get("monde"))]:
			continue
		if others.is_empty():
			others = designated(dir)
			files = files if files != null else read_all(dir)
		var a: Dictionary = known[0]["about"]
		if files == null or others.has(folder) or str(a.get("quand")) <= when:
			continue
		var uid := uid_of(files)
		if str(a.get("uid", "")) == uid if not uid.is_empty() else not _is_another(files, check(root().path_join(folder).path_join(known[0]["id"]))["files"]):
			best = folder
			when = str(a.get("quand"))
	return best


## Vrai si le monde `files`, dont l'identifiant ne se lit pas, n'est pas celui de la copie
## `copy` : la graine est autre, le même joueur y a une autre preuve (elle est propre au
## monde), ou aucun de ses morceaux de pays n'y est. Rien ne se lit plus : on ne sait pas, et
## il n'y a rien à perdre.
static func _is_another(files: Dictionary, copy: Dictionary) -> bool:
	var mine := _world_of(files)
	var theirs := _world_of(copy)
	if not mine.is_empty() and not theirs.is_empty() and str(mine.get("seed")) != str(theirs.get("seed")):
		return true
	var land := 0
	var same := 0
	for rel: String in files:
		if not WorldMend.is_known(rel) or not WorldMend.is_good(rel, files[rel]):
			continue
		if rel.begins_with(WorldSave.PLAYERS + "/") and copy.has(rel) and WorldMend.is_good(rel, copy[rel]):
			return str(SafeFile.parse(files[rel]).get("proof")) != str(SafeFile.parse(copy[rel]).get("proof"))
		if rel.begins_with(WorldSave.CHUNKS + "/"):
			land += 1
			same += int(copy.get(rel) == files[rel])
	return land > 0 and same == 0


static func _copy_folder(from: String, to: String) -> bool:
	var there := root().path_join(from)
	var half := root().path_join(to + SafeFile.TMP) # invisible tant qu'il n'est pas entier
	if SafeFile.make_dir(half) != OK:
		return false
	for f in SafeFile.files(there):
		if f.ends_with(EXTENSION):
			var bytes: Variant = SafeFile.read(there.path_join(f))
			if bytes == null or SafeFile.write_new(half.path_join(f), bytes) != OK or SafeFile.read(half.path_join(f)) != bytes:
				SafeFile.erase_tree(half)
				return false
	return SafeFile.move_dir(half, root().path_join(to)) == OK
