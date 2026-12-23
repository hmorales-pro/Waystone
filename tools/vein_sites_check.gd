extends SceneTree
## Preuve des filons (world/vein_sites.gd), sans affichage : sur beaucoup de
## mondes, les mesures des rochers et un chercheur aveugle (tools/vein_seeker.gd)
## comparé à une marche au hasard et à une ligne droite. À relancer si on touche
## aux constantes WS.VEIN_* ou au relief. Environ une minute par lot de 4 mondes :
##   godot --headless --path . -s tools/vein_sites_check.gd -- --depuis=0 --mondes=4 --sortie=/tmp/filons
##   … --depuis=4, puis --depuis=8 ; ensuite le bilan de tous les lots :
##   godot --headless --path . -s tools/vein_sites_check.gd -- --bilan=/tmp/filons
## Cartes (relief, filons, parcours d'un chercheur) :
##   … -- --cartes=/tmp/filons --graine=123 [--pierre=4] [--marcheur=1]
## --marcheurs=n : recherches par pierre et par sorte de marcheur (4 par défaut).
## --rapide : les mesures des rochers seulement (pour beaucoup de mondes).
## Code de sortie 1 si une limite est dépassée (_problems).

const Seeker := preload("res://tools/vein_seeker.gd")
const TESTS_PATH := "res://tests/run_tests.gd"
## Sortes de recherches : [marcheur, avec l'aide de l'aube].
const RUNS: Array = [["lecteur", false], ["lecteur", true], ["fatigué", true], ["sans lire", false],
	["hasard", false], ["ligne droite", false]]
const LONG_SEARCH := 600.0
## Limites tenues par le bilan (code de sortie).
const MIN_ROCKS := 2
const MIN_FOUND := 0.9 # part des lecteurs qui trouvent, sans l'aube, en LONG_SEARCH
const NEAR_COAST := 256.0

var _args := {"depuis": "0", "mondes": "4", "marcheurs": "4", "graine": "123", "pierre": "-1", "marcheur": "1"}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		_args[arg.trim_prefix("--").get_slice("=", 0)] = arg.get_slice("=", 1) if arg.contains("=") else "1"
	_run.call_deferred()


func _run() -> void:
	if _args.has("cartes"):
		_draw_maps(str(_args["cartes"]), int(_args["graine"]), int(_args["pierre"]), int(_args["marcheur"]))
		quit(0)
		return
	var worlds: Array = []
	if _args.has("bilan"):
		var dir := str(_args["bilan"])
		for f in DirAccess.get_files_at(dir):
			if f.begins_with("lot_") and f.ends_with(".json"):
				worlds.append_array(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f))))
	else:
		var from := int(_args["depuis"])
		var count := int(_args["mondes"])
		var tests: GDScript = load(TESTS_PATH)
		var seeds: Array[int] = tests._waystone_test_seeds(from + count)
		var out: Array = []
		out.resize(count)
		var walkers := 0 if _args.has("rapide") else int(_args["marcheurs"])
		var t0 := Time.get_ticks_msec()
		var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
			out[i] = world_report(seeds[from + i], walkers), count)
		WorkerThreadPool.wait_for_group_task_completion(task)
		print("%d mondes à partir du n° %d : %.1f s" % [count, from, (Time.get_ticks_msec() - t0) / 1000.0])
		worlds = out
		if _args.has("sortie"):
			DirAccess.make_dir_recursive_absolute(str(_args["sortie"]))
			var file := FileAccess.open(str(_args["sortie"]).path_join("lot_%02d.json" % from), FileAccess.WRITE)
			file.store_string(JSON.stringify(worlds))
			file.close()
	_print_report(worlds)
	var problems := _problems(worlds)
	for p in problems:
		printerr("LIMITE : " + p)
	quit(1 if not problems.is_empty() else 0)


# --- Un monde ------------------------------------------------------------------------

static func stones_of(shape: WorldShape) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for s in WaystoneSites.plan(shape, shape.find_spawn_point()):
		out.append(s["pos"])
	return out


static func _flat(p: Vector3i) -> Vector2:
	return Vector2(p.x + 0.5, p.z + 0.5)


