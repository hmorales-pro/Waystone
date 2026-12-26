class_name Breath
extends RefCounted
## Le souffle du Passeur, la tête sous l'eau. Logique pure, la même chez le joueur (qui le
## montre, et remonte tout seul à bout) et chez le serveur (qui en juge en Voyage) : chacun
## compte de son côté, d'après la place de la tête ; rien ne passe par le réseau.
##
## On ne se noie pas : à bout de souffle, on remonte. Il n'est jamais sauvegardé.

var left := WS.BREATH_SECONDS
## Depuis quand il n'en a plus, la tête toujours sous l'eau (s).
var spent := 0.0
## La tête est dans l'eau.
var under := false


## Le temps passe ; `is_under_` : la tête est dans l'eau.
func step(delta: float, is_under_: bool) -> void:
	under = is_under_
	if not under:
		left = minf(left + delta * WS.BREATH_SECONDS / WS.BREATH_BACK_SECONDS, WS.BREATH_SECONDS)
		spent = 0.0
	elif left > delta:
		left -= delta
	else:
		spent += delta - left
		left = 0.0


func refill() -> void:
	left = WS.BREATH_SECONDS
	spent = 0.0
	under = false


func is_out() -> bool:
	return left <= 0.0


func is_full() -> bool:
	return left >= WS.BREATH_SECONDS


func is_low() -> bool:
	return left <= WS.BREATH_SECONDS * WS.BREATH_LOW


## Bulles qui restent : une bulle entamée compte encore.
func bubbles() -> int:
	return clampi(ceili(left / WS.BREATH_SECONDS * WS.BREATH_BUBBLES - 0.001), 0, WS.BREATH_BUBBLES)


## Crans de forces perdus (Voyage) quand il passe de `before` à `after` secondes à bout.
static func forces_lost(before: float, after: float) -> int:
	var count := func(t: float) -> int: return maxi(floori((t - WS.BREATH_GRACE) / WS.BREATH_HURT_SECONDS), 0)
	return maxi(count.call(after) - count.call(before), 0)


## Vrai si une tête en `eye` est dans l'eau. Un creux d'air sous l'eau se respire.
static func is_under(eye: Vector3, block_at: Callable) -> bool:
	return eye.y < WS.SEA_LEVEL and block_at.call(Vector3i(eye.floor())) == Blocks.WATER
