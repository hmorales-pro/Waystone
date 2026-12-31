extends "res://tests/great_tests.gd"
## Tests du gardien de la tortue-île (server/turtle_keeper.gd, docs/plan_creatures.md §9, étape
## G6) : où elle est, ce qui est écrit d'elle, ce qu'on lui refuse. "--only=tortue-île".

## Sur sa carapace, dans son repère ; sur sa nageoire droite, posée.
const ON := Vector3(0, 2.6, 1)
const ON_FIN := Vector3(9, 1.2, -2.3)
const Shapes := preload("res://tests/vehicle_tests.gd")
const ENTRY := {"mooring": [200, 210], "met": false, "along": 0.0, "way": 1, "robe": "verte"}

## Ce qu'elle dit à qui elle attend.
const WAITING := "Elle te tend une nageoire, et t'attend."


func run() -> void:
	t._test("tortue-île : à son mouillage, elle dort", _test_moored)
	t._test("tortue-île : son entrée, lue et écrite", _test_entry)
	t._test("tortue-île : poser et prendre près d'elle, chez le serveur", _test_near)
	t._test("tortue-île : --essai-tortue, la rive et le radeau", _test_turtle_trial)
	t._test("tortue-île : un pied l'éveille, et rien d'autre", _test_woken)
	t._test("tortue-île : sa page, à qui voit sa tête", _test_her_page)
	t._test("tortue-île : elle part, et se rendort sans personne", _test_leaves)
	t._test("tortue-île : qui elle attend", _test_waits)
	t._test("tortue-île : deux qui l'abordent ensemble", _test_together)
	t._test("tortue-île : sa patience", _test_patience)
	t._test("tortue-île : sa nageoire ne se dérobe pas", _test_fin)
	t._test("tortue-île : elle reconnaît qui la connaît", _test_greets)
	t._test("tortue-île : on bâtit sur sa route", _test_shut)
	t._test("tortue-île : un radeau reste devant elle", _test_stuck)
	t._test("tortue-île : un radeau pris entre elle et une rive", _test_pinned)
	t._test("tortue-île : on a bâti là où elle dort", _test_built_on_her)
	t._test("tortue-île : un monde neuf, et le refus d'un totem", _test_new_world)
	t._test("tortue-île : ce qu'on raconte, une seule fois", _test_hint)
	t._test("tortue-île : au carnet", _test_in_journal)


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
	t.check(m.place.origin == Vector3(200, WS.SEA_LEVEL, 210) and m.awake == 0.0 and m.swim == 0.0 and m.quay == 0.0, "à son mouillage, endormie")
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
	t.check(her.is_awake(), "éveillée")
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
	var on := Vector3i(200, WS.SEA_LEVEL, 210)
	t.check(keeper.place_refusal(on) == TurtleRules.WARM and keeper.place_refusal(on + Vector3i(20, -5, 0)) == TurtleRules.NEAR + TurtleRules.TOTEM_MORE and keeper.place_refusal(on + Vector3i(26, 0, 0)) == "", "poser : ni en elle, ni autour")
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


## Un radeau est là où sortira sa tête.
class Crowded:
	extends VehicleManager
	var clear := false

	func island_is_clear() -> bool:
		return clear


## Le serveur, elle à sa place ; son temps avance à la main (`_live`).
func _her_server(entry := {}) -> GameServer:
	await _open_with(ENTRY.merged(entry, true))
	var server: GameServer = t._ws_server
	_stub(server)
	server.great_keeper.set_physics_process(false)
	return server


func _close(server: GameServer) -> void:
	server.players.clear()
	_stop(server)


## Quelqu'un, entré et arrivé, à `local` dans son repère à elle ; `on` : c'est elle qui le porte.
func _someone(server: GameServer, id: int, local: Vector3, on := false) -> ServerPlayer:
	var p := ServerPlayer.new(id, "Ana%d" % id, "")
	p.arrived = true
	server.players[id] = p
	_put(server, p, local, on)
	return p


func _put(server: GameServer, p: ServerPlayer, local: Vector3, on := false) -> void:
	p.raft_id = WS.ABOARD_TURTLE if on else 0
	p.raft_local = local if on else Vector3.ZERO
	p.position = server.great_keeper.turtle.moment().place * local


## Dans l'eau, à `far` blocs d'elle sur sa droite.
func _swim(far: float) -> Vector3:
	return Vector3(far, -WS.SWIM_FLOAT, 0)


## `seconds` de sa vie, par quarts de seconde ; `each` à chacun, `until` l'arrête.
func _live(server: GameServer, seconds: float, until := Callable(), each := Callable()) -> bool:
	var keeper := server.great_keeper
	var her := keeper.turtle
	for i in roundi(seconds / WS.GREAT_CHECK):
		if until.is_valid() and until.call():
			return true
		keeper.clock += WS.GREAT_CHECK
		for id: int in server.players:
			var p: ServerPlayer = server.players[id]
			if p.raft_id == WS.ABOARD_TURTLE:
				p.position = her.moment().place * p.raft_local
		her.tick(WS.GREAT_CHECK)
		if her._task >= 0:
			her.finish()
		if each.is_valid():
			each.call()
	return until.is_valid() and until.call()


func _told(server: GameServer, id: int) -> Array:
	return (t.get_multiplayer(server.game.get_path()) as Object).get("calls").filter(func(c: Dictionary) -> bool: return c["method"] == "receive_message" and c["peer"] == id).map(
		func(c: Dictionary) -> String: return c["args"][0])


func _written() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(_file()))["beasts"][GreatBeasts.TURTLE]


## Elle nage, à pleine allure ; sur son dos, le joueur 20.
func _swimming(entry := {}) -> GameServer:
	var server := await _her_server(entry)
	var her := server.great_keeper.turtle
	_someone(server, 20, ON, true)
	t.check(_live(server, 120.0, func() -> bool: return her.moment().swim == 1.0), "elle nage")
	return server


