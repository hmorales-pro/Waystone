extends SceneTree
## Le radeau sur la houle, en rafales : la même scène, l'horloge de la houle avancée d'un pas
## connu entre deux images (à l'écran) :
##   godot --path . --resolution 1280x720 -s tools/houle.gd -- --out=DOSSIER
##     [--vues=dehors,ras,pont,barre,dedans,bord,ancre,file,file_petit] [--houle=0..1]
##     [--n=6] [--pas=0.9] [--heure=0.40] [--qualite=…] [--patience=100] [--trace] : la trace
##     imprime ce que fait la caméra. « file » : à la dérive, droit contre le vent et de biais
##     (son écume doit dire où il va). Sans écran (--headless) : --confort=60, ce que sent un
##     passager debout. Un film, une image par pas, au temps du jeu quelle que soit la machine :
##   godot --path . --fixed-fps 24 … -s tools/houle.gd -- --vues=film_petit,travers --film=14
##   ffmpeg -framerate 24 -i DOSSIER/travers_%04d.jpg -pix_fmt yuv420p film.mp4
##     [--hauteur=0.11,0.16] : le même film à chaque force de houle (à la place de
##     WS.SWELL_HEIGHT), du même instant : film_petit_16_%04d.jpg.

const Shots := preload("res://tools/screenshot.gd")
const NOM := "__houle"
const GRAINE := 183137
## Vue -> [œil, visée] dans le repère du grand radeau, ou ce que fait le joueur.
const VUES := {
	"dehors": [Vector3(9.5, 2.6, 9.5), Vector3(1.0, 1.2, 0.0)],
	"ras": [Vector3(7.8, 0.95, 5.0), Vector3(-3.0, 0.7, -4.0)],
	"petit": [Vector3(-7.2, 1.35, 3.8), Vector3(-11.5, 0.75, -1.0)],
	"proue": [Vector3(3.6, 2.62, -2.6), Vector3(9.0, 0.8, -13.0)],
	"pont": [Vector3(3.6, 2.62, 5.6), Vector3(-2.0, 1.2, -4.0)],
	"dedans": [Vector3(0.6, 2.62, 2.6), Vector3(-0.9, 1.7, -0.6)],
	"bord": [Vector3(1.6, 2.62, -3.6), Vector3(3.35, 1.0, -3.9)],
	"lit": [Vector3(-9.4, 2.3, 0.4), Vector3(-12.4, 1.3, -1.0)],
	"large": [Vector3(16.0, 9.0, 16.0), Vector3(-4.0, 0.0, -8.0)],
	"nuit": [Vector3(-8.0, 2.4, 8.0), Vector3(0.0, 1.6, 0.5)],
	"ancre": [Vector3(3.4, 1.5, -11.0), Vector3(-0.6, 0.55, -5.6)],
	"petit_ancre": [Vector3(-8.6, 1.35, -5.4), Vector3(-12.0, 0.6, -2.0)],
	"petit_file": [Vector3(-8.6, 1.35, -5.4), Vector3(-12.0, 0.6, -2.0)],
	"barre": [],
	"barre_file": [], # en route : ce que dit l'aide
	# Dans le sens où il va (-z), et non dans celui de sa proue.
	"file": [Vector3(13.0, 7.5, 11.0), Vector3(0.0, 0.0, 1.5)],
	"file_petit": [Vector3(5.5, 4.2, 6.5), Vector3(0.0, 0.0, 1.2)],
	"file_avant": [Vector3(-6.0, 2.6, -8.5), Vector3(0.5, 0.2, -1.0)],
	"file_bord": [Vector3(-4.6, 2.62, 1.7), Vector3(-7.4, 0.0, 6.0)],
	# Films (fenêtre carrée : deux côte à côte). À bord : debout sur le petit pont, sur celui de
	# la maison ; l'œil y suit la houle.
	"film_petit": [Vector3(-7.2, 1.35, 3.8), Vector3(-11.9, 0.9, -0.6), "", 46.0],
	"film_maison": [Vector3(10.5, 2.6, 10.5), Vector3(1.0, 1.7, 0.6), "", 50.0],
	"bord_petit": [Vector3(-0.3, 2.62, 1.25), Vector3(0.0, 1.2, -5.0), "petit", 66.0],
	"bord_maison": [Vector3(4.0, 2.62, 1.0), Vector3(2.2, 0.9, -9.0), "", 66.0],
	# L'œil ne bouge pas : c'est le radeau qui passe, à la dérive, contre le vent.
	"travers": [Vector3(15.0, 5.0, 3.0), Vector3(0.0, 1.0, 0.0), "fixe"],
	"travers_petit": [Vector3(8.5, 3.0, 2.0), Vector3(0.0, 0.7, 0.0), "fixe"],
}
## À la dérive, de combien sa proue s'écarte de sa route (rad).
const BIAIS := 0.7

