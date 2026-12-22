class_name PropMeshes
extends RefCounted
## Maillages mid-poly des éléments décoratifs (jalon 7), construits par code
## une fois pour toutes, à partir d'un RNG à graine fixe : toujours les mêmes.
##
## Conventions (lues par props.gdshader) :
## - couleur des sommets : couleur de base ;
## - UV.x : souplesse au vent (0 au pied, 1 en haut) ;
## - UV.y : 1 pour les pétales et chapeaux (couleur de l'instance) ;
## - alpha des sommets : 1 pour la végétation et les cailloux (normales
##   tournées vers le haut, teinte des grandes taches), 0 pour le bois des
##   troncs (vraies normales, couleur gardée : brun chaud de jour comme de nuit).
## Origine du maillage : au ras du sol, au centre de l'élément.
##
## Habillages des pierres de chemin (jalon 9, réglage « dress » des blocs,
## lus par dress.gdshader) : l'origine est au centre du bas du bloc habillé
## (en haut de la colonne), la colonne descend jusqu'à y = 1 - dress_span ;
## couleur des sommets : couleur de la pierre, en linéaire (comme l'atlas des
## cubes une fois lu : même teinte que le bloc, lue dans Blocks.DEFS par
## Blocks.dress_color et dress_base_color) ; alpha des sommets : 1 pour ce
## qui luit quand elle est rallumée (dessus, pointe des éclats), 0 sinon.

enum Kind { GRASS, FLOWER, FERN, REED, ROCK, PEBBLES, MUSHROOM, LEAF_BLOB, TRUNK, TRUNK_BASE, LEAF_BLOB_FAR,
	WAYSTONE_DRESS, MOTHER_DRESS }

## Graine fixe du RNG de construction (les formes ne dépendent pas du monde).
const MESH_SEED := 4242

# Touffe d'herbe : brins, hauteur (min, max), largeur au pied, inclinaison.
const GRASS_BLADES := 9
const GRASS_HEIGHT := Vector2(0.28, 0.5)
const GRASS_WIDTH := 0.07
const GRASS_LEAN := 0.35
const GRASS_SPREAD := 0.22
const GRASS_BASE_COLOR := Color("3f6e2c")
const GRASS_TIP_COLOR := Color("8cc152")
# Fleur : tige, hauteur, rayon et nombre des pétales, cœur.
const FLOWER_HEIGHT := 0.34
const FLOWER_PETALS := 5
const FLOWER_PETAL_RADIUS := 0.09
const FLOWER_HEART_COLOR := Color("f4d24a")
const FLOWER_LEAVES := 4
# Fougère : frondes, longueur, largeur, hauteur de l'arche, segments.
const FERN_FRONDS := 7
const FERN_LENGTH := 0.75
const FERN_WIDTH := 0.16
const FERN_ARCH := 0.42
const FERN_SEGMENTS := 6
const FERN_BASE_COLOR := Color("356b2c")
const FERN_TIP_COLOR := Color("84b957")
# Roseaux : tiges, hauteur (min, max), largeur, massettes.
const REED_STALKS := 7
const REED_HEIGHT := Vector2(0.9, 1.5)
const REED_WIDTH := 0.05
const REED_SPREAD := 0.25
const REED_CATTAILS := 3
const REED_CATTAIL_LENGTH := 0.2
const REED_CATTAIL_RADIUS := 0.045
const REED_BASE_COLOR := Color("4d6b2e")
const REED_TIP_COLOR := Color("a7b866")
const REED_CATTAIL_COLOR := Color("6b4428")
# Caillou : icosaèdre déformé, aplati.
const ROCK_RADIUS := 0.32
const ROCK_SQUASH := 0.55
const ROCK_NOISE := 0.22
const ROCK_COLOR := Color("8f9094")
const ROCK_DARK := 0.25
const PEBBLES := 3
const PEBBLE_RADIUS := 0.11
const PEBBLE_COLOR := Color("b7ab90")
# Champignon : pied et chapeau (côtés).
const MUSHROOM_SIDES := 7
const MUSHROOM_STEM := Vector2(0.035, 0.12) # rayon, hauteur
const MUSHROOM_CAP := Vector2(0.11, 0.07) # rayon, hauteur
const MUSHROOM_STEM_COLOR := Color("efe6d2")
# Boule de feuillage : icosphère (une subdivision) déformée.
const BLOB_NOISE := 0.1
const BLOB_TOP_COLOR := Color("3f7d34")
const BLOB_BOTTOM_COLOR := Color("1d3f22")
# Tronc : prisme à huit pans dont les sommets passent par les diagonales du
# bloc (il l'englobe), évasé au pied.
const TRUNK_SIDES := 8
const TRUNK_RADIUS := 0.74
const TRUNK_FLARE_RADIUS := 0.98
const TRUNK_FLARE_HEIGHT := 0.45
# Couleur du bois (alpha 0 : voir plus haut), assombrissement d'un pan sur deux.
const TRUNK_COLOR := Color(0.37, 0.22, 0.10, 0.0)
const TRUNK_DARK := 0.18
# Habillages (jalon 9). Coupe de la colonne : octogone aux coins abattus,
# (x, z) dans l'ordre des angles croissants, qui contient le carré du bloc
# (chaque coin à 0,03 bloc au moins de ses pans) ; chaque anneau en est une
# copie agrandie, sommet par sommet, d'un facteur au moins 1 (il contient
# donc toujours les cubes) et au plus DRESS_PLINTH_SCALE.y (il reste à
# WS.DRESS_OVERHANG des cubes ; testé).
const DRESS_SECTION: Array[Vector2] = [Vector2(0.56, 0.48), Vector2(0.48, 0.58), Vector2(-0.47, 0.57),
	Vector2(-0.58, 0.47), Vector2(-0.56, -0.49), Vector2(-0.49, -0.57), Vector2(0.47, -0.58),
	Vector2(0.57, -0.49)]
