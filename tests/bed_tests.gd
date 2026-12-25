extends RefCounted
## Tests des lits à terre (core/bed.gd ; NightKeeper.bed_of, Player, RemotePlayer,
## OuvrageMesh._couchette), appelés par tests/run_tests.gd dont ils emploient les outils
## (`t`), avec ceux du sommeil (`n`, tests/night_tests.gd) et des radeaux (`b`). --only=lit.

const P := Blocks.PLANKS
const UP := Vector3i.UP

var t: Object
var n: Object
var b: Object


func _init(tests: Object) -> void:
	t = tests
	n = load("res://tests/night_tests.gd").new(tests)
	b = n.b


func run() -> void:
	t._test("lit : une seule définition, à terre et à bord", _test_bed)
	t._test("lit : par où l'on se relève", _test_way_out)
	t._test("lit à terre : il se pose comme un autre bloc", _test_place)
	t._test("lit à terre : la nuit y passe, avec ceux du radeau", _test_night)
	t._test("lit à terre : le corps en Voyage n'y perd rien", _test_body)
	t._test("lit à terre : dessiné sur ses pieds, sans entrer dans le sol", _test_drawing)
	t._test("lit : couché, le Passeur ne traverse rien", _test_fits)
	t._test("lit à terre : les autres l'y voient couché", _test_seen)
	await t._test_async("lit à terre en partie : plat, pente, cabane, la nuit", _test_play)
	await t._test_async("lit à terre en partie, en cubes", _test_play.bind(false))


# --- Logique pure ------------------------------------------------------------------------

## Un petit monde : tout ce qui est sous 0 est plein, le reste vient de `cells`.
static func _blocks(cells: Dictionary) -> Callable:
	return func(c: Vector3i) -> int: return cells.get(c, Blocks.STONE if c.y < 0 else Blocks.AIR)


func _test_bed() -> void:
	var bed := Vector3i(4, 0, -7)
	var at := _blocks({bed: Blocks.BUNK})
	t.check(Bed.under(Bed.lying_in(bed), at) == bed and Bed.is_open(bed, at), "au milieu du dessus : couché")
	t.check(Bed.under(Bed.lying_in(bed) + Vector3(WS.BED_REACH - 0.01, 0, 0), at) == bed and Bed.under(Bed.lying_in(bed) + Vector3(0, WS.BED_REACH + 0.01, 0), at) == null
		and Bed.under(Bed.lying_in(bed) + Vector3(1, 0, 0), at) == null and Bed.under(Vector3(bed) + Vector3(0.5, 0.0, 0.5), at) == null, "à côté, au-dessus, dedans : non")
	for id: int in [P, Blocks.GLASS, Blocks.WATER, Blocks.UNKNOWN, Blocks.BUNK]:
		t.check(Bed.under(Bed.lying_in(bed), _blocks({bed: Blocks.BUNK, bed + UP: id})) == null, "%s dessus : personne n'y tient" % Blocks.get_display_name(id))
	t.check(Bed.under(Bed.lying_in(bed), _blocks({bed: Blocks.BUNK, bed + UP * 2: P, bed + Vector3i.BACK + UP: P})) == bed, "sous un plafond bas, entre des murs : oui")
	t.check(Bed.under(Bed.lying_in(bed), _blocks({bed: Blocks.FEATHER_CUSHION})) == null, "un coussin n'est pas un lit")
	# À bord, les mêmes réponses, aux mêmes endroits.
	var cells := RaftShape.original().cells.duplicate()
	var aboard := Vector3i(1, 1, 2)
	cells[aboard] = Blocks.BUNK
	var same := true
	for over: int in [Blocks.AIR, P]:
		if over != Blocks.AIR:
			cells[aboard + UP] = over
		var shape := RaftShape.of(cells)
		var land := _blocks({aboard: Blocks.BUNK, aboard + UP: over, aboard + Vector3i.DOWN: P})
		for off: Vector3 in [Vector3.ZERO, Vector3(0.2, 0, 0.2), Vector3(0.25, 0, 0.25), Vector3(0, -0.2, 0), Vector3(0, 0.6, 0), Vector3(0, 0, 1)]:
			same = same and shape.bed_under(RaftShape.lying_in(aboard) + off) == Bed.under(Bed.lying_in(aboard) + off, land)
	t.check(same, "un radeau, la terre : la même réponse partout")


