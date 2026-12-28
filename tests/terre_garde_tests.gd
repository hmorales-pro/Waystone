extends RefCounted
## Tests de la terre remuée, ce qui en est gardé : rien de périmé après un bloc changé
## (World, ReliefView), des faces qui regardent du bon côté, sa propre place, ce qui se
## libère. Appelés par tests/run_tests.gd dont ils emploient les outils (`t`). "--only=terre".

const Terre := preload("res://tests/terre_tests.gd")
const Corps := preload("res://tests/terre_corps.gd")
## Deux puits où un talon plus arrondi laissait le Passeur perché.
const WELLS: Array[Vector3i] = [Vector3i(1560, 69, 1695), Vector3i(1744, 77, 1371)]
## Tableaux de ReliefMesh qui servent encore une fois le carré installé : collisions, visée,
## hauteur montrée, contour.
const KEPT: Array[String] = ["h_", "t_", "b_", "lo_", "hi_", "s_", "jx_", "jz_", "indoors_", "dug_lo_", "dug_hi_", "touched_",
	"fp_", "fb_", "fw_", "fs_", "an_", "aa_", "am_", "pos", "cells", "starts", "grappe_pos", "grappe_cells"]

var t: Object
var _terre: Terre


func _init(tests: Object) -> void:
	t = tests
	_terre = Terre.new(tests)


func run() -> void:
	t._test("terre : après chaque bloc changé, World ne garde rien de périmé", _test_world_is_fresh)
	t._test("terre : un carré qu'on refait est juste partout où l'on s'en sert encore, et ses voisins se refont", _test_squares_are_fresh)
	t._test("terre : chaque face regarde du côté du vide", _test_faces_out)
	t._test("terre : sur un flanc arrondi, sauter et poser sous soi est permis", _test_own_place)
	t._test("terre : un escalier et un abri de terre s'arrondissent, un toit de planches non", _test_earth_roof)
	t._test("terre : un tas au bord de l'eau est une butte", _test_shore_mound)
	t._test("terre : contre une vitre, le sol va jusqu'au verre", _test_glass)
	t._test("terre : un carré installé ne garde aucun tableau du dessin", _test_drawing_let_go)
	await t._test_async("terre : deux puits où l'on restait perché", _test_wells)


## Un monde sans terrain ni serveur : la seed, les modifications, le sol montré.
static func _bare(world_seed: int) -> World:
	var world := World.new()
	world.shape = WorldShape.new(world_seed)
	return world


## Vrai si la colonne (x, z) n'a pas les mêmes triangles dans les deux fenêtres.
static func _differs(a: ShownGround, b: ShownGround, x: int, z: int) -> bool:
	var spans := []
	for g: ShownGround in [a, b]:
		var s := g._faces_of((z - g.z0) * g.size + x - g.x0)
		var points := g.pos.slice(s.x * 3, s.y * 3)
		for i in points.size():
			points[i] += Vector3(g.x0 - x, 0, g.z0 - z)
		spans.append(points)
	if spans[0].size() != spans[1].size():
		return true
	for i in spans[0].size():
		if spans[0][i].distance_to(spans[1][i]) > 0.001:
			return true
	return false


