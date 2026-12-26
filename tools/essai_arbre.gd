extends SceneTree
## Essai « l'arbre qu'on coupe » : un même arbre, vu à quatre blocs, de près et de
## loin, état par état.
##   godot --path . --resolution 1280x720 -s tools/essai_arbre.gd -- --out=DOSSIER
##     [--essences=rond,elance] [--etats=intact,bas,…] [--vues=4b,pres,loin] [--par-le-serveur]
## Imprime, état par état, la part de l'image de l'arbre qui n'est plus la même que
## l'arbre intact, et ce que coûte sa mise à jour.

const GRAINE := 183137
const NOM := "__arbres"
const AUTOUR := Vector2i(790, 1085)
const HEURE := 0.36
const ESSENCES := ["rond", "elance", "conifere", "saule", "parasol", "paroi"]
## nom -> [distance de l'œil, hauteur de l'œil, hauteur visée, champ]
const VUES := {
	"4b": [4.0, 1.62, 2.7, 80.0],
	"pres": [2.3, 1.62, 1.25, 80.0],
	"loin": [13.0, 1.62, 3.4, 50.0],
}

var out := "/tmp"
var essences := PackedStringArray(["rond"])
var etats := PackedStringArray(["intact", "bas", "milieu", "feuille", "feuilles10", "tronc"])
var vues := PackedStringArray(["4b"])
var abattre := false # --abattre : à coups de main, par le serveur, puis la chute
var hache := false # --hache
var ombres := false # --ombres : d'où vient l'ombre qu'un arbre taillé se fait
var ailleurs := PackedStringArray() # --ailleurs=herbe,pente,roche,sable : le sol, avant et après
var game: Node
var player: Player
var server: GameServer
var world: World
var shape: WorldShape


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--essences="):
			essences = a.trim_prefix("--essences=").split(",", false)
		elif a.begins_with("--etats="):
			etats = a.trim_prefix("--etats=").split(",", false) if a != "--etats=non" else PackedStringArray()
		elif a == "--abattre":
			abattre = true
		elif a.begins_with("--ailleurs="):
			ailleurs = a.trim_prefix("--ailleurs=").split(",", false)
		elif a == "--ombres":
			ombres = true
		elif a == "--hache":
			hache = true
		elif a.begins_with("--vues="):
			vues = a.trim_prefix("--vues=").split(",", false)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	await ouvrir()
	for nom in essences:
		var t := choisir(nom)
		if t == Vector4i.ZERO:
			print("PAS D'ARBRE ", nom)
			continue
		if ombres:
			await essai_ombres(nom, t)
		if not etats.is_empty():
			await suite(nom, t)
		if abattre:
			await abattage(nom, t)
	for nom in ailleurs:
		await terrain(nom)
	fermer()


func ouvrir() -> void:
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
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(false)
	player.camera_rig.names_shown = false
	player.avatar.visible = false
	player.set_physics_process(false)
	player.interaction.process_mode = Node.PROCESS_MODE_DISABLED
	player.set_process_unhandled_input(false)


func fermer() -> void:
	game.free()
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	quit()


