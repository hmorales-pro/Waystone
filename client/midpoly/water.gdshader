// Eau « mid-poly » à facettes (jalon 7, greffée du prototype A) :
// - couleur selon l'épaisseur d'eau derrière la surface (tampon de
//   profondeur) : claire et transparente au bord, bleu profond au large ;
// - liseré d'écume net là où l'eau touche le sable ou la roche ;
// - vagues à facettes : chaque cellule (Voronoï) penche la normale d'un
//   bloc, deux couches qui glissent l'une sur l'autre, dans l'espace du monde
//   (continues d'un bloc à l'autre) ; reflets du ciel et du soleil.
// Purement visuel : l'eau reste un bloc non solide, la surface ne bouge pas.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec4 shallow_color : source_color;
uniform vec4 deep_color : source_color;
uniform vec3 foam_color : source_color;
uniform float depth_fade;
uniform float foam_width;
uniform float foam_strength;
uniform float foam_alpha;
uniform float wave_scale;
uniform float wave_strength;
uniform float wave_speed;
// Échelle et poids de la seconde couche de facettes.
uniform float wave_detail_scale;
uniform float wave_detail_weight;
uniform float roughness_value;
uniform float specular_value;
// Ombrage des facettes peint dans la couleur (0 : aucun ; réglé la nuit, où
// ni le ciel ni le soleil ne les font ressortir) et direction (xz) d'où il
// semble éclairé.
uniform float facet_shade;
uniform vec2 facet_shade_dir;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Facettes : la cellule de Voronoï la plus proche donne la pente (-1 à 1).
vec2 wave_tilt(vec2 p) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float best = 8.0;
	vec2 best_cell = ip;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + hash22(ip + g) - fp;
			float d = dot(r, r);
			if (d < best) {
				best = d;
				best_cell = ip + g;
			}
		}
	}
	return hash22(best_cell + vec2(3.0, 11.0)) * 2.0 - 1.0;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	// Épaisseur d'eau traversée par le regard : profondeur de la scène
	// derrière la surface (vue), moins celle de la surface.
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	behind.xyz /= behind.w;
	float thickness = max(VERTEX.z - behind.z, 0.0);
	float deep = 1.0 - exp(-thickness / depth_fade);
	vec4 col = mix(shallow_color, deep_color, deep);

	// Vagues à facettes, sur le dessus seulement.
	float top = v_world_normal.y > 0.5 ? 1.0 : 0.0;
	vec2 p = v_world_pos.xz * wave_scale;
	vec2 tilt = wave_tilt(p + TIME * wave_speed * vec2(1.0, 0.6)) * (1.0 - wave_detail_weight)
		+ wave_tilt(p * wave_detail_scale - TIME * wave_speed * vec2(0.4, 1.0)) * wave_detail_weight;
	vec3 wn = normalize(v_world_normal + vec3(tilt.x, 0.0, tilt.y) * wave_strength * top);
	// Surface vue de dessous (nage) : normale retournée, comme Godot le fait
	// pour les faces arrière (sinon éclairée comme vue de dessus).
	if (!FRONT_FACING) {
		wn = -wn;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// Écume : bande nette là où l'eau est mince (rives, bord du radeau).
	float foam = (1.0 - smoothstep(0.0, foam_width, thickness)) * top;
	float shade = 1.0 + dot(tilt, facet_shade_dir) * facet_shade * top;
	ALBEDO = mix(col.rgb * shade, foam_color, foam * foam_strength);
	ALPHA = clamp(mix(col.a, foam_alpha, foam * foam_strength), 0.0, 1.0);
	ROUGHNESS = mix(roughness_value, 1.0, foam);
	SPECULAR = specular_value;
}
