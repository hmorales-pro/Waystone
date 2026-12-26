extends RefCounted
## Tests de l'arbre qu'on coupe (world/felling.gd, GameServer._strike_tree,
## client/allure/taille.gd, chute.gd), appelés par tests/run_tests.gd dont ils
## emploient les outils (`t`). --only=arbre.

const UP := Vector3i.UP

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("arbre coupé : la règle, coup par coup", _test_rule)
	t._test("arbre coupé : ce qui le retient, et les arbres d'avant", _test_kept)
	t._test("arbre coupé : où il tombe", _test_way)
	t._test("arbre coupé : ce qui passe par le réseau", _test_network)
	t._test("arbre coupé : son dessin reste le sien", _test_drawing)
	t._test("arbre coupé : par le serveur, seul et à deux", _test_server)


## Quelques arbres de la seed d'essai, de chaque hauteur.
func _trees(shape: WorldShape, n := 6) -> Array[Vector4i]:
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


static func _log(tree: Vector4i, i: int) -> Vector3i:
	return Vector3i(tree.x, tree.z + i, tree.y)


static func _take(shape: WorldShape, edits: ChunkEdits, cells: Array) -> void:
	for p: Vector3i in cells:
		edits.set_block(p, Blocks.AIR, shape.block_at(p.x, p.y, p.z))


func _test_rule() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var trees := _trees(shape)
	t.check(trees.size() >= 4, "des arbres d'essai (%d)" % trees.size())
	for tree in trees:
		var edits := ChunkEdits.new()
		var n := tree.w - tree.z
		var f := Felling.read(shape, edits, tree)
		t.check(f.is_whole() and f.stands() and f.notch() == 0.0 and f.log_count() == n and f.leaves.size() + n == ForetView.blocs_de(shape, tree).size(),
			"intact : %d rondins, %d feuilles" % [n, f.leaves.size()])
		t.check(Felling.tree_at(shape, _log(tree, 0)) == tree and Felling.tree_at(shape, f.leaves[0]) == tree
			and Felling.tree_at(shape, _log(tree, 0) + Vector3i.DOWN) == Vector4i.ZERO and Felling.tree_at(shape, _log(tree, 0) + Vector3i(1, 0, 0)) == Vector4i.ZERO, "de quel arbre est un bloc")
		# À la main, où que l'on vise : un rondin par coup, du plus haut au plus bas.
		var last := 0.0
		for k in n - 1:
			f = Felling.read(shape, edits, tree)
			t.check(k == 0 or f.notch() > last and f.notch() <= 1.0, "l'entaille se creuse à chaque coup (%s)" % f.notch())
			last = f.notch()
			var aim := _log(tree, k % f.log_count())
			var hit := f.strike(aim, 0)
			var fall := k == n - 2
			t.check(hit["logs"] == [_log(tree, n - 1 - k)] and hit["next"] == (Felling.Next.FALL if fall else Felling.Next.LOG)
				and hit["leaves"] == (f.leaves if fall else []), "coup %d sur %d : %s" % [k + 1, n, hit["next"]])
			t.check(Felling.first_taken(shape, edits, aim) == _log(tree, n - 1 - k), "ce que devine le joueur")
			_take(shape, edits, hit["logs"] + hit["leaves"])
		t.check(last == 1.0 or n == 3, "au bord de tomber : l'entaille au plus profond (%s)" % last)
		f = Felling.read(shape, edits, tree)
		t.check(f.logs[0] and f.log_count() == 1 and f.leaves.is_empty() and f.strike(_log(tree, 0), 0)["next"] == Felling.Next.BLOCK, "reste la souche, qui se prend comme un bloc")
		# La hache.
		f = Felling.read(shape, ChunkEdits.new(), tree)
		for i in n:
			var hit := f.strike(_log(tree, i), 5)
			t.check(hit["next"] == Felling.Next.FALL and hit["logs"].size() == n - 1 and not hit["logs"].has(_log(tree, 0)), "hache : d'un coup, la souche reste")
		t.check(f.strike(_log(tree, 0), 5, 2)["logs"].size() == 2 and f.strike(_log(tree, 0), 5, 2)["next"] == Felling.Next.LOG, "un sac presque plein : deux rondins, et l'arbre tient")
		# Une feuille : elle seule.
		t.check(f.strike(f.leaves[3], 0)["next"] == Felling.Next.BLOCK, "une feuille : elle seule")


func _test_kept() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree := _trees(shape)[0]
	var n := tree.w - tree.z
	var whole := Felling.read(shape, ChunkEdits.new(), tree)
	var foot := _log(tree, 0)
	# Un bloc posé dans la couronne, dessus, contre le tronc : il ne tombe plus.
	for spot: Vector3i in [whole.leaves[0], _log(tree, n) + UP, _log(tree, 1) + Vector3i.LEFT, _log(tree, 1)]:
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
	_take(shape, edits, [foot])
	var f := Felling.read(shape, edits, tree)
	var hit := f.strike(_log(tree, 1), 0)
	t.check(hit["next"] == Felling.Next.FALL and hit["logs"].size() == n - 1 and hit["leaves"] == f.leaves, "sans pied : il tombe au premier coup, et rend ses rondins")
	_take(shape, edits, range(n).map(func(i: int) -> Vector3i: return _log(tree, i)))
	f = Felling.read(shape, edits, tree)
	hit = f.strike(f.leaves[5], 0)
	t.check(hit["next"] == Felling.Next.FALL and hit["logs"].is_empty() and hit["leaves"].size() == f.leaves.size() - 1 and not hit["leaves"].has(f.leaves[5]), "une couronne en l'air s'en va à la première feuille prise")
	edits = ChunkEdits.new()
	_take(shape, edits, whole.leaves)
	t.check(Felling.read(shape, edits, tree).strike(foot, 0)["next"] == Felling.Next.BLOCK, "un tronc nu : bloc par bloc")


