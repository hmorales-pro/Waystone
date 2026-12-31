extends "res://tests/great_tests.gd"
## Tests de ce que l'on vit sur le dos de la tortue-île (docs/plan_creatures.md §9, étape G6) :
## être porté, sauter, se hisser, tomber, y revenir. "--only=tortue-île". Des chiffres, plus
## longtemps et de plus de côtés : tools/creatures/essais/dos_tortue.gd (les mêmes mesures).

const Dos := preload("res://tools/creatures/essais/dos_tortue.gd")
const Build := preload("res://tests/raft_build_tests.gd")
const DT := 1.0 / 60.0
const ENTRY := {"mooring": [300, 310], "met": false, "along": 0.0, "way": 1}
const BOOTS := "waystone:walking_boots"
const BACK := Vector3(3.0, 1.95, -3.0) # sur sa carapace, loin de l'arbre


func run() -> void:
	t._test("tortue-île : sur son dos, un numéro à elle", _test_number)
	t._test("tortue-île : qui la quitte la retrouve", _test_come_back)
	t._test("tortue-île : son dos ne coûte rien, et repose", _test_body_on_her)
	t._test("tortue-île : dans un monde neuf, son heure part avec elle", _test_first_hour)
	t._test("tortue-île : porté par elle, ni à pied, ni en radeau", _test_journal_way)
	await t._test_async("tortue-île en partie : debout, sauter, se hisser, l'arbre, l'eau, son horloge", _test_play)
	await t._test_async("tortue-île en partie, en cubes", _test_play.bind(false))
	await t._test_async("tortue-île en partie : poser près d'elle, ce qu'on en dit", _test_refusals)
	await t._test_async("tortue-île en partie : les autres sur son dos", _test_others)


## Le monde de test, elle à son mouillage. [serveur, elle, ce que le serveur envoie].
func _by_her() -> Array:
	_store(JSON.stringify({"format": 1, "clock": 300.0, "beasts": {GreatBeasts.DRAGON: {"nest": NEST, "stone": ""}, GreatBeasts.TURTLE: ENTRY}}))
	var server := _start()
	var log: Object = t._give_stub_game(server)
	await t._frames(2)
	server.set_physics_process(false)
	return [server, server.great_keeper.turtle, log]


func _close(server: GameServer) -> void:
	Build.new(t)._close(server)


func _on_her(server: GameServer, id: int, nick: String, local: Vector3) -> ServerPlayer:
	var p := ServerPlayer.new(id, nick, "")
	server.players[id] = p
	p.arrived = true
	p.position = server.great_keeper.turtle.moment().place * local
	p.start_tracking(Time.get_ticks_msec())
	return p


## Le rapport d'un joueur debout sur elle en `local`.
func _report(server: GameServer, p: ServerPlayer, local: Vector3, raft_id := WS.ABOARD_TURTLE) -> void:
	server.handle_report_position(p.peer_id, server.great_keeper.turtle.moment().place * local, 0.0, 0.0, raft_id, local)


## raft_id de qui est sur elle : jamais celui d'un radeau, ni personne à bord (0), ni -1.
func _test_number() -> void:
	var vehicles := VehicleManager.new(null)
	t.check(WS.ABOARD_TURTLE == -2 and vehicles.get_raft(WS.ABOARD_TURTLE) == null, "aucun radeau n'a ce numéro")
	t.check(vehicles._next_id > 0, "et les leurs commencent à un")
	var all: Array = await _by_her()
	var server: GameServer = all[0]
	var tom := _on_her(server, 5, "Tom", BACK)
	_report(server, tom, BACK)
	t.check(tom.raft_id == WS.ABOARD_TURTLE and tom.raft_local == BACK and tom.raft_owner == "", "debout sur elle : porté, dans son repère")
	_report(server, tom, BACK + Vector3.UP * 3.0)
	t.check(tom.raft_id == WS.ABOARD_TURTLE, "déjà dessus, en l'air : il y reste, à toute hauteur")
	tom.set_raft_position(0, Vector3.ZERO)
	_report(server, tom, BACK + Vector3.UP * 3.0)
	t.check(tom.raft_id == 0, "venu d'ailleurs, trois blocs plus haut : pas encore")
	for bad: Array in [["sa tête", Vector3(0, 1.5, -10)], ["à côté", Vector3(11, 0, 0)], ["la nageoire rentrée", Vector3(10, 1.2, -2.3)], ["dedans", Vector3(0, 0, 0)], ["nulle part", Vector3(NAN, 2, 0)], ["l'infini", Vector3(INF, 2, 0)]]:
		tom.set_raft_position(0, Vector3.ZERO)
		t.check(not server.raft_position_valid(tom, WS.ABOARD_TURTLE, bad[1]), "refusé : %s" % bad[0])
	tom.position = Vector3(800, 90, 800)
	t.check(not server.raft_position_valid(tom, WS.ABOARD_TURTLE, BACK), "loin d'elle : refusé")
	var her: TurtleKeeper = server.great_keeper.turtle
	server.great_keeper.turtle = null
	tom.position = her.moment().place * BACK
	server.handle_report_position(5, tom.position, 0.0, 0.0, WS.ABOARD_TURTLE, BACK)
	server._physics_process(DT)
	t.check(tom.raft_id == 0, "sans tortue : refusé, sans erreur")
	server.great_keeper.turtle = her
	_close(server)


