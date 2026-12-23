// Mer peinte : eau claire et turquoise sur le sable, bleu profond au large ;
// larges coups de brosse couchés dans le sens des vagues, deux tons proches ; le
// ciel ne s'y mire qu'en rasant ; quelques lignes d'écume calmes, parallèles au
// rivage, et une écume ronde qui avance et se retire ; chemin de lumière.
// La profondeur vient de la carte des hauteurs (aucun tampon de profondeur lu).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"

uniform sampler2D carte : filter_linear, repeat_disable;
uniform sampler2D carte_large : filter_linear, repeat_disable; // le monde entier (carte.gd)
uniform float monde_cote = 2048.0;
uniform vec3 bord : source_color = vec3(0.67, 0.925, 0.835);
uniform vec3 milieu : source_color = vec3(0.32, 0.775, 0.755);
uniform vec3 fond : source_color = vec3(0.145, 0.525, 0.675);
uniform vec3 ecume : source_color = vec3(1.0, 0.98, 0.93);

varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Coups de brosse : longs en travers du vent, courts dans son sens.
float brosse(vec2 p, float pas, float t) {
	return texture(pinceau, vec2(p.x / (pas * 4.4), p.y / pas + t)).g;
}

void fragment() {
	vec2 xz = monde.xz;
	float t = TIME;
	float dist = distance(monde, CAMERA_POSITION_WORLD);
	vec2 uv = (xz - peint_carte.xy) / peint_carte.z;
	// La carte fine autour du joueur se fond dans celle du monde entier.
	vec2 au_bord = min(uv, 1.0 - uv);
	float dans = smoothstep(0.01, 0.13, min(au_bord.x, au_bord.y)) * peint_carte.w;
	vec4 lu = texture(carte, clamp(uv, 0.002, 0.998));
	vec2 uvl = xz / monde_cote;
	vec4 gl = textureLod(carte_large, uvl, 0.0);
	float hors = step(0.0, uvl.x) * step(uvl.x, 1.0) * step(0.0, uvl.y) * step(uvl.y, 1.0);
	float sol = mix(mix(-9.0, gl.r, hors), lu.r, dans);
	float rivage = mix(mix(60.0, gl.g, hors), max(-lu.a, 0.0), dans);
	float prof = max(-sol, 0.0);
	// Profondeur peinte : elle ne descend jamais plus vite que la distance au
	// rivage, pour qu'une plage raide garde sa large nappe turquoise.
	float peinte = min(prof, rivage * 0.21);
	peinte = mix(rivage * 0.21, peinte, dans);

	vec2 v = allure_vent.xy;
	vec2 p = vec2(dot(xz, vec2(-v.y, v.x)), dot(xz, v));
	float a = texture(pinceau, xz * 0.013 + v * t * 0.0052).r;
	p.y += (a - 0.5) * 9.0;
	float large_ = textureLod(pinceau, xz * 0.013 + v * t * 0.0052, 4.0).r; // la même, sans ses détails
	// Trois tailles de touches, choisies par la distance : jamais de fourmillement.
	float b1 = brosse(p, 9.0, -t * 0.020);
	float b2 = brosse(p + 31.0, 26.0, -t * 0.009);
	float b3 = brosse(p + 77.0, 90.0, -t * 0.004);
	float w1 = 1.0 - smoothstep(26.0, 80.0, dist);
	float w3 = smoothstep(70.0, 260.0, dist);
	float touche = mix(mix(b2, b1 * 0.55 + b2 * 0.45, w1), b3, w3);
	float fin = texture(pinceau, xz * 0.085 - v.yx * t * 0.014 + a * 0.12).a;

	vec3 vue = normalize(CAMERA_POSITION_WORLD - monde);
	float creux = peinte + (a - 0.5) * 1.6;
	vec3 c = mix(bord, milieu, smoothstep(0.35, 2.6, creux));
	c = mix(c, fond, smoothstep(2.6, 8.2, creux + (b2 - 0.5) * 1.2));
	// Deux passages de brosse, à peine distants.
	float ton = smoothstep(0.43, 0.57, touche);
	c *= mix(vec3(0.89, 0.94, 0.98), vec3(1.08, 1.07, 1.04), ton);
	// Dos des vagues : quelques longues touches claires, fondues, de près.
	float crete = smoothstep(0.54, 0.74, b1 * 0.86 + b2 * 0.14) * w1;
	c = mix(c, mix(milieu, bord, 0.45), crete * 0.20);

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
	float eclats = smoothstep(0.50, 0.66, mix(b1, touche, smoothstep(30.0, 90.0, dist)));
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
	}
	// Lignes d'écume calmes : deux traits de pinceau qui suivent le rivage,
	// longs, à peine courbés, le second plus pâle.
	float d = peinte + (large_ - 0.5) * 1.5 + sin(t * 0.32 + large_ * 7.0) * 0.16;
	vec2 dd = vec2(dFdx(d), dFdy(d));
	vec2 mx = dFdx(xz);
	vec2 my = dFdy(xz);
	if (peinte < 3.6) {
		// Là où cette distance ne varie presque plus (entre deux rives), le trait
		// s'étalerait en plaque : il s'y efface.
		float det = mx.x * my.y - mx.y * my.x;
		float raide = abs(det) < 1e-9 ? 0.21 : length(vec2(my.y * dd.x - mx.y * dd.y, mx.x * dd.y - my.x * dd.x) / det);
		float net = smoothstep(0.09, 0.16, raide);
		float w = max(abs(dd.x) + abs(dd.y), 0.004);
		// Au loin, une seule ligne : la mer reste calme.
		float loin = smoothstep(45.0, 170.0, dist);
		float trait = 0.0;
		for (int i = 0; i < 2; i++) {
			float ou = i == 0 ? 0.80 : 2.0;
			// Largeur en blocs : le même trait fin, que la rive soit raide ou plate.
			float large = (i == 0 ? 0.16 : 0.12) * max(raide, 0.05);
			float k = 1.0 - smoothstep(large, large * 2.4 + w * 1.4, abs(d - ou));
			float la = smoothstep(0.30, 0.46, b2 + float(i - 1) * 0.02) * net * (1.0 - loin * (i == 0 ? 0.25 : 0.75)) * mix(0.45, 1.0, smoothstep(0.36, 0.60, fin));
			k *= la * (i == 0 ? 0.85 : 0.60);
			// Au-dessous du trait, l'eau est un peu plus claire : une nappe qui avance.
			c += (bord - milieu) * lum * 0.16 * la * smoothstep(ou - 0.9, ou, d) * (1.0 - smoothstep(ou, ou + w + 0.03, d));
			trait = max(trait, k);
		}
		e = max(e, trait * smoothstep(0.25, 0.7, prof));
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
