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
	t._test("vie sous l'eau : chaque jardin assez profond a son banc, en « basse » aussi", _test_garden_shoals)
	t._test("vie sous l'eau : tous voient les mêmes poissons au même endroit", _test_shared_clock)
	t._test("vie sous l'eau : un banc va d'un même côté", _test_shoal_heading)
	t._test("vie sous l'eau : ce qui écarte un banc", _test_scare)
	t._test("vie sous l'eau : la nage est la même dans le shader et ici", _test_same_swim)
	t._test("vie sous l'eau : ce que ça coûte", _test_budgets)
	t._test("vie sous l'eau : la carte se lit pareil partout", _test_channels)
	t._test("vie sous l'eau : un trou à sec n'est pas un fond", _test_dry_hole)
	t._test("vie sous l'eau : la surface passée dans les deux sens, et la partie quittée dessous", _test_surface)
	t._test("vie sous l'eau : rien de tout cela avec les cubes", _test_cubes)
	t._test("vie sous l'eau : la mer du large commence où finit celle d'ici, sans trou", _test_far_sea)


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


## Là où il y a de quoi faire un jardin sous assez d'eau, on voit un banc sans sortir de
## l'herbe, dans chaque réglage, et jamais un poisson seul.
func _test_garden_shoals() -> void:
	var shape := WorldShape.new(GRAINE)
	var bruits: Array[FastNoiseLite] = carte.bruits(shape)
	var jardins := 0
	var sans := []
	var seuls := 0
	for k in 400:
		var case := Vector2i(6 + (k % 20) * 4, 6 + (k / 20) * 4)
		var points := 0
		for i in 11 * 11:
			var p: Vector2i = case * int(bancs.CASE) + Vector2i(i % 11, i / 11) * 2
			var c := shape.column(p.x, p.y)
			var prof := float(WS.SEA_LEVEL - c.x)
			if prof < bancs.FOND_MIN or prof > 22.0:
				continue
			var pente := 0.0
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				pente = maxf(pente, absf(shape.surface_height(p.x + d.x, p.y + d.y) - shape.surface_height(p.x - d.x, p.y - d.y)) * 0.5)
			var j: Vector2 = carte.jardin(bruits, p, c, prof, pente)
			points += int(maxf(j.x, j.y) >= 0.5) # galets d'une mare : j.y négatif, pas un jardin
		if points < 14: # un septième du carré : un jardin, pas une touffe
			continue
		jardins += 1
		var du_lieu: Array = bancs.bancs_de(shape, bruits, case).filter(func(b: Dictionary) -> bool: return b["sorte"] != bancs.Sorte.ARGENTIN)
		if du_lieu.is_empty():
			sans.append(case)
			continue
		var m: Vector3 = du_lieu[0]["milieu"]
		for q: String in WS.QUALITY_LEVELS:
			var r: Dictionary = WS.PEINT_PRESETS[q]
			seuls += int(bancs.combien(du_lieu[0], float(r["poissons"])) < bancs.MOINS or float(r["bancs"]) < 12.0)
		var ici: Array = bancs.autour(shape, ChunkEdits.new(), Vector2(m.x, m.z), 1.0)
		seuls += int(ici.is_empty())
	t.check(jardins >= 12 and sans.is_empty(), "%d jardins sous %.1f blocs d'eau et plus, chacun son banc (sans : %s)" % [jardins, bancs.FOND_MIN, sans])
	t.check(seuls == 0, "cinq poissons au moins, dans les trois réglages (%d fautes)" % seuls)


