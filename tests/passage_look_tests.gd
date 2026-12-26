extends RefCounted
## Tests des passages, à l'image : la vasque, ses barques, le voile, la carte ; appelés par
## tests/run_tests.gd dont ils emploient les outils (`t`). "--only=passage :".

const ID := Blocks.PASSAGE_STONE
const TRIANGLES := 400 # d'une vasque posée
const SIGN_GAP := 0.12 # d'une couleur à celles qui signalent une pierre de chemin

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("passage : jamais à bord d'un radeau", _test_ashore)
	t._test("passage : la vasque a sa forme à elle, avec une barque quand on la tient", _test_basin)
	t._test("passage : la vasque posée est de pierre, dans sa case, le pied au sol", _test_placed)
	t._test("passage : sa lumière est au-dessus de l'eau", _test_lamp)
	t._test("passage : en cubes, une barque peinte", _test_mark)
	t._test("passage : des réglages, pas des cas particuliers", _test_settings)


func _test_ashore() -> void:
	t.check(not Blocks.goes_aboard(Blocks.PASSAGE_STONE), "elle appartient à un lieu")


## Une forme qu'on ne prend pour aucune autre, sans sa couleur non plus ; rien de ce qui
## signale une pierre de chemin. Posée, elle attend ses barques.
func _test_basin() -> void:
	t.check(range(Blocks.COUNT).filter(func(id: int) -> bool: return Blocks.form_of(id) == Blocks.FORM_BASIN) == [ID], "une forme à elle seule")
	var held := MatterMesh.sculpt(ID)
	var placed := MatterMesh.sculpt(ID, false)
	t.check(placed.triangle_count() <= TRIANGLES and held.triangle_count() <= WS.MATTER_TRIANGLES_MAX,
		"légère : %d triangles posée (au plus %d), %d en main" % [placed.triangle_count(), TRIANGLES, held.triangle_count()])
	t.check(held.pieces.size() > placed.pieces.size() and _box(placed).end.y < 0.56 and _box(placed).size.y / _box(placed).size.x < _box(held).size.y / _box(held).size.x * 0.85,
		"une barque et son mât en main, pas de barque posée (%s, %s)" % [_box(held).size, _box(placed).size])
	# D'abord la pierre, l'argile du dedans et l'eau ; puis la mousse et ses gouttes.
	var bulges := placed.pieces.map(_bulge)
	t.check(bulges[0] > 0.0 and bulges[1] < 0.0 and placed.pieces[2].nrm[0].y > 0.9 and bulges.slice(3).min() > 0.0,
		"pierre et mousse tournées vers le dehors, argile vers l'eau, l'eau vers le ciel (%s)" % [bulges])
	var gold := INF
	var turquoise := INF
	var glows := [0, 0]
	for k in 2:
		for piece: Sculpt.Piece in [placed, held][k].pieces:
			for c in piece.col:
				turquoise = minf(turquoise, t._color_gap(Color(c, 1.0), WS.WAYSTONE_LIGHT_COLOR))
				if c.a < 0.5:
					glows[k] += 1
					gold = minf(gold, t._color_gap(Color(c, 1.0), WS.MOTHER_LIGHT_COLOR))
	t.check(glows[0] > 0 and glows[1] > glows[0], "sa mousse luit, la lampe de la barque aussi (%s sommets)" % [glows])
	t.check(minf(gold, turquoise) > SIGN_GAP, "ni l'or ni le turquoise des pierres de chemin (écarts %.2f, %.2f)" % [gold, turquoise])
	var icon := BlockIcons.build_image(ID)
	var closest := 0.0
	var like := -1
	for id: int in Blocks.PLACEABLE + Blocks.UNLIMITED + [Blocks.UNKNOWN]:
		var part := BlockIcons.likeness(icon, BlockIcons.build_image(id)) if id != ID else 0.0
		if part > closest:
			closest = part
			like = id
	t.check(closest < t.ICON_LIKENESS_MAX, "icône reconnaissable sans sa couleur (%.2f, %s)" % [closest, Blocks.get_display_name(like)])