func _test_way_out() -> void:
	var bed := Vector3i(0, 0, 0)
	var out := func(cells: Dictionary) -> Variant: return Bed.way_out(bed, _blocks(cells.merged({bed: Blocks.BUNK})))
	t.check(out.call({}) == Vector3i.RIGHT, "en plein champ : à côté (%s)" % out.call({}))
	# Une niche ouverte d'un seul côté : c'est par là, jamais à travers la cloison.
	var niche := {}
	for d: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD]:
		for y in 3:
			niche[d + UP * y] = P
	niche[UP * 2] = P
	t.check(out.call(niche) == Vector3i.BACK, "dans une niche : du côté ouvert (%s)" % out.call(niche))
	niche[Vector3i.BACK + UP] = P
	t.check(out.call(niche) == null, "murée, sous un plafond bas : nulle part")
	niche.erase(UP * 2)
	for d: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK]:
		for y in 6:
			niche[d + UP * y] = P
	t.check(out.call(niche) == UP, "au fond d'un puits : debout sur le lit (%s)" % out.call(niche))
	# Un couloir bas : la première place où l'on tient debout, au bout.
	var low := {}
	for z in range(-3, 4):
		for x in [-1, 1]:
			for y in 3:
				low[Vector3i(x, y, z)] = P
		low[Vector3i(0, 1 if z < 0 else 2, z)] = P
	low[Vector3i(0, 1, 1)] = P # il faut ramper dessous, puis se redresser
	low.erase(Vector3i(0, 2, 2))
	t.check(out.call(low) == Vector3i(0, 0, 2) or out.call(low) == null, "un passage bas (%s)" % out.call(low))
	t.check(out.call({Vector3i.RIGHT: Blocks.WATER, Vector3i.LEFT: Blocks.WATER, Vector3i.BACK: Blocks.WATER, Vector3i.FORWARD: Blocks.WATER}) != Vector3i.RIGHT, "jamais les pieds dans l'eau")


# --- Chez le serveur ---------------------------------------------------------------------

## Une case près du départ, de l'air au-dessus, où `fits(écarts de hauteur)` : ceux des
## huit colonnes autour, par direction (Vector2i).
static func _spot(world: World, from: Vector3, fits: Callable) -> Variant:
	var o := Vector2i(floori(from.x), floori(from.z))
	for r in range(3, 60):
		for i in range(-r, r + 1):
			for col: Vector2i in [o + Vector2i(i, -r), o + Vector2i(i, r), o + Vector2i(-r, i), o + Vector2i(r, i)]:
				var c := Vector3i(col.x, world.standing_y(col.x, col.y), col.y)
				var gaps := {}
				var clear := world.get_block(c + Vector3i.DOWN) in [Blocks.GRASS, Blocks.DIRT, Blocks.SAND, Blocks.STONE]
				for dx in range(-1, 2):
					for dz in range(-1, 2):
						var y := world.standing_y(col.x + dx, col.y + dz)
						gaps[Vector2i(dx, dz)] = y - c.y
						for k in 5:
							clear = clear and world.get_block(Vector3i(col.x + dx, y + k, col.y + dz)) == Blocks.AIR
				if clear and fits.call(gaps):
					return c
	return null


static func _flat(gaps: Dictionary) -> bool:
	return gaps.values().all(func(g: int) -> bool: return g == 0)


## Dans une pente, la tête du lit contre la terre qui monte.
static func _uphill(gaps: Dictionary) -> bool:
	return gaps[Vector2i(0, -1)] == 1 and gaps.values().min() >= -1 and gaps.values().max() == 1


## Dans une pente, le pied du lit dans le vide.
static func _downhill(gaps: Dictionary) -> bool:
	return gaps[Vector2i(0, 1)] == -1 and gaps.values().min() >= -2 and gaps.values().max() <= 1


## Il s'allonge dans le lit à terre `cell`, comme son jeu le dirait.
func _lie(server: GameServer, p: ServerPlayer, cell: Vector3i) -> void:
	_go(server, p, Bed.lying_in(cell))
	p.last_emote_ms = -1
	server.handle_emote(p.peer_id, WS.REST_EMOTE)


## Un rapport de position, à terre (sans la bride de vitesse).
func _go(server: GameServer, p: ServerPlayer, at: Vector3) -> void:
	p.position = at
	server.handle_report_position(p.peer_id, at, 0.0, 0.0, 0, Vector3.ZERO)


