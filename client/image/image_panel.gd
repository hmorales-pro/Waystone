class_name ImagePanel
extends Control
## L'écran « Image », ouvert du menu (scenes/main.gd) et de la pause (Hud) :
## automatique, ou la qualité, la définition et le nombre d'images choisis à la
## main ; « Refaire l'essai » ; « Mesurer l'ordinateur », et le compte rendu à copier
## (ImageReport). Chaque choix est gardé et appliqué tout de suite, sauf
## la qualité, qui vaut au prochain monde ouvert : l'écran le dit. En jeu, il se pose
## sur la pause, qui reste ouverte dessous. Dans une petite fenêtre, il se resserre et
## défile entre son titre et ses boutons.

signal closed

const TITLE_TEXT := "Image"
const AUTO_TEXT := "Automatique"
const MANUAL_TEXT := "À la main"
const AUTO_NOTE := "Le jeu choisit d'après l'essai, puis adapte la définition du monde s'il ralentit."
const AUTO_NO_TRIAL := "Le jeu part de la qualité moyenne et adapte la définition du monde s'il ralentit."
const AUTO_FORCED := "Le jeu garde cette qualité et adapte la définition du monde s'il ralentit."
const MANUAL_NOTE := "Rien ne change tout seul. Si ça ralentit, baisse d'abord la définition du monde."
const QUALITY_TEXT := "Qualité"
const SCALE_TEXT := "Définition du monde"
const CAP_TEXT := "Images par seconde"
const CAP_SCREEN_TEXT := "l'écran"
const QUALITY_LATER := "Ce monde reste en qualité %s ; le prochain monde ouvert sera en %s."
const QUALITY_FORCED := "Qualité donnée au lancement : %s. Sans cette option (--qualite), le jeu mesure ton ordinateur et choisit lui-même."
const EASED := "Ça ralentissait encore en qualité %s : le jeu reste en %s. « Refaire l'essai » pour revenir en arrière."
const NOT_KEPT := "Ton profil ne se lit pas : ces choix valent jusqu'à la fermeture du jeu."
const TRIAL_TEXT := "Refaire l'essai"
const TRIAL_LATER := "L'essai se fera au retour au menu."
const TRIAL_NONE := "Pas encore d'essai sur cet écran."
const MEASURE_TEXT := "Mesurer l'ordinateur"
const STOP_TEXT := "Arrêter la mesure"
const MEASURE_NOTE := "Ça ralentit ? Un essai, quelques minutes de jeu, le même essai : tu sauras si ton ordinateur chauffe ou si c'est le jeu. Rien n'est envoyé."
const MEASURE_ON := "La mesure est en route : joue quelques minutes, là où ça ralentit, puis reviens au menu."
const MEASURE_LATER := "La mesure commencera au retour au menu."
const COPY_TEXT := "Copier le compte rendu"
const COPIED_TEXT := "Copié"
const SHOW_TEXT := "Montrer le fichier"
const CLOSE_TEXT := "Fermer ({pause})"
const CAP_MOST_TEXT := "%d au plus"

const WIDTH := 660.0
const TITLE_STROKE_WIDTH := 80.0
const LABEL_WIDTH := 190.0
## Place laissée autour dans une petite fenêtre, et hauteur montrée au moins.
const SCREEN_MARGIN := 12.0
const SCROLL_MIN := 80.0
const GAP := 12
const ROW_GAP := 6
## Hauteurs gardées, texte ou pas : rien ne saute sous la souris quand on choisit,
## et l'écran est au même endroit au menu et en jeu.
const TWO_LINES := 56.0
const ROW_HEIGHT := 34.0

## Dans une partie : la qualité et l'essai attendent.
var in_game := false
## Qualité du monde ouvert, pour dire si le choix attend le prochain.
var _shown_quality := ""
var _profile: Node
## Le titre, ce qui défile au besoin (`_box`), et les boutons du bas.
var _sheet: VBoxContainer
var _scroll: ScrollContainer
var _box: VBoxContainer
var _footer: HBoxContainer
var _choices: VBoxContainer
var _panel: PanelContainer


