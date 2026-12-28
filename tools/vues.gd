extends SceneTree
## Six vues fixes et vivantes du jeu qui tourne, pour comparer des allures :
##   godot --path . --resolution 1280x720 -s tools/vues.gd -- --out=DOSSIER
##     [--allure=nom] [--vues=1_arrivee,3_nuit] [--qualite=basse|moyenne|haute]
##     [--relief=0]   l'ancien monde en cubes, mêmes cadrages
##     [--essai=nom:x,y,z:x,y,z:champ:heure]   cadrage libre (œil, visée), pour chercher
## Toujours le même monde, la même halte, les mêmes personnes : seule l'allure
## change. Aucune retouche : l'image de la fenêtre, sans interface. Imprime par
## vue le temps d'image, les triangles, les appels de dessin et la luminance.

const GRAINE := 183137
const NOM := "__vues"
## La pierre de chemin de l'anse (socle).
const PIERRE := Vector3i(792, 71, 1072)
## Halte : coin de la cabane (sol fini), quarts de tour (0 : porte au sud).
const HALTE := Vector3i(766, 70, 1103)
const HALTE_TOURS := 0
const FEU := Vector2i(774, 1113)

## nom -> [œil, visée, champ vertical (degrés), heure, pierre rallumée, qui].
## Coordonnées du monde ; y de l'œil au-dessus du sol montré, ou de la mer.
const VUES := {
	"1_arrivee": [Vector3(831.0, 3.9, 1097.5), Vector3(824.0, 66.85, 1095.3), 42.0, 0.315, false, ["MAEL"]],
	"2_halte": [Vector3(780.5, 1.9, 1119.5), Vector3(772.5, 71.0, 1106.0), 42.0, 0.69, false, ["Ysolde"]],
	"3_nuit": [Vector3(783.0, 2.0, 1121.0), Vector3(776.5, 72.0, 1103.0), 46.0, 0.93, true, ["Ysolde"]],
	"4_mer": [Vector3(845.5, 3.0, 1142.5), Vector3(816.7, 62.8, 1114.7), 40.0, 0.36, true, ["Noam", "Ysolde"]],
	"5_colline": [Vector3(744.0, 14.5, 1008.0), Vector3(771.0, 85.0, 1044.0), 42.0, 0.335, true, []],
	"6_filon": [Vector3(817.4, 1.75, 1082.6), Vector3(803.0, 69.1, 1076.8), 40.0, 0.70, true, ["Mael"]],
}
const IMAGES_MESURE := 8
const ATTENTE_MAX := 500

var out := "/tmp"
var voulues := PackedStringArray()
var detail := false # --detail : triangles par famille (approché : boîtes dans le champ)
var essais: Array = []
var game: Node
var player: Player
var server: GameServer
var world: World
var shape: WorldShape
var _betes: Array[AnimalView] = []
var _prochain := 901
var _rallumee := false
var _gens := {} # nom -> numéro


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--vues="):
			voulues = a.trim_prefix("--vues=").split(",", false)
		elif a == "--detail":
			detail = true
		elif a.begins_with("--essai="):
			essais.append(a.trim_prefix("--essai=").split(":"))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var session: Node = root.get_node("Session")
	session.profile = NOM
	session._nickname = "Vues"
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	session.start_solo(NOM, GRAINE, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false})
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	while game.local_player == null:
		await process_frame
	player = game.local_player
	server = game.server
	world = game.world
	shape = world.shape
	while player.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	game.hud.visible = false
	game.animal_field.enabled = true
	game.animal_field.apply_quality(VisualSettings.quality())
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(false)
	player.camera_rig.names_shown = false
	player.avatar.visible = false # celle qui prend la photo ne fait pas d'ombre
	player.set_physics_process(false)
	player.interaction.process_mode = Node.PROCESS_MODE_DISABLED # pas de contour sur le bloc visé
	player.set_process_unhandled_input(false)
	print("ALLURE ", VisualSettings.allure().nom, " relief ", VisualSettings.relief(), " qualité ", VisualSettings.quality())
	await _preparer()
	for nom: String in VUES:
		if (voulues.is_empty() and essais.is_empty()) or voulues.has(nom):
			var v: Array = VUES[nom]
			if v[4]:
				rallumer(PIERRE)
			_montrer(v[5])
			await photo(nom, _pose(v[0]), v[1], v[2], v[3])
	_montrer(_gens.keys())
	for e: PackedStringArray in essais:
		var o := e[1].split_floats(",")
		var a := e[2].split_floats(",")
		await photo(e[0], _pose(Vector3(o[0], o[1], o[2])), Vector3(a[0], a[1], a[2]),
			float(e[3]) if e.size() > 3 else 52.0, float(e[4]) if e.size() > 4 else 0.4)
	game.free()
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	quit()


