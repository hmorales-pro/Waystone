extends "res://tests/world_shelf_tests.gd"
## Tests des mondes quand le reste va mal : courant coupé, lien et monde abîmés ensemble,
## noms et liens que d'autres systèmes refusent, valeurs du mauvais genre, disque plein.
## Outils : world_files_tests.gd et world_shelf_tests.gd.

const EVENING := "2026-12-24T20:14:09"


func run() -> void:
	_add("courant coupé après un retour en arrière : le monde d'avant reprend sa place", _test_power)
	_add("courant coupé pendant un retour en arrière, à chaque geste", _test_power_each_step)
	_add("courant coupé après un double, ou un monde neuf : l'original est intact", _test_power_double)
	_add("courant coupé, le monde renommé avant ou après son retour en arrière : il garde son nom", _test_power_renamed)
	_add("courant coupé en jouant, après un retour en arrière : la partie jouée reste", _test_played_on)
	_add("world.json et copies.json abîmés ensemble : ses copies se retrouvent, jamais celles d'un autre", _test_lost_links)
	_add("noms qu'un autre système refuserait, dossiers posés ailleurs par un lien", _test_odd_names)
	_add("une valeur du mauvais genre n'arrête ni la liste, ni l'ouverture", _test_odd_values)
	_add("vider la corbeille : seulement ce qu'on a montré, et même disque plein", _test_bin_named)
	_add("un geste en cours ne passe pas pour un monde disparu", _test_meanwhile)
	_add("effacer un double fait à la main ne touche jamais aux copies de l'original, même au chantier", _test_double_erased)
	_add("un jeu figé n'écrit plus rien, même au milieu d'un fichier", _test_frozen)
	_add("la première partie d'un monde laisse une copie", _test_first_copy)
	_add("après un retour en arrière, la dernière partie reste celle d'aujourd'hui", _test_played_at)
	_add("noms libres, heure dans la liste, reste de la corbeille", _test_said)


# --- Courant coupé -------------------------------------------------------------------------

func _files_under(dir: String) -> Array:
	return _tree(dir).keys().map(func(rel: String) -> String: return dir.path_join(rel))


## Ce que laisse une coupure de courant : les renommages sont faits ; de ce qu'on venait
## d'écrire, il reste des zéros, ou rien (`empty`).
func _lose_power(paths: Array, empty := false) -> void:
	for path: String in paths:
		var bytes := PackedByteArray()
		bytes.resize(0 if empty else FileAccess.get_file_as_bytes(path).size())
		_put(path, bytes)


func _before_return(world := HERE) -> String:
	return WorldBackups.root().path_join("A~1").path_join(WorldShelf.copies(world)[0]["id"])


func _test_power() -> void:
	WorldHold.tick_ms = 1
	var home := WorldSave.world_dir(HERE)
	var lost := {
		"tout, sa copie et la note": func(_rel: String, _i: int) -> bool: return true,
		"un fichier sur deux": func(_rel: String, i: int) -> bool: return i % 2 == 0,
		"world.json": func(rel: String, _i: int) -> bool: return rel == "world.json",
		"un morceau de pays": func(rel: String, _i: int) -> bool: return rel.begins_with("chunks/"),
		"un sac": func(rel: String, _i: int) -> bool: return rel.begins_with("players/"),
	}
	for what: String in lost:
		for empty: bool in [false, true]:
			_set_scene()
			_calm()
			t.check(WorldShelf.go_back(HERE, YESTERDAY)["ok"] and WorldBackups.read_all(home) == _world("hier"), "(revenu)")
			var rels := _tree(home).keys()
			var gone := rels.filter(func(rel: String) -> bool: return (lost[what] as Callable).call(rel, rels.find(rel))).map(func(rel: String) -> String: return home.path_join(rel))
			if gone.size() == rels.size():
				gone.append_array([_before_return(), WorldShelf.yard().path_join(WorldShelf._jobs()[0]).path_join("note.json")])
			_lose_power(gone, empty)
			_relaunch()
			t.check(WorldBackups.read_all(home) == _world("moi") and WorldShelf.list().size() == 2 and WorldShelf.bin().size() == 1 and _yard_is_quiet(),
				"perdu : %s (%s) : le monde d'aujourd'hui est revenu %s" % [what, "vide" if empty else "zéros", _shown()])
			t.check(WorldShelf.copies(HERE).any(func(c: Dictionary) -> bool: return c["id"] == YESTERDAY and c["readable"]), "et la copie d'hier attend toujours")
	# Arrivé jusqu'au disque : il reste, et celui d'avant ne pèse plus rien une heure après.
	_set_scene()
	WorldShelf.go_back(HERE, YESTERDAY)
	t.check(WorldShelf._jobs().size() == 1 and not WorldShelf.is_unfinished(), "en attendant : rien à faire, rien à dire")
	_relaunch()
	t.check(WorldBackups.read_all(home) == _world("hier") and WorldShelf._jobs().size() == 1, "relancé tout de suite : le même monde")
	_much_later()
	t.check(WorldBackups.read_all(home) == _world("hier") and _yard_is_quiet() and WorldShelf.bin().size() == 1 and _mark_of(_world("moi")) in _copied_marks()
		and WorldBackups.folder_of(home) == "A~1" and WorldShelf.copies(HERE).size() == 2, "plus tard : rangé, copies intactes %s" % [_shown()])
	# Le monde est arrivé, pas sa copie : celui d'avant va à la corbeille.
	_set_scene()
	WorldShelf.go_back(HERE, YESTERDAY)
	_lose_power([_before_return()])
	_relaunch()
	t.check(WorldBackups.read_all(home) == _world("hier") and _marks([[], _shown()[1]]).has(_mark_of(_world("moi"))) and _yard_is_quiet(), "sa copie perdue : il est à la corbeille %s" % [_shown()])
	# On y a joué : un fichier abîmé ne ramène plus le monde d'avant.
	_set_scene()
	WorldShelf.go_back(HERE, YESTERDAY)
	_put(home.path_join("chunks/0_0_0.bin"), _world("joué depuis")["chunks/0_0_0.bin"])
	_lose_power([home.path_join("bases.json")])
	var played := _tree(home)
	_relaunch()
	t.check(_tree(home) == played and WorldShelf._jobs().size() == 1, "joué depuis : il reste, le raccommodage fera le reste")
	# La copie avait déjà ce trou : ce n'est pas la coupure.
	_set_scene()
	var holed := _world("hier")
	holed["bases.json"] = PackedByteArray([0, 0, 0])
	WorldBackups.pack(holed, WorldBackups.root().path_join("A~1").path_join(YESTERDAY), WorldBackups.describe(holed, HERE, WorldBackups.OPENED), 0)
	WorldShelf.go_back(HERE, YESTERDAY)
	_relaunch()
	t.check(WorldBackups.read_all(home) == holed, "un trou que la copie avait déjà : le retour tient")
	# Ouvert dans une autre fenêtre : on n'y touche pas.
	_set_scene()
	WorldShelf.go_back(HERE, YESTERDAY)
	_lose_power([home.path_join("bases.json")])
	var other := WorldHold.take(home)
	_busy.append(other)
	_relaunch()
	t.check(other.is_mine() and WorldShelf._jobs().size() == 1 and FileAccess.file_exists(home.path_join("world.json")), "ouvert ailleurs : il ne bouge pas")
	other.release()
	# Deux retours dans la même minute : le second se défait, puis le premier.
	_set_scene()
	WorldShelf.go_back(HERE, YESTERDAY)
	WorldShelf.go_back(HERE, WorldShelf.copies(HERE)[0]["id"])
	var last := WorldShelf.yard().path_join(WorldShelf._jobs()[0])
	t.check(WorldShelf._jobs().size() == 2 and WorldBackups.read_all(last.path_join("ancien")) == _world("hier"), "(le dernier d'abord : %s)" % [WorldShelf._jobs()])
	_lose_power(_files_under(home) + _files_under(last))
	_relaunch()
	t.check(WorldBackups.read_all(home) == _world("moi") and _yard_is_quiet(), "deux retours : revenu au monde d'aujourd'hui %s" % [_shown()])
	WorldHold.tick_ms = WS.HOLD_TICK_MS


