extends RefCounted
## Tests de la houle, du courant et de l'ancre (essai), appelés par tests/run_tests.gd dont
## ils emploient les outils (`t`), avec la mer d'essai de tests/vehicle_tests.gd (`v`).

const DT := 1.0 / 60.0

## Un courant d'essai : vers le nord, toujours, quoi qu'il y ait devant.
class North extends Current:
	func _init() -> void:
		super(WorldShape.new(1))

	func at(_x: float, _z: float, _time: float) -> Vector2:
		return Vector2(0.0, -WS.CURRENT_SPEED)


## Le même, vers le sud.
class South extends Current:
	func _init() -> void:
		super(WorldShape.new(1))

	func at(_x: float, _z: float, _time: float) -> Vector2:
		return Vector2(0.0, WS.CURRENT_SPEED)


const ALL_ABOARD := [5, 6, 7]
const SHORE := "L'ancre est jetée : la rive est tout près."

var t: Object
var v: Object
var b: Object


func _init(tests: Object) -> void:
	t = tests
	b = load("res://tests/raft_build_tests.gd").new(tests)
	v = b.v


func run() -> void:
	t._test("houle : pure, bornée, sans saut, une grande maison bouge moins", _test_swell)
	t._test("courant : longe les rives, jamais dedans, plus lent qu'un nageur", _test_current)
	t._test("ancre : arrêté il mouille, en route il file, seul il mouille", _test_anchor)
	t._test("ancre et courant : lâcher la barre, ligne par ligne, et ce qui se dit", _test_let_go)
	t._test("ancre et courant : à l'eau, plus personne, la nuit, H, évanoui, parti", _test_who_leaves)
	t._test("ancre et courant : la rive, la base d'un autre, un autre radeau", _test_in_the_way)
	t._test("ancre et courant : la base d'un autre, par ses côtés et ses coins, la coque entière", _test_zone_corners)
	t._test("ancre et courant : lâché chez un autre, il en sort et n'y revient pas", _test_leaves_zone)
	t._test("ancre et courant : bâtir pendant la dérive", _test_build_adrift)
	t._test("ancre et courant : sauvé en filant, rouvert à l'ancre, le fichier d'avant", _test_saved_adrift)
	await t._test_async("radeau à la dérive en partie : l'aide de la barre, l'ancre, le voyage", _test_drift_play)
	await t._test_async("radeau en partie : lâcher la barre en avançant, la touche encore tenue, sans tomber à l'eau", _test_key_still_held)
	await t._test_async("ancre en partie, en cubes : elle se voit aussi", _test_anchor_cubes)
	await t._test_async("houle en partie : l'horizon droit, l'option, se hisser au creux et à la crête", _test_swell_play)
	t._test("houle au choix : douce, plus forte ou aucune ; jamais l'eau sur le pont, quelle que soit la forme", _test_swell_choices)
	await t._test_async("houle au choix, en partie : le bouton de la pause, le profil, sans à-coup, l'ancre", _test_swell_button)


func _test_swell() -> void:
	var wind := Vector2(0.6, 0.5)
	t.check(Swell.waves(12.0, wind) == Swell.waves(12.0, wind) and Swell.waves(12.0, wind).size() == Swell.SHOWN, "même instant, mêmes vagues")
	# Une autre force (tools/houle.gd --hauteur) : les mêmes vagues, et le même plafond.
	var strong := Swell.waves(12.0, wind, 0.16 / WS.SWELL_HEIGHT)
	t.check(range(strong.size()).all(func(i: int) -> bool: return Vector3(strong[i].x, strong[i].y, strong[i].z) == Vector3(Swell.waves(12.0, wind)[i].x, Swell.waves(12.0, wind)[i].y, Swell.waves(12.0, wind)[i].z) \
			and is_equal_approx(strong[i].w * WS.SWELL_HEIGHT, Swell.waves(12.0, wind)[i].w * 0.16)), "plus forte : plus haute, et rien d'autre")
	var high := 0.0
	for i in 400:
		var s := Swell.under(RaftShape.original(), Transform3D(Basis.IDENTITY, Vector3(300, 63.65, 400)), Swell.waves(i * 0.45, wind, 0.16 / WS.SWELL_HEIGHT))
		for c: Vector2 in [RaftShape.original().deck.position, RaftShape.original().deck.end]:
			high = maxf(high, absf((s * Vector3(c.x, 0, c.y)).y))
	t.check(high <= WS.SWELL_HULL_MAX + 0.01, "plus forte aussi, aucun coin ne sort de l'eau (%.2f)" % high)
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
	vm.aboard = {1: true}
	vm.stop_driving(5, true)
	t.check(not r.anchored and r.state()[5] == Raft.Pace.DRIFT and vm.moored.is_empty(), "la barre lâchée en avançant, pour filer : il file")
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
	var zone := Rect2(r.position.x - 60.0, north - 60.0, 120.0, 60.0)
	vm.kept = func(_r: VehicleManager.RaftData) -> Array[Rect2]: return [zone]
	var before := vm._zone_gap(r, r.position, zone)
	var least := INF
	for i in 3000:
		vm.step(DT, 80000 + i * 16)
		least = minf(least, vm._zone_gap(r, r.position, zone))
	t.check(least >= 0.0 and least < before - 1.5 and not r.anchored, "il n'entre pas chez quelqu'un, et file encore (au plus près : %.1f, parti de %.1f)" % [least, before])
	vm.kept = Callable()
	# Lâché arrêté, ou en route sans vouloir filer : l'ancre, et elle le freine.
	for speed: float in [0.0, 4.0, -2.0]:
		r.driver_peer = 5
		r.anchored = false
		r.speed = speed
		vm.stop_driving(5)
		from = r.position
		for i in 120:
			vm.step(DT, 200000 + i * 16)
		var slid := from.distance_to(r.position)
		t.check(r.anchored and r.speed == 0.0 and slid <= speed * speed / (2.0 * WS.RAFT_ACCELERATION) + 0.1, "l'ancre à %.0f blocs/s : arrêté en %.1f blocs" % [speed, slid])
	# Personne à bord : pas même sur son élan.
	vm.aboard = {}
	r.driver_peer = 5
	r.speed = 4.0
	vm.stop_driving(5)
	from = r.position
	vm.step(DT, 300000)
	t.check(r.anchored and r.position == from, "lâché sans plus personne à bord : il ne bouge plus d'un doigt")
	vm.rafts.clear()


# --- Le tableau, ligne par ligne ---------------------------------------------------------

## Au large, dans une eau où rien ne gêne : le radeau de Tom, et Tom, Lina et Max à bord.
## [serveur, radeau, ce que le serveur envoie].
func _crew(cells := {}) -> Array:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	var vm := server.vehicles
	var at: Vector3 = v.open_sea(vm, 60.0)
	vm.waters = v.Sea.new()
	var r: VehicleManager.RaftData = v._raft(vm, 1, cells, at)
	r.owner_key = Nickname.key_of("Tom")
	r.owner_name = "Tom"
	r.driver_peer = 0
	var log: Object = t._give_stub_game(server)
	var n := 0
	for nick: String in ["Tom", "Lina", "Max"]:
		b._sailor(server, ALL_ABOARD[n], nick, Vector3(n - 0.5, 1.0, 0.5))
		n += 1
	return [server, r, log]


