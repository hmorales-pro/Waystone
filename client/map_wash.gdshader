shader_type canvas_item;
// Le pays de la carte (MapView.build_image) à l'aquarelle : des bords qui tremblent,
// le pigment qui s'amasse au rivage, un trait de plume, deux rides dans l'eau, et la
// mer qui se perd dans le papier avant le bord de la feuille.
// TEXTURE : couleur du sol ; alpha : hauteur, 0,5 au niveau de la mer.
uniform vec3 paper : source_color = vec3(0.98, 0.94, 0.86);
uniform vec3 ink : source_color = vec3(0.25, 0.18, 0.13);
uniform vec3 shallow : source_color = vec3(0.39, 0.71, 0.74);
uniform vec3 deep : source_color = vec3(0.17, 0.36, 0.53);
uniform float wash = 0.2; // part du papier dans les couleurs du sol
uniform float shake = 2.4; // tremblé des bords, en points de l'image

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

float cloud(vec2 p) {
	return noise(p) * 0.6 + noise(p * 2.3 + 17.0) * 0.4;
}

void fragment() {
	vec2 points = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = UV * points;
	vec2 q = p + (vec2(cloud(p * 0.13), cloud(p * 0.13 + 41.0)) - 0.5) * shake;
	float height = 0.0;
	float weight = 0.0;
	vec4 land = vec4(0.0); // couleur du sol, et ce qu'il y en a
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			ivec2 at = clamp(ivec2(floor(q)) + ivec2(x, y), ivec2(0), ivec2(points) - 1);
			vec4 t = texelFetch(TEXTURE, at, 0);
			vec2 d = vec2(at) + 0.5 - q;
			float k = exp(-dot(d, d) * 0.9);
			height += t.a * k;
			weight += k;
			land += vec4(t.rgb, 1.0) * k * step(0.5, t.a);
		}
	}
	height /= weight;
	float line = height - 0.5;
	float px = max(fwidth(line), 0.0001);
	float mottle = cloud(p * 0.045);
	float grain = noise(p * 1.7);
	vec3 c;
	float a = 1.0;
	if (line >= 0.0) {
		c = land.a > 0.0 ? land.rgb / land.a : paper;
		c = mix(c, paper, wash + (mottle - 0.5) * 0.30);
		c *= 0.97 + (grain - 0.5) * 0.07;
		c *= mix(0.88, 1.0, smoothstep(0.0, 0.022, line)); // le pigment au rivage
	} else {
		float depth = -line * 2.0;
		vec3 blue = mix(shallow, deep, smoothstep(0.05, 0.75, depth) * 0.55);
		float strength = mix(0.62, 0.30, smoothstep(0.0, 0.45, depth)) + (mottle - 0.5) * 0.22 + (grain - 0.5) * 0.04;
		c = mix(paper, blue, clamp(strength, 0.0, 1.0));
		for (int i = 0; i < 2; i++) { // les rides du rivage
			float ripple = 1.0 - smoothstep(0.4, 1.3, abs(line + 0.030 + float(i) * 0.045) / px);
			c = mix(c, blue * 0.72, ripple * (0.42 - float(i) * 0.20) * smoothstep(0.35, 0.55, cloud(p * 0.09 + float(i) * 7.0)));
		}
		vec2 edge = min(UV, 1.0 - UV);
		a = smoothstep(0.004, 0.050, min(edge.x, edge.y) + (cloud(p * 0.05 + 9.0) - 0.5) * 0.045);
	}
	// La plume appuie sur la côte, là où l'eau devient profonde, et effleure les mares.
	float coast = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 way = vec2(cos(float(i) * 0.785), sin(float(i) * 0.785)) * 7.0;
		coast = max(coast, 1.0 - smoothstep(0.42, 0.455, texelFetch(TEXTURE, clamp(ivec2(p + way), ivec2(0), ivec2(points) - 1), 0).a));
	}
	float stroke = 1.0 - smoothstep(0.55, 1.25 + noise(p * 0.21) * 0.7, abs(line) / px);
	c = mix(c, ink, stroke * mix(0.16, 0.72, coast));
	COLOR = vec4(c, a);
}
