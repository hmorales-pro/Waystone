extends RefCounted
## Tests du sommeil qui fait passer la nuit (core/night_rest.gd, server/night_keeper.gd,
## SkyController.pass_night), appelés par tests/run_tests.gd dont ils emploient les outils
## (`t`), avec la mer d'essai de tests/raft_build_tests.gd (`b`). --only=dormir.

const BED := Vector3i(0, 1, 0)
const OTHER_BED := Vector3i(2, 1, 0)
const EVENING := 3.9 # quatrième jour, 21 h 36
const MORNING := 4.0 + WS.WAKE_PHASE
const STEP := 0.1

var t: Object
var b: Object


func _init(tests: Object) -> void:
	t = tests
	b = load("res://tests/raft_build_tests.gd").new(tests)


func run() -> void:
	t._test("dormir : la règle, seul et à plusieurs", _test_rule)
	t._test("dormir : ce qui se dit", _test_lines)
	t._test("dormir seul : le matin, une fois ; de jour, rien", _test_alone)
	t._test("dormir : il faut un vrai lit, et y être", _test_real_bed)
	t._test("dormir à deux : ensemble, ou pas du tout", _test_together)
	t._test("dormir : un départ, une arrivée, l'hôte", _test_come_and_go)
	t._test("dormir : le corps en Voyage", _test_body)
	t._test("dormir : bêtes, glanage et présents du nouveau jour", _test_new_day)
	t._test("dormir : la nuit file à l'écran", _test_sky)
	t._test("ciel : du soleil à la lune, rien ne saute", _test_handover)
	await t._test_async("dormir en partie : du lit au matin", _test_play)


# --- La règle ----------------------------------------------------------------------------

## `seconds` secondes de la règle `rest`, à l'heure `at`. Combien de fois la nuit passe.
static func _wait(rest: NightRest, lying: Dictionary, at: float, seconds: float) -> int:
	var passed := 0
	for i in ceili(seconds / STEP):
		passed += int(rest.step(lying, at, STEP))
	return passed


func _test_rule() -> void:
	var dusk := DayCycle.nightfall_phase()
	t.check(NightRest.is_night(2.0 + dusk + 0.001) and NightRest.is_night(3.0) and NightRest.is_night(3.0 + WS.DAWN_PHASE - 0.001)
		and not NightRest.is_night(2.0 + dusk - 0.001) and not NightRest.is_night(3.0 + WS.DAWN_PHASE) and not NightRest.is_night(3.5), "la nuit : de sa tombée au lever du soleil")
	t.check(NightRest.morning_after(2.9) == 3.0 + WS.WAKE_PHASE and NightRest.morning_after(3.1) == 3.0 + WS.WAKE_PHASE, "avant ou après minuit, le même matin")
	t.check(WS.WAKE_PHASE > WS.DAWN_PHASE and not NightRest.is_night(MORNING) and DayCycle.daylight(MORNING) == 1.0 and DayCycle.sun_factor(MORNING) == 1.0
		and WS.WAKE_PHASE < WS.NEW_WORLD_TIME, "au réveil, la carte de l'aube est passée et il fait plein jour")
	var long := WS.SLEEP_SETTLE + 1.0
	t.check(_wait(NightRest.new(), {"tom": 1}, EVENING, WS.SLEEP_SETTLE - 2.0 * STEP) == 0 and _wait(NightRest.new(), {"tom": 1}, EVENING, long) == 1, "seul : après un instant, une fois")
	t.check(_wait(NightRest.new(), {"tom": 1}, 3.5, 60.0) == 0, "seul, de jour : jamais")
	t.check(_wait(NightRest.new(), {}, EVENING, 60.0) == 0, "personne : jamais")
	var rest := NightRest.new()
	t.check(_wait(rest, {"tom": 1, "lea": null}, EVENING, 60.0) == 0 and rest.sleeps("tom") and not rest.sleeps("lea"), "un seul debout : jamais")
	t.check(_wait(rest, {"tom": 1, "lea": 2}, EVENING, WS.SLEEP_SETTLE - 2.0 * STEP) == 0, "tous couchés : un instant pour se raviser")
	t.check(_wait(rest, {"tom": null, "lea": 2}, EVENING, STEP) == 0 and _wait(rest, {"tom": 1, "lea": 2}, EVENING, WS.SLEEP_SETTLE - 2.0 * STEP) == 0
		and _wait(rest, {"tom": 1, "lea": 2}, EVENING, 3.0 * STEP) == 1, "l'un se lève : l'instant repart de zéro")
	# Un lit, un dormeur.
	rest = NightRest.new()
	rest.step({"tom": [1, BED], "lea": null}, EVENING, STEP)
	rest.step({"tom": [1, BED], "lea": [1, BED]}, EVENING, STEP)
	t.check(rest.turned_away == {"lea": "tom"} and rest.beds == {"tom": [1, BED]}, "le premier couché garde le lit")
	t.check(_wait(rest, {"tom": [1, BED], "lea": [1, BED]}, EVENING, long) == 0 and rest.turned_away.is_empty(), "dans le lit d'un autre, on ne dort pas ; dit une fois")
	rest.step({"tom": null, "lea": [1, BED]}, EVENING, STEP)
	t.check(rest.sleeps("lea") and not rest.sleeps("tom"), "il se lève : la place est à qui attendait")


