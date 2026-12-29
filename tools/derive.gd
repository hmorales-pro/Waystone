extends SceneTree
## Dérive : le jeu ralentit-il à force d'y jouer ? Ouvre un monde neuf, promène
## le joueur en boucle par plusieurs contrées (vol libre, vraies touches), prend
## et repose des blocs, puis relève AU MÊME ENDROIT, sous la même vue et à la
## même heure, à chaque tour, ce que le jeu garde et ce qu'il calcule :
##   godot --path . --resolution 480x270 -s tools/derive.gd -- --out=DOSSIER
##     [--tours=3] [--court]  trois tours tout près, de jour, sans bêtes : une minute
##                            environ sans écran, pour dire si quelque chose s'accumule
##     [--neuf]               avec --court : le lieu « loin » change de direction à
##                            chaque tour (pays nouveau, --tours=5 pour revenir au
##                            premier) ; une liste rangée par lieu et jamais vidée ne se
##                            voit pas quand on repasse toujours aux mêmes endroits
##     [--blocs=500,2000]     à la fin : même endroit avec autant de blocs posés autour
##     [--betes=0]            sans les bêtes (leur nombre varie d'un tour à l'autre)
##     [--marge=2]            hausse (%) d'un tour au suivant à partir de laquelle on le dit
##     [--lieux=arrivee,foret] seulement ces lieux ; [--heures=jour]
##     [--budget=600]         secondes : pas de tour de plus s'il n'y tiendrait pas
##     [--detail]             au premier tour, la part de chaque famille (relief, arbres,
##                            herbe…) dans les triangles et les appels de dessin
##     [--large=2560]         largeur d'écran dont on imite l'allègement des maillages
## Avec --headless, tout sauf les comptes du dessin. Le rendu logiciel d'un
## serveur ne dit rien du temps d'une carte graphique : l'outil donne des COMPTES
## (objets, nœuds, triangles, appels de dessin, taille de chaque liste gardée) et
## le temps du PROCESSEUR dans chaque _process et _physics_process du projet
## (médiane par image, en µs), qu'il appelle lui-même pour les chronométrer.
## Le premier passage quelque part trouve un pays à peine bâti : ce qui compte est
## ce qui monte à chaque tour. Écrit DOSSIER/derive.json, imprime les tableaux ;
## code de sortie 1 si un compte est monté à chacun des deux derniers tours (sauf une
## réserve sous sa limite : RESERVES), ou si le sol se touche plus loin qu'il ne
## doit (CORPS_AU_PLUS).

const NOM := "__derive"
const GRAINE := 183137
## Contrées cherchées autour du départ : pas et portée de la recherche (blocs).
const PAS := 24
const PORTEE := 560
const HEURES := {"jour": 0.40, "nuit": 0.93}
## Largeur (pixels) d'un écran de portable Retina : l'allègement des maillages au
## loin se décide en pixels, la petite fenêtre d'ici allégerait trop.
const LARGE := 2560
const IMAGES_CHRONO := 60
const IMAGES_DESSIN := 5
## Vol entre deux lieux : au-dessus du sol (blocs), et patience par trajet (s).
const VOL_HAUT := 12.0
const VOL_PATIENCE := 60.0
## Carrés de sol à collision, au plus, où que l'on aille : ceux que ReliefView pose
## autour du joueur et leur rangée de marge. Au-delà, il en oublie derrière lui.
const CORPS_AU_PLUS := (2 * WS.RELIEF_COLLISION_RADIUS + 3) * (2 * WS.RELIEF_COLLISION_RADIUS + 3)
const NEUF_LOIN := 430 # --neuf : blocs du départ au lieu « loin »
const COURT_PAS := 100 # --court : assez loin pour que le pays montré change de moitié
const ATTENTE_MS := 4000 # rien n'avance plus depuis ce temps-là
## Variables dont la taille ne dit rien : calculs jetés, tampons d'un seul carré.
const TAMPONS := ["ReliefMesh", "ShownGround", "OuvrageMesh", "ArbreMesh"]
## Réserves gardées exprès, avec leur limite : elles se remplissent en pays nouveau
## (--neuf) sans être une fuite. Au-delà de la limite, c'en est une.
const RESERVES := {"listes.World._shown": WS.SHOWN_WINDOWS_MAX, "tenus.ShownGround": WS.SHOWN_WINDOWS_MAX,
	"listes.vein_rocks.gd(static)._body_cells": WS.VEIN_CAPS * (VeinSites.Form.THIN + 1),
	# L'eau lue pour les radeaux, chez le serveur et chez le joueur (et les arbres de ces colonnes).
	"listes.RaftWaters._known": 2 * WS.RAFT_WATERS_CACHE_MAX, "listes.RaftWaters._trees": 2 * WS.RAFT_WATERS_CACHE_MAX,
	"listes.SoundField.heard": SoundField.JOURNAL_MOST}
const DANS_RESERVE := "listes.ShownGround." # ce que chacune de ces fenêtres contient

