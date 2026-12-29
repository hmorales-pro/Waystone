class_name DragonFlight
extends RefCounted
## Un vol du dragon éveillé, de là où il est couché à là où il se couchera
## (docs/plan_creatures.md §3.1) : il s'étire, s'élève sur place, suit son itinéraire à
## vitesse égale, puis se pose. Le serveur le prépare (DragonRound) et l'envoie ; chaque
## machine en tire la même place à la même seconde de leur horloge. Pur.

## Il s'étire jusque-là, puis monte ; à LIFT il est en l'air et prend son chemin.
const STRETCH := 5.0
const LIFT := 12.0
## Secondes pour prendre sa vitesse, pour la perdre, et pour se tourner comme il se couche.
const UP := 4.0
const DOWN := 7.0
const SETTLE := 4.5
const STEP := 8.0 # blocs entre deux points de l'itinéraire

var start := 0.0
## Repris en plein vol (son chemin a changé) : ni étirement, ni montée.
var rolling := false
var from := Vector3.ZERO
var from_yaw := 0.0
var to_yaw := 0.0
var route: GreatRoute


static func make(p_start: float, points: PackedVector3Array, speed: float, turn: float, more: Dictionary) -> DragonFlight:
	var f := DragonFlight.new()
	f.start = p_start
	f.route = GreatRoute.make(points, 0.0, speed, {"turn": turn})
	f.rolling = more.get("rolling", false)
	f.from = more.get("from", points[0])
	f.from_yaw = more.get("from_yaw", 0.0)
	f.to_yaw = more.get("to_yaw", 0.0)
	return f


## Seconde (depuis `start`) où il prend son chemin.
func leaves() -> float:
	return 0.0 if rolling else LIFT


func _up() -> float:
	return 0.0 if rolling else UP


func duration() -> float:
	return leaves() + route.length / route.speed + (_up() + DOWN) * 0.5


## Blocs de chemin faits à la seconde `t`.
func along(t: float) -> float:
	t -= leaves()
	var whole := duration() - leaves()
	if t <= 0.0:
		return 0.0
	if t >= whole:
		return route.length
	if t < _up():
		return route.speed * t * t / (2.0 * UP)
	if t > whole - DOWN:
		return route.length - route.speed * (whole - t) * (whole - t) / (2.0 * DOWN)
	return route.speed * (t - _up() * 0.5)


## Seconde où il passe à `d` blocs du début du chemin, à pleine vitesse.
func time_of(d: float) -> float:
	return leaves() + d / route.speed + _up() * 0.5


func position_at(t: float) -> Vector3:
	if t < leaves():
		return from.lerp(route.points[0], smoothstep(STRETCH, LIFT, t))
	return route.place(along(t))[0]


## D'où il va, vu à la seconde `t` : la direction de son chemin.
func way_at(t: float) -> Vector3:
	var d := along(t)
	return ((route.place(minf(d + 4.0, route.length))[0] as Vector3) - route.place(maxf(d - 4.0, 0.0))[0]).normalized()


static func _yaw(way: Vector3) -> float:
	return atan2(-way.x, -way.z)


func transform_at(clock: float) -> Transform3D:
	var t := clock - start
	var way := way_at(t)
	var yaw := _yaw(way)
	var whole := duration()
	if t < leaves():
		return Transform3D(Basis(Vector3.UP, lerp_angle(from_yaw, yaw, smoothstep(STRETCH + 1.0, LIFT, t))), position_at(t))
	var bend := angle_difference(yaw, _yaw(way_at(t + 0.8)))
	var calm := (1.0 if rolling else smoothstep(LIFT, LIFT + 2.0, t)) * (1.0 - smoothstep(whole - 3.0, whole - 0.5, t))
	yaw = lerp_angle(yaw, to_yaw, smoothstep(whole - SETTLE, whole - 0.4, t))
	var climb := asin(clampf(way.y, -1.0, 1.0)) * 0.7 * calm
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, climb) * Basis(Vector3.BACK, clampf(bend * 0.9, -0.6, 0.6) * calm), position_at(t))


func to_network() -> Dictionary:
	return {"start": start, "rolling": rolling, "from": from, "from_yaw": from_yaw, "to_yaw": to_yaw, "route": route.to_network()}


## Vol reçu, ou null s'il ne se lit pas.
static func from_network(v: Variant) -> DragonFlight:
	if not v is Dictionary or not v.get("from") is Vector3 or not (v["from"] as Vector3).is_finite():
		return null
	for k: String in ["start", "from_yaw", "to_yaw"]:
		if not v.get(k) is float or not is_finite(v[k]):
			return null
	var way := GreatRoute.from_network(v.get("route"))
	if way == null or way.length <= 0.0 or way.loop:
		return null
	var f := DragonFlight.new()
	f.start = v["start"]
	f.rolling = v.get("rolling") == true
	f.from = v["from"]
	f.from_yaw = v["from_yaw"]
	f.to_yaw = v["to_yaw"]
	f.route = way
	return f
