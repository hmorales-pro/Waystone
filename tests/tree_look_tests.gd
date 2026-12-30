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
	t._test("arbre coupé : l'encoche dans le tronc, jamais dans une racine", _test_trunk_not_root)
	t._test("arbre coupé : quelques feuilles prises, et sa couronne reste peinte", _test_painted_crown)
	t._test("arbre coupé : une feuille seule se voit et se vise", _test_lonely_leaves)
	t._test_async("arbre coupé : dans la forêt, du premier coup à la souche", _test_forest)
	t._test_async("arbre coupé : ce qu'on bâtit contre sa couronne ferme l'encoche", _test_built_around)
	t._test_async("arbre coupé : ses souches, rangées ou qu'on range", _test_stumps)
	t._test_async("arbre coupé : la souche ne paraît pas avant que l'arbre parte", _test_fall_waits)
	t._test_async("arbre coupé : ses boules ne bouchent pas la vue, les copeaux de chacun", _test_balls_and_chips)
	t._test_async("arbre coupé : visé dans une partie", _test_aim)
	t._test_async("arbre coupé : ce qu'on en vise et ce qu'on en dit, coup après coup", _test_words)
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


## Sur une pente, une racine est parfois plus grosse que le tronc à la hauteur où l'on coupe :
## l'encoche va quand même dans ce qui monte jusqu'à la couronne.
func _test_trunk_not_root() -> void:
	var allure: Allure = (load(PEINT) as GDScript).new()
	var shape := WorldShape.new(2024)
	var drawings := {}
	var tried := 0
	var wrong := ""
	# Celui de la partie jouée, où une racine l'emportait, puis tous ceux du départ.
	var known := Vector2i(1052, 1022)
	var list := some_trees(shape, 400)
	list.append(WorldFeatures.tree_cell(shape, WorldFeatures.cell_of(known.x, WS.TREE_CELL), WorldFeatures.cell_of(known.y, WS.TREE_CELL)))
	t.check(Vector2i(list[-1].x, list[-1].y) == known, "un arbre sur une pente (%s)" % list[-1])
	for tree in list:
		var pose := ForetView.pose_de(shape, allure, tree, true)
		if pose[0] == ForetView.CLE_BUISSON:
			continue
		if not drawings.has(pose[0]):
			drawings[pose[0]] = DessinArbre.new(ArbreMesh.tableaux(source(allure, pose[0], ForetView.PRES)))
		var d: DessinArbre = drawings[pose[0]]
		var la := Entames.place_de(tree, pose)
		var h := ArbreTaille.hauteur(la.origin.y)
		var c := ArbreTaille.coupe_de(d, la, 0, WS.NOTCH_MOST, h)
		if c == null:
			continue
		tried += 1
		var top := -INF
		for stem: int in ArbreTaille._sections(d, la * d.bois, h):
			top = maxf(top, d.cimes[stem])
		if d.cimes[c.tige] < top - 1.0:
			wrong += " %s (monte à %.1f, le tronc à %.1f) ;" % [tree, d.cimes[c.tige], top]
	t.check(tried > 80 and wrong.is_empty(), "%d arbres : l'encoche dans le tronc%s" % [tried, wrong.left(400)])


