// Mer peinte : eau claire et turquoise sur le sable, bleu profond au large ;
// larges coups de brosse couchés dans le sens des vagues, deux tons proches ; le
// ciel ne s'y mire qu'en rasant ; quelques lignes d'écume calmes, parallèles au
// rivage, et une écume ronde qui avance et se retire ; chemin de lumière.
// La profondeur vient de la carte des hauteurs (aucun tampon de profondeur lu).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/peint/radeau.gdshaderinc"

uniform sampler2D carte : filter_linear, repeat_disable;
#include "res://client/allure/peint/carte.gdshaderinc"
uniform sampler2D carte_large : filter_linear, repeat_disable; // le monde entier (carte.gd)
uniform float monde_cote = 2048.0;
uniform vec3 bord : source_color = vec3(0.67, 0.925, 0.835);
uniform vec3 milieu : source_color = vec3(0.32, 0.775, 0.755);
uniform vec3 fond : source_color = vec3(0.085, 0.395, 0.610);
uniform vec3 ecume : source_color = vec3(1.0, 0.98, 0.93);
uniform vec4 perches[4]; // là où une rame perce l'eau : x, z, rayon, 0
uniform int nombre_perches = 0;
uniform vec4 radeaux_houle[4]; // monté au milieu, pentes de chaque radeau
uniform vec4 vol_traits[14]; // l'ombre du dragon qui passe (Allure.ombre_en_vol) : x, z, x, z
uniform float vol_gros[14];
uniform vec4 vol_boite; // ce qui les contient tous
uniform int nombre_vol = 0;
uniform vec4 houle[4]; // les vagues du moment (Swell.waves) : kx, kz, phase, hauteur

varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Coups de brosse : longs en travers du vent, courts dans son sens.
float brosse(vec2 p, float pas, float t) {
	return texture(pinceau, vec2(p.x / (pas * 4.4), p.y / pas + t)).g;
}

