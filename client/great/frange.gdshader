// L'écume autour de la tortue-île, dans l'allure de base.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;
#include "res://client/allure/commun.gdshaderinc"
#include "res://client/great/frange.gdshaderinc"
varying vec3 monde;

void vertex() {
	FR_POSER
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = fr_bord(fr_l);
	float e = fr_ecume(fr_l, d, TIME, al_bruit(monde.xz * 3.1), al_bruit(monde.xz * 1.1 + 9.0), 0.0);
	ALBEDO = vec3(0.92, 0.95, 0.93);
	ALPHA = e * 0.85;
	ROUGHNESS = 1.0;
}
