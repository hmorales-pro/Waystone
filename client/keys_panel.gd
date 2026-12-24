class_name KeysPanel
extends Control
## La page des touches (« Touches ») : toutes les touches du jeu, rangées par
## usage, avec les dessins de l'aide sous le viseur (InputGlyph). Ouverte par
## sa touche, par la pause et par le menu principal ; sa touche ou Échap ferme.
##
## Toute action de l'InputMap (hors « ui_ ») a sa ligne dans GROUPS (testé) :
## une touche nouvelle s'y ajoute. Les touches s'y écrivent par leur action,
## jamais en dur. Une touche sans effet dans ce monde (vol libre, manger)
## n'est pas montrée ; au menu, où aucun monde n'est ouvert, la ligne dit dans
## quels mondes elle sert.
##
## Tant qu'elle est ouverte, elle garde les touches et les clics (comme le
## carnet) ; en jeu, le sac, la carte et le carnet s'ouvrent à sa place.
## « Revoir l'aide » remet l'aide sous le viseur (GestureLessons).

signal closed

## Ce que demande une ligne (« needs »), et le préréglage qui le permet.
const NEEDS_FLIGHT := "flight"
const NEEDS_APPETITE := "appetite"
const NEEDS_BEASTS := "beasts"
const NEEDS_PRESET := {NEEDS_FLIGHT: WS.RULES_BALADE, NEEDS_APPETITE: WS.RULES_VOYAGE}
## Groupes, dans l'ordre, par colonne. Ligne : « keys » (rangée d'InputGlyph.row),
## « text » ; « also » : actions que la ligne dit sans les dessiner (les cases 2
## à 8 entre 1 et 9) ; « needs » : seulement là où elle sert.
const GROUPS: Array[Array] = [
	[
		{"title": "Prendre et poser", "rows": [
			{"keys": ["break_block"], "text": "prendre le bloc visé"},
			{"keys": ["place_block"], "text": "poser le bloc de la case choisie"},
			{"keys": ["break_block", "ou", "place_block"], "text": "garder appuyé : en prendre, en poser plusieurs"},
			{"keys": ["slot_1", "à", "slot_9", "ou", "hotbar_next"], "text": "choisir la case, en bas de l'écran",
				"also": ["slot_2", "slot_3", "slot_4", "slot_5", "slot_6", "slot_7", "slot_8", "hotbar_prev"]},
		]},
		{"title": "Se déplacer", "rows": [
			{"keys": ["move_forward", "move_left", "move_back", "move_right"], "text": "marcher, nager, mener le radeau"},
			{"keys": [InputGlyph.LOOK], "text": "regarder, viser"},
			{"keys": ["jump"], "text": "sauter ; dans l'eau, remonter"},
			{"keys": ["sprint"], "text": "courir"},
			{"keys": ["toggle_fly"], "text": "voler, se poser", "needs": NEEDS_FLIGHT},
			{"keys": ["jump", "descend"], "text": "en vol : monter, descendre", "needs": NEEDS_FLIGHT},
		]},
		{"title": "Mode photo", "rows": [
			{"keys": ["photo_mode"], "text": "entrer, sortir"},
			{"keys": ["photo_capture", "ou", "break_block"], "text": "faire la photo"},
			{"keys": ["move_forward", "move_left", "move_back", "move_right"], "text": "déplacer la caméra"},
			{"keys": ["jump", "descend"], "text": "monter, descendre la caméra"},
			{"keys": ["hotbar_next"], "text": "voir de plus près, de plus loin"},
			{"keys": ["photo_names"], "text": "montrer ou non les pseudos"},
		]},
	],
	[
		{"title": "Sac, carte et carnet", "rows": [
			{"keys": ["toggle_bag"], "text": "sac : voir tous ses blocs, en mettre un dans la case choisie, fabriquer"},
			{"keys": ["toggle_map"], "text": "carte"},
			{"keys": ["toggle_journal"], "text": "carnet de route"},
			{"keys": ["eat"], "text": "manger", "needs": NEEDS_APPETITE},
		]},
		{"title": "Bêtes, bases et radeau", "rows": [
			{"keys": ["interact"], "text": "agir sur la bête, la pierre, le totem ou le lit visé ; mener un radeau, ou le laisser"},
			{"keys": ["break_block"], "text": "sur une bête : la faire fuir", "needs": NEEDS_BEASTS},
			{"keys": ["summon_raft"], "text": "appeler son radeau sur l'eau visée"},
			{"keys": ["go_home"], "text": "rentrer chez soi : sa base, ou sa couchette à bord"},
		]},
		{"title": "Vue, émotes et pause", "rows": [
			{"keys": ["toggle_view"], "text": "se voir de dos, ou par ses yeux"},
			{"keys": ["emote_menu"], "text": "émotes : garder appuyé, choisir, relâcher"},
			{"keys": ["pause"], "text": "pause ; fermer ce qui est ouvert"},
			{"keys": ["toggle_keys"], "text": "cette page"},
			{"keys": ["toggle_debug"], "text": "infos techniques", "mac": "infos techniques (avec la touche fn)"},
		]},
	],
]
const TITLE := "Touches"
## Une ligne de plus sur Mac. Le clic droit d'un pavé tactile : deux doigts
## (réglage d'usine de macOS), ou ctrl + clic (Godot en fait un clic droit) ;
## glisser deux doigts n'y tourne pas la molette.
const MAC_NOTE := "Pavé tactile : {place_block} à deux doigts (ou ctrl + clic) ; choisir une case avec {slot_1} à {slot_9}."
const REVIEW_TEXT := "Revoir l'aide"
const REVIEWED_TEXT := "Aide remise sous le viseur"
const CLOSE_TEXT := "Fermer ({pause})"

