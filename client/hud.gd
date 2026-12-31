class_name Hud
extends CanvasLayer
## Interface en jeu : viseur, barre de blocs (9 cases), chargement, pause,
## debug (F3), panneau de base (E sur un totem), carte (M), sac et
## fabrication (Tab), annonce des nouvelles recettes possibles, compteur de
## jours (« Jour 4 · matin ») et carte de l'aube, règles du monde (pause),
## pistes des premières minutes, notifications du carnet de route et le
## carnet lui-même (J) (jalon 8). Jalon 9 : aide devant une pierre de chemin
## (offrande, relecture, écoute de la Pierre-Mère) et cartes de texte
## (fragments, relecture, écoute) ; piste des pierres (pas dans un monde
## sans pierres) et annonce aux anciens. Masquée tout entière en mode photo (P).
## Touches : aide sous le viseur le temps d'apprendre à prendre et à poser
## (AimHelp, GestureLessons), et la page de toutes les touches (KeysPanel).

signal quit_requested
## Partir quand même, alors que le monde n'a pas pu s'enregistrer (ask_leave).
signal leave_requested
## « Revoir l'aurore » choisi dans le carnet (jalon 9) : le carnet se ferme,
## la partie fait passer l'aurore (client/aurora.gd).
signal aurora_requested

const LOADING_HALF := 20.0 # demi-hauteur de la phrase d'attente (px)
## Un message : largeur de son texte, au plus celle-ci (px, marges du papier en
## plus), sur plusieurs lignes au-delà.
const NOTICE_TEXT_WIDTH := WS.NOTIFICATION_WIDTH - WS.HUD_MARGIN - 24.0
const NOTICE_GAP := 6
## Messages montrés à la fois ; les suivants attendent leur tour, et ceux qui sont
## là passent alors plus vite.
const NOTICES_SHOWN := 2
const NOTICE_HASTE := 1.7
## Coup de pinceau sous « Pause » et sous le titre d'une carte de texte (px).
const PAUSE_STROKE_WIDTH := 110.0
const TEXT_CARD_STROKE_WIDTH := 130.0
## Annonce aux anciens (jalon 9) : carte de texte, une fois par session.
const VETERAN_NOTICE_TITLE := "Pierres de chemin"
const VETERAN_NOTICE_TEXT := "Des pierres de chemin dorment dans les contrées. La carte ({toggle_map}) montre où chercher."

@onready var crosshair: Control = $Crosshair
@onready var loading: Label = $Loading
## Voile de l'arrivée (scenes/game.gd le suit et le lève).
var veil: ArrivalVeil
@onready var debug_label: Label = $Debug
@onready var hotbar: HotbarStrip = $Hotbar
@onready var pause_panel: ColorRect = $Pause

## Aide au bord du pont d'un radeau.
const DECK_EXTEND := "agrandir le pont"
const DECK_CHOOSE := "prendre des planches, pour agrandir le pont"
const DECK_NEED := "agrandir le pont : il faut des planches"
## Aide devant une couchette visée.
const BUNK_CHOOSE := "faire de cette couchette ton chez-toi"
const BUNK_REST := "t'allonger"
const BUNK_SLEEP := "dormir jusqu'au matin"
const BUNK_SLEEP_TOO := "dormir : la nuit passe quand vous dormez tous"
const BUNK_HOME := "revenir ici, de partout"
const BUNK_OTHER := "t'allonger sur la couchette de %s"
const BUNK_RISE := "te lever"
const LOOK_FAR_HELP := "garder appuyé : voir loin"
const EAT_HELP := "manger : %s"
const HELM_TAKE := "prendre la barre du radeau"
## Lâcher la barre : l'ancre ; en avançant, se laisser porter par le courant (Player.lets_drift).
## L'aide dit lequel des deux, et c'est ce qui part au serveur.
const HELM_MOOR := "jeter l'ancre"
const HELM_DRIFT := "te laisser porter"
const RAFT_BOARD := "monter à bord"
const HOIST_UP := "te hisser"
const BREATH_LOW_TEXT := "remonter respirer"
const BREATH_LOW_STUCK_TEXT := "Ton souffle est court : cherche un passage vers la surface."
const BREATH_OUT_TEXT := "À bout de souffle : tu remontes."
const BREATH_STUCK_TEXT := "À bout de souffle : cherche un passage vers la surface."
## Devant une pierre de passage, et quand on en tient une (jalon 11).
const PASSAGE_GO := "rejoindre « %s »"
const PASSAGE_CHOOSE := "choisir où aller"
## Devant une pierre de chemin rallumée ; et quand elle mène à une autre (option du monde).
const STONE_READ := "relire la pierre"
const MOTHER_READ := "écouter la Pierre-Mère"
const OR_TRAVEL := ", ou voyager"
const PASSAGE_PLACE := "poser la pierre de passage"
## Ce que le jeu en dit, la Pierre-Mère une fois embrasée : une annonce, puis des pistes à
## qui a deux bases (passage_piste).
const PASSAGE_RECIPE := "passage_stone"
const PASSAGE_NEWS_TITLE := "Pierres de passage"
const PASSAGE_NEWS := "La Pierre-Mère brûle : tu peux maintenant tailler des pierres de passage ({toggle_bag}). Deux pierres se répondent, d'une base à l'autre."
const PASSAGE_CRAFT := "Près d'un totem, dans ton sac ({toggle_bag}) : taille deux pierres de passage, pour relier deux bases."
const PASSAGE_FIRST := "Pose une pierre de passage dans une base, près du totem."
const PASSAGE_SECOND := "Pose l'autre pierre de passage dans une autre base : elles se répondront."
## Le totem en main, à bord d'un radeau.
const TOTEM_ABOARD := "Un totem se pose à terre. À bord, c'est une couchette qui fait ton chez-toi."
## Aide devant une bête visée : son nom, ce qu'elle pense de ce joueur, et le geste.
const BEAST_GIFT := "%s a quelque chose pour toi"
const BEAST_WARY := "%s se méfie de toi"
const BEAST_FOLLOWS := "%s te suit"
const BEAST_TEND := "approcher la main"
const BEAST_FEED := "donner à manger (%s)"

var player: Player
var world: World
var inventory: Inventory
## Ciel (heure du monde), pour l'horloge du debug.
var sky: SkyController
## Bêtes affichées (jalon 10), pour leur compte dans le debug.
var animal_field: AnimalField
## Nom du bloc choisi, affiché un moment au-dessus de la barre.
var _slot_label: Label
var _slot_label_time := 0.0
## Messages éphémères (« X a rejoint la partie »), en haut à droite.
var _notifications: VBoxContainer
## Pseudo du joueur local (affiché dans les infos de debug).
var nickname := ""
## Le vent, à la barre d'un radeau à voile.
var wind_vane: WindVane
## Aide contextuelle au-dessus de la barre de blocs (radeau, bête, totem…) : les
## mêmes touches et la même souris dessinées que l'aide des premiers gestes.
var _hint: AimHelp
## Bases connues (même dictionnaire que la partie) et base de réapparition.
var bases: Dictionary = {}
var home_base_getter: Callable
var home_raft_getter: Callable
var base_panel: BasePanel
## « Où aller ? », et la pierre de passage devant laquelle elle s'est ouverte.
var travel_panel: TravelPanel
## La case d'une pierre de passage, ou la clé d'une pierre de chemin.
var _travel_from: Variant = Vector3i.ZERO
var map_view: MapView
var bag_panel: BagPanel
## Le carnet de route à l'écran (J).
var journal_panel: JournalPanel
## La page des touches.
var keys_panel: KeysPanel
var image_panel: ImagePanel # posé sur la pause
var sound_panel: SoundPanel # pareil
## Aide sous le viseur, et les gestes que le joueur sait déjà faire (profil).
var aim_help: AimHelp
var lessons: GestureLessons
## Faux : ni aide à apprendre, ni ligne de la page des touches (les réponses
## aux clics sans effet restent ; tools/screenshot.gd, captures comparables).
var learning_shown := true
## Sous la piste, tant que l'aide sert : la touche de la page des touches.
var _keys_line: HBoxContainer
## Roue des émotes (G maintenu, jalon 8).
var emote_wheel: EmoteWheel
## Nombre de demandes du carnet envoyées au serveur (tests).
var journal_requests := 0
## Base dans laquelle se trouve le joueur (id), pour annoncer entrée et sortie.
var _current_base_id := 0
## Bases déjà connues avant cette image (_update_base_ui), et vrai s'il faut les
## relire : une base est arrivée, a changé ou a disparu (bases_changed).
var _bases_met := {}
var _bases_stale := true
## Annonce du biome : dernier biome relevé sous le joueur, depuis combien de
## temps (s), et dernier biome annoncé (-1 : aucun).
var _biome_seen := -1
var _biome_seen_time := 0.0
var _biome_announced := -1
var _biome_check_timer := 0.0
## Messages qui disent où l'on est (base, contrée) ; vrai si une pierre de passage vient d'y
## mener (leave_by_stone).
var _place_notes: Array[Label] = []
var _by_stone := false
var _by_water := false # au bord d'une eau à radeau (_is_by_water), relevé avec le biome
## Recettes dont on a déjà eu les ingrédients pendant cette session (clé ->
## true) : « Nouvelle recette possible » ne s'affiche qu'une fois par recette.
var _recipes_known := {}
var _passages_told := false # l'annonce des pierres de passage, une fois par partie
## Objets (pas les blocs) de l'inventaire à son dernier changement (clé ->
## nombre) : ce qui s'y ajoute est annoncé, « + 2 Baies ». Et l'annonce encore
## à l'écran de chaque objet : clé -> {label, n}.
var _items_seen := {}
var _item_notes := {}
## En haut à gauche : la ligne du jour (icône dessinée et « Jour N ·
## moment ») ; la place juste dessous est gardée pour d'autres lignes.
var top_left: VBoxContainer
var _top_left_place := Rect2() # leur place, la dernière fois qu'on les a vues
var _day_icon: DayIcon
var _day_label: Label
## Minute de jeu affichée par la ligne du jour (-1 : rien encore) : texte et
## icône ne sont refaits que quand elle change (environ 0,8 s réelle).
var _day_line_minute := -1
## Ce qui passe au milieu de l'écran (carte de l'aube, carte de texte) : le menu
## pause, « Où aller ? » et le voile, qui s'ouvrent là, le cachent d'un bloc (_hold_cards).
var _cards: Control
## La carte de texte affichée est celle d'une pierre qu'il vient de relire : partir la ferme.
var _text_asked := false
## Carte de l'aube (« Jour 4 », « Le soleil se lève. »), au tiers supérieur.
var _dawn_card: VBoxContainer
var _dawn_title: Label
var _dawn_sub: Label
var _dawn_tween: Tween
## Nombre de cartes de l'aube montrées (tests).
var dawn_cards_shown := 0
## Ligne « Règles du monde : Voyage » du menu pause.
var _rules_label: Label
## Copie du carnet de route du joueur (scenes/game.gd) : la piste affichée
## en est calculée (Journal.next_piste), rien d'autre.
var journal: Journal
## Pistes affichées (préférence du profil local, bouton du menu pause).
var pistes_shown := true
## Combien les radeaux se balancent sur la houle (WS.SWELL_CHOICES ; préférence du profil
## local, [options] swell) : qui a le mal de mer les remet à plat. Affichage seul, chez soi.
var swell_choice := WS.SWELL_SOFT
## Ligne de piste, sous la ligne du jour ; la piste affichée (clé et
## données) ; vrai pendant le trait d'encre et l'effacement.
var _piste_line: PisteLine
var _piste_key := ""
var _piste_said := "" # ce qui en est écrit, touches entre accolades
var _piste := {}
var _piste_finishing := false
var _piste_tween: Tween
var _pistes_button: Button
## Annonces « Carnet : … ✎ » et des souvenirs rapportés affichées (faux :
## l'entrée est notée dans la copie du carnet, le souvenir dans le profil,
## l'annonce seule est sautée ; tools/screenshot.gd, pour
## garder les captures comparables d'un jalon à l'autre).
var carnet_notices_shown := true
## Notification du carnet en cours (« Carnet : Tronc, Feuillage ✎ ») : on
## y ajoute les entrées notées à moins de WS.JOURNAL_NOTIFY_GROUP l'une de
## l'autre, jusqu'à WS.JOURNAL_NOTIFY_MAX_NAMES noms.
var _carnet_label: Label
var _carnet_names := PackedStringArray()
var _carnet_last_ms := 0
## Bouton « Bras visibles » du menu pause (réglage de CameraRig).
var _arms_button: Button
var _swell_button: Button
## Les colonnes et les grilles de la pause : _fit_pause les serre.
var _pause_gaps: Array[Container] = []
## Pierres de chemin reçues (même objet que la partie) : noms des pierres
## dans les annonces du carnet et son journal daté, aide devant une pierre.
var waystones: Waystones:
	set(v):
		waystones = v
		if journal_panel != null:
			journal_panel.waystones = v
			bag_panel.waystones = v
			remember_current_recipes()
