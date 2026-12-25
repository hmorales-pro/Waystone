class_name AppearancePanel
extends Control
## « Mon Passeur » (jalon 8), ouvert depuis le menu principal : l'apparence
## de son Passeur, la même dans tous les mondes. Personnalisation réduite :
## exactement les choix d'Appearance.choices_of (3 carrures, 3 coupes, 6
## peaux, 6 couleurs de cheveux, les 16 couleurs de la palette pour le
## manteau, l'écharpe et le pantalon), plus le souvenir porté (jalon 9,
## WS.SOUVENIRS) : seulement parmi ceux rapportés dans le profil (Session,
## section [souvenirs]) ; les autres boutons sont grisés, avec la contrée
## d'où on le rapporte au survol.
##
## - Aperçu 3D : un vrai Passeur dans un SubViewport qui a son propre monde
##   (lumière, environnement, sol), qui tourne lentement ; glisser pour le
##   tourner. Rendu seulement quand le panneau est ouvert. L'allure du jeu
##   l'habille et l'éclaire (Allure.habiller_apercu, regler_apercu) : ce que
##   l'on choisit est ce que l'on portera.
## - Au clavier : les flèches vont d'un choix à l'autre, Entrée le prend.
## - Chaque pastille a son nom (survol), et le choix courant est écrit à
##   droite de sa ligne : on ne choisit jamais par la couleur seule.
## - Conseil, sans blocage, si l'écharpe se voit peu sur le manteau
##   (Appearance.scarf_visible).
## - « Au hasard » (combinaisons contrastées seulement), « Allure de mon
##   pseudo » (Appearance.from_nickname), « Annuler », « Valider ». Ni le
##   hasard ni le pseudo ne changent le souvenir porté.
##
## Rien n'est écrit tant que le joueur ne valide pas : alors Session
## l'enregistre dans son profil local (section [apparence], écriture sûre).
## Le serveur la vérifie à chaque entrée dans un monde (request_join).

## Le panneau se ferme : `validated` si l'apparence a été enregistrée.
signal closed(validated: bool)

## Lignes : clé d'apparence, nom affiché.
const ROWS := [["build", "Carrure"], ["haircut", "Coupe"], ["skin", "Peau"], ["hair", "Cheveux"],
	["coat", "Manteau"], ["scarf", "Écharpe"], ["trousers", "Pantalon"], ["souvenir", "Souvenir"]]
## Lignes dont les choix sont des mots (les autres : des pastilles de couleur).
const WORD_ROWS := ["build", "haircut", "souvenir"]
## Lignes de mots trop longs pour un bouton : mot court sur le bouton
## (WS.SOUVENIR_LABELS), nom complet à droite comme pour les pastilles.
const SHORT_ROWS := ["souvenir"]
const NOT_BROUGHT_BACK := "%s — pas encore rapporté (%s)"
const SCARF_HINT := "L'écharpe se voit peu sur ce manteau."
## Mise en page (px) : aperçu, pastille, épaisseur du contour du choix,
## largeur des noms de ligne et du choix courant, marges.
const PREVIEW_SIZE := Vector2i(300, 400)
const SWATCH := 24.0
const SWATCH_GAP := 7
const ROW_NAME_WIDTH := 84.0
const CHOICE_NAME_WIDTH := 132.0
const BODY_GAP := 22
const SEPARATION := 10
const TITLE_STROKE_WIDTH := 150.0
## Aperçu : caméra (position, point visé), sol (rayon, épaisseur), lumière
## (angles, énergie) ; rotation lente (rad/s), glisser (rad par pixel).
const CAMERA_AT := Vector3(0.0, 1.15, 3.1)
const CAMERA_TARGET := Vector3(0.0, 0.92, 0.0)
const CAMERA_FOV := 40.0
const GROUND_RADIUS := 0.9
const GROUND_HEIGHT := 0.06
const SUN_ROTATION := Vector3(-0.8, 0.6, 0.0)
const SUN_ENERGY := 1.2
const AMBIENT_ENERGY := 0.6
const TURN_SPEED := 0.35
const DRAG_TURN := 0.012
## Cap de départ (rad) : le Passeur de trois quarts.
const START_YAW := 0.5

