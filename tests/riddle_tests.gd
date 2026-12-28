extends RefCounted
## Tests des énigmes des pierres de chemin (core/stone_riddles.gd,
## WaystoneKeeper), appelés par tests/run_tests.gd dont ils emploient les outils
## (`t`). --only=énigme.

const NIGHT := 3.9
const DAY := 3.5

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("énigme : le chemin de lueur", _test_rule)
	t._test("énigme : la pierre du marais, de la gravure au rallumage", _test_server)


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
		if Waystones.has_riddle(keeper.state.stones[key]):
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
	server.world_time = DAY
	t.check(keeper.offer_refusal(p, s.key) == StoneRiddles.WORDS[0], "elle ne demande rien : sa gravure")
	t.check(keeper.offer_refusal(p, s.key) == StoneRiddles.NOT_NIGHT, "le jour, elle attend la nuit")
	server.world_time = NIGHT
	t.check(keeper.offer_refusal(p, s.key) == StoneRiddles.WORDS[1] and keeper.offer_refusal(p, s.key) == StoneRiddles.WORDS[2]
		and keeper.offer_refusal(p, s.key) == StoneRiddles.WORDS[2], "la nuit, des indices de plus en plus clairs")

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
