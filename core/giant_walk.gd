class_name GiantWalk
extends RefCounted
## La marche du géant de mousse : des coins de cellules d'arbres l'un après l'autre, un pied
## sur chacun, un pas par WS.GREAT_GIANT_STEP secondes. Pendant le pas `i`, un pied tient au
## point `i`, l'autre va de `i - 1` à `i + 1` en passant derrière lui, du côté libre. Envoyée
## une fois ; chaque machine en tire la même place à la même seconde de `great_clock`.
## Fonction pure : ni nœud, ni aléa, ni heure du monde.

## Ce qu'un pas garde de lourd : 0, il avance d'un trait ; 1, il s'arrête entre deux pas.
const HEAVY := 0.5
## Le pied quitte le sol et le retrouve à ces parts du pas ; de combien il s'écarte du
## milieu de la ligne, posé, entre deux arbres, puis en passant l'autre ; sa hauteur alors.
const LIFT := 0.10
const LAND := 0.88
const SIDE := 0.32
const NARROW := 0.10
const PASS := 1.15
const HIGH := 1.7
## Le pied qu'il garde en l'air (`lifts`) : il ralentit à cette part du pas et tient à la
## moitié. Secondes pour se pencher, pour se redresser, pour s'asseoir ou se relever.
const SLOWS := 0.35
const EASES := 1.0 - 2.0 * SLOWS # part du pas qu'il lui faut pour ralentir jusqu'à tenir
const TURNS := 0.2 # la même, quand il se ravise
const LATE := 0.6 # part du pas jusqu'où il peut le reprendre : après, son pied descend déjà
const EARLY := 0.25 # part du pas jusqu'où changer le pas suivant ne se voit pas
const BOW := 4.4
const SIT := 9.0

## Où se posent les pieds (sol montré), pair : le gauche.
var points := PackedVector3Array()
var start := 0.0
## Rang d'un pas (1 au premier) -> secondes qu'il attend avant de le faire, les deux pieds
## posés, penché vers qui l'attend. Le dernier pas fait, il s'assied ; au rang d'après, il
## attend d'abord debout : on lui a fermé le passage, il en cherche un autre.
var halts := {}
## Rang d'un pas -> secondes qu'il y garde le pied en l'air (quelqu'un est dessous).
var lifts := {}
## Rang d'un pas qu'il reprend avant de le faire -> (part où il se ravise, part qu'il lui faut
## pour ralentir, secondes tenues le pied en l'air) : il repose son pied d'où il vient, puis
## s'arrête là (`halts`), et le fait ensuite d'un trait.
var backs := {}
## Rang du pas avant lequel il se relève : il part assis de la nuit d'avant. 0 : debout.
var rises := 0

var duration := 0.0


## L'instant où il en est : le pas, ce qui en est fait (0 à 1), et depuis quand il attend.
class Moment:
	var step := 1
	var t := 0.0
	var waiting := -1.0 # secondes ; -1 : il marche
	var back := -1.0 # il reprend ce pas : 0 tant qu'il avance encore, 1 revenu ; -1 : non
	var wait_left := 0.0
	var over := false


static func make(p_points: PackedVector3Array, p_start: float, p_halts := {}, p_lifts := {}, p_rises := 0, p_backs := {}) -> GiantWalk:
	var w := GiantWalk.new()
	w.points = p_points
	w.start = p_start
	w.halts = p_halts
	w.lifts = p_lifts
	w.rises = p_rises
	w.backs = p_backs
	w.count()
	return w


## Refait la durée, après un changement de ses arrêts ou de son chemin.
func count() -> void:
	duration = 0.0
	for i in range(1, steps() + 1):
		duration += _back_time(i) + float(halts.get(i, 0.0)) + _step_time(i)
	duration += float(halts.get(steps() + 1, 0.0))


## L'heure où il fait son pas `i`, ce qu'il attend avant de le faire compris.
func begins(i: int) -> float:
	var out := start + _back_time(i) + float(halts.get(i, 0.0))
	for k in range(1, i):
		out += _back_time(k) + float(halts.get(k, 0.0)) + _step_time(k)
	return out


func _step_time(i: int) -> float:
	return WS.GREAT_GIANT_STEP * (1.0 if not lifts.has(i) else 1.0 + EASES) + float(lifts.get(i, 0.0))


## Le pas `i` commencé puis repris ; 0 s'il ne se ravise pas.
func _back_time(i: int) -> float:
	var b: Vector3 = backs.get(i, Vector3.ZERO)
	return 2.0 * WS.GREAT_GIANT_STEP * (b.x + b.y) + b.z


