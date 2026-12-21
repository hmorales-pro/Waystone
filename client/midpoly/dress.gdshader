// Habillages mid-poly des pierres de chemin (réglage « dress » des blocs,
// client/midpoly/surface_props.gd et prop_meshes.gd), dessinés par MultiMesh,
// sans collision ni visée.
// - couleur des sommets : la pierre (socle clair, ardoise, cœur noir), en
//   linéaire ; alpha 1 pour ce qui luit quand elle est rallumée (dessus,
//   pointe des éclats) ;
// - INSTANCE_CUSTOM : rgb = couleur du signe (Blocks.mark_color, en
//   linéaire), a = code
//   (rang du signe dans la texture + 1) × 2 + 1 si le bloc brille ;
// - le signe (spirale éteinte, ou pleine avec ses rayons : une autre forme)
//   est peint sur les quatre côtés du bloc habillé (de y = 0 à 1, origine du
//   maillage au centre de son pied), lu dans `marks` (une tuile par signe) ;
// - allumage : l'habillage dont l'origine est `ignite_origin` ne luit que
//   jusqu'à la hauteur `ignite_progress` (0 à 1, de bas en haut).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D marks : filter_nearest, repeat_disable;
uniform float mark_count = 1.0;
uniform float glow_energy;
uniform float cap_glow;
uniform float top_height = 1.0;
uniform vec3 ignite_origin;
uniform float ignite_progress = 1.0;
uniform float roughness_value;
uniform float specular_value;

varying vec3 local_pos;
varying vec3 local_normal;
varying flat vec4 custom;
varying flat float igniting;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
	custom = INSTANCE_CUSTOM;
	igniting = distance(MODEL_MATRIX[3].xyz, ignite_origin) < 0.5 ? 1.0 : 0.0;
}

void fragment() {
	float code = floor(custom.a + 0.5);
	float lit = mod(code, 2.0);
	float mark_index = floor(code / 2.0) - 1.0;
	// Côté du bloc habillé : u de gauche à droite vu de dehors, v de haut en bas.
	vec3 n = normalize(local_normal);
	float u = abs(n.x) > abs(n.z) ? (n.x > 0.0 ? -local_pos.z : local_pos.z)
		: (n.z > 0.0 ? local_pos.x : -local_pos.x);
	vec2 uv = vec2(u + 0.5, 1.0 - local_pos.y);
	float on_side = step(abs(n.y), 0.5) * step(0.0, mark_index)
		* step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	float mark = on_side * textureLod(marks, vec2((max(mark_index, 0.0) + clamp(uv.x, 0.0, 1.0)) / mark_count,
		clamp(uv.y, 0.0, 1.0)), 0.0).r;
	float cap = COLOR.a * lit;
	float reveal = 1.0;
	if (igniting > 0.5) {
		reveal = step(clamp(local_pos.y / top_height, 0.0, 1.0), ignite_progress);
	}
	ALBEDO = mix(COLOR.rgb, custom.rgb, max(mark, cap));
	EMISSION = custom.rgb * lit * reveal * max(mark, cap * cap_glow) * glow_energy;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}
