extends SceneTree
## Essai 5 (docs/plan_creatures.md §8) : les lieux des grandes créatures sur beaucoup de
## graines, avec le vrai code et les vraies pierres (WaystoneSites.plan).
##   godot --headless --path . -s tools/great_sites_check.gd -- --seeds=200 [--part=1/4] [--bati]
## Pour chacune : un nid (sol, troncs et feuillages relus par block_at, pierre la plus
## proche), où l'on va à pied depuis sa pierre ; de la pierre, on voit le dragon ouvrir
## les yeux ; une boucle en eau profonde et son mouillage, une terre en vue, du côté de l'île
## que la seed tire (les huit sortent, sur cinquante graines ou plus). --bati : le même monde très
## bâti : une base dans une case de 64 blocs sur quatre, sauf en eau profonde, et une sur
## le nid du monde vierge.
## Code 1 s'il en manque dans un seul monde.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var count := 200
	var part := Vector2i(1, 1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			count = int(a.get_slice("=", 1))
		elif a.begins_with("--part="):
			part = Vector2i(int(a.get_slice("=", 1).get_slice("/", 0)), int(a.get_slice("/", 1)))
	var built := OS.get_cmdline_user_args().has("--bati")
	var seeds: Array = load("res://tests/run_tests.gd")._waystone_test_seeds(count).slice(0, count)
	var reports := []
	for i in seeds.size():
		if i % part.y == part.x - 1:
			reports.append({"seed": seeds[i]})
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(
		func(k: int) -> void: report(reports[k], built), reports.size(), -1, true))
	var failures := 0
	var sums := {"seen": 0, "lands": 0, "far": 0, "drop5": 0}
	var ms := Vector2.ZERO
	var walks := []
	var loops := []
	var moors := []
	var sides := {}
	for r: Dictionary in reports:
		for e: String in r.get("errors", ["rien calculé"]):
			failures += 1
			print("graine %d : %s" % [r["seed"], e])
		for k: String in sums:
			sums[k] += int(r.get(k, false))
		ms = ms.max(Vector2(r.get("nest_ms", 0.0), r.get("loop_ms", 0.0)))
		walks.append(r.get("walk", 0))
		loops.append(r.get("loop", 0.0))
		moors.append(r.get("moor", 0.0))
		sides[r.get("side", "")] = sides.get(r.get("side", ""), 0) + 1
	if reports.size() >= 50 and sides.size() < Passages.WAYS.size():
		failures += 1
		print("la tortue ne dort jamais que de %d côtés" % sides.size())
	walks.sort()
	loops.sort()
	moors.sort()
	var m := reports.size() / 2
	print("%s : %d graines, %d défaut(s) ; nid vu de sa pierre : %d ; il s'y pose : %d ; pierre à plus de 160 : %d ; dénivelé 5 : %d" % [
		"ESSAI 5, très bâti" if built else "ESSAI 5", reports.size(), failures, sums["seen"], sums["lands"], sums["far"], sums["drop5"]])
	print("  à pied : %d blocs (médiane), %d au plus ; boucle : %.0f blocs (de %.0f à %.0f) ; mouillage à %.0f de l'arrivée (de %.0f à %.0f) ; au plus lent %.0f ms et %.0f ms" % [
		walks[m], walks[-1], loops[m], loops[0], loops[-1], moors[m], moors[0], moors[-1], ms.x, ms.y])
	print("  la tortue dort : ", ", ".join(Passages.WAYS.map(func(w: String) -> String: return "%s %d" % [w, sides.get(w, 0)])))
	quit(1 if failures > 0 else 0)