## Quitter la partie sur son dos, puis revenir : au même endroit d'elle, où qu'elle soit.
func _test_come_back() -> void:
	var all: Array = await _by_her()
	var server: GameServer = all[0]
	var her: TurtleKeeper = all[1]
	her.way = TurtleWay.resting(her.moment().place.origin, 0.4, 0.0, 1.0)
	her.way.then(0.0, 0.0, 1.0, 1.0) # sa nageoire droite, tendue
	server.great_keeper.clock += 20.0
	for case: Array in [["sur son dos", BACK, true], ["sur sa nageoire", Vector3(11.0, 1.22, -2.3), false]]:
		her.way = TurtleWay.resting(Vector3(300, WS.SEA_LEVEL, 310), 0.4, 0.0, 1.0)
		her.way.then(0.0, 0.0, 1.0, 1.0)
		var tom := _on_her(server, 5, "Tom", case[1])
		_report(server, tom, case[1])
		t.check(tom.raft_id == WS.ABOARD_TURTLE, "%s : porté" % case[0])
		var kept: Dictionary = SaveData.as_read(JSON.parse_string(JSON.stringify(tom.to_dict(), "", true, true)))
		t.check(kept["aboard"]["kind"] == GreatBeasts.TURTLE, "sa sauvegarde le dit (%s)" % kept["aboard"])
		server.players.clear()
		her.way = TurtleWay.resting(Vector3(420, WS.SEA_LEVEL, 470), 2.0)
		server.save.store_player(tom.key, kept)
		var back := server.new_player(5, "", "Tom", {})
		var local := her.moment().place.affine_inverse() * back.position
		t.check(back.raft_id == WS.ABOARD_TURTLE and back.waits_aboard and GreatShape.carries(GreatShape.turtle(0), local, 0.2), "%s, deux cents blocs plus loin : sur sa carapace (%s)" % [case[0], local])
		if case[2]:
			t.check(local.distance_to(case[1]) < 0.02, "au même endroit de son dos")
		# Il ouvre les yeux pendant qu'elle avance : c'est là qu'il est.
		server.players[5] = back
		her.way = TurtleWay.resting(Vector3(430, WS.SEA_LEVEL, 470), 2.0)
		server._carry_waiting()
		t.check(back.position.distance_to(her.moment().place * local) < 0.02, "en attendant ses yeux ouverts, il la suit")
		_report(server, back, local)
		t.check(not back.waits_aboard and back.raft_id == WS.ABOARD_TURTLE, "le voilà")
		server.players.clear()
		# Une version d'avant a écrit une autre place : elle vaut.
		kept["position"] = [500.5, 90.0, 510.5]
		server.save.store_player(tom.key, kept)
		back = server.new_player(5, "", "Tom", {})
		t.check(back.raft_id == 0 and back.position == Vector3(500.5, 90.0, 510.5), "joué ailleurs entre-temps : sa place dans le monde")
		# L'option éteinte : elle n'est pas là.
		kept["position"] = [tom.position.x, tom.position.y, tom.position.z]
		server.save.store_player(tom.key, kept)
		server.great_keeper.turtle = null
		back = server.new_player(5, "", "Tom", {})
		t.check(back.raft_id == 0 and back.position.distance_to(tom.position) < 0.01, "sans elle : sa place dans le monde")
		server.great_keeper.turtle = her
	# À la nage dans son corps : à côté.
	her.way = TurtleWay.resting(Vector3(300, WS.SEA_LEVEL, 310), 0.4)
	var lina := ServerPlayer.new(6, "Lina", "")
	lina.position = her.moment().place * Vector3(1.0, -0.8, 2.0)
	server.save.store_player(lina.key, lina.to_dict())
	var there := server.new_player(6, "", "Lina", {}).position
	t.check(not Geometry2D.is_point_in_polygon(Vector2((her.moment().place.affine_inverse() * there).x, (her.moment().place.affine_inverse() * there).z), GreatShape.shell()) and there.y < WS.SEA_LEVEL, "prise dedans : à l'eau, contre elle (%s)" % (her.moment().place.affine_inverse() * there))
	_close(server)