# Pied (enfoncé de DRESS_SINK dans le sol) : plinthe large jusqu'à
# DRESS_PLINTH_HEIGHT, rebord (ombré de DRESS_LEDGE_DARK, il détache la
# plinthe du fût) jusqu'à DRESS_STEP_HEIGHT ; échelles (min, max) de la
# plinthe, puis du fût au pied et en haut (il s'affine en montant : la
# silhouette d'une pierre levée plutôt que celle d'une caisse).
const DRESS_SINK := 0.05
const DRESS_PLINTH_HEIGHT := 0.3
const DRESS_STEP_HEIGHT := 0.36
const DRESS_PLINTH_SCALE := Vector2(1.08, 1.1)
const DRESS_BODY_LOW_SCALE := Vector2(1.03, 1.08)
const DRESS_BODY_HIGH_SCALE := Vector2(1.0, 1.04)
const DRESS_LEDGE_DARK := 0.22
# Dessus taillé en biais, bord ébréché : bord (hauteur au-dessus du cube,
# côté bas et côté haut, écart tiré par sommet), anneau intérieur (hauteurs,
# échelle), pointe (décalage vers le côté haut).
const DRESS_CAP_RIM := Vector2(0.01, 0.125)
const DRESS_CAP_RIM_JITTER := 0.012
const DRESS_CAP_INNER := Vector2(0.05, 0.135)
const DRESS_CAP_INNER_SCALE := 0.5
const DRESS_CAP_APEX_SHIFT := 0.11
# Couleurs (le socle gravé et la pierre : celles des blocs, Blocks.DEFS) :
# éclaircissement du dessus, variation par facette (une seule teinte par
# facette : des pans nets).
const DRESS_CAP_LIGHTEN := 0.1
const DRESS_FACET_DARK := 0.14
# Lichen : quelques petites taches au ras du sol, sur la plinthe (une au
# milieu de chacun des quatre grands pans, entre DRESS_LICHEN_SPAN de sa
# largeur), décollées de DRESS_LICHEN_LIFT ; hauteur (min, max) au-dessus
# du sol ; teintes sourdes (la pierre claire reste dominante). Chaque tache
# porte son rang en UV.y (1 à 4) : dress.gdshader n'en montre qu'une part
# (DRESS_LICHEN_SHARE), tirée de la position de chaque pierre (elles ne
# portent pas toutes le même motif).
const DRESS_LICHEN_COLORS: Array[Color] = [Color("8a8d68"), Color("767b5a")]
const DRESS_LICHEN_SPAN := Vector2(0.3, 0.7)
const DRESS_LICHEN_HEIGHT := Vector2(0.06, 0.13)
const DRESS_LICHEN_LIFT := 0.012
const DRESS_LICHEN_SHARE := 0.5
# Éclats autour de la Pierre-Mère, posés sur son socle 3 × 3 : nombre,
# distance à l'axe, demi-côté du pied, hauteur, inclinaison vers
# l'extérieur (blocs, min et max), couleur.
const MOTHER_SHARDS := 5
const MOTHER_SHARD_DISTANCE := Vector2(0.95, 1.15)
const MOTHER_SHARD_HALF := Vector2(0.11, 0.16)
const MOTHER_SHARD_HEIGHT := Vector2(0.55, 1.0)
const MOTHER_SHARD_LEAN := Vector2(0.12, 0.28)
const MOTHER_SHARD_COLOR := Color("3a3d46")

