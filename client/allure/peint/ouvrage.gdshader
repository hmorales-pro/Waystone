// Ouvrages peints : larges planches au fil brossé, bardeaux ronds sous d'épais
// coussins de mousse, pierre et brique adoucies ; du pied (plus sombre, un peu
// moussu) vers le haut (chaud).
// UV : longueur en blocs, x le long du fil. CUSTOM0 : genre, hasard (toit :
// bosse du coussin), ombre, mousse (0 à 0,5 ; ailleurs que sur un toit : 0,5, un
// coin que touche le sol, OuvrageMesh.TENU).
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#define PE_VARIE
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/peint/carte.gdshaderinc"
uniform vec3 mousse : source_color = vec3(0.46, 0.58, 0.28);
uniform sampler2D carte : filter_linear, repeat_disable;
uniform bool mobile = false; // sur un radeau : les motifs suivent son repère, pas le monde
varying vec4 info;
varying flat float genre;
varying vec3 monde;
varying vec3 lieu; // où se lisent les motifs : le monde, ou le radeau
varying vec3 normale;
varying vec3 normale_lieu;
varying vec2 cap; // axe x du lieu, vu de dessus

void vertex() {
	info = CUSTOM0;
	genre = floor(CUSTOM0.x * 255.0 + 0.5);
	if (genre == 6.0) {
		VERTEX.xz += vec2(sin(TIME * 6.0 + VERTEX.y * 5.0 + info.y * 20.0), cos(TIME * 5.0 + VERTEX.y * 4.0)) * 0.07 * UV.y;
		VERTEX.y += sin(TIME * 7.0 + info.y * 30.0) * 0.06 * UV.y;
	}
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lieu = mobile ? VERTEX : monde;
	// Rien n'est tiré au cordeau : tout ondule d'un doigt, selon le lieu ; pas là où le
	// sol touche un mur : il est à sa place exacte, un jour s'ouvrirait entre eux.
	if ((genre < 5.0 || genre == 10.0) && (genre == 2.0 || info.w < 0.25)) {
		vec3 o = sin(lieu.yzx * vec3(0.9, 1.1, 0.8) + lieu.zxy * vec3(0.7, 0.6, 1.0) + 1.3);
		VERTEX += o * (genre == 2.0 ? 0.045 : 0.015); // les murs, moins : leurs panneaux se touchent
	}
	if (genre == 9.0) { // brins et fleurs du faîte
		vec3 o = sin(lieu.yzx * vec3(0.9, 1.1, 0.8) + lieu.zxy * vec3(0.7, 0.6, 1.0) + 1.3);
		VERTEX += o * 0.045;
		VERTEX.xz += (al_vent(monde) * 0.16 + allure_vent.xy * 0.03) * UV.y * UV.y;
	}
	normale = normalize(mat3(MODEL_MATRIX) * NORMAL);
	normale_lieu = mobile ? NORMAL : normale;
	cap = mobile ? normalize(MODEL_MATRIX[0].xz) : vec2(1.0, 0.0);
}

