// Arbres peints. COLOR : couleur, a = 1 feuillage, 0 bois. UV : souplesse,
// hauteur dans la couronne. INSTANCE_CUSTOM : teinte (rgb), clarté (a).
shader_type spatial;
render_mode specular_disabled, world_vertex_coords, cull_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
varying vec3 monde;
varying vec4 teinte;

void vertex() {
	vec3 pied = MODEL_MATRIX[3].xyz;
	// Dans les ombres (vue sans perspective), les boules s'effacent : il ne reste
	// que les touches, et la lumière passe entre elles, tachetée.
	if ((IN_SHADOW_PASS || PROJECTION_MATRIX[3][3] == 1.0) && COLOR.a > 0.5 && COLOR.a < 0.98) {
		VERTEX = pied;
	}
	VERTEX = pied + (VERTEX - pied) * al_pousse(pied);
	vec2 v = al_vent(VERTEX);
	VERTEX.xz += v * UV.x * 0.15;
	VERTEX.y += sin(allure_vent.w * 2.1 + VERTEX.x * 1.7 + VERTEX.z * 1.3) * UV.x * 0.022;
	monde = VERTEX;
	teinte = INSTANCE_CUSTOM;
}

void fragment() {
	float f = step(0.5, COLOR.a);
	float eveil = pe_eveil(monde);
	vec4 t = texture(pinceau, monde.xz * 0.16 + vec2(monde.y * 0.13, monde.y * 0.09));
	vec3 c = COLOR.rgb;
	vec3 feuille = c * teinte.rgb * teinte.a;
	// Du bas de la couronne, bleuté et profond, au sommet doré.
	float h = clamp(UV.y + (t.g - 0.5) * 0.45, 0.0, 1.0);
	feuille = mix(feuille * vec3(0.56, 0.74, 0.92), feuille * vec3(1.22, 1.12, 0.82), smoothstep(0.05, 0.95, h));
	feuille = pe_voile(feuille, eveil);
	float fil = texture(pinceau, vec2(atan(NORMAL.x, NORMAL.z) * 0.3 + monde.x * 0.2, monde.y * 0.05)).g;
	vec3 bois = c * (0.74 + fil * 0.50) * mix(vec3(0.80, 0.84, 1.02), vec3(1.06, 1.0, 0.94), smoothstep(0.0, 3.0, UV.y * 5.0));
	c = mix(bois, feuille, f);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING && f > 0.5) {
		NORMAL = -NORMAL;
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = (t.g - 0.5) * 0.42 * f + (fil - 0.5) * 0.25 * (1.0 - f);
	pe_feuille = vec4(vec3(0.55, 0.62, 0.14) * f, mix(0.22, 0.16, f));
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO) * mix(1.0, mix(0.72, 1.06, h), f), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
