class_name TravelPanel
extends CenterContainer
## « Où aller ? » (jalon 11) : E devant une pierre de passage qui mène à plusieurs lieux
## (PassageBook.at_stone), ou devant une pierre de chemin rallumée si le monde a cette option :
## la relire vient alors en tête. Une ligne par lieu : son nom, chez qui, quel pays, de quel côté. Ceux où
## l'on ne peut pas encore aller viennent après, en texte, avec ce qui manque. Un clic, ou
## les flèches et Entrée ; Échap, ou E encore, ferme. Le HUD la tient à jour
## (Hud._refresh_places) ; choisir n'est qu'une demande au serveur (Player.travel).
##
## Tant qu'elle est ouverte, les touches ne vont pas au jeu ; celles du sac, de la carte, du
## carnet et de la page des touches ouvrent ceux-là à sa place.

signal chosen(place: Dictionary)
## Relire la pierre de chemin, plutôt que partir.
signal read
signal closed

const TITLE := "Où aller ?"
const BY_TEXT := "chez %s"
const SHUT_TEXTS := {
	Passages.Shut.NEVER_SEEN: "vas-y une première fois",
	Passages.Shut.NO_STONE: "pas encore de pierre de passage",
}
const ROW_GAP := 6
const READ := "Read"
## Lignes montrées au moins ; les autres défilent.
const ROWS_LEAST := 3
## Ouverte, ou refaite, à l'instant : ce clic visait autre chose (ms).
const CLICK_GUARD_MS := 350

var _panel: PanelContainer
var _box: VBoxContainer
var _scroll: ScrollContainer
## Ce qui est montré (pour ne reconstruire que si cela change), et depuis quand (ms).
var _shown: Array = []
var _since := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	visible = false
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = BasePanel.PANEL_WIDTH
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", UiStyle.GAP)
	_panel.add_child(_box)
	get_viewport().size_changed.connect(_fit)


## Montre `places`, déjà dans l'ordre (Passages.from_here) et dont l'un au moins est ouvert,
## vus de `eye` ; ou les met à jour : le lieu choisi au clavier le reste. `reading` : les
## mots du bouton qui relit la pierre, "" s'il n'y en a pas.
func open(places: Array[Dictionary], eye: Vector3, reading := "") -> void:
	var rows := places.map(func(place: Dictionary) -> Array: return [place["id"], place["key"], place["name"], place["shut"], note_of(place, eye)])
	rows.append(reading)
	if visible and rows == _shown:
		return
	var held: String = String(get_viewport().gui_get_focus_owner().name) if visible and get_viewport().gui_get_focus_owner() != null else ""
	_shown = rows
	_since = Time.get_ticks_msec()
	visible = true
	MenuPage.clear(_box)
	_box.add_child(UiStroke.title(TITLE, BasePanel.TITLE_STROKE_WIDTH))
	var first: Button = null
	if reading != "":
		first = MenuPage.button(reading, func() -> void: read.emit())
		first.name = READ
		_box.add_child(first)
	var lines: Array[Control] = []
	for i in places.size():
		lines.append(_row(places[i], rows[i][-1]))
	_scroll = MenuPage.scroll(lines, WorldRow.HEIGHT, ROW_GAP)
	_box.add_child(_scroll)
	var close := MenuPage.button(KeyLabels.fill(BasePanel.CLOSE_TEXT), close_panel)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	_box.add_child(close)
	_fit()
	var line := _box.find_child(held, true, false) as Button if not held.is_empty() else null
	if line == null:
		line = first
	MenuPage.focus(line if line != null else lines.filter(func(c: Control) -> bool: return c is Button)[0])


## Ce qu'on dit du lieu `place` sous son nom : « chez Zoé · montagne · au nord-est, à 320
## blocs », ou pourquoi l'on n'y va pas encore.
static func note_of(place: Dictionary, eye: Vector3) -> String:
	var said := PackedStringArray()
	if place["by"] != "":
		said.append(BY_TEXT % place["by"])
	if SHUT_TEXTS.has(place["shut"]):
		said.append(SHUT_TEXTS[place["shut"]])
	else:
		if place.get("region", "") != "":
			said.append(place["region"])
		said.append(Passages.way_text(eye, place["at"]))
	return " · ".join(said)


func _row(place: Dictionary, note: String) -> Control:
	var open_there: bool = place["shut"] == Passages.Shut.NO
	var row: Control = Button.new() if open_there else Control.new()
	row.name = _row_name(place["id"], place["key"])
	row.custom_minimum_size.y = WorldRow.HEIGHT
	row.add_child(WorldRow.two_lines(place["name"], UiStyle.label(note, UiStyle.NOTE_LABEL if open_there else UiStyle.AWAY_LABEL)))
	if open_there:
		row.theme_type_variation = UiStyle.ROW_BUTTON
		(row as Button).pressed.connect(func() -> void: chosen.emit(place))
	return row


## Toutes les lignes si la fenêtre a la place, sinon le plus de lignes entières possible.
func _fit() -> void:
	if not visible:
		return
	var others := _panel.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	MenuPage.fit(_scroll, get_parent_area_size().y - 2.0 * WS.HUD_MARGIN - others, ROWS_LEAST)


func close_panel() -> void:
	if visible:
		visible = false
		closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	MenuPage.notice(event)
	var key := event as InputEventKey
	var click := event as InputEventMouseButton
	if ["toggle_bag", "toggle_map", "toggle_journal", "toggle_keys"].any(func(action: String) -> bool: return event.is_action_pressed(action)):
		return # le HUD ouvre l'autre papier à la place de celui-ci
	if event.is_action_pressed("pause") or event.is_action_pressed("interact"):
		close_panel()
		get_viewport().set_input_as_handled()
	elif key != null and not _steers(key) \
			or click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and Time.get_ticks_msec() - _since < CLICK_GUARD_MS:
		get_viewport().set_input_as_handled()


## Vrai pour les flèches et Entrée ; pas Espace, le saut, qu'on presse par réflexe.
static func _steers(key: InputEventKey) -> bool:
	var code := key.keycode if key.keycode != KEY_NONE else key.physical_keycode
	return code in [KEY_UP, KEY_DOWN, KEY_ENTER, KEY_KP_ENTER]


## Place du papier à l'écran.
func paper_rect() -> Rect2:
	return _panel.get_global_rect()


static func _row_name(id: int, key: String) -> String:
	return ("Place_%d" % id if key == "" else "Stone_" + key).validate_node_name()


## La ligne de la base `id`, ou de la pierre de chemin `key` : un bouton si ce lieu est ouvert,
## sinon du texte ; null : aucune.
func get_row(id: int, key := "") -> Control:
	return _box.find_child(_row_name(id, key), true, false)


## Le bouton qui relit la pierre de chemin ; null : aucun.
func read_button() -> Button:
	return _box.find_child(READ, true, false)


## Textes affichés, de haut en bas (pour les tests).
func get_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for c in _box.find_children("*", "", true, false):
		if c is Label or c is Button and not (c as Button).text.is_empty():
			out.append(c.get("text"))
	return out
