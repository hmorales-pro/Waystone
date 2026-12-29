extends RefCounted
## Tests de l'arbre qu'on coupe, règle et serveur (world/felling.gd, GameServer._strike_tree,
## server/grove_keeper.gd), appelés par tests/run_tests.gd dont ils emploient les outils
## (`t`). Son dessin : tests/tree_look_tests.gd, qui emprunte `trees`, `log_at` et `take`.
## --only=arbre.

const UP := Vector3i.UP
const DOWN := Vector3i.DOWN

var t: Object
var _log: Object # ce que le serveur d'essai envoie (_open)


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("arbre coupé : la règle, coup par coup", _test_rule)
	t._test("arbre coupé : ce qui le retient, et les arbres d'avant", _test_kept)
	t._test("arbre coupé : ce qui pend à une feuille, ce qui tient au sol", _test_hanging)
	t._test("arbre coupé : le toit d'une maison qui touche ses feuilles", _test_roof)
	t._test("arbre coupé : où il tombe", _test_way)
	t._test("arbre coupé : un autre arbre, évité quand on peut", _test_others)
	t._test("arbre coupé : le côté de l'encoche, et le feuillage qu'il rend", _test_side)
	t._test("arbre coupé : ce qui passe par le réseau", _test_network)
	t._test("arbre coupé : par le serveur, seul et à deux", _test_server)
	t._test("arbre coupé : une lanterne pendue, par le serveur", _test_server_hanging)
	t._test("arbre coupé : contre une maison, par le serveur", _test_server_house)
	t._test("arbre coupé : le feuillage ne se gagne pas sans fin", _test_leaf_loop)
	t._test("arbre coupé : à qui l'on parle, et dans quel ordre", _test_messages)
	t._test("arbre coupé : deux coups dans la même image, un coup en retard", _test_same_frame)
	t._test("arbre coupé : chez un autre, près d'une pierre, sous un verrou", _test_protected)
	t._test("arbre coupé : ce qu'un joueur avait ôté chez lui à tort lui revient", _test_given_back)
	t._test("arbre coupé : un sac presque plein", _test_full_bag)
	t._test("arbre coupé : ni sur un radeau, ni sur une bête", _test_corridor)
	t._test("arbre coupé : le jour de la chute, gardé avec le monde", _test_felled_day)
	t._test("arbre coupé : ce qu'on ne sait pas lire reste écrit", _test_felled_unread)
	t._test("arbre coupé : ce que coûte le dernier coup", _test_cost)


## Quelques arbres de la seed d'essai, `each` au plus de chaque hauteur.
func trees(shape: WorldShape, n := 6, each := 2) -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	var spawn := shape.find_spawn_point()
	var c := Vector2i(WorldFeatures.cell_of(floori(spawn.x), WS.TREE_CELL), WorldFeatures.cell_of(floori(spawn.z), WS.TREE_CELL))
	var heights := {}
	for r in 40:
		for dx in range(-r, r + 1):
			for dz: int in ([-r, r] if absi(dx) < r else range(-r, r + 1)):
				var tree := WorldFeatures.tree_cell(shape, c.x + dx, c.y + dz)
				var h := tree.w - tree.z
				if tree.w != 0 and heights.get(h, 0) < each:
					heights[h] = heights.get(h, 0) + 1
					out.append(tree)
					if out.size() >= n:
						return out
	return out


static func log_at(tree: Vector4i, i: int) -> Vector3i:
	return Vector3i(tree.x, tree.z + i, tree.y)


static func take(shape: WorldShape, edits: ChunkEdits, cells: Array) -> void:
	for p: Vector3i in cells:
		edits.set_block(p, Blocks.AIR, shape.block_at(p.x, p.y, p.z))


func _test_rule() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var some := trees(shape)
	t.check(some.size() >= 4, "des arbres d'essai (%d)" % some.size())
	for tree in some:
		var edits := ChunkEdits.new()
		var n := tree.w - tree.z
		var f := Felling.read(shape, edits, tree)
		t.check(f.is_whole() and f.stands() and f.notch() == 0.0 and f.log_count() == n and f.leaves.size() + n == ForetView.blocs_de(shape, tree).size(),
			"intact : %d rondins, %d feuilles" % [n, f.leaves.size()])
		t.check(Felling.tree_at(shape, log_at(tree, 0)) == tree and Felling.tree_at(shape, f.leaves[0]) == tree
			and Felling.tree_at(shape, log_at(tree, 0) + Vector3i.DOWN) == Vector4i.ZERO and Felling.tree_at(shape, log_at(tree, 0) + Vector3i(1, 0, 0)) == Vector4i.ZERO, "de quel arbre est un bloc")
		# À la main, où que l'on vise : un rondin par coup, du plus haut au plus bas.
		var last := 0.0
		for k in n - 1:
			f = Felling.read(shape, edits, tree)
			t.check(k == 0 or f.notch() > last and f.notch() <= WS.NOTCH_MOST + 0.0001, "l'entaille se creuse à chaque coup (%s)" % f.notch())
			t.check(k != 1 or is_equal_approx(f.notch(), WS.NOTCH_LEAST), "au premier coup, une petite encoche (%s)" % f.notch())
			last = f.notch()
			var aim := log_at(tree, k % f.log_count())
			var hit := f.strike(aim, 0)
			var fall := k == n - 2
			t.check(hit["logs"] == [log_at(tree, n - 1 - k)] and hit["next"] == (Felling.Next.FALL if fall else Felling.Next.LOG)
				and hit["leaves"] == (f.leaves if fall else []), "coup %d sur %d : %s" % [k + 1, n, hit["next"]])
			t.check(Felling.first_taken(shape, edits, aim) == log_at(tree, n - 1 - k), "ce que devine le joueur")
			var guess := Felling.guess(shape, edits, aim)
			t.check(guess["falls"] == fall and (guess["tree"] as Felling).tree == tree, "et s'il le voit déjà tomber (%s)" % guess["falls"])
			take(shape, edits, hit["logs"] + hit["leaves"])
		t.check(is_equal_approx(last, WS.NOTCH_MOST), "au bord de tomber : l'entaille au plus profond (%s)" % last)
		f = Felling.read(shape, edits, tree)
		t.check(f.logs[0] and f.log_count() == 1 and f.leaves.is_empty() and f.strike(log_at(tree, 0), 0)["next"] == Felling.Next.BLOCK, "reste la souche, qui se prend comme un bloc")
		# La hache.
		f = Felling.read(shape, ChunkEdits.new(), tree)
		for i in n:
			var hit := f.strike(log_at(tree, i), 5)
			t.check(hit["next"] == Felling.Next.FALL and hit["logs"].size() == n - 1 and not hit["logs"].has(log_at(tree, 0)), "hache : d'un coup, la souche reste")
		t.check(Felling.guess(shape, ChunkEdits.new(), log_at(tree, 0), 5)["falls"] and not Felling.guess(shape, ChunkEdits.new(), log_at(tree, 0), 5, 2)["falls"]
			and Felling.guess(shape, ChunkEdits.new(), f.leaves[3], 5) == {"first": f.leaves[3], "tree": null, "falls": false}, "deviné : la hache l'abat, sauf sac presque plein ; une feuille, non")
		t.check(f.strike(log_at(tree, 0), 5, 2)["logs"].size() == 2 and f.strike(log_at(tree, 0), 5, 2)["next"] == Felling.Next.LOG, "un sac presque plein : deux rondins, et l'arbre tient")
		# Une feuille : elle seule.
		t.check(f.strike(f.leaves[3], 0)["next"] == Felling.Next.BLOCK, "une feuille : elle seule")


