class_name BagPanel
extends CenterContainer
## Le sac (Tab), en deux colonnes.
## - Inventaire : tous les blocs que l'on possède, avec leur nombre. Au survol,
##   où les trouver (« se trouve : marais » pour la ressource d'un biome). Un
##   clic met le bloc dans la case choisie de la barre (touches 1 à 9 pour
##   changer de case, la 9 garde le totem).
## - Fabrication : toutes les recettes (Recipes), chaque ingrédient en
##   « possédé/requis » (vert s'il y en a assez, sinon gris avec le biome où le
##   trouver), « près d'un établi ou d'un totem » s'il en faut un, et les
##   boutons ×1 et ×5. Le serveur fabrique (pas de prédiction ici).
## Tab ou Échap ferme.
##
## Tant que le sac est ouvert, les touches ne vont pas au jeu (il les garde
## toutes, sauf J : le carnet s'ouvre à sa place) ; la souris est libérée par
## le HUD.

signal closed

const COLUMNS := 5
const ITEM_SIZE := Vector2(104, 84)
## Pastilles : carrées en mid-poly (motif du bloc), comme avant le jalon 7
## en style blocs (couleur unie).
const SWATCH_SIZE := Vector2(36, 36)
const SWATCH_SIZE_BLOCKS := Vector2(32, 24)
const SLOT_TAG_COLOR := Color(1.0, 0.85, 0.45)
const MARGIN := 16
const SEPARATION := 8
const ITEM_FONT_SIZE := 13
## Fond opaque : le monde (et les étiquettes des bases) ne doit pas gêner la
## lecture.
const PANEL_COLOR := Color(0.11, 0.12, 0.14)
const PANEL_RADIUS := 8
## Colonne Fabrication.
const CRAFT_WIDTH := 500.0
const TITLE_FONT_SIZE := 22
const HEADER_FONT_SIZE := 17
const RECIPE_FONT_SIZE := 14
const INGREDIENT_FONT_SIZE := 13
const RECIPE_SWATCH_SIZE := Vector2(30, 30)
const RECIPE_SWATCH_SIZE_BLOCKS := Vector2(24, 24)
const RECIPE_BUTTON_WIDTH := 46.0
const RECIPE_PADDING := 6
const RECIPE_SEPARATION := 4
const RECIPE_COLOR := Color(0.16, 0.17, 0.2)
const ENOUGH_COLOR := Color(0.56, 0.85, 0.56)
const MISSING_COLOR := Color(0.6, 0.6, 0.62)
const STATION_COLOR := Color(1.0, 0.72, 0.4)
const STATION_HINT := "près d'un établi ou d'un totem"

var inventory: Inventory
var interaction: BlockInteraction
var _box: VBoxContainer
var _target_label: Label
## Liste des recettes (défile si l'écran est trop bas).
var _recipe_scroll: ScrollContainer
var _recipe_list: VBoxContainer
## Dernier état affiché des recettes, et un établi est-il à portée.
var _shown_recipes := ""
var _station_ok := false
var _station_timer := 0.0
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
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	_box.add_child(title)
	_target_label = Label.new()
	_target_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_target_label)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", MARGIN)
	_box.add_child(columns)
	# Colonne Inventaire.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", SEPARATION)
	columns.add_child(left)
	columns.add_child(VSeparator.new())
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", SEPARATION)
	_grid.add_theme_constant_override("v_separation", SEPARATION)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_grid)
	# La grille garde sa largeur même vide (les deux colonnes ne bougent pas).
	_scroll.custom_minimum_size.x = COLUMNS * ITEM_SIZE.x + (COLUMNS - 1) * SEPARATION
	left.add_child(_scroll)
	_empty_label = Label.new()
	_empty_label.text = "Ton sac est vide : casse des blocs pour les ramasser."
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_empty_label)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_info)
	# Colonne Fabrication.
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", SEPARATION)
	right.custom_minimum_size.x = CRAFT_WIDTH
	columns.add_child(right)
	var craft_title := Label.new()
	craft_title.text = "Fabrication"
	craft_title.add_theme_font_size_override("font_size", HEADER_FONT_SIZE)
	right.add_child(craft_title)
	_recipe_list = VBoxContainer.new()
	_recipe_list.add_theme_constant_override("separation", RECIPE_SEPARATION)
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_scroll = ScrollContainer.new()
	_recipe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_recipe_scroll.add_child(_recipe_list)
	right.add_child(_recipe_scroll)
	# Les ingrédients passent à la ligne une fois la largeur connue : la liste
	# grandit après coup, on recalcule alors la place.
	_recipe_list.minimum_size_changed.connect(_fit_grid, CONNECT_DEFERRED)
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
	_shown_recipes = ""
	_station_ok = _check_station()
	_station_timer = WS.CRAFT_STATION_CHECK_INTERVAL
	_refresh()


