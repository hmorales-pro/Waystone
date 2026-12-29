extends RefCounted
## Tests du radeau agrandissable (jalon 11), appelés par tests/run_tests.gd dont
## ils emploient les outils (`t` : vérifications, monde et partie de test). Mêmes
## options : --only=radeau.

const P := Blocks.PLANKS
## Au loin, là où aucun test ne lit le vrai monde.
const OFFING := Vector3(1000.0, 0.0, 1000.0)
const FAST := 10.0 # blocs/s : la vitesse sous voile de l'étape a4
const RAFTS := WorldSave.RAFTS_FILE
const BASES := "bases.json"

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("radeau : fichier illisible, ni chargé ni réécrit", _test_vehicle_save_unreadable)
	t._test("radeau : champs inconnus et entrées illisibles gardés, pour les bases aussi", _test_vehicle_save_unknown)
	t._test("radeau : la forme d'origine, comme avant (siège, points, pont, rive)", _test_raft_shape_default)
	t._test("radeau : où bâtir (grille, 240 blocs, par une face, rien ne se détache)", _test_raft_shape_rules)
	t._test("radeau : la place du barreur recule avec le pont", _test_raft_seat)
	t._test("radeau : l'eau et l'air lus par colonne, comme World.get_block", _test_raft_waters)
	t._test("radeau : le contour arrête comme la grille pleine (200 formes)", _test_raft_contour)
	t._test("radeau : au large, le tour de la coque suffit, même route", _test_raft_open_water)
	t._test("radeau : une cabane s'arrête sous une arche, un pont plat passe", _test_raft_clearance)
	t._test("radeau : deux coques tournées ne se touchent pas, s'éloigner est permis", _test_raft_sat)
	t._test("radeau : viser un bloc à bord", _test_raft_raycast)
	t._test("radeau : pas de bloc du monde dans une cabane", _test_raft_occupies)
	t._test("radeau : collisions en grandes boîtes, dessin en ouvrages et en cubes", _test_raft_build)
	t._test("radeau : sauter et tomber à bord (Voyage)", _test_raft_jump_aboard)
	await t._test_async("radeau agrandi : debout, en marche, en l'air, en virage à 10 blocs/s", _test_raft_sail_aboard)


# --- Sauvegardes (étape a0) ----------------------------------------------------------

func _file(name: String) -> String:
	return WorldSave.world_dir(t.TEST_WORLD).path_join(name)


## Ce que le jeu lit d'un fichier JSON, nombres entiers rétablis.
func _json(name: String) -> Variant:
	return SaveData.as_read(JSON.parse_string(FileAccess.get_file_as_string(_file(name))))


## Textes « Radeau : … » envoyés depuis le dernier appel.
func _messages(log: Object) -> Array:
	var out: Array = []
	for c: Dictionary in log.take():
		if c["method"] == "receive_message" and str(c["args"][0]).begins_with("Radeau"):
			out.append(c["args"][0])
	return out


## Un fichier de radeaux que ce jeu ne sait pas lire (écriture coupée, ou autre
## forme) : aucun radeau, et pas un octet changé, même après avoir joué.
func _test_vehicle_save_unreadable() -> void:
	for text: String in ["[{\"id\": 1, \"owner_key\": \"tom\", \"posi", "{\"format\": 9, \"rafts\": []}", "\"radeaux\""]:
		t._cleanup_test_world()
		WorldSave.load_or_create(t.TEST_WORLD, t.TEST_SEED)
		t._ws_store_file(text, RAFTS)
		var server: GameServer = t._start_server_only()
		t.check(server.vehicles.rafts.is_empty() and server._rafts_unreadable, "rafts.json illisible (%s) : aucun radeau" % text)
		t.check(FileAccess.get_file_as_string(_file(RAFTS + ".corrompu")) == text, "une copie en est gardée")
		# Un radeau appelé dans cette partie navigue, mais n'écrase pas le fichier.
		var water: Vector3 = server.vehicles.find_open_water(server.spawn_point, 5.0)
		var tom := ServerPlayer.new(5, "Tom", "")
		tom.position = water
		server.players[5] = tom
		var log: Object = t._give_stub_game(server)
		var first := server.handle_summon_raft(5, water, 0.0)
		t.check(first == "" and server.vehicles.rafts.size() == 1, "on peut quand même appeler un radeau")
		t.check(_messages(log).is_empty(), "rien à dire : vehicles.json, lui, le gardera")
		t._drop_stub_game(server)
		server.players.clear()
		server.save_all()
		t.check(FileAccess.get_file_as_string(_file(RAFTS)) == text, "rafts.json illisible : gardé à l'octet près")
		t._stop_server_only()
		t.check(FileAccess.get_file_as_string(_file(RAFTS)) == text, "et encore en quittant")
		server = t._start_server_only()
		t.check(server.vehicles.rafts.size() == 1 and server.vehicles.raft_of_owner(Nickname.key_of("Tom")) != null, "à la réouverture, son radeau est là")
		t._stop_server_only()
	# Absent : un monde neuf écrit ses radeaux, comme avant.
	t._cleanup_test_world()
	var fresh: GameServer = t._start_server_only()
	var ana := ServerPlayer.new(6, "Ana", "")
	ana.position = fresh.vehicles.find_open_water(fresh.spawn_point, 5.0)
	fresh.players[6] = ana
	var calls: Object = t._give_stub_game(fresh)
	fresh.handle_summon_raft(6, ana.position, 0.0)
	t.check(_messages(calls).is_empty(), "monde sain : rien de tel n'est dit")
	t._drop_stub_game(fresh)
	fresh.players.clear()
	fresh.vehicles.rafts.clear()
	t.check(not fresh._rafts_unreadable, "monde neuf : rien d'illisible")
	t._stop_server_only()
	t.check(_json(RAFTS) == [], "monde neuf : liste vide écrite")
	# bases.json : du JSON correct d'une autre forme n'est pas une liste vide.
	for text: String in ["{\"next_id\": 4, \"bases\": {\"1\": {}}}", "\"bases\""]:
		t._cleanup_test_world()
		WorldSave.load_or_create(t.TEST_WORLD, t.TEST_SEED)
		t._ws_store_file(text, BASES)
		var server: GameServer = t._start_server_only()
		t.check(server._bases_unreadable and server.bases.bases.is_empty(), "bases.json inattendu (%s) : illisible" % text)
		t._stop_server_only()
		t.check(FileAccess.get_file_as_string(_file(BASES)) == text
			and FileAccess.get_file_as_string(_file(BASES + ".corrompu")) == text, "gardé à l'octet près, avec sa copie")
	t._cleanup_test_world()


## Hauteur d'un radeau telle que la sauvegarde l'écrit (Vector3 : 32 bits).
static func _afloat() -> float:
	return Vector3(0, Raft.float_height(), 0).y