static func _mark_of(files: Dictionary) -> String:
	return WorldBackups.print_of(files).left(8)


## Tout ce qui s'est écrit depuis le début du geste est perdu, où que la coupure tombe.
func _test_power_each_step() -> void:
	WorldHold.tick_ms = 1
	WorldHold.patience_ms = 50
	var home := WorldSave.world_dir(HERE)
	_set_scene()
	_calm()
	WorldShelf.go_back(HERE, YESTERDAY)
	var n := _steps
	var bad := []
	for k in n + 1:
		_set_scene()
		_cut(k)
		WorldShelf.go_back(HERE, YESTERDAY)
		_calm()
		var new := _files_under(home) if DirAccess.dir_exists_absolute(home) and _mark(home) != _mark_of(_world("moi")) else []
		new += _files_under(WorldShelf.yard()).filter(func(p: String) -> bool: return not p.contains("/ancien/"))
		new += _files_under(WorldBackups.root()).filter(func(p: String) -> bool: return not p.ends_with(YESTERDAY) and not p.ends_with("x.zip"))
		_lose_power(new)
		_relaunch()
		if WorldBackups.read_all(home) != _world("moi") or _shown()[0].size() != 2 or _shown()[1].size() != 1 or not _yard_is_quiet():
			bad.append([k, _shown(), WorldShelf._jobs()])
	t.check(n > 20 and bad.is_empty(), "%d coupures : toujours le monde d'aujourd'hui %s" % [n + 1, bad])
	WorldHold.tick_ms = WS.HOLD_TICK_MS
	WorldHold.patience_ms = WS.HOLD_ANSWER_WAIT_MS


func _test_power_double() -> void:
	_set_scene()
	var twin := WorldSave.world_dir(WorldShelf.make_double(HERE)["name"])
	_lose_power(_files_under(twin))
	t.check(WorldShelf.entry(twin.get_file()).is_empty(), "un double vidé n'est pas un monde")
	_relaunch()
	t.check(not DirAccess.dir_exists_absolute(twin) and WorldBackups.read_all(WorldSave.world_dir(HERE)) == _world("moi") and WorldShelf.copies(HERE).size() == 1, "il s'en va, l'original n'a rien %s" % [_shown()])
	# Vidé, mais ses copies le referaient : il reste, et s'ouvrira.
	_lose_power(_files_under(WorldSave.world_dir(HERE)))
	_relaunch()
	t.check(WorldShelf.entry(HERE).get("mend", false), "un monde vidé qui a des copies reste dans la liste : %s" % [WorldShelf.entry(HERE)])
	# Un seul fichier qui dit encore quelque chose, et le dossier reste.
	_lay(WorldSave.world_dir("Presque"), {"world.json": PackedByteArray([0, 0]), "notes.txt": "à moi".to_utf8_buffer()})
	_relaunch()
	t.check(DirAccess.dir_exists_absolute(WorldSave.world_dir("Presque")), "un fichier du joueur : on ne touche à rien")


