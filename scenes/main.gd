extends Control
## Menu principal, posé sur un paysage du jeu. L'essentiel d'abord : un clic
## reprend le dernier monde joué (ou en commence un). Le reste est à une page
## de là, dans la même feuille : un autre monde (ceux qui existent, nom et graine
## d'un nouveau), jouer à plusieurs (héberger, rejoindre une adresse).
## Un seul monde est choisi (`_world`), et c'est lui que les deux pages ouvrent :
## sa fiche (règles d'un monde neuf, choix des forces) et le pseudo suivent la page
## montrée, pour qu'aucun bouton n'engage ce qu'on n'a pas sous les yeux.
## Règles d'un nouveau monde (Balade ou Voyage, choisies à la création, puis
## fixes) ; « Mon Passeur… » (jalon 8) : l'apparence de son Passeur, gardée dans
## le profil local.
## Jalon 10 : pour un monde Voyage d'avant les forces du Passeur, un choix
## unique (garder les forces et l'appétit, ou Voyage sans forces ni appétit),
## réglé au premier lancement (WorldSave.settle_body_choice).
## « Touches » : la page de toutes les touches du jeu (KeysPanel) ; « Image » : la
## qualité, la définition et le nombre d'images (ImagePanel).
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
## « Touches », « Image » et « Quitter », au coin bas droit de la fenêtre.
const CORNER_MARGIN := 24.0
## À côté, le numéro de version, si la fenêtre a au moins cette largeur.
const VERSION_ROOM := 1000.0
## Titre : part de la hauteur de la fenêtre, bornée.
const TITLE_PART := 0.125
const TITLE_MIN := 52
const SUBTITLE_SIZE := 21
## Mondes montrés sans défiler, hauteur d'une ligne.
const WORLDS_SHOWN := 4
const WORLD_ROW_HEIGHT := 40.0
## Titre de l'hôte, sans et avec les règles d'un monde neuf à choisir dessous.
const HOST_TITLE := "Chez toi"
const HOST_TITLE_NEW := "Chez toi, règles choisies pour de bon"
const PASSEUR_READY := "Ton Passeur est prêt : on le verra ainsi dans tous les mondes."
## Hauteur de la feuille dans la plus petite fenêtre (elle défile).
const SHEET_MIN := 160.0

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
## La qualité, la définition et le nombre d'images, par-dessus le menu.
var image_panel: ImagePanel
var _version: Label
var _connecting := false
## Le monde choisi, et la page d'où l'on est allé en chercher un autre.
var _world := ""
var _worlds_for: Control
var _world_before := ""
## Règles choisies pour un nouveau monde (gardées quand le nom saisi passe
## par un monde existant, dont le choix montre alors les règles).
var _chosen_rules: String = WS.RULES_DEFAULT


func _ready() -> void:
	ScreenScale.install(get_window())
	ImageKeeper.install(get_window())
	ImageReport.install(get_window())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = UiStyle.theme()
	_dress()
	nickname_edit.max_length = WS.NICKNAME_MAX_LENGTH
	nickname_edit.text = Session.get_nickname()
	_worlds_for = %HomePage
	_world = last_world(WorldSave.known_worlds())
	if _world.is_empty():
		_world = _fresh_name()
	address_edit.text = Session.address
	for field: LineEdit in [world_name_edit, seed_edit]:
		field.text_changed.connect(func(_t: String) -> void: _choose_new())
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
	%HostWorldsButton.pressed.connect(_open_worlds)
	%TogetherButton.pressed.connect(func() -> void: show_page(%TogetherPage))
	%TogetherBack.pressed.connect(func() -> void: show_page(%HomePage))
	%WorldsBack.pressed.connect(_leave_worlds)
	%ChooseButton.pressed.connect(_take_new)
	# Entrée dans un champ fait ce que dit le bouton d'à côté.
	for field: LineEdit in [world_name_edit, seed_edit]:
		field.text_submitted.connect(func(_t: String) -> void: _take_new())
	address_edit.text_submitted.connect(func(_t: String) -> void:
		if not %JoinButton.disabled:
			_on_join())
	appearance_panel = AppearancePanel.new()
	appearance_panel.name = "AppearancePanel"
	add_child(appearance_panel)
	%PasseurButton.pressed.connect(open_appearance)
	appearance_panel.closed.connect(func(validated: bool) -> void:
		%PasseurButton.grab_focus(true)
		if validated:
			_say_passeur_ready())
	keys_panel = KeysPanel.new()
	keys_panel.name = "KeysPanel"
	add_child(keys_panel)
	keys_panel.closed.connect(func() -> void: %KeysButton.grab_focus(true))
	image_panel = ImagePanel.new()
	image_panel.name = "ImagePanel"
	add_child(image_panel)
	%ImageButton.pressed.connect(image_panel.open)
	image_panel.closed.connect(func() -> void: %ImageButton.grab_focus(true))
	# Sous un panneau, le menu ne prend plus le clavier.
	for panel: Control in [appearance_panel, keys_panel, image_panel]:
		panel.visibility_changed.connect(_keep_keyboard)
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
	await ImageTrial.before_playing(self) # au premier lancement ; sinon, revient tout de suite
	if get_viewport().gui_get_focus_owner() == null:
		_first_choice().grab_focus(true) # l'essai a caché le menu : le clavier revient
	if VeinTrial.launch(Session):
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)


