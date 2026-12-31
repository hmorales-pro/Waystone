extends GameLink
## Scène de partie. Côté serveur, démarre GameServer (qui prépare le monde).
## Côté client (y compris le joueur local du serveur), reçoit du serveur les
## infos du monde, l'inventaire, les changements de blocs, la position des
## autres joueurs et l'heure du monde (ciel, lumières des blocs), et une copie
## de son carnet de route (jalon 8 : pistes, notifications « Carnet : … ✎ »,
## et le carnet à l'écran, touche J, remis à jour à l'ouverture). Jalon 8
## aussi : l'apparence de chaque Passeur (vérifiée par le serveur) et les
## émotes des autres joueurs (receive_player_emote). Jalon 10 : en Voyage,
## les forces et l'appétit du Passeur (receive_body, jauges) et l'évanouissement
## (receive_fainted : écran noir, réveil chez soi, repère sur la carte) ; et
## les bêtes autour de lui (receive_animals_state, AnimalField).

const PlayerScene := preload("res://client/player.tscn")
const MENU_SCENE := "res://scenes/main.tscn"

signal local_player_spawned(player: Player)
## Une pierre de chemin reçue du serveur (receive_waystone) : sa clé et
## l'événement ("found", "revealed", "lit", "vein", "help", "moved"), pour les
## tests et l'essai du filon (VeinTrial).
signal waystone_received(key: String, event: String)
## La Pierre-Mère reçue du serveur (receive_mother : "lit"), pour les tests.
signal mother_received(event: String)

## La Pierre-Mère s'embrase (carte de texte chez tous les présents) ; un
## absent ce soir-là l'apprend à son retour (étape « La Pierre-Mère » reçue
## avec l'épilogue « absent ») ; « Revoir l'aurore » choisi dans le carnet.
const MOTHER_LIT_TITLE := "La Pierre-Mère s'embrase."
const MOTHER_LIT_TEXT := "Cette nuit, le ciel s'en souviendra."
const MOTHER_ABSENT_TEXT := "Pendant ton absence, la Pierre-Mère s'est embrasée (jour %d). Ton carnet en parle."
const AURORA_REPLAY_NOTICE := "L'aurore passe au nord."
## Une pierre rallumée en révèle une autre : ce que la carte a de neuf, son filon
## ou (monde d'avant les filons) elle-même. KeyLabels.fill.
const NEW_VEIN_NOTICE := "Ta carte ({toggle_map}) montre un nouveau filon."
const NEW_STONE_NOTICE := "Ta carte ({toggle_map}) montre où dort une autre pierre."
## Corps du Passeur (jalon 10) : annonce à la première entrée dans un monde
## Voyage (une fois par joueur), blessure, évanouissement.
const VOYAGE_NOTICE_TITLE := "Voyage"
const VOYAGE_NOTICE_TEXT := "Ce monde est en Voyage : une chute fait mal, au pire tu t'évanouis et te réveilles chez toi ; et l'appétit vient en marchant.\nTu ne perdras jamais rien."
## La même, dans un monde Voyage sans appétit (réglage coupé).
const VOYAGE_NOTICE_TEXT_NO_APPETITE := "Ce monde est en Voyage : une chute fait mal, au pire tu t'évanouis et te réveilles chez toi.\nTu ne perdras jamais rien."
## Grandes créatures : annonce, une fois par joueur et par monde. Elle ne dit pas laquelle.
const GREAT_NOTICE_TITLE := "Grandes créatures"
const GREAT_NOTICE_TEXT := "On raconte que de très grandes bêtes, rares et paisibles, vivent quelque part dans ce pays. Rien ne presse."
const GREAT_NOTICE_HOST := "\nPour jouer sans elles : « Ses options… », sur la fiche de ce monde."
const HURT_NOTICE := "Tu t'es fait mal en tombant."
## L'appétit (touches selon le clavier, KeyLabels.fill) : bas, puis vide ; et
## vide quand il n'empêche que les forces de revenir (WS.BODY_HUNGRY_NO_SPRINT
## faux).
const APPETITE_LOW_NOTICE := "Ton ventre gargouille. Mange quelque chose ({eat})."
const APPETITE_EMPTY_NOTICE := "Ton ventre est vide : tu ne cours plus, et la fatigue ne passe plus. ({eat} : manger)"
const APPETITE_EMPTY_NOTICE_SPRINT := "Ton ventre est vide : la fatigue ne passe plus. ({eat} : manger)"
## Replacé par le serveur dans une base, pendant que le pays s'y dessine.
const GOING_TEXT := "Vers « %s »…"
const FAINT_TITLE := "Tu t'es évanoui…"
const FAINT_TEXT_BASE := "Tu te réveilles près du totem de « %s ». Rien ne manque dans ton sac."
const FAINT_TEXT_ARRIVAL := "Tu te réveilles au point d'arrivée. Rien ne manque dans ton sac."
const FAINT_TEXT_ABOARD := "Tu te réveilles à bord de ton radeau. Rien ne manque dans ton sac."
const FAINT_TEXT_ABOARD_OF := "Tu te réveilles à bord du radeau de %s. Rien ne manque dans ton sac."
## L'hôte coupé du réseau (_on_host_cut_off) : personne n'était encore entré, ou si.
const HOST_NOT_ALLOWED := "Un ami veut te rejoindre, mais ton ordinateur empêche Waystone de lui répondre. S'il te demande la permission, réponds « Autoriser »."
const HOST_CUT := "Le réseau s'est coupé : tes amis sont sortis de la partie. Ils peuvent la rejoindre de nouveau."

@onready var world: World = $World
@onready var players: Node3D = $Players
@onready var vehicles: Node3D = $Vehicles
@onready var bases_root: Node3D = $Bases
@onready var server: GameServer = $Server
@onready var welcome: WelcomeLink = $Welcome
@onready var hud: Hud = $Hud
@onready var sky: SkyController = $Sky
@onready var block_lights: BlockLights = $BlockLights

