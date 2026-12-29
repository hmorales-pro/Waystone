class_name DragonWaking
extends RefCounted
## Le réveil du dragon, joué une fois par monde (docs/plan_creatures.md §3.1) : où il est à
## chaque seconde de l'horloge des créatures, et où en est la scène. Le serveur la compose
## (`compose`) et l'envoie ; chaque machine en tire la même place. Pur.
##
## 0 : rien (on lit le fragment). STIR : il remue. RISE : il est en l'air, encore endormi,
## et s'en vient. `landed()` : il se pose en vue. Il n'ouvre les yeux que lorsqu'on le
## regarde (`opened`, donné par le serveur) : ce moment ne se rate pas. Puis il s'en va
## faire un tour, et rentre.

const STIR := 10.0
const RISE := 18.0
const GAZE := 12.0
const SPEED := 12.3
const FLY_LEAST := 9.0
const FLY_MOST := 22.0
const SETTLE := 4.5
## Personne pour le voir : il repart au bout de ces secondes, sans avoir ouvert les yeux.
const MISSED := 2.0
## Écart (radians) entre son arrivée et le cap où il se pose.
const SIDEWAYS := 1.6
const STEPS := 14 # points de la courbe entre deux points donnés

var start := 0.0
var nest := Vector3.ZERO
var nest_yaw := 0.0
## Où il se pose, ou plane (`lands` faux) ; il y regarde vers `face`. Au nid même : il se
## lève sur place.
var stage := Vector3.ZERO
var lands := true
var face := 0.0
var way_in := PackedVector3Array()
var way_out := PackedVector3Array()
## Heure (horloge) où il ouvre les yeux ; INF : pas encore. `missed` : il ne les ouvre pas, il
## rentre, et l'on recommencera.
var opened := INF
var missed := false
## Ceux qu'il regarde, l'un après l'autre (peer_id).
var watch: Array[int] = []

var _in: Glide
var _out: Glide


## Une courbe suivie à vitesse douce : elle part de rien et finit à rien.
class Glide:
	var points := PackedVector3Array()
	var length := 0.0
	var duration := 0.0
	var _at := PackedFloat32Array()
	var _speed_up: float
	var _slow_down: float

	func _init(way: PackedVector3Array, up: float, down: float) -> void:
		_speed_up = up
		_slow_down = down
		for i in way.size() - 1:
			var a := way[maxi(i - 1, 0)]
			var d := way[mini(i + 2, way.size() - 1)]
			for k in STEPS:
				points.append(way[i].cubic_interpolate(way[i + 1], a, d, float(k) / STEPS))
		points.append(way[-1])
		_at.append(0.0)
		for i in range(1, points.size()):
			length += points[i].distance_to(points[i - 1])
			_at.append(length)

	## Part du chemin faite à la part `u` du temps.
	func eased(u: float) -> float:
		u = clampf(u, 0.0, 1.0)
		var full := 1.0 - (_speed_up + _slow_down) * 0.5
		if u < _speed_up:
			return u * u / (2.0 * _speed_up) / full
		if u > 1.0 - _slow_down:
			return 1.0 - (1.0 - u) * (1.0 - u) / (2.0 * _slow_down) / full
		return (u - _speed_up * 0.5) / full

	func at(t: float) -> Vector3:
		return along(eased(t / duration) * length)

	func along(d: float) -> Vector3:
		d = clampf(d, 0.0, length)
		var hi := clampi(_at.bsearch(d), 1, points.size() - 1)
		var step := _at[hi] - _at[hi - 1]
		return points[hi - 1].lerp(points[hi], (d - _at[hi - 1]) / step if step > 0.0 else 0.0)

	func way_at(t: float) -> Vector3:
		var d := eased(t / duration) * length
		return (along(d + 4.0) - along(d - 4.0)).normalized()


