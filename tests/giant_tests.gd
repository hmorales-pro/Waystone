extends "res://tests/great_flight_tests.gd"
## Tests du géant de mousse (docs/plan_creatures.md §3.3 et §9, étape G5) : sa marche, là où
## il pose les pieds, son corps. "--only=géant de mousse".

const GIANT_SEEDS := 6


func run() -> void:
	t._test("géant de mousse : ses pas, sans glisser ni sauter", _test_walk)
	t._test("géant de mousse : il s'arrête et repart", _test_halt)
	t._test("géant de mousse : jamais dans un tronc, jamais un pied en l'air", _test_ground)
	t._test("géant de mousse : rien de bâti sous ses pas", _test_kept)
	t._test("géant de mousse : ce qui ne se lit pas", _test_bad)
	t._test("géant de mousse : son corps", _test_giant_body)
	t._test("géant de mousse : le pied qu'il garde en l'air", _test_lift)
	t._test("géant de mousse : ses nuits, d'où il part, où il passe", _test_nights)
	t._test("géant de mousse : il vient la nuit, et s'assied à l'aube", _test_visit)
	t._test("géant de mousse : quatre secondes sans bouger", _test_still)
	t._test("géant de mousse : on bâtit devant lui", _test_built)
	t._test("géant de mousse : chez le joueur", _test_giant_view)
	t._test("géant de mousse : --essai-geant, il vient", _test_giant_trial)
	t._test("géant de mousse : dans un vrai monde, selon son option", _test_real_world)


static func _line(n: int, turn_at := 99) -> PackedVector3Array:
	var out := PackedVector3Array()
	var at := Vector3(600, 70, 600)
	for i in n:
		out.append(at)
		at += Vector3(0, 0.6 * sin(i), -6) if i < turn_at else Vector3(6, 0.6 * sin(i), 0)
	return out


func _test_walk() -> void:
	var walk := GiantWalk.make(_line(10, 5), 100.0)
	t.check(walk.steps() == 8 and is_equal_approx(walk.duration, 48.0), "huit pas de six secondes")
	var slip := 0.0
	var fast := 0.0
	var turned := 0.0
	var before := walk.body(walk.moment(100.0))
	var legs := 0.0
	var feet := walk.feet(walk.moment(100.0))
	for k in range(1, 48 * 20):
		var m := walk.moment(100.0 + k * 0.05)
		var now := walk.body(m)
		fast = maxf(fast, now.origin.distance_to(before.origin) / 0.05)
		turned = maxf(turned, absf(angle_difference(now.basis.get_euler().y, before.basis.get_euler().y)) / 0.05)
		before = now
		var next := walk.feet(m)
		for f in 2:
			var gone: float = (next[f]["pos"] as Vector3).distance_to(feet[f]["pos"])
			if next[f]["air"] == 0.0 and feet[f]["air"] == 0.0:
				slip = maxf(slip, gone)
			legs = maxf(legs, gone / 0.05)
		feet = next
	t.check(slip < 0.001, "un pied posé ne bouge plus (%.4f)" % slip)
	t.check(fast < 1.8, "il ne saute pas (%.2f blocs/s au plus)" % fast)
	t.check(turned < 1.0, "il tourne en douceur (%.2f radian/s)" % turned)
	t.check(legs < 8.0, "ses pieds non plus ne sautent pas (%.2f blocs/s)" % legs)
	t.check(before.origin.distance_to(walk.points[8].lerp(walk.points[9], 0.5)) < 0.1 and walk.is_over(148.1), "il arrive au bout")


func _test_halt() -> void:
	var walk := GiantWalk.make(_line(8), 0.0, {3: 20.0})
	var there := walk.body(walk.moment(12.0)).origin
	t.check(walk.moment(11.9).waiting < 0.0 and walk.moment(13.0).waiting >= 0.0 and walk.moment(13.0).wait_left > 18.9, "il s'arrête après son pas")
	t.check(walk.body(walk.moment(31.9)).origin.distance_to(there) < 0.001 and walk.moment(33.0).waiting < 0.0, "sans bouger, puis il repart")
	var last := walk.body(walk.moment(11.95)).origin.distance_to(there) / 0.05
	t.check(last < 0.2, "il ralentit avant (%.2f bloc/s)" % last)
	for clock: float in [2.0, 14.0, 34.5, 60.0]:
		var other := GiantWalk.from_network(walk.to_network())
		t.check(other.body(other.moment(clock)) == walk.body(walk.moment(clock)), "la même place chez chacun à %.0f s" % clock)


