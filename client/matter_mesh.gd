class_name MatterMesh
extends RefCounted
## La matière d'un bloc, quand il n'est pas posé : une motte herbue, une bûche,
## des planches empilées, un tas de sable… La même forme dans la main (la
## sienne, celle des autres joueurs) et dans l'interface (barre, sac, recettes :
## BlockIcons en fait l'image), reconnaissable sans sa couleur.
##
## La forme est un réglage du bloc (Blocks.DEFS, « form »), jamais un « si c'est
## tel bloc » ; ses couleurs sont celles du bloc. Sans réglage (bloc inconnu,
## réservé, d'un pack) : Blocks.FORM_BLOCK, un bloc tout simple avec son cadre,
## son signe et son motif. Une forme nouvelle : une fonction ici, dans FORMS.
##
## Construite par du code dans un cube de côté 1 centré en 0, posée vers le bas,
## regardée de +Z et d'un peu au-dessus. Affichage seul.

const EARTH_STONE := Color("b9ab93") # petits cailloux d'une motte
const STEEL := Color("8c8f94")
const PALE_WOOD := Color("e2c18d")
const WICK := Color("fff1c4")
## Le linge d'une couchette, les bandes tissées d'une couverture ou d'une voile.
const LINEN := Color("f3e7cf")
const STRIPE := Color("ecc98f")
## Épaisseur d'un signe ou d'un motif posé sur une face, et part de la face
## qu'ils couvrent.
const RELIEF := 0.012
const FACE := 0.86

static var _meshes := {}


## Maillage du bloc `id`, partagé, à ne pas modifier : couleurs des sommets ; ce
## qui luit (flamme, lueur) est une surface à part.
static func mesh(id: int) -> ArrayMesh:
	if not _meshes.has(id):
		_meshes[id] = sculpt(id).mesh(PasseurMesh.material(), PasseurMesh.glow_material())
	return _meshes[id]


## Les pièces du bloc `id` ; `turned` faux : bien de face, pour le poser dans le monde
## (Blocks.is_carved), l'icône et la main le montrent de trois quarts. Pure :
## utilisable depuis un thread.
static func sculpt(id: int, turned := true) -> Sculpt:
	var s := Sculpt.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + id
	var def := Blocks.get_def(id)
	var color := Color(def["color"], 1.0)
	match Blocks.form_of(id):
		Blocks.FORM_ROCK: _rock(s, rng, color)
		Blocks.FORM_CLOD: _clod(s, rng, color)
		Blocks.FORM_TURF: _turf(s, rng, color, def["top_color"])
		Blocks.FORM_HEAP: _heap(s, rng, color)
		Blocks.FORM_DROP: _drop(s, color)
		Blocks.FORM_PLANKS: _planks(s, color)
		Blocks.FORM_TOTEM: _totem(s, color, not turned)
		Blocks.FORM_LOG: _log(s, color, def["top_color"])
		Blocks.FORM_LEAVES: _leaves(s, color)
		Blocks.FORM_LOAF: _loaf(s, color)
		Blocks.FORM_PUDDLE: _puddle(s, color, def["top_color"])
		Blocks.FORM_MOSS: _moss(s, rng, color, def["top_color"])
		Blocks.FORM_ORE: _ore(s, rng, color, def["speckle"])
		Blocks.FORM_BALLS: _balls(s, rng, color)
		Blocks.FORM_BENCH: _bench(s, color, def["top_color"], def["frame"], 0.46 if turned else 0.0)
		Blocks.FORM_PANE: _pane(s, color)
		Blocks.FORM_BRICKS: _bricks(s, color)
		Blocks.FORM_ASHLAR: _ashlar(s, color, def["frame"])
		Blocks.FORM_LANTERN: _lantern(s, color, def["frame"])
		Blocks.FORM_FIRE: _fire(s, rng, color, def["top_color"])
		Blocks.FORM_CUSHION: _cushion(s, color, def["frame"], def["inlay"]["colors"])
		Blocks.FORM_ROLL: _roll(s, color, def["inlay"]["colors"])
		Blocks.FORM_TILE: _tile(s, def["inlay"]["colors"])
		Blocks.FORM_SAIL: _sail(s, color, def["inlay"]["colors"][2])
		Blocks.FORM_BUNK: _bunk(s, color, def["top_color"], def["frame"])
		_: _block(s, def)
	return s


# --- Terre, pierre, sable --------------------------------------------------------------

## Un rocher à facettes et l'éclat tombé à côté.
static func _rock(s: Sculpt, rng: RandomNumberGenerator, c: Color) -> void:
	var low := c.darkened(0.3)
	s.piece()
	s.ball(Vector3(-0.07, 0.02, -0.05), Vector3(0.40, 0.40, 0.34), c, low, 1, 0.13, 0.85, rng)
	s.piece()
	s.ball(Vector3(0.32, -0.25, 0.22), Vector3(0.17, 0.14, 0.15), c.lightened(0.08), low, 0, 0.12, 1.0, rng)


## Une motte de terre : trois bosses molles, des miettes, deux cailloux.
static func _clod(s: Sculpt, rng: RandomNumberGenerator, c: Color) -> void:
	var low := c.darkened(0.35)
	s.piece()
	s.ball(Vector3(-0.10, -0.10, -0.04), Vector3(0.36, 0.26, 0.30), c, low, 1, 0.14, 0.25, rng)
	s.ball(Vector3(0.16, -0.17, 0.02), Vector3(0.27, 0.19, 0.24), c.lightened(0.05), low, 1, 0.14, 0.25, rng)
	s.ball(Vector3(-0.02, 0.10, -0.06), Vector3(0.22, 0.18, 0.20), c.lightened(0.08), low, 1, 0.12, 0.25, rng)
	for p: Array in [[Vector3(-0.41, -0.31, 0.20), 0.07], [Vector3(0.42, -0.31, 0.20), 0.08], [Vector3(0.10, -0.32, 0.36), 0.07]]:
		s.piece()
		s.ball(p[0], Vector3(p[1], p[1] * 0.85, p[1]), c.lightened(0.04), low, 0, 0.1, 0.4, rng)
	for p: Array in [[Vector3(-0.22, -0.08, 0.25), 0.055], [Vector3(0.17, -0.06, 0.24), 0.045], [Vector3(0.05, 0.16, 0.13), 0.04]]:
		s.piece()
		s.ball(p[0], Vector3(p[1], p[1] * 0.8, p[1]), EARTH_STONE, EARTH_STONE.darkened(0.25), 0, 0.08, 0.6, rng)


