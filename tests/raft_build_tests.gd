extends RefCounted
## Tests de ce qui se bâtit à bord d'un radeau (jalon 11, étape a2), appelés par
## tests/run_tests.gd dont ils emploient les outils (`t`), et par son frère
## tests/vehicle_tests.gd (`v` : mer d'essai, maison). Mêmes options : --only=radeau.

const P := Blocks.PLANKS
const VEHICLES := WorldSave.VEHICLES_FILE
const RAFTS := WorldSave.RAFTS_FILE

var t: Object
var v: Object


func _init(tests: Object) -> void:
	t = tests
	v = load("res://tests/vehicle_tests.gd").new(tests)


func run() -> void:
	t._test("radeau bâti : deux fichiers réunis, un seul abîmé, une version plus récente ou plus ancienne", _test_vehicle_save_matrix)
	t._test("radeau bâti : blocs, véhicules et champs inconnus réécrits à l'identique", _test_vehicle_save_unknown)
	t._test("radeau bâti : de l'octet au radeau, et retour", _test_raft_bytes)
	t._test("radeau bâti : qui a le droit (équipage, zones, portée)", _test_raft_build_rights)
	t._test("radeau bâti : ce qui se pose à bord, à terre, ou nulle part ailleurs", _test_raft_aboard_only)
	t._test("radeau bâti : le sac, les douze planches, l'eau, la rive, le voisin, la barre", _test_raft_inventory)
	t._test("radeau bâti : 3 000 gestes au hasard, rien ne se perd ni ne se détache", _test_raft_nothing_lost)
	t._test("radeau bâti : l'appeler quand il a grandi, ou qu'un ami est à bord", _test_raft_recall)
	await t._test_async("radeau bâti en partie : viser, prolonger le pont, bâtir, rouvrir le monde", _test_raft_play)
	await t._test_async("radeau bâti en partie, en cubes : pareil", _test_raft_play.bind(false))


# --- Sauvegardes ----------------------------------------------------------------------

func _file(name: String) -> String:
	return WorldSave.world_dir(t.TEST_WORLD).path_join(name)


func _text(name: String) -> String:
	return FileAccess.get_file_as_string(_file(name))


func _json(name: String) -> Variant:
	return SaveData.as_read(JSON.parse_string(_text(name)))


## Ouvre un monde neuf où l'on a mis ces deux fichiers (null : absent).
func _open(rafts: Variant, vehicles: Variant) -> GameServer:
	t._cleanup_test_world()
	WorldSave.load_or_create(t.TEST_WORLD, t.TEST_SEED)
	if rafts != null:
		t._ws_store_file(rafts, RAFTS)
	if vehicles != null:
		t._ws_store_file(vehicles, VEHICLES)
	return t._start_server_only()


func _reopen() -> GameServer:
	t._stop_server_only()
	return t._start_server_only()


## Entrée de vehicles.json pour ces blocs, comme le jeu l'écrit.
static func _entry(id: int, owner: String, cells: Dictionary, at := Vector3(1000, 63.65, 1000)) -> Dictionary:
	var d := {"kind": VehicleSave.KIND_RAFT, "id": id, "owner_key": Nickname.key_of(owner) if owner != "" else "", "owner_name": owner,
		"position": [at.x, at.y, at.z], "yaw": 0.5}
	d.merge(VehicleSave.new().write_cells(cells))
	return d


static func _vehicles(entries: Array) -> String:
	return JSON.stringify({"format": 1, "vehicles": entries}, "\t", true, true)


static func _rafts(entries: Array) -> String:
	return JSON.stringify(entries.map(func(e: Dictionary) -> Dictionary:
		return {"id": e["id"], "owner_key": e["owner_key"], "owner_name": e["owner_name"], "position": e["position"], "yaw": e["yaw"]}))


