class_name BlockLibrary
extends RefCounted
## Construit, à partir de core/blocks.gd, la VoxelBlockyLibrary utilisée par le
## mesher de Voxel Tools, ainsi qu'un atlas de textures généré par code.
##
## Ancien style : couleurs unies avec un léger grain. Style mid-poly (jalon 7,
## WS.MIDPOLY_STYLE) : mêmes positions de tuiles dans un atlas plus fin et sans
## grain (build_atlas_image(true) : aplats et motifs nets, joints des planches
## et des briques, cadres…), peint par les shaders de client/midpoly/
## (variations dans l'espace du monde, pierres de minerai, eau à facettes,
## feuillage remplacé près du joueur par des boules décoratives). Le matériau
## suit l'apparence du bloc (Blocks.look_of : feuillage, verre, liquide…).

const TILE_PX := 16
const ATLAS_TILES := 16 # l'atlas fait 16 × 16 tuiles
## Lignes de l'atlas : couleurs de base (lignes 0 à 3), dessus (4 à 7), puis
## tuiles spéciales (8 et plus). Assez pour 64 blocs.
const TOP_ROW := 4
const SPECIAL_ROW := 8

## Bandes sombres du totem (lignes de pixels [début, fin[ dans sa tuile).
const TOTEM_BANDS: Array[Vector2i] = [Vector2i(2, 4), Vector2i(7, 9), Vector2i(12, 14)]
const TOTEM_BAND_DARKEN := 0.45

## Écorce du tronc : rayures verticales sombres (colonnes de pixels).
const BARK_STRIPE_EVERY := 4
const BARK_DARKEN := 0.3
## Mouchetures (minerai) : nombre de taches par tuile et taille en pixels.
const SPECKLE_COUNT := 7
const SPECKLE_SIZE := 2
## Cadre (lanterne, établi, pierre taillée) : épaisseur en pixels.
const FRAME_PX := 2

## Tuiles spéciales (au-delà des couleurs de base, une par bloc).
const TILE_GRASS_SIDE := Vector2i(0, SPECIAL_ROW)
const TILE_LOG_SIDE := Vector2i(1, SPECIAL_ROW)
## Dessus et dessous du totem (ses côtés portent un visage).
const TILE_TOTEM_TOP := Vector2i(2, SPECIAL_ROW)

# --- Motifs du style mid-poly (pixels d'une tuile de WS.STYLE_TILE_PX) ---------
# Les motifs sont des rectangles alignés sur la tuile : nets de près, sans
# escalier ni grain. Assombrissements et éclaircissements en fraction.
## Joints (planches, briques, pierre taillée) : un pixel, toujours sur la
## dernière ligne et la dernière colonne de la tuile (la grille des blocs reste
## lisible sur un mur).
const STYLE_JOINT_DARKEN := 0.35
const STYLE_MORTAR_LIGHTEN := 0.3
## Planches : hauteur d'une planche, teinte de chacune (de haut en bas),
## position de son joint de bout.
const STYLE_BOARD_PX := 8
const STYLE_BOARD_TONES: Array[float] = [0.0, 0.07, -0.05, 0.03]
const STYLE_BOARD_BUTTS: Array[int] = [21, 7, 26, 13]
## Briques : rang, longueur, teinte de chaque brique (lue en boucle).
const STYLE_BRICK_COURSE_PX := 8
const STYLE_BRICK_PX := 16
const STYLE_BRICK_TONES: Array[float] = [0.0, -0.07, 0.05, -0.03, 0.06, -0.05, 0.02, 0.04]
## Pierre taillée : rangs de deux pierres, décalés d'une demi-pierre ; arête
## claire en haut à gauche, sombre en bas à droite (chanfrein).
const STYLE_ASHLAR_COURSE_PX := 16
const STYLE_ASHLAR_PX := 16
const STYLE_CHAMFER_LIGHT := 0.2
const STYLE_CHAMFER_DARK := 0.14
## Écorce : sillons (largeur, espacement), éclat des côtes ; cernes du tronc
## (espacement, assombrissement), écorce autour.
const STYLE_BARK_GROOVE_PX := 2
const STYLE_BARK_EVERY := 8
const STYLE_BARK_RIDGE_LIGHTEN := 0.1
const STYLE_RING_EVERY := 4
const STYLE_RING_DARKEN := 0.18
const STYLE_BARK_RIM_PX := 3
## Établi : pieds et ceinture sombres, tiroir ; plateau à liseré clair, outils.
const STYLE_BENCH_LEG_PX := 4
const STYLE_BENCH_APRON_PX := 5
const STYLE_BENCH_DRAWER_DARKEN := 0.25
const STYLE_BENCH_RIM_LIGHTEN := 0.22
## Lanterne : chapeau, socle et montants sombres, vitre lumineuse, flamme.
const STYLE_LANTERN_CAP_PX := 4
const STYLE_LANTERN_POST_PX := 3
const STYLE_FLAME_LIGHTEN := 0.55
## Totem : bandes sculptées (haut et bas), visage.
const STYLE_TOTEM_BAND_PX := 4
const STYLE_TOTEM_NOSE_DARKEN := 0.2
const STYLE_TOTEM_CAP_LIGHTEN := 0.25
## Feu de camp : braises plus sombres, cœur des flammes plus clair.
const STYLE_EMBER_DARKEN := 0.25
const STYLE_FIRE_CORE_LIGHTEN := 0.4
const STYLE_FIRE_SOOT_DARKEN := 0.3
## Verre : opacité du fond, du cadre (et éclaircissement), du reflet.
const STYLE_GLASS_FILL_ALPHA := 0.16
const STYLE_GLASS_FRAME_PX := 2
const STYLE_GLASS_FRAME_ALPHA := 0.75
const STYLE_GLASS_FRAME_LIGHTEN := 0.4
const STYLE_GLASS_GLINT_ALPHA := 0.6


