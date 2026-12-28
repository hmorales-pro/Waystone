class_name Repousses
extends Node3D
## Ce qui repousse des arbres abattus : des tiges autour de la souche, puis un jeune arbre qui
## la cache, puis l'arbre qui revient et grandit. Affichage seul : on le traverse, et c'est la
## souche que l'on vise.
##
## Le serveur dit le jour de chaque chute, et rien d'autre ; où en est chacun se lit dans
## Regrowth, la même règle que chez lui. Ces jours valent pour le monde entier, que la région
## soit montrée ou non : un nœud de dessin s'en va avec elle, pas eux.
##
## Relire les arbres et fabriquer les dessins (Allure.jeune_arbre) se fait dans un fil. Toutes
## les repousses du même dessin tiennent dans un seul maillage instancié, qui n'est réécrit que
## si l'une paraît, s'en va ou change de finesse. La souche qu'un jeune arbre cache quitte le
## maillage de sa région (Entames.ranger) dans l'image même où il paraît, et y revient de même :
## jamais les deux, jamais ni l'un ni l'autre.

const F := JeuneArbre.Forme
const FORMES := 8 # une clé de dessin : clé de l'arbre × FORMES + JeuneArbre.Forme
const CLE_JEUNE := 100000 # + clé de l'arbre : son volume dans ForetView._volumes
const TIGES_FIN := 52.0 # blocs : plus loin, des tiges ne se voient plus
const ATTEND := 0.3 # secondes : ce qui se pose ou s'ôte d'un geste n'est relu qu'une fois
const RETOUR := 6.0 # secondes : un arbre rendu que rien ne vient montrer n'est plus attendu
const FORMES_PAR_IMAGE := 2
## L'arbre qui grandit part de l'intérieur du jeune arbre, qu'il avale : [largeur, hauteur].
const DEPART_JEUNE := Vector2(0.26, WS.GROVE_YOUNG_SIZE)
const DEPART_SOUCHE := Vector2(0.14, 0.12)
const AVALE := 0.62 # part de la pousse où il ne reste rien du jeune arbre
const FEUILLES_PRISES := 9 # celles qui volent quand on prend la souche d'un jeune arbre
const TEXTE := "Un arbre repousse de cette souche : si tu la prends, il ne reviendra pas."

var foret: ForetView
## Jour du monde (nouveau_jour).
var aujourdhui := 0
## Vrai pendant que la nuit file (SkyController.pass_night). Le serveur, lui, est déjà au matin, et
## rend ses arbres : ils attendent le jour pour grandir, sinon qui dort ne le verrait jamais.
var nuit_file := false
## Le pire passage d'affilée sur le fil principal (µs), pour les essais.
var pire := 0
## Combien de fois un maillage instancié a été écrit, pour les essais.
var ecrits := 0
var _jours := {} # cellule -> jour de la chute
var _par_region := {} # région -> {cellule -> vrai} : les mêmes
var _a_revoir := {} # cellule -> secondes à attendre
var _tache := -1
var _lu := {} # résultat de la tâche (lire) : rien à y regarder tant qu'elle court
var _perimes := {} # cellules où il ne reste rien, depuis qu'elle est partie
var _veut := {} # cellule -> Stage à montrer
var _montres := {} # cellule -> Stage montré
var _poses := {} # cellule -> [clé, Transform3D, teinte, arbre]
var _formes := {} # clé de dessin -> ArrayMesh
var _lots := {} # clé de dessin -> [MultiMeshInstance3D, cellules]
var _a_ecrire := false
var _choisi := Vector2.INF
var _retours := {} # cellule -> secondes depuis que ses blocs sont rendus, avant d'être montré
var _pousses := {} # cellule -> {node, temps, depart, grand : [multimesh, …], jeune : [nœud, …]}


func _init(p_foret: ForetView) -> void:
	name = "Repousses"
	foret = p_foret


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


