class_name MidPolyStyle
extends RefCounted
## Style visuel mid-poly (jalon 7, approche C) : matériaux du terrain, de
## l'eau et des éléments décoratifs, passe d'arêtes à l'écran, lumière.
##
## Tout est visuel : rien ici n'est lu par le serveur ni par la génération.
## Activé par WS.MIDPOLY_STYLE (sinon BlockLibrary garde l'ancien style).

const TERRAIN_SHADER := preload("res://client/midpoly/terrain.gdshader")
const LEAVES_SHADER := preload("res://client/midpoly/terrain_leaves.gdshader")
const WATER_SHADER := preload("res://client/midpoly/water.gdshader")
const PROPS_SHADER := preload("res://client/midpoly/props.gdshader")
const EDGE_SHADER := preload("res://client/midpoly/edge_overlay.gdshader")

## Sortes de tuiles (canal b de la texture des paramètres, voir terrain.gdshader).
const KIND_PLAIN := 0
const KIND_GRASS_SIDE := 1
const KIND_ROCK := 2
const KIND_LEAVES := 3
const KIND_MUD := 4
const KIND_SAND := 5

## Blocs dont le motif de l'atlas est gardé (sinon : couleur unie, le grain
## de l'ancien style disparaît). Sans motif, on les confondrait (charbon et
## pierre, établi et planches, pierre taillée et pierre…).
const PATTERNED: Array[int] = [Blocks.COAL_ORE, Blocks.WORKBENCH, Blocks.CUT_STONE, Blocks.LANTERN,
	Blocks.TOTEM, Blocks.LOG]
## Blocs construits : biseau simulé sur chaque bloc, moins de variations.
const BUILT: Array[int] = [Blocks.PLANKS, Blocks.TOTEM, Blocks.WORKBENCH, Blocks.GLASS, Blocks.BRICKS,
	Blocks.CUT_STONE, Blocks.LANTERN, Blocks.CAMPFIRE]
## Roche : strates sur les côtés.
const ROCKY: Array[int] = [Blocks.STONE, Blocks.COAL_ORE, Blocks.CLAY]
## Biseau des blocs construits (0,5 à 1 : toutes les faces) et, plus léger
## (moins de 0,5 : côtés seulement), du relief.
const BEVEL_BUILT := 1.0
const BEVEL_NATURAL_LIGHT := 0.3

static var _noise_texture: Texture2D
static var _wave_textures: Array[Texture2D] = []
static var _props_material: ShaderMaterial
## Matériau du feuillage (effacé près du joueur), si les éléments décoratifs
## sont actifs : SurfaceProps y règle le centre de la zone effacée.
static var leaves_material: ShaderMaterial


## Texture de bruit partagée, sans couture, calculée tout de suite (pas de
## NoiseTexture2D, qui se calcule dans un thread et arrive plus tard).
static func noise_texture() -> Texture2D:
	if _noise_texture == null:
		var noise := FastNoiseLite.new()
		noise.seed = WS.STYLE_NOISE_SEED
		noise.frequency = WS.STYLE_NOISE_FREQUENCY
		noise.fractal_octaves = WS.STYLE_NOISE_OCTAVES
		var img := noise.get_seamless_image(WS.STYLE_NOISE_SIZE, WS.STYLE_NOISE_SIZE)
		img.convert(Image.FORMAT_L8)
		img.generate_mipmaps()
		_noise_texture = ImageTexture.create_from_image(img)
	return _noise_texture


## Deux cartes de normales de vaguelettes (graines différentes).
static func wave_textures() -> Array[Texture2D]:
	if _wave_textures.is_empty():
		for i in 2:
			var noise := FastNoiseLite.new()
			noise.seed = WS.STYLE_NOISE_SEED + 1 + i
			noise.frequency = WS.STYLE_NOISE_FREQUENCY * 2.0
			noise.fractal_octaves = WS.STYLE_NOISE_OCTAVES
			var img := noise.get_seamless_image(WS.STYLE_NOISE_SIZE, WS.STYLE_NOISE_SIZE)
			img.convert(Image.FORMAT_RGBA8)
			img.bump_map_to_normal_map(WS.WATER_BUMP_SCALE)
			img.generate_mipmaps()
			_wave_textures.append(ImageTexture.create_from_image(img))
	return _wave_textures