## Une version plus récente du jeu (ou un mod) a écrit des champs et des entrées
## que celle-ci ne comprend pas : ils traversent une partie sans changer.
func _test_vehicle_save_unknown() -> void:
	var good := {"id": 3, "owner_key": "tom", "owner_name": "Tom", "position": [812.125, _afloat(), 1040.5],
		"yaw": 1.25, "waystone:flag": {"colour": "ocre", "at": [1, 2.5, 3]}, "speed_max": 7}
	# Position abîmée, sans propriétaire, numéro déjà pris, et pas même un radeau.
	var bad: Array = [{"id": 8, "owner_key": "lea", "position": ["x", null, []], "yaw": 0.5},
		{"id": 9, "position": [1, 2, 3]}, {"id": 3, "owner_key": "ana", "position": [1, 2, 3]},
		{"id": "sept", "owner_key": "zoe", "position": [1, 2, 3]}, {"owner_key": "max", "position": "ici"}, "radeau", 12, null]
	var vm := VehicleManager.new(null)
	vm.load_save([good] + bad)
	t.check(vm.rafts.size() == 1 and vm.get_raft(3).owner_key == "tom" and vm.get_raft(3).yaw == 1.25,
		"le radeau lisible est lu, les autres entrées ne gênent pas")
	var written: Array = vm.to_save()
	t.check(written.size() == 1 + bad.size() and written.slice(1) == bad, "entrées illisibles réécrites telles quelles")
	t.check(written[0].get("waystone:flag") == good["waystone:flag"] and written[0].get("speed_max") == 7,
		"champs inconnus du radeau gardés")
	t.check(vm._next_id == 10, "les numéros des entrées gardées ne resservent pas (%d)" % vm._next_id)
	var again := VehicleManager.new(null)
	again.load_save([{"id": 1, "owner_key": "tom", "position": [1, 2, 3], "yaw": "nord"}])
	t.check(again.rafts.size() == 1 and again.get_raft(1).yaw == 0.0 and again.to_save().size() == 1,
		"cap illisible : radeau gardé, cap au nord ; un autre monde ne garde rien du premier")

	var base := {"id": 2, "owner_key": "tom", "owner_name": "Tom", "name": "Le Port", "totem": [500, 70, 500],
		"guests": {"lea": "Léa"}, "waystone:passage": {"to": 4}}
	var bad_bases: Array = [{"id": 6, "owner_key": "ana", "totem": [1, "haut", 3]}, {"id": 2, "owner_key": "ana", "totem": [9, 9, 9]}, "base"]
	var file := {"next_id": 5, "bases": [base] + bad_bases, "waystone:links": [[2, 4]]}
	var bm := BaseManager.new()
	bm.load_save(JSON.parse_string(JSON.stringify(file)))
	var saved := bm.to_save()
	t.check(bm.bases.size() == 1 and bm.get_base(2).name == "Le Port" and saved["bases"][0] == base,
		"base lue, champ inconnu gardé (%s)" % [saved["bases"]])
	t.check(saved["bases"].slice(1) == bad_bases and saved["waystone:links"] == [[2, 4]] and saved["next_id"] == 7,
		"bases illisibles et champs inconnus du fichier gardés")
	t.check(not bm.get_base(2).to_network().has("waystone:passage"), "un champ inconnu n'est pas envoyé aux joueurs")

	# De disque à disque, par le vrai serveur : à l'identique (la base a son totem,
	# sinon le serveur l'oublierait).
	t._cleanup_test_world()
	t._start_server_only().world.apply_block_change(Vector3i(500, 70, 500), Blocks.TOTEM)
	t._stop_server_only()
	t._ws_store_file(JSON.stringify([good] + bad, "  ", false, true), RAFTS)
	t._ws_store_file(JSON.stringify(file, "  ", false, true), BASES)
	var before_rafts: Variant = _json(RAFTS)
	t._start_server_only()
	t._stop_server_only()
	t.check(_json(RAFTS) == before_rafts, "rafts.json : relu puis réécrit à l'identique")
	var after: Dictionary = _json(BASES)
	t.check(after["bases"] == file["bases"] and after["waystone:links"] == file["waystone:links"], "bases.json aussi")
	t._cleanup_test_world()


# --- Formes d'essai -------------------------------------------------------------------

## Pont de `size` cases à partir de `from`.
static func deck(from: Vector2i, size: Vector2i) -> Dictionary:
	var out := {}
	for x in size.x:
		for z in size.y:
			out[Vector3i(from.x + x, 0, from.y + z)] = P
	return out


## Le radeau d'origine devenu maison : pont de 9 × 12, cabane de 5 × 5 à l'avant
## (porte à l'arrière, vitres, toit en pente, lanterne pendue), feu de camp, un
## établi, et un coussin de plumes, que les ouvrages ne dessinent pas.
static func house() -> Dictionary:
	var out := deck(Vector2i(-3, -4), Vector2i(9, 12))
	for x in range(-1, 4):
		var roof: int = [3, 4, 5, 4, 3][x + 1]
		for z in range(-3, 2):
			out[Vector3i(x, roof, z)] = P
			if x in [-1, 3] or z in [-3, 1]:
				for y in range(1, roof):
					out[Vector3i(x, y, z)] = P
	for y in [1, 2]:
		out.erase(Vector3i(1, y, 1))
	for c: Vector3i in [Vector3i(-1, 2, -1), Vector3i(3, 2, -1), Vector3i(1, 2, -3)]:
		out[c] = Blocks.GLASS
	out[Vector3i(1, 4, -1)] = Blocks.LANTERN
	out[Vector3i(4, 1, 5)] = Blocks.CAMPFIRE
	out[Vector3i(-2, 1, 5)] = Blocks.WORKBENCH
	out[Vector3i(-3, 1, 5)] = Blocks.FEATHER_CUSHION
	return out


## Pire contour : des rangées séparées par de l'eau, toutes de hauteurs différentes.
static func comb() -> Dictionary:
	var out := deck(Vector2i(0, 0), Vector2i(WS.RAFT_WIDTH, WS.RAFT_LENGTH))
	for z in range(WS.RAFT_GRID_MIN.z, WS.RAFT_GRID_MAX.z + 1):
		for x in range(WS.RAFT_GRID_MIN.x, WS.RAFT_GRID_MAX.x + 1, 2):
			for y in 1 + posmod(x + z, 4):
				if out.size() < WS.RAFT_MAX_BLOCKS:
					out[Vector3i(x, y, z)] = P
	return out


## Forme bâtie bloc à bloc, au hasard, selon les règles.
static func random_shape(rng: RandomNumberGenerator, blocks: int) -> RaftShape:
	var cells := RaftShape.original().cells.duplicate()
	var s := RaftShape.of(cells)
	for i in blocks * 4:
		if cells.size() >= 12 + blocks:
			break
		var from: Vector3i = cells.keys()[rng.randi() % cells.size()]
		var c := from + RaftShape.SIDES[rng.randi() % 6]
		s.cells = cells
		if s.place_refusal(c) == "":
			cells[c] = P
	return RaftShape.of(cells)


## Une mer d'essai : de l'eau partout, sauf les colonnes de `rocks` (masques).
class Sea extends RaftWaters:
	var rocks := {}

	func _init() -> void:
		super(null)

	func _read(x: int, z: int) -> int:
		return rocks.get(Vector2i(x, z), OPEN)

	func put(where: Vector2i, level: int) -> void:
		rocks = {where: OPEN & ~(1 << level)}
		_known.clear()


## Gestionnaire de radeaux sur cette mer, sans monde.
static func _at_sea() -> VehicleManager:
	var vm := VehicleManager.new(null)
	vm.waters = Sea.new()
	return vm


static func _raft(vm: VehicleManager, id: int, cells: Dictionary, pos: Vector3, yaw := 0.0) -> VehicleManager.RaftData:
	var r := VehicleManager.RaftData.new()
	r.id = id
	r.owner_key = "essai_%d" % id
	r.position = Vector3(pos.x, Raft.float_height(), pos.z)
	r.yaw = yaw
	r.driver_peer = 5000 + id
	vm.rafts[id] = r
	if not cells.is_empty():
		vm.set_structure(r, BlockStructure.from_blocks(cells))
	return r


## Fait naviguer `r`, consignes tenues, pendant `seconds`.
static func _sail(vm: VehicleManager, r: VehicleManager.RaftData, throttle: float, turn: float, seconds: float) -> void:
	for i in int(seconds * 60.0):
		vm.set_input(r.driver_peer, throttle, turn, i)
		vm.step(1.0 / 60.0, i)


# --- Forme (étape a1) ----------------------------------------------------------------