## Une motte herbue : la terre dessous, l'herbe qui déborde, ses brins dressés.
static func _turf(s: Sculpt, rng: RandomNumberGenerator, earth: Color, grass: Color) -> void:
	var y := Vector3.UP
	s.piece()
	s.tube([y * -0.39, y * -0.37, y * -0.27, y * -0.12, y * 0.0], [Vector2(0.02, 0.02), Vector2(0.29, 0.23), Vector2(0.41, 0.33), Vector2(0.43, 0.35), Vector2(0.38, 0.30)],
		[earth.darkened(0.4), earth.darkened(0.3), earth.darkened(0.1), earth.lightened(0.06), earth], 11, Vector3.RIGHT, false, false,
		func(i: int, a: float) -> float: return 1.0 + 0.07 * sin(a * 4.0 + i * 1.7))
	for q: Array in [[Vector3(-0.20, -0.21, 0.30), 0.045], [Vector3(0.13, -0.25, 0.32), 0.035]]:
		s.piece()
		s.ball(q[0], Vector3.ONE * float(q[1]), EARTH_STONE, EARTH_STONE.darkened(0.25), 0, 0.08, 0.6, rng)
	s.piece()
	s.tube([y * -0.13, y * -0.03, y * 0.05, y * 0.10], [Vector2(0.45, 0.365), Vector2(0.475, 0.39), Vector2(0.37, 0.30), Vector2(0.02, 0.02)],
		[grass.darkened(0.2), grass.lightened(0.05), grass.lightened(0.12), grass.lightened(0.15)], 14, Vector3.RIGHT, false, false,
		func(i: int, a: float) -> float: return 1.0 + (0.07 if i == 0 else 0.03) * sin(a * 7.0))
	for i in 13:
		s.piece()
		var a := TAU * i * 0.382
		var r := 0.33 * sqrt((i + 0.5) / 13.0)
		var root := Vector3(cos(a) * r, 0.05, sin(a) * r * 0.8)
		var lean := Vector3(cos(a) * 0.22, rng.randf_range(0.26, 0.42), sin(a) * 0.14)
		s.blade(root, root + lean, Vector3(0.9, 0.0, 0.4 * (1.0 if i % 2 == 0 else -1.0)), 0.058, 0.3, 0.014,
			grass.lightened(0.05), grass.lightened(0.38))


## Un tas de sable : une pente douce ridée, la pointe un peu de côté, des grains.
static func _heap(s: Sculpt, rng: RandomNumberGenerator, c: Color) -> void:
	var y := Vector3.UP
	s.piece()
	s.tube([y * -0.35, y * -0.345, y * -0.31, Vector3(0.01, -0.14, 0.0), Vector3(0.03, 0.05, 0.0), Vector3(0.05, 0.20, 0.0), Vector3(0.06, 0.28, 0.0)],
		[Vector2(0.02, 0.02), Vector2(0.49, 0.42), Vector2(0.48, 0.41), Vector2(0.33, 0.28), Vector2(0.19, 0.16), Vector2(0.09, 0.08), Vector2(0.02, 0.02)],
		[c.darkened(0.3), c.darkened(0.12), c.darkened(0.06), c, c.lightened(0.05), c.lightened(0.12), c.lightened(0.16)], 14, Vector3.RIGHT, false, true,
		func(i: int, a: float) -> float: return 1.0 + 0.035 * sin(a * 5.0 + i * 1.3))
	for p: Vector3 in [Vector3(-0.38, -0.33, 0.30), Vector3(-0.24, -0.34, 0.40), Vector3(0.30, -0.33, 0.37), Vector3(0.48, -0.33, 0.14)]:
		s.piece()
		s.ball(p, Vector3.ONE * rng.randf_range(0.026, 0.036), c.lightened(0.05), c.darkened(0.25), 0)


## Une goutte.
static func _drop(s: Sculpt, c: Color) -> void:
	var y := Vector3.UP
	s.piece()
	s.tube([y * -0.42, y * -0.32, y * -0.12, y * 0.08, y * 0.30, y * 0.48], [0.12, 0.27, 0.34, 0.25, 0.09, 0.01],
		[c.darkened(0.2), c.darkened(0.1), c, c, c.lightened(0.15), c.lightened(0.3)], 14, Vector3.RIGHT, true)
	s.piece()
	s.ball(Vector3(-0.13, -0.02, 0.27), Vector3(0.045, 0.08, 0.03), Color.WHITE, Color.WHITE, 1)


## Un pain d'argile coupé au fil : le bloc lisse et deux tranches qui s'en vont.
static func _loaf(s: Sculpt, c: Color) -> void:
	var at := Sculpt.place(Vector3(0.0, -0.06, 0.0), 0.62)
	s.piece()
	s.block(Transform3D(at.basis, at * Vector3(0.19, 0.0, 0.0)), Vector3(0.54, 0.52, 0.52), 0.13, c.lightened(0.10), c, c.darkened(0.25))
	for t: Array in [[Vector3(-0.17, -0.005, 0.0), 0.05, 0.0], [Vector3(-0.38, -0.03, 0.0), 0.32, 0.07]]:
		s.piece()
		s.block(Transform3D(at.basis * Basis(Vector3.BACK, t[1]), at * (t[0] as Vector3)), Vector3(0.10, 0.50, 0.50), 0.045, c.lightened(0.12 + t[2]),
			c.lightened(0.06 + t[2]), c.darkened(0.2))


