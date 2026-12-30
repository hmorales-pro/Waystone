extends RefCounted
## Tests des grandes créatures (docs/plan_creatures.md §9, étape G1) : leurs lieux, leur
## itinéraire, leur horloge, leur corps, leur sauvegarde, et rien du tout quand la règle est
## fausse ; appelés par tests/run_tests.gd dont ils emploient les outils (`t`).
## "--only=grandes créatures :". Beaucoup de graines : tools/great_sites_check.gd.

const SEEDS := 50
const NEST := [700, 90, 640]

var t: Object
var _opened := "" # l'essai qui a ouvert le monde de test en dernier


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("grandes créatures : la règle, le sel, le registre", _test_rule)
	t._test("grandes créatures : un itinéraire, la même place partout", _test_route)
	t._test("grandes créatures : jamais plus vite que sa vitesse", _test_speed)
	t._test("grandes créatures : itinéraires illisibles", _test_route_bad)
	t._test("grandes créatures : l'horloge ne recule jamais", _test_clock)
	t._test("grandes créatures : leur corps", _test_shape)
	t._test("grandes créatures : leurs lieux, cinquante graines", _test_sites)
	t._test("grandes créatures : leurs pages sont à soi", _test_journal)
	t._test("grandes créatures : règle fausse, rien", _test_off)
	t._test("grandes créatures : le serveur les place et les garde", _test_keeper)
	t._test("grandes créatures : ce qui ne se lit pas reste", _test_unreadable)
	t._test("grandes créatures : jamais sur une base ni un ouvrage", _test_free)
	t._test("grandes créatures : l'option d'un monde", _test_option)
	t._test("grandes créatures : décocher, puis recocher", _test_option_again)
	t._test("grandes créatures : chez le joueur, la même place", _test_player)
	t._test("grandes créatures : le dos du dragon, et son dessin", _test_nest)
	t._test("grandes créatures : le corps du dragon se tient", _test_body)
	t._test("grandes créatures : la scène du réveil, vue de sa pierre", _test_scene)
	t._test("grandes créatures : le nid se garde, le dos porte", _test_kept)
	t._test("grandes créatures : quand il se réveille, et une seule fois", _test_waking)
	t._test("grandes créatures : réveils sans pierre, sans témoin", _test_waking_alone)
	t._test("grandes créatures : partis avant ses yeux ouverts, tout est à refaire", _test_missed)
	t._test("grandes créatures : on a bâti à son nid", _test_built_home)
	t._test("grandes créatures : revenu là où il s'est recouché", _test_return)
	t._test("grandes créatures : le dragon à l'écran", _test_actor)
	t._test("grandes créatures : des dessins faits dans un fil, sans attendre une image", _test_no_readback)
	t._test("grandes créatures : l'essai du dragon, joué", _test_trial)


func _file() -> String:
	return WorldSave.world_dir(t.TEST_WORLD).path_join(WorldSave.GREAT_FILE)


## Un monde neuf à la première ouverture de chaque essai : celui d'avant a pu l'abîmer exprès.
func _start(on: Variant = true) -> GameServer:
	_fresh()
	t._ws_world = World.new()
	t._ws_server = GameServer.new()
	t._ws_server.world = t._ws_world
	t.root.add_child(t._ws_server)
	var overrides := {WS.RULE_ANIMALS: false}
	if on != null:
		overrides[WS.RULE_GREAT_BEASTS] = on
	if t._ws_server.start(t.TEST_WORLD, t.TEST_SEED, WS.RULES_DEFAULT, false, overrides) != OK:
		t.check(false, "démarrage du serveur de test")
	return t._ws_server


func _fresh() -> void:
	if _opened != t._current:
		_opened = t._current
		t._cleanup_test_world()


## Le fichier des grandes créatures, écrit avant d'ouvrir le monde.
func _store(text: String) -> void:
	_fresh()
	t._ws_store_file(text, WorldSave.GREAT_FILE)


## Une joueuse, hors de la liste des présents : rien ne lui part.
func _player() -> ServerPlayer:
	return ServerPlayer.new(2, "Ana", "")


## Attend la fin de la recherche des lieux.
func _found(keeper: GreatKeeper) -> bool:
	var t0 := Time.get_ticks_msec()
	while keeper.status == GreatKeeper.Status.SEARCHING and Time.get_ticks_msec() - t0 < 60000:
		await t.physics_frame
	return keeper.status == GreatKeeper.Status.ACTIVE


func _path(seed_: int, n: int, more := {}) -> GreatRoute:
	var pts := PackedVector3Array()
	for i in n:
		var h := WorldFeatures.hash2(seed_, i, 7)
		pts.append(Vector3(h % 400, 60 + (h >> 9) % 40, (h >> 15) % 400))
	return GreatRoute.make(pts, 12.5, 12.0, more)


func _test_rule() -> void:
	for preset: String in WS.RULES_PRESETS:
		t.check(not WorldRules.with_preset(preset).great_beasts_enabled(), "%s : un monde qui existe n'en a pas de lui-même" % preset)
	var r := WorldRules.from_dict({"preset": WS.RULES_BALADE, "overrides": {WS.RULE_GREAT_BEASTS: true}})
	t.check(r.great_beasts_enabled() and WorldRules.from_network(r.to_network()).great_beasts_enabled(), "réglage explicite, lu chez le joueur")
	r.overrides[WS.RULE_GREAT_BEASTS] = "oui"
	t.check(not r.great_beasts_enabled(), "réglage illisible : celui du préréglage")
	t.check(WS.GREAT_SALT == 19, "sel 19")
	t.check(GreatBeasts.registry().keys() == GreatKeeper.ALL and GreatBeasts.registry().is_read_only(), "trois créatures (%s)" % [GreatBeasts.registry().keys()])
	for key in GreatKeeper.ALL:
		t.check(GreatBeasts.beast(key)["speed"] > 0.0 and not Animals.registry().has(key), "%s : sa vitesse, et pas une bête" % key)
	t.check(GreatBeasts.beast("autre:chose").is_empty() and GreatBeasts.parse("{").is_empty()
		and GreatBeasts.parse("{\"beasts\": {\"a:b\": {\"speed\": -3}}}")["a:b"]["speed"] == WS.GREAT_DEFAULTS["speed"], "inconnue, illisible, valeur folle")


func _test_route() -> void:
	for more: Dictionary in [{}, {"turn": 30.0}, {"turn": 30.0, "loop": true}, {"turn": 8.0, "stops": {0: 3.0, 2: 10.0, 5: 4.0}},
			{"turn": 8.0, "loop": true, "stops": {0: 3.0, 3: 6.5}}]:
		var a := _path(3, 6, more)
		var b := GreatRoute.from_network(bytes_to_var(var_to_bytes(a.to_network())))
		var same := b != null
		for i in 400:
			var c := i * 1.37
			same = same and a.at(c) == b.at(c)
		t.check(same, "mêmes positions à la même seconde (%s)" % more)
	var stops := _path(3, 6, {"turn": 8.0, "stops": {2: 10.0}})
	var held := 0
	for i in 2000:
		held += int(not stops.at(12.5 + i * stops.duration / 2000.0)["moving"])
	t.check(absf(held * stops.duration / 2000.0 - 10.0) < 0.3, "dix secondes d'arrêt (%.1f)" % (held * stops.duration / 2000.0))
	t.check(stops.at(0.0)["pos"] == stops.points[0] and not stops.at(0.0)["moving"], "avant l'heure : au départ")
	var end := stops.at(1e6)
	t.check((end["pos"] as Vector3).distance_to(stops.points[5]) < 0.001 and end["done"], "après : à l'arrivée")
	var around := _path(3, 6, {"turn": 30.0, "loop": true})
	t.check((around.at(20.0)["pos"] as Vector3).distance_to(around.at(20.0 + around.duration)["pos"]) < 0.01 and not around.at(1e4)["done"], "une boucle revient au même point")
	var still := GreatRoute.standing(Vector3(3, 4, 5), 1.0).at(99.0)
	t.check(still["pos"] == Vector3(3, 4, 5) and still["yaw"] == 1.0 and not still["moving"], "posée là")
	var north := GreatRoute.make(PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -10)]), 0.0, 1.0)
	t.check(is_zero_approx(north.at(5.0)["yaw"]) and north.at(5.0)["pos"] == Vector3(0, 0, -5), "vers -z, cap 0")


func _test_speed() -> void:
	var worst := 0.0
	var spin := 0.0
	for s in 40:
		var r := _path(s, 8, {"turn": 30.0, "loop": s % 2 == 0, "stops": {3: 2.0}})
		var step := 1.0 / 30.0
		var from := 12.5
		var before := r.at(from)
		while from < 12.5 + minf(r.duration * 1.2, 220.0):
			from += step
			var now := r.at(from)
			worst = maxf(worst, (now["pos"] as Vector3).distance_to(before["pos"]) / step)
			if s % 2 == 1:
				spin = maxf(spin, (now["pos"] as Vector3).distance_to(before["pos"]))
			before = now
	t.check(worst <= 12.0 * 1.005, "au plus %.3f blocs/s pour 12" % worst)
	t.check(spin > 0.3, "et elle avance")


