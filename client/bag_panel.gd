class_name BagPanel
extends CenterContainer
## Le sac (Tab), en deux colonnes.
## - Inventaire : tous les blocs que l'on possède, avec leur nombre. Au survol,
##   d'où ils viennent (« se trouve : marais » pour la ressource d'un biome, sinon ce
##   qu'en dit le carnet), écrit en bas : jamais une bulle sur la case d'à côté. Un
##   clic met le bloc à la place choisie de la barre (touches 1 à 9 pour en
##   changer, la 9 garde le totem). Dessous, ce qui n'est pas un bloc
##   (Items, jalon 10) : « Provisions et trouvailles » (avec un bouton « Manger »
##   sur la nourriture là où l'appétit compte), puis « Outils » ; chaque section
##   seulement si elle a quelque chose. Ce qui se tient en main (Items.goes_in_bar)
##   va dans la barre d'un clic, comme un bloc ; une matière, non.
## - Fabrication : toutes les recettes (Recipes), chaque ingrédient en
##   « possédé/requis » (gras s'il y en a assez, sinon pâle avec où le
##   trouver), ce qu'elle attend (« une fois la Pierre-Mère embrasée ») ou le poste qui
##   manque (« près d'un feu de camp »), et ce qui se peut
##   faire : « Faire », « 5 fois ». En tête, celle que la piste demande et celles qui se
##   peuvent ; puis celles des postes à portée, le feu avant l'établi (recipe_order).
##   Le serveur fabrique (pas de prédiction ici).
## Tab ou Échap ferme. En bas, l'information de ce qu'on survole, sinon la dernière
## nouvelle (`news`) : les messages ne passent pas devant le sac.
##
## Tant que le sac est ouvert, les touches ne vont pas au jeu (il les garde
## toutes, sauf J et T : le carnet ou la page des touches s'ouvre à sa place) ;
## la souris est libérée par le HUD.

signal closed

## Blocs par ligne : le sac reste petit tant qu'il porte peu de choses ; un de plus
## au-delà de COLUMNS_FEW blocs, ou avec des provisions, si la fenêtre est assez large
## (tous les blocs tiennent alors sans défiler en 1280 × 720).
const COLUMNS := 4
const COLUMNS_WIDE := 5
const COLUMNS_FEW := 12
const ITEM_SIZE := Vector2(104, 78)
const SWATCH_SIZE := Vector2(40, 40)
## Entre les deux colonnes, et de chaque côté de leur trait.
const COLUMN_GAP := 14
const SEPARATION := 8
const TITLE_STROKE_WIDTH := 64.0
const ITEM_FONT_SIZE := 15
## Un nom trop long pour sa case s'écrit plus petit, jusque-là.
const ITEM_FONT_SIZE_MIN := 12
## Colonne Fabrication.
const CRAFT_WIDTH := 400.0
## La liste des recettes défile au-delà de cette hauteur (px), ou de celle des blocs.
const CRAFT_HEIGHT := 340.0
const RECIPE_SWATCH_SIZE := Vector2(38, 38)
const CRAFT_ONCE := "Faire"
const CRAFT_BATCH := "%d fois"
const OWNED_TEXT := "tu l'as déjà"
const RECIPE_SEPARATION := 5
## Un ingrédient plus long que ça passe à la ligne : la colonne, sans l'icône, les
## marges de la ligne ni la barre de défilement (s'il en manque, il n'y a pas de bouton).
const INGREDIENT_WIDTH := CRAFT_WIDTH - RECIPE_SWATCH_SIZE.x - SEPARATION - 4.0 * UiStyle.ROW_MARGIN
const ENOUGH_COLOR := UiStyle.MOSS_INK
const MISSING_COLOR := UiStyle.INK_SOFT
## Sections des objets qui ne sont pas des blocs : cases plus basses (icône,
## nom, nombre), deux par ligne.
const PROVISIONS_TITLE := "Provisions et trouvailles"
const TOOLS_TITLE := "Outils"
## Ce qui se porte sur soi : un clic la met, un autre l'ôte ; où elle est, selon sa place.
const WORN_TITLE := "Sur moi"
const WORN_AT := {WS.EQUIP_BELT: "à la ceinture", WS.EQUIP_FEET: "aux pieds"}
const WORN_AWAY := "dans le sac"
const BOOTS_TEXT := "Monter les marches sans sauter"
const PROVISION_COLUMNS := 2
const PROVISION_HEIGHT := 46.0
const PROVISION_ICON_SIZE := Vector2(34, 34)
## Sous les provisions, dans un monde sans appétit.
const NO_HUNGER_NOTE := "Dans ce monde, on n'a pas besoin de manger. Les bêtes, elles, aiment bien."
## Sous les outils : les avoir suffit, en main ou pas.
const TOOLS_NOTE := "Un outil sert de lui-même, même au fond du sac, et ne s'use pas."
## Ce que fait un outil, d'après son effet (Items, « tool ») : après les blocs
## de sa famille (« Hache — tronc : ce qui est au-dessus vient aussi »).
const TOOL_EFFECT_TEXTS := {
	WS.TOOL_EFFECT_COLUMN: "ce qui est au-dessus vient aussi",
	WS.TOOL_EFFECT_BEHIND: "ce qui est derrière vient aussi",
}
## En tête du sac (la place choisie est soulignée dans la barre, dessous), et en bas.
const TARGET_TEXT := "Clique sur ce que tu veux avoir sous la main."
const TARGET_TOTEM_TEXT := "Cette place garde le totem : choisis-en une autre, en bas."
const HOVER_TEXT := "Survole un bloc pour savoir d'où il vient."
## Lignes gardées pour ce texte : rien ne bouge sous la souris quand il en prend deux.
const INFO_LINES := 2
## Les deux lignes se serrent : la police de secours, plus haute, les écarte de trop, et un
## sac plein tient tout juste sans défiler en 1280 × 720.
const INFO_SPACING := -6
## Bouton de la nourriture, dans un monde où l'appétit compte, et son infobulle.
const EAT_TEXT := "Manger"
const EAT_TOOLTIP_ONE := "Rend 1 cran d'appétit"
const EAT_TOOLTIP := "Rend %d crans d'appétit"

