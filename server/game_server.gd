class_name GameServer
extends Node
## Logique serveur (autoritaire). Ne fait rien sur un client qui a rejoint.
##
## - Charge ou crée le monde, ses modifications et les joueurs.
## - Accueille les joueurs (pseudo + jeton) ou refuse en expliquant pourquoi.
## - Envoie à chaque joueur la seed et les modifications (pas le terrain).
## - Diffuse la position de chaque joueur à tous les autres.
## - Fait vivre les radeaux (VehicleManager) et diffuse leur état.
## - Valide chaque action (casser, poser) puis la diffuse à tous.
## - Sauvegarde régulièrement (chunks modifiés, joueurs, world.json).

signal world_ready(save: WorldSave)
## Émis après chaque action validée ou refusée (utile pour les tests et les logs).
signal block_action(peer_id: int, action: String, pos: Vector3i, refusal: String)

## Nœud de partie qui reçoit les RPC côté client (receive_world_info, etc.).
## Il doit avoir le même chemin sur le serveur et sur les clients.
@export var game: Node
@export var world: World

## Clé de l'hôte avant les pseudos (jalon 2) : sa sauvegarde est reprise par
## l'hôte si son pseudo n'en a pas encore.
const LEGACY_HOST_KEY := "hote"

var save: WorldSave
var spawn_point := Vector3.ZERO
var players := {} # peer_id (int) -> ServerPlayer
## Empreinte du relief, envoyée aux clients (voir WorldShape.fingerprint).
var fingerprint := ""
var vehicles: VehicleManager
var _autosave_timer: Timer
var _sync_timer: Timer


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
	fingerprint = world.shape.fingerprint()
	vehicles = VehicleManager.new(world)
	vehicles.load_save(save.load_rafts())
	print("[Serveur] Monde « %s », seed %d, %d bloc(s) modifié(s), apparition %s"
		% [save.world_name, save.world_seed, edits.get_edit_count(), spawn_point])

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	_autosave_timer = Timer.new()
	_autosave_timer.wait_time = WS.AUTOSAVE_INTERVAL
	_autosave_timer.timeout.connect(save_all)
	add_child(_autosave_timer)
	_autosave_timer.start()

	_sync_timer = Timer.new()
	_sync_timer.wait_time = 1.0 / WS.PLAYER_SYNC_RATE
	_sync_timer.timeout.connect(_broadcast_player_states)
	add_child(_sync_timer)
	_sync_timer.start()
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


# Accueil en deux temps. Les signatures de request_hello, receive_hello et
# request_join ne doivent JAMAIS changer (un RPC dont le nombre d'arguments
# diffère est ignoré par Godot, sans message) : tout passe dans un
# dictionnaire qui commence par la version du protocole.

## 1. Le client a chargé la scène de partie : on lui dit quelle version on
## parle et l'identifiant du monde (pour calculer sa preuve d'identité).
@rpc("any_peer", "call_local", "reliable")
func request_hello() -> void:
	var peer_id := _sender()
	if is_running() and not players.has(peer_id):
		game.receive_hello.rpc_id(peer_id, {"protocol": WS.PROTOCOL_VERSION, "world_uid": save.uid})


## 2. Le client demande à entrer : {protocol, nickname, proof}. `proof`
## (PlayerToken.proof) prouve qu'il est le propriétaire de ce pseudo sur ce
## monde. Le joueur local du serveur (peer 1) passe par le même chemin.
@rpc("any_peer", "call_local", "reliable")
func request_join(data: Dictionary) -> void:
	var peer_id := _sender()
	if not is_running() or players.has(peer_id):
		return
	var protocol := int(data.get("protocol", 0))
	var proof := str(data.get("proof", ""))
	var nickname := str(data.get("nickname", ""))
	var refusal := check_join(peer_id, protocol, proof, nickname)
	if not refusal.is_empty():
		print("[Serveur] Entrée refusée à %d (%s) : %s" % [peer_id, nickname, refusal])
		game.receive_join_refused.rpc_id(peer_id, refusal)
		if peer_id != WS.SERVER_PEER_ID:
			# Laisser le message arriver avant de couper.
			get_tree().create_timer(WS.REFUSED_DISCONNECT_DELAY).timeout.connect(func() -> void:
				if multiplayer.multiplayer_peer != null and multiplayer.get_peers().has(peer_id):
					multiplayer.multiplayer_peer.disconnect_peer(peer_id))
		return
	_add_player(peer_id, proof, Nickname.normalize(nickname))


