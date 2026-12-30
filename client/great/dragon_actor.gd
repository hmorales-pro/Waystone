class_name DragonActor
extends Node3D
## Le jeu du dragon à l'écran : d'après ce que le serveur dit qu'il fait et l'heure de leur
## horloge, sa pose, ses yeux, ses regards, la mousse qui tombe. Tout est déduit ici, rien
## n'est envoyé ; à la même seconde, chacun voit la même chose, aux regards près.

const BREATH := 9.0
## Tout juste couché, il regarde encore un peu autour de lui, même la nuit.
const WATCHES := 25.0
## Où il regarde : la tête va à ce rythme, jamais d'un coup.
const LOOK_SPEED := 1.7

var field: GreatField
var view := DragonView.new()
var _allure: Allure
## Ce qui se voit en ce moment (tests et captures).
var eyes := 0.0
var shed := 0.0
var vein := 0.0
## Le jardin de son creux : là tant qu'il est couché, on y marche ; il se replie quand il se
## lève, et repousse où il se couche.
var grown := 1.0

var _asleep: DragonPose
var _curled: DragonBody # son corps roulé, là où il se couche
var _left: DragonPose # roulé, là d'où il est parti
var _garden := Vector3.ZERO
var _flight: DragonFlight
var _off := Transform3D.IDENTITY # ce qui reste d'un écart, effacé peu à peu
var _where := Transform3D.IDENTITY
var _landed: DragonPose
var _bowed: DragonPose
var _scene: DragonWaking
var _flakes: CPUParticles3D
var _gust: CPUParticles3D
var _flick := 0.0
var _head := Vector3.ZERO
var _look := Vector2.ZERO
var _look_part := 0.0
var _far := false
var _time := 0.0
var _phase := 0.0 # du battement d'ailes, en tours
var _was_asleep := true
var _watches := 0.0 # secondes où il garde encore les yeux ouverts, une fois posé


func _ready() -> void:
	_allure = field.world.relief.allure if field.world.relief != null else Allure.new()
	view.dress(_allure)
	view.set_fineness(VisualSettings.quality(), false)
	add_child(view)
	_curl()
	_flakes = _particles(70, 3.4, Vector3(4.5, 0.6, 4.5), 0.34, [Color("7fa436"), Color("a9bf4e"), Color("5f8431")])
	_gust = _particles(46, 2.2, Vector3(3.5, 0.2, 3.5), 0.2, [Color("a8c45a"), Color("d8d28a"), Color("f3e7c4")])
	_gust.direction = Vector3.UP
	_gust.spread = 85.0
	_gust.initial_velocity_min = 3.0
	_gust.initial_velocity_max = 6.5
	_gust.gravity = Vector3(0, -3.0, 0)


## Sa pose roulée suit le sol où il se couche ; loin de nous, un sol plat suffit.
func _curl() -> void:
	var body := field.nest.body if field.nest != null and field.nest.is_laid() else (_curled if _curled != null else DragonBody.asleep())
	if body != _curled:
		_left = _asleep
		_curled = body
		_asleep = DragonPose.asleep(body)
		if _left == null:
			_left = _asleep


## Mottes de mousse et brins d'herbe : de petites feuilles mates, tournoyantes.
func _particles(count: int, life: float, box: Vector3, size: float, colors: Array) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = count / 2 if VisualSettings.quality() == "basse" else count
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.gravity = Vector3(0, -4.2, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.angular_velocity_min = -160.0
	p.angular_velocity_max = 160.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.75, 0.9))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(colors)
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	p.color_initial_ramp = ramp
	var clod := SphereMesh.new()
	clod.radius = size * 0.5
	clod.height = size * 0.55
	clod.radial_segments = 6
	clod.rings = 3
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	clod.material = m
	p.mesh = clod
	add_child(p)
	return p


## Où est sa tête (monde).
func head() -> Vector3:
	return global_transform * _head


func flick() -> void:
	_flick = 1.0