var out := "/tmp/derive"
var tours := 3
var court := false
var blocs := PackedInt32Array()
var betes := true
var marge := 2.0
var large := LARGE
var budget := INF
var detail := false
var neuf := false
var seuls := PackedStringArray()
var heures := HEURES.duplicate()
var game: Node
var player: Player
var server: GameServer
var world: World
var shape: WorldShape
var releves: Array[Dictionary] = []
var trajets: Array[Dictionary] = []

# --- Chronomètre des fonctions du projet : nœuds pris en main ---
var _images: Array[Node] = [] # _process, dans l'ordre du moteur
var _physiques: Array[Node] = []
var _nouveaux: Array[Node] = []
var _chrono := {} # "fichier._process" -> PackedFloat32Array (µs par image)
var _compte := false
var _scripts: Array[GDScript] = []
var _vues := 0
var _rendu_ms := 0.0 # préparation du dessin par le processeur


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--tours="):
			tours = maxi(1, int(a.trim_prefix("--tours=")))
		elif a == "--court":
			court = true
			tours = 3
			betes = false
			heures.erase("nuit")
		elif a.begins_with("--blocs="):
			for n in a.trim_prefix("--blocs=").split(",", false):
				blocs.append(int(n))
		elif a == "--betes=0":
			betes = false
		elif a.begins_with("--marge="):
			marge = float(a.trim_prefix("--marge="))
		elif a.begins_with("--large="):
			large = int(a.trim_prefix("--large="))
		elif a.begins_with("--lieux="):
			seuls = a.trim_prefix("--lieux=").split(",", false)
		elif a.begins_with("--heures="):
			for h: String in HEURES:
				if not h in a.trim_prefix("--heures=").split(","):
					heures.erase(h)
		elif a.begins_with("--budget="):
			budget = float(a.trim_prefix("--budget="))
		elif a == "--neuf":
			neuf = true
		elif a == "--detail":
			detail = true
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(out)
	var session: Node = root.get_node("Session")
	session.profile = NOM
	session._nickname = "Derive"
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	session.start_solo(NOM, GRAINE, WS.RULES_DEFAULT, false, {} if betes else {WS.RULE_ANIMALS: false})
	_lister_scripts("res://")
	node_added.connect(func(n: Node) -> void: _nouveaux.append(n))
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
	process_frame.connect(_image)
	physics_frame.connect(_physique)
	print("DERIVE ouverture en %.0f s ; relief %s, allure %s, qualité %s, écran %s, fenêtre %s" % [
		(Time.get_ticks_msec() - t0) / 1000.0, VisualSettings.relief(), VisualSettings.allure().nom,
		VisualSettings.quality(), DisplayServer.get_name(), root.size])
	var lieux := _choisir_lieux()
	await _halte(lieux["halte"])
	for l: String in lieux:
		print("LIEU %s : %s" % [l, lieux[l]])
	root.mesh_lod_threshold *= float(root.size.x) / large
	for l: String in lieux.keys():
		if not seuls.is_empty() and not l in seuls:
			lieux.erase(l)
	for tour in range(1, tours + 1):
		var debut_tour := Time.get_ticks_msec()
		for l: String in lieux:
			var c: Vector2i = lieux[l]
			if neuf and l == "loin":
				c = _pays_neuf(lieux["arrivee"], tour)
			await _aller(c, tour, l)
			if l == "halte":
				await _chantier(c)
			for h: String in heures:
				await _relever(l, c, h, tour)
		var fin := Time.get_ticks_msec()
		print("TOUR %d en %.0f s" % [tour, (fin - debut_tour) / 1000.0])
		_ecrire()
		if (2 * fin - debut_tour - t0) / 1000.0 > budget:
			break
	for n in blocs:
		await _batir(lieux["halte"], n)
		await _relever("halte+%d" % n, lieux["halte"], "jour", tours)
	var hausses := _comparer()
	_ecrire()
	print("DERIVE finie en %.0f s ; %d compte(s) en hausse à chacun des derniers tours, ou de trop ; %s" % [
		(Time.get_ticks_msec() - t0) / 1000.0, hausses, out.path_join("derive.json")])
	process_frame.disconnect(_image)
	physics_frame.disconnect(_physique)
	var tenue := Performance.get_monitor(Performance.MEMORY_STATIC)
	releves.clear()
	trajets.clear()
	_chrono.clear()
	print("Mémoire tenue par cet outil : %.0f Ko" % ((tenue - Performance.get_monitor(Performance.MEMORY_STATIC)) / 1024.0))
	game.free()
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	quit(1 if hausses > 0 else 0)


