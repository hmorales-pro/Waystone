class_name Entames
extends Node3D
## Les arbres qu'on coupe, montrés un par un tant qu'on y travaille : le même arbre que sa
## région dessinait, taillé (ArbreTaille), qui frissonne sous le coup et sème ses copeaux
## (Copeaux), puis la chute (ArbreChute) et la souche. Les souches où plus rien ne bouge
## se rangent, région par région, dans un seul maillage.
##
## Tout ce qui se calcule se calcule dans un fil, et l'ancien dessin reste en attendant ;
## le fil principal n'assemble que des tableaux prêts, PAR_IMAGE arbres au plus par image.
## Affichage seul : ce qui est encore là se lit dans la grille (Felling).

const PAR_IMAGE := 2
const TACHES := 3
const RETIENT := 0.8 # secondes : un arbre qui va tomber garde son dessin jusqu'au message
const CALME := 0.6 # secondes sans travail avant de ranger les souches d'une région
const SOUCHES_FIN := 96.0 # blocs : au-delà, une souche ne se voit plus
const DEVINE := 2.0 # secondes : un coup déjà montré chez soi n'est pas montré deux fois
const COPEAUX_LOIN := 40.0 # blocs
const FEUILLES_PAR_COUP := 3
const PAS_ENCORE := -2 # _lancer_chute : il ne tombe pas encore
const TIENT_DE_LOIN := 12.0 # blocs : ce qu'on bâtit plus loin ne change pas l'encoche avant le prochain coup
const TRONC_LARGE := 0.9 # blocs, de son axe : au-delà, le bois touché est une branche

var foret: ForetView
var copeaux: Copeaux
## Le pire passage d'affilée sur le fil principal (µs), pour les essais.
var pire := 0
var _dessins := {} # clé × 4 + rang -> DessinArbre
## Ce qui est montré à part : cellule -> {f, e (ForetView._entiers), node, tout (ce qui le
## décide), bois, feuillage, feuilles (ce qui les décide), boules (cases -> [milieu, rayon]),
## coupe, faces (triangles du bois, les premiers de son volume)}.
var _arbres := {}
var _a_lire := {} # cellules dont un bloc vient de changer -> secondes d'attente
var _travaux := {} # cellule -> [tâche, résultat]
var _prets := {} # cellule -> résultat à montrer
var _cotes := {} # cellule -> côté de l'encoche (0 à 15), dit par le serveur
var _devines := {} # cellule -> secondes depuis un coup montré avant qu'il ne soit dit
var _frissons := {} # cellule -> secondes depuis le coup
var _chutes := {} # cellule -> ArbreChute, tant qu'elle n'est pas partie
var _avances := {} # cellule -> résultat d'une chute préparée d'avance
var _perdues: Array[int] = [] # calculs dont on n'attend plus rien (_lacher)
var _souches := {} # région -> {cellule -> Vector4i de l'arbre}
var _rangees := {} # région -> Node3D de ses souches
var _montrees := {} # cellule -> entrée de visée d'une souche rangée
var _poses := {} # cellule -> ForetView.pose_de : la même tant que dure le monde
var _a_ranger := {} # région -> secondes de calme
var _rangements := {} # région -> [tâche, résultat]


func _init(p_foret: ForetView) -> void:
	name = "Entames"
	foret = p_foret


func _ready() -> void:
	copeaux = Copeaux.new(foret.allure.matiere_chute())
	copeaux.sol_sous = _sol_sous
	add_child(copeaux)


func _exit_tree() -> void:
	for t: Array in _travaux.values() + _rangements.values():
		WorkerThreadPool.wait_for_task_completion(t[0])
	for c: Vector2i in _avances.keys():
		_lacher(c)
	for tache in _perdues:
		WorkerThreadPool.wait_for_task_completion(tache)
	_travaux.clear()
	_rangements.clear()
	_perdues.clear()


## Vrai s'il ne reste rien à calculer ni à montrer (une chute en cours ne compte pas).
func au_repos() -> bool:
	return _a_lire.is_empty() and _travaux.is_empty() and _prets.is_empty() and _a_ranger.is_empty() and _rangements.is_empty()


static func cellule_de(t: Vector4i) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(t.x, WS.TREE_CELL), WorldFeatures.cell_of(t.y, WS.TREE_CELL))


# --- Ce qu'on en vise -----------------------------------------------------------------

## Ce que la visée touche de l'arbre de la cellule, comme ForetView._entiers, ou [].
func entree(c: Vector2i) -> Array:
	if _arbres.has(c):
		return _arbres[c]["e"]
	return _montrees.get(c, [])


## Cellules des arbres montrés ici, souches comprises.
func cellules() -> Array:
	return _arbres.keys() + _montrees.keys()


func a(c: Vector2i) -> bool:
	return _arbres.has(c) or _montrees.has(c)


## Vrai si l'arbre entier de la cellule `c` est encore montré ici, en attendant sa région.
func est_entier(c: Vector2i) -> bool:
	return _arbres.has(c) and (_arbres[c]["f"] as Felling).is_whole()


## Vrai pour une feuille que le dessin de son arbre ne montre plus : elle a sa boule.
func est_seule(c: Vector2i, p: Vector3i) -> bool:
	return _arbres.has(c) and (_arbres[c]["boules"] as Dictionary).has(p)


## Vrai si l'on montre une encoche dans le tronc de l'arbre dont `p` est un rondin.
func est_entaille(p: Vector3i) -> bool:
	var a: Dictionary = _arbres.get(Vector2i(WorldFeatures.cell_of(p.x, WS.TREE_CELL), WorldFeatures.cell_of(p.z, WS.TREE_CELL)), {})
	if a.is_empty() or a["coupe"] == null or (a["f"] as Felling).leaves.is_empty():
		return false
	var t := (a["f"] as Felling).tree
	return p.x == t.x and p.z == t.y and p.y < t.w


