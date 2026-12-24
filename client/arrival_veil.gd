class_name ArrivalVeil
extends TextureRect
## Voile de l'arrivée : cache le pays tant qu'il n'est pas bâti autour du joueur
## (sinon la mer nue, des arbres dans le ciel), puis s'efface en fondu. Le monde
## se dessine dessous dès le début : la carte graphique prépare ses programmes à
## ce moment-là. Affichage seulement (Hud, scenes/game.gd) ; jamais dans une
## partie sans écran.

## Le voile vient de se lever (il s'efface encore quelques instants).
signal lifted

## Vrai tant qu'il cache le pays.
var up := false
## Part bâtie montrée par le trait (0 à 1), qui ne recule jamais.
var progress := 0.0
var _calm := 0 # images d'affilée où tout est là
var _since := 0.0 # secondes depuis que le sol porte le joueur
var _bar: ProgressBar
var _tween: Tween


func _init() -> void:
	name = "ArrivalVeil"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	var g := Gradient.new()
	g.set_color(0, WS.ARRIVAL_VEIL_TOP)
	g.set_color(1, WS.ARRIVAL_VEIL_BOTTOM)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2.DOWN
	texture = t
	visible = false
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.max_value = 1.0
	_bar.step = 0.0
	for part: Array in [["background", Color(WS.ARRIVAL_VEIL_INK, 0.18)], ["fill", Color(WS.ARRIVAL_VEIL_INK, 0.75)]]:
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(2)
		_bar.add_theme_stylebox_override(part[0], box)
	add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bar.offset_left = -WS.ARRIVAL_BAR_SIZE.x / 2.0
	_bar.offset_right = WS.ARRIVAL_BAR_SIZE.x / 2.0
	_bar.offset_top = WS.ARRIVAL_BAR_DOWN
	_bar.offset_bottom = WS.ARRIVAL_BAR_DOWN + WS.ARRIVAL_BAR_SIZE.y


## Faux sans écran (tests, serveur) : le voile ne se met jamais tout seul.
static func has_screen() -> bool:
	return DisplayServer.get_name() != "headless"


func raise() -> void:
	if _tween != null:
		_tween.kill()
	up = true
	progress = 0.0
	_calm = 0
	_since = 0.0
	_bar.value = 0.0
	modulate.a = 1.0
	visible = true


func lift() -> void:
	if not up:
		return
	up = false
	lifted.emit()
	if not is_inside_tree():
		visible = false
		return
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, WS.ARRIVAL_FADE)
	_tween.tween_callback(func() -> void: visible = false)


## À chaque image : `landed` le sol porte le joueur, `built` part du pays montrée
## autour de lui (0 à 1), `ready` le reste (lointain, ciel, roches) est là. Se
## lève après quelques images où rien ne manque ; au plus tard
## WS.ARRIVAL_PATIENCE secondes après que le sol est là.
func follow(delta: float, landed: bool, built: float, ready: bool) -> void:
	if not up:
		return
	progress = maxf(progress, minf(built, 1.0 if ready else 0.95))
	_bar.value = progress
	if not landed:
		_calm = 0
		return
	_since += delta
	_calm = _calm + 1 if built >= 1.0 and ready else 0
	if _calm >= WS.ARRIVAL_CALM_FRAMES or _since >= WS.ARRIVAL_PATIENCE:
		lift()