## Apparence en cours de choix (toujours valide).
var appearance := {}
## Pseudo pour « Allure de mon pseudo » (celui du menu).
var nickname := ""
var _viewport: SubViewport
var _turntable: Node3D
var _passeur: Passeur
var _env: Environment
var _sun: DirectionalLight3D
var _yaw := START_YAW
var _dragging := false
var _choice_names := {} # clé d'apparence -> Label
var _choice_buttons := {} # clé d'apparence -> {choix: Button}
## Souvenirs rapportés (clés), les seuls qu'on peut porter (avec « aucun »).
var _owned_souvenirs: Array = []
var _hint: Label
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = UiStyle.DUSK
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", SEPARATION)
	panel.add_child(box)
	box.add_child(UiStroke.title("Mon Passeur", TITLE_STROKE_WIDTH))
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", BODY_GAP)
	box.add_child(body)
	body.add_child(_build_preview())
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", SEPARATION)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(rows)
	for row: Array in ROWS:
		rows.add_child(_build_row(row[0], row[1]))
	_hint = UiStyle.label("", UiStyle.AWAY_LABEL)
	_hint.name = "ScarfHint"
	rows.add_child(_hint)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", SEPARATION)
	box.add_child(buttons)
	for b: Array in [["RandomButton", "Au hasard", randomize_look], ["NicknameButton", "Allure de mon pseudo",
			use_nickname_look], ["CancelButton", "Annuler", cancel], ["ValidateButton", "Valider", validate]]:
		var button := Button.new()
		button.name = b[0]
		button.text = b[1]
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if b[0] == "ValidateButton":
			button.theme_type_variation = UiStyle.PRIMARY_BUTTON
		button.pressed.connect(b[2])
		buttons.add_child(button)
	_rng.randomize()


## Aperçu 3D : un monde à lui (own_world_3d), rendu seulement à l'écran.
func _build_preview() -> Control:
	var container := SubViewportContainer.new()
	container.name = "Preview"
	container.stretch = true
	container.custom_minimum_size = PREVIEW_SIZE
	container.mouse_filter = Control.MOUSE_FILTER_STOP
	container.tooltip_text = "Glisser pour tourner"
	container.gui_input.connect(_on_preview_input)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.size = PREVIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.transparent_bg = true # le ciel est peint derrière
	container.add_child(_viewport)
	var env := Environment.new()
	_env = env
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiStyle.CREAM
	env.ambient_light_energy = AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation = SUN_ROTATION
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	_sun = sun
	_viewport.add_child(sun)
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = GROUND_RADIUS
	disc.bottom_radius = GROUND_RADIUS
	disc.height = GROUND_HEIGHT
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = UiStyle.MOSS
	disc.material = ground_mat
	ground.mesh = disc
	ground.position.y = -GROUND_HEIGHT / 2.0
	_viewport.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = CAMERA_FOV
	_viewport.add_child(cam)
	cam.look_at_from_position(CAMERA_AT, CAMERA_TARGET)
	_turntable = Node3D.new()
	_turntable.name = "Plateau"
	_viewport.add_child(_turntable)
	# Une vignette aux coins ronds, comme la feuille.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.SKY_TOP, UiStyle.CARD_RADIUS))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var sky := TextureRect.new()
	sky.texture = UiStyle.wash(UiStyle.SKY_TOP, UiStyle.SKY_BOTTOM)
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.add_child(sky)
	frame.add_child(container)
	return frame


## Une ligne : son nom, ses choix (mots ou pastilles, chacun nommé au
## survol), et, pour les pastilles seulement, le nom du choix courant à
## droite (les mots se lisent déjà sur le bouton enfoncé : pas de doublon).
func _build_row(key: String, title: String) -> Control:
	var row := HBoxContainer.new()
	row.name = "Row_" + key
	row.add_theme_constant_override("separation", 4 if key in WORD_ROWS else SWATCH_GAP)
	var label := UiStyle.label(title, UiStyle.SOFT_LABEL)
	label.custom_minimum_size.x = ROW_NAME_WIDTH
	row.add_child(label)
	var buttons := {}
	for choice: String in Appearance.choices_of(key):
		var b := Button.new()
		b.name = choice.validate_node_name()
		b.tooltip_text = Appearance.name_of(choice)
		b.theme_type_variation = UiStyle.CHOICE_BUTTON
		if key in SHORT_ROWS:
			b.text = str(WS.SOUVENIR_LABELS.get(choice, Appearance.name_of(choice)))
			b.toggle_mode = true
		elif key in WORD_ROWS:
			b.text = Appearance.name_of(choice)
			b.toggle_mode = true
		else:
			b.custom_minimum_size = Vector2(SWATCH, SWATCH)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: set_choice(key, choice))
		row.add_child(b)
		buttons[choice] = b
	_choice_buttons[key] = buttons
	if key in WORD_ROWS and key not in SHORT_ROWS:
		return row
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 8.0
	row.add_child(spacer)
	var current := Label.new()
	current.name = "Choix"
	current.custom_minimum_size.x = CHOICE_NAME_WIDTH
	row.add_child(current)
	_choice_names[key] = current
	return row


## Ouvre le panneau sur l'apparence `a` (rendue valide), pour le pseudo
## `p_nickname` (« Allure de mon pseudo ») ; `owned` : souvenirs rapportés
## (Session.get_souvenirs().keys()), un souvenir porté mais pas rapporté
## redevient « aucun ».
func open(a: Dictionary, p_nickname: String, owned: Array = []) -> void:
	nickname = p_nickname
	_owned_souvenirs = owned.duplicate()
	appearance = Appearance.sanitize(a, nickname)
	if not can_wear(appearance["souvenir"]):
		appearance["souvenir"] = WS.SOUVENIR_NONE
	_yaw = START_YAW
	visible = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if VisualSettings.relief():
		VisualSettings.allure().regler_apercu(_env, _sun)
	_refresh()
	(_choice_buttons["build"][appearance["build"]] as Button).grab_focus(true)


