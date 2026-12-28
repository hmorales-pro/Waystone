class_name JeuneArbre
extends RefCounted
## Ce qui repousse d'une souche (Repousses) : des tiges au bord de la coupe, puis un jeune
## arbre de la même essence. Les mêmes données qu'ArbreMesh, et le même repère : tout se dresse
## où se dressait l'arbre, avec son penché, son ampleur et sa teinte.
##
## Un jeune arbre n'est pas l'arbre en petit : le tronc est mince, la couronne étroite, faite de
## peu de rameaux entre lesquels on voit le ciel, et ses feuilles ont la taille de celles d'un
## grand. Il monte à WS.GROVE_YOUNG_SIZE de lui.
##
## Calcul pur (thread). Une allure en tire ses propres dessins (Allure.jeune_arbre) avec les
## mêmes troncs et les mêmes couronnes.

## Les dessins d'un jeune arbre (de près, de loin, à l'horizon, son ombre), puis les tiges ; RASES : ce
## qui en tient sous un bloc posé sur la souche.
enum Forme { PRES, LOIN, HORIZON, OMBRE, TIGES, RASES }

const E := ArbreMesh.Essence
const PAROI := -1 # l'arbuste de paroi (ForetView.CLE_BUISSON)

## Les tiges, par essence : [combien, leur hauteur, de combien elles s'écartent de la souche,
## feuilles par tige, d'où elles partent (part de la tige), longueur, demi-largeur, tombée].
## Une feuille se dresse (tombée négative) : à plat, on ne la verrait pas à hauteur d'œil.
const TIGES := {
	E.ROND: [4, 1.80, 0.30, 7, 0.30, 0.44, 0.150, -0.50],
	E.ELANCE: [4, 2.00, 0.16, 10, 0.28, 0.31, 0.115, -0.55],
	E.CONIFERE: [3, 1.70, 0.12, 22, 0.24, 0.36, 0.050, -0.45],
	E.SAULE: [4, 1.80, 0.46, 11, 0.28, 0.46, 0.066, 0.95],
	E.PARASOL: [4, 1.70, 0.26, 10, 0.50, 0.34, 0.085, -0.70],
	PAROI: [3, 1.70, 0.26, 8, 0.32, 0.36, 0.125, -0.50],
}
const TAILLES: Array[float] = [1.0, 0.80, 0.90, 0.70] # de l'une à l'autre : une cépée, pas un bouquet
const VERT := 0.45 # du bois de l'année : de l'écorce à la feuille
const NAISSANCE := 0.40 # hauteur où une tige sort de la souche, sous toute coupe
## Les tiges rases : leur hauteur, de combien elles s'écartent, feuilles par tige, puis la part de
## la taille d'une feuille. Avec leurs feuilles, elles restent sous le dessus de la souche (testé).
const RASES := [0.56, 0.16, 5, 0.55]


## Essence d'une clé de maillage (ForetView.pose_de).
static func sorte_de(cle: int) -> int:
	return PAROI if cle == ForetView.CLE_BUISSON else cle / 2


static func miroir_de(cle: int) -> float:
	return -1.0 if cle != ForetView.CLE_BUISSON and cle % 2 == 1 else 1.0


static func fabrique(cle: int, forme: int) -> ArbreMesh:
	return ArbreMesh.new(5231 + cle * 37 + (0 if forme < Forme.TIGES else 11))


# --- Le jeune arbre : tronc et couronne ------------------------------------------------------