## Tom, à la barre à `speed` blocs/s, la lâche ; `drift` : pour se laisser porter.
func _let_go(server: GameServer, r: VehicleManager.RaftData, speed: float, drift := true) -> void:
	r.driver_peer = 5
	r.anchored = false
	r.speed = speed
	server.handle_stop_driving(5, drift)


func _run_for(server: GameServer, seconds: float) -> void:
	for i in int(seconds / DT):
		server._physics_process(DT)


## Ce qui s'est dit de l'ancre et du courant depuis le dernier appel : joueur -> textes.
func _said(log: Object) -> Dictionary:
	var out := {}
	for c: Dictionary in log.take():
		if c["method"] == "receive_message" and (str(c["args"][0]).begins_with("L'ancre") or str(c["args"][0]) == GameServer.DRIFTING_TEXT):
			out.get_or_add(c["peer"], []).append(c["args"][0])
	return out


## `text` dit à chacun de ces joueurs, une fois, et rien d'autre.
func _all_told(said: Dictionary, text: String, who: Array = ALL_ABOARD) -> bool:
	return said.size() == who.size() and who.all(func(id: int) -> bool: return said.get(id) == [text])


## Le rapport d'un joueur : `raft_id` 0, il n'est à bord de rien.
func _report(server: GameServer, id: int, at: Vector3, raft_id := 0, local := Vector3.ZERO) -> void:
	server.get_player(id).position = at # venu là de lui-même
	server.handle_report_position(id, at, 0.0, 0.0, raft_id, local)


func _test_let_go() -> void:
	var all := _crew()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var tom := server.get_player(5)
	# Quelqu'un ailleurs, qui n'a rien à entendre.
	var far := ServerPlayer.new(8, "Zoé", "")
	far.position = server.spawn_point
	server.players[8] = far
	_let_go(server, r, 0.0, false)
	var from := r.position
	_run_for(server, 3.0)
	t.check(r.anchored and r.state()[5] == Raft.Pace.REST and r.position == from and _said(log).is_empty(), "lâcher sans avancer : l'ancre, rien à dire")
	_let_go(server, r, 4.0, false)
	_run_for(server, 3.0)
	t.check(r.anchored and _said(log).is_empty() and not tom.journal.has(Journal.SAVOIR_FAIRE, Journal.DRIFT), "en route, sans la touche avancer : l'ancre aussi")
	_let_go(server, r, 4.0)
	from = r.position
	_run_for(server, 6.0)
	var told := _said(log)
	t.check(not r.anchored and r.state()[5] == Raft.Pace.DRIFT and r.position.distance_to(from) > 3.0, "lâcher en avançant : le courant l'emmène (%.1f blocs)" % r.position.distance_to(from))
	t.check(_all_told(told, "Le radeau file avec le courant."), "dit une fois à tous ceux qui sont à bord, à eux seuls (%s)" % told)
	t.check(tom.journal.has(Journal.SAVOIR_FAIRE, Journal.DRIFT) and not server.get_player(6).journal.has(Journal.SAVOIR_FAIRE, Journal.DRIFT), "carnet de Tom : « Au fil de l'eau »")
	# Reprendre la barre le fait repartir, sur l'élan qu'il a.
	tom.position = Raft.transform_at(r.position, r.yaw) * r.shape.seat
	t.check(server.handle_drive(5, 1) == "" and r.driver_peer == 5 and absf(r.speed) <= WS.CURRENT_SPEED + 0.01, "la barre reprise en route")
	r.anchored = true
	r.driver_peer = 5
	r.speed = 0.0
	from = r.position
	for i in 60:
		server.vehicles.set_input(5, 1.0, 0.0, Time.get_ticks_msec())
		server._physics_process(DT)
	t.check(r.position.distance_to(from) > 0.8, "à l'ancre, prendre la barre et avancer suffit à repartir")
	# « drift » demandé contre une rive : l'ancre tout de suite, et la raison.
	log.take()
	for speed: float in [0.6, 2.0, 5.0]:
		var sea: RaftWaters = server.vehicles.waters
		r.yaw = 0.0
		var wall := floori(r.position.z + r.shape.deck.position.y - 2.5)
		_rocks(sea, r, func(_x: int, z: int) -> bool: return z == wall)
		_let_go(server, r, speed)
		t.check(r.anchored, "contre une rive, à %.1f : l'ancre tout de suite" % speed)
		_run_for(server, 3.0)
		told = _said(log)
		t.check(_all_told(told, SHORE) and sea.fits(r.shape, r.position, r.yaw, false), "et c'est dit : %s" % told)
		_rocks(sea, r, Callable())
	# Il demande à filer, mais n'avance pas : l'ancre.
	for speed: float in [0.0, -2.0]:
		_let_go(server, r, speed)
		_run_for(server, 1.0)
		t.check(r.anchored, "« drift » à %.0f bloc/s : l'ancre" % speed)
	log.take()
	# Une demande de quelqu'un qui ne tient pas la barre ne touche à rien.
	r.driver_peer = 6
	server.handle_stop_driving(5, true)
	t.check(r.driver_peer == 6 and _said(log).is_empty(), "qui n'a pas la barre ne la lâche pas")
	b._close(server)


## Des rochers autour de `r`, là où `where` le dit (Callable() : plus aucun).
func _rocks(sea: RaftWaters, r: VehicleManager.RaftData, where: Callable) -> void:
	sea.rocks = {}
	if where.is_valid():
		for x in range(floori(r.position.x) - 24, floori(r.position.x) + 25):
			for z in range(floori(r.position.z) - 24, floori(r.position.z) + 25):
				if where.call(x, z):
					sea.rocks[Vector2i(x, z)] = 0
	sea._known.clear()
	sea.version += 1