## Des forêts de plusieurs mondes : les jambes contre les vrais blocs des troncs, les pieds
## contre le sol montré.
func _test_ground() -> void:
	ShownGround.prepare_tables()
	var found := 0
	var near := INF
	var float_ := 0.0
	var steep := 0.0
	for s in GIANT_SEEDS:
		var shape := WorldShape.new(s + 40)
		var sites := GiantSites.make(shape)
		var way := PackedVector3Array()
		for i in 60:
			var h := WorldFeatures.hash2(s, i, 5)
			var c := Vector2i(30 + h % (WS.WORLD_SIZE / WS.TREE_CELL - 60), 30 + (h >> 11) % (WS.WORLD_SIZE / WS.TREE_CELL - 60))
			if shape.biome_at(c.x * WS.TREE_CELL, c.y * WS.TREE_CELL) == Biomes.FOREST:
				way = sites.way(c, c + Vector2i(9, 7), 2)
				if way.size() > 8:
					break
		if way.size() <= 8:
			continue
		found += 1
		var walk := GiantWalk.make(way, 0.0)
		for p in way:
			for i in 8:
				var q := Vector2(p.x, p.z) + Vector2.from_angle(TAU * i / 8.0) * WS.GREAT_GIANT_FOOT
				float_ = maxf(float_, p.y - ShownGround.surface_y(shape, q.x, q.y))
		for i in range(1, way.size()):
			steep = maxf(steep, absf(way[i].y - way[i - 1].y))
		for k in roundi(walk.duration * 2.0):
			var m := walk.moment(k * 0.5)
			var body := walk.body(m)
			var bones := GiantPose.walking(walk, m, k * 0.5).bones()
			for f in 2:
				var foot := body * bones[GiantPose.FOOT + f * 3].origin
				var knee := body * bones[GiantPose.SHIN + f * 3].origin
				var cell := Vector2i(floori(foot.x / WS.TREE_CELL), floori(foot.z / WS.TREE_CELL))
				for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					var tree := WorldFeatures.tree_cell(shape, cell.x + d.x, cell.y + d.y)
					if tree.w == 0:
						continue
					var trunk := Vector3(tree.x + 0.5, clampf(foot.y + 1.0, tree.z, tree.w), tree.y + 0.5)
					near = minf(near, Vector2(foot.x - trunk.x, foot.z - trunk.z).length() - WS.GREAT_GIANT_FOOT)
					var mid := foot.lerp(knee, 0.6)
					near = minf(near, Vector2(mid.x - trunk.x, mid.z - trunk.z).length() - 0.5)
	t.check(found >= GIANT_SEEDS - 1, "un chemin dans %d forêts sur %d" % [found, GIANT_SEEDS])
	t.check(near > 0.75, "aucune jambe dans un tronc (%.2f bloc de son milieu au plus près)" % near)
	t.check(float_ <= 0.3, "aucun pied qui flotte (%.2f)" % float_)
	t.check(steep <= WS.GREAT_GIANT_RISE, "aucune marche trop haute (%.1f)" % steep)


func _test_kept() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(183137)
	var from := Vector2i.ZERO
	var free_way := PackedVector3Array()
	var around := PackedVector3Array()
	var base := Rect2i()
	for i in 200: # près de la mer, une base ferme parfois tout : on cherche un pays ouvert
		var c := Vector2i(80 + i % 20 * 6, 120 + i / 20 * 6)
		free_way = GiantSites.make(shape).way(c, c + Vector2i(10, 0))
		if free_way.size() == 11:
			from = c
			base = Rect2i((from + Vector2i(5, 0)) * WS.TREE_CELL - Vector2i(10, 10), Vector2i(20, 20))
			around = GiantSites.make(shape, func(r: Rect2i) -> bool: return not r.intersects(base)).way(from, from + Vector2i(10, 0))
			if not around.is_empty():
				break
	t.check(free_way.size() == 11, "tout droit quand rien ne gêne")
	var inside := 0
	for p in around:
		inside += int(base.grow(2).has_point(Vector2i(floori(p.x), floori(p.z))))
	t.check(around.size() > 11 and inside == 0, "il fait le tour d'une base (%d pas)" % around.size())
	var closed := GiantSites.make(shape, func(_r: Rect2i) -> bool: return false)
	t.check(closed.way(from, from + Vector2i(10, 0)).is_empty(), "aucun chemin : rien, sans erreur")
	t.check(GiantSites.make(shape).way(from, from + Vector2i(10, 0)) == free_way, "le même chemin à chaque fois")


