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
	t._test("arbre qui repousse : trois nuits plus tard, l'arbre entier", _test_back)
	t._test("arbre qui repousse : son jour commence à l'aube", _test_dawn)
	t._test("arbre qui repousse : ce qui le fait attendre, chez le serveur", _test_waits)
	t._test("arbre qui repousse : un mur, un toit, un lit où ses feuilles reviendraient", _test_wall)
	t._test("arbre qui repousse : pris bloc par bloc jusqu'à la souche", _test_apart)
	t._test("arbre qui repousse : chez soi, chez un autre, à personne", _test_whose)
	t._test("arbre qui repousse : cent souches mûres, une par seconde", _test_queue)
	t._test("arbre qui repousse : monde fermé, monde d'avant", _test_reopened)
	t._test("arbre qui repousse : le jeu coupé pendant qu'il enregistre", _test_cut)
	t._test("arbre qui repousse : une base fondée quand le fichier du monde se refuse", _test_base_refused)
	t._test("arbre qui repousse : parti sur la souche, revenu dans l'arbre", _test_left_there)
	t._test("arbre qui repousse : un coup parti avant de le voir revenir", _test_late)
	t._test("arbre qui repousse : ce qui est à côté y reste", _test_beside)
	t._test("arbre qui repousse : une bête là où revient le tronc", _test_beast)
	t._test("arbre qui repousse : le bois ne se gagne pas sans fin", _test_loop)
	t._test("arbre qui repousse : au carnet", _test_journal)
	t._test("arbre qui repousse : les couronnes suspendues se couchent", _test_crown)
	t._test("arbre qui repousse : les couronnes auxquelles on ne touche pas", _test_crown_kept)
	t._test("arbre qui repousse : ce que coûte un passage", _test_cost)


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


# --- L'arbre rendu ------------------------------------------------------------------------

const Wait := GroveKeeper.Wait


## Le monde en est à son `n`-ième jour, en plein jour.
static func _on_day(server: GameServer, n: int) -> void:
	server.world_time = n - 0.6


## Hors des colonnes de l'arbre, à portée de sa souche.
static func _step_back(p: ServerPlayer, tree: Vector4i, blocks := 4.6) -> void:
	p.position = Vector3(tree.x + 0.5 + blocks, tree.z, tree.y + 0.5)


## Tom abat l'arbre le premier jour, et s'écarte ; on est au jour `day`.
func _fell(server: GameServer, tree: Vector4i, tom: ServerPlayer, day := 1) -> void:
	_on_day(server, 1)
	trees._stand(tom, tree)
	trees._way_felled(server, tree, tom)
	_step_back(tom, tree)
	_on_day(server, day)
	trees._log.take()


## Un serveur, `n` joueurs, et un arbre abattu le premier jour par le premier d'entre eux ; on
## est au jour `day`.
func _open_felled(n := 1, day := 1) -> Array:
	var all: Array = trees._open(n)
	for p: ServerPlayer in all[2]:
		_step_back(p, all[1])
	_fell(all[0], all[1], all[2][0], day)
	return all


static func _read(server: GameServer, tree: Vector4i) -> Felling:
	return Felling.read(server.world.shape, server.world.edits, tree)


## Une souche, et rien d'autre de l'arbre.
static func _is_stump(server: GameServer, tree: Vector4i) -> bool:
	return _read(server, tree).cells() == [trees_foot(tree)]


static func trees_foot(tree: Vector4i) -> Vector3i:
	return Vector3i(tree.x, tree.z, tree.y)


## Les blocs modifiés dans les colonnes de l'arbre.
static func _edits_of(server: GameServer, tree: Vector4i) -> Dictionary:
	return server.world.edits.collect_columns(Vector2i(tree.x - 2, tree.y - 2), Vector2i(tree.x + 2, tree.y + 2))