func _test_lines() -> void:
	for line: Array in [[true, [], [], true], [true, ["Léa"], [], true], [true, [], ["Léa"], true], [true, ["Léa"], ["Max", "Zoé"], true], [false, ["Tom"], [], false], [false, ["Tom"], ["Max"], false]]:
		var text := NightRest.line(line[0], line[1], line[2])
		t.check(NightRest.is_sleeper_text(text) == line[3], "dit à qui dort, ou non : « %s »" % text)
	for c: Array in [[true, [], [], NightRest.ALONE_TEXT], [true, ["Tom"], [], NightRest.ALL_TEXT],
			[true, [], ["Tom"], "Tu dors. La nuit passera quand Tom dormira aussi."],
			[true, ["Max"], ["Tom", "Léa"], "Tu dors. La nuit passera quand Tom et Léa dormiront aussi."],
			[true, [], ["Tom", "Léa", "Max"], "Tu dors. La nuit passera quand Tom et 2 autres dormiront aussi."],
			[false, ["Tom"], [], "Tom dort. La nuit passera quand tu dormiras aussi."],
			[false, ["Tom", "Léa"], ["Max"], "Tom et Léa dorment. La nuit passera quand vous dormirez tous : encore 2."]]:
		var said: String = NightRest.line(c[0], c[1], c[2])
		t.check(said == c[3], "« %s »" % said)


# --- Chez le serveur ---------------------------------------------------------------------

## Un radeau au large, deux couchettes (et une troisième au bout de la première), le soir.
func _sea(preset := WS.RULES_DEFAULT, beasts := false) -> Array:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only(preset, false, beasts)
	server.vehicles.waters = b.v.Sea.new()
	var cells := Raft.make_structure().get_blocks()
	cells[BED] = Blocks.BUNK
	cells[OTHER_BED] = Blocks.BUNK
	var r: VehicleManager.RaftData = b.v._raft(server.vehicles, 1, cells, b.v.OFFING, 0.7)
	r.owner_key = Nickname.key_of("Tom")
	r.owner_name = "Tom"
	r.driver_peer = 0
	server.world_time = EVENING
	return [server, r, t._give_stub_game(server)]


func _player(server: GameServer, peer: int, nick: String) -> ServerPlayer:
	var p: ServerPlayer = b._sailor(server, peer, nick, Vector3(0, 1, 1))
	p.arrived = true
	server.journal_keeper.player_joined(p)
	return p


## Il s'allonge en `cell`, comme son jeu le dirait : l'émote, puis où il est.
func _lie(server: GameServer, p: ServerPlayer, cell := BED) -> void:
	_go(server, p, RaftShape.lying_in(cell))
	p.last_emote_ms = -1
	server.handle_emote(p.peer_id, WS.REST_EMOTE)


## Un rapport de position, à `local` sur le radeau (sans la bride de vitesse).
func _go(server: GameServer, p: ServerPlayer, local: Vector3) -> void:
	var r := server.vehicles.get_raft(1)
	p.position = Raft.transform_at(r.position, r.yaw) * local
	server.handle_report_position(p.peer_id, p.position, 0.0, 0.0, 1, local)