func _test_who_leaves() -> void:
	var all := _crew()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var water := func() -> Vector3: return Vector3(r.position.x + 4.0, WS.SEA_LEVEL - 1.2, r.position.z)
	var board := func(id: int, local: Vector3) -> void: _report(server, id, Raft.transform_at(r.position, r.yaw) * local, 1, local)
	var lina := Vector3(0.5, 1.0, 0.5)
	# Lina saute à l'eau pendant qu'il file.
	board.call(6, lina)
	_let_go(server, r, 3.0)
	_run_for(server, 2.0)
	log.take()
	_report(server, 6, water.call() + Vector3(0, 3.0, 0)) # d'abord en l'air
	server._physics_process(DT)
	t.check(not r.anchored and _said(log).is_empty(), "en l'air : rien encore")
	_report(server, 6, water.call())
	_run_for(server, 2.0)
	var told := _said(log)
	t.check(r.anchored and told == {5: ["L'ancre est jetée : Lina est à l'eau."], 7: ["L'ancre est jetée : Lina est à l'eau."], 6: ["L'ancre est jetée : tu es à l'eau."]},
		"quelqu'un à l'eau : l'ancre, dite à bord et à elle (%s)" % told)
	# Elle nage déjà quand il repart : il ne l'attend plus.
	_let_go(server, r, 3.0)
	_report(server, 6, water.call())
	_run_for(server, 1.0)
	t.check(not r.anchored and _all_told(_said(log), GameServer.DRIFTING_TEXT, [5, 7]), "elle nageait déjà : il peut filer")
	# Descendue sur la terre ferme : il file toujours. À la barre, il va où l'on veut.
	board.call(6, lina)
	_report(server, 6, server.spawn_point)
	_run_for(server, 0.5)
	t.check(not r.anchored and _said(log).is_empty(), "descendue à terre : rien")
	board.call(6, lina)
	r.driver_peer = 7
	_report(server, 6, water.call())
	_run_for(server, 0.5)
	t.check(not r.anchored and r.driver_peer == 7 and _said(log).is_empty(), "quelqu'un barre : à lui de voir")
	r.driver_peer = 0
	# Plus personne à bord depuis 1,5 s.
	board.call(6, lina)
	_let_go(server, r, 3.0)
	log.take()
	for id: int in ALL_ABOARD:
		server.get_player(id).set_raft_position(0, Vector3.ZERO)
	_run_for(server, WS.DRIFT_ALONE - 0.2)
	t.check(not r.anchored, "descendus à l'instant : il file encore un peu")
	_run_for(server, 0.4)
	var from := r.position
	_run_for(server, 2.0)
	t.check(WS.DRIFT_ALONE == 1.5 and r.anchored and r.position == from and _said(log).is_empty(), "plus personne depuis 1,5 s : l'ancre, et rien à dire")
	# La nuit passe en dormant.
	for id: int in ALL_ABOARD:
		board.call(id, Vector3(0.5, 1.0, 0.0))
	_let_go(server, r, 3.0)
	_run_for(server, 2.0)
	log.take()
	from = r.position
	server.night_keeper.pass_night()
	_run_for(server, 2.0)
	t.check(r.anchored and r.position.distance_to(from) < 0.2 and _all_told(_said(log), "L'ancre est jetée : tu dormais."), "la nuit passée en dormant : l'ancre, et on le dit")
	server.night_keeper.pass_night()
	_run_for(server, 0.1)
	t.check(_said(log).is_empty(), "déjà à l'ancre : rien à dire")
	# Le barreur s'en va en route : H, évanoui, déconnecté. L'ancre, sans un mot.
	for how: String in ["H", "évanoui", "éloigné", "déconnecté"]:
		board.call(5, r.shape.seat)
		r.driver_peer = 5
		r.anchored = false
		r.speed = 4.0
		log.take()
		match how:
			"H":
				server.handle_go_home(5)
			"évanoui":
				server.get_player(5).body = Body.new()
				server._faint(server.get_player(5))
			"éloigné":
				server._release_helm(r, "tu t'es éloigné du radeau")
			"déconnecté":
				server._remove_player(5)
		from = r.position
		_run_for(server, 3.0)
		t.check(r.anchored and r.driver_peer == 0 and r.position.distance_to(from) < 4.0 and _said(log).is_empty(), "barreur %s : l'ancre, sans un mot (%.1f blocs)" % [how, r.position.distance_to(from)])
	# Un départ décidé par le serveur n'est pas une chute à l'eau.
	board.call(6, lina)
	r.driver_peer = 7
	r.anchored = false
	r.speed = 4.0
	server.handle_stop_driving(7, true)
	server.handle_go_home(6)
	log.take()
	_report(server, 6, water.call())
	_run_for(server, 0.5)
	t.check(not r.anchored and _said(log).is_empty(), "rentrée par H : le radeau ne la cherche pas")
	b._close(server)


## À la dérive vers quelque chose : il s'en écarte, ou mouille et le dit ; jamais dedans.
func _test_in_the_way() -> void:
	for cells: Dictionary in [{}, v.house()]:
		var all := _crew(cells)
		var server: GameServer = all[0]
		var vm := server.vehicles
		var r: VehicleManager.RaftData = all[1]
		var log: Object = all[2]
		var sea: RaftWaters = vm.waters
		vm.current = North.new()
		var home := r.position
		var what := "une maison" if not cells.is_empty() else "un simple pont"
		var size := ceili(maxf(r.shape.deck.size.x, r.shape.deck.size.y))
		for case: String in ["cap", "anse", "chez Zoé", "radeau"]:
			r.position = home
			r.yaw = 0.0
			sea.rocks = {}
			sea._known.clear()
			vm.kept = Callable()
			vm.rafts.erase(2)
			var ahead := home.z - size - 6.0
			match case:
				"cap": # il peut le contourner
					_rocks(sea, r, func(x: int, z: int) -> bool: return z < ahead and x > home.x - 1.0)
				"anse": # fermée de trois côtés
					_rocks(sea, r, func(x: int, z: int) -> bool: return z < ahead or absf(x + 0.5 - home.x) > size * 0.5 + 2.0)
				"chez Zoé":
					vm.kept = func(_r: VehicleManager.RaftData) -> Array[Rect2]: return [Rect2(home.x - 60.0, ahead - 60.0, 120.0, 60.0)]
				"radeau":
					var other: VehicleManager.RaftData = v._raft(vm, 2, {}, home + Vector3(0, 0, ahead - home.z - 2.0))
					other.driver_peer = 0
			_let_go(server, r, 0.6)
			log.take()
			# Coin contre coin, hull_gap compte un peu moins que l'écart vrai (0,7 fois, au pire).
			var inside := ""
			for i in int(90.0 / DT):
				server._physics_process(DT)
				if r.anchored:
					break
				if inside.is_empty():
					if not sea.fits(r.shape, r.position, r.yaw, false):
						inside = "la rive"
					elif vm.rafts.has(2) and RaftShape.hull_gap(r.shape.hull, r.plan(), vm.rafts[2].shape.hull, vm.rafts[2].plan()) < WS.RAFT_HULL_MARGIN * 0.6:
						inside = "l'autre radeau"
					elif vm.kept.is_valid() and vm._zone_gap(r, r.position, vm.kept.call(r)[0]) < 0.0:
						inside = "la base"
					if not inside.is_empty():
						inside = "dans %s en %s, cap %.2f, après %.1f s" % [inside, r.position - home, r.yaw, i * DT]
			server._physics_process(DT)
			var told := _said(log)
			var gone := r.position.distance_to(home)
			t.check(inside.is_empty() and gone > 1.0 and (_all_told(told, SHORE) if r.anchored else told.is_empty()),
				"%s, %s : jamais dedans, %s (%.0f blocs faits) %s %s" % [case, what, "l'ancre est jetée" if r.anchored else "il s'en écarte", gone, told, inside])
			if case == "anse":
				t.check(r.anchored, "au fond d'une anse, %s mouille" % what)
			# De là, la barre reprise, il s'en va : jamais pris.
			r.driver_peer = 5
			r.speed = 0.0
			var there := r.position
			for i in 240:
				vm.set_input(5, -1.0, 0.0, Time.get_ticks_msec())
				vm.step(DT, Time.get_ticks_msec())
			t.check(r.position.distance_to(there) > 0.5, "%s : il en repart à la barre" % case)
			r.driver_peer = 0
			r.anchored = true
		b._close(server)