func _test_power_renamed() -> void:
	WorldHold.tick_ms = 1
	const NEW := "Archipel de Zoé"
	var home := WorldSave.world_dir(NEW)
	for how: String in ["renommé, puis revenu", "revenu, puis renommé", "revenu, renommé, et un autre monde a pris l'ancien nom"]:
		for half: bool in [false, true]:
			_set_scene()
			var first := how.begins_with("renommé")
			if first:
				WorldShelf.rename(HERE, NEW)
			WorldShelf.go_back(NEW if first else HERE, YESTERDAY)
			if not first:
				WorldShelf.rename(HERE, NEW)
			var third := how.contains("autre")
			if third:
				_lay(WorldSave.world_dir(HERE), _world("autre"))
			var lost := _files_under(home)
			if half: # la moitié du monde est arrivée, pas sa copie
				lost = lost.filter(func(p: String) -> bool: return lost.find(p) % 2 == 0)
			_lose_power(lost + [_before_return(NEW), WorldShelf.yard().path_join(WorldShelf._jobs()[0]).path_join("note.json")])
			_relaunch()
			t.check(WorldBackups.read_all(home) == _world("moi") and _shown()[0].size() == (3 if third else 2) and _shown()[1].size() == 1 and _yard_is_quiet(),
				"%s%s : le monde d'aujourd'hui, sous son nom %s" % [how, " (à moitié)" if half else "", _shown()])
			t.check(not third or WorldBackups.read_all(WorldSave.world_dir(HERE)) == _world("autre"), "l'autre n'a pas bougé")
	# Jeté, un autre du même nom, renommé à son tour : ce retour-là ne le regarde pas.
	_set_scene()
	WorldShelf.go_back(HERE, YESTERDAY)
	WorldShelf.throw_away(HERE)
	_lay(WorldSave.world_dir(HERE), _world("autre"))
	WorldShelf.rename(HERE, NEW)
	t.check(WorldShelf._said(WorldShelf.yard().path_join(WorldShelf._jobs()[0]), "nom") == HERE, "un autre monde du même nom n'emporte pas le retour du premier")
	WorldHold.tick_ms = WS.HOLD_TICK_MS


## De vraies parties. Hier : un bloc ; aujourd'hui : deux ; et l'on revient à hier.
func _test_played_on() -> void:
	WorldHold.tick_ms = 1
	var turn := 0
	for how: String in ["promené, sans poser un bloc", "bâti en deux petites parties", "à peine rouvert, rien n'était arrivé"]:
		turn += 1
		var name := "Monde %d" % turn
		var dir := WorldSave.world_dir(name)
		for i in 2:
			var old := _open(name)
			_enter(old, 1, "Zoé", 5)
			old._set_block(A + Vector3i(i, 0, 0), Blocks.PLANKS)
			old.save_all()
			_settle(old)
			_shut(old)
		var today: Dictionary = WorldBackups.read_all(dir)
		var before := _files_under(WorldBackups.root())
		t.check(WorldShelf.go_back(name, _copy_with(name, A, A + Vector3i(1, 0, 0)))["ok"] and _blocks(name) == [true, false, false], "(revenu à hier)")
		var s := _open(name)
		var zoe := _enter(s, 1, "Zoé", 200)
		if how.begins_with("promené"):
			s.guard._played = WS.BACKUP_LANDED_AFTER
			s.save_all()
		elif how.begins_with("bâti"):
			s._set_block(A + Vector3i(2, 0, 0), Blocks.PLANKS)
			s.save_all()
			_settle(s)
			_shut(s)
			s = _open(name)
			zoe = _enter(s, 1, "Zoé", 1)
		zoe.position += Vector3(5, 0, 0)
		var last: Array = []
		SafeFile.written = func(p: String) -> void: last.append(p.trim_suffix(SafeFile.TMP))
		s.save_all()
		_settle(s)
		_calm()
		SafeFile.probe = func(_what: String, _path: String) -> Error: return ERR_SKIP # plus rien ne s'écrit
		Engine.print_error_messages = false
		_shut(s)
		Engine.print_error_messages = true
		_calm()
		if how.begins_with("à peine"):
			last = _files_under(dir) + _files_under(WorldBackups.root()).filter(func(p: String) -> bool: return not before.has(p))
			last.append(WorldShelf.yard().path_join(WorldShelf._jobs()[0]).path_join("note.json"))
		_lose_power(last)
		_relaunch()
		if how.begins_with("à peine"):
			t.check(WorldBackups.read_all(dir) == today, "%s : le monde d'aujourd'hui est revenu %s" % [how, _blocks(name)])
			continue
		t.check(last.has(dir.path_join("world.json")) and _blocks(name) == [true, false, how.begins_with("bâti")], "%s : la partie jouée est toujours celle qu'on voit %s" % [how, _blocks(name)])
		s = _open(name)
		t.check(s.get_meta("err") == OK and s.guard.mended["repaired"].has("world.json") and _planks(s.save.load_player(zoe.key)) >= 5, "%s : et elle se rouvre, raccommodée %s" % [how, s.guard.mended["repaired"].keys()])
		_shut(s)
		_much_later()
		t.check(_blocks(name)[1] == false and WorldShelf.copies(name).any(func(c: Dictionary) -> bool: return c["why"] == WorldBackups.BEFORE_RETURN), "%s : une heure après, rien ne change" % how)
	WorldHold.tick_ms = WS.HOLD_TICK_MS


## Les blocs posés dans ces parties sont-ils là ?
func _blocks(name: String) -> Array:
	var edits := WorldSave.new(name).load_chunk_edits()
	return range(3).map(func(i: int) -> bool: return edits.get_block(A + Vector3i(i, 0, 0)) == Blocks.PLANKS)


## La copie de `name` où le bloc `has` est posé, et `hasnt` ne l'est pas.
func _copy_with(name: String, has: Vector3i, hasnt: Vector3i) -> String:
	for e in _copies_of(name):
		var edits := ChunkEdits.new()
		var bytes: Variant = _files_in(e, name).get(WorldSave.chunk_file(ChunkEdits.chunk_of(has)))
		if bytes != null and edits.decode_chunk(ChunkEdits.chunk_of(has), bytes) and edits.get_block(has) == Blocks.PLANKS and edits.get_block(hasnt) != Blocks.PLANKS:
			return e["id"]
	return ""