## En Voyage : cent sauts, un saut d'un haut toit, et le repos.
func _test_body_on_her() -> void:
	var all: Array = await _by_her()
	var server: GameServer = all[0]
	server.save.rules = WorldRules.with_preset(WS.RULES_VOYAGE)
	t.check(server.rules().body_enabled(), "un monde en Voyage")
	var tom := _on_her(server, 5, "Tom", BACK)
	tom.body = Body.new()
	var full := tom.body.health
	var now := 1000.0
	# [d'où il tombe (blocs au-dessus de son dos), combien de fois, porté avant de toucher]
	for case: Array in [[1.25, 100, true], [9.0, 3, false], [20.0, 1, false]]:
		for n: int in case[1]:
			var y: float = case[0]
			var speed := 0.0
			tom.set_raft_position(WS.ABOARD_TURTLE if case[2] else 0, BACK)
			while y > 0.0:
				y = maxf(y - speed * 0.05, 0.0)
				speed += WS.PLAYER_GRAVITY * 0.05
				now += 0.05
				tom.position = server.great_keeper.turtle.moment().place * (BACK + Vector3.UP * y)
				if y == 0.0 and case[2]:
					tom.set_raft_position(WS.ABOARD_TURTLE, BACK)
				server._sample_fall(tom, now)
			for i in 5:
				now += 0.05
				tom.set_raft_position(WS.ABOARD_TURTLE, BACK)
				server._sample_fall(tom, now)
		t.check(tom.body.health == full, "%d saut(s) de %.1f blocs : aucune force perdue (%d)" % [case[1], case[0], tom.body.health])
	# Retombé de vingt blocs, et reparti d'un bond vers le bord entre deux rapports : jamais vu posé.
	tom.body = Body.new()
	var rim := Vector3(5.4, BACK.y + 1.2, 0.0)
	for at: Vector3 in [BACK + Vector3.UP * 20.0, BACK + Vector3.UP * 14.0, BACK + Vector3.UP * 7.0, BACK + Vector3.UP, rim]:
		now += 0.3
		tom.set_raft_position(WS.ABOARD_TURTLE if at == rim else 0, at)
		tom.position = server.great_keeper.turtle.moment().place * at
		t.check(server._support_at(tom, tom.body.vertical_speed(tom.position.y, now)) == null, "en l'air, à %.1f" % (at.y - BACK.y))
		server._sample_fall(tom, now)
	t.check(tom.body.health == full, "reparti d'un bond : aucune force perdue non plus (%d)" % tom.body.health)
	# Le repos : comme au coin du feu, sans en noter le geste.
	var rest := func(aboard: int) -> float: # secondes pour reprendre deux forces
		tom.body = Body.new()
		tom.body.health = 1
		tom.by_fire_wait = 0.0
		tom.set_raft_position(aboard, BACK)
		tom.position = server.great_keeper.turtle.moment().place * BACK if aboard != 0 else Vector3(500, 80, 500)
		var waited := 0.0
		while tom.body.health < 3 and waited < 600.0:
			server.body_tick(DT)
			waited += DT
		return waited
	var plain: float = rest.call(0)
	var warm: float = rest.call(WS.ABOARD_TURTLE)
	t.check(absf(plain / warm - WS.BODY_REST_REGEN_FACTOR) < 0.1 and plain < 600.0, "deux forces reprises en %.0f s sur son dos tiède, en %.0f s ailleurs" % [warm, plain])
	t.check(not tom.journal.has(Journal.SAVOIR_FAIRE, Journal.REST_BY_FIRE), "ce n'est pas un feu")
	_close(server)


