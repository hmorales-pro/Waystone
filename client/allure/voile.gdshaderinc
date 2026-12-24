// La voile de laine d'un radeau (VoileMesh) : toute sa forme se calcule ici, la même
// dans toutes les allures. Le repère du nœud est celui du mât : son pied à
// l'origine, l'avant du radeau en -z. Raft.blow tient ces réglages à jour, voile par voile.
// Sommets : UV2.x = sorte (0 bois fixe, 1 bois de la vergue, 2 toile, 3 cordage,
// 4 fanion) ; toile : UV = (de -1 à 1 en travers, de 0 en haut à 1 en bas), UV2.y =
// sa demi-largeur de ce côté, COLOR.a = la moyenne des deux ; cordage : UV.x = de la
// toile au pied, UV2.y = demi-largeur (signée) du coin qu'il tient ; fanion : UV.x = le
// long, UV.y = en travers.
instance uniform float gonfle = 0.10;  // 0 : elle pend ; 1 : pleine
instance uniform float brasse = 0.0;   // de combien la vergue tourne autour du mât (rad)
instance uniform float fremit = 0.25;  // tremblement de la toile, 0 à 1
instance uniform vec2 souffle = vec2(0.0, -1.0); // vers où va le vent, repère du radeau (x, z)

const float VO_HAUT = 3.62;
const float VO_BAS = 1.96;
const float VO_CREUX = 0.78;
const vec3 VO_ATTACHE = vec3(0.40, 0.98, 0.36);

vec3 vo_tourne(vec3 p) {
	float c = cos(brasse);
	float s = sin(brasse);
	return vec3(p.x * c + p.z * s, p.y, p.z * c - p.x * s);
}

// Point de la toile, vergue droite.
vec3 vo_toile(float u, float v, float large, float moyen) {
	float t = TIME;
	float pli = sin(v * 2.30);
	float bombe = pli * (1.0 - 0.80 * u * u);
	float creux = (gonfle * VO_CREUX * min(moyen * 0.78, 1.0) + 0.035 * sin(t * 0.8)) * bombe;
	creux += fremit * v * (0.055 * sin(u * 4.2 + v * 5.0 - t * 7.0) + 0.030 * sin(u * 9.0 - t * 11.0));
	float y = mix(VO_HAUT, VO_BAS, v) + gonfle * 0.34 * v * v * (1.0 - u * u);
	return vec3(u * large * (1.0 - 0.09 * gonfle * pli), y, -0.10 - creux);
}

void vo_sommet(inout vec3 p, inout vec3 n, vec2 uv, vec2 uv2, float moyen) {
	if (uv2.x < 0.5) {
		return;
	}
	if (uv2.x < 1.5) {
		p = vo_tourne(p);
		n = vo_tourne(n);
	} else if (uv2.x < 2.5) {
		const float PAS_TOILE = 0.04;
		vec3 a = vo_toile(uv.x, uv.y, uv2.y, moyen);
		vec3 du = vo_toile(uv.x + PAS_TOILE, uv.y, uv2.y, moyen) - a;
		vec3 dv = vo_toile(uv.x, uv.y + PAS_TOILE, uv2.y, moyen) - a;
		p = vo_tourne(a);
		n = vo_tourne(normalize(cross(dv, du))); // vers l'arrière
	} else if (uv2.x < 3.5) {
		vec3 coin = vo_tourne(vo_toile(sign(uv2.y), 1.0, abs(uv2.y), moyen));
		vec3 pied = vec3(sign(uv2.y) * VO_ATTACHE.x, VO_ATTACHE.yz);
		p = mix(coin, pied, uv.x) + n * 0.014;
		p.y -= sin(uv.x * PI) * mix(0.16, 0.02, gonfle);
	} else {
		vec2 cote = vec2(-souffle.y, souffle.x);
		float s = uv.x;
		vec2 ou = souffle * s * 0.62 + cote * sin(s * 6.0 - TIME * 5.5) * 0.075 * s;
		p = vec3(ou.x, p.y - 0.09 * s * s, ou.y);
		n = vec3(-cote.x, 0.0, -cote.y);
	}
}

// Couleur de la laine en `uv` : des laizes cousues, deux bandes tissées, un ourlet.
// `fin` : netteté des traits (0 : au loin, ils s'effacent).
vec3 vo_laine(vec3 laine, vec3 bande, vec3 filet, vec2 uv, float large, float fin) {
	float v = uv.y;
	float w = fwidth(v) + 0.006;
	vec3 c = laine;
	c = mix(c, bande, smoothstep(0.56 - w, 0.56 + w, v) * (1.0 - smoothstep(0.76 - w, 0.76 + w, v)));
	float traits = 2.0 - smoothstep(0.026, 0.026 + w, abs(v - 0.505)) - smoothstep(0.026, 0.026 + w, abs(v - 0.815));
	c = mix(c, filet, clamp(traits, 0.0, 1.0));
	float x = uv.x * large / 0.47;
	float couture = 1.0 - smoothstep(0.0, 0.05 + fwidth(x) * 1.2, abs(fract(x + 0.5) - 0.5));
	c *= 1.0 - 0.16 * couture * fin;
	float ourlet = max(smoothstep(0.94, 0.985, abs(uv.x)), max(smoothstep(0.965, 0.99, v), 1.0 - smoothstep(0.01, 0.03, v)));
	return c * (1.0 - 0.22 * ourlet * fin);
}
