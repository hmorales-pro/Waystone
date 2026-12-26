class_name ArrivalVeil
extends TextureRect
## Voile de l'arrivée : cache le pays tant qu'il n'est pas bâti autour du joueur
## (sinon la mer nue, des arbres dans le ciel), puis s'efface en fondu. Le monde
## se dessine dessous dès le début : la carte graphique prépare ses programmes à
## ce moment-là. Un petit rivage s'y peint à mesure que le pays arrive ; ensuite,
## d'un lieu à l'autre du monde, le paysage de la contrée où l'on va. Affichage
## seulement (Hud, scenes/game.gd) ; jamais dans une partie sans écran.

## Le voile vient de se lever (il s'efface encore quelques instants).
signal lifted

## Vrai tant qu'il cache le pays.
var up := false
## Part bâtie, montrée par la peinture (0 à 1), qui ne recule jamais.
var progress := 0.0
var _calm := 0 # images d'affilée où tout est là
var _since := 0.0 # secondes depuis que le sol porte le joueur
var _sketch: RegionSketch
var _tween: Tween


func _init() -> void:
	name = "ArrivalVeil"
	theme = UiStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	var g := Gradient.new()
	g.set_color(0, UiStyle.SKY_TOP)
	g.set_color(1, UiStyle.SKY_BOTTOM)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2.DOWN
	texture = t
	visible = false
	_sketch = RegionSketch.create(RegionSketch.ARRIVAL, WS.ARRIVAL_SKETCH_SIZE)
	add_child(_sketch)
	_sketch.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_sketch.offset_top -= WS.ARRIVAL_SKETCH_UP
	_sketch.offset_bottom -= WS.ARRIVAL_SKETCH_UP


## Faux sans écran (tests, serveur) : le voile ne se met jamais tout seul.
static func has_screen() -> bool:
	return DisplayServer.get_name() != "headless"


## `region` : la contrée où l'on arrive, peinte dessus (RegionSketch) ; sans paysage à
## elle, le petit rivage.
func raise(region := RegionSketch.ARRIVAL) -> void:
	_sketch.region = region if RegionSketch.has(region) else RegionSketch.ARRIVAL
	if _tween != null:
		_tween.kill()
	up = true
	progress = 0.0
	_calm = 0
	_since = 0.0
	_sketch.drawn = 0.0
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
	_sketch.drawn = progress
	if not landed:
		_calm = 0
		return
	_since += delta
	_calm = _calm + 1 if built >= 1.0 and ready else 0
	if _calm >= WS.ARRIVAL_CALM_FRAMES or _since >= WS.ARRIVAL_PATIENCE:
		lift()
