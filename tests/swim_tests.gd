extends RefCounted
## Tests de la nage : le souffle (core/breath.gd), se hisser hors de l'eau (client/hoist.gd),
## plonger, appelés par tests/run_tests.gd dont ils emploient les outils (`t`), avec la mer
## des radeaux (`v`). --only=à la nage.

const P := Blocks.PLANKS
const UP := Vector3i.UP

var t: Object
var v: Object


func _init(tests: Object) -> void:
	t = tests
	v = load("res://tests/vehicle_tests.gd").new(tests)


func run() -> void:
	await t._test_async("voile de l'arrivée : la phrase d'attente sous le dessin, avant même qu'il y ait un joueur", _test_waiting_words)
	t._test("à la nage : le souffle, sa durée, ses bulles, son retour", _test_breath)
	t._test("à la nage : le mot « souffle », les premières fois", _test_named)
	t._test("à la nage : ce que les autres en voient, et ses mains", _test_seen)
	t._test("à la nage : à bout de souffle en Voyage, des forces doucement, jamais plus", _test_out_of_breath)
	await t._test_async("à la nage, en partie : se hisser, plonger, un ami à la barre", _test_play)
	await t._test_async("à la nage, en partie, en cubes", _test_play.bind(false))
	await t._test_async("à la nage : pendant qu'il se hisse, ses mains sont prises", _test_hands_full)
	await t._test_async("à la nage : le souffle en pause, en photo, et d'un lieu à l'autre", _test_held_breath)


## Au tout premier lancement, le pays se dessine longtemps avant que le joueur y soit.
func _test_waiting_words() -> void:
	var hud: Hud = load("res://client/hud.tscn").instantiate()
	t.root.add_child(hud)
	for up: bool in [true, false]:
		if up:
			hud.veil.raise()
		else:
			hud.veil.up = false
		await t.process_frame
		await t.process_frame
		var words := hud.loading.get_global_rect()
		var sketch: Rect2 = hud.veil._sketch.get_global_rect()
		var middle := hud.get_viewport().get_visible_rect().get_center().y
		t.check(hud.player == null and hud.loading.visible and (words.position.y >= sketch.end.y - 0.5 if up else absf(words.get_center().y - middle) < 1.0),
			"%s (la phrase %s, le dessin %s)" % ["sous le dessin" if up else "sans voile : au milieu", words, sketch])
	hud.free()


func _test_breath() -> void:
	var b := Breath.new()
	t.check(b.is_full() and b.bubbles() == WS.BREATH_BUBBLES and not b.is_low(), "à l'air : plein")
	var seen := {}
	var seconds := 0
	while not b.is_out():
		b.step(1.0 / 60.0, true)
		seen[b.bubbles()] = true
		seconds += 1
	t.check(absf(seconds / 60.0 - WS.BREATH_SECONDS) < 0.1 and seen.size() == WS.BREATH_BUBBLES + 1, "%.1f s, une bulle après l'autre" % (seconds / 60.0))
	b.step(2.5, true)
	t.check(b.is_out() and absf(b.spent - 2.5) < 0.1, "à bout : on compte depuis quand")
	b.step(WS.BREATH_BACK_SECONDS * 0.5, false)
	t.check(b.spent == 0.0 and absf(b.left / WS.BREATH_SECONDS - 0.5) < 0.01, "à l'air : la moitié en la moitié du temps")
	b.refill()
	t.check(b.is_full() and not b.under, "ailleurs (H, passage, réveil) : plein")
	var total := 0
	var s := 0.0
	while s < 40.0:
		total += Breath.forces_lost(s, s + 0.37)
		s += 0.37
	t.check(total == Breath.forces_lost(0.0, s) and Breath.forces_lost(0.0, WS.BREATH_GRACE + WS.BREATH_HURT_SECONDS - 0.01) == 0
		and Breath.forces_lost(0.0, WS.BREATH_GRACE + WS.BREATH_HURT_SECONDS) == 1, "les mêmes crans, quel que soit le pas")
	var pocket := func(c: Vector3i) -> int: return Blocks.AIR if c.y == 60 else Blocks.WATER
	t.check(Breath.is_under(Vector3(0, 59.5, 0), pocket) and not Breath.is_under(Vector3(0, 60.5, 0), pocket)
		and not Breath.is_under(Vector3(0, WS.SEA_LEVEL + 0.1, 0), pocket), "un creux d'air se respire")


## Le mot à côté des bulles : les premières fois que l'on plonge pour de bon, jamais ensuite.
func _test_named() -> void:
	var gauge := BreathGauge.new()
	gauge.lessons = GestureLessons.new()
	gauge.breath = Breath.new()
	t.root.add_child(gauge)
	var said := []
	for i in WS.BREATH_NAMED + 3:
		var brief := i == 0
		gauge.breath.step(3.0, true)
		gauge._process(0.1)
		for k in 2 if brief else 40:
			gauge._process(0.1)
		said.append(gauge.is_named())
		gauge.breath.refill()
		for k in 40:
			gauge._process(0.1)
	t.check(said == [true] + range(WS.BREATH_NAMED + 2).map(func(i: int) -> bool: return i < WS.BREATH_NAMED), "tombé à l'eau (ne compte pas), %d plongées, puis les bulles seules (%s)" % [WS.BREATH_NAMED, said])
	gauge.free()


## Rien n'est envoyé : sortir de l'eau en montant se voit (AvatarMotion.choose_state).
func _test_seen() -> void:
	var S := AvatarMotion.State
	t.check(AvatarMotion.choose_state(0.0, 3.0, false, false, false, S.SWIM) == S.CLIMB
		and AvatarMotion.choose_state(1.0, 2.0, false, false, false, S.CLIMB) == S.CLIMB, "sorti de l'eau en montant : il se hisse")
	t.check(AvatarMotion.choose_state(0.0, 3.0, false, false, false, S.IDLE) == S.AIR
		and AvatarMotion.choose_state(0.0, -3.0, false, false, false, S.SWIM) == S.AIR
		and AvatarMotion.choose_state(0.0, 3.0, false, true, false, S.CLIMB) == S.SWIM
		and AvatarMotion.choose_state(0.0, 0.0, true, false, false, S.CLIMB) == S.IDLE, "un saut à terre, une chute, l'eau, debout : non")
	for i in 11:
		var p := FirstPersonArms.pose(0, 1.0, {"hoist": i / 10.0, "swim": 1.0})
		t.check((p["hand"] as Vector3).is_finite() and (i in [0, 1, 9, 10] or p["held"] < 0.5), "ses mains à %d dixièmes" % i)


