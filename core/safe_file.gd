class_name SafeFile
extends RefCounted
## Les gestes sur les fichiers du joueur (mondes, copies, profil, jeton). Tout ce qui
## s'écrit, se déplace ou s'efface passe par ici.
##
## Un fichier s'écrit dans un « .tmp », relu et comparé, puis renommé : une coupure
## laisse l'ancien ou le nouveau, jamais un fichier coupé. Sur un disque plein, ni
## store_buffer ni get_error ne disent rien d'un petit fichier (il attend dans la
## mémoire du système jusqu'à close, qui se tait) : seule la relecture le voit.

const TMP := ".tmp"
## Un fichier de ce nom, dans un dossier qu'on efface, part en dernier : il dit ce que
## les autres étaient (WorldShelf).
const NOTE := "note.json"

## Essais et tests : appelé avant chaque geste avec ce qu'il est (« poser »…) et son
## chemin. Une erreur rendue, et le geste ne se fait pas : disque qui refuse ou, si plus
## aucun ne se fait ensuite, jeu coupé là.
static var probe := Callable()
## Tests : appelé avec son chemin juste après chaque écriture, pour en abîmer le fichier
## comme le fait un disque plein, sans rien dire.
static var written := Callable()
## Attente entre deux essais (ms) : les tests n'attendent pas.
static var retry_scale := 1.0


static func _ask(what: String, path: String) -> Error:
	return probe.call(what, path) if probe.is_valid() else OK


static func pause(ms: int) -> void:
	OS.delay_msec(roundi(ms * retry_scale))


# --- Fichiers ---------------------------------------------------------------------------

## Écrit `path` d'un coup. Un échec laisse l'ancien fichier entier ; si c'est le dernier
## geste (renommer) qui a échoué, le « .tmp » reste, complet : sous Windows, l'ancien est
## effacé juste avant, et ce « .tmp » est alors le seul bon. `patient` faux : un seul
## essai, quand un autre fichier vient déjà d'attendre pour rien. `still` : redemandé juste
## avant de poser ; faux, l'ancien reste (un jeu figé, qui se réveille, a perdu son monde).
static func store(path: String, bytes: PackedByteArray, patient := true, still := Callable()) -> Error:
	var tmp := path + TMP
	if FileAccess.file_exists(tmp) and not FileAccess.file_exists(path):
		var kept := take_tmp(path, patient)
		if kept != OK:
			return kept
	var err := _ask("ecrire", tmp)
	if err != OK:
		return err
	err = _write(tmp, bytes)
	if err != OK or read(tmp, patient) != bytes:
		remove(tmp)
		return err if err != OK else ERR_FILE_CANT_WRITE
	if still.is_valid() and not still.call():
		remove(tmp)
		return ERR_LOCKED
	return take_tmp(path, patient)


static func store_json(path: String, data: Dictionary) -> Error:
	return store(path, JSON.stringify(data, "\t").to_utf8_buffer())


## Écrit un fichier d'un dossier que personne ne lit encore : le dossier entier est relu
## avant de servir.
static func write_new(path: String, bytes: PackedByteArray) -> Error:
	var err := _ask("copier", path)
	return err if err != OK else _write(path, bytes)


static func _write(path: String, bytes: PackedByteArray) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var ok := bytes.is_empty() or f.store_buffer(bytes)
	f.close()
	if written.is_valid():
		written.call(path)
	return OK if ok else ERR_FILE_CANT_WRITE


## Le « .tmp » de `path`, complet, prend sa place.
static func take_tmp(path: String, patient := true) -> Error:
	var err := FAILED
	for i in WS.FILE_TRIES if patient else 1:
		if i > 0:
			pause(WS.FILE_RETRY_MS)
		err = _ask("poser", path)
		if err == OK:
			err = DirAccess.rename_absolute(path + TMP, path)
		if err == OK:
			return OK
	return err


## Contenu de `path` (PackedByteArray), ou null : absent, ou tenu par un autre programme
## (Windows : antivirus, synchronisation) malgré une seconde d'attente (`patient`).
static func read(path: String, patient := true) -> Variant:
	for i in WS.FILE_TRIES if patient else 1:
		if not FileAccess.file_exists(path):
			return null
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var size := f.get_length()
			var bytes := f.get_buffer(size)
			f.close()
			if bytes.size() == size:
				return bytes
		if patient:
			pause(WS.DIR_RETRY_MS)
	return null