const BACKDROP_COLOR := Color(0, 0, 0, 0.45)
const PANEL_COLOR := Color(0.11, 0.12, 0.14)
const PANEL_RADIUS := 8
const HEADING_COLOR := Color(1.0, 0.85, 0.45)
const TEXT_COLOR := Color(0.92, 0.92, 0.92)
const NOTE_COLOR := Color(0.72, 0.74, 0.78)
const SCREEN_MARGIN := 12.0
const MARGIN := 18
const WIDTH := 1040.0
const COLUMN_GAP := 32
const GROUP_GAP := 8
const ROW_GAP := 3
const KEYS_GAP := 10
const KEYS_WIDTH := 130.0
const GLYPH_HEIGHT := 23.0
const TITLE_FONT_SIZE := 22
const HEADING_FONT_SIZE := 17
const FONT_SIZE := 15

## Règles du monde ouvert ; null au menu.
var rules: WorldRules
var lessons: GestureLessons
## En jeu, sac, carte et carnet s'ouvrent à la place de la page.
var in_game := false
## Système (OS.get_name()) ; réglable pour les tests et les captures.
var os_name := OS.get_name()
var _panel: PanelContainer
var _box: VBoxContainer
var _review_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var backdrop := ColorRect.new()
	backdrop.color = BACKDROP_COLOR
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(PANEL_RADIUS)
	style.set_content_margin_all(MARGIN)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	resized.connect(_fit)


## Ouvre la page pour le monde de règles `p_rules` (null : au menu).
func open(p_rules: WorldRules, p_lessons: GestureLessons) -> void:
	rules = p_rules
	in_game = p_rules != null
	lessons = p_lessons
	KeyLabels.forget() # disposition du clavier relue à chaque ouverture
	_build()
	visible = true
	_fit()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


## Lignes montrées dans ce monde : [{"title", "rows": [{"keys", "text", …}]}]
## par colonne, textes prêts à afficher.
func shown_groups() -> Array[Array]:
	var out: Array[Array] = []
	for column in GROUPS:
		var groups: Array = []
		for group: Dictionary in column:
			var rows: Array = []
			for r: Dictionary in group["rows"]:
				if _is_useful(r):
					rows.append({"keys": r["keys"], "also": r.get("also", []), "text": _text_of(r)})
			if not rows.is_empty():
				groups.append({"title": group["title"], "rows": rows})
		out.append(groups)
	return out


func _is_useful(r: Dictionary) -> bool:
	if rules == null:
		return true
	match r.get("needs", ""):
		NEEDS_FLIGHT:
			return rules.free_flight()
		NEEDS_APPETITE:
			return rules.appetite_enabled()
		NEEDS_BEASTS:
			return rules.animals_enabled()
	return true


func _text_of(r: Dictionary) -> String:
	var text: String = r["mac"] if is_mac() and r.has("mac") else r["text"]
	if rules == null and NEEDS_PRESET.has(r.get("needs", "")):
		text += " (en %s)" % WorldRules.DISPLAY_NAMES[NEEDS_PRESET[r["needs"]]]
	return text