## Tuile de base d'un bloc : lignes 0 à 3, 16 blocs par ligne.
static func base_tile(block_id: int) -> Vector2i:
	return Vector2i(block_id % ATLAS_TILES, block_id / ATLAS_TILES)


## Tuile du dessus (couleur top_color), lignes 4 à 7.
static func top_tile(block_id: int) -> Vector2i:
	return Vector2i(block_id % ATLAS_TILES, TOP_ROW + block_id / ATLAS_TILES)


## Tuile des côtés (herbe et tronc), ou base_tile pour les autres blocs.
static func side_tile(block_id: int) -> Vector2i:
	match block_id:
		Blocks.GRASS:
			return TILE_GRASS_SIDE
		Blocks.LOG:
			return TILE_LOG_SIDE
	return base_tile(block_id)


## Tuiles des faces d'un bloc : dessus, dessous et côtés.
static func face_tiles(block_id: int) -> Dictionary:
	var def := Blocks.get_def(block_id)
	var tiles := {"top": base_tile(block_id), "bottom": base_tile(block_id), "side": side_tile(block_id)}
	if def.has("top_color"):
		tiles["top"] = top_tile(block_id)
		if block_id == Blocks.LOG: # les cernes, aux deux bouts
			tiles["bottom"] = top_tile(block_id)
	if block_id == Blocks.TOTEM:
		tiles["top"] = TILE_TOTEM_TOP
		tiles["bottom"] = TILE_TOTEM_TOP
	return tiles


static var _shared_library: VoxelBlockyLibrary
static var _shared_materials: Array[Material] = []
## Matériaux des structures mobiles, calculés une fois et partagés par tous
## les radeaux (en style mid-poly, chaque copie suit aussi le jour et la nuit :
## en refaire à chaque radeau ferait grandir cette liste sans fin).
static var _structure_materials: Array[Material] = []


## Bibliothèque partagée (terrain et structures mobiles), construite une fois.
static func get_shared_library() -> VoxelBlockyLibrary:
	if _shared_library == null:
		_shared_library = build_library()
	return _shared_library


## Matériaux de la bibliothèque partagée, dans l'ordre des index de matériau
## utilisés par les modèles (pour VoxelMesher.build_mesh).
static func get_shared_materials() -> Array[Material]:
	if _shared_materials.is_empty():
		var lib := get_shared_library()
		for i in lib.get_materials().size():
			_shared_materials.append(lib.get_materials()[i])
	return _shared_materials


## Matériaux pour les structures mobiles (radeau) : ceux de la bibliothèque,
## avec, en style mid-poly, un motif attaché au maillage et non au monde.
static func get_structure_materials() -> Array[Material]:
	if _structure_materials.is_empty():
		for mat in get_shared_materials():
			_structure_materials.append(MidPolyStyle.model_space_copy(mat) if WS.MIDPOLY_STYLE else mat)
	return _structure_materials