## Une image : `now` : l'heure de leur horloge.
func play(now: float, delta: float) -> void:
	_time += delta
	_flick = maxf(_flick - delta * 1.6, 0.0)
	var d: Dictionary = field.beasts[GreatBeasts.DRAGON]
	var scene: DragonWaking = d["scene"]
	if scene != _scene:
		if scene != null and (_scene == null or _scene.stage != scene.stage):
			_landed = null
		_scene = scene
	var pose: DragonPose
	var open := 0.0
	_curl()
	var flight: DragonFlight = d.get("flight")
	if flight != _flight:
		if flight != null and flight.rolling and _flight != null: # son chemin plie : pas lui
			_off = flight.transform_at(now).affine_inverse() * _where
		elif flight == null:
			_left = _asleep
		_flight = flight
	if flight != null:
		_off = _off.interpolate_with(Transform3D.IDENTITY, 1.0 - exp(-delta * 1.5))
		_where = flight.transform_at(now) * _off
		transform = _where
		var flown := _fly(flight, now - flight.start, delta)
		pose = flown[0]
		open = flown[1]
		grown = 1.0 - smoothstep(0.8, 3.0, now - flight.start) if not flight.rolling else 0.0
		_was_asleep = false
		_watches = WATCHES
	elif scene != null:
		transform = scene.transform_at(now)
		var played := _play_scene(scene, now - scene.start, delta)
		pose = played[0]
		open = played[1]
		grown = 1.0 - smoothstep(DragonWaking.STIR + 1.5, DragonWaking.STIR + 5.0, now - scene.start)
		_was_asleep = false
	else:
		_off = Transform3D.IDENTITY
		transform = (d["route"] as GreatRoute).transform_at(now)
		pose = _lying(d["activity"] != GreatRoute.Activity.ASLEEP, delta)
		grown = move_toward(grown, 1.0, delta * 0.6)
	if flight == null:
		_garden = _curled.garden_at()
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		var away := eye.global_position.distance_to(global_position)
		view.visible = away < field._view() and not field.clock.jumped
		# Pendant son réveil, il garde tous ses détails, d'où qu'on le voie.
		var far := scene == null and is_far(away, eye.fov, _far)
		if far != _far:
			_far = far
			view.set_fineness(VisualSettings.quality(), far)
	_head = pose.bones(1.0)[DragonPose.BONE_HEAD].origin
	view.show_pose(pose, eyes, vein, shed, _garden, open, grown)
	_shade_water(pose, open)


## Est-il assez petit à l'image, à `away` blocs, pour sa finesse de loin ? La longue-vue
## (`fov`, degrés) le rapproche d'autant. `was` : il l'avait déjà.
static func is_far(away: float, fov: float, was := false) -> bool:
	return seems(away, fov) > float(VisualSettings.get_value("great_lod_distance")) * (0.92 if was else 1.0)


## À combien de blocs paraît être ce qui est à `away` ; la longue-vue le rapproche.
static func seems(away: float, fov: float) -> float:
	return away * minf(tan(deg_to_rad(fov) * 0.5) / tan(deg_to_rad(WS.FP_VIEW_FOV) * 0.5), 1.0)


func _exit_tree() -> void:
	_allure.ombre_en_vol(PackedVector3Array(), PackedFloat32Array())


## L'eau ne reçoit pas les ombres : on lui dit où passe la sienne.
func _shade_water(pose: DragonPose, open: float) -> void:
	var points := PackedVector3Array()
	var wide := PackedFloat32Array()
	if open > 0.05 and view.visible:
		var strokes := pose.strokes()
		for p: Vector3 in strokes[0]:
			points.append(transform * p)
		wide = strokes[1]
	_allure.ombre_en_vol(points, wide)


## Couché : il respire ; éveillé, il suit des yeux qui passe, et ferme les paupières la nuit.
func _lying(awake: bool, delta: float) -> DragonPose:
	var pose := _asleep.copy()
	pose.breathe(0.5 - 0.5 * cos(TAU * _time / BREATH))
	pose.v[DragonPose.EARS] += 0.7 * sin(_flick * PI)
	var want := 0.0
	if awake:
		var night := field.sky != null and DayCycle.night_factor(field.sky.time) > 0.6
		_watches = maxf(_watches - delta, 0.0)
		want = 0.0 if night and _watches <= 0.0 else 0.8 * (1.0 - _blink(_time, 5.3, 0.35))
		pose.v[DragonPose.EARS] += 0.35
		pose.v[DragonPose.EARS + 1] += 0.35
	eyes = move_toward(eyes, want, delta * 3.0)
	shed = 1.0 if awake else 0.0
	vein = 1.0 if awake else 0.0
	return pose


static func _blink(t: float, every: float, during: float) -> float:
	var k := fposmod(t, every)
	return sin(PI * k / during) if k < during else 0.0


