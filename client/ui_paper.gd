class_name UiPaper
extends StyleBox
## Une feuille de papier : bord coupé à la main, grain léger, ombre douce et, sur une
## feuille dont le bas à droite reste vide (la carte), l'esquisse d'une pierre levée.
## Tout est tracé par le code, et toujours le même pour une même taille.

## Écart du bord à la règle (px), et longueur d'une ondulation.
const EDGE_WAVE := 1.7
const EDGE_STEP := 13.0
const CORNER_STEPS := 5
const GRAIN_SIZE := 128
## Le grain reste en retrait du bord : il ne dépasse pas des coins ronds.
const GRAIN_INSET := 7.0
const GRAIN_FORCE := 0.07
## L'ombre : de plus en plus large et pâle.
const SHADOWS: Array[Vector2] = [Vector2(2.0, 0.42), Vector2(5.0, 0.26), Vector2(9.0, 0.16), Vector2(14.0, 0.09)]
const SHADOW_DOWN := 5.0
## L'esquisse : sa hauteur, sa force, et la plus petite feuille qui en porte une.
const SKETCH_HEIGHT := 118.0
const SKETCH_FORCE := 0.10
const SKETCH_SHEET := Vector2(300.0, 220.0)
## La pierre percée, une touffe d'herbe de chaque côté (0 à 1, vers le haut).
const STONE: Array[Vector2] = [Vector2(0.24, 0.0), Vector2(0.20, 0.22), Vector2(0.22, 0.50), Vector2(0.19, 0.78), Vector2(0.27, 0.96),
	Vector2(0.42, 1.0), Vector2(0.55, 0.91), Vector2(0.60, 0.70), Vector2(0.57, 0.44), Vector2(0.62, 0.20), Vector2(0.60, 0.0)]
const EYE := Vector2(0.40, 0.70)
const EYE_RADIUS := 0.085
const GRASS := [
	[Vector2(0.02, 0.0), Vector2(0.03, 0.09), Vector2(0.0, 0.17)], [Vector2(0.06, 0.0), Vector2(0.09, 0.12), Vector2(0.13, 0.21)],
	[Vector2(0.11, 0.0), Vector2(0.14, 0.07), Vector2(0.19, 0.12)], [Vector2(0.68, 0.0), Vector2(0.67, 0.10), Vector2(0.70, 0.20)],
	[Vector2(0.72, 0.0), Vector2(0.76, 0.08), Vector2(0.83, 0.14)]]

static var _grain: ImageTexture

var sketched := false


## Feuille dont le contenu est à `margin` px du bord.
static func create(margin: float, with_sketch := false) -> UiPaper:
	var p := UiPaper.new()
	p.sketched = with_sketch
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		p.set_content_margin(side, margin)
	return p


func _draw(item: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 * UiStyle.PANEL_RADII.max() or rect.size.y < 2.0 * UiStyle.PANEL_RADII.max():
		return
	for s in SHADOWS:
		var cast := outline(rect.grow(s.x))
		for i in cast.size():
			cast[i].y += SHADOW_DOWN
		RenderingServer.canvas_item_add_polygon(item, cast, [Color(UiStyle.SHADOW, s.y * UiStyle.SHADOW.a)])
	var edge := outline(rect)
	RenderingServer.canvas_item_add_polygon(item, edge, [UiStyle.PAPER])
	RenderingServer.canvas_item_add_texture_rect(item, rect.grow(-GRAIN_INSET), grain().get_rid(), true, Color(UiStyle.WOOD_DARK, GRAIN_FORCE))
	edge.append(edge[0])
	RenderingServer.canvas_item_add_polyline(item, edge, [Color(UiStyle.WOOD, 0.75)], 1.6, true)
	if sketched and rect.size.x >= SKETCH_SHEET.x and rect.size.y >= SKETCH_SHEET.y:
		_sketch(item, rect.end - Vector2(SKETCH_HEIGHT * 0.86 + 16.0, 14.0))


static func _sketch(item: RID, foot: Vector2) -> void:
	var ink := Color(UiStyle.WOOD_DARK, SKETCH_FORCE)
	var at := func(p: Vector2) -> Vector2: return foot + Vector2(p.x, -p.y) * SKETCH_HEIGHT
	var stone := PackedVector2Array()
	for p in STONE:
		stone.append(at.call(p))
	RenderingServer.canvas_item_add_polygon(item, stone, [Color(ink, ink.a * 0.5)])
	RenderingServer.canvas_item_add_polyline(item, stone, [ink], 2.2, true)
	var eye := PackedVector2Array()
	for i in 17:
		eye.append(at.call(EYE + Vector2.from_angle(TAU * i / 16.0) * EYE_RADIUS))
	RenderingServer.canvas_item_add_polygon(item, eye.slice(0, 16), [Color(UiStyle.PAPER, 0.8)])
	RenderingServer.canvas_item_add_polyline(item, eye, [ink], 2.2, true)
	for blade: Array in GRASS:
		for i in blade.size() - 1:
			RenderingServer.canvas_item_add_line(item, at.call(blade[i]), at.call(blade[i + 1]), ink, 2.0, true)


## Le bord de la feuille `rect` : des coins un peu inégaux, des côtés qui ondulent.
static func outline(rect: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var along := 0.0
	for i in 4:
		var r: float = UiStyle.PANEL_RADII[i]
		var into := (corners[(i + 1) % 4] - corners[i]).normalized() # le côté qui suit ce coin
		var from := (corners[i] - corners[(i + 3) % 4]).normalized()
		var center := corners[i] - from * r + into * r
		for k in CORNER_STEPS + 1:
			var a := PI * 0.5 * k / CORNER_STEPS
			out.append(center + from * r * sin(a) - into * r * cos(a))
		var length := corners[i].distance_to(corners[(i + 1) % 4]) - r - UiStyle.PANEL_RADII[(i + 1) % 4]
		var steps := maxi(1, int(length / EDGE_STEP))
		for k in range(1, steps):
			var u := length * k / steps
			var p := center + from * r + into * u
			var wave := sin((along + u) * 0.031) * 0.6 + sin((along + u) * 0.083 + 1.7) * 0.4
			out.append(p - from * EDGE_WAVE * absf(wave) * sin(PI * float(k) / steps))
		along += length
	return out


## Le grain : des fibres fines et pâles, sans couture d'un carreau à l'autre.
static func grain() -> ImageTexture:
	if _grain == null:
		var noise := FastNoiseLite.new()
		noise.seed = 7
		noise.frequency = 0.19
		noise.fractal_octaves = 3
		var from := noise.get_seamless_image(GRAIN_SIZE, GRAIN_SIZE)
		from.convert(Image.FORMAT_L8)
		var data := from.get_data()
		var pixels := PackedByteArray()
		pixels.resize(data.size() * 2)
		for i in data.size():
			pixels[i * 2] = 255
			pixels[i * 2 + 1] = clampi((data[i] - 70) * 2, 0, 255)
		_grain = ImageTexture.create_from_image(Image.create_from_data(GRAIN_SIZE, GRAIN_SIZE, false, Image.FORMAT_LA8, pixels))
	return _grain
