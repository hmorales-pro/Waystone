extends Control
## Menu principal, posé sur un paysage du jeu. L'essentiel d'abord : un clic
## reprend le dernier monde joué (ou en commence un). Le reste est à une page
## de là, dans la même feuille : un autre monde (ceux qui existent, nom et seed
## d'un nouveau), jouer à plusieurs (héberger, rejoindre une adresse).
## Règles d'un nouveau monde (Balade ou Voyage, choisies à la création, puis
## fixes) ; « Mon Passeur… » (jalon 8) : l'apparence de son Passeur, gardée dans
## le profil local.
## Jalon 10 : pour un monde Voyage d'avant les forces du Passeur, un choix
## unique (garder les forces et l'appétit, ou Voyage sans forces ni appétit),
## réglé au premier lancement (WorldSave.settle_body_choice).
## « Touches » : la page de toutes les touches du jeu (KeysPanel).
## Lancé avec --essai-filon, le jeu passe le menu et ouvre un monde d'essai neuf
## (VeinTrial).

const GAME_SCENE := "res://scenes/game.tscn"
## Le paysage : une image du jeu, sans texte, son sujet à droite de la feuille.
## Refaite par tools/vues.gd (1920 × 1080, --qualite=haute,
## --essai=mer:847,3.2,1147:808.4,63.4,1127:42:0.71) puis Image.save_webp(…,
## true, 0.93). Absente (projet pas réimporté), un dégradé en tient lieu.
const LANDSCAPE := "res://client/menu/paysage.webp"
const LANDSCAPE_MAX_BYTES := 400_000
## La feuille : largeur, place laissée à gauche, au plus dans une petite fenêtre.
const CARD_WIDTH := 480.0
const LEFT_MARGIN := 72.0
const LEFT_MARGIN_PART := 0.06
const TOP_MARGIN := 16
## « Touches » et « Quitter », au coin bas droit de la fenêtre.
const CORNER_MARGIN := 24.0
## Titre : part de la hauteur de la fenêtre, bornée.
const TITLE_PART := 0.125
const TITLE_MIN := 52
const SUBTITLE_SIZE := 21
## Mondes montrés sans défiler, hauteur d'une ligne.
const WORLDS_SHOWN := 4
const WORLD_ROW_HEIGHT := 40.0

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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = UiStyle.theme()
	_dress()
	nickname_edit.max_length = WS.NICKNAME_MAX_LENGTH
	nickname_edit.text = Session.get_nickname()
	var worlds := WorldSave.known_worlds()
	world_name_edit.text = worlds[0] if not worlds.is_empty() else WS.DEFAULT_WORLD_NAME
	address_edit.text = Session.address
	world_name_edit.text_changed.connect(func(_t: String) -> void: _refresh_status())
	seed_edit.text_changed.connect(func(_t: String) -> void: _refresh_status())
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
	%WorldsButton.pressed.connect(_open_worlds)
	%TogetherButton.pressed.connect(func() -> void: show_page(%TogetherPage))
	for back: Button in [%WorldsBack, %TogetherBack, %ChooseButton]:
		back.pressed.connect(func() -> void: show_page(%HomePage))
	# Entrée dans un champ fait ce que dit le bouton d'à côté.
	for field: LineEdit in [world_name_edit, seed_edit]:
		field.text_submitted.connect(func(_t: String) -> void: show_page(%HomePage))
	address_edit.text_submitted.connect(func(_t: String) -> void:
		if not %JoinButton.disabled:
			_on_join())
	appearance_panel = AppearancePanel.new()
	appearance_panel.name = "AppearancePanel"
	add_child(appearance_panel)
	%PasseurButton.pressed.connect(open_appearance)
	appearance_panel.closed.connect(func(validated: bool) -> void:
		if validated:
			_say("Ton Passeur est prêt : on le verra ainsi dans tous les mondes."))
	keys_panel = KeysPanel.new()
	keys_panel.name = "KeysPanel"
	add_child(keys_panel)
	var balade: Label = %BaladeCard.get_node("Box/Description")
	balade.text = KeyLabels.fill(balade.text)
	%KeysButton.text = "Touches (%s)" % KeyLabels.of("toggle_keys")
	%KeysButton.pressed.connect(open_keys)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	_refresh_status()
	# Au clavier tout de suite ; le contour attend une touche. Une connexion vient
	# d'échouer : la page d'où on la retente.
	var failed_join := not Session.last_error.is_empty() and Session.last_mode == Session.Mode.JOIN
	show_page(%TogetherPage if failed_join else %HomePage)
	if failed_join:
		%JoinButton.grab_focus(true)
	if not Session.last_error.is_empty():
		_say(Session.last_error)
		Session.last_error = ""
	if VeinTrial.launch(Session):
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)