## Le serveur seul, un joueur posé au fond par ses positions.
func _test_out_of_breath() -> void:
	for preset: String in [WS.RULES_DEFAULT, WS.RULES_VOYAGE]:
		t._cleanup_test_world()
		var server: GameServer = t._start_server_only(preset)
		var log: Object = t._give_stub_game(server)
		var sea: Vector3 = v.open_sea(server.vehicles, 8.0)
		var sp := ServerPlayer.new(5, "Loutre", "")
		sp.arrived = true
		sp.body = Body.new() if server.rules().body_enabled() else null
		sp.position = Vector3(sea.x + 0.5, WS.SEA_LEVEL - 8.0, sea.z + 0.5)
		sp.inventory.add(P, 7)
		server.players[5] = sp
		var lost := 0
		for i in int(WS.BREATH_SECONDS + WS.BREATH_GRACE + 1.0):
			if sp.body != null:
				server._runs_out_of_breath(sp, 1.0)
				lost = WS.BODY_HEALTH_MAX - sp.body.health
		t.check(lost == 0, "%s : tout son souffle, puis le temps de remonter, sans rien perdre" % preset)
		if sp.body != null:
			sp.arrived = true
			for i in int(WS.BREATH_HURT_SECONDS) * 2:
				server._runs_out_of_breath(sp, 1.0)
			t.check(sp.body.health == WS.BODY_HEALTH_MAX - 2, "puis un cran toutes les %d s (%d)" % [WS.BREATH_HURT_SECONDS, sp.body.health])
			sp.position.y = WS.SEA_LEVEL
			server._runs_out_of_breath(sp, 1.0)
			t.check(sp.breath.spent == 0.0 and sp.body.health == WS.BODY_HEALTH_MAX - 2, "une goulée d'air : plus rien ne baisse")
			sp.position.y = WS.SEA_LEVEL - 8.0
			log.take()
			for i in int(WS.BREATH_SECONDS + WS.BREATH_GRACE + WS.BREATH_HURT_SECONDS * WS.BODY_HEALTH_MAX):
				server._runs_out_of_breath(sp, 1.0)
			t.check(sp.body.health == WS.BODY_FAINT_HEALTH and sp.position.distance_to(server.spawn_point) < 0.1 and sp.breath.is_full(),
				"au bout : évanoui, réveillé au départ, son souffle plein (%d, %s)" % [sp.body.health, sp.position])
			t.check(sp.inventory.get_count(P) == 7, "le sac est intact")
			# L'hôte retient son souffle (en pause, seul) : le sien, jamais celui des autres.
			server.breath_held = true
			for own: bool in [true, false]:
				var diver := ServerPlayer.new(WS.SERVER_PEER_ID if own else 6, "Martin", "")
				diver.arrived = true
				diver.body = Body.new()
				diver.position = Vector3(sea.x + 0.5, WS.SEA_LEVEL - 8.0, sea.z + 0.5)
				for i in 5:
					server._runs_out_of_breath(diver, 1.0)
				t.check(diver.breath.is_full() == own, "souffle retenu : %s" % ("rien ne baisse chez l'hôte" if own else "l'invité en perd"))
				diver.breath.left = 5.0
				diver.position.y = WS.SEA_LEVEL
				for i in int(WS.BREATH_BACK_SECONDS) + 1:
					server._runs_out_of_breath(diver, 1.0)
				t.check(diver.breath.is_full(), "en pause à la surface, il se refait, comme la jauge le montre")
			server.breath_held = false
		server.players.erase(5)
		t._drop_stub_game(server)
		t._stop_server_only()


func _test_play(relief := true) -> void:
	VisualSettings.relief()
	var keep := VisualSettings._relief
	VisualSettings._relief = relief and keep
	await _play()
	VisualSettings._relief = keep


