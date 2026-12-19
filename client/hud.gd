class_name Hud
extends CanvasLayer
## Interface en jeu : viseur, barre de blocs, chargement, pause, debug (F3).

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


func _ready() -> void:
	debug_label.visible = false
	crosshair.visible = false
	loading.visible = true
	pause_panel.visible = false
	hotbar.visible = false
	%ResumeButton.pressed.connect(close_pause)
	%QuitButton.pressed.connect(func() -> void: quit_requested.emit())


func setup(p_player: Player, p_world: World, p_inventory: Inventory) -> void:
	player = p_player
	world = p_world
	inventory = p_inventory
	_build_hotbar()
	inventory.changed.connect(_refresh_hotbar)
	player.interaction.selection_changed.connect(func(_s: int) -> void: _refresh_hotbar())
	_refresh_hotbar()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		debug_label.visible = not debug_label.visible
	elif event.is_action_pressed("pause") and player != null:
		if pause_panel.visible:
			close_pause()
		else:
			open_pause()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and player != null \
			and not pause_panel.visible and not player.is_mouse_captured():
		# Clic dans la fenêtre après un changement d'application : on reprend.
		player.set_mouse_captured(true)


func open_pause() -> void:
	pause_panel.visible = true
	player.set_mouse_captured(false)


func close_pause() -> void:
	pause_panel.visible = false
	player.set_mouse_captured(true)


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var waiting := player.waiting_for_terrain
	loading.visible = waiting
	crosshair.visible = not waiting
	hotbar.visible = not waiting
	if debug_label.visible:
		debug_label.text = _debug_text()


# --- Barre de blocs ----------------------------------------------------------------

func _build_hotbar() -> void:
	for c in hotbar.get_children():
		c.queue_free()
	_slots.clear()
	for i in Blocks.PLACEABLE.size():
		var id: int = Blocks.PLACEABLE[i]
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
		var n := inventory.get_count(s["id"])
		s["count"].text = "%s\n%d" % [Blocks.get_display_name(s["id"]), n]
		s["swatch"].modulate.a = 1.0 if n > 0 else 0.3
		var style := StyleBoxFlat.new()
		style.bg_color = SLOT_COLOR
		style.set_corner_radius_all(6)
		if i == player.interaction.selected_slot:
			style.border_color = SLOT_SELECTED_COLOR
			style.set_border_width_all(3)
		s["panel"].add_theme_stylebox_override("panel", style)


# --- Debug ---------------------------------------------------------------------

func _debug_text() -> String:
	var p := player.global_position
	var lines := PackedStringArray()
	lines.append("Waystone — %d FPS" % Engine.get_frames_per_second())
	lines.append("Position : %.1f / %.1f / %.1f" % [p.x, p.y, p.z])
	lines.append("Chunk : %s" % str(ChunkEdits.chunk_of(Vector3i(p.floor()))))
	if world != null and is_instance_valid(world) and world.shape != null:
		lines.append("Seed : %d" % world.shape.world_seed)
		lines.append("Hauteur du sol : %d" % world.shape.surface_height(floori(p.x), floori(p.z)))
		lines.append("Blocs modifiés : %d" % world.edits.get_edit_count())
	var t: Variant = player.interaction.target
	if t != null:
		lines.append("Visé : %s (%s)" % [str(t), Blocks.get_display_name(world.get_block(t))])
	lines.append("Vol : %s (F)%s" % ["oui" if player.flying else "non", " — dans l'eau" if player.in_water else ""])
	return "\n".join(lines)
