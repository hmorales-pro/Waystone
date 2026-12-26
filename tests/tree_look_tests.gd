extends RefCounted
## Tests du dessin de l'arbre qu'on coupe (client/allure/entames.gd, taille.gd, chute.gd,
## copeaux.gd), appelés par tests/run_tests.gd dont ils emploient les outils (`t`), avec les
## arbres d'essai de tests/tree_tests.gd (`trees`). --only=arbre.

const PEINT := "res://client/allure/peint/allure.gd"

var t: Object
var trees: Object


func _init(tests: Object) -> void:
	t = tests
	trees = load("res://tests/tree_tests.gd").new(tests)


func run() -> void:
	t._test("arbre coupé : son dessin reste le sien", _test_drawing)
	t._test("arbre coupé : une encoche du côté où l'on frappe", _test_notch)
	t._test("arbre coupé : une feuille seule se voit et se vise", _test_lonely_leaves)
	t._test_async("arbre coupé : dans la forêt, du premier coup à la souche", _test_forest)
	t._test_async("arbre coupé : ce qu'on bâtit contre sa couronne ferme l'encoche", _test_built_around)
	t._test_async("arbre coupé : visé dans une partie", _test_aim)
	t._test_async("arbre coupé : le bouton gardé se relâche quand il tombe", _test_button)
	t._test_async("arbre coupé : en cubes, rien de plus", _test_cubes)


## Un monde sans terrain : la graine, ce qu'on y change, et rien à charger.
class TreesWorld extends World:
	func _init(p_shape: WorldShape) -> void:
		shape = p_shape
		edits = ChunkEdits.new()

	func is_ready_for_play() -> bool:
		return true

	func is_block_loaded(_p: Vector3i) -> bool:
		return false


## Ce qu'Entames dessinerait de l'arbre `tree` (son fil de calcul, joué ici).
func drawn(shape: WorldShape, edits: ChunkEdits, allure: Allure, tree: Vector4i, side: int) -> Dictionary:
	var pose := ForetView.pose_de(shape, allure, tree, true)
	var sources := {}
	for rank: int in [ForetView.PRES, ForetView.LOIN, ForetView.OMBRE]:
		sources[int(pose[0]) * 4 + rank] = ArbreMesh.tableaux(source(allure, pose[0], rank))
	var out := {}
	Entames.preparer(Felling.read(shape, edits, tree), pose, side, sources, true, out)
	return out


static func source(allure: Allure, key: int, rank: int) -> ArrayMesh:
	if key == ForetView.CLE_BUISSON:
		return allure.maillage_buisson(rank != ForetView.PRES)
	return allure.maillage_arbre_ombre(key / 2, key % 2) if rank == ForetView.OMBRE else allure.maillage_arbre(key / 2, key % 2, rank == ForetView.LOIN)