## Une flaque de boue épaisse : plate, à lobes, des ronds et des bulles.
static func _puddle(s: Sculpt, c: Color, top: Color) -> void:
	var y := Vector3.UP
	s.piece()
	s.tube([y * -0.20, y * -0.14, y * -0.09, y * -0.085], [Vector2(0.47, 0.42), Vector2(0.48, 0.43), Vector2(0.42, 0.37), Vector2(0.02, 0.02)],
		[c.darkened(0.3), c, top, top.lightened(0.12)], 20, Vector3.RIGHT, false, false,
		func(i: int, a: float) -> float: return 1.0 if i == 3 else 0.90 + 0.11 * sin(a * 5.0 + 0.6) + 0.05 * sin(a * 3.0))
	for b: Array in [[Vector3(-0.15, -0.08, 0.05), 0.12], [Vector3(0.17, -0.08, 0.14), 0.085], [Vector3(0.10, -0.08, -0.17), 0.06]]:
		var r: float = b[1]
		s.piece(false)
		s.disc(b[0], y, Vector3.RIGHT, r * 1.75, [[1.0, top.lightened(0.28)], [0.84, top.darkened(0.12)]], 12)
		s.piece()
		s.ball(b[0], Vector3(r, r * 0.85, r), top.lightened(0.20), c, 1)
		s.piece(false)
		s.ball(b[0] + Vector3(-0.35, 0.62, 0.55) * r, Vector3(0.24, 0.17, 0.12) * r, top.lightened(0.75), top.lightened(0.75), 0)


## Un coussin de mousse sur sa pierre plate, ses perles qui luisent.
static func _moss(s: Sculpt, rng: RandomNumberGenerator, c: Color, glow: Color) -> void:
	var stone := Color("7d8076")
	s.piece()
	s.ball(Vector3(0.0, -0.27, 0.0), Vector3(0.44, 0.13, 0.36), stone, stone.darkened(0.3), 1, 0.08, 0.7, rng)
	s.piece()
	for b: Array in [[Vector3(-0.17, -0.09, 0.02), 0.22], [Vector3(0.13, -0.06, -0.05), 0.25], [Vector3(0.05, -0.12, 0.18), 0.17]]:
		var r: float = b[1]
		s.ball(b[0], Vector3(r, r * 0.78, r), c.lightened(0.12), c.darkened(0.25), 1, 0.05, 0.0, rng)
	var bead := Color(glow.lightened(0.25), Sculpt.GLOW)
	for p: Array in [[Vector3(-0.22, 0.05, 0.05), Vector3(-0.30, 0.30, 0.08)], [Vector3(-0.05, 0.04, 0.0), Vector3(-0.07, 0.42, 0.0)],
			[Vector3(0.14, 0.10, -0.04), Vector3(0.17, 0.36, 0.0)], [Vector3(0.24, 0.05, 0.0), Vector3(0.36, 0.23, 0.05)]]:
		s.piece()
		s.tube([p[0], p[1]], [0.014, 0.010], [c, c.lightened(0.2)], 4, Vector3.RIGHT, false, false)
		s.ball(p[1], Vector3.ONE * 0.062, bead, bead, 0)


## Des éclats anguleux du minerai, sur un peu de leur roche.
static func _ore(s: Sculpt, rng: RandomNumberGenerator, rock: Color, ore: Color) -> void:
	s.piece()
	s.ball(Vector3(0.0, -0.24, -0.02), Vector3(0.46, 0.15, 0.38), rock, rock.darkened(0.3), 1, 0.12, 0.9, rng)
	var lit := ore.lerp(WS.ORE_STONE_HIGHLIGHT, 0.45)
	for p: Array in [[Vector3(-0.19, -0.03, 0.05), Vector3(0.22, 0.21, 0.19)], [Vector3(0.20, -0.05, 0.02), Vector3(0.20, 0.17, 0.19)],
			[Vector3(0.02, 0.19, -0.04), Vector3(0.18, 0.17, 0.17)], [Vector3(0.05, -0.14, 0.30), Vector3(0.13, 0.12, 0.11)]]:
		s.piece()
		s.ball(p[0], p[1], lit, ore, 0, 0.16, 1.0, rng)


## Trois boules de neige.
static func _balls(s: Sculpt, rng: RandomNumberGenerator, c: Color) -> void:
	var low := c.lerp(Color("9db2cc"), 0.75)
	for p: Array in [[Vector3(-0.21, -0.16, 0.0), 0.25], [Vector3(0.23, -0.18, 0.05), 0.23], [Vector3(0.0, 0.18, -0.02), 0.21]]:
		s.piece()
		s.ball(p[0], Vector3.ONE * float(p[1]), c, low, 1, 0.03, 0.0, rng)


# --- Bois, feuilles ----------------------------------------------------------------------

## Trois planches empilées, celle du dessus en travers.
static func _planks(s: Sculpt, c: Color) -> void:
	var boards := [[Vector3(-0.02, -0.19, -0.15), 0.34, 0.0], [Vector3(0.05, -0.19, 0.16), 0.34, 0.05], [Vector3(0.0, -0.075, 0.0), -0.38, 0.09]]
	for b: Array in boards:
		var at := Sculpt.place(b[0], b[1])
		var t := c.lightened(b[2])
		s.piece()
		s.block(at, Vector3(0.92, 0.12, 0.27), 0.022, t.lightened(0.12), t, t.darkened(0.3))
		s.piece(false)
		for e: float in [-1.0, 1.0]: # le bout, scié : plus clair
			var x := at.basis.x * e
			var o := at * Vector3(e * 0.461, 0.0, 0.0)
			var u := at.basis.z * 0.10
			var v := at.basis.y * 0.032
			s.quad(o - u - v, o + u - v, o + u + v, o - u + v, x, PALE_WOOD)
	# Deux chevilles, une rainure : du bois travaillé.
	var top := Sculpt.place(boards[2][0], boards[2][1])
	for x: float in [-0.36, 0.36]:
		s.piece()
		s.ball(top * Vector3(x, 0.062, 0.0), Vector3(0.028, 0.012, 0.028), c.darkened(0.45), c.darkened(0.45), 0)


