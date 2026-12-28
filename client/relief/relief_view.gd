class_name ReliefView
extends Node3D
## Affiche le relief sans cubes et les ouvrages des joueurs autour du joueur
## local, et porte les collisions du sol (près de lui). Calcul dans des threads.
## Les matériaux viennent de l'allure (client/allure/).

## Le carré `key` vient d'être refait après un changement de bloc : le sol a pu
## monter ou descendre sous des pieds.
signal square_changed(key: Vector2i)

const LAYER := 1
const AIM_LAYER := 1 << 9

## Format des trois données de sommet du terrain (voir ReliefMesh).
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
	| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
	| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)

## Un carré où affleure une veine s'allège au loin comme les autres, mais plus tard :
## son sol ne passe devant ses pierres, ou ne les laisse en l'air, que de moins d'un
## pixel ou deux.
const FINESSE_VEINE := 2.5

var allure: Allure
var world: World
var player: Node3D
var forest: ForetView # ce qu'on vise d'un arbre est ce qu'elle dessine
var _leaves: LeafFooting
var radius := WS.VIEW_DISTANCE / ReliefMesh.SIZE
var _jobs_max: int = VisualSettings.get_value("relief_jobs")
var _per_frame: int = VisualSettings.get_value("relief_per_frame")
var _chunks := {} # Vector2i -> {node, body, relief}
var _jobs := {}
var _dirty := {}
var _center := Vector2i(1 << 30, 0)
var _around: Array[Vector2i] = [] # à montrer autour de _center, du plus proche au plus loin
## Cases changées dont le carré n'est pas encore refait : la visée les lit sur la
## grille en attendant (aim).
var _fresh := {}
var _since := {} # carré -> colonnes changées depuis le début du calcul de celui qu'on montre
## Derrière le voile de l'arrivée : tous les fils du calcul, et tant pis pour la
## fluidité que personne ne voit.
var hurry := false
var usec_total := 0
var usec_max := 0
var built := 0
var tris := 0


func _ready() -> void:
	ReliefMesh.prepare()
	world.block_changed.connect(_on_block_changed)
	_leaves = LeafFooting.new(world)
	add_child(_leaves)
	if allure == null:
		allure = VisualSettings.allure()
	# Tout est dessiné par les allures : le terrain voxel (sol, eau, blocs, un
	# maillage par cube) ne sert plus qu'aux collisions et à la visée.
	if allure.terrain_cache():
		world.hide_terrain()


func _exit_tree() -> void:
	for k: Vector2i in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()


func _on_block_changed(pos: Vector3i, _id: int) -> void:
	# Un ouvrage dépend des blocs jusqu'à OuvrageMesh.PORTEE colonnes de lui.
	var r := OuvrageMesh.PORTEE
	for dz: int in [-r, 0, r]:
		for dx: int in [-r, 0, r]:
			var k := key_of(pos.x + dx, pos.z + dz)
			if _chunks.has(k) or _jobs.has(k):
				_dirty[k] = true
				_since.get_or_add(k, {})[Vector2i(pos.x, pos.z)] = true
	if _dirty.has(key_of(pos.x, pos.z)):
		_fresh[pos] = true


static func key_of(x: int, z: int) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(x, ReliefMesh.SIZE), WorldFeatures.cell_of(z, ReliefMesh.SIZE))


## Vrai si le sol se touche autour de `p` : sans lui, on tomberait au travers.
func is_ready_at(p: Vector3) -> bool:
	for d: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
		var k := key_of(floori(p.x + d.x), floori(p.z + d.y))
		if WorldShape.is_inside(k.x * ReliefMesh.SIZE, k.y * ReliefMesh.SIZE) and (not _chunks.has(k) or _chunks[k]["body"] == null):
			return false
	return true


func is_idle() -> bool:
	return _jobs.is_empty() and _dirty.is_empty()


## Part (0 à 1) du relief à montrer autour du joueur qui l'est.
func shown_part() -> float:
	if player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return 0.0
	var wanted := squares_around(key_of(floori(player.global_position.x), floori(player.global_position.z)), radius)
	var there := 0
	for k in wanted:
		there += int(_chunks.has(k))
	return 1.0 if wanted.is_empty() else float(there) / float(wanted.size())


