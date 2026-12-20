// Feuillage mid-poly : le terrain (terrain.gdshaderinc), plus l'effacement
// près du joueur, où des boules de feuillage le remplacent (SurfaceProps).
// Shader à part : le « discard » ne pèse que sur les feuilles (sur les GPU
// Apple, il coûte l'élimination précoce des faces cachées).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#define HIDE_NEAR
#include "res://client/midpoly/terrain.gdshaderinc"
