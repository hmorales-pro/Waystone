class_name GiantPose
extends RefCounted
## Les os du géant de mousse à un instant, dans le repère de son corps (GiantWalk.body :
## l'origine au sol, l'avant vers -z). Il marche les mains jointes devant lui ; `bow` les
## descend à hauteur d'homme. Ses pieds sont donnés, le reste en suit. Pur.

enum {PELVIS, CHEST, HEAD, THIGH, SHIN, FOOT, THIGH_R, SHIN_R, FOOT_R, ARM, FORE, HAND, ARM_R, FORE_R, HAND_R, BONES}

const HIP := 9.3
const LEG_UP := 4.65
const LEG_LOW := 4.5
const ANKLE := 0.7
const ARM_UP := 3.7
const ARM_LOW := 3.5
## Dans le repère du bassin, puis du buste.
const HIP_JOINT := Vector3(0.80, -0.2, 0.25)
const SHOULDER := Vector3(2.0, 1.45, -0.95)
const NECK := Vector3(0, 0.95, -2.0)
const TURN := 0.7 # part de son regard que prend son buste, penché

var feet: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(-1, 0, 0)), Transform3D(Basis.IDENTITY, Vector3(1, 0, 0))]
var hips := Vector3(0, HIP, 0)
var pelvis := Vector3.ZERO # angles (x, y, z)
var chest := Vector3.ZERO
var head := Vector3.ZERO
## Poignets, dans le repère du corps, et ce que leurs doigts se tournent l'un vers l'autre.
var wrists: Array[Vector3] = [Vector3(-2.9, HIP - 4.6, -1.0), Vector3(2.9, HIP - 4.6, -1.0)]
var cupped := 0.0
var cup_tilt := 0.0
var cup_yaw := 0.0
var bent := 0.0 # penché, ses genoux s'écartent : on voit son visage entre eux


## Pose de fabrication (GiantMesh) : debout, les bras le long du corps.
static func rest() -> GiantPose:
	return GiantPose.new()