func _ecrire() -> void:
	var f := FileAccess.open(out.path_join("derive.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"releves": releves, "trajets": trajets}, "\t"))
	f.close()


# --- Lieux -------------------------------------------------------------------------

## Le départ, la halte bâtie à côté, et le plus proche lieu de chaque contrée
## (ses alentours sont de la même), dans l'ordre d'une boucle.
func _choisir_lieux() -> Dictionary:
	var depart := Vector2i(floori(server.spawn_point.x), floori(server.spawn_point.z))
	var trouves := {}
	var voulues := {} if court else {"foret": Biomes.FOREST, "marais": Biomes.MARSH,
		"montagne": Biomes.MOUNTAINS, "plaine": Biomes.PLAINS, "large": Biomes.OCEAN}
	for nom: String in voulues:
		var mieux := INF
		for z in range(-PORTEE, PORTEE + 1, PAS):
			for x in range(-PORTEE, PORTEE + 1, PAS):
				var c := depart + Vector2i(x, z)
				var d := Vector2(x, z).length()
				if d >= mieux or d < 72.0:
					continue
				var meme := true
				for e: Vector2i in [Vector2i.ZERO, Vector2i(20, 0), Vector2i(-20, 0), Vector2i(0, 20), Vector2i(0, -20)]:
					meme = meme and WorldShape.is_inside(c.x + e.x, c.y + e.y) and shape.column(c.x + e.x, c.y + e.y).y == voulues[nom]
				if meme:
					mieux = d
					trouves[nom] = c
	var liste := {"arrivee": depart, "halte": _place_de_halte(depart)}
	if court:
		var vers := 1 if depart.x < WS.WORLD_SIZE / 2 else -1
		liste["loin"] = liste["halte"] + Vector2i(vers * COURT_PAS, 0)
	# Boucle : au plus proche du dernier lieu.
	var ici: Vector2i = liste["halte"]
	while not trouves.is_empty():
		var suivant := ""
		for nom: String in trouves:
			if suivant == "" or (trouves[nom] - ici).length() < (trouves[suivant] - ici).length():
				suivant = nom
		ici = trouves[suivant]
		liste[suivant] = ici
		trouves.erase(suivant)
	return liste


## À chaque tour une autre direction, sans sortir du monde.
static func _pays_neuf(depart: Vector2i, tour: int) -> Vector2i:
	var vers: Vector2i = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)][(tour - 1) % 4]
	return (depart + vers * NEUF_LOIN).clamp(Vector2i.ONE * PAS, Vector2i.ONE * (WS.WORLD_SIZE - PAS))


## Terrain à peu près plat, hors des zones protégées, à 30 blocs ou plus du départ.
func _place_de_halte(depart: Vector2i) -> Vector2i:
	for r in range(30, 120, 6):
		for i in 16:
			var a := TAU * i / 16.0
			var c := depart + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r))
			var lo := 999
			var hi := 0
			var libre := true
			for dz in range(-6, 7, 3):
				for dx in range(-6, 7, 3):
					var h := shape.surface_height(c.x + dx, c.y + dz)
					lo = mini(lo, h)
					hi = maxi(hi, h)
					libre = libre and server.waystone_keeper.build_refusal(Vector3i(c.x + dx, h, c.y + dz)).is_empty()
			if libre and lo > WS.SEA_LEVEL + 2 and hi - lo <= 3:
				return c
	return depart + Vector2i(30, 0)


## Une petite halte, comme un joueur en pose le premier soir : quatre murs, un
## toit, deux lanternes, un feu, un établi.
func _halte(c: Vector2i) -> void:
	await _attendre_ici(c)
	var y := shape.surface_height(c.x, c.y)
	var o := Vector3i(c.x + 4, y, c.y - 8)
	for z in 6:
		for x in 7:
			for dy in 5:
				var bord := x == 0 or z == 0 or x == 6 or z == 5
				var id := Blocks.AIR
				if dy == 4:
					id = Blocks.PLANKS
				elif bord and dy < 4 and not (z == 5 and x == 3 and dy < 2):
					id = Blocks.GLASS if dy == 1 and x == 3 else Blocks.PLANKS
				server._set_block(o + Vector3i(x, dy, z), id)
	server._set_block(o + Vector3i(3, 3, 3), Blocks.LANTERN)
	server._set_block(o + Vector3i(1, 0, 6), Blocks.LANTERN)
	server._set_block(Vector3i(c.x, shape.surface_height(c.x, c.y - 5), c.y - 5), Blocks.CAMPFIRE)
	await _pret()


## Une minute de chantier, tout remis en place : trente blocs du sol pris puis
## reposés par le joueur (mêmes demandes, mêmes refus que les clics).
func _chantier(c: Vector2i) -> void:
	var pris: Array[Array] = []
	var refus := {}
	player.velocity = Vector3.ZERO
	player.flying = false
	player.global_position = Vector3(c.x + 0.5, world.shown_floor(c.x + 0.5, c.y + 0.5, INF), c.y + 0.5)
	for i in 600: # le serveur suit à la vitesse de la marche
		await physics_frame
		if server.get_player(WS.SERVER_PEER_ID).position.distance_to(player.global_position) < 0.5:
			break
	for i in 30:
		var x := c.x - 3 + i % 6
		var z := c.y + 1 + i / 6
		var p := Vector3i(x, shape.surface_height(x, z) - 1, z)
		var id := world.get_block(p)
		var r := server.handle_break(WS.SERVER_PEER_ID, p)
		if r.is_empty():
			pris.append([p, Blocks.drop_of(id)])
		else:
			refus[r] = refus.get(r, 0) + 1
		await process_frame
	await _pret()
	pris.reverse()
	for e in pris:
		var r := server.handle_place(WS.SERVER_PEER_ID, e[0], e[1])
		if not r.is_empty():
			refus[r] = refus.get(r, 0) + 1
			server._set_block(e[0], e[1])
		await process_frame
	await _pret()
	print("CHANTIER %d blocs pris et reposés, refus %s ; %d blocs changés dans le monde" % [pris.size(), refus, world.edits.get_edit_count()])


