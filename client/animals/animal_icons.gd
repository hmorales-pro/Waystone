class_name AnimalIcons
extends RefCounted
## Silhouettes des bêtes dans le carnet (onglet « Bêtes », jalon 10) :
## dessinées par du code d'après le corps de l'espèce (AnimalMesh : archétype,
## proportions, couleurs, éléments) et le style, jamais d'après sa clé. Une
## espèce nouvelle a donc son dessin sans image.
##
## La bête, debout et de trois quarts, le museau vers la droite (vers son
## nom), est projetée sans perspective ; ses facettes sont éclairées comme les
## icônes des blocs et des objets, puis cernées d'un trait d'encre (une bête
## blanche se lit sur le papier). Chacune remplit son image : une rainette y
## est aussi grande qu'un daguet. Calculée une fois par espèce et par style.

## Côté de l'image (px ; dessinée deux fois plus grande, puis réduite : bords
## lisses), marge autour de la bête et épaisseur du trait (parts du côté).
const SIDE := 128
const MARGIN := 0.04
const OUTLINE := 0.014
## D'où on la regarde (rad) : depuis son flanc droit, tourné vers l'avant, et
## un peu d'en haut ; plus de face et de plus haut pour un corps qui rampe,
## bien plus large que haut (pinces et pattes des deux côtés).
const VIEW := Vector2(deg_to_rad(32.0), deg_to_rad(14.0))
const VIEW_OF_BODY := {AnimalMesh.CRAWLER: Vector2(deg_to_rad(58.0), deg_to_rad(34.0))}
## Éléments qui sont le présent lui-même, prêt à tomber (une plume, une vieille
## carapace) : pas sur le dessin. Les autres (des bois, une collerette) font
## partie du corps, même quand la bête ne les porte que son présent prêt.
const LOOSE_FEATURES: Array[String] = ["waystone:plume", "waystone:loose_shell"]
## Teinte de la facette la plus sombre et de la plus claire ; lumière dans le
## repère du dessin (droite, haut, vers soi).
const SHADE_MIN := 0.66
const SHADE_MAX := 1.12
const LIGHT := Vector3(-0.45, 0.78, 0.43)

static var _icons := {}


## Dessin de l'espèce `key` dans le style du jeu (jamais null : une espèce
## inconnue a le corps neutre d'Animals.unknown_species).
static func icon(key: String) -> Texture2D:
	var midpoly := VisualSettings.midpoly()
	var id := "%s|%s" % [key, midpoly]
	if not _icons.has(id):
		_icons[id] = ImageTexture.create_from_image(build_image(Animals.species(key), midpoly))
	return _icons[id]


## Dessine d'avance toutes les espèces du jeu : l'onglet s'ouvre ensuite sans
## à-coup. À appeler pendant le chargement de la partie. Les facettes sont lues
## ici, puis chaque dessin est fait sur un fil de WorkerThreadPool, dans son
## image à lui.
static func warm_up() -> void:
	var midpoly := VisualSettings.midpoly()
	var ids: Array[String] = []
	var facets: Array[Dictionary] = []
	for key in Animals.keys():
		var id := "%s|%s" % [key, midpoly]
		if not _icons.has(id):
			ids.append(id)
			facets.append(_facets(Animals.species(key), midpoly))
	if ids.is_empty():
		return
	var images: Array[Image] = []
	for i in ids.size():
		images.append(Image.new())
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: images[i].copy_from(_paint(facets[i])), ids.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i in ids.size():
		_icons[ids[i]] = ImageTexture.create_from_image(images[i])


## Pastille de l'espèce `key`, `side` px de côté. Elle laisse passer les clics.
static func swatch(key: String, side: float) -> Control:
	var t := TextureRect.new()
	t.texture = icon(key)
	t.custom_minimum_size = Vector2(side, side)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Réduite pour l'affichage : lissée (le filtre du projet garde les pixels).
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Image de l'espèce `def` (SIDE px de côté, fond transparent).
static func build_image(def: Dictionary, midpoly: bool) -> Image:
	return _paint(_facets(def, midpoly))


# --- Dessin ------------------------------------------------------------------------------

