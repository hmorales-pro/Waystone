extends RefCounted
## Tests de la terre remuée, ce qui se tient à son bord : le repère de visée
## (client/relief/contour.gd), l'herbe, les rochers de filon, la halte, l'arbre abattu et
## ses copeaux. Appelés par tests/run_tests.gd dont ils emploient les outils (`t`).
## --only=terre.

const Carte := preload("res://client/allure/peint/carte.gd")
const Halte := preload("res://client/allure/peint/halte.gd")
const Greve := preload("res://client/allure/peint/greve.gd")
## Un brin, ou ce qui retombe, plus loin que cela du sol montré se verrait (blocs).
const BLADE_GAP := 0.1

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("terre : aucun brin d'herbe en l'air autour d'un trou, d'une butte, sur une motte", _test_blades)
	t._test("terre : un rocher de filon descend au bord d'un trou, jamais sur un sol intact", _test_rock_settles)
	t._test("terre : les pierres d'une tranchée posées sur le sol montré", _test_trench_stones)
	t._test("terre : un tronc échoué s'en va quand on creuse sous son bout", _test_driftwood)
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


## Distance de `p` au sol montré `g`.
func _gap(g: ShownGround, p: Vector3) -> float:
	var q := p - Vector3(g.x0, 0, g.z0)
	var best := INF
	for i in range(0, g.pos.size(), 3):
		var a := g.pos[i]
		var b := g.pos[i + 1]
		var c := g.pos[i + 2]
		if minf(minf(a.x, b.x), c.x) - q.x > best or q.x - maxf(maxf(a.x, b.x), c.x) > best:
			continue
		var n := (b - a).cross(c - a)
		if n.length_squared() > 1e-10:
			var f := q - n * (q - a).dot(n) / n.length_squared()
			if (b - a).cross(f - a).dot(n) >= 0.0 and (c - b).cross(f - b).dot(n) >= 0.0 and (a - c).cross(f - c).dot(n) >= 0.0:
				best = minf(best, q.distance_to(f))
				continue
		for e: Array in [[a, b], [b, c], [c, a]]:
			best = minf(best, q.distance_to(Geometry3D.get_closest_point_to_segment(q, e[0], e[1])))
	return best


# --- L'herbe ----------------------------------------------------------------------------

## La carte que lit l'herbe (un point par bloc) contre le sol montré : aux endroits où un
## brin peut pousser, son pied est au sol. Vingt-cinq points par bloc, sur six blocs de côté.
func _test_blades() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var at := _meadow(shape)
	t.check(at != Vector3i.ZERO, "un pré plat")
	var corner := Vector2i(at.x, at.z) - Vector2i.ONE * 40
	for site: Array in [["un bloc retiré", _patch(Vector2i.ZERO, Vector2i.ONE, 1)], ["un trou de trois", _patch(Vector2i.ZERO, Vector2i.ONE, 3)],
			["une fosse", _patch(-Vector2i.ONE, Vector2i(3, 3), 2)], ["une tranchée", _patch(Vector2i(0, -2), Vector2i(1, 5), 1)],
			["un bloc de terre posé", _patch(Vector2i.ZERO, Vector2i.ONE, -1, Blocks.DIRT)],
			["une motte d'herbe posée", _patch(Vector2i.ZERO, Vector2i.ONE, -1, Blocks.GRASS)],
			["une rangée de mottes", _patch(Vector2i(-1, 0), Vector2i(3, 1), -1, Blocks.GRASS)]]:
		var edits := _worked(shape, at, site[1])
		var out := {}
		Carte._peindre(shape, edits, corner, out)
		var map: Image = out["image"]
		var g := ShownGround.new()
		g.read(shape, edits, at.x - 4, at.z - 4, 9)
		g.build_faces()
		var blades := 0
		var on_top := 0
		var worst := 0.0
		for i in 30 * 30:
			var p := Vector2(at.x - 3 + (i % 30 + 0.5) / 5.0, at.z - 3 + (i / 30 + 0.5) / 5.0)
			var u := p - Vector2(corner) - Vector2.ONE * 0.5
			var k := Vector2i(u.floor())
			var f := u - u.floor()
			var c := map.get_pixelv(k).lerp(map.get_pixelv(k + Vector2i(1, 0)), f.x).lerp(
				map.get_pixelv(k + Vector2i(0, 1)).lerp(map.get_pixelv(k + Vector2i(1, 1)), f.x), f.y)
			var blade := Carte.brin(c)
			if blade.x < 0.15:
				continue
			blades += 1
			var foot := Vector3(p.x, blade.y + WS.SEA_LEVEL, p.y)
			on_top += int(foot.y > at.y + 0.5)
			worst = maxf(worst, _gap(g, foot))
		t.check(blades > 200 and worst < BLADE_GAP, "%s : %d pieds, au pire à %.2f bloc du sol" % [site[0], blades, worst])
		if (site[0] as String).contains("motte"):
			t.check(on_top > 0, "%s : verte dessus (%d pieds)" % [site[0], on_top])


# --- Les rochers ------------------------------------------------------------------------