static var _cache := {}


## Maillage de la sorte `kind` (construit au premier appel).
static func get_mesh(kind: Kind) -> ArrayMesh:
	if not _cache.has(kind):
		_cache[kind] = _build(kind)
	return _cache[kind]


## Nombre de triangles du maillage (mesure du coût).
static func triangle_count(kind: Kind) -> int:
	var mesh := get_mesh(kind)
	var n := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		n += idx.size() / 3 if not idx.is_empty() else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


static func _build(kind: Kind) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = MESH_SEED + kind
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		Kind.GRASS:
			_grass(st, rng, GRASS_BLADES, 1.0)
		Kind.FLOWER:
			_flower(st, rng)
		Kind.FERN:
			_fern(st, rng)
		Kind.REED:
			_reeds(st, rng)
		Kind.ROCK:
			_rock(st, rng, Vector3.ZERO, ROCK_RADIUS, ROCK_COLOR, 0)
		Kind.PEBBLES:
			for i in PEBBLES:
				var at := Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2))
				_rock(st, rng, at, PEBBLE_RADIUS * rng.randf_range(0.7, 1.3), PEBBLE_COLOR, 0)
		Kind.MUSHROOM:
			_mushroom(st, Vector3.ZERO, 1.0)
			_mushroom(st, Vector3(0.09, 0.0, 0.05), 0.65)
		Kind.LEAF_BLOB:
			_blob(st, rng, 1)
		Kind.LEAF_BLOB_FAR:
			# Même boule, version lointaine : icosaèdre simple (20 faces au lieu de 80).
			_blob(st, rng, 0)
		Kind.TRUNK:
			_trunk(st, TRUNK_RADIUS, TRUNK_RADIUS, 0.0, 1.0)
		Kind.TRUNK_BASE:
			_trunk(st, TRUNK_FLARE_RADIUS, TRUNK_RADIUS, 0.0, TRUNK_FLARE_HEIGHT)
			_trunk(st, TRUNK_RADIUS, TRUNK_RADIUS, TRUNK_FLARE_HEIGHT, 1.0)
		Kind.WAYSTONE_DRESS:
			_dress_column(st, rng, Blocks.dress_span(Blocks.DRESS_WAYSTONE), Blocks.dress_color(Blocks.DRESS_WAYSTONE))
		Kind.MOTHER_DRESS:
			var span := Blocks.dress_span(Blocks.DRESS_MOTHER)
			_dress_column(st, rng, span, Blocks.dress_color(Blocks.DRESS_MOTHER), false)
			_shards(st, rng, 1.0 - span)
	st.index()
	return st.commit()


## Sorte d'élément de l'habillage `dress` (Blocks.DRESSES), -1 s'il n'en a pas.
static func dress_kind(dress: String) -> int:
	match dress:
		Blocks.DRESS_WAYSTONE:
			return Kind.WAYSTONE_DRESS
		Blocks.DRESS_MOTHER:
			return Kind.MOTHER_DRESS
	return -1


## Un sommet : couleur, souplesse (UV.x), drapeau pétale (UV.y), normale.
static func _v(st: SurfaceTool, p: Vector3, c: Color, sway: float, petal: float, n: Vector3) -> void:
	st.set_color(c)
	st.set_uv(Vector2(sway, petal))
	st.set_normal(n)
	st.add_vertex(p)


## Triangle à normale plate (facettes).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color,
		sa: float, sb: float, sc: float, petal: float = 0.0) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < 0.0:
		n = -n # les brins sont vus des deux côtés : normale vers le ciel
	_v(st, a, ca, sa, petal, n)
	_v(st, b, cb, sb, petal, n)
	_v(st, c, cc, sc, petal, n)


## Triangle d'un volume fermé (rochers, troncs), sommets dans le sens des
## aiguilles d'une montre vu de l'extérieur (convention de Godot) : normale
## sortante.
static func _solid_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color,
		sway: float = 0.0, petal: float = 0.0) -> void:
	var n := (c - a).cross(b - a).normalized()
	_v(st, a, ca, sway, petal, n)
	_v(st, b, cb, sway, petal, n)
	_v(st, c, cc, sway, petal, n)


