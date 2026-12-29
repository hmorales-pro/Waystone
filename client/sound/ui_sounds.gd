class_name UiSounds
extends Node
## Un petit bruit de bois sous chaque bouton de `root`, présent ou à venir (menu, partie).

const DONE := &"son_du_bouton"

var field: SoundField


func watch(root: Node) -> void:
	for b in root.find_children("*", "BaseButton", true, false):
		_take(b)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is BaseButton and root.is_ancestor_of(n):
			_take(n))


func _take(b: BaseButton) -> void:
	if not b.has_meta(DONE):
		b.set_meta(DONE, true)
		b.pressed.connect(say.bind("click"))


func say(what: String) -> void:
	if is_instance_valid(field):
		field.play_flat(SoundCatalog.PREFIX + "ui." + what)
