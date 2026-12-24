class_name ImageTrial
extends CanvasLayer
## L'essai de l'image : au premier lancement, avant le menu, quelques secondes
## derrière un écran calme. Dessous, un coin du jeu se dessine en vrai
## (ImageScene) ; on mesure ce qu'une image coûte à deux définitions, à la taille
## de l'écran, et ImageChoice en tire la qualité et la définition. Échap passe :
## le jeu part alors des réglages d'office, et s'adapte en jouant.
##
## Le résultat est gardé dans le profil avec ce qui l'a produit (ImageSettings) :
## refait seulement si la carte graphique, l'écran ou WS.IMAGE_TRIAL_VERSION
## changent, ou si on le demande.

const TITLE_TEXT := "On règle l'image pour ton ordinateur…"
const NOTE_TEXT := "Quelques secondes, puis on joue. {pause} pour passer."
const VEIL_LAYER := 120
## Part du trait pour bâtir la scène ; le reste pour les mesures.
const BUILD_SHARE := 0.6

var _scene: ImageScene
var _clock: ImageClock
var _bar: ProgressBar
var _began := 0
var _skipped := false
## La fenêtre a perdu la main : macOS bride ce qu'on ne regarde pas, l'essai ne
## vaudrait rien.
var _left := false


## Au menu : fait l'essai s'il le faut, puis règle la qualité. Attendu par
## scenes/main.gd ; revient tout de suite dans les autres cas (tests, outils,
## partie sans écran, --qualite=).
static func before_playing(menu: Control) -> void:
	if not ImageSettings.active():
		return
	var window := menu.get_window()
	var due := is_due(menu)
	var result := {}
	if due:
		ImageSettings.again = false
		menu.visible = false
		await menu.get_tree().process_frame # ImageKeeper et ImageReport s'installent
		result = await play(window)
		menu.visible = true
	ImageSettings.apply_quality(ImageSettings.profile(), window)
	ImageKeeper.refresh_in(window)
	if due:
		ImageReport.note_trial(result)


static func is_due(menu: Control) -> bool:
	if not is_possible():
		return false
	if ImageSettings.again or ImageReport.wants_trial():
		return true
	var profile := ImageSettings.profile()
	return ImageSettings.chosen(profile)["auto"] and not VisualSettings.quality_is_explicit() \
		and ImageSettings.trial(profile, ImageSettings.signature(menu.get_window())).is_empty()


## La scène de l'essai est celle du relief sans cubes : pas d'essai sans lui.
static func is_possible() -> bool:
	return ImageSettings.active() and VisualSettings.relief()


## Joue l'essai et garde son résultat. Revient ce qu'il a donné ({} : rien
## d'utilisable, il sera refait au prochain lancement).
static func play(window: Window) -> Dictionary:
	var trial := ImageTrial.new()
	window.add_child(trial)
	var result: Dictionary = await trial._run(window)
	trial.queue_free()
	if not result.is_empty():
		ImageSettings.remember(ImageSettings.profile(), result)
	return result


