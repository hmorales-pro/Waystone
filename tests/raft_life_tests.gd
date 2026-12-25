extends RefCounted
## Tests de la vie à bord d'un radeau (jalon 11, étape a3), appelés par
## tests/run_tests.gd dont ils emploient les outils (`t`), avec la mer et le radeau
## d'essai de tests/raft_build_tests.gd (`b`). Mêmes options : --only=radeau.

const P := Blocks.PLANKS

var t: Object
var b: Object
var v: Object


func _init(tests: Object) -> void:
	t = tests
	b = load("res://tests/raft_build_tests.gd").new(tests)
	v = b.v


func run() -> void:
	t._test("radeau habité : établi, feu et lampes de bord", _test_raft_station_light)
	t._test("radeau habité : parti à bord, on y revient", _test_raft_rejoin)
	t._test("radeau habité : un chez-soi à bord, immobile ou à 10 blocs/s", _test_raft_home)
	t._test("radeau habité : plus de l'équipage, plus de couchette", _test_raft_home_lost)
	t._test("radeau habité : un radeau immobile ne s'envoie plus", _test_raft_states_sparse)
	t._test("radeau habité : sur la carte", _test_raft_map)
	await t._test_async("radeau habité en partie : couchette, retour, lampe, caméra", _test_raft_home_play)


## Le pont d'origine, une couchette et de quoi vivre autour.
static func _cabin() -> Dictionary:
	var cells := Raft.make_structure().get_blocks().duplicate()
	cells[Vector3i(0, 1, 0)] = Blocks.BUNK
	cells[Vector3i(2, 1, 0)] = Blocks.WORKBENCH
	cells[Vector3i(2, 2, 0)] = Blocks.LANTERN
	return cells


func _test_raft_station_light() -> void:
	var house: Dictionary = v.house()
	var shape: RaftShape = RaftShape.of(house)
	var lamps := shape.lights.duplicate()
	lamps.sort()
	t.check(lamps == [Vector3i(1, 4, -1), Vector3i(4, 1, 5)] and RaftShape.original().lights.is_empty(), "lampes de la maison : la lanterne et le feu (%s)" % [lamps])
	var eye := func(cell: Vector3i) -> Vector3: return Vector3(cell) + RaftShape.OFFSET + Vector3(0.5, 0.6, 0.5)
	var far := WS.CRAFT_STATION_REACH
	t.check(Recipes.station_aboard(shape, eye.call(Vector3i(-2 + far, 1, 5)), Recipes.STATION_BENCH)
		and not Recipes.station_aboard(shape, eye.call(Vector3i(-1 + far, 1, 5)), Recipes.STATION_BENCH), "établi de bord : la même portée qu'à terre")
	t.check(Recipes.station_aboard(shape, eye.call(Vector3i(4, 1 + far, 5)), Recipes.STATION_FIRE)
		and not Recipes.station_aboard(shape, eye.call(Vector3i(4, 2 + far, 5)), Recipes.STATION_FIRE)
		and not Recipes.station_aboard(RaftShape.original(), eye.call(Vector3i(0, 1, 0)), Recipes.STATION_FIRE), "feu de bord : pareil")
	# Fabriquer à bord : où que soit le radeau, quel que soit son cap.
	var all: Array = b._sea(house)
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	r.yaw = 2.1
	var bench: Vector3 = Vector3(-2, 1, 4) + Vector3(RaftShape.OFFSET.x + 0.5, 0, RaftShape.OFFSET.z + 0.5)
	var tom: ServerPlayer = b._sailor(server, 5, "Tom", bench)
	tom.inventory.add(Blocks.LEAVES, 2)
	t.check(server.handle_craft(5, "bunk", 1) == "" and tom.inventory.has(Blocks.BUNK), "une couchette, fabriquée à l'établi de bord")
	tom.position += Vector3(8, 0, 0) # sa position dans le monde est en retard sur le radeau
	tom.inventory.add(Blocks.LEAVES, 2)
	t.check(server.handle_craft(5, "bunk", 1) == "", "le retard ne compte pas : c'est sa place à bord qui compte")
	var away: ServerPlayer = b._sailor(server, 6, "Léa", bench)
	away.set_raft_position(0, Vector3.ZERO)
	away.position += Vector3(0, 0, 25)
	away.inventory.add(Blocks.LEAVES, 2)
	t.check(server.handle_craft(6, "bunk", 1) != "", "à 25 blocs du radeau : pas d'établi")
	# Le coin du feu.
	t.check(server._rests_by_fire(tom, 1.0) == (WS.BODY_REST_REACH >= 6), "à six blocs du feu de bord : la portée du repos à terre")
	var warm: ServerPlayer = b._sailor(server, 7, "Max", Vector3(3, 1, 5) + Vector3(RaftShape.OFFSET.x + 0.5, 0, RaftShape.OFFSET.z + 0.5))
	t.check(server._rests_by_fire(warm, 1.0) and not server._rests_by_fire(away, 1.0), "à côté du feu oui, au loin non")
	b._close(server)