var inventory: Inventory
var interaction: BlockInteraction
## Règles du monde (Hud.set_rules) : avec appétit, la nourriture se mange d'ici
## (bouton) ; sans, une note le dit.
var rules := WorldRules.new()
## Pierres de chemin du monde (Hud.waystones), que des recettes attendent ; null : inconnues.
var waystones: Waystones
## Recette que la piste du moment demande (Hud.open_bag), "" s'il n'y en a pas.
var wanted := ""
## Dernier message du jeu (Hud._update_notices), "" s'il n'y en a pas.
var news := "":
	set(v):
		if v != news:
			news = v
			_update_info()
## Place laissée sous le sac (px depuis le bas de l'écran) : le nom du bloc et la
## barre, et les jauges du corps quand le monde en a (Hud._place_gauges).
var bottom: float = WS.BAG_BOTTOM_OFFSET:
	set(v):
		if is_equal_approx(v, bottom):
			return
		bottom = v
		offset_bottom = -bottom
		_fit_grid()
var _box: VBoxContainer
var _target_label: Label
## Liste des recettes (défile si l'écran est trop bas).
var _recipe_scroll: ScrollContainer
var _recipe_list: VBoxContainer
## Dernier état affiché des recettes, et postes à portée (clé de
## Recipes.STATIONS -> vrai ou faux).
var _shown_recipes := ""
## Recettes en tête de la liste (clés), depuis l'ouverture du sac : la voulue, puis
## celles qui se peuvent. Une de plus s'y met à la suite, aucune n'en sort : ce qu'on
## vient de cliquer reste sous la souris.
var _first: Array[String] = []
var _stations := {}
var _needs: Array = [] # où en est ce qu'attend chaque recette (need_of)
var _station_timer := 0.0
var _panel: PanelContainer
## Blocs, provisions et outils : la colonne défile quand l'écran est trop bas
## pour tout montrer.
var _scroll: ScrollContainer
var _content: VBoxContainer
var _grid: GridContainer
var _items_box: VBoxContainer
var _empty_label: Label
var _info: Label
var _clear_button: Button
## Dernier état affiché (pour ne reconstruire la grille que s'il change).
var _shown := ""
## Bloc (id) ou objet (clé) survolé, null si aucun.
var _hovered: Variant = null


