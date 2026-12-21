// L'aurore (client/aurora.gd) : voiles vert-turquoise et or, très hautes au
// nord, dessinées autour de la caméra. Additive, sans lumière ni brouillard,
// sans écriture de profondeur (le relief devant la cache quand même) ; valable
// en Compatibility (rien que des sinus du temps).
// - UV.x : 0 à 1 le long d'une voile ; UV.y : 0 en bas, 1 en haut ;
// - COLOR.r : rang de la voile (0 à 1), pour décaler ses vagues.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Force affichée (0 à 1 : heure, revoir, ciel), réglée à chaque image.
uniform float strength;
// Couleurs (linéaires) du bas et du haut, intensité.
uniform vec3 low_color;
uniform vec3 high_color;
uniform float intensity;
// Ondulation : vitesse, amplitude (rayon 1 : radians).
uniform float wave_speed;
uniform float wave_amount;
// Rais verticaux : nombre sur la largeur d'une voile, vitesse.
uniform float rays;
uniform float ray_speed;

// Vagues de l'ondulation (fréquences le long de la voile, décalage d'une
// voile à l'autre, part en hauteur), rais (seconde fréquence, décalages),
// bas adouci, effacement vers le haut, bords, passage à la couleur du haut.
const float WAVE_FREQ_1 = 9.0;
const float WAVE_FREQ_2 = 17.0;
const float WAVE_SPEED_2 = 1.7;
const float WAVE_PHASE_1 = 2.1;
const float WAVE_PHASE_2 = 5.3;
const float WAVE_LIFT = 0.3;
const float WAVE_BASE = 0.4;
const float RAY_FREQ_2 = 0.37;
const float RAY_SPEED_2 = 0.6;
const float RAY_PHASE = 3.0;
const float RAY_FLOOR = 0.55;
const float BOTTOM_SOFT = 0.12;
const float TOP_FALLOFF = 1.6;
const float SIDE_SOFT = 0.15;
const float HIGH_FROM = 0.25;

varying float along;
varying float up;
varying float curtain;

void vertex() {
	along = UV.x;
	up = UV.y;
	curtain = COLOR.r;
	// La voile ondule de côté et un peu en hauteur, plus fort en haut.
	float t = TIME * wave_speed;
	float w = sin(t + along * WAVE_FREQ_1 + curtain * WAVE_PHASE_1)
		+ 0.5 * sin(t * WAVE_SPEED_2 - along * WAVE_FREQ_2 + curtain * WAVE_PHASE_2);
	VERTEX.x += w * wave_amount * (WAVE_BASE + up);
	VERTEX.y += WAVE_LIFT * w * wave_amount * up;
}

void fragment() {
	float t = TIME * ray_speed;
	float r = sin(along * rays + t + curtain * RAY_PHASE) * sin(along * rays * RAY_FREQ_2 - t * RAY_SPEED_2 + curtain);
	float streak = RAY_FLOOR + (1.0 - RAY_FLOOR) * r;
	float bottom = smoothstep(0.0, BOTTOM_SOFT, up);
	float top = pow(clamp(1.0 - up, 0.0, 1.0), TOP_FALLOFF);
	float sides = smoothstep(0.0, SIDE_SOFT, along) * smoothstep(1.0, 1.0 - SIDE_SOFT, along);
	ALBEDO = mix(low_color, high_color, smoothstep(HIGH_FROM, 1.0, up)) * intensity;
	ALPHA = clamp(strength * streak * bottom * top * sides, 0.0, 1.0);
}
