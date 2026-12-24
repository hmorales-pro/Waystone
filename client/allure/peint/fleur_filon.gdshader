// Fleurs d'un rocher de filon éveillé (formes : client/veins/vein_mesh.gd). Une
// corolle crème au cœur d'or, qui garde une lueur courte la nuit ; la tige suit
// le vent. COLOR.a : 1 corolle, 0 tige.
shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#define PE_VERT 0.35
#include "res://client/allure/peint/peint.gdshaderinc"
varying vec3 monde;
varying vec3 teinte;

void vertex() {
	teinte = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	float haut = clamp(VERTEX.y - MODEL_MATRIX[3].y, 0.0, 2.0);
	VERTEX.xz += al_vent(VERTEX) * haut * haut * 0.05;
	monde = VERTEX;
}

void fragment() {
	float t = texture(pinceau, monde.xz * 0.31 + monde.y * 0.23).g - 0.5;
	vec3 c = teinte * (1.0 + t * 0.24);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz);
	n = normalize(n + vec3(0.0, 0.8, 0.0)); // jamais de dessous noir
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = t * 0.3;
	pe_feuille = vec4(c * 0.35, 0.10);
	IRRADIANCE = vec4(pe_ombre(n), 1.0);
	float pres = 1.0 - smoothstep(12.0, 26.0, distance(monde, CAMERA_POSITION_WORLD));
	EMISSION = c * COLOR.a * mix(0.04, 0.40 * mix(0.4, 1.0, pres), max(allure_heure.z, allure_heure.w * 0.4));
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
