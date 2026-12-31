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
## Côtés du contour de sa carapace (shell).
const SHELL_SIDES := 16
## Le tronc de son arbuste, qui arrête et se vise sans porter : [pied, haut, rayon] ; et le
## point que l'on regarde sur sa tête sortie, entre ses yeux. Pris sur son dessin (testé).
const TRUNK := [Vector3(-0.72, 2.2, 1.70), Vector3(-0.42, 4.0, 2.32), 0.28]
const FACE := Vector3(0.0, 2.4, -9.7)
## Où l'on regarde un bloc vu de dessus : son milieu et ses coins.
const CELL_POINTS: Array[Vector2] = [Vector2(0.5, 0.5), Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]
## On remet quelqu'un sur un dos (onto) là où il monte à moins de 45°, en avançant de tant.
const ONTO_STEP := 0.25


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
	for d in CELL_POINTS:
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


# --- La tortue-île : ce qui flotte, porte et se frôle -----------------------------------
# Pour elle, jamais `keeps` : tout ce qui est sous la mer y serait gardé.

## Sa seule carapace au ras de l'eau, vue de dessus (x, z) : là où un radeau s'arrête tant
## qu'elle dort. Convexe, dans le même sens qu'outline ; elle y tient tout entière.
static func shell() -> PackedVector2Array:
	var c: Vector3 = TURTLE[0][0]
	var h := _waterline(TURTLE[0]) / cos(PI / SHELL_SIDES)
	var out := PackedVector2Array()
	for i in SHELL_SIDES:
		out.append(Vector2(c.x, c.z) + Vector2.from_angle(TAU * i / SHELL_SIDES) * h)
	return out


## Demi-tailles (x, z) de la boule `ball` au ras de l'eau ; zéro : elle n'y touche pas.
static func _waterline(ball: Array) -> Vector2:
	var c: Vector3 = ball[0]
	var h: Vector3 = ball[1]
	var k := 1.0 - pow(c.y / (h.y if c.y < 0.0 else _under(ball)), 2)
	return Vector2(h.x, h.z) * sqrt(k) if k > 0.0 else Vector2.ZERO


## Écart à plat entre des `points` du monde (x, z) et le corps au ras de l'eau ; négatif :
## l'un d'eux y est. Sa nageoire en quai passe au-dessus de l'eau et ne compte pas.
static func clearance(shape: Array, place: Transform3D, points: PackedVector2Array) -> float:
	var inverse := place.affine_inverse()
	var out := INF
	for b: Array in shape:
		var h := _waterline(b)
		if h == Vector2.ZERO:
			continue
		for p in points:
			var l := inverse * Vector3(p.x, place.origin.y, p.y) - (b[0] as Vector3)
			var d := Vector2(l.x, l.z)
			var r := (d / h).length() # 1 : sur le bord, dans la direction de `d`
			out = minf(out, d.length() * (1.0 - 1.0 / r) if r > 0.001 else -minf(h.x, h.y))
	return out


## Ce point de son repère est-il dans ce corps, qui flotte ?
static func holds(shape: Array, local: Vector3) -> bool:
	for b: Array in shape:
		var l := local - (b[0] as Vector3)
		var h: Vector3 = b[1]
		if (l / Vector3(h.x, h.y if l.y >= 0.0 else _under(b), h.z)).length_squared() < 1.0:
			return true
	return false


## Le bloc `cell` entre-t-il dans ce corps, qui flotte ?
static func fills(shape: Array, place: Transform3D, cell: Vector3i) -> bool:
	var inverse := place.affine_inverse()
	for b: Array in shape:
		var c: Vector3 = b[0]
		var h: Vector3 = b[1]
		for d in CELL_POINTS:
			var l := inverse * Vector3(cell.x + d.x, cell.y, cell.z + d.y) - c
			var k := 1.0 - pow(l.x / h.x, 2) - pow(l.z / h.z, 2)
			if k > 0.0 and l.y < h.y * sqrt(k) and l.y + 1.0 > -_under(b) * sqrt(k):
				return true
	return false


## Les pieds en `local` (son repère) sont-ils portés ? D'un peu sous son dos jusqu'à `up`
## au-dessus ; INF : déjà dessus, un saut n'est pas un départ. Au bord, son corps rond s'appuie
## encore quand ses pieds en dépassent, et ils sont alors plus bas.
static func carries(shape: Array, local: Vector3, up := WS.RAFT_ABOARD_HEIGHT) -> bool:
	if _bears(shape, local, up):
		return true
	if top(shape, local.x, local.z) > -INF:
		return false
	for b: Array in shape:
		var middle := Vector2(b[0].x, b[0].z)
		var at := Vector2(local.x, local.z).move_toward(middle, WS.PLAYER_RADIUS)
		if _bears([b], Vector3(at.x, local.y + WS.PLAYER_RADIUS, at.y), up + WS.PLAYER_RADIUS):
			return true
	return false


static func _bears(shape: Array, local: Vector3, up: float) -> bool:
	var y := top(shape, local.x, local.z)
	return y > -INF and local.y >= y - WS.RAFT_DECK_TOLERANCE and local.y <= y + up


## `local` s'il est porté ; sinon le premier point, en allant vers le milieu du premier
## morceau, où l'on tient debout.
static func onto(shape: Array, local: Vector3) -> Vector3:
	if _bears(shape, local, WS.RAFT_ABOARD_HEIGHT):
		return local
	var middle := Vector2(shape[0][0].x, shape[0][0].z)
	var at := Vector2(local.x, local.z)
	while at != middle:
		if stands(shape, at):
			break
		at = at.move_toward(middle, ONTO_STEP)
	return Vector3(at.x, top(shape, at.x, at.y), at.y)


## Tient-on debout en `at` (x, z) sur le premier morceau, sans glisser ?
static func stands(shape: Array, at: Vector2) -> bool:
	var y := top(shape, at.x, at.y)
	var next := at.move_toward(Vector2(shape[0][0].x, shape[0][0].z), ONTO_STEP)
	return y > 0.0 and top(shape, next.x, next.y) - y <= ONTO_STEP


## Sa nageoire en quai, seule ; vide si elle n'en tend pas.
static func fin(side: int) -> Array:
	return turtle(side).slice(1)


static func trunk() -> Array:
	return TRUNK


static func face() -> Vector3:
	return FACE