func _ready() -> void:
	_profile = ImageSettings.profile()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiStyle.theme()
	visible = false
	var dusk := ColorRect.new()
	dusk.color = UiStyle.DUSK
	dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dusk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dusk)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	center.add_child(_panel)
	_sheet = VBoxContainer.new()
	_sheet.add_theme_constant_override("separation", GAP)
	_panel.add_child(_sheet)
	_sheet.add_child(UiStroke.title(TITLE_TEXT, TITLE_STROKE_WIDTH))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_sheet.add_child(_scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", GAP)
	_scroll.add_child(_box)
	_footer = HBoxContainer.new()
	_footer.name = "Footer"
	_footer.add_theme_constant_override("separation", GAP)
	_sheet.add_child(_footer)
	resized.connect(_fit)
	# Les textes à la ligne ne donnent leur hauteur qu'une fois leur largeur connue.
	_box.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)


func open() -> void:
	if _shown_quality.is_empty():
		_shown_quality = _quality_now()
	_build()
	move_to_front()
	visible = true
	for b: Button in _box.get_node("Ways").get_children():
		if b.button_pressed:
			b.grab_focus(true) # au clavier tout de suite ; le contour attend une touche


func close() -> void:
	if visible:
		visible = false
		closed.emit()


## Garde toutes les touches tant qu'il est ouvert (celles qui mènent d'un bouton à
## l'autre passent).
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(_event: InputEvent) -> void:
	if visible:
		get_viewport().set_input_as_handled()


static func _quality_now() -> String:
	return ImageSettings.quality_text(VisualSettings.quality(), VisualSettings.is_light())


# --- Contenu ---------------------------------------------------------------------------

## Largeur et hauteur : celles du contenu, ou ce que laisse la fenêtre.
func _fit() -> void:
	var room := size - Vector2.ONE * 2.0 * SCREEN_MARGIN
	_panel.custom_minimum_size.x = minf(WIDTH, room.x)
	var others := _panel.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var wanted := _box.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(wanted, maxf(room.y - others, SCROLL_MIN))
	# Le contour du bouton choisi au clavier déborde un peu : coupé seulement s'il le faut.
	_scroll.clip_contents = _scroll.custom_minimum_size.y < wanted


func _build() -> void:
	for part: Control in [_box, _footer]: # les mêmes, vidés : ce qui défile reste à sa place
		for n in part.get_children():
			part.remove_child(n)
			n.queue_free()
	var c := ImageSettings.chosen(_profile)
	var auto: bool = c["auto"]
	var trial := ImageSettings.trial(_profile, ImageSettings.signature(get_window()))
	_box.add_child(_text(_trial_text(trial), &"Label", TWO_LINES))
	var ways := HBoxContainer.new()
	ways.name = "Ways"
	ways.custom_minimum_size.y = ROW_HEIGHT
	ways.add_theme_constant_override("separation", ROW_GAP)
	_box.add_child(ways)
	for way: Array in [[AUTO_TEXT, true], [MANUAL_TEXT, false]]:
		ways.add_child(_choice(way[0], auto == way[1], _choose_way.bind(way[1])))
	# Ce qui demande l'attention passe avant l'explication habituelle.
	var note := _quality_note(c)
	if note.is_empty():
		_box.add_child(_text(_auto_note(trial) if auto else MANUAL_NOTE, UiStyle.NOTE_LABEL, TWO_LINES))
	else:
		_box.add_child(_text(note, UiStyle.NEWS_LABEL, TWO_LINES))
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", ROW_GAP)
	_box.add_child(_choices)
	if auto:
		_add_now()
	else:
		_add_choices(c)
	if VisualSettings.relief(): # comme l'essai, dont la mesure se sert
		_add_report()
		var again := Button.new()
		again.name = "TrialButton"
		again.text = TRIAL_TEXT
		again.disabled = ImageSettings.again
		again.pressed.connect(_ask_trial)
		_footer.add_child(again)
		if ImageSettings.again:
			_footer.add_child(UiStyle.label(TRIAL_LATER, UiStyle.NOTE_LABEL))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer.add_child(gap)
	var done := Button.new()
	done.name = "CloseButton"
	done.text = KeyLabels.fill(CLOSE_TEXT)
	done.pressed.connect(close)
	_footer.add_child(done)
	_fit()


