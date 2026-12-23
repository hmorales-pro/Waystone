// Arêtes adoucies à l'écran (jalon 7) : un quad plein écran, devant la caméra,
// repère les vraies arêtes du relief dans les tampons de profondeur et de
// normales, puis éclaircit les arêtes saillantes et assombrit les creux
// (comme un biseau éclairé et une occlusion). La largeur est en blocs, pas en
// pixels : elle diminue avec la distance. Multiplicatif (blend_mul) : la nuit
// reste la nuit. Les faces planes qui se continuent (sol plat) n'ont pas
// d'arête : pas de grille.
shader_type spatial;
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D normal_texture : hint_normal_roughness_texture, filter_nearest;
// Points lus autour du pixel : 4 (en croix, réglage moyen) ou 8 (en étoile).
uniform int sample_count;
uniform float edge_width;
uniform float max_pixels;
uniform float convex_light;
uniform float concave_dark;
uniform float normal_threshold;
uniform float fade_distance;
uniform float water_level;
// Atténuation juste sous la surface, et épaisseur d'eau (blocs) où l'effet
// s'éteint tout à fait.
uniform float underwater_factor;
uniform float underwater_fade_depth;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 view_pos(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_texture, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.xyz / v.w;
}

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_texture, uv).xyz * 2.0 - 1.0);
}

// Rugosité 1 : terrain et feuillages des allures, sans arête soulignée (Godot
// rend ici la rugosité dans l'alpha, déjà remise de 0 à 1).
bool plain(vec2 uv) {
	return texture(normal_texture, uv).a >= 0.985;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 p0 = view_pos(uv, INV_PROJECTION_MATRIX);
	float dist = -p0.z;
	float shade = 1.0;
	if (dist < fade_distance && !plain(uv)) {
		vec3 n0 = view_normal(uv);
		vec2 px = 1.0 / VIEWPORT_SIZE;
		// Rayon d'échantillonnage : edge_width blocs, projetés à cette distance.
		float r = clamp(edge_width * PROJECTION_MATRIX[1][1] * 0.5 * VIEWPORT_SIZE.y / dist, 1.0, max_pixels);
		float convex = 0.0;
		float concave = 0.0;
		vec2 dirs[8] = vec2[](vec2(1, 0), vec2(-1, 0), vec2(0, 1), vec2(0, -1),
			vec2(0.7, 0.7), vec2(-0.7, 0.7), vec2(0.7, -0.7), vec2(-0.7, -0.7));
		for (int i = 0; i < sample_count; i++) {
			vec2 suv = uv + dirs[i] * px * r;
			vec3 pi = view_pos(suv, INV_PROJECTION_MATRIX);
			vec3 ni = view_normal(suv);
			// Bord d'un feuillage ou du sol (pixel mêlé par l'anticrénelage).
			if (plain(suv)) {
				convex = -100.0;
				concave = -100.0;
			}
			vec3 d = pi - p0;
			// Écart trop grand : une autre surface (silhouette), pas une arête.
			if (length(d) > edge_width * 3.0 || dot(n0, ni) > normal_threshold) {
				continue;
			}
			if (dot(d, n0) < 0.0) {
				convex += 1.0;
			} else {
				concave += 1.0;
			}
		}
		// Une arête franche touche environ un point sur quatre de chaque côté.
		float full = float(sample_count) * 0.25;
		convex = clamp(convex / full, 0.0, 1.0);
		concave = clamp(concave / full, 0.0, 1.0);
		float fade = 1.0 - smoothstep(fade_distance * 0.5, fade_distance, dist);
		// Vu à travers la surface de l'eau (l'œil et le point de part et
		// d'autre) : effet atténué, puis éteint avec l'épaisseur d'eau. L'eau
		// n'écrit pas la profondeur : sans cela, les marches du fond seraient
		// dessinées par-dessus la surface.
		vec3 wpos = (INV_VIEW_MATRIX * vec4(p0, 1.0)).xyz;
		float eye_y = INV_VIEW_MATRIX[3].y;
		float under = 1.0;
		if ((wpos.y < water_level) != (eye_y < water_level)) {
			float across = abs(water_level - wpos.y);
			under = underwater_factor * (1.0 - clamp(across / underwater_fade_depth, 0.0, 1.0));
		}
		shade = 1.0 + (convex * convex_light - concave * concave_dark) * fade * under;
	}
	ALBEDO = vec3(shade);
}
