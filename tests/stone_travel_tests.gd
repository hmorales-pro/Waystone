extends RefCounted
## Tests du voyage entre pierres de chemin rallumées, une option du monde
## (docs/plan_jalon11.md §4.2 h) ; appelés par tests/run_tests.gd dont ils emploient les outils
## (`t`), avec ceux des passages (`s` : tests/travel_tests.gd, `v` : travel_view_tests.gd).
## "--only=voyage entre pierres".

const KEY := WS.RULE_WAYSTONE_TRAVEL

var t: Object
var s: Object
var v: Object


func _init(tests: Object) -> void:
	t = tests
	s = load("res://tests/travel_tests.gd").new(tests)
	v = load("res://tests/travel_view_tests.gd").new(tests)


func run() -> void:
	t._test("voyage entre pierres : la liste, son carnet seulement", _test_places)
	t._test("voyage entre pierres : chaque refus", _test_refusals)
	t._test("voyage entre pierres : au pied de toutes celles d'un monde", _test_feet)
	t._test("voyage entre pierres : la place au pied", _test_foot)
	t._test("voyage entre pierres : le regard, la pierre et le pays", _test_look_aside)
	t._test("voyage entre pierres : deux appuis", _test_twice)
	await t._test_async("voyage entre pierres : option éteinte, rien ne change", _test_off)
	await t._test_async("voyage entre pierres : en partie, aller et retour", _test_play)
	await t._test_async("voyage entre pierres : en partie, en cubes", _test_play.bind(false))
	await t._test_async("voyage entre pierres : une pierre à énigme, endormie puis rallumée", _test_riddle_stone)


## Les clés des pierres du monde, dans l'ordre.
static func _keys(server: GameServer) -> Array:
	var keys := server.waystone_keeper.state.stones.keys()
	keys.sort()
	return keys


## Rallume les pierres `keys`, d'une autre main ; une de chaque contrée embrase la Mère.
static func _light(server: GameServer, keys: Array) -> void:
	var giver := ServerPlayer.new(0, "Léa", "")
	for key: String in keys:
		server.waystone_keeper.relight(key, giver)


static func _light_mother(server: GameServer) -> void:
	for region: String in Waystones.land_biome_keys():
		for key: String in _keys(server):
			if (server.waystone_keeper.state.stones[key] as Waystones.Stone).biome == region:
				if not (server.waystone_keeper.state.stones[key] as Waystones.Stone).lit:
					_light(server, [key])
				break


func _test_places() -> void:
	var server: GameServer = s._open()[0]
	var ws := server.waystone_keeper.state
	var keys := _keys(server)
	var all := func(_key: String) -> bool: return true
	t.check(Passages.stone_places(null, keys[0], all).is_empty() and Passages.stone_places(ws, keys[0], all).is_empty(), "aucune ne brûle : nulle part")
	_light(server, [keys[0]])
	t.check(Passages.stone_places(ws, keys[0], all).is_empty(), "une seule : nulle part")
	_light(server, [keys[1], keys[2]])
	var known := func(key: String) -> bool: return key in [keys[0], keys[1], keys[3], WS.MOTHER_KEY]
	var places := Passages.stone_places(ws, keys[0], known)
	var stone: Waystones.Stone = ws.stones[keys[1]]
	t.check(places == [{"kind": Passages.KIND_STONE, "id": 0, "key": keys[1], "by": "", "at": stone.pos, "shut": Passages.Shut.NO, "name": Waystones.stone_name(stone)}],
		"rallumées et dans son carnet, elles seules : ni celle des autres, ni celle qui dort, ni la Mère endormie (%s)" % [places])
	t.check(Passages.stone_places(ws, keys[3], known).is_empty(), "d'une pierre qui dort : nulle part")
	t.check(Passages.stone_places(ws, "pack:stone.1", known).is_empty() and Passages.stone_cells(ws, "pack:stone.1").is_empty(), "une pierre inconnue : nulle part")
	t.check(Passages.stone_places(ws, keys[2], known).size() == 2, "partir d'une pierre qu'il découvre à l'instant : permis")
	_light_mother(server)
	var to_mother := func(from: String, k: Callable) -> bool: return Passages.stone_places(ws, from, k).any(func(p: Dictionary) -> bool: return p["key"] == WS.MOTHER_KEY and p["at"] == ws.mother.pos)
	t.check(ws.mother.lit and to_mother.call(keys[0], known) and not to_mother.call(keys[0], func(key: String) -> bool: return key != WS.MOTHER_KEY), "la Pierre-Mère embrasée suit la même règle")
	t.check(not Passages.stone_places(ws, WS.MOTHER_KEY, all).is_empty() and not to_mother.call(WS.MOTHER_KEY, all), "on en part aussi")
	ws.mother.placed = false
	t.check(not to_mother.call(keys[0], all) and Passages.stone_places(ws, WS.MOTHER_KEY, all).is_empty(), "sans bloc, elle n'est ni départ ni arrivée")
	ws.mother.placed = true
	s._shut(server)


