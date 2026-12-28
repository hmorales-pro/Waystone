extends RefCounted
## Tests des énigmes des pierres de chemin (core/stone_riddles.gd,
## WaystoneKeeper), appelés par tests/run_tests.gd dont ils emploient les outils
## (`t`). --only=énigme.

const NIGHT := 3.9
const DAY := 3.5
## Une graine dont une pierre de forêt a des daguets à portée (la graine des
## tests n'en a pas : elle garde toutes ses offrandes de forêt).
const DEER_SEED := 15838

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("énigme : le chemin de lueur", _test_rule)
	t._test("énigme : la pierre du marais, de la gravure au rallumage", _test_server)
	t._test("énigme : la pierre de la forêt et son compagnon", _test_deer)
	t._test("énigme : le chemin d'une bête contourne un mur", _test_path)


func _test_rule() -> void:
	var cells := {}
	var block := func(c: Vector3i) -> int: return cells.get(c, Blocks.AIR)
	var stone := Vector3i(100, 20, 100)
	cells[stone + Vector3i(9, -1, 0)] = Blocks.WATER
	t.check(not StoneRiddles.moss_path(block, stone), "sans mousse : rien")
	for x in range(2, 9):
		cells[stone + Vector3i(x, 0, x % 2)] = Blocks.GLOWMOSS
	t.check(StoneRiddles.moss_path(block, stone), "du pied à l'eau, en zigzag, la berge au-dessus de l'eau")
	cells.erase(stone + Vector3i(5, 0, 1))
	t.check(not StoneRiddles.moss_path(block, stone), "un trou dans le chemin : rien")
	cells[stone + Vector3i(5, 1, 1)] = Blocks.GLOWMOSS
	t.check(StoneRiddles.moss_path(block, stone), "une marche d'un bloc passe")
	cells.erase(stone + Vector3i(2, 0, 0))
	t.check(not StoneRiddles.moss_path(block, stone), "le chemin doit arriver au pied")


func _test_server() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	var keeper := server.waystone_keeper
	var riddled: Array[Waystones.Stone] = []
	for key: String in keeper.state.stones:
		if (keeper.state.stones[key] as Waystones.Stone).riddle == StoneRiddles.MOSS_PATH:
			riddled.append(keeper.state.stones[key])
	t.check(riddled.size() == 1 and riddled[0].biome == "waystone:marsh" and not riddled[0].lit, "une pierre à énigme, au marais")
	if riddled.is_empty():
		t._stop_server_only()
		return
	var s := riddled[0]
	var saved := Waystones.from_save(JSON.parse_string(JSON.stringify(keeper.state.to_save())))
	t.check(saved.stones[s.key].riddle == StoneRiddles.MOSS_PATH, "gardée dans waystones.json")
	var copy := Waystones.from_network(keeper.state.to_network())
	t.check(Waystones.has_riddle(copy.stones[s.key]), "envoyée aux joueurs")

	var p := ServerPlayer.new(7, "Tom", "")
	p.position = Vector3(s.pos) + Vector3(3.5, 0.0, 0.5)
	var words: Array = StoneRiddles.WORDS[StoneRiddles.MOSS_PATH]
	server.world_time = DAY
	t.check(keeper.offer_refusal(p, s.key) == words[0], "elle ne demande rien : sa gravure")
	t.check(keeper.offer_refusal(p, s.key) == StoneRiddles.NOT_NIGHT, "le jour, elle attend la nuit")
	server.world_time = NIGHT
	t.check(keeper.offer_refusal(p, s.key) == words[1] and keeper.offer_refusal(p, s.key) == words[2]
		and keeper.offer_refusal(p, s.key) == words[2], "la nuit, des indices de plus en plus clairs")

	# Le chemin, posé droit vers l'eau la plus proche.
	var shape := server.world.shape
	var water := Vector2i.ZERO
	var best := WS.RIDDLE_WATER_MAX + 1
	for x in range(-WS.RIDDLE_WATER_MAX, WS.RIDDLE_WATER_MAX + 1):
		for z in range(-WS.RIDDLE_WATER_MAX, WS.RIDDLE_WATER_MAX + 1):
			if maxi(absi(x), absi(z)) < best and shape.surface_height(s.pos.x + x, s.pos.z + z) < WS.SEA_LEVEL:
				best = maxi(absi(x), absi(z))
				water = Vector2i(x, z)
	for i in range(WS.RIDDLE_FOOT_REACH, best):
		var x := s.pos.x + clampi(water.x, -i, i)
		var z := s.pos.z + clampi(water.y, -i, i)
		if shape.surface_height(x, z) >= WS.SEA_LEVEL:
			server.world.apply_block_change(Vector3i(x, shape.surface_height(x, z), z), Blocks.GLOWMOSS)
	server.world_time = DAY
	keeper.player_sampled(p)
	t.check(not s.lit, "le jour, le chemin ne fait rien")
	server.world_time = NIGHT
	keeper.player_sampled(p)
	t.check(s.lit and s.lit_by == "Tom" and not s.fragment.is_empty(), "la nuit, la pierre se rallume au nom de qui est là")
	t._stop_server_only()


