extends SceneTree
## Banc du radeau agrandissable (docs/plan_jalon11.md §5.2) : ce que coûtent de
## grands radeaux au serveur à chaque pas de physique, un bloc changé à bord
## (maillage et collisions) et la visée. Moins d'une minute.
##
##   godot --headless --path . -s tools/vehicle_bench.gd [-- --seed=123]
##
## Code de sortie 0 : dans les budgets.

const Shapes := preload("res://tests/vehicle_tests.gd")
const BENCH_WORLD := "__banc_radeaux"
const DELTA := 1.0 / 60.0
const RAFTS := 8
const SPEED := 10.0 # blocs/s : sous voile (étape a4)
const FRAMES := 3600 # une minute de jeu
const WARM_FRAMES := 240
## Chaque route est refaite, exactement la même, à plusieurs secondes d'écart, et
## chaque pas compte pour son passage le plus court : la machine fait autre chose en
## même temps, et l'allure du processeur change.
const PASSES := 4
## À combien de blocs de la tortue-île les radeaux partent, tout autour.
const RING := 30.0
## Budgets (ms).
const STEP_MAX_MS := 0.3
const COMB_STEP_MAX_MS := 0.5 # la pire des formes, un pont tout en dents
const BLOCK_MAX_MS := 4.0
const AIM_MAX_MS := 0.05

var _seed := 123


## `RAFTS` radeaux répartis sur toutes les eaux du monde, dont la moitié loin du
## départ, qui avancent et tournent à chaque pas. `ashore` : ils poussent sans
## cesse contre la rive la plus proche, ou contre la tortue-île (`turtle`).
class Route:
	var title := ""
	var cells := {} # vide : le radeau d'origine
	var ashore := false
	## La tortue-île est au milieu de ceux du départ, éveillée : ils poussent contre elle.
	var turtle := false
	var at_most := 0.0 # ms par pas
	var starts: Array[Vector3] = [] # places des radeaux, cherchées au premier passage
	var times := PackedFloat64Array() # durée de chaque pas (ms), au passage le plus court
	## Au dernier passage (tous pareils) : blocs parcourus, pas au large, colonnes lues.
	var gone := 0.0
	var open := 0
	var read := 0

	func _init(p_title: String, p_cells: Dictionary, p_ashore: bool, p_at_most: float) -> void:
		title = p_title
		cells = p_cells
		ashore = p_ashore
		at_most = p_at_most
		times.resize(FRAMES)
		times.fill(1e9)

	func with_turtle() -> Route:
		turtle = true
		return self

	func report() -> bool:
		var sorted := times.duplicate()
		sorted.sort()
		var mean := 0.0
		for ms in sorted:
			mean += ms / FRAMES
		var ok := mean <= at_most
		print("  %s : %.3f ms par pas en moyenne (au plus %.1f), 95e centile %.3f, pire %.2f ; %.1f blocs/s par radeau, au large %d %% du temps, %.1f colonnes lues par pas%s" % [
			title, mean, at_most, sorted[int(FRAMES * 0.95)], sorted[-1], gone / (FRAMES * DELTA) / RAFTS, open * 100 / (FRAMES * RAFTS),
			float(read) / FRAMES, "" if ok else " : DÉPASSÉ"])
		return ok


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
	_run.call_deferred()