func _play() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	var game: Node = t._game
	var server: GameServer = game.server
	var world: World = game.world
	var sea: Vector3 = v.open_sea(server.vehicles, 52.0)
	var at := Vector3i(sea) + Vector3i(0, WS.SEA_LEVEL - int(sea.y), 0)
	player.flying = true
	t._teleport(player, Vector3(at) + Vector3(0, 5, 0))
	await t._frames(5)
	while not world.is_area_meshed(AABB(Vector3(at) - Vector3(16, 8, 16), Vector3(32, 16, 32))):
		await t.physics_frame
	# [nom, dessus du bord au-dessus de l'eau, blocs par-dessus, y monte-t-on]
	var cases := [["au ras de l'eau", 0, [], true], ["un bloc", 1, [], true], ["deux blocs", 2, [], false],
		["un bloc sous un plafond trop bas", 1, [2], false], ["un bloc, une porte de deux", 1, [3], true]]
	for i in cases.size():
		var c := at + Vector3i(6, 0, i * 7 - 14)
		for x in 3:
			for z in range(-1, 2):
				for y in range(-1, cases[i][1]):
					world.apply_block_change(c + Vector3i(x, y, z), P)
				for y: int in cases[i][2]:
					world.apply_block_change(c + Vector3i(x, y, z), P)
	await t._frames(5)
	await t._relief_settled()
	player.flying = false
	for i in cases.size():
		var c: Array = cases[i]
		var from := Vector3(at) + Vector3(5.4, -WS.SWIM_FLOAT, i * 7 - 13.5)
		await _push(player, from, -PI / 2.0)
		var top: float = WS.SEA_LEVEL + c[1]
		t.check((absf(player.global_position.y - top) < 0.1 and player.is_on_floor()) == c[3], "%s : %s (%.2f)" % [c[0], "il se hisse" if c[3] else "non", player.global_position.y])
		t.check(server.get_player(WS.SERVER_PEER_ID).position.distance_to(player.global_position) < 0.6, "le serveur l'y voit")
	# Des feuilles posées sur l'eau portent comme le reste ; celles d'un arbre sont trop hautes.
	var leafy := at + Vector3i(6, 0, 24)
	for x in 3:
		for z in range(-1, 2):
			world.apply_block_change(leafy + Vector3i(x, 0, z), Blocks.LEAVES)
	await t._frames(5)
	await t._relief_settled()
	await _push(player, Vector3(leafy) + Vector3(-0.6, -WS.SWIM_FLOAT, 0.5), -PI / 2.0)
	t.check(player.is_on_floor() and absf(player.global_position.y - WS.SEA_LEVEL - 1.0) < 0.1, "des feuilles au ras de l'eau : il s'y hisse (%.2f)" % player.global_position.y)
	t.check(WS.BEACH_HEIGHT + WS.TREE_TRUNK_MIN > WS.HOIST_REACH + 1.0, "la couronne d'un arbre ne se prend jamais de l'eau")
	_check_dive(player, Vector3(at) + Vector3(-0.5, -WS.SWIM_FLOAT, 24))
	await _hints(player, Vector3(at) + Vector3(5.4, -WS.SWIM_FLOAT, -6.5), Vector3(at) + Vector3(5.4, -WS.SWIM_FLOAT, 0.5))
	# Un radeau : à bord, sans la barre ; un ami à la barre, murs autour : E.
	server.handle_summon_raft(WS.SERVER_PEER_ID, Vector3(at) + Vector3(-12, 0, 0), 0.0)
	await t._frames(20)
	t.check(not game.rafts.is_empty(), "un radeau")
	if not game.rafts.is_empty():
		await _raft(player, game.rafts.values()[0], server)
	# Plonger, s'arrêter, remonter.
	var open := Vector3(at) + Vector3(-0.5, -WS.SWIM_FLOAT, 24)
	t._teleport(player, open)
	await t._frames(60)
	t.check(absf(player.global_position.y - open.y) < 0.05, "sans rien toucher, il flotte (%.2f)" % player.global_position.y)
	player.head.rotation.x = -1.0
	Input.action_press("move_forward")
	await t._frames(120)
	Input.action_release("move_forward")
	await t._frames(60)
	var deep := player.global_position.y
	await t._frames(60)
	t.check(deep < open.y - 2.5 and absf(player.global_position.y - deep) < 0.05, "il plonge là où il regarde, et y reste (%.1f)" % deep)
	Input.action_press("descend")
	await t._frames(60)
	Input.action_release("descend")
	t.check(player.global_position.y < deep - 1.5, "C descend, sans avancer (%.1f)" % player.global_position.y)
	player.breath.left = 0.1
	await t._frames(300)
	t.check(absf(player.global_position.y - open.y) < 0.1 and not player.breath.is_out(), "à bout de souffle, il remonte seul (%.1f)" % player.global_position.y)
	player.head.rotation.x = 0.0
	t._stop_game()


## Regarder le fond en nageant n'est pas plonger ; le regarder pour de bon, si.
func _check_dive(player: Player, at: Vector3) -> void:
	t._teleport(player, at)
	var ahead := Vector2(0.0, -1.0)
	player.head.rotation.x = -PI / 4.0
	for i in 60 * 60:
		player._swim(ahead, false, false, 1.0 / 60.0)
	t.check(not player.diving, "une minute à regarder le fond à 45° en avançant : il reste à la surface")
	player.head.rotation.x = -deg_to_rad(50.0)
	for i in 6:
		for k in int(WS.SWIM_DIVE_HOLD * 60.0) - 2:
			player._swim(ahead, false, false, 1.0 / 60.0)
		player._swim(Vector2.ZERO, false, false, 1.0 / 60.0)
	t.check(not player.diving, "un coup d'œil sous ses pieds : non plus")
	for k in int(WS.SWIM_DIVE_HOLD * 60.0) + 2:
		player._swim(ahead, false, false, 1.0 / 60.0)
	t.check(player.diving, "les yeux baissés pour de bon, en avançant : il plonge")
	player.head.rotation.x = -0.7
	player._swim(ahead, false, false, 1.0 / 60.0)
	t.check(player.diving, "une fois parti, il suit son regard")
	player.head.rotation.x = 0.0
	player._swim(ahead, false, false, 1.0 / 60.0)
	t.check(not player.diving, "il relève la tête : il remonte")
	player._swim(Vector2.ZERO, false, true, 1.0 / 60.0)
	t.check(player.diving, "C : tout de suite")
	player.head.rotation.x = 0.0
	t._teleport(player, at)
	player.diving = false


## Ce que dit l'aide au bord d'un ponton : Espace, tant que cela s'apprend ; rien ensuite, ni
## contre un mur trop haut.
func _hints(player: Player, low: Vector3, wall: Vector3) -> void:
	var hud: Hud = t._game.hud
	hud.lessons.reset()
	t._teleport(player, low)
	player.rotation.y = -PI / 2.0
	player.head.rotation.x = 0.0
	await t._frames(20)
	t.check(hud.hint_text().contains(Hud.HOIST_UP) and hud.hint()[-1]["keys"] == ["jump"], "au bord d'un ponton : Espace, te hisser (« %s »)" % hud.hint_text())
	for i in WS.LESSON_SUCCESSES:
		hud.lessons.succeeded(GestureLessons.HOIST)
	t.check(not hud.hint_text().contains(Hud.HOIST_UP), "une fois su : plus rien (« %s »)" % hud.hint_text())
	hud.lessons.reset()
	t._teleport(player, wall)
	await t._frames(20)
	t.check(player.ledge == null and not hud.hint_text().contains(Hud.HOIST_UP), "contre un mur de deux blocs : rien (« %s »)" % hud.hint_text())


## Avance contre le bord, espace tenu, 1,5 s.
func _push(player: Player, from: Vector3, yaw: float) -> void:
	t._teleport(player, from)
	player.rotation.y = yaw
	player.head.rotation.x = 0.0
	for key in ["move_forward", "jump"]:
		Input.action_press(key)
	for i in 90:
		await t.physics_frame
		if player.hoist != null or player.is_on_floor():
			for key in ["move_forward", "jump"]:
				Input.action_release(key)
	for key in ["move_forward", "jump"]:
		Input.action_release(key)
	await t._frames(20)


