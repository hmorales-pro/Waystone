extends RefCounted
## Tests de ce qu'un joueur sait et voit d'un arbre qui repousse (client/allure/repousses.gd),
## appelés par tests/run_tests.gd dont ils emploient les outils (`t`), avec les arbres d'essai
## de tests/tree_tests.gd (`trees`). La règle : tests/regrow_tests.gd. --only=repousse.

const NONE := Regrowth.Stage.NONE
const SHOOTS := Regrowth.Stage.SHOOTS
const YOUNG := Regrowth.Stage.YOUNG

var t: Object
var trees: Object


func _init(tests: Object) -> void:
	t = tests
	trees = load("res://tests/tree_tests.gd").new(tests)


func run() -> void:
	t._test_async("arbre qui repousse : ce qu'en sait un joueur, de la chute au retour", _test_known)
	t._test_async("arbre qui repousse : une souche prise, devinée puis dite", _test_taken)


func until(done: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - t0 < 30000:
		await t.process_frame


## Dans une vraie partie : l'arbre remis debout près du joueur, et sa cellule.
func _open() -> Array:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	var world: World = t._game.world
	var tree: Vector4i = trees.trees(world.shape)[0]
	player.set_physics_process(false)
	player.global_position = Vector3(tree.x + 2.5, tree.z + 1.0, tree.y + 0.5)
	await until(func() -> bool: return world.is_block_loaded(Vector3i(tree.x, tree.w, tree.y)))
	trees._regrow(t._game.server, tree)
	return [player, tree, Entames.cellule_de(tree)]


func _close(player: Player) -> void:
	player.set_physics_process(true)
	t._stop_game()
	t._cleanup_test_world()


func _test_known() -> void:
	var all: Array = await _open()
	var player: Player = all[0]
	var tree: Vector4i = all[1]
	var cell: Vector2i = all[2]
	var server: GameServer = t._game.server
	var shoots: Repousses = t._game.forest.repousses
	var sky: SkyController = t._game.sky
	var foot: Vector3i = trees.log_at(tree, 0)
	var today := DayCycle.day_number(server.world_time)
	t.check(shoots.aujourdhui == today and shoots.jour_de(cell) == 0 and shoots.etat(cell) == NONE, "à l'arrivée : le jour du monde, et aucune souche")
	var sp := server.get_player(WS.SERVER_PEER_ID)
	sp.position = player.global_position
	sp.inventory.add_item("waystone:axe")
	t.check(server.handle_break(WS.SERVER_PEER_ID, foot + Vector3i.UP) == "" and shoots.jour_de(cell) == today and shoots.etat(cell) == NONE, "il tombe : son jour est connu, la souche est seule")
	# Un jour, puis deux : le ciel avance, et ce qui repousse avec lui.
	for want: Array in [[1, SHOOTS], [2, YOUNG], [3, YOUNG]]:
		server.world_time = today - 1 + int(want[0]) + 0.4
		sky.sync_time(server.world_time)
		await t.process_frame
		await t.process_frame
		t.check(shoots.aujourdhui == today + int(want[0]) and shoots.etat(cell) == want[1], "%d jour(s) après : %s" % [want[0], Regrowth.Stage.keys()[shoots.etat(cell)]])
	# Quelque chose dans une de ses cases, puis plus rien.
	server._set_block(foot + Vector3i.UP * 2, Blocks.LANTERN)
	t.check(shoots.etat(cell) == SHOOTS, "une lanterne à sa place : il en reste aux tiges")
	server._set_block(foot + Vector3i.UP * 2, Blocks.AIR)
	t.check(shoots.etat(cell) == YOUNG, "ôtée : il reprend")
	# Qui arrive reçoit la même chose que lui.
	var info: Array = server.world_info_for(sp, [])["stumps"]
	shoots.souches([])
	t.check(shoots.jour_de(cell) == 0 and shoots.etat(cell) == NONE, "une liste vide : tout s'oublie")
	shoots.souches(bytes_to_var(var_to_bytes(info)))
	t.check(shoots.jour_de(cell) == today and shoots.etat(cell) == YOUNG, "relu à l'arrivée : au même point")
	for odd: Variant in [null, 3, "abîmé", [1, [2], [1, 2, "a"], {"a": 1}]]:
		shoots.souches(odd)
		t.check(shoots.jour_de(cell) == 0, "une liste d'une autre forme : rien (%s)" % [odd])
	shoots.souches(info)
	# Le retour, tel que le serveur le dira : ses blocs, puis le message.
	var back := Regrowth.missing(Felling.read(t._game.world.shape, t._game.world.edits, tree))
	for p: Vector3i in back:
		t._game.world.apply_block_change(p, back[p])
	t._game.receive_tree_back([cell.x, cell.y])
	t.check(shoots.jour_de(cell) == 0 and shoots.etat(cell) == NONE and Felling.read(t._game.world.shape, t._game.world.edits, tree).is_whole(), "revenu : entier, et plus rien n'y repousse")
	for odd: Array in [[], [1], [1 << 20, 1 << 20]]:
		t._game.receive_tree_back(odd)
	await until(func() -> bool: return t._game.forest.is_idle() and not t._game.forest.entames.a(cell))
	t.check(t._game.forest.is_idle() and not t._game.forest.entames.a(cell), "la forêt le reprend parmi les siens")
	_close(player)


## Chez un invité, un bloc s'en va avant la réponse : refusé, la souche revient, et repousse
## toujours ; pris pour de bon, un rondin reposé là n'est plus un arbre abattu.
func _test_taken() -> void:
	var all: Array = await _open()
	var player: Player = all[0]
	var tree: Vector4i = all[1]
	var cell: Vector2i = all[2]
	var world: World = t._game.world
	var forest: ForetView = t._game.forest
	var shoots := forest.repousses
	var foot: Vector3i = trees.log_at(tree, 0)
	t.check(forest.fait_foi, "en solo, un bloc changé l'est pour de bon")
	trees.take(world.shape, world.edits, Felling.read(world.shape, world.edits, tree).cells().filter(func(p: Vector3i) -> bool: return p != foot))
	forest.fait_foi = false
	shoots.nouveau_jour(5) # un monde neuf en est au premier : rien n'y est tombé la veille
	shoots.souche(cell, shoots.aujourdhui - 1)
	t.check(shoots.etat(cell) == SHOOTS, "des tiges")
	world.apply_block_change(foot, Blocks.AIR)
	t.check(shoots.etat(cell) == NONE and shoots.jour_de(cell) != 0, "devinée partie : cachée, son jour gardé")
	t._game.receive_block_change(foot, Blocks.LOG)
	t.check(shoots.etat(cell) == SHOOTS, "refusé : elle repousse toujours")
	world.apply_block_change(foot, Blocks.AIR)
	t._game.receive_block_change(foot, Blocks.AIR)
	t._game.receive_block_change(foot, Blocks.LOG)
	t.check(shoots.jour_de(cell) == 0 and shoots.etat(cell) == NONE, "prise, puis un rondin reposé là : rien n'y repousse")
	# Chez l'hôte, le changement suffit.
	forest.fait_foi = true
	shoots.souche(cell, shoots.aujourdhui - 1)
	t._game.server._set_block(foot, Blocks.AIR)
	t._game.server._set_block(foot, Blocks.LOG)
	t.check(shoots.jour_de(cell) == 0, "chez l'hôte aussi")
	shoots.souche(cell, shoots.aujourdhui - 1)
	shoots.souche(cell, 0)
	t.check(shoots.jour_de(cell) == 0, "retombé sans souche : son jour s'oublie")
	_close(player)
