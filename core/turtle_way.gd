class_name TurtleWay
extends RefCounted
## La route de la tortue-île, de l'heure où elle part à celle où elle s'arrête : des points,
## un pivot sur place avant de partir, et des changements d'allure datés (`beats`). Le serveur
## l'envoie telle quelle ; chaque machine en tire le même instant à la même seconde de leur
## horloge (`great_clock`). Elle ne change de route qu'à l'arrêt : aucun raccord en marche.
## Une route d'un seul point est un repos : endormie ou non, c'est le même objet. Pure.
##
## Les heures sont en 64 bits, jamais dans un Vector3 : au bout de onze jours, il y perdrait
## six centièmes de seconde.

## À la ligne d'eau (WS.SEA_LEVEL).
var points := PackedVector3Array()
## Son pivot : [heure, cap d'avant, cap d'après]. Au repos, les deux caps sont les mêmes.
var turn := PackedFloat64Array()
## Son état à une heure : [heure, blocs parcourus depuis toujours, nage, éveil, quai, la
## nageoire porte (1) ou non (0)].
var start := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
## Blocs parcourus au premier point.
var begins := 0.0
## À partir de quelle heure elle va vers quoi : [heure, nage, éveil, quai]. Le quai est de -1
## (sa gauche) à 1 (sa droite).
var beats: Array[PackedFloat64Array] = []

var _route: GreatRoute


## Au repos en `at`. Son cap change encore si l'on touche à `turn` : c'est un pivot sans route.
static func resting(at: Vector3, yaw: float, way := 0.0, awake := 0.0) -> TurtleWay:
	var w := TurtleWay.new()
	w.points = PackedVector3Array([at])
	w.turn = PackedFloat64Array([0.0, yaw, yaw])
	w.start = PackedFloat64Array([0.0, way, 0.0, awake, 0.0, 0.0])
	w.begins = way
	return w


## Route neuve à partir d'elle à l'arrêt (`from`) ; elle pivote dès `clock`. Rien d'autre n'y
## est prévu : son départ se dit par then(turned_at(), 1, 1, 0), et ce qui était en train de
## sortir ou de rentrer se redit. Avec un passé à garder, prendre plutôt `follow`.
static func tour(p_points: PackedVector3Array, from: TurtleMoment, clock: float) -> TurtleWay:
	var w := TurtleWay.new()
	w.points = p_points
	w.start = PackedFloat64Array([clock, from.way, 0.0, from.awake, from.side * from.quay, float(from.bears)])
	w.begins = from.way
	w.turn = PackedFloat64Array([clock, from.place.basis.get_euler().y, w._line().place(0.0)[1]])
	return w


## Elle prend une route neuve à `clock`, où elle est à l'arrêt : d'ici là, et pour ce qui était
## en cours ou prévu, rien ne change.
func follow(p_points: PackedVector3Array, clock: float) -> TurtleWay:
	var w := tour(p_points, moment(clock), clock)
	w.start = start.duplicate()
	w.beats = beats.duplicate()
	return w


## Où elle en est à l'heure `clock`.
func moment(clock: float) -> TurtleMoment:
	var m := TurtleMoment.new()
	var s := _state(clock)
	m.way = s[1]
	m.swim = s[2]
	m.awake = s[3]
	m.side = int(signf(s[4]))
	m.quay = absf(s[4])
	m.bears = s[5] == 1.0
	var d := m.way - begins
	var here := _at(d)
	var yaw: float = here[1]
	if clock < turned_at():
		yaw = rotate_toward(turn[1], turn[2], maxf(clock - turn[0], 0.0) * WS.GREAT_TURTLE_PIVOT)
	m.place = Transform3D(Basis(Vector3.UP, yaw), here[0])
	if points.size() > 1:
		m.trail = func(blocks: float) -> Array: return _at(d - blocks)
	return m


## À partir de `clock`, elle va vers ces trois valeurs ; ce qui était prévu après s'efface.
func then(clock: float, swim: float, awake: float, quay: float) -> void:
	var from := maxf(clock, start[0])
	while not beats.is_empty() and beats[-1][0] >= from:
		beats.pop_back()
	beats.append(PackedFloat64Array([from, clampf(swim, 0.0, 1.0), clampf(awake, 0.0, 1.0), clampf(quay, -1.0, 1.0)]))


## Oublie ce qui a plus de WS.GREAT_TURTLE_PAST secondes : la même réponse à toute heure
## d'après.
func fold(clock: float) -> void:
	var from := clock - WS.GREAT_TURTLE_PAST
	if from <= start[0]:
		return
	start = _state(from)
	while beats.size() > 1 and beats[1][0] <= from:
		beats.pop_front()
	if not beats.is_empty() and beats[0][0] < from:
		beats[0] = PackedFloat64Array([from]) + beats[0].slice(1)


