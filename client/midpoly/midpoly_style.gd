class_name MidPolyStyle
extends RefCounted
## Style visuel mid-poly (jalon 7, approche C) : matériaux du terrain, de
## l'eau et des éléments décoratifs, passe d'arêtes à l'écran, lumière.
##
## Tout est visuel : rien ici n'est lu par le serveur ni par la génération.
## Activé par VisualSettings.midpoly() (sinon BlockLibrary garde l'ancien
## style) ; réglages de qualité : VisualSettings.

const TERRAIN_SHADER := preload("res://client/midpoly/terrain.gdshader")
const LEAVES_SHADER := preload("res://client/midpoly/terrain_leaves.gdshader")
const WATER_SHADER := preload("res://client/midpoly/water.gdshader")
const PROPS_SHADER := preload("res://client/midpoly/props.gdshader")
const EDGE_SHADER := preload("res://client/midpoly/edge_overlay.gdshader")
const HALO_SHADER := preload("res://client/midpoly/halo.gdshader")
const VIEWMODEL_BLOCK_SHADER := preload("res://client/midpoly/viewmodel_block.gdshader")
const DRESS_SHADER := preload("res://client/midpoly/dress.gdshader")

## Sortes de tuiles (canal b de la texture des paramètres, voir terrain.gdshader).
const KIND_PLAIN := 0
const KIND_GRASS_SIDE := 1
const KIND_ROCK := 2
const KIND_LEAVES := 3
const KIND_MUD := 4
const KIND_SAND := 5

## Roche : strates sur les côtés.
const ROCKY: Array[int] = [Blocks.STONE, Blocks.COAL_ORE, Blocks.CLAY]
## Points lus au plus par la passe des arêtes (directions de edge_overlay.gdshader).
const EDGE_SAMPLES_MAX := 8
## Biseau des blocs fabriqués (0,5 à 1 : toutes les faces) et, plus léger
## (moins de 0,5 : côtés seulement), du relief.
const BEVEL_BUILT := 1.0
const BEVEL_NATURAL_LIGHT := 0.3
## Origine d'allumage de l'habillage hors du monde : aucun ne s'allume.
const DRESS_NO_IGNITION := Vector3.ONE * -WS.WORLD_SIZE

static var _noise_texture: Texture2D
static var _props_material: ShaderMaterial
static var _halo_material: ShaderMaterial
static var _dress_material: ShaderMaterial
static var _mark_texture: Texture2D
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


## Paramètres par tuile de l'atlas, lus par terrain.gdshader, en deux grilles
## comme celle de l'atlas, l'une sous l'autre (une texel par tuile) :
## - en haut : r = part des cellules qui portent une pierre de minerai (0 :
##   aucune), g = force du biseau, b = sorte (KIND_*), a = force des variations ;
## - en bas : couleur du minerai (rgb, en linéaire : le shader la lit telle
##   quelle, alors que l'atlas est converti depuis le sRGB).
## Biseau et variations suivent l'apparence du bloc (Blocks.look_of).
static func build_tile_params() -> Image:
	var n := BlockLibrary.ATLAS_TILES
	var img := Image.create(n, n * 2, false, Image.FORMAT_RGBA8)
	img.fill(_params(0.0, 0.0, KIND_PLAIN, WS.STYLE_VARIATION_NATURAL))
	img.fill_rect(Rect2i(0, n, n, n), Color(0, 0, 0, 0))
	for id in range(1, Blocks.COUNT):
		var crafted := Blocks.look_of(id) == Blocks.LOOK_CRAFTED
		var variation := WS.STYLE_VARIATION_BUILT if crafted else WS.STYLE_VARIATION_NATURAL
		if id == Blocks.SNOW:
			variation = WS.STYLE_VARIATION_SNOW
		var bevel := BEVEL_BUILT if crafted else BEVEL_NATURAL_LIGHT
		var kind := KIND_PLAIN
		if ROCKY.has(id):
			kind = KIND_ROCK
		elif Blocks.look_of(id) == Blocks.LOOK_FOLIAGE:
			kind = KIND_LEAVES
		elif id == Blocks.MUD:
			kind = KIND_MUD
		elif id == Blocks.SAND:
			kind = KIND_SAND
		var ore := Blocks.ore_color(id)
		var c := _params(WS.ORE_STONE_SHARE if ore.a > 0.0 else 0.0, bevel, kind, variation)
		var tiles := BlockLibrary.face_tiles(id)
		for t: Vector2i in [BlockLibrary.base_tile(id), BlockLibrary.top_tile(id), tiles["top"], tiles["side"]]:
			img.set_pixelv(t, c)
			if ore.a > 0.0:
				var lin := ore.srgb_to_linear()
				img.set_pixelv(t + Vector2i(0, n), Color(lin.r, lin.g, lin.b, 1.0))
	img.set_pixelv(BlockLibrary.TILE_GRASS_SIDE, _params(0.0, BEVEL_NATURAL_LIGHT, KIND_GRASS_SIDE, WS.STYLE_VARIATION_NATURAL))
	return img


