shader_type canvas_item;
// Un petit paysage à l'aquarelle (RegionSketch) : le pigment granule, les bords se
// perdent dans le papier, et la couleur gagne de gauche à droite (`drawn`).
uniform vec2 sheet = vec2(1.0); // taille du dessin (px)
uniform float drawn = 1.0; // part déjà peinte, de gauche à droite
uniform float bare = 0.0; // ce qui se voit d'un trait avant la peinture
varying vec2 at;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 uv = at / sheet;
	float cloud = noise(at * 0.021) * 0.65 + noise(at * 0.06 + 7.0) * 0.35;
	vec2 edge = min(uv, 1.0 - uv) * sheet / sheet.y;
	float torn = min(edge.x * 0.75, edge.y) + (cloud - 0.5) * 0.13;
	float a = smoothstep(0.015, 0.105, torn);
	float front = drawn * 1.24 - 0.12;
	float done = 1.0 - smoothstep(front - 0.10, front + 0.02, uv.x + (cloud - 0.5) * 0.16);
	COLOR.rgb *= 0.965 + 0.07 * noise(at * 0.9);
	COLOR.a *= a * mix(bare, 1.0, done) * (0.90 + 0.14 * cloud);
}
