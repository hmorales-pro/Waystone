class_name ItemIcons
extends RefCounted
## Icônes des objets qui ne sont pas des blocs (jalon 10) : sac, recettes et
## carnet. Dessinées par du code d'après la forme et la couleur données par le
## contenu (Items, « icon » : une des WS.ITEM_ICON_SHAPES), en facettes
## éclairées comme les icônes des blocs (BlockIcons) et cernées d'un trait
## sombre (lisibles sur le sac sombre comme sur le papier du carnet). Les
## mêmes dans les deux styles. Une forme inconnue est une bourse nouée : aucun
## objet n'a besoin d'une image.
##
## Chaque icône est une liste de pièces [contour, couleur, sommet clair] dans
## un carré de côté 1 (y vers le bas), rastérisée ligne par ligne en grand
## puis réduite. Calculée une fois par forme et couleur, à la demande.

## Suréchantillonnage (bords lisses) et trait autour des pièces (part du côté).
const SUPERSAMPLE := 3
const OUTLINE := 0.028
const OUTLINE_COLOR := Color(0.13, 0.1, 0.09)
## Teinte de la facette la plus sombre et de la plus claire, et décalage du
## sommet clair vers la lumière (part de la demi-taille de la pièce).
const SHADE_MIN := 0.74
const SHADE_MAX := 1.14
const APEX_SHIFT := 0.3
## Facettes d'un rond.
const ROUND_FACETS := 10
## Couleur principale de chaque forme quand les données n'en donnent pas.
const DEFAULT_COLORS := {
	"waystone:berries": Color("7a2a4a"),
	"waystone:mushroom": Color("b0603a"),
	"waystone:seeds": Color("c9a45a"),
	"waystone:egg": Color("efe6d2"),
	"waystone:baked_egg": Color("f4eee0"),
	"waystone:tart": Color("c98a45"),
	"waystone:cake": Color("cf9a4f"),
	"waystone:antler": Color("b9946a"),
	"waystone:feather": Color("e6e9ee"),
	"waystone:fleece": Color("efe8da"),
	"waystone:shell": Color("d9744a"),
	"waystone:axe": Color("aab0b8"),
	"waystone:pickaxe": Color("8f979f"),
	"waystone:spyglass": Color("c08a3e"),
	"waystone:lantern": Color("ffc95e"),
	"waystone:boots": Color("a8743f"),
	"waystone:pouch": Color("b08a5c"),
}
## Couleurs des détails.
const LEAF := Color("4f8a45")
const STEM := Color("e9dcc3")
const YOLK := Color("f0a93a")
const FILLING := Color("7a2a4a")
const HANDLE := Color("8a5f38")
const IRON := Color("5b5048")
const SOLE := Color("5a4632")
const WOOL := Color("efe8da")
const LENS := Color("bfe0e6")
const TIE := Color("6b4a2b")

static var _icons := {}


## Forme et couleur de l'objet `key` : {shape, color}, celle de la forme si les
## données n'en donnent pas (icône, outil dans la main : ToolMesh).
static func look_of(key: String) -> Dictionary:
	var look: Dictionary = Items.def(key)["icon"]
	var color: Color = look["color"]
	return {"shape": look["shape"], "color": color if color.a > 0.0 else DEFAULT_COLORS[look["shape"]]}


## Icône de l'objet `key` (jamais null : la bourse pour un objet inconnu).
static func icon(key: String) -> Texture2D:
	var look := look_of(key)
	var shape: String = look["shape"]
	var color: Color = look["color"]
	var id := "%s %s" % [shape, color.to_html()]
	if not _icons.has(id):
		_icons[id] = ImageTexture.create_from_image(build_image(shape, color))
	return _icons[id]


## Dessine d'avance les icônes de tous les objets du jeu (environ 10 ms
## chacune) : le sac s'ouvre ensuite sans à-coup. À appeler pendant le
## chargement de la partie.
static func warm_up() -> void:
	for key in Items.keys():
		icon(key)