## Son tronc, puis ses rameaux (de près seulement) : [[points, rayons], …].
static func bois(sorte: int, s: float) -> Array:
	match sorte:
		E.ELANCE:
			return [[[Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.06 * s, 1.2, 0.03), Vector3(-0.05 * s, 2.7, 0.04), Vector3(0, 4.2, 0)],
				[0.11, 0.080, 0.058, 0.040, 0.012]]]
		E.CONIFERE:
			return [[[Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.02 * s, 2.0, 0), Vector3(0, 4.6, 0)], [0.15, 0.105, 0.070, 0.015]]]
		E.SAULE:
			return [[[Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.10 * s, 0.9, 0.03), Vector3(0.30 * s, 1.9, 0), Vector3(0.20 * s, 3.0, 0)],
				[0.20, 0.150, 0.105, 0.080, 0.030]]]
		E.PARASOL:
			return [[[Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.05 * s, 0.9, 0), Vector3(0.20 * s, 1.9, 0.05), Vector3(0.36 * s, 2.9, 0.05)],
				[0.16, 0.115, 0.082, 0.060, 0.030]],
				[[Vector3(0.18 * s, 1.85, 0.05), Vector3(0.02 * s, 2.25, 0.22), Vector3(-0.06 * s, 2.65, 0.36)], [0.040, 0.028, 0.014]],
				[[Vector3(0.22 * s, 2.05, 0.05), Vector3(0.52 * s, 2.40, -0.16), Vector3(0.78 * s, 2.70, -0.32)], [0.038, 0.026, 0.014]]]
		PAROI:
			return [[[Vector3(-1.10, -0.10, 0.08), Vector3(-0.35, 0.55, 0.04), Vector3(0.10, 1.15, -0.06), Vector3(0.18, 1.95, 0.03), Vector3(0.10, 2.8, 0.05)],
				[0.19, 0.140, 0.095, 0.065, 0.020]],
				[[Vector3(0.14, 1.55, 0), Vector3(0.32, 1.95, -0.28), Vector3(0.44, 2.35, -0.52)], [0.040, 0.028, 0.012]]]
		_:
			return [[[Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.05, 0), Vector3(0.05 * s, 0.9, 0.02), Vector3(-0.06 * s, 2.1, 0.05), Vector3(0.02 * s, 3.7, 0)],
				[0.18, 0.130, 0.092, 0.068, 0.022]],
				[[Vector3(-0.04 * s, 1.75, 0.04), Vector3(0.42 * s, 2.20, -0.14), Vector3(0.84 * s, 2.74, -0.28)], [0.044, 0.030, 0.012]],
				[[Vector3(-0.05 * s, 2.05, 0.05), Vector3(-0.40 * s, 2.50, 0.28), Vector3(-0.70 * s, 2.95, 0.50)], [0.040, 0.028, 0.012]]]


## Annonce les boules de sa couronne (ArbreMesh.boule) ; un conifère n'en a pas.
static func couronne(a: ArbreMesh, sorte: int, s: float) -> void:
	var g := a.rng
	match sorte:
		E.ELANCE:
			for k in 5:
				var u := k / 4.0
				var r := lerpf(0.50, 0.21, u * u) * g.randf_range(0.92, 1.08)
				var t := k * 2.4
				a.boule(Vector3(cos(t) * 0.24 * (1.0 - u), 1.85 + u * 2.25, sin(t) * 0.24 * (1.0 - u)), Vector3(r, r * lerpf(1.0, 1.75, u), r))
		E.CONIFERE:
			pass
		E.SAULE:
			a.boule(Vector3(0.20 * s, 3.18, 0), Vector3(0.74, 0.52, 0.74))
			for k in 6:
				var t := TAU * k / 6.0 + g.randf() * 0.5
				var d := g.randf_range(0.62, 0.80)
				a.boule(Vector3(0.20 * s + cos(t) * d, 2.50 - g.randf() * 0.30, sin(t) * d), Vector3(0.24, 0.72 + g.randf() * 0.22, 0.24))
		E.PARASOL:
			a.boule(Vector3(0.36 * s, 3.04, 0.05), Vector3(0.84, 0.50, 0.80))
			a.boule(Vector3(-0.08 * s, 2.72, 0.42), Vector3(0.48, 0.32, 0.46))
			a.boule(Vector3(0.84 * s, 2.78, -0.36), Vector3(0.46, 0.31, 0.44))
		PAROI:
			a.boule(Vector3(0.12, 2.98, 0.05), Vector3(0.80, 0.56, 0.84))
			a.boule(Vector3(0.46, 2.40, -0.54), Vector3(0.50, 0.35, 0.50))
			a.boule(Vector3(0.24, 2.32, 0.62), Vector3(0.46, 0.33, 0.44))
			a.boule(Vector3(-0.36, 2.02, 0.32), Vector3(0.40, 0.32, 0.40))
		_:
			a.boule(Vector3(0.02 * s, 3.70, 0), Vector3(0.72, 0.74, 0.70))
			a.boule(Vector3(0.36 * s, 3.08, 0.30), Vector3(0.60, 0.50, 0.58))
			a.boule(Vector3(-0.42 * s, 3.18, -0.26), Vector3(0.56, 0.48, 0.56))
			a.boule(Vector3(0.88 * s, 2.80, -0.30), Vector3(0.40, 0.32, 0.40))
			a.boule(Vector3(-0.74 * s, 2.98, 0.52), Vector3(0.38, 0.30, 0.38))


