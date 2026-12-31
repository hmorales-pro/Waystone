class_name GameServer
extends Node
## Logique serveur (autoritaire). Ne fait rien sur un client qui a rejoint.
##
## - Charge ou crée le monde, ses modifications et les joueurs.
## - Accueille les joueurs (pseudo + jeton) ou refuse en expliquant pourquoi.
## - Envoie à chaque joueur la seed et les modifications (pas le terrain).
## - Diffuse la position de chaque joueur à tous les autres.
## - Fait vivre les radeaux (VehicleManager) et diffuse leur état.
## - Gère les bases (BaseManager) : totems, zones protégées, réapparition.
## - Valide chaque action (casser, poser) puis la diffuse à tous, avec le
##   geste du joueur (le Passeur creuse, pose) ; garde le bloc tenu de chacun.
## - Valide et applique l'artisanat (recettes, établi ou totem à portée).
## - Fait avancer l'heure du monde (cycle jour/nuit) et l'envoie aux joueurs.
## - Applique les règles du monde (WorldRules, jalon 8) : sans vol libre, la
##   vitesse horizontale acceptée d'un joueur à pied est bridée.
## - Pose les pierres de chemin et la Pierre-Mère, une fois par monde, et
##   protège leurs zones ; valide les offrandes qui les rallument
##   (WaystoneKeeper, jalon 9).
## - Tient le carnet de route de chaque joueur (JournalKeeper, jalon 8) :
##   chaque action acceptée y est notée, puis envoyée au joueur.
## - Vérifie l'apparence de chaque joueur (Appearance.sanitize, jamais
##   sauvegardée) et relaie les émotes acceptées (jalon 8).
## - En Voyage, tient le corps de chaque Passeur (jalon 10) : chutes
##   mesurées d'après les positions reçues, forces, évanouissement qui
##   ramène chez soi avec tout le sac.
## - Fait vivre les bêtes (AnimalKeeper, jalon 10) : troupeaux éveillés
##   autour des joueurs, sans rien écrire dans le monde.
## - Sauvegarde régulièrement (chunks modifiés, joueurs, world.json).

signal world_ready(save: WorldSave)
## Émis après chaque action validée ou refusée (utile pour les tests et les logs).
signal tree_fell(tree: Felling, way: int) # un arbre vient de tomber (tests, sons du jalon 12)
signal block_action(peer_id: int, action: String, pos: Vector3i, refusal: String)
## Émis après chaque demande de fabrication, réussie (refusal = "") ou refusée.
signal craft_action(peer_id: int, key: String, refusal: String)
## Émis après chaque offrande à une pierre de chemin, acceptée (refusal = "")
## ou refusée (tests).
signal offer_action(peer_id: int, key: String, refusal: String)
## Émis après chaque demande sur une bête (« approcher », « frapper »),
## acceptée (refusal = "") ou non ; `beast` : clé de la bête, ou "" (tests).
signal animal_action(peer_id: int, action: String, beast: String, refusal: String)
## Émis après chaque demande de manger dans un monde où l'appétit compte,
## acceptée (refusal = "") ou refusée (tests).
signal eat_action(peer_id: int, item_key: String, refusal: String)
## Émis quand le geste d'une action acceptée est diffusé (tests).
signal gesture_relayed(peer_id: int, gesture: int)
## Émis quand une émote acceptée est relayée aux autres joueurs (tests).
signal emote_relayed(peer_id: int, key: String)
## Fin d'une émote en boucle annoncée aux autres (_end_emote), pour les tests.
signal emote_ended(peer_id: int)
## Un joueur s'est évanoui (Voyage, jalon 10), pour les tests.
signal fainted(peer_id: int)
## Le monde a été repris par un autre jeu, ou son dossier a disparu (`moved`) : plus rien
## ne s'y écrit, la partie est gardée dans une copie. Il faut revenir au menu.
signal world_taken(moved: bool)
## Le monde ne s'enregistre pas : au premier échec, puis toutes les
## WS.SAVE_FAILED_REMINDER s ; le jeu réessaie seul. `taken` : le monde a été repris, et la
## copie de cette partie ne se fait pas non plus.
signal save_failed(err: Error, taken: bool)
## Il s'enregistre de nouveau.
signal save_back
## Une copie de secours n'a pas pu se faire (`full` : faute de place). Dit une fois.
signal backup_failed(full: bool)
## Des morceaux du monde ne se lisaient plus : `report`, voir WorldMend.mend.
signal mended(report: Dictionary)

## Nœud de partie qui reçoit les messages côté client (receive_*, déclarés dans
## GameLink). Il doit avoir le même chemin sur le serveur et sur les clients.
@export var game: Node
@export var world: World
## Accueil des joueurs (nœud Game/Welcome) : leurs demandes d'entrée arrivent
## par lui, les réponses en partent. Absent d'un serveur d'essai, sans joueur.
@export var welcome: WelcomeLink

## Clé de l'hôte avant les pseudos (jalon 2) : sa sauvegarde est reprise par
## l'hôte si son pseudo n'en a pas encore.
const LEGACY_HOST_KEY := "hote"

## Le joueur local a dit « c'est moi » : il reprend le sac de son pseudo, dont la preuve
## vient d'un autre ordinateur (check_join).
var claim_local := false

var save: WorldSave
## Tient le monde, en fait des copies ; null pour un monde d'outil ou de test.
var guard: WorldGuard
## Pourquoi start a échoué, en clair pour le joueur ("" sinon) : le menu
## l'affiche (WorldSave.last_open_error).
var start_error := ""
## bases.json existait mais n'a pas pu être lu (voir start).
var _bases_unreadable := false
## rafts.json existait mais n'a pas pu être lu : ni chargé, ni réécrit (start).
var _rafts_unreadable := false
## vehicles.json existait mais n'a pas pu être lu : on ne bâtit pas à bord dans
## cette partie, et le fichier n'est pas réécrit (start).
var _vehicles_unreadable := false
var spawn_point := Vector3.ZERO
var players := {} # peer_id (int) -> ServerPlayer
## Empreinte du relief, envoyée aux clients (voir WorldShape.fingerprint).
var fingerprint := ""
var vehicles: VehicleManager
var bases: BaseManager
## Carnet de route (jalon 8) : nœud enfant, appelé à chaque action acceptée.
var journal_keeper: JournalKeeper
## Pierres de chemin (jalon 9) : nœud enfant, posées au démarrage.
var waystone_keeper: WaystoneKeeper
## Passages (jalon 11) : nœud enfant, les pierres de passage et qui est déjà venu où.
var travel_keeper: TravelKeeper
## Arbres qu'on coupe : nœud enfant, ce que les blocs ne disent pas d'eux.
var grove_keeper: GroveKeeper
## Bêtes (jalon 10) : nœud enfant, inactif dans un monde (ou une partie) sans
## bêtes.
var animal_keeper: AnimalKeeper
## Grandes créatures ; null si la règle est fausse.
var great_keeper: GreatKeeper
## Glanage (jalon 10) : ce que cachent les blocs d'origine.
var gleaner := Gleaner.new()
## Qui dort, et la nuit qui passe quand tous dorment.
var night_keeper := NightKeeper.new(self)
var _autosave_timer: Timer
var _sync_timer: Timer
var _animal_timer: Timer
var _time_timer: Timer
## Vrai tant que le joueur de l'hôte retient son souffle (en pause, seul dans sa partie) : il
## l'écrit ici lui-même, même programme, aucun message (Player.holds_breath). La tête sous
## l'eau, son souffle ne se compte alors pas, comme chez lui ; celui des autres, toujours.
var breath_held := false
## Heure du monde en jours écoulés (voir DayCycle) : avance dans
## _physics_process, sauvegardée dans world.json.
var world_time: float = WS.NEW_WORLD_TIME


## Charge (ou crée) le monde `world_name`. `requested_seed` et
## `rules_preset` (règles du monde) ne servent que pour un nouveau monde
## (seed null = aléatoire). `without_body` : choix unique de l'hôte pour un
## monde Voyage d'avant le jalon 10 (WorldSave.settle_body_choice), ignoré
## une fois la question réglée. `session_overrides` : réglages de cette
## partie seulement (WorldRules.session_overrides), jamais écrits. `must_exist`, `force` :
## voir WorldGuard.open. `options` : celles d'un nouveau monde (WorldRules.OPTIONS).
func start(world_name: String, requested_seed: Variant, rules_preset: String = WS.RULES_DEFAULT,
		without_body := false, session_overrides := {}, must_exist := false, force := false, options := {}) -> Error:
	assert(multiplayer.is_server(), "GameServer.start() appelé hors serveur")
	guard = WorldGuard.for_world(self, world_name)
	start_error = guard.open(world_name, must_exist, force) if guard != null else ""
	if not start_error.is_empty():
		return ERR_LOCKED
	save = WorldSave.load_or_create(world_name, requested_seed, rules_preset, guard, options)
	if save == null:
		start_error = WorldSave.last_open_error
		if guard != null:
			guard.close(false)
		return ERR_CANT_CREATE
	if save.settle_body_choice(without_body):
		save.store_to_disk()
	save.rules.session_overrides = session_overrides.duplicate(true)
	var edits := save.load_chunk_edits()
	world.setup(save.world_seed, edits)
	world_time = save.world_time
	spawn_point = world.shape.find_spawn_point()
	fingerprint = world.shape.fingerprint()
	vehicles = VehicleManager.new(world)
	vehicles.kept = func(r: VehicleManager.RaftData) -> Array[Rect2]: return bases.zones_of_others(r.owner_key)
	var saved_rafts: Variant = save.load_rafts()
	_rafts_unreadable = saved_rafts == null and save.has_file(WorldSave.RAFTS_FILE)
	if _rafts_unreadable:
		push_warning("%s illisible : les radeaux ne seront ni chargés ni réécrits dans cette partie" % WorldSave.RAFTS_FILE
			+ " (réparer le fichier, une copie est en %s.corrompu)" % WorldSave.RAFTS_FILE)
	vehicles.load_save(saved_rafts if saved_rafts is Array else [])
	# Leurs blocs ; et les radeaux eux-mêmes si rafts.json n'a pas pu les donner.
	var saved_vehicles: Variant = save.load_vehicles()
	_vehicles_unreadable = saved_vehicles == null and save.has_file(WorldSave.VEHICLES_FILE)
	if _vehicles_unreadable:
		push_warning("%s illisible ou plus récent : les radeaux n'ont que leur pont, on ne bâtit pas à bord et le fichier"
			% WorldSave.VEHICLES_FILE + " n'est pas réécrit dans cette partie (une copie est en %s.corrompu)" % WorldSave.VEHICLES_FILE)
	elif saved_vehicles != null:
		vehicles.load_vehicles(saved_vehicles, save.blocks_unknown)
	bases = BaseManager.new()
	bases.set_spawn(spawn_point)
	var saved_bases: Variant = save.load_bases()
	_bases_unreadable = saved_bases == null and save.has_file("bases.json")
	if _bases_unreadable:
		push_warning("bases.json illisible : les bases ne seront ni chargées ni réécrites dans cette partie"
			+ " (réparer le fichier, une copie est en bases.json.corrompu)")
	bases.load_save(saved_bases)
	_drop_bases_without_totem()
	# Pierres de chemin : posées (ou relues) après les radeaux et les bases,
	# avant toute arrivée de joueur ; elles partent avec world_info["edits"].
	waystone_keeper = WaystoneKeeper.new()
	waystone_keeper.name = "WaystoneKeeper"
	waystone_keeper.server = self
	add_child(waystone_keeper)
	waystone_keeper.setup()
	travel_keeper = TravelKeeper.new()
	travel_keeper.name = "TravelKeeper"
	travel_keeper.server = self
	add_child(travel_keeper)
	travel_keeper.setup()
	grove_keeper = GroveKeeper.new()
	grove_keeper.name = "GroveKeeper"
	grove_keeper.server = self
	add_child(grove_keeper)
	grove_keeper.setup()
	# Bêtes : après les radeaux, les bases et les pierres, dont elles évitent
	# les places.
	animal_keeper = AnimalKeeper.new()
	animal_keeper.name = "AnimalKeeper"
	animal_keeper.server = self
	add_child(animal_keeper)
	animal_keeper.setup(_bases_unreadable)
	waystone_keeper.settle_riddles()
	if rules().great_beasts_enabled():
		great_keeper = GreatKeeper.new()
		great_keeper.name = "GreatKeeper"
		great_keeper.server = self
		add_child(great_keeper)
		great_keeper.setup(_bases_unreadable)
	journal_keeper = JournalKeeper.new()
	journal_keeper.name = "JournalKeeper"
	journal_keeper.server = self
	add_child(journal_keeper)
	print("[Serveur] Monde « %s », seed %d, %d bloc(s) modifié(s), apparition %s, règles : %s"
		% [save.world_name, save.world_seed, edits.get_edit_count(), spawn_point, save.rules.display_name()])

	if welcome != null:
		welcome.hello_requested.connect(_on_hello_requested)
		welcome.join_requested.connect(_on_join_requested)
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

	# Bêtes : un instantané pour chaque joueur (rien sans bêtes).
	if animal_keeper.enabled:
		_animal_timer = Timer.new()
		_animal_timer.wait_time = 1.0 / WS.ANIMAL_SYNC_RATE
		_animal_timer.timeout.connect(animal_keeper.broadcast)
		add_child(_animal_timer)
		_animal_timer.start()

	_time_timer = Timer.new()
	_time_timer.wait_time = WS.TIME_SYNC_INTERVAL
	_time_timer.timeout.connect(_broadcast_time)
	add_child(_time_timer)
	_time_timer.start()
	world_ready.emit(save)

	return OK


func is_running() -> bool:
	return save != null


func get_player(peer_id: int) -> ServerPlayer:
	return players.get(peer_id)


## Règles du monde (choisies à la création, fixes pendant la partie).
func rules() -> WorldRules:
	return save.rules if save != null else WorldRules.new()


# --- Connexions ------------------------------------------------------------------

func _on_peer_connected(peer_id: int) -> void:
	# On attend que le client ait chargé sa scène et se présente
	# (WelcomeLink.request_hello) avant de lui envoyer quoi que ce soit.
	print("[Serveur] Joueur %d connecté" % peer_id)


# Accueil en deux temps, par les seuls messages de WelcomeLink (nœud
# Game/Welcome), qui ne changent JAMAIS : tout passe dans des dictionnaires qui
# commencent par la version du protocole.

## 1. Le client a chargé la scène de partie : on lui dit quelle version on
## parle et l'identifiant du monde (pour calculer sa preuve d'identité).
func _on_hello_requested(peer_id: int) -> void:
	if is_running() and not players.has(peer_id):
		welcome.receive_hello.rpc_id(peer_id, {"protocol": WS.PROTOCOL_VERSION, "world_uid": save.uid})


## 2. Le client demande à entrer : {protocol, worldgen_version, nickname,
## proof, appearance}. `proof` (PlayerToken.proof) prouve qu'il est le
## propriétaire de ce pseudo sur ce monde ; `appearance` (protocole 16) vient
## de son profil, elle est rendue valide (jamais refusée). Le joueur local du
## serveur (peer 1) passe par le même chemin.
func _on_join_requested(peer_id: int, data: Dictionary) -> void:
	if not is_running() or players.has(peer_id):
		return
	var protocol := int(data.get("protocol", 0))
	var proof := str(data.get("proof", ""))
	var nickname := str(data.get("nickname", ""))
	var worldgen := int(data.get("worldgen_version", -1))
	var refusal := check_join(peer_id, protocol, proof, nickname, worldgen)
	if not refusal.is_empty():
		print("[Serveur] Entrée refusée à %d (%s) : %s" % [peer_id, nickname, refusal])
		welcome.receive_join_refused.rpc_id(peer_id, refusal)
		if peer_id != WS.SERVER_PEER_ID:
			# Laisser le message arriver avant de couper.
			get_tree().create_timer(WS.REFUSED_DISCONNECT_DELAY).timeout.connect(func() -> void:
				if multiplayer.multiplayer_peer != null and multiplayer.get_peers().has(peer_id):
					multiplayer.multiplayer_peer.disconnect_peer(peer_id))
		return
	_add_player(peer_id, proof, Nickname.normalize(nickname), data.get("appearance"))


