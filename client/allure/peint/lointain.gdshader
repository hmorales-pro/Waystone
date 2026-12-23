// Terres lointaines : le vrai relief du monde, à grands pas, au-delà du terrain
// dessiné. COLOR : matière ; a : part de forêt.
shader_type spatial;
render_mode specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
uniform float portee = 150.0;
varying vec3 monde;
varying vec3 normale;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale = NORMAL;
}

void fragment() {
	float d = distance(monde.xz, allure_joueur.xz);
	float t = texture(pinceau, monde.xz * 0.012 + monde.y * 0.006).g - 0.5;
	if (d < portee + t * 6.0) {
		discard;
	}
	vec3 n = normalize(normale);
	vec4 r = texture(pinceau, vec2(monde.x + monde.z * 0.6, monde.y * 1.2 + monde.z * 0.3) * 0.0062);
	float ang = r.b * 47.0;
	float raide = smoothstep(0.12, 0.35, 1.0 - n.y);
	n = normalize(n + vec3(cos(ang), sin(ang * 1.7) * 0.4, sin(ang)) * 0.40 * raide);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 c = COLOR.rgb * (1.0 + t * 0.35 + (r.b - 0.5) * 0.30 * raide);
	ALBEDO = pe_voile(c, pe_eveil(monde));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = t * 0.3;
	pe_feuille = vec4(vec3(0.0), 0.05);
	IRRADIANCE = vec4(pe_ombre(n), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
