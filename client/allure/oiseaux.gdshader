// Vol d'oiseaux au loin : des « V » qui battent des ailes et tournent autour du
// nœud. UV2 : x rang (0 à 1), y aile (0 corps, 1 pointe).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 teinte : source_color = vec3(0.20, 0.22, 0.28);
uniform float rayon = 22.0;
uniform float vitesse = 0.10;

void vertex() {
	float k = UV2.x;
	float a = TIME * vitesse + k * 1.1;
	float r = rayon * (0.8 + 0.4 * fract(k * 7.3));
	vec3 v = VERTEX;
	v.y += sin(TIME * (5.0 + k * 2.0) + k * 20.0) * UV2.y * 0.42;
	mat3 cap = mat3(vec3(cos(a), 0.0, sin(a)), vec3(0.0, 1.0, 0.0), vec3(-sin(a), 0.0, cos(a)));
	VERTEX = cap * v + vec3(cos(a) * r, sin(a * 1.7 + k * 9.0) * 1.6 + k * 4.0, sin(a) * r);
}

void fragment() {
	ALBEDO = teinte;
}