## Renvoie "" si le joueur peut entrer, sinon la raison (affichée au joueur).
## `worldgen` : WS.WORLDGEN_VERSION du client (sinon il verrait un autre relief
## que celui que le serveur valide).
func check_join(peer_id: int, protocol: int, proof: String, nickname: String,
		worldgen: int = WS.WORLDGEN_VERSION) -> String:
	if protocol != WS.PROTOCOL_VERSION:
		return "Version du jeu différente de celle de l'hôte (hôte : %d, toi : %d). Mettez le jeu à jour." \
			% [WS.PROTOCOL_VERSION, protocol]
	if worldgen != WS.WORLDGEN_VERSION:
		return "Version du monde différente de celle de l'hôte (hôte : %d, toi : %d). Mettez le jeu à jour." \
			% [WS.WORLDGEN_VERSION, worldgen]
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
	if save.is_player_unreadable(key):
		# Ni nouveau joueur (il perdrait tout, fichier écrasé), ni pseudo libre.
		return WorldTexts.BAG_UNREADABLE % nick
	if is_bag_elsewhere(peer_id, key, proof):
		return WorldTexts.BAG_ELSEWHERE % nick if peer_id == WS.SERVER_PEER_ID \
			else "Le pseudo « %s » appartient à un autre joueur de ce monde. Choisis-en un autre." % nick
	return ""


## Vrai si le sac de ce pseudo est à une autre preuve, et que ce joueur ne peut pas le
## reprendre sans rien dire. Le joueur local, lui, peut dire « c'est moi » (claim_local).
func is_bag_elsewhere(peer_id: int, key: String, proof: String) -> bool:
	return not ServerPlayer.proof_matches(save.load_player(key), proof, save.uid) and not _is_the_owner(peer_id)


## Vrai pour le joueur local d'un monde où personne d'autre n'a joué : apporté d'un autre
## ordinateur, ou jeton perdu, son sac reste le sien. Jamais pour un invité.
func _is_the_owner(peer_id: int) -> bool:
	return peer_id == WS.SERVER_PEER_ID and (claim_local or (not save.had_guests and save.player_keys().size() == 1))


func _on_peer_disconnected(peer_id: int) -> void:
	print("[Serveur] Joueur %d déconnecté" % peer_id)
	_remove_player(peer_id)


## Sauvegarde le joueur, l'oublie et prévient les autres. Renvoie false s'il
## n'était pas dans la partie.
func _remove_player(peer_id: int) -> bool:
	var p := get_player(peer_id)
	if p == null:
		return false
	players.erase(peer_id)
	_say_goodbye(p)
	return true


## `p` n'est plus dans `players`.
func _say_goodbye(p: ServerPlayer) -> void:
	save.store_player(p.key, p.to_dict())
	journal_keeper.player_left(p.peer_id)
	animal_keeper.player_left(p)
	vehicles.stop_driving(p.peer_id)
	for id: int in players:
		game.receive_player_left.rpc_id(id, p.peer_id)


## L'hôte est coupé du réseau (Game._on_host_cut_off) : tous les autres partent d'un coup,
## sauvegardés, sans que rien soit envoyé à ceux qu'on ne joint plus.
func drop_guests() -> void:
	var gone: Array = players.values().filter(func(p: ServerPlayer) -> bool: return p.peer_id != WS.SERVER_PEER_ID)
	for p: ServerPlayer in gone:
		players.erase(p.peer_id)
	for p: ServerPlayer in gone:
		_say_goodbye(p)


## Le joueur qui entre, prêt (sauvegarde reprise, apparence `appearance`
## rendue valide ; une ancienne connexion du même pseudo est remplacée),
## sans encore l'ajouter à la partie ni lui envoyer le monde.
func new_player(peer_id: int, proof: String, nickname: String, appearance: Variant) -> ServerPlayer:
	var p := ServerPlayer.new(peer_id, nickname, proof)
	p.set_appearance(appearance)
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
		if waystone_keeper != null:
			p.set_look(waystone_keeper.first_look(spawn_point), 0.0)
	else:
		p.load_dict(data)
		p.animal_gifts.prune(DayCycle.day_number(world_time))
		# Parti à bord d'un radeau : il y revient, où que le radeau soit allé. Sinon,
		# sauvegardé dans une pierre de chemin posée depuis : remonté au-dessus ; dans un
		# arbre qui a repoussé depuis, ou là où le dragon s'est recouché : à côté.
		if not _put_back_aboard(p) and waystone_keeper != null:
			waystone_keeper.unstick(p)
			grove_keeper.unstick(p)
			if great_keeper != null:
				great_keeper.unstick(p)
			var beside: Variant = _turtle().beside(p) if _turtle() != null else null
			if beside != null: # il nageait là où elle dort
				p.position = beside
	# Base de réapparition retirée (ou invitation retirée) pendant son absence.
	if p.home_base != 0 and not _bases_unreadable and not _is_member_of(p, p.home_base):
		p.home_base = 0
	if _has_lost_home_aboard(p):
		p.home_aboard = ""
	if travel_keeper != null:
		travel_keeper.settle(p, not data.is_empty())
	# Corps du Passeur (Voyage, jalon 10) : plein à la première entrée (carte
	# d'annonce, une fois) ; jamais créé en Balade.
	if p.body == null and rules().body_enabled():
		p.body = Body.new()
		p.body_new = true
	p.start_tracking(Time.get_ticks_msec())
	return p


func _add_player(peer_id: int, proof: String, nickname: String, appearance: Variant) -> void:
	var p := new_player(peer_id, proof, nickname, appearance)
	var roster := roster_for(peer_id)
	players[peer_id] = p
	p.worn_told = p.worn() # chacun va l'apprendre avec son arrivée
	# Carnet : reprise d'un joueur d'avant le carnet, jour de voyage (avant
	# world_info, qui envoie le carnet).
	journal_keeper.player_joined(p)
	save.store_player(p.key, p.to_dict()) # le pseudo est à lui dès maintenant
	print("[Serveur] « %s » entre dans la partie (connexion %d)" % [p.nickname, peer_id])
	game.receive_world_info.rpc_id(peer_id, world_info_for(p, roster))
	if _great_is_news(p):
		p.great["told"] = true
	p.body_new = false # la carte d'annonce est partie avec world_info
	# Son radeau n'a que son pont d'origine : ce qu'il y a bâti n'est pas perdu.
	var own := vehicles.raft_of_owner(p.key)
	if own != null and _keeps_unread(own):
		_raft_refusal(peer_id, BUILD_UNREAD)
	# Absent quand la Pierre-Mère s'est embrasée : l'épilogue lui arrive
	# maintenant, APRÈS world_info (« Pendant ton absence… », une fois).
	if waystone_keeper != null:
		waystone_keeper.player_entered(p)
	for id: int in players:
		if id != peer_id:
			game.receive_player_joined.rpc_id(id, p.network_entry())


## Les autres joueurs, tels que les voit `peer_id` qui arrive (entrées
## ServerPlayer.network_entry : apparence, émote en boucle en cours…).
func roster_for(peer_id: int) -> Array:
	var roster: Array = []
	for id: int in players:
		if id != peer_id:
			roster.append((players[id] as ServerPlayer).network_entry())
	return roster


## Ce que reçoit un joueur qui arrive (receive_world_info) : de quoi générer
## le monde, son état à lui, les autres joueurs (`roster`), les radeaux, les
## bases, l'heure du monde, les règles, son carnet de route et les
## découvertes du monde.
func world_info_for(p: ServerPlayer, roster: Array) -> Dictionary:
	return {
		# En texte : un entier 64 bits survit ainsi à tous les encodages.
		"seed": str(save.world_seed),
		# Version du générateur de ce programme (pas celle notée à la création
		# du monde) : c'est elle qui produit le terrain de l'hôte.
		"worldgen_version": WS.WORLDGEN_VERSION,
		"fingerprint": fingerprint,
		"edits": world.edits.to_network(),
		"spawn": p.position,
		"look": [p.yaw, p.pitch],
		"inventory": p.inventory.to_network(),
		"hotbar": p.hotbar,
		"players": roster,
		# Radeaux et leurs blocs (protocole 33).
		"vehicles": _vehicle_entries(),
		"bases": _base_entries(),
		"home_base": p.home_base,
		# Radeau de son chez-soi, et radeau où il se trouve (protocole 34) : 0, à terre.
		"home_raft": _home_raft_id(p),
		"home_bed": p.home_bed,
		"aboard": [p.raft_id, p.raft_local],
		"time": world_time,
		# Préréglage et valeurs résolues (jalon 8, protocole 13).
		"rules": rules().to_network(),
		# Carnet de route (jalon 8, protocole 14) : le sien (sans ce que ce
		# jeu ne connaît pas), « découvert d'abord par… », et si un second
		# pseudo est déjà venu.
		"journal": p.journal.to_network(),
		"discoveries": save.discoveries.to_network(),
		"had_guests": save.had_guests,
		# Point d'arrivée du monde (protocole 15) : « vu pour la première
		# fois à 610 m du point d'arrivée » dans le carnet à l'écran.
		"arrival": spawn_point,
		# Son apparence vérifiée (protocole 16) : son ombre, ses bras et sa
		# troisième personne montrent la même que les autres voient.
		"appearance": p.appearance,
		# Ce qu'il porte sur lui (protocole 47).
		"equipment": p.worn(),
		# Pierres de chemin et Pierre-Mère (protocole 17) : la carte, le
		# carnet et les refus prévus (zones protégées) ; vides sans état.
		# La Mère complète (protocole 19) : embrasée, quel jour, à quelle
		# heure (l'aurore), par qui ; jamais les absents.
		"waystones": waystone_keeper.network_state() if waystone_keeper != null else {"stones": [], "mother": null},
		# Corps du Passeur (protocole 21) : forces, appétit, et « new » à la
		# première entrée dans un monde Voyage ; null sans corps (Balade).
		"body": body_info(p),
		# Bêtes (protocole 23) : s'il y en a dans cette partie, et la table des
		# espèces (clés) que désignent les instantanés (receive_animals_state).
		"animals": animal_keeper.network_info(),
		# Grandes créatures (protocole 42) : leur horloge et ce qu'elles font ; null sans elles.
		"great": great_keeper.network_state() if great_keeper != null else null,
		# L'annonce de leur option, à qui ne l'a pas encore lue dans ce monde.
		"great_new": _great_is_news(p),
		# Passages (protocole 38) : {visited, told}, les bases où il est déjà venu et ce
		# qu'on lui en avait dit ; null si bases.json est illisible.
		"passages": travel_keeper.info_for(p),
		# Arbres abattus qui repoussent (protocole 44) : [[x, z, jour de la chute], …].
		"stumps": grove_keeper.network_state(),
	}


## Vrai si ce monde a l'option « Grandes créatures » et que `p` ne l'a pas encore lu. Pas
## pour un essai (réglage de la partie), qui a ses propres mots, ni quand elles se taisent
## (fichier illisible, place remise à plus tard).
func _great_is_news(p: ServerPlayer) -> bool:
	return great_keeper != null and great_keeper.status in [GreatKeeper.Status.ACTIVE, GreatKeeper.Status.SEARCHING] \
		and not rules().session_overrides.has(WS.RULE_GREAT_BEASTS) and p.great_can_be_told()


## Corps du joueur envoyé avec le monde : {health, appetite, new}, ou null
## sans corps actif (Balade, corps coupé par l'hôte).
func body_info(p: ServerPlayer) -> Variant:
	if p.body == null or not rules().body_enabled():
		return null
	return {"health": p.body.health, "appetite": p.body.appetite, "new": p.body_new}


# --- Actions des joueurs (RPC client -> serveur) ------------------------------------

## Demandes qui ont une cadence (ServerPlayer.takes_raft_turn) : chacune refait la forme
## d'un radeau, ou lui cherche une place. Une main ne l'atteint jamais, rien n'est dit.
const RAFT_PACED: Array[StringName] = [&"request_raft_break", &"request_raft_place", &"request_summon_raft"]


## Première ligne de CHAQUE demande (testé), avec le nom de cette demande :
## 	if not _admit(&"request_…"):
## 		return
## Vrai si la partie est en cours et si l'expéditeur y est entré, joueur local
## (peer 1) compris ; sinon la demande est ignorée sans un mot : connexion pas
## encore entrée, ou message arrivé après le départ ou l'arrêt. Une condition
## commune à toutes les demandes s'ajoute ici, jamais dans chacune : `request`
## dit laquelle est freinée (RAFT_PACED ; les autres au jalon 13) ou interdite à
## terre (jalon 15). Les handle_* s'appellent aussi sans passer par ici (tests, mods
## plus tard) : ils gardent leur réponse à un joueur inconnu.
## À prévoir ce jour-là (docs/plan_jalon13.md §4.12) :
## - casser et poser ne pourront plus se taire : l'écran du joueur a déjà changé
##   le bloc (BlockInteraction._predict). `_admit` n'a pas la position : c'est la
##   demande qui rendra le vrai bloc, `_reject(_sender(), pos)` avant `return` ;
## - la suite du monde ou des packs vient d'un joueur accepté mais pas encore
##   entré (« en arrivée ») : `_admit` l'admettra de lui, et de lui seul.
func _admit(request: StringName) -> bool:
	return is_running() and players.has(_sender()) \
		and (request not in RAFT_PACED or get_player(_sender()).takes_raft_turn(Time.get_ticks_msec()))


## Qui envoie la demande en cours.
func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	# Appel local (solo / hôte) : l'expéditeur est le serveur lui-même.
	return id if id != 0 else WS.SERVER_PEER_ID


## Le joueur `sender` veut casser le bloc en `pos`. `player_pos` est sa
## position au moment du clic : les envois réguliers (report_position) ne sont
## pas ordonnés avec cette demande et peuvent avoir jusqu'à 1/10 s de retard,
## ce qui ferait refuser à tort une action au bord de la portée ou un bloc posé
## sous ses pieds en sautant. Elle reste bridée comme les autres envois.
@rpc("any_peer", "call_local", "reliable")
func request_break(pos: Vector3i, player_pos: Vector3) -> void:
	if not _admit(&"request_break"):
		return
	_update_position(_sender(), player_pos)
	if grove_keeper.changed_just_now(pos): # un coup parti avant de voir l'arbre tomber, ou revenir
		_reject_break(_sender(), pos)
		return
	handle_break(_sender(), pos)


## Le joueur veut poser `block_id` en `pos` (voir request_break pour `player_pos`).
@rpc("any_peer", "call_local", "reliable")
func request_place(pos: Vector3i, block_id: int, player_pos: Vector3) -> void:
	if not _admit(&"request_place"):
		return
	_update_position(_sender(), player_pos)
	handle_place(_sender(), pos, block_id)


## Position et regard du joueur, envoyés régulièrement (portée, collisions,
## affichage chez les autres). Debout sur un radeau (ou à sa barre), il envoie
## aussi son id et sa position dans le repère du radeau qu'il voit : les
## autres l'y affichent, même si sa position dans le monde est en retard sur
## le radeau (elle l'est toujours quand le radeau avance).
@rpc("any_peer", "call_local", "unreliable_ordered")
func report_position(pos: Vector3, yaw: float, pitch: float, raft_id: int, raft_local: Vector3) -> void:
	if not _admit(&"report_position"):
		return
	handle_report_position(_sender(), pos, yaw, pitch, raft_id, raft_local)


func handle_report_position(peer_id: int, pos: Vector3, yaw: float, pitch: float, raft_id: int,
		raft_local: Vector3) -> void:
	var p := get_player(peer_id)
	if p != null and (p.waits_aboard and not _has_joined_aboard(p, raft_id, raft_local)
			or p.is_an_old_report(pos, Time.get_ticks_msec())):
		return
	_update_position(peer_id, pos)
	if p != null:
		var was_aboard := p.raft_id
		p.arrived = true
		p.set_look(yaw, pitch)
		if raft_position_valid(p, raft_id, raft_local):
			var raft := vehicles.get_raft(raft_id)
			p.set_raft_position(raft_id, raft_local, raft.owner_key if raft != null else "")
		else:
			p.set_raft_position(0, Vector3.ZERO)
		_see_overboard(p, was_aboard)
		# Émote en boucle : finie au premier déplacement (les arrivants ne le
		# voient plus assis ; les autres l'ont déjà vu se lever, sauf d'un lit).
		if p.emote == WS.REST_EMOTE and p.emote_moved():
			_end_emote(p)
		elif p.emote != "" and p.emote_moved():
			p.clear_emote()
		# Corps (Voyage) : relevé ici seulement, après le radeau (sinon il
		# aurait un rapport de retard) ; jamais sur les positions jointes aux
		# actions (fiables, donc pas ordonnées avec ces rapports).
		sample_body(p, pos, Time.get_ticks_msec() / 1000.0)


## Où est ce qui porte ses passagers sous le numéro `raft_id` (ServerPlayer.raft_id) : un
## radeau, ou la tortue-île ; null : il n'y a rien de tel.
func _carrier_place(raft_id: int) -> Variant:
	if raft_id == WS.ABOARD_TURTLE:
		return _turtle().moment().place if _turtle() != null else null
	var raft := vehicles.get_raft(raft_id) if raft_id != 0 and vehicles != null else null
	return Raft.transform_at(raft.position, raft.yaw) if raft != null else null


