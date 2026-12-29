extends RefCounted
## Tests de la vie sous l'eau (client/allure/peint : carte.gd, fonds.gd, bancs.gd), appelés
## par tests/run_tests.gd dont ils emploient les outils (`t`). --only="sous l'eau".

const PEINT := "res://client/allure/peint/"
const GRAINE := 183137
const ANSE := Vector2i(820, 1104) - Vector2i.ONE * 128 # coin d'une carte qui montre une anse

var t: Object
var carte: GDScript = load(PEINT + "carte.gd")
var fonds: GDScript = load(PEINT + "fonds.gd")
var bancs: GDScript = load(PEINT + "bancs.gd")


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("vie sous l'eau : des jardins et du sable nu", _test_gardens)
	t._test("vie sous l'eau : rien près de ce qu'on bâtit", _test_clear)
	t._test("vie sous l'eau : les bancs de poissons", _test_shoals)
	t._test("vie sous l'eau : ce que ça coûte", _test_budgets)


func _carte(edits: ChunkEdits) -> Dictionary:
	var out := {}
	carte._peindre(WorldShape.new(GRAINE), edits, ANSE, out)
	return out


func _test_gardens() -> void:
	var a := _carte(ChunkEdits.new())
	var b := _carte(ChunkEdits.new())
	var img: Image = a["image"]
	t.check(img.get_data() == (b["image"] as Image).get_data() and a["jardins"] == b["jardins"], "même seed, mêmes jardins")
	var nu := 0
	var herbe := 0
	var massif := 0
	var ailleurs := 0
	var manque := 0
	for z in carte.COTE:
		for x in carte.COTE:
			var c := img.get_pixel(x, z)
			if c.r >= -0.5: # à terre, l'herbe des prés comme avant
				ailleurs += int(c.g < 0.0 or c.b < 0.0)
				continue
			if c.r > -14.0:
				nu += int(c.g > -0.05 and absf(c.b) < 0.05)
				herbe += int(c.g < -0.3)
				massif += int(absf(c.b) > 0.3)
			elif c.r < -23.0:
				ailleurs += int(c.g != 0.0 or c.b != 0.0)
			if (c.g < 0.0 or c.b != 0.0) and not a["jardins"].has(Vector2i(floori((ANSE.x + x) / 16.0), floori((ANSE.y + z) / 16.0))):
				manque += 1
	var tout := nu + herbe + massif
	t.check(ailleurs == 0, "rien à terre, rien au large, où le fond ne se voit pas (%d)" % ailleurs)
	t.check(manque == 0, "chaque jardin a son carré dessiné (%d sans)" % manque)
	t.check(herbe > tout / 12 and massif > tout / 20 and nu > tout / 5, "des herbiers, des massifs, et du sable nu entre eux (%d, %d, %d)" % [herbe, massif, nu])


func _test_clear() -> void:
	var img: Image = _carte(ChunkEdits.new())["image"]
	var ou := Vector2i.ZERO
	for z in range(8, carte.COTE - 8):
		for x in range(8, carte.COTE - 8):
			if img.get_pixel(x, z).g < -0.6 and ou == Vector2i.ZERO:
				ou = Vector2i(x, z)
	t.check(ou != Vector2i.ZERO, "un herbier dans l'anse")
	var shape := WorldShape.new(GRAINE)
	var p := ANSE + ou
	var sol := shape.surface_height(p.x, p.y)
	for cas: Array in [["un bloc posé au fond", Vector3i(p.x, sol, p.y), Blocks.PLANKS], ["un trou creusé", Vector3i(p.x, sol - 1, p.y), Blocks.WATER]]:
		var edits := ChunkEdits.new()
		edits.set_block(cas[1], cas[2], shape.block_at(cas[1].x, cas[1].y, cas[1].z))
		var apres: Image = _carte(edits)["image"]
		var reste := 0
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var c := apres.get_pixel(ou.x + dx, ou.y + dz)
				reste += int(c.g < 0.0 or c.b != 0.0)
		t.check(reste == 0 or cas[2] == Blocks.WATER and apres.get_pixel(ou.x, ou.y).g >= 0.0, "%s : plus rien autour (%d cases)" % [cas[0], reste])
	# Tout de suite, avant la carte refaite.
	var c: Node = carte.new()
	c._image = img.duplicate()
	c.coin = ANSE
	t.check(c._retoucher(Vector3i(p.x, sol - 1, p.y)) and c._image.get_pixel(ou.x, ou.y).g == 0.0 and c._image.get_pixel(ou.x + 1, ou.y).g >= 0.0, "un bloc pris au fond : l'herbier s'en va aussitôt")
	c._image = img.duplicate()
	t.check(not c._retoucher(Vector3i(p.x, sol + 9, p.y)), "un bloc loin au-dessus n'y change rien")
	c.free()