## Heure où son pivot est fini.
func turned_at() -> float:
	return turn[0] + absf(angle_difference(turn[1], turn[2])) / WS.GREAT_TURTLE_PIVOT if not turn.is_empty() else start[0]


## Blocs qu'il lui reste jusqu'au bout.
func left(clock: float) -> float:
	return maxf(_line().length - (_state(clock)[1] - begins), 0.0)


## Sa place, tant de blocs plus loin sur sa route.
func ahead(clock: float, blocks: float) -> Transform3D:
	var here := _at(_state(clock)[1] - begins + blocks)
	return Transform3D(Basis(Vector3.UP, here[1]), here[0])


func to_network() -> Dictionary:
	var flat := PackedFloat64Array()
	for b in beats:
		flat.append_array(b)
	return {"points": points, "turn": turn, "start": start, "begins": begins, "beats": flat}


## Route reçue, ou null si elle ne se lit pas.
static func from_network(v: Variant) -> TurtleWay:
	if not v is Dictionary or not v.get("points") is PackedVector3Array:
		return null
	var pts: PackedVector3Array = v["points"]
	if pts.is_empty() or pts.size() > WS.GREAT_ROUTE_POINTS_MAX:
		return null
	for i in pts.size():
		if not pts[i].is_finite() or i > 0 and pts[i].distance_to(pts[i - 1]) < 0.5:
			return null
	for k: String in ["turn", "start", "beats"]:
		if not v.get(k) is PackedFloat64Array or not Array(v[k]).all(is_finite):
			return null
	var w := TurtleWay.new()
	w.points = pts
	w.turn = v["turn"]
	w.start = v["start"]
	var from: Variant = v.get("begins")
	if not from is float or not is_finite(from) or not w.turn.size() in [0, 3] or w.start.size() != 6 or not _are_shares(w.start, 2) or not w.start[5] in [0.0, 1.0]:
		return null
	w.begins = from
	var flat: PackedFloat64Array = v["beats"]
	if flat.size() % 4 != 0 or flat.size() > WS.GREAT_TURTLE_BEATS_MAX * 4:
		return null
	for i in range(0, flat.size(), 4):
		var b := flat.slice(i, i + 4)
		if b[0] < (w.start[0] if i == 0 else flat[i - 4]) or not _are_shares(b, 1):
			return null
		w.beats.append(b)
	return w


## Nage, éveil et quai, à partir du rang `i` : dans leurs bornes ?
static func _are_shares(s: PackedFloat64Array, i: int) -> bool:
	return s[i] >= 0.0 and s[i] <= 1.0 and s[i + 1] >= 0.0 and s[i + 1] <= 1.0 and absf(s[i + 2]) <= 1.0


## Ses points, coins arrondis ; seule leur géométrie sert (GreatRoute.place, length).
func _line() -> GreatRoute:
	if _route == null:
		_route = GreatRoute.make(points, 0.0, 1.0, {"turn": GreatBeasts.beast(GreatBeasts.TURTLE)["turn"], "yaw": turn[2] if not turn.is_empty() else 0.0})
	return _route


## À `d` blocs du premier point : [place, cap]. Avant lui, tout droit derrière.
func _at(d: float) -> Array:
	var here := _line().place(d)
	if d < 0.0:
		here[0] += Vector3(sin(here[1]), 0, cos(here[1])) * -d
	return here


## Son état à l'heure `clock`, comme `start`.
func _state(clock: float) -> PackedFloat64Array:
	var s := start.duplicate()
	for i in beats.size():
		var b := beats[i]
		if clock <= b[0]:
			break
		s = _run(s, b[0], s[2], s[3], s[4])
		s = _run(s, minf(clock, beats[i + 1][0]) if i + 1 < beats.size() else clock, b[1], b[2], b[3])
	return _run(s, maxf(clock, s[0]), s[2], s[3], s[4])


## `s` mené jusqu'à l'heure `to` vers ces trois valeurs, chacune en ligne droite à son pas. Les
## blocs parcourus sont l'aire sous la nage, exacte : jamais une somme image par image.
static func _run(s: PackedFloat64Array, to: float, swim: float, awake: float, quay: float) -> PackedFloat64Array:
	var dt := to - s[0]
	var ramp := minf(absf(swim - s[2]) * WS.GREAT_TURTLE_PACE, dt)
	var after := move_toward(s[2], swim, dt / WS.GREAT_TURTLE_PACE)
	var fin := move_toward(s[4], quay, dt / WS.GREAT_TURTLE_QUAY)
	var bears := 1.0 if absf(fin) == 1.0 else s[5] if fin * signf(s[4]) >= WS.GREAT_TURTLE_BEARS else 0.0
	var blocks := (s[2] + after) * 0.5 * ramp + after * (dt - ramp)
	return PackedFloat64Array([to, s[1] + blocks * GreatBeasts.beast(GreatBeasts.TURTLE)["speed"], after,
		move_toward(s[3], awake, dt / WS.GREAT_TURTLE_HEAD), fin, bears])
