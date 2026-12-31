class_name Hoist
extends RefCounted
## Se hisser hors de l'eau : sur une rive, un ponton, le pont d'un radeau ou la tortue-île
## (même s'ils avancent). Un seul geste court, chez le joueur : le serveur n'en voit que la
## position, comme d'un pas.
##
## Le bord se cherche avec le corps lui-même (test_move), contre ce qui l'arrête vraiment :
## sol montré ou cubes, planches, radeau, rocher, couronne d'un arbre. Monter, avancer, se
## poser : chaque bout doit être libre, donc jamais à travers un mur, ni là où l'on ne
## tiendrait pas debout.

## Parts du geste : on commence à monter (les mains ont pris le bord), on est en haut, on
## commence à avancer ; et l'on s'est tiré contre le bord.
const RISE_PART := 0.1
const UP_PART := 0.62
const OVER_PART := 0.45
const PULL_PART := 0.2
## Il est vraiment posé : du sol à FIRM blocs tout autour de ses pieds ; et de combien il se
## décale pour cela, au coin d'un pont.
const FIRM := 0.15
const ASIDE: Array[float] = [0.0, 0.35, -0.35]
## Les mains tiennent le bord jusqu'à cette part du geste ; ensuite elles poussent, et le
## lâchent. Leur place : de part et d'autre de lui, juste en deçà du bord, paumes à plat ;
## cherchée devant lui par pas de HAND_SEEK (blocs).
const HANDS_PART := 0.33
const HAND_APART := 0.18
const HAND_IN := 0.025
const HAND_SEEK := 0.08
## Elles se posent à fleur d'eau au plus bas (blocs sous la surface).
const HAND_WET := 0.1
## Une main sans rien dessous (l'angle d'un pont) se serre contre l'autre.
const HAND_CLOSE := 0.15
## Autour de lui, où chercher le bord que prend un autre joueur (rad).
const LOOK_AROUND: Array[float] = [0.0, 0.6, -0.6, 1.2, -1.2]

## Monte-t-on sur ce qui se déplace (un radeau, la tortue-île), et quoi : tout se compte alors
## dans son repère.
var aboard := false
var raft: MobileStructure
## Il n'est pas devant lui, c'est le radeau d'à côté ; et ce qu'il reste à nager pour le
## toucher (blocs), 0 : il est à portée de bras (Player._find_ledge).
var beside := false
var gap := 0.0
## Il s'y pose les deux pieds, pas au ras du bord (_is_firm).
var _firm := false
## Pieds au départ, contre le bord, au-dessus de lui, puis posés.
var _from := Vector3.ZERO
var _near := Vector3.ZERO
var _over := Vector3.ZERO
var _to := Vector3.ZERO
## Où ses mains se posent : la gauche, la droite ; vide : pas de bord sous la main.
var _hands := PackedVector3Array()
var _seconds := 1.0
var _t := 0.0
var _raft_at := Vector3.INF # où était le radeau au pas d'avant
## Faux : il passe par-dessus tout (E, à bord d'un radeau muré de tous côtés).
var _checked := true


## Le bord où `body` peut se hisser vers `dir` (à plat, longueur 1), l'eau étant à
## `surface` ; null : aucun. `shift` : vu de là où il serait, une fois avancé d'autant.
static func look(body: CharacterBody3D, dir: Vector3, surface: float, shift := Vector3.ZERO) -> Hoist:
	var at := body.global_transform.translated(shift)
	var hit := KinematicCollision3D.new()
	# Rien devant : le cas de presque tous les instants.
	if dir == Vector3.ZERO or not body.test_move(at, dir * WS.HOIST_FORWARD[0], hit):
		return null
	var near := at.origin + hit.get_travel()
	var ways: Array[Vector3] = [dir]
	var n := hit.get_normal()
	var straight := Vector3(-n.x, 0.0, -n.z).normalized()
	if straight.dot(dir) > WS.HOIST_ASKEW and straight.dot(dir) < 0.99:
		ways.append(straight) # abordé de biais
	var most := surface + WS.HOIST_REACH - at.origin.y
	if body.test_move(at, Vector3.UP * most, hit):
		most = hit.get_travel().y
	var found: Hoist = null
	for way in ways:
		var rise := WS.HOIST_LEAST
		var last := most
		while rise <= last:
			var next := _landing(body, at, way, rise, surface)
			if next != null and (found == null or next._firm):
				if found == null: # à ras du bord ? à peine plus haut, il passe tout entier
					last = minf(most, rise + WS.PLAYER_RADIUS + WS.HOIST_STEP)
				found = next
				found._take_hold(body, near, way, at.origin.y + rise, surface)
				if found._firm:
					return found
			rise += WS.HOIST_STEP
	return found


