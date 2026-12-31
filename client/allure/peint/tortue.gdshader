// La tortue-île : un galet clair, de grandes écailles rondes usées par la mer, l'herbe rase
// dans leurs joints et sur leur dos ; une peau d'algue sombre, mouchetée. Tout se peint dans
// la pose de fabrication (to_corps). Sous l'eau, la mer lui prend ses couleurs comme au fond.
shader_type spatial;
render_mode specular_disabled, cull_back; // on se tient dans son cou sans en voir le dedans
#define PE_VARIE
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/great/tortue_os.gdshaderinc"
uniform vec4 houle[4]; // Swell.waves : l'eau monte et descend le long d'elle
varying vec3 monde;

const vec3 GALET = vec3(0.500, 0.425, 0.330);
const vec3 GALET_OMBRE = vec3(0.250, 0.205, 0.185);
const vec3 HERBE = vec3(0.150, 0.330, 0.070);
const vec3 HERBE_CLAIRE = vec3(0.370, 0.530, 0.115);
const vec3 PEAU = vec3(0.115, 0.205, 0.150);
const vec3 PEAU_CLAIRE = vec3(0.300, 0.370, 0.215);
const vec3 VENTRE = vec3(0.740, 0.600, 0.380);

vec4 pose(vec3 p, vec3 n, float e) { // le pinceau, posé de trois côtés
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(pinceau, p.zy * e) * w.x + texture(pinceau, p.xz * e + 0.31) * w.y + texture(pinceau, p.xy * e + 0.67) * w.z;
}

