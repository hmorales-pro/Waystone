extends "res://tests/great_tests.gd"
## Tests des radeaux près de la tortue-île (docs/plan_creatures.md §9, étape G6) : s'arrêter
## contre elle, être écarté, mouiller, bâtir, l'appeler de son dos. "--only=tortue-île".

const DT := 1.0 / 60.0
const AT := Vector3(1000.0, WS.SEA_LEVEL, 1000.0)
const Shapes := preload("res://tests/vehicle_tests.gd")
const Looks := preload("res://tests/turtle_look_tests.gd")
const Build := preload("res://tests/raft_build_tests.gd")

var _clock := 100.0
var _way: TurtleWay
var _stops := false # elle s'arrête pour un radeau coincé
var _mesh: ArrayMesh


func run() -> void:
	t._test("tortue-île : les radeaux sans elle", _test_without)
	t._test("tortue-île : un barreur plein gaz contre elle", _test_full_ahead)
	t._test("tortue-île : un radeau sur sa route est écarté, jamais chevauché", _test_pushed)
	t._test("tortue-île : elle s'éveille au milieu des radeaux", _test_waking)
	t._test("tortue-île : un radeau coincé l'arrête, il n'entre nulle part", _test_stuck)
	t._test("tortue-île : bord à bord, ils s'écartent ensemble", _test_neighbours)
	t._test("tortue-île : à la dérive vers elle, il mouille et dit pourquoi", _test_drift)
	t._test("tortue-île : bâtir à bord tout contre elle", _test_build)
	t._test("tortue-île : l'appeler de son dos, et à qui l'on dit qu'elle le pousse", _test_summon)


# --- Sur une mer d'essai : elle, et les radeaux ------------------------------------------

## Elle, en `AT`, la tête vers le nord : au repos, ou qui nage tout droit.
func _her(vm: VehicleManager, awake := 1.0, swims := false) -> void:
	_clock = 100.0
	_stops = false
	_way = TurtleWay.resting(AT, 0.0, 0.0, awake)
	if swims:
		_way = TurtleWay.tour(PackedVector3Array([AT, AT + Vector3(0, 0, -400)]), _way.moment(_clock), _clock)
		_way.then(_clock, 1.0, awake, 0.0)
	_place(vm)


func _place(vm: VehicleManager) -> void:
	var m := _way.moment(_clock)
	vm.island = {"moment": m, "soon": _way.ahead(_clock, WS.GREAT_TURTLE_BRAKE) if m.swim > 0.0 else m.place}


func _moment() -> TurtleMoment:
	return _way.moment(_clock)


## Un pas d'elle et d'eux ; elle s'arrête pour un radeau coincé, comme son gardien.
func _step(vm: VehicleManager, n := 1) -> void:
	for i in n:
		_clock += DT
		_place(vm)
		vm.step(DT, int(_clock * 1000.0))
		if not vm.stuck.is_empty() and not _stops:
			_stops = true
			_way.then(_clock + WS.GREAT_TURTLE_TOLD, 0.0, 1.0, 0.0)


func _gap(r: VehicleManager.RaftData, m: TurtleMoment = null) -> float:
	m = _moment() if m == null else m
	return TurtleRules.raft_gap(m, m.place, r.shape, r.position, r.yaw)


func _sea() -> VehicleManager:
	return Shapes._at_sea()


func _raft(vm: VehicleManager, id: int, cells: Dictionary, local: Vector3, yaw := 0.0) -> VehicleManager.RaftData:
	return Shapes._raft(vm, id, cells, AT + local, yaw)


func _test_without() -> void:
	var vm := _sea()
	t.check(vm.island.is_empty() and vm.stuck.is_empty() and vm.pushed.is_empty() and vm.island_is_clear(), "personne à éviter, personne à écarter")
	var r := _raft(vm, 1, {}, Vector3.ZERO)
	vm.step(DT, 0)
	t.check(vm._island_gap(r.shape, r.position, r.yaw) == INF and vm.stuck.is_empty() and not r.nudged, "aucun radeau n'est touché")
	_her(vm)
	r.position += Vector3(200, 0, 0)
	_step(vm)
	t.check(vm._island_gap(r.shape, r.position, r.yaw) == INF and not vm._is_by_island(r), "loin d'elle, rien ne se mesure")