func _test_raft_shape_default() -> void:
	var s := RaftShape.original()
	t.check(s.is_default and s.cells.size() == 12 and VehicleManager.RaftData.new().shape == s
		and VehicleManager.RaftData.new().structure.get_blocks() == s.cells, "un radeau neuf a le pont d'origine")
	t.check(s.seat.is_equal_approx(Vector3(0.0, WS.RAFT_DECK_HEIGHT, WS.RAFT_SEAT_BACK)) and Raft.seat_local() == s.seat,
		"place du barreur : à %.1f derrière le centre (%s)" % [WS.RAFT_SEAT_BACK, s.seat])
	t.check(s.turn_speed() == WS.RAFT_TURN_SPEED and s.hull == Rect2(-1.5, -2.0, 3.0, 4.0) and s.deck == s.hull,
		"il tourne comme avant ; sa coque : 3 × 4")
	# Les points au sol d'avant : une grille au pas de 0,5, bords compris.
	var old := {}
	for i in 7:
		for j in 9:
			old[Vector2(-1.5 + i * 0.5, -2.0 + j * 0.5)] = true
	var same := s.points.size() == old.size()
	for p in s.points:
		same = same and old.has(p)
	t.check(same and RaftShape.count(s.rim) == 28 and RaftShape.count(s.grid) == 63,
		"63 points sous le pont, 28 au bord (%d, %d)" % [s.points.size(), RaftShape.count(s.rim)])
	var at := Raft.transform_at(Vector3(812.3, 63.65, 1040.8), 0.7)
	var turned := Raft.footprint(at.origin, 0.7)
	var gap := 0.0
	for i in turned.size():
		var w := at * Vector3(s.points[i].x, 0.0, s.points[i].y)
		gap = maxf(gap, turned[i].distance_to(Vector2(w.x, w.z)))
	t.check(gap < 0.001, "tourné : les mêmes points que le nœud (écart %.5f)" % gap)
	# « Sur le pont » : le rectangle du pont, à un rayon de joueur près.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var wrong := 0
	for i in 4000:
		var p := Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(0.4, 1.6), rng.randf_range(-3.0, 3.0))
		var before := absf(p.x) <= 1.5 + WS.PLAYER_RADIUS and absf(p.z) <= 2.0 + WS.PLAYER_RADIUS \
			and absf(p.y - WS.RAFT_DECK_HEIGHT) <= WS.RAFT_DECK_TOLERANCE
		wrong += int(before != Raft.deck_contains(p))
	t.check(wrong == 0 and not Raft.deck_contains(Vector3(NAN, 1, 0)) and not Raft.deck_contains(Vector3(0, INF, 0)),
		"« sur le pont » : la même réponse qu'avant (%d écarts)" % wrong)
	# Là où il flottait, il flotte ; là où il s'échouait, il s'échoue.
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	var shore: Vector3 = server.vehicles.find_open_water(server.spawn_point, 5.0)
	var yes := 0
	wrong = 0
	for i in 600:
		var p := Vector3(shore.x + rng.randf_range(-24, 24), Raft.float_height(), shore.z + rng.randf_range(-24, 24))
		var yaw := rng.randf_range(-PI, PI)
		var floats := _floats_before(server.world, p, yaw)
		yes += int(floats)
		wrong += int(floats != server.vehicles.can_float_at(p, yaw))
	t.check(wrong == 0 and yes > 60 and yes < 540, "600 places près d'une rive : les mêmes qu'avant (%d écarts, %d flottent)" % [wrong, yes])
	t._stop_server_only()
	t._cleanup_test_world()


## L'ancienne règle, mot pour mot : de l'eau au niveau 63 et rien de plein au 64
## sous chaque point.
func _floats_before(world: World, pos: Vector3, yaw: float) -> bool:
	var x := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var z := Basis(Vector3.UP, yaw) * Vector3.BACK
	for i in 7:
		for j in 9:
			var p := pos + x * (-1.5 + i * 0.5) + z * (-2.0 + j * 0.5)
			var c := Vector3i(floori(p.x), WS.SEA_LEVEL - 1, floori(p.z))
			if not WorldShape.is_inside(c.x, c.z) or world.get_block(c) != Blocks.WATER or Blocks.is_solid(world.get_block(c + Vector3i.UP)):
				return false
	return true


func _test_raft_shape_rules() -> void:
	var s := RaftShape.original()
	t.check(s.place_refusal(Vector3i(3, 0, 0)) == "" and s.place_refusal(Vector3i(0, 1, 0)) == "", "à côté du pont, ou dessus")
	t.check(s.place_refusal(Vector3i(0, 0, 0)) != "" and s.place_refusal(Vector3i(4, 0, 0)) != ""
		and s.place_refusal(Vector3i(3, 0, 4)) != "" and s.place_refusal(Vector3i(3, 1, 0)) != "",
		"case prise, à distance, par un coin : non")
	var wall := s.cells.duplicate()
	wall[Vector3i(0, 1, 0)] = P
	wall[Vector3i(-1, 1, 0)] = P
	var w := RaftShape.of(wall)
	t.check(w.place_refusal(Vector3i(-2, 1, 0)) == "" and w.place_refusal(Vector3i(-1, 0, 0)) == "",
		"en surplomb par une face ; au ras de l'eau par le pont")
	# Au ras de l'eau, un mur au-dessus ne suffit pas : il faut le pont.
	var hang := s.cells.duplicate()
	for x in [-1, -2]:
		hang[Vector3i(x, 1, 0)] = P
	hang[Vector3i(0, 1, 0)] = P
	t.check(RaftShape.of(hang).place_refusal(Vector3i(-2, 0, 0)) != "", "un pont ne pend pas sous un surplomb")
	# Bornes de la grille : le pont plein va jusqu'au bord, pas plus loin.
	var full := deck(Vector2i(WS.RAFT_GRID_MIN.x, WS.RAFT_GRID_MIN.z),
		Vector2i(WS.RAFT_GRID_MAX.x - WS.RAFT_GRID_MIN.x + 1, WS.RAFT_GRID_MAX.z - WS.RAFT_GRID_MIN.z + 1))
	var big := RaftShape.of(full)
	t.check(full.size() == 108 and big.hull.get_center().is_equal_approx(Vector2.ZERO), "9 × 12 au plus, centré sur l'origine")
	var out := 0
	for c: Vector3i in full:
		for d in RaftShape.SIDES:
			if not RaftShape.in_grid(c + d) and big.place_refusal(c + d) == "":
				out += 1
	t.check(out == 0 and big.place_refusal(Vector3i(0, 5, 0)) != "" and not RaftShape.in_grid(Vector3i(0, 6, 0)), "rien ne se pose hors de la grille")
	t.check(big.turn_speed() == WS.RAFT_TURN_SPEED * WS.RAFT_TURN_MIN, "le plus grand tourne deux fois moins vite")
	var y := 1
	while full.size() < WS.RAFT_MAX_BLOCKS:
		for c: Vector3i in big.cells:
			if c.y == 0 and c.x != WS.RAFT_SEAT_COLUMN and full.size() < WS.RAFT_MAX_BLOCKS:
				full[Vector3i(c.x, y, c.z)] = P
		y += 1
	var packed := RaftShape.of(full)
	t.check(packed.cells.size() == 240 and packed.place_refusal(Vector3i(5, y, 7)).contains("complet"),
		"240 blocs : complet (%s)" % packed.place_refusal(Vector3i(5, y, 7)))
	# Prendre.
	var h := RaftShape.of(house())
	for c: Vector3i in RaftShape.original().cells:
		if h.break_refusal(c) == "":
			t.check(false, "planche d'origine %s : ne se prend pas" % c)
	t.check(h.break_refusal(Vector3i(0, 5, 0)) != "" and h.break_refusal(Vector3i(3, 3, 1)) == "", "rien à prendre dans le vide ; un coin de toit, oui")
	var mast := s.cells.duplicate()
	for k in range(1, 4):
		mast[Vector3i(0, k, 1)] = P
	var m := RaftShape.of(mast)
	t.check(m.break_refusal(Vector3i(0, 1, 1)).contains("tiennent") and m.break_refusal(Vector3i(0, 3, 1)) == "",
		"le pied d'un mât ne se prend pas, son bout oui")
	t.check(RaftShape.holds_together(house()) and RaftShape.holds_together(comb()) == false, "la maison tient ; un peigne détaché, non")


func _test_raft_seat() -> void:
	var cells := RaftShape.original().cells.duplicate()
	cells[Vector3i(1, 0, 4)] = P
	cells[Vector3i(1, 0, 5)] = P
	var s := RaftShape.of(cells)
	t.check(s.seat_cell == Vector3i(1, 0, 5) and s.seat.is_equal_approx(Vector3(0.0, 1.0, 3.2)), "elle recule avec le pont (%s)" % s.seat)
	t.check(s.place_refusal(Vector3i(1, 1, 5)) == "c'est la place de la barre" and s.place_refusal(Vector3i(1, 1, 4)) == "",
		"les cases au-dessus d'elle restent libres")
	t.check(not s.is_seat_room(Vector3i(1, 3, 5)) and s.is_seat_room(Vector3i(1, 2, 5)), "deux cases")
	t.check(s.place_refusal(Vector3i(1, 0, 6), true) == "la barre est tenue" and s.place_refusal(Vector3i(1, 0, 6)) == ""
		and s.break_refusal(Vector3i(1, 0, 5), true) == "la barre est tenue" and s.break_refusal(Vector3i(1, 0, 5)) == "",
		"barre tenue : elle ne bouge pas")
	t.check(s.place_refusal(Vector3i(0, 0, 4), true) == "", "ailleurs, on bâtit pendant qu'on navigue")
	cells[Vector3i(1, 0, 7)] = P
	t.check(RaftShape.seat_cell_in(cells).z == 5, "un trou dans l'axe : elle reste devant")
	cells.erase(Vector3i(1, 0, 7))
	cells[Vector3i(1, 2, 5)] = P
	t.check(RaftShape.seat_cell_in(cells).z == 4, "un bloc bas au-dessus : elle avance d'une case")
	# La barre se prend depuis cette place, même loin du centre, et pas de plus loin qu'avant.
	var h := RaftShape.of(house())
	var at := Raft.transform_at(Vector3(1000, 63.65, 1000), 1.1)
	t.check(h.seat_cell == Vector3i(1, 0, 7) and Raft.helm_in_reach(at, h, at * (h.seat + Vector3(0, 0, 3.4)), WS.RAFT_BOARD_DISTANCE)
		and Raft.helm_in_reach(at, h, at.origin + Vector3(3.4, 1, 0), WS.RAFT_BOARD_DISTANCE)
		and not Raft.helm_in_reach(at, h, at * (h.seat + Vector3(0, 0, 3.6)), WS.RAFT_BOARD_DISTANCE), "barre à portée : du centre ou de sa place")


