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
	float soir = clamp(allure_heure.z + allure_heure.w * 0.8 + smoothstep(0.58, 0.67, allure_heure.x), 0.0, 1.0) * mix(0.94, 1.0, COLOR.a);
	float t = texture(pinceau, UV * 0.35).g;
	float r = smoothstep(0.35, 0.55, fract((UV.x + UV.y) * 0.5 + t * 0.15)) * (1.0 - smoothstep(0.60, 0.80, fract((UV.x + UV.y) * 0.5 + t * 0.15)));
	vec3 ciel = mix(peint_bas.rgb, peint_haut.rgb, 0.45) * (0.75 + r * 0.45);
	// Miel et braise : plus doré au cœur du carreau, plus roux vers le châssis.
	vec2 q = fract(UV) - 0.5;
	float coeur = 1.0 - smoothstep(0.05, 0.62, length(q * vec2(1.0, 0.85) + vec2(0.0, 0.08)) + (t - 0.5) * 0.18);
	vec3 miel = mix(vec3(0.96, 0.36, 0.065), vec3(1.0, 0.64, 0.19), coeur);
	// Petits bois : une croix par carreau.
	float w = max(fwidth(UV.x), fwidth(UV.y));
	float croix = 1.0 - smoothstep(0.022, 0.022 + w * 1.3 + 0.004, min(abs(q.x), abs(q.y)));
	ALBEDO = vec3(0.0);
	EMISSION = mix(mix(ciel, miel * 1.10, soir * 0.96), mix(vec3(0.20, 0.115, 0.065) * mix(1.0, 0.45, allure_heure.z), vec3(0.42, 0.14, 0.035), soir * 0.6), croix * 0.92);
	ALPHA = mix(mix(0.50 + r * 0.25, 0.97, soir), 1.0, croix);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = 0.0;
	pe_feuille = vec4(0.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