func _test_route_bad() -> void:
	var good := _path(1, 4).to_network()
	t.check(GreatRoute.from_network(good) != null, "bon")
	for change: Array in [["points", []], ["points", PackedVector3Array()], ["points", PackedVector3Array([Vector3(NAN, 0, 0)])],
			["speed", 0.0], ["speed", INF], ["speed", "vite"], ["turn", -1.0], ["start", NAN], ["stops", {9: 1.0}], ["stops", {0: -1.0}],
			["stops", 3], ["yaw", null]]:
		var bad := good.duplicate()
		bad[change[0]] = change[1]
		t.check(GreatRoute.from_network(bad) == null, "refusé : %s = %s" % change)
	t.check(GreatRoute.from_network(null) == null and GreatRoute.from_network({}) == null, "rien")
	t.check(GreatRoute.activity_of(99) == GreatRoute.Activity.REST and GreatRoute.activity_of("x") == GreatRoute.Activity.REST
		and GreatRoute.activity_of(1) == GreatRoute.Activity.ASLEEP, "activité inconnue : au repos")
	t.check(GreatRoute.Activity.values() == [0, 1, 2, 3, 4] and GreatRoute.Activity.keys() == ["REST", "ASLEEP", "WAKING", "MOVING", "WELCOMING"], "activités jamais réordonnées")
	# Points confondus, demi-tour : ni erreur, ni place folle.
	var odd := GreatRoute.make(PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3(9, 0, 0), Vector3.ZERO]), 0.0, 1.0, {"turn": 5.0})
	var fine := true
	for i in 40:
		fine = fine and (odd.at(i * 0.5)["pos"] as Vector3).is_finite() and is_finite(odd.at(i * 0.5)["yaw"])
	t.check(fine and absf(odd.length - 18.0) < 0.01, "demi-tour et points confondus")


func _test_clock() -> void:
	var c := GreatRoute.Clock.new()
	c.set_target(100.0)
	t.check(c.time == 100.0, "la première heure est prise telle quelle")
	var real := 100.0
	var worst := Vector2(INF, 0.0)
	for i in 6000: # retards et avances de deux secondes, images inégales
		var d := 0.008 + 0.03 * (WorldFeatures.hash2(5, i, 0) % 100) / 100.0
		real += d
		if i % 150 == 0:
			c.set_target(real + (WorldFeatures.hash2(6, i, 0) % 400) / 100.0 - 2.0)
		var before := c.time
		c.step(d)
		worst = Vector2(minf(worst.x, (c.time - before) / d), maxf(worst.y, (c.time - before) / d))
	t.check(worst.x >= WS.GREAT_CLOCK_SLOW - 0.001 and worst.y <= WS.GREAT_CLOCK_FAST + 0.001, "entre 0,9 et 1,1 fois sa vitesse (%s)" % worst)
	c.set_target(real)
	for i in 1500:
		real += 0.02
		c.step(0.02)
	t.check(absf(c.time - real) < 0.001, "elle rejoint le serveur (%.3f)" % (c.time - real))
	c.set_target(c.time + 60.0)
	c.step(0.02)
	t.check(c.jumped and absf(c.time - real - 60.02) < 0.01, "une minute d'écart : elle saute")
	c.step(0.02)
	t.check(not c.jumped, "une seule image")
	var held := c.time
	c.set_target(held - 100.0)
	for i in 50:
		c.step(0.02)
	t.check(c.time == held and not c.jumped, "le serveur est loin derrière : elle attend, sans reculer")
	c.set_target(NAN)
	c.step(0.02)
	t.check(is_finite(c.time), "heure folle ignorée")


func _test_shape() -> void:
	var asleep := GreatShape.of(GreatBeasts.TURTLE)
	t.check(not asleep.is_empty() and GreatShape.of(GreatBeasts.GIANT).is_empty() and GreatShape.of("autre:chose").is_empty(), "qui a un corps")
	var place := Transform3D(Basis(Vector3.UP, 1.0), Vector3(700.5, 90, 640.5))
	t.check(GreatShape.top_at(asleep, place, 700.5, 640.5, 90.0) > 92.0 and GreatShape.top_at(asleep, place, 720.0, 640.5, 90.0) == -INF, "dessus, et à côté")
	t.check(absf(GreatShape.top_at(asleep, place, 700.5, 640.5, 88.0) - GreatShape.top_at(asleep, place, 700.5, 640.5, 90.0) + 2.0) < 0.001, "posé sur le sol qu'il a sous lui")
	for case: Array in [[Vector3i(700, 91, 640), true], [Vector3i(700, 87, 640), true], [Vector3i(700, 86, 640), false],
			[Vector3i(700, 96, 640), false], [Vector3i(715, 90, 640), false]]:
		t.check(GreatShape.keeps(asleep, place, case[0], 90.0) == case[1], "%s gardé : %s" % case)
	var down := GreatShape.ray(asleep, place, Vector3(700.5, 110, 640.5), Vector3.DOWN)
	t.check(absf(110.0 - down - GreatShape.top_at(asleep, place, 700.5, 640.5, 90.0)) < 0.01, "la visée touche ce dessus (%.2f)" % down)
	t.check(GreatShape.ray(asleep, place, Vector3(700.5, 110, 640.5), Vector3.UP) == INF
		and GreatShape.ray(asleep, place, Vector3(730, 91, 640.5), Vector3.LEFT) < 30.0, "vers le ciel, rien ; de côté, son flanc")
	# D'accord avec les dessins retenus, là où l'on marche.
	var drawn: GDScript = load("res://tools/creatures/retenues.gd")
	for pair: Array in [["tortue", asleep]]:
		var faces: PackedVector3Array = drawn.fait(pair[0], "dort").maillage().get_faces()
		var gaps: Array[float] = []
		for z in range(-7, 8):
			for x in range(-5, 6):
				var body := GreatShape.top(pair[1], x, z)
				var top := -INF
				for i in range(0, faces.size(), 3):
					var hit: Variant = Geometry3D.segment_intersects_triangle(Vector3(x + 0.01, 3.9, z + 0.02), Vector3(x + 0.01, 0.4, z + 0.02), faces[i], faces[i + 1], faces[i + 2])
					top = maxf(top, hit.y) if hit != null else top
				if body > 0.8 and top > 0.4:
					gaps.append(absf(body - top))
		gaps.sort()
		t.check(gaps.size() > 40 and gaps[gaps.size() / 2] < 0.6 and gaps[int(gaps.size() * 0.9)] < 1.3,
			"%s : à %.2f bloc du dessin (moitié des points), %.2f (neuf sur dix)" % [pair[0], gaps[gaps.size() / 2], gaps[int(gaps.size() * 0.9)]])


## Les critères de tools/great_sites_check.gd (sol, arbres, pierre la plus proche, accès à
## pied, vue, eau), et deux calculs de suite identiques.
func _test_sites() -> void:
	var tool: GDScript = load("res://tools/great_sites_check.gd")
	var reports := []
	for s: int in t._waystone_test_seeds(SEEDS):
		reports.append({"seed": s})
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(k: int) -> void: tool.report(reports[k]), SEEDS, -1, true))
	for r: Dictionary in reports:
		t.check(r.get("errors", ["rien calculé"]).is_empty(), "graine %d : %s" % [r["seed"], r.get("errors")])
	var shape := WorldShape.new(t.TEST_SEED)
	var spawn := shape.find_spawn_point()
	var stones: Array[Vector3i] = []
	for s in WaystoneSites.plan(shape, spawn):
		stones.append(s["pos"])
	t.check(GreatSites.nest(shape, spawn, stones) == GreatSites.nest(WorldShape.new(t.TEST_SEED), spawn, stones)
		and GreatSites.loop(shape) == GreatSites.loop(WorldShape.new(t.TEST_SEED)), "deux fois les mêmes lieux")
	var alone := GreatSites.nest(shape, spawn, [])
	t.check(not alone.is_empty() and alone["stone"] == -1, "sans pierres, un nid quand même")
	t.check(GreatSites.nest(shape, spawn, stones, func(_r: Rect2i) -> bool: return false).is_empty()
		and GreatSites.loop(shape, func(_r: Rect2i) -> bool: return false).is_empty(), "tout est pris : aucun lieu, aucune erreur")


