class_name GroveKeeper
extends Node
## Ce que le serveur retient des arbres qu'on coupe, et que les blocs ne disent pas : le côté
## de l'encoche, en mémoire seulement, et l'heure où chacun a été abattu. La règle est dans
## Felling, pure ; ici, ce qui dure et ce qui se dit aux joueurs.
##
## Pour l'instant monté sans être employé : GameServer._strike_tree envoie encore la chute
## lui-même (receive_tree_fell), et aucune encoche ne se dit (receive_tree_struck).

var server: GameServer


## Au démarrage du serveur : ce qui était gardé, puis chaque bloc qui change.
func setup() -> void:
	server.world.block_changed.connect(_on_block_changed)


## `p` frappe l'arbre `f`, lu avant le coup. Le premier coup fixe le côté de l'encoche.
## S'appelle avant que les blocs de ce coup ne changent : le message part le premier.
func struck(_p: ServerPlayer, _f: Felling) -> void:
	pass


## `p` vient d'abattre l'arbre `f`, lu avant le coup : il tombe vers `way` (Felling.way).
func fell(_p: ServerPlayer, _f: Felling, _way: int) -> void:
	pass


## Les arbres abattus, pour world.json.
func to_save() -> Dictionary:
	return {}


## Relit `to_save`. Ce qu'on ne comprend pas se garde tel quel.
func load_save(_v: Variant) -> void:
	pass


func _on_block_changed(_cell: Vector3i, _id: int) -> void:
	pass
