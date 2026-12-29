class_name HotbarStrip
extends Control
## Ce qu'on a sous la main, en bas de l'écran : un coup de pinceau crème, et dessus
## les seuls blocs et objets que l'on possède, celui qu'on tient plus grand et souligné
## d'ocre.
## Le numéro sous chacun est celui de sa touche. Un compte se montre pour le bloc
## tenu, et un moment pour celui qui vient de changer ; sac ouvert, les neuf places se
## montrent, avec tous les comptes : c'est là qu'on les remplit.
## Affichage seul : la barre elle-même est Hotbar, chez le serveur comme ici.

## On clique sur la place `slot` (sac ouvert).
signal slot_clicked(slot: int)

## Place d'un bloc, haut et bas de la barre comptés depuis le bas de l'écran (px).
const PLACE := Vector2(64.0, 74.0)
const GAP := 6.0
const TOP := 90.0
const BOTTOM := 16.0
const ICON := 46.0
const ICON_CHOSEN := 60.0
## Le bloc tenu écarte ses voisins (px de chaque côté).
const CHOSEN_ROOM := 9.0
## Les places ne sont pas rangées à la règle (px, de haut en bas).
const UNEVEN: Array[float] = [1.0, -2.0, 2.0, -1.0, 1.5, -2.0, 0.5, 2.0, -1.0]
## Le coup de pinceau : épaisseur, débord de chaque côté, pas du tracé, courbure.
const STROKE := 47.0
const STROKE_BEYOND := 34.0
const STROKE_STEP := 9.0
const STROKE_SAG := 5.0
const STROKE_FORCE := 0.92
## Poils du pinceau aux deux bouts : hauteur dans le trait (-0,5 à 0,5), longueur (px).
const BRISTLES: Array[Vector2] = [Vector2(-0.36, 10.0), Vector2(-0.14, 26.0), Vector2(0.10, 15.0), Vector2(0.31, 22.0)]
## Secondes pendant lesquelles un compte qui vient de changer se montre.
const COUNT_TIME := 2.5
const GHOST := 0.35

var slots := [] # AIR, id de bloc ou clé d'objet (Hotbar)
var chosen := 0
var inventory: Inventory
## Sac ouvert : les neuf places, et tous les comptes.
var full := false:
	set(v):
		if v != full:
			full = v
			refresh()
var places: Array[Dictionary] = [] # {panel, swatch, count, key}
var _counted := {} # entrée -> nombre au dernier relevé
var _count_until := {} # entrée -> jusqu'à quand son compte se montre (ms)
var _stroke_from := 0.0
var _stroke_to := 0.0


## Rectangle de la barre au plus large (px) sur un écran de `view_size` : ce que le bras
## et la caméra évitent.
static func rect_in(view_size: Vector2) -> Rect2:
	var w := WS.HOTBAR_SIZE * PLACE.x + (WS.HOTBAR_SIZE - 1) * GAP
	return Rect2(Vector2((view_size.x - w) * 0.5, view_size.y - TOP), Vector2(w, TOP - BOTTOM))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var r := rect_in(Vector2.ZERO) # depuis le milieu du bas de l'écran
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = r.position.x
	offset_right = r.end.x
	offset_top = r.position.y
	offset_bottom = r.end.y
	for i in WS.HOTBAR_SIZE:
		var panel := Control.new()
		panel.size = PLACE
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.gui_input.connect(func(e: InputEvent) -> void:
			if full and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				slot_clicked.emit(i)
				panel.accept_event())
		var swatch := BlockSwatch.create(Blocks.AIR, Vector2.ZERO)
		var key := UiStyle.label(str(i + 1), UiStyle.SLOT_KEY)
		var count := UiStyle.label("", UiStyle.SLOT_LABEL)
		for c: Control in [swatch, key, count]:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			panel.add_child(c)
		add_child(panel)
		places.append({"panel": panel, "swatch": swatch, "count": count, "key": key})
	resized.connect(refresh)


## La barre `p_slots`, sa case choisie et ce que contient le sac.
func show_slots(p_slots: Array, p_chosen: int, p_inventory: Inventory) -> void:
	slots = p_slots
	chosen = p_chosen
	inventory = p_inventory
	refresh()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for entry: Variant in _count_until:
		if now >= int(_count_until[entry]):
			_count_until.erase(entry)
			refresh()
			return


## Vrai si la place `i` se montre : on a de quoi, on la tient, ou le sac est ouvert.
func is_shown(i: int) -> bool:
	return full or i == chosen or has(slots[i])


func has(entry: Variant) -> bool:
	return not Hotbar.is_empty_entry(Hotbar.shown_in_hand(entry, inventory))


## Vrai si `entry` se compte : ni le vide, ni le totem, ni ce qu'on a en un seul exemplaire.
static func is_counted(entry: Variant) -> bool:
	return Items.max_of(entry) > 1 if entry is String else entry != Blocks.AIR and not Blocks.is_unlimited(entry)


## Le compte de la place `i`, montré ou non ; "" sans rien (ni zéro, ni signe).
func count_text(i: int) -> String:
	return str(inventory.count_of(slots[i])) if is_counted(slots[i]) and has(slots[i]) else ""