static func world_report(world_seed: int, walkers: int) -> Dictionary:
	var shape := WorldShape.new(world_seed)
	var spawn := WaystoneSites.spawn_column(shape.find_spawn_point())
	var stones := stones_of(shape)
	var ground := Seeker.Ground.new(shape)
	var veins: Array = []
	var all: Array[Dictionary] = []
	var cost: Array = []
	for k in stones.size():
		var t := Time.get_ticks_usec()
		var list := VeinSites.rocks(shape, stones, k, spawn)
		cost.append((Time.get_ticks_usec() - t) / 1000.0)
		veins.append(list)
		all.append_array(list)
	var out := {"seed": str(world_seed), "stones": stones.size(), "rocks": all.size(), "cost": cost, "count": [],
		"length": [], "gap": [], "sense": [], "alone": [], "shore": 0, "hidden": 0, "steps": 0, "slope": [],
		"usable": [], "circle": 0, "holed": 0, "runs": []}
	out.merge(_square_cost(all))
	for k in stones.size():
		_vein_report(out, ground, stones, veins, k, spawn, world_seed)
	out.merge(_start_distances(shape, stones, all, spawn))
	# Vu de l'arrivée sans bouger, en tournant sur soi.
	var eye := Vector3(spawn.x + 0.5, ground.height(spawn.x, spawn.y) + WS.PLAYER_EYE_HEIGHT, spawn.y + 0.5)
	out["welcome"] = int(all.any(func(r: Dictionary) -> bool:
		var top := _top(ground, _flat(r["pos"]))
		return Vector2(top.x - eye.x, top.z - eye.z).length() <= 60.0 and ground.sees(eye, top)))
	for k in stones.size():
		if walkers > 0:
			_search_report(out, ground, stones, veins, all, k, spawn, world_seed, walkers)
	return out


## Rochers d'un carré de 16 × 16 (ce que demandera l'affichage, pour écarter
## l'herbe) : temps d'une recherche dans la liste entière, plus grand nombre.
static func _square_cost(all: Array[Dictionary]) -> Dictionary:
	var squares := {}
	for r in all:
		var c := Vector2i(r["pos"].x >> 4, r["pos"].z >> 4)
		squares[c] = squares.get(c, 0) + 1
	var most := 0
	for c: Vector2i in squares:
		most = maxi(most, squares[c])
	var tries := 200
	var hits := 0
	var t := Time.get_ticks_usec()
	for i in tries:
		var box := Rect2i(i * 10, i * 7, 16, 16).grow(4)
		for r in all:
			if box.has_point(Vector2i(r["pos"].x, r["pos"].z)):
				hits += 1
	return {"square_us": float(Time.get_ticks_usec() - t) / tries, "square_max": most, "square_hits": hits}


static func _vein_report(out: Dictionary, ground: Seeker.Ground, stones: Array[Vector3i], veins: Array, k: int,
		spawn: Vector2i, world_seed: int) -> void:
	var list: Array[Dictionary] = veins[k]
	var stone := _flat(stones[k])
	var length := 0.0
	out["count"].append(list.size())
	for r in list:
		var at := _flat(r["pos"])
		var before := stone
		for q in list:
			if q["branch"] == r["branch"] and q["rank"] < r["rank"]:
				before = _flat(q["pos"]) # le plus éloigné des précédents : la liste va du plus près au plus loin
		var gap := at.distance_to(before)
		length += gap
		out["gap"].append(gap)
		out["steps"] += 1
		if gap > 40.0 or not ground.sees(Vector3(at.x, r["pos"].y + WS.PLAYER_EYE_HEIGHT, at.y), _top(ground, before)):
			out["hidden"] += 1
		out["sense"].append(rad_to_deg(absf(angle_difference(VeinSites.heading_angle(r["heading"]),
			(stone - at).angle()))))
		out["shore"] += int(r["shore"])
		var alone := INF
		for j in veins.size():
			if j != k:
				for q: Dictionary in veins[j]:
					alone = minf(alone, at.distance_to(_flat(q["pos"])))
		out["alone"].append(alone)
		var slope := 0
		for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			slope = maxi(slope, absi(ground.height(r["pos"].x + d.x, r["pos"].z + d.y) - r["pos"].y))
		out["slope"].append(slope)
	out["length"].append(length)
	out["usable"].append(_usable(ground, stones[k], list))
	if not list.is_empty():
		var start := VeinSites.lead(list, spawn)
		var zone := WaystoneSites.hint_center(world_seed, _key(k), start["pos"])
		out["circle"] += int(zone.distance_to(stone) < WS.WAYSTONE_HINT_RADIUS)
		out["holed"] += int(not VeinSites.is_whole(list, start["branch"]))


