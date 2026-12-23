// Roches du filon et pierre levée. COLOR.a : 1 or, 0 roche. L'or : bord cuivre
// sombre, corps d'ambre, crête claire ; un reflet large, en deux tons, qui suit
// le regard (il ne clignote pas : la tache est grande et lissée au loin).
// Pierre levée (levee = 1) : INSTANCE_CUSTOM comme dress.gdshader ; une spirale
// gravée autour de l'œil, entourée de rayons quand elle est rallumée.
shader_type spatial;
render_mode specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/peint/filon.gdshaderinc"
uniform sampler2D carte : filter_linear, repeat_disable;
uniform float levee = 0.0;
varying vec3 monde;
varying vec3 normale;
varying vec3 local;
varying vec3 droite; // normale dans le repère de la pierre
varying flat vec4 signe;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale = normalize(mat3(MODEL_MATRIX) * NORMAL);
	local = VERTEX;
	droite = NORMAL;
	signe = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 n = normalize(normale);
	float dist = distance(monde, CAMERA_POSITION_WORLD);
	vec3 an = abs(n);
	vec2 p = an.y > max(an.x, an.z) ? monde.xz : (an.x > an.z ? monde.zy : monde.xy);
	// Finesse choisie à la main : la projection saute d'une face à l'autre, et ce
	// saut tromperait le choix automatique (un pointillé sur l'arête).
	float px = max(length(dFdx(monde)), length(dFdy(monde))) * float(textureSize(pinceau, 0).x);
	vec4 t = textureLod(pinceau, p * 0.11 + 0.3, max(log2(max(px * 0.11, 0.001)), 0.0));
	vec4 g = textureLod(pinceau, p * 0.31, max(log2(max(px * 0.31, 0.001)), 0.0));
	float ev = fi_eveil(monde);
	float ev_pays = pe_eveil(monde);
	vec3 lueur = vec3(0.0);
	vec3 c;
	float or_ = step(0.5, COLOR.a);
	float or_pur = 0.0;
	// De loin, les traits fins se resserrent en rayures : la gangue s'efface, l'or
	// reste une seule coulée, la spirale garde un tour sur deux.
	float loin = smoothstep(12.0, 30.0, dist);
	if (or_ > 0.5) {
		float k = UV.x + (g.a - 0.5) * 0.30;
		k = mix(k, max(k + 0.22, 0.30), loin * step(-0.30, UV.x));
		// Gangue : une bande de quartz laiteux aux bords mangés, un filet sombre,
		// puis l'or.
		vec3 lit = COLOR.rgb * (0.80 + (t.b * 0.6 + g.b * 0.4) * 0.34);
		float bande = smoothstep(-0.82, -0.60, UV.x + (g.g - 0.5) * 0.85 + (t.a - 0.5) * 0.3);
		vec3 quartz = mix(vec3(0.62, 0.58, 0.55), vec3(0.90, 0.80, 0.64), ev) * (0.82 + g.b * 0.30);
		lit = mix(lit, quartz, bande * 0.88 * (1.0 - loin));
		lit = mix(lit, mix(FI_TERNI_BORD, FI_BORD, ev), smoothstep(-0.34, -0.14, UV.x + (g.a - 0.5) * 0.35) * 0.8 * (1.0 - loin));
		c = mix(lit, fi_couleur(k, ev), smoothstep(-0.16, 0.02, k));
		or_pur = smoothstep(0.0, 0.25, k);
		// Reflet peint : deux tons, bords mangés par le pinceau.
		vec3 vue = normalize(CAMERA_POSITION_WORLD - monde);
		vec3 h = normalize(vue + allure_soleil.xyz + vec3(0.0, 0.35, 0.0));
		float s = dot(n, h) + (g.g - 0.5) * 0.22;
		float pres = 1.0 - smoothstep(10.0, 45.0, dist);
		vec3 clair = mix(vec3(0.62, 0.52, 0.34), vec3(1.25, 0.98, 0.52), ev);
		c += or_pur * clair * (smoothstep(0.80, 0.90, s) * 0.34 + smoothstep(0.93, 0.97, s) * 0.55) * mix(0.55, 1.0, pres);
		lueur = fi_lueur(monde, k, ev);
		pe_feuille = vec4(0.0, 0.0, 0.0, 0.35);
	} else {
		float pan = t.b * 0.6 + g.b * 0.4;
		c = COLOR.rgb * (0.80 + pan * 0.34 + (t.g - 0.5) * 0.30);
		c *= mix(vec3(0.80, 0.80, 0.80), vec3(1.12, 1.06, 0.96), smoothstep(0.0, 0.85, UV2.x + (t.g - 0.5) * 0.4));
		float ang = t.b * TAU; // un seul tour : pas de rayures entre deux éclats
		n = normalize(n + vec3(cos(ang), sin(ang * 1.7) * 0.5, sin(ang)) * 0.20);
		// Mousse sur les épaules et au pied, sauf au bord de l'eau.
		float sec = smoothstep(66.2, 68.0, monde.y);
		float m = smoothstep(0.50, 0.70, n.y * 0.55 + t.r * 0.55 - UV2.x * 0.12 + (g.a - 0.5) * 0.35) * sec * mix(0.55, 0.9, ev_pays);
		m = max(m, (1.0 - smoothstep(0.02, 0.20, UV2.x + (t.g - 0.5) * 0.16)) * 0.7 * sec);
		c = mix(c, pe_voile(vec3(0.20, 0.31, 0.10) * (0.85 + t.g * 0.4), ev_pays), m);
		c *= mix(1.0, 0.62, (1.0 - smoothstep(64.1, 64.9, monde.y + (t.g - 0.5) * 0.5)));
		if (levee > 0.5) {
			// Spirale gravée : un sillon qui s'ouvre autour de l'œil.
			vec2 q = local.xy - vec2(0.10, 2.46);
			q.y *= 0.88;
			float r = length(q);
			float a = atan(q.y, q.x);
			float tours = (r - 0.48) / 0.115 - a / TAU;
			float dans = smoothstep(0.47, 0.49, r) * (1.0 - smoothstep(0.80, 0.86, r + 0.05 * sin(a * 2.0))) * step(0.5, abs(droite.z));
			float sillon = (1.0 - smoothstep(0.13, 0.22, abs(fract(tours) - 0.5))) * dans;
			float larges = (r - 0.48) / 0.23 - a / TAU;
			sillon = mix(sillon, (1.0 - smoothstep(0.10, 0.26, abs(fract(larges) - 0.5))) * dans * 0.62, smoothstep(9.0, 22.0, dist));
			float allume = mod(floor(signe.a + 0.5), 2.0) * ev;
			// Rallumée : des rayons courts entourent la spirale.
			float ray = (1.0 - smoothstep(0.035, 0.055, abs(fract(a / TAU * 14.0) - 0.5) * r * 0.45)) * smoothstep(0.90, 0.92, r) * (1.0 - smoothstep(1.02, 1.04, r)) * step(0.5, abs(droite.z)) * step(0.5, allume);
			float gr = max(sillon, ray) * smoothstep(0.10, 0.35, abs(dot(NORMAL, VIEW))); // de profil, le trait s'efface
			c = mix(c, c * 0.42, gr * (1.0 - allume));
			c = mix(c, vec3(0.70, 0.95, 0.88), gr * allume * 0.85);
			lueur += vec3(0.45, 0.95, 0.85) * gr * allume * mix(0.10, 0.55, allure_heure.z);
			// Dedans l'œil : la chaleur de la source.
			float bord = (1.0 - smoothstep(0.36, 0.50, length(local.xy - vec2(0.10, 2.46)))) * (1.0 - smoothstep(0.30, 0.50, abs(droite.z)));
			lueur += vec3(1.0, 0.62, 0.22) * bord * ev * mix(0.35, 0.9, allure_heure.z);
			// La nuit, la source réchauffe toute la pierre : sa silhouette reste lisible.
			lueur += c * vec3(1.0, 0.74, 0.46) * ev * allure_heure.z * 0.75 * (1.0 - smoothstep(0.4, 2.6, length(local.xy - vec2(0.10, 2.46))));
		}
		pe_feuille = vec4(0.0, 0.0, 0.0, 0.26);
	}
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = (t.g - 0.5) * 0.30;
	// L'or garde sa chaleur à l'ombre.
	IRRADIANCE = vec4(mix(pe_ambiance(n, ALBEDO) * vec3(1.12, 1.00, 0.87), dot(pe_ombre(n), vec3(0.34)) * vec3(1.45, 1.20, 0.85), or_pur), 1.0);
	EMISSION = lueur;
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