static func _params(ore_share: float, bevel: float, kind: int, variation: float) -> Color:
	return Color(ore_share, bevel, kind / 255.0, variation)


## Hachage dans [0, 1[ d'un point (le même que hash13 de terrain.gdshaderinc) :
## pas de RNG, même résultat partout.
static func hash13(p: Vector3) -> float:
	var q := Vector3(fposmod(p.x * 0.1031, 1.0), fposmod(p.y * 0.1031, 1.0), fposmod(p.z * 0.1031, 1.0))
	var d := q.dot(Vector3(q.z, q.y, q.x) + Vector3.ONE * 31.32)
	q += Vector3.ONE * d
	return fposmod((q.x + q.y) * q.z, 1.0)


## Pierre de minerai au point `uv` d'une face ([0, 1[², même calcul que
## ore_stone de terrain.gdshaderinc). `seed` désigne la face (bloc et côté),
## `share` est la part des cellules qui portent une pierre (au moins une par
## face). Rend {inside : dans une pierre, shade : 0 (facette à l'ombre) à 1
## (facette éclairée), table : sur le plateau central, rim : sur le liseré
## clair (arête tournée vers la lumière, WS.ORE_STONE_RIM), shadow : dans
## l'ombre portée d'une pierre}.
static func ore_stone(uv: Vector2, seed: Vector3, share: float) -> Dictionary:
	var out := {"inside": false, "shade": 0.0, "table": false, "rim": false, "shadow": false}
	var grid := float(WS.ORE_STONE_GRID)
	var cell := (uv * grid).floor()
	var local := uv * grid - cell - Vector2(0.5, 0.5)
	var forced := floorf(hash13(seed) * grid * grid)
	var c := Vector3(cell.x, cell.y, 0.0) + seed * 7.0
	if hash13(c) >= share and cell.y * grid + cell.x != forced:
		return out
	var r := lerpf(WS.ORE_STONE_RADIUS_MIN, WS.ORE_STONE_RADIUS_MAX, hash13(c + Vector3(1, 0, 0)))
	var room := 0.5 - r
	var center := Vector2(hash13(c + Vector3(2, 0, 0)) - 0.5, hash13(c + Vector3(3, 0, 0)) - 0.5) * 2.0 * room
	var rot := hash13(c + Vector3(4, 0, 0)) * TAU
	var q := local - center
	var best := _ore_polygon(q, rot, r, c)
	var light := WS.ORE_STONE_LIGHT_DIR.normalized()
	if best.x < 0.0:
		out["inside"] = true
		out["table"] = best.x < -r * (1.0 - WS.ORE_STONE_TABLE)
		var facing := Vector2(cos(best.y), sin(best.y)).dot(light)
		out["shade"] = clampf(0.5 + 0.5 * facing, 0.0, 1.0)
		out["rim"] = best.x > -WS.ORE_STONE_RIM and facing >= 0.0
	elif _ore_polygon(q + light * r * WS.ORE_STONE_SHADOW_OFFSET, rot, r, c).x < 0.0:
		out["shadow"] = true
	return out