func _test_deer() -> void:
	# Sans bêtes : pas d'énigme de la forêt, la pierre prend son offrande.
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	for key: String in server.waystone_keeper.state.stones:
		t.check((server.waystone_keeper.state.stones[key] as Waystones.Stone).riddle != StoneRiddles.DEER_FOLLOWS, "sans bêtes : aucune")
	t._stop_server_only()

	t._cleanup_test_world()
	server = t._start_server_only(WS.RULES_DEFAULT, false, true, DEER_SEED)
	var keeper := server.waystone_keeper
	var found: Array[Waystones.Stone] = []
	for key: String in keeper.state.stones:
		if (keeper.state.stones[key] as Waystones.Stone).riddle == StoneRiddles.DEER_FOLLOWS:
			found.append(keeper.state.stones[key])
	t.check(found.size() == 1 and found[0].biome == "waystone:forest", "une pierre à compagnon, en forêt")
	if found.is_empty():
		t._stop_server_only()
		return
	var s := found[0]
	var herd := keeper.deer_herd(s.pos)
	t.check(not herd.is_empty(), "des daguets à portée")
	var anchor: Vector3i = herd["anchor"]
	var center := Vector2(anchor.x + 0.5, anchor.z + 0.5)
	var away := center.distance_to(Vector2(s.pos.x + 0.5, s.pos.z + 0.5))
	t.check(away <= WS.RIDDLE_HERD_MAX + 1.0, "son troupeau est tout près (%.0f blocs)" % away)
	# Nourri à son troupeau, le daguet suit jusqu'à la pierre, pas à pas.
	var log: Variant = t._give_stub_game(server)
	var animals := server.animal_keeper
	var shape := server.world.shape
	var p := ServerPlayer.new(7, "Tom", "")
	server.players[7] = p
	p.arrived = true
	server.journal_keeper.player_joined(p)
	p.position = Vector3(anchor.x + 0.5, shape.surface_height(anchor.x, anchor.z), anchor.z + 0.5)
	animals._wake(herd)
	var deer: AnimalKeeper.Beast = animals.herds[herd["key"]].beasts[0]
	p.position = deer.pos + Vector3(1.0, 0.0, 0.0)
	animals.step(0.1, 1000)
	animals._feed(p, deer)
	keeper.player_sampled(p)
	t.check(not s.lit, "nourri loin d'elle : rien encore")
	var goal := Vector2(s.pos.x + 0.5, s.pos.z + 0.5)
	# Un mur de pierre en travers, à quelques pas du départ : le joueur passe,
	# le daguet doit en faire le tour.
	var ahead := (goal - center).normalized()
	var middle := Vector2(deer.pos.x, deer.pos.z) + ahead * 4.0
	var wall := {}
	for i in range(-8, 9):
		var c := Vector2i((middle + ahead.orthogonal() * (i * 0.5)).floor())
		for y in range(0, 3):
			wall[Vector3i(c.x, shape.surface_height(c.x, c.y) + y, c.y)] = true
	for b: Vector3i in wall:
		server.world.apply_block_change(b, Blocks.STONE)
	# À la pierre, puis, le daguet retenu par le terrain, des tours autour d'elle
	# comme un joueur en ferait pour le débloquer.
	var way: Array[Vector2] = [goal]
	for ring: float in [4.0, 9.0, 15.0]:
		for k in 9:
			way.append(goal + Vector2.from_angle(TAU * k / 8.0) * ring)
	way.append(goal)
	var at := Vector2(p.position.x, p.position.z)
	var now := 1000
	var stalled := 0
	for i in 3000:
		now += 100
		# Le joueur avance, et attend un peu le daguet s'il traîne.
		var gap := Vector2(deer.pos.x, deer.pos.z).distance_to(at)
		var near := gap < 8.0
		stalled = 0 if near else stalled + 1
		if not way.is_empty() and (near or (stalled > 40 and gap < 22.0)):
			at = at.move_toward(way[0], 0.25)
			p.position = Vector3(at.x, shape.surface_height(floori(at.x), floori(at.y)), at.y)
			if at.distance_to(way[0]) < 0.3:
				way.pop_front()
		animals.step(0.1, now)
		if i % 10 == 9:
			keeper.player_sampled(p)
		if s.lit:
			break
	t.check(s.lit and s.lit_by == "Tom", "le daguet a suivi jusqu'à la pierre, qui se rallume (joueur à %.0f, daguet à %.0f blocs)"
		% [at.distance_to(goal), Vector2(deer.pos.x, deer.pos.z).distance_to(goal)])
	server.players.erase(7)
	log.take()
	t._stop_server_only()