func _ready() -> void:
	theme = UiStyle.theme()
	# Centré dans l'espace au-dessus du nom du bloc et de la barre : choisir une
	# case (1 à 9, clic sur la barre) doit rester visible, sac ouvert.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_top = WS.HUD_MARGIN
	offset_bottom = -bottom
	# Le fond plein écran laisse passer les clics (sur la barre) ; seul le
	# panneau les garde.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# Le sac grandit jusqu'à sa taille minimale : on suit donc aussi la fenêtre.
	item_rect_changed.connect(_fit_grid)
	get_viewport().size_changed.connect(_fit_grid)
	_panel = PanelContainer.new()
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", SEPARATION)
	_panel.add_child(_box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiStyle.PANEL_MARGIN)
	_box.add_child(head)
	head.add_child(UiStroke.title("Sac", TITLE_STROKE_WIDTH))
	_target_label = UiStyle.label("", UiStyle.SOFT_LABEL)
	_target_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_target_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_target_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_target_label)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", COLUMN_GAP)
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
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", SEPARATION)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)
	_content.add_child(_grid)
	_items_box = VBoxContainer.new()
	_items_box.add_theme_constant_override("separation", SEPARATION)
	_content.add_child(_items_box)
	# La grille garde sa largeur même vide (les deux colonnes ne bougent pas).
	_scroll.custom_minimum_size.x = grid_width(COLUMNS)
	left.add_child(_scroll)
	_empty_label = Label.new()
	_empty_label.text = KeyLabels.fill("Ton sac est vide : vise un bloc, {break_block} pour le prendre.")
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_empty_label)
	# Colonne Fabrication.
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", SEPARATION)
	right.custom_minimum_size.x = CRAFT_WIDTH
	columns.add_child(right)
	right.add_child(UiStyle.label("Fabrication", UiStyle.HEADING_LABEL))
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
	row.add_theme_constant_override("separation", SEPARATION)
	_info = UiStyle.label("", UiStyle.SOFT_LABEL)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_info.max_lines_visible = INFO_LINES
	_info.add_theme_constant_override("line_spacing", INFO_SPACING)
	row.add_child(_info)
	_clear_button = Button.new()
	_clear_button.theme_type_variation = UiStyle.QUIET_BUTTON
	_clear_button.focus_mode = Control.FOCUS_NONE
	_clear_button.pressed.connect(func() -> void: interaction.assign_to_selected(Blocks.AIR))
	row.add_child(_clear_button)
	var close := Button.new()
	close.text = "Fermer (Tab)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_bag)
	row.add_child(close)
	_box.add_child(row)
	# Une fois là : la hauteur d'une ligne est celle du thème.
	_info.custom_minimum_size.y = info_height(_info)


## Place de INFO_LINES lignes de `label`, ce que prend le texte le plus long : rien ne
## bouge sous la souris.
static func info_height(label: Label) -> float:
	return INFO_LINES * label.get_line_height() + (INFO_LINES - 1) * label.get_theme_constant("line_spacing") \
		+ label.get_theme_stylebox("normal").get_minimum_size().y


## À appeler une fois : inventaire local et barre du joueur.
func setup(p_inventory: Inventory, p_interaction: BlockInteraction) -> void:
	inventory = p_inventory
	interaction = p_interaction
	inventory.changed.connect(_refresh)
	interaction.hotbar_changed.connect(_refresh)
	interaction.player.worn_changed.connect(_refresh)
	interaction.selection_changed.connect(func(_s: int) -> void: _refresh())


func open_bag() -> void:
	visible = true
	_shown = ""
	_shown_recipes = ""
	_first.clear()
	_stations = _check_stations()
	_needs = Recipes.LIST.map(need_of)
	_station_timer = WS.CRAFT_STATION_CHECK_INTERVAL
	_scroll.scroll_vertical = 0
	_recipe_scroll.scroll_vertical = 0
	_refresh()


## Sac ouvert : un poste (établi, feu de camp) peut apparaître ou disparaître
## (posé ou cassé par un autre joueur), et la Pierre-Mère s'embraser ; on le vérifie
## régulièrement.
func _process(delta: float) -> void:
	if not visible:
		return
	_station_timer -= delta
	if _station_timer > 0.0:
		return
	_station_timer = WS.CRAFT_STATION_CHECK_INTERVAL
	var now := _check_stations()
	var needs := Recipes.LIST.map(need_of)
	if now != _stations or needs != _needs:
		_stations = now
		_needs = needs
		_first.clear()
		_refresh()


func _check_stations() -> Dictionary:
	var out := {}
	for station: String in Recipes.STATIONS:
		out[station] = interaction != null and interaction.player != null \
			and interaction.player.is_near_craft_station(station)
	return out


func close_bag() -> void:
	if visible:
		visible = false
		_hovered = null
		closed.emit()


## Le sac garde toutes les touches tant qu'il est ouvert : Tab ou Échap le
## ferment, 1 à 9 et la molette choisissent la case de la barre (la molette
## fait défiler la grille ou les recettes si elle est dessus et qu'elles
## défilent) ; les autres ne font rien (pas de déplacement, de radeau, de
## carte… derrière le sac).
func _input(event: InputEvent) -> void:
	if not visible or interaction == null:
		return
	if event.is_action_pressed("toggle_journal") or event.is_action_pressed("toggle_keys"):
		close_bag() # J ou T passe au HUD, qui ouvre le carnet ou la page des touches à la place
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
func block_ids() -> Array[int]:
	var out: Array[int] = []
	for id: int in Blocks.PLACEABLE:
		if inventory != null and inventory.get_count(id) > 0:
			out.append(id)
	return out


