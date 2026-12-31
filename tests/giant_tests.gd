extends "res://tests/great_flight_tests.gd"
## Tests du géant de mousse (docs/plan_creatures.md §3.3 et §9, étape G5) : sa marche, là où
## il pose les pieds, son corps. "--only=géant de mousse".

const GIANT_SEEDS := 6

var _searches := 0 # chemins cherchés par _pass


func run() -> void:
	t._test("géant de mousse : ses pas, sans glisser ni sauter", _test_walk)
	t._test("géant de mousse : il s'arrête et repart", _test_halt)
	t._test("géant de mousse : jamais dans un tronc, jamais un pied en l'air", _test_ground)
	t._test("géant de mousse : rien de bâti sous ses pas", _test_kept)
	t._test("géant de mousse : ce qui ne se lit pas", _test_bad)
	t._test("géant de mousse : son corps", _test_giant_body)
	t._test("géant de mousse : le pied qu'il garde en l'air", _test_lift)
	t._test("géant de mousse : le pas qu'il reprend", _test_taken_back)
	t._test("géant de mousse : ses nuits, d'où il part, où il passe", _test_nights)
	t._test("géant de mousse : il vient la nuit, et s'assied à l'aube", _test_visit)
	t._test("géant de mousse : quatre secondes sans bouger", _test_still)
	t._test("géant de mousse : on bâtit devant lui", _test_built)
	t._test("géant de mousse : on lui ferme le passage juste devant lui", _test_shut)
	t._test("géant de mousse : une lanterne près de soi, à son approche", _test_lantern)
	t._test("géant de mousse : à l'aube, on prend sa place", _test_seat_taken)
	t._test("géant de mousse : il se penche vers qui est devant lui et le voit", _test_faces)
	t._test("géant de mousse : droit devant lui, sans bouger", _test_in_front)
	t._test("géant de mousse : ce qu'il évite, et ce qui ne le gêne pas", _test_avoids)
	t._test("géant de mousse : assis, sur quel sol", _test_seat_cost)
	t._test("géant de mousse : le dragon ne se couche pas sur lui", _test_dragon_apart)
	t._test("géant de mousse : dormir", _test_sleep)
	t._test("géant de mousse : la nuit d'un autre", _test_others)
	t._test("géant de mousse : chacun son tour", _test_turns)
	t._test("géant de mousse : la même nuit, rouverte", _test_same_night)
	t._test("géant de mousse : penché, son visage et ses mains", _test_bowed)
	t._test("géant de mousse : sa butte, contre soi et sous ses pieds", _test_mound)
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
	# Une bosse, un creux : il lève le pied par-dessus et le repose, sans le laisser tomber.
	var hilly := _line(8)
	hilly[3].y += 3.5
	hilly[5].y -= 3.0
	var over := GiantWalk.make(hilly, 0.0)
	var drop := 0.0
	for k in 36 * 60:
		for f in 2:
			drop = maxf(drop, absf(over.feet(over.moment((k + 1) / 60.0))[f]["pos"].y - over.feet(over.moment(k / 60.0))[f]["pos"].y))
	t.check(drop < 0.15, "un pied ne tombe pas d'un coup derrière une bosse (%.2f bloc en une image)" % drop)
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


## Il se ravise en plein pas : le pied revient d'où il vient, et il s'arrête là. Rien ne
## saute, ni à l'instant où cela se décide, ni après.
func _test_taken_back() -> void:
	var plain := GiantWalk.make(_line(8, 4), 0.0)
	var held := GiantWalk.make(_line(8, 4), 0.0, {}, {3: 6.0})
	for back: Array in [["tout juste levé", plain, 12.0 + 0.1 * WS.GREAT_GIANT_STEP, Vector3(0.12, GiantWalk.TURNS, 0.0)],
			["au plus tard", plain, 12.0 + GiantWalk.LATE * WS.GREAT_GIANT_STEP, Vector3(GiantWalk.LATE + 0.02, GiantWalk.TURNS, 0.0)],
			["déjà en l'air", held, 20.0, Vector3(GiantWalk.SLOWS, GiantWalk.EASES, 20.0 - 12.0 - 0.65 * WS.GREAT_GIANT_STEP)]]:
		var was: GiantWalk = back[1]
		var walk := GiantWalk.make(_line(8, 4), 0.0, {3: 20.0}, {}, 0, {3: back[3]})
		var gap := 0.0
		for k in range(240, roundi(float(back[2]) * 20.0) + 1): # ce pas-là
			gap = maxf(gap, walk.body(walk.moment(k * 0.05)).origin.distance_to(was.body(was.moment(k * 0.05)).origin))
		t.check(gap < 0.001, "%s : ce qu'il a déjà fait de ce pas ne change pas (%.4f)" % [back[0], gap])
		var most := [0.0, 0.0]
		var body := walk.body(walk.moment(12.0)).origin
		var foot: Vector3 = walk.feet(walk.moment(12.0))[0]["pos"]
		var peak := 0.0
		var halted := 0.0
		for k in range(1, 900):
			var m := walk.moment(12.0 + k * 0.05)
			var at := walk.body(m).origin
			var pos: Vector3 = walk.feet(m)[0]["pos"]
			most[0] = maxf(most[0], at.distance_to(body) / 0.05)
			most[1] = maxf(most[1], pos.distance_to(foot) / 0.05)
			body = at
			foot = pos
			peak = maxf(peak, m.t if m.back >= 0.0 else 0.0)
			if m.waiting >= 0.0 and halted == 0.0:
				halted = 12.0 + k * 0.05
				t.check(m.step == 3 and at.distance_to(walk.halted(3).origin) < 0.001 and pos.distance_to(walk.spot(2)) < 0.001, "%s : les deux pieds là où ils étaient" % back[0])
		t.check(peak > 0.2 and peak < GiantWalk.LAND, "%s : le pied ne se pose pas plus loin (%.2f)" % [back[0], peak])
		t.check(halted > 0.0 and halted - float(back[2]) < 7.0, "%s : arrêté %.1f s après" % [back[0], halted - float(back[2])])
		t.check(most[0] < 1.8 and most[1] < 8.0, "%s : sans à-coup (%.2f, un pied %.2f)" % [back[0], most[0], most[1]])
		t.check(absf(walk.duration - plain.duration - halted + 12.0 - 20.0) < 0.06, "%s : puis il fait ce pas d'un trait" % back[0])
		var other := GiantWalk.from_network(walk.to_network())
		for clock: float in [14.0, 17.0, 30.0, 50.0]:
			t.check(other.body(other.moment(clock)) == walk.body(walk.moment(clock)), "%s : la même place chez chacun à %.0f s" % [back[0], clock])
	var v := plain.to_network()
	v.erase("backs")
	t.check(GiantWalk.from_network(v).backs.is_empty(), "sans pas repris : aucun")
	for bad: Variant in [[], {"3": Vector3(0.4, 0.2, 0)}, {3: Vector2(0.4, 0.2)}, {3: Vector3(NAN, 0.2, 0)}, {3: Vector3(0.4, 0.0, 0)}, {3: Vector3(-0.1, 0.2, 0)}, {3: Vector3(0.9, 0.2, 0)}, {3: Vector3(0.4, 0.2, -1)}]:
		v["backs"] = bad
		t.check(GiantWalk.from_network(v) == null, "illisible : %s" % [bad])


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
			_searches += 1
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
	var noted := [INF]
	var each := func() -> void:
		var at := giant.walk.body(giant.walk.moment(keeper.clock)).origin
		if not p.great.has("giant"):
			noted[0] = p.position.distance_to(at)
		if not passed[0]:
			near[0] = minf(near[0], Vector2(at.x - p.position.x, at.z - p.position.z).length())
		fast[0] = maxf(fast[0], at.distance_to(last[0]) / 0.25)
		last[0] = at
		var way := at - p.position
		p.yaw = atan2(-way.x, -way.z) # on le suit des yeux, puis à pied
		passed[0] = passed[0] or way.length() > near[0] + 10.0
		if passed[0]:
			p.position = at + Vector3(0, 0, 25)
	await _pass(server, func() -> bool: return server.world_time > 1.0 + WS.GREAT_GIANT_SIT and giant.walk.moment(keeper.clock).over, 700.0, each)
	t.check(near[0] >= 28.0 and near[0] <= 62.0, "il passe à %.0f blocs" % near[0])
	t.check(fast[0] < 2.2, "sans jamais sauter, chemin prolongé compris (%.2f)" % fast[0])
	t.check(p.great.has("giant") and p.journal.has(Journal.GRANDES, GreatBeasts.GIANT), "vu : sa page est au carnet")
	t.check(noted[0] < maxf(41.0, near[0] + 9.0), "écrite quand il est là, pas du plus loin qu'on le devine (à %.0f blocs)" % noted[0])
	await _pass(server, func() -> bool: return false, 1.0)
	t.check(DayCycle.phase(server.world_time) < 0.33, "avant huit heures (%s)" % DayCycle.clock_text(server.world_time))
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
	await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting > 12.0, 150.0)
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
	# Quelqu'un marche devant lui, puis ne bouge plus.
	var moving := [true]
	giant.pace = func(_p: ServerPlayer) -> float: return 2.0 if moving[0] else 0.0
	var beside := func() -> void:
		if moving[0]:
			p.position = _before(server, giant.walk.moment(keeper.clock).step + 2, 7.0)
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
			p.position = _before(server, giant.walk.moment(keeper.clock).step + 1, 6.0)
	await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting > 5.0, 30.0, stay)
	p.position += Vector3(60, 0, 0)
	from = keeper.clock
	t.check(await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting < 0.0, 30.0), "tous partis : il se redresse (%.0f s)" % (keeper.clock - from))
	t.check(giant._welcomed[p.key] - keeper.clock <= WS.GREAT_GIANT_AGAIN + 1.0, "et peut le saluer de nouveau dans %.0f s" % (giant._welcomed[p.key] - keeper.clock))
	# Un arrêt décidé pour le pas suivant, puis on vient à sa rencontre : il se ravise, et ne
	# se penche qu'une fois.
	giant._welcomed.clear()
	await _pass(server, func() -> bool:
		var m := giant.walk.moment(keeper.clock)
		return m.waiting < 0.0 and m.t > 0.25 and m.t < 0.35 and not giant.walk.halts.has(m.step), 30.0)
	var step := giant.walk.moment(keeper.clock).step
	giant.walk.halts[step + 1] = WS.GREAT_GIANT_WELCOME
	giant.walk.count()
	p.position = _before(server, step, 7.0)
	var bows := {}
	await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).step > step + 1, 260.0, func() -> void:
		if giant.walk.bow(giant.walk.moment(keeper.clock)) > 0.5:
			bows[giant.walk.moment(keeper.clock).step] = true)
	t.check(bows.keys() == [step], "se ravisant, il ne se penche pas deux fois de suite (pas %s, au %d)" % [bows.keys(), step])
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
	var other := WorkerThreadPool.add_task(func() -> void: pass) # peu pressée, comme un carré du relief
	while not WorkerThreadPool.is_task_completed(other) and Time.get_ticks_msec() - t0 < 2000:
		OS.delay_msec(5)
	t.check(WorkerThreadPool.is_task_completed(other), "sa recherche ne retient pas le pays qui se dessine")
	t0 = Time.get_ticks_msec()
	giant.close()
	WorkerThreadPool.wait_for_task_completion(other)
	t.check(Time.get_ticks_msec() - t0 < 1000, "la partie se ferme sans attendre son chemin")
	_end(server)


