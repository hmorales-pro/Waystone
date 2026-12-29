class_name GiantActor
extends Node3D
## Le géant de mousse à l'écran : d'après sa marche (GiantWalk) et l'horloge des grandes
## créatures, sa pose, son regard, ses lucioles, la butte où il dort. Tout est déduit ici,
## rien n'est envoyé.

## Jusqu'où il se voit (blocs), par qualité ; au-delà de NEAR, il est simplifié.
const FAR := {"basse": 128.0, "moyenne": 160.0, "haute": 200.0}
const NEAR := {"basse": 28.0, "moyenne": 44.0, "haute": 60.0}
const PEOPLE := 14.0
const LOOK_SPEED := 1.4

var field: GreatField
var view := GiantView.new()
var _look := Vector2.ZERO
var _far := false
var _walk: GiantWalk
var _off := Vector3.ZERO # ce qui reste d'un écart, quand sa marche change : effacé peu à peu
var _where := Vector3.INF


func _ready() -> void:
	view.dress(field.world.relief.allure if field.world.relief != null else Allure.new(), VisualSettings.quality())
	add_child(view)


func play(walk: GiantWalk, clock: float, delta: float) -> void:
	var m := walk.moment(clock)
	var place := walk.body(m)
	if walk != _walk:
		_walk = walk
		var gap := _where - place.origin
		_off = gap if gap.is_finite() and gap.length() < 2.0 else Vector3.ZERO
	_off = _off.lerp(Vector3.ZERO, minf(delta * 3.0, 1.0))
	place.origin += _off
	_where = place.origin
	var eye := field.player.global_position
	var distance := Vector2(eye.x - place.origin.x, eye.z - place.origin.z).length()
	visible = distance < FAR[VisualSettings.quality()]
	if not visible:
		return
	var far: bool = distance > NEAR[VisualSettings.quality()] * (0.92 if _far else 1.0)
	if far != _far:
		_far = far
		view.set_fineness(VisualSettings.quality(), far)
	var people := _people(place.origin)
	var bow := walk.bow(m)
	var seat := walk.seat(m)
	_look = _look.lerp(_look_at(place, people) * (1.0 - seat), minf(delta * LOOK_SPEED, 1.0))
	var out := smoothstep(0.7, 1.0, bow)
	view.show_pose(GiantPose.living(walk, m, clock, _look), place, delta,
		Vector2(0, 0.10 * sin(TAU * m.t)) if m.waiting < 0.0 else Vector2.ZERO, out, people if out > 0.0 else [] as Array[Vector3], seat)


## Ceux qui sont près de lui, le plus proche d'abord ; quatre au plus.
func _people(at: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var all := [field.player]
	all.append_array(field.others.values())
	for p: Node3D in all:
		if is_instance_valid(p) and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < PEOPLE:
			out.append(p.global_position)
	out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	return out.slice(0, 4)


## Lacet et tangage de sa tête vers le plus proche, dans ce que son cou permet.
func _look_at(place: Transform3D, people: Array[Vector3]) -> Vector2:
	if people.is_empty():
		return Vector2.ZERO
	var to := place.affine_inverse() * (people[0] + Vector3.UP * 1.5)
	if to.z > 1.0:
		return Vector2.ZERO
	return Vector2(clampf(atan2(-to.x, -to.z), -0.7, 0.7), -0.10)
