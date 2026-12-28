class_name WorldShelf
extends RefCounted
## Les mondes rangés : la liste, les renommer, les dupliquer, revenir à une copie, les
## jeter et les récupérer. Pour le menu ; un monde ouvert (WorldHold) ne bouge pas.
##
## À côté de saves/ : copies/ (WorldBackups), corbeille/ (les mondes jetés, tels quels) et
## chantier/ (ce qui demande plusieurs gestes). Renommer, jeter, récupérer, effacer de la
## corbeille sont UN seul renommage : rien à réparer, et rien à écrire, même quand le disque
## est plein. Dupliquer et revenir en arrière se préparent dans un dossier du chantier, avec
## une note qui dit quoi, et finissent par settle : la même fonction que la réparation du
## lancement suivant (repair), si le jeu est coupé en route.
##
## Le monde d'avant (« ancien ») ne s'efface jamais directement. Un système garde ce qu'on
## écrit en mémoire jusqu'à une minute : après une coupure de courant, les renommages sont
## faits et les fichiers neufs sont vides. L'ancien attend donc au chantier
## (WS.BACKUP_TMP_AGE) ; au lancement suivant, si le monde qui a pris sa place n'est pas
## arrivé jusqu'au disque, il la reprend. Sinon il s'efface, une fois relue une copie qui le
## contient en entier, ou va à la corbeille.
##
## Une fonction dure parfois des secondes (gros monde, fichier tenu par un autre
## programme) : l'appeler dans un fil. Elles rendent une raison, jamais une phrase.

## Prêt (une copie le réparera à l'ouverture, si `mend`) ; ouvert par un autre jeu ; ne
## s'ouvre plus, et sans copie.
enum State { READY, OPEN_ELSEWHERE, UNREADABLE }
## Pourquoi un geste ne s'est pas fait. LATER : ni fait ni défait, le jeu finira
## (repair) ; pour toutes les autres, rien n'a changé. Des options seulement : NOT_READ, le
## monde est à réparer d'abord ; NO_STONES, il n'a pas de pierres de chemin ; NEWER, ce jeu
## ne sait pas lire ce qui y est.
enum Why { NONE, OPEN_ELSEWHERE, SILENT, ELSEWHERE, DISK_FULL, IN_USE, GONE, LATER, OTHER, NOT_READ, NO_STONES, NEWER }

const FORMAT := 1
## Au chantier : un travail, travail~<numéro>~… ; un monde ou un dossier de copies qui n'a
## plus qu'à disparaître, efface~….
const JOB := "travail"
const DOOMED := "efface"
## Ce que dit la note d'un travail (`quoi`).
const DOUBLE := "double"
const GO_BACK := "retour"
## Dossiers d'un travail : le monde qui s'écrit ; entier et vérifié ; celui d'avant ; celui
## qui n'est pas arrivé jusqu'au disque.
const DRAFT := "extrait"
const WHOLE := "monde"
const OLD := "ancien"
const FAILED_ONE := "abime"
## Ce qu'un retour en arrière doit encore savoir quand une coupure de courant a vidé sa note :
## c'est le nom d'un dossier vide qui le dit (_say, _said), noté sur le disque tout de suite,
## comme les renommages. Le monde ; la copie qu'on y a remise ; on y a joué depuis.
const NAMED := "nom"
const CHOSEN := "copie"
const LIVED_IN := "joue"
## Un nom qu'on ne sait plus.
const NAMELESS := "Monde"
## Dans la corbeille, un monde dont il ne reste que les copies : ce mot et leur dossier.
const COPIES_ONLY := "copies:"
const RESERVED: Array[String] = ["CON", "PRN", "AUX", "NUL"]

## Les retours en arrière qui attendent et n'ont plus à être regardés avant leur heure : ceux
## de ce jeu, et ceux qu'il a trouvés en bon état. Une coupure de courant l'aurait arrêté.
static var _landed := {}


# --- Où ------------------------------------------------------------------------------------

static func beside(folder: String) -> String:
	return WorldSave.saves_root.get_base_dir().path_join(folder)


static func trash() -> String:
	return beside(WS.TRASH_FOLDER)


static func yard() -> String:
	return beside(WS.YARD_FOLDER)


## Un nom de dossier qui n'a jamais servi et ne resservira jamais : une note oubliée ne
## peut pas désigner autre chose que ce qu'elle désignait.
static func once(name: String) -> String:
	return "%s~%s" % [name, WorldBackups.random_tag(4)]


## Le nom d'avant once.
static func stem_of(folder: String) -> String:
	return folder.rsplit("~", true, 1)[0]


static func _worlds_in(shelf: String) -> PackedStringArray:
	return DirAccess.get_directories_at(shelf) if DirAccess.dir_exists_absolute(shelf) else PackedStringArray()


static func _names() -> Array:
	return Array(_worlds_in(WorldSave.saves_root)).filter(func(n: String) -> bool: return not n.begins_with(WS.TOOL_WORLD_PREFIX))


## Vrai si le dossier `dir` n'est pas là, ou n'a rien d'un monde : sa création a été coupée
## avant que `world.json` y soit, ou une coupure de courant a vidé tout ce qu'on venait d'y
## écrire (un double tout neuf), et aucune copie ne le referait.
static func is_shell(dir: String) -> bool:
	if not DirAccess.dir_exists_absolute(dir):
		return true
	var world: Variant = SafeFile.read(dir.path_join(WorldSave.WORLD_FILE), false)
	if world != null and not _is_blank(world):
		return false
	var left := []
	var files: Variant = WorldBackups.read_all(dir, left)
	if files == null or not left.is_empty():
		return false
	var started: String = WorldSave.WORLD_FILE + SafeFile.TMP
	if files.has(started) and not WorldMend.is_good(WorldSave.WORLD_FILE, files[started]):
		files.erase(started)
	return files.values().all(_is_blank) and (files.is_empty() or _best(WorldBackups.known_folder(dir, files)).is_empty())


