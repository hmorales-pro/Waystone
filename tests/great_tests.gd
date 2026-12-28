extends RefCounted
## Tests des grandes créatures (docs/plan_creatures.md §9, étape G1) : leurs lieux, leur
## itinéraire, leur horloge, leur corps, leur sauvegarde, et rien du tout quand la règle est
## fausse ; appelés par tests/run_tests.gd dont ils emploient les outils (`t`).
## "--only=grandes créatures :". Beaucoup de graines : tools/great_sites_check.gd.

const SEEDS := 50
const NEST := [700, 90, 640]

var t: Object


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
	t._test("grandes créatures : chez le joueur, la même place", _test_player)


func _file() -> String:
	return WorldSave.world_dir(t.TEST_WORLD).path_join(WorldSave.GREAT_FILE)


func _start(on: Variant = true) -> GameServer:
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
		t.check(not WorldRules.with_preset(preset).great_beasts_enabled(), "%s : pas encore de grandes créatures" % preset)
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
	var asleep := GreatShape.of(GreatBeasts.DRAGON, GreatRoute.Activity.ASLEEP)
	t.check(not asleep.is_empty() and not GreatShape.of(GreatBeasts.TURTLE, GreatRoute.Activity.MOVING).is_empty()
		and GreatShape.of(GreatBeasts.GIANT, GreatRoute.Activity.MOVING).is_empty() and GreatShape.of("autre:chose", 0).is_empty(), "qui a un corps")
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
	for pair: Array in [["dragon", asleep], ["tortue", GreatShape.TURTLE]]:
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
	for key: String in Animals.keys():
		t.check(not p.journal.has(Journal.ETAPES, Journal.ALL_ANIMALS), "« toutes les bêtes » attend les bêtes")
		server.journal_keeper.note(p, Journal.BETES, key)
	t.check(p.journal.has_all_animals(Animals.registry()), "et ne compte qu'elles")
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
	t._ws_store_file(text, WorldSave.GREAT_FILE)
	_start(false)
	t._stop_server_only()
	t.check(FileAccess.get_file_as_string(_file()) == text, "décochée : son fichier ne change pas")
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
	t.check(keeper.doing.keys() == [GreatBeasts.DRAGON, GreatBeasts.TURTLE] and keeper.saved.has(GreatBeasts.GIANT), "deux dorment, le géant n'est pas là")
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
		t._ws_store_file(text, WorldSave.GREAT_FILE)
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
	t._ws_store_file(JSON.stringify(full), WorldSave.GREAT_FILE)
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
	t._ws_store_file(JSON.stringify({"format": 1, "clock": 300.0, "beasts": {
		GreatBeasts.DRAGON: {"nest": NEST, "stone": ""}, GreatBeasts.TURTLE: {"mooring": [300, 310]}}}), WorldSave.GREAT_FILE)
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
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()