func _run_server(server: GameServer, seconds: float) -> void:
	for i in ceili(seconds / STEP):
		server._physics_process(STEP)


## Les phrases que `peer` a reçues, parmi `calls` (RpcLog.take).
static func _said(calls: Array, peer: int) -> Array:
	return calls.filter(func(c: Dictionary) -> bool: return c["peer"] == peer and c["method"] == "receive_message") \
		.map(func(c: Dictionary) -> String: return c["args"][0])


## Les joueurs pour qui la nuit a passé, dans l'ordre, un par message.
static func _passed(calls: Array) -> Array:
	return calls.filter(func(c: Dictionary) -> bool: return c["method"] == "receive_night_passed").map(func(c: Dictionary) -> int: return c["peer"])


## Ce que `peer` a reçu depuis la dernière fois : [combien de nuits passées, ses phrases].
static func _heard(log: Object, peer: int) -> Array:
	var calls: Array = log.take()
	return [_passed(calls).count(peer), _said(calls, peer)]


const LONG := WS.SLEEP_SETTLE + 1.0


func _test_alone() -> void:
	var all := _sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var tom := _player(server, 5, "Tom")
	# De jour : un repos, dit une fois.
	server.world_time = 3.5
	_lie(server, tom)
	_run_server(server, 30.0)
	t.check(server.world_time < 3.6 and _heard(log, 5) == [0, [NightRest.DAY_TEXT]], "de jour, s'allonger ne fait rien passer, et le jeu le dit")
	# Encore couché à la nuit tombée : il dort.
	var dusk := 3.0 + DayCycle.nightfall_phase()
	server.world_time = dusk - 0.5 * STEP / WS.DAY_LENGTH
	var days := int(tom.journal.stat(Journal.STAT_DAYS))
	var place := r.position
	var yaw := r.yaw
	r.speed = 0.0
	_run_server(server, LONG)
	t.check(absf(server.world_time - MORNING) < 0.01 and _heard(log, 5) == [1, [NightRest.ALONE_TEXT]], "la nuit tombe sur lui : il dort, et c'est le matin (%s)" % DayCycle.clock_text(server.world_time))
	t.check(tom.journal.has(Journal.ETAPES, Journal.FIRST_NIGHT) and int(tom.journal.stat(Journal.STAT_DAYS)) == days + 1 and tom.journal.last_day == 5, "carnet : la première nuit, un jour de plus et un seul")
	t.check(r.position.distance_to(place) < 0.02 and absf(angle_difference(r.yaw, yaw)) < 0.001 and tom.emote == WS.REST_EMOTE and server.night_keeper.rest.beds.size() == 1, "le radeau n'a pas bougé, et lui est encore au lit")
	# Écrit tout de suite, sans attendre la sauvegarde automatique.
	var stored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldSave.world_dir(t.TEST_WORLD).path_join("world.json")))
	var kept: Dictionary = server.save.load_player(tom.key)
	t.check(is_equal_approx(float(stored["world_time"]), MORNING) and int(kept["journal"]["last_day"]) == 5, "le matin est sur le disque, le carnet aussi (%s)" % stored["world_time"])
	_run_server(server, 60.0)
	t.check(server.world_time < MORNING + 0.06 and _heard(log, 5) == [0, []], "resté couché : rien d'autre ne passe, rien n'est redit")
	# Après minuit : le même matin, pas le suivant.
	server.world_time = 5.1
	_run_server(server, LONG)
	t.check(absf(server.world_time - 5.0 - WS.WAKE_PHASE) < 0.01, "couché après minuit : ce matin-là")
	b._close(server)


