// Repère de visée : ce que rien ne cache.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, fog_disabled, skip_vertex_transform;

#define PRESENCE 1.0
#include "res://client/target_marker.gdshaderinc"
