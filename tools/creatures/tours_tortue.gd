extends SceneTree
## Les routes de la tortue-île sur beaucoup de graines : son mouillage et de quel côté il est,
## son premier pivot, le temps d'une recherche, et ce qu'elle fait d'une base sur la rive, d'une
## jetée vers elle, d'un seul bloc posé sur sa route, d'un barrage, de deux.
##   godot --headless --path . -s tools/creatures/tours_tortue.gd -- --graines=30 [--de=0]
## Code 1 si une place d'une route n'est pas bonne, ou s'il manque une route là où il en faut une.

const FAILS := {"sans_route": "pas de route", "mauvais": "place pas bonne", "corps": "le corps entier touche le fond ou un ouvrage",
	"barrage": "barrage mal contourné", "ferme": "fermée des deux côtés, elle part quand même", "regard": "le regard devant est plus sévère que la route",
	"mouillage": "mouillage sans terre en vue"}
## Arrêtée n'importe où sur son tour, et bases sur la rive : autant d'essais.
const SPOTS := 6


func _initialize() -> void:
	var seeds := 30
	var first := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--graines="):
			seeds = a.get_slice("=", 1).to_int()
		elif a.begins_with("--de="):
			first = a.get_slice("=", 1).to_int()
	GreatBeasts.registry()
	var out := []
	out.resize(seeds)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(k: int) -> void: out[k] = one((first + k) * 101 + 7), seeds, 3, true)) # pressées : les autres n'ont qu'un fil
	var sum := {}
	var worst := {"ms": 0.0, "pivot": 0.0, "points": 0, "reprises": 0}
	var tight := INF
	var sides := {}
	for r: Dictionary in out:
		print("graine %d : elle dort %s, à %.0f blocs de l'arrivée, terre à %d ; tour de %.0f blocs en %d points (%.0f ms), premier pivot de %.0f° ; barrage : %s" % [
			r["graine"], r["cote"], r["loin"], r["terre"], r["long"], r["points"], r["ms"], rad_to_deg(r["pivot"]), r["dit"]])
		for k: String in ["essais", "bases", "jetees", "seuls", "barrages"] + FAILS.keys():
			sum[k] = sum.get(k, 0) + r.get(k, 0)
			if FAILS.has(k) and r.get(k, 0) > 0:
				print("  %s : %d fois" % [FAILS[k], r[k]])
		for k: String in worst:
			worst[k] = maxf(worst[k], r["pire"].get(k, 0.0))
		tight = minf(tight, r["pire"]["serre"])
		sides[r["cote"]] = sides.get(r["cote"], 0) + 1
	print("%d graines, %d routes (%d bases sur la rive, %d jetées, %d blocs seuls, %d barrages)" % [seeds, sum["essais"], sum["bases"], sum["jetees"], sum["seuls"], sum["barrages"]])
	print("  au pire : %.0f ms, premier pivot %.0f° (%.0f s), %d points, virage de rayon %.0f" % [worst["ms"], rad_to_deg(worst["pivot"]), worst["pivot"] / WS.GREAT_TURTLE_PIVOT, worst["points"], tight])
	print("  mouillages : ", ", ".join(sides.keys().map(func(k: String) -> String: return "%s %d" % [k, sides[k]])))
	var bad := 0
	for k: String in FAILS:
		bad += sum[k]
	print("%d défaut(s)" % bad)
	quit(1 if bad > 0 else 0)


