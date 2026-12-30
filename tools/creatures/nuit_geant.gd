extends SceneTree
## Une nuit du géant de mousse, dans le jeu qui tourne (à l'écran, à pas de temps fixe) :
## d'où l'on attend, on le voit passer ; on va à côté de lui, sans bouger, il se penche ;
## à l'aube il s'assied, et la butte reste.
##   godot --path . --resolution 1280x720 --fixed-fps 10 -s tools/creatures/nuit_geant.gd -- --out=DOSSIER
##     [--graine=2024] [--qualite=basse] [--film=accueil|passage] [--dos] (caméra de dos)

const Vues := preload("res://tools/vues.gd")
const NOM := "__vues"

var out := "/tmp"
var graine := 2024
var film := ""
var dos := false
var _n := 0


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var v := s.get_slice("=", 1)
		match s.get_slice("=", 0):
			"--out": out = v
			"--graine": graine = int(v)
			"--film": film = v
			"--dos": dos = true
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
	var me: ServerPlayer = server.players.values()[0]
	var at := GiantNight.clearing(game.world.shape, server.spawn_point)
	if at == Vector3.ZERO:
		_rate("aucune forêt près du départ")
		return
	server.set_world_time(GiantTrial.EVENING)
	server.put_player_at(me, at + Vector3.UP * 0.3)
	for i in 20:
		await process_frame
	while player.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	game.hud.visible = false
	var field: GreatField = game.great_field
	print("VUE en forêt : ", at)
	var t0 := field.clock.time
	while field.giant == null:
		await process_frame
		if field.clock.time - t0 > 150.0:
			_rate("il ne vient pas")
			return
	t0 = field.clock.time
	var shape: WorldShape = game.world.shape
	var shots := 0
	var last := INF
	var tens := -1
	while field.clock.time - t0 < 200.0 and shots < 4: # il passe
		await process_frame
		var g: Vector3 = field.place(GreatBeasts.GIANT).origin
		var d := g.distance_to(player.global_position)
		_regarder(player, g + Vector3.UP * 7.0)
		var clear := HerdSites.sight_clear(shape, player.camera.global_position, g + Vector3.UP * 9.0)
		if int(field.clock.time - t0) / 10 != tens:
			tens = int(field.clock.time - t0) / 10
			print("VUE %d s : à %.0f blocs%s" % [tens * 10, d, ", en vue" if clear else ""])
		root.disable_3d = film != "passage" or d > 70.0
		if film == "passage" and d < 70.0:
			await _filmer()
		elif clear and d < 70.0 and absf(d - last) > 5.0 and shots < 10:
			last = d
			root.disable_3d = false
			await _image("passe%d" % shots)
			print("VUE passe%d : à %.0f blocs, %.0f s après son départ, carnet %s" % [shots, d, field.clock.time - t0, me.great])
			shots += 1
	# À côté de lui, devant et de côté, sans plus bouger.
	var w: GiantWalk = field.beasts[GreatBeasts.GIANT]["walk"]
	var m := w.moment(field.clock.time)
	var spot := Vector3.ZERO
	t0 = field.clock.time
	while spot == Vector3.ZERO: # là où il va passer, à découvert
		await process_frame
		if field.clock.time - t0 > 150.0:
			_rate("aucune place à découvert sur son chemin")
			return
		w = field.beasts[GreatBeasts.GIANT]["walk"]
		m = w.moment(field.clock.time)
		var i := mini(m.step + 4, w.points.size() - 1)
		var ahead := (w.points[i] - w.points[i - 2]).slide(Vector3.UP).normalized()
		for side: float in [3.0, -3.0, 4.5, -4.5]:
			var p := w.points[i] + ahead * 4.0 + ahead.cross(Vector3.UP) * side
			if not GreatSites.has_tree(shape, Vector2i(floori(p.x), floori(p.z)), 5):
				spot = p
				break
	spot.y = shape.surface_height(floori(spot.x), floori(spot.z)) + 0.3
	server.put_player_at(me, spot)
	for i in 10:
		await process_frame
	if dos:
		player.camera_rig.toggle_view(false)
	var bows := [1.5, 5.0, 14.0]
	var saved := 0
	t0 = field.clock.time
	while saved < bows.size():
		await process_frame
		if field.clock.time - t0 > 100.0:
			_rate("il ne s'arrête pas")
			return
		w = field.beasts[GreatBeasts.GIANT]["walk"]
		m = w.moment(field.clock.time)
		var g: Vector3 = field.place(GreatBeasts.GIANT).origin
		_regarder(player, g + Vector3.UP * lerpf(6.5, 3.0, w.bow(m)))
		var filming := film == "accueil" and g.distance_to(player.global_position) < 16.0
		root.disable_3d = not filming
		if filming:
			await _filmer()
		if m.waiting >= bows[saved]:
			root.disable_3d = false
			await _image("penche%d" % saved)
			print("VUE penché%d : à %.0f blocs, %s" % [saved, g.distance_to(player.global_position), me.great])
			saved += 1
	if dos: # adossé à lui : la caméra reste devant son corps
		await _adosse(player, me, field, 3.2, "dos_debout")
	# L'aube.
	server.set_world_time(1.0 + WS.GREAT_GIANT_SIT - 0.002)
	keeper.giant._alone = 100.0
	var placed := false
	var seats := [0.4, 0.75, 1.0]
	saved = 0
	while saved < seats.size():
		await process_frame
		w = field.beasts[GreatBeasts.GIANT]["walk"]
		var over := w.moment(field.clock.time)
		var g: Vector3 = field.place(GreatBeasts.GIANT).origin
		if player.global_position.distance_to(g) > 24.0 or saved == 0 and not placed and over.over:
			placed = true
			for i in 48: # à découvert, à douze blocs de lui
				var p := g + Vector3(cos(i * 0.13), 0, sin(i * 0.13)) * (11.0 + i % 4 * 2.0)
				p.y = shape.surface_height(floori(p.x), floori(p.z)) + 0.3
				if not GreatSites.has_tree(shape, Vector2i(floori(p.x), floori(p.z)), 3) and absf(p.y - g.y) < 5.0 \
						and HerdSites.sight_clear(shape, p + Vector3.UP * 1.6, g + Vector3.UP * 4.0):
					server.put_player_at(me, p)
					break
		_regarder(player, g + Vector3.UP * 4.0)
		root.disable_3d = true
		if w.seat(over) >= seats[saved] and over.over:
			root.disable_3d = false
			await _image("assis%d" % saved)
			saved += 1
	server.set_world_time(1.32)
	if dos:
		await _adosse(player, me, field, 6.0, "dos_butte")
	for i in 20:
		await process_frame
	root.disable_3d = false
	await _image("matin")
	Vues.new()._vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	quit()