# --- La scène ----------------------------------------------------------------------

## Tout ce qui vit dans les cinq vues : la halte, les personnes, la bête, les
## radeaux, la pierre rallumée (par le serveur, à la troisième vue seulement).
func _preparer() -> void:
	# Le pays autour de l'anse d'abord : on ne bâtit que sur un sol chargé.
	player.global_position = Vector3(HALTE) + Vector3(8, 6, 8)
	root.disable_3d = true
	while not world.is_area_meshed(AABB(Vector3(HALTE) - Vector3(16, 12, 16), Vector3(48, 32, 48))):
		await process_frame
	root.disable_3d = false
	cabane(HALTE, HALTE_TOURS)
	world.apply_block_change(Vector3i(FEU.x, shape.surface_height(FEU.x, FEU.y), FEU.y), Blocks.CAMPFIRE)
	# Sur la plage : l'arrivant, son radeau tiré au bord. C'est lui qu'on retrouve
	# devant le filon (Mael) : la casse du pseudo ne change pas l'apparence.
	passeur("MAEL", 821.9, 1092.6, Vector3(PIERRE))
	radeau(901, 820.8, 1098.05, 0.88)
	# À la halte : quelqu'un près du feu, une bête qui broute à côté.
	passeur("Ysolde", FEU.x + 2.5, FEU.y + 0.3, Vector3(FEU.x + 0.5, 0, FEU.y + 0.5), "waystone:sit")
	bete("waystone:moss_deer", 777.0, 1103.0, 2.0, AnimalBrain.Activity.GRAZE)
	# Au bord du pré : quelqu'un devant un affleurement du filon, de dos.
	passeur("Mael", 813.4, 1081.3, Vector3(811.2, 0, 1079.2))
	# En mer : le barreur, cap sur l'anse.
	var barreur := passeur("Noam", 838.0, 1138.0, Vector3(PIERRE), "", Blocks.AIR, float(WS.SEA_LEVEL) + 0.4)
	radeau(902, 838.0, 1138.0, atan2(838.0 - PIERRE.x, 1138.0 - PIERRE.z), barreur)


## Hauteur du sol montré en (x, z), ou de la mer.
func sol(x: float, z: float) -> float:
	var h := float(shape.surface_height(floori(x), floori(z)))
	if VisualSettings.relief():
		h = ReliefMesh.surface_y(shape, x, z)
	return maxf(h, WS.SEA_LEVEL)


func _pose(p: Vector3) -> Vector3:
	return Vector3(p.x, sol(p.x, p.z) + p.y, p.z)


## Un Passeur debout en (x, z), tourné vers `vers` ; `emote` en boucle ou "".
func passeur(nom: String, x: float, z: float, vers: Vector3, emote := "", tient := Blocks.AIR, y := NAN) -> int:
	var p := Vector3(x, sol(x, z) if is_nan(y) else y, z)
	var id := _prochain
	_prochain += 1
	var e := {"id": id, "nickname": nom, "state": [id, p, atan2(p.x - vers.x, p.z - vers.z), 0.0, tient]}
	if emote != "":
		e["emote"] = emote
	game.receive_player_joined(e)
	(game.remote_players[id] as RemotePlayer).set_label_shown(false)
	_gens[nom] = id
	return id


## Seules ces personnes sont à l'image.
func _montrer(noms: Array) -> void:
	for nom: String in _gens:
		(game.remote_players[_gens[nom]] as RemotePlayer).visible = nom in noms


