extends RefCounted
## Tests des passages, à l'image : la vasque, ses barques, le voile, la carte ; appelés par
## tests/run_tests.gd dont ils emploient les outils (`t`). "--only=passage :".

const ID := Blocks.PASSAGE_STONE
const TRIANGLES := 400 # d'une vasque posée
const SIGN_GAP := 0.12 # d'une couleur à celles qui signalent une pierre de chemin

var t: Object
var s: Object # les outils des tests du voyage (travel_tests.gd)


func _init(tests: Object) -> void:
	t = tests
	s = load("res://tests/travel_tests.gd").new(tests)


func run() -> void:
	t._test("passage : jamais à bord d'un radeau", _test_ashore)
	t._test("passage : la vasque a sa forme à elle, avec une barque quand on la tient", _test_basin)
	t._test("passage : la vasque posée est de pierre, dans sa case, le pied au sol", _test_placed)
	t._test("passage : sa lumière est au-dessus de l'eau", _test_lamp)
	t._test("passage : en cubes, une barque peinte", _test_mark)
	t._test("passage : des réglages, pas des cas particuliers", _test_settings)
	t._test("passage : les barques", _test_boats)
	t._test("passage : les barques, où elles flottent", _test_afloat)
	t._test("passage : les autres partent et arrivent", _test_others)
	t._test("passage : la carte montre les bases reliées", _test_map)
	await t._test_async("passage : le voile dit où l'on va", _test_veil)


func _test_ashore() -> void:
	t.check(not Blocks.goes_aboard(Blocks.PASSAGE_STONE), "elle appartient à un lieu")


## Une forme qu'on ne prend pour aucune autre, sans sa couleur non plus ; rien de ce qui
## signale une pierre de chemin. Posée, elle attend ses barques.
func _test_basin() -> void:
	t.check(range(Blocks.COUNT).filter(func(id: int) -> bool: return Blocks.form_of(id) == Blocks.FORM_BASIN) == [ID], "une forme à elle seule")
	var held := MatterMesh.sculpt(ID)
	var placed := MatterMesh.sculpt(ID, false)
	t.check(placed.triangle_count() <= TRIANGLES and held.triangle_count() <= WS.MATTER_TRIANGLES_MAX,
		"légère : %d triangles posée (au plus %d), %d en main" % [placed.triangle_count(), TRIANGLES, held.triangle_count()])
	t.check(held.pieces.size() > placed.pieces.size() and _box(placed).end.y < 0.56 and _box(placed).size.y / _box(placed).size.x < _box(held).size.y / _box(held).size.x * 0.85,
		"une barque et son mât en main, pas de barque posée (%s, %s)" % [_box(held).size, _box(placed).size])
	# D'abord la pierre, l'argile du dedans et l'eau ; puis la mousse et ses gouttes.
	var bulges := placed.pieces.map(_bulge)
	t.check(bulges[0] > 0.0 and bulges[1] < 0.0 and placed.pieces[2].nrm[0].y > 0.9 and bulges.slice(3).min() > 0.0,
		"pierre et mousse tournées vers le dehors, argile vers l'eau, l'eau vers le ciel (%s)" % [bulges])
	var gold := INF
	var turquoise := INF
	var glows := [0, 0]
	for k in 2:
		for piece: Sculpt.Piece in [placed, held][k].pieces:
			for c in piece.col:
				turquoise = minf(turquoise, t._color_gap(Color(c, 1.0), WS.WAYSTONE_LIGHT_COLOR))
				if c.a < 0.5:
					glows[k] += 1
					gold = minf(gold, t._color_gap(Color(c, 1.0), WS.MOTHER_LIGHT_COLOR))
	t.check(glows[0] > 0 and glows[1] > glows[0], "sa mousse luit, la lampe de la barque aussi (%s sommets)" % [glows])
	t.check(minf(gold, turquoise) > SIGN_GAP, "ni l'or ni le turquoise des pierres de chemin (écarts %.2f, %.2f)" % [gold, turquoise])
	var icon := BlockIcons.build_image(ID)
	var closest := 0.0
	var like := -1
	for id: int in Blocks.PLACEABLE + Blocks.UNLIMITED + [Blocks.UNKNOWN]:
		var part := BlockIcons.likeness(icon, BlockIcons.build_image(id)) if id != ID else 0.0
		if part > closest:
			closest = part
			like = id
	t.check(closest < t.ICON_LIKENESS_MAX, "icône reconnaissable sans sa couleur (%.2f, %s)" % [closest, Blocks.get_display_name(like)])