## Renvoie "" si le joueur peut entrer, sinon la raison (affichée au joueur).
func check_join(peer_id: int, protocol: int, proof: String, nickname: String) -> String:
	if protocol != WS.PROTOCOL_VERSION:
		return "Version du jeu différente de celle de l'hôte (hôte : %d, toi : %d). Mettez le jeu à jour." \
			% [WS.PROTOCOL_VERSION, protocol]
	if not PlayerToken.is_valid_proof(proof):
		return "Identité du joueur invalide."
	var nick := Nickname.normalize(nickname)
	if nick.is_empty():
		return "Pseudo invalide : %d à %d lettres, chiffres, espaces, « - » ou « _ »." \
			% [WS.NICKNAME_MIN_LENGTH, WS.NICKNAME_MAX_LENGTH]
	var key := Nickname.key_of(nick)
	for id: int in players:
		var other: ServerPlayer = players[id]
		if other.key == key and (other.proof != proof or id == WS.SERVER_PEER_ID or peer_id == WS.SERVER_PEER_ID):
			return "Le pseudo « %s » est déjà utilisé dans cette partie." % other.nickname
	if not ServerPlayer.proof_matches(save.load_player(key), proof, save.uid):
		return "Le pseudo « %s » appartient à un autre joueur de ce monde. Choisis-en un autre." % nick
	return ""


func _on_peer_disconnected(peer_id: int) -> void:
	print("[Serveur] Joueur %d déconnecté" % peer_id)
	_remove_player(peer_id)


## Sauvegarde le joueur, l'oublie et prévient les autres. Renvoie false s'il
## n'était pas dans la partie.
func _remove_player(peer_id: int) -> bool:
	var p := get_player(peer_id)
	if p == null:
		return false
	save.store_player(p.key, p.to_dict())
	players.erase(peer_id)
	vehicles.stop_driving(peer_id)
	for id: int in players:
		game.receive_player_left.rpc_id(id, peer_id)
	return true


func _add_player(peer_id: int, proof: String, nickname: String) -> void:
	var p := ServerPlayer.new(peer_id, nickname, proof)
	_take_over_key(p.key)
	var data := save.load_player(p.key)
	if data.is_empty() and peer_id == WS.SERVER_PEER_ID:
		# Monde d'avant les pseudos : l'hôte reprend sa sauvegarde, une seule
		# fois (elle est ensuite mise de côté).
		data = save.load_player(LEGACY_HOST_KEY)
		if not data.is_empty():
			save.archive_player(LEGACY_HOST_KEY)
	if data.is_empty():
		p.position = spawn_point
	else:
		p.load_dict(data)
	p.start_tracking(Time.get_ticks_msec())
	var roster: Array = []
	for id: int in players:
		var other: ServerPlayer = players[id]
		roster.append({"id": id, "nickname": other.nickname, "state": other.network_state()})
	players[peer_id] = p
	save.store_player(p.key, p.to_dict()) # le pseudo est à lui dès maintenant
	print("[Serveur] « %s » entre dans la partie (connexion %d)" % [p.nickname, peer_id])
	game.receive_world_info.rpc_id(peer_id, {
		# En texte : un entier 64 bits survit ainsi à tous les encodages.
		"seed": str(save.world_seed),
		# Version du générateur de ce programme (pas celle notée à la création
		# du monde) : c'est elle qui produit le terrain de l'hôte.
		"worldgen_version": WS.WORLDGEN_VERSION,
		"fingerprint": fingerprint,
		"edits": world.edits.to_network(),
		"spawn": p.position,
		"look": [p.yaw, p.pitch],
		"inventory": p.inventory.to_dict(),
		"players": roster,
		"rafts": _raft_entries(),
	})
	for id: int in players:
		if id != peer_id:
			game.receive_player_joined.rpc_id(id, peer_id, p.nickname, p.network_state())



# --- Actions des joueurs (RPC client -> serveur) ------------------------------------

