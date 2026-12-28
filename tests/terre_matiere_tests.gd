extends RefCounted
## Tests de la terre remuée, sa matière (client/relief/relief.gd, l'aventure peinte),
## appelés par tests/run_tests.gd dont ils emploient les outils (`t`). --only=terre.

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("terre : chaque sommet d'un trou a sa matière", _test_dressed)
	t._test("terre : dans une falaise, une paroi creusée reste de la roche", _test_cliff_stays_rock)
	t._test("terre : l'ombre vient avec la profondeur, jamais dans un trou d'un bloc", _test_shade)
	t._test("terre : la peinture ne lit rien de plus pour un sol jamais touché", _test_paint_reads)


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


## Là où la pente d'origine montre de la roche, ce que l'on y creuse en montre aussi, terre ou
## pierre : ni liseré vert, ni pan de terre brune. La pente (UV.x) d'un sommet creusé vaut
## celle de la peau au même coin, ou sa matière est déjà de la roche.
func _test_cliff_stays_rock() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var dug := 0
	var brown := 0
	for c: Vector2i in _cliffs(shape, 12):
		var key := Vector2i(floori(c.x / 16.0), floori(c.y / 16.0))
		var edits := ChunkEdits.new()
		for k in 9: # trois sur trois, deux de fond
			var x := c.x + k % 3 - 1
			var z := c.y + k / 3 - 1
			for down in 2:
				var y := shape.surface_height(x, z) - 1 - down
				edits.set_block(Vector3i(x, y, z), Blocks.AIR, shape.block_at(x, y, z))
		var m := ReliefMesh.new()
		m.build(shape, edits, key)
		for i in m.pos.size():
			if (m.cu2[i] >> 16) & 0xFF != 255:
				continue
			var line := (roundi(m.pos[i].z) + 1) * m.c_ + roundi(m.pos[i].x) + 1
			var skin := INF # la pente la plus douce des coins d'alentour
			for near: int in [0, 1, -1, m.c_, -m.c_, m.c_ + 1, m.c_ - 1, 1 - m.c_, -1 - m.c_]:
				if line + near >= 0 and line + near < m.s_.size():
					skin = minf(skin, _skin_slope(m, line + near))
			var a := ReliefMesh._parts(m.cu0[i])
			var rock := clampf(1.0 - a.r - a.g - a.b - a.a, 0.0, 1.0)
			dug += 1
			brown += int(rock < 0.9 and m.uv[i].x < skin * 0.85 - 0.01)
	t.check(dug > 500 and brown == 0, "%d sommets creusés dans des falaises, %d restés de terre" % [dug, brown])


## Pente de la peau d'origine au coin de rang `line`, comme ReliefMesh la calcule ; 0 au bord
## de la fenêtre, où elle ne se calcule pas.
func _skin_slope(m: ReliefMesh, line: int) -> float:
	return 1.0 - m.n_[line].y if m.n_.size() > line and m.n_[line] != Vector3.ZERO else 0.0


## Colonnes raides, au milieu de leur carré de 16, de terre ou de roche.
func _cliffs(shape: WorldShape, count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	while out.size() < count:
		var c := Vector2i(rng.randi_range(6, WS.WORLD_SIZE / 16 - 6), rng.randi_range(6, WS.WORLD_SIZE / 16 - 6)) * 16 + Vector2i(8, 8)
		var h := shape.surface_height(c.x, c.y)
		if h > WS.SEA_LEVEL + 4 and (absi(shape.surface_height(c.x + 2, c.y) - shape.surface_height(c.x - 2, c.y)) >= 6
				or absi(shape.surface_height(c.x, c.y + 2) - shape.surface_height(c.x, c.y - 2)) >= 6):
			out.append(c)
	return out


## UV.y : 0,5 et plus. Un trou d'un bloc n'a que l'ombre de son angle ; un puits s'assombrit
## bloc après bloc, une galerie aussi, sans jamais dépasser le tout ; une butte n'en a pas.
func _test_shade() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var flat := _flat(shape)
	var last := 0.0
	var steady := true
	for depth: int in [1, 2, 4, 6]:
		var worst := _worst_shade(shape, flat, depth)
		if depth == 1:
			t.check(worst < 0.16, "un trou d'un bloc : ombre de %.2f au plus (0,16)" % worst)
		steady = steady and worst > last and worst <= 1.0
		last = worst
	t.check(steady and last > 0.4, "un puits s'assombrit avec la profondeur (%.2f à six blocs)" % last)
	t.check(_worst_shade(shape, flat, -2) < 0.16, "une butte de deux blocs reste claire")


## La plus forte ombre d'un creux de `depth` blocs dans la colonne `at` (négatif : de la terre
## posée).
func _worst_shade(shape: WorldShape, at: Vector2i, depth: int) -> float:
	var h := shape.surface_height(at.x, at.y)
	var edits := ChunkEdits.new()
	for k in absi(depth):
		var p := Vector3i(at.x, h - 1 - k if depth > 0 else h + k, at.y)
		edits.set_block(p, Blocks.AIR if depth > 0 else Blocks.DIRT, shape.block_at(p.x, p.y, p.z))
	var m := ReliefMesh.new()
	m.build(shape, edits, Vector2i(floori(at.x / 16.0), floori(at.y / 16.0)))
	var worst := 0.0
	for i in m.pos.size():
		if (m.cu2[i] >> 16) & 0xFF == 255:
			worst = maxf(worst, m.uv[i].y - 0.5)
	return worst


func _flat(shape: WorldShape) -> Vector2i:
	for z in range(200, WS.WORLD_SIZE - 200, 16):
		for x in range(200, WS.WORLD_SIZE - 200, 16):
			var h := shape.surface_height(x, z)
			if h > WS.SEA_LEVEL + 3 and range(25).all(func(k: int) -> bool: return shape.surface_height(x + k % 5 - 2, z + k / 5 - 2) == h):
				return Vector2i(x, z)
	return Vector2i.ZERO


## Les coups de brosse d'une face remuée (plusieurs lectures du pinceau par point) ne se
## lisent que sous « dedans » : un pré, une plage, une falaise d'origine n'en paient aucune.
func _test_paint_reads() -> void:
	var code := FileAccess.get_file_as_string("res://client/allure/peint/relief.gdshader")
	var start := code.find("	if (dedans > 0.004) {")
	var end := code.find("\n	}\n", start)
	var body := code.find("void fragment() {")
	t.check(start > body and end > start and body > 0, "la peinture d'une face remuée a son bloc")
	var stray := 0
	var at := code.find("brosse(", body)
	while at >= 0:
		stray += int(at < start or at > end)
		at = code.find("brosse(", at + 1)
	t.check(stray == 0, "%d coups de brosse lus hors d'une face remuée" % stray)
	t.check(code.contains("ROUGHNESS = 1.0;") and code.count("ROUGHNESS") == 1, "la terre ne brille pas")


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