## Une lanterne ou un feu posé sur le point où il va mettre le pied dans deux pas : penché,
## au début d'un pas, à la fin. Sa recherche dure trois secondes et demie. Il finit son pas,
## attend debout, et repart par ailleurs ; sans passage, il s'assied là.
func _test_shut() -> void:
	var server := await _night_server()
	var keeper := server.great_keeper
	var giant := keeper.giant
	var p: ServerPlayer = server.players[20]
	if not await _walking(server):
		_end(server)
		return
	for when: Array in [["penché", -1.0], ["au début d'un pas", 0.2], ["en plein pas", 0.5], ["à la fin", 0.8], ["enfermé", 0.5]]:
		var pace := [0.0]
		giant.pace = func(_p: ServerPlayer) -> float: return pace[0]
		if when[1] < 0.0:
			await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting > 6.0, 60.0, func() -> void:
				if giant.walk.halts.is_empty():
					p.position = _before(server, giant.walk.moment(keeper.clock).step + 1, 8.0))
		else:
			p.position = giant.walk.points[0] + Vector3(0, 0, 400)
			await _pass(server, func() -> bool: return absf(giant.walk.moment(keeper.clock).t - when[1]) < 0.03, 20.0)
		var m := giant.walk.moment(keeper.clock)
		var from := m.step
		var there := giant.walk.points[from + 2]
		var cell := Vector3i(floori(there.x), server.world.shape.surface_height(floori(there.x), floori(there.z)), floori(there.z))
		if when[0] == "enfermé":
			p.position = there
			_fence_in(server, p)
			p.position += Vector3(0, 0, 400)
		else:
			server.world.edits.set_block(cell, Blocks.LANTERN, Blocks.AIR)
		var beats := 0
		var searches := 0
		var close := INF
		var leap := 0.0
		var before := giant.walk.body(m).origin
		for k in 720: # trois minutes au plus
			if giant._task >= 0: # sa recherche dure, comme en vrai
				beats += 1
				if beats % 14 == 0:
					searches += 1
					giant.finish()
					giant._take_plan()
			m = giant.walk.moment(keeper.clock)
			for f in giant.walk.feet(m):
				if f["air"] == 0.0:
					close = minf(close, Vector2(f["pos"].x - cell.x - 0.5, f["pos"].z - cell.z - 0.5).length())
			leap = maxf(leap, giant.walk.body(m).origin.distance_to(before))
			before = giant.walk.body(m).origin
			if m.over or m.step > from + 6:
				break
			if k == 30:
				pace[0] = 3.0
				p.position += Vector3(60, 0, 0) # penché : on s'en va
			server.world_time += 0.25 / WS.DAY_LENGTH
			keeper._since_check = 0.0
			keeper._physics_process(0.25)
		await t.process_frame
		if when[0] == "enfermé":
			t.check(m.over and searches <= 4, "enfermé : il s'assied là, après %d recherches" % searches)
			break
		t.check(not m.over, "%s : il repart et marche encore (%d recherches)" % [when[0], searches])
		if m.over:
			break
		t.check(close > 2.5, "%s : loin de ce qu'on a posé (%.1f)" % [when[0], close])
		t.check(leap < 0.9, "%s : sans bond (%.2f en un quart de seconde)" % [when[0], leap])
	_end(server)