## Une bûche couchée : l'écorce à sillons, le bout scié et ses cernes, un moignon
## de branche.
static func _log(s: Sculpt, bark: Color, heart: Color) -> void:
	var dir := Vector3(0.80, 0.0, -0.60)
	var a := dir * -0.40 + Vector3(0.0, -0.08, 0.05)
	var b := dir * 0.46 + Vector3(0.0, -0.08, 0.05)
	var across := dir.cross(Vector3.UP).normalized()
	var r := 0.245
	s.piece()
	s.tube([a, a.lerp(b, 0.33), a.lerp(b, 0.66), b], [r, r * 0.98, r * 0.95, r * 0.96],
		[bark.lightened(0.06), bark.darkened(0.05), bark.lightened(0.04), bark.darkened(0.12)], 12, across, false, false,
		func(_i: int, t: float) -> float: return 1.0 + 0.035 * cos(t * 6.0))
	var ring := heart.darkened(0.28)
	s.disc(a, -dir, across, r, [[1.02, bark.darkened(0.25)], [0.88, heart.lightened(0.22)], [0.62, ring], [0.52, heart.lightened(0.16)],
		[0.26, ring], [0.15, heart.lightened(0.05)]], 12)
	s.disc(b, dir, across, r, [[1.0, bark.darkened(0.25)], [0.88, heart]], 12)
	s.piece()
	var root := a.lerp(b, 0.62) + Vector3(0.0, 0.18, 0.02)
	var tip := root + Vector3(0.05, 0.20, 0.03)
	s.tube([root, tip], [0.075, 0.06], [bark, bark.lightened(0.05)], 7, Vector3.RIGHT, false, false)
	s.disc(tip, (tip - root).normalized(), Vector3.RIGHT, 0.06, [[1.0, heart.lightened(0.2)], [0.45, ring]], 7)


## Un rameau : la tige et ses feuilles, deux par deux.
static func _leaves(s: Sculpt, c: Color) -> void:
	var twig := Color("7a5a38")
	var low := Vector3(-0.10, -0.46, 0.02)
	var high := Vector3(0.06, 0.24, 0.0)
	s.piece()
	s.tube([low, Vector3(0.0, -0.12, 0.03), high], [0.026, 0.02, 0.012], [twig.darkened(0.1), twig, twig.lightened(0.1)], 5, Vector3.RIGHT, true)
	var leaf := func(root: Vector3, to: Vector3, width: float, light: float) -> void:
		s.piece()
		s.blade(root, root + to, Vector3(to.y, -to.x, 0.35 * signf(to.x)), width, 0.42, 0.035, c.lightened(light), c.lightened(light + 0.2))
	leaf.call(Vector3(0.02, 0.10, -0.03), Vector3(0.08, 0.40, -0.05), 0.15, 0.22)
	for i in 3:
		var t := 0.24 + 0.27 * i
		var root := low.lerp(high, t) + Vector3(0.02, 0.0, 0.03)
		var k := 1.0 - 0.14 * i
		leaf.call(root, Vector3(-0.36 * k, 0.20, 0.06), 0.145 * k, 0.10 + 0.07 * i)
		leaf.call(root + Vector3(0.0, 0.07, 0.0), Vector3(0.38 * k, 0.16, 0.08), 0.145 * k, 0.08 + 0.06 * i)


# --- Ouvrages --------------------------------------------------------------------------

## Trois briques, deux dessous, une dessus, leur mortier entre elles.
static func _bricks(s: Sculpt, c: Color) -> void:
	var yaw := 0.42
	var basis := Basis(Vector3.UP, yaw)
	var mortar := Color("d8ccba")
	var size := Vector3(0.45, 0.25, 0.44)
	for x: float in [-0.235, 0.235]:
		s.piece()
		s.block(Transform3D(basis, basis * Vector3(x, -0.21, 0.0)), size, 0.035, c.lightened(0.10), c.darkened(0.04 if x < 0.0 else 0.0), c.darkened(0.3))
	s.piece()
	s.block(Transform3D(basis, basis * Vector3(0.0, -0.065, 0.0)), Vector3(0.88, 0.05, 0.40), 0.012, mortar.lightened(0.1), mortar, mortar)
	s.piece()
	s.block(Transform3D(basis, basis * Vector3(0.03, 0.085, 0.0)), size, 0.035, c.lightened(0.16), c.lightened(0.05), c.darkened(0.3))


