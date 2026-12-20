class_name PisteLine
extends Label
## Ligne de piste (jalon 8), sous « Jour N · moment » : une seule ligne de
## texte ; quand la piste est faite, un trait d'encre la barre de gauche à
## droite (`stroke`, de 0 à 1), puis elle s'efface (voir Hud._finish_piste).

## Hauteur du trait (fraction de la hauteur de la ligne) et son ombre.
const STROKE_HEIGHT := 0.55
const SHADOW_COLOR := Color(0, 0, 0, 0.6)

## Part du trait déjà tracé (0 : aucun, 1 : tout le texte).
var stroke := 0.0:
	set(v):
		stroke = clampf(v, 0.0, 1.0)
		queue_redraw()


func _draw() -> void:
	if stroke <= 0.0 or text.is_empty():
		return
	var font := get_theme_font("font")
	var font_size := get_theme_font_size("font_size")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var y := size.y * STROKE_HEIGHT
	var end := Vector2(width * stroke, y)
	# Une ombre sous l'encre, comme le contour du texte : lisible sur le ciel.
	draw_line(Vector2(0.0, y + 1.0), end + Vector2(0.0, 1.0), SHADOW_COLOR, WS.PISTE_INK_WIDTH + 1.0, true)
	draw_line(Vector2(0.0, y), end, WS.PISTE_INK_COLOR, WS.PISTE_INK_WIDTH, true)
