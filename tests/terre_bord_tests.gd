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
const CHIP_GAP := 0.06
const FILM := 0.05 # blocs : moins d'eau que cela sur le sable ne se voit pas

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("terre : aucun brin d'herbe en l'air autour d'un trou, d'une butte, sur une motte", _test_blades)
	t._test("terre : un rocher de filon descend au bord d'un trou, jamais sur un sol intact", _test_rock_settles)
	t._test("terre : les pierres d'une tranchée posées sur le sol montré", _test_trench_stones)
	t._test("terre : un tronc échoué s'en va quand on creuse sous son bout", _test_driftwood)
	t._test("terre : entre un ouvrage et le sol, pas un doigt d'écart", _test_no_gap)
	t._test("terre : au bord d'un trou de la grève, l'eau s'arrête où s'arrête le sol", _test_shore_water)
	t._test("terre : au bord d'un trou que touche la mer, l'eau descend jusqu'à son pied", _test_leaning_water)
	t._test("terre : autour d'un tas posé dans l'eau, la mer est entière", _test_heap_water)
	t._test("terre : le contour d'un bloc visé, sans trait au travers", _test_outline)
	t._test("terre : une face à la fois sous le lavis", _test_facing)
	t._test("terre : une souche dit à son pinceau où est son pied, seule ou rangée", _test_roots)
	t._test("terre : l'arbre abattu ne s'enfonce pas dans un trou étroit, son bois disparaît au fond d'un large", _test_felled)
	t._test("terre : copeaux et feuilles retombent sur le sol montré", _test_chips)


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


# --- Ce qu'on bâtit, l'eau ----------------------------------------------------------------

## Le sol ne dessine rien contre un ouvrage, ni l'ouvrage contre lui : là où il s'ouvre, un
## coin d'ouvrage est au même point, et l'image ne le fait pas onduler (OuvrageMesh.TENU).
func _test_no_gap() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var at := _meadow(shape)
	var pit := _patch(Vector2i(-1, -1), Vector2i(4, 3), 2)
	var works := {
		"une fosse à moitié couverte": pit + [Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)].map(
			func(c: Vector2i) -> Array: return [Vector3i(c.x, -1, c.y), Blocks.PLANKS]),
		"un mur dans une tranchée": _patch(Vector2i(-2, 0), Vector2i(5, 1), 1) + range(3).map(
			func(y: int) -> Array: return [Vector3i(0, y - 1, 0), Blocks.BRICKS]),
		"un sol de pierre taillée": range(6).map(func(i: int) -> Array: return [Vector3i(i % 3, -1, i / 3), Blocks.CUT_STONE]),
	}
	for name: String in works:
		var relief := ReliefMesh.new()
		relief.build(shape, _worked(shape, at, works[name]), ReliefView.key_of(at.x, at.z))
		var held := {}
		var loose := 0
		for i in relief.ouvrage.p0.size():
			var info := relief.ouvrage.k0[i]
			var p := relief.ouvrage.p0[i]
			if info & 0xFF == OuvrageMesh.Genre.TOIT:
				continue
			if info & OuvrageMesh.TENU == OuvrageMesh.TENU:
				held[Vector3i((p * 1000.0).round())] = true
				loose += int(p != p.round())
		var ends := {}
		for f in relief.cells.size():
			for k in 3:
				var a := Vector3i((relief.pos[f * 3 + k] * 1000.0).round())
				var b := Vector3i((relief.pos[f * 3 + (k + 1) % 3] * 1000.0).round())
				var e := [a, b] if a < b else [b, a]
				ends[e] = ends.get(e, 0) + 1
		var open := 0
		var apart := 0
		for e: Array in ends:
			var m := (Vector3(e[0]) + Vector3(e[1])) / 2000.0
			if ends[e] == 1 and minf(m.x, m.z) > 1.0 and maxf(m.x, m.z) < ReliefMesh.SIZE - 1.0: # pas le bord du carré
				open += 1
				apart += int(not held.has(e[0])) + int(not held.has(e[1]))
		t.check(open >= 4 and apart == 0 and loose == 0, "%s : %d bords du sol contre l'ouvrage, %d bouts sans coin tenu, %d coins tenus hors de la grille" % [name, open, apart, loose])


