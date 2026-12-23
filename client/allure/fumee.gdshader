// Filet de fumée : des disques doux qui montent, s'étalent et suivent le vent.
// Tout est calculé ici (aucune particule à simuler). Sommet : UV = coin du
// disque (-1 à 1), UV2.x = rang (0 à 1).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://client/allure/commun.gdshaderinc"
uniform vec4 teinte : source_color = vec4(0.93, 0.92, 0.93, 0.30);
uniform vec4 teinte_nuit : source_color = vec4(0.42, 0.44, 0.55, 0.22);
uniform float hauteur = 4.5;
uniform float vitesse = 0.13;
varying float vie;

void vertex() {
	vie = fract(TIME * vitesse + UV2.x);
	vec3 base = MODEL_MATRIX[3].xyz;
	vec2 v = allure_vent.xy * allure_vent.z;
	float a = UV2.x * 40.0;
	vec3 c = base + vec3(0.0, vie * hauteur, 0.0);
	c.xz += v * vie * vie * hauteur * 0.9 + vec2(sin(a + vie * 5.0), cos(a * 1.3 + vie * 4.0)) * 0.18 * vie * hauteur * 0.3;
	float r = mix(0.10, 0.62, sqrt(vie));
	vec3 p = c + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * r;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
}

void fragment() {
	float d = 1.0 - smoothstep(0.15, 1.0, length(UV));
	vec4 t = mix(teinte, teinte_nuit, allure_heure.z);
	ALBEDO = t.rgb;
	ALPHA = t.a * d * smoothstep(0.0, 0.12, vie) * (1.0 - smoothstep(0.45, 1.0, vie));
}
