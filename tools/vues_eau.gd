extends "res://tools/vues.gd"
## Essai « la vie sous l'eau » : des vues sous la mer, dans le monde de tools/vues.gd.
##   godot --path . --resolution 1280x720 -s tools/vues_eau.gd -- --out=DOSSIER --eau=fond,large
##   --rafale=N : N images de plus par vue, à --pas images l'une de l'autre (mouvement ;
##   lancer Godot avec --fixed-fps). Hauteur de l'œil comptée depuis la mer.
##   --film=SECONDES (avec --fixed-fps 24) : NOM_%04d.jpg, une image par pas. « jardin » : on
##   y glisse à la nage ; « ecart » : quelqu'un traverse un banc, qui s'ouvre et se referme.
## --eau=banc_dore_cote : un poisson de près (banc_argentin, banc_dore, banc_raye ; _face,
##   _cote, _dessus), ou son banc entier (_loin), là où il nage à cet instant.
## Du pont : l'œil du Passeur debout (WS.PLAYER_EYE_HEIGHT) sur le radeau ; trou… : une fosse dans la
## grève, un bord à la mer.

## nom -> [œil (y : depuis la mer), visée (y du monde), champ, heure]
const EAU := {
	"radeau_bas": [Vector3(822.5, 2.3, 1105.5), Vector3(826.5, 61.0, 1108.5), 70.0, 0.42],
	"pont": [Vector3(822.6, 2.16, 1107.4), Vector3(818.2, 60.5, 1108.6), 70.0, 0.42],
	"pont_loin": [Vector3(823.6, 2.16, 1106.6), Vector3(813.0, 62.0, 1112.0), 70.0, 0.42],
	"pont_soir": [Vector3(822.6, 2.16, 1107.4), Vector3(818.2, 60.5, 1108.6), 70.0, 0.71],
	"pont_nuit": [Vector3(822.6, 2.16, 1107.4), Vector3(818.2, 60.5, 1108.6), 70.0, 0.93],
	"ras": [Vector3(826.0, 0.22, 1112.0), Vector3(817.0, 63.2, 1107.0), 75.0, 0.42],
	"trou_bord": [Vector3(760.8, 1.9, 1166.6), Vector3(764.6, 63.3, 1168.7), 66.0, 0.40],
	"trou_dedans": [Vector3(762.1, 0.75, 1168.6), Vector3(765.6, 63.5, 1168.5), 72.0, 0.40],
	"trou_mer": [Vector3(768.2, 1.5, 1170.8), Vector3(763.6, 63.2, 1168.4), 66.0, 0.40],
	"trou_profond": [Vector3(767.4, 2.4, 1163.6), Vector3(763.6, 62.2, 1160.8), 66.0, 0.40],
	"trou_mer_fond": [Vector3(831.0, -2.0, 1110.5), Vector3(827.0, 59.0, 1108.5), 70.0, 0.42],
	"ouvrage": [Vector3(816.5, 3.0, 1104.5), Vector3(812.5, 61.8, 1108.5), 66.0, 0.42],
	"ouvrage_dessous": [Vector3(816.5, -1.0, 1106.5), Vector3(812.5, 62.0, 1108.5), 72.0, 0.42],
	"radeau_loin": [Vector3(822.5, 2.3, 1105.5), Vector3(838.0, 62.0, 1118.0), 70.0, 0.42],
	"surface": [Vector3(822.0, -0.35, 1104.0), Vector3(834.0, 62.2, 1112.0), 75.0, 0.42],
	"mi_eau": [Vector3(834.0, -3.2, 1112.0), Vector3(820.0, 58.5, 1102.0), 75.0, 0.42],
	"fond": [Vector3(836.0, -7.2, 1114.0), Vector3(822.0, 55.2, 1108.0), 75.0, 0.42],
	"rive": [Vector3(823.0, -1.2, 1105.0), Vector3(816.0, 62.6, 1099.0), 75.0, 0.42],
	"large": [Vector3(930.0, -4.0, 1130.0), Vector3(944.0, 58.0, 1140.0), 75.0, 0.42],
	"large_fond": [Vector3(930.0, -4.0, 1130.0), Vector3(934.0, 42.0, 1134.0), 75.0, 0.42],
	"dessous": [Vector3(828.0, -6.0, 1111.0), Vector3(824.0, 64.0, 1107.0), 75.0, 0.42],
	"poissons": [Vector3(835.0, -3.0, 1112.0), Vector3(842.0, 60.8, 1107.5), 60.0, 0.42],
	"poissons_radeau": [Vector3(840.0, 2.6, 1103.0), Vector3(842.5, 61.0, 1107.5), 70.0, 0.42],
	"ecart": [Vector3(838.0, -2.6, 1112.5), Vector3(842.0, 61.0, 1107.0), 72.0, 0.42],
	"mare_dedans": [Vector3(820.5, -0.7, 924.5), Vector3(826.0, 62.9, 923.0), 75.0, 0.42],
	"jardin": [Vector3(834.5, -5.6, 1110.8), Vector3(829.0, 56.6, 1110.5), 65.0, 0.42],
	"jardin_soir": [Vector3(834.5, -5.6, 1110.8), Vector3(829.0, 56.6, 1110.5), 65.0, 0.71],
	"nenuphars": [Vector3(825.5, 1.9, 924.5), Vector3(832.5, 63.6, 923.5), 60.0, 0.42],
	"mare": [Vector3(814.5, 4.2, 930.5), Vector3(824.0, 62.5, 923.0), 70.0, 0.42],
	"fond_soir": [Vector3(836.0, -7.2, 1114.0), Vector3(822.0, 55.2, 1108.0), 75.0, 0.71],
	"fond_nuit": [Vector3(836.0, -7.2, 1114.0), Vector3(822.0, 55.2, 1108.0), 75.0, 0.93],
}
const Bancs := preload("res://client/allure/peint/bancs.gd")
const SORTES := {"argentin": Bancs.Sorte.ARGENTIN, "dore": Bancs.Sorte.DORE, "raye": Bancs.Sorte.RAYE}
const ANSE := Vector2(834.0, 1108.0)
## D'où l'on regarde un poisson, dans son repère : à sa droite, au-dessus, devant (blocs).
const COTES := {"face": Vector3(0.25, 0.10, 1.45), "cote": Vector3(1.50, 0.15, 0.10), "dessus": Vector3(0.0, 1.70, -0.60), "loin": Vector3(3.6, 0.3, 1.6)}
const GLISSE := 0.8 # blocs/s
var _eau := PackedStringArray()
var _rafale := 0
var _pas := 2
var _film := 0.0
var _creuse := false
var _bati := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--eau="):
			_eau = a.trim_prefix("--eau=").split(",", false)
		elif a.begins_with("--rafale="):
			_rafale = int(a.trim_prefix("--rafale="))
		elif a.begins_with("--pas="):
			_pas = int(a.trim_prefix("--pas="))
		elif a.begins_with("--film="):
			_film = float(a.trim_prefix("--film="))
	super()
	for sorte: String in SORTES:
		for cote: String in COTES:
			var nom := "banc_%s_%s" % [sorte, cote]
			if nom in _eau:
				essais.append(PackedStringArray([nom, "834,61,1108", "836,60,1108", "60" if cote == "loin" else "40", "0.42"]))
	for nom: String in EAU:
		if _eau.is_empty() or nom in _eau:
			var v: Array = EAU[nom]
			var o: Vector3 = v[0]
			var c: Vector3 = v[1]
			essais.append(PackedStringArray([nom, "%f,%f,%f" % [o.x, o.y, o.z], "%f,%f,%f" % [c.x, c.y, c.z], str(v[2]), str(v[3])]))