## Carrés du monde à montrer autour de `center`, du plus proche au plus loin.
static func squares_around(center: Vector2i, reach: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r in reach + 1:
		for z in range(-r, r + 1):
			for x in ([-r, r] if absi(z) != r else range(-r, r + 1)):
				var k := center + Vector2i(x, z)
				if x * x + z * z <= (reach + 0.5) * (reach + 0.5) \
						and WorldShape.is_inside(k.x * ReliefMesh.SIZE, k.y * ReliefMesh.SIZE):
					out.append(k)
	return out


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return
	var center := key_of(floori(player.global_position.x), floori(player.global_position.z))
	if center != _center:
		_center = center
		_around = squares_around(center, radius)
		_leave_behind(center)
	var applied := 0
	var per_frame := WS.ARRIVAL_PER_FRAME if hurry else _per_frame
	var jobs_max := WS.ARRIVAL_JOBS if hurry else _jobs_max
	for k: Vector2i in _jobs.keys():
		if applied < per_frame and WorkerThreadPool.is_task_completed(_jobs[k][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
			_apply(k, _jobs[k][1])
			_jobs.erase(k)
			applied += 1
	for k: Vector2i in _dirty.keys():
		if not _jobs.has(k):
			_dirty.erase(k)
			_start(k, true) # attendu : quelqu'un vient d'y toucher
	for k in _around:
		if _jobs.size() >= jobs_max:
			break
		if not _chunks.has(k) and not _jobs.has(k):
			_start(k, hurry)
	for z in range(-WS.RELIEF_COLLISION_RADIUS, WS.RELIEF_COLLISION_RADIUS + 1):
		for x in range(-WS.RELIEF_COLLISION_RADIUS, WS.RELIEF_COLLISION_RADIUS + 1):
			var k := center + Vector2i(x, z)
			if _chunks.has(k) and _chunks[k]["body"] == null:
				_add_body(_chunks[k])


## Ce que le joueur laisse derrière lui : les carrés sortis du rond montré
## s'effacent, le sol des autres ne se touche plus. Une rangée de marge dans les
## deux cas : pas de va-et-vient quand on longe un bord. Sans cela, on garderait
## après une marche jusqu'à trois fois plus de collisions qu'à l'arrivée (tous les
## carrés montrés, au plus), que le moteur physique relit à chaque pas.
func _leave_behind(center: Vector2i) -> void:
	for k: Vector2i in _chunks.keys():
		var c: Dictionary = _chunks[k]
		if not keeps(k, center, radius):
			c["node"].queue_free()
			_chunks.erase(k)
			_since.erase(k)
		elif c["body"] != null and _far(k, center) > WS.RELIEF_COLLISION_RADIUS + 1:
			c["body"].queue_free()
			c["body"] = null


## Vrai si le carré `k`, déjà montré, le reste autour de `center` : le rond de
## squares_around, une rangée de plus.
static func keeps(k: Vector2i, center: Vector2i, reach: int) -> bool:
	return Vector2(k - center).length_squared() <= (reach + 1.5) * (reach + 1.5)


static func _far(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _start(k: Vector2i, urgent := false) -> void:
	var job := ReliefMesh.new()
	var shape := world.shape
	var edits := world.edits
	_jobs[k] = [WorkerThreadPool.add_task(func() -> void: job.build(shape, edits, k), urgent), job]


func _apply(k: Vector2i, job: ReliefMesh) -> void:
	usec_total += job.usec
	usec_max = maxi(usec_max, job.usec)
	built += 1
	if not _dirty.has(k): # rien n'y a changé depuis le début de ce calcul
		for pos: Vector3i in _fresh.keys():
			if key_of(pos.x, pos.z) == k:
				_fresh.erase(pos)
		_since.erase(k)
	if not keeps(k, _center, radius):
		return # parti ailleurs pendant ce calcul
	var node := noeud(job)
	# Les tableaux du dessin ne servent plus (la carte graphique a sa copie).
	job.liberer_dessin()
	add_child(node)
	var had_body := false
	var redone := _chunks.has(k)
	if redone:
		had_body = _chunks[k]["body"] != null
		_chunks[k]["node"].queue_free()
	_chunks[k] = {"node": node, "body": null, "relief": job}
	if had_body:
		_add_body(_chunks[k])
	if redone:
		square_changed.emit(k)


## Ce qui dessine le carré calculé `job` : sol, eau, ouvrages, fumées, cubes.
func noeud(job: ReliefMesh) -> Node3D:
	var node := Node3D.new()
	node.position = Vector3(job.x0, 0, job.z0)
	if not job.pos.is_empty():
		var mesh := ArrayMesh.new()
		if job.allege != null:
			mesh = job.allege.get_mesh()
		else:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job.tableaux(), [], {}, FORMAT)
		mesh.surface_set_material(0, allure.matiere_relief())
		var denivele := mesh.get_aabb().size.y
		if not job.wpos.is_empty():
			var w := []
			w.resize(Mesh.ARRAY_MAX)
			var up := PackedVector3Array()
			up.resize(job.wpos.size())
			up.fill(Vector3.UP)
			w[Mesh.ARRAY_VERTEX] = job.wpos
			w[Mesh.ARRAY_NORMAL] = up
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w)
			mesh.surface_set_material(1, allure.matiere_eau())
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if job.allege != null:
			mi.lod_bias = allure.finesse_au_loin() * (FINESSE_VEINE if not job.grappes.is_empty() else 1.0)
		if not allure.ombre_du_relief(denivele):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	if not job.grappe_pos.is_empty():
		var grappes := ArrayMesh.new()
		grappes.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job.tableaux_grappes(), [], {}, FORMAT)
		grappes.surface_set_material(0, allure.matiere_minerai())
		var me := MeshInstance3D.new()
		me.name = "Minerai"
		me.mesh = grappes
		me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(me)
	if job.ouvrage != null:
		var m := job.ouvrage.maillage(allure)
		if m != null:
			var mo := MeshInstance3D.new()
			mo.name = "Ouvrages"
			mo.mesh = m
			node.add_child(mo)
		for f in job.ouvrage.foyers:
			var fumee := allure.fumee(f)
			if fumee != null:
				node.add_child(fumee)
		if allure.terrain_cache():
			var stones := {} if not allure.pierres_entieres() else _stones(job, node)
			var cubes := _cubes(job, stones)
			if cubes != null:
				node.add_child(cubes)
		job.ouvrage = null
	return node


## Pierres de chemin du carré, chacune d'un seul maillage de l'allure, visible
## d'aussi loin que le relief (SurfaceProps.plan_dress : ce qui l'habille).
## Renvoie les blocs qu'elles montrent, ceux des pierres voisines compris.
func _stones(job: ReliefMesh, node: Node3D) -> Dictionary:
	var shown := {}
	for p: Vector3i in job.ed:
		var dress := Blocks.dress_of(job.ed[p])
		if dress == "":
			continue
		var plan := SurfaceProps.plan_dress(world.shape, world.edits, 0, p)
		if plan.is_empty():
			continue
		for q in stone_blocks(p, dress):
			shown[q] = true
		if key_of(p.x, p.z) != key_of(job.x0, job.z0):
			continue
		var mm := MultiMesh.new() # d'une instance : ses données sont lues par le shader
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = allure.maillage_vegetal(plan[0]["kind"])
		mm.instance_count = 1
		var une := {}
		SurfaceProps._append(une, 0, Transform3D((plan[0]["transform"] as Transform3D).basis, Vector3.ZERO), plan[0]["custom"])
		mm.buffer = PackedFloat32Array(une[0])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Pierre"
		mmi.set_meta("haut", p) # bloc habillé, celui qui s'allume
		mmi.multimesh = mm
		mmi.material_override = allure.matiere_habillage()
		mmi.position = (plan[0]["transform"] as Transform3D).origin - node.position
		node.add_child(mmi)
	return shown


## Blocs de la pierre dont le bloc habillé `p` est le cœur.
static func stone_blocks(p: Vector3i, dress: String) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var span := Blocks.dress_span(dress)
	for dy in span:
		out.append(p - Vector3i(0, dy, 0))
	if dress == Blocks.DRESS_MOTHER:
		for d in WS.MOTHER_SHAPE:
			if d.y == 0:
				out.append(p + d - Vector3i(0, span, 0))
	return out


## Blocs du carré qu'aucune allure ne redessine (totem, établi, pierres de
## chemin, feutre, bloc inconnu…), avec les mêmes cubes que le terrain voxel.
## `stones` : ceux que montre déjà un maillage de pierre.
func _cubes(job: ReliefMesh, stones := {}) -> MeshInstance3D:
	var la := {}
	var bas := WS.WORLD_HEIGHT
	var haut := 0
	for p: Vector3i in job.ed:
		var c := p - Vector3i(job.x0, 0, job.z0)
		if c.x < 0 or c.z < 0 or c.x >= ReliefMesh.SIZE or c.z >= ReliefMesh.SIZE or not en_cube(job.ed[p]) \
				or (stones.has(p) and (Blocks.is_dress_base(job.ed[p]) or Blocks.dress_of(job.ed[p]) != "")):
			continue
		la[c] = job.ed[p]
		bas = mini(bas, p.y)
		haut = maxi(haut, p.y)
	if la.is_empty():
		return null
	# Le mesher demande une bordure d'une case vide autour des données.
	var cases := VoxelBuffer.new()
	cases.create(ReliefMesh.SIZE + 2, haut - bas + 3, ReliefMesh.SIZE + 2)
	for c: Vector3i in la:
		cases.set_voxel(la[c], c.x + 1, c.y - bas + 1, c.z + 1, VoxelBuffer.CHANNEL_TYPE)
	var mesher := VoxelMesherBlocky.new()
	mesher.library = BlockLibrary.get_shared_library()
	var mi := MeshInstance3D.new()
	mi.name = "Cubes"
	mi.mesh = mesher.build_mesh(cases, BlockLibrary.get_shared_materials())
	mi.position.y = bas
	return mi


## Vrai pour un bloc que seul son cube montre.
static func en_cube(id: int) -> bool:
	return Blocks.is_solid(id) and id != Blocks.LEAVES and not ReliefMesh.is_relief(id) and not OuvrageMesh.dessine(id)


func _add_body(c: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER | AIM_LAYER
	body.collision_mask = 0
	var job: ReliefMesh = c["relief"]
	if not job.pos.is_empty():
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(job.pos)
		var cs := CollisionShape3D.new()
		cs.shape = sh
		body.add_child(cs)
	body.set_meta("relief", job)
	c["node"].add_child(body)
	c["body"] = body
	if job.grappe_pos.is_empty():
		return
	# Les pierres d'une veine se visent, et rien ne s'y cogne. Avec le sol du carré :
	# elles s'effacent quand on le quitte (_leave_behind).
	var veine := StaticBody3D.new()
	veine.collision_layer = AIM_LAYER
	veine.collision_mask = 0
	var pierres := ConcavePolygonShape3D.new()
	pierres.set_faces(job.grappe_pos)
	var cp := CollisionShape3D.new()
	cp.shape = pierres
	veine.add_child(cp)
	veine.set_meta("relief", job)
	veine.set_meta("veine", true)
	body.add_child(veine)


## Carré qui contient la colonne (x, z), à jour des derniers changements de
## blocs, ou null (World.shown_floor prend alors une petite fenêtre à lui). En
## attendant qu'il soit refait, ce qui est loin d'eux y est toujours juste : un
## bloc ne change que MARGIN colonnes autour de lui, et l'on lit aussi celles
## d'à côté (ShownGround.foothold).
func square_at(x: int, z: int) -> ReliefMesh:
	var k := key_of(x, z)
	if not _chunks.has(k):
		return null
	for c: Vector2i in _since.get(k, {}):
		if maxi(absi(c.x - x), absi(c.y - z)) <= ShownGround.MARGIN + 1:
			return null
	return _chunks[k]["relief"]


## Distance du sol montré depuis `from` dans la direction `dir` (unitaire), INF
## au-delà de `length` (près du joueur : là où le sol se touche).
func ray_distance(from: Vector3, dir: Vector3, length: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length, AIM_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return INF if hit.is_empty() else from.distance_to(hit["position"])


## Bloc naturel visé (le sol, ou une pierre de minerai, qui donne le sien) dans la
## direction `dir` (unitaire), à `length` blocs au plus : {position, previous (case
## libre où poser, ou null), distance, relief (carré touché, ou null : visé sur la
## grille)} ou {}. Le sol montré suit un changement avec quelques images de retard ;
## une case qui vient de changer se vise donc sur la grille, tout de suite.
func aim(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	var hit := _aim_shown(from, dir, length)
	if not _fresh.is_empty():
		hit = _aim_fresh(hit, from, dir, length)
	if not hit.is_empty():
		var over: Vector3i = hit["previous"]
		if over == hit["position"] + Vector3i.UP and Blocks.is_carved(world.get_block(over)) and not Blocks.is_unlimited(world.get_block(over)):
			# La face du dessus qu'il couvre se voit quand le sol montré est plus bas que la
			# grille (la boue d'un marais) : c'est à son pied que l'on regarde. Pas le totem : qui
			# creuse autour de lui perdrait sa base.
			hit = {"position": over, "previous": over + _side_of(Vector3.ONE * 0.5 - Vector3(dir.x, 0.0, dir.z)), "distance": hit["distance"], "relief": null}
		hit["previous"] = open_cell(hit["position"], hit["previous"], dir)
	return hit


## Le feuillage autour des pieds du Passeur, avant qu'il bouge (LeafFooting).
func hold_leaves(feet: Vector3) -> void:
	_leaves.hold(feet, forest if is_instance_valid(forest) else null)


## Feuillage visé (ForetView.aim) ; sans forêt montrée, son cube.
func aim_foliage(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	if forest != null and is_instance_valid(forest):
		return forest.aim(from, dir, length)
	var hit := world.get_voxel_tool().raycast(from, dir, length, BlockLibrary.FOLIAGE_MASK)
	return {} if hit == null else {"position": hit.position, "previous": hit.previous_position, "distance": hit.distance}


## Case libre où poser contre le bloc `pos` : `wanted`, sinon, quand elle est
## prise (le sol montré déborde un peu de sa colonne, jusque sous un tronc ou un
## mur), celle du côté qui fait le plus face au regard ; null s'il n'y en a pas.
func open_cell(pos: Vector3i, wanted: Vector3i, dir: Vector3) -> Variant:
	if Blocks.is_replaceable(world.get_block(wanted)):
		return wanted
	var best: Variant = null
	var facing := 0.0
	for d in ReliefMesh.DIRS:
		var f := -dir.dot(Vector3(d))
		if f > facing and Blocks.is_replaceable(world.get_block(pos + d)):
			facing = f
			best = pos + d
	return best


func _aim_fresh(shown: Dictionary, from: Vector3, dir: Vector3, length: float) -> Dictionary:
	if not shown.is_empty() and _fresh.has(shown["position"]) \
			and not ShownGround.is_relief(world.get_block(shown["position"])):
		# Le bloc touché vient de partir : ce qu'il découvre.
		var behind := world.get_voxel_tool().raycast(from, dir, length, BlockLibrary.GRID_MASK)
		shown = {} if behind == null else {"position": behind.position, "previous": behind.previous_position,
			"distance": behind.distance, "relief": null}
	# Un bloc naturel qui vient d'arriver : son cube, même derrière celui d'un
	# voisin dont le sol montré est plus bas.
	var nearest: float = INF if shown.is_empty() else shown["distance"]
	for pos: Vector3i in _fresh:
		if not ShownGround.is_relief(world.get_block(pos)):
			continue
		var d := BlockInteraction.block_distance(from, dir, pos)
		if d < nearest and d <= length:
			nearest = d
			shown = {"position": pos, "previous": pos + _side_of(from + dir * d - Vector3(pos)), "distance": d, "relief": null}
	return shown


## Côté du cube unité où se trouve ce point de sa surface.
static func _side_of(p: Vector3) -> Vector3i:
	var c := p - Vector3.ONE * 0.5
	var axis := c.abs().max_axis_index()
	var out := Vector3i.ZERO
	out[axis] = 1 if c[axis] > 0.0 else -1
	return out


func _aim_shown(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length, AIM_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or int(hit.get("face_index", -1)) < 0:
		return {}
	var job: ReliefMesh = hit["collider"].get_meta("relief")
	var face := int(hit["face_index"])
	var cell: Vector3i
	var side: Vector3i
	if hit["collider"].has_meta("veine"): # une pierre donne son bloc, même au-dessus d'un autre
		var code := job.grappe_cells[face]
		cell = Vector3i(code & 15, (code >> 8) & 0xFF, (code >> 4) & 15)
		side = ReliefMesh.DIRS[code >> 16]
	else:
		var seen := job.case_visee(job.cells[face], hit["position"], hit["normal"])
		cell = seen[0]
		side = seen[1]
	cell += Vector3i(job.x0, 0, job.z0)
	return {"position": cell, "previous": cell + side, "distance": from.distance_to(hit["position"]), "relief": job}
