// Charbon qui affleure : des pierres noires taillées à facettes, bleues là où le
// ciel s'y pose, un reflet peint en deux tons vers le soleil. De loin, les
// facettes se fondent en une seule tache sombre.
// Sommets : ReliefMesh._grappe (COLOR : une teinte par facette, normale plate).
shader_type spatial;
render_mode specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"

varying vec3 monde;
varying vec3 normale;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale = NORMAL;
}

void fragment() {
	vec3 n = normalize(normale);
	float dist = distance(monde, CAMERA_POSITION_WORLD);
	float loin = smoothstep(14.0, 44.0, dist);
	vec3 an = abs(n);
	vec2 p = an.y > max(an.x, an.z) ? monde.xz : (an.x > an.z ? monde.zy : monde.xy);
	vec4 t = texture(pinceau, p * 0.42 + 0.3);
	// Noir bleuté ; les facettes tournées vers le ciel tirent vers l'ardoise.
	vec3 c = COLOR.rgb * vec3(0.86, 1.00, 1.42) * (0.78 + t.b * 0.46);
	float ciel = smoothstep(0.05, 0.95, n.y + (t.g - 0.5) * 0.5);
	c = mix(c, c * 1.5 + vec3(0.010, 0.017, 0.036), ciel * (1.0 - loin));
	c = mix(c, vec3(0.016, 0.018, 0.026), loin * 0.75);
	// Reflet : une cassure luit d'un trait large, jamais un point qui clignote.
	vec3 vue = normalize(CAMERA_POSITION_WORLD - monde);
	vec3 h = normalize(vue + allure_soleil.xyz + vec3(0.0, 0.25, 0.0));
	float s = dot(n, h) + (t.g - 0.5) * 0.16;
	float reflet = smoothstep(0.80, 0.86, s) * 0.45 + smoothstep(0.93, 0.96, s) * 0.55;
	c += vec3(0.115, 0.150, 0.225) * reflet * (1.0 - loin * 0.85);
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = (t.g - 0.5) * 0.30;
	pe_feuille = vec4(0.0, 0.0, 0.0, 0.55 * (1.0 - loin));
	IRRADIANCE = vec4(pe_ombre(n) * vec3(0.92, 1.00, 1.16), 1.0);
	// La nuit, un reflet de lune fixe sur les facettes hautes, lisible de près.
	EMISSION = vec3(0.030, 0.042, 0.066) * ciel * allure_heure.z * (1.0 - smoothstep(8.0, 22.0, dist));
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