func _raft(player: Player, raft: Raft, server: GameServer) -> void:
	var data := server.vehicles.get_raft(raft.raft_id)
	var sp := server.get_player(WS.SERVER_PEER_ID)
	var side := func() -> Vector3: return raft.global_transform * Vector3(raft.shape.deck.end.x + 0.6, WS.SEA_LEVEL - WS.SWIM_FLOAT - Raft.float_height(), 0.0)
	await _push(player, side.call(), raft.global_rotation.y + PI / 2.0)
	t.check(player.raft_under() == raft and player.driving_raft == null and sp.raft_id == data.id, "sur le pont, sans prendre la barre")
	await _from_beside(player, raft, server)
	var walls := RaftShape.original().cells.duplicate()
	for c: Vector3i in RaftShape.original().cells:
		if c.x in [0, WS.RAFT_WIDTH - 1] or c.z in [0, WS.RAFT_LENGTH - 1]:
			walls[c + UP] = P
			walls[c + UP * 2] = P
	server.vehicles.set_structure(data, BlockStructure.from_blocks(walls))
	raft.set_structure(BlockStructure.from_blocks(walls), data.revision)
	await t._frames(5)
	await _push(player, side.call(), raft.global_rotation.y + PI / 2.0)
	t.check(player.raft_under() == null, "des murs de deux blocs : par le bord, non")
	var hud: Hud = t._game.hud
	t.check(player.ledge == null and hud.hint_text().contains(Hud.HELM_TAKE) and hud.hint()[-1]["keys"] == ["interact"], "et l'aide dit E (« %s »)" % hud.hint_text())
	data.driver_peer = 4242
	data.owner_key = "ami"
	raft.owner_name = "Ami"
	raft.driver_peer = 4242
	t._teleport(player, side.call())
	await t._frames(20)
	t.check(player.nearest_raft() == null and player.raft_to_board() == raft, "un ami tient la barre : E dit de monter")
	t.check(hud.hint_text().contains(Hud.RAFT_BOARD) and hud.hint()[-1]["keys"] == ["interact"], "l'aide aussi (« %s »)" % hud.hint_text())
	player.interact()
	await t._frames(60)
	t.check(player.raft_under() == raft and player.driving_raft == null, "et il est à bord")
	# Le pont ouvert, son ami toujours à la barre : Espace, comme sur le sien.
	var bare := BlockStructure.from_blocks(RaftShape.original().cells.duplicate())
	server.vehicles.set_structure(data, bare)
	raft.set_structure(bare, data.revision)
	hud.lessons.reset()
	t._teleport(player, side.call())
	player.rotation.y = raft.global_rotation.y + PI / 2.0
	await t._frames(20)
	t.check(hud.hint_text().contains(Hud.RAFT_BOARD) and hud.hint()[-1]["keys"] == ["jump"], "le pont ouvert : Espace (« %s »)" % hud.hint_text())
	data.driver_peer = 0
	raft.driver_peer = 0
	await _hands(player, raft, server)
	await _passing(player, raft, server)


## Un radeau qui file, un ami à la barre, passe à côté de lui, Espace appuyé : il s'y hisse
## et il y reste, pour le serveur aussi.
func _passing(player: Player, raft: Raft, server: GameServer) -> void:
	var data := server.vehicles.get_raft(raft.raft_id)
	var moored := [data.position, data.yaw]
	data.driver_peer = 4242
	for i in 200:
		server.vehicles.set_input(4242, 1.0, 0.0, Time.get_ticks_msec())
		await t.physics_frame
	var deck := raft.shape.deck
	for apart: float in [0.45, 0.7]:
		var speed := raft.velocity_at(raft.global_position).length()
		var ahead := raft.global_transform * Vector3(deck.end.x + apart, 0.0, deck.position.y - 6.0)
		t._teleport(player, Vector3(ahead.x, WS.SEA_LEVEL - WS.SWIM_FLOAT, ahead.z))
		player.rotation.y = raft.global_rotation.y + PI / 2.0
		player.head.rotation.x = 0.0
		Input.action_press("jump")
		var climbed := false
		for i in 240:
			server.vehicles.set_input(4242, 1.0, 0.0, Time.get_ticks_msec())
			await t.physics_frame
			if player.hoist != null and not climbed:
				climbed = true
				Input.action_release("jump")
		Input.action_release("jump")
		var at := raft.global_transform.affine_inverse() * player.global_position
		t.check(climbed and player.raft_under() == raft and deck.has_point(Vector2(at.x, at.z)) and server.get_player(WS.SERVER_PEER_ID).raft_id == raft.raft_id,
			"un radeau passe à %.1f blocs/s, à %.2f de lui : il s'y hisse et il y reste (%s, à bord pour le serveur : %d)" % [speed, apart, at, server.get_player(WS.SERVER_PEER_ID).raft_id])
	# Il file à plus d'un bloc et demi : on ne le rattrape pas, l'aide ne le promet pas.
	var far := raft.global_transform * Vector3(deck.end.x + 1.9, 0.0, deck.get_center().y - 1.0)
	t._teleport(player, Vector3(far.x, WS.SEA_LEVEL - WS.SWIM_FLOAT, far.z))
	for i in 9:
		server.vehicles.set_input(4242, 1.0, 0.0, Time.get_ticks_msec())
		await t.physics_frame
	t.check(player.ledge == null and not (t._game.hud as Hud).hint_text().contains(Hud.RAFT_BOARD), "trop loin d'un radeau qui file : l'aide ne promet rien (« %s »)" % (t._game.hud as Hud).hint_text())
	data.driver_peer = 0
	data.position = moored[0]
	data.yaw = moored[1]
	data.speed = 0.0
	data.throttle = 0.0
	await t._frames(30)