## Une feuille prise au hasard d'un grand arbre se remarque à peine : ni boule, ni couronne
## qui rétrécit. Vérifié pour chaque dessin d'arbre du pays.
func _test_painted_crown() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var allure: Allure = (load(PEINT) as GDScript).new()
	var seen := {}
	var least := 1.0
	for tree in some_trees(shape, 400):
		var pose := ForetView.pose_de(shape, allure, tree, true)
		if seen.has(pose[0]):
			continue
		seen[pose[0]] = true
		var whole: PackedVector3Array = Entames.place_de(tree, pose) * DessinArbre.new(ArbreMesh.tableaux(source(allure, pose[0], ForetView.PRES))).pos
		var leaves := Felling.read(shape, ChunkEdits.new(), tree).leaves
		for taken: int in [1, 3, 6, 12]:
			for from: int in [0, leaves.size() / 3, leaves.size() - taken]:
				var edits := ChunkEdits.new()
				trees.take(shape, edits, leaves.slice(from, from + taken))
				var out := drawn(shape, edits, allure, tree, 0)
				t.check((out["boules"] as Dictionary).is_empty(), "dessin %d, %d feuilles prises : aucune boule (%d)" % [pose[0], taken, out["boules"].size()])
				if taken == 1:
					var left: PackedVector3Array = (out["feuilles"][0] as ArbreTaille).pos
					var a := _box(whole)
					var b := _box(left)
					least = minf(least, minf(b.size.x / a.size.x, minf(b.size.y / a.size.y, b.size.z / a.size.z)))
					t.check(left.size() > whole.size() * 0.8 and b.size.x > a.size.x * 0.85 and b.size.y > a.size.y * 0.85 and b.size.z > a.size.z * 0.85,
						"dessin %d, une feuille prise : la même couronne (%.2f, %s au lieu de %s)" % [pose[0], float(left.size()) / whole.size(), b.size, a.size])
	t.check(seen.size() >= 6, "%d dessins d'arbres ; couronne réduite de %.0f %% au plus" % [seen.size(), 100.0 - least * 100.0])


static func _box(p: PackedVector3Array) -> AABB:
	var b := AABB(p[0], Vector3.ZERO)
	for v in p:
		b = b.expand(v)
	return b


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


## Une forêt sans terrain, le Passeur à côté de `tree` : [monde, forêt, lui].
func _wood(tree: Vector4i, shape: WorldShape) -> Array:
	var world := TreesWorld.new(shape)
	var me := Node3D.new()
	t.root.add_child(me)
	me.global_position = Vector3(tree.x + 3.0, tree.z, tree.y + 0.5)
	var forest := ForetView.new()
	forest.world = world
	forest.allure = (load(PEINT) as GDScript).new()
	forest.player = me
	t.root.add_child(forest)
	var key := ForetView._region_de(Entames.cellule_de(tree))
	await until(func() -> bool: return forest._regions.has(key) and forest.is_idle())
	return [world, forest, me]


func _leave(all: Array) -> void:
	for i: int in [1, 2, 0]:
		(all[i] as Node).free()


## Les arbres de la région de `tree`, lui compris.
func _neighbours(shape: WorldShape, tree: Vector4i) -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	var c := Entames.cellule_de(tree)
	for dz in range(-10, 11):
		for dx in range(-10, 11):
			var o := WorldFeatures.tree_cell(shape, c.x + dx, c.y + dz)
			if o.w != 0 and ForetView._region_de(Entames.cellule_de(o)) == ForetView._region_de(c):
				out.append(o)
	return out


## Les souches d'une région se rangent en un maillage : celle qu'on prend en sort tout de
## suite, et ne revient pas si on l'a prise pendant qu'on les rangeait.
func _test_stumps() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree: Vector4i = trees.trees(shape)[0]
	var all: Array = await _wood(tree, shape)
	var world: World = all[0]
	var cuts: Entames = (all[1] as ForetView).entames
	var cell := Entames.cellule_de(tree)
	var key := ForetView._region_de(cell)
	var near := _neighbours(shape, tree)
	t.check(near.size() >= 2, "%d arbres dans cette région" % near.size())
	for o in near:
		for p: Vector3i in Felling.read(shape, world.edits, o).cells():
			if p != trees.log_at(o, 0):
				world.apply_block_change(p, Blocks.AIR)
	var shown := func() -> bool: # sa souche se voit-elle dans le maillage de la région ?
		if not cuts._rangees.has(key) or not (cuts._rangees[key]["plages"] as Dictionary).has(cell):
			return false
		var span: Vector2i = cuts._rangees[key]["plages"][cell][ForetView.PRES]
		var pos: PackedVector3Array = (cuts._rangees[key]["bois"][ForetView.PRES] as ArbreTaille).pos
		return span.y > 0 and pos[span.x] != pos[span.x + 1]
	# Prise pendant que la région se range.
	await until(func() -> bool: return not cuts._rangements.is_empty())
	world.apply_block_change(trees.log_at(tree, 0), Blocks.AIR)
	var ghost := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and not (cuts.au_repos() and cuts._rangees.has(key)):
		await t.process_frame
		ghost += int(shown.call() and cuts._travaux.is_empty() and cuts._prets.is_empty() and cuts._a_lire.is_empty())
	t.check(ghost == 0 and cuts._rangees.has(key) and not shown.call(), "prise pendant qu'on range : elle ne revient pas (%d images)" % ghost)
	# Remise, rangée, puis prise : elle quitte le maillage des autres dans l'image où elle s'en va.
	world.apply_block_change(trees.log_at(tree, 0), Blocks.LOG)
	await until(func() -> bool: return cuts.au_repos() and shown.call())
	t.check(shown.call(), "remise : rangée avec les autres")
	world.apply_block_change(trees.log_at(tree, 0), Blocks.AIR)
	await until(func() -> bool: return not cuts.a(cell))
	t.check(not shown.call() and not cuts._rangees.is_empty(), "prise : plus là, sans attendre qu'on range de nouveau")
	_leave(all)