## `raft_id`, qui est là, porte-t-il des pieds en `local`, dans son repère ? `already` : il les
## portait déjà ; un saut, ou la descente d'un toit, n'est pas un départ.
func _carries(raft_id: int, local: Vector3, already: bool) -> bool:
	if raft_id == WS.ABOARD_TURTLE:
		return GreatShape.carries(TurtleRules.solid(_turtle().moment()), local, INF if already else WS.RAFT_ABOARD_HEIGHT)
	var shape := vehicles.get_raft(raft_id).shape
	return shape.is_aboard(local) or already and shape.is_above(local)


## La tortue-île de ce monde, ou null.
func _turtle() -> TurtleKeeper:
	return great_keeper.turtle if great_keeper != null else null


## Posé à bord, `p` s'y dit-il enfin (à `local` du radeau `raft_id`) ? Il part alors de
## là, où que le radeau soit allé pendant que le pays se chargeait chez lui. Faux : ce
## rapport date d'avant, on l'oublie, le temps de WS.BODY_TELEPORT_GRACE.
func _has_joined_aboard(p: ServerPlayer, raft_id: int, local: Vector3) -> bool:
	var at: Variant = _carrier_place(p.raft_id)
	if at != null and raft_id == p.raft_id and _carries(raft_id, local, false) \
			and local.distance_to(p.raft_local) <= WS.BODY_TELEPORT_ACK_DISTANCE:
		p.position = at * local
	elif not p.has_waited_enough(Time.get_ticks_msec()):
		return false
	p.waits_aboard = false
	return true


const MOORED_TEXT := "L'ancre est jetée : %s."
const DRIFTING_TEXT := "Le radeau file avec le courant."
const YOU_OVERBOARD := "tu es à l'eau"


## Une ancre tombée d'elle-même se dit à ceux qui sont à bord, et à qui est à l'eau.
func _tell_moored() -> void:
	for m: Array in vehicles.moored:
		var who := get_player(m[2])
		var why: String = m[1] % who.nickname if who != null else m[1]
		if who == null and m[2] != 0: # déjà parti : plus personne à attendre, rien à dire
			continue
		for id: int in players:
			if m[1] != "" and id == m[2]:
				game.receive_message.rpc_id(id, MOORED_TEXT % YOU_OVERBOARD)
			elif m[1] != "" and players[id].raft_id == m[0]:
				game.receive_message.rpc_id(id, MOORED_TEXT % why)
	vehicles.moored.clear()


const PUSHED_TEXT := "%s pousse %s radeau, tout doucement."


## La tortue-île écarte un radeau de sa route : à qui est à bord, et à son propriétaire s'il est
## assez près pour le voir. Tant que sa tête n'est pas sortie, on ne la nomme pas.
func _tell_pushed() -> void:
	for raft_id in vehicles.pushed:
		var raft := vehicles.get_raft(raft_id)
		var who := "La tortue-île" if _turtle() != null and _turtle().moment().awake == 1.0 else "Quelque chose"
		for id: int in players:
			var p: ServerPlayer = players[id]
			var own := p.key == raft.owner_key
			if p.raft_id == raft_id or own and p.position.distance_to(raft.position) <= WS.GREAT_TURTLE_FORGETS:
				game.receive_message.rpc_id(id, PUSHED_TEXT % [who, "ton" if own else "ce"])
	vehicles.pushed.clear()


## `p` était à bord du radeau `was` au rapport d'avant (0 : d'aucun) : s'il vient de tomber, ou
## de sauter, à l'eau d'un radeau qui file, le radeau l'attend. Descendu à terre, ou emmené
## par le serveur (_move_player_to) : rien.
func _see_overboard(p: ServerPlayer, was: int) -> void:
	var now := Time.get_ticks_msec()
	if p.raft_id != 0:
		p.left_raft = 0
	elif was != 0:
		p.left_raft = was
		p.left_raft_ms = now
	if p.left_raft == 0:
		return
	var raft := vehicles.get_raft(p.left_raft)
	if raft == null or now - p.left_raft_ms > int(WS.DRIFT_OVERBOARD * 1000.0):
		p.left_raft = 0
	elif not raft.anchored and raft.driver_peer == 0 and world.get_block(Vector3i(p.position.floor())) == Blocks.WATER:
		p.left_raft = 0
		vehicles.moor_for(raft, p.peer_id)


## Ceux qui n'ont pas encore ouvert les yeux à bord avancent avec ce qui les porte.
func _carry_waiting() -> void:
	for id: int in players:
		var p: ServerPlayer = players[id]
		if p.waits_aboard:
			var at: Variant = _carrier_place(p.raft_id)
			if at != null:
				p.position = at * p.raft_local


## Vrai si le joueur `p` peut être à bord du radeau `raft_id`, à `local` dans son
## repère : le radeau existe, `local` est sur son pont, sur ce qu'on y a bâti, ou
## juste au-dessus le temps d'un saut (RaftShape.is_aboard) ; plus haut, le temps de
## descendre d'un toit, s'il y était déjà ; et à moins de WS.RAFT_PASSENGER_TOLERANCE
## de la position du joueur. De même sur le dos de la tortue-île.
func raft_position_valid(p: ServerPlayer, raft_id: int, local: Vector3) -> bool:
	var at: Variant = _carrier_place(raft_id)
	if at == null or not local.is_finite() or not _carries(raft_id, local, p.raft_id == raft_id):
		return false
	return (at * local as Vector3).distance_to(p.position) <= WS.RAFT_PASSENGER_TOLERANCE


## Position reçue d'un joueur, bridée selon les règles du monde (voir
## ServerPlayer.accept_reported_position) : la barre d'un radeau compte. Partie d'avant un
## déplacement par le serveur, elle ne le tire pas en arrière.
func _update_position(peer_id: int, pos: Vector3) -> void:
	var p := get_player(peer_id)
	var now := Time.get_ticks_msec()
	if p != null and not p.waits_aboard and not p.is_an_old_report(pos, now):
		var at_helm := vehicles != null and vehicles.raft_driven_by(peer_id) != null
		var from := p.position
		var accepted := p.accept_reported_position(pos, now, rules(), at_helm)
		# Porté par la tortue-île : ni à pied, ni en radeau.
		journal_keeper.moved(p, from, accepted and p.raft_id != WS.ABOARD_TURTLE, p.raft_id != 0 or at_helm)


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
	_send_wanted_structures()
	var raft_states := vehicles.states_to_send(Time.get_ticks_msec())
	if not raft_states.is_empty():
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
		var before := world_time
		world_time += delta / WS.DAY_LENGTH
		journal_keeper.tick(delta)
		journal_keeper.time_changed(before, world_time)
		_release_far_drivers(Time.get_ticks_msec())
		vehicles.wind = Wind.at(world.shape.world_seed, world_time)
		vehicles.world_time = world_time
		vehicles.aboard.clear()
		for id: int in players:
			vehicles.aboard[players[id].raft_id] = true
			tell_worn(players[id], Time.get_ticks_msec())
		vehicles.island = {"moment": _turtle().moment(), "soon": _turtle().soon()} if _turtle() != null else {}
		vehicles.step(delta, Time.get_ticks_msec())
		_tell_moored()
		_tell_pushed()
		_carry_waiting()
		animal_keeper.step(delta, Time.get_ticks_msec())
		body_tick(delta)
		night_keeper.step(delta)
		grove_keeper.step(delta)
		if guard != null:
			guard.tick(delta)


# --- Heure du monde -------------------------------------------------------------------

## Envoie l'heure du monde à tous les joueurs (toutes les WS.TIME_SYNC_INTERVAL
## secondes) : leur horloge avance seule et se recale dessus.
func _broadcast_time() -> void:
	for id: int in players:
		game.receive_time.rpc_id(id, world_time)


## Change l'heure du monde (tests, captures d'écran) et la diffuse tout de suite.
func set_world_time(t: float) -> void:
	var before := world_time
	world_time = DayCycle.sanitize(t, world_time)
	if journal_keeper != null:
		journal_keeper.time_changed(before, world_time)
	_broadcast_time()


## Un barreur doit rester sur son radeau : s'il en reste éloigné plus de
## RAFT_HELM_RELEASE_DELAY, il lâche la barre. Sa position arrive avec du
## retard (jusqu'à MAX_REPORT_GAP) : on ajoute la distance parcourue par le
## radeau pendant ce temps. (Un joueur qui se déconnecte la lâche dans
## _remove_player.)
func _release_far_drivers(now_ms: int) -> void:
	for id: int in vehicles.rafts:
		var r: VehicleManager.RaftData = vehicles.rafts[id]
		if r.driver_peer == 0:
			continue
		var p := get_player(r.driver_peer)
		if p == null:
			continue
		var allowed := WS.RAFT_HELM_RELEASE_DISTANCE + absf(r.speed) * WS.MAX_REPORT_GAP
		if VehicleManager.is_near(r, p.position, allowed):
			r.driver_far_since_ms = 0
		elif r.driver_far_since_ms == 0:
			r.driver_far_since_ms = now_ms
		elif now_ms - r.driver_far_since_ms >= int(WS.RAFT_HELM_RELEASE_DELAY * 1000.0):
			_release_helm(r, "tu t'es éloigné du radeau")


## Retire la barre au barreur actuel de `raft` et le prévient.
func _release_helm(raft: VehicleManager.RaftData, reason: String) -> void:
	var peer_id := raft.driver_peer
	vehicles.stop_driving(peer_id)
	if players.has(peer_id):
		game.receive_drive_status.rpc_id(peer_id, 0)
		_raft_refusal(peer_id, reason)


# --- Radeaux (RPC client -> serveur) ---------------------------------------------------

## Dit à qui appelle un radeau dans un monde dont les deux fichiers des radeaux
## (rafts.json et vehicles.json) sont illisibles.
const RAFT_NOT_KEPT := "la sauvegarde des radeaux de ce monde est abîmée (une copie est gardée)." \
	+ " Celui-ci restera avec toi jusqu'à la fin de la partie, pas au-delà"

## Son radeau n'avait pas la place sur l'eau visée : il est venu au plus près.
const RAFT_ABOARD := "tu es déjà à bord ; descends-en pour l'appeler ailleurs"
const RAFT_FARTHER := "Ton radeau n'avait pas la place ici : il t'attend un peu plus loin."


## Le joueur appelle son radeau sur l'eau en `point`, cap `yaw`.
@rpc("any_peer", "call_local", "reliable")
func request_summon_raft(point: Vector3, yaw: float) -> void:
	if not _admit(&"request_summon_raft"):
		return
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
		# Chez soi, B ne retire pas la maison de sous ses propres pieds.
		if p.raft_id == own.id:
			return _raft_refusal(peer_id, RAFT_ABOARD)
		var aboard := _crew_aboard(own, p)
		if aboard != null:
			return _raft_refusal(peer_id, "%s est à bord de ton radeau" % aboard.nickname)
		previous_driver = own.driver_peer
	var bodies := PackedVector3Array()
	for id: int in players:
		bodies.append(players[id].position)
	var result := vehicles.summon(p, point, yaw, bodies)
	if result[0] != "":
		return _raft_refusal(peer_id, result[0])
	var raft: VehicleManager.RaftData = result[1]
	if result[2]:
		game.receive_message.rpc_id(peer_id, RAFT_FARTHER)
	# Le propriétaire rappelle son radeau : celui qui était à la barre la perd.
	if previous_driver != 0 and raft.driver_peer == previous_driver:
		_release_helm(raft, "%s a rappelé son radeau" % p.nickname)
	for id: int in players:
		game.receive_vehicle_placed.rpc_id(id, raft.state(), _vehicle_info(raft))
	# Un radeau de cette partie seulement : on le dit quand il apparaît, une fois.
	if own == null and _rafts_unreadable and _vehicles_unreadable:
		_raft_refusal(peer_id, RAFT_NOT_KEPT)
	journal_keeper.gesture(p, Journal.SUMMON_RAFT)
	if p.raft_id == WS.ABOARD_TURTLE and _turtle() != null: # elle l'attend, qu'il le rejoigne
		_turtle().wait_for(p, raft.position)
	return ""


## Le joueur prend la barre du radeau `raft_id`.
@rpc("any_peer", "call_local", "reliable")
func request_drive(raft_id: int) -> void:
	if not _admit(&"request_drive"):
		return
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
	_end_emote(p)
	animal_keeper.stop_following(p)
	journal_keeper.gesture(p, Journal.TAKE_HELM)
	return ""


## Le barreur lâche la barre : pour se laisser porter (`drift`, ce que lui disait l'aide), ou
## pour jeter l'ancre. Pas la place de filer : l'ancre, et _tell_moored dit pourquoi.
@rpc("any_peer", "call_local", "reliable")
func request_stop_driving(drift: bool) -> void:
	if not _admit(&"request_stop_driving"):
		return
	handle_stop_driving(_sender(), drift)


func handle_stop_driving(peer_id: int, drift: bool) -> void:
	var left := vehicles.stop_driving(peer_id, drift)
	if left == 0:
		return
	game.receive_drive_status.rpc_id(peer_id, 0)
	if vehicles.get_raft(left).anchored:
		return
	for id: int in players:
		if id == peer_id or players[id].raft_id == left:
			game.receive_message.rpc_id(id, DRIFTING_TEXT)
	journal_keeper.gesture(get_player(peer_id), Journal.DRIFT)


## Consignes du barreur (avancer/reculer, tourner), entre -1 et 1.
@rpc("any_peer", "call_local", "unreliable_ordered")
func request_raft_input(throttle: float, turn: float) -> void:
	if not _admit(&"request_raft_input"):
		return
	vehicles.set_input(_sender(), throttle, turn, Time.get_ticks_msec())


func _raft_refusal(peer_id: int, reason: String) -> String:
	if players.has(peer_id):
		game.receive_message.rpc_id(peer_id, refusal_text(reason) if _is_explained(reason) else "Radeau : %s." % reason)
	return reason


## Quelqu'un d'autre que `p` de l'équipage, à bord de `raft` (le radeau de `p`) :
## on ne lui retire pas sa maison de sous les pieds. null : personne, ou des
## visiteurs seulement.
func _crew_aboard(raft: VehicleManager.RaftData, p: ServerPlayer) -> ServerPlayer:
	for id: int in players:
		var other: ServerPlayer = players[id]
		if other != p and other.raft_id == raft.id and bases.is_crew(raft.owner_key, other.key):
			return other
	return null


## Tous les radeaux, pour qui arrive : leur état et ce qui les compose.
func _vehicle_entries() -> Array:
	var out: Array = []
	for id: int in vehicles.rafts:
		var r: VehicleManager.RaftData = vehicles.rafts[id]
		out.append({"state": r.state(), "info": _vehicle_info(r)})
	return out


## Ce qu'un joueur doit savoir d'un radeau pour le montrer, en plus de son état :
## ses blocs et leur révision (receive_raft_block donne la suite).
func _vehicle_info(raft: VehicleManager.RaftData) -> Dictionary:
	return {"kind": VehicleSave.KIND_RAFT, "owner_name": raft.owner_name,
		"structure": raft.structure.to_bytes(), "revision": raft.revision}


# --- Bâtir à bord (jalon 11) ------------------------------------------------------------

const BUILD_UNREAD := "ce qui est bâti à bord n'a pas pu être relu. C'est gardé tel quel, et l'on n'y touche pas dans cette partie"
const NOT_HOME := "tu peux monter sur celui de %s, mais seuls %s et les invités de ses bases y font leur chez-soi"


## Le joueur veut prendre le bloc `cell` du radeau `raft_id`. `player_pos` : sa
## position au moment du clic (voir request_break).
@rpc("any_peer", "call_local", "reliable")
func request_raft_break(raft_id: int, cell: Vector3i, player_pos: Vector3) -> void:
	if not _admit(&"request_raft_break"):
		return
	_update_position(_sender(), player_pos)
	handle_raft_break(_sender(), raft_id, cell)


## Il veut poser `block_id` dans la case `cell` du radeau `raft_id`.
@rpc("any_peer", "call_local", "reliable")
func request_raft_place(raft_id: int, cell: Vector3i, block_id: int, player_pos: Vector3) -> void:
	if not _admit(&"request_raft_place"):
		return
	_update_position(_sender(), player_pos)
	handle_raft_place(_sender(), raft_id, cell, block_id)


## Il a manqué un changement de ce radeau : tous ses blocs, à lui seul.
@rpc("any_peer", "call_local", "reliable")
func request_vehicle_structure(vehicle_id: int) -> void:
	if not _admit(&"request_vehicle_structure"):
		return
	if vehicles.get_raft(vehicle_id) != null:
		get_player(_sender()).structures_wanted[vehicle_id] = true


## Les radeaux redemandés en entier (request_vehicle_structure) partent d'ici, un par
## joueur à chaque envoi des positions : redemander sans cesse n'en envoie pas plus.
func _send_wanted_structures() -> void:
	for id: int in players:
		var wanted: Dictionary = players[id].structures_wanted
		if wanted.is_empty():
			continue
		var raft_id: int = wanted.keys()[0]
		wanted.erase(raft_id)
		var raft := vehicles.get_raft(raft_id)
		if raft != null:
			game.receive_vehicle_placed.rpc_id(id, raft.state(), _vehicle_info(raft))


