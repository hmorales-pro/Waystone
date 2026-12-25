class_name AimHelp
extends PanelContainer
## Aide au-dessus de la barre, pour ne pas cacher ce qu'on vise (en haut de
## l'écran en troisième personne, où le Passeur est sous le centre) : les gestes à apprendre, chacun avec le dessin
## de sa touche (InputGlyph), ou une courte réponse à un clic qui n'a rien fait.
## Une seule chose à la fois : une réponse prend la place des gestes, une
## nouvelle celle de l'ancienne. Quoi montrer est décidé par le HUD
## (Hud.aim_gestures). L'aide devant ce qu'on vise (Hud.hint : totem, pierre, bête,
## radeau) a la même forme et la même place, jamais en même temps. Affichage seul.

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
	theme = UiStyle.theme()
	theme_type_variation = UiStyle.SLIP
	_box = HBoxContainer.new()
	_box.add_theme_constant_override("separation", GESTURE_GAP)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	visible = false
	modulate.a = 0.0


## Place selon la vue : celle de l'aide contextuelle, jamais les deux à la fois (Hud).
func place(first_person: bool) -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0 if first_person else WS.HINT_THIRD_PERSON_TOP
	anchor_bottom = anchor_top
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -WS.HINT_BOTTOM_OFFSET if first_person else 0.0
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


## À chaque image. `gestures` : [{"keys": rangée d'InputGlyph.row (vide : des mots
## seuls), "text"}], vide : aucun. `shown` faux (panneau, chargement) : tout disparaît, réponse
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


## `gestures` écrits en une phrase : « Loutre — E : approcher la main ».
static func written(gestures: Array[Dictionary]) -> String:
	var parts := PackedStringArray()
	for g in gestures:
		var keys := PackedStringArray()
		for action: String in g["keys"]:
			keys.append(KeyLabels.of(action))
		parts.append(g["text"] if keys.is_empty() else "%s : %s" % [" / ".join(keys), g["text"]])
	return " — ".join(parts)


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
			_box.add_child(UiStyle.label(part))
			continue
		var gesture := InputGlyph.row(part["keys"], GLYPH_HEIGHT)
		gesture.add_theme_constant_override("separation", TEXT_GAP)
		gesture.add_child(UiStyle.label(part["text"]))
		_box.add_child(gesture)
	reset_size()

