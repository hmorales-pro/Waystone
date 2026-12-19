extends SceneTree
## Tests automatiques, sans affichage :
##   godot --headless --path . -s tests/run_tests.gd
## (ou tools/run_tests.sh, qui échoue aussi si Godot affiche une erreur).
## Code de sortie 0 = tout passe.

const TEST_WORLD := "__test_monde"
const TEST_SEED := 123456789

var _failures := 0
var _checks := 0
var _current := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	_test("seed : parse et hash stables", _test_seed_util)
	_test("forme du monde : déterminisme", _test_shape_determinism)
	_test("forme du monde : bords = océan profond", _test_shape_edges)
	_test("forme du monde : terre et mer équilibrées", _test_shape_land_ratio)
	_test("forme du monde : point d'apparition", _test_spawn)
	_test("générateur : chunk = WorldShape", _test_generator_matches_shape)
	_test("générateur : hors du monde = vide", _test_generator_outside)
	_test("bibliothèque de blocs", _test_block_library)
	_test("sauvegarde world.json", _test_world_save)
	await _test_async("partie solo : le joueur atterrit sur le terrain", _test_solo_game)

	print("")
	print("%d vérifications, %d échec(s), %d ms" % [_checks, _failures, Time.get_ticks_msec() - t0])
	_cleanup_test_world()
	quit(1 if _failures > 0 else 0)


# --- Mini framework ----------------------------------------------------------

func _test(title: String, fn: Callable) -> void:
	_current = title
	var before := _failures
	fn.call()
	print(("  OK   " if _failures == before else "  ÉCHEC ") + title)


func _test_async(title: String, fn: Callable) -> void:
	_current = title
	var before := _failures
	await fn.call()
	print(("  OK   " if _failures == before else "  ÉCHEC ") + title)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("    [%s] %s" % [_current, msg])


# --- Tests unitaires ---------------------------------------------------------

func _test_seed_util() -> void:
	check(SeedUtil.parse("") == null, "vide -> null")
	check(SeedUtil.parse(" 42 ") == 42, "nombre -> entier")
	check(SeedUtil.parse("-7") == -7, "nombre négatif")
	var a: int = SeedUtil.parse("Waystone")
	check(a == SeedUtil.parse("Waystone"), "texte -> hash stable")
	check(a != SeedUtil.parse("waystone"), "hash sensible à la casse")
	# Valeur de référence FNV-1a 64 bits de « a » : 0xaf63dc4c8601ec8c.
	check(SeedUtil.hash_text("a") == -5808556873153909620, "FNV-1a conforme")
	check(SeedUtil.random_seed() >= 0, "seed aléatoire positive")


func _test_shape_determinism() -> void:
	var a := WorldShape.new(TEST_SEED)
	var b := WorldShape.new(TEST_SEED)
	var c := WorldShape.new(TEST_SEED + 1)
	var differs := 0
	for i in 200:
		var x := (i * 7919) % WS.WORLD_SIZE
		var z := (i * 104729) % WS.WORLD_SIZE
		check(a.surface_height(x, z) == b.surface_height(x, z), "même seed, même hauteur en %d,%d" % [x, z])
		if a.surface_height(x, z) != c.surface_height(x, z):
			differs += 1
	check(differs > 100, "une autre seed donne un autre monde (%d/200 différences)" % differs)
	check(WorldShape.derive_seed(1, 1) != WorldShape.derive_seed(1, 2), "sous-seeds distinctes")
	check(WorldShape.derive_seed(-5, 3) >= 0, "sous-seed positive")


func _test_shape_edges() -> void:
	for s in [TEST_SEED, 1, 42, -999]:
		var shape := WorldShape.new(s)
		for i in range(0, WS.WORLD_SIZE, 64):
			for p: Vector2i in [Vector2i(i, 0), Vector2i(0, i), Vector2i(i, WS.WORLD_SIZE - 1), Vector2i(WS.WORLD_SIZE - 1, i)]:
				var h := shape.surface_height(p.x, p.y)
				check(h <= WS.OCEAN_FLOOR + 2, "seed %d : bord %s trop haut (%d)" % [s, p, h])
		check(shape.surface_height(-1, 10) == 0, "hors du monde = 0")
		check(shape.surface_height(WS.WORLD_SIZE, 10) == 0, "hors du monde = 0")