## Monté de `rise`, une place où se poser vers `way`, de plus en plus loin, un peu de côté
## s'il le faut : la première où il y a du sol tout autour de ses pieds (au bord d'un radeau
## qui file, appuyé sur son flanc, il glisserait à l'eau) ; à défaut, la première où il tient.
static func _landing(body: CharacterBody3D, at: Transform3D, way: Vector3, rise: float, surface: float) -> Hoist:
	var hit := KinematicCollision3D.new()
	var raised := at.translated(Vector3.UP * rise)
	var found: Hoist = null
	for far in WS.HOIST_FORWARD:
		for aside in ASIDE:
			var over := way * far + way.cross(Vector3.UP) * aside
			if body.test_move(raised, over):
				if aside == 0.0:
					return found
				continue
			var there := raised.translated(over)
			if not body.test_move(there, Vector3.DOWN * (rise - WS.HOIST_LEAST * 0.5), hit):
				continue
			var feet := there.origin + hit.get_travel()
			if hit.get_normal().y < cos(body.floor_max_angle) or feet.y < surface - WS.HOIST_WET:
				continue
			var firm := _is_firm(body, feet, way)
			if firm or found == null:
				found = make(hit.get_collider() as MobileStructure, at.origin, raised.origin, feet)
				found._firm = firm
			if firm:
				return found
	return found


## Vrai s'il y a du sol tout autour de `feet`.
static func _is_firm(body: CharacterBody3D, feet: Vector3, way: Vector3) -> bool:
	var space := body.get_world_3d().direct_space_state
	for quarter in 4:
		var at := feet + way.rotated(Vector3.UP, quarter * PI / 2.0) * FIRM
		if _ray(space, at + Vector3.UP * FIRM * 2.0, at + Vector3.DOWN * FIRM * 2.0, body.collision_mask, [body.get_rid()]).is_empty():
			return false
	return true


## Il se tire d'abord contre le bord, en `near`, si rien ne l'y empêche de monter jusqu'à
## `top`, et ses mains le trouvent.
func _take_hold(body: CharacterBody3D, near: Vector3, way: Vector3, top: float, surface: float) -> void:
	var back := raft.global_transform.affine_inverse() if aboard else Transform3D.IDENTITY
	if not body.test_move(Transform3D(body.global_basis, near), Vector3.UP * (top - near.y)):
		_near = back * near
	var space := body.get_world_3d().direct_space_state
	_hands = back * (_hold(space, near, way, top + WS.PLAYER_RADIUS, surface, body.collision_mask, [body.get_rid()])[0] as PackedVector3Array)


## Le bord que prend un autre joueur, les pieds en `feet`, tourné vers `facing` : rien n'en
## arrive par le réseau, on le cherche autour de lui. Il ne sert qu'à poser ses mains
## (`hands`) ; null : aucun.
static func seen(space: PhysicsDirectSpaceState3D, feet: Vector3, facing: Vector3, surface: float) -> Hoist:
	var best: Hoist = null
	var best_d := INF
	for turn in LOOK_AROUND:
		var way := facing.rotated(Vector3.UP, turn)
		var held := _hold(space, feet, way, surface + WS.HOIST_REACH + WS.PLAYER_RADIUS, surface, ReliefView.LAYER, [])
		var at: PackedVector3Array = held[0]
		if at.is_empty():
			continue
		var middle := (at[0] + at[1]) * 0.5 - feet
		if middle.y < WS.HOIST_LEAST:
			continue # une plage : on y marche
		var d := Vector2(middle.x, middle.z).length()
		if d < best_d - HAND_SEEK:
			best_d = d
			best = Hoist.new()
			best.raft = held[1] as MobileStructure
			best.aboard = best.raft != null
			best._hands = (best.raft.global_transform.affine_inverse() if best.aboard else Transform3D.IDENTITY) * at
	return best


