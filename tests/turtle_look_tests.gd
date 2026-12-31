extends "res://tests/great_tests.gd"
## Tests du corps de la tortue-île et de ses petits (docs/plan_creatures.md §9, étape G6) :
## ce que l'on voit est ce qui porte, ses états, ses petits. "--only=tortue-île".


func run() -> void:
	t._test("tortue-île : on marche sur ce que l'on voit", _test_body)
	t._test("tortue-île : son corps ne bouge pas, sa tête et ses nageoires si", _test_pose)
	t._test("tortue-île : son maillage", _test_mesh)
	t._test("tortue-île : ses formes de collision", _test_hulls)
	t._test("tortue-île : la place qu'elle prend sur l'eau", _test_outline)
	t._test("tortue-île : ses petits, jamais l'un dans l'autre", _test_brood)
	t._test("tortue-île : ses petits s'écartent", _test_shy)
	t._test("tortue-île : ses petits ne reculent pas quand elle part", _test_departure)
	t._test("tortue-île : posée ailleurs d'un coup, ses petits avec elle", _test_set_down)
	t._test("tortue-île : un petit passe sous qui lui vient dessus", _test_dive)
	t._test("tortue-île : elle regarde qui est sur son dos", _test_look_back)
	t._test("tortue-île : sa nageoire passe au-dessus des planches", _test_fin_over)
	t._test("tortue-île : sa nageoire se voit tant qu'elle porte", _test_fin_shown)
	t._test("tortue-île : jusqu'où elle se voit, et de quelle finesse", _test_far)
	t._test("tortue-île : son feuillage ne cache jamais tout", _test_leaves)
	t._test("tortue-île : l'œil dans son cou voit au travers", _test_neck)
	t._test("tortue-île : les noms passent devant son écume", _test_names)
	t._test("tortue-île : les poissons s'ouvrent devant elle", _test_fish)
	t._test("tortue-île : chez le joueur", _test_actor)


static func _pose(awake: float, swim := 0.0, beat := 0.0, side := 0) -> TurtlePose:
	var p := TurtlePose.new()
	p.out = awake
	p.swim = swim
	p.beat = beat
	p.side = side
	p.quay = absf(side)
	return p


## Les triangles de la mère dans cette pose, comme le shader les place.
static func _faces(mesh: ArrayMesh, pose: TurtlePose, kinds: Array, who := 0) -> PackedVector3Array:
	var a := mesh.surface_get_arrays(0)
	var bones := pose.bones()
	var rest := TurtlePose.rest()
	var out := PackedVector3Array()
	for i: int in a[Mesh.ARRAY_INDEX]:
		var c: PackedFloat32Array = (a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).slice(i * 4, i * 4 + 4)
		if roundi((a[Mesh.ARRAY_COLOR] as PackedColorArray)[i].b * 3.0) != who or not kinds.has(int(c[3])):
			continue
		var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		var one := int(c[0]) % TurtlePose.BONES
		var two := int(c[1]) % TurtlePose.BONES
		out.append((bones[one] * (rest[one].affine_inverse() * p)).lerp(bones[two] * (rest[two].affine_inverse() * p), c[2]))
	return out


func _test_body() -> void:
	for level: String in TurtleView.FINE:
		var mesh := TurtleMesh.build(TurtleView.FINE[level])
		for side: int in [0, 1, -1]:
			var faces := _faces(mesh, _pose(1.0, 0.0, 0.0, side), [TurtleMesh.Kind.SHELL, TurtleMesh.Kind.SKIN])
			var shape := GreatShape.turtle(side)
			var gaps: Array[float] = []
			var bare := 0 # il porte, et rien ne s'y voit : le bord d'un polygone
			for z in range(-14, 15):
				for x in range(-23, 24):
					var at := Vector2(x * 0.5 + 0.01, z * 0.5 + 0.02)
					var body := GreatShape.top(shape, at.x, at.y)
					if body < 0.3 or Vector2(at.x, at.y + 6.2).length() < 1.8: # sous sa nuque
						continue
					var top := -INF
					for i in range(0, faces.size(), 3):
						var hit: Variant = Geometry3D.segment_intersects_triangle(Vector3(at.x, 3.2, at.y), Vector3(at.x, -0.6, at.y), faces[i], faces[i + 1], faces[i + 2])
						top = maxf(top, hit.y) if hit != null else top
					if top == -INF:
						bare += 1
					else:
						gaps.append(absf(body - top))
			gaps.sort()
			t.check(gaps.size() > 200 and gaps[int(gaps.size() * 0.9)] <= 0.3 and gaps[-1] < 0.6 and bare <= 4,
				"%s, quai %d : à %.2f bloc de ce qui se voit (neuf points sur dix), %.2f au pire, %d points de bord sans rien" % [level, side, gaps[int(gaps.size() * 0.9)], gaps[-1], bare])


