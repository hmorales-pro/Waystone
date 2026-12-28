// Le dragon des cimes : pierre de crête, lauzes et mousse en fleur. Tout se peint dans la
// pose de fabrication (dr_corps) : quand il bouge, rien ne glisse sur lui. Le dessous des
// ailes est de miel, et le soleil passe un peu au travers.
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#define PE_VARIE
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/great/dragon_os.gdshaderinc"
uniform float veine = 0.0; // la veine d'or du poitrail : 0 il dort, 1 il est éveillé
uniform float ailes = 0.0; // 0 repliées (le miel ne se voit pas), 1 ouvertes
uniform vec3 tete; // milieu de la tête dans la pose de fabrication
varying vec3 monde;

const vec3 PIERRE = vec3(0.330, 0.268, 0.235);
const vec3 PIERRE_OMBRE = vec3(0.205, 0.165, 0.165);
const vec3 VENTRE = vec3(0.560, 0.440, 0.315);
const vec3 MOUSSE = vec3(0.170, 0.335, 0.070);
const vec3 MOUSSE_CLAIRE = vec3(0.400, 0.560, 0.120);
const vec3 MIEL = vec3(0.800, 0.460, 0.150);

vec4 pose(vec3 p, vec3 n, float e) { // le pinceau, posé de trois côtés
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(pinceau, p.zy * e) * w.x + texture(pinceau, p.xz * e + 0.31) * w.y + texture(pinceau, p.xy * e + 0.67) * w.z;
}