## On se met devant lui, on pose une lanterne à côté de soi, on ne bouge plus. S'il cherche
## un autre passage, il n'a salué personne.
func _test_lantern() -> void:
	var server := await _night_server()
	var keeper := server.great_keeper
	var giant := keeper.giant
	var p: ServerPlayer = server.players[20]
	if not await _walking(server):
		_end(server)
		return
	var night := server.world_time
	# Son chemin trouvé juste comme son dernier pas commence : il ne s'arrête pas pour rien.
	await _pass(server, func() -> bool:
		var now := giant.walk.moment(keeper.clock)
		return now.t < 0.06 and now.waiting < 0.0 and now.back < 0.0 and giant.walk.points.size() > now.step + 5, 60.0)
	var here := giant.walk.moment(keeper.clock)
	var points := giant.walk.points.duplicate()
	giant._cut(here.step + 2)
	giant._kept = true # il cherche encore
	giant._wait_for_way(here)
	var planned: bool = giant.walk.steps() == here.step and giant.walk.halts.has(here.step + 1)
	giant._planned = {"points": points, "arrived": false}
	giant._take_plan()
	t.check(planned and giant.walk.points == points and not giant.walk.halts.has(here.step + 1), "son chemin trouvé à temps, il ne s'arrête pas pour rien")
	var stood := 0 # fois où il est resté debout, sans se pencher
	var wrong := 0
	for turn in 6:
		server.world_time = night
		giant.pace = func(_p: ServerPlayer) -> float: return 3.0
		p.position = giant.walk.points[0] + Vector3(0, 0, 400)
		var at: float = [0.2, 0.75, 0.5, 0.9][turn % 4]
		await _pass(server, func() -> bool: return absf(giant.walk.moment(keeper.clock).t - at) < 0.03 and giant.walk.points.size() > giant.walk.moment(keeper.clock).step + 5, 60.0)
		keeper._said.clear()
		giant._welcomed.clear()
		var m := giant.walk.moment(keeper.clock)
		var way := (giant.walk.points[m.step + 2] - giant.walk.points[m.step + 1]).normalized()
		p.position = giant.walk.points[m.step + 2] + way
		p.position.y = server.world.shape.surface_height(floori(p.position.x), floori(p.position.z))
		_look(p, giant.walk.body(m).origin + Vector3.UP * 9.0)
		giant.pace = func(_p: ServerPlayer) -> float: return 0.0
		var beside := p.position + way.cross(Vector3.UP)
		var cell := Vector3i(floori(beside.x), server.world.shape.surface_height(floori(beside.x), floori(beside.z)), floori(beside.z))
		server.world.edits.set_block(cell, Blocks.LANTERN, Blocks.AIR)
		var beats := 0
		var bowed := 0.0
		var told := -1.0
		var needs := 2 if turn < 3 else 9 # sa recherche dure une demi-seconde, ou plus de deux
		for k in 160: # quarante secondes
			if giant._task >= 0:
				beats += 1
				if beats % needs == 0:
					giant.finish()
					giant._take_plan()
			m = giant.walk.moment(keeper.clock)
			bowed = maxf(bowed, giant.walk.bow(m))
			if told < 0.0 and (keeper._said.has([p.key, GiantKeeper.WELCOME_TEXT]) or giant._welcomed.has(p.key)):
				told = keeper.clock
			if m.over or told >= 0.0 and keeper.clock > told + 8.0:
				break
			server.world_time += 0.25 / WS.DAY_LENGTH
			keeper._since_check = 0.0
			keeper._physics_process(0.25)
		await t.process_frame
		wrong += int(told >= 0.0 and bowed < 0.5)
		stood += int(giant._upright > 0)
		server.world.edits.set_block(cell, Blocks.AIR, Blocks.AIR)
		if m.over:
			break
	t.check(stood > 0, "il a dû attendre debout, et il est reparti")
	t.check(wrong == 0, "« %s » : jamais dit sans qu'il se penche (%d fois)" % [GiantKeeper.WELCOME_TEXT, wrong])
	_end(server)


## L'aube : sa place choisie, on y bâtit, ou l'on s'y tient. Il en prend une autre.
func _test_seat_taken() -> void:
	for how: String in ["on y bâtit", "on s'y tient"]:
		var server := await _night_server()
		var keeper := server.great_keeper
		var giant := keeper.giant
		var p: ServerPlayer = server.players[20]
		if not await _walking(server):
			_end(server)
			return
		await _pass(server, func() -> bool: return false, 30.0)
		server.world_time = floorf(server.world_time) + 1.0 + WS.GREAT_GIANT_SIT + 0.001
		await _pass(server, func() -> bool: return giant._sits, 5.0)
		var n := giant.walk.points.size()
		var left := giant.walk.steps() - giant.walk.moment(keeper.clock).step
		t.check(left >= 4, "il lui reste %d pas" % left)
		var seat := giant.walk.points[n - 1].lerp(giant.walk.points[n - 2], 0.5)
		var cell := Vector3i(floori(seat.x), 0, floori(seat.z))
		cell.y = server.world.shape.surface_height(cell.x, cell.z)
		p.position = Vector3(cell) + Vector3(0.5, 0, 0.5)
		if how == "on y bâtit":
			p.position += Vector3(30, 0, 0)
			for x in 5:
				for y in 3:
					server.world.edits.set_block(cell + Vector3i(x - 2, y, 0), Blocks.PLANKS, Blocks.AIR)
		var sat := await _pass(server, func() -> bool: return giant.walk == null or giant.walk.moment(keeper.clock).over and giant.walk.moment(keeper.clock).waiting > 10.0, 200.0)
		var off := giant.walk.body(giant.walk.moment(keeper.clock)).origin.distance_to(seat) if giant.walk != null else 0.0
		t.check(sat and off > (6.0 if how == "on y bâtit" else WS.GREAT_GIANT_SEAT_CLEAR), "%s : assis à %.1f blocs de là" % [how, off])
		_end(server)


## Devant lui, arrêté avant son pas `i` : à `ahead` blocs, `side` de côté ; sur le sol.
func _before(server: GameServer, i: int, ahead: float, side := 0.0) -> Vector3:
	var m := GiantWalk.Moment.new()
	m.step = i
	var out := server.great_keeper.giant.walk.body(m) * Vector3(side, 0, -ahead)
	out.y = server.world.shape.surface_height(floori(out.x), floori(out.z))
	return out


func _look(p: ServerPlayer, at: Vector3) -> void:
	var way := at - p.eye_position()
	p.yaw = atan2(-way.x, -way.z)
	p.pitch = atan2(way.y, Vector2(way.x, way.z).length())


## Il marche depuis une demi-minute.
func _walking(server: GameServer) -> bool:
	var giant := server.great_keeper.giant
	var came := await _pass(server, func() -> bool: return giant.walk != null, 40.0)
	t.check(came, "il vient")
	if came:
		await _pass(server, func() -> bool: return false, 30.0)
	return came


func _said(server: GameServer, id: int) -> Array:
	return (t.get_multiplayer(server.game.get_path()) as Object).get("calls").filter(func(c: Dictionary) -> bool: return c["method"] == "receive_message" and c["peer"] == id).map(
		func(c: Dictionary) -> String: return c["args"][0])


