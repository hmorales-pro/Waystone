class_name WelcomeLink
extends Node
## L'accueil d'un joueur : les quatre messages que deux versions différentes du
## jeu doivent comprendre pour se dire « versions différentes ». Ils sont seuls
## sur leur nœud, /root/Game/Welcome, le même chez l'hôte et chez l'invité.
##
## Rien ne change jamais ici : ni le chemin du nœud, ni les noms, ni les
## arguments, et AUCUN message ne s'y ajoute. Godot numérote les messages d'un
## nœud par ordre alphabétique : un de plus décalerait les autres, et l'invité
## d'une autre version ne lirait plus que « L'hôte ne répond pas » au bout de
## WS.JOIN_TIMEOUT. Une information nouvelle est un champ de plus dans l'un des
## dictionnaires ; tout autre message va sur Game (GameLink) ou sur Game/Server.
##
## Dans l'ordre : l'invité se présente (request_hello) ; le serveur donne sa
## version et l'identifiant du monde (receive_hello) ; l'invité de la même
## version demande à entrer (request_join) ; le serveur envoie le monde
## (GameLink.receive_world_info) ou dit pourquoi non (receive_join_refused).
## Ce nœud ne fait que transmettre : GameServer.start écoute les demandes,
## scenes/game.gd les réponses.

## Demandes, reçues par le serveur (`peer_id` : qui les envoie).
signal hello_requested(peer_id: int)
signal join_requested(peer_id: int, data: Dictionary)
## Réponses, reçues par le joueur.
signal hello_received(info: Dictionary)
signal join_refused(reason: String)


@rpc("any_peer", "call_local", "reliable")
func request_hello() -> void:
	hello_requested.emit(multiplayer.get_remote_sender_id())


## {protocol, world_uid}
@rpc("authority", "call_local", "reliable")
func receive_hello(info: Dictionary) -> void:
	hello_received.emit(info)


## {protocol, worldgen_version, nickname, proof, appearance}
@rpc("any_peer", "call_local", "reliable")
func request_join(data: Dictionary) -> void:
	join_requested.emit(multiplayer.get_remote_sender_id(), data)


@rpc("authority", "call_local", "reliable")
func receive_join_refused(reason: String) -> void:
	join_refused.emit(reason)
