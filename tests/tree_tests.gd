extends RefCounted
## Tests de l'arbre qu'on coupe, règle et serveur (world/felling.gd, GameServer._strike_tree,
## server/grove_keeper.gd), appelés par tests/run_tests.gd dont ils emploient les outils
## (`t`). Son dessin : tests/tree_look_tests.gd, qui emprunte `trees`, `log_at` et `take`.
## --only=arbre.

const UP := Vector3i.UP

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("arbre coupé : la règle, coup par coup", _test_rule)
	t._test("arbre coupé : ce qui le retient, et les arbres d'avant", _test_kept)
	t._test("arbre coupé : où il tombe", _test_way)
	t._test("arbre coupé : le côté de l'encoche, et le feuillage qu'il rend", _test_side)
	t._test("arbre coupé : ce qui passe par le réseau", _test_network)
	t._test("arbre coupé : par le serveur, seul et à deux", _test_server)


## Quelques arbres de la seed d'essai, de chaque hauteur.
func trees(shape: WorldShape, n := 6) -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	var spawn := shape.find_spawn_point()
	var c := Vector2i(WorldFeatures.cell_of(floori(spawn.x), WS.TREE_CELL), WorldFeatures.cell_of(floori(spawn.z), WS.TREE_CELL))
	var heights := {}
	for r in 40:
		for dx in range(-r, r + 1):
			for dz: int in ([-r, r] if absi(dx) < r else range(-r, r + 1)):
				var tree := WorldFeatures.tree_cell(shape, c.x + dx, c.y + dz)
				var h := tree.w - tree.z
				if tree.w != 0 and heights.get(h, 0) < 2:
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
			take(shape, edits, hit["logs"] + hit["leaves"])
		t.check(is_equal_approx(last, WS.NOTCH_MOST), "au bord de tomber : l'entaille au plus profond (%s)" % last)
		f = Felling.read(shape, edits, tree)
		t.check(f.logs[0] and f.log_count() == 1 and f.leaves.is_empty() and f.strike(log_at(tree, 0), 0)["next"] == Felling.Next.BLOCK, "reste la souche, qui se prend comme un bloc")
		# La hache.
		f = Felling.read(shape, ChunkEdits.new(), tree)
		for i in n:
			var hit := f.strike(log_at(tree, i), 5)
			t.check(hit["next"] == Felling.Next.FALL and hit["logs"].size() == n - 1 and not hit["logs"].has(log_at(tree, 0)), "hache : d'un coup, la souche reste")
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
	for spot: Vector3i in [foot + Vector3i.LEFT, foot + Vector3i(3, 2, 0)]:
		var edits := ChunkEdits.new()
		edits.set_block(spot, Blocks.PLANKS, shape.block_at(spot.x, spot.y, spot.z))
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
	edits = ChunkEdits.new()
	take(shape, edits, whole.leaves)
	t.check(Felling.read(shape, edits, tree).strike(foot, 0)["next"] == Felling.Next.BLOCK, "un tronc nu : bloc par bloc")


func _test_way() -> void:
	var tree := trees(WorldShape.new(t.TEST_SEED))[0]
	var foot := Vector3(tree.x + 0.5, tree.z, tree.y + 0.5)
	var free := func(_p: Vector2) -> bool: return false
	for i in 24:
		var from := foot + Vector3(cos(i * TAU / 24.0), 0.0, sin(i * TAU / 24.0)) * 3.0
		var w := Felling.way(tree, from, free)
		var dir := Vector2.from_angle(TAU * w / Felling.WAYS)
		t.check(w >= 0 and dir.dot(Vector2(from.x - foot.x, from.z - foot.z).normalized()) < -0.97, "à l'opposé de qui frappe")
	# Une maison droit derrière : à côté d'elle, jamais dessus, jamais vers le joueur.
	var from := foot + Vector3(-3, 0, 0)
	var house := func(p: Vector2) -> bool: return Rect2(foot.x + 2.0, foot.z - 2.5, 6.0, 5.0).has_point(p)
	var w := Felling.way(tree, from, house)
	t.check(w > 0 and w <= Felling.WAYS / 4 or w >= Felling.WAYS * 3 / 4, "une maison derrière : de côté (%d)" % w)
	t.check(Felling.way(tree, from, func(_p: Vector2) -> bool: return true) == -1, "nulle part : sur place")


func _test_side() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree := trees(shape)[0]
	var foot := Vector3(tree.x + 0.5, tree.z, tree.y + 0.5)
	var free := func(_p: Vector2) -> bool: return false
	for i in Felling.WAYS:
		var from := foot + Vector3(cos(i * TAU / Felling.WAYS), 0.7, sin(i * TAU / Felling.WAYS)) * 2.5
		t.check(Felling.side(tree, from) == i and Felling.way(tree, from, free) == posmod(i + Felling.WAYS / 2, Felling.WAYS),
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