func _test_rock_settles() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var at := _meadow(shape)
	var heading := WS.VEIN_CAPS / 8 # en biais : son bout sort des cinq blocs qui le portent
	var way := Vector2.from_angle(VeinSites.heading_angle(heading))
	var end := Vector3i(signi(roundi(way.x)), -1, signi(roundi(way.y)))
	var around := [end, end + Vector3i.DOWN]
	var rock := {"pos": at, "heading": heading, "rank": 0}
	var middle := Vector2(at.x + 0.5, at.z + 0.5)
	var ground := 0.0
	var places: Array[Transform3D] = []
	for dug in 2:
		var world := World.new()
		world.shape = shape
		world.edits = _worked(shape, at, around.map(func(p: Vector3i) -> Array: return [p, Blocks.AIR]) if dug else [])
		t.check(VeinRocks.shows(world.edits, [] as Array[Vector3i], rock), "%s : il se montre toujours" % ["sol intact", "creusé à son bout"][dug])
		world.relief = ReliefView.new()
		places.append(VeinField.placement(world, at, heading))
		if dug == 0:
			ground = VeinField._ground(world, middle, at.y)
		world.relief.free()
		world.relief = null
		places.append(VeinField.placement(world, at, heading))
		world.free()
	var sinks := [places[0].origin.y, places[2].origin.y]
	t.check(absf(sinks[0] - ground + VeinField.SINK) < 0.001, "sur un pré intact, à sa place d'avant (à %.2f près)" % (ground - VeinField.SINK - sinks[0]))
	t.check(sinks[1] < sinks[0] - 0.2 and sinks[1] > sinks[0] - VeinField.SINK_MOST - 0.5, "au bord d'un trou, il descend de %.2f" % (sinks[0] - sinks[1]))
	t.check(places[1].is_equal_approx(places[3]) or absf(places[1].origin.y - places[3].origin.y) < 0.01, "sur les cubes, il garde sa place")


# --- La halte ---------------------------------------------------------------------------

## Une tranchée à trois cases d'un mur : ses pierres touchent le sol montré, et la
## tranchée reste ouverte.
func _test_trench_stones() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var at := _meadow(shape)
	var changes := _patch(Vector2i(0, -2), Vector2i(1, 6), 1)
	for z in range(0, 3):
		for y in 2:
			changes.append([Vector3i(2, y, z), Blocks.PLANKS])
	var edits := _worked(shape, at, changes)
	var place: Variant = Halte.Lieu.new()
	place.shape = shape
	place.edits = edits
	place.b = edits.collect_columns(Vector2i(at.x, at.z) - Vector2i.ONE * 20, Vector2i(at.x, at.z) + Vector2i.ONE * 20)
	for z in range(0, 3):
		place.emprise[Vector2i(at.x + 2, at.z + z)] = true
	var stones := Stones.new(1)
	Halte._talus(place, stones, Vector2i(at.x, at.z), 40)
	var g := ShownGround.new()
	g.read(shape, edits, at.x - 5, at.z - 5, 11)
	g.build_faces()
	var worst := -INF
	var wide := 0.0
	for s: Array in stones.all:
		var c: Vector3 = s[0]
		var r: Vector3 = s[1]
		worst = maxf(worst, c.y - r.y - g.floor_below(c.x, c.z, at.y + 3.0))
		wide = maxf(wide, r.x)
	t.check(not stones.all.is_empty() and worst < 0.0, "%d pierres, toutes prises dans le sol (la moins : %.2f)" % [stones.all.size(), worst])
	t.check(wide < 0.45 and stones.all.size() <= 24, "assez petites (%.2f) pour que la tranchée reste une tranchée" % wide)


class Stones extends "res://client/allure/peint/roches.gd":
	var all := [] # [milieu, demi-axes]

	func bloc(centre: Vector3, axes: Vector3, _plans: int, _niveau: int, _couleur: Color, _rude := 0.62) -> Bloc:
		all.append([centre, axes])
		return null


## Un tronc couché dépasse du rond où l'on regarde si rien n'a changé.
func _test_driftwood() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var at := _meadow(shape)
	var place := Transform3D(Basis.IDENTITY, Vector3(at) + Vector3(0.5, 0, 0.5))
	var box: AABB = Greve.maillage(Greve.Sorte.TRONC, 0).get_aabb()
	t.check(Greve.repose(_worked(shape, at, []), shape, place, Greve.RAYON_TRONC), "un sol intact le porte")
	for x: float in [box.position.x, box.end.x]:
		var cell := Vector3i(floori(0.5 + x * 0.9), 0, 0)
		t.check(not Greve.repose(_worked(shape, at, [[cell + Vector3i.DOWN, Blocks.AIR]]), shape, place, Greve.RAYON_TRONC),
			"un trou sous son bout, à %d blocs : il s'en va" % cell.x)
	t.check(Greve.repose(_worked(shape, at, [[Vector3i(0, -1, 4), Blocks.AIR]]), shape, place, Greve.RAYON_TRONC), "un trou à quatre blocs de côté : il reste")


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
