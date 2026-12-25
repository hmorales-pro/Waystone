extends Node
## Contrôle au démarrage. Deux oublis laissent la partie sur un écran gris :
## le module natif Voxel Tools (addons/zylann.voxel), qui n'est pas dans le
## dépôt, et l'import du projet après une mise à jour (Godot ne connaît pas
## encore les nouvelles classes). On le dit clairement, avec la commande à
## lancer, avant que le menu ne soit utilisable.
##
## Dans la version à télécharger, il n'y a ni projet ni commande : s'il manque
## quelque chose, c'est un fichier resté dans l'archive ou perdu en route ; s'il est là
## et ne se charge pas, c'est l'ordinateur qui le bloque (le jeu n'est pas signé). Une
## carte graphique trop ancienne se dit aussi : Godot prend alors de lui-même son
## dessin le plus simple, et le joueur croirait que le jeu est ainsi.
##
## Premier autoload, et sans aucune classe du projet (WS, Session…) : il doit
## se charger même quand elles ne se chargent plus.

const MODULE_CLASS := "VoxelTerrain"
const MODULE_FILE := "res://addons/zylann.voxel/voxel.gdextension"
## Début du nom de sa bibliothèque, à côté du programme dans la version à télécharger.
const MODULE_LIBRARY := "libvoxel."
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
## Il est là, mais l'ordinateur n'en veut pas.
const PACKAGE_BLOCKED := "L'ordinateur a bloqué un fichier du jeu : celui qui dessine le terrain."
const PACKAGE_UNBLOCK_MAC := "Ferme le jeu. Dans Réglages Système, « Confidentialité et sécurité », descends jusqu'à « Sécurité », clique sur « Ouvrir quand même », puis rouvre Waystone.\n\nSi cette ligne n'y est pas, mets macOS à jour : le tien est peut-être trop ancien."
const PACKAGE_UNBLOCK_WINDOWS := "Ferme le jeu et ouvre Sécurité Windows, « Protection contre les virus et menaces », « Historique de protection » : si un fichier de Waystone y est, autorise-le.\n\nSi Windows parle de son « Contrôle intelligent des applications », il n'accepte que les jeux signés, et celui-ci ne l'est pas."
const PACKAGE_WORLDS := "Tes mondes ne risquent rien : ils sont rangés ailleurs."
## Le dessin le plus simple de Godot, qu'il prend quand la carte graphique ne sait pas
## faire mieux (WS.RENDERER_COMPATIBILITY).
const PLAIN_RENDERER := "gl_compatibility"
const PLAIN_TITLE := "Waystone sera plus simple ici"
const PLAIN_TEXT := "La carte graphique de cet ordinateur ne sait pas dessiner le jeu comme il est. Tu peux jouer quand même : tout y est, mais le pays se montre en blocs, sans sa peinture."
const PLAIN_FIX := "Si l'ordinateur est récent, mets-le à jour, puis rouvre le jeu."
const PLAIN_FIX_WINDOWS := "Si l'ordinateur est récent, mets à jour le pilote de sa carte graphique (Windows Update, « Options avancées », « Mises à jour facultatives »), puis rouvre le jeu."
const TITLE := "Waystone ne peut pas démarrer"
const QUIT := "Quitter"
const PLAY := "Jouer quand même"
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
	var packaged := OS.has_feature("template")
	var present := library_beside(OS.get_executable_path().get_base_dir()) if packaged else FileAccess.file_exists(MODULE_FILE)
	var text := problem(loaded, present, loaded and compiles(GAME_SCRIPT))
	if text.is_empty():
		if packaged and DisplayServer.get_name() != "headless":
			var plain := plainer(RenderingServer.get_current_rendering_method())
			if not plain.is_empty():
				show_problem(plain, PLAIN_TITLE, true)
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


## Vrai si la bibliothèque du module est là où la version à télécharger la range, d'après
## le dossier du programme : à côté de lui, ou dans Frameworks sur Mac.
static func library_beside(folder: String) -> bool:
	for place in [folder, folder.path_join("../Frameworks")]:
		if DirAccess.dir_exists_absolute(place):
			for file in DirAccess.get_files_at(place) + DirAccess.get_directories_at(place):
				if file.begins_with(MODULE_LIBRARY):
					return true
	return false


## Ce qu'il faut dire du dessin choisi par Godot (`method`), vide si c'est le bon.
static func plainer(method: String, system := OS.get_name()) -> String:
	return "%s\n\n%s" % [PLAIN_TEXT, PLAIN_FIX_WINDOWS if system == "Windows" else PLAIN_FIX] if method == PLAIN_RENDERER else ""


## Texte à montrer, vide si tout va bien. `loaded` : le module est chargé ;
## `present` : son dossier est dans le projet, ou sa bibliothèque à côté du programme ;
## `compiled` : la partie se compile ;
## `system` : celui de l'ordinateur ; `packaged` : la version à télécharger.
static func problem(loaded: bool, present: bool, compiled: bool, system := OS.get_name(), packaged := OS.has_feature("template")) -> String:
	if loaded and compiled:
		return ""
	if packaged:
		var unblock: String = {"macOS": PACKAGE_UNBLOCK_MAC, "Windows": PACKAGE_UNBLOCK_WINDOWS}.get(system, PACKAGE_FIX)
		if present and not loaded:
			return "%s\n\n%s\n\n%s" % [PACKAGE_BLOCKED, unblock, PACKAGE_WORLDS]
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


## Arrête tout derrière un écran plein qui dit quoi faire. `may_play` : le jeu peut
## s'ouvrir quand même.
func show_problem(text: String, title := TITLE, may_play := false) -> void:
	get_tree().paused = true
	add_child(_screen(text, title, may_play))


func _screen(text: String, heading: String, may_play: bool) -> CanvasLayer:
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
	title.text = heading
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var body := Label.new()
	# Une ligne ne se coupe ni dans des guillemets vides, ni devant « : ».
	body.text = text.replace("« ", "«\u00a0").replace(" »", "\u00a0»").replace(" :", "\u00a0:")
	body.add_theme_font_size_override("font_size", 18)
	body.add_theme_color_override("font_color", INK)
	var fit := func() -> void:
		body.custom_minimum_size.x = minf(TEXT_WIDTH, back.size.x - 2.0 * TEXT_MARGIN)
	back.resized.connect(fit)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(body)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	if may_play:
		buttons.add_child(_button(PLAY, func() -> void:
			layer.queue_free()
			get_tree().paused = false))
	buttons.add_child(_button(QUIT, func() -> void: get_tree().quit(1)))
	# Le menu, derrière, ne doit pas prendre le clavier.
	(buttons.get_child(0) as Button).grab_focus.call_deferred()
	return layer


func _button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(200, 44)
	for state in ["normal", "hover", "pressed"]:
		var face := StyleBoxFlat.new()
		face.bg_color = BACKGROUND if state == "hover" else BUTTON
		face.border_color = INK if state == "hover" else BUTTON_EDGE
		face.set_border_width_all(1)
		face.border_width_bottom = 1 if state == "pressed" else 3
		face.set_corner_radius_all(10)
		button.add_theme_stylebox_override(state, face)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, INK)
	button.pressed.connect(on_pressed)
	return button
