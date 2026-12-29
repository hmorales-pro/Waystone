// Voile de laine peinte : la toile prend la lumière, et le soleil passe à travers quand
// il est derrière elle. Forme : voile.gdshaderinc. COLOR : sRGB (bois, cordage, fanion).
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#include "res://client/allure/peint/peint.gdshaderinc"
#include "res://client/allure/voile.gdshaderinc"
uniform vec3 laine : source_color = vec3(0.95, 0.90, 0.80);
uniform vec3 bande : source_color = vec3(0.72, 0.38, 0.29);
uniform vec3 filet : source_color = vec3(0.92, 0.79, 0.56);
varying vec3 monde;
varying vec3 ici;
varying float sorte;
varying float large;
varying float corde; // longueur de la corde de l'ancre (Raft._reach_bottom l'étire)

void vertex() {
	corde = length(MODEL_MATRIX[1].xyz);
	sorte = UV2.x;
	large = UV2.y;
	ici = VERTEX;
	vo_sommet(VERTEX, NORMAL, UV, UV2, COLOR.a);
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	bool toile = sorte > 1.5 && sorte < 2.5;
	float t;
	if (toile) {
		// La trame de la laine, puis de larges passages de pinceau.
		vec2 q = vec2(UV.x * large, UV.y * 1.66);
		float loin = 1.0 - smoothstep(10.0, 34.0, distance(monde, CAMERA_POSITION_WORLD));
		c = vo_laine(laine, bande, filet, UV, large, loin);
		t = texture(pinceau, q * vec2(0.21, 0.42) + 0.17).g - 0.5;
		c *= 1.0 + t * 0.26;
		c *= 1.0 + (texture(pinceau, q * vec2(1.7, 3.1)).a - 0.5) * 0.16 * loin;
		c *= mix(vec3(1.04, 1.02, 0.98), vec3(0.95, 0.95, 0.98), UV.y);
	} else {
		t = texture(pinceau, vec2(ici.x + ici.z, ici.y * 0.22) * 0.9).g - 0.5;
		c *= 1.0 + t * 0.34;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = t * 0.2;
	pe_feuille = vec4(c * (toile || sorte > 3.5 ? 0.62 : 0.0), 0.45);
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO), 1.0);
	// La corde de l'ancre descend sous la mer. Vue d'en haut, elle s'y perd en quelques blocs,
	// dans la couleur du fond où elle va : au large, elle ferait un trait clair sur le bleu.
	vec3 la = monde;
	if (peint_eau.a <= 0.0) {
		la.y = mix(la.y, min(la.y, PE_MER - corde), smoothstep(0.4, 3.5, PE_MER - monde.y));
	}
	FOG = pe_brume_mer(la, CAMERA_POSITION_WORLD);
}