## Un brin effilé et courbé : pied (deux sommets), milieu (deux), pointe.
static func _blade(st: SurfaceTool, base: Vector3, dir: Vector3, height: float, width: float, lean: float,
		c0: Color, c1: Color, sway_scale: float = 1.0) -> void:
	var side := Vector3(-dir.z, 0.0, dir.x) * width * 0.5
	var mid := base + Vector3.UP * height * 0.55 + dir * lean * height * 0.35
	var tip := base + Vector3.UP * height + dir * lean * height
	var cm := c0.lerp(c1, 0.55)
	var s_mid := 0.55 * sway_scale
	_tri(st, base - side, base + side, mid - side * 0.6, c0, c0, cm, 0.0, 0.0, s_mid)
	_tri(st, base + side, mid + side * 0.6, mid - side * 0.6, c0, cm, cm, 0.0, s_mid, s_mid)
	_tri(st, mid - side * 0.6, mid + side * 0.6, tip, cm, cm, c1, s_mid, s_mid, sway_scale)


static func _grass(st: SurfaceTool, rng: RandomNumberGenerator, blades: int, size: float) -> void:
	for i in blades:
		var a := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / blades
		var dir := Vector3(cos(a), 0.0, sin(a))
		var base := dir * rng.randf_range(0.0, GRASS_SPREAD) * size
		var h := rng.randf_range(GRASS_HEIGHT.x, GRASS_HEIGHT.y) * size
		_blade(st, base, dir, h, GRASS_WIDTH * size, GRASS_LEAN * rng.randf_range(0.4, 1.0),
			GRASS_BASE_COLOR, GRASS_TIP_COLOR.lerp(GRASS_BASE_COLOR, rng.randf_range(0.0, 0.3)))


static func _flower(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	_grass(st, rng, FLOWER_LEAVES, 0.7)
	# Tige.
	var top := Vector3(0.02, FLOWER_HEIGHT, 0.0)
	_blade(st, Vector3.ZERO, Vector3.RIGHT, FLOWER_HEIGHT, 0.03, 0.06, GRASS_BASE_COLOR, GRASS_BASE_COLOR)
	# Pétales en étoile (couleur de l'instance), cœur jaune.
	for i in FLOWER_PETALS:
		var a0 := TAU * i / FLOWER_PETALS
		var a1 := a0 + TAU * 0.5 / FLOWER_PETALS
		var a2 := a0 + TAU / FLOWER_PETALS
		var p0 := top + Vector3(cos(a0), 0.25, sin(a0)) * FLOWER_PETAL_RADIUS * 0.35
		var p1 := top + Vector3(cos(a1), 0.4, sin(a1)) * FLOWER_PETAL_RADIUS
		var p2 := top + Vector3(cos(a2), 0.25, sin(a2)) * FLOWER_PETAL_RADIUS * 0.35
		_tri(st, top, p0, p1, Color.WHITE, Color.WHITE, Color.WHITE, 1.0, 1.0, 1.0, 1.0)
		_tri(st, top, p1, p2, Color.WHITE, Color.WHITE, Color.WHITE, 1.0, 1.0, 1.0, 1.0)
		_tri(st, top + Vector3.UP * 0.02, p0, p2, FLOWER_HEART_COLOR, FLOWER_HEART_COLOR, FLOWER_HEART_COLOR,
			1.0, 1.0, 1.0)


## Frondes en arche, à folioles alternées (largeur en dents de scie).
static func _fern(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	for i in FERN_FRONDS:
		var a := TAU * (float(i) + rng.randf_range(-0.25, 0.25)) / FERN_FRONDS
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var length := FERN_LENGTH * rng.randf_range(0.75, 1.1)
		var arch := FERN_ARCH * rng.randf_range(0.8, 1.15)
		var prev_c := Vector3.ZERO
		var prev_w := 0.0
		for s in range(1, FERN_SEGMENTS + 1):
			var t := float(s) / FERN_SEGMENTS
			var c := dir * t * length + Vector3.UP * sin(t * PI * 0.85) * arch
			var w := FERN_WIDTH * sin(t * PI) * (1.0 if s % 2 == 1 else 0.6)
			var col0 := FERN_BASE_COLOR.lerp(FERN_TIP_COLOR, float(s - 1) / FERN_SEGMENTS)
			var col1 := FERN_BASE_COLOR.lerp(FERN_TIP_COLOR, t)
			var t0 := float(s - 1) / FERN_SEGMENTS
			_tri(st, prev_c - side * prev_w, prev_c + side * prev_w, c - side * w, col0, col0, col1, t0, t0, t)
			_tri(st, prev_c + side * prev_w, c + side * w, c - side * w, col0, col1, col1, t0, t, t)
			prev_c = c
			prev_w = w


static func _reeds(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	for i in REED_STALKS:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		var base := dir * rng.randf_range(0.0, REED_SPREAD)
		var h := rng.randf_range(REED_HEIGHT.x, REED_HEIGHT.y)
		var lean := rng.randf_range(0.03, 0.12)
		_blade(st, base, dir, h, REED_WIDTH, lean, REED_BASE_COLOR, REED_TIP_COLOR)
		if i < REED_CATTAILS:
			# Massette : petit prisme brun juste sous la pointe.
			var top := base + Vector3.UP * h * 0.86 + dir * lean * h * 0.8
			_prism(st, top - Vector3.UP * REED_CATTAIL_LENGTH, top, REED_CATTAIL_RADIUS, 6,
				REED_CATTAIL_COLOR, 0.86, 0.0)


## Prisme (pans et couvercle) entre deux points, pour massettes et pieds.
static func _prism(st: SurfaceTool, bottom: Vector3, top: Vector3, radius: float, sides: int, color: Color,
		sway: float, petal: float) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0.0, sin(a0)) * radius
		var d1 := Vector3(cos(a1), 0.0, sin(a1)) * radius
		var dark := color.darkened(0.15)
		_solid_tri(st, bottom + d0, top + d1, top + d0, dark, color, color, sway, petal)
		_solid_tri(st, bottom + d0, bottom + d1, top + d1, dark, dark, color, sway, petal)
		_solid_tri(st, top, top + d0, top + d1, color, color, color, sway, petal)


## Sommets et faces d'un icosaèdre de rayon 1.
static func _icosahedron() -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = []
	for p: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		verts.append(p.normalized())
	var faces: Array[Vector3i] = [Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10),
		Vector3i(0, 10, 11), Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6),
		Vector3i(7, 1, 8), Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8),
		Vector3i(3, 8, 9), Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7),
		Vector3i(9, 8, 1)]
	return [verts, faces]