## Le paysage, le titre et la feuille, à la taille de la fenêtre.
func _dress() -> void:
	if ResourceLoader.exists(LANDSCAPE):
		%Landscape.texture = load(LANDSCAPE)
	else:
		%Landscape.texture = UiStyle.wash(UiStyle.SEA_TOP, UiStyle.SEA_BOTTOM)
	%Card.custom_minimum_size.x = CARD_WIDTH
	%Subtitle.add_theme_font_size_override("font_size", SUBTITLE_SIZE)
	_version = Label.new()
	_version.name = "Version"
	_version.text = "Version %s" % ProjectSettings.get_setting("application/config/version")
	_version.theme_type_variation = UiStyle.WORLD_SMALL
	%Corner.add_child(_version)
	%Corner.move_child(_version, 0)
	resized.connect(_fit)
	%Pages.minimum_size_changed.connect(_fit_sheet, CONNECT_DEFERRED)
	_fit()


## La feuille ne dépasse jamais de la fenêtre : trop haute, elle défile.
func _fit_sheet() -> void:
	var above := 0.0
	for c: Control in [%Title, %Subtitle]:
		if not c.visible:
			continue
		above += c.get_combined_minimum_size().y + %Column.get_theme_constant("separation")
	var paper := (%Card.get_theme_stylebox("panel") as StyleBox).get_minimum_size().y
	%Sheet.custom_minimum_size.y = minf(%Pages.get_combined_minimum_size().y, maxf(size.y - 2.0 * TOP_MARGIN - above - paper, SHEET_MIN))


## Vrai si un panneau est ouvert sur le menu.
func _is_covered() -> bool:
	return appearance_panel.visible or keys_panel.visible or image_panel.visible


func _keep_keyboard() -> void:
	var covered := _is_covered()
	for c: Control in [%Margin, %Corner]:
		c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if covered else Control.FOCUS_BEHAVIOR_INHERITED


func _fit() -> void:
	%Title.add_theme_font_size_override("font_size", clampi(roundi(size.y * TITLE_PART), TITLE_MIN, UiStyle.HERO))
	%Margin.add_theme_constant_override("margin_left", roundi(minf(LEFT_MARGIN, size.x * LEFT_MARGIN_PART)))
	for side in ["top", "bottom"]:
		%Margin.add_theme_constant_override("margin_" + side, TOP_MARGIN)
	%Corner.offset_right = -CORNER_MARGIN
	%Corner.offset_bottom = -CORNER_MARGIN
	%Corner.offset_left = %Corner.offset_right
	%Corner.offset_top = %Corner.offset_bottom
	_version.visible = size.x >= VERSION_ROOM
	_fit_sheet()


## Montre une page de la feuille (%HomePage, %WorldsPage, %TogetherPage) et y
## met le clavier. Ce qu'elle engage la suit : la ligne qui dit quel monde s'ouvre
## (et ce qui n'a pas marché), la fiche de ce monde, au-dessus du bouton qui
## l'ouvre, et le pseudo.
func show_page(page: Control) -> void:
	for p: Control in [%HomePage, %WorldsPage, %TogetherPage]:
		p.visible = p == page
	_bring(status_label, page, %WorldRow if page == %WorldsPage else null)
	var opens: Control = {%HomePage: %SoloButton, %TogetherPage: %HostRow}.get(page)
	if opens != null:
		_bring(%WorldSheet, page, opens, 0)
		_bring(%NicknameRow, page, %Separator2 if page == %TogetherPage else page.get_child(-1))
	%Subtitle.visible = page == %HomePage
	_shorten()
	%Sheet.scroll_vertical = 0
	_first_choice().grab_focus(true)


## Où le clavier se pose sur la page montrée.
func _first_choice() -> Control:
	if %WorldsPage.visible:
		return world_name_edit
	# Un choix fait une fois pour toutes ne se règle pas d'une touche en passant.
	if body_choice.visible:
		return keep_body_choice
	return %SoloButton if %HomePage.visible else %HostButton


## « À plusieurs » porte aussi le monde et le pseudo : ce que ses boutons disent déjà
## s'y tait, pour que tout y tienne sans défiler.
func _shorten() -> void:
	var together: bool = %TogetherPage.visible
	status_label.visible = not status_label.text.is_empty() and (not together or status_label.theme_type_variation == UiStyle.NEWS_LABEL)
	%RulesLabel.visible = not together
	%HostLabel.text = HOST_TITLE_NEW if %RulesBox.visible else HOST_TITLE


## Met `c` dans la page `page`, juste avant ou après (`after`) `beside` ; en tête si
## `beside` est null.
func _bring(c: Control, page: Control, beside: Control, after := 1) -> void:
	if c.get_parent() != page:
		c.reparent(page, false)
	if beside == c:
		return
	var at := 0 if beside == null else beside.get_index() + after
	page.move_child(c, at - 1 if beside != null and c.get_index() < beside.get_index() else at)


