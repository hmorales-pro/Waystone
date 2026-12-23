// Terrain peint : grandes nappes d'herbe fondues, sable abricot ridé par la
// marée, roche taillée en larges pans qui prennent chacun la lumière.
shader_type spatial;
render_mode specular_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/peint/filon.gdshaderinc"

uniform vec3 sable : source_color = vec3(0.95, 0.85, 0.64);
uniform vec3 sable_mouille : source_color = vec3(0.74, 0.62, 0.47);
uniform vec3 neige : source_color = vec3(0.95, 0.96, 0.98);
uniform vec3 boue : source_color = vec3(0.45, 0.38, 0.33);
uniform vec3 argile : source_color = vec3(0.74, 0.70, 0.44);
uniform vec3 roche : source_color = vec3(0.74, 0.69, 0.66);
uniform vec3 roche_sombre : source_color = vec3(0.50, 0.50, 0.58);
uniform sampler2D carte : filter_linear, repeat_disable;
uniform float roche_pente = 0.20;
uniform float roche_fondu = 0.14;

varying vec3 monde;
varying vec3 normale;
varying vec4 matiere; // herbe, sable, neige, boue
varying vec4 contree; // forêt, marais, montagne, plage
varying vec4 divers;  // argile, mousse luisante, creusé, hasard de la face

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale = NORMAL;
	matiere = CUSTOM0;
	contree = CUSTOM1;
	divers = CUSTOM2;
}

