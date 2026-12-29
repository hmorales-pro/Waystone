extends RefCounted
## Tests du radeau devenu maison, d'après une vraie partie et une relecture (jalon 11,
## étape a5), appelés par tests/run_tests.gd dont ils emploient les outils (`t`), avec
## la mer et les radeaux d'essai de ses frères (`v`, `b`). Mêmes options : --only=radeau.

const P := Blocks.PLANKS

var t: Object
var b: Object
var v: Object


func _init(tests: Object) -> void:
	t = tests
	b = load("res://tests/raft_build_tests.gd").new(tests)
	v = b.v


func run() -> void:
	t._test("radeau maison : la barre garde toujours une place", _test_seat_never_walled)
	t._test("radeau maison : appelé, il ne se pose sur personne", _test_summon_spares_swimmers)
	t._test("radeau maison : pris dans une rive, il ne peut que s'en dégager", _test_raft_frees_itself)
	t._test("radeau maison : à bord aussi, une cadence", _test_raft_turns)
	t._test("radeau maison : descendre d'un toit, vu du serveur", _test_off_the_roof)
	t._test("radeau maison : sa couchette, pas une autre", _test_own_bunk)
	t._test("radeau maison : après une version plus ancienne du jeu", _test_older_version_between)
	t._test("radeau maison : une base de réapparition illisible n'empêche pas d'entrer", _test_unread_home_base)
	t._test("radeau maison : le pont se prolonge avec des planches", _test_deck_only)
	t._test("radeau maison : où trouver de quoi tisser une voile", _test_where_fleece)
	t._test("radeau maison : son chez-soi à bord, sur la carte", _test_map_home)
	t._test("radeau maison : la barre voit par-dessus la cabane", _test_helm_view)
	t._test("radeau maison : à la barre dans l'embrasure de sa porte, on se voit", _test_helm_in_doorway)
	t._test("radeau maison : un pont sans jour, écume case par case", _test_deck_drawing)
	t._test("radeau maison : toit commencé, toit chargé", _test_roof_drawing)
	t._test("radeau maison : la couchette ne tourne pas, et ressemble à un lit", _test_bunk_drawing)
	await t._test_async("radeau maison en partie : agrandir, la barre, dormir, descendre du toit", _test_home_play)


# --- Règles ------------------------------------------------------------------------------

func _test_seat_never_walled() -> void:
	var all: Array = b._sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	b._sailor(server, 5, "Tom", Vector3(-0.9, 1, 1.0))
	t.check(server.handle_raft_place(5, 1, Vector3i(1, 0, 4), P) == "" and r.shape.seat_cell == Vector3i(1, 0, 4), "le pont s'allonge, la barre recule")
	for z in [3, 2, 1, 0]:
		server.handle_raft_place(5, 1, Vector3i(1, 1, z), P)
	var refusal := server.handle_raft_break(5, 1, Vector3i(1, 0, 4))
	t.check(refusal == "c'est la dernière place pour la barre" and r.shape.seat_cell == Vector3i(1, 0, 4) and not r.shape.cells.has(Vector3i(1, 1, 4)),
		"tout l'axe est bâti : la planche de la barre reste (%s)" % refusal)
	server.handle_raft_break(5, 1, Vector3i(1, 1, 3))
	t.check(server.handle_raft_break(5, 1, Vector3i(1, 0, 4)) == "" and r.shape.seat_cell == Vector3i(1, 0, 3), "une place libérée devant : elle se reprend")
	# Au hasard, dans l'axe : quelqu'un peut toujours barrer.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var shape := RaftShape.original()
	var walled := 0
	var refused := 0
	for i in 4000:
		var cell := Vector3i(rng.randi_range(0, 2), rng.randi_range(0, 2), rng.randi_range(0, 7))
		var why := ""
		var cells := shape.cells.duplicate()
		if cells.has(cell):
			why = shape.break_refusal(cell)
			cells.erase(cell)
		else:
			why = shape.place_refusal(cell)
			cells[cell] = P
		refused += int(why == "c'est la dernière place pour la barre")
		if why == "":
			shape = RaftShape.of(cells)
			walled += int(RaftShape._free_seat_in(shape.cells) == null)
	t.check(walled == 0 and refused > 0, "4 000 gestes au hasard : jamais sans barre (%d refus pour elle)" % refused)
	b._close(server)


func _test_summon_spares_swimmers() -> void:
	var all: Array = b._sea(v.house())
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var tom: ServerPlayer = b._sailor(server, 5, "Tom")
	var zoe: ServerPlayer = b._sailor(server, 6, "Zoé")
	var hit := func() -> bool:
		var to_raft := Raft.transform_at(r.position, r.yaw).affine_inverse()
		return [tom, zoe].any(func(p: ServerPlayer) -> bool: return r.shape.hits_body(to_raft * p.position, WS.PLAYER_RADIUS))
	for i in 24:
		# À la nage, un peu partout, l'eau visée tout près, sous soi, ou sur l'autre.
		tom.set_raft_position(0, Vector3.ZERO)
		zoe.set_raft_position(0, Vector3.ZERO)
		tom.position = Vector3(1500 + i * 3, WS.SEA_LEVEL - 1.2, 1500)
		zoe.position = tom.position + Vector3.FORWARD.rotated(Vector3.UP, i) * (2.0 + i % 5)
		var point: Vector3 = [tom.position, zoe.position, tom.position + Vector3(0, 0, -2)][i % 3]
		var why := server.handle_summon_raft(5, point, i * 0.7)
		t.check(why == "" and not hit.call() and r.position.distance_to(tom.position) < 24.0, "appel %d à la nage : à côté des nageurs (%s, à %.1f)" % [i, why, r.position.distance_to(tom.position)])
	# Debout sur la grève, visée au loin : ramené à portée, jamais « trop loin ».
	tom.position = Vector3(1500, WS.SEA_LEVEL + 1.0, 1500)
	zoe.position += Vector3(200, 0, 0)
	t.check(server.handle_summon_raft(5, Vector3(1500, 0, 1400), 0.0) == "" and r.position.distance_to(tom.position) <= WS.RAFT_SUMMON_REACH + 0.5, "visé à cent blocs : au bout de sa portée")
	tom.position.y = WS.SEA_LEVEL + 30.0
	t.check(server.handle_summon_raft(5, Vector3(1500, 0, 1490), 0.0) == VehicleManager.SUMMON_TOO_FAR % roundi(WS.RAFT_SUMMON_REACH), "du haut d'une falaise : on dit de s'approcher, et de combien")
	b._close(server)