## Un appui plus court qu'une image (l'ordinateur peine) compte : dans l'eau, puis debout.
func _tap(player: Player, raft: Raft) -> void:
	t._teleport(player, raft.global_transform * Vector3(raft.shape.deck.end.x + 1.0, WS.SEA_LEVEL - WS.SWIM_FLOAT - Raft.float_height(), 0.0))
	await t._frames(12)
	await t.physics_frame
	Input.action_press("jump")
	Input.action_release("jump")
	for i in 120:
		await t.physics_frame
		if player.is_on_floor():
			break
	t.check(player.raft_under() == raft, "Espace, appuyé moins d'une image : il monte à bord (%s)" % player.global_position)
	t._teleport(player, raft.global_transform * Vector3(0.0, 1.02, 0.0))
	await t._frames(15)
	var stood := player.global_position.y
	await t.physics_frame
	Input.action_press("jump")
	Input.action_release("jump")
	var top := stood
	for i in 30:
		await t.physics_frame
		top = maxf(top, player.global_position.y)
	t.check(top > stood + 0.5, "et debout, il saute (%.2f)" % (top - stood))
	await t._frames(30)


## Le radeau est là, à une brassée, et il regarde ailleurs : un appui sur Espace suffit.
func _from_beside(player: Player, raft: Raft, server: GameServer) -> void:
	var hud: Hud = t._game.hud
	var big := RaftShape.original().cells.duplicate()
	for x in range(-2, 5):
		for z in range(-2, 7):
			big[Vector3i(x, 0, z)] = P
	for grown: Array in [["d'origine", RaftShape.original().cells.duplicate()], ["agrandi", big]]:
		var shape := BlockStructure.from_blocks(grown[1])
		var data := server.vehicles.get_raft(raft.raft_id)
		server.vehicles.set_structure(data, shape)
		raft.set_structure(shape, data.revision)
		await t._frames(5)
		var deck := raft.shape.deck
		var missed := []
		var flashed := []
		for i in 8:
			var way := Vector2.from_angle(TAU * i / 8.0)
			var around := deck.grow(WS.PLAYER_RADIUS + (0.3 if i % 2 == 0 else 0.75) if i % 4 != 0 else 1.9)
			var p := around.get_center() + way * minf(around.size.x * 0.5 / maxf(absf(way.x), 0.001), around.size.y * 0.5 / maxf(absf(way.y), 0.001))
			hud.lessons.reset()
			t._teleport(player, raft.global_transform * Vector3(p.x, WS.SEA_LEVEL - WS.SWIM_FLOAT - Raft.float_height(), p.y))
			player.rotation.y = i * 2.0
			player.head.rotation.x = 0.0
			await t._frames(20)
			var said := hud.hint_text()
			Input.action_press("jump")
			await t._frames(2)
			Input.action_release("jump")
			for k in 120:
				await t.physics_frame
				if player.is_on_floor():
					break
				if player.in_water and hud.hint_text().contains(Hud.HELM_TAKE) or player.hoist != null and not hud.aim_gestures().is_empty():
					flashed.append([i, k, hud.hint_text(), hud.aim_gestures()])
			await t._frames(10)
			var stood := raft.global_transform.affine_inverse() * player.global_position
			if player.raft_under() != raft or not deck.has_point(Vector2(stood.x, stood.z)) or not said.contains(Hud.RAFT_BOARD):
				missed.append([i, p, said, stood])
		# Là où E parlerait, Espace suffit : on ne dit que lui, d'aussi loin d'un grand pont.
		var loose := []
		for i in 32:
			var way := Vector2.from_angle(TAU * i / 32.0)
			var around := deck.grow([0.4, 1.1, 1.75, 2.4][i % 4])
			var p := around.get_center() + way * minf(around.size.x * 0.5 / maxf(absf(way.x), 0.001), around.size.y * 0.5 / maxf(absf(way.y), 0.001))
			t._teleport(player, raft.global_transform * Vector3(p.x, WS.SEA_LEVEL - WS.SWIM_FLOAT - Raft.float_height(), p.y))
			player.rotation.y = i * 2.0
			await t._frames(8)
			if hud.hint_text().contains(Hud.HELM_TAKE) or player.ledge == null and (player.nearest_raft() != null or player._way_to(raft).length() < Player.BOARDING_REACH - 0.1):
				loose.append([i, p, hud.hint_text()])
		t.check(flashed.is_empty(), "radeau %s : pendant qu'il y nage et s'y hisse, l'aide ne parle ni d'E, ni de prendre (sauf %s)" % [grown[0], flashed.slice(0, 3)])
		t.check(loose.is_empty(), "radeau %s : jamais E là où l'on peut se hisser (sauf %s)" % [grown[0], loose])
		t.check(missed.is_empty(), "radeau %s : de tout autour, sans le regarder, un appui sur Espace et le voilà à bord (sauf %s)" % [grown[0], missed])
	await _tap(player, raft)
	# Il saute du pont, Espace encore tenu : l'eau ne l'y ramène pas.
	t._teleport(player, raft.global_transform * Vector3(raft.shape.deck.end.x - 0.1, 1.05, 0.0))
	player.rotation.y = raft.global_rotation.y - PI / 2.0
	await t._frames(10)
	for key in ["jump", "move_forward"]:
		Input.action_press(key)
	for i in 120:
		await t.physics_frame
		if player.in_water:
			break
	Input.action_release("move_forward")
	await t._frames(60)
	t.check(player.in_water and player.hoist == null and player.raft_under() == null, "il saute à l'eau, Espace tenu : il y reste (%s)" % player.global_position)
	Input.action_release("jump")
	var data := server.vehicles.get_raft(raft.raft_id)
	var bare := BlockStructure.from_blocks(RaftShape.original().cells.duplicate())
	server.vehicles.set_structure(data, bare)
	raft.set_structure(bare, data.revision)
	await t._frames(5)


