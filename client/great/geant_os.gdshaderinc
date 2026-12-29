// Le géant de mousse : chaque sommet suit un ou deux os (GiantMesh, GiantPose.bones), déjà
// ramenés au maillage : trois lignes de matrice chacun. Ses longues mousses pendent toujours
// vers le bas, quel que soit le membre qui les porte, et se balancent au rythme du pas.
uniform vec4 os[45]; // GiantPose.BONES x 3
uniform vec2 elan = vec2(0.0); // ce que le pas pousse les mousses, de côté et en long
varying vec3 ge_corps;  // place dans la pose de fabrication : la peinture y tient
varying vec3 ge_haut;   // normale dans la même pose
varying vec3 ge_leve;   // normale du corps posé (le haut est le haut)
varying vec4 ge_aux;
varying flat float ge_genre;

vec3 ge_point(int i, vec4 p) {
	return vec3(dot(os[i * 3], p), dot(os[i * 3 + 1], p), dot(os[i * 3 + 2], p));
}

vec3 ge_place(vec3 p, vec4 c0) {
	vec4 q = vec4(p, 1.0);
	return mix(ge_point(int(c0.x + 0.5), q), ge_point(int(c0.y + 0.5), q), c0.z);
}

vec3 ge_tourne(vec3 n, vec4 c0) { // les os ne s'étirent pas
	vec4 q = vec4(n, 0.0);
	return normalize(mix(ge_point(int(c0.x + 0.5), q), ge_point(int(c0.y + 0.5), q), c0.z) + 1e-6);
}

vec3 ge_pend(vec3 p, vec4 c0, vec4 c1, vec4 c, float temps) {
	if (abs(c0.w - 2.0) > 0.5) {
		return p;
	}
	vec3 racine = ge_place(c1.xyz, c0);
	vec3 bras = p - racine;
	float l = length(bras);
	float t = c1.w * c1.w;
	float bal = sin(temps * 1.3 + c.g * 6.3 + racine.y * 0.4);
	vec3 bas = vec3(0.05 * bal + elan.x, -1.0, 0.04 * cos(temps * 1.1 + c.g * 9.0) + elan.y);
	bas.xz += normalize(bras.xz + vec2(1e-4)) * 0.16; // jamais dans le corps
	return racine + normalize(mix(bras / max(l, 1e-3), normalize(bas), 0.8 * t * c.a)) * l;
}

#define GE_POSER ge_corps = VERTEX; ge_haut = NORMAL; ge_aux = CUSTOM1; ge_genre = CUSTOM0.w; \
	VERTEX = ge_pend(ge_place(VERTEX, CUSTOM0), CUSTOM0, CUSTOM1, COLOR, TIME); NORMAL = ge_tourne(NORMAL, CUSTOM0); ge_leve = NORMAL;