## Prend un bloc à bord si c'est permis. Renvoie "" si c'est fait, sinon la raison
## du refus. Jamais de glanage ni d'outil : aucun bloc de bord n'est d'origine.
func handle_raft_break(peer_id: int, raft_id: int, cell: Vector3i) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	_end_emote(p)
	var raft := vehicles.get_raft(raft_id)
	var refusal := _raft_break_refusal(p, raft, cell)
	if refusal != "":
		return _raft_refusal(peer_id, refusal)
	var id := raft.structure.get_raw_block(cell)
	_set_raft_block(raft, cell, Blocks.AIR)
	p.inventory.add(Blocks.drop_of(id))
	_send_inventory(p)
	_broadcast_gesture(peer_id, WS.GESTURE_DIG)
	journal_keeper.block_gathered(p, id)
	return ""


## Pose un bloc à bord si c'est permis. Renvoie "" ou la raison du refus.
func handle_raft_place(peer_id: int, raft_id: int, cell: Vector3i, block_id: int) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	_end_emote(p)
	var raft := vehicles.get_raft(raft_id)
	var refusal := _raft_place_refusal(p, raft, cell, block_id)
	if refusal != "":
		return _raft_refusal(peer_id, refusal)
	p.inventory.remove(block_id)
	_set_raft_block(raft, cell, block_id)
	_send_inventory(p)
	_broadcast_gesture(peer_id, WS.GESTURE_PLACE)
	journal_keeper.block_placed_aboard(p, block_id, raft.shape)
	return ""


## Raison pour laquelle `p` ne peut pas prendre ce bloc à bord, "" s'il le peut.
func _raft_break_refusal(p: ServerPlayer, raft: VehicleManager.RaftData, cell: Vector3i) -> String:
	var refusal := _raft_common_refusal(p, raft, cell)
	if refusal != "":
		return refusal
	refusal = raft.shape.break_refusal(cell, raft.driver_peer != 0)
	if refusal != "":
		return refusal
	var id := raft.structure.get_raw_block(cell)
	if not Blocks.is_valid(id):
		return "bloc inconnu (%s, %s) : gardé tel quel" % [vehicles.unknown_block_name(id), Blocks.unknown_origin(id)]
	if Blocks.is_reserved(id):
		return "bloc d'une version plus récente du jeu (%s) : gardé tel quel" % Blocks.get_display_name(id)
	if not Blocks.is_breakable(id):
		return "%s (%s)" % [UNBREAKABLE_REFUSAL, Blocks.get_display_name(id)]
	if not p.inventory.can_add(Blocks.drop_of(id)):
		return "inventaire plein" # sinon le bloc serait perdu
	return _raft_zone_refusal(p, raft, cell)


## De même pour poser `block_id` en `cell`.
func _raft_place_refusal(p: ServerPlayer, raft: VehicleManager.RaftData, cell: Vector3i, block_id: int) -> String:
	var refusal := _raft_common_refusal(p, raft, cell)
	if refusal != "":
		return refusal
	if Blocks.is_valid(block_id) and not Blocks.goes_aboard(block_id):
		return "« %s » se pose à terre, pas à bord" % Blocks.get_display_name(block_id)
	if not Blocks.is_placeable(block_id):
		return "bloc non posable"
	if not p.inventory.has(block_id):
		return "pas dans l'inventaire"
	refusal = raft.shape.place_refusal(cell, raft.driver_peer != 0, block_id)
	if refusal == "" and _player_in_raft_cell(raft, cell):
		refusal = "un joueur est là"
	if refusal == "":
		refusal = vehicles.room_refusal(raft, cell, block_id)
	return refusal if refusal != "" else _raft_zone_refusal(p, raft, cell)


## Ce que prendre et poser à bord demandent d'abord : un radeau à portée, dont on
## est de l'équipage, et dont on a pu relire les blocs.
## `not_crew` : ce qu'on dit à qui n'en est pas (deux fois le nom du propriétaire).
func _raft_common_refusal(p: ServerPlayer, raft: VehicleManager.RaftData, cell: Vector3i, not_crew := RaftShape.NOT_CREW) -> String:
	if raft == null:
		return "radeau inconnu"
	var eye := _feet_on_raft(p, raft) + Vector3.UP * WS.PLAYER_EYE_HEIGHT
	var corner := Vector3(cell) + Raft.local_offset()
	if eye.distance_to(eye.clamp(corner, corner + Vector3.ONE)) > WS.PLAYER_REACH + WS.REACH_TOLERANCE:
		return "trop loin"
	if not bases.is_crew(raft.owner_key, p.key):
		return not_crew % [raft.owner_name, raft.owner_name]
	return BUILD_UNREAD if _keeps_unread(raft) else ""


## Pieds de `p` dans le repère de `raft`. À bord, ce qu'il en a dit lui-même : sa
## position dans le monde a du retard sur un radeau qui avance ; sa hauteur, elle,
## n'en dépend pas, et celle du dernier message est plus fraîche.
func _feet_on_raft(p: ServerPlayer, raft: VehicleManager.RaftData) -> Vector3:
	if p.raft_id == raft.id:
		return Vector3(p.raft_local.x, p.position.y - raft.position.y, p.raft_local.z)
	return Raft.transform_at(raft.position, raft.yaw).affine_inverse() * p.position


## Vrai si `test` (forme d'un radeau, yeux de `p` dans son repère) l'est pour l'un des
## radeaux : un établi ou un feu à bord compte pour qui est à bord, ou à côté.
func _has_raft_by(p: ServerPlayer, test: Callable) -> bool:
	for id: int in vehicles.rafts:
		var raft: VehicleManager.RaftData = vehicles.rafts[id]
		if test.call(raft.shape, _feet_on_raft(p, raft) + Vector3.UP * WS.PLAYER_EYE_HEIGHT):
			return true
	return false


## Vrai si le corps d'un joueur est dans la case `cell` du radeau.
func _player_in_raft_cell(raft: VehicleManager.RaftData, cell: Vector3i) -> bool:
	return players.values().any(func(p: ServerPlayer) -> bool: return Raft.body_fills(_feet_on_raft(p, raft), cell))


## Refus tiré de l'endroit du monde où est cette case : zone d'une pierre de
## chemin, base d'un autre. Amarré chez lui, on s'écarte d'abord.
func _raft_zone_refusal(p: ServerPlayer, raft: VehicleManager.RaftData, cell: Vector3i) -> String:
	var at := Raft.world_cell(Raft.transform_at(raft.position, raft.yaw), cell)
	var refusal := waystone_keeper.build_refusal(at)
	return refusal if refusal != "" else bases.build_refusal(p.key, at)


## Vrai si ce que ce radeau porte n'a pas pu être lu : on n'y touche pas.
func _keeps_unread(raft: VehicleManager.RaftData) -> bool:
	return _vehicles_unreadable or not raft.unread.is_empty()


## Change un bloc du radeau, chez tous les joueurs (l'hôte aussi : son écran a sa
## propre copie du radeau).
func _set_raft_block(raft: VehicleManager.RaftData, cell: Vector3i, block_id: int) -> void:
	raft.structure.set_block(cell, block_id)
	vehicles.set_structure(raft, raft.structure)
	for id: int in players:
		game.receive_raft_block.rpc_id(id, raft.id, cell, block_id, raft.revision)


# --- Bases ---------------------------------------------------------------------------

## Refus d'une action sur un bloc qui méritent une explication (zones
## protégées, totems, blocs inconnus, réservés ou incassables) : les autres
## (trop loin…) se comprennent d'eux-mêmes.
const _EXPLAINED_PREFIXES := ["tu es chez", "seul ", "trop près", "tu as déjà", "bloc inconnu", "bloc d'une version",
	UNBREAKABLE_REFUSAL, "autour d'une pierre", "se pose à bord", "un radeau est là", "une pierre de passage", "les pierres de passage",
	GreatKeeper.WARM_REFUSAL, GreatKeeper.LYING_REFUSAL, GreatKeeper.COMING_REFUSAL,
	TurtleRules.WARM, TurtleRules.SHELL, TurtleRules.BACK]
const UNBREAKABLE_REFUSAL := "ne se casse pas"


func _block_refusal_message(peer_id: int, refusal: String) -> void:
	if _is_explained(refusal) and players.has(peer_id):
		game.receive_message.rpc_id(peer_id, refusal_text(refusal))


static func _is_explained(refusal: String) -> bool:
	return _EXPLAINED_PREFIXES.any(func(prefix: String) -> bool: return refusal.begins_with(prefix))


## Un refus, dit au joueur en une phrase.
static func refusal_text(refusal: String) -> String:
	if refusal.begins_with(UNBREAKABLE_REFUSAL):
		return "%s : ça ne se casse pas." % refusal.trim_prefix(UNBREAKABLE_REFUSAL + " (").trim_suffix(")")
	return "%s%s." % [refusal.left(1).to_upper(), refusal.substr(1)]


## Vrai si `text` est un refus d'une action sur un bloc (refusal_text).
static func is_refusal_text(text: String) -> bool:
	return text.ends_with(refusal_text(UNBREAKABLE_REFUSAL + " ()")) \
		or _EXPLAINED_PREFIXES.any(func(p: String) -> bool: return text.begins_with(p.left(1).to_upper() + p.substr(1)))


func _create_base(p: ServerPlayer, totem: Vector3i) -> void:
	var base := bases.create(p, totem)
	animal_keeper.zones_changed(BaseZone.rect(totem))
	waystone_keeper.bases_changed()
	print("[Serveur] « %s » fonde « %s » en %s" % [p.nickname, base.name, totem])
	_broadcast_base(base)
	game.receive_message.rpc_id(p.peer_id, "Te voilà chez toi : seuls toi et tes invités pouvez bâtir autour de ce totem.")
	# Première base (ou l'ancienne a disparu) : elle devient le point de réapparition.
	if not _is_member_of(p, p.home_base):
		_set_home(p, base.id, p.home_aboard, p.home_bed)
	_store_bases_now()
	journal_keeper.gesture(p, Journal.FOUND_BASE)


## Une base naît ou disparaît : on l'écrit tout de suite, avec les blocs
## modifiés (le totem), pour que bases.json et le terrain restent d'accord même
## après un arrêt brutal. Rien n'est écrit si bases.json était illisible au
## démarrage (on ne l'écrase pas : à réparer à la main d'abord).
func _store_bases_now() -> void:
	if _bases_unreadable:
		return
	var err := store_blocks()
	if not world.edits.is_dirty(): # ses blocs écrits, la base suit, même si world.json n'a pas pu l'être
		var stored := save.store_bases(bases.to_save())
		err = err if err != OK else stored
	if err != OK:
		push_error("Sauvegarde des bases impossible : %s" % error_string(err))


## Base sans son totem dans le monde (arrêt brutal entre deux sauvegardes d'une
## ancienne version) : elle ne pourrait plus jamais être retirée, on l'oublie.
func _drop_bases_without_totem() -> void:
	for id: int in bases.bases.keys():
		var base: BaseManager.BaseData = bases.bases[id]
		if world.get_block(base.totem) != Blocks.TOTEM:
			print("[Serveur] Base « %s » oubliée : son totem n'est plus là" % base.name)
			bases.remove(id)


func _is_member_of(p: ServerPlayer, base_id: int) -> bool:
	var base := bases.get_base(base_id)
	return base != null and base.is_member(p.key)


func _remove_base(base: BaseManager.BaseData) -> void:
	bases.remove(base.id)
	travel_keeper.base_removed(base.id)
	animal_keeper.zones_changed(BaseZone.rect(base.totem))
	waystone_keeper.bases_changed()
	_store_bases_now()
	print("[Serveur] Base « %s » retirée" % base.name)
	for id: int in players:
		game.receive_base_removed.rpc_id(id, base.id)
		var other: ServerPlayer = players[id]
		if other.home_base == base.id:
			_set_home(other, 0, other.home_aboard, other.home_bed)
			if other.home_aboard == "":
				game.receive_message.rpc_id(id, "La base « %s » n'existe plus : tu reviendras au point de départ." % base.name)
	_drop_lost_homes_aboard()


func _broadcast_base(base: BaseManager.BaseData) -> void:
	var data := base.to_network()
	for id: int in players:
		game.receive_base.rpc_id(id, data)


## Un seul chez-soi, le dernier choisi : à bord du radeau de `aboard` (clé de son
## propriétaire), dans la couchette `bed`, ou à la base `base_id` si c'est "". À bord,
## la base reste le repli.
func _set_home(p: ServerPlayer, base_id: int, aboard: String, bed := Vector3i.ZERO) -> void:
	p.home_base = base_id
	if base_id != 0:
		p.home_base_unread = null
	p.home_aboard = aboard
	p.home_bed = bed
	game.receive_home.rpc_id(p.peer_id, base_id, _home_raft_id(p), bed)


## Radeau de son chez-soi, 0 s'il est à terre (ou si ce radeau n'est plus là).
func _home_raft_id(p: ServerPlayer) -> int:
	var raft := vehicles.raft_of_owner(p.home_aboard) if p.home_aboard != "" else null
	return raft.id if raft != null else 0


## Vrai si son chez-soi est sur un radeau dont il n'est plus de l'équipage. Bases
## illisibles : on n'en sait rien, il le garde.
func _has_lost_home_aboard(p: ServerPlayer) -> bool:
	return p.home_aboard != "" and not _bases_unreadable and not bases.is_crew(p.home_aboard, p.key)


## Une invitation ou une base retirée : qui n'est plus de l'équipage n'a plus son
## chez-soi à bord.
func _drop_lost_homes_aboard() -> void:
	for id: int in players:
		var p: ServerPlayer = players[id]
		if _has_lost_home_aboard(p):
			_set_home(p, p.home_base, "")


func _base_entries() -> Array:
	var out: Array = []
	for id: int in bases.bases:
		out.append(bases.bases[id].to_network())
	return out


func _base_refusal(peer_id: int, reason: String) -> String:
	if players.has(peer_id):
		game.receive_message.rpc_id(peer_id, "Base : %s." % reason)
	return reason


@rpc("any_peer", "call_local", "reliable")
func request_base_rename(base_id: int, new_name: String) -> void:
	if not _admit(&"request_base_rename"):
		return
	handle_base_rename(_sender(), base_id, new_name)


func handle_base_rename(peer_id: int, base_id: int, new_name: String) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	var refusal := bases.rename(p, base_id, new_name)
	if refusal != "":
		return _base_refusal(peer_id, refusal)
	_broadcast_base(bases.get_base(base_id))
	return ""


## Ajoute (add = true) ou retire un invité de la base.
@rpc("any_peer", "call_local", "reliable")
func request_base_guest(base_id: int, nickname: String, add: bool) -> void:
	if not _admit(&"request_base_guest"):
		return
	handle_base_guest(_sender(), base_id, nickname, add)


func handle_base_guest(peer_id: int, base_id: int, nickname: String, add: bool) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	var refusal := bases.set_guest(p, base_id, nickname, add)
	if refusal != "":
		return _base_refusal(peer_id, refusal)
	var base := bases.get_base(base_id)
	_broadcast_base(base)
	var key := Nickname.key_of(nickname.substr(0, WS.NICKNAME_MAX_LENGTH * 4))
	for id: int in players:
		var other: ServerPlayer = players[id]
		if other.key != key:
			continue
		if add:
			game.receive_message.rpc_id(id, "%s t'invite dans sa base « %s »." % [p.nickname, base.name])
		elif other.home_base == base_id:
			# L'invité qui perd l'accès perd aussi ce point de réapparition.
			_set_home(other, 0, other.home_aboard, other.home_bed)
	if add:
		journal_keeper.gesture(p, Journal.WELCOME_GUEST)
	else:
		_drop_lost_homes_aboard()
	return ""


const HOME_NEVER_SEEN := "Va d'abord à « %s » : ensuite, elle pourra être ton chez-toi."


## Choisir la base où réapparaître : il faut en être membre, et y être déjà venu, sinon H y
## mènerait avant toute pierre de passage.
@rpc("any_peer", "call_local", "reliable")
func request_set_home(base_id: int) -> void:
	if not _admit(&"request_set_home"):
		return
	handle_set_home(_sender(), base_id)


func handle_set_home(peer_id: int, base_id: int) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	var base := bases.get_base(base_id)
	if base == null:
		return _base_refusal(peer_id, "base inconnue")
	if not base.is_member(p.key):
		return _base_refusal(peer_id, "tu n'es pas invité dans cette base")
	if not travel_keeper.has_seen(p, base):
		game.receive_message.rpc_id(peer_id, HOME_NEVER_SEEN % base.name)
		return HOME_NEVER_SEEN % base.name
	p.home_unread = null
	_set_home(p, base_id, "")
	game.receive_message.rpc_id(peer_id, "« %s » est maintenant ton chez-toi." % base.name)
	return ""


