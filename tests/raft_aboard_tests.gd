extends RefCounted
## Tests de ce que l'écran dit et montre à bord d'un radeau (jalon 11), d'après une
## seconde partie et une seconde relecture, appelés par tests/run_tests.gd dont ils
## emploient les outils (`t`), avec la mer et les gestes d'essai de leurs frères
## (`v`, `b`, `h`). Mêmes options : --only=radeau.

const P := Blocks.PLANKS

var t: Object
var h: Object
var b: Object
var v: Object


func _init(tests: Object) -> void:
	t = tests
	h = load("res://tests/raft_home_tests.gd").new(tests)
	b = h.b
	v = b.v


func run() -> void:
	t._test("radeau à bord : les conseils du début suivent l'endroit", _test_pistes_place)
	t._test("radeau à bord : une planche seule n'est pas une caisse, un trou du toit se voit", _test_plank_and_hole)
	t._test("radeau à bord : couché, vu du côté dégagé", _test_clear_side)
	t._test("radeau à bord : au bord d'un lac, pas d'une mare", _test_room_near)
	await t._test_async("radeau à bord : immobile, il ne fait glisser personne", _test_still_raft)
	await t._test_async("radeau à bord en partie : ce qu'on propose, la barre, le regard, la carte, le large", _test_aboard_play)


# --- Règles d'affichage --------------------------------------------------------------------

func _test_pistes_place() -> void:
	var day := 0.4
	var j := Journal.new()
	var key := func(place: String, phase := day) -> String:
		return str(Journal.next_piste(j, phase, CarnetContent.pistes(), place).get("key", "")).trim_prefix("waystone:piste.")
	t.check(key.call(Journal.PLACE_SHORE) == key.call("") and key.call("") == "break", "les mains vides : d'abord prendre un bloc, même au bord de l'eau")
	j.note(Journal.MATIERES, "waystone:sand")
	t.check(key.call(Journal.PLACE_SHORE) == "raft" and key.call("") == "wood", "au bord d'une eau à radeau : on parle du radeau, ailleurs non")
	for known: Array in [[Journal.MATIERES, "waystone:log"], [Journal.SAVOIR_FAIRE, "waystone:planks"], [Journal.SAVOIR_FAIRE, "waystone:workbench"]]:
		j.note(known[0], known[1])
	t.check(key.call("") == "totem" and key.call(Journal.PLACE_ABOARD) == "helm", "à bord : la barre, jamais le totem qui se pose à terre (%s, %s)" % [key.call(""), key.call(Journal.PLACE_ABOARD)])
	j.note(Journal.SAVOIR_FAIRE, Journal.SUMMON_RAFT)
	j.note(Journal.SAVOIR_FAIRE, Journal.TAKE_HELM)
	t.check(key.call(Journal.PLACE_ABOARD) == "extend_raft", "puis bâtir")
	j.note(Journal.SAVOIR_FAIRE, Journal.EXTEND_RAFT)
	t.check(key.call(Journal.PLACE_ABOARD) == "drift" and key.call("") != "drift" and key.call(Journal.PLACE_SHORE) != "drift", "puis se laisser porter, à bord seulement (%s)" % key.call(""))
	t.check(Journal.place_piste(j, CarnetContent.pistes(), Journal.PLACE_ABOARD)["key"] == "waystone:piste.drift" and Journal.place_piste(j, CarnetContent.pistes(), "").is_empty(), "les conseils du début finis, elle s'y dit encore")
	j.note(Journal.SAVOIR_FAIRE, Journal.DRIFT)
	t.check(Journal.place_piste(j, CarnetContent.pistes(), Journal.PLACE_ABOARD).is_empty(), "une fois faite, plus jamais")
	t.check(key.call(Journal.PLACE_ABOARD) != "totem" and key.call("") == "totem", "puis la suite, sauf le totem, qui attend la terre (%s)" % key.call(Journal.PLACE_ABOARD))
	t.check(key.call(Journal.PLACE_ABOARD, WS.PISTE_EVENING_PHASE + 0.01) == "evening", "le soir passe devant partout")
	# Sans planche dans le carnet, on ne parle pas encore de bâtir à bord.
	var bare := Journal.new()
	for known: Array in [[Journal.MATIERES, "waystone:sand"], [Journal.SAVOIR_FAIRE, Journal.SUMMON_RAFT], [Journal.SAVOIR_FAIRE, Journal.TAKE_HELM]]:
		bare.note(known[0], known[1])
	t.check(Journal.next_piste(bare, day, CarnetContent.pistes(), Journal.PLACE_ABOARD)["key"] == "waystone:piste.drift", "à bord, la barre déjà tenue : le courant")
	bare.note(Journal.SAVOIR_FAIRE, Journal.DRIFT)
	t.check(Journal.next_piste(bare, day, CarnetContent.pistes(), Journal.PLACE_ABOARD)["key"] == "waystone:piste.wood", "à bord sans jamais avoir eu de planche : le bois d'abord")
	var places := CarnetContent.pistes().map(func(p: Dictionary) -> String: return p.get("at", "")).filter(func(at: String) -> bool: return at != "")
	t.check(places.size() == 4 and places.all(func(at: String) -> bool: return at in [Journal.PLACE_ABOARD, Journal.PLACE_SHORE]), "les endroits écrits dans les données sont connus (%s)" % [places])


