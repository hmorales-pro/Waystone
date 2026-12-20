// Terrain « mid-poly » (jalon 7, approche C) : les blocs gardent leur forme,
// le shader leur donne une peinture plus douce.
// - couleur de base : la tuile de l'atlas du style (aplats sans grain ;
//   motifs nets des blocs fabriqués : planches, briques, établi, lanterne…) ;
// - minerai : pierres à facettes dessinées ici (pas en pixels) ;
// - variations de couleur peintes dans l'espace du monde (taches larges et
//   fines, projection triplanaire) : plus de grille de pixels ;
// - côtés d'herbe : la bordure d'herbe ondule et déborde sur la terre ;
// - roche : strates horizontales ;
// - biseau simulé (normale inclinée près des arêtes du bloc) pour les blocs
//   construits ; les arêtes du relief sont soulignées à l'écran (edge_overlay).
// Rien ici ne change une règle : forme, collisions et visée restent des blocs.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://client/midpoly/terrain.gdshaderinc"