func _test_full_ahead() -> void:
	# De chaque côté, un petit et un grand radeau : arrêté à un demi-bloc, et il peut repartir.
	for awake: float in [0.0, 1.0]:
		for cells: Dictionary in [{}, Shapes.house()]:
			var worst := INF
			var most := 0.0
			var back := INF
			for k in 8:
				var vm := _sea()
				_her(vm, awake)
				var from := Vector3(0, 0, -34).rotated(Vector3.UP, k * TAU / 8.0)
				var r := _raft(vm, 1, cells, from, atan2(from.x, from.z))
				for i in 1200:
					vm.set_input(r.driver_peer, 1.0, 0.0, int(_clock * 1000.0))
					_step(vm)
					worst = minf(worst, _gap(r))
				most = maxf(most, _gap(r))
				var stopped := _gap(r)
				for i in 240:
					vm.set_input(r.driver_peer, -1.0, 0.0, int(_clock * 1000.0))
					_step(vm)
				back = minf(back, _gap(r) - stopped)
			t.check(worst >= WS.RAFT_HULL_MARGIN - 0.002 and most < WS.RAFT_HULL_MARGIN + 0.2,
				"%s, radeau de %d blocs : arrêté entre %.2f et %.2f bloc d'elle, de huit côtés" % ["éveillée" if awake > 0.0 else "endormie", maxi(cells.size(), 12), worst, most])
			t.check(back > 2.0, "en arrière, il s'éloigne (%.1f blocs au moins)" % back)


func _test_pushed() -> void:
	for cells: Dictionary in [{}, Shapes.house()]:
		for case: Array in [["vide, à l'ancre", 0.0, 0.0, false], ["de travers", 0.6, 0.8, false], ["barré, immobile", 3.0, 0.0, true], ["pile au bord", -9.0, 2.2, false], ["droit devant sa tête", 0.0, PI / 2.0, false]]:
			var vm := _sea()
			_her(vm, 1.0, true)
			var r := _raft(vm, 1, cells, Vector3(case[1], 0, -60), case[2])
			if not case[3]:
				r.driver_peer = 0
			r.anchored = not case[3]
			var was := r.structure.get_blocks().duplicate()
			var least := INF
			var fastest := 0.0
			var told := 0
			for i in 60 * 120:
				var from := r.position
				_step(vm)
				least = minf(least, _gap(r))
				fastest = maxf(fastest, from.distance_to(r.position) / DT)
				told += vm.pushed.size()
				vm.pushed.clear()
				if _moment().swim == 0.0:
					break
			t.check(least >= 0.0 and _moment().swim == 1.0 and _moment().place.origin.z < r.position.z - 20.0,
				"%s, %d blocs : elle passe, jamais à moins de %.2f bloc" % [case[0], r.shape.cells.size(), least])
			t.check(r.yaw == case[2] and r.anchored == (not case[3]) and r.structure.get_blocks() == was and told == 1 and not r.nudged and fastest <= WS.GREAT_TURTLE_PUSH + 0.01,
				"cap, ancre et blocs intacts, à %.2f bloc/s au plus, dit %d fois" % [fastest, told])


