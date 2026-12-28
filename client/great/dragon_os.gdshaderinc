// Le dragon : chaque sommet suit un ou deux os (DragonMesh, DragonPose.bones). Les os
// arrivent déjà ramenés au maillage : trois lignes de matrice chacun.
uniform vec4 os[189]; // DragonPose.BONES x 3
uniform float mousse_tombee = 0.0; // 0 : il dort sous sa mousse, 1 : elle est tombée
varying vec3 dr_corps;   // place dans la pose de fabrication : la peinture y tient
varying vec3 dr_haut;    // normale dans la même pose
varying vec4 dr_aux;
varying flat float dr_genre;

vec3 dr_point(int i, vec4 p) {
	return vec3(dot(os[i * 3], p), dot(os[i * 3 + 1], p), dot(os[i * 3 + 2], p));
}

// Normale d'un corps étiré : par les cofacteurs, jamais par la matrice elle-même.
vec3 dr_normale(int i, vec3 n) {
	vec3 a = os[i * 3].xyz, b = os[i * 3 + 1].xyz, c = os[i * 3 + 2].xyz;
	return vec3(dot(cross(b, c), n), dot(cross(c, a), n), dot(cross(a, b), n));
}

// À appeler dans vertex() : une fonction n'aurait pas le droit d'écrire les varyings.
vec3 dr_motte(vec3 p, vec4 c0, vec4 c1) { // mousse : chaque motte s'en va à son tour
	return abs(c0.w - 5.0) < 0.5 ? mix(p, c1.xyz, smoothstep(c1.w * 0.6, c1.w * 0.6 + 0.4, mousse_tombee)) : p;
}

vec3 dr_place(vec3 p, vec4 c0) {
	vec4 q = vec4(p, 1.0);
	return mix(dr_point(int(c0.x + 0.5), q), dr_point(int(c0.y + 0.5), q), c0.z);
}

vec3 dr_tourne(vec3 n, vec4 c0) {
	return normalize(mix(normalize(dr_normale(int(c0.x + 0.5), n) + 1e-6), normalize(dr_normale(int(c0.y + 0.5), n) + 1e-6), c0.z));
}

#define DR_POSER dr_corps = VERTEX; dr_haut = NORMAL; dr_aux = CUSTOM1; dr_genre = CUSTOM0.w; \
	VERTEX = dr_place(dr_motte(VERTEX, CUSTOM0, CUSTOM1), CUSTOM0); NORMAL = dr_tourne(NORMAL, CUSTOM0);