func _test_journal() -> void:
	t.check(Journal.CATEGORIES[-1] == Journal.GRANDES and Journal.PRIVATE_CATEGORIES.has(Journal.GRANDES), "catégorie à la fin, privée")
	var server := _start()
	var p: ServerPlayer = _player()
	server.journal_keeper.note(p, Journal.GRANDES, GreatBeasts.DRAGON)
	t.check(p.journal.has(Journal.GRANDES, GreatBeasts.DRAGON) and server.save.discoveries.to_network().get(Journal.GRANDES, {}).is_empty(), "notée, jamais réclamée comme découverte")
	var tab := JournalPanel.TAB_CATEGORIES.find(Journal.GRANDES)
	var pages := func(j: Journal) -> Array: return JournalPanel.page_entries(tab, j, false).map(func(e: Dictionary) -> String: return e["key"])
	t.check(pages.call(Journal.new()) == [] and pages.call(p.journal) == [GreatBeasts.DRAGON, GreatBeasts.GIANT], "ni page vide, ni promesse de celles qui ne se montrent pas (%s)" % [pages.call(p.journal)])
	for key: String in Animals.keys():
		t.check(not p.journal.has(Journal.ETAPES, Journal.ALL_ANIMALS), "« toutes les bêtes » attend les bêtes")
		server.journal_keeper.note(p, Journal.BETES, key)
	t.check(p.journal.has_all_animals(Animals.registry()), "et ne compte qu'elles")
	server.journal_keeper.note(p, Journal.GRANDES, GreatBeasts.TURTLE)
	t.check(pages.call(p.journal).size() == 3, "déjà notée, une autre garde sa page")
	t._stop_server_only()
	t._cleanup_test_world()


func _test_off() -> void:
	for on: Variant in [null, false]:
		var server := _start(on)
		await t._frames(3)
		t.check(server.great_keeper == null and server.get_node_or_null("GreatKeeper") == null, "ni nœud chez le serveur")
		var p: ServerPlayer = _player()
		t.check(server.world_info_for(p, [])["great"] == null, "ni rien dans ce qui part")
		t._stop_server_only()
		t.check(not FileAccess.file_exists(_file()), "ni fichier")
	# Un fichier déjà là (règle décochée) reste à l'octet près.
	var text := "{\"format\": 1, \"clock\": 7.25, \"beasts\": {\"waystone:peak_dragon\": {\"nest\": [1, 2, 3]}}}"
	_store(text)
	_start(false)
	t._stop_server_only()
	t.check(FileAccess.get_file_as_string(_file()) == text, "décochée : son fichier ne change pas")
	t._cleanup_test_world()


func _open(options := {}) -> GameServer:
	t._ws_world = World.new()
	t._ws_server = GameServer.new()
	t._ws_server.world = t._ws_world
	t.root.add_child(t._ws_server)
	if t._ws_server.start(t.TEST_WORLD, t.TEST_SEED, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false}, false, false, options) != OK:
		t.check(false, "démarrage du serveur de test")
	return t._ws_server


func _rules_kept() -> Dictionary:
	return SafeFile.read_json(WorldSave.world_dir(t.TEST_WORLD).path_join(WorldSave.WORLD_FILE))["rules"]


func _test_option() -> void:
	t._cleanup_test_world()
	var fresh := WorldRules.new_world_options()
	t.check(fresh == {WS.RULE_GREAT_BEASTS: true, WS.RULE_WAYSTONE_TRAVEL: false}, "monde neuf : cochée d'avance, elle seule (%s)" % [fresh])
	# Un monde neuf la garde ; l'annonce, une fois par joueur.
	var server := _open(fresh)
	t.check(_rules_kept()["overrides"] == {WS.RULE_GREAT_BEASTS: true} and server.rules().great_beasts_enabled(), "écrite dans ce monde (%s)" % [_rules_kept()])
	t.check(server.rules().summary() == "vol libre permis · grandes créatures", "dite avec ses règles (%s)" % server.rules().summary())
	var p := _player()
	t.check(server.world_info_for(p, [])["great_new"] == true, "l'annonce part")
	p.great["told"] = true
	var back := _player()
	back.load_dict(p.to_dict())
	t.check(server.world_info_for(back, [])["great_new"] == false, "une seule fois, même en revenant")
	var odd := _player()
	odd.load_dict({"great": "autrement"})
	t.check(server.world_info_for(odd, [])["great_new"] == false and odd.to_dict()["great"] == "autrement", "champ d'une autre version : gardé, et rien ne se répète")
	server.great_keeper.status = GreatKeeper.Status.UNREADABLE
	t.check(server.world_info_for(_player(), [])["great_new"] == false, "fichier illisible : rien d'annoncé")
	t._stop_server_only()
	t._cleanup_test_world()
	# Décochée à la création ; puis le monde existe : ce que l'on demande en l'ouvrant ne compte plus.
	for on: bool in [false, true]:
		server = _open({WS.RULE_GREAT_BEASTS: on})
		t.check(server.great_keeper == null and _rules_kept()["overrides"] == {} and server.world_info_for(_player(), [])["great_new"] == false,
			"éteinte, un monde qui existe garde ses règles (%s)" % [_rules_kept()])
		t._stop_server_only()
	t._cleanup_test_world()
	# Un essai a ses propres mots.
	server = _start()
	t.check(server.world_info_for(_player(), [])["great_new"] == false, "réglage de la partie : pas d'annonce")
	t._stop_server_only()
	t._cleanup_test_world()
	# Aucune demande d'un joueur ne parle des options ; aucun mot ne dit laquelle on verra.
	for m: Dictionary in (load("res://server/game_server.gd") as GDScript).get_script_method_list():
		t.check(not (m["name"] as String).begins_with("request_") or not (m["name"] as String).contains("option"), "%s ne change pas les options" % m["name"])
	var game: Dictionary = (load("res://scenes/game.gd") as GDScript).get_script_constant_map()
	var words := " ".join(PackedStringArray(WorldTexts.OPTIONS[WS.RULE_GREAT_BEASTS]) + PackedStringArray([game["GREAT_NOTICE_TITLE"], game["GREAT_NOTICE_TEXT"], game["GREAT_NOTICE_HOST"]])).to_lower()
	for secret: String in ["dragon", "tortue", "géant", "nid", "trois"]:
		t.check(not words.contains(secret), "« %s » ne se lit nulle part avant de l'avoir vu" % secret)
	t.check(t._forbidden_words(PackedStringArray([words])).is_empty(), "aucun mot interdit")


func _test_option_again() -> void:
	t._cleanup_test_world()
	var server := _open({WS.RULE_GREAT_BEASTS: true})
	t.check(await _found(server.great_keeper), "lieux trouvés")
	server.save_all()
	var beasts: Dictionary = server.great_keeper.saved.duplicate(true)
	var other_rules := _rules_kept()
	t._stop_server_only()
	var was := FileAccess.get_file_as_string(_file())
	t.check(WorldShelf.set_options(t.TEST_WORLD, {WS.RULE_GREAT_BEASTS: false})["ok"], "décochée sur sa fiche")
	server = _open()
	t.check(server.great_keeper == null and server.world_info_for(_player(), [])["great"] == null, "elles ne sont plus là")
	server.save_all()
	t._stop_server_only()
	t.check(not was.is_empty() and FileAccess.get_file_as_string(_file()) == was, "leur fichier ne bouge pas")
	t.check(WorldShelf.set_options(t.TEST_WORLD, {WS.RULE_GREAT_BEASTS: true})["ok"] and _rules_kept() == other_rules, "recochée : les mêmes règles qu'avant")
	server = _open()
	t.check(await _found(server.great_keeper) and JSON.stringify(server.great_keeper.saved, "", true) == JSON.stringify(JSON.parse_string(JSON.stringify(beasts)), "", true),
		"et chacune retrouve sa place et ce qu'elle a vécu (%s ; %s)" % [server.great_keeper.saved, beasts])
	t._stop_server_only()
	t._cleanup_test_world()


func _test_keeper() -> void:
	var server := _start()
	var keeper := server.great_keeper
	t.check(keeper != null and keeper.status == GreatKeeper.Status.SEARCHING and server.world_info_for(_player(), [])["great"]["beasts"].is_empty(), "elles se cherchent une place, l'arrivée n'attend pas")
	var blocks := server.world.edits.get_edit_count()
	t.check(await _found(keeper), "lieux trouvés")
	var nest: Array = keeper.saved[GreatBeasts.DRAGON]["nest"]
	var own: String = keeper.saved[GreatBeasts.DRAGON]["stone"]
	var near := ""
	var best := INF
	for key: String in server.waystone_keeper.state.stones:
		var pos: Vector3i = server.waystone_keeper.state.stones[key].pos
		var d := Vector2(pos.x - nest[0], pos.z - nest[2]).length()
		if d < best:
			best = d
			near = key
	t.check(own == near and own != "", "sa pierre est la plus proche de lui (%s)" % own)
	t.check(keeper.doing.keys() == [GreatBeasts.DRAGON, GreatBeasts.TURTLE] and keeper.saved.has(GreatBeasts.GIANT), "deux dorment, le géant attend sa nuit")
	t.check(server.world.edits.get_edit_count() == blocks, "aucun bloc n'a changé")
	var tick := keeper.clock
	server.set_world_time(server.world_time + 3.4)
	await t._frames(3)
	t.check(keeper.clock > tick and keeper.clock < tick + 5.0, "son horloge ne suit pas l'heure du monde")
	var p := _player()
	t.check(keeper.ask(p, GreatBeasts.DRAGON, "greet", 0.0) == "pas encore" and keeper.ask(p, GreatBeasts.GIANT, "greet", 0.0) == "créature absente"
		and keeper.ask(p, GreatBeasts.DRAGON, "vole", 0.0) == "demande inconnue" and keeper.ask(p, GreatBeasts.DRAGON, "point", NAN) == "demande inconnue", "demandes lues, sans effet")
	var before := JSON.stringify(keeper.saved)
	var clock := keeper.clock
	t._stop_server_only()
	var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_file()))
	t.check(written["format"] == 1.0 and written["clock"] >= clock and written["beasts"].size() == 3, "great_beasts.json écrit")
	server = _start()
	keeper = server.great_keeper
	t.check(keeper.status == GreatKeeper.Status.ACTIVE and JSON.stringify(_as_json(keeper.saved)) == JSON.stringify(_as_json(JSON.parse_string(before))) and keeper.clock >= clock, "rouvert : les mêmes, sans rien chercher")
	t._stop_server_only()
	t._cleanup_test_world()