## Vers le nord, la base de Zoé devant, prise de face, par un coin ou de biais : aucun bout de
## la coque n'y entre jamais, d'où qu'il vienne.
func _test_zone_corners() -> void:
	for cells: Dictionary in [{}, v.house()]:
		var all := _crew(cells)
		var server: GameServer = all[0]
		var vm := server.vehicles
		var r: VehicleManager.RaftData = all[1]
		vm.current = North.new()
		var zoe := ServerPlayer.new(99, "Zoé", "")
		server.players[99] = zoe
		var home := r.position
		var half := WS.BASE_ZONE_HALF + 0.5
		var hull := maxf(r.shape.hull.size.x, r.shape.hull.size.y)
		var least := INF
		var stopped := 0
		var worst := ""
		for yaw: float in [0.0, 0.7, PI / 2.0]:
			for aside: float in [0.0, half - 1.0, half, half + hull * 0.5 - 0.2, -half - hull * 0.5 + 0.5]:
				server.bases.bases.clear()
				server.bases.create(zoe, Vector3i(floori(home.x + aside), WS.SEA_LEVEL + 1, floori(home.z - half - hull - 4.0)))
				var zone: Rect2 = vm.kept.call(r)[0]
				r.position = home
				r.yaw = yaw
				_let_go(server, r, 0.6)
				r.flow = Vector2(0.0, -0.6)
				vm.aboard = {1: true}
				for i in int(70.0 / DT):
					vm.step(DT, i * 16)
					var gap := vm._zone_gap(r, r.position, zone)
					if gap < least:
						least = gap
						worst = "cap %.1f, à %.1f de côté, après %.0f s" % [yaw, aside, i * DT]
					if r.anchored:
						stopped += 1
						break
		t.check(least >= 0.0 and least < 2.0, "%s : au plus près, %.2f bloc de la base de Zoé (%s) ; %d fois à l'ancre" % ["une maison" if not cells.is_empty() else "un simple pont", least, worst, stopped])
		t.check(vm.kept.call(r).size() == 1 and server.bases.zones_of_others(zoe.key).is_empty(), "chez elle, elle va où elle veut")
		server.bases.bases.clear()
		b._close(server)


## Tom a mené son radeau chez Zoé et lâche la barre : le courant peut l'en faire sortir ; une
## fois dehors, c'est comme si l'on n'y était jamais entré.
func _test_leaves_zone() -> void:
	var all := _crew()
	var server: GameServer = all[0]
	var vm := server.vehicles
	var r: VehicleManager.RaftData = all[1]
	vm.current = North.new()
	var zone := Rect2(r.position.x - 20.0, r.position.z - 6.0, 40.0, 40.0)
	vm.kept = func(_r: VehicleManager.RaftData) -> Array[Rect2]: return [zone]
	_let_go(server, r, 0.6)
	_run_for(server, 20.0)
	t.check(not r.anchored and vm._zone_gap(r, r.position, zone) > 0.0 and r.leaves.is_empty(), "il en est sorti (%.1f blocs plus loin)" % vm._zone_gap(r, r.position, zone))
	# Le courant tourne : il le ramènerait chez elle.
	vm.current = South.new()
	var least := INF
	for i in int(60.0 / DT):
		vm.step(DT, i * 16)
		least = minf(least, vm._zone_gap(r, r.position, zone))
	t.check(least >= 0.0, "le courant tourné, il n'y revient pas (au plus près : %.2f)" % least)
	b._close(server)


func _test_build_adrift() -> void:
	var all := _crew()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var tom := server.get_player(5)
	_let_go(server, r, 3.0)
	_run_for(server, 4.0)
	var from := r.position
	var side := Vector3i(-1, 0, 0)
	t.check(server.handle_raft_place(5, 1, side, Blocks.PLANKS) == "" and r.shape.cells.has(side) and tom.inventory.get_count(Blocks.PLANKS) == 49, "une planche de plus pendant qu'il file")
	_run_for(server, 3.0)
	t.check(not r.anchored and r.position.distance_to(from) > 1.0, "il file toujours (%.1f blocs)" % r.position.distance_to(from))
	t.check(server.handle_raft_break(5, 1, side) == "" and not r.shape.cells.has(side) and tom.inventory.get_count(Blocks.PLANKS) == 50, "et elle se reprend")
	_run_for(server, 1.0)
	t.check(not r.anchored and server.vehicles.waters.fits(r.shape, r.position, r.yaw, false), "sans l'arrêter")
	b._close(server)


## Rien de la dérive ne s'écrit : un monde s'ouvre toujours ses radeaux à l'ancre, et une
## version d'avant y lit ce qu'elle a toujours lu.
func _test_saved_adrift() -> void:
	var all := _crew(v.house())
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	_let_go(server, r, 3.0)
	_run_for(server, 5.0)
	t.check(not r.anchored, "il file quand on enregistre")
	var at := r.position
	var yaw := r.yaw
	var cells := r.structure.get_blocks().duplicate()
	t._drop_stub_game(server)
	server.players.clear()
	server.save_all()
	t.check(not r.anchored, "enregistrer ne l'arrête pas")
	var line: Dictionary = v._json(v.RAFTS)[0]
	var known := ["id", "owner_key", "owner_name", "position", "yaw"]
	t.check(line.keys().all(func(k: String) -> bool: return k in known), "rafts.json : les champs d'avant, aucun autre (%s)" % [line.keys()])
	var vehicles_: Dictionary = v._json("vehicles.json")
	var fields: Array = vehicles_["vehicles"][0].keys()
	t.check(not fields.any(func(k: String) -> bool: return "anchor" in k or "drift" in k or "flow" in k), "vehicles.json : rien de l'ancre (%s)" % [fields])
	server.vehicles.rafts.clear() # l'arrêt n'écrira pas par-dessus une mer d'essai
	server.vehicles.rafts[1] = r
	t._stop_server_only()
	server = t._start_server_only()
	var again := server.vehicles.raft_of_owner(Nickname.key_of("Tom"))
	t.check(again != null and again.anchored and again.speed == 0.0 and again.state()[5] == Raft.Pace.REST, "rouvert : à l'ancre")
	t.check(again.position.distance_to(at) < 0.01 and absf(angle_difference(again.yaw, yaw)) < 0.001 and again.structure.get_blocks() == cells, "là où il était, tous ses blocs (%d)" % cells.size())
	var from := again.position
	t._give_stub_game(server)
	_run_for(server, 3.0)
	t.check(again.position == from and server.vehicles.moored.is_empty(), "et il y reste")
	b._close(server)


