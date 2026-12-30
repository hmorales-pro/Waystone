extends Control
## Menu principal, posé sur un paysage du jeu. L'essentiel d'abord : un clic
## reprend le dernier monde joué (ou en commence un). Le reste est à une page
## de là, dans la même feuille : ses mondes (ceux qui existent, nom et graine d'un
## nouveau), jouer à plusieurs (héberger, rejoindre une adresse) ; et un cran plus loin,
## la fiche d'un monde (WorldCard) et la corbeille (TrashPage).
## Un seul monde est choisi (`_world`), et c'est lui que les deux pages ouvrent :
## sa fiche (règles d'un monde neuf, choix des forces) et le pseudo suivent la page
## montrée, pour qu'aucun bouton n'engage ce qu'on n'a pas sous les yeux.
## Un monde ouvert dans une autre fenêtre se dit, sans rien éteindre : le clic regarde où
## il en est à cet instant, dans un fil (`work`), et la page montrée répond.
## Règles d'un nouveau monde (Balade ou Voyage, choisies à la création, puis
## fixes) ; « Mon Passeur… » (jalon 8) : l'apparence de son Passeur, gardée dans
## le profil local.
## Jalon 10 : pour un monde Voyage d'avant les forces du Passeur, un choix
## unique (garder les forces et l'appétit, ou Voyage sans forces ni appétit),
## réglé au premier lancement (WorldSave.settle_body_choice).
## « Touches » : la page de toutes les touches du jeu (KeysPanel) ; « Image » : la
## qualité, la définition et le nombre d'images (ImagePanel).
## Lancé avec --essai-filon, --essai-passages, --essai-dragon, --essai-geant ou --essai-tortue,
## le jeu passe le menu et ouvre un monde d'essai neuf (VeinTrial, PassageTrial, DragonTrial,
## GiantTrial, TurtleTrial).

const GAME_SCENE := "res://scenes/game.tscn"
## Le paysage : une image du jeu, sans texte, son sujet à droite de la feuille.
## Refaite par tools/vues.gd (1920 × 1080, --qualite=haute,
## --essai=mer:847,3.2,1147:808.4,63.4,1127:42:0.71) puis Image.save_webp(…,
## true, 0.93). Absente (projet pas réimporté), un dégradé en tient lieu.
const LANDSCAPE := "res://client/menu/paysage.webp"
const LANDSCAPE_MAX_BYTES := 400_000
## Ce qui l'anime (eau, radeau, nuages, feu, oiseaux). Ses endroits sont ceux de
## l'image : la refaire demande de les replacer.
const LANDSCAPE_LIFE := preload("res://client/menu/paysage.gdshader")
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
## Lignes toujours montrées d'une liste (plus, si la fenêtre a la place), écart entre deux.
const ROWS_LEAST := 2
const WORLDS_GAP := 6
## Une page qui vient de changer ne prend pas le second clic d'un double-clic (ms).
const PAGE_GUARD_MS := 350
## Plus longtemps devant ce qui efface pour de bon : un double-clic lent, compris.
const ERASE_GUARD_MS := 1000
## Un travail plus long que cela se dit (ms).
const WORK_SAID_MS := 400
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
var sound_panel: SoundPanel
var _sounds: SoundField
## La fiche d'un monde et la corbeille : deux pages de la feuille, faites par le code.
var world_card := WorldCard.new()
var trash_page := TrashPage.new()
## Ce qui vient de se passer, en tête de la liste des mondes ; et sous la ligne de la page
## qui ouvre un monde, ce qu'on peut faire d'un refus.
var worlds_news := MenuNews.new()
var offers := HBoxContainer.new()
var _version: Label
var _connecting := false
## Un travail se fait dans un fil : le menu ne prend plus rien (`work`).
var _working := false
var _page_since := 0
## Le monde choisi, et la page d'où l'on est allé en chercher un autre.
var _world := ""
var _worlds_for: Control
var _world_before := ""
## Ce que la page montrée croit : du monde choisi ([sa ligne, ouvert ailleurs]), et de la
## liste ([les mondes, leurs états, la corbeille]). Relu quand on y revient (`_review`).
var _seen := [{}, false]
var _seen_worlds := []
## Règles choisies pour un nouveau monde (gardées quand le nom saisi passe
## par un monde existant, dont le choix montre alors les règles).
var _chosen_rules: String = WS.RULES_DEFAULT
## Ses options, de même (clé -> bool) ; repliées sous les règles.
var _chosen_options := WorldRules.new_world_options()
var new_options: WorldOptions
var options_button: Button


