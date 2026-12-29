extends RefCounted
## Jeunes arbres et tiges de l'aventure peinte : les formes de JeuneArbre, du pinceau des grands
## arbres (arbres.gd). Peu de boules, et des touches à leur vraie taille : une couronne légère,
## où passe le ciel.

const Arbres := preload("res://client/allure/peint/arbres.gd")
const E := ArbreMesh.Essence
const F := JeuneArbre.Forme
## Par essence : écorce, feuillage, puis pour ses touches (Arbres._feuillage) rondeur,
## souplesse, combien de près et de loin, leur taille de près et de loin, et leur tombée.
const PEINTURE := {
	E.ROND: ["8a6b58", "7fa648", 0.42, 1.1, 34, 14, 0.62, 0.86, 0.0],
	E.ELANCE: ["e2d6c6", "97b058", 0.55, 1.3, 32, 13, 0.50, 0.72, 0.0],
	E.CONIFERE: ["7a5f55", "568662", 0.0, 0.0, 0, 0, 0.0, 0.0, 0.0],
	E.SAULE: ["84715e", "9aaa5a", 0.50, 1.6, 34, 13, 0.56, 0.78, 0.9],
	E.PARASOL: ["93705c", "7ea868", 0.30, 0.9, 36, 14, 0.54, 0.80, 0.0],
	JeuneArbre.PAROI: ["7d6455", "6f9550", 0.46, 0.9, 30, 12, 0.58, 0.84, 0.25],
}
## La souche de chaque grand arbre, là où sortent les tiges : milieu (x) et rayon.
const SOUCHES := {
	E.ROND: Vector2(0.02, 0.38), E.ELANCE: Vector2(0.03, 0.23), E.CONIFERE: Vector2(0.01, 0.27),
	E.SAULE: Vector2(0.05, 0.44), E.PARASOL: Vector2(0.03, 0.29), JeuneArbre.PAROI: Vector2(-0.45, 0.38),
}
## Un jeune arbre a peu de feuilles : le réglage bas n'en ôte pas au point qu'elles se collent.
const TOUCHES_AU_MOINS := 0.75


static func fabriquer(cle: int, forme: int, part: float) -> ArbreMesh:
	var sorte := JeuneArbre.sorte_de(cle)
	var s := JeuneArbre.miroir_de(cle)
	var x: Array = PEINTURE[sorte]
	var ecorce := Color(x[0] as String)
	var feuille := Color(x[1] as String)
	if forme >= F.TIGES:
		# Les pousses d'un élancé doré le sont aussi (Arbres.DORABLE).
		feuille.a = Arbres.DORABLE if sorte == E.ELANCE else 1.0
		var ou: Vector2 = SOUCHES[sorte]
		return JeuneArbre.tiges(cle, Vector2(ou.x * s, ou.y), ecorce, feuille, forme == F.RASES)
	var a := JeuneArbre.fabrique(cle, forme)
	a.set_meta("detail", forme) # les mêmes rangs qu'Arbres
	a.set_meta("part", maxf(part, TOUCHES_AU_MOINS))
	var pieces := JeuneArbre.bois(sorte, s)
	var points: Array[Vector3] = []
	points.assign(pieces[0][0])
	var rayons: Array[float] = []
	rayons.assign(pieces[0][1])
	Arbres._tronc(a, points, rayons, 6 if forme == F.PRES else 4, ecorce, 0) # sans racines : sur un tronc si mince, des piquets
	if forme == F.PRES:
		var debut := a.pos.size()
		for p: Array in pieces.slice(1):
			JeuneArbre.tige(a, p, 4, ecorce)
		for i in range(debut, a.pos.size()):
			a.uv[i] = Vector2(0.0, clampf(a.pos[i].y / 5.0, 0.0, 1.0))
	if sorte == E.CONIFERE:
		_etager(a, feuille, forme)
		return a
	JeuneArbre.couronne(a, sorte, s)
	Arbres._feuillage(a, 1 if forme == F.PRES else 0, feuille, x[2], x[3], x[4] if forme == F.PRES else x[5], x[6] if forme == F.PRES else x[7], x[8])
	if sorte == E.ELANCE:
		for i in a.col.size():
			if a.col[i].a > 0.9:
				a.col[i].a = Arbres.DORABLE
	return a


## Un jeune conifère : des étages espacés presque jusqu'au sol, et sa flèche.
static func _etager(a: ArbreMesh, feuille: Color, forme: int) -> void:
	var c := feuille.srgb_to_linear()
	c.a = 1.0
	for x: Array in JeuneArbre.etages(7 if forme == F.PRES else 6 if forme == F.LOIN else 4):
		Arbres._etage(a, c, x[0], x[1], float(x[2]) * a.rng.randf_range(0.90, 1.10), x[3], 0.4, 4.9, forme != F.PRES, 0.55, 0.25)
