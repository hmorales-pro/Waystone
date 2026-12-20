class_name DayIcon
extends Control
## Petite icône du compteur de jours (jalon 8), dessinée (pas de caractère
## Unicode) : un arc au-dessus d'un bout d'horizon, et le soleil (le jour) ou
## la lune (la nuit) posé sur l'arc selon l'avancée de la journée ou de la
## nuit (lever à gauche, coucher à droite).

const ARC_COLOR := Color(1, 1, 1, 0.55)
const OUTLINE_COLOR := Color(0, 0, 0, 0.55)
const SUN_COLOR := Color("ffd36b")
const MOON_COLOR := Color("dfe6ff")
## Épaisseur de l'arc, de son ombre ; rayon du soleil, de la lune ; part du
## rayon de la lune laissée à l'ombre (croissant).
const ARC_WIDTH := 1.5
const OUTLINE_WIDTH := 3.5
const SUN_RADIUS := 5.0
const MOON_RADIUS := 5.0
const MOON_INNER := 0.3
const CRESCENT_POINTS := 10

## Heure du monde affichée (jours écoulés, voir DayCycle).
var time := WS.NEW_WORLD_TIME:
	set(v):
		if v != time:
			time = v
			queue_redraw()


func _init() -> void:
	custom_minimum_size = WS.DAY_ICON_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Avancée sur l'arc (0 : lever, 1 : coucher) et vrai si c'est le jour.
static func arc_progress(t: float) -> Array:
	var from_sunrise := fposmod(DayCycle.phase(t) - WS.DAWN_PHASE, 1.0)
	if from_sunrise < 0.5:
		return [from_sunrise * 2.0, true]
	return [(from_sunrise - 0.5) * 2.0, false]


func _draw() -> void:
	var s := size if size.x > 0.0 else WS.DAY_ICON_SIZE
	var radius := s.x * 0.5 - SUN_RADIUS
	var center := Vector2(s.x * 0.5, s.y - 1.5)
	# Horizon et course, avec une ombre comme les textes du HUD.
	draw_line(Vector2(0.5, center.y), Vector2(s.x - 0.5, center.y), OUTLINE_COLOR, OUTLINE_WIDTH)
	draw_arc(center, radius, PI, TAU, 24, OUTLINE_COLOR, OUTLINE_WIDTH, true)
	draw_line(Vector2(0.5, center.y), Vector2(s.x - 0.5, center.y), ARC_COLOR, ARC_WIDTH)
	draw_arc(center, radius, PI, TAU, 24, ARC_COLOR, ARC_WIDTH, true)
	var a := arc_progress(time)
	var angle := PI + float(a[0]) * PI
	var at := center + Vector2(cos(angle), sin(angle)) * radius
	if a[1]:
		draw_circle(at, SUN_RADIUS + 1.0, OUTLINE_COLOR)
		draw_circle(at, SUN_RADIUS, SUN_COLOR)
	else:
		var pts := _crescent(at, MOON_RADIUS)
		draw_circle(at, MOON_RADIUS + 1.0, OUTLINE_COLOR)
		draw_colored_polygon(pts, MOON_COLOR)


## Croissant de lune éclairé à droite : demi-cercle extérieur, puis retour
## par une demi-ellipse plus étroite.
static func _crescent(at: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in CRESCENT_POINTS + 1:
		var a := -PI / 2.0 + PI * i / CRESCENT_POINTS
		pts.append(at + Vector2(cos(a), sin(a)) * r)
	for i in range(CRESCENT_POINTS - 1, 0, -1):
		var a := -PI / 2.0 + PI * i / CRESCENT_POINTS
		pts.append(at + Vector2(cos(a) * r * MOON_INNER, sin(a) * r))
	return pts