## Le joueur `sender` veut casser le bloc en `pos`. `player_pos` est sa
## position au moment du clic : les envois réguliers (report_position) ne sont
## pas ordonnés avec cette demande et peuvent avoir jusqu'à 1/10 s de retard,
## ce qui ferait refuser à tort une action au bord de la portée ou un bloc posé
## sous ses pieds en sautant. Elle reste bridée comme les autres envois.
@rpc("any_peer", "call_local", "reliable")
func request_break(pos: Vector3i, player_pos: Vector3) -> void:
	_update_position(_sender(), player_pos)
	handle_break(_sender(), pos)


## Le joueur veut poser `block_id` en `pos` (voir request_break pour `player_pos`).
@rpc("any_peer", "call_local", "reliable")
func request_place(pos: Vector3i, block_id: int, player_pos: Vector3) -> void:
	_update_position(_sender(), player_pos)
	handle_place(_sender(), pos, block_id)


## Position et regard du joueur, envoyés régulièrement (portée, collisions,
## affichage chez les autres).
@rpc("any_peer", "call_local", "unreliable_ordered")
func report_position(pos: Vector3, yaw: float = 0.0, pitch: float = 0.0) -> void:
	_update_position(_sender(), pos)
	var p := get_player(_sender())
	if p != null:
		p.set_look(yaw, pitch)


func _update_position(peer_id: int, pos: Vector3) -> void:
	var p := get_player(peer_id)
	if p != null:
		p.accept_reported_position(pos, Time.get_ticks_msec())


## Un joueur revient (même pseudo, même jeton, vérifié par check_join) alors
## que son ancienne connexion est encore là : en général elle est morte
## (plantage, réseau coupé) sans que le serveur l'ait encore vue partir. La
## nouvelle connexion prend la place : l'ancienne est sauvegardée (son état
## sera rechargé) puis déconnectée. Revient l'id de l'ancienne connexion, ou 0.
func _take_over_key(key: String) -> int:
	for id: int in players.keys():
		var old: ServerPlayer = players[id]
		if old.key != key or id == WS.SERVER_PEER_ID:
			continue
		_remove_player(id)
		if multiplayer.get_peers().has(id):
			multiplayer.multiplayer_peer.disconnect_peer(id)
		print("[Serveur] « %s » revient : l'ancienne connexion %d est remplacée" % [old.nickname, id])
		return id
	return 0


## Envoie à chaque joueur la position et le regard de tous les joueurs.
func _broadcast_player_states() -> void:
	if not vehicles.rafts.is_empty():
		var raft_states := vehicles.states()
		for id: int in players:
			game.receive_rafts_state.rpc_id(id, raft_states)
	if players.size() < 2:
		return
	var states: Array = []
	for id: int in players:
		states.append(players[id].network_state())
	for id: int in players:
		game.receive_players_state.rpc_id(id, states)


func _physics_process(delta: float) -> void:
	if is_running():
		_release_far_drivers()
		vehicles.step(delta, Time.get_ticks_msec())


## Un barreur doit rester sur son radeau : s'il s'en éloigne, il lâche la
## barre. (Un joueur qui se déconnecte la lâche dans _remove_player.)
func _release_far_drivers() -> void:
	for id: int in vehicles.rafts:
		var r: VehicleManager.RaftData = vehicles.rafts[id]
		if r.driver_peer == 0:
			continue
		var p := get_player(r.driver_peer)
		if p != null and not VehicleManager.is_near(r, p.position, WS.RAFT_HELM_RELEASE_DISTANCE):
			_release_helm(r, "tu t'es éloigné du radeau")


## Retire la barre au barreur actuel de `raft` et le prévient.
func _release_helm(raft: VehicleManager.RaftData, reason: String) -> void:
	var peer_id := raft.driver_peer
	vehicles.stop_driving(peer_id)
	if players.has(peer_id):
		game.receive_drive_status.rpc_id(peer_id, 0)
		_raft_refusal(peer_id, reason)


# --- Radeaux (RPC client -> serveur) ---------------------------------------------------

## Le joueur appelle son radeau sur l'eau en `point`, cap `yaw`.
@rpc("any_peer", "call_local", "reliable")
func request_summon_raft(point: Vector3, yaw: float) -> void:
	handle_summon_raft(_sender(), point, yaw)