## Sac ouvert : un établi peut apparaître ou disparaître (posé ou cassé par un
## autre joueur) ; on le vérifie régulièrement.
func _process(delta: float) -> void:
	if not visible:
		return
	_station_timer -= delta
	if _station_timer > 0.0:
		return
	_station_timer = WS.CRAFT_STATION_CHECK_INTERVAL
	var ok := _check_station()
	if ok != _station_ok:
		_station_ok = ok
		_refresh()


func _check_station() -> bool:
	return interaction != null and interaction.player != null and interaction.player.is_near_craft_station()


func close_bag() -> void:
	if visible:
		visible = false
		_hovered = -1
		closed.emit()


## Le sac garde toutes les touches tant qu'il est ouvert : Tab ou Échap le
## ferment, 1 à 9 et la molette choisissent la case de la barre (la molette
## fait défiler la grille ou les recettes si elle est dessus et qu'elles
## défilent) ; les autres ne font rien (pas de déplacement, de radeau, de
## carte… derrière le sac).
func _input(event: InputEvent) -> void:
	if not visible or interaction == null:
		return
	if event.is_action_pressed("toggle_journal"):
		close_bag() # J passe au HUD, qui ouvre le carnet à la place du sac
		return
	var handled := event is InputEventKey
	if event.is_action_pressed("toggle_bag") or event.is_action_pressed("pause"):
		close_bag()
		handled = true
	elif _wheel_scrolls_grid(event):
		pass # molette sur une liste qui défile : elle la fait défiler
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


## Molette sur la grille ou sur la liste des recettes, quand elle défile.
func _wheel_scrolls_grid(event: InputEvent) -> bool:
	if not event is InputEventMouseButton:
		return false
	return (is_grid_scrolling() and _scroll.get_global_rect().has_point(event.position)) \
		or (is_recipe_list_scrolling() and _recipe_scroll.get_global_rect().has_point(event.position))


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
	var key := str([inventory.to_network(), interaction.hotbar.slots, slot])
	if key != _shown:
		_shown = key
		_rebuild_grid()
	var recipes_key := str([inventory.to_network(), _station_ok])
	if recipes_key != _shown_recipes:
		_shown_recipes = recipes_key
		_rebuild_recipes()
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


## Hauteur de la grille et de la liste des recettes : tout si elles tiennent
## au-dessus de la barre, sinon ce qui reste (elles défilent).
func _fit_grid() -> void:
	if _scroll == null:
		return
	_scroll.custom_minimum_size.y = 0.0
	_recipe_scroll.custom_minimum_size.y = 0.0
	var others := _panel.get_combined_minimum_size().y
	# Place laissée par les marges (pas `size` : il ne descend pas sous la
	# taille minimale du panneau).
	var height := get_parent_area_size().y - offset_top + offset_bottom
	var room := maxf(height - others, ITEM_SIZE.y)
	_scroll.custom_minimum_size.y = minf(_grid.get_combined_minimum_size().y, room)
	_recipe_scroll.custom_minimum_size.y = minf(_recipe_list.get_combined_minimum_size().y, room)


## Rectangle du panneau à l'écran (pour les tests).
func get_panel_rect() -> Rect2:
	return _panel.get_global_rect()


## Vrai si la grille défile (trop de blocs pour la hauteur de l'écran).
func is_grid_scrolling() -> bool:
	return _scroll.custom_minimum_size.y < _grid.get_combined_minimum_size().y


## Vrai si la liste des recettes défile.
func is_recipe_list_scrolling() -> bool:
	return _recipe_scroll.custom_minimum_size.y < _recipe_list.get_combined_minimum_size().y


# --- Fabrication ---------------------------------------------------------------------

## Demande au serveur de fabriquer `times` fois la recette `key`.
func craft(key: String, times: int) -> void:
	if interaction != null and interaction.player != null:
		interaction.player.craft(key, times)


## Vrai si un établi ou un totem était à portée au dernier relevé.
func is_station_ok() -> bool:
	return _station_ok


## Texte d'un ingrédient : « Mousse luisante 0/1 (marais) » s'il en manque
## (avec le biome où le trouver), « Planches 2/1 » sinon.
static func ingredient_text(id: int, have: int, need: int) -> String:
	var text := "%s %d/%d" % [Blocks.get_display_name(id), have, need]
	var biome := Biomes.biome_of_resource(id)
	if have < need and biome >= 0:
		text += " (%s)" % Biomes.get_display_name(biome).to_lower()
	return text


