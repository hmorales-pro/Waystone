class_name TurtleActor
extends Node3D
## La tortue-île à l'écran : d'après l'instant de son itinéraire (TurtleMoment) et l'horloge des
## grandes créatures, sa pose, son regard, l'eau autour d'elle, ses petits. Tout est déduit
## ici, rien n'est envoyé. Elle n'arrête ni ne porte personne : c'est GreatShape qui le dit.

## Jusqu'où elle se voit (blocs, à l'œil nu ; la longue-vue rapproche), par qualité ; au-delà
## de FAMILY_FAR, une silhouette. Elle garde toutes ses feuilles NEAR fois plus loin que ce
## que le réglage donne à une grande créature : son arbre se découpe sur la mer nue.
const FAR := {"basse": 300.0, "moyenne": 600.0, "haute": 800.0}
const FAMILY_FAR := 170.0
const NEAR := 2.5
const LOOK_AT := 48.0 # elle regarde qui approche
const LOOK_SPEED := 1.1
const LOOK_MOST := 1.25
const LOOK_OVER := 1.2 # sur son dos, passé son milieu d'autant, elle le regarde de l'autre œil
## Un petit s'écarte de qui arrive : place gardée au-delà de son corps ; ce qu'il peut faire en
## une seconde, pour rejoindre sa place.
const SHY := 1.8
const RAFT_WIDE := 2.5
const HURRY := 3.2
const TURN := 1.1

var field: GreatField
var me: Node3D # le joueur d'ici
## Les radeaux que les petits évitent (Game.rafts : id -> nœud).
var rafts := {}
var view := TurtleView.new()
## Ce qui se voit en ce moment (tests et captures) : les places des petits, dans le monde.
var brood: Array[Transform3D] = []
var _poses: Array[TurtlePose] = []
var _look := Vector2.ZERO
var _high := 0.0
var _step := 0
var _aside: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _bare := 0.0 # ses feuilles, effacées devant l'œil
var _clock := NAN


func _ready() -> void:
	view.dress(field.world.relief.allure if field != null and field.world != null and field.world.relief != null else Allure.new())
	add_child(view)
	for i in TurtleMesh.FAMILY:
		_poses.append(TurtlePose.new())
	view.set_fineness(VisualSettings.quality(), 0)


func play(m: TurtleMoment, clock: float, delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else me.global_position
	var distance := Vector2(eye.x - m.place.origin.x, eye.z - m.place.origin.z).length()
	var seems := DragonActor.seems(distance, camera.fov) if camera != null else distance
	visible = seems < FAR[VisualSettings.quality()] and distance < reach()
	if not visible:
		brood.clear()
		_clock = NAN
		return
	var near: float = VisualSettings.get_value("great_lod_distance") * NEAR
	var slack := 0.92 if _step > 0 else 1.0
	_step = 2 if seems > FAMILY_FAR * (0.95 if _step == 2 else 1.0) else 1 if seems > near * slack else 0
	view.set_fineness(VisualSettings.quality(), _step)
	var jumped := is_nan(_clock) # elle apparaît : tout est déjà à sa place
	_clock = clock
	var people := _people(m.place.origin)
	_keep_look(m, people, 100.0 if jumped else delta)
	_keep_brood(m, people, delta, jumped)
	var eyes := Vector4.ZERO
	for i in TurtleMesh.FAMILY:
		var p := _poses[i]
		var luck := i * 2.17
		# Les petits se réveillent après elle, l'un après l'autre, et s'endorment avec elle.
		var awake := clampf(m.awake * (1.0 + 0.22 * i) - 0.22 * i, 0.0, 1.0)
		p.out = awake
		p.swim = m.swim
		p.idle = clock + luck * 3.0
		# Plus petit, il bat plus vite pour la même eau.
		p.beat = m.way / (TurtlePose.STROKE * (1.0 if i == 0 else 0.42 + 0.5 * TurtleBrood.SIZES[i - 1])) + luck
		if i == 0:
			p.look = _look
			p.high = _high
			p.side = m.side
			p.quay = m.quay
		else:
			p.head_size = 1.32
			p.tuck = 0.75 * (1.0 - m.swim) * awake
			p.high = 0.35 * (1.0 - m.swim)
			p.look = Vector2(0.45 * sin(clock * 0.21 + luck) * (1.0 - m.swim), 0.0)
		eyes[i] = smoothstep(0.72, 1.0, awake) * _blink(clock + luck * 5.0) * (0.78 if i == 0 else 1.0)
	view.show_family(m.place, _poses, brood, eyes, smoothstep(0.0, 1.0, m.swim), stir_of(m.awake), m.side * m.quay)
	var hides := camera != null and hides_view(m.place, camera.global_transform, me.global_position + Vector3.UP * WS.PLAYER_EYE_HEIGHT)
	_bare = move_toward(_bare, 1.0 if hides else 0.0, delta * ForetView.EFFACE_VITESSE)
	view.bare(_bare)


## Jusqu'où elle peut se voir (blocs), dans la longue-vue comprise.
static func reach() -> float:
	return VisualSettings.get_value("great_distance")


## Ses feuilles rempliraient-elles l'écran : devant l'œil, autour, ou entre la caméra et la tête
## du Passeur ? La règle des arbres du pays (ForetView).
static func hides_view(place: Transform3D, camera: Transform3D, head: Vector3) -> bool:
	var leaves := TurtleMesh.leaves(0)
	var away := camera.origin - head
	var far := away.length()
	if far > 0.3 and far <= ForetView.EFFACE_RECUL_MAX and GreatShape.ray(leaves, place, head, away / far) < far + 0.4:
		return true
	return GreatShape.ray(leaves, place, camera.origin, -camera.basis.z.normalized()) < ForetView.EFFACE_DEVANT


## L'eau frémit quand elle s'éveille : au début, avant que la tête sorte, puis plus rien.
static func stir_of(awake: float) -> float:
	return smoothstep(0.02, 0.20, awake) * (1.0 - smoothstep(0.45, 0.85, awake))


## Un battement de paupières, lent, toutes les sept secondes environ.
static func _blink(t: float) -> float:
	var k := fposmod(t, 7.3)
	return 1.0 - 0.95 * smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.30, 0.62, k))


