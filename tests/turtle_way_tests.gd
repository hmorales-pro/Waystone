extends "res://tests/turtle_look_tests.gd"
## Tests de ce que la tortue-île a de pur (docs/plan_creatures.md §9, étape G6) : sa route
## (TurtleWay), ce qui se refuse près d'elle et le contour qu'elle oppose aux radeaux
## (TurtleRules), ce que son corps porte et frôle (GreatShape). "--only=tortue-île".

const Tours := preload("res://tools/creatures/tours_tortue.gd")
const FROM := Vector3(300, WS.SEA_LEVEL, 400)


func run() -> void:
	t._test("tortue-île : sa route, l'aire exacte", _test_way_area)
	t._test("tortue-île : sa route, rien ne saute", _test_way_smooth)
	t._test("tortue-île : sa route, changer d'allure et oublier", _test_way_then)
	t._test("tortue-île : sa route, par où elle est passée et où elle va", _test_way_places)
	t._test("tortue-île : sa route, sa nageoire porte tant qu'on la voit en place", _test_way_fin)
	t._test("tortue-île : sa route, chez les autres", _test_way_network)
	t._test("tortue-île : ce qui ne se pose pas près d'elle", _test_refusals)
	t._test("tortue-île : son contour, pour les radeaux", _test_raft_line)
	t._test("tortue-île : ce qui porte, son arbre et sa tête", _test_parts)
	t._test("tortue-île : son tour de l'île, et où elle dort", _test_loop)
	t._test("tortue-île : son tour, bon partout", _test_tours)
	t._test("tortue-île : son tour, d'où elle est", _test_tour_starts)


func _points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Vector2 in [Vector2(300, 400), Vector2(340, 380), Vector2(380, 420), Vector2(460, 430), Vector2(470, 560)]:
		out.append(Vector3(p.x, WS.SEA_LEVEL, p.y))
	return out


## Tout ce qu'elle sait faire : elle s'éveille à 100, sa route arrive pendant ce temps, elle
## pivote, part, accueille à 200 (à droite), repart, s'arrête à 300 et se rendort.
func _journey() -> TurtleWay:
	var w := TurtleWay.resting(FROM, 2.0, 12.5)
	w.then(100.0, 0, 1, 0)
	w = w.follow(_points(), 104.0)
	w.then(maxf(100.0 + WS.GREAT_TURTLE_HEAD, w.turned_at()), 1, 1, 0)
	w.then(200.0, 0, 1, 0)
	w.then(208.0, 0, 1, 1)
	w.then(240.0, 0, 1, 0)
	w.then(244.0, 1, 1, 0)
	w.then(300.0, 0, 1, 0)
	w.then(308.0, 0, 0, 0)
	return w


static func _apart_by(a: TurtleMoment, b: TurtleMoment) -> float:
	return maxf(maxf(a.place.origin.distance_to(b.place.origin), absf(angle_difference(a.place.basis.get_euler().y, b.place.basis.get_euler().y))),
		maxf(maxf(absf(a.way - b.way), absf(a.swim - b.swim)), maxf(absf(a.awake - b.awake), absf(a.side * a.quay - b.side * b.quay))))


func _test_way_area() -> void:
	var w := _journey()
	var step := 0.01
	var sum := 12.5
	var before := w.moment(90.0).swim
	var worst := 0.0
	var looked := 0
	for i in range(1, 24000):
		var swim := w.moment(90.0 + i * step).swim
		sum += (before + swim) * 0.5 * step
		before = swim
		if i % 2399 == 0 or i == 2: # au milieu d'une montée comme d'une descente
			looked += 1
			worst = maxf(worst, absf(w.moment(90.0 + i * step).way - sum))
	t.check(looked == 11 and worst < 0.001, "les blocs parcourus sont l'aire sous la nage (à %.5f près)" % worst)
	var m := w.moment(280.0)
	t.check(m.way > 60.0 and m.swim == 1.0 and absf(w.moment(281.0).way - m.way - 1.0) < 1e-9, "à pleine allure, un bloc par seconde (%.1f)" % m.way)
	# Quatre blocs pour s'arrêter.
	t.check(absf(w.moment(400.0).way - w.moment(300.0).way - WS.GREAT_TURTLE_PACE * 0.5) < 1e-9, "elle s'arrête en %.2f blocs" % (w.moment(400.0).way - w.moment(300.0).way))