const HOME_ABOARD_OWN := "Ton chez-toi est maintenant à bord de ton radeau."
const HOME_ABOARD := "Ton chez-toi est maintenant à bord du radeau de %s."


## Faire son chez-soi de la couchette `cell` du radeau `raft_id` (il faut être de
## l'équipage). `player_pos` : voir request_break.
@rpc("any_peer", "call_local", "reliable")
func request_home_aboard(raft_id: int, cell: Vector3i, player_pos: Vector3) -> void:
	if not _admit(&"request_home_aboard"):
		return
	_update_position(_sender(), player_pos)
	handle_home_aboard(_sender(), raft_id, cell)


func handle_home_aboard(peer_id: int, raft_id: int, cell: Vector3i) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	var raft := vehicles.get_raft(raft_id)
	var refusal := _raft_common_refusal(p, raft, cell, NOT_HOME)
	if refusal == "" and not Blocks.is_home(raft.structure.get_raw_block(cell)):
		refusal = "il faut une couchette"
	if refusal != "":
		return _raft_refusal(peer_id, refusal)
	p.home_unread = null
	_set_home(p, p.home_base, raft.owner_key, cell)
	journal_keeper.note(p, Journal.SAVOIR_FAIRE, Journal.HOME_ABOARD)
	game.receive_message.rpc_id(peer_id, HOME_ABOARD_OWN if raft.owner_key == p.key else HOME_ABOARD % raft.owner_name)
	return ""


## Bloc (id) ou objet (clé) que le joueur tient en main (case choisie de sa barre), montré aux
## autres avec sa position (ServerPlayer.network_state) s'il l'a vraiment.
@rpc("any_peer", "call_local", "reliable")
func request_hold(entry: Variant) -> void:
	if not _admit(&"request_hold"):
		return
	handle_hold(_sender(), entry)


func handle_hold(peer_id: int, entry: Variant) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	p.set_held_choice(entry)
	return ""


## Ce que le joueur porte sur lui (protocole 47) : l'objet `item` à la place `slot`
## (WS.EQUIP_SLOTS), "" pour ôter ce qui y est.
@rpc("any_peer", "call_local", "reliable")
func request_equip(slot: String, item: String) -> void:
	if not _admit(&"request_equip"):
		return
	handle_equip(_sender(), slot, item)


## Renvoie "" si c'est fait, sinon la raison (muette : son sac ne propose que ce qui se peut).
## Tous l'apprennent, lui compris.
func handle_equip(peer_id: int, slot: String, item: String) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	var refusal := Equipment.refusal(slot, item, p.inventory)
	if not refusal.is_empty():
		return refusal
	if p.equipment.get(slot, "") == item:
		return ""
	if item.is_empty():
		p.equipment.erase(slot)
	else:
		p.equipment[slot] = item
		p.equipment_unknown.erase(slot)
	tell_worn(p, Time.get_ticks_msec())
	return ""


## Dit à tous, lui compris, ce que `p` porte, si cela a changé : il l'a choisi, ou la pièce a
## quitté son sac. Trop souvent (WS.EQUIP_TOLD_…), cela attend le prochain pas.
func tell_worn(p: ServerPlayer, now_ms: int) -> void:
	var on_him := p.worn()
	if on_him.size() < p.equipment.size():
		p.equipment = on_him.duplicate() # retrouvée plus tard, elle ne se remet pas d'elle-même
	if on_him == p.worn_told or not p.takes_worn_turn(now_ms):
		return
	p.worn_told = on_him
	for id: int in players:
		game.receive_player_equipment.rpc_id(id, p.peer_id, on_him)


## Joueurs qui voient le geste `peer_id` : tous les autres (celui qui agit
## joue le sien tout seul, sans attendre le serveur).
func gesture_recipients(peer_id: int) -> Array[int]:
	var out: Array[int] = []
	for id: int in players:
		if id != peer_id:
			out.append(id)
	return out


## Diffuse le geste d'une action acceptée (jamais d'une action refusée).
func _broadcast_gesture(peer_id: int, gesture: int) -> void:
	for id in gesture_recipients(peer_id):
		game.receive_player_gesture.rpc_id(id, peer_id, gesture)
	gesture_relayed.emit(peer_id, gesture)


## Émote du joueur (jalon 8, protocole 16), par sa clé texte (WS.EMOTES).
## Il l'a déjà jouée chez lui ; on la relaie aux autres seulement si elle est
## valide : clé connue, au plus une par WS.EMOTE_MIN_INTERVAL (personne
## n'inonde le serveur), pas d'émote en boucle à la barre.
@rpc("any_peer", "call_local", "reliable")
func request_emote(key: String) -> void:
	if not _admit(&"request_emote"):
		return
	handle_emote(_sender(), key)


## Renvoie "" si l'émote est relayée, sinon la raison du refus (seul le refus
## à la barre est expliqué au joueur : son écran l'a déjà refusée). Clé vide : il se
## relève de son lit (Player._leave_bed).
func handle_emote(peer_id: int, key: Variant) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	if key is String and key.is_empty():
		_end_emote(p)
		return ""
	if key is String and key == WS.REST_EMOTE and p.emote == key and not p.emote_moved():
		return "" # toujours couché (Player._rest le redit)
	var now := Time.get_ticks_msec()
	var since := INF if p.last_emote_ms < 0 else (now - p.last_emote_ms) / 1000.0
	var at_helm := vehicles != null and vehicles.raft_driven_by(peer_id) != null
	var refusal := Emotes.refusal(key, since, at_helm, WS.EMOTE_MIN_INTERVAL - WS.EMOTE_INTERVAL_TOLERANCE)
	if refusal == Emotes.REFUSAL_HELM and game != null:
		game.receive_message.rpc_id(peer_id, "%s : %s." % [Emotes.name_of(key), refusal])
	if not refusal.is_empty():
		return refusal
	p.start_emote(key, now)
	for id in gesture_recipients(peer_id):
		game.receive_player_emote.rpc_id(id, peer_id, key)
	emote_relayed.emit(peer_id, key)
	return ""


## Fin de l'émote en boucle du joueur `p` pour une autre raison qu'un
## déplacement (casser, poser ou fabriquer, même refusé ; la barre ; le
## retour à la base) : effacée, et les autres le voient se lever
## (receive_player_emote avec une clé vide). Au premier pas, chacun le voit
## de lui-même : rien n'est envoyé (handle_report_position). Couché dans un lit,
## seul ce message le relève (Passeur.update_motion).
func _end_emote(p: ServerPlayer) -> void:
	if p == null or p.emote == "":
		return
	p.clear_emote()
	for id in gesture_recipients(p.peer_id):
		game.receive_player_emote.rpc_id(id, p.peer_id, "")
	emote_ended.emit(p.peer_id)


## Barre arrangée par le joueur (sac, touches 1 à 9), blocs et objets. Simple
## préférence d'affichage : on la rend valide et on la garde pour la
## sauvegarde ; poser un bloc vérifie toujours l'inventaire.
@rpc("any_peer", "call_local", "reliable")
func request_set_hotbar(slots: Array) -> void:
	if not _admit(&"request_set_hotbar"):
		return
	handle_set_hotbar(_sender(), slots)


func handle_set_hotbar(peer_id: int, slots: Variant) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	p.hotbar = Hotbar.sanitize(slots, p.inventory.items_registry)
	return ""


# --- Artisanat ----------------------------------------------------------------------

## Le joueur veut fabriquer `times` fois la recette de clé `key` (Recipes).
## `player_pos` : sa position au moment du clic (voir request_break), pour
## juger le poste (établi, feu de camp) à portée comme son écran.
@rpc("any_peer", "call_local", "reliable")
func request_craft(key: String, times: int, player_pos: Vector3) -> void:
	if not _admit(&"request_craft"):
		return
	_update_position(_sender(), player_pos)
	handle_craft(_sender(), key, times)


## Fabrique si c'est possible : renvoie "" si c'est fait, sinon la raison du
## refus (envoyée au joueur). Tout ou rien : un refus ne change rien. Pas de
## prédiction côté client : il attend son inventaire (receive_inventory).
func handle_craft(peer_id: int, key: String, times: int) -> String:
	var p := get_player(peer_id)
	var refusal := ""
	var r := Recipes.find(key)
	if p != null:
		_end_emote(p) # il s'est levé pour fabriquer (Player.craft), même si c'est refusé
	if p == null:
		refusal = "joueur inconnu"
	elif r.is_empty():
		refusal = Recipes.REFUSAL_UNKNOWN
	else:
		var station_ok := Recipes.station_near(world.edits, p.eye_position(), r["station"]) \
			or _has_raft_by(p, func(shape: RaftShape, eye: Vector3) -> bool: return Recipes.station_aboard(shape, eye, r["station"]))
		var need := recipe_need(r)
		refusal = Recipes.refusal(p.inventory, r, times, station_ok, need)
		if refusal.is_empty() and not Recipes.apply(p.inventory, r, times, need):
			refusal = "fabrication impossible" # ne devrait pas arriver (refusal vient d'être vérifié)
	if refusal.is_empty():
		_send_inventory(p)
		journal_keeper.crafted(p, r)
	elif p != null:
		game.receive_message.rpc_id(peer_id, "Fabrication : %s." % refusal)
	craft_action.emit(peer_id, key, refusal)
	return refusal


## Où en est, dans ce monde, ce qu'attend la recette `r` (la Pierre-Mère embrasée).
func recipe_need(r: Dictionary) -> Recipes.Need:
	return Recipes.need_of(r, rules(), waystone_keeper.state)


# --- Pierres de chemin (jalon 9) ------------------------------------------------------

## Le joueur fait son offrande à la pierre de chemin dont il vise la colonne
## (`pos` : un de ses blocs, socle compris). `player_pos` : sa position au
## moment de l'appui (voir request_break).
@rpc("any_peer", "call_local", "reliable")
func request_offer(pos: Vector3i, player_pos: Vector3) -> void:
	if not _admit(&"request_offer"):
		return
	_update_position(_sender(), player_pos)
	handle_offer(_sender(), pos)


## Rallume la pierre visée si l'offrande est possible : renvoie "" si c'est
## fait, sinon la raison du refus, envoyée au joueur telle quelle (sans
## « Refusé : »). Tout ou rien, comme l'artisanat : un refus ne retire rien,
## et le client ne prédit rien (il attend receive_inventory et
## receive_waystone). Après l'offrande, waystones.json puis le fichier du
## donneur sont écrits tout de suite (sinon, après un arrêt brutal, la
## pierre resterait allumée et l'offrande reviendrait).
func handle_offer(peer_id: int, pos: Vector3i) -> String:
	var p := get_player(peer_id)
	_end_emote(p) # il s'est levé pour son offrande, même si elle est refusée
	var key := ""
	var refusal := ""
	if p == null:
		refusal = "joueur inconnu"
	elif not World.is_inside_world(pos):
		refusal = WaystoneKeeper.OFFER_NOT_A_STONE
	elif not waystone_keeper.is_active():
		# Pierres sans état : seulement si c'est bien un bloc de pierre.
		refusal = WaystoneKeeper.OFFER_ASLEEP if Waystones.is_stone_block(world.get_block(pos)) \
			else WaystoneKeeper.OFFER_NOT_A_STONE
	else:
		key = waystone_keeper.stone_at(pos)
		var common := _check_common(p, pos)
		if key.is_empty():
			# Un bloc de pierre d'une pierre gardée telle quelle (pack absent) :
			# expliqué ; la Pierre-Mère (écoutée chez le client) : rien.
			refusal = waystone_keeper.stray_offer_refusal(pos)
		elif common == "trop loin":
			refusal = WaystoneKeeper.RIDDLE_TOO_FAR if Waystones.has_riddle(waystone_keeper.state.stones[key]) \
				else WaystoneKeeper.OFFER_TOO_FAR
		elif common != "" or world.edits.is_locked_at(waystone_keeper.state.stones[key].top()):
			refusal = WaystoneKeeper.OFFER_LOCKED
		else:
			refusal = waystone_keeper.offer_refusal(p, key)
	if refusal.is_empty():
		var s: Waystones.Stone = waystone_keeper.state.stones[key]
		p.inventory.remove(Waystones.offering_id(s), s.amount)
		_send_inventory(p)
		_broadcast_gesture(peer_id, WS.GESTURE_PLACE)
		waystone_keeper.relight(key, p)
		save.store_player(p.key, p.to_dict())
	elif p != null and refusal != WaystoneKeeper.OFFER_NOT_A_STONE:
		game.receive_message.rpc_id(peer_id, refusal)
	offer_action.emit(peer_id, key, refusal)
	return refusal


# --- Bêtes : approcher la main, frapper (jalon 10, protocole 25) ------------------------

## Le joueur approche la main de la bête `net_id` (celle de cette
## génération : une bête endormie a pu laisser son numéro à une autre).
## `player_pos` : sa position au moment de l'appui (voir request_break).
@rpc("any_peer", "call_local", "reliable")
func request_tend_animal(net_id: int, generation: int, player_pos: Vector3) -> void:
	if not _admit(&"request_tend_animal"):
		return
	_update_position(_sender(), player_pos)
	handle_tend_animal(_sender(), net_id, generation)


## Le joueur frappe la bête (voir request_tend_animal).
@rpc("any_peer", "call_local", "reliable")
func request_hit_animal(net_id: int, generation: int, player_pos: Vector3) -> void:
	if not _admit(&"request_hit_animal"):
		return
	_update_position(_sender(), player_pos)
	handle_hit_animal(_sender(), net_id, generation)


## Le joueur demande quelque chose à une grande créature (WS.GREAT_REQUESTS ; `value` :
## le cap montré, pour "point").
@rpc("any_peer", "call_local", "reliable")
func request_great(key: String, request: String, value: float) -> void:
	if not _admit(&"request_great"):
		return
	if great_keeper != null:
		great_keeper.ask(get_player(_sender()), key, request, value)


## Une main approchée d'une bête qui l'accepte est une caresse, et parfois un
## présent, propre à cette bête et à ce joueur ; avec de quoi la nourrir, elle
## mange et suit ce joueur un moment (AnimalKeeper.tend dit dans quel ordre).
## Renvoie "" si elle est acceptée, sinon la raison (bête partie, hors de
## portée, trop tôt : le joueur n'en sait rien ; trop farouche : on le lui dit).
func handle_tend_animal(peer_id: int, net_id: int, generation: int) -> String:
	var p := get_player(peer_id)
	_end_emote(p) # il s'est levé pour elle, même si elle s'écarte
	var b := animal_keeper.beast_of(net_id, generation)
	var refusal := AnimalKeeper.touch_refusal(p, b)
	if refusal.is_empty():
		if not animal_keeper.takes_tend_turn(p):
			refusal = AnimalKeeper.REFUSAL_TOO_SOON
		elif animal_keeper.is_wild(b, p.key):
			refusal = AnimalKeeper.REFUSAL_WILD
			game.receive_message.rpc_id(peer_id, refusal)
	if refusal.is_empty():
		_broadcast_gesture(peer_id, WS.GESTURE_TEND)
		var given := animal_keeper.tend(p, b)
		if given["item"] != "" or given["fed"]:
			_send_inventory(p)
		if given["message"] != "":
			game.receive_message.rpc_id(peer_id, given["message"])
		if given["item"] != "":
			journal_keeper.item_gained(p, given["item"])
		journal_keeper.gesture(p, Journal.TEND_ANIMAL)
		if given["fed"]:
			journal_keeper.gesture(p, Journal.FEED_ANIMAL)
			animal_keeper.note_fact(p, b, Journal.FACT_FED)
		else:
			animal_keeper.note_fact(p, b, Journal.FACT_PETTED)
		if given["item"] != "":
			animal_keeper.note_fact(p, b, Journal.FACT_GIFT)
	animal_action.emit(peer_id, "approcher", b.key if b != null else "", refusal)
	return refusal


## Un coup ne blesse, ne tue et ne rapporte jamais : la bête sursaute, fuit, et
## son troupeau se méfie de ce joueur-là ; au troisième, elle l'évite jusqu'au
## lendemain (AnimalKeeper.strike). Renvoie "" si le coup porte, sinon la
## raison, jamais dite.
func handle_hit_animal(peer_id: int, net_id: int, generation: int) -> String:
	var p := get_player(peer_id)
	_end_emote(p)
	var b := animal_keeper.beast_of(net_id, generation)
	var refusal := AnimalKeeper.touch_refusal(p, b)
	if refusal.is_empty() and not animal_keeper.takes_hit_turn(p):
		refusal = AnimalKeeper.REFUSAL_TOO_SOON
	if refusal.is_empty():
		_broadcast_gesture(peer_id, WS.GESTURE_DIG)
		if animal_keeper.strike(p, b):
			game.receive_message.rpc_id(peer_id, AnimalTexts.shoo(b.herd.def["key"], animal_keeper.registry))
			journal_keeper.gesture(p, Journal.SHOO_ANIMAL)
	animal_action.emit(peer_id, "frapper", b.key if b != null else "", refusal)
	return refusal