func _test_pose() -> void:
	var asleep := _pose(0.0).bones()
	var shape := GreatShape.turtle(0)
	var mesh := TurtleMesh.build(3)
	t.check(asleep[TurtlePose.BODY] == Transform3D.IDENTITY and _pose(1.0, 1.0, 0.4).bones()[TurtlePose.BODY] == Transform3D.IDENTITY, "le dos ne bouge jamais")
	# Endormie : un îlot. Rien de la tête ni des nageoires ne se voit au-dessus de l'eau.
	var seen := 0
	for p in _faces(mesh, _pose(0.0), [TurtleMesh.Kind.SKIN, TurtleMesh.Kind.HEAD, TurtleMesh.Kind.EYE]):
		seen += int(p.y > 0.0 and p.y > GreatShape.top(shape, p.x, p.z) - 0.05)
	t.check(seen == 0, "endormie, ni tête ni nageoire (%d points dehors)" % seen)
	t.check(_pose(1.0).bones()[TurtlePose.HEAD].origin.y > 1.4 and _pose(1.0).bones()[TurtlePose.HEAD].origin.z < -7.0, "éveillée, la tête haute, devant elle")
	var up := _pose(1.0)
	up.high = 1.0
	t.check(up.bones()[TurtlePose.HEAD].origin.y > _pose(1.0).bones()[TurtlePose.HEAD].origin.y + 0.5, "elle la lève pour regarder")
	# Rien ne saute : d'un centième à l'autre, chaque os bouge peu.
	var jump := 0.0
	for k in 100:
		var a := _pose(k / 100.0).bones()
		var b := _pose((k + 1) / 100.0).bones()
		for i in TurtlePose.BONES:
			jump = maxf(jump, a[i].origin.distance_to(b[i].origin))
	t.check(jump < 0.5, "elle s'éveille sans à-coup (%.2f)" % jump)
	# En route, elle ne sort pas de l'eau : ses nageoires battent dessous.
	var high := -INF
	for k in 12:
		for p in _faces(mesh, _pose(1.0, 1.0, k / 12.0), [TurtleMesh.Kind.SKIN]):
			high = maxf(high, p.y if absf(p.x) > 6.5 else -INF)
	t.check(high < 0.6, "ses nageoires battent au ras de l'eau (%.2f au plus haut)" % high)
	# Le quai, posé, est celui qui porte, quelle que soit la nage.
	var laid := _pose(1.0, 0.6, 0.3, -1).bones()
	t.check(laid[TurtlePose.FIN].is_equal_approx(TurtlePose.rest()[TurtlePose.FIN]) and laid[TurtlePose.TIP].is_equal_approx(TurtlePose.rest()[TurtlePose.TIP]), "sa nageoire en quai ne bouge plus")


func _test_mesh() -> void:
	var most := [160, 900, 2200, 3500, 5000]
	var code := FileAccess.get_file_as_string("res://client/great/tortue_os.gdshaderinc")
	for s in TurtleMesh.SCUTES:
		var want := Vector3(s.x * 6.0, s.y * 7.6, s.z)
		var found := false
		for piece in code.get_slice("vec3[](", 1).get_slice(";", 0).split("vec3("):
			var n := piece.split_floats(",")
			found = found or n.size() >= 3 and Vector3(n[0], n[1], n[2]).distance_to(want) < 0.01
		t.check(found, "le shader connaît l'écaille %s" % want)
	var before := 0
	for f in TurtleMesh.FINE.size():
		var mesh := TurtleMesh.build(f)
		var n := mesh.surface_get_array_index_len(0) / 3
		t.check(mesh.get_surface_count() == 1 and n <= most[f] and n > before, "finesse %d : %d triangles, d'un seul dessin" % [f, n])
		before = n
		var a := mesh.surface_get_arrays(0)
		var bad := 0
		for p: Vector3 in a[Mesh.ARRAY_NORMAL]:
			bad += int(not p.is_finite() or absf(p.length() - 1.0) > 0.01)
		t.check(bad == 0, "finesse %d : ses normales" % f)
		t.check(_wrong_paws(a) == 0, "finesse %d : ses pattes de derrière, tournées vers dehors d'un bout à l'autre" % f)
	# Fermée dessous : du fond, on ne voit pas au travers.
	var under := _faces(TurtleMesh.build(2), _pose(1.0), [TurtleMesh.Kind.BELLY, TurtleMesh.Kind.SHELL])
	for x in range(-4, 5, 2):
		for z in range(-5, 6, 2):
			var hits := 0
			for i in range(0, under.size(), 3):
				hits += int(Geometry3D.segment_intersects_triangle(Vector3(x + 0.03, -6, z + 0.04), Vector3(x + 0.03, -0.5, z + 0.04), under[i], under[i + 1], under[i + 2]) != null)
			t.check(hits > 0, "un ventre en %d, %d" % [x, z])


## Les faces des pattes de derrière, à elle et aux petits, qui montrent leur dos : d'une seule
## face, la peau y ferait un trou.
func _wrong_paws(a: Array) -> int:
	var paws := {}
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var order: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in points.size():
		var bone := int(bones[i * 4])
		if bone % TurtlePose.BONES in [TurtlePose.REAR, TurtlePose.REAR_R]:
			var box: AABB = paws.get(bone, AABB(points[i], Vector3.ZERO))
			paws[bone] = box.expand(points[i])
	var wrong := 0
	for t0 in range(0, order.size(), 3):
		var paw: Variant = paws.get(int(bones[order[t0] * 4]))
		if paw != null:
			var p := points[order[t0]]
			var q := points[order[t0 + 1]]
			var r := points[order[t0 + 2]]
			wrong += int((p - r).cross(p - q).dot((p + q + r) / 3.0 - (paw as AABB).get_center()) <= 0.0)
	return wrong