func _ready() -> void:
	ScreenScale.install(get_window())
	GameCursor.install(get_window())
	ImageKeeper.install(get_window())
	ImageReport.install(get_window())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = UiStyle.theme()
	MenuPage.by_key = false # on arrive, ou l'on revient d'une partie : à la souris d'abord
	_dress()
	nickname_edit.max_length = WS.NICKNAME_MAX_LENGTH
	nickname_edit.text = Session.get_nickname()
	nickname_edit.text_changed.connect(func(_t: String) -> void: _offer([])) # « c'est moi » parlait de l'autre
	_build_world_pages()
	_worlds_for = %HomePage
	%HomePage.visible = false
	await _tidy() # ce qu'un jeu coupé a laissé, avant de lire la liste
	_world = _default_world()
	address_edit.text = Session.address
	world_name_edit.max_length = WS.WORLD_NAME_MAX
	for field: LineEdit in [world_name_edit, seed_edit]:
		field.text_changed.connect(func(_t: String) -> void: _choose_new())
	world_name_edit.text_change_rejected.connect(func(_t: String) -> void: _say(WorldTexts.NAME_LONGEST % WS.WORLD_NAME_MAX, false))
	var group := ButtonGroup.new()
	balade_choice.button_group = group
	voyage_choice.button_group = group
	var body_group := ButtonGroup.new()
	keep_body_choice.button_group = body_group
	no_body_choice.button_group = body_group
	_build_new_options()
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
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT \
					and not choice.disabled:
				choice.button_pressed = true
				card.accept_event())
	%SoloButton.pressed.connect(_launch.bind(false))
	%HostButton.pressed.connect(_launch.bind(true))
	%HostButton.resized.connect(_name_host)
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
		MenuPage.focus(%PasseurButton)
		if validated:
			_say_passeur_ready())
	keys_panel = KeysPanel.new()
	keys_panel.name = "KeysPanel"
	add_child(keys_panel)
	keys_panel.closed.connect(func() -> void: MenuPage.focus(%KeysButton))
	image_panel = ImagePanel.new()
	image_panel.name = "ImagePanel"
	add_child(image_panel)
	%ImageButton.pressed.connect(image_panel.open)
	image_panel.closed.connect(func() -> void: MenuPage.focus(%ImageButton))
	sound_panel = SoundPanel.new()
	sound_panel.name = "SoundPanel"
	add_child(sound_panel)
	%SoundButton.pressed.connect(sound_panel.open)
	sound_panel.closed.connect(func() -> void: MenuPage.focus(%SoundButton))
	# Sous un panneau, le menu ne prend plus le clavier.
	for panel: Control in [appearance_panel, keys_panel, image_panel, sound_panel]:
		panel.visibility_changed.connect(_keep_keyboard)
	var balade: Label = %BaladeCard.get_node("Box/Description")
	balade.text = KeyLabels.fill(balade.text)
	%KeysButton.text = "Touches (%s)" % KeyLabels.of("toggle_keys")
	%KeysButton.pressed.connect(open_keys)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	_refresh_status()
	# Au clavier tout de suite ; le contour attend une touche.
	show_page(%HomePage)
	if not Session.last_error.is_empty():
		_say_last_error()
	await ImageTrial.before_playing(self) # au premier lancement ; sinon, revient tout de suite
	# Les sons se calculent après l'essai de l'image, qu'ils fausseraient.
	_sounds = SoundField.new()
	add_child(_sounds)
	var ui := UiSounds.new()
	ui.field = _sounds
	add_child(ui)
	ui.watch(self)
	if get_viewport().gui_get_focus_owner() == null:
		MenuPage.focus(_first_choice()) # l'essai a caché le menu : le clavier revient
	if VeinTrial.launch(Session) or PassageTrial.launch(Session) or DragonTrial.launch(Session) or GiantTrial.launch(Session) \
			or TurtleTrial.launch(Session):
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)