## Des chantiers au hasard, bloc par bloc : chaque fenêtre que World garde encore autour du
## bloc est celle qu'on calculerait maintenant. L'oubli doit aller à MARGIN colonnes.
func _test_world_is_fresh() -> void:
	ShownGround.prepare_tables()
	const N := WS.SHOWN_WINDOW
	var changes := 0
	var compared := 0
	var old := 0
	var where := []
	var world := _bare(t.TEST_SEED)
	var sites: Array[Vector2i] = t._shown_sites(world.shape, 14, 83)
	for n in sites.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + n
		for m: Array in _terre._works(world.shape, sites[n], rng, true).slice(0, 24):
			var p: Vector3i = m[0]
			for k in 9: # tout ce qui l'entoure a été lu
				var at := Vector2(p.x + (k % 3 - 1) * N + 0.5, p.z + (k / 3 - 1) * N + 0.5)
				world.foothold(at.x, at.y, INF)
			world.apply_block_change(p, m[1])
			changes += 1
			for key: Vector2i in world._shown:
				var corner := key * N
				var gap := maxi(maxi(corner.x - p.x, p.x - corner.x - N + 1), maxi(corner.y - p.z, p.z - corner.y - N + 1))
				if gap > ShownGround.MARGIN:
					continue # rien n'y bouge : _test_squares_are_fresh le dit
				var g: ShownGround = world._shown[key]
				var now := Terre._window(world.shape, world.edits, corner.x, corner.y, N)
				for k in N * N:
					compared += 1
					if _differs(g, now, corner.x + k % N, corner.y + k / N):
						old += 1
						if where.size() < 3:
							where.append([p, m[1], corner + Vector2i(k % N, k / N)])
	world.free()
	t.check(changes > 200 and old == 0, "%d blocs changés, %d colonnes gardées tout près, %d périmées %s" % [changes, compared, old, where])


## Un bloc changé au bord d'un carré affiché. En attendant qu'il soit refait, la partie du
## carré que l'on lit encore (square_at) est celle d'un calcul neuf ; puis lui et ses voisins
## se refont, et tous montrent le sol d'aujourd'hui.
func _test_squares_are_fresh() -> void:
	const SIZE := ReliefMesh.SIZE
	ReliefMesh.prepare()
	var world := _bare(t.TEST_SEED)
	var view := ReliefView.new()
	view.allure = Allure.new()
	view.world = world
	t.root.add_child(view)
	var near := 0
	var read := 0
	var wrong := 0
	var stale := 0
	var moved := 0
	var followed := 0
	var sites: Array[Vector2i] = t._shown_sites(world.shape, 10, 29)
	for n in sites.size():
		var key := ReliefView.key_of(sites[n].x, sites[n].y)
		var edge := n % 4 # le bloc est contre un bord du carré, chacun son tour
		var x: int = key.x * SIZE + [0, SIZE - 1, 6, 9][edge]
		var z: int = key.y * SIZE + [5, 10, 0, SIZE - 1][edge]
		var beside: Vector2i = key + [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)][edge]
		view._center = key
		for k: Vector2i in [key, beside]:
			_do_square(view, k)
		var before: PackedVector3Array = view._chunks[beside]["relief"].pos
		for deep in 2:
			var p := Vector3i(x, world.shape.surface_height(x, z) - 1 - deep, z)
			world.apply_block_change(p, Blocks.AIR)
			for k: Vector2i in [key, beside]:
				var now := ReliefMesh.new()
				now.build(world.shape, world.edits, k)
				for i in SIZE * SIZE:
					var at := Vector2i(now.x0 + i % SIZE, now.z0 + i / SIZE)
					var square := view.square_at(at.x, at.y)
					near += int(square == null)
					if square != null:
						read += 1
						wrong += int(_differs(square, now, at.x, at.y))
		moved += int(view._dirty.has(beside))
		for k: Vector2i in view._dirty.keys():
			view._dirty.erase(k)
			if view._chunks.has(k):
				_do_square(view, k)
		for k: Vector2i in [key, beside]:
			var now := ReliefMesh.new()
			now.build(world.shape, world.edits, k)
			stale += int(now.pos != view._chunks[k]["relief"].pos or view.square_at(now.x0, now.z0) == null)
		followed += int(before != view._chunks[beside]["relief"].pos)
	t.root.remove_child(view)
	view.free()
	world.free()
	t.check(near > 0 and read > 10 * 2 * SIZE * SIZE and wrong == 0, "en attendant : %d colonnes lues dans l'ancien carré, %d fausses ; %d trop près du bloc" % [read, wrong, near])
	t.check(moved == sites.size() and followed == sites.size() and stale == 0,
		"ensuite : %d carrés voisins à refaire sur %d, %d ont bougé ; %d périmés" % [moved, sites.size(), followed, stale])