## Pose `total` blocs de planches (murs bas en damier) autour de la halte.
func _batir(c: Vector2i, total: int) -> void:
	var poses := 0
	var t0 := Time.get_ticks_usec()
	var pire := 0
	var r := 12
	while poses < total and r < 60:
		for i in range(-r, r + 1):
			for q: Vector2i in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
				var h := shape.surface_height(c.x + q.x, c.y + q.y)
				for dy in 3:
					var p := Vector3i(c.x + q.x, h + dy, c.y + q.y)
					if poses < total and world.get_block(p) == Blocks.AIR and server.waystone_keeper.build_refusal(p).is_empty():
						var t1 := Time.get_ticks_usec()
						server._set_block(p, Blocks.PLANKS)
						pire = maxi(pire, Time.get_ticks_usec() - t1)
						poses += 1
			if i % 4 == 0:
				await process_frame
		r += 4
	print("BATI %d blocs, pire pose %d µs, %.1f s" % [poses, pire, (Time.get_ticks_usec() - t0) / 1.0e6])
	await _pret()


# --- Promenade ---------------------------------------------------------------------

## Vole jusqu'au lieu avec les vraies touches (sans dessin 3D : bien plus vite).
func _aller(c: Vector2i, tour: int, lieu: String) -> void:
	server.set_world_time(tour - 1 + HEURES["jour"])
	root.disable_3d = true
	_oublier_chrono()
	_compte = true
	player.flying = true
	var debut := Time.get_ticks_msec()
	var cpu := _cpu_ms()
	var de := player.global_position
	player.set_mouse_captured(true)
	Engine.max_fps = 60 # sinon le temps de processeur ne serait que celui d'images de plus
	Input.action_press("move_forward")
	while true:
		var vers := Vector2(c.x + 0.5 - player.global_position.x, c.y + 0.5 - player.global_position.z)
		if vers.length() < 3.0:
			break
		if Time.get_ticks_msec() - debut > VOL_PATIENCE * 1000.0:
			print("ATTENTION trajet vers %s trop long, placé à la main" % lieu)
			break
		player.rotation.y = atan2(-vers.x, -vers.y)
		var devant := vers.normalized() * 14.0
		var sol := WS.SEA_LEVEL
		for k: float in [0.0, 0.5, 1.0]:
			sol = maxi(sol, shape.surface_height(floori(player.global_position.x + devant.x * k), floori(player.global_position.z + devant.y * k)))
		var ecart := sol + VOL_HAUT - player.global_position.y
		_tenir("jump", ecart > 1.0)
		_tenir("descend", ecart < -4.0)
		if not player.keys_active(): # fenêtre sans souris prise : les touches n'y font rien
			var pas := WS.PLAYER_FLY_SPEED * minf(root.get_process_delta_time(), 0.1)
			player.global_position += Vector3(vers.normalized().x * pas, clampf(ecart, -pas, pas), vers.normalized().y * pas)
		await process_frame
	Input.action_release("move_forward")
	_tenir("jump", false)
	_tenir("descend", false)
	Engine.max_fps = 0
	_compte = false
	var s := (Time.get_ticks_msec() - debut) / 1000.0
	var pires := {}
	for k: String in _chrono:
		var a: PackedFloat32Array = _chrono[k].duplicate()
		a.sort()
		pires[k] = [_moyenne(a), a[a.size() - 1]]
	trajets.append({"tour": tour, "vers": lieu, "secondes": s, "blocs": de.distance_to(player.global_position), "fonctions": pires,
		"cpu_s": (_cpu_ms() - cpu) / 1000.0, "taches_voxel": _taches_voxel()})
	print("TRAJET tour %d vers %s : %.0f blocs en %.1f s, %.1f s de processeur, encore %d tâches voxel ; %s" % [
		tour, lieu, de.distance_to(player.global_position), s, trajets[-1]["cpu_s"], trajets[-1]["taches_voxel"], _plus_longs(pires, 6)])


func _tenir(action: String, oui: bool) -> void:
	if oui and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not oui and Input.is_action_pressed(action):
		Input.action_release(action)


func _attendre_ici(c: Vector2i) -> void:
	player.flying = true
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(c.x + 0.5, shape.surface_height(c.x, c.y) + 3.0, c.y + 0.5)
	root.disable_3d = true
	await _pret()


