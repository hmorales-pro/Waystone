class_name ImagePanel
extends Control
## L'écran « Image », ouvert du menu et de la pause (attach) : automatique, ou la
## qualité, la définition et le nombre d'images choisis à la main ; « Refaire
## l'essai ». Chaque choix est gardé et appliqué tout de suite, sauf la qualité,
## qui vaut au prochain monde ouvert : l'écran le dit. En jeu, il se pose sur la
## pause, qui reste ouverte dessous.

signal closed

const BUTTON_TEXT := "Image"
const TITLE_TEXT := "Image"
const AUTO_TEXT := "Automatique"
const MANUAL_TEXT := "À la main"
const AUTO_NOTE := "Le jeu choisit d'après l'essai, puis adapte la définition du monde s'il ralentit."
const MANUAL_NOTE := "Rien ne change tout seul. Si ça ralentit, baisse d'abord la définition du monde."
const QUALITY_TEXT := "Qualité"
const SCALE_TEXT := "Définition du monde"
const CAP_TEXT := "Images par seconde"
const CAP_SCREEN_TEXT := "l'écran"
const QUALITY_LATER := "La qualité change au prochain monde ouvert."
const QUALITY_FORCED := "Qualité donnée au lancement : %s."
const TRIAL_TEXT := "Refaire l'essai"
const TRIAL_LATER := "L'essai se fera au retour au menu."
const TRIAL_NONE := "Pas encore d'essai sur cet écran."
const CLOSE_TEXT := "Fermer ({pause})"
const NOW_TEXT := "En ce moment : qualité %s, %s, %d images par seconde au plus."

const WIDTH := 660.0
const LABEL_WIDTH := 190.0
const GAP := 12
const ROW_GAP := 6

## Dans une partie : la qualité et l'essai attendent.
var in_game := false
## Qualité du monde ouvert, pour dire si le choix attend le prochain.
var _shown_quality := ""
var _profile: Node
var _box: VBoxContainer
var _panel: PanelContainer


## Ajoute le bouton « Image » juste après `keys_button` (menu, pause) et l'écran
## à `host`. Le bouton prend l'habit de son voisin.
static func attach(keys_button: Button, host: Node, p_in_game: bool) -> ImagePanel:
	var panel := ImagePanel.new()
	panel.name = "ImagePanel"
	panel.in_game = p_in_game
	host.add_child(panel)
	var button := Button.new()
	button.name = "ImageButton"
	button.text = BUTTON_TEXT
	button.theme_type_variation = keys_button.theme_type_variation
	button.focus_mode = keys_button.focus_mode
	button.size_flags_horizontal = keys_button.size_flags_horizontal
	keys_button.add_sibling(button)
	button.pressed.connect(panel.open)
	return panel


func _ready() -> void:
	_profile = ImageSettings.profile()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = ImageLook.theme()
	visible = false
	var dusk := ColorRect.new()
	dusk.color = ImageLook.DUSK
	dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dusk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dusk)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = WIDTH
	center.add_child(_panel)


func open() -> void:
	if _shown_quality.is_empty():
		_shown_quality = _quality_now()
	_build()
	move_to_front()
	visible = true


func close() -> void:
	if visible:
		visible = false
		closed.emit()


## Garde toutes les touches tant qu'il est ouvert (le focus au clavier passe).
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey:
		get_viewport().set_input_as_handled()


static func _quality_now() -> String:
	return ImageSettings.quality_text(VisualSettings.quality(), VisualSettings.is_light())


# --- Contenu ---------------------------------------------------------------------------

func _build() -> void:
	if _box != null:
		_panel.remove_child(_box)
		_box.queue_free()
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", GAP)
	_panel.add_child(_box)
	var c := ImageSettings.chosen(_profile)
	var auto: bool = c["auto"]
	_box.add_child(ImageLook.label(TITLE_TEXT, ImageLook.TITLE_LABEL))
	var trial := ImageSettings.trial(_profile, ImageSettings.signature(get_window()))
	if VisualSettings.relief():
		_box.add_child(_text(ImageReport.verdict(trial) if ImageReport.usable(trial) else TRIAL_NONE))
	var ways := HBoxContainer.new()
	ways.name = "Ways"
	ways.add_theme_constant_override("separation", ROW_GAP)
	_box.add_child(ways)
	for way: Array in [[AUTO_TEXT, true], [MANUAL_TEXT, false]]:
		ways.add_child(_choice(way[0], auto == way[1], _choose_way.bind(way[1])))
	_box.add_child(_text(AUTO_NOTE if auto else MANUAL_NOTE, ImageLook.NOTE_LABEL))
	if auto:
		_box.add_child(_text(now_text(), ImageLook.NOTE_LABEL))
	else:
		_add_choices(c)
	var note := _quality_note(c)
	if not note.is_empty() or (in_game and not auto): # sa ligne est gardée : rien ne saute sous la souris
		_box.add_child(_text(note, ImageLook.NOTE_LABEL))
	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", GAP)
	_box.add_child(footer)
	if VisualSettings.relief():
		var again := Button.new()
		again.name = "TrialButton"
		again.text = TRIAL_TEXT
		again.disabled = ImageSettings.again
		again.pressed.connect(_ask_trial)
		footer.add_child(again)
		if ImageSettings.again:
			footer.add_child(ImageLook.label(TRIAL_LATER, ImageLook.NOTE_LABEL))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(gap)
	var done := Button.new()
	done.name = "CloseButton"
	done.text = KeyLabels.fill(CLOSE_TEXT)
	done.pressed.connect(close)
	footer.add_child(done)


