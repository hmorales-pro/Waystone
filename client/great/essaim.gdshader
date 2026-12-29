// Les lucioles que le géant porte : la plupart au creux de ses mains, d'autres autour de
// lui, les dernières à la traîne dans son sillage. UV : coin (-1 à 1) ; UV2.x : hasard ;
// UV2.y : 0 au creux des mains à 1 à la traîne. Un seul dessin.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://client/allure/commun.gdshaderinc"
uniform vec4 sillage[12]; // xyz : où étaient ses mains, de maintenant à il y a longtemps
uniform float sortie = 0.0; // 0 : au creux des mains ; 1 : elles sortent et tournent autour de chacun
varying float eclat;

void vertex() {
	float a = UV2.x;
	float loin = UV2.y;
	float t = TIME;
	float k = loin * loin * 10.9;
	int i = int(k);
	vec3 c = mix(sillage[i].xyz, sillage[min(i + 1, 11)].xyz, fract(k));
	float large = mix(0.75, 3.6, smoothstep(0.35, 1.0, loin)) + sortie * (1.6 + 3.0 * loin);
	vec3 tour = vec3(sin(t * (0.55 + a * 0.4) + a * 97.0), sin(t * (0.8 + a * 0.3) + a * 61.0) * 0.6, cos(t * (0.47 + a * 0.5) + a * 83.0));
	c += tour * large * (0.35 + 0.65 * fract(a * 13.7));
	c.y -= smoothstep(0.5, 1.0, loin) * 1.6;
	eclat = (0.35 + 0.65 * smoothstep(-0.5, 0.6, sin(t * (0.9 + a * 0.8) + a * 50.0))) * mix(1.0, 0.75, loin);
	float taille = mix(0.40, 0.30, loin);
	taille = max(taille, distance(c, CAMERA_POSITION_WORLD) * 0.0045); // au loin, un point encore
	c += (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * taille;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(c, 1.0));
}

void fragment() {
	float d = length(UV);
	float grain = 1.0 - smoothstep(0.10, 0.26, d);
	float halo = pow(max(1.0 - d, 0.0), 2.5) * 0.40;
	ALBEDO = vec3(1.0, 0.80, 0.36) * (grain * 1.2 + halo) * eclat;
}
