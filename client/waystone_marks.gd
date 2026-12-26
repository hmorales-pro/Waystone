class_name WaystoneMarks
extends RefCounted
## Symboles des pierres de chemin (jalon 9), dessinés à la main (aucune
## image, aucun caractère Unicode) et partagés par la carte (MapView) et le
## carnet (JournalMark) : la forme dit l'état, la couleur ne fait que
## l'appuyer (code turquoise des pierres, or blanc de la Mère).
## - pierre endormie : losange vide ;
## - pierre rallumée : losange plein, surmonté d'un trait vertical (sa lueur) ;
## - Pierre-Mère endormie : étoile vide à huit branches ; embrasée : pleine ;
## - zone floue (une pierre dort par ici) : cercle en pointillés, tramé ;
## - début d'un filon : cercle fin et plein, sans trame, un trait de veine au
##   milieu ; rocher noté : le trait seul, le dessin du rocher vu d'en haut ;
## - fragment gravé (carnet) : une spirale, comme celles des pierres.
## Et, sur la carte, le radeau : une coque, la proue en pointe vers son cap ; en
## pointillé si c'est celui d'un autre. Et la petite coupe d'une base que l'on rejoint par
## une pierre de passage.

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
## Début d'un filon : opacité du fond, trait du milieu (fraction du rayon).
const VEIN_ZONE_FILL_ALPHA := 0.08
const VEIN_ZONE_MARK := 0.42
## Trait d'un rocher : largeur du dessin (fraction de sa demi-longueur), et
## brins grossis pour rester lisibles à cette taille.
const VEIN_WIDTH := 0.62
const VEIN_THICKEN := 1.5
## Coque d'un radeau (fractions de sa demi-longueur, proue vers -y) ; un côté en
## pointillé est fait de HULL_DASHES tirets.
const HULL: PackedVector2Array = [Vector2(0.0, -1.0), Vector2(0.58, -0.42), Vector2(0.58, 0.86), Vector2(-0.58, 0.86), Vector2(-0.58, -0.42)]
const HULL_DASHES := 2
## Coupe (fractions de sa demi-hauteur) : le tour, de haut en bas puis de bas en haut ;
## l'eau, un creux clair sous le bord.
const CUP: PackedVector2Array = [Vector2(-1.05, -0.80), Vector2(-0.88, -0.12), Vector2(-0.40, 0.25), Vector2(-0.40, 0.42),
	Vector2(-0.70, 0.88), Vector2(0.70, 0.88), Vector2(0.40, 0.42), Vector2(0.40, 0.25), Vector2(0.88, -0.12), Vector2(1.05, -0.80)]
const CUP_WATER := Vector2(0.60, -0.38)
## Spirale : tours et points par tour.
const SPIRAL_TURNS := 2.5
const SPIRAL_STEPS := 16


## Coque d'un radeau centrée en `c`, de demi-longueur `r`, cap `yaw` (0 : vers le
## haut de la carte, comme Raft.forward_of). `dashed` : celui d'un autre, en pointillé
## et sans fond.
static func draw_raft(ci: CanvasItem, c: Vector2, r: float, yaw: float, dashed: bool, ink: Color, fill: Color,
		width: float, halo: Color) -> void:
	var pts := hull_points(c, r, yaw)
	_outline(ci, pts, halo, width * 3.0)
	if not dashed:
		ci.draw_colored_polygon(pts, fill)
		_outline(ci, pts, ink, width)
		return
	for i in pts.size():
		var a := pts[i]
		var side := pts[(i + 1) % pts.size()] - a
		var step := 1.0 / (HULL_DASHES * 2 - 1)
		for k in HULL_DASHES:
			ci.draw_line(a + side * step * 2 * k, a + side * step * (2 * k + 1), ink, width, true)


static func hull_points(c: Vector2, r: float, yaw: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in HULL:
		out.append(c + p.rotated(-yaw) * r)
	return out


## Coupe d'une pierre de passage, centrée en `c`, de demi-hauteur `r` : pleine, un trait
## d'eau (`water`) sous le bord.
static func draw_cup(ci: CanvasItem, c: Vector2, r: float, ink: Color, fill: Color, water: Color, width: float, halo: Color) -> void:
	var pts := PackedVector2Array()
	for p in CUP:
		pts.append(c + p * r)
	_outline(ci, pts, halo, width * 3.0)
	ci.draw_colored_polygon(pts, fill)
	_outline(ci, pts, ink, width)
	ci.draw_line(c + Vector2(-CUP_WATER.x, CUP_WATER.y) * r, c + CUP_WATER * r, water, width * 1.6, true)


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


## « Un filon commence par ici » : cercle fin de rayon `r`, sans trame, avec au
## milieu, ou en `at`, un petit trait de veine (toujours le même : ce n'est pas un
## rocher noté, il ne dit aucune direction, d'où sa pointe vers le bas).
static func draw_vein_zone(ci: CanvasItem, c: Vector2, r: float, ink: Color, dark: Color, width: float,
		mark := 0.0, at := Vector2.INF) -> void:
	ci.draw_circle(c, r, Color(ink, ink.a * VEIN_ZONE_FILL_ALPHA))
	ci.draw_arc(c, r, 0.0, TAU, 48, Color(dark, 0.45), width * 1.8, true)
	ci.draw_arc(c, r, 0.0, TAU, 48, ink, width * 0.8, true)
	draw_vein(ci, at if at.is_finite() else c, mark if mark > 0.0 else r * VEIN_ZONE_MARK, PI / 2.0, VeinSites.Form.THIN, dark, width * 0.8, ink)


## Trait d'un rocher noté : ses brins (VeinMarks) vus d'en haut, centrés en
## `c`, de demi-longueur `r`, la source dans la direction `angle` (radians, x
## vers la droite, y vers le bas : le plan x, z du monde).
static func draw_vein(ci: CanvasItem, c: Vector2, r: float, angle: float, form: int, ink: Color, width: float,
		halo: Color = Color.TRANSPARENT, mirror := false) -> void:
	var lines := vein_lines(c, r, angle, form, mirror)
	if halo.a > 0.0:
		for line in lines:
			ci.draw_polyline(line[0], halo, line[1] + width * 2.4, true)
	for line in lines:
		ci.draw_polyline(line[0], ink, maxf(line[1], width), true)


## Brins d'un trait : [[points, épaisseur], …], le tronc d'abord (pur, testé).
static func vein_lines(c: Vector2, r: float, angle: float, form: int, mirror := false) -> Array[Array]:
	var out: Array[Array] = []
	for strand in VeinMarks.strands(form, mirror):
		var pts := PackedVector2Array()
		var thick := 0.0
		for p in strand:
			pts.append(c + Vector2(p.x, p.y * VEIN_WIDTH).rotated(angle) * r)
			thick = maxf(thick, p.z)
		out.append([pts, thick * 2.0 * r * VEIN_WIDTH * VEIN_THICKEN])
	return out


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