func _test_raft_frees_itself() -> void:
	var vm: VehicleManager = v._at_sea()
	var sea: RaftWaters = vm.waters
	for x in range(970, 996):
		for z in range(970, 1071):
			sea.rocks[Vector2i(x, z)] = 0
	# La maison déborde de deux blocs sur la rive, son pont d'origine flotte.
	var away := -PI / 2.0 # l'avant vers +x, le large
	var r: VehicleManager.RaftData = v._raft(vm, 1, v.house(), v.OFFING, away)
	var stuck := sea.blocked_points(r.shape, r.position, r.yaw)
	t.check(stuck > 0 and sea.fits(RaftShape.original(), r.position, r.yaw, false), "à cheval sur la rive (%d points à sec)" % stuck)
	v._sail(vm, r, -1.0, 0.0, 3.0)
	t.check(sea.blocked_points(r.shape, r.position, r.yaw) <= stuck and r.position.x > v.OFFING.x - 0.6, "à reculons : il n'y entre pas plus (%.2f)" % r.position.x)
	v._sail(vm, r, 1.0, 0.0, 4.0)
	t.check(r.position.x > v.OFFING.x + 6.0 and sea.fits(r.shape, r.position, r.yaw, false), "en avant : il s'en dégage (%.1f)" % r.position.x)
	var free_at := r.position.x
	v._sail(vm, r, -1.0, 0.0, 12.0)
	t.check(sea.fits(r.shape, r.position, r.yaw, false) and r.position.x < free_at, "dégagé, il n'y rentre plus")
	# Un radeau qui n'a jamais été pris s'arrête à la rive, comme avant.
	var s: VehicleManager.RaftData = v._raft(vm, 2, v.house(), v.OFFING + Vector3(30, 0, 40), PI / 2.0)
	v._sail(vm, s, 1.0, 0.0, 20.0)
	t.check(sea.fits(s.shape, s.position, s.yaw, false), "ailleurs, la rive arrête toujours")
	vm.rafts.clear()


func _test_raft_turns() -> void:
	var p := ServerPlayer.new(5, "Tom", "")
	var taken := func(at: int, asked: int) -> int:
		var n := 0
		for i in asked:
			n += int(p.takes_raft_turn(at))
		return n
	t.check(taken.call(1000, 500) == int(WS.RAFT_ACTIONS_BURST) and taken.call(2000, 500) == int(WS.RAFT_ACTIONS_RATE), "cinq cents demandes d'un coup : %d, puis %d par seconde" % [WS.RAFT_ACTIONS_BURST, WS.RAFT_ACTIONS_RATE])
	var hand := 0
	for i in 200:
		hand += int(p.takes_raft_turn(60000 + int(i * WS.BLOCK_ACTION_REPEAT * 1000.0)))
	t.check(hand == 200, "le bouton gardé, une main n'attend jamais")
	# Par les demandes du réseau.
	var all: Array = b._sea()
	var server: GameServer = all[0]
	var log: Object = all[2]
	b._sailor(server, 5, "Tom")
	t.set_multiplayer(log, server.get_path())
	log.sender = 5
	log.take()
	var where: Vector3 = server.get_player(5).position
	var from := Time.get_ticks_msec()
	for i in 60:
		server.request_raft_place(1, Vector3i(0, 1, 0), P, where)
		server.request_raft_break(1, Vector3i(0, 1, 0), where)
	var changed: int = t.RpcLog.of(log.take(), "receive_raft_block").size()
	var more := (Time.get_ticks_msec() - from) / 1000.0 * WS.RAFT_ACTIONS_RATE + 1.0
	t.check(changed >= WS.RAFT_ACTIONS_BURST and changed <= WS.RAFT_ACTIONS_BURST + more, "cent vingt gestes à la chaîne : %d faits" % changed)
	for i in 100:
		server.request_vehicle_structure(1)
	t.check(log.take().is_empty(), "cent fois « redonne-moi ce radeau » : rien tout de suite")
	server._send_wanted_structures()
	server._send_wanted_structures()
	t.check(t.RpcLog.of(log.take(), "receive_vehicle_placed").size() == 1, "puis une seule fois")
	t.set_multiplayer(null, server.get_path())
	b._close(server)


func _test_off_the_roof() -> void:
	var all: Array = b._sea(v.house())
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var falling := Vector3(4.0, 3.4, -1.0) # à côté du toit, 2,4 blocs au-dessus du pont
	var tom: ServerPlayer = b._sailor(server, 5, "Tom", Vector3(0, 6, -1))
	tom.position = Raft.transform_at(r.position, r.yaw) * falling
	t.check(server.raft_position_valid(tom, 1, falling), "parti du toit : il est encore du voyage")
	t.check(not server.raft_position_valid(tom, 1, falling + Vector3(6, 0, 0)), "pas au-dessus de l'eau")
	tom.set_raft_position(0, Vector3.ZERO)
	t.check(not server.raft_position_valid(tom, 1, falling), "venu d'ailleurs, en l'air : pas encore")
	b._close(server)