## Objets possédés qui ne sont pas des blocs, dans l'ordre du registre : les
## outils (`tools`), ou tout le reste.
func item_keys(tools: bool) -> Array[String]:
	var out: Array[String] = []
	if inventory != null:
		for key in inventory.item_keys():
			if (Items.kind(key) == WS.ITEM_KIND_TOOL) == tools and Items.wear_of(key).is_empty():
				out.append(key)
	return out


## Ce que l'on a et qui se porte sur soi, dans l'ordre des places.
func wearable_keys() -> Array[String]:
	var out: Array[String] = []
	for slot in WS.EQUIP_SLOTS:
		if inventory != null:
			out.append_array(inventory.item_keys().filter(func(k: String) -> bool: return Items.wear_of(k) == slot))
	return out


## Clic sur un bloc ou un objet du sac : il va dans la case choisie de la barre.
func click_item(entry: Variant) -> bool:
	return interaction.assign_to_selected(entry)


## D'où vient une entrée : « Mousse luisante — se trouve : marais », « Baies — se
## glane : feuillage » ; sans contrée à elle, ce qu'en dit le carnet (« Pierre — il
## suffit de creuser un peu. ») ; un outil dit ce qu'il fait. Son nombre est dans sa case.
static func info_text(entry: Variant) -> String:
	if entry is String and Items.kind(entry) == WS.ITEM_KIND_TOOL:
		return tool_text(entry)
	var said := where_text(entry)
	if entry is String and Items.kind(entry) == WS.ITEM_KIND_GEAR:
		said = KeyLabels.fill(CarnetContent.field_of(Journal.SAVOIR_FAIRE, entry, CarnetContent.FIELD_TEXT))
	elif not said.is_empty():
		said = "%s : %s" % ["se trouve" if entry is int else ("présent" if Glean.sources(entry).is_empty() else "se glane"), said]
	else:
		var key := Items.entry_save_key(entry)
		for cat: String in [Journal.MATIERES, Journal.SAVOIR_FAIRE]:
			if said.is_empty():
				said = KeyLabels.fill(CarnetContent.field_of(cat, key, CarnetContent.FIELD_HINT))
		said = said.left(1).to_lower() + said.substr(1)
	return Items.entry_name(entry) if said.is_empty() else "%s — %s" % [Items.entry_name(entry), said]


## Ce que fait l'outil `key` : « Pioche — pierre, charbon : ce qui est derrière
## vient aussi » ; son nom seul s'il n'a pas d'effet connu.
static func tool_text(key: String) -> String:
	var tool := Items.tool_of(key)
	var text := Items.display_name(key)
	if not TOOL_EFFECT_TEXTS.has(tool.get("effect")):
		return text
	var names := PackedStringArray()
	for id in Blocks.of_family(tool["family"]):
		names.append(Blocks.get_display_name(id).to_lower())
	return "%s — %s : %s" % [text, ", ".join(names), TOOL_EFFECT_TEXTS[tool["effect"]]]


## Où trouver une entrée : le biome dont le bloc est la ressource, les blocs où
## l'objet se glane, la bête qui l'offre (`brief` : s'il y en a plusieurs, sans dire où) ;
## "" sinon.
static func where_text(entry: Variant, brief := false) -> String:
	if entry is String:
		return Animals.givers_text(entry, null, brief) if Glean.sources(entry).is_empty() else Glean.sources_text(entry)
	var biome := Biomes.biome_of_resource(entry)
	return Biomes.get_display_name(biome).to_lower() if biome >= 0 else ""


## Montre l'information de l'entrée `entry` (bloc ou objet) comme si elle
## était survolée (null : aucune).
func hover(entry: Variant) -> void:
	_hovered = entry
	_update_info()


func _refresh() -> void:
	if not visible or inventory == null or interaction == null:
		return
	var slot := interaction.selected_slot
	var chosen: Variant = interaction.get_selected()
	_target_label.text = TARGET_TOTEM_TEXT if slot == Hotbar.TOTEM_SLOT else TARGET_TEXT
	_clear_button.visible = slot != Hotbar.TOTEM_SLOT and not Hotbar.is_empty_entry(chosen)
	if _clear_button.visible:
		_clear_button.text = "Ôter « %s » de la barre" % Items.entry_name(chosen)
	var key := str([inventory.to_network(), interaction.hotbar.slots, slot, interaction.player.worn()])
	if key != _shown:
		_shown = key
		_rebuild_grid()
	var recipes_key := str([inventory.to_network(), _stations, _needs])
	if recipes_key != _shown_recipes:
		_shown_recipes = recipes_key
		_rebuild_recipes()
	_update_info()