func _test_woken() -> void:
	var server := await _her_server()
	var keeper := server.great_keeper
	var her := keeper.turtle
	var p := _someone(server, 20, _swim(5.0))
	var at_her := _someone(server, 21, Vector3(8, 0.7, 0))
	at_her.raft_id = 1
	var late := _someone(server, 22, ON, true)
	late.arrived = false
	_live(server, 60.0)
	t.check(not her.is_awake() and not her.woken and keeper.doing[GreatBeasts.TURTLE]["activity"] == GreatRoute.Activity.ASLEEP, "un nageur, un radeau contre elle, un joueur qui charge encore : elle dort")
	t.check(_told(server, 20).is_empty() and _told(server, 21).is_empty() and her.moment().quay == 0.0, "et n'attend personne")
	keeper._may_search = false
	_put(server, p, ON, true)
	_live(server, 30.0)
	t.check(not her.is_awake(), "sans savoir où sont les bases, elle ne s'éveille pas")
	keeper._may_search = true
	# Le pied posé : l'eau frémit, et rien ne sort tant qu'un radeau est à cette place.
	var crowd := Crowded.new(server.world)
	server.vehicles = crowd
	_live(server, 0.25)
	t.check(her.woken and her.met and _written()["met"] == true and her.why_still() == TurtleKeeper.Still.WAKING, "un pied posé : elle s'éveille, et c'est écrit")
	t.check(_told(server, 20) == [TurtleKeeper.STIR_TEXT], "« %s »" % TurtleKeeper.STIR_TEXT)
	_live(server, 8.0)
	t.check(absf(her.moment().awake - TurtleKeeper.STIRS) < 0.001 and her.why_still() == TurtleKeeper.Still.WAKING, "un radeau là où sortira sa tête : elle attend")
	crowd.clear = true
	_live(server, 1.0 + WS.GREAT_TURTLE_HEAD)
	t.check(her.moment().awake == 1.0, "la place est libre : la voilà")
	_close(server)
	# Le radeau ne part pas : elle ne l'attend pas sans fin.
	server = await _her_server()
	her = server.great_keeper.turtle
	server.vehicles = Crowded.new(server.world)
	_someone(server, 20, ON, true)
	_live(server, WS.GREAT_TURTLE_WAITS)
	t.check(her.moment().awake <= TurtleKeeper.STIRS, "dix secondes au plus")
	t.check(_live(server, 1.5 + WS.GREAT_TURTLE_HEAD, func() -> bool: return her.moment().awake == 1.0), "puis elle sort quand même")
	_close(server)
	t._cleanup_test_world()


func _test_her_page() -> void:
	var server := await _her_server()
	var her := server.great_keeper.turtle
	var looks := _someone(server, 20, ON, true)
	var away := _someone(server, 21, ON, true)
	var known := func(p: ServerPlayer) -> bool: return p.journal.has(Journal.GRANDES, GreatBeasts.TURTLE)
	var each := func() -> void:
		var to := her.moment().place * GreatShape.face() - looks.eye_position()
		looks.yaw = atan2(-to.x, -to.z)
		looks.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		away.yaw = looks.yaw + PI
		away.pitch = 0.0
	_live(server, 200.0, func() -> bool: return her.moment().awake == 1.0, each)
	t.check(not known.call(away), "pas au premier pied")
	_live(server, 1.0, Callable(), each)
	t.check(known.call(looks) and not known.call(away) and _told(server, 21).has(TurtleKeeper.LOOK_TEXT) and not _told(server, 20).has(TurtleKeeper.LOOK_TEXT), "qui la regarde a sa page ; à l'autre : « %s »" % TurtleKeeper.LOOK_TEXT)
	_live(server, WS.GREAT_TURTLE_LOOK - 3.0, Callable(), each)
	t.check(not known.call(away), "pas encore")
	_live(server, 3.0, Callable(), each)
	t.check(known.call(away), "au bout de %d s, l'autre aussi" % WS.GREAT_TURTLE_LOOK)
	t.check(_told(server, 20).count(TurtleRules.GOING) <= 1 and _told(server, 21).count(TurtleKeeper.STIR_TEXT) == 1, "chaque phrase une fois")
	_close(server)
	t._cleanup_test_world()


func _test_leaves() -> void:
	var server := await _her_server()
	var keeper := server.great_keeper
	var her := keeper.turtle
	var friend := _someone(server, 21, _swim(150.0))
	var from := her.moment().place.origin
	# De loin, sa route se cherche déjà, dans un fil, au vrai pas du jeu.
	keeper.set_physics_process(true)
	var t0 := Time.get_ticks_msec()
	while not her._ready and Time.get_ticks_msec() - t0 < 20000:
		await t.physics_frame
	keeper.set_physics_process(false)
	t.check(her._ready and not her.is_awake() and not her.woken, "quelqu'un au loin : sa route est prête, elle dort")
	var p := _someone(server, 20, ON, true)
	t.check(_live(server, 150.0, func() -> bool: return her.moment().way > 60.0), "elle est partie")
	var route := TurtleWay.from_network(bytes_to_var(var_to_bytes(keeper.entry(GreatBeasts.TURTLE)["tour"])))
	t.check(route != null and route.moment(keeper.clock).place.is_equal_approx(her.moment().place) and route.moment(keeper.clock + 40.0).place.is_equal_approx(her.way.moment(keeper.clock + 40.0).place), "chacun la voit au même endroit, et l'y verra")
	t.check(keeper.doing[GreatBeasts.TURTLE]["activity"] == GreatRoute.Activity.MOVING and _told(server, 20).count(TurtleRules.GOING) == 1, "elle nage ; son premier voyage est dit")
	t.check(_told(server, 21) == [TurtleKeeper.SWIMS_TEXT], "de la rive : « %s »" % TurtleKeeper.SWIMS_TEXT)
	# Un ami qui regarde de loin la garde éveillée ; hors de vue de tous, elle s'arrête, puis rentre la tête.
	_put(server, p, _swim(300.0))
	_put(server, friend, _swim(150.0))
	_live(server, 1.0)
	_live(server, 40.0, Callable(), func() -> void: _put(server, friend, _swim(150.0)))
	t.check(her.moment().swim == 1.0, "quelqu'un à 150 blocs : elle nage")
	_put(server, friend, _swim(300.0))
	_live(server, WS.GREAT_TURTLE_ALONE - 1.0)
	t.check(her.moment().swim == 1.0, "seule depuis peu : elle nage encore")
	var order := [0.0]
	_live(server, 60.0, func() -> bool: return her.moment().awake == 0.0, func() -> void:
		if her.moment().swim > 0.0:
			order[0] = maxf(order[0], 1.0 - her.moment().awake))
	t.check(her.moment().awake == 0.0 and order[0] == 0.0, "elle s'arrête, puis rentre la tête")
	t.check(keeper.doing[GreatBeasts.TURTLE]["activity"] == GreatRoute.Activity.ASLEEP and her.why_still() == TurtleKeeper.Still.ASLEEP, "elle dort")
	var lies := her.moment().place
	t.check(lies.origin.distance_to(from) > 60.0 and absf(_written()["mooring"][0] - lies.origin.x) < 0.01 and absf(_written()["along"] - her.moment().way) < 0.01, "là où elle est arrivée, et c'est écrit")
	_live(server, 60.0)
	t.check(her.moment().place == lies, "elle n'en bouge plus")
	_close(server)
	var again := (_start() as GameServer).great_keeper.turtle.moment()
	t.check(again.place.origin.distance_to(lies.origin) < 0.01 and again.awake == 0.0, "rouvert : à un centième de bloc près")
	t._stop_server_only()
	# Fermée pendant qu'elle cherche : sa recherche s'attend.
	server = await _her_server()
	her = server.great_keeper.turtle
	_someone(server, 20, _swim(250.0))
	her.tick(WS.GREAT_CHECK)
	var searching := her._task >= 0
	_close(server)
	t.check(searching and her._task < 0, "la partie fermée pendant qu'elle cherche : rien ne reste en route")
	t._cleanup_test_world()