## Positif : les faces d'une pièce tournent le dos à son milieu ; négatif : elles le regardent.
static func _bulge(p: Sculpt.Piece) -> float:
	var middle := Vector3.ZERO
	for v in p.pos:
		middle += v / p.pos.size()
	var sum := 0.0
	for i in range(0, p.pos.size(), 3):
		sum += (p.pos[i + 2] - p.pos[i]).cross(p.pos[i + 1] - p.pos[i]).dot(p.pos[i] + p.pos[i + 1] + p.pos[i + 2] - middle * 3.0)
	return sum


static func _box(s: Sculpt) -> AABB:
	var box := AABB(s.pieces[0].pos[0], Vector3.ZERO)
	for piece in s.pieces:
		for p in piece.pos:
			box = box.expand(p)
	return box


## La même vasque, dessinée avec les ouvrages : sa matière (le grain) est de la pierre, celle
## de l'établi et du totem du bois. Sur une pente, le pied va jusqu'au sol le plus bas.
func _test_placed() -> void:
	t.check(OuvrageMesh.dessine(ID) and not ReliefView.en_cube(ID) and not ReliefMesh.is_relief(ID), "montrée par les ouvrages seuls")
	var square := Rect2i(128, 128, 16, 16)
	var at := Vector3i(134, 80, 134)
	for e: Array in [[ID, OuvrageMesh.Genre.PIERRE], [Blocks.TOTEM, OuvrageMesh.Genre.POUTRE], [Blocks.WORKBENCH, OuvrageMesh.Genre.POUTRE]]:
		var m := OuvrageMesh.new()
		m.construire({at: e[0]}, square, null, Allure.new())
		var kinds := {}
		for k in m.k0:
			kinds[k & 0xFF] = true
		t.check(kinds.keys() == [e[1]], "%s : une seule matière (%s)" % [Blocks.get_display_name(e[0]), kinds.keys()])
		if e[0] != ID:
			continue
		var box := AABB(m.p0[0], Vector3.ZERO)
		var out := 0
		for i in range(0, m.p0.size(), 3):
			for k in 3:
				box = box.expand(m.p0[i + k])
			out += int((m.p0[i + 2] - m.p0[i]).cross(m.p0[i + 1] - m.p0[i]).dot(m.n0[i] + m.n0[i + 1] + m.n0[i + 2]) >= -0.0001)
		box.position -= Vector3(at) - Vector3(square.position.x, 0, square.position.y)
		t.check(m.p0.size() / 3 == MatterMesh.sculpt(ID, false).triangle_count() and out == m.p0.size() / 3, "toutes ses faces, chacune du côté qu'elle montre (%d)" % out)
		t.check(box.position.x > -0.01 and box.position.z > -0.01 and box.end.x < 1.01 and box.end.z < 1.01 and absf(box.position.y) < 0.01
			and absf(box.end.y - OuvrageMesh.SCULPTE_HAUT) < 0.01, "dans sa case, à hauteur de taille (%s)" % box)
	# Au pays : l'endroit le plus penché de quelques carrés.
	ReliefMesh.prepare()
	var shape := WorldShape.new(t.TEST_SEED)
	var steep := Vector3i.ZERO
	var most := 0.0
	var ground: ReliefMesh = null
	for k: Vector2i in [Vector2i(40, 40), Vector2i(50, 62), Vector2i(66, 48), Vector2i(72, 70)]:
		var relief := ReliefMesh.new()
		relief.build(shape, ChunkEdits.new(), k)
		for z in range(k.y * 16 + 2, k.y * 16 + 14):
			for x in range(k.x * 16 + 2, k.x * 16 + 14):
				var y := shape.surface_height(x, z)
				var gap := relief.appui(x, y, z) - relief.appui_bas(x, y, z)
				if y > WS.SEA_LEVEL and gap > most and gap < 0.45 and relief.appui(x, y, z) > y - 0.5:
					most = gap
					steep = Vector3i(x, y, z)
					ground = relief
	t.check(most > 0.1, "une pente où la poser (%.2f sous le milieu)" % most)
	var on_slope := OuvrageMesh.new()
	on_slope.construire({steep: ID}, Rect2i(steep.x & ~15, steep.z & ~15, 16, 16), ground, Allure.new())
	var low := INF
	var high := -INF
	for p in on_slope.p0:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	t.check(absf(low - ground.appui_bas(steep.x, steep.y, steep.z)) < 0.02 and absf(high - steep.y - OuvrageMesh.SCULPTE_HAUT) < 0.01,
		"sur une pente : le pied au plus bas, le bord toujours à la même hauteur (%.2f, %.2f)" % [low - steep.y, high - steep.y])


