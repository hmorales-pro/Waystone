extends SceneTree
## Mesure le coût géométrique du style mid-poly (jalon 7, approche C) par
## réglage de qualité, sur de vrais chunks générés :
##   godot --headless --path . -s tools/mesh_cost.gd -- --seed=123456789
## 1. Terrain : triangles du mesher blocky par colonne de chunks, ancien
##    style et mid-poly (mêmes cubes : seuls les shaders changent), et temps
##    du mesher. Échantillon : COLUMNS × COLUMNS colonnes de chunks réparties
##    sur le monde, de y = 0 jusqu'au sommet du relief.
## 2. Éléments décoratifs (SurfaceProps) : pour VIEWERS points de vue sur la
##    terre ferme, les carrés calculés autour du joueur pour chaque réglage :
##    éléments, triangles dessinés (distances de dessin et niveau de détail
##    des boules de feuillage, mesurées comme Godot au centre de chaque
##    MultiMesh), triangles qui projettent une ombre (SurfaceProps.update_shadows),
##    temps de calcul.
## 3. Pierres de chemin (jalon 9) : triangles des habillages (menhir, Pierre-
##    Mère et ses éclats) face à leur plafond, des lueurs (un carré par pierre
##    rallumée et la Mère, un seul appel de dessin) et des rochers des filons.
## 4. Bêtes (jalon 10) : triangles et pièces de chaque espèce, de près et au
##    loin, dans les deux styles, face à leurs plafonds ; puis, pour chaque
##    réglage, ce que dessinent les troupeaux autour des points de vue (tous
##    éveillés, à leur place de réveil) et au pire (l'instantané plein).
## 5. Relief sans cubes (affichage par défaut) : triangles et temps de calcul du
##    sol montré par carré, éléments décoratifs, arbres entiers. Les points 1 et
##    2 mesurent les cubes (--relief=0).
## Les passes plein écran (arêtes, SSAO) coûtent par pixel : voir
## docs/plan_jalon7.md.

const COLUMNS := 8
const CHUNK := WS.CHUNK_SIZE
## Points de vue : grille de VIEWER_GRID × VIEWER_GRID points sur le centre du
## monde (VIEWER_SPAN blocs de côté), gardés s'ils sont sur la terre ferme,
## au plus VIEWERS.
const VIEWER_GRID := 6
const VIEWER_SPAN := 1200
const VIEWERS := 12
## Hauteur des yeux au-dessus du sol (blocs).
const EYE_HEIGHT := 1.6

var _seed := 123456789


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = arg.trim_prefix("--seed=").to_int()
	var shape := WorldShape.new(_seed)
	_measure_terrain(shape)
	_measure_props(shape)
	_measure_waystones()
	_measure_animals(shape)
	_measure_relief(shape)
	quit()


func _measure_waystones() -> void:
	print("Pierres de chemin :")
	var dresses := {PropMeshes.Kind.WAYSTONE_DRESS: WS.DRESS_WAYSTONE_TRIANGLES_MAX,
		PropMeshes.Kind.MOTHER_DRESS: WS.DRESS_MOTHER_TRIANGLES_MAX}
	for kind: int in dresses:
		print("  habillage %s : %d triangles (plafond %d)" % [PropMeshes.Kind.find_key(kind),
			PropMeshes.triangle_count(kind), dresses[kind]])
	print("  lueurs : 2 triangles chacune, au plus %d, 1 appel de dessin" % (WS.WAYSTONE_TARGET + 1))
	var allure := Allure.new()
	for form in 3:
		print("  rocher de filon, aspect %d : %d triangles, fleurs %d" % [form, _triangles(allure.maillage_filon(form, false, false)),
			_triangles(allure.maillage_fleurs_filon(form, false))])