var out := "/tmp"
var vues := PackedStringArray(["dehors"])
var force := 1.0
var n := 6
var pas := 0.9
var heure := 0.40
var trace := false
var confort := 0.0 # secondes de mesure à bord, sans image
var patience := 100.0 # secondes données au pays pour se bâtir
var film := 0.0 # secondes de film par vue, au lieu de `n` images
var hauteurs := PackedFloat64Array() # de la houle (blocs), un film pour chacune
var _tient: Variant = null # où l'œil est posé pour tout un film ("fixe")
var game: Node
var player: Player
var server: GameServer


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--vues="):
			vues = a.trim_prefix("--vues=").split(",", false)
		elif a.begins_with("--houle="):
			force = float(a.trim_prefix("--houle="))
		elif a.begins_with("--n="):
			n = int(a.trim_prefix("--n="))
		elif a.begins_with("--pas="):
			pas = float(a.trim_prefix("--pas="))
		elif a.begins_with("--heure="):
			heure = float(a.trim_prefix("--heure="))
		elif a == "--trace":
			trace = true
		elif a.begins_with("--confort="):
			confort = float(a.trim_prefix("--confort="))
		elif a.begins_with("--film="):
			film = float(a.trim_prefix("--film="))
		elif a.begins_with("--hauteur="):
			hauteurs = a.trim_prefix("--hauteur=").split_floats(",", false)
		elif a.begins_with("--patience="):
			patience = float(a.trim_prefix("--patience="))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var session: Node = root.get_node("Session")
	session.profile = NOM
	session._nickname = "Houle"
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	session.start_solo(NOM, GRAINE, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false})
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	while game.local_player == null:
		await process_frame
	player = game.local_player
	server = game.server
	game.swell_strength = force
	game.swell_frozen = true
	game.swell_time = 0.0
	while player.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	game.hud.visible = false
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(false)
	player.avatar.visible = false
	player.interaction.process_mode = Node.PROCESS_MODE_DISABLED
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	server.set_world_time(heure)
	# Devant l'anse de tools/vues.gd, au large : la côte au fond de l'image.
	var ici := Vector3(846.0, Raft.float_height(), 1140.0)
	player.global_position = ici + Vector3(0, 3, 0)
	server.get_player(1).position = player.global_position
	server.handle_summon_raft(1, ici, 0.6)
	await process_frame
	await process_frame
	if game.rafts.is_empty():
		print("pas de radeau")
		quit(1)
		return
	var raft: Raft = game.rafts.values()[0]
	var data := server.vehicles.get_raft(raft.raft_id)
	server.vehicles.set_structure(data, BlockStructure.from_blocks(Shots.raft_home()))
	game.receive_vehicle_placed(data.state(), server._vehicle_info(data))
	# Le petit radeau d'un voisin, quelqu'un debout, un autre assis.
	var pres := raft.global_transform * Vector3(-12.5, 0.0, -1.0)
	game.receive_vehicle_placed([90, pres, data.yaw + 0.5, 0, 1, 0], {"kind": VehicleSave.KIND_RAFT, "owner_name": "Léa"})
	var petit: Raft = game.rafts[90]
	for g: Array in [[43, "Léa", petit, Vector3(-0.5, 1.0, 0.4), ""], [44, "Ysolde", petit, Vector3(0.6, 1.0, -0.9), "waystone:sit"],
			[45, "Noam", raft, Vector3(-1.6, 1.0, -2.4), ""]]:
		var r: Raft = g[2]
		var e := {"id": g[0], "nickname": g[1], "state": [g[0], r.global_transform * (g[3] as Vector3), r.global_rotation.y + 0.8, 0.0, Blocks.AIR, r.raft_id, g[3]]}
		if g[4] != "":
			e["emote"] = g[4]
		game.receive_player_joined(e)
		(game.remote_players[g[0]] as RemotePlayer).set_label_shown(false)
	if confort > 0.0:
		await _confort(raft, data)
		game.free()
		_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
		quit()
		return
	root.disable_3d = true
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < patience * 1000.0 and (not raft.is_drawn() or not _pret(raft.global_position)):
		await process_frame
	root.disable_3d = false
	print("prêt en %.0f s, qualité %s, voiles %s" % [(Time.get_ticks_msec() - t0) / 1000.0, VisualSettings.quality(), raft.has_sails()])
	server.set_world_time(heure)
	# À la dérive en dernier : le voisin s'en va, et n'est plus là pour les autres vues.
	for derive: bool in [false, true]:
		for vue in vues:
			if _derive(vue) == derive:
				await _rafale(vue, raft, data)
	game.free()
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	quit()