## Les nombres du JSON sont des flottants : tout en flottants, pour comparer.
static func _as_json(v: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(v))


func _test_unreadable() -> void:
	for text: String in ["{\"format\": 1, \"clo", "[1, 2]", "{\"format\": 2, \"beasts\": {}}", "{\"format\": 1, \"beasts\": 4}"]:
		_store(text)
		var server := _start()
		await t._frames(3)
		t.check(server.great_keeper.status == GreatKeeper.Status.UNREADABLE and server.great_keeper.doing.is_empty(), "%s : aucune créature" % text)
		t._stop_server_only()
		t.check(FileAccess.get_file_as_string(_file()) == text, "%s : jamais réécrit" % text)
		t._cleanup_test_world()
	# Champs et créatures inconnus, et un nid d'une forme inconnue : gardés tels quels.
	var full := {"format": 1, "clock": 41.5, "songe": [1, "deux"], "beasts": {
		GreatBeasts.DRAGON: {"nest": NEST, "stone": "waystone:stone.1_2", "robe": "verte"},
		GreatBeasts.TURTLE: {"mooring": "ailleurs"}, "pack:kraken": {"bras": 8}}}
	_store(JSON.stringify(full))
	var server := _start()
	await t._frames(3)
	t.check(server.great_keeper.doing.keys() == [GreatBeasts.DRAGON], "seule celle qui se lit est là")
	t.check(server.great_keeper.doing[GreatBeasts.DRAGON]["route"].at(0.0)["pos"] == Vector3(NEST[0] + 0.5, NEST[1], NEST[2] + 0.5), "à son nid")
	t._stop_server_only()
	var after: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_file()))
	t.check(after["clock"] >= 41.5 and after["songe"] == [1.0, "deux"] and after["beasts"] == JSON.parse_string(JSON.stringify(full["beasts"])), "tout est gardé (%s)" % after)
	t._cleanup_test_world()


func _test_free() -> void:
	var edits := ChunkEdits.new()
	var kept: Array[Rect2i] = [Rect2i(100, 100, 33, 33)]
	t.check(GreatKeeper.is_free(Rect2i(140, 100, 19, 19), kept, edits) and not GreatKeeper.is_free(Rect2i(132, 132, 19, 19), kept, edits), "à côté d'une base, pas dedans")
	edits.set_block(Vector3i(150, 200, 110), Blocks.PLANKS, Blocks.AIR)
	t.check(not GreatKeeper.is_free(Rect2i(140, 100, 19, 19), kept, edits) and GreatKeeper.is_free(Rect2i(151, 100, 19, 19), kept, edits), "ni sur un ouvrage, à toute hauteur")
	# Une base posée pendant la recherche, sur le nid trouvé : il en prend un autre.
	var server := _start()
	var keeper := server.great_keeper
	t.check(await _found(keeper), "lieux trouvés")
	var n: Array = keeper.saved[GreatBeasts.DRAGON]["nest"]
	var first := Vector3i(n[0], n[1], n[2])
	keeper.saved.clear()
	keeper.doing.clear()
	keeper._search()
	server.world.edits.set_block(first, Blocks.PLANKS, Blocks.AIR)
	t.check(await _found(keeper), "cherché de nouveau")
	n = keeper.saved[GreatBeasts.DRAGON]["nest"]
	t.check(Vector2(n[0] - first.x, n[2] - first.z).length() > WS.GREAT_NEST_CLEAR, "un autre nid (%s, avant %s)" % [n, first])
	t._stop_server_only()
	t._cleanup_test_world()


func _test_player() -> void:
	_store(JSON.stringify({"format": 1, "clock": 300.0, "beasts": {
		GreatBeasts.DRAGON: {"nest": NEST, "stone": ""}, GreatBeasts.TURTLE: {"mooring": [300, 310]}}}))
	# Monde neuf avec ce fichier : la partie entière, le joueur et le serveur ensemble.
	t._session = t.root.get_node("Session")
	t._session.start_solo(t.TEST_WORLD, t.TEST_SEED, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false, WS.RULE_GREAT_BEASTS: true})
	t._game = load("res://scenes/game.tscn").instantiate()
	t.root.add_child(t._game)
	for i in 300:
		if t._game.local_player == null:
			await t.process_frame
	var game: Node = t._game
	var field: GreatField = game.great_field
	var keeper: GreatKeeper = game.server.great_keeper
	t.check(field != null and field.beasts.keys() == [GreatBeasts.DRAGON, GreatBeasts.TURTLE] and field.beasts[GreatBeasts.DRAGON]["activity"] == GreatRoute.Activity.ASLEEP, "le joueur sait qui est là")
	if field != null:
		var route := GreatRoute.make(PackedVector3Array([Vector3(700, 100, 640), Vector3(760, 120, 640), Vector3(760, 120, 700)]), keeper.clock, 12.0, {"turn": 30.0})
		keeper.set_doing(GreatBeasts.DRAGON, GreatRoute.Activity.MOVING, route)
		await t._frames(20)
		t.check(field.beasts[GreatBeasts.DRAGON]["activity"] == GreatRoute.Activity.MOVING and absf(field.clock.time - keeper.clock) < 0.2, "un itinéraire envoyé une fois, l'heure à %.3f s" % (field.clock.time - keeper.clock))
		t.check(field.place(GreatBeasts.DRAGON) == route.transform_at(field.clock.time) and (field.place(GreatBeasts.DRAGON).origin as Vector3).x > 700.5, "à la même seconde, la même place, et il avance")
		field.receive({"key": GreatBeasts.DRAGON, "route": {}, "clock": "midi"})
		t.check(field.place(GreatBeasts.DRAGON) == null, "itinéraire illisible : elle n'est plus là")
		game.server.request_great(GreatBeasts.TURTLE, "greet", 0.0)
		t.check(field.place(GreatBeasts.TURTLE) != null, "une demande ne change rien encore")
	if field != null:
		await _laid(keeper)
		_check_around(game, field, keeper.nest)
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()


## Ce que le joueur voit autour de lui quand il est couché : la caméra de dos s'arrête
## contre lui, et qui se tient sur son dos a les pieds posés.
func _check_around(game: Node, field: GreatField, nest: DragonNest) -> void:
	var at := nest.place.origin
	field.set_process(false)
	field.nest = nest
	field._body = StaticBody3D.new()
	field.add_child(field._body)
	field.beasts[GreatBeasts.DRAGON] = {"activity": GreatRoute.Activity.ASLEEP, "route": GreatRoute.standing(at, 1.0), "passengers": [], "scene": null, "flight": null, "next": null}
	var rig: CameraRig = game.local_player.camera_rig
	var inside := nest.place * (nest.body.rings[12][0] as Vector3)
	var from := Vector3(inside.x, nest.top_at(inside.x, inside.z) + 2.0, inside.z)
	t.check(absf(rig._ray_distance(from, Vector3.DOWN, 6.0) - 2.0) < 0.2, "la caméra de dos s'arrête contre lui (%.1f blocs)" % rig._ray_distance(from, Vector3.DOWN, 6.0))
	t.check(rig._solid_at(inside), "celle du mode photo n'entre pas dans son corps")
	var other: RemotePlayer = game._add_remote_player({"id": 77, "nickname": "Bo", "state": [77, at + Vector3.UP * 30.0, 0.0, 0.0]})
	var back := Vector3(inside.x, nest.top_at(inside.x, inside.z) + 0.01, inside.z)
	other._probe_valid = false
	other._probe(back)
	t.check(other._ground, "un autre joueur, debout sur son dos, est au sol")
	other._probe(back + Vector3.UP * 1.5)
	t.check(not other._ground, "au-dessus, il saute")


# --- Le dragon (étape G3) ----------------------------------------------------------------

static func _slope(x: float, z: float) -> float:
	return 70.0 + (x - 700.0) * 0.12 + sin(z * 0.4) * 0.5