## Vide ou rien que des zéros : ce que laisse une coupure de courant.
static func _is_blank(bytes: PackedByteArray) -> bool:
	return bytes.count(0) == bytes.size()


# --- Les noms --------------------------------------------------------------------------------

## Le nom qu'aura un monde neuf ou renommé, tiré de ce qui est tapé : un dossier permis
## sur les trois systèmes. "" s'il n'en reste rien. Jamais appliqué à un monde qui existe.
static func clean_name(text: String) -> String:
	var s := ""
	for c in text:
		s += c if c.unicode_at(0) == 0x20 or WorldBackups.is_safe(c + "x") else " "
	s = " ".join(s.split(" ", false)).left(WS.WORLD_NAME_MAX)
	while not s.is_empty() and s[0] in "._ ":
		s = s.substr(1)
	while not s.is_empty() and s[-1] in ". ":
		s = s.left(-1)
	var stem := s.get_slice(".", 0).strip_edges().to_upper()
	if stem in RESERVED or (stem.length() == 4 and stem.left(3) in ["COM", "LPT"] and stem[3] in "0123456789¹²³"):
		s = "%s %s" % [NAMELESS, s]
	return s


## Deux noms qu'un Mac ou Windows prendrait pour le même dossier, ou que l'on confondrait.
static func same_name(a: String, b: String) -> bool:
	return _plain(a) == _plain(b)


static func _plain(s: String) -> String:
	return TextServerManager.get_primary_interface().strip_diacritics(s.to_lower())


## Le monde rangé (autre que `but`) qui porte déjà ce nom, "" s'il n'y en a pas.
static func taken_by(name: String, but := "") -> String:
	for w in _worlds_in(WorldSave.saves_root):
		if w != but and same_name(w, name):
			return w
	return ""


## `wanted`, ou « X 2 », « X 3 »… s'il est pris (et « X 3 » pour « X 2 »).
static func free_name(wanted: String) -> String:
	var n := wanted
	var stem := wanted
	var i := 2
	var end := wanted.get_slice(" ", wanted.get_slice_count(" ") - 1)
	if end != wanted and end.length() <= 2 and end.is_valid_int() and end.to_int() > 1:
		stem = wanted.trim_suffix(" " + end)
		i = end.to_int() + 1
	while not taken_by(n).is_empty():
		n = "%s %d" % [stem if stem.length() + 1 + str(i).length() <= WS.WORLD_NAME_MAX
			else stem.left(WS.WORLD_NAME_MAX - 1 - str(i).length()).strip_edges(), i]
		i += 1
	return n


# --- La liste ---------------------------------------------------------------------------------

## Les mondes, le dernier joué d'abord : {name, state, played_at (temps universel), rules
## (leur nom), summary (ce qu'elles disent), day, had_guests, mend}. `mend` : `world.json` ne se lit plus, une copie le
## remplacera à l'ouverture ; la ligne dit ce que sait cette copie. Tout dossier qui n'est
## pas vide y est : rien ne disparaît sans qu'on l'ait jeté.
static func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w: String in _names():
		var e := entry(w)
		if not e.is_empty():
			out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["played_at"] > b["played_at"] if a["played_at"] != b["played_at"] else a["name"] < b["name"])
	return out


## La ligne d'un seul monde ; {} s'il n'est pas là.
static func entry(w: String) -> Dictionary:
	var dir := WorldSave.world_dir(w)
	if w.is_empty() or not DirAccess.dir_exists_absolute(dir) or is_shell(dir):
		return {}
	var world := SafeFile.read_json(dir.path_join(WorldSave.WORLD_FILE), true)
	if not world.is_empty():
		return _line(w, State.READY, world.get("last_played_at"), world.get("rules"),
			DayCycle.day_number(DayCycle.sanitize(world.get("world_time"))), SaveData.is_true(world.get("had_guests")), false)
	var copy := _best(WorldBackups.known_folder(dir))
	if copy.is_empty():
		return _line(w, State.UNREADABLE, "", null, 1, false, false)
	var a: Dictionary = copy["about"]
	return _line(w, State.READY, a.get("quand"), a.get("regles"), SaveData.int_of(a.get("jour"), 1), false, true)


static func _line(name: String, state: State, played_at: Variant, rules: Variant, day: int, had_guests: bool, to_mend: bool) -> Dictionary:
	var r := WorldRules.from_dict(rules, false)
	return {"name": name, "state": state, "played_at": str(played_at) if played_at is String else "",
		"rules": r.display_name(), "summary": r.summary(), "day": day, "had_guests": had_guests, "mend": to_mend}


## Où en est chaque monde, sans rien ouvrir : {nom -> State}, READY ou OPEN_ELSEWHERE. Un
## jeu qui ne répond pas compte ici comme ouvert ; le clic, lui, regarde de plus près.
static func states() -> Dictionary:
	var out := {}
	for w: String in _names():
		out[w] = State.OPEN_ELSEWHERE if is_open(w) else State.READY
	return out


## Vrai si un autre jeu tient ce monde, d'un regard rapide (voir states).
static func is_open(name: String) -> bool:
	return WorldHold.look(WorldSave.world_dir(name), WS.HOLD_LOOK_WAIT_MS) in [WorldHold.Found.OPEN_HERE, WorldHold.Found.SILENT]


