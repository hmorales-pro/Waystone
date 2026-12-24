class_name BlockIcons
extends RefCounted
## Icônes des blocs pour l'interface (barre, sac, recettes) : la matière du bloc
## (MatterMesh), la même que dans la main, vue du même œil. Peinte par du code,
## sans carte graphique, donc la même dans tous les styles et tous les moteurs :
## lumière en tons doux comme dans le pays, et chaque pièce cernée à l'encre comme
## les icônes des objets (ItemIcons).
## Calculées une fois : toutes au chargement de la partie (warm_up, en
## parallèle), sinon à la demande.

## Vers la lumière, dans le repère de l'œil (x à droite, y en haut, z vers l'œil).
const LIGHT := Vector3(-0.49, 0.68, 0.54)
## Teinte de l'ombre et de la pleine lumière, et nombre de tons de l'une à l'autre.
const SHADE := Color(0.55, 0.56, 0.68)
const LIT := Color(1.10, 1.06, 0.99)
const TONES := 40
const MARGIN := 0.02 # part du côté, autour du trait
## Un triangle dont les couleurs diffèrent se coupe en quatre, tant qu'il est plus
## grand que cela (part du côté).
const FINE := 0.05
## Écart de clarté au-delà duquel deux points ne se ressemblent plus (likeness).
const LIKE_GAP := 0.25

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
## parallèle. Chaque tâche ne touche que son image, créée ici.
static func build_images(ids: Array[int]) -> Array[Image]:
	var images: Array[Image] = []
	for id in ids:
		images.append(_blank())
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: _render(ids[i], images[i]), ids.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	return images


## Image de l'icône du bloc `id` (WS.ICON_PX de côté, fond transparent).
static func build_image(id: int) -> Image:
	var img := _blank()
	_render(id, img)
	return img


## Ressemblance de deux icônes sans leur couleur (0 : rien de commun, 1 : la
## même) : part de leur surface où toutes deux montrent quelque chose, et à peu
## près aussi clair. Ce que voit un joueur qui ne distingue pas les teintes
## (tests, tools/icones.gd).
static func likeness(a: Image, b: Image) -> float:
	var same := 0.0
	var seen := 0.0
	for y in range(1, a.get_height(), 3):
		for x in range(1, a.get_width(), 3):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			seen += maxf(p.a, q.a)
			same += minf(p.a, q.a) * maxf(1.0 - absf(p.get_luminance() - q.get_luminance()) / LIKE_GAP, 0.0)
	return same / maxf(seen, 1.0)


## Image transparente de WS.ICON_PX × WS.ICON_SUPERSAMPLE pixels de côté, de la
## couleur du trait : le lissage ne blanchit pas les bords.
static func _blank() -> Image:
	var size := WS.ICON_PX * WS.ICON_SUPERSAMPLE
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(ItemIcons.OUTLINE_COLOR, 0.0))
	return img