## Le rondin qu'on vise en `at` sur le tronc entaillé de la cellule `c`, null ailleurs (`face` :
## le triangle touché). Le tronc reste dessiné jusque dans la couronne, alors que ses rondins
## du haut sont déjà pris : là, c'est toujours lui qu'on frappe, jamais une feuille d'à côté.
func rondin_vise(c: Vector2i, at: Vector3, face: int) -> Variant:
	var a: Dictionary = _arbres.get(c, {})
	if a.is_empty() or a["coupe"] == null or face < 0 or face >= a["faces"]:
		return null
	var f: Felling = a["f"]
	var t := f.tree
	if Vector2(at.x - t.x - 0.5, at.z - t.y - 0.5).length() > TRONC_LARGE:
		return null # une branche
	return Vector3i(t.x, clampi(floori(at.y), t.z, t.z + f.log_count() - 1), t.y)


## Distance, le long du rayon, à la première boule de l'arbre de la cellule ; 0 dedans, INF
## s'il n'en touche aucune.
func distance_boules(c: Vector2i, from: Vector3, dir: Vector3) -> float:
	var best := INF
	for b: Array in (_arbres[c]["boules"] as Dictionary).values() if _arbres.has(c) else []:
		var vers: Vector3 = b[0] - from
		var le_long := vers.dot(dir)
		var demi := float(b[1]) * float(b[1]) - vers.length_squared() + le_long * le_long
		if demi >= 0.0 and le_long + sqrt(demi) > 0.0:
			best = minf(best, maxf(le_long - sqrt(demi), 0.0))
	return best


