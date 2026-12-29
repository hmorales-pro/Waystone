extends "res://tools/vues.gd"
## Les silhouettes d'essai des grandes créatures, dans le vrai pays, à leur vraie
## taille (docs/plan_creatures.md §8, essai 0). Rien n'est branché dans le jeu :
##   godot --path . --resolution 1280x720 -s tools/silhouettes.gd -- --out=DOSSIER
##     [--qui=dragon,tortue,geant] [--lettres=A,B,C] [--prises=loin,pres,cent]
## loin : en noir ; pres : une seule teinte, avec le Passeur ; cent : en noir à
## 160 blocs, au champ du jeu et à la définition d'un écran de 1080 lignes.

const Formes := preload("res://tools/creatures/formes.gd")
const NOIR := Color(0.035, 0.04, 0.055)
const ARGILE := Color("6f6a62")
## Champ de 720 lignes où un point vaut un point d'un écran de 1080 (champ 80°).
const CHAMP_ECRAN := 58.45

## Par créature et par prise : [créature x, hauteur au-dessus du sol, z ; cap
## (degrés) ; œil x, hauteur, z ; visée (hauteur au-dessus de la créature) ;
## champ ; heure ; virage : ailes penchées (degrés)].
const LIEUX := {
	"dragon": {
		"loin": [Vector3(800, 40, 1085), -35.0, Vector3(744, 14.5, 1008), 0.0, 24.0, 0.335, -42.0],
		"pres": [Vector3(735, 0, 1075), 150.0, Vector3(752, 2.2, 1100), 3.6, 42.0, 0.36],
		"cent": [Vector3(870, 60, 1103), -35.0, Vector3(744, 14.5, 1008), 0.0, CHAMP_ECRAN, 0.335, -42.0],
	},
	"tortue": {
		"loin": [Vector3(888, 0, 1110), 20.0, Vector3(838, 4.0, 1122), 1.5, 32.0, 0.36],
		"pres": [Vector3(888, 0, 1110), 60.0, Vector3(866, 10.0, 1122), -0.2, 46.0, 0.36],
		"cent": [Vector3(960, 0, 1130), 0.0, Vector3(801, 9.0, 1110), 1.5, CHAMP_ECRAN, 0.36],
	},
	"geant": {
		"loin": [Vector3(500, 0, 920), -160.0, Vector3(544, 1.3, 920), 6.0, 32.0, 0.72],
		"pres": [Vector3(500, 0, 920), -160.0, Vector3(520, 2.2, 931), 4.8, 44.0, 0.37],
		"cent": [Vector3(500, 0, 920), -160.0, Vector3(657, 24.0, 920), 6.0, CHAMP_ECRAN, 0.72],
	},
}
var qui := PackedStringArray(["dragon", "tortue", "geant"])
var lettres := PackedStringArray(["A", "B", "C"])
var prises := PackedStringArray(["loin", "pres", "cent"])


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qui="):
			qui = a.trim_prefix("--qui=").split(",")
		elif a.begins_with("--lettres="):
			lettres = a.trim_prefix("--lettres=").split(",")
		elif a.begins_with("--prises="):
			prises = a.trim_prefix("--prises=").split(",")
	voulues = ["aucune"]
	root.disable_3d = true # rien à dessiner avant la première photo
	await super()


func _preparer() -> void:
	root.disable_3d = true
	for q: String in qui:
		for p: String in prises:
			await _prise(q, p)


func _prise(q: String, p: String) -> void:
	var l: Array = LIEUX[q][p]
	var o: Vector3 = l[0]
	o.y += sol(o.x, o.z)
	var oeil := _pose(l[2])
	var vise := o + Vector3.UP * float(l[3])
	var cap := Basis(Vector3.UP, deg_to_rad(l[1]))
	if p == "pres":
		_passeurs(q, o, cap)
	await _aller(oeil, vise, l[4], l[5])
	for lettre: String in lettres:
		if q == "geant" and p == "pres": # hors de la main ouverte de l'arche
			var r := o + cap * (Vector3(-3.0, 0, -12.2) if lettre == "C" else Vector3(-0.6, 0, -8.8))
			passeur("Ysolde", r.x, r.z, o)
			_montrer(["Ysolde"])
		var v = Formes.fait(q, lettre, "pres" if p == "pres" else "loin")
		var m := MeshInstance3D.new()
		m.mesh = v.maillage()
		var mat := StandardMaterial3D.new()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 1.0
		mat.metallic_specular = 0.0
		mat.albedo_color = ARGILE if p == "pres" else NOIR
		if p != "pres":
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material_override = mat
		game.add_child(m)
		m.global_transform = Transform3D(cap * Basis(Vector3.BACK, deg_to_rad(l[6] if l.size() > 6 else 0.0)), o)
		root.disable_3d = false
		server.set_world_time(l[5])
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("%s_%s_%s.png" % [q, lettre, p]))
		root.disable_3d = true
		print("SILHOUETTE %s %s %s : %d triangles, %.0f blocs, boîte %s" % [q, lettre, p, v.triangles(), oeil.distance_to(o), m.mesh.get_aabb().size])
		m.free()
		if q == "geant" and p == "pres":
			(game.remote_players[_gens["Ysolde"]] as Node3D).visible = false
			_gens.erase("Ysolde")
	_montrer([])


func _passeurs(q: String, o: Vector3, cap: Basis) -> void:
	if q == "tortue":
		var r := o + cap * Vector3(-12.6, 0, 0.5)
		var b := passeur("Noam", r.x, r.z, o, "", Blocks.AIR, float(WS.SEA_LEVEL) + 0.4)
		radeau(902, r.x, r.z, atan2(r.x - o.x, r.z - o.z), b)
		_montrer(["Noam"])
	elif q == "dragon":
		var r := o + cap * Vector3(-3.5, 0, -12.5)
		passeur("Ysolde", r.x, r.z, o)
		_montrer(["Ysolde"])


func _aller(oeil: Vector3, vise: Vector3, champ: float, heure: float) -> void:
	var t0 := Time.get_ticks_msec()
	player.global_position = oeil - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	var d := vise - oeil
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	player.camera.fov = champ
	server.set_world_time(heure)
	var n := 0
	while n < 30 or not _pret(oeil):
		await process_frame
		n += 1
		if Time.get_ticks_msec() - t0 > 40000:
			print("ATTENTION : chargement trop long")
			break
	if game.allure_data != null:
		game.allure_data.eveiller()
	print("ARRIVÉE en %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
