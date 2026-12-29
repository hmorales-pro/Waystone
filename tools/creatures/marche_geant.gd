extends "res://tools/silhouettes.gd"
## Le géant de mousse qui marche dans la vraie forêt (à l'écran) :
##   godot --path . --resolution 1280x720 -s tools/creatures/marche_geant.gd -- --out=DOSSIER
##     [--pas=0,0.25,0.5,0.75] (images : instants, comptés en pas, sur un pré, de jour)
##     [--cote=cote|face|dos|trois] [--heure=0.93] [--penche=1] [--qualite=basse] [--loin=20]
##     [--accueil] (film : il s'arrête devant quelqu'un et se penche) [--assis --pas=0,0.5,1] (il s'assied : parts) [--foret] (dans les arbres) [--film=6] (secondes, 15 images par seconde) [--suit]

var pas := PackedFloat32Array()
var cote := "trois"
var heure := 0.40
var penche := 0.0
var loin := 20.0
var foret := false
var film := 0.0
var suit := false
var accueil := false
var assis := false
var lui := Vector3.ZERO
var vue: GiantView
var marche: GiantWalk


func _preparer() -> void:
	root.disable_3d = true
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--pas": pas = PackedFloat32Array(Array(v.split(",")).map(func(x: String) -> float: return float(x)))
			"--cote": cote = v
			"--heure": heure = float(v)
			"--penche": penche = float(v)
			"--loin": loin = float(v)
			"--foret": foret = true
			"--film": film = float(v)
			"--suit": suit = true
			"--accueil": accueil = true
			"--assis": assis = true
	var t0 := Time.get_ticks_msec()
	GiantView.prepare(VisualSettings.quality())
	vue = GiantView.new()
	vue.dress(world.relief.allure, VisualSettings.quality())
	game.add_child(vue)
	print("VUE maillage : %d ms, %d triangles" % [Time.get_ticks_msec() - t0, vue.body.mesh.surface_get_array_index_len(0) / 3])
	var lieu := _lieu()
	var droit: Vector3 = lieu[1]
	if assis: # `--pas` : parts du temps qu'il met à s'asseoir
		for k in pas.size():
			pas[k] = pas[k] * GiantWalk.SIT / WS.GREAT_GIANT_STEP
	marche = GiantWalk.make(lieu[0] if not assis else (lieu[0] as PackedVector3Array).slice(1, 5), 0.0, {3: 60.0} if accueil else {})
	var milieu := marche.points[2].lerp(marche.points[3], 0.5)
	var bout := marche.points[marche.points.size() - 1]
	var vers := {"cote": droit, "face": Vector3.ZERO, "dos": Vector3.ZERO, "trois": droit}[cote] as Vector3
	var avant := (bout - marche.points[2]).normalized()
	vers += avant * float({"cote": 0.0, "face": 1.0, "dos": -1.0, "trois": 0.75}[cote])
	var oeil := milieu + vers.normalized() * loin
	oeil.y = sol(oeil.x, oeil.z) + 1.7
	await _aller(oeil, milieu + Vector3.UP * (4.0 if penche > 0.0 or accueil else 5.5), 50.0, heure)
	var r := milieu + (droit * 0.35 + avant).normalized() * (8.5 if foret else 6.8)
	lui = Vector3(r.x, sol(r.x, r.z), r.z)
	if not foret or penche > 0.0 or accueil:
		passeur("Ysolde", r.x, r.z, milieu)
		_montrer(["Ysolde"])
	root.disable_3d = false
	for k in pas.size():
		await _image((2.0 + pas[k]) * WS.GREAT_GIANT_STEP, 0.2, oeil, "pas%02d" % k)
	if film > 0.0:
		var depart := (1.25 if accueil else 1.6) * WS.GREAT_GIANT_STEP
		for i in 40: # le sillage
			_poser(depart - (40 - i) * 0.25, 0.25)
		for k in roundi(film * 15.0):
			await _image(depart + k / 15.0, 1.0 / 15.0, oeil, "film_%04d" % k, 1)


func _poser(t: float, delta: float) -> void:
	var m := marche.moment(t)
	var pose := GiantPose.walking(marche, m, t, penche) if penche > 0.0 else GiantPose.living(marche, m, t)
	var sortie := smoothstep(0.7, 1.0, maxf(marche.bow(m), penche))
	var gens: Array[Vector3] = []
	if sortie > 0.0:
		gens.append(lui)
	vue.show_pose(pose, marche.body(m), delta, Vector2(0, 0.10 * sin(TAU * m.t)), sortie, gens, marche.seat(m))


func _image(t: float, delta: float, oeil: Vector3, nom: String, images := 4) -> void:
	_poser(t, delta)
	if suit:
		var d := vue.global_position + Vector3.UP * 6.0 - oeil
		player.rotation.y = atan2(-d.x, -d.z)
		player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	for i in images:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if nom.begins_with("film"):
		img.save_jpg(out.path_join(nom + ".jpg"), 0.92)
	else:
		img.save_png(out.path_join(nom + ".png"))
		print("VUE %s" % nom)


## Neuf coins en ligne droite, et le côté d'où regarder : sans un arbre, ou bien dans les
## arbres avec une vue dégagée. -> [points, vers l'œil]
func _lieu() -> Array:
	var sites := GiantSites.make(shape)
	var mieux := []
	var note := INF
	var but := Vector2i(500, 920) / 6 if foret else Vector2i(752, 1100) / 6
	for dz in range(-30, 31):
		for dx in range(-30, 31):
			var c := but + Vector2i(dx, dz)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var pts := PackedVector3Array()
				for i in 9:
					if is_nan(sites.foot(c + d * i)):
						break
					pts.append(sites.point(c + d * i))
				if pts.size() < 9:
					continue
				var pente := 0.0
				var arbres := 0
				for i in 9:
					pente = maxf(pente, absf(pts[i].y - pts[4].y))
					for e: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
						arbres += int(WorldFeatures.tree_cell(shape, (c + d * i + e).x, (c + d * i + e).y).w != 0)
				for s: float in [-1.0, 1.0]:
					var droit := Vector3(d.y, 0, d.x) * s
					var gene := 0
					var vu := (droit + Vector3(d.x, 0, d.y) * 0.75).normalized() if cote == "trois" else droit
					for k in range(2, int(loin / 3.0) + 1):
						var p := pts[4] + vu * k * 3.0
						var q := Vector2i(floori(p.x / 6), floori(p.z / 6))
						gene += int(WorldFeatures.tree_cell(shape, q.x, q.y).w != 0)
						gene += 2 * int(absf(sol(p.x, p.z) - pts[4].y) > 3.0)
					var n := pente * 1.5 + gene * 3.0 + (-arbres * 0.8 if foret else arbres * 2.0) + Vector2(dx, dz).length() * 0.02
					if n < note:
						note = n
						mieux = [pts, droit]
						print("ESSAI lieu %s, note %.1f, %d arbres, gêne %d" % [pts[4], n, arbres, gene]) if n < -2.0 else null
	return mieux
