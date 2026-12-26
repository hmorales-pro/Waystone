class_name ForetView
extends Node3D
## Arbres entiers, à toutes les distances où le terrain est montré : un
## maillage par essence et variante, instancié par région. Une fonction pure de
## la seed (les mêmes arbres que les blocs) ; un arbre entamé garde son dessin,
## taillé (ArbreTaille), et tombe quand on l'abat (ArbreChute). Les feuilles
## posées aussi, à toutes les distances : leur cube n'est jamais dessiné.

const REGION := 48 # multiple de WS.TREE_CELL
const TAILLE_MOYENNE := 5.0 # hauteur du tronc des maillages (blocs)
const CLE_BUISSON := 1002 # arbuste de paroi, à la place d'un arbre (Allure.maillage_buisson)
const CLE_FEUILLE := 1003 # feuille posée par un joueur
const PAROI_ECART := 2 # blocs de part et d'autre du pied, pour juger la pente
const PAROI_PENTE := 6 # dénivelé, d'un bord à l'autre, à partir duquel aucun arbre ne tient debout
const PAROI_PRES := 44.0 # blocs : au-delà, l'arbuste de paroi allégé
enum { PRES, LOIN, OMBRE } # les dessins d'un arbre (tableaux_de)
## Visée (aim) : jusqu'où la couronne dessinée dépasse sa cellule, de combien on
## entre dans le feuillage pour choisir le bloc, et à quelle distance du dessin
## ce bloc peut être (blocs).
const VISEE_DEBORD := 2.0
const VISEE_DEDANS := 0.35
const VISEE_ECART := 1.75

var world: World
var player: Node3D
var allure: Allure
var _jobs_max: int = VisualSettings.get_value("relief_jobs")
var buissons := false # fixé au démarrage, lu par les tâches
## Couronnes effacées devant l'œil : [cellule, part effacée, cœur (x, y, z)].
var _effaces: Array = []
## Pendant l'ouverture, sous le voile : tous les fils du calcul (Hud, ReliefView).
var presse := false
var _regions := {} # Vector2i -> Node3D
var montrees := 0 # régions montrées depuis le début (LeafFooting)
var _entiers := {} # région -> {cellule d'arbre -> [clé, Transform3D, inverse, Vector4i de l'arbre]}
var _volumes := {} # clé -> TriangleMesh : ce que la visée touche
var _jobs := {}
var _dirty := {}
var arbres := 0
## Arbres entamés, un par un : cellule -> {e (voir _entiers), node, etat}.
var _tailles := {}
var _a_revoir := {} # cellules d'arbre dont un bloc vient de changer
var _tableaux := {} # maillage -> ses tableaux (ArbreTaille)
var usec_taille := 0 # dernier arbre taillé
## Essai de la repousse, dessin seul : cellule d'arbre -> jours depuis la chute (1 : des
## pousses sur la souche, 2 : le même arbre, jeune). Aucune règle ne le remplit encore.
var pousses := {}
const REJETS := [[0.17, 0.35, 0.30], [0.13, 2.60, 0.42], [0.11, 4.55, 0.50]] # [taille, côté, penche]
const JEUNE := 0.50 # part de la taille de l'arbre
## Où était l'œil au dernier choix des rangs ; INF : à refaire.
var _choisi := Vector2.INF
const CHOIX_PAS := 1.5 # blocs
const OUVERTURE_TACHES := 8
const EFFACES_MAX := 4 # effaces[] du shader
const EFFACE_VITESSE := 6.0 # par seconde
const EFFACE_RECUL_MAX := 8.0 # blocs : au-delà, la caméra n'est plus derrière le Passeur
const EFFACE_AUTOUR := 2.4 # blocs
const EFFACE_DEVANT := 0.6 # blocs : une feuille si près de l'œil remplit l'écran


## Part (0 à 1) des régions à montrer autour du joueur qui le sont.
func avancement() -> float:
	if player == null or not is_instance_valid(player):
		return 0.0
	var c := cle(floori(player.global_position.x), floori(player.global_position.z))
	var rayon := ceili(float(WS.VIEW_DISTANCE) / REGION)
	var la := 0
	for z in range(-rayon, rayon + 1):
		for x in range(-rayon, rayon + 1):
			la += int(_regions.has(c + Vector2i(x, z)))
	return float(la) / float((2 * rayon + 1) * (2 * rayon + 1))