func _test_faces() -> void:
	var server := await _night_server()
	var keeper := server.great_keeper
	var giant := keeper.giant
	var p: ServerPlayer = server.players[20]
	if not await _walking(server):
		_end(server)
		return
	p.great["giant"] = 1
	giant.pace = func(_p: ServerPlayer) -> float: return 0.0
	# Derrière lui, sous terre devant lui, ou de côté : rien.
	for where: Array in [["derrière lui", -7.0, 0.0, 0.0], ["dans une galerie, sous son chemin", 9.0, 0.0, -9.0], ["de côté, un peu derrière", -3.0, 8.0, 0.0]]:
		await _pass(server, func() -> bool: return false, 24.0, func() -> void:
			var step := giant.walk.moment(keeper.clock + 0.25).step
			p.position = _before(server, step, where[1], where[2])
			if (giant.walk.halted(step + 1).affine_inverse() * p.position).z < 0.0: # il tourne de ce côté : de l'autre
				p.position = _before(server, step, where[1], -where[2])
			p.position.y += where[3])
		t.check(giant.walk.halts.is_empty(), "%s : il passe" % where[0])
		giant.walk.halts.clear()
		giant.walk.count()
	t.check(not _said(server, 20).has(GiantKeeper.WELCOME_TEXT), "et rien ne se dit")
	# Sur son chemin, dix-huit blocs devant : il vient jusque-là, et se penche.
	var still := _before(server, giant.walk.moment(keeper.clock).step + 3, 9.0)
	p.position = still
	var bent := await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting > 5.0, 45.0)
	t.check(bent, "devant lui : il s'arrête")
	if bent:
		var body := giant.walk.body(giant.walk.moment(keeper.clock))
		var eye := Vector3i(p.eye_position().floor())
		var here := server.world.edits.get_block(eye)
		var shown := func() -> bool: return GiantNight.is_shown(server.world.shape, server.world.edits, p.eye_position(), body)
		server.world.edits.set_block(eye, Blocks.LEAVES, Blocks.AIR)
		t.check(shown.call(), "l'œil dans une case de feuilles : il se montre encore")
		var toward := (body.origin - p.position) * Vector3(1, 0, 1)
		for x in range(-2, 3):
			for y in range(-2, 4):
				server.world.edits.set_block(Vector3i((p.eye_position() + toward.normalized() * 2.0 + toward.normalized().cross(Vector3.UP) * x + Vector3.UP * y).floor()), Blocks.PLANKS, Blocks.AIR)
		t.check(here == -1 and not shown.call(), "un mur devant ces feuilles le cache")
		var way := body.affine_inverse() * p.position
		t.check(-way.z > 0.0 and Vector2(way.x, way.z).length() <= WS.GREAT_GIANT_NEAR and absf(atan2(way.x, -way.z)) < 1.3, "penché vers lui (%s)" % way)
		t.check(_said(server, 20).has(GiantKeeper.WELCOME_TEXT), "et cela se dit")
	_end(server)
	# Vu de loin, entre deux arbres : pas encore au carnet ; de près, si.
	server = await _night_server()
	giant = server.great_keeper.giant
	p = server.players[20]
	if await _walking(server):
		for far: float in [56.0, 34.0]:
			t.check(await _pass(server, func() -> bool: return p.great.has("giant"), 2.0 if far > 40.0 else 12.0, func() -> void:
				var head := giant.walk.body(giant.walk.moment(server.great_keeper.clock)).origin + Vector3.UP * 9.0
				for k in 72:
					var way := Vector2.from_angle(TAU * k / 72.0) * far
					p.position = Vector3(head.x + way.x, 0, head.z + way.y)
					p.position.y = server.world.shape.surface_height(floori(p.position.x), floori(p.position.z))
					if HerdSites.sight_clear(server.world.shape, p.eye_position(), head):
						break
				_look(p, head)) == (far < 40.0), "à %d blocs : %s" % [far, "sa page" if far < 40.0 else "pas encore sa page"])
	_end(server)
	# Enfermé chez soi : ni vu, ni au carnet.
	server = await _night_server()
	giant = server.great_keeper.giant
	p = server.players[20]
	for k in 5 * 5 * 5:
		var c := Vector3i(k % 5 - 2, k / 5 % 5 - 1, k / 25 - 2)
		if maxi(maxi(absi(c.x), absi(c.z)), absi(c.y - 1)) == 2:
			server.world.edits.set_block(Vector3i(p.position.floor()) + c, Blocks.PLANKS, Blocks.AIR)
	if await _pass(server, func() -> bool: return giant.walk != null, 40.0):
		await _pass(server, func() -> bool: return giant.walk.moment(server.great_keeper.clock).over, 170.0, func() -> void:
			_look(p, giant.walk.body(giant.walk.moment(server.great_keeper.clock)).origin + Vector3.UP * 9.0))
	t.check(not p.great.has("giant"), "derrière ses murs, on ne l'a pas vu")
	_end(server)


## À huit blocs devant lui et sans bouger, à tout instant de son pas : il se penche avant dix
## secondes, jamais il ne passe, ni ne reste figé le pied en l'air.
func _test_in_front() -> void:
	var server := await _night_server()
	var keeper := server.great_keeper
	var giant := keeper.giant
	var p: ServerPlayer = server.players[20]
	if not await _walking(server):
		_end(server)
		return
	var slow := 0.0
	var told := []
	var bent := 0
	for i in 12:
		giant.pace = func(_p: ServerPlayer) -> float: return 0.0
		await _pass(server, func() -> bool:
			var m := giant.walk.moment(keeper.clock)
			return absf(m.t - (i % 6) / 6.0) < 0.05 and m.back < 0.0 and not giant.walk.halts.has(m.step), 30.0)
		p.position = giant.walk.body(giant.walk.moment(keeper.clock)) * Vector3(0, 0, -8.0)
		p.position.y = server.world.shape.surface_height(floori(p.position.x), floori(p.position.z))
		giant._still.clear()
		giant._welcomed.clear()
		var from := keeper.clock
		if not GiantNight.is_shown(server.world.shape, server.world.edits, p.eye_position(), giant.walk.body(giant.walk.moment(keeper.clock))):
			p.position += Vector3(70, 0, 0) # un arbre entre eux : il ne le voit pas
			continue
		if await _pass(server, func() -> bool: return giant.walk.bow(giant.walk.moment(keeper.clock)) > 0.2, 30.0):
			bent += 1
		slow = maxf(slow, keeper.clock - from)
		told.append(snappedf(keeper.clock - from, 0.1))
		p.position += Vector3(70, 0, 0)
		await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting < 0.0, 30.0)
	t.check(told.size() >= 5 and bent == told.size() and slow < 10.0, "il se penche à chaque fois, au bout de %s s" % [told])
	# Sous son pied, et déjà salué : il ne l'attend pas une demi-minute.
	giant.pace = func(_p: ServerPlayer) -> float: return 0.0
	giant._still.clear()
	await _pass(server, func() -> bool: return giant.walk.lifts.has(giant.walk.moment(keeper.clock).step), 20.0, func() -> void:
		p.position = giant.walk.spot(giant.walk.moment(keeper.clock).step + 1)
		giant._welcomed[p.key] = INF)
	var up := keeper.clock
	t.check(await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).t > 0.6, 30.0) and keeper.clock - up < 12.0, "déjà salué, il pose son pied (%.0f s)" % (keeper.clock - up))
	_end(server)


## L'herbe d'abord : ni sable, ni boue, ni tronc dans sa butte, s'il a le choix.
func _test_seat_cost() -> void:
	var shape := WorldShape.new(193)
	var seen := {}
	for i in 6000:
		var h := WorldFeatures.hash2(193, i, 3)
		var at := Vector2i(300 + h % (WS.WORLD_SIZE - 600), 300 + (h >> 12) % (WS.WORLD_SIZE - 600))
		var grass := 0
		for x in range(-6, 7):
			for z in range(-6, 7):
				grass += int(shape.column(at.x + x, at.y + z).z == Blocks.GRASS)
		var kind := ""
		if GreatSites.has_tree(shape, at, 3):
			kind = "tronc"
		elif not GreatSites.has_tree(shape, at, 5):
			var side := GiantSites.SIDES.all(func(d: Vector2i) -> bool: return shape.column(at.x + d.x * 4, at.y + d.y * 4).z == Blocks.GRASS)
			kind = "herbe" if grass == 169 else "nu" if grass == 0 else "au bord" if grass < 120 and side else ""
		if not kind.is_empty():
			seen[kind] = minf(GiantKeeper.seat_cost(shape, at), seen.get(kind, INF))
	t.check(seen.size() == 4 and seen["herbe"] == 0.0 and seen["au bord"] > 0.0 and minf(seen["tronc"], seen["nu"]) > float(WS.GREAT_GIANT_SEAT_LOOKS), "ce que l'endroit a contre lui : %s" % seen)


