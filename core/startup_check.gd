extends Node
## Contrôle au démarrage. Deux oublis laissent la partie sur un écran gris :
## le module natif Voxel Tools (addons/zylann.voxel), qui n'est pas dans le
## dépôt, et l'import du projet après une mise à jour (Godot ne connaît pas
## encore les nouvelles classes). On le dit clairement, avec la commande à
## lancer, avant que le menu ne soit utilisable.
##
## Dans la version à télécharger, il n'y a ni projet ni commande : s'il manque
## quelque chose, c'est un fichier resté dans l'archive ou perdu en route.
##
## Premier autoload, et sans aucune classe du projet (WS, Session…) : il doit
## se charger même quand elles ne se chargent plus.

const MODULE_CLASS := "VoxelTerrain"
const MODULE_FILE := "res://addons/zylann.voxel/voxel.gdextension"
## Script de la partie : il ne se compile que si toutes les classes dont il
## dépend sont connues.
const GAME_SCRIPT := "res://scenes/game.gd"
const COMMAND := "tools/jouer.sh"
## Où lancer la commande, selon le système : le terminal de Windows ne la connaît pas.
const TERMINAL := "un terminal"
const TERMINAL_WINDOWS := "Git Bash (il vient avec Git)"
## Version à télécharger. Sous Windows, un double-clic dans le .zip ne sort que le
## programme, sans le fichier du terrain qui va avec.
const PACKAGE_PARTIAL := "Il manque un fichier du jeu à côté du programme."
const PACKAGE_BROKEN := "Ce jeu est abîmé, ou il lui manque une partie."
const PACKAGE_FIX := "Ferme le jeu, télécharge-le à nouveau, et garde ensemble tous ses fichiers."
const PACKAGE_FIX_WINDOWS := "Ferme le jeu. Si tu l'as ouvert dans le .zip, sors-le d'abord :\nclic droit sur le .zip, « Extraire tout », puis ouvre Waystone dans le nouveau dossier.\n\nSinon, télécharge-le à nouveau, et garde ensemble tous ses fichiers."
const PACKAGE_WORLDS := "Tes mondes ne risquent rien : ils sont rangés ailleurs."
## Papier et encre de l'interface, recopiés de UiStyle (aucune classe du projet
## ici ; testé : les mêmes).
const BACKGROUND := Color("f7eedc")
const INK := Color("3b2a1d")
const BUTTON := Color("eddfc4")
const BUTTON_EDGE := Color("b98f5e")
const TEXT_WIDTH := 760.0
const TEXT_MARGIN := 16.0
## Au-dessus de toutes les couches du jeu.
const LAYER := 128


func _ready() -> void:
	var loaded := ClassDB.class_exists(MODULE_CLASS)
	var text := problem(loaded, FileAccess.file_exists(MODULE_FILE), loaded and compiles(GAME_SCRIPT))
	if text.is_empty():
		return
	printerr("Waystone : ", text)
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	for node in get_tree().root.get_children():
		if node != self:
			_put_away(node)
	show_problem(text)


## Le reste du jeu est déjà là, avec des scripts à moitié chargés ; il n'a pas encore
## commencé. La version à télécharger les ferait tourner quand même, et se fermerait
## d'un coup avant qu'on ait pu lire : plus de scripts, rien à montrer, et il s'en va.
static func _put_away(node: Node) -> void:
	for n: Node in [node] + node.find_children("*", "", true, false):
		n.set_script(null)
	if node is CanvasItem:
		(node as CanvasItem).hide()
	node.queue_free()


## Vrai si le script `path` se charge et peut servir.
static func compiles(path: String) -> bool:
	var script := load(path) as GDScript
	return script != null and script.can_instantiate()


## Texte à montrer, vide si tout va bien. `loaded` : le module est chargé ;
## `present` : son dossier est dans le projet ; `compiled` : la partie se compile ;
## `system` : celui de l'ordinateur ; `packaged` : la version à télécharger.
static func problem(loaded: bool, present: bool, compiled: bool, system := OS.get_name(), packaged := OS.has_feature("template")) -> String:
	if loaded and compiled:
		return ""
	if packaged:
		return "%s\n\n%s\n\n%s" % [PACKAGE_BROKEN if loaded else PACKAGE_PARTIAL,
			PACKAGE_FIX_WINDOWS if system == "Windows" and not loaded else PACKAGE_FIX, PACKAGE_WORLDS]
	var cause := "Il manque Voxel Tools, le module qui dessine le terrain : il ne vient pas avec le dépôt."
	var effect := "Cette commande installe ce qui manque, prépare le projet et lance le jeu."
	if loaded:
		cause = "Le jeu a changé depuis sa dernière préparation : c'est normal après une mise à jour."
		effect = "Cette commande prépare le projet et lance le jeu."
	elif present:
		cause = "Voxel Tools, le module qui dessine le terrain, est bien dans le dossier du jeu, mais il ne s'est pas chargé."
		effect = "Si ce message revient, supprime le dossier addons/zylann.voxel et relance la commande : elle le réinstalle."
	var terminal := TERMINAL_WINDOWS if system == "Windows" else TERMINAL
	return "%s\n\nFerme le jeu, ouvre %s dans le dossier du projet, puis lance :\n\n%s\n\n%s" % [cause, terminal, COMMAND, effect]


## Arrête tout derrière un écran plein qui dit quoi faire.
func show_problem(text: String) -> void:
	get_tree().paused = true
	add_child(_screen(text))


func _screen(text: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var back := ColorRect.new()
	back.color = BACKGROUND
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)
	var title := Label.new()
	title.text = "Waystone ne peut pas démarrer"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var body := Label.new()
	body.text = text
	body.add_theme_font_size_override("font_size", 18)
	body.add_theme_color_override("font_color", INK)
	var fit := func() -> void:
		body.custom_minimum_size.x = minf(TEXT_WIDTH, back.size.x - 2.0 * TEXT_MARGIN)
	back.resized.connect(fit)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(body)
	var quit := Button.new()
	quit.text = "Quitter"
	quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	quit.custom_minimum_size = Vector2(200, 44)
	for state in ["normal", "hover", "pressed"]:
		var face := StyleBoxFlat.new()
		face.bg_color = BACKGROUND if state == "hover" else BUTTON
		face.border_color = INK if state == "hover" else BUTTON_EDGE
		face.set_border_width_all(1)
		face.border_width_bottom = 1 if state == "pressed" else 3
		face.set_corner_radius_all(10)
		quit.add_theme_stylebox_override(state, face)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		quit.add_theme_color_override(state, INK)
	quit.pressed.connect(func() -> void: get_tree().quit(1))
	box.add_child(quit)
	# Le menu, derrière, ne doit pas prendre le clavier.
	quit.grab_focus.call_deferred()
	return layer
