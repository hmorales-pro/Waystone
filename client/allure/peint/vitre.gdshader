// Vitres peintes : un carreau qui prend le ciel en biais et s'emplit de miel au
// soir. COLOR.a : 1 si une lumière est tout près derrière.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float soir = clamp(allure_heure.z + allure_heure.w * 0.8 + smoothstep(0.60, 0.72, allure_heure.x) * 0.55, 0.0, 1.0) * max(COLOR.a, 0.75);
	float t = texture(pinceau, UV * 0.35).g;
	float r = smoothstep(0.35, 0.55, fract((UV.x + UV.y) * 0.5 + t * 0.15)) * (1.0 - smoothstep(0.60, 0.80, fract((UV.x + UV.y) * 0.5 + t * 0.15)));
	vec3 ciel = mix(peint_bas.rgb, peint_haut.rgb, 0.45) * (0.75 + r * 0.45);
	vec3 miel = mix(vec3(1.0, 0.58, 0.20), vec3(1.0, 0.80, 0.42), t);
	ALBEDO = vec3(0.0);
	EMISSION = mix(ciel, miel * 1.05, soir * 0.92);
	ALPHA = mix(0.50 + r * 0.25, 0.94, soir);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = 0.0;
	pe_feuille = vec4(0.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
