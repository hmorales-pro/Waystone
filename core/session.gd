extends Node
## Autoload « Session » : comment la partie a été lancée (solo, héberger,
## rejoindre) et mise en place du réseau.
##
## Règle d'or : le solo est un multi avec un seul joueur. En solo, ce processus
## est le serveur (peer 1) via OfflineMultiplayerPeer : toutes les actions
## passent par les mêmes RPC que dans une vraie partie en réseau.

enum Mode { NONE, SOLO, HOST, JOIN }

var mode: Mode = Mode.NONE
## Nom du monde à charger ou créer (côté serveur).
var world_name: String = WS.DEFAULT_WORLD_NAME
## Seed demandée pour un nouveau monde (null = aléatoire). Ignorée si le monde existe.
var requested_seed: Variant = null
## Préréglage des règles demandé pour un nouveau monde (WS.RULES_BALADE…).
## Ignoré si le monde existe (ses règles ne changent pas).
var requested_rules: String = WS.RULES_DEFAULT
## Choix unique de l'hôte pour un monde Voyage d'avant le jalon 10 (menu) :
## vrai pour « Voyage sans forces ni appétit » (WorldSave.settle_body_choice).
var without_body := false
## Réglages de session de cette partie (WorldRules.session_overrides) : priment
## sur ceux du monde, jamais écrits dans sa sauvegarde ; vides d'ordinaire
## (tests et captures : {WS.RULE_ANIMALS: false}, une partie sans bêtes).
var session_overrides := {}
## Options demandées pour un nouveau monde (clé de WorldRules.OPTIONS -> bool), pour la
## prochaine ouverture seulement. Ignorées si le monde existe.
var options := {}
## Pour la prochaine ouverture seulement (opening_done les remet à faux) : le monde doit
## exister (WorldGuard.open) ; l'ouvrir même si un jeu qui ne répond pas le tenait ;
## « c'est moi, reprendre son sac » (GameServer.claim_local).
var must_exist := false
var force_open := false
var claim_local := false
var address: String = WS.DEFAULT_ADDRESS
var port: int = WS.DEFAULT_PORT
## Dernière erreur à afficher au joueur dans le menu (puis effacée).
var last_error := ""
## Ce refus-là se lève d'un « c'est moi, reprendre son sac » : le menu le propose.
var bag_elsewhere := false
## Façon dont la dernière partie s'est ouverte (le menu revient à la page d'où
## l'on rejoint, quand une connexion a échoué).
var last_mode: Mode = Mode.NONE
var _player_token := ""

## Le jeton n'a pas encore pu s'écrire : retenté à chaque fois qu'on le demande.
var _token_unsaved := false

const PLAYER_TOKEN_FILE := "user://player_token.txt"
## Double du jeton : perdu, son joueur ne retrouverait plus son sac dans aucun monde.
const TOKEN_COPY := ".copie"
## Profil choisi en ligne de commande (`-- --profil=nom`) : pseudo et jeton
## séparés, pour lancer deux joueurs sur la même machine (tests, essais).
var profile := ""


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profil="):
			profile = arg.trim_prefix("--profil=").validate_filename()


## Le programme se ferme (seul moment où un autoload s'en va, après toute la partie).
func _exit_tree() -> void:
	finish_tasks()


## Attend que les calculs peu pressés encore en file soient passés, les nôtres comme ceux du
## moteur (il prépare ainsi les matières pour la carte graphique, surtout en arrivant dans un
## monde). S'il en reste un quand il arrête ses fils, ceux qui dorment déjà ne lui répondent
## plus, et il les attend pour toujours : la fenêtre reste là, figée. Cette file se vide dans
## l'ordre : une tâche vide mise au bout, une fois faite, dit que tout le reste est parti.
static func finish_tasks() -> void:
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass))


## Chemin d'un fichier du profil (« user://profil.cfg » → « user://profil_nom.cfg »).
func _profile_path(base: String) -> String:
	if profile.is_empty():
		return base
	return "%s_%s.%s" % [base.get_basename(), profile, base.get_extension()]


const PROFILE_FILE := "user://profil.cfg"
var _nickname := ""