func _test_plank_and_hole() -> void:
	t._with_relief(true, func() -> void:
		var frames := func(work: OuvrageMesh, from: float) -> int:
			var n := 0
			for i in work.p0.size():
				n += int(work.k0[i] & 0xFF == OuvrageMesh.Genre.POUTRE and work.p0[i].y > from)
			return n
		var cells := RaftShape.original().cells.duplicate()
		cells[Vector3i(0, 1, 0)] = P
		t.check(frames.call(h._drawn(cells), 1.01) == 0, "une planche posée sur le pont : pas de cadre")
		cells[Vector3i(0, 2, 0)] = P
		t.check(frames.call(h._drawn(cells), 1.01) > 0, "une seconde dessus : un mur, avec ses poteaux")
		# Une cabane au toit troué d'une case : par le trou, on voit le pont ; le bord du
		# toit, lui, déborde toujours.
		var hut := RaftShape.original().cells.duplicate()
		for x in range(-1, 4):
			for z in 4:
				hut[Vector3i(x, 0, z)] = P
				if x in [-1, 3] or z in [0, 3]:
					hut[Vector3i(x, 1, z)] = P
					hut[Vector3i(x, 2, z)] = P
				hut[Vector3i(x, 3, z)] = P
		for hole: Array in [[Vector3i(1, 3, 1)], [Vector3i(1, 3, 1), Vector3i(1, 3, 2)], [Vector3i(0, 3, 2), Vector3i(1, 3, 2)]]:
			var open := hut.duplicate()
			for c: Vector3i in hole:
				open.erase(c)
			var seen: PackedVector3Array = h._seen_from_above(h._drawn(open))
			var hidden := 0
			for c: Vector3i in hole:
				for x: float in [0.1, 0.5, 0.9]:
					for z: float in [0.1, 0.5, 0.9]:
						hidden += int(h._top_at(seen, Vector2(c.x + x, c.z + z)) > 1.5)
			t.check(hidden == 0, "un trou de %d case(s) dans le toit : on voit dedans (%d points cachés)" % [hole.size(), hidden])
			var eaves := [h._top_at(seen, Vector2(-1.2, 1.5)), h._top_at(seen, Vector2(4.2, 1.5)), h._top_at(seen, Vector2(1.5, -0.2))]
			t.check(eaves.min() > 2.5, "le toit déborde toujours dehors (%s)" % [eaves]))


