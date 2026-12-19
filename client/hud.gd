class_name Hud
extends CanvasLayer
## Interface en jeu : viseur, message de chargement, infos de debug (F3).

@onready var crosshair: Label = $Crosshair
@onready var loading: Label = $Loading
@onready var debug_label: Label = $Debug

var player: Player
var world: World


func _ready() -> void:
	debug_label.visible = false
	crosshair.visible = false
	loading.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		debug_label.visible = not debug_label.visible


func _process(_delta: float) -> void:
	if player == null:
		return
	var waiting := player.waiting_for_terrain
	loading.visible = waiting
	crosshair.visible = not waiting
	if debug_label.visible:
		debug_label.text = _debug_text()


func _debug_text() -> String:
	var p := player.global_position
	var lines := PackedStringArray()
	lines.append("Waystone — %d FPS" % Engine.get_frames_per_second())
	lines.append("Position : %.1f / %.1f / %.1f" % [p.x, p.y, p.z])
	lines.append("Chunk : %s" % str(Vector3i(floori(p.x), floori(p.y), floori(p.z)) / WS.CHUNK_SIZE))
	if world != null and world.shape != null:
		lines.append("Seed : %d" % world.shape.world_seed)
		lines.append("Hauteur du sol : %d" % world.shape.surface_height(floori(p.x), floori(p.z)))
	lines.append("Vol : %s (F)" % ("oui" if player.flying else "non"))
	return "\n".join(lines)
