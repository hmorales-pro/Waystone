class_name SteepWatch
extends RefCounted
## Le Passeur pousse contre une pente trop raide pour lui : il court et saute sur
## place, ou glisse de côté, sans que rien ne le dise. Se compte ici, sans le
## moteur physique (testé) ; Player le dit alors au joueur. Affichage seul.

var _last := Vector2.INF
var _gained := 0.0 # blocs gagnés vers où il pousse
var _time := 0.0
var _touched := 0.0
var _quiet := 0.0


## Une image de `delta` secondes, le joueur en `at` : `dir`, où il veut aller (nul :
## il ne pousse pas) ; `steep`, une pente naturelle trop raide l'arrête. Vrai quand
## il faut le dire : WS.STEEP_SECONDS sans gagner WS.STEEP_GAIN blocs, et plus rien
## pendant WS.STEEP_QUIET_SECONDS.
func update(at: Vector3, dir: Vector3, steep: bool, delta: float) -> bool:
	_quiet = maxf(0.0, _quiet - delta)
	var flat := Vector2(at.x, at.z)
	if _last != Vector2.INF:
		_gained = maxf(0.0, _gained + (flat - _last).dot(Vector2(dir.x, dir.z)))
	_last = flat
	if dir == Vector3.ZERO or _gained > WS.STEEP_GAIN:
		_gained = 0.0
		_time = 0.0
		_touched = 0.0
		return false
	_time += delta
	if steep:
		_touched += delta
	if _time < WS.STEEP_SECONDS or _touched < _time * WS.STEEP_TOUCH_PART or _quiet > 0.0:
		return false
	_quiet = WS.STEEP_QUIET_SECONDS
	return true