func _test_waits() -> void:
	var server := await _swimming()
	var keeper := server.great_keeper
	var her := keeper.turtle
	var up := Vector3(0, 5, 0)
	var cases := [["à la nage, à 23 blocs", _swim(23.0), 0, "", true], ["à la nage, à 25 blocs", _swim(25.0), 0, "", false],
		["sur un radeau, à 20 blocs", Vector3(20, 0.7, 0), 1, "", true], ["en l'air", _swim(10.0) + up, 0, "", false],
		["couché sur son radeau", Vector3(20, 0.7, 0), 1, WS.REST_EMOTE, false]]
	for c: Array in cases:
		t.check(_live(server, 200.0, func() -> bool: return her.moment().swim == 1.0), "elle nage")
		var p := _someone(server, 30 + cases.find(c), c[1])
		p.raft_id = c[2]
		p.emote = c[3]
		var local: Vector3 = c[1]
		_live(server, 13.0, Callable(), func() -> void: p.position = her.moment().place * local)
		t.check((her.why_still() == TurtleKeeper.Still.WAITS) == c[4], "%s : %s" % [c[0], "elle l'attend" if c[4] else "elle passe"])
		if c[4]:
			t.check(_live(server, 8.0, func() -> bool: return her.moment().quay == 1.0) and her.moment().side == 1 and _told(server, p.peer_id).count(WAITING) == 1, "arrêtée, une nageoire de son côté : « %s »" % WAITING)
			t.check(keeper.doing[GreatBeasts.TURTLE]["activity"] == GreatRoute.Activity.WELCOMING, "et tous le savent")
			# Il s'éloigne : elle l'attend jusqu'à 48 blocs.
			_put(server, p, _swim(47.0))
			p.raft_id = c[2]
			_live(server, 3.0)
			t.check(her.why_still() == TurtleKeeper.Still.WAITS, "à 47 blocs, elle l'attend encore")
			_put(server, p, _swim(49.0))
			p.raft_id = c[2]
			_live(server, 0.25)
			t.check(her.why_still() == TurtleKeeper.Still.NO, "à 49, non")
		server.players.erase(p.peer_id)
	# Deux nageurs : la nageoire va au plus proche, et n'en change plus.
	_live(server, 200.0, func() -> bool: return her.moment().swim == 1.0)
	var left := _someone(server, 40, _swim(-9.0))
	var right := _someone(server, 41, _swim(14.0))
	_live(server, 20.0, func() -> bool: return her.moment().quay == 1.0, func() -> void:
		_put(server, left, _swim(-9.0))
		_put(server, right, _swim(14.0)))
	t.check(her.moment().side == -1, "à gauche, le plus proche")
	_put(server, left, _swim(-15.0))
	_live(server, 5.0)
	t.check(her.moment().side == -1 and her.moment().quay == 1.0, "posée, elle reste là")
	server.players.erase(40)
	server.players.erase(41)
	# Son radeau appelé de son dos : elle s'arrête du bon côté, le temps qu'il monte à bord.
	_live(server, 200.0, func() -> bool: return her.moment().swim == 1.0)
	var rider: ServerPlayer = server.players[20]
	her.wait_for(rider, her.moment().place * Vector3(-16, 0, 0))
	t.check(_live(server, 16.0, func() -> bool: return her.moment().quay == 1.0) and her.moment().side == -1 and _told(server, 20).has(TurtleKeeper.CALLED_TEXT), "« %s »" % TurtleKeeper.CALLED_TEXT)
	her.wait_for(rider, her.moment().place * Vector3(-16, 0, 0))
	t.check(_told(server, 20).count(TurtleKeeper.CALLED_TEXT) == 1, "rappelé pendant qu'elle attend : elle ne le redit pas")
	_live(server, WS.GREAT_TURTLE_CALLED, func() -> bool: return her.why_still() == TurtleKeeper.Still.NO)
	t.check(her.why_still() == TurtleKeeper.Still.NO, "trente secondes au plus")
	_live(server, 200.0, func() -> bool: return her.moment().swim == 1.0)
	her.wait_for(rider, her.moment().place * Vector3(-16, 0, 0))
	_live(server, 2.0)
	_put(server, rider, Vector3(-12, 0.7, 0))
	rider.raft_id = 7
	_live(server, 0.5)
	t.check(her.why_still() == TurtleKeeper.Still.NO, "à son bord : il s'en va, elle ne l'attend pas")
	_close(server)
	t._cleanup_test_world()


