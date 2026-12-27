class_name DessinArbre
extends RefCounted
## Le maillage d'un arbre de l'allure, rangé pour être coupé : son bois d'un côté, son
## feuillage de l'autre, touche par touche. Le bois se taille à chaque coup
## (ArbreTaille) ; le feuillage, lui, est le même pour tous les arbres du même dessin tant
## qu'on n'y prend rien : un seul maillage partagé, jamais recopié.
##
## Lu dans un fil de calcul et partagé ensuite sans plus changer, sauf maillage_feuilles()
## (fil principal).

const DU_BOIS := 0.45 # COLOR.a : en dessous, du bois

var bois := PackedVector3Array()
var bois_n := PackedVector3Array()
var bois_c := PackedColorArray()
var bois_u := PackedVector2Array()
var tiges := PackedInt32Array() # à quelle tige est chaque triangle du bois : tronc, racines, branches
var cimes := PackedFloat32Array() # jusqu'où monte chaque tige
var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var pieces := PackedFloat32Array() # CUSTOM0 : milieu de la touche, hasard (2 de plus : une face de boule)
var groupes := PackedInt32Array() # sommets de chaque touche, à la suite
var ecorce := Color(0, 0, 0) # couleur moyenne (linéaire)
var feuille := Color(0, 0, 0)
var _maillage: ArrayMesh


## `a` : tableaux du maillage de l'allure (ArbreMesh).
func _init(a: Array) -> void:
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var i := 0
	while i < p.size(): # bois et feuillage se suivent par longues suites
		var du_bois := c[i].a < DU_BOIS
		var j := i
		while j < p.size() and (c[j].a < DU_BOIS) == du_bois:
			j += 3
		if du_bois:
			bois.append_array(p.slice(i, j))
			bois_n.append_array(n.slice(i, j))
			bois_c.append_array(c.slice(i, j))
			bois_u.append_array(u.slice(i, j))
		else:
			pos.append_array(p.slice(i, j))
			nrm.append_array(n.slice(i, j))
			col.append_array(c.slice(i, j))
			uv.append_array(u.slice(i, j))
		i = j
	_ranger_tiges()
	ecorce = _moyenne(bois_c)
	feuille = _moyenne(col)
	i = 0
	while i < pos.size():
		var g := _groupe(i)
		groupes.append(g)
		var o := Vector3.ZERO
		for k in g:
			o += pos[i + k]
		o /= g
		var h := float(WorldFeatures.hash2(i, g, 7) % 1000) / 1000.0 + (2.0 if g == 3 else 0.0)
		for k in g:
			pieces.append_array([o.x, o.y, o.z, h])
		i += g


## Une tige se dessine d'un trait (ArbreMesh.tige) : la suivante ne touche aucun de ses sommets.
func _ranger_tiges() -> void:
	var vus := {}
	var tige := 0
	for i in range(0, bois.size(), 3):
		if not (vus.is_empty() or vus.has(bois[i]) or vus.has(bois[i + 1]) or vus.has(bois[i + 2])):
			vus.clear()
			tige += 1
		if tige == cimes.size():
			cimes.append(-INF)
		for k in 3:
			vus[bois[i + k]] = true
			cimes[tige] = maxf(cimes[tige], bois[i + k].y)
		tiges.append(tige)


static func _moyenne(c: PackedColorArray) -> Color:
	var m := Color(0, 0, 0, 0)
	var n := 0
	for i in range(0, c.size(), 21):
		m += c[i]
		n += 1
	return m / maxi(n, 1)


## Sommets de la touche qui commence en `i` : un coup de pinceau (9), un rameau (12),
## une face de boule (3).
func _groupe(i: int) -> int:
	if i + 9 <= pos.size() and pos[i] == pos[i + 3] and pos[i] == pos[i + 6]:
		return 9
	if i + 12 <= pos.size() and pos[i] == pos[i + 3] and pos[i + 2] == pos[i + 4] and pos[i + 2] == pos[i + 6] and pos[i + 2] == pos[i + 9]:
		return 12
	return 3


## Le feuillage entier, à poser où l'arbre se dresse (fil principal, une fois par dessin).
func maillage_feuilles() -> ArrayMesh:
	if _maillage == null and not pos.is_empty():
		_maillage = ArbreTaille.en_maillage(pos, nrm, col, uv, pieces)
	return _maillage