# --- Naviguer (étape a1) -------------------------------------------------------------

func _test_raft_waters() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	var world := server.world
	var waters := server.vehicles.waters
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var shore: Vector3 = server.vehicles.find_open_water(server.spawn_point, 5.0)
	var columns: Array[Vector2i] = [Vector2i(0, 0), Vector2i(WS.WORLD_SIZE - 1, 3)]
	for i in 1500:
		columns.append(Vector2i(floori(shore.x) + rng.randi_range(-90, 90), floori(shore.z) + rng.randi_range(-90, 90)))
	var bad := _wrong_columns(world, waters, columns)
	t.check(bad.is_empty(), "%d colonnes de rive, arbres compris : comme World.get_block (%s)" % [columns.size(), bad.slice(0, 3)])
	# Bâti et creusé, dans deux chunks superposés, blocs de toute sorte.
	var ids: Array[int] = [Blocks.AIR, P, Blocks.WATER, Blocks.GLASS, Blocks.LEAVES, Blocks.LANTERN, WS.BLOCK_ID_MAX]
	for i in 200:
		var c := columns[2 + i]
		world.apply_block_change(Vector3i(c.x, rng.randi_range(WS.SEA_LEVEL - 2, WS.SEA_LEVEL + RaftWaters.LEVELS), c.y), ids[i % ids.size()])
	bad = _wrong_columns(world, waters, columns)
	t.check(bad.is_empty(), "après 200 blocs posés ou pris : toujours (%s)" % [bad.slice(0, 3)])
	t.check(waters.column(-1, 5) == 0 and waters.column(5, WS.WORLD_SIZE) == 0, "hors du monde : rien")
	var read := waters.columns_read
	_wrong_columns(world, waters, columns)
	t.check(waters.columns_read == read, "une colonne connue n'est pas relue")
	# Au bord du monde, à moins d'un bloc dehors aussi.
	var edge := Vector3(1000.0, Raft.float_height(), 1.5)
	for x in range(996, 1005):
		for z in WS.RAFT_LENGTH + 1:
			waters._known[Vector2i(x + 1, z + 1)] = RaftWaters.OPEN
	t.check(not waters.fits(RaftShape.original(), edge, 0.0, true) and waters.fits(RaftShape.original(), edge + Vector3(0, 0, 1.0), 0.0, true),
		"le radeau ne sort pas du monde")
	t._stop_server_only()
	t._cleanup_test_world()


func _wrong_columns(world: World, waters: RaftWaters, columns: Array[Vector2i]) -> Array:
	var bad := []
	for c in columns:
		var mask := int(world.get_block(Vector3i(c.x, RaftWaters.LEVEL, c.y)) == Blocks.WATER)
		for i in range(1, RaftWaters.LEVELS):
			mask |= int(not Blocks.is_solid(Blocks.shown(world.get_block(Vector3i(c.x, RaftWaters.LEVEL + i, c.y))))) << i
		if waters.column(c.x, c.y) != mask:
			bad.append([c, mask, waters.column(c.x, c.y)])
	return bad


## Un bloc de roche glisse vers le radeau par pas de 0,25, à une hauteur puis
## l'autre : le contour seul l'arrête au même pas que tous les points.
func _test_raft_contour() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 200
	var sea := Sea.new()
	var rock := Vector2i(1000, 1000)
	var differ := []
	var hits := 0
	var inner := 0 # arrêtés par ce qui dépasse au milieu du pont
	for n in 200:
		var s := random_shape(rng, rng.randi_range(5, 90))
		for k in 3:
			var level: int = [n % 2, rng.randi_range(2, 4), rng.randi_range(1, RaftWaters.LEVELS - 1)][k]
			sea.put(rock, level)
			var yaw := rng.randf_range(-PI, PI)
			var way := Vector2.from_angle(rng.randf_range(-PI, PI))
			var aim := s.hull.position + Vector2(rng.randf(), rng.randf()) * s.hull.size
			var from := Vector2(rock) + Vector2(0.5, 0.5) - RaftShape.plan_at(Vector3.ZERO, yaw).basis_xform(aim) - way * 13.0
			for i in 104:
				var p := from + way * 0.25 * i
				var whole := sea.fits(s, Vector3(p.x, 0, p.y), yaw, true)
				var rim := sea.fits(s, Vector3(p.x, 0, p.y), yaw, false)
				if whole and rim:
					continue
				hits += 1
				inner += int(level > 1)
				if whole != rim:
					differ.append([n, level, i])
				break
	t.check(differ.is_empty() and hits > 250 and inner > 60, "même pas d'arrêt : %d heurts, dont %d en hauteur ; écarts %s" % [hits, inner, differ.slice(0, 4)])
	var flat := RaftShape.of(deck(Vector2i(-3, -4), Vector2i(9, 12)))
	t.check(flat.points.size() == 475 and RaftShape.count(flat.rim) == 84, "pont de 9 × 12 : 84 points au lieu de 475 (%d, %d)" % [
		RaftShape.count(flat.rim), flat.points.size()])


## Au large, un grand radeau ne regarde que le tour de sa coque : il va
## exactement là où irait celui qui regarde tout son contour à chaque pas, même
## quand on bâtit sur son chemin.
func _test_raft_open_water() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var short := _at_sea()
	var full := _at_sea()
	for i in 260:
		var c := Vector2i(1000 + rng.randi_range(-90, 90), 1000 + rng.randi_range(-90, 90))
		if Vector2(c - Vector2i(1000, 1000)).length() > 12.0:
			short.waters.rocks[c] = RaftWaters.OPEN & ~(1 << rng.randi_range(0, RaftWaters.LEVELS - 1))
	full.waters.rocks = short.waters.rocks
	var a := _raft(short, 1, house(), OFFING)
	var b := _raft(full, 1, house(), OFFING)
	a.max_speed = FAST
	b.max_speed = FAST
	var apart := 0.0
	var quick := 0
	var stops := 0
	for i in 60 * 90:
		if i % 40 == 0:
			for vm: VehicleManager in [short, full]:
				vm.set_input(5001, [1.0, 1.0, -1.0][hash(i) % 3], [1.0, -1.0, 0.0, 0.5][hash(i + 7) % 4], i)
		if i % 500 == 499: # un bloc du monde posé tout près de sa coque
			var c := Vector2i(floori(a.position.x) + ceili(a.shape.radius) + 1, floori(a.position.z))
			for vm: VehicleManager in [short, full]:
				vm.waters.rocks[c] = 0
				vm.waters._on_block_changed(Vector3i(c.x, RaftWaters.LEVEL, c.y), P)
		for vm: VehicleManager in [short, full]:
			vm.rafts[1].last_input_ms = i
			if vm == full:
				vm.rafts[1].open_water = -1
				vm.rafts[1].open_look = 9
			vm.step(1.0 / 60.0, i)
		apart = maxf(apart, a.position.distance_to(b.position) + absf(angle_difference(a.yaw, b.yaw)))
		quick += int(a.open_water == short.waters.version)
		stops += int(a.speed == 0.0)
	t.check(apart == 0.0 and quick > 600 and stops > 5, "la même route, 90 s entre des écueils (écart %.4f, %d pas au large, %d arrêts)" % [apart, quick, stops])
	t.check(short.can_float_at(a.position, a.yaw, a.shape), "et jamais dans la roche")