## Écart de q au bord d'un polygone irrégulier (négatif dedans) et angle de la
## normale du côté retenu (même calcul que ore_polygon du shader).
static func _ore_polygon(q: Vector2, rot: float, r: float, c: Vector3) -> Vector2:
	var best := Vector2(-INF, 0.0)
	for k in WS.ORE_STONE_SIDES:
		var jitter := hash13(c + Vector3(5.0 + k, 0.0, 0.0))
		var a := rot + (k + (jitter - 0.5) * WS.ORE_STONE_IRREGULAR) * TAU / WS.ORE_STONE_SIDES
		var dk := q.dot(Vector2(cos(a), sin(a))) - r * (1.0 - WS.ORE_STONE_IRREGULAR * jitter)
		if dk > best.x:
			best = Vector2(dk, a)
	return best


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
		mat.set_shader_parameter("hide_distance", float(VisualSettings.get_value("leaf_hide_distance")))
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
	mat.set_shader_parameter("ore_grid", float(WS.ORE_STONE_GRID))
	mat.set_shader_parameter("ore_radius_min", WS.ORE_STONE_RADIUS_MIN)
	mat.set_shader_parameter("ore_radius_max", WS.ORE_STONE_RADIUS_MAX)
	mat.set_shader_parameter("ore_sides", WS.ORE_STONE_SIDES)
	mat.set_shader_parameter("ore_irregular", WS.ORE_STONE_IRREGULAR)
	mat.set_shader_parameter("ore_table", WS.ORE_STONE_TABLE)
	mat.set_shader_parameter("ore_highlight", WS.ORE_STONE_HIGHLIGHT)
	mat.set_shader_parameter("ore_table_light", WS.ORE_STONE_TABLE_LIGHT)
	mat.set_shader_parameter("ore_shadow_offset", WS.ORE_STONE_SHADOW_OFFSET)
	mat.set_shader_parameter("ore_shadow_darken", WS.ORE_STONE_SHADOW_DARKEN)
	mat.set_shader_parameter("ore_facet_tilt", WS.ORE_STONE_FACET_TILT)
	mat.set_shader_parameter("ore_light_dir", WS.ORE_STONE_LIGHT_DIR.normalized())
	mat.set_shader_parameter("ore_rim", WS.ORE_STONE_RIM)
	mat.set_shader_parameter("ore_rim_color", WS.ORE_STONE_RIM_COLOR)
	mat.set_shader_parameter("emission_energy", emission)
	mat.set_shader_parameter("saturation", saturation)
	mat.set_shader_parameter("use_model_space", model_space)
	mat.set_shader_parameter("far_start", WS.STYLE_FAR_START)
	mat.set_shader_parameter("far_end", WS.STYLE_FAR_END)
	mat.set_shader_parameter("far_flank_normal", WS.STYLE_FAR_FLANK_NORMAL)
	mat.set_shader_parameter("far_grass_side", WS.STYLE_FAR_GRASS_SIDE)
	mat.set_shader_parameter("far_ao", WS.STYLE_FAR_AO)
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


## Copie pour le bloc tenu en vue subjective (FirstPersonArms) d'un matériau
## de terrain : même peinture, motif attaché au maillage, lumière de la vue
## subjective (viewmodel_block.gdshader). Elle suit aussi le jour et la nuit.
## null si `mat` n'est pas un matériau de terrain mid-poly.
static func viewmodel_copy(mat: Material) -> ShaderMaterial:
	if not (mat is ShaderMaterial and ((mat as ShaderMaterial).shader == TERRAIN_SHADER
			or (mat as ShaderMaterial).shader == LEAVES_SHADER)):
		return null
	var src := mat as ShaderMaterial
	var copy := ShaderMaterial.new()
	copy.shader = VIEWMODEL_BLOCK_SHADER
	for u: Dictionary in VIEWMODEL_BLOCK_SHADER.get_shader_uniform_list():
		var value: Variant = src.get_shader_parameter(u["name"])
		if value != null:
			copy.set_shader_parameter(u["name"], value)
	copy.set_shader_parameter("use_model_space", true)
	# Reflet de la lumière de la vue subjective : celui du bloc posé.
	var spec: Variant = src.get_shader_parameter("specular_value")
	if spec != null:
		copy.set_shader_parameter("view_specular", spec)
	copy.render_priority = WS.FP_ARMS_RENDER_PRIORITY
	for entry: Array in _night_params.duplicate():
		if entry[0] == mat:
			_night_params.append([copy, entry[1], entry[2], entry[3]])
	return copy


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