## `bow` : 0 il marche, 1 il se penche ; `clock` : pour son souffle ; `look` : lacet et
## tangage de la tête. Penché, son buste et ses mains prennent une part du lacet, TURN.
static func walking(walk: GiantWalk, m: GiantWalk.Moment, clock: float, bow := 0.0, look := Vector2.ZERO) -> GiantPose:
	var p := GiantPose.new()
	var body := walk.body(m)
	var into := body.affine_inverse()
	var side := 1.0 if m.step % 2 == 1 else -1.0 # du côté du pied qui tient
	var t := m.t
	var pass_ := sin(PI * t)
	var turn := cos(PI * t)
	var breath := sin(clock * 0.9) * (1.0 if m.waiting >= 0.0 else 0.4)
	var two := walk.feet(m)
	for f in 2:
		var air: float = two[f]["air"]
		var k: float = two[f]["t"]
		# Le talon part d'abord, les orteils arrivent les derniers.
		var pitch := -0.55 * smoothstep(0.0, 0.18, k) * (1.0 - smoothstep(0.35, 0.75, k)) + 0.28 * smoothstep(0.6, 0.85, k) * (1.0 - smoothstep(0.9, 1.0, k))
		var spread := -0.12 if f == 1 else 0.12
		var at := Transform3D(Basis(Vector3.UP, two[f]["yaw"] + spread) * Basis(Vector3.RIGHT, pitch), two[f]["pos"] + Vector3.UP * air * 0.1)
		p.feet[f] = into * at
	# Le poids passe d'une jambe à l'autre : il monte en passant, se tasse en se posant.
	var settle := cos(TAU * (t - 0.04))
	p.hips = Vector3(side * 0.28 * pass_, HIP - 0.12 - 0.30 * settle + breath * 0.05, 0.15 * cos(TAU * t))
	p.hips.y = lerpf(p.hips.y, 5.9 + breath * 0.05, bow)
	p.hips.z += 0.7 * bow
	for f in 2: # jamais plus haut que ses jambes ne l'y portent
		var joint := Vector2(p.hips.x + HIP_JOINT.x * (f * 2 - 1) - p.feet[f].origin.x, p.hips.z + HIP_JOINT.z - p.feet[f].origin.z)
		var most := p.feet[f].origin.y + ANKLE - HIP_JOINT.y + sqrt(maxf(pow(LEG_UP + LEG_LOW - 0.12, 2) - joint.length_squared(), 1.0))
		p.hips.y = minf(p.hips.y, most)
	var twist := look.x * bow * TURN
	p.pelvis = Vector3(-0.10 * bow, side * 0.17 * turn + twist * 0.4, -side * 0.055 * pass_)
	p.chest = Vector3(-0.05 - 0.05 * settle - 0.42 * bow + breath * 0.012, -side * 0.15 * cos(PI * (t - 0.05)) + twist, side * 0.075 * sin(PI * (t - 0.08)))
	p.head = Vector3(0.05 * cos(TAU * (t - 0.16)) + 0.62 * bow + look.y, look.x - twist + side * 0.05 * turn, -side * 0.05 * pass_)
	# Les mains portent les lucioles : elles suivent avec un peu de retard, sans rien renverser.
	var y := p.hips.y - 0.95 + 0.16 * cos(TAU * (t - 0.18))
	var hold := Vector3(side * 0.30 * sin(PI * (t - 0.1)), y, -4.3 + 0.12 * sin(TAU * t))
	hold = hold.lerp(Vector3(0, 1.75 + breath * 0.05, -5.0), bow)
	var around := Vector3(p.hips.x, 0, p.hips.z) # ses bras tournent avec son buste
	p.bent = bow
	p.cupped = 1.0
	p.cup_tilt = 0.10 - 0.05 * bow
	for f in 2:
		p.wrists[f] = around + (hold + Vector3((f * 2 - 1) * (1.16 + 0.12 * bow), 0, 0.55) - around).rotated(Vector3.UP, twist)
	p.cup_yaw = twist
	return p


## Comme il est à cet instant : debout, penché, ou assis (`GiantWalk.seat`).
static func living(walk: GiantWalk, m: GiantWalk.Moment, clock: float, look := Vector2.ZERO) -> GiantPose:
	var p := walking(walk, m, clock, walk.bow(m), look)
	var seat := walk.seat(m)
	if seat <= 0.0:
		return p
	var breath := sin(clock * 0.5)
	p.hips = p.hips.lerp(Vector3(0, 2.0 + breath * 0.03, 1.1), seat)
	p.pelvis = p.pelvis.lerp(Vector3(-0.15, 0, 0), seat)
	p.chest = p.chest.lerp(Vector3(-0.35 + breath * 0.01, 0, 0), seat)
	p.head = p.head.lerp(Vector3(-0.15, 0, 0), seat)
	for f in 2: # les bras autour des genoux
		p.wrists[f] = p.wrists[f].lerp(Vector3((f * 2 - 1) * 0.95, 1.7, -3.4), seat)
	return p


## Repères des os.
func bones() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	out.resize(BONES)
	var hip := Transform3D(Basis.from_euler(pelvis), hips)
	var up := Transform3D(hip.basis.orthonormalized() * Basis.from_euler(chest - Vector3(0, pelvis.y, pelvis.z)), hip * Vector3(0, 0.6, 0.2))
	out[PELVIS] = hip
	out[CHEST] = up
	out[HEAD] = Transform3D(up.basis * Basis.from_euler(head), up * NECK)
	for f in 2:
		var s := f * 2.0 - 1.0
		var joint := hip * (HIP_JOINT * Vector3(s, 1, 1))
		var ankle := feet[f] * Vector3(0, ANKLE, 0)
		var ahead := -feet[f].basis.z
		ahead = (Vector3(ahead.x, 0, ahead.z).normalized() * 0.25 - hip.basis.z).normalized() + hip.basis.x * s * lerpf(0.06, 0.8, bent)
		_limb(out, THIGH + f * 3, joint, ankle, LEG_UP, LEG_LOW, ahead)
		out[FOOT + f * 3] = feet[f]
		var shoulder := up * (SHOULDER * Vector3(s, 1, 1))
		_limb(out, ARM + f * 3, shoulder, wrists[f], ARM_UP, ARM_LOW, Vector3(s * 1.2, -0.45, -0.1), true)
		out[HAND + f * 3] = Transform3D(Basis(Vector3.UP, s * 0.98 * cupped + cup_yaw) * Basis(Vector3.RIGHT, cup_tilt), wrists[f])
	return out


