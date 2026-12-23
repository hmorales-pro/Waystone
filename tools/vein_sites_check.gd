extends SceneTree
## Preuve des filons (world/vein_sites.gd), sans affichage : sur beaucoup de
## mondes, les mesures des rochers, puis des parties entières jouées par des
## chercheurs aveugles (tools/vein_seeker.gd) : cinq cercles au départ, puis un
## par pierre rallumée, comme dans le jeu (Waystones.reveal_initial et
## neighbor_to_reveal). Chaque recherche commence où finit la précédente, au
## milieu des pierres et des filons déjà éveillés, et ne compte que si la bonne
## pierre est trouvée. À relancer si on touche aux constantes WS.VEIN_* ou au
## relief. Environ une minute par lot de 4 mondes :
##   godot --headless --path . -s tools/vein_sites_check.gd -- --depuis=0 --mondes=4 --sortie=/tmp/filons
##   … --depuis=4, puis --depuis=8 ; ensuite le bilan de tous les lots :
##   godot --headless --path . -s tools/vein_sites_check.gd -- --bilan=/tmp/filons
## Cartes (relief, filons, parcours d'un chercheur) :
##   … -- --cartes=/tmp/filons --graine=123 [--pierre=4] [--marcheur=1]
## --parties=n : parties par monde et par sorte de marcheur (2 par défaut).
## --sortes=lecteur,nuit : ces lignes du bilan seulement (nom complet, RUNS).
## --rapide : les mesures des rochers seulement (pour beaucoup de mondes).
## Code de sortie 1 si une limite est dépassée (_problems).

const Seeker := preload("res://tools/vein_seeker.gd")
const TESTS_PATH := "res://tests/run_tests.gd"
## Lignes du bilan : [marcheur, avec le coup de pouce de la carte].
const RUNS: Array = [["ligne droite", false], ["aujourd'hui", false], ["lecteur", true], ["lecteur", false],
	["éveillés vus de près", true], ["éveillés confondus", true], ["fatigué", true], ["nuit", true],
	["se trompe 1 fois sur 5", true], ["lit à l'envers", true], ["sans lire", true], ["longe le cercle", true],
	["longe le cercle", false], ["reste dans le cercle", true], ["reste dans le cercle", false], ["hasard", true]]
const LONG_SEARCH := 600.0
## Limites tenues par le bilan (code de sortie).
const MIN_ROCKS := 2
const MAX_LONG := 0.02 # part des lecteurs, aidés, qui cherchent plus de LONG_SEARCH
const LINE_REACH := 10.0 # « sur la ligne » : à tant de blocs du tracé caché
const NEAR_COAST := 256.0

var _args := {"depuis": "0", "mondes": "4", "parties": "2", "graine": "123", "pierre": "-1", "marcheur": "1"}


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
		var games := 0 if _args.has("rapide") else int(_args["parties"])
		var only: PackedStringArray = str(_args.get("sortes", "")).split(",", false)
		var t0 := Time.get_ticks_msec()
		var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
			out[i] = world_report(seeds[from + i], games, only), count)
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


## Un monde et ses filons.
class Realm:
	var world_seed := 0
	var shape: WorldShape
	var spawn_point := Vector3.ZERO
	var spawn := Vector2i.ZERO
	var plan: Array = []
	var stones: Array[Vector3i] = []
	var veins: Array = [] # pierre -> ses rochers
	var rocks: Array[Dictionary] = [] # tous les rochers
	var owner := PackedInt32Array() # rocher -> sa pierre
	var cost: Array = [] # ms par pierre
	var ground: Seeker.Ground

	func _init(p_seed: int) -> void:
		world_seed = p_seed
		shape = WorldShape.new(p_seed)
		spawn_point = shape.find_spawn_point()
		spawn = WaystoneSites.spawn_column(spawn_point)
		plan = WaystoneSites.plan(shape, spawn_point)
		for s: Dictionary in plan:
			stones.append(s["pos"])
		for k in stones.size():
			var t := Time.get_ticks_usec()
			var list := VeinSites.rocks(shape, stones, k, spawn)
			cost.append((Time.get_ticks_usec() - t) / 1000.0)
			veins.append(list)
			rocks.append_array(list)
			for r in list:
				owner.append(k)
		ground = Seeker.Ground.new(shape)