## Ses mains, sur son Passeur et devant ses yeux, et celles d'un autre : au bord du pont, à
## cinq centimètres près, tant qu'il s'y tire ; radeau arrêté, en route, qui tourne.
func _hands(player: Player, raft: Raft, server: GameServer) -> void:
	var data := server.vehicles.get_raft(raft.raft_id)
	var moored := [data.position, data.yaw]
	var friend := RemotePlayer.new()
	friend.setup(77, "Zoé", t._game.world, t._game.rafts)
	t.root.add_child(friend)
	friend.set_process(false)
	var probe: Node = t._after_process_probe()
	for moves: Array in [["arrêté", 0.0, 0.0], ["en route", 1.0, 0.0], ["qui tourne", 1.0, 1.0]]:
		data.driver_peer = 4242
		for i in 90 if moves[1] != 0.0 else 5:
			server.vehicles.set_input(4242, moves[1], moves[2], Time.get_ticks_msec())
			await t.physics_frame
		var worst := {"son Passeur": 0.0, "devant ses yeux": 0.0, "son ami": 0.0}
		var seen := {"son Passeur": 0, "devant ses yeux": 0, "son ami": 0}
		player.global_position = raft.next_transform * Vector3(raft.shape.deck.end.x + 0.45, WS.SEA_LEVEL - WS.SWIM_FLOAT - Raft.float_height(), 0.0)
		player.velocity = raft.velocity_at(player.global_position)
		player.rotation.y = raft.global_rotation.y + PI / 2.0
		player.head.rotation.x = -0.3
		player.hoist = null
		player._ledge_timer = 0.0
		player.in_water = true
		friend.global_transform = player.global_transform
		friend._look_climb(0.0, true)
		for i in 60: # il arrivait à la nage
			friend.avatar.update_motion(1.0 / 60.0, {"velocity": Vector3.ZERO, "in_water": true, "look_yaw": player.rotation.y})
		Input.action_press("jump")
		for i in 60:
			server.vehicles.set_input(4242, moves[1], moves[2], Time.get_ticks_msec())
			await probe.done
			if player.hoist == null:
				if player.raft_under() == raft:
					break
				continue
			Input.action_release("jump")
			# Son ami, vu là où il est : ses mains, d'après sa seule place.
			friend.global_transform = player.global_transform
			friend._velocity = Vector3.UP * 2.0
			friend._look_climb(1.0 / 60.0, false)
			friend.avatar.update_motion(1.0 / 60.0, {"velocity": friend._velocity, "on_ground": false, "look_yaw": player.rotation.y,
				"climbs": friend._edge != null, "edge": friend._edge.hands() if friend._edge != null else PackedVector3Array()})
			var part := player.hoist.part()
			if part < 0.17 or part > 0.3:
				continue
			var back := raft.global_transform.affine_inverse()
			var at := {"son Passeur": _palms(player.avatar), "son ami": _palms(friend.avatar)}
			at["devant ses yeux"] = player.camera.global_transform * player.arms.palms()
			for who: String in at:
				seen[who] += 1
				for p: Vector3 in back * (at[who] as PackedVector3Array):
					worst[who] = maxf(worst[who], _off_rim(p, raft.shape.deck))
		Input.action_release("jump")
		for who: String in worst:
			t.check(seen[who] > 0 and worst[who] <= 0.05, "radeau %s, %s : les mains au bord (à %.1f cm, %d images)" % [moves[0], who, worst[who] * 100.0, seen[who]])
		t.check(player.raft_under() == raft, "et il monte")
	data.driver_peer = 0
	probe.queue_free()
	friend.free()
	data.position = moored[0]
	data.yaw = moored[1]
	data.speed = 0.0
	data.throttle = 0.0
	await t._frames(30)


func _palms(who: Passeur) -> PackedVector3Array:
	var out := PackedVector3Array()
	for side in ["hand_l", "hand_r"]:
		out.append(who.global_transform * who.joint_transform(side).origin)
	return out


## Distance d'un point (repère du radeau) à l'arête du pont.
static func _off_rim(p: Vector3, deck: Rect2) -> float:
	var flat := Vector2(p.x, p.z)
	var rim := minf(minf(absf(flat.x - deck.position.x), absf(flat.x - deck.end.x)), minf(absf(flat.y - deck.position.y), absf(flat.y - deck.end.y))) \
		if deck.has_point(flat) else flat.distance_to(flat.clamp(deck.position, deck.end))
	return Vector2(rim, p.y - 1.0).length()


## Une mer, son radeau : [joueur, serveur, monde, radeau, une case à l'est de lui, au ras de l'eau].
func _sea() -> Array:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	var game: Node = t._game
	var server: GameServer = game.server
	var world: World = game.world
	var sea: Vector3 = v.open_sea(server.vehicles, 52.0)
	var at := Vector3i(sea) + Vector3i(0, WS.SEA_LEVEL - int(sea.y), 0)
	player.flying = true
	t._teleport(player, Vector3(at) + Vector3(0, 5, 0))
	await t._frames(5)
	while not world.is_area_meshed(AABB(Vector3(at) - Vector3(16, 8, 16), Vector3(32, 16, 32))):
		await t.physics_frame
	await t._relief_settled()
	player.flying = false
	server.handle_summon_raft(WS.SERVER_PEER_ID, Vector3(at) + Vector3(-12, 0, 0), 0.0)
	await t._frames(20)
	return [player, server, world, game.rafts.values()[0], at]


## Dans l'eau en `from`, tourné vers `yaw` : il se hisse, depuis `steps` pas.
func _climbing(player: Player, from: Vector3, yaw: float, steps: int) -> bool:
	t._teleport(player, from)
	player.rotation.y = yaw
	player.head.rotation.x = 0.0
	await t._frames(20)
	Input.action_press("jump")
	for i in 60:
		if player.hoist != null:
			break
		await t.physics_frame
	Input.action_release("jump")
	for i in steps:
		await t.physics_frame
	return player.hoist != null


## Le plus grand pas du Passeur, d'un calcul à l'autre, pendant `n` d'entre eux.
func _leap(player: Player, n: int) -> float:
	var most := 0.0
	var last := player.global_position
	for i in n:
		await t.physics_frame
		most = maxf(most, player.global_position.distance_to(last))
		last = player.global_position
	return most


