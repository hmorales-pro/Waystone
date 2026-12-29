extends SceneTree
## Plusieurs vrais programmes devant les mêmes mondes, tués net ou gelés : ce qu'un seul
## programme (tests/world_*_tests.gd) ne peut pas montrer. Lancé par
## tools/run_verrou_test.sh ; tout s'écrit dans user://essai_verrou/, jamais dans les
## mondes du joueur.
##   --role=juge     lance les autres et vérifie (--fois=12 : coupures par geste ;
##                   --seulement=course,tue,gele,port,coupures ; --gestes=copie,vider)
##   --role=course   demande la même prise au même instant qu'un autre
##   --role=joue     ouvre un vrai monde et y joue jusqu'à ce qu'on l'arrête
##   --role=geste    fait un geste, et se tue lui-même net en route (--apres, en µs ;
##                   --archive : compté du début de l'écriture d'une archive)

const BASE := "user://essai_verrou"
const HERE := "Mon archipel"
const A := Vector3i(600, 150, 600)
const READY := "pret"
const DONE := "fini"
const GESTURES: Array[String] = ["copie", "retour", "renommer", "corbeille", "dupliquer", "vider", "recuperer", "options"]
const RACE_STEP := 0.11
const RACE_TURNS := 150

var _args := {}
var _checks := 0
var _failures := 0
var _children: Array[int] = []
var _worlds := {} # _world : le même à chaque coupure


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1) if a.contains("=") else "1"
	WorldSave.saves_root = BASE.path_join("saves")
	var role: String = _args.get("role", "juge")
	_run.call_deferred(role)


func _run(role: String) -> void:
	await call("_" + role)


# --- Outils ---------------------------------------------------------------------------------

