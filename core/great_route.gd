class_name GreatRoute
extends RefCounted
## L'itinéraire d'une grande créature : des points, une heure de départ, une vitesse, des
## arrêts. Le serveur l'envoie une fois ; chaque machine en tire la même place à la même
## seconde de la même horloge (`great_clock`, Clock). Fonction pure : ni nœud, ni aléa, ni
## heure du monde. Les coins sont arrondis (`turn`) : on n'y saute ni ne ralentit, et l'on
## ne va jamais plus vite que `speed`, en montée non plus.

## Ce qu'elle fait. Passe par le réseau : ne jamais réordonner, ajouter à la fin ; une
## valeur inconnue se montre au repos (activity_of).
enum Activity {REST, ASLEEP, WAKING, MOVING, WELCOMING}

var points := PackedVector3Array()
var start := 0.0
var speed := 1.0
## Rayon le plus grand d'un virage (blocs) ; 0 : elle tourne sur place.
var turn := 0.0
## Elle revient au premier point et recommence.
var loop := false
## Rang d'un point -> secondes qu'elle y reste.
var stops := {}
## Cap (radians, comme un radeau : 0 vers -z) tant que rien ne l'en change.
var yaw := 0.0

## Longueur entière, sans les arrêts ; et durée, arrêts compris.
var length := 0.0
var duration := 0.0
## Morceaux : [début (blocs), longueur, a, b] pour une droite, [début, longueur, centre,
## rayon premier, rayon second, angle] pour un virage.
var _parts := []
## Arrêts dans l'ordre : [distance, secondes].
var _halts := []


## Posée là, sans bouger.
static func standing(at: Vector3, p_yaw := 0.0) -> GreatRoute:
	return make(PackedVector3Array([at]), 0.0, 1.0, {"yaw": p_yaw})


## `more` : turn, loop, stops, yaw.
static func make(p_points: PackedVector3Array, p_start: float, p_speed: float, more := {}) -> GreatRoute:
	var r := GreatRoute.new()
	r.points = p_points
	r.start = p_start
	r.speed = p_speed
	r.turn = more.get("turn", 0.0)
	r.loop = more.get("loop", false) and p_points.size() > 2
	r.stops = more.get("stops", {})
	r.yaw = more.get("yaw", 0.0)
	r._lay()
	return r


func to_network() -> Dictionary:
	return {"points": points, "start": start, "speed": speed, "turn": turn, "loop": loop, "stops": stops, "yaw": yaw}


## Itinéraire reçu, ou null s'il ne se lit pas.
static func from_network(v: Variant) -> GreatRoute:
	if not v is Dictionary or not v.get("points") is PackedVector3Array or not v.get("stops", {}) is Dictionary:
		return null
	var pts: PackedVector3Array = v["points"]
	if pts.is_empty() or pts.size() > WS.GREAT_ROUTE_POINTS_MAX:
		return null
	for p in pts:
		if not p.is_finite():
			return null
	var numbers := {}
	for k: String in ["start", "speed", "turn", "yaw"]:
		var n: Variant = v.get(k, 0.0)
		if not (n is float or n is int) or not is_finite(n):
			return null
		numbers[k] = float(n)
	if numbers["speed"] <= 0.0 or numbers["turn"] < 0.0:
		return null
	var held := {}
	for i: Variant in v.get("stops", {}):
		var s: Variant = v["stops"][i]
		if not i is int or i < 0 or i >= pts.size() or not (s is float or s is int) or not is_finite(s) or s < 0.0:
			return null
		held[i] = float(s)
	return make(pts, numbers["start"], numbers["speed"],
		{"turn": numbers["turn"], "loop": v.get("loop") == true, "stops": held, "yaw": numbers["yaw"]})


static func activity_of(v: Variant) -> Activity:
	return v if v is int and v >= 0 and v < Activity.size() else Activity.REST


func _lay() -> void:
	var n := points.size()
	var at := points[0] # où l'on en est de la ligne
	var count := n if loop else n - 1
	var first_cut := 0.0
	if loop:
		first_cut = _cut(n - 1, 0, 1)
		at = points[0] + points[0].direction_to(points[1]) * first_cut
	if stops.has(0) and not loop:
		_halts.append([0.0, stops[0]])
	for i in count:
		var b := (i + 1) % n
		var corner := loop or b < n - 1
		var cut := _cut(i, b, (b + 1) % n) if corner else 0.0
		var into := points[b] - points[i].direction_to(points[b]) * cut
		_add([length, at.distance_to(into), at, into])
		at = into
		if corner and cut > 0.0:
			var u := points[i].direction_to(points[b])
			var w := points[b].direction_to(points[(b + 1) % n])
			var angle := u.angle_to(w)
			var radius := cut / tan(angle * 0.5)
			var inward := (w - u * u.dot(w)).normalized()
			var middle := length + radius * angle * 0.5
			_add([length, radius * angle, into + inward * radius, -inward * radius, u * radius, angle])
			if stops.has(b):
				_halts.append([middle, stops[b]])
			at = points[b] + w * cut
		elif stops.has(b):
			_halts.append([length, stops[b]])
	duration = length / speed
	for h: Array in _halts:
		duration += h[1]