func _test_bad() -> void:
	var good := GiantWalk.make(_line(5), 1.0, {2: 3.0}).to_network()
	t.check(GiantWalk.from_network(good) != null, "une marche se relit")
	for bad: Array in [["points", null], ["points", PackedVector3Array([Vector3.ZERO])], ["points", PackedVector3Array([Vector3(NAN, 0, 0), Vector3.ONE, Vector3.UP])],
			["points", PackedVector3Array([Vector3.ONE, Vector3.ONE, Vector3.ONE])], ["start", "hier"], ["start", INF], ["halts", {"a": 1.0}], ["halts", {1: -1.0}], ["halts", 3]]:
		var one := good.duplicate()
		one[bad[0]] = bad[1]
		t.check(GiantWalk.from_network(one) == null, "refusé : %s = %s" % bad)
	t.check(GiantWalk.from_network(null) == null, "rien : rien")


func _test_giant_body() -> void:
	var limits := [900, 2500, 4000, 6000]
	for f in 4:
		var mesh := GiantMesh.build(f)
		var count := mesh.surface_get_array_index_len(0) / 3
		t.check(count <= limits[f] and count > limits[f] / 4, "finesse %d : %d triangles" % [f, count])
	# Ses jambes atteignent ses pieds, ses bras ses mains, à toute heure de sa marche.
	var walk := GiantWalk.make(_line(10, 5), 0.0, {4: 5.0})
	var gap := 0.0
	var loose := 0.0
	var low := INF
	for k in 200:
		var clock := k * 0.26
		var m := walk.moment(clock)
		for bow: float in ([0.0, 0.5, 1.0] if m.waiting >= 0.0 else [0.0]):
			var bones := GiantPose.walking(walk, m, clock, bow).bones()
			for q: Array in [[GiantPose.SHIN, GiantPose.LEG_LOW, Vector3(0, GiantPose.ANKLE, 0)], [GiantPose.FORE, GiantPose.ARM_LOW, Vector3.ZERO]]:
				for r: int in [0, 3]:
					var off := (bones[q[0] + r] * Vector3(0, -float(q[1]), 0)).distance_to(bones[q[0] + 1 + r] * (q[2] as Vector3))
					gap = maxf(gap, off if q[0] == GiantPose.SHIN else 0.0)
					loose = maxf(loose, off if q[0] == GiantPose.FORE else 0.0)
			low = minf(low, bones[GiantPose.PELVIS].origin.y)
	t.check(gap < 0.08 and loose < 0.08, "aucun membre ne se détache (jambes %.3f, bras %.3f)" % [gap, loose])
	t.check(low > 5.5, "il ne s'assied pas en marchant (%.1f)" % low)


func _test_lift() -> void:
	var plain := GiantWalk.make(_line(8), 0.0)
	var walk := GiantWalk.make(_line(8), 0.0, {}, {3: 5.0})
	t.check(is_equal_approx(walk.duration, plain.duration + 5.0 + WS.GREAT_GIANT_STEP * 0.3), "il prend son temps (%.1f s)" % walk.duration)
	t.check(is_equal_approx(walk.moment(17.0).t, 0.5) and walk.feet(walk.moment(17.0))[0]["air"] > 0.8, "le pied en l'air, il attend")
	var most := 0.0
	var before := walk.body(walk.moment(12.0)).origin
	for k in range(1, 400):
		var at := walk.body(walk.moment(12.0 + k * 0.05)).origin
		most = maxf(most, at.distance_to(before) / 0.05)
		before = at
	t.check(most < 1.8, "sans à-coup (%.2f)" % most)
	t.check(walk.moment(30.0).step == 4 and walk.body(walk.moment(60.0)).origin.distance_to(plain.body(plain.moment(60.0)).origin) < 0.001, "puis il finit son chemin")
	# Assis au bout, il se relève la nuit d'après.
	t.check(walk.seat(walk.moment(walk.duration + 20.0)) == 1.0 and walk.seat(walk.moment(20.0)) == 0.0, "au bout, il s'assied")
	var up := GiantWalk.make(_line(8), 0.0, {1: GiantWalk.SIT}, {}, 1)
	t.check(up.seat(up.moment(0.0)) == 1.0 and up.seat(up.moment(GiantWalk.SIT)) == 0.0 and up.bow(up.moment(4.0)) == 0.0, "il se relève sans se pencher")
	var other := GiantWalk.from_network(up.to_network())
	t.check(other.rises == 1 and other.halts == up.halts, "et chacun le voit se relever")