func _nest() -> DragonNest:
	return DragonNest.make(Transform3D(Basis(Vector3.UP, 1.0), Vector3(700.5, _slope(700.5, 640.5), 640.5)), _slope).lay()


## Le dessin, tel que le shader le pose : sommets portés par leurs os.
static func _skinned(pose: DragonPose, garden: Vector3) -> PackedVector3Array:
	DragonView.prepare("moyenne")
	var mesh: ArrayMesh = DragonView._meshes[2]
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var carried: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var bones := pose.bones(0.0, garden)
	var out := PackedVector3Array()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var a := int(carried[i * 4] + 0.5)
		var b := int(carried[i * 4 + 1] + 0.5)
		var pa := bones[a] * DragonView._rest_inverse[a] * points[i]
		out.append(pa.lerp(bones[b] * DragonView._rest_inverse[b] * points[i], carried[i * 4 + 2]))
	return out


## Marcher dessus, le viser, y creuser : une seule hauteur ; et le dessin y est.
func _test_nest() -> void:
	var nest := _nest()
	var at := nest.place.origin
	var most := -INF
	for x in range(-6, 7):
		for z in range(-6, 7):
			most = maxf(most, nest.top_at(at.x + x, at.z + z) - _slope(at.x + x, at.z + z))
	t.check(most > 2.2 and most < WS.GREAT_NEST_TOP + 0.5 and nest.top_at(at.x + 9.0, at.z) == -INF, "un gros rocher, %.1f blocs de haut" % most)
	var up := nest.climb()
	t.check(up[-1].y - _slope(up[-1].x, up[-1].z) > 2.0, "on y grimpe à pied, par petits sauts, jusqu'à %.1f blocs" % (up[-1].y - _slope(up[-1].x, up[-1].z)))
	var cell := Vector3i(at.floor())
	t.check(nest.keeps(cell) and nest.keeps(cell + Vector3i.DOWN * 2) and not nest.keeps(cell + Vector3i.DOWN * 5)
		and not nest.keeps(cell + Vector3i.UP * 6) and not nest.keeps(cell + Vector3i.RIGHT * 9), "gardé : son corps, et trois blocs dessous")
	var down := nest.ray(Vector3(at.x, at.y + 6, at.z), Vector3.DOWN, 10.0)
	t.check(absf(at.y + 6.0 - down - nest.top_at(at.x, at.z)) < 0.2 and nest.ray(at + Vector3.UP * 6, Vector3.UP, 10.0) == INF
		and nest.ray(at + Vector3(12, 1.5, 0), Vector3.LEFT, 12.0) < 9.0, "la visée touche ce dos")
	var gallery := at + Vector3.DOWN * 9.0
	t.check(nest.ray(gallery, Vector3.RIGHT, 6.0) == INF and nest.ray(gallery, Vector3.UP, 4.0) == INF, "dans une galerie bien plus bas, on ne le vise pas")
	var drawn := _skinned(DragonPose.asleep(nest.body), nest.body.garden_at())
	var gaps: Array[float] = []
	var low := INF
	for x in range(-10, 11):
		for z in range(-10, 11):
			var p := Vector2(x * 0.55 + 0.01, z * 0.55 + 0.02)
			var top := -INF
			for i in range(0, drawn.size(), 3):
				if minf(drawn[i].x, minf(drawn[i + 1].x, drawn[i + 2].x)) > p.x or maxf(drawn[i].x, maxf(drawn[i + 1].x, drawn[i + 2].x)) < p.x:
					continue
				var hit: Variant = Geometry3D.segment_intersects_triangle(Vector3(p.x, 9, p.y), Vector3(p.x, -4, p.y), drawn[i], drawn[i + 1], drawn[i + 2])
				top = maxf(top, hit.y) if hit != null else top
			var body := nest.body.top(p.x, p.y)
			if top > nest.ground(p.x, p.y) + 0.4 and body > nest.ground(p.x, p.y) + 0.4:
				gaps.append(absf(body - top))
	for p in drawn:
		low = minf(low, p.y)
	gaps.sort()
	t.check(gaps.size() > 100 and gaps[int(gaps.size() * 0.9)] < 0.3, "le dessin est à %.2f bloc du dos où l'on marche (neuf points sur dix ; au pire %.2f)" % [gaps[int(gaps.size() * 0.9)], gaps[-1]])
	for foot: Vector3 in nest.body.paws:
		t.check(foot.y - nest.ground(foot.x, foot.z) < 0.6, "aucune patte en l'air (%.2f)" % (foot.y - nest.ground(foot.x, foot.z)))


## Budgets des maillages, et des poses sans nombre fou.
func _test_body() -> void:
	for level: String in ["basse", "moyenne", "haute"]:
		DragonView.prepare(level)
	for case: Array in [[0, 1540], [1, 3700], [2, 6000], [3, 9000]]:
		var n := (DragonView._meshes[case[0]] as ArrayMesh).surface_get_array_index_len(0) / 3
		t.check(n <= case[1], "finesse %d : %d triangles, %d au plus" % [case[0], n, case[1]])
		_check_lids(case[0])
	var pose := DragonPose.asleep(_nest().body)
	for k in 5:
		var mixed := pose.copy().mix(DragonPose.flying(), k / 4.0)
		mixed.look(0.6, -0.3, 1.0)
		var good := true
		for b in mixed.bones(1.0):
			good = good and b.is_finite()
		t.check(good, "déroulé aux %d quarts" % k)


## Où sa paupière est baissée, fermée ou à demi, aucun coin de l'œil ne passe au travers ; et le
## jardin où l'on marche est dessiné, mousse tombée comprise.
func _check_lids(fine: int) -> void:
	var arrays := (DragonView._meshes[fine] as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var kinds: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var more: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var eyes := 0
	var through := 0
	for case: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.28), Vector2(0, 0.55), Vector2(0, 0.8), Vector2(0, 1)]:
		var bone := DragonPose.BONE_LID + int(case.x)
		var lid: Transform3D = DragonMesh.rest()[bone] # les os de fabrication ont les yeux fermés
		var turned := DragonPose.flying().bones(case.y)[bone]
		var lids := PackedVector3Array()
		for k in index:
			if kinds[k * 4 + 3] == DragonMesh.Kind.LID and kinds[k * 4] == bone:
				lids.append(turned * (lid.affine_inverse() * points[k]))
		for i in points.size():
			if kinds[i * 4 + 3] != DragonMesh.Kind.EYE or points[i].distance_to(lid.origin) > DragonPose.EYE_SIZE * 1.5:
				continue
			var way := points[i] - lid.origin
			if way.normalized().dot(-turned.basis.z.normalized()) < 0.15: # là, elle est relevée
				continue
			eyes += 1
			var over := false
			var aside := way + lid.basis.x * 0.002 + lid.basis.y * 0.001 # jamais juste sur une arête
			for k in range(0, lids.size(), 3):
				over = over or Geometry3D.segment_intersects_triangle(lid.origin + aside * 1.004, lid.origin + aside * 2.0, lids[k], lids[k + 1], lids[k + 2]) != null
			through += int(not over)
	t.check(eyes > 20 and through == 0, "finesse %d : %d points d'yeux, %d à travers leurs paupières" % [fine, eyes, through])
	var garden := 0
	for i in points.size():
		if kinds[i * 4 + 3] == DragonMesh.Kind.MOSS and kinds[i * 4] == DragonPose.BONE_GARDEN and more[i * 4 + 3] >= DragonMesh.STAYS:
			garden += 1
	t.check(garden > 8, "finesse %d : le jardin de son creux se voit, éveillé aussi" % fine)


