class_name KeyLabels
extends RefCounted
## Libellés des touches à l'écran (jalon 8), selon la disposition du clavier :
## une action liée à la touche physique W s'affiche « Z » sur un clavier
## AZERTY, « W » sur un QWERTY. Jamais de touche écrite en dur dans un texte :
## « {interact} » est remplacé par le libellé de l'action (fill).

## Libellés des boutons de la souris.
const MOUSE_LABELS := {
	MOUSE_BUTTON_LEFT: "clic gauche",
	MOUSE_BUTTON_RIGHT: "clic droit",
	MOUSE_BUTTON_MIDDLE: "clic du milieu",
	MOUSE_BUTTON_WHEEL_UP: "molette vers le haut",
	MOUSE_BUTTON_WHEEL_DOWN: "molette vers le bas",
}
## Noms français de quelques touches (sinon, celui de Godot).
const KEY_NAMES := {
	"Space": "Espace",
	"Shift": "Maj",
	"Escape": "Échap",
	"Enter": "Entrée",
	"Backspace": "Retour arrière",
	"Up": "Haut",
	"Down": "Bas",
	"Left": "Gauche",
	"Right": "Droite",
}
## Action inconnue ou sans touche.
const NONE := "?"

static var _placeholder: RegEx
## Gardés en mémoire (le texte d'aide du HUD est refait à chaque image) :
## libellé par action, et texte rempli par texte source. Vidés par forget()
## quand la fenêtre reprend le focus (la disposition du clavier a pu changer).
static var _labels := {}
static var _filled := {}


## Oublie les libellés gardés (disposition du clavier changée).
static func forget() -> void:
	_labels.clear()
	_filled.clear()


## Libellé de la (première) touche de l'action `action`, selon le clavier.
static func of(action: StringName) -> String:
	var known: Variant = _labels.get(action)
	if known != null:
		return known
	var label := _label_of(action)
	_labels[action] = label
	return label


static func _label_of(action: StringName) -> String:
	if not InputMap.has_action(action):
		return NONE
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return key_name(e as InputEventKey)
		if e is InputEventMouseButton:
			return MOUSE_LABELS.get((e as InputEventMouseButton).button_index, NONE)
	return NONE


## Nom d'une touche : celui de la touche physique dans la disposition du
## clavier (sans affichage, ou si le système ne le dit pas : celui de la
## touche physique en QWERTY). Une action liée à une touche logique (M de la
## carte, J du carnet : la lettre, où qu'elle soit) : cette lettre.
static func key_name(e: InputEventKey) -> String:
	var physical := e.physical_keycode
	var label := physical if physical != KEY_NONE else e.keycode
	# Le serveur d'affichage « headless » (tests) ne connaît pas le clavier.
	if physical != KEY_NONE and not is_digit_key(physical) and DisplayServer.get_name() != "headless":
		var from_layout := DisplayServer.keyboard_get_label_from_physical(physical)
		if from_layout != KEY_NONE:
			label = from_layout
	var text := OS.get_keycode_string(label)
	return KEY_NAMES.get(text, text) if not text.is_empty() else NONE


## Vrai pour les touches 1 à 9 et 0 de la rangée du haut : leur libellé est le
## chiffre, sur tous les claviers (celui que donne la disposition serait, en
## AZERTY, le signe écrit sans Maj : « & » pour la touche 1).
static func is_digit_key(physical: Key) -> bool:
	return physical >= KEY_0 and physical <= KEY_9


## `text` dont chaque « {action} » (action de l'InputMap) est remplacé par
## le libellé de sa touche ; les autres accolades restent telles quelles.
static func fill(text: String) -> String:
	var known: Variant = _filled.get(text)
	if known != null:
		return known
	if _placeholder == null:
		_placeholder = RegEx.create_from_string("\\{([a-z0-9_]+)\\}")
	var out := text
	for m in _placeholder.search_all(text):
		var action := m.get_string(1)
		if InputMap.has_action(action):
			out = out.replace(m.get_string(), of(action))
	if _filled.size() >= WS.KEY_LABELS_MAX_TEXTS:
		_filled.clear()
	_filled[text] = out
	return out


## Noms d'actions cités entre accolades dans `text` (tests du contenu).
static func placeholders(text: String) -> PackedStringArray:
	if _placeholder == null:
		_placeholder = RegEx.create_from_string("\\{([a-z0-9_]+)\\}")
	var out := PackedStringArray()
	for m in _placeholder.search_all(text):
		out.append(m.get_string(1))
	return out


## Première lettre en majuscule (« Clic droit : … » en début de phrase).
static func capitalized(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1) if not text.is_empty() else text
