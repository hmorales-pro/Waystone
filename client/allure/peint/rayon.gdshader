// Rayon d'une pierre rallumée (client/waystone_beams.gd, même maillage, mêmes
// données d'instance) : une lueur miel qui monte et se fond dans la nuit, sans
// bord ni bout. Même distance, même largeur minimale que partout.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float intensity;
uniform float top_falloff;
uniform float edge_softness;
uniform float shimmer;
uniform float shimmer_speed;
uniform float shimmer_scale;
uniform float min_angle;

const float PHASE_STEP = 2.39996;

varying flat vec4 beam;
varying flat float phase;
varying float height_part;
varying vec3 monde;
varying flat vec4 pied; // axe (x, z), rayon montré, hauteur où la lueur se perd (part du maillage)
const float AMPLE = 3.6; // plus large que la colonne du jeu, et bien plus pâle
const float FORCE = 0.36;
// De près, elle se perd à une trentaine de blocs ; de loin, elle monte assez
// pour qu'on la voie par-dessus les collines.
const vec3 PORTEE = vec3(0.60, 24.0, 130.0); // par bloc de distance, au moins, au plus

void vertex() {
	beam = INSTANCE_CUSTOM;
	phase = float(INSTANCE_ID) * PHASE_STEP;
	height_part = UV.y;
	vec3 axis = (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
	float width = length(MODEL_MATRIX[0].xyz);
	float wanted = distance(axis, CAMERA_POSITION_WORLD) * min_angle;
	VERTEX.xz *= AMPLE * max(1.0, wanted / max(width, 0.0001));
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float portee = clamp(distance(axis.xz, CAMERA_POSITION_WORLD.xz) * PORTEE.x, PORTEE.y, PORTEE.z);
	pied = vec4(axis.xz, 0.5 * AMPLE * max(width, wanted), portee / max(length(MODEL_MATRIX[1].xyz), 0.001));
}

void fragment() {
	float h = clamp(height_part, 0.0, 1.0);
	float along = pow(1.0 - smoothstep(0.0, 1.0, h / pied.w), 1.25) * pow(1.0 - h, top_falloff);
	// Écart entre le regard et l'axe, à plat : la lueur est la plus forte au cœur
	// et s'éteint avant le bord du prisme, dont aucun pan ne se devine.
	vec2 vers = normalize(monde.xz - CAMERA_POSITION_WORLD.xz + vec2(0.0001, 0.0));
	vec2 axe = pied.xy - CAMERA_POSITION_WORLD.xz;
	float ecart = abs(vers.x * axe.y - vers.y * axe.x) / max(pied.z * 0.86, 0.0001);
	float facing = pow(clamp(1.0 - ecart * ecart, 0.0, 1.0), max(edge_softness, 1.0) * 2.4);
	float wave = 1.0 - shimmer + shimmer * sin(TIME * shimmer_speed + phase + height_part * shimmer_scale);
	// Du miel ; une part de la teinte propre à la pierre reste.
	ALBEDO = mix(vec3(1.0, 0.62, 0.24), beam.rgb, 0.18) * intensity * FORCE;
	ALPHA = clamp(beam.a * along * facing * wave, 0.0, 1.0);
}
