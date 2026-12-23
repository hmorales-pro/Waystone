// Rayon d'une pierre rallumée (client/waystone_beams.gd, même maillage, mêmes
// données d'instance) : une colonne de lumière miel, très douce, qui fond vers
// le haut. Même force, même distance, même largeur minimale que partout.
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

void vertex() {
	beam = INSTANCE_CUSTOM;
	phase = float(INSTANCE_ID) * PHASE_STEP;
	height_part = UV.y;
	vec3 axis = (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
	float width = length(MODEL_MATRIX[0].xyz);
	float wanted = distance(axis, CAMERA_POSITION_WORLD) * min_angle;
	VERTEX.xz *= max(1.0, wanted / max(width, 0.0001));
}

void fragment() {
	float along = pow(clamp(1.0 - height_part, 0.0, 1.0), top_falloff);
	float facing = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), edge_softness * 1.5);
	float wave = 1.0 - shimmer + shimmer * sin(TIME * shimmer_speed + phase + height_part * shimmer_scale);
	// Du miel ; une part de la teinte propre à la pierre reste.
	ALBEDO = mix(vec3(1.0, 0.62, 0.24), beam.rgb, 0.18) * intensity * 0.85;
	ALPHA = clamp(beam.a * along * facing * wave, 0.0, 1.0);
}