func _test_way_smooth() -> void:
	var w := _journey()
	var step := 1.0 / 30.0
	var fast := Vector2.ZERO
	var jump := 0.0
	var a := w.moment(90.0)
	for i in range(1, 9000):
		var b := w.moment(90.0 + i * step)
		fast = fast.max(Vector2(a.place.origin.distance_to(b.place.origin), absf(angle_difference(a.place.basis.get_euler().y, b.place.basis.get_euler().y))) / step)
		jump = maxf(jump, maxf(absf(a.swim - b.swim), maxf(absf(a.awake - b.awake), absf(a.side * a.quay - b.side * b.quay))) / step)
		a = b
	t.check(fast.x > 0.9 and fast.x <= 1.01 and fast.y > 0.07 and fast.y <= 0.081, "%.3f bloc/s et %.4f rad/s au plus" % [fast.x, fast.y])
	t.check(jump <= 1.0 / WS.GREAT_TURTLE_QUAY + 0.001, "ni son allure, ni sa tête, ni sa nageoire ne sautent (%.3f par seconde)" % jump)
	t.check(w.moment(103.0).awake > 0.3 and w.moment(103.0).place.is_equal_approx(w.moment(90.0).place), "sa route arrive : ce qui était en cours continue")
	t.check(w.moment(109.0).awake == 1.0 and w.moment(w.turned_at() - 0.1).swim == 0.0, "la tête dehors en neuf secondes ; elle finit de tourner avant de partir")
	t.check(w.moment(212.0).side == 1 and w.moment(212.0).quay == 1.0 and w.moment(212.0).swim == 0.0 and w.moment(207.9).quay == 0.0, "arrêtée, puis la nageoire")
	t.check(w.moment(320.0).awake == 0.0 and w.moment(320.0).swim == 0.0 and w.moment(1e6).way == w.moment(320.0).way, "et rendormie")


func _test_way_then() -> void:
	var w := _journey()
	for at: float in [102.0, 150.0, 204.0, 242.5]:
		var b := TurtleWay.from_network(w.to_network())
		b.then(at, 0.5, 0, -1)
		var same := 0.0
		for i in 200:
			same = maxf(same, _apart_by(w.moment(at - i * 0.5), b.moment(at - i * 0.5)))
		t.check(same == 0.0 and _apart_by(w.moment(at + 12.0), b.moment(at + 12.0)) > 0.1, "à %.1f : rien ne change avant, tout change après" % at)
		t.check(b.beats[-1][0] == at and b.moment(at + 60.0).swim == 0.5 and b.moment(at + 60.0).side == -1, "ce qui était prévu après s'efface")
	var most := 0.0
	for at: float in [101.0, 107.0, 112.0, 115.0, 130.0, 204.0, 210.0, 215.0, 247.0, 305.0, 311.0, 400.0]:
		var b := TurtleWay.from_network(w.to_network())
		b.fold(at)
		t.check(b.start[0] == at - WS.GREAT_TURTLE_PAST and b.beats.all(func(k: PackedFloat64Array) -> bool: return k[0] >= b.start[0]), "à %.0f, plus rien d'avant" % at)
		for i in 300:
			most = maxf(most, _apart_by(w.moment(at - WS.GREAT_TURTLE_PAST + i), b.moment(at - WS.GREAT_TURTLE_PAST + i)))
	t.check(most <= 1e-6, "repliée, les mêmes moments (à %.8f près)" % most)
	var long_ := _journey()
	for i in 600: # une heure entière, repliée chaque seconde
		long_.fold(90.0 + i)
	t.check(_apart_by(long_.moment(700.0), w.moment(700.0)) <= 1e-6 and long_.beats.size() == 1, "repliée sans cesse aussi")


