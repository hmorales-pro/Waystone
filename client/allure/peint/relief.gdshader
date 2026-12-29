// Terrain peint : grandes nappes d'herbe fondues, sable ridé par le vent, roche
// taillée en larges pans et creusée de plis qui descendent la falaise.
shader_type spatial;
render_mode specular_disabled;
#define PE_VARIE
#define PE_DOS
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/peint/filon.gdshaderinc"
#include "res://client/allure/peint/radeau.gdshaderinc"

uniform vec3 sable : source_color = vec3(0.935, 0.862, 0.735);
uniform vec3 sable_mouille : source_color = vec3(0.735, 0.625, 0.490);
uniform vec3 neige : source_color = vec3(0.95, 0.96, 0.98);
uniform vec3 boue : source_color = vec3(0.45, 0.38, 0.33);
uniform vec3 argile : source_color = vec3(0.74, 0.70, 0.44);
uniform vec3 terre_remuee : source_color = vec3(0.576, 0.467, 0.349); // Allure.TERRE
uniform vec3 argile_remuee : source_color = vec3(0.678, 0.561, 0.502); // Allure.ARGILE
uniform vec3 roche : source_color = vec3(0.790, 0.712, 0.650);
uniform vec3 roche_sombre : source_color = vec3(0.510, 0.442, 0.448);
uniform sampler2D carte : filter_linear, repeat_disable;
#include "res://client/allure/peint/carte.gdshaderinc"
uniform vec4 presences[12]; // qui se tient là : xyz, rayon
uniform int nombre_presences = 0;
uniform vec4 foulees[8]; // terre foulée : du feu à l'entrée (x, z, x, z)
uniform int nombre_foulees = 0;
uniform float roche_pente = 0.20;
uniform float roche_fondu = 0.14;
const float RECUL = 0.25; // en blocs, vers l'astre : de quoi ne plus s'ombrer soi-même

uniform vec2 herbier_loin = vec2(26.0, 36.0); // où l'herbe du fond ne se dessine plus (fonds.gd)
varying vec3 monde;
varying vec3 normale;
varying vec4 matiere; // herbe, sable, neige, boue
varying vec4 contree; // forêt, marais, montagne, plage
varying vec4 divers;  // argile, mousse luisante, creusé, terre remuée
#ifdef PE_SIMPLE
varying vec2 dune;    // pente des dunes molles, relevée aux coins du sol
#endif

// Dunes molles du sable et de l'herbe : la lumière basse les accroche. `lod` :
// flou de la lecture.
vec2 pente_dune(vec2 p, float lod) {
	const float P = 1.6;
	float g0 = textureLod(pinceau, p * 0.019, lod).r;
	return vec2(textureLod(pinceau, (p + vec2(P, 0.0)) * 0.019, lod).r - g0, textureLod(pinceau, (p + vec2(0.0, P)) * 0.019, lod).r - g0);
}

// Le pinceau sur une face creusée ou posée, vu de son côté (`f` : part de chaque axe) : `e`
// tours par bloc, en large et en hauteur ; `lod` : flou de la lecture, donné, pour que le
// passage d'un côté à l'autre ne laisse pas de trait. En version allégée, `f` n'a qu'un axe.
vec4 brosse(vec3 p, vec3 f, vec2 e, float d, float lod) {
#ifdef PE_SIMPLE
	return textureLod(pinceau, (f.y > 0.5 ? p.xz * e.x : (f.x > 0.5 ? p.zy : p.xy) * e) + d, lod);
#else
	return textureLod(pinceau, p.zy * e + d, lod) * f.x + textureLod(pinceau, p.xz * e.x + d, lod) * f.y + textureLod(pinceau, p.xy * e + d + 0.3, lod) * f.z;
#endif
}

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale = NORMAL;
	matiere = CUSTOM0;
	contree = CUSTOM1;
	divers = CUSTOM2;
#ifdef PE_SIMPLE
	dune = pente_dune(monde.xz, 2.0); // un coin par bloc : le grain fin y ferait du bruit
#endif
}

