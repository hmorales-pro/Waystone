class_name SurfaceProps
extends Node3D
## Éléments décoratifs mid-poly autour du joueur local (jalon 7, approche C) :
## touffes d'herbe, fleurs, fougères, champignons, roseaux, cailloux, et
## arbres habillés (boules de feuillage autour des feuilles, tronc à pans).
##
## Purement visuel et côté client : ni collision, ni visée (le raycast de
## Voxel Tools ne voit que les blocs), ni serveur. Chaque élément est une
## fonction pure de la seed et des coordonnées entières (WorldFeatures.hash2),
## comme le relief : tous les joueurs voient les mêmes.
##
## Un élément n'existe que sur un bloc NATUREL intact : le dessus d'origine de
## la colonne, avec de l'air au-dessus (et, pour les arbres, leurs blocs de
## bois et de feuilles encore en place). Les modifications du monde
## (ChunkEdits) sont lues à chaque construction : casser le bloc dessous, ou
## poser un bloc dessus, fait disparaître l'élément (le chunk est reconstruit).
##
## Le monde est découpé en carrés de WS.PROPS_CHUNK colonnes ; chacun reçoit
## un MultiMeshInstance3D par sorte d'élément. Le calcul (plan_chunk) tourne
## dans un thread (WorkerThreadPool) : il ne lit que la seed et les
## modifications (thread-safe), jamais les nœuds.

const Kind := PropMeshes.Kind
## Floats par instance dans le tampon d'un MultiMesh : transformation 3 × 4,
## puis donnée personnalisée (couleur de l'instance, luminosité).
const FLOATS_PER_INSTANCE := 16
## Dénivelé au plus d'un coin à l'autre d'une colonne qui porte une pierre.
const STONE_SLOPE_MAX := 1.2
## Sortes dessinées seulement de près (props_small_visibility ; les arbres
## habillés jusqu'à props_tree_visibility, le reste props_medium_visibility :
## voir WS.QUALITY_PRESETS).
const SMALL_KINDS: Array[int] = [Kind.GRASS, Kind.FLOWER, Kind.MUSHROOM, Kind.PEBBLES]
## Sortes qui projettent une ombre (près du joueur, voir update_shadows).
const SHADOW_KINDS: Array[int] = [Kind.LEAF_BLOB, Kind.TRUNK, Kind.TRUNK_BASE, Kind.REED]
## Sortes qui habillent les arbres (pas posées au sol d'une colonne).
const TREE_KINDS: Array[int] = [Kind.LEAF_BLOB, Kind.TRUNK, Kind.TRUNK_BASE]
## Habillages des pierres de chemin (réglage « dress » des blocs, jalon 9) :
## leur propre matériau (MidPolyStyle.dress_material), dessinés jusqu'à
## props_tree_visibility, sans ombre à eux (les cubes ont la leur).
const DRESS_KINDS: Array[int] = [Kind.WAYSTONE_DRESS, Kind.MOTHER_DRESS]
## Côtés du pied d'un habillage où peuvent tomber des pierres.
const DRESS_SIDES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
## Couleurs possibles des pétales et des chapeaux de champignons.
const FLOWER_COLORS: Array[Color] = [Color("f2f0ea"), Color("e86a8c"), Color("f5c542"), Color("9b7be0"),
	Color("f08a4b")]
const MUSHROOM_COLORS: Array[Color] = [Color("c8452f"), Color("a8743e"), Color("d9b98a")]

@export var world: World
## Joueur local (posé par la partie à son apparition).
var player: Node3D
## Rochers des filons affichés : rien ne pousse autour (watch_rocks).
var _rocks: VeinField

## Carrés affichés : Vector2i -> Node3D (un MultiMeshInstance3D par sorte).
var _chunks := {}
## Calculs en cours : Vector2i -> [id de tâche, Dictionary résultat].
var _jobs := {}
## Carrés à recalculer (modification du monde) : Vector2i -> true.
var _dirty := {}
var _seed := 0
## Réglage de qualité (WS.QUALITY_PRESETS, lu une fois au départ).
var _radius: int = VisualSettings.get_value("props_radius")
var _density: int = VisualSettings.get_value("props_density")
var _small_visibility: float = VisualSettings.get_value("props_small_visibility")
var _medium_visibility: float = VisualSettings.get_value("props_medium_visibility")
var _tree_visibility: float = VisualSettings.get_value("props_tree_visibility")
var _lod_distance: float = VisualSettings.get_value("leaf_lod_distance")
var _shadow_chunks: int = VisualSettings.get_value("props_shadow_chunks")
## Carré du joueur à la dernière mise à jour des ombres.
var _shadow_center := Vector2i(-WS.WORLD_SIZE, -WS.WORLD_SIZE)
## Coût mesuré : temps de calcul cumulé (µs) et nombre de carrés calculés.
var plan_usec_total := 0
var plan_count := 0