## Un trou d'un bloc dans le sable mouillé : au-dessus de lui, pas d'eau ; sur le sable d'à
## côté, elle est toujours là partout où il est montré sous la mer.
func _test_shore_water() -> void:
	ReliefMesh.prepare()
	var before := ReliefMesh._nappe
	ReliefMesh._nappe = true
	var holes := 0
	var hanging := 0
	var missing := 0
	var wet := 0
	for world_seed: int in [123, 1234]:
		var shape := WorldShape.new(world_seed)
		for i in 400:
			var key := Vector2i(i % 20, i / 20) * (WS.WORLD_SIZE / ReliefMesh.SIZE / 20)
			var hole := _wet_sand(shape, key)
			if hole == Vector3i.ZERO:
				continue
			holes += 1
			var relief := ReliefMesh.new()
			relief.build(shape, _worked(shape, hole, [[Vector3i.ZERO, Blocks.AIR]]), key)
			for k in 441:
				var x := hole.x - 1.0 + (k % 21 + 0.43) / 7.0 # jamais sur la diagonale d'une case
				var z := hole.z - 1.0 + (k / 21 + 0.61) / 7.0
				var ground := relief.foothold(x, z, INF)
				if ground == null: # le sol du carré voisin
					continue
				var on_sand := ground.is_top and ground.cell.y == relief.hauteur(ground.cell.x - relief.x0, ground.cell.z - relief.z0) - 1 \
					and Vector2i(ground.cell.x, ground.cell.z) != Vector2i(hole.x, hole.z)
				var water := _water_at(relief, x - relief.x0, z - relief.z0) # NAN : pas d'eau
				hanging += int(not on_sand and water > ground.y + FILM)
				if on_sand and ground.y < WS.SEA_LEVEL - FILM:
					wet += 1
					missing += int(is_nan(water))
	ReliefMesh._nappe = before
	t.check(holes >= 10 and hanging == 0, "%d trous au bord de l'eau : %d points d'eau en l'air" % [holes, hanging])
	t.check(wet > 100 and missing == 0, "le sable mouillé autour : %d points, %d sans eau" % [wet, missing])


