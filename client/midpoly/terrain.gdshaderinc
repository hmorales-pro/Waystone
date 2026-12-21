// Corps commun des shaders du terrain mid-poly (voir terrain.gdshader).
// HIDE_NEAR (feuillage) : le bloc s'efface près du joueur, où les boules de
// feuillage décoratives (SurfaceProps) le remplacent.
// Atlas du style : aplats et motifs nets (joints, cadres), lu avec ses
// mipmaps (les joints ne scintillent pas au loin).
uniform sampler2D atlas : source_color, filter_nearest_mipmap;
// Deux grilles d'une texel par tuile (voir MidPolyStyle.build_tile_params) :
// en haut, r = part des cellules qui portent une pierre de minerai (0 : pas de
// minerai), g = force du biseau, b = sorte (voir KIND_*), a = force des
// variations ; en bas, la couleur du minerai (linéaire).
uniform sampler2D tile_params : filter_nearest;
uniform sampler2D variation_noise : filter_linear_mipmap, repeat_enable;
uniform float atlas_tiles;
uniform float large_scale;
uniform float small_scale;
uniform float value_variation;
uniform float hue_variation;
uniform vec3 warm_tint : source_color;
uniform vec3 cool_tint : source_color;
uniform float grass_band;
uniform float grass_wave;
uniform float grass_wave_scale;
uniform float strata_scale;
uniform float strata_strength;
uniform float leaf_scale;
uniform float leaf_strength;
uniform float ripple_frequency;
uniform float ripple_strength;
uniform float wet_scale;
uniform float wet_threshold;
uniform float wet_darken;
// Boue : éclaircie (fraction), sinon illisible la nuit.
uniform float mud_lighten;
uniform float wet_roughness;
uniform float bevel_width;
uniform float bevel_tilt;
uniform float ao_strength;
uniform float roughness_value;
uniform float specular_value;
uniform float emission_energy;
// Pierres de minerai (voir ore_stone) : cellules par côté de face, rayon
// (fraction de la cellule), côtés du polygone et leur irrégularité, plateau central (part du
// rayon), couleur de la facette éclairée, part de celle-ci sur le plateau,
// ombre portée (décalage en part du rayon, assombrissement), pente des
// facettes pour la lumière, direction (dans la face) de la lumière peinte ;
// liseré clair sur les arêtes tournées vers cette lumière (largeur en part de
// la cellule, couleur) : la pierre se détache de la roche même à l'ombre.
uniform float ore_grid;
uniform float ore_radius_min;
uniform float ore_radius_max;
uniform int ore_sides;
uniform float ore_irregular;
uniform float ore_table;
uniform vec3 ore_highlight : source_color;
uniform float ore_table_light;
uniform float ore_shadow_offset;
uniform float ore_shadow_darken;
uniform float ore_facet_tilt;
uniform vec2 ore_light_dir;
uniform float ore_rim;
uniform vec3 ore_rim_color : source_color;
// Saturation de la couleur (1 : celle de l'atlas ; moins : plus éteinte).
uniform float saturation = 1.0;
// Structures mobiles (radeau) : le motif suit le maillage, pas le monde.
uniform bool use_model_space = false;
// Lointain (blocs d'aspect naturel : tout bloc qui n'est pas LOOK_CRAFTED,
// biseau des blocs naturels dans tile_params.g ; ni radeau ni bloc d'aspect
// construit) : entre far_start et far_end blocs de l'œil, les marches
// s'estompent — la normale des côtés penche vers le haut (part
// far_flank_normal : les flancs prennent la lumière des dessus), la bordure
// d'herbe couvre le côté (far_grass_side) et l'occlusion du mesher (creux des
// marches) faiblit (far_ao). Le shader ne sait pas si un bloc a été posé : un
// mur de joueur en pierre ou en troncs s'estompe aussi au loin, comme le
// relief. Affichage seul.
uniform float far_start = 1e9;
uniform float far_end = 2e9;
uniform float far_flank_normal;
uniform float far_grass_side;
uniform float far_ao;
#ifdef HIDE_NEAR
// Centre (le joueur) et rayon de la zone où le bloc s'efface, largeur du fondu.
uniform vec3 hide_center;
uniform float hide_distance;
uniform float hide_fade;
#endif

