extends RefCounted
## Tests de ce qu'un joueur sait et voit d'un arbre qui repousse (client/allure/repousses.gd),
## appelés par tests/run_tests.gd dont ils emploient les outils (`t`), avec les arbres d'essai
## de tests/tree_tests.gd (`trees`). La règle : tests/regrow_tests.gd. --only=repousse.

const NONE := Regrowth.Stage.NONE
const SHOOTS := Regrowth.Stage.SHOOTS
const YOUNG := Regrowth.Stage.YOUNG

## Un arbre rendu, chez l'hôte (ms, au milieu) : 4,5 sur une machine tranquille, 11 à 13 quand les filons
## relisaient tous leurs rochers à chacun de ses blocs. Deux essais à la fois ralentissent tout.
const COST_MAX := 8.0

const F := JeuneArbre.Forme
const PEINT := "res://client/allure/peint/allure.gd"

var t: Object
var trees: Object
var looks: Object # tests/tree_look_tests.gd : une forêt sans terrain


func _init(tests: Object) -> void:
	t = tests
	trees = load("res://tests/tree_tests.gd").new(tests)
	looks = load("res://tests/tree_look_tests.gd").new(tests)


func run() -> void:
	t._test_async("arbre qui repousse : ce qu'en sait un joueur, de la chute au retour", _test_known)
	t._test_async("arbre qui repousse : une souche prise, devinée puis dite", _test_taken)
	t._test("arbre qui repousse : un jeune arbre, pas un grand en petit", _test_shapes)
	t._test("arbre qui repousse : ses tiges, et ce qu'on a posé sur la souche", _test_shoots)
	t._test("arbre qui repousse : il finit exactement où il était", _test_growth)
	t._test_async("arbre qui repousse : il attend qu'on le voie pour grandir", _test_watched)
	t._test_async("arbre qui repousse : jamais deux dessins, jamais aucun", _test_one_drawing)
	t._test_async("arbre qui repousse : beaucoup de souches, peu de dessins", _test_many)
	t._test_async("arbre qui repousse : on vise la souche, et l'on sait ce qu'on prend", _test_aimed)
	t._test_async("arbre qui repousse : en cubes, la souche seule", _test_cubes)
	t._test_async("arbre qui repousse : ce que coûte son retour, chez l'hôte", _test_cost)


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
	# La nuit file : ce qui revient attendra le matin pour grandir.
	sky.pass_night(sky.time + 0.2)
	await t.process_frame
	await t.process_frame
	t.check(sky.is_night_passing() and shoots.rien_a_voir, "la nuit file, et la forêt le sait")
	sky.sync_time(sky._night_to + 0.1)
	await t.process_frame
	await t.process_frame
	t.check(not sky.is_night_passing() and not shoots.rien_a_voir, "elle a passé")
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


static func _height(m: ArbreMesh) -> float:
	var h := -INF
	for p in m.pos:
		h = maxf(h, p.y)
	return h


## Demi-largeur de la couronne, de l'axe à la feuille la plus loin.
static func _breadth(pos: PackedVector3Array, col: PackedColorArray) -> float:
	var r := 0.0
	for i in pos.size():
		if col[i].a > 0.5:
			r = maxf(r, Vector2(pos[i].x, pos[i].z).length())
	return r


## Largeur du bois à la hauteur `y`.
static func _girth(pos: PackedVector3Array, col: PackedColorArray, y: float) -> float:
	var lo := INF
	var hi := -INF
	for i in range(0, pos.size(), 3):
		for k in 3:
			var a := pos[i + k]
			var b := pos[i + (k + 1) % 3]
			if col[i].a < 0.5 and (a.y < y) != (b.y < y):
				var x := lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
				lo = minf(lo, x)
				hi = maxf(hi, x)
	return hi - lo


