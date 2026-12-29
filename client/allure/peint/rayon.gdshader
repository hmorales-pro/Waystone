// Rayons du soleil dans l'eau : de grands voiles pâles qui tombent de la surface dans
// l'axe du soleil, s'ouvrent et se referment (fonds.gd). De jour seulement.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://client/allure/commun.gdshaderinc"
global uniform vec4 peint_eau;
varying float la;

void vertex() {
	vec4 g = INSTANCE_CUSTOM;
	const float BOITE = 26.0;
	float t = TIME;
	vec3 o = CAMERA_POSITION_WORLD;
	vec2 c = g.xy * BOITE;
	c = o.xz + mod(c - o.xz, vec2(BOITE)) - BOITE * 0.5;
	vec3 axe = normalize(vec3(allure_soleil.x * 0.55, max(allure_soleil.y, 0.35), allure_soleil.z * 0.55));
	float long_ = mix(7.0, 12.0, g.z);
	float large = mix(0.9, 2.6, g.w);
	vec3 haut = vec3(c.x, 63.9, c.y);
	vec3 vers = normalize(vec3(o.x - haut.x, 0.0, o.z - haut.z) + 0.001);
	vec3 cote = vec3(-vers.z, 0.0, vers.x);
	vec3 p = haut - axe * long_ * UV.y + cote * (UV.x - 0.5) * large * mix(0.6, 1.8, UV.y);
	float d = distance(c, o.xz);
	la = smoothstep(2.5, 6.0, d) * (1.0 - smoothstep(9.0, 12.8, d));
	la *= smoothstep(0.15, 0.9, 0.5 + 0.5 * sin(t * mix(0.25, 0.5, g.z) + g.w * 30.0));
	la *= (1.0 - allure_heure.z) * allure_soleil.w * smoothstep(0.10, 0.45, allure_soleil.y);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
}

void fragment() {
	float bord = sin(PI * UV.x);
	bord *= 0.65 + 0.35 * sin(UV.x * 11.0 + TIME * 0.35); // plusieurs brins de lumière dans un voile
	float chute = smoothstep(0.0, 0.42, UV.y) * (1.0 - smoothstep(0.35, 1.0, UV.y));
	ALBEDO = (peint_eau.rgb * 0.5 + vec3(0.30, 0.32, 0.20)) * bord * bord * chute * la * 0.42;
}