func _test_refusals() -> void:
	var all: Array = s.b._sea()
	var server: GameServer = all[0]
	var raft: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var keeper := server.waystone_keeper
	var ws := keeper.state
	var keys := _keys(server)
	var from: String = keys[0]
	var to: String = keys[1]
	var at: Vector3i = (ws.stones[from] as Waystones.Stone).pos
	var tom: ServerPlayer = s._enter(server, 5, "Tom", Vector3(at) + Vector3(0.5, 40, 0.5))
	raft.driver_peer = 5
	log.take()
	t.check(server.handle_waystone_travel(5, from, to) == TravelKeeper.AT_HELM and log.take().is_empty(), "2 : à la barre, muet")
	raft.driver_peer = 0
	keeper.status = WaystoneKeeper.Status.DEFERRED
	var goal := [to]
	for line: Array in [
		["3", "Dans ce monde, on ne voyage pas de pierre en pierre.", func() -> void: server.rules().overrides[KEY] = true],
		["4", "Les pierres de chemin dorment pour cette partie.", func() -> void: keeper.status = WaystoneKeeper.Status.ACTIVE],
		["5", "Approche-toi de la pierre.", func() -> void: tom.position = Vector3(at) + Vector3(2.5, 0, 0.5)],
		["6", "Cette pierre dort encore.", func() -> void: _light(server, [from])],
		["7", "Rien ne te répondrait : cette pierre dort encore.", func() -> void: goal[0] = "waystone:stone.nulle_part"],
		["7, inconnue", "Rien ne te répondrait : cette pierre dort encore.", func() -> void: goal[0] = from],
		["7, la même", "Rien ne te répondrait : cette pierre dort encore.", func() -> void:
			goal[0] = to
			_light(server, [to])],
		["8", "Cette pierre n'est pas dans ton carnet : trouve-la d'abord.", func() -> void:
			tom.journal.note(Journal.PIERRES, to, {})
			_bury(server, to, Blocks.STONE)],
		["9", "Il n'y a pas de place au pied de cette pierre.", func() -> void: _bury(server, to, Blocks.AIR)],
	]:
		var stood := tom.position
		log.take()
		var refusal := server.handle_waystone_travel(5, from, goal[0])
		var said: Array[Dictionary] = log.take()
		t.check(refusal == line[1] and t.RpcLog.of(said, "receive_message") == [[5, line[1]]] and t.RpcLog.of(said, "receive_teleport").is_empty(), "%s : « %s » (%s)" % [line[0], line[1], refusal])
		t.check(tom.position == stood and tom.last_move_ms == -1 and not tom.waits_ashore, "%s : il ne bouge pas" % line[0])
		(line[2] as Callable).call()
	var goal_at: Vector3i = (ws.stones[to] as Waystones.Stone).pos
	log.take()
	t.check(server.handle_waystone_travel(5, from, to) == "" and _beside(tom.position, goal_at), "plus rien ne manque : il est au pied de l'autre (%s)" % (tom.position - Vector3(goal_at)))
	var told: Array[Dictionary] = log.take()
	t.check(t.RpcLog.of(told, "receive_teleport") == [[5, tom.position, 0, Vector3.ZERO]] and t.RpcLog.of(told, "receive_message").is_empty() and tom.waits_ashore, "par la seule porte, et rien d'autre à dire")
	t.check(not tom.journal.has(Journal.SAVOIR_FAIRE, Journal.PASS_STONE), "ce n'est pas le geste de la pierre de passage")
	# Dans un monde dont la règle des pierres est fausse, l'option ne réveille rien.
	server.rules().overrides[WS.RULE_WAYSTONES] = false
	t.check(server.handle_waystone_travel(5, to, from) == WaystoneKeeper.OFFER_ASLEEP, "pierres endormies : l'option ne vaut rien")
	t.check(server.handle_waystone_travel(404, from, to) == "joueur inconnu", "un inconnu")
	# Ce qui le retient passe avant tout le reste.
	var held: Object = s.Held.new()
	held.travel_keeper = TravelKeeper.new()
	held.travel_keeper.server = held
	t.check(held.travel_keeper.stone_refusal(ServerPlayer.new(5, "Tom", ""), from, to) == "Pas tout de suite.", "1 : retenu, comme pour H")
	held.travel_keeper.free()
	held.free()
	s.b._close(server)


