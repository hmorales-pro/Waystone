class_name Hud
extends CanvasLayer
## Interface en jeu : viseur, barre de blocs, chargement, pause, debug (F3),
## panneau de base (E sur un totem), carte (M).

signal quit_requested

const SLOT_SIZE := Vector2(64, 64)
const SLOT_COLOR := Color(0, 0, 0, 0.45)
const SLOT_SELECTED_COLOR := Color(1, 1, 1, 0.85)

@onready var crosshair: Label = $Crosshair
@onready var loading: Label = $Loading
@onready var debug_label: Label = $Debug
@onready var hotbar: HBoxContainer = $Hotbar
@onready var pause_panel: Control = $Pause

var player: Player
var world: World
var inventory: Inventory
var _slots: Array[Dictionary] = [] # { panel, swatch, count }
## Messages éphémères (« X a rejoint la partie »), en haut à droite.
var _notifications: VBoxContainer
## Pseudo du joueur local (affiché dans les infos de debug).
var nickname := ""
## Aide contextuelle au-dessus de la barre de blocs (radeau…).
var _hint: Label
## Bases connues (même dictionnaire que la partie) et base de réapparition.
var bases: Dictionary = {}
var home_base_getter: Callable
var base_panel: BasePanel
var map_view: MapView
## Base dans laquelle se trouve le joueur (id), pour annoncer entrée et sortie.
var _current_base_id := 0
## Annonce du biome : dernier biome relevé sous le joueur, depuis combien de
## temps (s), et dernier biome annoncé (-1 : aucun).
var _biome_seen := -1
var _biome_seen_time := 0.0
var _biome_announced := -1
var _biome_check_timer := 0.0


func _ready() -> void:
	debug_label.visible = false
	crosshair.visible = false
	loading.visible = true
	pause_panel.visible = false
	hotbar.visible = false
	%ResumeButton.pressed.connect(close_pause)
	%QuitButton.pressed.connect(func() -> void: quit_requested.emit())
	_notifications = VBoxContainer.new()
	_notifications.name = "Notifications"
	_notifications.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_notifications.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notifications.offset_left = -WS.NOTIFICATION_WIDTH
	_notifications.offset_right = -WS.HUD_MARGIN
	_notifications.offset_top = WS.HUD_MARGIN
	_notifications.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_notifications)
	_hint = Label.new()
	_hint.name = "Hint"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_top = -WS.HINT_BOTTOM_OFFSET
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	map_view = MapView.new()
	map_view.name = "Map"
	map_view.visible = false
	add_child(map_view)
	base_panel = BasePanel.new()
	base_panel.name = "BasePanel"
	add_child(base_panel)
	base_panel.closed.connect(func() -> void:
		if player != null and not pause_panel.visible and not map_view.visible:
			player.set_mouse_captured(true))
	base_panel.rename_requested.connect(func(id: int, n: String) -> void:
		player.server.request_base_rename.rpc_id(WS.SERVER_PEER_ID, id, n))
	base_panel.guest_requested.connect(func(id: int, n: String, add: bool) -> void:
		player.server.request_base_guest.rpc_id(WS.SERVER_PEER_ID, id, n, add))
	base_panel.home_requested.connect(func(id: int) -> void:
		player.server.request_set_home.rpc_id(WS.SERVER_PEER_ID, id))
	var home_button := Button.new()
	home_button.name = "HomeButton"
	home_button.text = "Retourner à ma base (H)"
	%QuitButton.get_parent().add_child(home_button)
	%QuitButton.get_parent().move_child(home_button, %QuitButton.get_index())
	home_button.pressed.connect(func() -> void:
		close_pause()
		player.go_home())


## Affiche un message quelques secondes, puis il s'efface.
func notify(text: String) -> void:
	print("[HUD] ", text)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WS.NOTIFICATION_WIDTH - WS.HUD_MARGIN
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	_notifications.add_child(label)
	var tween := label.create_tween()
	tween.tween_interval(WS.NOTIFICATION_DURATION)
	tween.tween_property(label, "modulate:a", 0.0, 1.0)
	tween.tween_callback(label.queue_free)


