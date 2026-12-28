extends SceneTree
## Le réveil du dragon tel qu'un joueur le voit, au pied de la pierre, dans le jeu qui
## tourne (à l'écran, à pas de temps fixe) :
##   godot --path . --resolution 1280x720 --fixed-fps 10 -s tools/creatures/reveil.gd -- --out=DOSSIER
##     [--graine=183137] [--heure=0.4] [--qualite=basse] [--a=9,14,20] (secondes de la scène)
##     [--film=12,46] (toutes les images entre ces deux secondes) [--deux] [--dos]
##     [--suivre=0] (regarder la pierre, sans tourner la tête) [--cote=-3]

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
var pas := 0.0 # --pas=6 : à tant de blocs de la pierre vers lui
var nid := false # --nid : à son nid, endormi puis éveillé, de jour et de nuit ; et l'on y grimpe
var recul := 0.0 # --cote=-3 : à côté de la pierre, pas contre elle


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var v := s.get_slice("=", 1)
		match s.get_slice("=", 0):
			"--out": out = v
			"--graine": graine = int(v)
			"--heure": heure = float(v)
			"--a": a = PackedFloat32Array(Array(v.split(",")).map(func(x: String) -> float: return float(x)))
			"--film": film = Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1)))
			"--cote": recul = float(v)
			"--pas": pas = float(v)
			"--nid": nid = true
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
	if nid:
		await _au_nid(game, server, player, me)
		quit()
		return
	var eye := GreatSites.eye_at(game.world.shape, stone.pos, to)
	if recul != 0.0 or pas != 0.0:
		eye += (to - eye).slide(Vector3.UP).normalized() * pas
		eye += (to - eye).slide(Vector3.UP).normalized().cross(Vector3.UP) * recul
		eye.y = game.world.shape.surface_height(floori(eye.x), floori(eye.z)) + WS.PLAYER_EYE_HEIGHT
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
		var ahead := (to - eye).slide(Vector3.UP).normalized()
		var at := player.global_position + ahead * 4.2 + ahead.cross(Vector3.UP) * -2.4
		at.y = game.world.shown_floor(at.x, at.z, at.y + 6.0)
		game.receive_player_joined({"id": 902, "nickname": "Ysolde", "state": [902, at, atan2(at.x - to.x, at.z - to.z), 0.0, Blocks.AIR]})
		friend = game.remote_players.get(902)
		friend.set_label_shown(false)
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


func _au_nid(game: Node, server: GameServer, player: Player, me: ServerPlayer) -> void:
	var keeper := server.great_keeper
	var at := keeper.nest.place.origin
	var face := keeper.nest.place * (keeper.nest.body.head as Transform3D).origin
	var from := (keeper.nest.place.basis * Vector3(-0.55, 0, -1)).normalized()
	server.put_player_at(me, _sur_le_sol(game, at + from * 11.5))
	for i in 20:
		await process_frame
	while player.waiting_for_terrain or game.hud.veil.up or game.great_field.actor == null or game.great_field._body == null:
		await process_frame
	game.hud.visible = false
	for step: Array in [["dort_jour", heure, false], ["dort_nuit", 0.95, false], ["veille_jour", heure, true], ["veille_nuit", 0.95, true]]:
		server.set_world_time(step[1])
		if step[2] and not keeper.is_awake():
			keeper._dragon()["awake_day"] = 1
			keeper._rest(GreatBeasts.DRAGON, at)
			keeper._tell(GreatBeasts.DRAGON)
		for i in 30:
			_regarder(player, face.lerp(at, 0.35) + Vector3.UP * 0.6)
			await process_frame
		root.disable_3d = false
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("nid_%s.png" % step[0]))
		root.disable_3d = true
		print("VUE %s" % step[0])
	# Avec le vrai corps du joueur : par la patte, l'épaule, puis le haut du dos.
	var way := keeper.nest.climb()
	var start := way[0]
	for p in way: # partir du dernier point encore au sol
		if keeper.nest.top_at(p.x, p.z) > -INF:
			break
		start = p
	way = way.slice(way.find(start))
	server.put_player_at(me, start + Vector3.UP * 0.5)
	for k in 15:
		await process_frame
	var step := mini(1, way.size() - 1)
	for k in 200:
		var d := way[step] - player.global_position
		player.rotation.y = atan2(-d.x, -d.z)
		if Vector2(d.x, d.z).length() < 0.4:
			step += 1
			if step == way.size():
				break
		Input.action_press(&"move_forward")
		if k % 8 == 4:
			Input.action_press(&"jump")
		else:
			Input.action_release(&"jump")
		await process_frame
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	for k in 15:
		await process_frame
	print("VUE monté : étape %d sur %d, pieds %.2f au-dessus du nid, dos à %.2f, au sol %s, appui du serveur %s" % [step, way.size(), player.global_position.y - at.y,
		game.great_field.nest.top_at(player.global_position.x, player.global_position.z) - at.y, player.is_on_floor(), server._support_at(me, 0.0) != null])


func _sur_le_sol(game: Node, p: Vector3) -> Vector3:
	return Vector3(p.x, game.world.shape.surface_height(floori(p.x), floori(p.z)) + 0.5, p.z)
