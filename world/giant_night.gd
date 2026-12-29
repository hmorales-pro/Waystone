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
const CLEAR := 4
const CHOICE := 6


## Vient-il cette nuit-là de lui-même ?
static func comes(seed_: int, night: int) -> bool:
	return WorldFeatures.hash2(WorldShape.derive_seed(seed_, WS.GREAT_SALT), night, 5) % WS.GREAT_GIANT_EVERY == 0


## La forêt est-elle là, ou à quelques pas ?
static func in_forest(shape: WorldShape, at: Vector3) -> bool:
	for r: int in [0, WS.GREAT_GIANT_FOREST / 2, WS.GREAT_GIANT_FOREST]:
		for i in (1 if r == 0 else 8):
			var p := Vector2(at.x, at.z) + Vector2.from_angle(TAU * i / 8.0) * r
			if shape.biome_at(floori(p.x), floori(p.y)) == Biomes.FOREST:
				return true
	return false


## Caché, à `at` (sol), pour des yeux donnés [[place, cap], …] ? `back` : dans le dos suffit.
static func is_hidden(shape: WorldShape, at: Vector3, eyes: Array, back := false) -> bool:
	for e: Array in eyes:
		var eye: Vector3 = e[0]
		var way := at - eye
		if Vector2(way.x, way.z).length() < WS.GREAT_GIANT_AWAY_LEAST - WS.TREE_CELL:
			return false
		if back and absf(angle_difference(atan2(-way.x, -way.z), e[1])) > 1.9:
			continue
		if HerdSites.sight_clear(shape, eye, at + Vector3.UP * TALL):
			return false
	return true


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
	var most := -1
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
	var at := Vector2(target.x, target.z)
	var best := {}
	var most := -1
	var found := 0
	for back: bool in [false, true]:
		for k in TRIES:
			var luck := WorldFeatures.hash2(seed_, k, 11)
			var dir := Vector2.from_angle(TAU * (luck % 1000) / 1000.0)
			var far := lerpf(WS.GREAT_GIANT_AWAY_LEAST + 6.0, WS.GREAT_GIANT_AWAY_MOST - 6.0, (luck >> 10) % 100 / 100.0)
			var from := GiantSites.corner_near(at + dir * far)
			if is_nan(sites.foot(from)) or not is_hidden(sites.shape, sites.point(from), eyes, back):
				continue
			for side: float in [1.2, -1.2]:
				var by := GiantSites.corner_near(at + dir.rotated(side) * PASS)
				var first := sites.way(from, by, 1)
				if first.size() < 8:
					continue
				var way := onward(sites, first, to, steps)
				var near := closest(way["points"], at)
				if near >= WS.GREAT_GIANT_PASS_LEAST and near <= WS.GREAT_GIANT_PASS_MOST:
					var clear := sights(sites.shape, target + Vector3.UP * WS.PLAYER_EYE_HEIGHT, way["points"])
					if clear > most:
						most = clear
						best = way
					found += 1
					if most >= CLEAR or found >= CHOICE:
						return best
		if not best.is_empty():
			break
	return best


## De combien de ses pas, à portée de vue, voit-on sa tête entre les arbres ?
static func sights(shape: WorldShape, eye: Vector3, points: PackedVector3Array) -> int:
	var out := 0
	for p in points:
		if Vector2(p.x - eye.x, p.z - eye.z).length() <= WS.GREAT_GIANT_SEEN:
			out += int(HerdSites.sight_clear(shape, eye, p + Vector3.UP * 9.0))
	return out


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
