class_name SoundPanel
extends Control
## L'écran « Son », ouvert du menu (scenes/main.gd) et de la pause (Hud) : le volume
## général, puis chaque famille, et trois cases. Tout s'entend tout de suite ; le profil
## s'écrit quand on lâche la glissière.

signal closed

const TITLE_TEXT := "Son"
const CLOSE_TEXT := "Fermer ({pause})"
const RESET_TEXT := "Remettre les volumes d'origine"
const NOTE_TEXT := "Tout ce qui compte se voit aussi à l'écran : on peut jouer sans le son."
const OFF_TEXT := "Le jeu a été lancé sans le son (--son)."
const ROWS := [["general", "Volume général"], ["effets", "Pas, blocs et eau"], ["ambiance", "Vent, mer et nuit"],
	["betes", "Bêtes"], ["pierres", "Pierres de chemin"], ["interface", "Boutons et carnet"]]
const CHECKS := [["muet", "Couper le son"], ["mono", "Le même son des deux côtés"], ["arriere_plan", "Continuer quand la fenêtre n'est plus devant"]]
const WIDTH := 560.0
const TITLE_STROKE_WIDTH := 60.0
const LABEL_WIDTH := 190.0
const NUMBER_WIDTH := 52.0
const GAP := 10
const STEP := 5
const SCREEN_MARGIN := 12.0
const SCROLL_MIN := 80.0

var sliders := {}
var checks := {}
var _panel: PanelContainer
var _scroll: ScrollContainer
var _box: VBoxContainer
var _filling := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiStyle.theme()
	visible = false
	var dusk := ColorRect.new()
	dusk.color = UiStyle.DUSK
	dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dusk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dusk)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	center.add_child(_panel)
	var sheet := VBoxContainer.new()
	sheet.add_theme_constant_override("separation", GAP)
	_panel.add_child(sheet)
	sheet.add_child(UiStroke.title(TITLE_TEXT, TITLE_STROKE_WIDTH))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	sheet.add_child(_scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", GAP)
	_scroll.add_child(_box)
	for r: Array in ROWS:
		_add_slider(r[0], r[1])
	_box.add_child(HSeparator.new())
	for c: Array in CHECKS:
		var box := CheckBox.new()
		box.text = c[1]
		box.toggled.connect(func(on: bool) -> void:
			if not _filling:
				SoundSettings.set_value(c[0], on))
		_box.add_child(box)
		checks[c[0]] = box
	var note := UiStyle.label(NOTE_TEXT if SoundSettings.mode() != SoundSettings.Mode.NON else OFF_TEXT, UiStyle.NOTE_LABEL)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(note)
	var footer := HBoxContainer.new()
	sheet.add_child(footer)
	var reset := Button.new()
	reset.name = "ResetButton"
	reset.text = RESET_TEXT
	reset.pressed.connect(_reset)
	footer.add_child(reset)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(gap)
	var done := Button.new()
	done.name = "CloseButton"
	done.text = KeyLabels.fill(CLOSE_TEXT)
	done.pressed.connect(close)
	footer.add_child(done)
	resized.connect(_fit)
	_box.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)


func _add_slider(key: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	var label := UiStyle.label(text)
	label.custom_minimum_size.x = LABEL_WIDTH
	row.add_child(label)
	var s := HSlider.new()
	s.name = key.capitalize()
	s.max_value = 100
	s.step = STEP
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var number := UiStyle.label("")
	number.custom_minimum_size.x = NUMBER_WIDTH
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	s.value_changed.connect(func(v: float) -> void:
		number.text = "%d %%" % int(v)
		if not _filling: # au clavier, chaque appui est un choix fini
			SoundSettings.set_value(key, int(v), not s.has_meta(&"tenu")))
	s.drag_started.connect(func() -> void: s.set_meta(&"tenu", true))
	s.drag_ended.connect(func(_changed: bool) -> void:
		s.remove_meta(&"tenu")
		SoundSettings.set_value(key, int(s.value)))
	_box.add_child(row)
	sliders[key] = s


func open() -> void:
	_fill()
	_fit()
	move_to_front()
	visible = true
	(sliders["general"] as Control).grab_focus(true)


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _fill() -> void:
	_filling = true
	for key: String in sliders:
		sliders[key].value = SoundSettings.value(key)
		sliders[key].value_changed.emit(sliders[key].value)
	for key: String in checks:
		checks[key].button_pressed = SoundSettings.value(key)
	_filling = false


func _reset() -> void:
	for key: String in SoundSettings.VOLUMES:
		SoundSettings.set_value(key, SoundSettings.VOLUMES[key])
	_fill()


func _fit() -> void:
	var room := size - Vector2.ONE * 2.0 * SCREEN_MARGIN
	_panel.custom_minimum_size.x = minf(WIDTH, room.x)
	var others := _panel.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(_box.get_combined_minimum_size().y, maxf(room.y - others, SCROLL_MIN))


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(_event: InputEvent) -> void:
	if visible:
		get_viewport().set_input_as_handled()
