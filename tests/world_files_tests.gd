extends RefCounted
## Tests des mondes sur le disque : écrire sans rien perdre, un seul jeu par monde,
## copies de secours, corbeille. Appelés par tests/run_tests.gd dont ils emploient les
## outils (`t`). Mêmes options : --only=mondes.
##
## Chaque test a ses propres dossiers (_fresh) : ni les mondes du joueur, ni ceux des
## autres tests. Une coupure (jeu tué) est simulée par SafeFile.probe : à partir d'un
## geste, plus aucun ne se fait, et celui qui s'écrivait reste à moitié ; un refus du
## disque, par un nombre donné de gestes qui échouent.

const A := Vector3i(600, 150, 600) # en l'air : un bloc posé y est une modification
const TOKEN := "abcdefghij%s"

var t: Object
var _base := ""
var _turn := 0
var _steps := 0
var _cut_at := -1
var _fail_from := -1
var _fail_count := 0
var _only := ""
var _seen: PackedStringArray = []
## La copie d'un monde se fait dans un fil : ses gestes se comptent en même temps que ceux
## du test (_on_step).
var _one_by_one := Mutex.new()
var _open_worlds: Array = []


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	_add("un fichier s'écrit en entier ou pas du tout, à chaque geste coupé ou refusé", _test_safe_file)
	_add("un dossier se déplace sans jamais en recouvrir un autre, s'efface sans suivre un lien", _test_safe_dirs)
	_add("ce que le disque refuse est gardé et réécrit : le sac d'un invité parti, un chunk sur trois", _test_unwritten)
	_add("le reflet d'un monde est le disque, à l'octet, après une vraie partie", _test_mirror)
	_add("le jeton du joueur a un double ; profil et jeton coupés se retrouvent", _test_token)
	_add("un monde déjà ouvert refuse de s'ouvrir une deuxième fois, et le jeu dit pourquoi", _test_one_game)
	_add("en vrai : refusé ou repris, la partie rend la main au menu, qui dit pourquoi", _test_at_menu)
	_add("ouvrir un monde : copié d'abord, jamais remplacé, entier si l'ouverture est coupée", _test_opening)
	_add("un monde repris ailleurs ne reçoit plus un octet, et la partie est dans une copie", _test_taken)
	_add("en jouant : une copie de temps en temps, un enregistrement raté se dit et se rattrape", _test_play)
	_add("un vrai monde dont un fichier est abîmé s'ouvre et se joue, quel que soit ce fichier", _test_mended_plays)
	_add("monde apporté d'un autre ordinateur : le joueur local retrouve son sac", _test_whose_bag)


func _add(title: String, fn: Callable) -> void:
	t._test("mondes : " + title, func() -> void:
		_fresh()
		await fn.call()
		SafeFile.written = Callable()
		_leave())


# --- Outils ---------------------------------------------------------------------------

## Des dossiers neufs, vides, à la place de user://saves et de ses voisins.
func _fresh() -> void:
	_turn += 1
	_base = "user://essai_mondes_%d" % _turn
	SafeFile.probe = Callable()
	SafeFile.erase_tree(_base)
	DirAccess.make_dir_recursive_absolute(_base.path_join("saves"))
	WorldSave.saves_root = _base.path_join("saves")
	SafeFile.retry_scale = 0.0
	_calm()


func _leave() -> void:
	while not _open_worlds.is_empty():
		_shut(_open_worlds[-1])
	SafeFile.probe = Callable()
	SafeFile.erase_tree(_base)
	SafeFile.retry_scale = 1.0
	WorldSave.saves_root = WS.SAVES_DIR


## Compte les gestes, sans en gêner aucun.
func _calm() -> void:
	_one_by_one.lock()
	_steps = 0
	_cut_at = -1
	_fail_from = -1
	_fail_count = 0
	_only = ""
	_seen = []
	_one_by_one.unlock()
	SafeFile.probe = _on_step
	SafeFile.written = Callable()


func _on_step(what: String, path: String) -> Error:
	_one_by_one.lock()
	var err := _step(what, path)
	_one_by_one.unlock()
	return err


func _step(what: String, path: String) -> Error:
	if _cut_at >= 0 and _steps >= _cut_at:
		if _steps == _cut_at and what in ["ecrire", "copier"]: # coupé au milieu
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_string("{\"coup")
			f.close()
		_steps += 1
		return ERR_SKIP
	_steps += 1
	_seen.append("%s %s" % [what, path.get_file()])
	if _fail_from >= 0 and _steps > _fail_from and _fail_count > 0 and what.begins_with(_only):
		_fail_count -= 1
		return ERR_FILE_CANT_WRITE
	return OK


## À partir du geste `step`, plus rien ne se fait : le jeu est mort là.
func _cut(step: int) -> void:
	_calm()
	_cut_at = step


## Les `count` gestes à partir de `step` échouent, le jeu continue.
func _fail(step: int, count: int, only := "") -> void:
	_calm()
	_fail_from = step
	_fail_count = count
	_only = only


## Du fichier numéro `n` qui s'écrit, le disque ne garde que la moitié, et ne le dit pas.
func _lose(n: int) -> void:
	_calm()
	var left := [n] # une fonction anonyme garde une copie d'un nombre, pas d'un tableau
	SafeFile.written = func(path: String) -> void:
		left[0] -= 1
		if left[0] == 0:
			var bytes := FileAccess.get_file_as_bytes(path)
			_put(path, bytes.slice(0, bytes.size() / 2))