## Un trou à sec contre l'eau du large, d'un à quatre blocs : la nappe s'arrondit et descend
## jusqu'où il touche l'eau, sans paroi debout, ni eau au-dessus de lui, ni jour entre elle
## et la mer.
func _test_leaning_water() -> void:
	ReliefMesh.prepare()
	var before := ReliefMesh._nappe
	ReliefMesh._nappe = true
	var shape := WorldShape.new(t.TEST_SEED)
	var tried := [0, 0, 0, 0]
	var standing := 0
	var high := 0
	var over := 0
	var gaps := 0
	for i in 60000:
		if tried.min() >= 6:
			break
		var x := 64 + (i * 37) % (WS.WORLD_SIZE - 128)
		var z := 64 + (i * 1013) % (WS.WORLD_SIZE - 128)
		if posmod(x, ReliefMesh.SIZE) > 12 or posmod(z, ReliefMesh.SIZE) > 12 or posmod(x, ReliefMesh.SIZE) < 3 or posmod(z, ReliefMesh.SIZE) < 3:
			continue
		if shape.surface_height(x, z) != WS.SEA_LEVEL or shape.surface_height(x + 1, z) >= WS.SEA_LEVEL:
			continue
		var wet := WS.SEA_LEVEL - shape.surface_height(x + 1, z)
		var deep := 1 + tried.find(tried.min())
		if mini(deep, 3) > wet and i < 40000:
			continue
		tried[deep - 1] += 1
		var key := Vector2i(x, z) / ReliefMesh.SIZE
		var relief := ReliefMesh.new()
		relief.build(shape, _worked(shape, Vector3i(x, WS.SEA_LEVEL, z), _patch(Vector2i.ZERO, Vector2i.ONE, deep)), key)
		var at := Vector2(x - relief.x0, z - relief.z0)
		var down := mini(mini(deep, wet), ReliefMesh.VERSANT)
		for k in range(0, relief.wpos.size(), 3):
			var n := (relief.wpos[k + 1] - relief.wpos[k]).cross(relief.wpos[k + 2] - relief.wpos[k]).normalized()
			var middle := (relief.wpos[k] + relief.wpos[k + 1] + relief.wpos[k + 2]) / 3.0
			standing += int(absf(n.y) < 0.05 and middle.y > WS.SEA_LEVEL - down)
			over += int(n.y > 0.5 and Rect2(at, Vector2.ONE).grow(-0.01).has_point(Vector2(middle.x, middle.z)) and middle.y > WS.SEA_LEVEL - down + 0.01)
		for k in 9:
			var foot := _water_at(relief, at.x + 1.004, at.y + 0.06 + k * 0.11)
			high += int(is_nan(foot) or foot > WS.SEA_LEVEL - down + 0.05)
			var far := _water_at(relief, at.x + 1.996, at.y + 0.06 + k * 0.11)
			gaps += int(is_nan(far) or absf(far - WS.SEA_LEVEL) > 0.02)
	ReliefMesh._nappe = before
	t.check(tried.min() >= 6, "des trous d'un à quatre blocs contre la mer (%s)" % [tried])
	t.check(standing == 0 and over == 0, "ni mur d'eau, ni eau sur le trou (%d, %d)" % [standing, over])
	# Un pieu planté dans la mer n'est pas un trou : l'eau passe autour, à plat.
	var post := ChunkEdits.new()
	var sea := Vector3i.ZERO
	for i in 4000:
		var c := Vector2i(i * 37 % (WS.WORLD_SIZE / 16), i / 7 % (WS.WORLD_SIZE / 16)) * 16 + Vector2i(8, 8)
		if range(9).all(func(k: int) -> bool: return shape.surface_height(c.x - 1 + k % 3, c.y - 1 + k / 3) < WS.SEA_LEVEL - 3):
			sea = Vector3i(c.x, WS.SEA_LEVEL - 1, c.y)
			break
	for y in 3:
		post.set_block(sea - Vector3i(0, y, 0), Blocks.LOG, Blocks.WATER)
	var round_it := ReliefMesh.new()
	ReliefMesh._nappe = true
	round_it.build(shape, post, Vector2i(sea.x, sea.z) / ReliefMesh.SIZE)
	ReliefMesh._nappe = before
	t.check(sea != Vector3i.ZERO and Array(round_it.wpos).all(func(p: Vector3) -> bool: return p.y == WS.SEA_LEVEL)
		and _under_water(round_it, sea.x - round_it.x0 + 0.13, sea.z - round_it.z0 + 0.42), "autour d'un pieu planté dans la mer, elle reste à plat")
	t.check(high == 0 and gaps == 0, "elle part de la mer et touche le pied du trou (%d, %d points)" % [gaps, high])