func _test_real_bed() -> void:
	var all := _sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var tom := _player(server, 5, "Tom")
	var night := func() -> bool: return server.world_time < 3.99
	# L'émote seule, debout sur le pont, puis à terre.
	t.check(server.handle_emote(5, WS.REST_EMOTE) == "" and tom.emote == WS.REST_EMOTE, "l'émote, sur le pont")
	_run_server(server, LONG)
	t.check(night.call() and server.night_keeper.bed_of(tom) == null, "allongé sur le pont : pas un lit")
	tom.set_raft_position(0, Vector3.ZERO)
	tom.start_emote(WS.REST_EMOTE, 0)
	_run_server(server, LONG)
	t.check(night.call(), "à l'eau non plus")
	# Dans le lit, mais assis, ou sans rien dire.
	_go(server, tom, RaftShape.lying_in(BED))
	tom.last_emote_ms = -1
	server.handle_emote(5, "waystone:sit")
	_run_server(server, LONG)
	t.check(night.call(), "assis sur le lit : il ne dort pas")
	# À côté du lit.
	_lie(server, tom)
	t.check(server.night_keeper.bed_of(tom) == [1, BED], "dedans : son lit")
	tom.raft_local += Vector3(WS.BED_REACH + 0.05, 0, 0)
	t.check(server.night_keeper.bed_of(tom) == null, "à côté : non")
	# Il se lève, il agit, on lui prend son lit : la nuit garde son rythme.
	_lie(server, tom)
	_run_server(server, 1.0)
	_go(server, tom, Vector3(0, 1, 1))
	t.check(server.night_keeper.bed_of(tom) == null, "levé")
	_run_server(server, LONG)
	_lie(server, tom)
	_run_server(server, 1.0)
	server.handle_break(5, Vector3i(0, 0, 0))
	_run_server(server, LONG)
	t.check(night.call() and tom.emote == "", "il agit : il ne dort plus")
	_lie(server, tom)
	_run_server(server, 1.0)
	server._set_raft_block(r, BED, Blocks.AIR)
	_run_server(server, LONG)
	t.check(night.call() and _heard(log, 5)[0] == 0, "son lit est pris sous lui : il ne dort plus")
	# Il se relève sur son lit, sans un pas : seul son jeu peut le dire.
	server._set_raft_block(r, BED, Blocks.BUNK)
	_lie(server, tom)
	_run_server(server, 1.0)
	t.check(server.handle_emote(5, "") == "" and tom.emote == "" and server.night_keeper.bed_of(tom) == null, "levé, sans bouger")
	_run_server(server, LONG)
	t.check(night.call(), "debout sur son lit : la nuit garde son rythme")
	# Son jeu redit qu'il est couché : ni un refus, ni un message de plus aux autres.
	_lie(server, tom)
	log.take()
	t.check(server.handle_emote(5, WS.REST_EMOTE) == "" and log.take().is_empty(), "toujours couché : rien à relayer")
	b._close(server)