func _test_raft_clearance() -> void:
	var vm := _at_sea()
	# Une arche : rien au ras de l'eau, de la pierre au niveau 66 (un bloc et demi
	# au-dessus du pont).
	for x in range(980, 1020):
		vm.waters.rocks[Vector2i(x, 980)] = RaftWaters.OPEN & ~(1 << 3)
	var flat := _raft(vm, 1, deck(Vector2i(-3, -4), Vector2i(9, 12)), OFFING)
	_sail(vm, flat, 1.0, 0.0, 8.0)
	t.check(flat.position.z < 970.0, "le pont plat passe dessous (z = %.1f)" % flat.position.z)
	vm.rafts.clear()
	var cabin := _raft(vm, 2, house(), OFFING)
	_sail(vm, cabin, 1.0, 0.0, 8.0)
	var front := cabin.position.z - 5.0 # avant de la cabane : case z = -3
	t.check(cabin.speed == 0.0 and front >= 981.0 and front < 981.3, "la cabane s'arrête à l'arche (avant à %.2f)" % front)
	_sail(vm, cabin, -1.0, 0.0, 3.0)
	t.check(cabin.position.z > 990.0, "et repart en arrière")
	# Un grand radeau contre une rive : il tourne tant qu'il a la place, sans y entrer.
	var ashore := _at_sea()
	for z in range(960, 1040):
		for x in range(1007, 1012):
			ashore.waters.rocks[Vector2i(x, z)] = 0
	var r := _raft(ashore, 3, house(), OFFING, -0.3)
	var ok := true
	for i in 40:
		_sail(ashore, r, [1.0, -0.6][i % 2], [1.0, -1.0, 0.4][i % 3], 0.5)
		ok = ok and ashore.can_float_at(r.position, r.yaw, r.shape)
	t.check(ok and r.position.distance_to(OFFING) > 1.0, "le long d'une rive : jamais dedans, par la grille pleine (%s)" % r.position)


func _test_raft_sat() -> void:
	var a := Rect2(-4.5, -6.0, 9.0, 12.0)
	var o := Rect2(-1.5, -2.0, 3.0, 4.0)
	var at := func(x: float, z: float, yaw: float) -> Transform2D: return RaftShape.plan_at(Vector3(x, 0, z), yaw)
	t.check(is_equal_approx(RaftShape.hull_gap(a, at.call(0, 0, 0), o, at.call(8.0, 0, 0)), 2.0), "côte à côte : 2 blocs")
	t.check(is_equal_approx(RaftShape.hull_gap(a, at.call(0, 0, PI / 2), o, at.call(8.0, 0, 0)), 0.5), "le grand en travers : un demi-bloc")
	t.check(RaftShape.hull_gap(a, at.call(0, 0, 0.4), o, at.call(1, 1, 1.0)) < -1.0, "l'un dans l'autre : négatif")
	# Le coin d'une coque tournée frôle l'autre : loin des axes du monde, libre quand même.
	var corner: float = RaftShape.hull_gap(a, at.call(0, 0, PI / 4), a, at.call(9.0, 9.0, PI / 4))
	t.check(is_equal_approx(corner, 9.0 * sqrt(2.0) - 12.0) or is_equal_approx(corner, 9.0 * sqrt(2.0) - 9.0), "tournées toutes deux : leurs propres axes (%.2f)" % corner)
	# Deux maisons : on s'arrête à WS.RAFT_HULL_MARGIN, on repart en arrière, et
	# tourner contre l'autre ne passe pas.
	var vm := _at_sea()
	_raft(vm, 1, house(), OFFING + Vector3(0, 0, -30.0), 0.5)
	var b := _raft(vm, 2, house(), OFFING)
	_sail(vm, b, 1.0, 0.0, 10.0)
	var gap := RaftShape.hull_gap(b.shape.hull, b.plan(), vm.rafts[1].shape.hull, vm.rafts[1].plan())
	t.check(gap >= WS.RAFT_HULL_MARGIN and gap < WS.RAFT_HULL_MARGIN + 0.2 and b.speed == 0.0, "arrêtée à %.2f blocs de l'autre" % gap)
	var yaw := b.yaw
	_sail(vm, b, 0.0, 1.0, 1.0)
	var turned := RaftShape.hull_gap(b.shape.hull, b.plan(), vm.rafts[1].shape.hull, vm.rafts[1].plan())
	t.check(turned >= WS.RAFT_HULL_MARGIN, "en tournant, l'écart reste (%.2f, %.2f rad)" % [turned, b.yaw - yaw])
	_sail(vm, b, -1.0, 0.0, 2.0)
	t.check(b.position.distance_to(vm.rafts[1].position) > gap + 13.0, "s'éloigner reste permis")
	# Déjà l'une dans l'autre (une ancienne version l'a déplacée) : elles se séparent.
	b.position = vm.rafts[1].position + Vector3(0, 0, 7.0)
	b.yaw = 0.0
	b.speed = 0.0
	_sail(vm, b, -1.0, 0.0, 4.0)
	t.check(b.position.z > vm.rafts[1].position.z + 15.0, "prises l'une dans l'autre : elles se dégagent")
	# Le radeau simple : le plus petit écart entre centres reste celui d'avant.
	vm.rafts.clear()
	_raft(vm, 3, {}, OFFING + Vector3(0, 0, -20.0))
	var c := _raft(vm, 4, {}, OFFING)
	_sail(vm, c, 1.0, 0.0, 8.0)
	t.check(absf(c.position.z - vm.rafts[3].position.z - WS.RAFT_MIN_SPACING) < 0.1, "deux radeaux d'origine : %.1f blocs entre les centres" % WS.RAFT_MIN_SPACING)


# --- Viser, occuper, dessiner (étape a1) ----------------------------------------------

func _test_raft_raycast() -> void:
	var b := BlockStructure.from_blocks(house())
	var hit := b.raycast(Vector3(1.5, 2.6, -0.5), Vector3.LEFT, 6.0)
	t.check(hit.get("cell") == Vector3i(-1, 2, -1) and hit.get("normal") == Vector3i.RIGHT and is_equal_approx(hit["distance"], 1.5),
		"de la cabane, la vitre de gauche (%s)" % [hit])
	hit = b.raycast(Vector3(5.5, 2.6, 7.5), Vector3.DOWN, 6.0)
	t.check(hit.get("cell") == Vector3i(5, 0, 7) and hit.get("normal") == Vector3i.UP and is_equal_approx(hit["distance"], 1.6), "le pont sous ses pieds")
	t.check(b.raycast(Vector3(5.5, 2.6, 7.5), Vector3.DOWN, 1.5).is_empty() and b.raycast(Vector3(20, 2, 2), Vector3.RIGHT, 50.0).is_empty()
		and b.raycast(Vector3(0, 9, 0), Vector3.ZERO, 5.0).is_empty() and b.raycast(Vector3(NAN, 0, 0), Vector3.UP, 5.0).is_empty(),
		"trop court, à côté, sans direction, sans origine : rien")
	t.check(b.raycast(Vector3(0.5, 0.5, 0.5), Vector3.UP, 5.0).get("normal") == Vector3i.ZERO, "parti de dedans : ce bloc-là")
	# Contre un relevé pas à pas, radeau tourné.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var at := Raft.transform_at(Vector3(900.4, 63.65, 700.2), 2.2) * Transform3D(Basis.IDENTITY, Raft.local_offset())
	var wrong := 0
	var hits := 0
	for n in 400:
		var from := at * Vector3(rng.randf_range(-9, 11), rng.randf_range(-2, 7), rng.randf_range(-10, 13))
		var to := at * Vector3(rng.randf_range(-3, 6), rng.randf_range(0, 4), rng.randf_range(-4, 8))
		var inv := at.affine_inverse()
		var dir := (inv.basis * (to - from)).normalized()
		var got := b.raycast(inv * from, dir, 12.0)
		var first := -1.0
		var cell := Vector3i.ZERO
		var d := 0.0
		while d <= 12.0 and first < 0.0:
			cell = Vector3i((inv * from + dir * d).floor())
			if b.get_block(cell) != Blocks.AIR:
				first = d
			d += 0.02
		if first < 0.0:
			# Un coin à peine frôlé échappe au relevé pas à pas, jamais l'inverse.
			wrong += int(not got.is_empty() and b.get_block(got["cell"]) == Blocks.AIR)
			continue
		hits += 1
		wrong += int(got.is_empty() or got["distance"] > first + 0.001 or got["distance"] < first - 0.0201 and got["cell"] == cell)
	t.check(wrong == 0 and hits > 200, "400 rayons, radeau tourné : le premier bloc (%d erreurs, %d touchés)" % [wrong, hits])
	# Un bloc inconnu garde son id, se montre et se vise.
	var odd := RaftShape.original().cells.duplicate()
	odd[Vector3i(0, 1, 0)] = 777
	var k := BlockStructure.from_blocks(odd)
	t.check(k.get_block(Vector3i(0, 1, 0)) == Blocks.UNKNOWN and k.get_raw_block(Vector3i(0, 1, 0)) == 777 and k.get_blocks() == odd
		and k.raycast(Vector3(0.5, 5, 0.5), Vector3.DOWN, 9.0).get("cell") == Vector3i(0, 1, 0), "bloc inconnu : gardé, montré, visé")