## Place à bord dans le fichier d'un joueur : ce qui se lit, et ce qui se laisse.
func _test_raft_rejoin() -> void:
	var good := {"kind": VehicleSave.KIND_RAFT, "owner": "tom", "local": [0.5, 1, -0.25]}
	t.check(ServerPlayer.aboard_of(good) == {"owner": "tom", "local": Vector3(0.5, 1, -0.25)}, "place à bord relue")
	for change: Array in [["kind", "waystone:balloon"], ["owner", 3], ["local", [1, 2]], ["local", [1, NAN, 2]], ["local", ["a", 1, 2]], ["local", null]]:
		var bad := good.duplicate()
		bad[change[0]] = change[1]
		t.check(ServerPlayer.aboard_of(bad).is_empty(), "illisible, donc à terre : %s" % [change])
	t.check(ServerPlayer.aboard_of(null).is_empty() and ServerPlayer.aboard_of("à bord").is_empty(), "rien : à terre")
	# Léa quitte à bord du radeau de Tom ; il s'en va ; elle revient.
	var all: Array = b._sea(_cabin())
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var local := Vector3(-0.9, 1.0, 1.1)
	var lea: ServerPlayer = b._sailor(server, 6, "Léa", local)
	lea.set_raft_position(1, local, r.owner_key)
	server._remove_player(6)
	var file := server.save.load_player(lea.key)
	t.check(file["aboard"]["owner"] == r.owner_key and file["aboard"]["kind"] == "waystone:raft" and not file.has("home_aboard"), "son fichier dit à bord de quel radeau (%s)" % [file.get("aboard")])
	r.position += Vector3(40, 0, -25)
	r.yaw = 1.3
	var back := server.new_player(8, "", "Léa", {})
	server.players[8] = back
	var there := Raft.transform_at(r.position, r.yaw)
	t.check(back.raft_id == 1 and back.raft_local.is_equal_approx(local) and back.position.is_equal_approx(there * local), "de retour à bord, à sa place, où que soit le radeau")
	var info := server.world_info_for(back, [])
	t.check(info["aboard"] == [1, back.raft_local] and info["home_raft"] == 0, "et son jeu l'apprend en arrivant (%s)" % [info["aboard"]])
	# Le radeau avance pendant que son pays se charge : elle avance avec lui.
	r.position += Vector3(30, 0, 0)
	server._carry_waiting()
	t.check(back.waits_aboard and back.position.is_equal_approx(Raft.transform_at(r.position, r.yaw) * local), "elle le suit avant même d'avoir ouvert les yeux")
	server.handle_report_position(8, Raft.transform_at(r.position, r.yaw) * local, 0.0, 0.0, 1, local)
	t.check(not back.waits_aboard and back.raft_id == 1, "puis ses rapports comptent")
	server._remove_player(8)
	# Quelqu'un a bâti à sa place : au plus près.
	server._set_raft_block(r, Vector3i(0, 1, 2), P)
	back = server.new_player(9, "", "Léa", {})
	t.check(back.raft_id == 1 and r.shape.has_room(back.raft_local) and back.raft_local.distance_to(local) < 2.5, "place prise : tout près (%s)" % back.raft_local)
	# Le radeau n'est plus là (rafts.json et vehicles.json perdus) : sa position fait foi.
	server.vehicles.rafts.erase(1)
	back = server.new_player(10, "", "Léa", {})
	t.check(back.raft_id == 0 and not back.waits_aboard and back.position.is_equal_approx(Vector3(file["position"][0], file["position"][1], file["position"][2])) == false
		and back.position.is_finite(), "plus de radeau : là où elle était dans le monde")
	server.players.clear()
	b._close(server)


