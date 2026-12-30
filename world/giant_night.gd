class_name GiantNight
extends RefCounted
## Les nuits du géant de mousse : lesquelles, d'où il part, par où il passe, où il va. Pur
## (seed, coordonnées, places des joueurs) : le chemin se calcule dans un fil.

## Coins qu'il vise d'un coup en allant loin, et ce dont il se détourne quand c'est fermé.
const HOP := 16
## (les derniers, pour sortir d'un cul-de-sac au départ seulement).
const ASIDE: Array[float] = [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0, 2.8, -2.8]
const ASIDE_ON := 5
const TRIES := 32
const TALL := 11.0
## Où il passe (blocs), et le chemin retenu : le premier d'où l'on voit CLEAR de ses pas,
## sinon le meilleur de CHOICE.
const PASS := 40.0
const PASS_CLOSE := 24.0 # en forêt serrée, s'il ne se voyait pas de plus loin
const CLEAR := 4
const CHOICE := 6
const SOON := 20 # pas : deux minutes de marche, avant de passer près de nous


## Vient-il cette nuit-là de lui-même ?
static func comes(seed_: int, night: int) -> bool:
	return GreatSites.luck(seed_, night, -5) % WS.GREAT_GIANT_EVERY == 0


## La forêt est-elle là, ou à quelques pas ?
static func in_forest(shape: WorldShape, at: Vector3) -> bool:
	for r: int in [0, WS.GREAT_GIANT_FOREST / 2, WS.GREAT_GIANT_FOREST]:
		for i in (1 if r == 0 else 8):
			var p := Vector2(at.x, at.z) + Vector2.from_angle(TAU * i / 8.0) * r
			if shape.biome_at(floori(p.x), floori(p.y)) == Biomes.FOREST:
				return true
	return false


## L'endroit bien boisé le plus proche de `from`, d'où l'on voit entre les arbres, sans arbre
## où l'on est ; à défaut, le meilleur coin de forêt. ZERO : aucune forêt.
static func clearing(shape: WorldShape, from: Vector3) -> Vector3:
	var out := Vector3.ZERO
	var most := -INF
	for r in range(40, 900, 12):
		for i in 24:
			var c := Vector2(from.x, from.z) + Vector2.from_angle(TAU * i / 24.0) * r
			var q := Vector2i(c.floor())
			if not Rect2i(150, 150, WS.WORLD_SIZE - 300, WS.WORLD_SIZE - 300).has_point(q) or shape.biome_at(q.x, q.y) != Biomes.FOREST:
				continue
			var y := shape.surface_height(q.x, q.y)
			var woods := 0
			for k in 8:
				var p := Vector2i((c + Vector2.from_angle(TAU * k / 8.0) * 50.0).floor())
				woods += int(shape.biome_at(p.x, p.y) == Biomes.FOREST and absi(shape.surface_height(p.x, p.y) - y) < 14)
			var at := Vector3(q.x + 0.5, y, q.y + 0.5)
			if woods >= 4 and y > WS.SEA_LEVEL and HerdSites.sight_clear(shape, at + Vector3.UP * 1.6, at + Vector3.UP * 20.0):
				var open := 0 # d'où l'on voit entre les arbres
				for k in 24:
					var p := c + Vector2.from_angle(TAU * k / 24.0) * PASS
					open += int(HerdSites.sight_clear(shape, at + Vector3.UP * WS.PLAYER_EYE_HEIGHT, Vector3(p.x, shape.surface_height(floori(p.x), floori(p.y)) + 9.0, p.y)))
				if woods < 7:
					open -= 24
				if open >= 14:
					return at
				if open > most:
					most = open
					out = at
	return out


## Caché, à `at` (sol), pour des yeux donnés [[place, cap], …] ? `back` : dans le dos suffit.
static func is_hidden(shape: WorldShape, at: Vector3, eyes: Array, back := false, edits: ChunkEdits = null) -> bool:
	for e: Array in eyes:
		var eye: Vector3 = e[0]
		var way := at - eye
		if Vector2(way.x, way.z).length() < WS.GREAT_GIANT_AWAY_LEAST - WS.TREE_CELL:
			return false
		if back and absf(angle_difference(atan2(-way.x, -way.z), e[1])) > 1.9:
			continue
		if HerdSites.sight_clear(shape, eye, at + Vector3.UP * TALL, {}, edits):
			return false
	return true


## Penché à `place` (GiantWalk.body), se montre-t-il à qui a son œil en `eye` : ses mains, ou
## ses pieds, sous les feuilles ? Murs bâtis et arbres abattus compris ; la case où est
## l'œil ne compte pas : dans les feuilles d'un arbre, on voit au travers.
static func is_shown(shape: WorldShape, edits: ChunkEdits, eye: Vector3, place: Transform3D) -> bool:
	for at: Vector3 in [Vector3(0, 1.8, -5.0), Vector3(0, 1.6, -1.0)]:
		var to := place * at
		var out := INF # part de la ligne où elle quitte cette case
		for k in 3:
			if absf(to[k] - eye[k]) > 0.001:
				out = minf(out, (floorf(eye[k]) + float(to[k] > eye[k]) - eye[k]) / (to[k] - eye[k]))
		if HerdSites.sight_clear(shape, eye.lerp(to, minf(out + 0.001, 1.0)), to, {}, edits):
			return true
	return false


