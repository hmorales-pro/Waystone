class_name WorldShelf
extends RefCounted
## Les mondes rangés : la liste, les renommer, les dupliquer, revenir à une copie, les
## jeter et les récupérer. Pour le menu ; un monde ouvert (WorldHold) ne bouge pas.
##
## À côté de saves/ : copies/ (WorldBackups), corbeille/ (les mondes jetés, tels quels) et
## chantier/ (ce qui demande plusieurs gestes). Renommer, jeter, récupérer sont UN seul
## renommage : rien à réparer. Dupliquer, revenir en arrière et vider se préparent dans un
## dossier du chantier, avec une note qui dit quoi, et finissent par settle : la même
## fonction que la réparation du lancement suivant (repair), si le jeu est coupé en route.
##
## Le monde d'avant (« ancien ») ne s'efface jamais directement : il revient à sa place, va
## à la corbeille, ou s'efface une fois relue une copie qui le contient en entier.
##
## Une fonction dure parfois des secondes (gros monde, fichier tenu par un autre
## programme) : l'appeler dans un fil. Elles rendent une raison, jamais une phrase.

## Prêt (une copie le réparera à l'ouverture, si `mend`) ; ouvert par un autre jeu ; ne
## s'ouvre plus, et sans copie.
enum State { READY, OPEN_ELSEWHERE, UNREADABLE }
## Pourquoi un geste ne s'est pas fait. LATER : ni fait ni défait, le jeu finira
## (repair) ; pour toutes les autres, rien n'a changé.
enum Why { NONE, OPEN_ELSEWHERE, SILENT, ELSEWHERE, DISK_FULL, IN_USE, GONE, LATER, OTHER }

const FORMAT := 1
const JOB := "travail"
## Ce que dit la note d'un travail (`quoi`).
const ERASE := "effacer"
const DOUBLE := "double"
const GO_BACK := "retour"
## Dossiers d'un travail : le monde qui s'écrit ; entier et vérifié ; celui d'avant ; ce
## qui n'a plus qu'à disparaître.
const DRAFT := "extrait"
const WHOLE := "monde"
const OLD := "ancien"
const DOOMED := "a_effacer"
const DOOMED_COPIES := "copies"
## Un nom qu'on ne sait plus.
const NAMELESS := "Monde"
## Dans la corbeille, un monde dont il ne reste que les copies : ce mot et leur dossier.
const COPIES_ONLY := "copies:"
const RESERVED: Array[String] = ["CON", "PRN", "AUX", "NUL"]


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


## Vrai si le dossier `dir` n'a rien d'un monde : sa création a été coupée avant que
## `world.json` y soit (ce qu'il en reste ne se lit pas).
static func is_shell(dir: String) -> bool:
	for sub in SafeFile.dirs(dir):
		if sub != WorldHold.DIR:
			return false
	for f in SafeFile.files(dir):
		if WorldBackups.OURS.has(f) or WorldBackups.JUNK.has(f):
			continue
		if f != WorldSave.WORLD_FILE + SafeFile.TMP:
			return false
		var bytes: Variant = SafeFile.read(dir.path_join(f))
		if bytes == null or WorldMend.is_good(WorldSave.WORLD_FILE, bytes):
			return false
	return true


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


## `wanted`, ou « X 2 », « X 3 »… s'il est pris.
static func free_name(wanted: String) -> String:
	var n := wanted
	var i := 2
	while not taken_by(n).is_empty():
		n = "%s %d" % [wanted.left(maxi(wanted.length(), WS.WORLD_NAME_MAX) if wanted.length() + 1 + str(i).length() <= WS.WORLD_NAME_MAX
			else WS.WORLD_NAME_MAX - 1 - str(i).length()).strip_edges(), i]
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
			DayCycle.day_number(DayCycle.sanitize(world.get("world_time"))), world.get("had_guests") == true, false)
	var copy := _best(WorldBackups.folder_of(dir))
	if copy.is_empty():
		return _line(w, State.UNREADABLE, "", null, 1, false, false)
	var a: Dictionary = copy["about"]
	return _line(w, State.READY, a.get("quand"), a.get("regles"), int(a.get("jour", 1)), false, true)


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
	for e in WorldBackups.entries(WorldBackups.folder_of(WorldSave.world_dir(name))):
		out.append({"id": e["id"], "made_at": str(e["about"].get("quand", "")), "day": int(e["about"].get("jour", 1)), "why": e["why"],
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
			"rules": WorldRules.from_dict(a.get("regles"), false).display_name(), "day": int(a.get("jour", 1)), "known": true, "only_copies": true})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["thrown_at"] > b["thrown_at"] if a["thrown_at"] != b["thrown_at"] else a["id"] < b["id"])
	return out


