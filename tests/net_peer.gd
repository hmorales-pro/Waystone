extends SceneTree
## Test réseau à deux processus (lancé par tools/run_net_test.sh) :
##   godot --headless --path . -s tests/net_peer.gd -- --role=host
##   godot --headless --path . -s tests/net_peer.gd -- --role=client
## L'hôte casse un bloc avant l'arrivée du client ; le client doit le voir
## cassé (modifications envoyées avec la seed) et vérifier que son relief est
## identique (empreinte). Chacun voit l'autre avec son pseudo ; l'hôte se
## déplace, le client voit son personnage suivre. Le client casse un bloc, que
## l'hôte doit voir. Enfin le client se déconnecte et revient : il doit
## retrouver son inventaire (même pseudo et même jeton). L'hôte appelle aussi
## un radeau avant l'arrivée du client puis le fait naviguer : le client doit le
## voir à son arrivée, puis le voir bouger. Code de sortie 0 = réussi.

const HOST_NICK := "Hôte test"
const CLIENT_NICK := "Client test"
## Où l'hôte va se placer (en vol) une fois le client arrivé, par rapport au
## point d'apparition.
const HOST_MOVE := Vector3(3, 5, 2)

const WORLD := "__test_reseau"
const SEED := 424242
const PORT := 24699
const TIMEOUT_MS := 60000
## Numéro de connexion fictif du barreur qui fait naviguer le radeau de l'hôte.
const FAKE_DRIVER := 4242

var _role := ""
var _session: Node
var _game: Node
## Vrai une fois que le barreur simulé de l'hôte a fini.
var _raft_drive_done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
	_run.call_deferred()


func _log(msg: String) -> void:
	print("[test %s] %s" % [_role, msg])


func _fail(msg: String) -> void:
	_log("ÉCHEC : " + msg)
	quit(1)


## Blocs cassés par l'hôte et par le client : sous le point d'apparition, et
## deux blocs plus loin (connus des deux côtés grâce à la seed).
static func host_target(shape: WorldShape) -> Vector3i:
	var s := shape.find_spawn_point()
	return Vector3i(floori(s.x) + 1, shape.surface_height(floori(s.x) + 1, floori(s.z)) - 1, floori(s.z))


static func client_target(shape: WorldShape) -> Vector3i:
	var s := shape.find_spawn_point()
	return Vector3i(floori(s.x) - 1, shape.surface_height(floori(s.x) - 1, floori(s.z)) - 1, floori(s.z))


func _run() -> void:
	_session = root.get_node("Session")
	_session.set_nickname(HOST_NICK if _role == "host" else CLIENT_NICK)
	if _role == "host":
		await _run_host()
	elif _role == "client":
		await _run_client()
	else:
		_fail("--role=host ou --role=client attendu")


func _start_game() -> Player:
	_game = load("res://scenes/game.tscn").instantiate()
	root.add_child(_game)
	var t0 := Time.get_ticks_msec()
	while (_game.local_player == null or _game.local_player.waiting_for_terrain) \
			and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	return _game.local_player


