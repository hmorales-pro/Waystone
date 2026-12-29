extends "res://tests/world_files_tests.gd"
## Tests des mondes rangés, sans en ouvrir un vrai : l'archive, la prise, les copies, le
## raccommodage, la liste, la corbeille. Chaque geste d'une opération est coupé, puis
## refusé, à son tour : le monde d'aujourd'hui existe toujours, et rien ne se fait plus tard
## dans le dos du joueur. Outils et _add : world_files_tests.gd.

const HERE := "Mon archipel"
const YESTERDAY := "000001_2026-12-24T21-14-00_ouverture_aaaa.zip"
var _busy: Array = [] # serveurs et prises d'essai, à fermer


func run() -> void:
	_add("une archive se relit à l'octet, s'ouvre ailleurs, et la moindre retouche se voit", _test_zip)
	_add("un seul jeu tient un monde ; un mort le rend tout de suite, un muet se dit", _test_hold)
	_add("quelles copies restent", _test_kept)
	_add("une copie est entière ou n'existe pas, et n'en chasse aucune de celles qu'on garde", _test_backups)
	_add("à qui sont les copies : double du Finder, lien perdu, monde du même nom", _test_folders)
	_add("chaque fichier abîmé est repris d'une copie, et l'abîmé gardé à côté", _test_mend)
	_add("une écriture coupée se reprend de son « .tmp »", _test_mend_tmp)
	for op: String in _ops():
		_add("%s : coupé ou refusé à chaque geste, rien n'est perdu" % op, _test_each_step.bind(op))
	_add("options d'un monde : ce qui se peut, et rien d'autre ne change", _test_options)
	for bare: bool in [false, true]:
		_add("options d'un monde%s : coupé ou refusé à chaque geste, l'ancien ou le nouveau, entier" % (" sans copie" if bare else ""), _test_options_steps.bind(bare))
	_add("pendant un retour en arrière, aucun autre jeu n'ouvre le monde", _test_held_meanwhile)
	_add("ce qui attend au chantier se finit au lancement suivant, ou reste", _test_repair)
	_add("noms permis, noms libres", _test_names)
	_add("la liste montre tout ce qui n'a pas été jeté", _test_list)
	_add("la corbeille : jeter, récupérer, vider, un monde dont il ne reste que les copies", _test_bin)
	_add("dates en clair", _test_dates)


func _leave() -> void:
	WorldBackups.file_max = WS.BACKUP_FILE_MAX
	for b: Object in _busy:
		if b is WorldHold:
			b.release()
		else:
			(b as TCPServer).stop()
	_busy.clear()
	super()


# --- Un monde d'essai --------------------------------------------------------------------

## Un petit monde complet, dont tout le contenu porte `tag`.
func _world(tag: String) -> Dictionary:
	var edits := ChunkEdits.new()
	for i in 1 + tag.length():
		edits.set_block(Vector3i(i, 3, 5), Blocks.PLANKS, Blocks.AIR)
	var out := {"world.json": JSON.stringify({"seed": str(tag.hash()), "uid": "uid_" + tag, "last_played_at": "2026-12-20T10:00:00",
			"world_time": 4.5, "rules": {"preset": WS.RULES_VOYAGE}, "had_guests": true}),
		"chunks/0_0_0.bin": edits.encode_chunk(Vector3i.ZERO), "players/j_zoé.json": JSON.stringify({"nickname": "Zoé", "inventory": {"waystone:planks": tag.length()}}),
		"bases.json": JSON.stringify({"next_id": 1, "bases": [], "tag": tag}), "waystones.json": JSON.stringify({"tag": tag}),
		"rafts.json": "[]", "vehicles.json": JSON.stringify({"tag": tag}), "mods/x/y.dat": "inconnu", ".caché": "garde-moi", "vieux.corrompu": "vieux"}
	for k: String in out:
		if out[k] is String:
			out[k] = (out[k] as String).to_utf8_buffer()
	return out


func _lay(dir: String, files: Dictionary) -> void:
	for rel: String in files:
		_put(dir.path_join(rel), files[rel])


## Trois mondes : le mien (avec une copie d'hier), un voisin, un vieux à la corbeille.
## `odd` : un fichier inconnu trop gros, donc hors des copies.
func _set_scene(odd := false) -> void:
	_landed_elsewhere()
	WorldBackups.file_max = 90 if odd else WS.BACKUP_FILE_MAX
	var probe := SafeFile.probe
	SafeFile.probe = Callable()
	SafeFile.erase_tree(_base)
	var mine := WorldSave.world_dir(HERE)
	_lay(mine, _world("moi"))
	_put(mine.path_join("copies.json"), '{"format": 1, "dossier": "A~1"}')
	if odd:
		_put(mine.path_join("film.mp4"), "x".repeat(91))
	_lay(WorldSave.world_dir("Voisin"), _world("voisin"))
	var old := WorldShelf.trash().path_join("Vieux~1")
	_lay(old, _world("vieux"))
	_put(old.path_join("corbeille.json"), '{"format": 1, "nom": "Vieux", "quand": "2026-12-21T10:00:00"}')
	_put(old.path_join("copies.json"), '{"format": 1, "dossier": "V~9"}')
	_put(WorldBackups.root().path_join("V~9/x.zip"), "peu importe")
	_backup("A~1", YESTERDAY, "hier")
	SafeFile.probe = probe


func _link(to: String, at: String) -> bool:
	return DirAccess.open(at.get_base_dir()).create_link(ProjectSettings.globalize_path(to), ProjectSettings.globalize_path(at)) == OK


## Un jeu relancé ne sait plus rien des retours en arrière qui attendent au chantier.
func _landed_elsewhere() -> void:
	WorldShelf._landed.clear()


## Le jeu relancé finit ce que l'autre a laissé.
func _relaunch() -> int:
	_landed_elsewhere()
	return WorldShelf.repair()


## Une heure passe, puis le jeu se relance.
func _much_later() -> void:
	for job in WorldShelf._jobs():
		var path := WorldShelf.yard().path_join(job).path_join("note.json")
		var note := SafeFile.read_json(path)
		if note.has("quand"):
			note["quand"] = int(note["quand"]) - WS.BACKUP_TMP_AGE - 1
			_put(path, JSON.stringify(note))
	_relaunch()


## Rien n'attend au chantier (`waiting` : sauf un retour abouti).
func _yard_is_quiet(waiting := false) -> bool:
	return WorldShelf._doomed().is_empty() and Array(WorldShelf._jobs()).all(func(job: String) -> bool: return waiting and WorldShelf._is_waiting(job))


func _empty_bin() -> Dictionary:
	return WorldShelf.empty_bin(WorldShelf.bin().map(func(e: Dictionary) -> String: return e["id"]))


func _backup(folder: String, id: String, tag: String, world := HERE, why := WorldBackups.OPENED) -> void:
	DirAccess.make_dir_recursive_absolute(WorldBackups.root().path_join(folder))
	var files := _world(tag)
	WorldBackups.pack(files, WorldBackups.root().path_join(folder).path_join(id), WorldBackups.describe(files, world, why), 0)


static func _mark(dir: String) -> String:
	var files: Variant = WorldBackups.read_all(dir)
	return WorldBackups.print_of(files).left(8) if files != null and files.has("world.json") else "PAS UN MONDE"


## Les mondes, la corbeille (sans leur dossier), le nombre de dossiers de copies.
func _shown() -> Array:
	var worlds := []
	for w in SafeFile.dirs(WorldSave.saves_root):
		worlds.append([w, _mark(WorldSave.world_dir(w))])
	var binned := []
	for w in SafeFile.dirs(WorldShelf.trash()):
		binned.append([w.get_slice("~", 0), _mark(WorldShelf.trash().path_join(w))])
	worlds.sort()
	binned.sort()
	return [worlds, binned, SafeFile.dirs(WorldBackups.root()).size()]


static func _marks(state: Array) -> Array:
	return (state[0] + state[1]).map(func(e: Array) -> String: return e[1])


func _copied_marks() -> Array:
	var out := []
	for d in SafeFile.dirs(WorldBackups.root()):
		for f in SafeFile.files(WorldBackups.root().path_join(d)):
			var c := WorldBackups.check(WorldBackups.root().path_join(d).path_join(f))
			if c["ok"]:
				out.append(WorldBackups.print_of(c["files"]).left(8))
	return out


## Les mondes du chantier, sans les dossiers vides où un retour note ce qu'il doit savoir.
func _yard_marks() -> Array:
	var out := []
	for job in WorldShelf._jobs():
		for part: String in [WorldShelf.DRAFT, WorldShelf.WHOLE, WorldShelf.OLD, WorldShelf.FAILED_ONE]:
			if DirAccess.dir_exists_absolute(WorldShelf.yard().path_join(job).path_join(part)):
				out.append(_mark(WorldShelf.yard().path_join(job).path_join(part)))
	return out


