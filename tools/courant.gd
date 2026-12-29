extends SceneTree
## Où le courant emmène un radeau à la dérive (Current, VehicleManager._drift), sur
## plusieurs seeds : distance faite, rives approchées, ancres tombées d'elles-mêmes.
##   godot --headless --path . -s tools/courant.gd -- --out=DOSSIER [--seeds=3] [--minutes=20]
##     [--depuis=0] (la première seed) [--sur=simple|maison]
## Une image par seed : le pays, et le chemin de chaque radeau (point : départ). Échoué : posé
## dans une rive, ou sans plus aucune direction où repartir à la barre ; code 1 s'il y en a un.

const Shapes := preload("res://tests/vehicle_tests.gd")
const NOM := "__courant"
const RAFTS := 40
const DT := 0.1
const MAP := 2 # blocs par pixel

var _out := "/tmp"
var _seeds := 3
var _minutes := 20.0
var _first := 0
var _only := ""
var _stuck := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--seeds="):
			_seeds = int(arg.trim_prefix("--seeds="))
		elif arg.begins_with("--minutes="):
			_minutes = float(arg.trim_prefix("--minutes="))
		elif arg.begins_with("--depuis="):
			_first = int(arg.trim_prefix("--depuis="))
		elif arg.begins_with("--sur="):
			_only = arg.trim_prefix("--sur=")
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	for k in range(_first, _first + _seeds):
		for house: bool in [false, true]:
			if _only == "" or house == (_only == "maison"):
				_one([123, 183137, 7, 99, 2024][k], house)
	print("%d échoué(s)" % _stuck)
	quit(int(_stuck > 0))


## Vrai si `r` ne peut plus repartir : dans la rive, ou aucun cap où avancer d'un bloc.
func _is_stuck(vm: VehicleManager, r: VehicleManager.RaftData) -> bool:
	if not vm.waters.fits(r.shape, r.position, r.yaw, false):
		return true
	for i in 16:
		if vm._can_move(r, r.position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0), r.yaw):
			return false
	return true


