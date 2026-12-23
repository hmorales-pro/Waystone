extends SceneTree
## Étape 0 des filons : un rocher veiné se lit-il ? Rend, sans lancer le jeu, un
## rocher posé sur un sol nu, sous le ciel du jeu (SkyController) et à sa focale :
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan \
##     --resolution 1280x720 -s tools/vein_forms_sheet.gd -- --out=DOSSIER [--vues=q_,nuit_]
## Pour chaque vue, l'image et son masque (roche en vert, veine en rouge, fleurs
## en bleu), qui sert à mesurer le contraste et la taille des brins.
##
## Deux dessins à comparer :
## - A : un seul trait, plus gros du côté de la source ;
## - B : core/vein_marks.gd, des brins qui se rejoignent du côté de la source.
## Le maillage et les matières d'ici ne servent qu'à cette question : ceux du jeu
## viendront avec le style retenu, sur le même dessin (VeinMarks).

const AXES := Vector3(1.75, 1.0, 1.05) # demi-axes d'un rocher (blocs) ; x : la source
const SUNK := 0.2 # hauteur du centre
const PLANES := 15
const ROCK_COLOR := Color("77726b")
const VEIN_SLEEP := Color("d8b052") # or terni
const VEIN_AWAKE := Color("f3cf6a")
const VEIN_EDGE := Color("3a2c1a")
const PETAL := Color("f6efe0")
const PETAL_HEART := Color("e6a92e")
const STEM := Color("4f7f36")
const GROUND_COLOR := Color("6d9c46")
const MOONLIT := Color("c9d4e6") # reflet de lune d'une veine endormie
const SETTLE := 4 # images avant la photo
const NIGHT := 0.0
const DAY := 0.36
const DUSK := 0.72
## Demi-largeurs au gros bout, dessin A (en demi-longueurs de rocher).
const WEDGE := {VeinSites.Form.RICH: 0.24, VeinSites.Form.FORK: 0.17, VeinSites.Form.THIN: 0.12}

var out := "/tmp"
var only := PackedStringArray()
var _box: Node3D
var _camera: Camera3D
var _env: WorldEnvironment
var _sky: SkyController
var _masks := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--vues="):
			only = a.trim_prefix("--vues=").split(",", false)
	_run.call_deferred()


## [nom, dessin, aspect, éveillé, distance (blocs), angle de l'œil autour du
## rocher (degrés, 0 : du côté de la source), heure, reflet de lune, graine].
func _views() -> Array:
	var v: Array = []
	# Les questions : le premier rocher seul, trois points de vue par dessin.
	# (0 : la source vient vers nous ; 90 : elle est à droite ; 180 : droit devant ; 270 : à gauche).
	var angles := [70, 250, 140, 300]
	for i in angles.size():
		v.append(["q_A%d" % (i + 1), "A", VeinSites.Form.THIN, false, 4.2, angles[i], DAY, 0.0, 11 + i])
		v.append(["q_B%d" % (i + 1), "B", VeinSites.Form.THIN, false, 4.2, angles[i], DAY, 0.0, 11 + i])
	for f in 3:
		for d in ["A", "B"]:
			v.append(["aspect_%s%d" % [d, f], d, f, false, 5.0, 115, DAY, 0.0, 21])
	for d: float in [10.0, 24.0, 40.0]:
		v.append(["loin_endormi_%d" % int(d), "B", VeinSites.Form.THIN, false, d, 150, DAY, 0.0, 21])
		v.append(["loin_eveille_%d" % int(d), "B", VeinSites.Form.THIN, true, d, 150, DAY, 0.0, 21])
		v.append(["soir_endormi_%d" % int(d), "B", VeinSites.Form.THIN, false, d, 150, DUSK, 0.0, 21])
	for d: float in [5.0, 10.0, 16.0, 24.0]:
		v.append(["nuit_nu_%d" % int(d), "B", VeinSites.Form.THIN, false, d, 150, NIGHT, 0.0, 21])
		v.append(["nuit_reflet_%d" % int(d), "B", VeinSites.Form.THIN, false, d, 150, NIGHT, 0.30, 21])
		v.append(["nuit_eveille_%d" % int(d), "B", VeinSites.Form.THIN, true, d, 150, NIGHT, 0.0, 21])
	v.append(["eveil_avant", "B", VeinSites.Form.FORK, false, 5.0, 60, DAY, 0.0, 23])
	v.append(["eveil_apres", "B", VeinSites.Form.FORK, true, 5.0, 60, DAY, 0.0, 23])
	return v


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	_stage()
	var t0 := Time.get_ticks_msec()
	for view: Array in _views():
		var name: String = view[0]
		if only.is_empty() or Array(only).any(func(p: String) -> bool: return name.begins_with(p)):
			await _shoot(view)
	print("%d ms" % (Time.get_ticks_msec() - t0))
	quit()