func _rebuild_grid() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free() # pas free() : on peut être appelé depuis un de ses boutons
	for c in _items_box.get_children():
		_items_box.remove_child(c)
		c.queue_free()
	var ids := block_ids()
	var provisions := item_keys(false)
	var tools := item_keys(true)
	var wearable := wearable_keys()
	_empty_label.visible = ids.is_empty() and wearable.is_empty() and provisions.is_empty() and tools.is_empty()
	_grid.visible = not ids.is_empty()
	for id in ids:
		_grid.add_child(_make_item(id))
	_add_section(WORN_TITLE, wearable, PROVISION_COLUMNS)
	if wearable.any(func(k: String) -> bool: return Items.def(k)["effect"] == WS.WEAR_EFFECT_STEP):
		_items_box.add_child(_make_boots_box())
	_add_section(PROVISIONS_TITLE, provisions, PROVISION_COLUMNS)
	if not rules.appetite_enabled() and provisions.any(func(k: String) -> bool: return Items.food_value(k) > 0):
		_add_note(NO_HUNGER_NOTE)
	_add_section(TOOLS_TITLE, tools, PROVISION_COLUMNS)
	if not tools.is_empty():
		_add_note(TOOLS_NOTE)
	_fit_grid()


## Titre puis cases des objets `keys`, `columns` par ligne ; rien si la liste
## est vide.
func _add_section(title: String, keys: Array[String], columns: int) -> void:
	if keys.is_empty():
		return
	_items_box.add_child(UiStyle.label(title, UiStyle.HEADING_LABEL))
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", SEPARATION)
	grid.add_theme_constant_override("v_separation", SEPARATION)
	for key in keys:
		grid.add_child(_make_provision(key, columns))
	_items_box.add_child(grid)


## Note discrète sous une section.
func _add_note(text: String) -> void:
	var note := UiStyle.label(text, UiStyle.NOTE_LABEL)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_items_box.add_child(note)


## Largeur d'une grille de `columns` blocs par ligne.
static func grid_width(columns: int) -> float:
	return columns * ITEM_SIZE.x + (columns - 1) * SEPARATION


## Blocs par ligne : COLUMNS_WIDE s'il y a de quoi, et si le panneau tient alors
## dans la fenêtre.
func _fit_columns() -> void:
	var frame := _panel.get_combined_minimum_size().x - _scroll.get_combined_minimum_size().x
	var many := _grid.get_child_count() > COLUMNS_FEW or _items_box.get_child_count() > 0
	_grid.columns = COLUMNS_WIDE if many and frame + grid_width(COLUMNS_WIDE) <= get_parent_area_size().x else COLUMNS
	_scroll.custom_minimum_size.x = grid_width(_grid.columns)


## Hauteur de la grille et de la liste des recettes : la grille entière si elle tient
## au-dessus de la barre, sinon ce qui reste (elle défile) ; les recettes s'arrêtent
## avec elle, ou à CRAFT_HEIGHT.
func _fit_grid() -> void:
	if _scroll == null:
		return
	_fit_columns()
	_scroll.custom_minimum_size.y = 0.0
	_recipe_scroll.custom_minimum_size.y = 0.0
	var others := _panel.get_combined_minimum_size().y
	# Place laissée par les marges (pas `size` : il ne descend pas sous la
	# taille minimale du panneau).
	var height := get_parent_area_size().y - offset_top + offset_bottom
	# Chaque colonne a la même hauteur, dont elle retire ce qu'elle porte
	# d'autre (le titre de la fabrication, le mot d'un sac vide).
	var left := (_scroll.get_parent() as Control).get_combined_minimum_size().y
	var right := (_recipe_scroll.get_parent() as Control).get_combined_minimum_size().y
	var column := height - others + maxf(left, right)
	_scroll.custom_minimum_size.y = minf(_content.get_combined_minimum_size().y, maxf(column - left, ITEM_SIZE.y))
	column = minf(column, maxf(left + _scroll.custom_minimum_size.y, CRAFT_HEIGHT))
	_recipe_scroll.custom_minimum_size.y = minf(_recipe_list.get_combined_minimum_size().y, maxf(column - right, ITEM_SIZE.y))


## Rectangle du panneau à l'écran (pour les tests).
func get_panel_rect() -> Rect2:
	return _panel.get_global_rect()


