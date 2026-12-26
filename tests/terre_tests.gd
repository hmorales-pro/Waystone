extends RefCounted
## Tests de la terre remuée, sa forme (world/shown_ground.gd), appelés par
## tests/run_tests.gd dont ils emploient les outils (`t`). --only=terre.
## Sa matière : terre_matiere_tests.gd ; ce qui se tient à son bord : terre_bord_tests.gd.

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("terre : l'affichage a les mêmes triangles que le serveur", _test_same_triangles)
	t._test("terre : aucune face repliée sur elle-même", _test_no_flap)
	t._test("terre : la douceur dit où l'on est (lèvre, fond, butte, puits, galerie)", _test_softness)


## Un seul endroit décide des triangles (ShownGround) : ce que l'on dessine et que l'on
## touche (ReliefMesh) les a tous, dans le même ordre, au même endroit.
func _test_same_triangles() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var other := 0
	var triangles := 0
	for c: Vector2i in t._shown_sites(shape, 8, 47):
		var key := Vector2i(floori(c.x / 16.0), floori(c.y / 16.0))
		var edits: ChunkEdits = t._shown_edits(shape, key, 60)
		var shown := ReliefMesh.new()
		shown.build(shape, edits, key)
		var plain := ShownGround.new()
		plain.read(shape, edits, key.x * ReliefMesh.SIZE, key.y * ReliefMesh.SIZE, ReliefMesh.SIZE)
		plain.build_faces()
		triangles += plain.cells.size()
		other += int(plain.pos != shown.pos or plain.cells != shown.cells or plain.starts != shown.starts)
	t.check(triangles > 8 * 512 and other == 0, "%d triangles dans huit carrés remués, %d carrés dessinés autrement" % [triangles, other])


## Dans une pente, le flanc d'un bloc qui tient tout entier sur la peau n'est qu'une ligne :
## un trou à côté la courbe, elle ne devient pas pour autant une feuille à deux côtés
## (des pierres de minerai s'y plantaient, sans savoir dans quel sens).
func _test_no_flap() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var faces := 0
	var flaps := 0
	for c: Vector2i in t._shown_sites(shape, 40, 21):
		var edits := ChunkEdits.new()
		for k in 6: # six trous d'un bloc, en damier
			var p := Vector3i(c.x + k % 3 * 2, 0, c.y + k / 3 * 2)
			p.y = shape.surface_height(p.x, p.z) - 1
			edits.set_block(p, Blocks.AIR, shape.block_at(p.x, p.y, p.z))
		var g := ShownGround.new()
		g.read(shape, edits, c.x - 4, c.y - 4, 12)
		g.build_faces()
		var i := 0
		while i < g.cells.size():
			var code := g.cells[i]
			var way := Vector3.ZERO
			var area := 0.0
			while i < g.cells.size() and g.cells[i] == code:
				var n := (g.pos[i * 3 + 2] - g.pos[i * 3]).cross(g.pos[i * 3 + 1] - g.pos[i * 3]) * 0.5
				way += n
				area += n.length()
				i += 1
			faces += 1
			flaps += int(area > 0.0001 and way.length() < area * 0.001)
	t.check(faces > 40 * 144 and flaps == 0, "%d faces autour de trous dans des pentes, %d repliées" % [faces, flaps])


## Chaque cas du réglage, sur un pré plat creusé puis couvert.
func _test_softness() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var at := Vector2i(-1, -1)
	for c: Vector2i in t._shown_sites(shape, 1200, 12):
		var h := shape.surface_height(c.x, c.y)
		var level := true
		for i in 49:
			level = level and shape.surface_height(c.x - 3 + i % 7, c.y - 3 + i / 7) == h
		if level:
			at = c
			break
	t.check(at.x >= 0, "un pré plat de sept sur sept")
	if at.x < 0:
		return
	var one := _soft(shape, at, [[Vector3i(0, -1, 0), Blocks.AIR]], [0, -1])
	t.check(one == [ShownGround.SOFT_RIM, ShownGround.SOFT_DISH], "un bloc retiré : la lèvre, puis le fond (%s)" % [one])
	var well := []
	for y in 5:
		well.append([Vector3i(0, -1 - y, 0), Blocks.AIR])
	var deep := _soft(shape, at, well, [0, -1, -2, -4, -5])
	t.check(deep == [ShownGround.SOFT_RIM, ShownGround.SOFT_SHAFT, ShownGround.SOFT_SHAFT, ShownGround.SOFT_SHAFT, ShownGround.SOFT_BOTTOM],
		"un puits de cinq : la lèvre, la paroi, l'angle du fond (%s)" % [deep])
	var mound := _soft(shape, at, [[Vector3i(0, 0, 0), Blocks.DIRT]], [0, 1])
	t.check(mound == [ShownGround.SOFT_RIM, ShownGround.SOFT_TOP], "un bloc posé : le pied, puis le sommet (%s)" % [mound])
	var gallery := _soft(shape, at, [[Vector3i(0, -4, 0), Blocks.AIR], [Vector3i(0, -5, 0), Blocks.AIR]], [-3, -5])
	t.check(gallery == [ShownGround.SOFT_COVERED, ShownGround.SOFT_COVERED], "sous un plafond, au sol et en haut (%s)" % [gallery])
	t.check(ShownGround.SOFT_RIM.y < ShownGround.SOFT_RIM.x, "la lèvre descend moins qu'elle ne s'arrondit")


## Douceur du coin (0, 0) du bloc `at` aux hauteurs `heights` (0 : le sol), une fois
## les modifications `changes` ([place, bloc], depuis le sol de `at`) faites.
func _soft(shape: WorldShape, at: Vector2i, changes: Array, heights: Array) -> Array:
	var h := shape.surface_height(at.x, at.y)
	var edits := ChunkEdits.new()
	for c: Array in changes:
		var p := Vector3i(at.x, h, at.y) + (c[0] as Vector3i)
		edits.set_block(p, c[1], shape.block_at(p.x, p.y, p.z))
	var g := ShownGround.new()
	g.read(shape, edits, at.x - 1, at.y - 1, 3)
	return heights.map(func(y: int) -> Vector2: return g.fw_[g._coin(1, h + y, 1)])