var local_player: Player
## Copie locale de l'inventaire (le serveur fait foi).
var inventory := Inventory.new()
## Autres joueurs affichés : peer_id -> RemotePlayer.
var remote_players := {}
## Radeaux affichés : id -> Raft.
var rafts := {}
## Ceux dont on a redemandé tous les blocs (id -> true).
var _rafts_asked := {}
## Bases connues : id -> {id, owner_name, name, totem (Vector3i), guests}.
## Toujours modifié sur place (le joueur et le HUD en gardent la référence).
var bases := {}
## Base où l'on réapparaît (0 = point de départ du monde).
var home_base := 0
## Radeau de son chez-soi, s'il est à bord (0 : à terre) ; il passe avant la base.
var home_raft := 0
var home_bed := Vector3i.ZERO # et sa couchette, à bord
var _base_labels := {} # id -> Label3D
## Faux si le relief calculé ici diffère de celui de l'hôte (voir
## WorldShape.fingerprint).
var terrain_matches_host := true
var _leaving := false
## La fenêtre a déjà été fermée une fois sans que le monde s'enregistre.
var _close_asked := false
## Éléments décoratifs mid-poly (jalon 7), null si le style est désactivé.
var surface_props: SurfaceProps
var relief_view: ReliefView
## Arbres entiers et données des shaders de l'allure (null sans relief).
var forest: ForetView
var trails: SentiersView
var far_sea: MerLointaine
var allure_data: AllureDonnees
## Derrière le voile de l'arrivée, une fois par partie (_update_arrival).
var _warm_up: Prechauffe
var _warmed := false
## Le voile ne se met que s'il y a un écran (les tests font comme s'il y en avait un).
var veils := ArrivalVeil.has_screen()
## Vrai quand le pays s'est montré une première fois.
var _settled := false
## Ce que l'on lit pendant que le pays se dessine (hud.tscn).
var _loading_text := ""
## La pierre de passage pour laquelle le voile est là (Player.landing) ; null : aucune.
var _veiled_for: Variant = null
## Rayons des pierres rallumées et animation d'allumage (les deux styles).
var waystone_beams: WaystoneBeams
## L'aurore de la Pierre-Mère embrasée (et « Revoir l'aurore »).
var aurora: Aurora
## Rochers des filons, d'après la liste reçue avec le monde (les deux styles).
var vein_field: VeinField
## Bêtes affichées (jalon 10), d'après les instantanés du serveur.
var animal_field: AnimalField
## Les grandes créatures ; null si ce monde n'en a pas.
var great_field: GreatField
## Règles du monde reçues du serveur (world_info["rules"]) ; Balade avant.
var world_rules := WorldRules.new()
## Le dictionnaire des règles tel que reçu ({} si l'hôte n'en a pas envoyé).
var world_rules_received := {}
## Copie du carnet de route (le serveur le tient) : world_info["journal"],
## puis chaque nouvelle entrée (receive_journal_entry). Affichage seulement.
var journal := Journal.new()
## « Découvert d'abord par… » du monde (world_info, receive_discovery).
var discoveries := Discoveries.new()
## Vrai si un second pseudo est déjà venu dans ce monde.
var had_guests := false
## Point d'arrivée du monde (world_info["arrival"]), pour les distances du
## carnet à l'écran.
var arrival := Vector3.ZERO
## Carnets à jour reçus (receive_journal), pour les tests.
var journals_received := 0
## Pierres de chemin et Pierre-Mère (jalon 9), copie reçue du serveur
## (world_info["waystones"]) : affichage, et pas de prédiction dans une zone
## protégée. Le joueur local en garde la référence.
var waystones := Waystones.from_network(null)
## Les pierres de passage, vues d'ici (world_info["passages"], puis les bases et les blocs).
var passages := PassageBook.new()
var passage_boats: PassageBoats
## Ce qui s'entend (jalon 12) : affichage seul.
var sounds: GameSounds
## Corps du Passeur reçu (jalon 10) : {health, appetite}, vide sans corps
## (Balade) ; affichage seulement.
var body := {}
## Ce que l'appétit a déjà fait dire (Body.Appetite) : un mot par passage sous
## un seuil, pas à chaque cran.
var _appetite_told := Body.Appetite.FINE
## États du corps reçus (receive_body) et évanouissements (receive_fainted),
## pour les tests.
var bodies_received := 0
var faints_received := 0
## Où le serveur voit le joueur local (dernier receive_players_state, envoyé
## dès qu'on est deux), pour les tests : dit si ses rapports de position, non
## fiables, sont arrivés.
var server_position := Vector3.INF
## Repositionnements (receive_teleport) et changements de barre
## (receive_drive_status) reçus, pour les tests (un évanouissement n'envoie
## pas receive_teleport).
var teleports_received := 0
var drive_statuses_received := 0


func _ready() -> void:
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	welcome.hello_received.connect(_on_hello_received)
	welcome.join_refused.connect(_on_join_refused)
	hud.quit_requested.connect(_on_quit_requested)
	hud.leave_requested.connect(quit_to_menu)
	sky.announced.connect(hud.notify)
	sky.dawn.connect(_on_dawn)
	hud.aurora_requested.connect(_on_aurora_requested)
	# Réglage de qualité (--qualite=…) : ombres du soleil, SSAO (les deux styles).
	VisualSettings.apply_rendering($Sun)
	ItemIcons.warm_up() # les mêmes dans les deux styles
	if VisualSettings.midpoly():
		_setup_midpoly()
	waystone_beams = WaystoneBeams.new()
	waystone_beams.name = "WaystoneBeams"
	waystone_beams.sky = sky
	add_child(waystone_beams)
	block_lights.beams = waystone_beams
	aurora = Aurora.new()
	aurora.name = "Aurora"
	aurora.sky = sky
	add_child(aurora)
	vein_field = VeinField.new()
	vein_field.name = "VeinField"
	vein_field.world = world
	vein_field.sky = sky
	vein_field.bases = bases
	add_child(vein_field)
	passage_boats = PassageBoats.new()
	passage_boats.name = "PassageBoats"
	add_child(passage_boats)
	sounds = GameSounds.new(self)
	add_child(sounds)
	hud.veil.lifted.connect(_on_arrived)
	_loading_text = hud.loading.text
	animal_field = AnimalField.new()
	animal_field.name = "AnimalField"
	add_child(animal_field)
	if VeinTrial.number > 0:
		var trial := VeinTrial.new()
		trial.name = "VeinTrial"
		trial.game = self
		add_child(trial)
		local_player_spawned.connect(func(_p: Player) -> void: trial.begin.call_deferred())
	var passages_trial: PassageTrial = null
	if PassageTrial.number > 0:
		passages_trial = PassageTrial.new()
		passages_trial.name = "PassageTrial"
		passages_trial.game = self
		add_child(passages_trial)
		local_player_spawned.connect(func(_p: Player) -> void: passages_trial.begin.call_deferred())
	if DragonTrial.number > 0:
		var dragon_trial := DragonTrial.new()
		dragon_trial.name = "DragonTrial"
		dragon_trial.game = self
		add_child(dragon_trial)
		local_player_spawned.connect(func(_p: Player) -> void: dragon_trial.begin.call_deferred())
	if GiantTrial.number > 0:
		var giant_trial := GiantTrial.new()
		giant_trial.name = "GiantTrial"
		giant_trial.game = self
		add_child(giant_trial)
		local_player_spawned.connect(func(_p: Player) -> void: giant_trial.begin.call_deferred())
	if TurtleTrial.number > 0:
		var turtle_trial := TurtleTrial.new()
		turtle_trial.name = "TurtleTrial"
		turtle_trial.game = self
		add_child(turtle_trial)
		local_player_spawned.connect(func(_p: Player) -> void: turtle_trial.begin.call_deferred())
	if multiplayer.is_server():
		_watch_saves()
		server.claim_local = Session.claim_local
		var err := server.start(Session.world_name, Session.requested_seed, Session.requested_rules,
			Session.without_body, Session.session_overrides, Session.must_exist, Session.force_open, Session.options)
		Session.opening_done()
		if err != OK:
			Session.last_error = server.start_error if not server.start_error.is_empty() \
				else "Impossible de démarrer le monde (erreur %d)." % err
			quit_to_menu()
			return
		if passages_trial != null:
			passages_trial.light_mother()
		# Fermer la fenêtre attend que le monde soit enregistré (_notification).
		get_tree().auto_accept_quit = false
		tree_exiting.connect(func() -> void: get_tree().auto_accept_quit = true)
	# La scène est prête : on se présente au serveur (WelcomeLink).
	welcome.request_hello.rpc_id(WS.SERVER_PEER_ID)
	if not multiplayer.is_server():
		# Un hôte d'avant le nœud Welcome (protocole 29 ou moins) ne répond jamais.
		get_tree().create_timer(WS.JOIN_TIMEOUT).timeout.connect(_on_join_timeout)


## Ce que le serveur dit de la sauvegarde, à celui qui tient le monde : solo ou hôte.
func _watch_saves() -> void:
	var world_name := Session.world_name
	server.mended.connect(func(report: Dictionary) -> void:
		hud.notify(WorldTexts.mended(report, world_name, WorldSave.player_file(Nickname.key_of(Session.get_nickname())))))
	server.backup_failed.connect(func(full: bool) -> void: hud.notify(WorldTexts.COPY_FAILED_FULL if full else WorldTexts.COPY_FAILED))
	server.save_failed.connect(func(_err: Error, taken: bool) -> void:
		if taken: # la partie ne tient plus qu'ici : la pause propose de réessayer
			_ask_leave()
		else:
			hud.notify(WorldTexts.save_failed(false, WorldShelf.is_disk_full(), world_name)))
	server.save_back.connect(func() -> void:
		_close_asked = false
		hud.leave_settled()
		hud.notify(WorldTexts.SAVE_BACK))
	server.world_taken.connect(func(moved: bool) -> void:
		Session.last_error = (WorldTexts.MOVED if moved else WorldTexts.TAKEN_OVER) % WorldTexts.shown(world_name)
		quit_to_menu.call_deferred())