## Remplit de `id` tout ce qui entoure la pierre `key`, dans son volume gardé et juste dessous.
func _bury(server: GameServer, key: String, id: int) -> void:
	var at: Variant = Passages.stone_place(server.waystone_keeper.state, key)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for y in range(0, 7):
				if x != 0 or z != 0:
					server.world.apply_block_change(at + Vector3i(x, y, z), id)


## Vrai si les pieds `feet` sont au pied de la pierre `at` : ni plus près que `close` colonnes,
## ni plus loin qu'un voyage ne pose.
static func _beside(feet: Vector3, at: Vector3i, close := WS.WAYSTONE_GUARD_HALF) -> bool:
	var ring := _ring(feet, at)
	return ring >= close and ring <= WS.PASSAGE_STAND_BACK


static func _ring(feet: Vector3, at: Vector3i) -> int:
	var off := (Vector3i(feet.floor()) - at).abs()
	return maxi(off.x, off.z)


func _test_feet() -> void:
	var server: GameServer = s._open()[0]
	var world := server.world
	var ws := server.waystone_keeper.state
	var none := PackedStringArray()
	var steep := 0
	var back := 0
	for key: String in _keys(server) + [WS.MOTHER_KEY]:
		var at: Vector3i = Passages.stone_place(ws, key)
		var c: Variant = server.travel_keeper.stone_foot(key)
		if c == null:
			none.append(key)
			continue
		t.check(Standing.holds(c, world.get_block) and _beside(Vector3(c), at, WS.MOTHER_GUARD_HALF if key == WS.MOTHER_KEY else WS.WAYSTONE_GUARD_HALF) and absi(c.y - at.y) <= 1,
			"%s : debout, à son pied (%s)" % [key, c - at])
		steep += int(server.travel_keeper._floor_gap(c) > WS.PASSAGE_FLOOR_GAP)
		back += int(_ring(Vector3(c), at) == WS.PASSAGE_STAND_BACK)
	t.check(none.is_empty(), "une place au pied de chacune (%s)" % [none])
	t.check(steep == 0, "sur un sol montré qui suit la grille (%d ailleurs)" % steep)
	t.check(back >= ws.stones.size() * 3 / 4, "presque toujours un peu en arrière : on voit la pierre (%d sur %d)" % [back, ws.stones.size() + 1])
	# Ce recul sort du volume où personne ne bâtit : jamais chez quelqu'un, ni dans un rocher.
	var key: String = _keys(server)[0]
	var at: Vector3i = Passages.stone_place(ws, key)
	var far: Vector3i = server.travel_keeper.stone_foot(key)
	t.check(not ws.guard_contains(far), "une pierre d'où l'on recule")
	ws._vein_columns = {}
	for x in range(-WS.PASSAGE_STAND_BACK, WS.PASSAGE_STAND_BACK + 1):
		for z in range(-WS.PASSAGE_STAND_BACK, WS.PASSAGE_STAND_BACK + 1):
			ws._vein_columns[Vector2i(at.x + x, at.z + z)] = true
	t.check(ws.guard_contains(server.travel_keeper.stone_foot(key)), "des rochers tout autour : contre elle")
	ws._vein_columns = {}
	var eve := ServerPlayer.new(8, "Ève", "")
	var step: int = BaseZone.rect(Vector3i.ZERO).size.x / 2 + 2
	for x in [-1, 0, 1]:
		for z in [-1, 0, 1]:
			if x != 0 or z != 0:
				server.bases.create(eve, at + Vector3i(x * step, 0, z * step))
	t.check(ws.guard_contains(server.travel_keeper.stone_foot(key)), "des bases tout autour : contre elle")
	server.bases.bases.clear()
	server._bases_unreadable = true
	t.check(ws.guard_contains(server.travel_keeper.stone_foot(key)), "des bases qu'on n'a pas su lire : contre elle")
	server._bases_unreadable = false
	t.check(server.travel_keeper.stone_foot(key) == far, "plus rien autour : comme avant")
	s._shut(server)