# --- À qui sont les copies --------------------------------------------------------------------

## Un monde sans `world.json` ni lien lisibles.
func _headless(dir: String) -> void:
	_put(dir.path_join("world.json"), PackedByteArray([0, 0, 0, 0]))
	_put(dir.path_join("copies.json"), PackedByteArray([0, 0]))


func _with_proof(tag: String, proof: String) -> Dictionary:
	var files := _world(tag)
	files["players/j_zoé.json"] = JSON.stringify({"nickname": "Zoé", "proof": proof}).to_utf8_buffer()
	return files


func _pack(folder: String, id: String, files: Dictionary, world: String) -> void:
	DirAccess.make_dir_recursive_absolute(WorldBackups.root().path_join(folder))
	WorldBackups.pack(files, WorldBackups.root().path_join(folder).path_join(id), WorldBackups.describe(files, world, WorldBackups.OPENED), 0)


func _test_lost_links() -> void:
	_set_scene()
	var dir := WorldSave.world_dir(HERE)
	_headless(dir)
	var e := WorldShelf.entry(HERE)
	t.check(e["state"] == WorldShelf.State.READY and e["mend"] and WorldShelf.copies(HERE).size() == 1, "les deux abîmés : la liste sait qu'une copie le réparera %s" % [e])
	t.check(WorldShelf.bin().size() == 1, "et ses copies ne passent pas pour celles d'un monde disparu")
	var told := _peek_open(HERE, true)
	t.check(told[0] == "" and SafeFile.read_json(dir.path_join("world.json")).get("seed") == str("hier".hash()) and WorldBackups.folder_of(dir) == "A~1"
		and FileAccess.get_file_as_bytes(dir.path_join("players/j_zoé.json")) == _world("moi")["players/j_zoé.json"], "il s'ouvre, repris de sa copie, le reste intact (%s, %s)" % [told[0], SafeFile.read_json(dir.path_join("world.json"))])
	# Le même joueur y a une autre preuve : un autre monde du même nom.
	for same: bool in [true, false]:
		_set_scene()
		SafeFile.erase_tree(dir)
		SafeFile.erase_tree(WorldBackups.root().path_join("A~1"))
		_lay(dir, _with_proof("moi", "la mienne"))
		_headless(dir)
		_pack("A~7", YESTERDAY, _with_proof("hier", "la mienne" if same else "une autre"), HERE)
		t.check(WorldBackups.known_folder(dir) == ("A~7" if same else ""), "%s preuve : %s" % ["même" if same else "autre", WorldBackups.known_folder(dir)])
		t.check(WorldShelf.entry(HERE)["state"] == (WorldShelf.State.READY if same else WorldShelf.State.UNREADABLE), "et la liste le dit")
		if not same:
			t.check(_peek_open(HERE, true)[0] == WorldTexts.UNREADABLE % HERE and FileAccess.get_file_as_bytes(dir.path_join("world.json")) == PackedByteArray([0, 0, 0, 0]), "rien n'est repris de l'autre")
	# Sans joueur : ses morceaux de pays le disent.
	for same: bool in [true, false]:
		_set_scene()
		SafeFile.erase_tree(dir)
		SafeFile.erase_tree(WorldBackups.root().path_join("A~1"))
		_lay(dir, {"world.json": PackedByteArray([0]), "chunks/0_0_0.bin": _world("moi")["chunks/0_0_0.bin"]})
		_pack("A~7", YESTERDAY, _world("moi" if same else "hier"), HERE)
		t.check(WorldBackups.known_folder(dir) == ("A~7" if same else ""), "%s pays" % ["même" if same else "autre"])
	# Un monde d'avant, sans identifiant : sa graine.
	for same: bool in [true, false]:
		_set_scene()
		SafeFile.erase_tree(WorldBackups.root().path_join("A~1"))
		DirAccess.remove_absolute(dir.path_join("copies.json"))
		_put(dir.path_join("world.json"), '{"seed": "12"}')
		var copied := _world("moi")
		copied["world.json"] = ('{"seed": "%s"}' % ["12" if same else "13"]).to_utf8_buffer()
		_pack("A~7", YESTERDAY, copied, HERE)
		t.check(WorldBackups.known_folder(dir) == ("A~7" if same else ""), "sans identifiant, %s graine" % ["même" if same else "autre"])
	# Un double effacé à la main laisse ses copies ; le suivant, du même nom, n'en hérite pas.
	_set_scene()
	var twin := WorldSave.world_dir(WorldShelf.make_double(HERE)["name"])
	_pack(WorldBackups.folder_of(twin), YESTERDAY, _world("moi"), twin.get_file())
	SafeFile.erase_tree(twin)
	var again := WorldShelf.make_double(HERE)
	t.check(again["ok"] and WorldSave.world_dir(again["name"]) == twin and WorldShelf.copies(again["name"]).is_empty(), "un double neuf n'a pas les copies d'un autre %s" % [WorldShelf.copies(again["name"])])
	# Ce que le monde contient ne se lit pas en entier : on ne sait pas, donc rien de neuf.
	_set_scene()
	_put(dir.path_join("copies.json"), "abîmé")
	t.check(WorldBackups.known_folder(dir) == "" and not WorldShelf.go_back(HERE, YESTERDAY)["ok"] and WorldShelf.copies(HERE).is_empty(), "un lien abîmé, un autre monde : pas les copies d'hier")


# --- Noms, liens, valeurs ---------------------------------------------------------------------------

