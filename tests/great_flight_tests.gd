extends "res://tests/great_tests.gd"
## Tests des vols du dragon éveillé (docs/plan_creatures.md §9, étape G4) : ses rondes, son
## ombre sur chacun, le perchoir du soir, son déménagement. "--only=grandes créatures, vol".

const FLIGHT_SEEDS := 12
const NOON := 0.5209


func run() -> void:
	t._test("grandes créatures, vol : une ronde, l'ombre sur chacun", _test_plan)
	t._test("grandes créatures, vol : jamais un à-coup", _test_smooth)
	t._test("grandes créatures, vol : le soleil que l'on voit est celui de l'ombre", _test_sun)
	t._test("grandes créatures, vol : ce qui ne se lit pas", _test_flight_bad)
	t._test("grandes créatures, vol : la première ombre, même en marchant", _test_first_shadow)
	t._test("grandes créatures, vol : du réveil le matin à la première ronde", _test_first_day)
	t._test("grandes créatures, vol : à l'abri, puis un jour sur deux", _test_sheltered)
	t._test("grandes créatures, vol : le soir près d'une pierre, le matin au nid", _test_perch)
	t._test("grandes créatures, vol : le soir, jamais sur les rochers d'un filon", _test_perch_rocks)
	t._test("grandes créatures, vol : une base trop près, il change de nid", _test_moves)
	t._test("grandes créatures, vol : son chemin plié, le même chez les joueurs", _test_bent_seen)
	t._test("grandes créatures, vol : on a bâti chez lui pendant qu'il dormait ailleurs", _test_built_while_away)
	t._test("grandes créatures, vol : personne n'est encore là", _test_nobody_yet)
	t._test("grandes créatures, vol : son ombre sur l'eau", _test_water_shade)
	t._test("grandes créatures, vol : le dragon en vol à l'écran", _test_actor_flight)
	t._test("grandes créatures, vol : à la longue-vue, tous ses détails", _test_spyglass)


func _place_on(shape: WorldShape, x: int, z: int) -> Vector3:
	return Vector3(x + 0.5, maxi(shape.surface_height(x, z), WS.SEA_LEVEL), z + 0.5)


## L'eau ne reçoit pas les ombres : la sienne y est peinte, là où le serveur la calcule.
func _test_water_shade() -> void:
	var strokes := DragonPose.flying().strokes()
	var allure: Allure = load("res://client/allure/peint/allure.gd").new()
	var eau: ShaderMaterial = allure.matiere_eau()
	t.check(strokes[0].size() == 2 * allure.TRAITS_VOL and strokes[1].size() == allure.TRAITS_VOL, "autant de traits que le shader en lit")
	var sun := DayCycle.sun_direction(NOON)
	allure._soleil = sun
	var body := Vector3(500, WS.SEA_LEVEL + 60, 500)
	var points := PackedVector3Array()
	for p: Vector3 in strokes[0]:
		points.append(body + p)
	allure.ombre_en_vol(points, strokes[1])
	var box: Vector4 = eau.get_shader_parameter("vol_boite")
	var feet := Vector2(body.x, body.z) - DragonRound.shade(NOON) * 60.0
	t.check(eau.get_shader_parameter("nombre_vol") == allure.TRAITS_VOL and Rect2(box.x, box.y, box.z - box.x, box.w - box.y).has_point(feet), "elle est sous lui, du côté opposé au soleil")
	t.check(box.z - box.x > 20.0 and box.z - box.x < 40.0, "large comme ses ailes (%.0f blocs)" % (box.z - box.x))
	allure.ombre_en_vol(PackedVector3Array(), PackedFloat32Array())
	t.check(eau.get_shader_parameter("nombre_vol") == 0, "posé ou parti, il n'en reste rien")


