class_name WaystoneMarks
extends RefCounted
## Symboles des pierres de chemin (jalon 9), dessinés à la main (aucune
## image, aucun caractère Unicode) et partagés par la carte (MapView) et le
## carnet (JournalMark) : la forme dit l'état, la couleur ne fait que
## l'appuyer (code turquoise des pierres, or blanc de la Mère).
## - pierre endormie : losange vide ;
## - pierre rallumée : losange plein, surmonté d'un trait vertical (sa lueur) ;
## - Pierre-Mère endormie : étoile vide à huit branches ; embrasée : pleine ;
## - zone floue (une pierre dort par là) : cercle en pointillés, tramé ;
## - fragment gravé (carnet) : une spirale, comme celles des pierres.

## Losange : demi-largeur (fraction de la demi-hauteur) ; trait de lueur au-dessus
## (fraction de la demi-hauteur).
const DIAMOND_WIDTH := 0.68
const RAY_LENGTH := 0.75
## Étoile : branches, rayon intérieur (fraction du rayon).
const STAR_POINTS := 8
const STAR_INNER := 0.45
## Zone tramée : pointillés du bord, écart des hachures (fraction du rayon),
## opacité du fond et des hachures.
const ZONE_DASHES := 24
const ZONE_HATCH_STEP := 0.28
const ZONE_FILL_ALPHA := 0.16
const ZONE_HATCH_ALPHA := 0.55
## Spirale : tours et points par tour.
const SPIRAL_TURNS := 2.5
const SPIRAL_STEPS := 16


## Losange d'une pierre de chemin, centré en `c`, de demi-hauteur `r`.
## `lit` : plein (couleur `fill`) avec son trait de lueur ; sinon vide (le
## fond `hollow`, transparent par défaut, garde le symbole lisible sur une
## carte chargée). `halo` : liseré clair sous le trait (carte), ou transparent.
static func draw_diamond(ci: CanvasItem, c: Vector2, r: float, lit: bool, ink: Color, fill: Color,
		width: float, halo: Color = Color.TRANSPARENT, hollow: Color = Color.TRANSPARENT) -> void:
	var pts := diamond_points(c, r)
	if lit:
		var top := c - Vector2(0.0, r)
		var tip := top - Vector2(0.0, r * RAY_LENGTH)
		if halo.a > 0.0:
			ci.draw_line(top, tip, halo, width * 3.0, true)
		ci.draw_line(top, tip, ink, width, true)
	_outline(ci, pts, halo, width * 3.0)
	if lit:
		ci.draw_colored_polygon(pts, fill)
	elif hollow.a > 0.0:
		ci.draw_colored_polygon(pts, hollow)
	_outline(ci, pts, ink, width)


## Étoile à huit branches de la Pierre-Mère (pleine quand elle est embrasée).
static func draw_star(ci: CanvasItem, c: Vector2, r: float, lit: bool, ink: Color, fill: Color,
		width: float, halo: Color = Color.TRANSPARENT, hollow: Color = Color.TRANSPARENT) -> void:
	var pts := star_points(c, r)
	_outline(ci, pts, halo, width * 3.0)
	if lit:
		ci.draw_colored_polygon(pts, fill)
	elif hollow.a > 0.0:
		ci.draw_colored_polygon(pts, hollow)
	_outline(ci, pts, ink, width)


## Zone floue : cercle en pointillés de rayon `r`, fond léger et hachures
## en biais, sans nom.
static func draw_zone(ci: CanvasItem, c: Vector2, r: float, ink: Color, width: float) -> void:
	ci.draw_circle(c, r, Color(ink, ink.a * ZONE_FILL_ALPHA))
	var hatch := Color(ink, ink.a * ZONE_HATCH_ALPHA)
	var step := maxf(r * ZONE_HATCH_STEP, width * 3.0)
	var d := -r + step / 2.0
	while d < r:
		# Corde perpendiculaire à la diagonale (1, -1), à la distance d du centre.
		var half := sqrt(maxf(r * r - d * d, 0.0))
		var n := Vector2(1.0, 1.0).normalized()
		var t := Vector2(1.0, -1.0).normalized()
		ci.draw_line(c + n * d - t * half, c + n * d + t * half, hatch, width * 0.75, true)
		d += step
	var arc := TAU / ZONE_DASHES
	for i in ZONE_DASHES:
		ci.draw_arc(c, r, i * arc, i * arc + arc * 0.55, 6, ink, width, true)


## Spirale d'un fragment gravé, de rayon `r`.
static func draw_spiral(ci: CanvasItem, c: Vector2, r: float, ink: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var n := int(SPIRAL_TURNS * SPIRAL_STEPS)
	for i in n + 1:
		var t := float(i) / n
		var a := t * SPIRAL_TURNS * TAU
		pts.append(c + Vector2(cos(a), sin(a)) * r * t)
	ci.draw_polyline(pts, ink, width, true)


static func diamond_points(c: Vector2, r: float) -> PackedVector2Array:
	var w := r * DIAMOND_WIDTH
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(w, 0), c + Vector2(0, r), c + Vector2(-w, 0)])


static func star_points(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in STAR_POINTS * 2:
		var a := -PI / 2.0 + i * PI / STAR_POINTS
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * STAR_INNER))
	return pts


static func _outline(ci: CanvasItem, pts: PackedVector2Array, color: Color, width: float) -> void:
	if color.a <= 0.0:
		return
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, color, width, true)