## Pseudo du joueur (choisi dans le menu, gardé dans user://profil.cfg).
func get_nickname() -> String:
	if _nickname.is_empty():
		var cfg := ConfigFile.new()
		_load_profile(cfg)
		var stored := Nickname.normalize(str(cfg.get_value("joueur", "pseudo", "")))
		_nickname = stored if not stored.is_empty() else Nickname.random_default()
	return _nickname


## Change le pseudo s'il est valide. Renvoie false sinon. Un profil qui ne
## se lit pas garde le pseudo le temps de la partie, sans être réécrit
## (_load_for_edit).
func set_nickname(text: String) -> bool:
	var n := Nickname.normalize(text)
	if n.is_empty():
		return false
	_nickname = n
	var cfg := ConfigFile.new()
	if _load_for_edit(cfg) == OK:
		cfg.set_value("joueur", "pseudo", n)
		_save_profile(cfg)
	return true


## Pistes des premières minutes affichées (préférence du profil local,
## [options] pistes ; vrai par défaut). Purement d'affichage.
func get_pistes_shown() -> bool:
	var cfg := ConfigFile.new()
	_load_profile(cfg)
	return cfg.get_value("options", "pistes", true) != false


func set_pistes_shown(shown: bool) -> Error:
	var cfg := ConfigFile.new()
	var err := _load_for_edit(cfg)
	if err != OK:
		return err
	cfg.set_value("options", "pistes", shown)
	return _save_profile(cfg)


## Valeur `key` de la section [options] du profil local (`default` si elle
## n'y est pas) : préférences d'affichage seulement (vue, bras…).
func get_option(key: String, default: Variant) -> Variant:
	var cfg := ConfigFile.new()
	_load_profile(cfg)
	return cfg.get_value("options", key, default)


func set_option(key: String, value: Variant) -> Error:
	var cfg := ConfigFile.new()
	var err := _load_for_edit(cfg)
	if err != OK:
		return err
	cfg.set_value("options", key, value)
	return _save_profile(cfg)


## Section du profil local où « Mon Passeur » garde l'apparence choisie
## (une clé texte par clé de WS.AVATAR_KEYS, souvenir porté compris).
const APPEARANCE_SECTION := "apparence"
## Section des souvenirs rapportés (jalon 9) : une clé texte par souvenir,
## avec le jour du monde où il a été gagné (pour l'ordre). Jamais effacée ni
## réécrite : une clé inconnue (pack absent, version plus récente) y reste.
const SOUVENIRS_SECTION := "souvenirs"


## Apparence du joueur, la même dans tous les mondes : celle du profil local
## (section [apparence]) rendue valide par Appearance.sanitize ; sans
## apparence enregistrée (ou valeur inconnue), l'allure de son pseudo. Le
## serveur la vérifie à son tour (request_join).
func get_appearance() -> Dictionary:
	var cfg := ConfigFile.new()
	var stored := {}
	if _load_profile(cfg) == OK and cfg.has_section(APPEARANCE_SECTION):
		for key: String in cfg.get_section_keys(APPEARANCE_SECTION):
			stored[key] = cfg.get_value(APPEARANCE_SECTION, key)
	return Appearance.sanitize(stored, get_nickname())


## Vrai si le joueur a déjà validé une apparence (sinon elle suit son pseudo).
func has_appearance() -> bool:
	var cfg := ConfigFile.new()
	return _load_profile(cfg) == OK and cfg.has_section(APPEARANCE_SECTION)


## Enregistre l'apparence validée dans « Mon Passeur » (rendue valide
## d'abord), d'un coup (_save_profile). Seulement quand le joueur valide.
func set_appearance(a: Dictionary) -> Error:
	var clean := Appearance.sanitize(a, get_nickname())
	var cfg := ConfigFile.new()
	var err := _load_for_edit(cfg)
	if err != OK:
		return err
	for key: String in WS.AVATAR_KEYS:
		cfg.set_value(APPEARANCE_SECTION, key, clean[key])
	return _save_profile(cfg)


