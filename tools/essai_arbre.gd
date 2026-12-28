extends SceneTree
## L'arbre qu'on coupe, vu d'où l'on est quand on le coupe :
##   godot --path . --resolution 1280x720 -s tools/essai_arbre.gd -- --out=DOSSIER
##     [--essences=rond,elance,conifere,saule,parasol,paroi] [--heures=jour,soir,nuit]
##     [--etats=intact,haut1,feuille,…]  un état après l'autre (otes) ; --etats=non : aucun
##     [--vues=4b,oeil,pres,loin]        d'où on les regarde
##     [--abattre]  à coups de main, par le serveur : une image par coup, la chute, la souche
##     [--hache]    la même chose, une hache dans le sac
##     [--chute=cote,oeil]  d'où l'on regarde la chute : de côté, ou des yeux de qui frappe
##     [--film]     la chute en trente images
##     [--rondins=6]  un tronc de cette hauteur, s'il y en a un (4 à 6 ; 5 d'office)
##     [--mesure=16]  le temps pris au fil principal, sur seize arbres abattus à la suite
##     [--repousse=entier,jour0,jour1,jour2,jour3]  ce qui repousse de la souche, jour après jour,
##                  de l'arbre entier à l'arbre rendu ; pousse : il grandit, en sept images, puis
##                  sa région le reprend
##     [--sur=planche,lanterne,rondin]  la souche et ses tiges, ceci posé dessus (avec --repousse)
##     [--sol=pre,pente]  où est l'arbre (avec --repousse)
##     [--souches=50]  ce que coûtent cinquante souches qui repoussent, toutes en vue
## Imprime la part de l'image qui n'est plus la même que juste avant, et le pire passage
## d'affilée sur le fil principal (Entames.pire).

const GRAINE := 183137
const NOM := "__arbres"
const AUTOUR := Vector2i(790, 1085)
const HEURES := {"jour": 0.36, "soir": 0.725, "nuit": 0.93}
const ESSENCES := ["rond", "elance", "conifere", "saule", "parasol", "paroi"]
## nom -> [distance de l'œil, hauteur de l'œil, hauteur visée, champ]
const VUES := {
	"4b": [4.0, 1.62, 2.7, 80.0],
	"oeil": [2.7, 1.62, 1.35, 80.0],
	"pres": [1.9, 1.62, 1.0, 80.0],
	"loin": [13.0, 1.62, 3.4, 50.0],
	"r4": [4.0, 1.62, 1.75, 80.0],
	"r13": [13.0, 1.62, 2.4, 50.0],
	"r10": [10.0, 1.62, 3.2, 50.0],
	"r14": [14.0, 1.62, 4.3, 50.0],
}
const JOURS := 5 # le monde en est là quand une souche repousse : l'arbre est tombé avant

var out := "/tmp"
var essences := PackedStringArray(["rond"])
var heures := PackedStringArray(["jour"])
var etats := PackedStringArray(["intact", "haut1", "haut2", "haut3", "feuille", "feuilles10", "souche"])
var vues := PackedStringArray(["4b"])
var chutes := PackedStringArray(["cote"])
var abattre := false
var hache := false
var film := false
var mesure := 0
var repousse := PackedStringArray()
var sur := PackedStringArray()
var sols := PackedStringArray(["pre"])
var souches := 0
var rondins := 5
var heure := 0.36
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
		elif a.begins_with("--heures="):
			heures = a.trim_prefix("--heures=").split(",", false)
		elif a.begins_with("--etats="):
			etats = a.trim_prefix("--etats=").split(",", false) if a != "--etats=non" else PackedStringArray()
		elif a.begins_with("--vues="):
			vues = a.trim_prefix("--vues=").split(",", false)
		elif a.begins_with("--chute="):
			chutes = a.trim_prefix("--chute=").split(",", false)
		elif a == "--abattre":
			abattre = true
		elif a == "--hache":
			hache = true
		elif a == "--film":
			film = true
		elif a.begins_with("--mesure="):
			mesure = int(a.trim_prefix("--mesure="))
		elif a.begins_with("--repousse="):
			repousse = a.trim_prefix("--repousse=").split(",", false)
		elif a.begins_with("--sur="):
			sur = a.trim_prefix("--sur=").split(",", false)
		elif a.begins_with("--sol="):
			sols = a.trim_prefix("--sol=").split(",", false)
		elif a.begins_with("--souches="):
			souches = int(a.trim_prefix("--souches="))
		elif a.begins_with("--rondins="):
			rondins = int(a.trim_prefix("--rondins="))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	if essences == PackedStringArray(["parasol"]):
		tout_parasol()
	await ouvrir()
	for sol in sols if not repousse.is_empty() else PackedStringArray():
		for nom in essences:
			var t := choisir(nom, sol == "pente")
			if t == Vector4i.ZERO:
				print("PAS D'ARBRE ", nom, " ", sol)
				continue
			for h in heures:
				heure = JOURS + float(HEURES[h])
				await repousser("%s_%s_%s" % [nom, sol, h], t)
	for nom in essences if repousse.is_empty() and souches == 0 else PackedStringArray():
		var t := choisir(nom)
		if t == Vector4i.ZERO:
			print("PAS D'ARBRE ", nom)
			continue
		for h in heures:
			heure = HEURES[h]
			if not etats.is_empty():
				await suite("%s_%s" % [nom, h], t)
			if abattre:
				for d in chutes:
					await abattage("%s_%s" % [nom, h], t, d)
	if mesure > 0:
		await mesurer(mesure)
	if souches > 0:
		await cinquante(souches)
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