## Huit joueurs dispersés, servis en cinq rondes au plus, l'ombre à 8 blocs de chacun.
func _test_plan() -> void:
	var rng := RandomNumberGenerator.new()
	var worst := 0.0
	var most := 0
	var low := INF
	var late := 0.0
	for s in FLIGHT_SEEDS:
		rng.seed = s
		var shape := WorldShape.new(s)
		var nest := _place_on(shape, 700, 640)
		var left := []
		for i in 8:
			left.append({"key": str(i), "at": _place_on(shape, rng.randi_range(350, 1650), rng.randi_range(350, 1650))})
		var rounds := 0
		while not left.is_empty() and rounds < 9:
			rounds += 1
			var stops := DragonRound.order(left, nest, 128 * 12.0)
			var plan := DragonRound.plan(shape, {"pos": nest, "yaw": 0.0}, Transform3D(Basis(), nest), 0.0, NOON, stops, 148.0)
			var f: DragonFlight = plan["flight"]
			for q: Dictionary in plan["passes"]:
				worst = maxf(worst, DragonRound.miss(f.position_at(q["t"]), q["at"], NOON + q["t"] / WS.DAY_LENGTH))
				late = maxf(late, q["t"])
				left = left.filter(func(e: Dictionary) -> bool: return e["key"] != q["key"])
			var d := 300.0 # près du nid, la montagne peut monter plus vite que lui
			while d < f.route.length - 300.0:
				var b: Vector3 = f.route.place(d)[0]
				low = minf(low, b.y - maxi(shape.surface_height(floori(b.x), floori(b.z)), WS.SEA_LEVEL))
				d += 8.0
		most = maxi(most, rounds)
	t.check(worst <= WS.GREAT_SHADOW_NEAR, "l'ombre à %.1f blocs au plus de chacun" % worst)
	t.check(most <= 5, "huit joueurs dispersés servis en %d rondes au plus" % most)
	t.check(late <= WS.GREAT_ROUND_MOST and NOON + late / WS.DAY_LENGTH <= WS.GREAT_ROUND_TO, "le dernier au bout de %.0f s" % late)
	t.check(low >= WS.GREAT_ROUND_HIGH - 20.0, "en route, %.0f blocs au moins au-dessus du sol" % low)
	# Sa promenade à lui.
	var shape := WorldShape.new(3)
	var nest := _place_on(shape, 700, 640)
	var a := DragonRound.ring(shape, nest, 4)
	t.check(a == DragonRound.ring(shape, nest, 4) and a != DragonRound.ring(shape, nest, 6), "sa promenade : la même pour un jour donné, une autre un autre jour")
	var alone := DragonRound.plan(shape, {"pos": nest, "yaw": 0.0}, Transform3D(Basis(), nest), 0.0, NOON, a, 148.0)
	t.check((alone["flight"] as DragonFlight).duration() <= 148.0 and (alone["flight"] as DragonFlight).duration() > 80.0, "elle dure %.0f s" % (alone["flight"] as DragonFlight).duration())
	# Une tour sur son chemin : il passe au-dessus.
	var mid: Vector3 = (alone["flight"] as DragonFlight).route.place(600.0)[0]
	var tall := mid.y + 10.0
	var over := DragonRound.plan(shape, {"pos": nest, "yaw": 0.0}, Transform3D(Basis(), nest), 0.0, NOON, a, INF,
		func(at: Vector2, y: float) -> bool: return at.distance_to(Vector2(mid.x, mid.z)) < 12.0 and y < tall)
	t.check((over["flight"] as DragonFlight).route.place(600.0)[0].y >= tall + WS.GREAT_ROUND_OVER - 8.0, "au-dessus d'une tour, il monte")


func _any_flight(s := 3) -> Dictionary:
	var shape := WorldShape.new(s)
	var nest := _place_on(shape, 700, 640)
	return DragonRound.plan(shape, {"pos": nest, "yaw": 1.0}, Transform3D(Basis(Vector3.UP, 2.0), nest), 10.0, NOON,
		[{"key": "a", "at": _place_on(shape, 900, 800)}] + DragonRound.ring(shape, nest, 2), 148.0)


func _test_smooth() -> void:
	var f: DragonFlight = _any_flight()["flight"]
	var speed := 0.0
	var turn := 0.0
	var time := 10.0
	var last := f.transform_at(time)
	t.check(last.origin == f.from and absf(angle_difference(last.basis.get_euler().y, 1.0)) < 0.01, "il part d'où il était couché")
	while time < 10.0 + f.duration() + 1.0:
		time += 0.1
		var now := f.transform_at(time)
		speed = maxf(speed, now.origin.distance_to(last.origin) / 0.1)
		turn = maxf(turn, now.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion()) / 0.1)
		last = now
	t.check(speed <= 12.5, "jamais plus de %.1f blocs par seconde" % speed)
	t.check(turn < 1.6, "il ne pivote jamais d'un coup (%.2f radian par seconde au plus)" % turn)
	t.check(last.origin.distance_to(f.route.points[-1]) < 0.01 and absf(angle_difference(last.basis.get_euler().y, 2.0)) < 0.01, "il se couche où il faut")
	# Un chemin plié en plein vol part de l'endroit même, du même côté.
	var shape := WorldShape.new(3)
	var at := 60.0
	var way := f.way_at(at)
	var bent: DragonFlight = DragonRound.plan(shape, {"pos": f.position_at(at), "yaw": atan2(-way.x, -way.z), "rolling": true},
		Transform3D(Basis(Vector3.UP, 2.0), f.from), 10.0 + at, NOON, [{"key": "a", "at": _place_on(shape, 940, 700)}], 90.0)["flight"]
	t.check(bent.position_at(0.0).distance_to(f.position_at(at)) < 0.01 and bent.way_at(0.0).angle_to(way) < 0.25, "un chemin plié continue le premier")


