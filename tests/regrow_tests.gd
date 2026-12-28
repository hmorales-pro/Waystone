extends RefCounted
## Tests de l'arbre qui repousse, règle et serveur (world/regrowth.gd, server/grove_keeper.gd),
## appelés par tests/run_tests.gd dont ils emploient les outils (`t`), avec les arbres d'essai
## de tests/tree_tests.gd (`trees`). Ce qu'on en voit : tests/regrow_look_tests.gd.
## --only=repousse (--only=arbre : tout ce qui touche aux arbres).

const UP := Vector3i.UP

var t: Object
var trees: Object


func _init(tests: Object) -> void:
	t = tests
	trees = load("res://tests/tree_tests.gd").new(tests)


func run() -> void:
	t._test("arbre qui repousse : où il en est, jour après jour", _test_stage)
	t._test("arbre qui repousse : ce qu'on a bâti à sa place le fait attendre", _test_held)
	t._test("arbre qui repousse : ce qu'il faut lui rendre", _test_missing)
	t._test("arbre qui repousse : ce que le serveur en dit", _test_said)


## Un monde où l'arbre `tree` vient de tomber : il n'en reste que la souche.
static func felled(shape: WorldShape, tree: Vector4i) -> ChunkEdits:
	var edits := ChunkEdits.new()
	for p in Felling.read(shape, edits, tree).cells():
		if p != Vector3i(tree.x, tree.z, tree.y):
			edits.set_block(p, Blocks.AIR, shape.block_at(p.x, p.y, p.z))
	return edits


func _test_stage() -> void:
	const NONE := Regrowth.Stage.NONE
	const SHOOTS := Regrowth.Stage.SHOOTS
	const YOUNG := Regrowth.Stage.YOUNG
	t.check(WS.GROVE_SHOOTS_DAYS < WS.GROVE_YOUNG_DAYS and WS.GROVE_YOUNG_DAYS < WS.GROVE_BACK_DAYS, "des tiges, un jeune arbre, l'arbre : dans cet ordre")
	var by_day := range(-2, 7).map(func(age: int) -> int: return Regrowth.stage(4, 4 + age, false))
	t.check(by_day == [NONE, NONE, NONE, SHOOTS, YOUNG, YOUNG, YOUNG, YOUNG, YOUNG], "rien, des tiges, un jeune arbre, qui attend son heure (%s)" % [by_day])
	by_day = range(-2, 7).map(func(age: int) -> int: return Regrowth.stage(4, 4 + age, true))
	t.check(by_day == [NONE, NONE, NONE, SHOOTS, SHOOTS, SHOOTS, SHOOTS, SHOOTS, SHOOTS], "sa place prise : des tiges, aussi longtemps qu'il faut (%s)" % [by_day])
	t.check([3, 4, 6, 7, 30].map(func(day: int) -> bool: return Regrowth.is_due(4, day)) == [false, false, false, true, true], "rendu le troisième jour, ou après")
	var shape := WorldShape.new(t.TEST_SEED)
	for tree: Vector4i in trees.trees(shape):
		var edits := felled(shape, tree)
		var seen := range(4, 9).map(func(day: int) -> int: return Regrowth.stage_of(shape, edits, tree, 4, day))
		t.check(seen == [NONE, SHOOTS, YOUNG, YOUNG, YOUNG], "de même, lu dans la grille (%s)" % [seen])
		t.check(Regrowth.stage_of(shape, ChunkEdits.new(), tree, 4, 8) == NONE, "l'arbre est debout : rien")
		edits.set_block(trees.log_at(tree, 0), Blocks.AIR, Blocks.LOG)
		t.check(not Regrowth.has_stump(edits, tree) and Regrowth.stage_of(shape, edits, tree, 4, 8) == NONE, "la souche prise : rien, jamais")
	t.check(Regrowth.stage_of(shape, ChunkEdits.new(), WorldFeatures.NONE, 4, 8) == NONE, "une case sans arbre : rien")


