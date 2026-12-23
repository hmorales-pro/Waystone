// Mer peinte : turquoise au bord, bleu profond au large ; larges coups de
// brosse couchés dans le sens des vagues, deux tons proches ; le ciel ne s'y
// mire qu'en rasant ; écume ronde qui avance et se retire ; chemin de lumière.
// La profondeur vient de la carte des hauteurs (aucun tampon de profondeur lu).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"

uniform sampler2D carte : filter_linear, repeat_disable;
uniform vec3 bord : source_color = vec3(0.62, 0.90, 0.82);
uniform vec3 milieu : source_color = vec3(0.27, 0.73, 0.73);
uniform vec3 fond : source_color = vec3(0.13, 0.50, 0.66);
uniform vec3 ecume : source_color = vec3(1.0, 0.98, 0.93);

varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Coups de brosse : longs en travers du vent, courts dans son sens.
float brosse(vec2 p, float pas, float t) {
	return texture(pinceau, vec2(p.x / (pas * 3.6), p.y / pas + t)).g;
}

void fragment() {
	vec2 xz = monde.xz;
	float t = TIME;
	float dist = distance(monde, CAMERA_POSITION_WORLD);
	vec2 uv = (xz - peint_carte.xy) / peint_carte.z;
	float dans = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0) * peint_carte.w;
	float sol = texture(carte, clamp(uv, 0.002, 0.998)).r;
	float prof = mix(9.0, max(-sol, 0.0), dans);

	vec2 v = allure_vent.xy;
	vec2 p = vec2(dot(xz, vec2(-v.y, v.x)), dot(xz, v));
	float a = texture(pinceau, xz * 0.013 + v * t * 0.0052).r;
	p.y += (a - 0.5) * 9.0;
	// Trois tailles de touches, choisies par la distance : jamais de fourmillement.
	float b1 = brosse(p, 9.0, -t * 0.020);
	float b2 = brosse(p + 31.0, 26.0, -t * 0.009);
	float b3 = brosse(p + 77.0, 90.0, -t * 0.004);
	float w1 = 1.0 - smoothstep(26.0, 80.0, dist);
	float w3 = smoothstep(70.0, 260.0, dist);
	float touche = mix(mix(b2, b1 * 0.55 + b2 * 0.45, w1), b3, w3);
	float fin = texture(pinceau, xz * 0.085 - v.yx * t * 0.014 + a * 0.12).a;

	vec3 vue = normalize(CAMERA_POSITION_WORLD - monde);
	vec3 c = mix(bord, milieu, smoothstep(0.10, 1.6, prof + (a - 0.5) * 0.5));
	c = mix(c, fond, smoothstep(1.4, 7.0, prof + (a - 0.5) * 2.5));
	// Deux passages de brosse, à peine distants.
	float ton = smoothstep(0.43, 0.57, touche);
	c *= mix(vec3(0.86, 0.92, 0.97), vec3(1.10, 1.08, 1.04), ton);
	// Dos des vagues : quelques longues touches claires, de près.
	float crete = smoothstep(0.60, 0.67, b1 * 0.7 + fin * 0.3) * w1;
	c = mix(c, bord, crete * 0.34);

	float jour = 1.0 - allure_heure.z;
	vec3 lum = peint_ombre.rgb * 0.95 + vec3(1.0, 0.93, 0.80) * 0.56 * jour * clamp(allure_soleil.w, 0.0, 1.0);
	c *= lum;
	// Le ciel, seulement en rasant, en nappe lisse.
	float f = pow(1.0 - clamp(vue.y, 0.0, 1.0), 5.0);
	vec3 r = reflect(-vue, normalize(vec3((b2 - 0.5) * 0.10, 1.0, (a - 0.5) * 0.10)));
	vec3 ciel = mix(peint_bas.rgb, peint_haut.rgb, 0.42);
	float vers = max(dot(normalize(vec3(r.x, 0.02, r.z)), normalize(vec3(allure_soleil.x, 0.02, allure_soleil.z))), 0.0);
	ciel = mix(ciel, peint_halo.rgb, pow(vers, 5.0) * 0.8 * peint_halo.a);
	c = mix(c, ciel, clamp(f * mix(0.40, 0.64, ton), 0.0, 0.64));

	// Chemin de lumière : larges touches, rares au loin.
	float spec = pow(max(dot(r, allure_soleil.xyz), 0.0), 60.0);
	float eclats = smoothstep(0.55, 0.64, mix(b1 * 0.6 + fin * 0.4, touche, smoothstep(30.0, 90.0, dist)));
	vec3 or_ = mix(vec3(1.0, 0.86, 0.60), vec3(0.62, 0.72, 0.86), allure_heure.z);
	vec3 eclat = or_ * (spec * 0.9 + pow(vers, 14.0) * 0.18 * f * 4.0) * eclats * mix(0.55, 1.0, jour);

	// Écume : vagues molles qui montent sur le sable, un voile puis un liseré.
	float e = 0.0;
	if (dans > 0.5 && prof < 2.6) {
		float bruit = (a - 0.5) * 1.6 + (fin - 0.5) * 0.35;
		float souffle = 0.5 + 0.5 * sin(t * 0.55 + a * 9.0 + dot(xz, vec2(0.05, 0.08)));
		float rive = prof - sol * step(0.0, sol);
		float ligne = 0.10 + souffle * 0.20;
		e = 1.0 - smoothstep(ligne, ligne + 0.05, rive + (fin - 0.5) * 0.16);
		// Rouleaux lents, parallèles au rivage, troués.
		float ph = prof * 1.55 + t * 0.16 + bruit * 0.55;
		float rl = abs(fract(ph) - 0.5) * 2.0;
		float creme = smoothstep(0.86, 0.95, rl + (fin - 0.5) * 0.28) * smoothstep(2.4, 0.5, prof) * smoothstep(0.32, 0.52, a + (b1 - 0.5) * 0.5);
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