func _test_shapes() -> void:
	for allure: Allure in [Allure.new(), (load(PEINT) as GDScript).new()]:
		for key: int in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, ForetView.CLE_BUISSON]:
			var source: ArrayMesh = looks.source(allure, key, ForetView.PRES)
			if source == null:
				continue # cette allure n'a pas d'arbuste de paroi
			var full: Array = ArbreMesh.tableaux(source)
			var painted := allure.distance_arbre_horizon() > 0.0
			var pos: PackedVector3Array = full[Mesh.ARRAY_VERTEX]
			var top := 0.0
			for p in pos:
				top = maxf(top, p.y)
			var made: Array[ArbreMesh] = []
			for form: int in F.values():
				made.append(allure.jeune_arbre(key, form))
			var young := made[F.PRES]
			var name := "clé %d (%s)" % [key, "peinte" if painted else "de base"]
			t.check(absf(_height(young) / top - WS.GROVE_YOUNG_SIZE) < 0.05, "%s : %.2f de la hauteur du grand" % [name, _height(young) / top])
			t.check(young.pos.size() < (pos.size() if painted else 620 * 3) and made[F.LOIN].pos.size() < young.pos.size() and made[F.HORIZON].pos.size() <= made[F.LOIN].pos.size() \
				and made[F.OMBRE].pos.size() <= made[F.LOIN].pos.size(), "%s : léger, et de plus en plus au loin (%s)" % [name, made.map(func(m: ArbreMesh) -> int: return m.pos.size() / 3)])
			# Réduit, le grand donnerait 0.60 : le jeune est plus mince que cela.
			t.check(_breadth(young.pos, young.col) < _breadth(pos, full[Mesh.ARRAY_COLOR]) * 0.62, "%s : couronne étroite" % name)
			if key != ForetView.CLE_BUISSON: # le sien sort de la paroi, de travers
				var trunk := _girth(young.pos, young.col, 1.2) / _girth(pos, full[Mesh.ARRAY_COLOR], 1.2)
				t.check(trunk < 0.55, "%s : tronc mince (%.2f)" % [name, trunk])
			var shoots := made[F.TIGES]
			t.check(_height(shoots) < _height(young) * 0.65 and shoots.pos.size() / 3 < 420, "%s : des tiges basses, %d triangles" % [name, shoots.pos.size() / 3])
			var bad := 0
			for m in made:
				for p in m.pos:
					bad += int(not p.is_finite())
			t.check(bad == 0 and allure.jeune_arbre(key, F.TIGES).pos == shoots.pos, "%s : tout se dessine, et toujours pareil" % name)
	for kind: int in JeuneArbre.TIGES:
		t.check(JeuneArbre.TIGES[kind][0] in [3, 4], "essence %d : trois ou quatre tiges" % kind)


## Une planche, une lanterne, un rondin sur la souche : rien n'en sort au travers.
func _test_shoots() -> void:
	for allure: Allure in [Allure.new(), (load(PEINT) as GDScript).new()]:
		for key: int in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, ForetView.CLE_BUISSON]:
			var low := allure.jeune_arbre(key, F.RASES)
			var out := 0.0
			for p in low.pos:
				out = maxf(out, Vector2(p.x, p.z).length())
			# Un arbre se dessine jusqu'à 1.1 fois sa taille (ForetView.pose_de).
			t.check(_height(low) < 0.95 / 1.1 and _height(low) > 0.45 and (out < 0.95 or key == ForetView.CLE_BUISSON), "clé %d : elles restent sous le bloc du dessus (%.2f), près de la souche (%.2f)" % [key, _height(low), out])
			t.check(low.pos.size() <= allure.jeune_arbre(key, F.TIGES).pos.size(), "clé %d : pas plus lourdes" % key)
	var shape := WorldShape.new(t.TEST_SEED)
	var tree: Vector4i = trees.trees(shape)[0]
	var foot: Vector3i = trees.log_at(tree, 0)
	var bare := func() -> ChunkEdits:
		var edits := ChunkEdits.new()
		trees.take(shape, edits, Felling.read(shape, edits, tree).cells().filter(func(p: Vector3i) -> bool: return p != foot))
		return edits
	t.check(Repousses.tiges_de(bare.call(), tree) == F.TIGES, "rien de posé : les grandes")
	for put: Array in [[Vector3i(0, 1, 0), Blocks.PLANKS], [Vector3i(0, 1, 0), Blocks.LANTERN], [Vector3i(0, 1, 0), Blocks.LOG], [Vector3i(0, 2, 0), Blocks.LOG], [Vector3i(1, 1, 0), Blocks.PLANKS], [Vector3i(-1, 0, 1), Blocks.PLANKS]]:
		var edits: ChunkEdits = bare.call()
		var p: Vector3i = foot + put[0]
		edits.set_block(p, put[1], shape.block_at(p.x, p.y, p.z))
		t.check(Repousses.tiges_de(edits, tree) == F.RASES, "%s en %s : ras de la souche" % [Blocks.get_display_name(put[1]), put[0]])
	var far: ChunkEdits = bare.call()
	far.set_block(foot + Vector3i(2, 0, 0), Blocks.PLANKS, shape.block_at(foot.x + 2, foot.y, foot.z))
	t.check(Repousses.tiges_de(far, tree) == F.TIGES, "à deux blocs : les grandes")


## Largeur, à dix hauteurs, de ce que dessine `pos` : le plus loin de l'axe, à cette part de `top`.
static func _outline(pos: PackedVector3Array, top: float) -> Array[float]:
	var out: Array[float] = []
	out.resize(10)
	out.fill(0.0)
	for p in pos:
		var k := clampi(int(p.y / top * 10.0), 0, 9)
		out[k] = maxf(out[k], Vector2(p.x, p.z).length())
	return out


