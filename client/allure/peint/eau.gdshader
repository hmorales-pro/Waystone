// Mer peinte : turquoise au bord, bleu profond au large, bandes de houle
// larges, écume ronde qui avance et se retire, chemin de lumière vers l'astre.
// La profondeur vient de la carte des hauteurs (aucun tampon de profondeur lu).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"

uniform sampler2D carte : filter_linear, repeat_disable;
uniform vec3 bord : source_color = vec3(0.56, 0.86, 0.80);
uniform vec3 milieu : source_color = vec3(0.24, 0.68, 0.71);
uniform vec3 fond : source_color = vec3(0.13, 0.44, 0.62);
uniform vec3 ecume : source_color = vec3(1.0, 0.98, 0.93);

varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = monde.xz;
	float t = TIME;
	float dist = distance(monde, CAMERA_POSITION_WORLD);
	vec2 uv = (xz - peint_carte.xy) / peint_carte.z;
	float dans = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0) * peint_carte.w;
	float sol = texture(carte, clamp(uv, 0.002, 0.998)).r;
	float prof = mix(9.0, max(-sol, 0.0), dans);

	// Houle : deux nappes de taches qui glissent l'une sur l'autre.
	vec2 v = allure_vent.xy;
	float a = texture(pinceau, xz * 0.013 + v * t * 0.0052).r;
	float b = texture(pinceau, vec2(dot(xz, v) * 0.050, dot(xz, vec2(-v.y, v.x)) * 0.017) - vec2(t * 0.013, a * 0.10)).g;
	float fin = texture(pinceau, xz * 0.085 - v.yx * t * 0.014 + a * 0.12).a;
	float pres = 1.0 - smoothstep(24.0, 130.0, dist);
	vec2 q = vec2(texture(pinceau, xz * 0.030 + v * t * 0.010 + 0.3).r, texture(pinceau, xz.yx * 0.030 - v * t * 0.010 + 0.6).r) - 0.5;
	vec3 n = normalize(vec3(q.x * 0.55 + (fin - 0.5) * 0.10, 1.0, q.y * 0.55) * vec3(mix(0.35, 1.0, pres), 1.0, mix(0.35, 1.0, pres)));
	vec3 vue = normalize(CAMERA_POSITION_WORLD - monde);

	vec3 c = mix(bord, milieu, smoothstep(0.10, 1.5, prof + (a - 0.5) * 0.5));
	c = mix(c, fond, smoothstep(1.2, 6.5, prof + (a - 0.5) * 2.0));
	// Deux tons francs mais tendres, comme deux passages de brosse.
	float ton = smoothstep(0.42, 0.60, b * 0.75 + a * 0.45 + (fin - 0.5) * 0.12);
	c *= mix(0.90, 1.10, ton);

	float jour = 1.0 - allure_heure.z;
	vec3 lum = peint_ombre.rgb * 0.85 + vec3(1.0, 0.93, 0.80) * 0.52 * jour * clamp(allure_soleil.w, 0.0, 1.0);
	c *= lum;
	// Ciel dans l'eau, plus fort en rasant.
	float f = pow(1.0 - clamp(dot(n, vue), 0.0, 1.0), 4.0);
	vec3 r = reflect(-vue, n);
	vec3 ciel = mix(peint_bas.rgb, peint_haut.rgb, 1.0 - pow(1.0 - clamp(r.y, 0.0, 1.0), 3.0));
	float vers = max(dot(normalize(vec3(r.x, 0.02, r.z)), normalize(vec3(allure_soleil.x, 0.02, allure_soleil.z))), 0.0);
	ciel = mix(ciel, peint_halo.rgb, pow(vers, 5.0) * 0.8 * peint_halo.a);
	c = mix(c, ciel, clamp(0.06 + f * 0.74, 0.0, 0.80));

	// Chemin de lumière : larges touches, rares au loin.
	float spec = pow(max(dot(r, allure_soleil.xyz), 0.0), 60.0);
	float touche = smoothstep(0.60, 0.72, fin * 0.6 + b * 0.5);
	vec3 or_ = mix(vec3(1.0, 0.86, 0.60), vec3(0.62, 0.72, 0.86), allure_heure.z);
	vec3 eclat = or_ * (spec * 0.9 + pow(vers, 14.0) * 0.16 * f * 4.0) * touche * mix(0.55, 1.0, jour);
	// Petites touches claires sur les crêtes.
	eclat += lum * vec3(0.9, 1.0, 1.0) * smoothstep(0.80, 0.90, b * 0.7 + fin * 0.5) * 0.22 * pres;

	// Écume : vagues molles qui montent sur le sable, un voile puis un liseré.
	float e = 0.0;
	if (dans > 0.5 && prof < 2.6) {
		float bruit = (a - 0.5) * 1.6 + (fin - 0.5) * 0.35;
		float souffle = 0.5 + 0.5 * sin(t * 0.55 + a * 9.0 + dot(xz, vec2(0.05, 0.08)));
		float rive = prof + sol * step(0.0, sol) * -1.0;
		float ligne = 0.10 + souffle * 0.20;
		e = 1.0 - smoothstep(ligne, ligne + 0.05, rive + (fin - 0.5) * 0.16);
		// Rouleaux lents, parallèles au rivage, troués.
		float ph = prof * 1.55 + t * 0.16 + bruit * 0.55;
		float rl = abs(fract(ph) - 0.5) * 2.0;
		float creme = smoothstep(0.86, 0.95, rl + (fin - 0.5) * 0.28) * smoothstep(2.4, 0.5, prof) * smoothstep(0.32, 0.52, a + (b - 0.5) * 0.5);
		e = max(e, creme * 0.85);
	}
	vec3 blanc = ecume * lum * 1.05;
	float voile = 1.0 - exp(-prof * 1.35);
	float al = mix(0.34, 0.97, voile);
	al = mix(al, 0.98, f);
	ALBEDO = vec3(0.0);
	EMISSION = mix(c + eclat, blanc, clamp(e, 0.0, 1.0) * 0.92);
	ALPHA = mix(al, 0.96, e);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = 0.0;
	pe_feuille = vec4(0.0);
	IRRADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