## Réponse du serveur à request_hello : sa version ({protocol, world_uid}). La
## même qu'ici : on demande à entrer ; sinon, retour au menu, qui le dit.
func _on_hello_received(info: Dictionary) -> void:
	var protocol := int(info.get("protocol", 0))
	if protocol != WS.PROTOCOL_VERSION:
		Session.last_error = "Version du jeu différente de celle de l'hôte (hôte : %d, toi : %d). Mettez le jeu à jour." \
			% [protocol, WS.PROTOCOL_VERSION]
		quit_to_menu()
		return
	var proof := PlayerToken.proof(Session.get_player_token(), str(info.get("world_uid", "")))
	welcome.request_join.rpc_id(WS.SERVER_PEER_ID, {
		"protocol": WS.PROTOCOL_VERSION,
		"worldgen_version": WS.WORLDGEN_VERSION,
		"nickname": Session.get_nickname(),
		"proof": proof,
		# Mon Passeur (protocole 16) : l'apparence du profil local, vérifiée
		# par le serveur (Appearance.sanitize), qui la renvoie dans world_info.
		"appearance": Session.get_appearance(),
	})


## Le serveur refuse d'accueillir ce joueur (pseudo pris, version…).
func _on_join_refused(reason: String) -> void:
	Session.last_error = reason
	if multiplayer.is_server():
		Session.bag_elsewhere = server.is_bag_elsewhere(WS.SERVER_PEER_ID, Nickname.key_of(Session.get_nickname()),
			PlayerToken.proof(Session.get_player_token(), server.save.uid))
	quit_to_menu()


func _on_join_timeout() -> void:
	if local_player == null and not _leaving:
		Session.last_error = "L'hôte ne répond pas (version du jeu différente ?)."
		quit_to_menu()


func _notification(what: int) -> void:
	# Fermeture de la fenêtre : on sauvegarde avant de quitter. Le monde ne s'enregistre
	# pas : la pause le dit, et une seconde fermeture quitte.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_flush_hotbar()
		if multiplayer.is_server():
			if server.save_all() == OK or _close_asked:
				get_tree().quit()
			else:
				_close_asked = true
				_ask_leave()


# --- Messages du serveur (receive_*) --------------------------------------------------
# Déclarés dans GameLink (core/game_link.gd), redéfinis ici sans répéter @rpc.

## Envoyé par le serveur à chaque joueur qui arrive (y compris lui-même).
func receive_world_info(info: Dictionary) -> void:
	if local_player != null:
		return
	if not world.is_ready_for_play():
		# Client distant : on construit le monde à partir de la seed et des
		# modifications. (Sur le serveur, GameServer l'a déjà fait.)
		var edits := ChunkEdits.new()
		if not edits.load_network(info.get("edits", {})):
			push_warning("Modifications du monde partiellement illisibles")
		world.setup(str(info["seed"]).to_int(), edits)
	print("[Client] Monde reçu : seed %d" % world.shape.world_seed)
	var received_rules: Variant = info.get("rules")
	world_rules_received = received_rules if received_rules is Dictionary else {}
	world_rules = rules_of(info)
	sky.sync_time(DayCycle.sanitize(info.get("time")))
	inventory.load_dict(info.get("inventory", {}))
	journal.load_save(info.get("journal"))
	discoveries.load_save(info.get("discoveries"))
	had_guests = info.get("had_guests") == true
	waystones = Waystones.from_network(info.get("waystones"))
	var received_arrival: Variant = info.get("arrival")
	arrival = received_arrival if received_arrival is Vector3 and (received_arrival as Vector3).is_finite() \
		else world.shape.find_spawn_point()
	# Son apparence telle que le serveur l'a vérifiée (les autres voient la
	# même) ; vérifiée ici aussi : rien de reçu n'est affiché sans contrôle.
	_spawn_local_player(info["spawn"], Appearance.sanitize(info.get("appearance"), Session.get_nickname()))
	# Avant les autres joueurs et le retour à bord : la tortue-île peut porter chacun d'eux.
	if info.get("great") is Dictionary:
		great_field = GreatField.new()
		great_field.name = "GreatField"
		great_field.world = world
		great_field.player = local_player
		great_field.others = remote_players
		great_field.rafts = rafts
		great_field.sky = sky
		add_child(great_field)
		great_field.setup(info["great"])
		local_player.great_field = great_field
	passages.setup(world, bases, info.get("passages"), local_player, waystones, journal, world_rules)
	passage_boats.setup(world, local_player, passages)
	local_player.interaction.setup_hotbar(info.get("hotbar", Hotbar.DEFAULT), inventory)
	local_player.set_worn(info.get("equipment"))
	var look: Array = info.get("look", [])
	if look.size() == 2:
		local_player.rotation.y = float(look[0])
	for entry: Variant in info.get("players", []):
		if entry is Dictionary:
			_add_remote_player(entry)
	for entry: Dictionary in info.get("vehicles", []):
		receive_vehicle_placed(entry["state"], entry["info"])
	for entry: Dictionary in info.get("bases", []):
		receive_base(entry)
	receive_home(int(info.get("home_base", 0)), int(info.get("home_raft", 0)), info.get("home_bed", Vector3i.ZERO))
	# Parti à bord, il y revient.
	var aboard: Variant = info.get("aboard")
	if aboard is Array and aboard.size() == 2 and aboard[0] is int and aboard[1] is Vector3 and carrier(aboard[0]) != null:
		local_player.teleport(info["spawn"], carrier(aboard[0]), aboard[1])
	# Une fois par session : les règles de ce monde.
	hud.notify("Règles du monde : %s — %s." % [world_rules.display_name(), world_rules.summary()])
	_setup_body(info.get("body"))
	if forest != null:
		_follow_day()
		forest.repousses.souches(info.get("stumps"))
	animal_field.setup(info.get("animals"), world)
	if info.get("great_new") == true:
		hud.queue_text_card(GREAT_NOTICE_TITLE, GREAT_NOTICE_TEXT + (GREAT_NOTICE_HOST if Session.is_server() else ""))
	if animal_field.enabled:
		AnimalIcons.warm_up()
	# Contrées déjà dans son carnet (vétéran, profil changé) : leurs souvenirs.
	_check_souvenirs()
	if not multiplayer.is_server():
		_check_terrain(info)


## Règles à suivre à l'écran, d'après le monde reçu. Bêtes : le serveur peut
## n'en réveiller aucune alors que la règle les permet (bases.json illisible,
## registre vide) ; les pistes et le carnet font alors comme dans un monde sans
## bêtes, le temps de cette partie, et n'attendent rien d'impossible.
static func rules_of(info: Dictionary) -> WorldRules:
	var rules := WorldRules.from_network(info.get("rules"))
	if not AnimalField.has_beasts(info.get("animals")):
		rules.session_overrides[WS.RULE_ANIMALS] = false
	return rules


## Corps du Passeur reçu avec le monde (protocole 21) : {health, appetite,
## new}, ou null sans corps (Balade : aucune jauge, rien). « new » : première
## entrée dans un monde Voyage, la carte d'annonce (une fois).
func _setup_body(state: Variant) -> void:
	if not state is Dictionary or not world_rules.body_enabled():
		body = {}
		hud.body_gauges.setup(null)
		return
	body = {"health": (state as Dictionary).get("health"), "appetite": (state as Dictionary).get("appetite")}
	hud.body_gauges.appetite_shown = world_rules.appetite_enabled()
	hud.body_gauges.setup(body)
	_follow_appetite()
	if (state as Dictionary).get("new") == true:
		hud.queue_text_card(VOYAGE_NOTICE_TITLE,
			VOYAGE_NOTICE_TEXT if world_rules.appetite_enabled() else VOYAGE_NOTICE_TEXT_NO_APPETITE)


## L'appétit reçu (relu par les jauges) : le joueur sait s'il peut courir, et
## un mot le dit au passage sous un seuil (bas, puis vide).
func _follow_appetite() -> void:
	if not world_rules.appetite_enabled():
		return
	local_player.appetite = hud.body_gauges.appetite
	var level := Body.appetite_level(local_player.appetite)
	if level > _appetite_told:
		hud.notify(KeyLabels.fill(appetite_notice(level)))
	_appetite_told = level


