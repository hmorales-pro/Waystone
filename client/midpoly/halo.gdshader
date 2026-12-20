// Halo des blocs qui éclairent (lanterne, feu de camp), style mid-poly
// (jalon 7, idée du prototype B) : disque lumineux, toujours face à la
// caméra, avancé vers elle (sinon le bloc lui-même le cacherait à moitié),
// ajouté à l'image. Couleur et force par halo (paramètres d'instance) :
// BlockLights l'allume la nuit avec la lumière du bloc. Purement visuel.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

// Diamètre du disque (blocs), avancée vers la caméra (blocs), courbe de
// la décroissance du centre au bord.
uniform float halo_size;
uniform float halo_forward;
uniform float halo_falloff;
instance uniform vec3 halo_color : source_color = vec3(1.0);
instance uniform float halo_strength = 0.0;

void vertex() {
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 v = center + vec3(VERTEX.xy * halo_size, 0.0);
	// Vers la caméra (qui regarde vers -z), sans la dépasser.
	v.z += min(halo_forward, max(-center.z - 0.1, 0.0));
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), halo_falloff) * halo_strength;
	ALBEDO = halo_color;
	ALPHA = clamp(a, 0.0, 1.0);
}