func _check(good: bool, what: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
	print("  %s %s" % ["ok   " if good else "ÉCHEC", what])


func _now() -> float:
	return Time.get_unix_time_from_system()


func _put(path: String, content: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(content if content is PackedByteArray else str(content).to_utf8_buffer())
	f.close()


func _sign(name: String) -> String:
	return BASE.path_join(name)


func _launch(args: Array) -> int:
	for f: String in [READY, DONE]:
		if FileAccess.file_exists(_sign(f)):
			DirAccess.remove_absolute(_sign(f))
	var all: Array = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", ProjectSettings.globalize_path(_sign("enfant.log")),
		"-s", "tests/world_peer.gd", "--"] + args
	var pid := OS.create_process(OS.get_executable_path(), all)
	_children.append(pid)
	return pid


func _until(what: Callable, seconds: float) -> bool:
	var end := _now() + seconds
	while _now() < end:
		if what.call():
			return true
		OS.delay_msec(5)
	return what.call()


func _is_there(name: String) -> bool:
	return FileAccess.file_exists(_sign(name))


func _kill(pid: int) -> void:
	OS.kill(pid) # sous Unix, attend sa fin
	OS.delay_msec(100)
	_children.erase(pid)


## Un petit monde complet, assez gros pour qu'un geste dure.
func _world(tag: String) -> Dictionary:
	if not _worlds.has(tag):
		_worlds[tag] = _make_world(tag)
	return _worlds[tag]


func _make_world(tag: String) -> Dictionary:
	var out := {"world.json": JSON.stringify({"seed": str(tag.hash()), "uid": "uid_" + tag, "world_time": 4.5}).to_utf8_buffer(),
		"players/j_zoé.json": JSON.stringify({"nickname": "Zoé", "tag": tag}).to_utf8_buffer(), "bases.json": "{\"next_id\": 1, \"bases\": []}".to_utf8_buffer(),
		"mods/x/y.dat": "inconnu".to_utf8_buffer()}
	for i in 600:
		var edits := ChunkEdits.new()
		var chunk := Vector3i(i % 25, 3, i / 25)
		for k in 20 + i % 40:
			edits.set_block(chunk * WS.CHUNK_SIZE + Vector3i(k % 16, 3, k / 16), Blocks.PLANKS if (hash(tag) + k * i) % 3 != 0 else Blocks.TOTEM, Blocks.AIR)
		out[WorldSave.chunk_file(chunk)] = edits.encode_chunk(chunk)
	return out


func _lay(dir: String, files: Dictionary) -> void:
	for rel: String in files:
		_put(dir.path_join(rel), files[rel])


## Le « .tmp » d'une écriture coupée, à côté de `world.json` entier, ne compte pas : la
## sauvegarde suivante l'écrase.
func _mark(dir: String) -> String:
	var files: Variant = WorldBackups.read_all(dir)
	if files != null and files.has("world.json"):
		files.erase("world.json.tmp")
	return "RIEN" if files == null else ("PAS UN MONDE" if not files.has("world.json") else WorldBackups.print_of(files).left(8))


func _tree(dir: String) -> Dictionary:
	var out := {}
	var files: Variant = WorldBackups.read_all(dir)
	for f: String in files if files != null else {}:
		out[f] = SafeFile.print_of(files[f])
	return out


# --- Le juge -------------------------------------------------------------------------------------

func _juge() -> void:
	var only: PackedStringArray = str(_args.get("seulement", "course,tue,gele,port,coupures")).split(",")
	for part: String in only:
		SafeFile.erase_tree(BASE)
		DirAccess.make_dir_recursive_absolute(WorldSave.saves_root)
		print("== ", part)
		call("_judge_" + part)
	for pid in _children:
		if OS.is_process_running(pid):
			OS.kill(pid)
	SafeFile.erase_tree(BASE)
	print("%d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


## Deux programmes demandent la même prise au même instant, tour après tour ; certains
## tours, celui qui l'a meurt sans la rendre. Jamais deux à la fois ne la tiennent.
func _judge_course() -> void:
	var start := _now() + 4.0
	var pids := []
	for n: String in ["a", "b"]:
		pids.append(_launch(["--role=course", "--nom=" + n, "--depart=%f" % start]))
	_until(func() -> bool: return _is_there("course_a") and _is_there("course_b"), 60.0 + RACE_STEP * RACE_TURNS)
	var held := []
	var counts := {}
	for n: String in ["a", "b"]:
		var all := FileAccess.get_file_as_string(_sign("course_" + n)).split("\n", false)
		counts[n] = 0
		for line in all:
			var p := line.split(" ")
			if p[0] == "tenu":
				held.append([float(p[1]), float(p[2]), n, p[3]])
				counts[n] += 1
	held.sort()
	var both := 0
	var lost := 0
	for i in held.size():
		lost += int(held[i][3] != "1")
		if i > 0 and held[i][0] < held[i - 1][1]:
			both += 1
	_check(held.size() >= RACE_TURNS and both == 0 and lost == 0, "%d départs : tenue %d fois (a %d, b %d), jamais par deux (%d), jamais perdue en route (%d)"
		% [RACE_TURNS, held.size(), counts["a"], counts["b"], both, lost])


func _course() -> void:
	var out := []
	for k in RACE_TURNS:
		var at := float(_args["depart"]) + k * RACE_STEP
		while _now() < at - 0.002:
			OS.delay_usec(300)
		while _now() < at:
			pass
		var hold := WorldHold.take(WorldSave.world_dir("Course"))
		if not hold.is_held():
			out.append("refus %f" % _now())
			continue
		var took := _now()
		OS.delay_msec(12)
		var mine := hold.is_mine()
		out.append("tenu %f %f %d" % [took, _now(), int(mine)])
		if k % 3 == 1:
			hold._quiet() # mort sans rien rendre
		else:
			hold.release()
	_put(_sign("course_%s.tmp" % _args["nom"]), "\n".join(out))
	DirAccess.rename_absolute(_sign("course_%s.tmp" % _args["nom"]), _sign("course_%s" % _args["nom"]))
	quit()


## Un vrai monde, avec un vrai serveur, tué net : le suivant l'ouvre tout de suite.
func _judge_tue() -> void:
	var pid := _launch(["--role=joue"])
	_check(_until(func() -> bool: return _is_there(READY), 60.0), "l'autre jeu tient son monde")
	var dir := WorldSave.world_dir(HERE)
	var t0 := Time.get_ticks_msec()
	var second := WorldHold.take(dir)
	_check(not second.is_held() and second.refusal == WorldHold.Found.OPEN_HERE, "refusé en %d ms : %s" % [Time.get_ticks_msec() - t0, WorldTexts.refusal(second.refusal, HERE)])
	_kill(pid)
	t0 = Time.get_ticks_msec()
	second = WorldHold.take(dir, false)
	_check(second.is_held() and Time.get_ticks_msec() - t0 < 1000, "tué net : pris %d ms après" % (Time.get_ticks_msec() - t0))
	second.release()
	_reopen("après un jeu tué")


## Un jeu gelé, puis réveillé alors que le monde a été repris (Unix).
func _judge_gele() -> void:
	if OS.get_name() == "Windows":
		print("  (rien pour geler un programme sous Windows)")
		return
	var pid := _launch(["--role=joue"])
	_until(func() -> bool: return _is_there(READY), 60.0)
	OS.execute("kill", ["-STOP", str(pid)])
	var dir := WorldSave.world_dir(HERE)
	var t0 := Time.get_ticks_msec()
	var second := WorldHold.take(dir)
	_check(second.refusal == WorldHold.Found.SILENT, "gelé : « %s » après %d ms" % [WorldTexts.refusal(second.refusal, HERE), Time.get_ticks_msec() - t0])
	second = WorldHold.take(dir, true)
	_check(second.is_held(), "ouvert quand même")
	_put(dir.path_join("a_moi.txt"), "ce que le second y fait")
	var there := _tree(dir)
	OS.execute("kill", ["-CONT", str(pid)])
	_check(_until(func() -> bool: return _is_there("repris"), 20.0), "réveillé, il voit que le monde n'est plus à lui")
	_until(func() -> bool: return not OS.is_process_running(pid), 20.0)
	var now := _tree(dir)
	var gap := now.keys().filter(func(f: String) -> bool: return there.get(f) != now[f])
	_check(gap.is_empty() and now.size() == there.size() and second.is_mine(), "il n'y a plus rien écrit : %s" % [gap])
	var cut := {}
	for e in WorldBackups.entries(WorldBackups.folder_of(dir)):
		if e["why"] == WorldBackups.CUT:
			cut = WorldBackups.check(WorldBackups.root().path_join(WorldBackups.folder_of(dir)).path_join(e["id"]))["files"]
	var last := FileAccess.get_file_as_string(_sign("repris"))
	_check(cut.has(last), "sa partie est dans une copie, dernier bloc compris (%s)" % last)
	second.release()


## Le port d'un mort est repris par un programme muet.
func _judge_port() -> void:
	var pid := _launch(["--role=joue"])
	_until(func() -> bool: return _is_there(READY), 60.0)
	var dir := WorldSave.world_dir(HERE)
	var note := WorldHold._read_note(dir.path_join(WorldHold.DIR), WorldHold.top_of(dir.path_join(WorldHold.DIR)))
	_kill(pid)
	var mute := TCPServer.new()
	_check(mute.listen(int(note["port"]), WorldHold.HOST) == OK, "le port d'un mort se reprend tout de suite")
	var t0 := Time.get_ticks_msec()
	_check(WorldHold.look(dir) == WorldHold.Found.SILENT and Time.get_ticks_msec() - t0 < WS.HOLD_ANSWER_WAIT_MS + 500, "repris par un muet : dit en %d ms, le joueur choisit" % (Time.get_ticks_msec() - t0))
	mute.stop()
	_check(WorldHold.look(dir) == WorldHold.Found.FREE, "le muet parti : libre")


## Ouvre un monde sur un vrai serveur, y pose un bloc et l'enregistre sans arrêt.
func _joue() -> void:
	var w := World.new()
	var s := GameServer.new()
	s.world = w
	root.add_child(s)
	s.set_physics_process(false)
	if s.start(HERE, 424242, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false}) != OK:
		_put(_sign(READY), "refusé : " + s.start_error)
		quit(1)
		return
	s.save_all()
	var taken := [false]
	s.world_taken.connect(func(_moved: bool) -> void: taken[0] = true)
	var i := 0
	var last := ""
	while not taken[0]:
		var at := A + Vector3i(i * 40 % 800, 0, i * 40 / 800 * 40)
		s._set_block(at, Blocks.PLANKS)
		last = WorldSave.chunk_file(ChunkEdits.chunk_of(at))
		s.guard.tick(WS.HOLD_CHECK_INTERVAL)
		if not taken[0]:
			s.save_all()
		if i == 3:
			_put(_sign(READY), "")
		i += 1
		OS.delay_msec(20)
	s.free()
	w.free()
	_put(_sign("repris.tmp"), last)
	DirAccess.rename_absolute(_sign("repris.tmp"), _sign("repris"))
	quit()


# --- Coupures ---------------------------------------------------------------------------------------

func _set_scene() -> void:
	for d in SafeFile.dirs(BASE):
		SafeFile.erase_tree(BASE.path_join(d))
	var mine := WorldSave.world_dir(HERE)
	_lay(mine, _world("moi"))
	_put(mine.path_join("copies.json"), '{"format": 1, "dossier": "A~1"}')
	var old := WorldShelf.trash().path_join("Vieux~1")
	_lay(old, _world("vieux"))
	_put(old.path_join("corbeille.json"), '{"format": 1, "nom": "Vieux", "quand": "2026-12-21T10:00:00"}')
	_put(old.path_join("copies.json"), '{"format": 1, "dossier": "V~9"}')
	DirAccess.make_dir_recursive_absolute(WorldBackups.root().path_join("V~9"))
	DirAccess.make_dir_recursive_absolute(WorldBackups.root().path_join("A~1"))
	var older := _world("hier")
	WorldBackups.pack(older, WorldBackups.root().path_join("A~1").path_join(YESTERDAY), WorldBackups.describe(older, HERE, WorldBackups.OPENED), 0)


const YESTERDAY := "000001_2026-12-24T21-14-00_ouverture_aaaa.zip"


## Les mondes rangés, puis jetés : [nom, empreinte].
func _state() -> Array:
	var out := [[], []]
	for i in 2:
		var shelf: String = [WorldSave.saves_root, WorldShelf.trash()][i]
		for w in SafeFile.dirs(shelf):
			out[i].append([w if i == 0 else w.get_slice("~", 0), _mark(shelf.path_join(w))])
		out[i].sort()
	return out


## Vrai si le jeu tué a laissé quelque chose à finir ou à retirer.
func _is_halfway() -> bool:
	for shelf: String in [WorldBackups.root(), WorldSave.saves_root]:
		for d in SafeFile.dirs(shelf):
			for f in SafeFile.files(shelf.path_join(d)):
				if f.ends_with(SafeFile.TMP) or f == WorldBackups.TRASH_TAG:
					return true
	return not WorldShelf._jobs().is_empty()


func _good_copies() -> Array:
	var out := []
	for d in SafeFile.dirs(WorldBackups.root()):
		for f in SafeFile.files(WorldBackups.root().path_join(d)):
			if f.ends_with(WorldBackups.EXTENSION):
				var c := WorldBackups.check(WorldBackups.root().path_join(d).path_join(f))
				out.append(WorldBackups.print_of(c["files"]).left(8) if c["ok"] else "ABÎMÉE")
	return out


func _judge_coupures() -> void:
	var times := int(_args.get("fois", "12"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_now())
	for gesture: String in str(_args["gestes"]).split(",") if _args.has("gestes") else GESTURES:
		_set_scene()
		var before := _state()
		var mine := _mark(WorldSave.world_dir(HERE))
		var pid := _launch(["--role=geste", "--geste=" + gesture])
		_until(func() -> bool: return _is_there(DONE) and not OS.is_process_running(pid), 60.0)
		var after := _state()
		var told := FileAccess.get_file_as_string(_sign(DONE))
		var length := int(told.get_slice(" ", 0))
		var writing := int(told.get_slice(" ", 1))
		var killed := 0
		var halfway := 0
		var olds := 0
		var bad := []
		for i in times:
			_set_scene()
			var part := (i + rng.randf()) / times
			# Une copie passe presque tout son temps à lire et à serrer : une coupure sur
			# deux se compte du moment où l'archive s'écrit.
			var in_writing := gesture == "copie" and i % 2 == 1
			pid = _launch(["--role=geste", "--geste=" + gesture] + (["--archive", "--apres=%d" % int(writing * part)] if in_writing
				else ["--apres=%d" % int(length * part)]))
			_until(func() -> bool: return _is_there(READY) and not OS.is_process_running(pid), 60.0)
			killed += int(not _is_there(DONE))
			halfway += int(_is_halfway())
			for e: Array in _state()[0]: # ce que verrait une version plus ancienne
				if e[1] == "PAS UN MONDE" or (gesture != "copie" and not e[1] in ((before[0] + before[1] + after[0] + after[1]) as Array).map(func(x: Array) -> String: return x[1])):
					bad.append([i, "saves", e])
			WorldShelf.repair()
			var s := _state()
			olds += int(s == before)
			if gesture == "copie": # ouvrir réécrit world.json, et lui seul
				if _body(WorldSave.world_dir(HERE)) != _body_of(_world("moi")):
					bad.append([i, "monde changé"])
			elif s != before and s != after:
				bad.append([i, s])
			var copies := _good_copies()
			if copies.has("ABÎMÉE") or not Array(WorldShelf._jobs()).all(WorldShelf._is_waiting) or not WorldShelf._doomed().is_empty():
				bad.append([i, "copies", copies, WorldShelf._jobs()])
			if gesture == "options": # rien d'autre que world.json, ancien ou nouveau
				if _body(WorldSave.world_dir(HERE)) != _body_of(_world("moi")):
					bad.append([i, "monde changé"])
			elif gesture != "copie" and not mine in (s[0] + s[1]).map(func(x: Array) -> String: return x[1]) + copies:
				bad.append([i, "le monde d'aujourd'hui a disparu"])
			var refused := _reopen_all()
			if not refused.is_empty():
				bad.append([i, refused])
		_check(bad.is_empty() and killed > 0, "%s (%.0f ms) : tué %d fois sur %d, dont %d en laissant un travail à moitié fait ; %d fois l'ancien état, %d fois le nouveau ; tout se rouvre, empreintes égales %s"
			% [gesture, length / 1000.0, killed, times, halfway, olds, times - olds, bad])


func _body(dir: String) -> String:
	return _body_of(WorldBackups.read_all(dir))


## Ce que le monde contient une fois rangé : l'ouverture met à sa place un « .tmp » entier
## dont le fichier manque, et garde à part un « .tmp » coupé (WorldMend). Ce rangement n'est ni
## une perte ni une réparation : tué à cet instant-là, le monde a gardé l'un ou l'autre.
static func _body_of(files: Dictionary) -> String:
	var rest := files.duplicate()
	for tmp: String in files:
		var rel := tmp.trim_suffix(SafeFile.TMP)
		if rel == tmp or not WorldMend.is_known(rel):
			continue
		rest.erase(tmp)
		if WorldMend.is_good(rel, files[tmp]) and not (files.has(rel) and WorldMend.is_good(rel, files[rel])):
			rest[rel] = files[tmp]
		elif not files.has(rel):
			rest[rel + WorldSave.HURT] = files[tmp]
	rest.erase(WorldSave.WORLD_FILE)
	return WorldBackups.print_of(rest)


## Ouvre et referme chaque monde rangé, comme le jeu ; "" si tout s'est bien passé.
func _reopen_all() -> String:
	for w in SafeFile.dirs(WorldSave.saves_root):
		var was := _body(WorldSave.world_dir(w))
		var s := GameServer.new()
		var guard := WorldGuard.for_world(s, w)
		var refusal := guard.open(w, true)
		var save := WorldSave.load_or_create(w, 1, WS.RULES_DEFAULT, guard) if refusal.is_empty() else null
		guard.close(save != null)
		s.free()
		if save == null or _body(WorldSave.world_dir(w)) != was or not guard.mended["repaired"].is_empty() or not guard.mended["lost"].is_empty():
			return "« %s » : %s %s" % [w, refusal if not refusal.is_empty() else WorldSave.last_open_error, guard.mended]
	return ""


func _reopen(when: String) -> void:
	var files: Variant = WorldBackups.read_all(WorldSave.world_dir(HERE))
	var hurt := WorldMend.hurt(files) if files != null else (["illisible"] as Array[String])
	var said := _reopen_all()
	_check(hurt.is_empty() and said == "", "%s : aucun fichier abîmé, il se rouvre %s %s" % [when, hurt, said])


func _geste() -> void:
	var gesture: String = _args["geste"]
	var ops := {
		"copie": func() -> Dictionary:
			var s := GameServer.new()
			var guard := WorldGuard.for_world(s, HERE)
			var save := WorldSave.load_or_create(HERE, 1, WS.RULES_DEFAULT, guard) if guard.open(HERE, true).is_empty() else null
			guard.close(save != null)
			s.free()
			return {"ok": save != null},
		"retour": func() -> Dictionary: return WorldShelf.go_back(HERE, YESTERDAY),
		"renommer": func() -> Dictionary: return WorldShelf.rename(HERE, "Chez Zoé & Léa"),
		"corbeille": func() -> Dictionary: return WorldShelf.throw_away(HERE),
		"dupliquer": func() -> Dictionary: return WorldShelf.make_double(HERE),
		"vider": func() -> Dictionary: return WorldShelf.empty_bin(["Vieux~1"]),
		"recuperer": func() -> Dictionary: return WorldShelf.take_back("Vieux~1"),
		"options": func() -> Dictionary: return WorldShelf.set_options(HERE, {WS.RULE_WAYSTONE_TRAVEL: true}),
	}
	WorldHold.tick_ms = 1 # sinon, l'attente du témoin ferait l'essentiel du geste
	var killer := Thread.new()
	_put(_sign(READY), "")
	var t0 := Time.get_ticks_usec()
	var archive := [0, 0] # début et fin de l'écriture d'une archive
	SafeFile.probe = func(what: String, path: String) -> Error:
		if path.ends_with(WorldBackups.EXTENSION + SafeFile.TMP) and what == "ecrire":
			archive[0] = Time.get_ticks_usec()
		elif path.ends_with(WorldBackups.EXTENSION) and what == "poser":
			archive[1] = Time.get_ticks_usec()
		return OK
	if _args.has("apres"):
		var after := int(_args["apres"])
		var from_archive := _args.has("archive")
		killer.start(func() -> void:
			while from_archive and archive[0] == 0 and Time.get_ticks_usec() - t0 < 10_000_000:
				pass
			var at: int = (archive[0] if from_archive else t0) + after
			while Time.get_ticks_usec() < at:
				if at - Time.get_ticks_usec() > 500:
					OS.delay_usec(200)
			OS.kill(OS.get_process_id()), Thread.PRIORITY_HIGH)
	var told: Dictionary = ops[gesture].call()
	var length := Time.get_ticks_usec() - t0
	_put(_sign(DONE), "%d %d" % [length, archive[1] - archive[0]] if told["ok"] else "refusé %s" % [told])
	if killer.is_started():
		killer.wait_to_finish()
	quit()