func _test_together() -> void:
	var all := _sea()
	var server: GameServer = all[0]
	var log: Object = all[2]
	var tom := _player(server, 5, "Tom")
	var lea := _player(server, 6, "Léa")
	var max_ := _player(server, 7, "Max")
	_lie(server, tom)
	_run_server(server, 30.0)
	var calls: Array = log.take()
	t.check(server.world_time < 3.99, "deux debout : la nuit garde son rythme")
	t.check(_said(calls, 5) == ["Tu dors. La nuit passera quand Léa et Max dormiront aussi."] and _said(calls, 6) == ["Tom dort. La nuit passera quand vous dormirez tous : encore 2."]
		and _said(calls, 7) == _said(calls, 6), "chacun le sait, une fois (%s, %s)" % [_said(calls, 5), _said(calls, 6)])
	# Il se relève et se recouche dix fois : lui seul en entend parler.
	for i in 10:
		_go(server, tom, Vector3(0, 1, 1))
		_run_server(server, STEP)
		_lie(server, tom)
		_run_server(server, STEP)
	calls = log.take()
	t.check(_said(calls, 6).is_empty() and _said(calls, 7).is_empty() and _said(calls, 5).size() == 10, "dix allers-retours : pas un mot de plus aux autres")
	var seen: Array = t.RpcLog.of(calls, "receive_player_emote").filter(func(c: Array) -> bool: return c[0] == 6).map(func(c: Array) -> String: return c[2])
	var rises := []
	for i in 10:
		rises.append_array(["", WS.REST_EMOTE])
	t.check(seen == rises, "mais ils le voient se lever et se recoucher (%d)" % seen.size())
	# Dans le même lit : non, et on le lui dit.
	_lie(server, lea)
	_run_server(server, STEP)
	calls = log.take()
	t.check(_said(calls, 6) == [NightRest.TAKEN_TEXT % "Tom"] and server.night_keeper.rest.beds.size() == 1, "deux dans un lit : la seconde ne dort pas (%s)" % [_said(calls, 6)])
	_go(server, lea, Vector3(0, 1, 1))
	_lie(server, lea, OTHER_BED)
	_run_server(server, LONG)
	calls = log.take()
	t.check(server.world_time < 3.99 and _said(calls, 7) == ["Tom et Léa dorment. La nuit passera quand tu dormiras aussi."] and _said(calls, 6) == ["Tu dors. La nuit passera quand Max dormira aussi."],
		"il ne manque que Max, et il le sait (%s)" % [_said(calls, 7)])
	server._set_raft_block(server.vehicles.get_raft(1), Vector3i(0, 1, 1), Blocks.BUNK)
	_lie(server, max_, Vector3i(0, 1, 1)) # l'autre bout du long lit
	var days := [tom, lea, max_].map(func(p: ServerPlayer) -> int: return int(p.journal.stat(Journal.STAT_DAYS)))
	_run_server(server, LONG)
	calls = log.take()
	t.check(absf(server.world_time - MORNING) < 0.01 and _said(calls, 5) == [NightRest.ALL_TEXT] and _said(calls, 7) == [NightRest.ALL_TEXT], "tous dorment : le matin (%s)" % [_said(calls, 7)])
	t.check(_passed(calls) == [5, 6, 7] and [tom, lea, max_].map(func(p: ServerPlayer) -> int: return int(p.journal.stat(Journal.STAT_DAYS)) - 1) == days, "pour chacun, une fois ; un jour de plus au carnet")
	b._close(server)


func _test_come_and_go() -> void:
	var all := _sea()
	var server: GameServer = all[0]
	var log: Object = all[2]
	var host := _player(server, WS.SERVER_PEER_ID, "Tom")
	var lea := _player(server, 6, "Léa")
	_lie(server, lea)
	_run_server(server, LONG)
	t.check(server.world_time < 3.99, "l'hôte est debout : il compte comme les autres")
	# Quelqu'un charge encore le pays : on ne l'attend pas.
	var max_ := _player(server, 7, "Max")
	max_.arrived = false
	log.take()
	_lie(server, host, OTHER_BED)
	_run_server(server, LONG)
	t.check(absf(server.world_time - MORNING) < 0.01 and _heard(log, 7)[0] == 1, "un joueur qui charge le pays ne retient pas la nuit ; il arrive au matin")
	# Arrivé (premier rapport), il compte, et on lui dit ce qu'on attend.
	server.world_time = EVENING + 1.0
	_run_server(server, 1.0)
	log.take()
	_go(server, max_, Vector3(0, 1, 1))
	t.check(max_.arrived, "son premier rapport : il est là")
	_run_server(server, LONG)
	var calls: Array = log.take()
	t.check(server.world_time < 4.99 and _said(calls, 7) == ["Tom et Léa dorment. La nuit passera quand tu dormiras aussi."]
		and _said(calls, 6) == ["Tu dors. La nuit passera quand Max dormira aussi."], "arrivé pendant l'instant : la nuit l'attend, et tous le savent (%s, %s)" % [_said(calls, 7), _said(calls, 6)])
	# Il s'en va alors que les autres dorment.
	server._remove_player(7)
	_run_server(server, LONG)
	t.check(absf(server.world_time - MORNING - 1.0) < 0.01, "le seul debout s'en va : le matin")
	# Plus personne : une partie sans joueur ne file pas.
	server.players.clear()
	server.world_time = EVENING + 2.0
	_run_server(server, LONG)
	t.check(server.world_time < 5.99, "personne : la nuit garde son rythme")
	b._close(server)


