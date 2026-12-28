extends RefCounted
## Tests de la terre remuée, sa forme (world/shown_ground.gd), appelés par
## tests/run_tests.gd dont ils emploient les outils (`t`). "--only=terre :".
## Sa matière : terre_matiere_tests.gd ; ce qui se tient à son bord : terre_bord_tests.gd ;
## ce qui en est gardé d'un bloc changé à l'autre : terre_garde_tests.gd.
## Le corps du Passeur contre elle : terre_corps.gd, que tools/passages.gd rejoue sur bien
## plus de lieux.

const Corps := preload("res://tests/terre_corps.gd")
const SEED := 183137 # le monde des lieux difficiles (Corps.HARD)
const TRIANGLES_MOST := 2800 # d'un carré de seize dont on a ôté cinquante blocs (2 760 au pire de 24 lieux tirés au hasard)
const HELD := 0.02 # blocs : ce qui est posé n'est pas en l'air

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("terre : l'affichage a les mêmes triangles que le serveur", _test_same_triangles)
	t._test("terre : aucune face repliée sur elle-même", _test_no_flap)
	t._test("terre : la douceur dit où l'on est (lèvre, fond, butte, puits, galerie)", _test_softness)
	t._test("terre : sous un toit posé, la grille ; le toit ôté, la rondeur", _test_indoors)
	t._test("terre : une falaise entamée n'a pas de tablette dans le vide", _test_cliff)
	t._test("terre : au bord de l'eau, la rive garde sa place", _test_shore)
	t._test("terre : une face plate n'a que deux triangles, et cinquante trous restent légers", _test_light)
	t._test("terre : la même surface d'une fenêtre, d'un carré et d'un ordre à l'autre", _test_same_windows)
	t._test("terre : aucun jour, chantiers et ouvrages tirés au hasard", _test_no_gap)
	t._test("terre : ce qui est posé au bord d'un trou n'est pas en l'air", _test_carried)
	await t._test_async("terre : le Passeur passe (galeries, puits, tournants, lieux difficiles)", _test_passes)
	await t._test_async("terre : murs, fosses, escalier, pile sous soi", _test_stopped)
	await t._test_async("terre : une chute compte comme avant", _test_falls)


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
	t.check(gallery == [ShownGround.SOFT_VAULT, ShownGround.SOFT_COVERED], "sous un plafond : la voûte, puis le sol (%s)" % [gallery])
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


## Une cave de trois sur trois, deux de fond, couverte de planches : ses angles sont sur la
## grille, comme dans une maison. Sans son toit, c'est une fosse comme une autre.
func _test_indoors() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var places: Array[Vector3i] = Corps.places(shape, 8, 0, 0)
	var corners := 0
	var off := 0
	var round_ones := 0
	for c in places:
		var works := []
		for k in 9:
			for y in 2:
				works.append([Vector3i(c.x + k % 3, c.y - 1 - y, c.z + k / 3), Blocks.AIR])
		var open := _window(shape, _done(shape, works), c.x - 2, c.z - 2, 7)
		for k in 9:
			works.append([Vector3i(c.x + k % 3, c.y, c.z + k / 3), Blocks.PLANKS])
		var covered := _window(shape, _done(shape, works), c.x - 2, c.z - 2, 7)
		for k in 32:
			var y := c.y - 1 - k / 16
			var cx := 2 + k % 4
			var cz := 2 + k / 4 % 4
			var g := covered
			var r := g._coin(cx, y, cz)
			corners += 1
			off += int(g.fp_[r] != g.fb_[r] or absf(g.fp_[r].y - y) > 0.001)
			r = open._coin(cx, y, cz)
			round_ones += int(open.fp_[r].distance_to(open.fb_[r]) > 0.05)
	t.check(corners == 8 * 32 and off == 0, "%d angles de caves couvertes, %d hors de la grille" % [corners, off])
	t.check(round_ones > corners / 3, "sans leur toit, %d sont arrondis" % round_ones)