func _ready() -> void:
	if world != null:
		world.block_changed.connect(_on_block_changed)


func _exit_tree() -> void:
	if MidPolyStyle.leaves_material != null:
		MidPolyStyle.leaves_material.set_shader_parameter("hide_center", Vector3.ONE * -WS.WORLD_SIZE)
	for key: Vector2i in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[key][0])
	_jobs.clear()


## Un bloc a changé : les carrés qui peuvent porter un élément touché
## (couronne d'arbre comprise) seront recalculés.
func _on_block_changed(pos: Vector3i, _block_id: int) -> void:
	var r := WS.TREE_CROWN_RADIUS
	for dx: int in [-r, r]:
		for dz: int in [-r, r]:
			var key := chunk_key(pos.x + dx, pos.z + dz)
			if _chunks.has(key) or _jobs.has(key):
				_dirty[key] = true


## Rien ne pousse à moins de WS.VEIN_CLEARING blocs des rochers de `field` ; les
## carrés autour d'un rocher qui apparaît ou s'efface sont refaits.
func watch_rocks(field: VeinField) -> void:
	_rocks = field
	field.rocks_changed.connect(func(r: Dictionary) -> void:
		var pos: Vector3i = r["pos"]
		var away := ceili(VeinRocks.BODY[0].x + WS.VEIN_CLEARING)
		for dx: int in [-away, away]:
			for dz: int in [-away, away]:
				var key := chunk_key(pos.x + dx, pos.z + dz)
				if _chunks.has(key) or _jobs.has(key):
					_dirty[key] = true)


## Graine des tirages d'éléments de ce monde (plan_…).
static func seed_of(shape: WorldShape) -> int:
	return WorldShape.derive_seed(shape.world_seed, WS.PROPS_SEED_SALT)


static func chunk_key(x: int, z: int) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(x, WS.PROPS_CHUNK), WorldFeatures.cell_of(z, WS.PROPS_CHUNK))


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or world == null or not world.is_ready_for_play():
		return
	if _seed == 0:
		_seed = seed_of(world.shape)
	if MidPolyStyle.leaves_material != null:
		MidPolyStyle.leaves_material.set_shader_parameter("hide_center", player.global_position)
	_collect_jobs()
	var center := chunk_key(floori(player.global_position.x), floori(player.global_position.z))
	if center != _shadow_center:
		_shadow_center = center
		update_shadows()
	# Retire les carrés trop loin.
	for key: Vector2i in _chunks.keys():
		if _chebyshev(key, center) > _radius + 1:
			_chunks[key].queue_free()
			_chunks.erase(key)
			_dirty.erase(key)
	# Lance les calculs manquants, les modifiés et les plus proches d'abord.
	var wanted := keys_to_build(center, _radius, _chunks, _jobs, _dirty)
	var started := 0
	for key in wanted:
		if started >= WS.PROPS_BUILDS_PER_FRAME and not _dirty.has(key):
			break
		_start_job(key)
		started += 1


## Carrés à calculer autour du carré `center` : ceux qui manquent à moins de
## `radius` carrés, et ceux à recalculer (`dirty`) encore affichés jusqu'à
## l'anneau radius + 1 où ils sont gardés (sinon un élément périmé, une boule
## de feuillage d'un arbre abattu par un autre joueur, resterait affiché au
## bord). Sans les carrés déjà en calcul (`jobs`). Triés : modifiés d'abord,
## puis du plus proche au plus loin. Fonction pure (testée).
static func keys_to_build(center: Vector2i, radius: int, chunks: Dictionary, jobs: Dictionary,
		dirty: Dictionary) -> Array[Vector2i]:
	var wanted: Array[Vector2i] = []
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var key := center + Vector2i(dx, dz)
			if not jobs.has(key) and (not chunks.has(key) or dirty.has(key)):
				wanted.append(key)
	for key: Vector2i in dirty:
		if _chebyshev(key, center) == radius + 1 and chunks.has(key) and not jobs.has(key):
			wanted.append(key)
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		# Les modifications passent avant tout : l'élément cassé disparaît vite.
		var da := 0 if dirty.has(a) else 1
		var db := 0 if dirty.has(b) else 1
		if da != db:
			return da < db
		return (a - center).length_squared() < (b - center).length_squared())
	return wanted


static func _chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _start_job(key: Vector2i) -> void:
	_dirty.erase(key)
	var result := {}
	var shape := world.shape
	var edits := world.edits
	var prop_seed := _seed
	var density := _density
	var rocks: Array[Dictionary] = []
	if _rocks != null:
		rocks = _rocks.rocks_near(Rect2i(key * WS.PROPS_CHUNK, Vector2i.ONE * WS.PROPS_CHUNK))
	var task := WorkerThreadPool.add_task(func() -> void:
		var t0 := Time.get_ticks_usec()
		result["plan"] = plan_chunk(shape, edits, prop_seed, key, density, rocks)
		result["usec"] = Time.get_ticks_usec() - t0)
	_jobs[key] = [task, result]