## Pastille d'une entrée (bloc ou objet, voir Items) de taille `size` : la
## pastille du bloc, ou l'icône de l'objet. Elle laisse passer les clics.
static func swatch(entry: Variant, size: Vector2) -> Control:
	if entry is int:
		return BlockSwatch.create(entry, size)
	var t := TextureRect.new()
	t.texture = icon(str(entry))
	t.custom_minimum_size = size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Réduite pour l'affichage : lissée (le filtre du projet garde les pixels).
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Image de la forme `shape` (inconnue : la bourse), de couleur principale
## `color`, WS.ICON_PX de côté, fond transparent.
static func build_image(shape: String, color: Color) -> Image:
	var side := WS.ICON_PX * SUPERSAMPLE
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	# Fond transparent mais de la couleur du trait : le lissage ne noircit pas
	# les bords.
	img.fill(Color(OUTLINE_COLOR, 0.0))
	var pieces := _pieces(shape, color)
	for p: Array in pieces:
		for grown in Geometry2D.offset_polygon(p[0], OUTLINE, Geometry2D.JOIN_ROUND):
			_fill(img, grown, OUTLINE_COLOR)
	for p: Array in pieces:
		_facets(img, p[0], p[1], p[2])
	img.resize(WS.ICON_PX, WS.ICON_PX, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return img


# --- Formes ----------------------------------------------------------------------------

## Pièces de la forme, de l'arrière vers l'avant.
static func _pieces(shape: String, color: Color) -> Array:
	var out := []
	match shape:
		"waystone:berries":
			_piece(out, _strip([Vector2(0.52, 0.42), Vector2(0.6, 0.12)], 0.05), LEAF.darkened(0.3))
			_piece(out, _leaf(Vector2(0.58, 0.2), Vector2(0.92, 0.22), 0.11), LEAF)
			_piece(out, _leaf(Vector2(0.55, 0.22), Vector2(0.2, 0.16), 0.1), LEAF.darkened(0.12))
			_piece(out, _round(Vector2(0.52, 0.42), Vector2(0.18, 0.18)), color.darkened(0.12))
			_piece(out, _round(Vector2(0.32, 0.66), Vector2(0.2, 0.2)), color)
			_piece(out, _round(Vector2(0.68, 0.7), Vector2(0.2, 0.2)), color.lightened(0.06))
		"waystone:mushroom":
			_piece(out, _poly([0.66, 0.6, 0.8, 0.6, 0.83, 0.88, 0.63, 0.88]), STEM.darkened(0.08))
			_piece(out, _poly([0.52, 0.62, 0.6, 0.48, 0.74, 0.43, 0.88, 0.49, 0.95, 0.63]), color.darkened(0.15))
			_piece(out, _poly([0.32, 0.48, 0.5, 0.48, 0.55, 0.9, 0.27, 0.9]), STEM)
			_piece(out, _poly([0.05, 0.53, 0.11, 0.3, 0.26, 0.14, 0.43, 0.09, 0.6, 0.15, 0.73, 0.31, 0.78, 0.53]), color)
			_piece(out, _round(Vector2(0.3, 0.3), Vector2(0.06, 0.05)), STEM)
			_piece(out, _round(Vector2(0.52, 0.38), Vector2(0.07, 0.055)), STEM)
		"waystone:seeds":
			for s: Array in [[0.34, 0.3, 0.9], [0.68, 0.28, -0.7], [0.5, 0.52, 0.15], [0.24, 0.68, -0.4], [0.76, 0.66, 0.7],
					[0.5, 0.82, -1.35]]:
				_piece(out, _grain(Vector2(s[0], s[1]), s[2]), color.lightened(0.1 * absf(s[2])))
		"waystone:egg":
			_piece(out, _egg(Vector2(0.5, 0.53), 0.3, 0.4), color)
		"waystone:baked_egg":
			_piece(out, _poly([0.12, 0.56, 0.1, 0.38, 0.26, 0.24, 0.44, 0.2, 0.62, 0.14, 0.82, 0.26, 0.9, 0.46, 0.86, 0.68,
				0.68, 0.8, 0.5, 0.86, 0.3, 0.8, 0.2, 0.7]), color)
			_piece(out, _round(Vector2(0.52, 0.49), Vector2(0.2, 0.19)), YOLK)
		"waystone:tart":
			_piece(out, _poly([0.07, 0.48, 0.93, 0.48, 0.8, 0.82, 0.2, 0.82]), color.darkened(0.12))
			_piece(out, _round(Vector2(0.5, 0.46), Vector2(0.45, 0.2)), color)
			_piece(out, _round(Vector2(0.5, 0.44), Vector2(0.34, 0.13)), FILLING)
			_piece(out, _strip([Vector2(0.24, 0.38), Vector2(0.76, 0.5)], 0.06), color.lightened(0.12))
			_piece(out, _strip([Vector2(0.24, 0.5), Vector2(0.76, 0.38)], 0.06), color.lightened(0.12))
		"waystone:cake":
			_piece(out, _poly([0.07, 0.48, 0.93, 0.48, 0.9, 0.66, 0.72, 0.76, 0.5, 0.79, 0.28, 0.76, 0.1, 0.66]),
				color.darkened(0.18))
			_piece(out, _round(Vector2(0.5, 0.46), Vector2(0.43, 0.22)), color)
			for s: Array in [[0.32, 0.42], [0.5, 0.36], [0.66, 0.44], [0.42, 0.54], [0.6, 0.55]]:
				_piece(out, _round(Vector2(s[0], s[1]), Vector2(0.045, 0.03)), STEM)
		"waystone:antler":
			_piece(out, _strip([Vector2(0.52, 0.52), Vector2(0.78, 0.44), Vector2(0.88, 0.24)], 0.08), color.darkened(0.08))
			_piece(out, _strip([Vector2(0.42, 0.68), Vector2(0.2, 0.56), Vector2(0.12, 0.36)], 0.08), color.darkened(0.08))
			_piece(out, _strip([Vector2(0.5, 0.42), Vector2(0.36, 0.28), Vector2(0.34, 0.1)], 0.075), color)
			_piece(out, _strip([Vector2(0.36, 0.92), Vector2(0.42, 0.68), Vector2(0.52, 0.48), Vector2(0.58, 0.28),
				Vector2(0.6, 0.08)], 0.11), color.lightened(0.06))
			_piece(out, _round(Vector2(0.36, 0.89), Vector2(0.1, 0.06)), color.darkened(0.2))
		"waystone:feather":
			_piece(out, _poly([0.3, 0.76, 0.2, 0.6, 0.26, 0.4, 0.42, 0.22, 0.62, 0.11, 0.88, 0.08, 0.86, 0.32, 0.74, 0.53,
				0.6, 0.62, 0.56, 0.7, 0.42, 0.77]), color)
			_piece(out, _strip([Vector2(0.1, 0.94), Vector2(0.34, 0.68), Vector2(0.62, 0.38), Vector2(0.84, 0.12)], 0.035),
				color.darkened(0.35))
		"waystone:fleece":
			for s: Array in [[0.26, 0.6, 0.18], [0.74, 0.6, 0.18], [0.5, 0.7, 0.2], [0.36, 0.38, 0.19], [0.64, 0.38, 0.19],
					[0.5, 0.52, 0.2]]:
				_piece(out, _round(Vector2(s[0], s[1]), Vector2(s[2], s[2])), color.darkened(0.05 * absf(s[1] - 0.5) * 4.0))
		"waystone:shell":
			_piece(out, _poly([0.06, 0.6, 0.1, 0.4, 0.24, 0.24, 0.42, 0.17, 0.58, 0.17, 0.76, 0.24, 0.9, 0.4, 0.94, 0.6,
				0.8, 0.62, 0.7, 0.76, 0.5, 0.82, 0.3, 0.76, 0.2, 0.62]), color)
			for s: Array in [[0.4, 0.7, 0.2, 0.44], [0.47, 0.68, 0.38, 0.3], [0.53, 0.68, 0.62, 0.3], [0.6, 0.7, 0.8, 0.44]]:
				_piece(out, _strip([Vector2(s[0], s[1]), Vector2(s[2], s[3])], 0.03), color.darkened(0.3))
			_piece(out, _poly([0.34, 0.74, 0.5, 0.64, 0.66, 0.74, 0.5, 0.82]), color.lightened(0.25))
		"waystone:axe":
			_piece(out, _strip([Vector2(0.24, 0.92), Vector2(0.66, 0.14)], 0.09), HANDLE)
			_piece(out, _poly([0.5, 0.2, 0.68, 0.3, 0.6, 0.45, 0.42, 0.62, 0.2, 0.52, 0.14, 0.3, 0.3, 0.28]), color)
		"waystone:pickaxe":
			_piece(out, _poly([0.08, 0.4, 0.16, 0.24, 0.32, 0.12, 0.52, 0.09, 0.72, 0.18, 0.86, 0.36, 0.92, 0.66, 0.76, 0.46,
				0.6, 0.33, 0.44, 0.27, 0.26, 0.29]), color)
			_piece(out, _strip([Vector2(0.24, 0.92), Vector2(0.6, 0.16)], 0.09), HANDLE)
		"waystone:spyglass":
			# Trois tubes, du plus fin au plus large, et le verre au bout.
			_piece(out, _strip([Vector2(0.1, 0.86), Vector2(0.34, 0.66)], 0.13), HANDLE)
			_piece(out, _strip([Vector2(0.32, 0.68), Vector2(0.58, 0.46)], 0.2), color)
			_piece(out, _poly([0.46, 0.42, 0.74, 0.14, 0.92, 0.36, 0.62, 0.62]), HANDLE.lightened(0.12))
			_piece(out, _poly([0.68, 0.16, 0.76, 0.08, 0.98, 0.34, 0.89, 0.41]), color.lightened(0.12))
			_piece(out, _strip([Vector2(0.82, 0.15), Vector2(0.94, 0.3)], 0.07), LENS)
		"waystone:lantern":
			# Un crochet, un toit, le verre qui luit entre deux montants, un pied.
			_piece(out, _strip([Vector2(0.5, 0.3), Vector2(0.36, 0.2), Vector2(0.42, 0.07), Vector2(0.6, 0.07)], 0.06), HANDLE)
			_piece(out, _poly([0.32, 0.42, 0.68, 0.42, 0.66, 0.8, 0.34, 0.8]), color)
			_piece(out, _poly([0.44, 0.52, 0.5, 0.44, 0.56, 0.54, 0.56, 0.72, 0.44, 0.72]), color.lightened(0.6))
			_piece(out, _poly([0.22, 0.44, 0.38, 0.26, 0.62, 0.26, 0.78, 0.44]), IRON)
			_piece(out, _poly([0.24, 0.78, 0.76, 0.78, 0.8, 0.92, 0.2, 0.92]), IRON)
		"waystone:boots":
			# La paire, de profil : revers de toison, tige, grosse semelle.
			for x: float in [0.1, -0.13]:
				_piece(out, _poly([0.3 + x, 0.26, 0.54 + x, 0.26, 0.55 + x, 0.56, 0.8 + x, 0.66, 0.84 + x, 0.82, 0.28 + x, 0.82]), color.darkened(x * 1.4 if x > 0.0 else 0.0))
				_piece(out, _poly([0.26 + x, 0.8, 0.85 + x, 0.8, 0.84 + x, 0.92, 0.27 + x, 0.92]), SOLE)
				_piece(out, _poly([0.23 + x, 0.12, 0.61 + x, 0.12, 0.62 + x, 0.32, 0.22 + x, 0.32]), WOOL.darkened(x if x > 0.0 else 0.0))
		_:
			_piece(out, _poly([0.38, 0.32, 0.26, 0.12, 0.42, 0.18, 0.5, 0.1, 0.58, 0.18, 0.74, 0.12, 0.62, 0.32]), color)
			_piece(out, _poly([0.4, 0.3, 0.6, 0.3, 0.8, 0.5, 0.88, 0.72, 0.76, 0.9, 0.5, 0.94, 0.24, 0.9, 0.12, 0.72,
				0.2, 0.5]), color)
			_piece(out, _strip([Vector2(0.36, 0.31), Vector2(0.64, 0.31)], 0.06), TIE)
	return out


## Ajoute une pièce : contour, couleur, sommet clair décalé vers la lumière.
static func _piece(out: Array, points: PackedVector2Array, color: Color) -> void:
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	out.append([points, color, (lo + hi) / 2.0 + _light() * (hi - lo) / 2.0 * APEX_SHIFT])


## Direction de la lumière dans l'image (y vers le bas), celle des icônes des
## blocs.
static func _light() -> Vector2:
	return Vector2(WS.ORE_STONE_LIGHT_DIR.x, -WS.ORE_STONE_LIGHT_DIR.y).normalized()


## Contour d'après ses coordonnées x, y, x, y…
static func _poly(xy: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		out.append(Vector2(xy[i], xy[i + 1]))
	return out


static func _round(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in ROUND_FACETS:
		out.append(center + Vector2.from_angle(TAU * (i + 0.5) / ROUND_FACETS) * radii)
	return out


## Œuf : plus étroit en haut.
static func _egg(center: Vector2, half_width: float, half_height: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in ROUND_FACETS + 4:
		var a := TAU * (i + 0.5) / (ROUND_FACETS + 4)
		out.append(center + Vector2(cos(a) * half_width * (1.0 + 0.2 * sin(a)), sin(a) * half_height))
	return out


## Grain en amande, tourné de `angle`.
static func _grain(center: Vector2, angle: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(-0.17, 0.0), Vector2(-0.08, -0.075), Vector2(0.06, -0.08), Vector2(0.17, 0.0),
			Vector2(0.06, 0.08), Vector2(-0.08, 0.075)]:
		out.append(center + p.rotated(angle))
	return out


## Feuille pointue de `a` à `b`, `width` de demi-largeur.
static func _leaf(a: Vector2, b: Vector2, width: float) -> PackedVector2Array:
	var side := (b - a).orthogonal().normalized() * width
	return PackedVector2Array([a, a.lerp(b, 0.35) + side, b, a.lerp(b, 0.35) - side])


## Bande de largeur `width` le long d'une ligne brisée.
static func _strip(line: Array, width: float) -> PackedVector2Array:
	var parts := Geometry2D.offset_polyline(PackedVector2Array(line), width / 2.0, Geometry2D.JOIN_ROUND,
		Geometry2D.END_ROUND)
	return parts[0]


# --- Rastérisation ------------------------------------------------------------------------

## Pièce remplie en facettes : un triangle par côté du contour vers le sommet
## clair, teinté selon l'orientation du côté. Le contour est d'abord rempli
## d'un coup (une forme creuse n'a pas toutes ses facettes à l'intérieur).
static func _facets(img: Image, points: PackedVector2Array, color: Color, apex: Vector2) -> void:
	_fill(img, points, color)
	var light := _light()
	var n := points.size()
	for i in n:
		var a := points[i]
		var b := points[(i + 1) % n]
		var outward := (a + b) / 2.0 - apex
		var t := 0.5 + 0.5 * outward.normalized().dot(light)
		var shade := lerpf(SHADE_MIN, SHADE_MAX, t)
		var c := Color(minf(color.r * shade, 1.0), minf(color.g * shade, 1.0), minf(color.b * shade, 1.0))
		for part in Geometry2D.intersect_polygons(PackedVector2Array([a, b, apex]), points):
			_fill(img, part, c)


## Remplit un contour (coordonnées de 0 à 1) ligne par ligne, règle pair-impair.
static func _fill(img: Image, points: PackedVector2Array, color: Color) -> void:
	var side := img.get_width()
	var n := points.size()
	var y0 := side
	var y1 := 0
	for p in points:
		y0 = mini(y0, floori(p.y * side))
		y1 = maxi(y1, ceili(p.y * side))
	for py in range(maxi(y0, 0), mini(y1, side)):
		var y := (py + 0.5) / side
		var xs := PackedFloat32Array()
		for i in n:
			var a := points[i]
			var b := points[(i + 1) % n]
			if (a.y <= y) != (b.y <= y):
				xs.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var x0 := clampi(roundi(xs[k] * side), 0, side)
			var x1 := clampi(roundi(xs[k + 1] * side), 0, side)
			if x1 > x0:
				img.fill_rect(Rect2i(x0, py, x1 - x0, 1), color)