func _test_sun() -> void:
	var peint: Script = load("res://client/allure/peint/allure.gd")
	var worst := 0.0
	for i in 13:
		var time := lerpf(WS.GREAT_ROUND_FROM, WS.GREAT_ROUND_TO, i / 12.0)
		worst = maxf(worst, (peint.vers_soleil(time) as Vector3).angle_to(DayCycle.sun_direction(time)))
	t.check(rad_to_deg(worst) < 1.0, "aventure peinte : %.2f degré d'écart au plus" % rad_to_deg(worst))
	var sky := SkyController.new()
	t.root.add_child(sky)
	for time: float in [0.53, 0.6, 0.64]:
		sky.time = time
		sky.apply() if sky.has_method("apply") else sky._process(0.0)
		if sky.sun != null:
			t.check(sky.sun.global_basis.z.angle_to(DayCycle.sun_direction(time)) < 0.02, "les autres styles, à %.1f h" % (time * 24))
	sky.free()


func _test_flight_bad() -> void:
	var f: DragonFlight = _any_flight()["flight"]
	var again := DragonFlight.from_network(bytes_to_var(var_to_bytes(f.to_network())))
	var same := again != null
	for i in 40:
		same = same and again.transform_at(10.0 + i * 4.0).is_equal_approx(f.transform_at(10.0 + i * 4.0))
	t.check(same, "la même place chez chacun")
	t.check(var_to_bytes(f.to_network()).size() < 6000, "un vol tient en %d octets" % var_to_bytes(f.to_network()).size())
	for bad: Variant in [null, 3, {}, {"start": NAN}, {"start": 1.0, "from": Vector3.ZERO, "from_yaw": 0.0, "to_yaw": 0.0, "route": {}}]:
		t.check(DragonFlight.from_network(bad) == null, "vol illisible : %s" % [bad])


# --- Chez le serveur -------------------------------------------------------------------------

## Le dragon éveillé, à son nid ; et `names` joueurs, là où `at` le dit.
func _awake(hour: float, places: Array) -> GameServer:
	var server := await _ready_server(hour)
	var keeper := server.great_keeper
	keeper._dragon()["awake_day"] = 1
	keeper._rest(GreatBeasts.DRAGON, keeper.nest.place.origin)
	await _laid(keeper)
	for i in places.size():
		var p := ServerPlayer.new(20 + i, "Joueur%d" % i, "")
		p.arrived = true
		p.position = places[i]
		server.players[p.peer_id] = p
	return server


func _end(server: GameServer) -> void:
	server.players.clear()
	_stop(server)
	t._cleanup_test_world()


## Le temps passe, pour les créatures et pour le monde ; `each` : à chaque quart de seconde.
## L'horloge n'avance qu'ici, à pas fixe, et s'arrête pendant qu'un vol se prépare dans son
## fil : sinon ce que l'on mesure dépendrait de la machine.
func _live(server: GameServer, until: Callable, most: float, each := Callable()) -> bool:
	var keeper := server.great_keeper
	keeper.set_physics_process(false)
	var end := keeper.clock + most
	while keeper.clock < end and not until.call():
		var step := 0.25 if keeper._planning < 0 and keeper._composing < 0 else 0.0
		if step > 0.0:
			server.world_time += step / WS.DAY_LENGTH
			if each.is_valid():
				each.call()
		keeper._since_check = 1.0
		keeper._physics_process(step)
		await t.process_frame
	keeper.set_physics_process(true)
	return until.call()


## Des prés à découvert, en plein soleil tout l'après-midi, à `far` blocs du nid.
func _meadows(server: GameServer, far: Array) -> Array:
	var shape := server.world.shape
	var nest := server.great_keeper.nest.place.origin
	var out := []
	for r: float in far:
		for i in 64:
			var way := Vector2.from_angle(TAU * i / 64.0) * r
			var p := _place_on(shape, floori(nest.x + way.x), floori(nest.z + way.y))
			var eye := p + Vector3.UP * WS.PLAYER_EYE_HEIGHT
			if Rect2(60, 60, WS.WORLD_SIZE - 120, WS.WORLD_SIZE - 120).has_point(Vector2(p.x, p.z)) and p.y > WS.SEA_LEVEL \
					and [NOON, 0.58, 0.64].all(func(h: float) -> bool: return HerdSites.sight_clear(shape, eye, eye + DayCycle.sun_direction(h) * 160.0)):
				out.append(p)
				break
	return out


