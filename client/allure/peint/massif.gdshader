// Coraux, éponges, étoiles de mer et galets ronds, en bouquets (fonds.gd). COLOR.a :
// ce qui est souple (les éventails). INSTANCE_CUSTOM : rang, trois hasards.
shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#define PE_OMBRE_TENDRE 0.35
#include "res://client/allure/peint/peint.gdshaderinc"
uniform sampler2D carte : filter_linear, repeat_disable;
#include "res://client/allure/peint/carte.gdshaderinc"
uniform vec2 portee = vec2(26.0, 36.0);
uniform float partout = 0.0; // 1 : aussi en eau douce (les galets)
uniform float flotte = 0.0; // 1 : nénuphars, posés sur l'eau douce
uniform float berce = 0.0; // la part de la houle qu'ils prennent (WS.SWIMMER_BOB)
uniform vec4 houle[4]; // les vagues du moment (Swell.waves) : kx, kz, phase, hauteur
varying vec3 monde;
varying float haut;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 r = VERTEX - o;
	vec2 uv = (o.xz - peint_carte.xy) / peint_carte.z;
	vec4 k = ca_net(carte, uv, textureLod(carte, uv, 0.0));
	float d = distance(o.xz, CAMERA_POSITION_WORLD.xz);
	float dense = ca_massif(k) * (partout > 0.5 ? 1.0 : 1.0 - ca_douce(k));
	float s = step(INSTANCE_CUSTOM.x * 0.80 + 0.14, dense) * step(1.6 - partout, -k.r)
		* (1.0 - smoothstep(portee.x, portee.y, d)) * peint_carte.w;
	if (flotte > 0.5) {
		s = step(INSTANCE_CUSTOM.x * 0.42 + 0.05, ca_herbier(k)) * ca_douce(k) * step(0.45, -k.r) * (1.0 - smoothstep(3.5, 5.0, -k.r)) * (1.0 - smoothstep(portee.x, portee.y, d)) * peint_carte.w;
	}
	// Chaque point suit la pente : rien ne flotte au-dessus du sable.
	vec4 k1 = textureLod(carte, uv + r.xz * s / peint_carte.z, 0.0);
	vec3 p = vec3(o.x, k1.r + PE_MER - 0.06, o.z) + r * s;
	float t = TIME;
	p.xz += vec2(sin(t * 0.80 - dot(o.xz, vec2(0.23, 0.17))), 0.55 * sin(t * 0.61 + o.x)) * COLOR.a * r.y * 0.14 * s;
	if (flotte > 0.5) { // sur l'eau : jamais dans la berge, et l'onde les berce
		s *= step(k1.r, -0.12);
		float monte = 0.0;
		for (int i = 0; i < 4; i++) {
			monte += sin(dot(o.xz, houle[i].xy) + houle[i].z) * houle[i].w;
		}
		// La nappe est plate : dans un creux, ils restent dessus.
		p = vec3(o.x + r.x * s + 0.05 * sin(t * 0.5 + o.z), PE_MER + (0.022 + max(monte * berce, 0.0) + 0.010 * sin(t * 0.9 + o.x * 2.0) + r.y) * s - (1.0 - s) * 0.4, o.z + r.z * s + 0.05 * cos(t * 0.43 + o.x));
	}
	VERTEX = p;
	monde = p;
	haut = clamp(r.y, 0.0, 1.0);
}

void fragment() {
	float t = texture(pinceau, monde.xz * 0.33 + monde.y * 0.29).g - 0.5;
	vec3 c = COLOR.rgb * (1.0 + t * 0.40) * mix(0.72, 1.12, smoothstep(0.0, 0.55, haut));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = t * 0.35;
	pe_feuille = vec4(c * 0.5 * COLOR.a, 0.25);
	IRRADIANCE = vec4(pe_ambiance(n, c), 1.0);
	float prof = PE_MER - monde.y;
	EMISSION = (1.0 - flotte) * c * vec3(1.0, 0.97, 0.80) * pe_danse(monde.xz + vec2(monde.y * 0.4, 0.0)) * 0.34 * exp(-prof * 0.085) * (1.0 - allure_heure.z * 0.8) * max(n.y, 0.0);
	FOG = pe_brume_mer(monde, CAMERA_POSITION_WORLD);
}
