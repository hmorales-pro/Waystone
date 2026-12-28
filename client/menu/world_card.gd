class_name WorldCard
extends VBoxContainer
## La fiche d'un monde, un cran après la liste du menu : le reprendre, le renommer, le
## dupliquer, changer ses options, revenir à l'une de ses copies, le mettre à la corbeille.
## Cinq vues dans la même feuille, une seule chose à la fois : la fiche, son nouveau nom, ses
## options (WorldOptions), ses copies, et le « oui » d'un retour en arrière. Échap et « Retour » remontent d'une vue, puis
## rendent la liste. Le clavier se pose toujours sur ce qui ne change rien.
## Aucun geste ne s'éteint parce que le monde est ouvert ailleurs : chacun regarde où il
## en est quand on le demande (WorldShelf), et la fiche dit ce qui n'a pas pu se faire.

signal play_requested(world: String)
signal left
## Le monde vient de partir à la corbeille, où il est `id` : la liste le dit, avec de quoi
## le reprendre.
signal thrown_away(world: String, id: String)
signal world_renamed(from: String, to: String)
## Une autre vue vient de se montrer (le menu y ignore la fin d'un double-clic).
signal turned

enum View { CARD, RENAME, COPIES, CONFIRM, OPTIONS }

const TITLE_STROKE_WIDTH := 90.0
const GAP := 10
const LIST_GAP := 6
const COPY_HEIGHT := 40.0
const LINE_HEIGHT := 22.0

## Le monde pris servira à jouer à plusieurs : il se choisit, il ne s'ouvre pas.
var choosing := false
var world := ""
var view := View.CARD
## Ce qui vient de se passer, sous le titre ; un neuf à chaque vue.
var news: MenuNews
## La liste de la vue montrée, que la feuille ajuste à la fenêtre ; null s'il n'y en a pas.
var list: ScrollContainer
## Fait un travail qui peut durer, sans figer le menu : work.call(texte, travail) (menu).
var work: Callable
var _copy := {}
## Ce que la fiche montre du monde : [WorldShelf.entry, ouvert ailleurs].
var _seen := []


func _init() -> void:
	add_theme_constant_override("separation", GAP)


## `said`, `offers` : ce qui vient de se passer (MenuNews.say).
func open(w: String, said := "", offers := []) -> void:
	var again := w == world and view == View.CARD and is_visible_in_tree() and not said.is_empty() and news.said() == said
	world = w
	show_view(View.CARD, {}, said, offers)
	if again:
		MenuPage.blink(news)


func show_view(v: View, copy := {}, said := "", offers := []) -> void:
	view = v
	_copy = copy
	list = null
	news = MenuNews.new()
	news.say(said, offers)
	MenuPage.clear(self)
	match v:
		View.CARD: _build_card()
		View.RENAME: _build_rename()
		View.COPIES: _build_copies()
		View.CONFIRM: _build_confirm()
		View.OPTIONS: _build_options()
	add_child(news)
	move_child(news, 1) # sous le titre
	MenuPage.focus_first(self)
	turned.emit()


## Remonte d'une vue ; de la fiche, à la liste.
func back() -> void:
	match view:
		View.CARD: left.emit()
		View.CONFIRM: show_view(View.COPIES)
		_: show_view(View.CARD)


## Vrai si le monde n'est plus comme la fiche le montre (ouvert, fermé, renommé d'ailleurs).
func is_stale() -> bool:
	return _seen != _read()


func _read() -> Array:
	return [WorldShelf.entry(world), WorldShelf.is_open(world)]


