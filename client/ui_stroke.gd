class_name UiStroke
extends Control
## Un coup de pinceau ocre sous un titre : l'or du filon et l'encre des pistes,
## repris par l'interface. Tracé par le code, toujours le même.

## Points du trait (fraction de la largeur, écart vertical en fractions de
## l'épaisseur, épaisseur relative) : il s'écrase au départ et s'effile.
const POINTS: Array[Vector3] = [Vector3(0.0, 0.10, 0.35), Vector3(0.03, 0.0, 0.85), Vector3(0.16, -0.12, 1.0),
	Vector3(0.38, 0.06, 0.80), Vector3(0.62, -0.05, 0.72), Vector3(0.82, 0.10, 0.45), Vector3(1.0, -0.12, 0.06)]
const STEPS := 6

var color := UiStyle.OCHRE:
	set(v):
		color = v
		queue_redraw()


## Trait de `width` px (0 : toute la largeur offerte) et `thick` px d'épaisseur.
static func create(width: float, thick := 5.0) -> UiStroke:
	var s := UiStroke.new()
	s.custom_minimum_size = Vector2(width, thick * 1.6)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width > 0.0:
		s.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return s


## Un titre et son coup de pinceau.
static func title(text: String, width := 110.0) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UiStyle.label(text, UiStyle.TITLE_LABEL)
	label.name = "Text"
	box.add_child(label)
	box.add_child(create(width))
	return box


func _draw() -> void:
	var thick := size.y / 1.6
	var above := PackedVector2Array()
	var below := PackedVector2Array()
	for i in POINTS.size() - 1:
		for k in STEPS + (1 if i == POINTS.size() - 2 else 0):
			var p := POINTS[i].lerp(POINTS[i + 1], smoothstep(0.0, 1.0, float(k) / STEPS))
			p.x = lerpf(POINTS[i].x, POINTS[i + 1].x, float(k) / STEPS)
			var mid := Vector2(p.x * size.x, size.y * 0.5 + p.y * thick)
			above.append(mid - Vector2(0.0, p.z * thick * 0.5))
			below.append(mid + Vector2(0.0, p.z * thick * 0.5))
	below.reverse()
	var outline := above + below
	draw_colored_polygon(outline, color)
	outline.append(outline[0])
	draw_polyline(outline, color, 1.0, true)
