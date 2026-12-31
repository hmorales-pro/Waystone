class_name TurtlePose
extends RefCounted
## Les os d'une tortue (la mère, ou un petit) à un instant, dans le repère de son corps
## (TurtleMoment.place). Son corps ne bouge pas : on marche dessus. La tête, le cou et les
## nageoires font tout ce qu'elle dit. Pur ; un petit se compte à la taille de sa mère,
## l'échelle vient après (TurtleBrood).

enum {BODY, NECK, NAPE, HEAD, FIN, TIP, FIN_R, TIP_R, REAR, REAR_R, BONES}

const NECK_AT := Vector3(0, -0.40, -5.2)
const NECK_LONG := 1.9 # deux fois : la nuque suit le cou
const FIN_AT := Vector3(4.5, 0.76, -2.3)
const TIP_AT := Vector3(8.6, 0.76, -2.3)
const REAR_AT := Vector3(3.3, -0.85, 5.3)
const TUCK := 6.7 # ce dont la tête rentre
const STROKE := 4.6 # blocs qu'elle avance d'un battement au suivant
const QUAY_UP := 0.55 # part du geste où sa nageoire finit de se lever
const QUAY_WIDE := 0.45 # … et où elle commence à s'ouvrir

var out := 1.0 # la tête et les nageoires, de rentrées à sorties
var swim := 0.0
var beat := 0.0 # tours de battement
var high := 0.0 # la tête levée, pour regarder
var look := Vector2.ZERO # lacet, tangage
var side := 0
var quay := 0.0
var idle := 0.0 # secondes : ce qui bouge encore à l'arrêt
var head_size := 1.0
var tuck := 0.0 # nageoires ramenées contre soi, sans dormir


## Pose de fabrication (TurtleMesh) : le cou droit devant, les nageoires en quai.
static func rest() -> Array[Transform3D]:
	var b: Array[Transform3D] = []
	b.resize(BONES)
	b[BODY] = Transform3D.IDENTITY
	b[NECK] = Transform3D(Basis(), NECK_AT)
	b[NAPE] = Transform3D(Basis(), NECK_AT + Vector3(0, 0, -NECK_LONG))
	b[HEAD] = Transform3D(Basis(), NECK_AT + Vector3(0, 0, -NECK_LONG * 2.0))
	for f in 2:
		var s := Vector3(f * 2 - 1, 1, 1)
		b[FIN + f * 2] = Transform3D(Basis(), FIN_AT * s)
		b[TIP + f * 2] = Transform3D(Basis(), TIP_AT * s)
		b[REAR + f] = Transform3D(Basis(), REAR_AT * s)
	return b


func bones() -> Array[Transform3D]:
	var b := rest()
	# Le cou sort droit, sous l'eau, puis la tête monte.
	var slide := smoothstep(0.30, 0.72, out)
	var rise := smoothstep(0.60, 1.0, out)
	var breath := sin(idle * 0.55)
	var up := rise * (lerpf(0.52, 0.40, swim) + 0.26 * high + 0.02 * breath + 0.03 * swim * sin(TAU * beat - 0.8))
	var nape := rise * (lerpf(0.42, 0.30, swim) + 0.10 * high)
	var turn := look.x * rise
	var at := NECK_AT + Vector3(0, -0.25 * (1.0 - rise), TUCK * (1.0 - slide))
	var one := Basis(Vector3.UP, turn * 0.34) * Basis(Vector3.RIGHT, up)
	var two := one * Basis(Vector3.UP, turn * 0.30) * Basis(Vector3.RIGHT, nape)
	b[NECK] = Transform3D(one, at)
	b[NAPE] = b[NECK] * Transform3D(Basis.IDENTITY, Vector3(0, 0, -NECK_LONG))
	b[NAPE].basis = two
	var top := b[NAPE] * Vector3(0, 0, -NECK_LONG)
	var level := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, look.y * rise + 0.05 * rise) * Basis(Vector3.BACK, -turn * 0.12)
	b[HEAD] = Transform3D(level.scaled(Vector3.ONE * head_size), top)
	for f in 2:
		_fin(b, f)
	return b


