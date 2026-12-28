extends "res://tools/dragon_endormi.gd"
## Le vrai dragon (DragonView), pose par pose, dans un pré du jeu (à l'écran) :
##   godot --path . --resolution 1280x720 -s tools/creatures/dragon_banc.gd -- --out=DOSSIER
##     [--poses=dort,debout,penche,vol,dessous,deroule,tete] [--heure=0.4] [--qualite=basse]

var poses := PackedStringArray(["dort", "deroule", "debout", "penche", "vol", "dessous", "tete"])
var heure := 0.4
var vue: DragonView


func _preparer() -> void:
	root.disable_3d = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--poses="):
			poses = a.trim_prefix("--poses=").split(",")
		elif a.begins_with("--heure="):
			heure = float(a.trim_prefix("--heure="))
	var t0 := Time.get_ticks_msec()
	DragonView.prepare(VisualSettings.quality())
	vue = DragonView.new()
	vue.dress(world.relief.allure)
	vue.set_fineness(VisualSettings.quality(), false)
	game.add_child(vue)
	print("VUE maillage : %d ms, %d triangles" % [Time.get_ticks_msec() - t0, vue.mesh.surface_get_array_index_len(0) / 3])
	var o := _replat()
	o.y = sol(o.x, o.z)
	server.set_world_time(heure)
	for i in 5:
		await process_frame
	var soleil := (game.find_children("*", "DirectionalLight3D", true, false)[0] as Node3D).global_basis.z
	var face := Vector3(soleil.x, 0, soleil.z).normalized()
	var cap := Basis(Vector3.UP, atan2(-face.x, -face.z))
	var sous := func(x: float, z: float) -> float:
		var p := cap * Vector3(x, 0, z)
		return sol(o.x + p.x, o.z + p.z) - o.y
	var corps := DragonBody.asleep(sous)
	for nom in poses:
		vue.transform = Transform3D(cap, o)
		var oeil := Vector3(4.0, 5.5, -15.0)
		var but := Vector3(0, 1.4, 0)
		var champ := 50.0
		var pose: DragonPose
		var yeux := 1.0
		var tombee := 1.0
		var veine := 1.0
		var jardin := Vector3(0, -30, 0)
		match nom.get_slice("_", 0):
			"dort":
				pose = DragonPose.asleep(corps)
				yeux = 0.0
				tombee = 0.0
				veine = 0.0
				jardin = corps.garden_at()
				if nom == "dort_loin":
					oeil = Vector3(-24, 6, 26)
				elif nom == "dort_haut":
					oeil = Vector3(2, 15, 9)
			"deroule":
				pose = DragonPose.asleep(corps).mix(DragonPose.flying(), 0.5)
				vue.position.y += 12.0
				oeil = Vector3(10, 4, -24)
				but = Vector3(0, 12, 0)
			"debout":
				pose = DragonPose.standing(sous)
				pose.look(-0.5, -0.25, 1.0)
				oeil = Vector3(9.5, 3.0, -17)
				but = Vector3(0, 3.6, -2)
			"penche":
				pose = DragonPose.standing(sous, true)
				pose.look(-0.25, -0.3, 1.0)
				yeux = 0.8
				oeil = Vector3(5.5, 2.6, -14.5)
				but = Vector3(0, 2.6, -6)
			"tete":
				pose = DragonPose.standing(sous, true)
				yeux = 0.9
				oeil = Vector3(3.2, 3.3, -13.0)
				but = Vector3(0, 2.6, -9)
			"vol":
				pose = DragonPose.flying()
				pose.beat(0.1, 0.35)
				vue.position.y += 14.0
				oeil = Vector3(15, 9, -24)
				but = Vector3(0, 13.5, 0)
			"dessous":
				pose = DragonPose.flying()
				vue.position.y += 18.0
				oeil = Vector3(5, 1.8, -20)
				but = Vector3(0, 18, 0)
		vue.show_pose(pose, yeux, veine, tombee, jardin, 1.0 if nom in ["vol", "dessous"] else 0.5 if nom == "deroule" else 0.0)
		var e := o + cap * oeil
		e.y = maxf(sol(e.x, e.z) + 1.7, o.y + oeil.y)
		await _aller(e, o + cap * but, champ, heure)
		var r := o + cap * Vector3(3.0, 0, -9.5)
		passeur("Ysolde", r.x, r.z, o)
		_montrer(["Ysolde"])
		root.disable_3d = false
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("%s.png" % nom))
		root.disable_3d = true
		print("VUE %s" % nom)