## Son corps en quelques formes simples, pour la caméra : [d'où, jusqu'où, rayon], dans son repère.
func volumes() -> Array[Array]:
	var b := bones()
	var chest_at := b[CHEST]
	var out: Array[Array] = [[b[PELVIS] * Vector3(0, -0.2, 0), chest_at * Vector3(0, 0.7, -0.3), 1.9],
		[chest_at * Vector3(-0.9, 1.0, -0.6), chest_at * Vector3(0.9, 1.0, -0.6), 1.8], [b[HEAD] * Vector3(0, 0.05, -0.35), b[HEAD] * Vector3(0, 0.05, -0.35), 1.4]]
	for f in 2:
		out.append([b[THIGH + f * 3].origin, b[SHIN + f * 3].origin, 0.95])
		out.append([b[SHIN + f * 3].origin, b[FOOT + f * 3] * Vector3(0, 0.45, 0), 0.75])
		out.append([b[ARM + f * 3].origin, b[FORE + f * 3].origin, 0.95])
		out.append([b[FORE + f * 3].origin, b[HAND + f * 3] * Vector3(0, 0, -0.5), 0.6])
	return out


## De `p` au plus proche de ces formes ; négatif : dedans.
static func gap(shapes: Array[Array], p: Vector3) -> float:
	var least := INF
	for v in shapes:
		least = minf(least, p.distance_to(Geometry3D.get_closest_point_to_segment(p, v[0], v[1])) - float(v[2]))
	return least


## Où le rayon entre dans ces formes, INF s'il n'y entre pas, ou s'il en part.
static func ray(shapes: Array[Array], from: Vector3, dir: Vector3, length: float) -> float:
	if gap(shapes, from) <= 0.0:
		return INF
	var along := 0.0
	while along <= length:
		var free := gap(shapes, from + dir * along)
		if free < 0.02:
			return along
		along += free
	return INF


## Entre les deux mains : là où se tiennent les lucioles.
func cup() -> Vector3:
	return (wrists[0] + wrists[1]) * 0.5 + Vector3(0, 0.55, -0.6).rotated(Vector3.UP, cup_yaw)


## Deux os de `a` à `b`, pliés vers `pole` ; l'axe y de chacun remonte vers son départ, son
## axe -z regarde du côté du pli (+z pour un coude : `back`).
static func _limb(out: Array[Transform3D], first: int, a: Vector3, b: Vector3, one: float, two: float, pole: Vector3, back := false) -> void:
	var way := b - a
	var long := clampf(way.length(), absf(one - two) + 0.05, one + two - 0.02)
	var u := way.normalized()
	var n := (pole - u * pole.dot(u)).normalized()
	var along := (one * one - two * two + long * long) / (2.0 * long)
	var knee := a + u * along + n * sqrt(maxf(one * one - along * along, 0.0))
	var end := a + u * long
	var front := -n if back else n
	out[first] = Transform3D(_along(a - knee, front), a)
	out[first + 1] = Transform3D(_along(knee - end, front), knee)


static func _along(up: Vector3, front: Vector3) -> Basis:
	var y := up.normalized()
	var z := -(front - y * front.dot(y)).normalized()
	return Basis(y.cross(z), y, z)