static func _top(ground: Seeker.Ground, at: Vector2) -> Vector3:
	return Vector3(at.x, ground.height(floori(at.x), floori(at.y)) + WS.VEIN_ROCK_HEIGHT, at.y)


static func _key(k: int) -> String:
	return "waystone:essai.%d" % k


## Nombre de rochers d'où l'on rejoint la pierre à pied ou à la nage (un bloc à
## monter au plus, quatre à descendre), de proche en proche.
static func _usable(ground: Seeker.Ground, stone: Vector3i, list: Array[Dictionary]) -> int:
	var left := {}
	var far := 0
	for r in list:
		left[Vector2i(r["pos"].x, r["pos"].z)] = true
		far = maxi(far, maxi(absi(r["pos"].x - stone.x), absi(r["pos"].z - stone.z)))
	far += 24
	var side := 2 * far + 1
	var seen := PackedByteArray()
	seen.resize(side * side)
	seen.fill(0)
	var line := PackedInt32Array([far * side + far])
	seen[far * side + far] = 1
	var n := 0
	var i := 0
	while i < line.size() and not left.is_empty():
		var j := line[i]
		i += 1
		var lx := j % side
		var lz := j / side
		var x := stone.x - far + lx
		var z := stone.z - far + lz
		if left.erase(Vector2i(x, z)):
			n += 1
		if lx == 0 or lz == 0 or lx == side - 1 or lz == side - 1:
			continue
		var h := maxi(ground.height(x, z), WS.SEA_LEVEL)
		for s: int in [1, -1, side, -side]:
			if seen[j + s] == 0:
				var up := h - maxi(ground.height(x + (s if absi(s) == 1 else 0), z + (s / side)), WS.SEA_LEVEL)
				if up <= 1 and up >= -Seeker.Ground.MAX_DROP:
					seen[j + s] = 1
					line.append(j + s)
	return n


## Distance au plus proche rocher depuis l'arrivée, les rivages et les chemins
## d'une pierre à sa voisine.
static func _start_distances(shape: WorldShape, stones: Array[Vector3i], all: Array[Dictionary],
		spawn: Vector2i) -> Dictionary:
	var coast: Array = []
	var coast_near: Array = []
	var step := 16
	var n := WS.WORLD_SIZE / step
	var dry := PackedByteArray()
	dry.resize(n * n)
	for z in n:
		for x in n:
			dry[z * n + x] = int(shape.surface_height(x * step, z * step) > WS.SEA_LEVEL)
	for z in range(1, n - 1):
		for x in range(1, n - 1):
			var i := z * n + x
			if dry[i] == 1 and dry[i - 1] + dry[i + 1] + dry[i - n] + dry[i + n] < 4:
				var at := Vector2(x * step, z * step)
				var d := _nearest(all, at)
				coast.append(d)
				for s in stones:
					if at.distance_to(_flat(s)) <= NEAR_COAST:
						coast_near.append(d)
						break
	var paths: Array = []
	var crossed := 0
	for k in stones.size():
		var a := _flat(stones[k])
		var b := Vector2.INF
		for j in stones.size():
			if j != k and (b == Vector2.INF or a.distance_to(_flat(stones[j])) < a.distance_to(b)):
				b = _flat(stones[j])
		var close := INF
		var length := a.distance_to(b)
		var t := 32.0 # au-delà de la zone de la pierre que l'on quitte
		while t < length - 32.0:
			var p := a.lerp(b, t / length)
			if shape.surface_height(floori(p.x), floori(p.y)) > WS.SEA_LEVEL:
				var d := _nearest(all, p)
				paths.append(d)
				close = minf(close, d)
			t += 16.0
		crossed += int(close <= 40.0)
	return {"spawn": _nearest(all, Vector2(spawn)), "coast": coast, "coast_near": coast_near, "paths": paths,
		"crossed": crossed}