## Tom dort chez lui, à bord.
func _test_raft_home() -> void:
	var all: Array = b._sea(_cabin())
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var tom: ServerPlayer = b._sailor(server, 5, "Tom", Vector3(0.0, 1.0, 1.0))
	log.take()
	t.check(server.handle_home_aboard(5, 1, Vector3i(2, 1, 0)) == "il faut une couchette" and server.handle_home_aboard(5, 9, Vector3i(0, 1, 0)) == "radeau inconnu"
		and server.handle_home_aboard(99, 1, Vector3i(0, 1, 0)) == "joueur inconnu", "un établi n'est pas un lit")
	t.check(tom.home_aboard == "", "rien n'a changé")
	log.take()
	t.check(server.handle_home_aboard(5, 1, Vector3i(0, 1, 0)) == "" and tom.home_aboard == r.owner_key and tom.home_bed == Vector3i(0, 1, 0), "chez-soi à bord")
	var said: Array[Dictionary] = log.take()
	t.check(t.RpcLog.of(said, "receive_home") == [[5, 0, 1, Vector3i(0, 1, 0)]] and t.RpcLog.of(said, "receive_message") == [[5, GameServer.HOME_ABOARD_OWN]], "dit, et envoyé à son jeu")
	t.check(ServerPlayer.KNOWN_KEYS.has("home_aboard") and tom.to_dict()["home_aboard"]["owner"] == r.owner_key, "gardé dans son fichier")
	var bed := Vector3(RaftShape.OFFSET.x + 0.5, 1, RaftShape.OFFSET.z + 0.5)
	for speed: float in [0.0, 10.0]:
		# Parti à terre, il rentre.
		tom.set_raft_position(0, Vector3.ZERO)
		tom.position = r.position + Vector3(-300, 30, 80)
		tom.start_tracking(Time.get_ticks_msec())
		log.take()
		t.check(server.handle_go_home(5) == "", "H, radeau à %d blocs/s" % speed)
		var sent: Array = t.RpcLog.of(log.take(), "receive_teleport")
		t.check(sent.size() == 1 and sent[0][2] == 1 and (sent[0][3] as Vector3).distance_to(bed) < 1.6 and r.shape.has_room(sent[0][3]), "à côté de sa couchette (%s)" % [sent])
		var local: Vector3 = sent[0][3]
		t.check(tom.raft_id == 1 and tom.position.is_equal_approx(Raft.transform_at(r.position, r.yaw) * local), "le serveur l'y sait")
		# Un vieux rapport arrive, puis le radeau file pendant que son pays se charge.
		server.handle_report_position(5, r.position + Vector3(-300, 30, 80), 0.0, 0.0, 0, Vector3.ZERO)
		t.check(tom.waits_aboard and tom.raft_id == 1, "un rapport d'avant ne l'en sort pas")
		r.position += Raft.forward_of(r.yaw) * speed * 6.0
		server._carry_waiting()
		server.handle_report_position(5, Raft.transform_at(r.position, r.yaw) * local, 0.0, 0.0, 1, local)
		t.check(not tom.waits_aboard and tom.raft_id == 1 and tom.position.distance_to(Raft.transform_at(r.position, r.yaw) * local) < 0.01,
			"il ouvre les yeux à bord, %d blocs plus loin" % (speed * 6.0))
	# Un totem ou un autre radeau : le dernier choisi compte, seul.
	var base := server.bases.create(tom, Vector3i(700, 70, 700))
	tom.set_raft_position(0, Vector3.ZERO)
	tom.position = Vector3(700, 71, 700)
	t.check(server.handle_set_home(5, base.id) == "" and tom.home_aboard == "" and tom.home_base == base.id, "une base choisie ensuite : chez-soi à terre")
	b._close(server)


