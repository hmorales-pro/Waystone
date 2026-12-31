// L'eau peinte autour de la tortue-île : l'écume qui l'ourle, son sillage, et l'eau plus
// sombre contre elle, du côté de son ombre (la mer ne reçoit pas les ombres).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/great/frange.gdshaderinc"
uniform vec4 houle[4];
varying vec3 monde;

void vertex() {
	FR_POSER
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = monde.xz;
	float t = TIME;
	float a = texture(pinceau, xz * 0.013 + allure_vent_lieu.zw * 0.0045).r;
	float fin = texture(pinceau, xz * 0.085 - allure_vent_lieu.wz * 0.012 + a * 0.12).a;
	float touche = texture(pinceau, vec2(al_travers(xz) / 39.6, al_long(xz) / 9.0 - t * 0.020)).g;
	float haut = 0.0;
	for (int i = 0; i < 4; i++) {
		haut += sin(dot(xz, houle[i].xy) + houle[i].z) * houle[i].w;
	}
	float d = fr_bord(fr_l);
	float e = fr_ecume(fr_l, d, t, fin, touche, haut);
	// Son ombre : la même forme, poussée par le soleil, dans son repère.
	int b = int(fr_un + 0.5) * 3;
	vec3 s = (inverse(mat3(MODEL_MATRIX)) * vec3(allure_soleil.x, 0.0, allure_soleil.z)) / max(allure_soleil.y, 0.32) * 1.7;
	vec2 vers = vec2(dot(vec3(os[b].x, os[b + 1].x, os[b + 2].x), s), dot(vec3(os[b].z, os[b + 1].z, os[b + 2].z), s));
	float o = (1.0 - smoothstep(-0.5, 0.5, fr_bord(fr_l + vers) + (fin - 0.5) * 0.9)) * allure_soleil.w;
	o = max(o * 0.60, 0.55 * (1.0 - smoothstep(0.0, 1.4 * fr_taille, d + (touche - 0.5) * 0.6))) * step(-0.6, d);
	o = max(o, 0.62 * fr_quai(fr_l + vers * 0.4)) * smoothstep(0.0, 0.3, fr_sort);
	float jour = 1.0 - allure_heure.z;
	vec3 lum = peint_ombre.rgb * 0.95 + vec3(1.0, 0.93, 0.80) * 0.56 * jour;
	float al = max(e * 0.92, o * (1.0 - e));
	ALBEDO = vec3(0.0);
	EMISSION = mix(vec3(0.020, 0.115, 0.165), vec3(1.0, 0.96, 0.85) * 1.05, e) * lum;
	ALPHA = al;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = 0.0;
	pe_feuille = vec4(0.0);
	IRRADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