## Les copies d'un monde, la dernière d'abord : {id, made_at (temps universel), day (celui
## du monde), why (WorldBackups), readable, newer}. `newer` : d'une version plus récente du
## jeu, qu'on ne sait pas lire ici.
static func copies(name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in WorldBackups.entries(WorldBackups.known_folder(WorldSave.world_dir(name))):
		out.append({"id": e["id"], "made_at": str(e["about"].get("quand", "")), "day": SaveData.int_of(e["about"].get("jour"), 1), "why": e["why"],
			"readable": e["state"] == OK, "newer": e["state"] == ERR_UNAVAILABLE})
	return out


## La corbeille, le dernier jeté d'abord : {id, name, thrown_at, rules, day, known,
## only_copies}. `known` : son `world.json` se lit, on sait ses règles et son jour.
## `only_copies` : le dossier du monde a disparu, il ne reste que ses copies (thrown_at :
## la dernière) ; en récupérer une refait le monde.
static func bin() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in _worlds_in(trash()):
		var dir := trash().path_join(id)
		var world := SafeFile.read_json(dir.path_join(WorldSave.WORLD_FILE), true)
		var when: Variant = SafeFile.read_json(dir.path_join(WorldBackups.TRASH_TAG), true).get("quand")
		out.append({"id": id, "name": _name_of(id), "thrown_at": when if when is String else "",
			"rules": WorldRules.from_dict(world.get("rules"), false).display_name(),
			"day": DayCycle.day_number(DayCycle.sanitize(world.get("world_time"))), "known": not world.is_empty(), "only_copies": false})
	for folder in _orphans():
		var a: Dictionary = _best(folder)["about"]
		out.append({"id": COPIES_ONLY + folder, "name": _copied_name(folder, a), "thrown_at": str(a.get("quand", "")),
			"rules": WorldRules.from_dict(a.get("regles"), false).display_name(), "day": SaveData.int_of(a.get("jour"), 1), "known": true, "only_copies": true})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["thrown_at"] > b["thrown_at"] if a["thrown_at"] != b["thrown_at"] else a["id"] < b["id"])
	return out


## Dossiers de copies que plus aucun monde ne désigne, au chantier non plus. Dans le doute
## (un lien qui ne se lit pas, un monde du même nom qui a perdu le sien) : pas celui-là.
static func _orphans() -> PackedStringArray:
	var out := PackedStringArray()
	var unsure := []
	var known := WorldBackups.designated("", unsure)
	for doomed in _doomed():
		known[WorldBackups.folder_of(yard().path_join(doomed))] = true
	for job in _jobs():
		for part: String in [DRAFT, WHOLE, OLD]:
			known[WorldBackups.folder_of(yard().path_join(job).path_join(part))] = true
	for folder in _worlds_in(WorldBackups.root()):
		if known.has(folder) or folder.ends_with(SafeFile.TMP) or WorldBackups.is_in_doubt(folder, unsure):
			continue
		var best := _best(folder)
		if not best.is_empty() and not [stem_of(folder), _copied_name(folder, best["about"])].any(_has_no_link):
			out.append(folder)
	return out


## La copie la plus récente de `folder` qui se lit, {} sans.
static func _best(folder: String) -> Dictionary:
	for e in WorldBackups.entries(folder):
		if e["state"] == OK:
			return e
	return {}


## Vrai si le monde `name` est là et ne dit plus où sont ses copies.
static func _has_no_link(name: String) -> bool:
	return DirAccess.dir_exists_absolute(WorldSave.world_dir(name)) and WorldBackups.folder_of(WorldSave.world_dir(name)).is_empty()


## Le nom du monde dont `about` est une copie : le sien ce jour-là (son dossier de copies
## garde le tout premier).
static func _copied_name(folder: String, about: Dictionary) -> String:
	var said: Variant = about.get("monde")
	return said if said is String and _is_folder(said) and not said.begins_with(WS.TOOL_WORLD_PREFIX) else stem_of(folder)


static func _name_of(id: String) -> String:
	var said: Variant = SafeFile.read_json(trash().path_join(id).path_join(WorldBackups.TRASH_TAG), true).get("nom")
	var name: String = said if said is String else stem_of(id)
	return name if _is_folder(name) and not name.begins_with(WS.TOOL_WORLD_PREFIX) else NAMELESS


## Vrai si `name` est le nom d'un dossier, et de lui seul.
static func _is_folder(name: String) -> bool:
	return not name.is_empty() and not name.contains("/") and not name.contains("\\") and not name in [".", ".."]


# --- Les options d'un monde ----------------------------------------------------------------------

## Ce que valent les options d'un monde, et ce qui empêche de changer chacune : {why, values
## (clé -> bool), refusals (clé -> Why)}. `why` : on ne peut rien en lire.
static func options(name: String) -> Dictionary:
	var world := _world_to_set(WorldSave.world_dir(name))
	var rules: Variant = (world["data"] as Dictionary).get("rules")
	var values := WorldRules.options_of(rules)
	var refusals := {}
	for key: String in values:
		refusals[key] = WorldRules.option_refusal({key: not values[key]}, rules)
	return {"why": world["why"], "values": values, "refusals": refusals}


## Change ces options (clé -> bool, voir WorldRules.OPTIONS) d'un monde que personne ne
## tient, toutes ou aucune. Rien d'autre n'est touché que « rules » de `world.json` : un seul
## fichier, un seul renommage. Rend ce que rend tout geste.
static func set_options(name: String, wanted: Dictionary) -> Dictionary:
	var dir := WorldSave.world_dir(name)
	if name.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return _done(ERR_FILE_NOT_FOUND, name)
	var hold := WorldHold.take(dir)
	if not hold.is_held():
		return _done(_refused(hold), name)
	var world := _world_to_set(dir)
	var data: Dictionary = world["data"]
	var why: Why = world["why"]
	if why == Why.NONE:
		why = WorldRules.option_refusal(wanted, data.get("rules"))
	var out := _done(OK, name)
	if why != Why.NONE:
		out = {"ok": false, "why": why, "name": name, "left": []}
	elif WorldRules.options_of(data.get("rules")).merged(wanted, true) != WorldRules.options_of(data.get("rules")):
		out = _done(_store_options(dir, name, data, wanted, hold), name)
	hold.release()
	return out


## Le `world.json` de `dir` tel qu'il est, s'il est entier : {why, data}.
static func _world_to_set(dir: String) -> Dictionary:
	var path := dir.path_join(WorldSave.WORLD_FILE)
	var bytes: Variant = SafeFile.read(path)
	if bytes == null and FileAccess.file_exists(path):
		return {"why": Why.IN_USE, "data": {}}
	if bytes == null or not WorldMend.is_good(WorldSave.WORLD_FILE, bytes):
		return {"why": Why.NOT_READ, "data": {}}
	var data: Dictionary = SafeFile.parse(bytes)
	var newer := SaveData.int_of(data.get("format_version"), WS.SAVE_FORMAT_LEGACY) > WS.SAVE_FORMAT_VERSION
	return {"why": Why.NEWER if newer else Why.NONE, "data": data}