## Positif : les faces d'une pièce tournent le dos à son milieu ; négatif : elles le regardent.
static func _bulge(p: Sculpt.Piece) -> float:
	var middle := Vector3.ZERO
	for v in p.pos:
		middle += v / p.pos.size()
	var sum := 0.0
	for i in range(0, p.pos.size(), 3):
		sum += (p.pos[i + 2] - p.pos[i]).cross(p.pos[i + 1] - p.pos[i]).dot(p.pos[i] + p.pos[i + 1] + p.pos[i + 2] - middle * 3.0)
	return sum


static func _box(s: Sculpt) -> AABB:
	var box := AABB(s.pieces[0].pos[0], Vector3.ZERO)
	for piece in s.pieces:
		for p in piece.pos:
			box = box.expand(p)
	return box


## La même vasque, dessinée avec les ouvrages : sa matière (le grain) est de la pierre, celle
## de l'établi et du totem du bois. Sur une pente, le pied va jusqu'au sol le plus bas.
func _test_placed() -> void:
	t.check(OuvrageMesh.dessine(ID) and not ReliefView.en_cube(ID) and not ReliefMesh.is_relief(ID), "montrée par les ouvrages seuls")
	var square := Rect2i(128, 128, 16, 16)
	var at := Vector3i(134, 80, 134)
	for e: Array in [[ID, OuvrageMesh.Genre.PIERRE], [Blocks.TOTEM, OuvrageMesh.Genre.POUTRE], [Blocks.WORKBENCH, OuvrageMesh.Genre.POUTRE]]:
		var m := OuvrageMesh.new()
		m.construire({at: e[0]}, square, null, Allure.new())
		var kinds := {}
		for k in m.k0:
			kinds[k & 0xFF] = true
		t.check(kinds.keys() == [e[1]], "%s : une seule matière (%s)" % [Blocks.get_display_name(e[0]), kinds.keys()])
		if e[0] != ID:
			continue
		var box := AABB(m.p0[0], Vector3.ZERO)
		var out := 0
		for i in range(0, m.p0.size(), 3):
			for k in 3:
				box = box.expand(m.p0[i + k])
			out += int((m.p0[i + 2] - m.p0[i]).cross(m.p0[i + 1] - m.p0[i]).dot(m.n0[i] + m.n0[i + 1] + m.n0[i + 2]) >= -0.0001)
		box.position -= Vector3(at) - Vector3(square.position.x, 0, square.position.y)
		t.check(m.p0.size() / 3 == MatterMesh.sculpt(ID, false).triangle_count() and out == m.p0.size() / 3, "toutes ses faces, chacune du côté qu'elle montre (%d)" % out)
		t.check(box.position.x > -0.01 and box.position.z > -0.01 and box.end.x < 1.01 and box.end.z < 1.01 and absf(box.position.y) < 0.01
			and absf(box.end.y - OuvrageMesh.SCULPTE_HAUT) < 0.01, "dans sa case, à hauteur de taille (%s)" % box)
	# Au pays : l'endroit le plus penché de quelques carrés.
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var steep := Vector3i.ZERO
	var most := 0.0
	var ground: ReliefMesh = null
	for k: Vector2i in [Vector2i(40, 40), Vector2i(50, 62), Vector2i(66, 48), Vector2i(72, 70)]:
		var relief := ReliefMesh.new()
		relief.build(shape, ChunkEdits.new(), k)
		for z in range(k.y * 16 + 2, k.y * 16 + 14):
			for x in range(k.x * 16 + 2, k.x * 16 + 14):
				var y := shape.surface_height(x, z)
				var gap := relief.appui(x, y, z) - relief.appui_bas(x, y, z)
				if y > WS.SEA_LEVEL and gap > most and gap < 0.45 and relief.appui(x, y, z) > y - 0.5:
					most = gap
					steep = Vector3i(x, y, z)
					ground = relief
	t.check(most > 0.1, "une pente où la poser (%.2f sous le milieu)" % most)
	var on_slope := OuvrageMesh.new()
	on_slope.construire({steep: ID}, Rect2i(steep.x & ~15, steep.z & ~15, 16, 16), ground, Allure.new())
	var low := INF
	var high := -INF
	for p in on_slope.p0:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	t.check(absf(low - ground.appui_bas(steep.x, steep.y, steep.z)) < 0.02 and absf(high - steep.y - OuvrageMesh.SCULPTE_HAUT) < 0.01,
		"sur une pente : le pied au plus bas, le bord toujours à la même hauteur (%.2f, %.2f)" % [low - steep.y, high - steep.y])