## Le bloc ôté d'une pente raide l'entame là où il est : le sol montré ne s'avance pas au
## dehors, il ne monte presque nulle part, et le creux se voit.
func _test_cliff() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var sites := 0
	for wide: int in [1, 3]:
		var raised := 0
		var worst := 0.0
		var gone := 0.0
		var dug := 0
		for i in 60000:
			if sites >= 30 * (1 + wide / 3):
				break
			var x := rng.randi_range(80, WS.WORLD_SIZE - 80)
			var z := rng.randi_range(80, WS.WORLD_SIZE - 80)
			var top := shape.surface_height(x, z)
			if top < WS.SEA_LEVEL + 3 or top - shape.surface_height(x + 1, z) < 2:
				continue
			sites += 1
			var works := []
			for k in wide:
				for y in 2:
					var c := Vector3i(x, top - 1 - y, z + k - wide / 2)
					if c.y < shape.surface_height(c.x, c.z):
						works.append([c, Blocks.AIR])
			dug += works.size()
			var before := _window(shape, null, x - 3, z - 3, 7)
			var after := _window(shape, _done(shape, works), x - 3, z - 3, 7)
			for k in 625:
				var at := Vector2(x - 2 + (k % 25 + 0.5) * 0.2, z - 2 + (k / 25 + 0.5) * 0.2)
				var change := after.floor_below(at.x, at.y, INF) - before.floor_below(at.x, at.y, INF)
				if is_nan(change):
					continue
				raised += int(change > 0.05)
				worst = maxf(worst, change)
				gone += maxf(-change, 0.0) * 0.04
		t.check(dug > 30 and raised * 0.04 / 30.0 < 0.6 and worst < 0.8 and gone > dug * 0.6,
			"%d blocs ôtés de trente pentes : le sol monte sur %.2f m² par pente, de %.2f au plus ; %.0f blocs de moins à l'œil" % [dug, raised * 0.04 / 30.0, worst, gone])
	t.check(sites == 60, "soixante pentes raides (%d)" % sites)


## Les coins mouillés du sol d'origine gardent leur hauteur quand on creuse à côté, et leur
## place si l'eau du large les touche : la nappe s'y arrête où elle s'arrêtait. Un peu plus
## haut, le trou s'arrondit comme ailleurs.
func _test_shore() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var wet := 0
	var moved := 0
	var dry := 0
	var soft := 0
	for i in 60000:
		if wet >= 120 and dry >= 120:
			break
		var x := rng.randi_range(80, WS.WORLD_SIZE - 80)
		var z := rng.randi_range(80, WS.WORLD_SIZE - 80)
		var h := shape.surface_height(x, z)
		if h < WS.SEA_LEVEL or h > WS.SEA_LEVEL + 1:
			continue
		var g := _window(shape, _done(shape, [[Vector3i(x, h - 1, z), Blocks.AIR], [Vector3i(x, h - 2, z), Blocks.AIR]]), x - 2, z - 2, 5)
		for k in 4:
			var cx := 2 + (k & 1)
			var cz := 2 + (k >> 1)
			var height := g.s_[(cz + 1) * g.c_ + cx + 1] - WS.SEA_LEVEL
			var r := g._coin(cx, h, cz)
			if height <= ShownGround.SHORE.x:
				wet += 1
				var large := g.lo_[(cz + 1) * g.c_ + cx + 1] < WS.SEA_LEVEL
				moved += int(g.fp_[r] != g.fb_[r] if large else absf(g.fp_[r].y - g.fb_[r].y) > 0.001)
			elif height >= ShownGround.SHORE.y:
				dry += 1
				soft += int(g.fp_[r].distance_to(g.fb_[r]) > 0.1)
	t.check(wet >= 120 and moved == 0, "%d coins mouillés, %d ont bougé" % [wet, moved])
	t.check(dry >= 120 and soft > dry / 2, "%d coins au sec, %d arrondis" % [dry, soft])