func _test_raft_home_lost() -> void:
	var all: Array = b._sea(_cabin())
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var tom: ServerPlayer = b._sailor(server, 5, "Tom", Vector3(0.0, 1.0, 1.0))
	var lea: ServerPlayer = b._sailor(server, 6, "Léa", Vector3(0.5, 1.0, 1.0))
	log.take()
	t.check("y font leur chez-soi" in server.handle_home_aboard(6, 1, Vector3i(0, 1, 0)) and lea.home_aboard == "", "une visiteuse n'y fait pas son chez-soi")
	# Invitée dans une base de Tom, elle est de l'équipage.
	var base := BaseManager.BaseData.new()
	base.id = 4
	base.owner_key = tom.key
	base.owner_name = "Tom"
	base.name = "Les Saules"
	base.totem = Vector3i(700, 70, 700)
	base.guests = {lea.key: "Léa"}
	server.bases.bases[4] = base
	t.check(server.bases.is_crew(r.owner_key, lea.key) and server.handle_home_aboard(6, 1, Vector3i(0, 1, 0)) == "" and lea.home_aboard == r.owner_key, "invitée : elle peut")
	t.check(t.RpcLog.of(log.take(), "receive_message").back() == [6, GameServer.HOME_ABOARD % "Tom"], "« du radeau de Tom »")
	# Tom lui retire l'invitation.
	t.check(server.handle_base_guest(5, 4, "Léa", false) == "" and lea.home_aboard == "", "plus invitée : plus chez elle à bord")
	t.check(t.RpcLog.of(log.take(), "receive_home").back() == [6, 0, 0, Vector3i.ZERO], "et son jeu le sait")
	# La couchette de Tom a été reprise : retour à terre, et l'on dit pourquoi.
	server.handle_home_aboard(5, 1, Vector3i(0, 1, 0))
	server._set_home(tom, 4, tom.home_aboard, tom.home_bed)
	server._set_raft_block(r, Vector3i(0, 1, 0), Blocks.AIR)
	log.take()
	t.check(server.handle_go_home(5) == "" and tom.raft_id == 0 and tom.position.distance_to(Vector3(base.totem)) < 8.0, "sans couchette : à sa base (%s)" % tom.position)
	t.check(t.RpcLog.of(log.take(), "receive_message") == [[5, GameServer.HOME_ABOARD_LOST]], "et l'on dit pourquoi")
	t.check(tom.home_aboard == r.owner_key, "une couchette reposée le ramènera à bord")
	server._set_raft_block(r, Vector3i(0, 1, 0), Blocks.BUNK)
	server.handle_go_home(5)
	t.check(tom.raft_id == 1, "reposée : de nouveau à bord")
	# Sans base : le point d'arrivée.
	server._set_raft_block(r, Vector3i(0, 1, 0), Blocks.AIR)
	server.bases.bases.erase(4)
	server.handle_go_home(5)
	t.check(tom.raft_id == 0 and tom.position == server.spawn_point, "ni couchette ni base : le point d'arrivée")
	# Évanoui (Voyage) : le même chemin.
	server._set_raft_block(r, Vector3i(0, 1, 0), Blocks.BUNK)
	tom.body = Body.new()
	log.take()
	server._faint(tom)
	var fainted: Array = t.RpcLog.of(log.take(), "receive_fainted")
	t.check(fainted.size() == 1 and fainted[0][4] == 1 and fainted[0][5] == tom.raft_local and tom.raft_id == 1, "évanoui : il se réveille à bord (%s)" % [fainted])
	# Le fichier d'un joueur dont l'invitation a disparu pendant son absence.
	lea.home_aboard = r.owner_key
	server.save.store_player(lea.key, lea.to_dict())
	server.players.erase(6)
	t.check(server.new_player(9, "", "Léa", {}).home_aboard == "", "plus de l'équipage au retour : oublié")
	b._close(server)