func _test_held() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var wrong := []
	for tree: Vector4i in trees.trees(shape):
		var whole := Felling.read(shape, ChunkEdits.new(), tree)
		var bare := felled(shape, tree)
		t.check(not Regrowth.is_held(bare, Felling.read(shape, bare, tree)), "une souche, et rien autour")
		# Une seule chose, dans n'importe laquelle de ses cases.
		for p in whole.cells():
			if p == trees.log_at(tree, 0):
				continue
			for id: int in [Blocks.PLANKS, Blocks.LANTERN, shape.block_at(p.x, p.y, p.z)]: # planche, lanterne, ce qui y était
				var edits := felled(shape, tree)
				edits.set_block(p, id, shape.block_at(p.x, p.y, p.z))
				if Regrowth.stage_of(shape, edits, tree, 1, 9) != Regrowth.Stage.SHOOTS:
					wrong.append([p - trees.log_at(tree, 0), id])
		# Contre le tronc au-dessus du pied : retenu ; à côté de la souche : non.
		var near := {trees.log_at(tree, 1) + Vector3i.RIGHT: true, trees.log_at(tree, 0) + Vector3i.RIGHT: false}
		for p: Vector3i in near:
			var edits := felled(shape, tree)
			if shape.block_at(p.x, p.y, p.z) != Blocks.AIR:
				continue # le sol, dans une pente
			edits.set_block(p, Blocks.CAMPFIRE, Blocks.AIR)
			t.check(Regrowth.is_held(edits, Felling.read(shape, edits, tree)) == near[p], "un feu en %s" % [p - trees.log_at(tree, 0)])
	t.check(wrong.is_empty(), "un bloc posé dans une de ses cases : il attend, à l'état de tiges (%s)" % [wrong.slice(0, 5)])


func _test_missing() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	for tree: Vector4i in trees.trees(shape):
		var edits := felled(shape, tree)
		var back := Regrowth.missing(Felling.read(shape, edits, tree))
		t.check(back.size() == ForetView.blocs_de(shape, tree).size() - 1 and not back.has(trees.log_at(tree, 0)), "tout, sauf la souche (%d blocs)" % back.size())
		for p: Vector3i in back:
			edits.set_block(p, back[p], shape.block_at(p.x, p.y, p.z))
		t.check(Felling.read(shape, edits, tree).is_whole() and edits.collect_columns(Vector2i(tree.x - 3, tree.y - 3), Vector2i(tree.x + 3, tree.y + 3)).is_empty(),
			"l'arbre entier, et plus une modification à garder")
		t.check(Regrowth.missing(Felling.read(shape, edits, tree)).is_empty(), "entier : rien à rendre")


## Le jour part avec la chute, et avec le monde pour qui arrive.
func _test_said() -> void:
	var all: Array = trees._open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var cell := Entames.cellule_de(tree)
	server.world_time = 3.4 # le quatrième jour
	t.check(server.world_info_for(tom, [])["stumps"] == [], "aucun arbre abattu : une liste vide")
	trees._way_felled(server, tree, tom)
	t.check(server.world_info_for(tom, [])["stumps"] == [[cell.x, cell.y, 4]], "la case et le jour, pas qui (%s)" % [server.grove_keeper.network_state()])
	# La chute elle-même : le jour à la fin, 0 sans souche.
	trees._regrow(server, tree)
	trees._log.take()
	server.handle_break(5, trees.log_at(tree, 1))
	var fell: Array = t.RpcLog.of(trees._log.take(), "receive_tree_fell")
	t.check(fell.size() == 2 and fell.all(func(m: Array) -> bool: return m[1].size() == 7 and m[1][6] == 4 and Felling.from_network(server.world.shape, m[1]).day == 4),
		"le jour de la chute, à chacun (%s)" % [fell])
	t.check(var_to_bytes(fell[0][1]).size() <= 80, "toujours un petit message (%d octets)" % var_to_bytes(fell[0][1]).size())
	t.check(Felling.from_network(server.world.shape, (fell[0][1] as Array).slice(0, 6)).day == 0, "un message sans ce jour : pas de souche connue")
	trees._regrow(server, tree)
	server._set_block(trees.log_at(tree, 0), Blocks.AIR)
	trees._log.take()
	server.handle_break(5, trees.log_at(tree, 1))
	fell = t.RpcLog.of(trees._log.take(), "receive_tree_fell")
	t.check(fell.size() == 2 and fell[0][1][6] == 0 and server.grove_keeper.network_state().is_empty(), "sans pied : jour 0, et rien pour qui arrive")
	# Monde rouvert : ce qu'écrivaient déjà les versions d'avant se dit pareil ; ce qu'on ne sait
	# pas lire ne se dit pas, et reste écrit.
	trees._regrow(server, tree)
	server.handle_break(5, trees.log_at(tree, 1))
	server.grove_keeper.load_save({"%d,%d" % [cell.x, cell.y]: [2, tom.key], "pack:x": [1, "b"], "9,9": {"day": 4}})
	t.check(server.grove_keeper.network_state() == [[cell.x, cell.y, 2]] and server.grove_keeper.to_save().size() == 3, "relu : la bonne entrée se dit, les autres se gardent")
	trees._close(server)
	t._cleanup_test_world()
