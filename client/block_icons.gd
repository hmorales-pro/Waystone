class_name BlockIcons
extends RefCounted
## Icônes des blocs pour l'interface (barre, sac, recettes) dans le style
## mid-poly (jalon 7) : un petit cube vu en perspective isométrique, ses trois
## faces visibles peintes avec l'atlas du style (BlockLibrary.build_atlas_image)
## et teintées comme sous le soleil (dessus clair, côtés plus sombres). Les
## pierres de minerai sont celles du shader du terrain (MidPolyStyle.ore_stone) ;
## le feuillage, comme dans le monde, est une boule à facettes. L'icône a donc
## l'allure du bloc posé. Calculées une fois, à la demande.

## Taille du cube dans l'image (arête, fraction du côté de l'image) : le cube
## isométrique fait deux arêtes de haut et √3 arêtes de large.
const CUBE_EDGE := 0.47
## Boule de feuillage : rayon (fraction du côté), nombre de facettes, teinte
## de la facette la plus sombre et de la plus claire, centre clair décalé vers
## la lumière (fraction du rayon).
const BALL_RADIUS := 0.42
const BALL_FACETS := 8
const BALL_SHADE_MIN := 0.62
const BALL_SHADE_MAX := 1.12
const BALL_CENTER_SHIFT := 0.3
## Face du minerai dessinée dans l'icône (graine fixe : toujours la même icône).
const ORE_ICON_SEED := Vector3(1.0, 2.0, 3.0)

static var _atlas: Image
static var _icons := {}


## Icône du bloc `id` (null pour l'air ou un id inconnu).
static func icon(id: int) -> Texture2D:
	if id == Blocks.AIR or not Blocks.is_valid(id):
		return null
	if not _icons.has(id):
		_icons[id] = ImageTexture.create_from_image(build_image(id))
	return _icons[id]


## Image de l'icône du bloc `id` (WS.ICON_PX de côté, fond transparent).
static func build_image(id: int) -> Image:
	if _atlas == null:
		_atlas = BlockLibrary.build_atlas_image(true)
	var size := WS.ICON_PX * WS.ICON_SUPERSAMPLE
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if Blocks.look_of(id) == Blocks.LOOK_FOLIAGE:
		_paint_ball(img, id)
	else:
		_paint_cube(img, id)
	img.resize(WS.ICON_PX, WS.ICON_PX, Image.INTERPOLATE_LANCZOS)
	return img


## Cube isométrique : sommet du dessus en haut, axe x vers la droite et le
## bas, axe z vers la gauche et le bas. Faces visibles : le dessus, le côté
## z = 1 (à gauche) et le côté x = 1 (à droite).
static func _paint_cube(img: Image, id: int) -> void:
	var size := float(img.get_width())
	var s := size * CUBE_EDGE
	var cos30 := sqrt(3.0) / 2.0
	var ax := Vector2(cos30, 0.5) * s
	var az := Vector2(-cos30, 0.5) * s
	var down := Vector2(0.0, s)
	var top := Vector2(size / 2.0, (size - 2.0 * s) / 2.0)
	var tiles := BlockLibrary.face_tiles(id)
	var ore := Blocks.ore_color(id)
	for py in img.get_height():
		for px in img.get_width():
			var p := Vector2(px + 0.5, py + 0.5)
			# Dessus : top + u·ax + w·az.
			var uw := _solve(p - top, ax, az)
			if _inside(uw):
				_put(img, px, py, _face_color(tiles["top"], uw, ore, Vector3.UP), WS.ICON_SHADE_TOP)
				continue
			# Côté gauche (z = 1) : top + az + u·ax + v·down (v vers le bas).
			var uv := _solve(p - top - az, ax, down)
			if _inside(uv):
				_put(img, px, py, _face_color(tiles["side"], uv, ore, Vector3.BACK), WS.ICON_SHADE_LEFT)
				continue
			# Côté droit (x = 1) : top + ax + w·az + v·down ; la tuile va de
			# l'arête avant (w = 1) au bord droit (w = 0).
			var wv := _solve(p - top - ax, az, down)
			if _inside(wv):
				_put(img, px, py, _face_color(tiles["side"], Vector2(1.0 - wv.x, wv.y), ore, Vector3.RIGHT),
					WS.ICON_SHADE_RIGHT)