func _test_drawing() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var allure: Allure = (load(PEINT) as GDScript).new()
	for tree: Vector4i in trees.trees(shape):
		var n := tree.w - tree.z
		var edits := ChunkEdits.new()
		var pose := ForetView.pose_de(shape, allure, tree, true)
		var la := Entames.place_de(tree, pose)
		# Intact, puis coup après coup : tout le bois, et une couronne que rien ne touche.
		var a := ArbreMesh.tableaux(source(allure, pose[0], ForetView.PRES))
		var parts := [PackedVector3Array(), PackedVector3Array()]
		for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			parts[int(a[Mesh.ARRAY_COLOR][i].a > 0.45)].append(a[Mesh.ARRAY_VERTEX][i])
		var d := DessinArbre.new(a)
		t.check(d.bois == parts[0] and d.pos == parts[1] and not d.pos.is_empty(), "le bois et la couronne du dessin de l'allure, sommet pour sommet (%d et %d)" % [d.bois.size(), d.pos.size()])
		t.check(Array(d.groupes).reduce(func(x: int, g: int) -> int: return x + g, 0) == d.pos.size() and d.pieces.size() == d.pos.size() * 4, "chaque touche comptée une fois")
		var whole := drawn(shape, edits, allure, tree, 0)
		t.check((whole["bois"][0] as ArbreTaille).pos == la * d.bois and whole["feuilles"] == null and whole["ombre"] == null and whole["coupe"] == null,
			"intact : le maillage de l'allure, sommet pour sommet")
		for k in n - 2:
			trees.take(shape, edits, [trees.log_at(tree, n - 1 - k)])
			var once := drawn(shape, edits, allure, tree, 3)
			t.check(once["feuilles"] == null and once["ombre"] == null and once["coupe"] != null, "coup %d : la même couronne et la même ombre, pas une feuille refaite" % (k + 1))
			var above := func(p: PackedVector3Array) -> int:
				return Array(p).filter(func(v: Vector3) -> bool: return v.y > (once["coupe"] as ArbreTaille.Coupe).y1).size()
			t.check(above.call((once["bois"][0] as ArbreTaille).pos) >= above.call(la * d.bois), "coup %d : le tronc plein au-dessus de l'encoche" % (k + 1))
			var again := drawn(shape, edits, allure, tree, 3)
			t.check((again["bois"][0] as ArbreTaille).pos == (once["bois"][0] as ArbreTaille).pos and (again["bois"][1] as ArbreTaille).col == (once["bois"][1] as ArbreTaille).col, "refait : le même")
		# Une feuille prise se voit ; le bois, lui, ne change pas.
		edits = ChunkEdits.new()
		var f := Felling.read(shape, edits, tree)
		trees.take(shape, edits, [f.leaves[0]])
		var less := drawn(shape, edits, allure, tree, 0)
		t.check(less["feuilles"] != null and (less["feuilles"][0] as ArbreTaille).pos != la * d.pos and (less["bois"][0] as ArbreTaille).pos == la * d.bois, "une feuille prise : un creux, le même bois")
		# La souche : à hauteur de coupe ; plus rien : aucun dessin.
		trees.take(shape, edits, f.cells().filter(func(p: Vector3i) -> bool: return p != trees.log_at(tree, 0)))
		var stump := drawn(shape, edits, allure, tree, 3)
		var ground := la.origin.y
		var top := -INF
		for p in (stump["bois"][0] as ArbreTaille).pos:
			top = maxf(top, p.y - ground)
		t.check(top > ArbreTaille.SOUCHE_BASSE - 0.05 and top < ArbreTaille.SOUCHE_HAUTE + 0.35 and stump["boules"].is_empty(), "la souche : %.2f bloc au-dessus du sol, échardes comprises" % top)
		trees.take(shape, edits, [trees.log_at(tree, 0)])
		var gone := drawn(shape, edits, allure, tree, 3)
		t.check((gone["bois"][0] as ArbreTaille).est_vide() and gone["volume"] == null, "la souche prise : plus rien de lui")


## L'encoche, tâtée d'un rayon à plat, à la hauteur de la coupe : creusée devant, de la part
## du diamètre que dit la règle, jamais plus de la moitié ; derrière, l'écorce d'avant.
func _test_notch() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var allure: Allure = (load(PEINT) as GDScript).new()
	var wrong := ""
	var holes := ""
	var tried := 0
	var rays := 0
	for tree: Vector4i in trees.trees(shape):
		var n := tree.w - tree.z
		var bark := touch(drawn(shape, ChunkEdits.new(), allure, tree, 0)["bois"][0])
		for side in range(0, Felling.WAYS, 3):
			var edits := ChunkEdits.new()
			var last := 0.0
			for k in n - 2:
				trees.take(shape, edits, [trees.log_at(tree, n - 1 - k)])
				var out := drawn(shape, edits, allure, tree, side)
				var c: ArbreTaille.Coupe = out["coupe"]
				var cut := touch(out["bois"][0])
				var to := Vector3(cos(TAU * side / Felling.WAYS), 0.0, sin(TAU * side / Felling.WAYS))
				var front := (c.bord - c.coeur).dot(to)
				var back := reach(bark, c.coeur, -to)
				var part := (front - reach(cut, c.coeur, to)) / (front + back)
				var notch := Felling.read(shape, edits, tree).notch()
				tried += 1
				if absf(part - notch) > 0.05 or part > WS.NOTCH_MOST + 0.05 or part <= last or absf(reach(cut, c.coeur, -to) - back) > 0.01:
					wrong += " %s côté %d coup %d : %.2f au lieu de %.2f, derrière %.2f au lieu de %.2f ;" % [tree, side, k + 1, part, notch, reach(cut, c.coeur, -to), back]
				last = part
				# Aucun trou : d'où que l'on regarde dedans, il y a du bois au fond.
				for x: float in [-0.55, -0.3, -0.1, 0.1, 0.3, 0.55]:
					for y: float in [-0.03, 0.02, 0.07, 0.14]:
						rays += 1
						if reach(cut, c.coeur, to, x * c.rayon, y) < -0.2 * c.rayon: # l'écorce de derrière, vue du dedans
							holes += " %s côté %d coup %d en (%.2f, %.2f) ;" % [tree, side, k + 1, x, y]
	t.check(wrong.is_empty() and tried > 60, "%d encoches du bon côté, à la bonne profondeur%s" % [tried, wrong])
	t.check(holes.is_empty(), "%d regards dans ces encoches, aucun trou%s" % [rays, holes.left(400)])