## Ce que dit un appétit arrivé à `level` ("" : rien). `no_sprint` : voir
## Body.too_hungry_to_run.
static func appetite_notice(level: Body.Appetite, no_sprint := WS.BODY_HUNGRY_NO_SPRINT) -> String:
	match level:
		Body.Appetite.LOW:
			return APPETITE_LOW_NOTICE
		Body.Appetite.EMPTY:
			return APPETITE_EMPTY_NOTICE if no_sprint else APPETITE_EMPTY_NOTICE_SPRINT
	return ""


## Compare le relief calculé ici à celui de l'hôte. Une autre version du
## générateur est normalement refusée à l'entrée (check_join) : on garde le
## cas par prudence, avec son propre message.
func _check_terrain(info: Dictionary) -> void:
	var notice := terrain_notice(info, world.shape.fingerprint())
	terrain_matches_host = notice.is_empty()
	if not terrain_matches_host:
		push_warning("Le relief généré ici diffère de celui de l'hôte.")
		hud.notify(notice)


## Message à afficher si le relief de l'hôte (world_info) diffère de celui
## calculé ici (empreinte `own_fingerprint`), "" s'il est identique.
static func terrain_notice(info: Dictionary, own_fingerprint: String) -> String:
	var v := int(info.get("worldgen_version", WS.WORLDGEN_VERSION))
	if v != WS.WORLDGEN_VERSION:
		return "Attention : l'hôte utilise une autre version du monde (hôte : %d, toi : %d). Mettez le jeu à jour." \
			% [v, WS.WORLDGEN_VERSION]
	if str(info.get("fingerprint", "")) != own_fingerprint:
		return "Attention : ton terrain diffère un peu de celui de l'hôte (machines différentes ?). Des blocs peuvent ne pas correspondre."
	return ""


## Un joueur entre dans la partie : `entry` a la forme d'une entrée de
## world_info["players"] ({id, nickname, state, appearance, emote} :
## ServerPlayer.network_entry).
func receive_player_joined(entry: Dictionary) -> void:
	var rp := _add_remote_player(entry)
	if rp != null:
		hud.notify("%s a rejoint la partie." % rp.nickname)


func receive_player_left(peer_id: int) -> void:
	var rp: RemotePlayer = remote_players.get(peer_id)
	if rp == null:
		return
	hud.notify("%s a quitté la partie." % rp.nickname)
	remote_players.erase(peer_id)
	rp.queue_free()


## Geste d'un autre joueur (WS.GESTURES), envoyé par le serveur seulement
## après une action qu'il a acceptée (casser, poser, approcher la main d'une
## bête ou la frapper, manger). Purement visuel : perdu, il ne manque qu'un
## mouvement de bras.
func receive_player_gesture(peer_id: int, gesture: int) -> void:
	var rp: RemotePlayer = remote_players.get(peer_id)
	if rp != null:
		rp.play_gesture(gesture)
		sounds.gesture_of(rp, gesture)


## Ce qu'un joueur porte sur lui, soi compris.
func receive_player_equipment(peer_id: int, worn: Dictionary) -> void:
	if peer_id == multiplayer.get_unique_id():
		if local_player != null:
			local_player.set_worn(worn)
	elif remote_players.has(peer_id):
		(remote_players[peer_id] as RemotePlayer).set_worn(worn)
	block_lights.rafts_changed() # une lanterne de plus, ou de moins


## Les Passeurs de la partie, le sien d'abord (BlockLights : ceux qui portent une lanterne).
func _passeurs() -> Array[Passeur]:
	var out: Array[Passeur] = [local_player.avatar]
	for id: int in remote_players:
		out.append((remote_players[id] as RemotePlayer).avatar)
	return out


## Émote d'un autre joueur (clé texte, WS.EMOTES), relayée par le serveur
## après vérification. Une clé inconnue est ignorée ; une clé vide : il se
## lève (RemotePlayer.play_emote).
func receive_player_emote(peer_id: int, key: String) -> void:
	var rp: RemotePlayer = remote_players.get(peer_id)
	if rp != null:
		rp.play_emote(key)
		sounds.emote(rp, key)


## Position, regard et bloc tenu de tous les joueurs (les siens ne changent
## rien : le joueur local fait foi chez lui).
func receive_players_state(states: Array) -> void:
	var me := multiplayer.get_unique_id()
	for state: Array in states:
		if state.size() < 4:
			continue
		if int(state[0]) == me:
			server_position = state[1]
			continue
		var rp: RemotePlayer = remote_players.get(int(state[0]))
		if rp != null:
			rp.set_state(state)


# --- Radeaux ------------------------------------------------------------------------

## Un radeau apparaît, a été déplacé (appelé par son propriétaire), ou revient en
## entier parce qu'on en avait manqué un changement. `info` : ce qu'il est
## (GameServer._vehicle_info).
func receive_vehicle_placed(state: Array, info: Dictionary) -> void:
	if state.size() < 5 or info.get("kind") != VehicleSave.KIND_RAFT:
		return
	var id := int(state[0])
	var raft: Raft = rafts.get(id)
	if raft == null:
		raft = Raft.new()
		raft.world = world
		raft.setup(id, str(info.get("owner_name", "")))
		vehicles.add_child(raft)
		rafts[id] = raft
	var structure: Variant = info.get("structure")
	var revision := int(info.get("revision", 0))
	var changed := structure is PackedByteArray and revision != raft.revision
	# Appelé, il saute à sa place ; rendu en entier pendant qu'il navigue, il continue.
	raft.set_state(state, not changed)
	if changed:
		raft.set_structure(BlockStructure.from_bytes(structure), revision)
	_rafts_asked.erase(id)
	block_lights.rafts_changed()


## Un bloc d'un radeau a changé. S'il manque une révision, on le redemande entier
## (une fois : les suivantes attendent la réponse).
func receive_raft_block(raft_id: int, cell: Vector3i, block_id: int, revision: int) -> void:
	var raft: Raft = rafts.get(raft_id)
	if raft == null or revision <= raft.revision:
		return
	if revision != raft.revision + 1:
		if not _rafts_asked.has(raft_id):
			_rafts_asked[raft_id] = true
			server.request_vehicle_structure.rpc_id(WS.SERVER_PEER_ID, raft_id)
		return
	sounds.raft_block(raft, cell, raft.structure.get_block(cell), block_id)
	raft.structure.set_block(cell, block_id)
	raft.set_structure(raft.structure, revision)
	block_lights.rafts_changed()


func receive_rafts_state(states: Array) -> void:
	for state: Array in states:
		var raft: Raft = rafts.get(int(state[0])) if state.size() >= 5 else null
		if raft != null:
			raft.set_state(state)


## Le serveur confirme que ce joueur tient (raft_id) ou lâche (0) la barre.
func receive_drive_status(raft_id: int) -> void:
	drive_statuses_received += 1
	if local_player != null:
		local_player.driving_raft = rafts.get(raft_id)


# --- Bêtes (jalon 10) ----------------------------------------------------------------

## Les bêtes autour de ce joueur, et ce qu'elles pensent de lui : l'instantané
## construit pour lui seul (AnimalSnapshot), WS.ANIMAL_SYNC_RATE fois par
## seconde. Sur son propre canal : un paquet ordonné arrivé en retard y est
## jeté sans jamais faire jeter l'état des joueurs ni celui des radeaux.
func receive_animals_state(data: PackedByteArray) -> void:
	animal_field.receive(data)


## Une grande créature, ou l'heure de leur horloge.
func receive_great(state: Dictionary) -> void:
	if great_field != null:
		great_field.receive(state)


# --- Bases --------------------------------------------------------------------------