func _put(path: String, content: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(content if content is PackedByteArray else str(content).to_utf8_buffer())
	f.close()


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"


## Tout ce que contient un dossier : chemin -> octets.
func _tree(dir: String, rel := "") -> Dictionary:
	var out := {}
	for f in SafeFile.files(dir.path_join(rel)):
		out[rel.path_join(f)] = FileAccess.get_file_as_bytes(dir.path_join(rel).path_join(f))
	for sub in SafeFile.dirs(dir.path_join(rel)):
		if sub != ".verrou":
			out.merge(_tree(dir, rel.path_join(sub)))
	return out


## Ce qui diffère entre deux contenus de dossier.
func _gap(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	for k: String in a:
		if not b.has(k) or b[k] != a[k]:
			out.append(k)
	for k: String in b:
		if not a.has(k):
			out.append("+" + k)
	return out


## Ouvre un monde comme le jeu, sans écran : un serveur, son monde, personne dedans.
func _open(world: String, seed_value: int = 424242) -> GameServer:
	var w := World.new()
	var s := GameServer.new()
	s.world = w
	t.root.add_child(s)
	s.set_physics_process(false)
	s.set_meta("err", s.start(world, seed_value, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false}))
	_open_worlds.append(s)
	return s


func _shut(s: GameServer) -> void:
	_open_worlds.erase(s)
	if is_instance_valid(s):
		var w := s.world
		s.free()
		w.free()


## Un joueur entré, avec son sac.
func _enter(s: GameServer, id: int, nick: String, planks := 0) -> ServerPlayer:
	var p := s.new_player(id, PlayerToken.proof(TOKEN % nick.md5_text().left(6), s.save.uid), nick, {})
	s.players[id] = p
	if planks > 0:
		p.inventory.add(Blocks.PLANKS, planks)
	return p


static func _planks(d: Dictionary) -> int:
	return int((d.get("inventory", {}) as Dictionary).get("waystone:planks", 0))


# --- Écrire ----------------------------------------------------------------------------

func _test_safe_file() -> void:
	var path := _base.path_join("essai.json")
	var old := "l'ancien".to_utf8_buffer()
	var new := "le neuf, plus long".to_utf8_buffer()
	t.check(SafeFile.store(path, old) == OK and _text(path) == "l'ancien" and not FileAccess.file_exists(path + ".tmp"), "écrit, sans rien laisser")
	t.check(SafeFile.read(path) == old and SafeFile.read(path + "x") == null, "relu ; absent : null")
	_calm()
	SafeFile.store(path, old)
	var n := _steps
	t.check(n == 2, "deux gestes : écrire à côté, poser (%s)" % [_seen])
	for k in n:
		_cut(k)
		var err := SafeFile.store(path, new)
		_calm()
		t.check(err != OK and _text(path) == "l'ancien", "coupé au geste %d : l'ancien entier" % k)
		t.check(SafeFile.store(path, new) == OK and _text(path) == "le neuf, plus long" and not FileAccess.file_exists(path + ".tmp"),
			"la fois d'après, il s'écrit")
		SafeFile.store(path, old)
	_fail(1, 3)
	t.check(SafeFile.store(path, new) == OK and _text(path) == "le neuf, plus long", "trois refus de poser (antivirus) : il insiste")
	_fail(1, 99)
	t.check(SafeFile.store(path, old) != OK and _text(path) == "le neuf, plus long" and _text(path + ".tmp") == "l'ancien", "toujours refusé : l'ancien reste, le neuf attend à côté")
	_calm()
	# Windows efface l'ancien avant de poser le neuf : ce « .tmp » est alors le seul bon.
	DirAccess.remove_absolute(path)
	_cut(1)
	SafeFile.store(path, new)
	_calm()
	t.check(_text(path) == "l'ancien", "resté seul en « .tmp », il est posé avant d'être réécrit (%s)" % _text(path))
	_fail(1, 99)
	SafeFile.store(path, old, false)
	t.check(_steps == 2, "pressé : un seul essai (%d gestes)" % _steps)
	_calm()
	var was := _text(path)
	_lose(1)
	t.check(SafeFile.store(path, old + new) != OK and _text(path) == was and not FileAccess.file_exists(path + ".tmp"), "le disque dit « écrit » et n'en garde qu'un bout : l'ancien reste, entier")
	_calm()
	t.check(SafeFile.parse(PackedByteArray([0, 0, 0, 0])) == null and SafeFile.parse("{\"a\": 1}".to_utf8_buffer()) == {"a": 1.0}, "des zéros ne sont pas du JSON")


func _test_safe_dirs() -> void:
	var a := _base.path_join("Un")
	var b := _base.path_join("Deux")
	_put(a.path_join("world.json"), "{}")
	DirAccess.make_dir_absolute(b)
	t.check(SafeFile.move_dir(a, b) == ERR_ALREADY_EXISTS and _text(a.path_join("world.json")) == "{}", "jamais par-dessus un dossier, même vide")
	DirAccess.remove_absolute(b)
	t.check(SafeFile.move_dir(_base.path_join("Rien"), b) == ERR_FILE_NOT_FOUND, "rien à déplacer")
	_fail(0, 4)
	t.check(SafeFile.move_dir(a, b) == OK and _text(b.path_join("world.json")) == "{}" and not DirAccess.dir_exists_absolute(a), "tenu un moment (Explorateur) : il insiste")
	_fail(0, 99)
	t.check(SafeFile.move_dir(b, a) == ERR_BUSY and _text(b.path_join("world.json")) == "{}", "tenu pour de bon : rien n'a bougé")
	_calm()
	t.check(SafeFile.move_dir(b, _base.path_join("DEUX")) == OK, "la casse seule se change")
	b = _base.path_join("DEUX")
	# Un lien vers ailleurs, un fichier caché : tout s'efface, sauf ce qui n'est pas là.
	var mine := _base.path_join("a moi")
	_put(mine.path_join("photo.txt"), "à garder")
	_put(b.path_join(".cache/x"), "1")
	_put(b.path_join("note.json"), "{}")
	var linked := DirAccess.open(b).create_link(ProjectSettings.globalize_path(mine), ProjectSettings.globalize_path(b.path_join("lien"))) == OK
	_calm()
	t.check(SafeFile.erase_tree(b) == OK and not DirAccess.dir_exists_absolute(b), "effacé, cachés compris")
	t.check(_text(mine.path_join("photo.txt")) == "à garder" and _seen.has("effacer note.json") and _seen.find("effacer note.json") == _seen.size() - 2,
		"le lien (%s) n'est pas suivi, la note part en dernier" % linked)


func _test_unwritten() -> void:
	var world := "__essai mondes"
	var s := _open(world)
	var dir := WorldSave.world_dir(world)
	var guest := _enter(s, 7, "Léa", 5)
	s.save.store_player(guest.key, guest.to_dict())
	guest.inventory.add(Blocks.PLANKS, 40)
	_fail(0, 99999)
	t.check(s.save.store_player(guest.key, guest.to_dict()) != OK, "le disque refuse son sac")
	s.players.erase(7)
	var file := dir.path_join(WorldSave.player_file(guest.key))
	t.check(_planks(SafeFile.read_json(file)) == 5, "(sur le disque, celui d'avant)")
	t.check(not s.save.is_player_unreadable(guest.key) and _planks(s.save.load_player(guest.key)) == 45, "revenue tout de suite : ses 45 planches")
	var newcomer := _enter(s, 8, "Tom", 3)
	s.save.store_player(newcomer.key, newcomer.to_dict())
	s.players.erase(8)
	t.check(s.save.player_keys().has(newcomer.key) and not s.save.is_player_unreadable(newcomer.key)
		and _planks(s.save.load_player(newcomer.key)) == 3, "un nouveau venu, jamais écrit : pareil")
	_calm()
	t.check(s.save_all() == OK and s.save.unwritten.is_empty() and _planks(SafeFile.read_json(file)) == 45
		and _planks(SafeFile.read_json(dir.path_join(WorldSave.player_file(newcomer.key)))) == 3, "le disque accepte de nouveau : tout y est")
	# Un chunk refusé n'empêche pas les autres de s'écrire, et sera retenté.
	for i in 3:
		s._set_block(A + Vector3i(i * 40, 0, 0), Blocks.PLANKS)
	_fail(0, 11, "poser") # le premier fichier refuse à chaque essai, le suivant une fois
	var err := s.save.store_chunk_edits(s.world.edits)
	_calm()
	var there := range(3).filter(func(i: int) -> bool:
		return FileAccess.file_exists(dir.path_join(WorldSave.chunk_file(ChunkEdits.chunk_of(A + Vector3i(i * 40, 0, 0))))))
	t.check(err != OK and there == [2], "deux refusés, le troisième écrit (%s)" % [there])
	t.check(s.save_all() == OK and SafeFile.files(dir.path_join("chunks")).size() >= 3, "les deux autres à la sauvegarde suivante")
	var back := dir.path_join(WorldSave.chunk_file(ChunkEdits.chunk_of(A)))
	s._set_block(A, Blocks.AIR) # revenu à l'origine
	_fail(0, 9, "effacer")
	t.check(s.save.store_chunk_edits(s.world.edits) != OK and FileAccess.file_exists(back), "son fichier ne veut pas partir")
	_calm()
	t.check(s.save_all() == OK and not FileAccess.file_exists(back), "il part à la sauvegarde suivante")


func _test_mirror() -> void:
	var world := "__essai mondes"
	var s := _open(world)
	var dir := WorldSave.world_dir(world)
	var me := _enter(s, 1, "Zoé", 12)
	s._set_block(A, Blocks.PLANKS)
	s._set_block(A + Vector3i(40, 0, 0), Blocks.PLANKS)
	s.vehicles.load_save([{"id": 3, "owner_key": me.key, "owner_name": "Zoé", "position": [900.0, 63.65, 900.0], "yaw": 0.5}])
	t.check(s.save_all() == OK, "une première sauvegarde")
	s._set_block(A, Blocks.AIR) # revenu à l'origine : son fichier s'en va
	me.inventory.add(Blocks.PLANKS, 3)
	s.save.store_player(GameServer.LEGACY_HOST_KEY, {"inventory": {"1": 5}})
	t.check(s.save.archive_player(GameServer.LEGACY_HOST_KEY) == OK and s.save.load_player(GameServer.LEGACY_HOST_KEY).is_empty(), "un joueur mis de côté")
	s.save_all()
	var disk := _tree(dir)
	t.check(_gap(s.save.mirror, disk).is_empty(), "le reflet est le disque : %s" % [_gap(s.save.mirror, disk)])
	for f: String in ["world.json", "rafts.json", "vehicles.json", "bases.json", "waystones.json", WorldSave.player_file(me.key), "players/hote.migre.json"]:
		t.check(disk.has(f), "%s y est" % f)
	t.check(not disk.has(WorldSave.chunk_file(ChunkEdits.chunk_of(A))) and disk.has(WorldSave.chunk_file(ChunkEdits.chunk_of(A + Vector3i(40, 0, 0)))),
		"le morceau revenu à l'origine n'est plus là, l'autre si")
	# Un fichier illisible gardé, un « .tmp » repris : le reflet les suit.
	var bases := dir.path_join("bases.json")
	DirAccess.copy_absolute(bases, bases + ".tmp")
	s.save.mirror["bases.json.tmp"] = FileAccess.get_file_as_bytes(bases)
	_put(bases, "{\"next")
	s.save.mirror["bases.json"] = "{\"next".to_utf8_buffer()
	t.check(s.save.load_bases() is Dictionary and _gap(s.save.mirror, _tree(dir)).is_empty() and _text(bases + ".corrompu") == "{\"next",
		"repris de son « .tmp » : %s" % [_gap(s.save.mirror, _tree(dir))])


func _test_token() -> void:
	var session: Node = load("res://core/session.gd").new()
	session.profile = "essai_jeton"
	var path: String = session._profile_path(session.PLAYER_TOKEN_FILE)
	var profile: String = session._profile_path(session.PROFILE_FILE)
	var clean := func() -> void:
		for p: String in [path, path + ".tmp", path + ".copie", path + ".copie.tmp", path + ".corrompu", profile, profile + ".tmp"]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)
	var again := func() -> String: # le jeu relancé
		session._player_token = ""
		session._token_unsaved = false
		return session.get_player_token()
	clean.call()
	var mine: String = session.get_player_token()
	t.check(PlayerToken.is_valid(mine) and _text(path) == mine and _text(path + ".copie") == mine and again.call() == mine, "écrit avec son double, relu")
	DirAccess.remove_absolute(path)
	t.check(again.call() == mine and _text(path) == mine, "perdu : repris de son double")
	_put(path, "")
	t.check(again.call() == mine and _text(path) == mine, "vidé (disque plein, version d'avant) : pareil")
	_put(path, mine.left(9))
	t.check(again.call() == mine and _text(path) == mine, "coupé, mais d'une longueur permise : le plus long est le bon")
	DirAccess.remove_absolute(path + ".copie")
	t.check(again.call() == mine and _text(path + ".copie") == mine, "un jeton d'avant, sans double : il en reçoit un")
	_put(path, "??? illisible")
	DirAccess.remove_absolute(path + ".copie")
	var other: String = again.call()
	t.check(PlayerToken.is_valid(other) and other != mine and _text(path + ".corrompu") == "??? illisible", "illisible et sans double : un neuf, l'ancien gardé à côté")
	clean.call()
	_fail(0, 99999)
	var kept: String = again.call()
	t.check(PlayerToken.is_valid(kept) and _text(path) == "(absent)", "disque plein : un jeton quand même")
	_calm()
	t.check(session.get_player_token() == kept and _text(path) == kept and again.call() == kept, "écrit dès que le disque l'accepte")
	# Profil : la même chose.
	session._nickname = ""
	t.check(session.set_option("vue", "troisieme") == OK and session.set_nickname("Zoé"), "(profil)")
	DirAccess.rename_absolute(profile, profile + ".tmp") # Windows : l'ancien effacé, le neuf pas encore posé
	t.check(session.get_option("vue", "") == "troisieme" and session.set_option("bras", false) == OK and session.get_option("vue", "") == "troisieme"
		and not FileAccess.file_exists(profile + ".tmp"), "profil resté en « .tmp » : repris, rien n'en est perdu")
	DirAccess.remove_absolute(profile)
	_put(profile + ".tmp", "[options]\nvue = {{{")
	t.check(session.get_option("vue", "rien") == "rien" and session.set_option("vue", "premiere") == OK and session.get_option("vue", "") == "premiere",
		"un « .tmp » coupé ne compte pas")
	clean.call()
	session.free()