func _run_host() -> void:
	_remove_world()
	if _session.start_host(WORLD, SEED, PORT) != OK:
		return _fail("impossible d'ouvrir le port %d" % PORT)
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur hôte n'a pas atterri")
	var world: World = _game.world
	var mine := host_target(world.shape)
	if _game.server.handle_break(WS.SERVER_PEER_ID, mine) != "":
		return _fail("l'hôte ne peut pas casser %s" % mine)
	_log("bloc cassé par l'hôte : %s" % mine)
	var raft_id := _summon_host_raft(player)
	if raft_id == 0:
		return _fail("l'hôte n'a pas pu appeler de radeau")
	_log("radeau %d appelé ; en attente du client…" % raft_id)

	var t0 := Time.get_ticks_msec()
	while _game.server.players.size() < 2 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	if _game.server.players.size() < 2:
		return _fail("le client n'est pas entré dans la partie")
	# L'hôte s'envole un peu plus loin : le client doit voir son personnage suivre.
	_teleport_host(player, world.shape.find_spawn_point() + HOST_MOVE)
	_log("l'hôte s'est déplacé en %s" % player.global_position)
	# Un barreur simulé fait avancer le radeau, en parallèle de la suite.
	_drive_host_raft(raft_id)

	var theirs := client_target(world.shape)
	t0 = Time.get_ticks_msec()
	while world.get_block(theirs) != Blocks.AIR and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	if world.get_block(theirs) != Blocks.AIR:
		return _fail("le bloc du client (%s) n'a pas été cassé côté hôte" % theirs)
	_log("le client a cassé %s : vu par l'hôte" % theirs)
	if _game.server.players.size() != 2:
		return _fail("l'hôte devrait connaître 2 joueurs, il en connaît %d" % _game.server.players.size())
	var client_inv: Inventory = null
	for id: int in _game.server.players:
		if id != WS.SERVER_PEER_ID:
			client_inv = _game.server.players[id].inventory
	if client_inv == null or client_inv.is_empty():
		return _fail("l'inventaire du client côté serveur est vide")
	var client_key := ""
	var client_id := 0
	for id: int in _game.server.players:
		if id != WS.SERVER_PEER_ID:
			client_key = _game.server.players[id].key
			client_id = id
	var avatar: RemotePlayer = _game.remote_players.get(client_id)
	if avatar == null or avatar.get_label_text() != CLIENT_NICK:
		return _fail("l'hôte ne voit pas le client avec son pseudo")
	if avatar.position.distance_to(_game.server.players[client_id].position) > 1.0:
		return _fail("le personnage du client n'est pas à sa position")
	_log("l'hôte voit « %s »" % CLIENT_NICK)
	# Le client part puis revient.
	t0 = Time.get_ticks_msec()
	while _game.server.players.size() > 1 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.server.players.size() != 1:
		return _fail("le départ du client n'a pas été vu")
	_log("le client est parti (clé %s)" % client_key)
	var stored: Dictionary = _game.server.save.load_player(client_key)
	if stored.has("token") or not PlayerToken.is_valid_proof(str(stored.get("proof", ""))):
		return _fail("la sauvegarde du client devrait contenir une preuve, jamais son jeton")
	t0 = Time.get_ticks_msec()
	while _game.server.players.size() < 2 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	for id: int in _game.server.players:
		if id != WS.SERVER_PEER_ID and _game.server.players[id].key != client_key:
			return _fail("le client revenu a la clé %s au lieu de %s" % [_game.server.players[id].key, client_key])
	_log("le client est revenu avec la même clé")
	# Laisser au client le temps de finir ses vérifications.
	t0 = Time.get_ticks_msec()
	while root.multiplayer.get_peers().size() > 0 and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	while not _raft_drive_done:
		await process_frame
	_log("RÉUSSI")
	_game.free()
	_session.stop()
	_remove_world()
	quit(0)


