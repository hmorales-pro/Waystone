class_name GreatShape
extends RefCounted
## Le corps d'une grande créature : à quelle hauteur il est sous un point. Une seule
## réponse pour marcher dessus, viser, refuser une pose ou un coup de pioche, arrêter un
## radeau (docs/plan_creatures.md §5.4). Le dragon couché a la sienne, plus fine :
## DragonNest. Pur, dans le repère du corps : origine au sol (à
## la ligne d'eau pour la tortue), -z vers la tête. Le géant n'a aucun corps à heurter ;
## les petits de la tortue non plus.

## La mère endormie : une boule aplatie, [milieu, demi-tailles, demi-hauteur du dessous].
## Son dessin (TurtleMesh) part de ces nombres : on marche sur ce que l'on voit.
const TURTLE := [[Vector3(0.0, -0.3, 0.0), Vector3(6.0, 2.7, 7.6), 2.2]]
## Sa nageoire droite tendue en quai : large, plate dessous, juste au-dessus des planches d'un
## radeau arrêté contre OUTLINE (WS.RAFT_DECK_HEIGHT - WS.RAFT_DRAFT au-dessus de l'eau).
const QUAY := [Vector3(8.5, 0.76, -2.3), Vector3(4.5, 0.42, 2.4), 0.04]
## Ce qu'elle prend sur l'eau, vue de dessus : dos, tête où qu'elle regarde, nageoires en nage
## (testé sur ses poses) ; la moitié droite, de l'avant à l'arrière.
const OUTLINE: Array[Vector2] = [Vector2(3.0, -13.0), Vector2(11.4, -8.0), Vector2(11.6, 3.0), Vector2(6.5, 9.4)]
## Points d'un contour, pour les collisions : tours, et rangs au-dessus et au-dessous.
const HULL_SIDES := 28
const HULL_UP := 7
const HULL_DOWN := 3


## Les boules de `key` ; vide : rien à heurter.
static func of(key: String) -> Array:
	return TURTLE if key == GreatBeasts.TURTLE else []


## Le corps de la tortue ; `side` : la nageoire posée en quai (TurtleMoment.side), 0 aucune.
static func turtle(side: int) -> Array:
	if side == 0:
		return TURTLE
	return TURTLE + [[(QUAY[0] as Vector3) * Vector3(signi(side), 1, 1), QUAY[1], QUAY[2]]]


## Le contour convexe où aucun radeau n'entre (x, z), dans son repère ; le même endormie, la
## place de sa tête reste libre. La nageoire en quai le dépasse, quel que soit `_side`.
static func outline(_side := 0) -> PackedVector2Array:
	var out := PackedVector2Array(OUTLINE)
	for i in range(OUTLINE.size() - 1, -1, -1):
		out.append(OUTLINE[i] * Vector2(-1, 1))
	return out


## De quoi faire ses collisions : pour chaque boule, les points d'une forme convexe.
static func hulls(shape: Array) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for b: Array in shape:
		var points := PackedVector3Array()
		for i in range(-HULL_DOWN, HULL_UP + 1):
			var f := PI * 0.5 * i / (HULL_UP if i > 0 else HULL_DOWN)
			for k in HULL_SIDES if absf(cos(f)) > 0.01 else 1:
				var turn := TAU * k / HULL_SIDES
				var h: Vector3 = b[1]
				points.append((b[0] as Vector3) + Vector3(cos(f) * cos(turn) * h.x, sin(f) * (h.y if i > 0 else _under(b)), cos(f) * sin(turn) * h.z))
		out.append(points)
	return out


static func _under(ball: Array) -> float:
	return ball[2] if ball.size() > 2 else (ball[1] as Vector3).y


## Dessus du corps `shape` au point (x, z) de son repère ; -INF à côté. `ground` : hauteur
## du sol à cet endroit, dans le même repère, pour un corps qui y est posé.
static func top(shape: Array, x: float, z: float, ground := 0.0) -> float:
	var out := -INF
	for b: Array in shape:
		var c: Vector3 = b[0]
		var h: Vector3 = b[1]
		var k := 1.0 - pow((x - c.x) / h.x, 2) - pow((z - c.z) / h.z, 2)
		if k > 0.0:
			out = maxf(out, c.y + h.y * sqrt(k) + ground)
	return out


## Le même dans le monde ; `place` : GreatRoute.transform_at. `floor_y` : hauteur du sol à
## cet endroit, INF s'il ne compte pas (la tortue flotte).
static func top_at(shape: Array, place: Transform3D, x: float, z: float, floor_y := INF) -> float:
	var l := place.affine_inverse() * Vector3(x, place.origin.y, z)
	return place.origin.y + top(shape, l.x, l.z, 0.0 if floor_y == INF else floor_y - place.origin.y)


## Le bloc `cell` est-il gardé par le corps : dedans, ou jusqu'à WS.GREAT_KEEP_BELOW blocs
## sous le sol qui le porte (`floor_y`) ? Flottant (`floor_y` INF) : jusqu'à son ventre.
static func keeps(shape: Array, place: Transform3D, cell: Vector3i, floor_y := INF) -> bool:
	if floor_y == INF:
		var low := INF
		for b: Array in shape:
			low = minf(low, (b[0] as Vector3).y - _under(b))
		if cell.y + 1.0 <= place.origin.y + low:
			return false
	elif cell.y < floor_y - WS.GREAT_KEEP_BELOW:
		return false
	for d: Vector2 in [Vector2(0.5, 0.5), Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		if cell.y < top_at(shape, place, cell.x + d.x, cell.z + d.y, floor_y):
			return true
	return false


## Distance de `from` au corps le long de `dir` (unitaire), INF s'il n'est pas touché. Le
## sol y est pris plat : c'est une visée, pas un pas.
static func ray(shape: Array, place: Transform3D, from: Vector3, dir: Vector3) -> float:
	var inverse := place.affine_inverse()
	var o := inverse * from
	var v := inverse.basis * dir
	var out := INF
	for b: Array in shape:
		for up: bool in [true, false]: # le dessus et le dessous n'ont pas la même hauteur
			var h: Vector3 = b[1]
			if not up:
				h.y = _under(b)
			var p := (o - (b[0] as Vector3)) / h
			var q := v / h
			var a := q.length_squared()
			var m := p.dot(q)
			var c := p.length_squared() - 1.0
			if c <= 0.0 and (p.y >= 0.0) == up:
				return 0.0
			var disc := m * m - a * c
			if c > 0.0 and disc >= 0.0 and m < 0.0:
				var at := (-m - sqrt(disc)) / a
				if (p.y + q.y * at >= 0.0) == up:
					out = minf(out, at)
	return out
