extends RefCounted
## Tests du dessin de l'arbre qu'on coupe (client/allure/foret.gd, taille.gd, chute.gd), appelés
## par tests/run_tests.gd dont ils emploient les outils (`t`), avec les arbres d'essai de
## tests/tree_tests.gd (`trees`). --only=arbre.

var t: Object
var trees: Object


func _init(tests: Object) -> void:
	t = tests
	trees = load("res://tests/tree_tests.gd").new(tests)


func run() -> void:
	t._test("arbre coupé : son dessin reste le sien", _test_drawing)


func _test_drawing() -> void:
	var shape := WorldShape.new(t.TEST_SEED)
	var tree: Vector4i = trees.trees(shape)[0]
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
	trees.take(shape, edits, [trees.log_at(tree, n - 1)])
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
	trees.take(shape, edits, [f.leaves[0]])
	var less: ArbreTaille = cut.call(edits)
	t.check(leaves.call(less) != leaves.call(whole), "une feuille prise : un creux")
	# La souche : rien au-dessus d'un bloc ; plus rien : aucun dessin.
	trees.take(shape, edits, f.cells().filter(func(p: Vector3i) -> bool: return p != trees.log_at(tree, 0)))
	var stump: ArbreTaille = cut.call(edits)
	var top := -INF
	for p in stump.pos:
		top = maxf(top, p.y)
	t.check(not stump.est_vide() and top <= 1.001, "la souche : un bloc de haut (%.2f)" % top)
	trees.take(shape, edits, [trees.log_at(tree, 0)])
	t.check((cut.call(edits) as ArbreTaille).est_vide(), "la souche prise : plus rien de lui")