func _test_nights() -> void:
	t.check(DayCycle.night_number(1.9) == DayCycle.night_number(2.2) and DayCycle.night_number(2.26) == 3, "une nuit va d'une aube à l'autre")
	var came := 0
	for s in 40:
		for n in 30:
			came += int(GiantNight.comes(s, n))
	t.check(absf(came / 1200.0 - 1.0 / WS.GREAT_GIANT_EVERY) < 0.05, "une nuit sur trois (%d sur 1200)" % came)
	ShownGround.prepare_tables()
	var made := 0
	var sought := 0
	var seen := 0
	var bad := []
	for s in 4: # cinquante : tools/creatures/nuits_geant.gd
		var shape := WorldShape.new(s + 300)
		var spot := _forest_spot(shape, s)
		if spot == Vector3.ZERO:
			continue
		sought += 1
		var eyes := [[spot + Vector3.UP * WS.PLAYER_EYE_HEIGHT, 0.3]]
		var plan := GiantNight.plan(GiantSites.make(shape), spot, eyes, Vector2(spot.x + 300, spot.z), 60, s)
		if plan.is_empty():
			continue
		made += 1
		var pts: PackedVector3Array = plan["points"]
		var from := Vector2(pts[0].x - spot.x, pts[0].z - spot.z).length()
		var near := GiantNight.closest(pts, Vector2(spot.x, spot.z))
		if from < 100.0 or from > 142.0 or near < 16.0 or near > 60.0 or not GiantNight.is_hidden(shape, pts[0], eyes, true) or pts.size() > 60:
			bad.append([s, from, near, pts.size()])
		seen += int(GiantNight.sights(shape, eyes[0][0], pts) > 0)
		for i in range(2, pts.size()):
			if pts[i].distance_to(pts[i - 2]) < 1.0:
				bad.append([s, "demi-tour", i])
	t.check(made >= sought - 1 and sought >= 3, "un chemin dans %d forêts sur %d" % [made, sought])
	t.check(seen >= made - 1, "d'où l'on est, on le voit passer entre les arbres (%d sur %d)" % [seen, made])
	t.check(bad.is_empty(), "départ à 100-140 blocs, hors de vue ; passage à 16-60 (%s)" % [bad])


## Un endroit en pleine forêt, à découvert ; ZERO s'il n'y en a pas.
static func _forest_spot(shape: WorldShape, luck: int) -> Vector3:
	for i in 400:
		var h := WorldFeatures.hash2(luck, i, 9)
		var x := 250 + h % (WS.WORLD_SIZE - 500)
		var z := 250 + (h >> 12) % (WS.WORLD_SIZE - 500)
		var woods := 0
		for k in 8:
			var p := Vector2(x, z) + Vector2.from_angle(TAU * k / 8.0) * 50.0
			woods += int(shape.biome_at(floori(p.x), floori(p.y)) == Biomes.FOREST)
		if woods >= 7 and shape.biome_at(x, z) == Biomes.FOREST:
			return Vector3(x + 0.5, shape.surface_height(x, z), z + 0.5)
	return Vector3.ZERO


## Le serveur, la nuit, et quelqu'un en forêt.
func _night_server(phase := 0.81) -> GameServer:
	var server := await _ready_server(phase)
	var p := ServerPlayer.new(20, "Ana", "")
	p.arrived = true
	p.position = _forest_spot(server.world.shape, 1)
	server.players[20] = p
	server.great_keeper.clock = 100.0 # la même nuit à chaque fois
	server.great_keeper.giant.pace = func(_p: ServerPlayer) -> float: return 3.0
	return server


## Le temps passe, à pas fixe ; un chemin qui se prépare ne le retarde pas.
func _pass(server: GameServer, until: Callable, most: float, each := Callable()) -> bool:
	var keeper := server.great_keeper
	keeper.set_physics_process(false)
	var end := keeper.clock + most
	while keeper.clock < end and not until.call():
		if keeper.giant._task >= 0:
			keeper.giant.finish()
			keeper.giant._take_plan()
		server.world_time += 0.25 / WS.DAY_LENGTH
		if each.is_valid():
			each.call()
		keeper._since_check = 0.0
		keeper._physics_process(0.25)
	await t.process_frame
	return until.call()