func _test_vehicle_save_matrix() -> void:
	var house: Dictionary = v.house()
	var original := RaftShape.original().cells
	var tom := _entry(3, "Tom", house, Vector3(900, 63.65, 900))
	var moved := tom.duplicate(true)
	moved["position"] = [1200.5, 63.65, 1100.25]
	moved["yaw"] = -1.0
	# Monde d'avant ce jalon : le pont d'origine, et vehicles.json naît.
	var server := _open(_rafts([tom]), null)
	var r := server.vehicles.get_raft(3)
	t.check(r != null and r.shape == RaftShape.original() and r.revision == 0 and not server._vehicles_unreadable, "sans vehicles.json : le pont d'origine")
	server = _reopen()
	var written: Dictionary = _json(VEHICLES)
	t.check(written["format"] == 1 and written["vehicles"].size() == 1 and written["vehicles"][0]["palette"] == ["waystone:planks"]
		and written["vehicles"][0]["cells"].size() == 12 and written["vehicles"][0]["kind"] == "waystone:raft",
		"vehicles.json écrit : 12 planches")
	t.check(server.vehicles.get_raft(3).shape.cells == original, "relu : pareil")
	t._stop_server_only()
	# Les deux : sa place de rafts.json, ses blocs de vehicles.json.
	server = _open(_rafts([moved]), _vehicles([tom]))
	r = server.vehicles.get_raft(3)
	t.check(r.shape.cells == house and r.structure.get_blocks() == house and is_equal_approx(r.position.x, 1200.5) and is_equal_approx(r.yaw, -1.0),
		"les deux fichiers : la maison, là où rafts.json la dit")
	server = _reopen()
	var once := _text(VEHICLES)
	var old_file: Variant = _json(RAFTS)
	server = _reopen()
	t.check(server.vehicles.get_raft(3).shape.cells == house and _text(VEHICLES) == once and _json(RAFTS) == old_file, "deux ouvertures de plus : les mêmes octets")
	t.check(old_file is Array and old_file[0].keys().size() == 5 and old_file[0]["id"] == 3, "rafts.json garde son format d'avant (%s)" % [old_file])
	t._stop_server_only()
	# Une version plus ancienne a joué : elle ne connaît que rafts.json, l'a déplacé,
	# puis refait (autre numéro, le sien pris par un autre).
	var renumbered := moved.duplicate(true)
	renumbered["id"] = 8
	var ana := _entry(3, "Ana", original, Vector3(700, 63.65, 700))
	server = _open(_rafts([ana, renumbered]), _vehicles([tom]))
	t.check(server.vehicles.get_raft(8).shape.cells == house and server.vehicles.get_raft(3).shape.cells == original
		and server.vehicles.rafts.size() == 2, "renuméroté par une version plus ancienne : la maison suit son propriétaire")
	t._stop_server_only()
	# vehicles.json seul.
	server = _open(null, _vehicles([tom]))
	r = server.vehicles.get_raft(3)
	t.check(r != null and r.shape.cells == house and is_equal_approx(r.position.x, 900.0) and r.owner_name == "Tom", "vehicles.json seul : le radeau entier")
	t._stop_server_only()
	t.check((_json(RAFTS) as Array).size() == 1, "rafts.json complété à la sauvegarde")
	# Son numéro est celui d'un autre radeau.
	server = _open(_rafts([ana]), _vehicles([tom]))
	r = server.vehicles.raft_of_owner(Nickname.key_of("Tom"))
	t.check(server.vehicles.get_raft(3).owner_key == Nickname.key_of("Ana") and r != null and r.id != 3 and r.shape.cells == house, "numéro déjà pris : il en reçoit un autre")
	t._stop_server_only()
	# rafts.json illisible : tout vient de vehicles.json, et l'on garde l'autre tel quel.
	server = _open("[{\"id\": 3, \"own", _vehicles([tom]))
	r = server.vehicles.get_raft(3)
	t.check(r != null and r.shape.cells == house and server._rafts_unreadable and not server._vehicles_unreadable, "rafts.json illisible : les radeaux de vehicles.json")
	server = _reopen()
	t.check(server.vehicles.get_raft(3).shape.cells == house and _text(RAFTS) == "[{\"id\": 3, \"own", "encore là la fois d'après, rafts.json à l'octet près")
	t._stop_server_only()
	# vehicles.json illisible, d'une autre forme, ou d'un format plus récent.
	for bad: String in ["{\"format\": 1, \"vehi", "[]", "{\"format\": 1, \"vehicles\": {}}", "{\"format\": 2, \"vehicles\": []}", "{\"vehicles\": []}"]:
		server = _open(_rafts([tom]), bad)
		r = server.vehicles.get_raft(3)
		t.check(r != null and r.shape == RaftShape.original() and server._vehicles_unreadable, "vehicles.json « %s » : le pont d'origine" % bad)
		var p := ServerPlayer.new(5, "Tom", "")
		p.position = r.position + Vector3(0, 1, 0)
		p.set_raft_position(3, Vector3(0, 1, 0))
		p.inventory.add(P, 5)
		server.players[5] = p
		var log: Object = t._give_stub_game(server)
		var why := server.handle_raft_place(5, 3, Vector3i(-1, 0, 0), P)
		var told: Array = v._messages(log)
		t.check(why == server.BUILD_UNREAD and p.inventory.get_count(P) == 5 and told.size() == 1 and "gardé tel quel" in told[0],
			"on n'y bâtit pas, et on le dit (%s)" % [told])
		t._drop_stub_game(server)
		server.players.clear()
		server.save_all()
		t._stop_server_only()
		t.check(_text(VEHICLES) == bad and _text(VEHICLES + ".corrompu") == bad and (_json(RAFTS) as Array).size() == 1,
			"à l'octet près, avec sa copie ; rafts.json, lui, est écrit")
	# Les deux illisibles : rien, et rien de réécrit ; un radeau appelé là n'est pas gardé.
	server = _open("abîmé", "abîmé aussi")
	var swimmer := ServerPlayer.new(6, "Ana", "")
	swimmer.position = server.vehicles.find_open_water(server.spawn_point, 5.0)
	server.players[6] = swimmer
	var calls: Object = t._give_stub_game(server)
	t.check(server.vehicles.rafts.is_empty() and server.handle_summon_raft(6, swimmer.position, 0.0) == "", "les deux illisibles : aucun radeau ; on peut en appeler un")
	var said: Array = v._messages(calls)
	t.check(said.size() == 1 and "copie est gardée" in said[0], "on dit qu'il ne sera pas gardé (%s)" % [said])
	t._drop_stub_game(server)
	server.players.clear()
	t._stop_server_only()
	t.check(_text(RAFTS) == "abîmé" and _text(VEHICLES) == "abîmé aussi", "aucun des deux n'est réécrit")
	# Plus la place : quelqu'un a bâti une île sous lui. Il reste là, entier.
	server = _open(_rafts([tom]), _vehicles([tom]))
	r = server.vehicles.get_raft(3)
	r.position = server.spawn_point
	server.save_all()
	server = _reopen()
	r = server.vehicles.get_raft(3)
	t.check(r.shape.cells == house and Vector2(r.position.x - server.spawn_point.x, r.position.z - server.spawn_point.z).length() < 0.1 and not server.vehicles.can_float_at(r.position, r.yaw, r.shape),
		"plus la place : chargé quand même, là où il est")
	t._stop_server_only()
	t._cleanup_test_world()


