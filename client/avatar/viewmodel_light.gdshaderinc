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
//   l'ambiance du ciel baisse (occlusion ambiante), comme dans une grotte.
// Éclairage diffus de Lambert (mêmes unités que celui du moteur : couleur de
// la lumière × π, divisée par π) et un reflet doux.

// Direction vers le soleil (repère du monde, unitaire).
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform float sun_visibility : hint_range(0.0, 1.0) = 1.0;
uniform float sky_visibility : hint_range(0.0, 1.0) = 1.0;
uniform float specular_strength = 0.12;

// Une lumière directionnelle est le soleil si elle vient de sa direction
// (cosinus de l'écart toléré).
const float SUN_MATCH = 0.999;
const float SPECULAR_POWER = 24.0;

void light() {
	float vis = 1.0;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 lw = normalize((INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz);
		if (dot(lw, sun_direction) > SUN_MATCH) {
			vis = sun_visibility;
		}
	}
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 lit = vis * ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += ndl * lit;
	vec3 h = normalize(VIEW + LIGHT);
	SPECULAR_LIGHT += pow(clamp(dot(NORMAL, h), 0.0, 1.0), SPECULAR_POWER) * ndl * lit * specular_strength;
}