## Une pierre d'essai : tout est plein sous 0, elle est en (0, 0, 0).
func _test_foot() -> void:
	const BACK := WS.PASSAGE_STAND_BACK
	var ws := Waystones.new()
	var stone := Waystones.Stone.new()
	stone.key = "waystone:stone.0_0"
	ws.stones[stone.key] = stone
	var cells := {Vector3i.ZERO: Blocks.WAYSTONE_FOOT, Vector3i.UP: Blocks.WAYSTONE_LIT}
	var free := func(_c: Vector3i) -> bool: return true
	var level := func(_c: Vector3i) -> float: return 0.0
	var foot := func(is_free := free, gap := level, turn := 0) -> Variant: return Passages.stone_foot(ws, stone.key, s._blocks(cells), is_free, gap, turn)
	var fill := func(from: int, to: int, y0: int, y1: int, id: int) -> void: # de `from` à `to` colonnes de la pierre
		for x in range(-to, to + 1):
			for z in range(-to, to + 1):
				if maxi(absi(x), absi(z)) >= from:
					for y in range(y0, y1 + 1):
						cells[Vector3i(x, y, z)] = id
	t.check(foot.call() == Vector3i(0, 0, -BACK) and foot.call(free, level, 2) == Vector3i(0, 0, -BACK), "à plat : un peu en arrière, devant ses veines")
	t.check(foot.call(free, level, 1) == Vector3i(-BACK, 0, 0) and foot.call(free, level, 3) == Vector3i(-BACK, 0, 0), "tournée d'un quart de tour : devant elles encore")
	t.check(foot.call(func(c: Vector3i) -> bool: return c.x == BACK and c.z == BACK) == Vector3i(BACK, 0, BACK), "le reste pris par un radeau : le coin")
	t.check(foot.call(func(c: Vector3i) -> bool: return maxi(absi(c.x), absi(c.z)) < BACK) == Vector3i(0, 0, 1 - BACK), "pris si loin : plus près")
	t.check(foot.call(func(_c: Vector3i) -> bool: return false) == null, "tout pris : aucune")
	t.check(foot.call(free, func(c: Vector3i) -> float: return 0.0 if c.z == 1 else 0.9) == Vector3i(-BACK, 0, 1), "là où le sol montré suit la grille")
	t.check(foot.call(free, func(_c: Vector3i) -> float: return 0.9) == Vector3i(0, 0, -1), "nulle part : contre elle, la première quand même")
	cells[Vector3i(0, -1, -BACK)] = Blocks.LEAVES
	t.check(foot.call() == Vector3i(0, 0, BACK), "la cime d'un arbre à cet endroit : de l'autre côté, sur le sol")
	fill.call(2, BACK, -1, -1, Blocks.LEAVES)
	t.check(foot.call() == Vector3i(0, 0, -1), "des cimes tout autour : contre elle")
	fill.call(2, BACK, -1, -1, Blocks.STONE)
	# On va à pied d'où l'on arrive jusqu'à elle : une marche passe, deux non, un mur non plus.
	fill.call(2, BACK, 0, 0, Blocks.STONE)
	t.check(foot.call() == Vector3i(0, 1, -BACK), "une marche au-dessus d'elle")
	fill.call(2, BACK, 1, 1, Blocks.STONE)
	t.check(foot.call() == Vector3i(0, 0, -1), "dans un trou de deux blocs : au fond, contre elle")
	fill.call(2, BACK, 0, 1, Blocks.AIR)
	fill.call(2, 2, 0, 1, Blocks.PLANKS)
	t.check(foot.call() == Vector3i(0, 0, -1), "un mur autour d'elle : dedans")
	fill.call(2, 2, 0, 1, Blocks.AIR)
	fill.call(1, 1, 0, 0, Blocks.STONE)
	t.check(foot.call(func(c: Vector3i) -> bool: return maxi(absi(c.x), absi(c.z)) == 1) == Vector3i(0, 1, -1), "enfoncée d'un bloc : à la hauteur la plus proche")
	fill.call(1, 1, 1, 7, Blocks.STONE)
	t.check(foot.call() == null, "murée jusqu'en haut de sa zone : aucune, jamais dessus, jamais derrière")
	t.check(Passages.stone_foot(ws, WS.MOTHER_KEY, s._blocks(cells), free, level) == null, "pas de Pierre-Mère : aucune")