func _test_vehicle_save_unknown() -> void:
	var house: Dictionary = v.house()
	# Un bloc d'un pack, que la table du monde connaît, et un autre qu'elle ignore.
	var tom := _entry(3, "Tom", house)
	tom["palette"].append_array(["pack:lampion", "pack:hamac"])
	var lamp: int = tom["palette"].find("pack:lampion")
	tom["cells"].append_array([[5, 1, 7, lamp], [5, 1, 6, lamp + 1], [4, 1, 7, lamp]])
	tom["pack:flag"] = {"colour": "ocre", "at": [1, 2.5, 3]}
	var others: Array = [
		{"kind": "waystone:balloon", "id": 12, "owner_key": "tom", "cells": "?", "height": 88.5}, # une autre sorte
		{"kind": 7}, "radeau", null,
		_entry(9, "", house), # sans propriétaire
	]
	var broken: Array = []
	for change: Callable in [
			func(d: Dictionary) -> void: d.erase("palette"),
			func(d: Dictionary) -> void: d["cells"] = "beaucoup",
			func(d: Dictionary) -> void: d["cells"].append([0, 0, 0, 0]), # deux blocs au même endroit
			func(d: Dictionary) -> void: d["cells"].append([1, "haut", 2, 0]),
			func(d: Dictionary) -> void: d["cells"].append([0, 1, 0, 99]), # hors de la palette
			func(d: Dictionary) -> void: d["cells"].append([6, 0, 0, 0]), # hors de la grille d'aujourd'hui
			func(d: Dictionary) -> void: d["cells"].append([3, 4, 6, 0]), # en l'air
			func(d: Dictionary) -> void: d["cells"] = d["cells"].filter(func(c: Array) -> bool: return c.slice(0, 3) != [1, 0, 1]), # une planche d'origine en moins
			func(d: Dictionary) -> void: d["palette"][0] = "waystone:air"]:
		var i := broken.size()
		var d := _entry(20 + i, "Abime%d" % i, house if i != 2 else RaftShape.original().cells)
		change.call(d)
		broken.append(d)
	var data := {"format": 1, "vehicles": [tom] + broken + others, "pack:wind": [1, 2]}
	var text := JSON.stringify(data, "\t", true, true)
	var vm := VehicleManager.new(null)
	vm.load_save([])
	vm.load_vehicles(JSON.parse_string(text), {"pack:lampion": 1500})
	var r := vm.get_raft(3)
	t.check(r != null and r.shape.cells.size() == house.size() + 3 and r.structure.get_raw_block(Vector3i(5, 1, 7)) == 1500
		and r.structure.get_block(Vector3i(5, 1, 7)) == Blocks.UNKNOWN, "bloc d'un pack absent : son numéro d'origine gardé, montré en caisse")
	var hammock := r.structure.get_raw_block(Vector3i(5, 1, 6))
	t.check(not Blocks.is_valid(hammock) and hammock != 1500 and vm.unknown_block_name(hammock) == "pack:hamac", "un autre, inconnu du monde : un numéro à lui (%d)" % hammock)
	for i in broken.size():
		var b := vm.get_raft(20 + i)
		t.check(b != null and b.shape == RaftShape.original() and not b.unread.is_empty(), "entrée abîmée n° %d : son radeau n'a que son pont" % i)
	t.check(vm.rafts.size() == 1 + broken.size() and vm._next_id == 20 + broken.size(), "aucun numéro gardé ne ressert (%d)" % vm._next_id)
	var out := vm.vehicles_to_save()
	var kept: Array = SaveData.as_read(JSON.parse_string(JSON.stringify(broken + others, "", true, true)))
	var expected := {"format": 1, "vehicles": [out["vehicles"][0]] + kept, "pack:wind": [1, 2]}
	t.check(JSON.stringify(out, "\t", true, true) == JSON.stringify(expected, "\t", true, true), "tout ce qui ne se lit pas est réécrit à l'identique, dans l'ordre")
	var mine: Dictionary = out["vehicles"][0]
	t.check(mine["pack:flag"] == tom["pack:flag"] and _cells_by_name(mine) == _cells_by_name(tom), "le radeau lu : les mêmes blocs aux mêmes places, ses champs inconnus aussi")
	var again := VehicleManager.new(null)
	again.load_vehicles(JSON.parse_string(JSON.stringify(out, "\t", true, true)), {"pack:lampion": 1500})
	t.check(JSON.stringify(again.vehicles_to_save()) == JSON.stringify(out), "relu et réécrit : pareil")
	# Le jeu qui connaît ces blocs les retrouvera : rien n'a été remplacé par « inconnu ».
	t.check(not JSON.stringify(out).contains("waystone:unknown"), "jamais « bloc inconnu » dans le fichier")