func _test_shape_land_ratio() -> void:
	for s in [TEST_SEED, 1, 42, -999, 2026]:
		var shape := WorldShape.new(s)
		var land := 0
		var total := 0
		var max_h := 0
		for x in range(0, WS.WORLD_SIZE, 32):
			for z in range(0, WS.WORLD_SIZE, 32):
				var h := shape.surface_height(x, z)
				max_h = maxi(max_h, h)
				total += 1
				if h > WS.SEA_LEVEL:
					land += 1
		var ratio := float(land) / total
		check(ratio > 0.15 and ratio < 0.8, "seed %d : part de terre %.2f hors de [0.15, 0.8]" % [s, ratio])
		check(max_h > WS.SEA_LEVEL + 10, "seed %d : pas de relief (max %d)" % [s, max_h])
		check(max_h <= WS.TERRAIN_MAX_Y, "seed %d : dépasse TERRAIN_MAX_Y" % s)


func _test_spawn() -> void:
	for s in [TEST_SEED, 1, 42, -999, 2026]:
		var shape := WorldShape.new(s)
		var p := shape.find_spawn_point()
		var h := shape.surface_height(floori(p.x), floori(p.z))
		check(WorldShape.is_inside(floori(p.x), floori(p.z)), "seed %d : apparition hors du monde" % s)
		check(h > WS.SEA_LEVEL, "seed %d : apparition dans l'eau (h=%d)" % [s, h])
		check(absf(p.y - h) < 1.0, "seed %d : apparition pas au niveau du sol" % s)
		check(shape.block_at(floori(p.x), h - 1, floori(p.z)) == Blocks.GRASS, "seed %d : apparition pas sur l'herbe" % s)


func _test_generator_matches_shape() -> void:
	var shape := WorldShape.new(TEST_SEED)
	var gen := WorldGenerator.new(shape)
	var spawn := shape.find_spawn_point()
	# Chunks : autour du point d'apparition (terre), et en pleine mer.
	var origins: Array[Vector3i] = []
	var sy := floori(spawn.y) - 8
	for dy in [-16, 0, 16]:
		origins.append(Vector3i(floori(spawn.x) & ~15, (sy + dy) & ~15, floori(spawn.z) & ~15))
	origins.append(Vector3i(64, 48, 64)) # près du bord : océan
	origins.append(Vector3i(64, 16, 64))
	for origin in origins:
		var buf := VoxelBuffer.new()
		buf.create(WS.CHUNK_SIZE, WS.CHUNK_SIZE, WS.CHUNK_SIZE)
		gen.generate_block(buf, Vector3(origin), 0)
		var mismatches := 0
		for z in WS.CHUNK_SIZE:
			for x in WS.CHUNK_SIZE:
				for y in WS.CHUNK_SIZE:
					var expected := shape.block_at(origin.x + x, origin.y + y, origin.z + z)
					var got := buf.get_voxel(x, y, z, VoxelBuffer.CHANNEL_TYPE)
					if got != expected:
						mismatches += 1
		check(mismatches == 0, "chunk %s : %d voxels différents de WorldShape" % [origin, mismatches])


func _test_generator_outside() -> void:
	var gen := WorldGenerator.new(WorldShape.new(TEST_SEED))
	for origin in [Vector3i(-16, 32, 0), Vector3i(0, 32, WS.WORLD_SIZE), Vector3i(0, -16, 0), Vector3i(0, WS.WORLD_HEIGHT, 0)]:
		var buf := VoxelBuffer.new()
		buf.create(WS.CHUNK_SIZE, WS.CHUNK_SIZE, WS.CHUNK_SIZE)
		gen.generate_block(buf, Vector3(origin), 0)
		var non_air := 0
		for z in WS.CHUNK_SIZE:
			for x in WS.CHUNK_SIZE:
				for y in WS.CHUNK_SIZE:
					if buf.get_voxel(x, y, z, VoxelBuffer.CHANNEL_TYPE) != Blocks.AIR:
						non_air += 1
		check(non_air == 0, "chunk %s hors du monde non vide (%d)" % [origin, non_air])


