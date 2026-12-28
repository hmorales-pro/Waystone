// Halo des blocs qui éclairent (lanterne, feu de camp), style mid-poly
// (jalon 7, idée du prototype B) : disque lumineux, toujours face à la
// caméra, avancé vers elle (sinon le bloc lui-même le cacherait à moitié),
// ajouté à l'image. Couleur et force par halo (paramètres d'instance) :
// BlockLights l'allume la nuit avec la lumière du bloc. Celui d'une pierre de chemin s'efface
// de près : sinon, à son pied, il voilerait tout le pays. Purement visuel.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

// Diamètre du disque (blocs), courbe de la décroissance du centre au bord.
uniform float halo_size;
uniform float halo_falloff;
instance uniform vec3 halo_color : source_color = vec3(1.0);
instance uniform float halo_strength = 0.0;
// Avancée vers la caméra (blocs), et distances où il est éteint, puis entier (0, 0 : partout).
instance uniform float halo_forward = 0.0;
instance uniform vec2 halo_near = vec2(0.0);

varying flat float part;

void vertex() {
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	part = halo_near.y > 0.0 ? smoothstep(halo_near.x, halo_near.y, length(center)) : 1.0;
	// Droit vers l'œil, sans le dépasser : à l'écran, il reste sur son bloc, même loin du
	// milieu de l'image.
	center *= 1.0 - min(halo_forward / max(length(center), 0.001), 0.9);
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy * halo_size, 0.0), 1.0);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), halo_falloff) * halo_strength * part;
	ALBEDO = halo_color;
	ALPHA = clamp(a, 0.0, 1.0);
}
