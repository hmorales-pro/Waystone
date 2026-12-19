extends Node
## Scène de partie. Côté serveur, démarre GameServer (qui prépare le monde).
## Côté client (y compris le joueur local du serveur), reçoit du serveur les
## infos du monde, l'inventaire et les changements de blocs.

const PlayerScene := preload("res://client/player.tscn")
const MENU_SCENE := "res://scenes/main.tscn"

signal local_player_spawned(player: Player)

@onready var world: World = $World
@onready var players: Node3D = $Players
@onready var server: GameServer = $Server
@onready var hud: Hud = $Hud

var local_player: Player
## Copie locale de l'inventaire (le serveur fait foi).
var inventory := Inventory.new()
var _leaving := false


func _ready() -> void:
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	hud.quit_requested.connect(quit_to_menu)
	if multiplayer.is_server():
		var err := server.start(Session.world_name, Session.requested_seed)
		if err != OK:
			Session.last_error = "Impossible de démarrer le monde (erreur %d)." % err
			quit_to_menu()
			return
	# La scène est prête : on demande au serveur d'entrer dans la partie.
	server.request_join.rpc_id(WS.SERVER_PEER_ID, Session.get_player_token())


func _notification(what: int) -> void:
	# Fermeture de la fenêtre : on sauvegarde avant de quitter.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and multiplayer.is_server():
		server.save_all()


# --- RPC serveur -> client ---------------------------------------------------------

## Envoyé par le serveur à chaque joueur qui arrive (y compris lui-même).
@rpc("authority", "call_local", "reliable")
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
	inventory.load_dict(info.get("inventory", {}))
	_spawn_local_player(info["spawn"])


## Un bloc a changé (action validée d'un joueur, ou correction d'une prédiction).
@rpc("authority", "call_remote", "reliable")
func receive_block_change(pos: Vector3i, block_id: int) -> void:
	if world.is_ready_for_play() and Blocks.is_valid(block_id):
		world.apply_block_change(pos, block_id)


@rpc("authority", "call_local", "reliable")
func receive_inventory(data: Dictionary) -> void:
	inventory.load_dict(data)


func _process(_delta: float) -> void:
	_update_edge_fog()


## La brume s'épaissit près des bords du monde (bord naturel, cadrage §3).
func _update_edge_fog() -> void:
	if local_player == null or not is_instance_valid(local_player):
		return
	var env: Environment = $WorldEnvironment.environment
	var p := local_player.global_position
	var edge := WorldShape.edge_factor(floori(p.x), floori(p.z))
	env.fog_density = lerpf(WS.EDGE_FOG_DENSITY, WS.FOG_DENSITY, edge)


# --- Joueur local -----------------------------------------------------------------

func _spawn_local_player(at: Vector3) -> void:
	local_player = PlayerScene.instantiate()
	local_player.name = str(multiplayer.get_unique_id())
	local_player.world = world
	local_player.server = server
	local_player.inventory = inventory
	players.add_child(local_player)
	local_player.global_position = at
	hud.setup(local_player, world, inventory)
	local_player_spawned.emit(local_player)


# --- Sortie --------------------------------------------------------------------

func _on_server_disconnected() -> void:
	Session.last_error = "La connexion avec l'hôte a été perdue."
	quit_to_menu()


## Sauvegarde (si serveur), arrête proprement le terrain puis revient au menu.
func quit_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	if multiplayer.is_server():
		server.save_all()
	# Libérer le terrain tout de suite (et pas seulement au changement de
	# scène) évite que Voxel Tools applique des maillages en attente sur un
	# nœud sorti de l'arbre.
	if local_player != null:
		local_player.free()
		local_player = null
	world.free()
	Session.stop()
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
