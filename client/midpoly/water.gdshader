// Eau « mid-poly » (jalon 7) : couleur selon la profondeur (turquoise près
// des rives, bleu profond au large), écume au bord, petites vagues animées
// (normales et légère houle des faces du dessus), reflet du soleil.
// Purement visuel : l'eau reste un bloc non solide.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear;
uniform sampler2D wave_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D variation_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color;
uniform vec3 deep_color : source_color;
uniform vec3 foam_color : source_color;
uniform float shallow_alpha;
uniform float deep_alpha;
uniform float depth_fade;
uniform float foam_width;
uniform float wave_scale;
uniform float wave_speed;
uniform float normal_strength;
uniform float swell_height;
uniform float swell_scale;
uniform float swell_speed;
uniform float fresnel_power;
uniform float roughness_value;
uniform float specular_value;

varying vec3 v_world_pos;
varying float v_top;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_top = NORMAL.y > 0.5 ? 1.0 : 0.0;
	// Houle : seules les faces du dessus ondulent (fonction de la position
	// dans le monde : les faces voisines restent jointives).
	float s = sin(wp.x * swell_scale + TIME * swell_speed) * cos(wp.z * swell_scale * 0.8 + TIME * swell_speed * 0.7);
	VERTEX.y += v_top * (s - 1.0) * swell_height;
	v_world_pos = wp;
}

void fragment() {
	vec2 uv = v_world_pos.xz * wave_scale;
	vec2 drift = vec2(TIME * wave_speed, TIME * wave_speed * 0.6);
	vec3 na = texture(wave_normal_a, uv + drift).rgb;
	vec3 nb = texture(wave_normal_b, uv * 1.7 - drift * 1.3).rgb;
	NORMAL_MAP = normalize(mix(na, nb, 0.5));
	NORMAL_MAP_DEPTH = normal_strength;

	// Épaisseur d'eau traversée par le regard : profondeur de la scène
	// derrière la surface (vue), moins celle de la surface.
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	behind.xyz /= behind.w;
	float thickness = max(VERTEX.z - behind.z, 0.0);
	float t = clamp(thickness / depth_fade, 0.0, 1.0);
	t = 1.0 - (1.0 - t) * (1.0 - t);

	vec3 col = mix(shallow_color, deep_color, t);
	float alpha = mix(shallow_alpha, deep_alpha, t);
	// Écume : bande claire là où l'eau est mince (rives), découpée par le bruit.
	float breakup = texture(variation_noise, v_world_pos.xz * wave_scale * 2.0 + drift * 0.5).r;
	float foam = (1.0 - smoothstep(0.0, foam_width * (0.6 + breakup), thickness)) * v_top;
	col = mix(col, foam_color, foam);
	alpha = mix(alpha, 1.0, foam);
	// Plus opaque en rasant (effet de Fresnel).
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);
	alpha = mix(alpha, 1.0, fresnel * 0.6);

	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = mix(roughness_value, 1.0, foam);
	SPECULAR = specular_value;
}
