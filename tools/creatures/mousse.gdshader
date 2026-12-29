shader_type spatial;
// Pierre moussue d'essai, peinte dans le repère du corps : sur un corps qui
// bouge, rien ne glisse. Rien n'est branché dans le jeu.
render_mode cull_disabled;
uniform vec3 pierre : source_color = vec3(0.66, 0.6, 0.52);
uniform vec3 mousse : source_color = vec3(0.5, 0.62, 0.27);
uniform float moussu = 1.0;
varying vec3 lieu;

float h(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5); }
float b(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { lieu = VERTEX; }
void fragment() {
	float n = b(lieu * 0.7) * 0.6 + b(lieu * 2.3) * 0.4;
	float m = smoothstep(0.42, 0.62, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y * 0.75 + n * 0.55 - 0.12) * moussu;
	vec3 p = pierre * (0.82 + 0.36 * b(lieu * vec3(0.9, 3.5, 0.9)));
	ALBEDO = mix(mix(p, mousse * (0.75 + 0.5 * b(lieu * 3.1)), m), COLOR.rgb, COLOR.a);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