func _test_first_shadow() -> void:
	var server := await _awake(0.45, [])
	var keeper := server.great_keeper
	var spots := _meadows(server, [220.0, 380.0, 330.0])
	t.check(spots.size() == 3, "trois prés au soleil")
	for i in spots.size():
		var p := ServerPlayer.new(20 + i, "Joueur%d" % i, "")
		p.arrived = true
		p.position = spots[i]
		server.players[p.peer_id] = p
	await _live(server, func() -> bool: return keeper.flight != null, 10.0)
	t.check(keeper.flight == null and keeper._planning < 0, "le matin, il dort")
	server.set_world_time(WS.GREAT_ROUND_FROM + 0.0005)
	await _live(server, func() -> bool: return keeper.flight != null, 10.0)
	t.check(keeper.flight != null and keeper.doing[GreatBeasts.DRAGON]["activity"] == GreatRoute.Activity.MOVING and not keeper._is_lying(), "12 h 30 : il s'en va")
	var entry := keeper.entry(GreatBeasts.DRAGON)
	t.check(DragonFlight.from_network(entry["flight"]) != null, "et chacun le reçoit")
	# L'un marche tout droit, un autre va et vient ; le troisième ne bouge pas.
	var walker: ServerPlayer = server.players[20]
	var pacer: ServerPlayer = server.players[21]
	var step := [0]
	var near := [INF, INF] # au plus près de l'ombre
	var each := func() -> void:
		step[0] += 1
		for i in 2 if keeper.flight != null else 0:
			near[i] = minf(near[i], DragonRound.miss(keeper.flight.position_at(keeper.clock - keeper.flight.start), [walker, pacer][i].position, server.world_time))
		if near[0] > 8.0:
			walker.position += Vector3(1.0, 0, 0.4)
			walker.position.y = maxi(server.world.shape.surface_height(floori(walker.position.x), floori(walker.position.z)), WS.SEA_LEVEL)
		if (step[0] / 24) % 2 == 0:
			pacer.position.x += 1.0
		else:
			pacer.position.x -= 1.0
	await _live(server, func() -> bool: return keeper.flight == null, 330.0, each)
	t.check(keeper.flight == null and keeper.nest != null, "il est rentré")
	for id: int in server.players:
		var p: ServerPlayer = server.players[id]
		t.check(p.great.has("shadow") or p != server.players[22] and SaveData.int_of(p.great.get("shadow_tries")) == 1, "%s : %s" % [p.nickname, p.great])
	t.check(server.players[22].great.has("shadow") and server.players[22].journal.has(Journal.GRANDES, GreatBeasts.DRAGON), "qui ne bouge pas a eu son ombre, et sa page avec")
	t.check(near[0] <= WS.GREAT_SHADOW_NEAR, "qui marche tout droit l'a sur lui, à %.1f blocs près" % near[0])
	# Son dernier regard est 2,5 s avant : un demi-tour à cet instant fait 20 blocs, et il
	# reviendra demain.
	t.check(near[1] <= 20.0, "qui va et vient la voit passer, à %.1f blocs" % near[1])
	t.check(SaveData.int_of(keeper._dragon().get("round_day")) == DayCycle.day_number(server.world_time), "sa ronde du jour est faite")
	server.set_world_time(floorf(server.world_time) + 0.55)
	await _live(server, func() -> bool: return keeper.flight != null, 5.0)
	t.check(keeper.flight == null, "une seule par jour")
	_end(server)


## La journée de --essai-dragon : on rallume sa pierre le matin, et l'on ne bouge plus.
func _test_first_day() -> void:
	var server := await _ready_server(0.4)
	var keeper := server.great_keeper
	var nest := keeper.nest.place.origin
	var p := ServerPlayer.new(20, "Joueur", "")
	p.arrived = true
	p.position = Vector3(keeper._stone().pos) + Vector3(3.5, 0, 0.5)
	server.players[20] = p
	keeper._stone().lit = true
	t.check(await _live(server, func() -> bool: return keeper.is_awake(), 120.0), "le matin, il ouvre les yeux")
	t.check(await _live(server, func() -> bool: return keeper.flight != null, 260.0), "l'après-midi, il part en ronde")
	t.check(DayCycle.phase(server.world_time) >= WS.GREAT_ROUND_FROM and DayCycle.phase(server.world_time) < 0.54, "à 12 h 30 (%s)" % DayCycle.clock_text(server.world_time))
	t.check(keeper._passes.size() == 1 and keeper._passes[0]["key"] == p.key, "vers qui n'a pas eu son ombre")
	await _live(server, func() -> bool: return keeper.flight == null, 330.0)
	t.check(p.great.has("shadow") or p.great.get("shadow_tries") == 1, "ce qu'il en a eu est noté : %s" % p.great)
	t.check(keeper.nest.place.origin.distance_to(nest) < 0.01, "rentré à son nid")
	t.check(await _live(server, func() -> bool: return keeper.flight != null, 400.0) and DayCycle.phase(server.world_time) >= WS.GREAT_PERCH_FROM - 0.001 \
		or GreatSites.perch(server.world.shape, keeper._stone().pos).x < 0, "le soir, il vient dormir près de la pierre")
	_end(server)


