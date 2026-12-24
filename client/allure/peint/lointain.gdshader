// Terres lointaines : le vrai relief du monde, à grands pas, au-delà du terrain
// dessiné. COLOR : matière ; a : part de ravine, comblée là où ces terres
// rejoignent le terrain dessiné (pas de marche entre les deux).
shader_type spatial;
render_mode specular_disabled, cull_disabled; // un triangle retourné par une ravine : pas de trou
#include "res://client/allure/peint/peint.gdshaderinc"
uniform float portee = 150.0;
uniform float ravines = 18.0; // blocs (lointain.gd)
varying vec3 monde;
varying vec3 normale;

void vertex() {
	float loin = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz, allure_joueur.xz);
	VERTEX.y += COLOR.a * ravines * (1.0 - smoothstep(portee + 6.0, portee + 80.0, loin));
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
	float ang = r.b * TAU;
	float raide = smoothstep(0.12, 0.35, 1.0 - n.y);
	n = normalize(n + vec3(cos(ang), sin(ang * 1.7) * 0.4, sin(ang)) * 0.40 * raide);
	float ombre;
	vec3 ng = normalize(normale);
	n = normalize(n + pe_plis(monde, ng, (r.r - 0.5) * 0.12, ombre) * raide * 0.8);
	ombre *= raide;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Coulées de la roche : de larges touches qui descendent la pente.
	float coulee = texture(pinceau, vec2((monde.x - monde.z * 0.7) * 0.0085, monde.y * 0.0030)).g - 0.5;
	vec3 base = COLOR.rgb;
	// La neige descend en langues inégales, jamais jusqu'à une ligne.
	float neige = clamp((COLOR.b - 0.345) / 0.55, 0.0, 1.0);
	if (neige > 0.02) {
		float k = smoothstep(0.38, 0.62, neige + t * 0.55 + coulee * 0.75 + (r.r - 0.5) * 0.30 - raide * 0.12);
		base = mix(vec3(0.46, 0.405, 0.345), vec3(0.86, 0.88, 0.94), k);
	}
	vec3 c = base * (1.0 - 0.30 * COLOR.a) * (1.0 + t * 0.35 + ((r.b - 0.5) * 0.30 + coulee * 0.75) * raide);
	c = mix(c, c * vec3(1.16, 1.00, 0.84), raide * smoothstep(0.45, 0.62, r.r));
	c *= mix(vec3(1.0), vec3(0.66, 0.56, 0.62), ombre);
	ALBEDO = pe_voile(c, pe_eveil(monde));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = t * 0.3;
	pe_feuille = vec4(vec3(0.0), 0.05);
	IRRADIANCE = vec4(pe_ombre(n), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