func handle_summon_raft(peer_id: int, point: Vector3, yaw: float) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	if vehicles.raft_driven_by(peer_id) != null:
		return _raft_refusal(peer_id, "lâche d'abord la barre")
	var previous_driver := 0
	var own := vehicles.raft_of_owner(p.key)
	if own != null:
		previous_driver = own.driver_peer
	var result := vehicles.summon(p, point, yaw)
	if result[0] != "":
		return _raft_refusal(peer_id, result[0])
	var raft: VehicleManager.RaftData = result[1]
	# Le propriétaire rappelle son radeau : celui qui était à la barre la perd.
	if previous_driver != 0 and raft.driver_peer == previous_driver:
		_release_helm(raft, "%s a rappelé son radeau" % p.nickname)
	for id: int in players:
		game.receive_raft_placed.rpc_id(id, raft.state(), raft.owner_name)
	return ""


## Le joueur prend la barre du radeau `raft_id`.
@rpc("any_peer", "call_local", "reliable")
func request_drive(raft_id: int) -> void:
	handle_drive(_sender(), raft_id)


func handle_drive(peer_id: int, raft_id: int) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	var raft := vehicles.get_raft(raft_id)
	var previous_driver := raft.driver_peer if raft != null else 0
	var refusal := vehicles.start_driving(p, raft_id)
	if refusal != "":
		return _raft_refusal(peer_id, refusal)
	# Le propriétaire a repris la barre de son radeau.
	if previous_driver != 0 and previous_driver != peer_id and players.has(previous_driver):
		game.receive_drive_status.rpc_id(previous_driver, 0)
		_raft_refusal(previous_driver, "%s a repris la barre de son radeau" % p.nickname)
	game.receive_drive_status.rpc_id(peer_id, raft_id)
	return ""


@rpc("any_peer", "call_local", "reliable")
func request_stop_driving() -> void:
	if not is_running():
		return
	var peer_id := _sender()
	if vehicles.stop_driving(peer_id) != 0 and players.has(peer_id):
		game.receive_drive_status.rpc_id(peer_id, 0)


## Consignes du barreur (avancer/reculer, tourner), entre -1 et 1.
@rpc("any_peer", "call_local", "unreliable_ordered")
func request_raft_input(throttle: float, turn: float) -> void:
	if not is_running():
		return
	vehicles.set_input(_sender(), throttle, turn, Time.get_ticks_msec())


func _raft_refusal(peer_id: int, reason: String) -> String:
	if players.has(peer_id):
		game.receive_message.rpc_id(peer_id, "Radeau : %s." % reason)
	return reason


func _raft_entries() -> Array:
	var out: Array = []
	for id: int in vehicles.rafts:
		var r: VehicleManager.RaftData = vehicles.rafts[id]
		out.append({"state": r.state(), "owner_name": r.owner_name})
	return out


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
		elif not p.inventory.can_add(Blocks.drop_of(current)):
			refusal = "inventaire plein" # sinon le bloc serait perdu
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
		elif vehicles.occupies_block(pos):
			refusal = "un radeau est là"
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
	# Distance au point le plus proche du bloc, comme le rayon du client qui
	# s'arrête sur la face touchée (le centre peut être 0,87 plus loin).
	var eye := p.eye_position()
	var nearest := eye.clamp(Vector3(pos), Vector3(pos) + Vector3.ONE)
	if eye.distance_to(nearest) > WS.PLAYER_REACH + WS.REACH_TOLERANCE:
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
	# On tente chaque partie même si une autre a échoué, en gardant la 1re erreur.
	var errors: Array[Error] = [save.store_to_disk(), save.store_chunk_edits(world.edits),
		save.store_rafts(vehicles.to_save())]
	for id: int in players:
		var p: ServerPlayer = players[id]
		errors.append(save.store_player(p.key, p.to_dict()))
	var err := OK
	for e in errors:
		if e != OK:
			err = e
			break
	if err != OK:
		push_error("Sauvegarde du monde « %s » impossible (erreur %d)" % [save.world_name, err])


## Arrête le serveur (retour au menu) : plus de diffusion ni de sauvegarde
## automatique. À appeler après save_all().
func shutdown() -> void:
	for t in [_autosave_timer, _sync_timer]:
		if t != null:
			t.stop()
	players.clear()
	save = null


func _exit_tree() -> void:
	save_all()