static func _store_options(dir: String, name: String, data: Dictionary, wanted: Dictionary, hold: WorldHold) -> Error:
	# Un monde qui n'a encore aucune copie en a une avant qu'on y touche.
	if _best(WorldBackups.known_folder(dir)).is_empty():
		var err := _first_copy(dir, name)
		if err != OK:
			return err
	var now := data.duplicate(true)
	now["rules"] = WorldRules.with_options(wanted, data.get("rules"))
	var bytes := JSON.stringify(now, "\t", true, true).to_utf8_buffer()
	var again: Variant = SafeFile.parse(bytes)
	if again != now: # le reste ne se relirait pas pareil : on n'y touche pas
		return ERR_INVALID_DATA
	var path := dir.path_join(WorldSave.WORLD_FILE)
	var err := SafeFile.store(path, bytes, true, hold.is_mine)
	if err == OK:
		return OK
	if not FileAccess.file_exists(path):
		return ERR_SKIP # Windows, entre deux : le neuf attend à côté, et l'ouverture le posera
	SafeFile.remove(path + SafeFile.TMP) # refusé, c'est l'ancien qui vaut
	return ERR_ALREADY_IN_USE if err == ERR_LOCKED else err


static func _first_copy(dir: String, name: String) -> Error:
	var missing := []
	var files: Variant = WorldBackups.read_all(dir, missing)
	if files == null:
		return ERR_BUSY
	var bare := not FileAccess.file_exists(dir.path_join(WorldBackups.LINK))
	var folder := WorldBackups.own_folder(dir, files)
	if folder.is_empty():
		return ERR_FILE_CANT_WRITE
	var made := WorldBackups.keep(folder, files, name, WorldBackups.reason_for_opening(folder, bare)[0], missing, 0)
	if made["err"] != OK and bare:
		SafeFile.remove(dir.path_join(WorldBackups.LINK)) # comme on l'a trouvé
	return made["err"]


# --- Un seul renommage --------------------------------------------------------------------------

## Rend, comme tous les gestes : {ok, why, name (le nom du monde après), left}.
static func rename(name: String, wanted: String) -> Dictionary:
	var to := clean_name(wanted)
	if to.is_empty() or not taken_by(to, name).is_empty():
		return _done(ERR_ALREADY_EXISTS, name)
	var err := OK if to == name else _move(WorldSave.world_dir(name), WorldSave.world_dir(to))
	if err == OK and to != name:
		for job in _returns_of(name, WorldBackups.folder_of(WorldSave.world_dir(to))):
			SafeFile.move_dir(job.path_join(NAMED).path_join(name), job.path_join(NAMED).path_join(to))
	return _done(err, to if err == OK else name)


## Met le monde à la corbeille ; `id` : ce qu'il y est, pour take_back.
static func throw_away(name: String) -> Dictionary:
	var from := WorldSave.world_dir(name)
	var id := once(name)
	SafeFile.make_dir(yard()) # vider la corbeille n'aura plus rien à créer, même disque plein
	var err := _move(from, trash().path_join(id), func() -> Error: return _tag(from, name))
	if err != OK and FileAccess.file_exists(from.path_join(WorldBackups.TRASH_TAG)):
		SafeFile.remove(from.path_join(WorldBackups.TRASH_TAG))
	var out := _done(err, name)
	out["id"] = id
	return out


## Récupère le monde `id` de la corbeille, sous un nom libre.
static func take_back(id: String) -> Dictionary:
	if id.begins_with(COPIES_ONLY):
		return _rebuild(id.trim_prefix(COPIES_ONLY))
	var name := free_name(_name_of(id))
	var to := WorldSave.world_dir(name)
	var err := _move(trash().path_join(id), to)
	if err == OK:
		SafeFile.remove(to.path_join(WorldBackups.TRASH_TAG)) # oublié là, il est sans effet
	return _done(err, name)


## Déplace un monde que personne ne tient. `before` : un geste de plus, juste avant.
static func _move(from: String, to: String, before := Callable()) -> Error:
	if not DirAccess.dir_exists_absolute(from):
		return ERR_FILE_NOT_FOUND
	var hold := WorldHold.take(from)
	if not hold.is_held():
		return _refused(hold)
	var err: Error = before.call() if before.is_valid() else OK
	if err == OK:
		err = SafeFile.make_dir(to.get_base_dir())
	if err == OK:
		err = SafeFile.move_dir(from, to)
	if err == OK:
		hold.dir = to
	hold.release()
	return err


static func _tag(dir: String, name: String) -> Error:
	return SafeFile.store_json(dir.path_join(WorldBackups.TRASH_TAG),
		{"format": FORMAT, "nom": name, "quand": Time.get_datetime_string_from_system(true)})


# --- Le chantier ----------------------------------------------------------------------------------

## Un double du monde, sous un nom libre tiré de `wanted` (sans lui, de son nom). Il garde
## l'identifiant : ceux qui y jouent y retrouvent leur sac. Ses copies seront les siennes.
static func make_double(name: String, wanted := "") -> Dictionary:
	var called := [name]
	var left_out := []
	var err := _work(WorldSave.world_dir(name), func(_hold: WorldHold) -> Array:
		var files: Variant = WorldBackups.read_all(WorldSave.world_dir(name), left_out)
		if files == null:
			return [ERR_BUSY, ""]
		called[0] = free_name(clean_name(wanted) if not clean_name(wanted).is_empty() else name)
		return _raise(files, called[0], once(called[0])))
	return _done(err, called[0], left_out)