## Une minute de scène, sur de vrais pays : il ne traverse rien, ne saute jamais, et se
## voit de sa pierre assez longtemps.
func _test_scene() -> void:
	var seen := 0
	var landed := 0
	var count := 12
	for seed_ in range(101, 101 + count):
		var shape := WorldShape.new(seed_)
		var stones: Array[Vector3i] = []
		var spawn := shape.find_spawn_point()
		for s in WaystoneSites.plan(shape, spawn):
			stones.append(s["pos"])
		var nest := GreatSites.nest(shape, spawn, stones)
		if nest.is_empty():
			continue
		var stone := stones[nest["stone"]]
		var home := Vector3(nest["nest"]) + Vector3(0.5, 0, 0.5)
		var spot := GreatSites.stage(shape, stone)
		var ground := func(x: float, z: float) -> float: return shape.surface_height(floori(x), floori(z))
		var up := GreatSites.rise(shape, stone, home)
		var w := DragonWaking.compose(50.0, home, 0.7, spot, Vector3(stone) + Vector3(0.5, 0, 0.5), ground, up)
		w.opened = 50.0 + w.landed() + 2.0
		w = DragonWaking.from_network(bytes_to_var(var_to_bytes(w.to_network())))
		seen += 1
		landed += int(w.lands)
		var before := w.transform_at(50.0)
		var jump := 0.0
		var turn := 0.0
		var when := 0.0
		var low := INF
		var time := 0.0
		while time < w.ends():
			time += 0.1
			var now := w.transform_at(50.0 + time)
			jump = maxf(jump, now.origin.distance_to(before.origin))
			var by := now.basis.get_rotation_quaternion().angle_to(before.basis.get_rotation_quaternion())
			if by > turn:
				turn = by
				when = time
			if now.origin.distance_to(w.nest) > 22.0 and now.origin.distance_to(w.stage) > 24.0:
				low = minf(low, now.origin.y - ground.call(now.origin.x, now.origin.z))
			before = now
		t.check(jump < 2.6 and turn < 0.35 and low > 3.0, "graine %d : jamais d'un bond (%.1f bloc, %.2f rad par dixième à %.1f s, posé à %.1f), à %.0f blocs du sol au moins" % [seed_, jump, turn, when, w.landed(), low])
		t.check(before.origin.distance_to(home) < 0.1 and w.landed() <= DragonWaking.RISE + DragonWaking.FLY_MOST and w.ends() < 100.0, "il rentre à son nid (scène de %.0f s)" % w.ends())
		t.check(GreatSites.sees(shape, stone, w.stage + Vector3.UP * (WS.GREAT_NEST_TOP if w.lands else 0.0)), "il ouvre les yeux en vue de sa pierre")
	# Quelqu'un à quinze blocs de la pierre : la place est choisie pour lui.
	var far := WorldShape.new(183137)
	var foot := Vector3i(1144, 69, 400)
	for i in 6:
		var way := Vector2.from_angle(TAU * i / 6.0) * 15.0
		var eye := Vector3(foot.x + way.x, far.surface_height(floori(foot.x + way.x), floori(foot.z + way.y)) + WS.PLAYER_EYE_HEIGHT, foot.z + way.y)
		var spot := GreatSites.stage(far, foot, Callable(), [eye] as Array[Vector3])
		t.check(not spot.is_empty() and (not spot["lands"] or GreatSites._sees_head(far, eye, spot["pos"])), "du côté %d, il se pose là où on le voit" % i)
	t.check(seen >= count - 1 and landed >= seen / 2, "%d scènes, %d où il se pose" % [seen, landed])
	for bad: Variant in [null, {}, {"start": 1.0}]:
		t.check(DragonWaking.from_network(bad) == null, "scène illisible : %s" % [bad])


## Le serveur, prêt, le dos relevé ; `lit` : sa pierre rallumée ; Ana au pied de la pierre.
func _ready_server(hour := 0.4) -> GameServer:
	var server := _start()
	server.set_world_time(hour)
	await _found(server.great_keeper)
	await _laid(server.great_keeper)
	_stub(server)
	return server


## Une fausse partie : ce qui part vers les joueurs ne va nulle part.
func _stub(server: GameServer) -> void:
	var stub := GameLink.new()
	stub.name = "FaussePartie"
	t.root.add_child(stub)
	t.set_multiplayer(t.RpcLog.new(), stub.get_path())
	server.game = stub


func _stop(server: GameServer) -> void:
	t._drop_stub_game(server)
	t._stop_server_only()


func _laid(keeper: GreatKeeper) -> void:
	var t0 := Time.get_ticks_msec()
	while (keeper.nest == null or not keeper.nest.is_laid()) and Time.get_ticks_msec() - t0 < 20000:
		await t.physics_frame


func _test_kept() -> void:
	var server := await _ready_server()
	var keeper := server.great_keeper
	var at := keeper.nest.place.origin
	var cell := Vector3i(at.floor())
	var p := _player()
	p.arrived = true
	p.position = at + Vector3(0, 3.5, 0)
	var under := Vector3i(cell.x, server.world.shape.surface_height(cell.x, cell.z) - 1, cell.z)
	t.check(server.break_refusal(p, under) == GreatKeeper.WARM_REFUSAL and GameServer.is_refusal_text(GameServer.refusal_text(GreatKeeper.WARM_REFUSAL)), "creuser sous lui : « %s »" % GameServer.refusal_text(GreatKeeper.WARM_REFUSAL))
	t.check(keeper.build_refusal(under + Vector3i.UP * 2) == GreatKeeper.WARM_REFUSAL and keeper.build_refusal(under + Vector3i(9, 0, 0)) == "", "poser dans lui : refusé ; à côté : permis")
	p.home_base = 0
	t.check(server.bases.creation_refusal(p, cell + Vector3i(15, 1, 0)) == GreatKeeper.NEAR_REFUSAL, "une base qui le toucherait : « %s »" % GreatKeeper.NEAR_REFUSAL)
	t.check(server.bases.creation_refusal(p, cell + Vector3i(40, 1, 0)) != GreatKeeper.NEAR_REFUSAL, "plus loin, il n'empêche rien")
	# Son dos porte, comme le sol, et amortit.
	var top := keeper.nest.top_at(at.x, at.z)
	p.position = Vector3(at.x, top + 0.02, at.z)
	var support := server._support_at(p, -20.0)
	t.check(support != null and absf(support.floor_y - top) < 0.05, "debout sur son dos (%.2f blocs au-dessus du sol)" % (top - at.y))
	# Il se couche : qui est là se retrouve à côté, qui creuse loin dessous n'en sait rien.
	server.players[p.peer_id] = p
	p.position = at + Vector3(0, -12, 0)
	keeper._put_down_riders(GreatKeeper.ROOM_TEXT, true)
	t.check(p.position == at + Vector3(0, -12, 0), "dans une galerie douze blocs plus bas, personne ne remonte d'un coup")
	p.position = at
	keeper._put_down_riders(GreatKeeper.ROOM_TEXT, true)
	t.check(Vector2(p.position.x - at.x, p.position.z - at.z).length() > DragonNest.HALF, "dans son nid, si")
	server.players.erase(p.peer_id)
	_stop(server)
	t._cleanup_test_world()


## Avance l'horloge des créatures jusqu'à ce que `until` soit vrai.
func _wait(keeper: GreatKeeper, until: Callable, most := 120.0) -> bool:
	var end := keeper.clock + most
	while keeper.clock < end:
		if until.call():
			return true
		if keeper._composing < 0: # la scène se compose en temps réel
			keeper.clock += 0.5
		keeper._since_check = 1.0
		await t.process_frame
	return until.call()


func _test_waking() -> void:
	var server := await _ready_server(0.9)
	var keeper := server.great_keeper
	var stone := keeper._stone()
	var ana := _player()
	ana.arrived = true
	ana.position = Vector3(stone.pos) + Vector3(2.5, 0, 0.5)
	server.players[ana.peer_id] = ana
	await _wait(keeper, func() -> bool: return ana.great.has("breath"), 5.0)
	t.check(ana.great.get("breath") == true and keeper.waking == null, "pierre endormie : « %s », et il dort" % GreatKeeper.BREATH_TEXT)
	t.check(ServerPlayer.KNOWN_KEYS.has("great") and ana.to_dict()["great"] == ana.great, "ce qui lui a été dit se garde")
	stone.lit = true
	await _wait(keeper, func() -> bool: return keeper._said.has([ana.key, GreatKeeper.NIGHT_TEXT]), 5.0)
	t.check(keeper._said.has([ana.key, GreatKeeper.NIGHT_TEXT]) and keeper.waking == null and not keeper.is_awake(), "offrande de nuit : « %s »" % GreatKeeper.NIGHT_TEXT)
	server.set_world_time(1.3)
	var asked := keeper.clock
	await _wait(keeper, func() -> bool: return keeper.waking != null, 10.0)
	t.check(keeper.waking != null, "au jour, s'il y a quelqu'un, il se réveille")
	if keeper.waking == null:
		_stop(server)
		t._cleanup_test_world()
		return
	t.check(not keeper._said.has("stir") and keeper.waking.start >= asked - 1.0, "dix secondes pour lire le fragment d'abord")
	t.check(DragonWaking.from_network(keeper.entry(GreatBeasts.DRAGON)["scene"]) != null, "la scène part avec lui")
	await _wait(keeper, func() -> bool: return keeper.clock - keeper.waking.start > keeper.waking.landed() + 4.0)
	t.check(not is_finite(keeper.waking.opened) and keeper._said.has([ana.key, GreatKeeper.BEHIND_TEXT]) == not GreatKeeper._looks_at(ana, keeper.waking.stage + Vector3.UP * WS.GREAT_NEST_TOP), "posé, il attend qu'on le regarde")
	var to := keeper.waking.stage + Vector3.UP * WS.GREAT_NEST_TOP - ana.eye_position()
	ana.yaw = atan2(-to.x, -to.z)
	ana.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await _wait(keeper, func() -> bool: return is_finite(keeper.waking.opened), 3.0)
	t.check(is_finite(keeper.waking.opened) and keeper.waking.watch == [ana.peer_id] and ana.journal.has(Journal.GRANDES, GreatBeasts.DRAGON), "elle se tourne : il ouvre les yeux, la regarde, et la page est à elle")
	t.check(int(JSON.parse_string(FileAccess.get_file_as_string(_file()))["beasts"][GreatBeasts.DRAGON]["awake_day"]) == 2, "écrit tout de suite")
	var bo := ServerPlayer.new(3, "Bo", "") # il est allé voir le nid vide
	bo.arrived = true
	bo.position = keeper.nest.place.origin
	server.players[bo.peer_id] = bo
	await _wait(keeper, func() -> bool: return keeper.waking == null)
	t.check(Vector2(bo.position.x - keeper.nest.place.origin.x, bo.position.z - keeper.nest.place.origin.z).length() > DragonNest.HALF, "il rentre : qui était dans son nid se retrouve à côté, pas dans son corps")
	server.players.erase(bo.peer_id)
	t.check(keeper.waking == null and keeper.doing[GreatBeasts.DRAGON]["activity"] == GreatRoute.Activity.REST, "il est rentré, couché, les yeux ouverts")
	await _laid(keeper)
	t.check(keeper.build_refusal(Vector3i(keeper.nest.place.origin.floor())) == GreatKeeper.LYING_REFUSAL, "on ne creuse toujours pas sous lui")
	await _wait(keeper, func() -> bool: return keeper.waking != null or keeper._composing >= 0, 10.0)
	t.check(keeper.waking == null and keeper._composing < 0, "une seule fois")
	server.players.erase(ana.peer_id)
	_stop(server)
	server = await _ready_server()
	t.check(server.great_keeper.is_awake() and server.great_keeper.doing[GreatBeasts.DRAGON]["activity"] == GreatRoute.Activity.REST, "rouvert : éveillé, à son nid")
	_stop(server)
	t._cleanup_test_world()


