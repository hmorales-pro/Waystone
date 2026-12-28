// Le dragon des cimes dans l'allure de base : aplats de pierre, de mousse et de miel.
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#include "res://client/allure/commun.gdshaderinc"
#include "res://client/great/dragon_os.gdshaderinc"
uniform float veine = 0.0;
uniform vec3 tete;

void vertex() {
	DR_POSER
}

void fragment() {
	vec3 h = normalize(dr_haut);
	float n = al_bruit(dr_corps.xz * 0.9 + dr_corps.y);
	int genre = int(dr_genre + 0.5);
	vec3 c = vec3(0.33, 0.27, 0.235) * (0.8 + 0.4 * n);
	bool miel = genre == 1 && dr_aux.w < 0.0;
	float m = smoothstep(0.55, 0.75, max(h.y, genre == 1 ? dr_aux.w : -1.0) * 0.7 + n * 0.45);
	c = miel ? vec3(0.80, 0.46, 0.15) : mix(c, vec3(0.26, 0.36, 0.08) * (0.8 + 0.4 * n), genre == 5 ? 1.0 : genre == 3 || genre == 4 ? 0.0 : m);
	if (genre == 6) {
		c = COLOR.rgb * COLOR.rgb;
	}
	if (genre == 3) {
		float r = length(dr_aux.xy);
		float iris = step(0.62, r) * step(r, 0.9);
		c = mix(vec3(0.02, 0.013, 0.012), vec3(0.95, 0.6, 0.15), iris);
		EMISSION = vec3(0.7) * step(distance(dr_aux.xy, vec2(-0.22, 0.30)), 0.15);
	}
	if (genre == 0) {
		float v = (1.0 - smoothstep(0.05, 0.12, abs(dr_corps.x + (n - 0.5) * 0.5))) * step(h.y, -0.1) * step(dr_corps.z, 0.0) * step(-7.4, dr_corps.z);
		c = mix(c, vec3(1.0, 0.62, 0.14), v * veine);
		EMISSION = vec3(1.0, 0.56, 0.16) * v * veine * 0.4;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
