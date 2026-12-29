class_name SpyglassView
extends CanvasLayer
## Ce qui entoure l'image dans la longue-vue (CameraRig) : l'ombre du tube, ronde, au
## bord doux. Sous l'interface ; affichage seul.

const SHADER := "shader_type canvas_item;
uniform vec4 ink : source_color;
uniform float share = 0.0;
uniform float aspect = 1.7;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float edge = smoothstep(0.40, 0.49, length(p));
	COLOR = vec4(ink.rgb, edge * share * 0.93);
}"
const LAYER := -1

var _veil: ColorRect


func _init() -> void:
	name = "LongueVue"
	layer = LAYER
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER
	mat.set_shader_parameter("ink", UiStyle.INK)
	_veil.material = mat
	add_child(_veil)
	visible = false


## `share` : 0, rien ; 1, tout à l'œil.
func show_share(share: float) -> void:
	visible = share > 0.0
	if not visible:
		return
	var view := _veil.size
	(_veil.material as ShaderMaterial).set_shader_parameter("aspect", view.x / maxf(view.y, 1.0))
	(_veil.material as ShaderMaterial).set_shader_parameter("share", share)