## La chute se calcule dans un autre fil : tant qu'elle n'est pas prête, l'arbre reste debout,
## tel qu'il était ; jamais une souche seule, puis un tronc qui réapparaît pour tomber.
func _test_fall_waits() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree: Vector4i = trees.trees(shape)[0]
	var all: Array = await _wood(tree, shape)
	var world: World = all[0]
	var forest: ForetView = all[1]
	var cuts := forest.entames
	var cell := Entames.cellule_de(tree)
	var whole := Felling.read(shape, world.edits, tree)
	forest.frapper(cell, 2)
	for p: Vector3i in whole.cells():
		if p != trees.log_at(tree, 0):
			world.apply_block_change(p, Blocks.AIR)
	var fall := forest.tomber(whole, 9)
	# Un ordinateur qui peine : son calcul finit une demi-seconde plus tard que la souche.
	var work := fall.travail
	fall.travail = [WorkerThreadPool.add_task(func() -> void:
		while not WorkerThreadPool.is_task_completed(work[0]):
			OS.delay_msec(2)
		OS.delay_msec(500)), work[1]]
	var alone := 0
	await until(func() -> bool:
		alone += int(cuts._arbres.has(cell) and cuts._arbres[cell]["f"].log_count() == 1 and not fall.parti)
		return fall.parti)
	WorkerThreadPool.wait_for_task_completion(work[0])
	t.check(fall.parti and fall.prete(), "elle ne part qu'une fois dessinée, si lent soit l'ordinateur")
	t.check(alone == 0 and cuts._arbres[cell]["f"].log_count() == 1, "la souche attend la chute (%d images seule)" % alone)
	fall.free()
	_leave(all)


