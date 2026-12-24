// Bras en vue subjective (FirstPersonArms) et ce qu'il tient, quand l'allure n'a
// pas sa matière (Allure.matiere_vue) : couleurs des sommets (sRGB), éclairé par
// la scène comme le Passeur vu en troisième personne : le calcul du moteur
// (Burley pour le diffus, GGX pour le reflet, liseré), avec la rugosité, le
// spéculaire et le liseré de son matériau (FirstPersonArms.match_material).
// Dessiné dans la passe transparente (alpha 1, donc plein) : hors du
// prépassage de profondeur, il n'entre pas dans l'occlusion ambiante d'écran
// (SSAO), qui dessinerait un halo sombre autour de la main près d'un mur ; il
// écrit quand même sa profondeur (ses faces se cachent les unes les autres).
shader_type spatial;
render_mode shadows_disabled, depth_draw_always, cull_back;

#include "res://client/avatar/viewmodel_shade.gdshaderinc"

uniform float roughness_value = 0.85;
// Réflectance (0,16 × s²) et liseré (0 : aucun) du matériau d'origine.
uniform float view_specular : hint_range(0.0, 1.0) = 0.5;
uniform float view_rim : hint_range(0.0, 1.0) = 0.0;
uniform float view_rim_tint : hint_range(0.0, 1.0) = 0.0;
const float GLOW_ENERGY = 0.9;

void vertex() {
	VIEW_VERTEX
}

void fragment() {
	held_shade = held_cover();
	vec3 c = COLOR.rgb;
	ALBEDO = mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
	ROUGHNESS = roughness_value;
	SPECULAR = view_specular;
	EMISSION = COLOR.a < 0.5 ? ALBEDO * GLOW_ENERGY : vec3(0.0);
	AO = sky_visibility;
	AO_LIGHT_AFFECT = 0.0;
	ALPHA = 1.0;
}

float schlick_weight(float u) {
	float m = clamp(1.0 - u, 0.0, 1.0);
	float m2 = m * m;
	return m2 * m2 * m;
}

void light() {
	float vis = LIGHT_IS_DIRECTIONAL ? sun_share(normalize((INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz)) : 1.0;
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float ndv = max(dot(NORMAL, VIEW), 1e-4);
	vec3 h = normalize(VIEW + LIGHT);
	float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float ldh = clamp(dot(LIGHT, h), 0.0, 1.0);
	vec3 lit = vis * ATTENUATION * LIGHT_COLOR;
	// Diffus de Burley (celui du moteur par défaut).
	float fd90_minus_1 = 2.0 * ldh * ldh * ROUGHNESS - 0.5;
	float fdv = 1.0 + fd90_minus_1 * schlick_weight(ndv);
	float fdl = 1.0 + fd90_minus_1 * schlick_weight(ndl);
	DIFFUSE_LIGHT += lit * (fdv * fdl * ndl / PI);
	// Liseré : comme le moteur, ni ombre ni angle de la lumière.
	float rim_light = pow(max(1e-4, 1.0 - ndv), max(0.0, (1.0 - ROUGHNESS) * 16.0));
	DIFFUSE_LIGHT += rim_light * view_rim * mix(vec3(1.0), ALBEDO, view_rim_tint) * LIGHT_COLOR;
	// Reflet GGX (Schlick, Smith corrélé), diélectrique.
	float a = ROUGHNESS * ROUGHNESS;
	float k = a / (1.0 - ndh * ndh + ndh * a * ndh * a);
	float d = k * k / PI;
	float g = 0.5 / mix(2.0 * ndl * ndv, ndl + ndv, a);
	float f0 = 0.16 * view_specular * view_specular;
	float f90 = clamp(f0 * 49.5, 0.0, 1.0);
	float f = f0 + (f90 - f0) * schlick_weight(ldh);
	SPECULAR_LIGHT += lit * (d * g * f * ndl * SPECULAR_AMOUNT);
}
