// Aigrettes dans le vent : le nuage de points tourne en boucle autour de l'œil.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://client/allure/commun.gdshaderinc"
global uniform vec4 peint_halo;
varying float la;

void vertex() {
	vec3 g = INSTANCE_CUSTOM.xyz; // sa place dans la boîte
	const vec3 BOITE = vec3(34.0, 9.0, 34.0);
	vec3 derive = vec3(allure_vent_lieu.z, 0.06 * allure_vent.w, allure_vent_lieu.w) * 0.55;
	vec3 p = g * BOITE + derive + vec3(sin(allure_vent.w * 0.7 + g.x * 40.0), sin(allure_vent.w * 0.5 + g.y * 50.0) * 0.6, cos(allure_vent.w * 0.6 + g.z * 40.0)) * 0.5;
	vec3 o = CAMERA_POSITION_WORLD;
	p = o + mod(p - o, BOITE) - BOITE * vec3(0.5, 0.35, 0.5);
	float d = distance(p, o);
	float t = mix(0.018, 0.034, fract(g.x * 91.0)) * clamp(d * 0.16, 0.4, 1.6);
	la = smoothstep(3.0, 6.5, d) * (1.0 - smoothstep(9.0, 15.0, d)) * smoothstep(64.2, 66.0, p.y);
	vec3 q = p + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * t * 2.6;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(q, 1.0));
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = mix(vec3(1.0, 0.97, 0.88), vec3(0.75, 0.86, 1.0), allure_heure.z);
	float doux = max(1.0 - d, 0.0);
	ALPHA = doux * doux * la * mix(0.55, 0.32, allure_heure.z);
}
