extends RefCounted
## Tests du radeau agrandissable (jalon 11), appelés par tests/run_tests.gd dont
## ils emploient les outils (`t` : vérifications, monde et partie de test). Mêmes
## options : --only=radeau.

const RAFTS := WorldSave.RAFTS_FILE
const BASES := "bases.json"

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("radeau : fichier illisible, ni chargé ni réécrit", _test_vehicle_save_unreadable)
	t._test("radeau : champs inconnus et entrées illisibles gardés, pour les bases aussi", _test_vehicle_save_unknown)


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
		var told := _messages(log)
		var second := server.handle_summon_raft(5, water, 0.0)
		t.check(first == "" and second == "" and server.vehicles.rafts.size() == 1, "on peut quand même appeler un radeau")
		t.check(told.size() == 1 and "copie est gardée" in told[0] and _messages(log).is_empty(),
			"on dit, une seule fois, qu'il ne sera pas gardé (%s)" % [told])
		t._drop_stub_game(server)
		server.players.clear()
		server.save_all()
		t.check(FileAccess.get_file_as_string(_file(RAFTS)) == text, "rafts.json illisible : gardé à l'octet près")
		t._stop_server_only()
		t.check(FileAccess.get_file_as_string(_file(RAFTS)) == text, "et encore en quittant")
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