func _test_visit() -> void:
	var server := await _night_server(0.6)
	var keeper := server.great_keeper
	var giant := keeper.giant
	var p: ServerPlayer = server.players[20]
	t.check(p.position != Vector3.ZERO, "une forêt")
	await _pass(server, func() -> bool: return giant.walk != null, 60.0)
	t.check(giant.walk == null and not keeper.doing.has(GreatBeasts.GIANT), "absent le jour")
	server.world_time = 0.81
	t.check(await _pass(server, func() -> bool: return giant.walk != null, 40.0), "la première nuit en forêt, il vient")
	if giant.walk == null:
		_end(server)
		return
	t.check(GiantWalk.from_network(keeper.entry(GreatBeasts.GIANT)["walk"]) != null, "et chacun le reçoit")
	var near := [INF]
	var fast := [0.0]
	var last := [giant.walk.body(giant.walk.moment(keeper.clock)).origin]
	var passed := [false]
	var each := func() -> void:
		var at := giant.walk.body(giant.walk.moment(keeper.clock)).origin
		if not passed[0]:
			near[0] = minf(near[0], Vector2(at.x - p.position.x, at.z - p.position.z).length())
		fast[0] = maxf(fast[0], at.distance_to(last[0]) / 0.25)
		last[0] = at
		var way := at - p.position
		p.yaw = atan2(-way.x, -way.z) # on le suit des yeux, puis à pied
		passed[0] = passed[0] or way.length() > near[0] + 10.0
		if passed[0]:
			p.position = at + Vector3(0, 0, 25)
	await _pass(server, func() -> bool: return DayCycle.phase(server.world_time) > 0.24 and DayCycle.phase(server.world_time) < 0.3, 700.0, each)
	t.check(near[0] >= 28.0 and near[0] <= 62.0, "il passe à %.0f blocs" % near[0])
	t.check(fast[0] < 2.2, "sans jamais sauter, chemin prolongé compris (%.2f)" % fast[0])
	t.check(p.great.has("giant") and p.journal.has(Journal.GRANDES, GreatBeasts.GIANT), "vu : sa page est au carnet")
	t.check(giant.walk != null and giant.walk.moment(keeper.clock).over and keeper.doing[GreatBeasts.GIANT]["activity"] == GreatRoute.Activity.REST, "à l'aube, il est assis")
	var mound := giant.walk.body(giant.walk.moment(keeper.clock)).origin
	p.position = mound + Vector3(190, 0, 0)
	await _pass(server, func() -> bool: return giant.walk == null, 60.0)
	if giant.walk == null:
		t.check(false, "la butte est partie")
		_end(server)
		return
	t.check(giant.walk != null, "la butte reste : quelqu'un est à 190 blocs")
	# La nuit d'après, il se relève.
	server.world_time = 1.81
	var stood := await _pass(server, func() -> bool: return giant.walk.rises > 0, 40.0)
	t.check(stood and giant.walk.body(giant.walk.moment(keeper.clock)).origin.distance_to(mound) < 0.3, "le soir, il se relève au même endroit")
	await _pass(server, func() -> bool: return false, 60.0)
	var there := giant.walk.body(giant.walk.moment(keeper.clock)).origin
	t.check(there.distance_to(mound) > 20.0, "et s'en va")
	p.position = there + Vector3(50, 0, 0)
	server.world_time = 2.24
	await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting > 12.0, 60.0)
	p.position = giant.walk.body(giant.walk.moment(keeper.clock)).origin + Vector3(230, 0, 0)
	await _pass(server, func() -> bool: return giant.walk == null, 20.0)
	t.check(giant.walk == null and not keeper.doing.has(GreatBeasts.GIANT), "plus personne : il n'est plus là")
	server.world_time = 2.0 + 0.23
	await _pass(server, func() -> bool: return giant.walk != null, 20.0)
	t.check(giant.walk == null, "trop près de l'aube, il ne part pas")
	_end(server)


