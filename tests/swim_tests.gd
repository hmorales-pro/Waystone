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
	t._test("à la nage : ce que les autres en voient, et ses mains", _test_seen)
	t._test("à la nage : à bout de souffle en Voyage, des forces doucement, jamais plus", _test_out_of_breath)
	await t._test_async("à la nage, en partie : se hisser, plonger, un ami à la barre", _test_play)
	await t._test_async("à la nage, en partie, en cubes", _test_play.bind(false))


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
	player.breath.left = 0.1
	await t._frames(240)
	t.check(absf(player.global_position.y - open.y) < 0.1 and not player.breath.is_out(), "à bout de souffle, il remonte seul (%.1f)" % player.global_position.y)
	player.head.rotation.x = 0.0
	t._stop_game()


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
	data.driver_peer = 4242
	data.owner_key = "ami"
	raft.owner_name = "Ami"
	raft.driver_peer = 4242
	t._teleport(player, side.call())
	await t._frames(3)
	t.check(player.nearest_raft() == null and player.raft_to_board() == raft, "un ami tient la barre : E dit de monter")
	player.interact()
	await t._frames(60)
	t.check(player.raft_under() == raft and player.driving_raft == null, "et il est à bord")
	data.driver_peer = 0