func _test_growth() -> void:
	# D'un bout à l'autre, sa silhouette ne maigrit jamais, quelle que soit l'essence.
	var paint: Allure = (load(PEINT) as GDScript).new()
	for key: int in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]:
		var pos: PackedVector3Array = ArbreMesh.tableaux(looks.source(paint, key, ForetView.PRES))[Mesh.ARRAY_VERTEX]
		var top := 0.0
		for p in pos:
			top = maxf(top, p.y)
		var big := _outline(pos, top)
		var small := _outline(paint.jeune_arbre(key, F.PRES).pos, top * WS.GROVE_YOUNG_SIZE)
		var widest := 0.0
		var thinner := 0.0
		for k in 41:
			var at := Repousses.en_pousse(Transform3D.IDENTITY, Repousses.DEPART_JEUNE, k / 40.0)
			var wide := 0.0
			for i in 10:
				wide = maxf(wide, maxf(big[i] * at[0].basis.x.x, small[i] * at[1].basis.x.x if k / 40.0 < Repousses.AVALE else 0.0))
			thinner = maxf(thinner, widest - wide)
			widest = maxf(widest, wide)
		t.check(thinner < 0.02 * widest, "clé %d : il ne maigrit pas avant de grossir (%.2f sur %.2f)" % [key, thinner, widest])
	var la := Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3(1.1, 0.9, 1.1)), Vector3(10.5, 64.2, -3.5))
	for from: Vector2 in [Repousses.DEPART_JEUNE, Repousses.DEPART_SOUCHE]:
		var last := Vector2.ZERO
		for k in 21:
			var at := Repousses.en_pousse(la, from, k / 20.0)
			var size := (la.basis.inverse() * at[0].basis).get_scale()
			t.check(size.y >= last.y and size.x >= last.x and at[0].origin == la.origin and size.is_finite(), "il ne rapetisse pas (%.2f, %.2f)" % [size.x, size.y])
			last = Vector2(size.x, size.y)
		t.check(Repousses.en_pousse(la, from, 1.0)[0] == la, "fini : au même endroit, à la même taille")
	var first := Repousses.en_pousse(la, Repousses.DEPART_JEUNE, 0.0)
	t.check(first[1].is_equal_approx(la), "au départ : le jeune arbre, tel qu'on le voyait")


## Dans une vraie partie : rendu dans le dos du joueur, ou derrière un mur, il attend ; dès qu'on le
## regarde, il grandit. Personne ne vient : il grandit quand même.
func _test_watched() -> void:
	var all: Array = await _open()
	var player: Player = all[0]
	var tree: Vector4i = all[1]
	var cell: Vector2i = all[2]
	var world: World = t._game.world
	var server: GameServer = t._game.server
	var forest: ForetView = t._game.forest
	var grown := forest.repousses
	server.grove_keeper.set_process(false)
	server.set_physics_process(false)
	var foot: Vector3i = trees.log_at(tree, 0)
	var heart := Vector3(foot) + Vector3(0.5, 3.0, 0.5)
	await until(func() -> bool: return forest.is_idle())
	# D'où l'on voit l'arbre sans rien entre, à huit blocs.
	var spot := Vector3.ZERO
	for k in 16:
		var at := heart + Vector3(cos(TAU * k / 16.0), 0.0, sin(TAU * k / 16.0)) * 8.0
		at.y = maxf(heart.y, world.shape.surface_height(floori(at.x), floori(at.z)) + 2.0)
		player.global_position = at - Vector3.UP * WS.PLAYER_EYE_HEIGHT
		_look(player, heart)
		await t.physics_frame
		await t.physics_frame
		if grown._se_voit(ForetView.pose_de(world.shape, forest.allure, tree, forest.buissons)[1]):
			spot = player.global_position
			break
	t.check(spot != Vector3.ZERO, "un endroit d'où on le voit")
	var ripen := func() -> void: # abattu il y a longtemps, son jeune arbre montré, puis rendu
		for p: Vector3i in Felling.read(world.shape, world.edits, tree).cells():
			if p != foot:
				world.apply_block_change(p, Blocks.AIR)
		server.world_time = 8.4
		t._game.sky.sync_time(server.world_time)
		grown.souche(cell, 5)
		await until(func() -> bool: return forest.is_idle() and grown.est_jeune(cell))
		_give_back(world, tree)
		t._game.receive_tree_back([cell.x, cell.y])
		await until(func() -> bool: return grown._pousses.has(cell))
	var waits := func(said: String) -> void:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 1500:
			await t.process_frame
		t.check(grown._pousses.has(cell) and grown._pousses[cell]["temps"] == 0.0 and grown._pousses[cell]["attend"] > 0.0, "%s : il attend" % said)
		t.check(grown._pousses.has(cell) and grown._pousses[cell]["jeune"].any(func(m: Node3D) -> bool: return m.visible), "%s : le jeune arbre est toujours là" % said)
	_look(player, spot * 2.0 - heart)
	await ripen.call()
	await waits.call("dans le dos")
	_look(player, heart)
	await until(func() -> bool: return grown._pousses.has(cell) and grown._pousses[cell]["temps"] > 0.0)
	t.check(grown._pousses.has(cell) and grown._pousses[cell]["temps"] > 0.0, "on se retourne : il grandit")
	await until(func() -> bool: return forest.is_idle())
	# Un mur entre les deux.
	var wall: Array[Vector3i] = []
	var toward := (heart - spot).normalized()
	var mid := spot + Vector3.UP * WS.PLAYER_EYE_HEIGHT + Vector3(toward.x, 0.0, toward.z).normalized() * 1.6
	for x in range(-2, 3):
		for y in range(-2, 4):
			for z in range(-2, 3):
				var p := Vector3i((mid + Vector3(x, y, z)).floor())
				var off := Vector3(p) + Vector3(0.5, 0.5, 0.5) - mid
				if absf(off.dot(Vector3(toward.x, 0.0, toward.z).normalized())) < 0.75 and world.get_block(p) == Blocks.AIR:
					wall.append(p)
					world.apply_block_change(p, Blocks.PLANKS)
	await t._relief_settled()
	for i in 10:
		await t.physics_frame
	await ripen.call()
	await waits.call("derrière un mur de %d planches" % wall.size())
	if grown._pousses.has(cell):
		grown._pousses[cell]["attend"] = Repousses.PATIENCE
	await until(func() -> bool: return not grown._pousses.has(cell))
	t.check(not grown._pousses.has(cell), "personne n'est venu voir : il grandit quand même")
	for p in wall:
		world.apply_block_change(p, Blocks.AIR)
	await until(func() -> bool: return forest.is_idle())
	# Sa région s'en va pendant qu'il attend : plus rien n'en reste.
	_look(player, spot * 2.0 - heart)
	await ripen.call()
	grown.region_oubliee(ForetView._region_de(cell))
	t.check(not grown.tient(cell) and grown._poses.is_empty() and grown._veut.is_empty(), "sa région oubliée : rien n'en reste")
	await t.process_frame
	t.check(grown.get_children().all(func(n: Node) -> bool: return not str(n.name).begins_with("Pousse")), "pas même un dessin")
	forest._dirty[ForetView._region_de(cell)] = true
	await until(func() -> bool: return forest.is_idle())
	server.set_physics_process(true)
	_close(player)


