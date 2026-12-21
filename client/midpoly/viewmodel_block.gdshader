// Bloc tenu en vue subjective (FirstPersonArms) dans le style mid-poly : la
// peinture du terrain (terrain.gdshaderinc, motif attaché au maillage), la
// lumière de la vue subjective (viewmodel_light : sans ombres reçues, soleil
// coupé si un bloc le cache au joueur), dessiné plein dans la passe
// transparente comme le bras.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled, depth_draw_always;

#define VIEWMODEL
#include "res://client/avatar/viewmodel_light.gdshaderinc"
#include "res://client/midpoly/terrain.gdshaderinc"