## Le fond d'une fosse n'a rien à arrondir : deux triangles par bloc au milieu, davantage à
## ses bords. Et ce que coûte un carré se tient (la physique et le dessin les prennent tous).
func _test_light() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var plain := 0
	var cut := 0
	var level: Array[Vector3i] = Corps.places(shape, 6, 0, 0)
	for c in level:
		var works := []
		for k in 25:
			works.append([Vector3i(c.x + k % 5 - 2, c.y - 1, c.z + k / 5 - 2), Blocks.AIR])
		var g := _window(shape, _done(shape, works), c.x - 4, c.z - 4, 9)
		for k in 25:
			var many: int = _column(g, c.x + k % 5 - 2, c.z + k / 5 - 2)[0].size()
			if maxi(absi(k % 5 - 2), absi(k / 5 - 2)) < 2:
				plain += int(many == 2)
			else:
				cut += int(many > 2)
	t.check(level.size() == 6 and plain == 6 * 9 and cut == 6 * 16, "fond de six fosses : %d blocs plats sur 54, %d ronds sur 96" % [plain, cut])
	var most := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for c: Vector2i in t._shown_sites(shape, 24, 47):
		var corner := Vector2i(floori(c.x / 16.0), floori(c.y / 16.0)) * 16
		var works := []
		while works.size() < 50:
			var x := corner.x + rng.randi_range(0, 15)
			var z := corner.y + rng.randi_range(0, 15)
			for y in rng.randi_range(1, 3):
				works.append([Vector3i(x, shape.surface_height(x, z) - 1 - y, z), Blocks.AIR])
		most = maxi(most, _window(shape, _done(shape, works), corner.x, corner.y, 16).cells.size())
	t.check(most <= TRIANGLES_MOST, "cinquante blocs ôtés d'un carré : %d triangles au plus" % most)


# --- La même surface, sans jour -----------------------------------------------------------

## Un chantier tiré au hasard autour de `c`, dans l'ordre joué : trous, tranchées, tas et,
## si `built`, planches et objets posés.
func _works(shape: WorldShape, c: Vector2i, rng: RandomNumberGenerator, built: bool) -> Array:
	var out := []
	var top := func(x: int, z: int) -> int: return shape.surface_height(x, z)
	for job in rng.randi_range(3, 6):
		var x := c.x + rng.randi_range(-6, 6)
		var z := c.y + rng.randi_range(-6, 6)
		var h: int = top.call(x, z)
		match rng.randi_range(0, 5 if built else 3):
			0, 1:
				for k in rng.randi_range(1, 9):
					for y in rng.randi_range(1, 3):
						out.append([Vector3i(x, top.call(x, z) - 1 - y, z), Blocks.AIR])
					var way := Corps.WAYS[rng.randi_range(0, 3)]
					x += way.x
					z += way.y
			2:
				var way := Corps.WAYS[rng.randi_range(0, 3)]
				for k in 7:
					for y in 2:
						out.append([Vector3i(x + way.x * k, h - 1 + y, z + way.y * k), Blocks.AIR])
			3:
				var id: int = [Blocks.DIRT, Blocks.GRASS, Blocks.SAND, Blocks.STONE][rng.randi_range(0, 3)]
				for k in rng.randi_range(1, 6):
					for y in rng.randi_range(1, 2):
						out.append([Vector3i(x + k, top.call(x + k, z) + y, z), id])
			4:
				for k in rng.randi_range(1, 4):
					out.append([Vector3i(x + k, h - 1, z), Blocks.PLANKS])
				out.append([Vector3i(x, h + 2, z), Blocks.PLANKS])
			5:
				out.append([Vector3i(x, h, z), [Blocks.TOTEM, Blocks.LANTERN, Blocks.CAMPFIRE, Blocks.LOG][rng.randi_range(0, 3)]])
	return out


static func _done(shape: WorldShape, works: Array) -> ChunkEdits:
	var edits := ChunkEdits.new()
	for m: Array in works:
		var p: Vector3i = m[0]
		edits.set_block(p, m[1], shape.block_at(p.x, p.y, p.z))
	return edits


static func _window(shape: WorldShape, edits: ChunkEdits, ox: int, oz: int, size: int) -> ShownGround:
	var g := ShownGround.new()
	g.read(shape, edits, ox, oz, size)
	g.build_faces()
	return g


