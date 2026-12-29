extends RefCounted
## Tests de la houle, du courant et de l'ancre (essai), appelés par tests/run_tests.gd dont
## ils emploient les outils (`t`), avec la mer d'essai de tests/vehicle_tests.gd (`v`).

const DT := 1.0 / 60.0

var t: Object
var v: Object


func _init(tests: Object) -> void:
	t = tests
	v = load("res://tests/vehicle_tests.gd").new(tests)


func run() -> void:
	t._test("houle : pure, bornée, sans saut, une grande maison bouge moins", _test_swell)
	t._test("courant : longe les rives, jamais dedans, plus lent qu'un nageur", _test_current)
	t._test("ancre : arrêté il mouille, en route il file, seul il mouille", _test_anchor)
	await t._test_async("radeau à la dérive en partie : l'aide de la barre, l'ancre, le voyage", _test_drift_play)


func _test_swell() -> void:
	var wind := Vector2(0.6, 0.5)
	t.check(Swell.waves(12.0, wind) == Swell.waves(12.0, wind) and Swell.waves(12.0, wind).size() == Swell.SHOWN, "même instant, mêmes vagues")
	var loop := true
	for w in Swell.WAVES:
		loop = loop and is_equal_approx(w.z, roundf(w.z))
	t.check(loop and Swell.WAVES.size() == 8, "chaque vague fait un nombre entier de tours par cycle")
	var small := RaftShape.original()
	var house := RaftShape.of(v.house())
	var most := {small: 0.0, house: 0.0}
	var lean := {small: 0.0, house: 0.0}
	var corner := 0.0
	var jump := 0.0
	for turn in 16:
		var w := Vector2.from_angle(turn * TAU / 16.0)
		for shape: RaftShape in [small, house]:
			var last := Transform3D.IDENTITY
			for i in 400:
				var s := Swell.under(shape, Transform3D(Basis.IDENTITY, Vector3(300, 63.65, 400)), Swell.waves(i * 0.1, w))
				most[shape] = maxf(most[shape], absf((s * Vector3(0.5, 0, 0)).y))
				lean[shape] = maxf(lean[shape], rad_to_deg(s.basis.y.angle_to(Vector3.UP)))
				for c: Vector2 in [shape.deck.position, shape.deck.end, Vector2(shape.deck.position.x, shape.deck.end.y), Vector2(shape.deck.end.x, shape.deck.position.y)]:
					corner = maxf(corner, absf((s * Vector3(c.x, 0, c.y)).y))
				if i > 0:
					jump = maxf(jump, (s * Vector3(0, 0, 0)).distance_to(last * Vector3(0, 0, 0)))
				last = s
	t.check(corner <= WS.SWELL_HULL_MAX + 0.01 and WS.SWELL_HULL_MAX < WS.RAFT_DRAFT - 0.1, "aucun coin ne sort de l'eau ni ne plonge (%.2f bloc)" % corner)
	t.check(most[house] < most[small] and lean[house] < lean[small] and lean[small] < 3.0 and lean[small] > 0.8,
		"un simple pont monte de %.2f et penche de %.1f° au plus, une maison de %.2f et %.1f°" % [most[small], lean[small], most[house], lean[house]])
	t.check(jump < 0.03, "sans à-coup (%.3f bloc en un dixième de seconde)" % jump)
	t.check(Swell.under(small, Transform3D.IDENTITY, Swell.waves(3.0, wind), Swell.calm_at(-1.0)).is_equal_approx(Transform3D.IDENTITY), "échoué, il ne bouge pas")
	# L'horloge : une nuit qui passe d'un coup ne l'emballe pas.
	var now := 10.0
	var speed := 0.0
	for i in 600:
		var next := Swell.clock(now, 0.9 if i < 100 else 1.27, DT)
		speed = maxf(speed, absf((next - now) / DT - 1.0))
		now = next
	t.check(speed <= WS.SWELL_CATCHUP + 0.001, "elle rattrape l'heure du monde en douceur (%.2f)" % speed)


func _test_current() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var c := Current.new(shape)
	t.check(c.at(500.5, 700.5, 0.4) == Current.new(shape).at(500.5, 700.5, 0.4), "même lieu, même heure, même courant")
	var fast := 0.0
	var into := 0
	var seen := 0
	for x in range(40, WS.WORLD_SIZE - 40, 26):
		for z in range(40, WS.WORLD_SIZE - 40, 26):
			if c.depth(x, z) < WS.CURRENT_LEAST_DEPTH + 1.0:
				continue
			var w := c.at(x, z, 0.4)
			fast = maxf(fast, w.length())
			# Tout près d'une rive : en suivant le courant, on n'y touche pas.
			if c.depth(x, z) < 6.0 and w.length() > 0.0:
				seen += 1
				var p := Vector2(x, z)
				for i in 60:
					p += c.at(p.x, p.y, 0.4) * 1.0
				into += int(c.depth(p.x, p.y) < WS.CURRENT_LEAST_DEPTH - 1.0)
	t.check(fast <= WS.CURRENT_SPEED + 0.001 and WS.CURRENT_SPEED < WS.PLAYER_WALK_SPEED * WS.SWIM_SPEED_FACTOR / 2.0, "au plus %.2f bloc/s" % fast)
	var back := Vector2(30.0, 1000.0)
	for i in 200:
		back += c.at(back.x, back.y, 0.4)
	t.check(back.x > WS.CURRENT_EDGE.x - 2.0, "mené tout au bord du monde, il en revient (%.0f)" % back.x)
	t.check(seen > 20 and into <= seen / 20, "le long des rives, %d fois sur %d il y mène" % [into, seen])