## Deux joueurs arrivés à deux moments, à deux cadences, chacun avec l'heure qu'il reçoit.
func _test_shared_clock() -> void:
	var tous: Array = bancs.autour(WorldShape.new(GRAINE), ChunkEdits.new(), Vector2(824.0, 1108.0), 60.0)
	var depart := 37.0 + 0.31 # jours
	var fin := 140.0 # s
	var heures := []
	for gens: Array in [[0.0, 1.0 / 60.0, 0.0], [96.7, 1.0 / 23.0, 0.012]]: # arrivée, une image, retard de l'heure reçue
		var h := NAN
		var s: float = gens[0]
		while s < fin - 0.0001:
			var pas := minf(gens[1], fin - s)
			s += pas
			h = bancs.a_l_heure(h, depart + (s - float(gens[2])) / WS.DAY_LENGTH, pas)
		heures.append(h)
	var pire := 0.0
	var poissons := 0
	for b: Dictionary in tous:
		var n: int = bancs.combien(b, 0.6)
		for i in n:
			poissons += 1
			pire = maxf(pire, (bancs.place(b, i, n, heures[0])[0] as Vector3).distance_to(bancs.place(b, i, n, heures[1])[0]))
	t.check(poissons > 30 and pire < 0.05, "%d poissons, au pire à %.3f bloc l'un de l'autre" % [poissons, pire])
	# Au pli de l'horloge, et quand l'heure reçue avance d'un coup.
	var saut := 0.0
	var h: float = WS.FISH_CYCLE - 1.0
	var monde: float = (WS.FISH_CYCLE * 5.0 - 1.0) / WS.DAY_LENGTH
	var plies := 0
	for k in 180:
		var pas := 1.0 / 60.0
		monde += pas / WS.DAY_LENGTH
		if k == 90:
			monde += 1.5 / WS.DAY_LENGTH
		var apres: float = bancs.a_l_heure(h, monde, pas)
		plies += int(apres < h)
		for b: Dictionary in tous:
			saut = maxf(saut, (bancs.place(b, 0, 8, h)[0] as Vector3).distance_to(bancs.place(b, 0, 8, apres)[0]))
		h = apres
	t.check(plies == 1 and saut < 0.06, "l'horloge se replie sans que rien ne saute (%.3f bloc en une image)" % saut)
	t.check(absf(bancs.retard(10.0, 25.0 / WS.DAY_LENGTH) - 15.0) < 0.001 and absf(bancs.retard(WS.FISH_CYCLE - 2.0, 3.0 / WS.DAY_LENGTH) - 5.0) < 0.001, "son retard se compte par le plus court")
	# Une nuit que l'on dort : effacés, puis de nouveau là, à l'heure ; l'heure arrêtée : ils nagent.
	var qui := Node3D.new()
	var jeu := _Jeu.new(qui)
	var b: Node = bancs.new()
	b.jeu = jeu
	b.matiere = ShaderMaterial.new()
	var moins := [1.0, 1.0]
	for essai in 2:
		jeu.sky.running = essai == 1
		for k in 1200:
			if essai == 1:
				jeu.sky.time += (1.0 / 60.0 + (300.0 if k == 60 else 0.0)) / WS.DAY_LENGTH
			b._a_l_heure(1.0 / 60.0)
			moins[essai] = minf(moins[essai], b._la)
		b._heure = NAN if essai == 0 else b._heure
	t.check(moins == [1.0, 0.0] and b._la == 1.0 and absf(bancs.retard(b._heure, jeu.sky.time)) < 0.1, "l'heure saute : ils s'effacent, puis reviennent à l'heure ; elle s'arrête : ils restent (%s)" % [moins])
	b.free()
	jeu.free()
	qui.free()


## Le cap de chacun est celui du banc, à vingt degrés près, et c'est là qu'il va.
func _test_shoal_heading() -> void:
	var pire := 0.0
	var recule := 0
	var pas := 0
	var serre := 0.0
	for b: Dictionary in bancs.autour(WorldShape.new(GRAINE), ChunkEdits.new(), Vector2(824.0, 1108.0), 60.0):
		var n: int = bancs.combien(b, 1.0)
		for k in 24:
			var h := 700.0 * k + 13.0
			var cap: Vector2 = bancs.place(b, -1, n, h)[1]
			var milieu: Vector3 = bancs.place(b, -1, n, h)[0]
			for i in n:
				var ici: Array = bancs.place(b, i, n, h)
				var va: Vector3 = bancs.place(b, i, n, h + 0.4)[0] - ici[0]
				pire = maxf(pire, absf(rad_to_deg(cap.angle_to(ici[1]))))
				recule += int(Vector2(va.x, va.z).dot(cap) < 0.0)
				serre = maxf(serre, (ici[0] as Vector3).distance_to(milieu))
				pas += 1
	t.check(pas > 1000 and pire <= 20.1, "à %.1f degrés du banc au plus" % pire)
	t.check(recule < pas / 25, "ils nagent vers l'avant (%d à reculons sur %d)" % [recule, pas])
	t.check(serre < 4.0, "un banc se tient ensemble (%.1f blocs au plus)" % serre)