# --- Archive -----------------------------------------------------------------------------

func _test_zip() -> void:
	var noise := PackedByteArray()
	for i in 300_000:
		noise.append(hash(i) & 0xff)
	var files := {"tête.json": "{}".to_utf8_buffer(), "monde/vide.bin": PackedByteArray(), "monde/bruit.bin": noise,
		"monde/players/j_zoé.json": "é".repeat(5000).to_utf8_buffer()}
	var z := ZipFast.pack(files, ["tête.json"] as Array[String])
	t.check(ZipFast.unpack(z) == files, "relue à l'octet")
	t.check(ZipFast.first_file(z.slice(0, 200), "tête.json") == files["tête.json"], "la tête se lit seule")
	var path := _base.path_join("x.zip")
	_put(path, z)
	var reader := ZIPReader.new()
	t.check(reader.open(path) == OK and Array(reader.get_files()) == files.keys() and reader.read_file("monde/bruit.bin") == noise
		and reader.read_file("monde/players/j_zoé.json") == files["monde/players/j_zoé.json"], "une autre lecture de .zip la lit")
	reader.close()
	var fooled := []
	for i in 40: # un bit changé, n'importe où ; la fin perdue ; des zéros
		var bad := z.duplicate()
		var at := (hash(i * 7919) & 0x7fffffff) % z.size()
		bad[at] ^= 1 << (i % 8)
		if ZipFast.unpack(bad) != null or ZipFast.unpack(z.slice(0, at)) != null:
			fooled.append(at)
	t.check(fooled.is_empty() and ZipFast.unpack(PackedByteArray()) == null, "un bit changé ou la fin perdue : refusée (%s)" % [fooled])
	var none := PackedByteArray()
	none.resize(z.size())
	t.check(ZipFast.unpack(none) == null, "des zéros : refusée")
	t.check(ZipFast.unpack(ZipFast.pack({})) == {}, "vide")


# --- Prise ---------------------------------------------------------------------------------

## Une prise laissée dans le dossier par un autre jeu, tel que sa fiche le dit.
func _leave_claim(dir: String, n: int, note: Dictionary) -> void:
	var whole := {"format": 1, "cle": "k%d" % n, "port": 0, "machine": WorldHold.machine(), "libre": false}
	whole.merge(note, true)
	_put(dir.path_join(".verrou/prise_%d/fiche.json" % n), JSON.stringify(whole))


func _listener() -> TCPServer:
	var s := TCPServer.new()
	s.listen(0, WorldHold.HOST)
	_busy.append(s)
	return s


func _test_hold() -> void:
	WorldHold.patience_ms = 250
	var dir := _base.path_join("saves/Monde")
	var mine := WorldHold.take(dir)
	_busy.append(mine)
	t.check(mine.is_held() and mine.state() == WorldHold.Held.MINE, "pris")
	var other := WorldHold.take(dir, true)
	t.check(not other.is_held() and other.refusal == WorldHold.Found.OPEN_HERE and WorldHold.look(dir) == WorldHold.Found.OPEN_HERE
		and mine.is_mine(), "un second jeu ne l'a pas, même de force")
	mine.release()
	t.check(not mine.is_mine() and WorldHold.look(dir) == WorldHold.Found.FREE, "rendu")
	t.check(WorldHold._read_note(dir.path_join(".verrou"), 1).get("libre") == true, "et sa fiche le dit : porté sur un autre ordinateur, le monde s'y ouvre")
	var again := WorldHold.take(dir)
	_busy.append(again)
	t.check(again.is_held() and again.number == 2 and WorldHold.numbers_of(dir.path_join(".verrou")) == [2], "repris, la prise d'avant est retirée")
	# Tué net : la fiche dit « pris », plus personne n'écoute.
	var closed := _listener()
	var port := closed.get_local_port()
	closed.stop()
	_leave_claim(_base.path_join("a"), 7, {"port": port})
	var t0 := Time.get_ticks_msec()
	var after := WorldHold.take(_base.path_join("a"))
	_busy.append(after)
	t.check(after.is_held() and after.number == 8 and Time.get_ticks_msec() - t0 < 200, "jeu mort : libre tout de suite (%d ms)" % (Time.get_ticks_msec() - t0))
	# Un autre programme a repris ce port, et répond autre chose.
	var web := _listener()
	var talk := Thread.new()
	talk.start(func() -> void:
		var end := Time.get_ticks_msec() + 3000
		while Time.get_ticks_msec() < end:
			if web.is_connection_available():
				var peer := web.take_connection()
				peer.put_data("HTTP/1.1 400 Bad Request\r\n\r\n".to_ascii_buffer())
				OS.delay_msec(100)
				return
			OS.delay_msec(5))
	_leave_claim(_base.path_join("b"), 1, {"port": web.get_local_port()})
	t.check(WorldHold.look(_base.path_join("b"), 2000) == WorldHold.Found.FREE, "le port est à un autre programme : libre")
	talk.wait_to_finish()
	# Figé : le port est pris, rien n'y répond.
	var frozen := _base.path_join("c")
	_leave_claim(frozen, 3, {"port": _listener().get_local_port()})
	var refused := WorldHold.take(frozen)
	t.check(not refused.is_held() and refused.refusal == WorldHold.Found.SILENT, "un jeu figé garde le sien")
	var forced := WorldHold.take(frozen, true)
	_busy.append(forced)
	t.check(forced.is_held() and forced.number == 4, "sauf de force")
	# Un autre ordinateur (disque partagé).
	var far := _base.path_join("d")
	_leave_claim(far, 1, {"machine": "ailleurs"})
	t.check(WorldHold.take(far).refusal == WorldHold.Found.ELSEWHERE, "ouvert sur un autre ordinateur")
	forced = WorldHold.take(far, true)
	_busy.append(forced)
	t.check(forced.is_held(), "de force, là aussi")
	_leave_claim(_base.path_join("e"), 1, {"machine": "ailleurs", "libre": true})
	t.check(WorldHold.look(_base.path_join("e")) == WorldHold.Found.FREE, "refermé là-bas : libre")
	DirAccess.make_dir_recursive_absolute(_base.path_join("f/.verrou/prise_5"))
	t.check(WorldHold.look(_base.path_join("f")) == WorldHold.Found.FREE, "une prise restée sans fiche ne ferme pas un monde")
	# Ce que voit celui qui dormait.
	DirAccess.make_dir_recursive_absolute(dir.path_join(".verrou/prise_3"))
	t.check(again.state() == WorldHold.Held.GONE, "une prise plus haute sans fiche : on attend de savoir")
	DirAccess.remove_absolute(dir.path_join(".verrou/prise_3"))
	t.check(again.state() == WorldHold.Held.MINE, "elle n'y est plus : toujours à moi")
	_leave_claim(dir, 3, {})
	t.check(again.state() == WorldHold.Held.TAKEN and not again.vanished, "un autre l'a pris")
	SafeFile.erase_tree(dir.path_join(".verrou/prise_3"))
	t.check(again.state() == WorldHold.Held.TAKEN, "et c'est définitif")
	_leave_claim(_base.path_join("a"), 8, {"cle": "une autre"})
	t.check(after.state() == WorldHold.Held.TAKEN, "monde refait sous le même nom : même numéro, autre clé")
	var away := WorldHold.take(_base.path_join("g"))
	_busy.append(away)
	DirAccess.rename_absolute(_base.path_join("g"), _base.path_join("g parti"))
	t.check(away.state() == WorldHold.Held.GONE, "dossier absent : on attend")
	DirAccess.rename_absolute(_base.path_join("g parti"), _base.path_join("g"))
	t.check(away.state() == WorldHold.Held.MINE and away._gone_since == -1, "revenu : toujours à moi")
	DirAccess.rename_absolute(_base.path_join("g"), _base.path_join("g parti"))
	away.state()
	away._gone_since -= WS.HOLD_GONE_MS
	t.check(away.state() == WorldHold.Held.TAKEN and away.vanished, "absent trop longtemps : perdu, et on sait pourquoi")
	_fail(0, 999)
	t.check(WorldHold.take(_base.path_join("h")).refusal == WorldHold.Found.IMPOSSIBLE, "un disque qui refuse tout")
	_fail(1, 999, "ecrire")
	var no_note := WorldHold.take(_base.path_join("i"))
	_calm()
	t.check(no_note.is_held() or WorldHold.numbers_of(_base.path_join("i/.verrou")).is_empty(), "sans fiche, pas de prise laissée derrière soi")
	WorldHold.patience_ms = WS.HOLD_ANSWER_WAIT_MS


