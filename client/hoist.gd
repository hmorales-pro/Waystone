class_name Hoist
extends RefCounted
## Se hisser hors de l'eau : sur une rive, un ponton, le pont d'un radeau (même s'il
## avance). Un seul geste court, chez le joueur : le serveur n'en voit que la position, comme
## d'un pas.
##
## Le bord se cherche avec le corps lui-même (test_move), contre ce qui l'arrête vraiment :
## sol montré ou cubes, planches, radeau, rocher, couronne d'un arbre. Monter, avancer, se
## poser : chaque bout doit être libre, donc jamais à travers un mur, ni là où l'on ne
## tiendrait pas debout.

## Part du geste où l'on monte, et celle où l'on commence à avancer.
const UP_PART := 0.62
const OVER_PART := 0.45

## Monte-t-on sur un radeau, et lequel : tout se compte alors dans son repère.
var aboard := false
var raft: Raft
## Pieds au départ, au-dessus du bord, puis posés.
var _from := Vector3.ZERO
var _over := Vector3.ZERO
var _to := Vector3.ZERO
var _seconds := 1.0
var _t := 0.0
## Faux : il passe par-dessus tout (E, à bord d'un radeau muré de tous côtés).
var _checked := true


## Le bord où `body` peut se hisser vers `dir` (à plat, longueur 1), l'eau étant à
## `surface` ; null : aucun.
static func look(body: CharacterBody3D, dir: Vector3, surface: float) -> Hoist:
	var at := body.global_transform
	var hit := KinematicCollision3D.new()
	# Rien devant : le cas de presque tous les instants.
	if dir == Vector3.ZERO or not body.test_move(at, dir * WS.HOIST_FORWARD[0], hit):
		return null
	var ways: Array[Vector3] = [dir]
	var n := hit.get_normal()
	var straight := Vector3(-n.x, 0.0, -n.z).normalized()
	if straight.dot(dir) > WS.HOIST_ASKEW and straight.dot(dir) < 0.99:
		ways.append(straight) # abordé de biais
	var most := surface + WS.HOIST_REACH - at.origin.y
	if body.test_move(at, Vector3.UP * most, hit):
		most = hit.get_travel().y
	for way in ways:
		var rise := WS.HOIST_LEAST
		while rise <= most:
			var found := _landing(body, at, way, rise, surface)
			if found != null:
				return found
			rise += WS.HOIST_STEP
	return null


## Monté de `rise`, une place où se poser vers `way`, de plus en plus loin.
static func _landing(body: CharacterBody3D, at: Transform3D, way: Vector3, rise: float, surface: float) -> Hoist:
	var hit := KinematicCollision3D.new()
	var raised := at.translated(Vector3.UP * rise)
	for far in WS.HOIST_FORWARD:
		if body.test_move(raised, way * far):
			return null
		var there := raised.translated(way * far)
		if not body.test_move(there, Vector3.DOWN * (rise - WS.HOIST_LEAST * 0.5), hit):
			continue
		var feet := there.origin + hit.get_travel()
		if hit.get_normal().y >= cos(body.floor_max_angle) and feet.y >= surface - WS.HOIST_WET:
			return make(hit.get_collider() as Raft, at.origin, raised.origin, feet)
	return null


## De `from`, par `over` (juste au-dessus du bord), jusqu'à `to` ; `raft_` : le radeau où
## l'on monte, null à terre ; `checked` faux : sans regarder ce qu'il y a entre les deux.
static func make(raft_: Raft, from: Vector3, over: Vector3, to: Vector3, checked := true) -> Hoist:
	var h := Hoist.new()
	h._checked = checked
	h.raft = raft_
	h.aboard = raft_ != null
	var back := raft_.global_transform.affine_inverse() if raft_ != null else Transform3D.IDENTITY
	h._from = back * from
	h._over = back * over
	h._to = back * to
	h._seconds = WS.HOIST_SECONDS + WS.HOIST_SECONDS_PER_BLOCK * maxf(to.y - from.y, 0.0)
	return h


func is_done() -> bool:
	return _t >= 1.0


## Part du geste faite, de 0 à 1.
func part() -> float:
	return _t


## Avance `body` de `delta` secondes. Faux : la place s'est fermée entre-temps (un bloc
## posé, le radeau reparti) ; il retombe à l'eau.
func step(body: CharacterBody3D, delta: float) -> bool:
	if aboard and not is_instance_valid(raft):
		return false
	var frame := raft.next_transform if aboard else Transform3D.IDENTITY
	var before := _place(_t)
	var last := _t
	_t = minf(_t + delta / _seconds, 1.0)
	if _checked and last < OVER_PART and _t >= OVER_PART:
		var from := Transform3D(body.global_basis, frame * _over)
		if body.test_move(from, frame * Vector3(_to.x, _over.y, _to.z) - from.origin):
			return false
	var now := _place(_t)
	body.global_position = frame * now
	body.velocity = frame.basis * (now - before) / delta
	return true


func _place(t: float) -> Vector3:
	var over := smoothstep(OVER_PART, 1.0, t)
	var at := _from.lerp(_to, over)
	var top := lerpf(_from.y, _over.y, sin(minf(t / UP_PART, 1.0) * PI / 2.0))
	at.y = lerpf(top, _to.y, over)
	return at