func _test_kept() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree := trees(shape)[0]
	var n := tree.w - tree.z
	var whole := Felling.read(shape, ChunkEdits.new(), tree)
	var foot := log_at(tree, 0)
	# Un bloc posé dans la couronne, dessus, contre le tronc : il ne tombe plus.
	for spot: Vector3i in [whole.leaves[0], log_at(tree, n) + UP, log_at(tree, 1) + Vector3i.LEFT, log_at(tree, 1)]:
		var edits := ChunkEdits.new()
		edits.set_block(spot, Blocks.PLANKS, shape.block_at(spot.x, spot.y, spot.z))
		var f := Felling.read(shape, edits, tree)
		t.check(f.carries and f.strike(foot, 5)["next"] == Felling.Next.BLOCK and f.notch() == 0.0 and Felling.first_taken(shape, edits, foot) == foot, "il porte quelque chose (%s)" % (spot - foot))
	# Au pied, ou à côté : il tombe.
	for spot: Vector3i in [foot + Vector3i.LEFT, foot + Vector3i(3, 0, 0)]:
		for id: int in [Blocks.CAMPFIRE, Blocks.PLANKS]:
			var edits := ChunkEdits.new()
			edits.set_block(spot, id, shape.block_at(spot.x, spot.y, spot.z))
			t.check(not Felling.read(shape, edits, tree).carries, "un feu à son pied ne le retient pas (%s)" % (spot - foot))
	whole.kept = true
	t.check(whole.strike(foot, 5)["next"] == Felling.Next.BLOCK, "chez un autre, ou près d'une pierre : bloc par bloc")
	# Les arbres d'avant : sans pied, sans tronc, sans feuilles.
	var edits := ChunkEdits.new()
	take(shape, edits, [foot])
	var f := Felling.read(shape, edits, tree)
	var hit := f.strike(log_at(tree, 1), 0)
	t.check(hit["next"] == Felling.Next.FALL and hit["logs"].size() == n - 1 and hit["leaves"] == f.leaves, "sans pied : il tombe au premier coup, et rend ses rondins")
	take(shape, edits, range(n).map(func(i: int) -> Vector3i: return log_at(tree, i)))
	f = Felling.read(shape, edits, tree)
	hit = f.strike(f.leaves[5], 0)
	t.check(hit["next"] == Felling.Next.FALL and hit["logs"].is_empty() and hit["leaves"].size() == f.leaves.size() - 1 and not hit["leaves"].has(f.leaves[5]), "une couronne en l'air s'en va à la première feuille prise")
	# Coupé à moitié avant cette règle : un bout de tronc reste, caché dans la couronne, avec
	# ou sans le pied. Plus rien ne la tient : la première feuille emporte tout, sauf la souche.
	for first in 2:
		for left in range(0 if first == 1 else 1, n - first):
			edits = ChunkEdits.new()
			take(shape, edits, range(first, n - left).map(func(i: int) -> Vector3i: return log_at(tree, i)))
			f = Felling.read(shape, edits, tree)
			hit = f.strike(f.leaves[5], 0)
			var hidden := range(n - left, n).map(func(i: int) -> Vector3i: return log_at(tree, i))
			t.check(not f.stands() and hit["next"] == Felling.Next.FALL and hit["logs"] == hidden and hit["leaves"].size() == f.leaves.size() - 1,
				"%s, %d rondins cachés dans la couronne : une feuille, et tout vient (%s)" % ["sa souche" if first == 1 else "sans pied", left, hit["logs"].size()])
			t.check(left == 0 or f.strike(f.leaves[5], 0, left - 1)["next"] == Felling.Next.BLOCK, "pas la place pour ces rondins : la feuille seule")
	edits = ChunkEdits.new()
	take(shape, edits, range(1, n).map(func(i: int) -> Vector3i: return log_at(tree, i)) + whole.leaves.slice(1))
	t.check(Felling.read(shape, edits, tree).strike(whole.leaves[0], 0)["next"] == Felling.Next.BLOCK, "la dernière feuille : elle seule")
	edits = ChunkEdits.new()
	take(shape, edits, whole.leaves)
	t.check(Felling.read(shape, edits, tree).strike(foot, 0)["next"] == Felling.Next.BLOCK, "un tronc nu : bloc par bloc")


func _test_hanging() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var put := func(edits: ChunkEdits, p: Vector3i, id: int) -> void: edits.set_block(p, id, shape.block_at(p.x, p.y, p.z))
	var walls := 0
	var hung := {}
	for tree in trees(shape):
		var whole := Felling.read(shape, ChunkEdits.new(), tree)
		var foot := log_at(tree, 0)
		for low: Vector3i in whole.leaves.filter(func(p: Vector3i) -> bool: return p.y == tree.w - WS.TREE_CROWN_DROP):
			if shape.block_at(low.x, low.y - 1, low.z) != Blocks.AIR or low.x == tree.x or low.z == tree.y:
				continue
			var edits := ChunkEdits.new()
			put.call(edits, low + DOWN, Blocks.LANTERN)
			# Sur une pente, elle peut toucher le sol : elle y est alors posée.
			var on_ground := shape.column(low.x, low.z).x == low.y - 1
			t.check(Felling.read(shape, edits, tree).carries != on_ground, "une lanterne pendue sous une feuille le retient, posée au sol non (%s)" % (low - foot))
			hung[on_ground] = hung.get(on_ground, 0) + 1
			take(shape, edits, [low])
			t.check(not Felling.read(shape, edits, tree).carries, "la feuille prise, elle ne tient plus à lui")
		# Un plancher à côté d'une feuille, puis sur un mur qui monte du sol.
		for side: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
			var at := Vector3i(tree.x + side.x, tree.w - 1, tree.y + side.y)
			var ground := shape.column(at.x, at.z).x
			var beside := Vector3i(at.x - signi(side.x), at.y, at.z - signi(side.y))
			if ground >= at.y - 1 or shape.block_at(beside.x, beside.y, beside.z) != Blocks.LEAVES:
				continue
			var edits := ChunkEdits.new()
			put.call(edits, at, Blocks.PLANKS)
			t.check(Felling.read(shape, edits, tree).carries, "un plancher contre une feuille, rien dessous : retenu (%s)" % (at - foot))
			for y in range(ground, at.y):
				t.check(Felling.read(shape, edits, tree).carries, "il manque encore le bas ou le milieu du mur (%d)" % (y - ground))
				put.call(edits, Vector3i(at.x, y, at.z), Blocks.CUT_STONE if y % 2 else Blocks.PLANKS)
			t.check(not Felling.read(shape, edits, tree).carries, "un mur debout jusqu'au sol ne le retient pas")
			take(shape, edits, [Vector3i(at.x, ground, at.z)])
			t.check(Felling.read(shape, edits, tree).carries, "son pied retiré : il ne tient plus qu'à l'arbre")
			put.call(edits, Vector3i(at.x, ground, at.z), Blocks.WATER)
			t.check(Felling.read(shape, edits, tree).carries, "de l'eau dessous : pareil")
			put.call(edits, Vector3i(at.x, ground, at.z), 40000)
			t.check(not Felling.read(shape, edits, tree).carries, "un bloc que ce jeu ne connaît pas porte comme un autre")
			walls += 1
			# Une échelle : contre le tronc, du pied à la couronne ou suspendue.
			var step := foot + Vector3i(signi(side.x), 0, signi(side.y))
			for up in range(1, tree.w - tree.z - WS.TREE_CROWN_DROP):
				edits = ChunkEdits.new()
				for y in range(0 if up % 2 else up, up + 1):
					put.call(edits, step + UP * y, Blocks.PLANKS)
				t.check(Felling.read(shape, edits, tree).carries, "contre son tronc au-dessus du pied : retenu (%d)" % up)
	t.check(walls > 0 and hung.size() == 2, "des murs, des lanternes pendues et posées (%d, %s)" % [walls, hung])
	# Ce sur quoi l'on descend.
	var spawn := Vector3i(shape.find_spawn_point().floor())
	var top := Vector3i(spawn.x, shape.column(spawn.x, spawn.z).x - 1, spawn.z)
	var edits := ChunkEdits.new()
	for p: Vector3i in [top, top + UP]:
		put.call(edits, p, Blocks.PLANKS)
		t.check(not Felling._hangs(shape, edits, p), "le sol remplacé, et ce qu'on bâtit dessus, tiennent")
	var tree := trees(shape)[0]
	t.check(Felling._hangs(shape, ChunkEdits.new(), log_at(tree, tree.w - tree.z) + UP), "sur une feuille d'un arbre : il ne tient qu'à elle")


## Une maison à côté de l'arbre, vers `side` : un mur du sol au toit, à quatre blocs du tronc,
## et un toit (à la hauteur `y`) qui va de `reach` blocs du tronc à un bloc derrière ce mur.
## Rend ses blocs, le mur d'abord, depuis son pied ; rien si le sol monte jusqu'à ce toit.
static func house(shape: WorldShape, tree: Vector4i, side: Vector2i, y: int, reach: int) -> Array[Vector3i]:
	var wall := Vector2i(tree.x, tree.y) + side * 4
	var roof: Array[Vector3i] = []
	for d in range(reach, 6):
		var c := Vector2i(tree.x, tree.y) + side * d
		for near: Vector2i in [c, c + side, c - side, c + Vector2i(side.y, side.x), c - Vector2i(side.y, side.x)]:
			if shape.column(near.x, near.y).x >= y:
				return []
		roof.append(Vector3i(c.x, y, c.y))
	var out: Array[Vector3i] = []
	for at in range(shape.column(wall.x, wall.y).x, y):
		out.append(Vector3i(wall.x, at, wall.y))
	return out + roof


