extends RefCounted
## Tests de la terre remuée, sa matière (client/relief/relief.gd, l'aventure peinte),
## appelés par tests/run_tests.gd dont ils emploient les outils (`t`). --only=terre.

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("terre : chaque sommet d'un trou a sa matière", _test_dressed)


## Autant de valeurs que de sommets dans chaque tableau du dessin, des normales d'un bloc
## de long, des parts qui ne dépassent pas le tout, et la même matière en un même point du
## tour d'un trou, d'une face creusée à l'autre (sinon une couture).
func _test_dressed() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var short := 0
	var crooked := 0
	var over := 0
	var seams := 0
	var shared := 0
	for c: Vector2i in t._shown_sites(shape, 8, 47):
		var key := Vector2i(floori(c.x / 16.0), floori(c.y / 16.0))
		var m := ReliefMesh.new()
		m.build(shape, _holes(shape, key, 60), key)
		var n := m.pos.size()
		for size: int in [m.nrm.size(), m.col.size(), m.uv.size(), m.cu0.size(), m.cu1.size(), m.cu2.size(), m.cells.size() * 3]:
			short += int(size != n)
		var here := {} # place -> matière
		for i in mini(n, m.cu2.size()):
			crooked += int(absf(m.nrm[i].length() - 1.0) > 0.01)
			var a := ReliefMesh._parts(m.cu0[i])
			var b := ReliefMesh._parts(m.cu2[i])
			over += int(a.r + a.g + a.b + a.a + b.r + b.g > 1.02)
			if i % 3 == 2 or (m.cu2[i] >> 16) & 0xFF != 255:
				continue # le milieu d'une face a la matière de son bloc
			var at := Vector3i((m.pos[i] * 512.0).round())
			var matter := [m.cu0[i], m.cu2[i]]
			shared += int(here.has(at))
			seams += int(here.get_or_add(at, matter) != matter)
	t.check(short == 0, "%d tableaux du dessin trop courts ou trop longs" % short)
	t.check(crooked == 0 and over == 0, "%d normales mal faites, %d sommets faits de plus que leur tout" % [crooked, over])
	t.check(shared > 500 and seams == 0, "%d sommets partagés au tour des trous, %d de deux matières" % [shared, seams])


## `count` blocs ôtés ou posés dans le carré `key`, tous de sol naturel.
func _holes(shape: WorldShape, key: Vector2i, count: int) -> ChunkEdits:
	var edits := ChunkEdits.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in count:
		var x := key.x * 16 + rng.randi_range(0, 15)
		var z := key.y * 16 + rng.randi_range(0, 15)
		var y := shape.surface_height(x, z) - 1 - i % 3 if i % 4 != 3 else shape.surface_height(x, z)
		edits.set_block(Vector3i(x, y, z), Blocks.AIR if i % 4 != 3 else Blocks.DIRT, shape.block_at(x, y, z))
	return edits