## `ground` : Callable(x, z) -> hauteur du sol, ou du dessus des arbres. `stone` : pied de
## la pierre ; `people` : le milieu de ceux vers qui il se tourne (sinon, vers elle).
static func compose(at: float, p_nest: Vector3, yaw: float, spot: Dictionary, stone: Vector3, ground: Callable, up := 0.0, people := Vector3.INF) -> DragonWaking:
	var w := DragonWaking.new()
	w.start = at
	w.nest = p_nest
	w.nest_yaw = yaw
	w.face = yaw
	w.stage = p_nest
	var over: float = maxf(up, WS.GREAT_WAKE_RISE)
	var top := p_nest + Vector3.UP * over
	if not spot.is_empty():
		w.stage = spot["pos"]
		w.lands = spot["lands"]
		var to := (people if people.is_finite() else stone) - w.stage
		w.face = atan2(-to.x, -to.z)
		var ahead := Vector3(-sin(w.face), 0, -cos(w.face))
		# Il arrive d'où il vient, sans demi-tour serré, et finit de tourner en se posant.
		var off := angle_difference(atan2(-ahead.x, -ahead.z), atan2(top.x - w.stage.x, top.z - w.stage.z))
		var before := w.stage - ahead.rotated(Vector3.UP, clampf(off, -SIDEWAYS, SIDEWAYS)) * 24.0 + Vector3.UP * 13.0
		var mid := (top + before) * 0.5 + Vector3.UP * 6.0
		w.way_in = _cleared(PackedVector3Array([top, mid, before, w.stage]), ground, 20.0)
	# Le tour : au-dessus de la vallée, autour de la pierre, puis chez lui ; de tous ceux
	# qui se peuvent, le plus rond.
	var middle := stone if not spot.is_empty() else p_nest
	var best := INF
	for turn: float in [-1.0, 1.0]:
		for lean: float in [-1.2, -0.5, 0.5, 1.2]:
			for count in range(3, 7):
				var way := _tour(w, middle, turn, lean, count)
				var bend := _sharpest(way)
				if bend < best:
					best = bend
					w.way_out = way
	w.way_out = _cleared(w.way_out, ground, 20.0)
	w._ready()
	return w


static func _tour(w: DragonWaking, middle: Vector3, turn: float, lean: float, count: int) -> PackedVector3Array:
	var side := Vector3(-sin(w.face), 0, -cos(w.face)).rotated(Vector3.UP, lean)
	var out := PackedVector3Array([w.stage, w.stage + side * 20.0 + Vector3.UP * 11.0])
	var from := atan2(out[1].z - middle.z, out[1].x - middle.x)
	for i in count:
		var a := from + turn * TAU * (i + 1) / 7.0
		out.append(middle + Vector3(cos(a) * WS.GREAT_WAKE_TOUR, 26.0, sin(a) * WS.GREAT_WAKE_TOUR))
	var back := out[-1] - w.nest
	back.y = 0.0
	out.append(w.nest + back.normalized() * 24.0 + Vector3.UP * 14.0)
	out.append(w.nest)
	return out


## Plus grand virage (radians) d'une courbe vue d'en haut, sur six blocs de chemin.
static func _sharpest(way: PackedVector3Array) -> float:
	var g := Glide.new(way, 0.1, 0.1)
	var out := 0.0
	var d := 6.0
	while d < g.length - 6.0:
		var a := g.along(d) - g.along(d - 6.0)
		var b := g.along(d + 6.0) - g.along(d)
		out = maxf(out, absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))))
		d += 3.0
	return out


## Relève les points d'une courbe qui passerait trop près du sol, sauf ses deux bouts.
static func _cleared(way: PackedVector3Array, ground: Callable, free_end: float) -> PackedVector3Array:
	for attempt in 10:
		var g := Glide.new(way, 0.1, 0.1)
		var raise := PackedFloat32Array()
		raise.resize(way.size())
		var good := true
		for i in g.points.size():
			var p := g.points[i]
			if p.distance_to(way[0]) < 12.0 or p.distance_to(way[-1]) < free_end:
				continue
			var low: float = ground.call(p.x, p.z) + WS.GREAT_WAKE_CLEAR - p.y
			if low > 0.0:
				good = false
				var k := i / STEPS
				if i % STEPS * 2 >= STEPS:
					k += 1
				k = clampi(k, 1, way.size() - 2)
				raise[k] = maxf(raise[k], low + 1.0)
		if good:
			break
		for i in way.size():
			way[i].y += raise[i]
	return way