static func report(r: Dictionary, built := false) -> void:
	var errors := []
	var shape := WorldShape.new(r["seed"])
	var spawn := shape.find_spawn_point()
	var stones: Array[Vector3i] = []
	for s in WaystoneSites.plan(shape, spawn):
		stones.append(s["pos"])
	var free := Callable()
	if built:
		var first := GreatSites.nest(shape, spawn, stones)
		var on: Vector3i = first.get("nest", Vector3i.ZERO)
		free = func(rect: Rect2i) -> bool: return is_free(shape, Vector2i(on.x, on.z), rect)
	var t := Time.get_ticks_usec()
	var nest := GreatSites.nest(shape, spawn, stones, free)
	r["nest_ms"] = (Time.get_ticks_usec() - t) / 1000.0
	if nest.is_empty():
		errors.append("pas de nid")
	else:
		errors.append_array(nest_errors(shape, spawn, stones, nest))
		var at: Vector3i = nest["nest"]
		var stone: Vector3i = stones[nest["stone"]]
		r["seen"] = nest["seen"]
		r["far"] = Vector2(at.x - stone.x, at.z - stone.z).length() > WS.GREAT_NEST_FAR
		r["drop5"] = nest["drop"] > WS.GREAT_NEST_DROP
		r["walk"] = walk(shape, stone, at)
		if r["walk"] < 0:
			errors.append("nid %s : pas de chemin à pied depuis sa pierre %s" % [at, stone])
		var stage := GreatSites.stage(shape, stone, free)
		if stage.is_empty():
			errors.append("de la pierre %s, on ne voit le dragon nulle part" % stone)
		r["lands"] = stage.get("lands", false)
	t = Time.get_ticks_usec()
	var way := GreatSites.loop(shape, free)
	r["loop_ms"] = (Time.get_ticks_usec() - t) / 1000.0
	if way.is_empty():
		errors.append("pas de boucle en eau profonde")
	else:
		errors.append_array(loop_errors(shape, way, free))
		var length := 0.0
		for i in way.size():
			length += way[i].distance_to(way[(i + 1) % way.size()])
		r["loop"] = length
		var moor := way[GreatSites.mooring(shape, spawn, way, true)]
		r["moor"] = moor.distance_to(Vector2(spawn.x, spawn.z))
		r["side"] = GreatSites.side_of(moor)
		if not GreatSites.sees_land(shape, moor):
			errors.append("mouillage %s : aucune terre en vue" % moor)
	r["errors"] = errors


## Le monde très bâti de --bati ; `on` : le nid du monde vierge.
static func is_free(shape: WorldShape, on: Vector2i, rect: Rect2i) -> bool:
	var half := WS.BASE_ZONE_HALF
	var zone := Vector2i.ONE * (2 * half + 1)
	if on != Vector2i.ZERO and rect.intersects(Rect2i(on - Vector2i.ONE * half, zone)):
		return false
	for cz in range((rect.position.y - 64) / 64, rect.end.y / 64 + 1):
		for cx in range((rect.position.x - 64) / 64, rect.end.x / 64 + 1):
			var h := WorldFeatures.hash2(shape.world_seed, cx, cz)
			var corner := Vector2i(cx * 64 + (h >> 4) % 31, cz * 64 + (h >> 9) % 31)
			if h % 4 == 0 and rect.intersects(Rect2i(corner, zone)) and not GreatSites.is_deep(shape, corner.x + half, corner.y + half):
				return false
	return true


