// Le géant de mousse dans l'allure de base : aplats d'écorce et de mousse.
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#include "res://client/allure/commun.gdshaderinc"
#include "res://client/great/geant_os.gdshaderinc"

void vertex() {
	GE_POSER
}

void fragment() {
	float n = al_bruit(ge_corps.xz * 1.3 + ge_corps.y * 0.9);
	int genre = int(ge_genre + 0.5);
	vec3 mousse = mix(vec3(0.10, 0.17, 0.045), vec3(0.23, 0.32, 0.09), n * 0.6 + COLOR.r * 0.4);
	vec3 c = genre == 0 ? mix(vec3(0.17, 0.115, 0.075) * (0.7 + 0.6 * n), mousse, smoothstep(0.35, 0.65, ge_leve.y * 0.6 + n * 0.6)) : mousse;
	c = genre == 3 ? vec3(0.035, 0.04, 0.025) : genre == 4 ? vec3(0.16, 0.26, 0.07) * (0.8 + 0.4 * n) : c;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (genre == 3) { // ses lucioles, dans ses yeux
		EMISSION = vec3(1.0, 0.72, 0.34) * smoothstep(0.34, 0.08, distance(ge_aux.xy, vec2(0.16, 0.22))) * 0.22;
	}
}
