class_name WindVane
extends HBoxContainer
## Le vent, pour qui tient la barre d'un radeau à voile : sa coque, proue en haut, le
## vent qui lui arrive dessus, et deux mots (« vent d'ouest, dans le dos »), écrits sur
## le monde comme l'heure et la piste (UiStyle.WORLD_LABEL). Refaits seulement quand le
## vent ou le cap ont tourné. Affichage seul : le vent se calcule de la même façon chez
## tout le monde (Wind.at).

## Taille du dessin (px), demi-longueur de la coque, et où passent les trois traits du
## vent : de la pointe à la queue, et leur écart.
const BOX := 34.0
const HULL := 9.0
const TIP := 9.5
const TAIL := 16.0
const APART := 4.5
## Ce dont le vent change (au carré, il va de WS.WIND_FORCE_MIN à 1) avant qu'on le redise.
const TURNED := 0.0001

var _dial := Control.new()
var _label := UiStyle.label("", UiStyle.WORLD_LABEL)
## Vers où va le vent sur le dessin (unitaire), proue en haut.
var _along := Vector2.ZERO
var _wind := Vector2.ZERO # celui de la dernière fois


func _init() -> void:
	name = "WindVane"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", WS.DAY_ICON_GAP)
	_dial.custom_minimum_size = Vector2(BOX, BOX)
	_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dial.draw.connect(_draw_dial)
	add_child(_dial)
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_label)


## Montre `wind` à la barre d'un radeau de cap `yaw`.
func follow(wind: Vector2, yaw: float) -> void:
	var along := wind.normalized().rotated(yaw)
	if along.distance_squared_to(_along) <= TURNED and wind.distance_squared_to(_wind) <= TURNED:
		return
	_along = along
	_wind = wind
	_label.text = "%s, %s" % [Wind.name_of(wind), Wind.hold_of(Wind.favor(wind, yaw))]
	_dial.queue_redraw()


func text() -> String:
	return _label.text


func _draw_dial() -> void:
	var c := Vector2(BOX, BOX) * 0.5
	WaystoneMarks.draw_raft(_dial, c, HULL, 0.0, false, UiStyle.CREAM, UiStyle.WOOD, 1.4, UiStyle.OUTLINE)
	var side := _along.orthogonal()
	for ink: Array in [[UiStyle.OUTLINE, 4.0], [UiStyle.CREAM, 1.6]]:
		for i: int in [-1, 0, 1]:
			var from := c - _along * (TAIL - absf(i) * 1.5) + side * APART * i
			var to := c - _along * (TIP + absf(i) * 2.0) + side * APART * i
			_dial.draw_line(from, to, ink[0], ink[1], true)
		var tip := c - _along * TIP
		for i: float in [-1.0, 1.0]:
			_dial.draw_line(tip, tip - _along * 3.6 + side * 3.0 * i, ink[0], ink[1], true)
