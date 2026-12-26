// Ouvrages (client/allure/ouvrages.gd). Les planches se suivent d'un bloc à
// l'autre : UV est une longueur en blocs, x le long du fil, y en travers.
// CUSTOM0 : genre (OuvrageMesh.Genre), hasard de l'élément, ombre (0 à 1), libre.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://client/allure/commun.gdshaderinc"
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float planche_large = 0.25;
uniform float bardeau_large = 0.34;
varying vec4 info;
varying flat float genre;

void vertex() {
	info = CUSTOM0;
	genre = floor(CUSTOM0.x * 255.0 + 0.5);
	if (genre == 6.0) { // flamme
		VERTEX.xz += vec2(sin(TIME * 9.0 + VERTEX.y * 7.0 + info.y * 20.0), cos(TIME * 7.0 + VERTEX.y * 5.0)) * 0.05 * UV.y;
		VERTEX.y += sin(TIME * 11.0 + info.y * 30.0) * 0.05 * UV.y;
	}
}

// Trait fin en `d` (distance au joint, en blocs), éteint au loin.
float joint(float d, float large) {
	float w = fwidth(d);
	return (1.0 - smoothstep(large, large + w * 1.2, d)) * clamp(large * 3.0 / max(w, 0.0001), 0.0, 1.0);
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec2 p = UV;
	if (genre == 0.0) { // planches
		float rang = floor(p.y / planche_large);
		float d = abs(fract(p.y / planche_large + 0.5) - 0.5) * planche_large;
		float long_ = 2.6 + 1.7 * al_hash(vec2(rang, 3.0));
		float x = p.x + al_hash(vec2(rang, 9.0)) * 7.0;
		float bout = abs(fract(x / long_ + 0.5) - 0.5) * long_;
		float ton = al_hash(vec2(rang, floor(x / long_) + 0.5));
		float fil = texture(bruit, vec2(p.x * 0.10, p.y * 1.7 + ton * 5.0)).r - 0.5;
		c *= 0.90 + ton * 0.20 + fil * 0.22;
		c *= 1.0 - 0.42 * max(joint(d, 0.012), joint(bout, 0.010));
	} else if (genre == 1.0) { // poteaux et poutres
		float fil = texture(bruit, vec2(p.x * 0.12, p.y * 1.3 + info.y * 7.0)).r - 0.5;
		c *= 0.95 + info.y * 0.1 + fil * 0.3;
	} else if (genre == 2.0) { // toit : bardeaux
		float rang = floor(p.y / bardeau_large);
		float dans = fract(p.y / bardeau_large);
		float large = 0.30;
		float x = p.x + al_hash(vec2(rang, 1.0)) * large;
		float ton = al_hash(vec2(floor(x / large), rang));
		float bord = abs(fract(x / large + 0.5) - 0.5) * large;
		c *= 0.84 + ton * 0.30;
		c *= mix(1.08, 0.80, smoothstep(0.55, 1.0, dans));
		c *= 1.0 - 0.45 * max(joint(bord, 0.010), joint((1.0 - dans) * bardeau_large, 0.016));
	} else if (genre == 3.0) { // briques
		float rang = floor(p.y / 0.25);
		float x = p.x + 0.25 * mod(rang, 2.0);
		float ton = al_hash(vec2(floor(x / 0.5), rang));
		float d = min(abs(fract(x / 0.5 + 0.5) - 0.5) * 0.5, abs(fract(p.y / 0.25 + 0.5) - 0.5) * 0.25);
		c = mix(c * (0.86 + ton * 0.28), vec3(0.62, 0.56, 0.48), joint(d, 0.014) * 0.7);
	} else if (genre == 4.0) { // pierre taillée
		float rang = floor(p.y / 0.5);
		float x = p.x + 0.45 * mod(rang, 2.0) + al_hash(vec2(rang, 2.0)) * 0.2;
		float ton = al_hash(vec2(floor(x / 0.9), rang));
		float d = min(abs(fract(x / 0.9 + 0.5) - 0.5) * 0.9, abs(fract(p.y / 0.5 + 0.5) - 0.5) * 0.5);
		c *= 0.92 + ton * 0.16 + (texture(bruit, p * 0.3).r - 0.5) * 0.16;
		c *= 1.0 - 0.35 * joint(d, 0.014);
	} else if (genre == 11.0) { // un objet taillé dans une seule pierre
		c *= 1.0 + (texture(bruit, p * 0.6 + info.y).r - 0.5) * 0.22;
	}
	c *= 1.0 - info.z * 0.45;
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	EMISSION = COLOR.rgb * COLOR.a * (genre == 6.0 ? 2.4 : mix(0.7, 2.0, allure_heure.z));
}