## Souvenirs rapportés (clé texte -> jour du monde du gain), clés inconnues
## comprises ; {} sans profil (ou profil illisible).
func get_souvenirs() -> Dictionary:
	var cfg := ConfigFile.new()
	var out := {}
	if _load_profile(cfg) == OK and cfg.has_section(SOUVENIRS_SECTION):
		for key: String in cfg.get_section_keys(SOUVENIRS_SECTION):
			out[key] = cfg.get_value(SOUVENIRS_SECTION, key)
	return out


## Ajoute au profil les souvenirs `gained` (clé -> jour) qu'il n'a pas
## encore, d'un coup (_save_profile) ; ceux qu'il a gardent leur jour, le
## reste du profil ne change pas. Rien n'est écrit s'il n'y a rien de neuf
## (OK), ni si le profil existe mais ne se lit pas (il n'est jamais écrasé).
func add_souvenirs(gained: Dictionary) -> Error:
	var cfg := ConfigFile.new()
	var err := _load_for_edit(cfg)
	if err != OK:
		return err
	var changed := false
	for key: Variant in gained:
		if key is String and Souvenirs.is_known(key) and not cfg.has_section_key(SOUVENIRS_SECTION, key):
			cfg.set_value(SOUVENIRS_SECTION, key, maxi(int(gained[key]), 0) if gained[key] is int else 0)
			changed = true
	return _save_profile(cfg) if changed else OK


## Lit le profil dans cfg. Un profil abîmé (fichier coupé, retouché à la
## main) ne bloque rien : ce qui manque reprend sa valeur par défaut, avec
## un avertissement plutôt qu'une erreur (ConfigFile en écrirait une).
func _load_profile(cfg: ConfigFile) -> Error:
	var path := _profile_path(PROFILE_FILE)
	if not FileAccess.file_exists(path):
		# Coupé entre l'ancien effacé et le neuf posé (Windows) : le « .tmp » est le profil.
		if FileAccess.file_exists(path + SafeFile.TMP) and _read_profile(cfg, path + SafeFile.TMP) == OK:
			SafeFile.take_tmp(path)
			return OK
		cfg.clear()
		return ERR_FILE_NOT_FOUND
	var err := _read_profile(cfg, path)
	if err != OK:
		push_warning("Profil %s illisible (%s) : valeurs par défaut, il n'est pas réécrit." % [path, error_string(err)])
	return err


static func _read_profile(cfg: ConfigFile, path: String) -> Error:
	var loud := Engine.print_error_messages
	Engine.print_error_messages = false
	var err := cfg.load(path)
	Engine.print_error_messages = loud
	return err


## Lit le profil pour le modifier : OK s'il se lit ou n'existe pas encore.
## Sinon, l'erreur : toute écriture y renonce, car un profil qui ne se lit
## pas n'est jamais écrasé (on perdrait ce qui suit l'erreur : souvenirs
## rapportés, apparence…) ; au joueur de le réparer ou de l'effacer.
func _load_for_edit(cfg: ConfigFile) -> Error:
	var err := _load_profile(cfg)
	return OK if err == ERR_FILE_NOT_FOUND else err


## Écrit le profil d'un coup (SafeFile) : un arrêt brutal ou un disque plein ne laisse
## jamais un profil coupé.
func _save_profile(cfg: ConfigFile) -> Error:
	var path := _profile_path(PROFILE_FILE)
	var err := SafeFile.store(path, cfg.encode_to_text().to_utf8_buffer())
	if err != OK:
		push_warning("Profil %s non enregistré : %s" % [path, error_string(err)])
	return err


## Jeton aléatoire, secret, créé une fois puis gardé dans user://. Il prouve
## au serveur que ce joueur est bien le propriétaire de son pseudo sur un
## monde (personne d'autre ne peut reprendre son pseudo et son inventaire).
## Il a un double (TOKEN_COPY), repris si le premier ne se lit plus.
func get_player_token() -> String:
	if _player_token.is_empty():
		_player_token = _stored_token()
	if _token_unsaved:
		_token_unsaved = _store_token() != OK
	return _player_token