func _test_body() -> void:
	var tired := func(health: int, appetite: float) -> Body:
		var body := Body.new()
		body.health = health
		body.appetite = appetite
		return body
	var body: Body = tired.call(2, 3.4)
	t.check(body.sleep(WS.BODY_REGEN_SECONDS * 3.5) and body.health == 5 and body.appetite == 3.4, "trois crans et demi de temps : trois crans, sans avoir plus faim")
	t.check(body.sleep(WS.BODY_REGEN_SECONDS * 0.6) and body.health == 6, "le reste compte pour le suivant")
	body = tired.call(2, 0.0)
	t.check(not body.sleep(5000.0) and body.health == 2 and body.appetite == 0.0 and body.sleep(5000.0, false) and body.health == WS.BODY_HEALTH_MAX, "le ventre vide, rien ne revient, comme debout ; rien ne se perd")
	var all := _sea(WS.RULES_VOYAGE)
	var server: GameServer = all[0]
	var log: Object = all[2]
	var tom := _player(server, 5, "Tom")
	tom.body = tired.call(3, 5.0)
	_lie(server, tom)
	_run_server(server, LONG)
	var told: Array = log.take().filter(func(c: Dictionary) -> bool: return c["method"] == "receive_body")
	t.check(absf(server.world_time - MORNING) < 0.01 and tom.body.health == WS.BODY_HEALTH_MAX and tom.body.appetite > 4.98 and told[-1]["args"][0]["health"] == WS.BODY_HEALTH_MAX,
		"une nuit : les forces reviennent, l'appétit n'a pas bougé (%.3f)" % tom.body.appetite)
	# Au petit jour : une minute, deux crans, pas une nuit entière.
	server.world_time = 5.0 + WS.DAWN_PHASE - 0.01
	tom.body = tired.call(3, 5.0)
	_run_server(server, LONG)
	t.check(tom.body.health == 4 and absf(server.world_time - 5.0 - WS.WAKE_PHASE) < 0.01, "couché juste avant l'aube : ce que ce temps aurait rendu (%d)" % tom.body.health)
	b._close(server)


func _test_new_day() -> void:
	var all := _sea(WS.RULES_DEFAULT, true)
	var server: GameServer = all[0]
	var tom := _player(server, 5, "Tom")
	_run_server(server, WS.ANIMAL_WAKE_INTERVAL * 2.0)
	t.check(server.animal_keeper.enabled and server.animal_keeper._day == 4, "quatrième jour pour les bêtes")
	tom.glean = {"day": 4, "n": WS.GLEAN_DAILY_MAX}
	_lie(server, tom)
	_run_server(server, LONG + WS.ANIMAL_WAKE_INTERVAL * 2.0)
	var today := DayCycle.day_number(server.world_time)
	t.check(today == 5 and server.animal_keeper._day == 5 and Glean.count_on(tom.glean, today) == 0, "un nouveau jour : pour les bêtes et pour ce qui se glane")
	t.check(server.vehicles.wind.is_equal_approx(Wind.at(server.world.shape.world_seed, server.world_time)), "le vent est celui du matin")
	b._close(server)


# --- À l'écran ---------------------------------------------------------------------------

func _test_sky() -> void:
	for case: Array in [[EVENING, 1.0 / 60.0], [3.0 + DayCycle.nightfall_phase(), 1.0 / 20.0], [4.2, 3.0]]:
		var sky := SkyController.new()
		var dawns := []
		var said := []
		sky.dawn.connect(func(day: int) -> void: dawns.append(day))
		sky.announced.connect(func(text: String) -> void: said.append(text))
		sky.sync_time(case[0])
		sky.pass_night(MORNING)
		var delta: float = case[1]
		var steps := 0
		var widest := 0.0
		var backward := false
		while sky.is_night_passing() and steps < 5000:
			var before := sky.time
			sky._process(delta)
			widest = maxf(widest, sky.time - before)
			backward = backward or sky.time < before
			steps += 1
			if steps == 20:
				sky.sync_time(case[0] + 0.001) # une heure d'avant, arrivée après
				sky.sync_time(MORNING + steps * delta / WS.DAY_LENGTH) # et celle d'après
		var shown := steps * minf(delta, WS.NIGHT_PASS_STEP)
		t.check(absf(shown - WS.NIGHT_PASS_SECONDS) < 0.2 and not backward and widest < 0.02, "de %s, par images de %.2f s : %.1f s, jamais un saut (%.4f jour au plus)" % [DayCycle.clock_text(case[0]), delta, shown, widest])
		t.check(absf(sky.time - MORNING - steps * delta / WS.DAY_LENGTH) < 0.001 and dawns == [5] and said.is_empty() and not sky.is_night(), "au matin : la carte de l'aube une seule fois, « La nuit tombe. » jamais (%s, %s)" % [dawns, said])
		sky.free()
	# L'heure est déjà la bonne, ou n'a rien d'une nuit : comme toute heure reçue.
	var late := SkyController.new()
	late.sync_time(MORNING + 0.001)
	late.pass_night(MORNING)
	t.check(not late.is_night_passing() and late.time > MORNING, "déjà au matin : rien ne file")
	late.pass_night(9.0)
	t.check(not late.is_night_passing() and late.time == 9.0, "plusieurs jours : d'un coup")
	late.sync_time(9.9)
	late.pass_night(10.28)
	late.sync_time(12.5)
	t.check(not late.is_night_passing() and late.time == 12.5, "l'heure est changée pendant ce temps : on la suit")
	late.free()