static func _look(player: Player, at: Vector3) -> void:
	var to := at - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


## Ce qui dessine l'arbre de la cellule en ce moment, tiges à part.
func _drawn(forest: ForetView, tree: Vector4i) -> Array[String]:
	var out: Array[String] = []
	var cell := Entames.cellule_de(tree)
	var key := ForetView._region_de(cell)
	var cuts := forest.entames
	if forest._regions.has(key):
		var from: Vector3 = (forest._regions[key] as Node3D).position
		for m: Node in (forest._regions[key] as Node).get_children():
			var buf: PackedFloat32Array = m.get_meta(ForetView.TAMPON, PackedFloat32Array())
			for i in range(0, buf.size(), SurfaceProps.FLOATS_PER_INSTANCE):
				if absf(buf[i + 3] + from.x - tree.x - 0.5) < 0.01 and absf(buf[i + 11] + from.z - tree.y - 0.5) < 0.01 and buf[i + 5] != 0.0 and not "région" in out:
					out.append("région")
	if cuts._rangees.has(key) and (cuts._rangees[key]["plages"] as Dictionary).has(cell):
		out.append("souche")
	if cuts._arbres.has(cell) and (cuts._arbres[cell]["node"] as Node3D).visible and not (cuts._arbres[cell]["node"] as Node).is_queued_for_deletion():
		out.append("souche" if Entames.est_souche(cuts._arbres[cell]["f"]) else "entier")
	var grown := forest.repousses
	for lot: int in grown._lots:
		if cell in grown._lots[lot][1] and lot % Repousses.FORMES in [F.PRES, F.LOIN, F.HORIZON]:
			t.check((grown._lots[lot][0] as MultiMeshInstance3D).visible, "son dessin se voit")
			out.append("jeune")
	if grown._pousses.has(cell):
		out.append("pousse")
	return out


## Suit l'arbre image par image jusqu'à `done` : à chacune, un dessin et un seul. Rend la
## suite de ce qui l'a montré.
func _follow(forest: ForetView, tree: Vector4i, done: Callable, what: String) -> Array[String]:
	var seen: Array[String] = []
	var wrong := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000:
		await t.process_frame
		var now := _drawn(forest, tree)
		if now.size() != 1:
			wrong[str(now)] = int(wrong.get(str(now), 0)) + 1
		elif seen.is_empty() or seen.back() != now[0]:
			seen.append(now[0])
		if done.call():
			break
	t.check(wrong.is_empty() and done.call(), "%s : un dessin et un seul à chaque image (%s%s)" % [what, " > ".join(seen), "" if wrong.is_empty() else " ; " + str(wrong)])
	return seen