func _test_hulls() -> void:
	for side: int in [0, 1]:
		var shape := GreatShape.turtle(side)
		var hulls := GreatShape.hulls(shape)
		t.check(hulls.size() == shape.size(), "une forme par boule")
		for i in hulls.size():
			var h := hulls[i]
			var worst := 0.0
			for q in h:
				var p := (shape[i][0] as Vector3).lerp(q, 0.99)
				if q.y > 0.1:
					worst = maxf(worst, q.y - GreatShape.top(shape, p.x, p.z))
			t.check(h.size() < 320 and worst < 0.12, "ses points sont sur son dos (%.3f)" % worst)


## Rien d'elle n'en sort, sauf sa nageoire en quai ; et celle-ci couvre le bord d'un radeau.
func _test_outline() -> void:
	var line := GreatShape.outline(0)
	t.check(Geometry2D.convex_hull(line).size() == line.size() + 1 and line == GreatShape.outline(1), "convexe, le même des deux côtés")
	var mesh := TurtleMesh.build(3)
	var kinds := [TurtleMesh.Kind.SHELL, TurtleMesh.Kind.BELLY, TurtleMesh.Kind.SKIN, TurtleMesh.Kind.HEAD, TurtleMesh.Kind.EYE]
	var out := {}
	for swim: float in [0.0, 0.5, 1.0]:
		for k in 12:
			for look: float in [0.0, TurtleActor.LOOK_MOST, -TurtleActor.LOOK_MOST]:
				for high: float in [0.0, 1.0]:
					var pose := _pose(1.0 if k > 0 else 0.7, swim, k / 12.0)
					pose.look.x = look
					pose.high = high
					for p in _faces(mesh, pose, kinds):
						if not Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), line):
							out[Vector3i(p.round())] = true
	t.check(out.is_empty(), "tout tient dans son contour (dehors : %s)" % [out.keys().slice(0, 6)])
	var q: Array = GreatShape.turtle(1)[1]
	var edge: float = GreatShape.OUTLINE[2].x
	t.check(q[0].x + q[1].x - edge > 1.0 and q[0].y - q[2] > WS.RAFT_DECK_HEIGHT - WS.RAFT_DRAFT, "la nageoire passe d'un bloc au-dessus des planches")


func _moment(swim: float, turn := 0.0) -> TurtleMoment:
	var m := TurtleMoment.new()
	m.place = Transform3D(Basis(Vector3.UP, 0.7), Vector3(300, WS.SEA_LEVEL, 400))
	m.swim = swim
	m.awake = 1.0
	m.trail = func(back: float) -> Array:
		var a := back * turn
		var at := Vector3((1.0 - cos(a)) / turn, 0, sin(a) / turn) if turn != 0.0 else Vector3(0, 0, back)
		return [m.place * at, 0.7 + a]
	return m


func _apart(places: Array[Transform3D], m: TurtleMoment) -> float:
	var out := INF
	for i in 3:
		out = minf(out, TurtleBrood.apart(places[i].orthonormalized(), TurtleBrood.SIZES[i], m.place, 1.0))
		for j in i:
			out = minf(out, TurtleBrood.apart(places[i].orthonormalized(), TurtleBrood.SIZES[i], places[j].orthonormalized(), TurtleBrood.SIZES[j]))
	return out


func _test_brood() -> void:
	var worst := INF
	var far := 0.0
	var step := 0.0
	for turn: float in [0.0, 1.0 / 24.0, -1.0 / 24.0, 1.0 / 80.0]:
		var before: Array[Transform3D] = []
		for k in 101:
			var m := _moment(k / 100.0, turn)
			var places := TurtleBrood.places(m)
			worst = minf(worst, _apart(places, m))
			for i in 3:
				far = maxf(far, places[i].origin.distance_to(m.place.origin))
				t.check(places[i].origin.y == m.place.origin.y and absf(places[i].basis.get_scale().x - TurtleBrood.SIZES[i]) < 0.001, "à flot, à sa taille") if k % 50 == 0 else null
				if not before.is_empty():
					step = maxf(step, places[i].origin.distance_to(before[i].origin))
			before = places
	t.check(worst > -0.05, "ni dans leur mère, ni l'un dans l'autre (%.2f)" % worst)
	t.check(far < 31.0, "jamais loin d'elle (%.1f)" % far)
	t.check(step < 1.5, "de la file au nid sans sauter (%.2f par centième)" % step)
	t.check(TurtleBrood.places(_moment(0.4, 0.02)) == TurtleBrood.places(_moment(0.4, 0.02)), "le même instant, les mêmes places")
	var still := TurtleMoment.new()
	t.check(TurtleBrood.places(still).size() == 3, "sans chemin parcouru, ils sont là")
	# Au repos, ils ne sont pas du côté où elle tend sa nageoire droite, ni sous la gauche.
	for side: int in [1, -1]:
		var tip := _moment(0.0).place * Vector3(side * 12.0, 0, -2.3)
		for p in TurtleBrood.places(_moment(0.0)):
			t.check(p.origin.distance_to(tip) > 5.5, "la place d'un radeau reste libre (%.1f)" % p.origin.distance_to(tip))


func _actor() -> TurtleActor:
	TurtleView.prepare(VisualSettings.quality())
	var a := TurtleActor.new()
	a.me = Node3D.new()
	t.root.add_child(a.me)
	a.me.global_position = Vector3(300, 70, 480)
	t.root.add_child(a)
	return a


