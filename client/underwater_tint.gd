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


## Vrai si l'image prise d'`eye` est sous la surface de l'eau : dans une case d'eau, ou dans
## celle d'un bloc du fond, là où le fond que l'on voit passe plus bas (la caméra de dos s'y
## pose souvent).
static func is_under(world_: World, eye: Vector3) -> bool:
	if eye.y >= WS.SEA_LEVEL or world_ == null or not world_.is_ready_for_play():
		return false
	var cell := Vector3i(eye.floor())
	var here := world_.get_block(cell)
	if here == Blocks.WATER:
		return true
	if not ShownGround.is_relief(here):
		return false
	# Le plus haut sol montré sous la mer est sous l'œil : rien de solide entre l'eau et lui.
	var bottom := world_.shown_floor(eye.x, eye.z, WS.SEA_LEVEL)
	if not bottom < eye.y:
		return false
	var water := false
	for side in AROUND:
		if world_.get_block(cell + side) == Blocks.AIR:
			return false # le flanc d'un trou à sec, au bord de l'eau
		water = water or world_.get_block(Vector3i(cell.x + side.x, WS.SEA_LEVEL - 1, cell.z + side.z)) == Blocks.WATER
	return water


## Au bord, la colonne elle-même n'a pas de case d'eau : la nappe lui vient d'à côté.
const AROUND: Array[Vector3i] = [Vector3i.ZERO, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]