## Le soir, le dragon cherche où se coucher près d'une pierre rallumée : pas là où le géant
## est assis.
func _test_dragon_apart() -> void:
	var server := await _awake(0.45, [])
	var keeper := server.great_keeper
	var state := server.waystone_keeper.state
	var p := ServerPlayer.new(20, "Joueur", "")
	p.arrived = true
	server.players[20] = p
	server.set_world_time(WS.GREAT_PERCH_FROM + 0.001)
	keeper.set_physics_process(false)
	var perch := func() -> Vector3:
		keeper._planned = {}
		keeper._prepare_perch()
		while not WorkerThreadPool.is_task_completed(keeper._planning):
			await t.process_frame
		WorkerThreadPool.wait_for_task_completion(keeper._planning)
		keeper._planning = -1
		return (keeper._planned["to"] as Transform3D).origin if keeper._planned.has("to") else Vector3.INF
	var tried := 0
	var over := 0
	for key in keeper._stone_keys():
		if tried == 3:
			break
		for other in keeper._stone_keys():
			state.stones[other].lit = other == key
		p.position = Vector3(state.stones[key].pos) + Vector3(3.5, 0, 0.5)
		keeper.giant.walk = null
		var alone: Vector3 = await perch.call()
		if not alone.is_finite():
			continue
		tried += 1
		var line := PackedVector3Array()
		for i in 6:
			line.append(alone + Vector3((5 - i) * 6 - 3, 0, 0))
		keeper.giant.walk = GiantWalk.make(line, 0.0)
		keeper.giant.walk.start = keeper.clock - keeper.giant.walk.duration - 60.0
		var at := keeper.giant.walk.body(keeper.giant.walk.moment(keeper.clock)).origin
		var beside: Vector3 = await perch.call()
		over += int(Vector2(beside.x - at.x, beside.z - at.z).length() < WS.GREAT_NEST_HALF + WS.GREAT_GIANT_SEAT_ROOM)
	keeper.giant.walk = null
	keeper._planned = {}
	t.check(tried > 0 and over == 0, "sur lui %d fois sur %d" % [over, tried])
	_end(server)


func _test_avoids() -> void:
	var server := await _night_server()
	var keeper := server.great_keeper
	var giant := keeper.giant
	if not await _walking(server):
		_end(server)
		return
	var shape := server.world.shape
	# Un arbre abattu au bord de son chemin ne le détourne pas.
	var step := giant.walk.moment(keeper.clock).step
	var felled := 0
	for i in range(step + 3, step + 12):
		var c := Vector2i((Vector2(giant.walk.points[i].x, giant.walk.points[i].z) / WS.TREE_CELL).floor())
		for tree: Vector4i in [WorldFeatures.tree_cell(shape, c.x, c.y), WorldFeatures.tree_cell(shape, c.x - 1, c.y - 1)]:
			if tree.w > 0:
				felled += 1
				for cell in ForetView.blocs_de(shape, tree):
					server.world.edits.set_block(cell, Blocks.AIR, shape.block_at(cell.x, cell.y, cell.z))
	var was := giant.walk.points.slice(0, step + 12)
	await _pass(server, func() -> bool: return false, 30.0)
	t.check(felled > 0 and giant.walk.points.slice(0, step + 12) == was, "%d arbres abattus : il garde son chemin" % felled)
	# Le dragon couché là, un rocher d'un filon : il les contourne.
	step = giant.walk.moment(keeper.clock).step
	var lies := giant.walk.points[step + 10]
	var bed := GreatKeeper._around(Vector2i(floori(lies.x), floori(lies.z)), WS.GREAT_NEST_HALF)
	server.bases.kept[GreatBeasts.DRAGON] = [bed, ""]
	var rock := giant.walk.points[step + 4]
	var kept := server.waystone_keeper.state.veins
	server.waystone_keeper.state.veins = {"essai": [{"pos": Vector3i(rock.floor())}]}
	var inside := [0]
	await _pass(server, func() -> bool: return false, 60.0, func() -> void:
		for f in giant.walk.feet(giant.walk.moment(keeper.clock)):
			var at := Vector2i(floori(f["pos"].x), floori(f["pos"].z))
			inside[0] += int(f["air"] == 0.0 and (bed.has_point(at) or GreatKeeper._around(Vector2i(floori(rock.x), floori(rock.z)), 1).has_point(at))))
	t.check(inside[0] == 0 and not giant.walk.moment(keeper.clock).over, "ni sur le dragon, ni sur un rocher veiné (%d)" % inside[0])
	server.waystone_keeper.state.veins = kept
	server.bases.kept.erase(GreatBeasts.DRAGON)
	# Et le dragon ne se couche pas sur lui : ses colonnes sont à lui.
	var over := giant.walk.body(giant.walk.moment(keeper.clock)).origin
	var mine: Array = (giant as Object).call("columns")
	t.check(mine.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(floori(over.x), floori(over.z)))), "le dragon ne vient pas sur lui")
	# Assis : là où aucun arbre n'entre dans sa butte, s'il y en a un parmi les pas à venir. À
	# cinq blocs, un tronc est au ras d'elle (GiantMesh.MOUND) : il préfère cela à du sable.
	var poor := 0
	var looked := 0
	for from in range(giant.walk.moment(keeper.clock).step + 2, giant.walk.points.size() - 8):
		var is_open := func(count: int) -> bool:
			var seat := giant.walk.points[count - 1].lerp(giant.walk.points[count - 2], 0.5)
			return not GreatSites.has_tree(shape, Vector2i(floori(seat.x), floori(seat.z)), 4)
		if range(from, from + 6).any(is_open):
			looked += 1
			poor += int(not is_open.call(giant._seat_rank(from)))
	t.check(looked > 0 and poor == 0, "assis loin des troncs (%d fois sur %d contre l'un d'eux)" % [poor, looked])
	_end(server)


