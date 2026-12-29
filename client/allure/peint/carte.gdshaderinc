// La carte des hauteurs, lue par les shaders : un point `k` = texture(carte, …). La table
// de ses canaux est en tête de carte.gd, dont les fonctions du même nom lisent pareil
// (testé). Une densité négative dit deux choses : de la terre remuée à terre, un herbier
// sous la mer ; un shader ne lit donc jamais g ni b lui-même.
const float CA_REMUE = -1.0; // carte.gd : LISIERE
const float CA_FOND = -0.5; // carte.gd : FOND

// Densité de l'herbe d'un pré, d'une dune, d'un îlot du marais.
float ca_pre(vec4 k) {
	return clamp(k.g, 0.0, 1.0);
}

// 1 en forêt.
float ca_foret(vec4 k) {
	return clamp(k.b, 0.0, 1.0) * (1.0 - step(k.r, -0.05));
}

// 1 là où l'on a creusé ou posé. `g` seul : arbre.gdshaderinc en lit quatre à la fois.
float ca_remue(float g) {
	return step(g, CA_REMUE - 0.01);
}

// 1 dans l'eau, 0 à terre et dans un trou à sec, même plus bas que la mer.
float ca_noye(vec4 k) {
	return step(k.r, -0.05) * (1.0 - ca_remue(k.g));
}

// 1 là où quelque chose peut pousser au fond ; en douceur vers la rive, où la carte mêle
// ses points à ceux de la terre.
float ca_fond(vec4 k) {
	return (1.0 - smoothstep(CA_FOND - 0.3, CA_FOND, k.r)) * (1.0 - ca_remue(k.g));
}

// Densité de l'herbier, 0 à 1.
float ca_herbier(vec4 k) {
	return clamp(-k.g, 0.0, 1.0) * ca_fond(k);
}

// Densité des massifs, 0 à 1 : en eau douce, des galets seulement.
float ca_massif(vec4 k) {
	return clamp(abs(k.b), 0.0, 1.0) * ca_fond(k);
}

// 1 en eau douce (mare, étang).
float ca_douce(vec4 k) {
	return step(k.b, -0.01) * step(k.r, -0.05);
}

// Le point `k`, lu en `uv` entre quatre cases, sans l'herbier qui n'y est pas : de la terre
// remuée d'un trou à sec au fond nu d'à côté, sa densité passerait par toutes celles d'un
// herbier, et la lèvre du trou serait verte. Rien ne pousse si près d'un trou (carte.gd :
// LOIN_DU_BATI) : on n'y perd rien. À demander avant ca_herbier et ca_massif.
vec4 ca_net(sampler2D points, vec2 uv, vec4 k) {
	if (k.g < 0.0 && k.r < CA_FOND) {
		vec4 g = textureGather(points, uv, 1);
		if (min(min(g.x, g.y), min(g.z, g.w)) < CA_REMUE - 0.01) {
			k.gb = vec2(0.0);
		}
	}
	return k;
}
