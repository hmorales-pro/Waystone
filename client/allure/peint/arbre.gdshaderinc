// Le pinceau des arbres peints (arbre.gdshader debout, arbre_chute.gdshader qui
// tombe). COLOR : couleur, a = 1 feuillage, 0 bois. UV : souplesse, hauteur dans la
// couronne. INSTANCE_CUSTOM : teinte (rgb), clarté (a).
#define PE_OMBRE_TENDRE 0.42
#define PE_VERT 0.45
#include "res://client/allure/peint/peint.gdshaderinc"
uniform sampler2D carte : filter_linear, repeat_disable; // hauteurs et herbe (carte.gd)
#include "res://client/allure/peint/carte.gdshaderinc"
uniform vec4 effaces[4]; // couronnes devant l'œil (ForetView) : leur cœur, la part effacée
varying vec3 monde;
varying vec4 teinte;
#ifdef PE_CHUTE
// Un arbre qu'on coupe (Entames, ArbreChute) : il frissonne sous le coup, sa cime traîne
// quand il bascule, puis sa couronne s'en va touche par touche. CUSTOM0 : milieu de la
// touche, hasard (2 de plus : une face de boule) ; pour le bois, 3 : le pied de l'arbre.
#define PE_FRISSON 0.35
instance uniform float vol = -1.0; // secondes depuis que les feuilles se détachent
instance uniform float sol = -1000.0;
instance uniform float frisson = -1.0; // secondes depuis le coup
instance uniform vec3 charniere;
instance uniform vec4 fleche; // xyz : ce dont il plie, à un bloc de sa charnière ; w : ses feuilles tremblent
#endif

void vertex() {
	vec3 pied = MODEL_MATRIX[3].xyz;
	VERTEX = pied + (VERTEX - pied) * al_pousse(pied);
	// Du pied, rien ne dépasse au-dessus d'un trou : de ce côté-là, les racines descendent
	// droit dans la case du tronc, dont le sol reste (ShownGround).
#ifdef PE_CHUTE
	vec3 tronc = pied + CUSTOM0.xyz;
	bool racine = COLOR.a < 0.45 && CUSTOM0.w == 3.0 && VERTEX.y - tronc.y < 0.7; // ArbreTaille.enraciner
#else
	vec3 tronc = pied;
	bool racine = COLOR.a < 0.45 && VERTEX.y - tronc.y < 0.7;
#endif
	if (racine) {
		vec2 bras = VERTEX.xz - tronc.xz;
		float loin = max(length(bras), 0.001);
		vec2 u = tronc.xz + bras / loin * 0.95 - peint_carte.xy - 0.5;
		ivec2 k = ivec2(floor(u));
		vec2 f = fract(u);
		vec4 g = vec4(texelFetch(carte, k, 0).g, texelFetch(carte, k + ivec2(1, 0), 0).g, texelFetch(carte, k + ivec2(0, 1), 0).g, texelFetch(carte, k + ivec2(1, 1), 0).g);
		float remue = dot(vec4(ca_remue(g.x), ca_remue(g.y), ca_remue(g.z), ca_remue(g.w)), vec4((1.0 - f.x) * (1.0 - f.y), f.x * (1.0 - f.y), (1.0 - f.x) * f.y, f.x * f.y));
		float trou = smoothstep(0.03, 0.18, remue) * peint_carte.w;
		VERTEX.xz = tronc.xz + bras * mix(1.0, min(1.0, 0.42 / loin), trou);
	}
	vec2 v = al_vent(VERTEX);
	VERTEX.xz += v * UV.x * 0.15;
	VERTEX.y += sin(allure_vent.w * 2.1 + VERTEX.x * 1.7 + VERTEX.z * 1.3) * UV.x * 0.022;
	// Une couronne effacée se referme sur son cœur ; son ombre reste.
	if (COLOR.a > 0.45 && !IN_SHADOW_PASS) {
		for (int i = 0; i < 4; i++) {
			if (effaces[i].w > 0.0 && distance(pied.xz, effaces[i].xz) < 0.2) {
				VERTEX = mix(VERTEX, effaces[i].xyz, smoothstep(0.0, 1.0, effaces[i].w));
			}
		}
	}
#ifdef PE_CHUTE
	float bras_l = distance(VERTEX, charniere);
	VERTEX += fleche.xyz * min(bras_l * bras_l, 49.0);
	// Chaque touche à sa cadence : la couronne frémit, elle ne glisse pas d'un bloc.
	float cadence = fract(CUSTOM0.w) * 6.283;
	float fort = frisson < 0.0 ? 0.0 : 1.0 - clamp(frisson / PE_FRISSON, 0.0, 1.0);
	fort = max(fort * fort, fleche.w * 0.8);
	VERTEX += vec3(sin(TIME * 46.0 + cadence), 0.6 * sin(TIME * 57.0 + cadence * 2.0), cos(TIME * 41.0 + cadence)) * UV.x * 0.055 * fort;
	if (COLOR.a > 0.45) {
		vec3 centre = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
		float h = fract(CUSTOM0.w);
		float boule = step(1.5, CUSTOM0.w);
		float p = clamp((vol - h * 1.0) / mix(1.7, 0.45, boule), 0.0, 1.0);
		vec3 bras = VERTEX - centre;
		float tour = p * (h - 0.5) * 9.0;
		bras = bras * cos(tour) + cross(normalize(vec3(h - 0.5, 0.6, 0.3)), bras) * sin(tour);
		float taille = mix(1.0, 0.42, smoothstep(0.0, 0.30, p)) * (1.0 - smoothstep(0.65, 1.0, p));
		vec2 air = allure_vent.xy * (1.2 + 3.2 * allure_vent.z);
		vec3 file = vec3(air.x, 0.0, air.y) * p * p + vec3(sin(h * 47.0 + p * 6.0), 0.0, cos(h * 31.0 + p * 5.0)) * p * 0.8;
		file.y = (1.5 + h * 1.4) * p * (1.0 - p * 0.9);
		VERTEX = centre + file * (1.0 - boule) + bras * taille;
		VERTEX.y = max(VERTEX.y, sol + 0.04 + h * 0.05);
	}
#endif
	monde = VERTEX;
	teinte = INSTANCE_CUSTOM;
}

