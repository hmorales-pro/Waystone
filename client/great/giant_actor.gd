class_name GiantActor
extends Node3D
## Le géant de mousse à l'écran : d'après sa marche (GiantWalk) et l'horloge des grandes
## créatures, sa pose, son regard, ses lucioles, la butte où il dort. Tout est déduit ici,
## rien n'est envoyé.

## Jusqu'où il se voit (blocs), par qualité ; au-delà de NEAR, il est simplifié (la
## longue-vue le rapproche d'autant).
const FAR := {"basse": 128.0, "moyenne": 160.0, "haute": 200.0}
const NEAR := {"basse": 28.0, "moyenne": 44.0, "haute": 60.0}
const PEOPLE := 14.0
const LOOK_SPEED := 1.4
const LOOK_AGAIN := 0.5 # secondes entre deux relevés de qui le voit

var field: GreatField
var me: Node3D # le joueur d'ici
var view := GiantView.new()
## Assis, sa butte arrête le joueur, chez lui seulement (comme un rocher de filon) ;
## debout, rien ne touche personne.
var _wall := StaticBody3D.new()
var _look := Vector2.ZERO
var _far := false
var _walk: GiantWalk
var _off := Vector3.ZERO # ce qui reste d'un écart, quand sa marche change : effacé peu à peu
var _where := Vector3.INF
var _feet: Array[Transform3D] = [] # ses pieds, dans le monde, tels que montrés
var _slip: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY] # leur écart, effacé de même
var _pose: GiantPose
var _shapes: Array[Array] = [] # GiantPose.volumes, au premier qui les demande
var _clear := {} # ceux qui sont près -> rien ne le leur cache
var _since := 0.0


func _ready() -> void:
	view.dress(field.world.relief.allure if field.world.relief != null else Allure.new(), VisualSettings.quality())
	add_child(view)
	_wall.collision_layer = 0
	_wall.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = GiantMesh.mound_wall()
	_wall.add_child(shape)
	add_child(_wall)


func play(walk: GiantWalk, clock: float, delta: float) -> void:
	var m := walk.moment(clock)
	var place := walk.body(m)
	var changed := walk != _walk
	if changed:
		_walk = walk
		var gap := _where - place.origin
		_off = gap if gap.is_finite() and gap.length() < 2.0 else Vector3.ZERO
	_off = _off.lerp(Vector3.ZERO, minf(delta * 3.0, 1.0))
	place.origin += _off
	_where = place.origin
	var eye := me.global_position
	var distance := Vector2(eye.x - place.origin.x, eye.z - place.origin.z).length()
	var me_in := place.affine_inverse() * eye
	me_in.y = 0.0
	var wall := walk.seat(m) >= 0.95 and (_wall.collision_layer != 0 or not GiantMesh.is_in_mound(me_in, 1.15))
	_wall.collision_layer = VeinField.BODY_LAYER if wall else 0
	_wall.global_transform = place
	_pose = null
	_shapes.clear()
	visible = distance < FAR[VisualSettings.quality()]
	if not visible:
		_feet.clear()
		return
	var camera := get_viewport().get_camera_3d()
	var seems := DragonActor.seems(distance, camera.fov) if camera != null else distance
	var far: bool = seems > NEAR[VisualSettings.quality()] * (0.92 if _far else 1.0)
	if far != _far:
		_far = far
		view.set_fineness(VisualSettings.quality(), far)
	var people := _people(place, delta)
	var bow := walk.bow(m)
	var seat := walk.seat(m)
	_look = _look.lerp(look_to(place, people, bow) * (1.0 - seat), minf(delta * LOOK_SPEED, 1.0))
	var out := smoothstep(0.7, 1.0, bow)
	if out <= 0.0:
		people.clear()
	_pose = GiantPose.living(walk, m, clock, _look)
	_ease_feet(place, changed, delta)
	view.show_pose(_pose, place, delta,
		Vector2(0, 0.10 * sin(TAU * m.t)) if m.waiting < 0.0 else Vector2.ZERO, out, people, seat)
	# Quelqu'un que la mousse a pris dessous n'en voit pas l'intérieur, le temps d'en sortir ;
	# qui s'y appuie du dehors la voit.
	view.visible = seat < 0.3 or camera == null or not GiantMesh.is_in_mound(place.affine_inverse() * camera.global_position)


