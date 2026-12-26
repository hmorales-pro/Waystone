// Un arbre peint qui tombe, et dont les feuilles s'envolent.
shader_type spatial;
render_mode specular_disabled, world_vertex_coords, cull_disabled;
#define PE_CHUTE
#include "res://client/allure/peint/arbre.gdshaderinc"
