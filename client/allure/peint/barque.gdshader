// Barques d'une pierre de passage, peintes : la laine des voiles laisse passer le jour, le
// bois a son fil, l'eau ses coups de pinceau. Mouvement et dessins : barque.gdshaderinc.
// COLOR : sRGB.
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/barque.gdshaderinc"
varying vec3 monde;

void vertex() {
	ba_info = INSTANCE_CUSTOM;
	ba_sorte = UV.x;
	ba_ici = VERTEX;
	ba_sommet(VERTEX, NORMAL, UV.x, INSTANCE_CUSTOM, length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz));
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	bool toile = ba_sorte > 1.5 && ba_sorte < 3.5;
	float t = 0.0;
	vec3 lueur;
	if (ba_sorte > 4.5) {
		vec4 grain = texture(pinceau, ba_ici.xz * 0.9 + 0.31);
		c = ba_eau(grain, lueur);
		t = grain.g - 0.5;
	} else {
		c = ba_couleur(c);
		t = texture(pinceau, vec2(ba_ici.x * 0.8 + ba_ici.z, ba_ici.y * (toile ? 0.7 : 2.2)) + ba_info.x).g - 0.5;
		c *= 1.0 + t * 0.30;
		lueur = ba_lueur(c);
	}
	ALBEDO = ba_eteint(c);
	EMISSION = lueur;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = t * 0.2;
	pe_feuille = vec4(c * (toile ? 0.9 : 0.0), ba_sorte > 4.5 ? 0.0 : 0.35);
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
