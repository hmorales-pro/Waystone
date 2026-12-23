class_name InputGlyph
extends Control
## Dessin d'une touche du clavier ou d'un geste de la souris, tracé par le code
## (aucune image) : aide sous le viseur (AimHelp), page des touches (KeysPanel).
## Une touche porte son libellé selon le clavier (KeyLabels). Le bouton de la
## souris à presser se lit à sa forme autant qu'à sa couleur : plein, plus
## grand que l'autre, et des traits de clic à côté.

enum Kind { KEY, MOUSE_LEFT, MOUSE_RIGHT, MOUSE_MIDDLE, WHEEL, MOUSE_MOVE }

## Dans une rangée (row), le mouvement de la souris : pas une action.
const LOOK := "@souris"
## Hauteur par défaut (px).
const HEIGHT := 24.0
const CAP_COLOR := Color("ece6d8")
const EDGE_COLOR := Color("8f8878")
const INK_COLOR := Color("2c2a26")
const PRESSED_COLOR := Color("c0461f")
const RAY_COLOR := Color("ffd873")
const TEXT_COLOR := Color(0.95, 0.95, 0.95)
const KEY_FONT_SCALE := 0.6
const KEY_PADDING := 0.32
const KEY_RADIUS := 5
const KEY_FOOT := 3
## Souris, en fractions de la hauteur : largeur du corps, bas des boutons,
## place gardée de chaque côté (traits de clic, flèches).
const BODY_WIDTH := 0.62
const BUTTON_BOTTOM := 0.46
const SIDE := 0.24

var kind := Kind.KEY
var action := &""
var label := ""
var _height := HEIGHT


## Dessin de la (première) touche de l'action `p_action`, haut de `height` px.
static func for_action(p_action: StringName, height: float = HEIGHT) -> InputGlyph:
	var g := InputGlyph.new()
	g.action = p_action
	g.kind = kind_of(p_action)
	g._setup(height)
	return g


## Rangée de dessins : chaque entrée est une action de l'InputMap, LOOK, ou un
## mot de liaison écrit tel quel (« à », « ou »).
static func row(entries: Array, height: float = HEIGHT, font_size: int = 15) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry: String in entries:
		if entry == LOOK:
			var g := InputGlyph.new()
			g.kind = Kind.MOUSE_MOVE
			g._setup(height)
			box.add_child(g)
		elif InputMap.has_action(entry):
			box.add_child(for_action(entry, height))
		else:
			var word := Label.new()
			word.text = entry
			word.add_theme_font_size_override("font_size", font_size)
			word.add_theme_color_override("font_color", TEXT_COLOR)
			word.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(word)
	return box


## Ce qu'on dessine pour l'action `p_action`, d'après l'InputMap.
static func kind_of(p_action: StringName) -> Kind:
	if InputMap.has_action(p_action):
		for e in InputMap.action_get_events(p_action):
			if e is InputEventKey:
				return Kind.KEY
			if e is InputEventMouseButton:
				match (e as InputEventMouseButton).button_index:
					MOUSE_BUTTON_LEFT:
						return Kind.MOUSE_LEFT
					MOUSE_BUTTON_RIGHT:
						return Kind.MOUSE_RIGHT
					MOUSE_BUTTON_MIDDLE:
						return Kind.MOUSE_MIDDLE
					MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
						return Kind.WHEEL
	return Kind.KEY


func _setup(height: float) -> void:
	_height = height
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_relabel()


## Libellé et largeur selon la disposition du clavier.
func _relabel() -> void:
	if kind == Kind.KEY:
		label = KeyLabels.of(action)
		var text_width := _font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x
		custom_minimum_size = Vector2(maxf(_height, text_width + 2.0 * KEY_PADDING * _height), _height)
	else:
		custom_minimum_size = Vector2((BODY_WIDTH + 2.0 * SIDE) * _height, _height)
	queue_redraw()


func _notification(what: int) -> void:
	# La disposition du clavier a pu changer : libellé relu une fois que le HUD
	# a vidé la mémoire de KeyLabels.
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and kind == Kind.KEY:
		_relabel.call_deferred()


func _font() -> Font:
	return ThemeDB.fallback_font


func _font_size() -> int:
	return roundi(_height * KEY_FONT_SCALE)


func _draw() -> void:
	if kind == Kind.KEY:
		_draw_key()
	else:
		_draw_mouse()