func _test_still() -> void:
	var server := await _night_server()
	var keeper := server.great_keeper
	var giant := keeper.giant
	var p: ServerPlayer = server.players[20]
	if not await _pass(server, func() -> bool: return giant.walk != null, 40.0):
		t.check(false, "il vient")
		_end(server)
		return
	await _pass(server, func() -> bool: return false, 30.0)
	# Quelqu'un marche à côté de lui, puis ne bouge plus.
	var moving := [true]
	giant.pace = func(_p: ServerPlayer) -> float: return 2.0 if moving[0] else 0.0
	var beside := func() -> void:
		if moving[0]:
			p.position = giant.walk.body(giant.walk.moment(keeper.clock)).origin + Vector3(7, 0, 0)
	await _pass(server, func() -> bool: return false, 20.0, beside)
	t.check(giant.walk.halts.is_empty(), "qui marche avec lui ne l'arrête pas")
	moving[0] = false
	await _pass(server, func() -> bool: return false, 3.5)
	t.check(giant.walk.halts.is_empty(), "trois secondes : pas encore")
	t.check(await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting >= 0.0, 10.0), "quatre : il finit son pas et s'arrête")
	await _pass(server, func() -> bool: return false, 6.0)
	t.check(giant.walk.bow(giant.walk.moment(keeper.clock)) > 0.95 and p.great.has("giant"), "il se penche")
	var from := keeper.clock
	await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting < 0.0, 200.0)
	t.check(absf(keeper.clock - from - 114.0) < 3.0, "deux minutes (%.0f s)" % (keeper.clock - from + 6.0))
	var count := giant.walk.halts.size()
	await _pass(server, func() -> bool: return false, 40.0)
	t.check(giant.walk.halts.size() == count, "puis il reprend sa route, sans s'arrêter encore pour le même")
	# Sous son pied : il attend, le pied en l'air.
	giant.pace = func(_p: ServerPlayer) -> float: return 2.0
	var under := func() -> void:
		var m := giant.walk.moment(keeper.clock)
		if giant.walk.lifts.is_empty():
			p.position = giant.walk.spot(m.step + 1)
	t.check(await _pass(server, func() -> bool: return not giant.walk.lifts.is_empty(), 20.0, under), "quelqu'un sous son pied : il le garde en l'air")
	await _pass(server, func() -> bool: return false, 12.0)
	t.check(is_equal_approx(giant.walk.moment(keeper.clock).t, 0.5), "tant qu'on y est")
	p.position += Vector3(30, 0, 0)
	t.check(await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).t > 0.9, 8.0), "puis il le pose")
	# Seul, il ne reste pas penché dans le vide.
	giant._welcomed.clear()
	giant.pace = func(_p: ServerPlayer) -> float: return 0.0
	var stay := func() -> void:
		if giant.walk.moment(keeper.clock).waiting < 0.0:
			p.position = giant.walk.body(giant.walk.moment(keeper.clock)).origin + Vector3(6, 0, 0)
	await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting > 5.0, 30.0, stay)
	p.position += Vector3(60, 0, 0)
	from = keeper.clock
	t.check(await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting < 0.0, 30.0), "tous partis : il se redresse (%.0f s)" % (keeper.clock - from))
	_end(server)


func _test_built() -> void:
	var server := await _night_server()
	var keeper := server.great_keeper
	var giant := keeper.giant
	if not await _pass(server, func() -> bool: return giant.walk != null, 40.0):
		t.check(false, "il vient")
		_end(server)
		return
	await _pass(server, func() -> bool: return false, 20.0)
	var m := giant.walk.moment(keeper.clock)
	var there := giant.walk.points[m.step + 4]
	var cell := Vector3i(floori(there.x), floori(there.y) + 1, floori(there.z))
	server.world.edits.set_block(cell, Blocks.PLANKS, Blocks.AIR)
	var close := [INF]
	await _pass(server, func() -> bool: return false, 90.0, func() -> void:
		for f in giant.walk.feet(giant.walk.moment(keeper.clock)):
			if f["air"] == 0.0:
				close[0] = minf(close[0], Vector2(f["pos"].x - cell.x, f["pos"].z - cell.z).length()))
	t.check(close[0] > 3.0, "ses pieds restent loin de ce qu'on a posé (%.1f)" % close[0])
	t.check(not giant.walk.moment(keeper.clock).over, "il a trouvé un autre passage")
	# L'aube : rien contre ce qu'on a bâti, et un chemin fini trop tard ne le relève pas.
	giant.finish()
	m = giant.walk.moment(keeper.clock)
	var soon := (giant.walk.points[m.step + 1].lerp(giant.walk.points[m.step], 0.5)).floor()
	server.world.edits.set_block(Vector3i(soon) + Vector3i.UP * 2, Blocks.PLANKS, Blocks.AIR)
	var rank := giant._seat_rank(m.step + GiantKeeper.AHEAD)
	t.check(rank > m.step + GiantKeeper.AHEAD, "il ne s'assied pas contre une construction")
	t.check(WS.GREAT_GIANT_SEAT_ROOM > GiantMesh.MOUND.z, "la place gardée couvre sa butte")
	server.world_time = floorf(server.world_time) + 1.0 + WS.GREAT_GIANT_SIT + 0.001
	giant._watch_way(giant.walk.moment(keeper.clock))
	var count := giant.walk.points.size()
	var longer := giant.walk.points.duplicate()
	longer.append(longer[-1] + Vector3(6, 0, 0))
	giant._planned = {"points": longer, "arrived": false}
	giant._take_plan()
	t.check(giant.walk.points.size() == count, "un chemin fini après l'aube ne sert plus")
	# Fermer la partie pendant une recherche : on ne l'attend pas.
	giant._plan(func(sites: GiantSites) -> Dictionary:
		while not sites.stopped:
			OS.delay_msec(5)
		return {})
	var t0 := Time.get_ticks_msec()
	giant.close()
	t.check(Time.get_ticks_msec() - t0 < 1000, "la partie se ferme sans attendre son chemin")
	_end(server)


