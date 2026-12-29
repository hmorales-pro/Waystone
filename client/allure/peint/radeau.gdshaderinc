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
