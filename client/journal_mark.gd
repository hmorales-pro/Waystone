class_name JournalMark
extends Control
## Petits dessins du carnet de route à l'écran (jalon 8), faits à la main
## dans _draw (aucune image) :
## - COLOR_SQUARE : carré de la couleur d'une contrée sur la carte, bordé
##   d'encre ;
## - PENCIL_SQUARE : carré en pointillés au crayon (page encore vide) ;
## - STAMP : tampon rond d'une étape franchie, à l'encre, double cercle et
##   jour au milieu ;
## - STAMP_EMPTY : cercle en pointillés au crayon (étape pas encore franchie) ;
## - DIAMOND, DIAMOND_LIT, STAR, STAR_LIT, SPIRAL : pierre de chemin endormie
##   ou rallumée, Pierre-Mère endormie ou embrasée, fragment gravé (jalon 9,
##   mêmes dessins que la carte : WaystoneMarks ; `color` : le plein).
## Une étape franchie se distingue d'une autre par la forme (trait plein,
## jour écrit), pas seulement par la couleur.

enum Kind { COLOR_SQUARE, PENCIL_SQUARE, STAMP, STAMP_EMPTY, DIAMOND, DIAMOND_LIT, STAR, STAR_LIT, SPIRAL }

## Pointillés : longueur d'un trait et d'un blanc (px), épaisseur.
const DASH := 3.0
const DASH_GAP := 3.0
const LINE_WIDTH := 1.5
## Tampon : rayon du cercle intérieur (fraction du grand rayon), légère
## inclinaison (rad), taille du mot « jour » et du nombre (fraction du rayon).
const STAMP_INNER := 0.8
const STAMP_TILT := -0.18
const STAMP_WORD_SIZE := 0.36
const STAMP_DAY_SIZE := 0.62
## Segments d'un cercle en pointillés.
const CIRCLE_DASHES := 18
## Symboles des pierres : demi-hauteur (fraction du demi-côté) ; le losange
## rallumé, plus bas, laisse la place à son trait de lueur.
const STONE_MARK_SCALE := 0.82
const STONE_LIT_SCALE := 0.62

var kind := Kind.COLOR_SQUARE
var color := Color.WHITE
## Jour écrit dans le tampon (0 : aucun).
var day := 0


static func create(p_kind: Kind, side: float, p_color: Color = Color.WHITE, p_day: int = 0) -> JournalMark:
	var m := JournalMark.new()
	m.kind = p_kind
	m.color = p_color
	m.day = p_day
	m.custom_minimum_size = Vector2(side, side)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


func _draw() -> void:
	var side := minf(size.x, size.y)
	var r := Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))
	match kind:
		Kind.COLOR_SQUARE:
			var inner := r.grow(-side * 0.12)
			draw_rect(inner, color)
			draw_rect(inner, WS.JOURNAL_INK_COLOR, false, LINE_WIDTH)
		Kind.PENCIL_SQUARE:
			_dashed_rect(r.grow(-side * 0.14), WS.JOURNAL_PENCIL_COLOR)
		Kind.STAMP:
			_stamp(r.get_center(), side / 2.0 - LINE_WIDTH)
		Kind.STAMP_EMPTY:
			_dashed_circle(r.get_center(), side / 2.0 - LINE_WIDTH, WS.JOURNAL_PENCIL_COLOR)
		Kind.DIAMOND:
			WaystoneMarks.draw_diamond(self, r.get_center(), side / 2.0 * STONE_MARK_SCALE, false,
				WS.JOURNAL_INK_COLOR, color, LINE_WIDTH)
		Kind.DIAMOND_LIT:
			var h := side / 2.0 * STONE_LIT_SCALE
			WaystoneMarks.draw_diamond(self, r.get_center() + Vector2(0.0, side / 2.0 - h - LINE_WIDTH), h, true,
				WS.JOURNAL_INK_COLOR, color, LINE_WIDTH)
		Kind.STAR, Kind.STAR_LIT:
			WaystoneMarks.draw_star(self, r.get_center(), side / 2.0 * STONE_MARK_SCALE, kind == Kind.STAR_LIT,
				WS.JOURNAL_INK_COLOR, color, LINE_WIDTH)
		Kind.SPIRAL:
			WaystoneMarks.draw_spiral(self, r.get_center(), side / 2.0 * STONE_MARK_SCALE, WS.JOURNAL_INK_COLOR,
				LINE_WIDTH)


func _stamp(center: Vector2, radius: float) -> void:
	var ink := color
	draw_arc(center, radius, 0.0, TAU, 48, ink, LINE_WIDTH * 1.6, true)
	draw_arc(center, radius * STAMP_INNER, 0.0, TAU, 48, ink, LINE_WIDTH, true)
	if day <= 0:
		return
	var font := get_theme_default_font()
	draw_set_transform(center, STAMP_TILT)
	var word_size := maxi(int(radius * STAMP_WORD_SIZE), 8)
	var day_size := maxi(int(radius * STAMP_DAY_SIZE), 10)
	var word := "jour"
	var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, word_size).x
	draw_string(font, Vector2(-w / 2.0, -radius * 0.12), word, HORIZONTAL_ALIGNMENT_LEFT, -1, word_size, ink)
	var n := str(day)
	var nw := font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, day_size).x
	draw_string(font, Vector2(-nw / 2.0, radius * 0.5), n, HORIZONTAL_ALIGNMENT_LEFT, -1, day_size, ink)
	draw_set_transform(Vector2.ZERO)


func _dashed_circle(center: Vector2, radius: float, c: Color) -> void:
	var step := TAU / CIRCLE_DASHES
	for i in CIRCLE_DASHES:
		draw_arc(center, radius, i * step, i * step + step * 0.55, 6, c, LINE_WIDTH, true)


func _dashed_rect(r: Rect2, c: Color) -> void:
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var length := a.distance_to(b)
		var t := 0.0
		while t < length:
			var e := minf(t + DASH, length)
			draw_line(a.lerp(b, t / length), a.lerp(b, e / length), c, LINE_WIDTH)
			t += DASH + DASH_GAP