# --- Copies ----------------------------------------------------------------------------------

func _test_kept() -> void:
	# {n, day, why} : trois copies par jour pendant soixante jours.
	var all := []
	for d in 60:
		for k in 3:
			all.append({"n": d * 3 + k + 1, "day": 20_000 + d, "why": "ouverture" if k == 0 else "partie"})
	var stay := WorldBackups.kept(all)
	t.check([176, 177, 178, 179, 180].all(func(n: int) -> bool: return stay.has(n)), "les cinq dernières")
	t.check(range(53, 60).all(func(d: int) -> bool: return stay.has(d * 3 + 1)), "la première des sept derniers jours")
	t.check(stay.size() <= 5 + 7 + 4 and stay.size() >= 12 and stay[0] >= (60 - 7 * 4) * 3 - 20, "quatre semaines, pas plus : %s" % [stay])
	t.check(WorldBackups.kept(all.slice(0, 3)) == [1, 2, 3], "peu de copies : toutes")
	# Un jour par mois : une longue absence n'efface rien de plus.
	var rare := range(12).map(func(m: int) -> Dictionary: return {"n": m + 1, "day": 20_000 + m * 30, "why": "ouverture"})
	t.check(WorldBackups.kept(rare) == range(6, 13), "joué une fois par mois : les sept derniers jours joués")
	# L'horloge recule de deux ans : l'ordre est celui des numéros.
	var back := all.slice(0, 30) + [{"n": 200, "day": 19_300, "why": "ouverture"}]
	t.check(WorldBackups.kept(back).has(200) and WorldBackups.kept(back).has(30), "l'heure a reculé : la dernière faite reste")
	var special := all + [{"n": 2, "day": 1, "why": "retour"}, {"n": 3, "day": 1, "why": "interrompue"}, {"n": 4, "day": 1, "why": "version"},
		{"n": 5, "day": 1, "why": "version"}, {"n": 6, "day": 1, "why": "version"}, {"n": 0, "day": 1, "why": "version"}, {"n": 7, "day": 1, "why": "inconnue"}]
	stay = WorldBackups.kept(special.slice(20))
	t.check([2, 3, 4, 5, 6, 7].all(func(n: int) -> bool: return stay.has(n)) and not stay.has(0), "retour, interrompue, trois versions, raison inconnue : %s" % [stay])


func _keep(folder: String, files: Dictionary, why: String, missing := [], reserve := 0) -> Dictionary:
	return WorldBackups.keep(folder, files, HERE, why, missing, reserve)


func _test_backups() -> void:
	var files := _world("a")
	var made := _keep("X~1", files, WorldBackups.OPENED)
	var path := WorldBackups.root().path_join("X~1").path_join(made["id"])
	var c := WorldBackups.check(path)
	t.check(made["err"] == OK and c["ok"] and c["files"] == files, "faite, relue à l'octet, inconnus et cachés compris")
	var a := WorldBackups.about(path)
	t.check(a["monde"] == HERE and a["jour"] == 5 and a["regles"] == {"preset": WS.RULES_VOYAGE} and a["uid"] == "uid_a" and a["nombre"] == files.size(), "sa fiche se lit seule : %s" % [a])
	t.check(made["id"].begins_with("000001_") and made["id"].contains("_ouverture_"), "son nom : %s" % made["id"])
	# Rien de changé, que la date et l'heure du monde.
	var later := files.duplicate()
	var w: Dictionary = SafeFile.parse(files["world.json"])
	w["last_played_at"] = "2027-01-01T00:00:00"
	w["world_time"] = 9.0
	later["world.json"] = JSON.stringify(w).to_utf8_buffer()
	t.check(not _keep("X~1", later, WorldBackups.PLAYED)["made"], "ouvert puis refermé : pas une copie de plus")
	t.check(_keep("X~1", later, WorldBackups.VERSION)["made"], "nouvelle version du jeu : toujours")
	later["note.txt"] = PackedByteArray([1])
	t.check(_keep("X~1", later, WorldBackups.PLAYED)["made"] and WorldBackups.entries("X~1").size() == 3, "un fichier de plus : une copie")
	t.check(_keep("X~1", later, WorldBackups.BEFORE_RETURN)["made"] and not _keep("X~1", later, WorldBackups.CUT)["made"], "retour et interrompue se valent")
	# Une copie abîmée ne compte pas comme « déjà faite ».
	var last: String = WorldBackups.entries("X~1")[0]["id"]
	var bytes := FileAccess.get_file_as_bytes(WorldBackups.root().path_join("X~1").path_join(last))
	bytes[bytes.size() / 2] ^= 1
	_put(WorldBackups.root().path_join("X~1").path_join(last), bytes)
	t.check(_keep("X~1", later, WorldBackups.CUT)["made"], "la même, mais abîmée : refaite")
	# Trente copies : les anciennes s'en vont, jamais retour ni interrompue, ni l'illisible ni celle d'un jeu plus récent.
	var newer := ZipFast.pack({"copie.json": '{"format": 99, "raison": "ouverture"}'.to_utf8_buffer()}, ["copie.json"] as Array[String])
	_put(WorldBackups.root().path_join("X~1/000012_x_ouverture_zzzz.zip"), newer)
	_put(WorldBackups.root().path_join("X~1/000011_x_ouverture_yyyy.zip"), "pas un zip")
	for i in 30:
		files["note.txt"] = PackedByteArray([i])
		_keep("X~1", files, WorldBackups.PLAYED)
	var all := WorldBackups.entries("X~1")
	var why := all.map(func(e: Dictionary) -> String: return e["why"])
	t.check(why.count("partie") <= 7 and why.count("partie") >= 5 and why.has("retour") and why.has("interrompue") and why.has("version"), "restent : %s" % [why])
	t.check(all.filter(func(e: Dictionary) -> bool: return e["state"] == ERR_UNAVAILABLE).size() == 1
		and all.filter(func(e: Dictionary) -> bool: return e["state"] == ERR_FILE_CORRUPT).size() >= 1, "illisible et trop récente : laissées")
	t.check(WorldBackups.check(WorldBackups.root().path_join("X~1").path_join(all[0]["id"]))["files"] == files and int(all[0]["n"]) > 30, "la dernière est la bonne, son numéro n'a jamais servi")
	# Disque presque plein, disque qui refuse.
	var count := all.size()
	files["note.txt"] = PackedByteArray([99])
	t.check(_keep("X~1", files, WorldBackups.PLAYED, [], 1 << 60)["err"] == ERR_OUT_OF_MEMORY and WorldBackups.entries("X~1").size() == count, "pas la place : aucune copie, aucune effacée")
	_calm()
	_keep("Y~1", files, WorldBackups.PLAYED)
	for k in _steps:
		SafeFile.erase_tree(WorldBackups.root().path_join("Z~1"))
		_cut(k)
		_keep("Z~1", files, WorldBackups.PLAYED)
		_calm()
		var there := WorldBackups.entries("Z~1")
		t.check(there.is_empty() or WorldBackups.check(WorldBackups.root().path_join("Z~1").path_join(there[0]["id"]))["ok"], "coupée au geste %d : entière ou absente" % k)
	# Ce qu'une copie ne peut pas porter se dit, et n'empêche rien.
	var dir := _base.path_join("saves/Drôle")
	_lay(dir, _world("a"))
	_put(dir.path_join(".DS_Store"), "x")
	_put(dir.path_join("copies.json"), "{}")
	_put(dir.path_join(".verrou/prise_1/fiche.json"), "{}")
	var linked := _link(_base, dir.path_join("lien"))
	var left := []
	var read: Variant = WorldBackups.read_all(dir, left)
	t.check(read == _world("a") and left == (["lien"] if linked else []), "lu : %s, laissé : %s" % [(read as Dictionary).keys() if read != null else null, left])
	t.check(not WorldBackups.is_inside("../x") and not WorldBackups.is_inside("a//b") and not WorldBackups.is_inside("/etc") and WorldBackups.is_inside("players/j_zoé.json"), "aucun chemin ne sort du monde")


