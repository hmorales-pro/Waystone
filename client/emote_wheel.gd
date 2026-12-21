class_name EmoteWheel
extends Control
## Roue des émotes (jalon 8) : G maintenu l'ouvre au centre de l'écran, cinq
## parts (WS.EMOTES, dans leur ordre, en partant du haut dans le sens des
## aiguilles d'une montre), chacune avec son nom écrit et son numéro.
##
## - Les mouvements de la souris déplacent un curseur virtuel qui choisit une
##   part (la vue ne tourne pas pendant ce temps : la roue garde la souris).
## - Relâcher G joue l'émote choisie ; relâcher au centre annule.
## - Tant qu'elle est ouverte, les touches 1 à 5 jouent l'émote de ce numéro
##   (elles ne changent pas la barre de blocs), un clic joue la part choisie,
##   Échap ferme sans rien jouer.
##
## Client seul : le choix est remis au joueur (signal chosen), qui joue
## l'émote et la demande au serveur (Player.emote). Les émotes refusées à la
## barre (en boucle) sont grisées.

## Une émote est choisie (clé texte de WS.EMOTES).
signal chosen(key: String)

## Rayon extérieur de la roue, rayon du centre (relâcher là : annuler) et
## distance des noms au centre (part du rayon), en pixels.
const RADIUS := 175.0
const INNER := 48.0
const LABEL_AT := 0.63
## Largeur des noms (px), points par arc, largeur du séparateur entre deux
## parts (px : une bande de largeur constante, centrée sur le rayon qui les
## sépare), rayon intérieur des parts (au-delà du centre).
const LABEL_WIDTH := 130.0
const ARC_POINTS := 20
const GAP := 6.0
const PART_INNER := INNER + 6.0
## Couleurs : part, part choisie, part grisée (à la barre), centre, curseur.
const COLOR_PART := Color(0.07, 0.09, 0.11, 0.78)
const COLOR_SELECTED := Color(0.93, 0.74, 0.38, 0.92)
const COLOR_OFF := Color(0.07, 0.09, 0.11, 0.45)
const COLOR_CENTER := Color(0.07, 0.09, 0.11, 0.6)
const COLOR_EDGE := Color(1, 1, 1, 0.22)
const COLOR_CURSOR := Color(1, 1, 1, 0.85)
const TEXT_ON := Color(1, 1, 1)
const TEXT_SELECTED := Color(0.08, 0.06, 0.03)
const TEXT_OFF := Color(1, 1, 1, 0.45)
const CURSOR_RADIUS := 5.0
const FONT_SIZE := 17
const HELP_FONT_SIZE := 15
## Aide écrite sous la roue (touches selon le clavier : KeyLabels).
const HELP_TEXT := "Relâcher {emote_menu} sur une émote · au centre : annuler · touches 1 à 5"

var player: Player
## Part choisie (indice dans Emotes.keys()), -1 : le centre (rien).
var selected := -1
var _cursor := Vector2.ZERO
var _labels: Array[Label] = []
var _help: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for key: String in Emotes.keys():
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
		l.add_theme_font_size_override("font_size", FONT_SIZE)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_labels.append(l)
	_help = Label.new()
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.add_theme_font_size_override("font_size", HELP_FONT_SIZE)
	_help.add_theme_color_override("font_outline_color", Color.BLACK)
	_help.add_theme_constant_override("outline_size", 6)
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_help)
	resized.connect(_layout)


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_cursor = Vector2.ZERO
	selected = -1
	_refresh()


func close() -> void:
	visible = false
	selected = -1


## Part sous le curseur virtuel `cursor` (décalage depuis le centre, px) pour
## `count` parts : -1 au centre (moins de `inner`), sinon 0 en haut, puis
## dans le sens des aiguilles d'une montre.
static func part_at(cursor: Vector2, count: int, inner: float) -> int:
	if count <= 0 or not cursor.is_finite() or cursor.length() < inner:
		return -1
	var a := fposmod(atan2(cursor.x, -cursor.y), TAU)
	return posmod(roundi(a / (TAU / count)), count)


## Clé de l'émote de la part `index`, "" hors des parts.
static func key_at(index: int) -> String:
	var keys := Emotes.keys()
	return keys[index] if index >= 0 and index < keys.size() else ""