func _test_back() -> void:
	var all := _open_felled(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var g := server.grove_keeper
	var cell := Entames.cellule_de(tree)
	t.check(not _edits_of(server, tree).is_empty(), "abattu : ses blocs partis sont autant de modifications")
	for day in [1, 2, 3]:
		_on_day(server, day)
		g.tick()
		t.check(_is_stump(server, tree) and trees._log.take().is_empty(), "jour %d : la souche, et pas un mot" % day)
	_on_day(server, 4)
	g.tick()
	var sent: Array = trees._log.take()
	t.check(_read(server, tree).is_whole(), "le troisième jour après la chute : l'arbre entier")
	t.check(_edits_of(server, tree).is_empty(), "et plus une seule modification dans le monde (%s)" % [_edits_of(server, tree).keys()])
	t.check(sent.size() == 2 and t.RpcLog.of(sent, "receive_tree_back") == [[5, [cell.x, cell.y]], [6, [cell.x, cell.y]]], "un seul message, à chacun (%s)" % [sent.map(func(c: Dictionary) -> String: return c["method"])])
	t.check(g.to_save().is_empty() and g.network_state().is_empty(), "son jour s'oublie, pour qui arrive aussi")
	g.tick()
	t.check(trees._log.take().is_empty(), "une seule fois")
	# Trois nuits dormies d'affilée valent trois jours joués, sans qu'une image passe entre elles.
	server.world_time = 0.8
	var tom: ServerPlayer = all[2][0]
	trees._stand(tom, tree)
	trees._way_felled(server, tree, tom)
	_step_back(tom, tree)
	var stages := []
	for night in 3:
		t.check(_is_stump(server, tree), "nuit %d : la souche" % (night + 1))
		server.night_keeper.pass_night()
		var day: int = g.network_state()[0][2]
		stages.append(Regrowth.stage_of(server.world.shape, server.world.edits, tree, day, DayCycle.day_number(server.world_time)))
	t.check(stages == [Regrowth.Stage.SHOOTS, Regrowth.Stage.YOUNG, Regrowth.Stage.YOUNG], "au réveil : des tiges, un jeune arbre, et l'arbre qui attend son passage (%s)" % [stages])
	g.tick()
	t.check(_read(server, tree).is_whole(), "trois nuits dormies : il est là")
	# Abattu et dormi d'un trait jusqu'à bien plus tard : il revient aussi.
	_fell(server, tree, tom, 40)
	g.tick()
	t.check(_read(server, tree).is_whole(), "un mois plus tard aussi")
	# L'heure ramenée en arrière (réglage d'essai) : il attend, sans rien perdre.
	_fell(server, tree, tom, 4)
	g._find_ripe(4)
	_on_day(server, 2)
	g.tick()
	t.check(_is_stump(server, tree) and g.to_save().size() == 1, "l'heure ramenée au deuxième jour : il attend")
	_on_day(server, 4)
	g.tick()
	t.check(_read(server, tree).is_whole(), "puis revient à son jour")
	trees._close(server)
	t._cleanup_test_world()


## Chaque raison d'attendre, une par une ; puis elle s'en va, et l'arbre revient.
func _test_waits() -> void:
	var all := _open_felled(2, 4)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var lea: ServerPlayer = all[2][1]
	var world := server.world
	var g := server.grove_keeper
	var foot := trees_foot(tree)
	var waits := func(why: Wait, said: String, undo: Callable) -> void:
		var kept := g.to_save()
		var before := _edits_of(server, tree)
		for i in 3:
			g.tick()
		var got := g.back_refusal(_read(server, tree), tom.key)
		t.check(got == why, "%s : %s (%s)" % [said, Wait.find_key(why), Wait.find_key(got)])
		t.check(_edits_of(server, tree) == before and g.to_save() == kept and trees._log.take().is_empty(), "%s : il attend, et rien ne bouge" % said)
		undo.call()
		g.tick()
		t.check(_read(server, tree).is_whole(), "%s, puis plus : il revient au passage suivant (%s)" % [said, Wait.find_key(g.back_refusal(_read(server, tree), tom.key))])
		_fell(server, tree, tom, 4)
	# Quelque chose dans une de ses cases, ou contre son tronc.
	var crown := foot + Vector3i(1, tree.w - tree.z - 1, 0)
	for put: Array in [[foot + UP, Blocks.LANTERN], [foot + UP, Blocks.BUNK], [foot + UP, Blocks.LOG], [crown, Blocks.PLANKS], [crown, Blocks.LEAVES], [foot + UP * 2 + Vector3i.RIGHT, Blocks.CAMPFIRE]]:
		world.apply_block_change(put[0], put[1])
		waits.call(Wait.BUILT, "%s en %s" % [Blocks.get_display_name(put[1]), put[0] - foot], func() -> void: world.apply_block_change(put[0], Blocks.AIR))
	# La zone d'une pierre, posée après.
	var stone := Waystones.Stone.new()
	stone.key = "waystone:essai_repousse"
	stone.pos = Vector3i(tree.x + 3, tree.w - 2, tree.y)
	server.waystone_keeper.state.stones[stone.key] = stone
	waits.call(Wait.STONE, "la zone d'une pierre", func() -> void: server.waystone_keeper.state.stones.erase(stone.key))
	var status := server.waystone_keeper.status
	server.waystone_keeper.status = WaystoneKeeper.Status.UNREADABLE
	waits.call(Wait.STONE, "des pierres qu'on ne sait pas lire", func() -> void: server.waystone_keeper.status = status)
	server._bases_unreadable = true
	waits.call(Wait.BASE, "des bases qu'on ne sait pas lire", func() -> void: server._bases_unreadable = false)
	# Quelqu'un : contre la souche, dessus, au bord de sa couronne, dessus à hauteur de cime.
	var top := tree.w - tree.z
	for at: Vector3 in [Vector3(1.4, 0, 0.5), Vector3(0.5, 1, 0.5), Vector3(3.4, 0, 0.5), Vector3(0.5, top + 1, 0.5), Vector3(-2.4, -2, -1.5)]:
		lea.position = Vector3(foot) + at
		waits.call(Wait.SOMEONE, "Léa en %s" % at, func() -> void: _step_back(lea, tree, 8.0))
	for at: Vector3 in [Vector3(4.2, 0, 0.5), Vector3(0.5, top + 8, 0.5), Vector3(0.5, -7, 0.5)]:
		lea.position = Vector3(foot) + at
		t.check(g.back_refusal(_read(server, tree), tom.key) == Wait.NONE, "Léa en %s : à côté, au-dessus ou dans une galerie, elle ne gêne pas" % at)
	# Un radeau dans ses colonnes, à flot ou échoué ; à côté, non.
	var raft := VehicleManager.RaftData.new()
	raft.id = 1
	raft.owner_key = lea.key
	raft.position = Vector3(tree.x + 3.5, tree.z, tree.y + 0.5)
	server.vehicles.rafts[1] = raft
	waits.call(Wait.SOMEONE, "un radeau échoué là", func() -> void: raft.position.x += 6.0)
	server.vehicles.rafts.clear()
	# La terre sous la souche.
	world.apply_block_change(foot + Vector3i.DOWN, Blocks.AIR)
	waits.call(Wait.GROUND, "creusé sous la souche", func() -> void: world.apply_block_change(foot + Vector3i.DOWN, Blocks.PLANKS))
	world.apply_block_change(foot + Vector3i.DOWN, world.shape.block_at(foot.x, foot.y - 1, foot.z))
	# Un morceau de monde qu'on ne sait pas lire.
	var chunk := ChunkEdits.chunk_of(foot + UP * 2)
	world.edits.lock_chunk(chunk)
	waits.call(Wait.LOCKED, "un chunk qu'on ne sait pas lire", func() -> void: world.edits._locked.erase(chunk))
	# Celui du dessous, quand le pied est tout en bas du sien : la terre qui le porte y est.
	var low := Vector4i(tree.x, tree.y, 5 * WS.CHUNK_SIZE, 5 * WS.CHUNK_SIZE + 4)
	var under := ChunkEdits.chunk_of(trees_foot(low) + Vector3i.DOWN)
	t.check(not server.tree_is_unread(low, 1), "tout se lit")
	world.edits.lock_chunk(under)
	t.check(server.tree_is_unread(low, 1) and not server.tree_is_unread(low), "le chunk sous son pied compte pour revenir, pas pour tomber")
	world.edits._locked.erase(under)
	# La souche prise, un jour, deux jours après, ou une fois mûre : plus rien, jamais.
	for day in [2, 3, 4]:
		_fell(server, tree, tom, day)
		t.check(server.handle_break(5, foot) == "" and g.to_save().is_empty(), "la souche prise le jour %d" % day)
		var before := _edits_of(server, tree)
		for later in range(day, 8):
			_on_day(server, later)
			g.tick()
		t.check(_edits_of(server, tree) == before and trees._log.take().filter(func(c: Dictionary) -> bool: return c["method"] == "receive_tree_back").is_empty(), "la place est libre, et le reste")
	t.check(g.back_refusal(_read(server, tree), tom.key) == Wait.GONE, "sans souche : rien à rendre")
	# Reposé bloc par bloc : c'est le sien, on n'y touche pas ; abattu de nouveau, tout recommence.
	_fell(server, tree, tom, 4)
	trees._regrow(server, tree)
	g.tick()
	t.check(trees._log.take().is_empty() and g.to_save().is_empty(), "remis debout à la main : rien à dire, et son jour s'oublie")
	trees._stand(tom, tree)
	t.check(trees._way_felled(server, tree, tom) >= -1 and g.network_state()[0][2] == 4, "abattu de nouveau : son nouveau jour")
	_step_back(tom, tree)
	_on_day(server, 6)
	g.tick()
	t.check(_is_stump(server, tree), "et trois jours de plus à attendre")
	_on_day(server, 7)
	g.tick()
	t.check(_read(server, tree).is_whole(), "les voilà")
	trees._close(server)
	t._cleanup_test_world()


## Un jour de plus, pour ce qui repousse, à l'aube : à minuit, personne ne le verrait.
func _test_dawn() -> void:
	t.check([0.0, 0.2, WS.DAWN_PHASE, 0.9, 1.0, 1.2, 1.3, 7.26].map(Regrowth.day_at) == [1, 1, 1, 1, 1, 1, 2, 8], "le jour change à l'aube")
	t.check(WS.WAKE_PHASE > WS.DAWN_PHASE, "qui a dormi se réveille le jour d'après")
	var all := _open_felled(1, 1)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	for time: float in [3.0, 3.1, WS.DAWN_PHASE + 2.99]:
		server.world_time = time
		server.grove_keeper.tick()
		t.check(_is_stump(server, tree), "la troisième nuit, à %.2f : pas encore" % time)
	server.world_time = 3.0 + WS.DAWN_PHASE
	server.grove_keeper.tick()
	t.check(_read(server, tree).is_whole(), "au lever du troisième jour : le voilà")
	trees._close(server)
	t._cleanup_test_world()


## Ce qui monte du sol jusque dans sa couronne, sans toucher son tronc : il attend, et n'en prend
## pas un bloc.
func _test_wall() -> void:
	var all := _open_felled(1, 4)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var world := server.world
	var g := server.grove_keeper
	_step_back(tom, tree, 9.0)
	var low := tree.w - WS.TREE_CROWN_DROP # ses feuilles les plus basses
	var pile := func(x: int, z: int, top: int, id: int) -> Array[Vector3i]: # du sol à `top` compris
		var out: Array[Vector3i] = []
		for y in range(world.shape.surface_height(tree.x + x, tree.y + z), top + 1):
			out.append(Vector3i(tree.x + x, y, tree.y + z))
			world.apply_block_change(out[-1], id)
		return out
	var tries := func(said: String, put: Array[Vector3i], waits: bool) -> void:
		var before := put.map(func(p: Vector3i) -> int: return world.edits.get_raw_block(p))
		var why := g.back_refusal(_read(server, tree), tom.key)
		for i in 3:
			g.tick()
		t.check(_read(server, tree).is_whole() != waits and why == (Wait.BUILT if waits else Wait.NONE), "%s : %s" % [said, "il attend" if waits else "il revient"])
		t.check(not put.is_empty() and put.map(func(p: Vector3i) -> int: return world.edits.get_raw_block(p)) == before, "%s : pas un de ses %d blocs n'a changé" % [said, put.size()])
		for p in put:
			world.apply_block_change(p, Blocks.AIR)
		g.tick()
		t.check(_read(server, tree).is_whole(), "%s, ôté : il est là" % said)
		_fell(server, tree, tom, 4)
		_step_back(tom, tree, 9.0)
	for id: int in [Blocks.PLANKS, Blocks.CUT_STONE, Blocks.DIRT]:
		tries.call("un pilier de %s jusque dans sa couronne" % Blocks.get_display_name(id), pile.call(2, 0, low, id), true)
		tries.call("un pilier de %s juste dessous" % Blocks.get_display_name(id), pile.call(2, 0, low - 1, id), false)
	var wall: Array[Vector3i] = []
	for z in range(-2, 3):
		wall.append_array(pile.call(2, z, tree.w - 1, Blocks.PLANKS))
	tries.call("un mur sur tout un côté", wall, true)
	# Un lit : une feuille juste au-dessus, et l'on ne s'y couche plus.
	var under: Array[Vector3i] = pile.call(2, 0, low - 2, Blocks.PLANKS)
	var bed := Vector3i(tree.x + 2, low - 1, tree.y)
	world.apply_block_change(bed, Blocks.BUNK)
	under.append(bed)
	t.check(Bed.is_open(bed, world.get_block), "un lit où l'on se couche")
	tries.call("un lit que ses feuilles fermeraient", under, true)
	under = pile.call(2, 0, low - 3, Blocks.PLANKS)
	world.apply_block_change(bed + Vector3i.DOWN, Blocks.BUNK)
	under.append(bed + Vector3i.DOWN)
	tries.call("le même, un bloc plus bas", under, false)
	trees._close(server)
	t._cleanup_test_world()


## Un arbre que l'on démonte sans qu'il tombe laisse une souche comme une autre.
func _test_apart() -> void:
	var all: Array = trees._open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var world := server.world
	var g := server.grove_keeper
	var foot := trees_foot(tree)
	var key := GroveKeeper._key_of(Entames.cellule_de(tree))
	var lamp: Vector3i = trees.log_at(tree, 1) + Vector3i.RIGHT
	_step_back(all[2][1], tree, 30.0)
	_on_day(server, 2)
	var pick := func(p: Vector3i) -> void:
		tom.position = Vector3(p) + Vector3(2.5, 0.0, 0.5)
		tom.inventory.remove(Blocks.LEAVES, tom.inventory.get_count(Blocks.LEAVES))
		t.check(server.handle_break(5, p) == "", "pris : %s" % (p - foot))
	for hung: bool in [false, true]: # ses feuilles d'abord ; ou son tronc, il porte une lanterne
		trees._regrow(server, tree)
		g.load_save({})
		if hung:
			world.apply_block_change(lamp, Blocks.LANTERN)
		var leaves := _read(server, tree).leaves.duplicate()
		var logs := range(tree.w - tree.z - 1, 0, -1).map(func(i: int) -> Vector3i: return trees.log_at(tree, i))
		var order: Array = logs + leaves if hung else leaves + logs
		var last: Vector3i = order.pop_back()
		for p: Vector3i in order:
			pick.call(p)
		t.check(g.to_save().is_empty(), "il en reste un bloc : pas encore une souche")
		trees._log.take()
		pick.call(last)
		var fell: Array = t.RpcLog.of(trees._log.take(), "receive_tree_fell")
		t.check(_is_stump(server, tree) and g.to_save() == {key: [2, tom.key]}, "le dernier pris : une souche, et son jour (%s)" % [g.to_save()])
		t.check(fell.size() == 2, "dit à chacun, une fois (%d)" % fell.size())
		var seen := Felling.from_network(world.shape, fell[0][1])
		t.check(seen.day == 2 and seen.leaves.is_empty() and seen.log_count() <= 1, "rien ne tombe chez eux")
		_step_back(tom, tree, 9.0)
		_on_day(server, 5)
		g.tick()
		t.check(_read(server, tree).is_whole() != hung, "trois jours : %s" % ("la lanterne est toujours là, il attend" if hung else "il revient"))
		world.apply_block_change(lamp, Blocks.AIR)
		g.tick()
		t.check(_read(server, tree).is_whole(), "plus rien à sa place : il est là")
		_on_day(server, 2)
	trees._close(server)
	t._cleanup_test_world()


func _test_whose() -> void:
	var all := _open_felled(2, 4)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var lea: ServerPlayer = all[2][1]
	var g := server.grove_keeper
	_step_back(lea, tree, 8.0)
	# Une seule colonne de sa couronne chez Léa, qui a posé son totem entre-temps.
	var edge := Vector3i(tree.x + 2 + WS.BASE_ZONE_HALF, tree.z, tree.y)
	var hers := server.bases.create(lea, edge)
	g.tick()
	t.check(_is_stump(server, tree) and g.back_refusal(_read(server, tree), tom.key) == Wait.BASE, "chez Léa, où Tom n'est pas invité : il attend")
	hers.guests[tom.key] = "Tom"
	g.tick()
	t.check(_read(server, tree).is_whole(), "Tom invité : il revient")
	_fell(server, tree, tom, 4)
	hers.guests.clear()
	g.tick()
	t.check(_is_stump(server, tree), "l'invitation retirée : il attend")
	server.bases.remove(hers.id)
	g.tick()
	t.check(_read(server, tree).is_whole(), "le totem de Léa retiré : il revient")
	# Au ras de sa couronne : pas chez elle.
	_fell(server, tree, tom, 4)
	hers = server.bases.create(lea, edge + Vector3i.RIGHT)
	g.tick()
	t.check(_read(server, tree).is_whole(), "une colonne plus loin, ce n'est plus chez Léa")
	server.bases.remove(hers.id)
	# Chez Tom, autour de la souche, parti ou non : c'est lui qui a gardé la souche.
	_fell(server, tree, tom, 4)
	var his := server.bases.create(tom, Vector3i(tree.x + 6, tree.z, tree.y))
	server.players.erase(5)
	g.tick()
	t.check(_read(server, tree).is_whole(), "dans la base de Tom, Tom absent : il revient quand même")
	server.players[5] = tom
	# Une entrée qui ne dit pas qui : personne n'est de la base, il attend ; ailleurs, il revient.
	for who: String in ["", "quelqu'un parti pour toujours"]:
		_fell(server, tree, tom, 4)
		g.load_save({GroveKeeper._key_of(Entames.cellule_de(tree)): [1, who]})
		g.tick()
		t.check(_is_stump(server, tree) and g.back_refusal(_read(server, tree), who) == Wait.BASE, "abattu par « %s », dans la base de Tom : il attend" % who)
		server.bases.remove(his.id)
		g.tick()
		t.check(_read(server, tree).is_whole(), "hors de toute base : il revient")
		his = server.bases.create(tom, Vector3i(tree.x + 6, tree.z, tree.y))
	trees._close(server)
	t._cleanup_test_world()


## Coupe d'un trait `list` au jour 1, sans joueur ni message : ce que `felled` en garde.
func _clear_cut(server: GameServer, list: Array, key := "tom") -> Dictionary:
	var out := {}
	for tree: Vector4i in list:
		trees.take(server.world.shape, server.world.edits, _read(server, tree).cells().filter(func(p: Vector3i) -> bool: return p != trees_foot(tree)))
		out[GroveKeeper._key_of(Entames.cellule_de(tree))] = [1, key]
	return out


func _test_queue() -> void:
	var all: Array = trees._open()
	var server: GameServer = all[0]
	var tom: ServerPlayer = all[2][0]
	var g := server.grove_keeper
	tom.position = server.spawn_point + Vector3(0, 80, 0)
	var list: Array = trees.trees(server.world.shape, 120, 120).filter(func(tree: Vector4i) -> bool: return g.back_refusal(_read(server, tree), "tom") == Wait.BUILT) # entiers, et rien d'autre
	list.resize(100)
	g.load_save(_clear_cut(server, list))
	_on_day(server, 4)
	trees._log.take()
	var back := func() -> int: return t.RpcLog.of(trees._log.take(), "receive_tree_back").size()
	var counts := []
	for i in 40:
		g.step(0.25)
	counts.append(back.call())
	g.step(30.0)
	counts.append(back.call())
	t.check(counts == [10, 1], "dix secondes : dix arbres ; un long arrêt : un seul (%s)" % [counts])
	# Il en reste 89 ; vingt d'entre eux attendent, les vingt premiers à relire.
	var held: Array = g._ripe.slice(0, 20)
	for c: Vector2i in held:
		server.world.apply_block_change(trees.log_at(WorldFeatures.tree_cell(server.world.shape, c.x, c.y), 1), Blocks.PLANKS)
	var passes := 0
	while g._felled.size() > 20 and passes < 300:
		g.tick()
		passes += 1
	t.check(g._felled.size() == 20 and held.all(func(c: Vector2i) -> bool: return g._felled.has(c)), "ceux qui attendent n'en retiennent pas d'autres (%d restent)" % g._felled.size())
	t.check(passes >= 69 and passes <= 69 + 20 and back.call() == 69, "un par passage au plus, et sans traîner (%d passages)" % passes)
	# L'un d'eux est libéré : il passe devant les autres.
	var freed: Vector2i = g._ripe[-1]
	server.world.apply_block_change(trees.log_at(WorldFeatures.tree_cell(server.world.shape, freed.x, freed.y), 1), Blocks.AIR)
	g.tick()
	t.check(not g._felled.has(freed) and g._felled.size() == 19, "ce qui le retenait s'en va : au passage suivant, il est là")
	trees._close(server)
	t._cleanup_test_world()


func _test_reopened() -> void:
	var all := _open_felled(2, 2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var key := GroveKeeper._key_of(Entames.cellule_de(tree))
	var bare := Vector2i.ZERO # une case sans arbre
	while WorldFeatures.tree_cell(server.world.shape, bare.x, bare.y).w != 0:
		bare.x += 1
	trees._close(server) # sauvegarde
	var reopen := func(day: int) -> GameServer:
		var s: GameServer = t._start_server_only()
		trees._log = t._give_stub_game(s)
		_on_day(s, day)
		return s
	server = reopen.call(3)
	t.check(server.grove_keeper.to_save() == {key: [1, tom.key]} and _is_stump(server, tree), "monde rouvert le troisième jour : il pousse toujours")
	# Ce qu'écrivent les versions d'avant, parmi des entrées qu'on ne sait pas lire.
	var odd := {key: [1, tom.key], "%d,%d" % [bare.x, bare.y]: [1, "personne"], "pack:x": [1, "b"], "9,9": {"day": 1}}
	server.grove_keeper.load_save(odd)
	trees._close(server)
	server = reopen.call(9)
	var g := server.grove_keeper
	for i in 5:
		g.tick()
	t.check(_is_stump(server, tree) and g.to_save() == odd, "personne n'est encore entré : rien ne bouge")
	tom.position = Vector3(trees_foot(tree)) + Vector3(0.5, 1.0, 0.5)
	server.players[5] = tom
	for i in 5:
		g.tick()
	t.check(_is_stump(server, tree), "il est revenu sur la souche où il s'était arrêté : elle attend")
	_step_back(tom, tree)
	g.tick()
	odd.erase(key)
	t.check(_read(server, tree).is_whole() and g.to_save() == odd, "il s'écarte : l'arbre revient, et ce qu'on ne sait pas lire reste écrit (%s)" % [g.to_save()])
	g.tick()
	t.check(g._ripe.is_empty(), "une case sans arbre ne se relit pas à chaque passage")
	trees._close(server)
	server = reopen.call(9)
	t.check(server.grove_keeper.to_save() == odd and _read(server, tree).is_whole() and _edits_of(server, tree).is_empty(), "rouvert : l'arbre est là, entier, et rien n'en est écrit")
	trees._close(server)
	t._cleanup_test_world()


static func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for f in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))
	for d in DirAccess.get_directories_at(from):
		_copy_dir(from.path_join(d), to.path_join(d))