## Le parasol est l'arbre des plages, et le relief d'aujourd'hui n'y met que du sable : il n'en
## pousse nulle part. Demandé seul, tous les arbres du pays prennent sa forme.
func tout_parasol() -> void:
	var a := GDScript.new()
	a.source_code = "extends \"res://client/allure/peint/allure.gd\"\n\n\nfunc essence(_contree: int, _hasard: int) -> int:\n\treturn ArbreMesh.Essence.PARASOL\n"
	a.reload()
	VisualSettings.allure() # le réglage est lu
	VisualSettings._allure = a.new()
	VisualSettings._allure.nom = WS.ALLURE_DEFAULT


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
## quatre et à treize blocs. `pente` : au contraire, sur un sol qui monte de trois blocs.
func choisir(nom: String, pente := false) -> Vector4i:
	var best := Vector4i.ZERO
	var note := INF
	var portee := 60 if nom in ["conifere", "saule"] else 26
	var c := Vector2i(WorldFeatures.cell_of(AUTOUR.x, WS.TREE_CELL), WorldFeatures.cell_of(AUTOUR.y, WS.TREE_CELL))
	for dz in range(-portee, portee + 1):
		for dx in range(-portee, portee + 1):
			var t := WorldFeatures.tree_cell(shape, c.x + dx, c.y + dz)
			if t.w == 0 or essence_de(t) != nom:
				continue
			var n := cote(t).z
			if pente:
				var d := Vector2(shape.surface_height(t.x + 2, t.y) - shape.surface_height(t.x - 2, t.y), shape.surface_height(t.x, t.y + 2) - shape.surface_height(t.x, t.y - 2))
				n = n * 0.25 + absf(d.length() - 3.0) * 12.0
			n += absf(t.w - t.z - rondins) * 2.0 + Vector2(dx, dz).length() * 0.12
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
		"haut1", "haut2", "haut3": # autant de coups, tant qu'il tient debout
			tr.reverse()
			return tr.slice(0, mini(int(etat.right(1)), tr.size() - 2))
		"feuille": return feuilles(t, oeil).slice(0, 1)
		"feuilles10": return feuilles(t, oeil).slice(0, 10)
		"feuilles25": return feuilles(t, oeil).slice(0, 25)
		"tronc": return tr
		"souche":
			var a := ForetView.blocs_de(shape, t)
			a.erase(tr[0])
			return a
	return []


static func cellule_de(t: Vector4i) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(t.x, WS.TREE_CELL), WorldFeatures.cell_of(t.y, WS.TREE_CELL))