func _test_folders() -> void:
	_set_scene()
	var dir := WorldSave.world_dir(HERE)
	t.check(WorldBackups.own_folder(dir) == "A~1", "les siennes")
	# Un double fait à la main : même lien. Celui qu'on ouvre en reçoit un à lui, avec les mêmes copies.
	var twin := WorldSave.world_dir("Mon archipel copie")
	_lay(twin, _world("moi"))
	_put(twin.path_join("copies.json"), '{"format": 1, "dossier": "A~1"}')
	var other := WorldBackups.own_folder(twin)
	t.check(other != "A~1" and WorldBackups.folder_of(twin) == other and SafeFile.files(WorldBackups.root().path_join(other)) == PackedStringArray([YESTERDAY]), "double du Finder : %s" % other)
	t.check(WorldBackups.own_folder(dir) == "A~1" and SafeFile.files(WorldBackups.root().path_join("A~1")).size() == 1, "l'original garde les siennes")
	# Vider un double qui partage encore : les copies de l'autre restent.
	var binned := WorldShelf.trash().path_join("Double~1")
	_lay(binned, _world("moi"))
	_put(binned.path_join("copies.json"), '{"format": 1, "dossier": "A~1"}')
	t.check(_empty_bin()["ok"] and SafeFile.dirs(WorldShelf.trash()).is_empty(), "corbeille vidée")
	t.check(FileAccess.file_exists(WorldBackups.root().path_join("A~1").path_join(YESTERDAY)) and not DirAccess.dir_exists_absolute(WorldBackups.root().path_join("V~9")),
		"les copies du monde vivant restent, celles du vieux sont parties")
	# Lien perdu : repris si c'est bien lui.
	_backup("Voisin~5", YESTERDAY, "voisin", "Voisin")
	t.check(WorldBackups.own_folder(WorldSave.world_dir("Voisin")) == "Voisin~5", "lien perdu : retrouvé")
	DirAccess.remove_absolute(WorldSave.world_dir("Voisin").path_join("copies.json"))
	_lay(WorldSave.world_dir("Voisin"), _world("un autre"))
	t.check(WorldBackups.own_folder(WorldSave.world_dir("Voisin")) != "Voisin~5", "un autre monde du même nom : pas les siennes")


# --- Raccommoder ---------------------------------------------------------------------------------

func _test_mend() -> void:
	for rel: String in ["world.json", "rafts.json", "vehicles.json", "bases.json", "waystones.json", "chunks/0_0_0.bin", "players/j_zoé.json"]:
		for hurt: Variant in [PackedByteArray([0, 0, 0, 0, 0]), "{\"coup", "3", PackedByteArray()]:
			if rel == "rafts.json" and hurt is String and hurt == "3":
				continue
			_set_scene()
			var dir := WorldSave.world_dir(HERE)
			var bytes: PackedByteArray = hurt if hurt is PackedByteArray else (hurt as String).to_utf8_buffer()
			if rel.begins_with("chunks/") and hurt is String: # un premier octet plus grand serait d'une version plus récente
				bytes = _world("moi")[rel].slice(0, 5 + bytes.size())
			_put(dir.path_join(rel), bytes)
			var files: Dictionary = WorldBackups.read_all(dir)
			var done := WorldMend.mend(dir, files, "A~1")
			var now: Dictionary = WorldBackups.read_all(dir)
			var want := _world("moi")
			want[rel] = _world("hier")[rel]
			want[rel + ".corrompu"] = bytes
			t.check(now == want and files == now and done["repaired"].keys() == [rel] and done["lost"].is_empty(), "%s (%s) : %s" % [rel, bytes.get_string_from_ascii(), _gap(want, now)])
	# Sans copie : rien d'inventé, rien d'effacé.
	_set_scene()
	var dir := WorldSave.world_dir("Voisin")
	_put(dir.path_join("chunks/0_0_0.bin"), PackedByteArray([1, 9]))
	_put(dir.path_join("players/j_zoé.json"), "abîmé")
	var files: Dictionary = WorldBackups.read_all(dir)
	var done := WorldMend.mend(dir, files, "")
	t.check(done["lost"].size() == 2 and _text(dir.path_join("players/j_zoé.json")) == "abîmé" and _text(dir.path_join("chunks/0_0_0.bin")) == "(absent)"
		and SafeFile.read(dir.path_join("chunks/0_0_0.bin.corrompu")) == PackedByteArray([1, 9]) and files == WorldBackups.read_all(dir), "sans copie : le sac attend, le morceau est à côté")
	t.check(WorldMend.mend(dir, files, "")["lost"] == ["players/j_zoé.json"], "le morceau ne se redit pas à chaque ouverture")
	# world.json disparu ; copie abîmée passée ; copie d'un temps quitté en dernier.
	_set_scene()
	dir = WorldSave.world_dir(HERE)
	DirAccess.remove_absolute(dir.path_join("world.json"))
	_put(WorldBackups.root().path_join("A~1/000003_x_partie_bbbb.zip"), "abîmée")
	var other := _world("retouchée") # l'archive se défait, sa fiche parle d'un autre contenu
	var card := WorldBackups.describe(_world("hier"), HERE, WorldBackups.PLAYED)
	_put(WorldBackups.root().path_join("A~1/000005_x_partie_dddd.zip"),
		ZipFast.pack({"copie.json": JSON.stringify(card).to_utf8_buffer(), "monde/world.json": other["world.json"]}, ["copie.json"] as Array[String]))
	_backup("A~1", "000004_x_retour_cccc.zip", "avant retour", HERE, WorldBackups.BEFORE_RETURN)
	files = WorldBackups.read_all(dir)
	done = WorldMend.mend(dir, files, "A~1")
	t.check(done["repaired"].has("world.json") and files["world.json"] == _world("hier")["world.json"], "world.json disparu : repris de la bonne copie")
	# Un format plus récent n'est pas abîmé.
	_set_scene()
	_put(dir.path_join("world.json"), '{"format_version": 99}')
	_put(dir.path_join("chunks/0_0_0.bin"), PackedByteArray([99, 1, 2, 3]))
	files = WorldBackups.read_all(dir)
	t.check(WorldMend.hurt(files).is_empty(), "plus récent que ce jeu : on n'y touche pas")
	# Le disque refuse : rien n'est perdu.
	_set_scene()
	_put(dir.path_join("bases.json"), "abîmé")
	files = WorldBackups.read_all(dir)
	_fail(0, 9999)
	done = WorldMend.mend(dir, files, "A~1")
	_calm()
	t.check(done["lost"] == ["bases.json"] and _text(dir.path_join("bases.json")) == "abîmé", "disque plein : l'abîmé reste où il est")


func _test_mend_tmp() -> void:
	_set_scene()
	var dir := WorldSave.world_dir(HERE)
	var mine := _world("moi")
	# Complet, l'ancien effacé (Windows) ou abîmé : il prend sa place.
	DirAccess.rename_absolute(dir.path_join("bases.json"), dir.path_join("bases.json.tmp"))
	_put(dir.path_join("world.json.tmp"), mine["world.json"])
	_put(dir.path_join("world.json"), "abîmé")
	# Coupé, à côté d'un bon : sans effet. Coupé, seul : ce joueur n'avait jamais été écrit.
	_put(dir.path_join("waystones.json.tmp"), "{\"cou")
	_put(dir.path_join("players/j_tom.json.tmp"), "{\"cou")
	_put(dir.path_join("chunks/9_9_9.bin.tmp"), "x")
	# Coupé, seul, mais une copie le connaît.
	DirAccess.remove_absolute(dir.path_join("players/j_zoé.json"))
	_put(dir.path_join("players/j_zoé.json.tmp"), "{\"cou")
	var files: Dictionary = WorldBackups.read_all(dir)
	var done := WorldMend.mend(dir, files, "A~1")
	var now: Dictionary = WorldBackups.read_all(dir)
	t.check(now == files and now["bases.json"] == mine["bases.json"] and now["world.json"] == mine["world.json"] and now["world.json.corrompu"] == "abîmé".to_utf8_buffer(), "les complets sont à leur place")
	t.check(now["waystones.json"] == mine["waystones.json"] and not now.has("players/j_tom.json") and not now.has("players/j_tom.json.tmp") and now.has("players/j_tom.json.corrompu")
		and not now.has("chunks/9_9_9.bin.tmp"), "un nouveau venu coupé à sa première écriture n'est pas refusé pour toujours : %s" % [now.keys()])
	t.check(done["repaired"].keys() == ["players/j_zoé.json"] and now["players/j_zoé.json"] == _world("hier")["players/j_zoé.json"] and done["lost"].is_empty(), "le sac connu d'une copie en revient")


# --- Chaque geste ------------------------------------------------------------------------------------

