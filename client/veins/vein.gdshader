shader_type spatial;
// Veines d'un filon (allure de base) : couleur des sommets, et la nuit un reflet
// pâle et fixe, qui se lit de près seulement. COLOR.a : 1 sur l'or, 0 sur le
// liseré sombre et sur la roche, qui ne luisent pas.
render_mode cull_disabled;

uniform vec3 night_color : source_color = vec3(0.78, 0.86, 1.0);
uniform float night_glow = 0.2;
// Distance (blocs) où le reflet a disparu ; il est entier à la moitié.
uniform float night_reach = 14.0;
// 0 en plein jour, 1 la nuit (VeinField).
uniform float night = 0.0;

void vertex() {
	COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.95, 0.55, COLOR.a);
	float near = 1.0 - smoothstep(night_reach * 0.5, night_reach, length(VERTEX));
	EMISSION = night_color * (night_glow * night * near * COLOR.a);
}