func _test_odd_names() -> void:
	var picky := OS.get_name() == "Windows"
	# Un fichier du joueur au nom qu'un autre système refuserait : il suit son monde partout.
	_set_scene()
	var dir := WorldSave.world_dir(HERE)
	if not picky:
		_put(dir.path_join("note 12:30.txt"), "à moi")
		var twin := WorldShelf.make_double(HERE)
		t.check(twin["ok"] and (twin["left"] as Array).is_empty() and _text(WorldSave.world_dir(twin["name"]).path_join("note 12:30.txt")) == "à moi", "dans un double : %s" % [twin])
		t.check(WorldShelf.go_back(HERE, YESTERDAY)["binned"] == false and WorldShelf.go_back(HERE, WorldShelf.copies(HERE)[0]["id"])["ok"] and _text(dir.path_join("note 12:30.txt")) == "à moi", "et dans une copie")
	# Une copie faite ailleurs contient un nom que ce système refuse : elle se lit, sans lui.
	_set_scene()
	var files := _world("hier")
	files["a\\b.txt"] = "d'ailleurs".to_utf8_buffer()
	files["../../dehors.txt"] = "dehors".to_utf8_buffer()
	_pack("A~1", YESTERDAY, files, HERE)
	var went := WorldShelf.go_back(HERE, YESTERDAY)
	var left: Array = went["left"]
	left.sort()
	t.check(went["ok"] and WorldBackups.read_all(dir) == _world("hier") and left == ["../../dehors.txt", "a\\b.txt"] and not FileAccess.file_exists(_base.path_join("dehors.txt")),
		"une copie d'un autre ordinateur : revenue, le reste est dit %s" % [went])
	# Un dossier de copies au drôle de nom ; un monde dont le nom porte un « ~ ».
	if not picky:
		_set_scene()
		_backup("Quoi ? : \"oui\"~1", YESTERDAY, "hier", HERE)
		_put(dir.path_join("copies.json"), JSON.stringify({"format": 1, "dossier": "Quoi ? : \"oui\"~1"}))
		t.check(WorldShelf.copies(HERE).size() == 1, "un dossier de copies au drôle de nom")
	_set_scene()
	_lay(WorldSave.world_dir("Toi~moi"), _world("deux"))
	_backup("Toi~moi~5", YESTERDAY, "deux", "Toi~moi")
	t.check(WorldBackups.own_folder(WorldSave.world_dir("Toi~moi")) == "Toi~moi~5", "« Toi~moi » retrouve ses copies")
	_lay(WorldShelf.trash().path_join("Toi~moi~7"), _world("trois")) # sans sa fiche : il ne reste que son dossier
	t.check(WorldShelf.bin().any(func(e: Dictionary) -> bool: return e["name"] == "Toi~moi"), "et garde son nom à la corbeille")
	# chunks/ et players/ posés sur un autre disque par un lien : ce sont ceux du monde.
	_set_scene()
	var away := _base.path_join("autre disque")
	DirAccess.make_dir_recursive_absolute(away)
	DirAccess.rename_absolute(dir.path_join("chunks"), away.path_join("chunks"))
	if _link(away.path_join("chunks"), dir.path_join("chunks")):
		_put(dir.path_join("chunks/9_9_9.bin"), _world("a")["chunks/0_0_0.bin"])
		var missing := []
		var read: Variant = WorldBackups.read_all(dir, missing)
		t.check(read != null and read.has("chunks/0_0_0.bin") and read.has("chunks/9_9_9.bin") and missing.is_empty(), "le lien vers le pays est suivi %s" % [missing])
		var twin := WorldShelf.make_double(HERE)
		t.check(twin["ok"] and WorldBackups.read_all(WorldSave.world_dir(twin["name"])) == read, "son double est entier")
		WorldShelf.throw_away(HERE)
		_empty_bin()
		t.check(FileAccess.file_exists(away.path_join("chunks/0_0_0.bin")), "effacé : ce que le lien désignait reste")
	else:
		t.check(true, "(ce système refuse les liens)")
	# Le nom de cet ordinateur compte : Windows donne souvent le même identifiant à plusieurs.
	var was := OS.get_environment("COMPUTERNAME")
	OS.set_environment("COMPUTERNAME", "SALON")
	var a := WorldHold.machine()
	OS.set_environment("COMPUTERNAME", "BUREAU")
	t.check(a != WorldHold.machine(), "deux ordinateurs au même identifiant ne se confondent pas")
	OS.set_environment("COMPUTERNAME", was)


func _test_odd_values() -> void:
	var good: Dictionary = JSON.parse_string((_world("moi")["world.json"] as PackedByteArray).get_string_from_utf8())
	var dir := WorldSave.world_dir(HERE)
	good["uid"] = "ab".repeat(WS.PLAYER_TOKEN_MAX_LENGTH / 2)
	var marks: Array[String] = ["had_guests", "body_offered", "near_offerings"] # lues les dernières
	for m in marks:
		good[m] = true
	for key: String in ["had_guests", "body_offered", "near_offerings", "size", "format_version", "worldgen_version", "last_played_at", "world_time", "rules", "blocks", "discoveries"]:
		for odd: Variant in ["oui", 3, [1], {"a": 1}, null]:
			if (key == "format_version" and odd is int) or (key == "blocks" and odd is Dictionary):
				continue # une version plus récente, et ses blocs : pas une erreur
			_set_scene()
			var world := good.duplicate()
			world[key] = odd
			_put(dir.path_join("world.json"), JSON.stringify(world))
			Engine.print_error_messages = false
			var listed: bool = WorldShelf.list().size() == 2 and WorldShelf.entry(HERE)["state"] == WorldShelf.State.READY and not WorldShelf.entry(HERE)["mend"]
			WorldSave.body_choice_due(HERE)
			var opened := _peek_open(HERE, true)
			Engine.print_error_messages = true
			var kept: bool = opened[1] != null and marks.all(func(m: String) -> bool: return opened[1].get(m) == (m != key))
			_quiet(listed and opened[0] == "" and kept and opened[1].size == Vector3i(WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE) and opened[1].uid == good["uid"],
				"%s = %s : dans la liste (%s), le reste lu (%s), ouvert (%s)" % [key, odd, listed, kept, opened[0]])
	# Et dans la fiche d'une copie.
	_set_scene()
	var n := 10
	for odd: Variant in ["oui", [1], null]:
		n += 1
		var card := WorldBackups.describe(_world("hier"), HERE, WorldBackups.PLAYED)
		for key: String in ["jour", "jour_local", "sauvegarde", "protocole", "relief", "monde", "quand", "raison", "regles"]:
			card[key] = odd
		WorldBackups.pack(_world("hier"), WorldBackups.root().path_join("A~1").path_join("%06d_x_partie_cccc.zip" % n), card, 0)
	var copies := WorldShelf.copies(HERE)
	WorldBackups.is_first_of_version("A~1")
	WorldBackups.keep("A~1", _world("moi"), HERE, WorldBackups.PLAYED, [], 0)
	t.check(copies.size() == 4 and copies.all(func(c: Dictionary) -> bool: return c["readable"] and c["day"] is int) and WorldShelf.bin().size() == 1, "fiches de copies : %s" % [copies])