## Dictionnaire JSON de `path`, {} s'il manque ou ne se lit pas. `or_tmp` : à défaut, son
## « .tmp ».
static func read_json(path: String, or_tmp := false) -> Dictionary:
	for p: String in [path, path + TMP] if or_tmp else [path]:
		var bytes: Variant = read(p)
		var data: Variant = parse(bytes) if bytes != null else null
		if data is Dictionary:
			return data
	return {}


## Le JSON de `bytes`, ou null, sans erreur affichée. Des zéros (ce que laisse souvent
## une coupure de courant) n'en sont pas : Godot se plaindrait de chacun.
static func parse(bytes: PackedByteArray) -> Variant:
	if bytes.has(0):
		return null
	var json := JSON.new()
	return json.data if json.parse(bytes.get_string_from_utf8()) == OK else null


static func remove(path: String) -> Error:
	var err := _ask("effacer", path)
	return err if err != OK else DirAccess.remove_absolute(path)


## Empreinte d'un contenu.
static func print_of(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		h.update(bytes)
	return h.finish().hex_encode()


# --- Dossiers ---------------------------------------------------------------------------

static func make_dir(path: String) -> Error:
	if DirAccess.dir_exists_absolute(path):
		return OK
	var err := _ask("creer", path)
	return err if err != OK else DirAccess.make_dir_recursive_absolute(path)


## Crée `path`, qui ne doit pas exister : ERR_ALREADY_EXISTS sinon. De deux jeux qui le
## demandent, un seul l'obtient, sur les trois systèmes.
static func claim_dir(path: String) -> Error:
	var err := _ask("creer", path)
	return err if err != OK else DirAccess.make_dir_absolute(path)


## Sous-dossiers de `path`, cachés compris (`.verrou` : sous Unix, get_directories_at les
## tait).
static func dirs(path: String) -> PackedStringArray:
	var d := DirAccess.open(path) if DirAccess.dir_exists_absolute(path) else null
	if d == null:
		return PackedStringArray()
	d.include_hidden = true
	return d.get_directories()


## Fichiers de `path`, cachés compris.
static func files(path: String) -> PackedStringArray:
	var d := DirAccess.open(path) if DirAccess.dir_exists_absolute(path) else null
	if d == null:
		return PackedStringArray()
	d.include_hidden = true
	return d.get_files()


## Donne au dossier `from` la place `to`, en un seul geste. Jamais par-dessus un autre :
## sous Unix, renommer sur un dossier vide réussirait. Changer la casse ou les accents
## du nom est permis là où le disque ne les distingue pas (c'est le même dossier).
static func move_dir(from: String, to: String) -> Error:
	if not DirAccess.dir_exists_absolute(from):
		return ERR_FILE_NOT_FOUND
	if DirAccess.dir_exists_absolute(to) or FileAccess.file_exists(to):
		if from == to or from.get_base_dir() != to.get_base_dir() or dirs(to.get_base_dir()).has(to.get_file()):
			return ERR_ALREADY_EXISTS
	for i in WS.FILE_TRIES:
		if i > 0:
			pause(WS.DIR_RETRY_MS)
		if _ask("renommer", from) == OK and DirAccess.rename_absolute(from, to) == OK:
			return OK
	return ERR_BUSY


## Efface un dossier et tout ce qu'il contient. Un lien est retiré sans être suivi : ce
## qu'il désigne n'est pas à nous.
static func erase_tree(dir: String) -> Error:
	if not DirAccess.dir_exists_absolute(dir):
		return OK
	var d := DirAccess.open(dir)
	if d == null:
		return ERR_CANT_OPEN
	d.include_hidden = true
	for sub in d.get_directories():
		var err := remove(dir.path_join(sub)) if d.is_link(sub) else erase_tree(dir.path_join(sub))
		if err != OK:
			return err
	var names := Array(d.get_files())
	if names.has(NOTE):
		names.erase(NOTE)
		names.append(NOTE)
	for f: String in names:
		var err := remove(dir.path_join(f))
		if err != OK:
			return err
	return remove(dir)