static func _nearest(all: Array[Dictionary], at: Vector2) -> float:
	var best := INF
	for r in all:
		best = minf(best, at.distance_to(_flat(r["pos"])))
	return best


# --- Les chercheurs --------------------------------------------------------------------

## D'où l'on vient vers la pierre k : l'arrivée, ou la pierre voisine.
static func origin_of(stones: Array[Vector3i], k: int, spawn: Vector2i) -> Vector2:
	var best := Vector2(spawn)
	for j in stones.size():
		if j != k and _flat(stones[j]).distance_to(_flat(stones[k])) < best.distance_to(_flat(stones[k])):
			best = _flat(stones[j])
	return best


## Entrée dans le cercle, du côté d'où l'on vient, sur la terre si possible ;
## d'où l'on vient, si l'on y est déjà.
static func entry_of(ground: Seeker.Ground, zone: Vector2, origin: Vector2) -> Vector2:
	if origin.distance_to(zone) < WS.WAYSTONE_HINT_RADIUS:
		return origin
	var out := (origin - zone).normalized() * WS.WAYSTONE_HINT_RADIUS
	for turn in 9:
		var a := ceili(turn / 2.0) * 0.35 * (1.0 if turn % 2 == 1 else -1.0)
		var p := (zone + out.rotated(a)).clampf(8.0, WS.WORLD_SIZE - 8.0)
		if not ground.is_sea(p):
			return p
	return zone


## Une recherche de la pierre k : la même pour toutes les sortes de marcheurs
## (même départ, même cercle).
static func search(ground: Seeker.Ground, stones: Array[Vector3i], list: Array[Dictionary], all: Array[Dictionary],
		k: int, spawn: Vector2i, world_seed: int, kind_name: String, dawn: bool, walker: int) -> Dictionary:
	var kind: Dictionary = Seeker.KINDS[kind_name]
	var origin := origin_of(stones, k, spawn)
	var start: Vector3i = stones[k] if list.is_empty() else VeinSites.lead(list, Vector2i(origin))["pos"]
	var zone := WaystoneSites.hint_center(world_seed, _key(k), start)
	var s := WorldFeatures.hash2(world_seed, k * 1000 + walker, 77)
	# L'aube vient n'importe quand dans la journée, jamais avant VEIN_DAWN_MIN_AGE.
	var dawn_at := INF
	if dawn:
		dawn_at = WS.DAY_LENGTH * (s % 1000) / 1000.0
		if dawn_at < WS.VEIN_DAWN_MIN_AGE * WS.DAY_LENGTH:
			dawn_at += WS.DAY_LENGTH
	var eyes := Seeker.Eyes.new(ground, all, stones, kind, s)
	return Seeker.seek(eyes, kind, entry_of(ground, zone, origin), zone, WS.WAYSTONE_HINT_RADIUS, s, dawn_at,
		WaystoneSites.hint_center(world_seed, _key(k) + ".aube", stones[k]), _flat(stones[k])) \
		.merged({"zone": zone, "dawn": dawn_at})


static func _search_report(out: Dictionary, ground: Seeker.Ground, stones: Array[Vector3i], veins: Array,
		all: Array[Dictionary], k: int, spawn: Vector2i, world_seed: int, walkers: int) -> void:
	for run in RUNS.size():
		for w in (1 if RUNS[run][0] == "ligne droite" else walkers):
			var r := search(ground, stones, veins[k], all, k, spawn, world_seed, RUNS[run][0], RUNS[run][1], w)
			var own := 0
			for id: int in r["reads"]:
				own += int(veins[k].has(all[id]))
			var cause := ""
			if r["stone"] < 0 or r["t"] > LONG_SEARCH:
				cause = _cause(r, veins[k], all, own)
			# [sorte, pierre, marcheur, temps, trouvée (1 la bonne, 2 une autre), premier rocher vu, plus long sans
			# indice, rochers lus, dont ceux de ce filon, retours, abandons, nage, cause]
			out["runs"].append([run, k, w, r["t"], 0 if r["stone"] < 0 else 1 if r["stone"] == k else 2, r["first"],
				r["gap"], r["reads"].size(), own, r["lost"], r["dropped"], r["swim"], cause])


