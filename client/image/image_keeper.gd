class_name ImageKeeper
extends Node
## Tient l'image tant que le jeu tourne (menu, puis parties) : plafond d'images
## par seconde, définition du monde, et la fluidité en automatique. Ne décide de
## rien : ImageSettings.plan dit les bornes, ImagePacer quand changer. L'interface
## reste toujours à pleine définition (seule l'image 3D change).
##
## Absent des tests, des outils, des captures et d'une partie sans écran
## (ImageSettings.active).

const NODE_NAME := "ImageKeeper"

var plan := {}
var clock: ImageClock
var pacer := {}
## Temps prévu pour une image (ms), d'après le plafond et l'écran.
var room := 1000.0 / WS.IMAGE_CAP_DEFAULT
var _held := false # l'essai mesure : ne toucher à rien
var _frames := PackedFloat32Array()
var _gpus := PackedFloat32Array()
var _window_ms := 0.0
var _playing_for := 0.0 # secondes depuis que le pays se voit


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


## Relit les réglages et les applique (écran « Image », fenêtre agrandie, essai).
func refresh() -> void:
	if _held:
		return
	var new_plan := ImageSettings.current(ImageSettings.profile(), get_window())
	if new_plan != plan:
		plan = new_plan
		pacer = ImagePacer.start(plan["top"])
		_forget_window()
	var refresh_rate := ImageSettings.screen_refresh(get_window())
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


func _process(_delta: float) -> void:
	if _held or plan.is_empty():
		return
	if not is_playing(get_tree().current_scene):
		_playing_for = 0.0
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
	_window_ms += clock.frame_ms
	if _window_ms < WS.PACER_WINDOW * 1000.0:
		return
	var before: int = pacer["step"]
	pacer = ImagePacer.next(pacer, ImagePacer.window(_frames, _gpus, room), room, plan["top"], plan["bottom"])
	if pacer["step"] != before:
		ImageReport.note_change(before, pacer["step"], pacer["why"])
	_forget_window()
	_apply_scale()


func _forget_window() -> void:
	_frames.clear()
	_gpus.clear()
	_window_ms = 0.0


## Vrai quand on joue pour de bon : un monde ouvert, le voile levé.
static func is_playing(scene: Node) -> bool:
	if scene == null:
		return false
	var player: Variant = scene.get("local_player")
	var hud: Variant = scene.get("hud")
	return is_instance_valid(player) and is_instance_valid(hud) and hud is Hud and not (hud as Hud).veil.up