## Le ciel et les lumières de scenes/game.tscn, un sol nu.
func _stage() -> void:
	var game: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	for name: String in ["WorldEnvironment", "Sun", "Moon"]:
		var n := game.get_node(name)
		game.remove_child(n)
		n.owner = null
		root.add_child(n)
	game.free()
	_env = root.get_node("WorldEnvironment")
	_sky = SkyController.new()
	_sky.sun = root.get_node("Sun")
	_sky.moon = root.get_node("Moon")
	_sky.world_environment = _env
	root.add_child(_sky)
	_camera = Camera3D.new()
	_camera.fov = WS.FP_VIEW_FOV
	root.add_child(_camera)
	_camera.make_current()
	_box = Node3D.new()
	root.add_child(_box)


func _shoot(view: Array) -> void:
	for n in _box.get_children():
		_box.remove_child(n)
		n.queue_free()
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	ground.material_override = _paint(GROUND_COLOR)
	_box.add_child(ground)
	var rock := Rock.new(int(view[8]))
	var awake: bool = view[3]
	var glow := Color.BLACK
	if awake and view[6] == NIGHT:
		glow = VEIN_AWAKE * 0.55
	elif view[7] > 0.0:
		glow = MOONLIT * float(view[7])
	_part(rock.body(), ROCK_COLOR, Color.BLACK, "roche")
	_part(rock.veins(view[1], view[2], 1.35, 0.012, int(view[8]) % 2 == 0), VEIN_EDGE, Color.BLACK, "bord")
	_part(rock.veins(view[1], view[2], 1.0, 0.03, int(view[8]) % 2 == 0), VEIN_AWAKE if awake else VEIN_SLEEP, glow, "veine")
	if awake:
		var bloom := rock.flowers()
		_part(bloom[0], STEM, Color.BLACK, "fleurs")
		_part(bloom[1], PETAL, Color.BLACK, "fleurs")
		_part(bloom[2], PETAL_HEART, Color.BLACK, "fleurs")
	var a := deg_to_rad(view[5])
	var from := Vector3(cos(a), 0.0, sin(a)) * float(view[4]) + Vector3.UP * WS.PLAYER_EYE_HEIGHT
	_camera.look_at_from_position(from, Vector3(0, 0.45, 0))
	_sky.time = 3.0 + float(view[6])
	_sky.apply()
	_env.environment.background_mode = Environment.BG_SKY
	_env.environment.fog_enabled = true
	await _save("%s.png" % view[0])
	# Le masque : couleurs pures, sans lumière.
	var ink := {"roche": Color.GREEN, "bord": Color.GREEN, "veine": Color.RED, "fleurs": Color.BLUE}
	for n: MeshInstance3D in _box.get_children():
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = ink.get(n.get_meta("part", ""), Color.BLACK)
		n.material_override = m
	_env.environment.background_mode = Environment.BG_COLOR
	_env.environment.background_color = Color.BLACK
	_env.environment.fog_enabled = false
	await _save("%s.masque.png" % view[0])


