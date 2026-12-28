// Repère de visée (TargetMarker) : un trait de craie bordé d'un peu d'encre, pour se
// lire sur la neige comme sur la roche. Fin de près comme de loin : son épaisseur à
// l'écran a un minimum et un maximum. Chaque trait est un ruban de quatre sommets :
// NORMAL le suit, UV = (côté, bout), UV2 = (longueur, sorte). Sorte WASH : une surface
// peinte, UV.x de 0 au bord à 1 au milieu.
// PRESENCE : l'opacité du tout, donnée par chaque passe.

global uniform vec4 allure_heure; // z : la nuit

uniform vec3 cream : source_color = vec3(1.0, 0.96, 0.89);
uniform vec3 ochre : source_color = vec3(0.86, 0.56, 0.16);
uniform vec3 ink : source_color = vec3(0.13, 0.09, 0.06);
uniform float half_width = 0.012; // blocs, encre comprise
uniform float min_pixels = 1.5; // demi-épaisseur, à l'écran
uniform float max_pixels = 2.6;

const float SOLID = 0.0; // se prend
const float DOTTED = 1.0; // ne se prend pas, ou case d'à côté
const float WASH = 2.0; // là où l'on pose

varying flat float width;
varying flat vec2 kind; // longueur, sorte
varying vec3 at;
#ifdef BEHIND
varying flat float turned; // 1 : sa face tourne le dos à l'œil (TargetMarker.build : sides)
#endif

void vertex() {
	kind = UV2;
	at = VERTEX; // du bloc, pas du monde : le grain ne coule pas sur un radeau qui avance
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_eye = normalize(-p);
#ifdef BEHIND
	turned = COLOR.a * step(dot(mat3(MODELVIEW_MATRIX) * (COLOR.rgb * 2.0 - 1.0), to_eye), 0.02);
#endif
	width = half_width;
	if (kind.y < WASH - 0.5) {
		float pixel = 2.0 * max(-p.z, 0.05) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		width = clamp(half_width, min_pixels * pixel, max_pixels * pixel);
		vec3 along = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
		vec3 across = cross(along, to_eye);
		p += across / max(length(across), 0.05) * UV.x * width + along * (UV.y * 2.0 - 1.0) * width * 0.6;
	}
	// Un peu devant ce qu'il borde. En espace de vue : skip_vertex_transform.
	VERTEX = p + to_eye * min(0.03, 0.02 * length(p));
}

void fragment() {
#ifdef BEHIND
	if (turned > 0.5) {
		discard;
	}
#endif
	float light = mix(1.0, 0.62, allure_heure.z);
	// Le grain de la craie et du lavis.
	float grain = fract(sin(dot(floor(at * 38.0), vec3(12.99, 78.23, 37.72))) * 43758.5);
	if (kind.y > WASH - 0.5) {
		ALBEDO = ochre * light;
		ALPHA = mix(0.50, 0.20, smoothstep(0.0, 0.55, UV.x)) * (0.92 + 0.08 * grain) * PRESENCE;
	} else {
		float s = UV.y * kind.x;
		float across = abs(UV.x);
		float core = smoothstep(0.66, 0.42, across);
		float halo = smoothstep(1.0, 0.55, across) * 0.62;
		float strength = 0.86 + 0.14 * grain;
		if (kind.y > SOLID + 0.5) {
			float n = max(round(kind.x / 0.15), 1.0);
			strength *= n > 1.5 ? smoothstep(0.36, 0.24, abs(fract(s / kind.x * n + 0.5) - 0.5)) : step(0.5, UV.y);
		}
		ALBEDO = mix(ink, cream * light, core);
		ALPHA = max(core * 0.94, halo) * strength * PRESENCE;
	}
}