func _rebuild_recipes() -> void:
	for c in _recipe_list.get_children():
		_recipe_list.remove_child(c)
		c.queue_free() # pas free() : on peut être appelé depuis un de ses boutons
	for r: Dictionary in Recipes.LIST:
		_recipe_list.add_child(_make_recipe(r))
	_fit_grid()


func _make_recipe(r: Dictionary) -> PanelContainer:
	var row := PanelContainer.new()
	row.name = "Recipe_%s" % r["key"]
	var style := StyleBoxFlat.new()
	style.bg_color = RECIPE_COLOR
	style.set_corner_radius_all(PANEL_RADIUS)
	style.set_content_margin_all(RECIPE_PADDING)
	row.add_theme_stylebox_override("panel", style)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", SEPARATION)
	row.add_child(line)
	var swatch := BlockSwatch.create(r["out"], recipe_swatch_size(VisualSettings.midpoly()))
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(swatch)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	line.add_child(text)
	# Titre, et à côté (la ligne ne grandit pas) la mention de l'établi qui manque.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", SEPARATION)
	text.add_child(head)
	var title := Label.new()
	title.text = "%s ×%d" % [Recipes.get_display_name(r), r["n"]]
	title.add_theme_font_size_override("font_size", RECIPE_FONT_SIZE)
	head.add_child(title)
	if r["station"] and not _station_ok:
		var hint := _small_label(STATION_HINT, STATION_COLOR)
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(hint)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", SEPARATION)
	text.add_child(flow)
	var ingredients: Dictionary = r["in"]
	for id: int in ingredients:
		var have := inventory.get_count(id)
		var need: int = ingredients[id]
		var label := _small_label(ingredient_text(id, have, need), ENOUGH_COLOR if have >= need else MISSING_COLOR)
		label.name = "Ingredient_%s" % Blocks.get_def(id)["key"]
		flow.add_child(label)
	for times: int in [1, WS.CRAFT_BATCH_BUTTON]:
		var button := Button.new()
		button.name = "Craft_%d" % times
		button.text = "×%d" % times
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.x = RECIPE_BUTTON_WIDTH
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var refusal := Recipes.refusal(inventory, r, times, _station_ok)
		button.disabled = not refusal.is_empty()
		# Infobulle : ce que l'on obtient, ou pourquoi c'est impossible.
		button.tooltip_text = "Fabriquer %d %s" % [r["n"] * times, Recipes.get_display_name(r)] \
			if refusal.is_empty() else "Impossible : %s" % refusal
		var key: String = r["key"]
		button.pressed.connect(func() -> void: craft(key, times))
		line.add_child(button)
	return row


func _small_label(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", INGREDIENT_FONT_SIZE)
	l.add_theme_color_override("font_color", color)
	return l


## Ligne d'une recette (pour les tests et les captures), ou null.
func get_recipe_row(key: String) -> PanelContainer:
	for c in _recipe_list.get_children():
		if c.name == "Recipe_%s" % key and not c.is_queued_for_deletion():
			return c
	return null


## Textes d'une recette affichée (titre, ingrédients, mention de l'établi).
func get_recipe_texts(key: String) -> PackedStringArray:
	var out := PackedStringArray()
	var row := get_recipe_row(key)
	if row != null:
		_collect_texts(row, out)
	return out


## Bouton « ×times » d'une recette affichée, ou null.
func get_recipe_button(key: String, times: int) -> Button:
	var row := get_recipe_row(key)
	return null if row == null else row.find_child("Craft_%d" % times, true, false)


## Couleur du texte d'un ingrédient affiché (vert : assez ; gris : il en manque).
func get_ingredient_color(key: String, id: int) -> Color:
	var row := get_recipe_row(key)
	if row == null:
		return Color.TRANSPARENT
	var label: Label = row.find_child("Ingredient_%s" % Blocks.get_def(id)["key"], true, false)
	return Color.TRANSPARENT if label == null else label.get_theme_color("font_color")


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
	var swatch := BlockSwatch.create(id, swatch_size(VisualSettings.midpoly()))
	swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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


## Taille de la pastille d'un bloc du sac selon le style.
static func swatch_size(midpoly: bool) -> Vector2:
	return SWATCH_SIZE if midpoly else SWATCH_SIZE_BLOCKS


## Taille de la pastille d'une recette selon le style.
static func recipe_swatch_size(midpoly: bool) -> Vector2:
	return RECIPE_SWATCH_SIZE if midpoly else RECIPE_SWATCH_SIZE_BLOCKS