func _ops() -> Dictionary:
	return {
		"renommer": func() -> Dictionary: return WorldShelf.rename(HERE, "Chez Zoé & Léa"),
		"changer la casse d'un nom": func() -> Dictionary: return WorldShelf.rename(HERE, "MON archipel"),
		"dupliquer": func() -> Dictionary: return WorldShelf.make_double(HERE),
		"mettre à la corbeille": func() -> Dictionary: return WorldShelf.throw_away(HERE),
		"récupérer": func() -> Dictionary: return WorldShelf.take_back("Vieux~1"),
		"vider la corbeille": func() -> Dictionary: return WorldShelf.empty_bin(["Vieux~1"]),
		"revenir en arrière": func() -> Dictionary: return WorldShelf.go_back(HERE, YESTERDAY),
		"revenir en arrière, sans pouvoir tout copier": func() -> Dictionary: return WorldShelf.go_back(HERE, YESTERDAY),
	}


## Chaque coupure ; les refus, un geste sur trois pour ceux d'une seule sorte (chacun avec
## l'option --tout de tools/run_tests.sh : plusieurs minutes).
func _test_each_step(title: String) -> void:
	var op: Callable = _ops()[title]
	var odd := title.contains("sans")
	var back := title.begins_with("revenir")
	WorldHold.tick_ms = 1
	WorldHold.patience_ms = 50
	_set_scene(odd)
	var before := _shown()
	var mine := _mark(WorldSave.world_dir(HERE))
	_calm()
	t.check(op.call()["ok"], "sans coupure")
	var n := _steps
	var after := _shown()
	t.check(after != before and _yard_is_quiet(back), "%d gestes" % n)
	_much_later()
	t.check(_shown() == after and _yard_is_quiet() and mine in _marks(after) + _copied_marks(), "une heure après : le chantier est vide, et rien d'autre n'a changé")
	var olds := 0
	for k in n:
		_set_scene(odd)
		_cut(k)
		op.call()
		_calm()
		var name := "coupé au geste %d" % k
		_quiet(_marks(_shown()).slice(0, _shown()[0].size()).all(func(m: String) -> bool: return m in _marks(before) + _marks(after)), name + " : une version plus ancienne ne verrait que des mondes")
		_relaunch()
		var s := _shown()
		_quiet(s == before or s == after, "%s : %s" % [name, s])
		_quiet(_yard_is_quiet(back), name + " : chantier vide")
		_much_later()
		_quiet(_shown() == s and _yard_is_quiet(), "%s, une heure après : %s" % [name, _shown()])
		_quiet(mine in _marks(s) + _copied_marks(), name + " : le monde d'aujourd'hui")
		if s == before:
			olds += 1
			_quiet(op.call()["ok"] and _shown() == after, name + " : refait ensuite, il aboutit")
	t.check(olds > 0 and olds < n or title.contains("casse"), "%d coupures : %d fois l'ancien état, %d fois le nouveau" % [n, olds, n - olds])
	var refused := 0
	var every := OS.get_cmdline_user_args().has("--tout")
	for only: String in ["", "renommer", "effacer"]:
		for k in range(0, n + 1, 1 if only.is_empty() or every else 3):
			for m: int in [1, 9999] if not every else [1, 2, 3, WS.FILE_TRIES, 2 * WS.FILE_TRIES, 9999]:
				_set_scene(odd)
				_fail(k, m, only)
				var told: Dictionary = op.call()
				_calm()
				var name := "%d refus « %s » dès le geste %d (rendu : %s)" % [m, only, k, WorldShelf.Why.find_key(told["why"])]
				_quiet(mine in _marks(_shown()) + _copied_marks() + _yard_marks(), name + " : le monde d'aujourd'hui")
				_quiet(told["ok"] or _shown() == before or told["why"] == WorldShelf.Why.LATER, name + " : refusé, rien n'a changé : %s" % [_shown()])
				_much_later()
				var s := _shown()
				if s != before and s != after: # ancien à la corbeille plutôt qu'en copie
					_quiet(back and _marks(s).has(mine) and _marks(s).size() == _marks(before).size() + 1, "%s : réparé %s" % [name, s])
				_quiet(mine in _marks(s) + _copied_marks() and _yard_is_quiet(), name + " : réparé, il est là")
				_quiet(told["ok"] or told["why"] == WorldShelf.Why.LATER or s == before, name + " : refusé, et pourtant fait plus tard")
				refused += int(not told["ok"])
	t.check(refused > 0, "%d gestes refusés" % refused)
	if title in ["dupliquer", "revenir en arrière"]:
		for k in range(1, 40):
			_set_scene()
			_lose(k)
			var told: Dictionary = op.call()
			_calm()
			var s := _shown()
			_quiet(s == (after if told["ok"] else before) or (told["ok"] and told.get("binned", false) and mine in _marks(s)),
				"le fichier écrit nº %d perd sa moitié en silence : %s, %s" % [k, told, s])
	WorldHold.tick_ms = WS.HOLD_TICK_MS
	WorldHold.patience_ms = WS.HOLD_ANSWER_WAIT_MS


const ON := {WS.RULE_WAYSTONE_TRAVEL: true}
const OFF := {WS.RULE_WAYSTONE_TRAVEL: false}


func _read_world(name := HERE) -> Dictionary:
	return SafeFile.read_json(WorldSave.world_dir(name).path_join("world.json"))


func _write_rules(rules: Variant, more := {}) -> void:
	var data := _read_world()
	data["rules"] = rules
	data.merge(more, true)
	if rules == null:
		data.erase("rules")
	_put(WorldSave.world_dir(HERE).path_join("world.json"), JSON.stringify(data))


