// Bancs de poissons (bancs.gd) : tout se calcule ici, aucun poisson n'a de nœud. Un
// banc suit une boucle autour de son point, d'un même côté ; chacun y a son retard et son
// écart. Qui nage à travers ouvre le banc, qui se referme derrière.
// MODEL_MATRIX : [0] ampleur, vitesse d'angle, taille ; [1] écart ; [2].x retard (rad de boucle) ; [3] milieu.
// INSTANCE_CUSTOM : rang (0 à 1), hasard, sorte (0, 1, 2), phase. UV : du nez à la queue, du ventre au dos.
shader_type spatial;
render_mode cull_disabled, specular_disabled, skip_vertex_transform;
#define PE_OMBRE_TENDRE 0.5
#include "res://client/allure/peint/peint.gdshaderinc"
uniform sampler2D carte : filter_linear, repeat_disable;
uniform vec4 nageurs[4]; // les pieds, rayon de fuite (bancs.gd)
uniform float portee = 34.0;
uniform float la = 1.0; // 0 : effacés, le temps de se remettre à l'heure
uniform float heure = 0.0; // celle du monde (s), repliée à WS.FISH_CYCLE : la même pour tous
varying vec3 monde;
varying vec3 teinte;

const float TOUR = 6.283185307 / 21600.0; // un tour par WS.FISH_CYCLE : le pli tombe juste
const float CORPS = 1.5; // des pieds à la tête (Bancs.CORPS)

// Les mêmes que Bancs.boucle, allant et place (testé).
vec3 boucle(float u, float ph) {
	return vec3(sin(u) + 0.22 * sin(2.1 * u + ph) + 0.45 * sin(0.3 * u + 2.0 * ph), 0.13 * sin(1.7 * u + 2.0 * ph), cos(u) + 0.20 * sin(1.6 * u - ph) + 0.45 * cos(0.4 * u + 3.0 * ph));
}

vec3 allant(float u, float ph) {
	return vec3(cos(u) + 0.462 * cos(2.1 * u + ph) + 0.135 * cos(0.3 * u + 2.0 * ph), 0.221 * cos(1.7 * u + 2.0 * ph), -sin(u) + 0.32 * cos(1.6 * u - ph) - 0.18 * sin(0.4 * u + 3.0 * ph));
}

float sol(vec3 p) {
	return textureLod(carte, (p.xz - peint_carte.xy) / peint_carte.z, 0.0).r + PE_MER;
}