## Vers où il s'en va après : `goals` par ordre de préférence, sinon le plus boisé.
static func goal(shape: WorldShape, from: Vector3, goals: Array, seed_: int) -> Vector2:
	var best := INF
	var out := Vector2.ZERO
	for g: Vector2 in goals:
		var d := g.distance_to(Vector2(from.x, from.z))
		if d < best:
			best = d
			out = g
	if is_finite(best):
		return out
	var most := -INF
	for k in 8:
		var way := Vector2.from_angle(TAU * ((k + seed_ % 8) % 8) / 8.0)
		var trees := 0
		for r in range(60, 420, 40):
			var p := Vector2(from.x, from.z) + way * r
			trees += int(Rect2(0, 0, WS.WORLD_SIZE, WS.WORLD_SIZE).has_point(p) and shape.biome_at(floori(p.x), floori(p.y)) == Biomes.FOREST)
		if trees > most:
			most = trees
			out = Vector2(from.x, from.z) + way * 400.0
	return out


## Le chemin d'une nuit : hors de vue d'abord, près de `target` ensuite, puis vers `to`.
## {"points", "arrived"}, ou {} s'il n'y en a pas.
static func plan(sites: GiantSites, target: Vector3, eyes: Array, to: Vector2, steps: int, seed_: int) -> Dictionary:
	var best := {"worth": -INF}
	for aim: Vector2 in [Vector2(PASS, WS.GREAT_GIANT_PASS_LEAST), Vector2(PASS_CLOSE, WS.GREAT_GIANT_PASS_CLOSE)]:
		for back: bool in [false, true]:
			_search(sites, target, eyes, to, steps, seed_, aim, back, best)
			if best["worth"] > 0.0: # on le verra passer
				break
		if best["worth"] > 0.0:
			break
	best.erase("worth")
	return best


## Cherche dans `best` un meilleur chemin, qui passe vers `aim.x` blocs de `target`, `aim.y` au moins.
static func _search(sites: GiantSites, target: Vector3, eyes: Array, to: Vector2, steps: int, seed_: int, aim: Vector2, back: bool, best: Dictionary) -> void:
	var at := Vector2(target.x, target.z)
	var found := 0
	for k in TRIES:
		if sites.stopped:
			return
		var luck := WorldFeatures.hash2(seed_, k, 11)
		var dir := Vector2.from_angle(TAU * (luck % 1000) / 1000.0)
		var far := lerpf(WS.GREAT_GIANT_AWAY_LEAST + 6.0, WS.GREAT_GIANT_AWAY_MOST - 6.0, (luck >> 10) % 100 / 100.0)
		var from := GiantSites.corner_near(at + dir * far)
		if is_nan(sites.foot(from)) or not is_hidden(sites.shape, sites.point(from), eyes, back, sites.edits):
			continue
		for side: float in [1.2, -1.2]:
			var by := GiantSites.corner_near(at + dir.rotated(side) * aim.x)
			var first := sites.way(from, by, 1)
			if first.size() < 8:
				continue
			var way := onward(sites, first, to, steps)
			var near := closest(way["points"], at)
			if near < aim.y or near > WS.GREAT_GIANT_PASS_MOST:
				continue
			var clear := sights(sites.shape, target + Vector3.UP * WS.PLAYER_EYE_HEIGHT, way["points"])
			var late := maxi(first_near(way["points"], at) - SOON, 0)
			var worth := mini(clear, CLEAR) - late * 0.4 # vu, et pas trop attendu
			if worth > best["worth"]:
				best["worth"] = worth
				best.merge(way, true)
			found += 1
			if best["worth"] >= CLEAR or found >= CHOICE * 2:
				return


## De combien de ses pas, à portée de vue, voit-on sa tête entre les arbres ?
static func sights(shape: WorldShape, eye: Vector3, points: PackedVector3Array) -> int:
	var out := 0
	for p in points:
		if Vector2(p.x - eye.x, p.z - eye.z).length() <= WS.GREAT_GIANT_SEEN:
			out += int(HerdSites.sight_clear(shape, eye, p + Vector3.UP * 9.0))
	return out


## Le premier de ses pas où il est à portée de lucioles (GREAT_GIANT_PASS_MOST) de `at`.
static func first_near(points: PackedVector3Array, at: Vector2) -> int:
	for i in points.size():
		if Vector2(points[i].x, points[i].z).distance_to(at) <= WS.GREAT_GIANT_PASS_MOST:
			return i
	return points.size()


static func closest(points: PackedVector3Array, at: Vector2) -> float:
	var near := INF
	for p in points:
		near = minf(near, Vector2(p.x, p.z).distance_to(at))
	return near


## La suite de `points` vers `to`, `steps` points en tout au plus.
static func onward(sites: GiantSites, points: PackedVector3Array, to: Vector2, steps: int) -> Dictionary:
	var out := points.duplicate()
	var end := GiantSites.corner_near(to)
	var arrived := false
	while out.size() < steps and not arrived:
		var last := out[out.size() - 1]
		var c := GiantSites.corner_near(Vector2(last.x, last.z))
		arrived = absi(end.x - c.x) + absi(end.y - c.y) <= 4
		if arrived:
			break
		var heading := 4
		if out.size() > 1:
			var before := out[out.size() - 2]
			heading = GiantSites.SIDES.find(c - GiantSites.corner_near(Vector2(before.x, before.z)))
		var line := Vector2(end - c)
		var hop := PackedVector3Array()
		for a: float in ASIDE.slice(0, ASIDE.size() if out.size() == points.size() else ASIDE_ON):
			hop = sites.way(c, c + Vector2i((line.limit_length(HOP).rotated(a)).round()), 2, heading)
			if hop.size() > 1:
				break
		if hop.size() < 2:
			break
		hop.remove_at(0)
		out.append_array(hop)
	if out.size() > steps:
		out.resize(steps)
	return {"points": out, "arrived": arrived}