## Hauteur de la nappe à la verticale de (x, z), NAN s'il n'y en a pas.
func _water_at(relief: ReliefMesh, x: float, z: float) -> float:
	for i in range(0, relief.wpos.size(), 3):
		var a := relief.wpos[i]
		var b := relief.wpos[i + 1]
		var c := relief.wpos[i + 2]
		if absf((b - a).cross(c - a).normalized().y) > 0.01 and Geometry2D.point_is_inside_triangle(Vector2(x, z), Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
			return Plane(a, b, c).intersects_ray(Vector3(x, 200.0, z), Vector3.DOWN).y
	return NAN


## Du sable posé au ras de la mer, à cheval sur la rive : autour de sa butte, dont les flancs
## s'écartent des cases, le sol montré sous la mer a toujours de l'eau au-dessus.
func _test_heap_water() -> void:
	ReliefMesh.prepare()
	var before := ReliefMesh._nappe
	ReliefMesh._nappe = true
	var heaps := 0
	var wet := 0
	var dry := 0
	var where := []
	for world_seed: int in [60606, 1234]:
		var shape := WorldShape.new(world_seed)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 20000:
			if heaps >= 40 * (1 + int(world_seed == 1234)):
				break
			var c := Vector2i(rng.randi_range(12, WS.WORLD_SIZE / ReliefMesh.SIZE - 12), rng.randi_range(12, WS.WORLD_SIZE / ReliefMesh.SIZE - 12)) * ReliefMesh.SIZE \
				+ Vector2i(rng.randi_range(4, 10), rng.randi_range(4, 10))
			var ground := range(4).map(func(k: int) -> int: return shape.surface_height(c.x + k % 2, c.y + k / 2))
			if ground.max() != WS.SEA_LEVEL or ground.min() >= WS.SEA_LEVEL:
				continue
			heaps += 1
			var works := range(4).map(func(k: int) -> Array: return [Vector3i(c.x + k % 2, WS.SEA_LEVEL, c.y + k / 2), Blocks.SAND])
			var edits := ChunkEdits.new()
			for m: Array in works:
				edits.set_block(m[0], m[1], shape.block_at(m[0].x, m[0].y, m[0].z))
			var relief := ReliefMesh.new()
			relief.build(shape, edits, c / ReliefMesh.SIZE)
			for k in 900:
				var x := c.x - 1.0 + (k % 30 + 0.43) / 7.5 # jamais sur la diagonale d'une case
				var z := c.y - 1.0 + (k / 30 + 0.61) / 7.5
				var foot := relief.foothold(x, z, INF)
				if foot == null or foot.y > WS.SEA_LEVEL - FILM:
					continue
				wet += 1
				if not _under_water(relief, x - relief.x0, z - relief.z0):
					dry += 1
					if where.size() < 3:
						where.append(Vector3(x, foot.y, z))
	ReliefMesh._nappe = before
	t.check(heaps == 80 and wet > 2000 and dry == 0, "%d tas : %d points du sol sous la mer, %d à sec %s" % [heaps, wet, dry, where])


## Dans le carré `key`, une case de sol au ras de la mer, à deux pas au moins du large, dont
## une voisine se montre sous l'eau : là où le bord d'un trou rencontre la nappe.
func _wet_sand(shape: WorldShape, key: Vector2i) -> Vector3i:
	var relief := ReliefMesh.new()
	relief.read(shape, ChunkEdits.new(), key.x * ReliefMesh.SIZE, key.y * ReliefMesh.SIZE, ReliefMesh.SIZE)
	for lz in range(1, ReliefMesh.SIZE - 1):
		for lx in range(1, ReliefMesh.SIZE - 1):
			if relief.hauteur(lx, lz) != WS.SEA_LEVEL or ShownGround.NEAR.any(func(d: Vector2i) -> bool: return relief._en_eau(lx + d.x, lz + d.y)):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if relief._rive(shape, lx + d.x, lz + d.y):
					return Vector3i(relief.x0 + lx, WS.SEA_LEVEL - 1, relief.z0 + lz)
	return Vector3i.ZERO


## Vrai si la nappe d'eau du carré passe au-dessus du point (x, z).
func _under_water(relief: ReliefMesh, x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for i in range(0, relief.wpos.size(), 3):
		var a := relief.wpos[i]
		var b := relief.wpos[i + 1]
		var c := relief.wpos[i + 2]
		if a.y == WS.SEA_LEVEL and b.y == a.y and c.y == a.y \
				and Geometry2D.point_is_inside_triangle(p, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
			return true
	return false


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
	# Le lavis est dense à ses seuls bords : une paroi en éventail n'a pas de tache en son milieu.
	for part: Array in [top, wall]:
		var rim := PackedVector3Array()
		for e: Array in ReliefContour.tour(part):
			rim.append_array([e[0], e[1]])
		var wash := TargetMarker.ground_wash(part, 0.0)
		var spots := 0
		for i in (wash[0] as PackedVector3Array).size():
			var p: Vector3 = wash[0][i]
			spots += int(wash[1][i] == 0.0 and not Array(rim).any(func(q: Vector3) -> bool: return q.distance_to(p) < 0.01))
		t.check(spots == 0 and Array(wash[1]).has(0.0), "un lavis dense à ses seuls bords (%d taches)" % spots)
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


# --- L'arbre ----------------------------------------------------------------------------

## Au-dessus d'un trou, le pinceau rentre les racines dans leur tronc (arbre.gdshaderinc) :
## il lui faut le pied de chaque souche, même au milieu du maillage de sa région.
func _test_roots() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var allure: Allure = (load("res://client/allure/peint/allure.gd") as GDScript).new()
	var list := []
	var drawings := {}
	for i in 4000:
		var cell := Vector2i(60 + i % 63, 60 + i / 63)
		var tree := WorldFeatures.tree_cell(shape, cell.x, cell.y)
		if tree == WorldFeatures.NONE:
			continue
		var pose := ForetView.pose_de(shape, allure, tree, false)
		for rank: int in [ForetView.PRES, ForetView.LOIN, ForetView.OMBRE]:
			drawings[int(pose[0]) * 4 + rank] = ArbreMesh.tableaux(allure.maillage_arbre_ombre(pose[0] / 2, pose[0] % 2) if rank == ForetView.OMBRE
				else allure.maillage_arbre(pose[0] / 2, pose[0] % 2, rank == ForetView.LOIN))
		list.append([cell, tree, pose, 3])
		if list.size() == 3:
			break
	var edits := ChunkEdits.new()
	var first: Vector4i = list[0][1]
	var felling := Felling.read(shape, edits, first)
	for p: Vector3i in felling.cells():
		if p != Vector3i(first.x, first.z, first.y):
			edits.set_block(p, Blocks.AIR, shape.block_at(p.x, p.y, p.z))
	var alone := {}
	Entames.preparer(Felling.read(shape, edits, first), list[0][2], 3, drawings.duplicate(), false, alone)
	var wood: ArbreTaille = alone["bois"][0]
	t.check(not wood.est_vide() and _feet(wood) == {Vector3.ZERO: wood.pos.size()}, "seule : son pied est celui de son dessin")
	var middle := Vector3(first.x, 60.0, first.y)
	var row := {}
	Entames.ranger(list, drawings, middle, row)
	var feet := {}
	for x: Array in list:
		var tree: Vector4i = x[1]
		feet[Vector3(tree.x + 0.5, tree.z, tree.y + 0.5) - middle] = (row["plages"][x[0]][0] as Vector2i).y
	t.check(_feet(row["bois"][0]) == feet, "rangées à trois : chacune le sien")


## Les pieds que dit ce bois (ArbreTaille.enraciner) -> combien de sommets.
func _feet(wood: ArbreTaille) -> Dictionary:
	var out := {}
	for i in range(0, wood.pieces.size(), 4):
		if wood.pieces[i + 3] == 3.0:
			var foot := Vector3(wood.pieces[i], wood.pieces[i + 1], wood.pieces[i + 2])
			out[foot] = out.get(foot, 0) + 1
	return out


func _test_felled() -> void:
	var fall := ArbreChute.new()
	var soils := func(height: Callable) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		for k in ceili(12.0 / ArbreChute.PAS_SOL):
			out.append(height.call(k * ArbreChute.PAS_SOL))
		return out
	var flat: PackedFloat32Array = soils.call(func(_d: float) -> float: return 0.0)
	var slope: PackedFloat32Array = soils.call(func(d: float) -> float: return -0.5 * d)
	var narrow: PackedFloat32Array = soils.call(func(d: float) -> float: return -2.0 if absf(d - 5.0) < 0.6 else 0.0)
	var wide: PackedFloat32Array = soils.call(func(d: float) -> float: return -2.0 if absf(d - 5.5) < 2.6 else 0.0)
	var mound: PackedFloat32Array = soils.call(func(d: float) -> float: return 1.0 if absf(d - 4.0) < 0.6 else 0.0)
	for c: Array in [[flat, 5.0, 0.0, "à plat : le sol"], [slope, 5.0, -2.5, "dans une pente : le sol, là où elle est"],
			[narrow, 5.0, 0.0, "sur un trou d'un bloc : la couronne reste sur ses bords"], [wide, 5.5, -2.0, "dans une fosse de cinq : elle y descend"]]:
		fall.sols_dessous = c[0]
		t.check(is_equal_approx(fall._sous_la_couronne(c[1]), c[2]), c[3])
	# Le tronc touche ce qui l'arrête, et son bois s'en va sous terre à la fin, partout où il passe.
	fall.sens = 0
	fall._axe = Vector3.FORWARD # il tombe vers l'est (_vers)
	fall._pivot = Vector3(0, 0.8, 0)
	fall._long = 5.0
	var out := 0
	for soil: PackedFloat32Array in [flat, narrow, wide, slope, mound]:
		fall.sols_dessous = soil
		fall._enfonce = 0.6
		fall._chercher_l_arret()
		fall._sous_terre()
		for k in range(2, 11):
			out += int(0.8 + k * 0.5 * cos(fall._arret) - fall._enfonce > fall._sol(k * 0.5 * sin(fall._arret)) - 0.5)
	t.check(out == 0, "couché sur un trou ou une butte, son bois finit sous terre partout (%d bouts dehors)" % out)
	# Une cime étroite (un sapin) descend jusqu'à toucher la butte, ou le sol.
	fall.envergures.resize(Felling.WAYS * ArbreChute.ETAGES * 2)
	for k in range(4, 13):
		fall.envergures[k] = 1.4 - k * 0.1
	for soil: PackedFloat32Array in [flat, slope, mound, narrow]:
		fall.sols_dessous = soil
		fall._chercher_l_arret()
		var gap := INF
		var tilt := Basis(fall._axe, fall._arret)
		for k in range(4, 13):
			var p := fall._pivot + tilt * (Vector3(1.4 - k * 0.1, k * 0.5, 0.0) - fall._pivot)
			gap = minf(gap, p.y - fall._sol(p.x))
		for k in range(2, 11):
			gap = minf(gap, 0.8 + k * 0.5 * cos(fall._arret) - 0.08 - fall._sol(k * 0.5 * sin(fall._arret)))
		t.check(gap < ArbreChute.JOUR, "une cime étroite : couchée à %.2f bloc du sol" % gap)
	fall.free()


## Copeaux et feuilles d'un coup sur un tronc, au bord d'un trou et contre une butte.
func _test_chips() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var at := _meadow(shape)
	for site: Array in [["un pré", []], ["un trou", _patch(Vector2i(1, -1), Vector2i(2, 3), 2)], ["une butte", _patch(Vector2i(1, 0), Vector2i(2, 2), -1, Blocks.DIRT)]]:
		var g := ShownGround.new()
		g.read(shape, _worked(shape, at, site[1]), at.x - 6, at.z - 6, 13)
		g.build_faces()
		var chips := Copeaux.new(StandardMaterial3D.new())
		chips.sol_sous = func(p: Vector3) -> Dictionary:
			var f := g.foothold(p.x, p.z, p.y + 0.6)
			return {} if f == null else {"position": Vector3(p.x, f.y, p.z), "normal": f.normal}
		var foot := Vector3(at.x + 0.5, at.y, at.z + 0.5)
		chips.eclater(foot + Vector3(0.32, 0.9, 0), Vector3.RIGHT, 9, Color.WHITE, foot.y)
		chips.effeuiller(foot + Vector3(0.6, 3.0, 0), 1.2, 6, Color.WHITE, Color.WHITE, foot.y)
		var lying := 0
		var worst := 0.0
		for i in 400:
			chips.avancer(0.02, Vector2(0.3, 0.1))
			for m: Dictionary in chips._morceaux:
				if m["pose"] and not m.has("seen"):
					m["seen"] = true
					lying += 1
					worst = maxf(worst, absf(_gap(g, m["pos"]) - m["epais"]))
		t.check(lying >= 12 and worst < CHIP_GAP, "%s : %d morceaux retombés, au pire à %.3f bloc du sol" % [site[0], lying, worst])
		t.check(chips.compte() == 0, "%s : tout s'efface" % site[0])
		chips.free()
