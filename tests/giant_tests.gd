extends "res://tests/great_tests.gd"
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