## Attend que plus rien ne se calcule autour du joueur ; dit ce qui n'en finit pas.
func _pret() -> void:
	var t0 := Time.get_ticks_msec()
	var calme := 0
	var avant := []
	while calme < 12:
		await process_frame
		var attendus := _en_cours()
		calme = calme + 1 if attendus.is_empty() else 0
		var ici := [attendus, world.relief.built if world.relief != null else 0, game.forest.montrees if game.forest != null else 0,
			game.surface_props.plan_count if game.surface_props != null else 0, _taches_voxel()]
		if ici != avant: # ça avance
			avant = ici
			t0 = Time.get_ticks_msec()
		if Time.get_ticks_msec() - t0 > ATTENTE_MS:
			print("ATTENTION : calme jamais atteint, encore en cours : ", ", ".join(attendus))
			return


func _en_cours() -> PackedStringArray:
	var l := PackedStringArray()
	var p := player.global_position
	if not world.is_area_meshed(AABB(p - Vector3(24, 12, 24), Vector3(48, 24, 48))):
		l.append("maillage voxel")
	if world.get_pending_count() > 0:
		l.append("blocs en attente")
	if game.surface_props != null and not game.surface_props.is_idle():
		l.append("décor semé")
	if game.trails != null and not game.trails.is_idle():
		l.append("sentiers")
	if world.relief != null and not world.relief.is_idle():
		l.append("relief")
	if world.relief != null and world.relief.shown_part() < 1.0:
		l.append("relief manquant (%.3f)" % world.relief.shown_part())
	if game.forest != null and not game.forest.is_idle():
		l.append("forêt")
	var a := VisualSettings.allure()
	if not a.prete():
		for n: String in ["carte", "lointain", "halte", "greve"]:
			var v: Variant = a.get(n)
			if v != null and not (v.pret() if v.has_method("pret") else v.prete()):
				l.append(n)
		if l.is_empty():
			l.append("allure")
	return l


# --- Relevé ------------------------------------------------------------------------

func _relever(lieu: String, c: Vector2i, heure: String, tour: int) -> void:
	server.set_world_time(tour - 1 + HEURES[heure])
	var x := c.x + 0.5
	var z := c.y + 0.5
	var au_large := shape.surface_height(c.x, c.y) < WS.SEA_LEVEL
	player.velocity = Vector3.ZERO
	player.flying = au_large # au large : en vol au ras de l'eau, sinon debout sur le sol
	player.global_position = Vector3(x, WS.SEA_LEVEL + 3.0 if au_large else world.shown_floor(x, z, INF), z)
	player.rotation.y = 0.6
	player.head.rotation.x = -0.06
	await _pret()
	await create_timer(0.5 if court else 1.5).timeout # la halte, la carte de l'herbe, les lumières
	await _pret()
	server.set_world_time(tour - 1 + HEURES[heure])
	var r := {"lieu": lieu, "heure": heure, "tour": tour, "pos": str(player.global_position.snapped(Vector3.ONE * 0.01))}
	# Le temps du processeur, sans dessin 3D.
	_oublier_chrono()
	_compte = true
	for i in IMAGES_CHRONO:
		await process_frame
	while (_chrono.get("player.gd._physics_process", PackedFloat32Array()) as PackedFloat32Array).size() < IMAGES_CHRONO / 2:
		await physics_frame
	_compte = false
	var temps := {}
	var somme_i := 0.0
	var somme_p := 0.0
	for k: String in _chrono:
		var a: PackedFloat32Array = _chrono[k].duplicate()
		a.sort()
		temps[k] = a[a.size() / 2]
		if k.ends_with("._process"):
			somme_i += temps[k]
		else:
			somme_p += temps[k]
	r["temps"] = temps
	r["us_image"] = somme_i
	r["us_physique"] = somme_p
	r["etalon"] = _etalon()
	r["cpu"] = -1.0 if court else await _au_repos()
	var comptes := _compter()
	comptes["moteur.carres_calcules"] = world.relief.built if world.relief != null else 0
	comptes["relief.sol_touche"] = world.relief._chunks.values().filter(func(k: Dictionary) -> bool: return k["body"] != null).size() \
		if world.relief != null else 0
	r["dessin"] = await _dessiner() if DisplayServer.get_name() != "headless" else {}
	r["rendu_ms"] = _rendu_ms
	for k: String in r["dessin"]:
		comptes["dessin." + k] = r["dessin"][k]
	r["comptes"] = comptes
	if detail and tour == 1 and not r["dessin"].is_empty():
		r["familles"] = await _familles(r["dessin"])
	releves.append(r)
	print("RELEVE tour %d %s %s : %.0f µs/image + %.0f µs/pas ; objets %d, nœuds %d (orphelins %d), ressources %d, corps %d (%d triangles), mémoire %.1f Mo, vidéo %.1f Mo ; dessin %s, %.1f ms de préparation" % [
		tour, lieu, heure, somme_i, somme_p, comptes["moteur.objets"], comptes["moteur.noeuds"], comptes["moteur.orphelins"],
		comptes["moteur.ressources"], comptes["scene.corps_fixes"], comptes["scene.triangles_collision"],
		comptes["moteur.memoire_ko"] / 1024.0, comptes["moteur.video_ko"] / 1024.0, r["dessin"], _rendu_ms])
	print("  TEMPS ", _plus_longs(temps, 12))
	if not court:
		print("  AU REPOS %.0f ms de processeur par seconde à 60 images, tous fils compris ; terrain voxel : %d tâches ; étalon de la machine %.0f µs" % [
			r["cpu"], _taches_voxel(), r["etalon"]])
	if r.has("familles"):
		print("  FAMILLES ", r["familles"])