static func touch(m: ArbreTaille) -> TriangleMesh:
	var v := TriangleMesh.new()
	v.create_from_faces(m.pos)
	return v


## Du cœur au bois touché en venant de `to`, à plat, à `aside` du milieu (un cheveu, d'office :
## tous les pans d'une coupe s'y rejoignent) et `up` au-dessus de la coupe.
static func reach(v: TriangleMesh, heart: Vector3, to: Vector3, aside := 0.013, up := 0.01) -> float:
	var hit := v.intersect_ray(heart + to * 1.6 + Vector3.UP * up + to.cross(Vector3.UP) * aside, -to)
	return -INF if hit.is_empty() else ((hit["position"] as Vector3) - heart).dot(to)


## Une feuille qui reste seule : ce que le dessin en garde se voit et se touche, sinon elle a
## sa boule, et se vise dans son cube.
func _test_lonely_leaves() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var allure: Allure = (load(PEINT) as GDScript).new()
	var tried := 0
	var balls := 0
	var lost := ""
	for tree in some_trees(shape, 11):
		var pose := ForetView.pose_de(shape, allure, tree, true)
		var la := Entames.place_de(tree, pose)
		var o := Vector3(tree.x + 0.5, tree.z, tree.y + 0.5)
		var d := DessinArbre.new(ArbreMesh.tableaux(source(allure, pose[0], ForetView.PRES)))
		var leaves := Felling.read(shape, ChunkEdits.new(), tree).leaves
		var all := Entames.centres(leaves, o)
		for i in leaves.size():
			var others := all.duplicate()
			others.remove_at(i)
			var lonely: Array[int] = []
			var m := ArbreTaille.feuilles(d, la, others, PackedVector3Array([all[i]]), lonely)
			tried += 1
			if not lonely.is_empty():
				balls += 1
				continue
			var v := touch(m)
			var seen := false
			for to in ReliefMesh.DIRS:
				var hit := v.intersect_ray(all[i] + Vector3(to) * 3.0, -Vector3(to))
				seen = seen or not hit.is_empty() and (hit["position"] as Vector3).distance_to(all[i]) < ForetView.VISEE_ECART
			if not seen:
				lost += " %s" % leaves[i]
	t.check(tried >= 400 and lost.is_empty(), "%d feuilles seules, toutes visibles (%d par leur boule)%s" % [tried, balls, lost])


## Les `n` premiers arbres autour du départ.
static func some_trees(shape: WorldShape, n: int) -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	var spawn := shape.find_spawn_point()
	var c := Vector2i(WorldFeatures.cell_of(floori(spawn.x), WS.TREE_CELL), WorldFeatures.cell_of(floori(spawn.z), WS.TREE_CELL))
	for dz in range(-12, 13):
		for dx in range(-12, 13):
			var tree := WorldFeatures.tree_cell(shape, c.x + dx, c.y + dz)
			if tree.w != 0 and out.size() < n:
				out.append(tree)
	return out


