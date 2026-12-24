// Arbres entiers de l'allure de base (client/allure/arbres.gd).
// COLOR : couleur, a = 1 feuillage, 0 bois. UV : x souplesse au vent, y hauteur
// dans la couronne (0 bas, 1 haut). INSTANCE_CUSTOM : teinte (rgb), clarté (a).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, world_vertex_coords;
#include "res://client/allure/commun.gdshaderinc"
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec4 effaces[4]; // couronnes devant l'œil (ForetView) : leur cœur, la part effacée
varying vec3 monde;
varying vec4 teinte;

void vertex() {
	vec3 pied = MODEL_MATRIX[3].xyz;
	VERTEX = pied + (VERTEX - pied) * al_pousse(pied);
	VERTEX.xz += al_vent(VERTEX) * UV.x * 0.16;
	// Une couronne effacée se referme sur son cœur ; son ombre reste.
	if (COLOR.a > 0.45 && !IN_SHADOW_PASS) {
		for (int i = 0; i < 4; i++) {
			if (effaces[i].w > 0.0 && distance(pied.xz, effaces[i].xz) < 0.2) {
				VERTEX = mix(VERTEX, effaces[i].xyz, smoothstep(0.0, 1.0, effaces[i].w));
			}
		}
	}
	monde = VERTEX;
	teinte = INSTANCE_CUSTOM;
}

void fragment() {
	float f = COLOR.a;
	vec3 c = COLOR.rgb * mix(vec3(1.0), teinte.rgb, f) * teinte.a;
	float grain = texture(bruit, monde.xz * 0.35 + vec2(monde.y * 0.31, monde.y * 0.17)).r - 0.5;
	c *= 1.0 + grain * mix(0.25, 0.45, f);
	c *= mix(1.0, mix(0.62, 1.12, UV.y), f);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	BACKLIGHT = c * f * 0.45;
	// Le jour filtre dans la couronne : son dessous reste vert, jamais noir.
	float dessous = 0.5 - 0.5 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = COLOR.rgb * teinte.rgb * f * dessous * allure_heure.y * 0.16;
}