func _test_drift_play() -> void:
	if not await t._start_game():
		return
	var game: Node = t._game
	var hud: Hud = game.hud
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
	t.check(hud.current_piste().get("key") != "waystone:piste.drift", "il ne sait pas encore barrer : rien du courant")
	server.handle_drive(me, raft.raft_id)
	await t._frames(10)
	t.check(hud.hint_text().contains(Hud.HELM_MOOR) and not player.lets_drift, "à la barre, arrêté : « %s »" % hud.hint_text())
	t.check(hud.current_piste().get("key") == "waystone:piste.drift", "la barre prise : la piste du courant (%s)" % hud.current_piste().get("key"))
	Input.action_press("move_forward")
	for i in 90:
		await t.physics_frame
	t.check(hud.hint_text().contains(Hud.HELM_DRIFT) and player.lets_drift, "en route : « %s »" % hud.hint_text())
	# La touche lâchée : il va encore de l'avant, mais c'est l'ancre, et l'aide le dit.
	Input.action_release("move_forward")
	await t._frames(3)
	t.check(hud.hint_text().contains(Hud.HELM_MOOR) and not player.lets_drift and raft.headway_seen() > WS.DRIFT_LEAVE_SPEED, "la touche lâchée, sur son élan : « %s »" % hud.hint_text())
	player.toggle_helm()
	await t._frames(3)
	t.check(player.driving_raft == null and r.anchored, "et E jette l'ancre")
	await t._frames(120)
	var moored_at: Vector3 = r.position
	await t._frames(60)
	t.check(r.position == moored_at and raft.is_moored() and not _heard(hud, "L'ancre est jetée"), "il ne bouge plus, et rien ne se dit")
	_check_rope(raft, game.world)
	# En avançant, la touche tenue : ce que dit l'aide est ce que fait E.
	t.check(server.handle_drive(me, raft.raft_id) == "", "la barre reprise")
	Input.action_press("move_forward")
	for i in 90:
		await t.physics_frame
	t.check(hud.hint_text().contains(Hud.HELM_DRIFT), "en route de nouveau")
	player.toggle_helm()
	Input.action_release("move_forward")
	await t._frames(5)
	t.check(player.driving_raft == null and not r.anchored and _heard(hud, "Le radeau file avec le courant."), "E : il file, et c'est dit (%s)" % [hud.get_notification_texts()])
	t.check(hud.current_piste().get("key") != "waystone:piste.drift" and server.get_player(me).journal.has(Journal.SAVOIR_FAIRE, Journal.DRIFT), "fait : la piste s'en va, le carnet le note")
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
	# Il s'en va à la nage : l'ancre tombe tout de suite, le radeau l'attend.
	hud.clear_notifications()
	t._teleport(player, r.position + Vector3(6.0, 0.2, 0.0))
	for i in 180:
		await t.physics_frame
	from = r.position
	for i in 60:
		await t.physics_frame
	t.check(r.anchored and raft.is_moored() and r.position == from, "à l'eau : il jette l'ancre et attend")
	t.check(_heard(hud, "L'ancre est jetée : tu es à l'eau."), "et on le lui dit (%s)" % [hud.get_notification_texts()])
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()


## La corde de l'ancre va du flotteur au fond que l'on voit : jamais un bout qui pend dans l'eau.
func _check_rope(raft: Raft, world: World) -> void:
	var rope: MeshInstance3D = raft.afloat.get_node("Ancre/Corde")
	var box := rope.mesh.get_aabb()
	var end := rope.global_transform * Vector3(0.0, box.position.y, -AncreMesh.MOU)
	var bottom := world.shown_floor(end.x, end.z, WS.SEA_LEVEL)
	t.check(rope.is_visible_in_tree() and end.y < bottom and end.y > bottom - 2.0 and absf((rope.global_transform * Vector3.ZERO).y - WS.SEA_LEVEL) < 0.3,
		"la corde va de la surface au fond (%.2f, le fond à %.2f)" % [end.y, bottom])


## Un petit pont, son barreur à 1,3 bloc de l'arrière : la touche « avancer » gardée une
## seconde et demie de trop le menait à l'eau, et l'ancre tombait.
func _test_key_still_held() -> void:
	if not await t._start_game():
		return
	var game: Node = t._game
	var player: Player = game.local_player
	var server: GameServer = game.server
	var me := WS.SERVER_PEER_ID
	var center: Vector3 = v.open_sea(server.vehicles, 60.0)
	player.flying = true
	t._teleport(player, center + Vector3(0, 1, 0))
	server.handle_summon_raft(me, center, 0.0)
	var raft: Raft = game.rafts.values()[0]
	var r := server.vehicles.get_raft(raft.raft_id)
	player.flying = false
	t._teleport(player, raft.global_transform * (raft.shape.seat + Vector3(0, 0.05, 0)))
	await t._frames(20)
	t.check(server.handle_drive(me, raft.raft_id) == "", "à la barre")
	player.rotation.y = raft.global_rotation.y
	Input.action_press("move_forward")
	for i in 90:
		await t.physics_frame
	player.rotation.y = raft.global_rotation.y
	var stood := raft.global_transform.affine_inverse() * player.global_position
	player.toggle_helm()
	var wet := false
	for i in 90:
		await t.physics_frame
		wet = wet or player.in_water
	var stands := raft.global_transform.affine_inverse() * player.global_position
	t.check(not wet and player.driving_raft == null and not r.anchored and stands.distance_to(stood) < 0.1, "la touche tenue une seconde et demie de plus : il reste où il est, et file (%.2f)" % stands.distance_to(stood))
	# Une autre touche le fait marcher tout de suite, elle ; et celle-ci, une fois relâchée.
	Input.action_press("move_right")
	for i in 12:
		await t.physics_frame
	Input.action_release("move_right")
	var side := raft.global_transform.affine_inverse() * player.global_position
	t.check(absf(side.x - stands.x) > 0.3 and absf(side.z - stands.z) < 0.15, "un pas de côté : il le fait, sans avancer (%s)" % (side - stands))
	Input.action_release("move_forward")
	await t._frames(3)
	Input.action_press("move_forward")
	for i in 12:
		await t.physics_frame
	Input.action_release("move_forward")
	var walked := raft.global_transform.affine_inverse() * player.global_position
	t.check(walked.z < side.z - 0.3, "relâchée puis reprise, elle le fait marcher (%.2f)" % (side.z - walked.z))
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()


