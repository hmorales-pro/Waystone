extends Control
## Menu principal : Solo, Héberger, Rejoindre ; règles d'un nouveau monde
## (Balade ou Voyage, choisies à la création, puis fixes) ; « Mon Passeur… »
## (jalon 8) : l'apparence de son Passeur, gardée dans le profil local.
## Jalon 10 : pour un monde Voyage d'avant les forces du Passeur, un choix
## unique (garder les forces et l'appétit, ou Voyage sans forces ni appétit),
## réglé au premier lancement (WorldSave.settle_body_choice).
## « Touches » : la page de toutes les touches du jeu (KeysPanel) ; « Image » : la
## qualité, la définition et le nombre d'images (ImagePanel).
## Lancé avec --essai-filon, le jeu passe le menu et ouvre un monde d'essai neuf
## (VeinTrial).

const GAME_SCENE := "res://scenes/game.tscn"
## Opacité des cartes de règles quand le monde existe (choix désactivé).
const RULES_DISABLED_ALPHA := 0.55
## Cartes des règles : fond, bordure (choisie ou non), marge intérieure,
## arrondi.
const CARD_COLOR := Color(0, 0, 0, 0.22)
const CARD_BORDER := Color(1, 1, 1, 0.12)
const CARD_BORDER_SELECTED := Color(1, 1, 1, 0.75)
const CARD_MARGIN := 10.0
const CARD_RADIUS := 6

@onready var nickname_edit: LineEdit = %Nickname
@onready var world_name_edit: LineEdit = %WorldName
@onready var seed_edit: LineEdit = %Seed
@onready var address_edit: LineEdit = %Address
@onready var status_label: Label = %Status
@onready var balade_choice: CheckBox = %BaladeChoice
@onready var voyage_choice: CheckBox = %VoyageChoice
@onready var body_choice: Control = %BodyChoice
@onready var keep_body_choice: CheckBox = %KeepBody
@onready var no_body_choice: CheckBox = %NoBody

## « Mon Passeur » (AppearancePanel), par-dessus le menu.
var appearance_panel: AppearancePanel
## La page des touches, par-dessus le menu.
var keys_panel: KeysPanel
var _connecting := false
## Règles choisies pour un nouveau monde (gardées quand le nom saisi passe
## par un monde existant, dont le choix montre alors les règles).
var _chosen_rules: String = WS.RULES_DEFAULT


func _ready() -> void:
	ScreenScale.install(get_window())
	ImageKeeper.install(get_window())
	ImageReport.install(get_window())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	nickname_edit.max_length = WS.NICKNAME_MAX_LENGTH
	nickname_edit.text = Session.get_nickname()
	world_name_edit.text = WS.DEFAULT_WORLD_NAME
	address_edit.text = Session.address
	world_name_edit.text_changed.connect(func(_t: String) -> void: _refresh_status())
	var group := ButtonGroup.new()
	balade_choice.button_group = group
	voyage_choice.button_group = group
	var body_group := ButtonGroup.new()
	keep_body_choice.button_group = body_group
	no_body_choice.button_group = body_group
	_show_rules(WS.RULES_DEFAULT)
	balade_choice.toggled.connect(func(on: bool) -> void:
		if on and not balade_choice.disabled:
			_chosen_rules = WS.RULES_BALADE
		_style_cards())
	voyage_choice.toggled.connect(func(on: bool) -> void:
		if on and not voyage_choice.disabled:
			_chosen_rules = WS.RULES_VOYAGE
		_style_cards())
	# Un clic n'importe où sur une carte la choisit.
	for pair: Array in [[%BaladeCard, balade_choice], [%VoyageCard, voyage_choice]]:
		var card: Control = pair[0]
		var choice: CheckBox = pair[1]
		card.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT \
					and not choice.disabled:
				choice.button_pressed = true
				card.accept_event())
	%SoloButton.pressed.connect(_on_solo)
	%HostButton.pressed.connect(_on_host)
	%JoinButton.pressed.connect(_on_join)
	%QuitButton.pressed.connect(func() -> void: get_tree().quit())
	appearance_panel = AppearancePanel.new()
	appearance_panel.name = "AppearancePanel"
	add_child(appearance_panel)
	%PasseurButton.pressed.connect(open_appearance)
	appearance_panel.closed.connect(func(validated: bool) -> void:
		if validated:
			status_label.text = "Ton Passeur est prêt : on le verra ainsi dans tous les mondes.")
	keys_panel = KeysPanel.new()
	keys_panel.name = "KeysPanel"
	add_child(keys_panel)
	var balade: Label = $Center/Panel/Rules/BaladeCard/Box/Description
	balade.text = KeyLabels.fill(balade.text)
	%KeysButton.text = "Touches (%s)" % KeyLabels.of("toggle_keys")
	%KeysButton.pressed.connect(open_keys)
	ImagePanel.attach(%KeysButton, self, false)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	_refresh_status()
	if not Session.last_error.is_empty():
		status_label.text = Session.last_error
		Session.last_error = ""
	await ImageTrial.before_playing(self) # au premier lancement ; sinon, revient tout de suite
	if VeinTrial.launch(Session):
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)


## « Mon Passeur… » : le panneau s'ouvre sur l'apparence du profil (ou
## l'allure du pseudo saisi, s'il n'y en a pas encore), avec les souvenirs
## rapportés du profil.
func open_appearance() -> void:
	var typed := Nickname.normalize(nickname_edit.text)
	var nick := typed if not typed.is_empty() else Session.get_nickname()
	var a := Session.get_appearance() if Session.has_appearance() else Appearance.from_nickname(nick)
	appearance_panel.open(a, nick, Session.get_souvenirs().keys())