## L'un monte, l'autre reste à l'eau : chacun sait ce qu'elle fait, sans qu'on la nomme trop tôt.
func _test_together() -> void:
	var knows := func(p: ServerPlayer) -> bool: return p.journal.has(Journal.GRANDES, GreatBeasts.TURTLE)
	var server := await _her_server()
	var her := server.great_keeper.turtle
	var up := _someone(server, 20, ON, true)
	var swims := _someone(server, 21, _swim(12.0))
	var each := func() -> void: # il lui tourne le dos : sa page tarde
		var to := her.moment().place * GreatShape.face() - up.eye_position()
		up.yaw = atan2(-to.x, -to.z) + PI
		_put(server, swims, _swim(12.0))
	_live(server, 60.0, func() -> bool: return her.moment().awake > 0.95, each)
	t.check(_told(server, 21).is_empty(), "sa tête sort : rien ne se dit encore à qui est à l'eau")
	_live(server, 6.0, Callable(), each)
	t.check(her.moment().quay == 1.0 and _told(server, 21) == [WAITING], "à l'arrêt aussi : « %s »" % [_told(server, 21)])
	t.check(not knows.call(up) and not _told(server, 20).has("Elle attend Ana21."), "qui est sur elle ne la connaît pas encore : rien")
	_live(server, WS.GREAT_TURTLE_LOOK, Callable(), each)
	t.check(knows.call(up) and _told(server, 20).count("Elle attend Ana21.") == 1, "puis il sait pourquoi elle ne part pas (%s)" % [_told(server, 20)])
	server.journal_keeper.note(swims, Journal.GRANDES, GreatBeasts.TURTLE)
	_put(server, swims, ON, true)
	server.great_keeper._said.clear()
	t.check(_live(server, 20.0, func() -> bool: return her.moment().swim > 0.0) and [20, 21].map(func(id: int) -> int: return _told(server, id).count("Elle attend Ana21.")) == [1, 0], "monté, il n'est plus attendu, et personne ne le dit")
	_close(server)
	# Seul, et sans la regarder : elle nage déjà, « elle t'attend » vient après sa page.
	server = await _her_server()
	her = server.great_keeper.turtle
	up = _someone(server, 20, ON, true)
	var early := [0, 0]
	_live(server, 60.0, Callable(), func() -> void:
		var to := her.moment().place * GreatShape.face() - up.eye_position()
		up.yaw = atan2(-to.x, -to.z) + PI
		if not knows.call(up):
			early[0] += int(_told(server, 20).has(TurtleRules.GOING))
			early[1] += int(her.moment().swim > 0.0))
	t.check(early[1] > 0 and early[0] == 0, "elle nage depuis %.1f s et il ne sait pas qui elle est : rien d'elle ne se dit" % (early[1] * WS.GREAT_CHECK))
	t.check(_told(server, 20).count(TurtleRules.GOING) == 1, "sa page venue : « %s »" % TurtleRules.GOING)
	_close(server)
	t._cleanup_test_world()


func _test_patience() -> void:
	var server := await _swimming()
	var her := server.great_keeper.turtle
	var p := _someone(server, 30, _swim(12.0))
	var stay := func() -> void: _put(server, p, _swim(12.0))
	_live(server, 20.0, func() -> bool: return her.moment().quay == 1.0, stay)
	_live(server, WS.GREAT_TURTLE_STAYS - 10.0, Callable(), stay)
	t.check(her.why_still() == TurtleKeeper.Still.WAITS, "près de deux minutes : elle l'attend")
	t.check(_live(server, 11.0, func() -> bool: return her.why_still() == TurtleKeeper.Still.NO, stay), "deux minutes : elle repart")
	t.check(_live(server, 20.0, func() -> bool: return her.moment().swim == 1.0, stay), "et nage")
	_live(server, 20.0, Callable(), stay)
	t.check(her.why_still() == TurtleKeeper.Still.NO, "elle ne s'arrête plus pour lui")
	# Une minute sur son dos la lui rend ; un plongeon de temps en temps, non.
	_put(server, p, ON, true)
	_live(server, WS.GREAT_TURTLE_RESTED - 5.0)
	_put(server, p, _swim(12.0))
	_live(server, 1.0, Callable(), stay)
	t.check(her.why_still() == TurtleKeeper.Still.NO, "moins d'une minute sur son dos : rien n'y change")
	_put(server, p, ON, true)
	_live(server, WS.GREAT_TURTLE_RESTED + 1.0)
	_put(server, p, _swim(12.0))
	_live(server, 1.0, Callable(), stay)
	t.check(her.why_still() == TurtleKeeper.Still.WAITS, "une minute : elle l'attend de nouveau")
	# Un ami qui l'escorte s'éloigne et revient : elle ne s'arrête pas pour lui à chaque fois.
	her._patience[p.key] = 0.0
	for far: Array in [[60.0, false], [WS.GREAT_TURTLE_WITH - 10.0, false], [WS.GREAT_TURTLE_WITH + 10.0, true]]:
		_live(server, 1.0, Callable(), stay)
		_put(server, p, _swim(far[0]))
		_live(server, 1.0)
		_live(server, 1.0, Callable(), stay)
		t.check((her.why_still() == TurtleKeeper.Still.WAITS) == far[1], "revenu de %.0f blocs : %s" % [far[0], "elle l'attend de nouveau" if far[1] else "elle passe"])
	_close(server)
	t._cleanup_test_world()