func _test_options() -> void:
	WorldHold.tick_ms = 1
	WorldHold.patience_ms = 50
	var travels := func() -> bool: return WorldRules.from_dict(_read_world().get("rules"), false).waystone_travel()
	_set_scene()
	var odd := {"preset": "waystone:pelerinage", "overrides": {"autre:x": [1.5, "é"], WS.RULE_BODY: false}, "futur": {"a": 1}}
	_write_rules(odd, {"inconnu": {"b": [1, 2.25, null]}, "world_time": 4.123456789012345})
	var before := _read_world()
	var body := _others()
	t.check(WorldShelf.options(HERE) == {"why": WorldShelf.Why.NONE, "values": OFF.merged({WS.RULE_GREAT_BEASTS: false}), "refusals": {WS.RULE_WAYSTONE_TRAVEL: WorldShelf.Why.NONE, WS.RULE_GREAT_BEASTS: WorldShelf.Why.NONE}}, "éteinte, elle se change")
	t.check(WorldShelf.set_options(HERE, ON)["ok"] and travels.call(), "allumée")
	var now := _read_world()
	t.check(now["rules"]["overrides"].get(WS.RULE_WAYSTONE_TRAVEL) == true and WorldShelf.options(HERE)["values"] == ON.merged({WS.RULE_GREAT_BEASTS: false}), "écrite dans « overrides »")
	now["rules"]["overrides"].erase(WS.RULE_WAYSTONE_TRAVEL)
	t.check(now == before and _others() == body, "rien d'autre n'a changé, ni dans world.json, ni à côté")
	t.check(WorldShelf.set_options(HERE, OFF)["ok"] and _read_world() == before, "éteinte : absente, tout est comme avant")
	_calm()
	t.check(WorldShelf.set_options(HERE, OFF)["ok"] and not Array(_seen).any(func(s: String) -> bool: return s.contains("world.json")), "déjà ainsi : rien ne s'écrit")
	var copies := SafeFile.files(WorldBackups.root().path_join("A~1"))
	for i in 10:
		WorldShelf.set_options(HERE, ON if i % 2 == 0 else OFF)
	t.check(SafeFile.files(WorldBackups.root().path_join("A~1")) == copies and copies.size() == 1, "dix changements : ses copies sont les mêmes")
	# Ce qui ne se peut pas.
	var stones_off := {"preset": WS.RULES_BALADE, "overrides": {WS.RULE_WAYSTONES: false}}
	for e: Array in [
			[stones_off, {}, ON, WorldShelf.Why.NO_STONES, "un monde sans pierres"],
			[{"preset": WS.RULES_BALADE, "overrides": {WS.RULE_WAYSTONE_TRAVEL: "loin"}}, {}, ON, WorldShelf.Why.NEWER, "une valeur inconnue"],
			[{"preset": WS.RULES_BALADE, "overrides": [1]}, {}, ON, WorldShelf.Why.NEWER, "des réglages d'une autre forme"],
			[{"preset": 4}, {}, ON, WorldShelf.Why.NEWER, "un préréglage d'une autre forme"],
			["futur", {}, ON, WorldShelf.Why.NEWER, "des règles d'une autre forme"],
			[{}, {"format_version": WS.SAVE_FORMAT_VERSION + 1}, ON, WorldShelf.Why.NEWER, "un monde d'un format plus récent"],
			[{}, {}, {"autre:option": true}, WorldShelf.Why.NEWER, "une option inconnue"],
			[{}, {}, {WS.RULE_WAYSTONE_TRAVEL: true, "autre:option": true}, WorldShelf.Why.NEWER, "une bonne et une inconnue : aucune des deux"],
			[{}, {}, {WS.RULE_WAYSTONE_TRAVEL: 1}, WorldShelf.Why.NEWER, "ni oui ni non"]]:
		_set_scene()
		_write_rules(e[0], e[1])
		var was := _mark(WorldSave.world_dir(HERE))
		var told := WorldShelf.set_options(HERE, e[2])
		t.check(not told["ok"] and told["why"] == e[3] and _mark(WorldSave.world_dir(HERE)) == was, "%s : refusé, rien n'a changé (%s)" % [e[4], WorldShelf.Why.find_key(told["why"])])
	_set_scene()
	_write_rules(null)
	t.check(WorldShelf.set_options(HERE, ON)["ok"] and travels.call() and _read_world()["rules"]["preset"] == WS.RULES_BALADE, "un monde d'avant les règles : en Balade, et l'option s'allume")
	t.check(WorldShelf.set_options("Personne", ON)["why"] == WorldShelf.Why.GONE and not DirAccess.dir_exists_absolute(WorldSave.world_dir("Personne")), "un monde parti : dit, et pas recréé")
	# Abîmé, absent : l'ouverture d'abord.
	for bad: Variant in ["", "{\"seed\"", null]:
		_set_scene()
		var path := WorldSave.world_dir(HERE).path_join("world.json")
		if bad == null:
			DirAccess.rename_absolute(path, path + ".tmp")
		else:
			_put(path, bad)
		var was: Variant = _mark(WorldSave.world_dir(HERE))
		t.check(WorldShelf.options(HERE)["why"] == WorldShelf.Why.NOT_READ and WorldShelf.set_options(HERE, ON)["why"] == WorldShelf.Why.NOT_READ
			and _mark(WorldSave.world_dir(HERE)) == was, "world.json %s : à ouvrir d'abord, et pas touché" % ("absent" if bad == null else "abîmé"))
	# Tenu ailleurs.
	_set_scene()
	var hold := WorldHold.take(WorldSave.world_dir(HERE))
	_busy.append(hold)
	t.check(WorldShelf.set_options(HERE, ON)["why"] == WorldShelf.Why.OPEN_ELSEWHERE and not travels.call(), "ouvert ailleurs : refusé")
	hold.release()
	_leave_claim(WorldSave.world_dir(HERE), 50, {"port": _listener().get_local_port()})
	t.check(WorldShelf.set_options(HERE, ON)["why"] == WorldShelf.Why.SILENT and not travels.call(), "tenu par un jeu muet : jamais de force")
	# Repris par un autre jeu juste avant d'écrire : le monde est à lui.
	_set_scene()
	SafeFile.probe = func(what: String, path: String) -> Error:
		if what == "ecrire" and path.ends_with("world.json.tmp"):
			_leave_claim(WorldSave.world_dir(HERE), 50, {"port": _listener().get_local_port()})
		return OK
	var late := WorldShelf.set_options(HERE, ON)
	_calm()
	t.check(late["why"] == WorldShelf.Why.OPEN_ELSEWHERE and not travels.call(), "repris pendant le geste : plus un octet (%s)" % WorldShelf.Why.find_key(late["why"]))
	# La copie d'avant la mise à jour se fait quand même, à la première ouverture.
	for how: String in ["copie d'avant", "sans copie"]:
		_set_scene()
		var dir := WorldBackups.root().path_join("A~1")
		var was := _mark(WorldSave.world_dir(HERE))
		if how == "sans copie":
			SafeFile.erase_tree(dir)
			DirAccess.remove_absolute(WorldSave.world_dir(HERE).path_join("copies.json"))
		else:
			var about := WorldBackups.describe(_world("hier"), HERE, WorldBackups.OPENED)
			about["protocole"] = WS.PROTOCOL_VERSION - 1
			DirAccess.remove_absolute(dir.path_join(YESTERDAY))
			WorldBackups.pack(_world("hier"), dir.path_join(YESTERDAY), about, 0)
		WorldShelf.set_options(HERE, ON)
		var guard := WorldGuard.new(null)
		t.check(guard.open(HERE, true) == "", "il s'ouvre")
		guard.close(false)
		var whys := WorldShelf.copies(HERE).map(func(c: Dictionary) -> String: return c["why"])
		t.check(whys.count(WorldBackups.VERSION) == 1 and (how != "sans copie" or was in _copied_marks()), "%s : une copie « avant la mise à jour » (%s)" % [how, whys])
	WorldHold.tick_ms = WS.HOLD_TICK_MS
	WorldHold.patience_ms = WS.HOLD_ANSWER_WAIT_MS


## Le contenu du monde sans `world.json`.
func _others() -> String:
	var files: Dictionary = WorldBackups.read_all(WorldSave.world_dir(HERE))
	files.erase("world.json")
	files.erase("world.json.tmp")
	return WorldBackups.print_of(files)


func _test_options_steps(bare: bool) -> void:
	WorldHold.tick_ms = 1
	WorldHold.patience_ms = 50
	var scene := func() -> void:
		_set_scene()
		if bare:
			var probe := SafeFile.probe
			SafeFile.probe = Callable()
			SafeFile.erase_tree(WorldBackups.root().path_join("A~1"))
			SafeFile.remove(WorldSave.world_dir(HERE).path_join("copies.json"))
			SafeFile.probe = probe
	scene.call()
	var old := _read_world()
	var mine := _mark(WorldSave.world_dir(HERE))
	var body := _others()
	_calm()
	t.check(WorldShelf.set_options(HERE, ON)["ok"], "sans coupure")
	var n := _steps
	var new := _read_world()
	t.check(new != old and _others() == body and (not bare or mine in _copied_marks()) and _yard_is_quiet(), "%d gestes%s" % [n, ", une copie d'abord" if bare else ""])
	var whole := func(name: String) -> void:
		var is_new := _read_world() == new
		_quiet((is_new or _read_world() == old) and _others() == body, name + " : l'ancien ou le nouveau, entier")
		_quiet(not bare or not is_new or mine in _copied_marks(), name + " : changé, il a sa copie")
	var olds := 0
	for k in n:
		scene.call()
		_cut(k)
		WorldShelf.set_options(HERE, ON)
		_calm()
		var name := "coupé au geste %d" % k
		SafeFile.erase_tree(WorldSave.world_dir(HERE).path_join(".verrou")) # le jeu est mort
		whole.call(name)
		olds += int(_read_world() == old)
		_much_later()
		whole.call(name + ", relancé")
		_quiet(WorldShelf.set_options(HERE, ON)["ok"] and _read_world() == new, name + " : refait ensuite, il aboutit")
	t.check(olds > 0 and olds < n, "%d coupures : %d fois l'ancien, %d fois le nouveau" % [n, olds, n - olds])
	var refused := 0
	for only: String in ["", "ecrire", "poser", "creer"]:
		for k in n + 1:
			for m: int in [1, WS.FILE_TRIES, 9999]:
				scene.call()
				_fail(k, m, only)
				var told := WorldShelf.set_options(HERE, ON)
				_calm()
				var name := "%d refus « %s » dès le geste %d (rendu : %s)" % [m, only, k, WorldShelf.Why.find_key(told["why"])]
				whole.call(name)
				_quiet((_read_world() == new) == told["ok"], name + " : ce qui est dit est ce qui est")
				_quiet(not FileAccess.file_exists(WorldSave.world_dir(HERE).path_join("world.json.tmp")) or m > 1 and only.is_empty(), name + " : rien ne traîne")
				refused += int(not told["ok"])
	t.check(refused > 0, "%d gestes refusés" % refused)
	for k in range(1, 12):
		scene.call()
		_lose(k)
		var told := WorldShelf.set_options(HERE, ON)
		_calm()
		whole.call("le fichier écrit nº %d perd sa moitié en silence (%s)" % [k, told["ok"]])
		_quiet((_read_world() == new) == told["ok"], "et c'est dit")
	WorldHold.tick_ms = WS.HOLD_TICK_MS
	WorldHold.patience_ms = WS.HOLD_ANSWER_WAIT_MS