func _pose(p: Vector3) -> Vector3:
	return Vector3(p.x, WS.SEA_LEVEL + p.y, p.z)


## Un radeau à flot au-dessus de la pente, un autre plus loin : rien à terre.
func _preparer() -> void:
	player.global_position = Vector3(824.0, 70.0, 1108.0)
	root.disable_3d = true
	while not world.is_area_meshed(AABB(Vector3(808, 52, 1092), Vector3(32, 24, 32))):
		await process_frame
	root.disable_3d = false
	radeau(901, 823.6, 1106.8, 0.5)
	passeur("Mael", 818.6, 1099.0, Vector3(830, 0, 1110))


## Une fosse de 3 × 3 dans la grève (celle d'essai_terre.gd), son bord à la mer : un bloc de
## fond, et une autre à côté, de trois.
func _creuser() -> void:
	player.global_position = Vector3(762.0, 70.0, 1164.0)
	root.disable_3d = true
	while not world.is_area_meshed(AABB(Vector3(746, 52, 1148), Vector3(32, 24, 32))):
		await process_frame
	root.disable_3d = false
	for f: Array in [[Vector3i(762, 0, 1167), 1], [Vector3i(762, 0, 1160), 3]]:
		var o: Vector3i = f[0]
		for z in 3:
			var bout := o.x # la colonne d'avant l'eau
			while world.shape.surface_height(bout + 1, o.z + z) >= WS.SEA_LEVEL:
				bout += 1
			for x in range(bout - 2, bout + 1):
				var h := world.shape.surface_height(x, o.z + z)
				for y in range(WS.SEA_LEVEL - int(f[1]), h):
					world.apply_block_change(Vector3i(x, y, o.z + z), Blocks.AIR)