## Le carnet de route à l'écran (jalon 8, protocole 15) : le joueur l'ouvre
## et demande son carnet à jour (distances, compteurs : ils ne lui sont pas
## envoyés en continu). Réponse au seul demandeur, au plus une par
## WS.JOURNAL_REQUEST_INTERVAL.
@rpc("any_peer", "call_local", "reliable")
func request_journal() -> void:
	if not _admit(&"request_journal"):
		return
	handle_journal_request(_sender())


## Vrai si le carnet a été envoyé (joueur connu, pas trop tôt).
func handle_journal_request(peer_id: int) -> bool:
	var p := get_player(peer_id)
	if p == null or not journal_keeper.allow_request(peer_id, Time.get_ticks_msec()):
		return false
	game.receive_journal.rpc_id(peer_id, p.journal.to_network())
	return true


## La dernière piste est faite (le carnet a été ouvert) : plus de pistes pour
## ce joueur. Purement d'affichage, rien d'autre ne change.
@rpc("any_peer", "call_local", "reliable")
func request_pistes_done() -> void:
	if not _admit(&"request_pistes_done"):
		return
	handle_pistes_done(_sender())


## Vrai si le joueur est connu (pistes_done mis).
func handle_pistes_done(peer_id: int) -> bool:
	var p := get_player(peer_id)
	if p == null:
		return false
	p.journal.pistes_done = true
	return true


## Rentrer : le joueur réapparaît à sa base (ou au point de départ du monde).
@rpc("any_peer", "call_local", "reliable")
func request_go_home() -> void:
	if not _admit(&"request_go_home"):
		return
	if not _moves_too_soon(get_player(_sender())):
		handle_go_home(_sender())


func handle_go_home(peer_id: int) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	var refusal := _leave_refusal(p)
	if refusal != "":
		game.receive_message.rpc_id(peer_id, refusal_text(refusal))
		return refusal
	_send_home(p)
	game.receive_teleport.rpc_id(peer_id, p.position, p.raft_id, p.raft_local)
	journal_keeper.gesture(p, Journal.GO_HOME)
	return ""


## Dit à qui rentre, quand sa couchette n'est plus à bord, ou que rien n'est libre.
const HOME_ABOARD_LOST := "Il n'y a plus de couchette où te réveiller à bord : te voici à terre."


## Pourquoi `p` ne peut pas partir quand c'est lui qui le demande (H, passage) ; "" : il le
## peut, et c'est toujours vrai pour l'instant. Une seule réponse pour toutes ces demandes :
## là où H serait refusé, un passage ne doit pas servir à s'échapper. Un évanouissement ne
## se refuse pas.
func _leave_refusal(_p: ServerPlayer) -> String:
	return ""


## Vrai si le serveur vient de déplacer `p` : une nouvelle demande est un second appui, elle
## se tait. Se demande dans les request_*, jamais dans les handle_*.
func _moves_too_soon(p: ServerPlayer) -> bool:
	return p.last_move_ms >= 0 and travel_keeper.clock.call() - p.last_move_ms < WS.MOVE_REST * 1000.0


## La seule porte de tout déplacement décidé par le serveur : pose `p` à terre, pieds en
## `place`, ou à bord de `raft`, à `local` dans son repère (même s'il avance). Ce qu'il
## faisait s'arrête là : barre lâchée (et dite), émote finie ; la bête qui le suivait rentre
## de son côté, il n'a pas marché jusqu'ici ; son suivi reprend de là, et ses rapports partis
## de l'ancienne place ne comptent plus. L'appelant lui dit ensuite où il est
## (receive_teleport, receive_fainted).
func _move_player_to(p: ServerPlayer, place: Vector3, raft: VehicleManager.RaftData = null, local := Vector3.ZERO) -> void:
	var now := Time.get_ticks_msec()
	if vehicles.stop_driving(p.peer_id) != 0:
		game.receive_drive_status.rpc_id(p.peer_id, 0)
	p.left_raft = 0
	if raft != null:
		_put_aboard(p, raft, local)
	else:
		var left := p.position
		p.position = place
		p.set_raft_position(0, Vector3.ZERO)
		p.wait_ashore(left, now)
	p.start_tracking(now)
	_end_emote(p)
	animal_keeper.stop_following(p)
	waystone_keeper.forget_stroll(p)
	p.last_move_ms = now


## Pose `p` à terre en `place`, et le lui dit.
func put_player_at(p: ServerPlayer, place: Vector3) -> void:
	_move_player_to(p, place)
	game.receive_teleport.rpc_id(p.peer_id, p.position, p.raft_id, p.raft_local)


## Ramène `p` chez lui, sans rien lui envoyer d'autre que la barre lâchée et, s'il ne
## peut plus rentrer à bord, ce qui l'explique. Chez lui : à bord du radeau dont il a fait
## son chez-soi, où qu'il soit et même s'il avance, sinon à sa base, sinon (pas de base,
## base ou invitation retirée) au point d'arrivée. Commun au retour par H et au réveil
## d'un évanouissement.
func _send_home(p: ServerPlayer) -> void:
	if _has_lost_home_aboard(p):
		_set_home(p, p.home_base, "")
	var raft := vehicles.get_raft(_home_raft_id(p))
	var place: Variant = raft.shape.home_place(p.home_bed) if raft != null and bases.is_crew(raft.owner_key, p.key) else null
	if place != null:
		_move_player_to(p, Vector3.ZERO, raft, place)
		return
	if p.home_aboard != "":
		game.receive_message.rpc_id(p.peer_id, HOME_ABOARD_LOST)
	var base := bases.get_base(p.home_base)
	if base != null and not base.is_member(p.key):
		_set_home(p, 0, p.home_aboard, p.home_bed)
		base = null
	_move_player_to(p, home_position(base))


## Pose `p` à bord de `raft`, pieds en `local` dans son repère.
func _put_aboard(p: ServerPlayer, raft: VehicleManager.RaftData, local: Vector3) -> void:
	p.position = Raft.transform_at(raft.position, raft.yaw) * local
	p.set_raft_position(raft.id, local, raft.owner_key)
	p.wait_aboard(Time.get_ticks_msec())


## Pose `p` sur le dos de la tortue-île, où qu'elle soit : en `local`, ou s'il n'y tient pas (il
## était sur sa nageoire), au point le plus proche en allant vers le milieu. Faux : pas de tortue.
func _put_on_turtle(p: ServerPlayer, local: Vector3) -> bool:
	if _turtle() == null:
		return false
	var at := GreatShape.onto(GreatShape.turtle(0), local)
	p.position = _turtle().moment().place * at
	p.set_raft_position(WS.ABOARD_TURTLE, at)
	p.wait_aboard(Time.get_ticks_msec())
	return true


## Parti à bord d'un radeau, `p` y revient : à la même place si elle est libre, sinon
## au plus près. Faux : le radeau n'est plus là, ou n'a plus de place ; sa position
## dans le monde fait foi.
func _put_back_aboard(p: ServerPlayer) -> bool:
	if p.saved_aboard.has("turtle"):
		return _put_on_turtle(p, p.saved_aboard["local"])
	var raft := vehicles.raft_of_owner(p.saved_aboard["owner"]) if vehicles != null and not p.saved_aboard.is_empty() else null
	var place: Variant = raft.shape.place_at(p.saved_aboard["local"]) if raft != null else null
	if place != null:
		_put_aboard(p, raft, place)
	return place != null


# --- Passer d'une base à l'autre (jalon 11) ---------------------------------------------

## E devant la pierre de passage `from` : aller à la base `base_id`. `player_pos` : voir
## request_break. Tant qu'il n'est pas arrivé d'un déplacement, ou dans la seconde qui suit,
## c'est un second appui, parti de l'ancienne place : elle se tait, et sa position ne se lit pas.
@rpc("any_peer", "call_local", "reliable")
func request_passage(from: Vector3i, base_id: int, player_pos: Vector3) -> void:
	if not _admit(&"request_passage"):
		return
	var p := get_player(_sender())
	if p.waits_ashore or p.waits_aboard or _moves_too_soon(p):
		return
	_update_position(p.peer_id, player_pos)
	handle_passage(p.peer_id, from, base_id)


## Renvoie "" s'il est passé, sinon la raison du refus, qu'il apprend telle quelle (sauf
## celles de TravelKeeper.SILENT).
func handle_passage(peer_id: int, from: Vector3i, base_id: int) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	return _tell_travel(peer_id, travel_keeper.pass_to_base(p, from, base_id))


## Au pied de la pierre de chemin `from_key`, rallumée : aller à celui de `to_key` (option du
## monde, WorldRules.waystone_travel). Le reste comme request_passage.
@rpc("any_peer", "call_local", "reliable")
func request_waystone_travel(from_key: String, to_key: String, player_pos: Vector3) -> void:
	if not _admit(&"request_waystone_travel"):
		return
	var p := get_player(_sender())
	if p.waits_ashore or p.waits_aboard or _moves_too_soon(p):
		return
	_update_position(p.peer_id, player_pos)
	handle_waystone_travel(p.peer_id, from_key, to_key)


## Comme handle_passage.
func handle_waystone_travel(peer_id: int, from_key: String, to_key: String) -> String:
	var p := get_player(peer_id)
	if p == null:
		return "joueur inconnu"
	return _tell_travel(peer_id, travel_keeper.pass_to_stone(p, from_key, to_key))


func _tell_travel(peer_id: int, refusal: String) -> String:
	if refusal != "" and not TravelKeeper.SILENT.has(refusal):
		game.receive_message.rpc_id(peer_id, refusal)
	return refusal


# --- Le corps du Passeur (jalon 10, Voyage) -------------------------------------------

## Relève le corps de `p` (position du serveur, à l'heure `now` en secondes) :
## appui, chute mesurée, crans perdus, évanouissement à 0. Rien sans corps
## actif (Balade, corps coupé), ni pendant l'attente qui suit un
## repositionnement (Body.accepts) : elle se juge sur la position `reported`
## telle que le joueur l'a envoyée, pas sur celle du serveur (bridée, un
## rapport périmé venu de loin ne la déplace que d'un pas, assez près du point
## fixé pour finir l'attente à tort). Appelé à la fin de handle_report_position.
func sample_body(p: ServerPlayer, reported: Vector3, now: float) -> void:
	if p.body == null or not rules().body_enabled() or not p.body.accepts(reported, now, p.raft_id, p.raft_local):
		return
	var lost := _sample_fall(p, now)
	if lost <= 0:
		return
	print("[Serveur] « %s » perd %d cran(s) en tombant (forces %d)" % [p.nickname, lost, p.body.health])
	if p.body.is_fainted():
		_faint(p)
	else:
		_send_body(p, Body.CAUSE_FALL)


## Relève la position de `p` à l'heure `now` : son appui, puis la chute (Body).
## Crans perdus.
func _sample_fall(p: ServerPlayer, now: float) -> int:
	var y := p.position.y
	var support := _support_at(p, p.body.vertical_speed(y, now), p.body.keeps_falling(y, now))
	# À bord, l'eau sous le radeau n'amortit rien ; la mousse de la tortue-île, tout.
	var cushion := Callable()
	if p.raft_id == 0:
		cushion = _cushion_below
	elif p.raft_id == WS.ABOARD_TURTLE:
		cushion = func(_pos: Vector3) -> float: return 1.0
	return p.body.on_sample(p.position, now, support, cushion)


## Le temps passe pour les corps des joueurs connectés : l'appétit baisse
## (s'il compte dans ce monde), les forces reviennent, plus vite au coin du
## feu. Un message au joueur seulement quand un cran change.
func body_tick(delta: float) -> void:
	var r := rules()
	if not r.body_enabled():
		return
	var with_appetite := r.appetite_enabled()
	for id: int in players:
		var p: ServerPlayer = players[id]
		if p.body == null:
			continue
		if _runs_out_of_breath(p, delta):
			continue
		var peckish := with_appetite and p.body.digest(delta)
		var warm := p.body.health < WS.BODY_HEALTH_MAX and _rests_by_fire(p, delta)
		if p.body.regen(delta * (WS.BODY_REST_REGEN_FACTOR if warm else 1.0), with_appetite):
			_send_body(p, Body.CAUSE_REGEN)
			if warm and p.raft_id != WS.ABOARD_TURTLE: # ce n'est pas un feu
				journal_keeper.gesture(p, Journal.REST_BY_FIRE)
		elif peckish:
			_send_body(p, Body.CAUSE_NONE)


## Compte le souffle de `p` ; vrai s'il vient de s'évanouir. Il ne commence à y perdre des
## forces que WS.BREATH_GRACE secondes après la fin : le temps de remonter de lui-même.
func _runs_out_of_breath(p: ServerPlayer, delta: float) -> bool:
	var under := p.arrived and Breath.is_under(p.eye_position(), world.get_block)
	if under and breath_held and p.peer_id == WS.SERVER_PEER_ID:
		return false # retenu ; à l'air il se refait, en pause aussi, comme chez lui (Player._breathe)
	var before := p.breath.spent
	p.breath.step(delta, under)
	if p.body.gasp(Breath.forces_lost(before, p.breath.spent)) <= 0:
		return false
	if p.body.is_fainted():
		_faint(p)
		return true
	_send_body(p, Body.CAUSE_BREATH)
	return false


## Au coin du feu : `p` est à WS.BODY_REST_REACH blocs ou moins d'un feu de
## camp (à terre ou à bord), ou du totem d'une base dont il est membre, ou sur le dos tiède
## de la tortue-île. Assis ou debout, peu importe (une émote ne change aucune règle). Relu
## toutes les WS.BODY_REST_CHECK_SECONDS secondes ; feux et totems sont toujours posés par un
## joueur, donc dans les modifications (comme Recipes.station_near).
func _rests_by_fire(p: ServerPlayer, delta: float) -> bool:
	p.by_fire_wait -= delta
	if p.by_fire_wait > 0.0:
		return p.by_fire
	p.by_fire_wait = WS.BODY_REST_CHECK_SECONDS
	var fires: Array[int] = [Blocks.CAMPFIRE]
	if p.raft_id == WS.ABOARD_TURTLE:
		p.by_fire = true
		return true
	p.by_fire = _has_raft_by(p, func(shape: RaftShape, eye: Vector3) -> bool: return shape.has_block_near(eye, WS.BODY_REST_REACH, fires))
	var hearths: Array[int] = [Blocks.CAMPFIRE, Blocks.TOTEM]
	for pos in world.edits.find_blocks_near(Vector3i(p.eye_position().floor()), WS.BODY_REST_REACH, hearths):
		var base := bases.base_with_totem(pos)
		if world.get_block(pos) == Blocks.CAMPFIRE or (base != null and base.is_member(p.key)):
			p.by_fire = true
			break
	return p.by_fire


## Le joueur mange `item_key` (clé d'une nourriture de son sac) : la touche
## « Manger » choisit pour lui (Items.best_food), le sac le laisse choisir.
@rpc("any_peer", "call_local", "reliable")
func request_eat(item_key: String) -> void:
	if not _admit(&"request_eat"):
		return
	handle_eat(_sender(), item_key)


## Raisons d'un refus de handle_eat. Les deux dernières ne sont jamais dites :
## l'appétit ne compte pas dans ce monde (le client ne demande alors rien),
## une bouchée est encore en cours.
const EAT_REFUSAL_FULL := "Ton ventre est plein."
const EAT_REFUSAL_NOT_FOOD := "Ça ne se mange pas."
const EAT_REFUSAL_NONE_LEFT := "Tu n'en as plus dans ton sac."
const EAT_REFUSAL_NO_APPETITE := "pas d'appétit dans ce monde"
const EAT_REFUSAL_TOO_SOON := "bouchée en cours"