# --- Corbeille, chantier --------------------------------------------------------------------------

func _test_bin_named() -> void:
	_set_scene()
	var ids := WorldShelf.bin().map(func(e: Dictionary) -> String: return e["id"])
	WorldShelf.throw_away(HERE) # depuis une autre fenêtre, pendant que la question attend
	var told := WorldShelf.empty_bin(ids)
	var b := WorldShelf.bin()
	t.check(told["ok"] and b.size() == 1 and b[0]["name"] == HERE and WorldBackups.entries("A~1").size() == 1 and _mark(WorldShelf.trash().path_join(b[0]["id"])) == _mark_of(_world("moi")),
		"arrivé après la question : il y est toujours, avec ses copies %s" % [_shown()])
	t.check(not DirAccess.dir_exists_absolute(WorldBackups.root().path_join("V~9")) and _yard_is_quiet(), "l'autre est parti, copies comprises")
	t.check(WorldShelf.empty_bin(ids)["ok"] and WorldShelf.empty_bin([])["ok"] and WorldShelf.bin().size() == 1, "déjà parti, ou rien de nommé : rien d'autre ne s'efface")
	t.check(WorldShelf.empty_bin(["../saves/Voisin", "", "..", "copies:", "copies:../saves"])["ok"] and _shown()[0].size() == 1, "un nom qui n'est pas dans la corbeille n'efface rien")
	# Disque plein : plus rien ne s'écrit, et c'est là qu'on a besoin de place.
	SafeFile.probe = func(what: String, _path: String) -> Error: return ERR_FILE_CANT_WRITE if what in ["ecrire", "copier", "creer"] else OK
	told = _empty_bin()
	_calm()
	t.check(told["ok"] and WorldShelf.bin().is_empty() and SafeFile.dirs(WorldBackups.root()).is_empty() and _yard_is_quiet(), "disque plein : la corbeille se vide quand même %s" % [told])
	# Un retour en arrière attend encore au chantier : il part avec son monde.
	_set_scene()
	WorldShelf.go_back(HERE, YESTERDAY)
	WorldShelf.throw_away(HERE)
	_empty_bin()
	t.check(WorldShelf.bin().is_empty() and SafeFile.dirs(WorldBackups.root()).is_empty() and not _yard_marks().has(_mark_of(_world("moi"))), "rien de lui n'attend plus nulle part %s" % [_yard_marks()])
	_much_later()
	t.check(_shown()[0].size() == 1 and WorldShelf.bin().is_empty() and _yard_is_quiet(), "et il ne revient pas")
	# Le lien du monde vivant perdu : une heure après, ses copies ne partent pas avec l'ancien.
	_set_scene()
	WorldShelf.go_back(HERE, YESTERDAY)
	DirAccess.remove_absolute(WorldSave.world_dir(HERE).path_join("copies.json"))
	_much_later()
	t.check(WorldBackups.entries("A~1").size() == 2 and _yard_is_quiet(), "un lien perdu entre-temps : ses copies restent")


func _test_meanwhile() -> void:
	_set_scene()
	_calm()
	WorldShelf.go_back(HERE, YESTERDAY)
	var at := _seen.find("renommer monde")
	_set_scene()
	_cut(at)
	WorldShelf.go_back(HERE, YESTERDAY)
	_calm()
	var b := WorldShelf.bin()
	t.check(at > 0 and not DirAccess.dir_exists_absolute(WorldSave.world_dir(HERE)) and b.size() == 1 and not b[0]["only_copies"], "entre deux renommages : la corbeille ne propose pas d'effacer ses copies %s" % [b])
	_relaunch()
	t.check(WorldBackups.read_all(WorldSave.world_dir(HERE)) == _world("hier"), "et le retour se finit")
	# Un monde que la corbeille efface encore : ses copies ne sont pas « d'un monde disparu ».
	_set_scene()
	WorldShelf.throw_away(HERE)
	_fail(1, 9999, "renommer")
	var told := WorldShelf.empty_bin([WorldShelf.bin()[0]["id"]])
	_calm()
	t.check(told["ok"] and WorldShelf.bin().size() == 1 and WorldShelf._doomed().size() == 1, "ses copies résistent : elles ne se montrent pas %s" % [WorldShelf.bin()])
	_relaunch()
	t.check(_yard_is_quiet() and not DirAccess.dir_exists_absolute(WorldBackups.root().path_join("A~1")), "et partent au lancement suivant")