## Dans l'anse : un ponton sur ses pieux, une marche sous l'eau, et un trou au fond ; dans la
## fosse de trois, un plancher à sec, sous le niveau de la mer.
func _batir() -> void:
	for x in range(810, 815):
		for z in range(1106, 1109):
			world.apply_block_change(Vector3i(x, WS.SEA_LEVEL, z), Blocks.PLANKS)
		for z: int in [1106, 1108]:
			for y in range(world.shape.surface_height(x, z), WS.SEA_LEVEL):
				if x % 2 == 0:
					world.apply_block_change(Vector3i(x, y, z), Blocks.LOG)
	for x in range(810, 814):
		world.apply_block_change(Vector3i(x, world.shape.surface_height(x, 1111), 1111), Blocks.PLANKS)
	var h := world.shape.surface_height(827, 1108)
	for d in 9:
		var q := Vector3i(826 + d % 3, h - 1, 1107 + d / 3)
		if world.shape.surface_height(q.x, q.z) > q.y:
			world.apply_block_change(q, Blocks.AIR)


func photo(nom: String, oeil: Vector3, vers: Vector3, champ: float, heure: float) -> void:
	if nom.begins_with("trou") and not _creuse:
		_creuse = true
		await _creuser()
	if (nom.begins_with("ouvrage") or nom == "trou_mer_fond") and not _bati:
		_bati = true
		_batir()
	if nom.begins_with("banc_"):
		await _photo_banc(nom, champ, heure)
	else:
		await super(nom, oeil, vers, champ, heure)
	if _film > 0.0 and nom == "ecart":
		await _film_ecart(nom)
	elif _film > 0.0:
		await _film_glisse(nom, oeil, vers)
	elif nom == "ecart" and _rafale > 0:
		await _photo_ecart(nom)
	else:
		for i in _rafale:
			for k in _pas:
				await process_frame
			await _garder(nom, i)


func _garder(nom: String, i: int) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("%s_%02d.png" % [nom, i]))


## Un poisson de près, là où il nage : le pays se charge d'abord, puis l'œil se pose.
func _photo_banc(nom: String, champ: float, heure: float) -> void:
	var b := _banc(SORTES[nom.get_slice("_", 1)])
	var cote: Vector3 = COTES[nom.get_slice("_", 2)]
	var m: Vector3 = b["milieu"]
	await super.photo(nom, m + Vector3(3.0, 0.5, 3.0), m, champ, heure)
	var nombre: int = Bancs.combien(b, VisualSettings.allure().reglage("poissons"))
	var i := -1 if nom.ends_with("_loin") else nombre / 2
	for essai in 3:
		_viser(b, i, nombre, cote)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(nom + ".png"))
	print("BANC ", nom, " : ", nombre, " poissons, ", b)


func _viser(b: Dictionary, i: int, nombre: int, cote: Vector3) -> void:
	var bancs: Node = VisualSettings.allure().bancs
	var ici: Array = Bancs.place(b, i, nombre, float(bancs._heure))
	var devant := Vector3(ici[1].x, 0.0, ici[1].y)
	var c: Vector3 = ici[0]
	c.y = clampf(c.y, minf(world.shape.surface_height(floori(c.x), floori(c.z)) - 0.1, WS.SEA_LEVEL - 0.42), WS.SEA_LEVEL - 0.42)
	var o := c + Vector3.UP.cross(devant) * cote.x + Vector3.UP * cote.y + devant * cote.z
	o.y = minf(maxf(o.y, world.shape.surface_height(floori(o.x), floori(o.z)) + 0.35), WS.SEA_LEVEL - 0.25)
	var d := c - o
	player.global_position = o - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	bancs._avant = {player: [player.global_position, 0.0, Bancs.CALME, Bancs.FUITE.x]} # il est là, immobile, depuis un moment


## Le banc de cette sorte le plus proche de l'anse.
func _banc(sorte: int) -> Dictionary:
	for b: Dictionary in Bancs.autour(world.shape, world.edits, ANSE, 120.0):
		if b["sorte"] == sorte:
			return b
	return {}


