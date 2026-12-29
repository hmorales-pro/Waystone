// Sous l'eau : des poussières qui dérivent et, une sur cinq, une bulle qui monte. La
// nuit, quelques-unes luisent. Le nuage tourne en boucle autour de l'œil (fonds.gd).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://client/allure/commun.gdshaderinc"
global uniform vec4 peint_eau;
varying float la;
varying float bulle;

void vertex() {
	vec4 g = INSTANCE_CUSTOM;
	const vec3 BOITE = vec3(16.0, 9.0, 16.0);
	float t = TIME;
	bulle = step(0.86, g.w);
	vec3 derive = mix(vec3(sin(t * 0.23 + g.x * 40.0) * 0.6 + t * 0.10, sin(t * 0.31 + g.y * 50.0) * 0.4, cos(t * 0.27 + g.z * 40.0) * 0.6),
		vec3(sin(t * 2.6 + g.x * 40.0) * 0.10, t * mix(0.9, 1.5, g.y), cos(t * 2.1 + g.z * 40.0) * 0.10), bulle);
	vec3 o = CAMERA_POSITION_WORLD;
	vec3 p = g.xyz * BOITE + derive;
	p = o + mod(p - o, BOITE) - BOITE * 0.5;
	float d = distance(p, o);
	la = smoothstep(0.8, 2.0, d) * (1.0 - smoothstep(5.5, 8.0, d)) * (1.0 - smoothstep(63.5, 63.9, p.y));
	float taille = mix(mix(0.012, 0.026, fract(g.x * 91.0)), mix(0.016, 0.042, fract(g.y * 57.0)), bulle) * mix(1.0, 1.7, allure_heure.z * (1.0 - bulle));
	vec3 q = p + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * taille * 2.0;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(q, 1.0));
}

void fragment() {
	vec2 v = (UV - 0.5) * 2.0;
	float d = length(v);
	float nuit = allure_heure.z;
	float anneau = smoothstep(0.55, 0.82, d) * (1.0 - smoothstep(0.88, 1.0, d));
	float reflet = 1.0 - smoothstep(0.10, 0.22, distance(v, vec2(-0.34, -0.36)));
	float doux = max(1.0 - d, 0.0);
	vec3 clair = peint_eau.rgb * 1.5 + vec3(0.12, 0.14, 0.12) * (1.0 - nuit);
	ALBEDO = mix(mix(clair, vec3(0.30, 0.95, 0.80), nuit * 0.7), clair * 1.25, bulle);
	ALPHA = la * mix(doux * doux * mix(0.55, 1.0, nuit), max(anneau * 0.42, reflet * 0.8) + (1.0 - smoothstep(0.7, 0.9, d)) * 0.10, bulle);
}