## Un monde de la 0.17 ou de la 0.18, où il n'était qu'une place vide dans le fichier : il
## vient à la première nuit en forêt. L'option décochée, il n'est pas là, et rien n'est
## réécrit.
func _test_real_world() -> void:
	t._cleanup_test_world()
	var server := _open({WS.RULE_GREAT_BEASTS: true})
	t.check(await _found(server.great_keeper) and server.great_keeper.saved[GreatBeasts.GIANT] == {} and server.great_keeper.giant != null, "cochée : il est là, sans rien d'écrit")
	server.save_all()
	t._stop_server_only()
	server = _open()
	var keeper := server.great_keeper
	t.check(await _found(keeper), "le monde se rouvre")
	_stub(server)
	server.set_world_time(floorf(server.world_time) + 0.81)
	var p := ServerPlayer.new(20, "Ana", "")
	p.arrived = true
	p.position = _forest_spot(server.world.shape, 1)
	server.players[20] = p
	t.check(await _pass(server, func() -> bool: return keeper.giant.walk != null, 60.0), "la nuit, en forêt : il se met en marche")
	server.players.clear()
	server.save_all()
	_stop(server)
	var kept := FileAccess.get_file_as_string(_file())
	t.check(WorldShelf.set_options(t.TEST_WORLD, {WS.RULE_GREAT_BEASTS: false})["ok"], "décochée sur sa fiche")
	server = _open()
	t.check(server.great_keeper == null, "ni lui, ni les autres")
	server.save_all()
	t._stop_server_only()
	t.check(kept.contains("night") and FileAccess.get_file_as_string(_file()) == kept, "et sa dernière nuit reste écrite")
	t._cleanup_test_world()


func _test_giant_view() -> void:
	var walk := GiantWalk.make(_line(8), 10.0, {3: 20.0})
	var before: Array[Transform3D] = []
	var jump := 0.0
	for k in 1200: # il marche, s'arrête, se penche, repart, s'assied : jamais un os ne saute
		var clock := 10.0 + k * 0.1
		var now := GiantPose.living(walk, walk.moment(clock), clock).bones()
		for i in now.size():
			if not before.is_empty():
				jump = maxf(jump, now[i].origin.distance_to(before[i].origin))
		before = now
	t.check(jump < 0.75, "aucun os ne saute (%.2f bloc en un dixième de seconde)" % jump)
	var seated := GiantPose.living(walk, walk.moment(200.0), 200.0)
	t.check(seated.hips.y < 2.5 and seated.bones()[GiantPose.HEAD].origin.y < 5.5, "assis, il est bas (tête à %.1f)" % seated.bones()[GiantPose.HEAD].origin.y)
	var field := GreatField.new()
	field.receive({"key": GreatBeasts.GIANT, "clock": 12.0, "activity": GreatRoute.Activity.MOVING, "route": GreatRoute.standing(Vector3.ONE).to_network(), "walk": walk.to_network()})
	t.check(field.beasts[GreatBeasts.GIANT]["walk"] != null and field.place(GreatBeasts.GIANT).origin.distance_to(walk.body(walk.moment(field.clock.time)).origin) < 0.01, "sa place est celle de sa marche")
	field.world = World.new() # sans relief : l'allure de base
	field.player = Player.new()
	t.root.add_child(field)
	field.set_process(false)
	var me := Node3D.new()
	me.position = walk.body(walk.moment(30.0)).origin + Vector3(5, 0, 0)
	t.root.add_child(me)
	GiantView.prepare(VisualSettings.quality())
	while field.giant == null:
		field._keep_giant(0.1)
		await t.process_frame
	field.giant.me = me
	for clock: float in [12.0, 30.0, 45.0, 75.0, 200.0]: # il marche, se penche, repart, s'assied
		field.giant.play(walk, clock, 0.1)
		var over := walk.moment(clock).over
		t.check(field.giant.visible and field.giant.view.mound.visible == over and field.giant.view.body.visible != over, "à %.0f s, dessiné%s" % [clock, " : sa butte" if over else ""])
	t.check(field.giant._wall.collision_layer == VeinField.BODY_LAYER, "sa butte arrête le joueur")
	var lies: Vector3 = field.giant._where
	var side := lies + Vector3(9, 1.5, 0)
	var hit := field.aim(side, Vector3.LEFT, 8.0)
	t.check(hit > 3.0 and hit < 6.0 and field.aim(side, Vector3.RIGHT, 8.0) == INF, "elle arrête la visée (à %.1f blocs)" % hit)
	me.position = lies + Vector3(6, 0, 0)
	t.check(field.fills_mound(Vector3i(lies.floor()) + Vector3i(0, 2, 0)) and not field.fills_mound(Vector3i(lies.floor()) + Vector3i(0, -3, 0))
		and not field.fills_mound(Vector3i(lies.floor()) + Vector3i(7, 1, 0)), "rien ne se pose dedans ; dessous et à côté, si")
	t.check(field.touch_text() == GreatField.MOUND_TEXT, "et un clic le dit")
	field.giant.play(walk, 30.0, 0.1)
	_test_camera_body(field, walk)
	t.check(field.giant._wall.collision_layer == 0, "debout, il n'arrête personne")
	me.position = walk.body(walk.moment(200.0)).origin
	field.giant.play(walk, 200.0, 0.1)
	t.check(field.giant._wall.collision_layer == 0, "qui est dessous n'y est pas enfermé")
	me.position += Vector3(500, 0, 0)
	field.giant.play(walk, 30.0, 0.1)
	t.check(not field.giant.visible, "loin, il ne se dessine pas")
	field.receive({"key": GreatBeasts.GIANT, "clock": 13.0, "route": null})
	field._keep_giant(0.1)
	t.check(not field.beasts.has(GreatBeasts.GIANT) and field.giant == null, "parti : oublié")
	me.free()
	field.player.free()
	field.world.free()
	field.free()
	var mound := GiantMesh.mound(3).surface_get_array_index_len(0) / 3
	t.check(mound > 100 and mound < 1500, "sa butte : %d triangles" % mound)


