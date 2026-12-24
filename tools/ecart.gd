extends SceneTree
## Écart entre le sol montré (relief sans cubes, ShownGround) et la grille, sur
## POINTS points de terre : règle WS.SHOWN_GAP. Puis ce qui dépasse du pont d'un
## radeau amené contre une rive, là où le serveur le laisse aller.
##   godot --headless --path . -s tools/ecart.gd
## Avec -- --mondes=1,2,3 : toutes les colonnes de terre de ces seeds, à la place
## (une minute par monde ; code de sortie 1 si l'une passe WS.SHOWN_GAP). Les pires
## lieux sont les bords de falaise, qu'un tirage de points ne trouve pas.

const POINTS := 5000
const RAFTS := 400
const WORLDS_ARG := "--mondes="
const SQUARE := 16 # colonnes de côté des carrés balayés
const WORST := 6 # lieux donnés par monde
## Points lus dans chaque colonne : le milieu et près des coins.
const SPOTS: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.1), Vector2(0.9, 0.9), Vector2(0.1, 0.9), Vector2(0.9, 0.1)]

var _rows: Array[Dictionary] = []
var _mutex := Mutex.new()


func _initialize() -> void:
	ShownGround.prepare_tables()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(WORLDS_ARG):
			var over := 0
			for s in arg.trim_prefix(WORLDS_ARG).split(","):
				over += _sweep(WorldShape.new(s.to_int()))
			quit(1 if over > 0 else 0)
			return
	var shape := WorldShape.new(123456789)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_gaps(shape, rng)
	_rafts(shape, rng)
	quit()


## Toutes les colonnes de terre d'un monde ; renvoie combien de points passent
## WS.SHOWN_GAP.
func _sweep(shape: WorldShape) -> int:
	var t0 := Time.get_ticks_msec()
	var n := WS.WORLD_SIZE / SQUARE
	_rows.clear()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_sweep_row.bind(shape, n), n))
	var all := {"land": 0, "over": 0, "lo": 0.0, "hi": 0.0, "worst": []}
	for r in _rows:
		all["land"] += r["land"]
		all["over"] += r["over"]
		all["lo"] = minf(all["lo"], r["lo"])
		all["hi"] = maxf(all["hi"], r["hi"])
		(all["worst"] as Array).append_array(r["worst"])
	var worst: Array = all["worst"]
	worst.sort_custom(func(a: Vector4, b: Vector4) -> bool: return absf(a.z) > absf(b.z))
	print("seed %d : %d colonnes de terre, sol montré moins face du bloc de %.2f à %.2f ; %d point(s) au-delà de %.1f (%d s)" % [
		shape.world_seed, all["land"], all["lo"], all["hi"], all["over"], WS.SHOWN_GAP, (Time.get_ticks_msec() - t0) / 1000])
	for v: Vector4 in worst.slice(0, WORST):
		print("  (%.1f, %.1f) : %.2f, face à %d" % [v.x, v.y, v.z, int(v.w)])
	return all["over"]


func _sweep_row(row: int, shape: WorldShape, n: int) -> void:
	var out := {"land": 0, "over": 0, "lo": 0.0, "hi": 0.0, "worst": []}
	for cx in n:
		var g := ShownGround.new()
		g.read(shape, null, cx * SQUARE, row * SQUARE, SQUARE)
		g.build_faces()
		var worst := Vector4.ZERO # le pire du carré : (x, z, écart, face)
		for i in SQUARE * SQUARE:
			var x := i % SQUARE
			var z := i / SQUARE
			var h := g.hauteur(x, z)
			if h < WS.SEA_LEVEL:
				continue
			out["land"] += 1
			for s in SPOTS:
				var at := Vector2(cx * SQUARE + x, row * SQUARE + z) + s
				var gap := g.floor_below(at.x, at.y, INF) - h
				if is_nan(gap):
					continue
				if absf(gap) > absf(worst.z):
					worst = Vector4(at.x, at.y, gap, h)
				out["lo"] = minf(out["lo"], gap)
				out["hi"] = maxf(out["hi"], gap)
				out["over"] += int(absf(gap) > WS.SHOWN_GAP)
		(out["worst"] as Array).append(worst)
	_mutex.lock()
	_rows.append(out)
	_mutex.unlock()