func _test_held_meanwhile() -> void:
	WorldHold.tick_ms = 1
	_set_scene()
	var home := WorldSave.world_dir(HERE)
	var free: Array[String] = []
	var looked := [0]
	SafeFile.probe = func(what: String, path: String) -> Error:
		if not _yard_is_quiet(true) and DirAccess.dir_exists_absolute(home): # tant que le geste n'est pas fini
			looked[0] += 1
			if WorldHold.look(home) != WorldHold.Found.OPEN_HERE:
				free.append("%s %s" % [what, path.get_file()])
		return OK
	var told := WorldShelf.go_back(HERE, YESTERDAY)
	_calm()
	t.check(told["ok"] and looked[0] > 20 and free.is_empty(), "%d gestes regardés, libre à : %s" % [looked[0], free])
	WorldHold.tick_ms = WS.HOLD_TICK_MS


## Une vérification parmi des centaines : comptée seulement si elle échoue.
func _quiet(good: bool, what: String) -> void:
	if not good:
		t.check(false, what)


# --- Le chantier ----------------------------------------------------------------------------------------

func _test_repair() -> void:
	_set_scene()
	var yard := WorldShelf.yard()
	t.check(_relaunch() == 0 and not DirAccess.dir_exists_absolute(yard), "rien à faire : rien de créé")
	_put(yard.path_join("travail~a/note.json"), '{"quoi": "mise_a_jour", "format": 2}')
	_put(yard.path_join("travail~a/ancien/world.json"), "le seul")
	_put(yard.path_join("travail~b/note.json"), PackedByteArray([0, 0]))
	_put(yard.path_join("travail~b/ancien/world.json"), "{}")
	_put(yard.path_join("travail~c/note.json.tmp"), "")
	_relaunch()
	t.check(_text(yard.path_join("travail~a/ancien/world.json")) == "le seul", "un travail d'une version plus récente attend")
	t.check(Array(WorldShelf._jobs()) == ["travail~a"] and SafeFile.dirs(WorldShelf.trash()).size() == 2, "note illisible : le monde va à la corbeille ; travail pas commencé : effacé")
	# Une note oubliée ne désigne jamais un autre monde.
	_set_scene()
	_fail(0, 9999, "effacer")
	_empty_bin()
	_calm()
	_lay(WorldSave.world_dir("Vieux"), _world("autre vieux"))
	WorldShelf.throw_away("Vieux")
	_relaunch()
	t.check(_shown()[1].size() == 1 and _shown()[1][0][1] == _mark(WorldShelf.trash().path_join(SafeFile.dirs(WorldShelf.trash())[0])) and _shown()[1][0][1] != "PAS UN MONDE",
		"le second « Vieux » est toujours à la corbeille : %s" % [_shown()[1]])
	# Le nom repris entre les deux renommages d'un retour.
	for blocked: bool in [false, true]:
		_set_scene(true)
		_calm()
		WorldShelf.go_back(HERE, YESTERDAY)
		var at := _seen.find("renommer monde")
		_set_scene(true)
		_cut(at)
		WorldShelf.go_back(HERE, YESTERDAY)
		_calm()
		_lay(WorldSave.world_dir(HERE), _world("intrus"))
		if blocked:
			_fail(0, 2 * WS.FILE_TRIES, "renommer")
			_relaunch()
			_calm()
			t.check(_yard_marks().size() == 2, "rien ne bouge : les deux attendent au chantier")
		_relaunch()
		t.check(_shown()[0].size() == 3 and _shown()[1].size() == 2 and WorldShelf._jobs().is_empty(), "l'intrus reste, le monde revient sous un autre nom, l'ancien est à la corbeille : %s" % [_shown()])
	# Chantier resté pris par un port muet : on n'attend pas le joueur pour autant.
	_set_scene()
	WorldHold.patience_ms = 100
	_leave_claim(yard, 3, {"port": _listener().get_local_port()})
	_put(yard.path_join("travail~a/note.json"), '{"quoi": "double", "format": 1}')
	_put(yard.path_join("travail~a/extrait/x"), "1")
	t.check(_relaunch() == 1 and WorldShelf._jobs().is_empty(), "port muet : réparé quand même")
	var busy := WorldHold.take(yard)
	_busy.append(busy)
	_put(yard.path_join("travail~a/note.json"), '{"quoi": "double", "format": 1}')
	t.check(_relaunch() == -1 and WorldShelf._jobs().size() == 1, "un vrai jeu au travail : on le laisse finir")
	busy.release()
	# Une création coupée avant world.json, un monde tenu en train de naître.
	DirAccess.make_dir_recursive_absolute(WorldSave.world_dir("Coupé/.verrou/prise_1"))
	_put(WorldSave.world_dir("Coupé 2/world.json.tmp"), "{\"se")
	_put(WorldSave.world_dir("Presque/world.json.tmp"), _world("a")["world.json"])
	var born := WorldHold.take(WorldSave.world_dir("Naissant"))
	_busy.append(born)
	_relaunch()
	var left := Array(SafeFile.dirs(WorldSave.saves_root))
	t.check(not left.has("Coupé") and not left.has("Coupé 2") and left.has("Presque") and left.has("Naissant"), "retirés : %s" % [left])
	WorldHold.patience_ms = WS.HOLD_ANSWER_WAIT_MS


# --- Noms, liste, corbeille ---------------------------------------------------------------------------------

func _test_names() -> void:
	for pair: Array in [["..", ""], [" . ", ""], [".cache", "cache"], ["__test", "test"], ["CON", "Monde CON"], ["con.txt", "Monde con.txt"],
			["Com1", "Monde Com1"], ["Fin. ", "Fin"], ["a/b", "a b"], ["Île: verte", "Île verte"], ["L'île ?", "L'île"], ["Chez\tZoé", "Chez Zoé"],
			["x".repeat(90), "x".repeat(32)], ["…", "…"], ["_ _a", "a"], ["Concorde", "Concorde"], ["Zoé  &  Léa", "Zoé & Léa"], ["a\\b*c\"d|e<f>g", "a b c d e f g"]]:
		t.check(WorldShelf.clean_name(pair[0]) == pair[1], "« %s » -> « %s »" % [pair[0], WorldShelf.clean_name(pair[0])])
	_set_scene()
	_lay(WorldSave.world_dir("Île d'été"), _world("ile"))
	_lay(WorldSave.world_dir("y".repeat(32)), _world("long"))
	t.check(WorldShelf.taken_by("ILE D'ETE") == "Île d'été" and WorldShelf.taken_by("I\u0302le d'e\u0301te\u0301") == "Île d'été", "sans casse ni accents, composés ou non")
	t.check(WorldShelf.taken_by("Île d'été", "Île d'été") == "" and WorldShelf.taken_by("Autre") == "", "pas soi-même")
	t.check(WorldShelf.free_name(HERE) == HERE + " 2" and WorldShelf.free_name("Neuf") == "Neuf" and WorldShelf.free_name("y".repeat(32)) == "y".repeat(30) + " 2", "noms libres : %s" % WorldShelf.free_name("y".repeat(32)))
	var taken := WorldShelf.rename("Voisin", "mon ARCHIPEL")
	t.check(not taken["ok"] and _shown()[0].size() == 4, "nom déjà pris : rien ne change")
	t.check(not WorldShelf.rename("Voisin", " ./ ")["ok"], "nom vide : rien ne change")
	t.check(WorldShelf.rename("Voisin", "a/b")["name"] == "a b" and _mark(WorldSave.world_dir("a b")) != "PAS UN MONDE", "nom permis dit au retour")
	t.check(WorldShelf.rename("Parti", "Ailleurs")["why"] == WorldShelf.Why.GONE, "monde disparu : dit")