func _test_scare() -> void:
	t.check(is_equal_approx(bancs.fuite(0.0, 0.0), 1.5) and is_equal_approx(bancs.fuite(0.0, 3.0), 0.6) and bancs.fuite(0.0, 9.0) == bancs.fuite(0.0, 3.0), "immobile depuis trois secondes : ils viennent à 0,6 bloc")
	t.check(is_equal_approx(bancs.fuite(2.7, 0.0), 1.5) and is_equal_approx(bancs.fuite(1.0, 0.0), 1.5), "à la nage ordinaire : un bloc et demi")
	t.check(is_equal_approx(bancs.fuite(3.0, 0.0), 3.0) and is_equal_approx(bancs.fuite(6.0, 0.0), 3.0), "en se pressant : trois blocs")
	t.check(is_equal_approx(WS.PLAYER_WALK_SPEED * WS.SWIM_SPEED_FACTOR, 2.7) and WS.SWIM_UP_SPEED >= bancs.VITE and WS.SWIM_DOWN_SPEED >= bancs.VITE, "les allures du nageur sont celles-là")
	# Il passe, puis s'arrête : le banc s'ouvre, et se referme derrière lui.
	var qui := Node3D.new()
	var b: Node = bancs.new()
	var jeu := _Jeu.new(qui)
	b.jeu = jeu
	b.matiere = ShaderMaterial.new()
	t.root.add_child(qui)
	var rayons := []
	qui.position = Vector3(500.0, WS.SEA_LEVEL - 4.0, 500.0)
	for k in 420:
		if k < 90:
			qui.position.x += 3.5 / 60.0
		b._nageurs(1.0 / 60.0)
		rayons.append((b.matiere.get_shader_parameter("nageurs")[0] as Vector4).w)
	var v: Vector4 = b.matiere.get_shader_parameter("nageurs")[0]
	t.check(rayons[89] > 2.7 and rayons[150] < rayons[89] and rayons[419] < 0.75, "le rayon suit sa nage : %.2f, %.2f, puis %.2f" % [rayons[89], rayons[150], rayons[419]])
	t.check(v.y > qui.position.y and v.y < qui.position.y + 0.3, "compté depuis ses pieds")
	qui.position.y = WS.SEA_LEVEL + 2.0
	b._nageurs(1.0 / 60.0)
	t.check((b.matiere.get_shader_parameter("nageurs")[0] as Vector4).w == 0.0 and b._avant.is_empty(), "sorti de l'eau, il n'écarte plus rien")
	b.free()
	jeu.free()
	qui.free()


class _Ciel extends RefCounted:
	var time := 3.4
	var running := true


class _Jeu extends Node:
	var local_player: Node3D
	var remote_players := {}
	var sky := _Ciel.new()

	func _init(qui: Node3D) -> void:
		local_player = qui


## poisson.gdshader dessine ce que `place` calcule : mêmes boucles, mêmes nombres.
func _test_same_swim() -> void:
	var texte := FileAccess.get_file_as_string(PEINT + "poisson.gdshader")
	var pire := 0.0
	var lues := 0
	for m in RegEx.create_from_string("(?s)vec3 (boucle|allant)\\(float u, float ph\\) \\{\\s*return (.*?);").search_all(texte):
		var e := Expression.new()
		t.check(e.parse(m.get_string(2).replace("vec3(", "Vector3("), ["u", "ph"]) == OK, "%s se lit" % m.get_string(1))
		lues += 1
		for k in 40:
			var u := k * 1.7 - 20.0
			var ph := k * 0.41
			pire = maxf(pire, (e.execute([u, ph]) as Vector3).distance_to(bancs.boucle(u, ph) if m.get_string(1) == "boucle" else bancs.allant(u, ph)))
	t.check(lues == 2 and pire < 0.0001, "les mêmes boucles (%.5f)" % pire)
	var manque := ["/ %.1f;" % WS.FISH_CYCLE, "CORPS = %.1f;" % (bancs.CORPS.y - bancs.CORPS.x), "-%.3f, %.3f)" % [bancs.COTE_A_COTE, bancs.COTE_A_COTE], "2406.0 * TOUR", "3094.0 * TOUR", "3781.0 * TOUR", "2750.0 * TOUR"].filter(
		func(m: String) -> bool: return not texte.contains(m))
	t.check(manque.is_empty(), "les mêmes nombres (%s)" % [manque])
	# Le cap est bien le sens de la boucle.
	for k in 20:
		var u := k * 0.77
		var d: Vector3 = (bancs.boucle(u + 0.001, 2.0) - bancs.boucle(u - 0.001, 2.0)) / 0.002
		pire = maxf(pire, d.distance_to(bancs.allant(u, 2.0)))
	t.check(pire < 0.01, "on regarde où l'on va (%.4f)" % pire)