func _test_one_drawing() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree: Vector4i = trees.trees(shape)[0]
	var all: Array = await looks._wood(tree, shape)
	var world: World = all[0]
	var forest: ForetView = all[1]
	var me: Node3D = all[2]
	var grown := forest.repousses
	var cell := Entames.cellule_de(tree)
	var key := ForetView._region_de(cell)
	var foot: Vector3i = trees.log_at(tree, 0)
	var idle := func() -> bool: return forest.is_idle()
	var with := func(form: int) -> bool: return grown._lots.keys().any(func(n: int) -> bool: return n % Repousses.FORMES == form and cell in grown._lots[n][1])
	var shoots := func() -> bool: return with.call(F.TIGES) or with.call(F.RASES)
	for p: Vector3i in Felling.read(shape, world.edits, tree).cells():
		if p != foot:
			world.apply_block_change(p, Blocks.AIR)
	await until(idle)
	grown.nouveau_jour(10)
	grown.souche(cell, 10)
	await _follow(forest, tree, idle, "le jour même")
	t.check(_drawn(forest, tree) == ["souche"] and not shoots.call(), "le jour même : la souche")
	grown.nouveau_jour(11)
	await _follow(forest, tree, idle, "un jour")
	await t.process_frame
	t.check(_drawn(forest, tree) == ["souche"] and shoots.call(), "le lendemain : ses tiges, avec elle")
	grown.nouveau_jour(12)
	var seen: Array[String] = await _follow(forest, tree, func() -> bool: return forest.is_idle() and grown.est_jeune(cell), "deux jours")
	t.check(seen == ["souche", "jeune"] and not shoots.call(), "puis le jeune arbre, à sa place")
	# Rien ne se refait tant que rien ne bouge.
	var before := [grown.ecrits, forest.montrees]
	for i in 30:
		await t.process_frame
	t.check([grown.ecrits, forest.montrees] == before, "trente images : rien de réécrit")
	# Sa région refaite, le Passeur qui s'éloigne et revient.
	var region: int = forest._regions[key].get_instance_id()
	forest._dirty[key] = true
	seen = await _follow(forest, tree, func() -> bool: return forest._regions[key].get_instance_id() != region and forest.is_idle(), "région refaite")
	t.check(seen == ["jeune"], "région refaite : toujours lui")
	var here := me.global_position
	for d: float in [30.0, 60.0, 0.0]:
		me.global_position = here + Vector3(d, 0.0, 0.0)
		await _follow(forest, tree, idle, "à %d blocs" % int(d + 3.0))
	# Quelque chose à sa place : il attend, en tiges, et reprend dès qu'on l'ôte.
	var spot: Vector3i = trees.log_at(tree, 2)
	world.apply_block_change(spot, Blocks.LANTERN)
	seen = await _follow(forest, tree, func() -> bool: return forest.is_idle() and not grown.est_jeune(cell), "une lanterne à sa place")
	t.check(seen.back() == "souche" and shoots.call(), "une lanterne à sa place : la souche et ses tiges")
	world.apply_block_change(spot, Blocks.AIR)
	await _follow(forest, tree, func() -> bool: return forest.is_idle() and grown.est_jeune(cell), "ôtée")
	# Un rondin reposé sur la souche : c'est lui que l'on voit, jamais à travers un jeune arbre.
	var log: Vector3i = trees.log_at(tree, 1)
	world.apply_block_change(log, Blocks.LOG)
	seen = await _follow(forest, tree, func() -> bool: return forest.is_idle() and not grown.est_jeune(cell), "un rondin sur la souche")
	t.check(seen.back() == "entier" and with.call(F.RASES) and not with.call(F.TIGES), "un rondin sur la souche : le voilà, et des tiges dessous (%s)" % " > ".join(seen))
	world.apply_block_change(log, Blocks.AIR)
	await _follow(forest, tree, func() -> bool: return forest.is_idle() and grown.est_jeune(cell), "le rondin ôté")
	# Ses blocs rendus, puis le message, dans la même image : il grandit, puis rentre chez lui.
	# Rendu pendant que la nuit file, il attend le matin, tel qu'on le voyait.
	_give_back(world, tree)
	grown.rien_a_voir = true
	grown.revenir(cell)
	seen = await _follow(forest, tree, func() -> bool: return grown._pousses.has(cell), "rendu")
	var t0 := Time.get_ticks_msec()
	await _follow(forest, tree, func() -> bool: return Time.get_ticks_msec() - t0 > WS.GROVE_GROW_SECONDS * 1500.0, "la nuit file")
	t.check(grown._pousses.has(cell) and grown._pousses[cell]["temps"] == 0.0, "la nuit file : il n'a pas encore grandi")
	var shown := func(part: String) -> Array: return grown._pousses[cell][part].map(func(m: Node3D) -> bool: return m.visible)
	t.check(not true in shown.call("grand") and not false in shown.call("jeune"), "et c'est toujours le jeune arbre que l'on voit")
	grown.rien_a_voir = false
	forest._dirty[key] = true # sa région refaite pendant qu'il grandit
	seen = await _follow(forest, tree, func() -> bool: return idle.call() and _drawn(forest, tree) == ["région"], "il grandit")
	t.check(seen.front() == "pousse" and seen.back() == "région", "il grandit, puis sa région le reprend")
	t.check(forest._entier(cell).size() >= 4 and grown.cellules().is_empty() and grown._poses.is_empty() and not forest.entames.a(cell) and not shoots.call(), "plus rien n'en reste")
	# De la souche seule (une longue absence), frappé en pleine pousse.
	for p: Vector3i in Felling.read(shape, world.edits, tree).cells():
		if p != foot:
			world.apply_block_change(p, Blocks.AIR)
	grown.souche(cell, 10)
	await until(func() -> bool: return forest.is_idle() and grown.est_jeune(cell))
	_give_back(world, tree)
	grown.revenir(cell)
	await _follow(forest, tree, func() -> bool: return grown._pousses.has(cell), "rendu de nouveau")
	forest.frapper(cell, 3)
	t.check(_drawn(forest, tree) == ["entier"], "on le frappe : le vrai, tout de suite (%s)" % [_drawn(forest, tree)])
	world.apply_block_change(trees.log_at(tree, tree.w - tree.z - 1), Blocks.AIR)
	await _follow(forest, tree, idle, "frappé")
	t.check(_drawn(forest, tree) == ["entier"] and grown.cellules().is_empty(), "et il s'entaille")
	# Remis debout bloc par bloc pendant que sa région se refait : elle le montre, sans souche
	# dedans, et abattu de nouveau il ne reste que sa souche.
	for p: Vector3i in Felling.read(shape, world.edits, tree).cells():
		if p != foot:
			world.apply_block_change(p, Blocks.AIR)
	await until(func() -> bool: return forest.is_idle() and forest.entames._montrees.has(cell))
	for early: bool in [false, true]:
		if early:
			forest._dirty[key] = true
		_give_back(world, tree)
		if not early:
			forest._dirty[key] = true
		await until(func() -> bool: return idle.call() and _drawn(forest, tree) == ["région"])
		t.check(_drawn(forest, tree) == ["région"], "remis debout : sa région seule (%s)" % [_drawn(forest, tree)])
		for p: Vector3i in Felling.read(shape, world.edits, tree).cells():
			if p != foot:
				world.apply_block_change(p, Blocks.AIR)
		await until(func() -> bool: return idle.call() and forest.entames._montrees.has(cell))
		t.check(_drawn(forest, tree) == ["souche"], "abattu de nouveau : sa souche seule (%s)" % [_drawn(forest, tree)])
	_give_back(world, tree)
	await until(idle)
	# De loin, il est là, sans grandir.
	for p: Vector3i in Felling.read(shape, world.edits, tree).cells():
		if p != foot:
			world.apply_block_change(p, Blocks.AIR)
	grown.souche(cell, 10)
	me.global_position = here + Vector3(WS.GROVE_GROW_NEAR + 5.0, 0.0, 0.0)
	await until(func() -> bool: return forest.is_idle() and grown.est_jeune(cell))
	_give_back(world, tree)
	grown.revenir(cell)
	seen = await _follow(forest, tree, func() -> bool: return idle.call() and _drawn(forest, tree) == ["région"], "de loin")
	t.check(not "pousse" in seen, "de loin, il est là (%s)" % " > ".join(seen))
	looks._leave(all)