## Carte de texte (fragment, relecture, écoute de la Pierre-Mère), sous la
## carte de l'aube : titre, texte ; depuis quand elle est là (ms) ; où le
## joueur s'est arrêté pour la lire (effacée au premier pas), `_text_settled`
## faux tant qu'il bouge (le repère le suit, depuis `_text_still_ms`).
var _text_card: PanelContainer
var _text_title: Label
var _text_body: Label
var _text_tween: Tween
var _text_from := Vector3.ZERO
var _text_since_ms := 0
var _text_settled := false
var _text_still_ms := 0
## Vrai quand la carte s'efface déjà (premier pas).
var _text_leaving := false
## Cartes de texte en attente ([titre, texte]) : montrées l'une après
## l'autre, quand la carte affichée s'est effacée et que le terrain est là
## (l'embrasement après le fragment de la cinquième pierre, « Pendant ton
## absence… » à l'arrivée).
var _text_queue: Array[PackedStringArray] = []
## Pas avant cet instant (ms) : une pierre s'allume, on la regarde (let_it_light).
var _text_queue_from := 0
## Corps du Passeur (jalon 10, Voyage) : jauges au-dessus de la barre, voile
## sombre d'une blessure, écran de l'évanouissement.
var body_gauges: BodyGauges
var breath_gauge: BreathGauge
var _gauge_box: Control
var _hurt_veil: TextureRect
var _faint_screen: ColorRect
var _faint_title: Label
var _faint_body: Label
var _faint_tween: Tween
## Écrans d'évanouissement montrés (tests).
var faint_screens_shown := 0
## Règles du monde reçues (ligne du menu pause, F3).
var _rules: WorldRules
## Cartes de texte montrées (tests).
var text_cards_shown := 0
## Cartes (texte, aube) tenues, cachées derrière la pause : elles reprennent où
## elles en étaient.
var _cards_held := false
## Messages à dire une fois la carte de texte lue : [texte, heure au plus tôt (ms)], et un
## titre si c'est une carte de plus.
var _notes_after_card: Array[Array] = []
## Annonce aux anciens (jalon 9) : regardée une fois par session, quand le
## terrain est là depuis WS.VETERAN_NOTICE_DELAY s (veteran_notice_due).
var veteran_notice_checked := false
var veteran_notice_shown := false
var _veteran_wait := 0.0


## La pause quand le monde n'a pas pu s'enregistrer (ask_leave).
var _leave_text: Label
var _leave_button: Button
var _quit_text := ""


func _ready() -> void:
	# Un CanvasLayer ne transmet pas de thème : chaque écran posé ici le reçoit.
	for c in get_children():
		_give_theme(c)
	child_entered_tree.connect(_give_theme)
	debug_label.visible = false
	crosshair.visible = false
	loading.visible = true
	# Tout au fond : rien d'autre du HUD ne se montre pendant qu'il est là, sauf la
	# pause, qui passe devant ; les messages attendent.
	veil = ArrivalVeil.new()
	add_child(veil)
	move_child(veil, 0)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ArrivalVeil.has_screen():
		veil.raise()
	_place_loading()
	pause_panel.color = UiStyle.DUSK
	pause_panel.visible = false
	hotbar.visible = false
	hotbar.slot_clicked.connect(func(i: int) -> void: player.interaction.select_slot(i))
	%ResumeButton.pressed.connect(close_pause)
	%QuitButton.pressed.connect(func() -> void: quit_requested.emit())
	_notifications = VBoxContainer.new()
	_notifications.name = "Notifications"
	_notifications.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_notifications.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notifications.offset_left = -WS.NOTIFICATION_WIDTH
	_notifications.offset_right = -WS.HUD_MARGIN
	_notifications.offset_top = WS.HUD_MARGIN
	_notifications.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notifications.add_theme_constant_override("separation", NOTICE_GAP)
	add_child(_notifications)
	_hint = AimHelp.new()
	_hint.name = "Hint"
	place_hint(CameraRig.Mode.FIRST)
	add_child(_hint)
	_slot_label = UiStyle.label("", UiStyle.WORLD_LABEL)
	_slot_label.name = "SlotLabel"
	_slot_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_slot_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_slot_label.offset_top = -WS.HOTBAR_LABEL_BOTTOM_OFFSET
	_slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slot_label.visible = false
	add_child(_slot_label)
	_build_day_line()
	_build_piste_line()
	_build_keys_line()
	_build_wind_line()
	_cards = Control.new()
	_cards.name = "Cards"
	_cards.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cards)
	_build_dawn_card()
	_build_text_card()
	_build_body_ui()
	var pause_box := %ResumeButton.get_parent()
	var stroke := UiStroke.create(PAUSE_STROKE_WIDTH)
	pause_box.add_child(stroke)
	pause_box.move_child(stroke, %ResumeButton.get_index())
	_rules_label = UiStyle.label("", UiStyle.NOTE_LABEL)
	_rules_label.name = "RulesLine"
	pause_box.add_child(_rules_label)
	pause_box.move_child(_rules_label, %ResumeButton.get_index())
	var session := _session()
	lessons = GestureLessons.new(session)
	aim_help = AimHelp.new()
	aim_help.name = "AimHelp"
	add_child(aim_help)
	pistes_shown = session == null or session.get_pistes_shown()
	# Reprendre d'abord ; le jeu, puis les réglages ; partir, à part.
	var doors := _pause_group(pause_box)
	_pause_button(doors, "JournalButton", "Carnet de route (%s)" % KeyLabels.of("toggle_journal"), func() -> void:
		close_pause()
		open_journal())
	_pause_button(doors, "PhotoButton", "Mode photo (%s)" % KeyLabels.of("photo_mode"), func() -> void:
		close_pause()
		player.camera_rig.enter_photo())
	_pause_button(doors.get_parent(), "HomeButton", "Rentrer chez moi (%s)" % KeyLabels.of("go_home"), func() -> void:
		close_pause()
		player.go_home())
	var settings := _pause_group(pause_box)
	_pause_button(settings, "KeysButton", "Touches (%s)" % KeyLabels.of("toggle_keys"), open_keys)
	var image_button := _pause_button(settings, "ImageButton", ImagePanel.TITLE_TEXT, func() -> void: image_panel.open())
	_pistes_button = _pause_button(settings, "PistesButton", "", func() -> void: set_pistes_shown(not pistes_shown, true))
	_arms_button = _pause_button(settings, "ArmsButton", "", func() -> void:
		player.camera_rig.set_arms_shown(not player.camera_rig.arms_shown, true)
		_refresh_arms_button())
	# Un long bouton avec un court : une rangée à eux, les colonnes d'au-dessus restent égales.
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", UiStyle.GAP)
	settings.get_parent().add_child(last)
	var sound_button := _pause_button(last, "SoundButton", SoundPanel.TITLE_TEXT, func() -> void: sound_panel.open())
	swell_choice = Swell.choice_of(session.get_option("swell", WS.SWELL_SOFT) if session != null else WS.SWELL_SOFT)
	_swell_button = _pause_button(last, "SwellButton", "", func() -> void:
		swell_choice = Swell.choice_after(swell_choice)
		if session != null:
			session.set_option("swell", swell_choice)
		_refresh_swell_button())
	# Large comme son mot le plus long : d'un clic à l'autre, rien ne bouge sous la souris.
	for choice: String in WS.SWELL_CHOICES:
		_swell_button.text = swell_text(choice)
		_swell_button.custom_minimum_size.x = maxf(_swell_button.custom_minimum_size.x, _swell_button.get_minimum_size().x)
	_refresh_swell_button()
	_refresh_pistes_button()
	var leaving := HSeparator.new()
	pause_box.add_child(leaving)
	pause_box.move_child(leaving, %QuitButton.get_index())
	_leave_text = UiStyle.label("", UiStyle.NEWS_LABEL)
	_leave_text.name = "LeaveText"
	_leave_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_box.add_child(_leave_text)
	pause_box.move_child(_leave_text, %QuitButton.get_index())
	_quit_text = %QuitButton.text
	_leave_button = _pause_button(pause_box, "LeaveButton", WorldTexts.LEAVE_ANYWAY, func() -> void: leave_requested.emit())
	_leave_button.theme_type_variation = UiStyle.QUIET_BUTTON
	_show_leave("")
	_pause_gaps.append(pause_box)
	pause_panel.resized.connect(_fit_pause)
	map_view = MapView.new()
	map_view.name = "Map"
	map_view.visible = false
	add_child(map_view)
	base_panel = BasePanel.new()
	base_panel.name = "BasePanel"
	add_child(base_panel)
	base_panel.closed.connect(_on_panel_closed)
	travel_panel = TravelPanel.new()
	travel_panel.name = "TravelPanel"
	add_child(travel_panel)
	travel_panel.closed.connect(_on_panel_closed)
	travel_panel.chosen.connect(func(place: Dictionary) -> void:
		travel_panel.close_panel()
		player.travel(_travel_from, place))
	travel_panel.read.connect(func() -> void:
		travel_panel.close_panel()
		player.read_stone(_travel_from))
	bag_panel = BagPanel.new()
	bag_panel.name = "BagPanel"
	add_child(bag_panel)
	bag_panel.closed.connect(_on_panel_closed)
	journal_panel = JournalPanel.new()
	journal_panel.name = "JournalPanel"
	add_child(journal_panel)
	journal_panel.closed.connect(_on_panel_closed)
	journal_panel.turtle = func() -> Dictionary:
		return player.great_field.turtle_news() if player != null and player.great_field != null else {}
	journal_panel.aurora_requested.connect(func() -> void:
		journal_panel.close_journal()
		aurora_requested.emit())
	keys_panel = KeysPanel.new()
	keys_panel.name = "KeysPanel"
	add_child(keys_panel)
	keys_panel.closed.connect(_on_panel_closed)
	image_panel = ImagePanel.new()
	image_panel.name = "ImagePanel"
	image_panel.in_game = true
	add_child(image_panel)
	sound_panel = SoundPanel.new()
	sound_panel.name = "SoundPanel"
	add_child(sound_panel)
	# La pause reste ouverte dessous, sans se montrer ni garder le clavier : un seul
	# papier à la fois.
	for over: Array in [[image_panel, image_button], [sound_panel, sound_button]]:
		var panel: Control = over[0]
		var button: Button = over[1]
		panel.visibility_changed.connect(func() -> void:
			pause_panel.modulate.a = 0.0 if panel.visible else 1.0
			pause_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if panel.visible else Control.FOCUS_BEHAVIOR_INHERITED)
		panel.connect(&"closed", func() -> void:
			if button.is_visible_in_tree():
				button.grab_focus(true))
	emote_wheel = EmoteWheel.new()
	emote_wheel.name = "EmoteWheel"
	add_child(emote_wheel)
	emote_wheel.chosen.connect(func(key: String) -> void:
		if player != null:
			player.emote(key))
	# Le voile de l'évanouissement, puis la pause, passent devant ce qui se lit en
	# jouant (jauges, aide sous le viseur, pistes), derrière les panneaux.
	for front: Control in [_faint_screen, pause_panel]:
		move_child(front, map_view.get_index() - 1)
	base_panel.rename_requested.connect(func(id: int, n: String) -> void:
		player.server.request_base_rename.rpc_id(WS.SERVER_PEER_ID, id, n))
	base_panel.guest_requested.connect(func(id: int, n: String, add: bool) -> void:
		player.server.request_base_guest.rpc_id(WS.SERVER_PEER_ID, id, n, add))
	base_panel.home_requested.connect(func(id: int) -> void:
		player.server.request_set_home.rpc_id(WS.SERVER_PEER_ID, id))


func _give_theme(c: Node) -> void:
	if c is Control and (c as Control).theme == null:
		(c as Control).theme = UiStyle.theme()


## Deux colonnes de boutons dans la pause, avant « revenir au menu » ; un bouton
## ajouté à leur parent prend toute la largeur, dessous.
func _pause_group(pause_box: Node) -> GridContainer:
	var line := HSeparator.new()
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", UiStyle.GAP)
	var grid := GridContainer.new()
	grid.columns = 2
	for gap in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(gap, UiStyle.GAP)
	group.add_child(grid)
	_pause_gaps.append_array([group, grid])
	for c: Control in [line, group]:
		pause_box.add_child(c)
		pause_box.move_child(c, %QuitButton.get_index())
	return grid