func _test_shy() -> void:
	var a := _actor()
	var m := _moment(0.0)
	a.play(m, 0.0, 0.1)
	var calm := a.brood[0].origin
	a.me.global_position = calm + Vector3(1.0, 0, 0.5)
	var before := a.brood.duplicate()
	var fast := 0.0
	var worst := INF
	for k in 80:
		a.play(m, k * 0.1, 0.1)
		for i in 3:
			fast = maxf(fast, a.brood[i].origin.distance_to(before[i].origin) / 0.1)
		worst = minf(worst, _apart(a.brood, m))
		before = a.brood.duplicate()
	var away := a.brood[0].origin.distance_to(a.me.global_position)
	t.check(away > 3.0, "un nageur arrive : le petit s'écarte (%.1f blocs)" % away)
	t.check(fast < 9.0 and worst > -0.4, "sans sauter (%.1f blocs/s), sans entrer dans personne (%.2f)" % [fast, worst])
	a.me.global_position = Vector3(300, 70, 480)
	for k in 200:
		a.play(m, 8.0 + k * 0.1, 0.1)
	t.check(a.brood[0].origin.distance_to(calm) < 0.3, "il revient quand on s'en va")
	var raft := Node3D.new()
	t.root.add_child(raft)
	raft.global_position = calm
	a.rafts = {7: raft}
	for k in 80:
		a.play(m, 30.0 + k * 0.1, 0.1)
	t.check(a.brood[0].origin.distance_to(calm) > 3.0, "un radeau aussi (%.1f)" % a.brood[0].origin.distance_to(calm))
	raft.free()
	a.play(m, 40.0, 0.1) # un radeau parti ne casse rien
	a.me.free()
	a.free()


## Posée ailleurs d'un coup, et tournée : ses petits restent autour d'elle, là où ils étaient. Au
## repos : leurs places ne tiennent alors qu'à la sienne, sans sillage que l'essai laisserait
## derrière.
func _test_set_down() -> void:
	for moved: Transform3D in [Transform3D(Basis(Vector3.UP, 1.0), Vector3(12, 0, -9)), Transform3D(Basis(Vector3.UP, PI), Vector3(3, 0, 2))]:
		var a := _actor()
		a.me.global_position = Vector3(300, WS.SEA_LEVEL, 450)
		var m := TurtleWay.resting(Vector3(300, WS.SEA_LEVEL, 400), 0.4, 0.0, 1.0).moment(0.0)
		a.play(m, 0.0, 0.05)
		a.play(m, 0.05, 0.05)
		var shape: Array = a.brood.map(func(b: Transform3D) -> Vector3: return m.place.affine_inverse() * b.origin)
		var was := m.place
		m.place = Transform3D(moved.basis * was.basis, was.origin + moved.origin)
		a.follow_set_down(m.place * was.affine_inverse())
		a.play(m, 0.1, 0.05)
		var off := 0.0
		for i in 3:
			off = maxf(off, (m.place.affine_inverse() * a.brood[i].origin).distance_to(shape[i]))
		t.check(off < 0.2, "posée %.0f blocs plus loin : ses petits à %.2f de leur place" % [moved.origin.length(), off])
		a.me.free()
		a.free()


## Elle pivote, puis part : ils attendent leur tour, et la file se fait en avançant.
func _test_departure() -> void:
	for turn: float in [0.0, 1.2, -1.2]:
		var a := _actor()
		a.me.global_position = Vector3(300, WS.SEA_LEVEL, 450) # d'où on la voit, sans gêner personne
		var from := TurtleWay.resting(Vector3(300, WS.SEA_LEVEL, 400), turn, 0.0, 1.0).moment(0.0)
		var w := TurtleWay.tour(PackedVector3Array([Vector3(300, WS.SEA_LEVEL, 400), Vector3(300, WS.SEA_LEVEL, 200)]), from, 5.0)
		w.then(w.turned_at(), 1.0, 1.0, 0.0)
		var back := [0.0, 0.0, 0.0]
		var fast := 0.0
		var worst := INF
		var before: Array[Transform3D] = []
		var clock := 0.0
		while clock < w.turned_at() + 45.0:
			var m := w.moment(clock)
			a.play(m, clock, 0.05)
			worst = minf(worst, _apart(a.brood, m))
			for i in 3 if not before.is_empty() else 0:
				var step := (a.brood[i].origin - before[i].origin).dot(before[i].basis.z.normalized())
				back[i] += maxf(step, 0.0) if m.swim > 0.0 else 0.0
				fast = maxf(fast, step / 0.05)
			before = a.brood.duplicate()
			clock += 0.05
		var m := w.moment(clock)
		var late := 0.0
		for i in 3:
			late = maxf(late, a.brood[i].origin.distance_to(TurtleBrood.places(m)[i].origin))
		t.check(back.max() < 1.5 and fast < 0.9, "tournée de %.1f : reculés de %.1f, %.1f et %.1f blocs, à %.2f blocs/s au plus" % [turn, back[0], back[1], back[2], fast])
		t.check(late < 0.5 and worst > -0.4, "et les voilà en file (à %.2f de leur place ; jamais l'un dans l'autre : %.2f)" % [late, worst])
		a.me.free()
		a.free()


