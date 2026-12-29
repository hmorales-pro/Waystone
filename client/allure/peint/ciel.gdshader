// Ciel peint : dégradé tendre, gros nuages ronds éclairés par le vrai soleil,
// étoiles et lune la nuit. Les nuages viennent d'une image fabriquée par le
// code (nuages.gd) : normale (r, g), hauteur dans le nuage (b), bord (a).
shader_type sky;
#include "res://client/allure/commun.gdshaderinc"
global uniform vec4 peint_ombre;
global uniform vec4 peint_brume;
global uniform vec4 peint_halo;
global uniform vec4 peint_haut;
global uniform vec4 peint_bas;
global uniform vec4 peint_eau;
uniform sampler2D nuages : filter_linear, repeat_enable;
uniform sampler2D pinceau : filter_linear_mipmap, repeat_enable;
uniform float nuages_la = 0.0;
// Les nuages vont avec le vent : ils viennent de l'horizon d'où il souffle, passent de
// chaque côté et s'en vont vers l'autre. L'image ne peut pas s'étirer sans fin : une
// seconde prend la suite, et les nuages de l'une se font pendant que ceux de l'autre se
// défont.
uniform float vent_az = 0.0;      // où va le vent (rad, de +x vers +z)
uniform vec4 nappes = vec4(0.0);  // glissement (rad) et place de l'image qu'on voit, puis de celle qui vient
uniform float releve = 0.0;       // part de celle qui vient
uniform vec4 nuage_clair : source_color = vec4(1.0, 0.95, 0.86, 1.0);
uniform vec4 nuage_ombre : source_color = vec4(0.62, 0.68, 0.84, 1.0);
uniform vec4 nuage_chair : source_color = vec4(0.98, 0.92, 0.82, 1.0); // entre les deux

const float HAUT = 0.90; // élévation (rad) du haut de l'image
const float BAS = -0.05;

// L'image des nuages est petite : quatre lectures en quinconce lui font des
// bords ronds et doux, comme un pinceau mouillé, jamais des marches.
vec4 nuage_en(vec2 uv) {
#ifdef PE_SIMPLE
	return textureLod(nuages, uv, 0.0);
#else
	vec2 e = vec2(0.85, 0.35) / vec2(textureSize(nuages, 0));
	vec2 f = vec2(-e.y * 0.151, e.x * 6.6);
	return 0.25 * (textureLod(nuages, uv + e, 0.0) + textureLod(nuages, uv - e, 0.0)
		+ textureLod(nuages, uv + f, 0.0) + textureLod(nuages, uv - f, 0.0));
#endif
}