func _give_back(world: World, tree: Vector4i) -> void:
	var back := Regrowth.missing(Felling.read(world.shape, world.edits, tree))
	for p: Vector3i in back:
		world.apply_block_change(p, back[p])


func _test_many() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree: Vector4i = trees.trees(shape)[0]
	var all: Array = await looks._wood(tree, shape)
	var world: World = all[0]
	var forest: ForetView = all[1]
	var grown := forest.repousses
	var near: Array[Vector4i] = looks._neighbours(shape, tree)
	var c := Entames.cellule_de(tree)
	for o in near:
		trees.take(shape, world.edits, Felling.read(shape, world.edits, o).cells().filter(func(p: Vector3i) -> bool: return p != trees.log_at(o, 0)))
	forest._dirty[ForetView._region_de(c)] = true
	await until(func() -> bool: return forest.is_idle() and near.all(func(o: Vector4i) -> bool: return forest.entames._montrees.has(Entames.cellule_de(o))))
	grown.nouveau_jour(20)
	for days: int in [1, 2]:
		var list := []
		for o in near:
			var k := Entames.cellule_de(o)
			list.append([k.x, k.y, 20 - days])
		var before := grown.ecrits
		grown.souches(list)
		await until(func() -> bool: return forest.is_idle() and near.all(func(o: Vector4i) -> bool: return grown._montres.get(Entames.cellule_de(o), NONE) == (SHOOTS if days == 1 else YOUNG)))
		await t.process_frame
		await t.process_frame
		var used := grown._lots.values().filter(func(x: Array) -> bool: return not (x[1] as Array).is_empty()).size()
		var kinds := {}
		for o in near:
			kinds[grown._poses[Entames.cellule_de(o)][0]] = true
		t.check(near.size() >= 2 and used <= kinds.size() * (1 if days == 1 else 4), "%d jour(s), %d souches de %d dessins : %d maillages" % [days, near.size(), kinds.size(), used])
		t.check(grown.ecrits - before <= kinds.size() * 8, "écrits %d fois, pas une par souche" % (grown.ecrits - before))
	looks._leave(all)


