// « L'aventure peinte » : ce que partagent toutes ses matières. Une seule
// lumière (deux ou trois tons à limite tendre, ombres colorées, bordure de
// lumière, contre-jour des feuilles), une seule brume, une seule couleur
// d'herbe pour le sol et pour les brins.
// La matière règle `pe_touche`, `pe_feuille`, `pe_bord` dans fragment() (par
// pe_peindre), puis inclut la fonction light() d'ici.
#include "res://client/allure/commun.gdshaderinc"

global uniform vec4 peint_ombre;  // lumière du ciel dans l'ombre (rgb linéaire)
global uniform vec4 peint_rebond; // lumière renvoyée par le sol
global uniform vec4 peint_brume;  // lointains (rgb), densité (a)
global uniform vec4 peint_halo;   // brume vers le soleil (rgb), force (a)
global uniform vec4 peint_haut;   // haut du ciel
global uniform vec4 peint_bas;    // horizon
global uniform vec4 peint_carte;  // carte des hauteurs : coin (x, z), côté, 1 si prête
global uniform vec4 peint_eau;    // eau claire à cette heure (rgb linéaire) ; a : blocs d'eau au-dessus de l'œil, 0 à l'air libre

// Pinceau : r taches douces, g coups larges, b éclats (roche), a grain fin.
uniform sampler2D pinceau : filter_linear_mipmap, repeat_enable;

varying float pe_touche; // décale la limite de la lumière (coup de pinceau)
varying vec4 pe_feuille; // lumière qui traverse (rgb), bordure de lumière (a ; -1 : ni bordure ni limite chaude)

// Part de lumière gardée dans l'ombre portée (feuillages : le soleil filtre ;
// partout un peu : une ombre reste chaude), et part de vert : sous une lumière
// très dorée, l'herbe et les feuilles restent vertes au lieu de brunir.
// PE_VARIE : la matière les règle elle-même, point par point.
// PE_DOS : elle dit où l'ombre portée se tait (un pan qui tourne le dos à l'astre).
#ifdef PE_DOS
varying float pe_dos;
#endif
#ifdef PE_VARIE
varying float pe_tendre;
varying float pe_vert;
#else
#ifndef PE_OMBRE_TENDRE
#define PE_OMBRE_TENDRE 0.16
#endif
#ifndef PE_VERT
#define PE_VERT 0.0
#endif
#endif

const float PE_MER = 64.0;

// L'eau, du clair de la surface au bleu profond ; `prof` : blocs sous la mer.
vec3 pe_couleur_eau(float prof) {
	return peint_eau.rgb * mix(vec3(1.0), vec3(0.16, 0.40, 0.70), smoothstep(-3.0, 20.0, prof));
}

// Vu du dedans, tout se perd dans l'eau, vers le clair en haut, vers le bleu en
// bas. La couleur ne dépend que d'où l'on regarde : loin, plus rien ne se découpe.
vec4 pe_dans_l_eau(vec3 p, vec3 oeil) {
	vec3 v = p - oeil;
	float l = length(v);
	float vers = v.y / max(l, 0.001);
	float sous = max(PE_MER - oeil.y, 0.0);
	if (vers > 0.0) {
		l = min(l, sous / max(vers, 0.001)); // au-delà de la surface, c'est l'air
	}
	return vec4(pe_couleur_eau(sous - vers * 15.0), 1.0 - exp(-l * 0.020 - l * l * 0.0010));
}

// Vu d'en haut, à travers la mer : ce que l'eau prend au fond avant qu'il arrive à
// l'œil, puis la brume `b` par-dessus.
vec4 pe_a_travers(vec3 p, vec3 oeil, vec4 b) {
	float prof = max(PE_MER - p.y, 0.0);
	float raide = max((oeil.y - p.y) / max(distance(p, oeil), 0.001), 0.35);
	float a = 1.0 - exp(-prof / raide * 0.075);
	vec3 c = peint_eau.rgb * mix(vec3(1.0), vec3(0.10, 0.25, 0.63), smoothstep(2.0, 11.0, prof));
	float tout = 1.0 - (1.0 - a) * (1.0 - b.a);
	return vec4((c * a * (1.0 - b.a) + b.rgb * b.a) / max(tout, 0.001), tout);
}