func _test_way_places() -> void:
	var w := _journey()
	# Derrière elle : là où elle était quand elle avait nagé tant de blocs de moins.
	var worst := 0.0
	var now := w.moment(280.0)
	for i in range(ceili(w.turned_at()), 199, 7):
		var then := w.moment(i)
		var there: Array = now.trail.call(now.way - then.way)
		worst = maxf(worst, maxf((there[0] as Vector3).distance_to(then.place.origin), absf(angle_difference(there[1], then.place.basis.get_euler().y))))
	t.check(worst < 0.001, "sa trace passe par où elle est passée (%.4f)" % worst)
	var early := w.moment(w.turned_at() + 2.0)
	var back: Array = early.trail.call(20.0)
	t.check((early.place.affine_inverse() * (back[0] as Vector3)).distance_to(Vector3(0, 0, 20)) < 0.01, "avant son départ, tout droit derrière elle")
	t.check(not TurtleWay.resting(FROM, 1.0).moment(5.0).trail.is_valid(), "au repos, pas de trace")
	t.check(w.ahead(280.0, 0.0).is_equal_approx(now.place) and w.ahead(280.0, 6.0).origin.distance_to(w.moment(286.0).place.origin) < 0.001, "six blocs plus loin, où elle sera")
	var length := GreatRoute.make(_points(), 0.0, 1.0, {"turn": GreatBeasts.beast(GreatBeasts.TURTLE)["turn"]}).length
	t.check(absf(w.left(280.0) - (length - (now.way - 12.5))) < 0.001 and w.left(110.0) == w.left(0.0), "ce qu'il lui reste (%.1f)" % w.left(280.0))
	w.then(310.0, 1, 1, 0)
	t.check(w.left(2000.0) == 0.0 and w.moment(2000.0).place.origin.distance_to(_points()[4]) < 0.001, "au bout, elle y reste")
	var still := TurtleWay.resting(FROM, 1.0, 7.0, 1.0)
	t.check(still.left(9.0) == 0.0 and still.ahead(9.0, 6.0).is_equal_approx(still.moment(9.0).place) and still.moment(9.0).way == 7.0 and still.moment(9.0).awake == 1.0, "au repos, nulle part ailleurs")
	# Un pivot sans route, et le départ d'un tour : du plus court côté.
	var tour := TurtleWay.tour(_points(), still.moment(50.0), 50.0)
	var want := atan2(-40.0, 20.0)
	t.check(absf(tour.turned_at() - 50.0 - absf(angle_difference(1.0, want)) / WS.GREAT_TURTLE_PIVOT) < 0.001
		and absf(angle_difference(tour.moment(tour.turned_at()).place.basis.get_euler().y, want)) < 0.001 and tour.moment(60.0).awake == 1.0, "elle tourne du plus court côté, tête dehors")


## Posée, elle porte ; rentrée, jusqu'à mi-course ; retendue avant, elle n'a pas cessé.
func _test_way_fin() -> void:
	var w := TurtleWay.resting(FROM, 1.0, 0.0, 1.0)
	w.then(10.0, 0, 1, -1)
	w.then(20.0, 0, 1, 0)
	var bears := func(clock: float) -> bool: return TurtleRules.solid(w.moment(clock)).size() > 1
	for case: Array in [[12.5, false], [13.9, false], [14.0, true], [20.4, true], [21.9, true], [22.1, false], [24.0, false]]:
		t.check(bears.call(case[0]) == case[1], "à %.1f, quai %.2f : %s" % [case[0], w.moment(case[0]).quay, "elle porte" if case[1] else "elle ne porte pas"])
	w.then(21.5, 0, 1, -1)
	t.check([21.5, 22.0, 23.0, 30.0].all(bears) and w.moment(21.5).quay < 0.7, "retendue à temps : elle n'a jamais cessé de porter")
	w.then(40.0, 0, 1, 0)
	w.then(42.5, 0, 1, -1)
	t.check(not [42.1, 42.5, 43.5, 44.7].any(bears) and bears.call(45.1), "retendue trop tard : de nouveau une fois posée")
	# La même réponse repliée, et chez les autres.
	for at: float in [12.0, 14.5, 21.0, 22.0, 23.0, 43.0]:
		var b := TurtleWay.from_network(bytes_to_var(var_to_bytes(w.to_network())))
		b.fold(at + WS.GREAT_TURTLE_PAST)
		var wrong := range(0, 200).filter(func(i: int) -> bool: return (TurtleRules.solid(b.moment(at + i * 0.17)).size() > 1) != bears.call(at + i * 0.17))
		t.check(TurtleWay.from_network(b.to_network()) != null and wrong.is_empty(), "repliée à %.1f : pareil (%s)" % [at, wrong])


