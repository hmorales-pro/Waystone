extends "res://tools/silhouettes.gd"
## Les silhouettes retenues, dans le vrai pays (docs/plan_creatures.md §8) :
##   godot --path . --resolution 1280x720 -s tools/dragon_endormi.gd -- --out=DOSSIER
##     [--vues=dort,quatrecents]
## dort : le dragon endormi, de loin (un rocher) puis de près, puis debout au
## même endroit. quatrecents : en noir à 400 blocs, champ et points du jeu.

const Retenues := preload("res://tools/creatures/retenues.gd")
var vues_dort := PackedStringArray(["dort", "quatrecents"])


func _preparer() -> void:
	root.disable_3d = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vues="):
			vues_dort = a.trim_prefix("--vues=").split(",")
	if vues_dort.has("dort"):
		await _dort()
	if vues_dort.has("quatrecents"):
		for l: Array in [["dragon", "vol", Vector3(1080, 64, 1230), Vector3(744, 14.5, 1008), -35.0, -42.0],
				["tortue", "route", Vector3(960, 0, 1130), Vector3.ZERO, 0.0, 0.0]]:
			var o: Vector3 = l[2]
			o.y += maxf(sol(o.x, o.z), float(WS.SEA_LEVEL) + 1.0)
			var oeil := _pose(l[3]) if l[3] != Vector3.ZERO else _degage(o, 400.0)
			await _aller(oeil, o, CHAMP_ECRAN, 0.335)
			await _photo("400_%s" % l[0], Retenues.fait(l[0], l[1], "loin"), Transform3D(Basis(Vector3.UP, deg_to_rad(l[4])) * Basis(Vector3.BACK, deg_to_rad(l[5])), o), true, oeil)


## Un œil debout à terre, à cette distance, que rien ne coupe.
func _degage(o: Vector3, loin: float) -> Vector3:
	var choix := Vector3.ZERO
	var gene := INF
	for i in 72:
		var e := o + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 72.0) * loin
		e.y = sol(e.x, e.z)
		var g := 100.0 if e.y < float(WS.SEA_LEVEL) + 1.0 else 0.0
		e.y = maxf(e.y, float(WS.SEA_LEVEL) + 1.0) + 2.6
		for k in range(1, 100):
			var p := e.lerp(o + Vector3.UP, k / 100.0)
			g += maxf(sol(p.x, p.z) - p.y + 1.0, 0.0)
		if g < gene:
			gene = g
			choix = e
	print("REPLAT œil %s, gêne %.1f" % [choix, gene])
	return choix


## Le replat le plus plat autour du lieu connu, sans tronc à 9 blocs.
func _replat() -> Vector3:
	var mieux := Vector3(735, 0, 1075)
	var note := INF
	for dx in range(-60, 61, 4):
		for dz in range(-60, 61, 4):
			var bas := INF
			var haut := -INF
			for i in range(-6, 7, 3):
				for j in range(-6, 7, 3):
					var y := sol(735 + dx + i, 1075 + dz + j)
					bas = minf(bas, y)
					haut = maxf(haut, y)
			var n := haut - bas + Vector2(dx, dz).length() * 0.01
			if n < note and bas > 40.0:
				note = n
				mieux = Vector3(735 + dx, 0, 1075 + dz)
	print("REPLAT %s, note %.2f" % [mieux, note])
	return mieux


func _dort() -> void:
	var o := _replat()
	o.y = sol(o.x, o.z)
	server.set_world_time(0.4)
	for i in 5:
		await process_frame
	var soleil := (game.find_children("*", "DirectionalLight3D", true, false)[0] as Node3D).global_basis.z
	# Face au regard de près, le soleil dans le dos de celui qui regarde.
	var face := Vector3(soleil.x, 0, soleil.z).normalized()
	var cap := Basis(Vector3.UP, atan2(-face.x, -face.z))
	var sous := func(x: float, z: float) -> float:
		var p := cap * Vector3(x, 0, z)
		return sol(o.x + p.x, o.z + p.z) - o.y
	# Un œil dégagé : le cap où le terrain cache le moins.
	for v: Array in [["1_loin", 46.0, 40.0, 1.6], ["2_pres", 15.0, 52.0, 1.0]]:
		var choix := Vector3.ZERO
		var gene := INF
		for i in 13:
			var a := lerpf(-1.0, 1.0, i / 12.0) if v[0] == "2_pres" else lerpf(1.6, 2.6, i / 12.0)
			var e := o + face.rotated(Vector3.UP, a) * float(v[1])
			e.y = sol(e.x, e.z) + 2.2 + (1.6 if v[0] == "2_pres" else 0.0)
			var g := 0.0
			for k in range(1, 12):
				var p := e.lerp(o + Vector3.UP, k / 12.0)
				g += maxf(sol(p.x, p.z) - p.y + 0.5, 0.0) * 3.0
			g += absf(e.y - o.y - 4.0) * 0.1 + (absf(a) * 0.5 if v[0] == "2_pres" else 0.0)
			if g < gene:
				gene = g
				choix = e
		await _aller(choix, o + Vector3.UP * float(v[3]), v[2], 0.4)
		if v[0] == "2_pres":
			var r := o + (choix - o).normalized().rotated(Vector3.UP, 0.5) * 8.6
			passeur("Ysolde", r.x, r.z, o)
			_montrer(["Ysolde"])
		await _photo(v[0], Retenues.fait("dragon", "dort", "pres", 1, sous), Transform3D(cap, o), false, choix)
		if v[0] == "2_pres":
			choix = o + (choix - o) * 1.6
			choix.y = sol(choix.x, choix.z) + 2.6
			await _aller(choix, o + Vector3.UP * 3.8, 50.0, 0.4)
			await _photo("3_debout", Retenues.fait("dragon", "pose", "pres", 1), Transform3D(Basis(Vector3.UP, atan2(o.x - choix.x, o.z - choix.z) + 0.75), o), false, choix)


func _photo(nom: String, v, t: Transform3D, noir: bool, oeil: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = v.maillage()
	if noir:
		var mat := StandardMaterial3D.new()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = NOIR
		m.material_override = mat
	else:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://tools/creatures/mousse.gdshader")
		m.material_override = mat
	game.add_child(m)
	m.global_transform = t
	root.disable_3d = false
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(nom + ".png"))
	root.disable_3d = true
	print("VUE %s : %d triangles, %.0f blocs" % [nom, v.triangles(), oeil.distance_to(t.origin)])
	m.free()