## Refait un monde de la dernière copie de `folder`, dont le monde a disparu.
static func _rebuild(folder: String) -> Dictionary:
	var called := [stem_of(folder)]
	var left_out := []
	var err := _work("", func(_hold: WorldHold) -> Array:
		if not _orphans().has(folder):
			return [ERR_FILE_NOT_FOUND, ""]
		for e in WorldBackups.entries(folder):
			var copy := WorldBackups.check(WorldBackups.root().path_join(folder).path_join(e["id"]))
			if copy["ok"]:
				called[0] = free_name(_copied_name(folder, copy["about"]))
				left_out.append_array(copy["left"])
				return _raise(copy["files"], called[0], folder)
		return [ERR_FILE_CORRUPT, ""])
	return _done(err, called[0], left_out)


## Écrit un monde entier dans le chantier, le relit, puis lui donne sa place. Rend [erreur,
## travail]. `folder` : ses copies ; un double en aura à lui, jamais celles d'un double
## d'avant, effacé à la main, qui avait le même nom et le même identifiant.
static func _raise(files: Dictionary, name: String, folder: String) -> Array:
	var job := _job({"quoi": DOUBLE})
	if job.is_empty():
		return [ERR_FILE_CANT_WRITE, ""]
	var err := _lay(files, job.path_join(DRAFT))
	if err == OK:
		err = WorldBackups.link(job.path_join(DRAFT), folder)
	if err == OK:
		err = SafeFile.move_dir(job.path_join(DRAFT), WorldSave.world_dir(name))
	return [err, job]


## Remet le monde comme il était dans la copie `id`. Ce qu'il est aujourd'hui devient une
## copie de plus ; si elle ne peut pas se faire, il va à la corbeille (`binned`).
static func go_back(name: String, id: String) -> Dictionary:
	var from := WorldSave.world_dir(name)
	var made := [""]
	var left_out := []
	var err := _work(from, func(hold: WorldHold) -> Array:
		var missing := []
		var today: Variant = WorldBackups.read_all(from, missing)
		if today == null and WorldBackups.folder_of(from).is_empty():
			return [ERR_BUSY, ""] # sans ses fichiers, on ne sait pas quelles copies sont les siennes
		var folder := WorldBackups.own_folder(from, today)
		if folder.is_empty():
			return [ERR_FILE_CANT_WRITE, ""]
		var copy := WorldBackups.check(WorldBackups.root().path_join(folder).path_join(id)) if _is_folder(id) else {"ok": false}
		if not copy["ok"]:
			return [ERR_FILE_CORRUPT, ""]
		left_out.append_array(copy["left"])
		if today != null: # sans elle, _is_kept dira non
			WorldBackups.keep(folder, today, name, WorldBackups.BEFORE_RETURN, missing, 0)
		var job := _job({"quoi": GO_BACK, "quand": int(Time.get_unix_time_from_system())})
		if job.is_empty():
			return [ERR_FILE_CANT_WRITE, ""]
		made[0] = job.get_file()
		var draft := job.path_join(DRAFT)
		var e := _say(job, NAMED, name)
		if e == OK:
			e = _say(job, CHOSEN, id)
		if e == OK:
			e = _lay(_as_played(copy["files"], today), draft)
		if e == OK:
			e = WorldBackups.link(draft, folder)
		if e == OK:
			e = hold.lend_to(draft) # à nous dès qu'il prend sa place
		if e == OK:
			e = SafeFile.move_dir(draft, job.path_join(WHOLE)) # tout y est, et rien ne le retient
		if e == OK:
			e = SafeFile.move_dir(from, job.path_join(OLD))
		return [e, job])
	var out := _done(err, name, left_out)
	out["binned"] = err == OK and not _landed.has(made[0])
	return out


## Les fichiers `copy` avec la date de la dernière partie de `today` : on y a joué ce
## jour-là, et le monde garde sa place dans la liste. Le reste de `world.json` à l'octet.
static func _as_played(copy: Dictionary, today: Variant) -> Dictionary:
	const KEY := "last_played_at"
	var now: Variant = SafeFile.parse(today[WorldSave.WORLD_FILE]) if today != null and today.has(WorldSave.WORLD_FILE) else null
	var world: Variant = SafeFile.parse(copy[WorldSave.WORLD_FILE]) if copy.has(WorldSave.WORLD_FILE) else null
	if not now is Dictionary or not world is Dictionary or WorldDates.seconds(str(now.get(KEY))) < 0:
		return copy
	var said := RegEx.create_from_string('("%s"\\s*:\\s*)"[^"\\\\]*"' % KEY)
	var bytes := said.sub((copy[WorldSave.WORLD_FILE] as PackedByteArray).get_string_from_utf8(), '$1"%s"' % now[KEY]).to_utf8_buffer()
	world[KEY] = now[KEY]
	if SafeFile.parse(bytes) != world: # rien d'autre ne doit changer
		return copy
	var out := copy.duplicate()
	out[WorldSave.WORLD_FILE] = bytes
	return out


## Efface pour de bon les mondes `ids` de la corbeille, un par un, avec leurs copies : ceux
## que le joueur a sous les yeux, jamais ce qui y est arrivé depuis. `left` : les noms de
## ceux qui y sont encore ; `why` : pourquoi, pour le premier.
static func empty_bin(ids: Array) -> Dictionary:
	var left := []
	var first := OK
	for e in bin():
		var err := _erase(e["id"]) if ids.has(e["id"]) else OK
		if not err in [OK, ERR_FILE_NOT_FOUND]: # récupéré à l'instant dans une autre fenêtre
			left.append(e["name"])
			first = err if first == OK else first
	return _done(first, left[0] if not left.is_empty() else "", left)


## Un seul renommage, vers le chantier : ensuite, le monde n'est plus nulle part où on le
## verrait. Pas de prise : de deux jeux, l'un l'efface, l'autre ne le trouve plus.
static func _erase(id: String) -> Error:
	var from := WorldBackups.root().path_join(id.trim_prefix(COPIES_ONLY)) if id.begins_with(COPIES_ONLY) else trash().path_join(id)
	var doomed := yard().path_join(once(DOOMED))
	var err := SafeFile.make_dir(yard())
	if err == OK:
		err = SafeFile.move_dir(from, doomed)
	if err == OK:
		_finish_erasing(doomed)
	return err


