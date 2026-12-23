class_name ScreenScale
extends Node
## Taille de l'interface sur un écran très fin (Retina). Godot compte en pixels,
## et un Mac Retina en met deux là où l'on en voit un : tout s'écrirait deux fois
## trop petit. Dans une fenêtre assez grande (agrandie, plein écran),
## l'interface grandit donc, jusqu'à l'échelle de l'écran, sans jamais avoir
## moins de place que dans la fenêtre du projet (celle des captures).
##
## Ne change ni la taille de la fenêtre, ni l'image du monde (même nombre de
## pixels), ni la vitesse du regard (Player.look_turn). Sans effet ailleurs : les
## autres écrans ont l'échelle 1 (DisplayServer.screen_get_max_scale).

const NODE_NAME := "ScreenScale"
## L'interface grandit par pas (une fenêtre qu'on étire ne la refait pas à
## chaque pixel).
const STEP := 0.25

## Échelle de l'écran ; réglable pour les tests.
var screen_scale := DisplayServer.screen_get_max_scale()


## Suit la fenêtre `window` tant que le jeu tourne (menu, puis parties).
static func install(window: Window) -> void:
	if not window.has_node(NODE_NAME):
		var node := ScreenScale.new()
		node.name = NODE_NAME
		window.add_child.call_deferred(node)


func _ready() -> void:
	get_window().size_changed.connect(fit)
	fit()


func fit() -> void:
	var window := get_window()
	var wanted := scale_for(window.size, screen_scale)
	if not is_equal_approx(window.content_scale_factor, wanted):
		window.content_scale_factor = wanted


## Échelle de l'interface dans une fenêtre de `pixels`, sur un écran d'échelle
## `p_screen_scale`.
static func scale_for(pixels: Vector2i, p_screen_scale: float) -> float:
	var room := minf(float(pixels.x) / float(ProjectSettings.get_setting("display/window/size/viewport_width")),
		float(pixels.y) / float(ProjectSettings.get_setting("display/window/size/viewport_height")))
	return clampf(floorf(room / STEP) * STEP, 1.0, maxf(p_screen_scale, 1.0))