static func world_report(world_seed: int, games: int, only: PackedStringArray) -> Dictionary:
	var realm := Realm.new(world_seed)
	var out := {"seed": str(world_seed), "stones": realm.stones.size(), "rocks": realm.rocks.size(), "cost": realm.cost,
		"count": [], "branches": [], "length": [], "gap": [], "far_gap": [], "bend": [], "first": [], "straight": [], "sense": [],
		"alone": [], "shore": 0, "hidden": 0, "far_hidden": 0, "far_steps": 0, "steps": 0, "slope": [], "rough": 0,
		"usable": [], "circle": 0, "rough_lead": 0, "runs": []}
	out.merge(_square_cost(realm.rocks))
	for k in realm.stones.size():
		_vein_report(out, realm, k)
	out.merge(_start_distances(realm.shape, realm.stones, realm.rocks, realm.spawn))
	# Vu de l'arrivée sans bouger, en tournant sur soi.
	var ground := realm.ground
	var spawn := realm.spawn
	var eye := Vector3(spawn.x + 0.5, ground.height(spawn.x, spawn.y) + WS.PLAYER_EYE_HEIGHT, spawn.y + 0.5)
	out["welcome"] = int(realm.rocks.any(func(r: Dictionary) -> bool:
		var top := _top(ground, _flat(r["pos"]))
		return Vector2(top.x - eye.x, top.z - eye.z).length() <= 60.0 and ground.sees(eye, top)))
	for run in RUNS.size():
		if only.is_empty() or only.has(str(RUNS[run][0])):
			for walker in games:
				out["runs"].append_array(play(realm, run, walker))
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


static func _vein_report(out: Dictionary, realm: Realm, k: int) -> void:
	var ground := realm.ground
	var list: Array[Dictionary] = realm.veins[k]
	var stone := _flat(realm.stones[k])
	var length := 0.0
	var branches := {}
	out["count"].append(list.size())
	for r in list:
		var at := _flat(r["pos"])
		var before := stone
		var from: Dictionary = {}
		var last := true
		for q in list:
			if q["branch"] == r["branch"] and q["rank"] == r["rank"] - 1:
				before = _flat(q["pos"])
				from = q
			last = last and not (q["branch"] == r["branch"] and q["rank"] > r["rank"])
		branches[r["branch"]] = true
		var gap := at.distance_to(before)
		length += gap
		out["gap"].append(gap)
		out["steps"] += 1
		var hidden := gap > 40.0 or not ground.sees(Vector3(at.x, r["pos"].y + WS.PLAYER_EYE_HEIGHT, at.y), _top(ground, before))
		out["hidden"] += int(hidden)
		if not from.is_empty():
			var bend := rad_to_deg(absf(angle_difference(VeinSites.heading_angle(r["heading"]),
				VeinSites.heading_angle(from["heading"]))))
			if last:
				out["far_gap"].append(gap)
				out["bend"].append(bend)
				out["far_steps"] += 1
				out["far_hidden"] += int(hidden)
		if last:
			out["first"].append(at.distance_to(stone))
			# Qui lit parfaitement ce rocher, puis file droit : à combien de blocs passe-t-il de la pierre ?
			var ahead := Vector2.from_angle(VeinSites.heading_angle(r["heading"]))
			out["straight"].append(Geometry2D.get_closest_point_to_segment(stone, at, at + ahead * 400.0).distance_to(stone))
		out["sense"].append(rad_to_deg(absf(angle_difference(VeinSites.heading_angle(r["heading"]),
			(stone - at).angle()))))
		out["shore"] += int(r["shore"])
		out["rough"] += int(r["rough"])
		var alone := INF
		for i in realm.rocks.size():
			if realm.owner[i] != k:
				alone = minf(alone, at.distance_to(_flat(realm.rocks[i]["pos"])))
		out["alone"].append(alone)
		var slope := 0
		for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			slope = maxi(slope, absi(ground.height(r["pos"].x + d.x, r["pos"].z + d.y) - r["pos"].y))
		out["slope"].append(slope)
	out["length"].append(length)
	out["branches"].append(branches.size())
	out["usable"].append(_usable(ground, realm.stones[k], list))
	if not list.is_empty():
		var start := VeinSites.lead(list, realm.spawn)
		out["circle"] += int(lead_zone(realm, k, Vector2(realm.spawn)).distance_to(stone) < WS.WAYSTONE_HINT_RADIUS)
		out["rough_lead"] += int(start["rough"])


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