## Le paysage, le titre et la feuille, à la taille de la fenêtre.
func _dress() -> void:
	if ResourceLoader.exists(LANDSCAPE):
		%Landscape.texture = load(LANDSCAPE)
	else:
		var sea := GradientTexture2D.new()
		sea.gradient = Gradient.new()
		sea.gradient.set_color(0, UiStyle.SEA_TOP)
		sea.gradient.set_color(1, UiStyle.SEA_BOTTOM)
		sea.fill_to = Vector2(0.0, 1.0)
		%Landscape.texture = sea
	%Card.custom_minimum_size.x = CARD_WIDTH
	%Subtitle.add_theme_font_size_override("font_size", SUBTITLE_SIZE)
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	%Title.add_theme_font_size_override("font_size", clampi(roundi(size.y * TITLE_PART), TITLE_MIN, UiStyle.HERO))
	%Margin.add_theme_constant_override("margin_left", roundi(minf(LEFT_MARGIN, size.x * LEFT_MARGIN_PART)))
	for side in ["top", "bottom"]:
		%Margin.add_theme_constant_override("margin_" + side, TOP_MARGIN)
	%Corner.offset_right = -CORNER_MARGIN
	%Corner.offset_bottom = -CORNER_MARGIN
	%Corner.offset_left = %Corner.offset_right
	%Corner.offset_top = %Corner.offset_bottom


## Montre une page de la feuille (%HomePage, %WorldsPage, %TogetherPage) et y
## met le clavier. La ligne qui dit quel monde s'ouvre (et ce qui n'a pas
## marché) suit : en tête, ou sous les champs du nom et de la seed.
func show_page(page: Control) -> void:
	for p: Control in [%HomePage, %WorldsPage, %TogetherPage]:
		p.visible = p == page
	if status_label.get_parent() != page:
		status_label.reparent(page, false)
	page.move_child(status_label, %WorldRow.get_index() + 1 if page == %WorldsPage else 0)
	var first: Control = {%HomePage: %SoloButton, %WorldsPage: world_name_edit, %TogetherPage: %HostButton}[page]
	first.grab_focus(true)


## Les mondes qui existent, le dernier joué d'abord : un clic en ouvre un.
func _open_worlds() -> void:
	for c in %WorldList.get_children():
		%WorldList.remove_child(c)
		c.queue_free()
	var worlds := WorldSave.known_worlds()
	for w in worlds:
		var row := Button.new()
		row.name = "World_" + w.validate_node_name()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var stored := WorldSave.stored_rules(w)
		row.text = "%s — %s" % [w, stored.display_name() if stored != null else "illisible"]
		row.custom_minimum_size.y = WORLD_ROW_HEIGHT
		row.pressed.connect(open_world.bind(w))
		%WorldList.add_child(row)
	%WorldsBox.visible = not worlds.is_empty()
	var gap: int = %WorldList.get_theme_constant("separation")
	var shown := mini(worlds.size(), WORLDS_SHOWN)
	%Scroll.custom_minimum_size.y = shown * WORLD_ROW_HEIGHT + maxi(shown - 1, 0) * gap
	show_page(%WorldsPage)