func _ready() -> void:
	world.block_changed.connect(_on_block_changed)
	buissons = allure.maillage_buisson() != null


func _exit_tree() -> void:
	for k: Vector2i in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()


static func cle(x: int, z: int) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(x, REGION), WorldFeatures.cell_of(z, REGION))


func is_idle() -> bool:
	return _jobs.is_empty() and _dirty.is_empty()


func _on_block_changed(p: Vector3i, _id: int) -> void:
	if _id == Blocks.LEAVES or world.shape.block_at(p.x, p.y, p.z) == Blocks.LEAVES:
		_salir(p) # une feuille posée, ou remise
	_a_revoir[Vector2i(WorldFeatures.cell_of(p.x, WS.TREE_CELL), WorldFeatures.cell_of(p.z, WS.TREE_CELL))] = true


func _salir(p: Vector3i) -> void:
	var k := cle(p.x, p.z)
	if _regions.has(k) or _jobs.has(k):
		_dirty[k] = true


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return
	_degager(delta)
	for a: Vector2i in _a_revoir:
		revoir(a)
	_a_revoir.clear()
	for k: Vector2i in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[k][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
			_montrer(k, _jobs[k][1], _jobs[k][2], _jobs[k][3])
			_jobs.erase(k)
	# Filet de sécurité : jamais d'arbre là où le terrain n'est pas dessiné (le
	# shader les fait pousser bien avant, voir al_pousse).
	var at := Vector2(player.global_position.x, player.global_position.z)
	if _choisi == Vector2.INF or at.distance_squared_to(_choisi) > CHOIX_PAS * CHOIX_PAS:
		_choisi = at
		for k: Vector2i in _regions:
			var o: Vector3 = _regions[k].position
			_regions[k].visible = at.distance_to(Vector2(o.x, o.z)) < WS.VIEW_DISTANCE + REGION * 0.5
		if allure.distance_arbre_horizon() > 0.0:
			_choisir(at)
	var c := cle(floori(player.global_position.x), floori(player.global_position.z))
	var rayon := ceili(float(WS.VIEW_DISTANCE) / REGION)
	for k: Vector2i in _regions.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > rayon + 1:
			_regions[k].queue_free()
			_regions.erase(k)
			_entiers.erase(k)
			for a: Vector2i in _tailles.keys():
				if _region_de(a) == k:
					_oublier(a)
	for k: Vector2i in _dirty.keys():
		if not _jobs.has(k) and _jobs.size() < _jobs_max + 2:
			_dirty.erase(k)
			_lancer(k)
	for r in rayon + 1:
		for z in range(-r, r + 1):
			for x in ([-r, r] if absi(z) != r else range(-r, r + 1)):
				var k := c + Vector2i(x, z)
				if _jobs.size() < (OUVERTURE_TACHES if presse else _jobs_max) and not _regions.has(k) and not _jobs.has(k):
					_lancer(k)


func _lancer(k: Vector2i) -> void:
	var out := {}
	var entiers := {}
	var entames := {}
	var shape := world.shape
	var edits := world.edits
	var a := allure
	var r := buissons
	_jobs[k] = [WorkerThreadPool.add_task(func() -> void: planter(shape, edits, a, k, out, r, entiers, entames), presse), out, entiers, entames]


## Arbres de la région `k` : clé (essence × 2 + variante, ou CLE_…) -> tampon.
## `entiers` reçoit, par cellule, les arbres dessinés d'un seul maillage.
static func planter(shape: WorldShape, edits: ChunkEdits, a: Allure, k: Vector2i, out: Dictionary, p_buissons := false,
		entiers := {}, entames := {}) -> void:
	var travail := {}
	var n := REGION / WS.TREE_CELL
	var r := WS.TREE_CROWN_RADIUS
	for cz in range(k.y * n, k.y * n + n):
		for cx in range(k.x * n, k.x * n + n):
			var t := WorldFeatures.tree_cell(shape, cx, cz)
			if t.w == 0:
				continue
			var lo := Vector3i(t.x - r, t.z, t.y - r)
			var hi := Vector3i(t.x + r, t.w + 1, t.y + r)
			var p := pose_de(shape, a, t, p_buissons)
			if edits.has_edits_in(lo, hi) and not Felling.read(shape, edits, t).is_whole():
				entames[Vector2i(cx, cz)] = t
				continue
			_ajouter(travail, p[0], p[1], p[2])
			entiers[Vector2i(cx, cz)] = [p[0], p[1], (p[1] as Transform3D).affine_inverse(), t]
	var posees := {}
	var coin := k * REGION
	var modifs := edits.collect_columns(coin, coin + Vector2i.ONE * (REGION - 1))
	for p: Vector3i in modifs:
		if modifs[p] == Blocks.LEAVES:
			SurfaceProps._append_blob(SurfaceProps.seed_of(shape), p, posees)
	if not posees.is_empty():
		travail[CLE_FEUILLE] = posees[PropMeshes.Kind.LEAF_BLOB]
	for cle_: int in travail:
		out[cle_] = PackedFloat32Array(travail[cle_])


## Quel arbre l'allure dessine pour `t` : [clé du maillage, où il se dresse, teinte].
static func pose_de(shape: WorldShape, a: Allure, t: Vector4i, p_buissons: bool) -> Array:
	var h := WorldFeatures.hash2(WS.PROPS_SEED_SALT, t.x, t.y)
	var h2 := WorldFeatures.hash2(WS.PROPS_SEED_SALT + 1, t.x, t.y)
	var contree := shape.column(t.x, t.y).y
	var taille := float(t.w - t.z) / TAILLE_MOYENNE
	var x := t.x + 0.5
	var z := t.y + 0.5
	var pied := Vector3(x, ReliefMesh.surface_y(shape, x, z), z)
	if p_buissons:
		# En pleine paroi, un arbre droit flotterait : un arbuste accroché à la
		# roche tient sa place (ses blocs, eux, sont toujours là).
		var vide := vers_le_vide(shape, t.x, t.y)
		if vide != Vector2i.ZERO: # +x du maillage
			var tour := Basis(Vector3.UP, atan2(float(-vide.y), float(vide.x)) + lerpf(-0.45, 0.45, float((h2 >> 8) & 0xFF) / 255.0))
			var ampleur := lerpf(0.90, 1.12, float(h2 & 0xFF) / 255.0)
			return [CLE_BUISSON, Transform3D(tour * Basis.from_scale(Vector3(ampleur, taille, ampleur)), pied), a.teinte_arbre(contree, h2)]
	var e := a.essence(contree, h & 0xFFFF)
	var large := taille * lerpf(0.90, 1.14, float(h2 & 0xFF) / 255.0)
	var penche := lerpf(0.0, 0.09, float((h2 >> 8) & 0xFF) / 255.0)
	var vers := float((h2 >> 16) & 0xFF) / 255.0 * TAU
	var b := Basis(Vector3(cos(vers), 0.0, sin(vers)), penche) \
		* Basis(Vector3.UP, float((h >> 10) & 0x3FF) / 1024.0 * TAU).scaled(Vector3(large, taille, large))
	return [e * 2 + (h2 >> 24) % 2, Transform3D(b, pied), a.teinte_arbre(contree, h2)]


## Le côté où la paroi tombe, en (x, z), si la pente y est trop forte pour qu'un
## arbre s'y dresse ; nul ailleurs.
static func vers_le_vide(shape: WorldShape, x: int, z: int) -> Vector2i:
	var e := PAROI_ECART
	var v := Vector2i(shape.column(x - e, z).x - shape.column(x + e, z).x, shape.column(x, z - e).x - shape.column(x, z + e).x)
	return v if absi(v.x) + absi(v.y) >= PAROI_PENTE else Vector2i.ZERO


# --- Arbres entamés -----------------------------------------------------------------

static func _region_de(c: Vector2i) -> Vector2i:
	return Vector2i(floori(float(c.x * WS.TREE_CELL) / REGION), floori(float(c.y * WS.TREE_CELL) / REGION))


## Un bloc de l'arbre de la cellule `c` a changé : il se redessine seul, tout de
## suite. Sa région n'est refaite que s'il y entre ou en sort.
func revoir(c: Vector2i) -> void:
	var k := _region_de(c)
	if not _regions.has(k):
		return
	var t := WorldFeatures.tree_cell(world.shape, c.x, c.y)
	if t.w == 0:
		return
	var f := Felling.read(world.shape, world.edits, t)
	var dans_la_region: bool = (_entiers[k] as Dictionary).has(c)
	if f.is_whole():
		if not dans_la_region:
			_dirty[k] = true
		return
	if dans_la_region:
		_dirty[k] = true
	tailler(c, f)


## Vrai tant que l'arbre entier de la cellule est encore dessiné avec sa région.
func _entier_de_region(c: Vector2i) -> bool:
	var k := _region_de(c)
	return _entiers.has(k) and (_entiers[k] as Dictionary).has(c)


func _oublier(c: Vector2i) -> void:
	if _tailles.has(c):
		_tailles[c]["node"].queue_free()
		_volumes.erase(c)
		_tailles.erase(c)


## Ce qui reste du tronc, pour ArbreTaille : [bas, haut, part creusée], au-dessus du
## bas du premier rondin.
static func tranches_de(f: Felling) -> Array:
	var n := f.logs.size()
	if f.notch() > 0.0:
		# Le creux tout autour, tant que l'encoche d'un seul côté (Felling.notch) n'est pas dessinée.
		var part := float(n - f.log_count()) / float(maxi(n - 2, 1))
		return [[-INF, 1.0, 0.0], [1.0, INF, lerpf(ArbreTaille.CREUX_MIN, ArbreTaille.CREUX_MAX, part)]]
	if f.log_count() == n:
		return [[-INF, INF, 0.0]]
	var out := []
	for i in n:
		if not f.logs[i]:
			continue
		if not out.is_empty() and out[-1][1] == float(i):
			out[-1][1] = float(i + 1)
		else:
			out.append([-INF if i == 0 else float(i), float(i + 1), 0.0])
	if f.logs[n - 1]:
		out[-1][1] = INF
	return out


## Le dessin de l'allure pour `cle_`, de près, de loin, ou pour l'ombre.
func tableaux_de(cle_: int, rang: int) -> Array:
	var nom := cle_ * 4 + rang
	if not _tableaux.has(nom):
		var m: ArrayMesh
		if cle_ == CLE_BUISSON:
			m = allure.maillage_buisson(rang != PRES)
		elif rang == OMBRE:
			m = allure.maillage_arbre_ombre(cle_ / 2, cle_ % 2)
		else:
			m = allure.maillage_arbre(cle_ / 2, cle_ % 2, rang == LOIN)
		_tableaux[nom] = m.surface_get_arrays(0)
	return _tableaux[nom]


static func centres(blocs: Array[Vector3i], o: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in blocs:
		out.append(Vector3(p) + Vector3.ONE * 0.5 - o)
	return out


func tailler(c: Vector2i, f: Felling) -> void:
	var t0 := Time.get_ticks_usec()
	var t := f.tree
	var pose := pose_de(world.shape, allure, t, buissons)
	var o := Vector3(t.x + 0.5, t.z, t.y + 0.5)
	var la := Transform3D((pose[1] as Transform3D).basis, (pose[1] as Transform3D).origin - o)
	var node := Node3D.new()
	node.name = "Taille_%d_%d" % [c.x, c.y]
	node.position = o
	add_child(node)
	var tranches := tranches_de(f)
	var parties := centres(f.gone, o)
	var restent := centres(f.leaves, o)
	var loin := allure.distance_arbre_loin()
	var volume: TriangleMesh = null
	# L'ombre à part, comme celle des arbres entiers : elle ne saute pas au premier coup.
	var a_part: bool = pose[0] != CLE_BUISSON and allure.distance_arbre_horizon() > 0.0
	for rang: int in ([PRES, LOIN, OMBRE] if a_part else [PRES, LOIN]):
		var mt := ArbreTaille.tailler(tableaux_de(pose[0], rang), la, tranches, parties, restent)
		if mt.est_vide():
			continue
		var m := mt.maillage()
		if rang == PRES:
			volume = m.generate_triangle_mesh()
		var un := {}
		_ajouter(un, 0, Transform3D.IDENTITY, pose[2])
		var mmi := _instances(node, PackedFloat32Array(un[0]), m, allure.matiere_arbre(), loin if rang == LOIN else 0.0, loin if rang == PRES else 0.0)
		if rang == OMBRE:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mmi.visibility_range_end = allure.distance_arbre_ombre()
		elif a_part:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if pousses.has(c) and f.leaves.is_empty() and f.log_count() == 1 and f.logs[0]:
		_repousser(node, pose, la, int(pousses[c]), loin)
	_oublier(c)
	if volume == null:
		_tailles[c] = {"e": [], "node": node}
	else:
		_volumes[c] = volume
		_tailles[c] = {"e": [c, Transform3D(Basis.IDENTITY, o), Transform3D(Basis.IDENTITY, -o), t], "node": node}
	montrees += 1
	usec_taille = Time.get_ticks_usec() - t0


## Ce qui repousse d'une souche : le dessin de cet arbre-là, en petit.
func _repousser(node: Node3D, pose: Array, la: Transform3D, jours: int, loin: float) -> void:
	var un := {}
	if jours == 1:
		for r: Array in REJETS:
			var vers := Vector3.RIGHT.rotated(Vector3.UP, r[1])
			var b := Basis(vers.cross(Vector3.DOWN).normalized(), r[2]) * la.basis.scaled(Vector3.ONE * float(r[0]))
			_ajouter(un, 0, Transform3D(b, Vector3(0, 0.93, 0) + vers * 0.15), pose[2])
	else:
		_ajouter(un, 0, Transform3D(la.basis.scaled(Vector3.ONE * JEUNE), Vector3(0, 0.42, 0)), pose[2])
	for rang: int in ([PRES, LOIN] if jours > 1 else [PRES]):
		var m: Mesh = allure.maillage_buisson(rang != PRES) if pose[0] == CLE_BUISSON else allure.maillage_arbre(pose[0] / 2, pose[0] % 2, rang == LOIN)
		_instances(node, PackedFloat32Array(un[0]), m, allure.matiere_arbre(), loin if rang == LOIN else 0.0, loin if rang == PRES else 0.0)


## Blocs d'origine (bois et feuilles) de l'arbre `t` (WorldFeatures.tree_cell).
static func blocs_de(shape: WorldShape, t: Vector4i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var r := WS.TREE_CROWN_RADIUS
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var span := WorldFeatures.tree_span_in(t, t.x + dx, t.y + dz, 0)
			for y in range(span.x, span.y):
				out.append(Vector3i(t.x + dx, y, t.y + dz))
			for y in range(span.z, span.w):
				if shape.block_at(t.x + dx, y, t.y + dz) == Blocks.LEAVES:
					out.append(Vector3i(t.x + dx, y, t.y + dz))
	return out


## Quelqu'un vient de frapper l'arbre de la cellule `c`, dont l'encoche est du côté `cote`
## (Felling.side) : avant que ses blocs ne changent.
func frapper(_c: Vector2i, _cote: int) -> void:
	pass


## L'arbre `avant` vient d'être abattu et tombe vers `sens` (Felling.way).
func tomber(avant: Felling, sens: int) -> ArbreChute:
	if not _regions.has(_region_de(Vector2i(WorldFeatures.cell_of(avant.tree.x, WS.TREE_CELL), WorldFeatures.cell_of(avant.tree.y, WS.TREE_CELL)))):
		return null
	return ArbreChute.lancer(self, avant, sens)


# --- Visée -----------------------------------------------------------------------

## Feuillage visé de `from` dans la direction `dir` (unitaire), à `length` blocs
## au plus : {position, previous (case du côté du regard), distance}, ou {}. On
## vise ce qui est dessiné : la couronne d'un arbre entier (et le bloc de
## l'arbre le plus proche du point touché), la boule d'une feuille montrée seule
## (son cube). Une feuille d'un arbre entier qu'aucun trait ne montre là ne se
## vise pas, et ne cache rien ; un arbre effacé autour de l'œil (_degager) non plus.
func aim(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	var best := {}
	var near := length
	var to := from + dir * length
	var lo := from.min(to)
	var hi := from.max(to)
	for cz in range(floori((lo.z - VISEE_DEBORD) / WS.TREE_CELL), floori((hi.z + VISEE_DEBORD) / WS.TREE_CELL) + 1):
		for cx in range(floori((lo.x - VISEE_DEBORD) / WS.TREE_CELL), floori((hi.x + VISEE_DEBORD) / WS.TREE_CELL) + 1):
			var e := _entier(Vector2i(cx, cz))
			if e.is_empty() or _est_efface(Vector2i(cx, cz)):
				continue
			var d := distance_dessin(e, from, dir)
			if d >= near:
				continue
			var hit := _bloc_vise(e, from + dir * d, dir)
			if not hit.is_empty():
				near = d
				best = hit
				best["distance"] = d
	var seule := _feuille_seule(from, dir, near)
	return seule if not seule.is_empty() else best


## L'arbre entier de la cellule, ou [] (aucun, entamé, pas encore montré).
func _entier(c: Vector2i) -> Array:
	if _tailles.has(c):
		return _tailles[c]["e"]
	var k := _region_de(c)
	return (_entiers[k] as Dictionary).get(c, []) if _entiers.has(k) else []


## Distance, le long du rayon, où il touche l'arbre dessiné `e` ; INF sinon.
func distance_dessin(e: Array, from: Vector3, dir: Vector3) -> float:
	var v: TriangleMesh = _volumes.get(e[0])
	if v == null:
		return INF
	var inverse: Transform3D = e[2]
	var hit := v.intersect_ray(inverse * from, (inverse.basis * dir).normalized())
	return INF if hit.is_empty() else from.distance_to((e[1] as Transform3D) * (hit["position"] as Vector3))


## Le bloc de l'arbre `e` (encore là) le plus proche du point touché, ou {} si le
## dessin est trop loin de tout bloc (le bout d'une branche).
func _bloc_vise(e: Array, at: Vector3, dir: Vector3) -> Dictionary:
	if e.size() < 5:
		e.append(blocs_de(world.shape, e[3]))
	var dedans := at + dir * VISEE_DEDANS
	var best := VISEE_ECART
	var cell: Variant = null
	for p: Vector3i in e[4]:
		var d := dedans.distance_to(Vector3(p) + Vector3.ONE * 0.5)
		if d < best and Blocks.is_solid(world.get_block(p)):
			best = d
			cell = p
	if cell == null:
		return {}
	return {"position": cell, "previous": cell + ReliefView._side_of(at - Vector3(cell))}


## Première feuille montrée seule sur le rayon : posée par un joueur, reste d'un
## arbre entamé, ou région pas encore dessinée.
func _feuille_seule(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	var hit := world.get_voxel_tool().raycast(from, dir, length, BlockLibrary.FOLIAGE_MASK)
	if hit == null:
		return {} # le plus souvent : aucune feuille devant soi
	var cell := hit.position
	var pas := Vector3i(dir.sign())
	var suite := Vector3.INF # distance à la prochaine face, par axe
	var ecart := Vector3.INF
	for a in 3:
		if pas[a] != 0:
			ecart[a] = absf(1.0 / dir[a])
			suite[a] = (float(cell[a] + maxi(pas[a], 0)) - from[a]) / dir[a]
	var previous := hit.previous_position
	var d := hit.distance
	while d <= length:
		if world.get_block(cell) == Blocks.LEAVES and not dans_un_entier(cell):
			return {"position": cell, "previous": previous, "distance": d}
		var a := suite.min_axis_index()
		previous = cell
		cell[a] += pas[a]
		d = suite[a]
		suite[a] += ecart[a]
	return {}


## Une couronne qui se met entre l'œil et le Passeur, ou qui entoure l'œil,
## remplirait l'écran d'un aplat vert : elle s'efface (arbre.gdshader), son
## tronc et son ombre restent.
func _degager(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var oeil := cam.global_position
	var tete := player.global_position + Vector3.UP * WS.PLAYER_EYE_HEIGHT
	var recul := oeil.distance_to(tete)
	if recul > EFFACE_RECUL_MAX: # mode photo, caméra d'une capture : rien à dégager
		tete = oeil
		recul = 0.0
	var devant := {}
	var regard := -cam.global_basis.z
	var lo := oeil.min(tete)
	var hi := oeil.max(tete)
	for cz in range(floori((lo.z - VISEE_DEBORD) / WS.TREE_CELL), floori((hi.z + VISEE_DEBORD) / WS.TREE_CELL) + 1):
		for cx in range(floori((lo.x - VISEE_DEBORD) / WS.TREE_CELL), floori((hi.x + VISEE_DEBORD) / WS.TREE_CELL) + 1):
			var e := _entier(Vector2i(cx, cz))
			if e.is_empty() or hi.y < (e[1] as Transform3D).origin.y + 0.5 or lo.y > (e[3] as Vector4i).w + 5.0:
				continue
			if recul > 0.3 and distance_dessin(e, tete, (oeil - tete) / recul) < recul + 0.4 \
					or _feuille_au_nez(e, oeil, regard) or _entoure(e, oeil):
				devant[Vector2i(cx, cz)] = e
	if devant.is_empty() and _effaces.is_empty():
		return
	for i in range(_effaces.size() - 1, -1, -1):
		var la: bool = devant.erase(_effaces[i][0])
		_effaces[i][1] = move_toward(_effaces[i][1], 1.0 if la else 0.0, delta * EFFACE_VITESSE)
		if _effaces[i][1] <= 0.0 and not la:
			_effaces.remove_at(i)
	for c: Vector2i in devant:
		if _effaces.size() < EFFACES_MAX:
			var t: Vector4i = devant[c][3]
			_effaces.append([c, minf(1.0, delta * EFFACE_VITESSE), Vector3(t.x + 0.5, t.w, t.y + 0.5)])
	var u := PackedVector4Array()
	for e: Array in _effaces:
		u.append(Vector4(e[2].x, e[2].y, e[2].z, e[1]))
	u.resize(EFFACES_MAX) # part nulle : aucun arbre
	(allure.matiere_arbre() as ShaderMaterial).set_shader_parameter("effaces", u)


## Vrai si la couronne de la cellule `c` ne se voit plus : on ne vise pas au travers
## de l'écran une feuille que rien ne montre.
func _est_efface(c: Vector2i) -> bool:
	return _effaces.any(func(e: Array) -> bool: return e[0] == c and e[1] > 0.5)


## Vrai si une feuille de l'arbre `e` (pas son bois) est droit devant l'œil, tout
## contre lui : elle ne laisserait voir qu'un aplat vert.
func _feuille_au_nez(e: Array, oeil: Vector3, regard: Vector3) -> bool:
	var d := distance_dessin(e, oeil, regard)
	if d >= EFFACE_DEVANT:
		return false
	var hit := _bloc_vise(e, oeil + regard * d, regard)
	return not hit.is_empty() and world.get_block(hit["position"]) == Blocks.LEAVES


## Vrai si le point `o` est pris dans l'arbre dessiné : touché presque de tous côtés.
func _entoure(e: Array, o: Vector3) -> bool:
	var n := 0
	for d in ReliefMesh.DIRS:
		n += int(distance_dessin(e, o, Vector3(d)) < EFFACE_AUTOUR)
	return n >= 5


## Vrai pour une feuille d'origine d'un arbre dessiné entier.
func dans_un_entier(p: Vector3i) -> bool:
	return world.edits.get_raw_block(p) < 0 \
		and not _entier(Vector2i(WorldFeatures.cell_of(p.x, WS.TREE_CELL), WorldFeatures.cell_of(p.z, WS.TREE_CELL))).is_empty()


static func _ajouter(out: Dictionary, k: int, t: Transform3D, c: Color) -> void:
	if not out.has(k):
		out[k] = []
	SurfaceProps._append(out, k, t, c)


func _montrer(k: Vector2i, plan: Dictionary, entiers: Dictionary, entames := {}) -> void:
	_entiers[k] = entiers
	for c: Vector2i in entames:
		if not _tailles.has(c):
			tailler(c, Felling.read(world.shape, world.edits, entames[c]))
	for c: Vector2i in _tailles.keys():
		if entiers.has(c) and _region_de(c) == k:
			_oublier(c)
	montrees += 1
	for e: Array in entiers.values():
		if not _volumes.has(e[0]):
			var m := allure.maillage_buisson() if e[0] == CLE_BUISSON else allure.maillage_arbre(e[0] / 2, e[0] % 2, false)
			_volumes[e[0]] = m.generate_triangle_mesh()
	if _regions.has(k):
		_regions[k].queue_free()
	var node := Node3D.new()
	node.position = Vector3((k.x + 0.5) * REGION, WS.SEA_LEVEL, (k.y + 0.5) * REGION)
	add_child(node)
	_regions[k] = node
	_choisi = Vector2.INF
	_remplir(node, plan)


func _remplir(node: Node3D, plan: Dictionary) -> void:
	var loin := allure.distance_arbre_loin()
	for c: int in plan:
		var tampon: PackedFloat32Array = plan[c]
		# Origines ramenées à celle de la région (précision et tri).
		for i in range(0, tampon.size(), SurfaceProps.FLOATS_PER_INSTANCE):
			tampon[i + 3] -= node.position.x
			tampon[i + 7] -= node.position.y
			tampon[i + 11] -= node.position.z
		if c == CLE_FEUILLE:
			_instances(node, tampon, allure.maillage_vegetal(PropMeshes.Kind.LEAF_BLOB), allure.matiere_feuilles(), 0.0, loin)
			_instances(node, tampon, allure.maillage_vegetal(PropMeshes.Kind.LEAF_BLOB_FAR), allure.matiere_feuilles(), loin, 0.0)
			continue
		if c == CLE_BUISSON:
			_instances(node, tampon, allure.maillage_buisson(), allure.matiere_arbre(), 0.0, PAROI_PRES + REGION * 0.5)
			_instances(node, tampon, allure.maillage_buisson(true), allure.matiere_arbre(), PAROI_PRES + REGION * 0.5, 0.0)
			continue
		arbres += tampon.size() / SurfaceProps.FLOATS_PER_INSTANCE
		if allure.distance_arbre_horizon() > 0.0:
			_montrer_fin(node, c, tampon)
			continue
		var mm := _instances(node, tampon, allure.maillage_arbre(c / 2, c % 2, false), allure.matiere_arbre(), 0.0, loin)
		mm.name = "Arbres_%d" % c
		_instances(node, tampon, allure.maillage_arbre(c / 2, c % 2, true), allure.matiere_arbre(), loin, 0.0)


## Un exemplaire de chaque morceau d'arbre qu'on ne voit qu'après avoir joué
## (feuille posée, arbre entamé, arbuste de paroi), pour Prechauffe.
func exemplaires(at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	var un := {}
	for c: int in [CLE_FEUILLE] + ([CLE_BUISSON] if buissons else []):
		_ajouter(un, c, Transform3D(Basis.IDENTITY, at), Color.WHITE)
		_remplir(node, {c: PackedFloat32Array(un[c])})
	return node


## Allure à silhouettes d'horizon : au loin, la région entière d'un seul
## maillage léger ; plus près, ses quatre quarts choisissent chacun le sien
## (_choisir), et une ombre à part, plus légère que l'arbre.
func _montrer_fin(node: Node3D, c: int, tampon: PackedFloat32Array) -> void:
	var mat := allure.matiere_arbre()
	var h := _instances(node, tampon, allure.maillage_arbre_horizon(c / 2, c % 2), mat, 0.0, 0.0)
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.set_meta("rang", 2)
	h.visible = false
	var n := SurfaceProps.FLOATS_PER_INSTANCE
	var quarts: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for i in range(0, tampon.size(), n):
		quarts[int(tampon[i + 3] >= 0.0) + 2 * int(tampon[i + 11] >= 0.0)].append_array(tampon.slice(i, i + n))
	for q in 4:
		if quarts[q].is_empty():
			continue
		var centre := Vector2(float(q % 2) - 0.5, float(q / 2) - 0.5) * REGION * 0.5
		for rang in 2:
			var m := _instances(node, quarts[q], allure.maillage_arbre(c / 2, c % 2, rang == 1), mat, 0.0, 0.0)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.set_meta("rang", rang)
			m.set_meta("centre", centre)
			m.visible = false
		var o := _instances(node, quarts[q], allure.maillage_arbre_ombre(c / 2, c % 2), mat, 0.0, 0.0)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		o.set_meta("rang", 3)
		o.set_meta("centre", centre)
		o.visible = false


## Les distances de l'allure ont changé : le rang de chaque arbre est à refaire.
func revoir_distances() -> void:
	_choisi = Vector2.INF


## Rang de chaque maillage selon la distance de l'œil au centre de sa région,
## puis de son quart (à plat).
func _choisir(at: Vector2) -> void:
	var loin := allure.distance_arbre_loin()
	var horizon := allure.distance_arbre_horizon()
	var ombre := allure.distance_arbre_ombre()
	for k: Vector2i in _regions:
		var node: Node3D = _regions[k]
		var o := Vector2(node.position.x, node.position.z)
		var a_l_horizon := at.distance_to(o) > horizon
		for m: Node in node.get_children():
			if not m.has_meta("rang"):
				continue
			var rang: int = m.get_meta("rang")
			if rang == 2:
				m.visible = a_l_horizon
				continue
			var d := at.distance_to(o + (m.get_meta("centre") as Vector2))
			if rang == 3:
				m.visible = d < ombre
			else:
				m.visible = not a_l_horizon and (d < loin) == (rang == 0)


func _instances(node: Node3D, tampon: PackedFloat32Array, mesh: Mesh, mat: Material, debut: float, fin: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = tampon.size() / SurfaceProps.FLOATS_PER_INSTANCE
	mm.buffer = tampon
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_begin = debut
	mmi.visibility_range_end = fin
	node.add_child(mmi)
	return mmi
