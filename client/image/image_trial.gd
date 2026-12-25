class_name ImageTrial
extends CanvasLayer
## L'essai de l'image : au premier lancement, avant le menu, quelques secondes
## derrière un écran calme. Dessous, un coin du jeu se dessine en vrai
## (ImageScene) ; on mesure ce qu'une image coûte à deux définitions, à la taille
## de l'écran, et ImageChoice en tire la qualité et la définition. Échap passe :
## le jeu part alors des réglages d'office, et s'adapte en jouant.
##
## Il dit ensuite ce qu'il a trouvé. Le résultat est gardé dans le profil avec ce
## qui l'a produit (ImageSettings) : refait si la carte graphique, l'écran ou
## WS.IMAGE_TRIAL_VERSION changent, si on le demande, et une fois de plus à un autre
## lancement quand il a dû alléger quelque chose (WS.IMAGE_TRIAL_PASSES).

const TITLE_TEXT := "On règle l'image pour ton ordinateur…"
const NOTE_TEXT := "Vingt secondes au plus, puis on joue. {pause} pour passer."
const AGAIN_TITLE_TEXT := "On vérifie le réglage de l'image…"
const AGAIN_NOTE_TEXT := "Une seconde et dernière mesure, au cas où l'ordinateur aurait été occupé la première fois. {pause} pour passer."
const COMPARE_TITLE_TEXT := "On mesure encore ton ordinateur…"
const COMPARE_NOTE_TEXT := "La même mesure qu'avant de jouer, pour comparer. {pause} pour passer."
const FLUID_TEXT := "Sur ton ordinateur, le jeu est fluide en qualité %s."
const SLOW_TEXT := "Même en qualité %s, le jeu ralentira par moments sur ton ordinateur."
const RESULT_NOTE_TEXT := "Tout se change dans « Image », au menu et dans la pause."
const VEIL_LAYER := 120
const TEXT_WIDTH := 760.0
const BAR_SIZE := Vector2(360.0, 6.0)
const GAP := 18
## Part du trait pour bâtir la scène ; le reste pour les mesures.
const BUILD_SHARE := 0.6

var _scene: ImageScene
var _clock: ImageClock
var _bar: ProgressBar
var _title: Label
var _note: Label
var _began := 0
var _skipped := false
## Le résultat se lit : n'importe quelle touche, ou un clic, le ferme.
var _telling := false
var _read := false
## La fenêtre a perdu la main : macOS bride ce qu'on ne regarde pas, l'essai ne
## vaudrait rien.
var _left := false
## Un essai s'est déjà fait dans ce lancement : le suivant attend le prochain.
static var _played := false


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
		var asked := ImageSettings.again
		ImageSettings.again = false
		menu.visible = false
		await menu.get_tree().process_frame # ImageKeeper et ImageReport s'installent
		result = await play(window, asked)
		menu.visible = true
	ImageSettings.apply_quality(ImageSettings.profile(), window)
	ImageKeeper.refresh_in(window)
	if due:
		ImageReport.note_trial(result)
	# Une mesure demandée dans « Image » : l'écran se rouvre et dit la suite.
	var panel := menu.get_node_or_null("ImagePanel") as ImagePanel
	if panel != null and not panel.visible and (ImageReport.by_hand or ImageReport.fresh):
		panel.open()


static func is_due(menu: Control) -> bool:
	if not is_possible():
		return false
	if ImageSettings.again or ImageReport.wants_trial():
		return true
	var profile := ImageSettings.profile()
	if not ImageSettings.chosen(profile)["auto"] or VisualSettings.quality_is_explicit():
		return false
	var kept := ImageSettings.trial(profile, ImageSettings.signature(menu.get_window()))
	return kept.is_empty() or (not _played and ImageSettings.to_confirm(kept) and ImageSettings.eased(profile).is_empty())


## La scène de l'essai est celle du relief sans cubes : pas d'essai sans lui.
static func is_possible() -> bool:
	return ImageSettings.active() and VisualSettings.relief()


## Joue l'essai, garde son résultat (`asked` : le joueur l'a demandé) et le dit.
## Revient ce qu'il a donné ({} : rien d'utilisable, il sera refait au prochain
## passage au menu).
static func play(window: Window, asked := false) -> Dictionary:
	var profile := ImageSettings.profile()
	var trial := ImageTrial.new()
	var kept := ImageSettings.usable(ImageSettings.trial(profile, ImageSettings.signature(window)))
	var words := words_for(kept and not asked, ImageReport.asked(), not ImageReport.trials.is_empty())
	trial._write(words[0], words[1])
	window.add_child(trial)
	var result: Dictionary = await trial._run(window)
	if not result.is_empty():
		ImageSettings.remember(profile, result, asked)
	if ImageSettings.usable(result):
		_played = true
		await trial._tell(said(ImageSettings.trial(profile, result["signature"])))
	trial.queue_free()
	return result


