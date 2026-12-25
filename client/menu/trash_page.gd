class_name TrashPage
extends VBoxContainer
## La corbeille des mondes, une page du menu : les récupérer un à un, ou la vider, en
## deux gestes. Rien ne s'y efface tout seul. Un monde dont le dossier a disparu y laisse
## ses copies : le récupérer le refait.

## Rend la liste ; `news` : ce qui vient de se passer ("" sinon) ; `world` : le monde dont
## il s'agit, "" sans.
signal left(news: String, world: String)
signal turned

const ROW_HEIGHT := 58.0
const TITLE_STROKE_WIDTH := 90.0
const TEXT_INSET := 10

var asking := false
var work: Callable
var list: ScrollContainer
var news: MenuNews # sous le titre ; un neuf à chaque vue
var _seen: Array[Dictionary] = []


func _init() -> void:
	add_theme_constant_override("separation", WorldCard.GAP)


func open() -> void:
	show_view(false)


func back() -> void:
	if asking:
		show_view(false)
	else:
		left.emit("", "")


func is_stale() -> bool:
	return _seen != WorldShelf.bin()


## La liste, ou (`p_asking`) la question avant de tout effacer.
func show_view(p_asking: bool, said := "") -> void:
	asking = p_asking
	list = null
	_seen = WorldShelf.bin()
	news = MenuNews.new()
	news.say(said)
	MenuPage.clear(self)
	if asking:
		add_child(MenuPage.title(WorldTexts.EMPTY_TITLE, TITLE_STROKE_WIDTH))
		add_child(MenuPage.text(WorldTexts.empty_text(_seen.map(func(e: Dictionary) -> String: return e["name"])), &"Label"))
		add_child(MenuPage.pair(MenuPage.button(WorldTexts.EMPTY_NO, back), MenuPage.button(WorldTexts.EMPTY_YES, _empty)))
	else:
		_build_list()
	add_child(news)
	move_child(news, 1)
	MenuPage.focus_first(self)
	turned.emit()


func _build_list() -> void:
	add_child(MenuPage.title(WorldTexts.TRASH_TITLE, TITLE_STROKE_WIDTH))
	if not news.visible:
		add_child(MenuPage.text(WorldTexts.TRASH_INTRO if not _seen.is_empty() else WorldTexts.EMPTIED, UiStyle.NOTE_LABEL))
	var rows: Array[Control] = []
	for e in _seen:
		var card := PanelContainer.new()
		card.theme_type_variation = UiStyle.ROW
		card.custom_minimum_size.y = ROW_HEIGHT
		var inside := MarginContainer.new() # les noms commencent là où ceux de la liste commencent
		inside.add_theme_constant_override("margin_left", TEXT_INSET)
		card.add_child(inside)
		var row := HBoxContainer.new()
		inside.add_child(row)
		row.add_child(WorldRow.two_lines(e["name"], UiStyle.label(WorldTexts.trash_note(e), UiStyle.NOTE_LABEL)))
		var b := MenuPage.button(WorldTexts.TAKE_BACK, take_back.bind(e["id"], e["name"]), UiStyle.SMALL_BUTTON)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		rows.append(card)
	if not rows.is_empty():
		list = MenuPage.scroll(rows, ROW_HEIGHT, WorldCard.LIST_GAP)
		add_child(list)
	add_child(MenuPage.footer(back, MenuPage.button(WorldTexts.EMPTY, show_view.bind(true), UiStyle.QUIET_BUTTON) if not rows.is_empty() else null))


## Aussi depuis la liste, juste après l'avoir jeté : la réponse va alors là-bas.
func take_back(id: String, named: String) -> void:
	var done: Dictionary = await work.call(WorldTexts.TAKING_BACK % WorldTexts.shown(named), WorldShelf.take_back.bind(id))
	if not done["ok"]:
		var why := WorldTexts.why(done["why"], named)
		if visible:
			show_view(false, why)
		else:
			left.emit(why, "")
	elif done["name"] == named:
		left.emit(WorldTexts.TAKEN_BACK % WorldTexts.shown(named), named)
	else:
		left.emit(WorldTexts.TAKEN_BACK_AS % [WorldTexts.shown(named), WorldTexts.shown(done["name"])], done["name"])


## Seulement ce que la question a nommé : ce qu'une autre fenêtre vient de jeter reste là.
func _empty() -> void:
	var ids := _seen.map(func(e: Dictionary) -> String: return e["id"])
	var done: Dictionary = await work.call(WorldTexts.EMPTYING, WorldShelf.empty_bin.bind(ids))
	if not done["ok"]:
		show_view(false, WorldTexts.empty_failed(done["left"], ids.size(), done["why"]))
	elif WorldShelf.bin().is_empty():
		left.emit(WorldTexts.EMPTIED, "")
	else:
		show_view(false, WorldTexts.EMPTIED_BUT)