func suite(nom: String, t: Vector4i) -> void:
	var c := cote(t)
	var foret: ForetView = game.forest
	print("ARBRE %s %s contrée %d, gêne %.1f" % [nom, t, shape.column(t.x, t.y).y, c.z])
	for v in vues:
		var p: Array = VUES[v]
		var pied := Vector3(t.x + 0.5, t.z, t.y + 0.5)
		var oeil := pied + Vector3(c.x, 0, c.y) * float(p[0])
		oeil.y = maxf(ReliefMesh.surface_y(shape, oeil.x, oeil.z), t.z - 1.0) + float(p[1])
		await poser(oeil, pied + Vector3.UP * float(p[2]), p[3])
		var avant: Image
		await temoin("%s %s" % [nom, v])
		for e in etats:
			var liste := otes(e, t, oeil)
			var poses: Array[Vector3i] = []
			if e == "cabane":
				poses = portes(t)
			foret.entames.pire = 0
			if e.begins_with("haut") or e == "souche":
				# Un peu de côté, comme on frappe : l'encoche se voit de trois quarts.
				foret.frapper(cellule_de(t), posmod(Felling.side(t, oeil) + 1, Felling.WAYS))
			for b in poses:
				world.apply_block_change(b, Blocks.PLANKS)
			for b in liste:
				world.apply_block_change(b, Blocks.AIR)
			var n := await calme()
			await create_timer(4.0 if e.begins_with("haut") or e == "souche" else 0.1).timeout # plus un copeau
			var img := await photo("%s_%s_%s" % [nom, v, e])
			if avant == null:
				avant = img
			print("ETAT %s %s %s : %d blocs ôtés, dessin refait en %d images, au pire %.1f ms d'affilée, image changée à %.1f %%" % [
				nom, v, e, liste.size(), n, foret.entames.pire / 1000.0, 100.0 * change(avant, img)])
			for b in liste + poses:
				world.apply_block_change(b, shape.block_at(b.x, b.y, b.z))
			await calme()


## Une souche qui repousse, jour après jour, puis l'arbre rendu qui grandit.
func repousser(nom: String, t: Vector4i) -> void:
	var c := cote(t)
	var foret: ForetView = game.forest
	var r := foret.repousses
	var cellule := cellule_de(t)
	var pied := Vector3(t.x + 0.5, t.z, t.y + 0.5)
	print("ARBRE %s %s" % [nom, t])
	for v in vues:
		var p: Array = VUES[v]
		var oeil := pied + Vector3(c.x, 0, c.y) * float(p[0])
		oeil.y = maxf(ReliefMesh.surface_y(shape, oeil.x, oeil.z), t.z - 1.0) + float(p[1])
		await poser(oeil, pied + Vector3.UP * float(p[2]), p[3])
		if "entier" in repousse:
			await calme()
			await photo("%s_%s_entier" % [nom, v])
		foret.frapper(cellule, posmod(Felling.side(t, oeil) + 1, Felling.WAYS))
		var ote := otes("souche", t, oeil)
		for b in ote:
			world.apply_block_change(b, Blocks.AIR)
		await calme()
		await create_timer(3.0).timeout
		for e in repousse:
			if e.begins_with("jour") and int(e.right(1)) < WS.GROVE_BACK_DAYS:
				r.souche(cellule, r.aujourdhui - int(e.right(1)))
				await calme()
				await photo("%s_%s_%s" % [nom, v, e])
		for chose in sur:
			var ou := Vector3i(t.x, t.z + 1, t.y)
			world.apply_block_change(ou, {"planche": Blocks.PLANKS, "lanterne": Blocks.LANTERN, "rondin": Blocks.LOG}[chose])
			r.souche(cellule, r.aujourdhui - 1)
			await calme()
			await photo("%s_%s_sur_%s" % [nom, v, chose])
			world.apply_block_change(ou, Blocks.AIR)
			await calme()
		if "pousse" in repousse:
			r.souche(cellule, r.aujourdhui - 2)
			await calme()
			Engine.time_scale = 0.0 # ni vent ni nuages : ce qui change, c'est l'arbre
			var avant := await photo("%s_%s_p0" % [nom, v])
			for b in ote:
				world.apply_block_change(b, shape.block_at(b.x, b.y, b.z))
			game.receive_tree_back([cellule.x, cellule.y])
			while not r._pousses.has(cellule):
				await process_frame
			r.set_process(false)
			var parts := []
			for k in 7:
				r._pousses[cellule]["temps"] = 0.0
				r._pousses[cellule]["attend"] = Repousses.PATIENCE # on est là, on le voit
				r._grandir(WS.GROVE_GROW_SECONDS * minf(k / 6.0, 0.999))
				var img := await photo("%s_%s_p%d" % [nom, v, k + 1])
				parts.append("%.1f" % (100.0 * change(avant, img)))
				avant = img
			r._grandir(WS.GROVE_GROW_SECONDS)
			var fini := await photo("%s_%s_p8" % [nom, v])
			r.set_process(true)
			foret.presse = true # le temps est arrêté : ce qui attend un moment de calme n'attend pas
			await calme()
			foret.presse = false
			var rentre := await photo("%s_%s_p9" % [nom, v])
			print("POUSSE %s %s : image changée, d'une étape à l'autre, à %s %% ; à la fin %.2f %%, rendu à sa région %.2f %% ; au pire %.1f ms d'affilée (repousses), %.1f (entames)" % [nom, v,
				parts, 100.0 * change(avant, fini), 100.0 * change(fini, rentre), r.pire / 1000.0, foret.entames.pire / 1000.0])
			Engine.time_scale = 1.0
		else:
			r.souche(cellule, 0)
			await calme()
			for b in ote:
				world.apply_block_change(b, shape.block_at(b.x, b.y, b.z))
			await calme()
			if "jour3" in repousse:
				await photo("%s_%s_jour3" % [nom, v])


