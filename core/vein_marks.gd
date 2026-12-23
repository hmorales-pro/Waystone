class_name VeinMarks
extends RefCounted
## Dessin des veines d'un filon : la seule définition, pour les rochers
## (client), pour le trait de la carte et pour les outils. Logique pure.
##
## Une règle, la même pour les trois aspects : la veine pousse **comme des
## racines**. Ses brins s'écartent en s'éloignant de la pierre ; ils se rejoignent,
## plus gros, du côté de la source. Plus on approche, plus il y a de brins ; le
## sens apparent ne change jamais. Ils se rejoignent près du bout : une longue
## tige suivie d'une fourche se lirait à l'envers, comme un trident.
## Des brins montent de chaque flanc : à hauteur d'œil, le dessus d'un rocher ne
## se voit presque pas, et la jonction doit se lire de tous les côtés.
##
## Repère : x vers la source, de -1 (l'arrière du rocher) à 1 (le bord où la
## veine plonge dans le sol) ; y en travers, de -1 à 1 (au pied d'un flanc).
## Un brin est une suite de Vector3(x, y, demi-largeur), dans l'ordre où l'on va
## vers la source. Le premier brin est le tronc : lui seul atteint x = 1.

## Aspect (VeinSites.Form) -> ses brins : 3, 5 ou 7.
const STRANDS := {
	VeinSites.Form.THIN: [
		[Vector3(-0.8, 0.05, 0.034), Vector3(-0.42, -0.05, 0.048), Vector3(-0.02, 0.04, 0.062),
			Vector3(0.36, -0.03, 0.078), Vector3(0.66, 0.03, 0.090), Vector3(1.0, 0.0, 0.096)],
		[Vector3(-0.92, -0.94, 0.036), Vector3(-0.42, -0.62, 0.044), Vector3(0.0, -0.3, 0.052),
			Vector3(0.36, -0.03, 0.060)],
		[Vector3(-0.66, 0.96, 0.036), Vector3(-0.14, 0.64, 0.044), Vector3(0.3, 0.32, 0.052),
			Vector3(0.66, 0.03, 0.060)],
	],
	VeinSites.Form.FORK: [
		[Vector3(-0.92, -0.05, 0.040), Vector3(-0.52, 0.04, 0.062), Vector3(-0.12, -0.04, 0.086),
			Vector3(0.26, 0.04, 0.112), Vector3(0.62, -0.02, 0.134), Vector3(1.0, 0.0, 0.144)],
		[Vector3(-0.96, 0.6, 0.040), Vector3(-0.56, 0.32, 0.055), Vector3(-0.12, -0.04, 0.070)],
		[Vector3(-0.94, -0.92, 0.040), Vector3(-0.48, -0.62, 0.050), Vector3(-0.08, -0.3, 0.060),
			Vector3(0.26, 0.04, 0.070)],
		[Vector3(-0.66, 0.96, 0.040), Vector3(-0.14, 0.64, 0.050), Vector3(0.28, 0.32, 0.060),
			Vector3(0.62, -0.02, 0.070)],
		[Vector3(-0.46, -0.97, 0.040), Vector3(0.0, -0.66, 0.050), Vector3(0.36, -0.32, 0.060),
			Vector3(0.62, -0.02, 0.070)],
	],
	VeinSites.Form.RICH: [
		[Vector3(-0.94, 0.04, 0.050), Vector3(-0.62, -0.04, 0.080), Vector3(-0.26, 0.04, 0.114),
			Vector3(0.08, -0.03, 0.146), Vector3(0.4, 0.03, 0.176), Vector3(0.7, -0.01, 0.204), Vector3(1.0, 0.0, 0.216)],
		[Vector3(-0.98, -0.5, 0.042), Vector3(-0.64, -0.28, 0.062), Vector3(-0.26, 0.04, 0.082)],
		[Vector3(-0.92, 0.84, 0.042), Vector3(-0.52, 0.54, 0.055), Vector3(-0.18, 0.26, 0.069),
			Vector3(0.08, -0.03, 0.082)],
		[Vector3(-0.84, -0.95, 0.042), Vector3(-0.38, -0.66, 0.055), Vector3(0.04, -0.34, 0.069),
			Vector3(0.4, 0.03, 0.082)],
		[Vector3(-0.68, 0.97, 0.042), Vector3(-0.24, 0.66, 0.055), Vector3(0.12, 0.32, 0.069),
			Vector3(0.4, 0.03, 0.082)],
		[Vector3(-0.42, -0.98, 0.042), Vector3(0.04, -0.66, 0.055), Vector3(0.42, -0.32, 0.069),
			Vector3(0.7, -0.01, 0.082)],
		[Vector3(-0.3, 0.98, 0.042), Vector3(0.14, 0.68, 0.055), Vector3(0.46, 0.36, 0.069),
			Vector3(0.7, -0.01, 0.082)],
	],
}


## Brins d'un aspect ; `mirror` : retournés en travers (un rocher sur deux), ce
## qui ne change pas le sens.
static func strands(form: int, mirror := false) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for points: Array in STRANDS[form]:
		var line := PackedVector3Array()
		for p: Vector3 in points:
			line.append(Vector3(p.x, -p.y if mirror else p.y, p.z))
		out.append(line)
	return out