func _test_lamp() -> void:
	var eau := (MatterMesh.BASIN_LEVEL + 0.5) * OuvrageMesh.SCULPTE_HAUT
	var cell := Vector3i(12, 70, -5)
	var lamp := BlockLights.Source.new(ID, cell).lamp() - Vector3(cell)
	t.check(lamp.y > eau and lamp.y < 1.35 and lamp.x == 0.5 and lamp.z == 0.5, "au-dessus de l'eau, au milieu (%s, l'eau à %.2f)" % [lamp, eau])
	t.check([Blocks.TOTEM, Blocks.LANTERN, Blocks.CAMPFIRE, Blocks.WAYSTONE_LIT].all(func(id: int) -> bool:
		return BlockLights.Source.new(id, cell).lamp() == Vector3(cell) + Vector3.ONE * 0.5), "sans réglage : au milieu du bloc")
	var light := Blocks.light_of(ID)
	var amber: Color = light["color"]
	t.check(light["energy"] < Blocks.light_of(Blocks.LANTERN)["energy"] and light["range"] < Blocks.light_of(Blocks.LANTERN)["range"] and amber.r > amber.g and amber.g > amber.b,
		"des lampes de barque : plus douces qu'une lanterne, ambrées")


## En cubes, le signe se lit seul : une coque large, un mât, des voiles ; dans les deux
## atlas, il ne ressemble à aucun autre bloc (_check_painted_tiles).
func _test_mark() -> void:
	t._check_painted_tiles([ID] as Array[int])
	var marks: Dictionary = BlockLibrary.STYLE_MARKS
	var boat: Array = marks[Blocks.mark_of(ID)]
	var rows := {}
	for r: Rect2i in boat:
		t.check(r.position % 2 == Vector2i.ZERO and r.size % 2 == Vector2i.ZERO and Rect2i(4, 4, 24, 24).encloses(r), "%s : des pixels entiers dans l'ancien style, hors du cadre" % r)
		for y in range(r.position.y, r.end.y, 2):
			rows[y] = int(rows.get(y, 0)) + r.size.x
	var ys := rows.keys()
	ys.sort()
	t.check(rows[ys[0]] <= 6 and rows[ys[-1]] >= 10 and rows.values().max() >= 18 and marks.values().count(boat) == 1, "une barque : fine en haut, large en bas (%s)" % rows)


## Ce que le jeu demande se lit dans la définition du bloc, jamais dans son id : un bloc
## réservé d'un prochain jalon suivra les mêmes règles.
func _test_settings() -> void:
	t.check(range(-1, Blocks.COUNT + 1).filter(Blocks.is_passage) == [ID], "pierre de passage : elle seule")
	t.check(Blocks.is_reserved_def({"key": "demain", "reserved": true}) and not Blocks.is_reserved_def({"key": "aujourd_hui"}), "réservé : la définition le dit")
	for id in Blocks.COUNT:
		if not Blocks.GRAINS.has(Blocks.carved_grain(id)) or not OuvrageMesh.GRAINS.has(Blocks.carved_grain(id)) or (Blocks.get_def(id).has("grain") and not Blocks.is_carved(id)):
			t.check(false, "%s : un grain connu, sur un bloc sculpté" % Blocks.get_display_name(id))
	t.check(Blocks.carved_grain(ID) == Blocks.GRAIN_STONE and Blocks.carved_grain(Blocks.TOTEM) == Blocks.GRAIN_WOOD, "de la pierre ; du bois sans mention")


# --- Les barques -------------------------------------------------------------------------

## Un livre où l'essai décide des pierres, de leurs bases et des lieux ouverts.
class Shelf extends PassageBook:
	var stones: Array[Vector3i] = []
	var owners := {} # case -> id de la base
	var ways := {} # case -> lieux ouverts
	func cells() -> Array[Vector3i]:
		return stones
	func base_at(cell: Vector3i) -> Dictionary:
		return {"id": owners[cell]} if owners.has(cell) else {}
	func base_places(cell: Vector3i) -> Array[Dictionary]:
		var out: Array[Dictionary] = [{"shut": Passages.Shut.NO_STONE}, {"shut": Passages.Shut.NEVER_SEEN}]
		for i: int in ways.get(cell, 0):
			out.append({"shut": Passages.Shut.NO})
		return out


## Un joueur debout en `at` et les barques qu'il voit : [Player, PassageBoats].
func _watch(world: World, book: PassageBook, at: Vector3) -> Array:
	var me: Player = load("res://client/player.tscn").instantiate()
	me.position = at
	me.process_mode = Node.PROCESS_MODE_DISABLED
	t.root.add_child(me)
	var boats := PassageBoats.new()
	boats.process_mode = Node.PROCESS_MODE_DISABLED
	t.root.add_child(boats)
	boats.setup(world, me, book)
	boats._process(0.0)
	return [me, boats]