func _test_raft_occupies() -> void:
	var vm := _at_sea()
	var h := _raft(vm, 1, house(), OFFING + Vector3(0.5, 0, 0.5), 0.0)
	# Case (x, y, z) du radeau : à moitié sur deux blocs du monde en hauteur.
	var over := func(cell: Vector3i, up: int) -> Vector3i:
		var p := Raft.transform_at(h.position, h.yaw) * (Vector3(cell) + RaftShape.OFFSET + Vector3(0.5, 0.0, 0.5))
		return Vector3i(floori(p.x), WS.SEA_LEVEL - 1 + cell.y + up, floori(p.z))
	var all := true
	for c: Vector3i in [Vector3i(-1, 1, 0), Vector3i(3, 2, -2), Vector3i(1, 5, -1), Vector3i(5, 0, 7), Vector3i(1, 1, -1)]:
		all = all and vm.occupies_block(over.call(c, 0)) and vm.occupies_block(over.call(c, 1))
	t.check(all, "ni dans un mur, ni dans le toit, ni dans la pièce, ni au bord du grand pont")
	t.check(not vm.occupies_block(over.call(Vector3i(-1, 4, -1), 1)) and not vm.occupies_block(over.call(Vector3i(5, 1, 7), 1))
		and not vm.occupies_block(over.call(Vector3i(9, 0, 0), 0)) and not vm.occupies_block(over.call(Vector3i(1, -1, 0), 0)),
		"au-dessus du toit, du pont, à côté, sous le radeau : oui")
	t.check(vm.covers_columns(Rect2i(over.call(Vector3i(5, 0, 7), 0).x, over.call(Vector3i(5, 0, 7), 0).z, 1, 1))
		and not vm.covers_columns(Rect2i(980, 980, 3, 3)), "colonnes couvertes : la vraie forme")


func _test_raft_build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	var bad := 0
	for n in 40:
		var s := random_shape(rng, rng.randi_range(3, 160))
		bad += int(not _tiles(BlockStructure.from_blocks(s.cells)))
	t.check(bad == 0, "40 formes : les boîtes couvrent chaque bloc plein une fois et une seule (%d fausses)" % bad)
	var h := BlockStructure.from_blocks(house())
	t.check(_tiles(h) and h.solid_boxes(true).size() <= 32, "la maison : %d boîtes pour %d blocs" % [h.solid_boxes(true).size(), h.get_block_count()])
	t.check(BlockStructure.from_blocks(RaftShape.original().cells).solid_boxes(true) == ([AABB(Vector3.ZERO, Vector3(3, 1, 4))] as Array[AABB]),
		"un pont plat : une seule boîte, sans arête où buter")
	# Dessin.
	t._with_relief(true, func() -> void:
		var work := OuvrageMesh.new()
		var left := work.construire_a_bord(house(), VisualSettings.allure())
		t.check(left == {Vector3i(-3, 1, 5): Blocks.FEATHER_CUSHION}, "seul le coussin reste en cube (%s)" % [left])
		var bench := OuvrageMesh.new()
		bench.construire_a_bord({Vector3i(0, 1, 0): Blocks.WORKBENCH}, VisualSettings.allure())
		var place := AABB(Vector3(0, 1, 0), Vector3.ONE).grow(0.14)
		var lift := AABB(bench.p0[0], Vector3.ZERO)
		var outside := 0
		for p in bench.p0:
			outside += int(not place.has_point(p))
			lift = lift.expand(p)
		t.check(bench.p0.size() > 300 and outside == 0 and is_equal_approx(lift.position.y, 1.0) and absf(lift.end.y - 1.0 - OuvrageMesh.SCULPTE_HAUT) < 0.01,
			"l'établi : le même meuble qu'à terre, debout sur le pont (%d hors du cube, %s)" % [outside, lift])
		var drawn := h.drawing()
		drawn.prepare()
		var mesh := drawn.mesh()
		var box := mesh.get_aabb()
		var room := AABB(Vector3(-3, 0, -4), Vector3(9, 6, 12)).grow(0.55)
		t.check(mesh.get_surface_count() >= 3 and room.encloses(box) and box.size.x > 9.0 and box.size.z > 12.0,
			"bois, vitres et cubes, à leur place (%s)" % box)
		t.check(drawn.hearths().size() == 1 and drawn.hearths()[0].distance_to(Vector3(4.5, 1.6, 5.5)) < 0.8, "un feu, avec sa fumée (%s)" % [drawn.hearths()])
		var mossy := 0
		for i in work.p0.size():
			mossy += int(work.p0[i].y > 3.9 and work.n0[i].y > 0.5)
		t.check(mossy > 0, "un toit sur la cabane")
		# Un pignon : tout ondule un peu dans le shader, un bord d'un seul tenant contre
		# deux murs superposés laisserait une fente.
		var gable := OuvrageMesh.new()
		gable.construire_a_bord(load("res://tools/screenshot.gd").raft_home(), VisualSettings.allure())
		var split := 0
		var tall := 0
		for i in gable.p0.size():
			var p := gable.p0[i]
			var q := gable.p0[i + 1 if i % 3 < 2 else i - 2]
			if gable.k0[i] & 0xFF != OuvrageMesh.Genre.PLANCHE or Vector2(p.x - q.x, p.z - q.z).length() > 0.0001:
				continue
			tall = maxi(tall, int(maxf(p.y, q.y)))
			split += int(ceilf(minf(p.y, q.y) + 0.001) < maxf(p.y, q.y) - 0.001)
		t.check(split == 0 and tall == 5, "pignon : aucun bord ne passe devant les coins du mur d'à côté (%d)" % split)
		# Le toit ondule plus que les murs : leur haut s'arrête assez bas pour ne jamais
		# passer au travers (vu de nuit, au feu, en points orange sur les bardeaux).
		var roofs := {}
		for i in gable.p0.size():
			if gable.k0[i] & 0xFF == OuvrageMesh.Genre.TOIT and gable.n0[i].y > 0.3:
				var key := Vector2i(roundi(gable.p0[i].x * 1000.0), roundi(gable.p0[i].z * 1000.0))
				roofs[key] = minf(gable.p0[i].y, roofs.get(key, INF))
		var below := INF
		for i in gable.p0.size():
			var key := Vector2i(roundi(gable.p0[i].x * 1000.0), roundi(gable.p0[i].z * 1000.0))
			if gable.k0[i] & 0xFF == OuvrageMesh.Genre.PLANCHE and roofs.has(key):
				below = minf(below, roofs[key] - gable.p0[i].y)
		t.check(below > 0.07 and below < 0.2, "le haut d'un mur reste sous le toit qu'il porte (%.3f)" % below)
		# La porte peinte et les volets, comme à terre ; rien autour sur le pont.
		var home: Dictionary = load("res://tools/screenshot.gd").raft_home()
		var bare := OuvrageMesh.new()
		bare.construire_a_bord(home, VisualSettings.allure())
		var fitted := OuvrageMesh.new()
		fitted.construire_a_bord(home, VisualSettings.allure())
		var sills := VisualSettings.allure().huis_a_bord(home, fitted)
		var added := fitted.p0.slice(bare.p0.size())
		var door := 0
		var shutters := 0
		for p in added:
			door += int(p.distance_to(Vector3(1.5, 2.0, 4.0)) < 1.5)
			shutters += int(p.x < -0.9 or p.x > 3.9)
		t.check(door > 0 and shutters > 0 and sills != null and sills.get_aabb().get_center().distance_to(Vector3(1.5, 2.0, 3.77)) < 0.1,
			"à bord aussi : la porte, son dedans et les volets (%d, %d)" % [door, shutters])
		var walled := home.duplicate()
		for c: Vector3i in [Vector3i(1, 1, 3), Vector3i(1, 2, 3)]:
			walled[c] = Blocks.PLANKS
		for c: Vector3i in walled.keys():
			if walled[c] == Blocks.GLASS:
				walled[c] = Blocks.PLANKS
		var shut := OuvrageMesh.new()
		shut.construire_a_bord(walled, VisualSettings.allure())
		var size := shut.p0.size()
		t.check(VisualSettings.allure().huis_a_bord(walled, shut) == null and shut.p0.size() == size, "sans ouverture : ni porte ni volet")
		var before := OuvrageMesh.new()
		before.construire_a_bord(RaftShape.original().cells, VisualSettings.allure())
		var low := 0
		for p in before.p0:
			low += int(p.y > 1.001 or p.y < -0.03)
		t.check(low == 0, "le radeau simple : ni toit, ni soubassement, rien hors de son bloc"))
	t._with_relief(false, func() -> void:
		var box := h.build_mesh().get_aabb()
		t.check(box.is_equal_approx(AABB(Vector3(-3, 0, -4), Vector3(9, 6, 12))), "en cubes : aux dimensions exactes (%s)" % box)
		var odd := RaftShape.original().cells.duplicate()
		odd[Vector3i(2, 1, 3)] = 777
		t.check(BlockStructure.from_blocks(odd).build_mesh().get_aabb().size.y == 2.0, "un bloc inconnu se montre"))


