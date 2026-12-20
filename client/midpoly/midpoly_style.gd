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
const HALO_SHADER := preload("res://client/midpoly/halo.gdshader")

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
static var _props_material: ShaderMaterial
static var _halo_material: ShaderMaterial
## Matériau du feuillage (effacé près du joueur), si les éléments décoratifs
## sont actifs : SurfaceProps y règle le centre de la zone effacée.
static var leaves_material: ShaderMaterial
## Paramètres qui suivent le jour et la nuit : [matériau, paramètre, valeur
## de jour, valeur de nuit] (nombres ou couleurs, voir set_night_factor).
## Remplie une fois par matériau partagé (BlockLibrary garde les siens).
static var _night_params: Array = []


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


## Matériau des blocs opaques (emission : énergie d'émission, 0 pour un bloc
## qui ne brille pas ; model_space : motif attaché au maillage, pour le
## radeau ; saturation : 1 pour la couleur de l'atlas, moins pour l'éteindre).
static func terrain_material(atlas: Texture2D, params: Texture2D, emission: float, model_space: bool,
		leaves: bool = false, saturation: float = 1.0) -> ShaderMaterial:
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
	# La nuit, les flaques reflètent le ciel : plus d'assombrissement.
	_night_params.append([mat, "wet_darken", WS.STYLE_WET_DARKEN, WS.STYLE_WET_DARKEN_NIGHT])
	mat.set_shader_parameter("mud_lighten", WS.STYLE_MUD_LIGHTEN)
	mat.set_shader_parameter("wet_roughness", WS.STYLE_WET_ROUGHNESS)
	mat.set_shader_parameter("bevel_width", WS.STYLE_BEVEL_WIDTH)
	mat.set_shader_parameter("bevel_tilt", WS.STYLE_BEVEL_TILT)
	mat.set_shader_parameter("ao_strength", WS.STYLE_AO_STRENGTH)
	mat.set_shader_parameter("roughness_value", WS.STYLE_ROUGHNESS)
	mat.set_shader_parameter("specular_value", WS.STYLE_SPECULAR)
	mat.set_shader_parameter("emission_energy", emission)
	mat.set_shader_parameter("saturation", saturation)
	mat.set_shader_parameter("use_model_space", model_space)
	return mat


## Matériau des blocs qui brillent sans éclairer (mousse luisante) : couleur
## un peu éteinte, lueur discrète le jour, pleine la nuit.
static func glow_material(atlas: Texture2D, params: Texture2D) -> ShaderMaterial:
	var mat := terrain_material(atlas, params, WS.EMISSIVE_ENERGY, false, false, WS.MIDPOLY_GLOW_SATURATION)
	_night_params.append([mat, "emission_energy", WS.MIDPOLY_GLOW_DAY_ENERGY, WS.EMISSIVE_ENERGY])
	return mat


## Matériau des blocs qui éclairent (lanterne, feu de camp) : émission plus
## forte la nuit (leur halo, lui, est posé par BlockLights : make_halo).
static func light_block_material(atlas: Texture2D, params: Texture2D) -> ShaderMaterial:
	var mat := terrain_material(atlas, params, WS.MIDPOLY_LIGHT_NIGHT_ENERGY, false)
	_night_params.append([mat, "emission_energy", WS.MIDPOLY_LIGHT_DAY_ENERGY, WS.MIDPOLY_LIGHT_NIGHT_ENERGY])
	return mat


## Réglages qui suivent l'heure (night : 0 de jour, 1 de nuit, voir
## DayCycle.night_factor) : lueur des blocs lumineux, flaques de boue,
## couleur de l'eau. Appelé par SkyController.
static func set_night_factor(night: float) -> void:
	var t := clampf(night, 0.0, 1.0)
	for entry: Array in _night_params:
		var value: Variant = (entry[2] as Color).lerp(entry[3], t) if entry[2] is Color \
			else lerpf(entry[2], entry[3], t)
		(entry[0] as ShaderMaterial).set_shader_parameter(entry[1], value)


## Nombre de paramètres qui suivent le jour et la nuit (tests : il ne doit pas
## grandir à chaque radeau).
static func night_param_count() -> int:
	return _night_params.size()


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
		for entry: Array in _night_params.duplicate():
			if entry[0] == mat: # la copie suit aussi le jour et la nuit
				_night_params.append([copy, entry[1], entry[2], entry[3]])
		return copy
	return mat