func _test_way_network() -> void:
	var w := _journey()
	var b := TurtleWay.from_network(bytes_to_var(var_to_bytes(w.to_network())))
	var most := 0.0
	for i in 400:
		most = maxf(most, _apart_by(w.moment(90.0 + i), b.moment(90.0 + i)))
	t.check(most == 0.0, "les mêmes moments partout")
	t.check(TurtleWay.from_network(TurtleWay.resting(FROM, 1.0).to_network()) != null, "un repos aussi")
	var busy := TurtleWay.tour(_points(), TurtleWay.resting(FROM, 1.0).moment(1e6), 1e6)
	var beats := 0
	var read_ := 0
	for i in 20:
		var clock := 1e6 + i * 0.5
		busy.fold(clock)
		busy.then(clock + WS.GREAT_TURTLE_TOLD, i % 2, 1, 1 - i % 3)
		beats = maxi(beats, busy.beats.size())
		read_ += int(TurtleWay.from_network(busy.to_network()) != null)
	t.check(read_ == 20 and beats <= WS.GREAT_TURTLE_BEATS_MAX / 2, "vingt changements en dix secondes se relisent (%d gardés au plus)" % beats)
	var good := w.to_network()
	var many := PackedFloat64Array()
	for i in WS.GREAT_TURTLE_BEATS_MAX + 1:
		many.append_array([200.0 + i, 1.0, 1.0, 0.0])
	var bad: Array = [["points", []], ["points", PackedVector3Array()], ["points", PackedVector3Array([Vector3(NAN, 0, 0)])],
		["points", PackedVector3Array([FROM, FROM + Vector3(0.1, 0, 0)])], ["turn", PackedFloat64Array([1.0, 2.0])], ["turn", null],
		["start", PackedFloat64Array([0.0, 0.0, 2.0, 0.0, 0.0, 0.0])], ["start", PackedFloat64Array([INF, 0.0, 0.0, 0.0, 0.0, 0.0])], ["start", PackedFloat64Array()],
		["start", PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.5])],
		["begins", NAN], ["beats", PackedFloat64Array([1.0, 1.0, 1.0])], ["beats", PackedFloat64Array([1.0, 1.0, 1.0, -1.5])],
		["beats", PackedFloat64Array([9.0, 1.0, 1.0, 0.0, 8.0, 1.0, 1.0, 0.0])], ["beats", many]]
	for change: Array in bad:
		var v := good.duplicate()
		v[change[0]] = change[1]
		t.check(TurtleWay.from_network(v) == null, "refusée : %s = %s" % [change[0], str(change[1]).left(60)])
	t.check(TurtleWay.from_network(null) == null and TurtleWay.from_network({}) == null and TurtleWay.from_network(good) != null, "rien, et la bonne")


func _her(awake: float, side := 0, quay := 0.0) -> TurtleMoment:
	var m := TurtleMoment.new()
	m.place = Transform3D(Basis(), FROM)
	m.awake = awake
	m.side = side
	m.quay = quay
	m.bears = quay == 1.0
	return m


