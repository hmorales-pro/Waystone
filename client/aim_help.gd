class_name AimHelp
extends PanelContainer
## Aide juste sous le viseur (en haut de l'écran en troisième personne, où le
## Passeur est sous le centre) : les gestes à apprendre, chacun avec le dessin
## de sa touche (InputGlyph), ou une courte réponse à un clic qui n'a rien fait.
## Une seule chose à la fois : une réponse prend la place des gestes, une
## nouvelle celle de l'ancienne. Quoi montrer est décidé par le HUD
## (Hud.aim_gestures) ; affichage seul.

const BACK_COLOR := Color(0.05, 0.06, 0.07, 0.62)
const RADIUS := 8
const PADDING := Vector2(12, 5)
const FONT_SIZE := 16
const GLYPH_HEIGHT := 28.0
const GESTURE_GAP := 18
const TEXT_GAP := 7

var _box: HBoxContainer
## Gestes demandés par le HUD (update), et contenu construit.
var _gestures: Array[Dictionary] = []
var _built: Array = []
var _message := ""
var _message_left := 0.0
var _message_done := Callable()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = BACK_COLOR
	style.set_corner_radius_all(RADIUS)
	style.content_margin_left = PADDING.x
	style.content_margin_right = PADDING.x
	style.content_margin_top = PADDING.y
	style.content_margin_bottom = PADDING.y
	add_theme_stylebox_override("panel", style)
	_box = HBoxContainer.new()
	_box.add_theme_constant_override("separation", GESTURE_GAP)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	visible = false
	modulate.a = 0.0


## Place selon la vue ; `below_hint` : l'aide contextuelle est affichée, en
## troisième personne on se met dessous.
func place(first_person: bool, below_hint: bool) -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5 if first_person else WS.HINT_THIRD_PERSON_TOP
	anchor_bottom = anchor_top
	offset_left = 0.0
	offset_right = 0.0
	offset_top = WS.AIM_HELP_BELOW_CROSSHAIR if first_person else (WS.AIM_HELP_BELOW_HINT if below_hint else 0.0)
	offset_bottom = offset_top
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_END


## Réponse à un clic sans effet, WS.AIM_MESSAGE_SECONDS s ; moins si `done`
## (sans argument) devient vrai : elle ne vaut plus, et cacherait les gestes.
func say(text: String, done: Callable = Callable()) -> void:
	print("[HUD] ", text)
	_message = text
	_message_left = WS.AIM_MESSAGE_SECONDS
	_message_done = done


## La réponse ne vaut plus (un bloc pris ou posé, une autre case choisie).
func clear_message() -> void:
	_message = ""


## À chaque image. `gestures` : [{"keys": rangée d'InputGlyph.row, "text"}],
## vide : aucun. `shown` faux (panneau, chargement) : tout disparaît, réponse
## comprise.
func update(delta: float, gestures: Array[Dictionary], shown: bool) -> void:
	_gestures = gestures
	_message_left -= delta
	if not shown or _message_left <= 0.0 or _message_done.is_valid() and _message_done.call():
		clear_message()
	var content: Array = [_message] if not _message.is_empty() else gestures
	if not shown:
		modulate.a = 0.0
	elif content.is_empty():
		modulate.a = move_toward(modulate.a, 0.0, delta / WS.AIM_HELP_FADE)
	else:
		if content != _built:
			_build(content)
		modulate.a = move_toward(modulate.a, 1.0, delta / WS.AIM_HELP_FADE)
	visible = modulate.a > 0.0


## Textes demandés pour cette image : ceux des gestes, ou la réponse ([] : rien).
func texts() -> PackedStringArray:
	if not _message.is_empty():
		return PackedStringArray([_message])
	var out := PackedStringArray()
	for g in _gestures:
		out.append(g["text"])
	return out


## Réponse affichée, "" sinon.
func message() -> String:
	return _message


func _build(content: Array) -> void:
	_built = content.duplicate(true)
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	for part: Variant in content:
		if part is String:
			_box.add_child(_text(part))
			continue
		var gesture := InputGlyph.row(part["keys"], GLYPH_HEIGHT, FONT_SIZE)
		gesture.add_theme_constant_override("separation", TEXT_GAP)
		gesture.add_child(_text(part["text"]))
		_box.add_child(gesture)
	reset_size()


static func _text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
