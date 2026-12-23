// Ombre de contact : une nappe posée au sol sous une roche, un bois, un objet.
// Elle assombrit ce qu'elle couvre, plus chaud le jour, plus bleu la nuit, et
// s'efface de loin. UV.x : 0 au centre, 1 au bord.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "res://client/allure/commun.gdshaderinc"
varying float loin;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	loin = smoothstep(34.0, 58.0, distance(p, CAMERA_POSITION_WORLD));
	// Un rien vers l'œil : jamais mangée par le sol qu'elle épouse.
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xyz *= 1.0 - 0.012;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float k = (1.0 - smoothstep(0.42, 1.0, UV.x)) * (1.0 - loin);
	vec3 ton = mix(vec3(0.44, 0.35, 0.35), vec3(0.42, 0.46, 0.58), allure_heure.z);
	ALBEDO = mix(vec3(1.0), ton, k);
}