## Mange si c'est possible : un objet de moins, l'appétit remonte (au plus
## plein), le geste part chez les autres. Renvoie "" si c'est fait, sinon la
## raison du refus. Pas de prédiction chez le client : il attend receive_body
## (« eat »), et mâche alors.
func handle_eat(peer_id: int, item_key: String) -> String:
	var p := get_player(peer_id)
	if p == null or p.body == null or not rules().appetite_enabled():
		return EAT_REFUSAL_NO_APPETITE
	_end_emote(p) # il s'est levé pour manger (Player.eat), même si c'est refusé
	var registry: Variant = p.inventory.items_registry
	var food := Items.food_value(item_key, registry) if Items.is_known(item_key, registry) else 0
	var now := Time.get_ticks_msec()
	var refusal := ""
	if food <= 0:
		refusal = EAT_REFUSAL_NOT_FOOD
	elif not p.inventory.has_item(item_key):
		refusal = EAT_REFUSAL_NONE_LEFT
	elif p.body.is_sated():
		refusal = EAT_REFUSAL_FULL
	elif p.last_eat_ms >= 0 and now - p.last_eat_ms < WS.BODY_EAT_INTERVAL * 1000.0:
		refusal = EAT_REFUSAL_TOO_SOON
	if refusal.is_empty():
		p.last_eat_ms = now
		p.inventory.remove_item(item_key)
		p.body.eat(food)
		_broadcast_gesture(peer_id, WS.GESTURE_EAT)
		_send_inventory(p)
		_send_body(p, Body.CAUSE_EAT)
		journal_keeper.gesture(p, Journal.EAT)
	elif refusal != EAT_REFUSAL_TOO_SOON:
		game.receive_message.rpc_id(peer_id, refusal)
	eat_action.emit(peer_id, item_key, refusal)
	return refusal


func _send_body(p: ServerPlayer, cause: String) -> void:
	game.receive_body.rpc_id(p.peer_id, p.body.to_network(cause))


## Appui sous `p` (qui descend à `vertical_speed` blocs/s, négatif en
## descente ; -INF : inconnue, comptée comme rapide) : à la barre d'un radeau, sa
## place (amorti 0) ; à son bord, un de ses blocs, aux mêmes distances qu'à terre ;
## dans l'eau (pieds ou corps), aucun dégât ; sur un bloc plein, sous un des cinq
## points du pied, à au plus WS.BODY_GROUND_EPSILON de sa face du haut (ou un peu
## au-dessus des pieds, jusqu'à WS.BODY_EDGE_SINK : posé sur une arête), ou à au plus
## WS.BODY_NEAR_GROUND en descendant à WS.BODY_NEAR_GROUND_SPEED au plus
## (amorti : le plus grand des blocs d'appui les plus hauts ; 1 si de l'eau
## le recouvre : on tombe dans l'eau). null : en l'air.
## Le serveur ne sait pas si ce joueur marche sur les cubes ou sur le sol montré
## (relief sans cubes) : les deux portent (_grid_support, _shown_support), et l'on
## garde celui qui est le plus proche de ses pieds. S'il tombe encore (`falling` :
## Body.keeps_falling), il ne fait peut-être que passer devant l'une des deux
## hauteurs, ou glisser le long d'une paroi où l'on ne tient pas : l'appui ne vaut
## que s'il touche un sol montré où l'on tient (Body.Support.passing).
func _support_at(p: ServerPlayer, vertical_speed: float, falling := false) -> Body.Support:
	var pos := p.position
	var fast := vertical_speed < -WS.BODY_NEAR_GROUND_SPEED
	if p.raft_id == WS.ABOARD_TURTLE:
		var back := _shell_under(pos, WS.RAFT_DECK_TOLERANCE if fast else WS.BODY_NEAR_GROUND)
		return Body.Support.new(minf(back, pos.y), 1.0) if back > -INF else null
	if p.raft_id != 0 or vehicles.raft_driven_by(p.peer_id) != null:
		var raft := vehicles.get_raft(p.raft_id)
		if raft == null or raft.driver_peer == p.peer_id:
			return Body.Support.new(pos.y, 0.0)
		# À bord, le bloc du radeau sous ses pieds, cherché aussi loin qu'à terre.
		var top := raft.shape.support_under(p.raft_local, WS.RAFT_DECK_TOLERANCE if fast else WS.BODY_NEAR_GROUND)
		return null if is_nan(top) else Body.Support.new(pos.y - (p.raft_local.y - top), raft.shape.cushion_under(p.raft_local, top))
	var feet := Vector3i(pos.floor())
	if world.get_block(feet) == Blocks.WATER or world.get_block(feet + Vector3i.UP) == Blocks.WATER:
		return Body.Support.new(pos.y, 1.0)
	var reach := WS.BODY_GROUND_EPSILON if fast else WS.BODY_NEAR_GROUND
	var grid := _grid_support(pos, reach)
	var shown := _shown_support(pos, reach)
	var on_shown := shown != null and (grid == null or absf(shown.floor_y - pos.y) < absf(grid.floor_y - pos.y))
	var support := shown if on_shown else grid
	if great_keeper != null: # la mousse du dragon endormi porte, et amortit tout ; la tortue aussi
		var back := maxf(great_keeper.back_under(_foot_points(pos), pos.y, reach), _shell_under(pos, reach))
		if back > -INF and (support == null or back > support.floor_y):
			return Body.Support.new(minf(back, pos.y), 1.0)
	if falling and support != null and support.natural:
		support.passing = not _touches_shown_floor(pos)
	return support


## Hauteur du dos de la tortue-île sous les pieds `pos`, à `reach` au plus ; -INF : rien.
func _shell_under(pos: Vector3, reach: float) -> float:
	var out := -INF
	if _turtle() != null:
		var m := _turtle().moment()
		for point: Vector2 in _foot_points(pos):
			var y := GreatShape.top_at(TurtleRules.solid(m), m.place, point.x, point.y)
			if y <= pos.y + WS.BODY_EDGE_SINK and pos.y - y <= reach:
				out = maxf(out, y)
	return out


## Appui des blocs, sur la grille. Sous chaque point du pied, le premier bloc
## plein dont la face du haut est sous les pieds (ou un peu au-dessus : arête,
## marge des collisions), à `reach` au plus ; l'eau traversée avant lui amortit
## tout. null : rien.
func _grid_support(pos: Vector3, reach: float) -> Body.Support:
	var best: Body.Support = null
	var below := floori(pos.y + WS.BODY_EDGE_SINK) - 1
	for point: Vector2 in _foot_points(pos):
		var wet := false
		for k in int(ceilf(reach)) + 2:
			var cell := Vector3i(floori(point.x), below - k, floori(point.y))
			var face := float(cell.y + 1)
			if pos.y - face > reach:
				break
			var id := world.get_block(cell)
			if id == Blocks.WATER:
				wet = true
			if not Blocks.is_solid(id):
				continue
			if Blocks.is_solid(world.get_block(cell + Vector3i.UP)):
				break # recouvert : le long d'une paroi, pas dessus
			best = _higher_support(best, face, 1.0 if wet else Blocks.cushion_of(id), ShownGround.is_relief(id))
			break
	return best


## Appui du sol montré (World.foothold), avec la même portée, à la hauteur où le
## corps s'y pose (_rest_on), jamais au-dessus des pieds ; une paroi presque droite
## (ShownGround.FLOOR_MIN_NORMAL) ne porte jamais. null : rien.
func _shown_support(pos: Vector3, reach: float) -> Body.Support:
	var best: Body.Support = null
	for point: Vector2 in _foot_points(pos):
		var f := world.foothold(point.x, point.y, pos.y + WS.BODY_EDGE_SINK)
		if f == null or f.normal.y < ShownGround.FLOOR_MIN_NORMAL:
			continue
		var rest := _rest_on(f, pos, point)
		if pos.y - rest > reach:
			continue
		best = _higher_support(best, minf(rest, pos.y),
			1.0 if world.get_block(f.cell + Vector3i.UP) == Blocks.WATER else Blocks.cushion_of(world.get_block(f.cell)), true)
	return best


## Hauteur des pieds `pos` d'un corps posé sur le plan du pan `f`, vu sous le point
## du pied `point`. Le bas du corps est arrondi : dans une pente, il la touche de
## côté et s'arrête un peu au-dessus d'elle, jamais plus haut que ce pan sous un
## coin du pied.
static func _rest_on(f: ShownGround.Foothold, pos: Vector3, point: Vector2) -> float:
	var away := point - Vector2(pos.x, pos.z)
	var rest := f.y + (f.normal.x * away.x + f.normal.z * away.y) / f.normal.y + WS.PLAYER_RADIUS * (1.0 / f.normal.y - 1.0)
	return rest if away == Vector2.ZERO else minf(rest, f.y)


## Vrai si les pieds `pos` touchent un pan montré où l'on tient.
func _touches_shown_floor(pos: Vector3) -> bool:
	for point: Vector2 in _foot_points(pos):
		var f := world.foothold(point.x, point.y, pos.y + WS.BODY_EDGE_SINK)
		if f != null and not f.is_steep() and pos.y - _rest_on(f, pos, point) <= WS.SHOWN_TOUCH:
			return true
	return false


## Le plus haut des deux appuis (`best` : null, le premier) ; à la même hauteur,
## le plus grand amorti, et du sol naturel seulement si les deux en sont.
static func _higher_support(best: Body.Support, floor_y: float, cushion: float, natural: bool) -> Body.Support:
	if best == null or floor_y > best.floor_y + WS.BODY_FALL_TOLERANCE:
		best = Body.Support.new(floor_y, cushion)
		best.natural = natural
	elif floor_y >= best.floor_y - WS.BODY_FALL_TOLERANCE:
		best.cushion = maxf(best.cushion, cushion)
		best.natural = best.natural and natural
	return best


## Amorti sous la position `pos` (plus bas d'une chute vue à la remontée) :
## l'eau compte pour 1 ; sinon le plus grand amorti des premiers blocs pleins
## sous les cinq points du pied, jusqu'à WS.BODY_CUSHION_PROBE blocs plus bas.
func _cushion_below(pos: Vector3) -> float:
	var best := 0.0
	var top := floori(pos.y + WS.BODY_FALL_TOLERANCE)
	for point: Vector2 in _foot_points(pos):
		for k in WS.BODY_CUSHION_PROBE + 1:
			var id := world.get_block(Vector3i(floori(point.x), top - k, floori(point.y)))
			if id == Blocks.WATER:
				return 1.0
			if Blocks.is_solid(id):
				best = maxf(best, Blocks.cushion_of(id))
				break
	return best


## Les cinq points du pied (x, z) : le centre et quatre coins à
## WS.BODY_FOOT_SPREAD × WS.PLAYER_RADIUS.
static func _foot_points(pos: Vector3) -> Array[Vector2]:
	var r := WS.BODY_FOOT_SPREAD * WS.PLAYER_RADIUS
	return [Vector2(pos.x, pos.z), Vector2(pos.x - r, pos.z - r), Vector2(pos.x + r, pos.z - r),
		Vector2(pos.x - r, pos.z + r), Vector2(pos.x + r, pos.z + r)]


## Les forces de `p` sont à 0 : il s'évanouit et se réveille chez lui (comme
## par H), forces à WS.BODY_FAINT_HEALTH, appétit inchangé, sac, barre, bloc
## tenu et carnet intacts. Lui seul est prévenu (receive_fainted, à la place
## de receive_teleport) ; les autres le voient seulement partir. Barreur : il
## lâche la barre, le radeau reste où il est (son propriétaire peut toujours
## l'appeler).
func _faint(p: ServerPlayer) -> void:
	var where := p.position
	_send_home(p)
	var base := bases.get_base(p.home_base)
	var base_name := base.name if base != null else ""
	p.body.wake()
	print("[Serveur] « %s » s'est évanoui en %s : réveil en %s" % [p.nickname, where, p.position])
	game.receive_fainted.rpc_id(p.peer_id, p.position, base_name, where, p.raft_id, p.raft_local)
	_send_body(p, Body.CAUSE_FAINT)
	journal_keeper.note(p, Journal.ETAPES, Journal.FIRST_FAINT)
	fainted.emit(p.peer_id)


## Où réapparaître à une base : la place debout que l'on atteint depuis le totem sans
## traverser un bloc (jamais de l'autre côté du mur contre lequel il est posé), hors d'un
## radeau échoué ; à sa hauteur ou plus bas, sinon plus haut (un meuble contre lui), et sur
## sa tête en dernier. Rien de tel : la place libre la plus proche à vol d'oiseau, sinon la
## première à l'air libre au-dessus, sinon le point d'apparition du monde (aussi sans base).
func home_position(base: BaseManager.BaseData) -> Vector3:
	if base == null:
		return spawn_point
	var t := base.totem
	for pleases: Callable in [func(c: Vector3i) -> bool: return c.y <= t.y, func(c: Vector3i) -> bool: return c != t + Vector3i.UP, func(_c: Vector3i) -> bool: return true]:
		var beside: Variant = Standing.nearest(t, world.get_block, func(c: Vector3i) -> bool: return pleases.call(c) and _is_clear_of_rafts(c))
		if beside != null:
			return Vector3(beside) + Vector3(0.5, 0.0, 0.5)
	var best := Vector3.ZERO
	var best_d := INF
	var r := WS.BASE_RESPAWN_SEARCH
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var c := t + Vector3i(dx, dy, dz)
				if (dx == 0 and dz == 0) or not Standing.holds(c, world.get_block):
					continue
				# On préfère rester au niveau du totem.
				var d := Vector3(dx, dy * 2, dz).length()
				if d < best_d:
					best_d = d
					best = Vector3(c) + Vector3(0.5, 0.0, 0.5)
	if best_d < INF:
		return best
	for y in range(t.y + 1, WS.WORLD_HEIGHT - 1):
		var c := Vector3i(t.x, y, t.z)
		if world.get_block(c) == Blocks.AIR and world.get_block(c + Vector3i.UP) == Blocks.AIR:
			return Vector3(c) + Vector3(0.5, 0.0, 0.5)
	return spawn_point


## Vrai si qui se tient debout en `c` n'est pas dans un radeau.
func _is_clear_of_rafts(c: Vector3i) -> bool:
	return not vehicles.occupies_block(c) and not vehicles.occupies_block(c + Vector3i.UP)


## Casse un bloc si l'action est valide. Renvoie "" si c'est fait, sinon la
## raison du refus. Un bloc d'origine de la famille d'un outil du sac en
## emmène d'autres (_break_with_tool) ; la main nue fait tout le reste.
func handle_break(peer_id: int, pos: Vector3i) -> String:
	var p := get_player(peer_id)
	_end_emote(p) # il s'est levé pour creuser (geste joué chez lui), même si c'est refusé
	var refusal := break_refusal(p, pos)
	if refusal.is_empty():
		var current := world.get_block(pos)
		var totem_base := _totem_base_at(pos)
		# Bloc d'origine (jamais posé par un joueur) : lui seul se glane, et
		# lui seul met un outil en route.
		var natural := world.edits.get_raw_block(pos) < 0
		var tree := _tree_of(p, pos) if natural else null
		if tree != null and _strike_tree(p, pos, current, tree):
			block_action.emit(peer_id, "casser", pos, refusal)
			return refusal
		_set_block(pos, Blocks.AIR)
		_broadcast_gesture(peer_id, WS.GESTURE_DIG)
		if totem_base != null:
			_remove_base(totem_base)
		elif not Blocks.is_unlimited(current):
			p.inventory.add(Blocks.drop_of(current))
			var found := gleaner.glean(p, world.shape.world_seed, current, pos, DayCycle.day_number(world_time)) \
				if natural else ""
			# Un arbre qui ne tombera pas (il porte quelque chose, il touche un endroit protégé) :
			# un bloc à la fois, même à la hache. D'un coup, sa couronne resterait en l'air sans
			# qu'on ait rien vu venir.
			var one_by_one := tree != null and (tree.carries or tree.kept)
			var more := _break_with_tool(p, pos, current) if natural and not one_by_one else 0
			if tree != null:
				grove_keeper.taken_apart(p, tree.tree)
			_send_inventory(p)
			journal_keeper.block_gathered(p, current, 1 + more)
			if not found.is_empty():
				journal_keeper.item_gained(p, found)
	else:
		_reject_break(peer_id, pos)
		_block_refusal_message(peer_id, refusal)
	block_action.emit(peer_id, "casser", pos, refusal)
	return refusal


## Un arbre qui tombe passe à cette distance de quelqu'un ou d'une bête (blocs), qui se
## trouve à moins de cette hauteur de son pied.
const FALL_CLEARANCE := 1.2
const FALL_HEIGHT := 6.0

## L'arbre dont `pos` est un bloc d'origine, tel que `p` peut le couper, ou null.
func _tree_of(p: ServerPlayer, pos: Vector3i) -> Felling:
	var t := Felling.tree_at(world.shape, pos)
	if t == Vector4i.ZERO:
		return null
	var f := Felling.read(world.shape, world.edits, t)
	f.kept = _keeps_tree(p, f)
	return f