## Temps de processeur dépensé par le jeu depuis son lancement, moteur et fils de
## calcul compris (ms), ou -1 ailleurs que sous Linux.
static func _cpu_ms() -> float:
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if f == null:
		return -1.0
	var champs := f.get_line().get_slice(") ", 1).split(" ")
	return (int(champs[11]) + int(champs[12])) * 10.0


## Un calcul toujours le même (µs) : s'il ralentit aussi, c'est la machine (ses
## autres programmes, sa chaleur) et pas le jeu.
static func _etalon() -> float:
	var temps := PackedFloat32Array()
	for essai in 9:
		var t := Time.get_ticks_usec()
		var d := {}
		for i in 4000:
			d[i & 255] = sqrt(float(i)) + float(d.get((i * 7) & 255, 0.0)) * 0.5
		temps.append(Time.get_ticks_usec() - t)
	temps.sort()
	return temps[temps.size() / 2]


## Ce que dépense le jeu quand le joueur ne fait rien (ms par seconde), sans
## dessin 3D, à 60 images par seconde : le chronomètre des scripts ne voit ni la
## physique du moteur, ni les fils de calcul.
func _au_repos() -> float:
	root.disable_3d = true
	var plafond := Engine.max_fps
	Engine.max_fps = 60
	await create_timer(0.3).timeout
	var t := Time.get_ticks_usec()
	var cpu := _cpu_ms()
	await create_timer(2.5).timeout
	cpu = (_cpu_ms() - cpu) / ((Time.get_ticks_usec() - t) / 1e6)
	Engine.max_fps = plafond
	return cpu


## Blocs du terrain voxel encore à calculer dans les fils (génération, maillage).
static func _taches_voxel() -> int:
	var t: Dictionary = Engine.get_singleton("VoxelEngine").get_stats().get("tasks", {})
	return int(t.get("generation", 0)) + int(t.get("meshing", 0)) + int(t.get("streaming", 0))


## Ce que chaque famille de dessins ajoute à la vue : la même vue, sans elle.
func _familles(tout: Dictionary) -> Dictionary:
	var a := VisualSettings.allure()
	var qui := {"relief et ouvrages": world.relief, "arbres": game.forest, "herbe": a.get("prairie"),
		"lointain": a.get("lointain"), "halte": a.get("halte"), "grève": a.get("greve"), "décor semé": game.surface_props,
		"filons": game.vein_field, "bêtes": game.animal_field, "Passeur": player.avatar}
	var out := {}
	for f: String in qui:
		var n := qui[f] as Node3D
		if n == null or not n.visible:
			continue
		n.visible = false
		var sans := await _dessiner(false)
		n.visible = true
		var part := {}
		for k: String in tout:
			if tout[k] != sans[k]:
				part[k] = tout[k] - sans[k]
		out[f] = part
	return out