func _test_own_bunk() -> void:
	var cells: Dictionary = v.house()
	var first := Vector3i(0, 1, -2)
	var mine := Vector3i(-3, 1, -3)
	cells[first] = Blocks.BUNK
	cells[mine] = Blocks.BUNK
	var all: Array = b._sea(cells)
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var tom: ServerPlayer = b._sailor(server, 5, "Tom", Vector3(-4, 1, -4))
	var from := func(p: ServerPlayer, bed: Vector3i) -> float: return p.raft_local.distance_to(Vector3(bed) + RaftShape.OFFSET + Vector3(0.5, 0, 0.5))
	t.check(server.handle_home_aboard(5, 1, mine) == "", "la seconde couchette choisie")
	log.take()
	server.handle_go_home(5)
	t.check(from.call(tom, mine) < 2.0 and from.call(tom, first) > 2.0, "H : au pied de la sienne (%s)" % tom.raft_local)
	# Quitter, revenir : toujours elle.
	server._remove_player(5)
	var back := server.new_player(8, "", "Tom", {})
	server.players[8] = back
	t.check(back.home_aboard == r.owner_key and back.home_bed == mine and server.world_info_for(back, [])["home_bed"] == mine, "retrouvée au retour, et dite à son jeu")
	# Reprise : l'autre vaut mieux que rien.
	server._set_raft_block(r, mine, Blocks.AIR)
	server.handle_go_home(8)
	t.check(back.raft_id == 1 and from.call(back, first) < 2.5, "la sienne n'est plus là : l'autre (%s)" % back.raft_local)
	b._close(server)


func _test_older_version_between() -> void:
	var all: Array = b._sea({Vector3i(0, 1, 0): Blocks.BUNK}.merged(RaftShape.original().cells))
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var tom: ServerPlayer = b._sailor(server, 5, "Tom", Vector3(0.5, 1, 1.0))
	tom.set_raft_position(1, Vector3(0.5, 1, 1.0), r.owner_key)
	server._set_home(tom, 4, r.owner_key, Vector3i(0, 1, 0))
	var written: Dictionary = SaveData.as_read(JSON.parse_string(JSON.stringify(tom.to_dict(), "", true, true)))
	var read := func(change: Dictionary) -> ServerPlayer:
		var p := ServerPlayer.new(9, "Tom", "")
		p.load_dict(written.merged(change, true))
		return p
	var same: ServerPlayer = read.call({})
	t.check(same.saved_aboard.get("owner") == r.owner_key and same.home_aboard == r.owner_key and same.home_bed == Vector3i(0, 1, 0), "rien n'a changé entre-temps : à bord, chez lui à bord")
	# Une version d'avant la vie à bord garde ces champs sans les lire, et le mène ailleurs.
	var moved: ServerPlayer = read.call({"position": [1300.0, 70.0, 900.0]})
	t.check(moved.saved_aboard.is_empty() and moved.position == Vector3(1300, 70, 900) and moved.home_aboard == r.owner_key, "il a marché depuis : là où on l'a laissé, pas de nouveau à bord")
	var settled: ServerPlayer = read.call({"home_base": 7})
	t.check(settled.home_aboard == "" and settled.home_base == 7, "il a choisi une autre base depuis : c'est elle, son chez-soi")
	# D'une version plus récente : gardé tel quel, tant qu'il n'en choisit pas un autre.
	var later := {"kind": "waystone:balloon", "owner": "tom", "bed": [1, 2, 3], "pack:x": 1}
	var ahead: ServerPlayer = read.call({"home_aboard": later})
	t.check(ahead.home_aboard == "" and ahead.to_dict()["home_aboard"] == later, "un chez-soi que ce jeu ne connaît pas est réécrit à l'identique")
	server.players[9] = ahead
	ahead.set_raft_position(1, Vector3(0.5, 1, 1.0))
	ahead.position = tom.position
	t.check(server.handle_home_aboard(9, 1, Vector3i(0, 1, 0)) == "" and ahead.to_dict()["home_aboard"]["kind"] == VehicleSave.KIND_RAFT, "jusqu'à ce qu'il en choisisse un ici")
	b._close(server)


func _test_unread_home_base() -> void:
	var all: Array = b._sea({Vector3i(0, 1, 0): Blocks.BUNK}.merged(RaftShape.original().cells))
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var tom: ServerPlayer = b._sailor(server, 5, "Tom", Vector3(0.5, 1, 1.0))
	var base := server.bases.create(tom, Vector3i(1300, 70, 900))
	tom.inventory.add(Blocks.LANTERN, 3)
	server._set_home(tom, base.id, r.owner_key, Vector3i(0, 1, 0))
	server._remove_player(5)
	var good := server.save.load_player(tom.key)
	t.check(good["home_base"] == base.id and good["journal"] is Dictionary, "sa sauvegarde")
	for odd: Variant in [{"x": 1, "pack:y": [2, "z"]}, [3, 4], [], "sept", "7", true]:
		server.save.store_player(tom.key, good.merged({"home_base": odd}, true))
		var back := server.new_player(8, "", "Tom", {})
		server.players[8] = back
		t.check(back.home_base == 0 and back.inventory.get_count(Blocks.LANTERN) == 3 and not back.journal_missing and not back.visited_unset, "il entre, avec tout ce qui suit dans le fichier (%s)" % [odd])
		t.check(back.home_aboard == r.owner_key and back.home_bed == Vector3i(0, 1, 0), "chez lui à bord, comme avant")
		server._set_home(back, 0, "")
		server._remove_player(8)
		t.check(SaveData.as_read(server.save.load_player(tom.key)["home_base"]) == odd, "et son champ est réécrit tel quel (%s)" % [odd])
	# Il en choisit une : la sienne remplace ce qu'on ne savait pas lire.
	var back := server.new_player(8, "", "Tom", {})
	server.players[8] = back
	server._set_home(back, base.id, "")
	t.check(back.to_dict()["home_base"] == base.id, "une base choisie ici s'écrit")
	server.players.erase(8)
	server.bases.remove(base.id)
	server.save.store_player(tom.key, good.merged({"home_base": null}, true))
	t.check(server.new_player(9, "", "Tom", {}).to_dict()["home_base"] == 0, "un champ vide compte comme absent")
	b._close(server)


