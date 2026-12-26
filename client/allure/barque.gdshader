// Les barques d'une pierre de passage dans l'allure de base et sur les cubes. Voir
// barque.gdshaderinc. COLOR : sRGB.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://client/allure/barque.gdshaderinc"

void vertex() {
	ba_info = INSTANCE_CUSTOM;
	ba_sorte = UV.x;
	ba_ici = VERTEX;
	ba_sommet(VERTEX, NORMAL, UV.x, INSTANCE_CUSTOM, length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz));
}

void fragment() {
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	if (ba_sorte > 4.5) {
		vec3 lueur;
		c = ba_eau(vec4(0.5), lueur);
		EMISSION = lueur;
	} else {
		c = ba_couleur(c);
		EMISSION = ba_lueur(c) * 0.55; // cette allure éclaircit ce qui luit
		if (ba_sorte > 1.5 && ba_sorte < 3.5) {
			BACKLIGHT = c * 0.35;
		}
	}
	ALBEDO = ba_eteint(c);
	ROUGHNESS = 1.0;
}