func _build_card() -> void:
	_seen = _read()
	var e: Dictionary = _seen[0]
	add_child(MenuPage.title(world, TITLE_STROKE_WIDTH))
	if e.is_empty(): # parti entre-temps : ce qui vient d'être dit l'explique
		add_child(HSeparator.new())
		add_child(MenuPage.footer(back))
		return
	if e["state"] == WorldShelf.State.UNREADABLE:
		add_child(MenuPage.text(WorldTexts.CARD_UNREADABLE, &"Label"))
		add_child(MenuPage.button(WorldTexts.SHOW_FOLDER, func() -> void:
			OS.shell_show_in_file_manager(ProjectSettings.globalize_path(WorldSave.world_dir(world)))))
	else:
		var copies := WorldShelf.copies(world)
		if _seen[1] and not news.visible:
			add_child(MenuPage.text(WorldTexts.CARD_OPEN_ELSEWHERE, UiStyle.AWAY_LABEL))
		else:
			add_child(MenuPage.text(WorldTexts.facts(e), UiStyle.NOTE_LABEL))
		if e["mend"]:
			add_child(MenuPage.text(WorldTexts.HOME_MEND, UiStyle.AWAY_LABEL))
		var play := MenuPage.button(WorldTexts.CHOOSE if choosing else WorldTexts.PLAY, func() -> void: play_requested.emit(world), UiStyle.PRIMARY_BUTTON)
		var other_name := MenuPage.button(WorldTexts.RENAME, _enter.bind(View.RENAME))
		play.visible = not news.asks() # « Réessayer » le remplace
		add_child(play)
		add_child(MenuPage.pair(other_name, MenuPage.button(WorldTexts.DUPLICATE, _duplicate)))
		MenuPage.down(play, other_name)
		var options := MenuPage.button(WorldTexts.OPTIONS_BUTTON, _enter.bind(View.OPTIONS))
		add_child(MenuPage.pair(options,
			MenuPage.button(WorldTexts.GO_BACK, _enter.bind(View.COPIES), &"", not copies.is_empty())))
		MenuPage.down(other_name, options)
		add_child(MenuPage.text(WorldTexts.copies_note(copies), UiStyle.NOTE_LABEL))
	add_child(HSeparator.new())
	add_child(MenuPage.footer(back, MenuPage.button(WorldTexts.TRASH, _throw_away, UiStyle.QUIET_BUTTON)))


func _build_rename() -> void:
	add_child(MenuPage.title(WorldTexts.RENAME_TITLE, TITLE_STROKE_WIDTH))
	var field := LineEdit.new()
	field.name = "NewName"
	field.text = world
	field.max_length = maxi(WS.WORLD_NAME_MAX, world.length())
	add_child(field)
	var line := MenuPage.text("", UiStyle.NOTE_LABEL)
	line.name = "NameLine"
	line.custom_minimum_size.y = LINE_HEIGHT # rien ne saute sous la souris
	add_child(line)
	var yes := MenuPage.button(WorldTexts.RENAME_YES, _rename)
	yes.name = "RenameYes"
	add_child(MenuPage.pair(MenuPage.button(WorldTexts.RENAME_NO, back), yes))
	field.text_changed.connect(func(_t: String) -> void: _judge_name())
	field.text_change_rejected.connect(func(_t: String) -> void: line.text = WorldTexts.NAME_LONGEST % WS.WORLD_NAME_MAX)
	field.text_submitted.connect(func(_t: String) -> void:
		if not yes.disabled:
			_rename())
	_judge_name()
	field.select_all.call_deferred()


## Le nom écrit se peut-il ? Sinon la ligne dit pourquoi ; changé pour l'ordinateur
## (signes interdits), elle dit ce qu'il sera.
func _judge_name() -> void:
	var typed: String = ($NewName as LineEdit).text
	var clean := WorldShelf.clean_name(typed)
	var taken := WorldShelf.taken_by(clean, world) if not clean.is_empty() else ""
	var line: Label = $NameLine
	line.text = ""
	if not taken.is_empty():
		line.text = WorldTexts.NAME_TAKEN % WorldTexts.shown(taken)
	elif not clean.is_empty() and clean != typed.strip_edges() and typed != world:
		line.text = WorldTexts.NAME_BECOMES % clean
	line.theme_type_variation = UiStyle.NEWS_LABEL if not taken.is_empty() else UiStyle.NOTE_LABEL
	var yes: Button = find_child("RenameYes", true, false)
	yes.disabled = clean.is_empty() or not taken.is_empty()
	yes.focus_mode = Control.FOCUS_NONE if yes.disabled else Control.FOCUS_ALL


func _build_options() -> void:
	add_child(MenuPage.title(WorldTexts.OPTIONS_TITLE, TITLE_STROKE_WIDTH))
	var page := WorldOptions.new(world, WorldShelf.options(world))
	page.changed.connect(_set_option)
	add_child(page)
	add_child(HSeparator.new())
	add_child(MenuPage.footer(back))