func refresh() -> void:
	if slots.size() != places.size() or inventory == null:
		return
	var now := Time.get_ticks_msec()
	for entry: Variant in slots:
		if not is_counted(entry):
			continue
		var n := inventory.count_of(entry)
		if _counted.has(entry) and _counted[entry] != n and n > 0:
			_count_until[entry] = now + int(COUNT_TIME * 1000.0)
		_counted[entry] = n
	var shown := range(slots.size()).filter(is_shown)
	var wide := shown.size() * PLACE.x + maxi(shown.size() - 1, 0) * GAP
	if not full:
		wide += 2.0 * CHOSEN_ROOM
	var x := (size.x - wide) * 0.5
	_stroke_from = x - STROKE_BEYOND
	_stroke_to = x + wide + STROKE_BEYOND
	for i in slots.size():
		var place := places[i]
		var panel: Control = place["panel"]
		panel.visible = shown.has(i)
		if not panel.visible:
			continue
		var held := i == chosen
		if held and not full:
			x += CHOSEN_ROOM
		panel.position = Vector2(x, _sag(x + PLACE.x * 0.5) + (0.0 if full else UNEVEN[i]))
		panel.mouse_filter = Control.MOUSE_FILTER_STOP if full else Control.MOUSE_FILTER_IGNORE
		panel.tooltip_text = "%d : %s" % [i + 1, Items.entry_name(slots[i]) if not Hotbar.is_empty_entry(slots[i]) else "rien"]
		x += PLACE.x + GAP + (CHOSEN_ROOM if held and not full else 0.0)
		_dress(place, i, held, now)
	queue_redraw()


func _dress(place: Dictionary, i: int, held: bool, now: int) -> void:
	var entry: Variant = slots[i]
	var swatch: BlockSwatch = place["swatch"]
	var side := ICON_CHOSEN if held else ICON
	swatch.set_entry(entry)
	swatch.size = Vector2(side, side)
	swatch.position = Vector2((PLACE.x - side) * 0.5, PLACE.y - 21.0 - side - (2.0 if held else 0.0))
	swatch.modulate.a = 1.0 if has(entry) else GHOST
	var key: Label = place["key"]
	key.size = Vector2(PLACE.x, 0.0)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.position = Vector2(0.0, PLACE.y - 20.0)
	var count: Label = place["count"]
	count.text = count_text(i)
	count.visible = not count.text.is_empty() and (held or full or now < int(_count_until.get(entry, 0)))
	count.reset_size()
	count.position = Vector2(PLACE.x - 1.0 - count.size.x + (5.0 if held else 0.0), PLACE.y - 21.0 - count.size.y + 5.0)


## Flèche de l'arc de la barre en `x` : les bouts retombent un peu.
func _sag(x: float) -> float:
	var u := (x - size.x * 0.5) / maxf((_stroke_to - _stroke_from) * 0.5, 1.0)
	return STROKE_SAG * u * u


func _draw() -> void:
	if _stroke_to <= _stroke_from:
		return
	var middle := PLACE.y - STROKE * 0.5 + 1.0
	for cast: Array in [[Vector2(0.0, 3.0), Color(UiStyle.SHADOW, 0.13), 3.0], [Vector2.ZERO, Color(UiStyle.PAPER, STROKE_FORCE), 0.0]]:
		draw_set_transform(cast[0])
		_paint(middle, STROKE + float(cast[2]), cast[1])
	draw_set_transform(Vector2.ZERO)
	for i in places.size():
		var panel: Control = places[i]["panel"]
		if not panel.visible:
			continue
		var at := panel.position + Vector2(PLACE.x * 0.5, PLACE.y - 24.0)
		if i == chosen:
			_underline(at)
		if Hotbar.is_empty_entry(slots[i]): # une place libre : un rond à la plume
			draw_arc(at - Vector2(0.0, 18.0), 9.0, 0.3, TAU - 0.35, 20, Color(UiStyle.INK_SOFT, 0.55), 1.6, true)


## Le coup de pinceau, large de `thick`, avec ses poils aux deux bouts.
func _paint(middle: float, thick: float, color: Color) -> void:
	var above := PackedVector2Array()
	var below := PackedVector2Array()
	var steps := maxi(4, int((_stroke_to - _stroke_from) / STROKE_STEP))
	for k in steps + 1:
		var u := float(k) / steps
		var x := lerpf(_stroke_from, _stroke_to, u)
		var end := minf(x - _stroke_from, _stroke_to - x)
		var half := thick * 0.5 * (0.62 + 0.38 * smoothstep(0.0, 26.0, end))
		half += sin(x * 0.045) * 1.3 + sin(x * 0.117 + 1.3) * 0.8
		var y := middle + _sag(x)
		above.append(Vector2(x, y - half - sin(x * 0.071 + 0.6) * 1.2))
		below.append(Vector2(x, y + half))
	below.reverse()
	draw_colored_polygon(above + below, color)
	for s: float in [-1.0, 1.0]:
		var from := Vector2(_stroke_from if s < 0.0 else _stroke_to, 0.0)
		from.y = middle + _sag(from.x)
		for b in BRISTLES:
			var root := from + Vector2(-s * 0.5, b.x * thick * 0.62)
			var h := thick * 0.085
			draw_colored_polygon(PackedVector2Array([root + Vector2(0.0, -h), root + Vector2(s * b.y * 0.6, -h * 0.55),
				root + Vector2(s * b.y, 0.0), root + Vector2(s * b.y * 0.5, h * 0.7), root + Vector2(0.0, h)]), color)


## Sous le bloc tenu : une touche d'ocre, plus épaisse au départ.
func _underline(at: Vector2) -> void:
	var w := PLACE.x * 0.52
	draw_colored_polygon(PackedVector2Array([at + Vector2(-w, 1.0), at + Vector2(-w * 0.7, -3.4), at + Vector2(0.0, -2.2),
		at + Vector2(w * 0.8, -1.4), at + Vector2(w * 1.05, 0.4), at + Vector2(w * 0.4, 2.0), at + Vector2(-w * 0.4, 3.4),
		at + Vector2(-w * 0.8, 3.2)]), UiStyle.OCHRE)