## Entré pendant que leurs lieux se cherchent : le temps du serveur n'est pas encore parti.
func _test_first_hour() -> void:
	var all: Array = await _by_her()
	var server: GameServer = all[0]
	var field := GreatField.new()
	t.root.add_child(field)
	field.setup({"clock": 0.0, "beasts": []})
	for i in 240:
		field._process(DT)
	var state := server.great_keeper.entry(GreatBeasts.TURTLE)
	state["clock"] = 0.5
	field.receive(state)
	t.check(field.clock.time == 0.5 and field.turtle.clock.time == 0.5, "quatre secondes plus tard, la même heure que lui (%.2f)" % field.clock.time)
	field.free()
	_close(server)


func _test_journal_way() -> void:
	var all: Array = await _by_her()
	var server: GameServer = all[0]
	var her: TurtleKeeper = all[1]
	var tom := _on_her(server, 5, "Tom", BACK)
	_report(server, tom, BACK)
	var walked := func() -> Array: return [tom.journal.stat(Journal.STAT_ON_FOOT), tom.journal.stat(Journal.STAT_BY_RAFT)]
	var before: Array = walked.call()
	for i in 100:
		her.way = TurtleWay.resting(Vector3(300 + i, WS.SEA_LEVEL, 310), 0.0)
		tom._last_report_ms -= 1000
		_report(server, tom, BACK)
	t.check(tom.raft_id == WS.ABOARD_TURTLE and tom.position.x > 390.0, "cent blocs portés")
	t.check(walked.call() == before, "à pied + 0, en radeau + 0 : %s" % [walked.call()])
	_close(server)


# --- La vraie partie ---------------------------------------------------------------------

## La partie ouverte, elle au large ; `mesures` : ce qui s'y mesure (dos_tortue.gd).
func _play_with(overrides := {}) -> Dos.Mesures:
	_store(JSON.stringify({"format": 1, "clock": 300.0, "beasts": {GreatBeasts.DRAGON: {"nest": NEST, "stone": ""}, GreatBeasts.TURTLE: ENTRY}}))
	t._session = t.root.get_node("Session")
	var rules := {WS.RULE_ANIMALS: false, WS.RULE_GREAT_BEASTS: true}
	rules.merge(overrides)
	t._session.start_solo(t.TEST_WORLD, t.TEST_SEED, WS.RULES_DEFAULT, false, rules)
	t._game = load("res://scenes/game.tscn").instantiate()
	t.root.add_child(t._game)
	while t._game.local_player == null or t._game.great_field.turtle == null:
		await t.process_frame
	return Dos.Mesures.new(t, t._game)


func _quit_game() -> void:
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()


func _test_play(relief := true) -> void:
	VisualSettings.relief()
	var keep := VisualSettings._relief
	VisualSettings._relief = relief and keep
	var m := await _play_with()
	await _stand_and_jump(m)
	await _climb(m, [0, 2, 4] if relief else [0])
	if relief:
		await _tree(m)
		await _swim(m)
		await _clock_set(m)
	await _quit_game()
	VisualSettings._relief = keep


func _stand_and_jump(m: Dos.Mesures) -> void:
	for quoi: Array in [["elle nage", 0.0, true, 5.0], ["elle pivote", 2.4, true, 4.0]]:
		await m.set_out(0, quoi[1], quoi[2])
		await m.pas(90)
		var slip := await m.stands(BACK, quoi[3])
		t.check(slip <= Dos.GLISSE, "%s : debout %.0f s, il glisse de %.4f" % [quoi[0], quoi[3], slip])
		for i in 2:
			var r := await m.jumps()
			t.check(r[0] <= Dos.GLISSE and r[1] and r[2], "%s : il saute et retombe à %.4f, toujours du voyage : %s" % [quoi[0], r[0], r[1]])