func _test_fin() -> void:
	t.check(not GreatShape.carries(GreatShape.turtle(0), ON_FIN, INF) and GreatShape.carries(GreatShape.turtle(1), ON_FIN, INF) and GreatShape.carries(GreatShape.turtle(0), ON, INF), "les places de l'essai : sa nageoire, sa carapace")
	var server := await _swimming()
	var her := server.great_keeper.turtle
	var p := _someone(server, 30, _swim(12.0))
	_live(server, 20.0, func() -> bool: return her.moment().quay == 1.0, func() -> void: _put(server, p, _swim(12.0)))
	var least := [1.0]
	_put(server, p, ON_FIN + Vector3(3, -1, 0))
	_live(server, 2.0, Callable(), func() -> void: least[0] = minf(least[0], her.moment().quay))
	t.check(least[0] == 1.0, "il se hisse, sorti de l'eau et pas encore sur elle : elle ne la lui retire pas")
	_put(server, p, ON_FIN, true)
	_live(server, WS.GREAT_TURTLE_STAYS + 20.0, Callable(), func() -> void: least[0] = minf(least[0], her.moment().quay))
	t.check(least[0] == 1.0 and her.why_still() == TurtleKeeper.Still.WAITS, "les pieds sur sa nageoire : elle ne bouge pas, si longtemps que ce soit")
	_put(server, p, ON, true)
	_live(server, WS.GREAT_TURTLE_SURE - 0.5)
	t.check(her.why_still() == TurtleKeeper.Still.WAITS, "tout juste monté : elle attend encore")
	_live(server, 1.0)
	t.check(her.why_still() == TurtleKeeper.Still.NO, "monté pour de bon : elle repart")
	var together := [0.0]
	_live(server, 20.0, func() -> bool: return her.moment().swim == 1.0, func() -> void: together[0] = maxf(together[0], her.moment().swim * her.moment().quay))
	t.check(her.moment().swim == 1.0 and together[0] == 0.0, "la nageoire rentrée d'abord")
	# De sa carapace, il y redescend pendant qu'elle attend un autre, qui s'en va.
	var other := _someone(server, 31, _swim(12.0))
	_live(server, 20.0, func() -> bool: return her.moment().quay == 1.0, func() -> void: _put(server, other, _swim(12.0)))
	_put(server, p, ON_FIN, true)
	_live(server, 1.0)
	_put(server, other, _swim(300.0))
	_live(server, 10.0)
	t.check(her.moment().quay == 1.0 and her.why_still() == TurtleKeeper.Still.WAITS, "qui y redescend n'est pas mis à l'eau")
	# Arrêté à la racine de sa nageoire, au-dessus de la carapace : c'est encore elle qui le porte.
	for x: float in [5.2, 5.7, 6.1, 9.0]:
		_put(server, p, Vector3(x, GreatShape.top(GreatShape.fin(1), x, ON_FIN.z), ON_FIN.z), true)
		_live(server, 10.0)
		t.check(her.moment().quay == 1.0, "arrêté à sa racine (%.1f) : elle la lui laisse" % x)
	# Dans un coin, elle seule le tient : dessous, la carapace est trop raide, ou n'est plus là.
	for at: Vector3 in [Vector3(5.29, 0.82, -4.03), Vector3(5.7, 0.66, -0.18), Vector3(6.2, 0.74, -0.08)]:
		_put(server, p, at, true)
		_live(server, 10.0)
		t.check(her.moment().quay == 1.0, "arrêté dans un coin (%s) : elle la lui laisse" % at)
	_put(server, p, ON, true)
	t.check(_live(server, 20.0, func() -> bool: return her.moment().swim > 0.0), "remonté : elle repart")
	# Il y redescend juste quand elle la rentre : elle le porte encore, et la retend.
	for after: float in [0.25, 1.0, 1.5]:
		_live(server, 60.0, func() -> bool: return her.moment().swim == 1.0)
		_live(server, 30.0, func() -> bool: return her.moment().quay == 1.0, func() -> void: _put(server, other, _swim(12.0)))
		_put(server, other, _swim(300.0))
		_live(server, 5.0, func() -> bool: return her._aims()[2] == 0.0)
		_live(server, after)
		_put(server, p, ON_FIN, true)
		var held := [true, 1.0]
		_live(server, 6.0, Callable(), func() -> void:
			held[0] = held[0] and TurtleRules.solid(her.moment()).size() > 1
			held[1] = minf(held[1], her.moment().quay))
		t.check(held[0] and held[1] < 1.0 and her.moment().quay == 1.0, "%.2f s après l'ordre : il y tient, elle la retend (au plus bas %.2f)" % [after, held[1]])
		_put(server, p, ON, true)
		_live(server, 20.0, func() -> bool: return her.moment().swim > 0.0)
	_close(server)
	t._cleanup_test_world()


func _test_greets() -> void:
	var server := await _her_server()
	var keeper := server.great_keeper
	var her := keeper.turtle
	var p := _someone(server, 20, _swim(47.0))
	_live(server, 5.0)
	t.check(not her.is_awake(), "un inconnu à 47 blocs : elle dort")
	server.journal_keeper.note(p, Journal.GRANDES, GreatBeasts.TURTLE)
	_live(server, 1.0)
	t.check(keeper.doing[GreatBeasts.TURTLE]["activity"] == GreatRoute.Activity.REST and _told(server, 20) == [TurtleKeeper.KNOWS_TEXT], "« %s »" % TurtleKeeper.KNOWS_TEXT)
	_live(server, 12.0)
	t.check(her.moment().awake == 1.0 and her.moment().quay == 0.0 and not her.woken, "la tête levée, rien d'autre")
	_put(server, p, _swim(12.0))
	_live(server, 6.0)
	t.check(her.moment().quay == 1.0 and her.moment().swim == 0.0, "tout près : elle lui tend une nageoire")
	_put(server, p, ON_FIN, true)
	_live(server, 0.5)
	t.check(her.why_still() == TurtleKeeper.Still.WAITS and her.woken and _written()["met"] == true, "un pied sur elle : éveillée, sans rentrer la tête")
	_put(server, p, ON, true)
	t.check(_live(server, 40.0, func() -> bool: return her.moment().swim > 0.0), "monté : elle part")
	_close(server)
	# Il s'en va sans monter : la tête rentre, et rien ne s'écrit.
	server = await _her_server()
	her = server.great_keeper.turtle
	p = _someone(server, 20, _swim(47.0))
	server.journal_keeper.note(p, Journal.GRANDES, GreatBeasts.TURTLE)
	_live(server, 12.0)
	_put(server, p, _swim(60.0))
	_live(server, WS.GREAT_TURTLE_ALONE - 1.0)
	t.check(her.moment().awake == 1.0, "parti depuis peu : la tête reste levée")
	_live(server, 3.0 + WS.GREAT_TURTLE_HEAD)
	t.check(her.moment().awake == 0.0 and not her.woken, "parti depuis vingt secondes : elle se rendort")
	_close(server)
	t.check(JSON.stringify(_written()) == JSON.stringify(_as_json(ENTRY)), "et rien n'est écrit d'elle")
	t._cleanup_test_world()