func _test_clear_side() -> void:
	var bed := Vector3i(1, 1, 1)
	var cells := {bed: Blocks.BUNK}
	var is_full := func(c: Vector3i) -> bool: return cells.has(c)
	t.check(Player.clear_side(is_full, bed) == Vector3i.RIGHT, "rien autour : d'un flanc")
	cells[bed + Vector3i.RIGHT] = Blocks.WORKBENCH
	t.check(Player.clear_side(is_full, bed) == Vector3i.RIGHT, "un établi contre le lit, plus bas que les yeux, n'y gêne pas")
	cells[bed + Vector3i(1, 1, 0)] = P
	t.check(Player.clear_side(is_full, bed) == Vector3i.LEFT, "un mur à droite : de l'autre flanc")
	cells[bed + Vector3i(-1, 1, 0)] = P
	t.check(Player.clear_side(is_full, bed) == Vector3i.BACK, "entre deux murs : des pieds, là où il y a la place")


func _test_room_near() -> void:
	var sea: RaftWaters = v.Sea.new()
	var at := Vector3(1000.5, WS.SEA_LEVEL, 1000.5)
	var land := func(water: Callable) -> void:
		for x in range(980, 1022):
			for z in range(980, 1022):
				sea.rocks[Vector2i(x, z)] = RaftWaters.OPEN if water.call(x, z) else 0
		sea._known.clear()
	land.call(func(x: int, _z: int) -> bool: return x >= 1003)
	t.check(sea.has_room_near(RaftShape.original(), at, WS.RAFT_SHORE_REACH), "un lac à deux pas")
	land.call(func(x: int, z: int) -> bool: return x >= 1003 and x < 1006 and absi(z - 1000) < 2)
	t.check(not sea.has_room_near(RaftShape.original(), at, WS.RAFT_SHORE_REACH), "une mare : non")
	land.call(func(x: int, _z: int) -> bool: return x >= 1012)
	t.check(not sea.has_room_near(RaftShape.original(), at, WS.RAFT_SHORE_REACH) and sea.has_room_near(RaftShape.original(), at, WS.RAFT_SHORE_LEAVE), "plus loin : pas encore, et le conseil déjà donné reste jusque-là")


## Loin de l'origine du monde, l'arrondi des grands nombres donnait à qui se tient sur un
## radeau immobile une vitesse, toujours la même : un demi-bloc par minute, jusqu'à l'eau.
func _test_still_raft() -> void:
	var raft := Raft.new()
	raft.setup(1, "Essai")
	t.root.add_child(raft)
	var worst := 0.0
	for i in 20:
		var pos := Vector3(985.406 + i * 47.3, Raft.float_height(), 1982.77 - i * 41.1)
		raft.set_state([1, pos, -3.0 + i * 0.31, 0, i + 1, Raft.Pace.REST])
		await t._frames(5)
		var at := raft.global_transform * Vector3(1.2, 1.0, -1.7)
		worst = maxf(worst, maxf(raft.velocity_at(at).length(), raft.carry_lag_at(at).length()))
	t.check(worst * 3600.0 < 0.5, "vingt radeaux immobiles : %.2f bloc par heure au plus" % (worst * 3600.0))
	raft.queue_free()


# --- En partie -----------------------------------------------------------------------------

