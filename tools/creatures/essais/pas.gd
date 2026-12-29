extends SceneTree
## Essai 3 (docs/plan_creatures.md §8) : le géant marche dans la forêt peinte. Il pose
## les pieds aux coins des cellules d'arbres, un pas de 6 blocs toutes les 6 s, et tourne
## d'équerre. On compare ses jambes aux vrais troncs dessinés (élargis, penchés), et ses
## pieds au sol montré. Rien n'est branché dans le jeu.
##   godot --headless --path . -s tools/creatures/essais/pas.gd [-- --graines=6 --lieux=6]
## Code 1 si une condition n'est pas tenue : aucun tronc touché (une racine frôlée de 0,2 bloc au plus) ; aucun pied qui flotte
## de plus de 0,3 bloc ; une route de 120 blocs dans neuf forêts sur dix.

const PAS := WS.TREE_CELL
const HANCHE := 9.0
const PIED := 0.83 # demi-largeur
const FLOTTE := 0.3
const FROLE := 0.2 # la mousse d'une jambe pliée peut frôler une racine en pente, pas plus
const RELIEF := 1.0 # dénivelé le plus grand sous un pied : la mousse en cache le reste
const MARCHE := 4.0
const LOIN := 20 # pas d'une route (120 blocs)

var allure: Allure
var _troncs := {}
var _lock := Mutex.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var graines := 6
	var lieux := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--graines="):
			graines = int(a.get_slice("=", 1))
		elif a.begins_with("--lieux="):
			lieux = int(a.get_slice("=", 1))
	ShownGround.prepare_tables()
	allure = VisualSettings.allure()
	for e in 8:
		for v in 2:
			_troncs[e * 2 + v] = _bois(allure.maillage_arbre(e, v, false))
	var r := []
	for i in graines * lieux:
		r.append({"graine": [183137, 4242, 90210, 60606, 7, 1234567, 99, 31415][i / lieux % 8] + 8 * (i / lieux / 8), "rang": i % lieux})
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(k: int) -> void: _lieu(r[k]), r.size(), -1, true))
	var routes := 0
	var forets := 0
	var pres := INF
	var flotte := 0.0
	var enfonce := 0.0
	var libres := Vector2.ZERO
	var instants := 0
	for x: Dictionary in r:
		if not x.has("route"):
			continue
		forets += 1
		routes += int(x["route"])
		libres += x["libres"]
		pres = minf(pres, x.get("pres", INF))
		flotte = maxf(flotte, x.get("flotte", 0.0))
		enfonce = maxf(enfonce, x.get("enfonce", 0.0))
		instants += x.get("instants", 0)
		if x.get("pres", INF) < -0.1:
			print("  serré : ", x["ou"])
	var tenu := forets > 0 and routes >= ceili(forets * 0.9) and pres > -FROLE and flotte <= FLOTTE
	print("ESSAI 3 : %d forêts, %d routes de 120 blocs trouvées ; %.0f %% des coins portent un pied ; tronc le plus proche d'une jambe : %.2f bloc (%d instants) ; pied au plus à %.2f au-dessus du sol, enfoncé de %.2f. %s" % [
		forets, routes, 100.0 * libres.x / maxf(libres.y, 1), pres, instants, flotte, enfonce, "TENU" if tenu else "PAS TENU"])
	quit(0 if tenu else 1)