## [titre, note] du voile : `again` : un essai est gardé et le joueur n'en a pas
## redemandé ; `measuring` : `--mesure`, où l'essai revient à chaque passage au menu
## (`before` : il s'est déjà fait dans ce lancement).
static func words_for(again: bool, measuring: bool, before: bool) -> PackedStringArray:
	if again and measuring and before:
		return [COMPARE_TITLE_TEXT, COMPARE_NOTE_TEXT]
	if again and not measuring:
		return [AGAIN_TITLE_TEXT, AGAIN_NOTE_TEXT]
	return [TITLE_TEXT, NOTE_TEXT]


## Ce que l'essai `trial` a trouvé, en une phrase (les chiffres : ImageReport.verdict).
static func said(trial: Dictionary) -> String:
	var c: Dictionary = trial["choice"]
	return (FLUID_TEXT if c["held"] else SLOW_TEXT) % ImageSettings.quality_text(c["quality"], c["light"])


func _write(title: String, note: String) -> void:
	_title.text = title
	_note.text = KeyLabels.fill(note)


## Ce que l'essai a trouvé, le temps de le lire.
func _tell(text: String) -> void:
	_bar.value = 1.0
	_write(text, RESULT_NOTE_TEXT)
	_telling = true
	var began := Time.get_ticks_msec()
	while not _read and Time.get_ticks_msec() - began < WS.IMAGE_TRIAL_RESULT_TIME * 1000.0:
		await get_tree().process_frame


func _init() -> void:
	name = "ImageTrial"
	layer = VEIL_LAYER
	var veil := TextureRect.new()
	veil.texture = UiStyle.wash(UiStyle.SKY_TOP, UiStyle.SKY_BOTTOM)
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.stretch_mode = TextureRect.STRETCH_SCALE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.theme = UiStyle.theme()
	add_child(veil)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", GAP)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.add_child(box)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.custom_minimum_size = BAR_SIZE
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_title = UiStyle.label("", UiStyle.VEIL_LABEL)
	_note = UiStyle.label("", UiStyle.NOTE_LABEL)
	for l: Label in [_title, _note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = TEXT_WIDTH
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_write(TITLE_TEXT, NOTE_TEXT)
	box.add_child(_title)
	box.add_child(_bar)
	box.add_child(_note)


func _input(event: InputEvent) -> void:
	if _telling:
		_read = _read or (event.is_pressed() and not event.is_echo())
	elif event.is_action_pressed("pause"):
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
	var screen_ms := 1000.0 / refresh if refresh > 0.0 else 0.0
	var full := screen_factor(window.size, screen)
	_set_scale(window, full * WS.IMAGE_TRIAL_SCALES[-1])
	_scene = ImageScene.new()
	window.add_child(_scene)
	while not _stopped() and _seconds() < WS.IMAGE_TRIAL_BUILD_TIME and not _scene.is_whole():
		_advance(maxf(_scene.progress(), _seconds() / WS.IMAGE_TRIAL_BUILD_TIME) * BUILD_SHARE)
		await get_tree().process_frame
	var whole := _scene.is_whole()
	_scene.settle()
	_advance(BUILD_SHARE)
	var measured: Array = []
	var models := {}
	for kind: String in [ImageChoice.FULL, ImageChoice.LIGHT]:
		if kind == ImageChoice.LIGHT:
			if _stopped() or _late() or models.is_empty() or not ImageChoice.needs_light(models[ImageChoice.FULL], screen):
				break
			_scene.lighten()
		var samples: Array = []
		for i in range(WS.IMAGE_TRIAL_SCALES.size() - 1, -1, -1): # déjà à la plus basse
			if _late() and not (samples.is_empty() and models.is_empty()):
				break
			# Le trait compte les mesures qui restent, autant pour l'allégée que pour l'autre.
			var part := _bar.value + (1.0 - _bar.value) / (i + 1) * (0.7 if kind == ImageChoice.FULL else 1.0)
			var s := await _sample(window, full * WS.IMAGE_TRIAL_SCALES[i], part)
			if s.is_empty():
				break
			samples.push_front(s)
			s["kind"] = kind
			measured.append(s)
		if _stopped() or samples.is_empty() or (kind == ImageChoice.LIGHT and samples.size() < WS.IMAGE_TRIAL_SCALES.size()):
			break
		var model := ImageChoice.model(samples, window.size, screen_ms)
		if not whole:
			for key in ["fixed", "per_mpx", "cpu"]:
				model[key] *= WS.IMAGE_UNFINISHED_FACTOR
		if kind == ImageChoice.FULL or ImageChoice.light_makes_sense(models[ImageChoice.FULL], model, screen):
			models[kind] = model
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
		"measured": measured, "whole": whole, "seconds": _seconds(), "window": window.size, "screen": screen, "screen_ms": screen_ms}