func _test_deck_only() -> void:
	var s := RaftShape.original()
	var wrong := Blocks.PLACEABLE.filter(func(id: int) -> bool:
		return Blocks.goes_aboard(id) and (s.place_refusal(Vector3i(3, 0, 0), false, id) == RaftShape.DECK_ONLY) == Blocks.is_deck(id))
	t.check(wrong.is_empty() and Blocks.is_deck(P) and s.place_refusal(Vector3i(3, 0, 0), false, P) == "", "au ras de l'eau, des planches et rien d'autre (%s)" % [wrong])
	t.check(s.place_refusal(Vector3i(0, 1, 0), false, Blocks.LOG) == "", "un tronc se dresse sur le pont")
	# Un pont bâti autrement par une version d'avant reste tel quel, et se défait.
	var odd := s.cells.duplicate()
	odd[Vector3i(3, 0, 0)] = Blocks.LOG
	t.check(RaftShape.of(odd).break_refusal(Vector3i(3, 0, 0)) == "", "un tronc déjà là se reprend")
	# Le joueur et le serveur lisent la même eau.
	var sea: RaftWaters = v.Sea.new()
	var at: Vector3 = v.OFFING
	sea.put(Vector2i(floori(at.x + 2.0), floori(at.z - 1.5)), 0)
	t.check(sea.room_refusal(s, Vector3i(3, 0, 0), P, at, 0.0) == RaftWaters.NEEDS_WATER and sea.room_refusal(s, Vector3i(-1, 0, 0), P, at, 0.0) == "", "à sec d'un côté, à flot de l'autre")


func _test_where_fleece() -> void:
	t.check("montagne" in Animals.givers_text("waystone:fleece") and "chèvre" in Animals.givers_text("waystone:fleece"), "la toison : « %s »" % Animals.givers_text("waystone:fleece"))
	t.check("montagne" in BagPanel.info_text("waystone:fleece") and "montagne" in JournalPanel.material_found_text("waystone:fleece"), "dit au sac et au carnet (« %s », « %s »)" % [BagPanel.info_text("waystone:fleece"), JournalPanel.material_found_text("waystone:fleece")])
	t.check("montagne" in CarnetContent.field_of(Journal.MATIERES, "waystone:fleece", CarnetContent.FIELD_HINT), "et avant d'en avoir vu une")
	var line := BagPanel.ingredient_text("waystone:feather", 0, 4)
	t.check("sterne" in line and " ou " in line and "lagopède" in line and not "îlots," in line and "montagne" in BagPanel.ingredient_text("waystone:fleece", 0, 1), "sur la ligne d'une recette, plus court (« %s »)" % line)
	# Tout objet qu'une recette demande se trouve quelque part, et on dit où.
	var lost := []
	for recipe: Dictionary in Recipes.LIST:
		for part: Variant in recipe["in"]:
			if part is String and BagPanel.where_text(part) == "":
				lost.append(part)
	t.check(lost.is_empty(), "objets des recettes sans adresse : %s" % [lost])


func _test_map_home() -> void:
	var here := Vector2(300, 200)
	t.check(MapView.raft_radius(here, here) >= WS.MAP_RAFT_RADIUS * 1.5 and MapView.raft_radius(here, here + Vector2(80, 0)) == WS.MAP_RAFT_RADIUS, "sous la flèche du joueur, le radeau dépasse")
	var e := {"id": 3, "kind": MapView.LAYER_RAFT, "name": "Tom"}
	t.check(MapView.raft_label(e, 3) == MapView.HOME_OWN_TEXT and MapView.raft_label(e, 0) == "" and "Léa" in MapView.raft_label({"id": 3, "kind": MapView.LAYER_RAFT_OTHER, "name": "Léa"}, 3), "« %s »" % MapView.raft_label(e, 3))
	# Le nom à l'est de la carte, serré entre deux étoiles : jamais hors du papier.
	var frame := Rect2(100, 50, 600, 600)
	var words := Vector2(150, 20)
	var stars: Array[Vector3] = []
	for x in range(100, 701, 30):
		for y in range(50, 651, 30):
			stars.append(Vector3(x, y, 20.0))
	for at: Vector2 in [Vector2(690, 300), Vector2(690, 55), Vector2(690, 645)]:
		for obstacles: Array[Vector3] in [([] as Array[Vector3]), stars]:
			t.check(frame.encloses(MapView.faint_label_rect(at, words, obstacles, frame, WS.MAP_RAFT_RADIUS)), "au bord est (%s, %d étoiles) : écrit dans la carte" % [at, obstacles.size()])


