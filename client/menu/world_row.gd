class_name WorldRow
extends HBoxContainer
## Un monde dans la liste du menu : un clic l'ouvre ; « ••• », ou le clic droit, ouvre
## sa fiche. Au clavier, haut et bas d'un monde à l'autre, droite pour « ••• ». Un monde
## qu'on ne peut pas ouvrir le dit en toutes lettres, à la place de sa date ; il se clique
## quand même, et le clic regarde où il en est à cet instant.

signal opened
signal card_requested

const HEIGHT := 54.0
const MORE_WIDTH := 46.0
const LINE_GAP := -3
const SIDE := 16

var world := ""
var open_button := Button.new()
var more_button := Button.new()
var note := UiStyle.label("", UiStyle.NOTE_LABEL)


## `e` : WorldShelf.entry ; `open` : un autre jeu le tient.
static func create(e: Dictionary, open: bool) -> WorldRow:
	var row := WorldRow.new()
	row.world = e["name"]
	row.name = "World_" + row.world.validate_node_name()
	row._fill(e, open)
	return row


func _init() -> void:
	add_theme_constant_override("separation", 6)
	open_button.custom_minimum_size.y = HEIGHT
	open_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open_button.theme_type_variation = UiStyle.ROW_BUTTON
	open_button.pressed.connect(opened.emit)
	open_button.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			card_requested.emit())
	add_child(open_button)
	more_button.text = WorldTexts.ROW_MORE
	more_button.tooltip_text = WorldTexts.ROW_MORE_TIP
	more_button.custom_minimum_size.x = MORE_WIDTH
	more_button.theme_type_variation = UiStyle.ROW_QUIET
	more_button.pressed.connect(card_requested.emit)
	add_child(more_button)
	MenuPage.beside(open_button, more_button)


func _fill(e: Dictionary, open: bool) -> void:
	note.text = WorldTexts.row_note(e, open)
	if open or e["mend"] or e["state"] != WorldShelf.State.READY:
		note.theme_type_variation = UiStyle.AWAY_LABEL
	open_button.add_child(two_lines(world, note))


## Un nom, et dessous ce qu'on en dit, posés dans une ligne.
static func two_lines(named: String, below: Label) -> VBoxContainer:
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", LINE_GAP)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.offset_left = SIDE
	lines.offset_right = -SIDE
	for l: Label in [UiStyle.label(named, UiStyle.NEWS_LABEL), below]:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(l)
	return lines
