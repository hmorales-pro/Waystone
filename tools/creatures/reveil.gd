extends SceneTree
## Le réveil du dragon tel qu'un joueur le voit, au pied de la pierre, dans le jeu qui
## tourne (à l'écran, à pas de temps fixe) :
##   godot --path . --resolution 1280x720 --fixed-fps 10 -s tools/creatures/reveil.gd -- --out=DOSSIER
##     [--graine=183137] [--heure=0.4] [--qualite=basse] [--a=9,14,20] (secondes de la scène)
##     [--film=12,46] (toutes les images entre ces deux secondes) [--deux] [--dos]
##     [--suivre=0] (regarder la pierre, sans tourner la tête)

const Vues := preload("res://tools/vues.gd")
const NOM := "__vues"

var out := "/tmp"
var graine := 183137
var heure := 0.4
var a := PackedFloat32Array([11.5, 16, 19, 24, 28, 31, 33, 36, 40, 45, 52])
var film := Vector2(INF, -INF)
var deux := false
var dos := false
var suivre := true


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var v := s.get_slice("=", 1)
		match s.get_slice("=", 0):
			"--out": out = v
			"--graine": graine = int(v)
			"--heure": heure = float(v)
			"--a": a = PackedFloat32Array(Array(v.split(",")).map(func(x: String) -> float: return float(x)))
			"--film": film = Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1)))
			"--deux": deux = true
			"--dos": dos = true
			"--suivre": suivre = v != "0"
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var session: Node = root.get_node("Session")
	session.profile = NOM
	session._nickname = "Ana"
	Vues.new()._vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	session.start_solo(NOM, graine, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false, WS.RULE_GREAT_BEASTS: true})
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	root.disable_3d = true
	while game.local_player == null:
		await process_frame
	var player: Player = game.local_player
	var server: GameServer = game.server
	while player.waiting_for_terrain or server.great_keeper.status == GreatKeeper.Status.SEARCHING:
		await process_frame
	var keeper := server.great_keeper
	var stone := keeper._stone()
	print("VUE nid %s, pierre %s" % [keeper.nest.place.origin, stone.pos])
	server.set_world_time(heure)
	var me: ServerPlayer = server.players.values()[0]
	var spot := GreatSites.stage(game.world.shape, stone.pos)
	var to: Vector3 = spot.get("pos", keeper.nest.place.origin)
	var eye := GreatSites.eye_at(game.world.shape, stone.pos, to)
	server.put_player_at(me, eye - Vector3.UP * (WS.PLAYER_EYE_HEIGHT - 0.3))
	for i in 20:
		await process_frame
	while player.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	game.hud.visible = false
	for i in 60:
		await process_frame
	var field: GreatField = game.great_field
	var friend: RemotePlayer
	if deux:
		var side := (Vector3(stone.pos) + Vector3(0.5, 0, 0.5) - eye).cross(Vector3.UP).normalized() * 3.2
		var at := player.global_position + side
		at.y = game.world.shown_floor(at.x, at.z, at.y + 6.0)
		game._add_remote_player({"id": 902, "nickname": "Ysolde", "position": at, "yaw": 0.0, "appearance": Appearance.from_nickname("Ysolde")})
		friend = game.remote_players.get(902)
	server.waystone_keeper.relight(str(keeper._dragon()["stone"]), me)
	var k := 0
	var n := 0
	var shown := false
	while k < a.size() or n > 0 or is_finite(film.x):
		await process_frame
		var scene: DragonWaking = field.beasts[GreatBeasts.DRAGON]["scene"]
		if scene == null:
			if shown:
				break
			continue
		shown = true
		if deux and keeper.waking != null and is_finite(keeper.waking.opened) and not scene.watch.has(902):
			scene.watch.append(902)
		var t := field.clock.time - scene.start
		var at: Vector3 = field.place(GreatBeasts.DRAGON).origin + Vector3.UP * 2.5
		if t < DragonWaking.RISE - 5.0 or dos and t < scene.landed() + 3.0 or not suivre:
			at = keeper.nest.place.origin + Vector3.UP * 8.0 if suivre and not dos else (player.global_position * 2.0 - to if dos else to + Vector3.UP * 2.0)
		if is_finite(scene.opened) and t > scene.landed() and t < scene.leaves() and field.actor != null:
			at = field.actor.head()
		_regarder(player, at)
		var filming := t >= film.x and t <= film.y
		var due := k < a.size() and t >= a[k] - 0.15
		root.disable_3d = not filming and not due
		if filming or due:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			if filming:
				img.save_jpg(out.path_join("film_%04d.jpg" % n), 0.9)
				n += 1
			if due:
				img.save_png(out.path_join("t%04.1f.png" % a[k]))
				print("VUE %.1f s : %.0f blocs, yeux %.2f, posé à %.1f, ouvre à %.1f, part à %.1f" % [t, player.camera.global_position.distance_to(at), field.actor.eyes if field.actor != null else -1.0, scene.landed(), scene.opened - scene.start, scene.leaves()])
				k += 1
		if k >= a.size() and t > film.y:
			break
	for m: Label in game.hud._notifications.get_children():
		print("VUE message : ", m.text)
	Vues.new()._vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	quit()


## Tourne la tête, sans à-coup.
func _regarder(player: Player, at: Vector3) -> void:
	var d := at - player.camera.global_position
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-d.x, -d.z), 0.25)
	player.head.rotation.x = lerp_angle(player.head.rotation.x, atan2(d.y, Vector2(d.x, d.z).length()), 0.25)