func _pause_button(group: Container, button_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	group.add_child(button)
	return button


## Affiche un message quelques secondes, puis il s'efface. Revient le
## message (son texte peut encore changer : voir journal_noted).
func notify(text: String) -> Label:
	print("[HUD] ", text)
	var label := UiStyle.label(text, UiStyle.SLIP_LABEL)
	label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_notifications.add_child(label)
	_set_notice(label, text)
	return label


## Deux messages au plus à la fois, les autres attendent. Derrière un panneau, la
## carte, la pause ou le voile de l'arrivée, tous se cachent et leur temps s'arrête ;
## sac ouvert, c'est lui qui dit le dernier (refus d'une fabrication, recette
## nouvelle), et leur temps passe.
func _update_notices(waiting: bool) -> void:
	var in_bag := bag_panel.visible and not waiting
	var hidden := waiting or is_panel_open() or _faint_screen.visible
	_notifications.visible = not hidden
	# Un long conseil va jusque sous eux : ils se mettent plus bas que lui.
	var line := Rect2(_piste_line.global_position, _piste_line.get_combined_minimum_size())
	var meets := _piste_line.is_visible_in_tree() and line.end.x > _notifications.get_parent_area_size().x + _notifications.offset_left
	_notifications.offset_top = line.end.y + NOTICE_GAP if meets else WS.HUD_MARGIN
	# Relevé avant que la nuit ne passe : « Tu t'endors. La nuit va passer. » ne vaut plus.
	if not player.is_resting() and not (sky != null and sky.is_night_passing()):
		for label: Label in _notifications.get_children():
			if NightRest.is_sleeper_text(label.text):
				label.queue_free()
	var alive: Array[Node] = _notifications.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	bag_panel.news = (alive.back() as Label).text if in_bag and not alive.is_empty() else ""
	for i in alive.size():
		var label: Label = alive[i]
		label.visible = i < NOTICES_SHOWN
		var tween: Tween = label.get_meta("fade")
		if in_bag or label.visible and not hidden:
			tween.set_speed_scale(NOTICE_HASTE if alive.size() > NOTICES_SHOWN else 1.0)
			tween.play()
		else:
			tween.pause()


## (Ré)écrit un message : le papier suit son texte, et le message reste à
## l'écran aussi longtemps qu'un nouveau.
func _set_notice(label: Label, text: String) -> void:
	label.text = text
	var paper := label.get_theme_stylebox("normal").get_minimum_size().x
	var wide := label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		label.get_theme_font_size("font_size")).x > NOTICE_TEXT_WIDTH
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = NOTICE_TEXT_WIDTH + paper if wide else 0.0
	_start_fade(label)


## Le message reste WS.NOTIFICATION_DURATION secondes (à partir de
## maintenant), puis s'efface.
func _start_fade(label: Label) -> void:
	if label.has_meta("fade"):
		(label.get_meta("fade") as Tween).kill()
	label.modulate.a = 1.0
	var tween := label.create_tween()
	tween.tween_interval(WS.NOTIFICATION_DURATION)
	tween.tween_property(label, "modulate:a", 0.0, 1.0)
	tween.tween_callback(label.queue_free)
	label.set_meta("fade", tween)


# --- Carnet de route et pistes (jalon 8) ---------------------------------------------

## Une entrée vient d'être notée dans le carnet (receive_journal_entry) :
## « Carnet : Tronc ✎ ». Celles qui suivent de près (WS.JOURNAL_NOTIFY_GROUP)
## rejoignent le même message : « Carnet : Tronc, Feuillage ✎ », jusqu'à
## WS.JOURNAL_NOTIFY_MAX_NAMES noms (au-delà, un nouveau message).
func journal_noted(category: String, key: String) -> void:
	if not carnet_notices_shown:
		return
	var entry_name := entry_name_of(category, key)
	var now := Time.get_ticks_msec()
	var grouped := _carnet_label != null and is_instance_valid(_carnet_label) \
		and not _carnet_label.is_queued_for_deletion() \
		and _carnet_names.size() < WS.JOURNAL_NOTIFY_MAX_NAMES \
		and now - _carnet_last_ms <= int(WS.JOURNAL_NOTIFY_GROUP * 1000.0)
	_carnet_last_ms = now
	if grouped:
		_carnet_names.append(entry_name)
		_set_notice(_carnet_label, carnet_notice(_carnet_names))
		print("[HUD] ", _carnet_label.text)
	else:
		_carnet_names = PackedStringArray([entry_name])
		_carnet_label = notify(carnet_notice(_carnet_names))


## Nom d'une entrée du carnet : celui d'une pierre de chemin est rempli
## d'après la liste reçue (« Pierre de chemin du marais »).
func entry_name_of(category: String, key: String) -> String:
	return JournalPanel.entry_name(category, key, waystones)


## Pistes de ce monde (`pistes` : celles du carnet) : sans pierres de chemin
## reçues (`ws` sans pierres, même avec une Mère : places toutes sautées),
## celles qui en parlent (condition dans la catégorie Pierres) sont sautées,
## pour qu'aucune piste ne reste impossible à finir ; celle qui demande
## d'approcher une bête aussi dans un monde sans bêtes (`rules` ; null : on ne
## sait pas, gardée). Rien à sauter : `pistes` lui-même (appelé à chaque image).
static func pistes_for_world(pistes: Array, ws: Waystones, rules: WorldRules = null) -> Array:
	var stones := ws != null and not ws.stones.is_empty()
	var beasts := rules == null or rules.animals_enabled()
	if stones and beasts:
		return pistes
	return pistes.filter(func(p: Dictionary) -> bool:
		var cond: Variant = p.get("done")
		if not cond is Dictionary:
			return true
		var about_beasts: bool = cond.get("cat") == Journal.BETES or cond.get("key") == Journal.TEND_ANIMAL
		return (stones or cond.get("cat") != Journal.PIERRES) and (beasts or not about_beasts))


## La piste du moment : une pierre trouvée qui attend passe devant les conseils
## du début (ils parleraient d'autre chose, parfois du contraire), sauf celui du
## soir ; ces conseils finis, relier ses bases ; {} sans. Sur le dos de la tortue-île, on ne
## coupe, ni ne pose, ni n'allume rien : de là, on peut encore appeler son radeau.
func current_piste() -> Dictionary:
	var guide := _guide_piste()
	if player != null and is_instance_valid(player) and player.carrier_under() is TurtleBody:
		var calls: bool = guide.get("done") is Dictionary and guide["done"].get("key") == Journal.SUMMON_RAFT
		guide = guide if calls else {}
		_remember_said(guide)
		return guide
	if guide.is_empty():
		guide = Journal.place_piste(journal, _pistes_here(), _piste_place()) if journal != null else {}
	_remember_said(guide)
	if guide.is_empty():
		return passage_piste()
	if guide.get("evening", false):
		return guide
	var asked := stone_piste(journal, waystones, inventory)
	return guide if asked.is_empty() else asked


## Relier ses bases par deux pierres de passage : ce qui reste à faire, tant qu'aucune ne
## répond à une autre ; {} si l'on n'a pas deux bases, si la Pierre-Mère ne brûle pas, ou si
## cela lui a déjà été dit dans une partie d'avant.
func passage_piste() -> Dictionary:
	var book := player.passages if player != null and is_instance_valid(player) else null
	if book == null or book.told_at_entry >= 2 or book.worth() < 2 or book.bases_with_stone() >= 2:
		return {}
	if inventory.get_count(Blocks.PASSAGE_STONE) == 0:
		return {"key": "waystone:piste.passage_stone", "passage": true, "recipe": PASSAGE_RECIPE, "text": PASSAGE_CRAFT}
	if book.bases_with_stone() == 0:
		return {"key": "waystone:piste.passage_first", "passage": true, "text": PASSAGE_FIRST}
	return {"key": "waystone:piste.passage_second", "passage": true, "text": PASSAGE_SECOND}


## Les pierres de passage, une base ou une pierre de chemin ont changé : la première fois
## qu'elles peuvent lui servir, le jeu le dit, une fois pour toutes les parties ; sur une
## carte de texte, donc, et non dans un message que d'autres pressent.
func _on_passages_changed() -> void:
	if _passages_told or player.passages.told_at_entry > 0 or player.passages.worth() < 1:
		return
	_passages_told = true
	_recipes_known[PASSAGE_RECIPE] = true # l'annonce vaut pour la recette
	_notes_after_card.append([KeyLabels.fill(PASSAGE_NEWS), _after_card_ms(), PASSAGE_NEWS_TITLE])


## Le conseil du moment (Journal.next_piste, pistes de ce monde), {} sans.
func _guide_piste() -> Dictionary:
	if journal == null or journal.pistes_done or sky == null:
		return {}
	return Journal.next_piste(journal, DayCycle.phase(sky.time), _pistes_here(), _piste_place())


## Les pistes de ce monde, sans celles qui n'ont qu'un endroit et qui s'y sont déjà dites.
func _pistes_here() -> Array:
	return pistes_for_world(CarnetContent.pistes(), waystones, _rules).filter(func(p: Dictionary) -> bool: return not _said_there.has(p["key"]))


## Une piste qui n'a qu'un endroit (« only_at ») s'y dit une fois : l'endroit quitté, après
## l'avoir eue SAID_MS sous les yeux, elle ne revient plus de la partie.
const SAID_MS := 4000
var _said_there := {}
var _saying := {}
var _saying_since := 0