func _test_refusals() -> void:
	var asleep := _her(0.0)
	var on := Vector3i(FROM)
	for case: Array in [[Vector3i.ZERO, TurtleRules.WARM], [Vector3i(0, 2, 0), TurtleRules.WARM], [Vector3i(0, -3, 0), TurtleRules.WARM], [Vector3i(0, 3, 0), TurtleRules.NEAR],
			[Vector3i(0, -4, 0), TurtleRules.NEAR], [Vector3i(20, 0, 0), TurtleRules.NEAR], [Vector3i(20, -5, 0), TurtleRules.NEAR], [Vector3i(0, 40, -20), TurtleRules.NEAR],
			[Vector3i(24, 0, 24), TurtleRules.NEAR], [Vector3i(26, 0, 0), ""], [Vector3i(0, 0, -25), ""], [Vector3i(0, -10, 0), TurtleRules.NEAR], [Vector3i(0, -11, 0), ""]]:
		t.check(TurtleRules.place_refusal(asleep, on + case[0]) == case[1], "endormie, à %s : « %s »" % case)
	var awake := _her(1.0)
	t.check(TurtleRules.place_refusal(awake, on) == TurtleRules.BACK and TurtleRules.place_refusal(awake, on + Vector3i(20, 0, 0)) == TurtleRules.NEAR_AWAKE, "éveillée, on la nomme")
	t.check(TurtleRules.place_refusal(_her(0.6), on + Vector3i(20, 0, 0)) == TurtleRules.NEAR and TurtleRules.touch(_her(0.6), true) == TurtleRules.WARM, "pas tant que sa tête sort encore")
	t.check(TurtleRules.touch(asleep, false) == TurtleRules.WARM and TurtleRules.touch(awake, false) == TurtleRules.SHELL and TurtleRules.touch(awake, true) == TurtleRules.BACK, "ce qu'on dit à qui la touche")
	# Sa nageoire ne compte que posée, et de son côté.
	var fin := on + Vector3i(9, 0, -3)
	t.check(TurtleRules.place_refusal(_her(1.0, 1, 1.0), fin) == TurtleRules.BACK and TurtleRules.place_refusal(_her(1.0, 1, 0.99), fin) == TurtleRules.NEAR_AWAKE
		and TurtleRules.place_refusal(_her(1.0, -1, 1.0), fin) == TurtleRules.NEAR_AWAKE, "la nageoire, une fois posée")
	t.check(TurtleRules.columns(asleep) == Rect2i(276, 376, 49, 49), "le carré où l'on ne pose rien")
	for said: String in [TurtleRules.WARM, TurtleRules.SHELL, TurtleRules.BACK, TurtleRules.NEAR, TurtleRules.NEAR_AWAKE, TurtleRules.NEAR + TurtleRules.TOTEM_MORE]:
		t.check(GameServer._is_explained(said) and GameServer.is_refusal_text(GameServer.refusal_text(said)), "dit au joueur : « %s »" % GameServer.refusal_text(said))


func _test_raft_line() -> void:
	var shape := RaftShape.original()
	var asleep := _her(0.0)
	var awake := _her(0.01)
	t.check(TurtleRules.hull(asleep) == GreatShape.shell() and TurtleRules.hull(awake) == GreatShape.outline(), "sa carapace endormie, tout son contour dès qu'elle remue")
	var beside := FROM + Vector3(10, 0, 0)
	var edge: float = GreatShape.shell()[0].x
	t.check(absf(TurtleRules.raft_gap(asleep, asleep.place, shape, beside, 0.0) - (10.0 - 1.5 - edge)) < 0.001, "la place entre elle et lui (%.2f)" % TurtleRules.raft_gap(asleep, asleep.place, shape, beside, 0.0))
	t.check(TurtleRules.raft_gap(awake, awake.place, shape, beside, 0.0) < -2.0, "éveillée, il est dans ses nageoires")
	t.check(TurtleRules.raft_gap(asleep, Transform3D(Basis(Vector3.UP, PI / 2), FROM), shape, beside, 0.0) < 1.2, "de travers, elle est plus longue")
	# D'accord avec un vrai croisement de polygones, dans tous les sens.
	var wrong := 0
	var met := 0
	for i in 400:
		var m := asleep if i % 2 == 0 else awake
		var place := Transform3D(Basis(Vector3.UP, i * 0.37), FROM)
		var pos := FROM + Vector3.FORWARD.rotated(Vector3.UP, i * 1.71) * (4.0 + i % 23 * 0.6)
		var line := PackedVector2Array()
		for p in TurtleRules.hull(m):
			var q := place * Vector3(p.x, 0, p.y)
			line.append(Vector2(q.x, q.z))
		var box := shape.hull
		var raft := RaftShape.plan_at(pos, i * 0.9) * PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		var cross := not Geometry2D.intersect_polygons(line, raft).is_empty()
		var gap := TurtleRules.raft_gap(m, place, shape, pos, i * 0.9)
		met += int(cross)
		wrong += int(cross != (gap < 0.0) and absf(gap) > 0.001)
	t.check(wrong == 0 and met > 60 and met < 340, "négative quand ils se croisent, et alors seulement (%d fois sur 400)" % met)
	# On n'agrandit pas un radeau à travers elle.
	var close := FROM + Vector3(edge + 1.5 + 0.6, 0, 0)
	t.check(TurtleRules.raft_refusal(asleep, shape, Vector3i(-1, 0, 1), close, 0.0) == TurtleRules.NEAR and TurtleRules.raft_refusal(asleep, shape, Vector3i(3, 0, 1), close, 0.0) == "", "vers elle non, de l'autre côté oui")
	t.check(TurtleRules.raft_refusal(_her(1.0), shape, Vector3i(-1, 0, 1), FROM + Vector3(13.3, 0, 0), 0.0) == TurtleRules.NEAR_AWAKE, "éveillée, de plus loin")
	t.check(TurtleRules.raft_refusal(asleep, shape, Vector3i(-1, 0, 1), close + Vector3(1, 0, 0), 0.0) == "" and TurtleRules.raft_refusal(asleep, shape, Vector3i(0, 1, 1), close, 0.0) == "", "un bloc plus loin, ou en hauteur, oui")
	t.check(TurtleRules.raft_refusal(_her(1.0), shape, Vector3i(3, 0, 1), close, 0.0) == "", "déjà dans son contour : on bâtit du côté libre")


