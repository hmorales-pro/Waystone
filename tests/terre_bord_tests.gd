extends RefCounted
## Tests de la terre remuée, ce qui se tient à son bord : le repère de visée
## (client/relief/contour.gd), l'herbe, les rochers de filon. Appelés par
## tests/run_tests.gd dont ils emploient les outils (`t`). --only=terre.

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("terre : le contour d'un bloc visé, sans couture ni arête fondue", _test_outline)


## Un carré en deux triangles n'a que ses quatre bords ; le bord d'une face voisine
## presque dans le même plan disparaît, celui d'une face d'équerre reste, une fois.
func _test_outline() -> void:
	var a := Vector3.ZERO
	var b := Vector3.RIGHT
	var c := Vector3(1, 0, 1)
	var d := Vector3.BACK
	var flat := [[PackedVector3Array([a, b, c]), Vector3.UP, 1], [PackedVector3Array([a, c, d]), Vector3.UP, 1]]
	t.check(ReliefContour.trace(flat, 0.0).size() == 8, "un carré en deux triangles : quatre traits")
	var lifted := ReliefContour.trace(flat, 0.25)
	t.check(Array(lifted).all(func(p: Vector3) -> bool: return is_equal_approx(p.y, 0.25)), "relevé d'un quart de bloc")
	var slope := [PackedVector3Array([b, Vector3(2, -0.3, 0), Vector3(2, -0.3, 1), c]), Vector3(0.3, 1, 0).normalized(), 2]
	t.check(ReliefContour.trace(flat + [slope], 0.0).size() == 12, "une face qui la prolonge en pente douce : le bord commun s'en va")
	var wall := [PackedVector3Array([b, Vector3(1, -1, 0), Vector3(1, -1, 1), c]), Vector3.RIGHT, 3]
	t.check(ReliefContour.trace(flat + [wall], 0.0).size() == 14, "une face d'équerre : l'arête reste, tracée une fois")
