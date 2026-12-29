extends SceneTree
## La ronde du dragon éveillé telle qu'un joueur la voit, dans le jeu qui tourne (à l'écran,
## à pas de temps fixe) :
##   godot --path . --resolution 1280x720 --fixed-fps 10 -s tools/creatures/ronde.gd -- --out=DOSSIER
##     [--graine=183137] [--loin=170] (blocs du nid au pré) [--qualite=basse] [--heure=0.5215]
##     [--a=-12,-6,-3,-1,0,1,3,6,12] (secondes autour du passage de l'ombre)
##     [--film=-14,10] [--yeux=sol|ciel] (sol : son ombre ; ciel : lui ; sinon l'un puis l'autre)
##     [--depart] (au nid : a, film comptés depuis son départ) [--soir] (il se pose près d'une
##     pierre : a, film comptés depuis qu'il touche le sol) [--mer] (sur un radeau, au large)

const Vues := preload("res://tools/vues.gd")
const NOM := "__vues"

var out := "/tmp"
var graine := 183137
var loin := 170.0
var heure := WS.GREAT_ROUND_FROM + 0.0006
var a := PackedFloat32Array([-12, -6, -3, -1, 0, 1, 3, 6, 12])
var film := Vector2(INF, -INF)
var yeux := ""
var depart := false
var soir := false
var mer := false


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var v := s.get_slice("=", 1)
		match s.get_slice("=", 0):
			"--out": out = v
			"--graine": graine = int(v)
			"--loin": loin = float(v)
			"--heure": heure = float(v)
			"--a": a = PackedFloat32Array(Array(v.split(",")).map(func(x: String) -> float: return float(x)))
			"--film": film = Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1)))
			"--yeux": yeux = v
			"--depart": depart = true
			"--soir": soir = true
			"--mer": mer = true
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
	keeper._dragon()["awake_day"] = 1
	keeper._dragon()["round_day"] = 9
	server.set_world_time(0.45)
	keeper._rest(GreatBeasts.DRAGON, keeper.nest.place.origin)
	keeper._tell(GreatBeasts.DRAGON)
	var nest := keeper.nest.place.origin
	var shape: WorldShape = game.world.shape
	var at := _pre(shape, nest)
	if depart:
		at = nest + Vector3(16, 0, 10)
		at.y = shape.surface_height(floori(at.x), floori(at.z))
	if soir:
		for key in keeper._stone_keys():
			var s: Waystones.Stone = server.waystone_keeper.state.stones[key]
			if GreatSites.perch(shape, s.pos).x >= 0:
				s.lit = true
				at = GreatSites.eye_at(shape, s.pos, Vector3(GreatSites.perch(shape, s.pos))) - Vector3.UP * WS.PLAYER_EYE_HEIGHT
				break
	if mer:
		at = _large(server, nest)
	print("VUE nid %s, joueur %s à %.0f blocs" % [nest, at, at.distance_to(nest)])
	server.put_player_at(me, at + Vector3.UP * 0.3)
	for i in 20:
		await process_frame
	while player.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	if mer:
		server.handle_summon_raft(me.peer_id, at, 0.0)
		while game.rafts.is_empty():
			await process_frame
		var raft: Raft = game.rafts.values()[0]
		server.put_player_at(me, raft.seat_global_position() + Vector3.UP * 0.1)
		print("VUE à bord : ", raft.global_position)
	game.hud.visible = false
	for i in 60:
		await process_frame
	var field: GreatField = game.great_field
	keeper._dragon()["round_day"] = 0
	server.set_world_time(WS.GREAT_PERCH_FROM + 0.0005 if soir else heure)
	while field.beasts[GreatBeasts.DRAGON]["flight"] == null or keeper.flight == null:
		await process_frame
	var k := 0
	var n := 0
	var pass_at := INF
	while k < a.size() or n > 0 or is_finite(film.x):
		await process_frame
		var f: DragonFlight = field.beasts[GreatBeasts.DRAGON]["flight"]
		if f != null:
			if depart:
				pass_at = f.start
			elif soir:
				pass_at = f.start + f.duration()
			elif not keeper._passes.is_empty():
				pass_at = keeper.flight.start + float(keeper._passes[0]["t"])
		var t := field.clock.time - pass_at
		if k == 0 and t < a[0] - 6.0 and (not is_finite(film.x) or t < film.x - 6.0):
			Engine.time_scale = 4.0
		else:
			Engine.time_scale = 1.0
		var dragon: Vector3 = field.place(GreatBeasts.DRAGON).origin
		var gap := DragonRound.shade(server.world_time) * (dragon.y - player.global_position.y)
		var shadow := Vector3(dragon.x - gap.x, player.global_position.y, dragon.z - gap.y)
		var look := yeux
		if look.is_empty():
			look = "sol" if t < 0.5 else "ciel"
		var target := dragon
		if look == "sol" and not depart and not soir:
			target = shadow if shadow.distance_to(player.global_position) > 7.0 else target
			if shadow.distance_to(player.global_position) <= 7.0 or t > 0.0:
				target = Vector3.INF
		if target.is_finite():
			_regarder(player, target)
		var filming := t >= film.x and t <= film.y
		var due := k < a.size() and t >= a[k] - 0.05
		root.disable_3d = not filming and not due
		if filming or due:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			if filming:
				img.save_jpg(out.path_join("film_%04d.jpg" % n), 0.9)
				n += 1
			if due:
				img.save_png(out.path_join("t%02d.png" % k))
				print("VUE %.1f s : dragon à %.0f blocs, ombre à %.1f, %s" % [t, dragon.distance_to(player.global_position),
					DragonRound.miss(dragon, player.global_position, server.world_time), me.great])
				k += 1
		if k >= a.size() and t > film.y:
			break
	for m: Label in game.hud._notifications.get_children():
		print("VUE message : ", m.text)
	Vues.new()._vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	quit()


