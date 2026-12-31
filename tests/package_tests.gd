extends RefCounted
## Tests de ce que demandent les versions à télécharger, ouvertes sans terminal et d'un
## ordinateur à l'autre : appelés par tests/run_tests.gd, dont ils emploient les outils
## (`t`). Mêmes options : --only=télécharger.

const PORT := 24687

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("versions à télécharger : un monde apporté d'un autre ordinateur rend son sac à son joueur", _test_carried_world)
	t._test("versions à télécharger : tout signe écrit à l'écran part avec le jeu", _test_signs)
	t._test("versions à télécharger : un identifiant à soi pour chaque version Mac", _test_mac_model)
	t._test("versions à télécharger : des textes qui se lisent partout, toutes les licences", _test_joined_texts)
	await t._test_async("versions à télécharger : l'hôte coupé du réseau garde sa partie, qui se rouvre", _test_host_cut_off)


## Le Lis-moi dit de copier le dossier du monde, et de garder le même pseudo.
func _test_carried_world() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	var here := PlayerToken.proof(PlayerToken.generate(), server.save.uid)
	var elsewhere := PlayerToken.proof(PlayerToken.generate(), server.save.uid)
	var zoe := server.new_player(1, elsewhere, "Zoé", {})
	zoe.inventory.add(Blocks.DIRT, 5)
	server.save.store_player(zoe.key, zoe.to_dict())
	# macOS pose un « ._nom » à côté de chaque fichier copié sur une clé USB.
	for rel: String in [WorldSave.WORLD_FILE, WorldSave.PLAYERS.path_join(zoe.key + ".json"), WorldSave.CHUNKS.path_join("0_0_0.bin")]:
		var beside: String = server.save.get_dir().path_join(rel.get_base_dir()).path_join("._" + rel.get_file())
		DirAccess.make_dir_recursive_absolute(beside.get_base_dir())
		SafeFile.write_new(beside, PackedByteArray([0, 5, 22, 7, 0, 2, 0, 0]))
		t.check(FileAccess.file_exists(beside), "le fichier que le Mac ajoute est là (%s)" % rel)
	var carried: Dictionary = WorldBackups.read_all(server.save.get_dir())
	t.check(server.save.player_keys() == [zoe.key] and WorldMend.hurt(carried).is_empty(), "les « ._ » d'un Mac ne sont ni des joueurs, ni des fichiers abîmés (%s, %s)" % [server.save.player_keys(), WorldMend.hurt(carried)])
	var refusal := func(peer: int) -> String: return server.check_join(peer, WS.PROTOCOL_VERSION, here, "Zoé")
	t.check(refusal.call(WS.SERVER_PEER_ID) == "" and refusal.call(2) != "", "son sac est à celui qui ouvre le monde, pas à un invité")
	var back := server.new_player(WS.SERVER_PEER_ID, here, "Zoé", {})
	t.check(back.inventory.get_count(Blocks.DIRT) == 5 and back.to_dict()["proof"] == here, "il le reprend, et il est à cet ordinateur maintenant")
	server.save.had_guests = true
	t.check(refusal.call(WS.SERVER_PEER_ID) != "", "d'autres y ont joué : ce n'est peut-être pas lui")
	t._stop_server_only()
	t._cleanup_test_world()


## Un signe que ni les polices du jeu ni celle de Godot n'ont se voit chez l'un, et devient un
## carré chez l'autre, selon son système.
func _test_signs() -> void:
	var texts := PackedStringArray()
	for dir: String in ["res://client", "res://scenes", "res://core", "res://server", "res://vehicles", "res://world"]:
		var scripts: Array[String] = []
		t._scripts_in(dir, scripts)
		for path in scripts:
			texts.append_array(t._source_texts(FileAccess.get_file_as_string(path)))
	for file: String in t._files_under("res://content"):
		texts.append_array(t._content_texts(JSON.parse_string(FileAccess.get_file_as_string(file)), []))
	for file: String in t._files_under("res://scenes"):
		if file.ends_with(".tscn"):
			texts.append(FileAccess.get_file_as_string(file))
	var signs := {}
	for text in texts:
		for i in text.length():
			signs[text.unicode_at(i)] = text
	t.check(signs.has("✎".unicode_at(0)) and signs.has("→".unicode_at(0)) and signs.has("é".unicode_at(0)), "les textes du jeu sont relus (%d signes)" % signs.size())
	for f: Font in [UiStyle.font(), UiStyle.bold(), UiStyle.italic(), UiStyle.title_font()]:
		for code: int in signs:
			if code > 32 and not f.has_char(code):
				t.check(false, "« %s » manque aux polices du jeu : %s" % [String.chr(code), signs[code]])


func _test_mac_model() -> void:
	# Un programme Mac, en tout petit : son en-tête, une commande quelconque, son identifiant.
	var program := PackedByteArray()
	program.resize(32 + 16 + 24 + 8)
	program.encode_u32(0, 0xfeedfacf)
	program.encode_u32(16, 2)
	program.encode_u32(20, 16 + 24)
	program.encode_u32(32, 0x19)
	program.encode_u32(36, 16)
	program.encode_u32(48, 0x1b)
	program.encode_u32(52, 24)
	var model: GDScript = load("res://tools/modele_mac.gd")
	var one: PackedByteArray = model.with_own_id(program)
	var other: PackedByteArray = model.with_own_id(program)
	t.check(one.size() == program.size() and one.slice(56, 72) != program.slice(56, 72) and one.slice(56, 72) != other.slice(56, 72), "un identifiant neuf à chaque fois")
	t.check(one.slice(0, 56) == program.slice(0, 56) and one.slice(72) == program.slice(72), "et rien d'autre ne change")
	program.encode_u32(48, 0x1a)
	t.check(model.with_own_id(program).is_empty() and model.with_own_id("pas un programme".to_utf8_buffer()).is_empty(), "sans identifiant à changer : refusé")
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	t.check(cfg.get_value("preset.0.options", "custom_template/release", "") == model.MADE, "la version Mac part de ce modèle")