func _test_anchor() -> void:
	var vm := VehicleManager.new(null)
	vm.waters = v.Sea.new()
	var r: VehicleManager.RaftData = v._raft(vm, 1, Raft.make_structure().get_blocks(), v.OFFING)
	r.driver_peer = 0
	r.anchored = VehicleManager.RaftData.new().anchored
	t.check(r.anchored and r.state()[5] == Raft.Pace.REST, "un radeau est à l'ancre tant qu'on n'a rien fait")
	var home := r.position
	for i in 600:
		vm.step(DT, 1000 + i * 16)
	t.check(r.position == home, "à l'ancre, il ne bouge pas d'un doigt")
	# Lâché en route, il file ; quelqu'un est à bord.
	r.driver_peer = 5
	r.speed = 4.0
	vm.stop_driving(5)
	vm.aboard = {1: true}
	t.check(not r.anchored and r.state()[5] == Raft.Pace.DRIFT, "la barre lâchée en route : il file")
	var fast := 0.0
	var from := r.position
	for i in 600:
		var was := r.position
		vm.step(DT, 20000 + i * 16)
		if i > 400:
			fast = maxf(fast, was.distance_to(r.position) / DT)
	t.check(from.distance_to(r.position) > 4.0 and fast <= WS.CURRENT_SPEED + 0.001 and not r.anchored, "il prend le pas du courant (%.2f bloc/s)" % fast)
	# Plus personne à bord : l'ancre tombe.
	vm.aboard = {}
	for i in int(WS.DRIFT_ALONE / DT) + 5:
		vm.step(DT, 40000 + i * 16)
	from = r.position
	for i in 300:
		vm.step(DT, 60000 + i * 16)
	t.check(r.anchored and r.position == from and vm.moored.size() == 1 and vm.moored[0][1] == "", "plus personne à bord : il mouille, sans rien dire")
	# La base d'un autre devant lui : il la contourne, sans y entrer.
	r.anchored = false
	r.flow = Vector2(0.0, -WS.CURRENT_SPEED)
	r.stream = r.flow
	r.look = 0.0
	vm.aboard = {1: true}
	var north := r.position.z - 8.0
	vm.kept = func(_r: VehicleManager.RaftData, _x: float, z: float) -> bool: return z < north
	var inside := false
	for i in 3000:
		vm.step(DT, 80000 + i * 16)
		inside = inside or r.position.z < north
	t.check(not inside and r.position.z < from.z - 2.0, "il n'entre pas chez quelqu'un (%.1f)" % (r.position.z - north))
	vm.kept = Callable()
	# Lâché arrêté : l'ancre.
	r.driver_peer = 5
	r.anchored = false
	r.speed = 0.2
	vm.stop_driving(5)
	t.check(r.anchored, "la barre lâchée à l'arrêt : à l'ancre")
	vm.rafts.clear()


func _test_drift_play() -> void:
	if not await t._start_game():
		return
	var game: Node = t._game
	var player: Player = game.local_player
	var server: GameServer = game.server
	var me := WS.SERVER_PEER_ID
	var center: Variant = v.open_sea(server.vehicles, 60.0)
	player.flying = true
	t._teleport(player, center + Vector3(0, 1, 0))
	server.handle_summon_raft(me, center, 0.0)
	var raft: Raft = game.rafts.values()[0]
	var r := server.vehicles.get_raft(raft.raft_id)
	player.flying = false
	t._teleport(player, raft.global_transform * Vector3(0.0, 1.05, 0.9))
	await t._frames(20)
	t.check(raft.is_moored() and r.anchored, "appelé, il est à l'ancre")
	server.handle_drive(me, raft.raft_id)
	await t._frames(10)
	t.check(game.hud.hint_text().contains(Hud.HELM_MOOR), "à la barre, arrêté : « %s »" % game.hud.hint_text())
	Input.action_press("move_forward")
	for i in 90:
		await t.physics_frame
	t.check(game.hud.hint_text().contains(Hud.HELM_DRIFT), "en route : « %s »" % game.hud.hint_text())
	server.request_stop_driving()
	Input.action_release("move_forward")
	for i in 180:
		await t.physics_frame
	var from: Vector3 = r.position
	var stood := raft.global_transform.affine_inverse() * player.global_position
	for i in 300:
		await t.physics_frame
	var stands := raft.global_transform.affine_inverse() * player.global_position
	t.check(raft.pace == Raft.Pace.DRIFT and r.position.distance_to(from) > 2.0 and r.position.distance_to(from) < 4.0, "il file : %.1f blocs en cinq secondes" % r.position.distance_to(from))
	t.check(stands.distance_to(stood) < 0.05 and server.get_player(me).raft_id == raft.raft_id, "debout à bord, on va avec lui sans glisser (%.3f)" % stands.distance_to(stood))
	var sea: ShaderMaterial = VisualSettings.allure().matiere_eau()
	var drawn: Variant = sea.get_shader_parameter("radeaux_vitesse")
	t.check(drawn is PackedVector2Array and (drawn as PackedVector2Array).size() == 4 and (drawn[0] as Vector2).distance_to(r.flow) < r.flow.length() * 0.3,
		"l'eau sait où il va vraiment (%s pour %s)" % [drawn, r.flow])
	# Il s'en va à la nage : l'ancre tombe, le radeau l'attend.
	t._teleport(player, r.position + Vector3(6.0, 0.2, 0.0))
	for i in 180:
		await t.physics_frame
	from = r.position
	for i in 60:
		await t.physics_frame
	t.check(r.anchored and raft.is_moored() and r.position == from, "descendu : il jette l'ancre et attend")
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()
