// ESSAI : relief à facettes. La couleur vient des sommets (le bloc), variée
// dans l'espace du monde ; alpha = lueur (mousse).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D variation_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 warm_tint : source_color;
uniform vec3 cool_tint : source_color;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float large = texture(variation_noise, wp.xz * 0.011 + wp.y * 0.004).r;
	float small = texture(variation_noise, wp.xz * 0.06 + vec2(0.31, 0.17)).r;
	vec3 tint = mix(cool_tint, warm_tint, smoothstep(0.3, 0.7, large));
	vec3 c = mix(COLOR.rgb, COLOR.rgb * tint * 2.0, 0.35);
	c *= 1.0 + (small - 0.5) * 0.22;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	EMISSION = c * COLOR.a * 0.35;
}
