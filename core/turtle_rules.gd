class_name TurtleRules
extends RefCounted
## Ce qui se refuse sur la tortue-île et autour d'elle : la même réponse chez le serveur et chez
## le joueur, d'après le même instant d'elle (TurtleMoment). Pure. Pour toutes ces règles, elle
## est à plat : ni houle, ni tangage.
##
## Rien ne la nomme tant que sa tête n'est pas tout à fait sortie : ce serait gâcher la surprise.

const WARM := "cet îlot est tiède"
const SHELL := "sa carapace est tiède"
const BACK := "son dos n'est pas un sol"
const NEAR := "trop près d'un îlot qui respire"
const NEAR_AWAKE := "trop près de la tortue-île"
## À la suite de NEAR : elle dort, c'est à lui de la faire partir.
const TOTEM_MORE := " : monte dessus, il s'en ira"
const GOING := "{summon_raft} appelle ton radeau quand tu veux. Et si tu sautes à l'eau, elle t'attend."


## Ce qui porte et arrête : sa nageoire ne compte que lorsqu'elle porte.
static func solid(m: TurtleMoment) -> Array:
	return GreatShape.turtle(m.side if m.bears else 0)


## Là où aucun radeau n'entre, dans son repère, vu de dessus et convexe : sa carapace tant
## qu'elle dort ; dès qu'elle remue, la place de sa tête et de ses nageoires. Celle qu'elle
## tend en quai passe au-dessus du pont : jamais un choc.
static func hull(m: TurtleMoment) -> PackedVector2Array:
	return GreatShape.outline() if m.awake > 0.0 else GreatShape.shell()


## Colonnes où l'on ne pose rien.
static func columns(m: TurtleMoment) -> Rect2i:
	return Rect2i(Vector2i(floori(m.place.origin.x), floori(m.place.origin.z)), Vector2i.ONE).grow(WS.GREAT_TURTLE_ROOM)


## Pourquoi le bloc `cell` ne se pose pas à cause d'elle ; "" : elle ne gêne pas. Le prendre ne
## la regarde jamais.
static func place_refusal(m: TurtleMoment, cell: Vector3i) -> String:
	if cell.y < WS.SEA_LEVEL - WS.GREAT_TURTLE_DEPTH or not columns(m).has_point(Vector2i(cell.x, cell.z)):
		return ""
	return touch(m, true) if GreatShape.fills(solid(m), m.place, cell) else near(m)


## Ce qu'on dit à qui la touche ; `placing` : il voulait y poser quelque chose.
static func touch(m: TurtleMoment, placing: bool) -> String:
	if m.awake < 1.0:
		return WARM
	return BACK if placing else SHELL


## Ce qu'on dit à qui bâtit trop près d'elle : un bloc, un totem, un pont.
static func near(m: TurtleMoment) -> String:
	return NEAR + TOTEM_MORE if m.awake < 1.0 else NEAR_AWAKE


## Place libre (blocs) entre elle, mise en `at`, et un radeau de forme `shape` : la plus grande
## que montrent les côtés de l'un et de l'autre, comme entre deux radeaux (RaftShape.hull_gap) ;
## négative : ils se chevauchent.
static func raft_gap(m: TurtleMoment, at: Transform3D, shape: RaftShape, pos: Vector3, yaw: float) -> float:
	return _gap(hull(m), at, shape.hull, pos, yaw)


static func _gap(line: PackedVector2Array, at: Transform3D, box: Rect2, pos: Vector3, yaw: float) -> float:
	var b := at.basis
	var hers := Transform2D(Vector2(b.x.x, b.x.z), Vector2(b.z.x, b.z.z), Vector2(at.origin.x, at.origin.z))
	var raft := RaftShape.plan_at(pos, yaw)
	# Les côtés du radeau, dans son repère à lui ; puis les siens, dans le sien.
	var low := Vector2.INF
	var high := -Vector2.INF
	for p in raft.affine_inverse() * (hers * line):
		low = low.min(p)
		high = high.max(p)
	var gap := maxf(maxf(low.x - box.end.x, box.position.x - high.x), maxf(low.y - box.end.y, box.position.y - high.y))
	var c := hers.affine_inverse() * (raft * PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]))
	for i in line.size():
		var out := (line[(i + 1) % line.size()] - line[i]).normalized()
		out = Vector2(out.y, -out.x) # vers dehors : le contour tourne de x vers z
		gap = maxf(gap, minf(minf(c[0].dot(out), c[1].dot(out)), minf(c[2].dot(out), c[3].dot(out))) - line[i].dot(out))
	return gap


## Pourquoi le bloc de plus `cell` d'un radeau de forme `shape` ne se pose pas à cause d'elle : sa
## coque serait à moins de WS.RAFT_HULL_MARGIN d'elle, et plus près qu'avant.
static func raft_refusal(m: TurtleMoment, shape: RaftShape, cell: Vector3i, pos: Vector3, yaw: float) -> String:
	var box := shape.hull.merge(Rect2(Vector2(cell.x + RaftShape.OFFSET.x, cell.z + RaftShape.OFFSET.z), Vector2.ONE))
	if box == shape.hull:
		return ""
	var line := hull(m)
	var gap := _gap(line, m.place, box, pos, yaw)
	return near(m) if gap < WS.RAFT_HULL_MARGIN and gap < _gap(line, m.place, shape.hull, pos, yaw) else ""