## Vrai s'il ne reste rien à calculer ni à montrer, une pousse en cours comprise : sa région
## l'attend.
func au_repos() -> bool:
	return _a_revoir.is_empty() and _tache < 0 and _lu.is_empty() and _retours.is_empty() and _pousses.is_empty()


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
	_par_region = {}
	for s: Variant in liste if liste is Array else []:
		if s is Array and s.size() >= 3 and s[0] is int and s[1] is int and s[2] is int:
			_noter(Vector2i(s[0], s[1]), s[2])
	for c: Vector2i in avant:
		if not _jours.has(c):
			revoir(c)
	for c: Vector2i in _jours:
		revoir(c)


## L'arbre de la cellule `c` est tombé le jour `jour` ; 0 : il n'a pas laissé de souche.
func souche(c: Vector2i, jour: int) -> void:
	if jour > 0:
		_noter(c, jour)
	elif not _effacer_jour(c):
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
	if Regrowth.has_stump(foret.world.edits, WorldFeatures.tree_cell(foret.world.shape, c.x, c.y)):
		revoir(c, ATTEND)
		return
	if sur:
		_effacer_jour(c)
	if _montres.get(c, Regrowth.Stage.NONE) == Regrowth.Stage.YOUNG:
		_effeuiller(c)
	_oter(c) # tout de suite, avec sa souche


## L'arbre de la cellule `c` est revenu, entier ; ses blocs sont déjà dans la grille. Ce qui
## repousse reste montré jusqu'à ce qu'Entames ait l'arbre entier à montrer (accueillir).
func revenir(c: Vector2i) -> void:
	_effacer_jour(c)
	_a_revoir.erase(c)
	_perimes[c] = true
	if _pousses.has(c):
		return
	if not foret._regions.has(ForetView._region_de(c)) or foret.entames.est_entier(c) or foret._entier_de_region(c):
		_oter(c)
		return
	_retours[c] = 0.0
	foret.entames.revoir(c)


func _noter(c: Vector2i, jour: int) -> void:
	_jours[c] = jour
	var k := ForetView._region_de(c)
	if not _par_region.has(k):
		_par_region[k] = {}
	_par_region[k][c] = true


func _effacer_jour(c: Vector2i) -> bool:
	var k := ForetView._region_de(c)
	if _par_region.has(k):
		_par_region[k].erase(c)
	return _jours.erase(c)


## La région vient d'être montrée, ou refaite.
func region_montree(k: Vector2i) -> void:
	for c: Vector2i in _par_region.get(k, {}):
		if not _veut.has(c):
			revoir(c)


## Le joueur est parti loin : la région n'est plus montrée.
func region_oubliee(k: Vector2i) -> void:
	for liste: Dictionary in [_a_revoir, _retours, _veut, _montres, _poses, _pousses]:
		for c: Vector2i in liste.keys():
			if ForetView._region_de(c) == k:
				if is_same(liste, _pousses):
					_pousses[c]["node"].queue_free()
				liste.erase(c)
	_a_ecrire = true


# --- Ce qu'on en dit, ce qu'on en vise --------------------------------------------------

## Ce que fait un clic sur la souche de l'arbre `t`, ou "" si rien n'en repousse.
static func mot_de(world: World, t: Vector4i) -> String:
	if t == Vector4i.ZERO or world.relief == null or not is_instance_valid(world.relief.forest):
		return ""
	return TEXTE if world.relief.forest.repousses.jour_de(Entames.cellule_de(t)) > 0 else ""


## Vrai si un jeune arbre est montré dans la cellule `c`.
func est_jeune(c: Vector2i) -> bool:
	return _montres.get(c, Regrowth.Stage.NONE) == Regrowth.Stage.YOUNG


## Le jeune arbre montré en `c`, comme ForetView._entiers, et la hauteur de son cœur ; ou [].
## Pour effacer sa couronne devant l'œil, jamais pour le viser : ce qui ne se prend pas ne se
## vise pas.
func entree(c: Vector2i) -> Array:
	if not est_jeune(c):
		return []
	var p: Array = _poses[c]
	var la: Transform3D = p[1]
	return [CLE_JEUNE + int(p[0]), la, la.affine_inverse(), p[3], (la * Vector3(0.0, 3.0, 0.0)).y]


# --- Avec Entames : une souche ou un jeune arbre, dans la même image -------------------------