func _test_helm_view() -> void:
	t.check(CameraRig.helm_rise(RaftShape.original()) == 0.0, "pont nu : la caméra d'avant")
	var rigged := RaftShape.original().cells.duplicate()
	rigged[Vector3i(1, 1, 0)] = Blocks.SAIL
	t.check(CameraRig.helm_rise(RaftShape.of(rigged)) == 0.0, "une voile : on regarde à côté du mât")
	var shape := RaftShape.of(v.house())
	var rise := CameraRig.helm_rise(shape)
	var over: float = WS.RAFT_DECK_HEIGHT + CameraRig.free_camera(0.0, true, -1.0, rise).origin.y - shape.house_top
	t.check(shape.house_top == 6.0 and over >= 1.0, "devant une maison de six blocs : %.1f au-dessus du faîte" % over)
	for deg in [-20.0, -10.0, 0.0]:
		var view := Vector2(1280, 720)
		var body := CameraRig.avatar_screen_rect(deg_to_rad(deg), true, view, WS.FP_VIEW_FOV, rise)
		t.check(Rect2(Vector2.ZERO, view).intersects(body) and body.position.y > 0.0, "regard à %d° : le Passeur reste à l'image (%s)" % [deg, body])


## Une cabane sur tout le pont : la place de la barre, qui ne se bâtit pas, en est la porte.
func _test_helm_in_doorway() -> void:
	var shape := RaftShape.original()
	var refused: Array[Vector3i] = []
	for y in [1, 2, 3]:
		for x in WS.RAFT_WIDTH:
			for z in WS.RAFT_LENGTH:
				if y < 3 and x == 1 and z in [1, 2]:
					continue # la pièce
				var cell := Vector3i(x, y, z)
				if shape.place_refusal(cell) != "":
					refused.append(cell)
					continue
				var cells := shape.cells.duplicate()
				cells[cell] = P
				shape = RaftShape.of(cells)
	t.check(refused == ([Vector3i(1, 1, 3), Vector3i(1, 2, 3)] as Array[Vector3i]) and shape.seat_cell == Vector3i(1, 0, 3), "murs et toit, sauf là où l'on barre (%s)" % [refused])
	t._with_relief(true, func() -> void:
		var bare := _drawn(shape.cells)
		var fitted := _drawn(shape.cells)
		var sills := VisualSettings.allure().huis_a_bord(shape.cells, fitted)
		t.check(fitted.p0.size() > bare.p0.size(), "la porte peinte est là")
		var body := shape.seat - RaftShape.OFFSET
		var eye := body + CameraRig.free_camera(WS.RAFT_HELM_PITCH, true).origin
		var painted := sills.get_faces() if sills != null else PackedVector3Array()
		var hidden := 0
		for up: float in [0.4, 0.8, 1.2, 1.6]:
			for i in range(0, painted.size(), 3):
				hidden += int(Geometry3D.segment_intersects_triangle(eye, body + Vector3.UP * up, painted[i], painted[i + 1], painted[i + 2]) != null)
		t.check(hidden == 0, "rien de peint entre la caméra et le barreur (%d endroits sur 4 cachés)" % hidden))


# --- Dessin ------------------------------------------------------------------------------

func _drawn(cells: Dictionary) -> OuvrageMesh:
	var work := OuvrageMesh.new()
	work.construire_a_bord(cells, VisualSettings.allure())
	return work


## Triangles de `work` tournés vers le haut : ce qu'on voit d'en haut, trois sommets chacun.
static func _seen_from_above(work: OuvrageMesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, work.p0.size(), 3):
		if work.n0[i].y > 0.2:
			out.append_array(work.p0.slice(i, i + 3))
	return out


## Hauteur du plus haut de ces triangles au-dessus de `p`, -INF s'il n'y en a pas.
static func _top_at(seen: PackedVector3Array, p: Vector2) -> float:
	var best := -INF
	for i in range(0, seen.size(), 3):
		var a := Vector2(seen[i].x, seen[i].z)
		var u := Vector2(seen[i + 1].x, seen[i + 1].z) - a
		var w := Vector2(seen[i + 2].x, seen[i + 2].z) - a
		var area := u.cross(w)
		if absf(area) < 0.000001:
			continue
		var k := (p - a).cross(w) / area
		var l := u.cross(p - a) / area
		if k >= -0.0001 and l >= -0.0001 and k + l <= 1.0001:
			best = maxf(best, seen[i].y + (seen[i + 1].y - seen[i].y) * k + (seen[i + 2].y - seen[i].y) * l)
	return best


func _test_deck_drawing() -> void:
	t._with_relief(true, func() -> void:
		var cells := RaftShape.original().cells.duplicate()
		for c: Vector3i in [Vector3i(3, 0, 0), Vector3i(3, 0, 1), Vector3i(-1, 0, 2), Vector3i(1, 0, 4), Vector3i(4, 0, 1)]:
			cells[c] = P
		var work := _drawn(cells)
		var seen := _seen_from_above(work)
		var holes := 0
		var asked := 0
		for c: Vector3i in cells:
			for x: float in [0.05, 0.5, 0.95]:
				for z: float in [0.001, 1.0 / 3.0, 0.5, 2.0 / 3.0, 0.999]: # les joints
					asked += 1
					holes += int(_top_at(seen, Vector2(c.x + x, c.z + z)) < 0.75)
		t.check(holes == 0, "un pont agrandi ne montre l'eau par aucun joint (%d points sur %d)" % [holes, asked])
		# L'écume et l'ombre suivent ses cases, pas sa boîte.
		var shape := RaftShape.of(cells)
		var wrong := 0
		for x in range(WS.RAFT_GRID_MIN.x, WS.RAFT_GRID_MAX.x + 1):
			for z in range(WS.RAFT_GRID_MIN.z, WS.RAFT_GRID_MAX.z + 1):
				var bit := (shape.deck_rows[z - WS.RAFT_GRID_MIN.z] >> (x - WS.RAFT_GRID_MIN.x)) & 1
				wrong += int((bit == 1) != cells.has(Vector3i(x, 0, z)))
		t.check(wrong == 0 and shape.deck_rows.size() == 12, "les rangs lus par l'eau sont ceux du pont (%d faux)" % wrong))