## Le double désigne les mêmes copies. L'original n'est ni rangé ni jeté : son retour en
## arrière est resté entre deux renommages.
func _test_double_erased() -> void:
	WorldHold.tick_ms = 1
	var home := WorldSave.world_dir(HERE)
	_set_scene()
	_calm()
	WorldShelf.go_back(HERE, YESTERDAY)
	var between := _seen.find("renommer monde")
	for how: String in ["tué là", "rien ne se renomme, le jeu finira", "une autre fenêtre range à cet instant", "saves/ ne se lit pas"]:
		_set_scene()
		_lay(WorldSave.world_dir(HERE + " copie"), _tree(home))
		var twin: String = WorldShelf.throw_away(HERE + " copie")["id"]
		_fail(0, 9999, "effacer") # un de ses fichiers est verrouillé, ou tenu
		var erased: bool = WorldShelf.empty_bin([twin])["ok"]
		_calm()
		t.check(erased and WorldShelf._doomed().size() == 1 and WorldShelf.copies(HERE).size() == 1, "(effacé, sauf un fichier)")
		match how.get_slice(" ", 0):
			"tué":
				_cut(between)
				WorldShelf.go_back(HERE, YESTERDAY)
			"rien":
				SafeFile.probe = func(what: String, path: String) -> Error: return ERR_FILE_CANT_WRITE if what == "renommer" and path.get_file() in ["monde", "ancien"] else OK
				t.check(WorldShelf.go_back(HERE, YESTERDAY)["why"] == WorldShelf.Why.LATER, "(le jeu finira)")
			"une":
				var tidied := [0]
				SafeFile.probe = func(what: String, path: String) -> Error:
					if what == "renommer" and path.ends_with("/monde") and tidied[0] == 0:
						tidied[0] = 1
						WorldShelf.repair()
					return OK
				t.check(WorldShelf.go_back(HERE, YESTERDAY)["ok"] and tidied[0] == 1, "(revenu)")
			"saves/": # un disque débranché, par exemple
				DirAccess.rename_absolute(WorldSave.saves_root, _base.path_join("ailleurs"))
				_relaunch()
				DirAccess.rename_absolute(_base.path_join("ailleurs"), WorldSave.saves_root)
				WorldShelf.go_back(HERE, YESTERDAY)
		_calm()
		_relaunch()
		t.check(WorldBackups.read_all(home) == _world("hier") and WorldShelf.copies(HERE).size() == 2 and _mark_of(_world("moi")) in _copied_marks(),
			"%s : le monde est revenu à hier, ses copies aussi sont là %s" % [how, _shown()])
		t.check(_yard_is_quiet(true) and WorldShelf.bin().size() == 1, "%s : et le double est parti pour de bon" % how)
	WorldHold.tick_ms = WS.HOLD_TICK_MS


# --- Un monde ouvert ----------------------------------------------------------------------------

func _test_frozen() -> void:
	var path := _base.path_join("essai.json")
	_put(path, "l'ancien")
	t.check(SafeFile.store(path, "le neuf".to_utf8_buffer(), true, func() -> bool: return false) == ERR_LOCKED and _text(path) == "l'ancien" and not FileAccess.file_exists(path + ".tmp"),
		"plus à lui au moment de poser : l'ancien reste, rien ne traîne")
	t.check(SafeFile.store(path, "le neuf".to_utf8_buffer(), true, func() -> bool: return true) == OK and _text(path) == "le neuf", "toujours à lui : posé")
	# Le jeu se fige après avoir écrit à côté ; un autre prend le monde ; il se réveille.
	var dir := WorldSave.world_dir(WORLD)
	var s := _open(WORLD)
	_enter(s, 1, "Zoé", 12)
	s.save_all()
	s._set_block(A, Blocks.PLANKS)
	var there := {}
	var taken := [false]
	SafeFile.written = func(p: String) -> void:
		if not taken[0] and p.contains("chunks"):
			taken[0] = true
			there.merge(_tree(dir)) # ce qu'on a écrit avant était encore à nous
			there.erase(p.trim_prefix(dir + "/"))
			_take_over(dir)
	Engine.print_error_messages = false
	s.save_all()
	_shut(s)
	Engine.print_error_messages = true
	_calm()
	t.check(taken[0] and _gap(there, _tree(dir)).is_empty(), "figé au milieu d'un fichier : pas un octet de plus %s" % [_gap(there, _tree(dir))])
	# Du JSON valide, mais pas des pierres : gardé à côté, et le reflet le sait.
	SafeFile.erase_tree(WorldBackups.root())
	SafeFile.erase_tree(dir.path_join(".verrou"))
	_put(dir.path_join("waystones.json"), "[1]")
	s = _open(WORLD)
	t.check(_text(dir.path_join("waystones.json.corrompu")) == "[1]" and _gap(s.save.mirror, _tree(dir)) == ["+copies.json"], "le reflet est le disque : %s" % [_gap(s.save.mirror, _tree(dir))])
	_shut(s)
	# D'où la règle : rien n'écrit dans un monde autrement que par SafeFile.
	var direct := RegEx.create_from_string("DirAccess\\.\\w+_absolute\\(|FileAccess\\.(WRITE|READ_WRITE)|DirAccess\\.open\\(.*\\)\\.(rename|remove|copy|make_dir)")
	var writes := []
	for folder: String in ["res://core", "res://server", "res://world", "res://vehicles"]:
		for f in DirAccess.get_files_at(folder):
			if f.ends_with(".gd") and f != "safe_file.gd":
				for found in direct.search_all(FileAccess.get_file_as_string(folder.path_join(f))):
					if not found.get_string() in ["DirAccess.dir_exists_absolute("]:
						writes.append("%s : %s" % [f, found.get_string()])
	t.check(writes.is_empty(), "écrit sans SafeFile : %s" % [writes])