func _add_choices(c: Dictionary) -> void:
	var qualities: Array = []
	for q: String in WS.QUALITY_LEVELS:
		qualities.append([ImageSettings.quality_text(q), q])
	var scales: Array = []
	for s in WS.IMAGE_SCALES:
		scales.append([ImageSettings.scale_text(s), s])
	var caps: Array = []
	for cap in WS.IMAGE_CAPS:
		caps.append([str(cap) if cap > 0 else CAP_SCREEN_TEXT, cap])
	for line: Array in [["quality", QUALITY_TEXT, qualities], ["scale", SCALE_TEXT, scales], ["cap", CAP_TEXT, caps]]:
		var key: String = line[0]
		var row := _add_row(key.capitalize(), line[1])
		if key == "quality" and VisualSettings.quality_is_explicit(): # donnée au lancement : rien à choisir
			row.add_child(UiStyle.label(_quality_now()))
			continue
		for o: Array in line[2]:
			row.add_child(_choice(o[0], c[key] == o[1], _choose.bind(key, o[1])))


## En automatique : les mêmes lignes, à la même place, avec ce qui sert en ce moment.
func _add_now() -> void:
	var keeper := ImageKeeper.of(get_window())
	var scale := keeper.scale() if keeper != null else 1.0
	for line: Array in [["Quality", QUALITY_TEXT, _quality_now()],
			["Scale", SCALE_TEXT, ImageSettings.scale_text(scale)], ["Cap", CAP_TEXT, CAP_MOST_TEXT % WS.IMAGE_CAP_DEFAULT]]:
		_add_row(line[0], line[1]).add_child(UiStyle.label(line[2]))


## « Mesurer l'ordinateur », où l'on en est, et le dernier compte rendu.
func _add_report() -> void:
	var on := ImageReport.asked()
	var kept := "" if on else ImageReport.kept()
	ImageReport.fresh = false
	_box.add_child(HSeparator.new())
	var row := HFlowContainer.new() # à la ligne dans une petite fenêtre
	row.name = "Measure"
	row.add_theme_constant_override("h_separation", ROW_GAP)
	row.add_theme_constant_override("v_separation", ROW_GAP)
	_box.add_child(row)
	var button := _button(row, STOP_TEXT if on else MEASURE_TEXT, _stop_report if on else _ask_report)
	button.disabled = on and not ImageReport.by_hand # lancé avec --mesure
	if not kept.is_empty():
		var copy := _button(row, COPY_TEXT, DisplayServer.clipboard_set.bind(kept))
		copy.pressed.connect(func() -> void: copy.text = COPIED_TEXT)
		_button(row, SHOW_TEXT, func() -> void:
			OS.shell_show_in_file_manager(ProjectSettings.globalize_path(ImageReport.path)))
	var note := ImageReport.to_do(kept)
	if on:
		note = MEASURE_LATER if ImageReport.trials.is_empty() else MEASURE_ON
	elif note.is_empty():
		note = MEASURE_NOTE
	_box.add_child(_text(note, UiStyle.NEWS_LABEL if on else UiStyle.NOTE_LABEL, TWO_LINES))


func _button(row: Control, text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_pressed)
	row.add_child(b)
	return b