static func build_library() -> VoxelBlockyLibrary:
	var atlas_image := build_atlas_image(WS.MIDPOLY_STYLE)
	if WS.MIDPOLY_STYLE:
		atlas_image.generate_mipmaps()
	var atlas := ImageTexture.create_from_image(atlas_image)
	var transparent := _make_material(atlas, true)
	var opaque: Material
	var emissive: Material
	var light: Material
	var water: Material = transparent
	var leaves: Material = null
	if WS.MIDPOLY_STYLE:
		# Style mid-poly (jalon 7) : mêmes tuiles, autre peinture.
		(transparent as StandardMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		var params := ImageTexture.create_from_image(MidPolyStyle.build_tile_params())
		opaque = MidPolyStyle.terrain_material(atlas, params, 0.0, false)
		emissive = MidPolyStyle.glow_material(atlas, params)
		light = MidPolyStyle.light_block_material(atlas, params)
		water = MidPolyStyle.water_material()
		if WS.MIDPOLY_PROPS:
			# Feuillage effacé près du joueur (des boules de feuillage le remplacent).
			leaves = MidPolyStyle.terrain_material(atlas, params, 0.0, false, true)
	else:
		opaque = _make_material(atlas, false)
		emissive = _make_emissive_material(opaque, atlas)
		light = emissive

	var lib := VoxelBlockyLibrary.new()
	var models: Array[VoxelBlockyModel] = []
	for id in Blocks.COUNT:
		var look := Blocks.look_of(id)
		var own_opaque: Material = leaves if look == Blocks.LOOK_FOLIAGE and leaves != null else opaque
		# Blocs qui éclairent (lanterne, feu de camp) : leur propre matériau (halo).
		var own_emissive := light if not Blocks.light_of(id).is_empty() else emissive
		models.append(_make_model(id, own_opaque, water if look == Blocks.LOOK_LIQUID else transparent, own_emissive))
	lib.models = models
	lib.bake()
	return lib


static func _make_model(id: int, opaque: Material, transparent: Material, emissive: Material) -> VoxelBlockyModel:
	if id == Blocks.AIR:
		return VoxelBlockyModelEmpty.new()
	var def := Blocks.get_def(id)
	var cube := VoxelBlockyModelCube.new()
	cube.resource_name = def["key"]
	cube.atlas_size_in_tiles = Vector2i(ATLAS_TILES, ATLAS_TILES)
	var tiles := face_tiles(id)
	for side in [VoxelBlockyModel.SIDE_NEGATIVE_X, VoxelBlockyModel.SIDE_POSITIVE_X,
			VoxelBlockyModel.SIDE_NEGATIVE_Z, VoxelBlockyModel.SIDE_POSITIVE_Z]:
		cube.set_tile(side, tiles["side"])
	cube.set_tile(VoxelBlockyModel.SIDE_POSITIVE_Y, tiles["top"])
	cube.set_tile(VoxelBlockyModel.SIDE_NEGATIVE_Y, tiles["bottom"])
	if def["transparent"]:
		cube.set_material_override(0, transparent)
		cube.transparency_index = 1
	elif Blocks.is_emissive(id):
		cube.set_material_override(0, emissive)
	else:
		cube.set_material_override(0, opaque)
	if not def["solid"]:
		# On traverse l'eau. VoxelTerrain construit les collisions à partir du
		# maillage : il faut couper la collision de la surface. Les boîtes
		# (collision_aabbs) servent, elles, au raycast de visée.
		cube.set_mesh_collision_enabled(0, false)
		cube.collision_aabbs = []
	return cube


static func _make_material(atlas: Texture2D, transparent: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = atlas
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Le mesher met l'occlusion ambiante dans la couleur des sommets.
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.2
	return mat


## Copie du matériau opaque qui brille de la couleur de l'atlas, même la nuit.
static func _make_emissive_material(opaque: StandardMaterial3D, atlas: Texture2D) -> StandardMaterial3D:
	var mat := opaque.duplicate() as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission_texture = atlas
	mat.emission_energy_multiplier = WS.EMISSIVE_ENERGY
	return mat


## Atlas généré. Ancien style : une tuile unie (avec grain) par bloc, plus
## quelques tuiles spéciales ; le grain est tiré d'un RNG à seed fixe (l'image
## est toujours la même). Style mid-poly (`midpoly`) : voir _build_style_atlas.
static func build_atlas_image(midpoly := false) -> Image:
	if midpoly:
		return _build_style_atlas()
	var size := TILE_PX * ATLAS_TILES
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for id in Blocks.COUNT:
		var def := Blocks.get_def(id)
		_paint_tile(img, rng, base_tile(id), def["color"])
		if def.has("top_color"):
			_paint_tile(img, rng, top_tile(id), def["top_color"])
		if def.has("speckle"):
			_paint_speckles(img, rng, base_tile(id), def["speckle"])
		if def.has("frame"):
			_paint_frame(img, base_tile(id), def["frame"])
	# Côté de l'herbe : terre avec une bande d'herbe en haut.
	var grass := Blocks.get_def(Blocks.GRASS)
	_paint_tile(img, rng, TILE_GRASS_SIDE, grass["color"])
	_paint_rect(img, rng, TILE_GRASS_SIDE, grass["top_color"], 0, 4)
	# Écorce : base du tronc, rayée de bandes verticales plus sombres.
	var bark: Color = Blocks.get_def(Blocks.LOG)["color"]
	_paint_tile(img, rng, TILE_LOG_SIDE, bark)
	for px in range(0, TILE_PX, BARK_STRIPE_EVERY):
		for py in TILE_PX:
			img.set_pixel(TILE_LOG_SIDE.x * TILE_PX + px, TILE_LOG_SIDE.y * TILE_PX + py,
				bark.darkened(BARK_DARKEN * rng.randf_range(0.7, 1.0)))
	# Totem : bandes sculptées sombres, pour le reconnaître de loin (dessus
	# compris : sa tuile spéciale est la même).
	var totem_dark: Color = Blocks.get_def(Blocks.TOTEM)["color"].darkened(TOTEM_BAND_DARKEN)
	for band: Vector2i in TOTEM_BANDS:
		_paint_rect(img, rng, base_tile(Blocks.TOTEM), totem_dark, band.x, band.y)
	var totem_tile := img.get_region(Rect2i(base_tile(Blocks.TOTEM) * TILE_PX, Vector2i.ONE * TILE_PX))
	img.blit_rect(totem_tile, Rect2i(Vector2i.ZERO, Vector2i.ONE * TILE_PX), TILE_TOTEM_TOP * TILE_PX)
	return img


# --- Atlas du style mid-poly ----------------------------------------------------

## Atlas du style mid-poly : mêmes positions de tuiles, WS.STYLE_TILE_PX
## pixels par tuile, aplats sans grain. Les blocs naturels restent unis (le
## shader y peint les variations et, pour le minerai, les pierres) ; les blocs
## fabriqués ont un motif net fait de rectangles : planches, briques, pierre
## taillée, établi, lanterne, totem, feu de camp, verre ; le tronc a son écorce
## et ses cernes. Les icônes (BlockIcons) peignent leurs faces avec le même atlas.
static func _build_style_atlas() -> Image:
	var t := WS.STYLE_TILE_PX
	var img := Image.create(t * ATLAS_TILES, t * ATLAS_TILES, false, Image.FORMAT_RGBA8)
	for id in Blocks.COUNT:
		var def := Blocks.get_def(id)
		_fill(img, base_tile(id), Rect2i(0, 0, t, t), def["color"])
		if def.has("top_color"):
			_fill(img, top_tile(id), Rect2i(0, 0, t, t), def["top_color"])
	var grass := Blocks.get_def(Blocks.GRASS)
	_style_grass_side(img, TILE_GRASS_SIDE, grass["color"], grass["top_color"])
	var log_def := Blocks.get_def(Blocks.LOG)
	_style_bark(img, TILE_LOG_SIDE, log_def["color"])
	_style_rings(img, top_tile(Blocks.LOG), log_def["top_color"], log_def["color"])
	_style_planks(img, base_tile(Blocks.PLANKS), Blocks.get_def(Blocks.PLANKS)["color"])
	_style_bricks(img, base_tile(Blocks.BRICKS), Blocks.get_def(Blocks.BRICKS)["color"])
	var cut := Blocks.get_def(Blocks.CUT_STONE)
	_style_ashlar(img, base_tile(Blocks.CUT_STONE), cut["color"], cut["frame"])
	var bench := Blocks.get_def(Blocks.WORKBENCH)
	_style_bench_side(img, base_tile(Blocks.WORKBENCH), bench["color"], bench["frame"])
	_style_bench_top(img, top_tile(Blocks.WORKBENCH), bench["top_color"], bench["color"])
	var lantern := Blocks.get_def(Blocks.LANTERN)
	_style_lantern(img, base_tile(Blocks.LANTERN), lantern["color"], lantern["frame"])
	var totem: Color = Blocks.get_def(Blocks.TOTEM)["color"]
	_style_totem_side(img, base_tile(Blocks.TOTEM), totem)
	_style_totem_top(img, TILE_TOTEM_TOP, totem)
	var fire := Blocks.get_def(Blocks.CAMPFIRE)
	_style_fire_side(img, base_tile(Blocks.CAMPFIRE), fire["color"], fire["top_color"])
	_style_fire_top(img, top_tile(Blocks.CAMPFIRE), fire["top_color"])
	_style_glass(img, base_tile(Blocks.GLASS), Blocks.get_def(Blocks.GLASS)["color"])
	return img


## Rectangle `r` (pixels de la tuile, coupé au bord de la tuile) de la tuile
## `tile`, couleur unie.
static func _fill(img: Image, tile: Vector2i, r: Rect2i, color: Color) -> void:
	var inside := r.intersection(Rect2i(0, 0, WS.STYLE_TILE_PX, WS.STYLE_TILE_PX))
	if inside.has_area():
		img.fill_rect(Rect2i(tile * WS.STYLE_TILE_PX + inside.position, inside.size), color)


## Couleur éclaircie (tone > 0) ou assombrie (tone < 0).
static func _tone(color: Color, tone: float) -> Color:
	return color.lightened(tone) if tone >= 0.0 else color.darkened(-tone)


## Joints sur la dernière ligne et la dernière colonne de la tuile.
static func _edge_joints(img: Image, tile: Vector2i, color: Color) -> void:
	var t := WS.STYLE_TILE_PX
	_fill(img, tile, Rect2i(0, t - 1, t, 1), color)
	_fill(img, tile, Rect2i(t - 1, 0, 1, t), color)


## Côté de l'herbe : terre, bande d'herbe en haut (WS.STYLE_GRASS_BAND, celle
## du shader) qui retombe en quelques coulures.
static func _style_grass_side(img: Image, tile: Vector2i, dirt: Color, grass: Color) -> void:
	var t := WS.STYLE_TILE_PX
	var band := roundi(t * WS.STYLE_GRASS_BAND)
	_fill(img, tile, Rect2i(0, 0, t, t), dirt)
	_fill(img, tile, Rect2i(0, 0, t, band), grass)
	var quarter := t / 4
	_fill(img, tile, Rect2i(quarter / 2, band, quarter, quarter / 2), grass)
	_fill(img, tile, Rect2i(t - quarter * 2, band, quarter + quarter / 2, quarter / 4), grass)


## Écorce : côtes verticales, sillons sombres (un sur deux interrompu).
static func _style_bark(img: Image, tile: Vector2i, bark: Color) -> void:
	var t := WS.STYLE_TILE_PX
	_fill(img, tile, Rect2i(0, 0, t, t), bark)
	var groove := bark.darkened(BARK_DARKEN)
	var ridge := bark.lightened(STYLE_BARK_RIDGE_LIGHTEN)
	var i := 0
	for x in range(STYLE_BARK_EVERY / 2, t, STYLE_BARK_EVERY):
		var top := 0 if i % 2 == 0 else t / 4
		var length := t if i % 2 == 0 else t / 2
		_fill(img, tile, Rect2i(x, top, STYLE_BARK_GROOVE_PX, length), groove)
		_fill(img, tile, Rect2i(x + STYLE_BARK_GROOVE_PX, 0, 1, t), ridge)
		i += 1


## Bout du tronc : cernes carrés autour du cœur, écorce autour.
static func _style_rings(img: Image, tile: Vector2i, wood: Color, bark: Color) -> void:
	var t := WS.STYLE_TILE_PX
	_fill(img, tile, Rect2i(0, 0, t, t), bark)
	_fill(img, tile, Rect2i(STYLE_BARK_RIM_PX, STYLE_BARK_RIM_PX, t - 2 * STYLE_BARK_RIM_PX,
		t - 2 * STYLE_BARK_RIM_PX), wood)
	var ring := wood.darkened(STYLE_RING_DARKEN)
	for inset in range(STYLE_BARK_RIM_PX + STYLE_RING_EVERY, t / 2, STYLE_RING_EVERY):
		var side := t - 2 * inset
		_fill(img, tile, Rect2i(inset, inset, side, 1), ring)
		_fill(img, tile, Rect2i(inset, inset + side - 1, side, 1), ring)
		_fill(img, tile, Rect2i(inset, inset, 1, side), ring)
		_fill(img, tile, Rect2i(inset + side - 1, inset, 1, side), ring)


## Planches posées à plat : une teinte par planche, joints entre elles et
## joint de bout décalé d'une planche à l'autre.
static func _style_planks(img: Image, tile: Vector2i, wood: Color) -> void:
	var t := WS.STYLE_TILE_PX
	var joint := wood.darkened(STYLE_JOINT_DARKEN)
	var board := 0
	for y in range(0, t, STYLE_BOARD_PX):
		_fill(img, tile, Rect2i(0, y, t, STYLE_BOARD_PX), _tone(wood, STYLE_BOARD_TONES[board % STYLE_BOARD_TONES.size()]))
		_fill(img, tile, Rect2i(0, y + STYLE_BOARD_PX - 1, t, 1), joint)
		_fill(img, tile, Rect2i(STYLE_BOARD_BUTTS[board % STYLE_BOARD_BUTTS.size()], y, 1, STYLE_BOARD_PX), joint)
		board += 1
	_edge_joints(img, tile, joint)


## Appareil de briques : rangs décalés d'une demi-brique, une teinte par
## brique, mortier clair.
static func _style_bricks(img: Image, tile: Vector2i, brick: Color) -> void:
	var t := WS.STYLE_TILE_PX
	var mortar := brick.lightened(STYLE_MORTAR_LIGHTEN)
	var n := 0
	for y in range(0, t, STYLE_BRICK_COURSE_PX):
		var shift := 0 if (y / STYLE_BRICK_COURSE_PX) % 2 == 0 else STYLE_BRICK_PX / 2
		for x in range(-shift, t, STYLE_BRICK_PX):
			var r := Rect2i(x, y, STYLE_BRICK_PX, STYLE_BRICK_COURSE_PX).intersection(Rect2i(0, 0, t, t))
			_fill(img, tile, r, _tone(brick, STYLE_BRICK_TONES[n % STYLE_BRICK_TONES.size()]))
			_fill(img, tile, Rect2i(r.position.x, y + STYLE_BRICK_COURSE_PX - 1, r.size.x, 1), mortar)
			_fill(img, tile, Rect2i(r.end.x - 1, y, 1, STYLE_BRICK_COURSE_PX), mortar)
			n += 1
	_edge_joints(img, tile, mortar)


## Pierre taillée : grandes pierres en rangs décalés, chacune chanfreinée
## (arête claire en haut à gauche, sombre en bas à droite), joints sombres.
static func _style_ashlar(img: Image, tile: Vector2i, stone: Color, joint: Color) -> void:
	var t := WS.STYLE_TILE_PX
	for y in range(0, t, STYLE_ASHLAR_COURSE_PX):
		var shift := 0 if (y / STYLE_ASHLAR_COURSE_PX) % 2 == 0 else STYLE_ASHLAR_PX / 2
		for x in range(-shift, t, STYLE_ASHLAR_PX):
			var r := Rect2i(x, y, STYLE_ASHLAR_PX, STYLE_ASHLAR_COURSE_PX).intersection(Rect2i(0, 0, t, t))
			_fill(img, tile, r, stone)
			_fill(img, tile, Rect2i(r.position.x, r.position.y, r.size.x, 1), stone.lightened(STYLE_CHAMFER_LIGHT))
			_fill(img, tile, Rect2i(r.position.x, r.position.y, 1, r.size.y), stone.lightened(STYLE_CHAMFER_LIGHT))
			_fill(img, tile, Rect2i(r.position.x, r.end.y - 2, r.size.x, 1), stone.darkened(STYLE_CHAMFER_DARK))
			_fill(img, tile, Rect2i(r.end.x - 2, r.position.y, 1, r.size.y), stone.darkened(STYLE_CHAMFER_DARK))
			_fill(img, tile, Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), joint)
			_fill(img, tile, Rect2i(r.end.x - 1, r.position.y, 1, r.size.y), joint)


## Côté de l'établi : une table (pieds et ceinture sombres) et son tiroir.
static func _style_bench_side(img: Image, tile: Vector2i, wood: Color, dark: Color) -> void:
	var t := WS.STYLE_TILE_PX
	_style_planks(img, tile, wood)
	_fill(img, tile, Rect2i(0, 0, t, STYLE_BENCH_APRON_PX), dark)
	_fill(img, tile, Rect2i(0, 0, STYLE_BENCH_LEG_PX, t), dark)
	_fill(img, tile, Rect2i(t - STYLE_BENCH_LEG_PX, 0, STYLE_BENCH_LEG_PX, t), dark)
	var drawer := Rect2i(t / 4 + 2, STYLE_BENCH_APRON_PX + 3, t / 2 - 4, t / 4)
	_fill(img, tile, drawer, wood.darkened(STYLE_BENCH_DRAWER_DARKEN))
	_fill(img, tile, Rect2i(drawer.get_center().x - 2, drawer.get_center().y - 1, 4, 2), dark)


## Plateau de l'établi : liseré clair, deux planches, un marteau et une équerre.
static func _style_bench_top(img: Image, tile: Vector2i, top: Color, handle: Color) -> void:
	var t := WS.STYLE_TILE_PX
	_fill(img, tile, Rect2i(0, 0, t, t), top.lightened(STYLE_BENCH_RIM_LIGHTEN))
	_fill(img, tile, Rect2i(2, 2, t - 4, t - 4), top)
	_fill(img, tile, Rect2i(2, t / 2, t - 4, 1), top.darkened(STYLE_JOINT_DARKEN))
	var metal: Color = Blocks.get_def(Blocks.STONE)["color"]
	# Marteau : manche clair, tête de pierre.
	_fill(img, tile, Rect2i(8, 9, 3, 16), handle)
	_fill(img, tile, Rect2i(5, 6, 9, 5), metal)
	# Équerre.
	_fill(img, tile, Rect2i(18, 22, 9, 3), metal.lightened(STYLE_BENCH_RIM_LIGHTEN))
	_fill(img, tile, Rect2i(24, 8, 3, 17), metal.lightened(STYLE_BENCH_RIM_LIGHTEN))


## Lanterne : chapeau, socle et montants sombres, trois vitres lumineuses,
## flamme claire au milieu.
static func _style_lantern(img: Image, tile: Vector2i, glow: Color, frame: Color) -> void:
	var t := WS.STYLE_TILE_PX
	var c := STYLE_LANTERN_CAP_PX
	var p := STYLE_LANTERN_POST_PX
	_fill(img, tile, Rect2i(0, 0, t, t), frame)
	_fill(img, tile, Rect2i(p, c, t - 2 * p, t - 2 * c), glow)
	_fill(img, tile, Rect2i(t / 2 - 4, t / 2 - 6, 8, 12), glow.lightened(STYLE_FLAME_LIGHTEN))
	_fill(img, tile, Rect2i(t / 2 - 2, t / 2 - 9, 4, 3), glow.lightened(STYLE_FLAME_LIGHTEN))
	_fill(img, tile, Rect2i(t / 2 - 8, c, 2, t - 2 * c), frame)
	_fill(img, tile, Rect2i(t / 2 + 6, c, 2, t - 2 * c), frame)


## Côté du totem : bandes sculptées en haut et en bas, un visage entre elles.
static func _style_totem_side(img: Image, tile: Vector2i, wood: Color) -> void:
	var t := WS.STYLE_TILE_PX
	var dark := wood.darkened(TOTEM_BAND_DARKEN)
	var b := STYLE_TOTEM_BAND_PX
	_fill(img, tile, Rect2i(0, 0, t, t), wood)
	_fill(img, tile, Rect2i(0, 0, t, b), dark)
	_fill(img, tile, Rect2i(0, t - b, t, b), dark)
	_fill(img, tile, Rect2i(0, b + 2, t, 1), wood.lightened(STYLE_TOTEM_CAP_LIGHTEN))
	_fill(img, tile, Rect2i(7, 9, 6, 5), dark) # yeux
	_fill(img, tile, Rect2i(19, 9, 6, 5), dark)
	_fill(img, tile, Rect2i(14, 13, 4, 7), wood.darkened(STYLE_TOTEM_NOSE_DARKEN)) # nez
	_fill(img, tile, Rect2i(9, 22, 14, 3), dark) # bouche


## Dessus du totem : bord sculpté sombre, plateau clair, cœur sombre.
static func _style_totem_top(img: Image, tile: Vector2i, wood: Color) -> void:
	var t := WS.STYLE_TILE_PX
	var b := STYLE_TOTEM_BAND_PX
	_fill(img, tile, Rect2i(0, 0, t, t), wood.darkened(TOTEM_BAND_DARKEN))
	_fill(img, tile, Rect2i(b, b, t - 2 * b, t - 2 * b), wood)
	_fill(img, tile, Rect2i(t / 2 - b, t / 2 - b, 2 * b, 2 * b), wood.lightened(STYLE_TOTEM_CAP_LIGHTEN))


## Côté du feu de camp : flammes sur fond de suie, une bûche, des pierres.
static func _style_fire_side(img: Image, tile: Vector2i, wood: Color, flame: Color) -> void:
	var t := WS.STYLE_TILE_PX
	var stone: Color = Blocks.get_def(Blocks.STONE)["color"]
	var bark: Color = Blocks.get_def(Blocks.LOG)["color"]
	var core := flame.lightened(STYLE_FIRE_CORE_LIGHTEN)
	_fill(img, tile, Rect2i(0, 0, t, t), wood.darkened(STYLE_FIRE_SOOT_DARKEN))
	# Trois langues de flamme (base large, pointe étroite), cœur clair.
	for tongue: Rect2i in [Rect2i(4, 8, 8, 8), Rect2i(12, 5, 8, 11), Rect2i(20, 9, 8, 7)]:
		_fill(img, tile, tongue, flame)
		_fill(img, tile, Rect2i(tongue.position.x + 2, tongue.position.y - 4, 4, 4), flame)
		_fill(img, tile, Rect2i(tongue.position.x + 2, tongue.position.y + 4, 4, tongue.size.y - 4), core)
	# Bûche (bouts clairs) puis pierres.
	_fill(img, tile, Rect2i(0, 16, t, 8), bark)
	var end_wood: Color = Blocks.get_def(Blocks.LOG)["top_color"]
	_fill(img, tile, Rect2i(2, 17, 6, 6), end_wood)
	_fill(img, tile, Rect2i(t - 8, 17, 6, 6), end_wood)
	for i in 4:
		var r := Rect2i(i * t / 4, 24, t / 4, t - 24)
		_fill(img, tile, r, stone if i % 2 == 0 else stone.darkened(STYLE_CHAMFER_DARK))
		_fill(img, tile, Rect2i(r.end.x - 1, r.position.y, 1, r.size.y), stone.darkened(STYLE_JOINT_DARKEN))


## Dessus du feu de camp : cercle de pierres, braises, bûches en croix,
## flamme au centre.
static func _style_fire_top(img: Image, tile: Vector2i, flame: Color) -> void:
	var t := WS.STYLE_TILE_PX
	var stone: Color = Blocks.get_def(Blocks.STONE)["color"]
	var bark: Color = Blocks.get_def(Blocks.LOG)["color"]
	_fill(img, tile, Rect2i(0, 0, t, t), stone)
	for i in 4:
		_fill(img, tile, Rect2i(i * t / 4 + t / 4 - 1, 0, 1, 4), stone.darkened(STYLE_JOINT_DARKEN))
		_fill(img, tile, Rect2i(i * t / 4 + t / 4 - 1, t - 4, 1, 4), stone.darkened(STYLE_JOINT_DARKEN))
	_fill(img, tile, Rect2i(4, 4, t - 8, t - 8), flame.darkened(STYLE_EMBER_DARKEN))
	_fill(img, tile, Rect2i(6, t / 2 - 3, t - 12, 6), bark)
	_fill(img, tile, Rect2i(t / 2 - 3, 6, 6, t - 12), bark)
	_fill(img, tile, Rect2i(t / 2 - 6, t / 2 - 6, 12, 12), flame)
	_fill(img, tile, Rect2i(t / 2 - 3, t / 2 - 3, 6, 6), flame.lightened(STYLE_FIRE_CORE_LIGHTEN))


## Verre : presque clair, cadre clair et opaque, reflet en équerre dans deux
## coins opposés.
static func _style_glass(img: Image, tile: Vector2i, glass: Color) -> void:
	var t := WS.STYLE_TILE_PX
	var f := STYLE_GLASS_FRAME_PX
	var frame := glass.lightened(STYLE_GLASS_FRAME_LIGHTEN)
	frame.a = STYLE_GLASS_FRAME_ALPHA
	var glint := Color(1.0, 1.0, 1.0, STYLE_GLASS_GLINT_ALPHA)
	var fill := glass
	fill.a = STYLE_GLASS_FILL_ALPHA
	_fill(img, tile, Rect2i(0, 0, t, t), frame)
	_fill(img, tile, Rect2i(f, f, t - 2 * f, t - 2 * f), fill)
	_fill(img, tile, Rect2i(5, 5, 8, 2), glint)
	_fill(img, tile, Rect2i(5, 5, 2, 8), glint)
	_fill(img, tile, Rect2i(t - 13, t - 7, 8, 2), glint)
	_fill(img, tile, Rect2i(t - 7, t - 13, 2, 8), glint)


static func _paint_tile(img: Image, rng: RandomNumberGenerator, tile: Vector2i, color: Color) -> void:
	_paint_rect(img, rng, tile, color, 0, TILE_PX)


## Taches carrées de SPECKLE_SIZE pixels, placées au hasard (RNG à seed fixe).
static func _paint_speckles(img: Image, rng: RandomNumberGenerator, tile: Vector2i, color: Color) -> void:
	for i in SPECKLE_COUNT:
		var sx := rng.randi_range(0, TILE_PX - SPECKLE_SIZE)
		var sy := rng.randi_range(0, TILE_PX - SPECKLE_SIZE)
		for py in SPECKLE_SIZE:
			for px in SPECKLE_SIZE:
				img.set_pixel(tile.x * TILE_PX + sx + px, tile.y * TILE_PX + sy + py, color)


## Bordure de FRAME_PX pixels tout autour de la tuile.
static func _paint_frame(img: Image, tile: Vector2i, color: Color) -> void:
	for py in TILE_PX:
		for px in TILE_PX:
			if px < FRAME_PX or py < FRAME_PX or px >= TILE_PX - FRAME_PX or py >= TILE_PX - FRAME_PX:
				img.set_pixel(tile.x * TILE_PX + px, tile.y * TILE_PX + py, color)


static func _paint_rect(img: Image, rng: RandomNumberGenerator, tile: Vector2i, color: Color,
		row_from: int, row_to: int) -> void:
	var ox := tile.x * TILE_PX
	var oy := tile.y * TILE_PX
	for py in range(row_from, row_to):
		for px in TILE_PX:
			var k := 1.0 + rng.randf_range(-0.06, 0.06)
			var c := Color(color.r * k, color.g * k, color.b * k, color.a)
			img.set_pixel(ox + px, oy + py, c)