func _climb(m: Dos.Mesures, sides: Array) -> void:
	await m.set_out(0)
	await m.pas(300)
	for k: int in sides: # du côté de la tête, c'était manqué
		var way := Vector3(sin(TAU * k / 8.0), 0, -cos(TAU * k / 8.0))
		var r := await m.climbs(way * Vector3(8.2, 0, 9.6), Vector3.ZERO)
		t.check(r[0] and r[3] and r[4], "en marche, à %d° de sa tête : hissé en %.1f s, debout sur elle (%s)" % [k * 45, r[1], r[2]])
	await m.hold_out(1)
	var fin := await m.climbs(Vector3(14.5, 0, -2.3), Vector3(10.0, 0, -2.3))
	t.check(fin[0] and fin[3] and fin[4], "par la nageoire qu'elle tend : en %.1f s (%s)" % [fin[1], fin[2]])
	m.put(Vector3(9.5, -WS.SWIM_FLOAT, -2.3))
	await m.pas(30)
	m.press(["jump"])
	await m.pas(10)
	m.press([])
	await m.pas(90)
	t.check(m.player.carrier_under() == m.body and m.player.is_on_floor() and m.local().y > 0.5, "pris dessous, d'un appui sur Espace, elle le soulève (%s)" % m.local())
	var stuck := 0 # où que l'on soit dessous
	for i in 200:
		m.player.global_position = m.body.global_transform * Vector3(6.2 + 0.03 * i, -WS.SWIM_FLOAT, -2.3 + 0.7 * sin(i * 0.7))
		stuck += int(m.player._find_ledge(Vector3.ZERO) == null)
	t.check(stuck == 0, "deux cents places sous elle : %d d'où Espace ne fait rien" % stuck)


## La caméra de dos : ni dans un petit, ni derrière une tête ; la visée, elle, n'en sait rien.
func _camera(m: Dos.Mesures) -> void:
	var field: GreatField = m.game.great_field
	for small in field.turtle_actor.brood:
		var way := small.basis.x.normalized()
		var from := small.origin + Vector3.UP * 0.4 + way * 6.0
		var at := field.aim_camera(from, -way, 6.0)
		t.check(at > 1.0 and at < 5.5 and field.aim(from, -way, 6.0) == INF, "elle s'arrête devant un petit (%.1f)" % at)
		t.check(field.aim_camera(small.origin + way * 0.3, way, 6.0) == INF, "qui est dans un petit en sort")
	var ball: Array = GreatField.HEAD_BALL[0]
	for i in TurtleMesh.FAMILY:
		var head := field._head(i)
		var middle: Vector3 = head * (ball[0] as Vector3)
		var up := head.basis.y * (ball[1] as Vector3).y + head.basis.y.normalized() * GreatField.HEAD_ROOM * 0.6
		var to := head.basis.x.normalized()
		var far := middle + up + to * 4.0
		t.check(field.aim_camera(far, -to, 4.0) < 3.8 and field.aim(far, -to, 4.0) == INF, "tête %d : elle passe au large, la visée au ras" % i)
		t.check(field.aim_camera(middle + up + to * 0.3, -to, 4.0) == 0.0 and field.aim_camera(middle + up + to * 0.3, to, 4.0) == INF, "tête %d, tout contre : retenue vers elle, libre de l'autre côté" % i)