func _test_aimed() -> void:
	var all: Array = await _open()
	var player: Player = all[0]
	var tree: Vector4i = all[1]
	var cell: Vector2i = all[2]
	var server: GameServer = t._game.server
	var forest: ForetView = t._game.forest
	var grown := forest.repousses
	var it := player.interaction
	it.set_physics_process(false)
	t._game.hud.lessons.reset() # un essai d'avant a pu tout apprendre
	var foot: Vector3i = trees.log_at(tree, 0)
	await until(func() -> bool: return forest.is_idle())
	it.target = foot
	it._zones_until = 0
	t.check(it.tree_word() == "", "un arbre debout : rien à en dire")
	var sp := server.get_player(WS.SERVER_PEER_ID)
	sp.position = player.global_position
	sp.inventory.add_item("waystone:axe")
	t.check(server.handle_break(WS.SERVER_PEER_ID, foot + Vector3i.UP) == "", "abattu")
	it._zones_until = 0
	it.target = foot + Vector3i.UP
	t.check(it.tree_word() == "", "un rondin qui n'est plus là : rien")
	it.target = foot
	t.check(it.tree_word() == Repousses.TEXTE and t._game.hud.hint_text().contains(Repousses.TEXTE) and t._game.hud.hint()[0]["keys"] == ["break_block"], "sa souche : on sait ce que la prendre veut dire (« %s »)" % t._game.hud.hint_text())
	server.world_time += 2.0
	t._game.sky.sync_time(server.world_time)
	await until(func() -> bool: return forest.is_idle() and grown.est_jeune(cell))
	t.check(grown.est_jeune(cell), "un jeune arbre la cache")
	var eye := Vector3(tree.x + 3.5, tree.z + 1.6, tree.y + 0.5)
	var hit := forest.aim(eye, (Vector3(foot) + Vector3(0.5, 0.5, 0.5) - eye).normalized(), 6.0)
	t.check(not hit.is_empty() and hit["position"] == foot, "elle se vise au travers (%s)" % hit)
	hit = forest.aim(eye, (Vector3(tree.x + 0.5, tree.z + 3.0, tree.y + 0.5) - eye).normalized(), 6.0)
	t.check(hit.is_empty(), "sa couronne ne se vise pas (%s)" % hit)
	t.check(not forest._volumes.is_empty() and forest.repousses.entree(cell).size() == 5, "mais elle s'efface devant l'œil")
	# Ce qu'il en est, que l'on vise sa souche ou que l'on regarde sa couronne.
	var toward := (Vector3(tree.x + 0.5, tree.z + 3.0, tree.y + 0.5) - eye).normalized()
	t.check(grown.jeune_vise(eye, toward, 6.0) == cell and grown.jeune_vise(eye, toward, 1.0) == null and grown.jeune_vise(eye, -toward, 6.0) == null, "le regard le rencontre, à portée seulement")
	it._zones_until = 0
	t.check(it.tree_word() == Repousses.TEXTE_JEUNE, "sa souche : « %s »" % it.tree_word())
	it.target = null
	it.young = cell
	t.check(it.tree_word() == Repousses.TEXTE_JEUNE and t._game.hud.hint_text().contains(Repousses.TEXTE_JEUNE), "sa couronne : « %s »" % t._game.hud.hint_text())
	it.young = null
	t.check(it.tree_word() == "", "à côté : rien")
	it.young = cell
	grown.aujourdhui += 1
	t.check(it.tree_word() == Repousses.TEXTE_RECULE, "son jour venu, on est dans ses feuilles : « %s »" % it.tree_word())
	player.global_position.x += 4.0
	t.check(it.tree_word() == Repousses.TEXTE_BIENTOT, "on a reculé : « %s »" % it.tree_word())
	player.global_position.x -= 4.0
	grown.aujourdhui -= 1
	it.young = null
	it.target = foot
	server._set_block(foot, Blocks.AIR)
	await t.process_frame
	await t.process_frame
	t.check(not grown.est_jeune(cell) and grown.jour_de(cell) == 0 and not grown._lots.values().any(func(x: Array) -> bool: return cell in x[1]), "la souche prise : lui aussi s'en va, tout de suite")
	t.check(grown._tombes.size() == 1, "il se couche")
	await until(func() -> bool: return grown._tombes.is_empty())
	await t.process_frame
	t.check(grown._tombes.is_empty() and grown.find_children("Couche*", "", false, false).is_empty(), "et n'est plus là")
	var last := 2.0
	for k in 11:
		var lying := Repousses.couche(Vector3.RIGHT, k / 10.0)
		t.check((lying * Vector3.UP).normalized().y < last and lying.determinant() > 0.0, "de plus en plus couché")
		last = (lying * Vector3.UP).normalized().y
	it._zones_until = 0
	t.check(it.tree_word() == "", "et plus rien à dire")
	it.set_physics_process(true)
	_close(player)


