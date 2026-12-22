class_name Body
extends RefCounted
## Le corps du Passeur en Voyage (jalon 10) : forces, appétit, et suivi des
## chutes. Logique pure : ni nœud, ni fichier, ni réseau. Tenu par le serveur
## seul (ServerPlayer.body, GameServer), à partir des positions envoyées par
## report_position ; le client ne fait qu'afficher ce qu'il reçoit
## (receive_body).
##
## Une chute fait mal mais ne tue jamais : à 0, on s'évanouit et on se
## réveille chez soi, le sac au complet (GameServer._faint). Le corps n'est
## jamais sauvegardé à 0 : relu à 0 ou mal formé, il vaut
## WS.BODY_FAINT_HEALTH.

## Champs du dictionnaire sauvegardé (players/<clé>.json, « body ») lus par
## cette version ; les autres sont gardés tels quels.
const KNOWN_KEYS: Array[String] = ["health", "appetite"]

## Raisons d'un envoi de receive_body (« cause »).
const CAUSE_NONE := ""
const CAUSE_FALL := "fall"
const CAUSE_REGEN := "regen"
const CAUSE_EAT := "eat"
const CAUSE_FAINT := "faint"
const CAUSE_JOIN := "join"


## Appui sous le Passeur à un échantillon (GameServer._support_at) : la face
## sur laquelle il se pose (hauteur) et son amorti (0 : rien, 1 : aucun
## dégât). En l'air : pas d'appui (null).
class Support:
	var floor_y := 0.0
	var cushion := 0.0

	func _init(p_floor_y: float, p_cushion: float) -> void:
		floor_y = p_floor_y
		cushion = clampf(p_cushion, 0.0, 1.0)


## Forces : crans entiers, de 0 à WS.BODY_HEALTH_MAX.
var health: int = WS.BODY_HEALTH_MAX
## Appétit : de 0 à WS.BODY_APPETITE_MAX (ses effets arrivent à l'étape 7).
var appetite: float = WS.BODY_APPETITE_MAX
## Champs inconnus du dictionnaire lu (version plus récente), réécrits tels quels.
var _extra := {}

## Suivi de la chute : faux tant qu'aucun échantillon n'a été retenu depuis
## la dernière remise à zéro.
var _tracking := false
## Plus haut et plus bas vus depuis le dernier appui, et où était le plus bas.
var _top := 0.0
var _low := 0.0
var _low_pos := Vector3.ZERO
## Échantillon précédent (hauteur, heure en secondes).
var _prev_y := 0.0
var _prev_t := 0.0
## Attente après un repositionnement par le serveur (start_wait).
var _waiting := false
var _wait_anchor := Vector3.ZERO
var _wait_until := 0.0
## Hauteur du point fixé par le serveur, quand l'attente a pris fin près de
## lui : le premier échantillon part de là (le Passeur a pu tomber un peu
## avant son premier rapport). NAN sinon.
var _start_top := NAN
## Temps accumulé vers le prochain cran regagné (s).
var _regen_time := 0.0


## Corps relu d'une sauvegarde (« body » de players/<clé>.json). Forces à 0,
## hors bornes ou mal formées : WS.BODY_FAINT_HEALTH (jamais relu à 0) ;
## appétit mal formé : plein. Les champs inconnus sont gardés.
static func from_save(v: Variant) -> Body:
	var b := Body.new()
	if not v is Dictionary:
		b.health = WS.BODY_FAINT_HEALTH
		return b
	var d: Dictionary = v
	b._extra = SaveData.unknown_fields(d, KNOWN_KEYS)
	b.health = _health_of(d.get("health"))
	var a: Variant = d.get("appetite")
	if (a is int or a is float) and is_finite(float(a)):
		b.appetite = clampf(float(a), 0.0, WS.BODY_APPETITE_MAX)
	return b


## Forces relues : un nombre entier de 1 à WS.BODY_HEALTH_MAX (au-delà :
## plafonné) ; 0, négatif, non entier ou autre chose : WS.BODY_FAINT_HEALTH.
static func _health_of(v: Variant) -> int:
	if not (v is int or v is float) or not is_finite(float(v)) or float(v) != floorf(float(v)):
		return WS.BODY_FAINT_HEALTH
	var h := int(v)
	if h <= 0:
		return WS.BODY_FAINT_HEALTH
	return mini(h, WS.BODY_HEALTH_MAX)


## Dictionnaire sauvegardé : les champs inconnus lus, puis forces (jamais 0)
## et appétit.
func to_save() -> Dictionary:
	var d := _extra.duplicate(true)
	d["health"] = health if health > 0 else WS.BODY_FAINT_HEALTH
	d["appetite"] = appetite
	return d


## Envoyé au joueur (receive_body) : {"health", "appetite", "cause"}.
func to_network(cause: String) -> Dictionary:
	return {"health": health, "appetite": appetite, "cause": cause}


## Crans perdus pour une chute de `fall` blocs sur un appui d'amorti
## `cushion` (0 à 1) : rien jusqu'à WS.BODY_FALL_SAFE blocs, puis un cran par
## WS.BODY_FALL_BLOCKS_PER_POINT blocs de plus, multiplié par (1 − amorti),
## arrondi vers le bas.
static func damage_for(fall: float, cushion: float) -> int:
	if not is_finite(fall):
		return 0
	var over := maxf(0.0, fall + WS.BODY_FALL_TOLERANCE - WS.BODY_FALL_SAFE)
	return floori(over / WS.BODY_FALL_BLOCKS_PER_POINT * (1.0 - clampf(cushion, 0.0, 1.0)))