void vertex() {
	DR_POSER
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 h = normalize(dr_haut);
	vec3 p = dr_corps;
	vec4 t = pose(p, h, 0.115);
	vec4 g = pose(p, h, 0.37);
	int genre = int(dr_genre + 0.5);
	vec3 c = mix(PIERRE_OMBRE, PIERRE, smoothstep(0.25, 0.70, t.r * 0.6 + t.b * 0.25 + g.g * 0.25));
	vec3 lueur = vec3(0.0);
	float mousse = 0.0;
	float haut = h.y;
	pe_tendre = 0.18;
	pe_vert = 0.0;
	pe_feuille = vec4(0.03, 0.02, 0.01, 0.42);
	pe_touche = (g.g - 0.5) * 0.30 + (t.r - 0.5) * 0.20;
	if (genre == 0 || genre == 2 || genre == 7) {
		// Pierre : de larges coups de brosse en long, et des lits comme dans la crête.
		float lit = texture(pinceau, vec2(p.z * 0.045 + p.x * 0.02, p.y * 0.26)).b;
		c *= 0.84 + lit * 0.34;
		c = mix(c, VENTRE * (0.85 + g.g * 0.3), smoothstep(0.15, -0.62, haut + (t.g - 0.5) * 0.5) * (genre == 7 ? 0.0 : 0.85));
		mousse = smoothstep(0.50, 0.74, haut * 0.62 + t.r * 0.52 + (g.a - 0.5) * 0.35);
	}
	if (genre == 1) {
		float dessus = dr_aux.w;
		float miel = smoothstep(0.1, -0.1, dessus) * step(dr_aux.z, 19.5) * ailes;
		// Rangs de lauzes qui se recouvrent, taillés à la main.
		float n0 = fract(dr_aux.z * 0.37);
		float v = dr_aux.y * 2.6 + (g.g - 0.5) * 0.22 + n0;
		float rang = floor(v);
		float u = dr_aux.x * 2.2 + rang * 0.47 + n0 * 3.0 + (g.r - 0.5) * 0.2;
		vec2 q = vec2(fract(u), fract(v));
		float joint = max(smoothstep(0.88, 0.985, q.y), smoothstep(0.045, 0.0, min(q.x, 1.0 - q.x)) * 0.8);
		float ton = al_hash(vec2(floor(u) + dr_aux.z * 7.0, rang));
		float pans = step(dr_aux.z, 19.5);
		c *= 0.92 + (ton - 0.5) * 0.30 * pans + (g.b - 0.4) * 0.30;
		c = mix(c, c * vec3(1.20, 1.10, 0.96), smoothstep(0.35, 0.0, q.y) * 0.5 * pans);
		c = mix(c, PIERRE_OMBRE * 0.55, joint * 0.62 * pans);
		mousse = smoothstep(0.62, 0.86, max(haut * 0.7, dessus) * 0.62 + t.r * 0.60 - joint * 0.1 + (g.a - 0.5) * 0.4) * (1.0 - miel);
		vec3 m = MIEL * (0.80 + t.g * 0.42 + (ton - 0.5) * 0.14);
		m = mix(m, m * vec3(0.62, 0.48, 0.42), joint * 0.45);
		m = mix(m, m * vec3(0.80, 0.62, 0.55), smoothstep(1.2, 0.0, dr_aux.y) * 0.4);
		c = mix(c, m, miel);
		pe_feuille = mix(pe_feuille, vec4(0.30, 0.15, 0.035, 0.30), miel);
		pe_tendre = mix(0.18, 0.42, miel);
	}
	if (genre == 5) {
		mousse = 1.0;
	}
	if (genre == 2) { // la bouche : un trait qui remonte vers la joue
		vec3 l = p - tete;
		float bout = smoothstep(-0.52, -0.62, l.z);
		float y = -0.45 + 0.46 * pow(clamp((l.z + 2.08) / 1.5, 0.0, 1.0), 0.85);
		float trait = (1.0 - smoothstep(0.022, 0.045, abs(l.y - y))) * bout;
		c = mix(c, PIERRE_OMBRE * 0.45, trait * mix(0.85, 0.25, 1.0 - mousse_tombee));
		float nez = 1.0 - smoothstep(0.045, 0.075, length((vec3(abs(l.x), l.y, l.z) - vec3(0.26, 0.05, -1.96)) * vec3(1.0, 1.3, 0.7)));
		c = mix(c, PIERRE_OMBRE * 0.45, nez * 0.8);
		c = mix(c, c * vec3(1.18, 1.10, 1.0), smoothstep(-1.0, -2.0, l.z) * 0.6);
		mousse *= smoothstep(-1.25, -0.45, l.z + (g.g - 0.5) * 0.7);
	}
	// Tant qu'il dort, la mousse l'a presque tout couvert, museau et paupières compris : un rocher.
	float songe = 1.0 - mousse_tombee;
	if (genre == 0 || genre == 2 || genre == 4 || genre == 7) {
		mousse = max(mousse, songe * smoothstep(-0.02, 0.26, haut * 0.55 + t.r * 0.45 + (g.a - 0.5) * 0.45 + songe * 0.12));
	}
	vec3 vert = mix(MOUSSE, MOUSSE_CLAIRE, smoothstep(0.30, 0.75, t.g * 0.5 + g.g * 0.35 + h.y * 0.18)) * (0.82 + g.b * 0.36);
	if (genre == 4) {
		c = mix(PIERRE, VENTRE, 0.5) * (0.95 + g.g * 0.3);
	}
	c = mix(c, vert, mousse * 0.94);
	pe_vert = mousse * 0.5;
	pe_touche += mousse * (g.g - 0.45) * 0.25;
	if (genre == 3) { // l'œil : sombre et doux, cerclé d'or
		float r = length(dr_aux.xy);
		float iris = smoothstep(0.60, 0.68, r) * (1.0 - smoothstep(0.86, 0.94, r));
		vec3 or_ = mix(vec3(0.80, 0.42, 0.06), vec3(1.0, 0.72, 0.22), smoothstep(-0.4, 0.6, -dr_aux.y));
		c = mix(vec3(0.020, 0.013, 0.012), or_, iris);
		c = mix(c, vec3(0.10, 0.045, 0.02), smoothstep(0.62, 0.1, distance(dr_aux.xy, vec2(0.05, -0.42))) * 0.9 * (1.0 - iris));
		float eclat = 1.0 - smoothstep(0.13, 0.17, distance(dr_aux.xy, vec2(-0.22, 0.30)));
		eclat = max(eclat, 0.7 * (1.0 - smoothstep(0.05, 0.08, distance(dr_aux.xy, vec2(0.24, -0.22)))));
		lueur = vec3(1.0, 0.95, 0.84) * eclat * mix(0.85, 0.40, allure_heure.z) + or_ * iris * mix(0.10, 0.16, allure_heure.z);
		pe_feuille = vec4(0.0, 0.0, 0.0, -1.0);
	} else if (genre == 6) {
		c = COLOR.rgb * COLOR.rgb * mix(0.75, 1.0, dr_aux.x);
		c = mix(vec3(0.85, 0.52, 0.10), c, smoothstep(0.25, 0.45, dr_aux.x));
	} else if (genre == 0 && veine > 0.0) {
		// Une seule veine, du poitrail à la gorge, avec deux rameaux.
		float x = p.x + (t.r - 0.5) * 0.55 + (g.a - 0.5) * 0.10;
		float bas_ = smoothstep(0.10, -0.35, h.y);
		float long_ = smoothstep(1.2, -0.6, p.z) * smoothstep(-8.2, -6.4, p.z);
		float w = mix(0.03, 0.085, long_) * (0.6 + g.g * 0.8);
		float d = min(abs(x), min(abs(x - (p.z + 2.4) * 0.42), abs(x + (p.z + 1.0) * 0.36)) + 0.035);
		float k = (1.0 - smoothstep(w * 0.45, w, d)) * bas_ * long_;
		float bord = (1.0 - smoothstep(w, w * 2.0, d)) * bas_ * long_;
		c = mix(c, vec3(0.13, 0.05, 0.022), bord * 0.6 * veine);
		c = mix(c, vec3(1.0, 0.62, 0.14), k * veine);
		lueur += vec3(1.0, 0.56, 0.16) * k * veine * (0.8 + 0.2 * sin(TIME * 0.7 + p.z * 0.5)) * mix(0.30, 0.85, allure_heure.z);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 nn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	IRRADIANCE = vec4(pe_ambiance(nn, ALBEDO), 1.0);
	EMISSION = lueur;
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