## Pendant que sa tête et ses nageoires sortent, elles ne touchent aucun radeau.
func _test_waking() -> void:
	for cells: Dictionary in [{}, Shapes.house()]:
		var half := 1.5 if cells.is_empty() else 4.5
		for side: Array in [["devant sa tête", Vector3(0, 0, -10.5 - half)], ["tout contre son museau", Vector3(1.0, 0, -9.0 - half)], ["à son flanc droit", Vector3(7.0 + half, 0, -2.3)], ["à son flanc gauche", Vector3(-7.0 - half, 0, 1.0)], ["derrière elle", Vector3(0, 0, 9.0 + half)]]:
			var vm := _sea()
			_her(vm, 0.0)
			var r := _raft(vm, 1, cells, side[1])
			r.driver_peer = 0
			for i in 60: # contre un îlot : à un demi-bloc de sa carapace, il est bien
				_step(vm)
			var before := r.position
			_step(vm, 60)
			t.check(_gap(r) >= WS.RAFT_HULL_MARGIN - 0.01 and r.position == before and r.anchored, "%s, elle dort : le radeau reste là" % side[0])
			var clear := vm.island_is_clear()
			_way.then(_clock, 0.0, 1.0, 0.0)
			var inside := 0
			var gone := -1.0
			for i in int(WS.GREAT_TURTLE_HEAD * 60.0) + 60:
				_step(vm)
				var m := _moment()
				if i % 20 == 0:
					inside += _drawn_in(r, m)
				if gone < 0.0 and _gap(r) >= 0.0:
					gone = i * DT
			t.check(inside == 0 and gone >= 0.0 and gone < WS.GREAT_TURTLE_HEAD and _gap(r) >= WS.RAFT_HULL_MARGIN - 0.01 and vm.island_is_clear(),
				"%s, %d blocs, elle s'éveille : la place est libre en %.1f s, sans que rien le traverse (libre d'avance : %s)" % [side[0], r.shape.cells.size(), gone, clear])


## Combien de points d'elle, telle qu'on la dessine, sont dans la coque ou sur le pont de `r`.
func _drawn_in(r: VehicleManager.RaftData, m: TurtleMoment) -> int:
	if _mesh == null:
		_mesh = TurtleMesh.build(3)
	var pose := TurtlePose.new()
	pose.out = m.awake
	pose.swim = m.swim
	pose.beat = m.way / TurtlePose.STROKE
	var to_raft := Raft.transform_at(r.position, r.yaw).affine_inverse() * m.place
	var out := 0
	for p in Looks._faces(_mesh, pose, [TurtleMesh.Kind.SHELL, TurtleMesh.Kind.SKIN, TurtleMesh.Kind.HEAD]):
		var at := to_raft * p
		out += int(at.y > 0.0 and at.y < WS.RAFT_DECK_HEIGHT + WS.PLAYER_EYE_HEIGHT and r.shape.hull.has_point(Vector2(at.x, at.z)))
	return out


func _test_stuck() -> void:
	for case: String in ["une anse", "la base d'un autre"]:
		var vm := _sea()
		_her(vm, 1.0, true)
		# Au bout de sa route, fermé de trois côtés : il ne peut ni s'écarter, ni filer devant.
		var walls: Array[Rect2] = [Rect2(AT.x - 3.0, AT.z - 66.0, 6.0, 1.0), Rect2(AT.x - 3.0, AT.z - 66.0, 1.0, 36.0), Rect2(AT.x + 2.0, AT.z - 66.0, 1.0, 36.0)]
		if case == "une anse":
			for wall in walls:
				for x in int(wall.size.x):
					for z in int(wall.size.y):
						(vm.waters as Object).rocks[Vector2i(int(wall.position.x) + x, int(wall.position.y) + z)] = 0
		else:
			vm.kept = func(_r: VehicleManager.RaftData) -> Array[Rect2]: return walls
		var r := _raft(vm, 1, {}, Vector3(0, 0, -60))
		r.driver_peer = 0
		var least := INF
		var stuck := false
		var inside := false
		for i in 60 * 80:
			_step(vm)
			stuck = stuck or vm.stuck.has(1)
			least = minf(least, _gap(r))
			inside = inside or walls.any(func(wall: Rect2) -> bool: return vm._zone_gap(r, r.position, wall) < 0.0)
		t.check(stuck and _moment().swim == 0.0 and least > 0.0, "dans %s : elle s'arrête avant lui (%.2f bloc)" % [case, least])
		t.check(not inside and vm.waters.fits(r.shape, r.position, r.yaw, false), "et il n'est jamais poussé dedans")


