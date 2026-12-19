class_name BagPanel
extends CenterContainer
## Le sac (Tab) : tous les blocs que l'on possède, avec leur nombre. Au survol,
## où les trouver (« se trouve : marais » pour la ressource d'un biome). Un clic
## met le bloc dans la case choisie de la barre (touches 1 à 9 pour changer de
## case, la 9 garde le totem). Tab ou Échap ferme.
##
## Tant que le sac est ouvert, les touches ne vont pas au jeu (il les garde
## toutes) ; la souris est libérée par le HUD.

signal closed

const PANEL_WIDTH := 600.0
const COLUMNS := 5
const ITEM_SIZE := Vector2(104, 84)
const SWATCH_SIZE := Vector2(32, 24)
const SLOT_TAG_COLOR := Color(1.0, 0.85, 0.45)
const MARGIN := 16
const SEPARATION := 8
const ITEM_FONT_SIZE := 13
## Fond opaque : le monde (et les étiquettes des bases) ne doit pas gêner la
## lecture.
const PANEL_COLOR := Color(0.11, 0.12, 0.14)
const PANEL_RADIUS := 8

var inventory: Inventory
var interaction: BlockInteraction
var _box: VBoxContainer
var _target_label: Label
var _panel: PanelContainer
## La grille défile quand l'écran est trop bas pour tous les blocs.
var _scroll: ScrollContainer
var _grid: GridContainer
var _empty_label: Label
var _info: Label
var _clear_button: Button
## Dernier état affiché (pour ne reconstruire la grille que s'il change).
var _shown := ""
## Bloc survolé (-1 : aucun).
var _hovered := -1


func _ready() -> void:
	# Centré dans l'espace au-dessus du nom du bloc et de la barre : choisir une
	# case (1 à 9, clic sur la barre) doit rester visible, sac ouvert.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_top = WS.HUD_MARGIN
	offset_bottom = -WS.BAG_BOTTOM_OFFSET
	# Le fond plein écran laisse passer les clics (sur la barre) ; seul le
	# panneau les garde.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# Le sac grandit jusqu'à sa taille minimale : on suit donc aussi la fenêtre.
	item_rect_changed.connect(_fit_grid)
	get_viewport().size_changed.connect(_fit_grid)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = PANEL_WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(PANEL_RADIUS)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	_panel.add_child(margin)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", SEPARATION)
	margin.add_child(_box)
	var title := Label.new()
	title.text = "Sac"
	title.add_theme_font_size_override("font_size", 22)
	_box.add_child(title)
	_target_label = Label.new()
	_target_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_target_label)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", SEPARATION)
	_grid.add_theme_constant_override("v_separation", SEPARATION)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_grid)
	_box.add_child(_scroll)
	_empty_label = Label.new()
	_empty_label.text = "Ton sac est vide : casse des blocs pour les ramasser."
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_empty_label)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	_clear_button = Button.new()
	_clear_button.focus_mode = Control.FOCUS_NONE
	_clear_button.pressed.connect(func() -> void: interaction.assign_to_selected(Blocks.AIR))
	row.add_child(_clear_button)
	var close := Button.new()
	close.text = "Fermer (Tab)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_bag)
	row.add_child(close)
	_box.add_child(row)


## À appeler une fois : inventaire local et barre du joueur.
func setup(p_inventory: Inventory, p_interaction: BlockInteraction) -> void:
	inventory = p_inventory
	interaction = p_interaction
	inventory.changed.connect(_refresh)
	interaction.hotbar_changed.connect(_refresh)
	interaction.selection_changed.connect(func(_s: int) -> void: _refresh())


func open_bag() -> void:
	visible = true
	_shown = ""
	_refresh()


func close_bag() -> void:
	if visible:
		visible = false
		_hovered = -1
		closed.emit()


## Le sac garde toutes les touches tant qu'il est ouvert : Tab ou Échap le
## ferment, 1 à 9 et la molette choisissent la case de la barre (la molette
## fait défiler la grille si elle est dessus et qu'elle défile) ; les autres
## ne font rien (pas de déplacement, de radeau, de carte… derrière le sac).
func _input(event: InputEvent) -> void:
	if not visible or interaction == null:
		return
	var handled := event is InputEventKey
	if event.is_action_pressed("toggle_bag") or event.is_action_pressed("pause"):
		close_bag()
		handled = true
	elif _wheel_scrolls_grid(event):
		pass # molette sur une grille qui défile : elle la fait défiler
	elif event.is_action_pressed("hotbar_next"):
		interaction.select_slot(interaction.selected_slot + 1)
		handled = true
	elif event.is_action_pressed("hotbar_prev"):
		interaction.select_slot(interaction.selected_slot - 1)
		handled = true
	else:
		for i in WS.HOTBAR_SIZE:
			if event.is_action_pressed("slot_%d" % (i + 1)):
				interaction.select_slot(i)
	if handled:
		get_viewport().set_input_as_handled()