func _test_sheltered() -> void:
	var server := await _awake(0.45, [])
	var keeper := server.great_keeper
	var spot: Vector3 = _meadows(server, [150.0])[0]
	var p := ServerPlayer.new(20, "Joueur", "")
	p.arrived = true
	p.position = spot
	server.players[20] = p
	var roof := Vector3i(spot.floor()) + Vector3i(0, 3, 0)
	for x in range(-3, 4):
		for z in range(-3, 4):
			server.world.edits.set_block(roof + Vector3i(x, 0, z), Blocks.PLANKS, Blocks.AIR)
	var flew := []
	for day in range(1, 9):
		server.set_world_time(day - 1 + WS.GREAT_ROUND_FROM + 0.0005)
		if await _live(server, func() -> bool: return keeper.flight != null, 4.0):
			flew.append(DayCycle.day_number(server.world_time))
			var passed := func() -> bool: return keeper._passes.is_empty()
			await _live(server, passed, 200.0)
			keeper._land() # le retour, on l'a vu ailleurs
			await _laid(keeper)
	t.check(not p.great.has("shadow") and p.great.get("shadow_tries") == 3, "sous son toit : trois essais, puis plus (%s)" % p.great)
	t.check(flew.size() == 5 and flew[2] - flew[0] == 2 and flew[3] - flew[2] == 2 and flew[4] - flew[3] == 2, "trois jours de suite, puis un sur deux : %s" % [flew])
	t.check(ServerPlayer.KNOWN_KEYS.has("great") and p.to_dict()["great"]["shadow_tries"] == 3, "ses essais se gardent")
	_end(server)


func _test_perch() -> void:
	var server := await _awake(0.45, [])
	var keeper := server.great_keeper
	var nest := keeper.nest.place.origin
	var stone := keeper._stone()
	var p := ServerPlayer.new(20, "Joueur", "")
	p.arrived = true
	p.position = Vector3(stone.pos) + Vector3(3.5, 0, 0.5)
	server.players[20] = p
	server.set_world_time(WS.GREAT_PERCH_FROM + 0.001)
	await _live(server, func() -> bool: return keeper.flight != null, 5.0)
	t.check(keeper.flight == null, "aucune pierre rallumée : il reste au nid")
	# Toutes rallumées : l'une au moins a un replat.
	var state := server.waystone_keeper.state
	var found := false
	for key in keeper._stone_keys():
		for other in keeper._stone_keys():
			state.stones[other].lit = other == key
		p.position = Vector3(state.stones[key].pos) + Vector3(3.5, 0, 0.5)
		keeper._perch_day = 0
		if await _live(server, func() -> bool: return keeper.flight != null, 2.0):
			stone = state.stones[key]
			found = true
			break
	t.check(found, "près d'une pierre rallumée, il y a un replat")
	var ends := keeper.flight.transform_at(keeper.flight.start + 999.0)
	await _live(server, func() -> bool: return keeper.flight == null, 250.0)
	await _laid(keeper)
	t.check(keeper.nest.place.is_equal_approx(ends), "couché là où son vol finit, tourné pareil")
	var to_stone := Vector3(stone.pos) + Vector3(0.5, 0, 0.5) - ends.origin
	var head := ends.basis * keeper.nest.body.head.origin
	t.check(Vector2(head.x, head.z).dot(Vector2(to_stone.x, to_stone.z)) > 0.0, "la tête du côté de la pierre")
	var lies := keeper.nest.place.origin
	var far := Vector2(lies.x - stone.pos.x, lies.z - stone.pos.z).length()
	t.check(far >= WS.GREAT_PERCH_NEAR - 1 and far <= WS.GREAT_PERCH_FAR + 1, "il s'est couché à %.0f blocs d'elle" % far)
	var late := ServerPlayer.new(21, "Venu plus tard", "")
	late.arrived = true
	late.position = lies + Vector3(20, 0, 0)
	late.position.y = maxf(late.position.y, server.world.shape.surface_height(floori(late.position.x), floori(late.position.z)) + 1.0)
	late.yaw = -PI * 0.5 # le dos tourné
	server.players[21] = late
	await _live(server, func() -> bool: return false, 2.0)
	t.check(not late.journal.has(Journal.GRANDES, GreatBeasts.DRAGON), "passer sans le voir ne donne pas sa page")
	late.yaw = PI * 0.5
	await _live(server, func() -> bool: return late.journal.has(Journal.GRANDES, GreatBeasts.DRAGON), 5.0)
	t.check(late.journal.has(Journal.GRANDES, GreatBeasts.DRAGON), "qui n'était pas à son réveil a sa page en le trouvant là")
	var refused := func(at: Vector3) -> bool: # le milieu du rond peut être vide
		return range(-5, 6).any(func(x: int) -> bool: return keeper.build_refusal(Vector3i(at.floor()) + Vector3i(x, 0, 0)) == GreatKeeper.LYING_REFUSAL)
	t.check(refused.call(lies) and not refused.call(nest), "là, on ne creuse pas sous lui ; son nid vide est libre")
	t.check(keeper._home() == Vector3i(nest.floor()), "son nid reste son nid")
	var back: Vector3 = keeper.nest.place * (keeper.nest.body.rings[12][0] as Vector3)
	late.position = Vector3(back.x, keeper.nest.top_at(back.x, back.z) + 0.01, back.z)
	p.position = nest
	server.set_world_time(ceilf(server.world_time) + WS.WAKE_PHASE + 0.02)
	await _live(server, func() -> bool: return keeper.flight != null, 5.0)
	t.check(keeper.flight != null and _is_beside(late, lies), "au matin, il rentre ; qui était sur lui est posé à côté")
	await _live(server, func() -> bool: return keeper.flight == null, 250.0)
	t.check(keeper.nest.place.origin.distance_to(nest) < 0.01 and _is_beside(p, nest), "à son nid ; qui s'y trouvait lui a fait place")
	_end(server)


