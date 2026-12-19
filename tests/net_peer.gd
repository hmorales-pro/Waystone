extends SceneTree
## Test réseau à deux processus (lancé par tools/run_net_test.sh) :
##   godot --headless --path . -s tests/net_peer.gd -- --role=host
##   godot --headless --path . -s tests/net_peer.gd -- --role=client
## L'hôte casse un bloc avant l'arrivée du client ; le client doit le voir
## cassé (modifications envoyées avec la seed), puis casse un bloc à son tour,
## que l'hôte doit voir. Enfin le client se déconnecte et revient : il doit
## retrouver son inventaire (même jeton = même joueur). Code de sortie 0 = réussi.

const WORLD := "__test_reseau"
const SEED := 424242
const PORT := 24699
const TIMEOUT_MS := 60000

var _role := ""
var _session: Node
var _game: Node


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
	_log("bloc cassé par l'hôte : %s ; en attente du client…" % mine)

	var theirs := client_target(world.shape)
	var t0 := Time.get_ticks_msec()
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
	for id: int in _game.server.players:
		if id != WS.SERVER_PEER_ID:
			client_key = _game.server.players[id].key
	# Le client part puis revient.
	t0 = Time.get_ticks_msec()
	while _game.server.players.size() > 1 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.server.players.size() != 1:
		return _fail("le départ du client n'a pas été vu")
	_log("le client est parti (clé %s)" % client_key)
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
