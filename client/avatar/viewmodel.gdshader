// Bras en vue subjective (FirstPersonArms) : couleurs des sommets (sRGB),
// éclairé par la scène comme le monde autour du joueur (viewmodel_light).
// Dessiné dans la passe transparente (alpha 1, donc plein) : hors du
// prépassage de profondeur, il n'entre pas dans l'occlusion ambiante d'écran
// (SSAO), qui dessinerait un halo sombre autour de la main près d'un mur ; il
// écrit quand même sa profondeur (ses faces se cachent les unes les autres).
shader_type spatial;
render_mode shadows_disabled, depth_draw_always, cull_back;

#include "res://client/avatar/viewmodel_light.gdshaderinc"

uniform float roughness_value = 0.85;

void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
	ROUGHNESS = roughness_value;
	AO = sky_visibility;
	AO_LIGHT_AFFECT = 0.0;
	ALPHA = 1.0;
}
