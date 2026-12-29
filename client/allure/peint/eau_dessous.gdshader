// La mer vue du dessous : au-dessus de soi, une fenêtre ronde et claire où l'on voit le
// ciel, qui tremble ; autour, un miroir de la couleur de l'eau, où passent de longues
// touches de lumière. Prend la place d'eau.gdshader quand l'œil est dans l'eau (allure.gd).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, unshaded;
#include "res://client/allure/peint/peint.gdshaderinc"
varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 v = monde - CAMERA_POSITION_WORLD;
	float l = length(v);
	vec3 d = v / max(l, 0.001);
	float t = TIME;
	vec2 xz = monde.xz;
	float a = texture(pinceau, xz * 0.034 + vec2(t * 0.010, t * 0.006)).g;
	float b = texture(pinceau, xz * 0.027 - vec2(t * 0.008, -t * 0.009) + 0.4).g;
	float ondule = (a + b) - 1.0;
	float pres = 1.0 - smoothstep(14.0, 46.0, l);
	// La fenêtre : tout le ciel tient dans un rond au-dessus de la tête.
	float fenetre = smoothstep(0.60, 0.74, d.y + ondule * 0.16);
	float lisere = smoothstep(0.52, 0.66, d.y + ondule * 0.20) * (1.0 - fenetre);
	float filet = smoothstep(0.34, 0.60, min(a, b)) * mix(0.25, 1.0, pres);
	vec3 eau = pe_couleur_eau(max(PE_MER - CAMERA_POSITION_WORLD.y, 0.0) * 0.35 - 3.0);
	vec3 c = eau * (0.92 + 0.30 * ondule);
	c += (eau * 0.55 + vec3(0.05)) * filet * 0.55;
	c += (eau * 0.8 + vec3(0.10)) * lisere * 0.8;
	vec3 ciel = mix(peint_haut.rgb, peint_bas.rgb, 0.55) * mix(vec3(0.72, 1.02, 1.0), vec3(1.0), 0.3);
	float soleil = pow(max(dot(normalize(vec3(d.x, d.y * 1.15, d.z)), allure_soleil.xyz), 0.0), 26.0) * allure_soleil.w * (1.0 - allure_heure.z * 0.7);
	ciel += vec3(1.0, 0.93, 0.70) * (soleil * 0.9 + filet * 0.22 * (1.0 - allure_heure.z));
	ALBEDO = mix(c, ciel, fenetre) + vec3(1.0, 0.90, 0.66) * soleil * 0.25;
	// Plus bas que la mer, c'est la paroi d'une poche d'air ou d'un trou de la grève : on
	// voit au travers, avec un filet de lumière.
	float paroi = step(0.02, PE_MER - monde.y);
	ALBEDO = mix(ALBEDO, eau * 1.25 + vec3(0.06), paroi);
	ALPHA = mix(mix(1.0, 0.62, fenetre), 0.14 + 0.34 * filet, paroi);
	pe_touche = 0.0;
	pe_feuille = vec4(0.0);
	vec4 br = pe_dans_l_eau(monde, CAMERA_POSITION_WORLD);
	FOG = vec4(br.rgb, br.a * mix(1.0, 0.35, fenetre));
}