## Un pré au soleil, à peu près à `loin` blocs du nid.
func _pre(shape: WorldShape, nest: Vector3) -> Vector3:
	for r in range(0, 200, 10):
		for i in 48:
			var way := Vector2.from_angle(TAU * i / 48.0) * (loin + r)
			var x := floori(nest.x + way.x)
			var z := floori(nest.z + way.y)
			var y := shape.surface_height(x, z)
			var eye := Vector3(x + 0.5, y + WS.PLAYER_EYE_HEIGHT, z + 0.5)
			if y > WS.SEA_LEVEL + 1 and GreatSites.flat_ground(shape, Vector2i(x, z), 12, 4).x >= 0 and not GreatSites.has_tree(shape, Vector2i(x, z), 9) \
					and HerdSites.sight_clear(shape, eye, eye + DayCycle.sun_direction(heure + 0.03) * 160.0):
				return Vector3(x + 0.5, y, z + 0.5)
	return nest


## De l'eau libre, au plus près de `loin` blocs du nid.
func _large(server: GameServer, nest: Vector3) -> Vector3:
	for r in range(0, 900, 40):
		for i in 24:
			var way := Vector2.from_angle(TAU * i / 24.0) * (loin + r)
			var p := Vector3(nest.x + way.x, WS.SEA_LEVEL, nest.z + way.y)
			if not Rect2(60, 60, WS.WORLD_SIZE - 120, WS.WORLD_SIZE - 120).has_point(Vector2(p.x, p.z)) \
					or server.world.shape.surface_height(floori(p.x), floori(p.z)) > WS.SEA_LEVEL - 5:
				continue
			var water: Variant = server.vehicles.find_open_water(p, 12.0)
			if water != null:
				return water
	return nest


## Tourne la tête, sans à-coup.
func _regarder(player: Player, at: Vector3) -> void:
	var to := at - player.camera.global_position
	var yaw := atan2(-to.x, -to.z)
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 1.4)
	player.rotation.y = lerp_angle(player.rotation.y, yaw, 0.12)
	player.head.rotation.x = lerpf(player.head.rotation.x, pitch, 0.12)
