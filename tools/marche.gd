extends SceneTree
## Marche tout droit, en courant, sans sauter, dans 16 directions du départ, et
## dit ce qui arrête le Passeur ; puis vise, creuse, pose, mesure le délai avant
## que le sol change, descend dans un puits et suit une galerie.
##   godot --headless --path . -s tools/marche.gd [-- --relief=0]
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var session: Node = root.get_node("Session")
	session.profile = "__marche"
	_rm("user://saves/__marche")
	session.start_solo("__marche", 123456789)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	game.server.animal_keeper.frozen = true
	while game.local_player == null:
		await process_frame
	var p: Player = game.local_player
	while p.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	var rv: ReliefView = game.relief_view
	for i in 120:
		await physics_frame
	var start := p.global_position
	var total := 0.0
	var air := 0
	var frames := 0
	var gaps := 0.0
	var dists := []
	var climbs := []
	for d in 16:
		p.teleport(start + Vector3(0, 0.3, 0))
		p.rotation.y = d * TAU / 16.0
		while p.waiting_for_terrain or game.hud.veil.up:
			await process_frame
		for i in 30:
			await physics_frame
		var a := p.global_position
		Input.action_press("move_forward")
		Input.action_press("sprint")
		var top := a.y
		var arret := ""
		var prec := a
		for i in 480: # 8 s
			await physics_frame
			if not p.is_on_floor() and not p.in_water: # dans l'eau, il flotte
				air += 1
			frames += 1
			top = maxf(top, p.global_position.y)
			if i % 30 == 29:
				if arret == "" and Vector2(p.global_position.x - prec.x, p.global_position.z - prec.z).length() < 0.8:
					arret = _obstacle(game, p, i)
				prec = p.global_position
			if rv != null and i % 20 == 0 and not p.in_water:
				gaps = maxf(gaps, absf(p.global_position.y - ReliefMesh.surface_y(game.world.shape, p.global_position.x, p.global_position.z)))
		Input.action_release("move_forward")
		Input.action_release("sprint")
		var l := Vector2(p.global_position.x - a.x, p.global_position.z - a.z).length()
		dists.append(snappedf(l, 0.1))
		climbs.append(snappedf(p.global_position.y - a.y, 0.1))
		total += l
		print("DIRECTION %d : %.1f blocs, dénivelé %.1f%s" % [d, l, p.global_position.y - a.y, arret])
	print("MARCHE relief=%s : %.1f blocs en moyenne sur 60 possibles ; %s ; dénivelés %s ; en l'air %.1f %% ; écart max au sol calculé %.2f" % [rv != null, total / 16.0, dists, climbs, 100.0 * air / frames, gaps])
	if rv != null:
		print("RELIEF : %d carrés, %.2f ms en moyenne, %.2f ms au pire" % [rv.built, rv.usec_total / 1000.0 / rv.built, rv.usec_max / 1000.0])
	p.teleport(start + Vector3(0, 0.3, 0))
	while p.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	for i in 30:
		await physics_frame
	p.head.rotation.x = -0.7
	for i in 5:
		await physics_frame
	var it: BlockInteraction = p.interaction
	print("VISE ", it.target, " place ", it.target_place, " bloc ", game.world.get_block(it.target) if it.target != null else -1, " pieds ", p.global_position)
	if it.target != null:
		var t: Vector3i = it.target
		var built0 := rv.built if rv != null else 0
		var t0 := Time.get_ticks_usec()
		print("CASSE ", it.try_break())
		var n := 0
		while rv != null and rv.built == built0 and n < 200:
			await process_frame
			n += 1
		print("DELAI %d image(s), %.1f ms ; %s" % [n, (Time.get_ticks_usec() - t0) / 1000.0, game.world.get_block(t)])
		for i in 10:
			await physics_frame
		print("VISE APRES ", it.target, " place ", it.target_place)
		it.select_slot(it.hotbar.slots.find(game.world.shape.block_at(t.x, t.y, t.z)))
		print("POSE ", it.try_place())
	# Descend dans un puits 1 x 1 de 3 blocs puis une galerie 1 x 2 de 6 blocs.
	var c := Vector3i(floori(start.x), 0, floori(start.z)) + Vector3i(3, 0, 3)
	var h: int = game.world.shape.surface_height(c.x, c.z)
	for y in range(h - 3, h + 8):
		game.world.apply_block_change(Vector3i(c.x, y, c.z), Blocks.AIR)
	for k in range(1, 7):
		game.world.apply_block_change(Vector3i(c.x + k, h - 3, c.z), Blocks.AIR)
		game.world.apply_block_change(Vector3i(c.x + k, h - 2, c.z), Blocks.AIR)
	for i in 60:
		await physics_frame
	p.teleport(Vector3(c.x + 0.5, h + 0.8, c.z + 0.5))
	while p.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	for i in 90:
		await physics_frame
	print("PUITS : pieds à %.2f sous le bord (3 attendu)" % (h - p.global_position.y))
	p.rotation.y = -PI / 2.0
	Input.action_press("move_forward")
	for i in 150:
		await physics_frame
	Input.action_release("move_forward")
	print("GALERIE 1 x 2 : avancé de %.2f (5,7 attendu)" % (p.global_position.x - c.x - 0.5))
	game.free()
	_rm("user://saves/__marche")
	quit()

## Ce qui arrête la marche : contacts, pente, blocs autour ; et si la grille,
## elle aussi, ferme le passage là (moins de deux cases libres au-dessus du sol).
func _obstacle(game: Node, p: Player, i: int) -> String:
	var t := "\n   arrêt à %.1f s en %s, sol=%s mur=%s eau=%s" % [i / 60.0, p.global_position, p.is_on_floor(), p.is_on_wall(), p.in_water]
	for k in p.get_slide_collision_count():
		var c := p.get_slide_collision(k)
		t += "\n     contact %s normale %s (%.0f°) avec %s" % [c.get_position(), c.get_normal(), rad_to_deg(c.get_normal().angle_to(Vector3.UP)), c.get_collider()]
	var av := -p.global_basis.z
	for k in 4:
		var q := p.global_position + av * (k * 0.5)
		var x := floori(q.x)
		var z := floori(q.z)
		t += "\n     à %.1f : colonne %d (dessus %s), montré %.2f, bloc aux pieds %d, à la tête %d" % [k * 0.5, game.world.shape.surface_height(x, z), game.world.shape.column(x, z), ReliefMesh.surface_y(game.world.shape, q.x, q.z), game.world.get_block(Vector3i(x, floori(q.y + 0.1), z)), game.world.get_block(Vector3i(x, floori(q.y + 1.1), z))]
	var shut := false
	for k in range(1, 4):
		var q := p.global_position + av * (k * 0.35)
		for side: float in [-0.3, 0.0, 0.3]:
			var r := q + p.global_basis.x * side
			var y: int = game.world.shape.surface_height(floori(r.x), floori(r.z))
			for up in 2:
				shut = shut or Blocks.is_solid(game.world.get_block(Vector3i(floori(r.x), y + up, floori(r.z))))
	return t + ("\n     => normal : un bloc ferme aussi le passage sur la grille" if shut else "\n     => INEXPLIQUÉ")


func _rm(dir: String) -> void:
	var abs_dir := ProjectSettings.globalize_path(dir)
	if abs_dir.contains("__marche") and DirAccess.dir_exists_absolute(abs_dir):
		OS.move_to_trash(abs_dir) if false else _wipe(abs_dir)

func _wipe(d: String) -> void:
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_wipe(d.path_join(s))
	DirAccess.remove_absolute(d)