## Ce que sent celui qui est debout à bord, à l'ancre puis à la dérive : l'œil et le pont
## suivis pas à pas (sans écran : --headless).
func _confort(raft: Raft, data: VehicleManager.RaftData) -> void:
	game.swell_frozen = false
	player.set_physics_process(true)
	player.flying = false
	for cas: Array in [[false, 1.0], [true, 1.0]] + ([[true, 0.0]] if confort < 60.0 else []):
		var derive: bool = cas[0]
		game.swell_strength = cas[1]
		player.teleport(raft.global_transform * Vector3(2.6, 1.05, 3.4))
		await _pas(60)
		if derive:
			server.handle_drive(1, raft.raft_id)
			await _pas(5)
			for i in 40:
				server.vehicles.set_input(1, 1.0, 0.0, Time.get_ticks_msec())
				await physics_frame
			server.request_stop_driving(true)
			await _pas(120)
		var from := data.position
		var pied := raft.global_transform.affine_inverse() * player.global_position
		var was := player.camera.global_position
		var speed := 0.0
		var worst := [0.0, 0.0, 0.0, 0.0, 0.0] # vitesse, accélération, montée, roulis de l'œil, glissement
		var tilt := 0.0
		var n_ := int(confort * 60.0)
		for i in n_:
			await physics_frame
			await process_frame
			var now := player.camera.global_position
			var v := (now.y - was.y) * 60.0
			if i > 1:
				worst[1] = maxf(worst[1], absf(v - speed) * 60.0)
				worst[0] = maxf(worst[0], absf(v))
			worst[2] = maxf(worst[2], absf(player.camera.position.y))
			worst[3] = maxf(worst[3], rad_to_deg(absf(player.camera.global_basis.get_euler().z)))
			worst[4] = maxf(worst[4], (raft.global_transform.affine_inverse() * player.global_position).distance_to(pied))
			tilt = maxf(tilt, rad_to_deg(raft.sway.basis.y.angle_to(Vector3.UP)))
			speed = v
			was = now
		var t0 := Time.get_ticks_usec()
		for i in 1000:
			raft.ride(game.swell_sea, game.world.shape, 1.0, i * 0.01, 0.01)
		print("  un radeau à balancer : %.1f µs par image" % ((Time.get_ticks_usec() - t0) / 1000.0))
		print("CONFORT houle %.0f, %s, %.0f s : l'œil monte de %.3f au plus, à %.3f bloc/s, %.2f bloc/s² ; il penche de %.3f° ; le pont penche de %.2f° ; pieds déplacés sur le pont de %.3f ; radeau allé à %.1f blocs, allure %d" % [
			cas[1], "à la dérive" if derive else "à l'ancre", confort, worst[2], worst[0], worst[1], worst[3], tilt, worst[4], from.distance_to(data.position), raft.pace])


func _pas(n_: int) -> void:
	for i in n_:
		await physics_frame


func _pret(vers: Vector3) -> bool:
	if not game.world.is_area_meshed(AABB(vers - Vector3(24, 8, 24), Vector3(48, 16, 48))):
		return false
	if game.surface_props != null and not game.surface_props.is_idle():
		return false
	if not VisualSettings.allure().prete():
		return false
	return game.world.relief == null or (game.world.relief.is_idle() and game.forest.is_idle())


static func _derive(vue: String) -> bool:
	return vue.begins_with("file") or vue.begins_with("travers")


