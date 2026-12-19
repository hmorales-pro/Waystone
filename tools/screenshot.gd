extends SceneTree
## Lance une partie solo et enregistre des captures d'écran depuis plusieurs
## points de vue. Utile pour vérifier le rendu sans jouer :
##   godot --path . -s tools/screenshot.gd -- --seed=123 --out=/tmp/shots
## (nécessite un affichage ; sur un serveur Linux : xvfb-run).

const WORLD := "__captures"

var _seed := 123456789
var _out := "user://captures"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = arg.trim_prefix("--seed=").to_int()
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var session: Node = root.get_node("Session")
	session.start_solo(WORLD, _seed)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	while game.local_player == null:
		await process_frame
	var player: Player = game.local_player
	var cam: Camera3D = player.camera
	while player.waiting_for_terrain:
		await process_frame
	await _settle(120)
	await _shot("1_sol_vue_joueur")

	# Vue du haut, en regardant vers le bas, puis vue lointaine.
	player.flying = true
	player.set_physics_process(false)
	player.global_position += Vector3(0, 40, 0)
	player.head.rotation.x = -0.6
	await _settle(240)
	await _shot("2_vue_aerienne")

	player.rotate_y(PI)
	await _settle(120)
	await _shot("3_vue_aerienne_retour")

	# Près d'un bord du monde : océan profond et brume.
	var spawn := player.global_position
	player.global_position = Vector3(WS.EDGE_FALLOFF, WS.SEA_LEVEL + 30, spawn.z)
	player.rotation.y = PI / 2.0 # regarde vers -X (le bord)
	player.head.rotation.x = -0.25
	await _settle(400)
	await _shot("4_bord_du_monde")

	print("Captures enregistrées dans ", ProjectSettings.globalize_path(_out))
	_remove_world()
	quit(0)


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("  ", path)


func _remove_world() -> void:
	var dir := WS.SAVES_DIR.path_join(WORLD)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