## Les étages d'un jeune conifère, du bas en haut : [part de la hauteur, y, rayon, hauteur].
static func etages(n: int) -> Array:
	var out := []
	for k in n:
		var u := float(k) / (n - 1)
		out.append([u, lerpf(0.62, 4.05, pow(u, 0.92)), lerpf(1.06, 0.24, pow(u, 0.85)), lerpf(0.85, 0.72, u)])
	return out


## L'allure de base : les mêmes formes, d'un trait.
static func de_base(cle: int, forme: int) -> ArbreMesh:
	var sorte := sorte_de(cle)
	var s := miroir_de(cle)
	var couleurs: Array = {E.ELANCE: ["d8cfc0", "93b04c"], E.CONIFERE: ["5f4433", "4c7a53"], E.SAULE: ["66523c", "8a9d52"],
		E.PARASOL: ["7d5a3e", "6f9a52"]}.get(sorte, ["6f4c33", "6b9a41"])
	var ecorce := Color(couleurs[0] as String)
	var feuille := Color(couleurs[1] as String)
	if forme >= Forme.TIGES:
		var r: float = {E.ELANCE: 0.17, E.CONIFERE: 0.22, E.SAULE: 0.33, E.PARASOL: 0.22}.get(sorte, 0.26)
		return tiges(cle, Vector2(0.05 * s, r), ecorce, feuille, forme == Forme.RASES)
	var a := fabrique(cle, forme)
	var pieces := bois(sorte, s)
	for p: Array in pieces if forme == Forme.PRES else pieces.slice(0, 1):
		tige(a, p, 5 if forme == Forme.PRES else 3, ecorce)
	if sorte == E.CONIFERE:
		for x: Array in etages(5 if forme == Forme.PRES else 4):
			a.jupe(Vector2.ZERO, x[1], x[1] + x[3], x[2], 10 if forme == Forme.PRES else 6, feuille, 0.6, 4.8)
		for i in a.pos.size(): # les siens sont plus bas que les conifères peints
			a.pos[i].y *= 0.90 if a.pos[i].y > 0.0 else 1.0
	else:
		couronne(a, sorte, s)
		a.feuillage(1 if forme == Forme.PRES else 0, feuille, 0.07, 0.4)
	return a


static func tige(a: ArbreMesh, piece: Array, cotes: int, ecorce: Color) -> void:
	var points: Array[Vector3] = []
	points.assign(piece[0])
	var rayons: Array[float] = []
	rayons.assign(piece[1])
	a.tige(points, rayons, cotes, ecorce)


# --- Les tiges -----------------------------------------------------------------------------