func _close(validated: bool) -> void:
	visible = false
	_dragging = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _passeur != null:
		_passeur.free()
		_passeur = null
	closed.emit(validated)


## Change un choix (clé d'apparence, choix de choices_of) ; un choix inconnu,
## ou un souvenir pas encore rapporté, ne change rien.
func set_choice(key: String, choice: String) -> void:
	if not Appearance.choices_of(key).has(choice) or (key == "souvenir" and not can_wear(choice)):
		return
	appearance[key] = choice
	_refresh()


## Vrai si le souvenir `key` peut être porté : « aucun », ou rapporté.
func can_wear(key: String) -> bool:
	return key == WS.SOUVENIR_NONE or _owned_souvenirs.has(key)


## « Au hasard » : une combinaison contrastée (l'écharpe se voit), le même
## souvenir.
func randomize_look() -> void:
	_keep_souvenir(Appearance.random_contrasted(_rng))


## « Allure de mon pseudo » : l'apparence tirée du pseudo, le même souvenir.
func use_nickname_look() -> void:
	_keep_souvenir(Appearance.from_nickname(nickname))


func _keep_souvenir(a: Dictionary) -> void:
	a["souvenir"] = appearance.get("souvenir", WS.SOUVENIR_NONE)
	appearance = a
	_refresh()


func cancel() -> void:
	_close(false)


## « Valider » : enregistrée dans le profil local (Session), puis fermé.
func validate() -> void:
	var session := get_node_or_null("/root/Session")
	if session != null:
		session.set_appearance(appearance)
	_close(true)


## Texte du conseil sur l'écharpe ("" : elle se voit bien).
func hint_text() -> String:
	return _hint.text


## Nom du choix courant écrit à droite de la ligne `key` ("" : ligne de mots
## courts, sans nom à droite).
func choice_text(key: String) -> String:
	var l: Label = _choice_names.get(key)
	return l.text if l != null else ""


## Le Passeur affiché dans l'aperçu (tests, captures).
func preview_passeur() -> Passeur:
	return _passeur


func _refresh() -> void:
	for key: String in _choice_buttons:
		var buttons: Dictionary = _choice_buttons[key]
		for choice: String in buttons:
			_style_choice(key, choice, buttons[choice], choice == appearance[key])
		if _choice_names.has(key):
			(_choice_names[key] as Label).text = _name_beside(key, appearance[key])
	_hint.text = "" if Appearance.scarf_visible(appearance) else SCARF_HINT
	_rebuild_passeur()


## Le nom entier du choix, s'il en dit plus que son bouton (« Gland » : « Gland de
## bois » ; « Aucun » : rien à ajouter).
static func _name_beside(key: String, choice: String) -> String:
	var full := Appearance.name_of(choice)
	return "" if key in SHORT_ROWS and WS.SOUVENIR_LABELS.get(choice) == full else full


func _style_choice(key: String, choice: String, b: Button, selected: bool) -> void:
	if key == "souvenir":
		b.disabled = not can_wear(choice)
		b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
		b.tooltip_text = Appearance.name_of(choice) if can_wear(choice) else NOT_BROUGHT_BACK % [
			Appearance.name_of(choice), CarnetContent.name_of(Journal.CONTREES, Souvenirs.region_of(choice))]
	if key in WORD_ROWS:
		b.set_pressed_no_signal(selected)
		return
	# Appearance.colors_of a les mêmes clés : skin, hair, coat, scarf, trousers.
	var color: Color = Appearance.colors_of(_with(key, choice))[key]
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, UiStyle.swatch(color, SWATCH, selected, state == "hover"))
	b.add_theme_stylebox_override("focus", UiStyle.swatch_focus(SWATCH))


## L'apparence en cours avec `choice` pour la clé `key` (couleur d'une pastille).
func _with(key: String, choice: String) -> Dictionary:
	var a := appearance.duplicate()
	a[key] = choice
	return a


func _rebuild_passeur() -> void:
	if _passeur != null and _passeur.appearance == appearance:
		return
	if _passeur != null:
		_passeur.free()
	_passeur = Passeur.new()
	_passeur.name = "Passeur"
	_turntable.add_child(_passeur)
	_passeur.setup(appearance.duplicate())


func _process(delta: float) -> void:
	if not visible or _passeur == null:
		return
	if not _dragging:
		_yaw += TURN_SPEED * delta
	_turntable.rotation.y = _yaw
	_passeur.update_motion(delta, {})
	if VisualSettings.relief():
		VisualSettings.allure().habiller_apercu(_passeur)


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = (event as InputEventMouseButton).pressed
	elif event is InputEventMouseMotion and _dragging:
		_yaw += (event as InputEventMouseMotion).relative.x * DRAG_TURN


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		cancel()
		get_viewport().set_input_as_handled()
