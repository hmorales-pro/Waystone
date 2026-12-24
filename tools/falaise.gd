extends SceneTree
## Vise une paroi raide de côté et y creuse : la case visée doit être à la
## hauteur du point touché, ouverte sur le côté, puis reculer d'un bloc à chaque
## coup (une face lissée couvre plusieurs blocs, voir ReliefView.aim).
##   godot --headless --path . -s tools/falaise.gd

const GRAINE := 183137
const NOM := "__falaise"
const PAROIS: Array[Vector2i] = [Vector2i(716, 1018), Vector2i(724, 994), Vector2i(708, 1040), Vector2i(712, 1012)]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var session: Node = root.get_node("Session")
	session.profile = NOM
	session.start_solo(NOM, GRAINE, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false})
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	while game.local_player == null:
		await process_frame
	var p: Player = game.local_player
	var world: World = game.world
	var faux := 0
	for q in PAROIS:
		var y := world.shape.surface_height(q.x + 3, q.y) + 1.6
		p.teleport(Vector3(q.x + 5, y + 3.0, q.y + 0.5))
		p.set_physics_process(true)
		while p.waiting_for_terrain or game.hud.veil.up or not game.relief_view.is_idle():
			await process_frame
		p.set_physics_process(false)
		for k in 4:
			for i in 4:
				await physics_frame
			var a: Dictionary = world.relief.aim(Vector3(q.x + 5.5, y, q.y + 0.5), Vector3.LEFT, 12.0)
			if a.is_empty():
				# Rien de touché : une faute seulement si un bloc plein barre le rayon.
				var barre := false
				for x in range(q.x - 6, q.x + 5):
					barre = barre or Blocks.is_solid(world.get_block(Vector3i(x, floori(y), q.y)))
				print("FALAISE ", q, " : rien de visé, ", "FAUX" if barre else "rien devant")
				faux += int(barre)
				break
			var c: Vector3i = a["position"]
			var o: Variant = a["previous"]
			var juste := o != null and world.get_block(c) != Blocks.AIR and not Blocks.is_solid(world.get_block(o)) and absf(c.y + 0.5 - y) <= 1.5
			faux += 0 if juste else 1
			print("FALAISE %s hauteur %.1f : vise %s depuis %s, distance %.2f, %s" % [q, y, c, o, a["distance"], "juste" if juste else "FAUX"])
			world.apply_block_change(c, Blocks.AIR)
			while not game.relief_view.is_idle():
				await process_frame
	print("FALAISE : %d faute(s)" % faux)
	game.free()
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	quit(1 if faux > 0 else 0)


func _vider(d: String) -> void:
	if not d.contains(NOM) or not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_vider(d.path_join(s))
	DirAccess.remove_absolute(d)