func _test_aboard_play() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	if player == null:
		t.check(false, "partie d'essai")
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var sp := server.get_player(WS.SERVER_PEER_ID)
	var hud: Hud = game.hud
	var hand := player.interaction
	var center: Variant = v.open_sea(server.vehicles, 90.0)
	player.flying = true
	t._teleport(player, center + Vector3(0, 1, 0))
	server.handle_summon_raft(WS.SERVER_PEER_ID, center, 0.0)
	var raft: Raft = game.rafts.values()[0]
	var r := server.vehicles.get_raft(raft.raft_id)
	player.flying = false
	t._teleport(player, raft.global_transform * Vector3(0.0, 1.05, 0.0))
	await t._frames(20)
	hud.lessons.reset()
	hud.learning_shown = true
	sp.inventory.add(P, 60)
	server._send_inventory(sp)
	hand.assign_to_selected(P)
	server._set_raft_block(r, Vector3i(0, 1, 0), P)
	await t._frames(2)

	# Un ami debout là où l'on vise : ni l'aide, ni la craie ne promettent une planche.
	await b._look(player, raft, Vector3(1.0, 1.0, -1.5))
	t.check(hand.raft_place == Vector3i(2, 1, 0) and hand.can_place_at_target(), "une place libre à bord (%s)" % [hand.raft_place])
	var beside: Vector3 = raft.global_transform * Vector3(1.0, 1.0, -1.5)
	game.receive_player_joined({"id": 88, "nickname": "Plume", "state": [88, beside, 0.0, 0.0]})
	(game.remote_players[88] as Node3D).global_position = beside
	t.check(not hand.can_place_at_target() and server.handle_raft_place(WS.SERVER_PEER_ID, raft.raft_id, Vector3i(9, 1, 0), P) != "", "quelqu'un s'y tient : rien n'est promis")
	hand._update_target()
	t.check(hand._marker._shown[3] == null, "ni peint (%s)" % [hand._marker._shown])
	game.receive_player_left(88)
	hand._update_target()
	t.check(hand.can_place_at_target() and hand._marker._shown[3] != null, "il s'en va : la place est de nouveau peinte")

	# Amarré chez un autre, on ne prend ni ne pose rien : l'écran le sait avant le clic.
	await b._look(player, raft, Vector3(-1.0, 1.9, -1.5))
	t.check(hand.raft_cell == Vector3i(0, 1, 0) and hand.can_take_target() and hand.can_place_at_target(), "sa planche, au large : elle se prend (%s)" % [hand.raft_cell])
	var cell := Raft.world_cell(raft.next_transform, Vector3i(0, 1, 0))
	game.receive_base({"id": 9001, "owner_name": "Zoé", "name": "Chez Zoé", "totem": Vector3i(cell.x, WS.SEA_LEVEL, cell.z), "guests": []})
	hand._zones_until = 0
	t.check(not hand.can_take_target() and not hand.can_place_at_target(), "dans la base de Zoé : ni prise, ni pose promises")
	hand._update_target()
	t.check(hand._marker._shown[2] == false and hand._marker._shown[3] == null, "le repère passe en pointillé, rien n'est peint (%s)" % [hand._marker._shown])
	t.check(hud.aim_gestures().is_empty(), "et l'aide se tait (%s)" % [hud.aim_gestures()])
	game.receive_base_removed(9001)
	hand._zones_until = 0
	t.check(hand.can_take_target(), "elle retire son totem : comme avant")

	# Le radeau avance vers une rive pendant qu'on garde la visée : la place au ras de
	# l'eau se refuse tout de suite, sans nouvel appui.
	await b._look(player, raft, Vector3(-2.0, 1.0, 0.5))
	t.check(hand.raft_place == Vector3i(-1, 0, 2) and hand._raft_place_refusal() == "", "à flot : le pont se prolonge (%s)" % [hand.raft_place])
	var dry: RaftWaters = v.Sea.new()
	dry.world = game.world
	var held := raft.next_transform
	var ahead := Transform3D(held.basis, held.origin + Vector3(-6.0, 0, 0))
	var side := ahead * Vector3(-2.0, 0.0, 0.5)
	for x in range(-2, 3):
		for z in range(-2, 3):
			dry.rocks[Vector2i(floori(side.x) + x, floori(side.z) + z)] = 0
	hand._waters = dry
	t.check(hand._raft_place_refusal() == "", "même mer sous lui : même réponse")
	raft.next_transform = ahead
	t.check(hand._raft_place_refusal() == RaftWaters.NEEDS_WATER, "six blocs plus loin, la rive : refusé dans l'instant (« %s »)" % hand._raft_place_refusal())
	raft.next_transform = held
	hand._waters = null

	# La barre à portée ne prend plus la place des gestes ; à travers une cloison, elle ne
	# s'offre pas ; par-dessus un muret, si.
	server._set_raft_block(r, Vector3i(0, 1, 0), Blocks.AIR)
	t._teleport(player, raft.global_transform * Vector3(0.0, 1.05, -0.6))
	await t._frames(10)
	var seat := raft.shape.seat
	await b._look(player, raft, Vector3(seat.x, 1.0, seat.z - 0.6))
	var texts := hud.hint().map(func(g: Dictionary) -> String: return g["text"])
	t.check(player.nearest_raft() == raft and hand.can_place_at_target() and texts.size() == 2 and texts[-1] == Hud.HELM_TAKE and hud.hint()[0]["keys"] == ["place_block"],
		"une planche en main, près de la barre : poser, puis la barre (%s)" % [texts])
	await b._look(player, raft, seat + Vector3(0, 0.8, 0))
	t.check(player.nearest_raft() == raft, "on la regarde : elle s'offre")
	server._set_raft_block(r, Vector3i(1, 1, 2), P)
	await t._frames(2)
	t.check(player.nearest_raft() == raft, "un muret devant : encore")
	server._set_raft_block(r, Vector3i(1, 2, 2), P)
	await t._frames(2)
	t.check(player.nearest_raft() == null, "une cloison : non")
	for y in [2, 1]:
		server._set_raft_block(r, Vector3i(1, y, 2), Blocks.AIR)
	await t._frames(2)
	var stood := player.global_position
	player.flying = true
	t._teleport(player, raft.global_transform * (seat - Vector3(0, 2.5, 0)))
	await t._frames(2)
	t.check(player.nearest_raft() == raft, "sous le pont, dans l'eau : elle l'en sort")
	# À l'eau, E remonte à bord de partout, même là où aucun bord ne se prend (il vole, ici :
	# il n'en cherche pas) : de tout autour, derrière une rambarde ou une cabane, et de la
	# proue d'un grand pont.
	var bare := r.structure
	for grown: Array in [["une rambarde tout autour", RaftShape.original().cells.duplicate()], ["la maison", v.house()]]:
		var cells: Dictionary = grown[1]
		var deck := RaftShape.of(cells).deck
		if cells.size() == 12:
			for c: Vector3i in RaftShape.original().cells:
				if c.x in [0, WS.RAFT_WIDTH - 1] or c.z in [0, WS.RAFT_LENGTH - 1]:
					cells[c + Vector3i.UP] = P
		server.vehicles.set_structure(r, BlockStructure.from_blocks(cells))
		raft.set_structure(BlockStructure.from_blocks(cells), r.revision)
		await t._frames(3)
		var missed: Array[Vector2] = []
		var around := deck.grow(WS.PLAYER_RADIUS + 0.05)
		for i in 12:
			var way := Vector2.from_angle(TAU * (i + 0.5) / 12)
			var p := around.get_center() + way * minf(around.size.x * 0.5 / absf(way.x), around.size.y * 0.5 / absf(way.y))
			for y: float in [63.1, 63.7]: # au plus bas et au plus haut de la nage, à la surface
				t._teleport(player, raft.global_transform * Vector3(p.x, y - Raft.float_height(), p.y))
				player._no_ledge_for = WS.HOIST_TELL_AFTER # il y nage depuis un moment
				await t.physics_frame
				if player.nearest_raft() != raft or not hud.hint_text().contains(Hud.HELM_TAKE):
					missed.append(p)
		t.check(missed.is_empty(), "à la nage contre %s : de tout autour, E hisse à bord (sauf %s)" % [grown[0], missed])
	var deck := r.shape.deck
	t._teleport(player, raft.global_transform * Vector3(0.0, -0.3, deck.position.y - 2.0))
	await t._frames(2)
	t.check(player.nearest_raft() == null and server.vehicles.start_driving(sp, r.id) == "trop loin du radeau", "deux blocs devant la proue : non, ni pour l'écran, ni pour le serveur")
	player.flying = false
	t._teleport(player, raft.global_transform * Vector3(0.0, -0.3, deck.position.y - 0.4))
	await t._frames(2)
	player.interact()
	await t._frames(20)
	t.check(player.driving_raft == raft and sp.position.distance_to(raft.seat_global_position()) < 0.5 and sp.raft_id == r.id,
		"tombé à la proue, E : le voilà à la barre, %.0f blocs plus loin" % (r.shape.seat.z - deck.position.y))
	player.interact()
	await t._frames(3)
	server.vehicles.set_structure(r, bare)
	raft.set_structure(BlockStructure.from_blocks(bare.get_blocks()), r.revision)
	t._teleport(player, stood)
	await t._frames(5)

	# La barre prise en regardant la poupe : le regard vient à la proue, tout seul, une fois.
	await b._look(player, raft, seat + Vector3(0, 0.8, 0))
	var turned := func() -> float: return absf(angle_difference(player.rotation.y, raft.global_rotation.y))
	t.check(turned.call() > 2.0, "il regarde la poupe")
	player.interact()
	for i in 200:
		if turned.call() > 0.05:
			await t._frames(1)
	t.check(player.driving_raft == raft and turned.call() <= 0.05, "à la barre, il regarde devant (%.2f)" % turned.call())
	await t._frames(60)
	player.rotation.y += 1.0
	var chosen := player.rotation.y
	await t._frames(20)
	t.check(is_equal_approx(player.rotation.y, chosen), "ensuite il regarde où il veut")
	player.interact()
	await t._frames(3)
	await b._look(player, raft, seat + Vector3(0, 0.8, 0.6))
	player.interact()
	await t._frames(2)
	player.rotation.y += 0.4
	chosen = player.rotation.y
	await t._frames(20)
	t.check(player.driving_raft == raft and is_equal_approx(player.rotation.y, chosen), "s'il tourne la tête pendant ce temps, on la lui laisse")
	# De même sous tous les caps : le demi-tour passe par l'angle où Godot change de signe.
	var astray := []
	for i in 8:
		var cap := wrapf(0.3 + TAU / 8 * i, -PI, PI)
		r.yaw = cap
		r.placement += 1
		for k in 30:
			if absf(angle_difference(raft.global_rotation.y, cap)) > 0.001:
				await t._frames(1)
		player.rotation.y = cap + 3.0 * (1 if i % 2 == 0 else -1)
		player._was_at_helm = false # il vient de la prendre
		for k in 200:
			if turned.call() > 0.05:
				await t._frames(1)
		if turned.call() > 0.05:
			astray.append([snappedf(cap, 0.01), snappedf(turned.call(), 0.01)])
	t.check(astray.is_empty(), "sous huit caps, il finit toujours face à la proue (sauf cap, écart : %s)" % [astray])
	r.yaw = 0.0
	r.placement += 1
	await t._frames(10)
	player.interact()
	await t._frames(3)

	# Carte ouverte : le conseil du coin ne passe pas dessous, coupé en deux.
	t.check(hud.top_left.visible, "le conseil, en haut à gauche")
	hud.set_map_visible(true)
	await t._frames(2)
	t.check(not hud.top_left.visible, "sous la carte : caché")
	hud.set_map_visible(false)
	hud.open_bag()
	await t._frames(3)
	var over := hud.bag_panel.paper_rect().intersects(Rect2(hud.top_left.global_position, hud.top_left.get_combined_minimum_size()))
	t.check(hud.top_left.visible != over, "le sac ouvert : il ne reste que si le papier le laisse lire (%s)" % over)
	hud.bag_panel.close_bag()

	t.check(hud._piste_place() == Journal.PLACE_ABOARD, "à bord, les conseils du début le savent")

	# L'eau d'un lac ou d'une côte n'est pas l'océan ; au large, si. Sous l'eau, la teinte.
	var near: Variant = null
	var deep: Variant = null
	var shape: WorldShape = game.world.shape
	for x in range(100, WS.WORLD_SIZE - 100, 7):
		var c := shape.column(x, 1000)
		if c.y == Biomes.OCEAN and near == null and c.x > WS.SEA_LEVEL - WS.OPEN_SEA_DEPTH and c.x < WS.SEA_LEVEL - 2:
			near = Vector3(x + 0.5, WS.SEA_LEVEL, 1000.5)
		elif c.y == Biomes.OCEAN and c.x <= WS.SEA_LEVEL - WS.OPEN_SEA_DEPTH:
			deep = Vector3(x + 0.5, WS.SEA_LEVEL, 1000.5)
	var back := player.global_position
	var told := func(at: Vector3) -> int:
		player.global_position = at
		hud._biome_announced = -1
		hud._biome_seen = -1
		hud.clear_notifications()
		for i in ceili(WS.BIOME_ANNOUNCE_DELAY / WS.BIOME_CHECK_INTERVAL) + 2:
			hud._biome_check_timer = 0.0
			hud._update_biome(0.0)
		return t._count_notifications(Biomes.get_display_name(Biomes.OCEAN))
	t.check(near != null and deep != null and told.call(near) == 0 and told.call(deep) == 1, "« Océan » : au large, pas le long d'une côte ni sur un lac (%s, %s)" % [near, deep])
	player.global_position = back
	t.check(UnderwaterTint.is_under(game.world, near - Vector3(0, 1.5, 0)) and not UnderwaterTint.is_under(game.world, near + Vector3(0, 0.5, 0))
		and not UnderwaterTint.is_under(game.world, Vector3(WS.WORLD_SIZE / 2.0, 30.0, WS.WORLD_SIZE / 2.0)), "la teinte de l'eau : sous la surface, ni au-dessus, ni dans une galerie")
	# Elle suit la caméra qui filme, pas la tête : en photo ou de dos, l'une nage sans l'autre.
	var tint: UnderwaterTint = game.get_children().filter(func(n: Node) -> bool: return n is UnderwaterTint)[0]
	var filming := Camera3D.new()
	game.add_child(filming)
	filming.make_current()
	var shown := []
	for at: Vector3 in [near - Vector3(0, 1.5, 0), near + Vector3(0, 0.5, 0)]:
		filming.global_position = at
		tint._process(0.0)
		shown.append(tint.visible)
	t.check(shown == [true, false], "caméra sous l'eau, puis au-dessus, la tête à l'air : teinte, puis rien (%s)" % [shown])
	filming.queue_free()
	player.camera.make_current()
	# Un long conseil et un message de deux lignes : l'un sous l'autre, jamais mêlés.
	var window: Vector2i = t.root.size
	t.root.size = Vector2i(1280, 720)
	hud._piste_finishing = true # elle reste telle qu'on l'écrit
	hud._piste_line.text = "Dans chaque contrée dort une pierre de chemin. La carte (M) montre où un filon affleure : remonte-le jusqu'à elle."
	hud.notify(Player.HELM_ELSEWHERE)
	await t._frames(3)
	var said := Rect2(hud._piste_line.global_position, hud._piste_line.get_combined_minimum_size())
	t.check(said.size.x > 500.0 and not hud._notifications.get_global_rect().intersects(said), "un long conseil : les messages viennent dessous (%s, %s)" % [said, hud._notifications.get_global_rect()])
	hud._piste_line.text = "Court."
	await t._frames(3)
	t.check(hud._notifications.offset_top == WS.HUD_MARGIN, "court : ils restent en haut (%s)" % hud._notifications.get_global_rect())
	hud._piste_finishing = false
	t.root.size = window
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()