## Ce que coûtent `n` souches qui repoussent, toutes en vue : dessins et triangles de l'image,
## fil principal quand elles changent d'état, et ce qui se réécrit quand on ne bouge pas.
func cinquante(n: int) -> void:
	var foret: ForetView = game.forest
	var r := foret.repousses
	heure = JOURS + 0.36
	# Là où elles sont le plus serrées : tout se voit de près.
	var tous: Array[Vector4i] = []
	var c := cellule_de(choisir("rond"))
	for dz in range(-24, 25):
		for dx in range(-24, 25):
			var t := WorldFeatures.tree_cell(shape, c.x + dx, c.y + dz)
			if t.w != 0:
				tous.append(t)
	var ecart := func(a: Vector4i, b: Vector4i) -> float: return Vector2(a.x - b.x, a.y - b.y).length()
	var ici := tous[0]
	var serre := INF
	for t in tous:
		var loins := PackedFloat32Array()
		for o in tous:
			loins.append(ecart.call(o, t))
		loins.sort()
		if loins.size() >= n and loins[n - 1] < serre:
			serre = loins[n - 1]
			ici = t
	tous.sort_custom(func(a: Vector4i, b: Vector4i) -> bool: return ecart.call(a, ici) < ecart.call(b, ici))
	var liste := tous.slice(0, n)
	var loin := 0.0
	for t in liste:
		loin = maxf(loin, Vector2(t.x - ici.x, t.y - ici.y).length())
	var pied := Vector3(ici.x + 0.5, ici.z, ici.y + 0.5)
	var oeil := pied + Vector3(0, 0, loin + 3.0)
	oeil.y = maxf(ReliefMesh.surface_y(shape, oeil.x, oeil.z), pied.y) + 6.0
	await poser(oeil, pied, 80.0)
	await compter("%d arbres entiers, jusqu'à %.0f blocs" % [liste.size(), loin])
	for t in liste:
		for b in otes("souche", t, oeil):
			world.apply_block_change(b, Blocks.AIR)
	await calme()
	await create_timer(1.0).timeout
	await calme()
	await compter("les souches seules")
	for jours: int in [1, 2]:
		r.pire = 0
		foret.entames.pire = 0
		var t0 := Time.get_ticks_msec()
		for t in liste:
			r.souche(cellule_de(t), r.aujourdhui - jours)
		var images := await calme()
		var dt := Time.get_ticks_msec() - t0
		await compter("%d jour(s) après" % jours)
		var avant := r.ecrits
		for i in 60:
			await process_frame
		print("SOUCHES %d, %d jour(s) : au pire %.1f ms d'affilée (repousses), %.1f (entames), montrées en %d images (%d ms) ; %d maillages réécrits en 60 images sans bouger" % [
			liste.size(), jours, r.pire / 1000.0, foret.entames.pire / 1000.0, images, dt, r.ecrits - avant])


