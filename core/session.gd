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
var address: String = WS.DEFAULT_ADDRESS
var port: int = WS.DEFAULT_PORT
## Dernière erreur à afficher au joueur dans le menu (puis effacée).
var last_error := ""
var _player_token := ""

const PLAYER_TOKEN_FILE := "user://player_token.txt"


## Jeton aléatoire qui identifie ce joueur auprès des serveurs qu'il rejoint
## (pour retrouver son inventaire). Créé une fois puis gardé dans user://.
## Provisoire : le jalon 3 le remplacera par un pseudo.
func get_player_token() -> String:
	if not _player_token.is_empty():
		return _player_token
	var stored := FileAccess.get_file_as_string(PLAYER_TOKEN_FILE).strip_edges()
	if PlayerToken.is_valid(stored):
		_player_token = stored
		return _player_token
	_player_token = PlayerToken.generate()
	var f := FileAccess.open(PLAYER_TOKEN_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(_player_token)
	return _player_token


func is_server() -> bool:
	return mode == Mode.SOLO or mode == Mode.HOST


## Prépare une partie solo : serveur local invisible, sans socket réseau.
func start_solo(p_world_name: String, p_seed: Variant = null) -> Error:
	mode = Mode.SOLO
	world_name = p_world_name
	requested_seed = p_seed
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	return OK


## Ouvre la partie aux autres joueurs (jalon 3 : les autres joueurs ne sont
## pas encore affichés, mais la connexion et l'envoi de la seed fonctionnent).
func start_host(p_world_name: String, p_seed: Variant = null, p_port: int = WS.DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(p_port, WS.MAX_PLAYERS)
	if err != OK:
		return err
	mode = Mode.HOST
	world_name = p_world_name
	requested_seed = p_seed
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
	mode = Mode.NONE