## Dossiers de copies que plus aucun monde ne désigne. Dans le doute (un lien qui ne se lit
## pas, un monde du même nom qui a perdu le sien, un effacement en cours) : aucun, ou pas
## celui-là.
static func _orphans() -> PackedStringArray:
	var out := PackedStringArray()
	var unsure := []
	var known := WorldBackups.designated("", unsure)
	if not unsure.is_empty():
		return out
	for job in _jobs():
		known[str(SafeFile.read_json(yard().path_join(job).path_join(SafeFile.NOTE)).get("copies", ""))] = true
	for folder in _worlds_in(WorldBackups.root()):
		if known.has(folder) or folder.ends_with(SafeFile.TMP):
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


# --- Un seul renommage --------------------------------------------------------------------------

## Rend, comme tous les gestes : {ok, why, name (le nom du monde après), left}.
static func rename(name: String, wanted: String) -> Dictionary:
	var to := clean_name(wanted)
	if to.is_empty() or not taken_by(to, name).is_empty():
		return _done(ERR_ALREADY_EXISTS, name)
	var err := OK if to == name else _move(WorldSave.world_dir(name), WorldSave.world_dir(to))
	return _done(err, to if err == OK else name)


## Met le monde à la corbeille ; `id` : ce qu'il y est, pour take_back.
static func throw_away(name: String) -> Dictionary:
	var from := WorldSave.world_dir(name)
	var id := once(name)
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
		return _raise(files, called[0], ""))
	return _done(err, called[0], left_out)


## Refait un monde de la dernière copie de `folder`, dont le monde a disparu.
static func _rebuild(folder: String) -> Dictionary:
	var called := [stem_of(folder)]
	var err := _work("", func(_hold: WorldHold) -> Array:
		if not _orphans().has(folder):
			return [ERR_FILE_NOT_FOUND, ""]
		for e in WorldBackups.entries(folder):
			var copy := WorldBackups.check(WorldBackups.root().path_join(folder).path_join(e["id"]))
			if copy["ok"]:
				called[0] = free_name(_copied_name(folder, copy["about"]))
				return _raise(copy["files"], called[0], folder)
		return [ERR_FILE_CORRUPT, ""])
	return _done(err, called[0])


## Écrit un monde entier dans le chantier, le relit, puis lui donne sa place. Rend [erreur,
## travail].
static func _raise(files: Dictionary, name: String, folder: String) -> Array:
	var job := _job({"quoi": DOUBLE})
	if job.is_empty():
		return [ERR_FILE_CANT_WRITE, ""]
	var err := _lay(files, job.path_join(DRAFT))
	if err == OK and not folder.is_empty():
		err = SafeFile.store_json(job.path_join(DRAFT).path_join(WorldBackups.LINK), {"format": FORMAT, "dossier": folder})
	if err == OK:
		err = SafeFile.move_dir(job.path_join(DRAFT), WorldSave.world_dir(name))
	return [err, job]