## De toutes les cases où l'on arrive autour d'une pierre, le regard reste sur sa colonne.
func _test_look_aside() -> void:
	for ring in range(1, WS.PASSAGE_STAND_BACK + 1):
		for x in range(-ring, ring + 1):
			for z in range(-ring, ring + 1):
				if maxi(absi(x), absi(z)) != ring:
					continue
				var eye := Vector3(x + 0.5, 1.6, z + 0.5)
				var aside := Player.STONE_LOOK_ASIDE * Player.half_width_of(Vector3i.ZERO, eye)
				var way := (Vector3(0.5, 1.6, 0.5) - eye).rotated(Vector3.UP, -aside).normalized()
				t.check(aside > 0.1 and AABB(Vector3(0, 0, 0), Vector3(1, 2, 1)).intersects_ray(eye, way) != null, "de (%d, %d) : encore visée, %.0f° à côté" % [x, z, rad_to_deg(aside)])


func _test_twice() -> void:
	var opened: Array = s._open()
	var server: GameServer = opened[0]
	var log: Object = opened[1]
	var path := server.get_path()
	t.set_multiplayer(log, path)
	log.sender = 5
	server.rules().overrides[KEY] = true
	var keys := _keys(server)
	_light(server, [keys[0], keys[1]])
	var stones := server.waystone_keeper.state.stones
	var start := Vector3((stones[keys[0]] as Waystones.Stone).pos) + Vector3(1.5, 0, 0.5)
	var tom: ServerPlayer = s._enter(server, 5, "Tom", start)
	for key: String in [keys[0], keys[1]]:
		tom.journal.note(Journal.PIERRES, key, {})
	tom.start_tracking(Time.get_ticks_msec())
	log.take()
	server.request_waystone_travel(keys[0], keys[1], start)
	var landed := tom.position
	t.check(_beside(landed, (stones[keys[1]] as Waystones.Stone).pos) and t.RpcLog.of(log.take(), "receive_teleport").size() == 1, "le premier appui part")
	server.request_waystone_travel(keys[0], keys[1], start)
	t.check(log.take().is_empty() and tom.position == landed, "le second, parti de l'ancienne place, se tait")
	server.handle_report_position(5, landed, 0.0, 0.0, 0, Vector3.ZERO)
	server.request_waystone_travel(keys[1], keys[0], landed)
	t.check(log.take().is_empty() and tom.position == landed, "dans la seconde : rien")
	server.travel_keeper.clock = func() -> int: return Time.get_ticks_msec() + 1000
	server.request_waystone_travel(keys[1], keys[0], landed)
	t.check(_beside(tom.position, (stones[keys[0]] as Waystones.Stone).pos) and t.RpcLog.of(log.take(), "receive_teleport").size() == 1, "puis on revient aussitôt")
	log.sender = 77
	server.request_waystone_travel(keys[0], keys[1], start)
	t.check(log.take().is_empty(), "un inconnu : rien")
	t.set_multiplayer(null, path)
	s._shut(server)