func _measure_animals(shape: WorldShape) -> void:
	print("Bêtes :")
	var worst := {}
	for midpoly in [true, false]:
		var limit := WS.ANIMAL_TRIANGLES_MAX if midpoly else WS.ANIMAL_BOX_PARTS_MAX * 12
		print("  %s : plafonds de %d triangles (près), %d (loin), %d pièces" % ["mid-poly" if midpoly else "blocs", limit,
			WS.ANIMAL_FAR_TRIANGLES_MAX, WS.ANIMAL_PARTS_MAX])
		var most := Vector3i.ZERO
		for key in Animals.keys():
			var def := Animals.species(key)
			var cost := Vector3i(AnimalMesh.triangle_count(def, midpoly, false), AnimalMesh.triangle_count(def, midpoly, true),
				AnimalMesh.pieces(def, midpoly).size())
			most = Vector3i(maxi(most.x, cost.x), maxi(most.y, cost.y), maxi(most.z, cost.z))
			print("    %-20s près %3d, loin %3d, %d pièces%s" % [def["name"], cost.x, cost.y, cost.z,
				"" if cost.x <= limit and cost.y <= WS.ANIMAL_FAR_TRIANGLES_MAX and cost.z <= WS.ANIMAL_PARTS_MAX else "  DÉPASSE"])
		worst[midpoly] = most
	# Les troupeaux de chaque point de vue : [distance, espèce] par bête.
	var spawn := shape.find_spawn_point()
	var welcome := HerdSites.welcome_herd(shape, spawn)
	var around: Array = []
	for eye in _viewers(shape):
		var beasts: Array = []
		for h in HerdSites.herds_near(shape, spawn, eye, WS.ANIMAL_SEND_RADIUS + WS.ANIMAL_CELL, null, welcome):
			for rank: int in h["size"]:
				beasts.append([eye.distance_to(Vector3(HerdSites.wake_spot(shape, spawn, h, rank, HerdSites.first_day()))), h["species"]])
		beasts.sort()
		around.append(beasts)
	for level in WS.QUALITY_LEVELS:
		var q: Dictionary = WS.QUALITY_PRESETS[level]
		var near_max: int = q["animal_near_max"]
		for midpoly in [true, false]:
			var drawn := 0
			var tris := 0
			var calls := 0
			var busiest := 0
			for beasts: Array in around:
				var here := 0
				var near := 0
				var far := {}
				for b: Array in beasts:
					if b[0] > q["animal_distance"]:
						break
					drawn += 1
					var def := Animals.species(b[1])
					var close: bool = b[0] <= q["animal_lod_distance"] and near < near_max
					here += AnimalMesh.triangle_count(def, midpoly, not close)
					near += int(close)
					if close:
						calls += AnimalMesh.pieces(def, midpoly).size()
					else:
						far[b[1]] = true
				calls += far.size()
				tris += here
				busiest = maxi(busiest, here)
			var most: Vector3i = worst[midpoly]
			print("  %s, %s : en moyenne %.1f bêtes, %d triangles, %.1f appels ; au plus %d triangles ; instantané plein : %d triangles, %d appels" % [
				level, "mid-poly" if midpoly else "blocs", float(drawn) / around.size(), tris / around.size(), float(calls) / around.size(),
				busiest, near_max * most.x + maxi(WS.ANIMAL_SNAPSHOT_MAX - near_max, 0) * most.y,
				near_max * most.z + Animals.keys().size()])


## Points de vue sur la terre ferme (VIEWER_GRID, VIEWER_SPAN, VIEWERS).
func _viewers(shape: WorldShape) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var origin := (WS.WORLD_SIZE - VIEWER_SPAN) / 2
	for i in VIEWER_GRID:
		for j in VIEWER_GRID:
			var x := origin + i * VIEWER_SPAN / (VIEWER_GRID - 1)
			var z := origin + j * VIEWER_SPAN / (VIEWER_GRID - 1)
			var h := shape.surface_height(x, z)
			if h > WS.SEA_LEVEL and out.size() < VIEWERS:
				out.append(Vector3(x + 0.5, h + EYE_HEIGHT, z + 0.5))
	return out