## Un radeau, ou un nageur, qui va droit sur un petit : ni planche ni personne dans son dos, ni
## son arbre au travers d'un pont. [secondes dedans, blocs de profondeur au pire].
func _crossing(a: TurtleActor, i: int, angle: float, half: Vector2, speed: float) -> Array:
	const STEP := 0.05
	var m := _moment(0.0)
	a.brood.clear()
	a._clock = NAN
	var way := Vector3(sin(angle), 0, cos(angle))
	var raft := Node3D.new()
	t.root.add_child(raft)
	raft.rotation.y = atan2(-way.x, -way.z)
	var on_raft := half.x > 1.0
	a.rafts = {1: raft} if on_raft else {}
	raft.global_position = TurtleBrood.places(m)[i].origin - way * 25.0
	var inside := 0.0
	var deep := 0.0
	var tree := _faces(_mesh_seen(), _pose(0.0), [TurtleMesh.Kind.LEAF, TurtleMesh.Kind.BARK], i + 1)
	for k in int(50.0 / speed / STEP):
		var next := raft.global_position + way * speed * STEP
		var l := m.place.affine_inverse() * next
		if Vector2(l.x / 8.5, l.z / 10.0).length() < 1.0: # le serveur le retient à son contour, à elle
			break
		raft.global_position = next
		a.me.global_position = next + Vector3(0, 0.65 if on_raft else -WS.SWIM_FLOAT, 0)
		a.play(m, 40.0 + k * STEP, STEP)
		var over := 0.0
		var into := a.brood[i].affine_inverse()
		for u in 7:
			for v in 7:
				for y: float in ([-0.35, 0.15, 0.65] if on_raft else [-0.85, 0.0, 0.6]):
					var p := raft.global_transform * Vector3(lerpf(-half.x, half.x, u / 6.0), y, lerpf(-half.y, half.y, v / 6.0))
					if GreatShape.holds(GreatShape.turtle(0), into * p):
						over = maxf(over, GreatShape.top(GreatShape.turtle(0), (into * p).x, (into * p).z) * TurtleBrood.SIZES[i] - (into * p).y * TurtleBrood.SIZES[i])
		for n in range(0, tree.size(), 7) if on_raft else 0:
			var p := raft.global_transform.affine_inverse() * (a.brood[i] * tree[n])
			if absf(p.x) < half.x and absf(p.z) < half.y and p.y > -0.35:
				over = maxf(over, 0.1)
		inside += STEP if over > 0.0 else 0.0
		deep = maxf(deep, over)
	raft.free()
	a.rafts = {}
	return [inside, deep]


static func _mesh_seen() -> ArrayMesh:
	return TurtleMesh.build(3)


func _test_dive() -> void:
	var a := _actor()
	for case: Array in [["un radeau", Vector2(1.5, 2.0), WS.RAFT_SPEED], ["un nageur", Vector2(0.3, 0.3), 2.7]]:
		for i in 3:
			var worst := [0.0, 0.0]
			for k in 8:
				var r := _crossing(a, i, TAU * k / 8.0, case[1], case[2])
				worst = r if r[0] > worst[0] else worst
			t.check(worst[0] <= 0.1, "%s droit sur le petit %d : %.1f s dedans au pire, de %.2f bloc" % [case[0], i + 1, worst[0], worst[1]])
	# Passé, le petit remonte ; et il ne plonge pas pour qui reste à côté.
	var m := _moment(0.0)
	a.me.global_position = Vector3(300, 70, 480)
	for k in 200:
		a.play(m, 90.0 + k * 0.05, 0.05)
	t.check(a.brood.all(func(p: Transform3D) -> bool: return absf(p.origin.y - WS.SEA_LEVEL) < 0.001), "puis ils remontent")
	# On vient à côté : sans le presser, il ne bronche pas ; à toute allure, il plonge et remonte.
	var beside := a.brood[2].origin + Vector3(5.5, -WS.SWIM_FLOAT, 0.0)
	for speed: float in [1.2, 2.7]:
		a.me.global_position = beside + Vector3(12.0, 0, 0)
		for k in 200:
			a.play(m, 110.0 + k * 0.05, 0.05)
		var low := INF
		for k in int(12.0 / speed / 0.05) + 100: # puis il attend cinq secondes
			a.me.global_position = beside + Vector3(maxf(12.0 - k * 0.05 * speed, 0.0), 0, 0)
			a.play(m, 120.0 + k * 0.05, 0.05)
			low = minf(low, a.brood[2].origin.y - WS.SEA_LEVEL)
		t.check(low > -0.001 or speed > 2.0, "à %.1f blocs/s, il le laisse venir (%.2f)" % [speed, low])
		t.check(absf(a.brood[2].origin.y - WS.SEA_LEVEL) < 0.001, "à %.1f blocs/s, puis arrêté à côté : il est là (%.2f)" % [speed, a.brood[2].origin.y - WS.SEA_LEVEL])
	a.me.free()
	a.free()


## Debout n'importe où sur sa carapace, on la voit se retourner ; et elle ne change pas de côté
## à chaque pas de qui se promène au milieu.
func _test_look_back() -> void:
	var m := _moment(0.0)
	var none := 0
	var spots := 0
	for x in range(-5, 6):
		for z in range(-7, 8):
			var y := GreatShape.top(GreatShape.turtle(0), x, z)
			if y < 0.4:
				continue
			spots += 1
			var look := TurtleActor.look_to(m.place, [m.place * Vector3(x, y, z)] as Array[Vector3])
			none += int(not look.is_finite() or absf(look.x) < 1.0 or x != 0 and signf(look.x) != -signf(x))
	t.check(spots > 100 and none == 0, "%d endroits de son dos, %d sans un regard de ce côté-là" % [spots, none])
	var a := _actor()
	m.awake = 1.0
	var turns := 0
	var side := 0.0
	for k in 1200: # une minute à aller et venir d'un pas de part et d'autre du milieu
		var x := 0.6 * sin(k * 0.05 * 1.7)
		a.me.global_position = m.place * Vector3(x, GreatShape.top(GreatShape.turtle(0), x, 1.0), 1.0)
		a.play(m, 5.0 + k * 0.05, 0.05)
		if absf(a._look.x) > 0.8 and signf(a._look.x) != side:
			side = signf(a._look.x)
			turns += 1
	t.check(turns == 1 and absf(a._look.x) > 1.0, "elle le garde du même œil (%d fois retournée, %.2f)" % [turns, a._look.x])
	for k in 200:
		a.me.global_position = m.place * Vector3(3.0 * side, 2.0, 1.0)
		a.play(m, 70.0 + k * 0.05, 0.05)
	t.check(a._look.x * side < -1.0, "passé de l'autre côté : elle se tourne vers lui (%.2f)" % a._look.x)
	a.me.free()
	a.free()