## Entrée dans le cercle, du côté d'où l'on vient, sur la terre si possible ;
## d'où l'on vient, si l'on y est déjà.
static func entry_of(ground: Seeker.Ground, zone: Vector2, origin: Vector2) -> Vector2:
	if origin.distance_to(zone) < WS.WAYSTONE_HINT_RADIUS:
		return origin
	var out := (origin - zone).normalized() * WS.WAYSTONE_HINT_RADIUS
	for turn in 9:
		var a := ceili(turn / 2.0) * 0.35 * (1.0 if turn % 2 == 1 else -1.0)
		var p := (zone + out.rotated(a)).clampf(8.0, WS.WORLD_SIZE - 8.0)
		if not ground.is_sea(p) and ground.is_open(p):
			return p
	return zone


## Centre du cercle du début du filon k, vu de `from`.
static func lead_zone(realm: Realm, k: int, from: Vector2) -> Vector2:
	var list: Array[Dictionary] = realm.veins[k]
	var start: Vector3i = realm.stones[k] if list.is_empty() else VeinSites.lead(list, Vector2i(from))["pos"]
	return WaystoneSites.hint_center(realm.world_seed, _key(k), start)


## Centre du cercle de la pierre k elle-même : l'aide d'aujourd'hui, et le coup
## de pouce.
static func stone_zone(realm: Realm, k: int) -> Vector2:
	return WaystoneSites.hint_center(realm.world_seed, _key(k) + ".pierre", realm.stones[k])


## Une recherche de la pierre k, depuis le bord du cercle `zone`, du côté de
## `from`. `lit` : pierres déjà rallumées (celles trouvées en chemin s'y
## ajoutent).
static func search(realm: Realm, k: int, zone: Vector2, from: Vector2, lit: Dictionary, kind_name: String, walker: int,
		help := true, rivals := PackedVector2Array()) -> Dictionary:
	var kind: Dictionary = Seeker.KINDS[kind_name]
	var s := WorldFeatures.hash2(realm.world_seed, k * 1000 + walker, 77)
	var eyes := Seeker.Eyes.new(realm.ground, realm.rocks, realm.owner, realm.stones, kind, s, lit)
	return Seeker.seek(eyes, kind, k, entry_of(realm.ground, zone, from), zone, WS.WAYSTONE_HINT_RADIUS, s,
		stone_zone(realm, k), help, Seeker.GIVE_UP, rivals).merged({"zone": zone})


## Une partie : les cercles du départ, puis celui que révèle chaque pierre
## rallumée ; on va toujours au plus proche. Une recherche abandonnée est
## comptée, et la pierre laissée. Une ligne par recherche : [ligne de RUNS,
## pierre, partie, rang dans la partie, temps, trouvée, premier rocher vu, plus
## long sans indice, rochers lus de ce filon, d'autres filons, retours, part
## des pas sur la ligne, coups de pouce, autres pierres en chemin, nage, cause,
## part du temps sans but en vue après la première lecture, secondes à en
## chercher une autre].
static func play(realm: Realm, run: int, walker: int) -> Array:
	var name: String = RUNS[run][0]
	var today: bool = Seeker.KINDS[name]["today"]
	var state := Waystones.new()
	var index := {}
	for i in realm.plan.size():
		var stone := Waystones.Stone.new()
		stone.key = realm.plan[i]["key"]
		stone.pos = realm.plan[i]["pos"]
		stone.biome = WaystoneSites.biome_key(realm.plan[i]["biome"])
		stone.region = realm.plan[i]["region"]
		state.stones[stone.key] = stone
		index[stone.key] = i
	var at := Vector2(realm.spawn)
	var circles := {} # pierre -> centre du cercle
	for key in state.reveal_initial(realm.spawn_point):
		circles[index[key]] = stone_zone(realm, index[key]) if today else lead_zone(realm, index[key], at)
	var lit := {}
	var rows: Array = []
	while not circles.is_empty():
		var k := -1
		for j: int in circles:
			if k < 0 or at.distance_to(circles[j]) < at.distance_to(circles[k]):
				k = j
		var rivals := PackedVector2Array()
		for j: int in circles:
			if j != k:
				rivals.append(circles[j])
		var r := search(realm, k, circles[k], at, lit, name, walker, RUNS[run][1], rivals)
		var own := 0
		for id: int in r["reads"]:
			own += int(realm.owner[id] == k)
		var cause := ""
		if not r["ok"] or r["t"] > LONG_SEARCH:
			cause = _cause(r, realm, k, own)
		rows.append([run, k, walker, rows.size(), r["t"], int(r["ok"]), r["first"], r["gap"], own, r["reads"].size() - own,
			r["lost"], on_line(realm, r, k), r["helped"], r["others"].size(), r["swim"], cause, r["blank"], r["away"]])
		if not r["ok"]:
			lit[k] = true # laissée : on n'y revient pas
			circles.erase(k)
			(state.stones[realm.plan[k]["key"]] as Waystones.Stone).found = true
			at = _flat(realm.stones[k])
			continue
		var found: Array = r["others"]
		found.append(k)
		for j: int in found:
			lit[j] = true
			circles.erase(j)
			var stone: Waystones.Stone = state.stones[realm.plan[j]["key"]]
			stone.found = true
			stone.lit = true
		for j: int in found:
			var key := state.neighbor_to_reveal(realm.plan[j]["key"])
			if key != "":
				(state.stones[key] as Waystones.Stone).revealed = true
				var from := _flat(realm.stones[j])
				circles[index[key]] = stone_zone(realm, index[key]) if today else lead_zone(realm, index[key], from)
		at = _flat(realm.stones[k])
	return rows