## De combien `p` dépasse d'un contour convexe ; 0 dedans.
static func _beyond(line: PackedVector2Array, p: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(p, line):
		return 0.0
	var out := INF
	for i in line.size():
		out = minf(out, Geometry2D.get_closest_point_to_segment(p, line[i], line[i - 1]).distance_to(p))
	return out


func _test_parts() -> void:
	var mesh := TurtleMesh.build(TurtleMesh.FINE.size() - 1)
	var shell := GreatShape.shell()
	var line := GreatShape.outline()
	var out := 0.0
	var far := 0.0
	for p in _faces(mesh, _pose(0.0), [TurtleMesh.Kind.SHELL]):
		if p.y > -0.05:
			out = maxf(out, _beyond(shell, Vector2(p.x, p.z)))
			far = maxf(far, absf(p.x))
	t.check(out < WS.RAFT_HULL_MARGIN and absf(shell[0].x - far) < 0.2 and Geometry2D.convex_hull(shell).size() == shell.size() + 1, "sa carapace tient dans son contour, au plus juste (%.2f dehors, %.2f)" % [out, shell[0].x - far])
	t.check(Array(shell).all(func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, line)), "et il tient dans celui d'éveillée")
	var place := Transform3D(Basis(Vector3.UP, 0.7), FROM)
	for side: int in [0, 1]:
		var body := GreatShape.turtle(side)
		var gap := func(local: Vector3) -> float:
			var p := place * local
			return GreatShape.clearance(body, place, PackedVector2Array([Vector2(p.x, p.z)]))
		t.check(absf(gap.call(Vector3(8, 0, 0)) - 2.04) < 0.01 and absf(gap.call(Vector3(0, 0, -10)) - 2.45) < 0.01, "à deux blocs de son flanc, à deux et demi devant")
		t.check(gap.call(Vector3(5, 0, 0)) < -0.9 and gap.call(Vector3.ZERO) < -5.0 and gap.call(Vector3(9.5, 0, -2.3)) > 2.0, "dedans : négatif ; sous sa nageoire, de l'eau libre")
	t.check(GreatShape.clearance(GreatShape.TURTLE, place, PackedVector2Array([Vector2(330, 400), Vector2(306, 400), Vector2(300, 400)])) < -5.0, "le plus pris des points compte")
	t.check(GreatShape.fin(0).is_empty() and GreatShape.fin(-1) == [GreatShape.turtle(-1)[1]] and GreatShape.top(GreatShape.fin(1), 0, 0) == -INF, "sa nageoire seule")
	# Porté : ni dedans, ni trop haut ; déjà dessus, un saut n'est pas un départ.
	var back := GreatShape.turtle(0)
	var y := GreatShape.top(back, 1.0, 2.0)
	for case: Array in [[y, true], [y - 0.25, true], [y - 0.4, false], [y + 1.5, true], [y + 1.7, false]]:
		t.check(GreatShape.carries(back, Vector3(1, case[0], 2)) == case[1], "à %.2f de son dos : %s" % [case[0] - y, case[1]])
	t.check(GreatShape.carries(back, Vector3(1, y + 30, 2), INF) and not GreatShape.carries(back, Vector3(8, 1, 2), INF), "au-dessus d'elle à toute hauteur, à côté jamais")
	t.check(GreatShape.carries(GreatShape.turtle(1), Vector3(9.5, 1.1, -2.3)) and not GreatShape.carries(back, Vector3(9.5, 1.1, -2.3)), "sur sa nageoire, tant qu'elle la tend")
	t.check(GreatShape.onto(back, Vector3(1, y, 2)) == Vector3(1, y, 2), "déjà porté : à sa place")
	for from: Vector3 in [Vector3(9.5, 1.1, -2.3), Vector3(0, 1.5, -9), Vector3(-30, 0, 40), Vector3(5.9, -0.6, 0)]:
		var on := GreatShape.onto(back, from)
		var before := on + Vector3(from.x, 0, from.z).direction_to(Vector3(on.x, 0, on.z)) * -GreatShape.ONTO_STEP
		var steep := GreatShape.top(back, before.x, before.z)
		t.check(GreatShape.carries(back, on) and on.y > 0.0 and on.y - steep > GreatShape.ONTO_STEP, "de %s, ramené au bord de ce qui porte (%s)" % [from, on])
	t.check(GreatShape.holds(back, Vector3(0, 1, 0)) and GreatShape.holds(back, Vector3(0, -2.4, 0)) and not GreatShape.holds(back, Vector3(0, -2.6, 0)) and not GreatShape.holds(back, Vector3(0, 2.5, 0)), "dedans, de son ventre à son dos")
	# Son arbuste : la capsule est le tronc que l'on voit, jusque dans ses feuilles.
	var trunk := GreatShape.trunk()
	var foot: Vector3 = trunk[0]
	var top: Vector3 = trunk[1]
	var bare := 0.0
	var bark := _faces(mesh, _pose(1.0), [TurtleMesh.Kind.BARK])
	for p in bark:
		if p.y < top.y:
			bare = maxf(bare, Geometry3D.get_closest_point_to_segment(p, foot, top).distance_to(p) - trunk[2])
	t.check(bark.size() > 50 and bare < 0.1, "son tronc tient dans ce qui arrête (%.2f dehors)" % bare)
	var thin := 0.0
	for k in 11:
		var at := foot.lerp(top, k / 10.0)
		var near := INF
		for i in bark.size():
			near = minf(near, Geometry3D.get_closest_point_to_segment(at, bark[i], bark[i - 1 if i % 3 > 0 else i + 2]).distance_to(at))
		thin = maxf(thin, near)
	t.check(thin < 0.35 and foot.y < GreatShape.top(back, foot.x, foot.z), "et rien n'arrête où il n'est pas (%.2f)" % thin)
	# Le point que l'on regarde : entre ses yeux.
	var eyes := _faces(mesh, _pose(1.0), [TurtleMesh.Kind.EYE])
	var middle := Vector3.ZERO
	for p in eyes:
		middle += p / eyes.size()
	t.check(eyes.size() > 0 and middle.distance_to(GreatShape.face()) < 0.3, "sa tête sortie, entre ses yeux (%s)" % middle)