## Matériau partagé des habillages des pierres (voir dress.gdshader) ; sa
## lueur suit le jour et la nuit.
static func dress_material() -> ShaderMaterial:
	if _dress_material == null:
		var mat := ShaderMaterial.new()
		mat.shader = DRESS_SHADER
		mat.set_shader_parameter("marks", mark_texture())
		mat.set_shader_parameter("mark_count", float(BlockLibrary.STYLE_MARKS.size()))
		mat.set_shader_parameter("glow_energy", WS.DRESS_GLOW_DAY_ENERGY)
		mat.set_shader_parameter("cap_glow", WS.DRESS_CAP_GLOW)
		mat.set_shader_parameter("top_height", 1.0 + WS.DRESS_OVERHANG)
		mat.set_shader_parameter("ignite_origin", DRESS_NO_IGNITION)
		mat.set_shader_parameter("roughness_value", WS.STYLE_ROUGHNESS)
		mat.set_shader_parameter("specular_value", WS.PROPS_SPECULAR)
		mat.set_shader_parameter("lichen_share", PropMeshes.DRESS_LICHEN_SHARE)
		_night_params.append([mat, "glow_energy", WS.DRESS_GLOW_DAY_ENERGY, WS.DRESS_GLOW_NIGHT_ENERGY])
		_dress_material = mat
	return _dress_material


## Signes des blocs (BlockLibrary.STYLE_MARKS, dans l'ordre de leurs clés)
## côte à côte, une tuile de BlockLibrary.STYLE_DESIGN_PX pixels chacun :
## blanc sur le signe, noir ailleurs.
static func mark_texture() -> Texture2D:
	if _mark_texture == null:
		var t := BlockLibrary.STYLE_DESIGN_PX
		var keys := BlockLibrary.STYLE_MARKS.keys()
		var img := Image.create(t * keys.size(), t, false, Image.FORMAT_L8)
		for i in keys.size():
			for r: Rect2i in BlockLibrary.STYLE_MARKS[keys[i]]:
				var inside := r.intersection(Rect2i(0, 0, t, t))
				if inside.has_area():
					img.fill_rect(Rect2i(inside.position + Vector2i(i * t, 0), inside.size), Color.WHITE)
		_mark_texture = ImageTexture.create_from_image(img)
	return _mark_texture


## Donnée d'instance de l'habillage du bloc `id` (dress.gdshader) : couleur
## de son signe (en linéaire), et code (rang du signe + 1) × 2 + 1 s'il
## brille (0 × 2 : sans signe). Fonction pure (appelée depuis un thread).
static func dress_custom(id: int) -> Color:
	var c := Blocks.mark_color(id).srgb_to_linear()
	var rank := BlockLibrary.STYLE_MARKS.keys().find(Blocks.mark_of(id))
	c.a = float((rank + 1) * 2 + (1 if Blocks.is_emissive(id) else 0))
	return c


## Allumage d'un habillage (WaystoneBeams) : celui dont l'origine est
## `origin` ne luit que jusqu'à la hauteur `progress` (0 à 1). Le matériau
## est gardé tant que le jeu tourne : remis par clear_dress_ignition.
static func set_dress_ignition(origin: Vector3, progress: float) -> void:
	if _dress_material == null:
		return
	_dress_material.set_shader_parameter("ignite_origin", origin)
	_dress_material.set_shader_parameter("ignite_progress", progress)


## Aucun habillage en cours d'allumage (tous luisent en entier).
static func clear_dress_ignition() -> void:
	set_dress_ignition(DRESS_NO_IGNITION, 1.0)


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
## `samples` : points lus autour de chaque pixel (4 : en croix, 8 : en étoile).
static func make_edge_overlay(samples: int = EDGE_SAMPLES_MAX) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = EDGE_SHADER
	mat.render_priority = WS.EDGE_OVERLAY_RENDER_PRIORITY
	mat.set_shader_parameter("sample_count", clampi(samples, 1, EDGE_SAMPLES_MAX))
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
## SSAO et lueur selon le réglage de qualité (VisualSettings).
static func apply_environment(env: Environment, sun: DirectionalLight3D) -> void:
	env.ssao_enabled = VisualSettings.ssao_enabled()
	env.ssao_radius = WS.MIDPOLY_SSAO_RADIUS
	env.ssao_intensity = WS.MIDPOLY_SSAO_INTENSITY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = WS.MIDPOLY_EXPOSURE
	env.glow_enabled = VisualSettings.get_value("glow")
	env.glow_hdr_threshold = WS.MIDPOLY_GLOW_THRESHOLD
	env.glow_intensity = WS.MIDPOLY_GLOW_INTENSITY
	env.glow_bloom = WS.MIDPOLY_GLOW_BLOOM
	env.fog_sun_scatter = WS.MIDPOLY_FOG_SUN_SCATTER
	env.fog_aerial_perspective = WS.MIDPOLY_FOG_AERIAL
	if sun != null:
		sun.shadow_blur = WS.MIDPOLY_SHADOW_BLUR