func _test_roof_drawing() -> void:
	t._with_relief(true, func() -> void:
		# Quatre murs, un toit à moitié posé, et une planche seule posée dessus.
		var cells := RaftShape.original().cells.duplicate()
		for x in 3:
			for z in 4:
				if x != 1 or z in [0, 3]:
					for y in [1, 2]:
						cells[Vector3i(x, y, z)] = P
		for x in 3:
			for z in 2:
				cells[Vector3i(x, 3, z)] = P
		var flat := _drawn(cells)
		var roof := func(work: OuvrageMesh, c: Vector3i) -> bool: return work._toits.get(c, false)
		t.check(range(3).all(func(x: int) -> bool: return roof.call(flat, Vector3i(x, 3, 0)) and roof.call(flat, Vector3i(x, 3, 1))), "un demi-toit est d'un seul tenant")
		t.check(range(3).all(func(x: int) -> bool: return not roof.call(flat, Vector3i(x, 2, 2)) and not roof.call(flat, Vector3i(x, 2, 3))), "et le haut des murs qu'il ne couvre pas reste un mur")
		var heights := func(work: OuvrageMesh) -> Vector2:
			var out := Vector2(INF, -INF)
			for i in work.p0.size():
				if work.k0[i] & 0xFF == OuvrageMesh.Genre.TOIT and work.n0[i].y > 0.3:
					out = Vector2(minf(out.x, work.p0[i].y), maxf(out.y, work.p0[i].y))
			return out
		# Pans de mousse qui montent ou descendent d'un bord à l'autre d'un triangle.
		var tilted := func(work: OuvrageMesh) -> int:
			var out := 0
			for i in range(0, work.p0.size(), 3):
				if work.k0[i] & 0xFF == OuvrageMesh.Genre.TOIT and work.n0[i].y > 0.3:
					var ys := [work.p0[i].y, work.p0[i + 1].y, work.p0[i + 2].y]
					out += int(ys.max() - ys.min() > 0.35)
			return out
		var plain: Vector2 = heights.call(flat)
		t.check(tilted.call(flat) == 0 and plain.y < 4.4, "plat, à une seule hauteur (%d pans de travers, %s)" % [tilted.call(flat), plain])
		var top := Vector3i(0, 4, 0)
		cells[top] = P
		cells[top + Vector3i.RIGHT] = P
		var loaded := _drawn(cells)
		var left := range(3).filter(func(x: int) -> bool: return roof.call(loaded, Vector3i(x, 3, 1)))
		t.check(left.size() == 3 and roof.call(loaded, Vector3i(2, 3, 0)) and not roof.call(loaded, top), "deux planches posées dessus ne défont pas le reste du toit, et n'en sont pas")
		t.check(tilted.call(loaded) == 0, "ni ne le dresse de travers (%d pans)" % tilted.call(loaded))
		# Un vrai toit à deux pans garde ses pentes.
		var gable := _drawn(v.house())
		var slopes: Vector2 = heights.call(gable)
		t.check(slopes.x < 4.0 and slopes.y > 5.3, "un toit à deux pans : toujours en pente (%s)" % slopes))


func _test_bunk_drawing() -> void:
	t._with_relief(true, func() -> void:
		var bed := Vector3i(0, 1, 1)
		# Ce que dessine la couchette de `bed`, seule, au milieu des blocs `cells`.
		var points := func(cells: Dictionary) -> PackedVector3Array:
			var work := OuvrageMesh.new()
			work._b = cells
			work._a_bord = true
			work._allure = VisualSettings.allure()
			work._couchette(bed)
			return work.p0
		var box := func(cells: Dictionary) -> AABB:
			var all: PackedVector3Array = points.call(cells)
			var out := AABB(all[0], Vector3.ZERO)
			for p in all:
				out = out.expand(p)
			return out
		# La tête, plus haute, du même côté quoi qu'on pose autour.
		var head := func(cells: Dictionary) -> float:
			var best := Vector3(0, -INF, 0)
			for p: Vector3 in points.call(cells):
				if p.y > best.y:
					best = p
			return best.z
		var alone := {bed: Blocks.BUNK, bed + Vector3i.DOWN: P, bed + Vector3i(0, -1, 1): P}
		var turned := []
		for d in RaftShape.SIDES:
			for id: int in [P, Blocks.GLASS, Blocks.LANTERN]:
				if absf(head.call(alone.merged({bed + d: id})) - head.call(alone)) > 0.3:
					turned.append([d, id])
		t.check(head.call(alone) < bed.z + 0.3 and turned.is_empty(), "la tête vers l'avant, toujours (%s)" % [turned])
		var one: AABB = box.call(alone)
		t.check(one.size.z > one.size.x * 1.3 and one.size.y < 1.05 and one.end.y < 2.05, "plus longue que large, et basse (%s)" % one)
		var walled: AABB = box.call(alone.merged({bed + Vector3i.FORWARD: P, bed + Vector3i.BACK: P}))
		t.check(walled.position.z >= bed.z - 0.001 and walled.end.z <= bed.z + 1.001, "entre deux cloisons, elle n'entre pas dedans (%s)" % walled)
		var two: AABB = box.call(alone.merged({bed + Vector3i.BACK: Blocks.BUNK}))
		var over := 1.0 + PasseurMesh.HIPS_HEIGHT + AvatarMotion.REST_ROOT.y - OuvrageMesh.LIT_MATELAS
		t.check(over > 0.12 and over < 0.24, "couché, il touche le matelas : le bassin à %.2f" % over)
		t.check(is_equal_approx(two.end.z, bed.z + 1.0) and absf(two.position.z - one.position.z) < 0.001, "deux bout à bout : un long lit, sans pied au milieu (%s)" % two))