## Un vol, à `t` secondes de son départ : [pose, ailes ouvertes (0 à 1)].
func _fly(f: DragonFlight, t: float, delta: float) -> Array:
	var whole := f.duration()
	var unroll := 1.0 if f.rolling else smoothstep(DragonFlight.STRETCH + 1.0, DragonFlight.LIFT - 0.5, t)
	var home := smoothstep(whole - DragonFlight.SETTLE, whole - 0.4, t)
	var way := (f.position_at(t + 0.3) - f.position_at(t)) / 0.3
	var climb := clampf(0.16 + way.y * 0.05, 0.05, 0.5)
	if not f.rolling:
		climb = lerpf(0.5, climb, smoothstep(DragonFlight.LIFT + 1.0, DragonFlight.LIFT + 4.0, t))
	var landing := smoothstep(whole - 7.0, whole - 5.0, t)
	climb = lerpf(climb, 0.5, landing)
	var pose := _asleep.copy() if home > 0.0 else _left.copy()
	pose.breathe(0.5 - 0.5 * cos(TAU * _time / BREATH) * (1.0 - unroll))
	if unroll > 0.0:
		var up := DragonPose.flying()
		_phase = fposmod(_phase + delta * lerpf(0.42, 0.95, smoothstep(0.1, 0.5, climb)), 1.0)
		up.beat(_phase, climb)
		up.sway(_time * 0.35, 0.06, 0.035)
		pose.mix(up, unroll * (1.0 - home))
	# Il s'étire : un long frisson, les oreilles d'abord.
	var stretch := smoothstep(0.3, 1.2, t) * (1.0 - smoothstep(4.0, 5.5, t)) if not f.rolling else 0.0
	pose.sway(_time * 1.6, 0.05 * stretch, 0.03 * stretch)
	pose.v[DragonPose.EARS] += 0.35 + 0.5 * stretch * sin(_time * 7.0)
	pose.v[DragonPose.EARS + 1] += 0.35 - 0.5 * stretch * sin(_time * 7.0)
	eyes = move_toward(eyes, 0.85 * (1.0 - _blink(_time, 5.3, 0.35)), delta * 3.0)
	shed = 1.0
	vein = 1.0
	return [pose, unroll * (1.0 - home)]


## La scène du réveil à `t` secondes : [pose, ailes ouvertes (0 à 1)].
func _play_scene(w: DragonWaking, t: float, delta: float) -> Array:
	var touch := w.landed()
	var opened := w.opened - w.start if not w.missed else INF
	var leave := w.leaves()
	var flight := DragonPose.flying()
	var open := 0.0
	var pose: DragonPose
	var ground := field.world
	if _landed == null:
		var spot := Transform3D(Basis(Vector3.UP, w.face), w.stage)
		if w.lands:
			var under := func(x: float, z: float) -> float:
				var p := spot * Vector3(x, 0, z)
				var y := ground.shown_floor(p.x, p.z, w.stage.y + 3.0)
				return 0.0 if is_nan(y) else clampf(y - w.stage.y, -4.0, 2.0)
			_landed = DragonPose.standing(under)
			_bowed = DragonPose.standing(under, true)
		else: # il plane devant eux, le corps redressé
			_landed = DragonPose.flying()
			_bowed = _landed.copy()
	# Le corps : roulé, puis en l'air, puis posé, puis de nouveau en l'air, puis roulé.
	var unroll := smoothstep(DragonWaking.RISE - 4.5, DragonWaking.RISE - 0.3, t)
	if not w.flies_in():
		unroll = smoothstep(DragonWaking.STIR + 2.0, DragonWaking.RISE - 1.0, t)
	var home := smoothstep(w.ends() - 1.0 - DragonWaking.SETTLE, w.ends() - 1.4, t)
	var down := smoothstep(touch - 1.9, touch - 0.1, t) * (1.0 - smoothstep(leave + 0.35, leave + 1.5, t))
	var crouch := smoothstep(leave - 0.7, leave, t) * (1.0 - smoothstep(leave, leave + 0.5, t))
	if not w.flies_in():
		down = 1.0 - smoothstep(leave + 0.35, leave + 1.5, t)
	pose = _asleep.copy()
	pose.breathe(0.5 - 0.5 * cos(TAU * _time / BREATH) * (1.0 - unroll))
	if unroll > 0.0:
		pose.mix(_wingbeat(w, t, flight, delta) if down < 1.0 else flight, unroll)
	var bow := 0.0
	if down > 0.0:
		# Il attend, la tête basse, qu'on le regarde ; puis il la relève, et s'incline.
		bow = 0.55 * smoothstep(touch, touch + 1.5, t)
		if is_finite(opened):
			bow = lerpf(bow, 0.0, smoothstep(opened + 0.9, opened + 2.6, t))
			bow = maxf(bow, smoothstep(opened + 4.4, opened + 6.4, t) * (1.0 - smoothstep(leave - 2.4, leave - 0.9, t)))
		var stand := _landed.copy().mix(_bowed, bow)
		stand.breathe(0.5 - 0.5 * cos(TAU * _time / 5.0))
		_shake(stand, t - touch - 0.7)
		var bump := exp(-maxf(t - touch, 0.0) * 4.0) * sin(maxf(t - touch, 0.0) * 9.0) if t > touch and w.flies_in() else 0.0
		stand.v[DragonPose.ROOT + 1] -= 0.35 * bump + 0.45 * crouch
		_gaze(stand, w, t, opened, leave, delta)
		if w.lands:
			pose.mix(stand, down)
		else:
			_hover(pose, stand, down)
	if home > 0.0:
		pose.mix(_asleep, home)
	open = unroll * (1.0 - (down if w.lands else 0.0)) * (1.0 - home)
	# Un frisson quand il remue, et l'oreille.
	var stir := smoothstep(DragonWaking.STIR, DragonWaking.STIR + 0.4, t) * (1.0 - smoothstep(DragonWaking.STIR + 1.6, DragonWaking.STIR + 2.4, t))
	pose.sway(_time * 2.2, 0.05 * stir, 0.02 * stir)
	pose.v[DragonPose.EARS] += 0.5 * stir * sin(_time * 9.0) + 0.7 * sin(_flick * PI)
	_scene_state(w, t, touch, opened, home)
	return [pose, open]