## Peint l'icône du bloc `id` dans `img` (vierge, sur-échantillonnée), puis la
## réduit à WS.ICON_PX (bords adoucis). Sans état partagé : sans risque depuis un
## autre fil.
static func _render(id: int, img: Image) -> void:
	var view := Basis(Vector3.RIGHT, FirstPersonArms.HELD_VIEW_PITCH)
	var shape := MatterMesh.sculpt(id)
	# Toute la matière dans l'image, trait compris.
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in shape.pieces:
		for v in p.pos:
			var q := view * v
			lo = lo.min(Vector2(q.x, q.y))
			hi = hi.max(Vector2(q.x, q.y))
	var side := img.get_width()
	var ink := ItemIcons.OUTLINE * side
	var k := (side - 2.0 * (ink + MARGIN * side)) / maxf(hi.x - lo.x, hi.y - lo.y)
	var mid := (lo + hi) * 0.5
	# Pixels : x à droite, y en bas, z vers l'œil.
	var to_image := Transform3D(Basis.from_scale(Vector3(k, -k, k)) * view, Vector3(side * 0.5 - mid.x * k, side * 0.5 + mid.y * k, 0.0))
	var work := Work.new()
	work.fine = side * FINE
	for p in shape.pieces:
		_piece(p, view, to_image, ink, work)
	img.set_data(side, side, false, Image.FORMAT_RGBA8, _paint(work, side))
	img.resize(WS.ICON_PX, WS.ICON_PX, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()


## Triangles à peindre : trois points (pixels, z vers l'œil), trois tons, et les
## couleurs de ces tons.
class Work:
	var points := PackedVector3Array()
	var tones := PackedFloat32Array()
	var palettes: Array[PackedInt32Array] = []
	var fine := 0.0
	var _known := {} # couleur -> ses tons

	func add(a: Vector3, b: Vector3, c: Vector3, ta: float, tb: float, tc: float, palette: PackedInt32Array) -> void:
		points.append(a)
		points.append(b)
		points.append(c)
		tones.append(ta)
		tones.append(tb)
		tones.append(tc)
		palettes.append(palette)

	## De l'ombre à la pleine lumière ; ce qui luit (Sculpt.GLOW) garde sa couleur.
	func palette_of(color: Color) -> PackedInt32Array:
		var key := color.to_rgba32()
		if not _known.has(key):
			var out := PackedInt32Array()
			for i in TONES + 1:
				var nl := float(i) / (TONES - 1) * 2.0 - 1.0
				var t := SHADE.lerp(LIT, 0.82 * smoothstep(-0.16, 0.40, nl) + 0.18 * smoothstep(0.45, 0.90, nl))
				if color.a < 0.5:
					t = Color.WHITE
				out.append(Color(minf(color.r * t.r, 1.0), minf(color.g * t.g, 1.0), minf(color.b * t.b, 1.0)).to_abgr32())
			_known[key] = out
		return _known[key]


## Une pièce : ses faces tournées vers l'œil, et un trait le long de ce qui la
## borde (une arête qu'une seule face visible touche), un peu derrière elle : la
## pièce le cache de son côté.
static func _piece(p: Sculpt.Piece, view: Basis, to_image: Transform3D, ink: float, work: Work) -> void:
	var index := {} # point -> son numéro
	var edges := {} # arête -> [faces visibles, bout, bout]
	for i in range(0, p.pos.size(), 3):
		var a := to_image * p.pos[i]
		var b := to_image * p.pos[i + 1]
		var c := to_image * p.pos[i + 2]
		# Le sens de Godot (horaire vu du dehors) le reste ici : y va vers le bas.
		if (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) <= 0.0:
			continue
		_face(a, b, c, _tone(view * p.nrm[i]), _tone(view * p.nrm[i + 1]), _tone(view * p.nrm[i + 2]), p.col[i], p.col[i + 1], p.col[i + 2], work)
		if not p.inked:
			continue
		var v: Array[Vector3] = [a, b, c]
		var ids: Array[int] = []
		for j in 3:
			var key := Vector3i((p.pos[i + j] * 4096.0).round())
			if not index.has(key):
				index[key] = index.size()
			ids.append(index[key])
		for j in 3:
			var l := (j + 1) % 3
			var key := Vector2i(mini(ids[j], ids[l]), maxi(ids[j], ids[l]))
			if edges.has(key):
				edges[key][0] += 1
			else:
				edges[key] = [1, v[j], v[l]]
	var black := work.palette_of(Color(ItemIcons.OUTLINE_COLOR, Sculpt.GLOW))
	for e: Array in edges.values():
		if e[0] != 1:
			continue
		var a: Vector3 = e[1]
		var b: Vector3 = e[2]
		var dir := Vector3(b.x - a.x, b.y - a.y, 0.0).normalized() * ink
		var out := Vector3(-dir.y, dir.x, 0.0)
		var behind := Vector3(0.0, 0.0, ink * 0.5)
		a -= dir * 0.4 + behind
		b += dir * 0.4 - behind
		work.add(a - out, a + out, b + out, 0.0, 0.0, 0.0, black)
		work.add(a - out, b + out, b - out, 0.0, 0.0, 0.0, black)


## Ton d'une normale `n` (repère de l'œil), de 0 à TONES - 1.
static func _tone(n: Vector3) -> float:
	return (n.dot(LIGHT) * 0.5 + 0.5) * (TONES - 1)


## Une face, coupée tant que ses couleurs diffèrent et qu'elle est grande.
static func _face(a: Vector3, b: Vector3, c: Vector3, ta: float, tb: float, tc: float, ca: Color, cb: Color, cc: Color, work: Work) -> void:
	if (ca.is_equal_approx(cb) and ca.is_equal_approx(cc)) or maxf(maxf(Vector2(a.x - b.x, a.y - b.y).length(),
			Vector2(b.x - c.x, b.y - c.y).length()), Vector2(c.x - a.x, c.y - a.y).length()) < work.fine:
		work.add(a, b, c, ta, tb, tc, work.palette_of(ca.lerp(cb, 0.5).lerp(cc, 1.0 / 3.0)))
		return
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ac := (a + c) * 0.5
	var tab := (ta + tb) * 0.5
	var tbc := (tb + tc) * 0.5
	var tac := (ta + tc) * 0.5
	var cab := ca.lerp(cb, 0.5)
	var cbc := cb.lerp(cc, 0.5)
	var cac := ca.lerp(cc, 0.5)
	_face(a, ab, ac, ta, tab, tac, ca, cab, cac, work)
	_face(ab, b, bc, tab, tb, tbc, cab, cb, cbc, work)
	_face(ac, bc, c, tac, tbc, tc, cac, cbc, cc, work)
	_face(ab, bc, ac, tab, tbc, tac, cab, cbc, cac, work)


## Peint les triangles, chacun devant ou derrière les autres point par point :
## les pixels (RGBA) d'une image de côté `side`.
static func _paint(work: Work, side: int) -> PackedByteArray:
	var depth := PackedFloat32Array()
	depth.resize(side * side)
	depth.fill(-INF)
	var pixels := PackedInt32Array()
	pixels.resize(side * side)
	pixels.fill(Color(ItemIcons.OUTLINE_COLOR, 0.0).to_abgr32())
	for n in work.palettes.size():
		var a := work.points[n * 3]
		var b := work.points[n * 3 + 1]
		var c := work.points[n * 3 + 2]
		var area := (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
		if absf(area) < 0.001:
			continue
		var palette := work.palettes[n]
		var ta := work.tones[n * 3]
		var tb := work.tones[n * 3 + 1] - ta
		var tc := work.tones[n * 3 + 2] - ta
		var zx := ((b.z - a.z) * (c.y - a.y) - (c.z - a.z) * (b.y - a.y)) / area
		var zy := ((c.z - a.z) * (b.x - a.x) - (b.z - a.z) * (c.x - a.x)) / area
		var tx := (tb * (c.y - a.y) - tc * (b.y - a.y)) / area
		var ty := (tc * (b.x - a.x) - tb * (c.x - a.x)) / area
		var corners := [a, b, c]
		for y in range(maxi(ceili(minf(a.y, minf(b.y, c.y)) - 0.5), 0), mini(ceili(maxf(a.y, maxf(b.y, c.y)) - 0.5), side)):
			var at := y + 0.5
			var x0 := INF
			var x1 := -INF
			var p := c
			for q: Vector3 in corners:
				if (p.y <= at) != (q.y <= at):
					var x := p.x + (at - p.y) / (q.y - p.y) * (q.x - p.x)
					x0 = minf(x0, x)
					x1 = maxf(x1, x)
				p = q
			var from := maxi(ceili(x0 - 0.5), 0)
			var to := mini(ceili(x1 - 0.5), side)
			var z := a.z + zx * (from + 0.5 - a.x) + zy * (at - a.y)
			var t := ta + tx * (from + 0.5 - a.x) + ty * (at - a.y)
			for i in range(y * side + from, y * side + to):
				if z > depth[i]:
					depth[i] = z
					pixels[i] = palette[int(t)]
				z += zx
				t += tx
	return pixels.to_byte_array()
