class_name TurtleBody
extends MobileStructure
## Le corps de la tortue-île chez un joueur : ce qui porte, arrête et se vise. Il la suit au pas
## de la physique, d'après sa route (TurtleWay) et l'horloge des grandes créatures ; pour qui
## est dessus, elle est un radeau de plus. Ce que l'on voit est ce que l'on touche : le dessin
## (TurtleActor) prend `moment`, et n'en calcule pas un autre.

## Ce qu'elle rattrape par seconde quand elle n'est pas où elle devrait (blocs), et d'où elle y
## est posée d'un coup.
const CATCH_UP := 3.0
const TOO_FAR := 2.0
## Ses flancs, là où un quart de tour l'emmène le plus loin : pour compter un cap en blocs.
const ARM := 8.0
const SLIP_FROM := 0.5 # hauteur au-dessus du bout de son arbre où l'on en glisse (blocs)
const SLIP_SPEED := 2.0 # blocs/s
const REACH := 14.0 # tout son corps, nageoire tendue, tient dans ce rayon

## Elle vient d'être posée d'un coup, d'où elle était : qui se tenait dessus la suit.
signal set_down(was: Transform3D)

var clock := GreatRoute.Clock.new()
var way: TurtleWay:
	set(value):
		way = value
		moment = value.moment(clock.time)
## Où elle en est à la fin de ce pas.
var moment := TurtleMoment.new()
## Ses deux nageoires en quai : côté -> sa forme, éteinte tant qu'elle ne porte pas.
var _fins := {}
var _trunk := CollisionShape3D.new()


func _init() -> void:
	super()
	name = "Tortue"
	collision_layer = GreatField.BODY_LAYER
	collision_mask = 0
	_add_hull(GreatShape.turtle(0))
	for side: int in [-1, 1]:
		_fins[side] = _add_hull(GreatShape.fin(side))
		_fins[side].disabled = true
	# Le tronc arrête, et ne porte pas : son bout est rond.
	var trunk := GreatShape.trunk()
	var up: Vector3 = trunk[1] - trunk[0]
	var post := CapsuleShape3D.new()
	post.radius = trunk[2]
	post.height = up.length() + 2.0 * post.radius
	_trunk.shape = post
	_trunk.transform = Transform3D(Basis(Quaternion(Vector3.UP, up.normalized())), (trunk[0] + trunk[1]) * 0.5)
	add_child(_trunk)


## Convexes, jamais des triangles : qui s'y trouve pris en sort aussitôt.
func _add_hull(shape: Array) -> CollisionShape3D:
	var node: CollisionShape3D
	for points in GreatShape.hulls(shape):
		var hull := ConvexPolygonShape3D.new()
		hull.points = points
		node = CollisionShape3D.new()
		node.shape = hull
		add_child(node)
	return node


func _ready() -> void:
	if way != null:
		_put_there()


func carrier_id() -> int:
	return WS.ABOARD_TURTLE


func carries(local: Vector3) -> bool:
	return GreatShape.carries(TurtleRules.solid(moment), local)


func is_above(local: Vector3) -> bool:
	return GreatShape.carries(TurtleRules.solid(moment), local, INF)


## Sa nageoire est-elle posée : un quai où monter ? (Elle porte encore quand elle rentre, à peine.)
func has_quay() -> bool:
	return moment.quay == 1.0


## Ce qui sépare un point (son repère) de sa nageoire en quai, à plat ; zéro s'il est dessous.
## `inside` : jusqu'à une place à autant du bord.
func way_to_quay(local: Vector3, inside := 0.0) -> Vector3:
	var fin: Array = TurtleRules.solid(moment)[1]
	var half := Vector2(fin[1].x, fin[1].z) - Vector2.ONE * inside
	var from := Vector2(local.x - fin[0].x, local.z - fin[0].z)
	if (from / half).length() <= 1.0:
		return Vector3.ZERO # aucun reste de calcul : « dessous » se compare à zéro
	var way := (from / half).limit_length(1.0) * half - from
	return Vector3(way.x, 0.0, way.y)


## Son arbre ne porte personne : la vitesse (monde) qui en fait glisser qui s'est posé, les pieds
## en `at`, sur son bout.
func off_tree(at: Vector3) -> Vector3:
	var trunk := GreatShape.trunk()
	var off := next_transform.affine_inverse() * at - (trunk[1] as Vector3)
	var flat := Vector3(off.x, 0.0, off.z)
	if off.y < 0.0 or off.y > SLIP_FROM or flat.length() > trunk[2] + WS.PLAYER_RADIUS:
		return Vector3.ZERO
	return next_transform.basis * (flat.normalized() if flat.length() > 0.01 else Vector3.RIGHT) * SLIP_SPEED


func matter_at(_local: Vector3) -> String:
	return "moss"


## Distance de son corps le long d'un rayon (monde ; `dir` unitaire), INF au-delà de `length` :
## son dos, sa nageoire posée, son tronc.
func ray(from: Vector3, dir: Vector3, length: float) -> float:
	if from.distance_to(next_transform.origin) > length + REACH:
		return INF
	var at := GreatShape.ray(TurtleRules.solid(moment), next_transform, from, dir)
	var into := (next_transform * _trunk.transform).affine_inverse()
	var post: CapsuleShape3D = _trunk.shape
	var hit := Geometry3D.segment_intersects_cylinder(into * from, into * (from + dir * length), post.height, post.radius)
	if not hit.is_empty():
		at = minf(at, (into * from).distance_to(hit[0]))
	return at if at <= length else INF


## Là où sa route la met, d'un coup.
func _put_there() -> void:
	moment = way.moment(clock.time)
	_put(moment.place.origin, moment.place.basis.get_euler().y)
	_has_state = true
	_turn_fins()


func _turn_fins() -> void:
	for side: int in _fins:
		_fins[side].disabled = moment.side != side or not moment.bears


func _physics_process(delta: float) -> void:
	clock.step(delta)
	if way == null:
		return
	moment = way.moment(clock.time)
	var to := moment.place.origin
	var yaw := moment.place.basis.get_euler().y
	var gap := to - next_transform.origin
	var turn := angle_difference(next_transform.basis.get_euler().y, yaw)
	if not _has_state or clock.jumped or gap.length() > TOO_FAR or absf(turn) * ARM > TOO_FAR:
		var was := next_transform
		var known := _has_state
		_put_there()
		if known:
			set_down.emit(was)
	elif not _is_settling():
		_go(next_transform.origin + gap.limit_length(CATCH_UP * delta), next_transform.basis.get_euler().y + clampf(turn, -CATCH_UP * delta / ARM, CATCH_UP * delta / ARM), delta)
	moment.place = next_transform
	_turn_fins()
