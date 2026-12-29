extends "res://tools/vues.gd"
## Essai « la vie sous l'eau » : des vues sous la mer, dans le monde de tools/vues.gd.
##   godot --path . --resolution 1280x720 -s tools/vues_eau.gd -- --out=DOSSIER --eau=fond,large
##   --rafale=N : N images de plus par vue, à --pas images l'une de l'autre (mouvement ;
##   lancer Godot avec --fixed-fps). Hauteur de l'œil comptée depuis la mer.

## nom -> [œil (y : depuis la mer), visée (y du monde), champ, heure]
const EAU := {
	"radeau_bas": [Vector3(822.5, 2.3, 1105.5), Vector3(826.5, 61.0, 1108.5), 70.0, 0.42],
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
	"nenuphars": [Vector3(825.5, 1.5, 924.5), Vector3(831.5, 63.8, 918.5), 60.0, 0.42],
	"mare": [Vector3(814.5, 4.2, 930.5), Vector3(824.0, 62.5, 923.0), 70.0, 0.42],
	"fond_soir": [Vector3(836.0, -7.2, 1114.0), Vector3(822.0, 55.2, 1108.0), 75.0, 0.71],
	"fond_nuit": [Vector3(836.0, -7.2, 1114.0), Vector3(822.0, 55.2, 1108.0), 75.0, 0.93],
}
var _eau := PackedStringArray()
var _rafale := 0
var _pas := 2


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--eau="):
			_eau = a.trim_prefix("--eau=").split(",", false)
		elif a.begins_with("--rafale="):
			_rafale = int(a.trim_prefix("--rafale="))
		elif a.begins_with("--pas="):
			_pas = int(a.trim_prefix("--pas="))
	super()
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


func photo(nom: String, oeil: Vector3, vers: Vector3, champ: float, heure: float) -> void:
	await super(nom, oeil, vers, champ, heure)
	var id := 0
	var de := Vector3.ZERO
	var a := Vector3.ZERO
	if nom == "ecart" and _rafale > 0: # quelqu'un traverse le banc à la nage, de part en part
		var c := _coeur_du_banc(Vector2(842.0, 1107.0), float(_rafale * _pas) / 24.0)
		var cote := _cote_du_large(c)
		var travers := Vector3(-cote.z, 0.0, cote.x)
		de = c + travers * 5.5
		a = c - travers * 5.5
		var o := c + cote * 6.0 + Vector3(0.0, 0.5, 0.0)
		player.global_position = o - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
		player.rotation.y = atan2(-(c - o).x, -(c - o).z)
		player.head.rotation.x = atan2((c - o).y, Vector2((c - o).x, (c - o).z).length())
		id = passeur("Noam", de.x, de.z, a, "", Blocks.AIR, de.y - 0.9)
	for i in _rafale:
		for k in _pas:
			await process_frame
			if id > 0:
				var u := float(i * _pas + k) / (_rafale * _pas)
				(game.remote_players[id] as RemotePlayer).set_state([id, de.lerp(a, u) - Vector3(0, 0.9, 0), atan2(de.x - a.x, de.z - a.z), 0.0, Blocks.AIR])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("%s_%02d.png" % [nom, i]))


## Où sera, dans `dans` secondes, le milieu du banc argentin le plus proche de `ici` : le
## calcul de poisson.gdshader (place), à l'heure du dessin (--fixed-fps 12 : une image, un
## douzième de seconde).
func _coeur_du_banc(ici: Vector2, dans: float) -> Vector3:
	var bancs: GDScript = load("res://client/allure/peint/bancs.gd")
	var choix := {}
	for b: Dictionary in bancs.autour(world.shape, world.edits, ici, 60.0):
		var loin := Vector2(b["milieu"].x, b["milieu"].z).distance_to(ici)
		if b["sorte"] == 0 and (choix.is_empty() or loin < choix["loin"]):
			choix = b.merged({"loin": loin})
	var d: Array = bancs.BANCS[0]
	var ph: float = choix["phase"] * 17.0
	var u: float = ((Engine.get_process_frames() / 12.0 + dans) * float(d[2]) - 0.45 * float(d[6])) / float(choix["ampleur"]) + choix["phase"] * TAU
	var p: Vector3 = choix["milieu"] + Vector3(sin(u) + 0.40 * sin(2.1 * u + ph), 0.13 * sin(1.7 * u + ph * 2.0), cos(0.83 * u + ph) + 0.36 * sin(1.63 * u - ph)) * float(choix["ampleur"])
	print("BANC ", choix, " sera en ", p)
	return p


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
