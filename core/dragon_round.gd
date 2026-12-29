class_name DragonRound
extends RefCounted
## Prépare un vol du dragon (docs/plan_creatures.md §3.1) : au-dessus de qui son ombre doit
## passer, dans quel ordre, à quelle hauteur. Son chemin est fait d'arcs et de droites, il
## ne tourne jamais plus serré que `turn`. Pur ; quelques dizaines de millisecondes : dans
## un fil.
##
## Une étape : {"key", "at": Vector3 des pieds d'un joueur} (l'ombre passe là, à l'heure où
## le dragon passe) ou {"spot": Vector2} (il survole ce point).

const TRIES := 16
const SETTLED := 4 # essais au bout desquels il ne change plus de côté où tourner
const SAMPLES := 3 # points lissés de part et d'autre


## `from` : {"pos", "yaw", "rolling"}. `time` : heure du monde à `start` (celle de l'horloge
## des créatures). `limit` : secondes au plus. Une étape de sa promenade tombe si elle
## retarde son retour au-delà ; celle d'un joueur, seulement si l'ombre y passerait trop
## tard : pour quelqu'un de très loin, il rentre après. `built` : Callable(Vector2 en plan, hauteur) -> vrai si un
## ouvrage monte au-dessus. Rend {"flight", "passes": [{"key", "at", "t"}]}, t en secondes
## depuis `start`.
static func plan(shape: WorldShape, from: Dictionary, to: Transform3D, start: float, time: float, stops: Array, limit := INF,
		built := Callable(), speed := 12.0, turn := 30.0) -> Dictionary:
	var left := stops.duplicate()
	while true:
		var out := _try(shape, from, to, start, time, left, built, speed, turn)
		if left.is_empty():
			return out
		var passes: Array = out["passes"]
		if left[-1].has("at") and passes[-1]["t"] <= limit or not left[-1].has("at") and (out["flight"] as DragonFlight).duration() <= limit:
			return out
		left.pop_back()
	return {}


static func _try(shape: WorldShape, from: Dictionary, to: Transform3D, start: float, time: float, stops: Array, built: Callable,
		speed: float, turn: float) -> Dictionary:
	var rolling: bool = from.get("rolling", false)
	var pos: Vector3 = from["pos"]
	var top := pos if rolling else pos + Vector3.UP * WS.GREAT_WAKE_RISE
	var known := {}
	var high := PackedFloat32Array() # hauteur à chaque étape
	var when := PackedFloat32Array() # seconde à chaque étape
	for s: Dictionary in stops:
		var at: Vector2 = _flat(s["at"]) if s.has("at") else s["spot"]
		high.append(_ground(shape, known, at) + WS.GREAT_ROUND_HIGH)
		when.append(60.0)
	var flight: DragonFlight
	var ranks := PackedInt32Array()
	var sides := {} # étape -> côté du virage gardé
	for attempt in TRIES:
		var goals := PackedVector2Array()
		for i in stops.size():
			goals.append(_over(stops[i], high[i], time + when[i] / WS.DAY_LENGTH))
		var here := _flat(top)
		var end := _flat(to.origin)
		var first := goals[0] if not goals.is_empty() else end
		var way := (first - here).normalized() if first.distance_to(here) > 1.0 else Vector2.RIGHT
		if rolling:
			way = Vector2(-sin(from["yaw"]), -cos(from["yaw"]))
		var line := PackedVector2Array([here])
		ranks.clear()
		for i in goals.size():
			var kept: Array = sides.get(i, [0.0])
			way = _leg(line, way, goals[i], turn, kept)
			if attempt >= SETTLED:
				sides[i] = kept
			ranks.append(line.size() - 1)
		_leg(line, way, end, turn)
		var ys := _heights(shape, known, line, top.y, to.origin.y, rolling, built)
		var points := PackedVector3Array()
		for i in line.size():
			points.append(Vector3(line[i].x, ys[i], line[i].y))
		flight = DragonFlight.make(start, points, speed, turn,
			{"rolling": rolling, "from": pos, "from_yaw": from["yaw"], "to_yaw": to.basis.get_euler().y})
		# Les hauteurs et l'heure de passage déplacent l'ombre : on recommence jusqu'à ce
		# que rien ne bouge plus.
		var moved := 0.0
		var d := 0.0
		var k := 0
		for i in range(1, points.size()):
			d += points[i].distance_to(points[i - 1])
			while k < ranks.size() and ranks[k] == i:
				var t := flight.time_of(d)
				moved = maxf(moved, _over(stops[k], points[i].y, time + t / WS.DAY_LENGTH).distance_to(goals[k]))
				high[k] = lerpf(high[k], points[i].y, 0.7 if attempt < SETTLED else 0.4)
				when[k] = t
				k += 1
		if moved < 1.0:
			break
	var passes: Array[Dictionary] = []
	for i in stops.size():
		if stops[i].has("at"):
			passes.append({"key": stops[i]["key"], "at": stops[i]["at"], "t": when[i]})
	return {"flight": flight, "passes": passes, "stops": stops}


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Où il doit être, à la hauteur `y`, pour cette étape.
static func _over(stop: Dictionary, y: float, time: float) -> Vector2:
	if not stop.has("at"):
		return stop["spot"]
	var at: Vector3 = stop["at"]
	return _flat(at) + shade(time) * (y - at.y)