void fragment() {
	vec3 n = normalize(normale);
	float eveil = pe_eveil(monde);
	float grand = texture(pinceau, monde.xz * 0.0085).r;
	vec4 t1 = texture(pinceau, monde.xz * 0.034 + monde.y * vec2(0.021, 0.027));
	vec4 t2 = texture(pinceau, monde.xz * 0.17 + monde.y * vec2(0.09, 0.12));
	float br = (t1.g - 0.5) * 0.7 + (t1.a - 0.5) * 0.5 + (t2.a - 0.5) * 0.35;

	vec4 m = matiere;
	float r0 = clamp(1.0 - dot(m, vec4(1.0)) - divers.x - divers.y, 0.0, 1.0);
	float fh = smoothstep(0.38, 0.62, m.x + divers.y + divers.x * 0.40 + br * 0.65);

	// Herbe.
	float ton;
	vec3 pied = pe_herbe(monde.xz, contree, ton);
	vec3 vert = mix(pied, pe_pointe(pied, ton), 0.52 + (t2.g - 0.5) * 0.35);
	vert = pe_voile(vert, eveil);

	float haut = monde.y - PE_MER;
	float mouille = 0.0;
	vec3 clair = sable;
	if (m.y > 0.004) {
		// Sable : mouillé au bord, rides de marée, laisses fines.
		float onde = br * 0.22 + (grand - 0.5) * 0.35;
		mouille = 1.0 - smoothstep(0.16, 0.62, haut + onde);
		clair = sable * (0.94 + (t1.g - 0.5) * 0.16 + (t2.a - 0.5) * 0.07);
		clair = mix(clair, clair * vec3(1.02, 0.965, 0.90), smoothstep(0.45, 0.75, grand));
		float ride = texture(pinceau, vec2(haut * 1.9 + onde * 1.2, dot(monde.xz, vec2(0.02, 0.013)))).g;
		float pres_eau = 1.0 - smoothstep(0.6, 2.2, haut);
		clair *= 1.0 - pres_eau * 0.13 * smoothstep(0.35, 0.75, ride);
		float laisse = 1.0 - smoothstep(0.0, 0.055, abs(haut + onde - 0.80));
		laisse += 0.7 * (1.0 - smoothstep(0.0, 0.035, abs(haut + onde * 1.4 - 1.20)));
		clair *= 1.0 - 0.17 * laisse * smoothstep(0.30, 0.60, t1.a + 0.12);
		clair = mix(clair, sable_mouille * (0.95 + (t1.g - 0.5) * 0.12), mouille);
	}

	// Roche : pans taillés, veinés de coups de pinceau.
	float seuil = roche_pente + m.y * 0.15;
	float pierre = smoothstep(seuil, seuil + roche_fondu, UV.x + br * 0.20);
	pierre *= 1.0 - m.z * 0.45;
	pierre = max(pierre, r0 * (1.0 - fh));
	float creuse = step(0.5, divers.z);
	vec4 rg = vec4(0.5);
	vec4 rf = vec4(0.5);
	vec3 pierre_c = roche;
	if (pierre > 0.004 || r0 > 0.004 || creuse > 0.5) {
		// Vue du dessus : sur une falaise, les touches s'étirent en coulées.
		rg = texture(pinceau, monde.xz * 0.0135 + monde.y * vec2(0.0028, 0.0036));
		rf = texture(pinceau, monde.xz * 0.058 + monde.y * vec2(0.014, 0.011) + 0.2);
		float pan = rg.b * 0.65 + rf.b * 0.35;
		float assise = texture(pinceau, vec2(dot(monde.xz, vec2(0.0021, 0.0032)), monde.y * 0.016 + grand * 0.10)).g;
		pierre_c = mix(roche_sombre, roche, clamp(0.26 + pan * 0.46 + (assise - 0.4) * 0.70 + (rf.g - 0.5) * 0.24, 0.0, 1.0));
		pierre_c *= mix(vec3(0.86, 0.94, 0.98), vec3(1.12, 1.04, 0.92), smoothstep(68.0, 118.0, monde.y + (rg.r - 0.5) * 24.0));
		pierre_c = mix(pierre_c, pierre_c * vec3(0.80, 0.98, 0.70), 0.65 * smoothstep(0.42, 0.75, grand + n.y * 0.25) * (1.0 - contree.z * 0.6));
		// Les marches du relief s'effacent : la montagne prend la lumière par
		// grandes masses (pente lue dans la carte des hauteurs, sur 12 blocs).
		vec2 uvc = (monde.xz - peint_carte.xy) / peint_carte.z;
		vec2 bc = step(vec2(0.03), uvc) * step(uvc, vec2(0.97));
		float masse = pierre * (1.0 - creuse) * bc.x * bc.y * peint_carte.w * 0.84;
		if (masse > 0.01) {
			float e = 6.0 / peint_carte.z;
			vec3 g = vec3(texture(carte, uvc - vec2(e, 0.0)).r - texture(carte, uvc + vec2(e, 0.0)).r, 12.0,
				texture(carte, uvc - vec2(0.0, e)).r - texture(carte, uvc + vec2(0.0, e)).r);
			n = normalize(mix(n, normalize(g), masse));
		}
	}

	float autres = max(m.y + m.z + m.w + divers.x + r0, 0.001);
	vec3 terre = argile * (0.90 + (t1.g - 0.5) * 0.25);
	vec3 sol = (clair * m.y + neige * m.z + boue * m.w + terre * divers.x + pierre_c * r0) / autres;
	vec3 c = mix(sol, vert, fh);

	c = mix(c, pierre_c, pierre);

	// Creusé ou posé : la couleur du bloc, en pans peints.
	vec3 lueur_filon = vec3(0.0);
	if (creuse > 0.5) {
		vec3 k = COLOR.rgb * (0.86 + 0.20 * rf.b + (rf.g - 0.5) * 0.25);
		c = mix(k, k * vec3(0.92, 0.96, 1.06), 0.5);
		// Un talus resté en herbe garde la couleur du pré.
		c = mix(c, vert, step(COLOR.r * 1.05, COLOR.g) * step(COLOR.b * 1.3, COLOR.g));
		fi_paroi(monde, n, c, lueur_filon);
	}

	// Pans : chaque éclat penche un peu la normale.
	float bp = pierre * (1.0 - creuse) + creuse * 0.5;
	float ang = rg.b * TAU + rf.b * 2.0; // un seul tour : pas de rayures entre deux éclats
	vec3 biais = vec3(cos(ang), sin(ang * 1.7) * 0.6, sin(ang)) * bp * 0.44;
	// Dunes molles du sable et de l'herbe : la lumière basse les accroche.
	const float P = 1.6;
	float g0 = texture(pinceau, monde.xz * 0.019).r;
	vec2 pente = vec2(texture(pinceau, (monde.xz + vec2(P, 0.0)) * 0.019).r - g0, texture(pinceau, (monde.xz + vec2(0.0, P)) * 0.019).r - g0);
	biais += vec3(-pente.x, 0.0, -pente.y) * mix(1.5, 2.4, m.y) * (1.0 - bp); // jamais jusqu'à l'ombre
	// Rides du vent sur le haut de la plage, par nappes.
	if (m.y > 0.3 && haut > 0.9) {
		float ph = dot(monde.xz, vec2(5.2, 3.1)) + (t1.g - 0.5) * 9.0 + grand * 16.0;
		float loin = 1.0 - smoothstep(14.0, 44.0, distance(monde, CAMERA_POSITION_WORLD));
		biais.xz += vec2(0.859, 0.512) * cos(ph) * 0.13 * loin * smoothstep(0.40, 0.62, t1.r + (grand - 0.5) * 0.5) * m.y * smoothstep(0.9, 1.5, haut);
	}
	n = normalize(n + biais);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	c *= 1.0 - smoothstep(0.55, 1.0, UV.y) * 0.22;
	// Pied des hautes herbes : plus profond.
	float dense = texture(carte, (monde.xz - peint_carte.xy) / peint_carte.z).g * peint_carte.w;
	c *= 1.0 - 0.12 * fh * dense * (1.0 - pierre);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	pe_touche = br * 0.28;
	pe_feuille = vec4(vec3(0.06, 0.07, 0.01) * fh * (1.0 - pierre), -1.0);
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO) * (1.0 - 0.20 * smoothstep(0.5, 1.0, UV.y)), 1.0);

	// Sable mouillé : il renvoie le ciel.
	float rasant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = mix(peint_bas.rgb, peint_haut.rgb, 0.35) * mouille * (1.0 - fh) * (1.0 - pierre) * (0.03 + 0.26 * rasant);
	EMISSION += COLOR.rgb * COLOR.a * mix(0.12, 0.45, allure_heure.z) + lueur_filon;
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