## Une pierre taillée : un bloc net, un panneau en relief sur chaque face.
static func _ashlar(s: Sculpt, c: Color, edge: Color) -> void:
	var at := Sculpt.place(Vector3(0.0, -0.02, 0.0), 0.62)
	var h := Vector3(0.31, 0.29, 0.31)
	s.piece()
	s.block(at, h * 2.0, 0.03, edge.lightened(0.12), edge, edge.darkened(0.3))
	for n: Vector3 in [Vector3.UP, Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
		var u := Vector3(n.z, n.x, n.y).abs()
		var w := Vector3(n.y, n.z, n.x).abs()
		var out := n.abs() * 0.05 + (u + w) * 0.42
		s.piece()
		s.block(Transform3D(at.basis, at * (n * (h * n).length())), out, 0.024, c.lightened(0.12), c, c.darkened(0.15))


## Une fenêtre : le cadre de bois et sa croisée, la vitre et ses reflets.
static func _pane(s: Sculpt, glass: Color) -> void:
	var at := Sculpt.place(Vector3(0.0, 0.02, 0.0), 0.36)
	var wood := Color("a9794a")
	var tint := glass.lerp(Color("9fcfdb"), 0.55)
	s.piece()
	s.block(at, Vector3(0.72, 0.76, 0.04), 0.004, tint, tint, tint)
	s.piece(false)
	for x: float in [-0.17, 0.19]: # reflets en biais, dans deux carreaux
		var o := at * Vector3(x, 0.17 if x < 0.0 else -0.19, 0.021)
		for k: Array in [[-0.05, 0.035], [0.055, 0.014]]:
			var along := at.basis * Vector3(0.09, 0.11, 0.0)
			var wide := at.basis * Vector3(float(k[1]), 0.0, 0.0)
			var m := o + at.basis * Vector3(float(k[0]), 0.0, 0.002)
			s.quad(m - along - wide, m - along + wide, m + along + wide, m + along - wide, at.basis.z, Color("f7fdff"))
	s.piece()
	for x: float in [-0.39, 0.0, 0.39]:
		s.block(Transform3D(at.basis, at * Vector3(x, 0.0, 0.0)), Vector3(0.10 if x != 0.0 else 0.055, 0.90 if x != 0.0 else 0.76, 0.12 if x != 0.0 else 0.08), 0.02,
			wood.lightened(0.15), wood, wood.darkened(0.25))
	for y: float in [-0.40, 0.0, 0.40]:
		s.block(Transform3D(at.basis, at * Vector3(0.0, y, 0.0)), Vector3(0.72, 0.10 if y != 0.0 else 0.055, 0.11 if y != 0.0 else 0.075), 0.02,
			wood.lightened(0.15), wood, wood.darkened(0.25))


## Une table d'artisan : plateau, quatre pieds, une entretoise, un maillet.
static func _bench(s: Sculpt, c: Color, top: Color, dark: Color, yaw: float) -> void:
	var at := Sculpt.place(Vector3(0.0, -0.06, 0.0), yaw)
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.19, 0.19]:
			s.piece()
			s.block(Transform3D(at.basis, at * Vector3(x, -0.16, z)), Vector3(0.10, 0.44, 0.10), 0.018, c, c, c.darkened(0.3))
	s.piece()
	s.block(Transform3D(at.basis, at * Vector3(0.0, -0.24, 0.19)), Vector3(0.58, 0.07, 0.05), 0.012, c, dark.lightened(0.15), dark)
	s.piece()
	s.block(Transform3D(at.basis, at * Vector3(0.0, 0.10, 0.0)), Vector3(0.90, 0.13, 0.60), 0.03, top.lightened(0.18), c.lightened(0.06), c.darkened(0.3))
	var m := Transform3D(at.basis * Basis(Vector3.UP, 0.75), at * Vector3(0.02, 0.21, 0.02))
	s.piece()
	s.tube([m * Vector3(-0.28, 0.0, 0.0), m * Vector3(0.16, 0.0, 0.0)], [0.026, 0.022], [PALE_WOOD, PALE_WOOD], 6, Vector3.UP, true, false)
	s.piece()
	s.block(Transform3D(m.basis, m * Vector3(0.19, 0.02, 0.0)), Vector3(0.13, 0.13, 0.27), 0.025, STEEL.lightened(0.2), STEEL, STEEL.darkened(0.3))


## Une lanterne : socle, flamme derrière ses montants, chapeau et anneau.
static func _lantern(s: Sculpt, c: Color, metal: Color) -> void:
	var y := Vector3.UP
	var light := Color(c.lightened(0.15), Sculpt.GLOW)
	s.piece()
	s.tube([y * -0.46, y * -0.36, y * -0.34], [0.27, 0.27, 0.22], [metal.darkened(0.2), metal, metal.lightened(0.2)], 6, Vector3.RIGHT, false, true)
	s.piece()
	s.tube([y * -0.34, y * -0.10, y * 0.14], [0.17, 0.205, 0.17], [light, light, light], 6, Vector3.RIGHT, false, false)
	s.piece()
	s.tube([y * -0.28, y * -0.16, y * 0.02], [0.05, 0.075, 0.01], [Color(WICK, Sculpt.GLOW), Color(WICK, Sculpt.GLOW), Color(WICK, Sculpt.GLOW)], 5)
	s.piece()
	for k in 6:
		var a := TAU * k / 6.0
		var out := Vector3(cos(a), 0.0, sin(a))
		s.tube([out * 0.20 + y * -0.35, out * 0.232 + y * -0.10, out * 0.20 + y * 0.15], [0.020, 0.020, 0.020], [metal, metal, metal], 4, y.cross(out), false, false)
	s.piece()
	s.tube([y * 0.12, y * 0.17, y * 0.30, y * 0.33], [0.29, 0.28, 0.09, 0.07], [metal.darkened(0.2), metal.lightened(0.15), metal.lightened(0.25), metal], 6)
	s.piece()
	var ring: Array = []
	for k in 9:
		var a := PI * (-0.08 + 1.16 * k / 8.0)
		ring.append(Vector3(cos(a) * 0.105, 0.385 + sin(a) * 0.105, 0.0))
	s.tube(ring, [0.022, 0.022, 0.022, 0.022, 0.022, 0.022, 0.022, 0.022, 0.022], [metal, metal, metal, metal, metal, metal, metal, metal, metal], 5, Vector3.BACK, false, false)