## L'aventure peinte, de part et d'autre du jour, minute par minute (la nuit qui passe en
## montre plusieurs par image) : la lumière du sol, l'astre et ses reflets glissent.
func _test_handover() -> void:
	var sky := SkyController.new()
	sky.sun = DirectionalLight3D.new()
	sky.moon = DirectionalLight3D.new()
	sky.world_environment = WorldEnvironment.new()
	sky.world_environment.environment = Environment.new()
	sky.world_environment.environment.sky = Sky.new()
	sky.world_environment.environment.sky.sky_material = ShaderMaterial.new()
	var look: Object = load("res://client/allure/peint/allure.gd").new()
	sky.allure = look
	var minute := 1.0 / (24.0 * 60.0)
	for span: Array in [["le matin", 4.0, 8.0], ["le soir", 16.0, 20.0]]:
		var worst := {"lumière": 0.0, "astre": 0.0, "tourne": 0.0, "ombres": 0.0}
		var last := []
		var hidden := false
		for i in int((span[2] - span[1]) * 60.0):
			sky.time = 3.0 + span[1] / 24.0 + i * minute
			sky.apply()
			var lit := 0.0
			for l: DirectionalLight3D in [sky.sun, sky.moon]:
				lit += l.light_energy if l.visible else 0.0
			var shade := sky.moon.shadow_opacity if sky.moon.visible and sky.moon.shadow_enabled else 0.0
			var now := [lit, look._astre, look._soleil, shade * sky.moon.light_energy]
			hidden = hidden or now[1] == 0.0
			if not last.is_empty():
				worst["lumière"] = maxf(worst["lumière"], absf(now[0] - last[0]))
				worst["astre"] = maxf(worst["astre"], absf(now[1] - last[1]))
				worst["tourne"] = maxf(worst["tourne"], (now[2] as Vector3).angle_to(last[2]) * now[1])
				worst["ombres"] = maxf(worst["ombres"], absf(now[3] - last[3]))
			last = now
		t.check(hidden and worst["lumière"] < 0.05 and worst["astre"] < 0.1 and worst["tourne"] < 0.02 and worst["ombres"] < 0.05, "%s, d'une minute à l'autre : %s" % [span[0], worst])
	for case: Array in [["la nuit", 3.9, sky.moon, sky.sun], ["le jour", 3.4, sky.sun, sky.moon]]:
		sky.time = case[1]
		sky.apply()
		t.check(case[2].visible and not case[3].visible and look._astre == 1.0 and look._soleil.is_equal_approx(case[2].basis.z)
			and is_equal_approx(case[2].light_energy, look.heure_de(sky.time)[1]), "%s : un seul astre, tout entier" % case[0])
	for node: Node in [sky.sun, sky.moon, sky.world_environment, sky]:
		node.free()