## E, la barre, un rappel du radeau, H, un mur qu'on lui met devant : rien n'interrompt son
## geste à moitié, et rien ne le reprend là où il ne le faut plus. Et sous un radeau, à court
## de souffle, on ne lui dit pas de remonter tout droit.
func _test_hands_full() -> void:
	var all: Array = await _sea()
	var player: Player = all[0]
	var server: GameServer = all[1]
	var world: World = all[2]
	var raft: Raft = all[3]
	var at: Vector3i = all[4]
	var hud: Hud = t._game.hud
	var beside := func() -> Vector3: return raft.global_transform * Vector3(raft.shape.deck.end.x + 0.6, WS.SEA_LEVEL - WS.SWIM_FLOAT - Raft.float_height(), 0.0)
	var facing := func() -> float: return raft.global_rotation.y + PI / 2.0
	for steps: int in [4, 12, 24]:
		t.check(await _climbing(player, beside.call(), facing.call(), steps), "il se hisse (%d pas)" % steps)
		player.interact()
		await t._frames(90)
		t.check(player.hoist == null and player.driving_raft == null and player.raft_under() == raft and player.is_on_floor(),
			"E au bout de %d pas : il finit de monter, et ne prend pas la barre (%s)" % [steps, raft.global_transform.affine_inverse() * player.global_position])
	# Il avait demandé la barre juste avant : la réponse arrive pendant le geste.
	t.check(await _climbing(player, beside.call(), facing.call(), 6), "il se hisse")
	t.check(server.handle_drive(WS.SERVER_PEER_ID, raft.raft_id) == "" and player.driving_raft == raft, "la barre lui est donnée")
	await t._frames(20)
	t.check(player.hoist == null and player.global_position.distance_to(raft.seat_global_position()) < 0.1, "il y est, le geste est fini")
	player.interact()
	var leap: float = await _leap(player, 60)
	t.check(player.driving_raft == null and leap < 0.3 and player.raft_under() == raft, "la barre lâchée, il reste où il est (%.2f)" % leap)
	# Son radeau appelé ailleurs : il retombe à l'eau, il ne le suit pas d'un bond.
	t.check(await _climbing(player, beside.call(), facing.call(), 10), "il se hisse")
	var was := player.global_position
	t.check(server.handle_summon_raft(WS.SERVER_PEER_ID, raft.global_transform * Vector3(9.0, 0.0, 0.0), raft.global_rotation.y + 1.0) == "", "le radeau appelé plus loin")
	leap = await _leap(player, 60)
	t.check(player.hoist == null and leap < 1.0 and player.global_position.distance_to(was) < 3.0 and player.in_water, "il retombe à l'eau, là où il était (un pas de %.2f au plus)" % leap)
	await t._frames(20)
	# Une place qui se ferme pendant qu'il monte.
	var dock := at + Vector3i(6, 0, 0)
	for x in 3:
		for z in range(-1, 2):
			world.apply_block_change(dock + Vector3i(x, -1, z), P)
			world.apply_block_change(dock + Vector3i(x, 0, z), P)
	await t._frames(5)
	await t._relief_settled()
	t.check(await _climbing(player, Vector3(at) + Vector3(5.4, -WS.SWIM_FLOAT, 0.5), -PI / 2.0, 1), "il se hisse sur un ponton")
	player.set_physics_process(false)
	for x in 3:
		for z in range(-1, 2):
			for y in [1, 2]:
				world.apply_block_change(dock + Vector3i(x, y, z), P)
	await t._frames(30)
	await t._relief_settled()
	player.set_physics_process(true)
	await t._frames(60)
	t.check(player.hoist == null and player.in_water and player.global_position.x < dock.x, "un mur posé là où il allait : il retombe à l'eau, jamais dedans (%s)" % (player.global_position - Vector3(dock)))
	_flicker(player, raft)
	await _short_breath(player, raft, Vector3(at) + Vector3(-0.5, -4.0, 24))
	# H : chez lui, et il y reste.
	t.check(await _climbing(player, beside.call(), facing.call(), 8), "il se hisse")
	player.go_home()
	await t._frames(5)
	t.check(player.hoist == null and player.global_position.distance_to(server.get_player(WS.SERVER_PEER_ID).position) < 3.0 and player.global_position.distance_to(raft.global_position) > 20.0,
		"H pendant le geste : il est chez lui, le radeau ne le reprend pas (%s)" % player.global_position)
	t._stop_game()


## Contre une rive en pente, un bord paraît et disparaît d'une recherche à l'autre : l'aide
## attend qu'il soit sûr, et ne parle pas d'E entre deux.
func _flicker(player: Player, raft: Raft) -> void:
	var hud: Hud = t._game.hud
	hud.lessons.reset()
	var here := raft.global_transform * Vector3(raft.shape.deck.end.x + 0.6, WS.SEA_LEVEL - WS.SWIM_FLOAT - Raft.float_height(), 0.0)
	player.set_physics_process(false)
	player.global_position = here
	player.in_water = true
	player.breath.under = false
	var edge := Hoist.make(null, here, here + Vector3.UP, here + Vector3.UP)
	var said := []
	player.ledge = null
	player._ledge_for = 0.0 # il vient d'y arriver
	for i in 120:
		player.ledge = edge if (i / 6) % 2 == 0 else null
		player._time_ledge(1.0 / 60.0)
		if hud.hint_text().contains(Hud.HOIST_UP) or hud.hint_text().contains(Hud.HELM_TAKE):
			said.append(i)
	t.check(said.is_empty(), "un bord qui va et vient : l'aide ne clignote pas (%s)" % [said])
	for i in 15:
		player.ledge = edge
		player._time_ledge(1.0 / 60.0)
	t.check(hud.hint_text().contains(Hud.HOIST_UP), "un bord sûr : elle le dit (« %s »)" % hud.hint_text())
	for i in 15:
		player.ledge = null
		player._time_ledge(1.0 / 60.0)
	t.check(player.nearest_raft() == raft and hud.hint_text().contains(Hud.HELM_TAKE), "aucun, pour de bon : E (« %s »)" % hud.hint_text())
	player.set_physics_process(true)


