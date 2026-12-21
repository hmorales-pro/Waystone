class_name BlockIcons
extends RefCounted
## Icônes des blocs pour l'interface (barre, sac, recettes) dans le style
## mid-poly (jalon 7) : un petit cube vu en perspective isométrique, ses trois
## faces visibles peintes avec l'atlas du style (BlockLibrary.build_atlas_image)
## et teintées comme sous le soleil (dessus clair, côtés plus sombres). Les
## pierres de minerai sont celles du shader du terrain (MidPolyStyle.ore_stone) ;
## le feuillage, comme dans le monde, est une boule à facettes. L'icône a donc
## l'allure du bloc posé. Calculées une fois : toutes au chargement de la
## partie (warm_up, en parallèle), sinon à la demande.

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
## Lanterne (Blocks.ICON_LANTERN), en arêtes du cube : corps vitré plus
## étroit qu'un bloc (largeur, hauteur), chapeau et socle sombres plus larges
## (largeur, épaisseur), anse dressée sur le chapeau (demi-largeur, hauteur,
## épaisseur ; en arêtes), lueur derrière (rayon, en part de l'image ;
## opacité au centre).
const LANTERN_BODY := Vector2(0.6, 0.62)
const LANTERN_CAP := Vector2(0.78, 0.11)
const LANTERN_HANDLE := Vector3(0.2, 0.32, 0.08)
const LANTERN_GLOW_RADIUS := 0.5
const LANTERN_GLOW_ALPHA := 0.75

static var _atlas: Image
static var _icons := {}


## Icône du bloc `id` (null pour l'air ou un id inconnu).
static func icon(id: int) -> Texture2D:
	if id == Blocks.AIR or not Blocks.is_valid(id):
		return null
	if not _icons.has(id):
		_icons[id] = ImageTexture.create_from_image(build_image(id))
	return _icons[id]


## Calcule d'avance les icônes de tous les blocs que l'interface peut montrer
## (posables et illimités), chacune sur un fil de WorkerThreadPool : la barre,
## le sac et les recettes s'ouvrent ensuite sans à-coup. À appeler pendant le
## chargement de la partie.
static func warm_up() -> void:
	var ids: Array[int] = []
	for id: int in Blocks.PLACEABLE + Blocks.UNLIMITED:
		if not _icons.has(id) and not ids.has(id):
			ids.append(id)
	var images := build_images(ids)
	for i in ids.size():
		_icons[ids[i]] = ImageTexture.create_from_image(images[i])


## Images des icônes des blocs `ids` (comme build_image), calculées en
## parallèle. Chaque tâche ne touche que son image, créée ici ; l'atlas et les
## définitions des blocs ne sont que lus.
static func build_images(ids: Array[int]) -> Array[Image]:
	_ensure_atlas()
	var images: Array[Image] = []
	for id in ids:
		images.append(_blank())
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: _render(ids[i], images[i]), ids.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	return images


## Image de l'icône du bloc `id` (WS.ICON_PX de côté, fond transparent).
static func build_image(id: int) -> Image:
	_ensure_atlas()
	var img := _blank()
	_render(id, img)
	return img


static func _ensure_atlas() -> void:
	if _atlas == null:
		_atlas = BlockLibrary.build_atlas_image(true)


## Image transparente de WS.ICON_PX × WS.ICON_SUPERSAMPLE pixels de côté.
static func _blank() -> Image:
	var size := WS.ICON_PX * WS.ICON_SUPERSAMPLE
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


## Peint l'icône du bloc `id` dans `img` (vierge, sur-échantillonnée), puis la
## réduit à WS.ICON_PX (bords adoucis). Ne lit que l'atlas : sans risque
## depuis un autre fil.
static func _render(id: int, img: Image) -> void:
	if Blocks.look_of(id) == Blocks.LOOK_FOLIAGE:
		_paint_ball(img, id)
	elif Blocks.icon_shape(id) == Blocks.ICON_LANTERN:
		_paint_lantern(img, id)
	else:
		_paint_cube(img, id)
	img.resize(WS.ICON_PX, WS.ICON_PX, Image.INTERPOLATE_LANCZOS)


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


