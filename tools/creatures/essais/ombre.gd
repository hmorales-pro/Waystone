extends "res://tools/dragon_endormi.gd"
## Essai 2 (docs/plan_creatures.md §8) : l'ombre du dragon à 60 blocs de haut, l'après-midi,
## et le dragon au loin. L'image avec lui moins l'image sans lui. Rien n'est branché.
##   godot --path . --resolution 1280x720 -s tools/creatures/essais/ombre.gd -- --out=DOSSIER
##     --qualite=basse|moyenne|haute [--relief=0] [--style=blocs]
## On continue si l'ombre, visée d'après DayCycle, tombe à 8 blocs ou moins du joueur,
## et assombrit le sol d'au moins 12 % ; sinon, une tache peinte.

const HEURES := [0.521, 0.583, 0.645]


func _preparer() -> void:
	var o := Vector3(764, 0, 1066) # un pré loin de l'ombre des montagnes
	o.y = sol(o.x, o.z)
	var nom := "%s%s" % [VisualSettings.quality(), "" if VisualSettings.relief() else "_cubes"]
	var tenu := true
	for h: float in HEURES:
		await _plonger(o, h)
		var vers := DayCycle.sun_direction(h)
		var dragon := _dragon(o + vers * (60.0 / vers.y))
		dragon.visible = false
		var sans := await _image()
		dragon.visible = true
		var avec := await _image()
		dragon.free()
		var m := Vector2.ZERO
		var n := 0
		var fonce := 0.0
		for y in range(0, 720, 4):
			for x in range(0, 1280, 4):
				var a := sans.get_pixel(x, y).get_luminance()
				var b := avec.get_pixel(x, y).get_luminance()
				if a > 0.02 and b < a * 0.94:
					n += 1
					m += Vector2(x, y)
					fonce += 1.0 - b / a
		var ecart := INF
		if n > 40:
			m /= n
			var p: Vector3 = player.camera.project_position(m, 45.0)
			ecart = Vector2(p.x - o.x, p.z - o.z).length()
			fonce /= n
		avec.save_png(out.path_join("ombre_%s_%d.png" % [nom, roundi(h * 24)]))
		tenu = tenu and ecart <= 8.0 and fonce >= 0.12
		print("ESSAI 2 %s %.1f h : %d points changés, ombre à %.1f blocs du joueur, sol plus sombre de %.0f %%" % [nom, h * 24, n, ecart, fonce * 100])
	print("ESSAI 2 %s ombre : %s" % [nom, "TENU" if tenu else "PAS TENU"])
	if OS.get_cmdline_user_args().has("--lointain"):
		for d: float in [100.0, 300.0, 600.0]:
			var oeil := _pose(Vector3(744, 14.5, 1008))
			var vers := Vector3(336, 0, 222).normalized()
			var p := oeil + vers * d
			p.y = maxf(sol(p.x, p.z), oeil.y - 20.0) + 60.0
			await _aller(oeil, p, CHAMP_ECRAN, 0.58)
			var dragon := _dragon(p)
			dragon.visible = false
			var sans := await _image()
			dragon.visible = true
			var avec := await _image()
			dragon.free()
			var n := 0
			var force := 0.0
			for y in range(200, 520):
				for x in range(440, 840):
					var e := absf(sans.get_pixel(x, y).get_luminance() - avec.get_pixel(x, y).get_luminance())
					if e > 0.03:
						n += 1
						force += e
			avec.save_png(out.path_join("lointain_%s_%d.png" % [nom, d]))
			print("ESSAI 2 %s à %d blocs : %d points, contraste %.2f" % [nom, oeil.distance_to(p), n, force / maxf(n, 1)])


func _dragon(p: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Retenues.fait("dragon", "vol", "loin").maillage()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://tools/creatures/mousse.gdshader")
	m.material_override = mat
	game.add_child(m)
	m.global_position = p
	return m


## L'œil à 45 blocs au-dessus du joueur, droit vers le bas.
func _plonger(o: Vector3, h: float) -> void:
	if VisualSettings.relief():
		await _aller(o + Vector3(0, 45, 0.4), o, 50.0, h)
		return
	# En cubes, le terrain voxel ne se dit jamais prêt pour une vue d'en haut : un temps fixe.
	player.global_position = o + Vector3(0, 45 - WS.PLAYER_EYE_HEIGHT, 0.4)
	player.rotation.y = 0.0
	player.head.rotation.x = -PI / 2 + 0.009
	player.camera.fov = 50.0
	server.set_world_time(h)
	await create_timer(5.0).timeout


func _image() -> Image:
	root.disable_3d = false
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var i := root.get_texture().get_image()
	root.disable_3d = true
	return i