## Un feu : ses pierres en rond, deux bûches croisées, trois flammes.
static func _fire(s: Sculpt, rng: RandomNumberGenerator, wood: Color, flame: Color) -> void:
	var stone := Color("9a958c")
	for k in 7:
		var a := TAU * (k + 0.5) / 7.0
		s.piece()
		s.ball(Vector3(cos(a) * 0.39, -0.37, sin(a) * 0.32), Vector3(0.115, 0.09, 0.10), stone.lightened(rng.randf_range(-0.05, 0.1)), stone.darkened(0.35), 0, 0.1, 0.7, rng)
	for k: float in [-1.0, 1.0]:
		var dir := Vector3(0.86 * k, 0.16, 0.42).normalized()
		s.piece()
		s.tube([dir * -0.36 + Vector3(0.0, -0.27, 0.0), dir * 0.36 + Vector3(0.0, -0.27, 0.0)], [0.07, 0.06], [wood, wood.lightened(0.08)], 7, Vector3.UP, false, false)
		s.disc(dir * 0.36 + Vector3(0.0, -0.27, 0.0), dir, Vector3.UP, 0.06, [[1.0, PALE_WOOD]], 7)
		s.disc(dir * -0.36 + Vector3(0.0, -0.27, 0.0), -dir, Vector3.UP, 0.07, [[1.0, PALE_WOOD]], 7)
	var outer := Color(flame, Sculpt.GLOW)
	var tip := Color(flame.lerp(Color("e0522a"), 0.55), Sculpt.GLOW)
	for f: Array in [[Vector3(-0.15, -0.20, -0.02), Vector3(-0.21, 0.17, 0.0), 0.115], [Vector3(0.15, -0.20, -0.02), Vector3(0.23, 0.09, 0.0), 0.105],
			[Vector3(0.0, -0.21, 0.02), Vector3(0.03, 0.47, 0.0), 0.175]]:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var r: float = f[2]
		s.piece()
		s.tube([a, a.lerp(b, 0.22), a.lerp(b, 0.5) + Vector3(r * 0.35, 0.0, 0.0), a.lerp(b, 0.78) - Vector3(r * 0.15, 0.0, 0.0), b], [r * 0.7, r, r * 0.74, r * 0.34, 0.004],
			[outer, outer, outer, tip, tip], 7, Vector3.RIGHT, true)
	var hot := Color(WICK, Sculpt.GLOW)
	s.piece()
	s.tube([Vector3(0.0, -0.20, 0.16), Vector3(0.0, -0.08, 0.18), Vector3(0.03, 0.16, 0.12)], [0.06, 0.085, 0.004], [hot, hot, hot], 6, Vector3.RIGHT, true)


## Un coussin rebondi, penché vers nous : son bouton, ses plis, ses coins.
static func _cushion(s: Sculpt, c: Color, hem: Color, stitch: Array) -> void:
	const N := 6
	var at := Sculpt.place(Vector3(0.0, 0.0, 0.0), 0.0, 0.72, 0.12)
	var button: Color = stitch[2]
	s.piece()
	for f: float in [1.0, -1.0]:
		var grid: Array = []
		for i in N + 1:
			for k in N + 1:
				var u := Vector2(i, k) / N * 2.0 - Vector2.ONE
				var puff := sqrt(maxf((1.0 - u.x * u.x) * (1.0 - u.y * u.y), 0.0))
				var dip := 0.6 * exp(-u.length_squared() * 7.0) if f > 0.0 else 0.0
				var pinch := 0.44 + 0.045 * (absf(u.x * u.y) - (1.0 - absf(u.x * u.y)) * 0.6)
				grid.append(at * Vector3(u.x * pinch, f * 0.22 * puff * (1.0 - dip), u.y * pinch))
		for i in N:
			for k in N:
				var q := [i * (N + 1) + k, (i + 1) * (N + 1) + k, (i + 1) * (N + 1) + k + 1, i * (N + 1) + k + 1]
				var n := func(j: int) -> Vector3:
					var x := j / (N + 1)
					var z := j % (N + 1)
					var gx: Vector3 = grid[mini(x + 1, N) * (N + 1) + z] - grid[maxi(x - 1, 0) * (N + 1) + z]
					var gz: Vector3 = grid[x * (N + 1) + mini(z + 1, N)] - grid[x * (N + 1) + maxi(z - 1, 0)]
					var m := gz.cross(gx).normalized()
					return m if m.dot(at.basis.y * f) > 0.0 else -m
				var t := func(j: int) -> Color:
					var x := j / (N + 1)
					var z := j % (N + 1)
					return hem if x in [0, N] or z in [0, N] else (c.lightened(0.05) if f > 0.0 else c.darkened(0.15))
				s.tri(grid[q[0]], grid[q[1]], grid[q[2]], n.call(q[0]), n.call(q[1]), n.call(q[2]), t.call(q[0]), t.call(q[1]), t.call(q[2]))
				s.tri(grid[q[0]], grid[q[2]], grid[q[3]], n.call(q[0]), n.call(q[2]), n.call(q[3]), t.call(q[0]), t.call(q[2]), t.call(q[3]))
	s.piece()
	s.ball(at * Vector3(0.0, 0.10, 0.0), Vector3(0.055, 0.055, 0.04), button, button.darkened(0.2), 0)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			s.piece()
			s.ball(at * Vector3(x * 0.49, 0.0, z * 0.49), Vector3.ONE * 0.05, hem, hem.darkened(0.25), 0)


## Un rouleau d'étoffe : sa spirale au bout, le pan qui se déroule, un lien.
static func _roll(s: Sculpt, c: Color, thread: Array) -> void:
	var dir := Vector3(0.90, 0.0, -0.44)
	var across := dir.cross(Vector3.UP).normalized()
	var a := dir * -0.49 + Vector3(0.0, 0.02, -0.08)
	var b := dir * 0.39 + Vector3(0.0, 0.02, -0.08)
	var r := 0.235
	var dark: Color = (thread[0] as Color).darkened(0.35)
	var light: Color = thread[1]
	s.piece()
	s.tube([a, a.lerp(b, 0.5), b], [r, r * 1.02, r], [c, c.lightened(0.04), c.darkened(0.06)], 14, across, false, false)
	s.disc(a, -dir, across, r, [[1.0, light.lightened(0.1)], [0.80, dark], [0.68, light.lightened(0.1)], [0.47, dark], [0.35, light.lightened(0.1)], [0.15, dark]], 14)
	s.disc(b, dir, across, r, [[1.0, dark]], 14)
	s.piece() # le pan, à plat devant, ourlé
	var flap := Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP).normalized()), a.lerp(b, 0.5) + across * 0.27 + Vector3(0.0, -r + 0.02, 0.0))
	s.block(flap, Vector3(0.88, 0.045, 0.38), 0.018, c.lightened(0.10), c, c.darkened(0.25))
	s.piece(false)
	for k in 6:
		var o := flap * Vector3(-0.36 + 0.144 * k, 0.024, 0.15)
		var u := dir * 0.04
		var v := flap.basis.z * 0.012
		s.quad(o - u - v, o + u - v, o + u + v, o - u + v, Vector3.UP, thread[2])
	s.piece()
	for t: float in [0.30, 0.72]:
		var m := a.lerp(b, t)
		s.tube([m - dir * 0.03, m + dir * 0.03], [r * 1.07, r * 1.07], [dark, dark], 14, across, false, false)