## Part des pas, après la première lecture d'un rocher de ce filon, à LINE_REACH
## blocs ou moins de la ligne brisée qui va de ce rocher à la pierre (-1 : aucun lu).
static func on_line(realm: Realm, r: Dictionary, k: int) -> float:
	var first: Dictionary = {}
	for id: int in r["reads"]:
		if realm.owner[id] == k:
			first = realm.rocks[id]
			break
	if first.is_empty():
		return -1.0
	var line := PackedVector2Array([_flat(realm.stones[k])])
	for q: Dictionary in realm.veins[k]:
		if q["branch"] == first["branch"] and q["rank"] <= first["rank"]:
			line.append(_flat(q["pos"]))
	var path: PackedVector2Array = r["path"]
	var steps := 0
	var on := 0
	for p in path:
		if steps == 0 and p.distance_to(line[line.size() - 1]) > 4.5:
			continue
		steps += 1
		for i in range(1, line.size()):
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i])) <= LINE_REACH:
				on += 1
				break
	return float(on) / maxi(1, steps)


## Pourquoi une recherche a été longue, vu de l'outil (qui connaît la vérité).
static func _cause(r: Dictionary, realm: Realm, k: int, own: int) -> String:
	if own == 0:
		return "aucun rocher de ce filon lu"
	if r["swim"] > 120.0:
		return "beaucoup de nage"
	var best := 99
	for id: int in r["reads"]:
		if realm.owner[id] == k:
			best = mini(best, realm.rocks[id]["rank"])
	return "premier rocher lu, pierre pas vue" if best == 0 else "rocher suivant pas vu"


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
	var few := 0
	var usable := 0
	for n in _gather(worlds, "usable"):
		few += int(int(n) == 0)
		usable += int(n)
	print("%d mondes, %d pierres, %d rochers (%.0f par monde)" % [worlds.size(), stones, rocks, float(rocks) / worlds.size()])
	print("  rochers par pierre : %s ; rameaux par pierre : %s" % [_counts(worlds, "count"), _counts(worlds, "branches")])
	print("  longueur d'un filon, tous rameaux (blocs) : " + _spread_text(_gather(worlds, "length")))
	print("  bout de rameau, distance à la pierre : " + _spread_text(_gather(worlds, "first")))
	var straight := _gather(worlds, "straight")
	print("    filer droit après l'avoir lu passe à 20 blocs de la pierre : %.0f %% ; à 45 : %.0f %%" % [
		100.0 * straight.filter(func(d: float) -> bool: return d <= 20.0).size() / maxf(1.0, straight.size()),
		100.0 * straight.filter(func(d: float) -> bool: return d <= 45.0).size() / maxf(1.0, straight.size())])
	print("  écart d'un rocher au suivant : " + _spread_text(_gather(worlds, "gap")))
	print("    au bout du rameau : %s ; coude (degrés) : %s" % [_spread_text(_gather(worlds, "far_gap")),
		_spread_text(_gather(worlds, "bend"))])
	print("  suivant visible sans bouger (40 blocs, rien devant) : %.0f %% ; depuis un bout de rameau : %.0f %%"
		% [100.0 - 100.0 * _sum(worlds, "hidden") / maxi(1, _sum(worlds, "steps")),
		100.0 - 100.0 * _sum(worlds, "far_hidden") / maxi(1, _sum(worlds, "far_steps"))])
	print("  sens de la veine contre direction de la pierre (degrés) : " + _spread_text(_gather(worlds, "sense")))
	print("  rocher d'un autre filon le plus proche : " + _spread_text(_gather(worlds, "alone")))
	print("  pente à 2 blocs : %s ; rochers rudes : %d ; débuts rudes : %d" % [_counts(worlds, "slope"),
		_sum(worlds, "rough"), _sum(worlds, "rough_lead")])
	print("  rochers de grève par monde : %.1f ; pierre déjà dans le cercle du début : %d sur %d"
		% [float(_sum(worlds, "shore")) / worlds.size(), _sum(worlds, "circle"), stones])
	print("  rochers reliés à leur pierre à pied ou à la nage : %d sur %d ; filons sans aucun : %d" % [usable, rocks, few])
	var spawns: Array = []
	for w: Dictionary in worlds:
		spawns.append(w["spawn"])
	print("  plus proche rocher, de l'arrivée : " + _spread_text(spawns))
	print("    un rocher en vue de l'arrivée sans bouger (60 blocs) : %d mondes sur %d" % [_sum(worlds, "welcome"), worlds.size()])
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
	print("  recherches, en minutes de jeu depuis le bord du cercle (la bonne pierre seulement) :")
	for i in RUNS.size():
		_print_run(runs, i)
	print("  les plus longues recherches d'un lecteur aidé :")
	var slow: Array = []
	for w: Dictionary in worlds:
		for r: Array in w["runs"]:
			if RUNS[int(r[0])][0] == "lecteur" and RUNS[int(r[0])][1] and r[4] > LONG_SEARCH:
				var how := "lus %d + %d ; nage %d s ; pour une autre %d s ; %d coup(s) de pouce" % [r[8], r[9], r[14], r[17], r[12]]
				slow.append([-r[4], w["seed"], int(r[1]), int(r[2]), r[15], how])
	slow.sort()
	for r: Array in slow.slice(0, 14):
		print("      %.0f min : graine %s, pierre %d, partie %d : %s (%s)" % [-r[0] / 60.0, r[1], r[2], r[3], r[4], r[5]])


