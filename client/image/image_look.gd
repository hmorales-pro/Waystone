class_name ImageLook
extends RefCounted
## L'allure des écrans de l'image (ImageTrial, ImagePanel) : papier chaud, encre
## brune. Les variations portent les noms de celles d'UiStyle (refonte de
## l'interface) : quand ce fichier sera là, `UiStyle.theme()` remplace `theme()`
## et celui-ci disparaît.

const PAPER := Color("f7eedc")
const PAPER_SHADE := Color("eddfc4")
const FIELD := Color("fffaf0")
const INK := Color("3b2a1d")
const INK_SOFT := Color("6a523c")
const WOOD := Color("b98f5e")
const WOOD_DARK := Color("7a5233")
const MOSS := Color("58733a")
const DUSK := Color("2a1d1666")

const TITLE_LABEL := &"TitleLabel"
const HEADING_LABEL := &"HeadingLabel"
const NOTE_LABEL := &"NoteLabel"
const CHOICE_BUTTON := &"ChoiceButton"

const TITLE := 28
const HEADING := 20
const TEXT := 17
const NOTE := 15
const RADIUS := 10
const PANEL_RADIUS := 16
const PANEL_MARGIN := 22.0

static var _theme: Theme


static func theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font_size = TEXT
	t.set_color("font_color", "Label", INK)
	for e: Array in [[TITLE_LABEL, TITLE, INK], [HEADING_LABEL, HEADING, INK], [NOTE_LABEL, NOTE, INK_SOFT]]:
		t.set_type_variation(e[0], "Label")
		t.set_font_size("font_size", e[0], e[1])
		t.set_color("font_color", e[0], e[2])
	t.set_stylebox("panel", "PanelContainer", _box(PAPER, PANEL_RADIUS, PAPER, 0, Vector2.ONE * PANEL_MARGIN))
	var wide := Vector2(16, 7)
	_button(t, &"Button", {"normal": _box(PAPER_SHADE, RADIUS, WOOD, 1, wide), "hover": _box(FIELD, RADIUS, WOOD_DARK, 1, wide),
		"pressed": _box(PAPER_SHADE, RADIUS, WOOD_DARK, 2, wide), "disabled": _box(Color(PAPER_SHADE, 0.45), RADIUS, Color(WOOD, 0.35), 1, wide)})
	t.set_type_variation(CHOICE_BUTTON, "Button")
	var word := Vector2(11, 4)
	# Le choix pris se lit à son contour épais, pas seulement à sa couleur.
	_button(t, CHOICE_BUTTON, {"normal": _box(Color(PAPER, 0.0), RADIUS, Color(WOOD, 0.5), 1, word),
		"hover": _box(PAPER_SHADE, RADIUS, WOOD_DARK, 1, word), "pressed": _box(FIELD, RADIUS, MOSS, 3, word),
		"disabled": _box(Color(PAPER, 0.0), RADIUS, Color(WOOD, 0.25), 1, word)})
	return t


static func _button(t: Theme, type: StringName, boxes: Dictionary) -> void:
	for state: String in boxes:
		t.set_stylebox(state, type, boxes[state])
	t.set_stylebox("hover_pressed", type, boxes["pressed"])
	var focus := _box(Color.TRANSPARENT, RADIUS + 3, INK, 2, Vector2.ZERO)
	focus.draw_center = false
	focus.set_expand_margin_all(3)
	t.set_stylebox("focus", type, focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, type, INK)
	t.set_color("font_disabled_color", type, INK_SOFT)


static func _box(fill: Color, radius: int, border: Color, width: int, margin: Vector2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(width)
	s.content_margin_left = margin.x
	s.content_margin_right = margin.x
	s.content_margin_top = margin.y
	s.content_margin_bottom = margin.y
	return s


static func label(text: String, variation := &"") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	return l
