// Corps commun des shaders du terrain mid-poly (voir terrain.gdshader).
// HIDE_NEAR (feuillage) : le bloc s'efface près du joueur, où les boules de
// feuillage décoratives (SurfaceProps) le remplacent.
uniform sampler2D atlas : source_color, filter_nearest;
// Une texel par tuile : r = motif gardé (1) ou couleur unie (0),
// g = force du biseau, b = sorte (voir KIND_*), a = force des variations.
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
// Saturation de la couleur (1 : celle de l'atlas ; moins : plus éteinte).
uniform float saturation = 1.0;
// Structures mobiles (radeau) : le motif suit le maillage, pas le monde.
uniform bool use_model_space = false;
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
	float kind = floor(params.b * 255.0 + 0.5);
	vec3 p = use_model_space ? v_model_pos : v_world_pos;
	vec3 n = normalize(v_model_normal);
	vec2 fc = face_coords(p, n);

	// Côté d'herbe : la limite herbe / terre ondule le long de la face.
	vec2 sample_f = f;
	if (kind == KIND_GRASS_SIDE) {
		float along = fc.x;
		float wave = noise2(vec2(along * grass_wave_scale, 0.37)) - 0.5;
		float drip = noise2(vec2(along * grass_wave_scale * 3.1, 0.71)) - 0.5;
		float limit = grass_band + wave * grass_wave + max(drip, 0.0) * grass_wave;
		// En haut de la tuile : l'herbe (lignes du haut), sinon la terre.
		sample_f = vec2(0.5, f.y < limit ? 0.1 : 0.75);
	} else if (params.r < 0.5) {
		sample_f = vec2(0.5);
	}
	vec3 base = texture(atlas, (tile + sample_f) / atlas_tiles).rgb;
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

	// Occlusion ambiante du mesher (couleur des sommets).
	col *= mix(vec3(1.0), COLOR.rgb, ao_strength);

	// Biseau simulé : la normale penche vers l'extérieur près des arêtes.
	// Blocs construits (g >= 0,5) : toutes les faces ; relief : les côtés
	// seulement (les murs restent lisibles bloc par bloc, le sol reste uni).
	float bevel = params.g;
	if (bevel > 0.0 && (bevel >= 0.5 || abs(n.y) < 0.5)) {
		vec3 bp = fract(v_model_pos);
		vec3 bn = n;
		for (int i = 0; i < 3; i++) {
			if (abs(n[i]) > 0.5) {
				continue;
			}
			float lo = 1.0 - smoothstep(0.0, bevel_width, bp[i]);
			float hi = smoothstep(1.0 - bevel_width, 1.0, bp[i]);
			bn[i] += (hi - lo) * bevel_tilt * bevel;
		}
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(bn), 0.0)).xyz);
	}

	ALBEDO = col;
	ROUGHNESS = mix(roughness_value, wet_roughness, wet);
	SPECULAR = mix(specular_value, 0.5, wet);
	EMISSION = col * emission_energy;
}
