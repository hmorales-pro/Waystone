// L'eau autour de la tortue-île et de ses petits : le point (repère de chacun, en blocs), sa
// distance au bord du dos, l'écume qui l'ourle, son sillage, et les ronds de l'eau qui frémit.
#include "res://client/great/tortue_os.gdshaderinc"
uniform float avance = 0.0; // 0 à l'arrêt, 1 en route
uniform float fremit = 0.0; // elle va s'éveiller : l'eau tremble autour d'elle
uniform float quai = 0.0; // sa nageoire posée sur l'eau : le côté, et combien
varying vec2 fr_l;
varying float fr_taille;
varying flat float fr_un;

#define FR_POSER int b_ = int(CUSTOM0.x + 0.5); fr_taille = length(vec3(os[b_ * 3].x, os[b_ * 3 + 1].x, os[b_ * 3 + 2].x)); \
	fr_l = VERTEX.xz * fr_taille; fr_un = CUSTOM0.x; VERTEX = to_place(VERTEX, vec4(CUSTOM0.x, CUSTOM0.x, 0.0, 0.0)); NORMAL = vec3(0.0, 1.0, 0.0);

float fr_bord(vec2 l) {
	vec2 h = vec2(5.96, 7.55) * fr_taille;
	float q = max(length(l / h), 0.001);
	return (q - 1.0) * length(l) / q;
}

// `fin`, `touche` : deux grains de l'eau, qui tiennent au lieu ; `monte` : la houle, là.
float fr_ecume(vec2 l, float d, float t, float fin, float touche, float monte) {
	vec2 h = vec2(5.96, 7.55) * fr_taille;
	float grain = fin - 0.5;
	float devant = smoothstep(0.1, 0.95, -l.y / h.y) * avance;
	float large = (0.13 + 0.05 * sin(t * 1.1 + atan(l.x, l.y) * 5.0 + fr_un) + 0.26 * devant) * mix(0.55, 1.0, fr_taille) + grain * 0.32 + monte * 1.1;
	float e = 1.0 - smoothstep(large, large + 0.07, d);
	// Une onde qui s'en va, brisée.
	float onde = d - mix(0.75, 1.0, devant) * mix(0.5, 1.0, fr_taille) - 0.20 * sin(t * 0.6 + fr_un);
	e = max(e, 0.6 * (1.0 - smoothstep(0.03, 0.09, abs(onde + grain * 0.5))) * smoothstep(0.45, 0.60, touche + 0.12 * devant));
	// Le sillage : deux longues traînées qui s'écartent, un peu d'eau remuée entre elles.
	float queue = l.y - h.y * 0.35;
	float long_ = 15.0 * fr_taille + 2.0;
	float reste = smoothstep(-0.5, 1.5, queue) * (1.0 - smoothstep(long_ * 0.4, long_, queue)) * avance;
	float loin = clamp(queue / long_, 0.0, 1.0);
	float ecart = abs(l.x) - h.x * 0.93 - queue * 0.17;
	e = max(e, (1.0 - smoothstep(0.10 + 0.20 * loin, 0.32 + 0.50 * loin, abs(ecart + grain * 0.9))) * reste * 0.75 * smoothstep(0.38, 0.62, fin * 0.55 + touche * 0.45 + 0.22 * (1.0 - loin)));
	e = max(e, step(ecart, 0.0) * step(0.0, d) * step(0.0, l.y) * avance * (1.0 - smoothstep(0.5, 5.0 * fr_taille, d)) * 0.6 * smoothstep(0.50, 0.62, fin * 0.6 + touche * 0.4));
	// L'eau frémit : des ronds serrés qui partent d'elle.
	float ronds = sin(d * 5.2 - t * 7.0 + grain * 1.6) * (1.0 - smoothstep(0.5, 5.5, d)) * fremit;
	e = max(e, 0.75 * smoothstep(0.52, 0.80, ronds + (touche - 0.5) * 0.7));
	if (abs(quai) > 0.5 && fr_un < 0.5) { // GreatShape.QUAY
		vec2 v = l - vec2(8.1 * sign(quai), -2.3);
		vec2 b = vec2(4.08, 2.38);
		float u = max(v.x * sign(quai) / b.x, 0.0);
		v.y -= 0.15 * u * u;
		float q = max(length(v / b), 0.001);
		float n = (q - 1.0) * length(v) / q;
		e = max(e, (1.0 - smoothstep(0.10 + grain * 0.2, 0.17 + grain * 0.2, n)) * smoothstep(0.5, 1.0, abs(quai)));
	}
	return clamp(e, 0.0, 1.0) * step(-0.6, d);
}