## Lanterne : lueur chaude derrière, socle, corps vitré étroit (les tuiles
## de la lanterne : cadre, vitres, flamme), chapeau et son anse. Même cube
## isométrique que _paint_cube, posé au même endroit (le bas au même point).
static func _paint_lantern(img: Image, id: int) -> void:
	var size := float(img.get_width())
	var s := size * CUBE_EDGE
	var cos30 := sqrt(3.0) / 2.0
	var ax := Vector2(cos30, 0.5) * s
	var az := Vector2(-cos30, 0.5) * s
	var down := Vector2(0.0, s)
	# Milieu du bas du cube de _paint_cube : le socle de la lanterne y est posé.
	var bottom := Vector2(size / 2.0, (size - 2.0 * s) / 2.0) + (ax + az) * 0.5 + down
	var def := Blocks.get_def(id)
	var glow: Color = Blocks.light_of(id).get("color", def["color"])
	var frame: Color = def.get("frame", def["color"])
	var tiles := BlockLibrary.face_tiles(id)
	# Lueur : halo rond, plus fort au centre du corps.
	var center := bottom - down * LANTERN_BODY.y * 0.5
	var radius := size * LANTERN_GLOW_RADIUS
	for py in img.get_height():
		for px in img.get_width():
			var k := 1.0 - Vector2(px + 0.5, py + 0.5).distance_to(center) / radius
			if k > 0.0:
				img.set_pixel(px, py, Color(glow.r, glow.g, glow.b, LANTERN_GLOW_ALPHA * k * k))
	var cap_h := LANTERN_CAP.y
	var body_bottom := bottom - down * cap_h
	var body_top := body_bottom - down * LANTERN_BODY.y
	var flat := func(_face: int, _uv: Vector2) -> Color: return frame
	_paint_box(img, bottom, Vector3(LANTERN_CAP.x, cap_h, LANTERN_CAP.x), ax, az, down, flat)
	_paint_box(img, body_bottom, Vector3(LANTERN_BODY.x, LANTERN_BODY.y, LANTERN_BODY.x), ax, az, down,
		func(face: int, uv: Vector2) -> Color:
			return _face_color(tiles["top"] if face == 0 else tiles["side"], uv, Color.TRANSPARENT, Vector3.UP))
	_paint_box(img, body_top, Vector3(LANTERN_CAP.x, cap_h, LANTERN_CAP.x), ax, az, down, flat)
	# Anse : un arceau dressé au milieu du chapeau.
	var lid := body_top - down * cap_h
	var rx := s * LANTERN_HANDLE.x
	var ry := s * LANTERN_HANDLE.y
	for py in img.get_height():
		for px in img.get_width():
			var q := (Vector2(px + 0.5, py + 0.5) - lid) / Vector2(rx, ry)
			if q.y <= 0.0 and absf(q.length() - 1.0) * minf(rx, ry) < s * LANTERN_HANDLE.z * 0.5:
				_put(img, px, py, frame.lightened(BlockLibrary.STYLE_LANTERN_RING_LIGHTEN), WS.ICON_SHADE_LEFT)


## Pavé isométrique (mêmes axes que _paint_cube) dont le milieu du bas est en
## `bottom`, de dimensions `dims` (en arêtes : x, hauteur, z). `color` rend la
## couleur d'une face (0 : dessus, 1 : côté gauche, 2 : côté droit) au point
## uv de la face ; elle est ensuite teintée comme sous le soleil.
static func _paint_box(img: Image, bottom: Vector2, dims: Vector3, ax: Vector2, az: Vector2, down: Vector2,
		color: Callable) -> void:
	var bx := ax * dims.x
	var bz := az * dims.z
	var bd := down * dims.y
	var top := bottom - bd - (bx + bz) * 0.5
	var shades := [WS.ICON_SHADE_TOP, WS.ICON_SHADE_LEFT, WS.ICON_SHADE_RIGHT]
	for py in img.get_height():
		for px in img.get_width():
			var p := Vector2(px + 0.5, py + 0.5)
			var face := -1
			var uv := Vector2.ZERO
			var a := _solve(p - top, bx, bz)
			if _inside(a):
				face = 0
				uv = a
			else:
				a = _solve(p - top - bz, bx, bd)
				if _inside(a):
					face = 1
					uv = a
				else:
					a = _solve(p - top - bx, bz, bd)
					if _inside(a):
						face = 2
						uv = Vector2(1.0 - a.x, a.y)
			if face >= 0:
				_put(img, px, py, color.call(face, uv), shades[face])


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
			if stone["rim"]:
				c = WS.ORE_STONE_RIM_COLOR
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
