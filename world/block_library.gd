class_name BlockLibrary
extends RefCounted
## Construit, à partir de core/blocks.gd, la VoxelBlockyLibrary utilisée par le
## mesher de Voxel Tools, ainsi qu'un atlas de textures généré par code.
##
## Ancien style : couleurs unies avec un léger grain. Style mid-poly (jalon 7,
## WS.MIDPOLY_STYLE) : mêmes tuiles, peintes par les shaders de client/midpoly/
## (couleur unie de la tuile, variations dans l'espace du monde, eau animée,
## feuillage remplacé près du joueur par des boules décoratives).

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
	var atlas := ImageTexture.create_from_image(build_atlas_image())
	var transparent := _make_material(atlas, true)
	var opaque: Material
	var emissive: Material
	var light: Material
	var water: Material = transparent
	var leaves: Material = null
	if WS.MIDPOLY_STYLE:
		# Style mid-poly (jalon 7) : mêmes tuiles, autre peinture.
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
		var own_opaque: Material = leaves if id == Blocks.LEAVES and leaves != null else opaque
		# Blocs qui éclairent (lanterne, feu de camp) : leur propre matériau (halo).
		var own_emissive := light if not Blocks.light_of(id).is_empty() else emissive
		models.append(_make_model(id, own_opaque, transparent if id != Blocks.WATER else water, own_emissive))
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
	for side in VoxelBlockyModel.SIDE_COUNT:
		cube.set_tile(side, base_tile(id))
	for side in [VoxelBlockyModel.SIDE_NEGATIVE_X, VoxelBlockyModel.SIDE_POSITIVE_X,
			VoxelBlockyModel.SIDE_NEGATIVE_Z, VoxelBlockyModel.SIDE_POSITIVE_Z]:
		cube.set_tile(side, side_tile(id))
	if def.has("top_color"):
		cube.set_tile(VoxelBlockyModel.SIDE_POSITIVE_Y, top_tile(id))
		if id == Blocks.LOG: # les cernes, aux deux bouts
			cube.set_tile(VoxelBlockyModel.SIDE_NEGATIVE_Y, top_tile(id))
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


## Atlas généré : une tuile unie (avec grain) par bloc, plus quelques tuiles
## spéciales. Le grain est tiré d'un RNG à seed fixe : l'image est toujours la même.
static func build_atlas_image() -> Image:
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
	# Totem : bandes sculptées sombres, pour le reconnaître de loin.
	var totem_dark: Color = Blocks.get_def(Blocks.TOTEM)["color"].darkened(TOTEM_BAND_DARKEN)
	for band: Vector2i in TOTEM_BANDS:
		_paint_rect(img, rng, base_tile(Blocks.TOTEM), totem_dark, band.x, band.y)
	return img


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