func _test_joined_texts() -> void:
	var packer: GDScript = load("res://tools/empaqueter.gd")
	# Deux moitiés, de 100 octets à 64 et de 60 à 200 ; coupé, le jeu ne s'ouvrirait que sur certains Mac.
	var program := PackedByteArray()
	for n: int in [0xcafebabe, 2, 0x01000007, 3, 64, 100, 0, 0x0100000c, 0, 200, 60, 0]:
		program.append_array([n >> 24 & 0xff, n >> 16 & 0xff, n >> 8 & 0xff, n & 0xff])
	program.resize(260)
	t.check(packer.mac_entier(program) and not packer.mac_entier(program.slice(0, 259)) and not packer.mac_entier(program.slice(0, 40)) and not packer.mac_entier(PackedByteArray()),
		"le programme du Mac : ses deux moitiés, entières")
	program[7] = 1
	t.check(not packer.mac_entier(program), "une seule moitié : refusé")
	for file: String in t._files_under("res://client/polices"):
		if file.ends_with(".txt"):
			t.check(file in packer.LICENCES.values(), "Licences.txt : %s y est" % file)
	var in_godot := FileAccess.get_file_as_string("res://tools/paquet/licences_godot.txt")
	t.check("res://tools/paquet/licences_godot.txt" in packer.LICENCES.values() and in_godot.contains("The Brenwill Workshop") and in_godot.contains("Mesa"),
		"Licences.txt : ce que la liste de Godot oublie, MoltenVK et Mesa")
	for system: String in ["mac", "windows", "linux"]:
		var bytes: PackedByteArray = packer.octets("À lire\n", system)
		t.check((bytes.slice(0, 3) == PackedByteArray([0xef, 0xbb, 0xbf])) == (system != "linux") and bytes.get_string_from_utf8().ends_with("À lire" + ("\r\n" if system == "windows" else "\n")),
			"Lis-moi.txt (%s) : ses accents se lisent" % system)


## Un envoi refusé par le système (la permission du Mac, le Wi-Fi coupé) ferme tout le
## réseau de l'hôte : ENet se ferme de lui-même en écoutant (`poll`), et la partie l'apprend
## dans le même geste, avant d'envoyer quoi que ce soit : d'où `net.poll()` après `close()`.
func _test_host_cut_off() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	if player == null:
		t.check(false, "partie ouverte")
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var session: Node = t._session
	var net: MultiplayerAPI = game.multiplayer
	var open := ENetMultiplayerPeer.new()
	t.check(open.create_server(PORT, WS.MAX_PLAYERS) == OK, "la partie s'ouvre aux autres")
	net.multiplayer_peer = open
	session.mode = session.Mode.HOST
	session.port = PORT
	var friend := await _friend_at_the_door()
	var id := friend.get_unique_id()
	t.check(net.get_peers().has(id), "un ami arrive")
	server._on_join_requested(id, {"protocol": WS.PROTOCOL_VERSION, "worldgen_version": WS.WORLDGEN_VERSION, "nickname": "Ami",
		"proof": PlayerToken.proof(PlayerToken.generate(), server.save.uid)})
	server.get_player(id).inventory.add(Blocks.DIRT, 5)
	t.check(server.players.size() == 2 and game.remote_players.has(id), "il est dans la partie")
	open.close()
	net.poll()
	await t._frames(3)
	t.check(t._game == game and not game._leaving and server.is_running() and player.is_inside_tree(), "coupé : la partie de l'hôte continue")
	t.check(server.players.keys() == [WS.SERVER_PEER_ID] and game.remote_players.is_empty(), "les autres sont sortis, chez lui aussi")
	t.check(server.save.load_player(Nickname.key_of("Ami"))["inventory"].values() == [5.0], "le sac de l'ami est gardé")
	t.check(net.is_server() and server.handle_break(WS.SERVER_PEER_ID, Vector3i.ZERO) != "", "ses gestes passent encore par le serveur")
	t.check(_notices(game).has(game.HOST_CUT), "et c'est dit (%s)" % [_notices(game)])
	friend.close()
	friend = await _friend_at_the_door()
	t.check(net.get_peers() == PackedInt32Array([friend.get_unique_id()]), "elle s'est rouverte : on y revient")
	# Personne n'était entré : l'ordinateur n'a pas laissé répondre à celui qui frappait.
	net.multiplayer_peer.close()
	net.poll()
	await t._frames(3)
	t.check(_notices(game).has(game.HOST_NOT_ALLOWED), "refusé avant d'entrer : la permission à donner est dite")
	friend.close()
	session.mode = session.Mode.SOLO
	t._stop_game()
	t._cleanup_test_world()


func _notices(game: Node) -> Array:
	return game.hud._notifications.get_children().map(func(l: Label) -> String: return l.text)


## Quelqu'un frappe à la porte : son côté du réseau, une fois entré (ou au bout de 5 s).
func _friend_at_the_door() -> ENetMultiplayerPeer:
	var friend := ENetMultiplayerPeer.new()
	friend.create_client("127.0.0.1", PORT)
	var began := Time.get_ticks_msec()
	while friend.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING and Time.get_ticks_msec() - began < 5000:
		friend.poll()
		await t.process_frame
	for i in 5: # sa dernière réponse, que l'hôte attend pour le compter
		friend.poll()
		await t.process_frame
	return friend