## Eau à facettes (voir water.gdshader).
static func water_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter("shallow_color", WS.WATER_SHALLOW_COLOR)
	mat.set_shader_parameter("deep_color", WS.WATER_DEEP_COLOR)
	# La nuit : couleurs plus sombres et moins saturées (sinon un aplat bleu vif).
	_night_params.append([mat, "shallow_color", WS.WATER_SHALLOW_COLOR, WS.WATER_SHALLOW_COLOR_NIGHT])
	_night_params.append([mat, "deep_color", WS.WATER_DEEP_COLOR, WS.WATER_DEEP_COLOR_NIGHT])
	mat.set_shader_parameter("foam_color", WS.WATER_FOAM_COLOR)
	mat.set_shader_parameter("depth_fade", WS.WATER_DEPTH_FADE)
	mat.set_shader_parameter("foam_width", WS.WATER_FOAM_WIDTH)
	mat.set_shader_parameter("foam_strength", WS.WATER_FOAM_STRENGTH)
	mat.set_shader_parameter("foam_alpha", WS.WATER_FOAM_ALPHA)
	mat.set_shader_parameter("wave_scale", WS.WATER_WAVE_SCALE)
	mat.set_shader_parameter("wave_strength", WS.WATER_WAVE_STRENGTH)
	mat.set_shader_parameter("wave_speed", WS.WATER_WAVE_SPEED)
	mat.set_shader_parameter("wave_detail_scale", WS.WATER_WAVE_DETAIL_SCALE)
	mat.set_shader_parameter("wave_detail_weight", WS.WATER_WAVE_DETAIL_WEIGHT)
	mat.set_shader_parameter("roughness_value", WS.WATER_ROUGHNESS)
	mat.set_shader_parameter("specular_value", WS.WATER_SPECULAR)
	mat.set_shader_parameter("facet_shade", WS.WATER_FACET_SHADE_DAY)
	mat.set_shader_parameter("facet_shade_dir", WS.WATER_FACET_SHADE_DIR)
	_night_params.append([mat, "facet_shade", WS.WATER_FACET_SHADE_DAY, WS.WATER_FACET_SHADE_NIGHT])
	# Moins de reflet la nuit : le ciel nocturne, uniforme, en ferait un aplat bleu.
	_night_params.append([mat, "specular_value", WS.WATER_SPECULAR, WS.WATER_SPECULAR_NIGHT])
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


## Halo d'un bloc qui éclaire (voir halo.gdshader), éteint : BlockLights
## règle sa couleur et sa force (set_halo).
static func make_halo() -> MeshInstance3D:
	if _halo_material == null:
		_halo_material = ShaderMaterial.new()
		_halo_material.shader = HALO_SHADER
		_halo_material.set_shader_parameter("halo_size", WS.HALO_SIZE)
		_halo_material.set_shader_parameter("halo_forward", WS.HALO_FORWARD)
		_halo_material.set_shader_parameter("halo_falloff", WS.HALO_FALLOFF)
	var quad := QuadMesh.new()
	quad.material = _halo_material
	var mi := MeshInstance3D.new()
	mi.name = "Halo"
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Le disque est dessiné autour du centre, face à la caméra, plus grand que le quad.
	mi.extra_cull_margin = WS.HALO_SIZE + WS.HALO_FORWARD
	set_halo(mi, Color.WHITE, 0.0)
	return mi


## Couleur et force (0 : éteint) d'un halo.
static func set_halo(halo: MeshInstance3D, color: Color, strength: float) -> void:
	halo.set_instance_shader_parameter("halo_color", color)
	halo.set_instance_shader_parameter("halo_strength", strength)
	halo.visible = strength > 0.0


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
	mat.set_shader_parameter("underwater_fade_depth", WS.EDGE_UNDERWATER_FADE_DEPTH)
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "AretesMidPoly"
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Jamais écarté par le tri de visibilité : il couvre tout l'écran.
	mi.extra_cull_margin = 16384.0
	mi.position = Vector3(0.0, 0.0, -1.0)
	return mi


## Réglages de lumière du style (une fois, au départ) : occlusion d'écran,
## tonemapping filmique, lueur des zones très claires, ombres adoucies,
## brume éclairée par le soleil et teintée par le ciel. Le cycle jour/nuit
## (SkyController) règle ensuite le ciel, l'ambiance, la couleur du soleil et
## celle de la brume, pas ces réglages-là.
static func apply_environment(env: Environment, sun: DirectionalLight3D) -> void:
	env.ssao_enabled = true
	env.ssao_radius = WS.MIDPOLY_SSAO_RADIUS
	env.ssao_intensity = WS.MIDPOLY_SSAO_INTENSITY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = WS.MIDPOLY_EXPOSURE
	env.glow_enabled = true
	env.glow_hdr_threshold = WS.MIDPOLY_GLOW_THRESHOLD
	env.glow_intensity = WS.MIDPOLY_GLOW_INTENSITY
	env.glow_bloom = WS.MIDPOLY_GLOW_BLOOM
	env.fog_sun_scatter = WS.MIDPOLY_FOG_SUN_SCATTER
	env.fog_aerial_perspective = WS.MIDPOLY_FOG_AERIAL
	if sun != null:
		sun.shadow_blur = WS.MIDPOLY_SHADOW_BLUR