## Ce que dit une pierre se compte : autant de barques à flot, voile levée, que de lieux
## ouverts à ce joueur ; aucun, ou pas sa base : une seule, tirée sur le bord.
func _test_boats() -> void:
	t.check(range(-1, 8).map(PassageBoats.fleet) == [0, 0, 1, 2, 3, 4, 5, 5, 5] and PassageBoats.FLEET.size() == WS.PASSAGE_BOATS_MAX, "une par lieu, cinq au plus")
	var server: GameServer = s._open()[0]
	var world := server.world
	var tom: ServerPlayer = s._enter(server, 5, "Tom")
	var lea: ServerPlayer = s._enter(server, 6, "Léa")
	var cabin: BaseManager.BaseData = s._house(server, tom, s.SKY)
	var stone: Vector3i = s._put_stone(server, cabin)
	var tower: BaseManager.BaseData = s._house(server, tom, s.SKY + s.FAR, "La tour")
	var book := PassageBook.new()
	var both := _watch(world, book, Vector3(stone))
	var me: Player = both[0]
	var boats: PassageBoats = both[1]
	me.nickname = "Tom"
	for base: BaseManager.BaseData in server.bases.bases.values():
		me.bases[base.id] = base.to_network()
	book.setup(world, me.bases, server.travel_keeper.info_for(tom), me, server.waystone_keeper.state, Journal.new(), server.rules())
	var shown := func() -> Array:
		boats._process(WS.LIGHT_UPDATE_INTERVAL)
		var seen := boats.shown(stone)
		return [seen.get("afloat"), seen.get("sails"), seen.get("ashore")]
	t.check(shown.call() == [0, 0, 1], "l'autre base n'a pas de pierre : une barque tirée sur le bord, l'eau dort (%s)" % [shown.call()])
	s._put_stone(server, tower)
	boats._process(0.0)
	var basin: PassageBoats.Basin = boats._basins[stone]
	t.check(basin.trip == 0.0 and not basin.leaves and boats.shown(stone) == {"afloat": 0, "sails": 0, "ashore": 0}, "l'autre base a enfin la sienne : une barque arrive")
	boats._process(WS.PASSAGE_BOAT_SECONDS)
	t.check(is_nan(basin.trip) and shown.call() == [1, 1, 0], "la voilà à flot, sa voile levée (%s)" % [shown.call()])
	# Rien ne se refait sans raison, même quand un bloc change au loin ou un autre joueur bouge.
	var before := boats.drawings
	for i in 20:
		boats._process(WS.LIGHT_UPDATE_INTERVAL)
	world.apply_block_change(stone + Vector3i(5, 3, 0), Blocks.PLANKS)
	boats._process(WS.LIGHT_UPDATE_INTERVAL)
	book.touch()
	boats._process(0.0)
	t.check(boats.drawings == before, "rien refait sans changement (%d dessins de plus)" % (boats.drawings - before))
	# Un bloc juste au-dessus couche les mâts ; retiré, les voiles se relèvent.
	world.apply_block_change(stone + Vector3i.UP, Blocks.PLANKS)
	t.check(shown.call() == [1, 0, 0], "sous un bloc : à flot, sans voile (%s)" % [shown.call()])
	world.apply_block_change(stone + Vector3i.UP, Blocks.AIR)
	t.check(shown.call() == [1, 1, 0], "le bloc retiré : la voile revient")
	# La même pierre, vue de Léa, qui n'est pas de la maison.
	me.nickname = lea.nickname
	book.touch()
	t.check(shown.call() == [0, 0, 1], "pas sa base : une barque tirée sur le bord")
	me.nickname = "Tom"
	book.touch()
	me.position += Vector3(500, 0, 0)
	t.check(shown.call() == [null, null, null] and boats._basins.is_empty(), "trop loin : plus rien")
	me.position = Vector3(stone)
	t.check(shown.call() == [1, 1, 0] and is_nan(boats._basins[stone].trip), "revenu près d'elle : elle est là, sans arriver")
	world.apply_block_change(stone, Blocks.AIR)
	t.check(shown.call() == [null, null, null], "pierre reprise : plus de barque")
	world.apply_block_change(stone, ID)
	boats._process(0.0)
	t.check(boats._basins[stone].trip == 0.0 and not boats._basins[stone].leaves, "la seconde pierre posée sous ses yeux : une barque y arrive aussi")
	boats.free()
	me.free()
	s._shut(server)