func _vider(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_vider(d.path_join(s))
	DirAccess.remove_absolute(d)


# --- L'arbre ------------------------------------------------------------------------

func essence_de(t: Vector4i) -> String:
	if ForetView.vers_le_vide(shape, t.x, t.y) != Vector2i.ZERO:
		return "paroi"
	var h := WorldFeatures.hash2(WS.PROPS_SEED_SALT, t.x, t.y)
	return ESSENCES[VisualSettings.allure().essence(shape.column(t.x, t.y).y, h & 0xFFFF)]


## L'arbre de cette essence le mieux dégagé : sol plat, pas de voisin, une place à
## quatre et à treize blocs.
func choisir(nom: String) -> Vector4i:
	var best := Vector4i.ZERO
	var note := INF
	var portee := 26 if nom in ["rond", "elance"] else 60
	var c := Vector2i(WorldFeatures.cell_of(AUTOUR.x, WS.TREE_CELL), WorldFeatures.cell_of(AUTOUR.y, WS.TREE_CELL))
	for dz in range(-portee, portee + 1):
		for dx in range(-portee, portee + 1):
			var t := WorldFeatures.tree_cell(shape, c.x + dx, c.y + dz)
			if t.w == 0 or essence_de(t) != nom:
				continue
			var n := cote(t).z
			n += absf(t.w - t.z - 5) * 2.0 + Vector2(dx, dz).length() * 0.12
			if n < note:
				note = n
				best = t
	return best


## Le côté d'où regarder l'arbre : (x, z, gêne).
func cote(t: Vector4i) -> Vector3:
	var best := Vector3(0, 1, INF)
	for i in 12:
		var a := TAU * i / 12.0
		var d := Vector2(cos(a), sin(a))
		var gene := 0.0
		for k: float in [2.0, 4.0, 8.0, 13.0]:
			var q := Vector2(t.x + 0.5, t.y + 0.5) + d * k
			var h := shape.surface_height(floori(q.x), floori(q.y))
			gene += absf(h - t.z) * (1.5 if k < 9.0 else 0.6) + (20.0 if h <= WS.SEA_LEVEL else 0.0)
			for cz in range(-1, 2):
				for cx in range(-1, 2):
					var v := WorldFeatures.tree_cell(shape, WorldFeatures.cell_of(floori(q.x), WS.TREE_CELL) + cx,
						WorldFeatures.cell_of(floori(q.y), WS.TREE_CELL) + cz)
					if v.w != 0 and v != t and Vector2(v.x + 0.5, v.y + 0.5).distance_to(q) < 4.0:
						gene += 3.0
		# Dos au soleil du matin (il est au sud-est à cette heure).
		gene += (1.0 - d.dot(Vector2(0.8, 0.6))) * 1.2
		if gene < best.z:
			best = Vector3(d.x, d.y, gene)
	return best


func troncs(t: Vector4i) -> Array[Vector3i]:
	var a: Array[Vector3i] = []
	for y in range(t.z, t.w):
		a.append(Vector3i(t.x, y, t.y))
	return a


## Les feuilles de l'arbre, de la plus proche à la plus loin de `oeil`.
func feuilles(t: Vector4i, oeil: Vector3) -> Array[Vector3i]:
	var a := ForetView.blocs_de(shape, t).filter(func(p: Vector3i) -> bool: return not (p.x == t.x and p.z == t.y and p.y < t.w))
	a.sort_custom(func(p: Vector3i, q: Vector3i) -> bool:
		return oeil.distance_squared_to(Vector3(p) + Vector3.ONE * 0.5) < oeil.distance_squared_to(Vector3(q) + Vector3.ONE * 0.5))
	return a


## Blocs ôtés dans cet état.
func otes(etat: String, t: Vector4i, oeil: Vector3) -> Array[Vector3i]:
	var tr := troncs(t)
	match etat:
		"bas": return [tr[0]]
		"milieu": return [tr[2]]
		"yeux": return [tr[1]]
		"cabane": return [tr[1]]
		"deux": return [tr[1], tr[2]]
		"haut1": return [tr[-1]]
		"haut2": return [tr[-1], tr[-2]]
		"haut3": return [tr[-1], tr[-2], tr[-3]]
		"feuille": return feuilles(t, oeil).slice(0, 1)
		"feuilles10": return feuilles(t, oeil).slice(0, 10)
		"feuilles25": return feuilles(t, oeil).slice(0, 25)
		"tronc": return tr
		"souche", "pousse1", "pousse2":
			var a := ForetView.blocs_de(shape, t)
			a.erase(tr[0])
			return a
	return []


func suite(nom: String, t: Vector4i) -> void:
	var c := cote(t)
	var cellule := Vector2i(WorldFeatures.cell_of(t.x, WS.TREE_CELL), WorldFeatures.cell_of(t.y, WS.TREE_CELL))
	print("ARBRE %s %s contrée %d, gêne %.1f" % [nom, t, shape.column(t.x, t.y).y, c.z])
	for v in vues:
		var p: Array = VUES[v]
		var pied := Vector3(t.x + 0.5, t.z, t.y + 0.5)
		var oeil := pied + Vector3(c.x, 0, c.y) * float(p[0])
		oeil.y = maxf(ReliefMesh.surface_y(shape, oeil.x, oeil.z), t.z - 1.0) + float(p[1])
		await poser(oeil, pied + Vector3.UP * float(p[2]), p[3])
		var avant: Image
		for e in etats:
			var liste := otes(e, t, oeil)
			var poses: Array[Vector3i] = []
			if e == "cabane":
				poses = portes(t)
			for b in poses:
				world.apply_block_change(b, Blocks.PLANKS)
			if e.begins_with("pousse"):
				game.forest.pousses[cellule] = int(e.trim_prefix("pousse"))
			var t0 := Time.get_ticks_usec()
			for b in liste:
				world.apply_block_change(b, Blocks.AIR)
			var n := await calme()
			if "usec_taille" in game.forest and not liste.is_empty():
				print("TAILLÉ en %.1f ms, triangles %s" % [game.forest.usec_taille / 1000.0, triangles(cellule)])
			var img := await photo("%s_%s_%s" % [nom, v, e])
			if avant == null:
				avant = img
			print("ETAT %s %s %s : %d blocs ôtés, %d entrées, dessin refait en %d images (%.0f ms), image changée à %.1f %%" % [
				nom, v, e, liste.size(), nombre_entrees(t), n, (Time.get_ticks_usec() - t0) / 1000.0, 100.0 * change(avant, img)])
			if "pousses" in game.forest:
				game.forest.pousses.erase(cellule)
			for b in liste + poses:
				world.apply_block_change(b, shape.block_at(b.x, b.y, b.z))
			await calme()


## Triangles d'un arbre taillé : [de près, de loin, son ombre], et ceux de l'arbre entier.
func triangles(c: Vector2i) -> Array:
	var f: ForetView = game.forest
	var out := []
	for m: MultiMeshInstance3D in f._tailles[c]["node"].get_children():
		out.append((m.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
	var t := WorldFeatures.tree_cell(shape, c.x, c.y)
	var cle: int = ForetView.pose_de(shape, f.allure, t, f.buissons)[0]
	var entier := []
	for rang in 3:
		entier.append((f.tableaux_de(cle, rang)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
	return [out, entier]


## Un petit plancher autour du tronc, et une échelle de planches.
func portes(t: Vector4i) -> Array[Vector3i]:
	var a: Array[Vector3i] = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if dx != 0 or dz != 0:
				a.append(Vector3i(t.x + dx, t.z + 2, t.y + dz))
	return a


func essai_ombres(nom: String, t: Vector4i) -> void:
	var c := cote(t)
	var pied := Vector3(t.x + 0.5, t.z, t.y + 0.5)
	var oeil := pied + Vector3(c.x, 0, c.y) * 6.0
	oeil.y = ReliefMesh.surface_y(shape, oeil.x, oeil.z) + 1.6
	await poser(oeil, pied + Vector3.UP * 2.0, 70.0)
	var cellule := Vector2i(WorldFeatures.cell_of(t.x, WS.TREE_CELL), WorldFeatures.cell_of(t.y, WS.TREE_CELL))
	var f: ForetView = game.forest
	await photo("o_%s_intact" % nom)
	for tour in 3:
		var liste := otes("haut2", t, oeil)
		for b in liste:
			world.apply_block_change(b, Blocks.AIR)
		await calme()
		await photo("o_%s_%d_a" % [nom, tour])
		for m: GeometryInstance3D in f._tailles[cellule]["node"].get_children():
			print("OMBRES %s %d : %s visible %s ombre %d de %.0f à %.0f aabb %s" % [nom, tour, m.name, m.visible, m.cast_shadow, m.visibility_range_begin, m.visibility_range_end, m.get_aabb()])
		await create_timer(1.0).timeout
		await photo("o_%s_%d_b" % [nom, tour])
		var ombre: GeometryInstance3D = f._tailles[cellule]["node"].get_child(2)
		ombre.visible = false
		await photo("o_%s_%d_c_sans" % [nom, tour])
		ombre.visible = true
		await photo("o_%s_%d_d" % [nom, tour])
		for b in liste:
			world.apply_block_change(b, shape.block_at(b.x, b.y, b.z))
		await calme()
		await photo("o_%s_%d_e_remis" % [nom, tour])
		print("OMBRES tailles %d, enfants %d" % [f._tailles.size(), f.get_child_count()])


## Le vrai chemin : des coups par le serveur, une image par coup, puis la chute en
## huit images, vue de côté ; quelqu'un la donne.
func abattage(nom: String, t: Vector4i) -> void:
	var c := cote(t)
	var pied := Vector3(t.x + 0.5, t.z, t.y + 0.5)
	var ici := pied + Vector3(c.x, 0, c.y) * 2.4
	ici.y = ReliefMesh.surface_y(shape, ici.x, ici.z)
	var qui := 950
	game.receive_player_joined({"id": qui, "nickname": "Mael", "state": [qui, ici, atan2(ici.x - pied.x, ici.z - pied.z), 0.0, Blocks.AIR]})
	(game.remote_players[qui] as RemotePlayer).set_label_shown(false)
	# De côté, là où le sol gêne le moins.
	var a := Vector3(-c.y, 0, c.x)
	var ha := absf(ReliefMesh.surface_y(shape, pied.x + a.x * 10, pied.z + a.z * 10) - t.z)
	var hb := absf(ReliefMesh.surface_y(shape, pied.x - a.x * 10, pied.z - a.z * 10) - t.z)
	if hb < ha:
		a = -a
	var vise := pied - Vector3(c.x, 0, c.y) * 1.6 + Vector3.UP * 2.3
	var oeil := vise + a * 10.5
	oeil.y = maxf(ReliefMesh.surface_y(shape, oeil.x, oeil.z), t.z - 2.0) + 1.9
	await poser(oeil, vise, 52.0)
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	if hache:
		sp.inventory.add_item("waystone:axe")
	var avant := sp.inventory.get_count(Blocks.LOG)
	var n := 0
	while n < 9:
		sp.position = ici
		var debout := world.get_block(Vector3i(t.x, t.z + 1, t.y)) == Blocks.LOG
		if not debout:
			break
		n += 1
		await photo("%s_coup%d" % [nom, n - 1])
		sp.position = ici
		var t0 := Time.get_ticks_usec()
		var refus := server.handle_break(WS.SERVER_PEER_ID, Vector3i(t.x, t.z + 1, t.y))
		var t1 := Time.get_ticks_usec()
		print("COUP %s %d : %.1f ms chez le serveur, refus « %s », %d rondins de plus, %d feuillages, %d entrées" % [nom, n, (t1 - t0) / 1000.0, refus,
			sp.inventory.get_count(Blocks.LOG) - avant, sp.inventory.get_count(Blocks.LEAVES), nombre_entrees(t)])
	var chute: ArbreChute = null
	for k in game.forest.get_children():
		if k is ArbreChute:
			chute = k
	if chute == null:
		print("PAS DE CHUTE")
		return
	chute.set_process(false)
	await calme()
	print("ARBRE TAILLÉ en %.1f ms" % (game.forest.usec_taille / 1000.0))
	var temps := [0.60, 1.15, 1.50, 99.0, 0.40, 0.80, 1.20, 1.90]
	for i in temps.size():
		if i < 4: # jusqu'au choc
			while chute._choc < 0.0 and chute.temps < temps[i]:
				chute.avancer(1.0 / 60.0)
		else:
			while chute.temps - chute._choc < temps[i]:
				chute.avancer(1.0 / 60.0)
		await photo("%s_chute%d" % [nom, i + 1])
		print("CHUTE %d : %.2f s, angle %.0f°, choc %.2f" % [i + 1, chute.temps, rad_to_deg(chute.angle), chute._choc])
	chute.queue_free()
	await photo("%s_chute9_souche" % nom)
	game.receive_player_left(qui)


## Le sol qu'on creuse ou qu'on charge : avant, un bloc ôté, trois ôtés, un posé.
func terrain(nom: String) -> void:
	var ou := Vector3i.ZERO
	var vers := Vector2i.ZERO
	var note := INF
	for dz in range(-90, 91, 2):
		for dx in range(-90, 91, 2):
			var x := AUTOUR.x + dx
			var z := AUTOUR.y + dz
			var c := shape.column(x, z)
			if c.x <= WS.SEA_LEVEL + 1 or not world.edits.get_raw_block(Vector3i(x, c.x - 1, z)) < 0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var h1 := shape.surface_height(x + d.x, z + d.y)
				var h3 := shape.surface_height(x + d.x * 3, z + d.y * 3)
				var b3 := shape.surface_height(x - d.x * 3, z - d.y * 3)
				var bloc := shape.block_at(x, c.x - 1, z)
				var g := INF
				match nom:
					"herbe": g = absf(h3 - c.x) + absf(b3 - c.x) + (0.0 if bloc == Blocks.GRASS else 50.0)
					"sable": g = absf(h3 - c.x) + (0.0 if bloc == Blocks.SAND else 50.0)
					"pente": g = absf(c.x - h3 - 2) + absf(b3 - c.x - 2) + (0.0 if bloc == Blocks.GRASS else 50.0)
					"roche": g = absf(c.x - h1 - 3) + absf(c.x - h3 - 4) + (0.0 if bloc == Blocks.STONE else 50.0)
				for cz in range(-1, 2):
					for cx in range(-1, 2):
						var v := WorldFeatures.tree_cell(shape, WorldFeatures.cell_of(x, WS.TREE_CELL) + cx, WorldFeatures.cell_of(z, WS.TREE_CELL) + cz)
						g += 6.0 if v.w != 0 else 0.0
				g += Vector2(dx, dz).length() * 0.02
				if g < note:
					note = g
					ou = Vector3i(x, c.x - 1, z)
					vers = d
	if nom == "roche":
		ou.y -= 1 # dans la paroi, à hauteur d'œil
	print("SOL %s %s vers %s, note %.1f, bloc %d" % [nom, ou, vers, note, world.get_block(ou)])
	var vise := Vector3(ou) + Vector3(0.5, 0.7, 0.5)
	var oeil := vise + Vector3(vers.x, 0, vers.y) * 3.4 + Vector3(vers.y, 0, -vers.x) * 1.2
	oeil.y = maxf(ReliefMesh.surface_y(shape, oeil.x, oeil.z), WS.SEA_LEVEL) + 1.62
	if nom == "roche":
		oeil.y = maxf(oeil.y, ou.y + 0.6)
	await poser(oeil, vise, 80.0)
	var avant := await photo("%s_0" % nom)
	var fait: Array[Vector3i] = []
	for e: Array in [["1_pris", [Vector3i.ZERO], Blocks.AIR], ["2_trois", [Vector3i(vers.y, 0, -vers.x), Vector3i(-vers.y, 0, vers.x)], Blocks.AIR]]:
		for b: Vector3i in e[1]:
			world.apply_block_change(ou + b, e[2])
			fait.append(ou + b)
		await calme()
		var img := await photo("%s_%s" % [nom, e[0]])
		print("SOL %s %s : image changée à %.1f %%" % [nom, e[0], 100.0 * change(avant, img)])
	for b in fait:
		world.apply_block_change(b, shape.block_at(b.x, b.y, b.z))
	var dessus := ou + (Vector3i.UP if nom != "roche" else Vector3i(vers.x, 0, vers.y))
	for id: int in [Blocks.DIRT, Blocks.LOG, Blocks.LEAVES]:
		world.apply_block_change(dessus, id)
		await calme()
		var img := await photo("%s_pose_%d" % [nom, id])
		print("SOL %s posé %d : image changée à %.1f %%" % [nom, id, 100.0 * change(avant, img)])
	world.apply_block_change(dessus, Blocks.AIR)


func nombre_entrees(t: Vector4i) -> int:
	var n := 0
	for p in ForetView.blocs_de(shape, t):
		n += int(world.edits.get_raw_block(p) >= 0)
	return n


# --- La photo -----------------------------------------------------------------------

func poser(oeil: Vector3, vers: Vector3, champ: float) -> void:
	player.global_position = oeil - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	var d := vers - oeil
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	player.camera.fov = champ
	server.set_world_time(HEURE)
	root.disable_3d = true
	var t0 := Time.get_ticks_msec()
	var n := 0
	while n < 30 or Time.get_ticks_msec() - t0 < 90000 and not pret(vers):
		await process_frame
		n += 1
	root.disable_3d = false
	if game.allure_data != null:
		game.allure_data.eveiller()
	for i in 4:
		await process_frame


func pret(vers: Vector3) -> bool:
	return world.relief.is_idle() and world.relief.forest.is_idle() and world.relief.shown_part() > 0.6 \
		and world.relief.is_ready_at(vers) and world.relief.forest.avancement() > 0.6


## Attend que le dessin suive le monde ; rend le nombre d'images qu'il a fallu.
func calme() -> int:
	var n := 0
	while n < 3 or (n < 400 and not (world.relief.is_idle() and world.relief.forest.is_idle())):
		await process_frame
		n += 1
	return n


func photo(nom: String) -> Image:
	server.set_world_time(HEURE)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(nom + ".png"))
	return img


## Part des points de l'image nettement changés.
static func change(a: Image, b: Image) -> float:
	var n := 0
	var m := 0
	for y in range(0, a.get_height(), 4):
		for x in range(0, a.get_width(), 4):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			m += 1
			n += int(absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.18)
	return float(n) / m
