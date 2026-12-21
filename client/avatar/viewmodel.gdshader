// Bras en vue subjective (FirstPersonArms) : couleurs des sommets (sRGB),
// éclairé par la scène comme le monde autour du joueur (viewmodel_light),
// avec la rugosité, le spéculaire et le liseré du matériau du Passeur
// (réglés par FirstPersonArms d'après PasseurMesh.material).
// Dessiné dans la passe transparente (alpha 1, donc plein) : hors du
// prépassage de profondeur, il n'entre pas dans l'occlusion ambiante d'écran
// (SSAO), qui dessinerait un halo sombre autour de la main près d'un mur ; il
// écrit quand même sa profondeur (ses faces se cachent les unes les autres).
shader_type spatial;
render_mode shadows_disabled, depth_draw_always, cull_back;

#define HELD_SHADOW
#include "res://client/avatar/viewmodel_light.gdshaderinc"

uniform float roughness_value = 0.85;
// Ombre du bloc tenu sur la main (le bras ne reçoit pas les ombres de la
// scène ; le Passeur, si) : du repère du maillage à celui du bloc (cube de
// 0 à 1), et 1 si un bloc est tenu (matériau de la main seulement).
uniform mat4 held_from_model = mat4(1.0);
uniform float held_shadow = 0.0;
varying vec3 held_origin;
varying vec3 held_ray;

void vertex() {
	held_origin = (held_from_model * vec4(VERTEX, 1.0)).xyz;
	vec3 sun_model = inverse(mat3(MODEL_MATRIX)) * sun_direction;
	held_ray = (held_from_model * vec4(sun_model, 0.0)).xyz;
}

// 1 si le rayon de `o` dans la direction `d` traverse le cube [0, 1]³.
float crosses_unit_cube(vec3 o, vec3 d) {
	vec3 inv = 1.0 / mix(d, vec3(1e-6), lessThan(abs(d), vec3(1e-6)));
	vec3 t0 = (vec3(0.0) - o) * inv;
	vec3 t1 = (vec3(1.0) - o) * inv;
	vec3 tmin = min(t0, t1);
	vec3 tmax = max(t0, t1);
	float enter = max(max(tmin.x, tmin.y), tmin.z);
	float leave = min(min(tmax.x, tmax.y), tmax.z);
	return (leave > max(enter, 0.0)) ? 1.0 : 0.0;
}

void fragment() {
	held_shade = held_shadow * crosses_unit_cube(held_origin, held_ray);
	vec3 c = COLOR.rgb;
	ALBEDO = mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
	ROUGHNESS = roughness_value;
	SPECULAR = view_specular;
	AO = sky_visibility;
	AO_LIGHT_AFFECT = 0.0;
	ALPHA = 1.0;
}