static func _is_beside(p: ServerPlayer, at: Vector3) -> bool:
	return Vector2(p.position.x - at.x, p.position.z - at.z).length() > DragonNest.HALF


## Les rochers veinés montrent un filon à suivre : il ne s'y couche pas.
func _test_perch_rocks() -> void:
	var server := await _awake(0.45, [])
	var keeper := server.great_keeper
	var state := server.waystone_keeper.state
	var p := ServerPlayer.new(20, "Joueur", "")
	p.arrived = true
	server.players[20] = p
	server.set_world_time(WS.GREAT_PERCH_FROM + 0.001)
	keeper.set_physics_process(false)
	var perches := 0
	var over := 0
	for key in keeper._stone_keys():
		for other in keeper._stone_keys():
			state.stones[other].lit = other == key
		p.position = Vector3(state.stones[key].pos) + Vector3(3.5, 0, 0.5)
		keeper._prepare_perch()
		while not WorkerThreadPool.is_task_completed(keeper._planning):
			await t.process_frame
		WorkerThreadPool.wait_for_task_completion(keeper._planning)
		keeper._planning = -1
		if not keeper._planned.has("to"):
			continue
		perches += 1
		var to: Vector3 = keeper._planned["to"].origin
		for rocks: Array in state.veins.values():
			for r: Dictionary in rocks:
				over += int(Vector2(r["pos"].x + 0.5 - to.x, r["pos"].z + 0.5 - to.z).length() < WS.GREAT_NEST_HALF)
	keeper._planned = {}
	keeper.set_physics_process(true)
	t.check(perches > 3 and over == 0, "%d places près de %d pierres, rochers recouverts : %d" % [perches, state.stones.size(), over])
	_end(server)


## Chez un joueur, comme dans GreatField : il reçoit ce qui part, et suit à son heure.
func _follow(server: GameServer, field: GreatField, read: Array, id: int) -> Vector3:
	var calls: Array = (server.game.multiplayer as Object).calls
	while read[0] < calls.size():
		var c: Dictionary = calls[read[0]]
		read[0] += 1
		if c["peer"] == id and c["method"] == "receive_great":
			field.receive(bytes_to_var(var_to_bytes(c["args"][0])))
	field.clock.time = server.great_keeper.clock
	var d: Dictionary = field.beasts[GreatBeasts.DRAGON]
	if d["next"] != null and field.clock.time >= (d["next"] as DragonFlight).start:
		d["flight"] = d["next"]
		d["next"] = null
	return (field.place(GreatBeasts.DRAGON) as Transform3D).origin


## Quelqu'un marche : le serveur plie le chemin, et ceux qui regardent voient le même.
func _test_bent_seen() -> void:
	var server := await _awake(0.45, [])
	var keeper := server.great_keeper
	var p := ServerPlayer.new(20, "Joueur", "")
	p.arrived = true
	p.position = _meadows(server, [260.0])[0]
	server.players[20] = p
	var field := GreatField.new()
	field.set_process(false)
	field.setup(bytes_to_var(var_to_bytes(keeper.network_state())))
	var read := [((server.game.multiplayer as Object).calls as Array).size()]
	server.set_world_time(WS.GREAT_ROUND_FROM + 0.0005)
	await _live(server, func() -> bool: return keeper.flight != null, 10.0)
	var way := Vector3(WS.WORLD_SIZE * 0.5 - p.position.x, 0, WS.WORLD_SIZE * 0.5 - p.position.z).normalized()
	var seen := {"gap": 0.0, "bends": 0, "last": keeper.flight}
	var each := func() -> void:
		if keeper.flight == null:
			return
		seen["bends"] += int(keeper.flight != seen["last"])
		seen["last"] = keeper.flight
		var off := _follow(server, field, read, 20).distance_to(keeper.flight.transform_at(keeper.clock).origin)
		seen["gap"] = maxf(seen["gap"], off)
		p.position += way * 1.1
		p.position.y = maxi(server.world.shape.surface_height(floori(p.position.x), floori(p.position.z)), WS.SEA_LEVEL)
	await _live(server, func() -> bool: return keeper.flight == null, 330.0, each)
	t.check(seen["bends"] > 2 and keeper.flight == null, "elle marche : %d chemins refaits, puis il rentre" % seen["bends"])
	t.check(seen["gap"] < 0.5, "le dragon qu'elle voit est celui du serveur, à %.2f bloc près" % seen["gap"])
	field.free()
	_end(server)