## Elles flottent sur l'eau que montrent les ouvrages, dans la vasque, sans se toucher ;
## la barque qui dort est à cheval sur le bord ; avec les cubes, sur le dessus du bloc.
func _test_afloat() -> void:
	var box := PassageBoats.mesh().get_aabb()
	t.check(PassageBoats.mesh().get_surface_count() == 1 and PassageBoats.mesh().surface_get_array_len(0) / 3 <= TRIANGLES, "un maillage, léger (%d triangles)" % (PassageBoats.mesh().surface_get_array_len(0) / 3))
	t.check(MatterMesh.BASIN_LEVEL + box.end.y > 0.49 + 0.25, "les mâts dépassent du bord d'un quart de bloc au moins (%.2f)" % (MatterMesh.BASIN_LEVEL + box.end.y))
	var bare := PassageBoats.new_node(null)
	t.check(bare.multimesh.use_colors, "une couleur par barque : sans elle, noires avec le moteur Compatibility")
	bare.free()
	var hull := _hull()
	for n in range(1, WS.PASSAGE_BOATS_MAX + 1):
		var size: float = PassageBoats.FLEET[n - 1][0]
		var radius: float = PassageBoats.FLEET[n - 1][1]
		var out := 0.0
		for p in hull: # la proue suit le tour
			out = maxf(out, Vector2(radius + p.z * size, p.x * size).length())
		t.check(out < PassageBoats.WATER_RADIUS - 0.01, "%d barques : dans la vasque (%.3f du milieu)" % [n, out])
		var gap := INF
		for p in hull:
			for q in hull:
				var a := Vector2(radius + p.z * size, p.x * size)
				var b := Vector2(radius + q.z * size, q.x * size).rotated(TAU / n)
				gap = minf(gap, a.distance_to(b))
		t.check(n == 1 or gap > 0.02, "%d barques : jamais l'une dans l'autre (%.3f)" % [n, gap])
	for watered: bool in [true, false]:
		var pieces := PassageBoats.pieces_of(0, false, NAN, false, watered)
		var lying: Transform3D = pieces[-1][0]
		var low := INF
		var high := -INF
		var across := 0.0 # sa longueur, vue du côté où elle en montre le plus
		for p in hull:
			low = minf(low, (lying * p).y)
			high = maxf(high, (lying * p).y)
			for q in hull:
				across = maxf(across, Vector2((lying * p).x - (lying * q).x, (lying * p).z - (lying * q).z).length())
		t.check(pieces.size() == 1 + int(watered) and (low > -0.03 if watered else absf(low) < 0.03), "au repos : %s (%.3f)" % ["sur le bord" if watered else "couchée sur le cube", low])
		# Dans un creux du sol, les yeux sont à peine plus hauts que la vasque.
		t.check(across > 1.5 * (high - low) and (not watered or (low + high) * 0.5 > MatterMesh.BASIN_TURN[-2][0] - MatterMesh.BASIN_LEVEL), "plus longue que haute, et au-dessus du bord : une barque, pas un éclat (%.2f sur %.2f)" % [across, high - low])
	# La même place que l'eau de l'ouvrage, sur le plat comme en pente.
	var server: GameServer = s._open()[0]
	var world := server.world
	var boats := PassageBoats.new()
	boats._world = world
	var cells: Array[Vector3i] = []
	for z in range(660, 760, 20):
		for x in range(660, 760, 20):
			cells.append(Vector3i(x, world.shape.surface_height(x, z), z))
	cells = cells.filter(func(c: Vector3i) -> bool: return c.y > WS.SEA_LEVEL + 1)
	t.check(boats._water_of(cells[0]).origin.is_equal_approx(Vector3(cells[0]) + Vector3(0.5, 1.0, 0.5)), "en cubes : sur le dessus du bloc")
	var stand := NoSquare.new()
	world.relief = stand
	ReliefMesh.prepare()
	var pieces := MatterMesh.sculpt(ID, false).pieces
	var first: int = pieces[0].pos.size() + pieces[1].pos.size()
	var worst := 0.0
	var aside := 0.0
	var lifts := {}
	for c in cells:
		world.edits.set_block(c, ID, Blocks.AIR)
		world._shown.clear()
		var key := ReliefView.key_of(c.x, c.z)
		var ground := ReliefMesh.new()
		ground.build(world.shape, world.edits, key)
		var work := OuvrageMesh.new()
		work.construire({c: ID}, Rect2i(key * ReliefMesh.SIZE, Vector2i(16, 16)), ground, Allure.new())
		var water := AABB(work.p0[first], Vector3.ZERO)
		for i in pieces[2].pos.size():
			water = water.expand(work.p0[first + i])
		var there := water.get_center() + Vector3(key.x * ReliefMesh.SIZE, PassageBoats.WATER_ABOVE, key.y * ReliefMesh.SIZE)
		var off := boats._water_of(c).origin - there
		worst = maxf(worst, absf(off.y))
		aside = maxf(aside, Vector2(off.x, off.z).length()) # les encoches du bord mordent sur l'eau
		lifts[snappedf(there.y - c.y, 0.02)] = true
		world.edits.set_block(c, Blocks.AIR, Blocks.AIR)
	t.check(worst < 0.002 and aside < 0.03 and lifts.size() > 2, "sur l'eau que montre la pierre, la terre plate ou penchée (%.4f trop haut ou trop bas, %.3f de côté, %d hauteurs)" % [worst, aside, lifts.size()])
	# Un mur devant la pierre : elle se tourne, ses barques avec elle.
	var book := Shelf.new()
	book.stones = [cells[0]]
	world.apply_block_change(cells[0], ID)
	var both := _watch(world, book, Vector3(cells[0]))
	var node: Node3D = both[1]._basins[cells[0]].node
	var front := node.transform.basis.z.normalized()
	world.apply_block_change(cells[0] + Vector3i(front.round()), Blocks.PLANKS)
	both[1]._process(0.0)
	t.check(node.transform.basis.z.normalized().distance_to(front) > 0.5, "un mur devant : elles se tournent avec la pierre (%s)" % front)
	for n: Node in both:
		n.free()
	world.relief = null
	stand.free()
	boats.free()
	s._shut(server)