## La partie d'avant s'est arrêtée là-dessus : la page d'où on la retente le dit.
func _say_last_error() -> void:
	var failed_join: bool = Session.last_mode == Session.Mode.JOIN
	var hosting: bool = Session.last_mode == Session.Mode.HOST
	if failed_join or (hosting and Session.bag_elsewhere):
		show_page(%TogetherPage)
	if failed_join:
		MenuPage.focus(%JoinButton)
	_say(Session.last_error)
	if Session.bag_elsewhere:
		_offer([[WorldTexts.BAG_IS_MINE, func() -> void: _launch(hosting, false, true)]])
	Session.last_error = ""
	Session.bag_elsewhere = false


## Les pages des mondes que le code fait, et ce qu'elles se disent.
func _build_world_pages() -> void:
	for p: Control in [world_card, trash_page]:
		p.visible = false
		p.set("work", work)
		p.connect("turned", _on_page_turned)
		%Pages.add_child(p)
	world_card.left.connect(func() -> void: _back_to_worlds("", world_card.world))
	world_card.play_requested.connect(open_world)
	world_card.world_renamed.connect(func(from: String, to: String) -> void:
		if _world_before == from:
			_world_before = to)
	world_card.thrown_away.connect(func(w: String, id: String) -> void:
		_back_to_worlds(WorldTexts.TRASHED % WorldTexts.shown(w))
		worlds_news.say(worlds_news.said(), [[WorldTexts.TAKE_BACK, trash_page.take_back.bind(id, w)]]))
	trash_page.left.connect(_back_to_worlds)
	%TrashButton.pressed.connect(open_trash)
	%WorldsBox.add_child(worlds_news)
	%WorldsBox.move_child(worlds_news, %NoWorlds.get_index())
	%WorldList.add_theme_constant_override("separation", WORLDS_GAP)
	%Scroll.set_meta(&"row", Vector2(WorldRow.HEIGHT, WORLDS_GAP))
	%HomePage.add_child(offers)
	offers.name = "Offers"
	offers.visible = false
	MenuPage.down(%SoloButton, %WorldsButton)


func _on_page_turned() -> void:
	_page_since = Time.get_ticks_msec()
	_fit_sheet.call_deferred()


## Le paysage, le titre et la feuille, à la taille de la fenêtre.
func _dress() -> void:
	if ResourceLoader.exists(LANDSCAPE):
		%Landscape.texture = load(LANDSCAPE)
		var life := ShaderMaterial.new()
		life.shader = LANDSCAPE_LIFE
		%Landscape.material = life
	else:
		%Landscape.texture = UiStyle.wash(UiStyle.SEA_TOP, UiStyle.SEA_BOTTOM)
	%Card.custom_minimum_size.x = CARD_WIDTH
	%Sheet.add_theme_constant_override("scrollbar_h_separation", MenuPage.SCROLL_GAP)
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


## La feuille ne dépasse jamais de la fenêtre. Une liste (mondes, copies, corbeille) prend
## d'abord la hauteur que le reste de la page lui laisse, en lignes entières ; si tout est
## encore trop haut, la devise puis le titre du jeu lui cèdent leur place, puis la liste se
## réduit à une ligne ; la feuille ne défile qu'ensuite. L'accueil garde le titre, sauf
## pour une question qui attend sa réponse.
func _fit_sheet() -> void:
	var home: bool = %HomePage.visible
	var steps := [[true, home, ROWS_LEAST], [true, false, ROWS_LEAST]]
	if not home or offers.visible:
		steps.append_array([[false, false, ROWS_LEAST], [false, false, 1]])
	var room := 0.0
	var wanted := 0.0
	for s: Array in steps:
		%Title.visible = s[0]
		%Subtitle.visible = s[1]
		room = _room()
		wanted = _fit_list(room, s[2])
		if wanted <= room:
			break
	%Sheet.custom_minimum_size.y = minf(wanted, room)
	# Le contour du bouton choisi au clavier déborde un peu : coupé seulement s'il le faut.
	%Sheet.clip_contents = wanted > room
	%Sheet.follow_focus = wanted > room