func _test_block_library() -> void:
	check(Blocks.DEFS.size() == Blocks.COUNT, "Blocks.DEFS et Blocks.COUNT cohérents")
	var lib := BlockLibrary.build_library()
	check(lib.models.size() == Blocks.COUNT, "un modèle par bloc")
	check(lib.models[Blocks.AIR] is VoxelBlockyModelEmpty, "l'air est vide")
	for id in range(1, Blocks.COUNT):
		var m: VoxelBlockyModel = lib.models[id]
		check(m is VoxelBlockyModelCube, "bloc %d est un cube" % id)
		check(m.collision_aabbs.is_empty() != Blocks.is_solid(id), "collision du bloc %d cohérente" % id)
	var img := BlockLibrary.build_atlas_image()
	check(img.get_width() == BlockLibrary.TILE_PX * BlockLibrary.ATLAS_TILES, "taille de l'atlas")
	check(img.get_pixel(Blocks.GRASS * BlockLibrary.TILE_PX + 3, 2 * BlockLibrary.TILE_PX + 3).g > 0.5, "dessus de l'herbe vert")


func _test_world_save() -> void:
	_cleanup_test_world()
	check(not WorldSave.exists(TEST_WORLD), "monde de test absent au départ")
	var big_seed := 9007199254740993 # 2^53 + 1 : perdu si stocké en flottant
	var s1 := WorldSave.load_or_create(TEST_WORLD, big_seed)
	check(s1 != null and WorldSave.exists(TEST_WORLD), "création")
	var s2 := WorldSave.load_or_create(TEST_WORLD, 1)
	check(s2 != null and s2.world_seed == big_seed, "rechargement : même seed exacte (seed 64 bits)")
	check(s2.created_at == s1.created_at, "date de création conservée")
	var s3 := WorldSave.load_or_create(TEST_WORLD + "_aleatoire", null)
	check(s3 != null and s3.world_seed >= 0, "seed aléatoire")
	_remove_world(TEST_WORLD + "_aleatoire")
	_cleanup_test_world()


# --- Test d'intégration ------------------------------------------------------

func _test_solo_game() -> void:
	_cleanup_test_world()
	var session: Node = root.get_node("Session") # autoload (pas connu à la compilation avec -s)
	session.start_solo(TEST_WORLD, TEST_SEED)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)

	var player: Player = null
	var t := 0.0
	while t < 5.0 and player == null:
		await process_frame
		t += 1.0 / 60.0
		player = game.local_player
	check(player != null, "le joueur local apparaît (infos du monde reçues via RPC)")
	if player == null:
		game.queue_free()
		return

	var shape := WorldShape.new(TEST_SEED)
	var spawn := shape.find_spawn_point()
	check(player.global_position.distance_to(spawn) < 0.01, "apparition au point calculé par le serveur")
	check(game.world.shape != null and game.world.shape.world_seed == TEST_SEED, "le client construit le monde avec la seed du serveur")

	# Attendre que le terrain soit chargé sous le joueur.
	var start := Time.get_ticks_msec()
	while player.waiting_for_terrain and Time.get_ticks_msec() - start < 30000:
		await physics_frame
	check(not player.waiting_for_terrain, "le terrain se charge sous le joueur")
	var load_ms := Time.get_ticks_msec() - start
	print("    terrain chargé en %d ms" % load_ms)

	# Laisser tourner la physique 3 s : le joueur doit rester posé au sol.
	for i in 180:
		await physics_frame
	var h := shape.surface_height(floori(player.global_position.x), floori(player.global_position.z))
	check(absf(player.global_position.y - h) < 0.6,
		"le joueur tient sur le sol (y=%.2f, sol=%d)" % [player.global_position.y, h])
	check(player.is_on_floor(), "le joueur touche le sol")

	game.queue_free()
	await process_frame
	session.stop()
	_cleanup_test_world()


# --- Utilitaires -------------------------------------------------------------

func _cleanup_test_world() -> void:
	_remove_world(TEST_WORLD)


func _remove_world(world_name: String) -> void:
	var dir := WorldSave.world_dir(world_name)
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)
