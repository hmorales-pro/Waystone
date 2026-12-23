// Passeur et bêtes : aplats doux, dégradé du bas vers le haut, bordure de
// lumière plus franche que sur le décor (on les repère d'un coup d'œil).
// COLOR : couleur des sommets, en sRGB.
shader_type spatial;
render_mode specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
instance uniform float pied = 0.0; // hauteur monde des pieds
uniform float taille = 1.8;
uniform float bordure = 0.55;
varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	float t = texture(pinceau, monde.xy * 0.33 + monde.zz * vec2(0.21, 0.17)).g - 0.5;
	float h = clamp((monde.y - pied) / taille, 0.0, 1.0);
	c *= mix(vec3(0.78, 0.84, 1.00), vec3(1.06, 1.02, 0.97), smoothstep(0.0, 0.8, h + t * 0.3));
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.88) * (1.0 + t * 0.16);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = t * 0.20 + 0.05;
	pe_feuille = vec4(vec3(0.05, 0.03, 0.02), bordure);
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