## Où se posent deux mains devant un corps en `feet`, vers `way`, sur ce qui se trouve entre
## `top` et l'eau : [[la gauche, la droite], ce qu'elles tiennent] ; vides : rien.
static func _hold(space: PhysicsDirectSpaceState3D, feet: Vector3, way: Vector3, top: float, surface: float, mask: int, skip: Array[RID]) -> Array:
	var right := way.cross(Vector3.UP)
	var out: Array = [null, null]
	var what: Object = null
	for i in 2:
		var side := right * HAND_APART * (1.0 if i == 1 else -1.0)
		var d := WS.PLAYER_RADIUS * 0.5
		while d < WS.PLAYER_RADIUS + WS.HOIST_FORWARD[0] + HAND_SEEK * 2.0 and out[i] == null:
			var over := Vector3(feet.x, top, feet.z) + side + way * d
			var hit := _ray(space, over, Vector3(over.x, surface - HAND_WET, over.z), mask, skip)
			d += HAND_SEEK
			if hit.is_empty() or (hit["normal"] as Vector3).y < WS.HOIST_ASKEW:
				continue
			# Le bord même : à plat, juste sous le dessus trouvé.
			var low := Vector3(feet.x, (hit["position"] as Vector3).y - HAND_IN, feet.z) + side
			var face := _ray(space, low, low + way * d, mask, skip)
			var at: Vector3 = hit["position"]
			if not face.is_empty():
				var rim := (face["position"] as Vector3) + way * HAND_IN
				var down := _ray(space, Vector3(rim.x, top, rim.z), Vector3(rim.x, surface - HAND_WET, rim.z), mask, skip)
				at = down["position"] if not down.is_empty() else at
			out[i] = at
			what = hit["collider"]
	if out[0] == null and out[1] == null:
		return [PackedVector3Array(), null]
	if out[0] == null:
		out[0] = (out[1] as Vector3) - right * HAND_CLOSE
	elif out[1] == null:
		out[1] = (out[0] as Vector3) + right * HAND_CLOSE
	return [PackedVector3Array(out), what]


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int, skip: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, skip)
	var hit := space.intersect_ray(query)
	if hit.get("collider") is CharacterBody3D: # quelqu'un est là : ce n'est pas un bord
		query.exclude = skip + [hit["rid"] as RID] as Array[RID]
		hit = space.intersect_ray(query)
	return hit


## Où ses mains se posent, dans le monde, là où le bord se voit : la gauche, la droite ;
## vide : nulle part.
func hands() -> PackedVector3Array:
	if not aboard:
		return _hands
	var seen_at := PackedVector3Array()
	if is_instance_valid(raft):
		for hand in _hands:
			seen_at.append(raft.shown_at(hand))
	return seen_at


## Où ses pieds se poseront : dans le repère du radeau, s'il monte à bord.
func landing() -> Vector3:
	return _to


## De `from`, par `over` (juste au-dessus du bord), jusqu'à `to` ; `raft_` : le radeau où
## l'on monte, null à terre ; `checked` faux : sans regarder ce qu'il y a entre les deux.
static func make(raft_: MobileStructure, from: Vector3, over: Vector3, to: Vector3, checked := true) -> Hoist:
	var h := Hoist.new()
	h._checked = checked
	h.raft = raft_
	h.aboard = raft_ != null
	var back := raft_.global_transform.affine_inverse() if raft_ != null else Transform3D.IDENTITY
	h._from = back * from
	h._near = h._from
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
## posé, le radeau reparti, ou appelé ailleurs) ; il retombe à l'eau, là où il est.
func step(body: CharacterBody3D, delta: float) -> bool:
	if aboard and not is_instance_valid(raft):
		return false
	var frame := raft.next_transform if aboard else Transform3D.IDENTITY
	if _raft_at.is_finite() and _raft_at.distance_to(frame.origin) > WS.HOIST_RAFT_LEAP:
		return false
	_raft_at = frame.origin
	var before := _place(_t)
	var last := _t
	_t = minf(_t + delta / _seconds, 1.0)
	if _checked and last < OVER_PART and _t >= OVER_PART:
		var from := Transform3D(body.global_basis, frame * Vector3(_near.x, _over.y, _near.z))
		if body.test_move(from, frame * Vector3(_to.x, _over.y, _to.z) - from.origin):
			return false
	var now := _place(_t)
	body.global_position = frame * now
	body.velocity = frame.basis * (now - before) / delta
	return true


func _place(t: float) -> Vector3:
	var over := smoothstep(OVER_PART, 1.0, t)
	var at := _from.lerp(_near, smoothstep(0.0, PULL_PART, t)).lerp(_to, over)
	var top := lerpf(_from.y, _over.y, smoothstep(RISE_PART, UP_PART, t))
	at.y = lerpf(top, _to.y, over)
	return at