## Le jeu coupé après chacun des gestes de ce qui écrit les blocs (une sauvegarde, une pierre
## qui se rallume, une base qui naît), l'arbre rendu, ou abattu, depuis la fois d'avant :
## rouvert, le monde le montre entier, ou en souche avec son jour. Jamais à moitié, jamais une
## souche oubliée, qui ne repousserait plus.
func _test_cut() -> void:
	for how: String in ["sauvegarde", "pierre rallumée", "base"]:
		for falls: bool in [false, true]:
			_cut(how, falls)
	# Finir n'emporte ni ce qu'on a posé, ni ce qu'on a reposé ; une marque inconnue reste écrite.
	var all := _open_felled(1, 1)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var g := server.grove_keeper
	var key := GroveKeeper._key_of(Entames.cellule_de(tree))
	var top: Vector3i = trees.log_at(tree, tree.w - tree.z - 1)
	t.check(g.to_save(true) == {key: [1, all[2][0].key, GroveKeeper.FALLS]} and g.to_save() == {key: [1, all[2][0].key]}, "marqué tant que ses blocs ne sont pas écrits")
	server._set_block(top, Blocks.LOG)
	t.check(g.to_save(true) == {key: [1, all[2][0].key]}, "un rondin d'origine reposé : finir la chute l'emporterait")
	server._set_block(top, Blocks.PLANKS)
	g.load_save({key: [1, "tom", GroveKeeper.COMES_BACK]})
	t.check(_is_stump(server, tree) and g.to_save() == {key: [1, "tom"]}, "une souche, une planche à sa place : il attend")
	server.world.apply_block_change(trees.log_at(tree, 1), Blocks.LOG)
	g.load_save({key: [1, "tom", GroveKeeper.COMES_BACK]})
	t.check(server.world.get_block(top) == Blocks.PLANKS and _read(server, tree).gone.is_empty(), "à moitié revenu : fini autour de la planche")
	for odd: Array in [[1, "tom", 7], [1, "tom", "fin"], [1, "tom", 1, 2]]:
		g.load_save({key: odd})
		t.check(g.to_save() == {key: odd} and g.to_save(true) == {key: odd} and g.network_state().is_empty(), "une entrée d'une autre forme : gardée telle quelle (%s)" % [odd])
	trees._close(server)
	t._cleanup_test_world()