## Dans une vraie partie (relief, forêt, filons), un arbre rendu change une cinquantaine de blocs
## d'un trait, sur le fil principal de l'hôte.
func _test_cost() -> void:
	var all: Array = await _open()
	var player: Player = all[0]
	var world: World = t._game.world
	var server: GameServer = t._game.server
	var forest: ForetView = t._game.forest
	server.set_physics_process(false)
	var here := player.global_position
	var near: Array = trees.trees(world.shape, 60, 60).filter(func(o: Vector4i) -> bool:
		return Vector2(o.x - here.x, o.y - here.z).length() < 60.0 and world.is_block_loaded(Vector3i(o.x, o.w, o.y)) and server.waystone_keeper.build_refusal(trees.log_at(o, 0)) == "")
	near.resize(mini(near.size(), 12))
	await until(func() -> bool: return forest.is_idle())
	var ms: Array[float] = []
	for again in 2: # un ordinateur occupé ailleurs ment : une seconde mesure avant d'en juger
		ms.clear()
		for o: Vector4i in near:
			for p: Vector3i in Felling.read(world.shape, world.edits, o).cells():
				if p != trees.log_at(o, 0):
					world.apply_block_change(p, Blocks.AIR)
			server.grove_keeper._felled[Entames.cellule_de(o)] = [1, ""]
			forest.repousses.souche(Entames.cellule_de(o), 1)
			for k in 12:
				await t.process_frame
			var from := Time.get_ticks_usec()
			server.grove_keeper.give_back(Felling.read(world.shape, world.edits, o))
			ms.append((Time.get_ticks_usec() - from) / 1000.0)
			t.check(Felling.read(world.shape, world.edits, o).is_whole(), "rendu")
			for k in 6:
				await t.process_frame
		ms.sort()
		print("  un arbre rendu dans une vraie partie (%s) : %.2f ms au milieu, %.2f au pire, sur %d" % [VisualSettings.quality(), ms[ms.size() / 2], ms[-1], ms.size()])
		if ms[ms.size() / 2] < COST_MAX:
			break
	t.check(near.size() >= 8 and ms[ms.size() / 2] < COST_MAX, "rendre un arbre : %.2f ms, moins de %.0f" % [ms[ms.size() / 2], COST_MAX])
	await until(func() -> bool: return forest.is_idle())
	# L'hôte parti, le joueur s'en va avant la partie : l'allure n'y touche plus (sinon, SCRIPT ERROR).
	var look: Allure = VisualSettings.allure()
	t.check(look.get("_jeu") == t._game, "l'allure de cette partie")
	t._game.local_player = null
	for each: String in ["_feux", "_vol", "_flotteurs", "_presences", "_figures"]:
		look.call(each)
	t._game.local_player = player
	server.set_physics_process(true)
	_close(player)


func _test_cubes() -> void:
	VisualSettings.relief()
	var keep := VisualSettings._relief
	VisualSettings._relief = false
	var all: Array = await _open()
	var tree: Vector4i = all[1]
	var world: World = t._game.world
	var foot: Vector3i = trees.log_at(tree, 0)
	for p: Vector3i in Felling.read(world.shape, world.edits, tree).cells():
		if p != foot:
			world.apply_block_change(p, Blocks.AIR)
	await t.process_frame
	t.check(t._game.forest == null and t._game.find_children("*", "Repousses", true, false).is_empty() and world.get_block(foot) == Blocks.LOG, "en cubes : la souche, et rien d'autre")
	(all[0] as Player).interaction.target = foot
	t.check((all[0] as Player).interaction.tree_word() == "", "et rien à en dire")
	_give_back(world, tree)
	t._game.receive_tree_back([(all[2] as Vector2i).x, (all[2] as Vector2i).y])
	t.check(Felling.read(world.shape, world.edits, tree).is_whole(), "le troisième jour : ses cubes reviennent")
	_close(all[0])
	VisualSettings._relief = keep