# --- Un monde ouvert (WorldGuard) ----------------------------------------------------------

const WORLD := "Mon archipel"


## Ce que le serveur dit de ses sauvegardes, dans l'ordre.
func _listen(s: GameServer) -> Array:
	var heard := []
	s.world_taken.connect(func(moved: bool) -> void: heard.append(["repris", moved]))
	s.save_failed.connect(func(_err: Error, taken: bool) -> void: heard.append(["raté", taken]))
	s.save_back.connect(func() -> void: heard.append(["arrangé"]))
	s.backup_failed.connect(func(full: bool) -> void: heard.append(["copie ratée", full]))
	s.mended.connect(func(report: Dictionary) -> void: heard.append(["raccommodé", report["repaired"].keys(), report["lost"]]))
	return heard


## Attend le fil de copie, comme les images suivantes de la partie le feraient.
func _settle(s: GameServer) -> void:
	while s.guard._thread != null:
		OS.delay_msec(5)
		s.guard.tick(0.0)


## Un autre jeu a pris le monde pendant que celui-ci dormait.
func _take_over(dir: String) -> void:
	_put(dir.path_join(".verrou/prise_99/fiche.json"), JSON.stringify({"format": 1, "cle": "autre", "port": 0, "machine": WorldHold.machine(), "libre": false}))