## Les mondes qui existent, le dernier joué d'abord : un clic en ouvre un, ou le
## choisit pour l'ouvrir aux autres. Dessous, de quoi en commencer un.
func _open_worlds() -> void:
	_worlds_for = %TogetherPage if %TogetherPage.visible else %HomePage
	_world_before = _world
	%WorldsLabel.text = "Lequel ouvrir aux autres ?" if _worlds_for == %TogetherPage else "Mes mondes"
	world_name_edit.text = ""
	world_name_edit.placeholder_text = _fresh_name()
	seed_edit.text = ""
	_say("", false)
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


## Prend le monde `w`. Pour jouer seul, il s'ouvre ; pour jouer à plusieurs, ou
## s'il reste un choix à faire (les forces), la page qui l'ouvre le montre d'abord.
func open_world(w: String) -> void:
	_world = w
	_refresh_status()
	if body_choice.visible or _worlds_for == %TogetherPage:
		show_page(_worlds_for)
	else:
		_on_solo()


## Le monde neuf que décrivent les champs (sans nom : celui qu'ils proposent).
func _choose_new() -> void:
	var typed := world_name_edit.text.strip_edges().validate_filename()
	_world = typed if not typed.is_empty() else _fresh_name()
	_refresh_status()


func _take_new() -> void:
	_choose_new()
	show_page(_worlds_for)


## Sans en avoir pris un autre : le monde d'avant reste choisi.
func _leave_worlds() -> void:
	_world = _world_before
	seed_edit.text = ""
	_refresh_status()
	show_page(_worlds_for)


## Un nom qui n'est pas encore pris.
static func _fresh_name() -> String:
	var n := WS.DEFAULT_WORLD_NAME
	var i := 2
	while WorldSave.exists(n):
		n = "%s %d" % [WS.DEFAULT_WORLD_NAME, i]
		i += 1
	return n


## Le monde à reprendre parmi `worlds` (le dernier joué d'abord) : pas un monde
## d'essai (VeinTrial), qui reste dans la liste. "" s'il n'y en a pas.
static func last_world(worlds: PackedStringArray) -> String:
	for w in worlds:
		if not VeinTrial.is_trial(w):
			return w
	return ""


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
	if event.is_action_pressed("pause") and not %HomePage.visible and not _is_covered():
		if %WorldsPage.visible:
			_leave_worlds()
		else:
			show_page(%HomePage)
		get_viewport().set_input_as_handled()


## La touche de la page des touches, quand on n'écrit pas dans un champ (il la
## garde alors pour lui).
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_keys") and not _is_covered():
		open_keys()
		get_viewport().set_input_as_handled()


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
	var existing := WorldSave.exists(_world)
	body_choice.visible = existing and WorldSave.body_choice_due(_world)
	%SoloButton.text = "Continuer « %s »" % _world if existing else "Commencer"
	%HostButton.text = "Héberger « %s »" % _world
	if not existing:
		_set_rules_choice(false)
		var chosen_seed := seed_edit.text.strip_edges()
		_say("Nouveau monde « %s », %s." \
			% [_world, "de la graine « %s »" % chosen_seed if not chosen_seed.is_empty() else "tiré au hasard"], false)
		return
	var stored := WorldSave.stored_rules(_world)
	_set_rules_choice(true, stored)
	var text := "« %s » ne peut pas s'ouvrir : son fichier world.json est illisible (règles inconnues)." % _world
	if stored != null:
		text = "« %s » t'attend là où tu l'as laissé. %s : %s." % [_world, stored.display_name(), stored.summary()]
	var v := WorldSave.stored_worldgen_version(_world)
	var notice := WorldSave.version_notice(v) if v >= 0 else ""
	_say(text + ("\n" + notice if not notice.is_empty() else ""), stored == null or not notice.is_empty())


## La ligne en tête d'une page : `news`, ce qui vient de se passer ou n'a pas
## marché, plus grand et plus gras ; sinon discrète.
func _say(text: String, news := true) -> void:
	status_label.text = text
	status_label.theme_type_variation = UiStyle.NEWS_LABEL if news else UiStyle.NOTE_LABEL
	_shorten()


## Mon Passeur validé : la ligne du monde reste dessous, c'est de lui que parle la suite
## de la page (« Ses règles… »). « À plusieurs » dit déjà quel monde s'ouvre.
func _say_passeur_ready() -> void:
	_refresh_status()
	_say(PASSEUR_READY + ("\n" + status_label.text if %HomePage.visible else ""))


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
	nickname_edit.grab_focus()
	return false


func _on_solo() -> void:
	if not _apply_nickname():
		return
	Session.start_solo(_world, SeedUtil.parse(seed_edit.text), selected_rules(), without_body())
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_host() -> void:
	if not _apply_nickname():
		return
	var err := Session.start_host(_world, SeedUtil.parse(seed_edit.text), WS.DEFAULT_PORT, selected_rules(),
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