## Un mur droit entre la bête et son but, ouvert à un bout : le pas au plus près
## s'y arrêterait ; le chemin en fait le tour, sans couper de coin.
func _test_path() -> void:
	var wall := func(c: Vector2i) -> int:
		return AnimalGround.CLOSED if c.x == 5 and c.y > -12 and c.y < 9 else 10
	var found := AnimalPath.find(Vector2i.ZERO, 10, Vector2i(10, 0), wall, 900)
	var path: Array[Vector2i] = found["path"]
	t.check(found["reached"] and path.back() == Vector2i(10, 0), "arrivé derrière le mur")
	var at := Vector2i.ZERO
	var ok := true
	for c in path:
		var d := c - at
		ok = ok and maxi(absi(d.x), absi(d.y)) == 1 and wall.call(c) >= 0
		if d.x != 0 and d.y != 0:
			ok = ok and wall.call(at + Vector2i(d.x, 0)) >= 0 and wall.call(at + Vector2i(0, d.y)) >= 0
		at = c
	t.check(ok, "pas à pas, ni dans le mur ni par un coin")
	t.check(AnimalPath.find(Vector2i.ZERO, 10, Vector2i(10, 0), wall, 900)["path"] == path, "même demande, même chemin")
	var short := AnimalPath.find(Vector2i.ZERO, 10, Vector2i(10, 0), wall, 5)
	t.check(not short["reached"] and (short["path"] as Array).size() <= 5, "recherche bornée")
	var cliff := func(c: Vector2i) -> int: return 14 if c.x >= 3 else 10
	t.check(not AnimalPath.find(Vector2i.ZERO, 10, Vector2i(6, 0), cliff, 900)["reached"], "une falaise ne se monte pas")
	var pending := func(_c: Vector2i) -> int: return AnimalGround.PENDING
	t.check(AnimalPath.find(Vector2i.ZERO, 10, Vector2i(6, 0), pending, 900)["pending"], "colonne pas encore calculée : on attend")