## Vrai si la souche de la cellule `c` ne se dessine pas : un jeune arbre la cache.
func cache_souche(c: Vector2i) -> bool:
	return _veut.get(c, Regrowth.Stage.NONE) == Regrowth.Stage.YOUNG


## Les souches de la région `k` viennent d'être montrées, sauf `cachees` (cellule -> vrai).
func souches_montrees(k: Vector2i, cachees: Dictionary) -> void:
	for c: Vector2i in _poses.keys():
		if ForetView._region_de(c) != k or _pousses.has(c) or _retours.has(c):
			continue
		if cachees.has(c):
			_montrer(c, Regrowth.Stage.YOUNG)
		elif est_jeune(c) or _veut.get(c, Regrowth.Stage.NONE) != Regrowth.Stage.YOUNG:
			var veut: Regrowth.Stage = _veut.get(c, Regrowth.Stage.NONE)
			_montrer(c, Regrowth.Stage.SHOOTS if veut == Regrowth.Stage.YOUNG else veut)
		if cachees.has(c) != cache_souche(c):
			foret.entames.reranger(k, c) # il a changé d'état pendant qu'elles se rangeaient


## Entames dessine à part la souche de la cellule `c`. Vrai si elle doit rester cachée : son
## jeune arbre est là, et y reste ; sinon, il s'en va dans cette image.
func souche_a_part(c: Vector2i) -> bool:
	if est_jeune(c) and cache_souche(c):
		return true
	ceder(c)
	return false


## Entames dessine ici autre chose que la souche seule (un rondin qu'on y a reposé) : le jeune
## arbre lui laisse la place dans cette image.
func ceder(c: Vector2i) -> void:
	if est_jeune(c):
		_montrer(c, Regrowth.Stage.SHOOTS)


## Vrai si la région ne doit pas montrer l'arbre entier de la cellule `c` : ce qui y repousse
## est encore là, ou il grandit.
func tient(c: Vector2i) -> bool:
	return _pousses.has(c) or _retours.has(c) or _montres.has(c)


func cellules() -> Array:
	return _pousses.keys() + _retours.keys() + _montres.keys()


## Entames a l'arbre entier de la cellule `c`, prêt à montrer. Vrai s'il grandit d'abord : le
## sien reste caché jusqu'à la fin (interrompre).
func accueillir(c: Vector2i) -> bool:
	if _pousses.has(c):
		return true
	var la: Regrowth.Stage = _montres.get(c, Regrowth.Stage.NONE)
	var dit := _retours.erase(c)
	var pose: Array = _poses.get(c, [])
	_oter(c)
	if not dit and la != Regrowth.Stage.YOUNG or foret.player == null or not is_instance_valid(foret.player):
		return false
	var t := WorldFeatures.tree_cell(foret.world.shape, c.x, c.y)
	if Vector3(t.x + 0.5, t.z, t.y + 0.5).distance_to(foret.player.global_position) > WS.GROVE_GROW_NEAR:
		return false
	_pousser(c, pose if not pose.is_empty() else ForetView.pose_de(foret.world.shape, foret.allure, t, foret.buissons) + [t], la)
	return true


## L'arbre de la cellule `c` a fini de grandir, ou on le frappe : le vrai se montre, exactement
## où celui-ci finit.
func interrompre(c: Vector2i) -> void:
	if not _pousses.has(c):
		return
	(_pousses[c]["node"] as Node).free()
	_pousses.erase(c)
	foret.entames.montrer_entier(c)


# --- Montrer (fil principal) ------------------------------------------------------------------

## Ce que montre la cellule `c` a pu changer (etat) : à relire dans `attente` secondes.
func revoir(c: Vector2i, attente := 0.0) -> void:
	if foret._regions.has(ForetView._region_de(c)) and not _retours.has(c) and not _pousses.has(c):
		_a_revoir[c] = attente


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	for c: Vector2i in _retours.keys():
		_retours[c] += delta
		if _retours[c] > RETOUR:
			_oter(c)
			foret._dirty[ForetView._region_de(c)] = true
	_grandir(delta)
	_recevoir()
	_lire(delta)
	if foret.player != null and is_instance_valid(foret.player):
		var ici := Vector2(foret.player.global_position.x, foret.player.global_position.z)
		if _a_ecrire or not _montres.is_empty() and (_choisi == Vector2.INF or ici.distance_squared_to(_choisi) > ForetView.CHOIX_PAS * ForetView.CHOIX_PAS):
			_ecrire(ici)
	pire = maxi(pire, Time.get_ticks_usec() - t0)