## Vrai si la colonne des blocs et des provisions défile (trop de choses pour
## la hauteur de l'écran).
func is_grid_scrolling() -> bool:
	return _scroll.custom_minimum_size.y < _content.get_combined_minimum_size().y


## Vrai si la liste des recettes défile.
func is_recipe_list_scrolling() -> bool:
	return _recipe_scroll.custom_minimum_size.y < _recipe_list.get_combined_minimum_size().y


# --- Fabrication ---------------------------------------------------------------------

## Demande au serveur de fabriquer `times` fois la recette `key`.
func craft(key: String, times: int) -> void:
	if interaction != null and interaction.player != null:
		interaction.player.craft(key, times)


## Demande au serveur de manger `key` (il répond : le nombre baisse, la jauge
## remonte, ou un mot dit pourquoi non).
func eat(key: String) -> void:
	if interaction != null and interaction.player != null:
		interaction.player.eat(key)


## Bouton « Manger » de l'objet `key`, ou null (tests, captures).
func get_eat_button(key: String) -> Button:
	var cell := _items_box.find_child("Provision_%s" % node_key(key), true, false)
	return cell.find_child("Eat", true, false) as Button if cell != null else null


## Vrai si le poste `station` était à portée au dernier relevé (toujours vrai
## sans poste).
func is_station_ok(station: String) -> bool:
	return station == Recipes.STATION_NONE or _stations.get(station, false)


## Où en est ce qu'attend la recette `r` dans ce monde (Recipes.need_of).
func need_of(r: Dictionary) -> Recipes.Need:
	return Recipes.need_of(r, rules, waystones)


## Texte d'un ingrédient : « Mousse luisante 0/1 (marais) » s'il en manque
## (avec où le trouver), « Planches 2/1 » sinon.
static func ingredient_text(entry: Variant, have: int, need: int) -> String:
	var text := "%s %d/%d" % [Items.entry_name(entry), have, need]
	var where := where_text(entry, true) if have < need else ""
	return text if where.is_empty() else "%s (%s)" % [text, where]


## Postes dont les recettes passent devant, dans cet ordre : le feu d'abord,
## même s'il y a un établi ou un totem à côté (toute base ordinaire). Ses
## recettes, peu nombreuses, sortiraient sinon de la partie visible de la liste.
const STATIONS_FIRST: Array[String] = [Recipes.STATION_FIRE, Recipes.STATION_BENCH]


## Recettes dans l'ordre affiché : celles de la tête (_first), puis celles des postes à
## portée (STATIONS_FIRST), puis les autres, chaque fois dans l'ordre de Recipes.LIST.
func recipe_order() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in _first:
		out.append(Recipes.find(key))
	for r in _station_order():
		if not out.has(r):
			out.append(r)
	return out


func _station_order() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for station in STATIONS_FIRST:
		if is_station_ok(station):
			out.append_array(Recipes.LIST.filter(func(r: Dictionary) -> bool: return r["station"] == station))
	for r: Dictionary in Recipes.LIST:
		if not out.has(r):
			out.append(r)
	return out


## Met en tête la recette voulue et celles qui se peuvent maintenant.
func _raise_recipes() -> void:
	if _first.is_empty() and not Recipes.find(wanted).is_empty():
		_first.append(wanted)
	for r in _station_order():
		if not _first.has(r["key"]) and Recipes.refusal(inventory, r, 1, is_station_ok(r["station"]), need_of(r)).is_empty():
			_first.append(r["key"])


func _rebuild_recipes() -> void:
	_raise_recipes()
	for c in _recipe_list.get_children():
		_recipe_list.remove_child(c)
		c.queue_free() # pas free() : on peut être appelé depuis un de ses boutons
	for r in recipe_order():
		var row := _make_recipe(r)
		_recipe_list.add_child(row)
		for label: Label in row.find_children("Ingredient_*", "Label", true, false): # sa largeur : une fois dans le thème
			if label.get_minimum_size().x > INGREDIENT_WIDTH:
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				label.custom_minimum_size.x = INGREDIENT_WIDTH
	_fit_grid()