## La page des touches, sans monde ouvert ; « Revoir l'aide » y vaut pour la
## prochaine partie.
func open_keys() -> void:
	keys_panel.open(null, GestureLessons.new(Session))


## La touche de la page des touches, quand on n'écrit pas dans un champ (il la
## garde alors pour lui).
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_keys") and not appearance_panel.visible:
		open_keys()
		get_viewport().set_input_as_handled()


func _world_name() -> String:
	var n := world_name_edit.text.strip_edges().validate_filename()
	return n if not n.is_empty() else WS.DEFAULT_WORLD_NAME


## Préréglage des règles choisi pour un nouveau monde.
func selected_rules() -> String:
	return _chosen_rules


## Vrai si l'hôte a choisi « Voyage sans forces ni appétit » pour un monde
## Voyage d'avant les forces du Passeur (choix montré seulement alors).
func without_body() -> bool:
	return body_choice.visible and no_body_choice.button_pressed


## Choix des règles : actif pour un nouveau monde (`existing` faux) ; pour
## un monde existant, désactivé et montrant ses règles (`stored`, lues sans
## charger le monde), ou aucune carte cochée si elles sont inconnues
## (`stored` null : world.json illisible).
func _set_rules_choice(existing: bool, stored: WorldRules = null) -> void:
	for choice: CheckBox in [balade_choice, voyage_choice]:
		choice.disabled = existing
	%Rules.modulate.a = RULES_DISABLED_ALPHA if existing else 1.0
	if not existing:
		_show_rules(_chosen_rules)
	else:
		_show_rules(stored.preset if stored != null else "")


## Coche la carte du préréglage `preset` (aucune s'il est inconnu : monde
## d'une version plus récente).
func _show_rules(preset: String) -> void:
	var group := balade_choice.button_group
	group.allow_unpress = true
	balade_choice.set_pressed_no_signal(preset == WS.RULES_BALADE)
	voyage_choice.set_pressed_no_signal(preset == WS.RULES_VOYAGE)
	group.allow_unpress = false
	_style_cards()


## Fond et bordure des cartes de règles : la carte cochée est soulignée.
func _style_cards() -> void:
	for pair: Array in [[%BaladeCard, balade_choice], [%VoyageCard, voyage_choice]]:
		var style := StyleBoxFlat.new()
		style.bg_color = CARD_COLOR
		style.border_color = CARD_BORDER_SELECTED if (pair[1] as CheckBox).button_pressed else CARD_BORDER
		style.set_border_width_all(2)
		style.set_corner_radius_all(CARD_RADIUS)
		style.set_content_margin_all(CARD_MARGIN)
		(pair[0] as PanelContainer).add_theme_stylebox_override("panel", style)


func _refresh_status() -> void:
	body_choice.visible = WorldSave.exists(_world_name()) and WorldSave.body_choice_due(_world_name())
	if WorldSave.exists(_world_name()):
		var stored := WorldSave.stored_rules(_world_name())
		_set_rules_choice(true, stored)
		if stored != null:
			status_label.text = "Le monde « %s » existe : il sera repris (règles : %s, %s)." \
				% [_world_name(), stored.display_name(), stored.summary()]
		else:
			status_label.text = "Le monde « %s » existe, mais son fichier world.json est illisible : il ne pourra pas être ouvert (règles inconnues)." % _world_name()
		var v := WorldSave.stored_worldgen_version(_world_name())
		if v >= 0:
			var notice := WorldSave.version_notice(v)
			if not notice.is_empty():
				status_label.text += "\n" + notice
	else:
		_set_rules_choice(false)
		status_label.text = "Nouveau monde. Seed vide = aléatoire."


func _set_buttons_enabled(enabled: bool) -> void:
	for b in [%SoloButton, %HostButton, %JoinButton]:
		b.disabled = not enabled


## Enregistre le pseudo saisi. Renvoie false (avec un message) s'il est invalide.
func _apply_nickname() -> bool:
	if Session.set_nickname(nickname_edit.text):
		nickname_edit.text = Session.get_nickname()
		return true
	status_label.text = "Pseudo invalide : %d à %d caractères (lettres, chiffres, espaces, « - », « _ »)." \
		% [WS.NICKNAME_MIN_LENGTH, WS.NICKNAME_MAX_LENGTH]
	return false


func _on_solo() -> void:
	if not _apply_nickname():
		return
	Session.start_solo(_world_name(), SeedUtil.parse(seed_edit.text), selected_rules(), without_body())
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_host() -> void:
	if not _apply_nickname():
		return
	var err := Session.start_host(_world_name(), SeedUtil.parse(seed_edit.text), WS.DEFAULT_PORT, selected_rules(),
		without_body())
	if err != OK:
		status_label.text = "Impossible d'ouvrir le port %d (erreur %d)." % [WS.DEFAULT_PORT, err]
		return
	get_tree().change_scene_to_file(GAME_SCENE)


## On reste sur le menu pendant la connexion : la partie ne se charge qu'une
## fois l'hôte joignable.
func _on_join() -> void:
	if not _apply_nickname():
		return
	var address := address_edit.text.strip_edges()
	var err := Session.join(address)
	if err != OK:
		status_label.text = "Connexion impossible (erreur %d)." % err
		return
	_connecting = true
	_set_buttons_enabled(false)
	status_label.text = "Connexion à %s…" % address


func _on_connected() -> void:
	if _connecting:
		_connecting = false
		get_tree().change_scene_to_file(GAME_SCENE)


func _on_connection_failed() -> void:
	if not _connecting:
		return
	_connecting = false
	Session.stop()
	_set_buttons_enabled(true)
	status_label.text = "Impossible de joindre l'hôte (adresse, port %d ou pare-feu ?)." % WS.DEFAULT_PORT