## Tout ce qui se demande d'un pays.
static func one(world_seed: int) -> Dictionary:
	var shape := WorldShape.new(world_seed)
	var spawn := shape.find_spawn_point()
	var ring := GreatSites.loop(shape)
	var her := ring[GreatSites.mooring(shape, spawn, ring, true)]
	var r := {"graine": world_seed, "cote": GreatSites.side_of(her), "loin": her.distance_to(Vector2(spawn.x, spawn.z)), "terre": _shore_from(shape, her, 200).y,
		"pire": {"ms": 0.0, "points": 0, "serre": INF, "pivot": 0.0}, "essais": 0, "long": 0.0, "points": 0, "ms": 0.0, "pivot": 0.0, "dit": ""}
	r["mouillage"] = int(r["terre"] < 0 or r["terre"] > WS.GREAT_SHORE_FAR + 1)
	# De son mouillage, dans un pays vierge.
	var virgin := try_tour(r, shape, [], her)
	if virgin.is_empty():
		return r
	var line := line_of(virgin["points"])
	r["long"] = line.length
	r["points"] = virgin["points"].size()
	r["ms"] = r["pire"]["ms"]
	var yaw: float = TurtleKeeper.read({"mooring": [her.x, her.y]})["yaw"]
	r["pivot"] = absf(angle_difference(yaw, line.place(0.0)[1]))
	r["pire"]["pivot"] = r["pivot"]
	# Arrêtée n'importe où, et tout contre le milieu d'une case.
	for b in SPOTS:
		var at := Vector2(line.place(line.length * (b + 0.37) / SPOTS)[0].x, line.place(line.length * (b + 0.37) / SPOTS)[0].z)
		try_tour(r, shape, [], at, 1 if b % 2 == 0 else -1)
	for off: Vector2 in [Vector2(0.3, 0.0), Vector2(-1.4, 0.8)]:
		try_tour(r, shape, [], her + off)
	# Une base sur la rive la plus proche, tout autour de l'île.
	for b in SPOTS:
		var land := _shore_from(shape, ring[ring.size() * b / SPOTS], 120)
		if land.y < 0:
			continue
		var base := BaseZone.rect(land)
		if GreatSites.good(shape, free_of([base]), her, her):
			r["bases"] = r.get("bases", 0) + 1
			try_tour(r, shape, [base], her)
	# Une jetée de quarante blocs, de la terre vers elle.
	var land := _shore_from(shape, her, 200)
	if land.y > 0:
		var from := Vector2(land.x, land.z)
		var jetty := Rect2i(Vector2i(from), Vector2i.ONE).expand(Vector2i(from.move_toward(her, minf(40.0, land.y - WS.GREAT_TURTLE_ROOM))))
		r["jetees"] = 1
		try_tour(r, shape, [jetty], her)
	# Un seul bloc au milieu de sa route.
	for share: float in [0.1, 0.6]:
		var p: Vector3 = line.place(line.length * share)[0]
		r["seuls"] = r.get("seuls", 0) + 1
		try_tour(r, shape, [Rect2i(floori(p.x), floori(p.z), 1, 1)], her)
	_try_dam(r, shape, her, line)
	return r


## Un barrage du milieu du monde à son bord, au tiers de sa route : elle va jusque devant ; de
## là, elle fait demi-tour ; un second derrière elle : elle ne part plus.
static func _try_dam(r: Dictionary, shape: WorldShape, her: Vector2, line: GreatRoute) -> void:
	r["barrages"] = 1
	var dam := dam_at(Vector2(line.place(line.length / 3.0)[0].x, line.place(line.length / 3.0)[0].z))
	var there := try_tour(r, shape, [dam], her)
	if there.is_empty():
		return
	var points: PackedVector3Array = there["points"]
	var stop := Vector2(points[-1].x, points[-1].z)
	var gap := gap_to(dam, stop)
	var back := try_tour(r, shape, [dam], stop)
	var ok: bool = there["way"] == 1 and not back.is_empty() and back["way"] == -1 and gap >= WS.GREAT_TURTLE_ROOM and gap < WS.GREAT_TURTLE_ROOM * 4
	r["barrage"] = int(not ok)
	r["dit"] = "arrêt à %.0f blocs de lui, puis demi-tour de %.0f blocs" % [gap, line_of(back["points"]).length if not back.is_empty() else 0.0]
	# Refermé derrière elle, à quelques blocs de la place qu'il lui faut.
	var behind: Vector3 = line_of(points).place(line_of(points).length - WS.GREAT_TURTLE_LEAST - 18.0)[0]
	var shut := [dam, dam_at(Vector2(behind.x, behind.z), 1)]
	if GreatSites.good(shape, free_of(shut), stop, stop):
		r["ferme"] = int(not GreatSites.turtle_tour(shape, free_of(shut), stop, 1).is_empty())