// Lumière qui danse sur le fond : un filet clair qui se fait et se défait.
float pe_danse(vec2 p) {
	float t = TIME;
	float soleil = mix(0.30, 1.0, smoothstep(0.10, 0.65, allure_soleil.y));
	float a = texture(pinceau, p * 0.17 + vec2(t * 0.013, t * 0.008)).g;
#ifdef PE_SIMPLE
	return smoothstep(0.50, 0.80, a) * soleil;
#else
	float b = texture(pinceau, p * 0.205 - vec2(t * 0.010, -t * 0.014) + 0.37).g;
	return smoothstep(0.42, 0.60, min(a, b)) * soleil;
#endif
}

// Brume peinte : plans bleutés qui se succèdent, dorée du côté du soleil. Les
// lointains gardent toujours une part de leur couleur.
vec4 pe_brume(vec3 p, vec3 oeil) {
	if (peint_eau.a > 0.0) {
		return pe_dans_l_eau(p, oeil);
	}
	vec3 v = p - oeil;
	float l = length(v);
	vec3 d = v / max(l, 0.001);
	float bas = exp(-max(p.y - PE_MER - 2.0, 0.0) * 0.012);
	float a = 1.0 - exp(-max(l - 32.0, 0.0) * peint_brume.a * mix(0.55, 1.18, bas));
	a *= mix(0.80, 0.93, bas);
	// Tout au bout, la mer et les terres se perdent dans l'horizon.
	float bout = smoothstep(420.0, 1900.0, l);
	a = mix(a, 1.0, bout);
	float s = max(dot(normalize(vec3(d.x, d.y * 0.6, d.z)), allure_soleil.xyz), 0.0);
	vec3 c = mix(mix(peint_brume.rgb, peint_bas.rgb, bout * 0.75), peint_halo.rgb, pow(s, 4.0) * peint_halo.a);
	return vec4(c, a);
}

// La même, pour ce qui pousse ou nage sous la mer.
vec4 pe_brume_mer(vec3 p, vec3 oeil) {
	vec4 b = pe_brume(p, oeil);
	return peint_eau.a > 0.0 ? b : pe_a_travers(p, oeil, b);
}

// Plis d'une falaise : de grands pans verticaux taillés net. Rend l'écart à
// ajouter à la normale `ng` ; `ombre` : la joue que le soleil ne touche pas.
vec3 pe_plis(vec3 p, vec3 ng, float serpente, out float ombre) {
	vec2 an = pow(abs(ng.xz), vec2(3.0));
	float cote = an.x / max(an.x + an.y, 0.0001);
	const float PAS = 0.012;
	vec2 qx = vec2(p.z * 0.0165 + serpente, p.y * 0.0036);
	vec2 qz = vec2(p.x * 0.0165 + serpente, p.y * 0.0036 + 0.5);
	float gx = texture(pinceau, qx + vec2(PAS, 0.0)).r - texture(pinceau, qx - vec2(PAS, 0.0)).r;
	float gz = texture(pinceau, qz + vec2(PAS, 0.0)).r - texture(pinceau, qz - vec2(PAS, 0.0)).r;
	vec3 pli = -vec3(gz / (abs(gz) + 0.050) * (1.0 - cote), 0.0, gx / (abs(gx) + 0.050) * cote) * 0.95;
	ombre = smoothstep(0.08, 0.34, dot(ng, allure_soleil.xyz) - dot(normalize(ng + pli), allure_soleil.xyz));
	return pli;
}

// Lumière d'ombre : bleu tendre venu du ciel, rebond chaud venu du sol.
vec3 pe_ombre(vec3 n_monde) {
	return mix(peint_rebond.rgb, peint_ombre.rgb, smoothstep(-0.9, 0.7, n_monde.y));
}

// La même, pour une couleur `c` : à l'ombre, les tons chauds glissent un peu
// vers le bleu du ciel au lieu de virer au gris.
vec3 pe_ambiance(vec3 n_monde, vec3 c) {
	float g = dot(c, vec3(0.32, 0.52, 0.16));
	vec3 k = mix(vec3(1.0), vec3(g) / max(c, vec3(0.03)), 0.20);
	return pe_ombre(n_monde) * clamp(k, vec3(0.45), vec3(2.6));
}

// Éveil des couleurs autour d'une pierre rallumée (0 : pays un peu voilé).
float pe_eveil(vec3 p) {
	return al_eveil(p, 84.0, 40.0);
}