## À la dérive, droit contre le vent, sa proue de biais : [sa route (rad), le radeau]. Le
## courant du lieu se tait : c'est celui de l'essai qui le mène.
func _file(vue: String, raft: Raft, data: VehicleManager.RaftData) -> void:
	var contre := -server.vehicles.wind.normalized()
	server.vehicles.current = null
	if vue.ends_with("_petit"):
		server.vehicles.set_structure(data, Raft.make_structure())
		(game.remote_players[45] as RemotePlayer).set_state([45, raft.global_position, raft.global_rotation.y, 0.0, Blocks.AIR, raft.raft_id, Vector3(0.6, 1.0, 0.4)])
	data.yaw = atan2(-contre.x, -contre.y) + BIAIS
	data.driver_peer = 0
	data.flow = contre * WS.CURRENT_SPEED
	data.stream = data.flow
	data.anchored = false
	server.get_player(1).set_raft_position(raft.raft_id, Vector3(0, 1, 0)) # quelqu'un à bord
	player.driving_raft = null
	# Le voisin s'en va : on ne regarde que celui qui file.
	for id: int in [43, 44, 46]:
		if game.remote_players.has(id):
			game.receive_player_left(id)
	var petit: Raft = game.rafts[90]
	petit.set_state([90, data.position + Vector3(0, 0, -200), 0.0, 0, 9, Raft.Pace.REST], true)
	game.receive_vehicle_placed(data.state(), server._vehicle_info(data))
	game.hud.visible = false
	while not raft.is_drawn():
		await process_frame


func _rafale(vue: String, raft: Raft, data: VehicleManager.RaftData) -> void:
	var v: Array = VUES[vue]
	data.speed = 0.0 # la vue d'avant a pu le laisser sur son élan
	var file := _derive(vue)
	_tient = null
	if file:
		await _file(vue, raft, data)
	if vue == "nuit":
		server.set_world_time(0.93)
	if vue == "lit":
		# Une couchette sur le petit radeau, et quelqu'un dedans.
		var petit: Raft = game.rafts[90]
		var cases := Raft.make_structure().get_blocks().duplicate()
		cases[Vector3i(1, 1, 2)] = Blocks.BUNK
		petit.set_structure(BlockStructure.from_blocks(cases), 1)
		var couche := Bed.lying_in(Vector3i(1, 1, 2)) + petit.cell_offset()
		game.receive_player_joined({"id": 46, "nickname": "Mael", "emote": WS.REST_EMOTE,
			"state": [46, petit.global_transform * couche, petit.global_rotation.y, 0.0, Blocks.AIR, 90, couche]})
		(game.remote_players[46] as RemotePlayer).set_label_shown(false)
		while not petit.is_drawn():
			await process_frame
	if vue == "petit_file":
		var loin: Raft = game.rafts[90]
		loin.set_state([90, loin.global_position, loin.global_rotation.y, 0, 1, Raft.Pace.DRIFT])
	if vue == "bord":
		player.interaction.process_mode = Node.PROCESS_MODE_INHERIT
		game.hud.visible = true
		server.get_player(1).inventory.add(Blocks.PLANKS, 30)
		server._send_inventory(server.get_player(1))
		player.interaction.select_slot(0)
		player.interaction.assign_to_selected(Blocks.PLANKS)
	if v.is_empty():
		game.hud.visible = true
		data.driver_peer = 1
		player.driving_raft = raft
		game.receive_vehicle_placed(data.state(), server._vehicle_info(data))
		player.rotation.y = raft.global_rotation.y - 0.5
		player.head.rotation.x = -0.12
	else:
		_cadre(v, raft, file)
	if vue == "lit" or vue == "large":
		game.hud.visible = false
	for i in 12 if not file else 60: # l'eau met une seconde à savoir où il va
		if vue == "barre_file":
			server.vehicles.set_input(1, 1.0, 0.0, Time.get_ticks_msec())
			player.lets_drift = true # la touche tenue, comme en jeu
		_cadre(v, raft, file)
		await process_frame
	if film > 0.0:
		for h: float in (hauteurs if not hauteurs.is_empty() else PackedFloat64Array([WS.SWELL_HEIGHT * force])):
			await _filmer(vue, h, raft, data)
		return
	var ms := 0.0
	for i in n:
		game.swell_time = i * pas
		var t1 := Time.get_ticks_usec()
		for k in 3:
			if vue == "barre_file":
				server.vehicles.set_input(1, 1.0, 0.0, Time.get_ticks_msec())
			_cadre(v, raft, file)
			await process_frame
		ms += (Time.get_ticks_usec() - t1) / 3000.0 / n
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("%s_%02d.png" % [vue, i]))
		if trace:
			print("  %s t=%.1f : monte %.3f, penche %.2f° et %.2f° ; œil %s" % [vue, i * pas, raft.lift_at(Vector3(0.5, 0, 1)).y,
				rad_to_deg(raft.sway.basis.get_euler().x), rad_to_deg(raft.sway.basis.get_euler().z), player.camera.position])
	print("VUE %s : %.0f ms par image%s" % [vue, ms, "" if not file else " ; à la dérive : %s, route %s, vent %s" % [not data.anchored, data.flow, server.vehicles.wind]])


