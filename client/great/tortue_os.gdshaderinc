// La tortue-île et ses petits : chaque sommet suit un ou deux os (TurtleMesh, TurtlePose), déjà
// ramenés au maillage : trois lignes de matrice chacun, dix os par tortue. L'échelle des petits
// y est comprise. Ce qui pousse sur eux plie sous le vent.
uniform vec4 os[120]; // TurtleBrood et leur mère : 4 x TurtlePose.BONES x 3
uniform vec4 yeux = vec4(0.0); // de 0 (fermés) à 1, pour chacun
uniform vec4 couronne = vec4(0.0); // le cœur du feuillage de la mère, et sa part effacée (TurtleActor)
varying vec3 to_corps;  // place dans la pose de fabrication : la peinture y tient
varying vec3 to_haut;   // normale dans la même pose
varying vec3 to_leve;   // normale du corps posé
varying vec4 to_aux;
varying flat float to_genre;
varying flat int to_qui;

// Ses écailles, comme TurtleMesh.SCUTES : milieu (blocs), rayon.
const vec3 ECAILLES[13] = vec3[](vec3(0.0, -5.32, 1.35), vec3(0.12, -2.736, 1.55), vec3(-0.12, 0.152, 1.70), vec3(0.12, 3.04, 1.55), vec3(0.0, 5.548, 1.25),
	vec3(-2.82, -4.18, 1.30), vec3(2.82, -4.18, 1.30), vec3(-3.36, -1.216, 1.50), vec3(3.36, -1.216, 1.50),
	vec3(-3.36, 1.824, 1.50), vec3(3.36, 1.824, 1.50), vec3(-2.70, 4.636, 1.25), vec3(2.70, 4.636, 1.25));

vec3 to_point(int i, vec4 p) {
	return vec3(dot(os[i * 3], p), dot(os[i * 3 + 1], p), dot(os[i * 3 + 2], p));
}

vec3 to_place(vec3 p, vec4 c0) {
	vec4 q = vec4(p, 1.0);
	return mix(to_point(int(c0.x + 0.5), q), to_point(int(c0.y + 0.5), q), c0.z);
}

vec3 to_tourne(vec3 n, vec4 c0) { // les os ne s'étirent pas d'un seul côté
	vec4 q = vec4(n, 0.0);
	return normalize(mix(normalize(to_point(int(c0.x + 0.5), q) + 1e-6), normalize(to_point(int(c0.y + 0.5), q) + 1e-6), c0.z));
}

// L'écaille la plus proche : (blocs de son milieu en x, en z, part de son rayon, laquelle).
vec4 to_ecaille(vec2 p) {
	vec4 r = vec4(0.0, 0.0, 9.0, 0.0);
	for (int i = 0; i < 13; i++) {
		vec2 v = p - ECAILLES[i].xy;
		float d = length(v) / ECAILLES[i].z;
		if (d < r.z) {
			r = vec4(v, d, float(i));
		}
	}
	return r;
}

// Le vent sur l'arbuste et l'herbe : ce qu'il pousse, dans le repère de la mère.
vec3 to_vent(vec3 p, vec4 c0, vec4 c1, vec3 monde_) {
	if (c0.w < 4.5) {
		return p;
	}
	float h = c0.w > 6.5 ? 0.10 : 0.16 * length(vec3(p - to_place(c1.xyz, c0))) * 0.4;
	vec2 v = al_vent(monde_) * c1.w * c1.w * h;
	return p + vec3(v.x, -abs(v.x) * 0.2, v.y);
}

// Ses feuilles effacées se referment sur leur cœur, comme celles d'un arbre ; leur ombre reste.
#define TO_POSER to_corps = VERTEX; to_haut = NORMAL; to_aux = CUSTOM1; to_genre = CUSTOM0.w; to_qui = int(COLOR.b * 3.0 + 0.5); \
	VERTEX = to_place(VERTEX, CUSTOM0); VERTEX = to_vent(VERTEX, CUSTOM0, CUSTOM1, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); \
	NORMAL = to_tourne(NORMAL, CUSTOM0); to_leve = NORMAL; \
	if (couronne.w > 0.0 && to_qui == 0 && int(CUSTOM0.w + 0.5) == 6 && !IN_SHADOW_PASS) { VERTEX = mix(VERTEX, couronne.xyz, smoothstep(0.0, 1.0, couronne.w)); }

// L'œil : x ouvert (0 à 1) à cet endroit, y l'iris, z l'éclat, w le trait de la paupière.
vec4 to_oeil(vec2 q, float ouvert) {
	float bord = mix(-0.62, 0.42, ouvert) - q.x * q.x * 0.28; // la paupière descend, lourde
	float sous = -0.80 + q.x * q.x * 0.35;
	float o = smoothstep(0.05, -0.05, q.y - bord) * smoothstep(-0.05, 0.05, q.y - sous) * step(length(q), 0.93) * step(0.02, ouvert);
	float r = length(q - vec2(0.06, -0.10));
	float iris = smoothstep(0.36, 0.42, r) * smoothstep(0.70, 0.62, r);
	float eclat = smoothstep(0.17, 0.11, distance(q, vec2(0.20, 0.06)));
	return vec4(o, iris, eclat, smoothstep(0.13, 0.03, abs(q.y - bord)) * step(length(q), 0.96));
}

// Sa bouche : un long trait calme, qui remonte un peu à la joue. `l` : place sur la tête.
float to_bouche(vec3 l) {
	float y = -0.42 + 0.17 * smoothstep(-2.0, -1.1, l.z);
	return (1.0 - smoothstep(0.022, 0.050, abs(l.y - y))) * smoothstep(-0.92, -1.15, l.z);
}