## Pourquoi une recherche a été longue, vu de l'outil (qui connaît la vérité).
static func _cause(r: Dictionary, list: Array[Dictionary], all: Array[Dictionary], own: int) -> String:
	if r["reads"].is_empty():
		return "aucun rocher lu"
	if own == 0:
		return "parti sur un autre filon"
	if r["swim"] > 120.0:
		return "beaucoup de nage"
	var best := 99
	var last: Dictionary = {}
	for id: int in r["reads"]:
		if list.has(all[id]) and all[id]["rank"] < best:
			best = all[id]["rank"]
			last = all[id]
	if best == 0:
		return "premier rocher lu, pierre pas vue"
	for q in list:
		if q["branch"] == last["branch"] and q["rank"] == best - 1:
			return "rocher suivant pas vu"
	return "trou dans le rameau (rocher sans place)"


# --- Bilan -----------------------------------------------------------------------------

static func _q(values: Array, part: float) -> float:
	if values.is_empty():
		return NAN
	var v := values.duplicate()
	v.sort()
	return v[mini(v.size() - 1, int(part * v.size()))]


static func _gather(worlds: Array, field: String) -> Array:
	var out: Array = []
	for w: Dictionary in worlds:
		out.append_array(w[field])
	return out


static func _sum(worlds: Array, field: String) -> int:
	var n := 0
	for w: Dictionary in worlds:
		n += int(w[field])
	return n


static func _spread_text(v: Array, unit := "") -> String:
	return "min %.1f ; p10 %.1f ; médiane %.1f ; p90 %.1f ; max %.1f%s (%d)" % [_q(v, 0.0), _q(v, 0.1), _q(v, 0.5),
		_q(v, 0.9), _q(v, 1.0), unit, v.size()]


