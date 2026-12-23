// Sentier discret : le sol à peine usé, semé de poussière d'or qui avance vers
// la pierre et s'éveille avec elle. UV.x en travers (-1 à 1), UV.y longueur
// (blocs), UV2.x : 0 au rivage, 1 à la pierre (voir AllureOutils.ruban).
shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_disabled;
#include "res://client/allure/commun.gdshaderinc"

uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec3 usure : source_color = vec3(0.78, 0.68, 0.45);
uniform vec3 or : source_color = vec3(1.0, 0.78, 0.35);
uniform float force = 0.55;  // présence du sol usé
uniform float lueur = 0.5;   // présence de l'or

varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(bruit, monde.xz * 0.09).r - 0.5;
	float f = texture(bruit, monde.xz * 0.37).r - 0.5;
	float bord = 1.0 - smoothstep(0.35, 0.95, abs(UV.x) + n * 1.1 + f * 0.6);
	float bouts = smoothstep(0.0, 4.0, UV.y) * (1.0 - smoothstep(0.97, 1.0, UV2.x));
	float fil = exp(-pow((UV.x + n * 1.4) * 5.0, 2.0)) * (0.35 + 0.65 * smoothstep(0.2, 1.0, sin(UV.y * 0.5 - TIME * 0.9)));
	float eveil = al_pierre(monde).y;
	ALBEDO = mix(usure, or, fil * 0.6);
	EMISSION = or * fil * lueur * (0.25 + 0.75 * max(eveil, allure_heure.z)) * bouts;
	ALPHA = clamp((bord * force + fil * lueur) * bouts, 0.0, 1.0);
	ROUGHNESS = 1.0;
}