## Court de souffle sous le radeau, puis à l'eau libre.
func _short_breath(player: Player, raft: Raft, free: Vector3) -> void:
	var hud: Hud = t._game.hud
	for under: bool in [true, false]:
		t._teleport(player, raft.global_transform * Vector3(0.0, -3.0, 0.0) if under else free)
		player.velocity = Vector3.ZERO
		player.diving = true
		await t._frames(5)
		player.breath.left = WS.BREATH_SECONDS * WS.BREATH_LOW - 0.1
		await t._frames(3)
		if under:
			t.check(not player.can_surface() and hud.hint_text() == Hud.BREATH_LOW_STUCK_TEXT and hud.hint()[0]["keys"].is_empty(), "sous le radeau, le souffle court : chercher un passage, pas Espace (« %s »)" % hud.hint_text())
			player.breath.left = 0.0
			var y := player.global_position.y
			await t._frames(60)
			t.check(hud.hint_text() == Hud.BREATH_STUCK_TEXT and absf(player.global_position.y - y) < 0.1, "à bout de souffle : il ne pousse pas contre le pont (« %s », %.2f)" % [hud.hint_text(), player.global_position.y - y])
		else:
			t.check(player.can_surface() and hud.hint_text().contains(Hud.BREATH_LOW_TEXT) and hud.hint()[0]["keys"] == ["jump"], "à l'eau libre : Espace, remonter respirer (« %s »)" % hud.hint_text())
		player.breath.refill()


## La pause, seul et à deux ; le mode photo dans les deux préréglages ; le souffle entamé ne
## suit pas d'un lieu à l'autre.
func _test_held_breath() -> void:
	for preset: String in [WS.RULES_DEFAULT, WS.RULES_VOYAGE]:
		t._cleanup_test_world()
		var player: Player = await t._start_game(t.TEST_WORLD, preset)
		var game: Node = t._game
		var hud: Hud = game.hud
		var server: GameServer = game.server
		var sp := server.get_player(WS.SERVER_PEER_ID)
		var sea: Vector3 = v.open_sea(server.vehicles, 8.0)
		var deep := Vector3(sea.x + 0.5, WS.SEA_LEVEL - 6.0, sea.z + 0.5)
		var begin := func() -> void:
			t._teleport(player, deep)
			player.velocity = Vector3.ZERO
			player.diving = true
			await t._frames(5)
			player.breath.left = 30.0
			sp.breath.left = 30.0
		var voyage := preset == WS.RULES_VOYAGE
		var name := "Voyage" if voyage else "Balade"
		player.flying = true
		t._teleport(player, deep + Vector3(0, 10, 0))
		await t._frames(5)
		player.flying = false
		await begin.call()
		t.check(hud._piste_line.visible == false, "%s : la tête sous l'eau, la piste se tait" % name)
		await t._frames(60)
		t.check(player.breath.left < 29.5 and (sp.breath.left < 29.5) == voyage, "%s : le souffle passe (%.1f, %.1f)" % [name, player.breath.left, sp.breath.left])
		# En pause, seul.
		hud.open_pause()
		await t._frames(5)
		var mine := player.breath.left
		var theirs := sp.breath.left
		var y := player.global_position.y
		await t._frames(90)
		t.check(player.breath.left == mine and sp.breath.left == theirs and absf(player.global_position.y - y) < 0.05 and server.breath_held,
			"%s, en pause, seul : rien ne baisse, d'aucun côté, et il reste où il est (%.2f, %.2f)" % [name, player.breath.left, sp.breath.left])
		# Un invité entre : le monde continue.
		var guest := ServerPlayer.new(77, "Zoé", "")
		guest.position = server.spawn_point
		server.process_mode = Node.PROCESS_MODE_DISABLED # rien ne part vers lui : il n'est pas là
		server.players[77] = guest
		await t._frames(120)
		t.check(not server.breath_held and player.breath.left < mine and player.global_position.y > y + 1.5, "%s, en pause, à deux : il remonte tout seul (%.1f)" % [name, player.global_position.y])
		server.players.erase(77)
		server.process_mode = Node.PROCESS_MODE_INHERIT
		hud.close_pause()
		await t._frames(3)
		t.check(not player.paused, "la pause se ferme")
		# Le sac, lui, n'arrête rien.
		await begin.call()
		hud.open_bag()
		await t._frames(60)
		t.check(player.breath.left < 29.5, "%s, le sac ouvert : le souffle passe" % name)
		hud.bag_panel.close_bag()
		# Le mode photo.
		await begin.call()
		player.camera_rig.enter_photo()
		await t._frames(60)
		t.check(player.is_photo_mode() and (player.breath.left < 29.5) == voyage, "%s, mode photo : %s (%.1f)" % [name, "il passe" if voyage else "il est retenu", player.breath.left])
		player.breath.left = WS.BREATH_SECONDS * WS.BREATH_LOW - 0.1
		await t._frames(5)
		t.check(player.is_photo_mode() != voyage, "%s, le souffle court : %s" % [name, "le jeu revient" if voyage else "la photo reste"])
		if voyage:
			t.check(hud.hint_text().contains(Hud.BREATH_LOW_TEXT), "et l'aide le dit (« %s »)" % hud.hint_text())
			player.camera_rig.enter_photo()
			t.check(not player.is_photo_mode(), "et la photo attendra l'air")
		player.camera_rig.leave_photo()
		if voyage: # l'eau n'est pas une chute
			var said := func() -> bool: return hud._notifications.get_children().any(func(l: Label) -> bool: return l.text == game.HURT_NOTICE)
			for cause: String in [Body.CAUSE_BREATH, Body.CAUSE_FALL]:
				game.receive_body({"health": sp.body.health, "appetite": sp.body.appetite, "cause": cause})
				t.check(said.call() == (cause == Body.CAUSE_FALL), "des forces perdues (%s) : « %s » %s" % [cause, game.HURT_NOTICE, "se dit" if cause == Body.CAUSE_FALL else "ne se dit pas"])
			t.check(hud._hurt_veil.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "le voile du coup, une petite image étirée : lissé, sans carreaux")
		# H, et un passage : tout son souffle, des deux côtés.
		await begin.call()
		player.breath.left = 5.0
		sp.breath.left = 5.0
		player.go_home()
		await t._frames(5)
		t.check(player.breath.is_full() and sp.breath.is_full(), "%s, H : tout son souffle, des deux côtés" % name)
		player.breath.left = 5.0
		sp.breath.left = 5.0
		sp.position = server.spawn_point
		sp.start_tracking(Time.get_ticks_msec())
		game.receive_teleport(server.spawn_point, 0, Vector3.ZERO)
		t.check(player.breath.is_full() and sp.breath.is_full(), "%s, d'une pierre à l'autre aussi" % name)
		t._stop_game()
