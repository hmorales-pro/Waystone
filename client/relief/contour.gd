class_name ReliefContour
extends RefCounted
## Contour de ce que le sol montre d'un bloc, pour le repère de visée (TargetMarker) :
## calcul pur sur les morceaux de ReliefMesh.reperes, [sommets, normale, face (cells)].

const BORD_MIN := 0.002 # blocs : deux points plus proches n'en font qu'un


## Deux points par trait, relevés de `releve` blocs : le tour des morceaux, une seule fois.
## Un bord que deux d'entre eux partagent est au milieu du bloc, quelle que soit leur
## pente : la lèvre d'un trou est ronde, un trait la couperait en deux. Dans une pente
## raide, une seule face couvre plusieurs blocs : seule la part du bloc visé est cernée.
static func trace(morceaux: Array, releve: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for b: Array in tour(morceaux):
		out.append(b[0] + (b[2] as Vector3) * releve)
		out.append(b[1] + (b[2] as Vector3) * releve)
	return out


## Les mêmes traits : [bout, bout, normale du morceau qu'il borde].
static func tour(morceaux: Array) -> Array:
	var bords := []
	for m: Array in morceaux:
		var part: PackedVector3Array = m[0]
		for k in part.size():
			_un_bord(bords, part[k], part[(k + 1) % part.size()], m[1])
	return bords


## Ajoute le bord (a, b) à `bords` ; déjà là, un autre morceau le partage : il s'en va.
static func _un_bord(bords: Array, a: Vector3, b: Vector3, n: Vector3) -> void:
	if a.distance_to(b) < BORD_MIN:
		return
	for i in bords.size():
		if _meme_bord(bords[i][0], bords[i][1], a, b):
			bords.remove_at(i)
			return
	bords.append([a, b, n])


static func _meme_bord(p: Vector3, q: Vector3, a: Vector3, b: Vector3) -> bool:
	return (p.distance_to(b) < BORD_MIN and q.distance_to(a) < BORD_MIN) or (p.distance_to(a) < BORD_MIN and q.distance_to(b) < BORD_MIN)


## Vrai si (a, b) est un bord de ce contour : deux morceaux d'une face qui le partagent
## s'y touchent, ce n'est pas un bord de la face.
static func a_ce_bord(part: PackedVector3Array, a: Vector3, b: Vector3) -> bool:
	for k in part.size():
		if _meme_bord(part[k], part[(k + 1) % part.size()], a, b):
			return true
	return false