## Remet le monde comme il était dans la copie `id`. Ce qu'il est aujourd'hui devient une
## copie de plus ; si elle ne peut pas se faire, il va à la corbeille (`binned`).
static func go_back(name: String, id: String) -> Dictionary:
	var from := WorldSave.world_dir(name)
	var had := _worlds_in(trash()).size()
	var err := _work(from, func(hold: WorldHold) -> Array:
		var folder := WorldBackups.folder_of(from)
		var copy := WorldBackups.check(WorldBackups.root().path_join(folder).path_join(id)) if not folder.is_empty() and _is_folder(id) else {"ok": false}
		if not copy["ok"]:
			return [ERR_FILE_CORRUPT, ""]
		var missing := []
		var today: Variant = WorldBackups.read_all(from, missing)
		var kept := ""
		if today != null:
			var made := WorldBackups.keep(folder, today, name, WorldBackups.BEFORE_RETURN, missing, 0)
			kept = folder.path_join(made["id"]) if made["err"] == OK else ""
		var job := _job({"quoi": GO_BACK, "monde": name, "gardee": kept})
		if job.is_empty():
			return [ERR_FILE_CANT_WRITE, ""]
		var draft := job.path_join(DRAFT)
		var e := _lay(copy["files"], draft)
		if e == OK:
			e = SafeFile.store_json(draft.path_join(WorldBackups.LINK), {"format": FORMAT, "dossier": folder})
		if e == OK:
			e = hold.lend_to(draft) # à nous dès qu'il prend sa place
		if e == OK:
			e = SafeFile.move_dir(draft, job.path_join(WHOLE)) # tout y est, et rien ne le retient
		if e == OK:
			e = SafeFile.move_dir(from, job.path_join(OLD))
		return [e, job])
	var out := _done(err, name)
	out["binned"] = err == OK and _worlds_in(trash()).size() > had
	return out


## Efface pour de bon tout ce qui est dans la corbeille, monde par monde, avec leurs
## copies. `left` : les noms de ceux qui y sont encore ; `why` : pourquoi, pour le premier.
static func empty_bin() -> Dictionary:
	var left := []
	var first := OK
	for e in bin():
		var err := _erase(e["id"])
		if err != OK:
			left.append(e["name"])
			first = err if first == OK else first
	var out := _done(first, left[0] if not left.is_empty() else "", left)
	return out


static func _erase(id: String) -> Error:
	if id.begins_with(COPIES_ONLY):
		return _work("", func(_hold: WorldHold) -> Array:
			var folder := id.trim_prefix(COPIES_ONLY)
			var job := _job({"quoi": ERASE, "monde": "", "copies": folder}) if _orphans().has(folder) else ""
			return [OK if not job.is_empty() else ERR_FILE_CANT_WRITE, job])
	var dir := trash().path_join(id)
	return _work(dir, func(_hold: WorldHold) -> Array:
		var job := _job({"quoi": ERASE, "monde": id, "copies": WorldBackups.folder_of(dir)})
		return [OK if not job.is_empty() else ERR_FILE_CANT_WRITE, job])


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


static func _jobs() -> PackedStringArray:
	var out := PackedStringArray()
	for n in _worlds_in(yard()):
		if n.begins_with(JOB + "~"):
			out.append(n)
	return out


static func _job(note: Dictionary) -> String:
	var job := yard().path_join(once(JOB))
	note["format"] = FORMAT
	if SafeFile.make_dir(job) == OK and SafeFile.store_json(job.path_join(SafeFile.NOTE), note) == OK:
		return job
	SafeFile.erase_tree(job)
	return ""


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
## finit au même point.
static func settle(job: String) -> Error:
	var path := job.path_join(SafeFile.NOTE) # son « .tmp » seul : le geste n'avait pas commencé
	if FileAccess.file_exists(path) and SafeFile.read(path) == null:
		return ERR_SKIP # tenue par un autre programme : on ne sait pas encore
	var note := SafeFile.read_json(path)
	var old := DirAccess.dir_exists_absolute(job.path_join(OLD))
	match str(note.get("quoi", "")):
		ERASE:
			return _settle_erase(job, note)
		GO_BACK when old:
			return _settle_back(job, note)
		GO_BACK, DOUBLE: # rien n'avait bougé, ou tout est fait
			SafeFile.erase_tree(job)
			return OK
	if not note.is_empty():
		return ERR_SKIP # noté par une version plus récente : à elle
	if old:
		return _bin_old(job, NAMELESS)
	SafeFile.erase_tree(job)
	return OK