void vertex() {
	mat4 m = MODEL_MATRIX;
	vec4 h = INSTANCE_CUSTOM;
	float ph = h.w * 17.0;
	float sens = sign(m[0].y);
	float u = heure * m[0].y + h.w * TAU;
	float le_sien = u - (h.x - 0.5) * m[2].x * sens;
	vec3 p = m[3].xyz + boucle(le_sien, ph) * m[0].x + m[1].xyz * (1.0 + 0.22 * sin(heure * 2406.0 * TOUR + h.y * 21.0))
		+ vec3(sin(heure * 3094.0 * TOUR + h.y * 40.0), sin(heure * 3781.0 * TOUR + h.y * 31.0), cos(heure * 2750.0 * TOUR + h.y * 27.0)) * 0.12;
	// Le cap du banc, et le sien à vingt degrés près.
	vec3 f = allant(u, ph) * sens;
	vec3 g0 = allant(le_sien, ph) * sens;
	float a = clamp(atan(f.x * g0.z - f.z * g0.x, dot(f.xz, g0.xz)), -0.349, 0.349);
	float vif = length(g0) * abs(m[0].y) * m[0].x;
	f = normalize(vec3(f.x * cos(a) - f.z * sin(a), 0.0, f.x * sin(a) + f.z * cos(a)));
	f.y = clamp(g0.y / max(length(g0.xz), 0.2), -0.35, 0.35);
	for (int i = 0; i < 4; i++) {
		float r = nageurs[i].w * (0.8 + 0.4 * h.y);
		vec3 e = p - nageurs[i].xyz;
		e.y -= clamp(e.y, 0.0, CORPS); // de tout le corps, des pieds à la tête
		float l = length(e);
		if (l < r) {
			p += e / max(l, 0.05) * (r - l) * 0.90;
			f += e / max(l, 0.05) * (1.0 - l / r) * 1.4;
			vif += 2.2 * (1.0 - l / r);
		}
	}
	const float CIEL = PE_MER - 0.42;
	float bas = sol(p) + 0.40;
	p.y = min(max(p.y, bas), CIEL);
	f = normalize(f + vec3(0.0001, 0.0, 0.0));
	f = normalize(vec3(f.x, clamp(f.y, -0.40, 0.40), f.z)); // jamais à la verticale
	vec3 d = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	vec3 g = cross(f, d);
	float s = m[0].z * mix(0.80, 1.18, h.y) * (1.0 - smoothstep(portee * 0.78, portee, distance(p.xz, allure_joueur.xz)))
		* smoothstep(-0.05, 0.25, CIEL - bas) * peint_carte.w * la;
	// Trois silhouettes d'un même maillage : effilée, ronde, haute, et la queue de chacune.
	vec3 v = VERTEX;
	float creux = step(0.92, UV.x) * step(UV.x, 0.95); // entre les lobes de la queue
	float bout = step(0.96, UV.x);
	if (h.z < 0.5) {
		v *= vec3(0.95, 0.84, 1.12);
	} else if (h.z < 1.5) {
		v.z -= creux * 0.09;
		v *= vec3(1.15, 1.16, 0.95);
	} else {
		v.z -= creux * 0.12 - step(0.99, UV.x) * 0.05;
		v.y *= 1.0 + bout * 0.30 * step(-0.40, VERTEX.z); // les nageoires du dos et du ventre, en voiles
		v.z -= bout * 0.10 * step(-0.40, VERTEX.z);
		v *= vec3(0.80, 1.52, 0.84);
	}
	// La nage : une onde qui grandit vers la queue ; plus vive quand il fuit.
	v.x += sin(TIME * (5.0 + 2.2 * min(vif, 4.0)) + UV.x * 4.2 + h.y * 30.0) * 0.12 * UV.x * UV.x;
	monde = p + (d * v.x + g * v.y + f * v.z) * s;
	vec3 n = normalize(d * NORMAL.x + g * NORMAL.y + f * NORMAL.z);
	VERTEX = (VIEW_MATRIX * vec4(monde, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	teinte = vec3(h.z, h.y, 0.0);
}

void fragment() {
	float dos = smoothstep(0.40, 0.66, UV.y);
	vec3 c;
	float argent = 0.0;
	if (teinte.x < 0.5) { // argentins : dos bleu-vert, flanc de nacre
		c = mix(vec3(0.80, 0.90, 0.86), vec3(0.075, 0.260, 0.330), dos);
		c = mix(c, vec3(0.95, 0.72, 0.30), 0.55 * (1.0 - smoothstep(0.02, 0.05, abs(UV.y - 0.46))) * step(UV.x, 0.80));
		c = mix(c, vec3(0.90, 0.68, 0.26), smoothstep(0.80, 0.86, UV.x) * 0.85); // queue et nageoires, du même or
		argent = (1.0 - dos) * step(UV.x, 0.84);
	} else if (teinte.x < 1.5) { // dorés : abricot, ventre crème
		c = mix(vec3(0.95, 0.74, 0.42), vec3(0.83, 0.27, 0.080), smoothstep(0.22, 0.72, UV.y));
		c = mix(c, mix(vec3(0.90, 0.40, 0.12), vec3(1.00, 0.84, 0.54), smoothstep(0.87, 0.99, UV.x)), smoothstep(0.80, 0.86, UV.x) * 0.9);
	} else { // rayés : crème et prune
		float raie = smoothstep(0.42, 0.52, abs(fract(UV.x * 3.4 + 0.18 + (UV.y - 0.5) * 0.15) - 0.5) * 2.0);
		c = mix(vec3(0.95, 0.86, 0.62), vec3(0.165, 0.090, 0.180), raie * step(UV.x, 0.84));
		c = mix(c, vec3(0.93, 0.56, 0.16), smoothstep(0.84, 0.88, UV.x));
	}
	float voile = smoothstep(0.84, 0.87, UV.x);
	// Des rais dans les nageoires, partis de leur pied ; l'ouïe, d'un trait.
	c *= 1.0 - voile * 0.20 * step(abs(UV.y - 0.5), 0.17) * smoothstep(0.35, 0.65, abs(fract((UV.y - 0.5) / max(UV.x - 0.80, 0.02) * 2.6) - 0.5) * 2.0);
	c *= 1.0 - 0.24 * (1.0 - smoothstep(0.004, 0.016, abs(UV.x - 0.250 + (UV.y - 0.52) * (UV.y - 0.52) * 0.40))) * smoothstep(0.14, 0.30, UV.y) * (1.0 - smoothstep(0.62, 0.80, UV.y));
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
	// Une nageoire est mince : le jour la traverse, d'un côté comme de l'autre.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, voile * 0.75));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = 0.10;
	pe_feuille = vec4(vec3(0.0), 0.30);
	IRRADIANCE = vec4(pe_ambiance(n, c) * 1.08, 1.0);
	// Un éclair d'argent quand le flanc se tourne vers le jour.
	float miroir = pow(clamp(dot(n, normalize(allure_soleil.xyz + vec3(0.0, 0.6, 0.0))) * 0.5 + 0.5, 0.0, 1.0), 6.0);
	EMISSION = vec3(0.92, 1.0, 0.94) * argent * miroir * 0.55 * (1.0 - allure_heure.z * 0.75);
	FOG = pe_brume_mer(monde, CAMERA_POSITION_WORLD);
}