## Une base apparaît ou change (nom, invités).
func receive_base(data: Dictionary) -> void:
	var id := int(data.get("id", 0))
	var totem: Variant = data.get("totem")
	if id <= 0 or not totem is Vector3i:
		return
	var guests: Array = []
	for g in data.get("guests", []):
		guests.append(str(g))
	bases[id] = {"id": id, "owner_name": str(data.get("owner_name", "")),
		"name": str(data.get("name", "")), "totem": totem, "guests": guests}
	if hud != null:
		hud.bases_changed()
	var label: Label3D = _base_labels.get(id)
	if label == null:
		label = Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.fixed_size = true
		label.pixel_size = WS.REMOTE_LABEL_PIXEL_SIZE
		label.font_size = WS.REMOTE_LABEL_FONT_SIZE
		label.outline_size = WS.REMOTE_LABEL_FONT_SIZE / 4
		UiStyle.world_sign(label)
		label.no_depth_test = false
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM # de loin, il grandit vers le ciel
		bases_root.add_child(label)
		_base_labels[id] = label
	label.text = base_sign(bases[id]["name"], bases[id]["owner_name"])
	label.position = Vector3(totem) + Vector3(0.5, WS.BASE_LABEL_HEIGHT, 0.5)
	vein_field.refresh() # un rocher ne se montre pas dans une base
	passages.touch()


## Ce qu'annonce de loin une base : son nom, et à qui elle est quand il ne le dit
## pas déjà (« Base de Lou »).
static func base_sign(base_name: String, owner_name: String) -> String:
	return base_name if owner_name.is_empty() or base_name.containsn(owner_name) else "%s\nchez %s" % [base_name, owner_name]


## Opacité de l'étiquette d'une base vue de `distance` blocs.
static func base_sign_opacity(distance: float) -> float:
	return smoothstep(WS.BASE_LABEL_FADE.x, WS.BASE_LABEL_FADE.y, distance) \
		* (1.0 - smoothstep(WS.BASE_LABEL_FAR.x, WS.BASE_LABEL_FAR.y, distance))


func _update_base_signs() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for id: int in _base_labels:
		var label: Label3D = _base_labels[id]
		var opacity := base_sign_opacity(cam.global_position.distance_to(label.global_position))
		label.transparency = 1.0 - opacity
		label.visible = opacity > 0.0


func receive_base_removed(base_id: int) -> void:
	bases.erase(base_id)
	if hud != null:
		hud.bases_changed()
	vein_field.refresh()
	var label: Label3D = _base_labels.get(base_id)
	if label != null:
		label.queue_free()
		_base_labels.erase(base_id)
	if home_base == base_id:
		home_base = 0
	passages.forget_base(base_id)


## Le serveur l'a vu pour la première fois dans cette base, la sienne ou non.
func receive_base_visited(base_id: int) -> void:
	passages.note_visit(base_id)


func receive_home(base_id: int, raft_id: int, bed: Vector3i) -> void:
	home_base = base_id
	home_raft = raft_id
	home_bed = bed


## Ce qui porte ses passagers sous le numéro `id` (ServerPlayer.raft_id) : un radeau, ou la
## tortue-île ; null : rien d'affiché.
func carrier(id: int) -> MobileStructure:
	if id == WS.ABOARD_TURTLE:
		return great_field.turtle if great_field != null else null
	return rafts.get(id)


## Le serveur replace le joueur (retour chez lui).
func receive_teleport(pos: Vector3, raft_id: int, local: Vector3) -> void:
	teleports_received += 1
	if local_player != null:
		local_player.teleport(pos, carrier(raft_id), local)
		if local_player.landing != null:
			hud.leave_by_stone()


# --- Carnet de route (jalon 8) -------------------------------------------------------

## Nouvelle entrée de son carnet, notée par le serveur (au seul joueur) :
## copiée, puis annoncée (« Carnet : Tronc ✎ ») ; la piste et le carnet
## affiché se mettent à jour.
## Un fragment gravé (jalon 9) se lit sur une carte de texte, tout de suite
## ou après celle qui est affichée (jamais coupée) ; à un rallumage, une fois la
## pierre allumée (Hud.let_it_light).
func receive_journal_entry(category: String, key: String, entry: Dictionary) -> void:
	if journal.note(category, key, entry) and local_player != null:
		hud.journal_noted(category, key)
		sounds.ui.say("pencil")
		hud.journal_updated()
		if category == Journal.CONTREES:
			_check_souvenirs()
		elif category == Journal.PIERRES:
			passages.touch() # une pierre de plus où voyager
		elif category == Journal.FRAGMENTS:
			hud.queue_text_card(CarnetContent.name_of(category, key), CarnetContent.text_of(category, key))
		elif category == Journal.ETAPES and key == Journal.MOTHER_LIT and entry.get(Journal.ENTRY_ABSENT) == true:
			# Absent ce soir-là : il l'apprend à son retour, une fois (le
			# serveur ne la note qu'une fois ; jamais tirée de world_info).
			var lit_day: Variant = entry.get(Journal.ENTRY_LIT_DAY)
			hud.queue_text_card(CarnetContent.name_of(Journal.PIERRES, WS.MOTHER_KEY),
				MOTHER_ABSENT_TEXT % (int(lit_day) if lit_day is int or lit_day is float else Journal.entry_day(entry)))


## Souvenirs par contrée (jalon 9) : chaque contrée terrestre de son carnet
## donne le sien, gardé dans son profil local (Session, d'un monde à l'autre)
## avec le jour où la contrée a été notée, et annoncé d'un seul message
## (« Souvenir : gland de bois (Mon Passeur). », plusieurs dans l'ordre où
## les contrées ont été notées : Souvenirs.ordered ; sauté comme les
## annonces du carnet : Hud.carnet_notices_shown) ; rien de nouveau, ou
## profil illisible : rien. Le client seul : aucune règle de jeu n'en
## dépend, le serveur ne vérifie que l'apparence (sanitize).
func _check_souvenirs() -> void:
	var gained := Souvenirs.missing(journal, Session.get_souvenirs())
	if gained.is_empty() or Session.add_souvenirs(gained) != OK:
		return
	if hud.carnet_notices_shown:
		hud.notify(Souvenirs.notice(Souvenirs.ordered(gained)))


## Un fait nouveau sur une entrée de son carnet (jalon 10, une bête approchée,
## caressée…), noté par le serveur : la page ouverte le montre, sans annonce.
func receive_journal_fact(cat: String, key: String, fact: String, day: int) -> void:
	if journal.note_fact(cat, key, fact, day) and local_player != null:
		hud.journal_updated()


## Première découverte d'une entrée dans ce monde (à tous les joueurs).
func receive_discovery(category: String, key: String, by: String, day: int) -> void:
	if discoveries.claim(category, key, by, day) and local_player != null:
		hud.journal_updated()


## Le carnet à jour, en réponse à request_journal (carnet ouvert, touche J) :
## la copie est remplacée (le serveur fait foi), le carnet affiché suit.
func receive_journal(data: Dictionary) -> void:
	journals_received += 1
	journal.load_save(data)
	passages.touch()
	if local_player != null:
		hud.journal_updated()


## Un second pseudo vient d'entrer dans le monde (à ceux qui étaient déjà
## là ; les suivants le reçoivent avec world_info).
func receive_had_guests() -> void:
	had_guests = true


# --- Pierres de chemin (jalon 9) ----------------------------------------------------

## Une pierre de chemin a changé (protocole 18) : trouvée pour la première
## fois dans le monde ("found"), zone floue révélée ("revealed"), rallumée
## ("lit"), un rocher de son filon noté ("vein"), son cercle qui se précise
## ("help") ou change de place ("moved"). Elle remplace sa copie, sur place (le joueur et le HUD gardent
## la référence). Rallumée : son allumage commence (WaystoneBeams : spirale
## et lumière, puis la lueur ; client seul). Rallumée par soi : le Passeur et
## ses bras posent (le geste d'une offrande acceptée, jamais d'un refus). Le
## bloc allumé arrive à part (receive_block_change), comme pour toute action.
func receive_waystone(entry: Dictionary, event: String) -> void:
	var key := waystones.apply_network_entry(entry)
	if key.is_empty():
		return
	var stone: Waystones.Stone = waystones.stones[key]
	if event == "lit":
		# Allumage (client seul) : spirale et lumière, puis la lueur ; ses rochers s'éveillent.
		waystone_beams.ignite(stone.top())
		sounds.stone_wakes(key, stone.top())
		vein_field.wake(key)
		if local_player != null:
			hud.let_it_light(stone.pos)
	# Une énigme résolue ne pose rien : pas de geste d'offrande.
	if event == "lit" and local_player != null and not StoneRiddles.is_known(stone.riddle) \
			and Nickname.key_of(stone.lit_by) == Nickname.key_of(local_player.nickname):
		local_player.play_offer_gesture()
	if event == "revealed" and local_player != null:
		var hint := Waystones.hint_of(stone)
		if hint != Waystones.Hint.NONE:
			hud.notify_after_card(KeyLabels.fill(NEW_VEIN_NOTICE if hint == Waystones.Hint.VEIN else NEW_STONE_NOTICE))
	if local_player != null:
		hud.journal_updated() # onglet Pierres ouvert : la pierre change d'état
	passages.touch()
	waystone_received.emit(key, event)