func _measure_terrain(shape: WorldShape) -> void:
	var generator := WorldGenerator.new(shape, null)
	var buffers: Array[VoxelBuffer] = []
	var step := WS.WORLD_SIZE / COLUMNS
	var top_chunk := ceili(float(WS.TERRAIN_MAX_Y) / CHUNK)
	for i in COLUMNS:
		for j in COLUMNS:
			var cx := (i * step + step / 2) / CHUNK * CHUNK
			var cz := (j * step + step / 2) / CHUNK * CHUNK
			for cy in top_chunk:
				# Le mesher demande une bordure d'un voxel autour du chunk.
				var buf := VoxelBuffer.new()
				buf.create(CHUNK + 2, CHUNK + 2, CHUNK + 2)
				generator._generate_block(buf, Vector3i(cx - 1, cy * CHUNK - 1, cz - 1), 0)
				buffers.append(buf)
	print("Terrain : %d chunks (%d colonnes de %d chunks)" % [buffers.size(), COLUMNS * COLUMNS, top_chunk])
	for midpoly in [false, true]:
		VisualSettings.configure(midpoly, WS.QUALITY_DEFAULT, false)
		var mesher := VoxelMesherBlocky.new()
		mesher.library = BlockLibrary.build_library()
		var tris := 0
		var non_empty := 0
		var worst := 0
		var start := Time.get_ticks_usec()
		for buf in buffers:
			var t := _triangles(mesher.build_mesh(buf, []))
			tris += t
			worst = maxi(worst, t)
			if t > 0:
				non_empty += 1
		var elapsed := Time.get_ticks_usec() - start
		print("  %s : %d triangles par colonne de chunks, %.0f par chunk non vide (max %d), %.2f ms par chunk" % [
			"mid-poly" if midpoly else "blocs", tris / (COLUMNS * COLUMNS), float(tris) / maxi(1, non_empty),
			worst, elapsed / 1000.0 / buffers.size()])


## Sol montré, éléments et arbres entiers autour des points de vue (allure de base).
func _measure_relief(shape: WorldShape) -> void:
	VisualSettings.configure(true, WS.QUALITY_DEFAULT, true)
	ReliefMesh.prepare()
	var edits := ChunkEdits.new()
	var allure := VisualSettings.allure()
	var viewers := _viewers(shape)
	print("Relief sans cubes : %d points de vue sur la terre ferme" % viewers.size())
	var squares := 0
	var tris := 0
	var water := 0
	var usec := 0
	var worst := 0
	for eye in viewers:
		var center := ReliefView.key_of(floori(eye.x), floori(eye.z))
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var square := ReliefMesh.new()
				square.build(shape, edits, center + Vector2i(dx, dz))
				squares += 1
				tris += square.pos.size() / 3
				water += square.wpos.size() / 3
				usec += square.usec
				worst = maxi(worst, square.usec)
	var across := 2 * WS.VIEW_DISTANCE / ReliefMesh.SIZE + 1
	print("  sol : %d triangles par carré (eau : %d), %.2f ms par carré (au pire %.2f) ; %d carrés à la fois au plus" % [
		tris / squares, water / squares, usec / 1000.0 / squares, worst / 1000.0, across * across])
	var tree := {}
	for i in 2 * ArbreMesh.Essence.size():
		tree[i] = Vector2i(_drawn(allure.maillage_arbre(i / 2, i % 2, false)), _drawn(allure.maillage_arbre(i / 2, i % 2, true)))
	for level in WS.QUALITY_LEVELS:
		var q: Dictionary = WS.QUALITY_PRESETS[level]
		var trees := 0
		var drawn := 0
		for eye in viewers:
			var here := ForetView.cle(floori(eye.x), floori(eye.z))
			var r := ceili(float(WS.VIEW_DISTANCE) / ForetView.REGION)
			for dz in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var plan := {}
					ForetView.planter(shape, edits, allure, here + Vector2i(dx, dz), plan)
					for k: int in plan:
						var n := (plan[k] as PackedFloat32Array).size() / SurfaceProps.FLOATS_PER_INSTANCE
						var near := eye.distance_to(_center(plan[k])) < float(q["tree_lod_distance"])
						trees += n
						drawn += n * ((tree[k] as Vector2i).x if near else (tree[k] as Vector2i).y)
		print("  arbres, %s : %d autour du joueur, %d triangles" % [level, trees / viewers.size(), drawn / viewers.size()])