## Ce que le toit d'une maison fait à l'arbre d'à côté : rien, tant qu'elle tient sans lui.
func _test_roof() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var built := func(blocks: Array[Vector3i]) -> ChunkEdits:
		var edits := ChunkEdits.new()
		for p in blocks:
			edits.set_block(p, Blocks.PLANKS, shape.block_at(p.x, p.y, p.z))
		return edits
	var seen := {}
	for tree in trees(shape, 9, 3):
		var foot := log_at(tree, 0)
		for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var out := Vector3i(side.x, 0, side.y)
			for reach: int in [3, 2, 1]: # contre une feuille, dans la couronne, contre le tronc
				for y in range(tree.w - WS.TREE_CROWN_DROP - 1, tree.w + 2):
					var blocks := house(shape, tree, side, y, reach)
					if blocks.is_empty():
						continue
					var name := "à %d du tronc, %d du pied (%s)" % [reach, y - tree.z, foot]
					var trunk := reach == 1 and y < tree.w
					var alone := built.call([foot + out * reach + UP * (y - tree.z)] as Array[Vector3i]) as ChunkEdits
					var touches := Felling.read(shape, alone, tree).carries
					var edits := built.call(blocks) as ChunkEdits
					var f := Felling.read(shape, edits, tree)
					t.check(f.carries == trunk, "%s : une maison debout %s" % [name, "tient au tronc" if trunk else "ne retient pas l'arbre"])
					if trunk or not touches:
						continue
					seen[reach] = seen.get(reach, 0) + 1
					var hit := f.strike(foot, 5)
					t.check(hit["next"] == Felling.Next.FALL and not blocks.any(func(p: Vector3i) -> bool: return p in hit["leaves"]) and hit["leaves"] == f.leaves, "%s : il tombe, sans un bloc de la maison" % name)
					# Le mur coupé en deux, au pied ou en haut : ce toit-là ne tient plus que par l'arbre.
					var wall := blocks.filter(func(p: Vector3i) -> bool: return p.y < y)
					for p: Vector3i in [wall[0], wall[-1]]:
						edits.set_block(p, Blocks.AIR, shape.block_at(p.x, p.y, p.z))
						var held := SIDE_WAYS.any(func(d: Vector3i) -> bool: # une pente touche le reste du mur
							return wall.any(func(w: Vector3i) -> bool: return w.y > p.y and shape.column(w.x + d.x, w.z + d.z).x > w.y))
						t.check(held or Felling.read(shape, edits, tree).carries, "%s : le mur coupé, il le retient" % name)
						edits.set_block(p, Blocks.PLANKS, shape.block_at(p.x, p.y, p.z))
					# Un second mur, plus loin, suffit.
					var far := blocks[-1]
					edits.set_block(wall[0], Blocks.AIR, shape.block_at(wall[0].x, wall[0].y, wall[0].z))
					for at in range(shape.column(far.x, far.z).x, y):
						edits.set_block(Vector3i(far.x, at, far.z), Blocks.CUT_STONE, shape.block_at(far.x, at, far.z))
					t.check(not Felling.read(shape, edits, tree).carries, "%s : l'autre mur le porte" % name)
			# Posé sur sa cime : c'est l'arbre qui le porte, même avec un escalier à côté.
			var top := house(shape, tree, side, tree.w + 1, 0)
			if not top.is_empty():
				t.check(Felling.read(shape, built.call(top), tree).carries, "sur sa cime : retenu (%s)" % foot)
				seen["cime"] = true
	t.check(seen.get(3, 0) > 20 and seen.get(2, 0) > 20 and seen.get(1, 0) > 0 and seen.has("cime"), "assez de maisons essayées (%s)" % seen)
	_check_far(shape)


const SIDE_WAYS: Array[Vector3i] = [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]

