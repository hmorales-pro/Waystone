class_name SoundKeeper
extends Node
## Ce que le son garde d'un bout à l'autre du programme, au menu comme en partie : le fil qui
## calcule les sons (SoundBank), qu'il attend quand le jeu se ferme, et la fenêtre qui passe
## derrière une autre, puis revient. Un seul, sous la racine : aucune scène ne l'emporte.

static var _here: SoundKeeper = null


## Appelé plusieurs fois sans dommage (chaque SoundField).
static func ensure(tree: SceneTree) -> void:
	if is_instance_valid(_here):
		return
	_here = SoundKeeper.new()
	_here.name = "SoundKeeper"
	tree.root.add_child.call_deferred(_here) # la racine est occupée tant qu'une scène s'y pose


func _ready() -> void:
	SoundBank.start()


func _exit_tree() -> void:
	SoundBank.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		SoundMixer.set_away(what == NOTIFICATION_APPLICATION_FOCUS_OUT)