## La hauteur que la fenêtre laisse au contenu de la feuille.
func _room() -> float:
	var above := 0.0
	for c: Control in [%Title, %Subtitle]:
		if c.visible:
			above += c.get_combined_minimum_size().y + %Column.get_theme_constant("separation")
	var paper := (%Card.get_theme_stylebox("panel") as StyleBox).get_minimum_size().y
	return maxf(size.y - 2.0 * TOP_MARGIN - above - paper, SHEET_MIN)


## Donne à la liste de la page ce que `room` lui laisse, `least` lignes au moins ; rend la
## hauteur de toute la page.
func _fit_list(room: float, least: int) -> float:
	var list := _shown_list()
	if list != null:
		MenuPage.fit(list, room - (%Pages.get_combined_minimum_size().y - list.custom_minimum_size.y), least)
	return %Pages.get_combined_minimum_size().y


func _shown_list() -> ScrollContainer:
	if %WorldsPage.visible:
		return %Scroll if %Scroll.visible else null
	return world_card.list if world_card.visible else trash_page.list if trash_page.visible else null


## Vrai si un panneau est ouvert sur le menu.
func _is_covered() -> bool:
	return appearance_panel.visible or keys_panel.visible or image_panel.visible or sound_panel.visible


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


## Montre une page de la feuille (%HomePage, %WorldsPage, %TogetherPage, world_card,
## trash_page) et y met le clavier. Ce qu'elle engage la suit : la ligne qui dit quel monde s'ouvre
## (et ce qui n'a pas marché), la fiche de ce monde, au-dessus du bouton qui
## l'ouvre, et le pseudo.
func show_page(page: Control) -> void:
	for p: Control in [%HomePage, %WorldsPage, %TogetherPage, world_card, trash_page]:
		p.visible = p == page
	%Sheet.scroll_vertical = 0
	%Sheet.follow_focus = false # la page n'est pas encore à sa taille ; _fit_sheet le remet
	_on_page_turned()
	if page == world_card or page == trash_page:
		MenuPage.focus_first(page)
		return
	_bring(status_label, page, %WorldRow if page == %WorldsPage else null)
	var opens: Control = {%HomePage: %SoloButton, %TogetherPage: %HostRow}.get(page)
	if opens != null:
		_bring(%WorldSheet, page, opens, 0)
		_bring(%NicknameRow, page, %Separator2 if page == %TogetherPage else page.get_child(-1))
		_bring(offers, page, status_label)
		_review()
	_shorten()
	MenuPage.focus(_first_choice())


## Où le clavier se pose sur la page montrée.
func _first_choice() -> Control:
	if %WorldsPage.visible:
		return %WorldList.get_child(0).open_button if %WorldList.get_child_count() > 0 else world_name_edit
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
	await _tidy()
	%WorldsLabel.text = WorldTexts.LIST_TITLE_TOGETHER if _worlds_for == %TogetherPage else WorldTexts.LIST_TITLE
	world_name_edit.text = ""
	world_name_edit.placeholder_text = _fresh_name()
	seed_edit.text = ""
	%ChooseButton.text = WorldTexts.NEW_BUTTON
	_say("", false)
	worlds_news.say("")
	_list_worlds()
	show_page(%WorldsPage)


## Ce qu'un jeu coupé a laissé en route se finit d'abord, dans un fil s'il y en a : un
## monde pourrait manquer à la liste.
func _tidy() -> void:
	if WorldShelf.is_unfinished():
		await work(WorldTexts.A_MOMENT, WorldShelf.repair)
	else:
		WorldShelf.repair()