## Ceux qui sont là, le plus proche d'elle d'abord.
func _people(at: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var all := [me]
	if field != null:
		all.append_array(field.others.values())
	for p: Node3D in all:
		if is_instance_valid(p) and p.global_position.distance_to(at) < LOOK_AT:
			out.append(p.global_position)
	out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	return out


func _keep_look(m: TurtleMoment, people: Array[Vector3], delta: float) -> void:
	var to := look_to(m.place, people, _look.x)
	var some := to.is_finite()
	var ease_ := minf(delta * LOOK_SPEED, 1.0)
	_look = _look.lerp(to if some else Vector2.ZERO, ease_)
	_high = lerpf(_high, (1.0 if some else 0.0) * (1.0 - 0.7 * m.swim), ease_)


## Lacet et tangage de sa tête vers le premier de `people` que son cou peut suivre ; INF si
## personne. Qui est sur son dos est derrière elle : elle tourne la tête tant qu'elle peut, de
## son côté, et le garde du même œil (`now` : son lacet) tant qu'il va et vient au milieu.
static func look_to(place: Transform3D, people: Array[Vector3], now := 0.0) -> Vector2:
	for p in people:
		var local := place.affine_inverse() * p
		var to := local - Vector3(0, 2.6, -8.6)
		var yaw := atan2(-to.x, -to.z)
		var carried := GreatShape.carries(GreatShape.turtle(0), local, INF)
		if carried and absf(to.x) < LOOK_OVER and now != 0.0:
			yaw = absf(yaw) * signf(now)
		if carried or absf(yaw) < PI * 0.80:
			return Vector2(clampf(yaw, -LOOK_MOST, LOOK_MOST), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.45, 0.35))
	return Vector2(INF, INF)


## Ses petits : leur place (TurtleBrood), moins ce dont ils s'écartent de qui arrive, à leur
## allure ; jamais l'un dans l'autre, ni dans elle.
func _keep_brood(m: TurtleMoment, people: Array[Vector3], delta: float, jumped: bool) -> void:
	var want := TurtleBrood.places(m)
	var shy: Array = people.map(func(p: Vector3) -> Vector3: return Vector3(p.x, p.z, 0.0))
	for raft: Variant in rafts.values(): # l'un d'eux peut être parti
		if is_instance_valid(raft):
			shy.append(Vector3(raft.global_position.x, raft.global_position.z, RAFT_WIDE))
	var now: Array[Transform3D] = []
	for i in 3:
		var size := TurtleBrood.SIZES[i]
		var off := Vector3.ZERO
		for q: Vector3 in shy: # (x, z, rayon)
			var away := Vector3(want[i].origin.x - q.x, 0, want[i].origin.z - q.y)
			var need := 6.4 * size + q.z + SHY
			if away.length() < need:
				off += (away.normalized() if away.length() > 0.05 else m.place.basis.x) * (need - away.length())
		_aside[i] = _aside[i].lerp(off.limit_length(5.0), minf(delta * 1.4, 1.0)) if not jumped else off.limit_length(5.0)
		var to := Transform3D(want[i].basis.orthonormalized(), want[i].origin + _aside[i])
		if not jumped and brood.size() == 3 and brood[i].origin.distance_to(to.origin) < 40.0:
			var from := brood[i]
			var yaw := from.basis.get_euler().y
			var step := (to.origin - from.origin).limit_length(HURRY * delta)
			var gap := clampf(angle_difference(yaw, to.basis.get_euler().y), -TURN * delta, TURN * delta)
			to = Transform3D(Basis(Vector3.UP, yaw + gap), from.origin + step)
		now.append(to)
	TurtleBrood.part(now, m.place)
	for i in 3:
		now[i].origin.y = m.place.origin.y
		now[i].basis = now[i].basis.scaled(Vector3.ONE * TurtleBrood.SIZES[i])
	brood = now
