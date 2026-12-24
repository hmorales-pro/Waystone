// Par la porte ouverte : le dedans d'une maison, sombre et doré, peint sur une
// toile dans l'embrasure. Elle s'efface quand on approche, pour laisser voir et
// entrer ; de dedans, elle n'existe pas. UV : 0 à 1, y vers le haut. COLOR.r : 1
// si une lampe est là.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
const float EFFACE = 3.0; // blocs : plus rien de peint
const float PLEIN = 7.0;
varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float soir = clamp(allure_heure.z + allure_heure.w * 0.8 + smoothstep(0.58, 0.67, allure_heure.x), 0.0, 1.0);
	vec4 t = texture(pinceau, UV * vec2(0.22, 0.44) + 0.13);
	vec4 g = texture(pinceau, UV * vec2(0.55, 0.95) + 0.41);
	float br = (t.g - 0.5) * 0.7 + (g.g - 0.5) * 0.4;
	// Le fond : brun chaud, presque noir sous le linteau.
	vec3 c = mix(vec3(0.120, 0.058, 0.027), vec3(0.030, 0.015, 0.012), smoothstep(0.30, 1.0, UV.y + br * 0.35));
	// La lampe, au fond : une nappe de miel aux bords brossés.
	float d = length((UV - vec2(0.46, 0.60)) * vec2(1.0, 1.25)) + br * 0.16;
	float lampe = mix(0.35, 1.0, COLOR.r) * mix(0.55, 1.0, soir);
	c += vec3(1.00, 0.38, 0.060) * lampe * (1.0 - smoothstep(0.04, 0.52, d)) * 0.62;
	c += vec3(1.0, 0.62, 0.20) * lampe * (1.0 - smoothstep(0.02, 0.17, d)) * 0.55;
	// Le plancher prend le jour de la porte.
	float bas = 1.0 - smoothstep(0.03, 0.17, UV.y + br * 0.05);
	c = mix(c, vec3(0.42, 0.24, 0.10) * mix(0.90, 0.60, soir), bas * 0.75);
	float bord = min(UV.x, 1.0 - UV.x);
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.16, bord));
	ALBEDO = vec3(0.0);
	EMISSION = c;
	ALPHA = 0.94 * smoothstep(EFFACE, PLEIN, distance(monde, CAMERA_POSITION_WORLD));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = 0.0;
	pe_feuille = vec4(0.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