func _test_forest() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var allure: Allure = (load(PEINT) as GDScript).new()
	var world := TreesWorld.new(shape)
	var tree: Vector4i = trees.trees(shape)[0]
	var n := tree.w - tree.z
	var cell := Entames.cellule_de(tree)
	var me := Node3D.new()
	t.root.add_child(me)
	me.global_position = Vector3(tree.x + 3.0, tree.z, tree.y + 0.5)
	var forest := ForetView.new()
	forest.world = world
	forest.allure = allure
	forest.player = me
	t.root.add_child(forest)
	var key := ForetView._region_de(cell)
	await until(func() -> bool: return forest._regions.has(key))
	var cuts := forest.entames
	var region: int = forest._regions[key].get_instance_id()
	var here := func() -> int: # exemplaires de cet arbre-là que montre encore sa région
		var k := 0
		for m: Node in (forest._regions[key] as Node).get_children():
			var buf: PackedFloat32Array = m.get_meta(ForetView.TAMPON, PackedFloat32Array())
			for i in range(0, buf.size(), SurfaceProps.FLOATS_PER_INSTANCE):
				k += int(absf(buf[i + 3] + forest._regions[key].position.x - tree.x - 0.5) < 0.01 and absf(buf[i + 11] + forest._regions[key].position.z - tree.y - 0.5) < 0.01 and buf[i + 5] != 0.0)
		return k
	t.check(here.call() > 0 and not cuts.a(cell) and forest._entier(cell).size() >= 4, "intact : sa région le montre")
	# Un bloc d'à côté, sous lui : rien à refaire.
	world.apply_block_change(Vector3i(tree.x + 1, tree.z - 2, tree.y), Blocks.AIR)
	t.check(cuts.au_repos(), "creuser à son pied ne le redessine pas")
	# Chaque coup : le même nœud, sa région pas refaite, des copeaux une seule fois.
	var side := 5
	for k in n - 2:
		var before := cuts.copeaux.compte()
		cuts.frapper(cell, side, true) # deviné
		var chips := cuts.copeaux.compte() - before
		forest.frapper(cell, side)
		t.check(chips == mini(allure.copeaux() + Entames.FEUILLES_PAR_COUP, Copeaux.PLACES - before) and cuts.copeaux.compte() == before + chips, "coup %d : %d copeaux et feuilles, une seule fois" % [k + 1, chips])
		world.apply_block_change(trees.log_at(tree, n - 1 - k), Blocks.AIR)
		t.check(k > 0 or here.call() > 0, "tant que rien n'est prêt, l'ancien dessin reste")
		await until(func() -> bool: return cuts.au_repos() and cuts.a(cell))
		t.check(here.call() == 0 and forest._regions[key].get_instance_id() == region and cuts._arbres[cell]["f"].log_count() == n - 1 - k and cuts.cote_de(cell, tree) == side, "coup %d : dessiné à part, sa région intacte" % (k + 1))
	await until(func() -> bool: return cuts._avances.has(cell) and not cuts._avances[cell].has("tache"))
	t.check(cuts._avances.has(cell) and cuts._avances[cell].has("bois"), "au bord de tomber : sa chute est prête")
	# Le dernier coup : la souche et le départ, dans la même image.
	var last := Felling.read(shape, world.edits, tree)
	forest.frapper(cell, side)
	for p: Vector3i in [trees.log_at(tree, 1)] + last.leaves:
		world.apply_block_change(p, Blocks.AIR)
	var fall := forest.tomber(last, 9)
	t.check(fall != null and fall.montee and not fall.visible and cuts._arbres[cell]["f"].log_count() == 2, "la chute attend sa souche, l'arbre encore debout")
	await until(func() -> bool: return fall.parti)
	t.check(fall.visible and cuts._arbres[cell]["f"].log_count() == 1, "elle part avec elle")
	# Sa région refaite pendant qu'il tombe : il continue, et rien ne revient.
	forest._dirty[key] = true
	await until(func() -> bool: return forest._regions[key].get_instance_id() != region)
	t.check(is_instance_valid(fall) and here.call() == 0 and cuts.a(cell), "région refaite pendant la chute : une souche, et l'arbre qui tombe")
	var angle: float = fall.angle
	while is_instance_valid(fall) and fall._choc < 0.0:
		fall.avancer(0.03)
		t.check(fall.angle >= angle, "il ne remonte pas (%.2f)" % fall.angle)
		angle = fall.angle
	t.check(fall.temps > 1.2 and fall.temps < 2.3, "%.2f s jusqu'au sol" % fall.temps)
	while is_instance_valid(fall) and not fall.is_queued_for_deletion():
		fall.avancer(0.05)
	# Plus rien ne bouge : la souche se range avec celles de sa région.
	await until(func() -> bool: return cuts.au_repos() and cuts._montrees.has(cell))
	t.check(cuts._montrees.has(cell) and not cuts._arbres.has(cell) and cuts._rangees.size() == 1 and forest._entier(cell).size() == 4 and forest._volumes.has(cell), "la souche, rangée, se vise encore")
	world.apply_block_change(trees.log_at(tree, 0), Blocks.AIR)
	await until(func() -> bool: return cuts.au_repos())
	t.check(not cuts.a(cell) and not forest._volumes.has(cell) and forest._entier(cell).is_empty() and cuts._rangees.is_empty(), "la souche prise : plus rien")
	for p in ForetView.blocs_de(shape, tree):
		world.apply_block_change(p, shape.block_at(p.x, p.y, p.z))
	await until(func() -> bool: return cuts.au_repos() and here.call() > 0)
	t.check(here.call() > 0 and not cuts.a(cell) and forest._entier(cell).size() >= 4, "tout remis : il rentre dans sa région")
	# Une feuille posée, puis reprise : sa boule, puis rien.
	var spot := Vector3i(tree.x + 3, tree.w + 6, tree.y)
	world.apply_block_change(spot, Blocks.LEAVES)
	await until(func() -> bool: return (forest._posees.get(key, {}) as Dictionary).has(spot))
	world.apply_block_change(spot, Blocks.AIR)
	await until(func() -> bool: return not (forest._posees.get(key, {}) as Dictionary).has(spot))
	t.check(not (forest._posees.get(key, {}) as Dictionary).has(spot), "une feuille posée puis reprise ne laisse rien")
	forest.free()
	me.free()
	world.free()