## Une façon d'écrire les blocs du monde (`how`), coupée partout où elle peut l'être.
func _cut(how: String, falls: bool) -> void:
	var dir := WorldSave.world_dir(t.TEST_WORLD)
	var before := dir + "_avant"
	var cut := dir + "_coupe"
	var slow := SafeFile.retry_scale
	var said := "%s, %s" % [how, "il tombe" if falls else "il revient"]
	var all: Array = trees._open()
	var server: GameServer = all[0]
	var write: Callable = {"sauvegarde": server.save_all, "pierre rallumée": server.waystone_keeper.store_now, "base": server._store_bases_now}[how]
	var tom: ServerPlayer = all[2][0]
	var g := server.grove_keeper
	var tree := Vector4i.ZERO # à cheval sur deux chunks au moins : ils s'écrivent l'un après l'autre
	tom.position = server.spawn_point + Vector3(0, 80, 0)
	for o: Vector4i in trees.trees(server.world.shape, 200, 200):
		var chunks := {}
		for p in _read(server, o).cells():
			chunks[ChunkEdits.chunk_of(p)] = true
		if chunks.size() >= 3 and g.back_refusal(_read(server, o), tom.key) == Wait.BUILT:
			tree = o
			break
	t.check(tree.w != 0, "un arbre sur trois chunks")
	var key := GroveKeeper._key_of(Entames.cellule_de(tree))
	if not falls:
		_fell(server, tree, tom)
	server.save_all()
	t._remove_dir(before)
	_copy_dir(dir, before)
	if falls:
		_fell(server, tree, tom)
	else:
		_on_day(server, 4)
		g.tick()
	t.check(_is_stump(server, tree) if falls else _read(server, tree).is_whole(), said)
	var dirty := server.world.edits.take_dirty_chunks()
	var marks := g._halfway.duplicate(true)
	t.check(marks.size() == 1 and dirty.size() >= 3, "%s : à écrire, %d chunks" % [said, dirty.size()])
	# Ce que le disque peut contenir : une coupure après chaque geste.
	var kept := {} # ce qu'on y lit -> sa copie
	var k := 0
	SafeFile.retry_scale = 0.0
	while true:
		t._remove_dir(dir)
		_copy_dir(before, dir)
		server.world.edits.take_dirty_chunks()
		server.world.edits.mark_dirty(dirty)
		g._halfway = marks.duplicate(true)
		server.save.unwritten.clear()
		server.save._tired = false
		var n := [0]
		SafeFile.probe = func(_what: String, _path: String) -> Error:
			n[0] += 1
			return ERR_SKIP if n[0] > k else OK
		Engine.print_error_messages = false # « Sauvegarde impossible », à chaque fois
		write.call()
		Engine.print_error_messages = true
		SafeFile.probe = Callable()
		var s := WorldSave.new(t.TEST_WORLD)
		if s.load_from_disk() != OK:
			t.check(false, "%s, coupé après %d gestes : monde illisible" % [said, k])
			break
		var read := str([s.felled.get(key), Felling.read(server.world.shape, s.load_chunk_edits(), tree).cells().size()])
		if not kept.has(read):
			kept[read] = "%s%d" % [cut, kept.size()]
			t._remove_dir(kept[read])
			_copy_dir(dir, kept[read])
		if n[0] <= k:
			t.check((s.felled.get(key) == [1, tom.key]) if falls else not s.felled.has(key), "%s, écrit jusqu'au bout : plus une marque (%s)" % [said, s.felled.get(key)])
			break
		k += 1
	SafeFile.retry_scale = slow
	trees._close(server)
	t.check(k >= 10 and kept.size() >= 4, "%s : %d gestes, %d façons d'être coupé" % [said, k, kept.size()])
	# Rouvert pour de vrai, chaque fois.
	for read: String in kept:
		t._remove_dir(dir)
		_copy_dir(kept[read], dir)
		t._remove_dir(kept[read])
		var s: GameServer = t._start_server_only()
		trees._log = t._give_stub_game(s)
		var saved := s.grove_keeper.to_save()
		var whole := _read(s, tree).is_whole()
		t.check(whole and saved.is_empty() or _is_stump(s, tree) and saved == {key: [1, tom.key]}, "%s, coupé à %s : rouvert, il est entier, ou en souche avec son jour (%d blocs, %s)" % [said, read, _read(s, tree).cells().size(), saved])
		s.players[5] = tom
		_step_back(tom, tree, 9.0)
		_on_day(s, 9)
		s.grove_keeper.tick()
		t.check(_read(s, tree).is_whole(), "%s, coupé à %s : le jour venu, il est là" % [said, read])
		trees._close(s)
		var w := WorldSave.new(t.TEST_WORLD)
		t.check(w.load_from_disk() == OK and w.felled.is_empty() and Felling.read(WorldShape.new(t.TEST_SEED), w.load_chunk_edits(), tree).is_whole(), "%s, coupé à %s : et tout est écrit" % [said, read])
	t._remove_dir(before)


