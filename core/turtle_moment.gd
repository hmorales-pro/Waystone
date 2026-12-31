class_name TurtleMoment
extends RefCounted
## Où en est la tortue-île à un instant : ce que son itinéraire dit à qui la dessine, la porte
## ou l'arrête. Des valeurs, rien d'autre.

## Son repère : origine à la ligne d'eau, au milieu du corps ; -z vers la tête.
var place := Transform3D.IDENTITY
## 0 : un îlot endormi ; 1 : réveillée, la tête dehors.
var awake := 0.0
## 0 : à l'arrêt ; 1 : à sa vitesse.
var swim := 0.0
## Blocs parcourus depuis toujours : ce qui bat la mesure de ses nageoires.
var way := 0.0
## Nageoire tendue en quai : -1 la gauche (-x), 1 la droite, 0 aucune ; et combien (1 : posée).
var side := 0
var quay := 0.0
## Elle porte : une fois posée, puis tant qu'elle n'est pas rentrée de moitié. Qui y redescend
## quand elle commence à peine à la rentrer n'est pas mis à l'eau : elle la retend sous lui.
var bears := false
## (blocs derrière elle) -> [Vector3, cap] : par où elle est passée. Vide : elle n'a pas bougé.
var trail := Callable()