func _test_waking_alone() -> void:
	# Interrompu avant d'ouvrir les yeux : la scène est à refaire.
	var server := await _ready_server()
	var keeper := server.great_keeper
	keeper._stone().lit = true
	var ana := _player()
	ana.arrived = true
	ana.position = keeper.nest.place.origin + Vector3(0, 3, 0)
	server.players[ana.peer_id] = ana
	keeper.wake(keeper._stone())
	await _wait(keeper, func() -> bool: return keeper._said.has("stir"), 20.0)
	t.check(Vector2(ana.position.x - keeper.nest.place.origin.x, ana.position.z - keeper.nest.place.origin.z).length() > DragonNest.HALF, "qui dormait sur lui se retrouve au sol, à côté")
	server.players.erase(ana.peer_id)
	keeper.store_file()
	_stop(server)
	server = await _ready_server()
	keeper = server.great_keeper
	t.check(not keeper.is_awake() and keeper.waking == null, "partie coupée avant ses yeux ouverts : il dort encore")
	# Sa pierre est rallumée et personne ne vient : trois jours, puis seul.
	keeper._stone().lit = true
	server.set_world_time(1.4)
	await _wait(keeper, func() -> bool: return keeper._dragon().has("lit_day"), 5.0)
	server.set_world_time(2.4)
	await _wait(keeper, func() -> bool: return keeper.is_awake(), 5.0)
	t.check(not keeper.is_awake(), "deux jours : il attend encore")
	server.set_world_time(4.4)
	await _wait(keeper, func() -> bool: return keeper.is_awake(), 5.0)
	t.check(keeper.is_awake() and keeper.waking == null and keeper.doing[GreatBeasts.DRAGON]["activity"] == GreatRoute.Activity.REST, "trois jours sans personne : éveillé, sans scène")
	# Monde sans pierres : c'est près de lui qu'on le réveille.
	keeper._dragon().erase("awake_day")
	keeper._dragon()["stone"] = ""
	keeper._rest(GreatBeasts.DRAGON, keeper.nest.place.origin)
	await _laid(keeper)
	ana.position = keeper.nest.place.origin + Vector3(20, 3, 0)
	server.players[ana.peer_id] = ana
	await _wait(keeper, func() -> bool: return keeper.waking != null, 10.0)
	t.check(keeper.waking != null and not keeper.waking.flies_in() and keeper.waking.stage == keeper.nest.place.origin, "sans pierre : il se lève là où il dort")
	server.players.erase(ana.peer_id)
	_stop(server)
	t._cleanup_test_world()


## Elle le réveille, puis s'en va : il rentre sans ouvrir les yeux, et recommence quand
## elle revient.
func _test_missed() -> void:
	var server := await _ready_server()
	var keeper := server.great_keeper
	var stone := keeper._stone()
	stone.lit = true
	var ana := _player()
	ana.arrived = true
	ana.position = Vector3(stone.pos) + Vector3(2.5, 0, 0.5)
	server.players[ana.peer_id] = ana
	await _wait(keeper, func() -> bool: return keeper.waking != null, 10.0)
	ana.position = Vector3(stone.pos) + Vector3(0.5, 0, 0.5) + (Vector3(stone.pos) - keeper.waking.stage).normalized() * 130.0
	var home := keeper.nest.place.origin
	await _wait(keeper, func() -> bool: return keeper.waking == null)
	t.check(keeper.waking == null and not keeper.is_awake() and not ana.journal.has(Journal.GRANDES, GreatBeasts.DRAGON), "personne devant lui : ni yeux ouverts, ni page")
	t.check(keeper.doing[GreatBeasts.DRAGON]["activity"] == GreatRoute.Activity.ASLEEP and keeper.nest.place.origin.distance_to(home) < 0.01, "il s'est rendormi chez lui")
	await _laid(keeper)
	ana.position = Vector3(stone.pos) + Vector3(2.5, 0, 0.5)
	await _wait(keeper, func() -> bool: return keeper.waking != null, 10.0)
	t.check(keeper.waking != null, "elle revient de jour : tout recommence")
	await _wait(keeper, func() -> bool: return keeper.waking == null)
	t.check(keeper.is_awake() and ana.journal.has(Journal.GRANDES, GreatBeasts.DRAGON), "et cette fois elle le voit, sa page est à elle")
	server.players.erase(ana.peer_id)
	_stop(server)
	t._cleanup_test_world()


## Bâtit une cabane pleine en `c` (la case au-dessus du sol) ; ses cases.
func _build(server: GameServer, c: Vector3i, half: int, high: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for x in range(-half, half + 1):
		for z in range(-half, half + 1):
			for y in high:
				out.append(c + Vector3i(x, y, z))
				server.world.edits.set_block(out[-1], Blocks.PLANKS, Blocks.AIR)
	return out


func _stands(server: GameServer, cells: Array[Vector3i]) -> bool:
	return cells.all(func(c: Vector3i) -> bool: return server.world.edits.get_block(c) == Blocks.PLANKS)


## Règle éteinte, on bâtit où il veut ; rallumée, il ne se couche pas dans une maison. Mais
## une lanterne posée tout contre lui ne le fait pas partir.
func _test_built_home() -> void:
	var server := await _ready_server()
	var home: Vector3i = server.great_keeper._home()
	var facing := server.great_keeper.nest.place.basis.get_euler().y
	var beside := Vector3i.ZERO
	for i in 64: # au plus près de lui, là où il laisse bâtir
		var c := Vector3i((Vector3(home) + Vector3(0.5, 0, 0.5) + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 64.0) * 6.0).floor())
		c.y = server.world.shape.surface_height(c.x, c.z) + 1
		if server.great_keeper.build_refusal(c) == "":
			beside = c
			break
	t.check(beside != Vector3i.ZERO, "tout contre lui, on bâtit")
	server.world.edits.set_block(beside, Blocks.LANTERN, Blocks.AIR)
	server.store_blocks()
	_stop(server)
	server = await _ready_server()
	t.check(server.great_keeper._home() == home and absf(angle_difference(server.great_keeper.nest.place.basis.get_euler().y, facing)) < 0.001, "une lanterne à côté de lui : rouvert, il est là")
	# Quelques trous ne le gênent pas ; une carrière, si : il dormirait en l'air.
	var pit: Array[Vector3i] = []
	for x in range(-4, 5):
		for z in range(-4, 5):
			var c := Vector3i(home.x + x, server.world.shape.surface_height(home.x + x, home.z + z) - 1, home.z + z)
			if server.great_keeper.nest.keeps(c):
				pit.append(c)
	var lies := []
	for i in pit.size():
		if i == WS.GREAT_NEST_DUG:
			lies.append(server.great_keeper._can_lie(home))
		server.world.edits.set_block(pit[i], Blocks.AIR, Blocks.STONE)
	lies.append(server.great_keeper._can_lie(home))
	for c in pit:
		server.world.edits.set_block(c, Blocks.STONE, Blocks.STONE)
	t.check(lies == [true, false] and server.great_keeper._can_lie(home), "%d trous sous lui : il y dort ; %d : non" % [WS.GREAT_NEST_DUG, pit.size()])
	_stop(server)
	server = _start(false)
	var hut := _build(server, home, 2, 3)
	server.store_blocks()
	t._stop_server_only()
	server = await _ready_server()
	var keeper := server.great_keeper
	t.check(keeper.nest != null and Vector2(keeper.nest.place.origin.x - home.x, keeper.nest.place.origin.z - home.z).length() > 2.0 * DragonNest.HALF, "une maison à son nid, règle rallumée : il dort ailleurs")
	t.check(_stands(server, hut) and hut.all(func(c: Vector3i) -> bool: return keeper.build_refusal(c) == ""), "elle est entière, et se reprend")
	t.check(keeper._home() == Vector3i(keeper.nest.place.origin.floor()) and keeper._stone() != null and not keeper.is_awake(), "ce nid est le sien, avec sa pierre")
	_stop(server)
	t._cleanup_test_world()