## Vrai si l'émote `key` est grisée : en boucle, à la barre.
func is_off(key: String) -> bool:
	return player != null and player.driving_raft != null and not Emotes.allowed_at_helm(key)


## Joue la part `index` (touches 1 à 5, clic, G relâché) et ferme la roue.
func choose(index: int) -> void:
	var key := key_at(index)
	close()
	if not key.is_empty():
		chosen.emit(key)


## Déplace le curseur virtuel (souris), pour les tests aussi.
func move_cursor(relative: Vector2) -> void:
	_cursor = (_cursor + relative).limit_length(RADIUS)
	var part := part_at(_cursor, _labels.size(), INNER)
	if part != selected:
		selected = part
		_refresh()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if player != null and player.is_photo_mode():
		close()
		return
	if event is InputEventMouseMotion:
		move_cursor((event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()
	elif event.is_action_released("emote_menu"):
		choose(selected)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if b.pressed and b.button_index == MOUSE_BUTTON_LEFT and selected >= 0:
			choose(selected)
		get_viewport().set_input_as_handled() # ni casser, ni poser, ni molette
	elif event is InputEventKey and event.is_pressed():
		for i in WS.HOTBAR_SIZE:
			if event.is_action_pressed("slot_%d" % (i + 1)):
				if i < _labels.size():
					choose(i)
				get_viewport().set_input_as_handled() # la barre ne change pas
				return


func _refresh() -> void:
	var keys := Emotes.keys()
	for i in _labels.size():
		var l := _labels[i]
		var key: String = keys[i]
		l.text = "%d\n%s" % [i + 1, Emotes.name_of(key)]
		var color := TEXT_SELECTED if i == selected else TEXT_ON
		if is_off(key):
			color = TEXT_OFF
		l.add_theme_color_override("font_color", color)
	_help.text = KeyLabels.fill(HELP_TEXT)
	_layout()
	queue_redraw()


func _layout() -> void:
	var center := size / 2.0
	var step := TAU / maxf(_labels.size(), 1)
	for i in _labels.size():
		var l := _labels[i]
		l.size = Vector2(LABEL_WIDTH, l.get_minimum_size().y)
		var dir := Vector2(sin(step * i), -cos(step * i))
		l.position = center + dir * RADIUS * LABEL_AT - l.size / 2.0
	_help.size = Vector2(size.x, _help.get_minimum_size().y)
	_help.position = Vector2(0.0, center.y + RADIUS + 14.0)


## Contour de la part `index` sur `count` autour de `center` (pixels) : arc
## extérieur puis arc intérieur. Ses bords sont parallèles aux rayons qui la
## séparent de ses voisines, à GAP / 2 de chacun (séparateurs de largeur
## constante, centrés).
static func part_polygon(index: int, count: int, center: Vector2) -> PackedVector2Array:
	var step := TAU / maxf(count, 1)
	var points := PackedVector2Array()
	for r: float in [RADIUS, PART_INNER]:
		var margin := asin(clampf(GAP * 0.5 / r, 0.0, 1.0))
		var from := step * (index - 0.5) + margin
		var to := step * (index + 0.5) - margin
		for k in ARC_POINTS + 1:
			var u := float(k) / ARC_POINTS
			var a := lerpf(from, to, u if r == RADIUS else 1.0 - u)
			points.append(center + Vector2(sin(a), -cos(a)) * r)
	return points


func _draw() -> void:
	var center := size / 2.0
	var keys := Emotes.keys()
	for i in keys.size():
		var points := part_polygon(i, keys.size(), center)
		var color := COLOR_SELECTED if i == selected else COLOR_PART
		if is_off(keys[i]) and i != selected:
			color = COLOR_OFF
		draw_colored_polygon(points, color)
		var edge := points.duplicate()
		edge.append(points[0])
		draw_polyline(edge, COLOR_EDGE, 1.5, true)
	draw_circle(center, INNER, COLOR_CENTER)
	draw_arc(center, INNER, 0.0, TAU, 40, COLOR_EDGE, 1.5, true)
	draw_circle(center + _cursor, CURSOR_RADIUS, COLOR_CURSOR)
