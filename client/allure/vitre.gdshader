// Vitres jointes. COLOR.a : 1 si une lumière est tout près derrière (la fenêtre
// se réchauffe à la tombée du jour).
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;
#include "res://client/allure/commun.gdshaderinc"
uniform vec3 chaud : source_color = vec3(1.0, 0.72, 0.36);

void fragment() {
	float soir = clamp(allure_heure.z + allure_heure.w * 0.6, 0.0, 1.0) * COLOR.a;
	// Reflet en biais, continu d'une vitre à l'autre.
	float r = smoothstep(0.42, 0.5, fract((UV.x + UV.y) * 0.45)) * (1.0 - smoothstep(0.56, 0.64, fract((UV.x + UV.y) * 0.45)));
	ALBEDO = mix(COLOR.rgb, chaud, soir);
	ALPHA = mix(0.20 + r * 0.14, 0.62, soir);
	EMISSION = chaud * soir * 0.9;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