## Paramètres par tuile de l'atlas (une texel par tuile), lus par terrain.gdshader.
static func build_tile_params() -> Image:
	var n := BlockLibrary.ATLAS_TILES
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(_params(false, 0.0, KIND_PLAIN, WS.STYLE_VARIATION_NATURAL))
	for id in range(1, Blocks.COUNT):
		var built := BUILT.has(id)
		var variation := WS.STYLE_VARIATION_BUILT if built else WS.STYLE_VARIATION_NATURAL
		if id == Blocks.SNOW:
			variation = WS.STYLE_VARIATION_SNOW
		var bevel := BEVEL_BUILT if built else BEVEL_NATURAL_LIGHT
		var kind := KIND_PLAIN
		if ROCKY.has(id):
			kind = KIND_ROCK
		elif id == Blocks.LEAVES:
			kind = KIND_LEAVES
		elif id == Blocks.MUD:
			kind = KIND_MUD
		elif id == Blocks.SAND:
			kind = KIND_SAND
		var c := _params(PATTERNED.has(id), bevel, kind, variation)
		for t: Vector2i in [BlockLibrary.base_tile(id), BlockLibrary.top_tile(id), BlockLibrary.side_tile(id)]:
			img.set_pixelv(t, c)
	img.set_pixelv(BlockLibrary.TILE_GRASS_SIDE, _params(false, BEVEL_NATURAL_LIGHT, KIND_GRASS_SIDE, WS.STYLE_VARIATION_NATURAL))
	img.set_pixelv(BlockLibrary.TILE_LOG_SIDE, _params(true, BEVEL_NATURAL_LIGHT, KIND_PLAIN, WS.STYLE_VARIATION_NATURAL))
	return img


static func _params(patterned: bool, bevel: float, kind: int, variation: float) -> Color:
	return Color(1.0 if patterned else 0.0, bevel, kind / 255.0, variation)