func _test_anchor_cubes() -> void:
	VisualSettings.relief() # lu une fois, au lancement
	var keep: Variant = VisualSettings._relief
	VisualSettings._relief = false
	if await t._start_game():
		var game: Node = t._game
		var server: GameServer = game.server
		var center: Vector3 = v.open_sea(server.vehicles, 60.0)
		game.local_player.flying = true
		t._teleport(game.local_player, center + Vector3(0, 1, 0))
		server.handle_summon_raft(WS.SERVER_PEER_ID, center, 0.0)
		var raft: Raft = game.rafts.values()[0]
		await t._frames(10)
		_check_rope(raft, game.world)
		var anchor: MeshInstance3D = raft.afloat.get_node("Ancre")
		t.check(raft.is_moored() and anchor.is_visible_in_tree() and anchor.mesh == AncreMesh.maillage(true), "à l'ancre : le flotteur")
		raft.driver_peer = 5
		raft.set_state([raft.raft_id, raft.position, 0.0, 5, 99, Raft.Pace.ROW])
		t.check(anchor.mesh == AncreMesh.maillage(false) and not raft.afloat.get_node("Ancre/Corde").visible, "en route : la pierre pendue, plus de corde")
	t._stop_game()
	VisualSettings._relief = keep
	await t.process_frame
	t._cleanup_test_world()


func _heard(hud: Hud, text: String) -> bool:
	return Array(hud.get_notification_texts()).any(func(n: String) -> bool: return text in n)


## La mer telle qu'elle se voit : sans écran elle est plate, on la lève ici.
func _test_swell_play() -> void:
	if not await t._start_game():
		return
	var game: Node = t._game
	var hud: Hud = game.hud
	var player: Player = game.local_player
	var server: GameServer = game.server
	var center: Vector3 = v.open_sea(server.vehicles, 60.0)
	player.flying = true
	t._teleport(player, center + Vector3(0, 1, 0))
	server.handle_summon_raft(WS.SERVER_PEER_ID, center, 0.0)
	var raft: Raft = game.rafts.values()[0]
	player.flying = false
	t._teleport(player, raft.global_transform * Vector3(1.0, 1.05, -0.9))
	game.swell_strength = 1.0
	await t._frames(120)
	var was := hud.swell_choice
	hud.swell_choice = WS.SWELL_SOFT
	var flat := raft.global_transform
	var body := player.global_position
	var leans := 0.0
	var tilts := 0.0
	var rises := 0.0
	var solid := true
	game.swell_frozen = true
	for i in 400:
		game.swell_time += 0.05
		await t.physics_frame
		leans = maxf(leans, absf(rad_to_deg(player.camera.global_basis.get_euler().z)))
		tilts = maxf(tilts, rad_to_deg(raft.sway.basis.y.angle_to(Vector3.UP)))
		rises = maxf(rises, absf(player.camera.position.y))
		solid = solid and raft.global_transform.is_equal_approx(flat) and player.global_position.distance_to(body) < 0.01
	t.check(leans == 0.0 and tilts > 0.4, "le pont penche de %.2f°, l'œil de %.3f°" % [tilts, leans])
	t.check(rises > 0.02 and rises < WS.SWELL_HULL_MAX + 0.02, "l'œil monte et descend avec le bois (%.3f bloc)" % rises)
	t.check(solid, "ni le radeau ni le corps du joueur ne bougent : la houle n'est qu'un dessin")
	# L'écume et le flotteur tiennent au bois : l'eau reçoit ce qui le soulève.
	var sent: Variant = (VisualSettings.allure().matiere_eau() as ShaderMaterial).get_shader_parameter("radeaux_houle")
	if sent is PackedVector4Array:
		t.check(absf((sent as PackedVector4Array)[0].x - raft.lift_at(Vector3(raft.shape.deck.get_center().x, 0.0, raft.shape.deck.get_center().y)).y) < 0.02, "l'écume suit le bois")
	# Un nageur vu par les autres en prend une part, et l'option n'y change que l'image.
	game.receive_player_joined({"id": 43, "nickname": "Lina", "state": [43, center + Vector3(12, WS.SEA_LEVEL - WS.SWIM_FLOAT - center.y, 0), 0.0, 0.0, Blocks.AIR, 0, Vector3.ZERO]})
	var lina: RemotePlayer = game.remote_players[43]
	var bob := 0.0
	for i in 200:
		game.swell_time += 0.05
		await t.physics_frame
		bob = maxf(bob, absf(lina._lift.y))
	t.check(bob > 0.005 and bob <= WS.SWELL_HEIGHT * 2.0 * WS.SWIMMER_BOB, "une nageuse monte et descend un peu (%.3f)" % bob)
	# « Balancement du radeau : aucun ».
	hud.swell_choice = WS.SWELL_NONE
	await t._frames(120)
	var still := 0.0
	for i in 200:
		game.swell_time += 0.05
		await t.physics_frame
		still = maxf(still, maxf(raft.lift_at(Vector3(1.0, 1.0, -0.9)).length(), maxf(absf(player.camera.position.y), absf(lina._lift.y))))
	t.check(still < 0.001, "« Balancement du radeau : aucun » : plus rien ne bouge (%.4f)" % still)
	# Son bouton : la pause tient en entier, même dans une petite fenêtre.
	hud.open_pause()
	var sheet: Control = hud.get_node("%ResumeButton").get_parent().get_parent()
	for size: Vector2 in [Vector2(1280, 720), Vector2(960, 540)]:
		hud.pause_panel.size = size
		await t.process_frame
		t.check(sheet.get_combined_minimum_size().y <= size.y - 20.0, "la pause tient dans %s (%d de haut)" % [size, sheet.get_combined_minimum_size().y])
	hud.pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.close_pause()
	game.receive_player_left(43)
	# Se hisser arrive sur le bois tel qu'il se voit, au creux comme à la crête.
	var where := Vector3(raft.shape.deck.end.x - 0.5, 1.0, 0.0)
	var low := [INF, 0.0]
	var high := [-INF, 0.0]
	for i in 400:
		var at := i * 0.25
		var y: float = (Swell.under(raft.shape, raft.global_transform, Swell.waves(at, game.wind())) * where).y - where.y
		if y < low[0]:
			low = [y, at]
		if y > high[0]:
			high = [y, at]
	for case: Array in [["au creux", low[1], WS.SWELL_SOFT], ["à la crête", high[1], WS.SWELL_SOFT],
			["plus fort, au creux", low[1], WS.SWELL_STRONG], ["plus fort, à la crête", high[1], WS.SWELL_STRONG]]:
		hud.swell_choice = case[2]
		game.swell_time = case[1]
		t._teleport(player, raft.global_transform * Vector3(raft.shape.deck.end.x + 0.6, WS.SEA_LEVEL - WS.SWIM_FLOAT - Raft.float_height(), 0.0))
		player.rotation.y = raft.global_rotation.y + PI / 2.0
		player.head.rotation.x = 0.0
		await t._frames(40)
		Input.action_press("jump")
		for i in 60:
			if player.hoist != null:
				break
			await t.physics_frame
		Input.action_release("jump")
		var hands := 0.0
		var steps := 0
		while player.hoist != null and steps < 240:
			if player.hoist.aboard:
				for k in player.hoist.hands().size():
					hands = maxf(hands, player.hoist.hands()[k].distance_to(raft.shown_at(player.hoist._hands[k])))
			steps += 1
			await t.physics_frame
		var gap := 0.0
		for i in 30: # à l'arrivée, puis debout
			var local := raft.global_transform.affine_inverse() * player.global_position
			gap = maxf(gap, (player.global_position + player._lift).distance_to(raft.shown_at(local)))
			await t.physics_frame
		var lifted := raft.lift_at(where).y
		t.check(steps > 0 and player.raft_under() == raft and absf(lifted) > 0.02 and signf(lifted) == (1.0 if case[1] == high[1] else -1.0),
			"%s (%.3f) : il se hisse (%d pas)" % [case[0], lifted, steps])
		t.check(gap < 0.03 and hands < 0.001, "%s : ses pieds se posent sur le bois montré (%.3f), ses mains aussi" % [case[0], gap])
	hud.swell_choice = was
	game.swell_strength = 0.0
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()