func _test_play() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	if player == null:
		t.check(false, "partie d'essai")
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var sp := server.get_player(WS.SERVER_PEER_ID)
	var hud: Hud = game.hud
	var sky: SkyController = game.sky
	var center: Variant = b.v.open_sea(server.vehicles, 90.0)
	player.flying = true
	t._teleport(player, center + Vector3(0, 6, 0))
	await t._frames(3)
	player.summon_raft()
	await t._frames(3)
	var raft: Raft = game.rafts.values()[0]
	var r := server.vehicles.get_raft(raft.raft_id)
	var bed := Vector3i(0, 1, 1)
	server._set_raft_block(r, bed, Blocks.BUNK)
	server.handle_home_aboard(WS.SERVER_PEER_ID, r.id, bed)
	player.flying = false
	t._teleport(player, raft.global_transform * Vector3(0.0, 1.05, 0.6))
	await t._frames(20)
	t.check(sp.arrived, "il est là")
	# Quelqu'un y dort déjà : l'aide et E le disent.
	game.receive_player_joined({"id": 77, "nickname": "Léa", "appearance": {}, "emote": WS.REST_EMOTE,
		"state": [77, raft.global_transform * RaftShape.lying_in(bed), 0.0, 0.0, 0, r.id, RaftShape.lying_in(bed)]})
	await t._frames(3)
	await b._look(player, raft, Vector3(-1.0, 1.6, -0.5))
	var told := []
	player.notice_requested.connect(func(text: String) -> void: told.append(text))
	player.interact()
	t.check(hud.hint_text() == NightRest.TAKEN_TEXT % "Léa" and told == [NightRest.TAKEN_TEXT % "Léa"] and not player.is_resting(), "prise : « %s »" % hud.hint_text())
	server._set_raft_block(r, bed + Vector3i.BACK, Blocks.BUNK)
	t.check(player.free_bed([r.id, bed + Vector3i.BACK]) == [r.id, bed + Vector3i.BACK] and player.free_bed([r.id, bed]).is_empty(), "au bout d'un long lit, il reste une place")
	server._set_raft_block(r, bed + Vector3i.BACK, Blocks.AIR)
	game.receive_player_left(77)
	await t._frames(3)
	# Seul, la nuit.
	server.set_world_time(floorf(server.world_time) + 0.95)
	await t._frames(5)
	hud.clear_notifications()
	var cards: int = hud.dawn_cards_shown
	sp.last_emote_ms = -1
	player.interact()
	for i in int((WS.REST_SETTLE + 0.5) * Engine.physics_ticks_per_second):
		await t.physics_frame
	t.check(player.is_resting() and server.night_keeper.rest.sleeps(sp.key) and NightRest.ALONE_TEXT in hud.get_notification_texts(), "couché : « %s »" % [hud.get_notification_texts()])
	# Son sommeil s'est perdu en route : son jeu le redit.
	sp.clear_emote()
	await t._frames(3)
	t.check(not server.night_keeper.rest.sleeps(sp.key), "le serveur le croit debout")
	sp.last_emote_ms = -1
	player._rest_time = WS.REST_REPEAT
	await t._frames(3)
	t.check(player.is_resting() and server.night_keeper.rest.sleeps(sp.key), "couché, il le redit de temps en temps")
	var tonight := sky.time
	server.night_keeper.rest.settled = WS.SLEEP_SETTLE
	await t._frames(3)
	t.check(sky.is_night_passing() and server.world_time > tonight + 0.2 and sky.time < tonight + 0.05, "le serveur est au matin, l'écran y va (%s)" % sky.clock_text())
	while sky.is_night_passing():
		sky._process(STEP)
	await t._frames(3)
	t.check(absf(sky.time - server.world_time) < WS.TIME_SNAP and hud.dawn_cards_shown == cards + 1 and hud.dawn_card_text() == "Jour %d" % DayCycle.day_number(server.world_time), "le jour se lève, une carte (« %s »)" % hud.dawn_card_text())
	t.check(player.is_resting() and hud.hint() == [Hud._gesture(["move_forward"], Hud.BUNK_RISE)], "il est encore dans son lit")
	player.interact()
	for i in 30: # le temps d'un rapport de position
		await t.physics_frame
	t.check(not player.is_resting() and sp.emote == "" and player.raft_under() == raft,
		"il se lève quand il veut (couché : %s, pour le serveur « %s », à bord : %s)" % [player.is_resting(), sp.emote, player.raft_under() == raft])
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()
