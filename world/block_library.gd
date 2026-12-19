class_name BlockLibrary
extends RefCounted
## Construit, à partir de core/blocks.gd, la VoxelBlockyLibrary utilisée par le
## mesher de Voxel Tools, ainsi qu'un atlas de textures généré par code.
##
## Style visuel provisoire : couleurs unies avec un léger grain. Pour passer à
## des textures pixel 16 × 16, il suffira de remplacer build_atlas_image() par
## le chargement d'une image (mêmes positions de tuiles).

const TILE_PX := 16
const ATLAS_TILES := 16 # l'atlas fait 16 × 16 tuiles

## Bandes sombres du totem (lignes de pixels [début, fin[ dans sa tuile).
const TOTEM_BANDS: Array[Vector2i] = [Vector2i(2, 4), Vector2i(7, 9), Vector2i(12, 14)]
const TOTEM_BAND_DARKEN := 0.45

## Tuiles spéciales (au-delà des couleurs de base, une par bloc).
const TILE_GRASS_SIDE := Vector2i(0, 1)


## Tuile de base d'un bloc : ligne 0, colonne = id du bloc.
static func base_tile(block_id: int) -> Vector2i:
	return Vector2i(block_id, 0)


## Tuile du dessus (couleur top_color), ligne 2.
static func top_tile(block_id: int) -> Vector2i:
	return Vector2i(block_id, 2)


static var _shared_library: VoxelBlockyLibrary
static var _shared_materials: Array[Material] = []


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


static func build_library() -> VoxelBlockyLibrary:
	var atlas := ImageTexture.create_from_image(build_atlas_image())
	var opaque := _make_material(atlas, false)
	var transparent := _make_material(atlas, true)

	var lib := VoxelBlockyLibrary.new()
	var models: Array[VoxelBlockyModel] = []
	for id in Blocks.COUNT:
		models.append(_make_model(id, opaque, transparent))
	lib.models = models
	lib.bake()
	return lib


static func _make_model(id: int, opaque: Material, transparent: Material) -> VoxelBlockyModel:
	if id == Blocks.AIR:
		return VoxelBlockyModelEmpty.new()
	var def := Blocks.get_def(id)
	var cube := VoxelBlockyModelCube.new()
	cube.resource_name = def["key"]
	cube.atlas_size_in_tiles = Vector2i(ATLAS_TILES, ATLAS_TILES)
	for side in VoxelBlockyModel.SIDE_COUNT:
		cube.set_tile(side, base_tile(id))
	if def.has("top_color"):
		cube.set_tile(VoxelBlockyModel.SIDE_POSITIVE_Y, top_tile(id))
		for side in [VoxelBlockyModel.SIDE_NEGATIVE_X, VoxelBlockyModel.SIDE_POSITIVE_X,
				VoxelBlockyModel.SIDE_NEGATIVE_Z, VoxelBlockyModel.SIDE_POSITIVE_Z]:
			cube.set_tile(side, TILE_GRASS_SIDE)
	if def["transparent"]:
		cube.set_material_override(0, transparent)
		cube.transparency_index = 1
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
	# Côté de l'herbe : terre avec une bande d'herbe en haut.
	var grass := Blocks.get_def(Blocks.GRASS)
	_paint_tile(img, rng, TILE_GRASS_SIDE, grass["color"])
	_paint_rect(img, rng, TILE_GRASS_SIDE, grass["top_color"], 0, 4)
	# Totem : bandes sculptées sombres, pour le reconnaître de loin.
	var totem_dark: Color = Blocks.get_def(Blocks.TOTEM)["color"].darkened(TOTEM_BAND_DARKEN)
	for band: Vector2i in TOTEM_BANDS:
		_paint_rect(img, rng, base_tile(Blocks.TOTEM), totem_dark, band.x, band.y)
	return img


static func _paint_tile(img: Image, rng: RandomNumberGenerator, tile: Vector2i, color: Color) -> void:
	_paint_rect(img, rng, tile, color, 0, TILE_PX)


static func _paint_rect(img: Image, rng: RandomNumberGenerator, tile: Vector2i, color: Color,
		row_from: int, row_to: int) -> void:
	var ox := tile.x * TILE_PX
	var oy := tile.y * TILE_PX
	for py in range(row_from, row_to):
		for px in TILE_PX:
			var k := 1.0 + rng.randf_range(-0.06, 0.06)
			var c := Color(color.r * k, color.g * k, color.b * k, color.a)
			img.set_pixel(ox + px, oy + py, c)
