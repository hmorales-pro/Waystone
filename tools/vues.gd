extends SceneTree
## ESSAI : mêmes vues avec et sans relief à facettes (--relief=0).
## -- --out=DOSSIER [--relief=0] [--vues=sol,rive,...]
const SEED := 123456789
const NAME := "__vues"
var out := "/tmp"
var only := PackedStringArray()
var game: Node
var player: Player
var shape: WorldShape

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--vues="):
			only = a.trim_prefix("--vues=").split(",", false)
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var session: Node = root.get_node("Session")
	session.profile = NAME
	session._nickname = "Vues"
	_wipe(ProjectSettings.globalize_path("user://saves/" + NAME))
	session.start_solo(NAME, SEED)
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	game.server.animal_keeper.frozen = true
	while game.local_player == null:
		await process_frame
	player = game.local_player
	while player.waiting_for_terrain:
		await process_frame
	shape = game.world.shape
	game.hud.visible = false
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(false)
	player.set_physics_process(false)
	game.server.set_world_time(0.42)
	var s := player.global_position
	await shot("sol", s + Vector3(0, 1.6, 0), s + Vector3(-14, 0, -20))
	# Rive : la colonne de terre basse la plus proche avec de l'eau à 6 blocs.
	var r := _find(s, func(x: int, z: int) -> bool:
		return shape.surface_height(x, z) == WS.SEA_LEVEL + 1 and shape.surface_height(x + 8, z) < WS.SEA_LEVEL - 1)
	await shot("rive", _up(r.x - 6, r.y - 10, 3.0), _up(r.x + 8, r.y + 12, 0.0))
	await shot("rive_haut", _up(r.x - 20, r.y - 20, 22.0), _up(r.x + 14, r.y + 14, 0.0))
	# Colline : 10 blocs de dénivelé sur 16.
	var c := _find(s, func(x: int, z: int) -> bool:
		return shape.surface_height(x + 16, z) - shape.surface_height(x, z) >= 9 and shape.surface_height(x, z) > WS.SEA_LEVEL + 2)
	await shot("colline", _up(c.x - 9, c.y + 4, 2.2), _up(c.x + 16, c.y, -1.0))
	# Falaise : 5 blocs d'un coup.
	var f := _find(s, func(x: int, z: int) -> bool:
		return shape.surface_height(x + 1, z) - shape.surface_height(x, z) >= 4 and shape.surface_height(x, z) > WS.SEA_LEVEL)
	await shot("falaise", _up(f.x - 10, f.y + 7, 3.0), _up(f.x + 2, f.y, -2.0))
	# Construction à flanc de colline, trou, mottes et galerie.
	if wants("construit"):
		c = _find(s, func(x: int, z: int) -> bool:
			var d := shape.surface_height(x + 14, z) - shape.surface_height(x, z)
			if d < 4 or d > 8 or shape.surface_height(x, z) <= WS.SEA_LEVEL + 1:
				return false
			for k in 9: # pas d'arbre : plaine partout
				if shape.column(x - 10 + (k % 3) * 14, z - 12 + (k / 3) * 13).y != Biomes.PLAINS:
					return false
			return true)
		_build(c)
		await shot("construit", _up(c.x - 6, c.y + 10, 5.0), _up(c.x + 5, c.y, 0.5))
	game.free()
	_wipe(ProjectSettings.globalize_path("user://saves/" + NAME))
	quit()

func wants(n: String) -> bool:
	return only.is_empty() or only.has(n)

func _up(x: int, z: int, dy: float) -> Vector3:
	return Vector3(x + 0.5, maxf(shape.surface_height(x, z), WS.SEA_LEVEL) + dy, z + 0.5)

func _find(from: Vector3, ok: Callable) -> Vector2i:
	for d in range(4, 700, 3):
		for a in 48:
			var x := floori(from.x + cos(a * TAU / 48.0) * d)
			var z := floori(from.z + sin(a * TAU / 48.0) * d)
			if WorldShape.is_inside(x, z) and WorldShape.is_inside(x + 16, z) and ok.call(x, z):
				return Vector2i(x, z)
	push_error("introuvable")
	return Vector2i(floori(from.x), floori(from.z))

func _build(c: Vector2i) -> void:
	var w: World = game.world
	var ox := c.x + 4
	var oz := c.y - 6
	var fl := shape.surface_height(ox + 2, oz + 2)
	for x in 6:
		for z in 5:
			for y in range(-3, 5):
				var p := Vector3i(ox + x, fl + y, oz + z)
				var edge: bool = x == 0 or x == 5 or z == 0 or z == 4
				var id := Blocks.AIR
				if y < 0:
					if w.get_block(p) != Blocks.AIR:
						continue
					id = Blocks.STONE
				elif y == 0 or y == 4:
					id = Blocks.PLANKS
				elif edge and not (x == 0 and z == 2 and y < 3):
					id = Blocks.GLASS if y == 2 and (x + z) % 2 == 0 else Blocks.PLANKS
				w.apply_block_change(p, id)
	# Trou 3 x 3 x 2 dans la pente, une motte, une tour de terre, une galerie.
	for x in 3:
		for z in 3:
			var h := shape.surface_height(c.x + 1 + x, c.y + 2 + z)
			for y in 2:
				w.apply_block_change(Vector3i(c.x + 1 + x, h - 1 - y, c.y + 2 + z), Blocks.AIR)
	var h2 := shape.surface_height(c.x + 1, c.y - 1)
	w.apply_block_change(Vector3i(c.x + 1, h2, c.y - 1), Blocks.DIRT)
	for y in 3:
		w.apply_block_change(Vector3i(c.x - 1, shape.surface_height(c.x - 1, c.y + 1) + y, c.y + 1), Blocks.DIRT)
	var hg := shape.surface_height(c.x + 6, c.y + 2)
	for x in range(6, 14):
		for y in 2:
			w.apply_block_change(Vector3i(c.x + x, hg + y, c.y + 2), Blocks.AIR)

func shot(name: String, eye: Vector3, at: Vector3) -> void:
	if not wants(name):
		return
	player.global_position = eye - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	var d := at - eye
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	var n := 0
	while n < 40 or (n < 400 and not (game.world.is_area_meshed(AABB(at - Vector3(40, 12, 40), Vector3(80, 24, 80)))
			and (game.world.relief == null or game.world.relief.is_idle()))):
		await process_frame
		n += 1
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print(Time.get_ticks_msec() / 1000, " s VUE ", name, " ", eye, " après ", n, " images")

func _wipe(d: String) -> void:
	if not d.contains(NAME) or not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_wipe(d.path_join(s))
	DirAccess.remove_absolute(d)