## Relit les mondes et refait leurs lignes, sans déplacer le clavier ni le défilement. La
## corbeille ne se montre que s'il y a quelque chose dedans.
func _list_worlds() -> void:
	_seen_worlds = _read_worlds()
	var held := get_viewport().gui_get_focus_owner()
	var row := held.get_parent() as WorldRow if held != null else null
	var world := row.world if row != null else ""
	var on_more := row != null and held == row.more_button
	var at: int = %Scroll.scroll_vertical
	MenuPage.clear(%WorldList)
	for e: Dictionary in _seen_worlds[0]:
		var line := WorldRow.create(e, _seen_worlds[1].get(e["name"]) == WorldShelf.State.OPEN_ELSEWHERE)
		line.opened.connect(open_world.bind(line.world))
		line.card_requested.connect(open_card.bind(line.world))
		%WorldList.add_child(line)
		if line.world == world:
			MenuPage.focus(line.more_button if on_more else line.open_button)
	var bin: int = _seen_worlds[2]
	var count := %WorldList.get_child_count()
	%TrashButton.visible = bin > 0
	%TrashButton.text = WorldTexts.TRASH_BUTTON % bin
	%NoWorlds.visible = count == 0
	%NoWorlds.text = WorldTexts.LIST_EMPTY
	%Scroll.visible = count > 0
	%Scroll.set_deferred("scroll_vertical", at)
	%WorldsBox.visible = count > 0 or bin > 0 or not worlds_news.said().is_empty()


static func _read_worlds() -> Array:
	return [WorldShelf.list(), WorldShelf.states(), WorldShelf.bin().size()]


## Un monde de la liste, ou celui dont on a écrit le nom : pour jouer seul, il s'ouvre ;
## pour jouer à plusieurs, ou s'il reste un choix à faire (les forces), la page qui l'ouvre
## le montre d'abord. Un monde qui ne s'ouvre plus montre sa fiche.
func open_world(w: String) -> void:
	_world = w
	_refresh_status()
	if %WorldsPage.visible:
		_say("", false) # cette ligne-là, dans la liste, parle du monde neuf
	if _seen[0].is_empty():
		_on_gone(w)
	elif _seen[0]["state"] == WorldShelf.State.UNREADABLE:
		open_card(w)
	elif body_choice.visible or _worlds_for == %TogetherPage:
		show_page(_worlds_for)
	else:
		_launch(false)


## Le monde `w` a disparu depuis qu'on le montre (déplacé, jeté dans une autre fenêtre) : on
## le dit, et surtout on n'en commence pas un autre du même nom.
func _on_gone(w: String) -> void:
	_world = _default_world()
	_refresh_status()
	var said := WorldTexts.why(WorldShelf.Why.GONE, w)
	if %HomePage.visible or %TogetherPage.visible:
		_say(said + ("\n" + status_label.text if %HomePage.visible else ""))
	else:
		_back_to_worlds(said)


func open_card(w: String) -> void:
	world_card.choosing = _worlds_for == %TogetherPage
	world_card.open(w)
	show_page(world_card)


func open_trash() -> void:
	trash_page.open()
	show_page(trash_page)


## Retour à la liste, qui dit ce qui vient de se passer ; le clavier sur le monde `w`, d'où
## l'on vient ou qui vient de revenir.
func _back_to_worlds(said := "", w := "") -> void:
	var from_card := world_card.visible
	worlds_news.say(said)
	_list_worlds()
	show_page(%WorldsPage)
	for row: WorldRow in %WorldList.get_children():
		if row.world == w:
			MenuPage.focus(row.more_button if from_card else row.open_button)
			await get_tree().process_frame # la liste a sa hauteur, et a repris son défilement
			if is_instance_valid(row):
				%Scroll.ensure_control_visible(row)
			return


## On revient à cette fenêtre, ou à cette page : un monde a pu s'ouvrir, se refermer ou
## partir entre-temps. Ce qui n'a pas changé reste tel quel, ce qu'on vient d'y dire aussi.
## Ce qui a changé prend la place d'une page neuve : le clic qui ramène ici visait l'ancienne.
func _review() -> void:
	if %WorldsPage.visible:
		if _seen_worlds != _read_worlds():
			worlds_news.say("")
			_list_worlds()
			_on_page_turned()
			if get_viewport().gui_get_focus_owner() == null:
				MenuPage.focus(_first_choice())
	elif world_card.visible:
		if world_card.is_stale():
			if WorldShelf.entry(world_card.world).is_empty():
				_on_gone(world_card.world)
			elif world_card.view == WorldCard.View.CARD:
				world_card.open(world_card.world)
	elif trash_page.visible:
		if trash_page.is_stale(): # la question ne nommait plus ce qu'elle effacerait
			trash_page.open()
	elif _seen != _read_world():
		_on_page_turned()
		if not _seen[0].is_empty() and WorldShelf.entry(_world).is_empty():
			_on_gone(_world)
		else:
			_refresh_status()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready() and is_visible_in_tree() \
			and not _working and not _connecting and not _world.is_empty():
		_review()