## Un arbre abattu, une base fondée, et le disque refuse world.json, ou les blocs : la base est
## enregistrée si son totem l'est, jamais sans lui, et la sauvegarde suivante remet tout.
func _test_base_refused() -> void:
	var slow := SafeFile.retry_scale
	for refused: String in ["world.json", WorldSave.CHUNKS]:
		var all := _open_felled(1, 1)
		var server: GameServer = all[0]
		server.save_all()
		_fell(server, trees.trees(server.world.shape, 2)[1], all[2][0])
		var totem := Vector3i(0, 200, 0)
		server.world.apply_block_change(totem, Blocks.TOTEM)
		server.bases.create(all[2][0], totem)
		SafeFile.retry_scale = 0.0
		SafeFile.probe = func(_what: String, path: String) -> Error: return ERR_FILE_CANT_WRITE if path.contains("/" + refused) else OK
		Engine.print_error_messages = false
		server._store_bases_now()
		Engine.print_error_messages = true
		SafeFile.probe = Callable()
		SafeFile.retry_scale = slow
		var kept := func() -> Array:
			var s := WorldSave.new(t.TEST_WORLD)
			s.load_from_disk()
			var bases: Variant = s.load_bases()
			return [s.load_chunk_edits().get_block(totem) == Blocks.TOTEM, bases is Dictionary and (bases["bases"] as Array).size() == 1, s.felled.size()]
		var blocks := refused == "world.json"
		t.check(kept.call().slice(0, 2) == [blocks, blocks], "%s refusé : le totem et sa base, ou ni l'un ni l'autre (%s)" % [refused, kept.call()])
		t.check(server.save_all() == OK and kept.call() == [true, true, 2], "%s refusé, puis la sauvegarde suivante : tout y est (%s)" % [refused, kept.call()])
		trees._close(server)
		t._cleanup_test_world()


func _test_left_there() -> void:
	var all := _open_felled(2, 4)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var lea: ServerPlayer = all[2][1]
	var world := server.world
	var foot := Vector3(trees_foot(tree))
	for at: Vector3 in [Vector3(0.5, 1.0, 0.5), Vector3(0.3, 1.4, 0.6)]:
		lea.position = foot + at
		server.players[6] = lea
		server.grove_keeper.tick()
		t.check(_is_stump(server, tree), "Léa sur la souche : elle attend")
		server.save.store_player(lea.key, lea.to_dict())
		server.players.erase(6)
		t.check(server.new_player(6, "", "Léa", {}).position.is_equal_approx(lea.position), "revenue avant l'arbre : là où elle était")
		server.grove_keeper.tick()
		t.check(_read(server, tree).is_whole(), "elle est partie : l'arbre revient")
		var back := server.new_player(6, "", "Léa", {})
		var cell := Vector3i(back.position.floor())
		t.check(Standing.holds(cell, world.get_block) and Vector2(cell.x - tree.x, cell.z - tree.y).length() <= 3.0, "elle revient : debout à côté du tronc, pas dedans (%s)" % (back.position - foot))
		_fell(server, tree, all[2][0], 4)
	# Ailleurs, dans l'air d'un arbre entier ou contre lui : personne n'est déplacé.
	trees._regrow(server, tree)
	for at: Vector3 in [Vector3(1.5, 0.0, 0.5), Vector3(6.5, 0.0, 0.5), Vector3(0.5, tree.w - tree.z + 1.0, 0.5)]:
		lea.position = foot + at
		server.save.store_player(lea.key, lea.to_dict())
		t.check(server.new_player(6, "", "Léa", {}).position.is_equal_approx(lea.position), "en %s : elle y reste" % at)
	trees._close(server)
	t._cleanup_test_world()