func _test_budgets() -> void:
	var avant := {}
	for q: String in [WS.QUALITY_LOW, WS.QUALITY_MEDIUM, WS.QUALITY_HIGH]:
		var r: Dictionary = WS.PEINT_PRESETS[q]
		var herbier: Array = r["herbier"]
		var suite := float(herbier[0][3]) == 0.0 and float(herbier[-1][4]) >= (r["fonds"] as Vector2).y
		for i in range(1, herbier.size()):
			suite = suite and herbier[i][3] == herbier[i - 1][4]
		t.check(suite, "%s : les rangs d'herbiers se suivent jusqu'au bout" % q)
		t.check(herbier.all(func(n: Array) -> bool: return float(n[4]) - float(n[3]) > fonds.RELAIS), "%s : chaque rang a la place de se fondre dans le suivant" % q)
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
	var f: Node3D = fonds.new()
	f._semis.append(fonds._semer_quart(fonds._ruban(3, 1, 0.15), 100))
	f._semis_grandes = fonds._semer_par_touffes(fonds._ruban(6, 8, 0.095, true), 10, 4, 0.9)
	f._eclaircir(false)
	t.check(f._semis[0].visible_instance_count == 60 and f._semis_grandes.visible_instance_count == 6, "du bord, une part des touffes seulement")
	f._eclaircir(true)
	t.check(f._semis[0].visible_instance_count == -1 and f._semis_grandes.visible_instance_count == -1, "sous l'eau, toutes")
	f.free()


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


## La caméra passe sous la mer, en ressort, y retourne, et la partie se ferme : la partie
## d'après, et le menu, voient la mer d'en haut.
func _test_surface() -> void:
	var player: Player = await t._start_game()
	t.check(player != null, "la partie commence")
	if player == null:
		return
	var allure: Object = VisualSettings.allure()
	t.check(allure.bancs is MultiMeshInstance3D and allure.fonds is Node3D, "des bancs et des jardins dans la partie")
	var eau: ShaderMaterial = allure.matiere_eau()
	var filme := Camera3D.new()
	t._game.add_child(filme)
	filme.make_current()
	var large := _large(t._game.world.shape)
	var vu := []
	for haut: float in [3.0, -2.0, 3.0, -2.0]:
		filme.global_position = Vector3(large.x + 0.5, WS.SEA_LEVEL + haut, large.y + 0.5)
		allure._sous_l_eau()
		vu.append([eau.shader.resource_path.get_file(), allure.prairie.visible, allure.graines.visible])
	var dehors := ["eau.gdshader", true, true]
	var dedans := ["eau_dessous.gdshader", false, false]
	t.check(vu == [dehors, dedans, dehors, dedans], "la surface passée dans les deux sens (%s)" % [vu])
	_test_near_bottom(t._game.world)
	t._stop_game()
	t.check(eau.shader.resource_path.get_file() == "eau.gdshader" and not allure._dans_l_eau, "partie quittée sous l'eau : la mer redevient ce qu'elle est à terre")