func _copies_of(world: String) -> Array[Dictionary]:
	return WorldBackups.entries(WorldBackups.folder_of(WorldSave.world_dir(world)))


func _files_in(e: Dictionary, world: String) -> Dictionary:
	return WorldBackups.check(WorldBackups.root().path_join(WorldBackups.folder_of(WorldSave.world_dir(world))).path_join(e["id"]))["files"]


func _test_one_game() -> void:
	var dir := WorldSave.world_dir(WORLD)
	var first := _open(WORLD)
	t.check(first.get_meta("err") == OK and first.guard.hold.is_mine() and first.save.mirror.has("world.json"), "ouvert et tenu")
	first.save_all()
	var there := _tree(dir)
	var second := _open(WORLD)
	t.check(second.get_meta("err") != OK and second.start_error == WorldTexts.WHY_OPEN_ELSEWHERE % WORLD and second.save == null, "la seconde fois, refusé : %s" % second.start_error)
	_shut(second)
	t.check(first.guard.hold.is_mine() and _gap(there, _tree(dir)).is_empty() and first.save_all() == OK, "le premier n'a rien senti")
	_shut(first)
	t.check(WorldHold.look(dir) == WorldHold.Found.FREE, "refermé : rendu")
	second = _open(WORLD)
	t.check(second.get_meta("err") == OK and second.save.world_seed == 424242, "il se rouvre")
	second.shutdown()
	t.check(WorldHold.look(dir) == WorldHold.Found.FREE and second.guard.hold == null, "retour au menu : rendu")
	_shut(second)
	# Un monde choisi dans la liste, parti entre-temps : pas d'autre monde à sa place.
	var gone := GameServer.new()
	gone.world = World.new()
	t.root.add_child(gone)
	_open_worlds.append(gone)
	t.check(gone.start("Parti", 1, WS.RULES_DEFAULT, false, {}, true) != OK and gone.start_error == WorldTexts.WHY_GONE % "Parti"
		and not DirAccess.dir_exists_absolute(WorldSave.world_dir("Parti")), "parti : dit, rien de créé")
	# Mondes des outils et des tests : comme avant, ni prise ni copie.
	var tool_world := _open("__outil")
	var again := _open("__outil")
	t.check(again.get_meta("err") == OK and again.guard == null and not DirAccess.dir_exists_absolute(WorldSave.world_dir("__outil/.verrou"))
		and not FileAccess.file_exists(WorldSave.world_dir("__outil/copies.json")), "les mondes « __ » n'ont rien de tout cela")
	_shut(again)
	_shut(tool_world)