## Points du tronc d'un maillage, racines rampantes et branches à part.
func _bois(m: ArrayMesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	if m == null:
		return out
	var a := m.surface_get_arrays(0)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for i in p.size():
		if uv[i].x == 0.0 and p[i].y > -0.2 and p[i].y < 4.0 and Vector2(p[i].x, p[i].z).length() < 1.1:
			out.append(p[i])
	return out


func _lieu(r: Dictionary) -> void:
	var shape := WorldShape.new(r["graine"])
	# Un joueur en pleine forêt ; la route passe à 30-60 blocs de lui (§3.3), par le
	# premier de douze coins tirés là d'où l'on va assez loin.
	var joueur := Vector2i.ZERO
	for i in 4000:
		var h := WorldFeatures.hash2(r["graine"], r["rang"], i)
		var c := Vector2i(20 + h % (WS.WORLD_SIZE / PAS - 40), 20 + (h >> 11) % (WS.WORLD_SIZE / PAS - 40))
		if shape.biome_at(c.x * PAS, c.y * PAS) == Biomes.FOREST:
			joueur = c
			break
	if joueur == Vector2i.ZERO:
		return
	var sols := {}
	var libres := Vector2.ZERO
	var depart := Vector2i.ZERO
	var venu := {}
	var but: Variant = null
	for e in 12:
		var h := WorldFeatures.hash2(r["graine"] + 1, r["rang"], e)
		depart = joueur + Vector2i(Vector2.from_angle(TAU * (h % 360) / 360.0) * lerpf(30.0, 60.0, (h >> 9) % 100 / 99.0) / PAS)
		sols[depart] = _pose(shape, depart)
		if is_nan(sols[depart].x):
			continue
		venu = {depart: depart}
		var file := [depart]
		while not file.is_empty() and venu.size() < 4000:
			var c: Vector2i = file.pop_front()
			if absi(c.x - depart.x) + absi(c.y - depart.y) >= LOIN:
				but = c
				break
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				var n := c + d
				if venu.has(n):
					continue
				if not sols.has(n):
					sols[n] = _pose(shape, n)
					libres += Vector2(0 if is_nan(sols[n].x) else 1, 1)
				if is_nan(sols[n].x) or absf(sols[n].x - sols[c].x) > MARCHE:
					continue
				venu[n] = c
				file.append(n)
		if but != null:
			break
	r["libres"] = libres
	r["route"] = but != null
	if but == null:
		return
	# La vraie marche du jeu (GiantWalk, GiantPose), tournants compris.
	var way := GiantSites.make(shape).way(depart, but)
	r["route"] = way.size() > 2
	if way.size() < 3:
		return
	var walk := GiantWalk.make(way, 0.0)
	var pres := INF
	var instants := 0
	for p in way:
		var s := _pose(shape, GiantSites.corner_near(Vector2(p.x, p.z)))
		r["flotte"] = maxf(r.get("flotte", 0.0), s.y)
		r["enfonce"] = maxf(r.get("enfonce", 0.0), s.z)
	for k in roundi(walk.duration * 4.0):
		var m := walk.moment(k * 0.25)
		var body := walk.body(m)
		var bones := GiantPose.walking(walk, m, k * 0.25).bones()
		for f: int in [0, 3]:
			var foot := body * bones[GiantPose.FOOT + f].origin
			var knee := body * bones[GiantPose.SHIN + f].origin
			var d := _tronc_proche(shape, foot, knee)
			if d < pres:
				pres = d
				var i := mini(m.step, way.size() - 2)
				r["ou"] = "%s, tournant %.0f, pied %s en l'air %.2f, t %.2f, pentes %.1f %.1f, virage d'avant %.0f" % [d, rad_to_deg((way[i] - way[i - 1]).signed_angle_to(way[i + 1] - way[i], Vector3.UP)), f / 3 == i % 2, walk.feet(m)[f / 3]["air"], m.t, way[i].y - way[i - 1].y, way[i + 1].y - way[i].y,
					rad_to_deg((way[maxi(i - 1, 0)] - way[maxi(i - 2, 0)]).signed_angle_to(way[i] - way[i - 1], Vector3.UP)) if i > 1 else 0.0]
			instants += 1
	r["pres"] = pres
	r["instants"] = instants


## [hauteur du pied, ce qui flotte, ce qui s'enfonce], ou NAN : pas de place.
func _pose(shape: WorldShape, c: Vector2i) -> Vector3:
	var bas := INF
	var haut := -INF
	for i in 9:
		var p := Vector2(c * PAS) + (Vector2.ZERO if i == 8 else Vector2.from_angle(TAU * i / 8.0) * PIED)
		var y := ShownGround.surface_y(shape, p.x, p.y)
		bas = minf(bas, y)
		haut = maxf(haut, y)
	if haut - bas > RELIEF or bas < WS.SEA_LEVEL + 0.2:
		return Vector3(NAN, 0, 0)
	var y := minf((bas + haut) * 0.5, bas + FLOTTE * 0.9)
	return Vector3(y, y - bas, haut - y)


## Du bord d'une jambe (pied, genou) au tronc dessiné le plus proche.
func _tronc_proche(shape: WorldShape, pied: Vector3, genou: Vector3) -> float:
	var d := INF
	var c := Vector2i(floori(pied.x / PAS), floori(pied.z / PAS))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var t := WorldFeatures.tree_cell(shape, c.x + dx, c.y + dz)
			if t.w == 0:
				continue
			_lock.lock()
			var pose: Array = _poses.get([shape.world_seed, t], [])
			_lock.unlock()
			if pose.is_empty():
				pose = ForetView.pose_de(shape, allure, t, allure.has_method("buissons"))
				_lock.lock()
				_poses[[shape.world_seed, t]] = pose
				_lock.unlock()
			if not _troncs.has(pose[0]):
				continue
			for p: Vector3 in _troncs[pose[0]]:
				var q: Vector3 = pose[1] * p
				var s := Geometry3D.get_closest_point_to_segment(q, pied, genou)
				var gros := lerpf(0.83, 0.45, clampf((s.y - pied.y) / 1.2, 0.0, 1.0))
				d = minf(d, q.distance_to(s) - gros)
	return d


var _poses := {}
