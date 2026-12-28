class_name GreatShape
extends RefCounted
## Le corps d'une grande créature : à quelle hauteur il est sous un point. Une seule
## réponse pour marcher dessus, viser, refuser une pose ou un coup de pioche, arrêter un
## radeau (docs/plan_creatures.md §5.4). Pur, dans le repère du corps : origine au sol (à
## la ligne d'eau pour la tortue), -z vers la tête. Le géant n'a aucun corps à heurter ;
## les petits de la tortue non plus.

## Boules aplaties [milieu, demi-tailles], prises sur les dessins retenus
## (tools/creatures/retenues.gd ; l'écart est testé).
const DRAGON_ASLEEP := [
	[Vector3(0.0, 0.0, 0.2), Vector3(5.7, 2.5, 5.9)],
	[Vector3(0.2, 1.0, 1.6), Vector3(4.4, 2.3, 3.4)]]
const TURTLE := [[Vector3(0.0, -0.3, 0.0), Vector3(6.0, 2.7, 7.6)]]


## Les boules de `key` pendant `activity` ; vide : rien à heurter.
static func of(key: String, activity: int) -> Array:
	match key:
		GreatBeasts.DRAGON:
			return DRAGON_ASLEEP if activity == GreatRoute.Activity.ASLEEP else []
		GreatBeasts.TURTLE:
			return TURTLE
	return []


## Dessus du corps `shape` au point (x, z) de son repère ; -INF à côté. `ground` : hauteur
## du sol à cet endroit, dans le même repère : endormi, chaque anneau du dragon est posé
## sur le sol qu'il a sous lui.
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
## sous le sol qui le porte (`floor_y`) ?
static func keeps(shape: Array, place: Transform3D, cell: Vector3i, floor_y: float) -> bool:
	if cell.y < floor_y - WS.GREAT_KEEP_BELOW:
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
		var h: Vector3 = b[1]
		var p := (o - (b[0] as Vector3)) / h
		var q := v / h
		var a := q.length_squared()
		var m := p.dot(q)
		var c := p.length_squared() - 1.0
		if c <= 0.0:
			return 0.0
		var disc := m * m - a * c
		if disc >= 0.0 and m < 0.0:
			out = minf(out, (-m - sqrt(disc)) / a)
	return out