func bete(espece: String, x: float, z: float, cap: float, activite: int = AnimalBrain.Activity.REST) -> void:
	var v := AnimalView.new()
	var id := 60000 + _betes.size()
	v.setup(id, 1, espece, world)
	game.animal_field.add_child(v)
	game.animal_field.views[id] = v
	var s := AnimalSnapshot.State.new()
	s.net_id = id
	s.generation = 1
	s.pos = Vector3(x, shape.surface_height(floori(x), floori(z)), z)
	s.yaw = cap
	s.activity = activite
	v.set_state(s)
	v.age = -1.0e9 # jamais périmée : le gardien des bêtes dort
	_betes.append(v)


## Radeau montré en (x, z), avec ou sans quelqu'un à la barre.
func radeau(id: int, x: float, z: float, cap: float, barreur := 0) -> void:
	game.receive_vehicle_placed([id, Vector3(x, Raft.float_height(), z), cap, barreur, 1],
		{"kind": VehicleSave.KIND_RAFT, "owner_name": "Vues"})


## Cabane de blocs ordinaires, comme un joueur la poserait : sol, murs de
## planches, vitres, toit en marches (`o` : coin, `tours` : quarts de tour).
func cabane(o: Vector3i, tours: int) -> void:
	var pose := func(x: int, y: int, z: int, id: int) -> void:
		var q := Vector2i(x, z)
		for i in tours:
			q = Vector2i(-q.y, q.x)
		world.apply_block_change(o + Vector3i(q.x, y, q.y), id)
	for z in range(-1, 7):
		for x in range(-1, 8):
			for y in range(0, 7): # place nette
				pose.call(x, y, z, Blocks.AIR)
	for z in range(0, 7):
		for x in 7:
			if z == 6 and (x < 1 or x > 5):
				continue
			pose.call(x, -1, z, Blocks.PLANKS) # plancher et perron
			for y in range(-4, -1):
				var q := Vector2i(x, z)
				for i in tours:
					q = Vector2i(-q.y, q.x)
				var c := o + Vector3i(q.x, y, q.y)
				if world.get_block(c) == Blocks.AIR or world.get_block(c) == Blocks.WATER:
					world.apply_block_change(c, Blocks.CUT_STONE)
	for y in 3:
		for z in 6:
			for x in 7:
				if x > 0 and x < 6 and z > 0 and z < 5:
					continue
				var id := Blocks.PLANKS
				if z == 5 and x == 3 and y < 2:
					id = Blocks.AIR # porte
				elif y == 1 and ((z == 5 or z == 0) and (x == 1 or x == 5) or (x == 0 or x == 6) and (z == 2 or z == 3)):
					id = Blocks.GLASS
				pose.call(x, y, z, id)
	for x in 7: # toit : six rangs en marches, faîtière de deux
		for z in 6:
			var h: int = [3, 4, 5, 5, 4, 3][z]
			pose.call(x, h, z, Blocks.PLANKS)
			if x == 0 or x == 6:
				for y in range(3, h):
					pose.call(x, y, z, Blocks.PLANKS)
	pose.call(3, 2, 2, Blocks.LANTERN) # dedans, pendue
	pose.call(1, 0, 6, Blocks.LANTERN) # sur le perron


## Rallume la pierre du serveur la plus proche de `p`, par une vraie offrande
## (une seule fois).
func rallumer(p: Vector3i) -> void:
	if _rallumee:
		return
	_rallumee = true
	var s: Waystones.Stone = null
	for key: String in server.waystone_keeper.state.stones:
		var t: Waystones.Stone = server.waystone_keeper.state.stones[key]
		if Waystones.has_riddle(t):
			continue # elle ne prend pas d'offrande
		if s == null or t.pos.distance_squared_to(p) < s.pos.distance_squared_to(p):
			s = t
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	sp.inventory.add(Waystones.offering_id(s), s.amount)
	sp.position = Vector3(s.pos) + Vector3(2.5, 0.0, 0.5)
	var refus := server.handle_offer(WS.SERVER_PEER_ID, s.top())
	print("PIERRE ", s.key, " ", s.pos, " rallumée ", s.lit, " ", refus)


# --- La photo ----------------------------------------------------------------------