func is_mac() -> bool:
	return os_name == "macOS"


## Toutes les actions dont GROUPS parle (tests : aucune touche oubliée).
static func covered_actions() -> PackedStringArray:
	var out := PackedStringArray()
	for column in GROUPS:
		for group: Dictionary in column:
			for r: Dictionary in group["rows"]:
				for entry: String in r["keys"] + r.get("also", []):
					if InputMap.has_action(entry) and not out.has(entry):
						out.append(entry)
	return out


func _build() -> void:
	if _box != null:
		_panel.remove_child(_box)
		_box.queue_free()
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", GROUP_GAP)
	_panel.add_child(_box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", COLUMN_GAP)
	_box.add_child(header)
	var title := _label(TITLE, TITLE_FONT_SIZE, TEXT_COLOR)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(title)
	if is_mac():
		var note := _label(KeyLabels.fill(MAC_NOTE), FONT_SIZE, NOTE_COLOR)
		note.name = "MacNote"
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(note)
	var scroll := ScrollContainer.new() # ne défile que dans une très petite fenêtre
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(scroll)
	var columns := HBoxContainer.new()
	columns.name = "Columns"
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", COLUMN_GAP)
	scroll.add_child(columns)
	for groups in shown_groups():
		columns.add_child(_column(groups))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", GROUP_GAP)
	_box.add_child(footer)
	_review_button = _button(REVIEW_TEXT, _review)
	_review_button.disabled = lessons == null or lessons.untouched()
	footer.add_child(_review_button)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(gap)
	footer.add_child(_button(KeyLabels.fill(CLOSE_TEXT), close))


func _column(groups: Array) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.0
	column.add_theme_constant_override("separation", GROUP_GAP)
	for group: Dictionary in groups:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", ROW_GAP)
		box.add_child(_label(group["title"], HEADING_FONT_SIZE, HEADING_COLOR))
		for r: Dictionary in group["rows"]:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", KEYS_GAP)
			var keys := InputGlyph.row(r["keys"], GLYPH_HEIGHT, FONT_SIZE)
			keys.custom_minimum_size.x = KEYS_WIDTH
			line.add_child(keys)
			var text := _label(r["text"], FONT_SIZE, TEXT_COLOR)
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(text)
			box.add_child(line)
		column.add_child(box)
	return column


## « Revoir l'aide » : les gestes de base reviennent sous le viseur.
func _review() -> void:
	lessons.reset()
	_review_button.text = REVIEWED_TEXT
	_review_button.disabled = true


## Au centre, aussi haute que son contenu, sans sortir de l'écran.
func _fit() -> void:
	if not visible or _box == null:
		return
	var scroll: ScrollContainer = _box.get_node("Scroll")
	var columns: Control = scroll.get_node("Columns")
	var room := size - Vector2.ONE * 2.0 * SCREEN_MARGIN
	var width := minf(WIDTH, room.x)
	# Les textes à la ligne ne donnent leur hauteur qu'une fois leur largeur
	# connue : la page se place, puis se replace à l'image suivante.
	_panel.modulate.a = 0.0
	scroll.custom_minimum_size.y = 0.0
	_panel.size = Vector2(width, 0.0)
	await get_tree().process_frame
	if not is_instance_valid(scroll) or not visible:
		return
	var wanted := columns.get_combined_minimum_size().y
	var others := _panel.get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(wanted, room.y - others)
	_panel.size = Vector2(width, 0.0)
	_panel.position = ((size - _panel.size) * 0.5).floor()
	_panel.modulate.a = 1.0


## Vrai si toutes les lignes tiennent à l'écran sans défiler.
func fits() -> bool:
	var scroll: ScrollContainer = _box.get_node("Scroll")
	var columns: Control = scroll.get_node("Columns")
	return columns.size.y <= scroll.size.y + 0.5 and get_global_rect().encloses(_panel.get_global_rect())


static func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func _button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_pressed)
	return b


## Garde toutes les touches tant qu'elle est ouverte.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if in_game and (event.is_action_pressed("toggle_bag") or event.is_action_pressed("toggle_map")
			or event.is_action_pressed("toggle_journal")):
		close() # la touche passe au HUD, qui ouvre le sac, la carte ou le carnet
		return
	if event.is_action_pressed("toggle_keys") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