func _test_sleep() -> void:
	# On s'endort pendant qu'il cherche son chemin : il ne part pas en plein jour.
	var server := await _night_server(0.7995)
	var keeper := server.great_keeper
	var giant := keeper.giant
	var p: ServerPlayer = server.players[20]
	keeper.set_physics_process(false)
	for i in 200:
		if giant._task >= 0:
			break
		server.world_time += 0.25 / WS.DAY_LENGTH
		keeper._physics_process(0.25)
	t.check(giant._task >= 0, "il cherche son chemin")
	server.night_keeper.pass_night()
	await _pass(server, func() -> bool: return false, 2.0)
	t.check(giant.walk == null and SaveData.int_of(giant._saved().get("night")) == 0, "la nuit passée, il ne part plus, et elle n'est pas comptée")
	# Pendant qu'il vient : il s'assied au matin, et cette nuit-là ne compte pas.
	server.world_time = floorf(server.world_time) + 0.801
	if not await _walking(server):
		_end(server)
		return
	server.night_keeper.pass_night()
	t.check(await _pass(server, func() -> bool: return keeper.doing.has(GreatBeasts.GIANT) and keeper.doing[GreatBeasts.GIANT]["activity"] == GreatRoute.Activity.REST, 60.0), "au matin il s'assied")
	t.check(not p.great.has("giant_tries"), "elle dormait, il était loin : sa première nuit reste à venir (%s)" % p.great)
	_end(server)
	# Penché vers quelqu'un qui s'endort : il se redresse tout de suite.
	server = await _night_server()
	keeper = server.great_keeper
	giant = keeper.giant
	p = server.players[20]
	if await _walking(server):
		giant.pace = func(_p: ServerPlayer) -> float: return 0.0
		p.position = _before(server, giant.walk.moment(keeper.clock).step + 3, 8.0)
		t.check(await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting > 8.0, 60.0), "il se penche")
		server.night_keeper.pass_night()
		var from := keeper.clock
		await _pass(server, func() -> bool: return giant.walk.moment(keeper.clock).waiting < 0.0, 200.0)
		t.check(keeper.clock - from < 12.0, "le jour levé, il se redresse (%.0f s)" % (keeper.clock - from))
	_end(server)


## Des bases tout autour de `at`, bord à bord : aucun chemin n'y passe.
func _fence_in(server: GameServer, p: ServerPlayer) -> void:
	for i in 49:
		var c := Vector3i(floori(p.position.x) + (i % 7 - 3) * 33, 0, floori(p.position.z) + (i / 7 - 3) * 33)
		server.bases.create(p, c)


## `at` assis : le matin venu, et `p` à `far` blocs de lui.
func _seated(server: GameServer, p: ServerPlayer, far: float) -> bool:
	var keeper := server.great_keeper
	var giant := keeper.giant
	server.world_time = floorf(server.world_time) + 1.0 + WS.GREAT_GIANT_SIT + 0.001
	return await _pass(server, func() -> bool: return giant.walk != null and giant.walk.moment(keeper.clock).over and giant.walk.moment(keeper.clock).waiting > 20.0, 90.0, func() -> void:
		if giant.walk != null:
			p.position = giant.walk.body(giant.walk.moment(keeper.clock)).origin + Vector3(far, 0, 0))


func _test_others() -> void:
	# Le premier vit au milieu de ses bases, sans passage ; l'autre l'attend aussi.
	var server := await _night_server()
	var keeper := server.great_keeper
	var giant := keeper.giant
	var a: ServerPlayer = server.players[20]
	_fence_in(server, a)
	var b := ServerPlayer.new(21, "Tom", "")
	b.arrived = true
	for k in range(2, 60):
		b.position = _forest_spot(server.world.shape, k)
		if b.position.distance_to(a.position) > 400.0:
			break
	server.players[21] = b
	t.check(await _pass(server, func() -> bool: return giant.walk != null, 100.0), "personne ne prend la nuit de l'autre : il vient pour le second")
	t.check(giant._visits.has(b.key), "pour lui")
	_end(server)
	# Seul, sans passage : quelques recherches, pas toute la nuit.
	server = await _night_server()
	keeper = server.great_keeper
	giant = keeper.giant
	a = server.players[20]
	_fence_in(server, a)
	_searches = 0
	await _pass(server, func() -> bool: return giant.walk != null, 200.0)
	t.check(_searches >= 1 and _searches <= 4, "sans passage, il ne cherche pas toute la nuit (%d fois)" % _searches)
	_end(server)
	# Assis près de l'un, cloué par une clôture : la nuit d'après il est quand même chez l'autre.
	server = await _night_server()
	keeper = server.great_keeper
	giant = keeper.giant
	a = server.players[20]
	if await _walking(server) and await _seated(server, a, 100.0):
		var at := giant.walk.body(giant.walk.moment(keeper.clock)).origin
		a.great["giant"] = 1
		server.world_time = floorf(server.world_time) + 0.801
		b = ServerPlayer.new(21, "Tom", "")
		b.arrived = true
		for k in range(2, 60):
			b.position = _forest_spot(server.world.shape, k)
			if b.position.distance_to(at) > 400.0:
				break
		server.players[21] = b
		_look(a, a.position + Vector3(50, 2, 0)) # il lui tourne le dos
		t.check(await _pass(server, func() -> bool: return giant.walk != null and giant.walk.points[0].distance_to(b.position) < 160.0, 60.0), "un nouveau l'attend ailleurs : il est chez lui")
		server.players.erase(21)
		t.check(await _seated(server, a, 100.0), "il se rassied")
		at = giant.walk.body(giant.walk.moment(keeper.clock)).origin
		for i in range(-7, 8):
			for c: Vector2i in [Vector2i(i, -7), Vector2i(i, 7), Vector2i(-7, i), Vector2i(7, i)]:
				server.world.edits.set_block(Vector3i(floori(at.x) + c.x, floori(at.y) + 1, floori(at.z) + c.y), Blocks.PLANKS, Blocks.AIR)
		server.world_time = floorf(server.world_time) + 0.801
		_look(a, a.position + Vector3(50, 2, 0))
		t.check(await _pass(server, func() -> bool: return giant.walk == null, 60.0), "une clôture autour de sa butte : il n'y reste pas cloué")
	_end(server)


## L'hôte se promène : il est venu pour lui, sans le trouver. La nuit d'après est à l'ami
## qui l'attend. Et si celui pour qui il venait s'en va, sa nuit aussi.
func _test_turns() -> void:
	var server := await _night_server()
	var keeper := server.great_keeper
	var giant := keeper.giant
	var a: ServerPlayer = server.players[20]
	var home := a.position
	var b := ServerPlayer.new(21, "Tom", "")
	b.arrived = true
	for k in range(2, 60):
		b.position = _forest_spot(server.world.shape, k)
		if b.position.distance_to(home) > 400.0:
			break
	server.players[21] = b
	var away := (home + b.position) * 0.5 + Vector3(0, 80, 0)
	for night in 2:
		a.position = home
		t.check(await _pass(server, func() -> bool: return giant.walk != null, 60.0), "nuit %d : il vient" % (night + 1))
		t.check(giant._visits.keys() == [[a, b][night].key], "nuit %d : pour %s" % [night + 1, [a, b][night].nickname])
		if giant.walk == null or night == 1:
			break
		a.position = away
		b.position.y += 500.0 # ni l'un ni l'autre ne le voit de la nuit
		server.world_time = floorf(server.world_time) + 1.0 + WS.GREAT_GIANT_SIT + 0.001
		await _pass(server, func() -> bool: return giant.walk == null, 200.0)
		b.position.y -= 500.0
		t.check(giant.walk == null and not a.great.has("giant") and not a.great.has("giant_tries"), "au matin, il ne l'a pas trouvé : cette nuit ne lui est pas comptée")
		server.world_time = floorf(server.world_time) + 0.801
	_end(server)
	# Pour l'autre, il se relève de là où il est assis : c'est son tour aussi.
	server = await _night_server()
	keeper = server.great_keeper
	giant = keeper.giant
	a = server.players[20]
	if await _walking(server) and await _seated(server, a, 40.0):
		a.great["giant"] = 1
		_look(a, giant.walk.body(giant.walk.moment(keeper.clock)).origin)
		b = ServerPlayer.new(21, "Tom", "")
		b.arrived = true
		b.position = _forest_spot(server.world.shape, 2)
		server.players[21] = b
		server.world_time = floorf(server.world_time) + 0.801
		t.check(await _pass(server, func() -> bool: return giant.walk != null and giant.walk.rises > 0, 60.0) and giant._visits == {b.key: false} and giant._turns.get(b.key) == giant._night, "relevé pour un autre : la nuit est à lui")
	_end(server)
	# Parti pendant qu'il cherchait son chemin.
	server = await _night_server()
	keeper = server.great_keeper
	giant = keeper.giant
	b = ServerPlayer.new(21, "Tom", "")
	b.arrived = true
	b.position = _forest_spot(server.world.shape, 2)
	server.players[21] = b
	keeper.set_physics_process(false)
	for i in 200:
		if giant._task >= 0:
			break
		server.world_time += 0.25 / WS.DAY_LENGTH
		keeper._physics_process(0.25)
	t.check(giant._task >= 0 and giant._visits.has((server.players[20] as ServerPlayer).key), "il cherche, pour le premier")
	server.players.erase(20)
	t.check(await _pass(server, func() -> bool: return giant.walk != null, 60.0) and giant._visits.has(b.key), "parti : il vient pour l'autre")
	_end(server)