## Un carreau de mosaïque dressé : ses tesselles dans leurs joints.
static func _tile(s: Sculpt, colors: Array) -> void:
	var at := Sculpt.place(Vector3(0.0, 0.0, 0.0), 0.30, 0.95)
	var joint: Color = colors[-1]
	s.piece()
	s.block(at, Vector3(0.90, 0.12, 0.90), 0.02, joint, joint.darkened(0.1), joint.darkened(0.3))
	var pattern: Array = BlockLibrary.INLAY_PATTERNS["tesserae"]
	for p: Array in pattern.slice(1):
		var q: Rect2i = p[1]
		var c: Color = colors[p[0]]
		var o := (Vector2(q.position) + Vector2(q.size) * 0.5) / 30.0 - Vector2(0.5, 0.5)
		s.piece()
		var m := at * Vector3(o.x * 0.86, 0.06 + RELIEF, o.y * 0.86)
		var u := at.basis.x * 0.085
		var v := at.basis.z * 0.085
		s.quad(m - u - v, m + u - v, m + u + v, m - u + v, at.basis.y, c)


## Une voile : le mât sur son pied, la vergue, la toile à bande que le vent gonfle.
static func _sail(s: Sculpt, cloth: Color, band: Color) -> void:
	const COLUMNS := 6
	var at := Sculpt.place(Vector3.ZERO, 0.42)
	var wood := Color("8a6242")
	var spar := func(a: Vector3, b: Vector3, ra: float, rb: float, c: Color) -> void:
		s.piece()
		s.tube([at * a, at * b], [ra, rb], [c, c.lightened(0.08)], 7, at.basis * (Vector3.UP if absf(b.x - a.x) > 0.5 else Vector3.RIGHT), true)
	s.piece()
	s.block(Transform3D(at.basis, at * Vector3(0.0, -0.45, -0.02)), Vector3(0.27, 0.09, 0.27), 0.02, wood.lightened(0.15), wood, wood.darkened(0.3))
	spar.call(Vector3(0.0, -0.42, -0.02), Vector3(0.0, 0.50, -0.02), 0.036, 0.024, wood)
	# Ce qu'est la toile en (u, v) : u de -1 à 1 en travers, v de 0 en haut à 1 en bas.
	var spot := func(u: float, v: float) -> Vector3:
		return at * Vector3(u * (0.43 - 0.03 * sin(PI * v)), lerpf(0.35, -0.31, v) + 0.07 * v * v * (1.0 - u * u), 0.02 + 0.19 * sin(v * 2.3) * (1.0 - 0.75 * u * u))
	var lean := func(u: float, v: float) -> Vector3:
		return ((spot.call(u, v + 0.02) - spot.call(u, v - 0.02)) as Vector3).cross(spot.call(u + 0.02, v) - spot.call(u - 0.02, v)).normalized()
	s.piece()
	for row: Array in [[0.0, 0.26, cloth.lightened(0.10)], [0.26, 0.50, cloth.lightened(0.04)], [0.50, 0.55, STRIPE], [0.55, 0.77, band], [0.77, 0.82, STRIPE], [0.82, 1.0, cloth]]:
		for k in COLUMNS:
			var u0 := k * 2.0 / COLUMNS - 1.0
			var u1 := (k + 1) * 2.0 / COLUMNS - 1.0
			var corners := [Vector2(u0, row[0]), Vector2(u1, row[0]), Vector2(u1, row[1]), Vector2(u0, row[1])]
			for side: float in [1.0, -1.0]: # l'endroit, et l'envers à l'ombre
				var c: Color = row[2] if side > 0.0 else (row[2] as Color).darkened(0.22)
				var n := corners.map(func(q: Vector2) -> Vector3: return lean.call(q.x, q.y) * side)
				var p := range(4).map(func(i: int) -> Vector3: return spot.call(corners[i].x, corners[i].y) + n[i] * 0.007)
				s.tri(p[0], p[1], p[2], n[0], n[1], n[2], c, c, c)
				s.tri(p[0], p[2], p[3], n[0], n[2], n[3], c, c, c)
	spar.call(Vector3(-0.46, 0.36, 0.02), Vector3(0.46, 0.36, 0.02), 0.028, 0.028, wood)
	for x: float in [-1.0, 1.0]: # les écoutes, de la toile au pied
		s.piece(false)
		s.tube([spot.call(x, 1.0), at * Vector3(x * 0.11, -0.42, 0.04)], [0.011, 0.011], [STRIPE.darkened(0.15), STRIPE.darkened(0.15)], 4, at.basis.z, false, false)


## Un lit de planches : ses chevets, le matelas, l'oreiller, la couverture à bandes et
## son drap rabattu.
static func _bunk(s: Sculpt, wood: Color, blanket: Color, dark: Color) -> void:
	var at := Sculpt.place(Vector3(0.0, -0.10, 0.0), 0.50)
	var part := func(o: Vector3, size: Vector3, bevel: float, c: Color) -> void:
		s.piece()
		s.block(Transform3D(at.basis, at * o), size, bevel, c.lightened(0.12), c, c.darkened(0.28))
	for board: Array in [[-0.43, 0.64], [0.43, 0.40]]: # la tête, puis le pied, plus bas
		var x: float = board[0]
		var high: float = board[1]
		for z: float in [-0.25, 0.25]:
			part.call(Vector3(x, high * 0.5 - 0.30, z), Vector3(0.08, high, 0.08), 0.018, dark.lightened(0.12))
		part.call(Vector3(x, high * 0.5 - 0.25, 0.0), Vector3(0.05, high * 0.70, 0.44), 0.014, wood)
	part.call(Vector3(0.0, -0.15, 0.235), Vector3(0.80, 0.10, 0.05), 0.014, wood)
	part.call(Vector3(0.0, -0.06, 0.0), Vector3(0.80, 0.15, 0.45), 0.045, LINEN)
	part.call(Vector3(-0.29, 0.05, 0.0), Vector3(0.18, 0.12, 0.35), 0.055, LINEN.lightened(0.4))
	part.call(Vector3(0.12, -0.045, 0.0), Vector3(0.55, 0.19, 0.51), 0.05, blanket)
	# Les bandes, à plat sur la couverture, d'un bord à l'autre (y, z).
	var over := [Vector2(-0.11, 0.26), Vector2(0.005, 0.26), Vector2(0.054, 0.21), Vector2(0.054, -0.21), Vector2(0.005, -0.26), Vector2(-0.11, -0.26)]
	s.piece(false)
	for x: float in [0.03, 0.17, 0.31]:
		for i in over.size() - 1:
			var a: Vector2 = over[i]
			var b: Vector2 = over[i + 1]
			var spot := func(e: float, p: Vector2) -> Vector3: return at * Vector3(x + e * 0.022, p.x, p.y)
			s.quad(spot.call(-1.0, a), spot.call(1.0, a), spot.call(1.0, b), spot.call(-1.0, b), at.basis * Vector3(0.0, a.y - b.y, b.x - a.x).normalized(), STRIPE)
	part.call(Vector3(-0.15, -0.04, 0.0), Vector3(0.08, 0.20, 0.52), 0.035, LINEN.lightened(0.2))