# --- En partie ---------------------------------------------------------------------------

## Deux pierres rallumées, trouvées par le joueur, et la Mère ; leurs clés.
func _two_lit(server: GameServer) -> Array:
	var me := server.get_player(WS.SERVER_PEER_ID)
	var keys := _keys(server)
	var start := server.spawn_point
	keys.sort_custom(func(a: String, z: String) -> bool:
		return Waystones.horizontal_distance(start, (server.waystone_keeper.state.stones[a] as Waystones.Stone).pos) < Waystones.horizontal_distance(start, (server.waystone_keeper.state.stones[z] as Waystones.Stone).pos))
	_light(server, [keys[0], keys[1]])
	_light_mother(server)
	for key: String in [keys[0], keys[1], WS.MOTHER_KEY]:
		server.journal_keeper.note(me, Journal.PIERRES, key, {})
	return [keys[0], keys[1]]


func _go_to_foot(key: String) -> void:
	var server: GameServer = t._game.server
	var c: Vector3i = server.travel_keeper.stone_foot(key)
	await t._settle_at(t._game.local_player, Vector3(c) + Vector3(0.5, 0.1, 0.5))


func _face(key: String) -> void:
	var at: Vector3i = Passages.stone_place(t._game.server.waystone_keeper.state, key)
	t._look_toward(t._game.local_player, Vector3(at) + Player.STONE_LOOK)
	await t._frames(3)


func _test_off() -> void:
	if not await v._play():
		return
	var game: Node = t._game
	var hud: Hud = game.hud
	var player: Player = game.local_player
	t.check(not game.world_rules.waystone_travel(), "éteinte sans qu'on l'ait demandée")
	var keys := _two_lit(game.server)
	hud.close_everything()
	for line: Array in [[keys[0], "relire la pierre"], [WS.MOTHER_KEY, "écouter la Pierre-Mère"]]:
		await _go_to_foot(line[0])
		await _face(line[0])
		t.check(player.targeted_stone() == line[0] and hud.hint() == [Hud._gesture(["interact"], line[1])], "l'aide, au mot près : « %s »" % hud.hint_text())
		var cards := []
		var heard := func(title: String, _text: String) -> void: cards.append(title)
		player.text_card_requested.connect(heard)
		t.root.push_input(v._press_of("interact"))
		player.text_card_requested.disconnect(heard)
		t.check(cards.size() == 1 and not hud.travel_panel.visible, "E la relit, comme avant (%s)" % [cards])
		hud.close_everything()
		await t._frames(2)
	hud.open_places(keys[0])
	t.check(not hud.travel_panel.visible, "aucune liste ne s'ouvre")
	v._leave()


func _test_play(relief := true) -> void:
	VisualSettings.relief()
	var keep := VisualSettings._relief
	VisualSettings._relief = relief and keep
	await _play_there_and_back()
	VisualSettings._relief = keep