func _remember_said(p: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if not _saying.is_empty() and _piste_place() != _saying["at"]:
		if now - _saying_since >= SAID_MS:
			_said_there[_saying["key"]] = true
		_saying = {}
	elif _saying.is_empty() and p.get("only_at", false):
		_saying = p
		_saying_since = now


## Où est le joueur, pour les conseils qui y ont leur place (Journal.PLACE_…), "" ailleurs.
func _piste_place() -> String:
	if player == null or not is_instance_valid(player):
		return ""
	if player.driving_raft != null or player.raft_under() != null:
		return Journal.PLACE_ABOARD
	return Journal.PLACE_SHORE if _by_water else ""


## Vrai au bord d'une eau où son radeau viendrait, tant qu'il ne l'a jamais appelé
## (ensuite, on ne la cherche plus).
func _is_by_water() -> bool:
	if journal == null or journal.pistes_done or journal.has(Journal.SAVOIR_FAIRE, Journal.SUMMON_RAFT) or not world.is_ready_for_play():
		return false
	var p := player.global_position
	return absf(p.y - WS.SEA_LEVEL) < WS.RAFT_SHORE_REACH \
		and player.interaction.raft_waters().has_room_near(RaftShape.original(), p, WS.RAFT_SHORE_LEAVE if _by_water else WS.RAFT_SHORE_REACH)


## Piste d'une pierre que ce joueur a trouvée et qui dort encore : {key, stone,
## text}. Celle dont il a déjà l'offrande (`bag`), sinon la dernière trouvée ;
## {} s'il n'y en a pas. Affichage seul, calculé à partir du carnet. Demandée à
## chaque image : une seule phrase s'écrit, celle de la pierre choisie, sinon l'image
## coûterait un peu plus à chaque pierre trouvée.
static func stone_piste(j: Journal, ws: Waystones, bag: Inventory) -> Dictionary:
	if ws == null or not j.entries.has(Journal.PIERRES):
		return {}
	var asked: Waystones.Stone = null
	var ready := false
	for key: String in j.entries[Journal.PIERRES]:
		var s: Waystones.Stone = ws.stones.get(key)
		var id := Waystones.offering_id(s) if s != null and not s.lit and not Waystones.has_riddle(s) else -1
		if id < 0:
			continue
		var has := bag != null and bag.has(id, s.amount)
		if has or not ready:
			asked = s
			ready = has
	if asked == null:
		return {}
	return {"key": asked.key + (".ready" if ready else ""), "stone": asked.key, "ready": ready,
		"text": Waystones.ready_piste(asked) if ready else Waystones.need_piste(asked)}


func _piste_is_done(p: Dictionary) -> bool:
	if p.has("passage"):
		return player.passages.bases_with_stone() >= 2
	if not p.has("stone"):
		return Journal.piste_done(journal, p)
	var s: Waystones.Stone = waystones.stones.get(p["stone"]) if waystones != null else null
	return s != null and s.lit


## Vrai si l'annonce aux anciens est à faire : les pistes sont finies (le
## carnet a déjà été ouvert), aucune pierre de chemin n'est dans le carnet,
## et le monde en a (calculé par le client seul : rien n'est stocké).
static func veteran_notice_due(j: Journal, ws: Waystones) -> bool:
	return j != null and j.pistes_done and ws != null and not ws.stones.is_empty() \
		and not Journal.has_prefix(j, Journal.PIERRES, WS.WAYSTONE_KEY_PREFIX)


## Une fois par session, WS.VETERAN_NOTICE_DELAY s après l'arrivée du
## terrain : l'annonce aux anciens, en carte de texte, si elle est à faire
## (dans la file : elle ne coupe pas « Pendant ton absence… »).
func _update_veteran_notice(delta: float, waiting: bool) -> void:
	if veteran_notice_checked or waiting:
		return
	_veteran_wait += delta
	if _veteran_wait < WS.VETERAN_NOTICE_DELAY:
		return
	veteran_notice_checked = true
	if veteran_notice_due(journal, waystones):
		veteran_notice_shown = true
		queue_text_card(VETERAN_NOTICE_TITLE, KeyLabels.fill(VETERAN_NOTICE_TEXT))


## Texte de la notification du carnet pour les entrées `names`.
static func carnet_notice(names: PackedStringArray) -> String:
	return "Carnet : %s ✎" % ", ".join(names)


func _build_piste_line() -> void:
	_piste_line = PisteLine.new()
	_piste_line.name = "PisteLine"
	_piste_line.theme_type_variation = UiStyle.WORLD_LABEL
	_piste_line.visible = false
	top_left.add_child(_piste_line)


## Montre ou masque les pistes ; `remember` : préférence enregistrée dans le
## profil local (bouton du menu pause).
func set_pistes_shown(shown: bool, remember := false) -> void:
	pistes_shown = shown
	var session := _session()
	if remember and session != null:
		session.set_pistes_shown(shown)
	_refresh_pistes_button()


## L'autoload Session (profil local) ; null hors du jeu.
func _session() -> Node:
	return get_node_or_null("/root/Session")


func _refresh_pistes_button() -> void:
	_pistes_button.text = "Pistes : %s" % ("affichées" if pistes_shown else "masquées")


func get_pistes_button_text() -> String:
	return _pistes_button.text


## Texte de la piste affichée, "" s'il n'y en a pas (ou pendant son
## effacement).
func piste_text() -> String:
	return _piste_line.text if _piste_line.visible and top_left.visible and not _piste_finishing else ""


## Clé de la piste affichée (ou qui s'efface), "" sinon.
func piste_key() -> String:
	return _piste_key


## Vrai pendant le trait d'encre et l'effacement d'une piste faite.
func is_piste_finishing() -> bool:
	return _piste_finishing


## Une seule piste à la fois, calculée à partir de la copie du carnet
## (Journal.next_piste) : aucune règle de jeu ici. Quand la piste affichée
## est faite : trait d'encre, effacement, puis la suivante.
func _update_piste() -> void:
	# La tête sous l'eau, rien de la surface ne lui parle.
	var shown := top_left.visible and pistes_shown and journal != null and not player.breath.under
	if not shown:
		_piste_line.visible = false
		return
	if _piste_finishing:
		_piste_line.visible = true
		return
	var next := current_piste()
	var next_key := str(next.get("key", ""))
	if next_key != _piste_key:
		if not _piste_key.is_empty() and _piste_is_done(_piste):
			_finish_piste()
			return
		_show_piste(next)
	elif not next.is_empty():
		_write_piste() # la nuit tombe pendant qu'elle est là
	_piste_line.visible = not _piste_key.is_empty()


func _show_piste(p: Dictionary) -> void:
	if _piste_tween != null:
		_piste_tween.kill()
	_piste = p
	_piste_key = str(p.get("key", ""))
	_piste_said = ""
	_write_piste()
	_piste_line.stroke = 0.0
	_piste_line.modulate.a = 0.0
	_piste_tween = _piste_line.create_tween()
	_piste_tween.tween_property(_piste_line, "modulate:a", WS.PISTE_ALPHA, WS.PISTE_FADE_IN)


## Écrit la piste affichée, telle qu'elle se dit à cette heure.
func _write_piste() -> void:
	var said := Journal.piste_text(_piste, DayCycle.phase(sky.time)) if sky != null else str(_piste.get("text", ""))
	if said != _piste_said or said.is_empty():
		_piste_said = said
		_piste_line.text = KeyLabels.fill(said)


## La piste affichée est faite : un trait d'encre la barre, puis elle
## s'efface (WS.PISTE_DONE_FADE en tout) ; la suivante vient ensuite.
func _finish_piste() -> void:
	_piste_finishing = true
	if _piste_tween != null:
		_piste_tween.kill()
	_piste_line.modulate.a = WS.PISTE_ALPHA
	var stroke_time := WS.PISTE_DONE_FADE * WS.PISTE_STROKE_PART
	_piste_tween = _piste_line.create_tween()
	_piste_tween.tween_property(_piste_line, "stroke", 1.0, stroke_time)
	_piste_tween.tween_property(_piste_line, "modulate:a", 0.0, WS.PISTE_DONE_FADE - stroke_time)
	_piste_tween.tween_callback(func() -> void:
		_piste_finishing = false
		_piste_key = ""
		_piste = {})


func _build_day_line() -> void:
	top_left = VBoxContainer.new()
	top_left.name = "TopLeft"
	top_left.position = Vector2(WS.HUD_MARGIN, WS.HUD_MARGIN)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.visible = false
	add_child(top_left)
	var line := HBoxContainer.new()
	line.name = "DayLine"
	line.add_theme_constant_override("separation", WS.DAY_ICON_GAP)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_child(line)
	_day_icon = DayIcon.new()
	_day_icon.name = "DayIcon"
	_day_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_day_icon)
	_day_label = UiStyle.label("", UiStyle.WORLD_LABEL)
	_day_label.name = "DayLabel"
	line.add_child(_day_label)


## « [T] toutes les touches », sous la piste, tant que le joueur apprend.
func _build_keys_line() -> void:
	_keys_line = InputGlyph.row(["toggle_keys"])
	_keys_line.name = "KeysLine"
	_keys_line.modulate.a = WS.PISTE_ALPHA
	_keys_line.visible = false
	_keys_line.add_child(UiStyle.label("toutes les touches", UiStyle.WORLD_LABEL))
	top_left.add_child(_keys_line)


## Le vent, sous tout le reste : plus haut, il pousserait la piste contre l'aide de la
## barre, en haut de l'écran elle aussi à la troisième personne.
func _build_wind_line() -> void:
	wind_vane = WindVane.new()
	top_left.add_child(wind_vane)


func _build_dawn_card() -> void:
	_dawn_card = VBoxContainer.new()
	_dawn_card.name = "DawnCard"
	_dawn_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_dawn_card.anchor_top = WS.DAWN_CARD_TOP
	_dawn_card.anchor_bottom = WS.DAWN_CARD_TOP
	_dawn_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dawn_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_dawn_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dawn_card.visible = false
	_cards.add_child(_dawn_card)
	_dawn_title = UiStyle.label("", UiStyle.WORLD_TITLE, WS.DAWN_CARD_FONT_SIZE)
	_dawn_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dawn_card.add_child(_dawn_title)
	_dawn_sub = UiStyle.label(SkyController.DAWN_TEXT, UiStyle.WORLD_LABEL, WS.DAWN_CARD_SUBTITLE_FONT_SIZE)
	_dawn_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dawn_card.add_child(_dawn_sub)


## Carte de l'aube : « Jour N » en grand, `subtitle` dessous (« Le soleil se
## lève. » ; après l'aurore : « La Pierre-Mère brûle. ») ; apparaît, reste,
## puis s'efface (WS.DAWN_CARD_*).
func show_dawn_card(day: int, subtitle: String = SkyController.DAWN_TEXT) -> void:
	print("[HUD] Jour %d — %s" % [day, subtitle])
	dawn_cards_shown += 1
	_dawn_title.text = "Jour %d" % day
	_dawn_sub.text = subtitle
	if _dawn_tween != null:
		_dawn_tween.kill()
	_dawn_card.modulate.a = 0.0
	_dawn_card.visible = true
	_dawn_tween = _dawn_card.create_tween()
	_dawn_tween.tween_property(_dawn_card, "modulate:a", 1.0, WS.DAWN_CARD_FADE_IN)
	_dawn_tween.tween_interval(WS.DAWN_CARD_HOLD)
	_dawn_tween.tween_property(_dawn_card, "modulate:a", 0.0, WS.DAWN_CARD_FADE_OUT)
	_dawn_tween.tween_callback(func() -> void: _dawn_card.visible = false)
	if _cards_held:
		_dawn_tween.pause()


func _build_text_card() -> void:
	_text_card = PanelContainer.new()
	_text_card.name = "TextCard"
	_text_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_text_card.anchor_top = WS.FRAGMENT_CARD_TOP
	_text_card.anchor_bottom = WS.FRAGMENT_CARD_TOP
	_text_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_text_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_card.visible = false
	_cards.add_child(_text_card)
	var page := VBoxContainer.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_constant_override("separation", UiStyle.GAP)
	_text_card.add_child(page)
	_text_title = UiStyle.label("", UiStyle.TITLE_LABEL, WS.FRAGMENT_CARD_TITLE_SIZE)
	page.add_child(_text_title)
	page.add_child(UiStroke.create(TEXT_CARD_STROKE_WIDTH, 4.0))
	_text_body = UiStyle.label("", &"Label", WS.FRAGMENT_CARD_TEXT_SIZE)
	_text_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_body.custom_minimum_size.x = WS.FRAGMENT_CARD_WIDTH
	page.add_child(_text_body)


## Carte de texte : le titre, puis le texte ; apparaît, reste, s'efface
## (WS.FRAGMENT_CARD_*), plus tôt dès le premier pas. Tout de suite, en
## coupant celle qui est affichée : seulement ce que le joueur vient de
## demander (relire une pierre, écouter la Pierre-Mère, touche E) ; ce qui
## arrive de lui-même (fragment lu, embrasement, absence, annonce aux
## anciens) passe par queue_text_card.
func show_text_card(title: String, text: String) -> void:
	print("[HUD] %s — %s" % [title, text])
	text_cards_shown += 1
	_text_queue.erase(PackedStringArray([title, text])) # relue avant d'être venue : une seule fois
	_text_title.text = title
	_text_body.text = text
	_text_card.reset_size() # la feuille se refait à la taille du texte
	if player != null and is_instance_valid(player):
		_text_from = player.global_position
	_text_since_ms = Time.get_ticks_msec()
	_text_still_ms = _text_since_ms
	_text_settled = false
	_text_leaving = false
	_text_asked = false
	if _text_tween != null:
		_text_tween.kill()
	_text_card.modulate.a = 0.0
	_text_card.visible = true
	_text_tween = _text_card.create_tween()
	_text_tween.tween_property(_text_card, "modulate:a", 1.0, WS.FRAGMENT_CARD_FADE_IN)
	_text_tween.tween_interval(WS.FRAGMENT_CARD_HOLD)
	_fade_text_card(_text_tween)
	if _cards_held:
		_text_tween.pause()


func _fade_text_card(tween: Tween) -> void:
	tween.tween_property(_text_card, "modulate:a", 0.0, WS.FRAGMENT_CARD_FADE_OUT)
	tween.tween_callback(func() -> void: _text_card.visible = false)


## Carte de texte qui attend son tour : montrée tout de suite si aucune
## carte n'est affichée et que le terrain est là, sinon après (une carte
## affichée n'est jamais coupée).
func queue_text_card(title: String, text: String) -> void:
	print("[HUD] (en attente) %s — %s" % [title, text])
	_text_queue.append(PackedStringArray([title, text]))


## Une pierre s'allume en `at` : si elle est sous les yeux du joueur, la carte de son fragment
## lui laisse voir cela.
func let_it_light(at: Vector3i) -> void:
	if player != null and is_instance_valid(player) and Waystones.horizontal_distance(player.global_position, at) <= WS.WAYSTONE_WITNESS_DISTANCE:
		_text_queue_from = Time.get_ticks_msec() + int(WS.CARD_AFTER_LIGHT * 1000.0)


## Dit `text` quand aucune carte de texte n'est à lire (elle prend toute
## l'attention), au plus tôt dans WS.NOTE_AFTER_CARD_DELAY : la carte qui vient du
## même événement arrive juste après.
func notify_after_card(text: String) -> void:
	_notes_after_card.append([text, _after_card_ms()])


static func _after_card_ms() -> int:
	return Time.get_ticks_msec() + int(WS.NOTE_AFTER_CARD_DELAY * 1000.0)


## Vrai si l'on a déjà sur soi, ou dans la barre, l'objet `key` qui le demande.
func _is_put_to_use(key: String) -> bool:
	return Items.kind(key) == WS.ITEM_KIND_GEAR and (player.interaction.hotbar.find(key) >= 0 or player.worn().values().has(key))


func _update_notes_after_card() -> void:
	if _text_card.visible or is_panel_open():
		return
	while _text_queue.is_empty() and not _notes_after_card.is_empty() and Time.get_ticks_msec() >= int(_notes_after_card[0][1]):
		var note: Array = _notes_after_card.pop_front()
		if note.size() > 3: # à quoi sert un objet : inutile à qui l'a déjà mis ou rangé
			if not _is_put_to_use(note[3]):
				notify(note[0])
		elif note.size() > 2:
			queue_text_card(note[2], note[0])
		else:
			notify(note[0])