func _test_place() -> void:
	var all: Array = n._sea()
	var server: GameServer = all[0]
	var world := server.world
	var spot: Vector3i = _spot(world, server.spawn_point + Vector3(60, 0, 0), _flat)
	var tom: ServerPlayer = n._player(server, 5, "Tom")
	var lea: ServerPlayer = n._player(server, 6, "Léa")
	tom.inventory.add(Blocks.BUNK, 3)
	tom.inventory.add(Blocks.SAIL)
	_go(server, tom, Vector3(spot) + Vector3(2.5, 0, 0.5))
	_go(server, lea, tom.position)
	t.check(server.handle_place(5, spot, Blocks.BUNK) == "" and world.get_block(spot) == Blocks.BUNK and tom.inventory.get_count(Blocks.BUNK) == 2, "posée à terre")
	t.check(server.handle_break(5, spot) == "" and world.get_block(spot) == Blocks.AIR and tom.inventory.get_count(Blocks.BUNK) == 3, "et reprise")
	t.check(server.handle_place(5, spot, Blocks.SAIL).begins_with("se pose à bord"), "la voile, elle, reste au radeau")
	# Les règles de tous les blocs : ce qu'on répond d'une planche, on le dit d'un lit.
	t.check(server.handle_place(6, spot + Vector3i(4, 0, 0), Blocks.TOTEM) == "", "Léa fonde sa base")
	var mother: Vector3i = server.waystone_keeper.state.mother.pos
	for case: Array in [["chez Léa", spot + Vector3i(4, 0, 1)], ["trop loin", spot + Vector3i(0, 0, 40)], ["une case prise", spot + Vector3i.DOWN],
			["en l'air", spot + UP * 3], ["sur soi", Vector3i(tom.position.floor())], ["près de la Pierre-Mère", mother + Vector3i(1, 1, 0)]]:
		if case[0] == "près de la Pierre-Mère":
			_go(server, tom, Vector3(mother) + Vector3(3, 1, 0))
		var said: String = server.handle_place(5, case[1], Blocks.BUNK)
		t.check(said != "" and said == server.handle_place(5, case[1], P), "%s : « %s », comme une planche" % [case[0], said])
	b._close(server)


func _test_night() -> void:
	var all: Array = n._sea()
	var server: GameServer = all[0]
	var log: Object = all[2]
	var spot: Vector3i = _spot(server.world, server.spawn_point + Vector3(30, 0, 0), _flat)
	server._set_block(spot, Blocks.BUNK)
	var night := func() -> bool: return server.world_time < 3.99
	var tom: ServerPlayer = n._player(server, 5, "Tom")
	# Allongé par terre : pas un lit. Dans son lit, seul : le matin.
	_lie(server, tom, spot + Vector3i(2, -1, 0))
	n._run_server(server, n.LONG)
	t.check(night.call() and server.night_keeper.bed_of(tom) == null, "allongé dans l'herbe : on n'y dort pas")
	_go(server, tom, Vector3(spot) + Vector3(2.5, 0, 0.5))
	_lie(server, tom, spot)
	t.check(server.night_keeper.bed_of(tom) == [Bed.ASHORE, spot], "dans le lit : son adresse")
	log.take()
	n._run_server(server, n.LONG)
	t.check(absf(server.world_time - n.MORNING) < 0.01 and n._heard(log, 5) == [1, [NightRest.ALONE_TEXT]], "seul, à terre : le matin")
	# Le lit pris, ou couvert, sous le dormeur ; il agit.
	for lost: Callable in [server._set_block.bind(spot, Blocks.AIR), server._set_block.bind(spot + UP, P), server.handle_break.bind(5, Vector3i.ZERO)]:
		server.world_time = n.EVENING
		server._set_block(spot + UP, Blocks.AIR)
		server._set_block(spot, Blocks.BUNK)
		_go(server, tom, Vector3(spot) + Vector3(2.5, 0, 0.5))
		_lie(server, tom, spot)
		n._run_server(server, 1.0)
		var slept: bool = server.night_keeper.rest.sleeps(tom.key)
		lost.call()
		n._run_server(server, n.LONG)
		t.check(slept and night.call() and not server.night_keeper.rest.sleeps(tom.key), "réveillé : la nuit garde son rythme")
	server._set_block(spot + UP, Blocks.AIR)
	# L'un à terre, l'autre à bord : la même nuit. Le même lit : une seule place.
	var lea: ServerPlayer = n._player(server, 6, "Léa")
	_go(server, tom, Vector3(spot) + Vector3(2.5, 0, 0.5))
	_lie(server, tom, spot)
	_lie(server, lea, spot)
	log.take()
	n._run_server(server, n.LONG)
	var said: Array = n._said(log.take(), 6)
	t.check(night.call() and NightRest.TAKEN_TEXT % "Tom" in said, "deux dans un lit : la seconde ne dort pas (%s)" % [said])
	n._go(server, lea, Vector3(0, 1, 1))
	n._lie(server, lea)
	t.check(server.night_keeper.bed_of(lea) == [1, n.BED] and server.night_keeper.bed_of(tom) == [Bed.ASHORE, spot], "Tom à terre, Léa au large")
	n._run_server(server, n.LONG)
	var calls: Array = log.take()
	t.check(absf(server.world_time - n.MORNING) < 0.01 and n._passed(calls) == [5, 6] and n._said(calls, 5) == [NightRest.ALL_TEXT], "ils dorment tous les deux : le matin (%s)" % [n._said(calls, 5)])
	# Dormir à terre ne change pas de chez-soi.
	t.check(tom.home_aboard == "" and tom.home_base == 0, "son chez-soi n'a pas bougé")
	b._close(server)


