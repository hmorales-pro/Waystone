extends SceneTree
## Les nuits du géant de mousse sur beaucoup de graines : le voit-on passer, d'où part-il,
## par où passe-t-il, en combien de temps le chemin se calcule. Code 0 : dans les limites.
##   godot --headless --path . -s tools/creatures/nuits_geant.gd -- --graines=50 [--de=0]

const Outils := preload("res://tests/giant_tests.gd")


func _initialize() -> void:
	var seeds := 50
	var first := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--graines="):
			seeds = a.get_slice("=", 1).to_int()
		elif a.begins_with("--de="):
			first = a.get_slice("=", 1).to_int()
	ShownGround.prepare_tables()
	var out := []
	out.resize(seeds)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(s: int) -> void: out[s] = _one(first + s), seeds))
	var made := 0
	var forests := 0
	var seen := 0
	var bad := 0
	var slow := 0
	var waits := []
	for r: Dictionary in out:
		forests += int(r.has("spot"))
		if not r.has("near"):
			if r.has("spot"):
				print("  graine %d : aucun chemin vers %s" % [r["seed"], r["spot"]])
			continue
		made += 1
		seen += int(r["seen"] > 0)
		waits.append(r["wait"])
		slow = maxi(slow, r["ms"])
		if r["from"] < 99.0 or r["from"] > 143.0 or r["near"] < WS.GREAT_GIANT_PASS_CLOSE or r["near"] > WS.GREAT_GIANT_PASS_MOST or not r["hidden"]:
			bad += 1
			print("  hors limites : ", r)
	waits.sort()
	print("il passe au bout de %.0f s (moitié), %.0f s (neuf sur dix), %.0f s au plus" % [waits[waits.size() / 2], waits[waits.size() * 9 / 10], waits[-1]])
	print("%d forêts, %d chemins, vu d'où l'on est %d fois ; %d hors limites ; %d ms au plus" % [forests, made, seen, bad, slow])
	quit(0 if bad == 0 and made >= forests * 9 / 10 else 1)


func _one(s: int) -> Dictionary:
	var shape := WorldShape.new(s * 101 + 9)
	var spot := Outils._forest_spot(shape, s)
	if spot == Vector3.ZERO:
		return {"seed": s}
	var t0 := Time.get_ticks_msec()
	var eye := spot + Vector3.UP * WS.PLAYER_EYE_HEIGHT
	var plan := GiantNight.plan(GiantSites.make(shape), spot, [[eye, 0.3]], GiantNight.goal(shape, spot, [], s), 70, s)
	if plan.is_empty():
		return {"seed": s, "spot": spot}
	var pts: PackedVector3Array = plan["points"]
	return {"seed": s, "spot": spot, "ms": Time.get_ticks_msec() - t0, "near": GiantNight.closest(pts, Vector2(spot.x, spot.z)),
		"from": Vector2(pts[0].x - spot.x, pts[0].z - spot.z).length(), "steps": pts.size(), "hidden": GiantNight.is_hidden(shape, pts[0], [[eye, 0.3]], true),
		"wait": GiantNight.first_near(pts, Vector2(spot.x, spot.z)) * WS.GREAT_GIANT_STEP,
		"seen": GiantNight.sights(shape, eye, pts)}