vec3 pe_voile(vec3 c, float eveil) {
	float g = dot(c, vec3(0.30, 0.55, 0.15));
	return mix(mix(vec3(g), c, 0.86) * vec3(1.00, 0.99, 0.98), c, eveil);
}

// Couleur de l'herbe en (x, z), la même pour le sol et pour les brins.
// `c` : contrée (forêt, marais, montagne, plage) ; rend le ton du pied ; le ton
// des pointes est pe_pointe().
vec3 pe_herbe(vec2 xz, vec4 c, out float ton) {
	float grand = texture(pinceau, xz * 0.0061).r;
	float moyen = texture(pinceau, xz * 0.021 + 0.37).g;
	ton = clamp(grand * 0.95 + moyen * 0.55 - 0.25, 0.0, 1.0);
	vec3 frais = vec3(0.120, 0.330, 0.078);
	vec3 tendre = vec3(0.300, 0.500, 0.085);
	vec3 h = mix(frais, tendre, smoothstep(0.22, 0.78, ton));
	h = mix(h, h * vec3(0.62, 0.80, 0.80), c.x * 0.8);
	h = mix(h, h * vec3(1.15, 0.92, 0.70), c.y * 0.8);
	h = mix(h, mix(h, vec3(0.36, 0.44, 0.22), 0.45), c.z);
	return h;
}

vec3 pe_pointe(vec3 pied, float ton) {
	return pied * vec3(1.30, 1.22, 1.05) + vec3(0.075, 0.055, 0.010) * (0.4 + ton);
}

// PE_SOLEIL : la matière dit quelle part du soleil elle reçoit (sun_share).
void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 l = LIGHT_COLOR / PI;
#ifdef PE_VARIE
	float tendre = pe_tendre;
	float vert = pe_vert;
#else
	float tendre = PE_OMBRE_TENDRE;
	float vert = PE_VERT;
#endif
	l = mix(l, dot(l, vec3(0.30, 0.55, 0.15)) * vec3(1.12, 1.01, 0.62), vert * (LIGHT_IS_DIRECTIONAL ? 0.72 : 0.34));
	if (LIGHT_IS_DIRECTIONAL) {
#ifdef PE_SOLEIL
		l *= sun_share(normalize((INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz));
#endif
		float t = nl + pe_touche;
		// Là où l'ombre est tendre, sa limite aussi : une nappe, pas une tache.
		float mol = max(tendre - 0.20, 0.0) * 0.8;
#ifdef PE_DOS
		mol = max(mol, pe_dos * 0.24); // de même un pan de terre qui se détourne du soleil
#endif
		float clair = smoothstep(-0.04 - mol, 0.26 + mol, t);
		float plein = smoothstep(0.38, 0.80, t);
#ifdef PE_DOS
		tendre = max(tendre, pe_dos * (1.0 - smoothstep(0.10, 0.45, nl))); // en pleine lumière, l'ombre reste
#endif
		float a = mix(ATTENUATION, 1.0, tendre);
		vec3 d = l * clair * a * (0.80 + 0.20 * plein);
		// Limite chaude, entre lumière et ombre.
		float limite = (clair * (1.0 - clair) * a + a * (1.0 - a) * clair) * 4.0;
		d += l * vec3(0.15, 0.055, 0.0) * limite * (1.0 - pe_feuille.g) * step(0.0, pe_feuille.a);
		// Contre-jour : le soleil passe à travers la feuille.
		float face = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 2.0);
		d += l * pe_feuille.rgb * (1.0 - clair * 0.65) * (0.30 + 1.0 * face) * a;
		// Bordure de lumière sur les silhouettes.
		float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		d += l * smoothstep(0.52, 0.86, f) * smoothstep(-0.45, 0.20, nl) * mix(0.25, 1.0, a) * max(pe_feuille.a, 0.0);
		DIFFUSE_LIGHT += d;
	} else {
		// Un feu ou une lanterne : tout contre la flamme, la lumière sature en
		// douceur au lieu de blanchir les pierres du foyer.
		vec3 d = l * smoothstep(-0.55, 0.65, nl + pe_touche * 0.5) * ATTENUATION;
		DIFFUSE_LIGHT += d / (1.0 + 0.30 * max(d.r, max(d.g, d.b)));
	}
}