func _test_late() -> void:
	var all := _open_felled(2, 4)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var lea: ServerPlayer = all[2][1]
	var foot := trees_foot(tree)
	var top: Vector3i = trees.log_at(tree, tree.w - tree.z - 1)
	var now := [10000]
	server.grove_keeper.clock = func() -> int: return now[0]
	t.set_multiplayer(trees._log, server.get_path())
	var strike := func() -> void:
		trees._log.sender = 6
		server.request_break(foot, lea.position)
	server.grove_keeper.tick()
	t.check(_read(server, tree).is_whole(), "l'arbre revient")
	trees._log.take()
	strike.call() # elle visait la souche
	var sent: Array = trees._log.take()
	t.check(_read(server, tree).is_whole() and lea.inventory.is_empty(), "un coup parti vers la souche ne l'entame pas")
	t.check(t.RpcLog.of(sent, "receive_block_change") == [[6, foot, Blocks.LOG], [6, top, Blocks.LOG]] and t.RpcLog.of(sent, "receive_message").is_empty(), "le pied, et le rondin qu'elle a pu croire pris, lui reviennent, sans un mot (%s)" % [sent])
	now[0] += GroveKeeper.LATE_STRIKE
	strike.call()
	t.check(lea.inventory.get_count(Blocks.LOG) == 1 and _read(server, tree).stands(), "un instant après, il se coupe comme un autre")
	t.set_multiplayer(null, server.get_path())
	trees._close(server)
	t._cleanup_test_world()


## Ce qu'on a posé contre la souche, sans prendre sa place : l'arbre revient, et y reste aussi.
## La pierre de passage d'à côté mène toujours quelque part.
func _test_beside() -> void:
	var all := _open_felled(1, 4)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var world := server.world
	var foot := trees_foot(tree)
	var totem := Vector3i(tree.x + 6, tree.z, tree.y)
	server.bases.create(tom, totem)
	_step_back(tom, tree, 9.0)
	var side := Vector3i.ZERO # un côté de plain-pied
	for d: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD]:
		if world.get_block(foot + d) == Blocks.AIR and Blocks.is_solid(world.get_block(foot + d + Vector3i.DOWN)):
			side = d
			break
	t.check(side != Vector3i.ZERO, "un côté libre")
	var stone := foot + side
	world.apply_block_change(stone, Blocks.PASSAGE_STONE)
	var arrival := func() -> Variant:
		return Passages.arrival(stone, totem, world.get_block, func(_c: Vector3i) -> bool: return true, func(_c: Vector3i) -> float: return 0.0)
	t.check(arrival.call() != null, "avant : on arrive à côté de la pierre")
	server.grove_keeper.tick()
	t.check(_read(server, tree).is_whole() and world.get_block(stone) == Blocks.PASSAGE_STONE, "l'arbre revient, la pierre reste")
	var place: Variant = arrival.call()
	t.check(place != null and Standing.holds(place, world.get_block), "et l'on arrive toujours, debout, le tronc contourné (%s)" % [place])
	trees._close(server)
	t._cleanup_test_world()


## Une bête là où revient le tronc : elle n'arrête rien, et s'écarte.
func _test_beast() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_beasts()
	trees._log = t._give_stub_game(server)
	var shape := server.world.shape
	var k := server.animal_keeper
	var spawn := HerdSites.spawn_column(server.spawn_point)
	var tree := Vector4i.ZERO
	for some: Vector4i in trees.trees(shape, 400, 400):
		var c := Vector2i(some.x, some.y)
		var level := true
		for x in range(-2, 3):
			for z in range(-2, 3):
				level = level and shape.surface_height(c.x + x, c.y + z) == some.z
		if level and HerdSites.chebyshev(c, spawn) > WS.ANIMAL_SPAWN_KEEP_OUT + 12 and k.accepts(Vector3i(c.x, some.z, c.y)):
			tree = some
			break
	t.check(tree.w != 0, "un arbre sur du plat, loin du départ")
	if tree.w != 0:
		var trunk := Vector2i(tree.x, tree.y)
		t._beast_player(server, 32, "Emil", Vector3(tree.x + 30.5, tree.z, tree.y + 0.5))
		server.grove_keeper.load_save(_clear_cut(server, [tree]))
		_on_day(server, 4)
		t._live(server, 0.1)
		var herd: AnimalKeeper.Herd = t._test_herd(server, t.DEER, trunk + Vector2i(2, 0), 1)
		var beast := herd.beasts[0]
		k._put(beast, trunk, tree.z + 1)
		server.grove_keeper.tick()
		t.check(_read(server, tree).is_whole(), "une bête sur la souche : l'arbre revient")
		t._live(server, 0.1)
		t.check(beast.column != trunk and t._beast_problem(server, beast).is_empty(), "elle s'est écartée du tronc (%s) %s" % [beast.column - trunk, t._beast_problem(server, beast)])
	trees._close(server)
	t._cleanup_test_world()


## Abattre, laisser repousser, recommencer : autant à chaque fois, jamais plus ; et rien ne
## s'accumule dans le monde. Le tour entier prend trois jours.
func _test_loop() -> void:
	var all := _open_felled()
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var bag := tom.inventory
	var n := tree.w - tree.z
	var gains := []
	for turn in 6:
		_on_day(server, 1 + 3 * (turn + 1))
		server.grove_keeper.tick()
		t.check(_read(server, tree).is_whole() and _edits_of(server, tree).is_empty(), "tour %d : entier, et rien à garder" % (turn + 1))
		var had := [bag.get_count(Blocks.LOG), bag.get_count(Blocks.LEAVES)]
		trees._stand(tom, tree)
		server.handle_break(5, trees.log_at(tree, 1))
		_step_back(tom, tree)
		gains.append([bag.get_count(Blocks.LOG) - had[0], bag.get_count(Blocks.LEAVES) - had[1]])
	var leaves := Felling.leaves_given(ForetView.blocs_de(server.world.shape, tree).size() - n)
	t.check(gains.all(func(g: Array) -> bool: return g == [n - 1, leaves]) and leaves <= 4, "chaque tour : %d rondins et %d feuillages (%s)" % [n - 1, leaves, gains])
	# Tricher avec ce qui repousse : reposer un rondin ou une feuille le fait attendre, et les
	# reprendre ne rend que ce qu'on a posé.
	_on_day(server, 40)
	var had := bag.get_count(Blocks.LOG)
	for i in 4:
		trees._stand(tom, tree)
		t.check(server.handle_place(5, trees.log_at(tree, 1), Blocks.LOG) == "", "un rondin sur la souche")
		server.grove_keeper.tick()
		t.check(server.handle_break(5, trees.log_at(tree, 1)) == "" and bag.get_count(Blocks.LOG) == had, "repris : le compte est le même")
	trees._close(server)
	t._cleanup_test_world()