func _test_lamp() -> void:
	var eau := (MatterMesh.BASIN_LEVEL + 0.5) * OuvrageMesh.SCULPTE_HAUT
	var cell := Vector3i(12, 70, -5)
	var lamp := BlockLights.Source.new(ID, cell).lamp() - Vector3(cell)
	t.check(lamp.y > eau and lamp.y < 1.35 and lamp.x == 0.5 and lamp.z == 0.5, "au-dessus de l'eau, au milieu (%s, l'eau à %.2f)" % [lamp, eau])
	t.check([Blocks.TOTEM, Blocks.LANTERN, Blocks.CAMPFIRE, Blocks.WAYSTONE_LIT].all(func(id: int) -> bool:
		return BlockLights.Source.new(id, cell).lamp() == Vector3(cell) + Vector3.ONE * 0.5), "sans réglage : au milieu du bloc")
	var light := Blocks.light_of(ID)
	var amber: Color = light["color"]
	t.check(light["energy"] < Blocks.light_of(Blocks.LANTERN)["energy"] and light["range"] < Blocks.light_of(Blocks.LANTERN)["range"] and amber.r > amber.g and amber.g > amber.b,
		"des lampes de barque : plus douces qu'une lanterne, ambrées")


## En cubes, le signe se lit seul : une coque large, un mât, des voiles ; dans les deux
## atlas, il ne ressemble à aucun autre bloc (_check_painted_tiles).
func _test_mark() -> void:
	t._check_painted_tiles([ID] as Array[int])
	var marks: Dictionary = BlockLibrary.STYLE_MARKS
	var boat: Array = marks[Blocks.mark_of(ID)]
	var rows := {}
	for r: Rect2i in boat:
		t.check(r.position % 2 == Vector2i.ZERO and r.size % 2 == Vector2i.ZERO and Rect2i(4, 4, 24, 24).encloses(r), "%s : des pixels entiers dans l'ancien style, hors du cadre" % r)
		for y in range(r.position.y, r.end.y, 2):
			rows[y] = int(rows.get(y, 0)) + r.size.x
	var ys := rows.keys()
	ys.sort()
	t.check(rows[ys[0]] <= 6 and rows[ys[-1]] >= 10 and rows.values().max() >= 18 and marks.values().count(boat) == 1, "une barque : fine en haut, large en bas (%s)" % rows)


## Ce que le jeu demande se lit dans la définition du bloc, jamais dans son id : un bloc
## réservé d'un prochain jalon suivra les mêmes règles.
func _test_settings() -> void:
	t.check(range(-1, Blocks.COUNT + 1).filter(Blocks.is_passage) == [ID], "pierre de passage : elle seule")
	t.check(Blocks.is_reserved_def({"key": "demain", "reserved": true}) and not Blocks.is_reserved_def({"key": "aujourd_hui"}), "réservé : la définition le dit")
	for id in Blocks.COUNT:
		if not Blocks.GRAINS.has(Blocks.carved_grain(id)) or not OuvrageMesh.GRAINS.has(Blocks.carved_grain(id)) or (Blocks.get_def(id).has("grain") and not Blocks.is_carved(id)):
			t.check(false, "%s : un grain connu, sur un bloc sculpté" % Blocks.get_display_name(id))
	t.check(Blocks.carved_grain(ID) == Blocks.GRAIN_STONE and Blocks.carved_grain(Blocks.TOTEM) == Blocks.GRAIN_WOOD, "de la pierre ; du bois sans mention")
