// Éléments décoratifs (touffes d'herbe, fougères, roseaux, cailloux, boules de
// feuillage) dessinés par MultiMesh. Ils ne touchent ni aux collisions ni à
// la visée : purement visuels.
// - couleur : couleur des sommets, teintée comme le terrain (mêmes grandes
//   taches de bruit) et par instance (INSTANCE_CUSTOM.rgb, a = luminosité) ;
// - UV.x : souplesse au vent (0 au pied, 1 à la pointe) ;
// - UV.y : 1 pour les pétales, qui prennent la couleur de l'instance ;
// - COLOR.a : 1 pour la végétation (normales vers le haut, teinte des
//   taches), 0 pour le bois des troncs (vraies normales, couleur gardée).
shader_type spatial;
// world_vertex_coords : VERTEX et NORMAL arrivent en espace monde dans
// vertex() (aucune inversion de matrice par sommet, ombres comprises).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

uniform sampler2D variation_noise : filter_linear_mipmap, repeat_enable;
uniform float large_scale;
uniform float hue_variation;
uniform vec3 warm_tint : source_color;
uniform vec3 cool_tint : source_color;
uniform float sway_amount;
uniform float sway_speed;
uniform float sway_scale;
uniform float roughness_value;
uniform float specular_value;
// Feuillage plat (brins) : normales tournées vers le haut, comme le sol
// (sinon le dos des brins paraît noir).
uniform float up_normal_blend;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = dot(origin.xz, vec2(sway_scale, sway_scale * 1.3));
	vec2 wind = vec2(sin(TIME * sway_speed + phase), cos(TIME * sway_speed * 0.77 + phase * 1.7)) * sway_amount;
	VERTEX.xz += wind * UV.x * UV.x;
	float plant = COLOR.a;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), up_normal_blend * plant));

	float large = texture(variation_noise, origin.xz * large_scale + origin.y * large_scale * 0.5).r;
	vec3 tint = mix(cool_tint, warm_tint, smoothstep(0.3, 0.7, large));
	vec3 col = mix(COLOR.rgb, COLOR.rgb * tint * 2.0, hue_variation * plant) * INSTANCE_CUSTOM.a;
	COLOR.rgb = mix(col, INSTANCE_CUSTOM.rgb, UV.y);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}