## Les cellules dont l'attente est finie, toutes dans une seule tâche.
func _lire(delta: float) -> void:
	var liste := []
	for c: Vector2i in _a_revoir:
		_a_revoir[c] -= delta
		if _a_revoir[c] <= 0.0 and _tache < 0 and _lu.is_empty():
			liste.append([c, _jours.get(c, 0), _poses.get(c, [])])
	if liste.is_empty():
		return
	for x: Array in liste:
		_a_revoir.erase(x[0])
	var out := {}
	var shape := foret.world.shape
	var edits := foret.world.edits
	var allure := foret.allure
	var buissons := foret.buissons
	var jour := aujourdhui
	var la := {}
	for nom: int in _formes:
		la[nom] = true
	_lu = out
	_perimes.clear()
	ShownGround.prepare_tables()
	_tache = WorkerThreadPool.add_task(func() -> void: lire(shape, edits, allure, buissons, liste, jour, la, out))


## Où en est chaque arbre de `liste` [[cellule, jour de sa chute, pose connue ou []], …], et
## les dessins qui manquent encore (`la` : ceux que l'on a) (thread).
static func lire(shape: WorldShape, edits: ChunkEdits, allure: Allure, buissons: bool, liste: Array, jour: int, la: Dictionary, out: Dictionary) -> void:
	out.merge({"stades": {}, "poses": {}, "formes": {}, "volumes": {}})
	for x: Array in liste:
		var c: Vector2i = x[0]
		var t := WorldFeatures.tree_cell(shape, c.x, c.y)
		var stade := Regrowth.Stage.NONE if x[1] == 0 else Regrowth.stage_of(shape, edits, t, x[1], jour)
		out["stades"][c] = stade
		if stade == Regrowth.Stage.NONE:
			continue
		var pose: Array = x[2] if not (x[2] as Array).is_empty() else ForetView.pose_de(shape, allure, t, buissons) + [t]
		out["poses"][c] = pose
		for forme: int in [F.TIGES] if stade == Regrowth.Stage.SHOOTS else [F.PRES, F.LOIN, F.HORIZON, F.OMBRE]:
			var nom := int(pose[0]) * FORMES + forme
			if la.has(nom) or out["formes"].has(nom):
				continue
			var a := allure.jeune_arbre(pose[0], forme)
			out["formes"][nom] = a
			if forme == F.PRES:
				var v := TriangleMesh.new()
				v.create_from_faces(a.pos)
				out["volumes"][CLE_JEUNE + int(pose[0])] = v


## Ce que la tâche a lu : ses maillages d'abord, quelques-uns par image, puis tout d'un coup.
func _recevoir() -> void:
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		foret._volumes.merge(_lu["volumes"])
	if _lu.is_empty():
		return
	var n := 0
	for nom: int in (_lu["formes"] as Dictionary).keys():
		if n >= FORMES_PAR_IMAGE and not foret.presse:
			return
		n += 1
		_formes[nom] = (_lu["formes"][nom] as ArbreMesh).maillage()
		_lu["formes"].erase(nom)
	if n > 0 and not foret.presse:
		return
	var lu := _lu
	_lu = {}
	for c: Vector2i in lu["stades"]:
		var k := ForetView._region_de(c)
		if _a_revoir.has(c) or _perimes.has(c) or not foret._regions.has(k):
			continue # il s'est passé autre chose depuis
		var stade: Regrowth.Stage = lu["stades"][c]
		if lu["poses"].has(c):
			_poses[c] = lu["poses"][c]
		_veut[c] = stade
		if stade == _montres.get(c, Regrowth.Stage.NONE):
			continue
		if stade == Regrowth.Stage.YOUNG or est_jeune(c):
			foret.entames.reranger(k, c) # la souche s'efface, ou reparaît, avec lui
		else:
			_montrer(c, stade)