## Le menu pause, la liste des lieux et le voile sont au milieu de l'écran, où passent les
## cartes : elles attendent qu'ils s'en aillent, feuille et trait compris.
func _hold_cards(held: bool) -> void:
	if held == _cards_held:
		return
	_cards_held = held
	_cards.visible = not held
	for tween: Tween in [_text_tween, _dawn_tween]:
		if tween != null and tween.is_valid():
			if held:
				tween.pause()
			else:
				tween.play()


## Cartes de texte en attente (tests).
func queued_text_cards() -> Array[PackedStringArray]:
	return _text_queue.duplicate()


func _update_text_queue(waiting: bool) -> void:
	if waiting or _text_queue.is_empty() or _text_card.visible or Time.get_ticks_msec() < _text_queue_from:
		return
	var next: PackedStringArray = _text_queue.pop_front()
	show_text_card(next[0], next[1])


## La carte de texte s'efface au premier pas (après un court temps de
## lecture), pas seulement à la fin de sa tenue. Le premier pas se compte
## depuis l'endroit où le joueur s'est arrêté : une carte reçue en marchant
## (fragment lu en passant, témoin en mouvement) reste lisible tant qu'il ne
## s'arrête pas (WS.FRAGMENT_CARD_STILL_*), jusqu'à la fin de sa tenue.
func _update_text_card() -> void:
	if not _text_card.visible or _text_leaving or player == null or not is_instance_valid(player):
		return
	var now := Time.get_ticks_msec()
	var here := player.global_position
	var moved := Vector2(here.x - _text_from.x, here.z - _text_from.z).length()
	if not _text_settled:
		if moved > WS.FRAGMENT_CARD_STILL_RADIUS:
			_text_from = here
			_text_still_ms = now
		elif now - _text_still_ms >= int(WS.FRAGMENT_CARD_STILL_TIME * 1000.0):
			_text_settled = true
		return
	if moved < WS.FRAGMENT_CARD_STEP or now - _text_since_ms < int(WS.FRAGMENT_CARD_MIN_READ * 1000.0):
		return
	_text_leaving = true
	if _text_tween != null:
		_text_tween.kill()
	_text_tween = _text_card.create_tween()
	_fade_text_card(_text_tween)


## Carte de texte affichée : [titre, texte], [] si elle est cachée.
func text_card() -> PackedStringArray:
	return PackedStringArray([_text_title.text, _text_body.text]) if _text_card.visible else PackedStringArray()


## Titre de la carte de l'aube affichée (« Jour 4 »), "" si elle est cachée.
func dawn_card_text() -> String:
	return _dawn_title.text if _dawn_card.visible else ""


## Ligne sous le jour de la carte de l'aube affichée, "" si elle est cachée.
func dawn_card_subtitle() -> String:
	return _dawn_sub.text if _dawn_card.visible else ""


## Ligne du jour affichée (« Jour 4 · matin »), "" si elle est cachée.
func day_line_text() -> String:
	return _day_label.text if top_left.visible else ""


## Règles du monde reçues : ligne du menu pause (« Voyage — sans vol libre ·
## forces et appétit » avec le corps du Passeur ; le nom seul sinon).
func set_rules(rules: WorldRules) -> void:
	_rules = rules
	bag_panel.rules = rules
	base_panel.rules = rules
	remember_current_recipes()
	if rules.body_enabled():
		_rules_label.text = "Règles du monde : %s — %s" % [rules.display_name(), rules.summary()]
	else:
		_rules_label.text = "Règles du monde : %s" % rules.display_name()


func get_rules_line() -> String:
	return _rules_label.text


## Efface tout de suite les messages affichés (tools/screenshot.gd).
func clear_notifications() -> void:
	for c in _notifications.get_children():
		_notifications.remove_child(c)
		c.queue_free()
	_carnet_label = null
	_carnet_names = PackedStringArray()
	_item_notes.clear()


func get_notification_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for c in _notifications.get_children():
		out.append((c as Label).text)
	return out


func setup(p_player: Player, p_world: World, p_inventory: Inventory) -> void:
	player = p_player
	world = p_world
	inventory = p_inventory
	inventory.changed.connect(_refresh_hotbar)
	player.interaction.hotbar_changed.connect(_refresh_hotbar)
	player.interaction.selection_changed.connect(func(_s: int) -> void:
		_refresh_hotbar()
		_show_slot_label())
	_refresh_hotbar()
	remember_current_recipes()
	inventory.changed.connect(_check_new_recipes)
	remember_current_items()
	inventory.changed.connect(_check_new_items)
	player.interaction.block_taken.connect(_on_gesture_done.bind(GestureLessons.TAKE))
	player.interaction.block_placed.connect(_on_gesture_done.bind(GestureLessons.PLACE))
	player.hoisted.connect(func() -> void: lessons.succeeded(GestureLessons.HOIST))
	breath_gauge.lessons = lessons
	player.interaction.selection_changed.connect(func(_slot: int) -> void: aim_help.clear_message())
	player.interaction.refused.connect(_on_aim_refused)
	player.interaction.item_used.connect(func(gesture: String) -> void: lessons.succeeded(gesture))
	player.interaction.missed.connect(_on_aim_missed)
	bag_panel.setup(inventory, player.interaction)
	player.base_panel_requested.connect(open_base_panel)
	player.places_requested.connect(open_places)
	if player.passages != null:
		player.passages.changed.connect(_on_passages_changed)
	player.notice_requested.connect(notify)
	player.text_card_requested.connect(func(title: String, text: String) -> void:
		show_text_card(title, text)
		_text_asked = true)
	player.camera_rig.mode_changed.connect(_on_camera_mode_changed)
	player.camera_rig.photo_mode_left.connect(_on_photo_mode_left)
	place_hint(player.camera_rig.mode)
	_refresh_arms_button()
	map_view.player = player
	emote_wheel.player = player
	player.emote_wheel = emote_wheel
	if world != null and world.shape != null:
		map_view.start_building(world.shape)