## Ce qui cloche dans un nid, relu bloc par bloc (WorldShape.block_at).
static func nest_errors(shape: WorldShape, spawn: Vector3, stones: Array[Vector3i], nest: Dictionary) -> Array:
	var errors := []
	var at: Vector3i = nest["nest"]
	var lo := 1 << 30
	var clear := WS.GREAT_NEST_CLEAR
	for dz in range(-clear, clear + 1):
		for dx in range(-clear, clear + 1):
			var d := dx * dx + dz * dz
			if d > clear * clear:
				continue
			var h := shape.surface_height(at.x + dx, at.z + dz)
			if d <= WS.GREAT_NEST_HALF * WS.GREAT_NEST_HALF:
				lo = mini(lo, h)
				if h > at.y:
					errors.append("nid %s : le sol monte dans le corps" % at)
			for y in range(h, h + WS.TREE_TRUNK_MAX + 3):
				var id := shape.block_at(at.x + dx, y, at.z + dz)
				if id == Blocks.LOG or (id == Blocks.LEAVES and d <= WS.GREAT_NEST_HALF * WS.GREAT_NEST_HALF):
					errors.append("nid %s : un arbre" % at)
					break
	if at.y - lo > WS.GREAT_NEST_DROP_MOST:
		errors.append("nid %s : %d blocs de dénivelé" % [at, at.y - lo])
	if Vector2(at.x - spawn.x, at.z - spawn.z).length() <= WS.GREAT_NEST_SPAWN_CLEARANCE:
		errors.append("nid %s : trop près de l'arrivée" % at)
	var own := Vector2(at.x - stones[nest["stone"]].x, at.z - stones[nest["stone"]].z).length()
	if own < WS.GREAT_NEST_NEAR or own > WS.GREAT_NEST_FAR_MOST:
		errors.append("nid %s : à %.0f blocs de sa pierre" % [at, own])
	for s in stones:
		if Vector2(at.x - s.x, at.z - s.z).length() < own:
			errors.append("nid %s : une autre pierre est plus proche" % at)
	return errors


## Ce qui cloche dans une boucle : l'eau sous tout le corps, au pas de contrôle, sur
## tout le chemin ; elle fait le tour du milieu du monde.
static func loop_errors(shape: WorldShape, way: PackedVector2Array, free: Callable) -> Array:
	var errors := []
	var middle := Vector2.ONE * WS.WORLD_SIZE / 2.0
	var turn := 0.0
	for i in way.size():
		var a := way[i]
		var b := way[(i + 1) % way.size()]
		turn += (a - middle).angle_to(b - middle)
		for k in 4:
			var p := Vector2i(a.lerp(b, k / 4.0))
			if not GreatSites.deep_around(shape, p):
				errors.append("boucle : pas assez d'eau en %s" % p)
			if free.is_valid() and not free.call(Rect2i(p, Vector2i.ONE)):
				errors.append("boucle : une base en %s" % p)
	if absf(absf(turn) - TAU) > 0.01:
		errors.append("boucle : elle ne fait pas le tour")
	return errors


## Blocs à marcher de la pierre au nid : on monte d'un bloc, on descend de trois, on
## nage, un tronc arrête. -1 : pas de chemin.
static func walk(shape: WorldShape, from: Vector3i, to: Vector3i) -> int:
	var a := Vector2i(from.x, from.z)
	var goal := Vector2i(to.x, to.z)
	var heights := {a: shape.surface_height(a.x, a.y)}
	var far := {a: 0}
	var queue: Array[Vector2i] = [a]
	var head := 0
	var room := Rect2i(a, Vector2i.ONE).expand(goal).grow(96)
	while head < queue.size():
		var c := queue[head]
		head += 1
		if (c - goal).length_squared() <= WS.GREAT_NEST_HALF * WS.GREAT_NEST_HALF:
			return far[c]
		for d: Vector2i in GreatSites.SIDES.slice(0, 4):
			var n := c + d
			if far.has(n) or not room.has_point(n) or not WorldShape.is_inside(n.x, n.y):
				continue
			if not heights.has(n):
				var h := maxi(shape.surface_height(n.x, n.y), WS.SEA_LEVEL)
				var t := WorldFeatures.tree_cell(shape, WorldFeatures.cell_of(n.x, WS.TREE_CELL), WorldFeatures.cell_of(n.y, WS.TREE_CELL))
				heights[n] = 1 << 20 if t != WorldFeatures.NONE and t.x == n.x and t.y == n.y else h
			if heights[n] - heights[c] > 1 or heights[c] - heights[n] > 3:
				continue
			far[n] = far[c] + 1
			queue.append(n)
	return -1