## Triangles de la colonne (x, z) (monde) : leurs faces, puis leurs points depuis elle.
static func _column(g: ShownGround, x: int, z: int) -> Array:
	var c := (z - g.z0) * g.size + x - g.x0
	var faces := []
	var points := PackedVector3Array()
	for i in range(g.starts[c], g.starts[c + 1]):
		faces.append(g.cells[i] >> 8)
		for k in 3:
			points.append(g.pos[i * 3 + k] + Vector3(g.x0 - x, 0, g.z0 - z))
	return [faces, points]


static func _is_other(a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return true
	for i in a[1].size():
		if a[1][i].distance_to(b[1][i]) > 0.001:
			return true
	return false


## Le carré affiché, la fenêtre de quatre de World, celle de trois de floor_at, une fenêtre
## décalée, et les mêmes blocs changés dans l'autre ordre : une seule surface.
func _test_same_windows() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var columns := 0
	var other := {"4": 0, "3": 0, "décalée": 0, "autre ordre": 0}
	var sites: Array[Vector2i] = t._shown_sites(shape, 16, 61)
	for n in sites.size():
		var c := sites[n]
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		var works := _works(shape, c, rng, true)
		var edits := _done(shape, works)
		var last := {}
		for m: Array in works:
			last[m[0]] = m[1]
		var turned := last.keys()
		turned.reverse()
		var backwards := _done(shape, turned.map(func(p: Vector3i) -> Array: return [p, last[p]]))
		var corner := Vector2i(floori(c.x / 16.0), floori(c.y / 16.0)) * 16
		var g := _window(shape, edits, corner.x, corner.y, 16)
		var aside := _window(shape, edits, corner.x - 5, corner.y - 9, 16)
		var again := _window(shape, backwards, corner.x, corner.y, 16)
		var small := {}
		for k in 256:
			var x := corner.x + k % 16
			var z := corner.y + k / 16
			if not g.edited_cols.has((k / 16 + ShownGround.MARGIN) * g.w + k % 16 + ShownGround.MARGIN):
				continue
			columns += 1
			var mine := _column(g, x, z)
			var cell := Vector2i(floori(x / 4.0), floori(z / 4.0)) * 4
			if not small.has(cell):
				small[cell] = _window(shape, edits, cell.x, cell.y, 4)
			other["4"] += int(_is_other(mine, _column(small[cell], x, z)))
			other["3"] += int(_is_other(mine, _column(_window(shape, edits, x - 1, z - 1, 3), x, z)))
			other["autre ordre"] += int(_is_other(mine, _column(again, x, z)))
			if x < aside.x0 + 16 and z < aside.z0 + 16:
				other["décalée"] += int(_is_other(mine, _column(aside, x, z)))
	t.check(columns > 600 and other.values().max() == 0, "%d colonnes remuées, montrées autrement : %s" % [columns, other])


## Chaque bord de triangle a son vis-à-vis : on ne voit nulle part au travers du sol. Les
## ouvrages cachent la face du sol contre eux : avec eux, un bord peut rester seul contre
## leur cube, et là seulement.
func _test_no_gap() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	const SIZE := 24
	var sites: Array[Vector2i] = t._shown_sites(shape, 40, 83)
	var works_open := 0
	var told := []
	var triangles := 0
	for n in sites.size():
		var c := sites[n]
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + n
		var built := n % 2 == 1
		var edits := _done(shape, _works(shape, c, rng, built))
		var g := _window(shape, edits, c.x - SIZE / 2, c.y - SIZE / 2, SIZE)
		triangles += g.cells.size()
		var ranks := {}
		var points := PackedVector3Array()
		var sides := {}
		for i in g.cells.size():
			var r := PackedInt32Array()
			for k in 3:
				var p := g.pos[i * 3 + k]
				var v := Vector3i(((p + Vector3(0.00137, 0.00071, 0.00093)) * 400.0).round())
				if not ranks.has(v):
					ranks[v] = points.size()
					points.append(p)
				r.append(ranks[v])
			for k in 3:
				var a := r[k]
				var b := r[(k + 1) % 3]
				if a != b:
					var id := Vector2i(mini(a, b), maxi(a, b))
					sides[id] = sides.get(id, 0) + (1 if a < b else -1)
		var open := false
		for id: Vector2i in sides:
			if sides[id] == 0:
				continue
			var m := (points[id.x] + points[id.y]) * 0.5
			if minf(m.x, m.z) < 1.0 or maxf(m.x, m.z) > SIZE - 1.0 or built and _is_by_a_work(edits, m + Vector3(g.x0, 0, g.z0)):
				continue
			open = true
			if told.size() < 3:
				told.append([c, m])
		works_open += int(open)
	t.check(triangles > 40 * 2 * SIZE * SIZE and works_open == 0, "%d triangles, %d chantiers sur 40 laissent voir au travers %s" % [triangles, works_open, told])


## Vrai si `p` est sur le cube d'un ouvrage posé.
static func _is_by_a_work(edits: ChunkEdits, p: Vector3) -> bool:
	for k in 8:
		var q := (p + Vector3((k & 1) - 0.5, ((k >> 1) & 1) - 0.5, (k >> 2) - 0.5) * 0.02).floor()
		if edits.get_block(Vector3i(q)) == Blocks.PLANKS:
			return true
	return false


# --- Ce qui porte quelque chose ------------------------------------------------------------

## Au pied d'un arbre, d'une souche, d'un totem, d'un feu, d'une lanterne : on creuse d'un
## côté ou des quatre, le sol ne descend pas sous eux. Le rondin du pied parti, il s'arrondit.
func _test_carried() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var falls := {}
	var trees := 0
	for cell in 6000:
		if trees >= 40:
			break
		var tree := WorldFeatures.tree_cell(shape, 30 + cell * 7 % 270, 30 + cell * 11 % 270)
		if tree == WorldFeatures.NONE:
			continue
		trees += 1
		var foot := Vector3i(tree.x, tree.z, tree.y)
		for sides: int in [1, 4]:
			_note(falls, "arbre", _drop(shape, foot, [], sides))
			var stump := []
			for y in range(tree.z + 1, tree.w):
				stump.append([Vector3i(tree.x, y, tree.y), Blocks.AIR])
			_note(falls, "souche", _drop(shape, foot, stump, sides))
			_note(falls, "plus rien", _drop(shape, foot, stump + [[foot, Blocks.AIR]], sides))
	var spots := Corps.places(shape, 12, 0, 1) + Corps.places(shape, 12, 2, 4)
	for id: int in [Blocks.TOTEM, Blocks.CAMPFIRE, Blocks.LANTERN, Blocks.WORKBENCH, Blocks.LOG]:
		for c: Vector3i in spots:
			for sides: int in [1, 4]:
				_note(falls, Blocks.get_display_name(id), _drop(shape, c, [[c, id]], sides))
	t.check(trees == 40 and spots.size() == 24, "quarante arbres, vingt-quatre lieux (%d, %d)" % [trees, spots.size()])
	for what: String in falls:
		if what == "plus rien":
			t.check(falls[what][falls[what].size() / 2] > 0.1, "sans rondin au pied, le bord du trou s'arrondit")
		else:
			t.check(falls[what].max() <= HELD, "%s : le sol descend dessous de %.3f bloc" % [what, falls[what].max()])


static func _note(falls: Dictionary, what: String, fall: float) -> void:
	if not falls.has(what):
		falls[what] = []
	falls[what].append(fall)


## De combien descend le dessus montré du sol sous la case `c`, à 0,4 bloc au plus de son
## milieu, quand on creuse de deux blocs à côté, de `sides` côtés ; `before` : les blocs changés avant.
func _drop(shape: WorldShape, c: Vector3i, before: Array, sides: int) -> float:
	var after := before.duplicate()
	for way: Vector2i in Corps.WAYS.slice(0, sides):
		var h := shape.surface_height(c.x + way.x, c.z + way.y)
		for y in 2:
			after.append([Vector3i(c.x + way.x, h - 1 - y, c.z + way.y), Blocks.AIR])
	var a := _window(shape, _done(shape, before), c.x - 2, c.z - 2, 5)
	var b := _window(shape, _done(shape, after), c.x - 2, c.z - 2, 5)
	var most := 0.0
	for k in 9:
		var p := Vector2(c.x + 0.5, c.z + 0.5) + (Vector2.from_angle(k * TAU / 8.0 + 0.1) * 0.4 if k < 8 else Vector2.ZERO)
		var under := a.foothold(p.x, p.y, INF)
		# Les coins ne sont pas tout à fait à leur place : un point peut être chez le voisin.
		if under != null and under.is_top and under.cell == c + Vector3i.DOWN:
			most = maxf(most, under.y - b.floor_below(p.x, p.y, INF))
	return most


# --- Le corps du Passeur -------------------------------------------------------------------

## Quatre lieux plats, quatre en pente.
static func _spots(shape: WorldShape) -> Array[Vector3i]:
	return Corps.places(shape, 4, 0, 1) + Corps.places(shape, 4, 2, 4)


## Un monde sans terrain ni serveur : la seed, les modifications, le sol montré.
static func _bare_world() -> World:
	var world := World.new()
	world.shape = WorldShape.new(SEED)
	return world


func _told(what: String, r: Dictionary, most: int) -> void:
	t.check(r["n"] > 0 and r["bad"] <= most, "%s : %d sur %d, %d au plus %s" % [what, r["bad"], r["n"], most, r["where"]])


func _test_passes() -> void:
	var world := _bare_world()
	var corps := Corps.new(t, world)
	var spots := _spots(world.shape)
	_told("galerie d'un bloc sur deux, arrêté", await corps.galleries(spots), 0)
	_told("la même, qui tourne, arrêté", await corps.bends(spots), 0)
	_told("galerie creusée devant soi, arrêté", await corps.galleries_played(spots), 0)
	_told("puits creusé sous soi, perché", await corps.wells_played(spots), 0)
	_told("lieux difficiles, arrêté", await corps.hard_spots(), Corps.HARD_MOST)
	corps.put_away()
	world.free()


func _test_stopped() -> void:
	var world := _bare_world()
	var corps := Corps.new(t, world)
	var flat := Corps.places(world.shape, 8, 0, 0)
	_told("mur d'un bloc, passé en marchant", await corps.walls(flat, 1, 1, false), 1)
	_told("mur de deux blocs, passé en sautant", await corps.walls(flat, 2, 1, true), 1)
	_told("mur de deux blocs, épais de deux, passé en sautant", await corps.walls(flat, 2, 2, true), 1)
	_told("fosse de deux blocs, quittée en sautant", await corps.pits(flat, 3), 1)
	_told("marches d'un bloc, pas montées", await corps.stairs(flat), 0)
	for id: int in [Blocks.DIRT, Blocks.SAND]:
		_told("pile sous soi, ratée", await corps.piles_played(_spots(world.shape), id), 0)
	corps.put_away()
	world.free()


## Ce que le serveur compte d'une chute, d'après dix rapports par seconde.
func _test_falls() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only(WS.RULES_VOYAGE)
	server.process_mode = Node.PROCESS_MODE_DISABLED
	var corps := Corps.new(t, server.world)
	var spots := _spots(server.world.shape)
	var deeps := [6, 8, 10, 13]
	_told("chute dans une fosse, comptée de travers", await corps.falls(server, spots, deeps, [1.5, WS.PLAYER_WALK_SPEED]), 0)
	var rim := await corps.falls(server, spots, deeps, [1.5, WS.PLAYER_WALK_SPEED], true)
	# Là, une chute tombe parfois pile sur un cran : le compte est bon à un quart de bloc près.
	t.check(rim["n"] > 0 and rim["slack"] <= 0.26 and rim["most"] <= 1,
		"chute au bord d'une pente, sur %d : %d comptées trop, %d pas assez, de %d cran au plus, à %.2f bloc près %s" % [rim["n"], rim["over"], rim["under"], rim["most"], rim["slack"], rim["where"]])
	corps.put_away()
	t._stop_server_only()
	t._cleanup_test_world()
