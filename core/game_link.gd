class_name GameLink
extends Node
## Tous les messages du serveur vers un joueur (receive_*), déclarés une seule
## fois : nom, arguments, fiabilité, canal. Seuls les deux de l'accueil sont
## ailleurs, sur leur propre nœud (WelcomeLink). Corps vides ; la scène qui les
## reçoit hérite de cette classe et redéfinit ceux qu'elle traite, SANS répéter
## l'annotation : Godot garde alors le réglage hérité, et une annotation répétée
## l'emporterait sur celle-ci sans rien dire. scenes/game.gd les redéfinit tous.
##
## Nouveau message, ou message modifié : ici d'abord, puis dans scenes/game.gd
## et dans la liste figée du test (GAME_MESSAGES, tests/run_tests.gd), et
## WS.PROTOCOL_VERSION +1. Godot numérote les messages d'un nœud par ordre
## alphabétique : un nom ajouté ou retiré en décale d'autres.
##
## Entre deux versions qui ne déclarent pas les mêmes arguments : un message au
## mauvais nombre d'arguments ne fait rien dans le jeu ni à l'écran, seul le
## journal de celui qui le reçoit a une ligne « ERROR: RPC - … Method expected ».
## Un argument facultatif ajouté d'un seul côté, ou deux arguments de même type
## échangés, passent sans aucune ligne : rien ne le montre, d'où le +1.


# --- Entrée dans un monde ------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func receive_world_info(_info: Dictionary) -> void:
	pass


# --- Autres joueurs ------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func receive_player_joined(_entry: Dictionary) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_player_left(_peer_id: int) -> void:
	pass


@rpc("authority", "call_local", "unreliable")
func receive_player_gesture(_peer_id: int, _gesture: int) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_player_equipment(_peer_id: int, _worn: Dictionary) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_player_emote(_peer_id: int, _key: String) -> void:
	pass


@rpc("authority", "call_local", "unreliable_ordered")
func receive_players_state(_states: Array) -> void:
	pass


# --- Radeaux -------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func receive_vehicle_placed(_state: Array, _info: Dictionary) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_raft_block(_raft_id: int, _cell: Vector3i, _block_id: int, _revision: int) -> void:
	pass


@rpc("authority", "call_local", "unreliable_ordered")
func receive_rafts_state(_states: Array) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_drive_status(_raft_id: int) -> void:
	pass


# --- Bêtes ---------------------------------------------------------------------------

@rpc("authority", "call_local", "unreliable_ordered", WS.ANIMAL_CHANNEL)
func receive_animals_state(_data: PackedByteArray) -> void:
	pass


## Une grande créature ({key, activity, route, clock, passengers} ; la tortue-île y ajoute sa
## route, tour), ou l'heure de leur horloge seule ({clock}) : GreatKeeper.
@rpc("authority", "call_local", "reliable")
func receive_great(_state: Dictionary) -> void:
	pass


# --- Bases ---------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func receive_base(_data: Dictionary) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_base_removed(_base_id: int) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_base_visited(_base_id: int) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_home(_base_id: int, _raft_id: int, _bed: Vector3i) -> void:
	pass


## `_raft_id` : posé à bord de ce radeau, à `_local` dans son repère (0 : à terre).
@rpc("authority", "call_local", "reliable")
func receive_teleport(_pos: Vector3, _raft_id: int, _local: Vector3) -> void:
	pass


# --- Carnet de route -----------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func receive_journal_entry(_category: String, _key: String, _entry: Dictionary) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_journal_fact(_cat: String, _key: String, _fact: String, _day: int) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_discovery(_category: String, _key: String, _by: String, _day: int) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_journal(_data: Dictionary) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_had_guests() -> void:
	pass


# --- Pierres de chemin ---------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func receive_waystone(_entry: Dictionary, _event: String) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_mother(_state: Dictionary, _event: String) -> void:
	pass


# --- Corps du Passeur ----------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func receive_body(_state: Dictionary) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_fainted(_home: Vector3, _base_name: String, _where: Vector3, _raft_id: int, _local: Vector3) -> void:
	pass


# --- Monde, sac, textes --------------------------------------------------------------

## call_remote : chez l'hôte, le serveur a déjà changé ce même monde.
@rpc("authority", "call_remote", "reliable")
func receive_block_change(_pos: Vector3i, _block_id: int) -> void:
	pass


## Un coup sur le tronc d'un arbre : [cellule x, cellule z, côté de l'encoche (0 à
## Felling.WAYS - 1), qui a frappé]. Il part avant les blocs de ce coup.
@rpc("authority", "call_local", "reliable")
func receive_tree_struck(_tree: Array) -> void:
	pass


## Un arbre tombe (Felling.to_network) : ce qui en restait s'en va d'un coup.
@rpc("authority", "call_local", "reliable")
func receive_tree_fell(_tree: Array) -> void:
	pass


## Un arbre abattu a repoussé : [cellule x, cellule z]. Tous ses blocs d'origine reviennent.
@rpc("authority", "call_local", "reliable")
func receive_tree_back(_tree: Array) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_inventory(_data: Dictionary) -> void:
	pass


@rpc("authority", "call_local", "unreliable_ordered")
func receive_time(_t: float) -> void:
	pass


## Tout le monde a dormi : il est maintenant `_morning` (l'heure du monde).
@rpc("authority", "call_local", "reliable")
func receive_night_passed(_morning: float) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func receive_message(_text: String) -> void:
	pass