## En Voyage : aller au lit d'aussi loin qu'on l'atteint, s'en relever, le perdre sous soi.
func _test_body() -> void:
	var all: Array = n._sea(WS.RULES_VOYAGE)
	var server: GameServer = all[0]
	var spot: Vector3i = _spot(server.world, server.spawn_point + Vector3(30, 0, 0), _flat)
	server._set_block(spot, Blocks.BUNK)
	var tom: ServerPlayer = n._player(server, 5, "Tom")
	tom.body = Body.new()
	var worst := WS.BODY_HEALTH_MAX
	for from: Vector3 in [Vector3(2.5, 0, 0.5), Vector3(-3.5, 0, 2.5), Vector3(0.5, 0, 5.5)]:
		var stand := Vector3(spot) + from
		stand.y = server.world.standing_y(floori(stand.x), floori(stand.z))
		tom.position = stand
		tom.start_tracking(Time.get_ticks_msec())
		for at: Vector3 in [stand, stand, Bed.lying_in(spot), Bed.lying_in(spot), Bed.lying_in(spot), stand, stand]:
			server.handle_report_position(5, at, 0.0, 0.0, 0, Vector3.ZERO)
			worst = mini(worst, tom.body.health)
	t.check(worst == WS.BODY_HEALTH_MAX, "se coucher, se relever : pas un cran perdu (%d)" % worst)
	server.world_time = n.EVENING
	tom.body.health = 3
	_lie(server, tom, spot)
	n._run_server(server, n.LONG)
	t.check(absf(server.world_time - n.MORNING) < 0.01 and tom.body.health == WS.BODY_HEALTH_MAX, "et la nuit rend ses forces, comme à bord")
	b._close(server)


# --- À l'écran ---------------------------------------------------------------------------

## Le carré de sol autour d'un lit posé en `cell`, avec les blocs `also`.
func _square(shape: WorldShape, cell: Vector3i, also := {}) -> ReliefMesh:
	var edits := ChunkEdits.new()
	edits.set_block(cell, Blocks.BUNK, Blocks.AIR)
	for c: Vector3i in also:
		edits.set_block(c, also[c], Blocks.AIR)
	ReliefMesh.prepare()
	var square := ReliefMesh.new()
	square.build(shape, edits, ReliefView.key_of(cell.x, cell.z))
	return square


## Ce que l'allure dessine d'un lit posé en `cell`, avec les blocs `also` : ses points, puis
## leur boîte, dans le repère du monde.
func _points(shape: WorldShape, cell: Vector3i, also := {}) -> PackedVector3Array:
	var square := _square(shape, cell, also)
	var work := OuvrageMesh.new()
	work._b = square.ed
	work._relief = square
	work._allure = VisualSettings.allure()
	work._couchette(cell)
	return work.p0


func _drawn(shape: WorldShape, cell: Vector3i, also := {}) -> AABB:
	var points := _points(shape, cell, also)
	var out := AABB(points[0], Vector3.ZERO)
	for p in points:
		out = out.expand(p)
	return out


func _test_drawing() -> void:
	t._with_relief(true, func() -> void:
		var world := World.new()
		world.setup(t.TEST_SEED)
		var shape := world.shape
		var flat: Vector3i = _spot(world, shape.find_spawn_point(), _flat)
		var box := _drawn(shape, flat)
		t.check(absf(box.position.y - flat.y) < 0.03 and box.position.z > flat.z and box.end.z > flat.z + 1.1, "sur du plat : au ras du sol, et plus long que son bloc, au pied (%s)" % box)
		# On voit sous lui, et derrière lui : le sol y est, un mur le cacherait.
		var up: Vector3i = _spot(world, shape.find_spawn_point(), _uphill)
		for id: int in [Blocks.BUNK, P]:
			var ground := _square(shape, up, {up: id})
			for face: Array in [["dessous", up + Vector3i.DOWN, ShownGround.UP], ["derrière", up + Vector3i.FORWARD, ShownGround.DIRS.find(Vector3i.BACK)]]:
				var c: Vector3i = face[1]
				var there := range(ground.cells.size()).any(func(i: int) -> bool: return ground.cells[i] == (c.x - ground.x0 | c.z - ground.z0 << 4 | c.y << 8 | face[2] << 16))
				t.check(there == (id == Blocks.BUNK), "%s : le sol %s %s" % [Blocks.get_display_name(id), face[0], "se voit" if there else "est caché"])
		box = _drawn(shape, up)
		t.check(box.position.z >= up.z - 0.001 and absf(box.position.y - up.y) < 0.03, "dans une pente : la tête n'entre pas dans la terre (%s)" % box)
		var down: Vector3i = _spot(world, shape.find_spawn_point(), _downhill)
		box = _drawn(shape, down)
		t.check(box.end.z <= down.z + 1.001 and absf(box.position.y - down.y) < 0.03, "ni son pied dans le vide (%s)" % box)
		box = _drawn(shape, flat, {flat + Vector3i.FORWARD: P, flat + Vector3i.BACK: P})
		t.check(box.position.z >= flat.z - 0.001 and box.end.z <= flat.z + 1.001, "entre deux murs, il n'entre pas dedans (%s)" % box)
		var floor_ := {}
		for x in range(-1, 2):
			for z in range(-1, 2):
				floor_[flat + Vector3i(x, 0, z)] = P
		box = _drawn(shape, flat + UP, floor_)
		t.check(box.end.z > flat.z + 1.1 and absf(box.position.y - flat.y - 1.0) < 0.03, "sur un plancher, il dépasse aussi (%s)" % box)
		world.free())