func compter(quoi: String) -> void:
	await photo("souches_" + quoi.left(12).replace(" ", "_"))
	var lots: int = game.forest.repousses._lots.values().filter(func(x: Array) -> bool: return not (x[1] as Array).is_empty()).size()
	print("IMAGE %s : %d dessins, %d triangles, dont %d dessins de repousses" % [quoi, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), lots])


## Ce que le vent change à lui seul dans l'image, d'une photo à l'autre : à ôter des parts
## changées par un coup.
func temoin(nom: String) -> void:
	var a := await photo("temoin")
	await create_timer(4.0).timeout
	print("TEMOIN %s : image changée à %.1f %% sans que rien ne soit frappé" % [nom, 100.0 * change(a, await photo("temoin"))])


## Le temps pris d'affilée au fil principal, coup par coup puis pendant la chute, sur `n`
## arbres de la forêt abattus l'un après l'autre par le serveur.
func mesurer(n: int) -> void:
	var foret: ForetView = game.forest
	var ici := choisir("conifere")
	var pied := Vector3(ici.x + 0.5, ici.z, ici.y + 0.5)
	await poser(pied + Vector3(3, 2, 3), pied, 80.0)
	root.disable_3d = true
	Engine.time_scale = 6.0 # les copeaux et la chute, vite
	var liste: Array[Vector4i] = []
	var c := cellule_de(ici)
	for dz in range(-5, 6):
		for dx in range(-5, 6):
			var t := WorldFeatures.tree_cell(shape, c.x + dx, c.y + dz)
			if t.w != 0:
				liste.append(t)
	liste.sort_custom(func(a: Vector4i, b: Vector4i) -> bool: return Vector2(a.x - ici.x, a.y - ici.y).length() < Vector2(b.x - ici.x, b.y - ici.y).length())
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var coups: Array[float] = []
	var chutes_: Array[float] = []
	for t in liste.slice(0, n):
		var milieu := Vector3i(t.x, t.z + 1, t.y)
		for k in 9:
			sp.position = Vector3(t.x + 0.5, t.z, t.y + 2.9)
			foret.entames.pire = 0
			server.handle_break(WS.SERVER_PEER_ID, milieu)
			var tombe := world.get_block(milieu) != Blocks.LOG
			await calme()
			while foret.entames.copeaux.visible or foret.entames.get_children().any(func(x: Node) -> bool: return x is ArbreChute):
				await process_frame
			(chutes_ if tombe else coups).append(foret.entames.pire / 1000.0)
			if tombe:
				break
	Engine.time_scale = 1.0
	for x: Array in [["coups", coups], ["chutes", chutes_]]:
		var v: Array[float] = x[1]
		v.sort()
		if not v.is_empty():
			print("MESURE %d %s : %.1f ms d'affilée au milieu, %.1f neuf fois sur dix, les trois pires %s" % [v.size(), x[0], v[v.size() / 2],
				v[int(v.size() * 0.9)], v.slice(-3)])


## Un petit plancher autour du tronc, et une échelle de planches.
func portes(t: Vector4i) -> Array[Vector3i]:
	var a: Array[Vector3i] = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if dx != 0 or dz != 0:
				a.append(Vector3i(t.x + dx, t.z + 2, t.y + dz))
	return a