func get_notification_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for c in _notifications.get_children():
		out.append((c as Label).text)
	return out


func setup(p_player: Player, p_world: World, p_inventory: Inventory) -> void:
	player = p_player
	world = p_world
	inventory = p_inventory
	_build_hotbar()
	inventory.changed.connect(_refresh_hotbar)
	player.interaction.selection_changed.connect(func(_s: int) -> void: _refresh_hotbar())
	_refresh_hotbar()
	player.base_panel_requested.connect(open_base_panel)
	map_view.player = player
	if world != null and world.shape != null:
		map_view.start_building(world.shape)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		debug_label.visible = not debug_label.visible
	elif event.is_action_pressed("toggle_map") and player != null and not base_panel.visible \
			and not pause_panel.visible:
		set_map_visible(not map_view.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and player != null and (base_panel.visible or map_view.visible):
		base_panel.close_panel()
		set_map_visible(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and player != null:
		if pause_panel.visible:
			close_pause()
		else:
			open_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("go_home") and player != null and map_view.visible:
		# La carte libère la souris : H y marche quand même (c'est écrit dessus).
		set_map_visible(false)
		player.go_home()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and player != null and not pause_panel.visible \
			and not base_panel.visible and not map_view.visible and not player.is_mouse_captured():
		# Clic dans la fenêtre après un changement d'application : on reprend.
		player.set_mouse_captured(true)


## Panneau de la base `base_id` (E en visant son totem).
func open_base_panel(base_id: int) -> void:
	if not bases.has(base_id):
		return
	set_map_visible(false)
	_refresh_base_panel(base_id)
	player.set_mouse_captured(false)


func _refresh_base_panel(base_id: int) -> void:
	var base: Dictionary = bases[base_id]
	base_panel.show_base(base, player.is_owner_of(base), player.is_member_of(base),
		base_id == _home_base())


func _home_base() -> int:
	return home_base_getter.call() if home_base_getter.is_valid() else 0


func set_map_visible(on: bool) -> void:
	map_view.visible = on
	if player != null and not pause_panel.visible and not base_panel.visible:
		player.set_mouse_captured(not on)


func open_pause() -> void:
	pause_panel.visible = true
	player.set_mouse_captured(false)


func close_pause() -> void:
	pause_panel.visible = false
	player.set_mouse_captured(true)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var waiting := player.waiting_for_terrain
	loading.visible = waiting
	crosshair.visible = not waiting
	hotbar.visible = not waiting
	_hint.text = hint_text()
	_update_base_ui()
	_update_biome(delta)
	if debug_label.visible:
		debug_label.text = _debug_text()


# --- Barre de blocs ----------------------------------------------------------------

func _build_hotbar() -> void:
	for c in hotbar.get_children():
		c.queue_free()
	_slots.clear()
	for i in Blocks.HOTBAR.size():
		var id: int = Blocks.HOTBAR[i]
		var panel := PanelContainer.new()
		panel.custom_minimum_size = SLOT_SIZE
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		var swatch := ColorRect.new()
		var def := Blocks.get_def(id)
		swatch.color = def.get("top_color", def["color"])
		swatch.custom_minimum_size = Vector2(32, 24)
		swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var count := Label.new()
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.add_theme_font_size_override("font_size", 13)
		box.add_child(swatch)
		box.add_child(count)
		panel.add_child(box)
		panel.tooltip_text = "%d : %s" % [i + 1, Blocks.get_display_name(id)]
		hotbar.add_child(panel)
		_slots.append({"panel": panel, "swatch": swatch, "count": count, "id": id})


func _refresh_hotbar() -> void:
	if player == null or not is_instance_valid(player):
		return
	for i in _slots.size():
		var s := _slots[i]
		var unlimited := Blocks.is_unlimited(s["id"])
		var n := inventory.get_count(s["id"])
		s["count"].text = "%s\n%s" % [Blocks.get_display_name(s["id"]), "∞" if unlimited else str(n)]
		s["swatch"].modulate.a = 1.0 if n > 0 or unlimited else 0.3
		var style := StyleBoxFlat.new()
		style.bg_color = SLOT_COLOR
		style.set_corner_radius_all(6)
		if i == player.interaction.selected_slot:
			style.border_color = SLOT_SELECTED_COLOR
			style.set_border_width_all(3)
		s["panel"].add_theme_stylebox_override("panel", style)


## Aide affichée selon la situation du joueur.
func hint_text() -> String:
	if player.driving_raft != null:
		return "Z / S : avancer, reculer — Q / D : tourner — E : lâcher la barre"
	var totem := player.targeted_base()
	if not totem.is_empty():
		if player.is_member_of(totem):
			return "E : gérer la base « %s »" % totem["name"]
		return "E : base « %s » de %s" % [totem["name"], totem["owner_name"]]
	if player.nearest_raft() != null:
		return "E : prendre la barre du radeau"
	if player.interaction.get_selected_block() == Blocks.TOTEM:
		return "Clic droit : poser un totem pour fonder une base (zone de %d × %d blocs)" \
			% [2 * WS.BASE_ZONE_HALF + 1, 2 * WS.BASE_ZONE_HALF + 1]
	return ""


## Annonce l'entrée et la sortie d'une zone de base ; garde le panneau de base
## à jour (ou le ferme si la base a disparu).
func _update_base_ui() -> void:
	var here := player.current_base()
	var here_id := int(here.get("id", 0))
	if here_id != _current_base_id:
		if here_id != 0:
			notify("Tu entres dans « %s » (%s)." % [here["name"], here["owner_name"]])
		elif bases.has(_current_base_id):
			notify("Tu quittes « %s »." % bases[_current_base_id]["name"])
		_current_base_id = here_id
	if base_panel.visible:
		if bases.has(base_panel.base_id):
			_refresh_base_panel(base_panel.base_id)
		else:
			base_panel.close_panel()


## Relève le biome sous le joueur deux fois par seconde ; s'il reste le même
## pendant WS.BIOME_ANNOUNCE_DELAY, on l'annonce (« Marais — on y trouve : … »).
func _update_biome(delta: float) -> void:
	if world == null or not is_instance_valid(world) or world.shape == null or player.waiting_for_terrain:
		return
	_biome_check_timer -= delta
	if _biome_check_timer > 0.0:
		return
	_biome_check_timer = WS.BIOME_CHECK_INTERVAL
	var p := player.global_position
	var biome := world.shape.biome_at(floori(p.x), floori(p.z))
	if biome != _biome_seen:
		_biome_seen = biome
		_biome_seen_time = 0.0
		return
	_biome_seen_time += WS.BIOME_CHECK_INTERVAL
	if biome != _biome_announced and _biome_seen_time >= WS.BIOME_ANNOUNCE_DELAY:
		_biome_announced = biome
		notify(Biomes.announce_text(biome))


# --- Debug ---------------------------------------------------------------------

func _debug_text() -> String:
	var p := player.global_position
	var lines := PackedStringArray()
	lines.append("Waystone — %d FPS" % Engine.get_frames_per_second())
	lines.append("Pseudo : %s" % nickname)
	lines.append("Position : %.1f / %.1f / %.1f" % [p.x, p.y, p.z])
	lines.append("Chunk : %s" % str(ChunkEdits.chunk_of(Vector3i(p.floor()))))
	if world != null and is_instance_valid(world) and world.shape != null:
		lines.append("Seed : %d" % world.shape.world_seed)
		var col := world.shape.column(floori(p.x), floori(p.z))
		lines.append("Hauteur du sol : %d — biome : %s" % [col.x, Biomes.get_display_name(col.y)])
		lines.append("Blocs modifiés : %d" % world.edits.get_edit_count())
	var t: Variant = player.interaction.target
	if t != null:
		lines.append("Visé : %s (%s)" % [str(t), Blocks.get_display_name(world.get_block(t))])
	lines.append("Vol : %s (F)%s" % ["oui" if player.flying else "non", " — dans l'eau" if player.in_water else ""])
	return "\n".join(lines)