## Yeux, veine, mousse et brins d'herbe.
func _scene_state(w: DragonWaking, t: float, touch: float, opened: float, home: float) -> void:
	eyes = 0.0
	vein = 0.0
	if is_finite(opened) and t > opened:
		var s := t - opened
		# D'abord une fente, un temps, puis grand ouverts ; plus tard, un long clin d'yeux.
		eyes = 0.28 * smoothstep(0.0, 0.7, s) + 0.72 * smoothstep(1.1, 1.9, s)
		for blink: Array in [[3.0, 0.4], [6.9, 1.3], [10.2, 0.4]]:
			if s > blink[0] and s < blink[0] + blink[1]:
				eyes *= 1.0 - sin(PI * (s - blink[0]) / blink[1])
		if s > DragonWaking.GAZE:
			eyes *= 1.0 - _blink(s, 4.7, 0.3)
		eyes = lerpf(eyes, 0.8 * eyes, home)
		vein = smoothstep(1.0, 4.0, s)
	shed = 0.55 * smoothstep(DragonWaking.STIR + 0.5, DragonWaking.RISE, t) + 0.45 * smoothstep(touch + 0.7, touch + 2.4, t)
	if w.missed: # il se rendort sous sa mousse
		shed *= 1.0 - home
	var falling := t > DragonWaking.STIR + 0.3 and t < DragonWaking.RISE + 2.0
	var shaking := t > touch + 0.7 and t < touch + 2.2
	_flakes.emitting = falling or shaking
	_flakes.position = Vector3(0, 2.6 if shaking else 1.2, 0)
	_gust.emitting = w.lands and w.flies_in() and t > touch - 1.4 and t < touch + 0.2
	_gust.global_position = w.stage + Vector3.UP * 0.4


## Il se secoue comme un chien mouillé, doucement.
func _shake(pose: DragonPose, s: float) -> void:
	if s < 0.0 or s > 1.7:
		return
	var k := sin(PI * s / 1.7) * sin(s * 21.0)
	pose.v[DragonPose.ROOT + 3] += 0.05 * k
	pose.v[DragonPose.HEAD + 2] += 0.32 * k
	for i in range(DragonPose.CHEST, DragonPose.S):
		pose.v[DragonPose.YAW + i] += 0.035 * sin(s * 21.0 - i * 0.5) * sin(PI * s / 1.7)
	pose.v[DragonPose.EARS] += 0.5 * k
	pose.v[DragonPose.EARS + 1] -= 0.5 * k


