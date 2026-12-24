// La voile d'un radeau dans l'allure de base et sur les cubes. Voir voile.gdshaderinc.
// COLOR : sRGB (bois, cordage, fanion).
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://client/allure/voile.gdshaderinc"
uniform vec3 laine : source_color = vec3(0.95, 0.90, 0.80);
uniform vec3 bande : source_color = vec3(0.72, 0.38, 0.29);
uniform vec3 filet : source_color = vec3(0.92, 0.79, 0.56);
varying float sorte;
varying float large;

void vertex() {
	sorte = UV2.x;
	large = UV2.y;
	vo_sommet(VERTEX, NORMAL, UV, UV2, COLOR.a);
}

void fragment() {
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	if (sorte > 1.5 && sorte < 2.5) {
		c = vo_laine(laine, bande, filet, UV, large, 1.0);
		BACKLIGHT = c * 0.35;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