func _rate(raison: String) -> void:
	printerr("Graine %d : %s." % [graine, raison])
	Vues.new()._vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	quit(1)


## Le dos tourné au géant, à `loin` blocs de lui : où la caméra s'arrête, avec l'image.
func _adosse(player: Player, me: ServerPlayer, field: GreatField, loin: float, nom: String) -> void:
	var g: Vector3 = field.place(GreatBeasts.GIANT).origin
	var away := (player.global_position - g).slide(Vector3.UP).normalized()
	var p := g + away * loin
	p.y = field.world.shape.surface_height(floori(p.x), floori(p.z)) + 0.3
	player.server.put_player_at(me, p)
	for i in 40:
		await process_frame
		_regarder(player, player.camera.global_position + away * 20.0)
	root.disable_3d = false
	await _image(nom)
	print("VUE %s : à %.1f blocs de lui, recul %.2f" % [nom, player.global_position.distance_to(g), player.camera_rig.distance])


func _image(nom: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(nom + ".png"))


func _filmer() -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join("film_%04d.jpg" % _n), 0.9)
	_n += 1


func _regarder(player: Player, at: Vector3) -> void:
	var to := at - player.camera.global_position
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), 0.2)
	player.head.rotation.x = lerpf(player.head.rotation.x, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 1.4), 0.2)
