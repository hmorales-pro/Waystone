// Prairie peinte (prairie.gd). Le brin naît de la couleur du sol et s'éclaire
// vers la pointe ; les rafales passent en larges vagues claires.
// INSTANCE_CUSTOM : rang (0 à 1), trois hasards. UV : hasard du brin, hauteur.
shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#define PE_VERT 0.85
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/peint/motte.gdshaderinc"
uniform sampler2D carte : filter_linear, repeat_disable;
#include "res://client/allure/peint/carte.gdshaderinc"
uniform vec4 presences[12]; // qui se tient là : xyz, rayon
uniform int nombre_presences = 0;
uniform vec4 foulees[8]; // terre foulée (voir relief.gdshader)
uniform int nombre_foulees = 0;
uniform vec2 portee = vec2(84.0, 102.0); // où les derniers brins s'effacent
uniform float premier = 19.0; // portée du premier rang
instance uniform float niveau = 0.0;

varying vec3 couleur;
varying float haut;
varying float vague;
varying vec3 droit;
varying vec4 brume;
varying vec3 ciel_;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 pied = o + mat3(MODEL_MATRIX) * vec3(UV2.x, 0.0, UV2.y);
	vec3 r = VERTEX - pied;
	vec4 k = textureLod(carte, (pied.xz - peint_carte.xy) / peint_carte.z, 0.0);
	pe_motte(k);
	float d = distance(o.xz, CAMERA_POSITION_WORLD.xz);
	vec4 h = INSTANCE_CUSTOM;

	// Longues nappes hautes, larges places rases où l'œil se repose.
	float n1 = textureLod(pinceau, pied.xz * 0.0093 + 0.13, 0.0).r;
	float n2 = textureLod(pinceau, pied.xz * 0.037 + 0.61, 0.0).g;
	float hautes = smoothstep(0.46, 0.66, n1 * 0.8 + n2 * 0.32);
	float dune = max(k.a, 0.0);
	// Là où l'herbe est rase, un velours de la couleur du sol, et quelques
	// bouquets serrés.
	float bouquet = smoothstep(0.57, 0.66, textureLod(pinceau, pied.xz * 0.11 + 0.21, 0.0).g) * (1.0 - hautes);
	// Oyats de la plage : de belles touffes rondes, séparées par du sable nu.
	float touffe = smoothstep(0.64, 0.40, textureLod(pinceau, pied.xz * 0.055 + 0.47, 0.0).g);
	float taille = mix(mix(0.085 + 0.15 * bouquet, 0.52, hautes), 0.44 + 0.48 * touffe, dune);
	float presence = step(h.x * 0.96 + 0.02, k.g * mix(1.0, 1.10 * touffe, dune));
	taille *= mix(0.45, 1.0, smoothstep(0.0, 0.7, k.g)) * mix(0.75, 1.2, h.y);
	// Le dernier rang s'efface en douceur, comme les touffes en trop du premier.
	float fin = niveau < 0.5 ? mix(1.0, 1.0 - smoothstep(premier - 3.0, premier + 7.0, d), step(0.88, h.x)) : 1.0;
	fin *= 1.0 - smoothstep(portee.x, portee.y, d);
	taille *= presence * fin * peint_carte.w;

	vec3 pousse = vec3(0.0);
	for (int i = 0; i < nombre_presences; i++) {
		vec2 e = pied.xz - presences[i].xz;
		float l = length(e);
		float f = 1.0 - smoothstep(presences[i].w * 0.45, presences[i].w * 1.25, l);
		taille *= 1.0 - 0.72 * f;
		pousse.xz += e / max(l, 0.05) * f * 0.35;
	}

	for (int i = 0; i < nombre_foulees; i++) {
		vec2 ab = foulees[i].zw - foulees[i].xy;
		vec2 ap = pied.xz - foulees[i].xy;
		float s = clamp(dot(ap, ab) / max(dot(ab, ab), 0.01), 0.0, 1.0);
		float l = length(ap - ab * s) / mix(2.35, 0.95, smoothstep(0.0, 0.55, s));
		taille *= smoothstep(0.62, 1.10, l + (n2 - 0.5) * 0.3 + (h.y - 0.5) * 0.35);
	}

	vec2 v = al_vent(pied);
	float long_ = al_long(pied.xz);
	vague = smoothstep(0.35, 1.0, sin(long_ * 0.16 - allure_vent.w * 1.25 + n1 * 7.0) * 0.5 + 0.5);
	float y = UV.y;
	float plie = y * y * taille;
	vec3 p = vec3(pied.x, k.r + PE_MER - 0.03 - 0.07 * clamp(dune, 0.0, 1.0), pied.z);
	p += r * vec3(mix(0.55, 1.0, min(taille * 1.6, 1.0)), 1.0, mix(0.55, 1.0, min(taille * 1.6, 1.0))) * vec3(1.0, taille, 1.0) * step(0.001, taille);
	p.xz += (v * (0.55 + 0.5 * vague) + allure_vent.xy * 0.20 + pousse.xz) * plie;
	p.y -= length(v) * plie * 0.22;
	VERTEX = p;
	haut = y;

	vec4 contree = vec4(ca_foret(k), 0.0, 0.0, 0.0);
	float ton;
	vec3 c0 = pe_herbe(pied.xz, contree, ton);
	vec3 c1 = pe_pointe(c0, ton);
	// Épis rosés et paille, rares, par nappes.
	float epis = step(0.80, h.z) * hautes * smoothstep(0.45, 0.65, n2);
	c1 = mix(c1, vec3(0.70, 0.58, 0.27), epis * 0.55);
	vec3 oyat = vec3(0.40, 0.50, 0.17);
	// La nuit, la lune blanchirait ces pointes blondes : elles restent vertes.
	oyat *= mix(vec3(1.0), vec3(0.34, 0.56, 0.44), allure_heure.z);
	c0 = mix(c0, oyat * vec3(0.72, 0.78, 0.80), dune);
	c1 = mix(c1, mix(vec3(0.68, 0.64, 0.28), vec3(0.15, 0.27, 0.115), allure_heure.z), dune);
	float e = pe_eveil(pied);
	c0 = pe_voile(c0, e);
	c1 = pe_voile(c1, e);
	// Le pied se fond dans le sol ; plus il est ras ou loin, moins il tranche.
	float calme = max((1.0 - hautes) * (1.0 - bouquet * 0.5), smoothstep(12.0, 44.0, d)) * (1.0 - dune);
	vec3 sol = mix(c0, c1, 0.52);
	c0 = mix(c0 * 0.72, sol * 0.97, calme);
	c1 = mix(c1 * 1.03, sol * 1.07, calme * 0.85);
	couleur = mix(c0, c1 * (0.96 + 0.08 * UV.x), pow(y, 0.85));
	couleur = mix(couleur, mix(vec3(0.46, 0.38, 0.20), vec3(0.26, 0.28, 0.25), allure_heure.z), clamp(dune, 0.0, 1.0) * (1.0 - smoothstep(0.02, 0.30, y)) * 0.55);
	couleur *= 1.0 + 0.16 * vague * y;
	droit = normalize(vec3(0.0, 1.0, 0.0) + mat3(MODEL_MATRIX) * NORMAL * 0.05 - vec3(v.x, 0.0, v.y) * 0.10 * y);
	// Un brin est fin : la brume et le ciel se calculent à ses sommets.
	brume = pe_brume(p, CAMERA_POSITION_WORLD);
	ciel_ = pe_ambiance(vec3(0.0, 1.0, 0.0), couleur) * mix(0.80, 1.04, y);
}

void fragment() {
	ALBEDO = couleur;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// La même normale des deux côtés du brin : une nappe, pas des éclats.
	NORMAL = normalize((VIEW_MATRIX * vec4(droit, 0.0)).xyz);
	pe_touche = haut * 0.14;
	pe_feuille = vec4(vec3(0.42, 0.48, 0.10) * haut, -1.0);
	IRRADIANCE = vec4(ciel_, 1.0);
	FOG = brume;
}