## Reprend le monde `w` ; s'il reste un choix à faire (les forces), la première
## page le montre d'abord.
func open_world(w: String) -> void:
	world_name_edit.text = w
	_refresh_status()
	if body_choice.visible:
		show_page(%HomePage)
	else:
		_on_solo()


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


## Échap revient à la première page, même depuis un champ (qui la garderait).
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not %HomePage.visible and not appearance_panel.visible and not keys_panel.visible:
		show_page(%HomePage)
		get_viewport().set_input_as_handled()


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
	# Règles d'un monde existant : dites par la ligne du haut, plus à choisir.
	%RulesBox.visible = not existing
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


## La carte cochée a un contour épais et un papier plus clair.
func _style_cards() -> void:
	for pair: Array in [[%BaladeCard, balade_choice], [%VoyageCard, voyage_choice]]:
		(pair[0] as PanelContainer).theme_type_variation = UiStyle.CARD_CHOSEN if (pair[1] as CheckBox).button_pressed \
			else UiStyle.CARD


## Quel monde s'ouvre et avec quelles règles : une ligne discrète, sauf s'il ne
## peut pas l'être ou s'il vient d'une autre version.
func _refresh_status() -> void:
	var existing := WorldSave.exists(_world_name())
	body_choice.visible = existing and WorldSave.body_choice_due(_world_name())
	%SoloButton.text = "Continuer « %s »" % _world_name() if existing else "Commencer"
	%HostButton.text = "Héberger « %s »" % _world_name()
	if not existing:
		_set_rules_choice(false)
		var chosen_seed := seed_edit.text.strip_edges()
		_say("Nouveau monde « %s », seed %s." \
			% [_world_name(), "« %s »" % chosen_seed if not chosen_seed.is_empty() else "aléatoire"], false)
		return
	var stored := WorldSave.stored_rules(_world_name())
	_set_rules_choice(true, stored)
	var text := "Le monde « %s » existe, mais son fichier world.json est illisible : il ne pourra pas être ouvert (règles inconnues)." % _world_name()
	if stored != null:
		text = "Le monde « %s » existe : il sera repris (règles : %s, %s)." % [_world_name(), stored.display_name(), stored.summary()]
	var v := WorldSave.stored_worldgen_version(_world_name())
	var notice := WorldSave.version_notice(v) if v >= 0 else ""
	_say(text + ("\n" + notice if not notice.is_empty() else ""), stored == null or not notice.is_empty())


## La ligne en tête d'une page : `news`, ce qui vient de se passer ou n'a pas
## marché, plus grand et plus gras ; sinon discrète.
func _say(text: String, news := true) -> void:
	status_label.text = text
	status_label.theme_type_variation = UiStyle.NEWS_LABEL if news else UiStyle.NOTE_LABEL


func _set_buttons_enabled(enabled: bool) -> void:
	for b in [%SoloButton, %HostButton, %JoinButton]:
		b.disabled = not enabled


## Enregistre le pseudo saisi. Renvoie false (avec un message) s'il est invalide.
func _apply_nickname() -> bool:
	if Session.set_nickname(nickname_edit.text):
		nickname_edit.text = Session.get_nickname()
		return true
	_say("Pseudo invalide : %d à %d caractères (lettres, chiffres, espaces, « - », « _ »)." \
		% [WS.NICKNAME_MIN_LENGTH, WS.NICKNAME_MAX_LENGTH])
	show_page(%HomePage)
	nickname_edit.grab_focus()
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
		_say("Impossible d'ouvrir le port %d (erreur %d)." % [WS.DEFAULT_PORT, err])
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
		_say("Connexion impossible (erreur %d)." % err)
		return
	_connecting = true
	_set_buttons_enabled(false)
	_say("Connexion à %s…" % address)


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
	_say("Impossible de joindre l'hôte (adresse, port %d ou pare-feu ?)." % WS.DEFAULT_PORT)