## Un bloc posé tout contre sa couronne (parfois dans la cellule d'à côté), ce qui le
## soutient plus bas, un bloc au-dessus de sa souche : l'image suit la règle (Felling).
func _test_built_around() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var world := TreesWorld.new(shape)
	var forest := ForetView.new()
	var me := Node3D.new()
	t.root.add_child(me)
	forest.world = world
	forest.allure = (load(PEINT) as GDScript).new()
	forest.player = me
	var next_door := 0
	for tree: Vector4i in trees.trees(shape):
		var n := tree.w - tree.z
		var cell := Entames.cellule_de(tree)
		var f := Felling.read(shape, world.edits, tree)
		var leaf: Vector3i = f.leaves.filter(func(p: Vector3i) -> bool: return p.x == tree.x + WS.TREE_CROWN_RADIUS).back()
		var spot := leaf + Vector3i.RIGHT
		var ground := shape.surface_height(spot.x, spot.z)
		if ground >= spot.y or shape.block_at(spot.x, spot.y, spot.z) != Blocks.AIR:
			continue # une pente : rien n'y pend
		next_door += int(WorldFeatures.cell_of(spot.x, WS.TREE_CELL) != cell.x)
		me.global_position = Vector3(tree.x + 3.0, tree.z, tree.y + 0.5)
		if not forest.is_inside_tree():
			t.root.add_child(forest)
		await until(func() -> bool: return forest._regions.has(ForetView._region_de(cell)) and forest.is_idle())
		var cuts := forest.entames
		world.apply_block_change(trees.log_at(tree, n - 1), Blocks.AIR)
		await until(func() -> bool: return cuts.au_repos() and cuts._arbres.has(cell))
		t.check(cuts._arbres[cell]["coupe"] != null, "entamé : son encoche")
		world.apply_block_change(spot, Blocks.PLANKS)
		await until(func() -> bool: return cuts.au_repos())
		t.check(cuts._arbres[cell]["coupe"] == null, "une planche contre sa couronne, rien dessous : il ne tombera pas, plus d'encoche (%s)" % (spot - trees.log_at(tree, 0)))
		for y in range(ground, spot.y):
			world.apply_block_change(Vector3i(spot.x, y, spot.z), Blocks.PLANKS)
		await until(func() -> bool: return cuts.au_repos())
		t.check(cuts._arbres[cell]["coupe"] != null, "un mur dessous, jusqu'au sol : elle revient")
		for y in range(ground, spot.y + 1):
			world.apply_block_change(Vector3i(spot.x, y, spot.z), Blocks.AIR)
		for p: Vector3i in Felling.read(shape, world.edits, tree).cells():
			if p != trees.log_at(tree, 0):
				world.apply_block_change(p, Blocks.AIR)
		await until(func() -> bool: return cuts.au_repos())
		var stump: Dictionary = drawn(shape, world.edits, forest.allure, tree, cuts.cote_de(cell, tree))
		world.apply_block_change(trees.log_at(tree, 1), Blocks.LANTERN)
		await until(func() -> bool: return cuts.au_repos())
		t.check(Felling.read(shape, world.edits, tree).carries and (drawn(shape, world.edits, forest.allure, tree, cuts.cote_de(cell, tree))["bois"][0] as ArbreTaille).pos == (stump["bois"][0] as ArbreTaille).pos,
			"une lanterne posée sur la souche ne la change pas")
	t.check(next_door > 0, "vérifié d'une cellule à l'autre aussi (%d)" % next_door)
	forest.free()
	me.free()
	world.free()