## Le soir il dort près d'une pierre ; on bâtit à son nid ; le matin il s'en trouve un autre.
func _test_built_while_away() -> void:
	var server := await _awake(0.45, [])
	var keeper := server.great_keeper
	var home: Vector3i = keeper._home()
	var p := ServerPlayer.new(20, "Joueur", "")
	p.arrived = true
	p.great["shadow"] = 1
	p.position = Vector3(home) + Vector3(90, 0, 0)
	server.players[20] = p
	# Couché ailleurs, comme le soir.
	server.set_world_time(1.9)
	var away: Vector3 = _meadows(server, [150.0])[0]
	keeper._rest(GreatBeasts.DRAGON, away, 0.0)
	await _laid(keeper)
	# On y bâtit pendant que son retour se calcule : il ne part pas.
	keeper._prepare(home, [], INF)
	var hut := _build(server, home, 2, 3)
	WorkerThreadPool.wait_for_task_completion(keeper._planning)
	keeper._planning = -1
	keeper._take_off()
	t.check(keeper._planned.has("flight") and keeper.flight == null, "une cabane posée à l'instant où il partait : il reste où il est")
	var cut := keeper.nest.place.origin.distance_to(away)
	server.set_world_time(2.0 + WS.WAKE_PHASE + 0.02)
	await _live(server, func() -> bool: return keeper.flight != null, 10.0)
	t.check(cut < 0.1 and keeper.flight != null and keeper._new_nest != null, "une cabane à son nid : au matin, il en cherche un autre")
	# Où il va se coucher, on ne bâtit plus : ce serait sous lui.
	var lands := Vector3i((keeper.doing[GreatBeasts.DRAGON]["route"] as GreatRoute).points[0].floor())
	t.check(keeper.build_refusal(lands + Vector3i.UP) == GreatKeeper.COMING_REFUSAL and keeper.build_refusal(lands + Vector3i(0, 1, 9)) == ""
		and GameServer.is_refusal_text(GameServer.refusal_text(GreatKeeper.COMING_REFUSAL)), "en vol, sa place l'attend : « %s »" % GameServer.refusal_text(GreatKeeper.COMING_REFUSAL))
	t.check(server.bases.creation_refusal(p, lands + Vector3i(9, 1, 0)) == GreatKeeper.NEAR_AWAKE_REFUSAL, "ni base : « %s »" % GreatKeeper.NEAR_AWAKE_REFUSAL)
	var field := GreatField.new()
	field.setup(bytes_to_var(var_to_bytes(keeper.network_state())))
	var agree := true
	for x in range(-8, 9):
		for y in range(-9, 9, 3):
			for z in range(-8, 9):
				var c := lands + Vector3i(x, y, z)
				agree = agree and field.keeps(c) == (keeper.build_refusal(c) != "")
	t.check(agree, "le joueur et le serveur refusent les mêmes blocs")
	field.free()
	await _live(server, func() -> bool: return keeper.flight == null, 330.0)
	await _laid(keeper)
	t.check(keeper.flight == null and keeper._home() == Vector3i(keeper.nest.place.origin.floor()) and keeper._home() != home, "il y est, c'est le sien")
	t.check(_stands(server, hut) and hut.all(func(c: Vector3i) -> bool: return keeper.build_refusal(c) == ""), "la cabane est entière, et se reprend")
	_end(server)


## Un monde qu'on rouvre à midi et demi, ou le soir : le temps que quelqu'un arrive, rien ne
## se perd de ce qu'il a à faire ce jour-là.
func _test_nobody_yet() -> void:
	for evening: bool in [false, true]:
		var server := await _awake(0.45, [])
		var keeper := server.great_keeper
		for key in keeper._stone_keys():
			server.waystone_keeper.state.stones[key].lit = true
		var p := ServerPlayer.new(20, "Joueur", "")
		var spot := {}
		for key in keeper._stone_keys():
			var foot: Vector3i = server.waystone_keeper.state.stones[key].pos
			if spot.is_empty() and GreatSites.perch(server.world.shape, foot).x >= 0:
				spot = {"at": Vector3(foot) + Vector3(3.5, 0, 0.5)}
		p.position = spot["at"] if evening else _meadows(server, [220.0])[0]
		server.players[20] = p # il charge encore
		keeper._dragon()["round_day"] = 1 if not evening else 3 # sa ronde est due, ou faite
		server.set_world_time(2.0 + (WS.GREAT_PERCH_FROM if evening else WS.GREAT_ROUND_FROM) + 0.001)
		await _live(server, func() -> bool: return keeper.flight != null, 8.0)
		t.check(keeper.flight == null, "%s, personne n'est arrivé : il attend" % ("le soir" if evening else "à midi et demi"))
		p.arrived = true
		t.check(await _live(server, func() -> bool: return keeper.flight != null, 8.0), "il arrive : %s" % ("il vient dormir près de sa pierre" if evening else "sa ronde commence"))
		_end(server)