func _wheel_scrolls_grid(event: InputEvent) -> bool:
	return event is InputEventMouseButton and is_grid_scrolling() \
		and _scroll.get_global_rect().has_point(event.position)


## Blocs affichés, dans l'ordre (ceux que l'on possède).
func item_ids() -> Array[int]:
	var out: Array[int] = []
	for id: int in Blocks.PLACEABLE:
		if inventory != null and inventory.get_count(id) > 0:
			out.append(id)
	return out


## Clic sur un bloc du sac : il va dans la case choisie de la barre.
func click_item(id: int) -> bool:
	return interaction.assign_to_selected(id)


## Texte d'information d'un bloc : « Mousse luisante — 3 — se trouve : marais ».
static func info_text(id: int, count: int) -> String:
	var text := "%s — %d" % [Blocks.get_display_name(id), count]
	var biome := Biomes.biome_of_resource(id)
	if biome >= 0:
		text += " — se trouve : %s" % Biomes.get_display_name(biome).to_lower()
	return text


## Montre l'information du bloc `id` comme s'il était survolé (-1 : aucun).
func hover(id: int) -> void:
	_hovered = id
	_update_info()


func _refresh() -> void:
	if not visible or inventory == null or interaction == null:
		return
	var slot := interaction.selected_slot
	var block := interaction.get_selected_block()
	if slot == Hotbar.TOTEM_SLOT:
		_target_label.text = "La case %d garde le totem : choisis une autre case (touches 1 à %d)." \
			% [slot + 1, Hotbar.TOTEM_SLOT]
	else:
		_target_label.text = "Clic sur un bloc : il va dans la case %d de la barre (touches 1 à 9 pour changer de case)." \
			% (slot + 1)
	_clear_button.text = "Vider la case %d" % (slot + 1)
	_clear_button.disabled = slot == Hotbar.TOTEM_SLOT or block == Blocks.AIR
	var key := str([inventory.to_dict(), interaction.hotbar.slots, slot])
	if key != _shown:
		_shown = key
		_rebuild_grid()
	_update_info()


func _rebuild_grid() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free() # pas free() : on peut être appelé depuis un de ses boutons
	var ids := item_ids()
	_empty_label.visible = ids.is_empty()
	for id in ids:
		_grid.add_child(_make_item(id))
	_fit_grid()


## Hauteur de la grille : toute la grille si elle tient au-dessus de la barre,
## sinon ce qui reste (elle défile).
func _fit_grid() -> void:
	if _scroll == null:
		return
	_scroll.custom_minimum_size.y = 0.0
	var others := _panel.get_combined_minimum_size().y
	# Place laissée par les marges (pas `size` : il ne descend pas sous la
	# taille minimale du panneau).
	var height := get_parent_area_size().y - offset_top + offset_bottom
	var room := maxf(height - others, ITEM_SIZE.y)
	_scroll.custom_minimum_size.y = minf(_grid.get_combined_minimum_size().y, room)


## Rectangle du panneau à l'écran (pour les tests).
func get_panel_rect() -> Rect2:
	return _panel.get_global_rect()


## Vrai si la grille défile (trop de blocs pour la hauteur de l'écran).
func is_grid_scrolling() -> bool:
	return _scroll.custom_minimum_size.y < _grid.get_combined_minimum_size().y


func _make_item(id: int) -> Button:
	var count := inventory.get_count(id)
	var button := Button.new()
	button.name = "Item_%s" % Blocks.get_def(id)["key"]
	button.custom_minimum_size = ITEM_SIZE
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = info_text(id, count)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var swatch := ColorRect.new()
	swatch.color = Blocks.swatch_color(id)
	swatch.custom_minimum_size = SWATCH_SIZE
	swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(swatch)
	var name_label := _item_label(Blocks.get_display_name(id))
	box.add_child(name_label)
	var in_bar := interaction.hotbar.slots.find(id)
	var count_label := _item_label(str(count) if in_bar < 0 else "%d — case %d" % [count, in_bar + 1])
	if in_bar >= 0:
		count_label.add_theme_color_override("font_color", SLOT_TAG_COLOR)
	box.add_child(count_label)
	button.add_child(box)
	button.pressed.connect(func() -> void: click_item(id))
	button.mouse_entered.connect(func() -> void: hover(id))
	button.mouse_exited.connect(func() -> void:
		if _hovered == id:
			hover(-1))
	return button


func _item_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", ITEM_FONT_SIZE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _update_info() -> void:
	if _hovered >= 0 and inventory != null:
		_info.text = info_text(_hovered, inventory.get_count(_hovered))
	else:
		_info.text = "Survole un bloc pour savoir où il se trouve."


## Textes affichés (pour les tests).
func get_texts() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_texts(_box, out)
	return out


func _collect_texts(node: Node, out: PackedStringArray) -> void:
	for c in node.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is Label and c.visible:
			out.append(c.text)
		elif c is Button and not c.text.is_empty():
			out.append(c.text)
		_collect_texts(c, out)