// Sortes de tuiles (canal b de tile_params, en 255e).
const float KIND_PLAIN = 0.0;
const float KIND_GRASS_SIDE = 1.0;
const float KIND_ROCK = 2.0;
const float KIND_LEAVES = 3.0;
const float KIND_MUD = 4.0;
const float KIND_SAND = 5.0;

varying vec3 v_model_pos;
varying vec3 v_world_pos;
varying vec3 v_model_normal;

void vertex() {
	v_model_pos = VERTEX;
	v_model_normal = NORMAL;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Bruit 2D lissé (texture sans couture).
float noise2(vec2 p) {
	return texture(variation_noise, p).r;
}

// Hachage dans [0, 1[ (le même que MidPolyStyle.hash13) : pas de RNG.
float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// Écart de q au bord d'un polygone irrégulier (négatif dedans) : max, sur
// les ore_sides côtés, de la projection sur la normale du côté moins sa
// distance au centre ; et angle de la normale retenue. Angles et distances
// des côtés varient selon la cellule c (pierres irrégulières).
vec2 ore_polygon(vec2 q, float rot, float r, vec3 c) {
	vec2 best = vec2(-1e9, 0.0);
	for (int k = 0; k < ore_sides; k++) {
		float jitter = hash13(c + vec3(5.0 + float(k), 0.0, 0.0));
		float a = rot + (float(k) + (jitter - 0.5) * ore_irregular) * TAU / float(ore_sides);
		float dk = dot(q, vec2(cos(a), sin(a))) - r * (1.0 - ore_irregular * jitter);
		if (dk > best.x) {
			best = vec2(dk, a);
		}
	}
	return best;
}

// Pierre de minerai au point uv ([0, 1[²) d'une face (même calcul que
// MidPolyStyle.ore_stone, qui peint les icônes) : une grille ore_grid ×
// ore_grid, une pierre (polygone irrégulier taillé en facettes) dans une part
// `share` des cellules, au moins une par face. `aa` : largeur de l'adoucissement
// des bords (unités de la cellule), calculée par l'appelant hors de tout
// branchement (les dérivées n'y sont pas définies). Rend x = couverture (bord
// adouci), y = éclairage de la facette (0 à 1), z = 1 sur le plateau central,
// w = ombre portée sur la roche ; facet = direction de la facette ; rim = part
// du liseré clair (arêtes tournées vers la lumière).
vec4 ore_stone(vec2 uv, vec3 seed, float share, float aa, out vec2 facet, out float rim) {
	facet = vec2(0.0);
	rim = 0.0;
	vec2 cell = floor(uv * ore_grid);
	vec2 local = uv * ore_grid - cell - 0.5;
	float forced = floor(hash13(seed) * ore_grid * ore_grid);
	vec3 c = vec3(cell, 0.0) + seed * 7.0;
	if (hash13(c) >= share && cell.y * ore_grid + cell.x != forced) {
		return vec4(0.0);
	}
	float r = mix(ore_radius_min, ore_radius_max, hash13(c + vec3(1.0, 0.0, 0.0)));
	float room = 0.5 - r;
	vec2 center = (vec2(hash13(c + vec3(2.0, 0.0, 0.0)), hash13(c + vec3(3.0, 0.0, 0.0))) - 0.5) * 2.0 * room;
	float rot = hash13(c + vec3(4.0, 0.0, 0.0)) * TAU;
	vec2 q = local - center;
	vec2 best = ore_polygon(q, rot, r, c);
	float cover = 1.0 - smoothstep(-aa, aa, best.x);
	facet = vec2(cos(best.y), sin(best.y));
	float facing = dot(facet, ore_light_dir);
	float shade = clamp(0.5 + 0.5 * facing, 0.0, 1.0);
	rim = smoothstep(-ore_rim - aa, -ore_rim + aa, best.x) * cover * step(0.0, facing);
	float table = best.x < -r * (1.0 - ore_table) ? 1.0 : 0.0;
	float shadow = ore_polygon(q + ore_light_dir * r * ore_shadow_offset, rot, r, c).x < 0.0 ? 1.0 : 0.0;
	return vec4(cover, shade, table, shadow * (1.0 - cover));
}

// Axes d'une face dans la projection de face_coords (u, v).
void face_axes(vec3 n, out vec3 u, out vec3 v) {
	vec3 a = abs(n);
	if (a.y > 0.5) {
		u = vec3(1.0, 0.0, 0.0);
		v = vec3(0.0, 0.0, 1.0);
	} else if (a.x > 0.5) {
		u = vec3(0.0, 0.0, 1.0);
		v = vec3(0.0, 1.0, 0.0);
	} else {
		u = vec3(1.0, 0.0, 0.0);
		v = vec3(0.0, 1.0, 0.0);
	}
}

// Projection triplanaire selon la normale (axes du bloc) : dessus → xz,
// côtés → (z, y) ou (x, y).
vec2 face_coords(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y > 0.5) {
		return p.xz;
	}
	return a.x > 0.5 ? vec2(p.z, p.y) : vec2(p.x, p.y);
}