## Une jetée, de l'île au bord du monde, en travers de sa route à `at` ; ses blocs.
func _pier(server: GameServer, at: Vector3) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var middle := Vector3(WS.WORLD_SIZE * 0.5, WS.SEA_LEVEL, WS.WORLD_SIZE * 0.5)
	var way := (at - middle).normalized()
	var d := 200.0
	while WorldShape.is_inside(floori(middle.x + way.x * d), floori(middle.z + way.z * d)):
		var cell := Vector3i((middle + way * d).floor())
		server.world.edits.set_block(cell, Blocks.PLANKS, Blocks.AIR)
		out.append(cell)
		d += 5.0
	return out


func _test_shut() -> void:
	var server := await _swimming()
	var keeper := server.great_keeper
	var her := keeper.turtle
	# On prend dix blocs devant elle : rien. On en pose un : elle le contourne.
	var ahead := her.way.ahead(keeper.clock, 40.0).origin
	for i in 10:
		server.world.edits.set_block(Vector3i(ahead.floor()) + Vector3i(i % 5, -2 - i / 5, 0), Blocks.AIR, Blocks.WATER)
	var route := her.way
	_live(server, 20.0)
	t.check(her.way == route and her.moment().swim == 1.0, "dix blocs pris sur sa route : elle passe")
	ahead = her.way.ahead(keeper.clock, 45.0).origin
	var post := Vector3i(ahead.floor())
	server.world.edits.set_block(post, Blocks.PLANKS, Blocks.AIR)
	var near := [INF]
	var each := func() -> void: near[0] = minf(near[0], Vector2(her.moment().place.origin.x - ahead.x, her.moment().place.origin.z - ahead.z).length())
	t.check(_live(server, 60.0, func() -> bool: return her.way != route, each) and her.way.moment(her.way.turn[0]).swim == 0.0, "un bloc posé : elle s'arrête d'abord")
	_live(server, 160.0, Callable(), each)
	t.check(near[0] > WS.GREAT_TURTLE_BERTH and her.moment().place.origin.distance_to(ahead) > 30.0 and her.sense == 1, "et le contourne, à %.0f blocs au plus près" % near[0])
	t.check(not _told(server, 20).has(TurtleKeeper.TURNS_TEXT), "sans demi-tour")
	# Une jetée d'un bord à l'autre : demi-tour. Deux : elle attend, et cherche une fois par minute.
	route = her.way
	ahead = her.way.ahead(keeper.clock, 60.0).origin
	var pier := _pier(server, ahead)
	t.check(_live(server, 100.0, func() -> bool: return her.way != route) and her.sense == -1, "le passage est fermé : l'autre sens")
	t.check(her.moment().place.origin.distance_to(ahead) >= WS.GREAT_TURTLE_ROOM and _told(server, 20).count(TurtleKeeper.TURNS_TEXT) == 1 and _written()["way"] == -1.0, "arrêtée à %.0f blocs ; « %s »" % [her.moment().place.origin.distance_to(ahead), TurtleKeeper.TURNS_TEXT])
	_live(server, 60.0, func() -> bool: return her.moment().swim == 1.0)
	pier.append_array(_pier(server, her.way.ahead(keeper.clock, 40.0).origin))
	t.check(_live(server, 60.0, func() -> bool: return her.why_still() == TurtleKeeper.Still.SHUT), "fermé des deux côtés")
	_live(server, 10.0)
	var lies := her.moment().place
	var searches := [0, her._next_search]
	_live(server, 200.0, Callable(), func() -> void:
		if her._next_search != searches[1]:
			searches[0] += 1
			searches[1] = her._next_search)
	t.check(searches[0] in [3, 4], "en 200 s, elle a cherché %d fois" % searches[0])
	t.check(her.moment().place == lies and _told(server, 20).count(TurtleKeeper.SHUT_TEXT) == 1, "« %s »" % TurtleKeeper.SHUT_TEXT)
	for cell in pier:
		server.world.edits.set_block(cell, Blocks.AIR, Blocks.AIR)
	t.check(_live(server, 120.0, func() -> bool: return her.moment().swim > 0.0), "le passage rouvert : elle repart")
	_close(server)
	t._cleanup_test_world()


func _test_stuck() -> void:
	var server := await _swimming()
	var her := server.great_keeper.turtle
	Shapes._raft(server.vehicles, 7, {}, Vector3(1000, 0, 1000))
	var route := her.way
	server.vehicles.stuck.assign([7])
	_live(server, 1.0)
	t.check(her.why_still() == TurtleKeeper.Still.STUCK, "un radeau qui ne s'écarte pas : elle s'arrête")
	_live(server, 6.0)
	server.vehicles.stuck.clear()
	_live(server, 12.0)
	t.check(her.way == route and her.moment().swim > 0.0, "il est parti à temps : elle continue")
	_live(server, 10.0)
	server.vehicles.stuck.assign([7])
	t.check(_live(server, 40.0, func() -> bool: return her.way != route) and her.sense == -1, "au bout de dix secondes, l'autre sens")
	server.vehicles.stuck.clear()
	t.check(_live(server, 60.0, func() -> bool: return her.moment().swim == 1.0), "et elle s'en va")
	t.check(_told(server, 20).count("Un radeau lui barre la route : elle fait demi-tour.") == 1 and not _told(server, 20).has(TurtleKeeper.TURNS_TEXT), "dit pour ce que c'est : un radeau")
	# L'autre sens est fermé aussi : elle attend, et le dit une fois.
	_pier(server, her.way.ahead(server.great_keeper.clock, -45.0).origin)
	route = her.way
	server.vehicles.stuck.assign([7])
	_live(server, 150.0)
	t.check(her.way == route and her.moment().swim == 0.0 and _told(server, 20).count("Un radeau lui barre la route : elle attend qu'il s'écarte.") == 1, "fermé derrière elle : elle attend qu'il s'écarte")
	server.vehicles.stuck.clear()
	t.check(_live(server, 20.0, func() -> bool: return her.moment().swim == 1.0) and her.way == route, "il s'écarte : elle continue")
	_close(server)
	t._cleanup_test_world()


## Elle et les radeaux, au pas de leur simulation ; `each` à chacun.
func _sail(server: GameServer, seconds: float, each := Callable()) -> void:
	var keeper := server.great_keeper
	var her := keeper.turtle
	for i in roundi(seconds * 20.0):
		keeper.clock += 0.05
		for id: int in server.players:
			server.players[id].position = her.moment().place * server.players[id].raft_local
		her.tick(0.05)
		if her._task >= 0:
			her.finish()
		server.vehicles.island = {"moment": her.moment(), "soon": her.soon()}
		server.vehicles.step(0.05, int(keeper.clock * 1000.0))
		if each.is_valid():
			each.call()