## Sa part du pas `t` secondes après l'avoir commencé : il ralentit, tient, revient par où il
## est venu.
func _taken_back(m: Moment, i: int, t: float) -> void:
	var b: Vector3 = backs[i]
	var left := _back_time(i) - t
	var k := minf(t, left) / WS.GREAT_GIANT_STEP
	var x := clampf((k - b.x) / b.y, 0.0, 1.0)
	m.t = k if k <= b.x else b.x + b.y * (x - x * x * 0.5)
	m.back = 1.0 - m.t / (b.x + b.y * 0.5) if left < t else 0.0


## Part du pas `i` faite `t` secondes après son début : il ralentit, tient, repart, sans
## à-coup.
func _part(i: int, t: float) -> float:
	var k := t / WS.GREAT_GIANT_STEP
	if not lifts.has(i) or k <= SLOWS:
		return minf(k, 1.0)
	var x := (k - SLOWS) / EASES
	if x < 1.0:
		return SLOWS + EASES * (x - x * x * 0.5)
	x -= 1.0 + float(lifts[i]) / WS.GREAT_GIANT_STEP / EASES
	if x < 0.0:
		return 0.5
	return 0.5 + EASES * x * x * 0.5 if x < 1.0 else minf(0.5 + EASES * (x - 0.5), 1.0)


func steps() -> int:
	return maxi(points.size() - 2, 0)


func moment(clock: float) -> Moment:
	var m := Moment.new()
	var t := clock - start
	for i in range(1, steps() + 1):
		var gone := _back_time(i)
		if gone > 0.0 and t < gone:
			m.step = i
			_taken_back(m, i, maxf(t, 0.0))
			return m
		t -= gone
		var held: float = halts.get(i, 0.0)
		if t < held:
			m.step = i
			m.waiting = maxf(t, 0.0)
			m.wait_left = held - t
			return m
		t -= held
		if t < _step_time(i):
			m.step = i
			m.t = _part(i, maxf(t, 0.0))
			return m
		t -= _step_time(i)
	var last: float = halts.get(steps() + 1, 0.0)
	if t < last:
		m.step = steps() + 1
		m.waiting = maxf(t, 0.0)
		m.wait_left = last - t
		return m
	t -= last
	m.step = maxi(steps(), 1)
	m.t = 1.0
	m.waiting = t
	m.over = true
	return m


## 0 debout, 1 penché, les mains à hauteur d'homme.
func bow(m: Moment) -> float:
	if m.waiting < 0.0 or m.over or m.step == rises or m.step > steps():
		return 0.0
	return smoothstep(0.6, BOW, m.waiting) * smoothstep(0.0, BOW, m.wait_left)


## 0 debout, 1 assis.
func seat(m: Moment) -> float:
	if m.over:
		return smoothstep(0.0, SIT, m.waiting)
	if rises > 0 and m.step <= rises and (m.step < rises or m.waiting >= 0.0):
		return smoothstep(0.0, SIT, m.wait_left) if m.step == rises else 1.0
	return 0.0


func is_over(clock: float) -> bool:
	return clock - start >= duration


## Part du chemin du corps faite dans ce pas : plus lente au moment où le poids se pose, et
## nulle à côté d'un arrêt.
func progress(m: Moment) -> float:
	var from := 1.0 if m.step == 1 or halts.has(m.step) else HEAVY
	if m.back >= 0.0 and m.step > 1: # parti sans savoir qu'il reviendrait
		from = lerpf(HEAVY, 1.0, m.back)
	var to := 1.0 if m.step >= steps() or halts.has(m.step + 1) else HEAVY
	return m.t - lerpf(from, to, smoothstep(0.0, 1.0, m.t)) * sin(TAU * m.t) / TAU


func _way(j: int) -> Vector3:
	var a := points[maxi(j - 1, 0)]
	var b := points[mini(j + 1, points.size() - 1)]
	return Vector3(b.x - a.x, 0, b.z - a.z).normalized()


## Direction de la ligne qui arrive au point `j`.
func _along(j: int) -> Vector3:
	var a := points[clampi(j - 1, 0, points.size() - 2)]
	var b := points[clampi(j, 1, points.size() - 1)]
	return Vector3(b.x - a.x, 0, b.z - a.z).normalized()


## Vers la droite pour le pied droit, vers la gauche pour l'autre.
func outward(j: int) -> Vector3:
	return _way(j).cross(Vector3.UP) * (1.0 if j % 2 == 1 else -1.0)


## Là où se pose le pied du point `j`.
func spot(j: int) -> Vector3:
	return points[j] + outward(j) * SIDE


## Cap (0 vers -z) du pied posé au point `j`.
func spot_yaw(j: int) -> float:
	var w := _way(j)
	return atan2(-w.x, -w.z)