## Le relief est affiché, mais aucun carré n'est là : le monde calcule lui-même son sol.
class NoSquare extends Node3D:
	func square_at(_x: int, _z: int) -> ShownGround:
		return null


## La coque d'une barque, vue de dessus.
func _hull() -> PackedVector3Array:
	var arrays := PassageBoats.mesh().surface_get_arrays(0)
	var out := PackedVector3Array()
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		if arrays[Mesh.ARRAY_TEX_UV][i].x <= PassageBoats.Part.HULL:
			out.append(arrays[Mesh.ARRAY_VERTEX][i])
	return out


## Un autre joueur saute d'une pierre à celle d'une autre base : une barque s'éloigne, une
## autre accoste. Rien d'autre n'y ressemble : ni un retour chez soi, ni un réveil.
func _test_others() -> void:
	var server: GameServer = s._open()[0]
	var book := Shelf.new()
	var here := Vector3i(400, 100, 400)
	var there := here + Vector3i(30, 0, 0)
	var third := here + Vector3i(0, 0, 20)
	book.stones = [here, there, third]
	book.owners = {here: 1, there: 2, third: 1}
	book.ways = {here: 1}
	var both := _watch(server.world, book, Vector3(here))
	var boats: PassageBoats = both[1]
	var trips := func() -> Array:
		return [here, there, third].map(func(c: Vector3i) -> bool: return not is_nan(boats._basins[c].trip))
	var at := func(c: Vector3i, away: float) -> Vector3: return Vector3(c) + Vector3(0.5 + away, 0.0, 0.5)
	for jump: Array in [["un retour chez soi, loin de toute pierre", at.call(here, 1.5), at.call(here, -40.0)],
			["un réveil", at.call(here, 200.0), at.call(there, 1.5)],
			["chez soi, loin de sa pierre", at.call(here, 1.5), at.call(there, WS.PASSAGE_JUMP_TO + 2.0)],
			["de trop loin pour y avoir touché", at.call(here, -WS.PASSAGE_JUMP_FROM - 1.0), at.call(there, 1.5)],
			["dans la même base", at.call(here, 1.5), at.call(third, 1.5)]]:
		boats.seen_jump(jump[1], jump[2])
		t.check(trips.call() == [false, false, false], "%s : les barques ne bougent pas" % jump[0])
	book.owners.erase(there)
	boats.seen_jump(at.call(here, 1.5), at.call(there, 1.5))
	t.check(trips.call() == [false, false, false], "une pierre sans base : rien")
	book.owners[there] = 2
	boats.seen_jump(at.call(here, 6.0), at.call(there, 1.5))
	t.check(trips.call() == [true, true, false] and boats._basins[here].leaves and not boats._basins[there].leaves, "d'une base à l'autre : l'une part, l'autre arrive")
	# Celle qui part s'éloigne en rapetissant ; à la pierre où il arrive, dont l'eau dormait
	# pour ce joueur, une barque accoste puis s'en va.
	var span := func(c: Vector3i) -> float:
		var out := 0.0
		for piece: Array in boats._basins[c].pieces:
			out = maxf(out, (piece[0] as Transform3D).basis.get_scale().x if piece[1].r >= 0.0 else 0.0)
		return out
	var sizes := [[], []]
	for i in 25:
		sizes[0].append(span.call(here))
		sizes[1].append(span.call(there))
		boats._process(WS.PASSAGE_BOAT_SECONDS / 10.0)
	var whole: float = PassageBoats.FLEET[0][0]
	t.check(is_equal_approx(sizes[0][0], whole) and sizes[0][10] < 0.05 and sizes[0][3] > sizes[0][6] and is_equal_approx(sizes[0][24], whole), "elle part, puis revient attendre (%s)" % [sizes[0]])
	t.check(sizes[1][0] < 0.05 and sizes[1][10] > 0.95 and sizes[1][24] == 0.0, "elle accoste, puis s'en va (%s)" % [sizes[1]])
	t.check(trips.call() == [false, false, false], "puis tout est comme avant")
	var still := boats.drawings
	boats._process(1.0)
	t.check(boats.drawings == still, "et plus rien ne se refait")
	# Soi-même : la barque arrive, une fois le voile parti, même si la pierre vient d'entrer en vue.
	both[0].position = Vector3(500, 100, 500)
	boats._look_around()
	both[0].position = Vector3(here)
	boats.arrived_at(here)
	t.check(boats._basins[here].trip < 0.0 and not boats._basins[here].leaves, "à son arrivée, sa barque attend que le voile parte, puis accoste")
	# Le signal vient du joueur affiché, au seul moment où il est replacé d'un coup.
	var other := RemotePlayer.new()
	var jumps: Array = []
	other.jumped.connect(func(a: Vector3, b: Vector3) -> void: jumps.append([a, b]))
	other._has_state = true
	other.position = at.call(here, 1.5)
	other.set_state([5, at.call(here, 2.5), 0.0, 0.0])
	t.check(jumps.is_empty(), "un pas : aucun saut")
	other.set_state([5, at.call(there, 1.5), 0.0, 0.0])
	t.check(jumps == [[at.call(here, 1.5), at.call(there, 1.5)]], "replacé au loin : il le dit (%s)" % [jumps])
	other.free()
	for node: Node in both:
		node.free()
	s._shut(server)


