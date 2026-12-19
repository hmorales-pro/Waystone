extends Node
## Scène de partie. Côté serveur, démarre GameServer. Côté client (y compris
## le joueur local du serveur), attend les infos du monde envoyées par le
## serveur, construit le terrain à partir de la seed et fait apparaître le joueur.

const PlayerScene := preload("res://client/player.tscn")
const MENU_SCENE := "res://scenes/main.tscn"

signal local_player_spawned(player: Player)

@onready var world: World = $World
@onready var players: Node3D = $Players
@onready var server: GameServer = $Server
@onready var hud: Hud = $Hud

var local_player: Player


func _ready() -> void:
	multiplayer.server_disconnected.connect(_back_to_menu)
	multiplayer.connection_failed.connect(_back_to_menu)
	if multiplayer.is_server():
		var err := server.start()
		if err != OK:
			push_error("Impossible de démarrer le serveur (erreur %d)" % err)
			_back_to_menu()


## Envoyé par le serveur à chaque joueur qui arrive (y compris lui-même).
@rpc("authority", "call_local", "reliable")
func receive_world_info(info: Dictionary) -> void:
	if local_player != null:
		return
	var world_seed := str(info["seed"]).to_int()
	print("[Client] Monde reçu : seed %d" % world_seed)
	world.setup(world_seed)
	_spawn_local_player(info["spawn"])


func _spawn_local_player(at: Vector3) -> void:
	local_player = PlayerScene.instantiate()
	local_player.name = str(multiplayer.get_unique_id())
	local_player.world = world
	players.add_child(local_player)
	local_player.global_position = at
	hud.player = local_player
	hud.world = world
	local_player_spawned.emit(local_player)


func _back_to_menu() -> void:
	Session.stop()
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
