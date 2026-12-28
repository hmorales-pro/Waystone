// Fleurs des prés : groupées par nappes d'une seule couleur ; le pays éveillé
// en porte bien plus. Voir prairie.gd.
shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#define PE_VERT 0.5
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/peint/motte.gdshaderinc"
uniform sampler2D carte : filter_linear, repeat_disable;
uniform float portee = 46.0;
uniform float grande = 0.0; // 1 : grandes fleurs, en bouquets (INSTANCE_CUSTOM.x : le bouquet ; 2 : plantée à la main)
varying vec3 monde;
varying vec3 couleur;
varying vec3 droit;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 r = VERTEX - o;
	vec4 k = textureLod(carte, (o.xz - peint_carte.xy) / peint_carte.z, 0.0);
	pe_motte(k);
	vec4 h = INSTANCE_CUSTOM;
	float e = pe_eveil(o);
	float n = textureLod(pinceau, o.xz * 0.017 + 0.23, 0.0).r;
	float sorte = textureLod(pinceau, o.xz * 0.0071 + 0.71, 0.0).g;
	float la = step(mix(0.58, 0.50, e) + h.x * 0.14, n) * step(0.6, k.g) * (1.0 - clamp(k.a, 0.0, 1.0));
	float plantee = step(1.5, h.x);
	if (grande > 0.5) {
		la = max(step(mix(0.50, 0.44, e) + h.x * 0.10, n) * step(0.5, k.g) * (1.0 - clamp(k.a, 0.0, 1.0)), plantee);
		sorte = plantee > 0.5 ? h.w : fract(sorte * 3.7 + h.x * 2.3);
	}
	float d = distance(o.xz, CAMERA_POSITION_WORLD.xz);
	float s = la * (1.0 - smoothstep(portee * 0.74, portee, d)) * mix(0.75, 1.25, h.y) * mix(1.0, 0.82, grande);
	float tige = mix(mix(0.13, 0.30, h.z), mix(0.52, 0.92, h.z), grande);
	vec3 p = vec3(o.x, mix(k.r + PE_MER, o.y, plantee) - 0.02, o.z); // plantée : à sa place, au ras du sol montré
	float y = r.y / max(length(MODEL_MATRIX[1].xyz), 0.001);
	float tete = step(0.25, UV.x);
	p.xz += r.xz * s;
	if (grande > 0.5) {
		p.y += y * tige * step(0.01, s);
	} else {
		p.y += (y > 0.9 ? tige + (y - 1.0) : y * tige) * step(0.01, s) * mix(0.8, 1.1, h.y);
	}
	p.xz += (al_vent(o) * 0.30 + allure_vent.xy * 0.06) * tige * min(y, 1.0);
	VERTEX = p;
	monde = p;
	vec3 petale = sorte < 0.50 ? vec3(0.93, 0.90, 0.84) : (sorte < 0.62 ? vec3(0.60, 0.50, 0.82) : vec3(0.92, 0.56, 0.58));
	if (grande > 0.5) {
		petale = sorte < 0.34 ? vec3(0.95, 0.90, 0.78) : (sorte < 0.62 ? vec3(0.92, 0.36, 0.30) : (sorte < 0.84 ? vec3(0.97, 0.62, 0.16) : vec3(0.50, 0.42, 0.84)));
		petale *= mix(0.72, 1.06, UV.y);
	}
	petale = pe_voile(petale, max(e, 0.4));
	couleur = UV.x > 0.75 ? petale * mix(0.86, 1.05, UV.y) : (tete > 0.5 ? mix(vec3(0.95, 0.66, 0.18), vec3(0.62, 0.30, 0.08), grande) : mix(vec3(0.20, 0.34, 0.10), vec3(0.19, 0.36, 0.11) + vec3(0.12, 0.14, 0.02) * UV.y, grande));
	droit = normalize(vec3(0.0, 1.0, 0.0) + NORMAL * 0.2);
}

void fragment() {
	ALBEDO = couleur;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(droit, 0.0)).xyz);
	pe_touche = 0.1;
	pe_feuille = vec4(couleur * 0.35, 0.0);
	IRRADIANCE = vec4(peint_ombre.rgb, 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
