// Lumière de la vue subjective (bras et bloc tenu : FirstPersonArms).
//
// Le bras est collé à l'œil (mis à l'échelle autour de lui) : il ne peut pas
// recevoir les ombres de la scène, il serait dans celle de la tête de son
// propre Passeur. Il reçoit donc toutes les lumières de la scène (soleil,
// lune, lanternes, ambiance), sans ombre, et c'est le jeu qui lui dit ce que
// le monde reçoit autour du joueur :
// - sun_visibility : 0 si un bloc cache le soleil à l'œil (rayon vers le
//   soleil, Player.light_exposure) : la lumière du soleil (et elle seule, la
//   lune ne fait pas d'ombre) est alors coupée, comme sur le sol à l'ombre ;
// - sky_visibility : moins de 1 sous un toit, une voûte, des feuilles :
//   l'ambiance du ciel baisse (occlusion ambiante), comme dans une grotte ;
// - HELD_SHADOW (main) : held_shade, l'ombre du bloc tenu sur la main.
// Le reste est le calcul du moteur pour un matériau ordinaire (Burley pour
// le diffus, GGX pour le reflet, liseré « rim ») : le bras et le bloc tenu
// ont, dans la même lumière, la couleur du Passeur vu en troisième personne
// et du bloc posé dans le monde (mêmes rugosité, spéculaire et liseré que
// leurs matériaux : FirstPersonArms, MidPolyStyle.viewmodel_copy).

// Direction vers le soleil (repère du monde, unitaire).
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform float sun_visibility : hint_range(0.0, 1.0) = 1.0;
uniform float sky_visibility : hint_range(0.0, 1.0) = 1.0;
// Spéculaire (SPECULAR du matériau d'origine : réflectance 0,16 × s²) et
// liseré (rim, rim_tint : 0 sans liseré).
uniform float view_specular : hint_range(0.0, 1.0) = 0.5;
uniform float view_rim : hint_range(0.0, 1.0) = 0.0;
uniform float view_rim_tint : hint_range(0.0, 1.0) = 0.0;

// Une lumière directionnelle est le soleil si elle vient de sa direction
// (cosinus de l'écart toléré).
const float SUN_MATCH = 0.999;

#ifdef HELD_SHADOW
// Part du soleil cachée par le bloc tenu (écrite par fragment()).
varying float held_shade;
#endif

float schlick_weight(float u) {
	float m = clamp(1.0 - u, 0.0, 1.0);
	float m2 = m * m;
	return m2 * m2 * m;
}

void light() {
	float vis = 1.0;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 lw = normalize((INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz);
		if (dot(lw, sun_direction) > SUN_MATCH) {
			vis = sun_visibility;
#ifdef HELD_SHADOW
			vis *= 1.0 - held_shade;
#endif
		}
	}
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float ndv = max(dot(NORMAL, VIEW), 1e-4);
	vec3 h = normalize(VIEW + LIGHT);
	float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float ldh = clamp(dot(LIGHT, h), 0.0, 1.0);
	vec3 lit = vis * ATTENUATION * LIGHT_COLOR;
	// Diffus de Burley (celui du moteur par défaut).
	float fd90_minus_1 = 2.0 * ldh * ldh * ROUGHNESS - 0.5;
	float fdv = 1.0 + fd90_minus_1 * schlick_weight(ndv);
	float fdl = 1.0 + fd90_minus_1 * schlick_weight(ndl);
	DIFFUSE_LIGHT += lit * (fdv * fdl * ndl / PI);
	// Liseré : comme le moteur, ni ombre ni angle de la lumière.
	float rim_light = pow(max(1e-4, 1.0 - ndv), max(0.0, (1.0 - ROUGHNESS) * 16.0));
	DIFFUSE_LIGHT += rim_light * view_rim * mix(vec3(1.0), ALBEDO, view_rim_tint) * LIGHT_COLOR;
	// Reflet GGX (Schlick, Smith corrélé), diélectrique.
	float a = ROUGHNESS * ROUGHNESS;
	float k = a / (1.0 - ndh * ndh + ndh * a * ndh * a);
	float d = k * k / PI;
	float g = 0.5 / mix(2.0 * ndl * ndv, ndl + ndv, a);
	float f0 = 0.16 * view_specular * view_specular;
	float f90 = clamp(f0 * 49.5, 0.0, 1.0);
	float f = f0 + (f90 - f0) * schlick_weight(ldh);
	SPECULAR_LIGHT += lit * (d * g * f * ndl * SPECULAR_AMOUNT);
}