func _play_there_and_back() -> void:
	if not await v._play():
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var hud: Hud = game.hud
	var player: Player = game.local_player
	var me := server.get_player(WS.SERVER_PEER_ID)
	server.rules().overrides[KEY] = true
	game.world_rules.overrides[KEY] = true
	var keys := _two_lit(server)
	await t._frames(3)
	hud.close_everything()
	await _go_to_foot(keys[0])
	game._settled = true
	game.veils = true
	for leg: Array in [[keys[0], keys[1]], [keys[1], WS.MOTHER_KEY], [WS.MOTHER_KEY, keys[0]]]:
		var from: String = leg[0]
		var to: String = leg[1]
		var mother := from == WS.MOTHER_KEY
		await _face(from)
		t.check(player.targeted_stone() == from and hud.hint() == [Hud._gesture(["interact"], "écouter la Pierre-Mère, ou voyager" if mother else "relire la pierre, ou voyager")], "l'aide : « %s »" % hud.hint_text())
		t.root.push_input(v._press_of("interact"))
		await t._frames(2)
		var panel := hud.travel_panel
		var words := "Écouter la Pierre-Mère" if mother else "Relire la pierre"
		t.check(panel.visible and panel.read_button() != null and panel.read_button().text == words and panel.read_button().has_focus(), "E : la liste, « %s » en tête et sous le clavier" % words)
		t.check(panel.get_texts().slice(0, 2) == PackedStringArray([TravelPanel.TITLE, words]) and panel.get_row(0, from) == null, "sans la pierre où l'on est (%s)" % [panel.get_texts()])
		# Relire, d'abord.
		panel.read_button().pressed.emit()
		await t._frames(2)
		t.check(not panel.visible and hud.text_card().size() == 2, "relire : la liste s'en va, la carte de texte vient")
		hud.close_everything()
		await t._frames(2)
		player.interact()
		await t._frames(2)
		var row := panel.get_row(0, to) as Button
		if row == null:
			t.check(false, "%s n'est pas dans la liste (%s)" % [to, panel.get_texts()])
			break
		player.read_stone(from) # relue à l'instant : la carte ne le suit pas
		row.pressed.emit()
		t.check(hud.text_card().is_empty(), "ce qu'il relisait reste là-bas")
		var at: Vector3i = Passages.stone_place(server.waystone_keeper.state, to)
		var close := WS.MOTHER_GUARD_HALF if to == WS.MOTHER_KEY else WS.WAYSTONE_GUARD_HALF
		t.check(not panel.visible and player.waiting_for_terrain and player.landing == at and _beside(player.global_position, at, close), "choisie : il est parti pour %s" % to)
		game._update_arrival(0.0)
		await t._frames(1)
		t.check(hud.veil.up and not hud._cards.visible, "sous le voile, aucune carte de texte")
		t.check(hud.veil.up and hud.loading.text.begins_with("Vers « ") and hud.loading.text.contains("Pierre"), "le voile dit où il va : « %s »" % hud.loading.text)
		var start := Time.get_ticks_msec()
		while (player.waiting_for_terrain or me.waits_ashore or hud.veil.up) and Time.get_ticks_msec() - start < 30000:
			await t.physics_frame
		await t._relief_settled()
		await t._frames(int(WS.MOVE_REST * Engine.physics_ticks_per_second) + 10)
		t.check(player.is_on_floor() and _beside(player.global_position, at, close) and player._has_room(player.global_position), "debout au pied de l'autre (%s)" % (player.global_position - Vector3(at)))
		t.check(player.targeted_stone() == to and me.position.distance_to(player.global_position) < 0.5, "elle est sous ses yeux, et le serveur l'y voit")
	# Une pierre rallumée par un autre, qu'il trouve ensuite : la liste la montre aussitôt.
	var other: String = _keys(server).filter(func(k: String) -> bool: return not game.waystones.stones[k].lit and not game.journal.has(Journal.PIERRES, k))[0]
	_light(server, [other])
	var leads := func() -> bool: return game.passages.stone_places(keys[0]).any(func(p: Dictionary) -> bool: return p["key"] == other)
	t.check(game.waystones.stones[other].lit and not leads.call(), "rallumée par un autre, pas dans son carnet : absente")
	game.receive_journal_entry(Journal.PIERRES, other, {})
	t.check(leads.call(), "trouvée : elle y est")
	# Poussé trop loin : la liste se ferme.
	hud.open_places(keys[0])
	t.check(hud.travel_panel.visible, "ouverte")
	t._teleport(player, player.global_position + Vector3(20, 0, 0))
	await t._frames(2)
	t.check(not hud.travel_panel.visible, "loin d'elle : fermée")
	v._leave()


