// Filet de fumée peint : des volutes rondes qui montent, s'étirent et penchent
// avec le vent ; le bord mangé par le pinceau, ourlé du côté du soleil.
// Sommet : UV = coin du disque (-1 à 1), UV2.x = rang (0 à 1).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
uniform float hauteur = 3.8;
uniform float vitesse = 0.075;
varying float vie;
varying float rang;
varying vec2 vers;

void vertex() {
	vie = fract(TIME * vitesse + UV2.x);
	rang = UV2.x;
	vec3 base = MODEL_MATRIX[3].xyz;
	vec2 v = allure_vent.xy * allure_vent.z;
	vec3 c = base + vec3(0.0, vie * hauteur, 0.0);
	float lacet = sin(vie * 6.5 - TIME * 0.35) * 0.30 * vie;
	c.xz += v * vie * vie * hauteur * 1.1 + vec2(-v.y, v.x) * lacet;
	float r = mix(0.07, 0.50, vie);
	vec3 d = INV_VIEW_MATRIX[0].xyz;
	vec3 h = INV_VIEW_MATRIX[1].xyz;
	vec3 p = c + (d * UV.x + h * UV.y * 1.35) * r;
	vers = vec2(dot(allure_soleil.xyz, d), dot(allure_soleil.xyz, h));
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
}

void fragment() {
	float n = texture(pinceau, UV * 0.16 + vec2(rang * 3.7, rang * 1.9 - TIME * 0.02)).r;
	float l = length(UV) + (n - 0.5) * 0.9;
	float d = 1.0 - smoothstep(0.35, 0.92, l);
	float clair = smoothstep(-0.4, 0.9, dot(UV, normalize(vers + 0.001)));
	vec3 ombre = peint_ombre.rgb * 1.05;
	vec3 jour = mix(peint_halo.rgb, vec3(1.0), 0.35);
	ALBEDO = mix(ombre, mix(jour, ombre * 1.35, allure_heure.z), clair * 0.8);
	// Près des flammes, le feu la teinte.
	ALBEDO = mix(vec3(1.0, 0.62, 0.34), ALBEDO, smoothstep(0.0, 0.28, vie));
	ALPHA = d * 0.34 * smoothstep(0.0, 0.10, vie) * (1.0 - smoothstep(0.40, 1.0, vie));
}