## Les boules d'une couronne qui s'efface devant l'œil (ForetView._degager) s'en vont avec
## elle, et laissent leur ombre : la matière ne sait refermer qu'un arbre sur son cœur.
func effacer(c: Vector2i, oui: bool) -> void:
	if not _arbres.has(c) or _arbres[c]["feuillage"] == null:
		return
	for m: GeometryInstance3D in (_arbres[c]["feuillage"] as Node).find_children("Boules*", "GeometryInstance3D", false, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if oui else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# --- Ce qui arrive ----------------------------------------------------------------------

## Le bloc `p` a changé : l'arbre de sa cellule est à relire, s'il en est, ou s'il le touche.
## Un arbre déjà entamé dépend aussi de ce qui est bâti contre sa couronne, parfois dans la
## cellule d'à côté, et de ce qui le soutient plus bas (Felling : « il porte quelque chose »).
func bloc_change(p: Vector3i) -> void:
	var ici := Vector2i(WorldFeatures.cell_of(p.x, WS.TREE_CELL), WorldFeatures.cell_of(p.z, WS.TREE_CELL))
	for cz in range(WorldFeatures.cell_of(p.z - 1, WS.TREE_CELL), WorldFeatures.cell_of(p.z + 1, WS.TREE_CELL) + 1):
		for cx in range(WorldFeatures.cell_of(p.x - 1, WS.TREE_CELL), WorldFeatures.cell_of(p.x + 1, WS.TREE_CELL) + 1):
			var c := Vector2i(cx, cz)
			var entame := _arbres.has(c) or _travaux.has(c) or _prets.has(c)
			if _a_lire.has(c) or not entame and c != ici:
				continue
			var t := WorldFeatures.tree_cell(foret.world.shape, cx, cz)
			var r := WS.TREE_CROWN_RADIUS + int(entame)
			if t.w != 0 and absi(p.x - t.x) <= r and absi(p.z - t.y) <= r and p.y <= t.w + 2 and (entame or p.y >= t.z):
				revoir(c)
	# Le mur du toit qui touche un arbre entamé peut être plus loin : l'arbre en dépend aussi.
	for c: Vector2i in _arbres:
		var n: Vector3 = (_arbres[c]["node"] as Node3D).position
		if maxf(absf(p.x - n.x), absf(p.z - n.z)) <= TIENT_DE_LOIN:
			revoir(c)


## Un bloc de l'arbre de la cellule `c` a changé.
func revoir(c: Vector2i) -> void:
	if not _a_lire.has(c):
		_a_lire[c] = 0.0


## La région vient d'être montrée : `lus`, ses arbres entamés, cellule -> Felling.
func region_montree(k: Vector2i, lus: Dictionary) -> void:
	for c: Vector2i in lus:
		var f: Felling = lus[c]
		if est_souche(f):
			if not _arbres.has(c) and not (_souches.get(k, {}) as Dictionary).has(c):
				_ajouter_souche(k, c, f.tree)
		elif not _arbres.has(c) and not _travaux.has(c):
			revoir(c)


## Le joueur est parti loin : la région n'est plus montrée.
func region_oubliee(k: Vector2i) -> void:
	for c: Vector2i in (_souches.get(k, {}) as Dictionary):
		_montrees.erase(c)
		foret._volumes.erase(c)
	_souches.erase(k)
	_a_ranger.erase(k)
	for c: Vector2i in _arbres.keys():
		if ForetView._region_de(c) == k:
			oublier(c)
	_effacer_rangee(k)
	for c: Vector2i in _chutes.keys():
		if ForetView._region_de(c) == k:
			_chutes[c].queue_free()
			_chutes.erase(c)


func _effacer_rangee(k: Vector2i) -> void:
	if _rangees.has(k):
		_rangees[k]["node"].queue_free()
		_rangees.erase(k)


## L'arbre de la cellule est redevenu entier : sa région le dessine.
func oublier(c: Vector2i) -> void:
	_oublier_souche(ForetView._region_de(c), c)
	if _arbres.has(c):
		_arbres[c]["node"].queue_free()
		_arbres.erase(c)
		if not _montrees.has(c):
			foret._volumes.erase(c)
	_prets.erase(c)
	_lacher(c)


## La chute préparée d'avance ne servira pas ; son calcul finira quand même.
func _lacher(c: Vector2i) -> void:
	if _avances.get(c, {}).has("tache"):
		_perdues.append(_avances[c]["tache"])
	_avances.erase(c)


## Quelqu'un vient de frapper l'arbre de la cellule `c`, dont l'encoche est du côté `cote`.
## `devine` : montré chez celui qui frappe avant que le serveur ne l'ait dit. `d_ou` : le côté
## où il se tient (-1 : celui de l'encoche) ; à deux sur un arbre, chacun voit sauter ses copeaux.
func frapper(c: Vector2i, cote: int, devine := false, d_ou := -1) -> void:
	var t0 := Time.get_ticks_usec()
	var t := WorldFeatures.tree_cell(foret.world.shape, c.x, c.y)
	if t.w == 0:
		return
	foret.repousses.interrompre(c) # il finissait de repousser : on frappe le vrai
	var deja := _devines.has(c)
	if devine:
		if not _cotes.has(c):
			_cotes[c] = cote
		_devines[c] = 0.0
	else:
		_devines.erase(c)
		if _cotes.get(c, -1) != cote:
			_cotes[c] = cote
			if _travaux.has(c) or _prets.has(c) or _arbres.has(c) and _arbres[c]["coupe"] != null:
				revoir(c) # l'encoche d'un autre côté que deviné
	if not deja and foret._regions.has(ForetView._region_de(c)):
		_frissons[c] = 0.0 if _arbres.has(c) else -RETIENT # le temps qu'il se dessine à part
		_semer(c, t, cote if d_ou < 0 else d_ou)
	pire = maxi(pire, Time.get_ticks_usec() - t0)


## Le côté de l'encoche de l'arbre `t` : celui que l'on sait, sinon le sien.
func cote_de(c: Vector2i, t: Vector4i) -> int:
	return _cotes.get(c, Felling.own_side(t))


## L'arbre `avant` vient d'être abattu et tombe vers `sens` (Felling.way) : la chute part
## quand elle et la souche sont prêtes ; d'ici là, l'arbre reste debout.
func tomber(avant: Felling, sens: int) -> ArbreChute:
	var t0 := Time.get_ticks_usec()
	var c := cellule_de(avant.tree)
	if _chutes.has(c):
		_chutes[c].queue_free()
	var chute := ArbreChute.new()
	chute.foret = foret
	chute.avant = avant
	chute.sens = sens
	add_child(chute)
	_chutes[c] = chute
	_frissons.erase(c)
	_devines.erase(c)
	revoir(c)
	var avance: Dictionary = _avances.get(c, {})
	_lacher(c)
	var d_avance: bool = not avance.is_empty() and not avance.has("tache") and avance["feuilles_la"] == avant.leaves \
		and avance["cote"] == cote_de(c, avant.tree)
	if d_avance:
		chute.monter(avance)
	chute.travail = _lancer_chute(avant, sens, d_avance)
	pire = maxi(pire, Time.get_ticks_usec() - t0)
	return chute


# --- Chaque image -------------------------------------------------------------------------

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	copeaux.avancer(delta, foret.allure.vent.normalized() * (0.35 + foret.allure.vent.length()))
	for c: Vector2i in _devines.keys():
		_devines[c] += delta
		if _devines[c] > DEVINE:
			_devines.erase(c)
	_frissonner(delta)
	_recevoir()
	_montrer_prets(delta)
	_lire(delta)
	_ranger(delta)
	pire = maxi(pire, Time.get_ticks_usec() - t0)


## Les calculs finis.
func _recevoir() -> void:
	for c: Vector2i in _travaux.keys():
		var t: Array = _travaux[c]
		if WorkerThreadPool.is_task_completed(t[0]):
			WorkerThreadPool.wait_for_task_completion(t[0])
			_travaux.erase(c)
			_garder_dessins(t[1])
			t[1]["attend"] = 0.0
			_prets[c] = t[1]
	for c: Vector2i in _chutes.keys():
		if not is_instance_valid(_chutes[c]):
			_chutes.erase(c)
			continue
		var chute: ArbreChute = _chutes[c]
		if chute.travail.is_empty() or not WorkerThreadPool.is_task_completed(chute.travail[0]):
			continue
		WorkerThreadPool.wait_for_task_completion(chute.travail[0])
		var out: Dictionary = chute.travail[1]
		chute.travail = []
		chute.sols_dessous = out["sols"]
		if not chute.montee:
			_garder_dessins(out)
			chute.monter(out)
			break # une par image : la souche et le départ viendront à la suivante
	for c: Vector2i in _avances.keys():
		var x: Dictionary = _avances[c]
		if x.has("tache") and WorkerThreadPool.is_task_completed(x["tache"]):
			WorkerThreadPool.wait_for_task_completion(x["tache"])
			_garder_dessins(x["out"])
			_avances[c] = x["out"]
	for i in range(_perdues.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_perdues[i]):
			WorkerThreadPool.wait_for_task_completion(_perdues[i])
			_perdues.remove_at(i)


func _garder_dessins(out: Dictionary) -> void:
	for nom: int in out["dessins"]:
		if not _dessins.has(nom):
			_dessins[nom] = out["dessins"][nom]
	out.erase("dessins")


func _montrer_prets(delta: float) -> void:
	var n := 0
	for c: Vector2i in _prets.keys():
		var r: Dictionary = _prets[c]
		var f: Felling = r["f"]
		r["attend"] += delta
		if _chutes.has(c):
			if not f.leaves.is_empty() and _a_lire.has(c):
				_prets.erase(c) # lu avant le dernier coup
				continue
			if not _chutes[c].prete():
				continue # la souche paraît quand l'arbre part, pas avant
		elif f.log_count() == 1 and f.logs[0] and not f.leaves.is_empty() and not f.carries and r["attend"] < RETIENT \
				and (_arbres.has(c) or foret._entier_de_region(c)):
			continue # son dernier coup, deviné : le message de la chute arrive
		if n >= PAR_IMAGE:
			break
		n += 1
		_prets.erase(c)
		_montrer(c, r)
		if _chutes.has(c):
			_chutes[c].partir()
			_chutes.erase(c)


func _lire(_delta: float) -> void:
	for c: Vector2i in _a_lire.keys():
		if _travaux.size() >= TACHES:
			return
		if _travaux.has(c):
			continue # il se relira une fois fini
		_a_lire.erase(c)
		var k := ForetView._region_de(c)
		var t := WorldFeatures.tree_cell(foret.world.shape, c.x, c.y)
		if t.w == 0 or not foret._regions.has(k):
			continue
		_travaux[c] = _lancer(c, t)


func _lancer(c: Vector2i, t: Vector4i) -> Array:
	var out := {}
	var shape := foret.world.shape
	var edits := foret.world.edits
	var pose := ForetView.pose_de(shape, foret.allure, t, foret.buissons)
	var dessins := _dessins_de(pose[0])
	var cote := cote_de(c, t)
	var ombre := foret.allure.distance_arbre_horizon() > 0.0
	return [WorkerThreadPool.add_task(func() -> void: preparer(Felling.read(shape, edits, t), pose, cote, dessins, ombre, out), true), out]


## `sens` : vers où il tombe, s'il tombe déjà ; `montee` : ses maillages sont faits, reste
## le sol qui l'attend.
func _lancer_chute(f: Felling, sens := PAS_ENCORE, montee := false) -> Array:
	var out := {}
	var shape := foret.world.shape
	var edits := foret.world.edits
	var pose := ForetView.pose_de(shape, foret.allure, f.tree, foret.buissons)
	var dessins := _dessins_de(pose[0])
	var cote := cote_de(cellule_de(f.tree), f.tree)
	ShownGround.prepare_tables()
	return [WorkerThreadPool.add_task(func() -> void:
		if not montee:
			preparer_chute(f, pose, cote, dessins, out)
		if sens != PAS_ENCORE:
			out["sols"] = ArbreChute.sols(shape, edits, f.tree, sens), true), out]


## Les trois dessins de cet arbre (ForetView.PRES, LOIN, OMBRE) : déjà rangés, ou les
## tableaux de l'allure, à ranger dans le fil.
func _dessins_de(cle: int) -> Dictionary:
	var out := {}
	for rang: int in [ForetView.PRES, ForetView.LOIN, ForetView.OMBRE]:
		var nom := cle * 4 + rang
		out[nom] = _dessins[nom] if _dessins.has(nom) else _tableaux(cle, rang)
	return out


func _tableaux(cle: int, rang: int) -> Array:
	var a := foret.allure
	if cle == ForetView.CLE_BUISSON:
		return ArbreMesh.tableaux(a.maillage_buisson(rang != ForetView.PRES))
	if rang == ForetView.OMBRE:
		return ArbreMesh.tableaux(a.maillage_arbre_ombre(cle / 2, cle % 2))
	return ArbreMesh.tableaux(a.maillage_arbre(cle / 2, cle % 2, rang == ForetView.LOIN))


func _frissonner(delta: float) -> void:
	for c: Vector2i in _frissons.keys():
		_frissons[c] += delta
		if _arbres.has(c):
			if _frissons[c] < 0.0:
				_frissons[c] = 0.0 # il vient d'être dessiné à part
			var fini: bool = _frissons[c] >= WS.CROWN_SHAKE
			for m: GeometryInstance3D in (_arbres[c]["node"] as Node).find_children("*", "GeometryInstance3D", true, false):
				m.set_instance_shader_parameter("frisson", -1.0 if fini else _frissons[c])
			if fini:
				_frissons.erase(c)
		elif _frissons[c] >= 0.0:
			_frissons.erase(c)


func _semer(c: Vector2i, t: Vector4i, cote: int) -> void:
	var o := Vector3(t.x + 0.5, t.z, t.y + 0.5)
	if foret.player == null or not is_instance_valid(foret.player) or o.distance_to(foret.player.global_position) > COPEAUX_LOIN:
		return
	var pose := ForetView.pose_de(foret.world.shape, foret.allure, t, foret.buissons)
	var d := dessin(pose[0], ForetView.PRES)
	var v := Vector2.from_angle(TAU * cote / Felling.WAYS)
	var vers := Vector3(v.x, 0.0, v.y)
	var h := ArbreTaille.hauteur((pose[1] as Transform3D).origin.y - t.z)
	var de := o + Vector3(vers.x * 0.32, h + 0.05, vers.z * 0.32)
	if _arbres.has(c) and _arbres[c]["coupe"] != null and cote == cote_de(c, t):
		de = o + (_arbres[c]["coupe"] as ArbreTaille.Coupe).bord + Vector3.UP * 0.05
	# Le sol que l'on touche, là où ils retombent : le relire serait trop long d'un coup.
	var sol := (pose[1] as Transform3D).origin.y
	if foret.world.relief != null:
		var sous: float = foret.world.relief.ray_distance(de + vers * 0.7 + Vector3.UP * 0.5, Vector3.DOWN, 4.0)
		if sous < INF:
			sol = de.y + 0.5 - sous
	var nu: Color = ArbreTaille.BOIS_NU[int(d.ecorce.get_luminance() > ArbreTaille.ECORCE_CLAIRE)][0]
	copeaux.eclater(de, vers, foret.allure.copeaux(), nu.srgb_to_linear(), sol)
	copeaux.effeuiller(Vector3(o.x, t.w - 0.4, o.z), 2.1, FEUILLES_PAR_COUP, d.feuille, pose[2], (pose[1] as Transform3D).origin.y)


## Le sol que l'on touche juste sous `p` (ou un peu au-dessus), pour ce qui y retombe.
func _sol_sous(p: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 12.0, ReliefView.AIM_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(q)


func dessin(cle: int, rang: int) -> DessinArbre:
	var nom := cle * 4 + rang
	if not _dessins.has(nom):
		_dessins[nom] = DessinArbre.new(_tableaux(cle, rang))
	return _dessins[nom]


# --- Le calcul (thread) ---------------------------------------------------------------

## Vrai pour un arbre abattu dont il ne reste que la souche.
static func est_souche(f: Felling) -> bool:
	return f.leaves.is_empty() and f.log_count() == 1 and f.logs[0]


## Ce qui reste du tronc quand il se prend bloc par bloc : [bas, haut] de chaque morceau,
## au-dessus du bas du premier rondin.
static func morceaux_de(f: Felling) -> Array:
	var n := f.logs.size()
	var out := []
	for i in n:
		if not f.logs[i]:
			continue
		if not out.is_empty() and out[-1][1] == float(i):
			out[-1][1] = float(i + 1)
		else:
			out.append([-INF if i == 0 else float(i), float(i + 1)])
	if f.logs[n - 1]:
		out[-1][1] = INF
	return out


static func centres(blocs: Array[Vector3i], o: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in blocs:
		out.append(Vector3(p) + Vector3.ONE * 0.5 - o)
	return out


static func _ranger_dessins(dessins: Dictionary, out: Dictionary) -> Dictionary:
	var d := {}
	out["dessins"] = {}
	for nom: int in dessins:
		if dessins[nom] is DessinArbre:
			d[nom % 4] = dessins[nom]
		else:
			d[nom % 4] = DessinArbre.new(dessins[nom])
			out["dessins"][nom] = d[nom % 4]
	return d


## Où l'arbre se dresse, dans son repère (ArbreTaille).
static func place_de(t: Vector4i, pose: Array) -> Transform3D:
	var p: Transform3D = pose[1]
	return Transform3D(p.basis, p.origin - Vector3(t.x + 0.5, t.z, t.y + 0.5))


## Le dessin de l'arbre `f` tel qu'il est : {f, pose, coupe, bois (de près, de loin),
## feuilles (null : la couronne entière, celle que tous partagent), ombre (null : la sienne,
## entière), boules (feuilles seules), volume (visée), faces (de ce volume, celles du bois)}.
static func preparer(f: Felling, pose: Array, cote: int, dessins: Dictionary, ombre: bool, out: Dictionary) -> void:
	var d := _ranger_dessins(dessins, out)
	var t := f.tree
	var la := place_de(t, pose)
	var o := Vector3(t.x + 0.5, t.z, t.y + 0.5)
	out.merge({"f": f, "cote": cote, "pose": pose, "la": la, "coupe": null, "bois": [], "feuilles": null, "ombre": null, "boules": {}, "volume": null})
	var part := f.notch()
	var garde := ArbreTaille.Garde.TOUT
	var morceaux := []
	if part > 0.0:
		garde = ArbreTaille.Garde.ENCOCHE
	elif f.log_count() == 1 and f.logs[0] and (est_souche(f) or not f.carries): # bâtir au-dessus d'une souche n'y change rien
		garde = ArbreTaille.Garde.SOUCHE
		part = WS.NOTCH_MOST
	elif f.log_count() < f.logs.size():
		morceaux = morceaux_de(f)
	var h := ArbreTaille.hauteur(la.origin.y)
	for rang: int in [ForetView.PRES, ForetView.LOIN]:
		if f.log_count() == 0:
			out["bois"].append(ArbreTaille.new())
		elif morceaux.is_empty():
			var k := ArbreTaille.coupe_de(d[rang], la, cote, part, h) if garde != ArbreTaille.Garde.TOUT else null
			if rang == ForetView.PRES:
				out["coupe"] = k
			out["bois"].append(_souche(d[rang], la, k, h, rang) if garde == ArbreTaille.Garde.SOUCHE
				else ArbreTaille.bois(d[rang], la, k, garde, rang == ForetView.PRES))
		else:
			out["bois"].append(ArbreTaille.bois_en_morceaux(d[rang], la, morceaux))
		if f.logs[0]:
			(out["bois"][-1] as ArbreTaille).enraciner()
	var parties := centres(f.gone, o)
	var restent := centres(f.leaves, o)
	var faces: PackedVector3Array = (out["bois"][0] as ArbreTaille).pos.duplicate()
	out["faces"] = faces.size() / 3
	if parties.is_empty():
		faces.append_array(la * (d[ForetView.PRES] as DessinArbre).pos)
	else:
		var seules: Array[int] = []
		out["feuilles"] = [ArbreTaille.feuilles(d[ForetView.PRES], la, parties, restent, seules),
			ArbreTaille.feuilles(d[ForetView.LOIN], la, parties, restent)]
		for i in seules:
			out["boules"][f.leaves[i]] = true
		faces.append_array((out["feuilles"][0] as ArbreTaille).pos)
	if ombre and pose[0] != ForetView.CLE_BUISSON and garde != ArbreTaille.Garde.SOUCHE and (not parties.is_empty() or not morceaux.is_empty()):
		# L'ombre à part, comme celle des arbres entiers : elle ne saute pas au premier coup.
		var m := ArbreTaille.new()
		if not morceaux.is_empty():
			m.ajouter(ArbreTaille.bois_en_morceaux(d[ForetView.OMBRE], la, morceaux))
		elif f.log_count() > 0:
			m.ajouter(ArbreTaille.bois(d[ForetView.OMBRE], la, null, ArbreTaille.Garde.TOUT))
		m.ajouter(ArbreTaille.feuilles(d[ForetView.OMBRE], la, parties, restent) if not parties.is_empty() else _entieres(d[ForetView.OMBRE], la))
		out["ombre"] = m
	if not faces.is_empty():
		out["volume"] = TriangleMesh.new()
		(out["volume"] as TriangleMesh).create_from_faces(faces)


## La souche coupée par `k` (null : rien de rond à cette hauteur, on coupe droit).
static func _souche(d: DessinArbre, la: Transform3D, k: ArbreTaille.Coupe, h: float, rang: int) -> ArbreTaille:
	if k == null:
		return ArbreTaille.bois_en_morceaux(d, la, [[-INF, h]])
	return ArbreTaille.bois(d, la, k, ArbreTaille.Garde.SOUCHE, rang == ForetView.PRES)


static func _entieres(d: DessinArbre, la: Transform3D) -> ArbreTaille:
	var t := ArbreTaille.new()
	t.pos = la * d.pos
	t.nrm = ArbreTaille.normales(d.nrm, la)
	t.col = d.col
	t.uv = d.uv
	return t


## Ce qui tombe de l'arbre `f`, lu avant le dernier coup : {cote, feuilles_la, pose, la, bois,
## feuilles (null : la couronne entière), charniere, rayon, haut}.
static func preparer_chute(f: Felling, pose: Array, cote: int, dessins: Dictionary, out: Dictionary) -> void:
	var d := _ranger_dessins(dessins, out)
	var pres: DessinArbre = d[ForetView.PRES]
	var t := f.tree
	var la := place_de(t, pose)
	var o := Vector3(t.x + 0.5, t.z, t.y + 0.5)
	out.merge({"cote": cote, "feuilles_la": f.leaves, "pose": pose, "la": la, "feuilles": null, "coupe": null,
		"charniere": Vector3(0, 1, 0), "rayon": 0.3})
	if f.stands():
		var k := ArbreTaille.coupe_de(pres, la, cote, WS.NOTCH_MOST, ArbreTaille.hauteur(la.origin.y))
		if k != null:
			out["coupe"] = k
			out["bois"] = ArbreTaille.bois(pres, la, k, ArbreTaille.Garde.HAUT)
			out["charniere"] = k.coeur
			out["rayon"] = k.rayon
		else:
			out["bois"] = ArbreTaille.bois_en_morceaux(pres, la, [[ArbreTaille.hauteur(la.origin.y), INF]])
	else: # d'avant : coupé au pied, ou réduit à sa souche ; elle reste s'il y a autre chose
		var m := morceaux_de(f)
		if f.logs[0] and f.log_count() > 1:
			m[0][0] = 1.0
		m = m.filter(func(x: Array) -> bool: return x[1] > x[0])
		out["bois"] = ArbreTaille.bois_en_morceaux(pres, la, m)
		out["charniere"] = Vector3(0, maxf(m[0][0], 0.0) if not m.is_empty() else 1.0, 0)
	if not f.gone.is_empty():
		out["feuilles"] = ArbreTaille.feuilles(pres, la, centres(f.gone, o), centres(f.leaves, o))
	out["envergures"] = ArbreChute.envergure(out, pres)


# --- Montrer (fil principal) ----------------------------------------------------------------

func _montrer(c: Vector2i, r: Dictionary) -> void:
	var f: Felling = r["f"]
	var t := f.tree
	var k := ForetView._region_de(c)
	if not foret._regions.has(k):
		return
	var tout := [f.logs, f.gone, f.carries, r["cote"]]
	if not est_souche(f):
		_oublier_souche(k, c) # elle est prise, ou l'arbre remis
	if _arbres.has(c) and _arbres[c]["tout"] == tout or not _arbres.has(c) and f.is_whole() and foret._entier_de_region(c):
		return # rien de neuf : un bloc d'à côté
	if est_souche(f) and _montrees.has(c) and not _arbres.has(c) and not foret._entier_de_region(c):
		return # rangée avec les autres, ou sous un jeune arbre : rien n'en a changé
	var pose: Array = r["pose"]
	var o := Vector3(t.x + 0.5, t.z, t.y + 0.5)
	var a: Dictionary = _arbres.get(c, {})
	if a.is_empty():
		a = {"node": Node3D.new(), "bois": null, "feuillage": null, "feuilles": null}
		(a["node"] as Node3D).name = "Entame_%d_%d" % [c.x, c.y]
		(a["node"] as Node3D).position = o
		add_child(a["node"])
	var allure := foret.allure
	var mat := allure.matiere_chute()
	var loin := allure.distance_arbre_loin()
	var a_part: bool = pose[0] != ForetView.CLE_BUISSON and allure.distance_arbre_horizon() > 0.0
	var souche := est_souche(f)
	# Le bois change à chaque coup ; il est léger.
	if a["bois"] != null:
		(a["bois"] as Node).free()
	a["bois"] = Node3D.new()
	(a["node"] as Node).add_child(a["bois"])
	for rang: int in [ForetView.PRES, ForetView.LOIN]:
		var b: ArbreTaille = r["bois"][rang]
		if not b.est_vide():
			var m := poser(a["bois"], b.maillage(), Transform3D.IDENTITY, pose[2], mat, loin, rang)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if a_part and not souche else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Le feuillage et l'ombre, seulement si une feuille, ou un bloc du tronc, y a changé.
	var signature := [f.gone, r["ombre"] == null, f.logs if r["ombre"] != null else []]
	if a["feuilles"] != signature:
		a["feuilles"] = signature
		if a["feuillage"] != null:
			(a["feuillage"] as Node).free()
		a["feuillage"] = Node3D.new()
		(a["node"] as Node).add_child(a["feuillage"])
		_poser_feuillage(a["feuillage"], r, mat, loin, a_part and not souche)
		_arbres[c] = a
		effacer(c, foret._est_efface(c))
	else:
		r["boules"] = a["boules"] # les mêmes, déjà posées
	a["tout"] = tout
	a["f"] = f
	a["coupe"] = r["coupe"]
	a["boules"] = r["boules"]
	a["faces"] = r["faces"]
	if r["volume"] == null:
		foret._volumes.erase(c)
		a["e"] = []
	else:
		foret._volumes[c] = r["volume"]
		a["e"] = [c, Transform3D(Basis.IDENTITY, o), Transform3D(Basis.IDENTITY, -o), t]
	_arbres[c] = a
	foret._cacher(c)
	foret.montrees += 1
	if not f.is_whole():
		foret.repousses.interrompre(c)
		if not souche:
			foret.repousses.ceder(c)
	if f.is_whole():
		_cotes.erase(c)
		(a["node"] as Node3D).visible = not foret.repousses.accueillir(c)
		if (a["node"] as Node3D).visible:
			foret._dirty[k] = true # il rentre dans sa région, qui l'oubliera ici
	elif f.log_count() == 0 and f.leaves.is_empty():
		_cotes.erase(c)
		oublier(c)
	elif souche:
		(a["node"] as Node3D).visible = not foret.repousses.souche_a_part(c)
		_ajouter_souche(k, c, t)
	elif f.log_count() == 2 and f.stands() and f.notch() > 0.0 and not _avances.has(c):
		# Au prochain coup il tombe : sa chute se prépare maintenant.
		var x := _lancer_chute(f)
		_avances[c] = {"tache": x[0], "out": x[1], "feuilles_la": [], "cote": -1}


## L'arbre entier de la cellule `c`, caché le temps qu'il grandisse (Repousses), se montre.
func montrer_entier(c: Vector2i) -> void:
	if _arbres.has(c):
		(_arbres[c]["node"] as Node3D).visible = true
		if est_entier(c):
			foret._dirty[ForetView._region_de(c)] = true


func _poser_feuillage(node: Node3D, r: Dictionary, mat: Material, loin: float, a_part: bool) -> void:
	var f: Felling = r["f"]
	var pose: Array = r["pose"]
	if f.leaves.is_empty():
		return
	for rang: int in [ForetView.PRES, ForetView.LOIN]:
		var m: ArrayMesh = null
		var la := Transform3D.IDENTITY
		if r["feuilles"] == null:
			m = dessin(pose[0], rang).maillage_feuilles()
			la = r["la"]
		elif not (r["feuilles"][rang] as ArbreTaille).est_vide():
			m = (r["feuilles"][rang] as ArbreTaille).maillage()
		if m != null:
			var mmi := poser(node, m, la, pose[2], mat, loin, rang)
			if a_part:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if a_part and (r["ombre"] == null or not (r["ombre"] as ArbreTaille).est_vide()):
		var o := poser(node, foret.allure.maillage_arbre_ombre(pose[0] / 2, pose[0] % 2), r["la"], pose[2], mat, 0.0, ForetView.PRES) \
			if r["ombre"] == null else poser(node, (r["ombre"] as ArbreTaille).maillage(), Transform3D.IDENTITY, pose[2], mat, 0.0, ForetView.PRES)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		o.visibility_range_end = foret.allure.distance_arbre_ombre()
	if not (r["boules"] as Dictionary).is_empty():
		_poser_boules(node, r, loin)


## Les feuilles que le dessin de l'arbre ne montre plus : la boule des feuilles posées, à la
## couleur de cet arbre-là. `boules` reçoit leur place et leur rayon.
func _poser_boules(node: Node3D, r: Dictionary, loin: float) -> void:
	var allure := foret.allure
	var pose: Array = r["pose"]
	var t: Vector4i = (r["f"] as Felling).tree
	var posees := {}
	for p: Vector3i in r["boules"]:
		SurfaceProps._append_blob(SurfaceProps.seed_of(foret.world.shape), p, posees)
	var tampon := PackedFloat32Array(posees[PropMeshes.Kind.LEAF_BLOB])
	var teinte := Color(0, 0, 0)
	if allure.matiere_feuilles() == allure.matiere_arbre():
		var ici := dessin(pose[0], ForetView.PRES).feuille
		var boule := _couleur_boule()
		teinte = Color(pose[2].r * ici.r / boule.r, pose[2].g * ici.g / boule.g, pose[2].b * ici.b / boule.b)
	var cases: Array = (r["boules"] as Dictionary).keys()
	for i in range(0, tampon.size(), SurfaceProps.FLOATS_PER_INSTANCE):
		r["boules"][cases[i / SurfaceProps.FLOATS_PER_INSTANCE]] = [Vector3(tampon[i + 3], tampon[i + 7], tampon[i + 11]), Vector3(tampon[i], tampon[i + 4], tampon[i + 8]).length()]
		tampon[i + 3] -= t.x + 0.5
		tampon[i + 7] -= t.z
		tampon[i + 11] -= t.y + 0.5
		tampon[i + 12] = teinte.r
		tampon[i + 13] = teinte.g
		tampon[i + 14] = teinte.b
	foret._instances(node, tampon, allure.maillage_vegetal(PropMeshes.Kind.LEAF_BLOB), allure.matiere_feuilles(), 0.0, loin).name = "Boules"
	foret._instances(node, tampon, allure.maillage_vegetal(PropMeshes.Kind.LEAF_BLOB_FAR), allure.matiere_feuilles(), loin, 0.0).name = "BoulesLoin"


var _boule := Color(0, 0, 0)

func _couleur_boule() -> Color:
	if _boule.r <= 0.0:
		_boule = DessinArbre._moyenne(ArbreMesh.tableaux(foret.allure.maillage_vegetal(PropMeshes.Kind.LEAF_BLOB))[Mesh.ARRAY_COLOR])
	return _boule


func poser(node: Node3D, m: Mesh, la: Transform3D, teinte: Color, mat: Material, loin: float, rang: int) -> MultiMeshInstance3D:
	var un := {}
	ForetView._ajouter(un, 0, la, teinte)
	return foret._instances(node, PackedFloat32Array(un[0]), m, mat, loin if rang == ForetView.LOIN else 0.0,
		loin if rang == ForetView.PRES else 0.0)


# --- Les souches, rangées par région ---------------------------------------------------------

func _ajouter_souche(k: Vector2i, c: Vector2i, t: Vector4i) -> void:
	if not _souches.has(k):
		_souches[k] = {}
	_souches[k][c] = t
	_a_ranger[k] = CALME


func _oublier_souche(k: Vector2i, c: Vector2i) -> void:
	if (_souches.get(k, {}) as Dictionary).erase(c):
		_montrees.erase(c)
		if not _arbres.has(c):
			foret._volumes.erase(c)
		_retirer(k, c)
		_a_ranger[k] = CALME


## Les souches de la région se rangent sans attendre : un jeune arbre va cacher celle de la
## cellule `c`, ou la rendre (Repousses.souches_montrees).
func reranger(k: Vector2i, c: Vector2i) -> void:
	if (_souches.get(k, {}) as Dictionary).has(c):
		_a_ranger[k] = 0.0


func _pose(c: Vector2i, t: Vector4i) -> Array:
	if not _poses.has(c):
		_poses[c] = ForetView.pose_de(foret.world.shape, foret.allure, t, foret.buissons)
	return _poses[c]


## Ôte tout de suite une souche du maillage de sa région, qui se refera à son heure.
func _retirer(k: Vector2i, c: Vector2i) -> void:
	if not _rangees.has(k) or not (_rangees[k]["plages"] as Dictionary).has(c):
		return
	var r: Dictionary = _rangees[k]
	for rang: int in [ForetView.PRES, ForetView.LOIN]:
		var b: ArbreTaille = r["bois"][rang]
		var ou: Vector2i = r["plages"][c][rang]
		for i in ou.y:
			b.pos[ou.x + i] = b.pos[ou.x]
		((r["node"] as Node).get_child(rang) as MultiMeshInstance3D).multimesh.mesh = b.maillage()
	r["plages"].erase(c)


func _ranger(delta: float) -> void:
	for k: Vector2i in _rangements.keys():
		var t: Array = _rangements[k]
		if WorkerThreadPool.is_task_completed(t[0]):
			WorkerThreadPool.wait_for_task_completion(t[0])
			_rangements.erase(k)
			_montrer_rangee(k, t[1])
			return # assez pour cette image
	if not _travaux.is_empty() or not _prets.is_empty() or not _a_lire.is_empty():
		return
	for k: Vector2i in _a_ranger.keys():
		_a_ranger[k] -= delta
		if (_a_ranger[k] > 0.0 and not foret.presse) or _rangements.has(k) or not _rangements.is_empty():
			continue
		_a_ranger.erase(k)
		var liste := []
		var dessins := {}
		for c: Vector2i in _souches.get(k, {}):
			var pose := _pose(c, _souches[k][c])
			liste.append([c, _souches[k][c], pose, cote_de(c, _souches[k][c]), foret.repousses.cache_souche(c)])
			dessins.merge(_dessins_de(pose[0]))
		var out := {}
		_rangements[k] = [WorkerThreadPool.add_task(func() -> void: ranger(liste, dessins, ForetView.milieu_de(k), out)), out]
		return


## Toutes les souches de `liste` [[cellule, arbre, pose, côté, cachée], …] en deux maillages, de
## près et de loin, autour de `centre` ; une souche cachée ne se dessine pas, mais se vise
## (thread).
static func ranger(liste: Array, dessins: Dictionary, centre: Vector3, out: Dictionary) -> void:
	out.merge({"dessins": {}, "bois": [ArbreTaille.new(), ArbreTaille.new()], "plages": {}, "entrees": {}, "volumes": {}, "cachees": {}})
	for x: Array in liste:
		var cachee: bool = x.size() > 4 and x[4]
		if cachee:
			out["cachees"][x[0]] = true
		var t: Vector4i = x[1]
		var la := place_de(t, x[2])
		var o := Vector3(t.x + 0.5, t.z, t.y + 0.5)
		var h := ArbreTaille.hauteur(la.origin.y)
		for rang: int in [ForetView.PRES, ForetView.LOIN]:
			var nom: int = x[2][0] * 4 + rang
			var d: Variant = out["dessins"].get(nom, dessins[nom])
			if not d is DessinArbre:
				d = DessinArbre.new(d)
				out["dessins"][nom] = d
			var b := _souche(d, la, ArbreTaille.coupe_de(d, la, x[3], WS.NOTCH_MOST, h), h, rang)
			if not cachee:
				var tout: ArbreTaille = out["bois"][rang]
				if rang == ForetView.PRES:
					out["plages"][x[0]] = []
				out["plages"][x[0]].append(Vector2i(tout.pos.size(), b.pos.size()))
				tout.ajouter(b, o - centre)
				tout.enraciner(o - centre)
			if rang == ForetView.PRES:
				var v := TriangleMesh.new()
				v.create_from_faces(b.pos)
				out["volumes"][x[0]] = v
				out["entrees"][x[0]] = [x[0], Transform3D(Basis.IDENTITY, o), Transform3D(Basis.IDENTITY, -o), t]


func _montrer_rangee(k: Vector2i, r: Dictionary) -> void:
	_garder_dessins(r)
	_effacer_rangee(k)
	if not foret._regions.has(k):
		return
	var ici: Dictionary = _souches.get(k, {})
	if not (r["bois"][0] as ArbreTaille).est_vide():
		var node := Node3D.new()
		node.name = "Souches_%d_%d" % [k.x, k.y]
		node.position = ForetView.milieu_de(k)
		add_child(node)
		_rangees[k] = {"node": node, "bois": r["bois"], "plages": r["plages"]}
		var fin := foret.allure.distance_arbre_loin() + ForetView.REGION * 0.5
		for rang: int in [ForetView.PRES, ForetView.LOIN]:
			var m := poser(node, (r["bois"][rang] as ArbreTaille).maillage(), Transform3D.IDENTITY, Color.WHITE, foret.allure.matiere_chute(), fin, rang)
			if rang == ForetView.LOIN:
				m.visibility_range_end = SOUCHES_FIN + ForetView.REGION * 0.5
		for c: Vector2i in (r["plages"] as Dictionary).keys():
			if not ici.has(c):
				_retirer(k, c) # prise pendant que la région se rangeait
	for c: Vector2i in r["entrees"]:
		if ici.has(c):
			_montrees[c] = r["entrees"][c]
			foret._volumes[c] = r["volumes"][c]
			if _arbres.has(c) and est_souche(_arbres[c]["f"]):
				_arbres[c]["node"].queue_free()
				_arbres.erase(c)
	foret.repousses.souches_montrees(k, r["cachees"])
	foret.montrees += 1


# --- Avant d'en avoir besoin ----------------------------------------------------------------

## Un arbre entamé et un copeau, pour que la carte graphique les prépare (Prechauffe).
func exemplaires(node: Node3D) -> void:
	var bois := ArbreTaille.new()
	bois._triangle(Vector3.ZERO, Vector3.UP, Vector3.RIGHT, Vector3.BACK, Color(0.5, 0.4, 0.3, 0.0), Vector2.ZERO)
	bois._triangle(Vector3.ZERO, Vector3.UP, Vector3.LEFT, Vector3.BACK, Color(0.3, 0.5, 0.2, 1.0), Vector2.ZERO)
	poser(node, bois.maillage(), Transform3D.IDENTITY, Color.WHITE, foret.allure.matiere_chute(), 0.0, ForetView.PRES)
	var c := Copeaux.new(foret.allure.matiere_chute())
	node.add_child(c)
	if foret.allure.distance_arbre_horizon() > 0.0:
		var o := poser(node, foret.allure.maillage_arbre_ombre(0, 0), Transform3D.IDENTITY, Color.WHITE, foret.allure.matiere_chute(), 0.0, ForetView.PRES)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	c.eclater(Vector3.ZERO, Vector3.RIGHT, 1, Color.WHITE, 0.0)
	c.avancer(0.1, Vector2.ZERO)