func _test_shoals() -> void:
	var shape := WorldShape.new(GRAINE)
	var vide := ChunkEdits.new()
	var ici := Vector2(824.0, 1108.0)
	var a: Array = bancs.autour(shape, vide, ici, 60.0)
	t.check(a == bancs.autour(shape, vide, ici, 60.0) and a.size() >= 3, "mêmes bancs à chaque fois, et il y en a près de l'anse (%d)" % a.size())
	var mal := 0
	var sortes := {}
	for k in 60:
		for b: Dictionary in bancs.autour(shape, vide, Vector2(200.0 + 28.0 * k, 1100.0), 30.0):
			sortes[b["sorte"]] = true
			var m: Vector3 = b["milieu"]
			mal += int(m.y > WS.SEA_LEVEL - 1.0 or m.y < shape.surface_height(floori(m.x), floori(m.z)) + 0.4)
	t.check(mal == 0 and sortes.size() == bancs.BANCS.size(), "toutes les sortes, jamais hors de l'eau ni dans le sol (%d mal placés, %d sortes)" % [mal, sortes.size()])
	var m: Vector3 = a[0]["milieu"]
	var edits := ChunkEdits.new()
	var q := Vector3i(floori(m.x), WS.SEA_LEVEL - 1, floori(m.z))
	edits.set_block(q, Blocks.PLANKS, shape.block_at(q.x, q.y, q.z))
	t.check(not bancs.autour(shape, edits, ici, 60.0).any(func(b: Dictionary) -> bool: return b["milieu"] == m), "on bâtit dans l'eau : le banc va ailleurs")
	var plus := 0
	for q_: String in WS.QUALITY_LEVELS:
		for k in 120:
			var n := 0
			for b: Dictionary in bancs.autour(shape, vide, Vector2(300.0 + 113.0 * (k % 12), 300.0 + 137.0 * (k / 12)), float(WS.PEINT_PRESETS[q_]["bancs"]) + bancs.MARGE):
				n += bancs.combien(b, float(WS.PEINT_PRESETS[q_]["poissons"]))
			plus = maxi(plus, n)
	t.check(plus <= bancs.MAX, "tous les bancs à portée ont leur place (%d poissons sur %d)" % [plus, bancs.MAX])


func _test_budgets() -> void:
	var avant := {}
	for q: String in [WS.QUALITY_LOW, WS.QUALITY_MEDIUM, WS.QUALITY_HIGH]:
		var r: Dictionary = WS.PEINT_PRESETS[q]
		var herbier: Array = r["herbier"]
		var suite := float(herbier[0][3]) == 0.0 and float(herbier[-1][4]) >= (r["fonds"] as Vector2).y
		for i in range(1, herbier.size()):
			suite = suite and herbier[i][3] == herbier[i - 1][4]
		t.check(suite, "%s : les rangs d'herbiers se suivent jusqu'au bout" % q)
		var cout := {"herbier": _triangles(herbier), "fonds": (r["fonds"] as Vector2).y}
		for cle: String in ["laminaires", "massifs", "bancs", "poissons", "grains", "rayons"]:
			cout[cle] = float(r[cle])
		if not avant.is_empty():
			t.check(cout.keys().all(func(k: String) -> bool: return avant[k] < cout[k]), "%s : plus garni que le réglage d'avant (%s)" % [q, cout])
		avant = cout
	t.check(PasseurMesh.mesh_triangles(bancs.poisson()) <= 90, "un poisson : peu de triangles (%d)" % PasseurMesh.mesh_triangles(bancs.poisson()))
	for k in 4:
		var n := PasseurMesh.mesh_triangles(fonds.bouquet(k))
		t.check(n > 100 and n <= 900, "bouquet %d : %d triangles" % [k, n])
	var pads := PasseurMesh.mesh_triangles(fonds.nenuphar())
	t.check(pads < 160, "nénuphars : %d triangles" % pads)


func _triangles(rangs: Array) -> float:
	var total := 0.0
	for n: Array in rangs:
		total += float(n[0]) * float(n[1]) * (2.0 * float(n[2]) - 1.0) * PI * (float(n[4]) * float(n[4]) - float(n[3]) * float(n[3])) / 256.0
	return total
