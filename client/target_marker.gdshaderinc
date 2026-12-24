// Repère de visée (TargetMarker) : des traits de lumière chaude, bordés d'un peu
// d'encre pour se lire sur la neige comme sur la roche, de la même épaisseur de
// loin. Chaque arête est un ruban de quatre sommets : NORMAL suit l'arête, UV =
// (côté, bout), UV2 = (longueur, sorte). Une face pleine : sorte FACE, UV de 0 à 1.
// PRESENCE : l'opacité des traits, donnée par chaque passe.

global uniform vec4 allure_heure; // z : la nuit

uniform vec3 cream : source_color = vec3(1.0, 0.96, 0.89);
uniform vec3 ink : source_color = vec3(0.13, 0.09, 0.06);
uniform float half_width = 0.030; // blocs, encre comprise
uniform float half_pixels = 2.8; // au moins
uniform float bracket = 0.30; // longueur des équerres, aux coins

const float SOLID = 0.0; // se prend : équerres aux coins, arête légère entre elles
const float DOTTED = 1.0; // ne se prend pas, ou case d'à côté : pointillé
const float FACE = 2.0; // la face contre laquelle on pose

varying flat float width;
varying flat vec2 kind; // longueur, sorte

void vertex() {
	kind = UV2;
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_eye = normalize(-p);
	width = half_width;
	if (kind.y < FACE - 0.5) {
		width = max(half_width, half_pixels * 2.0 * -p.z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y));
		vec3 along = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
		vec3 across = cross(along, to_eye);
		p += across / max(length(across), 0.05) * UV.x * width + along * (UV.y * 2.0 - 1.0) * width;
	}
	// Un peu devant ce qu'il borde. En espace de vue : skip_vertex_transform.
	VERTEX = p + to_eye * min(0.03, 0.02 * length(p));
}

void fragment() {
	float light = mix(1.0, 0.62, allure_heure.z);
	if (kind.y > FACE - 0.5) {
		vec2 q = abs(UV - 0.5) * 2.0; // 0 au milieu, 1 au bord
		vec2 r = max(q - 0.55, 0.0) / 0.35;
		float d = length(r);
		ALBEDO = cream * light;
		ALPHA = 0.23 * smoothstep(1.0, 0.72, d) * mix(0.55, 1.0, smoothstep(0.1, 0.8, d));
	} else {
		float s = UV.y * (kind.x + 2.0 * width) - width; // le long de l'arête
		float across = length(vec2(UV.x * width, max(max(-s, s - kind.x), 0.0))) / width;
		float corner = min(s, kind.x - s);
		float core = smoothstep(0.58, 0.40, across);
		float halo = smoothstep(1.0, 0.45, across) * 0.55;
		float strength;
		if (kind.y < SOLID + 0.5) {
			strength = mix(0.34, 1.0, smoothstep(bracket + 0.05, bracket - 0.05, corner));
		} else {
			float n = max(round(kind.x / 0.17), 1.0);
			strength = 0.75 * smoothstep(0.34, 0.22, abs(fract(s / kind.x * n + 0.5) - 0.5));
		}
		ALBEDO = mix(ink, cream * light, core);
		ALPHA = max(core * 0.92, halo) * strength * PRESENCE;
	}
}