## Vrai si les grandes boîtes couvrent exactement les blocs pleins, sans se recouvrir.
func _tiles(s: BlockStructure) -> bool:
	var seen := {}
	for box in s.solid_boxes(true):
		for x in int(box.size.x):
			for y in int(box.size.y):
				for z in int(box.size.z):
					var c := Vector3i(box.position) + Vector3i(x, y, z)
					if seen.has(c) or not Blocks.is_solid(s.get_block(c)):
						return false
					seen[c] = true
	return seen.size() == s.solid_boxes(false).size()


# --- À bord (étape a1) ----------------------------------------------------------------

## Serveur seul, en Voyage : le saut d'un passager à 10 blocs/s et les chutes.
func _test_raft_jump_aboard() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only(WS.RULES_VOYAGE)
	server.set_physics_process(false)
	t._give_stub_game(server)
	var vm := server.vehicles
	var sea: Variant = open_sea(vm, 24.0) # rien du vrai monde sous ses pieds
	t.check(sea != null, "une étendue d'eau")
	if sea == null:
		sea = OFFING
	vm.waters = Sea.new()
	var inward := Vector3(WS.WORLD_SIZE * 0.5, 0, WS.WORLD_SIZE * 0.5) - (sea as Vector3)
	var r := _raft(vm, 1, house(), sea, atan2(-inward.x, -inward.z)) # le bord du monde derrière lui
	r.max_speed = FAST
	var p := ServerPlayer.new(71, "Ivo", "")
	server.players[71] = p
	p.body = Body.new()
	var spot := Vector3(-3.5, 1.0, 1.5) # sur le pont, à côté de la cabane
	p.position = Raft.transform_at(r.position, r.yaw) * spot
	_sail(vm, r, 1.0, 0.0, 4.0)
	p.position = Raft.transform_at(r.position, r.yaw) * spot
	p.set_raft_position(1, spot)
	# Il saute dix fois de suite : jamais « à pied », toujours à sa place, sans
	# un cran perdu.
	var aboard := true
	var worst := 0.0
	var now := 10.0
	for i in 60:
		_sail(vm, r, 1.0, 0.4, 0.1)
		now += 0.1
		var phase := fmod(i * 0.1, 2.0 * WS.PLAYER_JUMP_VELOCITY / WS.PLAYER_GRAVITY)
		var local := spot + Vector3(0, WS.PLAYER_JUMP_VELOCITY * phase - 0.5 * WS.PLAYER_GRAVITY * phase * phase, 0)
		var at := Raft.transform_at(r.position, r.yaw) * local
		server._update_position(71, at)
		p.set_raft_position(1 if server.raft_position_valid(p, 1, local) else 0, local)
		aboard = aboard and p.raft_id == 1
		worst = maxf(worst, p.position.distance_to(at))
		server._sample_fall(p, now)
	t.check(absf(r.speed) > FAST - 0.1 and aboard and worst < 0.5, "il saute à bord à %.0f blocs/s : il y reste (retard %.2f)" % [r.speed, worst])
	t.check(p.body.health == WS.BODY_HEALTH_MAX, "et n'y perd rien")
	p.set_raft_position(1, spot + Vector3(0, 1.0, 0))
	t.check(server._support_at(p, -20.0) == null and server._support_at(p, -5.0) != null, "un bloc plus haut : un appui, sauf s'il tombe vite")
	var above := spot + Vector3(0, WS.RAFT_ABOARD_HEIGHT + 0.1, 0)
	t.check(server.raft_position_valid(p, 1, above), "plus haut, il est encore du voyage : il en vient")
	p.set_raft_position(0, Vector3.ZERO)
	t.check(not server.raft_position_valid(p, 1, above), "venu d'ailleurs, trop haut : pas à bord")
	p.set_raft_position(1, spot + Vector3(0, 1.0, 0))
	# Douze blocs de haut, le premier rapport à bord à 1,5 bloc du pont : deux crans.
	# S'il rebondit aussitôt, exactement ce que coûte la même chute sur un plancher
	# à terre.
	r.position = sea
	r.yaw = 0.0
	var ashore := Vector3i(640, 205, 640)
	var floor_cells := {}
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			floor_cells[ashore + Vector3i(dx, -1, dz)] = Blocks.PLANKS
	t.check(t._body_set_blocks(server, floor_cells), "un plancher à terre")
	for heights: Array in [[12.0, 11.6, 10.4, 8.4, 5.6, 1.5, 0.0], [12.0, 11.6, 10.4, 8.4, 5.6, 1.5, 0.6, 1.2, 0.0], [12.0, 11.6, 10.4, 8.4, 5.6, 1.5, 0.1, 0.7, 1.1, 0.0]]:
		var lost := [0, 0]
		for afloat: int in 2:
			p.body = Body.new()
			for i in heights.size():
				var local := spot + Vector3(0, heights[i], 0)
				p.position = Raft.transform_at(r.position, r.yaw) * local if afloat else Vector3(ashore) + Vector3(0.5, heights[i], 0.5)
				p.set_raft_position(1 if afloat and server.raft_position_valid(p, 1, local) else 0, local)
				lost[afloat] += server._sample_fall(p, 100.0 + i * 0.1)
		t.check(lost[1] == lost[0] and lost[1] > 0, "12 blocs sur le pont, relevés %s : comme à terre (%d, %d)" % [heights, lost[1], lost[0]])
		if heights.size() != 9: # un rebond vu en plein vol coûte un cran de moins, à terre aussi
			t.check(lost[1] == 2, "12 blocs sur le pont : 2 crans (%d)" % lost[1])
	# Un bloc doux à bord amortit comme à terre ; du toit au pont : rien.
	var soft := house()
	soft[Vector3i(-2, 1, 4)] = Blocks.FEATHER_CUSHION
	vm.set_structure(r, BlockStructure.from_blocks(soft))
	var on := Vector3(-2 + 0.5 - 1.5, 2.0, 4 + 0.5 - 2.0)
	p.set_raft_position(1, on)
	var sup := server._support_at(p, 0.0)
	t.check(sup != null and sup.cushion == Blocks.cushion_of(Blocks.FEATHER_CUSHION) and sup.cushion > 0.0, "un coussin à bord amortit")
	p.set_raft_position(1, Vector3(-1 + 0.5 - 1.5, 4.0, 0.0 + 0.5 - 2.0))
	t.check(server._support_at(p, 0.0) != null, "debout sur le toit : un appui")
	t._drop_stub_game(server)
	server.players.clear()
	t._stop_server_only()
	t._cleanup_test_world()