func _test_journal() -> void:
	var all: Array = trees._open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var lea: ServerPlayer = all[2][1]
	var knows := func(p: ServerPlayer) -> bool: return p.journal.has(Journal.SAVOIR_FAIRE, Journal.STUMP)
	var told := func() -> Array:
		return t.RpcLog.of(trees._log.take(), "receive_journal_entry").filter(func(a: Array) -> bool: return a.has(Journal.STUMP)).map(func(a: Array) -> int: return a[0])
	for k in tree.w - tree.z - 2:
		server.handle_break(5, trees.log_at(tree, 1))
	t.check(not knows.call(tom) and told.call().is_empty(), "il entaille : pas encore")
	server.handle_break(5, trees.log_at(tree, 1))
	t.check(knows.call(tom) and told.call() == [5] and not knows.call(lea), "il l'abat : à son carnet, à lui seul")
	_fell(server, tree, tom, 1)
	t.check(told.call().is_empty(), "une seule fois")
	# Un arbre sans pied ne laisse pas de souche.
	trees._regrow(server, tree)
	server._set_block(trees_foot(tree), Blocks.AIR)
	trees._stand(lea, tree)
	t.check(server.handle_break(6, trees.log_at(tree, 1)) == "" and _read(server, tree).cells().is_empty() and not knows.call(lea), "sans souche : rien à apprendre")
	_fell(server, tree, tom, 1)
	trees._close(server)
	# Un monde où l'on a déjà abattu des arbres : on l'apprend au prochain, pas en ouvrant.
	server = t._start_server_only()
	trees._log = t._give_stub_game(server)
	var back := ServerPlayer.new(5, "Tom", "")
	server.players[5] = back
	server.journal_keeper.player_joined(back)
	t.check(server.grove_keeper.to_save().size() == 1 and server.grove_keeper.to_save().values()[0][1] == back.key and not knows.call(back), "un monde d'avant, avec sa souche à lui : son carnet ne dit rien qu'il n'ait fait")
	trees._close(server)
	t._cleanup_test_world()


# --- Les couronnes suspendues ----------------------------------------------------------------

## Le tronc pris bloc par bloc, comme on le faisait avant ; `stump` : sauf son pied.
func _hang(server: GameServer, tree: Vector4i, stump: bool) -> void:
	trees._regrow(server, tree)
	server.grove_keeper.load_save({})
	for i in range(1 if stump else 0, tree.w - tree.z):
		server.world.apply_block_change(trees.log_at(tree, i), Blocks.AIR)
	trees._log.take()


## Passages jusqu'à ce que la couronne de `tree` soit partie, `most` au plus.
func _until_down(server: GameServer, tree: Vector4i, most := 14) -> int:
	for i in most:
		server.grove_keeper.tick()
		if _read(server, tree).leaves.is_empty():
			return i + 1
	return -1


func _test_crown() -> void:
	var all: Array = trees._open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var lea: ServerPlayer = all[2][1]
	var g := server.grove_keeper
	var foot := trees_foot(tree)
	var cell := Entames.cellule_de(tree)
	lea.position = Vector3(foot) + Vector3(300, 0, 300)
	_on_day(server, 2)
	for stump: bool in [true, false]:
		_hang(server, tree, stump)
		_step_back(tom, tree, WS.GROVE_WAKE + 6.0)
		t.check(_until_down(server, tree, 20) == -1 and trees._log.take().is_empty(), "personne à moins de %d blocs : elle reste" % WS.GROVE_WAKE)
		_step_back(tom, tree, WS.GROVE_WAKE - 1.0)
		var passes := _until_down(server, tree)
		var sent: Array = trees._log.take()
		var fell: Array = t.RpcLog.of(sent, "receive_tree_fell")
		t.check(passes > 0 and _read(server, tree).cells() == ([foot] if stump else []), "Tom passe : elle se couche (%d passages)" % passes)
		t.check(fell.size() == 2 and fell[0][0] == 5 and fell[1][0] == 6 and fell[0][1][3] == 0 and fell[0][1][6] == (2 if stump else 0), "dit à chacun, comme une chute, abattu par personne (%s)" % [fell])
		var way: int = fell[0][1][2] if not fell.is_empty() else 0
		t.check(way == -1 or cos(TAU * way / Felling.WAYS) < 0.01, "jamais du côté de Tom (%d)" % way)
		t.check(tom.inventory.is_empty() and lea.inventory.is_empty() and t.RpcLog.of(sent, "receive_inventory").is_empty(), "personne n'y gagne rien")
		t.check(not tom.journal.has(Journal.SAVOIR_FAIRE, Journal.STUMP), "et le carnet n'en dit rien")
		t.check(g.to_save() == ({GroveKeeper._key_of(cell): [2, tom.key]} if stump else {}), "sa souche est là : il repoussera ; sinon, non (%s)" % [g.to_save()])
	_hang(server, tree, true)
	_until_down(server, tree)
	_on_day(server, 5)
	g.tick()
	t.check(_read(server, tree).is_whole(), "trois jours plus tard, il est là")
	# Un bout de tronc resté dedans s'en va avec elle.
	trees._regrow(server, tree)
	g.load_save({})
	server.world.apply_block_change(trees.log_at(tree, 1), Blocks.AIR)
	server.world.apply_block_change(trees.log_at(tree, 2), Blocks.AIR)
	t.check(_until_down(server, tree) > 0 and _is_stump(server, tree) and tom.inventory.is_empty(), "un bout de tronc resté dans la couronne s'en va avec elle")
	# Deux couronnes : l'une après l'autre.
	g._rest = 0.0
	var pair: Array[Vector4i] = []
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			var o := WorldFeatures.tree_cell(server.world.shape, cell.x + dx, cell.y + dz)
			if o.w != 0 and pair.size() < 3 and server.waystone_keeper.build_refusal(trees_foot(o)) == "":
				pair.append(o)
	for o in pair:
		_hang(server, o, false)
	_step_back(tom, pair[0], 9.0)
	trees._log.take()
	var at := []
	for i in 30:
		g.tick()
		if not t.RpcLog.of(trees._log.take(), "receive_tree_fell").is_empty():
			at.append(i)
	t.check(pair.size() == 3 and at.size() == 3, "trois couronnes, trois chutes (%s)" % [at])
	t.check(at.size() < 3 or at[1] - at[0] >= WS.GROVE_FALL_EVERY and at[2] - at[1] >= WS.GROVE_FALL_EVERY, "une toutes les %d secondes au plus (%s)" % [WS.GROVE_FALL_EVERY, at])
	trees._close(server)
	t._cleanup_test_world()