## Un bras tourné de `q`, du côté `s`, ramené à plat pour `up` et en travers d'elle pour `wide`.
static func _unfold(q: Quaternion, s: float, up: float, wide: float) -> Basis:
	var arm := q * Vector3(s, 0, 0)
	var yaw := Vector2(s, 0).angle_to(Vector2(arm.x, -arm.z))
	var tilt := Quaternion(Vector3.UP, -yaw) * q
	return Basis(Vector3.UP, yaw * (1.0 - wide)) * Basis(tilt.slerp(Quaternion.IDENTITY, up))


func _fin(b: Array[Transform3D], f: int) -> void:
	var s := f * 2.0 - 1.0
	var spread := smoothstep(0.45, 1.0, out) * (1.0 - tuck)
	var t := TAU * beat
	# Elle vole dans l'eau : la rame descend en poussant vers l'arrière, remonte à plat.
	var back := lerpf(0.50 + 0.05 * sin(idle * 0.5 + f), 0.66 - 0.42 * cos(t), swim)
	var down := lerpf(0.14 + 0.04 * sin(idle * 0.7 + f * 1.4), 0.33 + 0.25 * sin(t), swim)
	var pitch := lerpf(0.0, 0.42 * sin(t), swim)
	var lag := lerpf(0.10, 0.24 + 0.22 * sin(t - 0.9), swim)
	var at := FIN_AT * Vector3(s, 1, 1) + Vector3(0, -1.21, 0)
	var open := Basis(Vector3.UP, -s * back) * Basis(Vector3.BACK, -s * down) * Basis(Vector3.RIGHT, pitch)
	# Rentrées : couchées sous le dos, on ne les voit plus.
	var shut := Basis(Vector3.UP, -s * 1.62) * Basis(Vector3.BACK, -s * 0.05)
	var in_at := Vector3(s * 2.55, -0.95, -2.2)
	if tuck > 0.0: # un petit au repos : ramenées le long de lui
		in_at = in_at.lerp(Vector3(s * 4.4, -0.30, -2.2), tuck)
		shut = Basis(Vector3.UP, -s * lerpf(1.62, 1.15, tuck))
	const SMALL := 0.80 # elle ne l'étend tout à fait qu'en quai
	var q := shut.get_rotation_quaternion().slerp(open.get_rotation_quaternion(), spread)
	var fin := Transform3D(Basis(q).scaled(Vector3.ONE * SMALL), in_at.lerp(at, spread))
	var bend := Basis(Vector3.UP, -s * lag * spread) * Basis(Vector3.BACK, -s * lag * 0.6 * spread)
	if signf(side) == s and quay > 0.0:
		# En quai : elle se lève d'abord, puis s'ouvre et s'étend. Droit au but, son bout
		# passerait au travers du radeau arrêté contre elle.
		var up := smoothstep(0.0, QUAY_UP, quay)
		var wide := smoothstep(QUAY_WIDE, 1.0, quay)
		var flat := FIN_AT * Vector3(s, 1, 1)
		var at_ := Vector3(lerpf(fin.origin.x, flat.x, wide), lerpf(fin.origin.y, flat.y, up), lerpf(fin.origin.z, flat.z, wide))
		fin = Transform3D(_unfold(q, s, up, wide).scaled(Vector3.ONE * lerpf(SMALL, 1.0, wide)), at_)
		bend = _unfold(bend.get_rotation_quaternion(), s, up, wide)
	b[FIN + f * 2] = fin
	b[TIP + f * 2] = fin * Transform3D(bend, (TIP_AT - FIN_AT) * Vector3(s, 1, 1))
	var kick := swim * 0.22 * sin(t + 1.2 + f * PI) + 0.05 * sin(idle * 0.6 + f)
	b[REAR + f] = Transform3D(Basis(Vector3.UP, s * kick) * Basis(Vector3.BACK, -s * 0.12),
		REAR_AT * Vector3(s, 1, 1) + Vector3(-s * 1.6, 0.25, -2.4) * (1.0 - smoothstep(0.45, 1.0, out)))
