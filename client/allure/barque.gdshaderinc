// Les barques d'une pierre de passage et l'eau où elles tournent (client/passage_boats.gd) :
// leur mouvement et leurs dessins, les mêmes dans toutes les allures.
// UV.x : ce qu'est le point (PassageBoats.Part). INSTANCE_CUSTOM, pour une barque à flot :
// x sa place sur le tour (0 à 1), y le rayon de ce tour dans ses mesures à elle, z sa voile
// (1 levée ; 0 : le mât est couché, la toile roulée), w son bandeau ; tirée sur le bord, voile
// baissée : x = -1 ; l'eau : x = -2,
// y le nombre de barques à flot, plus la moitié de ce qu'on voit de la première (0 à 1),
// z le rayon de leur tour, w l'onde d'un départ ou d'une arrivée (0 à 1, puis plus rien).
uniform float lampes = 0.0; // part allumée des lampes (Allure.part_lampes)

// TIME repart de zéro toutes les heures : chaque mouvement y fait un nombre entier de
// tours, et rien ne saute.
const float BA_HEURE = 6.2831853 / 3600.0;
const float BA_BORD = 0.36; // rayon de l'eau dans la vasque (MatterMesh)
const float BA_LAMPE = 0.46; // hauteur de la lampe, en tête de mât (PassageBoats.TALL)
const vec3 BA_AMBRE = vec3(1.0, 0.43, 0.09);
const vec3 BA_ECUME = vec3(0.62, 0.80, 0.70);
const vec3 BA_EAUX[3] = vec3[](vec3(0.028, 0.105, 0.108), vec3(0.070, 0.235, 0.205), vec3(0.265, 0.495, 0.370));
// Un bandeau de laine par barque : brique, mousse, ardoise, bois brûlé, prune.
const vec3 BA_BANDES[5] = vec3[](vec3(0.480, 0.120, 0.069), vec3(0.200, 0.300, 0.070), vec3(0.120, 0.200, 0.285), vec3(0.520, 0.215, 0.060), vec3(0.230, 0.080, 0.130));

varying flat vec4 ba_info;
varying flat float ba_sorte;
varying vec3 ba_ici;

float ba_tours(float par_heure) {
	return TIME * BA_HEURE * par_heure;
}

// Où en est, sur son tour, la barque de place `place`.
float ba_angle(float place) {
	return 6.2831853 * place + ba_tours(140.0);
}

// Place d'un point et de sa normale ; vertex() a d'abord noté ba_info, ba_sorte, ba_ici.
// `loin` : à combien de blocs de l'œil.
void ba_sommet(inout vec3 p, inout vec3 n, float sorte, vec4 info, float loin) {
	bool eau = sorte > 4.5;
	if (eau != (info.x < -1.5)) {
		p = vec3(0.0);
		return;
	}
	if (eau) {
		return;
	}
	if (sorte > 3.5) { // allumée, la flamme grandit un peu avec la distance : on la voit de loin
		vec3 mat = vec3(0.03, BA_LAMPE, 0.0);
		p = mat + (p - mat) * (1.0 + 0.9 * lampes * smoothstep(5.0, 16.0, loin));
	}
	if (sorte > 0.5 && (info.x < 0.0 || info.z < 0.5)) {
		bool toile = sorte > 1.5 && sorte < 3.5;
		if (toile && p.x > 0.03) {
			p = vec3(0.03, 0.02, 0.0); // le foc est dans la coque
		} else if (toile) { // roulée le long du mât, une arête en haut
			float bord = clamp((0.018 - p.x) / 0.20, 0.0, 1.0);
			float cote = n.z > 0.0 ? 1.0 : -1.0;
			p = vec3(0.12 - p.y * 0.55, 0.068 + 0.044 * bord, cote * 0.021 * (1.0 - bord));
			n = normalize(vec3(0.0, 0.55, cote));
		} else {
			p = vec3(0.12 - p.y * 0.55, 0.072 + p.x - 0.03, p.z);
			n = vec3(-n.y, n.x, n.z);
		}
	}
	if (info.x < 0.0) {
		return;
	}
	float o = info.x * 21.0;
	if (sorte > 1.5 && sorte < 3.5) {
		n.y = abs(n.y); // des deux côtés, la toile prend le jour du ciel
		p.z += sin(ba_tours(2300.0) + p.x * 26.0 + p.y * 11.0 + o) * 0.007 * smoothstep(0.0, 0.16, abs(p.x - 0.03));
	}
	float gite = -0.07 + 0.055 * sin(ba_tours(1050.0) + o);
	float tangue = 0.055 * sin(ba_tours(1370.0) + o * 1.7);
	mat3 balance = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(gite), sin(gite)), vec3(0.0, -sin(gite), cos(gite)))
		* mat3(vec3(cos(tangue), sin(tangue), 0.0), vec3(-sin(tangue), cos(tangue), 0.0), vec3(0.0, 0.0, 1.0));
	float a = ba_angle(info.x);
	mat3 cap = mat3(vec3(-sin(a), 0.0, cos(a)), vec3(0.0, 1.0, 0.0), vec3(-cos(a), 0.0, -sin(a)));
	p = cap * (balance * p) + vec3(cos(a), 0.0, sin(a)) * info.y;
	p.y += 0.006 * sin(ba_tours(1210.0) + o);
	n = cap * (balance * n);
}