## Plusieurs radeaux serrés contre elle : celui du dehors s'écarte d'abord, elle ne s'arrête pas.
func _test_neighbours() -> void:
	var rows := {"deux de large": [Vector3(1, 0, 0), Vector3(2, 0, 0)], "trois de large": [Vector3(1, 0, 0), Vector3(2, 0, 0), Vector3(3, 0, 0)], "deux devant": [Vector3(0, 0, -1), Vector3(0, 0, -2)],
		"quatre en carré": [Vector3(1, 0, 0), Vector3(2, 0, 0), Vector3(1, 0, 1), Vector3(2, 0, 1)], "un de chaque côté": [Vector3(1, 0, 0), Vector3(-1, 0, 0)]}
	for cells: Dictionary in [{}, Shapes.house()]:
		for row: String in rows:
			var vm := _sea()
			_her(vm, 1.0)
			var all := _moor_by(vm, cells, rows[row])
			_her(vm, 1.0, true)
			var least := INF
			var apart := INF
			var stuck := 0
			var told := {}
			for i in 60 * 60:
				_step(vm)
				stuck += int(not vm.stuck.is_empty())
				for r in all:
					least = minf(least, _gap(r))
				for id in vm.pushed:
					told[id] = told.get(id, 0) + 1
				vm.pushed.clear()
			for r in all:
				for o in all:
					if r != o:
						apart = minf(apart, RaftShape.hull_gap(r.shape.hull, r.plan(), o.shape.hull, o.plan()))
			t.check(stuck == 0 and _moment().swim == 1.0 and least >= 0.0 and apart > 0.0,
				"%s, %d blocs : elle passe (%d pas coincés, à %.2f bloc d'elle, %.2f entre eux)" % [row, all[0].shape.cells.size(), stuck, least, apart])
			t.check(told.values().all(func(n: int) -> bool: return n == 1), "%s : chacun ne l'apprend qu'une fois (%s)" % [row, told])
	# Celui du dehors est contre la base d'un autre : il n'y entre pas, et c'est elle qui s'arrête.
	var vm := _sea()
	_her(vm, 1.0)
	var all := _moor_by(vm, {}, [Vector3(1, 0, 0), Vector3(2, 0, 0)])
	var wall := Rect2(all[1].position.x + 1.5 + WS.RAFT_HULL_MARGIN, AT.z - 80.0, 9.0, 160.0)
	vm.kept = func(_r: VehicleManager.RaftData) -> Array[Rect2]: return [wall]
	_her(vm, 1.0, true)
	var stuck := false
	for i in 60 * 30:
		_step(vm)
		stuck = stuck or not vm.stuck.is_empty()
	t.check(stuck and all.all(func(r: VehicleManager.RaftData) -> bool: return vm._zone_gap(r, r.position, wall) >= 0.0), "serrés contre la base d'un autre : elle s'arrête, aucun n'y entre")


## Des radeaux amarrés à côté d'elle, au plus près d'elle et les uns des autres ; `row` : le rang
## de chacun, à sa droite (x), derrière elle (z).
func _moor_by(vm: VehicleManager, cells: Dictionary, row: Array) -> Array[VehicleManager.RaftData]:
	var out: Array[VehicleManager.RaftData] = []
	for at: Vector3 in row:
		var r := _raft(vm, out.size() + 1, cells, Vector3.ZERO)
		r.driver_peer = 0
		var dir := Vector3(at.x, 0, 0).normalized() if at.x != 0.0 else Vector3(0, 0, at.z).normalized()
		var d := 3.0
		while true:
			var to := AT + dir * d + Vector3(0, 0, at.z * (r.shape.hull.size.y + 1.0) - 2.0 if at.x != 0.0 else 0.0)
			r.position = Vector3(to.x, Raft.float_height(), to.z)
			if _gap(r) >= WS.RAFT_HULL_MARGIN and not vm._too_close_to_another(r.position, r.yaw, r.shape, r.id):
				break
			d += 0.05
		out.append(r)
	return out


func _test_drift() -> void:
	for case: Array in [[0.0, VehicleManager.MOORED_ISLAND], [1.0, VehicleManager.MOORED_TURTLE]]:
		var vm := _sea()
		_her(vm, case[0])
		vm.current = null
		var r := _raft(vm, 1, {}, Vector3(1.0, 0, 30))
		r.driver_peer = 0
		r.anchored = false
		r.flow = Vector2(0, -WS.CURRENT_SPEED)
		r.stream = r.flow
		vm.moored.clear()
		vm.aboard[r.id] = true
		for i in 60 * 60:
			_step(vm)
			if r.anchored:
				break
		t.check(r.anchored and vm.moored.size() == 1 and vm.moored[0][1] == case[1] and _gap(r) >= WS.RAFT_HULL_MARGIN - 0.01, "il mouille à %.1f bloc : « %s »" % [_gap(r), vm.moored])


