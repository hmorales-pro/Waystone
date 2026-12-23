// Étoffes du Passeur : la cape respire, l'écharpe file dans le vent (tout se
// calcule ici, dans le monde). Voir habit.gd. COLOR : sRGB.
shader_type spatial;
render_mode specular_disabled, cull_disabled, world_vertex_coords;
#include "res://client/allure/peint/peint.gdshaderinc"
varying vec3 monde;
varying float bas;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 v = al_vent(o);
	float t = allure_vent.w;
	if (UV2.x > 0.5) {
		// Écharpe : le long du vent, retombant un peu, ondulée.
		float s = UV.y;
		float ph = UV2.y * 1.9;
		vec3 dir = normalize(vec3(allure_vent.x, -0.62 + 0.42 * allure_vent.z + 0.10 * sin(t * 0.7 + ph), allure_vent.y));
		vec3 cote = normalize(cross(dir, vec3(0.0, 1.0, 0.0)));
		vec3 haut = cross(cote, dir);
		float l = 0.86 - 0.20 * UV2.y;
		float o1 = sin(s * 5.2 - t * 3.4 + ph) * 0.10 * s;
		float o2 = sin(s * 3.1 - t * 2.1 + ph * 2.0) * 0.13 * s;
		vec3 p = VERTEX + dir * l * s + haut * (o1 + 0.05 * s) + cote * (o2 + (UV2.y - 0.5) * 0.16 * s);
		float tors = sin(s * 3.6 - t * 1.6 + ph) * 0.9;
		vec3 large = haut * cos(tors) + cote * sin(tors);
		VERTEX = p + large * UV.x * mix(0.050, 0.078, s);
		NORMAL = normalize(cross(dir, large));
		bas = s;
	} else {
		float u = UV.y * UV.y;
		VERTEX.xz += (v * 0.10 + allure_vent.xy * 0.035) * u;
		VERTEX += NORMAL * sin(UV.x * 16.0 + t * 2.2) * 0.014 * u;
		bas = UV.y;
	}
	monde = VERTEX;
}

void fragment() {
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.88);
	float t = texture(pinceau, monde.xy * 0.33 + monde.zz * vec2(0.21, 0.17)).g - 0.5;
	c *= mix(vec3(1.07, 1.03, 0.98), vec3(0.86, 0.90, 1.0), bas) * (1.0 + t * 0.2);
	c *= FRONT_FACING ? 1.0 : 0.86; // l'envers (sa normale est déjà retournée)
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = t * 0.2;
	pe_feuille = vec4(c * 0.35, 0.45);
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
