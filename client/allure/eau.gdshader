// Eau douce, sans facettes : couleur selon la profondeur, houle lente, liseré
// d'écume qui respire au bord, éclats sous l'astre. Offerte aux allures (celle
// de base garde l'eau d'origine) : tous les réglages sont des paramètres.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://client/allure/commun.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec4 bord : source_color = vec4(0.45, 0.80, 0.78, 0.45);
uniform vec4 fond : source_color = vec4(0.10, 0.38, 0.52, 0.95);
uniform vec3 ecume : source_color = vec3(0.98, 0.97, 0.93);
uniform vec3 nuit : source_color = vec3(0.30, 0.38, 0.55); // multiplie, la nuit
uniform float profondeur = 3.2;  // blocs d'eau traversés pour atteindre `fond`
uniform float ecume_large = 0.35;
uniform float houle = 0.10;      // pente des vagues
uniform float eclat = 0.6;       // paillettes sous l'astre

varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float vagues(vec2 p) {
	vec2 v = allure_vent_lieu.zw * 0.87;
	return texture(bruit, p * 0.035 + v * 0.010).r * 0.6 + texture(bruit, p.yx * 0.11 - v * 0.018).r * 0.3
		+ texture(bruit, p * 0.33 + v.yx * 0.03).r * 0.1;
}

void fragment() {
	vec4 derriere = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	float epais = max(VERTEX.z - derriere.z / derriere.w, 0.0);
	float loin = 1.0 - smoothstep(30.0, 140.0, -VERTEX.z); // vagues lissées au loin
	float h = vagues(monde.xz);
	const float PAS = 0.35;
	vec2 pente = vec2(vagues(monde.xz + vec2(PAS, 0.0)) - h, vagues(monde.xz + vec2(0.0, PAS)) - h) / PAS;
	vec3 n = normalize(vec3(-pente.x * houle * 14.0 * loin, 1.0, -pente.y * houle * 14.0 * loin));
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).xyz);

	vec4 c = mix(bord, fond, 1.0 - exp(-epais / profondeur));
	c.rgb *= mix(vec3(1.0), nuit, allure_heure.z) * (0.94 + 0.16 * h);
	float souffle = 0.6 + 0.4 * sin(TIME * 0.8 + h * 9.0);
	float e = 1.0 - smoothstep(ecume_large * 0.4 * souffle, ecume_large * souffle, epais + (h - 0.5) * 0.25);
	ALBEDO = mix(c.rgb, ecume * mix(1.0, 0.45, allure_heure.z), e * 0.85);
	ALPHA = mix(c.a, 0.9, e);
	ROUGHNESS = mix(0.22, 1.0, e);
	SPECULAR = 0.45;
	vec3 vue = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 refl = reflect(-vue, normalize(n + vec3(pente.x, 0.0, pente.y) * 1.5));
	EMISSION = vec3(1.0, 0.93, 0.80) * eclat * mix(1.0, 0.25, allure_heure.z)
		* smoothstep(0.985, 0.999, dot(refl, allure_soleil.xyz)) * (1.0 - e);
}