static func _settle_erase(job: String, note: Dictionary) -> Error:
	var world := str(note.get("monde", ""))
	if _is_folder(world) and DirAccess.dir_exists_absolute(trash().path_join(world)):
		var err := SafeFile.move_dir(trash().path_join(world), job.path_join(WHOLE))
		if err != OK:
			return _forget(job, err)
	var folder := str(note.get("copies", ""))
	if _is_folder(folder) and DirAccess.dir_exists_absolute(WorldBackups.root().path_join(folder)):
		# Un double fait à la main désigne peut-être les mêmes copies : elles restent alors.
		var unsure := []
		var shared := WorldBackups.designated("", unsure).has(folder) or not unsure.is_empty()
		if not shared and SafeFile.move_dir(WorldBackups.root().path_join(folder), job.path_join(DOOMED_COPIES)) != OK:
			if world.is_empty():
				return _forget(job, ERR_BUSY)
			return OK # le monde est parti ; ses copies, à la prochaine réparation
	SafeFile.erase_tree(job)
	return OK


static func _settle_back(job: String, note: Dictionary) -> Error:
	var name := str(note.get("monde", ""))
	if not _is_folder(name):
		return _bin_old(job, NAMELESS)
	var home := WorldSave.world_dir(name)
	if DirAccess.dir_exists_absolute(job.path_join(WHOLE)):
		if DirAccess.dir_exists_absolute(home): # la place a été prise
			home = WorldSave.world_dir(free_name(name))
		if SafeFile.move_dir(job.path_join(WHOLE), home) != OK:
			if DirAccess.dir_exists_absolute(home) or SafeFile.move_dir(job.path_join(OLD), home) != OK:
				return ERR_SKIP
			SafeFile.erase_tree(job)
			return ERR_BUSY
	if not _is_kept(job.path_join(OLD), str(note.get("gardee", ""))):
		return _bin_old(job, name)
	if SafeFile.move_dir(job.path_join(OLD), job.path_join(DOOMED)) == OK:
		SafeFile.erase_tree(job)
	return OK


## Vrai si la copie `kept` (dossier/fichier) se relit et contient tout le monde `old`.
static func _is_kept(old: String, kept: String) -> bool:
	if not WorldBackups.is_inside(kept):
		return false
	var copy := WorldBackups.check(WorldBackups.root().path_join(kept))
	var missing := []
	var files: Variant = WorldBackups.read_all(old, missing) if copy["ok"] else null
	return files != null and missing.is_empty() and WorldBackups.sameness(files) == WorldBackups.sameness(copy["files"])


## Le monde d'avant va à la corbeille. Le geste, lui, a eu lieu : s'il n'y arrive pas,
## « ancien » attend dans le chantier.
static func _bin_old(job: String, name: String) -> Error:
	var old := job.path_join(OLD)
	_tag(old, name)
	if SafeFile.make_dir(trash()) == OK and SafeFile.move_dir(old, trash().path_join(once(name))) == OK:
		SafeFile.erase_tree(job)
	return OK


## Un effacement refusé ne doit pas se faire plus tard dans le dos du joueur : sa note part
## d'abord. Si même elle ne part pas, on le dit (« le jeu finira »).
static func _forget(job: String, err: Error) -> Error:
	if SafeFile.remove(job.path_join(SafeFile.NOTE)) != OK:
		return ERR_SKIP
	SafeFile.erase_tree(job)
	return err


## Vrai si repair a quelque chose à finir ou à retirer : il peut alors durer (l'appeler
## dans un fil).
static func is_unfinished() -> bool:
	return not _jobs().is_empty() or _names().any(func(w: String) -> bool: return is_shell(WorldSave.world_dir(w)))


## Finit ce qu'un jeu coupé a laissé, et retire ce qui n'a jamais été un monde. Au
## lancement, avant de lire la liste, et à chaque ouverture de « Mes mondes ». Sans rien à
## faire : trois dossiers regardés. Rend le nombre de travaux finis, -1 si un autre jeu est
## au chantier.
static func repair() -> int:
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
	if _jobs().is_empty():
		return 0
	var site := _site()
	if not site.is_held():
		return -1
	var n := 0
	for job in _jobs():
		if settle(yard().path_join(job)) != ERR_SKIP:
			n += 1
	site.release()
	return n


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