func _build_copies() -> void:
	add_child(MenuPage.title(WorldTexts.COPIES_TITLE, TITLE_STROKE_WIDTH))
	add_child(MenuPage.text(WorldTexts.COPIES_INTRO % WorldTexts.shown(world), &"Label"))
	add_child(MenuPage.text(WorldTexts.COPIES_QUESTION, UiStyle.NEWS_LABEL))
	var rows: Array[Control] = []
	for c: Dictionary in WorldShelf.copies(world):
		var b := MenuPage.button(WorldTexts.capital(WorldTexts.when(c)), show_view.bind(View.CONFIRM, c), UiStyle.ROW_BUTTON, c["readable"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = COPY_HEIGHT
		var said := UiStyle.label(WorldTexts.copy_note(c), UiStyle.NOTE_LABEL)
		said.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		said.offset_right = -WorldRow.SIDE
		said.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		said.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(said)
		rows.append(b)
	list = MenuPage.scroll(rows, COPY_HEIGHT, LIST_GAP)
	add_child(list)
	add_child(MenuPage.footer(back))


func _build_confirm() -> void:
	add_child(MenuPage.title(WorldTexts.CONFIRM_TITLE, TITLE_STROKE_WIDTH))
	var said := WorldTexts.CONFIRM_TEXT % [WorldTexts.shown(world), WorldTexts.when(_copy), _copy["day"]]
	if WorldShelf.entry(world).get("had_guests"):
		said += " " + WorldTexts.CONFIRM_GUESTS
	add_child(MenuPage.text(said, &"Label"))
	add_child(MenuPage.text(WorldTexts.CONFIRM_KEPT, &"Label"))
	add_child(MenuPage.pair(MenuPage.button(WorldTexts.CONFIRM_NO, back), MenuPage.button(WorldTexts.CONFIRM_YES, _go_back)))


# --- Gestes ------------------------------------------------------------------------------

## Vers son nouveau nom, ses options ou ses copies : pas la peine d'y aller si le monde est tenu. Le
## geste, lui, regardera de nouveau.
func _enter(v: View) -> void:
	var found: WorldHold.Found = await work.call(WorldTexts.A_MOMENT, WorldHold.look.bind(WorldSave.world_dir(world), WS.HOLD_LOOK_WAIT_MS))
	if found == WorldHold.Found.FREE:
		show_view(v)
	else:
		open(world, WorldTexts.refusal(found, world))


func _rename() -> void:
	var from := world
	var wanted: String = ($NewName as LineEdit).text
	if wanted == from:
		show_view(View.CARD)
		return
	var done: Dictionary = await work.call(WorldTexts.A_MOMENT, WorldShelf.rename.bind(from, wanted))
	if done["ok"] and done["name"] != from:
		world_renamed.emit(from, done["name"])
	open(done["name"], WorldTexts.why(done["why"], from))


## La page montre toujours ce qui est écrit : refusée, la case revient d'elle-même.
func _set_option(key: String, on: bool) -> void:
	var done: Dictionary = await work.call(WorldTexts.A_MOMENT, WorldShelf.set_options.bind(world, {key: on}))
	if done["why"] == WorldShelf.Why.GONE:
		open(world, WorldTexts.why(done["why"], world))
		return
	show_view(View.OPTIONS, {}, WorldTexts.OPTION_KEPT if done["ok"] else WorldTexts.why(done["why"], world))
	MenuPage.focus((find_children("*", "WorldOptions", true, false)[0] as WorldOptions).box_of(key))


func _duplicate() -> void:
	var from := world
	var done: Dictionary = await work.call(WorldTexts.DUPLICATING % WorldTexts.shown(from), WorldShelf.make_double.bind(from))
	if done["ok"]:
		open(done["name"], (WorldTexts.DUPLICATED if (done["left"] as Array).is_empty() else WorldTexts.DUPLICATED_PARTLY) % WorldTexts.shown(from))
	else:
		open(from, WorldTexts.why(done["why"], from))


func _go_back() -> void:
	var c := _copy
	var done: Dictionary = await work.call(WorldTexts.GOING_BACK % WorldTexts.shown(world), WorldShelf.go_back.bind(world, c["id"]))
	var said := WorldTexts.WENT_BACK_BINNED if done["binned"] else WorldTexts.WENT_BACK
	open(world, said % [WorldTexts.when(c), c["day"]] if done["ok"] else WorldTexts.why(done["why"], world))


func _throw_away() -> void:
	var done: Dictionary = await work.call(WorldTexts.A_MOMENT, WorldShelf.throw_away.bind(world))
	if done["ok"]:
		thrown_away.emit(world, done["id"])
	else:
		open(world, WorldTexts.why(done["why"], world))