## Une petite coupe avec le nom des bases que l'on rejoint ; sa ligne dans la légende
## seulement s'il y en a une.
func _test_map() -> void:
	var plain := MapView.legend_entries(true)
	t.check(MapView.legend_entries(true, [], true) == plain + MapView.LEGEND_PASSAGES and MapView.LEGEND_PASSAGES[0]["text"] == "base reliée",
		"la légende la dit après le reste, et seulement s'il y en a une")
	var server: GameServer = s._open()[0]
	var tom: ServerPlayer = s._enter(server, 5, "Tom")
	var cabin: BaseManager.BaseData = s._house(server, tom, s.SKY)
	var tower: BaseManager.BaseData = s._house(server, tom, s.SKY + s.FAR, "La tour")
	var shed: BaseManager.BaseData = s._house(server, tom, s.SKY - s.FAR, "La remise")
	s._put_stone(server, cabin)
	var me := Player.new()
	me.nickname = "Tom"
	var map := MapView.new()
	t.check(map.linked_bases().is_empty(), "sans joueur : aucune")
	map.player = me
	t.check(map.linked_bases().is_empty(), "sans livre : aucune")
	for base: BaseManager.BaseData in server.bases.bases.values():
		me.bases[base.id] = base.to_network()
	me.passages = PassageBook.new()
	me.passages.setup(server.world, me.bases, server.travel_keeper.info_for(tom), me, server.waystone_keeper.state, Journal.new(), server.rules())
	t.check(map.linked_bases().is_empty(), "une seule pierre : elle ne mène nulle part")
	s._put_stone(server, tower)
	t.check(map.linked_bases() == {cabin.id: true, tower.id: true} and not map.linked_bases().has(shed.id), "deux pierres : ces deux bases-là")
	map.free()
	me.free()
	s._shut(server)
	# La coupe est au bout du nom le plus proche de sa base, de quelque côté qu'il soit écrit.
	var frame := Rect2(0, 0, 600, 600)
	var words := Vector2(150, 20)
	var free: Array[Vector3] = []
	var star: Array[Vector3] = [Vector3(330, 300, 20)]
	var at := Vector2(300, 300)
	for near: Array in [[free, "à droite"], [star, "à gauche"]]:
		var box := MapView.faint_label_rect(at, words, near[0], frame)
		var cup := MapView.cup_place(at, box)
		t.check(box.has_point(cup) and absf(cup.x - at.x) < 30.0 and (box.position.x > at.x) == (near[1] == "à droite"), "un nom écrit %s : la coupe est à côté de la base (%.0f points)" % [near[1], absf(cup.x - at.x)])
	# Trois bases voisines : aucun nom sur un autre, tant qu'il reste une place.
	var names: Array[Rect2] = []
	for base_at: Vector2 in [at, at + Vector2(40, -12), at + Vector2(-24, 14)]:
		var box := MapView.faint_label_rect(base_at, words, free, frame, MapView.FAINT_MARK_SIZE, names)
		t.check(not names.any(func(n: Rect2) -> bool: return n.intersects(box)), "%d noms voisins : chacun se lit (%s)" % [names.size() + 1, box])
		names.append(box)