// Un trait de pinceau là où `d` est nul, large de `large` de chaque côté ; de loin, il
// se fond au lieu de scintiller.
float ba_trait(float d, float large) {
	float w = fwidth(d);
	return (1.0 - smoothstep(large, large + w + large * 0.6, abs(d))) * clamp(large * 3.0 / max(w, 0.0001), 0.0, 1.0);
}

// L'eau : claire au milieu, des rides qui dorment, le sillage et l'ombre de chaque
// barque, le reflet de sa lampe, l'onde d'un départ ou d'une arrivée. `grain` : le
// pinceau de l'allure.
vec3 ba_eau(vec4 grain, out vec3 lueur) {
	int n = int(ba_info.y);
	vec2 q = ba_ici.xz;
	float d = length(q) / BA_BORD;
	float ici = d + (grain.g - 0.5) * 0.30;
	vec3 c = mix(mix(BA_EAUX[2], BA_EAUX[1], smoothstep(0.02, 0.55, ici)), BA_EAUX[0], smoothstep(0.50, 1.02, ici));
	c *= 0.90 + grain.r * 0.20;
	float a = atan(q.y, q.x);
	float onde = d * 4.2 - ba_tours(210.0) * 0.6366 + (grain.r - 0.5) * 0.9;
	float brise = sin(a * 2.0 + floor(onde + 0.5) * 2.4 + ba_tours(60.0)) + (grain.a - 0.5) * 1.2;
	c = mix(c, BA_ECUME, ba_trait(fract(onde + 0.5) - 0.5, 0.045) * smoothstep(0.25, 0.65, brise) * (n > 0 ? 0.34 : 0.14));
	lueur = vec3(0.0);
	for (int i = 0; i < n; i++) {
		float la = i == 0 ? fract(ba_info.y) * 2.0 : 1.0;
		float t = ba_angle(float(i) / float(n));
		vec2 v = q - vec2(cos(t), sin(t)) * ba_info.z;
		vec2 b = vec2(dot(v, vec2(-sin(t), cos(t))), dot(v, vec2(-cos(t), -sin(t)))); // le long de la coque, en travers
		c *= 1.0 - 0.42 * la * (1.0 - smoothstep(0.55, 1.5, length(b / vec2(0.13, 0.055))));
		float loin = -b.x - 0.05;
		c = mix(c, BA_ECUME, ba_trait(abs(b.y) - 0.028 - loin * 0.24, 0.006) * smoothstep(0.0, 0.03, loin) * (1.0 - smoothstep(0.10, 0.24, loin)) * 0.75 * la);
		lueur += la * BA_AMBRE * exp(-dot(b, b) * 90.0) * (0.55 + 0.9 * smoothstep(0.35, 0.65, grain.g));
	}
	lueur *= lampes * 0.55;
	float w = ba_info.w;
	if (w > 0.0 && w < 1.0) {
		float anneaux = ba_trait(d - w * 1.15, 0.022) + 0.7 * ba_trait(d - w * 1.15 + 0.20, 0.015) * step(0.20, w * 1.15);
		c = mix(c, BA_ECUME * 1.2, anneaux * (1.0 - w * w) * 0.75);
	}
	return c;
}

// Couleur d'une barque, `c` la sienne : le creux de la coque et ses deux bancs, le bandeau
// de la laine.
vec3 ba_couleur(vec3 c) {
	if (ba_sorte < -0.5) {
		float x = ba_ici.x;
		float large = x < -0.06 ? mix(0.030, 0.058, (x + 0.155) / 0.095) : x < 0.06 ? 0.056 : mix(0.054, 0.004, (x - 0.06) / 0.115);
		float w = fwidth(ba_ici.z) + 0.0005;
		float dedans = smoothstep(0.0, w, large - 0.012 - abs(ba_ici.z)) * step(-0.142, x);
		return c * mix(vec3(1.0), vec3(0.40, 0.33, 0.30), dedans * step(0.013, abs(abs(x + 0.02) - 0.075)));
	}
	return ba_sorte > 2.5 && ba_sorte < 3.5 ? BA_BANDES[int(ba_info.w + 0.5) % 5] * clamp(c.g * 1.6, 0.6, 1.0) : c;
}

// Allumée, la lampe n'est plus que sa flamme.
vec3 ba_eteint(vec3 c) {
	return ba_sorte > 3.5 && ba_sorte < 4.5 && ba_info.x >= 0.0 ? c * (1.0 - lampes) : c;
}

// Ce qui luit : la lampe elle-même, et sa chaleur en haut de la voile et du mât. Celle d'une
// barque au repos est éteinte.
vec3 ba_lueur(vec3 c) {
	float part = ba_info.x < 0.0 ? 0.0 : lampes;
	if (ba_sorte > 3.5) {
		return BA_AMBRE * mix(0.20, 1.35, part);
	}
	return c * vec3(1.0, 0.55, 0.22) * (exp((ba_ici.y - BA_LAMPE) * 9.0) * 1.1 + 0.10) * part * step(0.5, ba_sorte);
}