## Quitter et rouvrir la même nuit : il revient, même pour qui vient de le rencontrer. Assis
## puis parti, ou écrit d'une forme inconnue, il ne revient pas avant la suivante.
func _test_same_night() -> void:
	var server := await _night_server()
	var home: Vector3 = server.players[20].position
	if not await _walking(server):
		_end(server)
		return
	var time := server.world_time
	server.players.clear()
	server.save_all()
	_stop(server)
	server = _start()
	var keeper := server.great_keeper
	await _found(keeper)
	_stub(server)
	server.world_time = time
	var p := ServerPlayer.new(20, "Ana", "")
	p.arrived = true
	p.position = home
	server.players[20] = p
	p.great["giant"] = float(DayCycle.night_number(time)) # comme le fichier du joueur le relit
	var giant := keeper.giant
	giant.pace = func(_p: ServerPlayer) -> float: return 3.0
	t.check(not GiantNight.comes(server.world.shape.world_seed, DayCycle.night_number(time)), "une nuit où il ne viendrait pour personne")
	var b := ServerPlayer.new(21, "Tom", "")
	b.arrived = true
	b.position = _forest_spot(server.world.shape, 2)
	server.players[21] = b
	t.check(giant._waiting(true) == ([b, p] as Array[ServerPlayer]), "d'abord pour un ami qui ne l'a jamais vu")
	server.players.erase(21)
	t.check(await _pass(server, func() -> bool: return giant.walk != null, 40.0), "la partie rouverte, il revient cette nuit-là")
	keeper.saved[GreatBeasts.GIANT] = "autrement"
	if giant.walk != null: # assis, puis parti
		giant._saved_night()
		giant.walk = null
		keeper.doing.erase(GreatBeasts.GIANT)
		await _pass(server, func() -> bool: return giant.walk != null, 45.0)
		t.check(giant.walk == null and keeper.saved[GreatBeasts.GIANT] == "autrement", "ce qu'une autre version a écrit reste, et il ne revient pas la même nuit")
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
	server.world_time = floorf(server.world_time) + 1.0 + WS.GREAT_GIANT_SIT + 0.001
	t.check(await _pass(server, func() -> bool: return keeper.doing.has(GreatBeasts.GIANT) and keeper.doing[GreatBeasts.GIANT]["activity"] == GreatRoute.Activity.REST, 90.0), "puis il s'assied")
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
	# À chaque changement de pas, et d'un pas à un arrêt : une milliseconde avant et après.
	jump = 0.0
	var worst := []
	walk = GiantWalk.make(_line(9, 5), 10.0, {3: 20.0, 8: 6.0}, {5: 2.0}, 0, {3: Vector3(0.4, GiantWalk.TURNS, 0.0)})
	for i in range(1, 9):
		for at: float in [walk.begins(i), walk.begins(i) - float(walk.halts.get(i, 0.0)), walk.duration + 10.0]:
			var two: Array[Array] = []
			for clock: float in [at - 0.001, at + 0.001]:
				var m := walk.moment(clock)
				two.append(GiantPose.living(walk, m, clock).bones().map(func(b: Transform3D) -> Vector3: return walk.body(m) * b.origin))
			for k in two[0].size():
				if (two[0][k] as Vector3).distance_to(two[1][k]) > jump:
					jump = (two[0][k] as Vector3).distance_to(two[1][k])
					worst = [k, i, at]
	t.check(jump < 0.06, "ni d'un pas au suivant (%.3f : os, pas, heure %s)" % [jump, worst])
	walk = GiantWalk.make(_line(8), 10.0, {3: 20.0})
	var seated := GiantPose.living(walk, walk.moment(200.0), 200.0)
	t.check(seated.hips.y < 2.5 and seated.bones()[GiantPose.HEAD].origin.y < 5.5, "assis, il est bas (tête à %.1f)" % seated.bones()[GiantPose.HEAD].origin.y)
	var field := GreatField.new()
	field.receive({"key": GreatBeasts.GIANT, "clock": 12.0, "activity": GreatRoute.Activity.MOVING, "route": GreatRoute.standing(Vector3.ONE).to_network(), "walk": walk.to_network()})
	t.check(field.beasts[GreatBeasts.GIANT]["walk"] != null and field.place(GreatBeasts.GIANT).origin.distance_to(walk.body(walk.moment(field.clock.time)).origin) < 0.01, "sa place est celle de sa marche")
	field.world = World.new() # sans relief : l'allure de base
	field.world.shape = WorldShape.new(t.TEST_SEED)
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
	var camera := Camera3D.new()
	t.root.add_child(camera)
	camera.current = true
	for low: float in [0.0, 0.7, 2.0]: # le sol descend, au pied de la butte
		var place := walk.body(walk.moment(200.0))
		camera.global_position = place * (GiantMesh.MOUND_AT * Vector3(1, 0, 1) + Vector3(GiantMesh.MOUND.x * 0.97 + 0.3, 1.6 - low, 0))
		field.giant.play(walk, 200.0, 0.1)
		t.check(field.giant.view.visible, "adossé à elle, %.1f plus bas : elle se voit" % low)
	camera.free()
	_test_flies(field, walk, me)
	field.giant.play(walk, 30.0, 0.1)
	_test_camera_body(field, walk)
	t.check(field.giant._wall.collision_layer == 0, "debout, il n'arrête personne")
	# On lui a fermé le passage : il repart à angle droit, son pied posé tourne sans sauter.
	var soles := func() -> Array:
		return field.giant._pose.feet.map(func(f: Transform3D) -> Transform3D: return field.giant.view.global_transform * f)
	var shut := GiantWalk.make(_line(5), 10.0)
	var other := GiantWalk.make(_line(9, 5).slice(0, 5) + PackedVector3Array([_line(5)[4] + Vector3(6, 0, 0), _line(5)[4] + Vector3(12, 0, 0)]), 10.0, {4: 1.0})
	me.position = shut.body(shut.moment(27.9)).origin + Vector3(20, 0, 0)
	field.giant.play(shut, 27.99, 0.02)
	var were: Array = soles.call()
	field.giant.play(other, 28.01, 0.02)
	var turned := 0.0
	for f in 2:
		turned = maxf(turned, (were[f] as Transform3D).origin.distance_to(soles.call()[f].origin) + were[f].basis.get_rotation_quaternion().angle_to(soles.call()[f].basis.get_rotation_quaternion()))
	t.check(turned < 0.1, "un pied posé ne saute pas quand son chemin change (%.3f)" % turned)
	for k in 90:
		field.giant.play(other, 28.02 + k * 0.01, 0.05)
	t.check(field.giant._feet[0].origin.distance_to((other.body(other.moment(28.91)) * GiantPose.living(other, other.moment(28.91), 28.91).feet[0]).origin) < 0.02, "il finit là où il se pose")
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


