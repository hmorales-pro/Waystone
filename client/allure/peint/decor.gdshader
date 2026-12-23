// Petits décors : fougères, roseaux, galets, champignons, feuilles, bois.
// COLOR.a : 1 végétal, 0 bois et pierre. UV.x souplesse, UV.y 1 : pétales.
shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#define PE_VERT 0.45
#include "res://client/allure/peint/peint.gdshaderinc"
varying vec3 monde;
varying vec4 teinte;
varying float haut;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX.xz += al_vent(o) * UV.x * UV.x * 0.22;
	if (COLOR.a > 0.5) {
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.72));
	}
	monde = VERTEX;
	haut = clamp((VERTEX.y - o.y) * 1.6, 0.0, 1.0);
	teinte = INSTANCE_CUSTOM;
}

void fragment() {
	float v = COLOR.a;
	float t = texture(pinceau, monde.xz * 0.21 + monde.y * 0.17).g - 0.5;
	float ton;
	vec3 pied = pe_herbe(monde.xz, vec4(0.0), ton);
	vec3 plante = mix(pied * 0.9, pe_pointe(pied, ton), haut);
	plante = mix(plante, COLOR.rgb * mix(0.9, 1.35, haut), 0.35);
	plante = mix(pe_voile(plante, pe_eveil(monde)), teinte.rgb, UV.y);
	vec3 c = mix(COLOR.rgb * vec3(1.02, 0.98, 1.0), plante, v) * mix(1.0, teinte.a, 0.6);
	c *= 1.0 + t * 0.22;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// Le dessous d'une palme prend la lumière comme son dessus : jamais noir.
	if (!FRONT_FACING && v > 0.5) {
		NORMAL = -NORMAL;
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = t * 0.3;
	pe_feuille = vec4(vec3(0.40, 0.46, 0.10) * v, 0.12);
	IRRADIANCE = vec4(pe_ombre(n), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