func _gaps(shape: WorldShape, rng: RandomNumberGenerator) -> void:
	var diff := []
	var slope := []
	while diff.size() < POINTS:
		var x := rng.randf_range(40.0, 2000.0)
		var z := rng.randf_range(40.0, 2000.0)
		var h := shape.surface_height(floori(x), floori(z))
		if h < WS.SEA_LEVEL:
			continue
		var y := ShownGround.surface_y(shape, x, z)
		diff.append(y - h)
		var gx := ShownGround.surface_y(shape, x + 0.5, z) - ShownGround.surface_y(shape, x - 0.5, z)
		var gz := ShownGround.surface_y(shape, x, z + 0.5) - ShownGround.surface_y(shape, x, z - 0.5)
		slope.append(rad_to_deg(atan(Vector2(gx, gz).length())))
	diff.sort()
	slope.sort()
	var at := func(list: Array, part: float) -> float: return list[int(part * (POINTS - 1))]
	print("sol montré moins face du bloc : 1 %% %.2f, médiane %.2f, 99 %% %.2f, extrêmes %.2f / %.2f"
		% [at.call(diff, 0.01), at.call(diff, 0.5), at.call(diff, 0.99), diff[0], diff[-1]])
	print("pente : médiane %.0f°, 90 %% %.0f°, 95 %% %.0f°, 99 %% %.0f° ; plus de %.0f° : %.1f %%" % [at.call(slope, 0.5),
		at.call(slope, 0.9), at.call(slope, 0.95), at.call(slope, 0.99), WS.RELIEF_FLOOR_ANGLE,
		100.0 * (POINTS - slope.bsearch(WS.RELIEF_FLOOR_ANGLE)) / POINTS])


## Radeaux contre une rive : hauteur du sol montré au-dessus du pont, sous lui.
func _rafts(shape: WorldShape, rng: RandomNumberGenerator) -> void:
	var deck := Raft.float_height() + WS.RAFT_DECK_HEIGHT
	var over := []
	while over.size() < RAFTS:
		var p := Vector3(rng.randf_range(40.0, 2000.0), 0.0, rng.randf_range(40.0, 2000.0))
		var yaw := rng.randf() * TAU
		var ahead := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var shore := p + ahead * 8.0
		if not WorldShape.is_inside(floori(shore.x), floori(shore.z)) \
				or shape.surface_height(floori(shore.x), floori(shore.z)) < WS.SEA_LEVEL or not _floats(shape, p, yaw):
			continue
		var n := 0
		while n < 60 and _floats(shape, p + ahead * 0.1, yaw):
			p += ahead * 0.1
			n += 1
		if n == 60:
			continue
		var top := -INF
		for q in Raft.footprint(p, yaw):
			top = maxf(top, ShownGround.surface_y(shape, q.x, q.y))
		over.append(top - deck)
	over.sort()
	var above := RAFTS - over.bsearch(0.0)
	print("radeau contre une rive : le sol montré dépasse du pont dans %.1f %% des cas ; médiane %.2f, 90 %% %.2f, 99 %% %.2f, au plus %.2f"
		% [100.0 * above / RAFTS, over[RAFTS / 2], over[int(RAFTS * 0.9)], over[int(RAFTS * 0.99)], over[-1]])


func _floats(shape: WorldShape, p: Vector3, yaw: float) -> bool:
	for q in Raft.footprint(p, yaw):
		if not WorldShape.is_inside(floori(q.x), floori(q.y)) \
				or shape.surface_height(floori(q.x), floori(q.y)) >= WS.SEA_LEVEL:
			return false
	return true