## Elle se lève d'abord, puis s'ouvre : jamais au travers d'un radeau arrêté contre elle.
func _test_fin_over() -> void:
	var edge: float = GreatShape.OUTLINE[2].x
	var deck := WS.RAFT_DECK_HEIGHT - WS.RAFT_DRAFT
	var mesh := TurtleMesh.build(3)
	var last := _pose(1.0, 0.0, 0.0, 1)
	var jump := 0.0
	for side: int in [1, -1]:
		var in_planks := 0
		var deep := 0.0
		var before := PackedVector3Array()
		for k in 41:
			for idle: float in [0.0, 4.0, 9.0]:
				var p := _pose(1.0, 0.0, 0.2, side)
				p.quay = k / 40.0
				p.idle = idle
				var points := _faces(mesh, p, [TurtleMesh.Kind.SKIN])
				for q in points:
					if q.x * side > edge and q.y < deck and q.y > -WS.RAFT_DRAFT:
						in_planks += 1
						deep = maxf(deep, deck - q.y)
				if idle == 0.0:
					for i in before.size():
						jump = maxf(jump, before[i].distance_to(points[i]))
					before = points
				last = p
		t.check(in_planks == 0, "nageoire %d : %d points dans les planches, jusqu'à %.2f" % [side, in_planks, deep])
	t.check(jump < 0.9, "elle se pose sans à-coup (%.2f par quarantième)" % jump)


## Quand elle la rentre, elle porte encore un moment : on la voit sous les pieds de qui y revient,
## et ce qu'on montre rejoint ensuite, sans saut, ce qu'elle fait.
func _test_fin_shown() -> void:
	var mesh := TurtleMesh.build(3)
	var m := TurtleMoment.new()
	m.side = 1
	m.bears = true
	for quay: float in [1.0, 0.9, 0.8, 0.7]:
		m.quay = quay
		var p := _pose(1.0, 0.0, 0.2, 1)
		p.quay = TurtleActor.fin_shown(m)
		var skin := _faces(mesh, p, [TurtleMesh.Kind.SKIN])
		var under := 0
		var all := 0
		for x: float in [6.5, 7.5, 8.5, 9.5, 10.5, 11.5]:
			for z: float in [-3.6, -2.3, -1.0]:
				all += 1
				var top := GreatShape.top(GreatShape.fin(1), x, z)
				for i in range(0, skin.size(), 3):
					var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x, 6, z), Vector3.DOWN, skin[i], skin[i + 1], skin[i + 2])
					if hit != null and hit.y > top - 0.25:
						under += 1
						break
		t.check(under >= all - 1, "rentrée à %.1f, montrée à %.2f : %d places sur %d sous les pieds" % [quay, p.quay, under, all])
	m.quay = WS.GREAT_TURTLE_BEARS
	var held := TurtleActor.fin_shown(m)
	m.bears = false
	t.check(is_equal_approx(held, TurtleActor.fin_shown(m)), "elle cesse de porter sans qu'on la voie sauter (%.2f)" % held)


## La longue-vue rapproche : ce qu'elle montre ne disparaît pas parce que la vue de base est
## courte ; et son arbre garde ses feuilles tant qu'on les distingue.
func _test_far() -> void:
	var a := _actor()
	var m := _moment(0.0)
	m.awake = 1.0
	var camera := Camera3D.new()
	t.root.add_child(camera)
	camera.current = true
	var keep := VisualSettings._quality
	for level: String in ["basse", "moyenne", "haute"]:
		VisualSettings._quality = level
		TurtleView.prepare(level)
		var seen := func(away: float, fov: float) -> bool:
			camera.fov = fov
			camera.global_position = m.place * Vector3(0, 3, away)
			a.play(m, 0.0, 0.05)
			return a.visible
		t.check(not seen.call(TurtleActor.FAR[level] + 20.0, WS.FP_VIEW_FOV), "%s : à l'œil nu, plus rien au-delà de %.0f" % [level, TurtleActor.FAR[level]])
		t.check(seen.call(TurtleActor.FAR[level] + 20.0, WS.SPYGLASS_FOV), "%s : dans la longue-vue, si" % level)
		t.check(not seen.call(1500.0, WS.SPYGLASS_FOV), "%s : jusqu'au bout du pays, non" % level)
		var near: Mesh = null
		seen.call(5.0, WS.FP_VIEW_FOV)
		near = a.view.body.mesh
		seen.call(VisualSettings.get_value("great_lod_distance") * 1.5, WS.FP_VIEW_FOV)
		t.check(a.view.body.mesh == near, "%s : à %.0f blocs, toutes ses feuilles" % [level, VisualSettings.get_value("great_lod_distance") * 1.5])
		seen.call(TurtleActor.FAMILY_FAR + 5.0, WS.FP_VIEW_FOV)
		t.check(a.view.body.mesh != near, "%s : au loin, une silhouette" % level)
	VisualSettings._quality = keep
	camera.free()
	a.me.free()
	a.free()