float joint(float d, float large) {
	float w = fwidth(d);
	return (1.0 - smoothstep(large, large + w * 1.5 + 0.012, d)) * clamp(large * 4.0 / max(w, 0.0001), 0.0, 1.0);
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec2 p = UV;
	vec3 n = normalize(normale);
	float bas = 1.0;
	float mou = 0.0; // mousse, 0 à 1
	vec3 traverse = vec3(0.0);
	float touche = texture(pinceau, lieu.xz * 0.15 + lieu.y * vec2(0.11, 0.17)).g - 0.5;
	if (genre == 0.0) {
		float large = 0.40;
		// Planches de largeurs inégales, un peu de travers, mises bout à bout.
		float y = p.y + 0.085 * sin(p.y * 5.1 + 1.0) + 0.022 * sin(p.x * 0.85 + p.y * 2.3) + (texture(pinceau, vec2(p.x * 0.03, 0.17)).r - 0.5) * 0.05;
		float rang = floor(y / large);
		float bout = fract(p.x / 4.7 + al_hash(vec2(rang, 5.0)));
		rang += floor(p.x / 4.7 + al_hash(vec2(rang, 5.0))) * 17.0;
		float dans = fract(y / large);
		float ton = al_hash(vec2(rang, 3.0));
		float fil = texture(pinceau, vec2(p.x * 0.035 + ton, y * 0.42 + ton * 5.0)).g - 0.5;
		float fin = texture(pinceau, vec2(p.x * 0.06 + ton * 3.0, y * 1.6)).a - 0.5;
		c *= 0.93 + ton * 0.16 + fil * 0.30 + fin * 0.16;
		c = mix(c, c * vec3(1.08, 0.97, 0.88), al_hash(vec2(rang, 8.0)) * 0.6);
		// Chaque planche est bombée : claire en haut, ombrée dessous.
		c *= mix(0.90, 1.07, smoothstep(0.0, 0.9, dans));
		c *= 1.0 - 0.32 * max(joint(min(dans, 1.0 - dans) * large, 0.012), joint(min(bout, 1.0 - bout) * 4.7, 0.008) * 0.55);
		n = normalize(n + vec3(0.0, (dans - 0.5) * 0.35, 0.0) * step(abs(n.y), 0.5));
	} else if (genre == 1.0) {
		float fil = texture(pinceau, vec2(p.x * 0.05, p.y * 0.5 + info.y * 7.0)).g - 0.5;
		c *= 0.96 + info.y * 0.1 + fil * 0.42;
	} else if (genre == 2.0) {
		// Bardeaux ronds, en écailles.
		vec2 q = vec2(p.x / 0.46, p.y / 0.40);
		float rang = floor(q.y);
		float dans = fract(q.y);
		float dec = 0.5 * mod(rang, 2.0) + (al_hash(vec2(rang, 1.0)) - 0.5) * 0.2;
		float x = fract(q.x + dec) - 0.5;
		float arrondi = 0.80 + 0.18 * sqrt(max(1.0 - 4.0 * x * x, 0.0));
		vec2 cle = vec2(floor(q.x + dec), rang);
		float dessous = step(arrondi, dans);
		if (dessous > 0.5) { // on voit l'écaille du rang d'après
			float d2 = 0.5 * mod(rang + 1.0, 2.0) + (al_hash(vec2(rang + 1.0, 1.0)) - 0.5) * 0.2;
			cle = vec2(floor(q.x + d2), rang + 1.0);
		}
		float ton = al_hash(cle);
		c *= 0.82 + ton * 0.34 + touche * 0.25;
		c = mix(c, c * vec3(1.10, 0.92, 0.82), al_hash(cle + 5.0) * 0.7);
		// Chaque écaille claire au bord, l'ombre franche dessous : de haut, ce sont encore
		// des bardeaux, pas un chemin de terre.
		c *= dessous > 0.5 ? mix(0.44, 0.78, (dans - arrondi) / max(1.0 - arrondi, 0.05)) : mix(0.90, 1.20, dans / arrondi);
		// Coussins : le volume vient du maillage ; ici le velours, les touches et
		// les creux, en trois verts, du sapin des creux au miel des sommets.
		// Projetés du lieu, de dessus ou de face : jamais étirés sur la pente
		// ni au bord du toit.
		float dessus = smoothstep(0.30, 0.55, abs(n.y));
		vec2 pm = lieu.xz * 0.72;
		vec2 pf = (abs(normale_lieu.x) > abs(normale_lieu.z) ? lieu.zy : lieu.xy) * 0.72;
		vec4 g1 = mix(texture(pinceau, pf * 0.55), texture(pinceau, pm * 0.55), dessus);
		vec4 g2 = mix(texture(pinceau, pf * 1.55 + 0.31), texture(pinceau, pm * 1.55 + 0.31), dessus);
		float bosse = clamp(info.y + (0.42 - g1.g) * 0.75 + (0.42 - g2.g) * 0.42, 0.0, 1.0);
		float bordure = info.w * 2.0 + (g1.a - 0.5) * 0.34 + (g2.a - 0.5) * 0.26;
		mou = smoothstep(0.42, 0.50, bordure);
		vec3 creux = vec3(0.075, 0.150, 0.036);
		vec3 corps = vec3(0.205, 0.330, 0.068);
		vec3 cime = vec3(0.445, 0.500, 0.120);
		vec3 vert = mix(mix(creux, corps, smoothstep(0.02, 0.46, bosse)), cime, smoothstep(0.42, 0.98, bosse));
		vert *= 0.92 + (g2.a - 0.5) * 0.30 + touche * 0.16;
		vert = mix(vert, vert * vec3(1.28, 0.96, 0.66), smoothstep(0.55, 0.80, texture(pinceau, lieu.xz * 0.043 + 0.2).r));
		c *= 1.0 - 0.45 * smoothstep(0.24, 0.42, bordure) * (1.0 - mou); // l'ombre du coussin sur les bardeaux
		c = mix(c, mix(c, corps * 1.1, 0.22), 1.0 - mou); // les bardeaux nus ont verdi
		c = mix(c, vert, mou);
		vec2 pente = vec2(texture(pinceau, pm * 1.55 + vec2(0.325, 0.31)).g - g2.g, texture(pinceau, pm * 1.55 + vec2(0.31, 0.325)).g - g2.g);
		pente = pente.x * cap + pente.y * vec2(-cap.y, cap.x);
		n = normalize(n + (vec3(pente.x, 0.0, pente.y) * 2.2 * dessus * (1.0 - smoothstep(16.0, 42.0, distance(monde, CAMERA_POSITION_WORLD))) + vec3(0.0, 0.10, 0.0)) * mou);
		traverse = vec3(0.10, 0.12, 0.02) * mou * bosse;
	} else if (genre == 3.0) {
		float rang = floor(p.y / 0.25);
		float x = p.x + 0.25 * mod(rang, 2.0);
		float ton = al_hash(vec2(floor(x / 0.5), rang));
		float d = min(abs(fract(x / 0.5 + 0.5) - 0.5) * 0.5, abs(fract(p.y / 0.25 + 0.5) - 0.5) * 0.25);
		c = mix(c * (0.86 + ton * 0.26 + touche * 0.2), vec3(0.62, 0.55, 0.47), joint(d, 0.012) * 0.55);
	} else if (genre == 4.0) {
		float rang = floor(p.y / 0.5);
		float x = p.x + 0.45 * mod(rang, 2.0) + al_hash(vec2(rang, 2.0)) * 0.2;
		float ton = al_hash(vec2(floor(x / 0.9), rang));
		float d = min(abs(fract(x / 0.9 + 0.5) - 0.5) * 0.9, abs(fract(p.y / 0.5 + 0.5) - 0.5) * 0.5);
		c *= 0.92 + ton * 0.16 + touche * 0.25;
		c *= 1.0 - 0.28 * joint(d, 0.016);
	}
	if (genre == 11.0) { // taillé dans une seule pierre : ni joint ni fil, les coups du ciseau
		vec4 t = texture(pinceau, lieu.xz * 0.42 + lieu.y * vec2(0.23, 0.37));
		c *= 0.90 + (t.b * 0.6 + t.g * 0.4) * 0.22 + touche * 0.18;
	}
	if (genre == 10.0) { // laine : une trame molle, des touches larges
		c *= 0.96 + touche * 0.34 + (texture(pinceau, p * 0.9).g - 0.5) * 0.22;
		c *= 1.0 - 0.10 * smoothstep(0.35, 0.5, abs(fract(p.y * 15.0) - 0.5)) * clamp(1.0 - fwidth(p.y) * 12.0, 0.0, 1.0);
		traverse = c * 0.12;
	}
	if (genre == 9.0) {
		c = UV.x > 0.5 ? c * mix(0.86, 1.04, smoothstep(0.8, 1.0, UV.y) * 0.3 + 0.7) : c * mix(vec3(0.42, 0.50, 0.42), vec3(1.40, 1.24, 0.95), UV.y);
		n = normalize(n + vec3(0.0, 0.8, 0.0));
		traverse = c * 0.55;
		mou = 1.0 - UV.x * 0.6;
	}
	if (genre < 5.0 && genre != 2.0 || genre == 11.0) {
		// Pied moussu et plus froid ; le haut prend le chaud du ciel.
		float sol = texture(carte, (monde.xz - peint_carte.xy) / peint_carte.z).r + PE_MER;
		float h = mix(2.0, monde.y - sol, peint_carte.w);
		// À bord, le sol est le pont (dessus à y = 1 dans le repère du radeau), jamais le
		// fond de la mer que dit la carte. Le pont et ses rondins gardent le ton du haut.
		if (mobile) {
			h = lieu.y > 1.005 ? lieu.y - 1.0 : 2.6;
		}
		bas = smoothstep(-0.2, 2.6, h + touche * 1.2);
		c *= mix(vec3(0.82, 0.82, 0.84), vec3(1.07, 1.02, 0.95), bas);
		c = mix(c, mousse * 0.72, (1.0 - smoothstep(0.05, 0.75, h + touche * 1.6)) * 0.45 * smoothstep(PE_MER + 1.4, PE_MER + 2.6, monde.y) * float(!mobile)); // jamais sur un radeau
	}
	c *= 1.0 - info.z * 0.35;
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = touche * 0.32;
	pe_feuille = vec4(traverse, 0.20);
	pe_tendre = mix(0.20, 0.30, mou);
	pe_vert = mou * 0.55;
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO) * (1.0 - info.z * 0.35), 1.0);
	if (genre == 6.0) {
		// Flamme peinte : trois tons, du jaune pâle au corail.
		float k = clamp(UV.y + touche * 0.4, 0.0, 1.0);
		vec3 f = mix(mix(vec3(1.0, 0.80, 0.34), vec3(1.0, 0.47, 0.075), smoothstep(0.10, 0.40, k)), vec3(0.90, 0.19, 0.045), smoothstep(0.50, 0.90, k));
		ALBEDO = vec3(0.0);
		pe_feuille = vec4(0.0);
		EMISSION = f * 1.15;
	} else {
		EMISSION = COLOR.rgb * COLOR.a * mix(0.75, 1.5, allure_heure.z);
	}
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
	// Bâti dans la mer, vu d'en haut : la couleur de l'eau, comme le fond autour ; jamais
	// une cave.
	if (monde.y < PE_MER && peint_eau.a <= 0.0 && CAMERA_POSITION_WORLD.y > PE_MER) {
		vec4 k = textureLod(carte, (monde.xz + n.xz * 0.6 - peint_carte.xy) / peint_carte.z, 0.0);
		FOG = mix(FOG, pe_a_travers(monde, CAMERA_POSITION_WORLD, FOG), ca_noye(k) * peint_carte.w);
	}
}