func _run() -> void:
	_remove_world()
	var world := World.new()
	root.add_child(world)
	var server := GameServer.new()
	server.world = world
	root.add_child(server)
	server.set_physics_process(false)
	if server.start(BENCH_WORLD, _seed) != OK:
		printerr("Banc : le monde ne s'ouvre pas (%s)" % server.start_error)
		quit(1)
		return
	print("Banc des radeaux : seed %d, %d radeaux à %.0f blocs/s, %d images par essai" % [_seed, RAFTS, SPEED, FRAMES])
	print("  processeur : %s, Godot %s" % [OS.get_processor_name(), Engine.get_version_info()["string"]])
	var routes: Array[Route] = [
		Route.new("le radeau d'origine", {}, false, STEP_MAX_MS),
		Route.new("maisons au large", Shapes.house(), false, STEP_MAX_MS),
		Route.new("peignes au large", Shapes.comb(), false, COMB_STEP_MAX_MS),
		Route.new("maisons contre une rive", Shapes.house(), true, STEP_MAX_MS),
		Route.new("maisons contre la tortue-île", Shapes.house(), true, STEP_MAX_MS).with_turtle(),
	]
	for k in PASSES:
		for route in routes:
			_sail(server, route)
	var ok := true
	for route in routes:
		ok = route.report() and ok
	ok = _change_block() and ok
	ok = _aim() and ok
	print("Budgets du §5.2 : %s" % ("tenus" if ok else "DÉPASSÉS"))
	server.shutdown()
	server.free()
	world.free()
	_remove_world()
	quit(0 if ok else 1)


## Un passage de plus sur la route `route`.
func _sail(server: GameServer, route: Route) -> void:
	var vm := server.vehicles
	vm.rafts.clear()
	vm.waters = RaftWaters.new(server.world) # rien de déjà lu
	for i in RAFTS:
		var r := VehicleManager.RaftData.new()
		r.id = i + 1
		r.owner_key = "banc_%d" % i
		r.driver_peer = 100 + i
		r.max_speed = SPEED
		if not route.cells.is_empty():
			vm.set_structure(r, BlockStructure.from_blocks(route.cells))
		if route.starts.size() == i:
			route.starts.append(_around(vm, i) if route.turtle and i < 4 else _place(server, i, r.shape))
		r.position = route.starts[i]
		if route.turtle:
			r.yaw = -i * TAU / 4.0 # l'avant vers elle
		vm.rafts[r.id] = r
	route.gone = 0.0
	route.open = 0
	var read := vm.waters.columns_read
	var middle := route.starts[0] - Vector3(0, 0, RING)
	var way := TurtleWay.resting(Vector3(middle.x, WS.SEA_LEVEL, middle.z), 0.0, 0.0, 1.0)
	for f in WARM_FRAMES + FRAMES:
		if f == WARM_FRAMES:
			read = vm.waters.columns_read
		for id: int in vm.rafts:
			var r: VehicleManager.RaftData = vm.rafts[id]
			# De longues courbes ; échoué au large, il recule en tournant.
			var turn := signf(sin(f * DELTA * 0.5 + id))
			var back := not route.ashore and int(r.get_meta("back", 0)) > f
			if not route.ashore and r.speed == 0.0 and f > 60 and not back:
				r.set_meta("back", f + 120)
			vm.set_input(r.driver_peer, -1.0 if back else 1.0, turn, f)
		if route.turtle:
			var m := way.moment(f * DELTA)
			vm.island = {"moment": m, "soon": m.place}
		var from := {}
		for id: int in vm.rafts:
			from[id] = vm.rafts[id].position
		var t0 := Time.get_ticks_usec()
		vm.step(DELTA, f)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if f >= WARM_FRAMES:
			route.times[f - WARM_FRAMES] = minf(route.times[f - WARM_FRAMES], ms)
			for id: int in vm.rafts:
				route.gone += (from[id] as Vector3).distance_to(vm.rafts[id].position)
				route.open += int(vm.rafts[id].open_water == vm.waters.version)
	route.read = vm.waters.columns_read - read
	vm.island = {}


## Place du radeau `i` : quatre près du départ, quatre au bout du monde.
func _place(server: GameServer, i: int, shape: RaftShape) -> Vector3:
	var corners: Array[Vector2] = [Vector2(0.15, 0.15), Vector2(0.85, 0.15), Vector2(0.15, 0.85), Vector2(0.85, 0.85)]
	var near := server.spawn_point if i < 4 else Vector3(corners[i - 4].x, 0, corners[i - 4].y) * WS.WORLD_SIZE
	var vm := server.vehicles
	for ring in 80:
		for k in 8:
			var p := near + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8.0) * ring * 12.0
			p.y = Raft.float_height()
			if vm.can_float_at(p, 0.0, shape) and not vm._too_close_to_another(p, 0.0, shape, 0):
				return p
	return near