## Combien de rayons de l'image tombent sur ses feuilles, sur cent, depuis `eye` tourné vers `to`.
static func _leaves_seen(leaves: PackedVector3Array, eye: Vector3, to: Vector3) -> float:
	var look := Transform3D(Basis(), eye).looking_at(to, Vector3.UP).basis
	var hits := 0
	for u in range(-3, 4):
		for v in range(-2, 3):
			var way := look * Vector3(u * 0.42, v * 0.36, -1.0).normalized() * 12.0
			for i in range(0, leaves.size(), 3):
				if Geometry3D.segment_intersects_triangle(eye, eye + way, leaves[i], leaves[i + 1], leaves[i + 2]) != null:
					hits += 1
					break
	return hits * 100.0 / (7 * 5)


## La caméra de dos, l'œil sous l'arbuste : ses feuilles s'effacent, son tronc reste.
func _test_leaves() -> void:
	var a := _actor()
	var m := _moment(0.0)
	m.awake = 1.0
	var camera := Camera3D.new()
	t.root.add_child(camera)
	camera.current = true
	var leaves := _faces(TurtleMesh.build(TurtleView.FINE[VisualSettings.quality()]), _pose(1.0), [TurtleMesh.Kind.LEAF])
	# La caméra de dos, comme CameraRig la place, qui que l'on regarde ; et l'œil lui-même.
	var green := 0
	var bare := 0
	for feet: Vector2 in [Vector2(0, -1), Vector2(-1, 0), Vector2(-2, -1), Vector2(1, -1), Vector2(-3, -3), Vector2(3, 3)]:
		for yaw: float in [0.0, 0.5, -0.5, 2.4]:
			for back: float in [WS.THIRD_PERSON_DISTANCE, 0.0]:
				var foot := Vector3(feet.x, GreatShape.top(GreatShape.turtle(0), feet.x, feet.y), feet.y)
				var look := Basis.from_euler(Vector3(-0.15, yaw, 0))
				var eye := foot + Vector3.UP * WS.PLAYER_EYE_HEIGHT + look * Vector3(0.7 if back > 0.0 else 0.0, 0, back)
				a.me.global_position = m.place * foot
				camera.global_transform = m.place * Transform3D(look, eye)
				for k in 20:
					a.play(m, 5.0 + k * 0.05, 0.05)
				var gone: Variant = a.view.material.get_shader_parameter("couronne")
				var share := gone.w as float if gone is Vector4 else 0.0
				var seen := _leaves_seen(leaves, eye, eye - look.z)
				var most := 60.0 if back == 0.0 else 40.0 # de dos, c'est lui qu'elles cacheraient
				green += int(seen > most)
				bare += int(share == 1.0)
				if seen > most:
					t.check(share == 1.0, "debout en %s, tourné de %.1f, à %.1f : %.0f %% de feuilles, effacées à %.0f %%" % [feet, yaw, back, seen, share * 100])
				elif seen < 5.0 and back == 0.0:
					t.check(share == 0.0, "debout en %s, tourné de %.1f, à %.1f : %.0f %% de feuilles, on les voit" % [feet, yaw, back, seen])
	t.check(bare < 24, "et la plupart du temps, son arbre est là (%d sur 48)" % bare)
	t.check(green >= 4, "des endroits où elles rempliraient l'écran (%d)" % green)
	for path: String in ["res://client/great/tortue_os.gdshaderinc"]:
		t.check(FileAccess.get_file_as_string(path).contains("couronne") and FileAccess.get_file_as_string(path).contains("IN_SHADOW_PASS"), "le dessin le suit, et son ombre reste")
	camera.free()
	a.me.free()
	a.free()


## Debout à l'avant, sous sa tête levée, l'œil peut être dans son cou : on voit au travers.
func _test_neck() -> void:
	for path: String in ["res://client/great/tortue.gdshader", "res://client/allure/peint/tortue.gdshader"]:
		var modes := FileAccess.get_file_as_string(path).get_slice("render_mode", 1).get_slice(";", 0)
		t.check(not modes.contains("cull_disabled"), "l'œil dans son cou n'en voit pas le dedans (%s)" % path.get_file())
	# Un brin d'herbe, lui, se voit des deux côtés.
	var blades := _faces(TurtleMesh.build(3), _pose(1.0), [TurtleMesh.Kind.GRASS])
	var fronts := {}
	for i in range(0, blades.size(), 3):
		var middle := ((blades[i] + blades[i + 1] + blades[i + 2]) * 300.0).round()
		fronts[middle] = (fronts.get(middle, Vector3.ZERO) as Vector3) + (blades[i] - blades[i + 2]).cross(blades[i] - blades[i + 1])
	t.check(fronts.size() > 100 and fronts.values().all(func(n: Vector3) -> bool: return n.length() < 0.0001), "ses %d brins d'herbe, des deux côtés" % fronts.size())


func _test_names() -> void:
	var a := _actor()
	var sign := Label3D.new()
	UiStyle.world_sign(sign)
	t.check(sign.render_priority > a.view.water.render_priority and sign.outline_render_priority > a.view.water.render_priority and sign.outline_render_priority < sign.render_priority
		and sign.render_priority < WS.EDGE_OVERLAY_RENDER_PRIORITY, "un nom se dessine après l'écume, son contour dessous (%d, %d ; %d)" % [sign.render_priority, sign.outline_render_priority, a.view.water.render_priority])
	sign.free()
	a.me.free()
	a.free()


