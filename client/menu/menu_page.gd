class_name MenuPage
extends RefCounted
## Ce que les pages du menu faites par le code ont en commun : titre, texte, boutons,
## liste qui défile, bas de page. Tout vient du thème (UiStyle).

## Un refus redit mot pour mot s'efface et revient, pour qu'on voie que le clic a compté.
const BLINK_FROM := 0.25
const BLINK_TIME := 0.35
const TITLE_LINES := 3
const SCROLL_GAP := 6

## Le dernier geste venait d'une touche : le contour du bouton choisi reste alors visible
## d'une page à l'autre. À la souris, il attend une touche.
static var by_key := false


## Le clavier va sur `c`.
static func focus(c: Control) -> void:
	c.grab_focus(not by_key)


## Ce que `event` dit du dernier geste.
static func notice(event: InputEvent) -> void:
	if event.is_pressed():
		by_key = by_key and not event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton


static func clear(page: Control) -> void:
	for c in page.get_children():
		page.remove_child(c)
		c.queue_free() # pas free() : on peut venir d'un de ses boutons


## Le clavier sur le premier bouton ou champ qui se prend.
static func focus_first(page: Control) -> void:
	if not page.is_visible_in_tree():
		return
	for c: Control in page.find_children("*", "Control", true, false):
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and (c is LineEdit or c is Button and not (c as Button).disabled):
			focus(c)
			return


## `words` : une phrase courte, ou le nom d'un monde, qui passe à la ligne s'il est long.
static func title(words: String, stroke: float) -> VBoxContainer:
	var t := UiStroke.title(words, stroke)
	var l: Label = t.get_node("Text")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = TITLE_LINES
	l.add_theme_constant_override("line_spacing", 0) # négatif, Godot compte un pixel de moins et coupe la troisième ligne
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return t


static func text(words: String, kind: StringName) -> Label:
	var l := UiStyle.label(words, kind)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(words: String, on_pressed: Callable, kind: StringName = &"", enabled := true) -> Button:
	var b := Button.new()
	b.text = words
	b.theme_type_variation = kind
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE # les flèches le sautent
	b.pressed.connect(on_pressed)
	return b


static func pair(a: Button, b: Button) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiStyle.GAP)
	for one: Button in [a, b]:
		one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(one)
	beside(a, b)
	return row


## Droite et gauche vont de `a` à `b` et de `b` à `a`, enfants de la même ligne : Godot
## préférerait un bouton plus proche de la ligne d'en dessous.
static func beside(a: Control, b: Control) -> void:
	a.focus_neighbor_right = a.get_path_to(b)
	b.focus_neighbor_left = b.get_path_to(a)


## Bas, depuis `from`, mène à `to` : entre deux boutons côte à côte dessous, Godot en
## prendrait un au hasard de leur place.
static func down(from: Control, to: Control) -> void:
	from.focus_neighbor_bottom = from.get_path_to(to)


## Des lignes de `height` ; la feuille leur donne la hauteur que la fenêtre laisse (fit).
static func scroll(rows: Array[Control], height: float, gap: int) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	s.add_theme_constant_override("scrollbar_h_separation", SCROLL_GAP)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", gap)
	s.add_child(list)
	for r in rows:
		list.add_child(r)
	s.set_meta(&"row", Vector2(height, gap))
	s.custom_minimum_size.y = height
	return s


## Hauteur de la liste `s` : toutes ses lignes si elles tiennent dans `room`, sinon le
## plus de lignes entières possible, `least` au moins.
static func fit(s: ScrollContainer, room: float, least: int) -> void:
	var row: Vector2 = s.get_meta(&"row")
	var count := s.get_child(0).get_child_count()
	var shown := mini(count, maxi(floori((room + row.y) / (row.x + row.y)), least))
	s.custom_minimum_size.y = shown * row.x + maxi(shown - 1, 0) * row.y


## « Retour » à gauche ; ce qui sert le plus rarement à droite, loin de lui.
static func footer(on_back: Callable, other: Button = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	var back := button(WorldTexts.BACK, on_back, UiStyle.QUIET_BUTTON)
	row.add_child(back)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	if other != null:
		row.add_child(other)
		beside(back, other)
	return row


## Ce qu'on peut faire de ce qui vient d'être dit : `offers`, [texte, geste] chacun, le
## premier d'abord, les autres discrets.
static func offer(row: HBoxContainer, offers: Array) -> void:
	clear(row)
	row.visible = not offers.is_empty()
	row.add_theme_constant_override("separation", UiStyle.GAP)
	for o: Array in offers:
		var b := button(o[0], o[1], UiStyle.ROW_BUTTON if row.get_child_count() == 0 else UiStyle.QUIET_BUTTON)
		row.add_child(b)
		if b.get_index() > 0:
			beside(row.get_child(b.get_index() - 1), b)


static func blink(l: CanvasItem) -> void:
	l.modulate.a = BLINK_FROM
	l.create_tween().tween_property(l, "modulate:a", 1.0, BLINK_TIME)
