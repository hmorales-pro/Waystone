// Le filon : or terni quand la pierre dort, clair quand elle est rallumée. Il
// s'éclaire de proche en proche depuis la pierre.
const int FI_MAX = 12;
// Tracé sous la terre (xyz, rayon) : personne ne le donne encore. Il servira à
// montrer la veine dans la paroi d'un trou, au pied d'un rocher (fi_paroi).
uniform vec4 filon_points[12];
uniform int filon_nombre = 0;

const vec3 FI_BORD = vec3(0.130, 0.050, 0.022);
const vec3 FI_CORPS = vec3(0.780, 0.360, 0.040);
const vec3 FI_CRETE = vec3(1.000, 0.740, 0.200);
const vec3 FI_TERNI_BORD = vec3(0.130, 0.090, 0.066);
const vec3 FI_TERNI = vec3(0.330, 0.225, 0.110);
const vec3 FI_TERNI_CRETE = vec3(0.570, 0.440, 0.240);

float fi_eveil(vec3 p) {
	return al_eveil(p, 90.0, 14.0);
}

// Couleur du minerai : `k` 0 au bord, 1 sur la crête.
vec3 fi_couleur(float k, float eveil) {
	vec3 a = mix(FI_TERNI_BORD, FI_BORD, eveil);
	vec3 b = mix(FI_TERNI, FI_CORPS, eveil);
	vec3 c = mix(FI_TERNI_CRETE, FI_CRETE, eveil);
	return mix(mix(a, b, smoothstep(0.08, 0.40, k)), c, smoothstep(0.55, 0.95, k));
}

// Lueur : une braise sous la crête, qui respire très lentement et avance vers
// la source. Jamais un clignotement.
vec3 fi_lueur(vec3 p, float k, float eveil) {
	vec2 q = al_pierre(p);
	float onde = 0.80 + 0.20 * sin(q.x * 0.55 + TIME * 0.7);
	return vec3(1.0, 0.56, 0.16) * smoothstep(0.35, 1.0, k) * eveil * onde * mix(0.26, 0.62, max(allure_heure.z, allure_heure.w * 0.5));
}

// Filon dans la paroi d'un trou : là où le tracé souterrain la traverse.
void fi_paroi(vec3 p, vec3 n, inout vec3 c, inout vec3 lueur) {
	float d = 1000.0;
	float r = 1.0;
	for (int i = 0; i < filon_nombre - 1; i++) {
		vec3 a = filon_points[i].xyz;
		vec3 b = filon_points[i + 1].xyz;
		vec3 ab = b - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.001), 0.0, 1.0);
		float e = distance(p, a + ab * t);
		if (e < d) {
			d = e;
			r = mix(filon_points[i].w, filon_points[i + 1].w, t);
		}
	}
	if (d > r * 3.5) {
		return;
	}
	// Bandes tordues autour du cœur, plus fines en s'éloignant.
	vec4 t0 = texture(pinceau, vec2(p.x + p.z, p.y * 1.4 - p.z * 0.4) * 0.11);
	float onde = (t0.r - 0.5) * 2.2 + (t0.a - 0.5) * 0.7;
	float bande = abs(fract((p.y * 0.9 + (p.x - p.z) * 0.38 + onde) / max(r * 1.15, 0.2)) - 0.5) * 2.0;
	float dedans = 1.0 - smoothstep(r * 1.2, r * 3.2, d);
	float k = smoothstep(1.0 - 0.62 * dedans, 1.0 - 0.30 * dedans, bande) * step(0.05, dedans);
	float ombre = smoothstep(1.0 - 0.85 * dedans, 1.0 - 0.62 * dedans, bande);
	float ev = fi_eveil(p);
	c = mix(c, c * 0.62, ombre * 0.8);
	c = mix(c, fi_couleur(k, ev), smoothstep(0.05, 0.30, k));
	lueur = fi_lueur(p, k, ev);
}
