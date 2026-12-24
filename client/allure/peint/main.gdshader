// La main du joueur en vue subjective, sa manche et ce qu'il tient
// (FirstPersonArms) : la matière du Passeur peint (figure.gdshader) et la lumière
// du pays, sans ses ombres (viewmodel_shade). Passe transparente, alpha 1 : comme
// client/avatar/viewmodel.gdshader. Le coup de pinceau est attaché à la forme : il
// ne glisse pas quand on marche.
shader_type spatial;
render_mode specular_disabled, shadows_disabled, depth_draw_always, cull_back;
#define PE_SOLEIL
#include "res://client/avatar/viewmodel_shade.gdshaderinc"
#include "res://client/allure/peint/peint.gdshaderinc"
uniform float bordure = 0.34;
varying vec3 local;

void vertex() {
	local = VERTEX;
	VIEW_VERTEX
}

void fragment() {
	held_shade = held_cover();
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	float t = texture(pinceau, local.xy * 1.9 + local.zz * vec2(1.3, 0.9)).g - 0.5;
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.94) * vec3(1.05, 1.01, 0.97) * (1.0 + t * 0.16);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = t * 0.20 + 0.05;
	pe_feuille = vec4(vec3(0.05, 0.03, 0.02), bordure);
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO) * sky_visibility, 1.0);
	EMISSION = COLOR.a < 0.5 ? c * mix(0.45, 1.6, allure_heure.z) : vec3(0.0);
	ALPHA = 1.0;
}