func _make_recipe(r: Dictionary) -> PanelContainer:
	var row := PanelContainer.new()
	row.name = "Recipe_%s" % r["key"]
	row.theme_type_variation = UiStyle.ROW
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", SEPARATION)
	row.add_child(line)
	var swatch := ItemIcons.swatch(r["out"], RECIPE_SWATCH_SIZE)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(swatch)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	line.add_child(text)
	# Titre, et à côté (la ligne ne grandit pas) une seule mention : on l'a déjà, ce
	# qu'elle attend, le poste qui manque.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", SEPARATION)
	text.add_child(head)
	var made := Recipes.get_display_name(r)
	head.add_child(UiStyle.label(made if r["n"] == 1 else "%s ×%d" % [made, r["n"]], UiStyle.SLOT_LABEL))
	var station_ok := is_station_ok(r["station"])
	var owned := Recipes.is_owned(inventory, r)
	var need := need_of(r)
	var waits := need != Recipes.Need.MET
	if owned or waits or not station_ok:
		var away: String = Recipes.need_text(r) if waits else Recipes.STATION_NEAR.get(r["station"], Recipes.STATION_NEAR_UNKNOWN)
		var hint := UiStyle.label(OWNED_TEXT if owned else away, UiStyle.AWAY_LABEL)
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(hint)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", SEPARATION)
	text.add_child(flow)
	var ingredients: Dictionary = r["in"]
	for e: Variant in ingredients:
		var have := inventory.count_of(e)
		var asked: int = ingredients[e]
		var label := UiStyle.label(ingredient_text(e, have, asked), UiStyle.DONE_LABEL if have >= asked else UiStyle.NOTE_LABEL)
		label.name = "Ingredient_%s" % node_key(e)
		flow.add_child(label)
	for times: int in [1, WS.CRAFT_BATCH_BUTTON]:
		var button := Button.new()
		button.name = "Craft_%d" % times
		button.text = CRAFT_ONCE if times == 1 else CRAFT_BATCH % times
		button.theme_type_variation = UiStyle.SMALL_BUTTON
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var refusal := Recipes.refusal(inventory, r, times, station_ok, need)
		button.disabled = not refusal.is_empty()
		# Un bouton quand on peut ; ce qui manque se lit dans la ligne. Sinon (sac
		# plein), le premier reste là, grisé, et son infobulle dit pourquoi.
		button.visible = not button.disabled or times == 1 and not waits and station_ok and not owned \
			and Recipes.missing(inventory, r, times).is_empty()
		# Infobulle : ce que l'on obtient, ou pourquoi c'est impossible.
		button.tooltip_text = "Fabriquer %d %s" % [r["n"] * times, Recipes.get_display_name(r)] \
			if refusal.is_empty() else "Impossible : %s" % refusal
		var key: String = r["key"]
		button.pressed.connect(func() -> void: craft(key, times))
		line.add_child(button)
	return row


## Ligne d'une recette (pour les tests et les captures), ou null.
func get_recipe_row(key: String) -> PanelContainer:
	for c in _recipe_list.get_children():
		if c.name == "Recipe_%s" % key and not c.is_queued_for_deletion():
			return c
	return null


## Fin du nom d'un nœud d'après son entrée (« lantern », « waystone_berries »).
static func node_key(entry: Variant) -> String:
	return Blocks.get_def(entry)["key"] if entry is int else str(entry).validate_node_name()


## Textes d'une recette affichée (titre, ingrédients, mention du poste).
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


## Couleur du texte d'un ingrédient affiché (assez, ou il en manque ; le gras le
## dit aussi).
func get_ingredient_color(key: String, entry: Variant) -> Color:
	var row := get_recipe_row(key)
	if row == null:
		return Color.TRANSPARENT
	var label: Label = row.find_child("Ingredient_%s" % node_key(entry), true, false)
	return Color.TRANSPARENT if label == null else label.get_theme_color("font_color")


func _make_item(id: int) -> Button:
	var count := inventory.get_count(id)
	var button := Button.new()
	button.name = "Item_%s" % node_key(id)
	button.theme_type_variation = UiStyle.TILE_BUTTON
	button.custom_minimum_size = ITEM_SIZE
	button.focus_mode = Control.FOCUS_NONE
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var swatch := BlockSwatch.create(id, SWATCH_SIZE)
	swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(swatch)
	var name_label := _item_label(Blocks.get_display_name(id))
	box.add_child(name_label)
	var in_bar := interaction.hotbar.find(id)
	var count_label := _item_label(str(count) if in_bar < 0 else "%d · touche %d" % [count, in_bar + 1])
	if in_bar >= 0:
		count_label.theme_type_variation = UiStyle.DONE_LABEL
	box.add_child(count_label)
	button.add_child(box)
	button.pressed.connect(func() -> void: click_item(id))
	button.mouse_entered.connect(func() -> void: hover(id))
	button.mouse_exited.connect(func() -> void: _unhover(id))
	return button


func _unhover(entry: Variant) -> void:
	if Items.same_entry(_hovered, entry):
		hover(null)