## Efface ce que `doomed` contient, et avec un monde ses copies, sauf si un autre les désigne
## (double fait à la main) ou si l'on ne sait pas. Personne ne les désigne, mais un geste
## n'est pas fini au chantier : cet autre monde y est peut-être, entre deux places ; on ne
## touche à rien. Ce qui résiste, ou attend, attend repair.
static func _finish_erasing(doomed: String) -> void:
	var folder := WorldBackups.folder_of(doomed)
	var alone := not folder.is_empty() and _is_alone(folder)
	if alone and _is_moving():
		return
	if alone and _is_alone(folder): # une autre fenêtre le remettait peut-être à sa place entre-temps
		var gone := [WorldBackups.root().path_join(folder)]
		for job in _jobs(): # et le monde d'avant un retour, qui attend encore
			if WorldBackups.folder_of(yard().path_join(job).path_join(OLD)) == folder:
				gone.append(yard().path_join(job).path_join(OLD))
		for dir: String in gone:
			var to := yard().path_join(once(DOOMED))
			if DirAccess.dir_exists_absolute(dir):
				if SafeFile.move_dir(dir, to) != OK:
					return # le monde garde son lien : on saura encore quelles copies effacer
				SafeFile.erase_tree(to)
	SafeFile.erase_tree(doomed)


## Vrai si aucun monde, rangé ou jeté, ne se sert des copies `folder`, et qu'on en est sûr.
static func _is_alone(folder: String) -> bool:
	var unsure := []
	return DirAccess.open(WorldSave.saves_root) != null and not WorldBackups.designated("", unsure).has(folder) and not WorldBackups.is_in_doubt(folder, unsure)


## Vrai si un geste du chantier n'est pas fini : un monde y attend peut-être sa place.
static func _is_moving() -> bool:
	return Array(_jobs()).any(func(job: String) -> bool:
		return [DRAFT, WHOLE, FAILED_ONE].any(func(part: String) -> bool: return DirAccess.dir_exists_absolute(yard().path_join(job).path_join(part))))


## Fait un travail du chantier, en tenant le chantier et le monde `dir` ("" : aucun).
## `body` (la prise du monde) rend [erreur, dossier du travail] ; settle le finit ou le
## défait.
static func _work(dir: String, body: Callable) -> Error:
	if not dir.is_empty() and not DirAccess.dir_exists_absolute(dir):
		return ERR_FILE_NOT_FOUND
	var site := _site()
	if not site.is_held():
		return _refused(site)
	var hold: WorldHold = null
	if not dir.is_empty():
		hold = WorldHold.take(dir)
		if not hold.is_held():
			site.release()
			return _refused(hold)
	var done: Array = body.call(hold)
	var err: Error = done[0]
	var job: String = done[1]
	if not job.is_empty():
		var end := settle(job)
		# Un travail qui n'a pu ni finir ni se défaire l'emporte : « rien n'a changé » serait faux.
		err = end if err == OK or end == ERR_SKIP else err
	if hold != null:
		hold.release()
	site.release()
	return err


## Le chantier n'est tenu que le temps d'un geste : un port muet, ou la prise d'un autre
## ordinateur, n'y sont pas un jeu au travail. Un jeu qui répond, si : on le laisse finir.
static func _site() -> WorldHold:
	var hold := WorldHold.take(yard(), true)
	for i in WS.FILE_TRIES:
		if hold.refusal != WorldHold.Found.OPEN_HERE:
			break
		SafeFile.pause(WS.DIR_RETRY_MS)
		hold = WorldHold.take(yard(), true)
	return hold


## Les travaux du chantier, le dernier commencé d'abord : de deux retours du même monde,
## c'est le second qui se défait le premier.
static func _jobs() -> PackedStringArray:
	var out := PackedStringArray(Array(_worlds_in(yard())).filter(func(n: String) -> bool: return n.begins_with(JOB + "~")))
	out.sort()
	out.reverse()
	return out


static func _doomed() -> Array:
	return Array(_worlds_in(yard())).filter(func(n: String) -> bool: return n.begins_with(DOOMED + "~"))


static func _job(note: Dictionary) -> String:
	var last := _jobs()
	var n := 1 if last.is_empty() else last[0].get_slice("~", 1).to_int() + 1
	var job := yard().path_join(once("%s~%s" % [JOB, str(n).pad_zeros(WorldBackups.ID_DIGITS)]))
	note["format"] = FORMAT
	if SafeFile.make_dir(job) == OK and SafeFile.store_json(job.path_join(SafeFile.NOTE), note) == OK:
		return job
	SafeFile.erase_tree(job)
	return ""


static func _say(job: String, what: String, value: String) -> Error:
	return SafeFile.make_dir(job.path_join(what).path_join(value))


## "" si rien n'est dit.
static func _said(job: String, what: String) -> String:
	var said := SafeFile.dirs(job.path_join(what))
	return said[0] if not said.is_empty() else ""


## Les retours en arrière du monde `name`, dont les copies sont dans `folder`, qui attendent
## encore au chantier.
static func _returns_of(name: String, folder: String) -> Array:
	return Array(_jobs()).map(func(job: String) -> String: return yard().path_join(job)).filter(func(job: String) -> bool:
		return _said(job, NAMED) == name and WorldBackups.folder_of(job.path_join(OLD)) == folder)


## On joue dans le monde `name` depuis WS.BACKUP_LANDED_AFTER : ce qu'un retour en arrière y a
## remis est sur le disque, et ce qui ne se lirait plus viendrait d'une autre coupure. Le
## retour ne se défait plus.
static func live_in(name: String) -> void:
	for job: String in _returns_of(name, WorldBackups.folder_of(WorldSave.world_dir(name))):
		SafeFile.make_dir(job.path_join(LIVED_IN))