## La Pierre-Mère a changé (protocole 19) : "lit", elle s'embrase (une fois
## par monde). Sa copie est remplacée sur place ; son cœur s'allume (spirale
## et lumière, puis la lueur dorée) ; chez chaque présent, une carte de texte
## (après celle qui est affichée : le fragment de la cinquième pierre). Le
## bloc embrasé arrive à part (receive_block_change). L'aurore suit l'heure
## de l'embrasement (Aurora, client seul).
func receive_mother(state: Dictionary, event: String) -> void:
	var was_lit := waystones.mother != null and waystones.mother.lit
	if not waystones.apply_network_mother(state):
		return
	if event == "lit" and not was_lit and waystones.mother.lit:
		if waystones.mother.placed:
			waystone_beams.ignite(waystones.mother.heart())
			sounds.stone_wakes(StoneChant.MOTHER, waystones.mother.heart())
			if local_player != null:
				hud.let_it_light(waystones.mother.pos)
		if local_player != null:
			hud.queue_text_card(MOTHER_LIT_TITLE, MOTHER_LIT_TEXT)
	if local_player != null:
		hud.journal_updated()
	passages.touch()
	mother_received.emit(event)


## Forces et appétit du Passeur, envoyés par le serveur à lui seul quand un
## cran change (Voyage, protocoles 21 et 26) : {health, appetite, cause}. Une
## chute fait pulser la jauge, passer un voile léger et le dit ; une bouchée
## acceptée (« eat ») fait mâcher le Passeur.
func receive_body(state: Dictionary) -> void:
	bodies_received += 1
	if body.is_empty() or local_player == null:
		return
	var fell: bool = state.get("cause") == Body.CAUSE_FALL
	var hurt: bool = fell or state.get("cause") == Body.CAUSE_BREATH
	body = {"health": state.get("health"), "appetite": state.get("appetite")}
	hud.body_gauges.set_state(state, hurt)
	if fell:
		sounds.hurt()
		hud.notify(HURT_NOTICE)
	if state.get("cause") == Body.CAUSE_EAT:
		local_player.play_eat_gesture()
		sounds.own_gesture(WS.GESTURE_EAT)
	_follow_appetite()


## Évanoui (Voyage, protocole 21), à la place de receive_teleport : tout ce
## qui couvre l'écran se ferme (mode photo d'abord), l'écran s'éteint dans la
## même image que le saut vers `home`, et le texte dit où l'on se réveille
## (`base_name`, vide : le point d'arrivée). Tant que le texte est affiché
## (WS.BODY_FAINT_SCREEN_SECONDS), les commandes sont ignorées
## (Player.pause_controls). La carte garde un repère là où il a perdu
## connaissance (`where`), en mémoire seulement.
func receive_fainted(home: Vector3, base_name: String, where: Vector3, raft_id: int, local: Vector3) -> void:
	faints_received += 1
	if local_player == null or not home.is_finite():
		return
	hud.close_everything()
	var raft: Raft = rafts.get(raft_id)
	local_player.forget_travel()
	local_player.teleport(home, raft, local)
	local_player.pause_controls(WS.BODY_FAINT_SCREEN_SECONDS)
	var text := FAINT_TEXT_BASE % base_name if not base_name.is_empty() else FAINT_TEXT_ARRIVAL
	if raft != null:
		text = FAINT_TEXT_ABOARD if local_player.owns(raft) else FAINT_TEXT_ABOARD_OF % raft.owner_name
	hud.show_faint(FAINT_TITLE, text)
	hud.map_view.faint_mark = where if where.is_finite() else null


## Message du serveur à afficher (refus d'une action, etc.).
func receive_message(text: String) -> void:
	if StoneRiddles.is_told(text):
		hud.show_text_card(StoneRiddles.CARD_TITLE, text) # il vient de la demander (E)
		return
	hud.notify_message(KeyLabels.fill(text) if text == TurtleRules.GOING else text)


## Le seul chemin d'arrivée d'un autre joueur (liste de world_info, ou
## receive_player_joined) : `entry` = {id, nickname, state, appearance,
## emote}. Son apparence est rendue valide (allure de son pseudo pour ce qui
## est inconnu) ; une émote en boucle en cours (assis…) est montrée tout de
## suite. Revient son RemotePlayer, ou null (soi-même, déjà là, mal formée).
func _add_remote_player(entry: Dictionary) -> RemotePlayer:
	var peer_id := int(entry.get("id", 0)) if entry.get("id") is int else 0
	var state: Variant = entry.get("state")
	if peer_id == 0 or peer_id == multiplayer.get_unique_id() or remote_players.has(peer_id) \
			or not state is Array:
		return null
	var nickname := str(entry.get("nickname", ""))
	var rp := RemotePlayer.new()
	rp.setup(peer_id, nickname, world, rafts, entry.get("appearance"))
	rp.great_field = great_field
	rp.jumped.connect(passage_boats.seen_jump)
	players.add_child(rp)
	rp.set_state(state)
	rp.set_worn(entry.get("equipment"))
	var emote: Variant = entry.get("emote")
	if emote is String and Emotes.is_loop(emote):
		rp.play_emote(emote, true)
	if local_player != null:
		rp.set_label_shown(local_player.camera_rig.names_shown)
	remote_players[peer_id] = rp
	return rp


## Mode photo, N : pseudos des autres joueurs affichés ou masqués.
func _on_names_shown_changed(shown: bool) -> void:
	for id: int in remote_players:
		(remote_players[id] as RemotePlayer).set_label_shown(shown)


## Un bloc a changé (action validée d'un joueur, ou correction d'une prédiction).
func receive_block_change(pos: Vector3i, block_id: int) -> void:
	if world.is_ready_for_play() and Blocks.is_valid(block_id):
		world.apply_block_change(pos, block_id)
		if forest != null:
			forest.repousses.bloc_change(pos, true)


## Quelqu'un vient de frapper un arbre : l'encoche est de ce côté-là, et le coup se voit là
## où il se tient.
func receive_tree_struck(tree: Array) -> void:
	if not world.is_ready_for_play() or forest == null or tree.size() < 4:
		return
	var cell := Vector2i(int(tree[0]), int(tree[1]))
	var who: Node3D = remote_players.get(int(tree[3]), local_player if int(tree[3]) == multiplayer.get_unique_id() else null)
	var t := WorldFeatures.tree_cell(world.shape, cell.x, cell.y)
	forest.frapper(cell, posmod(int(tree[2]), Felling.WAYS), Felling.side(t, who.global_position) if t.w != 0 and is_instance_valid(who) else -1)


## Un arbre tombe : sa couronne quitte la grille (chez l'hôte, c'est déjà fait), et
## l'image le montre basculer.
func receive_tree_fell(tree: Array) -> void:
	if not world.is_ready_for_play() or tree.size() < 6:
		return
	var before := Felling.from_network(world.shape, tree)
	if before == null:
		return
	if not Session.is_server():
		for cell in before.leaves:
			world.apply_block_change(cell, Blocks.AIR)
	var falls := not before.leaves.is_empty() or before.log_count() > 1 # sinon, rien ne tombe : pris bloc par bloc
	if forest != null:
		if falls:
			forest.tomber(before, int(tree[2]))
		forest.repousses.souche(Entames.cellule_de(before.tree), before.day)
	if falls:
		sounds.tree_falls(before, int(tree[2]))
	if local_player != null:
		local_player.interaction.tree_fell(before.tree)


