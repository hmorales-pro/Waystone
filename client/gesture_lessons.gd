class_name GestureLessons
extends RefCounted
## Ce que le joueur sait déjà faire : prendre un bloc, en poser un. L'aide sous
## le viseur (AimHelp) montre un geste jusqu'à WS.LESSON_SUCCESSES appuis
## réussis, puis plus jamais, d'une partie à l'autre et d'un monde à l'autre.
##
## Comptes gardés dans le profil local ([options] aide_prendre, aide_poser),
## écrits seulement tant qu'ils servent : au plus WS.LESSON_SUCCESSES écritures
## par geste, jamais une par bloc. Un profil illisible n'est jamais écrasé
## (Session.set_option y renonce) : l'aide s'efface alors pour cette partie
## seulement. Affichage seul : aucune règle de jeu n'en dépend.

## Un compte a changé (réussite utile, « Revoir l'aide »).
signal changed

const TAKE := "prendre"
const PLACE := "poser"
## Se hisser hors de l'eau : appris à son tour, au bord de l'eau (`finished` n'en dit rien).
const HOIST := "se_hisser"
## Pas un geste, un mot : ce que montrent les bulles, écrit à côté d'elles les premières fois
## que l'on a la tête sous l'eau (BreathGauge).
const BREATH := "souffle"
## Se servir de l'objet que l'on tient : regarder au loin, manger (`finished` n'en dit rien).
const LOOK_FAR := "voir_loin"
const EAT := "manger"
const GESTURES: Array[String] = [TAKE, PLACE, HOIST, BREATH, LOOK_FAR, EAT]
## Options du profil où sont les comptes.
const OPTIONS := {TAKE: "aide_prendre", PLACE: "aide_poser", HOIST: "aide_se_hisser", BREATH: "aide_souffle", LOOK_FAR: "aide_voir_loin", EAT: "aide_manger"}

## L'autoload Session (profil local) ; null hors du jeu : rien n'est gardé.
var _session: Node
var _done := {TAKE: 0, PLACE: 0, HOIST: 0, BREATH: 0, LOOK_FAR: 0, EAT: 0}


func _init(session: Node = null) -> void:
	_session = session
	if _session == null:
		return
	for gesture in GESTURES:
		var stored: Variant = _session.get_option(OPTIONS[gesture], 0)
		_done[gesture] = clampi(stored, 0, needed(gesture)) if stored is int else 0


## Combien de fois pour savoir `gesture`.
static func needed(gesture: String) -> int:
	return WS.BREATH_NAMED if gesture == BREATH else WS.LESSON_SUCCESSES


## Vrai si le joueur sait faire `gesture` (TAKE ou PLACE) : on ne le lui montre
## plus.
func knows(gesture: String) -> bool:
	return _done[gesture] >= needed(gesture)


## Vrai si tous les gestes sont appris : plus d'aide du tout.
func finished() -> bool:
	return knows(TAKE) and knows(PLACE)


## Vrai si rien n'est encore compté (« Revoir l'aide » ne changerait rien).
func untouched() -> bool:
	return GESTURES.all(func(gesture: String) -> bool: return _done[gesture] == 0)


## Un appui réussi de plus. Un geste déjà appris ne compte plus, et n'écrit rien.
func succeeded(gesture: String) -> void:
	if not knows(gesture):
		_set_count(gesture, _done[gesture] + 1)
		changed.emit()


## « Revoir l'aide » : tout est à montrer de nouveau.
func reset() -> void:
	if untouched():
		return
	for gesture in GESTURES:
		if _done[gesture] != 0:
			_set_count(gesture, 0)
	changed.emit()


func _set_count(gesture: String, count: int) -> void:
	_done[gesture] = count
	if _session != null:
		_session.set_option(OPTIONS[gesture], count)