func _test_moves() -> void:
	var server := await _awake(0.45, [])
	var keeper := server.great_keeper
	var nest := keeper.nest.place.origin
	var p := ServerPlayer.new(20, "Joueur", "")
	p.arrived = true
	p.great["shadow"] = 1
	p.position = nest + Vector3(60, 0, 0)
	server.players[20] = p
	keeper._dragon()["round_day"] = 1
	var base := BaseManager.BaseData.new()
	base.id = 77
	base.totem = Vector3i(nest.floor()) + Vector3i(40, 1, 0)
	server.bases.bases[77] = base
	server.set_world_time(1.0 + WS.GREAT_ROUND_FROM + 0.0005)
	await _live(server, func() -> bool: return keeper.flight != null, 5.0)
	t.check(keeper.flight != null and keeper._new_nest != null, "une base à 40 blocs : il s'en va chercher un autre nid")
	t.check(keeper._home() == Vector3i(nest.floor()), "tant qu'il n'y est pas couché, rien n'est écrit")
	await _live(server, func() -> bool: return keeper.flight == null, 330.0)
	var now := keeper.nest.place.origin
	t.check(now.distance_to(nest) > WS.GREAT_NEST_BASE and keeper._home() == Vector3i(now.floor()) and not keeper._is_crowded(Vector3i(now.floor())), "nouveau nid, à %.0f blocs du premier" % now.distance_to(nest))
	server.bases.bases.erase(77)
	_end(server)


func _test_actor_flight() -> void:
	var world := World.new()
	var field := GreatField.new()
	field.world = world
	field.player = Player.new()
	field.set_process(false)
	var f: DragonFlight = _any_flight()["flight"]
	var route := GreatRoute.standing(f.route.points[-1], f.to_yaw)
	field.receive({"clock": 10.0, "key": GreatBeasts.DRAGON, "activity": GreatRoute.Activity.MOVING, "route": route.to_network(), "flight": f.to_network()})
	DragonView.prepare(VisualSettings.quality())
	var actor := DragonActor.new()
	actor.field = field
	t.root.add_child(field)
	field.add_child(actor)
	var time := 10.0
	var last := Vector3.INF
	var worst := 0.0
	while time < f.start + f.duration() + 2.0:
		time += 0.1
		field.clock.time = time
		if absf(time - 70.0) < 0.05: # son chemin plie
			var way := f.way_at(61.0)
			var bent: DragonFlight = DragonRound.plan(WorldShape.new(3), {"pos": f.position_at(61.0), "yaw": atan2(-way.x, -way.z), "rolling": true},
				Transform3D(Basis(Vector3.UP, 2.0), f.from), 71.0, NOON, [{"key": "a", "at": Vector3(940, 40, 700)}], 60.0)["flight"]
			field.receive({"key": GreatBeasts.DRAGON, "activity": GreatRoute.Activity.MOVING, "route": route.to_network(), "flight": bent.to_network()})
			t.check(field.beasts[GreatBeasts.DRAGON]["next"] != null and field.beasts[GreatBeasts.DRAGON]["flight"].start == 10.0, "le chemin plié attend son heure")
		if field.beasts[GreatBeasts.DRAGON]["next"] != null and time >= 71.0:
			field.beasts[GreatBeasts.DRAGON]["flight"] = field.beasts[GreatBeasts.DRAGON]["next"]
			field.beasts[GreatBeasts.DRAGON]["next"] = null
			f = field.beasts[GreatBeasts.DRAGON]["flight"]
		actor.play(time, 0.1)
		if last.is_finite():
			worst = maxf(worst, actor.head().distance_to(last))
		last = actor.head()
	t.check(worst < 3.6, "sa tête ne saute jamais, même quand son chemin plie (%.1f bloc par dixième au plus)" % worst)
	field.receive({"key": GreatBeasts.DRAGON, "activity": GreatRoute.Activity.REST, "route": route.to_network()})
	actor.play(time + 0.1, 0.1)
	t.check(actor.head().distance_to(last) < 1.0, "et il se retrouve couché sans saut")
	field.player.free()
	field.free()
	world.free()


## La longue-vue le grossit cinq fois : sa finesse suit ce que l'on voit, pas la distance.
func _test_spyglass() -> void:
	var near: float = VisualSettings.get_value("great_lod_distance")
	t.check(not DragonActor.is_far(near - 1.0, WS.FP_VIEW_FOV) and DragonActor.is_far(near + 1.0, WS.FP_VIEW_FOV), "à l'œil, sa finesse de loin commence à %.0f blocs" % near)
	t.check(not DragonActor.is_far(near * 4.0, WS.SPYGLASS_FOV) and DragonActor.is_far(near * 8.0, WS.SPYGLASS_FOV), "à la longue-vue, cinq fois plus loin")
	t.check(DragonActor.is_far(near * 0.95, WS.FP_VIEW_FOV, true) and DragonActor.is_far(near + 1.0, WS.PHOTO_FOV_MAX), "ni clignotement au bord, ni détails de moins au grand angle")