## De combien son ombre s'écarte de lui, par bloc de hauteur (vers lui, depuis l'ombre).
static func shade(time: float) -> Vector2:
	var sun := DayCycle.sun_direction(time)
	return _flat(sun) / maxf(sun.y, 0.3)


## Distance, au sol, de `feet` à l'ombre du dragon placé en `body`.
static func miss(body: Vector3, feet: Vector3, time: float) -> float:
	return (_flat(feet) + shade(time) * (body.y - feet.y)).distance_to(_flat(body))


## Ajoute à `line` un arc puis une droite jusqu'à `goal`, au plus court ; rend sa direction
## à l'arrivée. `kept` : [côté], 0 : au plus court ; y met celui qu'il prend.
static func _leg(line: PackedVector2Array, way: Vector2, goal: Vector2, turn: float, kept := [0.0]) -> Vector2:
	var p := line[-1]
	if p.distance_to(goal) < 0.5:
		return way
	var best := INF
	var arc := []
	for side: float in [1.0, -1.0]:
		var middle := p + way.orthogonal() * -side * turn
		var far := middle.distance_to(goal)
		if far <= turn:
			continue
		var a0 := (p - middle).angle()
		var a1 := (goal - middle).angle() - side * acos(turn / far)
		var swept := fposmod(side * (a1 - a0), TAU)
		if swept > TAU - 0.001:
			swept = 0.0
		var length := swept * turn + sqrt(far * far - turn * turn)
		if side == kept[0]:
			length = 0.0
		if length < best:
			best = length
			arc = [middle, a0, side, swept]
	kept[0] = arc[2]
	var steps := ceili(arc[3] * turn / DragonFlight.STEP)
	for i in range(1, steps + 1):
		line.append(arc[0] + Vector2.from_angle(arc[1] + arc[2] * arc[3] * i / steps) * turn)
	var from := line[-1]
	var out := from.direction_to(goal)
	steps = maxi(ceili(from.distance_to(goal) / DragonFlight.STEP), 1)
	for i in range(1, steps + 1):
		line.append(from.lerp(goal, float(i) / steps))
	return out


static func _ground(shape: WorldShape, known: Dictionary, at: Vector2) -> float:
	var c := Vector2i(at.floor())
	if not known.has(c):
		known[c] = maxf(shape.surface_height(clampi(c.x, 0, WS.WORLD_SIZE - 1), clampi(c.y, 0, WS.WORLD_SIZE - 1)), WS.SEA_LEVEL)
	return known[c]


