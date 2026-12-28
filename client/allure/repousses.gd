class_name Repousses
extends Node3D
## Ce qui repousse des arbres abattus : des tiges autour de la souche, puis un jeune arbre qui
## la cache, puis l'arbre qui revient et grandit. Affichage seul : on le traverse, et c'est la
## souche que l'on vise.
##
## Le serveur dit le jour de chaque chute, et rien d'autre ; où en est chacun se lit dans
## Regrowth, la même règle que chez lui. Ces jours valent pour le monde entier, que la région
## soit montrée ou non : un nœud de dessin s'en va avec elle, pas eux.

var foret: ForetView
## Jour du monde (nouveau_jour).
var aujourdhui := 0
var _jours := {} # cellule -> jour de la chute


func _init(p_foret: ForetView) -> void:
	name = "Repousses"
	foret = p_foret


## Vrai s'il ne reste rien à calculer ni à montrer.
func au_repos() -> bool:
	return true


# --- Ce qu'on en sait -------------------------------------------------------------------

## Jour de la chute de l'arbre de la cellule `c`, 0 s'il n'en repousse aucun.
func jour_de(c: Vector2i) -> int:
	return _jours.get(c, 0)


## Où en est l'arbre de la cellule `c` (Regrowth.stage_of). Relit tout l'arbre.
func etat(c: Vector2i) -> Regrowth.Stage:
	if not _jours.has(c):
		return Regrowth.Stage.NONE
	var shape := foret.world.shape
	return Regrowth.stage_of(shape, foret.world.edits, WorldFeatures.tree_cell(shape, c.x, c.y), _jours[c], aujourdhui)


# --- Ce qui arrive ----------------------------------------------------------------------

## À l'arrivée dans le monde (GroveKeeper.network_state) : [[x, z, jour], …].
func souches(liste: Variant) -> void:
	var avant := _jours
	_jours = {}
	for s: Variant in liste if liste is Array else []:
		if s is Array and s.size() >= 3 and s[0] is int and s[1] is int and s[2] is int:
			_jours[Vector2i(s[0], s[1])] = s[2]
	for c: Vector2i in avant:
		if not _jours.has(c):
			revoir(c)
	for c: Vector2i in _jours:
		revoir(c)


## L'arbre de la cellule `c` est tombé le jour `jour` ; 0 : il n'a pas laissé de souche.
func souche(c: Vector2i, jour: int) -> void:
	if jour > 0:
		_jours[c] = jour
	elif not _jours.erase(c):
		return
	revoir(c)


## Le monde en est au jour `n`.
func nouveau_jour(n: int) -> void:
	if n == aujourdhui:
		return
	aujourdhui = n
	for c: Vector2i in _jours:
		revoir(c)


## Le bloc `p` a changé : une souche prise, ou quelque chose posé, ou ôté, là où l'arbre
## repousserait. `sur` : c'est le serveur qui le dit. Deviné, on ne fait que la cacher : s'il
## refuse, elle revient, et son jour avec elle.
func bloc_change(p: Vector3i, sur: bool) -> void:
	var c := Vector2i(WorldFeatures.cell_of(p.x, WS.TREE_CELL), WorldFeatures.cell_of(p.z, WS.TREE_CELL))
	if not _jours.has(c):
		return
	if sur and not Regrowth.has_stump(foret.world.edits, WorldFeatures.tree_cell(foret.world.shape, c.x, c.y)):
		_jours.erase(c)
	revoir(c)


## L'arbre de la cellule `c` est revenu, entier ; ses blocs sont déjà dans la grille.
func revenir(c: Vector2i) -> void:
	_jours.erase(c)
	revoir(c)
	grandir(c)


# --- Montrer ----------------------------------------------------------------------------

## Ce que montre la cellule `c` a pu changer (etat).
func revoir(_c: Vector2i) -> void:
	pass


## L'arbre revenu grandit sous nos yeux, s'il est assez près (WS.GROVE_GROW_NEAR).
func grandir(_c: Vector2i) -> void:
	pass
