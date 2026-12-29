class_name UnderwaterTint
extends CanvasLayer
## Sous l'eau, l'image prend sa teinte : sans elle, le fond de la mer a l'air d'un sol à
## l'air libre. Affichage seul, un voile posé sous l'interface, absent hors de l'eau.
## Il multiplie l'image au lieu de la recouvrir : la nuit reste la nuit.

var world: World
var player: Player
var _veil := ColorRect.new()


func _ready() -> void:
	layer = -1 # sur le pays, sous l'interface
	_veil.color = VisualSettings.allure().teinte_sous_l_eau() if VisualSettings.relief() else WS.UNDERWATER_TINT
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_veil.material = blend
	add_child(_veil)
	visible = false


## D'après la caméra qui filme : en troisième personne ou en photo, elle n'est pas là où
## est la tête.
func _process(_delta: float) -> void:
	var filming := get_viewport().get_camera_3d()
	visible = is_instance_valid(player) and not player.waiting_for_terrain and filming != null and is_under(world, filming.global_position)


## Vrai si l'image prise d'`eye` est sous la surface de l'eau.
static func is_under(world_: World, eye: Vector3) -> bool:
	return eye.y < WS.SEA_LEVEL and world_ != null and world_.is_ready_for_play() and world_.get_block(Vector3i(eye.floor())) == Blocks.WATER