## Écrit les fichiers d'un monde dans un dossier neuf, puis relit tout.
static func _lay(files: Dictionary, dir: String) -> Error:
	var err := SafeFile.make_dir(dir)
	var made := {}
	for name: String in files:
		var at := dir.path_join(name).get_base_dir()
		if err == OK and not made.has(at):
			err = SafeFile.make_dir(at)
			made[at] = true
		if err == OK:
			err = SafeFile.write_new(dir.path_join(name), files[name])
	if err != OK:
		return err
	var again: Variant = WorldBackups.read_all(dir)
	return OK if again != null and WorldBackups.print_of(again) == WorldBackups.print_of(files) else ERR_FILE_CANT_WRITE


# --- Finir ou défaire -------------------------------------------------------------------------------

## Finit, ou défait, ce que raconte un dossier du chantier. Rend OK si le geste demandé a
## abouti, ERR_SKIP s'il attend encore ici. Recommencée autant de fois qu'il le faut, elle
## finit au même point. `later` : ce n'est plus le jeu qui l'a commencé (repair).
static func settle(job: String, later := false) -> Error:
	var path := job.path_join(SafeFile.NOTE) # son « .tmp » seul : le geste n'avait pas commencé
	if FileAccess.file_exists(path) and SafeFile.read(path) == null:
		return ERR_SKIP # tenue par un autre programme : on ne sait pas encore
	var note := SafeFile.read_json(path)
	var what := str(note.get("quoi", GO_BACK)) # seul un retour laisse un « ancien »
	if what == GO_BACK and DirAccess.dir_exists_absolute(job.path_join(OLD)):
		return _settle_back(job, note, later)
	if not what in [GO_BACK, DOUBLE]:
		return ERR_SKIP # noté par une version plus récente : à elle
	SafeFile.erase_tree(job) # rien n'avait bougé, ou tout est fait
	return OK


static func _settle_back(job: String, note: Dictionary, later: bool) -> Error:
	var old := job.path_join(OLD)
	var whole := job.path_join(WHOLE)
	var name := _back_to(job)
	var home := WorldSave.world_dir(name)
	if DirAccess.dir_exists_absolute(whole):
		if later and _is_hurt(whole):
			return _undo_back(job, home) # la coupure est passée par là
		if DirAccess.dir_exists_absolute(home): # la place a été prise
			home = WorldSave.world_dir(free_name(name))
		if SafeFile.move_dir(whole, home) != OK:
			if DirAccess.dir_exists_absolute(home) or SafeFile.move_dir(old, home) != OK:
				return ERR_SKIP
			SafeFile.erase_tree(job)
			return ERR_BUSY
	elif DirAccess.dir_exists_absolute(job.path_join(FAILED_ONE)):
		return _undo_back(job, home)
	elif later and not _landed.has(job.get_file()) and not DirAccess.dir_exists_absolute(job.path_join(LIVED_IN)):
		var hold := WorldHold.take(home) if DirAccess.dir_exists_absolute(home) else null
		if hold != null and not hold.is_held():
			return ERR_SKIP # on y joue ailleurs : ce jeu-là l'a regardé avant
		var undone: Variant = _undo_back(job, home, hold) if hold != null and _never_landed(home, WorldBackups.folder_of(old), _said(job, CHOSEN)) else null
		if hold != null:
			hold.release()
		if undone != null:
			return undone
	if not _is_kept(old):
		return _bin_old(job, name)
	if later and absi(int(Time.get_unix_time_from_system()) - SaveData.int_of(note.get("quand"))) > WS.BACKUP_TMP_AGE:
		# Sans son lien : ses copies sont celles du monde qui vit.
		var link := old.path_join(WorldBackups.LINK)
		var doomed := yard().path_join(once(DOOMED))
		if FileAccess.file_exists(link) and SafeFile.remove(link) != OK or SafeFile.move_dir(old, doomed) != OK:
			return ERR_SKIP
		SafeFile.erase_tree(job)
		SafeFile.erase_tree(doomed)
		return OK
	_landed[job.get_file()] = true
	return OK


## Le monde que ce travail ramenait en arrière. Rien ne le dit : le dernier nom que donnent
## ses copies.
static func _back_to(job: String) -> String:
	var said := _said(job, NAMED)
	if not said.is_empty():
		return said
	var folder := WorldBackups.folder_of(job.path_join(OLD))
	var best := _best(folder)
	return _copied_name(folder, best["about"]) if not best.is_empty() else NAMELESS


## Défait un retour : « ancien » reprend la place `home`. Le monde abîmé qui s'y trouve
## (`hold` : sa prise) ne contient rien que n'ait la copie dont il venait.
static func _undo_back(job: String, home: String, hold: WorldHold = null) -> Error:
	if DirAccess.dir_exists_absolute(home):
		if hold == null:
			home = WorldSave.world_dir(free_name(home.get_file()))
		elif SafeFile.move_dir(home, job.path_join(FAILED_ONE)) == OK:
			hold.dir = job.path_join(FAILED_ONE)
		else:
			return ERR_SKIP
	SafeFile.erase_tree(job.path_join(OLD).path_join(WorldHold.DIR)) # la prise du jeu coupé
	if SafeFile.move_dir(job.path_join(OLD), home) != OK:
		return ERR_SKIP
	SafeFile.erase_tree(job)
	return OK


static func _is_hurt(dir: String) -> bool:
	var files: Variant = WorldBackups.read_all(dir)
	return files != null and not WorldMend.hurt(files).is_empty()


## Vrai si le monde `dir`, remis de la copie `chosen` de `folder`, n'est pas arrivé jusqu'au
## disque : des morceaux ne se lisent pas, et tout ce qui se lit vient encore de cette
## copie. On n'y a donc rien changé. De `world.json`, réécrit dès l'ouverture, on ne regarde
## que s'il se lit. Un morceau absent ne compte pas : en jouant, il peut revenir à l'origine.
static func _never_landed(dir: String, folder: String, chosen: String) -> bool:
	if not WorldBackups.folder_of(dir) in ["", folder]:
		return false
	var files: Variant = WorldBackups.read_all(dir)
	if files == null or WorldMend.hurt(files).is_empty():
		return false
	var good: Array = files.keys().filter(func(rel: String) -> bool:
		return rel != WorldSave.WORLD_FILE and (WorldMend.is_good(rel, files[rel]) if WorldMend.is_known(rel) else not _is_blank(files[rel])))
	var copy: Dictionary = WorldBackups.check(WorldBackups.root().path_join(folder).path_join(chosen))["files"]
	if not copy.is_empty() and copy.keys().all(func(rel: String) -> bool:
			return copy[rel] == files.get(rel) or (rel == WorldSave.WORLD_FILE and files.has(rel) and WorldMend.is_good(rel, files[rel]))):
		return false # elle y est tout entière : ce qui ne se lit pas ne s'y lisait déjà plus
	return good.all(func(rel: String) -> bool: return copy.get(rel) == files[rel])