## Fait `job` dans un fil et rend son résultat : le menu ne se fige pas, et ne prend plus
## rien en attendant ; un travail qui dure se dit au bas de la page.
func work(said: String, job: Callable) -> Variant:
	_working = true
	var held := get_viewport().gui_get_focus_owner()
	%Card.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var out := []
	var task := WorkerThreadPool.add_task(func() -> void: out.append(job.call()), true)
	var line := MenuPage.text(said, UiStyle.NOTE_LABEL)
	var began := Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
		if line.get_parent() == null and Time.get_ticks_msec() - began > WORK_SAID_MS:
			%Pages.add_child(line)
	WorkerThreadPool.wait_for_task_completion(task)
	line.free()
	%Card.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_working = false
	_page_since = Time.get_ticks_msec()
	if is_instance_valid(held) and held.is_visible_in_tree():
		MenuPage.focus(held)
	return out[0]


## Le monde neuf que décrivent les champs (sans nom : celui qu'ils proposent). Le nom d'un
## monde qu'on a déjà, à une majuscule ou un accent près, c'est lui.
func _choose_new() -> void:
	var typed := world_name_edit.text.strip_edges()
	var clean := WorldShelf.clean_name(typed)
	var known := WorldShelf.taken_by(typed) if not typed.is_empty() else ""
	if known.is_empty() and not clean.is_empty():
		known = WorldShelf.taken_by(clean)
	_world = known if not known.is_empty() else clean if not clean.is_empty() else _fresh_name()
	%ChooseButton.text = WorldTexts.NEW_BUTTON if known.is_empty() else WorldTexts.NEW_BUTTON_KNOWN if _worlds_for == %HomePage else WorldTexts.CHOOSE
	_refresh_status()


func _take_new() -> void:
	_choose_new()
	if _seen[0].is_empty():
		show_page(_worlds_for)
	else:
		open_world(_world)


## Sans en avoir pris un autre : le monde d'avant reste choisi, s'il est toujours là.
func _leave_worlds() -> void:
	var gone := not _world_before.is_empty() and WorldShelf.entry(_world_before).is_empty()
	_world = _default_world() if gone else _world_before
	seed_edit.text = ""
	_refresh_status()
	show_page(_worlds_for)


## Le monde que l'accueil propose : le dernier joué, sinon un neuf. Si une partie vient de
## s'arrêter sur un refus, celui dont on parle.
func _default_world() -> String:
	if not Session.last_error.is_empty() and Session.last_mode != Session.Mode.JOIN and not WorldShelf.entry(Session.world_name).is_empty():
		return Session.world_name
	var w := last_world(PackedStringArray(WorldShelf.list().map(func(e: Dictionary) -> String: return e["name"])))
	return w if not w.is_empty() else _fresh_name()


## Un nom qui n'est pas encore pris.
static func _fresh_name() -> String:
	return WorldShelf.free_name(WS.DEFAULT_WORLD_NAME)


## Le monde à reprendre parmi `worlds` (le dernier joué d'abord) : pas un monde
## d'essai, qui reste dans la liste. "" s'il n'y en a pas.
static func last_world(worlds: PackedStringArray) -> String:
	for w in worlds:
		if not VeinTrial.is_trial(w) and not PassageTrial.is_trial(w) and not DragonTrial.is_trial(w) and not GiantTrial.is_trial(w) \
				and not TurtleTrial.is_trial(w):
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


