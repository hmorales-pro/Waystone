// Lueur de l'œil des pierres rallumées. UV : coin (-1 à 1) ; UV2.x : pierre. Elle passe devant
// toute leur roche (`avance`, blocs) et s'efface à leur pied (`pres` : éteinte, puis entière) :
// sinon elle voilerait tout le pays.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://client/allure/commun.gdshaderinc"
uniform float avance;
uniform vec2 pres;
varying float force;

void vertex() {
	int i = int(UV2.x + 0.5);
	vec4 p = i == 0 ? allure_pierre_0 : (i == 1 ? allure_pierre_1 : (i == 2 ? allure_pierre_2 : allure_pierre_3));
	force = max(p.w, 0.0) * mix(0.10, 0.85, max(allure_heure.z, allure_heure.w * 0.5));
	force *= 0.92 + 0.08 * sin(TIME * 0.8);
	vec3 c = p.xyz + vec3(0.0, 2.3, 0.0);
	force *= smoothstep(pres.x, pres.y, distance(CAMERA_POSITION_WORLD, c));
	c += normalize(CAMERA_POSITION_WORLD - c) * avance;
	vec3 q = c + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * 4.4 * step(0.001, force);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(q, 1.0));
}

void fragment() {
	float d = clamp(1.0 - length(UV), 0.0, 1.0);
	ALBEDO = mix(vec3(0.60, 0.62, 0.50), vec3(1.0, 0.72, 0.38), d) * d * d * force;
}