func _tree(m: Dos.Mesures) -> void:
	await m.set_out(0, 0.0, false)
	var trunk := GreatShape.trunk()
	var foot: Vector3 = trunk[0]
	m.put(foot + Vector3(2.2, 0.2, 0.0), foot)
	await m.pas(30)
	m.press(["move_forward"])
	var least := INF
	for i in 90: # il en fait le tour sans jamais y entrer
		await m.pas(1)
		var low := m.local() + Vector3.UP * WS.PLAYER_RADIUS
		var near := Geometry3D.get_closest_points_between_segments(foot, trunk[1], low, low + Vector3.UP * (WS.PLAYER_HEIGHT - 2.0 * WS.PLAYER_RADIUS))
		least = minf(least, near[0].distance_to(near[1]))
	m.press([])
	t.check(least > trunk[2] + WS.PLAYER_RADIUS - 0.05 and least < trunk[2] + WS.PLAYER_RADIUS + 0.1, "son arbre l'arrête, à %.2f bloc de son milieu" % least)
	# Avec les bottes : ni contre son arbre, ni de sa nageoire à sa carapace, elle n'a de marche.
	m.player.set_worn({WS.EQUIP_FEET: BOOTS})
	await m.hold_out(1)
	var hops := [0]
	for from: Vector3 in [foot + Vector3(2.2, 0.2, 0.0), Vector3(10.5, 1.4, -2.3)]:
		m.put(from, foot)
		await m.pas(30)
		m.press(["move_forward"])
		for i in 90:
			await m.pas(1)
			hops[0] += int(m.player.velocity.y - m.body.velocity_at(m.player.global_position).y > 3.0)
		m.press([])
	t.check(Equipment.climbs(m.player.worn()) and hops[0] == 0 and m.local().x < 6.0, "aux pieds, les bottes n'y sautillent pas ; de la nageoire, on va sur elle à pied (%s)" % m.local())
	_camera(m)
	var steps := 0 # partout où sa nageoire touche sa carapace, dans toutes les directions
	var shape := TurtleRules.solid(m.body.moment)
	for i in 160:
		var at := Vector3(5.0 + 0.5 * (i % 16), 0.0, -4.5 + 0.5 * (i / 16))
		at.y = GreatShape.top(shape, at.x, at.z) + 0.02
		if at.y > 0.0:
			m.player.global_position = m.body.global_transform * at
			for turn in 16:
				steps += int(Boots.rise_to(m.player, Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 16.0), m.game.world) > 0.0)
	t.check(steps == 0, "aucune marche pour elles, où que l'on pousse (%d)" % steps)
	m.player.set_worn({})
	var eye := m.body.next_transform * (foot + Vector3(2.0, 1.0, 0.0))
	var seen := m.body.ray(eye, m.body.next_transform.basis * Vector3.LEFT, 5.0)
	t.check(absf(seen - (2.0 - trunk[2])) < 0.35, "il se vise, à %.2f bloc" % seen)
	m.put((trunk[1] as Vector3) + Vector3.UP * 0.6)
	await m.pas(90)
	t.check(m.local().y < (trunk[1] as Vector3).y - 0.5, "on ne tient pas dessus (%s)" % m.local())


func _swim(m: Dos.Mesures) -> void:
	await m.set_out(0)
	await m.pas(300)
	for quoi: Array in [["droit devant elle", Vector3(0, -WS.SWIM_FLOAT, -13), 6.0], ["dessous", Vector3(0, -3.4, 1), 8.0], ["pris dedans", Vector3(1, 0.4, 2), 2.0]]:
		var r := await m.floats(quoi[1], quoi[2])
		t.check(r[0] >= 0.0 and not r[1], "%s, sans rien toucher : la tête à l'air en %.1f s, jamais resté dedans (%s)" % [quoi[0], r[0], r[2]])


func _clock_set(m: Dos.Mesures) -> void:
	await m.set_out(0)
	await m.pas(300)
	m.put(BACK)
	await m.pas(30)
	var there := m.local()
	var was := m.body.moment.place.origin
	m.server.great_keeper.clock += 7.0
	m.game.great_field.receive({"clock": m.server.great_keeper.clock})
	await m.pas(30)
	t.check(m.body.moment.place.origin.distance_to(was) > 5.0 and (m.local() - there).length() <= Dos.GLISSE and m.player.is_on_floor(), "son horloge recalée de 7 s : au même endroit de son dos, à %.4f" % (m.local() - there).length())
	t.check(m.server.get_player(WS.SERVER_PEER_ID).raft_id == WS.ABOARD_TURTLE, "le serveur l'y sait toujours")