## Les ailes : amples en montant et pour se poser, puis il se laisse porter.
func _wingbeat(w: DragonWaking, t: float, pose: DragonPose, delta: float) -> DragonPose:
	var climb := 0.35
	var a := w.transform_at(w.start + t)
	var b := w.transform_at(w.start + t + 0.25)
	var speed := (b.origin - a.origin) / 0.25
	climb = clampf(0.16 + speed.y * 0.05, 0.05, 0.5)
	if t < DragonWaking.RISE + 2.5:
		climb = 0.42
	var landing := smoothstep(w.landed() - 3.0, w.landed() - 1.5, t) * float(t < w.landed() + 0.5)
	climb = lerpf(climb, 0.52, landing)
	if t > w.leaves() and t < w.leaves() + 4.0 or t > w.ends() - 5.0:
		climb = 0.5
	_phase = fposmod(_phase + delta * lerpf(0.42, 0.95, smoothstep(0.1, 0.5, climb)), 1.0)
	pose.beat(_phase, climb)
	pose.sway(_time * 0.35, 0.06, 0.035)
	# En se posant, il se redresse et cherche le sol des pieds.
	if landing > 0.0:
		for i in range(DragonPose.CHEST - 7, DragonPose.CHEST + 4):
			pose.v[DragonPose.PITCH + i] += 0.30 * landing
	return pose


## Sur place dans l'air : les ailes battent, le cou s'incline comme à terre.
func _hover(pose: DragonPose, stand: DragonPose, k: float) -> void:
	for i in range(DragonPose.CHEST - 8, DragonPose.CHEST + 4):
		pose.v[DragonPose.PITCH + i] += 0.45 * k
	for i in range(DragonPose.CHEST + 4, DragonPose.S):
		pose.v[DragonPose.PITCH + i] -= 0.22 * k
		pose.v[DragonPose.YAW + i] = lerpf(pose.v[DragonPose.YAW + i], stand.v[DragonPose.YAW + i], k)
	for i in 3:
		pose.v[DragonPose.HEAD + i] = lerpf(pose.v[DragonPose.HEAD + i], stand.v[DragonPose.HEAD + i], k)


## Il regarde chacun à son tour, à la hauteur de ses yeux.
func _gaze(pose: DragonPose, w: DragonWaking, t: float, opened: float, leave: float, delta: float) -> void:
	var aim := Vector2(0.0, pose.v[DragonPose.HEAD + 1])
	var part := 0.0
	if is_finite(opened) and t < leave - 0.5:
		var there: Array[Vector3] = []
		for id in w.watch:
			var at: Variant = _eyes_of(id)
			if at != null:
				there.append(at)
		if there.is_empty():
			there.append(w.stage + Vector3(-sin(w.face), 0.15, -cos(w.face)) * 14.0)
		var k := clampi(int((t - opened) / (leave - opened) * there.size()), 0, there.size() - 1)
		var head := global_transform * (pose.bones(1.0)[DragonPose.BONE_HEAD].origin)
		var to := global_basis.inverse() * (there[k] - head)
		var last := pose._dir(DragonPose.S - 1)
		aim = Vector2(angle_difference(atan2(-last.x, -last.z), atan2(-to.x, -to.z)), atan2(to.y, Vector2(to.x, to.z).length()))
		part = smoothstep(opened + 0.2, opened + 1.6, t)
		pose.v[DragonPose.EARS] += 0.5 * part
		pose.v[DragonPose.EARS + 1] += 0.5 * part
		# La tête se penche un peu : il est curieux.
		pose.v[DragonPose.HEAD + 2] += 0.24 * sin((t - opened) * 0.9 - 0.8) * part
	_look = _look.lerp(aim, 1.0 - exp(-delta * LOOK_SPEED * 2.0))
	_look_part = move_toward(_look_part, part, delta * 1.2)
	pose.look(_look.x, clampf(_look.y, -0.9, 0.5), _look_part)


func _eyes_of(id: int) -> Variant:
	if id == field.multiplayer.get_unique_id():
		return field.player.camera.global_position
	var other: Variant = field.others.get(id)
	return other.global_position + Vector3.UP * WS.PLAYER_EYE_HEIGHT if is_instance_valid(other) else null