## Le vrai chemin : des coups par le serveur, une image juste avant et une pendant chaque
## coup, puis la chute et la souche. `d` : d'où on la regarde.
func abattage(nom: String, t: Vector4i, d: String) -> void:
	var c := cote(t)
	var foret: ForetView = game.forest
	var pied := Vector3(t.x + 0.5, t.z, t.y + 0.5)
	var ici := pied + Vector3(c.x, 0, c.y) * 2.4
	ici.y = ReliefMesh.surface_y(shape, ici.x, ici.z)
	var qui := 950
	var oeil := ici + Vector3.UP * 1.62
	var vise := pied + Vector3.UP * 1.7
	if d == "cote":
		game.receive_player_joined({"id": qui, "nickname": "Mael", "state": [qui, ici, atan2(ici.x - pied.x, ici.z - pied.z), 0.0, Blocks.AIR]})
		(game.remote_players[qui] as RemotePlayer).set_label_shown(false)
		# Là où le sol gêne le moins.
		var a := Vector3(-c.y, 0, c.x)
		var ha := absf(ReliefMesh.surface_y(shape, pied.x + a.x * 10, pied.z + a.z * 10) - t.z)
		var hb := absf(ReliefMesh.surface_y(shape, pied.x - a.x * 10, pied.z - a.z * 10) - t.z)
		if hb < ha:
			a = -a
		vise = pied - Vector3(c.x, 0, c.y) * 1.6 + Vector3.UP * 2.3
		oeil = vise + a * 10.5
		oeil.y = maxf(ReliefMesh.surface_y(shape, oeil.x, oeil.z), t.z - 2.0) + 1.9
	await poser(oeil, vise, 52.0 if d == "cote" else 80.0)
	nom += "_" + d
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	if hache:
		sp.inventory.add_item("waystone:axe")
	var avant := sp.inventory.get_count(Blocks.LOG)
	await temoin(nom)
	var img := await photo("%s_coup0" % nom)
	var n := 0
	while n < 9 and world.get_block(Vector3i(t.x, t.z + 1, t.y)) == Blocks.LOG:
		n += 1
		sp.position = ici
		Engine.time_scale = 0.0 # ni vent ni nuages : ce qui change, c'est le coup
		var fige := await photo("fige")
		foret.entames.pire = 0
		var refus := server.handle_break(WS.SERVER_PEER_ID, Vector3i(t.x, t.z + 1, t.y))
		var tombe := world.get_block(Vector3i(t.x, t.z + 1, t.y)) != Blocks.LOG
		if tombe:
			Engine.time_scale = 1.0
			break
		await calme()
		var net := change(fige, await photo("fige"))
		Engine.time_scale = 0.05 # une image dure trop longtemps ici pour voir passer un copeau
		await create_timer(0.17).timeout
		await photo("%s_coup%d_pendant" % [nom, n])
		Engine.time_scale = 1.0
		await calme()
		await create_timer(4.0).timeout
		var apres := await photo("%s_coup%d" % [nom, n])
		print("COUP %s %d : au pire %.1f ms d'affilée, image changée à %.1f %% par le coup seul (%.1f avec le vent), refus « %s », %d rondins de plus" % [nom, n,
			foret.entames.pire / 1000.0, 100.0 * net, 100.0 * change(img, apres), refus, sp.inventory.get_count(Blocks.LOG) - avant])
		img = apres
	var chute: ArbreChute = null
	for k in foret.entames.get_children():
		if k is ArbreChute:
			chute = k
	if chute == null:
		print("PAS DE CHUTE")
		return
	var attente := 0
	while not chute.parti and attente < 600:
		await process_frame
		attente += 1
	chute.set_process(false)
	print("CHUTE %s partie après %d images, au pire %.1f ms d'affilée" % [nom, attente, foret.entames.pire / 1000.0])
	var temps := [0.80, 1.30, 1.60, 99.0, 0.18, 0.55, 1.10, 1.80]
	if film:
		temps.clear()
		for i in 13:
			temps.append(0.4 + i * 0.13)
		temps.append(99.0)
		for i in 16:
			temps.append(0.1 + i * 0.17)
	var au_choc := temps.find(99.0)
	for i in temps.size():
		if i <= au_choc:
			while chute._choc < 0.0 and chute.temps < temps[i]:
				chute.avancer(1.0 / 60.0)
		else:
			while chute.temps - chute._choc < temps[i]:
				chute.avancer(1.0 / 60.0)
		await photo("%s_chute%02d" % [nom, i + 1])
		print("CHUTE %d : %.2f s, angle %.0f°, choc %.2f" % [i + 1, chute.temps, rad_to_deg(chute.angle), chute._choc])
	chute.queue_free()
	await calme()
	await photo("%s_souche" % nom)
	print("SOUCHE %s : au pire %.1f ms d'affilée depuis le dernier coup" % [nom, foret.entames.pire / 1000.0])
	if d == "cote":
		game.receive_player_left(qui)
	for b in ForetView.blocs_de(shape, t):
		world.apply_block_change(b, shape.block_at(b.x, b.y, b.z))
	await calme()


# --- La photo -----------------------------------------------------------------------

func poser(oeil: Vector3, vers: Vector3, champ: float) -> void:
	player.global_position = oeil - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	var d := vers - oeil
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	player.camera.fov = champ
	server.set_world_time(heure)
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
	server.set_world_time(heure)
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