## Les deux pieds : [{"pos", "yaw", "air" (0 posé à 1 au plus haut), "t" (part du vol)}],
## le gauche d'abord.
func feet(m: Moment) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{}, {}]
	var i := mini(m.step, points.size() - 1)
	out[i % 2] = {"pos": spot(i), "yaw": spot_yaw(i), "air": 0.0, "t": 0.0}
	var from := spot(maxi(i - 1, 0))
	var next := mini(i + 1, points.size() - 1)
	var to := spot(next)
	var k := clampf((m.t - LIFT) / (LAND - LIFT), 0.0, 1.0)
	# D'une ligne à l'autre par le coin, où il y a de la place ; en tournant, il s'y attarde.
	var corner := absf(_along(i).angle_to(_along(next))) / PI
	var u := lerpf(smoothstep(0.0, 1.0, k), 0.5 * (smoothstep(0.0, 0.5, k) + smoothstep(0.5, 1.0, k)), minf(corner * 2.4, 1.0))
	var line := i if u < 0.5 else next
	var part := u * 2.0 if u < 0.5 else u * 2.0 - 1.0
	var pos := points[maxi(line - 1, 0)].lerp(points[line], part)
	var by := points[i] - outward(i) * lerpf(PASS, 0.7, minf(corner * 2.0, 1.0)) # de l'autre côté de la jambe qui tient
	var ahead := smoothstep(0.45, 1.0, part) if u < 0.5 else 1.0 - smoothstep(0.0, 0.55, part)
	var ends := 1.0 - smoothstep(0.0, 0.4, part) if u < 0.5 else smoothstep(0.6, 1.0, part)
	pos = (pos + (_along(line).cross(Vector3.UP) * (1.0 if (i + 1) % 2 == 1 else -1.0)) * NARROW).lerp(by, ahead)
	pos = pos.lerp(from if u < 0.5 else to, ends)
	var air := sin(PI * pow(k, 0.85))
	pos.y = lerpf(from.y, to.y, smoothstep(0.1, 0.75, k)) + air * HIGH
	pos.y = maxf(pos.y, lerpf(from.y if k < 0.5 else to.y, by.y + 0.9, clampf(minf(k, 1.0 - k) * 2.6, 0.0, 1.0)))
	out[(i + 1) % 2] = {"pos": pos, "yaw": lerp_angle(spot_yaw(maxi(i - 1, 0)), spot_yaw(next), smoothstep(0.2, 0.9, k)),
		"air": air, "t": k}
	return out


## Milieu du corps, à hauteur du sol sous ses pieds, et cap.
func body(m: Moment) -> Transform3D:
	var i := mini(m.step, points.size() - 1)
	var a := points[maxi(i - 1, 0)]
	var b := points[i]
	var c := points[mini(i + 1, points.size() - 1)]
	var u := progress(m)
	var from := (a + b) * 0.5
	var to := (b + c) * 0.5
	var pos := from.lerp(b, u).lerp(b.lerp(to, u), u)
	var way := (b - from).lerp(to - b, u)
	return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), pos)


## La même, arrêté avant son pas `i` : là où il se penche.
func halted(i: int) -> Transform3D:
	var m := Moment.new()
	m.step = i
	return body(m)


func to_network() -> Dictionary:
	return {"points": points, "start": start, "halts": halts, "lifts": lifts, "backs": backs, "rises": rises}


## Marche reçue, ou null si elle ne se lit pas.
static func from_network(v: Variant) -> GiantWalk:
	if not v is Dictionary or not v.get("points") is PackedVector3Array or not v.get("halts", {}) is Dictionary:
		return null
	var pts: PackedVector3Array = v["points"]
	var from: Variant = v.get("start")
	if pts.size() < 3 or pts.size() > WS.GREAT_ROUTE_POINTS_MAX or not (from is float or from is int) or not is_finite(from):
		return null
	for i in pts.size():
		if not pts[i].is_finite() or i > 0 and pts[i].distance_to(pts[i - 1]) < 0.5:
			return null
	var held: Variant = _seconds(v.get("halts", {}))
	var up: Variant = _seconds(v.get("lifts", {}))
	var again: Variant = v.get("backs", {})
	var rise: Variant = v.get("rises", 0)
	if held == null or up == null or not rise is int or not again is Dictionary:
		return null
	for k: Variant in again:
		var b: Variant = again[k]
		if not k is int or not b is Vector3 or not b.is_finite() or b.x < 0.0 or b.y <= 0.0 or b.z < 0.0 or b.x + b.y * 0.5 >= LAND:
			return null
	return make(pts, float(from), held, up, rise, again)


static func _seconds(v: Variant) -> Variant:
	if not v is Dictionary:
		return null
	var out := {}
	for k: Variant in v:
		var s: Variant = v[k]
		if not k is int or not (s is float or s is int) or not is_finite(s) or s < 0.0:
			return null
		out[k] = float(s)
	return out