## Place du radeau `i`, un de chaque côté de la tortue-île, au large.
func _around(vm: VehicleManager, i: int) -> Vector3:
	return (Shapes.open_sea(vm, RING * 2.0) as Vector3) + Vector3(0, 0, RING).rotated(Vector3.UP, -i * TAU / 4.0)


## Un bloc posé à bord de la maison. Une image relit la forme et refait les
## collisions ; un thread calcule le dessin ; une image d'après l'envoie à la carte
## (MobileStructure) : chacune des deux doit tenir. Cinq places du bloc, chacune à son
## essai le plus court ; on garde la plus longue des cinq.
func _change_block() -> bool:
	const PLACES := 5
	const TRIES := 6
	const NEVER := 1e9
	var first := 0.0
	var parts := Vector3.ZERO
	var aside := 0.0
	var best: Array[Vector2] = [] # par place : la première image, l'envoi du dessin
	best.resize(PLACES)
	best.fill(Vector2(NEVER, NEVER))
	for i in PLACES * TRIES:
		var cells := Shapes.house()
		cells[Vector3i(4, 1, i % PLACES)] = Blocks.PLANKS
		var t0 := Time.get_ticks_usec()
		var b := BlockStructure.from_blocks(cells)
		RaftShape.of(cells)
		var ta := Time.get_ticks_usec()
		var shapes := b.build_collision_shapes(true)
		var drawing := b.drawing()
		var t1 := Time.get_ticks_usec()
		for cs in shapes:
			cs.free()
		var t2 := Time.get_ticks_usec()
		drawing.prepare()
		var t3 := Time.get_ticks_usec()
		drawing.mesh()
		var t4 := Time.get_ticks_usec()
		best[i % PLACES] = best[i % PLACES].min(Vector2(t1 - t0, t4 - t3) / 1000.0)
		if i == 0:
			first = (t1 - t0 + t4 - t3) / 1000.0
		parts += Vector3(ta - t0, t1 - ta, t4 - t3) / 1000.0 / (PLACES * TRIES)
		aside += (t3 - t2) / 1000.0 / (PLACES * TRIES)
	var most := Vector2.ZERO
	for ms in best:
		most = most.max(ms)
	var ok := maxf(most.x, most.y) <= BLOCK_MAX_MS
	print("  un bloc de plus à bord : %.2f ms (forme et collisions), puis %.2f ms sur une autre image (envoi du dessin), au plus %.1f chacune ; en moyenne forme %.2f, collisions %.2f, envoi %.2f, le tout premier essai %.1f en tout ; calcul du dessin, dans un thread : %.1f ms%s" % [
		most.x, most.y, BLOCK_MAX_MS, parts.x, parts.y, parts.z, first, aside, "" if ok else " : DÉPASSÉ"])
	return ok


## Le regard contre quatre maisons à portée.
func _aim() -> bool:
	const LOOKS := 2000
	var b := BlockStructure.from_blocks(Shapes.house())
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var looks: Array = []
	for i in LOOKS:
		looks.append([Vector3(rng.randf_range(-9, 12), rng.randf_range(1, 5), rng.randf_range(-10, 14)),
			Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 0.5), rng.randf_range(-1, 1)).normalized()])
	var hits := 0
	var t0 := Time.get_ticks_usec()
	for look: Array in looks:
		for i in 4:
			hits += int(not b.raycast(look[0], look[1], 6.0).is_empty())
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / LOOKS
	var ok := ms <= AIM_MAX_MS
	print("  viser avec quatre radeaux : %.4f ms (au plus %.2f), %d touchés sur %d%s" % [ms, AIM_MAX_MS, hits / 4, LOOKS, "" if ok else " : DÉPASSÉ"])
	return ok


func _remove_world() -> void:
	var dir := WorldSave.world_dir(BENCH_WORLD)
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		for file in DirAccess.get_files_at(dir.path_join(sub)):
			DirAccess.remove_absolute(dir.path_join(sub).path_join(file))
		DirAccess.remove_absolute(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)