func _add_choices(c: Dictionary) -> void:
	var qualities: Array = []
	for q: String in WS.QUALITY_LEVELS:
		qualities.append([ImageSettings.quality_text(q), q])
	var scales: Array = []
	for s in WS.IMAGE_SCALES:
		scales.append([ImageSettings.scale_text(s), s])
	var caps: Array = []
	for cap in WS.IMAGE_CAPS:
		caps.append([str(cap) if cap > 0 else CAP_SCREEN_TEXT, cap])
	for line: Array in [["quality", QUALITY_TEXT, qualities], ["scale", SCALE_TEXT, scales], ["cap", CAP_TEXT, caps]]:
		var key: String = line[0]
		var row := HBoxContainer.new()
		row.name = key.capitalize()
		row.add_theme_constant_override("separation", ROW_GAP)
		var label := ImageLook.label(line[1])
		label.custom_minimum_size.x = LABEL_WIDTH
		row.add_child(label)
		for o: Array in line[2]:
			var b := _choice(o[0], c[key] == o[1], _choose.bind(key, o[1]))
			b.disabled = key == "quality" and VisualSettings.quality_is_explicit()
			row.add_child(b)
		_box.add_child(row)


## Ce que le jeu fait en ce moment, en une phrase.
func now_text() -> String:
	var keeper := ImageKeeper.of(get_window())
	var scale := keeper.scale() if keeper != null else 1.0
	return NOW_TEXT % [_quality_now(), "pleine définition" if scale >= 0.999 else "définition %s" % ImageSettings.scale_text(scale),
		WS.IMAGE_CAP_DEFAULT]


func _quality_note(c: Dictionary) -> String:
	if VisualSettings.quality_is_explicit():
		return QUALITY_FORCED % VisualSettings.quality()
	var plan := ImageSettings.plan(c, ImageSettings.trial(_profile, ImageSettings.signature(get_window())), get_window().size)
	return QUALITY_LATER if in_game and ImageSettings.quality_text(plan["quality"], plan["light"]) != _shown_quality else ""


func _text(text: String, variation := &"") -> Label:
	var l := ImageLook.label(text, variation)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _choice(text: String, taken: bool, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.set_pressed_no_signal(taken)
	b.theme_type_variation = ImageLook.CHOICE_BUTTON
	b.pressed.connect(on_pressed)
	return b


# --- Choix -----------------------------------------------------------------------------

func _choose_way(auto: bool) -> void:
	var c := ImageSettings.chosen(_profile)
	if not auto and c["auto"]: # on part de ce qui est à l'écran
		var keeper := ImageKeeper.of(get_window())
		c["quality"] = VisualSettings.quality()
		c["scale"] = keeper.scale() if keeper != null else 1.0
		c["cap"] = WS.IMAGE_CAP_DEFAULT
	c["auto"] = auto
	_apply(c)


func _choose(key: String, value: Variant) -> void:
	var c := ImageSettings.chosen(_profile)
	c[key] = value
	_apply(c)


func _apply(c: Dictionary) -> void:
	ImageSettings.choose(_profile, c)
	if not in_game:
		ImageSettings.apply_quality(_profile, get_window())
	ImageKeeper.refresh_in(get_window())
	_rebuild()


## Refait le contenu ; le clavier reste sur la même case.
func _rebuild() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var at := Vector2i(-1, -1)
	if focused != null and _box.is_ancestor_of(focused):
		at = Vector2i(focused.get_parent().get_index(), focused.get_index())
	_build()
	if at.x < 0 or at.x >= _box.get_child_count():
		return
	var row := _box.get_child(at.x)
	if at.y < row.get_child_count() and row.get_child(at.y) is Button:
		(row.get_child(at.y) as Button).grab_focus()


func _ask_trial() -> void:
	ImageSettings.again = true
	if in_game:
		_rebuild()
		return
	close()
	await ImageTrial.before_playing(get_parent() as Control)
	open()