## Le jeton gardé ; à défaut, un neuf. Ce qui reste à écrire se note dans
## _token_unsaved.
func _stored_token() -> String:
	var path := _profile_path(PLAYER_TOKEN_FILE)
	var there := {}
	for p: String in [path, path + SafeFile.TMP, path + TOKEN_COPY, path + TOKEN_COPY + SafeFile.TMP]:
		var bytes: Variant = SafeFile.read(p)
		if bytes != null:
			there[p] = (bytes as PackedByteArray).get_string_from_ascii().strip_edges()
	# Un jeton coupé (écrit par une version d'avant) a encore l'air d'un jeton : le plus
	# long est le bon.
	var best := ""
	for p: String in there:
		if PlayerToken.is_valid(there[p]) and (there[p] as String).length() > best.length():
			best = there[p]
	if not best.is_empty():
		_token_unsaved = there.get(path) != best or there.get(path + TOKEN_COPY) != best
		return best
	# Un fichier là mais qu'on ne peut pas ouvrir porte peut-être le bon : un jeton pour
	# cette fois, sans rien écrire par-dessus.
	_token_unsaved = there.has(path) or not FileAccess.file_exists(path)
	return PlayerToken.generate()


func _store_token() -> Error:
	var path := _profile_path(PLAYER_TOKEN_FILE)
	var bytes := _player_token.to_ascii_buffer()
	for p: String in [path, path + TOKEN_COPY]:
		var old: Variant = SafeFile.read(p)
		if old == null and FileAccess.file_exists(p):
			return ERR_FILE_CANT_OPEN
		if old == bytes:
			continue
		# Ce qui n'est pas un jeton est peut-être le sien, abîmé : gardé à côté.
		if p == path and old != null and not (old as PackedByteArray).is_empty() \
				and not PlayerToken.is_valid((old as PackedByteArray).get_string_from_ascii().strip_edges()):
			SafeFile.store(path + WorldSave.HURT, old)
		var err := SafeFile.store(p, bytes)
		if err != OK:
			push_warning("Jeton du joueur non enregistré : %s" % error_string(err))
			return err
	return OK


func is_server() -> bool:
	return mode == Mode.SOLO or mode == Mode.HOST


## Remet à faux ce qui ne vaut que pour une ouverture.
func opening_done() -> void:
	must_exist = false
	force_open = false
	claim_local = false
	options = {}


## Prépare une partie solo : serveur local invisible, sans socket réseau.
func start_solo(p_world_name: String, p_seed: Variant = null, p_rules: String = WS.RULES_DEFAULT,
		p_without_body := false, p_session_overrides := {}) -> Error:
	mode = Mode.SOLO
	world_name = p_world_name
	requested_seed = p_seed
	requested_rules = p_rules
	without_body = p_without_body
	session_overrides = p_session_overrides
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	return OK


## Ouvre la partie aux autres joueurs (jalon 3 : les autres joueurs ne sont
## pas encore affichés, mais la connexion et l'envoi de la seed fonctionnent).
func start_host(p_world_name: String, p_seed: Variant = null, p_port: int = WS.DEFAULT_PORT,
		p_rules: String = WS.RULES_DEFAULT, p_without_body := false, p_session_overrides := {}) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(p_port, WS.MAX_PLAYERS)
	if err != OK:
		return err
	mode = Mode.HOST
	world_name = p_world_name
	requested_seed = p_seed
	requested_rules = p_rules
	without_body = p_without_body
	session_overrides = p_session_overrides
	port = p_port
	multiplayer.multiplayer_peer = peer
	return OK


## Lance la connexion à un hôte. Elle n'est établie qu'au signal
## multiplayer.connected_to_server (ou échoue avec connection_failed).
func join(p_address: String, p_port: int = WS.DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(p_address, p_port)
	if err != OK:
		return err
	var ms := int(WS.CONNECT_TIMEOUT * 1000.0)
	peer.get_peer(WS.SERVER_PEER_ID).set_timeout(0, ms, ms)
	mode = Mode.JOIN
	address = p_address
	port = p_port
	multiplayer.multiplayer_peer = peer
	return OK


func stop() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if mode != Mode.NONE:
		last_mode = mode
	mode = Mode.NONE