## Pris entre elle et la rive, un radeau ne s'écarte ni dans un sens ni dans l'autre : un
## demi-tour, un seul, puis elle s'en va.
func _test_pinned() -> void:
	for case: Array in [["un petit radeau", {}, 14.0], ["une grande maison", Shapes.house(), 18.0]]:
		var server := await _her_server()
		var her := server.great_keeper.turtle
		var sea: Object = Shapes.Sea.new()
		server.vehicles.waters = sea
		var place := her.moment().place
		var inverse := place.affine_inverse()
		for x in range(140, 261):
			for z in range(150, 271):
				if (inverse * Vector3(x + 0.5, WS.SEA_LEVEL, z + 0.5)).x > case[2]:
					sea.rocks[Vector2i(x, z)] = 0
		var r := Shapes._raft(server.vehicles, 1, case[1], place.origin, place.basis.get_euler().y)
		r.driver_peer = 0
		var at := place * Vector3(6.85 - r.shape.hull.position.x, 0, -1.0)
		r.position = Vector3(at.x, Raft.float_height(), at.z)
		t.check(server.vehicles.waters.fits(r.shape, r.position, r.yaw, true), "%s tient là" % case[0])
		_someone(server, 20, ON, true)
		var turns := [0, her.sense, false]
		_sail(server, 200.0, func() -> void:
			turns[2] = turns[2] or server.vehicles.stuck.has(1)
			if her.sense != turns[1]:
				turns[0] += 1
				turns[1] = her.sense)
		var gone := her.moment().place.origin.distance_to(place.origin)
		t.check(turns[2] and turns[0] == 1 and gone > 60.0 and her.moment().swim == 1.0, "%s, coincé : %d demi-tour, et elle est partie, à %.0f blocs" % [case[0], turns[0], gone])
		t.check(_told(server, 20).filter(func(said: String) -> bool: return "demi-tour" in said) == ["Un radeau lui barre la route : elle fait demi-tour."], "dit une fois (%s)" % [_told(server, 20)])
		t.check(server.vehicles.waters.fits(r.shape, r.position, r.yaw, false), "il n'est pas entré dans la rive")
		_close(server)
	t._cleanup_test_world()


func _test_built_on_her() -> void:
	_store(JSON.stringify({"format": 1, "clock": 300.0, "beasts": {GreatBeasts.DRAGON: {"nest": NEST, "stone": ""}, GreatBeasts.TURTLE: ENTRY.merged({"yaw": 1.25, "along": 40.5}, true)}}))
	var server := _start(null)
	t.check(server.great_keeper == null or server.great_keeper.turtle == null, "règle éteinte : elle n'est pas là")
	var post := Vector3i(206, WS.SEA_LEVEL, 212)
	server.world.apply_block_change(post, Blocks.PLANKS)
	t._stop_server_only()
	server = _start()
	var keeper := server.great_keeper
	t.check(keeper.turtle == null and await _found(keeper), "on a bâti là où elle dormait : elle se cherche une place")
	var at := keeper.turtle.moment().place.origin
	t.check(at.distance_to(Vector3(200, WS.SEA_LEVEL, 210)) < 120.0 and maxi(absi(floori(at.x) - post.x), absi(floori(at.z) - post.z)) > WS.GREAT_TURTLE_BERTH, "tout près, et libre (%s)" % at)
	t.check(keeper.saved[GreatBeasts.TURTLE]["robe"] == "verte" and keeper.turtle.moment().way == 40.5 and not keeper.turtle.is_awake(), "la même tortue, endormie")
	t._stop_server_only()
	# Un bloc pris, ou posé à côté : elle n'a pas bougé, ni ce qui est écrit d'elle.
	var written := JSON.stringify(_written())
	keeper = (_start() as GameServer).great_keeper
	t.check(keeper.turtle != null and keeper.turtle.moment().place.origin == at, "rouvert : elle y est encore")
	t._stop_server_only()
	t.check(JSON.stringify(_written()) == written, "au caractère près")
	t._cleanup_test_world()


func _test_new_world() -> void:
	var server := _start()
	var keeper := server.great_keeper
	t.check(await _found(keeper) and keeper.turtle != null, "un monde neuf : elle a sa place")
	_stub(server)
	var at := keeper.turtle.moment().place.origin
	var shape := server.world.shape
	var ring := GreatSites.loop(shape, GreatKeeper.is_free.bind(keeper._kept_rects(), server.world.edits))
	t.check(Vector2(at.x, at.z) == ring[GreatSites.mooring(shape, server.spawn_point, ring, true)], "du côté que la seed tire (%s de l'île)" % GreatSites.side_of(Vector2(at.x, at.z)))
	var entry: Dictionary = keeper.saved[GreatBeasts.TURTLE]
	t.check(entry.has_all(["mooring", "yaw", "met", "along", "way"]) and entry["met"] == false, "écrite tout entière (%s)" % entry)
	t.check(absf(angle_difference(keeper.turtle.moment().place.basis.get_euler().y, entry["yaw"])) < 0.0001, "tournée comme c'est écrit")
	# Un totem : ni sur elle ni autour ; ce qu'on en dit change quand elle a la tête dehors.
	var p := _player()
	var reach := WS.GREAT_TURTLE_ROOM + WS.BASE_ZONE_HALF
	var cell := Vector3i(at.floor())
	var away := Vector3i(1 if at.x < WS.WORLD_SIZE / 2.0 else -1, 0, 0)
	t.check(server.bases.creation_refusal(p, cell + away * reach) == TurtleRules.NEAR + TurtleRules.TOTEM_MORE, "un totem trop près : « %s »" % (TurtleRules.NEAR + TurtleRules.TOTEM_MORE))
	t.check(server.bases.creation_refusal(p, cell + away * (reach + 1)) == "", "un bloc plus loin : permis")
	var avoids := keeper.giant_avoids()
	t.check(server.bases.kept.has(GreatBeasts.TURTLE) and server.bases.kept.has(GreatBeasts.DRAGON), "chacun ses colonnes")
	server.bases.kept.erase(GreatBeasts.TURTLE)
	t.check(keeper.giant_avoids() == avoids, "le géant n'en sait rien : les mêmes nuits")
	keeper.turtle.way.then(keeper.clock, 0, 1, 0)
	keeper.clock += 20.0
	keeper.turtle.tick(WS.GREAT_CHECK)
	t.check(server.bases.creation_refusal(p, cell + away * reach) == TurtleRules.NEAR_AWAKE, "éveillée : « %s »" % TurtleRules.NEAR_AWAKE)
	# Quitté à la nage là où elle est maintenant : à l'eau, contre elle. Sur son dos, il y tient.
	var her := keeper.turtle.moment().place
	p.position = her * Vector3(2, -0.8, 1)
	keeper.unstick(p)
	t.check(not GreatShape.holds(GreatShape.TURTLE, her.affine_inverse() * p.position), "pris en elle : à côté")
	var top := her.origin.y + GreatShape.top(GreatShape.TURTLE, 0.0, 1.0)
	var under := her * Vector3(0, 0, 1)
	var points := [Vector2(under.x, under.z)]
	t.check(absf(keeper.back_under(points, top + 0.1, 1.0) - top) < 0.001 and keeper.back_under(points, top + 2.0, 1.0) == -INF, "son dos porte, pour qui y tombe")
	_stop(server)
	t._cleanup_test_world()


