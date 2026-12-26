class_name ReliefContour
extends RefCounted
## Contour de ce que le sol montre d'un bloc, pour le repère de visée (TargetMarker) :
## calcul pur sur les morceaux de ReliefMesh.reperes, [sommets, normale, face (cells)].

const FONDU := 0.6 # produit des normales de deux faces qui se fondent
const BORD_MIN := 0.002 # blocs : deux points plus proches n'en font qu'un


## Deux points par trait, relevés de `releve` blocs. Dans une pente raide, une seule face
## couvre plusieurs blocs : seule la part du bloc visé est cernée, jamais ses coins
## cachés, dont les traits couraient au travers de la pente.
static func trace(morceaux: Array, releve: float) -> PackedVector3Array:
	var faces := {} # face (cells) -> ses morceaux
	for m: Array in morceaux:
		(faces.get_or_add(m[2], []) as Array).append(m)
	var traits := []
	for face: int in faces:
		var bords := [] # [a, b, normale] qu'aucun autre morceau de la face ne partage
		for m: Array in faces[face]:
			var part: PackedVector3Array = m[0]
			for k in part.size():
				_un_bord(bords, part[k], part[(k + 1) % part.size()], m[1], true)
		for b: Array in bords:
			_un_bord(traits, b[0], b[1], b[2], false)
	var out := PackedVector3Array()
	for b: Array in traits:
		out.append(b[0] + (b[2] as Vector3) * releve)
		out.append(b[1] + (b[2] as Vector3) * releve)
	return out


## Ajoute le bord (a, b) ; déjà là, il reste seul, ou s'en va si `annule` ou si les deux
## faces s'y fondent (le bord arrondi d'un trou n'a pas d'arête à montrer).
static func _un_bord(bords: Array, a: Vector3, b: Vector3, n: Vector3, annule: bool) -> void:
	if a.distance_to(b) < BORD_MIN:
		return
	for i in bords.size():
		if _meme_bord(bords[i][0], bords[i][1], a, b):
			if annule or n.dot(bords[i][2]) > FONDU:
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
