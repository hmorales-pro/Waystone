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
var _open_worlds: Array = []


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	_add("un fichier s'écrit en entier ou pas du tout, à chaque geste coupé ou refusé", _test_safe_file)
	_add("un dossier se déplace sans jamais en recouvrir un autre, s'efface sans suivre un lien", _test_safe_dirs)
	_add("ce que le disque refuse est gardé et réécrit : le sac d'un invité parti, un chunk sur trois", _test_unwritten)
	_add("le reflet d'un monde est le disque, à l'octet, après une vraie partie", _test_mirror)
	_add("le jeton du joueur a un double ; profil et jeton coupés se retrouvent", _test_token)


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
	_steps = 0
	_cut_at = -1
	_fail_from = -1
	_fail_count = 0
	_only = ""
	_seen = []
	SafeFile.probe = _on_step
	SafeFile.written = Callable()


func _on_step(what: String, path: String) -> Error:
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
	SafeFile.written = func(path: String) -> void:
		n -= 1
		if n == 0:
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