func _test_hint() -> void:
	var middle := WS.WORLD_SIZE * 0.5
	var phrases := {}
	for i in 8:
		var way := Vector2.UP.rotated(TAU * i / 8.0)
		var side := GreatSites.side_of(Vector2(middle, middle) + way * 900.0)
		t.check(side == Passages.WAYS[i], "%s : %s" % [way.snapped(Vector2.ONE * 0.1), side])
		phrases[CarnetContent.turtle_line(CarnetContent.FIELD_HINT, side)] = true
	t.check(phrases.size() == 8 and phrases.keys()[2] == "On raconte qu'un îlot et trois plus petits manquent sur la carte, à l'est de l'île.", "huit côtés, huit phrases : « %s »" % phrases.keys()[2])
	var server := await _her_server()
	var p := _someone(server, 20, _swim(400.0))
	var said := CarnetContent.turtle_line(CarnetContent.FIELD_HINT, "au nord-ouest")
	p.raft_id = 1
	_live(server, 1.0)
	t.check(_told(server, 20).is_empty(), "sans le large à son carnet : rien")
	server.journal_keeper.note(p, Journal.CONTREES, Journal.REGION_OPEN_SEA)
	p.raft_id = 0
	_live(server, 1.0)
	t.check(_told(server, 20).is_empty(), "à terre, ou à la nage : rien")
	p.raft_id = 1
	_live(server, 1.0)
	t.check(_told(server, 20) == [said] and p.great.get("islet") == true, "sur son radeau : « %s »" % said)
	server.great_keeper._said.clear()
	_live(server, 1.0)
	t.check(_told(server, 20).size() == 1, "une fois pour toutes, gardé avec lui")
	var knows := _someone(server, 21, _swim(400.0))
	knows.raft_id = 1
	server.journal_keeper.note(knows, Journal.CONTREES, Journal.REGION_OPEN_SEA)
	server.journal_keeper.note(knows, Journal.GRANDES, GreatBeasts.TURTLE)
	_live(server, 1.0)
	t.check(_told(server, 21).is_empty(), "qui la connaît n'en entend pas parler")
	_close(server)
	t._cleanup_test_world()


func _test_in_journal() -> void:
	var tab := JournalPanel.TAB_CATEGORIES.find(Journal.GRANDES)
	var asleep := {"side": "à l'est", "asleep": true}
	var pages := func(j: Journal, news: Dictionary) -> Array: return JournalPanel.page_entries(tab, j, false, null, null, news).map(func(e: Dictionary) -> String: return e["key"])
	var j := Journal.new()
	t.check(pages.call(j, asleep) == [], "à terre depuis toujours : pas d'onglet")
	for how: Array in [[Journal.CONTREES, Journal.REGION_OPEN_SEA], [Journal.SAVOIR_FAIRE, Journal.TAKE_HELM]]:
		j = Journal.new()
		j.note(how[0], how[1], {Journal.ENTRY_DAY: 1})
		t.check(pages.call(j, asleep) == [GreatBeasts.TURTLE] and pages.call(j, {}) == [], "%s : sa ligne seule ; sans elle, rien" % how[1])
	var e: Dictionary = JournalPanel.page_entries(tab, j, false, null, null, asleep)[0]
	t.check(not e["noted"] and JournalPanel.entry_hint(e) == "On raconte qu'un îlot et trois plus petits manquent sur la carte, à l'est de l'île.", "au crayon : « %s »" % JournalPanel.entry_hint(e))
	j.note(Journal.GRANDES, GreatBeasts.TURTLE, {Journal.ENTRY_DAY: 2})
	t.check(pages.call(j, {})[0] == GreatBeasts.TURTLE, "notée, sa page reste, même sans elle")
	# À l'écran : l'onglet, puis où elle est.
	var news := [{}]
	var panel := JournalPanel.new()
	t.root.add_child(panel)
	panel.turtle = func() -> Dictionary: return news[0]
	panel.journal = Journal.new()
	panel.journal.note(Journal.CONTREES, Journal.REGION_OPEN_SEA, {Journal.ENTRY_DAY: 1})
	t.check(not panel.is_tab_shown(JournalPanel.Tab.GREAT), "sans elle, pas d'onglet")
	news[0] = asleep
	t.check(panel.is_tab_shown(JournalPanel.Tab.GREAT), "avec elle, l'onglet")
	panel.journal = j
	panel.tab = JournalPanel.Tab.GREAT
	for case: Array in [[asleep, "Elle dort à l'est de l'île."], [{"side": "au sud", "asleep": false}, "Elle nage au sud de l'île."], [{}, ""]]:
		news[0] = case[0]
		panel.refresh(false)
		var lines := panel._detail.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return not l.is_queued_for_deletion() and l.text.begins_with("Elle ")).map(func(l: Label) -> String: return l.text)
		t.check(lines == ([case[1]] if case[1] != "" else []), "sur sa page : %s" % [lines])
	panel.free()