func _test_build() -> void:
	var vm := _sea()
	_her(vm, 1.0)
	# Son bord droit à un demi-bloc d'elle : rien de plus de ce côté, tout de l'autre.
	var r := _raft(vm, 1, {}, Vector3(11.6 + WS.RAFT_HULL_MARGIN + 1.5 + 0.02, 0, 0))
	t.check(vm.room_refusal(r, Vector3i(-2, 0, 0)) == TurtleRules.NEAR_AWAKE, "vers elle : %s" % vm.room_refusal(r, Vector3i(-2, 0, 0)))
	t.check(vm.room_refusal(r, Vector3i(2, 0, 0)) == "", "de l'autre côté : permis")
	t.check(vm.room_refusal(r, Vector3i(0, 1, 0)) == "", "sur le pont : permis")
	_her(vm, 0.0)
	t.check(vm.room_refusal(r, Vector3i(-2, 0, 0)) == "", "elle dort, sa carapace est plus loin : permis")


func _test_summon() -> void:
	_store(JSON.stringify({"format": 1, "clock": 300.0, "beasts": {GreatBeasts.DRAGON: {"nest": NEST, "stone": ""}, GreatBeasts.TURTLE: {"mooring": [300, 310], "met": false, "along": 0.0, "way": 1}}}))
	var server := _start()
	var log: Object = t._give_stub_game(server)
	await t._frames(3)
	var vm := server.vehicles
	vm.waters = Shapes.Sea.new()
	var her := server.great_keeper.turtle
	var build: Object = Build.new(t)
	Shapes._raft(vm, 1, {}, Vector3(400, 0, 400))
	var p: ServerPlayer = build._sailor(server, 5, "Tom")
	var lina: ServerPlayer = build._sailor(server, 6, "Lina")
	p.raft_id = 0
	lina.raft_id = 0
	for cells: Dictionary in [{}, Shapes.house()]:
		for look in 8: # il l'appelle de son dos, où qu'il regarde ; petite ou grande, à côté d'elle
			p.position = her.moment().place * Vector3(1, 2.5, 1)
			p.set_raft_position(WS.ABOARD_TURTLE, Vector3(1, 2.5, 1))
			var yaw := look * TAU / 8.0
			vm.rafts.clear()
			if not cells.is_empty():
				var r := Shapes._raft(vm, 1, cells, p.position + Vector3(90, 0, 0))
				r.owner_key = p.key
				r.driver_peer = 0
			log.take()
			var word := server.handle_summon_raft(5, p.position + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 6.0, yaw)
			var told: Array = log.take().filter(func(c: Dictionary) -> bool: return c["method"] == "receive_message").map(func(c: Dictionary) -> String: return c["args"][0])
			t.check(told.is_empty() or told == [GameServer.RAFT_FARTHER], "elle ne bouge pas : elle n'a pas à s'arrêter (%s)" % [told])
			var raft := vm.raft_of_owner(p.key)
			var gap := vm._island_gap(raft.shape, raft.position, raft.yaw) if raft != null else -INF
			t.check(word == "" and gap >= WS.RAFT_HULL_MARGIN, "%d blocs, en regardant à %d° : à %.1f bloc d'elle, à %.0f de lui « %s »" % [maxi(cells.size(), 12), look * 45, gap,
				raft.position.distance_to(p.position) if raft != null else -1.0, word])
	# Pendant qu'elle nage, nageoires écartées, une maison ou un très grand pont : toujours une
	# place, contre elle, d'où qu'il l'appelle sur son dos.
	var swims := func() -> void:
		var from := her.moment().place
		var aim := from.basis.get_euler().y
		her.way = TurtleWay.tour(PackedVector3Array([from.origin, from * Vector3(0, 0, -400)]), TurtleWay.resting(from.origin, aim, 0.0, 1.0).moment(server.great_keeper.clock), server.great_keeper.clock)
		her.way.then(server.great_keeper.clock, 1.0, 1.0, 0.0)
		server.great_keeper.clock += 20.0
		server._physics_process(DT)
	for cells: Dictionary in [Shapes.house(), Shapes.deck(Vector2i(-7, -4), Vector2i(17, 12))]:
		swims.call()
		var refused := []
		var widest := 0.0
		for at: Vector3 in [Vector3(0, 2.5, -6), Vector3(0, 2.5, 0), Vector3(0, 2.5, 7), Vector3(-4, 2, 0), Vector3(4, 2, 0)]:
			for look in 16:
				p.position = her.moment().place * at
				p.set_raft_position(WS.ABOARD_TURTLE, at)
				var r := Shapes._raft(vm, 1, cells, p.position + Vector3(90, 0, 0))
				r.owner_key = p.key
				r.driver_peer = 0
				var yaw := look * TAU / 16.0
				if server.handle_summon_raft(5, p.position + Vector3.FORWARD.rotated(Vector3.UP, yaw) * (WS.RAFT_LENGTH + 1.0), yaw) != "":
					refused.append([at, look])
				else:
					var gap := vm._island_gap(r.shape, r.position, r.yaw)
					widest = maxf(widest, gap if gap >= WS.RAFT_HULL_MARGIN else INF)
		t.check(refused.is_empty() and widest < 2.0, "elle nage, %d blocs appelés de son dos : jamais un refus %s, à %.1f bloc d'elle au plus" % [cells.size(), refused, widest])
	# Pendant qu'elle nage, droit devant elle : elle s'arrête pour lui, le pousse un peu, et n'en dit rien.
	server.journal_keeper.note(p, Journal.GRANDES, GreatBeasts.TURTLE)
	p.arrived = true
	vm.rafts.clear()
	her._called.clear()
	var keeper := server.great_keeper
	var here := her.moment().place
	var yaw := here.basis.get_euler().y
	her.way = TurtleWay.tour(PackedVector3Array([here.origin, here * Vector3(0, 0, -400)]), TurtleWay.resting(here.origin, yaw, 0.0, 1.0).moment(keeper.clock), keeper.clock)
	her.way.then(keeper.clock, 1.0, 1.0, 0.0)
	keeper.clock += 20.0
	p.position = her.moment().place * Vector3(1, 2.5, 1)
	p.set_raft_position(WS.ABOARD_TURTLE, Vector3(1, 2.5, 1))
	server._physics_process(DT)
	log.take()
	var word := server.handle_summon_raft(5, p.position + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 6.0, yaw)
	var from := vm.raft_of_owner(p.key).position
	for i in 180:
		server._physics_process(DT)
	var told: Array = log.take().filter(func(c: Dictionary) -> bool: return c["method"] == "receive_message" and c["peer"] == 5).map(func(c: Dictionary) -> String: return c["args"][0])
	var moved := vm.raft_of_owner(p.key).position.distance_to(from)
	t.check(word == "" and moved > 0.05 and told == [TurtleKeeper.CALLED_TEXT], "elle nage, il l'appelle devant elle : écarté de %.2f, et seulement %s" % [moved, told])
	# Poussé : dit à son propriétaire tout près et à qui est à bord, pas à une passante. Lina ne
	# sait pas encore qui elle est.
	var raft := vm.raft_of_owner(p.key)
	her.way = TurtleWay.resting(her.moment().place.origin, 0.0, 0.0, 1.0)
	for case: Array in [["la passante", 0, false], ["Lina, à bord", raft.id, true]]:
		raft.position = her.moment().place * Vector3(8, 0, 0) + Vector3(0, Raft.float_height() - WS.SEA_LEVEL, 0)
		raft.nudged = false
		lina.position = raft.position + Vector3(0, 1, 0)
		lina.set_raft_position(case[1], Vector3(0, 1, 0))
		log.take()
		for i in 60:
			server._physics_process(DT)
		var said := {}
		for c: Dictionary in log.take():
			if c["method"] == "receive_message" and "pousse" in str(c["args"][0]):
				said.get_or_add(c["peer"], []).append(c["args"][0])
		t.check(said.get(5) == ["La tortue-île pousse ton radeau, tout doucement."] and said.get(6, []) == (["Quelque chose pousse ce radeau, tout doucement."] if case[2] else []), "%s : %s" % [case[0], said])
	build._close(server)