## Blocs d'une entrée de vehicles.json : case -> clé.
static func _cells_by_name(entry: Dictionary) -> Dictionary:
	var out := {}
	for c: Array in entry["cells"]:
		out[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = entry["palette"][int(c[3])]
	return out


func _test_raft_bytes() -> void:
	var cells: Dictionary = v.comb()
	cells[RaftShape.original().cells.keys()[0]] = WS.BLOCK_ID_MAX
	cells[Vector3i(-3, 0, -4)] = 1500
	var bytes := BlockStructure.from_blocks(cells).to_bytes()
	t.check(BlockStructure.from_bytes(bytes).get_blocks() == cells and bytes.size() == cells.size() * 5 and bytes.size() <= 1200,
		"%d blocs en %d octets, ids d'origine compris" % [cells.size(), bytes.size()])
	bytes.resize(bytes.size() - 2)
	t.check(BlockStructure.from_bytes(bytes).get_block_count() == cells.size() - 1 and BlockStructure.from_bytes(PackedByteArray()).get_block_count() == 0,
		"coupé : les blocs entiers seulement")


# --- Bâtir, chez le serveur -------------------------------------------------------------

## Serveur seul, une mer sans rien autour, et le radeau n° 1 de Tom au large.
func _sea(cells := {}) -> Array:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	server.vehicles.waters = v.Sea.new()
	var r: VehicleManager.RaftData = v._raft(server.vehicles, 1, cells, v.OFFING)
	r.owner_key = Nickname.key_of("Tom")
	r.owner_name = "Tom"
	r.driver_peer = 0
	return [server, r, t._give_stub_game(server)]


## Quelqu'un debout à bord, à `local`, avec de quoi bâtir.
func _sailor(server: GameServer, peer: int, nick: String, local := Vector3(0, 1, -1), planks := 50) -> ServerPlayer:
	var p := ServerPlayer.new(peer, nick, "")
	var r := server.vehicles.get_raft(1)
	p.position = Raft.transform_at(r.position, r.yaw) * local
	p.set_raft_position(1, local)
	p.inventory.add(P, planks)
	server.players[peer] = p
	return p


func _close(server: GameServer) -> void:
	t._drop_stub_game(server)
	server.players.clear()
	server.vehicles.rafts.clear()
	t._stop_server_only()
	t._cleanup_test_world()


func _test_raft_build_rights() -> void:
	var all := _sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var tom := _sailor(server, 5, "Tom")
	var lea := _sailor(server, 6, "Léa", Vector3(1, 1, 0))
	var max_ := _sailor(server, 7, "Max", Vector3(-1, 1, 0))
	t.check(server.handle_raft_place(5, 1, Vector3i(-1, 0, 0), P) == "" and r.structure.get_block(Vector3i(-1, 0, 0)) == P, "le propriétaire bâtit")
	log.take()
	var refusal := server.handle_raft_place(6, 1, Vector3i(-1, 0, 1), P)
	var told: Array = v._messages(log)
	t.check(refusal == RaftShape.NOT_CREW % ["Tom", "Tom"] and lea.inventory.get_count(P) == 50 and told.size() == 1 and "invités de ses bases" in told[0],
		"une visiteuse ne bâtit pas, et sait pourquoi (%s)" % [told])
	t.check(server.handle_raft_break(7, 1, Vector3i(-1, 0, 0)) == refusal and r.shape.cells.size() == 13 and max_.inventory.get_count(P) == 50, "ni ne prend")
	# Invitée d'une des bases de Tom : de l'équipage, partout ; d'une base de Max : non.
	var base := server.bases.create(tom, Vector3i(400, 70, 400))
	var other := server.bases.create(max_, Vector3i(500, 70, 500))
	server.bases.set_guest(max_, other.id, "Léa", true)
	t.check(server.handle_raft_place(6, 1, Vector3i(-1, 0, 1), P) == refusal, "invitée de quelqu'un d'autre : toujours pas")
	server.bases.set_guest(tom, base.id, "Léa", true)
	t.check(server.handle_raft_place(6, 1, Vector3i(-1, 0, 1), P) == "" and server.handle_raft_break(6, 1, Vector3i(-1, 0, 0)) == ""
		and lea.inventory.get_count(P) == 50, "invitée de Tom : elle pose et elle prend")
	server.bases.set_guest(tom, base.id, "Léa", false)
	t.check(server.handle_raft_break(6, 1, Vector3i(-1, 0, 1)) == refusal, "invitation retirée : plus maintenant")
	# Chez un autre : la case est au-dessus de sa zone. Et près d'une pierre de chemin.
	r.position = Vector3(500, r.position.y, 500)
	log.take()
	var kept := server.handle_raft_place(5, 1, Vector3i(-1, 0, 0), P)
	var why: Array = log.take().filter(func(c: Dictionary) -> bool: return c["method"] == "receive_message").map(func(c: Dictionary) -> String: return c["args"][0])
	t.check(kept.begins_with("tu es chez Max") and server.handle_raft_break(5, 1, Vector3i(-1, 0, 1)) == kept and why == [GameServer.refusal_text(kept)],
		"amarré dans la base d'un autre : on n'y touche pas, et c'est dit comme à terre (%s)" % [why])
	var stones := server.waystone_keeper.state.stones
	var stone: Waystones.Stone = stones.values()[0]
	r.position = Vector3(stone.pos.x + 0.5, r.position.y, stone.pos.z + 0.5)
	var near := server.waystone_keeper.build_refusal(Vector3i(stone.pos.x, WS.SEA_LEVEL - 1, stone.pos.z))
	t.check(near == "" or server.handle_raft_place(5, 1, Vector3i(-1, 0, 2), P) == near, "près d'une pierre de chemin : son refus (« %s »)" % near)
	r.position = v.OFFING + Vector3(0, r.position.y, 0)
	# Portée, dans le repère du radeau : à bord, sa position dans le monde peut être en retard.
	tom.position += Vector3(5, 0, 5)
	t.check(server.handle_raft_place(5, 1, Vector3i(-1, 0, 0), P) == "", "à bord d'un radeau qui avance : le retard ne compte pas")
	tom.set_raft_position(0, Vector3.ZERO)
	tom.position = r.position + Vector3(12, 1, 0)
	t.check(server.handle_raft_break(5, 1, Vector3i(-1, 0, 0)) == "trop loin", "à la nage, trop loin")
	tom.position = r.position + Vector3(-5, 0, 0)
	t.check(server.handle_raft_break(5, 1, Vector3i(-1, 0, 0)) == "", "à la nage, tout près : on peut")
	r.yaw = PI / 2.0
	tom.position = Raft.transform_at(r.position, r.yaw) * Vector3(-5, 0, 0)
	t.check(server.handle_raft_place(5, 1, Vector3i(-1, 0, 0), P) == "" and r.structure.get_block(Vector3i(-1, 0, 0)) == P, "le radeau a tourné : la même case")
	t.check(server.handle_raft_place(5, 44, Vector3i(-1, 0, 0), P) == "radeau inconnu" and server.handle_raft_place(99, 1, Vector3i(-1, 0, 0), P) == "joueur inconnu"
		and server.handle_raft_break(99, 1, Vector3i(-1, 0, 0)) == "joueur inconnu", "radeau ou joueur inconnu")
	t.check(server.handle_raft_place(5, 1, Vector3i(1 << 30, -9, 1 << 30), P) == "trop loin", "une case absurde : trop loin")
	_close(server)


func _test_raft_aboard_only() -> void:
	t.check(Blocks.DEFS.all(func(d: Dictionary) -> bool: return Blocks.ABOARD.has(d.get("aboard", Blocks.ABOARD_BOTH))), "réglage « aboard » : une des trois valeurs")
	var never := range(Blocks.COUNT).filter(func(id: int) -> bool: return not Blocks.goes_aboard(id))
	var only := range(Blocks.COUNT).filter(func(id: int) -> bool: return not Blocks.goes_ashore(id))
	t.check(never == [Blocks.TOTEM, Blocks.WAYSTONE_FOOT, Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT, Blocks.MOTHER_DORMANT, Blocks.MOTHER_LIT, Blocks.PASSAGE_STONE]
		and only == [Blocks.SAIL], "jamais à bord : ce qui tient à un lieu ; à bord seulement : la voile (%s, %s)" % [never, only])
	t.check(not Blocks.goes_aboard(1500) and not Blocks.goes_ashore(-1), "bloc inconnu : nulle part")
	var all := _sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var tom := _sailor(server, 5, "Tom")
	all[2].take()
	for id: int in never:
		t.check(server.handle_raft_place(5, 1, Vector3i(0, 1, 0), id) == "« %s » se pose à terre, pas à bord" % Blocks.get_display_name(id), "refusé à bord : %s" % Blocks.get_display_name(id))
	t.check(v._messages(all[2]).size() == never.size() and r.shape.cells.size() == 12, "chaque refus est dit ; rien n'a bougé")
	for id: int in [Blocks.AIR, Blocks.WATER, Blocks.UNKNOWN, 1500, -3]:
		t.check(server.handle_raft_place(5, 1, Vector3i(0, 1, 0), id) == "bloc non posable", "ni l'air, ni l'eau, ni un bloc inconnu (%d)" % id)
	t.check(server.handle_raft_place(5, 1, Vector3i(0, 1, 0), Blocks.STONE) == "pas dans l'inventaire", "ni ce qu'on n'a pas")
	# Tout ce qu'un joueur peut avoir se pose à bord et se reprend, sauf ce qui tient à un
	# lieu : la pierre de passage, refusée plus haut.
	var kept := true
	for id: int in Blocks.PLACEABLE.filter(Blocks.goes_aboard):
		tom.inventory.add(id)
		var had := tom.inventory.get_count(id)
		kept = kept and server.handle_raft_place(5, 1, Vector3i(0, 1, 0), id) == "" and tom.inventory.get_count(id) == had - 1 \
			and server.handle_raft_break(5, 1, Vector3i(0, 1, 0)) == "" and tom.inventory.get_count(Blocks.drop_of(id)) >= 1
	t.check(kept and r.shape.cells == RaftShape.original().cells, "chaque bloc du sac se pose à bord et se reprend")
	_close(server)


func _test_raft_inventory() -> void:
	var all := _sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var vm := server.vehicles
	var tom := _sailor(server, 5, "Tom", Vector3(0, 1, -1), 3)
	log.take()
	var why := func(refusal: String) -> bool: return tom.inventory.get_count(P) == 3 and r.revision == 0 and refusal != ""
	for x in WS.RAFT_WIDTH:
		for z in WS.RAFT_LENGTH:
			why.call(server.handle_raft_break(5, 1, Vector3i(x, 0, z)))
	t.check(r.shape.is_default and tom.inventory.get_count(P) == 3 and v._messages(log).size() == 12, "les douze planches d'origine ne se prennent pas")
	t.check(why.call(server.handle_raft_place(5, 1, Vector3i(0, 0, 0), P)) and why.call(server.handle_raft_place(5, 1, Vector3i(0, 3, 0), P))
		and why.call(server.handle_raft_place(5, 1, Vector3i(-2, 0, 0), P)), "case prise, en l'air, ou sans pont voisin : non")
	t.check(server.handle_raft_place(5, 1, Vector3i(1, 1, 3), P) == "c'est la place de la barre", "ni sur la place du barreur")
	t.check(server.handle_raft_place(5, 1, Vector3i(1, 1, 1), P) == "un joueur est là", "ni dans un joueur")
	# Un joueur à la nage, vu par sa position dans le monde.
	tom.set_raft_position(1, Vector3(0, 1, 1.4))
	var swimmer := ServerPlayer.new(8, "Zoé", "")
	swimmer.position = r.position + Vector3(-2.0, -0.5, 0.5)
	server.players[8] = swimmer
	t.check(server.handle_raft_place(5, 1, Vector3i(-1, 0, 2), P) == "un joueur est là", "ni sur quelqu'un qui nage")
	server.players.erase(8)
	# Une rive, un rocher, un arbre ; et l'autre côté reste permis.
	var sea: RaftWaters = vm.waters
	var beside := Vector2i(floori(r.position.x - 2.0), floori(r.position.z - 1.5))
	sea.put(beside, 0)
	t.check(server.handle_raft_place(5, 1, Vector3i(-1, 0, 0), P) == "il faut de l'eau dessous", "pas de pont sur la rive")
	t.check(server.handle_raft_place(5, 1, Vector3i(3, 0, 0), P) == "" and tom.inventory.get_count(P) == 2, "de l'autre côté, si")
	sea.put(Vector2i(floori(r.position.x - 1.2), floori(r.position.z - 1.5)), 2)
	t.check(server.handle_raft_place(5, 1, Vector3i(0, 1, 0), P) == "le terrain gêne ici", "une branche au-dessus : le bloc n'y entre pas")
	sea.rocks = {}
	sea._known.clear()
	# Un autre radeau, tout près.
	var other: VehicleManager.RaftData = v._raft(vm, 2, {}, r.position + Vector3(5.2, 0, 0))
	t.check(server.handle_raft_place(5, 1, Vector3i(4, 0, 0), P) == "trop près d'un autre radeau" and server.handle_raft_place(5, 1, Vector3i(-1, 0, 0), P) == "", "pas contre la coque d'un autre")
	vm.rafts.erase(other.id)
	# À la barre : ni l'allonger, ni la raccourcir dans l'axe.
	r.driver_peer = 77
	t.check(server.handle_raft_place(5, 1, Vector3i(1, 0, 4), P) == "la barre est tenue" and server.handle_raft_place(5, 1, Vector3i(0, 0, 4), P) == "", "la barre est tenue : sa place ne bouge pas")
	r.driver_peer = 0
	t.check(tom.inventory.get_count(P) == 0 and server.handle_raft_place(5, 1, Vector3i(2, 0, 4), P) == "pas dans l'inventaire", "sac vide : plus rien à poser")
	# Rien ne se détache ; ce qui tient encore se prend.
	tom.inventory.add(P, 10)
	server.handle_raft_place(5, 1, Vector3i(-1, 1, 0), P)
	server.handle_raft_place(5, 1, Vector3i(-1, 2, 0), P)
	t.check(server.handle_raft_break(5, 1, Vector3i(-1, 1, 0)) == "d'autres blocs tiennent à celui-ci" and server.handle_raft_break(5, 1, Vector3i(-1, 2, 0)) == ""
		and server.handle_raft_break(5, 1, Vector3i(-1, 1, 0)) == "", "un poteau se défait par le haut")
	# Sac plein : le bloc serait perdu.
	tom.inventory.add(P, WS.STACK_MAX)
	var full := tom.inventory.get_count(P)
	t.check(not tom.inventory.can_add(P) and server.handle_raft_break(5, 1, Vector3i(-1, 0, 0)) == "inventaire plein" and r.shape.cells.has(Vector3i(-1, 0, 0))
		and tom.inventory.get_count(P) == full, "sac plein : le bloc reste à bord")
	# Un bloc d'un pack absent : gardé.
	r.structure.set_block(Vector3i(-1, 1, 0), 1500)
	vm.set_structure(r, r.structure)
	t.check(server.handle_raft_break(5, 1, Vector3i(-1, 1, 0)).begins_with("bloc inconnu") and r.structure.get_raw_block(Vector3i(-1, 1, 0)) == 1500, "un bloc inconnu ne se prend pas")
	# Ni baies ni outil : un feuillage de bord n'est pas d'origine.
	tom.inventory.add_item("waystone:axe")
	tom.inventory.add_item("waystone:pickaxe")
	tom.inventory.add(Blocks.LEAVES, 60)
	tom.inventory.add(Blocks.LOG, 5)
	var berries := tom.inventory.get_item("waystone:berries")
	for y in [1, 2, 3]:
		server.handle_raft_place(5, 1, Vector3i(0, y, 0), Blocks.LOG)
	for i in 40:
		server.handle_raft_place(5, 1, Vector3i(2, 1, 0), Blocks.LEAVES)
		server.handle_raft_break(5, 1, Vector3i(2, 1, 0))
	t.check(tom.inventory.get_item("waystone:berries") == berries and tom.inventory.get_count(Blocks.LEAVES) == 60, "40 feuillages posés et repris : aucune baie")
	t.check(server.handle_raft_break(5, 1, Vector3i(0, 3, 0)) == "" and r.shape.cells.has(Vector3i(0, 2, 0)) and tom.inventory.get_count(Blocks.LOG) == 3, "la hache n'emmène pas le mât")
	t.check(tom.journal.has(Journal.SAVOIR_FAIRE, Journal.EXTEND_RAFT) and not tom.journal.has(Journal.ETAPES, Journal.HOUSE_AFLOAT), "carnet : bâtir à bord")
	# 240 blocs, pas un de plus.
	var many: Dictionary = v.deck(Vector2i(-3, -4), Vector2i(9, 12))
	for y in [1, 2]:
		for x in range(-3, 6):
			for z in range(-4, 6):
				if many.size() < WS.RAFT_MAX_BLOCKS - 1 and Vector3i(x, y, z) != Vector3i(0, 1, 0):
					many[Vector3i(x, y, z)] = P
	vm.set_structure(r, BlockStructure.from_blocks(many))
	tom.set_raft_position(1, Vector3(0, 3, 0))
	tom.position = r.position + Vector3(0, 3, 0)
	t.check(many.size() == WS.RAFT_MAX_BLOCKS - 1 and server.handle_raft_place(5, 1, Vector3i(0, 3, 0), P) == ""
		and server.handle_raft_place(5, 1, Vector3i(0, 4, 0), P) == "le radeau est complet (%d blocs)" % WS.RAFT_MAX_BLOCKS, "240 blocs, pas un de plus")
	tom.set_raft_position(1, Vector3(0, 1, 1.4))
	tom.position = r.position + Vector3(0, 1, 1.4)
	# Carnet : la maison, chez quelqu'un qui n'y a posé que le dernier bloc.
	tom.journal.load_save({})
	var nearly: Dictionary = v.deck(Vector2i(-3, -4), Vector2i(3, 9))
	nearly.merge(RaftShape.original().cells)
	nearly.erase(Vector3i(-3, 0, -4))
	vm.set_structure(r, BlockStructure.from_blocks(nearly))
	var before := nearly.size() - 12
	while r.shape.cells.size() - 12 < WS.RAFT_HOUSE_BLOCKS - 1:
		nearly[Vector3i(3, 0, nearly.size() - before - 12)] = P
		vm.set_structure(r, BlockStructure.from_blocks(nearly))
	tom.inventory.remove(P, 5)
	t.check(server.handle_raft_place(5, 1, Vector3i(0, 1, 0), P) == "" and tom.journal.has(Journal.ETAPES, Journal.HOUSE_AFLOAT),
		"carnet : une maison sur l'eau au %d-ième bloc de plus" % (r.shape.cells.size() - 12))
	_close(server)


## Trois amis posent et prennent au hasard. À chaque geste : rien ne manque (sacs et
## radeau), rien ne se détache, et la copie d'un joueur qui n'a que les messages est
## la même que celle du serveur.
func _test_raft_nothing_lost() -> void:
	var all := _sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var ids: Array[int] = [P, Blocks.GLASS, Blocks.LEAVES, Blocks.LANTERN]
	var crew: Array[ServerPlayer] = []
	var tom := _sailor(server, 5, "Tom", Vector3(0, 1, -1), 0)
	var base := server.bases.create(tom, Vector3i(400, 70, 400))
	for nick: String in ["Léa", "Zoé"]:
		server.bases.set_guest(tom, base.id, nick, true)
	crew.assign([tom, _sailor(server, 6, "Léa", Vector3(1, 1, 0), 0), _sailor(server, 7, "Zoé", Vector3(-1, 1, 1), 0)])
	for p in crew:
		for id in ids:
			p.inventory.add(id, 30)
	var total := func(id: int) -> int:
		return r.shape.cells.values().count(id) + crew.reduce(func(n: int, p: ServerPlayer) -> int: return n + p.inventory.get_count(id), 0)
	var expected := ids.map(total)
	var copy := BlockStructure.from_blocks(r.structure.get_blocks())
	var copy_revision := r.revision
	log.take()
	var wrong := {"sacs": 0, "détaché": 0, "barreur": 0, "copie": 0, "révision": 0}
	var done := [0, 0]
	for i in 3000:
		var p := crew[rng.randi() % 3]
		var local := Vector3(rng.randf_range(-3, 4), 1.0, rng.randf_range(-4, 5))
		p.set_raft_position(1, local)
		p.position = r.position + local
		r.driver_peer = 99 if rng.randf() < 0.2 else 0
		var seat := r.shape.seat_cell
		var cells := r.shape.cells.keys()
		var cell: Vector3i = cells[rng.randi() % cells.size()]
		if rng.randf() < 0.55:
			done[0] += int(server.handle_raft_place(p.peer_id, 1, cell + RaftShape.SIDES[rng.randi() % 6], ids[rng.randi() % ids.size()]) == "")
		else:
			done[1] += int(server.handle_raft_break(p.peer_id, 1, cell) == "")
		for c: Array in t.RpcLog.of(log.take(), "receive_raft_block"):
			if c[0] == 7: # ce que reçoit Zoé
				wrong["révision"] += int(c[4 + 0] != copy_revision + 1) if c.size() == 5 else 1
				copy_revision = c[4]
				copy.set_block(c[2], c[3])
		wrong["sacs"] += int(ids.map(total) != expected)
		wrong["détaché"] += int(not RaftShape.holds_together(r.shape.cells) or RaftShape.original().cells.keys().any(func(c: Vector3i) -> bool: return not r.shape.cells.has(c)))
		wrong["barreur"] += int(r.driver_peer != 0 and r.shape.seat_cell != seat)
		wrong["copie"] += int(copy.get_blocks() != r.structure.get_blocks() or copy_revision != r.revision)
	t.check(wrong.values().max() == 0 and done[0] > 300 and done[1] > 200, "%d poses, %d prises : %s ; %d blocs à bord" % [done[0], done[1], wrong, r.shape.cells.size()])
	# Et la sauvegarde rend exactement cela.
	var cells_now := r.shape.cells.duplicate()
	var again := VehicleManager.new(null)
	again.load_vehicles(JSON.parse_string(JSON.stringify(server.vehicles.vehicles_to_save())))
	t.check(again.get_raft(1).shape.cells == cells_now, "sauvegardé puis relu : les mêmes blocs")
	_close(server)


func _test_raft_recall() -> void:
	var all := _sea(v.house())
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var vm := server.vehicles
	var tom := _sailor(server, 5, "Tom")
	tom.set_raft_position(0, Vector3.ZERO)
	tom.position = Vector3(1100, WS.SEA_LEVEL, 1100)
	# Une rive au nord-ouest, comme un coin de plage : le grand radeau n'y tient pas.
	var sea: RaftWaters = vm.waters
	for x in range(1080, 1110):
		for z in range(1080, 1110):
			if x < 1102 or z < 1102:
				sea.rocks[Vector2i(x, z)] = 0
	sea._known.clear()
	log.take()
	t.check(server.handle_summon_raft(5, Vector3(1104, 0, 1104), 0.0) == "" and vm.can_float_at(r.position, r.yaw, r.shape), "un grand radeau appelé dans une crique")
	var away := Vector2(r.position.x - 1104.0, r.position.z - 1104.0).length()
	var said: Array = t.RpcLog.of(log.take(), "receive_message")
	t.check(away > 0.5 and away <= WS.RAFT_SUMMON_SEARCH + 0.01 and said.size() == int(away > WS.RAFT_LENGTH) and (said.is_empty() or "un peu plus loin" in said[0][1]),
		"il se pose à %.1f blocs de là, et on le dit si c'est loin (%s)" % [away, said])
	t.check(r.shape.cells == v.house(), "entier")
	for x in range(1040, 1170):
		for z in range(1040, 1170):
			sea.rocks[Vector2i(x, z)] = 0 if absi(x - 1104) + absi(z - 1104) > 6 else RaftWaters.OPEN
	sea._known.clear()
	var was := r.position
	t.check(server.handle_summon_raft(5, Vector3(1104, 0, 1104), 0.0) == VehicleManager.SUMMON_NO_WATER and r.position == was, "une mare : il reste où il est")
	# La mer à trente pas : on ne lui dit pas qu'il n'y a pas assez d'eau.
	for x in range(1130, 1170):
		for z in range(1040, 1170):
			sea.rocks[Vector2i(x, z)] = RaftWaters.OPEN
	sea._known.clear()
	t.check(server.handle_summon_raft(5, Vector3(1104, 0, 1104), 0.0) == VehicleManager.SUMMON_WATER_AWAY and r.position == was, "la mer un peu plus loin : « %s »" % VehicleManager.SUMMON_WATER_AWAY)
	# Une crique où un radeau neuf tiendrait, pas cette maison.
	for x in range(1130, 1170):
		for z in range(1040, 1170):
			sea.rocks[Vector2i(x, z)] = RaftWaters.OPEN if x < 1138 and absi(z - 1100) < 4 else 0
	sea._known.clear()
	t.check(sea.has_room_near(RaftShape.original(), tom.position, WS.RAFT_SHORE_FAR) and server.handle_summon_raft(5, Vector3(1104, 0, 1104), 0.0) == VehicleManager.SUMMON_NO_WATER, "une crique trop étroite pour sa maison : on ne l'y envoie pas")
	sea.rocks = {}
	sea._known.clear()
	# Un ami de l'équipage à bord : on ne le lui retire pas ; un visiteur, si.
	var lea := _sailor(server, 6, "Léa", Vector3(-3.5, 1, 1.5))
	t.check(server.handle_summon_raft(5, Vector3(1104, 0, 1104), 0.0) == "", "une visiteuse à bord : il vient")
	var base := server.bases.create(tom, Vector3i(400, 70, 400))
	server.bases.set_guest(tom, base.id, "Léa", true)
	lea.set_raft_position(1, Vector3(-3.5, 1, 1.5))
	t.check(server.handle_summon_raft(5, Vector3(1106, 0, 1106), 0.0) == "Léa est à bord de ton radeau", "une amie de l'équipage : non")
	_close(server)


# --- En partie --------------------------------------------------------------------------

## Vise le point `local` (repère du radeau) depuis l'œil, et attend que la visée suive.
func _look(player: Player, raft: Raft, local: Vector3) -> void:
	t._look_toward(player, raft.global_transform * local)
	await t._frames(3)


func _test_raft_play(relief := true) -> void:
	VisualSettings.relief()
	var keep := VisualSettings._relief
	VisualSettings._relief = relief and keep
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	if player == null:
		t.check(false, "partie d'essai")
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var me := WS.SERVER_PEER_ID
	var center: Variant = v.open_sea(server.vehicles, 40.0)
	var sp := server.get_player(me)
	# Son radeau, appelé pour de bon.
	t._teleport(player, center + Vector3(0, 1, 0))
	player.flying = true
	t.check(server.handle_summon_raft(me, center, 0.0) == "", "appelé au large")
	var raft: Raft = game.rafts.values()[0]
	player.flying = false
	t._teleport(player, raft.global_transform * Vector3(-0.9, 1.05, -0.5))
	await t._frames(20)
	var hand := player.interaction
	var hud: Hud = game.hud
	# Les gestes appris restent dans le profil d'essai, d'une partie à l'autre.
	hud.lessons.reset()
	sp.inventory.add(P, 60)
	server._send_inventory(sp)
	hand.assign_to_selected(P)
	await t._frames(2)
	t.check(player.raft_under() == raft and hand.held_block() == P and player.is_crew_of(raft), "debout à bord, des planches en main")
	# Là où il flotte, rien ne se pose sur la grille du monde, totem compris : l'écran le
	# sait comme le serveur.
	var middle := Vector3i(raft.global_position.floor())
	var wrong := 0
	var filled := 0
	for x in range(-4, 5):
		for z in range(-4, 5):
			for y in range(-1, 3):
				var c := Vector3i(middle.x + x, WS.SEA_LEVEL + y, middle.z + z)
				filled += int(player.raft_fills(c))
				wrong += int(player.raft_fills(c) != server.vehicles.occupies_block(c))
	t.check(filled >= 12 and wrong == 0 and player.totem_refusal(Vector3i(middle.x, WS.SEA_LEVEL - 1, middle.z)) == Player.TOTEM_ON_RAFT
		and player.placement_refusal(Blocks.PASSAGE_STONE, Vector3i(middle.x, WS.SEA_LEVEL - 1, middle.z)) == Player.PASSAGE_ON_RAFT,
		"un radeau est là : %d cases prises, les mêmes que pour le serveur (%d fausses)" % [filled, wrong])
	# Debout au bord : l'eau juste devant est la case d'à côté, en pointillé.
	await _look(player, raft, Vector3(-2.0, 1.0, -0.5))
	t.check(hand.target_raft == raft and hand.raft_cell == null and hand.raft_place == Vector3i(-1, 0, 1) and hand.target == null and hand.can_place_at_target(),
		"au bord du pont, on vise la case voisine (%s)" % [hand.raft_place])
	t.check(hand._marker.visible and hand._marker._shown == [Vector3i(-1, 0, 1), Vector3i.UP, false, Vector3i(-1, 1, 1), null]
		and hand._marker.global_position.distance_to(raft.global_transform * Vector3(-2.5, 0, -1.0)) < 0.01, "la même craie qu'à terre : son dessus en pointillé, peint, à sa place (%s)" % [hand._marker._shown])
	t.check(hud.aim_gestures() == ([{"keys": ["place_block"], "text": Hud.DECK_EXTEND}] as Array[Dictionary]), "l'aide sous le viseur propose d'agrandir (%s)" % [hud.aim_gestures()])
	var placed: Array = []
	hand.block_placed.connect(func(id: int, first: bool) -> void: placed.append([id, first]))
	var had: int = game.inventory.get_count(P)
	t.check(hand.press_place() and raft.structure.get_block(Vector3i(-1, 0, 1)) == P and game.inventory.get_count(P) == had - 1 and placed == [[P, true]],
		"posé : un bloc de plus au pont, un de moins dans le sac (%s)" % [placed])
	t.check(raft.revision == 1 and server.vehicles.get_raft(raft.raft_id).revision == 1 and game.journal.has(Journal.SAVOIR_FAIRE, Journal.EXTEND_RAFT), "même révision partout ; noté au carnet")
	# On vise ensuite la planche posée, et la suivante au-delà.
	await _look(player, raft, Vector3(-2.0, 1.0, -0.5))
	t.check(hand.raft_cell == Vector3i(-1, 0, 1) and hand.raft_place == Vector3i(-1, 1, 1) and hand.can_take_target()
		and hand._marker._shown == [Vector3i(-1, 0, 1), Vector3i.UP, true, Vector3i(-1, 1, 1), null], "la planche posée se vise par le dessus : trait plein, dessus peint (%s)" % [hand._marker._shown])
	# Le radeau tourne et s'en va : le repère va avec lui, sans être refait.
	var drawn := hand._marker.mesh
	var at := raft.next_transform
	raft.next_transform = Transform3D(at.basis.rotated(Vector3.UP, 0.05), at.origin + Vector3(0.05, 0, -0.03))
	hand._update_target()
	t.check(hand._marker.mesh == drawn and hand._marker.global_transform.is_equal_approx(raft.next_transform * Transform3D(Basis.IDENTITY, Vector3(-2.5, 0, -1.0))),
		"il tourne et avance avec le radeau (%s)" % hand._marker.global_transform)
	raft.next_transform = at
	hand._update_target()
	# La même question, plusieurs fois par image : le radeau n'est relu qu'une fois.
	hand._new_press()
	hand.can_place_at_target()
	var kept: Array = hand._raft_answers.keys()
	hand._raft_answers[kept[0]] = "gardé"
	t.check(kept.size() == 1 and hand._raft_place_refusal() == "gardé", "réponse gardée tant que rien ne bouge")
	hand._new_press()
	t.check(hand._raft_place_refusal() == "", "un nouvel appui la redemande")
	await _look(player, raft, Vector3(-3.0, 1.0, -0.5))
	t.check(hand.raft_cell == null and hand.raft_place == Vector3i(-2, 0, 1), "et la case d'après par-dessus elle")
	# Deux rangs de mur, puis un bloc qui en porte un autre.
	await _look(player, raft, Vector3(-2.0, 1.0, -0.5))
	hand.press_place()
	await t._frames(2)
	await _look(player, raft, Vector3(-2.0, 2.0, -0.5))
	t.check(hand.raft_cell == Vector3i(-1, 1, 1) and hand.raft_place != null, "le mur se vise (%s)" % [hand.raft_cell])
	await t._frames(10)
	# Refus dits chez lui, une fois par appui, sans rien demander au serveur.
	var said: Array = []
	hand.refused.connect(func(text: String) -> void: said.append(text))
	await _look(player, raft, Vector3(1.0, 1.0, -0.5))
	t.check(hand.raft_cell == Vector3i(2, 0, 1) and not hand.press_break() and said == ["Radeau : le pont d'origine ne se défait pas."], "le pont d'origine (%s)" % [said])
	hand.try_break()
	t.check(said.size() == 1, "bouton gardé : dit une seule fois")
	said.clear()
	await _look(player, raft, Vector3(-0.9, 1.0, -0.5))
	t.check(not hand.press_place() and said == [BlockInteraction.OWN_PLACE_TEXT], "sous ses pieds : « %s »" % [said])
	said.clear()
	hand.select_slot(WS.HOTBAR_SIZE - 1)
	await _look(player, raft, Vector3(1.0, 1.0, -0.5))
	t.check(not hand.press_place() and said.size() == 1 and "se pose à terre" in said[0], "un totem à bord : « %s »" % [said])
	t.check(hud.totem_hint() == [Hud._gesture([], Hud.TOTEM_ABOARD)] and hand._marker.visible and hand._marker._shown[3] == null, "l'aide l'avait dit, et rien n'était peint")
	hand.select_slot(0)
	# Prendre : le bloc du haut d'abord.
	await _look(player, raft, Vector3(-1.6, 1.4, -0.5))
	var taken: int = game.inventory.get_count(P)
	t.check(hand.raft_cell == Vector3i(-1, 1, 1) and hand.press_break() and not raft.structure.get_blocks().has(Vector3i(-1, 1, 1)) and game.inventory.get_count(P) == taken + 1, "repris, un par un")
	# Un changement manqué : le radeau revient entier.
	var held := raft.structure
	raft.set_structure(Raft.make_structure(), 0)
	server._set_raft_block(server.vehicles.get_raft(raft.raft_id), Vector3i(-2, 0, 1), P)
	for i in 60:
		if raft.structure == held or not game._rafts_asked.is_empty():
			await t._frames(1)
	t.check(raft.revision == server.vehicles.get_raft(raft.raft_id).revision and raft.shape.cells == server.vehicles.get_raft(raft.raft_id).shape.cells
		and raft.structure != held and game._rafts_asked.is_empty(), "une révision manque : redemandé, et reçu entier")
	# Le radeau d'un autre : on le vise, on n'y touche pas.
	var stranger: VehicleManager.RaftData = v._raft(server.vehicles, 77, {}, raft.global_position + Vector3(6.0, 0, 0))
	stranger.owner_key = Nickname.key_of("Zoé")
	stranger.owner_name = "Zoé"
	stranger.driver_peer = 0
	game.receive_vehicle_placed(stranger.state(), server._vehicle_info(stranger))
	await t._frames(3)
	t._teleport(player, raft.global_transform * Vector3(1.0, 1.05, -0.5))
	await t._frames(10)
	said.clear()
	await _look(player, game.rafts[77], Vector3(-1.5, 0.7, -0.5))
	t.check(hand.target_raft == game.rafts[77] and not hand.press_break() and said.size() == 1 and "seuls Zoé" in said[0] and not hand.can_place_at_target(), "le radeau de Zoé : « %s »" % [said])
	server.vehicles.rafts.erase(77)
	game.rafts[77].free()
	game.rafts.erase(77)
	# Quitter, rouvrir : tout est là.
	var cells: Dictionary = raft.shape.cells.duplicate()
	t._stop_game()
	await t.process_frame
	player = await t._start_game()
	raft = t._game.rafts.values()[0]
	t.check(t._game.rafts.size() == 1 and raft.shape.cells == cells and cells.size() == 14, "rouvert : les mêmes %d blocs" % cells.size())
	t._stop_game()
	t._cleanup_test_world()
	VisualSettings._relief = keep
