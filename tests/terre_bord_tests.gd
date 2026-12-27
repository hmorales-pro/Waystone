extends RefCounted
## Tests de la terre remuée, ce qui se tient à son bord : le repère de visée
## (client/relief/contour.gd), l'herbe, les rochers de filon, la halte, l'arbre abattu et
## ses copeaux. Appelés par tests/run_tests.gd dont ils emploient les outils (`t`).
## --only=terre.


var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("terre : le contour d'un bloc visé, sans trait au travers", _test_outline)
	t._test("terre : une face à la fois sous le lavis", _test_facing)


## Un carré en deux triangles n'a que ses quatre bords ; celui que deux faces du bloc
## partagent n'est pas de son tour, qu'elles se prolongent ou qu'elles soient d'équerre.
func _test_outline() -> void:
	var a := Vector3.ZERO
	var b := Vector3.RIGHT
	var c := Vector3(1, 0, 1)
	var d := Vector3.BACK
	var flat := [[PackedVector3Array([a, b, c]), Vector3.UP, 1], [PackedVector3Array([a, c, d]), Vector3.UP, 1]]
	t.check(ReliefContour.trace(flat, 0.0).size() == 8, "un carré en deux triangles : quatre traits")
	var lifted := ReliefContour.trace(flat, 0.25)
	t.check(Array(lifted).all(func(p: Vector3) -> bool: return is_equal_approx(p.y, 0.25)), "relevé d'un quart de bloc")
	for side: Array in [[Vector3(1, -0.3, 0), "en pente douce"], [Vector3(0, -1, 0), "d'équerre"], [Vector3(-0.2, -0.6, 0), "en surplomb"]]:
		var n := Vector3.FORWARD.cross(side[0]).normalized()
		var next := [PackedVector3Array([b, b + side[0], c + side[0], c]), n, 2]
		var lines := ReliefContour.trace(flat + [next], 0.0)
		t.check(lines.size() == 12 and not _has_line(lines, b, c), "une face voisine %s : le tour des deux, rien entre elles" % side[1])


func _has_line(lines: PackedVector3Array, a: Vector3, b: Vector3) -> bool:
	for i in range(0, lines.size(), 2):
		if lines[i].is_equal_approx(a) and lines[i + 1].is_equal_approx(b) or lines[i].is_equal_approx(b) and lines[i + 1].is_equal_approx(a):
			return true
	return false


# --- Les lieux --------------------------------------------------------------------------

## Le premier pré plat de neuf blocs sur neuf, sans arbre : la case au-dessus de son milieu.
func _meadow(shape: WorldShape) -> Vector3i:
	for c: Vector2i in t._shown_sites(shape, 4000, 12):
		var h := shape.surface_height(c.x, c.y)
		var good := true
		for i in 81:
			var q := Vector2i(c.x - 4 + i % 9, c.y - 4 + i / 9)
			good = good and shape.column(q.x, q.y).x == h and shape.column(q.x, q.y).z == Blocks.GRASS and shape.block_at(q.x, h, q.y) == Blocks.AIR
		if good:
			return Vector3i(c.x, h, c.y)
	return Vector3i.ZERO


## Les modifications `changes` : [place depuis `at`, bloc].
func _worked(shape: WorldShape, at: Vector3i, changes: Array) -> ChunkEdits:
	var edits := ChunkEdits.new()
	for c: Array in changes:
		var p: Vector3i = at + (c[0] as Vector3i)
		edits.set_block(p, c[1], shape.block_at(p.x, p.y, p.z))
	return edits


## Un carré de `side` cases, `deep` blocs ôtés (ou posés, si `deep` est négatif).
func _patch(corner: Vector2i, side: Vector2i, deep: int, id := Blocks.AIR) -> Array:
	var out := []
	for i in side.x * side.y:
		for y in absi(deep):
			out.append([Vector3i(corner.x + i % side.x, -1 - y if deep > 0 else y, corner.y + i / side.x), id])
	return out


# --- Le repère --------------------------------------------------------------------------

## Au bord d'un trou, on vise le dessus ou la paroi d'un bloc : le lavis ne couvre que
## ce côté-là, et le trait fait le tour de tout ce qu'on en voit.
func _test_facing() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var at := _meadow(shape)
	var edits := _worked(shape, at, _patch(Vector2i.ZERO, Vector2i.ONE, 1))
	var key := Vector2i(floori(at.x / 16.0), floori(at.z / 16.0))
	var side := Vector3i(-1, 0, 0) # le bloc d'à côté se montre au trou de ce côté-là
	if posmod(at.x, 16) == 15:
		side = Vector3i(1, 0, 0)
	var ground := ReliefMesh.new()
	ground.build(shape, edits, key)
	var cell := at + Vector3i.DOWN - side - Vector3i(ground.x0, 0, ground.z0)
	var pieces := ground.reperes(cell)
	var top := TargetMarker.facing(ground, pieces, Vector3i.UP)
	var wall := TargetMarker.facing(ground, pieces, side)
	t.check(not top.is_empty() and not wall.is_empty() and top.size() + wall.size() <= pieces.size(),
		"le bloc au bord : %d morceaux, %d dessus, %d dans la paroi" % [pieces.size(), top.size(), wall.size()])
	t.check(TargetMarker.facing(ground, pieces, Vector3i.DOWN).size() == pieces.size(), "aucun morceau tourné par là : tous")
	var ends := {}
	var lines := ground.contour(cell, 0.0)
	for p in lines:
		var k := Vector3i((p * 200.0).round())
		ends[k] = ends.get(k, 0) + 1
	t.check(lines.size() > 8 and ends.values().all(func(n: int) -> bool: return n % 2 == 0), "un seul trait fermé autour de ce qu'on voit (%d bouts)" % lines.size())
	# Au travers des herbes, le trait dit quelle face il borde : le bas de la paroi, que le
	# bloc cache lui-même, ne barre pas son dessus (target_marker.gdshaderinc : BEHIND).
	var sides := PackedVector3Array(ReliefContour.tour(pieces).map(func(e: Array) -> Vector3: return e[2]))
	var tints := func(m: ArrayMesh) -> PackedColorArray: return m.surface_get_arrays(1)[Mesh.ARRAY_COLOR]
	var said: PackedColorArray = tints.call(TargetMarker.build(lines, true, [], PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), sides))
	var right := sides.size() == lines.size() / 2 and not said.is_empty()
	for c in said:
		var n := Vector3(c.r, c.g, c.b) * 2.0 - Vector3.ONE
		right = right and c.a > 0.99 and Array(sides).any(func(v: Vector3) -> bool: return v.distance_to(n) < 0.02)
	t.check(right, "le trait que l'on devine sait sa face (%d sommets)" % said.size())
	t.check(Array(tints.call(TargetMarker.build(lines, true))).all(func(c: Color) -> bool: return c.a == 0.0), "sans elle, il se devine de partout")