func _measure_props(shape: WorldShape) -> void:
	var prop_seed := WorldShape.derive_seed(_seed, WS.PROPS_SEED_SALT)
	var edits := ChunkEdits.new()
	var viewers := _viewers(shape)
	var tri := {}
	for kind: int in PropMeshes.Kind.values():
		tri[kind] = PropMeshes.triangle_count(kind)
	print("Éléments décoratifs : %d points de vue sur la terre ferme" % viewers.size())
	for level in WS.QUALITY_LEVELS:
		var q: Dictionary = WS.QUALITY_PRESETS[level]
		var radius: int = q["props_radius"]
		var instances := 0
		var drawn := 0
		var shadow := 0
		var chunks := 0
		var usec := 0
		for eye in viewers:
			var center := SurfaceProps.chunk_key(floori(eye.x), floori(eye.z))
			for dz in range(-radius, radius + 1):
				for dx in range(-radius, radius + 1):
					var key := center + Vector2i(dx, dz)
					var t0 := Time.get_ticks_usec()
					var plan := SurfaceProps.plan_chunk(shape, edits, prop_seed, key, q["props_density"])
					usec += Time.get_ticks_usec() - t0
					chunks += 1
					var near := maxi(absi(dx), absi(dz)) <= int(q["props_shadow_chunks"])
					for kind: int in plan:
						var buffer: PackedFloat32Array = plan[kind]
						var n := buffer.size() / SurfaceProps.FLOATS_PER_INSTANCE
						instances += n
						var d := eye.distance_to(_center(buffer))
						var t := _drawn_triangles(kind, n, d, q, tri)
						drawn += t
						# Au-delà de la portée des ombres du soleil, Godot ne garde pas
						# l'élément dans la passe d'ombre.
						if not SurfaceProps.SHADOW_KINDS.has(kind) or d > float(q["sun_shadow_distance"]):
							continue
						if near:
							shadow += t
						elif kind == PropMeshes.Kind.LEAF_BLOB and t > 0:
							# Loin du joueur : l'ombre de la boule simple.
							shadow += n * tri[PropMeshes.Kind.LEAF_BLOB_FAR]
		var v := maxi(1, viewers.size())
		print("  %s (%d carrés) : %d éléments, %d triangles dessinés, %d dans l'ombre, %.2f ms par carré" % [
			level, (2 * radius + 1) * (2 * radius + 1), instances / v, drawn / v, shadow / v,
			usec / 1000.0 / maxi(1, chunks)])


## Triangles dessinés pour `n` instances de `kind` dont le MultiMesh est à
## `d` blocs de la caméra (même découpage que SurfaceProps._make_chunk_node).
func _drawn_triangles(kind: int, n: int, d: float, q: Dictionary, tri: Dictionary) -> int:
	var end: float = q["props_medium_visibility"]
	if SurfaceProps.SMALL_KINDS.has(kind):
		end = q["props_small_visibility"]
	elif SurfaceProps.TREE_KINDS.has(kind):
		end = q["props_tree_visibility"]
	if kind == PropMeshes.Kind.LEAF_BLOB:
		if d < float(q["leaf_lod_distance"]):
			return n * tri[kind]
		if d < end:
			return n * tri[PropMeshes.Kind.LEAF_BLOB_FAR]
		return 0
	# Les autres s'effacent en fondu sur un carré au-delà de `end`.
	return n * tri[kind] if d < end + WS.PROPS_CHUNK else 0


## Centre de la boîte des origines des instances (centre du MultiMesh).
func _center(buffer: PackedFloat32Array) -> Vector3:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for o in range(0, buffer.size(), SurfaceProps.FLOATS_PER_INSTANCE):
		var p := Vector3(buffer[o + 3], buffer[o + 7], buffer[o + 11])
		lo = lo.min(p)
		hi = hi.max(p)
	return (lo + hi) * 0.5


func _triangles(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var n := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		n += (indices.size() if indices != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


## Comme _triangles, pour un maillage sans indices aussi.
func _drawn(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3
