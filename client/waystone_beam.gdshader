// Rayons des pierres de chemin rallumées et de la Pierre-Mère embrasée
// (client/waystone_beams.gd), dans les deux styles : prisme vertical ouvert,
// additif, sans lumière ni brouillard (visible de loin), sans écriture de
// profondeur (le relief devant le cache quand même).
// - INSTANCE_CUSTOM : rgb = couleur, a = force (jour et nuit, distance,
//   effacé autour d'une caméra dans sa colonne) ;
// - UV.y : 0 au pied, 1 en haut (le rayon s'efface en montant).
// Au loin, le rayon garde une largeur apparente d'au moins min_angle radians
// (sinon plus fin qu'un pixel, il clignoterait).
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float intensity;
uniform float top_falloff;
uniform float edge_softness;
uniform float shimmer;
uniform float shimmer_speed;
uniform float shimmer_scale;
uniform float min_angle;

// Décalage du scintillement d'un rayon à l'autre (angle d'or).
const float PHASE_STEP = 2.39996;

varying flat vec4 beam;
varying flat float phase;
varying float height_part;

void vertex() {
	beam = INSTANCE_CUSTOM;
	phase = float(INSTANCE_ID) * PHASE_STEP;
	height_part = UV.y;
	// Point de l'axe à la hauteur du sommet : sa distance à la caméra donne
	// la largeur minimale (le prisme a un rayon de 0,5 avant mise à l'échelle).
	vec3 axis = (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
	float width = length(MODEL_MATRIX[0].xyz);
	float wanted = distance(axis, CAMERA_POSITION_WORLD) * min_angle;
	VERTEX.xz *= max(1.0, wanted / max(width, 0.0001));
}

void fragment() {
	float along = pow(clamp(1.0 - height_part, 0.0, 1.0), top_falloff);
	float facing = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), edge_softness);
	float wave = 1.0 - shimmer + shimmer * sin(TIME * shimmer_speed + phase + height_part * shimmer_scale);
	ALBEDO = beam.rgb * intensity;
	ALPHA = clamp(beam.a * along * facing * wave, 0.0, 1.0);
}