void vertex() {
	TO_POSER
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 h = normalize(to_haut);
	vec3 p = to_corps + float(to_qui) * vec3(13.7, 0.0, 5.3);
	int genre = int(to_genre + 0.5);
	vec4 t = pose(p, h, 0.105);
	vec4 g = pose(p, h, 0.40);
	vec3 vert = mix(HERBE, HERBE_CLAIRE, smoothstep(0.30, 0.75, t.g * 0.55 + g.g * 0.35 + 0.05)) * (0.82 + g.b * 0.36);
	vec3 c;
	vec3 lueur = vec3(0.0);
	vec3 nn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_tendre = 0.18;
	pe_vert = 0.0;
	pe_feuille = vec4(0.03, 0.02, 0.01, 0.30);
	pe_touche = (g.g - 0.5) * 0.28 + (t.r - 0.5) * 0.18;
	if (genre == 0) {
		vec4 e = to_ecaille(to_corps.xz + (vec2(t.r, g.r) - 0.5) * 0.55);
		float ton = al_hash(vec2(e.w, float(to_qui)));
		c = mix(GALET_OMBRE, GALET, smoothstep(0.20, 0.66, t.r * 0.55 + t.b * 0.25 + g.g * 0.30)) * (0.88 + ton * 0.24);
		// Des cernes, comme les années d'un galet : à peine, et brossées.
		float cerne = sin(e.z * 15.0 + (g.g - 0.5) * 5.0 + ton * 6.0);
		c *= 1.0 + 0.10 * smoothstep(0.2, 0.9, cerne) * smoothstep(0.25, 0.5, e.z);
		c = mix(c, c * vec3(1.22, 1.14, 1.00), smoothstep(0.75, 0.15, e.z) * 0.45);
		float joint = smoothstep(0.80, 1.02, e.z);
		c = mix(c, GALET_OMBRE * 0.60, smoothstep(0.80, 0.94, e.z) * (1.0 - smoothstep(0.98, 1.10, e.z)) * 0.55);
		// L'herbe : dans les joints d'abord, puis en plaques sur le haut.
		float haut = to_corps.y + (t.g - 0.5) * 1.1;
		float pre = smoothstep(0.42, 0.62, joint * 0.62 + smoothstep(0.55, 0.80, t.g * 0.5 + g.a * 0.35 + ton * 0.18) * 0.48 + (g.g - 0.5) * 0.25) * smoothstep(0.35, 1.05, haut);
		c = mix(c, vert, pre * 0.95);
		pe_vert = pre * 0.5;
		// Bombée, sans un triangle de plus.
		float bombe = smoothstep(0.35, 1.0, e.z) * (1.0 - joint) * 0.45;
		vec3 pousse = mat3(MODEL_MATRIX) * vec3(e.x, 0.0, e.y);
		nn = normalize(nn + pousse / max(length(pousse), 0.01) * bombe);
	} else if (genre == 1) {
		c = VENTRE * (0.72 + 0.35 * t.g + 0.18 * g.g);
		vec2 q = abs(fract(vec2(to_corps.x * 0.24 + 0.5 + (t.g - 0.5) * 0.10, to_corps.z * 0.27 + (t.r - 0.5) * 0.16)) - 0.5);
		c = mix(c, c * vec3(0.62, 0.55, 0.50), smoothstep(0.445, 0.49, max(q.x, q.y)) * 0.6);
	} else if (genre == 2 || genre == 3) {
		c = mix(PEAU, PEAU_CLAIRE, smoothstep(0.35, 0.80, t.g * 0.6 + g.g * 0.35));
		// Mouchetée : de larges taches claires, rondes, serrées sur le dessus.
		vec2 u = genre == 2 && abs(p.x - float(to_qui) * 13.7) > 2.0 ? p.xz * 1.15 : vec2(p.z, atan(h.x, h.y + 0.001) * 1.1) * 1.35;
		vec2 k = floor(u + (g.rg - 0.5) * 0.35);
		vec2 v = fract(u + (g.rg - 0.5) * 0.35) - 0.5 - (vec2(al_hash(k), al_hash(k + 7.3)) - 0.5) * 0.3;
		float tache = smoothstep(0.40, 0.28, length(v)) * step(0.22, al_hash(k + 3.1));
		c = mix(c, PEAU_CLAIRE * vec3(1.30, 1.22, 1.05), tache * 0.42 * smoothstep(-0.25, 0.25, h.y));
		c = mix(c, VENTRE * (0.85 + g.g * 0.25), smoothstep(-0.05, -0.75, h.y + (t.g - 0.5) * 0.4) * 0.85);
		if (genre == 3) {
			c = mix(c, c * vec3(1.28, 1.20, 1.05), smoothstep(-1.5, -2.5, to_aux.z) * 0.55);
			c = mix(c, PEAU * 0.35, to_bouche(to_aux.xyz) * 0.85);
			float nez = 1.0 - smoothstep(0.045, 0.080, length((vec3(abs(to_aux.x), to_aux.yz) - vec3(0.17, 0.06, -2.62)) * vec3(1.0, 1.3, 0.6)));
			c = mix(c, PEAU * 0.35, nez * 0.8);
		}
	} else if (genre == 4) { // l'œil, sombre et doux, sous une paupière lourde
		vec4 o = to_oeil(to_aux.xy, yeux[to_qui]);
		c = PEAU_CLAIRE * (0.90 + g.g * 0.4);
		c = mix(c, PEAU * 0.35, max(o.w, smoothstep(0.86, 0.98, length(to_aux.xy)) * 0.7));
		vec3 dedans = mix(vec3(0.022, 0.016, 0.014), mix(vec3(0.52, 0.30, 0.07), vec3(0.88, 0.62, 0.22), smoothstep(0.3, -0.5, to_aux.y)), o.y);
		c = mix(c, dedans, o.x);
		lueur = vec3(1.0, 0.95, 0.84) * o.x * o.z * mix(0.85, 0.45, allure_heure.z);
		pe_feuille = mix(pe_feuille, vec4(0.0, 0.0, 0.0, -1.0), step(0.5, o.x));
	} else if (genre == 5) {
		c = mix(vec3(0.115, 0.075, 0.055), vec3(0.300, 0.200, 0.125), smoothstep(0.3, 0.7, texture(pinceau, vec2(p.x * 0.8 + p.z * 0.8, p.y * 0.22)).g));
	} else if (genre == 6) {
		c = mix(vec3(0.075, 0.165, 0.050), vec3(0.260, 0.420, 0.100), smoothstep(0.25, 0.80, COLOR.r * 0.45 + g.g * 0.40 + t.r * 0.20));
		pe_feuille = vec4(0.12, 0.17, 0.03, 0.34);
		pe_tendre = 0.34;
		pe_vert = 0.5;
	} else {
		c = mix(HERBE * 0.8, HERBE_CLAIRE * 1.15, COLOR.r * (0.6 + 0.4 * COLOR.g));
		pe_feuille = vec4(0.14, 0.18, 0.03, 0.2);
		pe_tendre = 0.36;
		pe_vert = 0.5;
	}
	// La ligne d'eau : mouillé juste au-dessus, un ourlet d'écume qui monte avec la houle.
	float eau = PE_MER;
	for (int i = 0; i < 4; i++) {
		eau += sin(dot(monde.xz, houle[i].xy) + houle[i].z) * houle[i].w;
	}
	float sur = monde.y - eau;
	float grain = texture(pinceau, monde.xz * 0.21 + monde.y * 0.3 + TIME * 0.006).a - 0.5;
	if (genre < 5) {
		c *= mix(vec3(0.60, 0.64, 0.62), vec3(1.0), smoothstep(0.02, 0.42, sur + grain * 0.5));
		float ourlet = smoothstep(0.075, 0.03, sur + grain * 0.13) * step(PE_MER - 0.02, monde.y) * smoothstep(0.93, 0.70, abs(nn.y));
		c = mix(c, vec3(0.90, 0.88, 0.80), ourlet * 0.80);
	}
	if (monde.y < PE_MER) {
		c *= 1.0 + 0.50 * pe_danse(monde.xz) * smoothstep(0.2, 0.8, nn.y) * exp((monde.y - PE_MER) * 0.10);
	}
	ALBEDO = c;
	EMISSION = lueur;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	IRRADIANCE = vec4(pe_ambiance(nn, ALBEDO), 1.0);
	FOG = monde.y < PE_MER ? pe_brume_mer(monde, CAMERA_POSITION_WORLD) : pe_brume(monde, CAMERA_POSITION_WORLD);
}