func _test_raft_states_sparse() -> void:
	var all: Array = b._sea()
	var server: GameServer = all[0]
	var vm := server.vehicles
	var r: VehicleManager.RaftData = all[1]
	var other: VehicleManager.RaftData = v._raft(vm, 2, {}, v.OFFING + Vector3(40, 0, 0))
	other.driver_peer = 0
	var now := 1000000
	var step := int(1000.0 / WS.PLAYER_SYNC_RATE)
	t.check(vm.states_to_send(now).size() == 2, "d'abord, les deux")
	var sent := 0
	var quiet := 0
	for i in 40: # quatre secondes sans bouger
		now += step
		sent += vm.states_to_send(now).size()
		quiet += int(vm.states_to_send(now).is_empty())
	t.check(sent <= 2 * WS.VEHICLE_LAST_STATE_SENT and quiet >= 36, "immobiles : l'état répété %d fois au plus, puis plus rien (%d envois)" % [WS.VEHICLE_LAST_STATE_SENT, sent])
	# L'un part : lui seul.
	r.driver_peer = 5
	var ids := {}
	for i in 12:
		now += step
		vm.set_input(5, 1.0, 0.0, now)
		for k in 6:
			vm.step(1.0 / 60.0, now)
		for s: Array in vm.states_to_send(now):
			ids[s[0]] = int(ids.get(s[0], 0)) + 1
	t.check(ids.get(1, 0) == 12 and int(ids.get(2, 0)) <= 1, "un seul navigue : un seul s'envoie, à chaque fois (%s)" % ids)
	# Il s'arrête : son dernier état part plusieurs fois.
	r.speed = 0.0
	vm.set_input(5, 0.0, 0.0, now)
	sent = 0
	var last := []
	for i in 8:
		now += step
		for s: Array in vm.states_to_send(now):
			if s[0] == 1:
				sent += 1
				last = s
	t.check(sent == WS.VEHICLE_LAST_STATE_SENT and last == r.state(), "arrêté : le dernier état, %d fois (%d)" % [WS.VEHICLE_LAST_STATE_SENT, sent])
	# De temps en temps, tous : un paquet perdu ne laisse pas un radeau de travers.
	now += int(WS.VEHICLE_IDLE_RESEND * 1000.0)
	t.check(vm.states_to_send(now).size() == 2 and vm.states_to_send(now + step).is_empty(), "un rappel de tous, toutes les %d s" % WS.VEHICLE_IDLE_RESEND)
	b._close(server)


func _test_raft_map() -> void:
	var make := func(id: int, owner: String, at: Vector3, yaw: float) -> Raft:
		var raft := Raft.new()
		raft.setup(id, owner)
		raft.position = at
		raft.rotation.y = yaw
		return raft
	var mine: Raft = make.call(1, "Tom", Vector3(900, 64, 200), 0.7)
	var near: Raft = make.call(2, "Léa", Vector3(100 + WS.MAP_RAFT_DISTANCE - 1, 64, 100), 0.0)
	var far: Raft = make.call(3, "Max", Vector3(100 + WS.MAP_RAFT_DISTANCE + 1, 64, 100), 0.0)
	var own := func(raft: Raft) -> bool: return raft.owner_name == "Tom"
	var layer := MapView.raft_layer([mine, near, far], Vector3(100, 70, 100), own)
	t.check(layer.map(func(e: Dictionary) -> int: return e["id"]) == [2, 1] and layer[1]["kind"] == MapView.LAYER_RAFT and layer[0]["kind"] == MapView.LAYER_RAFT_OTHER,
		"le sien où qu'il soit, celui d'un autre à portée de vue seulement")
	t.check(is_equal_approx(layer[1]["yaw"], 0.7) and layer[1]["x"] == 900.0 and layer[1]["z"] == 200.0, "à sa place, à son cap")
	t.check(MapView.legend_entries(false, layer).size() == 7 and MapView.legend_entries(false, layer.slice(1)).size() == 6 and MapView.legend_entries().size() == 5,
		"la légende n'explique que ce qui se voit")
	var view := MapView.new()
	view.size = Vector2(1280, 720)
	var page := view.map_rect()
	var whole := view.legend_rect(UiStyle.bold(), page, MapView.legend_entries(true, layer))
	t.check(not whole.intersects(page) and whole.end.x <= view.size.x and whole.end.y <= page.end.y, "pierres et radeaux compris, elle tient dans la marge (%s)" % whole)
	view.free()
	# La proue montre le cap, comme la flèche du joueur et comme le radeau avance.
	for yaw: float in [0.0, 0.7, -2.4]:
		var bow := WaystoneMarks.hull_points(Vector2(50, 50), 10.0, yaw)[0] - Vector2(50, 50)
		var ahead := Raft.forward_of(yaw)
		t.check(bow.is_equal_approx(Vector2(ahead.x, ahead.z) * 10.0), "proue vers l'avant, cap %.1f (%s)" % [yaw, bow])
	for raft: Raft in [mine, near, far]:
		raft.free()


