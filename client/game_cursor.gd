class_name GameCursor
extends Node
## Le curseur de la souris aux couleurs du jeu : un papier découpé à la main,
## cerné d'encre brune. Il change de forme, jamais seulement de couleur : la
## flèche, la main sur ce qui se clique, la barre dans un champ. Il vaut partout
## où la souris se voit (menu, pause, sac) : un seul curseur pour tout le jeu.
## Affichage seul. Sans écran, ou si le système ne le permet pas, rien ne change.

const NODE_NAME := "GameCursor"
## Côté du dessin, en points.
const SIDE := 32
## Au plus grand sur un écran Windows très fin.
const MAX_SCALE := 3.0

## Dessin de chaque forme, et le point qui clique. {paper}, {ink}, {shade},
## {wood}, {moss} et {shadow} prennent les couleurs d'UiStyle.
const SHAPES := {
	Input.CURSOR_ARROW: {"at": Vector2(4, 3), "svg":
		'<path d="M5.6 5.4 L6.2 27.2 L11.8 21.8 L16 30.4 L22.2 27.6 L18.2 19.6 L26.2 19 Z" fill="{shadow}" opacity="0.28"/>'
		+ '<path d="M4 3 Q4.9 13.5 4.4 25.2 L10.4 19.8 L14.6 28.6 Q17.8 28 20.4 26.2 L16.4 17.8 L24.6 17.2 Q14.6 9.6 4 3 Z" fill="{paper}" stroke="{ink}" stroke-width="2.2" stroke-linejoin="round"/>'
		+ '<path d="M6.8 8.4 Q7.2 14.6 6.9 20" fill="none" stroke="{shade}" stroke-width="1.6" stroke-linecap="round"/>'},
	Input.CURSOR_POINTING_HAND: {"at": Vector2(12, 3), "svg":
		'<path d="M11.6 5 Q14 3.4 15.6 5.6 L16.2 14 L26.4 15.8 Q29.4 17 28.6 20.6 L26.4 31 L14 31 L7 21 Q6.6 17.6 9.6 18 L11.8 19.6 Z" fill="{shadow}" opacity="0.28"/>'
		+ '<path d="M9.9 4.6 Q10.2 2.4 12.2 2.4 Q14.4 2.4 14.5 4.8 L14.8 13.2 Q16.4 11.6 18.2 13.4 Q20 12.2 21.6 14.4 Q24.6 13.4 25.6 16.4 Q26.4 20.6 23.8 25.4 L13.6 25.6 L6.4 18.4 Q5 16.2 6.8 15.2 Q8.4 14.6 10.3 16.8 Z" fill="{paper}" stroke="{ink}" stroke-width="2.1" stroke-linejoin="round"/>'
		+ '<path d="M18.2 14.2 L18.3 17.6 M21.7 15.2 L21.6 18.2" fill="none" stroke="{wood}" stroke-width="1.4" stroke-linecap="round"/>'
		+ '<path d="M13 25 L24.4 24.8 L24.8 29.6 Q19 30.6 13.2 29.8 Z" fill="{moss}" stroke="{ink}" stroke-width="2" stroke-linejoin="round"/>'},
	Input.CURSOR_IBEAM: {"at": Vector2(16, 16), "svg":
		'<path d="M11 6 Q14.6 5.4 16 8 Q17.4 5.4 21 6 M16 8 L16 24 M11 26 Q14.6 26.6 16 24 Q17.4 26.6 21 26" fill="none" stroke="{paper}" stroke-width="5.6" stroke-linecap="round"/>'
		+ '<path d="M11 6 Q14.6 5.4 16 8 Q17.4 5.4 21 6 M16 8 L16 24 M11 26 Q14.6 26.6 16 24 Q17.4 26.6 21 26" fill="none" stroke="{ink}" stroke-width="2.2" stroke-linecap="round"/>'},
}


## Pose le curseur du jeu, et la main sur les boutons de `window` à venir.
static func install(window: Window) -> void:
	if window.has_node(NODE_NAME) or not DisplayServer.has_feature(DisplayServer.FEATURE_CUSTOM_CURSOR_SHAPE):
		return
	var k := scale_for(OS.get_name(), DisplayServer.screen_get_dpi())
	for shape: Input.CursorShape in SHAPES:
		Input.set_custom_mouse_cursor(ImageTexture.create_from_image(picture(shape, k)), shape, SHAPES[shape]["at"] * k)
	var node := GameCursor.new()
	node.name = NODE_NAME
	window.add_child.call_deferred(node)


## Grossissement du dessin. Le Mac compte la taille d'un curseur en points : il
## l'agrandit de lui-même. Windows compte en pixels : un écran très fin le
## montrerait minuscule. Ailleurs, tel quel.
static func scale_for(system: String, dpi: int) -> float:
	return clampf(snappedf(dpi / 96.0, 0.25), 1.0, MAX_SCALE) if system == "Windows" else 1.0


## Le dessin d'une forme, `k` fois plus grand.
static func picture(shape: Input.CursorShape, k := 1.0) -> Image:
	var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">%s</svg>' % [SIDE, SIDE, SHAPES[shape]["svg"]]
	var out := Image.new()
	out.load_svg_from_string(svg.format({"paper": _hex(UiStyle.CREAM), "ink": _hex(UiStyle.INK), "shade": _hex(UiStyle.PAPER_DEEP),
		"wood": _hex(UiStyle.WOOD), "moss": _hex(UiStyle.MOSS), "shadow": _hex(UiStyle.INK)}), k)
	return out


static func _hex(color: Color) -> String:
	return "#" + color.to_html(false)


func _enter_tree() -> void:
	get_tree().node_added.connect(_point_at)
	for button: Node in get_tree().root.find_children("*", "BaseButton", true, false):
		_point_at(button) # ceux du menu sont là avant lui


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_point_at)


## Un bouton montre la main tant qu'il se clique.
func _point_at(node: Node) -> void:
	var button := node as BaseButton
	if button != null:
		_shape(button)
		if not button.mouse_entered.is_connected(_shape.bind(button)): # un panneau ôté, puis remis
			button.mouse_entered.connect(_shape.bind(button))


static func _shape(button: BaseButton) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