## Case d'un objet qui n'est pas un bloc (`columns` par ligne) : icône, nom, nombre et
## touche de la barre. Ce qui se tient en main s'y range d'un clic (la case est alors un
## bouton) ; de la nourriture, là où l'appétit compte, a aussi le sien (« Manger »).
func _make_provision(key: String, columns: int) -> Control:
	var count := inventory.get_item(key)
	var slot := Items.wear_of(key)
	var pick := Items.goes_in_bar(key) or not slot.is_empty()
	var cell: Control = Button.new() if pick else PanelContainer.new()
	cell.name = "Provision_%s" % node_key(key)
	cell.custom_minimum_size = Vector2(
		(grid_width(COLUMNS) - (columns - 1) * SEPARATION) / columns, PROVISION_HEIGHT)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.theme_type_variation = UiStyle.TILE_BUTTON if pick else UiStyle.ROW
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(line)
	if pick:
		cell.focus_mode = Control.FOCUS_NONE
		(cell as Button).pressed.connect(func() -> void: click_item(key) if slot.is_empty() else interaction.player.toggle_worn(key))
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, UiStyle.ROW_MARGIN)
	var icon := ItemIcons.swatch(key, PROVISION_ICON_SIZE)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(icon)
	# Le nom sur deux lignes au plus (« Champignons / des mares »).
	var name_label := _item_label(Items.display_name(key), INF) # à la ligne au besoin
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.max_lines_visible = 2
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_constant_override("line_spacing", 0)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_FILL
	line.add_child(name_label)
	var in_bar := interaction.hotbar.find(key)
	# Un outil : l'avoir ou pas, le nombre ne dit rien.
	var said := PackedStringArray([str(count)] if Items.max_of(key) > 1 else [])
	if in_bar >= 0:
		said.append("touche %d" % (in_bar + 1))
	var on_me: bool = not slot.is_empty() and interaction.player.worn().get(slot) == key
	if not slot.is_empty():
		said.append(WORN_AT[slot] if on_me else WORN_AWAY)
	if not said.is_empty():
		var count_label := _item_label("\n".join(said))
		count_label.add_theme_constant_override("line_spacing", -4)
		if in_bar >= 0 or on_me:
			count_label.theme_type_variation = UiStyle.DONE_LABEL
		count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(count_label)
	var food := Items.food_value(key)
	if food > 0 and rules.appetite_enabled():
		var button := Button.new()
		button.name = "Eat"
		button.text = EAT_TEXT
		button.focus_mode = Control.FOCUS_NONE
		button.theme_type_variation = UiStyle.SMALL_BUTTON
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.tooltip_text = EAT_TOOLTIP_ONE if food == 1 else EAT_TOOLTIP % food
		button.pressed.connect(func() -> void: eat(key))
		# Le clic s'arrête à lui, la case dessous est aussi un bouton ; elle, reste survolée.
		button.mouse_entered.connect(func() -> void: hover(key))
		button.mouse_exited.connect(func() -> void: _unhover(key))
		line.add_child(button)
	cell.mouse_entered.connect(func() -> void: hover(key))
	cell.mouse_exited.connect(func() -> void: _unhover(key))
	return cell


## Case des bottes de marche : les laisser monter les marches d'elles-mêmes, ou pas (profil).
func _make_boots_box() -> CheckBox:
	var box := CheckBox.new()
	box.name = "Boots"
	box.text = BOOTS_TEXT
	box.focus_mode = Control.FOCUS_NONE
	box.button_pressed = interaction.player.boots.on
	box.toggled.connect(interaction.player.set_boots)
	return box


## `room` : largeur (pixels) où le texte doit tenir.
func _item_label(text: String, room := ITEM_SIZE.x) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", item_font_size(text, get_theme_default_font(), room))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Taille du texte d'une case : la plus grande qui y tient (de
## ITEM_FONT_SIZE_MIN à ITEM_FONT_SIZE).
static func item_font_size(text: String, font: Font, room := ITEM_SIZE.x) -> int:
	for px in range(ITEM_FONT_SIZE, ITEM_FONT_SIZE_MIN, -1):
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room:
			return px
	return ITEM_FONT_SIZE_MIN


func _update_info() -> void:
	if _info == null:
		return
	var told := _hovered == null and not news.is_empty()
	_info.theme_type_variation = UiStyle.NEWS_LABEL if told else UiStyle.SOFT_LABEL
	if _hovered != null:
		_info.text = info_text(_hovered)
	else:
		_info.text = news if told else HOVER_TEXT


## Place du papier à l'écran.
func paper_rect() -> Rect2:
	return _panel.get_global_rect()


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