void fragment() {
#ifdef HIDE_NEAR
	// Fondu tramé (bruit de gradient entrelacé) : pas de coupure nette.
	float keep = smoothstep(hide_distance - hide_fade, hide_distance, distance(v_world_pos, hide_center));
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (keep <= dither) {
		discard;
	}
#endif
	vec2 tuv = UV * atlas_tiles;
	vec2 tile = floor(tuv);
	vec2 f = clamp(tuv - tile, vec2(0.001), vec2(0.999));
	vec4 params = texelFetch(tile_params, ivec2(tile), 0);
	vec3 ore_color = texelFetch(tile_params, ivec2(tile) + ivec2(0, int(atlas_tiles)), 0).rgb;
	float kind = floor(params.b * 255.0 + 0.5);
	vec3 p = use_model_space ? v_model_pos : v_world_pos;
	vec3 n = normalize(v_model_normal);
	vec2 fc = face_coords(p, n);
	// Part du lointain (0 : proche, rien ne change), blocs d'aspect naturel
	// seulement (posés ou non : voir far_start).
	float far = 0.0;
#ifndef VIEWMODEL
	if (!use_model_space && params.g < 0.5) {
		far = smoothstep(far_start, far_end, distance(v_world_pos, CAMERA_POSITION_WORLD));
	}
#endif

	// Côté d'herbe : la limite herbe / terre ondule le long de la face.
	vec2 sample_f = f;
	if (kind == KIND_GRASS_SIDE) {
		float along = fc.x;
		float wave = noise2(vec2(along * grass_wave_scale, 0.37)) - 0.5;
		float drip = noise2(vec2(along * grass_wave_scale * 3.1, 0.71)) - 0.5;
		float limit = grass_band + wave * grass_wave + max(drip, 0.0) * grass_wave;
		limit = mix(limit, 1.0, far * far_grass_side);
		// En haut de la tuile : l'herbe (lignes du haut), sinon la terre.
		sample_f = vec2(0.5, f.y < limit ? 0.1 : 0.75);
	}
	// Dérivées de l'UV réel : le bon niveau de mipmap, même là où sample_f
	// saute (bordure d'herbe).
	vec3 base = textureGrad(atlas, (tile + sample_f) / atlas_tiles, dFdx(UV), dFdy(UV)).rgb;
	base = mix(vec3(dot(base, vec3(0.299, 0.587, 0.114))), base, saturation);

	// Variations de couleur : grandes taches (teinte chaude ou froide) et
	// petites taches (clair / sombre), dans l'espace du monde.
	float strength = params.a;
	float large = noise2(fc * large_scale + p.y * large_scale * 0.5);
	float small = noise2(fc * small_scale + vec2(0.31, 0.17));
	vec3 tint = mix(cool_tint, warm_tint, smoothstep(0.3, 0.7, large));
	vec3 col = mix(base, base * tint * 2.0, hue_variation * strength);
	col *= 1.0 + (small - 0.5) * 2.0 * value_variation * strength;

	if (kind == KIND_ROCK && abs(n.y) < 0.5) {
		// Strates : bandes horizontales légèrement ondulées.
		float s = sin((p.y + (noise2(fc * small_scale * 0.5) - 0.5) * 2.0) * strata_scale);
		col *= 1.0 + s * strata_strength;
	}
	if (kind == KIND_LEAVES) {
		// Feuillage : touffes claires et creux sombres.
		float l = noise2(fc * leaf_scale + p.y * 0.13);
		col *= 1.0 + (l - 0.5) * 2.0 * leaf_strength;
	}

	// Sable : rides du vent, légèrement ondulées.
	if (kind == KIND_SAND && n.y > 0.5) {
		float warp = noise2(fc * small_scale * 0.5 + vec2(0.11, 0.83));
		col *= 1.0 + sin(dot(fc, vec2(0.8, 0.6)) * ripple_frequency + warp * 6.0) * ripple_strength;
	}

	// Boue : flaques sombres et luisantes sur le dessus.
	float wet = 0.0;
	if (kind == KIND_MUD) {
		col *= 1.0 + mud_lighten;
	}
	if (kind == KIND_MUD && n.y > 0.5) {
		wet = smoothstep(wet_threshold, wet_threshold + 0.06, noise2(fc * wet_scale + vec2(0.53, 0.29)));
		col *= 1.0 - wet * wet_darken;
	}

	// Minerai : pierres à facettes, claires du côté de la lumière, avec leur
	// ombre portée sur la roche (lisibles de loin, pas des trous noirs).
	// Largeur de l'adoucissement des bords des pierres : dérivées prises ici,
	// hors du branchement (un quad peut être à cheval sur une face de minerai).
	vec2 ore_facet = vec2(0.0);
	float ore_rim_part = 0.0;
	vec4 ore = vec4(0.0);
	float ore_aa = max((length(dFdx(fc)) + length(dFdy(fc))) * ore_grid, 1e-4);
	if (params.r > 0.0) {
		vec3 block = floor(p - n * 0.5);
		ore = ore_stone(fract(fc), block * vec3(1.0, 57.0, 113.0) + n * 3.0, params.r, ore_aa, ore_facet, ore_rim_part);
		vec3 lit = mix(ore_color, ore_highlight, ore.y);
		vec3 stone = mix(lit, mix(ore_color, ore_highlight, ore_table_light), ore.z);
		stone = mix(stone, ore_rim_color, ore_rim_part);
		col *= 1.0 - ore.w * ore_shadow_darken;
		col = mix(col, stone, ore.x);
	}

	// Occlusion ambiante du mesher (couleur des sommets).
	col *= mix(vec3(1.0), COLOR.rgb, ao_strength * (1.0 - far * far_ao));

	// Biseau simulé : la normale penche vers l'extérieur près des arêtes.
	// Blocs construits (g >= 0,5) : toutes les faces ; relief : les côtés
	// seulement (les murs restent lisibles bloc par bloc, le sol reste uni).
	// Le biseau du relief s'éteint au loin (il y dessinerait une maçonnerie).
	float bevel = params.g * (1.0 - far);
	vec3 bn = n;
	bool tilted = false;
	if (bevel > 0.0 && (bevel >= 0.5 || abs(n.y) < 0.5)) {
		vec3 bp = fract(v_model_pos);
		tilted = true;
		for (int i = 0; i < 3; i++) {
			if (abs(n[i]) > 0.5) {
				continue;
			}
			float lo = 1.0 - smoothstep(0.0, bevel_width, bp[i]);
			float hi = smoothstep(1.0 - bevel_width, 1.0, bp[i]);
			bn[i] += (hi - lo) * bevel_tilt * bevel;
		}
	}
	// Facettes des pierres de minerai : elles prennent aussi la lumière.
	if (ore.x > 0.5 && ore.z < 0.5) {
		vec3 au;
		vec3 av;
		face_axes(n, au, av);
		bn += (ore_facet.x * au + ore_facet.y * av) * ore_facet_tilt;
		tilted = true;
	}
	// Lointain : les flancs prennent la lumière des dessus (marches estompées).
	if (far > 0.0 && abs(n.y) < 0.5) {
		bn = mix(normalize(bn), vec3(0.0, 1.0, 0.0), far * far_flank_normal);
		tilted = true;
	}
	if (tilted) {
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(bn), 0.0)).xyz);
	}

	ALBEDO = col;
	ROUGHNESS = mix(roughness_value, wet_roughness, wet);
	SPECULAR = mix(specular_value, 0.5, wet);
	EMISSION = col * emission_energy;
#ifdef VIEWMODEL
	// Vue subjective : plein, dans la passe transparente ; ambiance du ciel
	// réduite sous un toit (voir viewmodel_light).
	ALPHA = 1.0;
	AO = sky_visibility;
	AO_LIGHT_AFFECT = 0.0;
#endif
}