## Une partie, comme le jeu l'ouvre ; rend ce que dit le menu quand elle lui rend la main.
func _told_at_menu(once_open: Callable) -> String:
	var session: Node = t.root.get_node("Session")
	session.must_exist = true
	session.start_solo(WORLD, null, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false})
	var game: Node = load("res://scenes/game.tscn").instantiate()
	t.root.add_child(game)
	t.current_scene = game
	if game.server.is_running():
		once_open.call()
	var start := Time.get_ticks_msec()
	while (t.current_scene == null or t.current_scene == game or not t.current_scene.is_node_ready()) and Time.get_ticks_msec() - start < 20_000:
		await t.process_frame
	var said := "(toujours en partie)"
	if t.current_scene != null and t.current_scene != game:
		said = (t.current_scene.get_node("%Status") as Label).text
	t.unload_current_scene()
	session.stop()
	t.check(not session.must_exist and not session.force_open and not session.claim_local, "ce qui valait pour cette ouverture est oublié")
	return said


func _test_at_menu() -> void:
	var dir := WorldSave.world_dir(WORLD)
	_peek_open(WORLD)
	var other := WorldHold.take(dir)
	var said := await _told_at_menu(Callable())
	t.check(said == WorldTexts.WHY_OPEN_ELSEWHERE % WORLD and other.is_mine(), "ouvert ailleurs : « %s »" % said)
	other.release()
	said = await _told_at_menu(_take_over.bind(dir))
	t.check(said == WorldTexts.TAKEN_OVER % WORLD, "repris en pleine partie : « %s »" % said)
	t.check(_copies_of(WORLD).any(func(e: Dictionary) -> bool: return e["why"] == WorldBackups.CUT), "et sa partie est dans une copie")


## Ouvre et referme un monde sans le jouer (rapide) ; rend [refus, monde].
func _peek_open(world: String, must_exist := false, heard := []) -> Array:
	var s := GameServer.new()
	s.backup_failed.connect(func(full: bool) -> void: heard.append(full))
	var guard := WorldGuard.for_world(s, world)
	var refusal := guard.open(world, must_exist)
	var save: WorldSave = null
	if refusal.is_empty():
		save = WorldSave.load_or_create(world, 7, WS.RULES_DEFAULT, guard)
		if save == null:
			refusal = WorldSave.last_open_error
		guard.close(save != null)
	s.free()
	return [refusal, save]