## Une pierre à énigme et le voyage : endormie, E lit sa gravure et rien d'autre ; rallumée
## par son énigme, on en part et l'on y arrive comme de toute pierre.
func _test_riddle_stone() -> void:
	if not await v._play():
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var hud: Hud = game.hud
	var player: Player = game.local_player
	var me := server.get_player(WS.SERVER_PEER_ID)
	server.rules().overrides[KEY] = true
	game.world_rules.overrides[KEY] = true
	var keys := _two_lit(server)
	var ws := server.waystone_keeper.state
	# Une pierre qui dort, d'où un chemin de mousse peut aller à l'eau.
	var key := ""
	for k in _keys(server):
		var one: Waystones.Stone = ws.stones[k]
		if key.is_empty() and not one.lit and StoneRiddles.has_way(server.waystone_keeper._can_hold_moss, server.waystone_keeper._is_water, Vector2i(one.pos.x, one.pos.z)):
			key = k
	t.check(not key.is_empty(), "une pierre près de l'eau")
	if key.is_empty():
		v._leave()
		return
	var stone: Waystones.Stone = ws.stones[key]
	stone.riddle = StoneRiddles.MOSS_PATH
	server.waystone_keeper.broadcast(key, "moved")
	server.journal_keeper.note(me, Journal.PIERRES, key, {})
	await t._frames(3)
	hud.close_everything()
	await _go_to_foot(key)
	game._settled = true
	await _face(key)
	t.check(player.targeted_stone() == key and hud.hint() == [Hud._gesture(["interact"], "lire la gravure")], "endormie : « %s »" % hud.hint_text())
	player.interact()
	await t._frames(2)
	t.check(not hud.travel_panel.visible and hud.text_card().size() == 2 and hud.text_card()[1].contains(StoneRiddles.GRAVURES[StoneRiddles.MOSS_PATH]), "E : sa gravure, pas la liste (%s)" % [hud.text_card()])
	t.check(server.handle_waystone_travel(me.peer_id, key, keys[0]) == TravelKeeper.STONE_ASLEEP, "on n'en part pas")
	t.check(not game.passages.stone_places(keys[0]).any(func(p: Dictionary) -> bool: return p["key"] == key), "ni n'y va")
	# La nuit, de la mousse à son pied et de l'eau contre elle : l'énigme, en vrai.
	server.world_time = floorf(server.world_time) + 0.95
	var foot: Vector3i = server.travel_keeper.stone_foot(key)
	var way := (stone.pos - foot).sign() * WS.RIDDLE_FOOT_REACH
	var side := Vector3i(stone.pos.x + way.x, foot.y, stone.pos.z + way.z) # derrière elle
	server.world.apply_block_change(side, Blocks.GLOWMOSS)
	server.world.apply_block_change(side + Vector3i.DOWN, Blocks.WATER)
	var only_it := Journal.new()
	only_it.note(Journal.PIERRES, key, {})
	t.check(Hud.stone_piste(only_it, game.waystones, null).is_empty(), "la piste ne lui invente pas d'offrande")
	player.avatar.play_gesture(WS.GESTURE_DIG)
	server.waystone_keeper.player_sampled(me)
	t.check(player.avatar.current_gesture() == WS.GESTURE_DIG, "il ne pose rien : pas de geste d'offrande")
	await t._frames(3)
	t.check(stone.lit and game.waystones.stones[key].lit, "l'énigme la rallume")
	hud.close_everything()
	await _face(key)
	t.check(hud.hint() == [Hud._gesture(["interact"], "relire la pierre, ou voyager")], "aussitôt : « %s »" % hud.hint_text())
	player.interact()
	await t._frames(2)
	t.check(hud.travel_panel.visible and hud.travel_panel.get_row(0, keys[0]) != null and hud.travel_panel.read_button() != null, "E : « Où aller ? », « Relire la pierre » en tête")
	hud.close_everything()
	t.check(game.passages.stone_places(keys[0]).any(func(p: Dictionary) -> bool: return p["key"] == key), "elle est un lieu où aller")
	me.last_move_ms = -1
	t.check(server.handle_waystone_travel(me.peer_id, key, keys[0]) == "", "on en part")
	await t._frames(3)
	me.last_move_ms = -1
	me.position = Vector3(ws.stones[keys[0]].pos) + Vector3(1.5, 0, 0.5)
	t.check(server.handle_waystone_travel(me.peer_id, keys[0], key) == "" and _beside(me.position, stone.pos), "on y revient")
	v._leave()