## Presque plus de feuilles : des boules. Le nez dedans, ou l'une d'elles entre la caméra et
## lui, elles s'effacent, leur ombre reste. Et à deux sur un arbre, chacun voit ses copeaux.
func _test_balls_and_chips() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var allure: Allure = (load(PEINT) as GDScript).new()
	# Un arbre dont une feuille laissée seule ne se voit plus que par sa boule.
	var tree := Vector4i.ZERO
	var kept := Vector3i.ZERO
	for some in some_trees(shape, 40):
		for p: Vector3i in Felling.read(shape, ChunkEdits.new(), some).leaves:
			if tree == Vector4i.ZERO:
				var edits := ChunkEdits.new()
				trees.take(shape, edits, Felling.read(shape, ChunkEdits.new(), some).leaves.filter(func(q: Vector3i) -> bool: return q != p))
				if drawn(shape, edits, allure, some, 0)["boules"].has(p):
					tree = some
					kept = p
	t.check(tree != Vector4i.ZERO, "une feuille qui a sa boule (%s, %s)" % [tree, kept])
	var all: Array = await _wood(tree, shape)
	var world: World = all[0]
	var forest: ForetView = all[1]
	var me: Node3D = all[2]
	var cuts := forest.entames
	var cell := Entames.cellule_de(tree)
	# Les copeaux : du côté de qui frappe, même si l'encoche est de l'autre.
	world.apply_block_change(trees.log_at(tree, tree.w - tree.z - 1), Blocks.AIR)
	forest.frapper(cell, 0)
	await until(func() -> bool: return cuts.au_repos() and cuts._arbres.has(cell))
	for from: int in [Felling.WAYS / 2, Felling.WAYS / 4, 0]:
		cuts.copeaux.queue_free()
		cuts.copeaux = Copeaux.new(forest.allure.matiere_chute())
		cuts.add_child(cuts.copeaux)
		forest.frapper(cell, 0, from)
		var to := Vector2.from_angle(TAU * from / Felling.WAYS)
		var where: Vector3 = _chip_place(cuts.copeaux) - Vector3(tree.x + 0.5, tree.z, tree.y + 0.5)
		t.check(Vector2(where.x, where.z).normalized().dot(to) > 0.7, "encoche du côté 0, un coup venu du côté %d : ses copeaux partent de là (%s)" % [from, where])
	for p: Vector3i in Felling.read(shape, world.edits, tree).leaves:
		if p != kept:
			world.apply_block_change(p, Blocks.AIR)
	await until(func() -> bool: return cuts.au_repos() and (cuts._arbres[cell]["boules"] as Dictionary).size() == 1)
	var ball: Array = cuts._arbres[cell]["boules"][kept]
	t.check((ball[0] as Vector3).distance_to(Vector3(kept) + Vector3.ONE * 0.5) < 0.6 and ball[1] > 0.4 and ball[1] < 1.5, "sa boule est là où est la feuille (%s, rayon %.2f)" % [ball[0], ball[1]])
	var look := func() -> Array: # comment se montrent ses boules
		return (cuts._arbres[cell]["feuillage"] as Node).find_children("Boules*", "GeometryInstance3D", false, false).map(func(m: GeometryInstance3D) -> int: return m.cast_shadow)
	var on := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var off := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var cam := Camera3D.new()
	t.root.add_child(cam)
	cam.make_current()
	var free_eye := (ball[0] as Vector3) + Vector3(0, 0, 9)
	# [où est l'œil, ce qu'il regarde, où est le Passeur, effacées]
	for spot: Array in [["loin", free_eye, ball[0], free_eye, on], ["dedans", ball[0], ball[0] + Vector3.RIGHT, ball[0], off], ["loin de nouveau", free_eye, ball[0], free_eye, on],
			["le nez dessus", ball[0] + Vector3(0, 0, ball[1] + 0.3), ball[0], ball[0] + Vector3(0, 0, ball[1] + 0.3), off], ["parti", free_eye, ball[0], free_eye, on],
			["entre la caméra et lui", ball[0] + Vector3(2.2, 0, 0), ball[0] - Vector3(2.2, 0, 0), ball[0] - Vector3(2.2, 0, 0), off], ["reparti", free_eye, ball[0], free_eye, on]]:
		cam.look_at_from_position(spot[1], spot[2])
		me.global_position = (spot[3] as Vector3) - Vector3.UP * WS.PLAYER_EYE_HEIGHT
		for i in 3:
			forest._degager(0.5)
		t.check(look.call() == [spot[4], spot[4]], "l'œil %s : %s (%s)" % [spot[0], "elles s'effacent, leur ombre reste" if spot[4] == off else "on les voit", look.call()])
	cam.free()
	_leave(all)


## Le milieu des copeaux qui viennent de partir.
static func _chip_place(c: Copeaux) -> Vector3:
	var chips := c._morceaux.filter(func(m: Dictionary) -> bool: return not m["feuille"])
	return chips.reduce(func(sum: Vector3, m: Dictionary) -> Vector3: return sum + (m["pos"] as Vector3), Vector3.ZERO) / maxi(chips.size(), 1)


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
	# Une feuille seule d'un arbre bas, sans son tronc : son ombre n'a plus rien à dessiner.
	for low in some_trees(world.shape, 40):
		if ForetView.pose_de(world.shape, forest.allure, low, true)[0] / 2 != 2 or low.w - low.z > 4 or Vector2(low.x, low.y).distance_to(Vector2(tree.x, tree.y)) > 40.0:
			continue
		var c := Entames.cellule_de(low)
		var last := ForetView.blocs_de(world.shape, low)
		for p: Vector3i in last:
			if p != first_leaf(world.shape, low):
				world.apply_block_change(p, Blocks.AIR)
		await until(func() -> bool: return forest.is_idle() and forest.entames._arbres.has(c) and forest.entames._arbres[c]["f"].leaves.size() == 1)
		var drawn_ := (forest.entames._arbres[c]["feuillage"] as Node).find_children("*", "MultiMeshInstance3D", true, false)
		t.check(not drawn_.is_empty() and drawn_.all(func(x: MultiMeshInstance3D) -> bool: return x.multimesh.mesh.get_surface_count() > 0), "rien de vide n'est donné à dessiner (%d dessins)" % drawn_.size())
		break
	t._stop_game()