func _montrer(c: Vector2i, stade: Regrowth.Stage) -> void:
	if stade == _montres.get(c, Regrowth.Stage.NONE):
		return
	if stade == Regrowth.Stage.NONE:
		_montres.erase(c)
	else:
		_montres[c] = stade
	_a_ecrire = true


## Plus rien ne repousse en `c`, ou plus rien à en montrer.
func _oter(c: Vector2i) -> void:
	_perimes[c] = true
	_a_revoir.erase(c)
	_retours.erase(c)
	_veut.erase(c)
	_montrer(c, Regrowth.Stage.NONE)
	_poses.erase(c)


## Range ce qui se montre par dessin, vu de `ici`, et n'écrit que les maillages instanciés où
## quelque chose a changé.
func _ecrire(ici: Vector2) -> void:
	_a_ecrire = false
	_choisi = ici
	var voulus := {}
	for c: Vector2i in _montres:
		var pose: Array = _poses[c]
		var o: Vector3 = (pose[1] as Transform3D).origin
		for forme in _formes_vues(_montres[c], ici.distance_to(Vector2(o.x, o.z))):
			var nom := int(pose[0]) * FORMES + forme
			if not voulus.has(nom):
				voulus[nom] = []
			voulus[nom].append(c)
	for nom: int in _lots:
		if not voulus.has(nom):
			voulus[nom] = []
	for nom: int in voulus:
		if not _lots.has(nom) or _lots[nom][1] != voulus[nom]:
			_ecrire_lot(nom, voulus[nom])


func _ecrire_lot(nom: int, liste: Array) -> void:
	ecrits += 1
	var a_part := foret.allure.distance_arbre_horizon() > 0.0
	var forme := nom % FORMES
	var un := {}
	for c: Vector2i in liste:
		ForetView._ajouter(un, 0, _poses[c][1], _poses[c][2])
	var tampon := PackedFloat32Array(un.get(0, []))
	if not _lots.has(nom):
		var m := foret._instances(self, tampon, _formes[nom], foret.allure.matiere_arbre(), 0.0, 0.0)
		m.name = "%s_%d" % [F.keys()[forme].capitalize(), nom / FORMES]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if forme == F.OMBRE \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if a_part or forme == F.TIGES else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_lots[nom] = [m, liste]
		return
	var mmi: MultiMeshInstance3D = _lots[nom][0]
	_lots[nom][1] = liste
	mmi.visible = not liste.is_empty()
	if not liste.is_empty():
		mmi.multimesh.instance_count = liste.size()
		mmi.multimesh.buffer = tampon


## Les dessins d'une repousse à `d` blocs : les mêmes distances que les arbres.
func _formes_vues(stade: Regrowth.Stage, d: float) -> Array[int]:
	if stade == Regrowth.Stage.SHOOTS:
		return [F.TIGES] if d < TIGES_FIN else []
	if d > WS.VIEW_DISTANCE + ForetView.REGION * 0.5:
		return []
	var a := foret.allure
	var horizon := a.distance_arbre_horizon()
	var out: Array[int] = [F.PRES if d < a.distance_arbre_loin() else F.LOIN if horizon <= 0.0 or d < horizon else F.HORIZON]
	if horizon > 0.0 and d < a.distance_arbre_ombre():
		out.append(F.OMBRE)
	return out


## Quelques feuilles s'envolent d'un jeune arbre dont on prend la souche.
func _effeuiller(c: Vector2i) -> void:
	var la: Transform3D = _poses[c][1]
	if foret.player == null or la.origin.distance_to(foret.player.global_position) > Entames.COPEAUX_LOIN:
		return
	foret.entames.copeaux.effeuiller(la * Vector3(0.0, 2.9, 0.0), 0.8, FEUILLES_PRISES,
		foret.entames.dessin(_poses[c][0], ForetView.PRES).feuille, _poses[c][2], la.origin.y)


# --- L'arbre qui grandit ----------------------------------------------------------------------