func _run_client() -> void:
	if not await _connect():
		return _fail("pas connecté à l'hôte")
	var t0: int
	_log("connecté (peer %d)" % root.multiplayer.get_unique_id())
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur client n'a pas atterri")
	var world: World = _game.world
	if world.shape.world_seed != SEED:
		return _fail("seed reçue %d au lieu de %d" % [world.shape.world_seed, SEED])
	var host_block := host_target(world.shape)
	if world.get_block(host_block) != Blocks.AIR:
		return _fail("le bloc cassé par l'hôte avant l'arrivée (%s) n'est pas cassé côté client" % host_block)
	_log("le bloc cassé par l'hôte est bien absent")
	if not _game.terrain_matches_host:
		return _fail("empreinte du relief différente de celle de l'hôte")
	_log("relief identique à celui de l'hôte (empreinte)")

	var host_avatar: RemotePlayer = _game.remote_players.get(WS.SERVER_PEER_ID)
	if host_avatar == null or host_avatar.get_label_text() != HOST_NICK:
		return _fail("le client ne voit pas l'hôte avec son pseudo")
	var expected := world.shape.find_spawn_point() + HOST_MOVE
	t0 = Time.get_ticks_msec()
	while host_avatar.position.distance_to(expected) > 0.3 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if host_avatar.position.distance_to(expected) > 0.3:
		return _fail("le personnage de l'hôte n'a pas suivi (%s au lieu de %s)" % [host_avatar.position, expected])
	_log("le client voit « %s » se déplacer" % HOST_NICK)

	# Le radeau de l'hôte, reçu à l'arrivée, puis qui avance.
	if _game.rafts.size() != 1:
		return _fail("le client devrait voir 1 radeau, il en voit %d" % _game.rafts.size())
	var raft: Raft = _game.rafts.values()[0]
	if raft.owner_name != HOST_NICK:
		return _fail("radeau au nom de « %s »" % raft.owner_name)
	var raft_seen := raft.global_position
	t0 = Time.get_ticks_msec()
	while raft.global_position.distance_to(raft_seen) < 2.0 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if raft.global_position.distance_to(raft_seen) < 2.0:
		return _fail("le radeau de l'hôte ne bouge pas côté client")
	_log("le client voit le radeau de l'hôte avancer")

	var mine := client_target(world.shape)
	var before := world.get_block(mine)
	_game.server.request_break.rpc_id(WS.SERVER_PEER_ID, mine, _game.local_player.global_position)
	if world.get_block(mine) != before:
		return _fail("pas de prédiction attendue avant la réponse (appel direct au serveur)")
	t0 = Time.get_ticks_msec()
	while _game.inventory.get_count(Blocks.drop_of(before)) == 0 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.inventory.get_count(Blocks.drop_of(before)) != 1:
		return _fail("inventaire non reçu du serveur")
	if world.get_block(mine) != Blocks.AIR:
		return _fail("le bloc cassé n'a pas été confirmé côté client")
	_log("bloc cassé et inventaire reçu")
	_game.free()
	_session.stop()

	# Reconnexion : nouveau n° de connexion, mais même jeton.
	await process_frame
	if not await _connect():
		return _fail("reconnexion impossible")
	_log("reconnecté (peer %d)" % root.multiplayer.get_unique_id())
	player = await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur n'a pas atterri après reconnexion")
	if _game.inventory.get_count(Blocks.drop_of(before)) != 1:
		return _fail("inventaire perdu à la reconnexion")
	_log("inventaire retrouvé après reconnexion : RÉUSSI")
	_game.free()
	_session.stop()
	quit(0)


## Appelle le radeau de l'hôte sur l'eau la plus proche du point d'apparition
## (en passant par le serveur, comme un vrai joueur). Renvoie son numéro, ou 0.
func _summon_host_raft(player: Player) -> int:
	var server: GameServer = _game.server
	var spot: Variant = server.vehicles.find_open_water(player.global_position, 6.0)
	if spot == null:
		return 0
	_teleport_host(player, spot + Vector3(0, 4, 4))
	if server.handle_summon_raft(WS.SERVER_PEER_ID, spot, 0.0) != "":
		return 0
	return server.vehicles.raft_of_owner(server.get_player(WS.SERVER_PEER_ID).key).id


## Un barreur simulé fait avancer le radeau pendant deux secondes (lancé sans
## attendre : le reste du test continue pendant ce temps).
func _drive_host_raft(raft_id: int) -> void:
	var vm: VehicleManager = _game.server.vehicles
	var raft_data: VehicleManager.RaftData = vm.rafts[raft_id]
	var raft_start := raft_data.position
	raft_data.driver_peer = FAKE_DRIVER
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		vm.set_input(FAKE_DRIVER, 1.0, 0.0, Time.get_ticks_msec())
		await physics_frame
	vm.stop_driving(FAKE_DRIVER)
	if raft_data.position.distance_to(raft_start) < 2.0:
		return _fail("le radeau de l'hôte n'a pas avancé")
	_log("le radeau a avancé de %.1f blocs" % raft_data.position.distance_to(raft_start))
	_raft_drive_done = true


## Déplace l'hôte d'un coup (en vol), côté affichage et côté serveur.
func _teleport_host(player: Player, pos: Vector3) -> void:
	player.flying = true
	player.velocity = Vector3.ZERO
	player.global_position = pos
	var sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	sp.position = pos
	sp.start_tracking(Time.get_ticks_msec())


func _connect() -> bool:
	if _session.join(WS.DEFAULT_ADDRESS, PORT) != OK:
		return false
	var t0 := Time.get_ticks_msec()
	while root.multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED \
			and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	return root.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _remove_world() -> void:
	_remove_dir(WS.SAVES_DIR.path_join(WORLD))


func _remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_remove_dir(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