## Triangles de la bête vus de l'extérieur, projetés : {"points": trois
## Vector3 par triangle (droite, haut, vers soi, en blocs), "colors": une
## couleur éclairée par triangle}.
static func _facets(def: Dictionary, midpoly: bool) -> Dictionary:
	var view: Vector2 = VIEW_OF_BODY.get(def["body"], VIEW)
	var toward := Vector3(cos(view.x) * cos(view.y), sin(view.y), -sin(view.x) * cos(view.y))
	var right := Vector3.UP.cross(toward).normalized()
	var up := toward.cross(right)
	var light := LIGHT.normalized()
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var parts := AnimalMesh.pieces(def, midpoly)
	var pivots: Dictionary = AnimalMesh.measures(def)["pivots"]
	for piece: String in parts:
		var mesh: ArrayMesh = parts[piece]
		var at: Vector3 = pivots[piece]
		if piece == AnimalMesh.GIFT:
			if LOOSE_FEATURES.has(def["look"]["gift_feature"]):
				continue
			at = pivots[AnimalMesh.gift_on(def, midpoly)]
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var index := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
				index = arrays[Mesh.ARRAY_INDEX]
			var n := index.size() if not index.is_empty() else verts.size()
			for t in range(0, n - 2, 3):
				var corners: Array[Vector3] = []
				var tint := Color.BLACK
				for i in 3:
					var v := index[t + i] if not index.is_empty() else t + i
					var p := verts[v] + at
					corners.append(Vector3(p.dot(right), p.dot(up), p.dot(toward)))
					tint += tints[v] / 3.0
				# Faces avant dans le sens des aiguilles d'une montre (Godot).
				var normal := (corners[2] - corners[0]).cross(corners[1] - corners[0])
				if normal.z <= 0.0:
					continue
				var shade := lerpf(SHADE_MIN, SHADE_MAX, 0.5 + 0.5 * normal.normalized().dot(light))
				points.append_array(corners)
				colors.append(Color(minf(tint.r * shade, 1.0), minf(tint.g * shade, 1.0), minf(tint.b * shade, 1.0)))
	return {"points": points, "colors": colors}


## Rastérise les facettes (la plus proche gagne, pixel par pixel), les cerne
## d'encre et réduit l'image. Sans nœud ni état partagé : sans risque depuis un
## autre fil.
static func _paint(facets: Dictionary) -> Image:
	var side := SIDE * 2
	var points: PackedVector3Array = facets["points"]
	var colors: PackedColorArray = facets["colors"]
	# Fond transparent mais de la couleur du trait : le lissage ne noircit ni
	# ne blanchit les bords.
	var clear := Color(WS.JOURNAL_INK_COLOR, 0.0)
	var pixels := PackedInt32Array()
	pixels.resize(side * side)
	pixels.fill(clear.to_abgr32())
	var shadow := pixels.duplicate()
	var depth := PackedFloat32Array()
	depth.resize(side * side)
	depth.fill(-INF)
	if not points.is_empty():
		var lo := points[0]
		var hi := points[0]
		for p in points:
			lo = lo.min(p)
			hi = hi.max(p)
		var scale := side * (1.0 - 2.0 * MARGIN) / maxf(maxf(hi.x - lo.x, hi.y - lo.y), 0.001)
		var center := (lo + hi) / 2.0
		var ink := Color(WS.JOURNAL_INK_COLOR, 1.0).to_abgr32()
		for t in colors.size():
			var corners: Array[Vector3] = []
			for i in 3:
				var p := points[t * 3 + i]
				corners.append(Vector3(side / 2.0 + (p.x - center.x) * scale, side / 2.0 - (p.y - center.y) * scale, p.z))
			_fill(pixels, shadow, depth, side, corners, colors[t].to_abgr32(), ink)
	var body := Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, pixels.to_byte_array())
	var line := Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, shadow.to_byte_array())
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	out.fill(clear)
	var all := Rect2i(0, 0, side, side)
	var width := side * OUTLINE
	for i in 16: # huit directions, à toute l'épaisseur puis à la moitié
		var reach := width if i < 8 else width / 2.0
		out.blend_rect(line, all, Vector2i((Vector2.from_angle(TAU * i / 8.0) * reach).round()))
	out.blend_rect(body, all, Vector2i.ZERO)
	out.shrink_x2()
	out.generate_mipmaps()
	return out


## Remplit un triangle (px ; z : vers soi) ligne par ligne, là où rien de plus
## proche n'est déjà peint.
static func _fill(pixels: PackedInt32Array, shadow: PackedInt32Array, depth: PackedFloat32Array, side: int,
		c: Array[Vector3], color: int, ink: int) -> void:
	var area := (c[1].x - c[0].x) * (c[2].y - c[0].y) - (c[2].x - c[0].x) * (c[1].y - c[0].y)
	if absf(area) < 0.01:
		return
	# Profondeur : un plan, z = z0 + dx·x + dy·y.
	var dx := ((c[1].z - c[0].z) * (c[2].y - c[0].y) - (c[2].z - c[0].z) * (c[1].y - c[0].y)) / area
	var dy := ((c[2].z - c[0].z) * (c[1].x - c[0].x) - (c[1].z - c[0].z) * (c[2].x - c[0].x)) / area
	var y0 := maxi(floori(minf(minf(c[0].y, c[1].y), c[2].y)), 0)
	var y1 := mini(ceili(maxf(maxf(c[0].y, c[1].y), c[2].y)), side)
	for py in range(y0, y1):
		var y := py + 0.5
		var from := INF
		var to := -INF
		for i in 3:
			var a := c[i]
			var b := c[(i + 1) % 3]
			if (a.y <= y) != (b.y <= y):
				var x := a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x)
				from = minf(from, x)
				to = maxf(to, x)
		if from > to:
			continue
		var x0 := maxi(roundi(from), 0)
		var x1 := mini(roundi(to), side)
		var z := c[0].z + dx * (x0 + 0.5 - c[0].x) + dy * (y - c[0].y)
		var at := py * side + x0
		for px in range(x0, x1):
			if z > depth[at]:
				depth[at] = z
				pixels[at] = color
				shadow[at] = ink
			z += dx
			at += 1