func _ready() -> void:
	if way_in.size() > 1:
		_in = Glide.new(way_in, 0.22, 0.36)
		_in.duration = clampf(_in.length / SPEED, FLY_LEAST, FLY_MOST)
	_out = Glide.new(way_out, 0.10, 0.14)
	_out.duration = _out.length / SPEED


func to_network() -> Dictionary:
	return {"start": start, "nest": nest, "nest_yaw": nest_yaw, "stage": stage, "lands": lands, "face": face,
		"in": way_in, "out": way_out, "opened": opened if is_finite(opened) else -1.0, "missed": missed, "watch": watch}


## Scène reçue, ou null si elle ne se lit pas.
static func from_network(v: Variant) -> DragonWaking:
	if not v is Dictionary:
		return null
	var w := DragonWaking.new()
	for k: String in ["start", "nest_yaw", "face", "opened"]:
		if not v.get(k) is float or not is_finite(v[k]):
			return null
	for k: String in ["nest", "stage"]:
		if not v.get(k) is Vector3 or not (v[k] as Vector3).is_finite():
			return null
	for k: String in ["in", "out"]:
		if not v.get(k) is PackedVector3Array or v[k].size() > WS.GREAT_ROUTE_POINTS_MAX:
			return null
		for p: Vector3 in v[k]:
			if not p.is_finite():
				return null
	if v["out"].size() < 2 or not v.get("watch") is Array:
		return null
	w.start = v["start"]
	w.nest = v["nest"]
	w.nest_yaw = v["nest_yaw"]
	w.stage = v["stage"]
	w.lands = v.get("lands") == true
	w.face = v["face"]
	w.way_in = v["in"]
	w.way_out = v["out"]
	w.opened = v["opened"] if v["opened"] >= 0.0 else INF
	w.missed = v.get("missed") == true
	for id: Variant in v["watch"]:
		if id is int:
			w.watch.append(id)
	w._ready()
	if w._out.length <= 0.0 or w._in != null and w._in.length <= 0.0:
		return null
	return w


func flies_in() -> bool:
	return _in != null


## Secondes depuis le début où il touche le sol, ou s'arrête en l'air.
func landed() -> float:
	return RISE + (_in.duration if _in != null else 0.0)


func leaves() -> float:
	return opened - start + GAZE


func ends() -> float:
	return leaves() + _out.duration + 1.0


## Repère du corps à la seconde `clock`.
func transform_at(clock: float) -> Transform3D:
	var t := clock - start
	if t < RISE and _in != null:
		var k := smoothstep(STIR + 1.0, RISE, t)
		var way := _in.way_at(0.3)
		var yaw := lerp_angle(nest_yaw, atan2(-way.x, -way.z), smoothstep(RISE - 3.5, RISE, t))
		return Transform3D(Basis(Vector3.UP, yaw), nest.lerp(way_in[0], k))
	if t < landed() and _in != null:
		return _flown(_in, t - RISE, 0.0, 0.0, face, 3.0)
	if t < leaves():
		return Transform3D(Basis(Vector3.UP, face), stage)
	return _flown(_out, t - leaves(), face, 2.2, nest_yaw, SETTLE)


## En vol : le nez suit la courbe, le corps penche dans le virage, et l'on part et arrive
## tourné comme il faut.
func _flown(g: Glide, t: float, from_yaw: float, from_time: float, to_yaw: float, to_time: float) -> Transform3D:
	var way := g.way_at(t)
	var yaw := atan2(-way.x, -way.z) if Vector2(way.x, way.z).length_squared() > 1e-6 else to_yaw
	var after := g.way_at(t + 0.8)
	var bend := angle_difference(atan2(-way.x, -way.z), atan2(-after.x, -after.z))
	var calm := smoothstep(0.0, 2.0, t) * (1.0 - smoothstep(g.duration - 3.0, g.duration - 0.5, t))
	if from_time > 0.0:
		yaw = lerp_angle(from_yaw, yaw, smoothstep(0.0, from_time, t))
	yaw = lerp_angle(yaw, to_yaw, smoothstep(g.duration - to_time, g.duration - 0.4, t))
	var climb := asin(clampf(way.y, -1.0, 1.0)) * 0.7 * calm
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, climb) * Basis(Vector3.BACK, clampf(bend * 0.9, -0.6, 0.6) * calm), g.at(t))