static func _counts(worlds: Array, field: String) -> Dictionary:
	var out := {}
	for n in _gather(worlds, field):
		out[int(n)] = out.get(int(n), 0) + 1
	out.sort()
	return out


func _print_run(runs: Array, i: int) -> void:
	var mine := runs.filter(func(r: Array) -> bool: return int(r[0]) == i)
	if mine.is_empty():
		return
	var time: Array = []
	var gap: Array = []
	var line: Array = []
	var blank: Array = []
	var first: Array = [] # première recherche de chaque partie
	var after: Array = [] # à partir de la sixième : des voisines sont rallumées
	var long := 0
	var late := 0
	var left := 0
	var helped := 0
	var twice := 0
	var unread := 0
	var others := 0
	var lost := 0
	var causes := {}
	for r: Array in mine:
		time.append(r[4] / 60.0)
		gap.append(r[7] / 60.0)
		if r[11] >= 0.0:
			line.append(100.0 * r[11])
			blank.append(100.0 * r[16])
		if int(r[3]) == 0:
			first.append(r[4] / 60.0)
		if int(r[3]) >= 5:
			after.append(r[4] / 60.0)
			late += int(r[4] > LONG_SEARCH)
		long += int(r[4] > LONG_SEARCH)
		left += int(int(r[5]) == 0)
		helped += int(int(r[12]) > 0)
		twice += int(int(r[12]) > 1)
		unread += int(int(r[8]) + int(r[9]) == 0)
		others += int(int(r[13]) > 0)
		lost += int(r[10])
		if r[15] != "":
			causes[r[15]] = causes.get(r[15], 0) + 1
	var n := float(mine.size())
	print("  %s%s (%d) : médiane %.2f ; 9 sur 10 %.1f ; max %.1f ; plus de 10 min %.1f %% ; abandons %d"
		% [RUNS[i][0], "" if RUNS[i][1] else ", sans coup de pouce", mine.size(), _q(time, 0.5), _q(time, 0.9), _q(time, 1.0),
		100.0 * long / n, left])
	print("      première de la partie : %.1f / %.1f ; dès la sixième : %.1f / %.1f, plus de 10 min %.1f %%"
		% [_q(first, 0.5), _q(first, 0.9), _q(after, 0.5), _q(after, 0.9), 100.0 * late / maxf(1.0, after.size())])
	print("      sans indice : %.1f / %.1f ; pas sur la ligne : %.0f %% en médiane, %.0f à %.0f pour 8 sur 10"
		% [_q(gap, 0.5), _q(gap, 0.9), _q(line, 0.5), _q(line, 0.1), _q(line, 0.9)])
	print("      temps sans but en vue : %.0f %%, %.0f à %.0f ; sans rien lire %.0f %% ; retours %.1f"
		% [_q(blank, 0.5), _q(blank, 0.1), _q(blank, 0.9), 100.0 * unread / n, lost / n])
	print("      aidés %.1f %%, deux fois %.1f %% ; autre pierre en chemin %.0f %%"
		% [100.0 * helped / n, 100.0 * twice / n, 100.0 * others / n])
	if not causes.is_empty() and not RUNS[i][0] in ["hasard", "reste dans le cercle", "longe le cercle"]:
		print("      plus de 10 min : %s" % causes)