func _test_loop() -> void:
	# Sans dire où elle est : le tour d'avant l'étape G6, au bloc près.
	var before := {2024: [418, 2413686555], 7: [424, 3509614313], 101: [401, 1143961499]}
	var rings := {}
	for s: int in before:
		var shape := WorldShape.new(s)
		var ring := GreatSites.loop(shape)
		rings[s] = [shape, ring]
		t.check([ring.size(), hash(ring)] == before[s], "graine %d : le même tour, %d points" % [s, ring.size()])
	# Où elle dort dans un monde neuf : du côté que la seed tire, une terre en vue.
	var shape: WorldShape = rings[7][0]
	var ring: PackedVector2Array = rings[7][1]
	var sides := {}
	var blind := 0
	for i in 64:
		var at := ring[GreatSites.mooring(shape, Vector3(900 + i * 5, 60, 1000), ring, true)]
		sides[GreatSites.side_of(at)] = true
		blind += int(not GreatSites.sees_land(shape, at))
	t.check(sides.size() == 8 and blind == 0, "tous les côtés de l'île, une terre en vue (%s)" % ", ".join(sides.keys()))
	var spawn := shape.find_spawn_point()
	t.check(GreatSites.mooring(shape, spawn, ring) == GreatSites.mooring(shape, spawn, ring), "deux fois la même place")


