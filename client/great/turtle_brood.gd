class_name TurtleBrood
extends RefCounted
## Les trois petits de la tortue-île : où ils sont, d'après leur mère seule. En file derrière
## elle quand elle avance, serrés contre son flanc quand elle s'arrête ; jamais dans elle, ni
## l'un dans l'autre. Un décor : ils ne portent ni n'arrêtent personne. Pur.

const SIZES: Array[float] = [0.44, 0.34, 0.26]
## Blocs derrière leur mère, en route ; et au repos, dans son repère [x, z, cap].
const FILE: Array[float] = [14.2, 21.8, 27.8]
const NEST := [[-9.6, 5.6, -0.16], [-4.4, 12.0, 0.22], [-10.9, 12.3, -0.38]]
## Place d'un corps, tête et queue comprises : demi-largeur, demi-longueur, à la taille de la mère.
const ROOM := Vector2(6.4, 9.2)
const NOSE := 1.4 # de combien son milieu est devant celui du dos
const TOP := 7.6 # le haut de leur arbre au-dessus de l'eau, à la taille de la mère (testé)


## Leurs places, taille comprise, dans le monde.
static func places(m: TurtleMoment) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var k := smoothstep(0.0, 1.0, m.swim)
	for i in 3:
		var nest: Array = NEST[i]
		var here := m.place * Transform3D(Basis(Vector3.UP, nest[2]), Vector3(nest[0], 0, nest[1]))
		var there := m.place * Transform3D(Basis(), Vector3([0.7, -0.6, 0.5][i], 0, FILE[i]))
		if m.trail.is_valid():
			var p: Array = m.trail.call(FILE[i])
			var turn := Basis(Vector3.UP, p[1])
			there = Transform3D(turn, (p[0] as Vector3) + turn * Vector3([0.7, -0.6, 0.5][i], 0, 0))
		var yaw := lerp_angle(here.basis.get_euler().y, there.basis.get_euler().y, k)
		out.append(Transform3D(Basis(Vector3.UP, yaw), here.origin.lerp(there.origin, k)))
	part(out, m.place)
	for i in 3:
		out[i].origin.y = m.place.origin.y
		out[i].basis = out[i].basis.scaled(Vector3.ONE * SIZES[i])
	return out


## Écarte ceux qui se touchent, et de leur mère : le plus gros garde sa place. Sans échelle.
static func part(all: Array[Transform3D], mother: Transform3D) -> void:
	for turn in 6:
		for i in all.size():
			_leave(all, i, mother, 1.0)
			for j in i:
				_leave(all, i, all[j], SIZES[j])


static func _leave(all: Array[Transform3D], i: int, other: Transform3D, size: float) -> void:
	var gap := apart(all[i], SIZES[i], other, size)
	if gap < 0.0:
		var away := all[i] * Vector3(0, 0, -NOSE * SIZES[i]) - other * Vector3(0, 0, -NOSE * size)
		away.y = 0.0
		all[i].origin += (away.normalized() if away.length() > 0.01 else other.basis.x.normalized()) * minf(-gap + 0.02, 0.8)


## Ce qui sépare deux corps (blocs, négatif : l'un dans l'autre), chacun pris en ovale.
static func apart(a: Transform3D, a_size: float, b: Transform3D, b_size: float) -> float:
	var from := a * Vector3(0, 0, -NOSE * a_size)
	var to := b * Vector3(0, 0, -NOSE * b_size)
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	if way.length() < 0.01:
		return -1.0
	return way.length() - _reach(a, way.normalized()) * a_size - _reach(b, -way.normalized()) * b_size


## Ce qui le sépare (blocs) d'un rectangle `r` posé en `at`, vus de dessus : un radeau, un
## nageur ; négatif, l'un est sur l'autre. `small` : sa place, sans échelle.
static func gap(small: Transform3D, size: float, r: Rect2, at: Transform2D) -> float:
	var from := small * Vector3(0, 0, -NOSE * size)
	var near := at * (at.affine_inverse() * Vector2(from.x, from.z)).clamp(r.position, r.end)
	var way := Vector3(near.x - from.x, 0, near.y - from.z)
	if way.length() < 0.01:
		return -ROOM.x * size
	return way.length() - _reach(small, way.normalized()) * size


static func _reach(t: Transform3D, way: Vector3) -> float:
	var d := t.basis.orthonormalized().inverse() * way
	return 1.0 / Vector2(d.x / ROOM.x, d.z / ROOM.y).length()