## Sa marche change sous ses pieds (on lui a fermé le passage, il part d'un autre côté) : un
## pied posé tourne en douceur, il ne saute pas.
func _ease_feet(place: Transform3D, changed: bool, delta: float) -> void:
	for f in 2:
		if changed and not _feet.is_empty():
			var gap := (place * _pose.feet[f]).affine_inverse() * _feet[f]
			_slip[f] = gap if gap.origin.length() < 2.0 else Transform3D.IDENTITY
		_slip[f] = _slip[f].interpolate_with(Transform3D.IDENTITY, minf(delta * 3.0, 1.0))
		_pose.feet[f] *= _slip[f]
	_feet = [place * _pose.feet[0], place * _pose.feet[1]]


## Sa butte est-elle là, pour qui marche, vise ou bâtit ?
func is_mound() -> bool:
	return _wall.collision_layer != 0


## Distance de sa butte sur le rayon, INF s'il n'y est pas. Ce qu'elle couvre ne se vise pas.
func aim_mound(from: Vector3, dir: Vector3, length: float) -> float:
	if not is_mound():
		return INF
	var into := _wall.global_transform.affine_inverse()
	return GiantMesh.mound_ray(into * from, into.basis * dir, length)


## La case `cell` est-elle dans sa butte ? Dessous, dans la terre, on creuse comme ailleurs.
func fills_mound(cell: Vector3i) -> bool:
	var p := _wall.global_transform.affine_inverse() * (Vector3(cell) + Vector3.ONE * 0.5)
	return is_mound() and p.y > -0.5 and GiantMesh.is_in_mound(p)


## Distance de son corps debout sur le rayon : pour la caméra seule, il n'arrête personne.
func aim_body(from: Vector3, dir: Vector3, length: float) -> float:
	if _pose == null or not view.body.visible or from.distance_to(_where + Vector3.UP * 6.0) > 14.0 + length:
		return INF
	if _shapes.is_empty():
		_shapes = _pose.volumes()
	var into := view.global_transform.affine_inverse()
	return GiantPose.ray(_shapes, into * from, into.basis * dir, length)


## Ceux qui sont près de lui et à qui il se montre (ni mur, ni sol entre les deux), le plus
## proche d'abord ; quatre au plus.
func _people(place: Transform3D, delta: float) -> Array[Vector3]:
	_since += delta
	if _since >= LOOK_AGAIN:
		_since = 0.0
		_clear.clear()
	var at := place.origin
	var out: Array[Vector3] = []
	var all := [me]
	all.append_array(field.others.values())
	for p: Node3D in all:
		if not is_instance_valid(p) or Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() >= PEOPLE:
			continue
		if not _clear.has(p):
			_clear[p] = GiantNight.is_shown(field.world.shape, field.world.edits, p.global_position + Vector3.UP * WS.PLAYER_EYE_HEIGHT, place)
		if _clear[p]:
			out.append(p.global_position)
	out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	return out.slice(0, 4)


## Lacet et tangage de sa tête vers le plus proche de ceux qu'il a devant lui, dans ce que son
## cou permet ; penché, son buste tourne aussi (GiantPose.TURN), et il va plus loin.
static func look_to(place: Transform3D, people: Array[Vector3], bow: float) -> Vector2:
	var most := lerpf(0.7, WS.GREAT_GIANT_FACES, bow)
	for p in people:
		var to := place.affine_inverse() * p
		var yaw := atan2(-to.x, -to.z)
		if absf(yaw) < PI * 0.5:
			return Vector2(clampf(yaw, -most, most), -0.10)
	return Vector2.ZERO