func _one(world_seed: int, house: bool) -> void:
	var world := World.new()
	root.add_child(world)
	var server := GameServer.new()
	server.world = world
	root.add_child(server)
	server.set_physics_process(false)
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM)) # sinon il rouvrirait le monde d'avant
	if server.start(NOM, world_seed) != OK:
		print("ne s'ouvre pas")
		return
	var vm := server.vehicles
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var shape := world.shape
	var n := 0
	var tries := 0
	while n < RAFTS and tries < 40000:
		tries += 1
		var p := Vector3(rng.randf_range(60, WS.WORLD_SIZE - 60), Raft.float_height(), rng.randf_range(60, WS.WORLD_SIZE - 60))
		if shape.surface_height(int(p.x), int(p.z)) >= WS.SEA_LEVEL:
			continue
		# Une moitié tout près d'une côte, l'autre n'importe où.
		if n % 2 == 0 and _shore(shape, p, 14.0) > 14.0:
			continue
		var r := VehicleManager.RaftData.new()
		if house:
			vm.set_structure(r, BlockStructure.from_blocks(Shapes.house()))
		if not vm.waters.fits(r.shape, p, 0.0, true):
			continue
		n += 1
		r.id = n
		r.owner_key = "c%d" % n
		r.position = p
		r.yaw = 0.0
		r.anchored = false
		vm.rafts[n] = r
		vm.aboard[n] = true
	var img := _map(shape)
	var from := {}
	var gone := {}
	var near := {}
	var ended := {}
	for id: int in vm.rafts:
		from[id] = vm.rafts[id].position
		gone[id] = 0.0
		near[id] = INF
		_dot(img, vm.rafts[id].position, Color.RED, 2)
	var spent := 0
	var sent := 0 # octets des états de radeaux, à l'ancre puis à la dérive
	var steps := int(_minutes * 60.0 / DT)
	var moving := 0
	for s in steps:
		vm.world_time = 0.3 + s * DT / WS.DAY_LENGTH
		var was := {}
		for id: int in vm.rafts:
			was[id] = vm.rafts[id].position
		var t0 := Time.get_ticks_usec()
		vm.step(DT, s * 100)
		spent += Time.get_ticks_usec() - t0
		for m: Array in vm.moored:
			ended[m[0]] = s * DT
		vm.moored.clear()
		var states := vm.states_to_send(s * 100)
		if not states.is_empty() and s < 600:
			sent += var_to_bytes(states).size()
		for id: int in vm.rafts:
			var r: VehicleManager.RaftData = vm.rafts[id]
			moving += int(not r.anchored)
			gone[id] += (r.position - was[id]).length()
			if s % 20 == 0:
				_dot(img, r.position, Color(1.0, 0.85, 0.2), 0)
				if s % 100 == 0:
					near[id] = minf(near[id], _shore(shape, r.position, 24.0))
	var edge := INF # au plus près du bord du monde, à la fin
	for id: int in vm.rafts:
		var q: Vector3 = vm.rafts[id].position
		edge = minf(edge, minf(minf(q.x, q.z), minf(WS.WORLD_SIZE - q.x, WS.WORLD_SIZE - q.z)))
	var far := 0.0
	var total := 0.0
	var soon := 0
	var stuck := 0
	for id: int in vm.rafts:
		stuck += int(_is_stuck(vm, vm.rafts[id]))
		far += from[id].distance_to(vm.rafts[id].position) / n
		total += gone[id] / n
		_dot(img, vm.rafts[id].position, Color.WHITE if not ended.has(id) else Color.MAGENTA, 2)
		soon += int(ended.has(id) and ended[id] < 60.0)
	print("SEED %d %s : %d radeaux, %.0f min ; %.0f blocs faits, %.0f du départ en moyenne ; %d échoués ; %d ancres tombées d'elles-mêmes (%d dans la première minute) ; plus près d'une rive : %.1f blocs, du bord du monde à la fin : %.0f ; %.1f µs par radeau et par pas ; %d octets/s et par radeau dans la première minute" % [
		world_seed, "maison" if house else "simple", n, _minutes, total, far, stuck, ended.size(), soon, near.values().min(), edge, float(spent) / maxi(moving, 1), sent / 60 / n])
	_stuck += stuck
	img.save_png(_out.path_join("courant_%d_%s.png" % [world_seed, "maison" if house else "simple"]))
	server.shutdown()
	server.free()
	world.free()
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))


func _vider(d: String) -> void:
	if not d.contains(NOM) or not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_vider(d.path_join(s))
	DirAccess.remove_absolute(d)


## Distance du centre à la première terre (blocs), au plus `most`.
func _shore(shape: WorldShape, p: Vector3, most: float) -> float:
	for d in range(1, int(most) + 1):
		for i in 16:
			var q := p + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0) * d
			if shape.surface_height(int(q.x), int(q.z)) >= WS.SEA_LEVEL:
				return d
	return most + 1.0


func _map(shape: WorldShape) -> Image:
	var side := WS.WORLD_SIZE / MAP
	var img := Image.create_empty(side, side, false, Image.FORMAT_RGB8)
	for y in side:
		for x in side:
			var h := shape.surface_height(x * MAP, y * MAP)
			img.set_pixel(x, y, Color(0.55, 0.62, 0.40).darkened(clampf((h - 64) / 120.0, 0.0, 0.5)) if h >= WS.SEA_LEVEL
				else Color(0.25, 0.55, 0.65).darkened(clampf((64 - h) / 60.0, 0.0, 0.6)))
	return img


func _dot(img: Image, p: Vector3, c: Color, r: int) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var q := Vector2i(int(p.x / MAP) + x, int(p.z / MAP) + y)
			if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
				img.set_pixelv(q, c)