## Quelqu'un traverse un banc à la nage, de part en part.
func _photo_ecart(nom: String) -> void:
	var b := _banc(Bancs.Sorte.ARGENTIN)
	var c: Vector3 = Bancs.place(b, -1, 1, float(VisualSettings.allure().bancs._heure) + float(_rafale * _pas) / 24.0)[0]
	var cote := _cote_du_large(c)
	var travers := Vector3(-cote.z, 0.0, cote.x)
	var de := c + travers * 5.5
	var a := c - travers * 5.5
	var o := c + cote * 6.0 + Vector3(0.0, 0.5, 0.0)
	player.global_position = o - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	player.rotation.y = atan2(-(c - o).x, -(c - o).z)
	player.head.rotation.x = atan2((c - o).y, Vector2((c - o).x, (c - o).z).length())
	var id := passeur("Noam", de.x, de.z, a, "", Blocks.AIR, de.y - 0.9)
	for i in _rafale:
		for k in _pas:
			await process_frame
			var u := float(i * _pas + k) / (_rafale * _pas)
			(game.remote_players[id] as RemotePlayer).set_state([id, de.lerp(a, u) - Vector3(0, 0.9, 0), atan2(de.x - a.x, de.z - a.z), 0.0, Blocks.AIR])
		await _garder(nom, i)


func _regarder(o: Vector3, c: Vector3) -> void:
	var d := c - o
	player.global_position = o - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Une image de film, puis le pas suivant : ce qu'il a duré (s).
func _image(nom: String, k: int) -> float:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join("%s_%04d.jpg" % [nom, k]), 0.92)
	await process_frame
	return root.get_process_delta_time()


## L'heure du film, d'un coup : ni le ciel ni les poissons n'ont rien à rattraper.
func _mettre_a_l_heure() -> void:
	game.sky.running = false
	server.set_world_time(server.world_time)
	VisualSettings.allure().bancs._heure = NAN
	for i in 3:
		await process_frame


## L'œil glisse vers ce qu'il regarde, un peu de côté, à la nage.
func _film_glisse(nom: String, oeil: Vector3, vers: Vector3) -> void:
	var va := Vector3(vers.x - oeil.x, 0.0, vers.z - oeil.z).normalized()
	va = va.rotated(Vector3.UP, 0.7) * GLISSE
	await _mettre_a_l_heure()
	var t := 0.0
	var k := 0
	while t < _film:
		_regarder(oeil + va * (t - _film * 0.5), vers + va * (t - _film * 0.5) * 0.6)
		t += await _image(nom, k)
		k += 1
	print("FILM %s : %d images, %.1f s" % [nom, k, t])


## Quelqu'un traverse un banc à la nage ordinaire : il s'ouvre, puis se referme derrière.
func _film_ecart(nom: String) -> void:
	var bancs: Node = VisualSettings.allure().bancs
	var b := _banc(Bancs.Sorte.ARGENTIN)
	await _mettre_a_l_heure()
	const ATTEND := 1.5
	const LARGE := 6.5 # de part et d'autre du banc
	var duree := 2.0 * LARGE / (WS.PLAYER_WALK_SPEED * WS.SWIM_SPEED_FACTOR)
	var c: Vector3 = Bancs.place(b, -1, 1, float(bancs._heure) + ATTEND + duree * 0.5)[0]
	var cote := _cote_du_large(c)
	var travers := Vector3(-cote.z, 0.0, cote.x)
	var o := c + cote * 6.5 + Vector3(0.0, 0.5, 0.0)
	var id := passeur("Noam", c.x + travers.x * LARGE, c.z + travers.z * LARGE, c, "", Blocks.AIR, c.y - 0.9)
	var t := 0.0
	var k := 0
	while t < _film:
		var ici: Vector3 = Bancs.place(b, -1, 1, float(bancs._heure))[0]
		_regarder(o, c.lerp(ici, 0.6))
		var u := clampf((t - ATTEND) / duree, 0.0, 1.0)
		(game.remote_players[id] as RemotePlayer).set_state([id, c + travers * LARGE * (1.0 - 2.0 * u) - Vector3(0, 0.9, 0), atan2(travers.x, travers.z), 0.0, Blocks.AIR])
		t += await _image(nom, k)
		k += 1
	print("FILM %s : %d images, %.1f s" % [nom, k, t])


## Le côté d'où l'on voit `c` avec le plus d'eau derrière soi.
func _cote_du_large(c: Vector3) -> Vector3:
	var mieux := Vector3.RIGHT
	var fond := INF
	for k in 16:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 16.0)
		var h := -INF
		for r: float in [3.0, 6.0]:
			h = maxf(h, world.shape.surface_height(floori(c.x + d.x * r), floori(c.z + d.z * r)))
		for r: float in [-5.5, 5.5]:
			h = maxf(h, world.shape.surface_height(floori(c.x - d.z * r), floori(c.z + d.x * r)))
		if h < fond:
			fond = h
			mieux = d
	return mieux