func _test_way() -> void:
	var tree := _trees(WorldShape.new(t.TEST_SEED))[0]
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


func _test_network() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	for tree in _trees(shape):
		var edits := ChunkEdits.new()
		var f := Felling.read(shape, edits, tree)
		_take(shape, edits, [_log(tree, tree.w - tree.z - 1), f.leaves[2], f.leaves[17]])
		f = Felling.read(shape, edits, tree)
		var sent := f.to_network(7, 3)
		var got := Felling.from_network(shape, bytes_to_var(var_to_bytes(sent)))
		t.check(got.tree == f.tree and got.logs == f.logs and got.leaves == f.leaves and got.gone == f.gone, "le même arbre à l'arrivée")
		t.check(var_to_bytes(sent).size() <= 80, "un petit message (%d octets)" % var_to_bytes(sent).size())
	t.check(Felling.from_network(shape, [0, 0, 0, 1, 1, 1]) == null or WorldFeatures.tree_cell(shape, 0, 0).w != 0, "une cellule sans arbre : rien")


func _test_drawing() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree := _trees(shape)[0]
	var n := tree.w - tree.z
	var allure: Allure = (load("res://client/allure/peint/allure.gd") as GDScript).new()
	var edits := ChunkEdits.new()
	var pose := ForetView.pose_de(shape, allure, tree, true)
	var o := Vector3(tree.x + 0.5, tree.z, tree.y + 0.5)
	var la := Transform3D((pose[1] as Transform3D).basis, (pose[1] as Transform3D).origin - o)
	var source := (allure.maillage_arbre(int(pose[0]) / 2, int(pose[0]) % 2, false) if pose[0] < ForetView.CLE_BUISSON else allure.maillage_buisson()).surface_get_arrays(0)
	var cut := func(changed: ChunkEdits) -> ArbreTaille:
		var f := Felling.read(shape, changed, tree)
		return ArbreTaille.tailler(source, la, ForetView.tranches_de(f), ForetView.centres(f.gone, o), ForetView.centres(f.leaves, o))
	var whole: ArbreTaille = cut.call(edits)
	t.check(whole.pos == la * (source[Mesh.ARRAY_VERTEX] as PackedVector3Array) and whole.col == source[Mesh.ARRAY_COLOR], "intact : le maillage de l'allure, sommet pour sommet")
	t.check((cut.call(edits) as ArbreTaille).nrm == whole.nrm, "refait : les mêmes normales (le maillage de l'allure n'a pas bougé)")
	var leaves := func(m: ArbreTaille) -> PackedVector3Array:
		var out := PackedVector3Array()
		for i in m.pos.size():
			if m.col[i].a > 0.45:
				out.append(m.pos[i])
		return out
	_take(shape, edits, [_log(tree, n - 1)])
	var once: ArbreTaille = cut.call(edits)
	t.check(leaves.call(once) == leaves.call(whole), "un coup sur le tronc : pas une feuille ne bouge")
	var higher := func(m: ArbreTaille) -> int:
		var k := 0
		for i in m.pos.size():
			k += int(m.col[i].a < 0.45 and (m.pos[i].y > 1.0 + ArbreTaille.ENTAILLE + 0.01))
		return k
	t.check(higher.call(once) >= higher.call(whole), "le tronc reste plein au-dessus de l'entaille")
	# Une feuille prise se voit ; le bois, lui, ne change pas.
	edits = ChunkEdits.new()
	var f := Felling.read(shape, edits, tree)
	_take(shape, edits, [f.leaves[0]])
	var less: ArbreTaille = cut.call(edits)
	t.check(leaves.call(less) != leaves.call(whole), "une feuille prise : un creux")
	# La souche : rien au-dessus d'un bloc ; plus rien : aucun dessin.
	_take(shape, edits, f.cells().filter(func(p: Vector3i) -> bool: return p != _log(tree, 0)))
	var stump: ArbreTaille = cut.call(edits)
	var top := -INF
	for p in stump.pos:
		top = maxf(top, p.y)
	t.check(not stump.est_vide() and top <= 1.001, "la souche : un bloc de haut (%.2f)" % top)
	_take(shape, edits, [_log(tree, 0)])
	t.check((cut.call(edits) as ArbreTaille).est_vide(), "la souche prise : plus rien de lui")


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
	var foot := _log(tree, 0)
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
	t.check((tom.inventory.get_count(Blocks.LEAVES) == WS.FELL_LEAVES) != (lea.inventory.get_count(Blocks.LEAVES) == WS.FELL_LEAVES), "le feuillage à qui l'a fait tomber")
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