## Un totem : le poteau et son visage sculpté, deux ailes, une coiffe.
static func _totem(s: Sculpt, c: Color, all_around: bool) -> void:
	var y := Vector3.UP
	var dark := c.darkened(0.45)
	var eye := Color(WICK, Sculpt.GLOW)
	s.piece()
	s.tube([y * -0.48, y * -0.36], [0.27, 0.25], [dark, dark.lightened(0.1)], 8)
	s.piece()
	s.tube([y * -0.36, y * -0.20, y * 0.16, y * 0.22], [0.20, 0.215, 0.215, 0.20], [c.darkened(0.15), c, c.lightened(0.06), c], 8)
	s.piece()
	s.tube([y * 0.24, y * 0.31, y * 0.44], [0.255, 0.255, 0.10], [dark, c.darkened(0.12), c.lightened(0.18)], 8)
	for x: float in [-1.0, 1.0]:
		s.piece()
		s.block(Sculpt.place(Vector3(x * 0.33, 0.05, 0.0), 0.0, 0.0, x * 0.42), Vector3(0.30, 0.15, 0.07), 0.025, c.lightened(0.15), c.darkened(0.08), dark)
	# Posé, un visage de chaque côté : on le reconnaît d'où qu'on arrive. Sur les flancs,
	# le bras est le nez.
	for quarter: int in [0, 2, 1, 3] if all_around else [0]:
		var yaw := PI * 0.5 * quarter
		var side := Basis(y, yaw)
		var front := quarter % 2 == 0
		var turn := func(r: Vector3) -> Vector3: return r if front else Vector3(r.z, r.y, r.x)
		for x: float in [-1.0, 1.0]:
			s.piece()
			s.ball(side * Vector3(x * 0.092, 0.08, 0.20), turn.call(Vector3(0.055, 0.062, 0.03)), eye, eye, 1)
			s.piece()
			s.ball(side * Vector3(x * 0.088, 0.075, 0.232), turn.call(Vector3(0.026, 0.032, 0.014)), dark.darkened(0.4), dark.darkened(0.4), 0)
		if front:
			s.piece()
			s.block(Sculpt.place(side * Vector3(0.0, -0.06, 0.225), yaw, 0.35), Vector3(0.075, 0.13, 0.08), 0.02, c.lightened(0.2), c.darkened(0.12), dark)
		s.piece()
		s.block(Sculpt.place(side * Vector3(0.0, -0.21, 0.21), yaw), Vector3(0.20, 0.045, 0.03), 0.01, dark, dark, dark)


## Sans forme à lui (bloc inconnu, réservé, d'un pack) : un bloc aux bords ronds,
## à ses couleurs, avec son cadre, son signe et son motif sur les côtés.
static func _block(s: Sculpt, def: Dictionary) -> void:
	var c := Color(def["color"], 1.0)
	var top := Color(def.get("top_color", c), 1.0)
	var edge := Color(def.get("frame", c.darkened(0.12)), 1.0)
	var h := 0.33
	var at := Sculpt.place(Vector3(0.0, -0.02, 0.0), 0.62)
	s.piece()
	s.block(at, Vector3.ONE * h * 2.0, 0.055, edge.lightened(0.08), edge, edge.darkened(0.3))
	s.piece(false)
	var grid := float(BlockLibrary.STYLE_DESIGN_PX)
	for n: Vector3 in [Vector3.UP, Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
		var normal := at.basis * n
		var u := at.basis * (Vector3.RIGHT if n == Vector3.UP else Vector3.UP.cross(n))
		var v := at.basis * (Vector3.BACK if n == Vector3.UP else Vector3.DOWN)
		var side := h * 2.0 * FACE
		var put := func(q: Rect2, color: Color, lift: float) -> void: # rectangle de la grille de dessin
			var a := (q.position / grid - Vector2(0.5, 0.5)) * side
			var b := (q.end / grid - Vector2(0.5, 0.5)) * side
			var o := at.origin + normal * (h + lift)
			s.quad(o + u * a.x + v * a.y, o + u * b.x + v * a.y, o + u * b.x + v * b.y, o + u * a.x + v * b.y, normal, color)
		var face := top if n == Vector3.UP else c
		put.call(Rect2(0, 0, grid, grid), face.lightened(0.10), RELIEF * 0.5)
		if n == Vector3.UP and def.has("top_color"):
			continue
		if def.has("inlay"):
			for p: Array in BlockLibrary.INLAY_PATTERNS[def["inlay"]["pattern"]]:
				put.call(Rect2(p[1]), Color(def["inlay"]["colors"][p[0]], 1.0), RELIEF)
		for r: Rect2i in BlockLibrary.STYLE_MARKS.get(def.get("mark", ""), []):
			put.call(Rect2(r), Color(def.get("mark_color", def.get("frame", c)), 1.0), RELIEF)