func _test_crown_kept() -> void:
	var all: Array = trees._open(2)
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var lea: ServerPlayer = all[2][1]
	var world := server.world
	var g := server.grove_keeper
	var foot := trees_foot(tree)
	_step_back(tom, tree, 10.0)
	_step_back(lea, tree, 300.0)
	var stays := func(said: String, undo: Callable) -> void:
		var before := _edits_of(server, tree)
		t.check(_until_down(server, tree, 16) == -1 and _edits_of(server, tree) == before and trees._log.take().is_empty(), "%s : pas une feuille ne bouge" % said)
		undo.call()
		t.check(_until_down(server, tree) > 0, "%s, puis plus : elle se couche" % said)
		_hang(server, tree, false)
	_hang(server, tree, false)
	for p: ServerPlayer in [tom, lea]: # chez soi comme chez un autre
		var base := server.bases.create(p, Vector3i(tree.x + 2 + WS.BASE_ZONE_HALF, tree.z, tree.y))
		stays.call("dans une base de %s" % p.nickname, func() -> void: server.bases.remove(base.id))
	server._bases_unreadable = true
	stays.call("des bases qu'on ne sait pas lire", func() -> void: server._bases_unreadable = false)
	var stone := Waystones.Stone.new()
	stone.key = "waystone:essai_couronne"
	stone.pos = Vector3i(tree.x + 3, tree.w - 2, tree.y)
	server.waystone_keeper.state.stones[stone.key] = stone
	stays.call("la zone d'une pierre", func() -> void: server.waystone_keeper.state.stones.erase(stone.key))
	var chunk := ChunkEdits.chunk_of(foot + UP * 2)
	world.edits.lock_chunk(chunk)
	stays.call("un chunk qu'on ne sait pas lire", func() -> void: world.edits._locked.erase(chunk))
	# Ce qu'elle porte, ce qu'elle abrite.
	var under := Vector3i(tree.x + 1, world.shape.surface_height(tree.x + 1, tree.y), tree.y)
	var leaf := foot + Vector3i(1, tree.w - tree.z - WS.TREE_CROWN_DROP - 1, 0)
	var rim: Array = _read(server, tree).leaves.filter(func(p: Vector3i) -> bool: return p.x == tree.x + WS.TREE_CROWN_RADIUS and p.z == tree.y)
	for put: Array in [[leaf, Blocks.LANTERN, "une lanterne pendue"], [rim[0] + Vector3i.RIGHT, Blocks.LANTERN, "une lanterne au bord, hors de ses colonnes"], [Vector3i(tree.x, tree.w + 1, tree.y), Blocks.PLANKS, "une planche sur sa cime"],
			[under, Blocks.WORKBENCH, "un banc dessous"], [foot, Blocks.CAMPFIRE, "un feu à la place du pied"],
			[under + Vector3i.DOWN, Blocks.STONE, "un chemin de pierre dessous"], [Vector3i(tree.x + 3, under.y, tree.y), Blocks.PLANKS, "un banc à trois blocs du tronc"],
			[foot + Vector3i.DOWN * 5, Blocks.LANTERN, "une lanterne dans une pièce creusée sous elle"]]:
		world.apply_block_change(put[0], put[1])
		var was := world.shape.block_at(put[0].x, put[0].y, put[0].z)
		stays.call(put[2], func() -> void: world.apply_block_change(put[0], Blocks.AIR if was in [Blocks.LOG, Blocks.LEAVES] else was))
	# Quelqu'un dessous, ou dessus : elle ne se dérobe pas sous ses pieds.
	for at: Vector3 in [Vector3(1.5, 0, 0.5), Vector3(0.5, tree.w - tree.z + 1, 0.5)]:
		lea.position = Vector3(foot) + at
		stays.call("Léa en %s" % at, func() -> void: _step_back(lea, tree, 300.0))
	# Pas une couronne suspendue : un arbre entier, un arbre qu'on entaille, une souche où l'on a
	# reposé des feuilles, quelques feuilles à leur place d'origine.
	trees._regrow(server, tree)
	t.check(_until_down(server, tree, 16) == -1 and _read(server, tree).is_whole(), "un arbre entier")
	world.apply_block_change(trees.log_at(tree, tree.w - tree.z - 1), Blocks.AIR)
	t.check(_until_down(server, tree, 16) == -1 and _read(server, tree).stands(), "un arbre entaillé")
	var leaves := Felling.read(world.shape, ChunkEdits.new(), tree).leaves
	_fell(server, tree, tom, 2)
	_step_back(tom, tree, 10.0)
	for p in leaves:
		world.apply_block_change(p, Blocks.LEAVES)
	t.check(_until_down(server, tree, 16) == -1 and _read(server, tree).leaves.size() == leaves.size(), "un arbre déjà tombé, dont on a reposé les feuilles : il attend, et elles restent")
	_hang(server, tree, false)
	for p in leaves.slice(0, leaves.size() / 2 + 1):
		world.apply_block_change(p, Blocks.AIR)
	t.check(_until_down(server, tree, 16) == -1, "la moitié des feuilles seulement : on ne sait pas qui les a mises là, elles restent")
	trees._close(server)
	t._cleanup_test_world()


# --- Ce que ça coûte ---------------------------------------------------------------------

## Un passage par seconde, sur le fil principal, chez l'hôte : rien à faire (la pousse
## n'est pas mûre), le jour où elles mûrissent toutes, puis toutes à attendre.
func _test_cost() -> void:
	var all: Array = trees._open()
	var server: GameServer = all[0]
	var tree: Vector4i = all[1]
	var tom: ServerPlayer = all[2][0]
	var g := server.grove_keeper
	_step_back(tom, tree, 6.0) # en forêt
	var list: Array = trees.trees(server.world.shape, 2000, 2000)
	t.check(list.size() == 2000, "deux mille arbres (%d)" % list.size())
	var timed := func(passes: int) -> Array: # [au milieu, au pire], en ms
		var all_ms: Array[float] = []
		for i in passes:
			var from := Time.get_ticks_usec()
			g.tick()
			all_ms.append((Time.get_ticks_usec() - from) / 1000.0)
		all_ms.sort()
		return [all_ms[all_ms.size() / 2], all_ms[-1]]
	timed.call(20) # à blanc : les premiers passages coûtent plus que les autres
	for n: int in [0, 100, 2000]:
		_on_day(server, 3)
		g.load_save(_clear_cut(server, list.slice(0, n)))
		timed.call(20)
		var idle: Array = timed.call(200)
		if idle[0] >= 0.1: # un ordinateur occupé ailleurs ment : une seconde mesure avant d'en juger
			idle = timed.call(200)
		_on_day(server, 4)
		for c: Vector2i in g._felled: # toutes retenues : aucune ne revient, on les relit sans fin
			server.world.edits.set_block(trees.log_at(WorldFeatures.tree_cell(server.world.shape, c.x, c.y), 1), Blocks.PLANKS, Blocks.LOG)
		# Ce passage-là n'arrive qu'une fois par jour. Mesuré une seule fois, il varie du simple au
		# triple d'un lancement à l'autre (1,5 à 4,2 ms, même programme) : on le refait cinq fois,
		# du même départ. Le premier, à froid, est le plus cher, et c'est celui du jeu : jugé à part.
		var once: Array[float] = []
		for k in 5:
			g._ripe.clear()
			g._oldest = 1
			once.append(timed.call(1)[0])
			t.check(g._ripe.size() == n, "toutes mûrissent à ce passage (%d)" % g._ripe.size())
		once.sort()
		var ripe := [once[2], once[4]]
		var held: Array = timed.call(100)
		if held[0] >= 4.0:
			held = timed.call(100)
		print("  un passage, %d souches : rien à faire %.3f ms (%.3f au pire) ; le jour où toutes mûrissent %.3f (%.3f au pire) ; toutes retenues %.3f (%.3f au pire)" % [n, idle[0], idle[1], ripe[0], ripe[1], held[0], held[1]])
		t.check(idle[0] < 0.1, "%d souches, rien à faire : moins d'un dixième de milliseconde (%.3f)" % [n, idle[0]])
		t.check(ripe[0] < 4.0 and held[0] < 4.0, "%d souches : jamais plus de quatre millisecondes (%.3f, %.3f)" % [n, ripe[0], held[0]])
		t.check(ripe[1] < 12.0, "%d souches, à froid : cela tient dans une image (%.3f)" % [n, ripe[1]])
	# L'arbre rendu, et la couronne qui se couche.
	g.load_save(_clear_cut(server, list.slice(0, 40)))
	for c: Vector2i in g._felled:
		server.world.edits.set_block(trees.log_at(WorldFeatures.tree_cell(server.world.shape, c.x, c.y), 1), Blocks.AIR, Blocks.LOG)
	var back: Array = timed.call(20)
	if back[0] >= 4.0:
		back = timed.call(15)
	print("  un arbre rendu : %.3f ms (%.3f au pire)" % back)
	t.check(back[0] < 4.0, "rendre un arbre tient dans quatre millisecondes (%.3f)" % back[0])
	trees._close(server)
	t._cleanup_test_world()