func _init() -> void:
	name = "ImageTrial"
	layer = VEIL_LAYER
	var veil := TextureRect.new()
	veil.texture = _sky()
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.stretch_mode = TextureRect.STRETCH_SCALE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.theme = ImageLook.theme()
	add_child(veil)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", int(WS.ARRIVAL_BAR_DOWN / 2.0))
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.add_child(box)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.custom_minimum_size = WS.ARRIVAL_BAR_SIZE
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for part: Array in [["background", Color(WS.ARRIVAL_VEIL_INK, 0.18)], ["fill", Color(WS.ARRIVAL_VEIL_INK, 0.75)]]:
		var line := StyleBoxFlat.new()
		line.bg_color = part[1]
		line.set_corner_radius_all(2)
		_bar.add_theme_stylebox_override(part[0], line)
	var title := ImageLook.label(TITLE_TEXT, ImageLook.HEADING_LABEL)
	var note := ImageLook.label(KeyLabels.fill(NOTE_TEXT), ImageLook.NOTE_LABEL)
	for l: Label in [title, note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(_bar)
	box.add_child(note)


static func _sky() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(WS.ARRIVAL_VEIL_TOP, 1.0))
	g.set_color(1, Color(WS.ARRIVAL_VEIL_BOTTOM, 1.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2.DOWN
	return t


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_skipped = true
	if not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


func _seconds() -> float:
	return (Time.get_ticks_msec() - _began) / 1000.0


## Passé, ou la fenêtre ne se voit plus : rien à garder.
func _stopped() -> bool:
	return _skipped or _left or not DisplayServer.window_can_draw(get_window().get_window_id())


## Plus le temps : on s'en tient à ce qui est déjà mesuré.
func _late() -> bool:
	return _seconds() >= WS.IMAGE_TRIAL_TIMEOUT


func _run(window: Window) -> Dictionary:
	_began = Time.get_ticks_msec()
	var leave := func() -> void: _left = true
	window.focus_exited.connect(leave)
	var signature := ImageSettings.signature(window)
	var before := {"vsync": DisplayServer.window_get_vsync_mode(), "fps": Engine.max_fps, "scale": window.scaling_3d_scale,
		"mode": window.scaling_3d_mode, "setting": VisualSettings.borrow(WS.QUALITY_MEDIUM)}
	ImageKeeper.hold_in(window, true)
	# Le voile se montre avant le travail : bâtir la scène prend un instant.
	for i in 2:
		await get_tree().process_frame
	_clock = ImageClock.new()
	add_child(_clock)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var screen := ImageSettings.screen_pixels(window)
	var refresh := ImageSettings.screen_refresh(window)
	var full := screen_factor(window.size, screen)
	_set_scale(window, full * WS.IMAGE_TRIAL_SCALES[-1])
	_scene = ImageScene.new()
	window.add_child(_scene)
	while not _stopped() and _seconds() < WS.IMAGE_TRIAL_BUILD_TIME and not _scene.is_whole():
		_bar.value = maxf(_bar.value, _scene.progress() * BUILD_SHARE)
		await get_tree().process_frame
	var whole := _scene.is_whole()
	_scene.settle()
	var measured: Array = []
	var models := {}
	for kind: String in [ImageChoice.FULL, ImageChoice.LIGHT]:
		if kind == ImageChoice.LIGHT:
			if _stopped() or _late() or models.is_empty() or not ImageChoice.needs_light(models[ImageChoice.FULL], screen):
				break
			_scene.lighten()
		var samples: Array = []
		for i in range(WS.IMAGE_TRIAL_SCALES.size() - 1, -1, -1): # déjà à la plus basse
			if _late() and not samples.is_empty():
				break
			var s := await _sample(window, full * WS.IMAGE_TRIAL_SCALES[i])
			if s.is_empty():
				break
			samples.push_front(s)
			s["kind"] = kind
			measured.append(s)
		if _stopped() or samples.is_empty():
			break
		models[kind] = ImageChoice.model(samples, window.size, 1000.0 / refresh if refresh > 0.0 else 0.0)
		if not whole:
			for key in ["fixed", "per_mpx", "cpu"]:
				models[kind][key] *= WS.IMAGE_UNFINISHED_FACTOR
	window.focus_exited.disconnect(leave)
	_scene.clear()
	_scene = null
	DisplayServer.window_set_vsync_mode(before["vsync"])
	Engine.max_fps = before["fps"]
	window.scaling_3d_mode = before["mode"]
	window.scaling_3d_scale = before["scale"]
	VisualSettings.give_back(before["setting"])
	ImageKeeper.hold_in(window, false)
	if _skipped:
		return {"signature": signature, "skipped": true}
	if _left or not models.has(ImageChoice.FULL):
		return {}
	return {"signature": signature, "skipped": false, "models": models, "choice": ImageChoice.choose(models, screen),
		"measured": measured, "whole": whole, "seconds": _seconds(), "window": window.size, "screen": screen}


## Définition (scaling_3d_scale) qui dessine, dans cette fenêtre, autant de points
## qu'en plein écran ; deux fois le côté de la fenêtre au plus (limite de Godot).
static func screen_factor(window_size: Vector2i, screen: Vector2i) -> float:
	return clampf(sqrt(float(screen.x * screen.y) / float(maxi(window_size.x * window_size.y, 1))), 1.0, 2.0)


static func _set_scale(window: Window, scale: float) -> void:
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if scale >= 1.0 else ImageSettings.upscaler()
	window.scaling_3d_scale = scale


## Une mesure à cette définition : {scale, gpu, cpu, frame (ms), frames} ; {} si
## l'essai s'arrête avant. Un ordinateur très lent n'a pas le temps de tout
## mesurer : quelques images lui suffisent, c'est lui qui en a le plus besoin.
func _sample(window: Window, scale: float) -> Dictionary:
	_set_scale(window, scale)
	var began := _seconds()
	var warm := 0
	# Tampons neufs, programmes que la carte prépare : ces images-là ne comptent pas.
	while warm < WS.IMAGE_TRIAL_WARM_FRAMES or _seconds() - began < WS.IMAGE_TRIAL_WARM_TIME:
		await get_tree().process_frame
		warm += 1
		if _stopped():
			return {}
		if _late():
			break
	began = _seconds()
	var frames := PackedFloat32Array()
	var gpus := PackedFloat32Array()
	var cpus := PackedFloat32Array()
	while frames.size() < WS.IMAGE_TRIAL_SAMPLE_FRAMES or _seconds() - began < WS.IMAGE_TRIAL_SAMPLE_TIME:
		await get_tree().process_frame
		frames.append(_clock.frame_ms)
		gpus.append(_clock.gpu_ms)
		cpus.append(_clock.cpu_ms())
		if _stopped():
			return {}
		if _late() and frames.size() >= WS.IMAGE_TRIAL_LEAST_FRAMES:
			break
		_bar.value = minf(1.0, maxf(_bar.value, BUILD_SHARE) + get_process_delta_time() * (1.0 - BUILD_SHARE)
			/ (WS.IMAGE_TRIAL_SAMPLE_TIME * 2.0 * WS.IMAGE_TRIAL_SCALES.size()))
	return {"scale": scale, "gpu": ImageClock.median(gpus), "cpu": ImageClock.median(cpus), "frame": ImageClock.median(frames),
		"frames": frames.size()}
