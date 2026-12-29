// Ce qui flotte (allure.gd), pour l'eau qui l'ourle d'écume et le sable qui garde son
// ombre : les quatre radeaux les plus proches, case par case. Un pont n'est pas
// toujours un rectangle.
uniform vec4 radeaux[4]; // centre du pont (x, z), cap (cos, sin)
uniform vec4 radeaux_taille[4]; // demi-largeur, demi-longueur, vitesse, hauteur du pont sur l'eau
uniform vec2 radeaux_vitesse[4]; // où il va vraiment (x, z du monde, blocs/s) : à la dérive, pas vers sa proue
uniform vec4 radeaux_coin[4]; // coin de la grille, depuis ce centre (repère du radeau)
uniform int radeaux_rangs[48]; // douze rangs par radeau : bit i, la case (i, rang) a un bloc
uniform int nombre_radeaux = 0;

// Du monde au repère du radeau, depuis le centre de son pont.
vec2 ra_local(vec2 v, vec2 cs) {
	return vec2(v.x * cs.x - v.y * cs.y, v.x * cs.y + v.y * cs.x);
}

// Distance au bord du pont (négative dedans), exacte jusqu'à un bloc environ ; `marge` :
// ce dont chaque case dépasse.
float ra_coque(int i, vec2 l, vec2 marge) {
	vec2 g = l - radeaux_coin[i].xy;
	ivec2 k = ivec2(floor(g));
	float d = 2.0;
	for (int z = max(k.y - 1, 0); z <= min(k.y + 1, 11); z++) {
		int rang = radeaux_rangs[i * 12 + z];
		for (int x = max(k.x - 1, 0); x <= min(k.x + 1, 8); x++) {
			if (((rang >> x) & 1) == 1) {
				vec2 q = abs(g - vec2(float(x), float(z)) - 0.5) - 0.5 - marge;
				d = min(d, length(max(q, 0.0)) + min(max(q.x, q.y), 0.0));
			}
		}
	}
	return d;
}

// Son écume, de 0 à 1, au point `l` de son repère (cap `cs`) ; `autour` : distance au bois ;
// `monte` : ce que la houle fait monter la coque là ; `fin`, `brosse_` : deux grains de
// l'eau, qui tiennent au lieu : ce que laisse le radeau reste où il l'a laissé.
// Tout se range selon sa vitesse, et ni sa proue ni le vent : à la dérive, c'est là qu'on
// lit où il va. Devant, un ourlet plus large et une moustache ; derrière, deux traînées et
// un peu de bouillon entre elles.
float ra_ecume(int i, vec2 l, vec2 cs, float autour, float monte, float t, float fin, float brosse_) {
	vec2 h = radeaux_taille[i].xy;
	vec2 v = ra_local(radeaux_vitesse[i], cs);
	float s = length(v);
	float va = smoothstep(0.06, 0.45, s);
	if (va <= 0.0 && autour > 1.0) {
		return 0.0; // au repos, rien qu'un ourlet
	}
	float vite = clamp((s - 0.6) * 0.35, 0.0, 1.0);
	vec2 d = s > 0.01 ? v / s : vec2(0.0, -1.0);
	vec2 cote = vec2(-d.y, d.x);
	float le_long = dot(l, d);
	float en_travers = dot(l, cote);
	float devant = smoothstep(0.10, 0.95, le_long / max(dot(abs(d), h), 0.5)) * va;
	float grain = fin - 0.5;
	// Rondins côte à côte, dans la longueur : l'écume suit chacun, plus large là où il s'enfonce.
	float bord_l = ra_coque(i, l, vec2(-0.12, 0.14));
	float large = 0.055 + 0.045 * sin(t * 1.3 + l.x * 2.1 + l.y * 1.7) + 0.10 * vite + 0.13 * devant + grain * 0.20 - monte * 0.9;
	float e = (1.0 - smoothstep(large, large + 0.05, bord_l)) * step(-0.12, bord_l);
	// Une onde qui s'en va, brisée ; en route, il n'en reste qu'une moustache devant lui.
	float onde = autour - mix(0.42, 0.30 + 0.16 * vite, va) - 0.16 * sin(t * 0.7 + float(i)) * (1.0 - 0.6 * va);
	e = max(e, 0.60 * (1.0 - smoothstep(0.018, 0.055 + 0.03 * devant, abs(onde + grain * 0.30))) * smoothstep(0.46, 0.60, brosse_ + 0.10 * devant) * mix(1.0, devant * 1.4, va));
	if (va <= 0.0) {
		return e;
	}
	// Les traînées partent des deux bouts les plus écartés de sa route.
	vec2 bout = clamp(cote * 8.0, -1.0, 1.0);
	float vers = en_travers < 0.0 ? -1.0 : 1.0;
	float queue = dot(d * bout, h) * vers - dot(abs(d) * (1.0 - abs(bout)), h) - le_long;
	float long_ = 6.0 + 1.6 * vite;
	float reste = smoothstep(-0.5, 0.3, queue) * (1.0 - smoothstep(long_ * 0.45, long_, queue)) * va;
	float loin = clamp(queue / long_, 0.0, 1.0);
	float ecart = abs(en_travers) - dot(abs(cote), h) - queue * mix(0.12, 0.24, vite);
	float gros = mix(0.10, 0.15, vite) + 0.10 * loin;
	float trait = 1.0 - smoothstep(gros, gros + 0.12, abs(ecart + 0.06 + grain * 0.36));
	e = max(e, trait * reste * 0.90 * smoothstep(0.24, 0.44, fin * 0.6 + brosse_ * 0.4 + 0.26 * (1.0 - loin) - 0.04));
	// Entre les deux, de l'eau remuée, de plus en plus rare.
	float bouillon = step(ecart, 0.0) * step(0.0, autour) * step(le_long, 0.0) * va * (1.0 - smoothstep(0.4, mix(2.6, 3.8, vite), autour));
	return max(e, bouillon * 0.74 * smoothstep(0.48, 0.60, fin * 0.6 + brosse_ * 0.4 + 0.12 * (1.0 - autour)));
}
