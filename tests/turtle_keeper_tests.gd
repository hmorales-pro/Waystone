extends "res://tests/great_tests.gd"
## Tests du gardien de la tortue-île (server/turtle_keeper.gd, docs/plan_creatures.md §9, étape
## G6) : où elle est, ce qui est écrit d'elle, ce qu'on lui refuse. "--only=tortue-île".

const ENTRY := {"mooring": [300, 310], "met": false, "along": 0.0, "way": 1, "robe": "verte"}


func run() -> void:
	t._test("tortue-île : à son mouillage, elle dort", _test_moored)
	t._test("tortue-île : son entrée, lue et écrite", _test_entry)
	t._test("tortue-île : poser et prendre près d'elle, chez le serveur", _test_near)
	t._test("tortue-île : --essai-tortue, la rive et le radeau", _test_turtle_trial)


## Le monde de test, le dragon à son nid et elle selon `entry`.
func _open_with(entry: Variant) -> GreatKeeper:
	_store(JSON.stringify({"format": 1, "clock": 300.0, "beasts": {GreatBeasts.DRAGON: {"nest": NEST, "stone": ""}, GreatBeasts.TURTLE: entry}}))
	var server := _start()
	await t._frames(3)
	return server.great_keeper


func _test_moored() -> void:
	var keeper: GreatKeeper = await _open_with(ENTRY)
	var her := keeper.turtle
	t.check(her != null and keeper.doing.keys() == [GreatBeasts.DRAGON, GreatBeasts.TURTLE], "elle a son gardien, après le dragon")
	var m := her.moment()
	t.check(m.place.origin == Vector3(300, WS.SEA_LEVEL, 310) and m.awake == 0.0 and m.swim == 0.0 and m.quay == 0.0, "à son mouillage, endormie")
	t.check(not her.is_awake() and her.why_still() == TurtleKeeper.Still.ASLEEP and her.soon() == m.place, "elle ne va nulle part")
	t.check(her.moment() == m and her.sense == 1 and not her.met, "le même instant pour tout le pas")
	await t._frames(3)
	t.check(her.moment() != m and her.moment().place == m.place, "au pas d'après, un autre")
	# Ce qui part aux joueurs : sa route, et d'elle seule.
	var sent := bytes_to_var(var_to_bytes(keeper.entry(GreatBeasts.TURTLE))) as Dictionary
	var way := TurtleWay.from_network(sent["tour"])
	t.check(way != null and way.moment(keeper.clock).place == her.moment().place and keeper.entry(GreatBeasts.DRAGON)["tour"] == null, "sa route part avec elle")
	t.check(sent["activity"] == GreatRoute.Activity.ASLEEP and GreatRoute.from_network(sent["route"]).transform_at(9.0).is_equal_approx(m.place), "et sa place, pour qui ne la dessine pas encore")
	her.way.then(keeper.clock, 0, 1, 0)
	her.way.fold(keeper.clock + 60.0)
	keeper.clock += 60.0
	t.check(her.is_awake() and her.why_still() == TurtleKeeper.Still.NO, "éveillée, plus rien ne la retient")
	her.way = TurtleWay.tour(PackedVector3Array([m.place.origin, m.place.origin + Vector3(0, 0, -100)]), her.moment(), keeper.clock)
	t.check(her.soon().origin.distance_to(m.place.origin + Vector3(0, 0, -WS.GREAT_TURTLE_BRAKE)) < 0.001, "dès qu'elle tourne, on sait où elle sera")
	t._stop_server_only()


