class_name AnimalAim
extends RefCounted
## Visée d'une bête (jalon 10). Logique pure, partagée : le client cherche la
## bête sous le réticule (AnimalField.ray_hit), le serveur vérifie qu'elle est
## à portée de main (AnimalKeeper.touch_refusal).
##
## Une bête est une boîte orientée : ses pieds au milieu de la base (`feet`,
## la position plus Animals.body_lift, pour une bête qui nage à la surface),
## son cap (`yaw`, l'avant vers -z à 0, comme un radeau) et la taille de son
## espèce (`size` : largeur, hauteur, longueur).


## Distance (blocs) du départ du rayon à la boîte, INF s'il la manque ; 0 s'il
## part de dedans. `dir` : unitaire.
static func ray_distance(origin: Vector3, dir: Vector3, feet: Vector3, yaw: float, size: Vector3) -> float:
	var from := _to_box(origin - feet, yaw)
	var along := _to_box(dir, yaw)
	var lo := _low(size)
	var hi := _high(size)
	var enter := 0.0
	var leave := INF
	for axis in 3:
		if is_zero_approx(along[axis]):
			if from[axis] < lo[axis] or from[axis] > hi[axis]:
				return INF
			continue
		var a := (lo[axis] - from[axis]) / along[axis]
		var b := (hi[axis] - from[axis]) / along[axis]
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
	return enter if enter <= leave else INF


## Distance (blocs) de `point` au point le plus proche de la boîte, 0 dedans.
static func distance_to(point: Vector3, feet: Vector3, yaw: float, size: Vector3) -> float:
	var p := _to_box(point - feet, yaw)
	return p.distance_to(p.clamp(_low(size), _high(size)))


## Vecteur du monde dans le repère de la boîte.
static func _to_box(v: Vector3, yaw: float) -> Vector3:
	return v.rotated(Vector3.UP, -yaw)


static func _low(size: Vector3) -> Vector3:
	return Vector3(-size.x * 0.5, 0.0, -size.z * 0.5)


static func _high(size: Vector3) -> Vector3:
	return Vector3(size.x * 0.5, size.y, size.z * 0.5)
