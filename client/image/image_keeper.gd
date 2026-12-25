class_name ImageKeeper
extends Node
## Tient l'image tant que le jeu tourne (menu, puis parties) : plafond d'images
## par seconde, définition du monde, et la fluidité en automatique. Ne décide de
## rien : ImageSettings.plan dit les bornes, ImagePacer quand changer. L'interface
## reste toujours à pleine définition (seule l'image 3D change).
##
## Quand la définition n'y peut plus rien, la qualité baisse au prochain monde
## ouvert (jamais en jeu : le pays serait à rebâtir), et le joueur l'apprend.
##
## Absent des tests, des outils, des captures et d'une partie sans écran
## (ImageSettings.active).

const NODE_NAME := "ImageKeeper"
const EASED_TEXT := "Les images ralentissent encore. Rouvre ton monde depuis le menu : il prendra la qualité « %s », plus légère."
const FORCED_TEXT := "Les images ralentissent encore. Le jeu a été lancé en qualité « %s » ; « %s » serait plus légère."

var plan := {}
var clock: ImageClock
var pacer := {}
## Temps prévu pour une image (ms), d'après le plafond et l'écran.
var room := 1000.0 / WS.IMAGE_CAP_DEFAULT
var _held := false # l'essai mesure : ne toucher à rien
var _frames := PackedFloat32Array()
var _gpus := PackedFloat32Array()
var _window_ms := 0.0
var _cpus := PackedFloat32Array()
var _playing_for := 0.0 # secondes depuis que le pays se voit
var _told := false # la qualité trop lourde a été dite dans ce monde
## L'écran tel que `refresh` l'a vu, [cadence, points], et le temps depuis le
## dernier regard. `read_screen` : remplacé par les tests.
var _screen := []
var _since_look := 0.0
var read_screen := func() -> Array:
	return [ImageSettings.screen_refresh(get_window()), ImageSettings.screen_pixels(get_window())]


static func install(window: Window) -> void:
	if ImageSettings.active() and not window.has_node(NODE_NAME):
		var node := ImageKeeper.new()
		node.name = NODE_NAME
		window.add_child.call_deferred(node)


static func of(window: Window) -> ImageKeeper:
	return window.get_node_or_null(NODE_NAME) as ImageKeeper


static func refresh_in(window: Window) -> void:
	var keeper := of(window)
	if keeper != null:
		keeper.refresh()


## L'essai commence (`on`) ou finit.
static func hold_in(window: Window, on: bool) -> void:
	var keeper := of(window)
	if keeper != null:
		keeper._held = on
		keeper._forget_window()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	clock = ImageClock.new()
	add_child(clock)
	get_window().size_changed.connect(refresh)
	refresh()


## Relit les réglages et les applique (écran « Image », fenêtre agrandie, essai,
## écran qui change).
func refresh() -> void:
	if _held:
		return
	var new_plan := ImageSettings.current(ImageSettings.profile(), get_window())
	if new_plan != plan:
		plan = new_plan
		pacer = ImagePacer.start(plan["start"])
		_forget_window()
	_screen = read_screen.call()
	var refresh_rate: float = _screen[0]
	Engine.max_fps = ImageSettings.max_fps_for(plan["cap"], refresh_rate)
	room = ImageSettings.room_for(plan["cap"], refresh_rate)
	_apply_scale()


func scale() -> float:
	return WS.IMAGE_SCALES[pacer["step"]]


func _apply_scale() -> void:
	var window := get_window()
	if is_equal_approx(window.scaling_3d_scale, scale()):
		return
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if scale() >= 1.0 else ImageSettings.upscaler()
	window.scaling_3d_scale = scale()


## L'écran peut changer de cadence sans que la fenêtre bouge.
func look_at_screen(delta: float) -> void:
	_since_look += delta
	if _since_look < WS.IMAGE_SCREEN_POLL:
		return
	_since_look = 0.0
	if read_screen.call() != _screen:
		refresh()


func _process(delta: float) -> void:
	if _held or plan.is_empty():
		return
	look_at_screen(delta)
	if not is_playing(get_tree().current_scene):
		_playing_for = 0.0
		_told = false
		_forget_window()
		return
	_playing_for += clock.frame_ms / 1000.0 # le vrai temps : Godot raccourcit celui des images très longues
	# Une fenêtre qu'on ne regarde pas est bridée par le système : elle ne dit rien.
	if not plan["auto"] or not get_window().has_focus() or _playing_for < WS.PACER_SETTLE:
		_forget_window()
		return
	_frames.append(clock.frame_ms)
	if clock.gpu_ms > 0.0:
		_gpus.append(clock.gpu_ms)
	_cpus.append(clock.cpu_ms())
	_window_ms += clock.frame_ms
	if _window_ms < WS.PACER_WINDOW * 1000.0:
		return
	var before: int = pacer["step"]
	pacer = ImagePacer.next(pacer, ImagePacer.window(_frames, _gpus, room, _cpus), room,
		ImagePacer.bounds(plan["start"], plan["bottom"], plan["top"], plan["cost"], plan["trial_ms"]))
	if pacer["step"] != before:
		ImageReport.note_change(before, pacer["step"], pacer["why"])
	elif not (pacer["why"] as String).is_empty(): # comparé, et rien à changer
		ImageReport.note(ImageReport.KEPT_LINE % pacer["why"])
	_forget_window()
	_apply_scale()
	if pacer["heavy"] >= WS.PACER_HEAVY_TIME and not _told:
		_told = true
		_ease_quality()


## La définition n'y peut plus rien : une qualité plus légère au prochain monde, et
## on le dit. Rien à dire en « basse », il n'y a pas plus léger.
func _ease_quality() -> void:
	var text := heavy_text(VisualSettings.quality(), VisualSettings.quality_is_explicit())
	if text.is_empty():
		return
	if not VisualSettings.quality_is_explicit():
		ImageSettings.ease(ImageSettings.profile(), VisualSettings.quality())
	ImageReport.note(ImageReport.EASED_LINE)
	(get_tree().current_scene.get("hud") as Hud).notify(text)


static func heavy_text(quality: String, forced: bool) -> String:
	var rank := WS.QUALITY_LEVELS.find(quality)
	if rank <= 0:
		return ""
	var lighter := WS.QUALITY_LEVELS[rank - 1]
	return FORCED_TEXT % [quality, lighter] if forced else EASED_TEXT % lighter


func _forget_window() -> void:
	_frames.clear()
	_gpus.clear()
	_cpus.clear()
	_window_ms = 0.0


## Vrai quand on joue pour de bon : un monde ouvert, le voile levé.
static func is_playing(scene: Node) -> bool:
	if scene == null:
		return false
	var player: Variant = scene.get("local_player")
	var hud: Variant = scene.get("hud")
	return is_instance_valid(player) and is_instance_valid(hud) and hud is Hud and not (hud as Hud).veil.up