## Ce qui se refuse à cause d'elle : la même réponse chez le joueur et chez le serveur.
func _test_refusals() -> void:
	var m := await _play_with()
	var field: GreatField = m.game.great_field
	var keeper := m.server.great_keeper
	for awake: float in [0.0, 1.0]:
		await m.set_out(0, 0.3, false, awake)
		await m.pas(10)
		var other := 0
		var kept := 0
		var c := Vector3i(m.body.moment.place.origin.floor())
		for x in range(-27, 28, 3):
			for z in range(-27, 28, 3):
				for y: int in [-12, -4, 0, 1, 3, 20]:
					var mine := field.place_refusal(c + Vector3i(x, y, z))
					var its := keeper.place_refusal(c + Vector3i(x, y, z))
					other += int(mine != its)
					kept += int(its != "")
		t.check(other == 0 and kept > 100, "éveillée à %.0f : %d cases refusées, %d avis contraires" % [awake, kept, other])
		m.put(BACK, Vector3(3, 0, -9))
		await m.pas(30)
		var words := [TurtleRules.WARM, TurtleRules.WARM] if awake == 0.0 else [TurtleRules.SHELL, TurtleRules.BACK]
		t.check([field.touch_text(false), field.touch_text(true)] == words.map(GameServer.refusal_text), "ce qu'on dit d'elle : « %s », « %s »" % [field.touch_text(false), field.touch_text(true)])
		var totem := Vector3i((m.body.moment.place * Vector3(20, 0, 0)).floor())
		var said := m.game.hud.current_piste() as Dictionary
		t.check(m.player.carrier_under() == m.body and said.is_empty(), "sur son dos, rien de ce qu'il refuse n'est conseillé (« %s »)" % said.get("text", ""))
		t.check(m.player.totem_refusal(totem) == GameServer.refusal_text(TurtleRules.NEAR + TurtleRules.TOTEM_MORE if awake == 0.0 else TurtleRules.NEAR_AWAKE), "un totem : « %s »" % m.player.totem_refusal(totem))
	await _build_by_her(m)
	await _quit_game()


## Bâtir à bord, tout contre elle, pendant qu'elle avance : le joueur et le serveur d'accord.
func _build_by_her(m: Dos.Mesures) -> void:
	await m.set_out(0)
	await m.pas(300)
	var vm := m.server.vehicles
	m.server.handle_summon_raft(WS.SERVER_PEER_ID, m.player.global_position, 0.0)
	var r := vm.raft_of_owner(m.server.get_player(WS.SERVER_PEER_ID).key)
	t.check(r != null, "son radeau est là")
	if r == null:
		return
	var by := m.player.interaction
	var node: Raft = m.game.rafts[r.id]
	var other := 0
	var words := {}
	for i in 180:
		var at := m.body.moment.place * Vector3(11.6 + 1.5 + WS.RAFT_HULL_MARGIN + 0.1, 0, 4.0 - i / 20.0)
		r.position = Vector3(at.x, Raft.float_height(), at.z)
		r.yaw = m.body.moment.place.basis.get_euler().y
		node.next_transform = Raft.transform_at(r.position, r.yaw)
		by.target_raft = node # ce qu'il vise se relit à chaque image
		for x: int in [-1, WS.RAFT_WIDTH]:
			by.raft_place = Vector3i(x, 0, 0)
			var its := vm.room_refusal(r, by.raft_place)
			words[its] = words.get(its, 0) + 1
			other += int(by._raft_place_refusal(Blocks.PLANKS) != its)
		await m.pas(1)
	by.raft_place = null
	by.target_raft = null
	t.check(other <= 4 and words.get(TurtleRules.NEAR_AWAKE, 0) > 50 and words.get("", 0) > 50, "à bord, tout contre elle : %s, %d avis contraires" % [words, other])


## Un autre joueur sur son dos, vu d'ici : debout, au même endroit d'elle, sur de la mousse.
func _test_others() -> void:
	var m := await _play_with()
	await m.set_out(0)
	await m.pas(300)
	var at := m.body.next_transform * BACK
	var other: RemotePlayer = m.game._add_remote_player({"id": 77, "nickname": "Bo", "state": [77, at, 0.0, 0.0, null, WS.ABOARD_TURTLE, BACK]})
	var worst := 0.0
	for i in 240:
		if i % 6 == 0:
			other.set_state([77, m.body.next_transform * BACK, 0.0, 0.0, null, WS.ABOARD_TURTLE, BACK])
		await t.physics_frame
		await t.process_frame
		if i > 60:
			worst = maxf(worst, (m.body.global_transform.affine_inverse() * other.global_position).distance_to(BACK))
	t.check(worst < 0.1 and other.get_carrier() == m.body, "elle avance : il ne glisse pas (%.3f)" % worst)
	t.check(other._ground, "debout, pas en train de sauter")
	t.check(StepSounds.material_under(m.game.world, other.global_position, m.body) == "moss" and StepSounds.material_under(m.game.world, m.player.global_position, m.body) == "moss", "ses pas sont de mousse")
	await _quit_game()