## Le soir et pendant ses vols, son nid est vide : on y quitte la partie, et rouverte, il y dort.
## Pris dans son corps, on n'en sortirait pas en marchant.
func _test_return() -> void:
	var server := await _ready_server()
	var keeper := server.great_keeper
	var belly: Vector3 = keeper.nest.place * (keeper.nest.body.rings[6][0] as Vector3)
	var ground := server.world.shown_floor(belly.x, belly.z, keeper.nest.place.origin.y + WS.GREAT_NEST_TOP)
	var top := keeper.nest.top_at(belly.x, belly.z)
	var inside := Vector3(belly.x, ground + 0.05, belly.z)
	for case: Array in [["au sol de son nid", inside.y, true], ["sur son dos", top + 0.02, false], ["dans une galerie, dessous", ground - 8.0, false]]:
		var p := _player()
		p.position = Vector3(belly.x, case[1], belly.z)
		server.save.store_player(p.key, p.to_dict())
		keeper._lie_down() # tout juste rouvert, son dos n'est pas encore relevé
		var back := server.new_player(p.peer_id, "", p.nickname, null)
		_check_out(server, back, p.position, case[2], "partie quittée %s" % case[0])
	_stop(server)
	# La règle vient d'être allumée : il prend sa place, et quelqu'un y est.
	DirAccess.remove_absolute(_file())
	server = _start()
	_stub(server)
	var here := _player()
	here.position = inside
	server.players[here.peer_id] = here
	await _found(server.great_keeper)
	await _laid(server.great_keeper)
	_check_out(server, here, inside, true, "là où il prend sa place")
	_stop(server)
	t._cleanup_test_world()


func _check_out(server: GameServer, p: ServerPlayer, was: Vector3, leaves: bool, where: String) -> void:
	if not leaves:
		t.check(p.position == was, "%s : on y reste" % where)
		return
	var feet := Vector3i(p.position.floor())
	var world := server.world
	t.check(not server.great_keeper.nest.fills(p.position + Vector3.UP * 0.9) and p.position.distance_to(was) < 2.5 * DragonNest.HALF
		and not Blocks.is_solid(world.get_block(feet)) and not Blocks.is_solid(world.get_block(feet + Vector3i.UP)) and Blocks.is_solid(world.get_block(feet + Vector3i.DOWN)),
		"%s : debout à côté de lui (%.1f blocs plus loin)" % [where, p.position.distance_to(was)])


## Un maillage relu dans un fil attend le dessin d'une image : la partie qui se ferme, qui
## attend ce fil, n'en donne plus, et tout s'arrête.
func _test_no_readback() -> void:
	var def: Dictionary = {}
	var sculpted: GDScript = load("res://client/allure/peint/betes.gd")
	for key: String in Animals.registry():
		if sculpted.sculptee(Animals.registry()[key]):
			def = Animals.registry()[key]
	t.check(not def.is_empty(), "une bête sculptée")
	var made := []
	var jobs := {"la bête": func() -> void: made.append([sculpted.pieces(def), sculpted.silhouette(def)]), "le dragon": func() -> void: made.append(DragonMesh.build(1))}
	for what: String in jobs:
		var task := WorkerThreadPool.add_task(jobs[what])
		var t0 := Time.get_ticks_msec()
		while not WorkerThreadPool.is_task_completed(task) and Time.get_ticks_msec() - t0 < 8000:
			OS.delay_msec(5) # aucune image entre-temps
		t.check(WorkerThreadPool.is_task_completed(task), "%s : faite en %d ms, sans une image" % [what, Time.get_ticks_msec() - t0])
		while not WorkerThreadPool.is_task_completed(task):
			await t.process_frame
		WorkerThreadPool.wait_for_task_completion(task)


## Ce qu'un joueur en voit : les yeux fermés, puis ouverts, sans une pose folle.
func _test_actor() -> void:
	var nest := _nest()
	var world := World.new()
	var field := GreatField.new()
	var spot := {"pos": Vector3(760.5, 72, 600.5), "lands": false}
	var w := DragonWaking.compose(0.0, nest.place.origin, 1.0, spot, Vector3(744, 70, 600), _slope, 16.0)
	w.opened = w.landed() + 2.0
	field.world = world
	field.nest = nest
	field.beasts[GreatBeasts.DRAGON] = {"activity": GreatRoute.Activity.WAKING, "route": null, "passengers": [], "scene": w}
	DragonView.prepare(VisualSettings.quality())
	field.player = Player.new()
	var actor := DragonActor.new()
	actor.field = field
	field.set_process(false)
	t.root.add_child(field)
	field.add_child(actor)
	var time := 0.0
	var last := actor.head()
	var worst := 0.0
	var early := 0.0
	var wide := 0.0
	while time < w.ends() - 0.2:
		time += 0.1
		actor.play(time, 0.1)
		var head := actor.head()
		if time > 0.2:
			worst = maxf(worst, head.distance_to(last))
		last = head
		if time < w.opened:
			early = maxf(early, actor.eyes)
		elif time < w.leaves():
			wide = maxf(wide, actor.eyes)
	t.check(early == 0.0 and wide > 0.98, "les yeux fermés jusqu'au bout, puis grands ouverts")
	t.check(worst < 3.6 and is_finite(last.length()), "sa tête ne saute jamais (%.1f bloc par dixième au plus)" % worst)
	t.check(actor.shed == 1.0 and actor.vein == 1.0, "la mousse est tombée, la veine luit")
	field.player.free()
	field.free()
	world.free()


## --essai-dragon : déposé près de la pierre, de quoi la rallumer, et il se réveille.
func _test_trial() -> void:
	var asked := Asked.new()
	t.check(not DragonTrial.launch(asked, PackedStringArray(["--essai-filon"])) and DragonTrial.number == 0, "sans l'option : rien")
	t.check(DragonTrial.launch(asked, PackedStringArray([DragonTrial.OPTION])) and asked.with == [DragonTrial.SEED, {WS.RULE_GREAT_BEASTS: true}]
		and not WorldSave.exists(asked.world), "un monde neuf, où elles existent (%s)" % asked.world)
	t.check(load("res://scenes/main.gd").last_world(PackedStringArray([asked.world, "Ailleurs"])) == "Ailleurs", "jamais proposé à la place du sien")
	DragonTrial._launched = false
	t._cleanup_test_world()
	t._session = t.root.get_node("Session")
	t._session.start_solo(t.TEST_WORLD, DragonTrial.SEED, WS.RULES_DEFAULT, false, asked.with[1])
	t._game = load("res://scenes/game.tscn").instantiate()
	t.root.add_child(t._game)
	var game: Node = t._game
	var told := PackedStringArray([DragonTrial.TITLE, KeyLabels.fill(DragonTrial.NOTICE)])
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000 and not (game.hud.queued_text_cards().has(told) or game.hud.text_card() == told):
		await t.physics_frame
	var server: GameServer = game.server
	var keeper := server.great_keeper
	var stone := keeper._stone()
	var me := server.get_player(WS.SERVER_PEER_ID)
	t.check(stone != null and me.position.distance_to(Vector3(stone.pos)) < 6.0, "déposé près de sa pierre, la phrase dite")
	while Time.get_ticks_msec() - t0 < 60000 and (game.local_player.waiting_for_terrain or me.waits_ashore or not me.arrived):
		await t.physics_frame
	t.check(GreatKeeper.is_day(server.world_time) and not stone.lit, "le matin, sa pierre dort")
	var no := server.handle_offer(WS.SERVER_PEER_ID, stone.pos)
	t.check(no == "" and stone.lit, "l'offrande est dans le sac, la pierre se rallume (%s)" % no)
	while Time.get_ticks_msec() - t0 < 80000 and keeper.waking == null:
		await t.physics_frame
	t.check(keeper.waking != null and keeper.waking.lands, "et le dragon se réveille")
	t._stop_game()
	t._cleanup_test_world()
	t.check(DragonTrial.number == 0, "la partie finie, l'essai aussi")


## Ce que l'essai demande à la session, sans rien ouvrir.
class Asked extends RefCounted:
	var world := ""
	var with := []

	func get_nickname() -> String:
		return "Voyageur 296"

	func set_nickname(_text: String) -> bool:
		return true

	func start_solo(world_name: String, seed_value: Variant, _rules: String, _body: bool, overrides: Dictionary) -> Error:
		world = world_name
		with = [seed_value, overrides]
		return OK
