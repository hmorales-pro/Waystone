// Herbiers et grandes algues (fonds.gd) : des rubans souples que la houle couche d'un
// côté puis de l'autre, sombres au pied, dorés au bout. Le pied, la place et la taille
// se lisent dans la carte des hauteurs, comme l'herbe des prés.
// INSTANCE_CUSTOM : rang (0 à 1), trois hasards. UV : hasard du brin, hauteur ; UV2 : pied.
shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#define PE_OMBRE_TENDRE 0.45
#include "res://client/allure/peint/peint.gdshaderinc"
uniform sampler2D carte : filter_linear, repeat_disable;
#include "res://client/allure/peint/carte.gdshaderinc"
uniform vec4 nageurs[4]; // les pieds, rayon de fuite des poissons (bancs.gd)
uniform vec2 portee = vec2(26.0, 36.0);
uniform float grande = 0.0; // 1 : laminaires
// Où ce rang d'herbier prend la main, puis la passe au suivant (fonds.gd) : milieu du quart
// (x, z), et ces deux distances ; la première négative : sous l'eau seulement.
instance uniform vec4 relais = vec4(0.0, 0.0, 0.0, 1.0e6);

varying vec3 couleur;
varying vec3 droit;
varying vec4 brume;
varying vec3 ciel_;
varying float haut;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 pied = o + mat3(MODEL_MATRIX) * vec3(UV2.x, 0.0, UV2.y);
	vec3 r = VERTEX - pied;
	vec2 uv = (pied.xz - peint_carte.xy) / peint_carte.z;
	vec4 k = ca_net(carte, uv, textureLod(carte, uv, 0.0));
	vec4 h = INSTANCE_CUSTOM;
	float d = distance(o.xz, CAMERA_POSITION_WORLD.xz);
	float prof = -k.r;
	float dense = ca_herbier(k);
	float y = UV.y;
	float nappe = textureLod(pinceau, pied.xz * 0.031 + 0.17, 0.0).g;
	float taille;
	if (grande > 0.5) {
		taille = min(mix(2.0, 4.4, h.y), prof - 0.9) * step(0.42 + h.x * 0.40, dense) * smoothstep(3.6, 4.6, prof);
	} else {
		taille = mix(0.60, 1.25, h.y) * mix(0.62, 1.35, smoothstep(0.30, 0.62, nappe)) * mix(0.45, 1.0, smoothstep(0.10, 0.65, dense));
		taille = min(taille, prof - 0.35) * step(h.x * 0.94 + 0.04, dense);
		// D'un rang au suivant, les brins de l'un se lèvent un à un, puis ceux de l'autre se
		// couchent : quand le quart change de rang, plus rien n'est à échanger. Les levés
		// ont de l'avance, sinon le jardin s'éclaircirait entre les deux.
		float cede = fract(h.x * 13.7 + h.w * 5.3);
		float ici = distance(relais.xy, CAMERA_POSITION_WORLD.xz) - cede;
		float de = relais.z < 0.0 && peint_eau.a > 0.0 ? -relais.z : relais.z;
		taille *= smoothstep(de - 3.7, de - 2.7, ici) * (1.0 - smoothstep(relais.w - 3.0, relais.w - 2.0, ici));
	}
	taille *= (1.0 - smoothstep(portee.x, portee.y, d)) * peint_carte.w;
	taille = taille < 0.20 ? 0.0 : taille; // jamais un brin coupé au ras du sable

	// La houle : lente, elle passe d'un bout à l'autre du jardin.
	float t = TIME;
	float ph = dot(pied.xz, vec2(0.23, 0.17));
	vec2 houle = vec2(sin(t * 0.80 - ph) + 0.35 * sin(t * 1.9 - ph * 2.7 + h.z * 4.0), 0.55 * sin(t * 0.61 - ph * 1.3 + 1.7));
	vec3 p = vec3(pied.x, k.r + PE_MER - 0.10, pied.z);
	float fin = grande > 0.5 ? step(0.02, taille) : clamp(taille * 1.35, 0.0, 1.0); // un brin court est mince
	p += vec3(r.x * fin, r.y * taille, r.z * fin) * step(0.02, taille);
	vec2 couche = houle * (grande > 0.5 ? 0.17 * y * taille : 0.30 * y * y * taille);
	if (grande > 0.5) {
		couche += vec2(sin(t * 1.15 - y * 4.6 + h.z * 6.3), cos(t * 0.93 - y * 3.9 + h.w * 6.3)) * 0.16 * y * smoothstep(0.0, 2.0, taille);
	}
	// Qui nage au travers l'écarte.
	for (int i = 0; i < 4; i++) {
		vec3 e = p - nageurs[i].xyz;
		e.y -= clamp(e.y, 0.0, 1.5); // des pieds à la tête (Bancs.CORPS)
		float l = length(e);
		couche += e.xz / max(length(e.xz), 0.1) * (1.0 - smoothstep(0.35, 1.5, l)) * 0.75 * y * step(0.01, nageurs[i].w);
	}
	p.xz += couche;
	p.y -= dot(couche, couche) * 0.35 / max(taille, 0.3) * step(0.02, taille);
	VERTEX = p;
	haut = y;

	// Vert profond, vert tendre, ou or roux : par nappes, jamais un brin seul.
	float ton = textureLod(pinceau, pied.xz * 0.013 + 0.55, 0.0).r;
	vec3 c0 = vec3(0.020, 0.115, 0.085);
	vec3 c1 = mix(vec3(0.115, 0.430, 0.150), vec3(0.420, 0.560, 0.130), smoothstep(0.38, 0.66, ton + (h.z - 0.5) * 0.22));
	c1 = mix(c1, vec3(0.52, 0.42, 0.11), smoothstep(0.60, 0.72, ton) * 0.75);
	if (grande > 0.5) {
		c0 = vec3(0.075, 0.090, 0.030);
		c1 = mix(vec3(0.42, 0.34, 0.075), vec3(0.26, 0.42, 0.10), h.w);
	}
	float douce = ca_douce(k) * (1.0 - grande);
	c1 = mix(c1, vec3(0.17, 0.27, 0.085), douce);
	couleur = mix(c0, c1 * (0.90 + 0.22 * UV.x), pow(y, 0.80));
	// Le soleil qui danse passe aussi sur les brins.
	float danse = textureLod(pinceau, pied.xz * 0.17 + vec2(t * 0.013, t * 0.008), 0.0).g;
	couleur *= 1.0 + 0.55 * smoothstep(0.50, 0.80, danse) * y * exp(-prof * 0.10) * (1.0 - allure_heure.z);
	droit = normalize(vec3(0.0, 1.0, 0.0) + mat3(MODEL_MATRIX) * NORMAL * 0.20 - vec3(couche.x, 0.0, couche.y) * 0.18);
	brume = pe_brume_mer(p, CAMERA_POSITION_WORLD);
	ciel_ = pe_ambiance(vec3(0.0, 1.0, 0.0), couleur) * mix(0.62, 1.06, y);
}

void fragment() {
	ALBEDO = couleur;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(droit, 0.0)).xyz);
	pe_touche = haut * 0.12;
	pe_feuille = vec4(vec3(0.46, 0.50, 0.12) * haut, -1.0);
	IRRADIANCE = vec4(ciel_, 1.0);
	FOG = brume;
}