## Définition (scaling_3d_scale) qui dessine, dans cette fenêtre, autant de points
## qu'en plein écran ; deux fois le côté de la fenêtre au plus (limite de Godot).
static func screen_factor(window_size: Vector2i, screen: Vector2i) -> float:
	return clampf(sqrt(float(screen.x * screen.y) / float(maxi(window_size.x * window_size.y, 1))), 1.0, 2.0)


static func _set_scale(window: Window, scale: float) -> void:
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if scale >= 1.0 else ImageSettings.upscaler()
	window.scaling_3d_scale = scale


## Le trait avance, jamais ne recule.
func _advance(to: float) -> void:
	_bar.value = clampf(to, _bar.value, 1.0)


## Une mesure à cette définition : {scale, gpu, cpu, frame (ms), frames} ; {} si
## l'essai s'arrête avant. Un ordinateur très lent n'a pas à tout mesurer : quelques
## images suffisent, la réponse est évidente. `bar` : où mener le trait.
func _sample(window: Window, scale: float, bar: float) -> Dictionary:
	_set_scale(window, scale)
	var from := _bar.value
	var planned := WS.IMAGE_TRIAL_WARM_TIME + WS.IMAGE_TRIAL_SAMPLE_TIME
	var began := _seconds()
	var warm := PackedFloat32Array()
	# Tampons neufs, programmes que la carte prépare : ces images-là ne comptent pas.
	while not is_warm(warm, _seconds() - began):
		await get_tree().process_frame
		warm.append(_clock.frame_ms)
		_advance(lerpf(from, bar, minf((_seconds() - began) / planned, 1.0)))
		if _stopped():
			return {}
		if _late() and warm.size() >= WS.IMAGE_TRIAL_LEAST_FRAMES:
			break
	var counted := _seconds()
	var frames := PackedFloat32Array()
	var gpus := PackedFloat32Array()
	var cpus := PackedFloat32Array()
	while not is_enough(frames, _seconds() - counted):
		await get_tree().process_frame
		frames.append(_clock.frame_ms)
		gpus.append(_clock.gpu_ms)
		cpus.append(_clock.cpu_ms())
		_advance(lerpf(from, bar, minf((_seconds() - began) / planned, 1.0)))
		if _stopped():
			return {}
	_advance(bar)
	return {"scale": scale, "gpu": ImageClock.median(gpus), "cpu": ImageClock.median(cpus), "frame": ImageClock.median(frames),
		"frames": frames.size()}


## Vrai si la carte est prête, après ces images (ms) et ces secondes : assez
## d'images, et la dernière ne traîne plus derrière la plus courte. La première
## porte le changement de réglage. Fonction pure (testée), comme is_enough.
static func is_warm(warm: PackedFloat32Array, seconds: float) -> bool:
	if warm.size() < WS.IMAGE_TRIAL_LEAST_FRAMES:
		return false
	var best := INF
	for f in warm:
		best = minf(best, f)
	if warm[-1] > best * WS.IMAGE_TRIAL_WARM_CALM:
		return false
	return best > WS.IMAGE_TRIAL_LONG_FRAME or (warm.size() >= WS.IMAGE_TRIAL_WARM_FRAMES and seconds >= WS.IMAGE_TRIAL_WARM_TIME)


## Vrai si ces images suffisent à une mesure.
static func is_enough(frames: PackedFloat32Array, seconds: float) -> bool:
	if frames.size() >= WS.IMAGE_TRIAL_LEAST_FRAMES and ImageClock.median(frames) > WS.IMAGE_TRIAL_LONG_FRAME:
		return true
	return frames.size() >= WS.IMAGE_TRIAL_SAMPLE_FRAMES and seconds >= WS.IMAGE_TRIAL_SAMPLE_TIME