## Jusqu'où l'on suit ce qui est bâti, et ce que cela coûte.
func _check_far(shape: WorldShape) -> void:
	var tree := trees(shape)[0]
	var at := Vector3i(tree.x + 3, tree.w + 20, tree.y) # en plein ciel : rien d'autre n'y touche
	var edits := ChunkEdits.new()
	for i in WS.FELL_HOLD_MOST - 2:
		var p := at + Vector3i(i % 16, 0, i / 16)
		edits.set_block(p, Blocks.PLANKS, Blocks.AIR)
	var from := Time.get_ticks_usec()
	t.check(Felling._hangs(shape, edits, at), "un grand plancher en l'air ne tient à rien")
	var ms := (Time.get_ticks_usec() - from) / 1000.0
	print("  le plus long à suivre : %.1f ms" % ms)
	t.check(ms < 20.0, "cela reste court (%.1f ms)" % ms)
	for i in 3:
		edits.set_block(at + UP * (i + 1), Blocks.PLANKS, Blocks.AIR)
	t.check(not Felling._hangs(shape, edits, at), "plus grand encore : ce n'est plus à une feuille que cela pend")
	# Un trou n'est pas du sol : ce qui est au-dessus ne tient à rien.
	var spot := Vector3i(tree.x + 3, shape.column(tree.x + 3, tree.y).x, tree.y)
	edits = ChunkEdits.new()
	for d: Vector3i in [Vector3i.ZERO, DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		for up in 4: # ce qui monte à côté aussi, sur une pente
			var p := spot + d + UP * up
			if p.y < shape.column(p.x, p.z).x:
				edits.set_block(p, Blocks.AIR, shape.block_at(p.x, p.y, p.z))
	edits.set_block(spot, Blocks.PLANKS, Blocks.AIR)
	t.check(Felling._hangs(shape, edits, spot), "le sol creusé dessous : il ne tient plus")
	# Ce qui pend, vu une première fois, n'est jamais pris pour quelque chose qui tient.
	var held := {}
	t.check(Felling._hangs(shape, edits, spot, held) and held.is_empty() and Felling._hangs(shape, edits, spot, held), "demandé deux fois : la même réponse")


func _test_way() -> void:
	var tree := trees(WorldShape.new(t.TEST_SEED))[0]
	var foot := Vector3(tree.x + 0.5, tree.z, tree.y + 0.5)
	var free := func(_p: Vector2) -> bool: return false
	for i in 24:
		var from := foot + Vector3(cos(i * TAU / 24.0), 0.0, sin(i * TAU / 24.0)) * 3.0
		var w := Felling.way(tree, from, free, free)
		var dir := Vector2.from_angle(TAU * w / Felling.WAYS)
		t.check(w >= 0 and dir.dot(Vector2(from.x - foot.x, from.z - foot.z).normalized()) < -0.97, "à l'opposé de qui frappe")
	# Une maison droit derrière : à côté d'elle, jamais dessus, jamais vers le joueur.
	var from := foot + Vector3(-3, 0, 0)
	var house := func(p: Vector2) -> bool: return Rect2(foot.x + 2.0, foot.z - 2.5, 6.0, 5.0).has_point(p)
	var w := Felling.way(tree, from, house, free)
	t.check(w > 0 and w <= Felling.WAYS / 4 or w >= Felling.WAYS * 3 / 4, "une maison derrière : de côté (%d)" % w)
	var all := func(_p: Vector2) -> bool: return true
	t.check(Felling.way(tree, from, all, free) == -1 and Felling.way(tree, from, all, all) == -1, "nulle part : sur place")
	# Un arbre droit derrière : évité, sauf quand il n'y a que là.
	t.check(Felling.way(tree, from, free, house) == w, "un arbre droit derrière : de côté aussi")
	t.check(Felling.way(tree, from, free, all) == 0, "des arbres partout : au plus près de l'opposé")
	var round_house := func(p: Vector2) -> bool: return not house.call(p) and p.distance_to(Vector2(foot.x, foot.z)) > 2.0 and p.x < foot.x + 1.9
	t.check(Felling.way(tree, from, round_house, house) in [0, 1, Felling.WAYS - 1], "bâti de chaque côté : sur l'arbre voisin, pas sur les maisons")


func _test_others() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var edits := ChunkEdits.new()
	var pair: Array[Vector4i] = []
	for a in trees(shape, 40, 40):
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var b := WorldFeatures.tree_cell(shape, WorldFeatures.cell_of(a.x, WS.TREE_CELL) + d.x, WorldFeatures.cell_of(a.y, WS.TREE_CELL) + d.y)
			if pair.is_empty() and b.w != 0 and absi(b.z - a.z) <= 1:
				pair = [a, b]
	t.check(pair.size() == 2, "deux arbres voisins")
	if pair.size() < 2:
		return
	var a := pair[0]
	var b := pair[1]
	var others := Felling.others(shape, edits, a)
	var on := func(who: Vector4i, dx: float, dz: float) -> bool: return others.call(Vector2(who.x + 0.5 + dx, who.y + 0.5 + dz))
	t.check(on.call(b, 0, 0) and on.call(b, 2, 1) and not on.call(b, 2, 2), "sa couronne compte, pas ses coins")
	t.check(not on.call(a, 0, 0) and not on.call(a, 1, 1), "l'arbre qui tombe n'est pas son propre voisin")
	var free := func(_p: Vector2) -> bool: return false
	var from := Vector3(2.0 * a.x - b.x + 0.5, a.z, 2.0 * a.y - b.y + 0.5) # de l'autre côté
	var straight := Felling.way(a, from, free, free)
	t.check(Felling.way(a, from, free, others) != straight, "il se détourne du voisin")
	var stub := Felling.read(shape, edits, b)
	take(shape, edits, stub.cells().filter(func(p: Vector3i) -> bool: return p != log_at(b, 0)))
	t.check(not Felling.is_up(edits, b) and not Felling.others(shape, edits, a).call(Vector2(b.x + 0.5, b.y + 0.5)), "le voisin abattu, sa souche ne gêne plus")




func _test_side() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree := trees(shape)[0]
	var foot := Vector3(tree.x + 0.5, tree.z, tree.y + 0.5)
	var free := func(_p: Vector2) -> bool: return false
	for i in Felling.WAYS:
		var from := foot + Vector3(cos(i * TAU / Felling.WAYS), 0.7, sin(i * TAU / Felling.WAYS)) * 2.5
		t.check(Felling.side(tree, from) == i and Felling.way(tree, from, free, free) == posmod(i + Felling.WAYS / 2, Felling.WAYS),
			"du côté de qui frappe, et il tombe à l'opposé (%d)" % i)
	# Pour qui n'a rien vu : un côté par case, le même à chaque fois, et pas toujours le même.
	var seen := {}
	for i in 200:
		var other := Vector4i(i * 7 - 700, 60, i * 13, 65)
		var own := Felling.own_side(other)
		t.check(own >= 0 and own < Felling.WAYS and own == Felling.own_side(other), "un côté possible, toujours le même")
		seen[own] = true
	t.check(seen.size() == Felling.WAYS, "tous les côtés servent (%d)" % seen.size())
	t.check(Felling.leaves_given(0) == 0 and Felling.leaves_given(1) == 1 and Felling.leaves_given(WS.FELL_LEAVES_PER * 2 - 1) == 1
		and Felling.leaves_given(WS.FELL_LEAVES_PER * 2) == 2, "un Feuillage pour %d feuilles, au moins un, aucun sans feuille" % WS.FELL_LEAVES_PER)
	for some in trees(shape):
		var n := Felling.read(shape, ChunkEdits.new(), some).leaves.size()
		t.check(Felling.leaves_given(n) == 4, "un arbre entier en rend quatre (%d pour %d feuilles)" % [Felling.leaves_given(n), n])


func _test_network() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	for tree in trees(shape):
		var edits := ChunkEdits.new()
		var f := Felling.read(shape, edits, tree)
		take(shape, edits, [log_at(tree, tree.w - tree.z - 1), f.leaves[2], f.leaves[17]])
		f = Felling.read(shape, edits, tree)
		var sent := f.to_network(7, 3)
		var got := Felling.from_network(shape, bytes_to_var(var_to_bytes(sent)))
		t.check(got.tree == f.tree and got.logs == f.logs and got.leaves == f.leaves and got.gone == f.gone, "le même arbre à l'arrivée")
		t.check(var_to_bytes(sent).size() <= 80, "un petit message (%d octets)" % var_to_bytes(sent).size())
	t.check(Felling.from_network(shape, [0, 0, 0, 1, 1, 1]) == null or WorldFeatures.tree_cell(shape, 0, 0).w != 0, "une cellule sans arbre : rien")


func _test_server() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	var log: Object = t._give_stub_game(server)
	var world := server.world
	var tom := ServerPlayer.new(5, "Tom", "")
	var lea := ServerPlayer.new(6, "Léa", "")
	for p: ServerPlayer in [tom, lea]:
		p.arrived = true
		server.players[p.peer_id] = p
	var tree: Vector4i = t._find_free_tree(server, tom, WS.TREE_TRUNK_MAX)
	t.check(tree.w > 0, "un arbre libre")
	var n := tree.w - tree.z
	var foot := log_at(tree, 0)
	t.check(server.grove_keeper != null and server.grove_keeper.server == server and server.grove_keeper.get_parent() == server, "ce que le serveur retient des arbres est en place")
	var fell := []
	server.tree_fell.connect(func(f: Felling, way: int) -> void: fell.append([f, way]))
	tom.position = Vector3(foot) + Vector3(2.5, 0.0, 0.5)
	lea.position = Vector3(foot) + Vector3(0.5, 0.0, 2.5)
	# Chacun son tour, au même endroit.
	for k in n - 1:
		var refusal := server.handle_break([5, 6][k % 2], foot + UP)
		t.check(refusal == "", "coup %d (%s)" % [k + 1, refusal])
		t.check((world.get_block(foot + UP) == Blocks.LOG) == (k < n - 2), "le tronc tient à hauteur d'homme jusqu'au dernier coup")
	t.check(fell.size() == 1 and fell[0][1] >= 0 and tom.inventory.get_count(Blocks.LOG) + lea.inventory.get_count(Blocks.LOG) == n - 1, "un rondin par coup, une seule chute")
	var rendered := Felling.leaves_given((fell[0][0] as Felling).leaves.size())
	t.check(rendered > 0 and [tom, lea].map(func(p: ServerPlayer) -> int: return p.inventory.get_count(Blocks.LEAVES)) in [[rendered, 0], [0, rendered]], "le feuillage à qui l'a fait tomber")
	var dir := Vector2.from_angle(TAU * int(fell[0][1]) / Felling.WAYS)
	for p: ServerPlayer in [tom, lea]:
		t.check(dir.dot(Vector2(p.position.x - foot.x - 0.5, p.position.z - foot.z - 0.5).normalized()) < 0.5, "ni sur l'un, ni sur l'autre")
	var left := 0
	for p in ForetView.blocs_de(world.shape, tree):
		left += int(world.get_block(p) != Blocks.AIR)
	t.check(left == 1 and world.get_block(foot) == Blocks.LOG, "rien ne reste en l'air : la souche, seule (%d)" % left)
	t.check(server.handle_break(5, foot) == "" and world.get_block(foot) == Blocks.AIR, "et la souche se prend")
	t.check(not log.take().is_empty(), "les joueurs sont prévenus")
	t._drop_stub_game(server)
	server.players.clear()
	t._stop_server_only()
	t._cleanup_test_world()


## Un serveur d'essai et `n` joueurs entrés (5, 6, 7…) autour d'un arbre libre du plus haut
## tronc : [serveur, arbre, joueurs].
func _open(n := 1) -> Array:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	_log = t._give_stub_game(server)
	var folk: Array[ServerPlayer] = []
	for i in n:
		var p := ServerPlayer.new(5 + i, ["Tom", "Léa", "Max"][i], "")
		p.arrived = true
		server.players[p.peer_id] = p
		folk.append(p)
	var tree: Vector4i = t._find_free_tree(server, folk[0], WS.TREE_TRUNK_MAX)
	for i in n:
		_stand(folk[i], tree, i * TAU / 8.0)
	return [server, tree, folk]


## `p` se tient à deux blocs et demi du tronc, du côté `angle`.
func _stand(p: ServerPlayer, tree: Vector4i, angle := 0.0) -> void:
	p.position = Vector3(tree.x + 0.5, tree.z, tree.y + 0.5) + Vector3(cos(angle), 0.0, sin(angle)) * 2.5


func _close(server: GameServer) -> void:
	if server.game != null:
		t._drop_stub_game(server)
	server.players.clear()
	server.vehicles.rafts.clear()
	t._stop_server_only()


## Remet l'arbre comme la seed l'a fait.
func _regrow(server: GameServer, tree: Vector4i) -> void:
	for p in ForetView.blocs_de(server.world.shape, tree):
		server.world.apply_block_change(p, server.world.shape.block_at(p.x, p.y, p.z))


## Où il tombe quand `p` l'abat à la hache : le sens du dernier receive_tree_fell.
func _way_felled(server: GameServer, tree: Vector4i, p: ServerPlayer) -> int:
	_regrow(server, tree)
	if p.inventory.get_item("waystone:axe") == 0:
		p.inventory.add_item("waystone:axe")
	_log.take()
	t.check(server.handle_break(p.peer_id, log_at(tree, 1)) == "", "un coup de hache")
	var fell: Array = t.RpcLog.of(_log.take(), "receive_tree_fell")
	return fell[0][1][2] if not fell.is_empty() else -2


func _test_server_hanging() -> void:
	var all := _open()
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var world := server.world
	var n := tree.w - tree.z
	var low := Vector3i(tree.x + 2, tree.w - WS.TREE_CROWN_DROP, tree.y)
	tom.inventory.add(Blocks.LANTERN, 1)
	tom.position = Vector3(low) + Vector3(1.5, 0.0, 1.5) - Vector3(0, low.y - tree.z, 0)
	t.check(world.get_block(low) == Blocks.LEAVES and server.handle_place(5, low + DOWN, Blocks.LANTERN) == "", "une lanterne pendue à la couronne")
	_stand(tom, tree)
	_log.take()
	for k in n - 1:
		if k == 1: # à la hache aussi : d'un coup, la couronne resterait en l'air sans qu'on l'ait vu venir
			tom.inventory.add_item("waystone:axe")
		t.check(server.handle_break(5, log_at(tree, k + 1)) == "" and world.get_block(log_at(tree, k + 1)) == Blocks.AIR and Felling.read(world.shape, world.edits, tree).log_count() == n - 1 - k,
			"il se taille bloc par bloc : celui que l'on vise, et lui seul")
	var f := Felling.read(world.shape, world.edits, tree)
	t.check(f.gone.is_empty() and world.get_block(low + DOWN) == Blocks.LANTERN and tom.inventory.get_count(Blocks.LEAVES) == 0, "la lanterne n'est jamais restée en l'air : ses feuilles sont là")
	var sent: Array = _log.take()
	t.check(t.RpcLog.of(sent, "receive_tree_fell").is_empty() and t.RpcLog.of(sent, "receive_tree_struck").is_empty(), "ni encoche, ni chute")
	server._set_block(low + DOWN, Blocks.AIR)
	t.check(server.handle_break(5, log_at(tree, 0)) == "" and Felling.read(world.shape, world.edits, tree).leaves.is_empty(), "décrochée : la couronne part au coup suivant")
	_close(server)
	t._cleanup_test_world()


## Une maison dont le toit entre dans la couronne : la hache abat l'arbre, pas un bloc de la
## maison ne bouge, et il ne tombe pas de son côté.
func _test_server_house() -> void:
	var all := _open(2)
	var server: GameServer = all[0]
	var tom: ServerPlayer = all[2][0]
	var world := server.world
	var ways: Array[int] = []
	server.tree_fell.connect(func(_f: Felling, way: int) -> void: ways.append(way))
	var done := 0
	for tree in trees(world.shape, 60, 60):
		if done == 3 or server._keeps_tree(tom, Felling.read(world.shape, world.edits, tree)):
			continue
		var side := Vector2i(1, 0)
		var blocks := house(world.shape, tree, side, tree.w - 1, 2)
		if blocks.is_empty() or Felling.read(world.shape, world.edits, tree).carries:
			continue
		for p in blocks:
			server._set_block(p, Blocks.PLANKS)
		_stand(tom, tree)
		tom.position = Vector3(tree.x + 0.5, tom.position.y, tree.y + 0.5) - Vector3(2.0, 0.0, 0.0) # la maison est droit derrière
		tom.inventory.add_item("waystone:axe")
		ways.clear()
		t.check(server.handle_break(5, log_at(tree, 1)) == "", "un coup de hache")
		t.check(ways.size() == 1 and Felling.read(world.shape, world.edits, tree).leaves.is_empty() and world.get_block(log_at(tree, 0)) == Blocks.LOG, "il tombe, la souche reste")
		t.check(blocks.all(func(p: Vector3i) -> bool: return world.get_block(p) == Blocks.PLANKS), "la maison est entière")
		t.check(ways.all(func(way: int) -> bool: return way == -1 or Vector2.from_angle(TAU * way / Felling.WAYS).dot(Vector2(side)) < 0.8), "pas sur la maison (%s)" % [ways])
		done += 1
	t.check(done == 3, "trois maisons (%d)" % done)
	_close(server)
	t._cleanup_test_world()


func _test_leaf_loop() -> void:
	var all := _open()
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var bag := tom.inventory
	var world := server.world
	var foot := log_at(tree, 0)
	for k in tree.w - tree.z - 1:
		server.handle_break(5, foot + UP)
	t.check(bag.get_count(Blocks.LEAVES) == 4, "un arbre entier : quatre Feuillages (%d)" % bag.get_count(Blocks.LEAVES))
	# Une feuille remise là où la nature l'avait mise, contre un appui, puis un coup sur la souche.
	var near := foot
	for p in ForetView.blocs_de(world.shape, tree):
		if world.shape.block_at(p.x, p.y, p.z) == Blocks.LEAVES and (near == foot or Vector3(p).distance_to(foot) < Vector3(near).distance_to(foot)):
			near = p
	server._set_block(near + UP, Blocks.PLANKS)
	var had := [bag.get_count(Blocks.LEAVES), bag.get_count(Blocks.LOG)]
	for turn in 10:
		t.check(server.handle_place(5, near, Blocks.LEAVES) == "" and world.edits.get_raw_block(near) < 0, "la feuille reposée")
		server._set_block(near + UP, Blocks.AIR)
		t.check(server.handle_break(5, foot) == "" and world.get_block(near) == Blocks.AIR, "un coup sur la souche : tout vient")
		server._set_block(near + UP, Blocks.PLANKS)
		t.check(server.handle_place(5, foot, Blocks.LOG) == "", "la souche reposée")
		t.check([bag.get_count(Blocks.LEAVES), bag.get_count(Blocks.LOG)] == had, "tour %d : ni Feuillage ni rondin de plus (%s)" % [turn + 1, [bag.get_count(Blocks.LEAVES), bag.get_count(Blocks.LOG)]])
	# Plusieurs feuilles remises autour d'elle, puis l'une d'elles frappée : tout vient, sans gain.
	bag.add(Blocks.LEAVES, 20)
	var around: Array = ForetView.blocs_de(world.shape, tree).filter(func(p: Vector3i) -> bool:
		return p != near and world.shape.block_at(p.x, p.y, p.z) == Blocks.LEAVES)
	for many: int in [1, 2, 5]:
		had = [bag.get_count(Blocks.LEAVES), bag.get_count(Blocks.LOG)]
		server.handle_place(5, near, Blocks.LEAVES)
		var put := [near]
		for p: Vector3i in around + around:
			if put.size() <= many and not put.has(p) and server.handle_place(5, p, Blocks.LEAVES) == "":
				put.append(p)
		server._set_block(near + UP, Blocks.AIR)
		t.check(put.size() == many + 1 and server.handle_break(5, near) == "" and put.all(func(p: Vector3i) -> bool: return world.get_block(p) == Blocks.AIR), "%d feuilles remises, un coup sur l'une : toutes s'en vont" % put.size())
		t.check(bag.get_count(Blocks.LEAVES) <= had[0] and bag.get_count(Blocks.LOG) == had[1], "et rien n'est gagné (%d de moins)" % (had[0] - bag.get_count(Blocks.LEAVES)))
		server._set_block(near + UP, Blocks.PLANKS)
	_close(server)
	t._cleanup_test_world()


func _test_messages() -> void:
	var all := _open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var cell := [WorldFeatures.cell_of(tree.x, WS.TREE_CELL), WorldFeatures.cell_of(tree.y, WS.TREE_CELL)]
	var n := tree.w - tree.z
	var foot := log_at(tree, 0)
	var side := Felling.side(tree, tom.position)
	var last := []
	for k in n - 1:
		_stand(tom, tree, k * 0.9) # il tourne autour : l'encoche ne le suit pas
		_log.take()
		t.check(server.handle_break(5, foot + UP) == "", "coup %d" % (k + 1))
		last = _log.take()
		# À chacun de ceux qui sont entrés, et à personne d'autre (0 : toutes les connexions).
		t.check(t.RpcLog.of(last, "receive_tree_struck") == [[5, cell + [side, 5]], [6, cell + [side, 5]]], "coup %d : la case, le côté du premier coup, qui frappe" % (k + 1))
		for peer: int in [5, 6]:
			var got: Array = last.filter(func(c: Dictionary) -> bool: return c["peer"] == peer).map(func(c: Dictionary) -> String: return c["method"])
			t.check(got[0] == "receive_tree_struck" and got[1] == "receive_block_change" and got.count("receive_block_change") == 1, "le coup d'abord, son bloc ensuite (%s)" % [got])
	t.check(last.all(func(c: Dictionary) -> bool: return c["peer"] in [5, 6]), "une connexion qui charge encore son monde ne reçoit rien")
	var fell: Array = t.RpcLog.of(last, "receive_tree_fell")
	t.check(fell.size() == 2 and fell[0][0] == 5 and fell[1][0] == 6 and fell[0][1] == fell[1][1] and fell[0][1].slice(0, 2) == cell and fell[0][1][3] == 5, "la chute, à chacun aussi")
	var mine: Array = last.filter(func(c: Dictionary) -> bool: return c["peer"] == 5).map(func(c: Dictionary) -> String: return c["method"])
	t.check(mine.find("receive_tree_fell") > mine.rfind("receive_block_change") and mine.find("receive_inventory") > mine.find("receive_tree_fell"), "les blocs, la chute, puis le sac (%s)" % [mine])
	t.check(server.grove_keeper._sides.is_empty(), "tombé : le côté s'oublie")
	# De nouveau entier : c'est le nouveau premier coup qui fixe le côté.
	_regrow(server, tree)
	_stand(tom, tree, PI)
	server.handle_break(5, foot + UP)
	t.check(t.RpcLog.of(_log.take(), "receive_tree_struck")[-1][1][2] == Felling.side(tree, tom.position) and Felling.side(tree, tom.position) != side, "un arbre de nouveau entier : un nouveau premier coup")
	# Monde rouvert : personne ne sait plus d'où l'on a frappé, tous voient le côté de sa case.
	_close(server)
	server = t._start_server_only()
	_log = t._give_stub_game(server)
	server.players[5] = tom
	_stand(tom, tree, 1.0)
	for k in 2:
		server.handle_break(5, foot + UP)
		t.check(t.RpcLog.of(_log.take(), "receive_tree_struck") == [[5, cell + [Felling.own_side(tree), 5]]], "monde rouvert : l'encoche ne saute pas à un autre endroit")
	_close(server)
	t._cleanup_test_world()


func _test_same_frame() -> void:
	var all := _open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var lea: ServerPlayer = all[2][1]
	var world := server.world
	var n := tree.w - tree.z
	var foot := log_at(tree, 0)
	var now := [10000]
	server.grove_keeper.clock = func() -> int: return now[0]
	t.set_multiplayer(_log, server.get_path())
	var strike := func(p: ServerPlayer, pos: Vector3i) -> void:
		_log.sender = p.peer_id
		server.request_break(pos, p.position)
	# Tous leurs coups arrivent dans la même image, sur le même bloc.
	for k in n - 1:
		strike.call(tom if k % 2 else lea, foot)
	var sent: Array = _log.take()
	t.check(t.RpcLog.of(sent, "receive_tree_fell").size() == 2 and t.RpcLog.of(sent, "receive_tree_struck").size() == 2 * (n - 1), "à deux dans la même image : une seule chute, dite à chacun")
	t.check(tom.inventory.get_count(Blocks.LOG) + lea.inventory.get_count(Blocks.LOG) == n - 1 and tom.inventory.get_count(Blocks.LEAVES) + lea.inventory.get_count(Blocks.LEAVES) == 4, "un rondin par coup, le feuillage une seule fois")
	# Le coup de trop, parti avant que son écran ne montre la chute.
	for p: ServerPlayer in [tom, lea]:
		strike.call(p, foot)
		strike.call(p, foot + UP)
	sent = _log.take()
	t.check(world.get_block(foot) == Blocks.LOG and server.grove_keeper.to_save().size() == 1, "un coup en retard n'emporte pas la souche")
	t.check(t.RpcLog.of(sent, "receive_block_change") == [[5, foot, Blocks.LOG], [5, foot + UP, Blocks.AIR], [6, foot, Blocks.LOG], [6, foot + UP, Blocks.AIR]]
		and t.RpcLog.of(sent, "receive_message").is_empty(), "son écran retrouve la souche, sans un mot")
	now[0] += GroveKeeper.LATE_STRIKE
	strike.call(lea, foot)
	t.check(world.get_block(foot) == Blocks.AIR and server.grove_keeper.to_save().is_empty(), "un instant après, elle se prend, et son jour s'oublie")
	# À la hache, à deux : l'un l'abat, l'autre arrive trop tard.
	_regrow(server, tree)
	for p: ServerPlayer in [tom, lea]:
		p.inventory.add_item("waystone:axe")
	var logs := [tom.inventory.get_count(Blocks.LOG), lea.inventory.get_count(Blocks.LOG)]
	strike.call(tom, foot)
	strike.call(lea, foot)
	t.check([tom.inventory.get_count(Blocks.LOG), lea.inventory.get_count(Blocks.LOG)] == [logs[0] + n - 1, logs[1]] and world.get_block(foot) == Blocks.LOG, "deux haches dans la même image : un seul arbre abattu, sa souche reste")
	_regrow(server, tree)
	strike.call(lea, foot)
	t.check(lea.inventory.get_count(Blocks.LOG) == logs[1] + n - 1, "l'arbre de nouveau debout : le coup suivant compte tout de suite")
	t.set_multiplayer(null, server.get_path())
	_close(server)
	t._cleanup_test_world()


func _test_protected() -> void:
	var all := _open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var lea: ServerPlayer = all[2][1]
	var world := server.world
	var n := tree.w - tree.z
	var foot := log_at(tree, 0)
	# Une seule colonne de feuilles chez Tom : à la main comme à la hache, Léa n'y touche pas.
	var totem := Vector3i(tree.x + 2 + WS.BASE_ZONE_HALF, tree.z, tree.y)
	var base := server.bases.create(tom, totem)
	t.check(base.owner_key == tom.key and server.bases.build_refusal(lea.key, foot) == "" and server.bases.build_refusal(lea.key, foot + Vector3i(2, 0, 0)) != "", "un arbre à cheval sur la base de Tom")
	var keeps := func(f: Felling) -> bool: return server._keeps_tree(lea, f)
	t.check(Felling.guess(world.shape, world.edits, foot, 0, 99, keeps) == {"first": foot, "tree": null, "falls": false}, "Léa le sait gardé : elle ne devine ni entaille, ni un autre bloc que celui qu'elle vise")
	for tool: String in ["à la main", "à la hache"]:
		if tool == "à la hache":
			lea.inventory.add_item("waystone:axe")
		for i in range(n - 1, 0, -1):
			t.check(server.handle_break(6, log_at(tree, i)) == "" and world.get_block(log_at(tree, i)) == Blocks.AIR and Felling.read(world.shape, world.edits, tree).log_count() == i,
				"%s : le tronc est hors de sa base, il se prend bloc par bloc" % tool)
		t.check(server.handle_break(6, foot) == "", "%s, au pied" % tool)
		var f := Felling.read(world.shape, world.edits, tree)
		t.check(f.log_count() == 0 and f.gone.is_empty(), "%s : pas une feuille de moins" % tool)
		var inside := f.leaves.filter(func(p: Vector3i) -> bool: return p.x == tree.x + 2)
		var outside: Vector3i = f.leaves.filter(func(p: Vector3i) -> bool: return p.x == tree.x - 2)[0]
		t.check(server.handle_break(6, outside) == "" and Felling.read(world.shape, world.edits, tree).gone == [outside] and not inside.is_empty(), "une feuille de son côté : elle seule, la couronne ne s'en va pas")
		t.check(server.handle_break(6, inside[0]).begins_with("tu es chez"), "chez lui : refusé")
		_regrow(server, tree)
	_log.take()
	t.check(server.handle_break(5, foot + UP) == "" and t.RpcLog.of(_log.take(), "receive_tree_struck").size() == 2, "Tom, lui, l'entaille")
	_regrow(server, tree)
	t.check(_way_felled(server, tree, tom) >= -1, "et l'abat")
	server.bases.remove(base.id)
	# La zone d'une pierre : un coin de la couronne suffit.
	_regrow(server, tree)
	var stone := Waystones.Stone.new()
	stone.key = "waystone:essai_arbre"
	stone.pos = Vector3i(tree.x + 3, tree.w - 2, tree.y)
	server.waystone_keeper.state.stones[stone.key] = stone
	t.check(server.waystone_keeper.build_refusal(foot) == "" and server.waystone_keeper.build_refusal(Vector3i(tree.x + 2, tree.w - 1, tree.y)) != "", "un arbre au bord de la zone d'une pierre")
	_log.take()
	t.check(server.handle_break(6, foot + UP) == "" and t.RpcLog.of(_log.take(), "receive_tree_fell").is_empty() and Felling.read(world.shape, world.edits, tree).gone.is_empty(), "il ne tombe pas, même à la hache")
	server.waystone_keeper.state.stones.erase(stone.key)
	# Un morceau de monde d'une version plus récente, sous une partie de la couronne ou contre elle.
	for reach: int in [2, 3]:
		var edge := Vector4i.ZERO # un arbre dont seul ce côté-là est dans le chunk d'à côté
		var c := Vector3i.ZERO
		for some in trees(world.shape, 200, 200):
			c = ChunkEdits.chunk_of(Vector3i(some.x + reach, some.w - 1, some.y))
			if c != ChunkEdits.chunk_of(Vector3i(some.x + reach - 1, some.w - 1, some.y)) and not server._keeps_tree(lea, Felling.read(world.shape, world.edits, some)):
				edge = some
				break
		t.check(edge.w != 0, "un arbre au bord d'un chunk")
		world.edits.lock_chunk(c)
		_stand(lea, edge, PI)
		_log.take()
		var refusal := server.handle_break(6, log_at(edge, 1))
		var f := Felling.read(world.shape, world.edits, edge)
		t.check(refusal == "" and f.log_count() < f.logs.size() and f.gone.is_empty() and t.RpcLog.of(_log.take(), "receive_tree_fell").is_empty(),
			"un chunk qu'on ne sait pas lire à %d blocs du tronc : il ne tombe pas (%s)" % [reach, refusal])
		world.edits._locked.erase(c) # (essai seulement : un vrai verrou dure toute la partie)
		t.check(not server._keeps_tree(lea, f), "sans lui, il tomberait")
	_close(server)
	t._cleanup_test_world()


## Elle clique : chez elle, le plus haut rondin s'en va tout de suite (Felling.guess). Si le
## serveur refuse ce coup, ou prend le bloc visé, ce rondin-là doit lui revenir : sinon un
## trou reste dans son tronc, qu'elle seule voit.
func _test_given_back() -> void:
	var all := _open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var lea: ServerPlayer = all[2][1]
	var world := server.world
	var foot := log_at(tree, 0)
	var top := log_at(tree, tree.w - tree.z - 1)
	var told := func() -> Array: # ce que l'on dit à Léa, dans l'ordre
		return t.RpcLog.of(_log.take(), "receive_block_change").filter(func(c: Array) -> bool: return c[0] == 6)
	t.check(Felling.guess(world.shape, world.edits, foot)["first"] == top, "chez elle, c'est le plus haut rondin qui s'en va")
	# Refusé : trop loin.
	lea.position += Vector3(40, 0, 0)
	_log.take()
	t.check(server.handle_break(6, foot) != "", "trop loin : refusé")
	var back: Array = told.call()
	t.check(back.has([6, foot, Blocks.LOG]) and back.has([6, top, Blocks.LOG]), "et les deux lui reviennent (%s)" % [back])
	# Pris bloc par bloc : la couronne touche la base de Tom, et son jeu ne le savait pas encore.
	_stand(lea, tree, PI)
	server.bases.create(tom, Vector3i(tree.x + 2 + WS.BASE_ZONE_HALF, tree.z, tree.y))
	_log.take()
	t.check(server.handle_break(6, foot) == "" and world.get_block(foot) == Blocks.AIR and world.get_block(top) == Blocks.LOG, "gardé : le bloc visé, lui seul")
	back = told.call()
	t.check(back.has([6, foot, Blocks.AIR]) and back.has([6, top, Blocks.LOG]), "et le rondin qu'elle avait ôté lui revient (%s)" % [back])
	_close(server)
	t._cleanup_test_world()


func _test_full_bag() -> void:
	var all := _open()
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var bag := tom.inventory
	var n := tree.w - tree.z
	var foot := log_at(tree, 0)
	bag.add_item("waystone:axe")
	bag.add(Blocks.LOG, WS.STACK_MAX - 2)
	t.check(server.handle_break(5, foot + UP) == "" and bag.get_count(Blocks.LOG) == WS.STACK_MAX, "la hache prend ce qui rentre")
	var f := Felling.read(server.world.shape, server.world.edits, tree)
	t.check(f.stands() and f.log_count() == n - 2 and f.gone.is_empty() and t.RpcLog.of(_log.take(), "receive_tree_fell").is_empty(), "et l'arbre reste debout, entaillé")
	t.check(server.handle_break(5, foot + UP) == "inventaire plein" and Felling.read(server.world.shape, server.world.edits, tree).log_count() == n - 2, "plein : rien ne bouge")
	bag.remove(Blocks.LOG, 1)
	t.check(server.handle_break(5, foot + UP) == "" and Felling.read(server.world.shape, server.world.edits, tree).log_count() == n - 3, "une place : un rondin")
	bag.remove(Blocks.LOG, 200)
	bag.add(Blocks.LEAVES, WS.STACK_MAX - 1)
	t.check(server.handle_break(5, foot + UP) == "" and bag.get_count(Blocks.LEAVES) == WS.STACK_MAX and Felling.read(server.world.shape, server.world.edits, tree).leaves.is_empty(), "du feuillage plein le sac : il tombe quand même, le reste s'envole")
	_close(server)
	t._cleanup_test_world()


func _test_corridor() -> void:
	var all := _open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var lea: ServerPlayer = all[2][1]
	lea.position = server.spawn_point + Vector3(300, 0, 300)
	var foot := Vector3(tree.x + 0.5, tree.z, tree.y + 0.5)
	# Les arbres voisins ne comptent pas ici : on regarde de quel côté il va quand la place change.
	var first := _way_felled(server, tree, tom)
	t.check(first >= 0, "il tombe quelque part (%d)" % first)
	var ahead := foot + Vector3(cos(TAU * first / Felling.WAYS), 0.0, sin(TAU * first / Felling.WAYS)) * 6.0
	# Un radeau, tout au bout.
	var raft := VehicleManager.RaftData.new()
	raft.id = 1
	raft.owner_key = lea.key
	raft.position = Vector3(ahead.x, Raft.float_height(), ahead.z)
	server.vehicles.rafts[1] = raft
	var hit := func(w: int, at: Vector3, clear: float) -> bool: # le couloir `w` passe-t-il à `clear` blocs de `at` ?
		var d := Vector2.from_angle(TAU * w / Felling.WAYS)
		var v := Vector2(at.x - foot.x, at.z - foot.z)
		return v.dot(d) > 0.0 and absf(v.cross(d)) < 2.0 + clear
	var way := _way_felled(server, tree, tom)
	t.check(way == -1 or not hit.call(way, raft.position, 1.0), "pas sur un radeau (%d, puis %d)" % [first, way])
	server.vehicles.rafts.clear()
	t.check(_way_felled(server, tree, tom) == first, "le radeau parti : comme avant")
	# Une bête, quelqu'un.
	var beast := AnimalKeeper.Beast.new()
	beast.pos = ahead
	beast.column = Vector2i(floori(ahead.x), floori(ahead.z))
	server.animal_keeper._enter_grid(beast)
	way = _way_felled(server, tree, tom)
	t.check(way == -1 or way != first and not hit.call(way, ahead, 1.0), "ni sur une bête (%d)" % way)
	server.animal_keeper._leave_grid(beast)
	lea.position = ahead
	way = _way_felled(server, tree, tom)
	t.check(way == -1 or way != first and not hit.call(way, ahead, 1.0), "ni sur quelqu'un (%d)" % way)
	lea.position.y += 12.0
	t.check(_way_felled(server, tree, tom) == first, "sauf s'il est loin au-dessus ou au-dessous")
	# Une maison, de quoi qu'elle soit faite ; la même pierre remise dans le sol n'arrête rien.
	lea.position = server.spawn_point + Vector3(300, 0, 300)
	var world := server.world
	var near := foot + Vector3(cos(TAU * first / Felling.WAYS), 0.0, sin(TAU * first / Felling.WAYS)) * 4.5
	for id: int in [Blocks.PLANKS, Blocks.CUT_STONE, Blocks.STONE, Blocks.DIRT, Blocks.SAND]:
		for up: int in [0, -1]: # posée sur le sol, ou dedans
			var put := {}
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var c := Vector2i(floori(near.x) + dx, floori(near.z) + dz)
					if absi(c.x - tree.x) <= 3 and absi(c.y - tree.y) <= 3:
						continue # pas contre sa couronne
					for y in range(world.shape.surface_height(c.x, c.y) + up, world.shape.surface_height(c.x, c.y) + (3 if up == 0 else 0)):
						var p := Vector3i(c.x, y, c.y)
						if world.edits.get_raw_block(p) < 0:
							put[p] = world.get_block(p)
							world.apply_block_change(p, id)
			way = _way_felled(server, tree, tom)
			if up == 0:
				t.check(put.size() >= 9 and way != first, "ni sur une maison : %s (%d)" % [Blocks.get_display_name(id), way])
			elif ShownGround.is_relief(id):
				t.check(not put.is_empty() and way == first, "dans le sol, %s n'arrête rien (%d)" % [Blocks.get_display_name(id), way])
			for p: Vector3i in put:
				world.apply_block_change(p, put[p])
	t.check(_way_felled(server, tree, tom) == first, "tout repris : comme avant")
	# De tous les côtés à la fois : il s'affaisse sur place.
	for i in 12:
		var a := TAU * i / 12.0
		var other := VehicleManager.RaftData.new()
		other.id = i + 1
		other.position = Vector3(foot.x + cos(a) * 5.0, Raft.float_height(), foot.z + sin(a) * 5.0)
		server.vehicles.rafts[other.id] = other
	t.check(_way_felled(server, tree, tom) == -1, "couloir fermé partout : sur place")
	_close(server)
	t._cleanup_test_world()


func _test_felled_day() -> void:
	var all := _open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var foot := log_at(tree, 0)
	var key := "%d,%d" % [WorldFeatures.cell_of(tree.x, WS.TREE_CELL), WorldFeatures.cell_of(tree.y, WS.TREE_CELL)]
	server.world_time = 3.4 # le quatrième jour
	t.check(server.grove_keeper.to_save().is_empty(), "aucun arbre abattu : rien")
	_way_felled(server, tree, tom)
	var day := DayCycle.day_number(3.4)
	t.check(server.grove_keeper.to_save() == {key: [day, tom.key]}, "le jour, et qui (%s)" % [server.grove_keeper.to_save()])
	var other: Vector4i = t._find_free_tree(server, tom, WS.TREE_TRUNK_MIN)
	_stand(tom, other)
	_way_felled(server, other, tom)
	t.check(server.grove_keeper.to_save().size() == 2, "un second arbre")
	_close(server) # sauvegarde
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldSave.world_dir(t.TEST_WORLD).path_join(WorldSave.WORLD_FILE)))
	t.check(SaveData.as_read(file.get("felled", {}).get(key)) == [day, tom.key], "écrit dans world.json")
	server = t._start_server_only()
	_log = t._give_stub_game(server)
	server.players[5] = tom
	var kept := server.grove_keeper.to_save()
	t.check(kept.size() == 2 and kept.get(key) == [day, tom.key] and kept[key][0] is int, "gardé, monde rouvert")
	# Une feuille ou un rondin reposés n'y changent rien ; la souche prise, son jour s'efface.
	server._set_block(foot + UP, Blocks.LOG)
	server._set_block(foot + UP, Blocks.AIR)
	t.check(server.grove_keeper.to_save() == kept, "la souche est là : son jour aussi")
	_stand(tom, tree)
	t.check(server.handle_break(5, foot) == "" and not server.grove_keeper.to_save().has(key), "la souche prise : la place est libre")
	server.handle_place(5, foot, Blocks.LOG)
	t.check(not server.grove_keeper.to_save().has(key), "un rondin reposé là n'est pas un arbre abattu")
	_close(server)
	server = t._start_server_only()
	t.check(server.grove_keeper.to_save().size() == 1, "et ça aussi se garde")
	# Une version d'avant prend la seconde souche sans connaître ce champ, qu'elle réécrit.
	var before := server.grove_keeper.to_save()
	var stump := log_at(other, 0)
	server.world.block_changed.disconnect(server.grove_keeper._on_block_changed)
	server.world.apply_block_change(stump, Blocks.AIR)
	t.check(server.grove_keeper.to_save() == before, "elle n'en a rien su")
	_close(server)
	server = t._start_server_only()
	t.check(server.grove_keeper.to_save().is_empty(), "au retour : plus de souche, plus de jour")
	_close(server)
	file = JSON.parse_string(FileAccess.get_file_as_string(WorldSave.world_dir(t.TEST_WORLD).path_join(WorldSave.WORLD_FILE)))
	t.check(not file.has("felled"), "aucun arbre abattu : le champ ne s'écrit pas")
	# Un arbre sans pied, un arbre taillé bloc par bloc : rien à noter.
	server = t._start_server_only()
	_log = t._give_stub_game(server)
	server.players[5] = tom
	_regrow(server, tree)
	server._set_block(foot, Blocks.AIR)
	_log.take()
	t.check(server.handle_break(5, foot + UP) == "" and t.RpcLog.of(_log.take(), "receive_tree_fell").size() == 1 and server.grove_keeper.to_save().is_empty(), "sans pied, il tombe et ne laisse rien")
	_close(server)
	t._cleanup_test_world()