func _draw_key() -> void:
	var cap := StyleBoxFlat.new()
	cap.bg_color = CAP_COLOR
	cap.set_corner_radius_all(KEY_RADIUS)
	cap.border_color = EDGE_COLOR
	cap.set_border_width_all(1)
	cap.border_width_bottom = KEY_FOOT
	draw_style_box(cap, Rect2(Vector2.ZERO, custom_minimum_size))
	var font := _font()
	var font_size := _font_size()
	var middle := (_height - KEY_FOOT) * 0.5
	var baseline := middle + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, Vector2(0.0, baseline), label, HORIZONTAL_ALIGNMENT_CENTER, custom_minimum_size.x, font_size, INK_COLOR)


func _draw_mouse() -> void:
	var h := _height
	var w := BODY_WIDTH * h
	var body := Rect2(SIDE * h, 1.0, w, h - 2.0)
	var round_px := roundi(w * 0.5)
	var style := StyleBoxFlat.new()
	style.bg_color = CAP_COLOR
	style.set_corner_radius_all(round_px)
	style.border_color = EDGE_COLOR
	style.set_border_width_all(1)
	draw_style_box(style, body)
	var split := body.position.y + BUTTON_BOTTOM * h
	var middle := body.get_center().x
	draw_line(Vector2(body.position.x + 1.0, split), Vector2(body.end.x - 1.0, split), EDGE_COLOR, 1.0)
	draw_line(Vector2(middle, body.position.y + 1.0), Vector2(middle, split), EDGE_COLOR, 1.0)
	match kind:
		Kind.MOUSE_LEFT, Kind.MOUSE_RIGHT:
			_draw_pressed_button(body, split, round_px, kind == Kind.MOUSE_RIGHT)
		Kind.MOUSE_MIDDLE, Kind.WHEEL:
			var wheel := StyleBoxFlat.new()
			wheel.bg_color = PRESSED_COLOR
			wheel.set_corner_radius_all(roundi(0.1 * h))
			draw_style_box(wheel, Rect2(middle - 0.1 * h, 0.12 * h, 0.2 * h, 0.34 * h))
			if kind == Kind.WHEEL:
				var x := body.end.x + 0.13 * h
				_draw_arrow(Vector2(x, 0.3 * h), Vector2.UP)
				_draw_arrow(Vector2(x, 0.7 * h), Vector2.DOWN)
		Kind.MOUSE_MOVE:
			_draw_arrow(Vector2(0.11 * h, 0.5 * h), Vector2.LEFT)
			_draw_arrow(Vector2(body.end.x + 0.13 * h, 0.5 * h), Vector2.RIGHT)


## Le bouton à presser : plein, un peu plus grand que l'autre, et deux traits
## de clic au-dehors.
func _draw_pressed_button(body: Rect2, split: float, round_px: int, right: bool) -> void:
	var middle := body.get_center().x
	var button := StyleBoxFlat.new()
	button.bg_color = PRESSED_COLOR
	var rect: Rect2
	if right:
		button.corner_radius_top_right = round_px
		rect = Rect2(middle, body.position.y - 1.0, body.end.x + 1.0 - middle, split - body.position.y + 1.0)
	else:
		button.corner_radius_top_left = round_px
		rect = Rect2(body.position.x - 1.0, body.position.y - 1.0, middle - body.position.x + 1.0, split - body.position.y + 1.0)
	draw_style_box(button, rect)
	var side := 1.0 if right else -1.0
	var edge := body.end.x if right else body.position.x
	var h := _height
	for ray: Array in [[Vector2(-0.04, 0.12), Vector2(0.12, 0.01)], [Vector2(0.06, 0.28), Vector2(0.22, 0.22)]]:
		var from: Vector2 = ray[0]
		var to: Vector2 = ray[1]
		draw_line(Vector2(edge + side * from.x * h, from.y * h), Vector2(edge + side * to.x * h, to.y * h), RAY_COLOR, 2.0, true)


## Petit chevron centré en `at`, vers `dir`.
func _draw_arrow(at: Vector2, dir: Vector2) -> void:
	var r := 0.12 * _height
	var across := Vector2(-dir.y, dir.x)
	draw_polyline(PackedVector2Array([at - dir * r * 0.5 + across * r, at + dir * r * 0.5, at - dir * r * 0.5 - across * r]),
		RAY_COLOR, 2.0, true)