## Dans une vraie partie : le radeau devenu maison navigue à 10 blocs/s en virant.
## Le Passeur y tient, y marche et y saute, dehors comme contre un mur de la
## cabane, sans décrocher ni passer au travers.
func _test_raft_sail_aboard() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	if player == null:
		t.check(false, "partie d'essai")
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var vm: VehicleManager = server.vehicles
	var me := WS.SERVER_PEER_ID
	var center: Variant = open_sea(vm, 52.0)
	t.check(center != null, "une étendue d'eau pour virer au large")
	if center == null:
		t._stop_game()
		return
	var r := _raft(vm, 7, house(), center + Vector3(20.0, 0, 0))
	r.driver_peer = 4242
	game.receive_vehicle_placed(r.state(), {"kind": VehicleSave.KIND_RAFT, "owner_name": "Essai"})
	var raft: Raft = game.rafts[7]
	raft.set_structure(BlockStructure.from_blocks(house()), 1)
	var size := func() -> float:
		var mi: MeshInstance3D = raft._seen[0]
		return mi.mesh.get_aabb().size.x
	t.check(not raft.is_drawn() and size.call() < 4.0, "agrandi : le dessin se calcule à côté, l'ancien reste à l'écran")
	for i in 120:
		if not raft.is_drawn():
			await t.physics_frame
	t.check(raft.is_drawn() and size.call() > 9.0 and raft.structure.get_block_count() == raft.shape.cells.size(), "puis la maison est là (%.1f)" % size.call())
	var drawings := {}
	for i in 60: # un bloc changé à chaque image, plus vite que le dessin ne se calcule
		raft.set_structure(BlockStructure.from_blocks(house()), 1)
		await t.process_frame
		drawings[raft._seen[0].get_instance_id()] = true
	t.check(drawings.size() > 2, "en bâtissant sans s'arrêter, on voit ce qu'on bâtit (%d dessins)" % drawings.size())
	for i in 120:
		if not raft.is_drawn():
			await t.physics_frame
	r.max_speed = FAST
	t.check(raft.find_children("*", "CollisionShape3D", true, false).size() <= 32, "grandes boîtes à bord")
	# De quoi prendre sa vitesse, sans passager.
	for i in 260:
		vm.set_input(4242, 1.0, 1.0, Time.get_ticks_msec())
		await t.physics_frame
	t.check(r.speed > FAST - 0.01 and absf(raft._spin) > 0.3, "%.0f blocs/s en virant (%.2f rad/s)" % [r.speed, raft._spin])
	var ripple := Vector2(INF, 0.0)
	for i in 90:
		vm.set_input(4242, 1.0, 1.0, Time.get_ticks_msec())
		await t.physics_frame
		var v := raft.velocity_at(raft.global_position).length()
		ripple = Vector2(minf(ripple.x, v), maxf(ripple.y, v))
	t.check(ripple.x > FAST * 0.75 and ripple.y < FAST * 1.25, "affiché sans à-coups : de %.1f à %.1f blocs/s" % [ripple.x, ripple.y])
	var inside := Vector3(0.0, 1.0, -2.5) # milieu de la cabane (cases 0 à 2, -2 à 0)
	var places := {"sur le pont": Vector3(-3.5, 1.0, 1.5), "dans la cabane": inside,
		"dedans, contre le mur de gauche": Vector3(-1.2, 1.0, -2.5), "dedans, contre le mur de droite": Vector3(1.2, 1.0, -2.5),
		"dedans, contre le mur de l'arrière": Vector3(-0.8, 1.0, -1.3), "dehors, contre l'avant de la cabane": Vector3(0.0, 1.0, -5.3),
		"dehors, contre le côté de la cabane": Vector3(2.8, 1.0, -2.5), "sur le toit": Vector3(0.0, 6.0, -2.5)}
	for place: String in places:
		var local: Vector3 = places[place]
		await _board(player, raft, r, local)
		var still := await _ride(player, raft, r, 60, [])
		t.check(still["drift"] < 0.03 and still["aboard"], "debout %s : il ne glisse pas (%s)" % [place, still])
		var jump := await _ride(player, raft, r, 90, ["jump"])
		t.check(jump["top"] > 0.9 and jump["drift"] < 0.5 and jump["aboard"], "il saute %s et retombe à sa place (%s)" % [place, jump])
	# Marcher contre un mur, puis en sautant : on ne passe pas au travers, on
	# n'est pas éjecté. Cap du regard : vers le mur, dans le repère du radeau.
	for wall: Array in [["de gauche", inside, PI / 2, AABB(Vector3(-1.5, 0.9, -4.0), Vector3(3.0, 3.0, 3.0))],
			["de l'avant", inside, 0.0, AABB(Vector3(-1.5, 0.9, -4.0), Vector3(3.0, 3.0, 3.0))],
			["de droite, de dehors", Vector3(3.6, 1.0, -2.5), PI / 2, AABB(Vector3(2.5, 0.9, -6.2), Vector3(2.0, 3.0, 12.4))]]:
		for keys: Array in [["move_forward"], ["move_forward", "jump"]]:
			await _board(player, raft, r, wall[1])
			var push := await _ride(player, raft, r, 75, keys, wall[2], wall[3])
			t.check(push["inside"] and push["aboard"], "%s contre le mur %s : il le garde (%s)" % ["sautant" if keys.size() > 1 else "marchant", wall[0], push])
	# Marcher le long du pont : la même allure qu'à terre.
	await _board(player, raft, r, Vector3(-3.5, 1.0, 2.5))
	var before := raft.global_transform.affine_inverse() * player.global_position
	await _ride(player, raft, r, 60, ["move_forward"], 0.0)
	var walked := before - raft.global_transform.affine_inverse() * player.global_position
	t.check(absf(walked.z - WS.PLAYER_WALK_SPEED) < 0.6 and absf(walked.x) < 0.5, "il marche vers l'avant à son pas : %.1f blocs en 1 s" % walked.z)
	player.flying = false
	vm.rafts.clear()
	t._stop_game()
	t._cleanup_test_world()


## Met le Passeur debout à bord, à `local`, et le laisse s'y poser.
func _board(player: Player, raft: Raft, r: VehicleManager.RaftData, local: Vector3) -> void:
	player.flying = false
	t._teleport(player, raft.global_transform * (local + Vector3(0, 0.05, 0)))
	for i in 12:
		r.last_input_ms = Time.get_ticks_msec()
		r.throttle = 1.0
		r.turn = 1.0
		await t.physics_frame


## `frames` pas de physique à bord, touches `keys` tenues, regard tourné vers `yaw`
## (repère du radeau) : écart final avec sa place, plus grande hauteur, s'il est
## resté à bord pour le serveur et pour lui, et dans `room`.
func _ride(player: Player, raft: Raft, r: VehicleManager.RaftData, frames: int, keys: Array, yaw := NAN, room := AABB()) -> Dictionary:
	var start := raft.global_transform.affine_inverse() * player.global_position
	var out := {"drift": 0.0, "top": 0.0, "aboard": true, "inside": true}
	for key: String in keys:
		Input.action_press(key)
	for i in frames:
		if i == frames - 45: # le temps de retomber
			for key: String in keys:
				if key == "jump":
					Input.action_release(key)
		r.last_input_ms = Time.get_ticks_msec()
		r.throttle = 1.0
		r.turn = 1.0
		if not is_nan(yaw):
			player.rotation.y = raft.global_rotation.y + yaw
		await t.physics_frame
		var local := raft.global_transform.affine_inverse() * player.global_position
		out["top"] = maxf(out["top"], local.y - start.y)
		out["aboard"] = out["aboard"] and player.raft_under() == raft and t._game.server.get_player(WS.SERVER_PEER_ID).raft_id == raft.raft_id
		out["inside"] = out["inside"] and (room.size == Vector3.ZERO or room.has_point(local))
	for key: String in keys:
		Input.action_release(key)
	out["drift"] = snappedf((raft.global_transform.affine_inverse() * player.global_position).distance_to(start), 0.001)
	return out


## Centre d'une étendue d'eau libre de rayon `radius`, ou null.
static func open_sea(vm: VehicleManager, radius: float) -> Variant:
	for x in range(64, WS.WORLD_SIZE - 64, 32):
		for z in range(64, WS.WORLD_SIZE - 64, 32):
			var free := true
			for ring in range(int(radius), -1, -8):
				for k in 16:
					var p := Vector2(x, z) + Vector2.from_angle(k * TAU / 16.0) * ring
					free = free and vm.waters.column(floori(p.x), floori(p.y)) == RaftWaters.OPEN
				if not free:
					break
			if free:
				return Vector3(x, Raft.float_height(), z)
	return null