## Le film d'une vue, la houle haute de `haut` blocs : toujours du même instant.
func _filmer(vue: String, haut: float, raft: Raft, data: VehicleManager.RaftData) -> void:
	var v: Array = VUES[vue]
	var file := _derive(vue)
	var nom := vue if hauteurs.is_empty() else "%s_%d" % [vue, roundi(haut * 100.0)]
	game.swell_strength = haut / WS.SWELL_HEIGHT
	game.sky.running = false # l'heure d'un coup, sans la rattraper
	server.set_world_time(heure)
	game.swell_time = -1.0 # et l'heure de la houle est celle du monde
	game.swell_frozen = false
	player.camera.fov = v[3] if v.size() > 3 else WS.FP_VIEW_FOV
	if game.remote_players.has(43):
		(game.remote_players[43] as RemotePlayer).visible = vue != "bord_petit" # l'œil est à sa place
	if v.size() > 2 and v[2] == "fixe":
		# Il passe au milieu de l'image au milieu du film.
		_tient = _de_sa_route(raft).translated(Vector3(data.flow.x, 0.0, data.flow.y) * film * 0.5)
	for i in 24:
		_cadre(v, raft, file)
		await process_frame
	var t := 0.0
	var k := 0
	var parti := data.position
	var vu: Raft = game.rafts[90] if vue.ends_with("petit") and not file else raft
	while t < film:
		_cadre(v, raft, file)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("%s_%04d.jpg" % [nom, k]), 0.92)
		if trace:
			print("  %s %04d : œil %.3f, pont %.3f penche %.2f° et %.2f°, à %.3f de son départ" % [nom, k, player.camera.position.y, vu.lift_at(vu.shape.seat).y,
				rad_to_deg(vu.sway.basis.get_euler().x), rad_to_deg(vu.sway.basis.get_euler().z), raft.global_position.distance_to(parti)])
		await process_frame
		t += root.get_process_delta_time()
		k += 1
	game.swell_frozen = true
	print("FILM %s : %d images, %.1f s ; à la dérive : %s, allé à %.1f blocs ; vent %s, route %s" % [nom, k, t, not data.anchored, data.position.distance_to(parti), server.vehicles.wind, data.flow])


## Le milieu de son pont, tourné dans le sens où il file (-z) : sa proue, elle, tourne.
func _de_sa_route(raft: Raft) -> Transform3D:
	var milieu := raft.shape.deck.get_center()
	var route := server.vehicles.get_raft(raft.raft_id).flow
	return Transform3D(Basis(Vector3.UP, atan2(-route.x, -route.y)), raft.global_transform * Vector3(milieu.x, 0.0, milieu.y))


## L'œil en `v[0]`, tourné vers `v[1]` : dans le repère du radeau (ou du petit), ou, s'il
## file, dans celui de sa route.
func _cadre(v: Array, raft: Raft, file: bool) -> void:
	if v.is_empty():
		return
	var repere := raft.global_transform
	if _tient != null:
		repere = _tient
	elif file:
		repere = _de_sa_route(raft)
	elif v.size() > 2 and v[2] == "petit":
		repere = (game.rafts[90] as Raft).global_transform
	var eye: Vector3 = repere * (v[0] as Vector3)
	var d: Vector3 = repere * (v[1] as Vector3) - eye
	player.global_position = eye - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _vider(d: String) -> void:
	if not d.contains(NOM) or not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_vider(d.path_join(s))
	DirAccess.remove_absolute(d)
