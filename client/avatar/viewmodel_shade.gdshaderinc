// Ce que le bras en vue subjective reçoit (FirstPersonArms), quelle que soit sa
// matière.
//
// Collé à l'œil (mis à l'échelle autour de lui), il ne peut pas recevoir les
// ombres de la scène : il serait dans celle de la tête de son propre Passeur.
// Il reçoit donc toutes ses lumières sans ombre, et c'est le jeu qui lui dit ce
// que le monde reçoit autour du joueur (Player.light_exposure) :
// - sun_visibility : 0 si un bloc cache le soleil à l'œil : la lumière du soleil
//   (et elle seule, la lune ne fait pas d'ombre) est coupée ;
// - sky_visibility : moins de 1 sous un toit, une voûte, des feuilles :
//   l'ambiance du ciel baisse ;
// - held_shadow (la main) : l'ombre douce de ce qu'elle tient. held_from_model
//   va du repère de la main à celui de l'objet, un cube de côté 1 centré en 0.
// COLOR.a sous 0,5 : la face luit (Sculpt.GLOW).

uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0); // vers le soleil (monde, unitaire)
uniform float sun_visibility : hint_range(0.0, 1.0) = 1.0;
uniform float sky_visibility : hint_range(0.0, 1.0) = 1.0;
uniform mat4 held_from_model = mat4(1.0);
uniform float held_shadow : hint_range(0.0, 1.0) = 0.0;

varying vec3 held_origin;
varying vec3 held_ray;
varying float held_shade;

// Une lumière directionnelle est le soleil si elle vient de sa direction
// (cosinus de l'écart toléré).
const float SUN_MATCH = 0.999;

// À écrire dans vertex() (une fonction n'écrit pas dans un « varying »).
#define VIEW_VERTEX held_origin = (held_from_model * vec4(VERTEX, 1.0)).xyz; \
	held_ray = (held_from_model * vec4(inverse(mat3(MODEL_MATRIX)) * sun_direction, 0.0)).xyz;

// Part du soleil cachée par l'objet tenu : le rayon passe près de son cœur.
float held_cover() {
	vec3 d = normalize(held_ray);
	float ahead = -dot(held_origin, d);
	return held_shadow * smoothstep(0.0, 0.2, ahead) * smoothstep(0.52, 0.28, length(held_origin + d * ahead));
}

// Part reçue d'une lumière directionnelle venant de `l` (monde).
float sun_share(vec3 l) {
	return dot(l, sun_direction) > SUN_MATCH ? sun_visibility * (1.0 - held_shade) : 1.0;
}