## Les coins du pont, dans le repère du radeau.
static func _corners(shape: RaftShape) -> Array[Vector3]:
	var d := shape.deck
	return [Vector3(d.position.x, 0.0, d.position.y), Vector3(d.end.x, 0.0, d.position.y), Vector3(d.position.x, 0.0, d.end.y), Vector3(d.end.x, 0.0, d.end.y)]


func _test_swell_choices() -> void:
	# Le bouton fait le tour ; ce qui est gardé au profil se relit, ce qu'on ne sait pas lire ne gêne pas.
	var tour: Array[String] = [Swell.choice_of("rien de tel")]
	for i in 3:
		tour.append(Swell.choice_after(tour[i]))
	t.check(tour == ([WS.SWELL_SOFT, WS.SWELL_STRONG, WS.SWELL_NONE, WS.SWELL_SOFT] as Array[String]) and WS.SWELL_CHOICES.size() == 3, "doux, plus fort, aucun, doux (%s)" % [tour])
	for kept: Array in [["doux", "doux"], ["fort", "fort"], ["aucun", "aucun"], [true, "doux"], [false, "aucun"],
			["tempête", "doux"], ["", "doux"], [2, "doux"], [0.16, "doux"], [null, "doux"], [[], "doux"]]:
		t.check(Swell.choice_of(kept[0]) == kept[1], "au profil, %s : « %s »" % [var_to_str(kept[0]), Swell.choice_of(kept[0])])
	t.check(Swell.given(WS.SWELL_SOFT) == Vector2.ONE and WS.SWELL_HEIGHT == 0.11, "sans rien choisir, la houle d'avant")
	t.check(is_equal_approx(Swell.given(WS.SWELL_STRONG).x * WS.SWELL_HEIGHT, 0.16) and Swell.given(WS.SWELL_STRONG).y == 1.0, "plus fort : 0,16")
	t.check(Swell.given(WS.SWELL_NONE) == Vector2(1.0, 0.0), "aucun : à plat, et l'eau garde sa houle douce")
	# Toutes les formes, tous les vents, de biais : l'eau ne passe ni sur le pont, ni sous la coque.
	var shapes := {"origine": RaftShape.original(), "maison": RaftShape.of(v.house()), "peigne": RaftShape.of(v.comb()),
		"pont plein": RaftShape.of(v.deck(Vector2i(-3, -4), Vector2i(9, 12))), "long": RaftShape.of(v.deck(Vector2i(0, -4), Vector2i(3, 12))),
		"large": RaftShape.of(v.deck(Vector2i(-3, -1), Vector2i(9, 4)))}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for blocks: int in [4, 12, 30, 80]:
		shapes["au hasard, %d" % blocks] = v.random_shape(rng, blocks)
	for what: String in shapes:
		var shape: RaftShape = shapes[what]
		var corners := _corners(shape)
		var most := {}
		var jerk := 0.0
		for choice: String in [WS.SWELL_SOFT, WS.SWELL_STRONG]:
			var up := 0.0
			for turn in 8:
				var wind := Vector2.from_angle(turn * TAU / 8.0 + 0.1)
				var at := Transform3D(Basis(Vector3.UP, turn * 0.7), Vector3(300.0 + turn * 9.0, 63.65, 400))
				var was: Array[Vector2] = []
				for i in 300:
					var s := Swell.under(shape, at, Swell.waves(i * 0.05, wind, Swell.given(choice).x))
					for k in 4:
						var y := (s * corners[k]).y
						up = maxf(up, absf(y))
						if was.size() < 4:
							was.append(Vector2(y, 0.0))
							continue
						var speed := (y - was[k].x) / 0.05
						if i > 1:
							jerk = maxf(jerk, absf(speed - was[k].y))
						was[k] = Vector2(y, speed)
			most[choice] = up
		t.check(most[WS.SWELL_STRONG] <= WS.SWELL_HULL_MAX + 0.0001 and most[WS.SWELL_STRONG] > most[WS.SWELL_SOFT] * 1.2,
			"%s : un coin s'écarte de %.3f au plus, de %.3f en plus fort" % [what, most[WS.SWELL_SOFT], most[WS.SWELL_STRONG]])
		t.check(jerk < 0.08, "%s : jamais retenu d'un coup sec (%.3f bloc/s d'un vingtième de seconde à l'autre)" % [what, jerk])
	# Ce que docs/plan_jalon11.md en dit, sur un cycle entier, à tous les vents et tous les caps.
	for say: Array in [["origine", WS.SWELL_SOFT, 0.11, 2.4], ["origine", WS.SWELL_STRONG, 0.16, 3.5], ["maison", WS.SWELL_SOFT, 0.05, 1.1], ["maison", WS.SWELL_STRONG, 0.07, 1.6]]:
		var shape: RaftShape = shapes[say[0]]
		var middle := Vector3(shape.deck.get_center().x, 0.0, shape.deck.get_center().y)
		var rises := 0.0
		var leans := 0.0
		for turn in 16:
			for i in 360:
				var sea := Swell.waves(i * 0.5, Vector2.from_angle(turn * TAU / 16.0), Swell.given(say[1]).x)
				for cap in 4:
					var s := Swell.under(shape, Transform3D(Basis(Vector3.UP, cap * TAU / 8.0), Vector3(300, 63.65, 400)), sea)
					rises = maxf(rises, absf((s * middle).y))
					leans = maxf(leans, rad_to_deg(s.basis.y.angle_to(Vector3.UP)))
		t.check(rises <= say[2] and rises > say[2] - 0.015 and leans <= say[3] + 0.05 and leans > say[3] - 0.15,
			"%s, %s : le milieu monte de %.3f et penche de %.2f° au plus" % [say[0], say[1], rises, leans])
	t.check(WS.SWELL_HULL_MAX < WS.RAFT_DRAFT and WS.SWELL_HULL_MAX < 1.0 - WS.RAFT_DRAFT, "la coque reste dans l'eau, le pont au-dessus")
	t.check(Swell.under(RaftShape.original(), Transform3D.IDENTITY, Swell.waves(3.0, Vector2.ONE, Swell.given(WS.SWELL_STRONG).x), Swell.calm_at(0.0)).is_equal_approx(Transform3D.IDENTITY),
		"échoué, même en plus fort, il ne bouge pas")