## Un arbre a repoussé : ses blocs rentrent dans la grille (chez l'hôte, c'est déjà fait), et
## l'image le montre grandir.
func receive_tree_back(tree: Array) -> void:
	if not world.is_ready_for_play() or tree.size() < 2:
		return
	var cell := Vector2i(int(tree[0]), int(tree[1]))
	var t := WorldFeatures.tree_cell(world.shape, cell.x, cell.y)
	if t.w == 0:
		return
	if not Session.is_server():
		var back := Regrowth.missing(Felling.read(world.shape, world.edits, t))
		for p: Vector3i in back:
			world.apply_block_change(p, back[p])
	if forest != null:
		forest.repousses.revenir(cell)


func receive_inventory(data: Dictionary) -> void:
	inventory.load_dict(data)
	sounds.inventory_received()


## Heure du monde, envoyée régulièrement par le serveur (voir SkyController).
## Avant world_info, rien à régler : elle arrive aussi avec le monde.
func receive_time(t: float) -> void:
	if local_player != null:
		sky.sync_time(t)


## Tout le monde a dormi : la nuit file, puis le jour se lève.
func receive_night_passed(morning: float) -> void:
	if local_player != null:
		sky.pass_night(morning)


func _process(delta: float) -> void:
	_follow_day()
	_ride_swell(delta)
	_blow_sails(delta)
	_update_arrival(delta)
	_update_edge_fog()
	_update_faint_mark()
	_update_base_signs()


## Un jour de plus (Regrowth.day_at ; la nuit qui file en passe un d'un coup) : ce qui repousse n'en
## est plus au même point. Ce qui revient attend, pour grandir, que l'on ait les yeux ouverts.
func _follow_day() -> void:
	if forest != null and local_player != null:
		forest.repousses.nouveau_jour(Regrowth.day_at(sky.time))
		forest.repousses.rien_a_voir = sky.is_night_passing() or local_player.is_resting() or local_player.veiled


## Vent du moment, le même que chez le serveur (Wind.at) : vers où il souffle (x, z).
func wind() -> Vector2:
	return Wind.at(world.shape.world_seed, sky.time)


## Houle (Swell) : son horloge, ses vagues du moment, et sa force (0 : mer plate, comme
## sans écran, où rien ne se voit).
var swell_time := -1.0
var swell_sea := PackedVector4Array()
var swell_strength := 0.0 if DisplayServer.get_name() == "headless" else 1.0
var swell_frozen := false # l'horloge est à qui prend les images
## Ce que le joueur a choisi (Swell.given), rejoint en douceur, derrière la pause aussi.
var _swell_now := Vector2.ONE

## Les radeaux qu'on voit suivent la houle, et l'eau montre les mêmes vagues.
func _ride_swell(delta: float) -> void:
	if swell_strength <= 0.0 or world == null or world.shape == null:
		return
	var chosen := Swell.given(hud.swell_choice)
	if swell_time < 0.0:
		swell_time = fposmod(sky.time * WS.DAY_LENGTH, WS.SWELL_CYCLE)
		_swell_now = chosen
	elif not swell_frozen:
		swell_time = Swell.clock(swell_time, sky.time, delta)
	_swell_now = _swell_now.move_toward(chosen, delta / WS.SWELL_CHANGE_SECONDS)
	swell_sea = Swell.waves(swell_time, wind(), swell_strength * _swell_now.x)
	var bobs := swell_sea if _swell_now.y == 1.0 else Swell.waves(swell_time, wind(), swell_strength * _swell_now.x * _swell_now.y)
	for id: int in remote_players:
		(remote_players[id] as RemotePlayer).sea = bobs
	for id: int in rafts:
		var raft: Raft = rafts[id]
		if local_player == null or raft.global_position.distance_to(local_player.global_position) < WS.VIEW_DISTANCE:
			raft.ride(swell_sea, world.shape, _swell_now.y, swell_time, delta)


## Les voiles que l'on peut voir prennent le vent ; plus loin, elles gardent leur dernier pli.
func _blow_sails(delta: float) -> void:
	var now := Vector2.ZERO
	for id: int in rafts:
		var raft: Raft = rafts[id]
		if raft.has_sails() and (local_player == null or raft.global_position.distance_to(local_player.global_position) < WS.VIEW_DISTANCE):
			now = wind() if now == Vector2.ZERO else now
			raft.blow(now, delta)


## Le voile de l'arrivée reste tant que le pays n'est pas bâti autour du joueur ;
## il revient si le serveur le replace là où presque rien n'est encore montré, et
## toujours après une pierre de passage, même vers la base d'à côté : l'image ne saute
## jamais. La première fois, il attend tout, les terres lointaines et la carte graphique
## comprises ; ensuite, ce qui est près suffit, et il dit où l'on va. Derrière lui, tout
## se prépare au plus vite.
func _update_arrival(delta: float) -> void:
	var veil := hud.veil
	if local_player == null or not is_instance_valid(local_player):
		return
	var landing: Variant = local_player.landing
	var bare: bool = local_player.waiting_for_terrain and relief_view != null and relief_view.shown_part() < WS.ARRIVAL_SEEN_ENOUGH
	var raising: bool = veils and (not veil.up and bare or landing != null and landing != _veiled_for)
	if _settled and (raising or local_player.waiting_for_terrain):
		hud.loading.text = _going_text()
	if raising:
		_veiled_for = landing
		veil.raise(world.region_at(local_player.global_position) if _settled else RegionSketch.ARRIVAL)
	if veil.up:
		var landed := not local_player.waiting_for_terrain
		if relief_view == null:
			veil.follow(delta, landed, 1.0, true)
		else:
			if landed and _warm_up == null and not _warmed:
				_warmed = true
				_warm_up = Prechauffe.poser(relief_view, forest, local_player)
				add_child(_warm_up)
			veil.follow(delta, landed, (relief_view.shown_part() + forest.avancement()) / 2.0,
				_settled or VisualSettings.allure().prete() and (_warm_up == null or _warm_up.pret()))
	elif not local_player.waiting_for_terrain and (not _settled or landing != null or hud.loading.text != _loading_text):
		_on_arrived()
	if not veil.up and _warm_up != null:
		_warm_up.queue_free()
		_warm_up = null
	if local_player.veiled != veil.up:
		local_player.veiled = veil.up
		if relief_view != null:
			relief_view.hurry = veil.up
			forest.presse = veil.up
			VisualSettings.allure().presser(veil.up)


## Le pays est là (le voile se lève, ou il n'y en a pas) : on ne lit plus où l'on allait, et
## la barque de la pierre par où l'on est venu accoste.
func _on_arrived() -> void:
	_settled = true
	_veiled_for = null
	hud.loading.text = _loading_text
	if local_player.landing is Vector3i:
		passage_boats.arrived_at(local_player.landing)
	local_player.landing = null


## Où va celui que le serveur vient de replacer : la pierre de chemin, ou la base où il sera.
func _going_text() -> String:
	if local_player.landing is Vector3i:
		var key := waystones.stone_at_column(local_player.landing)
		if key != "" or waystones.is_mother_block(local_player.landing):
			return GOING_TEXT % (Waystones.stone_name(waystones.stones[key]) if key != "" else CarnetContent.name_of(Journal.PIERRES, WS.MOTHER_KEY))
	var at := local_player.global_position
	var base := local_player.base_at(floori(at.x), floori(at.z))
	return GOING_TEXT % base["name"] if not base.is_empty() else _loading_text


## Le repère « Là où tu as perdu connaissance » s'efface quand on y revient.
func _update_faint_mark() -> void:
	if local_player == null or not is_instance_valid(local_player) or not hud.map_view.faint_mark is Vector3:
		return
	var mark: Vector3 = hud.map_view.faint_mark
	var p := local_player.global_position
	if Vector2(p.x - mark.x, p.z - mark.z).length() <= WS.FAINT_MARK_CLEAR_DISTANCE:
		hud.map_view.faint_mark = null


## La brume s'épaissit près des bords du monde (bord naturel, cadrage §3).
func _update_edge_fog() -> void:
	if local_player == null or not is_instance_valid(local_player):
		return
	var env: Environment = $WorldEnvironment.environment
	var p := local_player.global_position
	var edge := WorldShape.edge_factor(floori(p.x), floori(p.z))
	env.fog_density = lerpf(WS.EDGE_FOG_DENSITY, VisualSettings.allure().densite_brume() if relief_view != null
		else WS.FOG_DENSITY, edge)