## Matériau des blocs opaques (emissive : brille la nuit, comme l'ancien
## matériau émissif ; model_space : motif attaché au maillage, pour le radeau).
static func terrain_material(atlas: Texture2D, params: Texture2D, emissive: bool, model_space: bool,
		leaves: bool = false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = LEAVES_SHADER if leaves else TERRAIN_SHADER
	if leaves:
		# Rien d'effacé tant que SurfaceProps n'a pas placé le joueur.
		mat.set_shader_parameter("hide_center", Vector3.ONE * -WS.WORLD_SIZE)
		mat.set_shader_parameter("hide_distance", WS.LEAF_HIDE_DISTANCE)
		mat.set_shader_parameter("hide_fade", WS.LEAF_HIDE_FADE)
		leaves_material = mat
	mat.set_shader_parameter("atlas", atlas)
	mat.set_shader_parameter("tile_params", params)
	mat.set_shader_parameter("variation_noise", noise_texture())
	mat.set_shader_parameter("atlas_tiles", float(BlockLibrary.ATLAS_TILES))
	mat.set_shader_parameter("large_scale", WS.STYLE_LARGE_SCALE)
	mat.set_shader_parameter("small_scale", WS.STYLE_SMALL_SCALE)
	mat.set_shader_parameter("value_variation", WS.STYLE_VALUE_VARIATION)
	mat.set_shader_parameter("hue_variation", WS.STYLE_HUE_VARIATION)
	mat.set_shader_parameter("warm_tint", WS.STYLE_WARM_TINT)
	mat.set_shader_parameter("cool_tint", WS.STYLE_COOL_TINT)
	mat.set_shader_parameter("grass_band", WS.STYLE_GRASS_BAND)
	mat.set_shader_parameter("grass_wave", WS.STYLE_GRASS_WAVE)
	mat.set_shader_parameter("grass_wave_scale", WS.STYLE_GRASS_WAVE_SCALE)
	mat.set_shader_parameter("strata_scale", WS.STYLE_STRATA_SCALE)
	mat.set_shader_parameter("strata_strength", WS.STYLE_STRATA_STRENGTH)
	mat.set_shader_parameter("leaf_scale", WS.STYLE_LEAF_SCALE)
	mat.set_shader_parameter("leaf_strength", WS.STYLE_LEAF_STRENGTH)
	mat.set_shader_parameter("ripple_frequency", WS.STYLE_RIPPLE_FREQUENCY)
	mat.set_shader_parameter("ripple_strength", WS.STYLE_RIPPLE_STRENGTH)
	mat.set_shader_parameter("wet_scale", WS.STYLE_WET_SCALE)
	mat.set_shader_parameter("wet_threshold", WS.STYLE_WET_THRESHOLD)
	mat.set_shader_parameter("wet_darken", WS.STYLE_WET_DARKEN)
	mat.set_shader_parameter("wet_roughness", WS.STYLE_WET_ROUGHNESS)
	mat.set_shader_parameter("bevel_width", WS.STYLE_BEVEL_WIDTH)
	mat.set_shader_parameter("bevel_tilt", WS.STYLE_BEVEL_TILT)
	mat.set_shader_parameter("ao_strength", WS.STYLE_AO_STRENGTH)
	mat.set_shader_parameter("roughness_value", WS.STYLE_ROUGHNESS)
	mat.set_shader_parameter("specular_value", WS.STYLE_SPECULAR)
	mat.set_shader_parameter("emission_energy", WS.EMISSIVE_ENERGY if emissive else 0.0)
	mat.set_shader_parameter("use_model_space", model_space)
	return mat


## Vrai si le matériau (ancien ou mid-poly) brille dans le noir.
static func material_glows(mat: Material) -> bool:
	if mat is StandardMaterial3D:
		return (mat as StandardMaterial3D).emission_enabled
	if mat is ShaderMaterial:
		return float((mat as ShaderMaterial).get_shader_parameter("emission_energy")) > 0.0
	return false


## Copie d'un matériau de terrain dont le motif suit le maillage (structures
## mobiles : sinon les taches glisseraient sur le radeau qui avance).
static func model_space_copy(mat: Material) -> Material:
	if mat is ShaderMaterial and ((mat as ShaderMaterial).shader == TERRAIN_SHADER
			or (mat as ShaderMaterial).shader == LEAVES_SHADER):
		var copy := mat.duplicate() as ShaderMaterial
		copy.set_shader_parameter("use_model_space", true)
		if copy.shader == LEAVES_SHADER:
			copy.shader = TERRAIN_SHADER # pas d'effacement sur un radeau
		return copy
	return mat


static func water_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	var waves := wave_textures()
	mat.set_shader_parameter("wave_normal_a", waves[0])
	mat.set_shader_parameter("wave_normal_b", waves[1])
	mat.set_shader_parameter("variation_noise", noise_texture())
	mat.set_shader_parameter("shallow_color", WS.WATER_SHALLOW_COLOR)
	mat.set_shader_parameter("deep_color", WS.WATER_DEEP_COLOR)
	mat.set_shader_parameter("foam_color", WS.WATER_FOAM_COLOR)
	mat.set_shader_parameter("shallow_alpha", WS.WATER_SHALLOW_ALPHA)
	mat.set_shader_parameter("deep_alpha", WS.WATER_DEEP_ALPHA)
	mat.set_shader_parameter("depth_fade", WS.WATER_DEPTH_FADE)
	mat.set_shader_parameter("foam_width", WS.WATER_FOAM_WIDTH)
	mat.set_shader_parameter("wave_scale", WS.WATER_WAVE_SCALE)
	mat.set_shader_parameter("wave_speed", WS.WATER_WAVE_SPEED)
	mat.set_shader_parameter("normal_strength", WS.WATER_NORMAL_STRENGTH)
	mat.set_shader_parameter("swell_height", WS.WATER_SWELL_HEIGHT)
	mat.set_shader_parameter("swell_scale", WS.WATER_SWELL_SCALE)
	mat.set_shader_parameter("swell_speed", WS.WATER_SWELL_SPEED)
	mat.set_shader_parameter("fresnel_power", WS.WATER_FRESNEL_POWER)
	mat.set_shader_parameter("roughness_value", WS.WATER_ROUGHNESS)
	mat.set_shader_parameter("specular_value", WS.WATER_SPECULAR)
	return mat


## Matériau partagé des éléments décoratifs.
static func props_material() -> ShaderMaterial:
	if _props_material == null:
		var mat := ShaderMaterial.new()
		mat.shader = PROPS_SHADER
		mat.set_shader_parameter("variation_noise", noise_texture())
		mat.set_shader_parameter("large_scale", WS.STYLE_LARGE_SCALE)
		mat.set_shader_parameter("hue_variation", WS.PROPS_HUE_VARIATION)
		mat.set_shader_parameter("warm_tint", WS.STYLE_WARM_TINT)
		mat.set_shader_parameter("cool_tint", WS.STYLE_COOL_TINT)
		mat.set_shader_parameter("sway_amount", WS.PROPS_SWAY_AMOUNT)
		mat.set_shader_parameter("sway_speed", WS.PROPS_SWAY_SPEED)
		mat.set_shader_parameter("sway_scale", WS.PROPS_SWAY_SCALE)
		mat.set_shader_parameter("roughness_value", WS.STYLE_ROUGHNESS)
		mat.set_shader_parameter("specular_value", WS.PROPS_SPECULAR)
		mat.set_shader_parameter("up_normal_blend", WS.PROPS_UP_NORMAL_BLEND)
		_props_material = mat
	return _props_material


## Quad plein écran (enfant de la caméra) qui souligne les arêtes du relief.
static func make_edge_overlay() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = EDGE_SHADER
	mat.render_priority = Material.RENDER_PRIORITY_MAX
	mat.set_shader_parameter("edge_width", WS.EDGE_WIDTH)
	mat.set_shader_parameter("max_pixels", WS.EDGE_MAX_PIXELS)
	mat.set_shader_parameter("convex_light", WS.EDGE_CONVEX_LIGHT)
	mat.set_shader_parameter("concave_dark", WS.EDGE_CONCAVE_DARK)
	mat.set_shader_parameter("normal_threshold", WS.EDGE_NORMAL_THRESHOLD)
	mat.set_shader_parameter("fade_distance", WS.EDGE_FADE_DISTANCE)
	mat.set_shader_parameter("water_level", float(WS.SEA_LEVEL))
	mat.set_shader_parameter("underwater_factor", WS.EDGE_UNDERWATER_FACTOR)
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "AretesMidPoly"
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Jamais écarté par le tri de visibilité : il couvre tout l'écran.
	mi.extra_cull_margin = 16384.0
	mi.position = Vector3(0.0, 0.0, -1.0)
	return mi


## Réglages de lumière du style : occlusion d'écran, lueur, ombres douces.
static func apply_environment(env: Environment, sun: DirectionalLight3D) -> void:
	env.ssao_enabled = true
	env.ssao_radius = WS.MIDPOLY_SSAO_RADIUS
	env.ssao_intensity = WS.MIDPOLY_SSAO_INTENSITY
	env.glow_enabled = true
	env.glow_hdr_threshold = WS.MIDPOLY_GLOW_THRESHOLD
	env.glow_intensity = WS.MIDPOLY_GLOW_INTENSITY
	env.tonemap_exposure = WS.MIDPOLY_EXPOSURE
	if sun != null:
		sun.shadow_blur = WS.MIDPOLY_SHADOW_BLUR