func _test_opening() -> void:
	var dir := WorldSave.world_dir(WORLD)
	t.check(_peek_open(WORLD)[0] == "" and _text(dir.path_join("world.json")).contains("\"7\""), "un monde neuf")
	t.check(_copies_of(WORLD).is_empty(), "sans copie : il n'y a rien à copier")
	_put(dir.path_join("mods/x.dat"), "inconnu")
	var before := _tree(dir)
	_peek_open(WORLD, true)
	var c := _copies_of(WORLD)
	t.check(c.size() == 1 and c[0]["why"] == WorldBackups.VERSION and _gap(_files_in(c[0], WORLD), before).is_empty(), "rouvert : copié tel qu'il était, avant toute écriture, l'inconnu compris")
	_peek_open(WORLD, true)
	t.check(_copies_of(WORLD).size() == 1, "rien n'a changé : pas d'autre copie")
	_put(dir.path_join("bases.json"), "{\"next_id\": 1, \"bases\": []}")
	_peek_open(WORLD, true)
	t.check(_copies_of(WORLD).size() == 2 and _copies_of(WORLD)[0]["why"] == WorldBackups.OPENED, "autre chose dedans : une copie d'ouverture")
	var twin: String = WorldShelf.make_double(WORLD)["name"]
	_peek_open(twin, true)
	t.check(_copies_of(twin).size() == 1 and _copies_of(twin)[0]["why"] == WorldBackups.OPENED, "la première d'un double fait par ce jeu ne se dit pas « avant la mise à jour » (%s)" % [_copies_of(twin).map(func(e: Dictionary) -> String: return e["why"])])
	# Copies impossibles : on joue quand même, et c'est dit.
	_put(dir.path_join("bases.json"), "{\"next_id\": 2, \"bases\": []}")
	var copies := WorldBackups.root()
	SafeFile.probe = func(_what: String, path: String) -> Error: return ERR_FILE_CANT_WRITE if path.begins_with(copies) else OK
	var heard := []
	t.check(_peek_open(WORLD, true, heard)[0] == "" and heard.size() == 1 and _copies_of(WORLD).size() == 2, "copie impossible : ouvert quand même, dit une fois (%s)" % [heard])
	_calm()
	# Rien ne s'écrit nulle part : il ne s'ouvre pas, et rien n'a changé.
	before = _tree(dir)
	_fail(0, 99999)
	t.check(_peek_open(WORLD, true)[0] == WorldTexts.NO_ROOM % WORLD and _peek_open("Neuf")[0] == WorldTexts.NO_ROOM % "Neuf", "disque plein : dit")
	_calm()
	t.check(_gap(before, _tree(dir)).is_empty() and not DirAccess.dir_exists_absolute(WorldSave.world_dir("Neuf")), "rien n'a changé, rien de créé")
	SafeFile.probe = func(_what: String, path: String) -> Error: return ERR_FILE_CANT_WRITE if path.contains("world.json") else OK
	t.check(_peek_open("Neuf")[0] == WorldTexts.NO_ROOM % "Neuf" and not DirAccess.dir_exists_absolute(WorldSave.world_dir("Neuf")), "un monde qui n'a pas pu naître ne laisse pas son dossier")
	_calm()
	# Abîmé, sans copie : refusé, rien de réécrit, et il n'en naît pas un autre à sa place.
	_put(WorldSave.world_dir("Triste/world.json"), "abîmé")
	_put(WorldSave.world_dir("Triste/chunks/0_0_0.bin"), "x")
	t.check(_peek_open("Triste")[0] == WorldTexts.UNREADABLE % "Triste" and _text(WorldSave.world_dir("Triste/world.json")) == "abîmé", "abîmé, sans copie : refusé, laissé")
	DirAccess.remove_absolute(WorldSave.world_dir("Triste/world.json"))
	t.check(_peek_open("Triste")[0] == WorldTexts.UNREADABLE % "Triste" and not FileAccess.file_exists(WorldSave.world_dir("Triste/world.json")), "world.json disparu : pas un monde neuf par-dessus")
	# Un dossier vide garde les traces d'un autre monde du même nom : elles ne sont pas au neuf.
	_put(WorldSave.world_dir("Vide/copies.json"), "{\"format\": 1, \"dossier\": \"Vide~1\"}")
	_put(WorldSave.world_dir("Vide/world.json.tmp"), "{\"se")
	_peek_open("Vide")
	t.check(WorldSave.exists("Vide") and WorldBackups.folder_of(WorldSave.world_dir("Vide")) != "Vide~1", "un monde neuf n'hérite pas des copies d'un autre")
	# Coupé à chaque geste de l'ouverture, d'un monde neuf ou d'un monde qui existe.
	for fresh: bool in [true, false]:
		SafeFile.erase_tree(dir)
		if not fresh:
			_peek_open(WORLD)
			_put(dir.path_join("mods/x.dat"), "inconnu")
		_calm()
		_peek_open(WORLD)
		var n := _steps
		var bad := []
		for k in n:
			SafeFile.erase_tree(dir)
			if not fresh:
				_calm()
				_peek_open(WORLD)
				_put(dir.path_join("mods/x.dat"), "inconnu")
			_cut(k)
			_peek_open(WORLD)
			_calm()
			SafeFile.erase_tree(dir.path_join(".verrou")) # le jeu est mort : ce port n'écoute plus
			WorldShelf._landed.clear()
			WorldShelf.repair()
			var again := _peek_open(WORLD, not fresh)
			if again[0] != "" or (again[1] as WorldSave).world_seed != 7 or (not fresh and _text(dir.path_join("mods/x.dat")) != "inconnu"):
				bad.append([k, again[0]])
		t.check(n > 5 and bad.is_empty(), "%s, coupé à chacun des %d gestes : il se rouvre entier %s" % ["monde neuf" if fresh else "monde connu", n, bad])


