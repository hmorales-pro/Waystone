class_name GameServer
extends Node
## Logique serveur (autoritaire). Ne fait rien sur un client qui a rejoint.
##
## - Charge ou crée le monde, ses modifications et les joueurs.
## - Envoie à chaque joueur la seed et les modifications (pas le terrain).
## - Valide chaque action (casser, poser) puis la diffuse à tous.
## - Sauvegarde régulièrement (chunks modifiés, joueurs, world.json).

signal world_ready(save: WorldSave)
## Émis après chaque action validée ou refusée (utile pour les tests et les logs).
signal block_action(peer_id: int, action: String, pos: Vector3i, refusal: String)

## Nœud de partie qui reçoit les RPC côté client (receive_world_info, etc.).
## Il doit avoir le même chemin sur le serveur et sur les clients.
@export var game: Node
@export var world: World

var save: WorldSave
var spawn_point := Vector3.ZERO
var players := {} # peer_id (int) -> ServerPlayer
var _autosave_timer: Timer


## Charge (ou crée) le monde `world_name`. `requested_seed` ne sert que pour
## un nouveau monde (null = aléatoire).
func start(world_name: String, requested_seed: Variant) -> Error:
	assert(multiplayer.is_server(), "GameServer.start() appelé hors serveur")
	save = WorldSave.load_or_create(world_name, requested_seed)
	if save == null:
		return ERR_CANT_CREATE
	var edits := save.load_chunk_edits()
	world.setup(save.world_seed, edits)
	spawn_point = world.shape.find_spawn_point()
	print("[Serveur] Monde « %s », seed %d, %d bloc(s) modifié(s), apparition %s"
		% [save.world_name, save.world_seed, edits.get_edit_count(), spawn_point])

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	_autosave_timer = Timer.new()
	_autosave_timer.wait_time = WS.AUTOSAVE_INTERVAL
	_autosave_timer.timeout.connect(save_all)
	add_child(_autosave_timer)
	_autosave_timer.start()
	world_ready.emit(save)

	return OK


func is_running() -> bool:
	return save != null


func get_player(peer_id: int) -> ServerPlayer:
	return players.get(peer_id)


# --- Connexions ------------------------------------------------------------------

func _on_peer_connected(peer_id: int) -> void:
	# On attend que le client ait chargé sa scène et demande à entrer
	# (request_join) avant de lui envoyer quoi que ce soit.
	print("[Serveur] Joueur %d connecté" % peer_id)