void sky() {
	vec3 d = EYEDIR;
	vec3 s = allure_soleil.xyz;
	float h = max(d.y, 0.0);
	vec3 c = mix(peint_bas.rgb, peint_haut.rgb, 1.0 - pow(1.0 - h, 3.2));
	float vers = max(dot(d, s), 0.0);
	float plat = max(dot(normalize(vec3(d.x, 0.0, d.z) + 0.0001), normalize(vec3(s.x, 0.0, s.z) + 0.0001)), 0.0);
	c = mix(c, peint_halo.rgb, clamp(pow(plat, 3.0) * exp(-h * 4.5) * 0.75 + pow(vers, 24.0) * 0.55, 0.0, 1.0) * peint_halo.a);
	c = mix(c, mix(peint_brume.rgb, peint_bas.rgb, 0.5), smoothstep(0.02, -0.06, d.y));
	if (!AT_CUBEMAP_PASS) {
		float nuit = allure_heure.z;
		if (nuit > 0.01) {
			// Étoiles : rares, rondes, de tailles inégales.
			vec3 a = abs(d);
			vec2 q = (a.y > max(a.x, a.z) ? d.xz / a.y : (a.x > a.z ? d.yz / a.x + 3.0 : d.xy / a.z + 7.0)) * 34.0;
			vec2 i = floor(q);
			float r = al_hash(i);
			vec2 o = vec2(al_hash(i + 7.1), al_hash(i + 3.7)) * 0.6 + 0.2;
			float taille = mix(0.030, 0.095, pow(fract(r * 57.0), 3.0));
			float e = step(0.80, r) * (1.0 - smoothstep(taille * 0.4, taille, distance(fract(q), o)));
			c += vec3(1.0, 0.95, 0.84) * e * nuit * smoothstep(0.02, 0.30, h) * (0.5 + 0.5 * fract(r * 91.0));
			// Lune : disque plein, halo large.
			c += vec3(0.95, 0.92, 0.80) * (smoothstep(0.99925, 0.99945, vers) + (pow(vers, 220.0) * 0.30 + pow(vers, 18.0) * 0.10)) * nuit * allure_soleil.w;
		}
		float jour = 1.0 - nuit;
		c += vec3(1.0, 0.86, 0.62) * (smoothstep(0.99905, 0.99935, vers) * 0.9 + pow(vers, 320.0) * 0.35) * jour * allure_soleil.w;
		float el = asin(clamp(d.y, -1.0, 1.0));
		if (nuages_la > 0.0 && el > BAS && el < HAUT) {
			float az = atan(d.z, d.x);
			float cote = sin(az - vent_az);
			vec2 uv = vec2((az + nappes.x * cote + nappes.y) / TAU, 1.0 - (el - BAS) / (HAUT - BAS));
			vec2 q = vec2(az * 16.0 / TAU, el * 3.4); // un nombre entier de tours : pas de couture
			vec2 flou = (vec2(textureLod(pinceau, q * 0.75, 0.0).r, textureLod(pinceau, q * 0.75 + 0.41, 0.0).r) - 0.5) * vec2(0.0085, 0.017)
				+ (vec2(textureLod(pinceau, q * 0.5 + 0.13, 0.0).a, textureLod(pinceau, q * 0.5 + 0.57, 0.0).a) - 0.5) * vec2(0.0026, 0.0065);
			vec4 n = nuage_en(uv + flou);
			if (releve > 0.0) {
				n = mix(n, nuage_en(vec2((az + nappes.z * cote + nappes.w) / TAU, uv.y) + flou), releve);
			}
			float bord = smoothstep(0.30, 0.70, n.a) * nuages_la;
			if (bord > 0.0) {
				vec3 droite = normalize(vec3(-d.z, 0.0, d.x));
				vec3 dessus = cross(d, droite);
				dessus *= sign(dessus.y + 0.0001);
				vec2 xy = n.rg * 2.0 - 1.0;
				vec3 nn = normalize(droite * xy.x + dessus * xy.y - d * sqrt(max(1.0 - dot(xy, xy), 0.05)));
				float grain = textureLod(pinceau, q * vec2(0.5, 1.0) + 0.3, 0.0).g - 0.5;
				float nl = dot(nn, normalize(s + vec3(0.0, 0.35, 0.0))) + (n.b - 0.36) * 0.62 + grain * 0.26;
				vec3 ombre = nuage_ombre.rgb;
				vec3 k = mix(ombre, nuage_chair.rgb, smoothstep(-0.42, 0.14, nl));
				k = mix(k, nuage_clair.rgb, smoothstep(0.16, 0.56, nl));
				// Vers le soleil : bord frangé de lumière.
				float frange = (1.0 - smoothstep(0.44, 0.78, n.a)) * pow(vers, 7.0);
				k += peint_halo.rgb * frange * 0.7 * peint_halo.a;
				// Bas du ciel : les nuages se fondent dans la brume.
				float loin = exp(-max(el, 0.0) * 9.0);
				k = mix(k, mix(peint_bas.rgb, peint_halo.rgb, pow(plat, 3.0) * peint_halo.a * 0.7), loin * 0.72);
				c = mix(c, k, bord * mix(0.96, 0.75, loin));
			}
		}
		if (peint_eau.a > 0.0) { // l'œil sous l'eau : là où le pays finit, encore de l'eau
			vec3 eau = peint_eau.rgb * mix(vec3(1.0), vec3(0.16, 0.40, 0.70), smoothstep(-3.0, 20.0, peint_eau.a - d.y * 15.0));
			c = mix(eau, c, smoothstep(0.02, 0.35, d.y));
		}
	}
	COLOR = c;
}