func _print_report(worlds: Array) -> void:
	var stones := _sum(worlds, "stones")
	var rocks := _sum(worlds, "rocks")
	var counts := {}
	var few := 0
	for n in _gather(worlds, "count"):
		counts[int(n)] = counts.get(int(n), 0) + 1
	for n in _gather(worlds, "usable"):
		few += int(int(n) == 0)
	counts.sort()
	print("%d mondes, %d pierres, %d rochers (%.0f par monde)" % [worlds.size(), stones, rocks, float(rocks) / worlds.size()])
	print("  rochers par pierre : %s" % counts)
	print("  longueur d'un filon, tous rameaux (blocs) : " + _spread_text(_gather(worlds, "length")))
	print("  écart d'un rocher au suivant : " + _spread_text(_gather(worlds, "gap")))
	print("  suivant visible sans bouger (40 blocs, rien devant) : %.0f %%"
		% (100.0 - 100.0 * _sum(worlds, "hidden") / maxi(1, _sum(worlds, "steps"))))
	print("  sens de la veine contre direction de la pierre (degrés) : " + _spread_text(_gather(worlds, "sense")))
	print("  rocher d'un autre filon le plus proche : " + _spread_text(_gather(worlds, "alone")))
	print("  pente à 2 blocs : " + _spread_text(_gather(worlds, "slope")))
	print("  rochers de grève par monde : %.1f ; pierre déjà dans le cercle du début : %d sur %d ; début troué : %d"
		% [float(_sum(worlds, "shore")) / worlds.size(), _sum(worlds, "circle"), stones, _sum(worlds, "holed")])
	var usable := 0
	for n in _gather(worlds, "usable"):
		usable += int(n)
	print("  rochers reliés à leur pierre à pied ou à la nage : %d sur %d ; filons sans aucun : %d"
		% [usable, rocks, few])
	var spawns: Array = []
	for w: Dictionary in worlds:
		spawns.append(w["spawn"])
	print("  plus proche rocher, de l'arrivée : " + _spread_text(spawns))
	print("    un rocher en vue de l'arrivée sans bouger (60 blocs) : %d mondes sur %d" % [_sum(worlds, "welcome"), worlds.size()])
	print("    des rivages : " + _spread_text(_gather(worlds, "coast")))
	print("    des rivages à %d blocs ou moins d'une pierre : %s" % [NEAR_COAST, _spread_text(_gather(worlds, "coast_near"))])
	print("    d'un chemin entre deux pierres voisines : %s ; chemins qui passent à 40 blocs ou moins d'un rocher : %d sur %d"
		% [_spread_text(_gather(worlds, "paths")), _sum(worlds, "crossed"), stones])
	print("  coût par pierre (ms) : " + _spread_text(_gather(worlds, "cost")))
	var square: Array = []
	var most := 0
	for w: Dictionary in worlds:
		square.append(w["square_us"])
		most = maxi(most, int(w["square_max"]))
	print("  coût par carré 16 × 16, liste entière (µs) : %s ; rochers par carré : %d au plus" % [_spread_text(square), most])
	var runs := _gather(worlds, "runs")
	if runs.is_empty():
		return
	print("  recherches, en minutes de jeu depuis le bord du cercle :")
	for i in RUNS.size():
		var mine := runs.filter(func(r: Array) -> bool: return int(r[0]) == i)
		var time: Array = []
		var first: Array = []
		var gap: Array = []
		var within := [0, 0, 0]
		var other := 0
		var unread := 0
		var lost := 0
		var causes := {}
		for r: Array in mine:
			time.append(float(r[3]) / 60.0)
			gap.append(float(r[6]) / 60.0)
			if r[5] >= 0.0:
				first.append(float(r[5]) / 60.0)
			if int(r[4]) > 0:
				within[0] += int(r[3] <= 300.0)
				within[1] += int(r[3] <= LONG_SEARCH)
				within[2] += 1
			other += int(int(r[4]) == 2)
			unread += int(int(r[7]) == 0)
			lost += int(r[9])
			if r[12] != "":
				causes[r[12]] = causes.get(r[12], 0) + 1
		var n := maxf(1.0, mine.size())
		print("  %s%s : trouvée en 5 min %.1f %%, 10 min %.1f %%, 30 min %.1f %% (une autre pierre : %.0f %%) ; temps médian %.1f, p90 %.1f, max %.1f"
			% [RUNS[i][0], " + aube" if RUNS[i][1] else "", 100.0 * within[0] / n, 100.0 * within[1] / n,
			100.0 * within[2] / n, 100.0 * other / n, _q(time, 0.5), _q(time, 0.9), _q(time, 1.0)])
		print("      premier rocher vu : médiane %.1f, p90 %.1f ; plus long temps sans indice : médiane %.1f, p90 %.1f, max %.1f ; sans avoir lu un rocher : %.0f %% ; retours au dernier rocher : %.1f"
			% [_q(first, 0.5), _q(first, 0.9), _q(gap, 0.5), _q(gap, 0.9), _q(gap, 1.0), 100.0 * unread / n, lost / n])
		if not causes.is_empty() and RUNS[i][0] != "hasard":
			print("      plus de 10 min : %s" % causes)
	print("  les plus longues recherches d'un lecteur sans l'aube :")
	var slow: Array = []
	for w: Dictionary in worlds:
		for r: Array in w["runs"]:
			if int(r[0]) == 0 and (r[3] > LONG_SEARCH or int(r[4]) == 0):
				slow.append([-r[3], w["seed"], int(r[1]), int(r[2]), r[12], "lus %d, dont %d du filon ; nage %d s"
					% [r[7], r[8], r[11]]])
	slow.sort()
	for r: Array in slow.slice(0, 14):
		print("      %.0f min : graine %s, pierre %d, marcheur %d : %s (%s)" % [-r[0] / 60.0, r[1], r[2], r[3], r[4], r[5]])


