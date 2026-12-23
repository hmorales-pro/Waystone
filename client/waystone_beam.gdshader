// Lueurs rondes des pierres de chemin rallumées et de la Pierre-Mère embrasée
// (client/waystone_beams.gd), dans les deux styles : un carré tourné vers la
// caméra, additif, sans lumière ni brouillard (visible de loin), sans écriture de
// profondeur (le relief devant la cache quand même).
// - INSTANCE_CUSTOM : rgb = couleur, a = force (jour et nuit, distance, effacée
//   près de la caméra) ;
// - taille de l'instance : diamètre ; au loin, au moins min_angle radians (sinon
//   plus fine que quelques pixels, elle se perdrait).
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float intensity;
// Part du diamètre du cœur, et sa force ; le halo s'efface en halo_falloff.
uniform float core;
uniform float core_strength;
uniform float halo_falloff;
uniform float shimmer;
uniform float shimmer_speed;
uniform float min_angle;
// Avancée vers la caméra (blocs) : la pierre ne coupe pas sa lueur.
uniform float forward;

// Décalage du souffle d'une lueur à l'autre (angle d'or).
const float PHASE_STEP = 2.39996;

varying flat vec4 glow;
varying flat float phase;

void vertex() {
	glow = INSTANCE_CUSTOM;
	phase = float(INSTANCE_ID) * PHASE_STEP;
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float away = length(center);
	float size = max(length(MODEL_MATRIX[0].xyz), away * min_angle);
	center *= 1.0 - min(forward, away * 0.5) / max(away, 0.0001);
	VERTEX = center + vec3(VERTEX.xy * size, 0.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float halo = pow(clamp(1.0 - r, 0.0, 1.0), halo_falloff);
	float heart = core_strength * (1.0 - smoothstep(core * 0.4, core, r));
	float wave = 1.0 - shimmer + shimmer * sin(TIME * shimmer_speed + phase);
	ALBEDO = glow.rgb * intensity;
	ALPHA = clamp(glow.a * (halo + heart) * wave, 0.0, 1.0);
}