## Applique les calculs terminés.
func _collect_jobs() -> void:
	for key: Vector2i in _jobs.keys():
		var task: int = _jobs[key][0]
		if not WorkerThreadPool.is_task_completed(task):
			continue
		WorkerThreadPool.wait_for_task_completion(task)
		var result: Dictionary = _jobs[key][1]
		_jobs.erase(key)
		plan_usec_total += int(result["usec"])
		plan_count += 1
		if _chunks.has(key):
			_chunks[key].queue_free()
			_chunks.erase(key)
		var center := chunk_key(floori(player.global_position.x), floori(player.global_position.z))
		if _chebyshev(key, center) > _radius + 1:
			_dirty.erase(key) # rien à refaire là où l'on n'est plus
			continue
		_chunks[key] = _make_chunk_node(key, result["plan"])
		_set_chunk_shadows(key, _chunks[key])


## Vrai si les pierres de chemin sont montrées par le relief (ReliefView), et de
## plus loin qu'ici.
static func stones_elsewhere() -> bool:
	return VisualSettings.relief() and VisualSettings.allure().pierres_entieres()


func _make_chunk_node(key: Vector2i, plan: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.name = "Props_%d_%d" % [key.x, key.y]
	node.set_meta("key", key)
	add_child(node)
	for kind: int in plan:
		var buffer: PackedFloat32Array = plan[kind]
		if buffer.is_empty() or (DRESS_KINDS.has(kind) and stones_elsewhere()):
			continue
		var end := _medium_visibility
		if SMALL_KINDS.has(kind):
			end = _small_visibility
		elif TREE_KINDS.has(kind) or DRESS_KINDS.has(kind):
			end = _tree_visibility
		if kind == Kind.LEAF_BLOB:
			# Niveau de détail : boules fines de près, simples au loin. Passage
			# franc (sans fondu) : une boule en fondu est dessinée transparente,
			# hors des tampons de profondeur et de normales, et les arêtes de ce
			# qui est derrière (troncs) apparaîtraient à travers.
			node.add_child(_make_instances(kind, kind, buffer, 0.0, _lod_distance, false))
			node.add_child(_make_instances(kind, Kind.LEAF_BLOB_FAR, buffer, _lod_distance, end))
			# L'ombre seule des boules proches (version simple) n'est ajoutée
			# que dans les carrés où elle peut servir : voir _set_chunk_shadows.
		else:
			node.add_child(_make_instances(kind, kind, buffer, 0.0, end))
	return node


## MultiMeshInstance3D des instances `buffer` de la sorte `kind`, dessinées
## avec le maillage `mesh_kind` entre les distances `begin` et `end` (fondu
## au-delà de `end` si `fade`, sinon passage franc).
func _make_instances(kind: int, mesh_kind: int, buffer: PackedFloat32Array, begin: float, end: float,
		fade: bool = true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = VisualSettings.allure().maillage_vegetal(mesh_kind) if VisualSettings.relief() else PropMeshes.get_mesh(mesh_kind)
	mm.instance_count = buffer.size() / FLOATS_PER_INSTANCE
	mm.buffer = buffer
	var mmi := MultiMeshInstance3D.new()
	mmi.set_meta("kind", kind)
	mmi.multimesh = mm
	if VisualSettings.relief():
		var allure := VisualSettings.allure()
		mmi.material_override = allure.matiere_habillage() if DRESS_KINDS.has(kind) else allure.matiere_vegetaux()
	else:
		mmi.material_override = MidPolyStyle.dress_material() if DRESS_KINDS.has(kind) else MidPolyStyle.props_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # voir _set_chunk_shadows
	mmi.visibility_range_begin = begin
	mmi.visibility_range_end = end
	# Sans fondu, pas de marge : le niveau de détail suivant commence pile à `end`.
	mmi.visibility_range_end_margin = WS.PROPS_CHUNK if fade else 0.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if fade \
		else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	return mmi


## Ombres des éléments selon la distance du carré au joueur (Tchebychev) : à
## moins de props_shadow_chunks carrés, toutes en détail ; au-delà, les
## boules de feuillage projettent celle de leur version simple (20 faces au
## lieu de 80 : à l'intérieur de la boule fine, elle ne la tache pas), les
## roseaux et les troncs à pans aucune (le bloc de bois a la sienne).
func update_shadows() -> void:
	for key: Vector2i in _chunks:
		_set_chunk_shadows(key, _chunks[key])


func _set_chunk_shadows(key: Vector2i, node: Node3D) -> void:
	var ring := _chebyshev(key, _shadow_center)
	var near := ring <= _shadow_chunks
	var far_blob := PropMeshes.get_mesh(Kind.LEAF_BLOB_FAR)
	var proxy: MultiMeshInstance3D = null
	var far_blobs: MultiMeshInstance3D = null
	for mmi: MultiMeshInstance3D in node.get_children():
		if mmi.has_meta("shadow_proxy"):
			proxy = mmi
		elif SHADOW_KINDS.has(mmi.get_meta("kind")):
			var on := near or mmi.multimesh.mesh == far_blob
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mmi.get_meta("kind") == Kind.LEAF_BLOB and mmi.multimesh.mesh == far_blob:
				far_blobs = mmi
	# Ombre seule des boules fines encore dessinées dans un carré éloigné : la
	# version simple, entre 0 et leaf_lod_distance. Elle partage le MultiMesh
	# des boules simples (pas de copie du tampon) et n'existe que dans les
	# carrés où ces boules fines peuvent être à portée (shadow_proxy_needed).
	var needed := far_blobs != null and shadow_proxy_needed(ring, _shadow_chunks, _lod_distance)
	if needed and proxy == null:
		proxy = MultiMeshInstance3D.new()
		proxy.set_meta("kind", Kind.LEAF_BLOB)
		proxy.set_meta("shadow_proxy", true)
		proxy.multimesh = far_blobs.multimesh
		proxy.material_override = far_blobs.material_override
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		proxy.visibility_range_begin = 0.0
		proxy.visibility_range_end = _lod_distance
		proxy.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		node.add_child(proxy)
	elif not needed and proxy != null:
		node.remove_child(proxy)
		proxy.queue_free()


## Vrai si, dans un carré à `ring` carrés (Tchebychev) de celui du joueur,
## des boules fines peuvent être dessinées sans projeter d'ombre détaillée :
## le carré est au-delà de `shadow_chunks` et le centre de la boîte de ses
## boules (ce que Godot compare à leaf_lod_distance) peut être plus près que
## `lod_distance`. Ce centre est au moins à (ring - 1) carrés du joueur, moins
## le débord d'une couronne (WS.PROPS_CROWN_OVERHANG).
static func shadow_proxy_needed(ring: int, shadow_chunks: int, lod_distance: float) -> bool:
	if ring <= shadow_chunks:
		return false
	return float((ring - 1) * WS.PROPS_CHUNK) - WS.PROPS_CROWN_OVERHANG < lod_distance


## Nombre d'éléments affichés par sorte (PropMeshes.Kind -> nombre).
func get_instance_counts() -> Dictionary:
	var out := {}
	for key: Vector2i in _chunks:
		for mmi: MultiMeshInstance3D in _chunks[key].get_children():
			var k: int = mmi.get_meta("kind")
			if mmi.multimesh.mesh == PropMeshes.get_mesh(PropMeshes.Kind.LEAF_BLOB_FAR):
				continue # même instances que les boules fines
			out[k] = int(out.get(k, 0)) + mmi.multimesh.instance_count
	return out


## Vrai si un élément au sol (pas un arbre) est affiché dans la colonne (x, z).
func has_ground_prop_at(x: int, z: int) -> bool:
	var key := chunk_key(x, z)
	if not _chunks.has(key):
		return false
	for mmi: MultiMeshInstance3D in _chunks[key].get_children():
		var kind: int = mmi.get_meta("kind")
		if TREE_KINDS.has(kind):
			continue
		var buf := mmi.multimesh.buffer
		for i in mmi.multimesh.instance_count:
			var o := i * FLOATS_PER_INSTANCE
			# Origine : 4e, 8e et 12e floats de la transformation.
			if floori(buf[o + 3]) == x and floori(buf[o + 11]) == z:
				return true
	return false


func get_chunk_count() -> int:
	return _chunks.size()


func is_idle() -> bool:
	return _jobs.is_empty() and _dirty.is_empty()


# --- Calcul (fonctions pures, appelées depuis un thread) ------------------------

## Bloc en `pos` d'après la seed et les modifications (comme World.get_block
## pour un bloc non chargé). `col` : WorldShape.column de la colonne.
static func _block(shape: WorldShape, edits: ChunkEdits, pos: Vector3i) -> int:
	var e := edits.get_block(pos)
	return e if e >= 0 else shape.block_at(pos.x, pos.y, pos.z)


## Éléments du carré `key` : sorte -> tampon de MultiMesh (FLOATS_PER_INSTANCE
## floats par instance). Fonction pure de la seed, des modifications et de
## `prop_seed` : appelable depuis un thread.
## `density` : part (pour mille) des éléments au sol gardés (WS.QUALITY_PRESETS,
## props_density) ; un réglage plus bas garde une partie de ceux d'un plus haut.
## `rocks` : rochers de filon montrés autour (VeinField.rocks_near), que rien ne
## doit cacher.
static func plan_chunk(shape: WorldShape, edits: ChunkEdits, prop_seed: int, key: Vector2i,
		density: int = WS.PER_MILLE, rocks: Array[Dictionary] = []) -> Dictionary:
	var out := {}
	var x0 := key.x * WS.PROPS_CHUNK
	var z0 := key.y * WS.PROPS_CHUNK
	# Troncs des arbres dont le pied est dans le carré (cache local des cellules).
	var trunks := {}
	var cells := {}
	for cz in range(WorldFeatures.cell_of(z0, WS.TREE_CELL), WorldFeatures.cell_of(z0 + WS.PROPS_CHUNK - 1, WS.TREE_CELL) + 1):
		for cx in range(WorldFeatures.cell_of(x0, WS.TREE_CELL), WorldFeatures.cell_of(x0 + WS.PROPS_CHUNK - 1, WS.TREE_CELL) + 1):
			var cell := WorldFeatures.tree_cell(shape, cx, cz)
			cells[Vector2i(cx, cz)] = cell
			if cell.w != 0:
				trunks[Vector2i(cell.x, cell.y)] = true
				if not VisualSettings.relief() and cell.x >= x0 and cell.x < x0 + WS.PROPS_CHUNK and cell.y >= z0 and cell.y < z0 + WS.PROPS_CHUNK:
					_plan_tree(shape, edits, prop_seed, cell, out)
	var ground: ShownGround = null
	if VisualSettings.relief():
		ground = _read_ground(shape, edits, x0, z0, WS.PROPS_CHUNK)
	for z in range(z0, z0 + WS.PROPS_CHUNK):
		for x in range(x0, x0 + WS.PROPS_CHUNK):
			if trunks.has(Vector2i(x, z)):
				continue
			if rocks.any(func(r: Dictionary) -> bool: return VeinRocks.gap(r, Vector2(x + 0.5, z + 0.5)) < WS.VEIN_CLEARING):
				continue
			if ground != null and _semer(shape, edits, prop_seed, x, z, density, ground, out):
				continue
			var p := plan_column(shape, edits, prop_seed, x, z, density, ground)
			if p.is_empty():
				continue
			_append(out, p["kind"], p["transform"], p["custom"])
	# Feuilles posées par les joueurs : une boule chacune (le bloc est effacé
	# près du joueur, il faut le remplacer). Relief sans cubes : ForetView les
	# montre, à toutes les distances.
	if ground == null:
		_plan_placed_leaves(edits, prop_seed, x0, z0, out)
	# Pierres de chemin (toujours posées par le serveur : dans les modifications).
	_plan_dressed_blocks(shape, edits, prop_seed, x0, z0, out)
	# Tableaux de travail -> tampons de MultiMesh.
	for kind: int in out:
		out[kind] = PackedFloat32Array(out[kind])
	return out


## Sol montré (ShownGround) des `size` × `size` colonnes au coin (x0, z0).
static func _read_ground(shape: WorldShape, edits: ChunkEdits, x0: int, z0: int, size: int) -> ShownGround:
	ShownGround.prepare_tables()
	var ground := ShownGround.new()
	ground.read(shape, edits, x0, z0, size)
	ground.build_faces()
	return ground


## Pied d'un élément posé en (x, z) sur la face que la grille met à la hauteur
## `h` : sur le sol montré `ground`.
static func _foot_y(shape: WorldShape, edits: ChunkEdits, ground: ShownGround, x: float, z: float, h: int) -> float:
	var r := ground.top_range(floori(x), h, floori(z))
	var y := ground.floor_below(x, z, r.y + WS.SHOWN_TOUCH)
	if is_nan(y): # pan d'une colonne voisine, hors de cette fenêtre
		y = ShownGround.floor_at(shape, edits, x, z, r.y + WS.SHOWN_TOUCH)
	return (r.x + r.y) * 0.5 if is_nan(y) else y


## Décors de la colonne (x, z) choisis par l'allure (Allure.semer), au pied sur
## le sol montré `ground` ; faux si elle garde la répartition de base. Mêmes
## conditions que plan_column.
static func _semer(shape: WorldShape, edits: ChunkEdits, prop_seed: int, x: int, z: int, density: int,
		ground: ShownGround, out: Dictionary) -> bool:
	var allure := VisualSettings.allure()
	if not allure.seme() or not WorldShape.is_inside(x, z):
		return false
	var col := shape.column(x, z)
	if col.x < WS.SEA_LEVEL:
		return false
	var c := ground.top_corners(x, col.x, z)
	var pente := 1.0 - Vector3(c.x + c.z - c.y - c.w, 2.0, c.x + c.y - c.z - c.w).normalized().y
	var liste := allure.semer(x, z, col, pente, WorldFeatures.hash2(prop_seed, x, z))
	var e := edits.get_block(Vector3i(x, col.x - 1, z))
	var above := edits.get_block(Vector3i(x, col.x, z))
	if above < 0:
		above = shape.block_at(x, col.x, z)
	if (e >= 0 and e != col.z) or above != Blocks.AIR:
		return true
	if density < WS.PER_MILLE and WorldFeatures.hash2(prop_seed + WS.PROPS_DENSITY_SALT, x, z) % WS.PER_MILLE >= density:
		return true
	for d: Dictionary in liste:
		var fx := 0.5 + float(d.get("dx", 0.0))
		var fz := 0.5 + float(d.get("dz", 0.0))
		var y := _foot_y(shape, edits, ground, x + fx, z + fz, col.x)
		var b := Basis(Vector3.UP, float(d.get("angle", 0.0))).scaled(Vector3.ONE * float(d.get("echelle", 1.0)))
		_append(out, d["kind"], Transform3D(b, Vector3(x + fx, y, z + fz)), d.get("couleur", Color(0, 0, 0, 1)))
	return true


## Élément de la colonne (x, z) : {kind, transform, custom}, ou vide. Seulement
## sur le dessus d'origine de la colonne, intact, avec de l'air au-dessus
## (pas sous l'eau, pas sous une construction, pas au pied d'un tronc).
## `shown` : sol montré du carré (relief sans cubes) ; nul : lu ici s'il le faut.
static func plan_column(shape: WorldShape, edits: ChunkEdits, prop_seed: int, x: int, z: int,
		density: int = WS.PER_MILLE, shown: ShownGround = null) -> Dictionary:
	if not WorldShape.is_inside(x, z):
		return {}
	# Éclaircie (réglage de qualité) : un tirage à part, toujours le même pour
	# la colonne.
	if density < WS.PER_MILLE and WorldFeatures.hash2(prop_seed + WS.PROPS_DENSITY_SALT, x, z) % WS.PER_MILLE >= density:
		return {}
	var col := shape.column(x, z)
	var h := col.x
	var top := col.z
	var ground := Vector3i(x, h - 1, z)
	if h < WS.SEA_LEVEL:
		return {}
	# Dessus intact (le bloc d'origine, pas un bloc posé à sa place) et air au-dessus.
	var e := edits.get_block(ground)
	if e >= 0 and e != top:
		return {}
	var above := edits.get_block(ground + Vector3i.UP)
	if above < 0:
		above = shape.block_at(x, h, z)
	if above != Blocks.AIR:
		return {}
	var r := WorldFeatures.hash2(prop_seed, x, z)
	var roll := r % WS.PER_MILLE
	var kind := -1
	var custom := Color(0.0, 0.0, 0.0, 1.0)
	match top:
		Blocks.GRASS:
			if col.y == Biomes.FOREST:
				if roll < WS.PROPS_FERN_PER_MILLE:
					kind = Kind.FERN
				elif roll < WS.PROPS_FERN_PER_MILLE + WS.PROPS_MUSHROOM_PER_MILLE:
					kind = Kind.MUSHROOM
					custom = MUSHROOM_COLORS[(r >> 20) % MUSHROOM_COLORS.size()]
				elif roll < WS.PROPS_FERN_PER_MILLE + WS.PROPS_GRASS_TUFT_PER_MILLE:
					kind = Kind.GRASS
			elif col.y == Biomes.MOUNTAINS and roll < WS.PROPS_MOUNTAIN_ROCK_PER_MILLE:
				kind = Kind.ROCK
			elif roll < WS.PROPS_FLOWER_PER_MILLE:
				kind = Kind.FLOWER
				custom = FLOWER_COLORS[(r >> 20) % FLOWER_COLORS.size()]
			elif roll < WS.PROPS_FLOWER_PER_MILLE + WS.PROPS_ROCK_PER_MILLE:
				kind = Kind.ROCK
			elif roll < WS.PROPS_FLOWER_PER_MILLE + WS.PROPS_ROCK_PER_MILLE + WS.PROPS_GRASS_TUFT_PER_MILLE:
				kind = Kind.GRASS
		Blocks.MUD:
			if roll < WS.PROPS_REED_PER_MILLE:
				kind = Kind.REED
		Blocks.GLOWMOSS:
			if roll < WS.PROPS_REED_PER_MILLE / 2:
				kind = Kind.REED
		Blocks.SAND, Blocks.CLAY:
			if roll < WS.PROPS_PEBBLE_PER_MILLE:
				kind = Kind.PEBBLES
		Blocks.STONE, Blocks.SNOW:
			if roll < WS.PROPS_MOUNTAIN_ROCK_PER_MILLE:
				kind = Kind.ROCK
	if kind < 0:
		return {}
	if VisualSettings.relief():
		if shown == null:
			shown = _read_ground(shape, edits, x, z, 1)
		if kind == Kind.ROCK or kind == Kind.PEBBLES:
			var c := shown.top_corners(x, h, z)
			if absf(c.w - c.x) > STONE_SLOPE_MAX or absf(c.y - c.z) > STONE_SLOPE_MAX:
				return {} # une pierre ne tient pas dans une pente raide
	custom.a = lerpf(WS.PROPS_BRIGHTNESS_MIN, WS.PROPS_BRIGHTNESS_MAX, float((r >> 13) & 0xFF) / 255.0)
	var jx := (float((r >> 4) & 0xFF) / 255.0 - 0.5) * 2.0 * WS.PROPS_JITTER
	var jz := (float((r >> 24) & 0x3F) / 63.0 - 0.5) * 2.0 * WS.PROPS_JITTER
	var angle := float((r >> 10) & 0x3FF) / 1024.0 * TAU
	var scale := lerpf(WS.PROPS_SCALE_MIN, WS.PROPS_SCALE_MAX, float((r >> 16) & 0xF) / 15.0)
	var basis := Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale)
	var foot := float(h) if shown == null else _foot_y(shape, edits, shown, x + 0.5 + jx, z + 0.5 + jz, h)
	return {"kind": kind, "custom": custom,
		"transform": Transform3D(basis, Vector3(x + 0.5 + jx, foot, z + 0.5 + jz))}


## Arbre `cell` (WorldFeatures.tree_cell) : un pan de tronc par bloc de bois
## encore en place, une boule de feuillage par bloc de feuilles en place qui
## touche l'air (les feuilles cachées au cœur de la couronne n'en ont pas).
static func _plan_tree(shape: WorldShape, edits: ChunkEdits, prop_seed: int, cell: Vector4i, out: Dictionary) -> void:
	# Cases pleines de l'arbre (bois et feuilles encore en place).
	var filled := {}
	for y in range(cell.z, cell.w):
		var pos := Vector3i(cell.x, y, cell.y)
		if _block(shape, edits, pos) != Blocks.LOG:
			continue
		filled[pos] = Blocks.LOG
		var t := Transform3D(Basis.IDENTITY, Vector3(cell.x + 0.5, y, cell.y + 0.5))
		_append(out, Kind.TRUNK_BASE if y == cell.z else Kind.TRUNK, t, Color(0.0, 0.0, 0.0, 1.0))
	var r := WS.TREE_CROWN_RADIUS
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x := cell.x + dx
			var z := cell.y + dz
			# Hauteur de colonne 0 : la tranche n'est pas bornée par le sol ;
			# _block dit ensuite si la feuille est vraiment là.
			var span := WorldFeatures.tree_span_in(cell, x, z, 0)
			for y in range(span.z, span.w):
				var pos := Vector3i(x, y, z)
				if _block(shape, edits, pos) == Blocks.LEAVES:
					filled[pos] = Blocks.LEAVES
	for pos: Vector3i in filled:
		if _block_is_trunk(cell, pos):
			continue
		var exposed := false
		for d: Vector3i in [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			if not filled.has(pos + d):
				exposed = true
				break
		if _wants_blob(pos, exposed, filled):
			_append_blob(prop_seed, pos, out)


## Une feuille sur deux (en damier) porte une boule, plus grosse : moins de
## bosses, une couronne plus lisible. Les feuilles paires en ont toujours une ;
## une feuille impaire seulement si elle touche l'air sans voisine paire (sinon
## une feuille isolée resterait sans boule, donc invisible près du joueur).
static func _wants_blob(pos: Vector3i, exposed: bool, filled: Dictionary) -> bool:
	if (pos.x + pos.y + pos.z) % 2 == 0:
		return true
	if not exposed:
		return false
	for d: Vector3i in [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		if filled.get(pos + d, Blocks.AIR) == Blocks.LEAVES:
			return false
	return true


## Feuilles posées (modifications) dont la colonne est dans le carré.
static func _plan_placed_leaves(edits: ChunkEdits, prop_seed: int, x0: int, z0: int, out: Dictionary) -> void:
	var half := WS.PROPS_CHUNK / 2
	var ids: Array[int] = [Blocks.LEAVES]
	for cy in range(half, WS.WORLD_HEIGHT + half, WS.PROPS_CHUNK + 1):
		for pos in edits.find_blocks_near(Vector3i(x0 + half, cy, z0 + half), half, ids):
			if pos.x >= x0 and pos.x < x0 + WS.PROPS_CHUNK and pos.z >= z0 and pos.z < z0 + WS.PROPS_CHUNK:
				_append_blob(prop_seed, pos, out)


## Blocs habillés (réglage « dress ») dont la colonne est dans le carré.
static func _plan_dressed_blocks(shape: WorldShape, edits: ChunkEdits, prop_seed: int, x0: int, z0: int,
		out: Dictionary) -> void:
	var half := WS.PROPS_CHUNK / 2
	var ids := Blocks.dressed_blocks()
	for cy in range(half, WS.WORLD_HEIGHT + half, WS.PROPS_CHUNK + 1):
		for pos in edits.find_blocks_near(Vector3i(x0 + half, cy, z0 + half), half, ids):
			if pos.x >= x0 and pos.x < x0 + WS.PROPS_CHUNK and pos.z >= z0 and pos.z < z0 + WS.PROPS_CHUNK:
				for e: Dictionary in plan_dress(shape, edits, prop_seed, pos):
					_append(out, e["kind"], e["transform"], e["custom"])


## Habillage du bloc `pos` : [{kind, transform, custom}], vide s'il n'en a
## pas ou si les Blocks.dress_span - 1 blocs dessous ne peuvent pas le
## porter (dress_base) : on voit alors les cubes et leurs signes. Le menhir
## (ou la Pierre-Mère et ses éclats) tourné d'un quart de tour tiré de la
## seed, et des pierres tombées (cailloux réduits) au pied, sur les côtés de
## plain-pied (de l'air, un bloc plein dessous). Fonction pure de la seed et
## des modifications.
static func plan_dress(shape: WorldShape, edits: ChunkEdits, prop_seed: int, pos: Vector3i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var id := _block(shape, edits, pos)
	var dress := Blocks.dress_of(id)
	var kind := PropMeshes.dress_kind(dress)
	if kind < 0:
		return out
	var span := Blocks.dress_span(dress)
	for dy in range(1, span):
		if not Blocks.is_dress_base(_block(shape, edits, pos - Vector3i(0, dy, 0))):
			return out
	var h := WorldFeatures.hash2(prop_seed + WS.DRESS_SALT, pos.x * 31 + pos.y, pos.z)
	var turn := Basis(Vector3.UP, float(h & 3) * PI / 2.0)
	out.append({"kind": kind, "custom": MidPolyStyle.dress_custom(id),
		"transform": Transform3D(turn, Vector3(pos.x + 0.5, pos.y, pos.z + 0.5))})
	var foot := pos - Vector3i(0, span - 1, 0)
	for d in DRESS_SIDES:
		var side := foot + d
		var r := WorldFeatures.hash2(prop_seed + WS.DRESS_SALT, side.x * 31 + side.y, side.z)
		if r % WS.PER_MILLE >= WS.DRESS_DEBRIS_PER_MILLE:
			continue
		if _block(shape, edits, side) != Blocks.AIR or not Blocks.is_solid(_block(shape, edits, side + Vector3i.DOWN)):
			continue
		var basis := Basis(Vector3.UP, float((r >> 10) & 0x3FF) / 1024.0 * TAU).scaled(Vector3.ONE * WS.DRESS_DEBRIS_SCALE)
		var at := Vector3(pos.x + 0.5, foot.y, pos.z + 0.5) + Vector3(d) * WS.DRESS_DEBRIS_DISTANCE
		var bright := lerpf(WS.PROPS_BRIGHTNESS_MIN, WS.PROPS_BRIGHTNESS_MAX, float((r >> 13) & 0xFF) / 255.0)
		out.append({"kind": Kind.ROCK, "custom": Color(0.0, 0.0, 0.0, bright), "transform": Transform3D(basis, at)})
	return out


## Boule de feuillage autour du bloc de feuilles `pos`.
static func _append_blob(prop_seed: int, pos: Vector3i, out: Dictionary) -> void:
	var h := WorldFeatures.hash2(prop_seed, pos.x * 31 + pos.y, pos.z)
	var jitter := Vector3(float(h & 0xFF), float((h >> 8) & 0xFF), float((h >> 16) & 0xFF)) / 255.0 - Vector3.ONE * 0.5
	var scale := WS.LEAF_BLOB_RADIUS * lerpf(WS.LEAF_BLOB_SCALE_MIN, WS.LEAF_BLOB_SCALE_MAX, float((h >> 24) & 0x3F) / 63.0)
	var basis := Basis.from_euler(Vector3(jitter.x, jitter.y * TAU, jitter.z)).scaled(Vector3.ONE * scale)
	var center := Vector3(pos) + Vector3.ONE * 0.5 + jitter * 2.0 * WS.LEAF_BLOB_JITTER
	var bright := lerpf(WS.PROPS_BRIGHTNESS_MIN, WS.PROPS_BRIGHTNESS_MAX, float((h >> 4) & 0xFF) / 255.0)
	_append(out, Kind.LEAF_BLOB, Transform3D(basis, center), Color(0.0, 0.0, 0.0, bright))


static func _block_is_trunk(cell: Vector4i, pos: Vector3i) -> bool:
	return pos.x == cell.x and pos.z == cell.y and pos.y >= cell.z and pos.y < cell.w


## Ajoute une instance (transformation 3 × 4 par lignes, puis donnée
## personnalisée) au tableau de travail de `kind`.
static func _append(out: Dictionary, kind: int, t: Transform3D, custom: Color) -> void:
	if not out.has(kind):
		out[kind] = []
	var buf: Array = out[kind]
	var b := t.basis
	buf.append_array([b.x.x, b.y.x, b.z.x, t.origin.x,
		b.x.y, b.y.y, b.z.y, t.origin.y,
		b.x.z, b.y.z, b.z.z, t.origin.z,
		custom.r, custom.g, custom.b, custom.a])