## Son corps debout, pour la caméra : elle s'arrête devant, la visée et les pas non ; et les
## formes simples suivent bien celui que l'on dessine.
func _test_camera_body(field: GreatField, walk: GiantWalk) -> void:
	var place: Transform3D = field.giant.view.global_transform
	var chest: Vector3 = place * field.giant._pose.bones()[GiantPose.CHEST].origin
	var way := place.basis.x
	var at := field.aim_camera(chest + way * 9.0, -way, 12.0)
	t.check(at > 4.0 and at < 8.5 and field.aim(chest + way * 9.0, -way, 12.0) == INF and not field.fills_mound(Vector3i(chest.floor())), "debout, la caméra s'arrête devant lui (%.1f), rien d'autre" % at)
	t.check(field.aim_camera(chest, way, 12.0) == INF, "qui est déjà dedans en sort")
	var shapes := GiantPose.rest().volumes()
	var out := 0
	var points: PackedVector3Array = GiantMesh.build(0).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for p in points:
		out += int(GiantPose.gap(shapes, p) > 0.6)
	t.check(out < points.size() * 0.05, "ces formes suivent son corps (%d points sur %d dépassent)" % [out, points.size()])


## --essai-geant : déposé en forêt, le soir ; il part vers nous.
func _test_giant_trial() -> void:
	var asked := Asked.new()
	t.check(not GiantTrial.launch(asked, PackedStringArray([DragonTrial.OPTION])) and GiantTrial.number == 0, "sans l'option : rien")
	t.check(GiantTrial.launch(asked, PackedStringArray([GiantTrial.OPTION])) and asked.with == [GiantTrial.SEED, {WS.RULE_GREAT_BEASTS: true}], "un monde neuf (%s)" % asked.world)
	t.check(load("res://scenes/main.gd").last_world(PackedStringArray([asked.world, "Ailleurs"])) == "Ailleurs", "jamais proposé à la place du sien")
	GiantTrial._launched = false
	t._cleanup_test_world()
	t._session = t.root.get_node("Session")
	t._session.start_solo(t.TEST_WORLD, GiantTrial.SEED, WS.RULES_DEFAULT, false, asked.with[1])
	t._game = load("res://scenes/game.tscn").instantiate()
	t.root.add_child(t._game)
	var game: Node = t._game
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000 and not (game.great_field != null and game.great_field.giant != null):
		await t.physics_frame
	var server: GameServer = game.server
	var me := server.get_player(WS.SERVER_PEER_ID)
	t.check(GiantNight.in_forest(server.world.shape, me.position) and not GreatKeeper.is_day(server.world_time), "en forêt, la nuit")
	t.check(game.great_field.giant != null and server.great_keeper.giant.walk != null, "il marche, et se dessine")
	t._stop_game()
	t._cleanup_test_world()
	t.check(GiantTrial.number == 0, "la partie finie, l'essai aussi")