## Style mid-poly (jalon 7) : lumière, éléments décoratifs. Purement visuel.
func _setup_midpoly() -> void:
	MidPolyStyle.apply_environment($WorldEnvironment.environment, $Sun)
	if VisualSettings.relief():
		relief_view = ReliefView.new()
		relief_view.name = "ReliefView"
		relief_view.world = world
		world.relief = relief_view
		add_child(relief_view)
		_setup_allure()
	# Icônes de la barre, du sac et des recettes : calculées pendant le
	# chargement, pas à la première ouverture (sinon un à-coup visible).
	BlockIcons.warm_up()
	if VisualSettings.props_enabled():
		surface_props = SurfaceProps.new()
		surface_props.name = "SurfaceProps"
		surface_props.world = world
		add_child(surface_props)


## Allure choisie au lancement (client/allure/) : arbres entiers, données des
## shaders, ciel, nœuds de l'allure. Purement visuel.
func _setup_allure() -> void:
	var allure := VisualSettings.allure()
	allure.regler_environnement($WorldEnvironment.environment, $Sun)
	sky.allure = allure
	allure_data = AllureDonnees.new()
	allure_data.name = "AllureDonnees"
	allure_data.allure = allure
	allure_data.world = world
	allure_data.sky = sky
	add_child(allure_data)
	forest = ForetView.new()
	forest.name = "ForetView"
	forest.world = world
	forest.allure = allure
	forest.fait_foi = Session.is_server()
	add_child(forest)
	relief_view.forest = forest
	if allure.matiere_large() != null:
		far_sea = MerLointaine.new()
		far_sea.name = "MerLointaine"
		far_sea.material_override = allure.matiere_large()
		add_child(far_sea)
	if allure.matiere_sentier() != null:
		trails = SentiersView.new()
		trails.name = "SentiersView"
		trails.allure = allure
		trails.world = world
		add_child(trails)


## Le soleil se lève (SkyController) : la carte de l'aube, et au lever qui
## suit l'aurore, « La Pierre-Mère brûle. ».
func _on_dawn(day: int) -> void:
	hud.show_dawn_card(day, Aurora.dawn_text(waystones.mother, day))


## « Revoir l'aurore » (carnet) : chez soi seulement, aucune règle.
func _on_aurora_requested() -> void:
	aurora.replay()
	hud.notify(AURORA_REPLAY_NOTICE)


# --- Joueur local -----------------------------------------------------------------

func _spawn_local_player(at: Vector3, appearance: Dictionary) -> void:
	local_player = PlayerScene.instantiate()
	local_player.name = str(multiplayer.get_unique_id())
	local_player.appearance = appearance
	local_player.world = world
	local_player.server = server
	local_player.rafts = rafts
	local_player.others = remote_players
	local_player.home_getter = func() -> Array: return [home_raft, home_bed]
	local_player.inventory = inventory
	local_player.vehicles_root = vehicles
	local_player.nickname = Session.get_nickname()
	local_player.bases = bases
	local_player.world_start = Vector2i(floori(arrival.x), floori(arrival.z))
	local_player.waystones = waystones
	local_player.passages = passages
	local_player.sky = sky
	players.add_child(local_player)
	local_player.global_position = at
	local_player.set_rules(world_rules)
	hud.setup(local_player, world, inventory)
	hud.sky = sky
	hud.animal_field = animal_field
	animal_field.sky = sky
	local_player.interaction.animal_field = animal_field
	local_player.interaction.vein_field = vein_field
	vein_field.rock_hidden.connect(hud.notify)
	hud.set_rules(world_rules)
	hud.journal = journal
	hud.waystones = waystones
	block_lights.player = local_player
	block_lights.carriers = _passeurs
	waystone_beams.waystones = waystones
	aurora.waystones = waystones
	vein_field.waystones = waystones
	vein_field.player = local_player
	if surface_props != null:
		surface_props.player = local_player
		surface_props.watch_rocks(vein_field)
	if relief_view != null:
		relief_view.player = local_player
		forest.player = local_player
		allure_data.player = local_player
		allure_data.waystones = waystones
		if far_sea != null:
			far_sea.player = local_player
			local_player.camera.far = maxf(local_player.camera.far, MerLointaine.DEHORS)
		if trails != null:
			trails.player = local_player
			trails.waystones = waystones
		var post := VisualSettings.allure().post_traitement()
		if post != null:
			local_player.camera.add_child(post)
		VisualSettings.allure().preparer_scene(self)
	else:
		var edge_samples := VisualSettings.edge_samples()
		if edge_samples > 0:
			local_player.camera.add_child(MidPolyStyle.make_edge_overlay(edge_samples))
	hud.nickname = Session.get_nickname()
	hud.setup_journal(journal, discoveries, func() -> bool: return had_guests, arrival)
	hud.journal_panel.world_rules = world_rules
	hud.bases = bases
	hud.home_base_getter = func() -> int: return home_base if home_raft == 0 else 0
	hud.home_raft_getter = func() -> int: return home_raft
	hud.map_view.remote_players = remote_players
	hud.map_view.home_base_getter = hud.home_base_getter
	hud.map_view.home_raft_getter = hud.home_raft_getter
	hud.map_view.rafts = rafts
	local_player.camera_rig.names_shown_changed.connect(_on_names_shown_changed)
	var under := UnderwaterTint.new()
	under.world = world
	under.player = local_player
	add_child(under)
	sounds.begin(local_player)
	local_player_spawned.emit(local_player)


# --- Sortie --------------------------------------------------------------------

## Envoie au serveur un réglage de la barre pas encore transmis (sinon il
## serait perdu en quittant juste après).
func _flush_hotbar() -> void:
	if local_player != null and is_instance_valid(local_player):
		local_player.interaction.flush_hotbar_sync()


func _on_server_disconnected() -> void:
	if Session.is_server():
		_on_host_cut_off()
		return
	Session.last_error = "La connexion avec l'hôte a été perdue."
	quit_to_menu()


## « Sauvegarder et revenir au menu » : si le monde ne s'enregistre pas, partir se demande
## une seconde fois.
func _on_quit_requested() -> void:
	_flush_hotbar()
	if not multiplayer.is_server() or server.save_all() == OK:
		quit_to_menu()
	else:
		_ask_leave()


func _ask_leave() -> void:
	var guard := server.guard
	hud.ask_leave(WorldTexts.leave_failed(guard != null and guard.is_taken(), WorldShelf.is_disk_full(), Session.world_name,
		WorldDates.hour_text(guard.saved_at if guard != null else WorldDates.now())))


## Chez l'hôte, un seul envoi refusé par le système ferme tout le réseau (ENet) : un Mac
## refuse le premier tant qu'on n'a pas répondu « Autoriser » ; le Wi-Fi se coupe aussi.
## Sa partie continue, et se rouvre : l'ami qui frappe encore entre dès que c'est permis.
func _on_host_cut_off() -> void:
	hud.notify_message(HOST_CUT if server.players.size() > 1 else HOST_NOT_ALLOWED)
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	server.drop_guests()
	_reopen_after(WS.HOST_REOPEN_DELAY)


func _reopen_after(delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(_reopen.bind(delay))


func _reopen(waited: float) -> void:
	if _leaving:
		return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(Session.port, WS.MAX_PLAYERS) == OK:
		multiplayer.multiplayer_peer = peer
	else:
		_reopen_after(waited * 2.0)


## Sauvegarde (si serveur), arrête proprement le terrain puis revient au menu.
func quit_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	_flush_hotbar()
	if Session.is_server(): # et non multiplayer : coupé du réseau, il ne le sait plus
		server.save_all()
		server.shutdown()
	# Libérer le terrain tout de suite (et pas seulement au changement de
	# scène) évite que Voxel Tools applique des maillages en attente sur un
	# nœud sorti de l'arbre.
	if local_player != null:
		local_player.free()
		local_player = null
	world.free()
	Session.stop()
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