func photo(nom: String, oeil: Vector3, vers: Vector3, champ: float, heure: float) -> void:
	var t0 := Time.get_ticks_msec()
	player.global_position = oeil - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	var d := vers - oeil
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	player.camera.fov = champ
	server.set_world_time(heure)
	# Chargement sans dessin 3D (beaucoup plus court), puis la vraie image.
	root.disable_3d = true
	var n := 0
	while n < 30 or (n < ATTENTE_MAX * 10 and not _pret(vers)):
		await process_frame
		n += 1
		if Time.get_ticks_msec() - t0 > 90000:
			print("ATTENTION ", nom, " : chargement trop long")
			break
	root.disable_3d = false
	server.set_world_time(heure)
	if game.allure_data != null:
		game.allure_data.eveiller()
	for i in 6:
		await process_frame
	server.set_world_time(heure)
	var t1 := Time.get_ticks_usec()
	for i in IMAGES_MESURE:
		await process_frame
	var ms := (Time.get_ticks_usec() - t1) / 1000.0 / IMAGES_MESURE
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(nom + ".png"))
	var rid := root.get_viewport_rid()
	var info := func(sorte: int, quoi: int) -> int: return RenderingServer.viewport_get_render_info(rid, sorte, quoi)
	print("VUE %s : %.0f ms par image ; %d triangles vus, %d dans les ombres ; %d appels de dessin, %d dans les ombres ; luminance %.3f ; prête en %.0f s" % [
		nom, ms,
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		_luminance(img), (Time.get_ticks_msec() - t0) / 1000.0])
	if detail:
		_detailler()


## D'où viennent les triangles de l'image : par script du nœud qui les porte.
func _detailler() -> void:
	var camera := root.get_camera_3d()
	var plans := camera.get_frustum()
	var familles := {}
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var m: Mesh = null
		var fois := 1
		if g is MeshInstance3D:
			m = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
			var mm := (g as MultiMeshInstance3D).multimesh
			m = mm.mesh
			fois = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if m == null:
			continue
		var boite := g.global_transform * (g.custom_aabb if g.custom_aabb.has_volume() else g.get_aabb())
		var d := boite.get_center().distance_to(camera.global_position)
		if (g.visibility_range_end > 0.0 and d > g.visibility_range_end) or d < g.visibility_range_begin:
			continue
		var dedans := true
		for p in plans:
			dedans = dedans and p.distance_to(boite.get_support(-p.normal)) <= 0.0
		if not dedans:
			continue
		var t := 0
		for s in m.get_surface_count():
			var i: int = m.surface_get_array_index_len(s) if m is ArrayMesh else 0
			var sommets: int = m.surface_get_array_len(s) if m is ArrayMesh else 0
			t += (i if i > 0 else sommets) / 3
		var qui: Node = g
		while qui != null and qui.get_script() == null:
			qui = qui.get_parent()
		var cle: String = (qui.get_script() as Script).resource_path.get_file() if qui != null else "?"
		familles[cle] = familles.get(cle, 0) + t * fois
	var cles := familles.keys()
	cles.sort_custom(func(a: String, b: String) -> bool: return familles[a] > familles[b])
	var ligne := PackedStringArray()
	for c: String in cles:
		if familles[c] >= 500:
			ligne.append("%s %d" % [c, familles[c]])
	print("DETAIL ", ", ".join(ligne))


func _pret(vers: Vector3) -> bool:
	if not world.is_area_meshed(AABB(vers - Vector3(24, 8, 24), Vector3(48, 16, 48))):
		return false
	if game.surface_props != null and not game.surface_props.is_idle():
		return false
	if game.trails != null and not game.trails.is_idle():
		return false
	if not VisualSettings.allure().prete():
		return false
	return world.relief == null or (world.relief.is_idle() and game.forest.is_idle())


static func _luminance(img: Image) -> float:
	var petit := img.duplicate() as Image
	petit.convert(Image.FORMAT_RGB8)
	petit.resize(64, 36, Image.INTERPOLATE_LANCZOS)
	var s := 0.0
	for y in 36:
		for x in 64:
			s += petit.get_pixel(x, y).get_luminance()
	return s / (64.0 * 36.0)


func _vider(d: String) -> void:
	if not d.contains(NOM) or not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_vider(d.path_join(s))
	DirAccess.remove_absolute(d)