## Le même contrôle que tools/creatures/tours_tortue.gd, sur un seul pays.
func _test_tours() -> void:
	GreatBeasts.registry()
	var r := Tours.one(108)
	for k: String in Tours.FAILS:
		t.check(r.get(k, 0) == 0, "jamais : %s" % Tours.FAILS[k])
	t.check(r["essais"] >= 18 and r.get("bases", 0) > 3 and r.get("jetees") == 1 and r["seuls"] == 2, "%d routes : de partout, avec %d bases, une jetée, un bloc seul (%.0f ms au plus)" % [r["essais"], r["bases"], r["pire"]["ms"]])
	t.check(r["barrages"] == 1 and r["dit"] != "", "un barrage : %s" % r["dit"])


func _test_tour_starts() -> void:
	var shape := WorldShape.new(7)
	var ring := GreatSites.loop(shape)
	var cell := ring[40]
	# Le milieu de sa case est pris, elle non : elle part d'une case voisine.
	var her := cell + Vector2(7, 7)
	var post := Rect2i(Vector2i(cell) - Vector2i(13, 0), Vector2i.ONE)
	var free := Tours.free_of([post])
	t.check(GreatSites.good(shape, free, her, her) and not GreatSites.good(shape, free, cell, her), "sa case est fermée, sa place non")
	var tour := GreatSites.turtle_tour(shape, free, her, 1)
	t.check(not tour.is_empty() and tour["way"] == 1 and tour["points"][0] == Vector3(her.x, WS.SEA_LEVEL, her.y), "elle part de là où elle est")
	var faults := Tours.faults(shape, [post], her, tour["points"])
	t.check(faults.values().all(func(n: int) -> bool: return n == 0), "et sa route est bonne partout (%s)" % faults)
	# Tout contre le milieu d'une case : jamais deux points l'un sur l'autre, une route se lit.
	for off: Vector2 in [Vector2.ZERO, Vector2(0.2, -0.1), Vector2(0.9, 0.0), Vector2(1.3, 0.4)]:
		tour = GreatSites.turtle_tour(shape, Callable(), cell + off, 1)
		var way := TurtleWay.resting(Vector3(cell.x + off.x, WS.SEA_LEVEL, cell.y + off.y), 0.0).follow(tour["points"], 5.0)
		t.check(TurtleWay.from_network(bytes_to_var(var_to_bytes(way.to_network()))) != null, "à %s d'un milieu : sa route part" % off)
	# L'autre sens : le même tour à l'envers ; un sens écarté ne sort jamais.
	var there: Vector3 = tour["points"][3]
	var back := GreatSites.turtle_tour(shape, Callable(), cell, 1, 1)
	t.check(back["way"] == -1 and (back["points"][3] - back["points"][0]).dot(there - back["points"][0]) < 0.0, "un sens écarté : elle prend l'autre")
	# Ce qu'elle demande de place : moins tout près de son départ, jamais plus que sa route devant elle.
	t.check(GreatSites.room_at(0.0) == WS.GREAT_TURTLE_BERTH and GreatSites.room_at(95.9) == WS.GREAT_TURTLE_BERTH and GreatSites.room_at(96.0) == WS.GREAT_TURTLE_ROOM, "14 blocs tout près, 24 ensuite")
	# Là où elle a pu s'arrêter, elle repart toujours : sa place, à un bloc près, ne se rejuge pas.
	for case: Array in [[1421, Vector2(1824.28, 1050.64)], [2330, Vector2(216.56, 234.86)]]:
		var land := WorldShape.new(case[0])
		var gone := GreatSites.turtle_tour(land, Callable(), case[1], 1)
		t.check(not GreatSites.deep_around(land, Vector2i(case[1].round())) and not gone.is_empty() and gone["way"] == 1, "graine %d, quittée sur son dos en %s : elle repart" % case)
		if not gone.is_empty():
			faults = Tours.faults(land, [], case[1], gone["points"])
			t.check(faults.values().max() <= 1, "et sa route est bonne (%s)" % faults)
	# Pas d'eau profonde autour d'elle : aucune route, et aucune erreur.
	t.check(GreatSites.turtle_tour(shape, Callable(), Vector2(1024, 1024), 1).is_empty(), "au milieu des terres : rien")