## Calcule et installe le carré `k`, comme _process.
static func _do_square(view: ReliefView, k: Vector2i) -> void:
	view._start(k)
	WorkerThreadPool.wait_for_task_completion(view._jobs[k][0])
	var job: ReliefMesh = view._jobs[k][1]
	view._jobs.erase(k)
	view._apply(k, job)


## La lumière tombe du bon côté : les normales d'une face remuée regardent comme elle, à
## ses coins, à ses bords et à son milieu.
func _test_faces_out() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var tops := 0 # sommets, trois par triangle
	var away := 0
	var opposed := 0
	var middles := 0
	var middles_away := 0
	for c: Vector2i in t._shown_sites(shape, 8, 47):
		var key := Vector2i(floori(c.x / 16.0), floori(c.y / 16.0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var m := ReliefMesh.new()
		m.build(shape, Terre._done(shape, _terre._works(shape, key * 16 + Vector2i(8, 8), rng, true)), key)
		for i in m.cells.size():
			if not ReliefMesh.is_worked(m.cu2[i * 3]):
				continue
			var way := (m.pos[i * 3 + 2] - m.pos[i * 3]).cross(m.pos[i * 3 + 1] - m.pos[i * 3]).normalized()
			for k in 3:
				var with := m.nrm[i * 3 + k].dot(way)
				if k == 2:
					middles += 1
					middles_away += int(with < 0.0)
				else:
					tops += 1
					away += int(with < -0.35)
					opposed += int(with < -0.98) # un coin tenu par un ouvrage a tout juste la normale de sa face
	t.check(tops > 1000 and away * 50 < tops and opposed * 1000 < tops, "%d sommets du tour des faces remuées, %d regardent dans la terre, dont %d à l'opposé" % [tops, away, opposed])
	t.check(middles > 500 and middles_away * 100 < middles, "%d milieux, %d regardent dans la terre" % [middles, middles_away])


## Debout sur le flanc d'une butte ou d'un trou, on saute d'un peu plus d'un bloc et l'on
## pose sous soi : la case où étaient les pieds est libre, qu'on lise leur hauteur au sol
## montré ou à la grille.
func _test_own_place() -> void:
	ShownGround.prepare_tables()
	var world := _bare(Terre.SEED)
	var spots := 0
	var refused := 0
	var where := []
	for c: Vector3i in Corps.places(world.shape, 10, 0, 1) + Corps.places(world.shape, 10, 2, 4):
		for works: Array in [[[c, Blocks.DIRT]], [[c, Blocks.DIRT], [c + Vector3i.RIGHT, Blocks.DIRT], [c + Vector3i.UP, Blocks.DIRT]],
				[[c + Vector3i.DOWN, Blocks.AIR]], [[c + Vector3i.DOWN, Blocks.AIR], [c + Vector3i.DOWN * 2, Blocks.AIR]]]:
			for m: Array in works:
				world.apply_block_change(m[0], m[1])
			for k in 400:
				var x := c.x - 0.6 + (k % 20 + 0.31) * 0.11
				var z := c.z - 0.6 + (k / 20 + 0.67) * 0.11
				var f := world.foothold(x, z, INF)
				if f == null or f.is_top or f.normal.y < cos(deg_to_rad(WS.RELIEF_FLOOR_ANGLE)):
					continue # à plat, ou trop raide pour s'y tenir
				# Le bloc sous les pieds, et la case au-dessus de lui.
				var under := Vector3i(floori(x), f.cell.y, floori(z))
				if not Blocks.is_solid(world.get_block(under)):
					under.y -= 1
				if not Blocks.is_solid(world.get_block(under)) or f.y > under.y + 1.0 or Blocks.is_solid(world.get_block(under + Vector3i.UP)):
					continue
				# Un saut porte les pieds juste au-dessus de cette case, comptée depuis la grille.
				var feet := Vector3(x, f.y + 1.02, z)
				spots += 1
				var box := AABB(feet - Vector3(WS.PLAYER_RADIUS, 0, WS.PLAYER_RADIUS), Vector3(WS.PLAYER_RADIUS * 2, WS.PLAYER_HEIGHT, WS.PLAYER_RADIUS * 2))
				if world.body_fills(box, feet, under + Vector3i.UP):
					refused += 1
					if where.size() < 3:
						where.append([feet, under])
			for m: Array in works:
				world.apply_block_change(m[0], world.shape.block_at(m[0].x, m[0].y, m[0].z))
	world.free()
	t.check(spots > 500 and refused == 0, "%d endroits d'un flanc où l'on se tient, %d poses sous soi refusées %s" % [spots, refused, where])


## Un toit, un plancher, une marche en l'air : bâtis en planches, ils rendent sa grille au
## sol qu'ils couvrent ; en terre ou en sable, ce ne sont que des mottes, rondes comme les
## autres.
func _test_earth_roof() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var works := {
		"un escalier en diagonale": range(5).map(func(k: int) -> Vector3i: return Vector3i(k, k, 0)),
		"un encorbellement": [Vector3i(0, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 2, 0), Vector3i(1, 2, 0), Vector3i(2, 2, 0)],
		"un abri": [Vector3i(0, 0, 0), Vector3i(0, 1, 0), Vector3i(2, 0, 0), Vector3i(2, 1, 0), Vector3i(0, 2, 0), Vector3i(1, 2, 0), Vector3i(2, 2, 0)],
	}
	var places: Array[Vector3i] = Corps.places(shape, 6, 0, 0)
	t.check(places.size() == 6, "six prés plats")
	for what: String in works:
		for id: int in [Blocks.DIRT, Blocks.SAND]:
			var corners := 0
			var square := 0
			for c in places:
				var cells: Array = works[what]
				var g := Terre._window(shape, Terre._done(shape, cells.map(func(q: Vector3i) -> Array: return [c + q, id])), c.x - 3, c.z - 4, 12)
				for q: Vector3i in cells:
					if cells.has(q + Vector3i.UP):
						continue
					for k in 4: # ses coins du haut, sauf où la marche suivante le touche par l'arête : le même d'elle et de lui
						if cells.any(func(o: Vector3i) -> bool: return o.y == q.y + 1 and AABB(Vector3(o), Vector3.ONE).grow(0.01).has_point(Vector3(q.x + (k & 1), q.y + 1, q.z + (k >> 1)))):
							continue
						var r := g._coin(3 + q.x + (k & 1), c.y + q.y + 1, 4 + q.z + (k >> 1))
						corners += 1
						square += int(g.fp_[r].distance_to(g.fb_[r]) < 0.12)
			t.check(corners >= 6 * 8 and square == 0, "%s (%s) : %d coins, %d de cube" % [what, Blocks.get_display_name(id), corners, square])


## Sur la grève aussi, ce qu'on pose est une butte ; le sol d'origine y garde sa hauteur,
## où la nappe s'arrête.
func _test_shore_mound() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var corners := 0
	var square := 0
	var shore := 0
	var sunk := 0
	for i in 60000:
		if corners >= 4 * 120:
			break
		var x := rng.randi_range(80, WS.WORLD_SIZE - 80)
		var z := rng.randi_range(80, WS.WORLD_SIZE - 80)
		var h := shape.surface_height(x, z)
		if h != WS.SEA_LEVEL:
			continue
		var g := Terre._window(shape, Terre._done(shape, [[Vector3i(x, h, z), Blocks.SAND]]), x - 2, z - 2, 5)
		for k in 4:
			var cx := 2 + (k & 1)
			var cz := 2 + (k >> 1)
			var line := (cz + 1) * g.c_ + cx + 1
			if g.hi_[line] <= h: # sinon, ce coin est encore dans la pente
				var r := g._coin(cx, h + 1, cz)
				corners += 1
				square += int(g.fp_[r].distance_to(g.fb_[r]) < 0.12)
			if g.s_[line] < WS.SEA_LEVEL + ShownGround.SHORE.x:
				var r := g._coin(cx, h, cz)
				shore += 1
				sunk += int(absf(g.fp_[r].y - g.fb_[r].y) > 0.001)
	t.check(corners >= 400 and square == 0, "%d coins de tas posés au ras de l'eau, %d de cube" % [corners, square])
	t.check(shore > 100 and sunk == 0, "%d coins mouillés de la rive sous eux, %d ont changé de hauteur" % [shore, sunk])


## Une vitre dans une tranchée, un mur de verre sur le sol : là où le sol s'arrête contre le
## verre, ses coins sont ceux du cube de verre ; on verrait le jour entre les deux.
func _test_glass() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(t.TEST_SEED)
	var corners := 0
	var apart := 0
	for c: Vector3i in Corps.places(shape, 8, 0, 1):
		var works := []
		for k in 5: # une tranchée, la vitre en travers
			works.append([Vector3i(c.x + k - 2, c.y - 1, c.z), Blocks.AIR])
			works.append([Vector3i(c.x + k - 2, c.y - 2, c.z), Blocks.AIR])
		works.append([Vector3i(c.x, c.y - 2, c.z), Blocks.GLASS])
		works.append([Vector3i(c.x, c.y - 1, c.z), Blocks.GLASS])
		var g := Terre._window(shape, Terre._done(shape, works), c.x - 3, c.z - 3, 7)
		for k in 8:
			if g.lo_[(3 + ((k >> 1) & 1) + 1) * g.c_ + 3 + (k & 1) + 1] < c.y:
				continue # la peau, plus basse que le verre, ne le touche pas là
			var r := g._coin(3 + (k & 1), c.y - 2 + (k >> 2), 3 + ((k >> 1) & 1))
			corners += 1
			apart += int(g.fp_[r].distance_to(Vector3(3 + (k & 1), c.y - 2 + (k >> 2), 3 + ((k >> 1) & 1))) > 0.001)
	t.check(corners > 30 and apart == 0, "%d coins du sol contre une vitre, %d à côté" % [corners, apart])


## Ce que la carte graphique a copié ne reste pas aussi dans la mémoire : une base très
## creusée en garderait des dizaines de millions d'octets.
func _test_drawing_let_go() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var c: Vector2i = t._shown_sites(shape, 2, 47)[1]
	var key := Vector2i(floori(c.x / 16.0), floori(c.y / 16.0))
	var m := ReliefMesh.new()
	m.build(shape, t._shown_edits(shape, key, 60), key)
	var held := func() -> Array:
		var out := []
		for p: Dictionary in m.get_property_list():
			if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["type"] >= TYPE_PACKED_BYTE_ARRAY and p["type"] <= TYPE_PACKED_VECTOR4_ARRAY \
					and m.get(p["name"]).size() > 0:
				out.append(p["name"])
		return out
	var full: Array = held.call()
	m.liberer_dessin()
	var left: Array = held.call()
	t.check(full.size() > left.size() + 8 and left.has("pos"), "%d tableaux pleins après le calcul, %d une fois installé" % [full.size(), left.size()])
	t.check(m.allege == null and left.all(func(n: String) -> bool: return KEPT.has(n)), "rien du dessin ne reste : %s" % [left.filter(func(n: String) -> bool: return not KEPT.has(n))])


func _test_wells() -> void:
	var world := _bare(Terre.SEED)
	var corps := Corps.new(t, world)
	_terre._told("puits creusé sous soi, perché", await corps.wells_played(WELLS), 0)
	corps.put_away()
	world.free()