## Un coup sur le bloc d'origine `pos` de l'arbre `f` (Felling) : le rondin qui part est
## le plus haut, et l'arbre tombe quand il ne tient plus que par son pied. Faux si
## ce bloc se prend comme un autre (feuille, arbre qui porte quelque chose…).
func _strike_tree(p: ServerPlayer, pos: Vector3i, block_id: int, f: Felling) -> bool:
	var tool := ToolEffects.tool_for(p.inventory, block_id)
	var more := 0 if tool.is_empty() else int(Items.tool_of(tool, p.inventory.items_registry).get("extra", 0))
	var hit := f.strike(pos, more, WS.STACK_MAX - p.inventory.get_count(Blocks.LOG))
	if hit["next"] == Felling.Next.BLOCK:
		var guessed := Felling.first_taken(world.shape, world.edits, pos)
		if guessed != pos:
			_reject(p.peer_id, guessed) # chez lui, il a ôté celui-là
		return false
	var found := ""
	if block_id == Blocks.LEAVES:
		found = gleaner.glean(p, world.shape.world_seed, block_id, pos, DayCycle.day_number(world_time))
		_set_block(pos, Blocks.AIR)
		p.inventory.add(Blocks.drop_of(block_id))
	var taken := 0
	if block_id == Blocks.LOG:
		grove_keeper.struck(p, f) # avant les blocs de ce coup
	for cell: Vector3i in hit["logs"]:
		_set_block(cell, Blocks.AIR)
		taken += p.inventory.add(Blocks.drop_of(Blocks.LOG))
	_broadcast_gesture(p.peer_id, WS.GESTURE_DIG)
	if hit["next"] == Felling.Next.FALL:
		var way := _fall_way(p, f.tree)
		# Chez les autres, un seul message ôte tout (receive_tree_fell).
		for cell: Vector3i in hit["leaves"]:
			world.apply_block_change(cell, Blocks.AIR)
		p.inventory.add(Blocks.LEAVES, Felling.leaves_given((hit["leaves"] as Array).size()))
		tree_fell.emit(f, way)
		grove_keeper.fell(p, f, way)
	_send_inventory(p)
	if taken > 0:
		journal_keeper.block_gathered(p, Blocks.LOG, taken)
	if block_id != Blocks.LOG:
		journal_keeper.block_gathered(p, block_id, 1)
	if not found.is_empty():
		journal_keeper.item_gained(p, found)
	return true


## Vrai si un bloc de l'arbre est chez quelqu'un d'autre, dans la zone d'une pierre
## ou contre un chunk qu'on ne sait pas lire (on y a peut-être pendu quelque chose) :
## personne ne le fait tomber d'un coup.
func _keeps_tree(p: ServerPlayer, f: Felling) -> bool:
	if tree_is_unread(f.tree):
		return true
	var cells := f.cells()
	return cells.any(func(cell: Vector3i) -> bool: return bases.build_refusal(p.key, cell) != "") or tree_touches_stone(f.tree, cells)


## Vrai si un morceau du monde qu'on ne sait pas lire est contre l'arbre `t`, ou à `under`
## blocs sous son pied : on y a peut-être pendu, ou creusé, quelque chose.
func tree_is_unread(t: Vector4i, under := 0) -> bool:
	var out := WS.TREE_CROWN_RADIUS + 1
	var lo := ChunkEdits.chunk_of(Vector3i(t.x - out, t.z - under, t.y - out))
	var hi := ChunkEdits.chunk_of(Vector3i(t.x + out, t.w + 1, t.y + out))
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				if world.edits.is_locked(Vector3i(x, y, z)):
					return true
	return false


## Vrai si l'un des blocs `cells` de l'arbre `t` est dans la zone d'une pierre de chemin.
func tree_touches_stone(t: Vector4i, cells: Array[Vector3i]) -> bool:
	if waystone_keeper.state == null:
		return false
	# Aucune zone sur ses colonnes (presque toujours) : ne pas la chercher bloc par bloc.
	var out := WS.TREE_CROWN_RADIUS + 1
	var around := Rect2i(t.x - out, t.y - out, 2 * out + 1, 2 * out + 1)
	return waystone_keeper.state.guard_rects().any(func(r: Rect2i) -> bool: return r.intersects(around)) \
		and cells.any(func(cell: Vector3i) -> bool: return waystone_keeper.build_refusal(cell) != "")


## Vers où tombe l'arbre `t` (Felling.way) que `p` vient d'abattre, ou qui se couche à son
## passage (GroveKeeper) : ni sur une construction, ni sur quelqu'un, une bête ou un radeau ;
## sur un autre arbre, faute de mieux.
func _fall_way(p: ServerPlayer, t: Vector4i) -> int:
	var reach := t.w - t.z + WS.TREE_CROWN_RADIUS + 2 # de son pied au bout de sa couronne, et un peu plus
	var folk: Array[Vector3] = []
	for id: int in players:
		folk.append((players[id] as ServerPlayer).position)
	for b in animal_keeper.beasts_near(Vector3(t.x + 0.5, t.z, t.y + 0.5), reach):
		folk.append(b.pos)
	folk = folk.filter(func(at: Vector3) -> bool: return absf(at.y - t.z) < FALL_HEIGHT)
	var afloat := vehicles.covers_columns(Rect2i(t.x - reach, t.y - reach, 2 * reach + 1, 2 * reach + 1))
	var columns := {} # colonne -> quelque chose l'arrête là
	var blocked := func(at: Vector2) -> bool:
		var c := Vector2i(at.floor())
		if not columns.has(c):
			columns[c] = _is_built(t, c) or afloat and vehicles.covers_columns(Rect2i(c, Vector2i.ONE))
		return columns[c] or folk.any(func(q: Vector3) -> bool: return Vector2(q.x, q.z).distance_to(at) < FALL_CLEARANCE)
	return Felling.way(t, p.position, blocked, Felling.others(world.shape, world.edits, t))


## Vrai si l'arbre `t`, en tombant, passerait sur une construction dans la colonne `c`.
func _is_built(t: Vector4i, c: Vector2i) -> bool:
	for y in range(t.z - 3, t.w + 2):
		var id := world.edits.get_raw_block(Vector3i(c.x, y, c.y))
		if id <= 0 or Blocks.shown(id) == Blocks.WATER:
			continue
		# De la pierre ou de la terre remise dans le sol n'arrête rien ; au-dessus, c'est un mur.
		if not ShownGround.is_relief(Blocks.shown(id)) or y >= world.shape.surface_height(c.x, c.y):
			return true
	return false


## Raison pour laquelle le joueur `p` ne peut pas casser le bloc `pos`, "" s'il
## le peut. Rien n'est changé. Vaut pour le bloc visé comme pour chacun de
## ceux qu'un outil prend en plus.
func break_refusal(p: ServerPlayer, pos: Vector3i) -> String:
	var refusal := _check_common(p, pos)
	if not refusal.is_empty():
		return refusal
	var current := world.get_block(pos)
	if pos.y < WS.MIN_BREAKABLE_Y:
		return "fond du monde"
	if current == Blocks.UNKNOWN:
		# Son id d'origine reste dans la sauvegarde pour la version ou le
		# pack qui sait le lire : on ne le casse pas.
		var raw := world.edits.get_raw_block(pos)
		return "bloc inconnu (n° %d, %s) : gardé tel quel" % [raw, Blocks.unknown_origin(raw)]
	if Blocks.is_reserved(current):
		# Posé par une version plus récente, qui saura le casser : c'est ce
		# jeu qui est trop ancien, pas un bloc fait pour rester.
		return "bloc d'une version plus récente du jeu (%s) : gardé tel quel" % Blocks.get_display_name(current)
	if Blocks.is_unbreakable(current):
		# Réglage « unbreakable » (pierres de chemin, blocs d'un pack) :
		# message tiré de la définition, jamais propre à un bloc.
		return "%s (%s)" % [UNBREAKABLE_REFUSAL, Blocks.get_display_name(current)]
	if not Blocks.is_breakable(current):
		return "rien à casser"
	var totem_base := _totem_base_at(pos)
	if totem_base != null:
		return "" if totem_base.owner_key == p.key else "seul %s peut retirer ce totem" % totem_base.owner_name
	# Zone protégée d'une pierre de chemin d'abord : la pierre reste à tous,
	# même dans une base fondée autour par une version plus ancienne.
	refusal = waystone_keeper.build_refusal(pos)
	if refusal.is_empty() and great_keeper != null:
		refusal = great_keeper.build_refusal(pos)
	if refusal.is_empty():
		refusal = bases.build_refusal(p.key, pos)
	if refusal.is_empty() and not Blocks.is_unlimited(current) and not p.inventory.can_add(Blocks.drop_of(current)):
		refusal = "inventaire plein" # sinon le bloc serait perdu
	return refusal


## Base dont le totem est en `pos`, ou null.
func _totem_base_at(pos: Vector3i) -> BaseManager.BaseData:
	return bases.base_with_totem(pos) if world.get_block(pos) == Blocks.TOTEM else null


## Outil facultatif (ToolEffects) : après le bloc d'origine `block_id` cassé
## en `pos`, prend à la suite les blocs que l'outil du sac atteint, tant qu'ils
## sont d'origine et du même id. Chacun repasse tous les refus d'un cassage ;
## le premier arrête la série, sans message. Rien n'est glané en plus.
## L'appelant envoie l'inventaire. Rend le nombre de blocs pris en plus.
func _break_with_tool(p: ServerPlayer, pos: Vector3i, block_id: int) -> int:
	var taken := 0
	var key := ToolEffects.tool_for(p.inventory, block_id)
	if key.is_empty():
		return taken
	for cell in ToolEffects.cells(Items.tool_of(key, p.inventory.items_registry), pos, p.eye_position()):
		if not break_refusal(p, cell).is_empty() or world.edits.get_raw_block(cell) >= 0 or world.get_block(cell) != block_id:
			break
		_set_block(cell, Blocks.AIR)
		p.inventory.add(Blocks.drop_of(block_id))
		taken += 1
	return taken


## Pose un bloc si l'action est valide. Renvoie "" si c'est fait, sinon la
## raison du refus.
func handle_place(peer_id: int, pos: Vector3i, block_id: int) -> String:
	var p := get_player(peer_id)
	_end_emote(p) # il s'est levé pour poser (geste joué chez lui), même si c'est refusé
	var refusal := _check_common(p, pos)
	if refusal.is_empty():
		var unlimited := Blocks.is_unlimited(block_id)
		if not Blocks.is_placeable(block_id) and not unlimited:
			refusal = "bloc non posable"
		elif not Blocks.goes_ashore(block_id):
			refusal = "se pose à bord d'un radeau (%s)" % Blocks.get_display_name(block_id)
		elif not unlimited and not p.inventory.has(block_id):
			refusal = "pas dans l'inventaire"
		elif not Blocks.is_replaceable(world.get_block(pos)):
			refusal = "emplacement occupé"
		elif not _has_solid_neighbor(pos):
			refusal = "rien pour s'appuyer"
		elif _intersects_a_player(pos):
			refusal = "un joueur est là"
		elif vehicles.occupies_block(pos):
			refusal = "un radeau est là"
		else:
			# Zone protégée d'une pierre de chemin (totem compris), puis la base.
			refusal = waystone_keeper.build_refusal(pos)
			if refusal.is_empty() and great_keeper != null:
				refusal = great_keeper.place_refusal(pos)
			if refusal.is_empty():
				refusal = bases.creation_refusal(p, pos) if block_id == Blocks.TOTEM else bases.build_refusal(p.key, pos)
			if refusal.is_empty() and Blocks.is_passage(block_id):
				refusal = travel_keeper.placement_refusal(p, pos)
	if refusal.is_empty():
		if Blocks.is_unlimited(block_id):
			_set_block(pos, block_id)
		else:
			p.inventory.remove(block_id)
			_set_block(pos, block_id)
			_send_inventory(p)
		_broadcast_gesture(peer_id, WS.GESTURE_PLACE)
		journal_keeper.block_placed(p, block_id)
		if block_id == Blocks.TOTEM:
			_create_base(p, pos)
	else:
		_reject(peer_id, pos)
		_block_refusal_message(peer_id, refusal)
		if p != null:
			_send_inventory(p) # annule une éventuelle prédiction côté client
	block_action.emit(peer_id, "poser", pos, refusal)
	return refusal


func _check_common(p: ServerPlayer, pos: Vector3i) -> String:
	if p == null:
		return "joueur inconnu"
	if not World.is_inside_world(pos):
		return "hors du monde"
	if not _is_within_reach(p, pos):
		return "trop loin"
	if world.edits.is_locked_at(pos):
		# Sauvegardé par une version plus récente : on ne sait pas le lire,
		# on ne le réécrit donc jamais (voir WorldSave.load_chunk_edits).
		return "morceau de monde d'une version plus récente : gardé tel quel"
	return ""


## Vrai si le bloc `pos` est à portée des yeux de `p` : distance à son point le plus proche,
## comme le rayon du client qui s'arrête sur la face touchée (le centre peut être 0,87 plus
## loin).
func _is_within_reach(p: ServerPlayer, pos: Vector3i) -> bool:
	var eye := p.eye_position()
	return eye.distance_to(eye.clamp(Vector3(pos), Vector3(pos) + Vector3.ONE)) <= WS.PLAYER_REACH + WS.REACH_TOLERANCE


## On pose un bloc contre un autre (pas en plein ciel), comme le client.
func _has_solid_neighbor(pos: Vector3i) -> bool:
	for d: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
		if Blocks.is_solid(world.get_block(pos + d)):
			return true
	return false


## Vrai si le corps d'un joueur occupe la case `pos`. Le serveur ne sait pas si ce
## joueur voit la grille ou le sol montré (relief sans cubes), dont les hauteurs
## diffèrent un peu : il ne refuse que si la case est prise dans les deux
## lectures (World.body_fills). La même règle dans les deux affichages :
## chacun la vérifie d'abord chez lui, dans la sienne.
func _intersects_a_player(pos: Vector3i) -> bool:
	for id: int in players:
		var p: ServerPlayer = players[id]
		if world.body_fills(p.body_aabb(), p.position, pos):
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


## De même pour un coup en `pos` : sur un arbre, c'est un autre rondin qu'il avait ôté chez lui.
func _reject_break(peer_id: int, pos: Vector3i) -> void:
	_reject(peer_id, pos)
	var guessed := Felling.first_taken(world.shape, world.edits, pos)
	if guessed != pos:
		_reject(peer_id, guessed)


func _send_inventory(p: ServerPlayer) -> void:
	game.receive_inventory.rpc_id(p.peer_id, p.inventory.to_network())


# --- Sauvegarde -----------------------------------------------------------------

## Écrit tout ce qui a changé. Rend la première erreur : ce qui n'a pas pu s'écrire est
## gardé (WorldSave.unwritten, chunks à refaire) et retenté à la sauvegarde suivante.
func save_all() -> Error:
	# Le monde peut déjà avoir été libéré (retour au menu, qui a sauvegardé avant).
	if save == null or not is_instance_valid(world):
		return OK
	if guard != null:
		guard.before_save()
	save.last_played_at = Time.get_datetime_string_from_system(true)
	# On tente chaque partie même si une autre a échoué, en gardant la 1re erreur.
	# waystones.json avant les chunks (voir WaystoneKeeper.store_now).
	var errors: Array[Error] = [save.store_unwritten(), _store_world(true),
		waystone_keeper.store_file() if waystone_keeper != null else OK,
		great_keeper.store_file() if great_keeper != null else OK,
		store_blocks(true)]
	# Les blocs des radeaux d'abord : coupée entre les deux, la sauvegarde a toujours
	# de quoi rendre chaque radeau entier.
	if not _vehicles_unreadable:
		errors.append(save.store_vehicles(vehicles.vehicles_to_save()))
	if not _rafts_unreadable:
		errors.append(save.store_rafts(vehicles.to_save()))
	if not _bases_unreadable:
		errors.append(save.store_bases(bases.to_save()))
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
	return guard.after_save(err) if guard != null else err


## world.json, tel que la partie est à l'instant. `before_blocks` : voir GroveKeeper.to_save.
func _store_world(before_blocks: bool) -> Error:
	save.world_time = world_time
	if grove_keeper != null:
		save.felled = grove_keeper.to_save(before_blocks)
	return save.store_to_disk()


## Écrit les blocs modifiés : le seul chemin, pour une sauvegarde entière comme pour une base
## qui naît ou une pierre rallumée. Un arbre tombé ou rendu depuis la dernière fois est d'abord
## marqué dans world.json (`marked` : c'est fait), puis démarqué, ses blocs écrits : le jeu coupé
## entre les deux, le monde rouvert sait le finir (GroveKeeper).
func store_blocks(marked := false) -> Error:
	var err := OK
	if not marked and grove_keeper != null and grove_keeper.has_marks():
		err = _store_world(true)
	var blocks := save.store_chunk_edits(world.edits) # même si world.json n'a pas pu s'écrire
	if blocks == OK and grove_keeper != null and grove_keeper.blocks_stored():
		blocks = _store_world(false)
	return err if err != OK else blocks


## Arrête le serveur (retour au menu) : plus de diffusion ni de sauvegarde
## automatique. À appeler après save_all().
func shutdown() -> void:
	for t in [_autosave_timer, _sync_timer, _animal_timer, _time_timer]:
		if t != null:
			t.stop()
	players.clear()
	save = null
	if guard != null:
		guard.close()


func _exit_tree() -> void:
	save_all()
	if guard != null:
		guard.close()