void fragment() {
	vec3 n = normalize(normale);
	vec3 dmx = dFdx(monde); // hors de toute branche : ailleurs, une dérivée n'est pas sûre
	vec3 dmy = dFdy(monde);
	float eveil = pe_eveil(monde);
	float grand = texture(pinceau, monde.xz * 0.0085).r;
	vec4 t1 = texture(pinceau, monde.xz * 0.034); // sans la hauteur : sur la plage, elle étirait des traînées
	vec4 t2 = texture(pinceau, monde.xz * 0.17);
	float br = (t1.g - 0.5) * 0.7 + (t1.a - 0.5) * 0.5 + (t2.a - 0.5) * 0.35;

	vec4 m = matiere;
	float r0 = clamp(1.0 - dot(m, vec4(1.0)) - divers.x - divers.y, 0.0, 1.0);
	// L'argile affleure à peine : un pré plus ras et plus blond, pas une tache.
	// Sur la boue, elle verdit là où la carte sème des laîches.
	vec4 lu = texture(carte, (monde.xz - peint_carte.xy) / peint_carte.z) * peint_carte.w;
	float dense = ca_pre(lu);
	float noye = clamp((PE_MER - monde.y) * 2.0, 0.0, 1.0) * ca_noye(lu); // sous la mer, jamais dans un trou à sec
	float fh = smoothstep(0.38, 0.62, m.x + divers.y + divers.x * 0.95 + m.w * dense * 1.15 + br * 0.65);
	// Terre remuée (0 dans le pré, 1 au fond d'un trou ou sur une butte) : l'herbe
	// s'arrête net sur la lèvre, en festons inégaux ; dessous, sa part est de la terre.
	float dedans = divers.w;
	float remue = 0.0;
	float ourlet = 0.0;
	float fond = 0.0;
	float argile_ = divers.x;
	float posee = smoothstep(0.02, 0.05, COLOR.a); // du sol posé, pas creusé (ReliefMesh.SIGNE_POSE)
	vec4 larges = vec4(0.5); // les grands coups de brosse d'une face remuée, puis les petits
	vec4 fins = vec4(0.5);
	vec3 marche = vec3(1.0);
	if (dedans > 0.004) {
		vec3 fa = pow(abs(n), vec3(4.0));
		fa /= fa.x + fa.y + fa.z;
#ifdef PE_SIMPLE
		// Un seul côté : le passage de l'un à l'autre serpente, et la brosse s'y lève (`appui`),
		// sans quoi l'angle d'une fosse montrerait un trait.
		vec3 fb = fa + vec3(t2.g - 0.5, (t2.a - 0.5) * 0.6, 0.5 - t2.g) * 0.7;
		float premier = max(fb.x, max(fb.y, fb.z));
		float appui = smoothstep(0.0, 0.35, premier * 2.0 + min(fb.x, min(fb.y, fb.z)) - fb.x - fb.y - fb.z);
		fa = fb.y > max(fb.x, fb.z) ? vec3(0.0, 1.0, 0.0) : (fb.x > fb.z ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0));
#endif
		float loin = log2(max(length(dmx), length(dmy)) * 512.0 + 0.0001);
		larges = brosse(monde, fa, vec2(0.13, 0.19), 0.43, max(loin - 2.5, 1.5)); // plus longs que hauts, sans grain
		fins = brosse(monde, fa, vec2(0.55), 0.17, max(loin - 0.8, 0.0));
#ifdef PE_SIMPLE
		larges = mix(vec4(0.5), larges, appui);
		fins = mix(vec4(0.5), fins, appui);
#endif
		// Festons ronds, petits et inégaux : une lecture floue, sans grain, d'un trait et de
		// biais (d'une face à l'autre, le bord ne se coupe jamais), presque rien par endroits.
		// L'herbe tient sur le plat et pend un peu dans la paroi, jamais plus bas.
		vec4 dents = textureLod(pinceau, monde.xz * 0.52 + monde.y * vec2(0.10, -0.08) + 0.71, max(loin - 1.2, 3.7));
		float feuille = ((dents.r - 0.5) * 0.44 + (dents.g - 0.40) * 0.26) * mix(0.25, 1.30, smoothstep(0.30, 0.62, t2.g)) + (t2.r - 0.5) * 0.22;
		float feston = max(feuille - max(feuille, 0.0) * 0.80, -0.20) - 0.17 * smoothstep(0.70, 0.95, n.y); // ni pointe, ni îlot
		// À plat, là où l'on a rebouché, rien ne guide l'herbe : elle revient de partout, en
		// grandes dents, et mange les angles ; sans elles, on verrait des carrés.
		float plat = smoothstep(0.90, 0.985, n.y);
		float brins = (dents.g - 0.46) * 1.5 + (t2.g - 0.5) * 0.7 - 0.06;
		feston = mix(feston, brins * 0.45, plat);
		float lisiere = dedans + feston * smoothstep(mix(0.03, 0.22, plat), mix(0.38, 0.32, plat), dedans) * (1.0 - smoothstep(mix(0.48, 0.70, plat), mix(0.64, 0.98, plat), dedans));
		float net = clamp(fwidth(lisiere) * 0.8, 0.018, 0.25);
		remue = smoothstep(0.5 - net, 0.5 + net, lisiere);
		ourlet = remue * (1.0 - smoothstep(0.50, 0.72, lisiere)) * step(0.004, m.x) * (1.0 - 0.6 * plat);
		fond = clamp(UV.y - 0.5, 0.0, 1.0) * remue;
		// Le dessus d'une marche est clair, sa face à l'ombre. Dans une volée arrondie, où tout
		// penche pareil, c'est la hauteur qui le dit : un dessus tombe sur un bloc entier.
		float volee = smoothstep(0.25, 0.55, n.y) * (1.0 - smoothstep(0.88, 0.98, n.y));
		float dessus = mix(smoothstep(0.30, 0.86, n.y), smoothstep(0.20, 0.80, abs(fract(monde.y) * 2.0 - 1.0)), volee);
		marche = mix(vec3(0.84, 0.82, 0.85), vec3(1.11, 1.09, 1.05), dessus + (dessus * 0.50 - 0.25) * volee);
		// D'une matière à l'autre, un bord brossé, pas un fondu.
		float partage = smoothstep(0.10, 0.45, dedans);
		vec4 pm = m * (0.80 + vec4(fins.r, larges.r, fins.g, fins.a) * 0.40);
		vec2 pd = vec2(argile_, r0) * (0.80 + vec2(larges.g, larges.a) * 0.40);
		pm *= pm * pm;
		pm *= pm;
		pd *= pd * pd;
		pd *= pd;
		float total = (dot(m, vec4(1.0)) + argile_ + r0) / max(dot(pm, vec4(1.0)) + pd.x + pd.y, 0.00001);
		m = mix(m, pm * total, partage);
		argile_ = mix(argile_, pd.x * total, partage);
		r0 = mix(r0, pd.y * total, partage);
	}
	float terreux = remue * m.x;
	fh *= 1.0 - remue;

	// Herbe.
	float ton;
	vec3 pied = pe_herbe(monde.xz, contree, ton);
	vec3 vert = mix(pied, pe_pointe(pied, ton), 0.52 + (t2.g - 0.5) * 0.35);
	vert = mix(vert, vec3(0.42, 0.44, 0.13) * (0.92 + t1.g * 0.16), smoothstep(0.2, 1.0, divers.x + br * 0.5) * 0.42);
	vert = pe_voile(vert, eveil);
	// Là où l'on passe et repasse : la terre se montre, le bord reste mêlé d'herbe.
	float foule = 0.0;
	for (int i = 0; i < nombre_foulees; i++) {
		vec2 ab = foulees[i].zw - foulees[i].xy;
		vec2 ap = monde.xz - foulees[i].xy;
		float k = clamp(dot(ap, ab) / max(dot(ab, ab), 0.01), 0.0, 1.0);
		// Large autour du feu, étroit vers la porte.
		float d = length(ap - ab * k) / mix(2.35, 0.95, smoothstep(0.0, 0.55, k));
		foule = max(foule, 1.0 - smoothstep(0.45, 1.0, d + (t2.g - 0.5) * 0.75 + (t1.a - 0.5) * 0.35));
	}
	vert = mix(vert, vec3(0.330, 0.212, 0.112) * (0.84 + t2.g * 0.34), foule * 0.80);

	float haut = monde.y - PE_MER;
	float mouille = 0.0;
	vec3 clair = sable;
	if (m.y > 0.004) {
		// Sable : mouillé au bord, rides de marée, laisses fines.
		float onde = br * 0.22 + (grand - 0.5) * 0.35;
		mouille = (1.0 - smoothstep(0.16, 0.62, haut + onde)) * (1.0 - 0.25 * dedans) * mix(1.0, smoothstep(-1.5, -0.2, haut), noye); // au fond, le sable redevient clair
		clair = sable * (0.94 + (t1.g - 0.5) * 0.16 + (t2.a - 0.5) * 0.07);
		clair = mix(clair, clair * vec3(1.02, 0.965, 0.90), smoothstep(0.45, 0.75, grand));
		float ride = texture(pinceau, vec2(haut * 1.9 + onde * 1.2, dot(monde.xz, vec2(0.02, 0.013)))).g;
		float pres_eau = 1.0 - smoothstep(0.6, 2.2, haut);
		vec4 t0 = texture(pinceau, monde.xz * 0.075 + 0.37); // ni ligne ni rang : tout va par endroits
		clair *= 1.0 - (1.0 - remue) * pres_eau * 0.10 * smoothstep(0.35, 0.75, ride) * smoothstep(0.38, 0.62, t0.r);
		// Laisse : là où la marée s'est arrêtée, un feston qui monte et descend, plus
		// large ici, absent là ; des débris bruns, jamais un trait qui court la plage.
		float feston = haut + onde + (t0.g - 0.5) * 0.75 + (t1.r - 0.5) * 0.55 - 0.98;
		float laisse = 1.0 - smoothstep(0.02, 0.05 + 0.13 * t0.a, abs(feston));
		laisse *= smoothstep(0.50, 0.66, t1.g * 0.55 + t0.r * 0.45);
		laisse *= smoothstep(0.42, 0.60, texture(pinceau, monde.xz * 0.31).a * 0.65 + t2.g * 0.35);
		clair = mix(clair, vec3(0.245, 0.170, 0.090), 0.55 * laisse * (1.0 - remue));
		// Sous la surface, le sable est humide : un trou se voit de loin.
		mouille = max(mouille, 0.42 * remue * (1.0 - posee) * smoothstep(0.45, 0.85, dedans));
		clair = mix(clair, sable_mouille * (0.95 + (t1.g - 0.5) * 0.12), mouille);
	}
	if (noye > 0.0) {
		// Sous un herbier, le sol prend sa couleur, à bords mangés ; et plus c'est
		// profond, plus les tons chauds se perdent.
		float pousse = ca_herbier(ca_net(carte, (monde.xz - peint_carte.xy) / peint_carte.z, lu));
		float nappe = smoothstep(0.20, 0.46, pousse + ((t1.g - 0.5) * 0.5 + (t2.a - 0.5) * 0.55) * step(0.01, pousse));
		// De près, l'ombre au pied des brins ; là où l'herbe ne se dessine plus, sa
		// couleur, par touches : jamais une tache d'ombre sans rien dessus.
		float loin = smoothstep(herbier_loin.x * 0.7, herbier_loin.y, distance(monde.xz, CAMERA_POSITION_WORLD.xz));
		vec3 vert = mix(vec3(0.045, 0.165, 0.075) * (0.8 + t2.g * 0.4), mix(vec3(0.060, 0.235, 0.105), vec3(0.200, 0.385, 0.125), smoothstep(0.42, 0.62, t2.g)), loin);
		clair = mix(clair * mix(vec3(1.0), vec3(1.07, 1.00, 0.86), noye), vert, noye * nappe * mix(0.86, 0.76, loin));
		clair *= mix(vec3(1.0), vec3(exp(min(haut, 0.0) * 0.040), exp(min(haut, 0.0) * 0.012), 1.0), noye);
	}

	// Roche : seulement les vraies pentes ; dans un pré, il en faut davantage.
	float seuil = roche_pente + m.y * 0.15 + m.x * 0.15 * (1.0 - contree.z);
	float pierre = smoothstep(seuil, seuil + roche_fondu, UV.x + br * 0.20);
	pierre *= 1.0 - m.z * 0.45;
	pierre = max(pierre, r0 * (1.0 - fh));
	terreux *= 1.0 - pierre;
	float taille = pierre * smoothstep(0.0, 0.5, dedans); // de la roche creusée
	float suie = divers.z > 0.5 ? 0.0 : divers.z * 2.55; // autour d'une veine : 0 à ReliefMesh.SUIE
	vec4 rg = vec4(0.5);
	vec4 rf = vec4(0.5);
	vec3 pierre_c = roche;
	float masse = 0.0;
	vec3 pli = vec3(0.0);
	if (pierre > 0.004 || r0 > 0.004 || suie > 0.004) {
		// Les marches du relief s'effacent : la montagne prend la lumière par
		// grandes masses (pente lue dans la carte des hauteurs, sur 12 blocs).
		vec2 uvc = (monde.xz - peint_carte.xy) / peint_carte.z;
		vec2 bc = smoothstep(vec2(0.03), vec2(0.06), uvc) * smoothstep(uvc, uvc + 0.03, vec2(0.97));
		masse = (pierre - taille) * bc.x * bc.y * peint_carte.w;
		vec3 ng = n;
		if (masse > 0.01) {
			float e = 6.0 / peint_carte.z;
			ng = normalize(vec3(texture(carte, uvc - vec2(e, 0.0)).r - texture(carte, uvc + vec2(e, 0.0)).r, 12.0,
				texture(carte, uvc - vec2(0.0, e)).r - texture(carte, uvc + vec2(0.0, e)).r));
			n = normalize(mix(n, ng, masse * 0.90));
		}
		// Touches posées sur la face elle-même (trois projections fondues) : de
		// longues coulées qui descendent la pente, jamais une rayure par bloc.
		vec3 an = pow(abs(ng), vec3(3.0));
		an /= an.x + an.y + an.z;
		vec2 px = vec2(monde.z + monde.y * 0.10, monde.y * 0.17);
		vec2 pz = vec2(monde.x + monde.y * 0.10, monde.y * 0.17);
		rg = texture(pinceau, px * 0.0135) * an.x + texture(pinceau, pz * 0.0135 + 0.31) * an.z + texture(pinceau, monde.xz * 0.0135) * an.y;
#ifdef PE_SIMPLE
		rf = an.x > max(an.y, an.z) ? texture(pinceau, px * 0.052 + 0.2) : (an.z > an.y ? texture(pinceau, pz * 0.052 + 0.51) : texture(pinceau, monde.xz * 0.058 + 0.2));
#else
		rf = texture(pinceau, px * 0.052 + 0.2) * an.x + texture(pinceau, pz * 0.052 + 0.51) * an.z + texture(pinceau, monde.xz * 0.058 + 0.2) * an.y;
#endif
		float pan = rg.b * 0.60 + rf.b * 0.40;
		// Quelques grandes assises, tordues et inégales.
		float assise = texture(pinceau, vec2(dot(monde.xz, vec2(0.0029, 0.0041)) + rg.r * 0.05, monde.y * 0.0085 + (rg.r - 0.5) * 0.16 + grand * 0.12)).r;
		pierre_c = mix(roche_sombre, roche, clamp(0.26 + pan * 0.58 + (assise - 0.5) * 0.70 + (rf.g - 0.5) * 0.30, 0.0, 1.0));
		// Plis : de grands pans verticaux ; la joue à l'ombre vire au prune chaud.
		if (masse > 0.01) {
			float raide = masse * smoothstep(0.88, 0.62, ng.y);
			float ombre;
			pli = pe_plis(monde, ng, (rg.r - 0.5) * 0.12 + (rf.r - 0.5) * 0.03, ombre) * raide;
			pierre_c *= mix(vec3(1.0), vec3(0.62, 0.51, 0.56), ombre * raide);
			pierre_c *= 1.0 + (rf.g - 0.5) * 0.22 * raide;
		}
		pierre_c *= mix(vec3(0.96, 0.97, 0.95), vec3(1.12, 1.05, 0.95), smoothstep(68.0, 118.0, monde.y + (rg.r - 0.5) * 24.0));
		pierre_c = mix(pierre_c, pierre_c * vec3(0.86, 0.98, 0.68), 0.60 * smoothstep(0.42, 0.75, grand + n.y * 0.25) * (1.0 - contree.z * 0.6) * (1.0 - taille));
		if (taille > 0.004) {
			// Creusée, elle a la couleur de sa falaise, un peu plus fraîche, taillée en éclats ;
			// celle d'un bloc de charbon garde sa couleur sombre. Sous un plafond, où le jour ne
			// dessine plus rien, les grands éclats se marquent davantage, les petits se taisent.
			float marque = smoothstep(0.30, 0.60, fond);
			float touche = mix(smoothstep(0.28, 0.64, larges.g * 0.45 + larges.b * 0.20 + fins.g * 0.35), smoothstep(0.36, 0.56, larges.g * 0.72 + larges.r * 0.20 + fins.g * 0.08), marque);
			vec3 eclat = pierre_c * vec3(0.96, 0.98, 0.98) * mix(mix(vec3(0.88, 0.85, 0.89), vec3(0.82, 0.78, 0.80), marque), mix(vec3(1.07, 1.05, 1.01), vec3(1.14, 1.10, 1.04), marque), touche);
			eclat *= marche;
			// Posée ailleurs que dans sa falaise, elle est grise, comme dans la main : le soleil la
			// réchauffe assez pour qu'un gris juste passe pour de l'argile.
			eclat = mix(eclat, dot(eclat, vec3(0.30, 0.55, 0.15)) * mix(vec3(0.78, 0.89, 1.00), vec3(0.92, 0.96, 0.96), allure_heure.z), 0.90 * posee * smoothstep(0.40, 0.75, dedans));
			eclat = mix(COLOR.rgb, eclat, max(smoothstep(0.06, 0.15, dot(COLOR.rgb, vec3(0.30, 0.55, 0.15))), min(m.x * 8.0, 1.0)));
			pierre_c = mix(pierre_c, eclat, taille / max(pierre, 0.004));
		}
	}

	float autres = max(m.y + m.z + m.w + argile_ + r0 + terreux, 0.001);
	vec3 terre = mix(argile * (0.90 + (t1.g - 0.5) * 0.25), argile_remuee, remue);
	// La nuit, le sable s'éteint sans virer au mauve (moins de bleu : le ciel et la lueur
	// orange d'un feu s'y mêleraient en violet) ni à l'olive (assez de bleu, et de rouge,
	// pour rester du sable). La terre, pareil.
	const vec3 GRIS = vec3(0.32, 0.52, 0.16);
	clair = mix(clair, dot(clair, GRIS) * vec3(0.80, 0.665, 0.43), 0.94 * allure_heure.z);
	vec3 boue_ = mix(boue, dot(boue, GRIS) * vec3(1.06, 0.98, 0.62), 0.85 * allure_heure.z);
	// Dans la montagne, la terre prend un peu de la couleur de sa roche.
	vec3 glaise = mix(terre_remuee, roche * 0.80, mix(0.50, 0.85, smoothstep(0.0, -0.6, n.y)) * contree.z);
	vec3 couches = vec3(1.0);
	if (remue > 0.004) {
		// Creusé ou posé : de larges touches fondues, d'ocre et d'ombre ; l'herbe jette sous
		// elle un ourlet plus sombre.
		float touche = larges.g * 0.70 + larges.r * 0.20 + fins.g * 0.10;
		couches = mix(vec3(0.86, 0.82, 0.83), vec3(1.0), smoothstep(0.26, 0.42, touche)) * mix(vec3(1.0), vec3(1.12, 1.09, 1.02), smoothstep(0.46, 0.62, touche));
		couches = mix(vec3(1.0), couches * marche, remue);
		glaise = mix(glaise, dot(glaise, GRIS) * vec3(1.10, 0.98, 0.72), 0.25 * allure_heure.z); // brune encore : grise, ce serait du ciment
#ifndef PE_SIMPLE
		// Quelques racines pendent sous l'herbe.
		if (terreux > 0.004 && n.y < 0.75) {
			float le_long = abs(n.x) > abs(n.z) ? monde.z : monde.x;
			float fil = texture(pinceau, vec2(le_long * 0.10, monde.y * 0.045 + 0.2)).r - 0.5 + (fins.r - 0.5) * 0.03;
			float racine = (1.0 - smoothstep(0.005, 0.016, abs(fil))) * (1.0 - smoothstep(0.62, 0.86, dedans + (larges.a - 0.5) * 0.5));
			glaise = mix(glaise, vec3(0.13, 0.070, 0.035), racine * smoothstep(0.75, 0.45, n.y) * smoothstep(0.40, 0.55, larges.g) * 0.55);
		}
#endif
		glaise *= 1.0 - 0.30 * ourlet;
	}
	vec3 sol = ((boue_ * m.w + terre * argile_ + glaise * terreux) * couches + (clair * m.y + neige * m.z) * mix(vec3(1.0), couches, 0.40) + pierre_c * r0) / autres;
	vec3 c = mix(sol, vert, fh);
	// Un pré ondule : ses creux ne tombent jamais dans l'ombre pleine.
	n = normalize(n + vec3(0.0, 0.75 * fh * (1.0 - pierre), 0.0));

	c = mix(c, pierre_c, pierre);

	// Autour d'une veine, la roche se charge de noir : une tache aux bords brossés,
	// qui coule dans la pente ; au cœur, presque la couleur du charbon.
	if (suie > 0.004) {
		float b = suie + (rf.g - 0.5) * 0.70 + (rg.b - 0.5) * 0.30 + (rf.b - 0.5) * 0.25;
		c = mix(c, dot(c, vec3(0.30, 0.55, 0.15)) * vec3(0.46, 0.47, 0.58), smoothstep(0.18, 0.50, b) * 0.80);
		c = mix(c, vec3(0.036, 0.040, 0.056), smoothstep(0.50, 0.86, b) * 0.82);
	}

	// Une veine court sur la paroi d'un trou.
	vec3 lueur_filon = vec3(0.0);
	if (dedans > 0.5) {
		fi_paroi(monde, n, c, lueur_filon);
	}

	// Pans : chaque éclat penche un peu la normale.
	float bp = pierre - taille;
	float ang = rg.b * TAU + rf.b * 2.0; // un seul tour : pas de rayures entre deux éclats
	vec3 biais = vec3(cos(ang), sin(ang * 1.7) * 0.6, sin(ang)) * bp * 0.46 + pli;
	// Une face remuée ondule à peine sous la main : l'ombre y tourne en douceur, sans fumée.
	biais += vec3(larges.r - 0.5, 0.0, 0.5 - larges.r) * 0.28 * remue * (1.0 - fh);
	bp = max(bp, remue);
