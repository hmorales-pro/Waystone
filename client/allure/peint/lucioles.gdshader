// Lucioles des nuits de prairie : des grains de lumière qui vont et viennent
// au-dessus de l'herbe. UV : coin (-1 à 1) ; UV2.x : hasard. Un seul dessin.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://client/allure/commun.gdshaderinc"
varying float eclat;

void vertex() {
	float a = UV2.x;
	float t = TIME;
	vec3 c = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	c += vec3(sin(t * 0.50 + a * 17.0), sin(t * 0.73 + a * 31.0) * 0.45, cos(t * 0.41 + a * 23.0)) * 0.9;
	eclat = smoothstep(-0.35, 0.65, sin(t * (0.9 + a * 0.5) + a * 50.0)) * smoothstep(0.35, 0.9, allure_heure.z);
	c += (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * 0.20 * step(0.01, eclat);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(c, 1.0));
}

void fragment() {
	float d = length(UV);
	float grain = 1.0 - smoothstep(0.10, 0.24, d);
	float halo = pow(max(1.0 - d, 0.0), 2.5) * 0.35;
	ALBEDO = vec3(1.0, 0.80, 0.36) * (grain * 1.2 + halo) * eclat;
}