func _save(name: String) -> void:
	for i in SETTLE:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name))


func _part(mesh: ArrayMesh, color: Color, glow: Color, part: String) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = _paint(color, glow)
	n.set_meta("part", part)
	_box.add_child(n)


static func _paint(color: Color, glow := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
	return m


## Un dos de roche : une boule rabotée par des plans, couchée dans le sens de la
## veine (+x : la source).
class Rock:
	var _normals: Array[Vector3] = []
	var _limits: Array[float] = []
	var _rng := RandomNumberGenerator.new()

	func _init(p_seed: int) -> void:
		_rng.seed = p_seed
		for i in PLANES:
			var y := 1.0 - 2.0 * (i + _rng.randf() * 0.8) / PLANES
			var t := i * 2.39996 + _rng.randf() * 0.9
			_normals.append(Vector3(cos(t) * sqrt(1.0 - y * y), y, sin(t) * sqrt(1.0 - y * y)))
			_limits.append(_rng.randf_range(0.74, 0.93))

	func point(d: Vector3) -> Vector3:
		var r := 1.0
		for i in _normals.size():
			var k := d.dot(_normals[i])
			if k > 0.05:
				r = minf(r, _limits[i] / k)
		return Vector3(0, SUNK, 0) + d * r * AXES

	func normal(d: Vector3) -> Vector3:
		var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var b := d.cross(t)
		const E := 0.05
		var n := (point((d + t * E).normalized()) - point((d - t * E).normalized())).cross(
			point((d + b * E).normalized()) - point((d - b * E).normalized())).normalized()
		return n if n.dot(d) > 0.0 else -n

	func body() -> ArrayMesh:
		var ico: Array = PropMeshes._icosphere(3)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for f: Vector3i in ico[1]:
			var a := point((ico[0][f.x] as Vector3).normalized())
			var b := point((ico[0][f.y] as Vector3).normalized())
			var c := point((ico[0][f.z] as Vector3).normalized())
			var n := (b - a).cross(c - a).normalized()
			if n.dot((a + b + c) / 3.0 - Vector3(0, SUNK, 0)) < 0.0:
				n = -n
			_tri(st, [a, b, c], [n, n, n])
		return st.commit()

	## Direction, depuis le centre, du point (x, y) du dessin (VeinMarks).
	static func _toward(x: float, y: float) -> Vector3:
		var q := Vector2(x * 0.95, y * 0.92).limit_length(0.97)
		return Vector3(q.x, sqrt(1.0 - q.length_squared()), q.y).normalized()

	func veins(design: String, form: int, wide: float, lift: float, mirror: bool) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lines: Array = []
		if design == "A":
			var line := PackedVector3Array()
			var trunk := VeinMarks.strands(VeinSites.Form.THIN, mirror)[0]
			for p in trunk:
				line.append(Vector3(p.x, p.y * 0.6, lerpf(0.025, WEDGE[form], (p.x + 1.0) / 2.0)))
			lines = [line]
		else:
			lines = VeinMarks.strands(form, mirror)
		for i in lines.size():
			_ribbon(st, lines[i], wide, lift, i == 0)
		return st.commit()

	func _ribbon(st: SurfaceTool, line: PackedVector3Array, wide: float, lift: float, trunk: bool) -> void:
		var dirs: Array[Vector3] = []
		var half: Array[float] = []
		if absf(line[0].y) > 0.9: # un brin de flanc sort de terre
			var side := _toward(line[0].x, line[0].y)
			for y: float in [-0.3, -0.1, 0.08]:
				dirs.append(Vector3(side.x, y, side.z).normalized())
				half.append(line[0].z * AXES.x * wide)
		for i in range(1, line.size()):
			for j in 6:
				var q := line[i - 1].lerp(line[i], j / 6.0)
				dirs.append(_toward(q.x, q.y))
				half.append(q.z * AXES.x * wide)
		var end := line[line.size() - 1]
		dirs.append(_toward(end.x, end.y))
		half.append(end.z * AXES.x * wide)
		if trunk: # le tronc plonge dans le sol
			for y: float in [0.12, -0.05, -0.25, -0.45]:
				dirs.append(Vector3(1.0, y, 0.0).normalized())
				half.append(end.z * AXES.x * wide)
		var sides: Array = []
		for i in dirs.size():
			var p := point(dirs[i])
			var ahead := point(dirs[mini(i + 1, dirs.size() - 1)]) - point(dirs[maxi(i - 1, 0)])
			var n := normal(dirs[i])
			var across := ahead.cross(n).normalized() * half[i]
			var row: Array = []
			for k: float in [-1.0, 0.0, 1.0]:
				# Chaque bord est reposé sur la roche, pas seulement l'axe.
				var on := (p + across * k - Vector3(0, SUNK, 0)) / AXES
				row.append([point(on.normalized()) + n * lift, n])
			sides.append(row)
		for i in range(1, sides.size()):
			for k in 2:
				var q: Array = [sides[i - 1][k], sides[i][k], sides[i][k + 1], sides[i - 1][k + 1]]
				for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
					_tri(st, t.map(func(v: Array) -> Vector3: return v[0]), t.map(func(v: Array) -> Vector3: return v[1]))

	## Le rocher éveillé : une touffe de hautes fleurs claires là où la veine
	## plonge, quelques-unes sur le dos. [tiges, pétales, cœurs]
	func flowers() -> Array:
		var parts: Array = []
		for i in 3:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			parts.append(st)
		for i in 26:
			var foot: Vector3
			if i < 17:
				foot = Vector3(_rng.randf_range(1.35, 2.35), 0.0, _rng.randf_range(-0.95, 0.95))
			else:
				foot = point(_toward(_rng.randf_range(-0.5, 0.75), _rng.randf_range(-0.6, 0.6)))
			var tall := _rng.randf_range(0.75, 1.55) if i < 17 else _rng.randf_range(0.35, 0.7)
			var head := foot + Vector3(_rng.randf_range(-0.12, 0.12), tall, _rng.randf_range(-0.12, 0.12))
			for turn in 2:
				var w := Vector3(cos(turn * PI / 2), 0, sin(turn * PI / 2)) * 0.022
				_quad(parts[0], foot - w, foot + w, head + w, head - w, Vector3.UP)
			var face := Vector3(_rng.randf_range(-0.7, 0.7), 1.0, _rng.randf_range(-0.7, 0.7)).normalized()
			var u := face.cross(Vector3.RIGHT).normalized()
			var v := face.cross(u)
			var size := _rng.randf_range(0.17, 0.25)
			for petal in 5:
				var t := TAU * petal / 5.0
				var d := u * cos(t) + v * sin(t)
				var e := face.cross(d) * size * 0.42
				_quad(parts[1], head, head + d * size * 0.6 - e, head + d * size, head + d * size * 0.6 + e, face)
			var c := size * 0.24
			_quad(parts[2], head + face * 0.012 - u * c, head + face * 0.012 - v * c, head + face * 0.012 + u * c,
				head + face * 0.012 + v * c, face)
		return parts.map(func(st: SurfaceTool) -> ArrayMesh: return st.commit())

	static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		_tri(st, [a, b, c], [n, n, n])
		_tri(st, [a, c, d], [n, n, n])

	## Un triangle, tourné vers sa normale (sens horaire vu de face).
	static func _tri(st: SurfaceTool, p: Array, n: Array) -> void:
		var out: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
		for i: int in ([0, 2, 1] if out.dot(n[0]) > 0.0 else [0, 1, 2]):
			st.set_normal(n[i])
			st.add_vertex(p[i])