static func first_leaf(shape: WorldShape, tree: Vector4i) -> Vector3i:
	return Felling.read(shape, ChunkEdits.new(), tree).leaves[0]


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


## Un tronc entaillé reste dessiné jusque dans la couronne : visé plus haut que ses derniers
## rondins, c'est encore lui. Ce qu'on tient ne cache pas l'encoche. Et un arbre qui ne
## tombera pas le dit avant le premier coup.
func _test_words() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	var world: World = t._game.world
	var server: GameServer = t._game.server
	var forest: ForetView = t._game.forest
	var hud: Hud = t._game.hud
	var it := player.interaction
	player.set_physics_process(false)
	it.set_physics_process(false)
	var tree := Vector4i.ZERO # le plus haut tronc, hors de toute zone
	for some: Vector4i in trees.trees(world.shape, 40, 40):
		if some.w - some.z > tree.w - tree.z and not server._keeps_tree(server.get_player(WS.SERVER_PEER_ID), Felling.read(world.shape, world.edits, some)):
			tree = some
	var n := tree.w - tree.z
	var foot: Vector3i = trees.log_at(tree, 0)
	var cell := Entames.cellule_de(tree)
	player.global_position = Vector3(tree.x + 2.5, tree.z + 0.5, tree.y + 0.5)
	await until(func() -> bool: return world.is_block_loaded(Vector3i(tree.x, tree.w, tree.y)) and forest.is_idle())
	for p in ForetView.blocs_de(world.shape, tree):
		server._set_block(p, world.shape.block_at(p.x, p.y, p.z))
	var tried := 0
	var missed := ""
	for k in range(1, n - 1):
		server._set_block(trees.log_at(tree, n - k), Blocks.AIR)
		await until(func() -> bool: return forest.entames.au_repos() and forest.entames._arbres.has(cell) and forest.entames._arbres[cell]["f"].log_count() == n - k)
		for a in 6:
			var eye := Vector3(tree.x + 0.5, tree.z + 0.6, tree.y + 0.5) + Vector3(cos(TAU * a / 6.0), 0.0, sin(TAU * a / 6.0)) * 1.6
			for h in range(3, n * 5):
				var dir := (Vector3(tree.x + 0.5, tree.z + h * 0.2, tree.y + 0.5) - eye).normalized()
				var hit := forest.aim(eye, dir, 6.0)
				if hit.is_empty():
					continue
				var at := eye + dir * forest.distance_dessin(forest._entier(cell), eye, dir)
				if forest._face >= forest.entames._arbres[cell]["faces"] or Vector2(at.x - tree.x - 0.5, at.z - tree.y - 0.5).length() > 0.6:
					continue # une feuille devant, une branche
				tried += 1
				var p: Vector3i = hit["position"]
				if world.get_block(p) != Blocks.LOG or p.y >= tree.z + n - k:
					missed += " %d pris, à %.1f : %s ;" % [k, at.y - tree.z, p - foot]
	t.check(tried > 60 and missed.is_empty(), "%d regards sur le tronc, à toute hauteur : toujours un rondin qui reste%s" % [tried, missed.left(300)])
	# Ce qu'on tient ne le peint pas, sur une encoche ; ailleurs, si.
	var sp := server.get_player(WS.SERVER_PEER_ID)
	sp.inventory.add(Blocks.LOG, 4)
	server._send_inventory(sp)
	it.select_slot(0)
	it.assign_to_selected(Blocks.LOG)
	it.target = foot
	it.target_place = foot + Vector3i(0, 0, 2)
	t.check(it.held_block() == Blocks.LOG and it.can_place_held(), "un rondin en main, qui se poserait là")
	it._show_marker(foot + Vector3i(0, 0, 1), null, Vector3.FORWARD)
	t.check(it._aims_notch() and it._marker.visible and it._marker._shown[3] == null, "sur un tronc entaillé : pas de lavis, l'encoche se voit")
	for p in ForetView.blocs_de(world.shape, tree):
		server._set_block(p, world.shape.block_at(p.x, p.y, p.z))
	await until(func() -> bool: return forest.entames.au_repos() and not forest.entames.a(cell))
	it._show_marker(foot + Vector3i(0, 0, 1), null, Vector3.FORWARD)
	t.check(not it._aims_notch() and it._marker._shown[3] != null, "sur un arbre intact : le lavis, comme partout")
	# Ce qui le retient se dit.
	hud.lessons.reset()
	t.check(it.tree_word() == "" and not hud.hint_text().contains("tombera"), "un arbre comme un autre : rien (« %s »)" % hud.hint_text())
	var roof: Vector3i = trees.log_at(tree, n) + Vector3i.UP
	server._set_block(roof, Blocks.PLANKS)
	it._zones_until = 0
	t.check(it.tree_word() == BlockInteraction.TREE_CARRIES_TEXT and hud.hint_text().contains(BlockInteraction.TREE_CARRIES_TEXT) and hud.hint()[0]["keys"] == ["break_block"], "un toit dessus : on le sait, et l'on peut prendre (« %s »)" % hud.hint_text())
	it.target = Felling.read(world.shape, world.edits, tree).leaves[0]
	t.check(it.tree_word() == "", "une feuille : rien à en dire")
	it.target = foot
	server._set_block(roof, Blocks.AIR)
	it._zones_until = 0
	t.check(it.tree_word() == "", "repris : plus rien")
	var other := ServerPlayer.new(44, "Zoé", "")
	other.key = "zoe"
	var base := server.bases.create(other, Vector3i(tree.x + 2 + WS.BASE_ZONE_HALF, tree.z, tree.y))
	server._broadcast_base(base)
	it._zones_until = 0
	t.check(it.tree_word() == BlockInteraction.TREE_KEPT_TEXT and hud.hint_text().contains(BlockInteraction.TREE_KEPT_TEXT), "sa couronne chez Zoé : on le sait (« %s »)" % hud.hint_text())
	# Ce que l'on ôte chez soi, ce coup-là : le bloc visé, comme le serveur, et rien d'autre.
	t.check(it._keeps_tree(Felling.read(world.shape, world.edits, tree)) == server._keeps_tree(sp, Felling.read(world.shape, world.edits, tree)), "son jeu et le serveur sont d'accord")
	it.target = trees.log_at(tree, 1)
	server.players.erase(WS.SERVER_PEER_ID) # le serveur ne répond pas encore : ce que l'on voit est deviné
	it._new_press()
	it._held_action = BlockInteraction.HELD_BREAK
	it.try_break()
	t.check(it._asked.back()["pos"] == it.target and it._held_action == BlockInteraction.HELD_BREAK, "deviné : le bloc visé, pas le haut du tronc (%s)" % [it._asked])
	# Libre de nouveau, à la hache : l'arbre s'en va chez lui dès l'appui, et le bouton se relâche
	# sans attendre la réponse.
	server.players[WS.SERVER_PEER_ID] = sp
	server.bases.remove(base.id)
	t._game.receive_base_removed(base.id)
	for p in ForetView.blocs_de(world.shape, tree):
		server._set_block(p, world.shape.block_at(p.x, p.y, p.z))
	sp.inventory.add_item("waystone:axe")
	server._send_inventory(sp)
	it._zones_until = 0
	it.target = foot
	server.players.erase(WS.SERVER_PEER_ID)
	it._new_press()
	it._held_action = BlockInteraction.HELD_BREAK
	it.try_break()
	t.check(it._held_action == BlockInteraction.HELD_NONE, "il va tomber : le bouton est relâché avant même la réponse")
	server.players[WS.SERVER_PEER_ID] = sp
	it.set_physics_process(true)
	player.set_physics_process(true)
	t._stop_game()
	t._cleanup_test_world() # sa hache et sa base ne regardent pas les autres essais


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
