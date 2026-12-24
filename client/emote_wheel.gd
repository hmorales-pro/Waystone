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
## La part choisie s'avance vers le joueur, une part grisée (à la barre) reste
## en retrait (px sur le rayon) ; opacité du papier, épaisseurs des contours.
const REACH := 10.0
const OFF_REACH := -26.0
const PAPER_ALPHA := 0.92
const EDGE := 1.5
const EDGE_SELECTED := 4.0
const CURSOR_RADIUS := 5.0
## Aide écrite au-dessus de la roue (touches selon le clavier : KeyLabels), et
## son écart.
const HELP_GAP := 24.0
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
	theme = UiStyle.theme()
	visible = false
	for key: String in Emotes.keys():
		var l := UiStyle.label("", UiStyle.HEADING_LABEL, UiStyle.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
		add_child(l)
		_labels.append(l)
	_help = UiStyle.label("", UiStyle.SLIP_LABEL)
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
		l.theme_type_variation = UiStyle.NOTE_LABEL if is_off(key) else UiStyle.HEADING_LABEL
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
	_help.size = _help.get_minimum_size()
	# Au-dessus : en bas, il y a les jauges et la barre.
	_help.position = Vector2(center.x - _help.size.x * 0.5, center.y - RADIUS - HELP_GAP - _help.size.y).floor()


## Contour de la part `index` sur `count` autour de `center` (pixels) : arc
## extérieur puis arc intérieur. Ses bords sont parallèles aux rayons qui la
## séparent de ses voisines, à GAP / 2 de chacun (séparateurs de largeur
## constante, centrés).
static func part_polygon(index: int, count: int, center: Vector2, outer := RADIUS) -> PackedVector2Array:
	var step := TAU / maxf(count, 1)
	var points := PackedVector2Array()
	for r: float in [outer, PART_INNER]:
		var margin := asin(clampf(GAP * 0.5 / r, 0.0, 1.0))
		var from := step * (index - 0.5) + margin
		var to := step * (index + 0.5) - margin
		for k in ARC_POINTS + 1:
			var u := float(k) / ARC_POINTS
			var a := lerpf(from, to, u if r == outer else 1.0 - u)
			points.append(center + Vector2(sin(a), -cos(a)) * r)
	return points


func _draw() -> void:
	var center := size / 2.0
	var keys := Emotes.keys()
	for i in keys.size():
		var on := i == selected
		var off := is_off(keys[i])
		var points := part_polygon(i, keys.size(), center, RADIUS + (OFF_REACH if off else (REACH if on else 0.0)))
		draw_colored_polygon(points, UiStyle.FIELD if on else Color(UiStyle.PAPER_SHADE if off else UiStyle.PAPER, PAPER_ALPHA))
		var edge := points.duplicate()
		edge.append(points[0])
		draw_polyline(edge, UiStyle.OCHRE if on else Color(UiStyle.WOOD, 0.6), EDGE_SELECTED if on else EDGE, true)
	draw_circle(center, INNER, Color(UiStyle.PAPER, PAPER_ALPHA))
	draw_arc(center, INNER, 0.0, TAU, 40, Color(UiStyle.WOOD, 0.6), EDGE, true)
	draw_circle(center + _cursor, CURSOR_RADIUS, UiStyle.INK)