## Sa hauteur en chaque point : GREAT_ROUND_HIGH au-dessus du sol, en pente douce, plus
## haut que ce qui est bâti ; il en part et y revient sans raser la montagne.
static func _heights(shape: WorldShape, known: Dictionary, line: PackedVector2Array, y0: float, y1: float, rolling: bool, built: Callable) -> PackedFloat32Array:
	var n := line.size()
	var want := PackedFloat32Array()
	var gone := PackedFloat32Array([0.0])
	for i in n:
		var y := _ground(shape, known, line[i]) + WS.GREAT_ROUND_HIGH
		while built.is_valid() and y < WS.WORLD_HEIGHT + WS.GREAT_ROUND_OVER and built.call(line[i], y - WS.GREAT_ROUND_OVER):
			y += 8.0
		want.append(y)
		if i > 0:
			gone.append(gone[i - 1] + line[i].distance_to(line[i - 1]))
	for i in range(1, n):
		want[i] = maxf(want[i], want[i - 1] - WS.GREAT_ROUND_SLOPE * (gone[i] - gone[i - 1]))
	for i in range(n - 2, -1, -1):
		want[i] = maxf(want[i], want[i + 1] - WS.GREAT_ROUND_SLOPE * (gone[i + 1] - gone[i]))
	var out := PackedFloat32Array()
	for i in n:
		var sum := 0.0
		for k in range(-SAMPLES, SAMPLES + 1):
			sum += want[clampi(i + k, 0, n - 1)]
		var y := sum / (2 * SAMPLES + 1)
		var d := gone[i]
		var rest := gone[-1] - d
		y = minf(y, y0 + d * WS.GREAT_ROUND_CLIMB)
		if rolling:
			y = maxf(y, y0 - d * WS.GREAT_ROUND_CLIMB)
		y = minf(y, y1 + rest * WS.GREAT_ROUND_CLIMB)
		if (d > 12.0 or rolling) and rest > 20.0:
			y = maxf(y, _ground(shape, known, line[i]) + WS.GREAT_WAKE_CLEAR)
		out.append(y)
	return out


# --- Où aller ------------------------------------------------------------------------------

## Range `people` ([{"key", "at"}]) au plus court en partant de `from`, autant qu'il en tient
## dans `length` blocs, retour non compris. L'ombre les décale tous à peu près pareil.
static func order(people: Array, from: Vector3, length: float) -> Array:
	var left := people.duplicate()
	var out := []
	var made := 0.0
	while not left.is_empty():
		var best := INF
		var who := -1
		var where := -1
		for i in left.size():
			var p := _flat(left[i]["at"])
			for k in out.size() + 1:
				var a := _flat(from if k == 0 else out[k - 1]["at"])
				var more := a.distance_to(p)
				if k < out.size():
					var b := _flat(out[k]["at"])
					more += p.distance_to(b) - a.distance_to(b)
				if more < best:
					best = more
					who = i
					where = k
		if made + best > length and not out.is_empty():
			break
		made += best
		out.insert(where, left[who])
		left.remove_at(who)
	return out


## Sa promenade à lui, au jour `day` : un grand rond qui passe par son nid, d'une crête ou
## d'une rive à l'autre. Elle ne regarde jamais où sont les joueurs.
static func ring(shape: WorldShape, nest: Vector3, day: int) -> Array:
	var h := GreatSites.draw(shape, Vector2i(day, floori(nest.x)))
	var home := _flat(nest)
	var inward := (Vector2.ONE * WS.WORLD_SIZE * 0.5 - home).angle() + ((h % 1000) / 1000.0 - 0.5) * 1.6
	var middle := home + Vector2.from_angle(inward) * WS.GREAT_ROUND_RING
	var side := 1.0 if (h >> 12) % 2 == 0 else -1.0
	var out := []
	for i in range(1, WS.GREAT_ROUND_STOPS + 1):
		var p := middle + Vector2.from_angle(inward + PI + side * TAU * i / (WS.GREAT_ROUND_STOPS + 1)) * WS.GREAT_ROUND_RING
		var best := -INF
		var spot := p
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var q := (p + Vector2(dx, dz) * WS.GREAT_ROUND_SEEK).clamp(Vector2.ONE * 48.0, Vector2.ONE * (WS.WORLD_SIZE - 48.0))
				var y := shape.surface_height(floori(q.x), floori(q.y))
				var worth := 400.0 if absi(y - WS.SEA_LEVEL) <= 1 else float(y)
				if worth > best:
					best = worth
					spot = q
		out.append({"spot": spot})
	return out