## Vraie partie : on bâtit sa cabine, on s'y fait un chez-soi, on y revient.
func _test_raft_home_play() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	if player == null:
		t.check(false, "partie d'essai")
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var me := WS.SERVER_PEER_ID
	var sp := server.get_player(me)
	var center: Variant = v.open_sea(server.vehicles, 90.0)
	t._teleport(player, center + Vector3(0, 1, 0))
	player.flying = true
	server.handle_summon_raft(me, center, 0.0)
	var raft: Raft = game.rafts.values()[0]
	var r := server.vehicles.get_raft(raft.raft_id)
	for x in 3:
		for y in [1, 2]:
			server._set_raft_block(r, Vector3i(x, y, 0), P)
	server._set_raft_block(r, Vector3i(0, 1, 1), Blocks.BUNK)
	server._set_raft_block(r, Vector3i(2, 1, 1), Blocks.WORKBENCH)
	server._set_raft_block(r, Vector3i(2, 2, 1), Blocks.LANTERN)
	player.flying = false
	t._teleport(player, raft.global_transform * Vector3(0.0, 1.05, 0.6))
	await t._frames(20)
	t.check(player.is_near_craft_station(Recipes.STATION_BENCH) and not player.is_near_craft_station(Recipes.STATION_FIRE), "son établi est à portée, à bord")
	# La couchette sous le viseur : elle se dit, et E en fait son chez-soi.
	await b._look(player, raft, Vector3(-1.0, 1.7, -0.5))
	var hud: Hud = game.hud
	t.check(not player.aimed_bed().is_empty() and hud.hint() == [Hud._gesture(["interact"], Hud.BUNK_CHOOSE)], "couchette visée : « %s »" % hud.hint_text())
	player.interact()
	await t._frames(3)
	t.check(game.home_raft == raft.raft_id and sp.home_aboard == r.owner_key and player.driving_raft == null and hud.hint() == [Hud._gesture(["interact"], Hud.BUNK_REST), Hud._gesture(["go_home"], Hud.BUNK_HOME)],
		"E : chez-soi à bord, sans prendre la barre (« %s »)" % hud.hint_text())
	# La lanterne de bord éclaire, et suit le radeau.
	server.set_world_time(floorf(server.world_time) + 0.95)
	await t._frames(4)
	var lamps: BlockLights = game.block_lights
	var aboard := lamps.lit_sources().filter(func(s: BlockLights.Source) -> bool: return s.raft == raft)
	t.check(aboard.size() == 1 and aboard[0].id == Blocks.LANTERN and lamps.get_visible_count() >= 1, "la lanterne de bord éclaire la nuit")
	var off: Vector3 = lamps._lights[lamps.lit_sources().find(aboard[0])].position - raft.global_position
	# Un feu : l'allure pose sa lumière un peu plus haut que lui, mais la lueur reste sur les flammes.
	server._set_raft_block(r, Vector3i(2, 1, 3), Blocks.CAMPFIRE)
	await t._frames(4)
	var fire := lamps.lit_sources().filter(func(s: BlockLights.Source) -> bool: return s.id == Blocks.CAMPFIRE and s.raft == raft)
	t.check(fire.size() == 1 and lamps._halos.size() == lamps._lights.size(), "le feu de bord éclaire aussi (%d halos, qualité %s)" % [lamps._halos.size(), VisualSettings.quality()])
	if fire.size() == 1 and not lamps._halos.is_empty():
		var i := lamps.lit_sources().find(fire[0])
		var flames: Vector3 = fire[0].place(Vector3(0.5, 0.0, 0.5))
		var glow := lamps._halos[i].global_position - flames
		t.check(absf(glow.x) < 0.05 and absf(glow.z) < 0.05 and glow.y > 0.4 and glow.y < 0.9, "sa lueur est sur ses flammes (%s)" % glow)
	server._set_raft_block(r, Vector3i(2, 1, 3), Blocks.AIR)
	await t._frames(4)
	# Caméra : la cloison derrière soi la retient.
	t.check(player.camera_rig._ray_distance(raft.global_transform * Vector3(0.0, 2.2, 0.5), raft.global_transform.basis * Vector3.FORWARD, 5.0) < 2.1
		and player.camera_rig._ray_distance(raft.global_transform * Vector3(0.0, 2.2, 0.5), raft.global_transform.basis * Vector3.BACK, 5.0) == INF,
		"la caméra s'arrête à une cloison de bord")
	# Loin à terre ; le radeau part à 10 blocs/s ; H.
	player.flying = true
	t._teleport(player, center + Vector3(-60, 20, 60))
	r.driver_peer = 0
	await t._frames(10)
	var before: int = game.teleports_received
	r.max_speed = 10.0
	r.speed = 10.0
	r.driver_peer = 4242
	player.flying = false
	player.go_home()
	var waited := 0
	while waited < 900 and (player.waiting_for_terrain or waited < 60):
		r.throttle = 1.0
		r.last_input_ms = Time.get_ticks_msec()
		await t.physics_frame
		waited += 1
	var local := raft.global_transform.affine_inverse() * player.global_position
	t.check(game.teleports_received == before + 1 and player.raft_under() == raft and r.speed > 9.0 and r.shape.stands(local), "H : à bord, même s'il file (%s, vitesse %.1f)" % [local, r.speed])
	var worst := 0.0
	for i in 60:
		r.throttle = 1.0
		r.last_input_ms = Time.get_ticks_msec()
		await t.physics_frame
		worst = maxf(worst, (raft.global_transform.affine_inverse() * player.global_position).distance_to(local))
	t.check(worst < 0.2 and sp.raft_id == raft.raft_id and not sp.waits_aboard, "il y reste, et le serveur l'y sait (écart %.2f)" % worst)
	aboard = lamps.lit_sources().filter(func(s: BlockLights.Source) -> bool: return s.raft == raft)
	t.check(aboard.size() == 1 and (lamps._lights[lamps.lit_sources().find(aboard[0])].position - raft.global_position).distance_to(off) < 0.4, "la lampe suit le radeau")
	# Évanoui : le texte dit où.
	r.throttle = 0.0
	r.speed = 0.0
	r.driver_peer = 0
	game.receive_fainted(raft.global_transform * local, "", Vector3(5, 70, 5), raft.raft_id, local)
	await t._frames(4)
	t.check(hud.faint_card().size() == 2 and hud.faint_card()[1] == game.FAINT_TEXT_ABOARD, "réveil : %s" % [hud.faint_card()])
	hud.map_view.faint_mark = null
	var layer := MapView.raft_layer(game.rafts.values(), player.global_position, player.owns)
	t.check(layer.size() == 1 and layer[0]["kind"] == MapView.LAYER_RAFT and hud.map_view.home_raft_getter.call() == raft.raft_id and hud._home_base() == 0, "sur la carte, le sien, où l'on se réveille")
	# Quitter à bord, rouvrir : on y est encore.
	await t._frames(20)
	t._stop_game()
	await t.process_frame
	player = await t._start_game()
	game = t._game
	raft = game.rafts.values()[0]
	await t._frames(30)
	t.check(player.raft_under() == raft and game.home_raft == raft.raft_id and (raft.global_transform.affine_inverse() * player.global_position).distance_to(local) < 0.5,
		"rouvert : à bord, à sa place (%s)" % [raft.global_transform.affine_inverse() * player.global_position])
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()