func until(done: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - t0 < 30000:
		await t.process_frame


## Dans une vraie partie : le tronc entaillé se vise, une feuille restée seule aussi.
func _test_aim() -> void:
	var player: Player = await t._start_game()
	var world: World = t._game.world
	var forest: ForetView = t._game.forest
	var tree: Vector4i = trees.trees(world.shape)[0]
	var cell := Entames.cellule_de(tree)
	player.set_physics_process(false)
	player.global_position = Vector3(tree.x + 3.5, tree.z + 1.0, tree.y + 0.5)
	await until(func() -> bool: return world.is_block_loaded(Vector3i(tree.x, tree.w, tree.y)) and forest.is_idle())
	var eye := Vector3(tree.x + 3.5, tree.z + 1.55, tree.y + 0.5)
	var hit := forest.aim(eye, Vector3.LEFT, 6.0)
	t.check(not hit.is_empty() and world.get_block(hit["position"]) == Blocks.LOG, "le tronc se vise (%s)" % hit)
	forest.frapper(cell, 0)
	world.apply_block_change(trees.log_at(tree, tree.w - tree.z - 1), Blocks.AIR)
	await until(func() -> bool: return forest.is_idle())
	hit = forest.aim(eye, Vector3.LEFT, 6.0)
	t.check(forest.entames.a(cell) and not hit.is_empty() and world.get_block(hit["position"]) == Blocks.LOG, "entaillé, il se vise encore (%s)" % hit)
	var f := Felling.read(world.shape, world.edits, tree)
	for i in range(0, f.leaves.size(), 6):
		var alone := f.leaves[i]
		for p in f.leaves:
			world.apply_block_change(p, Blocks.LEAVES if p == alone else Blocks.AIR)
		await until(func() -> bool: return forest.is_idle() and forest.entames._arbres[cell]["f"].leaves == [alone])
		var at := Vector3(alone) + Vector3.ONE * 0.5
		var found := 0
		for to in ReliefMesh.DIRS:
			hit = forest.aim(at + Vector3(to) * 3.0, -Vector3(to), 4.0)
			found += int(not hit.is_empty() and hit["position"] == alone)
		t.check(found > 0, "une feuille seule se vise (%s, de %d côtés%s)" % [alone, found, ", sa boule" if forest.entames.est_seule(cell, alone) else ""])
	t._stop_game()


## Un vrai appui, gardé : l'arbre tombé, plus rien ne se creuse derrière, que ce soit lui ou
## un autre qui l'ait abattu.
func _test_button() -> void:
	var player: Player = await t._start_game()
	var world: World = t._game.world
	var server: GameServer = t._game.server
	var it := player.interaction
	var tree: Vector4i = trees.trees(world.shape)[0]
	player.set_physics_process(false)
	player.global_position = Vector3(tree.x + 2.5, tree.z + 0.5, tree.y + 0.5)
	await until(func() -> bool: return world.is_block_loaded(Vector3i(tree.x, tree.w, tree.y)))
	it.set_physics_process(false) # la visée est donnée ici, coup par coup
	var foot: Vector3i = trees.log_at(tree, 0)
	var press := InputEventAction.new()
	press.action = "break_block"
	press.pressed = true
	var regrow := func() -> void:
		for p in ForetView.blocs_de(world.shape, tree):
			server._set_block(p, world.shape.block_at(p.x, p.y, p.z))
	# À la main : gardé d'un coup à l'autre, relâché au dernier.
	regrow.call() # le monde d'essai garde ce qu'un autre essai y a coupé
	it.target = foot
	it._unhandled_input(press)
	for k in tree.w - tree.z - 2:
		t.check(it._held_action == BlockInteraction.HELD_BREAK and world.get_block(trees.log_at(tree, 1)) == Blocks.LOG, "coup %d : le bouton reste gardé" % (k + 1))
		it.try_break()
	t.check(it._held_action == BlockInteraction.HELD_NONE and world.get_block(trees.log_at(tree, 1)) == Blocks.AIR and world.get_block(foot) == Blocks.LOG, "il tombe : le bouton est relâché, la souche reste")
	# À la hache : dès le premier appui.
	regrow.call()
	server.get_player(WS.SERVER_PEER_ID).inventory.add_item("waystone:axe")
	server._send_inventory(server.get_player(WS.SERVER_PEER_ID))
	it.target = foot
	it._unhandled_input(press)
	t.check(it._held_action == BlockInteraction.HELD_NONE and world.get_block(trees.log_at(tree, 1)) == Blocks.AIR and world.get_block(foot) == Blocks.LOG, "la hache : relâché dès cet appui, la souche reste")
	# Un ami l'abat pendant qu'il le frappe ; et l'arbre d'à côté ne le concerne pas.
	regrow.call()
	var f := Felling.read(world.shape, world.edits, tree)
	for aims: Array in [[foot, BlockInteraction.HELD_NONE], [f.leaves[0], BlockInteraction.HELD_NONE], [foot + Vector3i.DOWN, BlockInteraction.HELD_BREAK]]:
		it._new_press()
		it._held_action = BlockInteraction.HELD_BREAK
		it.target = aims[0]
		t._game.receive_tree_fell(f.to_network(3, 77))
		t.check(it._held_action == aims[1], "abattu par un ami, il visait %s : « %s »" % [aims[0] - foot, it._held_action])
	it._held_action = BlockInteraction.HELD_PLACE
	it.target = foot
	t._game.receive_tree_fell(f.to_network(3, 77))
	t.check(it._held_action == BlockInteraction.HELD_PLACE, "qui bâtit continue")
	it._held_action = BlockInteraction.HELD_NONE
	it.set_physics_process(true)
	player.set_physics_process(true)
	t._stop_game()


## Anciens cubes : ni forêt, ni encoche, ni chute ; pas un nœud de plus.
func _test_cubes() -> void:
	VisualSettings.relief()
	var keep := VisualSettings._relief
	VisualSettings._relief = false
	var player: Player = await t._start_game()
	var world: World = t._game.world
	var tree: Vector4i = trees.trees(world.shape)[0]
	player.set_physics_process(false)
	player.global_position = Vector3(tree.x + 2.5, tree.z + 1.0, tree.y + 0.5)
	await until(func() -> bool: return world.is_block_loaded(Vector3i(tree.x, tree.w, tree.y)))
	t._game.receive_tree_struck([Entames.cellule_de(tree).x, Entames.cellule_de(tree).y, 3, 1])
	var f := Felling.read(world.shape, world.edits, tree)
	for p: Vector3i in f.cells().filter(func(c: Vector3i) -> bool: return c != trees.log_at(tree, 0)):
		world.apply_block_change(p, Blocks.AIR)
	t._game.receive_tree_fell(f.to_network(3, 1))
	for i in 5:
		await t.process_frame
	t.check(t._game.forest == null and t._game.find_children("*", "Entames", true, false).is_empty() and t._game.find_children("*", "ArbreChute", true, false).is_empty()
		and t._game.find_children("*", "Copeaux", true, false).is_empty(), "en cubes : ni encoche, ni bascule, ni copeaux")
	t.check(world.get_block(trees.log_at(tree, 0)) == Blocks.LOG and world.get_block(trees.log_at(tree, 1)) == Blocks.AIR, "la souche, un cube comme les autres")
	t._stop_game()
	VisualSettings._relief = keep