func _test_felled_unread() -> void:
	var all := _open()
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var cell := Vector2i(WorldFeatures.cell_of(tree.x, WS.TREE_CELL), WorldFeatures.cell_of(tree.y, WS.TREE_CELL))
	var key := "%d,%d" % [cell.x, cell.y]
	var bare := Vector2i.ZERO # une case sans arbre
	while WorldFeatures.tree_cell(server.world.shape, bare.x, bare.y).w != 0:
		bare.x += 1
	_close(server)
	var path := WorldSave.world_dir(t.TEST_WORLD).path_join(WorldSave.WORLD_FILE)
	var rewrite := func(felled: Variant) -> Variant: # ce qu'une partie sans rien couper laisse de ce champ
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		d["felled"] = felled
		t._ws_store_file(JSON.stringify(SaveData.as_read(d)), WorldSave.WORLD_FILE)
		t._start_server_only()
		t._stop_server_only()
		return SaveData.as_read(JSON.parse_string(FileAccess.get_file_as_string(path)).get("felled"))
	# Le champ entier d'une autre forme : gardé, et la partie s'ouvre.
	for odd: Variant in [[1, 2, {"a": 3}], "abîmé", 12, false]:
		t.check(rewrite.call(odd) == odd, "champ d'une autre forme gardé tel quel (%s)" % [odd])
	# Des entrées d'une autre forme, parmi de bonnes.
	var odd := {key: {"day": 4, "stage": 2}, "%d,%d" % [bare.x, bare.y]: [3, "personne"], "1;2": [1, "a"], " 7,8": [1, "a"], "9,9": [1.5, "a"], "10,10": [2], "11,11": [-1, "a"],
		"12,12": [2, "a", "plus"], "13,13": null, "pack:x": [1, "b"], "14,14": [3, 4], "15,15": [1, {"clé": []}]}
	t.check(rewrite.call(odd) == odd, "entrées d'une autre forme, case sans arbre : gardées telles quelles")
	# Elles ne font rien, et n'empêchent ni de couper, ni de noter.
	server = t._start_server_only()
	_log = t._give_stub_game(server)
	server.players[5] = tom
	_stand(tom, tree)
	server.world.apply_block_change(Vector3i(bare.x * WS.TREE_CELL + 2, 90, bare.y * WS.TREE_CELL + 2), Blocks.PLANKS)
	_way_felled(server, tree, tom)
	var now := server.grove_keeper.to_save()
	odd[key] = [DayCycle.day_number(server.world_time), tom.key]
	t.check(now == odd, "l'arbre abattu ici prend sa place, les autres restent")
	_close(server)
	# Un champ illisible n'est jamais remplacé, même si l'on abat un arbre.
	server = t._start_server_only()
	server.save._extra["felled"] = ["abîmé"]
	t.check(server.save.to_dict()["felled"] == ["abîmé"], "un champ abîmé n'est pas écrasé")
	_close(server)
	t._cleanup_test_world()