## Échap remonte d'un cran, même depuis un champ (qui la garderait).
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	MenuPage.notice(event)
	var guard := ERASE_GUARD_MS if trash_page.visible and trash_page.asking else PAGE_GUARD_MS
	if _working and (click != null or event is InputEventKey) \
			or click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and Time.get_ticks_msec() - _page_since < guard:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and not %HomePage.visible and not _is_covered():
		if world_card.visible:
			world_card.back()
		elif trash_page.visible:
			trash_page.back()
		elif %WorldsPage.visible:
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


## Options choisies pour un nouveau monde.
func selected_options() -> Dictionary:
	return _chosen_options.duplicate()


## Sous les règles d'un monde neuf : une ligne, qui déplie ses options.
func _build_new_options() -> void:
	new_options = WorldOptions.for_new(_chosen_options)
	new_options.visible = false
	new_options.changed.connect(func(key: String, on: bool) -> void: _chosen_options[key] = on)
	options_button = MenuPage.button(WorldTexts.NEW_OPTIONS, func() -> void:
		new_options.visible = not new_options.visible
		options_button.text = WorldTexts.NEW_OPTIONS_CLOSE if new_options.visible else WorldTexts.NEW_OPTIONS, UiStyle.QUIET_BUTTON)
	options_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	%RulesBox.add_child(options_button)
	%RulesBox.add_child(new_options)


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


func _read_world() -> Array:
	return [WorldShelf.entry(_world), WorldShelf.is_open(_world)]