#ifdef PE_SIMPLE
	vec2 pente = dune;
#else
	// Dunes molles (pente_dune), à chaque point.
	const float P = 1.6;
	float g0 = texture(pinceau, monde.xz * 0.019).r;
	vec2 pente = vec2(texture(pinceau, (monde.xz + vec2(P, 0.0)) * 0.019).r - g0, texture(pinceau, (monde.xz + vec2(0.0, P)) * 0.019).r - g0);
#endif
	biais += vec3(-pente.x, 0.0, -pente.y) * mix(1.1, 1.0, m.y) * (1.0 - bp); // jamais jusqu'à l'ombre
	// Rides du vent sur le sable sec : par nappes éparses, de deux vents qui se
	// croisent, tordues et sans suite d'un bout à l'autre de la plage. Jamais
	// assez creuses pour qu'un soleil bas y couche des bandes d'ombre. Elles se
	// taisent là où elles deviendraient plus fines que l'image.
	if (m.y > 0.3 && haut > 0.7) {
		vec4 tm = texture(pinceau, monde.xz * 0.092 + 0.61);
		float tors = (t1.g - 0.5) * 9.0 + (tm.r - 0.5) * 8.0 + grand * 15.0 + (t2.r - 0.5) * 1.6;
		float ph1 = dot(monde.xz, vec2(6.3, 2.4)) + tors;
		float ph2 = dot(monde.xz, vec2(4.4, -5.9)) - tors * 0.8;
		float vent = smoothstep(0.44, 0.58, t1.a * 0.6 + tm.a * 0.4);
		float net = 1.0 - smoothstep(0.7, 2.1, max(fwidth(ph1), fwidth(ph2)));
		float nappe = net * m.y * (1.0 - fh) * (1.0 - pierre) * smoothstep(0.7, 1.25, haut);
		nappe *= smoothstep(0.47, 0.66, t1.r * 0.6 + tm.g * 0.4 + (grand - 0.5) * 0.4);
		float bas_soleil = 0.30 + 0.70 * smoothstep(0.25, 0.80, allure_soleil.y);
		vec2 pousse = vec2(0.934, 0.356) * cos(ph1) * (1.0 - vent) + vec2(0.598, -0.802) * cos(ph2) * vent;
		biais.xz += pousse * 0.24 * bas_soleil * nappe;
		c *= 1.0 - 0.10 * nappe * smoothstep(0.1, -0.9, mix(sin(ph1), sin(ph2), vent));
	}
	// Le matin et le soir, une grève en pente douce tourne le dos au soleil : elle
	// se dore d'une lumière rasante au lieu de tomber, grise, dans son ombre.
	// Un sol seulement : le plafond d'une galerie de sable resterait orange.
	float plage = m.y * (1.0 - fh) * (1.0 - pierre) * smoothstep(0.05, 0.35, normalize(normale).y);
	float rase = plage * (1.0 - allure_heure.z) * (1.0 - smoothstep(0.08, 0.32, dot(normalize(normale), allure_soleil.xyz)))
		* smoothstep(0.02, 0.14, allure_soleil.y);
	n = normalize(n + biais + vec3(0.0, 0.55 * rase, 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float creux = smoothstep(0.55, 1.0, UV.y) * (1.0 - masse) * (1.0 - remue);
	c *= 1.0 - creux * 0.16;
	// Au fond d'un trou, sous un plafond : l'ombre s'épaissit, et tire vers le prune.
	c *= mix(vec3(1.0), mix(vec3(0.72, 0.63, 0.64), vec3(0.72, 0.66, 0.63), pierre), fond);
	// Pied des hautes herbes : plus profond.
	c *= 1.0 - 0.12 * fh * dense * (1.0 - pierre) * (1.0 - foule);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float pre = fh * (1.0 - pierre);
	// Sur le plat, la brosse ne creuse pas d'ombres : sous un soleil bas, elles
	// feraient des taches.
	pe_touche = mix(mix(br * 0.12, br * 0.04, plage), (rf.g - 0.5) * 0.22 + (rg.a - 0.5) * 0.10, pierre);
	pe_touche = mix(pe_touche, (larges.r - 0.5) * 0.12, remue);
	pe_feuille = vec4(vec3(0.06, 0.07, 0.01) * pre, plage > 0.5 ? 0.0 : -1.0); // sable : limite chaude des ombres
	pe_vert = pre * 0.9;
	// Des ombres franches partout ; leur couleur est chaude sur le sable (brun)
	// et sur la roche (prune), voir l'ambiance plus bas.
	pe_tendre = mix(mix(mix(0.16, 0.13, plage), 0.20, masse), 0.66, rase);
	// Un pan qui tourne le dos au soleil s'ombre de lui-même, par sa rondeur : l'ombre
	// portée y dessinerait ses triangles, en pointillé. Le plat, lui, garde la sienne : le
	// soir, tout un pré reçoit le soleil de biais.
	pe_dos = 0.0;
	vec3 na = n;
	if (dedans > 0.004 || divers.z > 0.5) {
		vec3 pan_vrai = cross(dmx, dmy);
		pan_vrai = normalize(pan_vrai * sign(dot(pan_vrai, normale)) + normale * 0.000000001); // jamais nul
		float face_ = dot(pan_vrai, allure_soleil.xyz);
		pe_dos = (1.0 - smoothstep(0.08, 0.34, face_)) * smoothstep(0.06, 0.26, allure_soleil.y - face_)
			* (1.0 - smoothstep(0.10, 0.19, fond)); // pas dans une galerie
		// La lèvre d'un trou profond s'ombrait elle-même, d'un halo piqueté sur l'herbe : sa
		// lumière se lit un peu plus haut, vers l'astre.
		LIGHT_VERTEX += (VIEW_MATRIX * vec4(allure_soleil.xyz, 0.0)).xyz * RECUL * smoothstep(0.0, 0.1, dedans);
		// Un plafond ne prend pas plus du rebond du sol qu'une paroi : il s'allumerait en orange.
		// Un creux non plus ne prend pas tout le bleu du ciel : son ombre reste d'une seule couleur.
		na.y = mix(n.y, clamp(n.y, -0.10, mix(0.35, 0.05, fond)), remue); // pe_ombre ne lit que la hauteur
	}
	vec3 amb = pe_ambiance(na, ALBEDO) * (1.0 - 0.14 * creux - 0.25 * fond);
	amb *= 1.0 + 0.25 * smoothstep(0.10, 0.19, fond); // dans une galerie, on y voit : l'œil s'y fait
	// Au pied de chacun, une ombre ronde et douce : il est posé, il ne flotte pas.
	float pose = 0.0;
	for (int i = 0; i < nombre_presences; i++) {
		if (presences[i].w < 1.2) {
			vec3 e = monde - presences[i].xyz;
			pose = max(pose, (1.0 - smoothstep(0.10, presences[i].w * 0.85, length(e.xz))) * step(abs(e.y), 1.2));
		}
	}
	// Un radeau tiré sur le sable : son ombre, du côté opposé au soleil, là où le
	// sable est plus bas que son pont.
	for (int i = 0; i < nombre_radeaux; i++) {
		vec2 v0 = monde.xz - radeaux[i].xy;
		float sous = 1.0 - smoothstep(radeaux_taille[i].w - 0.45, radeaux_taille[i].w - 0.10, haut);
		float large_ = radeaux_taille[i].x + radeaux_taille[i].y + 4.5;
		if (dot(v0, v0) > large_ * large_ || sous <= 0.0) {
			continue;
		}
		vec2 cs = radeaux[i].zw;
		float dessous = ra_coque(i, ra_local(v0, cs), vec2(0.0));
		float couche = ra_coque(i, ra_local(v0 + allure_soleil.xz / max(allure_soleil.y, 0.45) * 0.55, cs), vec2(0.0));
		float o = 1.0 - smoothstep(-0.10, 0.55, dessous + (t2.g - 0.5) * 0.3);
		sous *= smoothstep(-2.6, -0.9, haut); // à flot, son ombre est celle du soleil
		pose = max(pose, sous * max(o, 0.86 * (1.0 - smoothstep(-0.12, 0.30, couche + (t2.g - 0.5) * 0.3))));
	}
	ALBEDO *= mix(vec3(1.0), vec3(0.50, 0.42, 0.38), pose * pose);
	vec3 sur_sable = mix(vec3(1.22, 0.95, 0.78), vec3(1.12, 1.00, 0.76), allure_heure.z);
	vec3 sur_roche = mix(vec3(1.20, 0.90, 0.83), vec3(0.96, 0.98, 1.00), allure_heure.z);
	// La terre d'un trou renvoie la sienne d'une paroi à l'autre : son ombre reste brune ;
	// dans la roche aussi, le jour revient de la paroi, chaud, au lieu d'un gris bleu.
	vec3 sur_terre = mix(vec3(1.46, 1.20, 1.04), vec3(2.10, 1.35, 0.80), allure_heure.z);
	sur_terre = mix(sur_terre, vec3(1.16, 1.08, 1.02), smoothstep(0.0, -0.6, n.y) * (1.0 - allure_heure.z)); // un plafond, moins
	plage = max(plage, 0.85 * m.y * remue * (1.0 - fh));
	vec3 sur = mix(mix(vec3(1.0), sur_sable, plage), sur_roche, max(masse, pierre * 0.7));
	// Le soir, l'air est déjà chaud : la roche creusée y resterait orange au milieu d'une falaise mauve.
	vec3 sur_creuse = mix(vec3(1.22, 1.13, 1.10), vec3(1.42, 1.15, 0.95), smoothstep(0.10, 0.50, allure_soleil.y));
	sur = mix(sur, sur_creuse, pierre * remue * (1.0 - allure_heure.z));
	IRRADIANCE = vec4(amb * mix(sur, sur_terre, (terreux + (m.w + argile_ * 0.8) * remue) * (1.0 - fh)), 1.0);

	// Sable mouillé : il renvoie le ciel.
	float rasant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = mix(peint_bas.rgb, peint_haut.rgb, 0.35) * mouille * (1.0 - fh) * (1.0 - pierre) * (0.03 + 0.26 * rasant);
	EMISSION += COLOR.rgb * max(COLOR.a - 0.06, 0.0) * mix(0.12, 0.45, allure_heure.z) + lueur_filon;
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
	if (noye > 0.0) {
		// Du sable clair ridé par la houle, et le soleil qui y danse, de moins en moins
		// vers le fond.
		float clarte = noye * exp(min(haut, 0.0) * 0.085) * (1.0 - allure_heure.z * 0.72) * smoothstep(0.15, 0.7, normalize(normale).y);
		EMISSION += ALBEDO * vec3(1.0, 0.97, 0.80) * pe_danse(monde.xz + vec2(monde.y * 0.4, 0.0)) * 0.55 * clarte;
		if (peint_eau.a <= 0.0 && CAMERA_POSITION_WORLD.y > PE_MER) {
			vec4 dessus = pe_a_travers(monde, CAMERA_POSITION_WORLD, FOG);
			FOG = mix(FOG, dessus, noye);
			// Doré en plein jour. Au soleil rouge du couchant et du levant, ce même sable, mêlé
			// au turquoise de l'eau, ne ferait que du gris : l'eau lui prend son rouge.
			float h = allure_heure.x;
			float braise = smoothstep(0.66, 0.73, h) * (1.0 - smoothstep(0.80, 0.87, h)) + smoothstep(0.19, 0.24, h) * (1.0 - smoothstep(0.255, 0.30, h));
			ALBEDO *= mix(vec3(1.0), mix(vec3(1.14, 1.03, 0.80), vec3(0.36, 0.92, 0.95), braise), noye * smoothstep(0.3, 1.8, -haut));
		}
	}
}
