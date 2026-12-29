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
	t._test("vie sous l'eau : la carte se lit pareil partout", _test_channels)
	t._test("vie sous l'eau : un trou à sec n'est pas un fond", _test_dry_hole)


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


## Ce qu'un shader sait faire et qu'Expression ne sait pas ; ses propres fonctions, ca_….
class Glsl:
	var corps := {} # nom -> [paramètre, expression]

	func step(bord: float, x: float) -> float:
		return 1.0 if x >= bord else 0.0

	func ca_remue(g: float) -> float:
		return lit("ca_remue", g)

	func ca_fond(k: Color) -> float:
		return lit("ca_fond", k)

	func lit(nom: String, valeur: Variant) -> float:
		var e := Expression.new()
		if e.parse(corps[nom][1], [corps[nom][0]]) != OK:
			return NAN
		var out: Variant = e.execute([valeur], self)
		return NAN if e.has_execute_failed() else float(out)


## La table des canaux n'a qu'une définition : ce que carte.gd lit d'un point, les shaders
## le lisent aussi, et aucun ne lit une densité à la main.
func _test_channels() -> void:
	var texte := FileAccess.get_file_as_string(PEINT + "carte.gdshaderinc")
	var glsl := Glsl.new()
	for m in RegEx.create_from_string("(?s)float (ca_\\w+)\\((?:vec4|float) (\\w)\\) \\{\\s*return (.*?);").search_all(texte):
		glsl.corps[m.get_string(1)] = [m.get_string(2), m.get_string(3).replace("CA_REMUE", "(%f)" % carte.LISIERE).replace("CA_FOND", "(%f)" % carte.FOND)]
	t.check(texte.contains("const float CA_REMUE = %.1f;" % carte.LISIERE) and texte.contains("const float CA_FOND = %.1f;" % carte.FOND) and glsl.corps.size() == 8,
		"les mêmes seuils des deux côtés (%d lectures)" % glsl.corps.size())
	var ecart := {}
	for r: float in [-9.0, -1.2, -0.7, -0.6, -0.3, 0.0, 0.4, 3.0]:
		for g: float in [carte.REMUE, -1.0, -0.6, -0.1, 0.0, 0.35, 1.0, carte.SUR_MOTTE]:
			for b: float in [-0.7, carte.DOUCE, 0.0, 0.4, 1.0]:
				var k := Color(r, g, b, -3.0)
				for ici: Array in [["ca_pre", carte.pre(k)], ["ca_foret", carte.foret(k)], ["ca_noye", float(carte.noye(k))],
						["ca_herbier", carte.herbier(k)], ["ca_massif", carte.massif(k)], ["ca_douce", float(carte.douce(k))]]:
					var lu := glsl.lit(ici[0], k)
					if not is_equal_approx(lu, ici[1]):
						ecart[ici[0]] = "%s : %s et %s" % [k, lu, ici[1]]
				if not is_equal_approx(glsl.ca_remue(g), float(carte.remue(k))):
					ecart["ca_remue"] = g
	t.check(ecart.is_empty(), "un point se lit pareil en GDScript et dans un shader %s" % [ecart])
	var crus := []
	var brut := RegEx.create_from_string("-\\s*(k|lu)\\.g\\b|\\b(k|lu)\\.b\\b")
	for f in DirAccess.get_files_at(PEINT):
		if f.begins_with("carte.") or not f.get_extension() in ["gdshader", "gdshaderinc"]:
			continue
		var s := FileAccess.get_file_as_string(PEINT + f)
		if s.contains("uniform sampler2D carte ") and brut.search(s) != null:
			crus.append(f)
	t.check(crus.is_empty(), "un shader passe par ca_… (%s)" % [crus])
	var k: Color = carte.mer(-4.0, Vector2(0.6, -0.3), -9.0)
	t.check(is_equal_approx(carte.herbier(k), 0.6) and is_equal_approx(carte.massif(k), 0.3) and carte.douce(k) and carte.noye(k) and carte.pre(k) == 0.0, "écrit par mer, relu tel quel")


## L'eau ne coule pas : creusée plus bas que la mer, la grève reste à sec. La carte l'y dit
## remuée, jamais noyée ; et de la terre remuée au pied d'un rocher le reste.
func _test_dry_hole() -> void:
	var shape := WorldShape.new(GRAINE)
	var avant: Image = _carte(ChunkEdits.new())["image"]
	var ou := Vector2i.ZERO
	for z in range(8, carte.COTE - 8):
		for x in range(8, carte.COTE - 8):
			var p := ANSE + Vector2i(x, z)
			if ou == Vector2i.ZERO and shape.surface_height(p.x, p.y) == WS.SEA_LEVEL + 1 and avant.get_pixel(x + 2, z).a < 0.0:
				ou = Vector2i(x, z)
	t.check(ou != Vector2i.ZERO, "une grève au ras de l'eau")
	var edits := ChunkEdits.new()
	for d in 25:
		for y in 2: # plus profond, la carte garde la hauteur du bord
			var q := Vector3i(ANSE.x + ou.x + d % 5 - 2, WS.SEA_LEVEL - y, ANSE.y + ou.y + d / 5 - 2)
			if shape.surface_height(q.x, q.z) > WS.SEA_LEVEL:
				edits.set_block(q, Blocks.AIR, shape.block_at(q.x, q.y, q.z))
	var out := {}
	var rocher := {"pos": Vector3i(ANSE.x + ou.x + 4, WS.SEA_LEVEL + 1, ANSE.y + ou.y), "heading": 0, "rank": 0}
	carte._peindre(shape, edits, ANSE, out, [rocher] as Array[Dictionary])
	var k := (out["image"] as Image).get_pixel(ou.x, ou.y)
	t.check(k.r < -0.5 and carte.remue(k) and not carte.noye(k) and carte.herbier(k) == 0.0 and carte.massif(k) == 0.0, "au fond du trou : de la terre remuée (%s)" % k)
	var perdues := 0
	var verts := 0 # ce que ca_net (carte.gdshaderinc) efface autour d'un trou : rien
	for d in 49:
		var v := (out["image"] as Image).get_pixel(ou.x + d % 7 - 3, ou.y + d / 7 - 3)
		verts += int(carte.herbier(v) > 0.0 or carte.massif(v) > 0.0)
	t.check(verts == 0, "rien ne pousse contre le trou (%d cases)" % verts)
	for d in 25:
		var p := ANSE + ou + Vector2i(d % 5 - 2, d / 5 - 2)
		var v := (out["image"] as Image).get_pixel(p.x - ANSE.x, p.y - ANSE.y)
		perdues += int(shape.surface_height(p.x, p.y) == WS.SEA_LEVEL + 1 and not carte.remue(v))
	t.check(perdues == 0, "près d'un rocher aussi (%d cases perdues)" % perdues)
