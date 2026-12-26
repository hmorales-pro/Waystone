// Bancs de poissons (bancs.gd) : tout se calcule ici, aucun poisson n'a de nœud. Un
// banc suit une boucle tordue autour de son point ; chacun y a son retard et son
// écart. Qui nage à travers ouvre le banc, qui se referme derrière.
// MODEL_MATRIX : [3] milieu ; [0] ampleur, vitesse, taille ; [1] écart ; [2] fuite, longueur du banc, 0.
// INSTANCE_CUSTOM : rang (0 à 1), hasard, sorte (0, 1, 2), phase. UV : du nez à la queue, du ventre au dos.
shader_type spatial;
render_mode cull_disabled, specular_disabled, skip_vertex_transform;
#define PE_OMBRE_TENDRE 0.5
#include "res://client/allure/peint/peint.gdshaderinc"
uniform sampler2D carte : filter_linear, repeat_disable;
uniform vec4 nageurs[4]; // xyz du milieu du corps, rayon de fuite
uniform float portee = 34.0;
varying vec3 monde;
varying vec3 teinte;
varying float eclat;

vec3 boucle(float u, float ph) {
	return vec3(sin(u) + 0.40 * sin(2.1 * u + ph), 0.13 * sin(1.7 * u + ph * 2.0), cos(0.83 * u + ph) + 0.36 * sin(1.63 * u - ph));
}

vec3 place(float t, mat4 m, vec4 h) {
	float ampleur = m[0].x;
	float u = (t * m[0].y - h.x * m[2].y) / ampleur + h.w * TAU;
	vec3 ecart = m[1].xyz * (1.0 + 0.22 * sin(t * 0.7 + h.y * 21.0)) + vec3(sin(t * 0.9 + h.y * 40.0), sin(t * 1.1 + h.y * 31.0), cos(t * 0.8 + h.y * 27.0)) * 0.12;
	vec3 p = m[3].xyz + boucle(u, h.w * 17.0) * ampleur + ecart;
	for (int i = 0; i < 4; i++) {
		float r = nageurs[i].w * (0.8 + 0.45 * h.y);
		vec3 e = p - nageurs[i].xyz;
		float l = length(e);
		if (l < r) {
			p += e / max(l, 0.05) * (r - l) * 0.88;
		}
	}
	return p;
}

float sol(vec3 p) {
	return textureLod(carte, (p.xz - peint_carte.xy) / peint_carte.z, 0.0).r + PE_MER;
}

void vertex() {
	mat4 m = MODEL_MATRIX;
	vec4 h = INSTANCE_CUSTOM;
	float t = TIME;
	vec3 p = place(t, m, h);
	vec3 q = place(t + 0.10, m, h);
	float bas = sol(p) + 0.40;
	const float CIEL = PE_MER - 0.42;
	q.y = min(max(q.y, bas), CIEL);
	p.y = min(max(p.y, bas), CIEL);
	vec3 f = normalize(q - p + vec3(0.0001, 0.0, 0.0));
	f = normalize(vec3(f.x, clamp(f.y, -0.45, 0.45), f.z)); // jamais à la verticale
	vec3 d = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	vec3 g = cross(f, d);
	float s = m[0].z * mix(0.80, 1.18, h.y) * (1.0 - smoothstep(portee * 0.78, portee, distance(p.xz, allure_joueur.xz)))
		* smoothstep(-0.05, 0.25, CIEL - bas) * peint_carte.w;
	// Trois silhouettes d'un même maillage : effilée, ronde, haute.
	vec3 v = VERTEX * (h.z < 0.5 ? vec3(0.80, 0.78, 1.15) : (h.z < 1.5 ? vec3(1.10, 1.25, 0.95) : vec3(0.85, 1.62, 0.82)));
	// La nage : une onde qui grandit vers la queue ; plus vive quand il fuit.
	float vif = length(q - p) / 0.10;
	v.x += sin(t * (5.0 + 2.2 * min(vif, 4.0)) + UV.x * 4.2 + h.y * 30.0) * 0.13 * UV.x * UV.x;
	monde = p + (d * v.x + g * v.y + f * v.z) * s;
	vec3 n = normalize(d * NORMAL.x + g * NORMAL.y + f * NORMAL.z);
	VERTEX = (VIEW_MATRIX * vec4(monde, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	eclat = 0.0;
	teinte = vec3(h.z, h.y, 0.0);
}

void fragment() {
	float dos = smoothstep(0.40, 0.66, UV.y);
	vec3 c;
	float argent = 0.0;
	if (teinte.x < 0.5) { // argentins : dos bleu-vert, flanc de nacre
		c = mix(vec3(0.80, 0.90, 0.86), vec3(0.075, 0.260, 0.330), dos);
		c = mix(c, vec3(0.95, 0.72, 0.30), 0.55 * (1.0 - smoothstep(0.02, 0.05, abs(UV.y - 0.46))) * step(UV.x, 0.80));
		c = mix(c, vec3(0.30, 0.47, 0.50), smoothstep(0.80, 0.86, UV.x) * 0.75); // queue et nageoires
		argent = (1.0 - dos) * step(UV.x, 0.84);
	} else if (teinte.x < 1.5) { // dorés : abricot, ventre crème
		c = mix(vec3(0.95, 0.74, 0.42), vec3(0.83, 0.27, 0.080), smoothstep(0.22, 0.72, UV.y));
		c = mix(c, vec3(0.98, 0.86, 0.62), smoothstep(0.80, 0.86, UV.x) * 0.7);
	} else { // rayés : crème et prune
		float raie = smoothstep(0.42, 0.52, abs(fract(UV.x * 3.4 + 0.18 + (UV.y - 0.5) * 0.15) - 0.5) * 2.0);
		c = mix(vec3(0.95, 0.86, 0.62), vec3(0.165, 0.090, 0.180), raie * step(UV.x, 0.84));
		c = mix(c, vec3(0.93, 0.56, 0.16), smoothstep(0.84, 0.88, UV.x));
	}
	// L'œil : un point d'encre cerné de clair.
	float oeil = length((UV - vec2(0.115, 0.56)) * vec2(1.0, 0.42));
	c = mix(c, vec3(0.96, 0.94, 0.86), 1.0 - smoothstep(0.034, 0.042, oeil));
	c = mix(c, vec3(0.012, 0.016, 0.026), 1.0 - smoothstep(0.020, 0.027, oeil));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = 0.10;
	pe_feuille = vec4(vec3(0.0), 0.30);
	IRRADIANCE = vec4(pe_ambiance(n, c) * 1.08, 1.0);
	// Un éclair d'argent quand le flanc se tourne vers le jour.
	float miroir = pow(clamp(dot(n, normalize(allure_soleil.xyz + vec3(0.0, 0.6, 0.0))) * 0.5 + 0.5, 0.0, 1.0), 6.0);
	EMISSION = vec3(0.92, 1.0, 0.94) * argent * miroir * 0.55 * (1.0 - allure_heure.z * 0.75);
	FOG = pe_brume_mer(monde, CAMERA_POSITION_WORLD);
}