## Couleur d'une face au point `uv` de sa tuile (y vers le bas), minerai compris.
static func _face_color(tile: Vector2i, uv: Vector2, ore: Color, side: Vector3) -> Color:
	var t := WS.STYLE_TILE_PX
	var x := clampi(int(uv.x * t), 0, t - 1)
	var y := clampi(int(uv.y * t), 0, t - 1)
	var c := _atlas.get_pixel(tile.x * t + x, tile.y * t + y)
	if ore.a > 0.0:
		# Mêmes coordonnées que le shader : v vers le haut sur les côtés.
		var face_uv := uv if side == Vector3.UP else Vector2(uv.x, 1.0 - uv.y)
		var stone := MidPolyStyle.ore_stone(face_uv, ORE_ICON_SEED + side * 3.0, WS.ORE_STONE_SHARE)
		if stone["inside"]:
			var lit := ore.lerp(WS.ORE_STONE_HIGHLIGHT, stone["shade"])
			var plate := ore.lerp(WS.ORE_STONE_HIGHLIGHT, WS.ORE_STONE_TABLE_LIGHT)
			c = plate if stone["table"] else lit
		elif stone["shadow"]:
			c = c.darkened(WS.ORE_STONE_SHADOW_DARKEN)
	return c


## Boule de feuillage : polygone de BALL_FACETS facettes autour d'un centre
## décalé vers la lumière, chacune teintée selon son orientation.
static func _paint_ball(img: Image, id: int) -> void:
	var size := float(img.get_width())
	var center := Vector2(size, size) / 2.0
	var radius := size * BALL_RADIUS
	var light := Vector2(WS.ORE_STONE_LIGHT_DIR.x, -WS.ORE_STONE_LIGHT_DIR.y).normalized() # y vers le bas
	var apex := center + light * radius * BALL_CENTER_SHIFT
	var color: Color = Blocks.get_def(id)["color"]
	var step := TAU / BALL_FACETS
	for py in img.get_height():
		for px in img.get_width():
			var p := Vector2(px + 0.5, py + 0.5)
			var d := p - center
			var a := fposmod(d.angle(), TAU)
			var k := floorf(a / step)
			# Polygone régulier : distance au côté du secteur.
			var mid := (k + 0.5) * step
			if d.dot(Vector2(cos(mid), sin(mid))) > radius * cos(step / 2.0):
				continue
			# Facette : secteur vu depuis le sommet décalé.
			var fa := fposmod((p - apex).angle(), TAU)
			var fmid := (floorf(fa / step) + 0.5) * step
			var t := 0.5 + 0.5 * Vector2(cos(fmid), sin(fmid)).dot(light)
			_put(img, px, py, color, lerpf(BALL_SHADE_MIN, BALL_SHADE_MAX, t))


## Coordonnées (a, b) de `p` dans la base (u, v).
static func _solve(p: Vector2, u: Vector2, v: Vector2) -> Vector2:
	var det := u.x * v.y - u.y * v.x
	return Vector2((p.x * v.y - p.y * v.x) / det, (u.x * p.y - u.y * p.x) / det)


static func _inside(ab: Vector2) -> bool:
	return ab.x >= 0.0 and ab.x <= 1.0 and ab.y >= 0.0 and ab.y <= 1.0


static func _put(img: Image, px: int, py: int, c: Color, shade: float) -> void:
	img.set_pixel(px, py, Color(c.r * shade, c.g * shade, c.b * shade, c.a))