static func _problems(worlds: Array) -> Array[String]:
	var out: Array[String] = []
	for w: Dictionary in worlds:
		for k in w["count"].size():
			if int(w["count"][k]) < MIN_ROCKS or int(w["usable"][k]) == 0:
				out.append("graine %s, pierre %d : %d rocher(s), %d praticable(s)"
					% [w["seed"], k, w["count"][k], w["usable"][k]])
	for name: String in ["lecteur", "éveillés vus de près"]:
		var n := 0
		var long := 0
		for r: Array in _gather(worlds, "runs"):
			if RUNS[int(r[0])][0] == name and RUNS[int(r[0])][1]:
				n += 1
				long += int(r[4] > LONG_SEARCH)
		if n > 0 and float(long) / n > MAX_LONG:
			out.append("%s : %d recherches sur %d de plus de 10 minutes" % [name, long, n])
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
	var realm := Realm.new(world_seed)
	var shape := realm.shape
	var spawn := realm.spawn
	var stones := realm.stones
	var veins := realm.veins
	if k < 0: # tout le monde, un pixel pour deux blocs
		var img := _relief(shape, Rect2i(0, 0, WS.WORLD_SIZE, WS.WORLD_SIZE), 0.5)
		_draw_veins(img, stones, veins, Vector2.ZERO, 0.5)
		_disc(img, Vector2(spawn) * 0.5, 6.0, Color.WHITE)
		_disc(img, Vector2(spawn) * 0.5, 4.0, Color("d62f2f"))
		var path := dir.path_join("monde_%d.png" % world_seed)
		img.save_png(path)
		print("carte : %s" % path)
		return
	var from_stone := Vector2(spawn) # d'où l'on vient : l'arrivée, ou la pierre voisine
	for s in stones:
		if s != stones[k] and _flat(s).distance_to(_flat(stones[k])) < from_stone.distance_to(_flat(stones[k])):
			from_stone = _flat(s)
	var lit := {}
	for j in stones.size():
		if _flat(stones[j]) == from_stone:
			lit[j] = true
	var r := search(realm, k, lead_zone(realm, k, from_stone), from_stone, lit, str(_args.get("sorte", "lecteur")), walker)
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
	print("carte : %s ; %.1f min, trouvée %s, rochers lus %s, sur la ligne %.0f %%, plus long temps sans indice %.1f min"
		% [path, r["t"] / 60.0, r["ok"], r["reads"].map(func(id: int) -> String:
			return "rang %d%s" % [realm.rocks[id]["rank"], "" if realm.owner[id] == k else " (autre filon)"]),
		100.0 * on_line(realm, r, k), r["gap"] / 60.0])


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


## Rochers (les brins se rejoignent du côté de la source), pierres, et le tracé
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
				clampf(scale * 3.4, 5.0, 15.0))
		var size := clampf(scale * 2.6, 5.0, 11.0)
		for y in range(-int(size), int(size) + 1):
			for x in range(-int(size), int(size) + 1):
				var d := (absf(x) + absf(y)) / size
				if d <= 1.0:
					_dot(img, s + Vector2(x, y), VEIN_INK if d > 0.65 else STONE_COLOR)


## Le trait de la carte : la veine du rocher (VeinMarks), cernée de sombre.
static func _rock(img: Image, at: Vector2, angle: float, form: int, half: float) -> void:
	var ahead := Vector2.from_angle(angle)
	var across := ahead.orthogonal()
	for ink: bool in [true, false]:
		for line in VeinMarks.strands(form):
			for i in range(1, line.size()):
				for j in 9:
					var q := line[i - 1].lerp(line[i], j / 8.0)
					var p := at + (ahead * q.x + across * q.y * 0.8) * half
					_disc(img, p, maxf(q.z * half * 1.25, 0.7) + (1.5 if ink else 0.0), VEIN_INK if ink else VEIN_GOLD)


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