# --- En partie ---------------------------------------------------------------------------

func _look(player: Player, raft: Raft, local: Vector3) -> void:
	await b._look(player, raft, local)


func _test_home_play() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	if player == null:
		t.check(false, "partie d'essai")
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var me := WS.SERVER_PEER_ID
	var sp := server.get_player(me)
	var hud: Hud = game.hud
	var hand := player.interaction
	var center: Variant = v.open_sea(server.vehicles, 90.0)
	# À la nage, B : il vient à côté, la touche ne dit jamais « trop loin ».
	player.flying = true
	t._teleport(player, center + Vector3(0, 6, 0))
	await t._frames(3)
	player.head.rotation.x = 0.3 # regard au ciel
	player.summon_raft()
	await t._frames(3)
	t.check(game.rafts.size() == 1, "B, le regard au loin : le radeau vient quand même")
	var raft: Raft = game.rafts.values()[0]
	var r := server.vehicles.get_raft(raft.raft_id)
	player.flying = false
	# Sur le pont, dos à la barre : elle ne s'offre pas.
	t._teleport(player, raft.global_transform * Vector3(-0.9, 1.05, -1.3))
	await t._frames(20)
	await _look(player, raft, Vector3(-0.9, 2.0, -8.0))
	t.check(player.raft_under() == raft and player.nearest_raft() == null and hud.hint_text() == "", "à l'avant, le dos à la barre : rien n'en est dit (« %s »)" % hud.hint_text())
	var told := []
	player.notice_requested.connect(func(text: String) -> void: told.append(text))
	player.interact()
	await t._frames(3)
	t.check(player.driving_raft == null and told == [Player.HELM_ELSEWHERE], "E ne la prend pas, et dit où elle est (%s)" % [told])
	await _look(player, raft, raft.shape.seat + Vector3(0, 0.8, 0))
	t.check(player.nearest_raft() == raft and hud.hint_text() != "", "tourné vers elle : « %s »" % hud.hint_text())
	player.veiled = true
	t.check(hud.hint_text() == "" and hud.aim_gestures().is_empty(), "sous le voile de l'arrivée : rien")
	player.veiled = false
	# Agrandir : avec un tronc en main, on dit de prendre des planches.
	hud.lessons.reset()
	sp.inventory.add(Blocks.LOG, 5)
	server._send_inventory(sp)
	hand.assign_to_selected(Blocks.LOG)
	await _look(player, raft, Vector3(-2.0, 1.0, -1.3))
	t.check(hand.held_block() == Blocks.LOG and hand.raft_place == Vector3i(-1, 0, 0) and hud.aim_gestures().size() == 1 and hud.aim_gestures()[0]["text"] == Hud.DECK_NEED, "un tronc en main, aucune planche (%s)" % [hud.aim_gestures()])
	var said: Array = []
	hand.refused.connect(func(text: String) -> void: said.append(text))
	hand.press_place()
	t.check(said == [BlockInteraction.RAFT_TEXT % RaftShape.DECK_ONLY] and raft.shape.is_default, "le tronc ne se pose pas à côté du pont (%s)" % [said])
	sp.inventory.add(P, 60)
	server._send_inventory(sp)
	await t._frames(3)
	var slot := hand.deck_slot()
	t.check(slot >= 0 and hud.aim_gestures() == ([{"keys": ["slot_%d" % (slot + 1)], "text": Hud.DECK_CHOOSE}] as Array[Dictionary]), "des planches dans la barre : leur touche (%s)" % [hud.aim_gestures()])
	hand.select_slot(slot)
	await t._frames(2)
	t.check(hud.aim_gestures()[0]["text"] == Hud.DECK_EXTEND and hand.can_place_at_target(), "en main : agrandir")
	# À sec sous la case : l'aide ne promet pas ce que le serveur refusera.
	var dry: RaftWaters = v.Sea.new()
	dry.world = game.world
	var beside := raft.global_transform * Vector3(-2.0, 0, -1.5)
	dry.put(Vector2i(floori(beside.x), floori(beside.z)), 0)
	hand._waters = dry
	t.check(not hand.can_place_at_target() and hud.aim_gestures().filter(func(g: Dictionary) -> bool: return g["keys"] == ["place_block"]).is_empty(), "pas assez d'eau dessous : on ne propose rien (%s)" % [hud.aim_gestures()])
	said.clear()
	hand.press_place()
	t.check(said == [BlockInteraction.RAFT_TEXT % RaftWaters.NEEDS_WATER], "un clic dit pourquoi (%s)" % [said])
	hand._waters = null
	# Un clic trop loin, tant qu'on n'a rien bâti à bord.
	hud.aim_help.clear_message()
	hud._on_aim_missed(true)
	t.check(hud.aim_help.message() == BlockInteraction.NO_DECK_TEXT, "viser trop loin a sa réponse (« %s »)" % hud.aim_help.message())
	hand.press_place()
	await t._frames(3)
	t.check(raft.shape.cells.has(Vector3i(-1, 0, 0)) and not hud.learns_deck(), "posé ; l'aide n'insiste plus")
	# La couchette : E, chez soi ; E encore, on s'y allonge.
	server._set_raft_block(r, Vector3i(0, 1, 1), Blocks.BUNK)
	server._set_raft_block(r, Vector3i(-1, 1, 1), P) # refusé par personne : posé par le serveur
	t._teleport(player, raft.global_transform * Vector3(0.0, 1.05, 0.6))
	await t._frames(20)
	await _look(player, raft, Vector3(-1.0, 1.6, -0.5))
	t.check(not player.aimed_bed().is_empty() and hud.hint() == [Hud._gesture(["interact"], Hud.BUNK_CHOOSE)], "« %s »" % hud.hint_text())
	player.interact()
	await t._frames(3)
	t.check(hud.hint() == [Hud._gesture(["interact"], Hud.BUNK_REST), Hud._gesture(["go_home"], Hud.BUNK_HOME)] and not player.is_resting(), "chez soi ; « %s »" % hud.hint_text())
	var stood := raft.global_transform.affine_inverse() * player.global_position
	var clock := server.world_time
	sp.last_emote_ms = -1
	told.clear()
	player.interact()
	await t._frames(2)
	t.check(player.is_resting() and told.is_empty() and hud.hint() == [Hud._gesture(["move_forward"], Hud.BUNK_RISE)], "E encore : allongé (%s)" % [told])
	for i in int((WS.REST_SETTLE + 0.5) * Engine.physics_ticks_per_second):
		await t.physics_frame
	var lies := raft.global_transform.affine_inverse() * player.global_position
	t.check(player.avatar.current_loop_emote() == WS.REST_EMOTE and sp.emote == WS.REST_EMOTE and lies.distance_to(Vector3(-1.0, 2.0, -0.5)) < 0.05, "couché dans son lit, chez lui comme pour les autres (%s, %s)" % [lies, sp.emote])
	t.check(NightRest.DAY_TEXT in hud.get_notification_texts(), "de jour, le serveur dit ce qu'est ce repos (%s)" % [hud.get_notification_texts()])
	t.check(not player.interaction.aims_block() and not player.interaction._marker.visible and not hud.crosshair.visible, "couché, il ne vise rien")
	var rig := player.camera_rig
	rig.toggle_view(false)
	await t._frames(3)
	t.check(rig.mode == CameraRig.Mode.FIRST and not player.arms.visible, "vu par ses yeux, couché : pas de bras levé devant lui")
	rig.toggle_view(false)
	await t._frames(3)
	t.check(hud._hint.visible and is_equal_approx(hud._hint.size.x, hud._hint.get_combined_minimum_size().x),
		"l'aide n'a que la largeur de son texte, même après une plus longue (%s)" % hud._hint.size)
	t.check(sp.raft_id == raft.raft_id and server.world_time - clock < 0.01, "à bord pour le serveur ; de jour, l'heure ne passe pas plus vite")
	r.yaw += 0.8
	await t._frames(30)
	t.check((raft.global_transform.affine_inverse() * player.global_position).distance_to(Vector3(-1.0, 2.0, -0.5)) < 0.1, "le radeau tourne : lui avec")
	player.interact()
	await t._frames(20)
	t.check(not player.is_resting() and player.avatar.current_loop_emote() == "" and (raft.global_transform.affine_inverse() * player.global_position).distance_to(stood) < 0.6
		and is_equal_approx(player.head.position.y, WS.PLAYER_EYE_HEIGHT), "levé, là où il était (%s)" % [raft.global_transform.affine_inverse() * player.global_position])
	# Un toit, le radeau en route : il en descend sur le pont, pas dans l'eau.
	for y in [1, 2]:
		server._set_raft_block(r, Vector3i(1, y, 0), P)
	for x in 3:
		server._set_raft_block(r, Vector3i(x, 3, 0), P)
	t._teleport(player, raft.global_transform * Vector3(0.0, 4.05, -1.5))
	await t._frames(20)
	t.check(player.raft_under() == raft and player.is_on_floor(), "debout sur le toit")
	r.max_speed = 8.0
	r.speed = 8.0
	r.driver_peer = 4242
	var fell := false
	for i in 120:
		r.throttle = 1.0
		r.last_input_ms = Time.get_ticks_msec()
		player.rotation.y = raft.global_rotation.y + PI # vers l'arrière
		if i == 50:
			Input.action_press("move_forward")
		elif i == 74: # au-delà du bord, dans le vide
			Input.action_release("move_forward")
		await t.physics_frame
		fell = fell or player.raft_under() != raft
	var deck := raft.global_transform.affine_inverse() * player.global_position
	t.check(not fell and absf(deck.y - 1.0) < 0.1 and raft.shape.is_aboard(deck) and sp.raft_id == raft.raft_id, "descendu du toit à %.0f blocs/s : sur le pont (%s)" % [r.speed, deck])
	r.throttle = 0.0
	r.speed = 0.0
	r.driver_peer = 0
	# Lampes : un radeau éclairé, immobile ou de jour, ne se relève pas sans cesse.
	server._set_raft_block(r, Vector3i(2, 1, 0), Blocks.LANTERN)
	server.set_world_time(floorf(server.world_time) + 0.95)
	await t._frames(40)
	var lamps: BlockLights = game.block_lights
	lamps.refresh()
	t.check(not lamps._has_lit_raft_moved(), "la nuit, immobile : rien à relever")
	r.position += Vector3(WS.LIGHT_REFRESH_DISTANCE + 2.0, 0, 0)
	r.placement += 1
	await t._frames(20)
	lamps._scan_rafts[raft.raft_id] = Transform3D(Basis(), raft.global_position + Vector3(WS.LIGHT_REFRESH_DISTANCE + 2.0, 0, 0))
	t.check(lamps._has_lit_raft_moved(), "il a bougé : un relevé")
	server.set_world_time(floorf(server.world_time) + 0.4)
	await t._frames(10)
	t.check(not lamps._has_lit_raft_moved(), "de jour, les lampes sont éteintes : jamais")
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()