## Du milieu du monde à son bord, par `at`, dans l'axe le plus proche.
static func dam_at(at: Vector2, wide := 33) -> Rect2i:
	var from := at - Vector2.ONE * WS.WORLD_SIZE / 2.0
	var c := Vector2i(at)
	if absf(from.x) > absf(from.y):
		return Rect2i(WS.WORLD_SIZE / 2 if from.x > 0.0 else 0, c.y - wide / 2, WS.WORLD_SIZE / 2, wide)
	return Rect2i(c.x - wide / 2, WS.WORLD_SIZE / 2 if from.y > 0.0 else 0, wide, WS.WORLD_SIZE / 2)


static func gap_to(rect: Rect2i, at: Vector2) -> float:
	return maxf(maxf(rect.position.x - at.x, at.x - rect.end.x), maxf(rect.position.y - at.y, at.y - rect.end.y))


static func free_of(kept: Array) -> Callable:
	return func(rect: Rect2i) -> bool: return not kept.any(func(k: Rect2i) -> bool: return k.intersects(rect))


static func line_of(points: PackedVector3Array) -> GreatRoute:
	return GreatRoute.make(points, 0.0, 1.0, {"turn": GreatBeasts.beast(GreatBeasts.TURTLE)["turn"]})


## Une recherche, chronométrée, puis relue tout du long.
static func try_tour(r: Dictionary, shape: WorldShape, kept: Array, at: Vector2, sense := 1) -> Dictionary:
	var t := Time.get_ticks_usec()
	var tour := GreatSites.turtle_tour(shape, free_of(kept), at, sense)
	r["pire"]["ms"] = maxf(r["pire"]["ms"], (Time.get_ticks_usec() - t) / 1000.0)
	r["essais"] += 1
	if tour.is_empty():
		r["sans_route"] = r.get("sans_route", 0) + 1
		return tour
	var points: PackedVector3Array = tour["points"]
	r["pire"]["points"] = maxi(r["pire"]["points"], points.size())
	for k: String in ["mauvais", "corps", "regard"]:
		r[k] = r.get(k, 0) + faults(shape, kept, at, points)[k]
	for part: Array in line_of(points)._parts:
		if part.size() > 4:
			r["pire"]["serre"] = minf(r["pire"]["serre"], (part[3] as Vector3).length())
	return tour


## Ce qui cloche sur cette route : au pas de contrôle, les places qui ne sont pas bonnes ; de
## bloc en bloc, celles où son corps entier aurait moins d'un bloc d'eau sous lui ou toucherait un
## ouvrage ; et, d'où qu'elle regarde devant elle, celles que le regard refuserait.
static func faults(shape: WorldShape, kept: Array, from: Vector2, points: PackedVector3Array) -> Dictionary:
	var free := free_of(kept)
	var line := line_of(points)
	var out := {"mauvais": 0, "corps": 0, "regard": 0}
	for d in ceili(line.length) + 1:
		var here := line.place(minf(d, line.length))
		var at := Vector2(here[0].x, here[0].z)
		if d % WS.GREAT_LOOP_CHECK == 0:
			out["mauvais"] += int(not GreatSites.good(shape, free, at, from))
		var body := Transform2D(-float(here[1]), at) * GreatShape.outline()
		for p in body:
			if shape.surface_height(floori(p.x), floori(p.y)) > WS.SEA_LEVEL - WS.GREAT_TURTLE_DEPTH + 3 or not free.call(Rect2i(Vector2i(p.floor()), Vector2i.ONE)):
				out["corps"] += 1
				break
	var way := TurtleWay.tour(points, TurtleWay.resting(points[0], 0.0).moment(0.0), 0.0)
	way.then(way.turned_at(), 1, 1, 0)
	var clock := way.turned_at()
	while way.left(clock) > 0.0:
		out["regard"] += int(TurtleKeeper.is_shut_ahead(way, clock, free))
		clock += 7.3
	return out


## La terre la plus proche de `at`, à `far` blocs au plus : Vector3i(x, distance, z), distance -1 :
## aucune.
static func _shore_from(shape: WorldShape, at: Vector2, far: int) -> Vector3i:
	for d in range(12, far, 4):
		for k in 32:
			var p := at + Vector2.from_angle(TAU * k / 32.0) * d
			if shape.surface_height(floori(p.x), floori(p.y)) > WS.SEA_LEVEL:
				return Vector3i(floori(p.x), d, floori(p.y))
	return Vector3i(0, -1, 0)