func _test_entry() -> void:
	# Sans cap écrit : dans le sens de sa route, à angle droit du milieu du monde.
	var middle := WS.WORLD_SIZE / 2.0
	for case: Array in [[[middle + 900, middle], 1, Vector3(0, 0, 1)], [[middle + 900, middle], -1, Vector3(0, 0, -1)], [[middle, middle - 900], 1, Vector3(1, 0, 0)], [[middle - 900, middle], 1, Vector3(0, 0, -1)]]:
		var d := TurtleKeeper.read({"mooring": case[0], "way": case[1]})
		t.check((Basis(Vector3.UP, d["yaw"]) * Vector3.FORWARD).distance_to(case[2]) < 0.001, "au %s, sens %d : tournée vers %s" % case)
	for bad: Variant in [null, 3, {}, {"mooring": "ailleurs"}, {"mooring": [1]}, {"mooring": [1, NAN]}, {"mooring": [1, "2"]}, {"mooring": [-4, 9]}, {"mooring": [1, WS.WORLD_SIZE]}]:
		t.check(TurtleKeeper.read(bad).is_empty(), "place illisible : %s" % [bad])
	var odd := TurtleKeeper.read({"mooring": [300.25, 310.5], "yaw": "nord", "along": -3, "way": 7})
	var plain := TurtleKeeper.read({"mooring": [300.25, 310.5]})
	t.check(odd == plain and odd["at"] == Vector3(300.25, WS.SEA_LEVEL, 310.5) and odd["along"] == 0.0 and odd["way"] == 1, "le reste, illisible : comme absent, et les décimales gardées")
	# Rouvert sans qu'elle s'éveille : au caractère près.
	var keeper: GreatKeeper = await _open_with(ENTRY)
	await t._frames(3)
	t._stop_server_only()
	var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_file()))
	t.check(JSON.stringify(written["beasts"][GreatBeasts.TURTLE]) == JSON.stringify(_as_json(ENTRY)), "endormie : rien n'est réécrit (%s)" % written["beasts"][GreatBeasts.TURTLE])
	# Éveillée, puis rouverte : là où elle était, tournée comme elle l'était.
	keeper = (_start() as GameServer).great_keeper
	keeper.turtle.way = TurtleWay.resting(Vector3(512.375, WS.SEA_LEVEL, 640.5), -2.25, 812.5)
	keeper.turtle.sense = -1
	keeper.turtle.met = true
	keeper.turtle.woken = true
	t._stop_server_only()
	keeper = (_start() as GameServer).great_keeper
	var m := keeper.turtle.moment()
	t.check(m.place.origin.distance_to(Vector3(512.375, WS.SEA_LEVEL, 640.5)) < 0.01 and absf(angle_difference(m.place.basis.get_euler().y, -2.25)) < 0.01 and absf(m.way - 812.5) < 0.01, "sa place, son cap, son chemin")
	t.check(keeper.turtle.sense == -1 and keeper.turtle.met and keeper.saved[GreatBeasts.TURTLE]["robe"] == "verte" and m.awake == 0.0, "son sens, et ce qu'on ne connaît pas ; elle dort")
	t._stop_server_only()


func _test_near() -> void:
	var keeper: GreatKeeper = await _open_with(ENTRY)
	var server: GameServer = t._ws_server
	var on := Vector3i(300, WS.SEA_LEVEL, 310)
	t.check(keeper.place_refusal(on) == TurtleRules.WARM and keeper.place_refusal(on + Vector3i(20, -5, 0)) == TurtleRules.NEAR and keeper.place_refusal(on + Vector3i(26, 0, 0)) == "", "poser : ni en elle, ni autour")
	t.check(keeper.build_refusal(on) == "" and keeper.build_refusal(on + Vector3i(20, -5, 0)) == "", "prendre : partout")
	await _laid(keeper)
	var nest := Vector3i(keeper.nest.place.origin.floor())
	nest.y = server.world.shape.surface_height(nest.x, nest.z) + 1
	t.check(keeper.build_refusal(nest) == GreatKeeper.WARM_REFUSAL and keeper.place_refusal(nest) == GreatKeeper.WARM_REFUSAL, "le dragon garde ce qui est à lui")
	# Une place libre : ni base, ni pierre, ni bloc posé ; un trou n'y change rien.
	var rect := GreatKeeper._around(Vector2i(on.x, on.z), WS.GREAT_TURTLE_BERTH)
	var deep := Vector3i(on.x, WS.SEA_LEVEL - WS.GREAT_TURTLE_DEPTH - 1, on.z)
	var edits := server.world.edits
	t.check(keeper.turtle.may_go(rect), "au large, libre")
	edits.set_block(on + Vector3i(3, -4, 0), Blocks.AIR, Blocks.WATER)
	edits.set_block(deep, Blocks.STONE, Blocks.WATER)
	t.check(keeper.turtle.may_go(rect), "ce qu'on a pris, ou posé plus bas qu'elle, ne compte pas")
	edits.set_block(on + Vector3i(WS.GREAT_TURTLE_BERTH, 0, 0), Blocks.PLANKS, Blocks.AIR)
	t.check(not keeper.turtle.may_go(rect) and keeper.turtle.may_go(rect.grow(-1)), "un seul bloc posé au bord, si")
	var kept: Array[Rect2i] = [Rect2i(rect.end - Vector2i.ONE, Vector2i.ONE * 9)]
	t.check(not TurtleKeeper.is_free(rect, kept, ChunkEdits.new()) and TurtleKeeper.is_free(rect.grow(-1), kept, ChunkEdits.new()), "ni une base, ni une pierre")
	# Quitté à la nage, là où elle dort depuis : à l'eau, contre elle.
	var p := _player()
	var her := keeper.turtle.moment().place
	for local: Vector3 in [Vector3(0, -1, 0), Vector3(3, 0.2, -4), Vector3(-5, -0.9, 1)]:
		p.position = her * local
		var to: Variant = keeper.turtle.beside(p)
		var feet: Vector3 = her.affine_inverse() * (to if to != null else p.position)
		t.check(to != null and GreatShape.clearance(GreatShape.TURTLE, her, PackedVector2Array([Vector2(to.x, to.z)])) > WS.PLAYER_RADIUS and feet.length() < 12.0 and absf(feet.y + WS.SWIM_FLOAT) < 0.001, "pris en elle à %s : à côté, à %s" % [local, feet])
	for local: Vector3 in [Vector3(0, 2.4, 0), Vector3(0, 9, 0), Vector3(9, -0.5, 0), Vector3(0, -6, 0)]:
		p.position = her * local
		t.check(keeper.turtle.beside(p) == null, "dessus, à côté ou dessous : %s" % local)
	t._stop_server_only()
	t._cleanup_test_world()