void fragment() {
	vec2 xz = monde.xz;
	float pan = abs(normalize(cross(dFdx(monde), dFdy(monde))).y); // 1 : à plat ; 0 : debout
	float t = TIME;
	float dist = distance(monde, CAMERA_POSITION_WORLD);
	vec2 uv = (xz - peint_carte.xy) / peint_carte.z;
	// La carte fine autour du joueur se fond dans celle du monde entier.
	vec2 au_bord = min(uv, 1.0 - uv);
	float dans = smoothstep(0.01, 0.13, min(au_bord.x, au_bord.y)) * peint_carte.w;
	vec4 lu = texture(carte, clamp(uv, 0.002, 0.998));
	vec2 uvl = xz / monde_cote;
	vec4 gl = textureLod(carte_large, uvl, 0.0);
	float hors = step(0.0, uvl.x) * step(uvl.x, 1.0) * step(0.0, uvl.y) * step(uvl.y, 1.0);
	float sol = mix(mix(-9.0, gl.r, hors), lu.r, dans);
	float rivage = mix(mix(60.0, gl.g, hors), max(-lu.a, 0.0), dans);
	float prof = max(-sol, 0.0);
	// Profondeur peinte : elle ne descend jamais plus vite que la distance au
	// rivage, pour qu'une plage raide garde sa large nappe turquoise.
	float peinte = min(prof, rivage * 0.21);
	peinte = mix(rivage * 0.21, peinte, dans);

	// La houle : la même que celle qui balance les radeaux. La surface reste plate ; ce
	// sont ses couleurs qui montent et descendent.
	float haut = 0.0;
	vec2 pente_h = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		float an = dot(xz, houle[i].xy) + houle[i].z;
		haut += sin(an) * houle[i].w;
		pente_h += houle[i].xy * (cos(an) * houle[i].w);
	}
	float h_loin = 1.0 - smoothstep(60.0, 220.0, dist);

	vec2 air = allure_vent_lieu.zw;
	vec2 p = vec2(al_travers(xz), al_long(xz));
	float a = texture(pinceau, xz * 0.013 + air * 0.0045).r;
	p.y += (a - 0.5) * 9.0 + haut * 9.0;
	float large_ = textureLod(pinceau, xz * 0.013 + air * 0.0045, 4.0).r; // la même, sans ses détails
	// Trois tailles de touches, choisies par la distance : jamais de fourmillement.
	float b1 = brosse(p, 9.0, -t * 0.020);
	float b2 = brosse(p + 31.0, 26.0, -t * 0.009);
	float b3 = brosse(p + 77.0, 90.0, -t * 0.004);
	float w1 = 1.0 - smoothstep(26.0, 80.0, dist);
	float w3 = smoothstep(70.0, 260.0, dist);
	float touche = mix(mix(b2, b1 * 0.55 + b2 * 0.45, w1), b3, w3);
	float fin = texture(pinceau, xz * 0.085 - air.yx * 0.012 + a * 0.12).a;

	vec3 vue = normalize(CAMERA_POSITION_WORLD - monde);
	float creux = peinte + (a - 0.5) * 1.6;
	vec3 c = mix(bord, milieu, smoothstep(0.35, 2.6, creux));
	c = mix(c, fond, smoothstep(2.4, 6.6, creux + (b2 - 0.5) * 1.2));
	// Deux passages de brosse, à peine distants.
	float ton = smoothstep(0.43, 0.57, touche);
	c *= mix(vec3(0.89, 0.94, 0.98), vec3(1.08, 1.07, 1.04), ton);
	// Un jardin au fond : une nappe plus sombre, qui se lit de loin. Elle se lit au point du
	// fond que l'on voit à travers la surface, pas à sa verticale : à côté des vrais brins,
	// on verrait chaque jardin deux fois. En rasant, on ne voit plus au travers : elle se
	// fond dans l'eau, sans bord ni découpe de brosse, sinon la mer serait tachée.
	float jardin = 0.0;
	float vu = dans * (1.0 - smoothstep(5.0, 10.0, prof)); // assez peu d'eau pour y voir
	if (vu > 0.0) {
		float raide = smoothstep(0.24, 0.58, vue.y);
		vec2 biais = vue.xz / (max(vue.y, 0.34) * peint_carte.z);
		float plus_loin = max(-textureLod(carte, clamp(uv - biais * prof, 0.002, 0.998), 0.0).r, 0.0);
		float touche_ = prof * prof / max(2.0 * prof - plus_loin, 0.65 * prof + 0.001); // le fond monte ou descend d'ici là
		vec2 au_fond = clamp(uv - biais * touche_, 0.002, 0.998);
		vec4 fonds = ca_net(carte, au_fond, textureLod(carte, au_fond, 0.0));
		float flou = mix(0.46, 0.08, raide);
		float dense = max(ca_herbier(fonds), ca_massif(fonds) * (1.0 - ca_douce(fonds)) * 0.8) + ((fin - 0.5) * 0.45 + (a - 0.5) * 0.25) * raide;
		jardin = smoothstep(0.38 - flou, 0.38 + flou, dense) * vu * mix(0.42, 1.0, raide);
		c = mix(c, vec3(0.030, 0.250, 0.215), jardin * 0.72);
		// Le sable nu, lui, réchauffe l'eau qui le couvre.
		c = mix(c, vec3(0.640, 0.800, 0.560), (1.0 - jardin) * vu * smoothstep(0.6, 2.2, prof) * (1.0 - ca_douce(fonds)) * 0.30 * mix(0.65, 1.0, raide));
	}
	// Dos des vagues : quelques longues touches claires, fondues, de près.
	float crete = smoothstep(0.54, 0.74, b1 * 0.86 + b2 * 0.14) * w1;
	c = mix(c, mix(milieu, bord, 0.45), crete * 0.20);

	// Houle : le creux reste profond, le dos s'éclaire, et sa crête prend quelques touches
	// claires, brisées, qui passent avec elle.
	c *= 1.0 + clamp(haut * 3.0, -0.20, 0.17) * h_loin;
	float dos = smoothstep(0.018, 0.085, haut + (b1 - 0.5) * 0.10);
	c = mix(c, mix(milieu, bord, 0.60), dos * smoothstep(0.40, 0.62, b1 * 0.6 + fin * 0.4) * 0.34 * h_loin);

	// Radeaux : l'eau est sombre et profonde sous le bois, du côté de l'ombre.
	float mousse_ = 0.0;
	for (int i = 0; i < nombre_radeaux; i++) {
		vec2 v0 = xz - radeaux[i].xy;
		vec4 tr = radeaux_taille[i];
		float large_ = tr.x + tr.y + 8.5; // jusqu'au bout du sillage
		if (dot(v0, v0) > large_ * large_) {
			continue;
		}
		vec2 cs = radeaux[i].zw;
		vec2 l = ra_local(v0, cs);
		vec2 lo = ra_local(v0 + allure_soleil.xz / max(allure_soleil.y, 0.30) * tr.w, cs);
		float autour = ra_coque(i, l, vec2(0.0));
		float o = max(1.0 - smoothstep(-0.25, 0.35, ra_coque(i, lo, vec2(0.0)) + (fin - 0.5) * 0.35), 1.0 - smoothstep(-0.10, 0.42, autour));
		c = mix(c, c * vec3(0.30, 0.50, 0.58), o * 0.86);
		mousse_ = max(mousse_, ra_ecume(i, l, cs, autour, radeaux_houle[i].x + dot(radeaux_houle[i].yz, l), t, fin, b1));
	}
	for (int i = 0; i < nombre_perches; i++) {
		vec2 dp = xz - perches[i].xy;
		float d0 = length(dp);
		float r0 = perches[i].z;
		c *= mix(vec3(1.0), vec3(0.45, 0.62, 0.68), 1.0 - smoothstep(r0, r0 + 0.20, d0));
		mousse_ = max(mousse_, (1.0 - smoothstep(0.028, 0.055, abs(d0 - r0 - 0.05 + (fin - 0.5) * 0.10))) * 0.90);
		// Une ride qui s'ouvre d'un côté, jamais un second cercle.
		float cote = smoothstep(0.35, 0.95, sin(atan(dp.y, dp.x) + t * 0.23 + float(i)) * 0.5 + 0.5 + (fin - 0.5) * 0.5);
		mousse_ = max(mousse_, 0.55 * cote * (1.0 - smoothstep(0.012, 0.035, abs(length(dp * vec2(0.86, 1.10)) - r0 - 0.19 - 0.05 * sin(t * 1.6) + (fin - 0.5) * 0.14))));
	}

	// Le dragon passe : son ombre glisse sur les vagues, bord un peu brossé.
	float vol = 0.0;
	if (nombre_vol > 0 && all(greaterThan(xz, vol_boite.xy)) && all(lessThan(xz, vol_boite.zw))) {
		float dv = 9.0;
		for (int i = 0; i < nombre_vol; i++) {
			vec2 ab = vol_traits[i].zw - vol_traits[i].xy;
			vec2 av = xz - vol_traits[i].xy;
			dv = min(dv, length(av - ab * clamp(dot(av, ab) / max(dot(ab, ab), 0.01), 0.0, 1.0)) - vol_gros[i]);
		}
		vol = (1.0 - smoothstep(-0.30, 0.45, dv + (fin - 0.5) * 0.7 + (b1 - 0.5) * 0.5)) * allure_soleil.w * (1.0 - allure_heure.z);
		c *= mix(vec3(1.0), vec3(0.32, 0.49, 0.61), vol);
	}

	float jour = 1.0 - allure_heure.z;
	vec3 lum = peint_ombre.rgb * 0.95 + vec3(1.0, 0.93, 0.80) * 0.56 * jour;
	c *= lum;
	// Le ciel, seulement en rasant, en nappe lisse.
	float f = pow(1.0 - clamp(vue.y, 0.0, 1.0), 5.0);
	vec3 r = reflect(-vue, normalize(vec3((b2 - 0.5) * 0.10 - pente_h.x * 1.6 * h_loin, 1.0, (a - 0.5) * 0.10 - pente_h.y * 1.6 * h_loin)));
	vec3 ciel = mix(peint_bas.rgb, peint_haut.rgb, 0.42);
	float vers = max(dot(normalize(vec3(r.x, 0.02, r.z)), normalize(vec3(allure_soleil.x, 0.02, allure_soleil.z))), 0.0);
	ciel = mix(ciel, peint_halo.rgb, pow(vers, 5.0) * 0.8 * peint_halo.a);
	c = mix(c, ciel, clamp(f * mix(0.40, 0.64, ton), 0.0, 0.64));

	// Chemin de lumière : larges touches, rares au loin.
	float spec = pow(max(dot(r, allure_soleil.xyz), 0.0), 60.0);
	// Tout près, le reflet du soleil se brise en touches : d'un seul tenant, c'est du lait.
	spec *= mix(0.12 + 0.88 * smoothstep(0.50, 0.64, fin), 1.0, smoothstep(14.0, 50.0, dist));
	float eclats = smoothstep(0.50, 0.66, mix(b1, touche, smoothstep(30.0, 90.0, dist)));
	vec3 or_ = mix(vec3(1.0, 0.86, 0.60), vec3(0.62, 0.72, 0.86), allure_heure.z);
	vec3 eclat = or_ * (spec * 0.9 + pow(vers, 14.0) * 0.18 * f * 4.0) * eclats * mix(0.55, 1.0, jour) * allure_soleil.w * (1.0 - vol);

	// Écume : vagues molles qui montent sur le sable, un voile puis un liseré.
	// Le sol montré coupe l'eau en triangles : sur une grève en pente douce, elle s'éteint
	// juste avant, à la profondeur de la carte, qui n'a pas d'arêtes ; un peu plus tôt au
	// loin, où le relief s'allège (Allure.finesse_au_loin) et coupe plus grossièrement.
	float e = 0.0;
	float lisse = 0.0;
	if (dans > 0.5 && prof < 2.6) {
		float bruit = (a - 0.5) * 1.6 + (fin - 0.5) * 0.35;
		float souffle = 0.5 + 0.5 * sin(t * 0.55 + a * 9.0 + dot(xz, vec2(0.05, 0.08)));
		float marge = 0.12 * smoothstep(9.0, 30.0, dist);
		if (prof < 0.47 + marge) {
			vec2 pas = vec2(1.0 / peint_carte.z, 0.0);
			float pente = length(vec2(texture(carte, uv + pas).r - texture(carte, uv - pas).r, texture(carte, uv + pas.yx).r - texture(carte, uv - pas.yx).r)) * 0.5;
			// Un ruban d'un bloc au plus : là où le fond est presque plat, une même
			// profondeur couvrirait toute la grève de blanc.
			float plat = min(pente * 4.0, 1.0);
			float ligne = 0.14 + marge + souffle * 0.20 * plat;
			e = 1.0 - smoothstep(ligne, ligne + 0.05 * plat + 0.005, prof + (fin - 0.5) * 0.16 * plat);
			lisse = (1.0 - smoothstep(0.05 + marge, 0.11 + marge, prof - (fin - 0.5) * 0.05)) * (1.0 - smoothstep(0.35, 0.70, pente));
		}
	}
	// Lignes d'écume calmes : deux traits de pinceau qui suivent le rivage,
	// longs, à peine courbés, le second plus pâle.
	float d = peinte + (large_ - 0.5) * 1.5 + sin(t * 0.32 + large_ * 7.0) * 0.16;
	vec2 dd = vec2(dFdx(d), dFdy(d));
	vec2 mx = dFdx(xz);
	vec2 my = dFdy(xz);
	if (peinte < 3.6) {
		// Là où cette distance ne varie presque plus (entre deux rives), le trait
		// s'étalerait en plaque : il s'y efface.
		float det = mx.x * my.y - mx.y * my.x;
		float raide = abs(det) < 1e-9 ? 0.21 : length(vec2(my.y * dd.x - mx.y * dd.y, mx.x * dd.y - my.x * dd.x) / det);
		float net = smoothstep(0.09, 0.16, raide);
		float w = max(abs(dd.x) + abs(dd.y), 0.004);
		// Au loin, une seule ligne : la mer reste calme.
		float loin = smoothstep(45.0, 170.0, dist);
		float trait = 0.0;
		for (int i = 0; i < 2; i++) {
			float ou = i == 0 ? 0.80 : 2.0;
			// Largeur en blocs : le même trait fin, que la rive soit raide ou plate.
			float large = (i == 0 ? 0.16 : 0.12) * max(raide, 0.05);
			float k = 1.0 - smoothstep(large, large * 2.4 + w * 1.4, abs(d - ou));
			// Le premier trait ne se rompt jamais : il s'affine seulement. Le second se perd.
			float plein = i == 0 ? mix(0.80, 1.0, smoothstep(0.30, 0.46, b2)) : smoothstep(0.30, 0.46, b2) * mix(0.45, 1.0, smoothstep(0.36, 0.60, fin));
			float la = plein * net * (1.0 - loin * (i == 0 ? 0.10 : 0.75));
			k *= la * (i == 0 ? 0.85 : 0.60);
			// Au-dessous du trait, l'eau est un peu plus claire : une nappe qui avance.
			c += (bord - milieu) * lum * 0.16 * la * smoothstep(ou - 0.9, ou, d) * (1.0 - smoothstep(ou, ou + w + 0.03, d));
			trait = max(trait, k);
		}
		e = max(e, trait * smoothstep(0.25, 0.7, prof));
	}
	// Au bord d'un trou à sec, l'eau s'arrondit et descend jusqu'à lui (ReliefMesh,
	// _nappe_penchee), un ourlet d'écume à son pied.
	float versant = PE_MER - monde.y;
	if (versant > 0.01) {
		float mince = monde.y - PE_MER - lu.r + 0.035 * sin(t * 0.8 + a * 11.0);
		float penche = step(0.08, pan) * step(pan, 0.985);
		float k = smoothstep(0.02, 0.22, versant); // elle part de l'eau d'à côté, son écume aussi
		e = mix(e, penche * (1.0 - smoothstep(0.56, 0.74, mince + (fin - 0.5) * 0.26)), k);
		lisse = mix(lisse, penche * (1.0 - smoothstep(0.20, 0.36, mince)), k); // sous le sable
	}
	e = max(e, mousse_ * 0.94);
	vec3 blanc = ecume * lum * 1.05;
	// De près et de haut, l'eau laisse voir : le fond a déjà pris sa couleur
	// (relief.gdshader, pe_a_travers), et un banc qui passe se devine.
	float clair_ = (1.0 - smoothstep(12.0, 34.0, dist)) * smoothstep(0.16, 0.62, vue.y);
	// Au bout du monde le fond s'arrête : là où le regard passerait à côté, elle se ferme.
	vec2 pose = xz - vue.xz * (prof / max(vue.y, 0.05));
	pose = min(pose, monde_cote - pose);
	clair_ *= smoothstep(0.0, 50.0, min(pose.x, pose.y));
	float voile = 1.0 - exp(-prof * mix(1.35, 0.10, clair_));
	voile = min(voile, mix(1.0, 0.24, clair_));
	float al = mix(mix(0.34, 0.19, clair_), 0.97, voile);
	al = mix(al, max(al, 0.50), jardin * clair_);
	al = mix(al, 0.98, f);
	// Le dessus d'une poche creusée au fond de la mer, vu d'en haut : rien qu'un reflet.
	al *= 1.0 - 0.90 * step(0.5, versant) * step(0.985, pan) * step(PE_MER, CAMERA_POSITION_WORLD.y);
	ALBEDO = vec3(0.0);
	EMISSION = mix(c + eclat, blanc, clamp(e, 0.0, 1.0) * 0.92);
	ALPHA = mix(al, 0.96, e) * (1.0 - lisse);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = 0.0;
	pe_feuille = vec4(0.0);
	IRRADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