func _test_list() -> void:
	_set_scene()
	_lay(WorldSave.world_dir("__outil"), _world("outil"))
	_put(WorldSave.world_dir("Voisin").path_join("world.json"), "abîmé") # sans copie
	_put(WorldSave.world_dir(HERE).path_join("world.json"), "abîmé") # une copie
	_put(WorldSave.world_dir("Sans tête/chunks/0_0_0.bin"), "x") # world.json disparu
	DirAccess.make_dir_recursive_absolute(WorldSave.world_dir("Vide/.verrou/prise_1"))
	_lay(WorldSave.world_dir("Bon"), _world("bon"))
	var by := {}
	for e in WorldShelf.list():
		by[e["name"]] = e
	var names := by.keys()
	names.sort()
	t.check(names == ["Bon", HERE, "Sans tête", "Voisin"], "tous, sauf l'outil et la création coupée : %s" % [names])
	t.check(by["Bon"]["state"] == WorldShelf.State.READY and by["Bon"]["played_at"] == "2026-12-20T10:00:00" and by["Bon"]["rules"] == "Voyage" and by["Bon"]["day"] == 5
		and by["Bon"]["had_guests"] and not by["Bon"]["mend"], "un monde sain : %s" % [by["Bon"]])
	t.check(by[HERE]["state"] == WorldShelf.State.READY and by[HERE]["mend"] and by[HERE]["rules"] == "Voyage" and by[HERE]["day"] == 5, "abîmé avec une copie : il s'ouvrira")
	t.check(by["Voisin"]["state"] == WorldShelf.State.UNREADABLE and by["Sans tête"]["state"] == WorldShelf.State.UNREADABLE, "abîmé sans copie")
	var c := WorldShelf.copies(HERE)
	t.check(c.size() == 1 and c[0]["id"] == YESTERDAY and c[0]["readable"] and c[0]["day"] == 5 and WorldDates.seconds(c[0]["made_at"]) > 0, "ses copies : %s" % [c])
	t.check(WorldShelf.copies("Voisin").is_empty(), "sans copie")
	var hold := WorldHold.take(WorldSave.world_dir("Bon"))
	_busy.append(hold)
	var states := WorldShelf.states()
	t.check(states["Bon"] == WorldShelf.State.OPEN_ELSEWHERE and states[HERE] == WorldShelf.State.READY and not states.has("__outil"), "où en sont-ils : %s" % [states])
	for gesture: Callable in [WorldShelf.rename.bind("Bon", "Neuf"), WorldShelf.make_double.bind("Bon"), WorldShelf.throw_away.bind("Bon"), WorldShelf.go_back.bind("Bon", YESTERDAY)]:
		var told: Dictionary = gesture.call()
		t.check(not told["ok"] and told["why"] == WorldShelf.Why.OPEN_ELSEWHERE and hold.is_mine() and _mark(WorldSave.world_dir("Bon")) != "PAS UN MONDE", "%s : un monde ouvert ne bouge pas" % gesture.get_method())
		t.check(WorldTexts.why(told["why"], "Bon").contains("déjà ouvert"), "et le jeu le dit")


func _test_bin() -> void:
	_set_scene()
	WorldShelf.throw_away(HERE)
	var b := WorldShelf.bin()
	t.check(b.size() == 2 and b[0]["name"] == HERE and b[1]["name"] == "Vieux" and b[0]["rules"] == "Voyage" and b[0]["day"] == 5 and not b[0]["only_copies"]
		and WorldDates.day_text(b[0]["thrown_at"]) == "aujourd'hui", "le dernier jeté d'abord : %s" % [b])
	_lay(WorldSave.world_dir(HERE), _world("neuf"))
	var back := WorldShelf.take_back(b[0]["id"])
	t.check(back["ok"] and back["name"] == HERE + " 2" and WorldBackups.read_all(WorldSave.world_dir(back["name"])) == _world("moi") and WorldShelf.copies(back["name"]).size() == 1,
		"récupéré sous un autre nom, avec ses copies : %s" % [back])
	t.check(not FileAccess.file_exists(WorldSave.world_dir(back["name"]).path_join("corbeille.json")), "sans son étiquette")
	# Son dossier effacé à la main : il ne reste que ses copies.
	SafeFile.erase_tree(WorldSave.world_dir(back["name"]))
	t.check(WorldShelf.bin().size() == 1, "un monde du même nom ne dit pas où sont les siennes : dans le doute, rien")
	SafeFile.erase_tree(WorldSave.world_dir(HERE))
	b = WorldShelf.bin()
	t.check(b.size() == 2 and b[0]["only_copies"] and b[0]["id"] == "copies:A~1" and b[0]["name"] == HERE and b[0]["day"] == 5, "ses copies seulement, sous le dernier nom du monde : %s" % [b])
	back = WorldShelf.take_back("copies:A~1")
	t.check(back["ok"] and WorldBackups.read_all(WorldSave.world_dir(HERE)) == _world("hier") and WorldBackups.folder_of(WorldSave.world_dir(HERE)) == "A~1", "refait de la dernière copie : %s" % [back])
	t.check(WorldShelf.bin().size() == 1, "il n'est plus à la corbeille")
	# Un lien illisible : dans le doute, aucune copie n'est dite « sans monde ».
	SafeFile.erase_tree(WorldSave.world_dir(HERE))
	_put(WorldSave.world_dir("Voisin").path_join("copies.json"), "abîmé")
	t.check(WorldShelf.bin().size() == 2, "le lien abîmé d'un monde ne cache pas les copies d'un autre")
	for doubt: PackedByteArray in [_world("hier")["world.json"], "abîmé".to_utf8_buffer()]:
		_put(WorldSave.world_dir("Voisin").path_join("world.json"), doubt)
		t.check(WorldShelf.bin().size() == 1, "dans le doute, on ne propose pas de les effacer")
	_put(WorldSave.world_dir("Voisin").path_join("world.json"), _world("voisin")["world.json"])
	_put(WorldSave.world_dir("Voisin").path_join("copies.json"), "{\"dossier\": \"W~1\"}")
	t.check(_empty_bin()["ok"] and WorldShelf.bin().is_empty() and SafeFile.dirs(WorldBackups.root()).is_empty(), "vidée, copies comprises")
	for other: bool in [true, false]:
		_set_scene()
		_put(WorldSave.world_dir("Voisin").path_join("copies.json"), "abîmé")
		if not other:
			_put(WorldSave.world_dir("Voisin").path_join("world.json"), _world("hier")["world.json"])
		WorldShelf.throw_away(HERE)
		t.check(_empty_bin()["ok"] and DirAccess.dir_exists_absolute(WorldBackups.root().path_join("A~1")) == not other, "vidée : ses copies s'effacent, sauf si elles sont peut-être à celui dont le lien est abîmé (%s)" % other)
	# Le double garde l'identifiant ; il aura ses propres copies.
	_set_scene()
	var twin := WorldShelf.make_double(HERE, "Le même")
	t.check(twin["ok"] and twin["name"] == "Le même" and WorldBackups.read_all(WorldSave.world_dir("Le même")) == _world("moi")
		and WorldShelf.copies("Le même").is_empty() and WorldShelf.copies(HERE).size() == 1, "double : même contenu, pas les mêmes copies")
	_set_scene(true)
	twin = WorldShelf.make_double(HERE)
	t.check(twin["ok"] and twin["left"] == ["film.mp4"], "ce qu'il n'a pas pu emporter se dit : %s" % [twin])
	# Revenir, puis revenir de ce retour.
	_set_scene()
	var went := WorldShelf.go_back(HERE, YESTERDAY)
	var c := WorldShelf.copies(HERE)
	t.check(went["ok"] and not went["binned"] and WorldBackups.read_all(WorldSave.world_dir(HERE)) == _world("hier") and c.size() == 2 and c[0]["why"] == "retour", "revenu : %s" % [c])
	went = WorldShelf.go_back(HERE, c[0]["id"])
	t.check(went["ok"] and WorldBackups.read_all(WorldSave.world_dir(HERE)) == _world("moi"), "et reparti d'où l'on venait")
	t.check(not WorldShelf.go_back(HERE, "../../x.zip")["ok"] and not WorldShelf.go_back(HERE, "")["ok"], "une copie qui n'existe pas")


func _test_dates() -> void:
	var now := WorldDates.seconds("2026-12-25T10:00:00")
	var said := func(utc: String, bias := 60) -> String: return WorldDates.moment_text(utc, now, bias).replace("\u00a0", " ")
	t.check(said.call("2026-12-25T09:07:00") == "aujourd'hui à 10 h 07" and said.call("2026-12-24T20:14:09") == "hier à 21 h 14", "aujourd'hui, hier : %s" % said.call("2026-12-24T20:14:09"))
	t.check(said.call("2026-12-24T23:30:00") == "aujourd'hui à 0 h 30" and said.call("2026-12-24T23:30:00", 0) == "hier à 23 h 30", "le jour est celui de l'ordinateur")
	t.check(said.call("2026-12-22T09:02:00") == "il y a 3 jours, à 10 h 02" and said.call("2026-12-01T09:02:00") == "le 1er décembre à 10 h 02", "puis la date")
	t.check(said.call("2025-12-03T09:02:00") == "le 3 décembre 2025 à 10 h 02" and said.call("2027-01-02T09:02:00") == "le 2 janvier 2027 à 10 h 02", "une autre année, une date à venir")
	t.check(said.call("") == "" and said.call("n'importe quoi") == "" and said.call("2026-99-99T00:00:00") == "", "illisible : rien")
	t.check(WorldDates.moment_text("2026-12-24T20:14:09", now, 60).contains("21\u00a0h\u00a014"), "l'heure ne se coupe pas")
	t.check(WorldTexts.of("hier à 21 h 14") == "d'hier à 21 h 14" and WorldTexts.of("le 3 décembre à 9 h 05") == "du 3 décembre à 9 h 05", "la copie d'hier, du 3 décembre")