## Le bouton de la pause, comme on l'emploie, l'eau arrêtée à une crête : seul le choix change.
func _test_swell_button() -> void:
	var session: Node = t.root.get_node("Session")
	var profile: String = session.profile
	session.profile = "__test_houle"
	t._remove_profile(session.profile)
	session.set_option("swell", false) # le « non » d'avant
	if not await t._start_game():
		session.profile = profile
		return
	var game: Node = t._game
	var hud: Hud = game.hud
	var player: Player = game.local_player
	var server: GameServer = game.server
	t.check(hud.swell_choice == WS.SWELL_NONE, "le « non » d'avant ouvre sur « aucun »")
	var center: Vector3 = v.open_sea(server.vehicles, 60.0)
	player.flying = true
	t._teleport(player, center + Vector3(0, 1, 0))
	server.handle_summon_raft(WS.SERVER_PEER_ID, center, 0.0)
	var raft: Raft = game.rafts.values()[0]
	player.flying = false
	var where := Vector3(1.0, 1.05, -0.9)
	t._teleport(player, raft.global_transform * where)
	game.receive_player_joined({"id": 43, "nickname": "Lina", "state": [43, center + Vector3(12, WS.SEA_LEVEL - WS.SWIM_FLOAT - center.y, 0), 0.0, 0.0, Blocks.AIR, 0, Vector3.ZERO]})
	var lina: RemotePlayer = game.remote_players[43]
	game.swell_strength = 1.0
	await t._frames(60)
	t.check(raft.sway.is_equal_approx(Transform3D.IDENTITY) and lina._lift == Vector3.ZERO, "à plat dès la première image")
	game.swell_frozen = true
	var crest := [-INF, 0.0]
	for i in 400:
		var y: float = (Swell.under(raft.shape, raft.global_transform, Swell.waves(i * 0.25, game.wind())) * where).y - where.y
		if y > crest[0]:
			crest = [y, i * 0.25]
	game.swell_time = crest[1]
	player.head.rotation.x = 0.0
	hud.open_pause()
	var sheet: Control = hud.get_node("%ResumeButton").get_parent().get_parent()
	var button: Button = hud.pause_panel.find_child("SwellButton", true, false)
	await t._frames(10)
	var place := button.get_global_rect()
	var lifts := {}
	for step: Array in [["doux", "doux"], ["fort", "plus fort"], ["aucun", "aucun"], ["doux", "doux"], ["fort", "plus fort"]]:
		button.pressed.emit()
		t.check(hud.swell_choice == step[0] and button.text == "Balancement du radeau : %s" % step[1], "« %s »" % button.text)
		t.check(session.get_option("swell", null) is String and Swell.choice_of(session.get_option("swell", null)) == step[0], "gardé au profil : %s" % session.get_option("swell", null))
		var fast := 0.0
		var eye := 0.0
		var last := [raft.lift_at(where).y, player.camera.position.y]
		var until: float = 2.0 * WS.SWELL_CHANGE_SECONDS
		var first := 0.0
		var ahead := game.get_process_delta_time()
		while until > 0.0:
			# On reprend au début d'une image : ce qui a bougé l'a fait pendant celle d'avant.
			var dt := ahead
			await t.process_frame
			ahead = game.get_process_delta_time()
			until -= dt
			var now := [raft.lift_at(where).y, player.camera.position.y]
			fast = maxf(fast, absf(now[0] - last[0]) / maxf(dt, 0.0001))
			eye = maxf(eye, absf(now[1] - last[1]))
			first = maxf(first, absf(now[0] - last[0])) if first == 0.0 else first
			last = now
		t.check(first > 0.0 and fast < 2.0 * WS.SWELL_HULL_MAX / WS.SWELL_CHANGE_SECONDS, "derrière la pause, tout de suite et en douceur (%.2f bloc/s au plus)" % fast)
		var high := 0.0
		for w: Vector4 in game.swell_sea:
			high += w.w / lerpf(0.6, 1.0, game.wind().length())
		lifts[step[0]] = [raft.lift_at(where).y, absf(lina._lift.y), high]
		t.check(absf(player.camera.position.y - raft.lift_at(where).y) < 0.005 and player.camera.global_basis.get_euler().z == 0.0, "l'œil est au même point du pont, et droit")
		t.check(button.get_global_rect() == place and button.size.x >= button.get_minimum_size().x and sheet.size.x == sheet.custom_minimum_size.x,
			"son texte y tient, et rien ne bouge sous la souris (%d de large sur %d)" % [button.get_minimum_size().x, button.size.x])
	hud.close_pause()
	t.check(lifts["fort"][0] > lifts["doux"][0] * 1.3 and lifts["doux"][0] > 0.02 and absf(lifts["aucun"][0]) < 0.0001,
		"à la même crête : %.3f en doux, %.3f en plus fort, %.3f en aucun" % [lifts["doux"][0], lifts["fort"][0], lifts["aucun"][0]])
	t.check(lifts["fort"][1] > lifts["doux"][1] * 1.3 and lifts["aucun"][1] < 0.0001, "une nageuse aussi (%.3f, %.3f, %.3f)" % [lifts["doux"][1], lifts["fort"][1], lifts["aucun"][1]])
	t.check(absf(lifts["aucun"][2] - WS.SWELL_HEIGHT) < 0.001 and absf(lifts["doux"][2] - WS.SWELL_HEIGHT) < 0.001 and absf(lifts["fort"][2] - 0.16) < 0.001,
		"l'eau : la même en aucun qu'en doux, plus haute en plus fort (%.3f, %.3f, %.3f)" % [lifts["aucun"][2], lifts["doux"][2], lifts["fort"][2]])
	# En plus fort, la mer qui bouge : l'œil ne penche pas, l'ancre tient au fond.
	var leans := 0.0
	var tilts := 0.0
	var worst := 0.0
	for i in 300:
		game.swell_time += 0.05
		await t.physics_frame
		leans = maxf(leans, absf(player.camera.global_basis.get_euler().z))
		tilts = maxf(tilts, rad_to_deg(raft.sway.basis.y.angle_to(Vector3.UP)))
		for c in _corners(raft.shape):
			worst = maxf(worst, absf(raft.lift_at(c).y))
		if i % 60 == 0:
			_check_rope(raft, game.world)
	t.check(leans == 0.0 and tilts > 1.0 and worst > 0.05 and worst <= WS.SWELL_HULL_MAX + 0.01, "le pont penche de %.2f°, un coin s'écarte de %.3f, l'œil reste droit" % [tilts, worst])
	game.swell_strength = 0.0
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()
	t._remove_profile("__test_houle")
	session.profile = profile
