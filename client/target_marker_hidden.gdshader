// Repère de visée : les bords de la face visée que cachent les herbes, une boule
// de feuillage ou le chant d'un ouvrage, à peine marqués au travers ; pas ceux qui
// sont derrière le bloc lui-même.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, fog_disabled, skip_vertex_transform, depth_test_inverted;

#define PRESENCE 0.5
#define BEHIND
#include "res://client/target_marker.gdshaderinc"