## Oublie la chute en cours : le prochain échantillon repart de zéro.
func reset_fall() -> void:
	_tracking = false
	_start_top = NAN


## Le serveur vient de fixer la position (entrée, retour à la base,
## évanouissement, dégagement) à `anchor`, à l'heure `now` (s) : la chute est
## oubliée, et les rapports encore en route depuis l'ancienne place sont
## ignorés jusqu'au premier à WS.BODY_TELEPORT_ACK_DISTANCE ou moins de
## `anchor`, pendant WS.BODY_TELEPORT_GRACE secondes au plus. Une chute
## suivie à partir de là part au plus bas du point fixé (placé en l'air, on
## tombe de là, même si le premier rapport arrive un peu plus bas).
func start_wait(anchor: Vector3, now: float) -> void:
	reset_fall()
	_waiting = true
	_wait_anchor = anchor
	_wait_until = now + WS.BODY_TELEPORT_GRACE


## Vrai pendant l'attente qui suit un repositionnement.
func is_waiting() -> bool:
	return _waiting


## Vrai si l'échantillon `pos` reçu à l'heure `now` doit être relevé : hors
## de l'attente, ou s'il y met fin (assez près du point fixé, ou attente
## finie).
func accepts(pos: Vector3, now: float) -> bool:
	if not _waiting:
		return true
	if pos.distance_to(_wait_anchor) <= WS.BODY_TELEPORT_ACK_DISTANCE:
		_waiting = false
		_start_top = _wait_anchor.y
		return true
	if now >= _wait_until:
		_waiting = false
		return true
	return false


## Vitesse verticale (blocs/s) depuis l'échantillon précédent jusqu'à `y` à
## l'heure `now`. Inconnue (sans échantillon précédent, ou sans temps écoulé :
## deux rapports traités dans la même milliseconde, après un à-coup d'image ou
## dans un même relevé du réseau) : -INF, comptée comme une chute rapide (pas
## d'appui proche, GameServer._support_at).
func vertical_speed(y: float, now: float) -> float:
	if not _tracking or now <= _prev_t:
		return -INF
	return (y - _prev_y) / (now - _prev_t)


## Hauteur de la chute suivie (du plus haut vu jusqu'au dernier échantillon),
## 0 sans chute en cours (F3).
func tracked_fall() -> float:
	return maxf(_top - _prev_y, 0.0) if _tracking else 0.0


## Un échantillon retenu : position `pos` à l'heure `now` (s), appui
## `support` (null : en l'air). `cushion_below(pos) -> float` rend l'amorti
## sous une position (celle du plus bas d'une chute vue à la remontée).
## Renvoie les crans perdus (déjà retirés des forces, jamais sous 0).
##
## 1. appui : chute = plus haut − face d'appui, puis on repart de là ;
## 2. en l'air et plus haut que l'échantillon précédent : sans vol libre, on
##    ne monte qu'en prenant appui ; au-delà de WS.BODY_RESET_RISE, c'est un
##    repositionnement (aucun dégât) ; sinon la chute est mesurée au plus bas
##    vu (amorti lu dessous), puis on repart de là ;
## 3. en l'air et en descente : on retient le plus haut et le plus bas.
func on_sample(pos: Vector3, now: float, support: Support, cushion_below := Callable()) -> int:
	var y := pos.y
	if not _tracking:
		_tracking = true
		_top = maxf(y, _start_top) if is_finite(_start_top) else y
		_start_top = NAN
		_low = y
		_low_pos = pos
		_prev_y = y
		_prev_t = now
		return 0
	var lost := 0
	if support != null:
		lost = _hurt(damage_for(_top - support.floor_y, support.cushion))
		_restart(pos)
	elif y > _prev_y + WS.BODY_RISE_EPSILON:
		if y - _prev_y <= WS.BODY_RESET_RISE:
			var c: float = cushion_below.call(_low_pos) if cushion_below.is_valid() else 0.0
			lost = _hurt(damage_for(_top - _low, c))
		_restart(pos)
	else:
		_top = maxf(_top, y)
		if y < _low:
			_low = y
			_low_pos = pos
	_prev_y = y
	_prev_t = now
	return lost


func _restart(pos: Vector3) -> void:
	_top = pos.y
	_low = pos.y
	_low_pos = pos


## Retire `n` crans (jamais sous 0) ; renvoie ceux vraiment retirés.
func _hurt(n: int) -> int:
	var lost := clampi(n, 0, health)
	health -= lost
	return lost


## Vrai si les forces sont à 0 : évanoui (GameServer._faint).
func is_fainted() -> bool:
	return health <= 0


## Réveil d'un évanouissement : forces à WS.BODY_FAINT_HEALTH, chute oubliée,
## appétit inchangé.
func wake() -> void:
	health = WS.BODY_FAINT_HEALTH
	_regen_time = 0.0
	reset_fall()


## Le temps passe (`delta` secondes, joueur connecté) : +1 cran de forces
## toutes les WS.BODY_REGEN_SECONDS si l'appétit n'est pas vide, jamais
## au-dessus de WS.BODY_HEALTH_MAX. Vrai si un cran a été regagné.
func regen(delta: float) -> bool:
	if health >= WS.BODY_HEALTH_MAX or appetite <= 0.0 or health <= 0:
		_regen_time = 0.0
		return false
	_regen_time += maxf(delta, 0.0)
	if _regen_time < WS.BODY_REGEN_SECONDS:
		return false
	_regen_time -= WS.BODY_REGEN_SECONDS
	health += 1
	if health >= WS.BODY_HEALTH_MAX:
		_regen_time = 0.0
	return true