## Ses lucioles viennent à qui le voit, jamais à travers un mur.
func _test_flies(field: GreatField, walk: GiantWalk, me: Node3D) -> void:
	var place := walk.body(walk.moment(30.0))
	for k in 40:
		me.position = place * Vector3(sin(k * 0.16 - 0.8 * (k % 2)) * 7.0, 0, -10.0)
		if GiantNight.is_shown(field.world.shape, field.world.edits, me.position + Vector3.UP * WS.PLAYER_EYE_HEIGHT, place):
			break
	field.giant.play(walk, 30.0, 1.0)
	t.check(field.giant.view._swarm.get_shader_parameter("combien") == 1, "ses lucioles viennent à nous")
	var cell := Vector3i(me.position.floor())
	for x in range(-2, 3):
		for z in range(-2, 3):
			for y in 5:
				if maxi(absi(x), absi(z)) == 2 or y == 4:
					field.world.edits.set_block(cell + Vector3i(x, y, z), Blocks.PLANKS, Blocks.AIR)
	field.giant.play(walk, 30.0, 1.0)
	t.check(field.giant.view._swarm.get_shader_parameter("combien") == 0, "pas à travers un mur")
	me.position = walk.body(walk.moment(200.0)).origin + Vector3(6, 0, 0)
	field.giant.play(walk, 200.0, 0.1)


## Pour qui est devant lui, où que ce soit : ses deux yeux entre ses genoux, et ses mains
## vers nous.
func _test_bowed() -> void:
	var walk := GiantWalk.make(_line(12), 0.0, {4: 120.0, 5: 120.0})
	var seen := [0, 0]
	var off := 0.0
	var loose := 0.0
	for clock: float in [40.0, 160.0]:
		var m := walk.moment(clock)
		for a in range(-60, 61, 15):
			for d: float in [6.0, 8.0, 11.0]:
				var eye := Vector3(-sin(deg_to_rad(a)) * d, 1.6, -cos(deg_to_rad(a)) * d)
				var pose := GiantPose.living(walk, m, clock, Vector2(deg_to_rad(a), -0.10))
				var bones := pose.bones()
				var shapes := pose.volumes()
				shapes.remove_at(2) # sa tête
				var both := true
				for s: float in [-1.0, 1.0]:
					var way: Vector3 = bones[GiantPose.HEAD] * Vector3(s * 0.54, -0.02, -1.55) - eye
					both = both and GiantPose.ray(shapes, eye, way.normalized(), way.length() - 0.05) == INF
				seen[0] += int(both)
				seen[1] += 1
				var cup := pose.cup()
				off = maxf(off, absf(angle_difference(atan2(-cup.x, -cup.z), deg_to_rad(a))))
				for f in 2:
					loose = maxf(loose, (bones[GiantPose.FORE + f * 3] * Vector3(0, -GiantPose.ARM_LOW, 0)).distance_to(bones[GiantPose.HAND + f * 3].origin))
	t.check(seen[0] > seen[1] * 0.7, "ses deux yeux se voient (%d places sur %d)" % seen)
	t.check(off < 0.45, "ses mains se tendent vers nous (à %.2f radian près)" % off)
	t.check(loose < 0.08, "sans que ses bras se détachent (%.3f)" % loose)


## On ne tient nulle part dessus ; dessous, on creuse ; de loin, il garde l'arbuste de son dos.
func _test_mound() -> void:
	var points := GiantMesh.mound_wall().points
	var tip := Vector3.UP * -INF
	for p in points:
		tip = p if p.y > tip.y else tip
	var rim := Array(points).filter(func(p: Vector3) -> bool: return p.y > 0.0 and p != tip)
	rim.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.z - tip.z, a.x - tip.x) < atan2(b.z - tip.z, b.x - tip.x))
	var flat := 90.0
	var out := 0
	for i in rim.size():
		var n: Vector3 = (rim[i] - tip).cross(rim[(i + 1) % rim.size()] - tip).normalized()
		n = n if n.y > 0.0 else -n
		flat = minf(flat, rad_to_deg(n.angle_to(Vector3.UP)))
		for k in 200: # sa mousse reste derrière
			var up := k / 200.0
			var d := Vector3(sqrt(1.0 - up * up) * cos(k * 2.4), up, sqrt(1.0 - up * up) * sin(k * 2.4))
			out += int(n.dot(GiantMesh.MOUND_AT + d * GiantMesh.MOUND - tip) > 0.15)
	t.check(flat > WS.RELIEF_FLOOR_ANGLE + 2.0, "trop raide pour y tenir (%.0f degrés)" % flat)
	t.check(out == 0, "sa mousse ne dépasse pas (%d)" % out)
	t.check(GiantMesh.mound_ray(Vector3(9, -3.5, 0), Vector3.LEFT, 8.0) == INF and GiantMesh.mound_ray(Vector3(9, 1.5, 0), Vector3.LEFT, 8.0) < 6.0, "trois blocs sous lui, on creuse")
	var low := INF
	for p in points:
		low = minf(low, p.y)
	t.check(low > -2.5, "et l'on passe (son mur va à %.1f)" % low)
	var back := 0
	for k in 60:
		var at := GiantMesh._mound_at(lerpf(0.05, 1.5, k / 60.0), k * 2.4)
		back += int((at[1] as Vector3).dot((at[0] as Vector3) - GiantMesh.MOUND_AT) < 0.0)
	t.check(back == 0, "elle se peint du dehors (%d)" % back)
	var leaves := 0
	var kinds: PackedFloat32Array = GiantMesh.build(0).surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	for i in range(3, kinds.size(), 4):
		leaves += int(kinds[i] == GiantMesh.Kind.LEAF)
	t.check(leaves > 0, "au loin aussi, l'arbuste de son dos")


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
	var drawn := GiantMesh.build(0).surface_get_arrays(0)
	var points: PackedVector3Array = drawn[Mesh.ARRAY_VERTEX]
	for i in points.size(): # le feuillage de son dos ne cache rien
		out += int(GiantPose.gap(shapes, points[i]) > 0.6 and drawn[Mesh.ARRAY_CUSTOM0][i * 4 + 3] != GiantMesh.Kind.LEAF)
	t.check(out < points.size() * 0.05, "ces formes suivent son corps (%d points sur %d dépassent)" % [out, points.size()])


## Le bouton gardé sur sa butte ne creuse pas le sol d'à côté quand le regard y glisse.
func _held_on_mound(game: Node) -> void:
	var hand: BlockInteraction = game.local_player.interaction
	game.hud.close_everything()
	var t0 := Time.get_ticks_msec()
	while not game.local_player.takes_game_input() and Time.get_ticks_msec() - t0 < 20000:
		await t.physics_frame
		game.hud.close_everything()
	hand.set_physics_process(false)
	var held := []
	for on: bool in [false, true]:
		var press := InputEventAction.new()
		press.action = "break_block"
		press.pressed = true
		hand.aims_great = on
		hand._held_action = BlockInteraction.HELD_NONE
		hand._unhandled_input(press)
		held.append(hand._held_action)
	hand._held_action = BlockInteraction.HELD_NONE
	hand.set_physics_process(true)
	t.check(held == [BlockInteraction.HELD_BREAK, BlockInteraction.HELD_NONE], "le bouton gardé sur sa butte ne creuse rien (%s)" % [held])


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
	await _held_on_mound(game)
	t._stop_game()
	t._cleanup_test_world()
	t.check(GiantTrial.number == 0, "la partie finie, l'essai aussi")