static func _problems(worlds: Array) -> Array[String]:
	var out: Array[String] = []
	for w: Dictionary in worlds:
		for k in w["count"].size():
			if int(w["count"][k]) < MIN_ROCKS or int(w["usable"][k]) == 0:
				out.append("graine %s, pierre %d : %d rocher(s), %d praticable(s)"
					% [w["seed"], k, w["count"][k], w["usable"][k]])
	var n := 0
	var ok := 0
	for r: Array in _gather(worlds, "runs"):
		if int(r[0]) == 0:
			n += 1
			ok += int(int(r[4]) > 0 and r[3] <= LONG_SEARCH)
	if n > 0 and float(ok) / n < MIN_FOUND:
		out.append("lecteurs qui trouvent en 10 minutes : %d sur %d" % [ok, n])
	return out


# --- Cartes ------------------------------------------------------------------------------

const VEIN_INK := Color("2b1d0a")
const VEIN_GOLD := Color("ffc93c")
const BRANCH_INK := Color(0.1, 0.05, 0.0, 0.55)
const PATH_FROM := Color("ffffff")
const PATH_TO := Color("e0218a")
const STONE_COLOR := Color("8ff5e4")
const ZONE_COLOR := Color("ffffff")


func _draw_maps(dir: String, world_seed: int, k: int, walker: int) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var shape := WorldShape.new(world_seed)
	var spawn := WaystoneSites.spawn_column(shape.find_spawn_point())
	var stones := stones_of(shape)
	var ground := Seeker.Ground.new(shape)
	var veins := VeinSites.all_rocks(shape, stones, spawn)
	var all: Array[Dictionary] = []
	for list: Array[Dictionary] in veins:
		all.append_array(list)
	if k < 0: # tout le monde, un pixel pour deux blocs
		var img := _relief(shape, Rect2i(0, 0, WS.WORLD_SIZE, WS.WORLD_SIZE), 0.5)
		_draw_veins(img, stones, veins, Vector2.ZERO, 0.5)
		_disc(img, Vector2(spawn) * 0.5, 6.0, Color.WHITE)
		_disc(img, Vector2(spawn) * 0.5, 4.0, Color("d62f2f"))
		var path := dir.path_join("monde_%d.png" % world_seed)
		img.save_png(path)
		print("carte : %s" % path)
		return
	var r := search(ground, stones, veins[k], all, k, spawn, world_seed, "lecteur", false, walker)
	var track: PackedVector2Array = r["path"]
	var box := Rect2(_flat(stones[k]), Vector2.ZERO).expand(r["zone"] - Vector2.ONE * 70.0).expand(r["zone"] + Vector2.ONE * 70.0)
	for q: Dictionary in veins[k]:
		box = box.expand(_flat(q["pos"]))
	for p in track:
		box = box.expand(p)
	box = box.grow(20.0)
	var scale := clampf(1400.0 / maxf(box.size.x, box.size.y), 1.0, 5.0)
	var area := Rect2i(box)
	var img := _relief(shape, area, scale)
	var from := Vector2(area.position)
	var c := (Vector2(r["zone"]) - from) * scale
	for i in 720:
		if i / 12 % 2 == 0:
			_disc(img, c + Vector2.from_angle(i * TAU / 720.0) * WS.WAYSTONE_HINT_RADIUS * scale, 1.6, ZONE_COLOR)
	for i in range(1, track.size()):
		_line(img, (track[i - 1] - from) * scale, (track[i] - from) * scale, 1.6,
			PATH_FROM.lerp(PATH_TO, float(i) / track.size()))
	_draw_veins(img, stones, veins, from, scale)
	_disc(img, (track[0] - from) * scale, 7.0, Color.BLACK)
	_disc(img, (track[0] - from) * scale, 5.0, Color("4be04b"))
	var path := dir.path_join("recherche_%d_pierre%d_m%d.png" % [world_seed, k, walker])
	img.save_png(path)
	print("carte : %s ; %.1f min, pierre %d, rochers lus %s, plus long temps sans indice %.1f min" % [path, r["t"] / 60.0,
		r["stone"], r["reads"].map(func(id: int) -> String: return "rang %d" % all[id]["rank"]), r["gap"] / 60.0])


