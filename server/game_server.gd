class_name GameServer
extends Node
## Logique serveur (autoritaire). Ne fait rien sur un client qui a rejoint.
##
## Responsabilités actuelles (jalon 1) : charger ou créer le monde, calculer le
## point d'apparition, envoyer la seed (et non le terrain) à chaque joueur.
## À venir : validation des actions (casser/poser), chunks modifiés, bases.

signal world_ready(save: WorldSave)

## Nœud qui reçoit les infos du monde côté client (doit exposer
## receive_world_info en RPC, au même chemin sur le serveur et les clients).
@export var game: Node

var save: WorldSave
var spawn_point := Vector3.ZERO


func start() -> Error:
	assert(multiplayer.is_server(), "GameServer.start() appelé hors serveur")
	save = WorldSave.load_or_create(Session.world_name, Session.requested_seed)
	if save == null:
		return ERR_CANT_CREATE
	spawn_point = WorldShape.new(save.world_seed).find_spawn_point()
	print("[Serveur] Monde « %s », seed %d, apparition %s" % [save.world_name, save.world_seed, spawn_point])

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	world_ready.emit(save)

	# Le joueur local du serveur (solo ou hôte) est le peer 1 : il reçoit les
	# infos du monde par le même chemin qu'un joueur distant.
	_send_world_info(WS.SERVER_PEER_ID)
	return OK


func get_world_info() -> Dictionary:
	return {
		# En texte : un entier 64 bits survit ainsi à tous les encodages.
		"seed": str(save.world_seed),
		"worldgen_version": save.worldgen_version,
		"spawn": spawn_point,
	}


func _send_world_info(peer_id: int) -> void:
	game.receive_world_info.rpc_id(peer_id, get_world_info())


func _on_peer_connected(peer_id: int) -> void:
	print("[Serveur] Joueur %d connecté" % peer_id)
	_send_world_info(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	print("[Serveur] Joueur %d déconnecté" % peer_id)


func _exit_tree() -> void:
	if save != null:
		save.last_played_at = Time.get_datetime_string_from_system(true)
		save.store_to_disk()