## Le monde qu'on ouvrirait aux autres : sur le bouton, ou, trop long pour lui, dessous.
func _name_host() -> void:
	var b: Button = %HostButton
	var named := WorldTexts.HOST % WorldTexts.shown(_world)
	var room := b.size.x - b.get_theme_stylebox("normal").get_minimum_size().x
	var fits := room <= 0.0 or b.get_theme_font("font").get_string_size(named, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x <= room
	b.text = named if fits else WorldTexts.HOST_THIS
	%HostNote.text = WorldTexts.HOST_NOTE if fits else WorldTexts.HOST_NOTE_NAMED % WorldTexts.shown(_world)


## Quel monde s'ouvre et avec quelles règles : une ligne discrète, sauf s'il ne
## peut pas l'être ou s'il vient d'une autre version.
func _refresh_status() -> void:
	_seen = _read_world()
	var e: Dictionary = _seen[0]
	var existing := not e.is_empty()
	var broken: bool = e.get("state") == WorldShelf.State.UNREADABLE
	_offer([])
	body_choice.visible = existing and WorldSave.body_choice_due(_world)
	%SoloButton.text = "Commencer" if not existing else WorldTexts.SEE_WORLD if broken else "Continuer « %s »" % WorldTexts.shown(_world)
	_name_host()
	%WorldsButton.text = WorldTexts.WORLDS_BUTTON if existing else WorldTexts.OTHER_WORLD_BUTTON
	if not existing:
		_set_rules_choice(false)
		var chosen_seed := seed_edit.text.strip_edges()
		_say("Nouveau monde « %s », %s." \
			% [_world, "de la graine « %s »" % chosen_seed if not chosen_seed.is_empty() else "tiré au hasard"], false)
		return
	_set_rules_choice(true, WorldSave.stored_rules(_world))
	if broken or _seen[1]:
		_say((WorldTexts.UNREADABLE if broken else WorldTexts.HOME_OPEN_ELSEWHERE) % WorldTexts.shown(_world))
		return
	var v := WorldSave.stored_worldgen_version(_world)
	var notice := WorldSave.version_notice(v) if v >= 0 else ""
	_say(WorldTexts.home(e) + ("\n" + notice if not notice.is_empty() else ""), not notice.is_empty())


## La ligne en tête d'une page : `news`, ce qui vient de se passer ou n'a pas
## marché, plus grand et plus gras ; sinon discrète.
func _say(text: String, news := true) -> void:
	if news and text == status_label.text and status_label.is_visible_in_tree():
		MenuPage.blink(status_label)
	status_label.text = text
	status_label.theme_type_variation = UiStyle.NEWS_LABEL if news else UiStyle.NOTE_LABEL
	_shorten()


## Ce qu'on peut faire de ce que dit la ligne d'une page qui ouvre un monde.
func _offer(what: Array) -> void:
	MenuPage.offer(offers, what)


## Dit pourquoi quelque chose ne se fait pas, là où l'on vient de cliquer.
func _refuse(text: String, what := []) -> void:
	if %WorldsPage.visible:
		worlds_news.say(text, what)
	elif world_card.visible:
		world_card.open(world_card.world, text, what)
		return
	else:
		_say(text)
		_offer(what)
	if not what.is_empty():
		MenuPage.focus_first(worlds_news if %WorldsPage.visible else offers)


## Mon Passeur validé : la ligne du monde reste dessous, c'est de lui que parle la suite
## de la page (« Ses règles… »). « À plusieurs » dit déjà quel monde s'ouvre.
func _say_passeur_ready() -> void:
	_refresh_status()
	_say(PASSEUR_READY + ("\n" + status_label.text if %HomePage.visible else ""))


func _set_buttons_enabled(enabled: bool) -> void:
	for b: Button in [%SoloButton, %HostButton, %JoinButton]:
		b.disabled = not enabled


## Enregistre le pseudo saisi. Renvoie false (avec un message) s'il est invalide.
func _apply_nickname() -> bool:
	if Session.set_nickname(nickname_edit.text):
		nickname_edit.text = Session.get_nickname()
		return true
	if not nickname_edit.is_visible_in_tree(): # un monde ouvert de la liste
		show_page(_worlds_for)
	_say("Pseudo invalide : %d à %d caractères (lettres, chiffres, espaces, « - », « _ »)." \
		% [WS.NICKNAME_MIN_LENGTH, WS.NICKNAME_MAX_LENGTH])
	nickname_edit.grab_focus()
	return false


## Ouvre le monde choisi, seul ou aux autres (`hosting`). On regarde d'abord, dans un fil,
## si un autre jeu le tient : avant d'ouvrir le port aux autres, et sans quitter la page qui
## dira pourquoi. `force` : le joueur l'a confirmé, l'autre jeu ne répond pas ou est sur un
## autre ordinateur ; `mine` : « c'est moi, reprendre son sac ».
func _launch(hosting: bool, force := false, mine := false) -> void:
	if mine: # le sac dont on vient de parler, pas celui d'un pseudo écrit depuis
		nickname_edit.text = Session.get_nickname()
	if not _apply_nickname():
		return
	var known: bool = not _seen[0].is_empty()
	var e := WorldShelf.entry(_world)
	if known and e.is_empty():
		_on_gone(_world)
		return
	if not known and not e.is_empty(): # commencé entre-temps dans une autre fenêtre
		_refresh_status()
		return
	if e.get("state") == WorldShelf.State.UNREADABLE:
		_worlds_for = %TogetherPage if hosting else %HomePage
		_world_before = _world
		open_card(_world)
		return
	if force:
		_refuse(WorldTexts.A_MOMENT) # le jeu lui laisse une dernière chance de répondre
		_working = true
		for i in 2:
			await get_tree().process_frame
		_working = false
	elif known:
		var found: WorldHold.Found = await work(WorldTexts.A_MOMENT, WorldHold.look.bind(WorldSave.world_dir(_world)))
		if found != WorldHold.Found.FREE:
			var insist := [[WorldTexts.RETRY, _launch.bind(hosting, false, mine)], [WorldTexts.OPEN_ANYWAY, _launch.bind(hosting, true, mine)]]
			_refuse(WorldTexts.refusal(found, _world), insist if found in [WorldHold.Found.SILENT, WorldHold.Found.ELSEWHERE] else [])
			return
	var seed_value: Variant = SeedUtil.parse(seed_edit.text)
	if hosting:
		var err := Session.start_host(_world, seed_value, WS.DEFAULT_PORT, selected_rules(), without_body())
		if err != OK:
			_say("Impossible d'ouvrir le port %d (erreur %d)." % [WS.DEFAULT_PORT, err])
			return
	else:
		Session.start_solo(_world, seed_value, selected_rules(), without_body())
	Session.options = {} if known else selected_options()
	Session.must_exist = known
	Session.force_open = force
	Session.claim_local = mine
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