func _unhandled_input(event: InputEvent) -> void:
	if player != null and player.is_photo_mode():
		return # mode photo : aucun panneau (CameraRig garde les touches)
	if player != null and player.controls_paused() and not event.is_action_pressed("pause") \
			and not event.is_action_pressed("toggle_debug"):
		return # évanoui : ni carte, ni sac, ni carnet, ni roue (la pause reste)
	if event.is_action_pressed("toggle_debug"):
		debug_label.visible = not debug_label.visible
	elif event.is_action_pressed("toggle_map") and player != null and not base_panel.visible \
			and not pause_panel.visible and not bag_panel.visible and not journal_panel.visible:
		set_map_visible(not map_view.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_bag") and player != null and not base_panel.visible \
			and not pause_panel.visible and not player.waiting_for_terrain:
		open_bag() # le sac se ferme lui-même (il garde les touches tant qu'il est ouvert)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_journal") and player != null and not base_panel.visible \
			and not pause_panel.visible and not player.waiting_for_terrain:
		open_journal() # le carnet se ferme lui-même (il garde les touches tant qu'il est ouvert)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_keys") and player != null and not base_panel.visible \
			and not player.waiting_for_terrain:
		open_keys() # de la pause aussi ; la page se ferme elle-même (elle garde les touches)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("emote_menu") and can_open_emote_wheel():
		emote_wheel.open() # elle se ferme elle-même (G relâché, 1 à 5, Échap)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and player != null \
			and (base_panel.visible or map_view.visible or bag_panel.visible):
		base_panel.close_panel() # « Où aller ? » se ferme elle-même (elle garde les touches)
		bag_panel.close_bag()
		set_map_visible(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and player != null:
		if pause_panel.visible:
			close_pause()
		else:
			open_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("go_home") and player != null and map_view.visible:
		# La carte libère la souris : H y marche quand même (c'est écrit dessus).
		set_map_visible(false)
		player.go_home()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and player != null and not is_panel_open() \
			and not player.is_mouse_captured():
		# Clic dans la fenêtre après un changement d'application : on reprend.
		player.set_mouse_captured(true)


## La roue des émotes s'ouvre en jeu seulement : souris prise, aucun panneau
## ni carte ni pause, terrain chargé (le mode photo garde ses touches).
func can_open_emote_wheel() -> bool:
	var captured := player != null and (player.is_mouse_captured() or DisplayServer.get_name() == "headless")
	return captured and not player.waiting_for_terrain and not player.controls_paused() and not is_panel_open()


## Vrai si la pause, la carte ou un panneau est ouvert (jamais deux à la fois).
func is_panel_open() -> bool:
	return pause_panel.visible or base_panel.visible or travel_panel.visible or map_view.visible or bag_panel.visible \
		or journal_panel.visible or keys_panel.visible


## Panneau de la base `base_id` (E en visant son totem).
func open_base_panel(base_id: int) -> void:
	if not bases.has(base_id):
		return
	set_map_visible(false)
	travel_panel.close_panel()
	bag_panel.close_bag()
	journal_panel.close_journal()
	_refresh_base_panel(base_id)
	player.set_mouse_captured(false)


func _refresh_base_panel(base_id: int) -> void:
	var base: Dictionary = bases[base_id]
	base_panel.show_base(base, player.is_owner_of(base), player.is_member_of(base),
		base_id == _home_base())


## « Où aller ? », devant la pierre de passage `from` (E, quand elle mène à plusieurs lieux),
## ou la pierre de chemin de clé `from` (Player.stone_leads_on).
func open_places(from: Variant) -> void:
	set_map_visible(false)
	base_panel.close_panel()
	bag_panel.close_bag()
	journal_panel.close_journal()
	_travel_from = from
	_refresh_places()
	if travel_panel.visible:
		player.set_mouse_captured(false)


## La liste suit ce qui change, et se ferme si plus rien n'y est ouvert, ou si la pierre
## n'est plus là, ni à portée.
func _refresh_places() -> void:
	var eye := player.eye_position()
	if _travel_from is String:
		if player.passages.stone_in_reach(_travel_from, eye):
			var said := MOTHER_READ if _travel_from == WS.MOTHER_KEY else STONE_READ
			travel_panel.open(Passages.from_here(player.passages.stone_places(_travel_from), eye), eye, said.left(1).to_upper() + said.substr(1))
		else:
			travel_panel.close_panel()
		return
	var there := BlockInteraction.within_reach(eye, _travel_from, WS.REACH_TOLERANCE) and Blocks.is_passage(world.get_block(_travel_from))
	var places := Passages.from_here(player.passages.base_places(_travel_from), eye)
	if there and Passages.open_count(places) > 0:
		travel_panel.open(places, eye)
	else:
		travel_panel.close_panel()


func _home_base() -> int:
	return home_base_getter.call() if home_base_getter.is_valid() else 0


func set_map_visible(on: bool) -> void:
	if on:
		journal_panel.close_journal()
		travel_panel.close_panel()
	map_view.visible = on
	if player != null and not pause_panel.visible and not base_panel.visible and not travel_panel.visible \
			and not bag_panel.visible and not journal_panel.visible:
		player.set_mouse_captured(not on)


## Sac (Tab) : la carte se ferme, la souris est libérée pour cliquer.
func open_bag() -> void:
	if map_view.visible:
		set_map_visible(false)
	journal_panel.close_journal()
	travel_panel.close_panel()
	bag_panel.wanted = Journal.piste_recipe(current_piste()) if pistes_shown and journal != null else ""
	bag_panel.open_bag()
	player.set_mouse_captured(false)


## Le carnet de route (J) : le sac et la carte se ferment (jamais deux
## panneaux à la fois), la souris est libérée. On demande au serveur le
## carnet à jour (request_journal : distances et compteurs ne sont pas
## envoyés en continu) ; si la piste du moment est « ouvre ton carnet »,
## elle est faite (request_pistes_done, et la copie suit tout de suite).
func open_journal() -> void:
	if map_view.visible:
		set_map_visible(false)
	bag_panel.close_bag()
	travel_panel.close_panel()
	journal_panel.world_time = sky.time if sky != null else 0.0
	journal_panel.open_journal()
	player.set_mouse_captured(false)
	if journal != null and sky != null:
		var piste := _guide_piste()
		var cond: Variant = piste.get("done")
		if cond is Dictionary and (cond as Dictionary).get("ui") == Journal.UI_JOURNAL:
			journal.pistes_done = true
			player.server.request_pistes_done.rpc_id(WS.SERVER_PEER_ID)
	journal_requests += 1
	player.server.request_journal.rpc_id(WS.SERVER_PEER_ID)


## La page des touches : tout le reste se ferme (la pause aussi : en la fermant,
## on revient au jeu), la souris est libérée.
func open_keys() -> void:
	pause_panel.visible = false
	set_map_visible(false)
	bag_panel.close_bag()
	journal_panel.close_journal()
	travel_panel.close_panel()
	keys_panel.open(_rules if _rules != null else WorldRules.new(), lessons)
	player.set_mouse_captured(false)


## Copie du carnet, découvertes, « un second pseudo est venu ? » et point
## d'arrivée, pour le carnet à l'écran (scenes/game.gd, à l'arrivée).
func setup_journal(p_journal: Journal, p_discoveries: Discoveries, had_guests: Callable, p_arrival: Vector3) -> void:
	journal = p_journal
	journal_panel.setup(p_journal, p_discoveries, had_guests, p_arrival, nickname)


## Le carnet a changé (entrée notée, carnet à jour reçu, découverte) : le
## carnet affiché suit.
func journal_updated() -> void:
	if journal_panel.visible:
		journal_panel.world_time = sky.time if sky != null else journal_panel.world_time
		journal_panel.refresh()


## Un panneau se ferme : on reprend la souris si plus rien n'est ouvert.
func _on_panel_closed() -> void:
	if player != null and not is_panel_open():
		player.set_mouse_captured(true)


func open_pause() -> void:
	_show_leave("")
	pause_panel.visible = true
	_fit_pause()
	%ResumeButton.grab_focus(true) # au clavier tout de suite ; le contour attend une touche
	_refresh_arms_button()
	if player != null:
		player.set_mouse_captured(false)


## Dans une petite fenêtre, la pause se serre pour tenir en entier.
func _fit_pause() -> void:
	var sheet: Control = %ResumeButton.get_parent().get_parent()
	for gap: int in [UiStyle.GAP, UiStyle.ROW_MARGIN]:
		for c in _pause_gaps:
			c.add_theme_constant_override("v_separation" if c is GridContainer else "separation", gap)
		if sheet.get_combined_minimum_size().y + 2.0 * UiStyle.GAP <= pause_panel.size.y:
			return


## Le monde n'a pas pu s'enregistrer en partant : la pause s'ouvre, ou reste, dit ce qu'on
## risque de perdre, et partir se demande une seconde fois. Une fois arrangé
## (leave_settled), elle redevient la pause ordinaire.
func ask_leave(text: String) -> void:
	if not pause_panel.visible:
		close_everything()
		open_pause()
	_show_leave(text)
	%QuitButton.grab_focus(true)


func leave_settled() -> void:
	_show_leave("")


func _show_leave(text: String) -> void:
	var again := not text.is_empty() and text == _leave_text.text
	_leave_text.text = text
	_leave_text.visible = not text.is_empty()
	_leave_button.visible = not text.is_empty()
	# Une question à la fois ; et tout tient, même dans une petite fenêtre.
	for c: Control in _leave_text.get_parent().get_children().slice(%ResumeButton.get_index() + 1, _leave_text.get_index() - 1):
		c.visible = text.is_empty()
	%QuitButton.text = _quit_text if text.is_empty() else WorldTexts.LEAVE_RETRY
	if again:
		MenuPage.blink(_leave_text)


func _refresh_swell_button() -> void:
	_swell_button.text = swell_text(swell_choice)


static func swell_text(choice: String) -> String:
	return "Balancement du radeau : %s" % WS.SWELL_CHOICES[choice]["word"]


func _refresh_arms_button() -> void:
	if player != null:
		_arms_button.text = "Bras visibles : %s" % ("oui" if player.camera_rig.arms_shown else "non")


func get_arms_button_text() -> String:
	return _arms_button.text


## Mode photo : toute l'interface disparaît (réticule compris), et revient
## au retour.
func _on_camera_mode_changed(mode: CameraRig.Mode) -> void:
	visible = mode != CameraRig.Mode.PHOTO
	place_hint(mode)


## Aide contextuelle : au-dessus de la barre en première personne ; en
## troisième personne, en haut de l'écran (WS.HINT_THIRD_PERSON_TOP), pour ne
## pas couvrir le Passeur, qui est sous le centre de l'image (le barreur
## surtout, vu de haut et de loin).
func place_hint(mode: CameraRig.Mode) -> void:
	_hint.place(mode == CameraRig.Mode.FIRST)


## Hauteur de l'aide contextuelle (fraction de la hauteur de l'écran, depuis
## le haut, du bord haut du texte), pour les tests.
func hint_top_fraction() -> float:
	return _hint.anchor_top


## Retour du mode photo : « Photo enregistrée. » s'il y en a eu.
func _on_photo_mode_left(photos: int) -> void:
	if photos == 1:
		notify("Photo enregistrée.")
	elif photos > 1:
		notify("%d photos enregistrées." % photos)


func close_pause() -> void:
	pause_panel.visible = false
	if player != null:
		player.set_mouse_captured(true)


## La phrase d'attente : sous le petit rivage du voile, sinon au milieu de l'écran.
func _place_loading() -> void:
	loading.offset_top = WS.ARRIVAL_SKETCH_SIZE.y / 2.0 - WS.ARRIVAL_SKETCH_UP if veil.up else -LOADING_HALF
	loading.offset_bottom = loading.offset_top + LOADING_HALF * 2.0


func _process(delta: float) -> void:
	_place_loading() # avant tout le reste : elle attend déjà quand il n'y a pas encore de joueur
	if player == null or not is_instance_valid(player):
		return
	var waiting := player.waiting_for_terrain or veil.up
	loading.visible = waiting
	player.paused = pause_panel.visible or keys_panel.visible or image_panel.visible or sound_panel.visible
	# Un panneau, la carte ou la pause s'ouvre : la roue des émotes se ferme.
	if emote_wheel.visible and not can_open_emote_wheel():
		emote_wheel.close()
	# Le carnet, la page des touches ou la carte couvre presque tout l'écran, et la liste
	# des lieux peut descendre jusqu'à la barre : barre, viseur et aide reviennent ensuite.
	var reading := journal_panel.visible or keys_panel.visible or map_view.visible or travel_panel.visible
	_update_notices(waiting)
	hotbar.full = bag_panel.visible
	crosshair.visible = not waiting and not reading and not player.is_resting()
	hotbar.visible = not waiting and not reading
	_place_gauges(not waiting and not reading)
	# Une seule chose à lire à la fois : un panneau, puis la réponse à un clic, puis l'aide.
	var hint_now := hint() if not is_panel_open() and aim_help.message().is_empty() else ([] as Array[Dictionary])
	_hint.update(delta, hint_now, not hint_now.is_empty())
	_update_aim_help(delta, waiting)
	if _slot_label.visible:
		_slot_label_time -= delta
		_slot_label.visible = _slot_label_time > 0.0
	_update_base_ui()
	_update_biome(delta)
	_update_day_line(waiting)
	_update_piste()
	_hold_cards(pause_panel.visible or travel_panel.visible or veil.up)
	_update_text_card()
	_update_text_queue(waiting)
	_update_notes_after_card()
	_update_veteran_notice(delta, waiting)
	if debug_label.visible:
		debug_label.text = _debug_text()


## « Jour N · moment », l'icône et le conseil au-dessous ; cachés pendant le chargement,
## quand l'écran F3 (même coin) est ouvert, et sous un papier qui en couperait les mots.
func _update_day_line(waiting: bool) -> void:
	top_left.visible = sky != null and sky.running and not waiting and not debug_label.visible \
		and not journal_panel.visible and not keys_panel.visible and not map_view.visible and not _is_top_left_covered()
	if not top_left.visible:
		return
	_keys_line.visible = learning_shown and not lessons.finished()
	var raft := player.driving_raft
	wind_vane.visible = raft != null and is_instance_valid(raft) and raft.has_sails()
	if wind_vane.visible:
		wind_vane.follow(Wind.at(player.world.shape.world_seed, sky.time), raft.global_rotation.y)
	var minute := DayCycle.total_minutes(sky.time)
	if minute == _day_line_minute:
		return
	_day_line_minute = minute
	_day_label.text = DayCycle.day_line_text(sky.time)
	_day_icon.time = sky.time


## Vrai si le sac, ou la liste des lieux, passe sur les lignes en haut à gauche : une petite
## fenêtre. Cachées, elles perdent leur conseil et ne prennent plus la même place : sans se
## souvenir de celle qu'elles avaient, elles reviendraient une image sur deux.
func _is_top_left_covered() -> bool:
	if top_left.visible:
		_top_left_place = Rect2(top_left.global_position, top_left.get_combined_minimum_size())
	return bag_panel.visible and bag_panel.paper_rect().intersects(_top_left_place) \
		or travel_panel.visible and travel_panel.paper_rect().intersects(_top_left_place)


# --- Apprendre à prendre et à poser --------------------------------------------------

## Un bloc pris ou posé : l'appui compte (une fois), et ce que l'aide répondait
## au clic d'avant ne vaut plus.
func _on_gesture_done(_id: int, first: bool, gesture: String) -> void:
	aim_help.clear_message()
	if first:
		lessons.succeeded(gesture)


## Un clic qui ne peut rien faire dit pourquoi, sauf si l'aide affichée le dit déjà
## (le totem en main, trop près du départ) : elle suit chaque pas, et la réponse au
## clic d'avant, qui la cachait, s'en va.
func _on_aim_refused(text: String) -> void:
	if text == hint_text():
		aim_help.clear_message()
	else:
		aim_help.say(text)


## Un clic sans bloc à portée : on le dit tant que le geste s'apprend, s'il n'y a
## pas d'autre aide (bête, radeau…), jusqu'à ce qu'un bloc soit visé. Ensuite, le
## clic dans le vide reste muet.
func _on_aim_missed(placing: bool) -> void:
	if not learning_shown or not hint_text().is_empty():
		return
	if placing and learns_deck() and Blocks.is_deck(player.interaction.held_block()):
		aim_help.say(BlockInteraction.NO_DECK_TEXT, func() -> bool: return player.interaction.target_raft != null)
	elif not lessons.knows(GestureLessons.PLACE if placing else GestureLessons.TAKE):
		aim_help.say(BlockInteraction.NO_BLOCK_TEXT, player.interaction.aims_block)


## Vrai à bord d'un radeau où l'on bâtit, tant que l'on n'a encore rien posé sur aucun.
func learns_deck() -> bool:
	var raft := player.raft_under()
	return raft != null and player.is_crew_of(raft) and journal != null and not journal.has(Journal.SAVOIR_FAIRE, Journal.EXTEND_RAFT)


func _update_aim_help(delta: float, waiting: bool) -> void:
	var shown := not waiting and not is_panel_open() and not emote_wheel.visible and not player.controls_paused()
	aim_help.place(player.camera_rig.mode == CameraRig.Mode.FIRST)
	# L'autre aide est à la même place : pas de fondu entre les deux.
	aim_help.update(delta, aim_gestures() if shown else ([] as Array[Dictionary]), shown and not _hint.visible)


## Gestes à montrer sous le viseur : devant un bloc à portée, ceux que le joueur
## ne sait pas encore faire et qui marcheraient ici ; rien si une autre aide est
## affichée (totem, pierres, bête ; la barre d'un radeau se dit à leur suite : hint). La main vide, on dit comment avoir
## un bloc à poser, s'il y en a un. Au bord du pont, tant qu'on n'a rien bâti à bord :
## avec quoi l'agrandir.
func aim_gestures() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hand := player.interaction
	var aboard := hand.target_raft != null and player.driving_raft == null
	if not learning_shown or player.veiled or player.hoist != null or player.camera_rig.look_far > 0.0:
		return out
	var use := held_use()
	if not use.is_empty() and player.driving_raft == null and not player.is_resting() and _first_hint().is_empty():
		if hand.can_take_target() and not lessons.knows(GestureLessons.TAKE):
			out.append({"keys": ["break_block"], "text": "prendre"})
		out.append(use)
		return out
	if not (hand.aims_block() or aboard) \
			or not (aboard or _first_hint().is_empty() and held_hint().is_empty()):
		return out
	if aboard and learns_deck() and hand.aims_deck_edge():
		if Blocks.is_deck(hand.held_block()):
			return [{"keys": ["place_block"], "text": DECK_EXTEND}]
		var slot := hand.deck_slot()
		return [{"keys": ["slot_%d" % (slot + 1)] if slot >= 0 else ["toggle_bag"], "text": DECK_CHOOSE if slot >= 0 else DECK_NEED}]
	if lessons.finished():
		return out
	if not lessons.knows(GestureLessons.TAKE) and hand.can_take_target():
		out.append({"keys": ["break_block"], "text": "prendre"})
	if not lessons.knows(GestureLessons.PLACE) and hand.can_place_at_target() and (hand.held_block() == Blocks.AIR or hand.can_place_held()):
		match hand.in_hand():
			BlockInteraction.InHand.READY:
				out.append({"keys": ["place_block"], "text": "poser : %s" % Blocks.get_display_name(hand.held_block())})
			BlockInteraction.InHand.OTHER_SLOT:
				out.append({"keys": ["slot_1", "à", "slot_9", "ou", "hotbar_next"], "text": "choisir un bloc à poser"})
			BlockInteraction.InHand.BAG_ONLY:
				out.append({"keys": ["toggle_bag"], "text": "choisir un bloc à poser"})
	return out


## Ce que fait le clic droit avec l'objet en main, tant que cela s'apprend ; {} sinon.
func held_use() -> Dictionary:
	var key := player.interaction.held_item()
	match Items.act_of(key):
		WS.ITEM_ACT_LOOK_FAR when not lessons.knows(GestureLessons.LOOK_FAR):
			return _gesture(["place_block"], LOOK_FAR_HELP)
		WS.ITEM_ACT_EAT when player.rules.appetite_enabled() and not lessons.knows(GestureLessons.EAT):
			return _gesture(["place_block"], EAT_HELP % Items.display_name(key))
	return {}


# --- Corps du Passeur (jalon 10, Voyage) -------------------------------------------

## Jauges, voile d'une blessure et écran de l'évanouissement (cachés).
func _build_body_ui() -> void:
	_hurt_veil = TextureRect.new()
	_hurt_veil.name = "HurtVeil"
	_hurt_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt_veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hurt_veil.stretch_mode = TextureRect.STRETCH_SCALE
	_hurt_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_veil.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # une petite image étirée : sans carreaux
	var gradient := Gradient.new()
	gradient.set_color(0, Color(UiStyle.NIGHT, 0.0))
	gradient.set_color(1, UiStyle.NIGHT)
	gradient.add_point(0.55, Color(UiStyle.NIGHT, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	_hurt_veil.texture = tex
	_hurt_veil.visible = false
	add_child(_hurt_veil)
	_gauge_box = Control.new()
	_gauge_box.name = "BodyGauges"
	_gauge_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gauge_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gauge_box)
	body_gauges = BodyGauges.new()
	body_gauges.veil = _hurt_veil
	_gauge_box.add_child(body_gauges)
	var breath_veil := _hurt_veil.duplicate() as TextureRect
	breath_veil.name = "BreathVeil"
	add_child(breath_veil)
	move_child(breath_veil, _hurt_veil.get_index())
	breath_gauge = BreathGauge.new()
	breath_gauge.veil = breath_veil
	_gauge_box.add_child(breath_gauge)
	_faint_screen = ColorRect.new()
	_faint_screen.name = "FaintScreen"
	_faint_screen.color = UiStyle.NIGHT
	_faint_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_faint_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_faint_screen.visible = false
	add_child(_faint_screen)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	_faint_screen.add_child(box)
	_faint_title = UiStyle.label("", UiStyle.WORLD_TITLE)
	_faint_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_faint_title)
	_faint_body = UiStyle.label("", UiStyle.WORLD_LABEL, WS.FRAGMENT_CARD_TEXT_SIZE)
	_faint_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_faint_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_faint_body.custom_minimum_size.x = WS.FRAGMENT_CARD_WIDTH
	box.add_child(_faint_body)


## Les jauges suivent la barre (cachées avec elle : chargement, carnet
## ouvert), au-dessus : le corps à gauche, le souffle à droite. Le sac leur laisse la place : elles restent
## lisibles quand on y mange.
func _place_gauges(shown: bool) -> void:
	_gauge_box.visible = shown
	var rows := 2 if body_gauges.appetite_shown else 1
	var gs := BodyGauges.gauge_size(rows)
	var r := hotbar_rect(get_viewport().get_visible_rect().size)
	body_gauges.size = gs
	body_gauges.position = Vector2(r.position.x, r.position.y - WS.BODY_GAUGE_ABOVE_HOTBAR - gs.y)
	breath_gauge.breath = player.breath
	breath_gauge.size = BreathGauge.gauge_size()
	breath_gauge.position = Vector2(r.end.x - breath_gauge.size.x, r.position.y - WS.BODY_GAUGE_ABOVE_HOTBAR - breath_gauge.size.y)
	var top := body_gauges.position.y if body_gauges.active else breath_gauge.position.y
	var above := get_viewport().get_visible_rect().size.y - top + WS.BAG_ABOVE_GAUGES
	bag_panel.bottom = maxf(WS.BAG_BOTTOM_OFFSET, above) if body_gauges.active or breath_gauge.is_shown() else WS.BAG_BOTTOM_OFFSET


## Ferme tout ce qui couvre l'écran ou garde les touches (évanouissement) :
## mode photo (une photo en cours finit d'abord), roue des émotes, sac,
## carnet, page des touches, carte, panneau de base, liste des lieux.
func close_everything() -> void:
	if player != null and is_instance_valid(player):
		player.camera_rig.leave_photo()
	emote_wheel.close()
	bag_panel.close_bag()
	journal_panel.close_journal()
	keys_panel.close()
	image_panel.close()
	sound_panel.close()
	base_panel.close_panel()
	travel_panel.close_panel()
	set_map_visible(false)


## Évanouissement : l'écran s'éteint d'un coup, le texte reste
## WS.BODY_FAINT_SCREEN_SECONDS, puis l'image revient en fondu
## (WS.BODY_FAINT_FADE_SECONDS). Affichage seul.
func show_faint(title: String, text: String) -> void:
	print("[HUD] %s — %s" % [title, text])
	faint_screens_shown += 1
	_faint_title.text = title
	_faint_body.text = text
	if _faint_tween != null:
		_faint_tween.kill()
	_faint_screen.modulate.a = 1.0
	_faint_screen.visible = true
	_faint_tween = _faint_screen.create_tween()
	_faint_tween.tween_interval(WS.BODY_FAINT_SCREEN_SECONDS)
	_faint_tween.tween_property(_faint_screen, "modulate:a", 0.0, WS.BODY_FAINT_FADE_SECONDS)
	_faint_tween.tween_callback(func() -> void: _faint_screen.visible = false)


## Écran d'évanouissement affiché : [titre, texte], [] s'il est caché.
func faint_card() -> PackedStringArray:
	return PackedStringArray([_faint_title.text, _faint_body.text]) if _faint_screen.visible else PackedStringArray()


# --- Barre de blocs ----------------------------------------------------------------

## Rectangle de la barre de blocs (pixels) sur un écran de `view_size` :
## au plus large, centrée en bas (HotbarStrip).
static func hotbar_rect(view_size: Vector2) -> Rect2:
	return HotbarStrip.rect_in(view_size)


func _refresh_hotbar() -> void:
	if player != null and is_instance_valid(player):
		hotbar.show_slots(player.interaction.hotbar.slots, player.interaction.selected_slot, inventory)


## Oublie les annonces passées et tient pour connues les recettes que
## l'inventaire permet déjà : à l'arrivée, elles ne sont pas annoncées.
## (setup l'appelle : l'inventaire reçu du serveur doit être chargé avant.)
## Celles qu'il faut attendre (need_of) n'en sont pas : les règles et les pierres arrivent
## après l'inventaire, chacune refait le compte.
func remember_current_recipes() -> void:
	_recipes_known.clear()
	for key in _possible_recipes():
		_recipes_known[key] = true


## Recettes dont on a les ingrédients et qui n'attendent plus rien (clés).
func _possible_recipes() -> Array[String]:
	var waits := func(r: Dictionary) -> bool: return r.has("needs") and (_rules == null or Recipes.need_of(r, _rules, waystones) != Recipes.Need.MET)
	return Recipes.keys_with_ingredients(inventory).filter(func(key: String) -> bool: return not waits.call(Recipes.find(key))) \
		if inventory != null else ([] as Array[String])


## Annonce les recettes dont on vient d'avoir les ingrédients, une fois par
## session (« Nouvelle recette possible : Lanterne »), en un seul message si
## plusieurs le deviennent d'un coup.
func _check_new_recipes() -> void:
	var names := PackedStringArray()
	for key in _possible_recipes():
		if not _recipes_known.has(key):
			_recipes_known[key] = true
			names.append(Recipes.get_display_name(Recipes.find(key)))
	if names.size() == 1:
		notify("Nouvelle recette possible : %s (%s)" % [names[0], KeyLabels.of("toggle_bag")])
	elif names.size() > 1:
		notify("Nouvelles recettes possibles : %s (%s)" % [", ".join(names), KeyLabels.of("toggle_bag")])


## Tient pour connus les objets que l'inventaire contient déjà : à l'arrivée,
## ils ne sont pas annoncés.
func remember_current_items() -> void:
	_items_seen.clear()
	for key in inventory.item_keys():
		_items_seen[key] = inventory.get_item(key)


## Annonce les objets qui viennent de s'ajouter (glanés, cuisinés…) :
## « + 1 Œuf ». Un second du même objet pendant que l'annonce est à l'écran
## s'y ajoute (« + 2 Œufs »), sans nouveau message.
func _check_new_items() -> void:
	for key in inventory.item_keys():
		var gained: int = inventory.get_item(key) - int(_items_seen.get(key, 0))
		if gained <= 0:
			continue
		var note: Dictionary = _item_notes.get(key, {})
		if not note.is_empty() and is_instance_valid(note["label"]) and not note["label"].is_queued_for_deletion():
			note["n"] += gained
			_set_notice(note["label"], item_notice(key, note["n"]))
			print("[HUD] ", note["label"].text)
		else:
			_item_notes[key] = {"label": notify(item_notice(key, gained)), "n": gained}
			# Un outil ne se tient pas en main : sans cette phrase, on cherche comment s'en
			# servir. Elle attend que le sac se ferme, où on ne la verrait pas.
			if not Items.use_of(key).is_empty():
				_notes_after_card.append([KeyLabels.fill(Items.use_of(key)), _after_card_ms(), "", key])
	remember_current_items()


## Message du serveur. Déjà à l'écran (un bouton gardé redemande, et chaque refus
## revient) : il y reste plus longtemps, une seule fois. S'il commence par l'annonce d'un objet encore à l'écran
## (« + 1 Œuf », puis « + 1 Œuf, présent de l'outarde »), il la complète au
## lieu de la répéter.
func notify_message(text: String) -> void:
	for key: String in _item_notes:
		var label: Variant = _item_notes[key]["label"]
		if is_instance_valid(label) and not label.is_queued_for_deletion() and text.begins_with(label.text + ","):
			_item_notes.erase(key) # l'objet suivant aura sa propre annonce
			_set_notice(label, text)
			print("[HUD] ", text)
			return
	for label: Label in _notifications.get_children():
		if label.text == text and not label.is_queued_for_deletion():
			_start_fade(label)
			return
	notify(text)


## « + 1 Baie », « + 2 Baies ».
static func item_notice(key: String, n: int) -> String:
	return "+ %d %s" % [n, Items.counted_name(key, n)]


## Nom affiché pour la case `i` de la barre.
func slot_name(i: int) -> String:
	var entry: Variant = player.interaction.hotbar.slots[i]
	return "rien ici (%s : sac)" % KeyLabels.of("toggle_bag") if Hotbar.is_empty_entry(entry) else Items.entry_name(entry)


## Compte de chaque place de la barre (pour les tests), "" s'il n'y a rien à compter.
func get_hotbar_counts() -> PackedStringArray:
	var out := PackedStringArray()
	for i in WS.HOTBAR_SIZE:
		out.append(hotbar.count_text(i))
	return out


## Nom du bloc choisi au-dessus de la barre, pendant WS.HOTBAR_LABEL_TIME.
func _show_slot_label() -> void:
	_slot_label.text = slot_name(player.interaction.selected_slot)
	_slot_label.visible = true
	_slot_label_time = WS.HOTBAR_LABEL_TIME


func get_slot_label_text() -> String:
	return _slot_label.text if _slot_label.visible else ""


func _notification(what: int) -> void:
	# Retour dans le jeu : la disposition du clavier a pu changer entre-temps.
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		KeyLabels.forget()


## Aide affichée selon la situation du joueur : des gestes à la façon d'AimHelp,
## [] s'il n'y a rien à dire. La barre sous la main se dit après les gestes à apprendre
## (aim_gestures) ou ce que l'on tient (held_hint), jamais à leur place. À l'eau, un bord qui
## se prend passe avant E, qui marche toujours : on dit Espace tant que cela s'apprend, puis
## plus rien ; E ne se dit que là où aucun bord ne se prend.
func hint() -> Array[Dictionary]:
	var out := _breath_hint()
	if out.is_empty():
		out = _first_hint()
	if player.veiled or not out.is_empty() or player.hoist != null:
		return out
	out = held_hint()
	var tree := player.interaction.tree_word()
	if out.is_empty() and not tree.is_empty():
		out = aim_gestures()
		out.append(_gesture([], tree))
	if player.ledge != null:
		if learning_shown and not lessons.knows(GestureLessons.HOIST) and player.has_sure_ledge():
			out.append(_gesture(["jump"], RAFT_BOARD if player.ledge.raft is Raft else HOIST_UP))
	elif player.is_boarding() or not player.needs_helm_hint():
		pass # il y nage, ou l'on ne sait pas encore si un bord se prend
	elif player.raft_to_board() != null:
		out.append(_gesture(["interact"], RAFT_BOARD))
	elif player.nearest_raft() != null:
		if out.is_empty():
			out = aim_gestures()
		out.append(_gesture(["interact"], HELM_TAKE))
	return out


## Sous l'eau, le souffle court passe avant tout le reste.
func _breath_hint() -> Array[Dictionary]:
	var breath := player.breath
	if player.veiled or not breath.is_low() or not breath.under:
		return []
	if not breath.is_out():
		return [_gesture(["jump"], BREATH_LOW_TEXT) if player.can_surface() else _gesture([], BREATH_LOW_STUCK_TEXT)]
	return [_gesture([], BREATH_OUT_TEXT if player.can_surface() else BREATH_STUCK_TEXT)]


## Aide de ce que l'on fait, ou de ce que l'on vise et qui prend la touche E (même ordre
## que Player.interact), [] sinon.
func _first_hint() -> Array[Dictionary]:
	if player.veiled:
		return []
	if player.is_resting():
		return [_gesture(["move_forward"], BUNK_RISE)]
	if player.driving_raft != null:
		return [_gesture(["move_forward", "move_back"], "avancer, reculer"),
			_gesture(["move_left", "move_right"], "tourner"),
			_gesture(["interact"], HELM_DRIFT if player.lets_drift else HELM_MOOR)]
	var totem := player.targeted_base()
	if not totem.is_empty():
		return [_gesture(["interact"], "t'occuper de « %s »" % totem["name"] if player.is_member_of(totem)
			else "voir la base de %s" % totem["owner_name"])]
	var stone := stone_hint()
	if not stone.is_empty():
		return stone
	var passage := passage_hint()
	if not passage.is_empty():
		return passage
	var beast := beast_hint()
	if not beast.is_empty():
		return beast
	var bed := player.aimed_bed()
	return bunk_hint(bed) if not bed.is_empty() else ([] as Array[Dictionary])


## La même, en une phrase (« E : jeter l'ancre »).
func hint_text() -> String:
	return AimHelp.written(hint())


## Un geste d'une aide ; sans touche, des mots seuls.
static func _gesture(keys: Array, text: String) -> Dictionary:
	return {"keys": keys, "text": text}


## Ce que fera ce que l'on tient, quand il demande plus que la place d'un bloc : un totem,
## une pierre de passage ; [] pour un autre.
func held_hint() -> Array[Dictionary]:
	var held := totem_hint()
	return held if not held.is_empty() else held_passage_hint()


## Une pierre de passage en main : elle se pose là, ou pourquoi non ; rien face au vide, chez
## un autre, ni à bord, où c'est le clic qui répond.
func held_passage_hint() -> Array[Dictionary]:
	var hand := player.interaction
	if not Blocks.is_passage(hand.held_block()) or hand.raft_place != null or not hand.can_place_at_target():
		return []
	var refusal := player.placement_refusal(hand.held_block(), hand.target_place)
	return [_gesture(["place_block"], PASSAGE_PLACE) if refusal.is_empty() else _gesture([], refusal)]


## Le totem en main : ce qu'il fera là où on le poserait, ou pourquoi une base ne s'y
## fonde pas ; rien face au vide, ni chez soi, ni chez un autre.
func totem_hint() -> Array[Dictionary]:
	var hand := player.interaction
	if hand.get_selected_block() != Blocks.TOTEM or not hand.can_place_at_target():
		return []
	if hand.raft_place != null:
		return [_gesture([], TOTEM_ABOARD)]
	var at: Vector3i = hand.target_place
	if not player.base_at(at.x, at.z).is_empty():
		return []
	var refusal := player.totem_refusal(at)
	return [_gesture(["place_block"], "poser le totem, et fonder ta base ici") if refusal.is_empty() else _gesture([], refusal)]


## Aide devant la pierre de chemin visée (même ordre que Player.interact :
## après le totem, avant le radeau), [] si aucune.
func stone_hint() -> Array[Dictionary]:
	var key := player.targeted_stone()
	if key.is_empty():
		return []
	var on := OR_TRAVEL if player.stone_leads_on(key) else ""
	if key == WS.MOTHER_KEY:
		return [_gesture(["interact"], MOTHER_READ + on)]
	var s: Waystones.Stone = waystones.stones[key]
	if s.lit:
		return [_gesture(["interact"], STONE_READ + on)]
	if Waystones.has_riddle(s):
		return [_gesture(["interact"], "lire la gravure")]
	var id := Waystones.offering_id(s)
	if id < 0:
		return [_gesture([], Waystones.OFFERING_UNKNOWN_TEXT)]
	var have := inventory.get_count(id) if inventory != null else 0
	if have >= s.amount:
		return [_gesture(["interact"], "offrir %d × %s (tu en as %d)" % [s.amount, Blocks.get_display_name(id), have])]
	return [_gesture([], "Cette pierre attend %s." % Waystones.need_text(id, s.amount, have))]


## Aide devant la pierre de passage visée (après la pierre de chemin, avant la bête) : où E
## mène, ou pourquoi elle ne mène encore nulle part. [] si aucune.
func passage_hint() -> Array[Dictionary]:
	var from: Variant = player.targeted_passage()
	if from == null:
		return []
	var answer := player.passages.at_stone(from, player.eye_position())
	if answer.has("say"):
		return [_gesture([], answer["say"])]
	return [_gesture(["interact"], PASSAGE_GO % answer["go"]["name"] if answer.has("go") else PASSAGE_CHOOSE)]


## Aide devant le lit visé (après la bête, avant la barre) : à terre, on s'y allonge, sans
## plus ; à bord, la couchette fait aussi son chez-soi. La nuit, elle dit qu'on y dort.
func bunk_hint(bed: Array) -> Array[Dictionary]:
	if player.rests_there(bed) and player.bed_refusal(bed) != "":
		return [_gesture([], player.bed_refusal(bed))]
	var night := sky != null and NightRest.is_night(sky.time)
	var rest := BUNK_REST if not night else BUNK_SLEEP if player.others.is_empty() else BUNK_SLEEP_TOO
	if bed[0] == Bed.ASHORE:
		return [_gesture(["interact"], rest)]
	var raft: Raft = player.rafts[bed[0]]
	if not player.is_crew_of(raft):
		return [_gesture(["interact"], rest if night else BUNK_OTHER % raft.owner_name)]
	if player.rests_there(bed):
		return [_gesture(["interact"], rest), _gesture(["go_home"], BUNK_HOME)]
	return [_gesture(["interact"], BUNK_CHOOSE)]


## Aide devant la bête visée (même ordre que Player.interact : après la
## pierre, avant le radeau) : son nom, ce qu'elle pense de ce joueur, et ce que
## fera la main approchée (même ordre que AnimalKeeper.tend : un présent, la
## nourrir, une caresse) ; [] si aucune. Frapper n'y est pas proposé.
func beast_hint() -> Array[Dictionary]:
	var v := player.interaction.beast()
	if v == null:
		return []
	var beast_name: String = v.def["name"]
	if v.is_wary():
		return [_gesture([], BEAST_WARY % beast_name)]
	var tend := _gesture(["interact"], BEAST_TEND)
	if v.has_gift():
		return [_gesture([], BEAST_GIFT % beast_name), tend]
	if v.follows():
		return [_gesture([], BEAST_FOLLOWS % beast_name), tend]
	var treat: Variant = Animals.treat_in(v.def, inventory)
	if treat != null:
		tend = _gesture(["interact"], BEAST_FEED % Items.entry_name(treat))
	return [_gesture([], beast_name), tend]


## La partie vient de recevoir ou d'oublier une base.
func bases_changed() -> void:
	_bases_stale = true


## Annonce l'entrée et la sortie d'une zone de base ; garde le panneau de base
## à jour (ou le ferme si la base a disparu).
func _update_base_ui() -> void:
	var here := player.current_base()
	var here_id := int(here.get("id", 0))
	if here_id != _current_base_id:
		if here_id != 0:
			# Une base qui vient de naître là où l'on est : son totem l'a déjà dit.
			if _bases_met.has(here_id):
				_notify_place("Te revoilà à « %s »." % here["name"] if player.is_member_of(here)
					else "Tu arrives chez %s." % here["owner_name"])
		elif bases.has(_current_base_id):
			_notify_place("Tu quittes « %s »." % bases[_current_base_id]["name"])
		_current_base_id = here_id
	if _bases_stale:
		_bases_stale = false
		_bases_met = bases.duplicate()
	if base_panel.visible:
		if bases.has(base_panel.base_id):
			_refresh_base_panel(base_panel.base_id)
		else:
			base_panel.close_panel()
	if travel_panel.visible:
		_refresh_places()


## Relève le biome sous le joueur deux fois par seconde ; s'il reste le même
## pendant WS.BIOME_ANNOUNCE_DELAY, on l'annonce (« Marais — on y trouve : … »).
func _update_biome(delta: float) -> void:
	if world == null or not is_instance_valid(world) or world.shape == null or player.waiting_for_terrain:
		return
	_biome_check_timer -= delta
	if _biome_check_timer > 0.0:
		return
	_biome_check_timer = WS.BIOME_CHECK_INTERVAL
	_by_water = _is_by_water()
	var p := player.global_position
	var column := world.shape.column(floori(p.x), floori(p.z))
	var biome := column.y
	# Un lac, ou l'eau le long d'une côte, n'a pas de nom à dire : l'océan s'annonce au large.
	if biome == Biomes.OCEAN and Journal.region_of(biome, 0.0, p.y, column.x) != Journal.REGION_OPEN_SEA:
		_biome_seen = -1
		return
	if biome != _biome_seen:
		_biome_seen = biome
		_biome_seen_time = 0.0
		return
	_biome_seen_time += WS.BIOME_CHECK_INTERVAL
	if _biome_seen_time < WS.BIOME_ANNOUNCE_DELAY:
		return
	var known := _by_stone and journal != null and journal.has(Journal.CONTREES, world.region_at(p))
	_by_stone = false
	if biome != _biome_announced:
		_biome_announced = biome
		if not known:
			_notify_place(Biomes.announce_text(biome))


func _notify_place(text: String) -> void:
	_place_notes = _place_notes.filter(func(l: Variant) -> bool: return is_instance_valid(l))
	_place_notes.append(notify(text))


## Une pierre vient de l'emporter : ce qui disait où il était, ou ce qu'il y relisait, ne vaut plus ; et la
## contrée où il arrive, que montre le voile, ne se redit pas à qui la connaît.
func leave_by_stone() -> void:
	for label: Variant in _place_notes:
		if is_instance_valid(label):
			label.queue_free()
	_place_notes.clear()
	if _text_asked and _text_card.visible:
		_text_tween.kill()
		_text_card.visible = false
	_by_stone = true


# --- Debug ---------------------------------------------------------------------

func _debug_text() -> String:
	var p := player.global_position
	var lines := PackedStringArray()
	lines.append("Waystone — %d FPS" % Engine.get_frames_per_second())
	lines.append("Pseudo : %s" % nickname)
	lines.append("Position : %.1f / %.1f / %.1f" % [p.x, p.y, p.z])
	lines.append("Chunk : %s" % str(ChunkEdits.chunk_of(Vector3i(p.floor()))))
	if world != null and is_instance_valid(world) and world.shape != null:
		lines.append("Seed : %d" % world.shape.world_seed)
		var col := world.shape.column(floori(p.x), floori(p.z))
		lines.append("Hauteur du sol : %d — biome : %s" % [col.x, Biomes.get_display_name(col.y)])
		lines.append("Blocs modifiés : %d" % world.edits.get_edit_count())
	if sky != null:
		lines.append("Heure : %s" % sky.clock_text())
	var t: Variant = player.interaction.target
	if t != null:
		lines.append("Visé : %s (%s)" % [str(t), Blocks.get_display_name(world.get_block(t))])
	elif player.interaction.raft_cell != null:
		var cell: Vector3i = player.interaction.raft_cell
		lines.append("Visé à bord : %s (%s)" % [cell, Blocks.get_display_name(player.interaction.target_raft.structure.get_block(cell))])
	lines.append("Vol : %s (F)%s" % ["oui" if player.flying else "non", " — dans l'eau" if player.in_water else ""])
	if animal_field != null:
		lines.append(animal_field.debug_text())
	if body_gauges != null and body_gauges.active:
		lines.append("Forces : %d/%d — appétit : %d/%d" % [body_gauges.health, WS.BODY_HEALTH_MAX,
			Body.appetite_pips(body_gauges.appetite), int(WS.BODY_APPETITE_MAX)])
		# Chute suivie : connue du serveur seul (en solo ou chez l'hôte).
		var sp: ServerPlayer = player.server.get_player(player.multiplayer.get_unique_id()) \
			if player.server != null and player.server.is_running() else null
		if sp != null and sp.body != null:
			lines.append("Chute suivie (serveur) : %.1f blocs" % sp.body.tracked_fall())
	return "\n".join(lines)