## Le dernier coup, à la main, sur plusieurs arbres : lecture, chute, blocs et messages.
func _test_cost() -> void:
	var all := _open(2)
	var server: GameServer = all[0]
	var tom: ServerPlayer = all[2][0]
	var middle := INF
	for again in 2: # un ordinateur occupé ailleurs ment : une seconde mesure avant d'en juger
		var last: Array[float] = []
		for tree in trees(server.world.shape, 40, 40):
			_regrow(server, tree)
			var f := Felling.read(server.world.shape, server.world.edits, tree)
			if f.carries or server._keeps_tree(tom, f):
				continue
			_stand(tom, tree)
			for k in tree.w - tree.z - 1:
				var from := Time.get_ticks_usec()
				if server.handle_break(5, log_at(tree, 1)) != "":
					break
				if k == tree.w - tree.z - 2:
					last.append((Time.get_ticks_usec() - from) / 1000.0)
		last.sort()
		t.check(last.size() >= 8, "assez d'arbres abattus (%d)" % last.size())
		middle = last[last.size() / 2] if not last.is_empty() else INF
		print("  dernier coup, %d arbres : %.2f ms au milieu, %.2f au pire" % [last.size(), middle, last[-1] if not last.is_empty() else INF])
		if middle < 4.0:
			break
	t.check(middle < 4.0, "le dernier coup tient dans quatre millisecondes (%.2f)" % middle)
	_close(server)
	t._cleanup_test_world()