## Au ras du fond montré, qui passe souvent plus bas que le dessus des blocs : là se pose la
## caméra de dos. On y est sous l'eau ; un peu plus bas, dans le sol ; dans un trou à sec du
## rivage, à l'air.
func _test_near_bottom(world: World) -> void:
	const LAME := 0.5 # moins d'eau que cela : la grève mouillée, où l'œil est à la surface
	var shape := world.shape
	var au_ras := 0
	var dans_un_bloc := 0
	var dehors := []
	var dessous := 0
	for z in range(8, carte.COTE - 8, 3):
		for x in range(8, carte.COTE - 8, 3):
			var p := Vector2(ANSE.x + x + 0.37, ANSE.y + z + 0.71)
			var fond := world.shown_floor(p.x, p.y, WS.SEA_LEVEL)
			if is_nan(fond) or fond > WS.SEA_LEVEL - LAME or shape.surface_height(floori(p.x), floori(p.y)) > WS.SEA_LEVEL:
				continue
			for haut: float in [0.05, 0.25]:
				var oeil := Vector3(p.x, fond + haut, p.y)
				au_ras += 1
				dans_un_bloc += int(ShownGround.is_relief(world.get_block(Vector3i(oeil.floor()))))
				if not UnderwaterTint.is_under(world, oeil):
					dehors.append(oeil)
			var sous := Vector3(p.x, fond - 0.1, p.y)
			dessous += int(ShownGround.is_relief(world.get_block(Vector3i(sous.floor()))) and UnderwaterTint.is_under(world, sous))
	t.check(au_ras > 200 and dans_un_bloc > au_ras / 20 and dehors.is_empty(),
		"au ras du fond, on est sous l'eau (%d yeux, dont %d dans la case d'un bloc ; pris pour l'air : %s)" % [au_ras, dans_un_bloc, dehors.slice(0, 5)])
	t.check(dessous == 0, "dans le sol, non (%d)" % dessous)


## Une case au large, sous quatre blocs d'eau au moins.
func _large(shape: WorldShape) -> Vector2i:
	for k in 4000:
		var p := Vector2i(7 + (k * 37) % (WS.WORLD_SIZE - 14), 7 + (k * 101) % (WS.WORLD_SIZE - 14))
		if shape.surface_height(p.x, p.y) < WS.SEA_LEVEL - 6:
			return p
	return Vector2i.ZERO


## Les cubes (--relief=0, style blocs, moteur Compatibility) : ni carte, ni jardin, ni
## banc, et la partie se joue.
func _test_cubes() -> void:
	VisualSettings.relief() # lu une fois, au lancement
	var garde: Variant = VisualSettings._relief
	VisualSettings._relief = false
	var player: Player = await t._start_game()
	var peints: Array = t._game.find_children("*", "Node", true, false).filter(func(n: Node) -> bool:
		var s: Script = n.get_script()
		return s != null and s.resource_path.begins_with(PEINT))
	t.check(player != null and peints.is_empty(), "aucun nœud de l'allure (%s)" % [peints])
	t._stop_game()
	VisualSettings._relief = garde
	t.check(not VisualSettings.midpoly_supported(WS.RENDERER_COMPATIBILITY), "Compatibility : l'ancien style, donc les cubes")


## Autour du joueur, chaque case d'un chunk est montrée par le relief ou par la mer du large,
## jamais par personne : le ciel passerait au travers.
func _test_far_sea() -> void:
	var far := MerLointaine.new()
	far._ready()
	var faces := far.mesh.get_faces()
	var loin := WS.WORLD_SIZE / ReliefMesh.SIZE / 2
	var near := ReliefView.squares_around(Vector2i.ONE * loin, WS.VIEW_DISTANCE / ReliefMesh.SIZE)
	var bare := []
	var twice := 0
	for z in range(-14, 15):
		for x in range(-14, 15):
			var at := Vector2(x, z) * ReliefMesh.SIZE + Vector2(0.3, 0.7)
			var under := 0
			for i in range(0, faces.size(), 3):
				under += int(Geometry2D.point_is_inside_triangle(at, Vector2(faces[i].x, faces[i].z), Vector2(faces[i + 1].x, faces[i + 1].z), Vector2(faces[i + 2].x, faces[i + 2].z)))
			if under == 0 and not near.has(Vector2i(x + loin, z + loin)):
				bare.append(Vector2i(x, z))
			twice += int(under > 1)
	t.check(bare.is_empty() and twice == 0, "des trous dans la mer : %s, doublée %d fois" % [bare, twice])
	far.free()