func _add(part: Array) -> void:
	if part[1] > 0.0:
		_parts.append(part)
		length += part[1]


## De combien le virage au point `b` commence avant lui : au plus la moitié du plus court
## des deux côtés. 0 : tout droit, demi-tour ou virage sur place.
func _cut(a: int, b: int, c: int) -> float:
	var u := points[a].direction_to(points[b])
	var w := points[b].direction_to(points[c])
	var angle := u.angle_to(w)
	if turn <= 0.0 or angle < 0.001 or angle > PI - 0.05:
		return 0.0
	return minf(turn * tan(angle * 0.5), minf(points[a].distance_to(points[b]), points[b].distance_to(points[c])) * 0.5)


## Blocs parcourus à la seconde `clock`, arrêts comptés (dans le tour en cours si elle
## tourne en boucle), et si elle avance : [distance, vrai ou faux].
func along(clock: float) -> Array:
	var t := maxf(clock - start, 0.0)
	if length <= 0.0:
		return [0.0, false]
	if loop:
		t = fposmod(t, duration)
	elif t >= duration:
		return [length, false]
	var held := 0.0
	for h: Array in _halts:
		var reached: float = h[0] / speed + held
		if t < reached:
			break
		if t < reached + h[1]:
			return [h[0], false]
		held += h[1]
	return [minf((t - held) * speed, length), clock >= start]


## Où elle est à la seconde `clock` : {"pos", "yaw", "moving", "done"}.
func at(clock: float) -> Dictionary:
	var way := along(clock)
	var here := place(way[0])
	return {"pos": here[0], "yaw": here[1], "moving": way[1], "done": not loop and clock - start >= duration}


## À `d` blocs du départ : [position, cap].
func place(d: float) -> Array:
	if _parts.is_empty():
		return [points[0], yaw]
	var lo := 0
	var hi := _parts.size() - 1
	while lo < hi: # le dernier morceau commencé
		var mid := (lo + hi + 1) / 2
		if _parts[mid][0] <= d:
			lo = mid
		else:
			hi = mid - 1
	var part: Array = _parts[lo]
	var k := clampf((d - part[0]) / part[1], 0.0, 1.0)
	if part.size() == 4:
		return [(part[2] as Vector3).lerp(part[3], k), _yaw_of(part[3] - part[2])]
	var a: float = part[5] * k
	return [part[2] + part[3] * cos(a) + part[4] * sin(a), _yaw_of(part[4] * cos(a) - part[3] * sin(a))]


func _yaw_of(way: Vector3) -> float:
	return atan2(-way.x, -way.z) if Vector2(way.x, way.z).length_squared() > 1e-9 else yaw


## Repère du corps à la seconde `clock`.
func transform_at(clock: float) -> Transform3D:
	var here := at(clock)
	return Transform3D(Basis(Vector3.UP, here["yaw"]), here["pos"])


## L'horloge des grandes créatures chez un joueur. Celle du serveur arrive de temps en
## temps (set_target) ; celle-ci ne recule jamais, va entre GREAT_CLOCK_SLOW et
## GREAT_CLOCK_FAST fois sa vitesse pour la rejoindre, et saute au-delà de
## GREAT_CLOCK_JUMP secondes d'écart (`jumped` : la créature se cache cette image-là).
class Clock:
	var time := 0.0
	var jumped := false
	var _target := 0.0
	var _known := false

	func set_target(v: float) -> void:
		if not is_finite(v):
			return
		_target = v
		if not _known:
			_known = true
			time = v

	func step(delta: float) -> void:
		_target += delta
		jumped = false
		var gap := _target - time
		if gap > WS.GREAT_CLOCK_JUMP:
			time = _target
			jumped = true
		else:
			# Très en avance (le serveur est reparti d'une sauvegarde) : elle attend.
			var low := WS.GREAT_CLOCK_SLOW if gap >= -WS.GREAT_CLOCK_JUMP else 0.0
			time += clampf(gap, delta * low, delta * WS.GREAT_CLOCK_FAST)