func _test_taken() -> void:
	var dir := WorldSave.world_dir(WORLD)
	for how: String in ["un autre jeu l'a pris", "une version sans verrou l'a ouvert", "pris au geste 2 d'une sauvegarde",
			"pris au geste 3 d'une sauvegarde", "pris au geste 7 d'une sauvegarde", "dossier déplacé", "copie impossible d'abord"]:
		SafeFile.erase_tree(dir)
		var s := _open(WORLD)
		var heard := _listen(s)
		var zoe := _enter(s, 1, "Zoé", 12)
		s._set_block(A, Blocks.PLANKS)
		s.save_all()
		_settle(s) # sa première copie se fait dans un fil : ses gestes ne se comptent pas ici
		s._set_block(A + Vector3i(40, 0, 0), Blocks.PLANKS)
		zoe.inventory.add(Blocks.PLANKS, 30)
		var moved := how.begins_with("dossier")
		if how.begins_with("une version"):
			_put(dir.path_join("world.json"), _text(dir.path_join("world.json")).replace("\"last_played_at\"", "\"jamais vu\": 1,\n\"last_played_at\""))
		elif moved:
			DirAccess.rename_absolute(dir, dir + " ailleurs")
		elif not how.begins_with("pris au"):
			_take_over(dir)
		var there := _tree(dir)
		var late := [""] # le fichier qui s'écrivait à cet instant se finit : prendre de force l'attend
		if how.begins_with("pris au"):
			_calm()
			SafeFile.probe = func(_what: String, path: String) -> Error:
				_steps += 1
				if _steps == how.get_slice(" ", 3).to_int():
					_take_over(dir)
					there.merge(_tree(dir), true)
					late[0] = path.trim_prefix(dir + "/").trim_suffix(SafeFile.TMP)
				return OK
			Engine.print_error_messages = false
			s.save_all()
			Engine.print_error_messages = true
			_calm()
		elif moved:
			s.guard.tick(1.0)
			t.check(heard.is_empty(), "%s : on attend un peu" % how)
			s.guard.hold._gone_since -= WS.HOLD_GONE_MS
			s.guard.tick(1.0)
		elif how.begins_with("copie"):
			var copies := WorldBackups.root()
			SafeFile.probe = func(_what: String, path: String) -> Error: return ERR_FILE_CANT_WRITE if path.begins_with(copies) else OK
			s.guard.tick(1.0)
			t.check(heard == [["raté", true]] and s.save.dry, "%s : dit, on ne part pas" % how)
			_calm()
			s.save_all()
		else:
			s.guard.tick(1.0)
		t.check(heard.has(["repris", moved]) and heard.size() == (2 if how.begins_with("copie") else 1), "%s : %s" % [how, heard])
		s._set_block(A + Vector3i(80, 0, 0), Blocks.PLANKS)
		s.save_all()
		_shut(s)
		var now := _tree(dir)
		for state: Dictionary in [there, now]:
			state.erase(late[0])
			state.erase(late[0] + SafeFile.TMP)
		t.check(_gap(there, now).is_empty(), "%s : plus un octet n'y va %s" % [how, _gap(there, now)])
		var home := WorldBackups.folder_of(dir if not moved else dir + " ailleurs") # celles de ce monde, même neuf
		var cut := {}
		for e in WorldBackups.entries(home):
			if e["why"] == WorldBackups.CUT:
				cut = WorldBackups.check(WorldBackups.root().path_join(home).path_join(e["id"]))["files"]
		t.check(cut.has(WorldSave.chunk_file(ChunkEdits.chunk_of(A + Vector3i(40, 0, 0)))) and cut.has("waystones.json")
			and _planks(SafeFile.parse(cut.get(WorldSave.player_file(zoe.key), PackedByteArray()))) == 42, "%s : le dernier bloc et le sac sont dans la copie" % how)
		for d: String in [WorldBackups.root(), dir + " ailleurs"]:
			SafeFile.erase_tree(d)


func _test_play() -> void:
	var dir := WorldSave.world_dir(WORLD)
	var s := _open(WORLD)
	var heard := _listen(s)
	var zoe := _enter(s, 1, "Zoé", 12)
	s.save_all()
	_settle(s)
	t.check(_copies_of(WORLD).size() == 1, "au début, sa première copie")
	s._set_block(A, Blocks.PLANKS)
	s.guard._played = WS.BACKUP_INTERVAL
	s.save_all()
	s._set_block(A, Blocks.AIR) # pendant que le fil écrit
	s.save_all()
	_settle(s)
	var c := _copies_of(WORLD)
	t.check(c.size() == 2 and c[0]["why"] == WorldBackups.PLAYED and _files_in(c[0], WORLD).has(WorldSave.chunk_file(ChunkEdits.chunk_of(A)))
		and heard.is_empty(), "après une demi-heure de jeu, une copie d'un seul instant")
	# Le disque refuse, puis accepte.
	Engine.print_error_messages = false
	_fail(0, 99999)
	SafeFile.probe = func(_what: String, _path: String) -> Error: return ERR_FILE_CANT_WRITE
	zoe.inventory.add(Blocks.PLANKS, 30)
	var failed := s.save_all() != OK and s.save_all() != OK
	var once := heard.duplicate()
	s.guard._told_at -= int(WS.SAVE_FAILED_REMINDER * 1000.0)
	s.save_all()
	_calm()
	Engine.print_error_messages = true
	t.check(failed and once == [["raté", false]], "enregistrement raté : dit une fois (%s)" % [once])
	t.check(heard.size() == 2, "rappelé plus tard")
	t.check(s.save_all() == OK and heard.back() == ["arrangé"] and _planks(SafeFile.read_json(dir.path_join(WorldSave.player_file(zoe.key)))) == 42, "arrangé : dit, et tout y est")
	# On s'en va alors que le monde ne prend plus rien : la partie est gardée à côté.
	zoe.inventory.add(Blocks.PLANKS, 8)
	SafeFile.probe = func(_what: String, path: String) -> Error: return ERR_FILE_CANT_WRITE if path.begins_with(dir) else OK
	Engine.print_error_messages = false
	s.save_all()
	_shut(s)
	_calm()
	Engine.print_error_messages = true
	c = _copies_of(WORLD)
	t.check(c[0]["why"] == WorldBackups.CUT and _planks(SafeFile.parse(_files_in(c[0], WORLD)[WorldSave.player_file(zoe.key)])) == 50, "parti sans pouvoir enregistrer : tout est dans une copie")
	# Un morceau et le sac abîmés : repris, et dits au joueur dès la première image.
	_put(dir.path_join(WorldSave.player_file(zoe.key)), PackedByteArray([0, 0, 0]))
	_put(dir.path_join("chunks/3_3_3.bin"), PackedByteArray([0]))
	s = _open(WORLD)
	heard = _listen(s)
	s.guard.tick(0.1)
	var me := WorldSave.player_file(zoe.key)
	t.check(heard == [["raccommodé", [me], ["chunks/3_3_3.bin"]]] and _planks(s.save.load_player(zoe.key)) >= 12, "raccommodé : %s" % [heard])
	t.check(WorldTexts.mended(s.guard.mended, WORLD, me).begins_with("Ton sac") and WorldTexts.mended(s.guard.mended, WORLD, "").contains("Un petit morceau"), "dit : %s" % WorldTexts.mended(s.guard.mended, WORLD, me))
	t.check(WorldTexts.mended({"repaired": {}, "lost": ["chunks/3_3_3.bin"]}, WORLD, me) == WorldTexts.LOST_LAND % WORLD and WorldTexts.mended({"repaired": {}, "lost": []}, WORLD, me) == "", "perdu, ou rien")
	_shut(s)


