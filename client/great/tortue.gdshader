// La tortue-île dans l'allure de base : aplats de galet, d'herbe et de peau.
shader_type spatial;
render_mode specular_disabled, cull_back; // on se tient dans son cou sans en voir le dedans
#include "res://client/allure/commun.gdshaderinc"
#include "res://client/great/tortue_os.gdshaderinc"

void vertex() {
	TO_POSER
}

void fragment() {
	float n = al_bruit(to_corps.xz * 1.4 + to_corps.y);
	int genre = int(to_genre + 0.5);
	vec3 herbe = vec3(0.20, 0.36, 0.09) * (0.8 + 0.4 * n);
	vec3 c = vec3(0.42, 0.36, 0.29) * (0.85 + 0.3 * n);
	vec3 peau = vec3(0.20, 0.27, 0.19) * (0.8 + 0.4 * n);
	if (genre == 0) {
		vec4 e = to_ecaille(to_corps.xz);
		c = mix(c, herbe, smoothstep(0.80, 0.98, e.z + (n - 0.5) * 0.2) * smoothstep(0.35, 0.60, to_haut.y));
	} else if (genre == 1) {
		c = vec3(0.60, 0.51, 0.36) * (0.85 + 0.3 * n);
	} else if (genre == 2 || genre == 3) {
		c = mix(peau, vec3(0.52, 0.48, 0.33), smoothstep(0.1, -0.7, to_haut.y));
		c = genre == 3 ? mix(c, c * 0.35, to_bouche(to_aux.xyz)) : c;
	} else if (genre == 4) {
		vec4 o = to_oeil(to_aux.xy, yeux[to_qui]);
		c = mix(mix(peau * 1.15, peau * 0.35, o.w), mix(vec3(0.03, 0.02, 0.02), vec3(0.62, 0.40, 0.12), o.y), o.x);
		EMISSION = vec3(0.7) * o.x * o.z;
	} else if (genre == 5) {
		c = vec3(0.25, 0.17, 0.11);
	} else {
		c = herbe * (genre == 6 ? 0.8 : 1.1);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