void fragment() {
	float f = step(0.5, COLOR.a);
	float eveil = pe_eveil(monde);
	vec4 t = texture(pinceau, monde.xz * 0.16 + vec2(monde.y * 0.13, monde.y * 0.09));
	vec3 c = COLOR.rgb;
	// Une feuille posée seule n'a pas de teinte (elle vaut zéro), rien que sa clarté.
	vec3 feuille = c * (dot(teinte.rgb, vec3(1.0)) < 0.01 ? vec3(1.0) : teinte.rgb) * teinte.a;
	// Un élancé sur trois est jaune d'or : la chaleur vient du contraste.
	float dore = f * step(COLOR.a, 0.9) * step(fract(teinte.a * 91.7), 0.36);
	feuille = mix(feuille, vec3(0.800, 0.455, 0.040) * teinte.a, dore * 0.86);
	// Du bas de la couronne, bleuté et profond, au sommet doré.
	float h = clamp(UV.y + (t.g - 0.5) * 0.45, 0.0, 1.0);
	feuille = mix(feuille * mix(vec3(0.50, 0.66, 0.76), vec3(0.74, 0.62, 0.66), dore), feuille * vec3(1.24, 1.13, 0.82), smoothstep(0.05, 0.95, h));
	feuille = pe_voile(feuille, eveil);
	float fil = texture(pinceau, vec2(atan(NORMAL.x, NORMAL.z) * 0.3 + monde.x * 0.2, monde.y * 0.05)).g;
	vec3 bois = c * (0.74 + fil * 0.50) * mix(vec3(0.84, 0.84, 0.92), vec3(1.08, 1.0, 0.92), smoothstep(0.0, 3.0, UV.y * 5.0));
	c = mix(bois, feuille, f);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING && f > 0.5) {
		NORMAL = -NORMAL;
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pe_touche = (t.g - 0.5) * 0.42 * f + (fil - 0.5) * 0.25 * (1.0 - f);
	pe_feuille = vec4(vec3(0.50, 0.55, 0.16) * f, mix(0.22, 0.16, f));
	IRRADIANCE = vec4(pe_ambiance(n, ALBEDO) * mix(1.0, mix(0.72, 1.06, h), f), 1.0);
	FOG = pe_brume(monde, CAMERA_POSITION_WORLD);
}