func _test_mended_plays() -> void:
	var dir := WorldSave.world_dir(WORLD)
	var s := _open(WORLD)
	var zoe := _enter(s, 1, "Zoé", 12)
	s._set_block(A, Blocks.PLANKS)
	s.vehicles.load_save([{"id": 3, "owner_key": zoe.key, "owner_name": "Zoé", "position": [900.0, 63.65, 900.0], "yaw": 0.5}])
	s.save_all()
	_shut(s)
	s = _open(WORLD) # sa copie d'ouverture : hier
	zoe = s.new_player(1, PlayerToken.proof(TOKEN % "encore", s.save.uid), "Zoé", {})
	s.players[1] = zoe
	s._set_block(A + Vector3i(1, 0, 0), Blocks.PLANKS)
	s._set_block(A + Vector3i(40, 0, 0), Blocks.PLANKS) # un morceau que la copie n'a pas
	zoe.inventory.add(Blocks.PLANKS, 30)
	s.vehicles.load_save([{"id": 3, "owner_key": zoe.key, "owner_name": "Zoé", "position": [910.0, 63.65, 900.0], "yaw": 0.5}])
	s.save_all()
	_shut(s)
	var whole := _tree(dir)
	var copies := WorldBackups.root().path_join(WorldBackups.folder_of(dir))
	var yesterday := SafeFile.files(copies)
	for rel: String in ["world.json", "rafts.json", "vehicles.json", "bases.json", "waystones.json", WorldSave.player_file(zoe.key), WorldSave.chunk_file(ChunkEdits.chunk_of(A))]:
		for f: String in _tree(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		for f in SafeFile.files(copies):
			if not yesterday.has(f): # celles que ces essais ont faites depuis
				DirAccess.remove_absolute(copies.path_join(f))
		for f: String in whole:
			_put(dir.path_join(f), whole[f])
		_put(dir.path_join(rel), PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0]))
		s = _open(WORLD)
		if s.get_meta("err") != OK:
			t.check(false, "%s : « %s »" % [rel, s.start_error])
			_shut(s)
			continue
		t.check(s.guard.mended["repaired"].keys() == [rel] and s.guard.mended["lost"].is_empty(), "%s : %s" % [rel, s.guard.mended])
		zoe = s.new_player(1, PlayerToken.proof(TOKEN % "encore", s.save.uid), "Zoé", {})
		s.players[1] = zoe
		t.check(s.world.edits.get_block(A) == Blocks.PLANKS and s.world.edits.get_block(A + Vector3i(40, 0, 0)) == Blocks.PLANKS
			and zoe.inventory.get_count(Blocks.PLANKS) == (12 if rel == WorldSave.player_file(zoe.key) else 42)
			and s.vehicles.rafts.size() == 1 and s.waystone_keeper.state.stones.size() >= 20 and s.save.world_seed == 424242, "%s : tout y est" % rel)
		t.check(s.save_all() == OK and WorldMend.hurt(WorldBackups.read_all(dir)).is_empty(), "%s : il se joue et s'enregistre" % rel)
		_shut(s)


func _test_whose_bag() -> void:
	var s := _open("__essai mondes")
	var here := PlayerToken.proof(TOKEN % "autre0", s.save.uid)
	var other := PlayerToken.proof(TOKEN % "encore", s.save.uid)
	var zoe := _enter(s, 1, "Zoé", 12)
	s.save.store_player(zoe.key, zoe.to_dict())
	s.players.erase(1)
	var join := func(peer: int, proof: String) -> String: return s.check_join(peer, WS.PROTOCOL_VERSION, proof, "Zoé")
	t.check(join.call(1, here) == "" and join.call(2, other) != "", "monde apporté d'un autre ordinateur : son sac est à celui qui l'ouvre, pas à un invité")
	var back := s.new_player(1, here, "Zoé", {})
	s.save.store_player(back.key, back.to_dict())
	t.check(_planks(s.save.load_player(back.key)) == 12 and join.call(1, here) == "" and s.save.load_player(back.key)["proof"] == here, "il le reprend, et le sac est à cet ordinateur maintenant")
	s.save.had_guests = true
	t.check(join.call(1, other) != "", "d'autres y ont joué : ce n'est peut-être pas lui")
	s.claim_local = true
	t.check(join.call(1, other) == "" and join.call(2, other) != "", "« c'est moi » : pour lui seul")