func _compter() -> Dictionary:
	var o := {
		"moteur.objets": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"moteur.noeuds": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"moteur.orphelins": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"moteur.ressources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"moteur.memoire_ko": int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1024.0),
		"moteur.video_ko": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1024.0),
		"moteur.textures_ko": int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1024.0),
		"moteur.tampons_ko": int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1024.0),
		"moteur.pipelines_a_la_volee": int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)),
		"moteur.corps_actifs": int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		"scene.corps_fixes": 0, "scene.triangles_collision": 0, "scene.lumieres": 0, "scene.particules": 0,
		"scene.dessinables": 0, "scene.instances": 0,
	}
	for n in root.find_children("*", "Node", true, false):
		var qui: Node = n
		while qui != null and qui.get_script() == null:
			qui = qui.get_parent()
		var cle := "noeuds." + ((qui.get_script() as Script).resource_path.get_file() if qui != null else "?") + ":" + n.get_class()
		o[cle] = o.get(cle, 0) + 1
		if n is StaticBody3D:
			o["scene.corps_fixes"] += 1
		elif n is CollisionShape3D and (n as CollisionShape3D).shape is ConcavePolygonShape3D:
			o["scene.triangles_collision"] += ((n as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces().size() / 3
		elif n is OmniLight3D and (n as OmniLight3D).is_visible_in_tree():
			o["scene.lumieres"] += 1
		elif n is GPUParticles3D and (n as GPUParticles3D).is_visible_in_tree():
			o["scene.particules"] += (n as GPUParticles3D).amount
		if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
			o["scene.dessinables"] += 1
			if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
				o["scene.instances"] += (n as MultiMeshInstance3D).multimesh.instance_count
	_fouiller(o)
	return o


## Taille de chaque liste et dictionnaire gardé par un objet du projet, et nombre
## d'objets du projet encore tenus, par script : tout ce qu'on atteint depuis la
## partie, les autoloads et les variables statiques.
func _fouiller(o: Dictionary) -> void:
	var vus := {}
	var file: Array = []
	for n in root.find_children("*", "Node", true, false):
		if n.get_script() != null:
			file.append(n)
	file.append(VisualSettings.allure())
	for s in _scripts:
		_variables(s, s.resource_path.get_file() + "(static)", o, file)
	while not file.is_empty():
		var x: Object = file.pop_back()
		if not is_instance_valid(x) or vus.has(x.get_instance_id()):
			continue
		vus[x.get_instance_id()] = true
		var s := x.get_script() as Script
		if s == null or x == self:
			continue
		var nom := _nom_du_script(s)
		o["tenus." + nom] = o.get("tenus." + nom, 0) + 1
		_variables(x, nom, o, [] if nom in TAMPONS else file)


static func _nom_du_script(s: Script) -> String:
	if s.get_global_name() != &"":
		return s.get_global_name()
	return s.resource_path.get_file() if s.resource_path != "" else "interne"


func _variables(x: Object, nom: String, o: Dictionary, file: Array) -> void:
	for p in x.get_property_list():
		if (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var v: Variant = x.get(p["name"])
		var t := typeof(v)
		if t == TYPE_DICTIONARY or t >= TYPE_ARRAY:
			var cle := "listes.%s.%s" % [nom, p["name"]]
			o[cle] = o.get(cle, 0) + v.size()
		if t == TYPE_DICTIONARY:
			_objets_dans((v as Dictionary).values(), file, 0)
		elif t == TYPE_ARRAY:
			_objets_dans(v, file, 0)
		elif t == TYPE_OBJECT and is_instance_valid(v) and (v as Object).get_script() != null:
			file.append(v)


static func _objets_dans(a: Array, file: Array, fond: int) -> void:
	for v: Variant in a:
		var t := typeof(v)
		if t == TYPE_OBJECT:
			if is_instance_valid(v) and (v as Object).get_script() != null:
				file.append(v)
		elif t == TYPE_ARRAY and fond < 2:
			_objets_dans(v, file, fond + 1)
		elif t == TYPE_DICTIONARY and fond < 2:
			_objets_dans((v as Dictionary).values(), file, fond + 1)
		elif t != TYPE_ARRAY and t != TYPE_DICTIONARY:
			return # une liste de nombres ou de vecteurs


func _dessiner(image := true) -> Dictionary:
	root.disable_3d = false
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var cpu := PackedFloat32Array()
	for i in IMAGES_DESSIN:
		await RenderingServer.frame_post_draw
		if i > 0:
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
	cpu.sort()
	var info := func(sorte: int, quoi: int) -> int: return RenderingServer.viewport_get_render_info(rid, sorte, quoi)
	var vu := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var ombre := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var d := {
		"triangles": info.call(vu, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"appels": info.call(vu, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"triangles_ombre": info.call(ombre, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"appels_ombre": info.call(ombre, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
	}
	if image:
		_rendu_ms = cpu[cpu.size() / 2]
	if image:
		_vues += 1
		root.get_texture().get_image().save_png(out.path_join("vue_%02d.png" % _vues))
	RenderingServer.viewport_set_measure_render_time(rid, false)
	root.disable_3d = true
	return d


# --- Chronomètre -------------------------------------------------------------------

## Prend en main les nœuds du projet : le moteur ne les appelle plus, l'outil le
## fait à sa place, au même moment et dans le même ordre, montre en main.
func _adopter() -> void:
	var change := false
	for n in _nouveaux:
		if not is_instance_valid(n) or not n.is_inside_tree() or n.get_script() == null:
			continue
		var s := n.get_script() as GDScript
		if s == null or not s.resource_path.begins_with("res://") or s.source_code.contains("set_process("):
			continue
		if n is VoxelTerrain: # sans `_process`, Voxel Tools ne suivrait plus le joueur
			continue
		if n.has_method("_process") and n.is_processing():
			n.set_process(false)
			_images.append(n)
			change = true
		if n.has_method("_physics_process") and n.is_physics_processing():
			n.set_physics_process(false)
			_physiques.append(n)
	_nouveaux.clear()
	if change:
		_images.sort_custom(func(a: Node, b: Node) -> bool: # stable : l'ordre d'arrivée départage
			return a.process_priority < b.process_priority)


func _image() -> void:
	_adopter()
	_appeler(_images, "_process", root.get_process_delta_time())


func _physique() -> void:
	_appeler(_physiques, "_physics_process", root.get_physics_process_delta_time())


func _appeler(liste: Array[Node], fonction: String, delta: float) -> void:
	var somme := {}
	var i := 0
	while i < liste.size():
		var n: Variant = liste[i]
		if not is_instance_valid(n):
			liste.remove_at(i)
			continue
		i += 1
		if not n.is_inside_tree() or not n.can_process():
			continue
		var t0 := Time.get_ticks_usec()
		if fonction == "_process":
			n._process(delta)
		else:
			n._physics_process(delta)
		var t := Time.get_ticks_usec() - t0
		if _compte and is_instance_valid(n):
			var cle: String = (n.get_script() as Script).resource_path.get_file() + "." + fonction
			somme[cle] = somme.get(cle, 0) + t
	for k: String in somme:
		if not _chrono.has(k):
			_chrono[k] = PackedFloat32Array()
		_chrono[k].append(somme[k])


func _oublier_chrono() -> void:
	_chrono.clear()


static func _moyenne(a: PackedFloat32Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxi(a.size(), 1)


static func _plus_longs(temps: Dictionary, n: int) -> String:
	var cles := temps.keys()
	var val := func(k: String) -> float: return temps[k][0] if temps[k] is Array else temps[k]
	cles.sort_custom(func(a: String, b: String) -> bool: return val.call(a) > val.call(b))
	var l := PackedStringArray()
	for k: String in cles.slice(0, n):
		l.append("%s %.0f%s" % [k.replace("._process", "").replace("._physics_process", "~"), val.call(k),
			" (pire %.0f)" % temps[k][1] if temps[k] is Array else ""])
	return ", ".join(l)


# --- Comparaison -------------------------------------------------------------------

## Un tableau par lieu et heure : ce qui monte d'un tour à l'autre, ligne par
## ligne. Renvoie le nombre de comptes encore en hausse entre les deux derniers.
func _comparer() -> int:
	var par_lieu := {}
	for r in releves:
		var k := "%s, %s" % [r["lieu"], r["heure"]]
		if not par_lieu.has(k):
			par_lieu[k] = []
		par_lieu[k].append(r)
	var hausses := {}
	var sol: int = releves.map(func(r: Dictionary) -> int: return r["comptes"]["relief.sol_touche"]).max()
	if sol > CORPS_AU_PLUS:
		print("  TROP de sol à collision : %d carrés, %d au plus" % [sol, CORPS_AU_PLUS])
		hausses["relief.sol_touche"] = true
	for k: String in par_lieu:
		var l: Array = par_lieu[k]
		if l.size() < 2 or (neuf and k.begins_with("loin")): # jamais le même endroit : rien à comparer
			continue
		print("COMPARE %s : µs/image %s ; µs/pas %s" % [k,
			" → ".join(l.map(func(r: Dictionary) -> String: return "%.0f" % r["us_image"])),
			" → ".join(l.map(func(r: Dictionary) -> String: return "%.0f" % r["us_physique"]))])
		var cles := {}
		for r: Dictionary in l:
			cles.merge(r["comptes"])
		var noms := cles.keys()
		noms.sort()
		for c: String in noms:
			var v: Array = l.map(func(r: Dictionary) -> int: return r["comptes"].get(c, 0))
			var monte := c != "moteur.carres_calcules" # un compte de travaux faits : il ne redescend jamais
			for i in range(maxi(1, v.size() - 2), v.size()):
				monte = monte and v[i] - v[i - 1] > maxf(2.0, v[i - 1] * marge / 100.0)
			if not monte or c.begins_with(DANS_RESERVE):
				continue
			var suite := " → ".join(v.map(func(n: int) -> String: return str(n)))
			if RESERVES.has(c) and v[-1] <= RESERVES[c]:
				print("  réserve %s : %s (%d au plus)" % [c, suite, RESERVES[c]])
				continue
			print("  HAUSSE %s : %s" % [c, suite])
			hausses[c] = true
	print("LIEUX (premier tour, contre l'arrivée de jour)")
	var base: Dictionary = releves[0]
	for r in releves:
		if r["tour"] != 1:
			continue
		var l := PackedStringArray(["%.2f × µs/image" % (r["us_image"] / maxf(base["us_image"], 1.0))])
		for c: String in ["dessin.triangles", "dessin.appels", "dessin.triangles_ombre", "dessin.appels_ombre",
				"scene.dessinables", "scene.instances", "scene.lumieres", "scene.corps_fixes"]:
			if r["comptes"].has(c):
				l.append("%s %d (%.2f ×)" % [c.get_slice(".", 1), r["comptes"][c],
					float(r["comptes"][c]) / maxf(base["comptes"].get(c, 0), 1.0)])
		print("  %s %s : %s" % [r["lieu"], r["heure"], ", ".join(l)])
	return hausses.size()


# --- Fichiers ----------------------------------------------------------------------

func _lister_scripts(d: String) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd"):
			var s := load(d.path_join(f)) as GDScript
			if s != null:
				_scripts.append(s)
	for s in DirAccess.get_directories_at(d):
		if d != "res://" or s in ["client", "core", "scenes", "server", "vehicles", "world"]:
			_lister_scripts(d.path_join(s))


func _vider(d: String) -> void:
	if not d.contains(NOM) or not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_vider(d.path_join(s))
	DirAccess.remove_absolute(d)