## L'arbre entier part du cœur du jeune arbre (`la`), ou de la souche, et grandit jusqu'à être
## exactement celui que sa région dessine.
func _pousser(c: Vector2i, pose: Array, la: Regrowth.Stage) -> void:
	var allure := foret.allure
	var mat := allure.matiere_arbre()
	var loin := allure.distance_arbre_loin()
	var a_part: bool = pose[0] != ForetView.CLE_BUISSON and allure.distance_arbre_horizon() > 0.0
	var node := Node3D.new()
	node.name = "Pousse_%d_%d" % [c.x, c.y]
	add_child(node)
	var p := {"node": node, "temps": 0.0, "pose": pose, "grand": [], "jeune": [],
		"depart": DEPART_JEUNE if la == Regrowth.Stage.YOUNG else DEPART_SOUCHE}
	for rang: int in [ForetView.PRES, ForetView.LOIN]:
		var cle: int = pose[0]
		var m := allure.maillage_buisson(rang == ForetView.LOIN) if cle == ForetView.CLE_BUISSON else allure.maillage_arbre(cle / 2, cle % 2, rang == ForetView.LOIN)
		p["grand"].append(foret.entames.poser(node, m, pose[1], pose[2], mat, loin, rang))
		if la == Regrowth.Stage.YOUNG:
			p["jeune"].append(foret.entames.poser(node, _formes[cle * FORMES + (F.PRES if rang == ForetView.PRES else F.LOIN)], pose[1], pose[2], mat, loin, rang))
	if a_part:
		for m: GeometryInstance3D in node.get_children():
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p["grand"].append(foret.entames.poser(node, allure.maillage_arbre_ombre(pose[0] / 2, pose[0] % 2), pose[1], pose[2], mat, 0.0, ForetView.PRES))
		if la == Regrowth.Stage.YOUNG:
			p["jeune"].append(foret.entames.poser(node, _formes[int(pose[0]) * FORMES + F.OMBRE], pose[1], pose[2], mat, 0.0, ForetView.PRES))
		for m: GeometryInstance3D in [p["grand"][-1]] + ([p["jeune"][-1]] if la == Regrowth.Stage.YOUNG else []):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			m.visibility_range_end = allure.distance_arbre_ombre()
	_pousses[c] = p
	_etirer(p, 0.0)


func _grandir(delta: float) -> void:
	if nuit_file:
		return
	for c: Vector2i in _pousses.keys():
		var p: Dictionary = _pousses[c]
		p["temps"] += delta
		if p["temps"] >= WS.GROVE_GROW_SECONDS:
			interrompre(c)
		else:
			_etirer(p, p["temps"] / WS.GROVE_GROW_SECONDS)


## Où en sont, à la part `u` de la pousse, l'arbre et le jeune arbre qu'il avale, dont la place
## est `la` : l'un part de `depart` et finit exactement là, l'autre rentre dans son tronc.
static func en_pousse(la: Transform3D, depart: Vector2, u: float) -> Array[Transform3D]:
	var e := smoothstep(0.0, 1.0, u)
	var haut := lerpf(depart.y, 1.0, e)
	var large := lerpf(depart.x, 1.0, e)
	var reste := maxf(1.0 - smoothstep(0.0, AVALE, u), 0.001)
	var monte := haut / WS.GROVE_YOUNG_SIZE
	return [la if u >= 1.0 else Transform3D(la.basis * Basis.from_scale(Vector3(large, haut, large)), la.origin),
		Transform3D(la.basis * Basis.from_scale(Vector3(reste, monte, reste)), la.origin)]


static func _etirer(p: Dictionary, u: float) -> void:
	var ou := en_pousse(p["pose"][1], p["depart"], u)
	for m: MultiMeshInstance3D in p["grand"]:
		m.visible = u > 0.0 or p["jeune"].is_empty() # avant : le jeune arbre, tel qu'on le voyait
		m.multimesh.set_instance_transform(0, ou[0])
	for m: MultiMeshInstance3D in p["jeune"]:
		m.visible = u < AVALE
		m.multimesh.set_instance_transform(0, ou[1])