class _Field extends Node:
	var turtle: TurtleBody


class _Sea extends Node:
	var local_player := Node3D.new()
	var remote_players := {}
	var great_field := _Field.new()


## Là où un banc croise sa route, plus un poisson dans son corps.
func _test_fish() -> void:
	const Bancs := preload("res://client/allure/peint/bancs.gd")
	var shape := WorldShape.new(2024)
	var ring := GreatSites.loop(shape)
	var sea := _Sea.new()
	t.root.add_child(sea)
	t.root.add_child(sea.local_player)
	sea.great_field.turtle = TurtleBody.new()
	var b: Node = Bancs.new()
	b.jeu = sea
	b.matiere = ShaderMaterial.new()
	var shell := [[Vector3(0, -0.3, 0), Vector3(5.8, 2.5, 7.4), 2.0]]
	var before := 0
	var after := 0
	for k in range(0, ring.size(), maxi(ring.size() / 160, 1)):
		var m := TurtleMoment.new()
		var next := ring[(k + 1) % ring.size()]
		m.place = Transform3D(Basis(Vector3.UP, atan2(ring[k].x - next.x, ring[k].y - next.y)), Vector3(ring[k].x, WS.SEA_LEVEL, ring[k].y))
		sea.great_field.turtle.moment = m
		sea.local_player.global_position = m.place * Vector3(15, 3, 0)
		b._nageurs(0.1)
		var her: Vector4 = b.matiere.get_shader_parameter("nageurs")[0]
		for bank in Bancs.autour(shape, ChunkEdits.new(), ring[k], 24.0):
			var many := Bancs.combien(bank, 1.0)
			for i in many:
				var at: Vector3 = Bancs.place(bank, i, many, k * 7.0)[0]
				var into := m.place.affine_inverse()
				before += int(GreatShape.holds(shell, into * at))
				# Ce que poisson.gdshader en fait ; le plus hardi (h.y nul).
				var r := her.w * 0.8
				var e := at - Vector3(her.x, her.y, her.z)
				e.y -= clampf(e.y, 0.0, 1.5)
				if e.length() < r:
					at += e / maxf(e.length(), 0.05) * (r - e.length()) * 0.9
				after += int(GreatShape.holds(shell, into * at))
	t.check(before > 0 and after == 0, "%d poissons sur son chemin, %d dans son corps" % [before, after])
	b.free()
	sea.great_field.turtle.free()
	sea.great_field.free()
	sea.local_player.free()
	sea.free()


func _test_actor() -> void:
	var a := _actor()
	var m := _moment(0.0)
	m.awake = 0.0
	a.play(m, 0.0, 0.1)
	t.check(a.visible and (a.view.material.get_shader_parameter("yeux") as Vector4) == Vector4.ZERO, "endormie, les yeux fermés")
	t.check(TurtleActor.stir_of(0.0) == 0.0 and TurtleActor.stir_of(0.25) > 0.9 and TurtleActor.stir_of(1.0) == 0.0, "l'eau ne frémit que quand elle s'éveille")
	t.check((a.view.material.get_shader_parameter("os") as PackedVector4Array).size() == TurtleMesh.FAMILY * TurtlePose.BONES * 3, "un os par ligne du shader")
	# Elle regarde qui approche, où que ce soit devant ; derrière elle, non.
	for yaw: float in [0.0, 1.0, -1.0]:
		var p := m.place * (Vector3(0, 1, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 30.0)
		var look := TurtleActor.look_to(m.place, [p] as Array[Vector3])
		t.check(signf(roundf(look.x * 10.0)) == signf(yaw) and absf(look.x) <= TurtleActor.LOOK_MOST, "regard vers %.0f : %.2f" % [yaw, look.x])
	t.check(not TurtleActor.look_to(m.place, [m.place * Vector3(0.5, 2, 20)] as Array[Vector3]).is_finite(), "pas dans son dos")
	m.awake = 1.0
	a.me.global_position = m.place * Vector3(-20, 0, -20)
	for k in 60:
		a.play(m, 3.5 + k * 0.05, 0.05)
	t.check(a._look.x > 0.4 and a._high > 0.8, "elle lève la tête et la tourne vers lui (%.2f, %.2f)" % [a._look.x, a._high])
	m.side = -1
	m.quay = 1.0
	m.bears = true
	a.play(m, 7.0, 0.05)
	t.check(a.view.water.get_shader_parameter("quai") == -1.0, "l'écume fait le tour de sa nageoire posée")
	# Au loin : plus rien, et rien ne se perd au retour.
	a.me.global_position = m.place * Vector3(0, 0, -5000)
	var camera: Camera3D = t.root.get_camera_3d()
	if camera == null:
		a.play(m, 8.0, 0.05)
		t.check(not a.visible and a.brood.is_empty(), "trop loin, elle ne se dessine pas")
		a.me.global_position = m.place * Vector3(0, 0, -100)
		a.play(m, 8.1, 0.05)
		t.check(a.visible and a.brood.size() == 3, "de retour, toute la famille")
	var ready := TurtleView.specimens(Allure.new())
	t.check(ready.size() == 2, "de quoi préparer la carte graphique")
	for n in ready:
		n.free()
	a.me.free()
	a.free()