## Après un passage, le voile se met toujours, avec le paysage de la contrée et le nom de la
## base ; il n'attend plus les terres lointaines. La première arrivée ne change pas.
func _test_veil() -> void:
	t._cleanup_test_world()
	var me: Player = await t._start_game()
	var game: Node = t._game
	var veil: ArrivalVeil = game.hud.veil
	var usual: String = game.hud.loading.text
	t.check(not game.veils and not veil.up and me.landing == null and usual == "Le pays se dessine…", "sans écran, pas de voile (%s)" % usual)
	await t._relief_settled()
	game.set_process(false)
	var here := Vector3i(me.global_position.floor())
	var totem := here + Vector3i(2, 0, 0)
	me.bases[900] = {"id": 900, "name": "La cabane du haut", "owner_name": "Tom", "totem": totem, "guests": []}
	# La première fois : tout est attendu, rien n'est dit de plus.
	game._settled = false
	game.veils = true
	me.waiting_for_terrain = true
	veil.raise()
	game._update_arrival(0.1)
	t.check(veil.up and game.hud.loading.text == usual and veil._sketch.region == RegionSketch.ARRIVAL, "première arrivée : le rivage, « %s »" % game.hud.loading.text)
	me.waiting_for_terrain = false
	var allure := VisualSettings.allure()
	VisualSettings._allure = Unready.new()
	for i in WS.ARRIVAL_CALM_FRAMES * 3:
		game._update_arrival(0.02)
		await t.process_frame
	t.check(veil.up and not game._settled, "les terres lointaines manquent : elle les attend")
	t.check(game._warm_up != null and game._warm_up.get_children().any(func(n: Node) -> bool: return n is MultiMeshInstance3D and n.multimesh.mesh == PassageBoats.mesh()),
		"derrière le voile, une barque se prépare")
	veil.lift()
	t.check(game._settled, "le pays s'est montré une fois")
	# Un passage, dans la même base ou celle d'à côté : le pays est là, il se met quand même.
	var gate := here + Vector3i(1, 0, 0)
	me.landing = gate
	game._update_arrival(0.0)
	t.check(veil.up and me.veiled, "un passage : le voile, même si le pays est là")
	t.check(game.hud.loading.text == "Vers « La cabane du haut »…", "il dit où l'on va (%s)" % game.hud.loading.text)
	var region: String = game.server.journal_keeper.region_at(me.global_position)
	t.check(veil._sketch.region == region and region != RegionSketch.ARRIVAL,
		"et montre la contrée (%s)" % region)
	t.check(me.landing == gate, "le voile est là : la pierre attend")
	# Le lointain manque : il se lève quand même dès que relief et forêt sont là.
	var steps := 0
	while veil.up and steps < 100:
		game._update_arrival(0.02)
		steps += 1
		await t.process_frame
	VisualSettings._allure = allure
	t.check(not veil.up and steps <= WS.ARRIVAL_CALM_FRAMES + 5, "il n'attend pas les terres lointaines (%d images)" % steps)
	t.check(me.landing == null and game.hud.loading.text == usual, "levé : la pierre et les mots sont oubliés (%s)" % game.hud.loading.text)
	# Le même endroit une seconde fois : il se remet.
	me.landing = gate
	game._update_arrival(0.0)
	t.check(veil.up, "le passage suivant : de nouveau")
	veil.lift()
	t.check(me.landing == null, "levé, oublié")
	# H : il ne se met que si le pays manque, comme avant ; il dit aussi où l'on va.
	me.waiting_for_terrain = true
	game._update_arrival(0.0)
	t.check(not veil.up and game.hud.loading.text == "Vers « La cabane du haut »…", "retour chez soi, le pays est là : pas de voile, mais les mots")
	me.waiting_for_terrain = false
	game._update_arrival(0.0)
	t.check(game.hud.loading.text == usual, "les mots oubliés ensuite")
	me.global_position += Vector3(400, 0, 0)
	me.waiting_for_terrain = true
	game._update_arrival(0.0)
	t.check(veil.up and game.hud.loading.text == usual, "le pays manque : le voile, comme avant ; hors d'une base, les mots de toujours")
	me.waiting_for_terrain = false
	veil.lift()
	t._stop_game()


## Une allure dont les terres lointaines ne sont jamais prêtes.
class Unready extends Allure:
	func prete() -> bool:
		return false