## Points de ce que montre le Passeur `avatar` (sans les pans de son écharpe), dans le monde.
func _body_points(avatar: Passeur) -> PackedVector3Array:
	var out := PackedVector3Array()
	var stack: Array[Node] = [avatar]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for c in node.get_children():
			if c is Node3D and (c as Node3D).visible and not c.name.begins_with("tail_"):
				stack.append(c)
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mesh := (node as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				out.append_array((node as MeshInstance3D).global_transform * (mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	return out


## Couché, il ne traverse rien : ni le chevet, ni le pied du lit, ni le matelas.
func _test_fits() -> void:
	t._with_relief(true, func() -> void:
		var world := World.new()
		world.setup(t.TEST_SEED)
		var flat: Vector3i = _spot(world, world.shape.find_spawn_point(), _flat)
		var o := Vector3(flat)
		# Ce qui dépasse de la couverture : le chevet d'un côté, le pied de l'autre.
		var ends := func(also: Dictionary) -> Vector2:
			var out := Vector2(-INF, INF)
			for p in _points(world.shape, flat, also):
				if p.y > o.y + OuvrageMesh.LIT_MATELAS + 0.2:
					out.x = maxf(out.x, p.z - o.z)
				elif p.y > o.y + OuvrageMesh.LIT_MATELAS + 0.1 and p.z > o.z + 0.8:
					out.y = minf(out.y, p.z - o.z)
			return out
		var long: Vector2 = ends.call({})
		var short: Vector2 = ends.call({flat + Vector3i.BACK: P})
		t.check(long.x < 0.15 and long.y > 1.1 and short.x == long.x and short.y == INF, "un pied de lit s'il y a la place, plus bas que l'oreiller sinon (%s, %s)" % [long, short])
		var worst := {"chevet": INF, "pied": INF, "mur": -INF, "bord": -INF, "dessous": INF, "creux": -INF}
		for build in WS.AVATAR_BUILDS:
			for haircut in WS.AVATAR_HAIRCUTS:
				var tom := Passeur.new()
				tom.setup(Appearance.from_nickname("Tom").merged({"build": build, "haircut": haircut}, true))
				t.root.add_child(tom)
				tom.position = Bed.lying_in(flat)
				tom.turn_body(PI / 2.0)
				tom.play_emote(WS.REST_EMOTE, true)
				for i in 60:
					tom.update_motion(1.0 / 30.0, {"on_ground": true})
				var low := INF
				for p in _body_points(tom):
					var at := p - o
					low = minf(low, at.y)
					worst["chevet"] = minf(worst["chevet"], at.z - long.x)
					if at.y < OuvrageMesh.LIT_PIED:
						worst["pied"] = minf(worst["pied"], long.y - at.z)
					worst["mur"] = maxf(worst["mur"], at.z - 1.0)
					worst["bord"] = maxf(worst["bord"], absf(at.x - 0.5) - 0.5)
				worst["dessous"] = minf(worst["dessous"], low - OuvrageMesh.LIT_MATELAS)
				worst["creux"] = maxf(worst["creux"], low - OuvrageMesh.LIT_MATELAS)
				tom.free()
		t.check(worst["chevet"] > -0.03 and worst["pied"] > -0.03, "entre le chevet et le pied, toutes carrures et coiffures (%s)" % worst)
		t.check(worst["dessous"] > -0.1 and worst["creux"] < 0.05, "posé sur le matelas : ni dessous, ni au-dessus")
		t.check(worst["bord"] < 0.0 and worst["mur"] < 0.25, "ni dans le lit d'à côté ; un mur à son pied ne prend que ses bottes")
		world.free())


func _test_seen() -> void:
	var all: Array = n._sea()
	var server: GameServer = all[0]
	var world := server.world
	var spot: Vector3i = _spot(world, server.spawn_point + Vector3(30, 0, 0), _flat)
	server._set_block(spot, Blocks.BUNK)
	for relief: bool in [true, false]:
		t._with_relief(relief, func() -> void:
			for already: bool in [false, true]:
				var lea := RemotePlayer.new()
				t.root.add_child(lea)
				lea.setup(6, "Léa", world)
				if not already: # d'un bond dans son lit, et l'émote juste après
					for step: Vector3 in [Vector3(2.5, 0, 0), Vector3(2.5, 0, 0), Vector3.ZERO]:
						lea.set_state([6, Bed.lying_in(spot) + step, 2.0, 0.0, 0, 0, Vector3.ZERO])
						for i in 3:
							lea._process(1.0 / 30.0)
				lea.set_state([6, Bed.lying_in(spot), 2.0, 0.0, 0, 0, Vector3.ZERO])
				t.check(lea.bed() == null and (already or lea.get_velocity().length() > WS.AVATAR_WALK_MIN_SPEED), "sur le lit, debout : elle n'est pas couchée")
				lea.play_emote(WS.REST_EMOTE, already)
				for i in 60:
					lea._process(1.0 / 30.0)
					lea.avatar.update_motion(1.0 / 30.0, lea._motion) # aucune image ne passe ici
				var facing := lea.rotation.y + lea.avatar.rotation.y
				t.check(lea.bed() == [Bed.ASHORE, spot] and absf(angle_difference(facing, PI / 2.0)) < 0.01, "couchée dans le sens du lit, arrivée avant nous ou non (%.2f)" % facing)
				t.check(lea.avatar.current_loop_emote() == WS.REST_EMOTE and absf(lea.avatar.position.y) < 0.01 and lea.position.distance_to(Bed.lying_in(spot)) < 0.01, "elle y reste, au milieu")
				var hips := lea.avatar.global_position.y + lea.avatar.joint_transform("hips").origin.y - spot.y
				var bed_top := OuvrageMesh.LIT_MATELAS if relief else 1.0
				t.check(hips > bed_top + 0.12 and hips < bed_top + 0.24, "le bassin posé sur %s (%.2f)" % ["le matelas" if relief else "le cube", hips])
				server._set_block(spot, Blocks.AIR)
				t.check(lea.bed() == null, "le lit s'en va : plus de lit")
				server._set_block(spot, Blocks.BUNK)
				lea.play_emote("")
				t.check(lea.bed() == null, "elle se relève quand le serveur le dit")
				lea.free())
	b._close(server)


## Une vraie partie, en Voyage : se coucher, dormir et se relever là où l'on bâtit.
func _test_play(relief := true) -> void:
	VisualSettings.relief()
	var keep := VisualSettings._relief
	VisualSettings._relief = relief and keep
	t._cleanup_test_world()
	var player: Player = await t._start_game(t.TEST_WORLD, WS.RULES_VOYAGE)
	if player == null:
		t.check(false, "partie d'essai")
		VisualSettings._relief = keep
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var world: World = game.world
	var sp := server.get_player(WS.SERVER_PEER_ID)
	var hud: Hud = game.hud
	var rest := [Hud._gesture(["interact"], Hud.BUNK_REST)]
	var frames := func(seconds: float) -> void: await t._frames(int(seconds * Engine.physics_ticks_per_second))
	# Debout, bien posé : les pieds au sol, rien dans le corps.
	var stands := func() -> bool: return player.is_on_floor() and player._has_room(player.global_position) \
		and absf(world.nearest_stand(player.global_position) - player.global_position.y) < 0.3
	var flat: Vector3i = _spot(world, server.spawn_point + Vector3(24, 0, 0), _flat)
	var up: Vector3i = _spot(world, server.spawn_point, _uphill)
	var down: Vector3i = _spot(world, server.spawn_point, _downhill)
	server.set_world_time(floorf(server.world_time) + 0.45)
	for site: Array in [["sur du plat", flat, Vector3(-1.7, 0, 0.5)], ["dans une pente", up, Vector3(2.2, 0, 0.5)], ["du bas de la pente", down, Vector3(0.5, 0, 2.6)], ["dans une cabane étroite", flat, Vector3(0.5, 0, 1.5)]]:
		var cell: Vector3i = site[1]
		var hut := {cell: Blocks.BUNK}
		if site[0] == "dans une cabane étroite": # une case de large, trois de long, le plafond à deux
			for x in range(-1, 2):
				for z in range(-1, 4):
					hut[cell + Vector3i(x, 2, z)] = P
					if x != 0 or z in [-1, 3]:
						hut[cell + Vector3i(x, 0, z)] = P
						hut[cell + Vector3i(x, 1, z)] = P
		for c: Vector3i in hut:
			server._set_block(c, hut[c])
		var from: Vector3 = Vector3(cell) + site[2]
		from.y = world.nearest_stand(from)
		await t._settle_at(player, from)
		await t._relief_settled()
		from = player.global_position
		t._look_toward(player, Vector3(cell) + Vector3(0.5, 0.7, 0.5))
		await t._frames(3)
		t.check(player.aimed_bed() == [Bed.ASHORE, cell] and hud.hint() == rest, "%s : « %s »" % [site[0], hud.hint_text()])
		sp.last_emote_ms = -1
		player.interact()
		await frames.call(1.5)
		t.check(player.is_resting() and server.night_keeper.bed_of(sp) == [Bed.ASHORE, cell] and hud.hint() == [Hud._gesture(["move_forward"], Hud.BUNK_RISE)],
			"%s : couché au premier appui, et le serveur le voit" % site[0])
		var hips := player.avatar.global_position.y + player.avatar.joint_transform("hips").origin.y - cell.y
		var bed_top := OuvrageMesh.LIT_MATELAS if VisualSettings.relief() else 1.0
		t.check(hips > bed_top + 0.12 and hips < bed_top + 0.24 and absf(angle_difference(player.rotation.y + player.avatar.rotation.y, PI / 2.0)) < 0.05, "%s : sur le lit, la tête à l'oreiller (%.2f)" % [site[0], hips])
		var cam := player.camera_rig.camera.global_position
		t.check(not world.is_solid_seen(cam), "%s : la caméra ne regarde pas de l'intérieur d'un mur" % site[0])
		Input.action_press("move_forward")
		await t._frames(2)
		Input.action_release("move_forward")
		var risen := player.global_position
		await frames.call(0.5)
		t.check(not player.is_resting() and risen.distance_to(from) < 0.3 and stands.call(), "%s : levé d'où il venait (%s, puis %s)" % [site[0], risen - from, player.global_position - from])
		t.check(sp.body.health == WS.BODY_HEALTH_MAX and sp.position.distance_to(player.global_position) < 0.5 and sp.emote == "", "%s : pour le serveur, ni chute, ni écart" % site[0])
		for c: Vector3i in hut:
			server._set_block(c, Blocks.AIR)
	# Son lit s'en va, on pose dessus, la place d'où il venait est prise : il se relève.
	var side := flat + Vector3i.LEFT * 2
	var ring := {}
	for y in 6:
		for x in range(-1, 2):
			for z in range(-1, 2):
				if x != 0 or z != 0:
					ring[flat + Vector3i(x, y, z)] = P
	var taken := {side: P, side + UP: P, side + UP * 2: P}
	for case: Array in [["son lit s'en va", {flat: Blocks.AIR}, true, true], ["un bloc posé sur lui", {flat + UP: P}, true, true],
			["la place d'où il venait est prise", taken, false, false], ["un toit trop bas au-dessus d'elle", {side + UP: P}, false, false],
			["muré jusqu'en haut", ring, false, true], ["muré, et sa place prise", ring.merged(taken), false, false]]:
		server._set_block(flat, Blocks.BUNK)
		await t._settle_at(player, Vector3(side) + Vector3(0.5, world.nearest_stand(Vector3(side) + Vector3(0.5, 0, 0.5)) - side.y, 0.5))
		await t._relief_settled()
		var from := player.global_position
		sp.last_emote_ms = -1
		player._lie_down([Bed.ASHORE, flat])
		await frames.call(0.6)
		var lying: bool = player.is_resting() and server.night_keeper.bed_of(sp) != null
		for c: Vector3i in case[1]:
			server._set_block(c, case[1][c])
		await t._frames(3)
		if case[2]:
			t.check(lying and not player.is_resting(), "%s : réveillé" % case[0])
		else:
			t.check(lying and player.is_resting(), "%s : il dort encore" % case[0])
			player.interact()
		await t._relief_settled()
		await frames.call(0.7)
		var gone := player.global_position.distance_to(from)
		t.check(not player.is_resting() and stands.call() and (gone < 0.3 if case[3] else gone > 0.5 and gone < 4.0) and sp.body.health == WS.BODY_HEALTH_MAX,
			"%s : debout, là où il y a la place (%s)" % [case[0], player.global_position - Vector3(flat)])
		t.check(sp.emote == "" and server.night_keeper.bed_of(sp) == null, "%s : le serveur le sait debout" % case[0])
		if case[0] == "un bloc posé sur lui":
			t._look_toward(player, Vector3(flat) + Vector3(0.5, 0.7, 0.5))
			await t._frames(3)
			var told := []
			var hear := func(text: String) -> void: told.append(text)
			player.notice_requested.connect(hear)
			player.interact()
			player.notice_requested.disconnect(hear)
			t.check(hud.hint_text() == Bed.COVERED_TEXT and told == [Bed.COVERED_TEXT] and not player.is_resting(), "un lit couvert : « %s »" % hud.hint_text())
		if case[0] == "muré, et sa place prise":
			t.check(Vector3i(player.global_position.floor()) == flat + UP, "au fond d'un puits : debout sur son lit")
		for c: Vector3i in case[1]:
			server._set_block(c, Blocks.AIR)
	# Au bord d'un étage, le milieu du corps au-dessus du vide : il y reste.
	var floor_y := 4
	var storey := {flat + Vector3i(-2, floor_y + 1, 0): Blocks.BUNK}
	for x in range(-3, 1):
		for z in range(-1, 2):
			storey[flat + Vector3i(x, floor_y, z)] = P
	for c: Vector3i in storey:
		server._set_block(c, storey[c])
	for x: float in [0.5, 1.0 + WS.PLAYER_RADIUS * 0.4]:
		await t._settle_at(player, Vector3(flat) + Vector3(x, floor_y + 1.02, 0.5))
		await t._relief_settled()
		var from := player.global_position
		sp.last_emote_ms = -1
		player._lie_down([Bed.ASHORE, flat + Vector3i(-2, floor_y + 1, 0)])
		await frames.call(0.6)
		var lying := player.is_resting()
		player.interact()
		await frames.call(0.7)
		t.check(lying and not player.is_resting() and player.is_on_floor() and player.global_position.distance_to(from) < 0.1, "à l'étage, à %.2f du bord : levé d'où il venait (%s)" % [1.0 - x, player.global_position - from])
	for c: Vector3i in storey:
		server._set_block(c, Blocks.AIR)
	# Quelqu'un y dort déjà ; puis la nuit, seul.
	server._set_block(flat, Blocks.BUNK)
	await t._settle_at(player, Vector3(side) + Vector3(0.5, 0.2, 0.5))
	game.receive_player_joined({"id": 77, "nickname": "Léa", "appearance": {}, "emote": WS.REST_EMOTE,
		"state": [77, Bed.lying_in(flat), 0.0, 0.0, 0, 0, Vector3.ZERO]})
	t._look_toward(player, Vector3(flat) + Vector3(0.5, 0.7, 0.5))
	await t._frames(3)
	t.check(hud.hint_text() == NightRest.TAKEN_TEXT % "Léa" and player.free_bed([Bed.ASHORE, flat]).is_empty(), "prise : « %s »" % hud.hint_text())
	server._set_block(flat + Vector3i.BACK, Blocks.BUNK)
	t.check(player.free_bed([Bed.ASHORE, flat + Vector3i.BACK]) == [Bed.ASHORE, flat + Vector3i.BACK], "un second lit au bout : il y a une place")
	server._set_block(flat + Vector3i.BACK, Blocks.AIR)
	# La nuit, l'aide dit ce que fait un lit : seul, puis avec Léa debout.
	server.set_world_time(floorf(server.world_time) + 0.95)
	var tonight := server.world_time
	game.receive_player_emote(77, "")
	await t._frames(3)
	t.check(hud.hint() == [Hud._gesture(["interact"], Hud.BUNK_SLEEP_TOO)], "la nuit, à deux : « %s »" % hud.hint_text())
	game.receive_player_left(77)
	await t._frames(3)
	t.check(hud.hint() == [Hud._gesture(["interact"], Hud.BUNK_SLEEP)], "la nuit, seul : « %s »" % hud.hint_text())
	for again: bool in [false, true]:
		sp.last_emote_ms = -1
		player.interact()
		await frames.call(WS.REST_SETTLE + WS.EMOTE_MIN_INTERVAL)
		t.check(player.is_resting() and server.night_keeper.rest.sleeps(sp.key) and NightRest.ALONE_TEXT in hud.get_notification_texts(), "la nuit, il dort")
		if not again: # il se ravise
			player.interact()
			await t._frames(3)
			t.check(not player.is_resting() and not NightRest.ALONE_TEXT in hud.get_notification_texts(), "relevé avant le matin : « La nuit va passer » s'en va (%s)" % [hud.get_notification_texts()])
			t._look_toward(player, Vector3(flat) + Vector3(0.5, 0.7, 0.5)) # couché, il regardait ailleurs
			await t._frames(3)
	server.night_keeper.rest.settled = WS.SLEEP_SETTLE
	await t._frames(3)
	t.check(game.sky.is_night_passing() and server.world_time > tonight + 0.2, "et c'est le matin")
	while game.sky.is_night_passing():
		game.sky._process(n.STEP)
	# Une porte en face de lui : la caméra reste dans la pièce, le linteau hors de l'image.
	var view := Player.clear_side(player._is_full_by.bind(player._bed), flat)
	var back := func() -> float: return (player.camera_rig.camera.global_position - Bed.lying_in(flat)).dot(Vector3(view))
	await frames.call(1.0)
	var far: float = back.call()
	server._set_block(flat + UP * 2 + view * 3, P)
	await frames.call(1.0)
	t.check(player.is_resting() and far > 2.6 and back.call() < 2.5 and back.call() > 1.5, "devant une porte : la caméra ne passe pas dessous (à %.1f, puis %.1f)" % [far, back.call()])
	# H le ramène à son chez-soi d'avant, pas au lit.
	t.check(game.home_raft == 0 and sp.home_base == 0, "dormir à terre ne fait pas un chez-soi")
	player.go_home()
	await t._frames(5)
	t.check(not player.is_resting() and player.global_position.distance_to(server.spawn_point) < 3.0, "H : au point d'arrivée, comme avant (%s)" % (player.global_position - server.spawn_point))
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()
	VisualSettings._relief = keep