## Vrai si une copie du monde `old`, de celles qui restent, se relit et le contient tout
## entier.
static func _is_kept(old: String) -> bool:
	var missing := []
	var files: Variant = WorldBackups.read_all(old, missing)
	if files == null or not missing.is_empty():
		return false
	var folder := WorldBackups.folder_of(old)
	var same := WorldBackups.sameness(files)
	return WorldBackups.entries(folder).any(func(e: Dictionary) -> bool:
		return WorldBackups.FOREVER.has(e["why"]) and str(e["about"].get("pareil")) == same \
			and WorldBackups.sameness(WorldBackups.check(WorldBackups.root().path_join(folder).path_join(e["id"]))["files"]) == same)


## Le monde d'avant va à la corbeille. Le geste, lui, a eu lieu : s'il n'y arrive pas,
## « ancien » attend dans le chantier.
static func _bin_old(job: String, name: String) -> Error:
	var old := job.path_join(OLD)
	_tag(old, name)
	if SafeFile.make_dir(trash()) == OK and SafeFile.move_dir(old, trash().path_join(once(name))) == OK:
		SafeFile.erase_tree(job)
	return OK


## Vrai si ce travail n'a rien à faire maintenant : un retour abouti, qui attend son heure.
static func _is_waiting(job: String) -> bool:
	var at := yard().path_join(job)
	return _landed.has(job) and DirAccess.dir_exists_absolute(at.path_join(OLD)) \
		and absi(int(Time.get_unix_time_from_system()) - SaveData.int_of(SafeFile.read_json(at.path_join(SafeFile.NOTE)).get("quand"))) <= WS.BACKUP_TMP_AGE


## Vrai si repair a quelque chose à finir ou à retirer : il peut alors durer (l'appeler
## dans un fil).
static func is_unfinished() -> bool:
	return not _doomed().is_empty() or not Array(_jobs()).all(_is_waiting) \
		or _names().any(func(w: String) -> bool: return is_shell(WorldSave.world_dir(w)))


## Finit ce qu'un jeu coupé a laissé, et retire ce qui n'a jamais été un monde. Au
## lancement, avant de lire la liste, et à chaque ouverture de « Mes mondes ». Sans rien à
## faire : trois dossiers regardés. Rend le nombre de travaux finis, -1 si un autre jeu est
## au chantier.
static func repair() -> int:
	_finish_all_erasing()
	var n := 0
	var todo := Array(_jobs()).filter(func(job: String) -> bool: return not _is_waiting(job))
	if not todo.is_empty():
		var site := _site()
		if not site.is_held():
			return -1
		for job: String in todo:
			if settle(yard().path_join(job), true) != ERR_SKIP:
				n += 1
		site.release()
		_finish_all_erasing() # ce qui attendait la fin d'un travail
	# Après les travaux : un monde vidé par une coupure de courant est peut-être l'un d'eux.
	for w: String in _names():
		var dir := WorldSave.world_dir(w)
		if is_shell(dir):
			var hold := WorldHold.take(dir)
			if hold.is_held() and is_shell(dir):
				SafeFile.erase_tree(dir)
			hold.release()
	for folder in _worlds_in(WorldBackups.root()):
		if folder.ends_with(SafeFile.TMP) and _is_old(WorldBackups.root().path_join(folder)):
			SafeFile.erase_tree(WorldBackups.root().path_join(folder))
	return n


static func _finish_all_erasing() -> void:
	for doomed: String in _doomed():
		_finish_erasing(yard().path_join(doomed))


## Vrai si rien n'a été écrit dans `dir` depuis une heure : le jeu qui le faisait est arrêté.
static func _is_old(dir: String) -> bool:
	return Array(SafeFile.files(dir)).all(func(f: String) -> bool:
		return Time.get_unix_time_from_system() - FileAccess.get_modified_time(dir.path_join(f)) > WS.BACKUP_TMP_AGE)


# --- Ce qu'on répond --------------------------------------------------------------------------------

static func _refused(hold: WorldHold) -> Error:
	match hold.refusal:
		WorldHold.Found.OPEN_HERE: return ERR_ALREADY_IN_USE
		WorldHold.Found.SILENT: return ERR_TIMEOUT
		WorldHold.Found.ELSEWHERE: return ERR_LOCKED
	return ERR_FILE_CANT_WRITE


static func why_of(err: Error) -> Why:
	match err:
		OK: return Why.NONE
		ERR_ALREADY_IN_USE: return Why.OPEN_ELSEWHERE
		ERR_TIMEOUT: return Why.SILENT
		ERR_LOCKED: return Why.ELSEWHERE
		ERR_FILE_NOT_FOUND: return Why.GONE
		ERR_BUSY: return Why.IN_USE
		ERR_SKIP: return Why.LATER
		ERR_OUT_OF_MEMORY: return Why.DISK_FULL
		ERR_FILE_CANT_WRITE, ERR_FILE_CANT_OPEN, ERR_CANT_CREATE:
			return Why.DISK_FULL if is_disk_full() else Why.OTHER
	return Why.OTHER


static func is_disk_full() -> bool:
	var d := DirAccess.open(WorldSave.saves_root)
	return d != null and d.get_space_left() < WS.DISK_FULL_LEFT


static func _done(err: Error, name: String, left: Array = []) -> Dictionary:
	return {"ok": err == OK, "why": why_of(err), "name": name, "left": left}