func _add_row(row_name: String, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = row_name
	row.custom_minimum_size.y = ROW_HEIGHT
	row.add_theme_constant_override("separation", ROW_GAP)
	var label := UiStyle.label(text)
	label.custom_minimum_size.x = minf(LABEL_WIDTH, size.x * LABEL_WIDTH / WIDTH)
	row.add_child(label)
	_choices.add_child(row)
	return row


## Ce que l'essai a trouvé, ou pourquoi il n'y en a pas.
func _trial_text(trial: Dictionary) -> String:
	if VisualSettings.quality_is_explicit():
		return QUALITY_FORCED % VisualSettings.quality()
	if not VisualSettings.relief(): # la scène de l'essai est celle du relief
		return ""
	return ImageTrial.said(trial) if ImageSettings.usable(trial) else TRIAL_NONE


static func _auto_note(trial: Dictionary) -> String:
	if VisualSettings.quality_is_explicit():
		return AUTO_FORCED
	return AUTO_NOTE if VisualSettings.relief() and ImageSettings.usable(trial) else AUTO_NO_TRIAL


## Ce qu'il faut savoir du choix : pas gardé, plus léger que l'essai, ou pour plus tard.
func _quality_note(c: Dictionary) -> String:
	if not ImageSettings.memory.is_empty():
		return NOT_KEPT
	if VisualSettings.quality_is_explicit():
		return ""
	var most := ImageSettings.eased(_profile)
	var plan := ImageSettings.plan(c, ImageSettings.trial(_profile, ImageSettings.signature(get_window())), get_window().size, most)
	var next := ImageSettings.quality_text(plan["quality"], plan["light"])
	if in_game and next != _shown_quality:
		return QUALITY_LATER % [_shown_quality, next]
	if c["auto"] and not most.is_empty():
		return EASED % [WS.QUALITY_LEVELS[mini(WS.QUALITY_LEVELS.find(most) + 1, WS.QUALITY_LEVELS.size() - 1)], most]
	return ""


func _text(text: String, variation: StringName, height := 0.0) -> Label:
	var l := UiStyle.label(text, variation)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.y = height
	return l


func _choice(text: String, taken: bool, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.set_pressed_no_signal(taken)
	b.theme_type_variation = UiStyle.CHOICE_BUTTON
	b.pressed.connect(on_pressed)
	return b


# --- Choix -----------------------------------------------------------------------------

func _choose_way(auto: bool) -> void:
	var c := ImageSettings.chosen(_profile)
	if not auto and c["auto"]: # on part de ce qui est à l'écran
		var keeper := ImageKeeper.of(get_window())
		c["quality"] = VisualSettings.quality()
		c["scale"] = keeper.scale() if keeper != null else 1.0
		c["cap"] = WS.IMAGE_CAP_DEFAULT
	c["auto"] = auto
	_apply(c)


func _choose(key: String, value: Variant) -> void:
	var c := ImageSettings.chosen(_profile)
	c[key] = value
	_apply(c)


func _apply(c: Dictionary) -> void:
	ImageSettings.choose(_profile, c)
	if not in_game:
		ImageSettings.apply_quality(_profile, get_window())
	ImageKeeper.refresh_in(get_window())
	_rebuild()


## Refait le contenu ; le clavier reste sur la même case.
func _rebuild() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var shown := focused != null and focused.has_focus(true) # contour montré : au clavier
	var at: Array[int] = [] # rang de la case dans sa ligne, de la ligne dans la sienne…
	if focused != null and _sheet.is_ancestor_of(focused):
		var n: Node = focused
		while n != _sheet:
			at.push_front(n.get_index())
			n = n.get_parent()
	_build()
	var now: Node = _sheet
	for i in at:
		if i >= now.get_child_count():
			return
		now = now.get_child(i)
	if now is Button:
		(now as Button).grab_focus(not shown)


func _ask_trial() -> void:
	ImageSettings.again = true
	await _try_now()


func _ask_report() -> void:
	ImageReport.start()
	if not in_game:
		ImageReport.install(get_window())
	await _try_now()


func _stop_report() -> void:
	ImageReport.stop()
	_rebuild()


## L'essai demandé : tout de suite au menu, au retour au menu en jeu.
func _try_now() -> void:
	if in_game:
		_rebuild()
		return
	close()
	await ImageTrial.before_playing(get_parent() as Control)
	if not visible:
		open()
