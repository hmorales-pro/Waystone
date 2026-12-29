class_name WorldOptions
extends VBoxContainer
## Les options d'un monde, sur sa fiche ou sous les règles d'un monde neuf (`for_new`) : une
## case par ligne de WorldRules.OPTIONS, ce qu'elle fait dessous, et pourquoi quand elle ne se
## change pas. Elle ne décide rien : elle montre ce que dit WorldShelf.options, et la page
## qui la montre retient.

signal changed(key: String, on: bool)

const GAP := 4

var _boxes := {}


func _init(world: String, state: Dictionary) -> void:
	add_theme_constant_override("separation", GAP)
	for key: String in WorldRules.OPTIONS:
		var why: WorldShelf.Why = state["why"] if state["why"] != WorldShelf.Why.NONE else state["refusals"][key]
		var words: Array = WorldTexts.OPTIONS[key]
		var box := CheckBox.new()
		box.text = words[0]
		box.button_pressed = state["values"][key]
		box.disabled = why != WorldShelf.Why.NONE
		box.focus_mode = Control.FOCUS_NONE if box.disabled else Control.FOCUS_ALL
		box.toggled.connect(func(on: bool) -> void: changed.emit(key, on))
		_boxes[key] = box
		add_child(box)
		add_child(MenuPage.text(words[1], UiStyle.NOTE_LABEL))
		if box.disabled:
			add_child(MenuPage.text(WorldTexts.why(why, world), UiStyle.AWAY_LABEL))


## Pour un monde qu'on va commencer, avec ces valeurs : tout s'y change.
static func for_new(values: Dictionary) -> WorldOptions:
	var refusals := {}
	for key: String in values:
		refusals[key] = WorldShelf.Why.NONE
	return WorldOptions.new("", {"why": WorldShelf.Why.NONE, "values": values, "refusals": refusals})


func box_of(key: String) -> CheckBox:
	return _boxes[key]