## Icosaèdre subdivisé `levels` fois (sommets ramenés sur la sphère).
static func _icosphere(levels: int) -> Array:
	var ico := _icosahedron()
	var verts: Array[Vector3] = ico[0]
	var faces: Array[Vector3i] = ico[1]
	for l in levels:
		var mids := {}
		var next: Array[Vector3i] = []
		for f in faces:
			var ab := _midpoint(verts, mids, f.x, f.y)
			var bc := _midpoint(verts, mids, f.y, f.z)
			var ca := _midpoint(verts, mids, f.z, f.x)
			next.append_array([Vector3i(f.x, ab, ca), Vector3i(f.y, bc, ab), Vector3i(f.z, ca, bc), Vector3i(ab, bc, ca)])
		faces = next
	return [verts, faces]


static func _midpoint(verts: Array[Vector3], mids: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if not mids.has(key):
		verts.append((verts[a] + verts[b]).normalized())
		mids[key] = verts.size() - 1
	return mids[key]


static func _rock(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, radius: float, color: Color,
		levels: int) -> void:
	var ico := _icosphere(levels)
	var verts: Array[Vector3] = ico[0]
	var faces: Array[Vector3i] = ico[1]
	var pts: Array[Vector3] = []
	for v in verts:
		var k := 1.0 + rng.randf_range(-ROCK_NOISE, ROCK_NOISE)
		# Aplati, posé : un tiers sous le sol.
		pts.append(at + Vector3(v.x, v.y * ROCK_SQUASH, v.z) * radius * k - Vector3.UP * radius * ROCK_SQUASH * 0.3)
	for f in faces:
		var a := pts[f.x]
		var b := pts[f.y]
		var c := pts[f.z]
		var shade := clampf(((a + b + c) / 3.0 - at).y / (radius * ROCK_SQUASH) * 0.5 + 0.5, 0.0, 1.0)
		var col := color.darkened(ROCK_DARK * (1.0 - shade) + rng.randf_range(0.0, 0.08))
		_solid_tri(st, a, c, b, col, col, col)


## Champignon : pied clair, chapeau conique (couleur de l'instance).
static func _mushroom(st: SurfaceTool, at: Vector3, size: float) -> void:
	var stem_top := at + Vector3.UP * MUSHROOM_STEM.y * size
	_prism(st, at, stem_top, MUSHROOM_STEM.x * size, MUSHROOM_SIDES, MUSHROOM_STEM_COLOR, 0.0, 0.0)
	var apex := stem_top + Vector3.UP * MUSHROOM_CAP.y * size
	for i in MUSHROOM_SIDES:
		var a0 := TAU * i / MUSHROOM_SIDES
		var a1 := TAU * (i + 1) / MUSHROOM_SIDES
		var r0 := stem_top + Vector3(cos(a0), -0.15, sin(a0)) * MUSHROOM_CAP.x * size
		var r1 := stem_top + Vector3(cos(a1), -0.15, sin(a1)) * MUSHROOM_CAP.x * size
		_solid_tri(st, apex, r0, r1, Color.WHITE, Color.WHITE, Color.WHITE, 0.0, 1.0)
		_solid_tri(st, stem_top, r1, r0, MUSHROOM_STEM_COLOR, MUSHROOM_STEM_COLOR, MUSHROOM_STEM_COLOR)


static func _blob(st: SurfaceTool, rng: RandomNumberGenerator, levels: int) -> void:
	var ico := _icosphere(levels)
	var verts: Array[Vector3] = ico[0]
	var faces: Array[Vector3i] = ico[1]
	var pts: Array[Vector3] = []
	for v in verts:
		pts.append(v * (1.0 + rng.randf_range(-BLOB_NOISE, BLOB_NOISE)))
	for f in faces:
		var a := pts[f.x]
		var b := pts[f.y]
		var c := pts[f.z]
		var h := clampf(((a + b + c) / 3.0).y * 0.5 + 0.5, 0.0, 1.0)
		var col := BLOB_BOTTOM_COLOR.lerp(BLOB_TOP_COLOR, h).darkened(rng.randf_range(0.0, 0.1))
		_solid_tri(st, a, c, b, col, col, col, 0.25)


## Pans d'un tronc entre y0 (rayon r0) et y1 (rayon r1) ; sommets sur les
## axes et les diagonales du bloc (huit pans de 45°) : il englobe le bloc.
static func _trunk(st: SurfaceTool, r0: float, r1: float, y0: float, y1: float) -> void:
	for i in TRUNK_SIDES:
		var a0 := TAU * i / TRUNK_SIDES
		var a1 := TAU * (i + 1) / TRUNK_SIDES
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var col := TRUNK_COLOR.darkened(TRUNK_DARK * float(i % 2)) # garde l'alpha
		var low := col.darkened(TRUNK_DARK * 0.5)
		_solid_tri(st, d0 * r0 + Vector3.UP * y0, d1 * r1 + Vector3.UP * y1, d0 * r1 + Vector3.UP * y1, low, col, col)
		_solid_tri(st, d0 * r0 + Vector3.UP * y0, d1 * r0 + Vector3.UP * y0, d1 * r1 + Vector3.UP * y1, low, low, col)


## Colonne habillée (menhir à facettes) : du sol sous le pied de la colonne
## (y = 1 - span, enfoncé de DRESS_SINK) jusqu'au-dessus du bloc habillé
## (y = 1 + WS.DRESS_OVERHANG au plus). Anneaux : plinthe, rebord, une
## limite par bloc (couleur du socle, Blocks.dress_base_color, en dessous du
## bloc habillé, `color` au-dessus), mi-hauteur du bloc habillé, puis le
## dessus taillé en biais. Chaque sommet d'un anneau est celui de
## DRESS_SECTION agrandi d'un facteur tiré dans les bornes de l'anneau (le
## fût s'affine en montant). `lichen` : taches au pied (rien pour la Mère, dont
## le pied est dans son socle).
static func _dress_column(st: SurfaceTool, rng: RandomNumberGenerator, span: int, color: Color,
		lichen := true) -> void:
	var bottom := 1.0 - span - DRESS_SINK
	var step := bottom + DRESS_STEP_HEIGHT
	var specs: Array = [[bottom, DRESS_PLINTH_SCALE], [bottom + DRESS_PLINTH_HEIGHT, DRESS_PLINTH_SCALE],
		[step, _body_scale(step, step)]]
	for y in range(2 - span, 1):
		specs.append([float(y), _body_scale(float(y), step)])
	specs.append([0.5, _body_scale(0.5, step)])
	var rings: Array = []
	for spec: Array in specs:
		var range_scale: Vector2 = spec[1]
		var ring: Array[Vector3] = []
		for p in DRESS_SECTION:
			var k := rng.randf_range(range_scale.x, range_scale.y)
			ring.append(Vector3(p.x * k, spec[0], p.y * k))
		rings.append(ring)
	# Bord du dessus, taillé en biais (au-dessus du cube partout).
	var tilt := rng.randf() * TAU
	var rim: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for p in DRESS_SECTION:
		var lean := 0.5 + 0.5 * cos(atan2(p.y, p.x) - tilt)
		var k := rng.randf_range(DRESS_BODY_HIGH_SCALE.x, DRESS_BODY_HIGH_SCALE.y)
		var jitter := rng.randf_range(0.0, DRESS_CAP_RIM_JITTER)
		rim.append(Vector3(p.x * k, 1.0 + lerpf(DRESS_CAP_RIM.x, DRESS_CAP_RIM.y, lean) + jitter, p.y * k))
		inner.append(Vector3(p.x * DRESS_CAP_INNER_SCALE, 1.0 + lerpf(DRESS_CAP_INNER.x, DRESS_CAP_INNER.y, lean),
			p.y * DRESS_CAP_INNER_SCALE))
	rings.append(rim)
	var n := DRESS_SECTION.size()
	var foot_color := Blocks.dress_base_color()
	for r in range(rings.size() - 1):
		var lo: Array[Vector3] = rings[r]
		var hi: Array[Vector3] = rings[r + 1]
		var top_y: float = specs[r + 1][0] if r + 1 < specs.size() else 1.0
		var base := foot_color if top_y <= 0.0 else color
		if r == 1:
			base = base.darkened(DRESS_LEDGE_DARK) # le rebord de la plinthe
		for i in n:
			var j := (i + 1) % n
			# Une teinte par pan (ses deux triangles) : des facettes nettes.
			var col := _linear(base.darkened(rng.randf_range(0.0, DRESS_FACET_DARK)), 0.0)
			_solid_tri(st, lo[i], hi[j], hi[i], col, col, col)
			_solid_tri(st, lo[i], lo[j], hi[j], col, col, col)
	if lichen:
		_lichen(st, rng, rings[0], rings[1], 1.0 - span)
	# Dessus : anneau intérieur puis pointe, poussée vers le côté haut (ce qui
	# luit, alpha 1).
	var cap := color.lightened(DRESS_CAP_LIGHTEN)
	var apex := Vector3(cos(tilt), 0.0, sin(tilt)) * DRESS_CAP_APEX_SHIFT + Vector3.UP * (1.0 + WS.DRESS_OVERHANG)
	for i in n:
		var j := (i + 1) % n
		var c := _linear(cap.darkened(rng.randf_range(0.0, DRESS_FACET_DARK)), 1.0)
		var tip := _linear(cap, 1.0)
		_solid_tri(st, rim[i], inner[j], inner[i], c, c, c)
		_solid_tri(st, rim[i], rim[j], inner[j], c, c, c)
		_solid_tri(st, inner[i], inner[j], apex, tip, tip, tip)


## Échelle (min, max) du fût à la hauteur `y` : de DRESS_BODY_LOW_SCALE au
## rebord (`step`) à DRESS_BODY_HIGH_SCALE en haut du bloc habillé (y = 1).
static func _body_scale(y: float, step: float) -> Vector2:
	var f := clampf(inverse_lerp(step, 1.0, y), 0.0, 1.0)
	return DRESS_BODY_LOW_SCALE.lerp(DRESS_BODY_HIGH_SCALE, f)


## Taches de lichen au ras du sol (`ground`) sur la plinthe (anneaux `lo`
## au pied et `hi` en haut) : une au milieu de chacun des quatre grands
## pans (les pans dont les deux sommets sont loin des coins), petit
## polygone irrégulier décollé du pan, de rang k (1 à 4) en UV.y.
static func _lichen(st: SurfaceTool, rng: RandomNumberGenerator, lo: Array[Vector3], hi: Array[Vector3],
		ground: float) -> void:
	var n := lo.size()
	var k := 0
	for i in n:
		var j := (i + 1) % n
		if DRESS_SECTION[i].distance_to(DRESS_SECTION[j]) < 0.5:
			continue # un coin abattu
		k += 1
		var h := hi[i].y - lo[i].y
		var at := func(u: float, y: float) -> Vector3:
			var v := clampf((y - lo[i].y) / h, 0.0, 1.0)
			return lo[i].lerp(lo[j], u).lerp(hi[i].lerp(hi[j], u), v)
		var u0 := rng.randf_range(DRESS_LICHEN_SPAN.x, lerpf(DRESS_LICHEN_SPAN.x, DRESS_LICHEN_SPAN.y, 0.4))
		var u1 := rng.randf_range(lerpf(DRESS_LICHEN_SPAN.x, DRESS_LICHEN_SPAN.y, 0.6), DRESS_LICHEN_SPAN.y)
		var top := rng.randf_range(DRESS_LICHEN_HEIGHT.x, DRESS_LICHEN_HEIGHT.y)
		var low := ground - DRESS_SINK * 0.5
		var pts: Array[Vector3] = [at.call(u0, low), at.call(u1, low),
			at.call(lerpf(u0, u1, 0.85), ground + top * rng.randf_range(0.4, 0.7)),
			at.call(lerpf(u0, u1, rng.randf_range(0.4, 0.6)), ground + top),
			at.call(lerpf(u0, u1, 0.15), ground + top * rng.randf_range(0.4, 0.7))]
		var out := (pts[1] - pts[0]).cross(pts[3] - pts[0]).normalized()
		if out.dot(Vector3(pts[0].x, 0.0, pts[0].z)) < 0.0:
			out = -out
		for m in pts.size():
			pts[m] += out * DRESS_LICHEN_LIFT
		var col := _linear(DRESS_LICHEN_COLORS[rng.randi() % DRESS_LICHEN_COLORS.size()], 0.0)
		for m in range(1, pts.size() - 1):
			# Normale vers le dehors (comme celle du pan).
			var a := pts[0]
			var b := pts[m]
			var c := pts[m + 1]
			if (c - a).cross(b - a).dot(out) < 0.0:
				var swap := b
				b = c
				c = swap
			_solid_tri(st, a, b, c, col, col, col, 0.0, float(k))


## Éclats de pierre autour de la Pierre-Mère, posés sur son socle (y =
## `ground`), penchés vers l'extérieur ; pointe qui luit (alpha 1). Chacun
## est fermé (dessous compris).
static func _shards(st: SurfaceTool, rng: RandomNumberGenerator, ground: float) -> void:
	for s in MOTHER_SHARDS:
		var a := TAU * (float(s) + rng.randf_range(-0.2, 0.2)) / MOTHER_SHARDS
		var out := Vector3(cos(a), 0.0, sin(a))
		var at := out * rng.randf_range(MOTHER_SHARD_DISTANCE.x, MOTHER_SHARD_DISTANCE.y) \
			+ Vector3.UP * (ground - DRESS_SINK)
		var half := rng.randf_range(MOTHER_SHARD_HALF.x, MOTHER_SHARD_HALF.y)
		var height := rng.randf_range(MOTHER_SHARD_HEIGHT.x, MOTHER_SHARD_HEIGHT.y)
		var tip := at + Vector3.UP * height + out * rng.randf_range(MOTHER_SHARD_LEAN.x, MOTHER_SHARD_LEAN.y)
		var spin := rng.randf() * TAU
		var base: Array[Vector3] = []
		var mid: Array[Vector3] = []
		for i in 4:
			var d := Vector3(cos(spin + TAU * i / 4.0), 0.0, sin(spin + TAU * i / 4.0)) * half
			base.append(at + d)
			mid.append(at.lerp(tip, 0.55) + d * 0.75)
		var col := _linear(MOTHER_SHARD_COLOR.darkened(rng.randf_range(0.0, DRESS_FACET_DARK)), 0.0)
		var glow := _linear(MOTHER_SHARD_COLOR.lightened(DRESS_CAP_LIGHTEN), 1.0)
		for i in 4:
			var j := (i + 1) % 4
			_solid_tri(st, base[i], mid[j], mid[i], col, col, col)
			_solid_tri(st, base[i], base[j], mid[j], col, col, col)
			_solid_tri(st, mid[i], mid[j], tip, col, col, glow)
		_solid_tri(st, base[1], base[0], base[2], col, col, col)
		_solid_tri(st, base[2], base[0], base[3], col, col, col)


## Couleur `c` (sRGB) en linéaire, d'alpha `glow` (1 : luit, rallumée).
static func _linear(c: Color, glow: float) -> Color:
	var out := c.srgb_to_linear()
	out.a = glow
	return out