static func _relief(shape: WorldShape, area: Rect2i, scale: float) -> Image:
	var w := int(area.size.x * scale)
	var h := int(area.size.y * scale)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var water: Color = Blocks.get_def(Blocks.WATER)["color"]
	water.a = 1.0
	var step := maxf(1.0, 1.0 / scale)
	var cols := int(area.size.x / step)
	var rows := int(area.size.y / step)
	var small := Image.create(cols, rows, false, Image.FORMAT_RGB8)
	for z in rows:
		var west := 0
		for x in cols:
			var col := shape.column(area.position.x + int(x * step), area.position.y + int(z * step))
			var c := water.darkened(clampf((WS.SEA_LEVEL - col.x) * 0.02, 0.0, 0.5))
			if col.x >= WS.SEA_LEVEL:
				c = MapView.land_color(col.y, col.z).lerp(Color(0.62, 0.64, 0.6), 0.25)
				if x > 0:
					c = c.lightened(minf((col.x - west) * 0.12, 0.4)) if col.x > west else c.darkened(minf((west - col.x) * 0.12, 0.4))
			small.set_pixel(x, z, c)
			west = col.x
	small.resize(w, h, Image.INTERPOLATE_NEAREST)
	img.blit_rect(small, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return img


## Rochers (gros bout vers la source, un à trois brins), pierres, et le tracé
## caché des rameaux, que le joueur ne voit jamais.
static func _draw_veins(img: Image, stones: Array[Vector3i], veins: Array, from: Vector2, scale: float) -> void:
	for k in stones.size():
		var s := (_flat(stones[k]) - from) * scale
		var last := {}
		for r: Dictionary in veins[k]:
			var at := (_flat(r["pos"]) - from) * scale
			var a: Vector2 = last.get(r["branch"], s)
			last[r["branch"]] = at
			var n := int(a.distance_to(at) / 6.0)
			for i in n:
				_disc(img, a.lerp(at, float(i) / n), 1.0, BRANCH_INK)
		for r: Dictionary in veins[k]:
			_rock(img, (_flat(r["pos"]) - from) * scale, VeinSites.heading_angle(r["heading"]), VeinSites.form(r["rank"]),
				clampf(scale * 3.2, 5.0, 13.0))
		var size := clampf(scale * 2.6, 5.0, 11.0)
		for y in range(-int(size), int(size) + 1):
			for x in range(-int(size), int(size) + 1):
				var d := (absf(x) + absf(y)) / size
				if d <= 1.0:
					_dot(img, s + Vector2(x, y), VEIN_INK if d > 0.65 else STONE_COLOR)


static func _rock(img: Image, at: Vector2, angle: float, shape: int, half: float) -> void:
	var ahead := Vector2.from_angle(angle)
	var across := ahead.orthogonal()
	for ink: bool in [true, false]:
		var more := 1.6 if ink else 0.0
		var color := VEIN_INK if ink else VEIN_GOLD
		var strands: Array = [0.0]
		if shape == VeinSites.Form.FORK:
			strands = [-0.55, 0.55]
		elif shape == VeinSites.Form.RICH:
			strands = [-0.75, 0.0, 0.75]
		for i in 25:
			var t := i / 24.0
			for side: float in strands:
				var p := at + ahead * half * (2.0 * t - 1.0) + across * side * half * (1.0 - minf(1.0, t * 1.6))
				_disc(img, p, lerpf(0.6, half * 0.36, t) + more, color)


static func _dot(img: Image, p: Vector2, c: Color) -> void:
	var x := roundi(p.x)
	var y := roundi(p.y)
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, c.a) if c.a < 1.0 else c)


static func _disc(img: Image, p: Vector2, r: float, c: Color) -> void:
	var n := ceili(r)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			if x * x + y * y <= r * r:
				_dot(img, p + Vector2(x, y), c)


static func _line(img: Image, a: Vector2, b: Vector2, r: float, c: Color) -> void:
	var n := maxi(1, int(a.distance_to(b)))
	for i in n + 1:
		_disc(img, a.lerp(b, float(i) / n), r, c)