## Le client a chargé la scène de partie et demande les infos du monde.
## Le joueur local du serveur (peer 1) passe par le même chemin.
@rpc("any_peer", "call_local", "reliable")
func request_join() -> void:
	var peer_id := _sender()
	if is_running() and not players.has(peer_id):
		_add_player(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	print("[Serveur] Joueur %d déconnecté" % peer_id)
	var p := get_player(peer_id)
	if p != null:
		save.store_player(p.key, p.to_dict())
		players.erase(peer_id)


func _add_player(peer_id: int) -> void:
	var p := ServerPlayer.new(peer_id, ServerPlayer.key_for_peer(peer_id))
	var data := save.load_player(p.key)
	if data.is_empty():
		p.position = spawn_point
	else:
		p.load_dict(data)
	players[peer_id] = p
	game.receive_world_info.rpc_id(peer_id, {
		# En texte : un entier 64 bits survit ainsi à tous les encodages.
		"seed": str(save.world_seed),
		"worldgen_version": save.worldgen_version,
		"edits": world.edits.to_network(),
		"spawn": p.position,
		"inventory": p.inventory.to_dict(),
	})


# --- Actions des joueurs (RPC client -> serveur) ------------------------------------

## Le joueur `sender` veut casser le bloc en `pos`.
@rpc("any_peer", "call_local", "reliable")
func request_break(pos: Vector3i) -> void:
	handle_break(_sender(), pos)


## Le joueur veut poser `block_id` en `pos`.
@rpc("any_peer", "call_local", "reliable")
func request_place(pos: Vector3i, block_id: int) -> void:
	handle_place(_sender(), pos, block_id)


## Position du joueur, envoyée régulièrement (pour la portée et les collisions).
@rpc("any_peer", "call_local", "unreliable_ordered")
func report_position(pos: Vector3) -> void:
	var p := get_player(_sender())
	if p != null:
		p.accept_reported_position(pos, Time.get_ticks_msec())


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	# Appel local (solo / hôte) : l'expéditeur est le serveur lui-même.
	return id if id != 0 else WS.SERVER_PEER_ID


## Casse un bloc si l'action est valide. Renvoie "" si c'est fait, sinon la
## raison du refus.
func handle_break(peer_id: int, pos: Vector3i) -> String:
	var p := get_player(peer_id)
	var refusal := _check_common(p, pos)
	var current := world.get_block(pos) if refusal.is_empty() else Blocks.AIR
	if refusal.is_empty():
		if pos.y < WS.MIN_BREAKABLE_Y:
			refusal = "fond du monde"
		elif not Blocks.is_breakable(current):
			refusal = "rien à casser"
	if refusal.is_empty():
		_set_block(pos, Blocks.AIR)
		p.inventory.add(Blocks.drop_of(current))
		_send_inventory(p)
	else:
		_reject(peer_id, pos)
	block_action.emit(peer_id, "casser", pos, refusal)
	return refusal


## Pose un bloc si l'action est valide. Renvoie "" si c'est fait, sinon la
## raison du refus.
func handle_place(peer_id: int, pos: Vector3i, block_id: int) -> String:
	var p := get_player(peer_id)
	var refusal := _check_common(p, pos)
	if refusal.is_empty():
		if not Blocks.is_placeable(block_id):
			refusal = "bloc non posable"
		elif not p.inventory.has(block_id):
			refusal = "pas dans l'inventaire"
		elif not Blocks.is_replaceable(world.get_block(pos)):
			refusal = "emplacement occupé"
		elif not _has_solid_neighbor(pos):
			refusal = "rien pour s'appuyer"
		elif _intersects_a_player(pos):
			refusal = "un joueur est là"
	if refusal.is_empty():
		p.inventory.remove(block_id)
		_set_block(pos, block_id)
		_send_inventory(p)
	else:
		_reject(peer_id, pos)
		if p != null:
			_send_inventory(p) # annule une éventuelle prédiction côté client
	block_action.emit(peer_id, "poser", pos, refusal)
	return refusal


func _check_common(p: ServerPlayer, pos: Vector3i) -> String:
	if p == null:
		return "joueur inconnu"
	if not World.is_inside_world(pos):
		return "hors du monde"
	var center := Vector3(pos) + Vector3.ONE * 0.5
	if p.eye_position().distance_to(center) > WS.PLAYER_REACH + WS.REACH_TOLERANCE:
		return "trop loin"
	return ""


## On pose un bloc contre un autre (pas en plein ciel), comme le client.
func _has_solid_neighbor(pos: Vector3i) -> bool:
	for d: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
		if Blocks.is_solid(world.get_block(pos + d)):
			return true
	return false


func _intersects_a_player(pos: Vector3i) -> bool:
	var block := AABB(Vector3(pos), Vector3.ONE)
	for id: int in players:
		if players[id].body_aabb().intersects(block):
			return true
	return false


## Applique le changement sur le monde du serveur et le diffuse aux clients.
func _set_block(pos: Vector3i, block_id: int) -> void:
	world.apply_block_change(pos, block_id)
	# Le monde du serveur est aussi celui du joueur local : on n'envoie qu'aux
	# joueurs distants entrés dans la partie.
	for id: int in players:
		if id != WS.SERVER_PEER_ID:
			game.receive_block_change.rpc_id(id, pos, block_id)


## Renvoie au joueur la vraie valeur du bloc, pour annuler sa prédiction.
func _reject(peer_id: int, pos: Vector3i) -> void:
	if peer_id != WS.SERVER_PEER_ID and players.has(peer_id) and World.is_inside_world(pos):
		game.receive_block_change.rpc_id(peer_id, pos, world.get_block(pos))


func _send_inventory(p: ServerPlayer) -> void:
	game.receive_inventory.rpc_id(p.peer_id, p.inventory.to_dict())


# --- Sauvegarde -----------------------------------------------------------------

func save_all() -> void:
	# Le monde peut déjà avoir été libéré (retour au menu, qui a sauvegardé avant).
	if save == null or not is_instance_valid(world):
		return
	save.last_played_at = Time.get_datetime_string_from_system(true)
	var err := save.store_to_disk()
	if err == OK:
		err = save.store_chunk_edits(world.edits)
	for id: int in players:
		var p: ServerPlayer = players[id]
		if err == OK:
			err = save.store_player(p.key, p.to_dict())
	if err != OK:
		push_error("Sauvegarde du monde « %s » impossible (erreur %d)" % [save.world_name, err])


func _exit_tree() -> void:
	save_all()