## Trois ou quatre tiges fines qui sortent du flanc de la souche et passent le bord de la
## coupe, et leurs feuilles. `souche` : milieu du tronc (x) et son rayon, à NAISSANCE. `rases` : elles
## restent sous un bloc posé dessus, contre elle.
static func tiges(cle: int, souche: Vector2, ecorce: Color, feuille: Color, rases := false) -> ArbreMesh:
	var a := fabrique(cle, Forme.TIGES)
	var g := a.rng
	var x: Array = TIGES[sorte_de(cle)].duplicate()
	if rases:
		x = [x[0], RASES[0], RASES[1], RASES[2], x[4], x[5] * RASES[3], x[6] * lerpf(RASES[3], 1.0, 0.5), -0.1]
	var monte := 0.10 if rases else 0.26
	var naissance := 0.26 if rases else NAISSANCE
	var n: int = x[0]
	var axe := Vector3(souche.x, 0, 0)
	var tour := g.randf() * TAU
	var bois_vert := ecorce.lerp(Color(feuille, ecorce.a), VERT)
	for i in n:
		var t := tour + TAU * (i + g.randf_range(-0.16, 0.16)) / n
		var d := Vector3(cos(t), 0, sin(t))
		var haut: float = x[1] * TAILLES[i] * g.randf_range(0.95, 1.05)
		var de := naissance + g.randf_range(-0.08, 0.08)
		var ecart: float = x[2] * g.randf_range(0.8, 1.2)
		var points: Array[Vector3] = [axe + d * souche.y * 0.80 + Vector3.UP * de, axe + d * (souche.y + 0.09) + Vector3.UP * (de + monte),
			axe + d * (souche.y + 0.12 + ecart * 0.40) + Vector3.UP * lerpf(de, haut, 0.62), axe + d * (souche.y + 0.12 + ecart) + Vector3.UP * haut]
		var rayons: Array[float] = [0.046, 0.036, 0.026, 0.010]
		var debut := a.pos.size()
		a.tige(points, rayons, 3, bois_vert)
		for k in range(debut, a.pos.size()):
			a.uv[k] = Vector2(_souplesse(a.pos[k].y), 0.35)
		_feuiller(a, points, x, feuille, g.randf() * TAU)
	return a


## De combien le vent emporte ce qui est à cette hauteur : rien au ras de la souche.
static func _souplesse(y: float) -> float:
	return 1.3 * clampf((y - 0.55) / 1.5, 0.0, 1.0)


## Les feuilles d'une tige, l'une après l'autre autour d'elle, plus petites vers le bout.
static func _feuiller(a: ArbreMesh, points: Array[Vector3], x: Array, feuille: Color, tour: float) -> void:
	var g := a.rng
	var c := feuille.srgb_to_linear()
	c.a = feuille.a
	var n: int = x[3]
	for k in n:
		var u := lerpf(x[4], 1.0, float(k) / (n - 1))
		var ou := u * (points.size() - 1)
		var i := mini(int(ou), points.size() - 2)
		var p := points[i].lerp(points[i + 1], ou - i)
		var t := tour + k * 2.4 + g.randf_range(-0.3, 0.3)
		var vers := Vector3(cos(t), 0, sin(t))
		var tombe: float = x[7] + g.randf_range(-0.15, 0.15)
		var axe := (vers + Vector3.UP * (0.55 - tombe)).normalized()
		if k == n - 1: # le bout de la tige
			axe = ((points[-1] - points[-2]).normalized() + vers * 0.25 - Vector3.UP * maxf(tombe, 0.0) * 0.6).normalized()
		var l: float = x[5] * lerpf(1.10, 0.72, u) * g.randf_range(0.88, 1.15)
		var w: float = x[6] * l / x[5]
		var cote := axe.cross(Vector3.UP if absf(axe.y) < 0.95 else vers).normalized()
		var dessus := cote.cross(axe).normalized()
		var ton := g.randf_range(1.00, 1.24) # celles de l'année
		var cc := Color(c.r * ton, c.g * ton, c.b * ton, c.a)
		var s := _souplesse(p.y)
		var h := clampf(lerpf(0.42, 0.98, (p.y - 0.5) / 1.3), 0.30, 0.98)
		var nervure := p + axe * l * 0.46 - dessus * w * 0.35
		var bout := p + axe * l - Vector3.UP * l * maxf(tombe, 0.0) * 0.30
		for m: float in [1.0, -1.0]: # deux moitiés pliées le long de la nervure
			var bord := p + axe * l * 0.42 + cote * w * m
			var nn := (dessus * 0.45 + Vector3.UP * 0.95 + cote * m * 0.30).normalized()
			for v: Array in [[p, 0.0], [bord, 0.10], [nervure, 0.08], [bord, 0.10], [bout, 0.30], [nervure, 0.08]]:
				a._sommet(v[0], nn, cc, Vector2(s + float(v[1]), h))