## --essai-tortue : déposé le matin au bord de l'eau, tourné vers elle, le radeau à côté.
func _test_turtle_trial() -> void:
	var asked := Asked.new()
	t.check(not TurtleTrial.launch(asked, PackedStringArray([DragonTrial.OPTION])) and TurtleTrial.number == 0, "sans l'option : rien")
	t.check(TurtleTrial.launch(asked, PackedStringArray([TurtleTrial.OPTION])) and asked.with == [TurtleTrial.SEED, {WS.RULE_GREAT_BEASTS: true}]
		and not WorldSave.exists(asked.world), "un monde neuf, où elle existe (%s)" % asked.world)
	t.check(load("res://scenes/main.gd").last_world(PackedStringArray([asked.world, "Ailleurs"])) == "Ailleurs", "jamais proposé à la place du sien")
	TurtleTrial._launched = false
	t._cleanup_test_world()
	t._session = t.root.get_node("Session")
	t._session.start_solo(t.TEST_WORLD, TurtleTrial.SEED, WS.RULES_DEFAULT, false, asked.with[1])
	t._game = load("res://scenes/game.tscn").instantiate()
	t.root.add_child(t._game)
	var game: Node = t._game
	var told := PackedStringArray([TurtleTrial.TITLE, TurtleTrial.NOTICE])
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000 and not (game.hud.queued_text_cards().has(told) or game.hud.text_card() == told):
		await t.physics_frame
	var server: GameServer = game.server
	var her := server.great_keeper.turtle.moment().place.origin
	var me := server.get_player(WS.SERVER_PEER_ID)
	var far := Vector2(me.position.x - her.x, me.position.z - her.z).length()
	t.check(far < 60.0 and GreatKeeper.is_day(server.world_time), "le matin, une terre à %.0f blocs d'elle" % far)
	var ground: int = game.world.shape.surface_height(floori(me.position.x), floori(me.position.z))
	t.check(ground > WS.SEA_LEVEL and me.position.y - ground < 1.0, "les pieds au sec")
	var raft := server.vehicles.raft_of_owner(me.key)
	t.check(raft != null and raft.position.distance_to(me.position) < 16.0, "son radeau à côté")
	var ahead: Vector3 = -game.local_player.global_basis.z
	t.check(ahead.dot((her - me.position).slide(Vector3.UP).normalized()) > 0.99, "elle est devant lui")
	t._stop_game()
	t._cleanup_test_world()
	t.check(TurtleTrial.number == 0, "la partie finie, l'essai aussi")