func _test_first_copy() -> void:
	var s := _open(WORLD)
	var zoe := _enter(s, 1, "Zoé", 12)
	s._set_block(A, Blocks.PLANKS)
	s.save_all()
	_settle(s)
	var c := _copies_of(WORLD)
	var chunk := WorldSave.chunk_file(ChunkEdits.chunk_of(A))
	t.check(c.size() == 1 and c[0]["why"] == WorldBackups.PLAYED and _files_in(c[0], WORLD).has(chunk) and _files_in(c[0], WORLD).has(WorldSave.player_file(zoe.key)),
		"dès le premier enregistrement : une copie, avec le pays et le sac %s" % [c.size()])
	s._set_block(A + Vector3i(0, 0, 40), Blocks.PLANKS)
	s.save_all()
	_settle(s)
	t.check(_copies_of(WORLD).size() == 1, "et pas une à chaque enregistrement")
	s.shutdown()
	_shut(s)
	c = _copies_of(WORLD)
	t.check(c.size() == 2 and _files_in(c[0], WORLD).has(WorldSave.chunk_file(ChunkEdits.chunk_of(A + Vector3i(0, 0, 40)))), "refermé : une autre, avec ce qu'on y a fait depuis %s" % [c.size()])
	s = _open(WORLD)
	s.shutdown()
	_shut(s)
	t.check(_copies_of(WORLD).size() == 2, "rouvert et refermé : pas une de plus")
	# Un fichier abîmé avant même que la première partie soit finie.
	s = _open("Neuf")
	_enter(s, 1, "Zoé", 12)
	s._set_block(A, Blocks.PLANKS)
	s.save_all()
	_settle(s)
	_put(WorldSave.world_dir("Neuf").path_join(chunk), "coupé net")
	SafeFile.probe = func(_what: String, _path: String) -> Error: return ERR_SKIP # tué là
	Engine.print_error_messages = false
	_shut(s)
	Engine.print_error_messages = true
	_calm()
	_relaunch()
	s = _open("Neuf")
	t.check(s.get_meta("err") == OK and s.save.load_chunk_edits().get_block(A) == Blocks.PLANKS, "une première partie coupée net : ce qui est abîmé se reprend de sa copie")
	_shut(s)
	# Impossible : on s'en va quand même, sans rien à dire.
	s = _open("Autre monde")
	var heard := _listen(s)
	s.save_all()
	_settle(s)
	var copies := WorldBackups.root()
	SafeFile.probe = func(_what: String, path: String) -> Error: return ERR_FILE_CANT_WRITE if path.begins_with(copies) else OK
	s._set_block(A, Blocks.PLANKS)
	s.save_all()
	s.shutdown()
	_shut(s)
	_calm()
	t.check(heard.is_empty() and _copies_of("Autre monde").size() == 1 and WorldHold.look(WorldSave.world_dir("Autre monde")) == WorldHold.Found.FREE, "disque plein : refermé quand même")


func _test_played_at() -> void:
	_set_scene()
	var dir := WorldSave.world_dir(HERE)
	var world := _text(dir.path_join("world.json")).replace("2026-12-20T10:00:00", EVENING)
	_put(dir.path_join("world.json"), world)
	t.check(WorldShelf.go_back(HERE, YESTERDAY)["ok"] and WorldShelf.entry(HERE)["played_at"] == EVENING and WorldShelf.list()[0]["name"] == HERE, "joué hier soir, revenu : toujours le premier de la liste %s" % [WorldShelf.entry(HERE)])
	var now := SafeFile.read_json(dir.path_join("world.json"))
	var was: Dictionary = SafeFile.parse(_world("hier")["world.json"])
	was["last_played_at"] = EVENING
	t.check(now == was, "rien d'autre n'a changé dans world.json")
	# Une date qui ne se lit pas ne remplace rien.
	_set_scene()
	_put(dir.path_join("world.json"), world.replace(EVENING, "hier soir"))
	WorldShelf.go_back(HERE, YESTERDAY)
	t.check(WorldBackups.read_all(dir) == _world("hier"), "date illisible : le monde de la copie, à l'octet")


# --- Ce qui se dit -----------------------------------------------------------------------------------

func _test_said() -> void:
	_set_scene()
	for w: String in ["Monde 2", "Monde 1999", "x".repeat(29) + " 99"]:
		_lay(WorldSave.world_dir(w), _world("a"))
	t.check(WorldShelf.free_name("Monde 2") == "Monde 3" and WorldShelf.free_name("Monde 1999") == "Monde 1999 2" and WorldShelf.free_name("Voisin 1") == "Voisin 1"
		and WorldShelf.free_name("x".repeat(29) + " 99") == "x".repeat(28) + " 100", "« Monde 2 » pris : « Monde 3 » (%s, %s)" % [WorldShelf.free_name("Monde 2"), WorldShelf.free_name("x".repeat(29) + " 99")])
	var now := WorldDates.seconds("2026-12-25T10:00:00")
	var said := func(utc: String) -> String: return WorldDates.row_text(utc, now, 60).replace("\u00a0", " ")
	t.check(said.call("2026-12-25T09:07:00") == "aujourd'hui à 10 h 07" and said.call(EVENING) == "hier à 21 h 14" and said.call("2026-12-22T09:02:00") == "il y a 3 jours" and said.call("") == "",
		"dans la liste, l'heure quand c'est frais")
	t.check(WorldTexts.empty_failed(["Un"], 2, WorldShelf.Why.IN_USE) == WorldTexts.EMPTY_LEFT % "Un" and WorldTexts.empty_failed(["Un"], 1, WorldShelf.Why.DISK_FULL) == WorldTexts.WHY_DISK_FULL, "(reste de la corbeille)")
	for left: Array in [["Un"], ["Un", "Deux"]]:
		for why: WorldShelf.Why in [WorldShelf.Why.DISK_FULL, WorldShelf.Why.OTHER, WorldShelf.Why.LATER]:
			var text := WorldTexts.empty_failed(left, 3, why)
			t.check(text.contains("« Un »") and text.contains("effacé") and not text.contains("Rien n'a changé") and not text.contains("rien n'a changé"), "vidée en partie : jamais « rien n'a changé » (%s)" % text)
