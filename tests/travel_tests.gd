extends RefCounted
## Tests des passages (docs/plan_jalon11.md §4.2) : où l'on tient debout, d'où l'on part, où
## l'on arrive, les refus du serveur, ce qui se garde ; appelés par tests/run_tests.gd dont
## ils emploient les outils (`t`), avec la mer et le radeau d'essai de `b`. "--only=passage :".

const P := Blocks.PLANKS
const UP := Vector3i.UP
const FLAT: Array[Vector3i] = [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD]
## Une maison d'essai, loin au-dessus de tout relief.
const SKY := Vector3i(1000, 200, 1000)

var t: Object
var b: Object


func _init(tests: Object) -> void:
	t = tests
	b = load("res://tests/raft_build_tests.gd").new(tests)


func run() -> void:
	t._test("passage : une seconde entre deux déplacements", _test_rest)
	t._test("passage : une place debout sans traverser un mur", _test_standing)
	t._test("passage : une seule porte, à terre et à bord", _test_one_door)
	t._test("passage : un rapport d'avant ne tire plus en arrière", _test_old_reports)
	t._test("passage : H ne change pas de côté du mur", _test_home_side)
	t._test("passage : H deux fois dans la seconde", _test_home_twice)
	t._test("passage : la recette attend l'embrasement", _test_need)
	t._test("passage : quelle pierre pour quelle base", _test_stone_of)
	t._test("passage : la liste, son ordre et ses raisons", _test_places)
	t._test("passage : au nord-est, à 320 blocs", _test_way_text)
	t._test("passage : où se pose la pierre", _test_placement)
	t._test("passage : déjà venu", _test_visits)
	t._test("passage : déjà venu, dans le fichier", _test_visits_saved)
	t._test("passage : chez-soi chez un ami où l'on n'est jamais venu", _test_home_unseen)
	t._test("passage : d'une base à l'autre", _test_pass)
	t._test("passage : chaque refus", _test_refusals)
	t._test("passage : deux appuis sur E", _test_pass_twice)
	t._test("passage : l'arrivée", _test_arrival)
	t._test("passage : totem retiré, refondé, deux pierres", _test_refounded)
	t._test("passage : bases illisibles", _test_unreadable)
	t._test("passage : ce qui a été dit", _test_told)
	t._test("passage : fabriquée, posée, reprise", _test_real_stone)
	t._test("passage : relu par la version d'avant", _test_older_game)


func _test_rest() -> void:
	t.check(WS.MOVE_REST > 0.0 and WS.MOVE_REST < WS.BODY_TELEPORT_GRACE, "plus courte que l'attente du premier rapport")


# --- Où l'on tient debout ----------------------------------------------------------------

## Un petit monde : tout ce qui est sous 0 est plein, le reste vient de `cells`.
static func _blocks(cells: Dictionary) -> Callable:
	return func(c: Vector3i) -> int: return cells.get(c, Blocks.STONE if c.y < 0 else Blocks.AIR)


func _test_standing() -> void:
	var o := Vector3i.ZERO
	var at := _blocks({Vector3i(5, 0, 0): P, Vector3i(6, 1, 0): P, Vector3i(7, -1, 0): Blocks.WATER, Vector3i(8, 0, 0): Blocks.WATER})
	t.check(Standing.holds(o, at) and Standing.holds(Vector3i(5, 1, 0), at) and not Standing.holds(UP, at), "deux cases d'air sur un sol plein")
	for x in [5, 6, 7, 8]:
		t.check(not Standing.holds(Vector3i(x, 0, 0), at), "un bloc aux pieds, à la tête, l'eau dessous ou autour : non (%d)" % x)
	var high := Vector3i(0, WS.WORLD_HEIGHT - 2, 0)
	var top := func(c: Vector3i) -> int: return P if c == high + Vector3i.DOWN or c == high else Blocks.AIR
	t.check(Standing.holds(high, func(c: Vector3i) -> int: return P if c == high + Vector3i.DOWN else Blocks.AIR) and not Standing.holds(high + UP, top), "la tête reste dans le monde")

	# Autour d'un totem : ses côtés, puis le dessus.
	var totem := {o: Blocks.TOTEM}
	t.check(Standing.nearest(o, _blocks(totem)) == Vector3i.RIGHT, "en plein champ : à côté")
	var walls := totem.duplicate()
	for i in FLAT.size():
		for y in 4:
			walls[FLAT[i] + UP * y] = P
		var expected: Variant = FLAT[i + 1] if i + 1 < FLAT.size() else UP
		t.check(Standing.nearest(o, _blocks(walls)) == expected, "%d murs contre lui : %s" % [i + 1, expected])
	walls[UP * 2] = P
	t.check(Standing.nearest(o, _blocks(walls)) == null, "emmuré : aucune, même si dehors est à deux pas")
	t.check(Standing.nearest(o, func(_c: Vector3i) -> int: return P) == null, "tout est plein : aucune")
	t.check(Standing.nearest(o, _blocks(totem), func(c: Vector3i) -> bool: return c.x < 0) == Vector3i.LEFT, "la première qui plaît")

	# Un couloir trop bas pour s'y tenir, ouvert au bout : trois cases, pas une de plus.
	for far in [WS.BASE_RESPAWN_SEARCH, WS.BASE_RESPAWN_SEARCH + 1]:
		var low := totem.duplicate()
		for x in range(-1, 6):
			for z in [-1, 0, 1]:
				for y in 6:
					if z != 0 or x < 0 or y > 0 and x < far:
						low[Vector3i(x, y, z)] = P
		var out := Vector3i(far, 0, 0)
		t.check(Standing.nearest(o, _blocks(low)) == (out if far == WS.BASE_RESPAWN_SEARCH else null) and Standing.nearest(o, _blocks(low), Callable(), far) == out, "au bout d'un passage de %d cases" % far)

	# Au hasard : toujours la plus proche de celles où l'on arrive vraiment, et le lit la suit.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var right := 0
	var bed_right := 0
	var found := 0
	for i in 60:
		var cells := {}
		var r := WS.BASE_RESPAWN_SEARCH + 1
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				for z in range(-r, r + 1):
					cells[Vector3i(x, y, z)] = P if rng.randf() < 0.35 + 0.005 * i else Blocks.AIR
		var world := _blocks(cells)
		var steps := _steps_from(o, world)
		var best := INF
		for c: Vector3i in steps:
			if c != o and Standing.holds(c, world):
				best = minf(best, steps[c])
		var place: Variant = Standing.nearest(o, world)
		right += int(steps.get(place, INF) == best and (place == null or Standing.holds(place, world)))
		found += int(place != null)
		bed_right += int(Bed.way_out(Vector3i.DOWN, world) == (place if place != null else o if Standing.holds(o, world) else null))
	t.check(right == 60 and found > 10 and found < 60, "60 fouillis : la plus proche à pied (%d justes, %d avec une place)" % [right, found])
	t.check(bed_right == 60, "se relever d'un lit : la même place, sinon sur le lit (%d)" % bed_right)
	# Lire un bloc du monde coûte : haut contre un mur, on en cherche une à chaque case visée.
	var reads := {}
	var counted := func(c: Vector3i) -> int:
		reads[c] = reads.get(c, 0) + 1
		return Blocks.AIR
	t.check(Standing.nearest(o, counted) == null and reads.size() > 300 and reads.values().max() == 1, "en plein ciel : aucune, et chaque bloc n'est lu qu'une fois (%d)" % reads.size())


## Combien de pas de `start` à chaque case de `block_at` que l'on atteint sans traverser un
## bloc : redit tout autrement que Standing.nearest, en repassant partout jusqu'au repos.
static func _steps_from(start: Vector3i, block_at: Callable) -> Dictionary:
	var out := {start: 0}
	var r := WS.BASE_RESPAWN_SEARCH
	var changed := true
	while changed:
		changed = false
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				for z in range(-r, r + 1):
					var c := start + Vector3i(x, y, z)
					if c == start or Blocks.is_solid(block_at.call(c)):
						continue
					for d: Vector3i in FLAT + [UP, Vector3i.DOWN]:
						if out.get(c + d, 1 << 20) + 1 < out.get(c, 1 << 20):
							out[c] = out[c + d] + 1
							changed = true
	return out


# --- Une seule porte ---------------------------------------------------------------------

func _test_one_door() -> void:
	var all: Array = b._sea(b.v.house())
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var helm := r.shape.seat
	var tom: ServerPlayer = b._sailor(server, 5, "Tom", helm)
	var lea: ServerPlayer = b._sailor(server, 6, "Léa", helm)
	# À la barre, en pleine émote, une bête derrière lui, et il cherchait un filon.
	r.driver_peer = 5
	r.throttle = 1.0
	tom.emote = WS.EMOTES.keys()[0]
	var beast := AnimalKeeper.Beast.new()
	beast.herd = AnimalKeeper.Herd.new()
	beast.follow_key = tom.key
	server.animal_keeper._beasts_by_id[1] = beast
	server.waystone_keeper._strolls[tom.key] = [Vector2.ZERO, 0.0]
	log.take()
	var from := tom.position
	var shore := Vector3(1300.5, 70.0, 900.5)
	server._move_player_to(tom, shore)
	var said: Array[Dictionary] = log.take()
	t.check(r.driver_peer == 0 and r.throttle == 0.0 and t.RpcLog.of(said, "receive_drive_status") == [[5, 0]], "barre lâchée, et dite")
	t.check(tom.position == shore and tom.raft_id == 0 and tom.waits_ashore and not tom.waits_aboard, "à terre, radeau quitté")
	t.check(tom.emote == "" and t.RpcLog.of(said, "receive_player_emote") == [[6, 5, ""]], "émote finie, et dite aux autres")
	t.check(beast.follow_key == "", "la bête ne le suit plus")
	t.check(not server.waystone_keeper._strolls.has(tom.key), "il n'a pas marché jusque-là")
	t.check(server._moves_too_soon(tom) and not server._moves_too_soon(lea), "l'heure est notée")
	t.check(t.RpcLog.of(said, "receive_teleport").is_empty() and t.RpcLog.of(said, "receive_fainted").is_empty(), "l'arrivée reste à dire")
	# Ses rapports de la barre arrivent encore : ils ne l'y ramènent pas.
	server.handle_report_position(5, from, 0.0, 0.0, 1, helm)
	t.check(tom.raft_id == 0 and tom.position == shore, "un rapport du bord ne l'y remet pas")
	server.handle_report_position(5, shore, 0.0, 0.0, 0, Vector3.ZERO)
	t.check(not tom.waits_ashore and tom.position == shore, "puis il ouvre les yeux")
	# L'autre côté de la porte : à bord, même si le radeau file.
	server._move_player_to(tom, Vector3.ZERO, r, helm)
	t.check(tom.raft_id == 1 and tom.raft_local == helm and tom.waits_aboard and not tom.waits_ashore
		and tom.position.is_equal_approx(Raft.transform_at(r.position, r.yaw) * helm), "à bord : au radeau, pas à l'endroit")
	r.position += Vector3(40, 0, 0)
	server._carry_waiting()
	server.handle_report_position(5, shore, 0.0, 0.0, 0, Vector3.ZERO)
	t.check(tom.raft_id == 1 and tom.position.is_equal_approx(Raft.transform_at(r.position, r.yaw) * helm), "il le suit, un rapport de la terre n'y change rien")
	server._move_player_to(tom, shore)
	t.check(tom.waits_ashore and not tom.waits_aboard and tom.raft_id == 0, "et retour")
	server.animal_keeper._beasts_by_id.erase(1)
	b._close(server)
	# Personne ne déplace un joueur à côté d'elle : le suivi ne reprend qu'à l'entrée et là.
	var scripts: Array[String] = []
	for dir: String in t.GAME_SCRIPT_DIRS:
		t._scripts_in(dir, scripts)
	var doors := {}
	for path in scripts:
		var n := FileAccess.get_file_as_string(path).count(".start_tracking(")
		if n > 0:
			doors[path] = n
	t.check(doors == {"res://server/game_server.gd": 2}, "le suivi reprend à l'entrée d'un joueur et par cette porte, c'est tout (%s)" % doors)


# --- Rapports en route -------------------------------------------------------------------

func _test_old_reports() -> void:
	var left := Vector3(1000.5, 90.0, 1000.5)
	var home := Vector3(300.5, 80.0, 300.5)
	for preset: String in [WS.RULES_BALADE, WS.RULES_VOYAGE]:
		t._cleanup_test_world()
		var server: GameServer = t._start_server_only(preset)
		server.set_physics_process(false)
		t._give_stub_game(server)
		var p := server.new_player(21, "", "Ana", {})
		server.players[21] = p
		p.position = left
		p.start_tracking(Time.get_ticks_msec())
		server._move_player_to(p, home)
		# Le temps passe : de quoi faire des dizaines de blocs, si on les croyait.
		p._last_report_ms -= 1000
		for i in 5:
			server.handle_report_position(21, left + Vector3(i, 0, 0), 1.0, 0.0, 0, Vector3.ZERO)
			server._update_position(21, left + Vector3(i, 0, 0)) # jointe à une action
		t.check(p.position == home and p.waits_ashore and p.yaw != 1.0, "%s : partis d'avant, ignorés (à %.1f blocs)" % [preset, p.position.distance_to(home)])
		server.handle_report_position(21, home + Vector3(0.5, 0, 0), 1.0, 0.0, 0, Vector3.ZERO)
		t.check(p.position == home + Vector3(0.5, 0, 0) and not p.waits_ashore and p.yaw == 1.0, "%s : arrivé, il est cru" % preset)
		p._last_report_ms -= 1000
		server.handle_report_position(21, home + Vector3(3.0, 0, 0), 1.0, 0.0, 0, Vector3.ZERO)
		t.check(p.position == home + Vector3(3.0, 0, 0), "%s : et suivi ensuite" % preset)
		t.check(p.body == null or p.body.health == WS.BODY_HEALTH_MAX, "%s : rien n'a compté comme une chute" % preset)
		server.players.clear()
		t._drop_stub_game(server)
		t._stop_server_only()
		t._cleanup_test_world()

	# Le temps seul, sans serveur.
	var q := ServerPlayer.new(5, "Tom", "")
	var wait := func() -> void:
		q.position = home
		q.set_raft_position(0, Vector3.ZERO)
		q.wait_ashore(left, 1000)
	wait.call()
	t.check(not q.is_an_old_report(home + Vector3(20, 6, 0), 1300) and not q.waits_ashore, "premier rapport perdu, il vole déjà à 20 blocs : cru")
	t.check(not q.is_an_old_report(left, 1400), "une fois arrivé, il va où il veut")
	wait.call()
	var end := 1000 + roundi(WS.BODY_TELEPORT_GRACE * 1000.0)
	t.check(q.is_an_old_report(left, end - 1) and not q.is_an_old_report(left, end), "jamais plus de %.0f s" % WS.BODY_TELEPORT_GRACE)
	# Parti de tout près, il y retourne : à deux pas de l'arrivée, il y est.
	q.position = home
	q.wait_ashore(home + Vector3(3, 0, 0), 1000)
	t.check(q.is_an_old_report(home + Vector3(2.9, 0, 0), 1100) and not q.is_an_old_report(home + Vector3(1.9, 0, 0), 1200), "départ et arrivée voisins : pas figé")


# --- Rentrer chez soi --------------------------------------------------------------------

func _test_home_side() -> void:
	var all: Array = b._sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var tom: ServerPlayer = b._sailor(server, 5, "Tom")
	var world := server.world
	# Une pièce de 5 sur 5 sur un grand plancher, un totem contre le mur de l'est, des
	# meubles tout autour : à vol d'oiseau, le plus près est dehors.
	for x in range(-5, 7):
		for z in range(-5, 6):
			world.apply_block_change(SKY + Vector3i(x, -1, z), P)
			var in_wall := maxi(absi(x), absi(z)) == 3
			for y in 3:
				if in_wall:
					world.apply_block_change(SKY + Vector3i(x, y, z), P)
			if maxi(absi(x), absi(z)) <= 3:
				world.apply_block_change(SKY + Vector3i(x, 3, z), P)
	var totem := SKY + Vector3i(2, 0, 0)
	world.apply_block_change(totem, Blocks.TOTEM)
	for c: Vector3i in [Vector3i(2, 0, 1), Vector3i(2, 0, -1), Vector3i(2, 0, 2), Vector3i(2, 0, -2), Vector3i(1, 0, 0), Vector3i(1, 0, 1), Vector3i(1, 0, -1), Vector3i(0, 0, 0)]:
		world.apply_block_change(SKY + c, Blocks.WORKBENCH)
		world.apply_block_change(SKY + c + UP, P)
	var base := server.bases.create(tom, totem)
	server._set_home(tom, base.id, "")
	var inside := func(at: Vector3) -> bool: return AABB(Vector3(SKY) + Vector3(-2, 0, -2), Vector3(5, 3, 5)).has_point(at)
	var outside := SKY + Vector3i(4, 0, 0)
	t.check(server.handle_go_home(5) == "" and inside.call(tom.position) and Standing.holds(Vector3i(tom.position.floor()), world.get_block), "H : dans la pièce (%s)" % (tom.position - Vector3(SKY)))
	# Le côté du totem dégagé : juste là.
	world.apply_block_change(SKY + Vector3i(1, 0, 0), Blocks.AIR)
	world.apply_block_change(SKY + Vector3i(1, 1, 0), Blocks.AIR)
	t.check(server.home_position(base) == Vector3(SKY) + Vector3(1.5, 0, 0.5), "à côté du totem, au milieu de la case")
	# Le totem emmuré : la place libre la plus proche, comme avant, à travers le mur.
	for d in FLAT + [UP]:
		world.apply_block_change(totem + d, P)
	t.check(server.home_position(base) == Vector3(outside) + Vector3(0.5, 0, 0.5), "emmuré : au plus près quand même, de l'autre côté du mur (%s)" % (server.home_position(base) - Vector3(SKY)))

	# Sur un socle, ou des meubles contre lui : au sol, pas sur sa tête ni sur eux.
	var floor_at := SKY + Vector3i(40, 0, 0)
	for x in range(-5, 6):
		for z in range(-5, 6):
			world.apply_block_change(floor_at + Vector3i(x, -1, z), P)
	for tall in [1, 2]:
		base.totem = floor_at + UP * tall
		world.apply_block_change(base.totem + Vector3i.DOWN, Blocks.STONE)
		world.apply_block_change(base.totem, Blocks.TOTEM)
		t.check(server.home_position(base) == Vector3(floor_at + Vector3i.RIGHT) + Vector3(0.5, 0, 0.5), "sur un socle de %d : au pied du socle (%s)" % [tall, server.home_position(base) - Vector3(floor_at)])
	base.totem = floor_at
	for h in 3:
		world.apply_block_change(floor_at + UP * h, Blocks.TOTEM if h == 0 else Blocks.AIR)
	for d in FLAT:
		world.apply_block_change(floor_at + d, Blocks.CAMPFIRE)
	var by_fires := server.home_position(base) - Vector3(floor_at)
	t.check(by_fires.y == 0.0 and Vector2(by_fires.x - 0.5, by_fires.z - 0.5).length() < 2.5, "quatre feux contre lui : au sol, derrière eux (%s)" % by_fires)
	# Au fond d'un trou où il n'y a que lui : au bord ; fermé à sa hauteur, sur sa tête.
	for x in range(-3, 4):
		for z in range(-3, 4):
			if Vector2i(x, z) != Vector2i.ZERO:
				world.apply_block_change(floor_at + Vector3i(x, 0, z), P)
	t.check(server.home_position(base) == Vector3(floor_at + Vector3i.RIGHT + UP) + Vector3(0.5, 0, 0.5), "dans un trou à sa taille : au bord")
	for d in FLAT:
		for y in [1, 2, 3]:
			world.apply_block_change(floor_at + d + UP * y, P)
	world.apply_block_change(floor_at + UP * 3, P)
	t.check(server.home_position(base) == Vector3(floor_at + UP) + Vector3(0.5, 0, 0.5), "rien d'autre sans traverser un mur : sur sa tête")

	# Enfoui : au-dessus, à l'air libre. Sans base : au point de départ.
	var deep := Vector3i(floori(server.spawn_point.x), floori(server.spawn_point.y) - 30, floori(server.spawn_point.z))
	base.totem = deep
	for x in range(-3, 4):
		for y in range(-3, 4):
			for z in range(-3, 4):
				world.apply_block_change(deep + Vector3i(x, y, z), Blocks.STONE)
	var up := server.home_position(base)
	t.check(floori(up.x) == deep.x and floori(up.z) == deep.z and up.y > deep.y + 3 and world.get_block(Vector3i(up.floor())) == Blocks.AIR, "enfoui : à l'air libre au-dessus (%s)" % up)
	t.check(server.home_position(null) == server.spawn_point, "sans base : au point de départ")

	# Un radeau échoué contre le totem : pas dedans.
	var y := RaftWaters.LEVEL
	while not server.vehicles.occupies_block(Vector3i(floori(r.position.x), y, floori(r.position.z))):
		y += 1
	var deck := Vector3i(floori(r.position.x), y, floori(r.position.z))
	while server.vehicles.occupies_block(deck + Vector3i.LEFT):
		deck += Vector3i.LEFT
	for x in range(-4, 4):
		for z in range(-3, 4):
			for h in range(-1, 4):
				world.apply_block_change(deck + Vector3i(x, h, z), P if h < 0 else Blocks.AIR)
	base.totem = deck + Vector3i.LEFT
	world.apply_block_change(base.totem, Blocks.TOTEM)
	t.check(Standing.nearest(base.totem, world.get_block) == deck and server.home_position(base) == Vector3(base.totem + Vector3i.LEFT) + Vector3(0.5, 0, 0.5), "un radeau à côté : de l'autre côté du totem (%s)" % (server.home_position(base) - Vector3(base.totem)))

	# Chez lui à bord : au radeau, comme avant ; plus de couchette, à sa base.
	var bunk := Vector3i(0, 1, 0)
	server._set_raft_block(r, bunk, Blocks.BUNK)
	server._set_home(tom, base.id, r.owner_key, bunk)
	server.handle_go_home(5)
	t.check(tom.raft_id == 1 and tom.waits_aboard and tom.raft_local.distance_to(Vector3(bunk) + RaftShape.OFFSET) < 2.5, "chez lui à bord : au pied de sa couchette (%s)" % tom.raft_local)
	server._set_raft_block(r, bunk, Blocks.AIR)
	server.handle_go_home(5)
	t.check(tom.raft_id == 0 and tom.position == server.home_position(base), "la couchette n'y est plus : à sa base")
	b._close(server)


## Quelque chose l'en empêche (le jalon 15 dira quoi).
class Held:
	extends GameServer

	func _leave_refusal(_p: ServerPlayer) -> String:
		return "pas tout de suite"


func _test_home_twice() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only(WS.RULES_VOYAGE)
	server.set_physics_process(false)
	var log: Object = t._give_stub_game(server)
	var path := server.get_path()
	t.set_multiplayer(log, path)
	log.sender = 21
	var p := server.new_player(21, "", "Ana", {})
	server.players[21] = p
	t.check(p.last_move_ms == -1 and not server._moves_too_soon(p), "à l'entrée : H répond tout de suite")
	var arrivals := func() -> int: return t.RpcLog.of(log.take(), "receive_teleport").size()
	log.take()
	server.request_go_home()
	server.request_go_home()
	t.check(arrivals.call() == 1, "deux appuis : une arrivée")
	p.last_move_ms -= roundi(WS.MOVE_REST * 1000.0)
	server.request_go_home()
	t.check(arrivals.call() == 1, "une seconde plus tard : une autre")
	# Un évanouissement n'attend pas, et H se tait juste après lui aussi.
	server._faint(p)
	t.check(t.RpcLog.of(log.take(), "receive_fainted").size() == 1, "s'évanouir n'attend pas")
	server.request_go_home()
	t.check(arrivals.call() == 0, "H en ouvrant les yeux : rien")
	t.check(not p.to_dict().has("last_move_ms") and server.new_player(22, "", "Ana", {}).last_move_ms == -1, "rien ne s'en garde")
	server.players.clear()
	t.set_multiplayer(null, path)
	t._drop_stub_game(server)
	t._stop_server_only()
	t._cleanup_test_world()
	# Un départ refusé : dit en une phrase, et il reste où il est.
	var held := Held.new()
	log = t._give_stub_game(held)
	held.players[21] = p
	p.last_move_ms = -1
	var at := p.position
	t.check(held.handle_go_home(21) == "pas tout de suite" and t.RpcLog.of(log.take(), "receive_message") == [[21, "Pas tout de suite."]] and p.position == at and p.last_move_ms == -1, "refusé : il l'apprend et ne bouge pas")
	held.players.clear()
	t._drop_stub_game(held)
	held.free()


# --- Des maisons et leurs pierres --------------------------------------------------------

const STONE := Blocks.PASSAGE_STONE
## Où est la pierre d'une maison d'essai, vue du totem ; où l'on se tient d'ordinaire en y
## arrivant ; et une autre maison, à 316 blocs.
const BESIDE := Vector3i(2, 0, 0)
const AT_STONE := Vector3(3.5, 0.0, 0.5)
const FAR := Vector3i(100, 0, -300)


## Serveur seul et sa fausse partie. Les pierres de passage s'y posent par le monde, sauf
## quand c'est la pose que l'on essaie (_test_real_stone).
func _open(preset := WS.RULES_DEFAULT) -> Array:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only(preset)
	server.set_physics_process(false)
	return [server, t._give_stub_game(server)]


func _shut(server: GameServer) -> void:
	server.players.clear()
	t._drop_stub_game(server)
	t._stop_server_only()
	t._cleanup_test_world()


## `nick` dans la partie, arrivé, debout en `at`.
func _enter(server: GameServer, peer: int, nick: String, at := Vector3(SKY)) -> ServerPlayer:
	var p := server.new_player(peer, "", nick, {})
	server.players[peer] = p
	p.arrived = true
	p.position = at
	return p


## Une base de `p`, en plein ciel : un plancher de 11 sur 11, le totem au milieu.
func _house(server: GameServer, p: ServerPlayer, totem: Vector3i, name := "La cabane du haut") -> BaseManager.BaseData:
	for x in range(-5, 6):
		for z in range(-5, 6):
			server.world.apply_block_change(totem + Vector3i(x, -1, z), P)
	server.world.apply_block_change(totem, Blocks.TOTEM)
	var base := server.bases.create(p, totem)
	base.name = name
	return base


func _put_stone(server: GameServer, base: BaseManager.BaseData, at := BESIDE) -> Vector3i:
	server.world.apply_block_change(base.totem + at, STONE)
	return base.totem + at


## Quatre murs contre la case `cell`, hauts de quatre blocs, et leur bloc `id`.
func _wall_in(world: World, cell: Vector3i, id := P) -> void:
	for d in FLAT:
		for y in 4:
			world.apply_block_change(cell + d + UP * y, id)


# --- Ce qui est pur ----------------------------------------------------------------------

func _test_need() -> void:
	var r := {"key": "essai", "in": {Blocks.LOG: 2}, "out": P, "n": 2, "station": Recipes.STATION_BENCH, "needs": Recipes.NEED_MOTHER_LIT}
	var newer := r.merged({"needs": "waystone:plus_tard"}, true)
	var on := WorldRules.new()
	var off := WorldRules.new()
	off.session_overrides = {WS.RULE_WAYSTONES: false}
	var asleep := Waystones.new()
	asleep.mother = Waystones.Mother.new()
	var lit := Waystones.new()
	lit.mother = Waystones.Mother.new()
	lit.mother.lit = true # sans bloc : elle brûle quand même
	var nobody := Waystones.from_network(null)
	for c: Array in [["dort", r, on, asleep, Recipes.Need.WAITING], ["embrasée", r, on, lit, Recipes.Need.MET], ["règle coupée, sans pierres", r, off, null, Recipes.Need.MET],
			["règle coupée, avec des pierres", r, off, asleep, Recipes.Need.MET], ["état illisible, chez le serveur", r, on, null, Recipes.Need.ASLEEP],
			["état illisible, chez le joueur", r, on, nobody, Recipes.Need.ASLEEP], ["d'une version plus récente", newer, on, lit, Recipes.Need.UNKNOWN],
			["plus récente, règle coupée", newer, off, null, Recipes.Need.UNKNOWN], ["une recette sans attente", Recipes.find("planks"), on, null, Recipes.Need.MET]]:
		t.check(Recipes.need_of(c[1], c[2], c[3]) == c[4], "%s : %s" % [c[0], Recipes.Need.find_key(c[4])])
	t.check(Recipes.LIST.all(func(known: Dictionary) -> bool: return not known.has("needs") or Recipes.NEEDS.has(known["needs"])), "aucune recette du jeu n'attend ce qu'il ne connaît pas")
	var bag := Inventory.new()
	bag.add(Blocks.LOG, 5)
	var before: Variant = bag.to_save()
	for c: Array in [[Recipes.Need.WAITING, "une pierre de passage se fabrique une fois la Pierre-Mère embrasée"], [Recipes.Need.ASLEEP, "les pierres de chemin dorment pour cette partie"],
			[Recipes.Need.UNKNOWN, "cette recette vient d'une version plus récente du jeu"]]:
		t.check(Recipes.refusal(bag, r, 1, true, c[0]) == c[1] and Recipes.refusal(bag, r, 1, false, c[0]) == c[1], "« %s », avant même le poste" % c[1])
		t.check(not Recipes.apply(bag, r, 1, c[0]) and bag.to_save() == before, "et rien ne se fabrique")
	t.check(Recipes.refusal(bag, r, 1, false, Recipes.Need.MET) == Recipes.station_refusal(Recipes.STATION_BENCH) and Recipes.apply(bag, r, 1, Recipes.Need.MET) and bag.get_count(P) == 2, "embrasée : comme une autre")
	t.check(Recipes.NEEDS[Recipes.NEED_MOTHER_LIT]["short"] == "une fois la Pierre-Mère embrasée", "la mention du sac")
	# Ce qu'en lit le serveur, dans son monde.
	var server: GameServer = _open()[0]
	var state := server.waystone_keeper.state
	t.check(server.recipe_need(r) == Recipes.Need.WAITING, "dans un monde neuf, elle attend")
	state.mother.lit = true
	t.check(server.recipe_need(r) == Recipes.Need.MET, "le soir de l'embrasement, elle est là")
	server.waystone_keeper.state = null
	t.check(server.recipe_need(r) == Recipes.Need.ASLEEP, "pierres illisibles : on ne sait pas")
	server.save.rules.session_overrides[WS.RULE_WAYSTONES] = false
	t.check(server.recipe_need(r) == Recipes.Need.MET, "un monde sans pierres de chemin : rien à attendre")
	server.waystone_keeper.state = state
	_shut(server)


func _test_stone_of() -> void:
	var o := Vector3i(100, 70, 100)
	var half := WS.BASE_ZONE_HALF
	t.check(Passages.stone_of(o, []) == null and Passages.stone_of(o, [o + Vector3i(half + 1, 0, 0), o + Vector3i(0, 0, -half - 1)]) == null, "hors de la zone : elle n'en a pas")
	t.check(Passages.stone_of(o, [o + Vector3i(half, 40, -half)]) == o + Vector3i(half, 40, -half), "au coin de la zone, loin au-dessus : la sienne")
	var near := o + Vector3i(0, 3, 0)
	var other := o + Vector3i(4, 0, 0)
	for cells: Array in [[near, other], [other, near]]:
		t.check(Passages.stone_of(o, cells) == near, "deux pierres : la plus proche du totem, dessus compris")
	var twins := [o + Vector3i(0, 0, 3), o + Vector3i(-3, 0, 0), o + Vector3i(3, 0, 0), o + Vector3i(0, -3, 0)]
	for i in twins.size():
		t.check(Passages.stone_of(o, twins.slice(i) + twins.slice(0, i)) == o + Vector3i(-3, 0, 0), "à égalité : l'ordre des coordonnées, pas celui de la liste")
	# Ce qui change dans le monde.
	var cells: Array[Vector3i] = [near]
	t.check(Passages.follow(cells, other, STONE) and cells == [near, other], "posée")
	t.check(not Passages.follow(cells, other, STONE) and not Passages.follow(cells, o, P) and cells.size() == 2, "redite, ou un autre bloc : rien")
	t.check(Passages.follow(cells, near, Blocks.AIR) and cells == [other] and Passages.follow(cells, other, P) and cells.is_empty(), "prise, ou remplacée")


## Une base dans la forme commune, à soi si `owner` est "".
static func _base(id: int, name: String, totem: Vector3i, owner := "", member := true, seen := true) -> Dictionary:
	return {"id": id, "name": name, "owner_name": owner if owner != "" else "Tom", "totem": totem, "mine": owner == "", "member": member, "seen": seen}


func _test_places() -> void:
	var o := Vector3i(1000, 70, 1000)
	var bases: Array[Dictionary] = [
		_base(1, "Ici", o),
		_base(2, "Loin", o + Vector3i(400, 0, 0)),
		_base(3, "Près", o + Vector3i(0, 0, 200)),
		_base(4, "Chez Zoé", o + Vector3i(60, 0, 0), "Zoé"),
		_base(5, "Pas invité", o + Vector3i(-60, 0, 0), "Zoé", false),
		_base(6, "Sans pierre", o + Vector3i(0, 0, -50)),
		_base(7, "Jamais vue", o + Vector3i(-300, 0, 0), "Léa", true, false),
		_base(8, "Ni l'un ni l'autre", o + Vector3i(-120, 0, 0), "Léa", true, false),
	]
	var cells: Array[Vector3i] = []
	for i in [0, 1, 2, 3, 4, 6]:
		cells.append((bases[i]["totem"] as Vector3i) + BESIDE)
	var eye := Vector3(o) + Vector3(0.5, 1.6, 0.5)
	var places := Passages.from_here(Passages.base_places(bases, cells, 1), eye)
	t.check(places.map(func(e: Dictionary) -> String: return e["name"]) == ["Près", "Loin", "Chez Zoé", "Sans pierre", "Ni l'un ni l'autre", "Jamais vue"], "les siennes, celles des amis, puis les fermées ; de la plus proche à la plus lointaine (%s)" % [places.map(func(e: Dictionary) -> String: return e["name"])])
	t.check(places.map(func(e: Dictionary) -> int: return e["shut"]) == [Passages.Shut.NO, Passages.Shut.NO, Passages.Shut.NO, Passages.Shut.NO_STONE, Passages.Shut.NO_STONE, Passages.Shut.NEVER_SEEN], "chacune sa raison ; sans pierre, y aller ne suffirait pas")
	t.check(places[2] == {"kind": Passages.KIND_BASE, "id": 4, "key": "", "name": "Chez Zoé", "by": "Zoé", "at": o + Vector3i(62, 0, 0), "shut": Passages.Shut.NO} and places[0]["by"] == "" and places[3]["at"] == bases[5]["totem"], "un lieu dit tout ce qu'il faut ; sans pierre, son totem")
	var elsewhere := Passages.from_here(places, Vector3(o) + Vector3(390, 0, 0))
	t.check(elsewhere[0]["name"] == "Loin" and places[0]["name"] == "Près", "d'ailleurs, un autre ordre, et la première liste ne bouge pas")
	t.check(Passages.base_places(bases, cells, 4).any(func(e: Dictionary) -> bool: return e["id"] == 1), "de chez Zoé, son invité voit ses propres lieux")
	# Partir sans rien demander.
	var from := func(ids: Array) -> Array[Dictionary]: return Passages.base_places(bases.filter(func(e: Dictionary) -> bool: return ids.has(e["id"])), cells, 1)
	for c: Array in [[[], 0, false], [[2], 1, true], [[4], 1, true], [[2, 6], 1, true], [[2, 3], 2, false], [[2, 7], 1, false], [[6], 0, false], [[7], 0, false], [[2, 8], 1, true]]:
		var some: Array[Dictionary] = from.call(c[0])
		t.check(Passages.open_count(some) == c[1] and Passages.goes_at_once(some) == c[2], "bases %s : %d ouverte(s), on part %s" % [c[0], c[1], "tout de suite" if c[2] else "après avoir choisi, ou pas"])


func _test_way_text() -> void:
	var eye := Vector3(1000.5, 80.0, 1000.5)
	var at := func(x: int, z: int) -> String: return Passages.way_text(eye, Vector3i(1000 + x, 30, 1000 + z))
	for c: Array in [[0, -100, "au nord"], [100, -100, "au nord-est"], [100, 0, "à l'est"], [100, 100, "au sud-est"], [0, 100, "au sud"], [-100, 100, "au sud-ouest"], [-100, 0, "à l'ouest"], [-100, -100, "au nord-ouest"], [30, -100, "au nord"], [50, -100, "au nord-est"]]:
		t.check(at.call(c[0], c[1]).begins_with(c[2] + ", à "), "%s (%s)" % [at.call(c[0], c[1]), c.slice(0, 2)])
	t.check(at.call(226, -226) == "au nord-est, à 320 blocs" and at.call(0, 104) == "au sud, à 100 blocs", "à la dizaine : on lit d'un coup d'œil")
	t.check(at.call(0, 0) == "tout près" and at.call(19, 0) == "tout près" and at.call(20, 0) == "à l'est, à 20 blocs", "sous 20 blocs : tout près, si haut que ce soit")
	t.check(at.call(-1000, 0) == "à l'ouest, à 1\u00a0000 blocs" and at.call(998, 0) == "à l'est, à 1\u00a0000 blocs", "les milliers à part, comme dans le carnet")


# --- Poser et arriver --------------------------------------------------------------------

func _test_placement() -> void:
	var o := Vector3i.ZERO
	var free := func(_c: Vector3i) -> bool: return true
	var home := {"totem": Vector3i(4, 0, 0)}
	var ask := func(base: Dictionary, stones: Array, cells: Dictionary, is_free := free) -> String: return Passages.placement_refusal(o, base, stones, _blocks(cells), is_free)
	t.check(ask.call(home, [], {}) == "" and ask.call(home, [Vector3i(40, 0, 0)], {}) == "", "dans une base sans pierre")
	t.check(ask.call({}, [], {}) == Passages.NO_BASE, "hors de toute base")
	t.check(ask.call(home, [Vector3i(4, 9, 16)], {}) == Passages.ALREADY_ONE, "une par base")
	var walls := {}
	for d in FLAT:
		for y in 4:
			walls[d + UP * y] = P
	t.check(ask.call(home, [], walls) == Passages.NO_ROOM, "emmurée : pas sur la pierre")
	t.check(ask.call(home, [], walls.merged({Vector3i.RIGHT: Blocks.AIR, Vector3i.RIGHT + UP: Blocks.AIR}, true)) == "", "une porte suffit")
	# Pendue au-dessus d'une case : on ne tiendrait pas dessous, la tête dedans.
	var hung := walls.duplicate()
	for d in FLAT:
		hung[d + Vector3i.DOWN] = P
	hung[Vector3i.DOWN] = Blocks.AIR
	t.check(ask.call(home, [], hung) == Passages.NO_ROOM, "la place sous elle n'en est pas une")
	var beyond := func(c: Vector3i) -> bool: return c.x > 0
	t.check(ask.call(home, [], {}, beyond) == "" and ask.call({"totem": Vector3i(-16, 0, 0)}, [], {}, beyond) == Passages.NO_ROOM, "au bord de la zone, une place au-delà ne compte pas")
	t.check(ask.call(home, [], {}, func(_c: Vector3i) -> bool: return false) == Passages.NO_ROOM, "un radeau échoué tout autour")
	# Le serveur le dit en une phrase.
	var opened := _open()
	var server: GameServer = opened[0]
	var tom := _enter(server, 5, "Tom")
	var base := _house(server, tom, SKY)
	var cell := SKY + BESIDE
	var said := {"": "", Passages.NO_BASE: "Une pierre de passage se pose dans une base, autour d'un totem.", Passages.ALREADY_ONE: "Une pierre de passage est déjà là : une par base suffit.",
		Passages.NO_ROOM: "Une pierre de passage demande une place libre à côté d'elle, pour y arriver.", Passages.ASLEEP: "Les pierres de passage dorment pour cette partie."}
	for refusal: String in said:
		if refusal != "":
			t.check(GameServer._is_explained(refusal) and GameServer.refusal_text(refusal) == said[refusal] and GameServer.is_refusal_text(said[refusal]), "« %s »" % said[refusal])
	t.check(server.travel_keeper.placement_refusal(tom, cell) == "" and server.travel_keeper.placement_refusal(tom, SKY + Vector3i(17, 0, 0)) == Passages.NO_BASE, "chez lui, et un pas trop loin")
	_wall_in(server.world, cell)
	t.check(server.travel_keeper.placement_refusal(tom, cell) == Passages.NO_ROOM, "emmurée")
	_wall_in(server.world, cell, Blocks.AIR)
	_put_stone(server, base)
	t.check(server.travel_keeper.cells() == [cell] and server.travel_keeper.placement_refusal(tom, SKY + Vector3i(-2, 0, 0)) == Passages.ALREADY_ONE, "la première est posée : pas une autre")
	server.world.apply_block_change(cell, Blocks.AIR)
	t.check(server.travel_keeper.placement_refusal(tom, SKY + Vector3i(-2, 0, 0)) == "", "reprise : ailleurs, si l'on veut")
	_shut(server)


func _test_arrival() -> void:
	var o := Vector3i.ZERO
	var home := Vector3i(4, 0, 0)
	var free := func(_c: Vector3i) -> bool: return true
	var flat := func(_c: Vector3i) -> float: return 0.0
	var ask := func(cells: Dictionary, totem := home, is_free := free, gap := flat) -> Variant:
		return Passages.arrival(o, totem, _blocks(cells.merged({o: STONE})), is_free, gap)
	t.check(ask.call({}) == Vector3i.RIGHT, "à côté d'elle")
	t.check(ask.call({}, home, free, func(c: Vector3i) -> float: return 0.7 if c == Vector3i.RIGHT else 0.5) == Vector3i.LEFT, "de préférence là où le sol montré suit la grille")
	t.check(ask.call({}, home, free, func(_c: Vector3i) -> float: return 3.0) == Vector3i.RIGHT, "nulle part : la première quand même")
	t.check(ask.call({}, home, func(c: Vector3i) -> bool: return c != Vector3i.RIGHT) == Vector3i.LEFT, "pas dans un radeau")
	t.check(ask.call({}, Vector3i(-16, 0, 0)) == Vector3i.LEFT, "pas hors de la zone")
	var walls := {}
	for d in FLAT:
		for y in 4:
			walls[d + UP * y] = P
	t.check(ask.call(walls) == null, "emmurée : ni dessus, ni à travers")
	var hole := {}
	for d in FLAT:
		hole[d] = P
	t.check(ask.call(hole) == Vector3i.RIGHT + UP, "dans un trou : au bord")
	# Une niche de deux cases, la pierre et le totem : il ne reste que sa tête.
	var niche := {Vector3i.RIGHT: Blocks.TOTEM}
	for c: Vector3i in [Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD, Vector3i(2, 0, 0), Vector3i(1, 0, 1), Vector3i(1, 0, -1)]:
		for y in 4:
			niche[c + UP * y] = P
	t.check(ask.call(niche, Vector3i.RIGHT) == null and Passages.placement_refusal(o, {"totem": Vector3i.RIGHT}, [], _blocks(niche), free) == Passages.NO_ROOM, "la tête du totem n'est pas une place, ni pour arriver, ni pour poser")

	# Dans le monde : le sol montré, sans regarder si quelqu'un l'affiche.
	var server: GameServer = _open()[0]
	var world := server.world
	var keeper := server.travel_keeper
	var tom := _enter(server, 5, "Tom")
	_house(server, tom, SKY)
	t.check(world.relief == null and keeper._floor_gap(SKY + BESIDE) == 0.0, "sur un plancher : aucun écart")
	# Une pente où la première place est trop loin du sol montré, et pas une autre.
	var found := false
	var spawn := Vector3i(server.spawn_point.floor())
	for i in 4000:
		var x := spawn.x + 40 + 7 * (i % 80)
		var z := spawn.z + 40 + 7 * (i / 80)
		var cell := Vector3i(x, world.standing_y(x, z), z)
		if world.get_block(cell) != Blocks.AIR or not ShownGround.is_relief(world.get_block(cell + Vector3i.DOWN)):
			continue
		var plain: Variant = Standing.nearest(cell, world.get_block)
		if plain == null or keeper._floor_gap(plain) <= WS.PASSAGE_FLOOR_GAP:
			continue
		var gap := keeper._floor_gap(plain)
		t.check(is_equal_approx(gap, absf(world.shown_floor(plain.x + 0.5, plain.z + 0.5, plain.y + WS.SHOWN_GAP) - plain.y)), "l'écart se lit au sol montré (%.2f)" % gap)
		var place: Variant = Standing.nearest(cell, world.get_block, func(c: Vector3i) -> bool: return keeper._floor_gap(c) <= WS.PASSAGE_FLOOR_GAP)
		if place == null or place == cell + UP:
			continue
		found = true
		world.apply_block_change(cell, STONE)
		var totem := cell + Vector3i(6, 0, 6)
		world.apply_block_change(totem, Blocks.TOTEM)
		var there := server.bases.create(tom, totem)
		var from := _put_stone(server, server.bases.base_at(SKY.x, SKY.z))
		tom.position = Vector3(SKY)
		t.check(server.handle_passage(5, from, there.id) == "" and keeper._floor_gap(Vector3i(tom.position.floor())) <= WS.PASSAGE_FLOOR_GAP and tom.position != Vector3(plain) + Vector3(0.5, 0, 0.5), "dans une pente : posé où le sol montré suit la grille (%s)" % (tom.position - Vector3(cell)))
		break
	t.check(found, "une telle pente existe")
	_shut(server)


# --- Déjà venu ---------------------------------------------------------------------------

func _test_visits() -> void:
	var opened := _open()
	var server: GameServer = opened[0]
	var log: Object = opened[1]
	var keeper := server.travel_keeper
	var tom := _enter(server, 5, "Tom", Vector3(SKY) + Vector3(500, 0, 0))
	var lea := _enter(server, 6, "Léa", Vector3(SKY) + Vector3(500, 0, 0))
	var base := _house(server, tom, SKY)
	t.check(keeper.has_seen(tom, base) and not keeper.has_seen(lea, base), "dans la sienne, toujours ; Léa, pas encore")
	var visits := func() -> Array: return t.RpcLog.of(log.take(), "receive_base_visited")
	var tick := func() -> void: server.journal_keeper.tick(WS.JOURNAL_SAMPLE_INTERVAL)
	tick.call()
	t.check(visits.call().is_empty() and lea.visited.to_save() == {}, "loin de tout : rien")
	# Pas invitée, et de passage au-dessus : elle y est venue, elle seule l'apprend, une fois.
	lea.position = Vector3(SKY) + Vector3(16.5, 40, -15.5)
	tick.call()
	tick.call()
	t.check(visits.call() == [[6, base.id]] and keeper.has_seen(lea, base) and lea.visited.to_save() == {str(base.id): [SKY.x, SKY.y, SKY.z]}, "vue dans la zone, sans y être invitée ; dit une fois, à elle seule")
	# Rien tant qu'il n'est pas arrivé, ni pendant l'attente d'un déplacement.
	var mill := _house(server, lea, SKY + FAR, "Le moulin")
	for c: Array in [["arrived", false], ["waits_ashore", true], ["waits_aboard", true]]:
		tom.position = Vector3(SKY + FAR)
		tom.set(c[0], c[1])
		tick.call()
		t.check(visits.call().is_empty() and not keeper.has_seen(tom, mill), "%s = %s : pas encore là" % c)
		tom.set(c[0], not c[1])
	tick.call()
	t.check(visits.call() == [[5, mill.id]] and keeper.has_seen(tom, mill), "puis il y est")
	# Le même numéro, un autre totem : une autre base.
	mill.totem += Vector3i(1, 0, 0)
	t.check(not keeper.has_seen(tom, mill), "autre totem : jamais venu")
	tick.call()
	t.check(visits.call() == [[5, mill.id]] and keeper.has_seen(tom, mill), "et il y est déjà, à l'instant")
	# Une base retirée s'oublie, chez tous.
	lea.position = tom.position
	tick.call()
	server._remove_base(mill)
	t.check(not tom.visited.to_save().has(str(mill.id)) and lea.visited.to_save().keys() == [str(base.id)], "retirée : oubliée")
	_shut(server)


func _test_visits_saved() -> void:
	var v := VisitedBases.new()
	t.check(v.to_save() == {} and v.note(12, SKY) and not v.note(12, SKY) and v.has(12, SKY) and not v.has(12, SKY + UP) and not v.has(3, SKY), "noter une fois, savoir")
	t.check(v.to_save() == {"12": [SKY.x, SKY.y, SKY.z]} and v.note(12, SKY + UP) and not v.has(12, SKY), "un autre totem prend la place")
	v.note(3, SKY)
	v.keep_only([3, 99])
	t.check(v.has(3, SKY) and not v.has(12, SKY + UP) and v.to_save().size() == 1, "les bases qui ne sont plus s'oublient")
	v.forget(3)
	t.check(v.to_save() == {}, "une seule aussi")
	# Ce qu'une autre version y a mis reste, au caractère près.
	var strange := {"12": [1, 2, 3], "7": [1, 2], "-4": [1, 2, 3], "pack:tour": {"at": [1.5, 2]}, "9": null}
	v.load_save(JSON.parse_string(JSON.stringify(strange)))
	v.keep_only([12])
	t.check(v.has(12, Vector3i(1, 2, 3)) and JSON.stringify(v.to_save(), "", true) == JSON.stringify(strange, "", true), "les entrées d'une autre version restent telles quelles")
	for whole: Variant in ["tout", [12, 13], 4]:
		v.load_save(JSON.parse_string(JSON.stringify(whole)))
		t.check(not v.has(12, Vector3i(1, 2, 3)) and JSON.stringify(v.to_save()) == JSON.stringify(whole), "une forme inconnue (%s) : jamais venu, et gardée" % [whole])
	t.check(v.note(5, SKY) and v.has(5, SKY) and JSON.stringify(v.to_save()) == "4", "ce qu'on note alors vaut pour la partie, sans rien écraser")

	# Dans un monde : trois bases, Tom est membre de deux.
	var server: GameServer = _open()[0]
	var tom := _enter(server, 5, "Tom")
	var max_ := _enter(server, 7, "Max")
	var own := _house(server, tom, SKY)
	var friend := _house(server, max_, SKY + FAR, "Le moulin")
	var foreign := _house(server, max_, SKY + FAR * 2, "Fermé")
	friend.guests = {tom.key: "Tom", "j_zoé": "Zoé"}
	var seen := func(p: ServerPlayer) -> Array: return [own, friend, foreign].filter(func(base: BaseManager.BaseData) -> bool: return p.visited.has(base.id, base.totem))
	var saved := func(fields: Variant) -> ServerPlayer:
		var d := tom.to_dict()
		d.erase("visited_bases")
		if fields != null:
			d["visited_bases"] = fields
		server.players.erase(5) # sinon il est rangé en entrant, par-dessus ce fichier
		server.save.store_player(tom.key, d)
		return server.new_player(5, "", "Tom", {})
	var before: ServerPlayer = saved.call(null)
	t.check(seen.call(before) == [own, friend] and before.to_dict()["visited_bases"].size() == 2, "un monde d'avant : toutes celles où il est membre")
	t.check(Array(server.travel_keeper.info_for(before)["visited"]) == [own.id, friend.id], "et son jeu l'apprend en entrant")
	t.check(seen.call(saved.call({})).is_empty() and server.new_player(5, "", "Tom", {}).to_dict().get("visited_bases") == {}, "le champ vide : il n'est venu nulle part, et le reste se rappelle")
	var zoe := server.new_player(8, "", "Zoé", {})
	t.check(seen.call(zoe).is_empty() and zoe.to_dict().get("visited_bases") == {}, "invitée d'avance, jamais entrée : elle fera la route")
	var at := func(c: Vector3i) -> Array: return [c.x, c.y, c.z]
	var moved: ServerPlayer = saved.call({str(friend.id): at.call(friend.totem + UP), str(foreign.id): at.call(foreign.totem), "999": at.call(SKY)})
	t.check(seen.call(moved) == [foreign] and Array(server.travel_keeper.info_for(moved)["visited"]) == [foreign.id], "même numéro, autre totem : jamais venu ; pas invité : venu quand même")
	t.check(not moved.to_dict()["visited_bases"].has("999"), "retirée pendant son absence : oubliée")
	var odd: ServerPlayer = saved.call("tout")
	t.check(seen.call(odd).is_empty() and odd.to_dict()["visited_bases"] == "tout", "illisible : jamais venu, gardé tel quel")
	# Une base que cette version ne sait pas lire existe toujours.
	server.bases._unread = [{"id": 999, "pack": 1}, "?"]
	t.check(saved.call({"999": at.call(SKY)}).to_dict()["visited_bases"].has("999"), "une base gardée sans être lue ne s'oublie pas")
	server.bases._unread = []
	_shut(server)


func _test_home_unseen() -> void:
	var opened := _open()
	var server: GameServer = opened[0]
	var log: Object = opened[1]
	var tom := _enter(server, 5, "Tom")
	var lea := _enter(server, 6, "Léa", Vector3(SKY) + Vector3(500, 0, 0))
	var base := _house(server, tom, SKY)
	base.guests = {lea.key: "Léa"}
	log.take()
	var refusal := "Va d'abord à « La cabane du haut » : ensuite, elle pourra être ton chez-toi."
	t.check(server.handle_set_home(6, base.id) == refusal and lea.home_base == 0 and t.RpcLog.of(log.take(), "receive_message") == [[6, refusal]], "invitée, jamais venue : H n'y mènera pas avant elle")
	lea.position = Vector3(SKY) + Vector3(3, 0, 3)
	server.travel_keeper.player_sampled(lea)
	t.check(server.handle_set_home(6, base.id) == "" and lea.home_base == base.id, "elle y est venue : son chez-elle")
	t.check(server.handle_set_home(5, base.id) == "" and tom.home_base == base.id, "chez soi, toujours")
	_shut(server)


# --- Passer ------------------------------------------------------------------------------

func _test_pass() -> void:
	var all: Array = b._sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var tom := _enter(server, 5, "Tom")
	var lea := _enter(server, 6, "Léa")
	var cabin := _house(server, tom, SKY)
	var mill := _house(server, lea, SKY + FAR, "Le moulin")
	mill.guests = {tom.key: "Tom"}
	var here := _put_stone(server, cabin)
	var there := _put_stone(server, mill)
	tom.position = Vector3(SKY) + Vector3(1.5, 0, 1.5)
	tom.visited.note(mill.id, mill.totem)
	tom.emote = WS.EMOTES.keys()[0]
	log.take()
	t.check(server.handle_passage(5, here, mill.id) == "" and tom.position == Vector3(SKY + FAR) + AT_STONE, "Tom passe chez Léa, à côté de sa pierre (%s)" % (tom.position - Vector3(SKY + FAR)))
	var said: Array[Dictionary] = log.take()
	t.check(t.RpcLog.of(said, "receive_teleport") == [[5, tom.position, 0, Vector3.ZERO]] and t.RpcLog.of(said, "receive_message").is_empty(), "il l'apprend, et rien d'autre")
	t.check(tom.waits_ashore and tom.last_move_ms >= 0 and tom.emote == "" and server.players.size() == 2, "par la seule porte")
	# L'invité revient par la pierre de son amie, sans y être chez lui.
	t.check(server.handle_passage(5, there, cabin.id) == "" and tom.position == Vector3(SKY) + AT_STONE, "et il rentre chez lui par la même")
	# Léa n'est pas invitée chez Tom : la pierre de sa propre maison ne l'y mène pas.
	lea.position = Vector3(mill.totem)
	lea.visited.note(cabin.id, cabin.totem)
	t.check(server.handle_passage(6, there, cabin.id) == TravelKeeper.NO_LONGER_INVITED and lea.position == Vector3(mill.totem), "l'invitation ne va que dans un sens")
	# Passager d'un radeau amarré à portée : il passe, le radeau reste.
	var berth := r.position
	tom.position = Vector3(SKY) + Vector3(1.5, 0, 1.5)
	tom.set_raft_position(1, Vector3(0, 1, 0), r.owner_key)
	log.take()
	t.check(server.handle_passage(5, here, mill.id) == "" and tom.raft_id == 0 and r.position == berth and t.RpcLog.of(log.take(), "receive_teleport")[0].slice(2) == [0, Vector3.ZERO], "passager : à terre, sans son radeau")
	b._close(server)


func _test_refusals() -> void:
	# 1 : ce qui retient le joueur passe avant tout le reste.
	var held := Held.new()
	held.travel_keeper = TravelKeeper.new()
	held.travel_keeper.server = held
	t.check(held.travel_keeper.passage_refusal(ServerPlayer.new(5, "Tom", ""), SKY, 1) == "Pas tout de suite.", "1 : retenu, comme pour H, en une phrase")
	held.travel_keeper.free()
	held.free()

	var all: Array = b._sea()
	var server: GameServer = all[0]
	var r: VehicleManager.RaftData = all[1]
	var log: Object = all[2]
	var world := server.world
	var tom := _enter(server, 5, "Tom", Vector3(SKY) + Vector3(-60, 0, 0))
	var lea := ServerPlayer.new(6, "Léa", "")
	var from := SKY + BESIDE
	var goal := [99]
	var mill: Array[BaseManager.BaseData] = []
	# Tout manque ; chaque ligne dit ce qu'on entend, puis répare ce qu'elle dit.
	r.driver_peer = 5
	server._bases_unreadable = true
	for line: Array in [
		["2", "", func() -> void: r.driver_peer = 0],
		["3", "Les pierres de passage dorment pour cette partie.", func() -> void: server._bases_unreadable = false],
		["4", "Approche-toi de la pierre de passage.", func() -> void: tom.position = Vector3(SKY)],
		["5", "Cette pierre n'est plus là.", func() -> void: world.apply_block_change(from, STONE)],
		["6", "Cette pierre n'est dans aucune base : reprends-la, et pose-la près d'un totem.", func() -> void: _house(server, lea, SKY)],
		["7", "Cette pierre est celle de Léa : il faut y être invité.", func() -> void: server.bases.base_at(SKY.x, SKY.z).guests = {tom.key: "Tom"}],
		["8", "Cette base n'est plus là.", func() -> void:
			mill.append(_house(server, lea, SKY + FAR, "Le moulin"))
			goal[0] = mill[0].id],
		["9", "Tu n'es plus invité dans cette base.", func() -> void: mill[0].guests = {tom.key: "Tom"}],
		["11", "« Le moulin » n'a pas encore de pierre de passage.", func() -> void: _wall_in(world, _put_stone(server, mill[0]))],
		["12", "Va une première fois à « Le moulin » : ensuite, la pierre t'y mènera.", func() -> void: tom.visited.note(mill[0].id, mill[0].totem)],
		["13", "Il n'y a plus de place à côté de la pierre de « Le moulin ».", func() -> void: _wall_in(world, mill[0].totem + BESIDE, Blocks.AIR)],
	]:
		var at := tom.position
		log.take()
		var refusal := server.handle_passage(5, from, goal[0])
		var said: Array[Dictionary] = log.take()
		t.check(refusal != "" and t.RpcLog.of(said, "receive_message") == ([[5, line[1]]] if line[1] != "" else []) and t.RpcLog.of(said, "receive_teleport").is_empty(), "%s : « %s » (%s)" % [line[0], line[1], refusal])
		t.check(tom.position == at and tom.last_move_ms == -1 and not tom.waits_ashore, "%s : il ne bouge pas, et rien n'est à attendre" % line[0])
		(line[2] as Callable).call()
	var here := server.bases.base_at(SKY.x, SKY.z).id
	log.take()
	t.check(server.handle_passage(5, from, here) == TravelKeeper.SAME_BASE and log.take().is_empty(), "10 : il y est déjà, muet")
	t.check(server.handle_passage(5, from, goal[0]) == "" and tom.position == Vector3(SKY + FAR) + AT_STONE, "plus rien ne manque : il passe")
	t.check(server.handle_passage(404, from, goal[0]) == "joueur inconnu", "un inconnu")
	b._close(server)


func _test_pass_twice() -> void:
	var opened := _open()
	var server: GameServer = opened[0]
	var log: Object = opened[1]
	var path := server.get_path()
	t.set_multiplayer(log, path)
	log.sender = 5
	var tom := _enter(server, 5, "Tom")
	var cabin := _house(server, tom, SKY)
	var mill := _house(server, tom, SKY + FAR, "Le moulin")
	var here := _put_stone(server, cabin)
	var there := _put_stone(server, mill)
	var start := Vector3(SKY) + Vector3(1.5, 0, 1.5)
	var landed := Vector3(SKY + FAR) + AT_STONE
	tom.position = start
	tom.start_tracking(Time.get_ticks_msec())
	log.take()
	server.request_passage(here, mill.id, start)
	t.check(tom.position == landed and t.RpcLog.of(log.take(), "receive_teleport").size() == 1, "le premier appui passe")
	var later := func(ms: int) -> void: server.travel_keeper.clock = func() -> int: return Time.get_ticks_msec() + ms
	# Rien n'a encore bougé chez lui : il rappuie, de son ancienne place.
	server.request_passage(here, mill.id, start)
	later.call(1000)
	tom._last_report_ms -= 1000
	server.request_passage(here, mill.id, start)
	t.check(log.take().is_empty() and tom.position == landed, "le second se tait, même en retard, et sa position ne le tire pas en arrière")
	# Arrivé, dans la seconde : encore un second appui.
	later.call(0)
	server.handle_report_position(5, landed, 0.0, 0.0, 0, Vector3.ZERO)
	t.check(not tom.waits_ashore, "il ouvre les yeux")
	server.request_passage(there, cabin.id, landed)
	t.check(log.take().is_empty() and tom.position == landed, "dans la seconde : rien")
	later.call(1000)
	tom.waits_aboard = true
	server.request_passage(there, cabin.id, landed)
	t.check(log.take().is_empty() and tom.position == landed, "posé à bord, pas encore arrivé : rien")
	tom.waits_aboard = false
	# Un refus ne fait pas attendre.
	var moved := tom.last_move_ms
	server.request_passage(there, 99, landed)
	t.check(t.RpcLog.of(log.take(), "receive_message") == [[5, TravelKeeper.BASE_GONE]] and tom.last_move_ms == moved, "un refus se dit, et ne relance pas l'attente")
	server.request_passage(there, cabin.id, landed)
	t.check(tom.position == Vector3(SKY) + AT_STONE and t.RpcLog.of(log.take(), "receive_teleport").size() == 1, "puis on revient aussitôt")
	t.set_multiplayer(null, path)
	_shut(server)


func _test_refounded() -> void:
	var server: GameServer = _open()[0]
	var tom := _enter(server, 5, "Tom")
	var world := server.world
	var cabin := _house(server, tom, SKY)
	var mill := _house(server, tom, SKY + FAR, "Le moulin")
	var here := _put_stone(server, cabin)
	var first := _put_stone(server, mill)
	# Le totem retiré : la pierre reste, sans base ; on ne part ni n'arrive.
	world.apply_block_change(mill.totem, Blocks.AIR)
	server._remove_base(mill)
	t.check(server.travel_keeper.cells().has(first) and server.handle_passage(5, here, mill.id) == TravelKeeper.BASE_GONE, "le totem retiré : plus de base où aller")
	tom.position = Vector3(first) + Vector3(-1, 0, 0)
	t.check(server.handle_passage(5, first, cabin.id) == TravelKeeper.IN_NO_BASE, "et sa pierre ne mène plus nulle part")
	# Refondé un peu plus loin : elle revit. Une seconde pierre était déjà là.
	var second := first + Vector3i(8, 0, 0)
	for x in range(-2, 3):
		for z in range(-2, 3):
			world.apply_block_change(second + Vector3i(x, -1, z), P)
	world.apply_block_change(second, STONE)
	var again := _house(server, tom, first + Vector3i(3, 0, 0), "Refondé")
	t.check(again.id != mill.id and Passages.stone_of(again.totem, server.travel_keeper.cells()) == first, "deux pierres : celle du totem le plus proche")
	for from: Vector3i in [first, second]:
		tom.position = Vector3(from) + Vector3(0.5, 0, 1.5)
		t.check(server.handle_passage(5, from, cabin.id) == "" and tom.position == Vector3(SKY) + AT_STONE, "on part des deux")
	t.check(server.handle_passage(5, here, again.id) == "" and (tom.position - Vector3(first)).length() < 2.0, "on arrive à la plus proche")
	world.apply_block_change(first, Blocks.AIR)
	tom.position = Vector3(SKY)
	t.check(server.handle_passage(5, here, again.id) == "" and (tom.position - Vector3(second)).length() < 2.0, "la première reprise : à l'autre")
	# Rouvert, le monde retrouve ses pierres dans ses blocs.
	server.players.clear()
	t._drop_stub_game(server)
	t._stop_server_only()
	server = t._start_server_only()
	t.check(server.travel_keeper.cells() == ([here, second] if here < second else [second, here]), "à la réouverture, les pierres sont là")
	t._stop_server_only()
	t._cleanup_test_world()


func _test_unreadable() -> void:
	# Un monde d'avant les passages : Tom et sa base, dans un bases.json qu'on abîme ensuite.
	var server: GameServer = _open()[0]
	var tom := _enter(server, 5, "Tom")
	var base := _house(server, tom, SKY)
	var here := _put_stone(server, base)
	server._store_bases_now()
	var known := {str(base.id): [SKY.x, SKY.y, SKY.z], "77": [1, 2, 3]}
	server.save.store_player("j_zoé", server.new_player(8, "", "Zoé", {}).to_dict().merged({"visited_bases": known}, true))
	var old := tom.to_dict()
	old.erase("visited_bases")
	server.save.store_player(tom.key, old)
	server.players.clear()
	t._drop_stub_game(server)
	t._stop_server_only()
	var good := FileAccess.get_file_as_string(WorldSave.world_dir(t.TEST_WORLD).path_join("bases.json"))
	t._ws_store_file("{ pas du json", "bases.json")

	server = t._start_server_only()
	server.set_physics_process(false)
	var log: Object = t._give_stub_game(server)
	tom = _enter(server, 5, "Tom", Vector3(SKY) + Vector3(1, 0, 1))
	var zoe := _enter(server, 8, "Zoé", Vector3(SKY) + Vector3(1, 0, 1))
	log.take()
	t.check(server._bases_unreadable and server.travel_keeper.info_for(tom) == null and server.world_info_for(tom, [])["passages"] == null, "le joueur sait qu'elles dorment")
	for p: ServerPlayer in [tom, zoe]:
		server.travel_keeper.player_sampled(p)
	t.check(log.take().is_empty() and not tom.to_dict().has("visited_bases") and zoe.to_dict()["visited_bases"] == known, "rien de noté, d'oublié, ni d'écrit pour qui vient d'un monde d'avant")
	t.check(server.travel_keeper.placement_refusal(tom, here + UP) == Passages.ASLEEP, "poser : elles dorment")
	t.check(server.handle_passage(5, here, base.id) == "Les pierres de passage dorment pour cette partie." and t.RpcLog.of(log.take(), "receive_message").size() == 1, "passer : pareil, et c'est dit")
	server.save.store_player(tom.key, tom.to_dict())
	server.players.clear()
	t._drop_stub_game(server)
	t._stop_server_only()

	# Réparé : la reprise se fait enfin.
	t._ws_store_file(good, "bases.json")
	server = t._start_server_only()
	tom = server.new_player(5, "", "Tom", {})
	zoe = server.new_player(8, "", "Zoé", {})
	t.check(tom.to_dict().get("visited_bases") == {str(base.id): [SKY.x, SKY.y, SKY.z]}, "réparé : ses bases sont connues")
	t.check(zoe.to_dict()["visited_bases"] == {str(base.id): [SKY.x, SKY.y, SKY.z]}, "et ce qui n'est plus s'oublie")
	t._stop_server_only()
	t._cleanup_test_world()


# --- Ce que le jeu en dit ----------------------------------------------------------------

func _test_told() -> void:
	t.check(range(4).map(func(n: int) -> int: return Passages.worth_telling(true, n)) == [0, 1, 2, 2] and range(4).map(func(n: int) -> int: return Passages.worth_telling(false, n)) == [0, 0, 0, 0], "la Mère embrasée, et une base, ou deux")
	var server: GameServer = _open()[0]
	var tom := _enter(server, 5, "Tom", Vector3(SKY) + Vector3(500, 0, 0))
	var lea := ServerPlayer.new(6, "Léa", "")
	var mother := server.waystone_keeper.state.mother
	var told := func() -> int:
		server.travel_keeper.player_sampled(tom)
		return tom.passages_told
	mother.lit = true
	t.check(told.call() == 0, "sans base : on ne le dérange pas")
	_house(server, tom, SKY)
	mother.lit = false
	t.check(told.call() == 0, "la Mère dort : rien")
	mother.lit = true
	server.save.rules.session_overrides[WS.RULE_WAYSTONES] = false
	t.check(told.call() == 0, "règle des pierres coupée : rien, même si elle brûle")
	server.save.rules.session_overrides.erase(WS.RULE_WAYSTONES)
	var state := server.waystone_keeper.state
	server.waystone_keeper.state = null
	t.check(told.call() == 0 and not Passages.mother_burns(server.rules(), Waystones.from_network(null)), "pierres illisibles, vues du serveur ou du joueur : rien")
	server.waystone_keeper.state = state
	# Ce que son jeu reçoit date d'avant cette partie : c'est à lui de dire le reste.
	var entry := server.world_info_for(tom, [])
	t.check(told.call() == 1 and entry["passages"]["told"] == 0 and server.travel_keeper.info_for(tom)["told"] == 1, "elle brûle, une base : l'annonce ; en entrant, il avait la valeur d'avant")
	# Invité dans une seconde, où il n'est pas venu ; puis il y vient.
	var mill := _house(server, lea, SKY + FAR, "Le moulin")
	mill.guests = {tom.key: "Tom"}
	t.check(told.call() == 1, "invité, jamais venu : elle ne compte pas")
	tom.position = Vector3(mill.totem)
	t.check(told.call() == 1, "deux bases ouvertes, mais des conseils du début l'occupent encore : la piste ne s'est pas montrée")
	server.handle_pistes_done(5)
	t.check(told.call() == 2, "ils sont finis : la piste")
	server._remove_base(mill)
	t.check(told.call() == 2, "ce qui est dit est dit")
	server.save.store_player(tom.key, tom.to_dict())
	var back := server.new_player(5, "", "Tom", {})
	t.check(back.passages_told == 2 and server.travel_keeper.info_for(back)["told"] == 2, "et la partie suivante le sait")
	t.check(server.new_player(9, "", "Ana", {}).passages_told == 0, "pas pour une autre")
	# Une forme d'une autre version : comptée pour rien, et gardée quoi qu'on dise ensuite.
	for strange: Variant in [{"v": 1, "said": [1, 2]}, "deux", [2], null, 7, 2]:
		var d: Dictionary = JSON.parse_string(JSON.stringify(tom.to_dict().merged({"passages_told": strange}, true)))
		var other := ServerPlayer.new(5, "Tom", "")
		other.load_dict(d)
		var known: bool = strange is int or strange == null
		t.check(other.passages_told == (int(strange) if strange is int else 0), "« %s » : compté %d" % [strange, other.passages_told])
		other.passages_told = maxi(other.passages_told, 1)
		t.check(JSON.stringify(other.to_dict()["passages_told"]) == JSON.stringify(strange if not known or strange is int else 1), "« %s » : réécrit %s" % [strange, other.to_dict()["passages_told"]])
	_shut(server)


# --- Le vrai bloc ------------------------------------------------------------------------

## Fabriquer, poser, passer et reprendre, par les demandes d'un joueur : le bloc est ouvert.
func _test_real_stone() -> void:
	var opened := _open()
	var server: GameServer = opened[0]
	var log: Object = opened[1]
	var tom := _enter(server, 5, "Tom", Vector3(SKY) + Vector3(1.5, 0.0, 1.5))
	var cabin := _house(server, tom, SKY)
	var tower := _house(server, tom, SKY + FAR, "La tour")
	var now := [0]
	server.travel_keeper.clock = func() -> int: return now[0]
	# À l'établi, une fois la Mère embrasée ; avant, rien ne se perd.
	var r := Recipes.find("passage_stone")
	server.world.apply_block_change(SKY + Vector3i(-2, 0, 0), Blocks.WORKBENCH)
	for e: Variant in r["in"]:
		tom.inventory.add_entry(e, r["in"][e])
	var bag := tom.inventory.to_save()
	t.check(server.handle_craft(5, "passage_stone", 1) == "une pierre de passage se fabrique une fois la Pierre-Mère embrasée" and tom.inventory.to_save() == bag, "la Mère dort : refusée, le sac intact")
	server.waystone_keeper.state.mother.lit = true
	t.check(server.handle_craft(5, "passage_stone", 1) == "" and tom.inventory.to_save() == {"waystone:passage_stone": 2}, "elle brûle : deux d'un coup (%s)" % tom.inventory.to_save())
	# Poser : chacun des refus, dit au joueur, et la pierre reste dans son sac.
	var refused := func(cell: Vector3i, why: String) -> void:
		var had := tom.inventory.get_count(STONE)
		log.take()
		var refusal := server.handle_place(5, cell, STONE)
		t.check(refusal == why and t.RpcLog.of(log.take(), "receive_message") == [[5, GameServer.refusal_text(why)]] and tom.inventory.get_count(STONE) == had and server.world.get_block(cell) == Blocks.AIR, "poser : « %s » (%s)" % [why, refusal])
	var beside := SKY + BESIDE
	_wall_in(server.world, beside)
	refused.call(beside, Passages.NO_ROOM)
	_wall_in(server.world, beside, Blocks.AIR)
	server.world.apply_block_change(SKY + Vector3i(40, -1, 0), P)
	tom.position = Vector3(SKY) + Vector3(38.5, 0.0, 0.5)
	refused.call(SKY + Vector3i(40, 0, 0), Passages.NO_BASE)
	tom.position = Vector3(SKY) + Vector3(1.5, 0.0, 1.5)
	server._bases_unreadable = true
	refused.call(beside, Passages.ASLEEP)
	server._bases_unreadable = false
	t.check(server.handle_place(5, beside, STONE) == "" and server.world.get_block(beside) == STONE and server.travel_keeper.cells() == [beside], "posée")
	refused.call(SKY + Vector3i(0, 0, 2), Passages.ALREADY_ONE)
	tom.position = Vector3(tower.totem) + Vector3(1.5, 0.0, 1.5)
	t.check(server.handle_place(5, tower.totem + BESIDE, STONE) == "" and tom.inventory.is_empty(), "et l'autre, dans la seconde base")
	# Passer : le carnet s'en souvient la première fois, pas d'un refus.
	var known := func() -> bool: return tom.journal.has(Journal.SAVOIR_FAIRE, Journal.PASS_STONE)
	t.check(server.handle_passage(5, tower.totem + BESIDE, 99) == TravelKeeper.BASE_GONE and not known.call(), "un refus n'est pas un voyage")
	log.take()
	t.check(server.handle_passage(5, tower.totem + BESIDE, cabin.id) == "" and known.call(), "passé : c'est au carnet")
	var entries: Array = t.RpcLog.of(log.take(), "receive_journal_entry").filter(func(a: Array) -> bool: return a.has(Journal.PASS_STONE))
	tom.position = Vector3(beside) + Vector3(1.5, 0.0, 0.5)
	t.check(server.handle_passage(5, beside, tower.id) == "" and entries.size() == 1 and t.RpcLog.of(log.take(), "receive_journal_entry").is_empty(), "une seule fois")
	# Reprendre : à qui est de la base, et l'autre reste.
	var lea := _enter(server, 6, "Léa", Vector3(SKY) + Vector3(1.5, 0.0, 1.5))
	t.check(server.handle_break(6, beside) != "" and server.world.get_block(beside) == STONE, "Léa n'y touche pas")
	tom.position = Vector3(SKY) + Vector3(1.5, 0.0, 1.5)
	t.check(server.handle_break(5, beside) == "" and tom.inventory.get_count(STONE) == 1 and server.travel_keeper.cells() == [tower.totem + BESIDE], "reprise, dans son sac")
	_shut(server)


## Ce monde rouvert par le jeu d'avant, où le bloc 32 était réservé : tout ce qu'il ne sait
## pas lire y est écrit sous la forme qu'il garde telle quelle, et revient ici intact.
func _test_older_game() -> void:
	var server: GameServer = _open()[0]
	var tom := _enter(server, 5, "Tom", Vector3(SKY) + Vector3(1.5, 0.0, 1.5))
	var cabin := _house(server, tom, SKY)
	var stone := _put_stone(server, cabin)
	tom.inventory.add(STONE, 3)
	tom.inventory.add(P, 4)
	tom.hotbar = Hotbar.sanitize([P, STONE])
	tom.passages_told = 2
	server.travel_keeper.player_sampled(tom)
	server.save_all()
	var player_file: Dictionary = JSON.parse_string(JSON.stringify(tom.to_dict()))
	var world_file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldSave.world_dir(t.TEST_WORLD).path_join("world.json")))
	t.check(world_file["blocks"][Blocks.text_key(STONE)] == 32 and STONE == 32, "la table du monde garde son numéro")
	# Sac et barre : par clé texte. Le jeu d'avant range à part un bloc réservé et le remet à
	# sa place, comme on le fait ici d'un bloc de demain.
	t.check(player_file["inventory"] == {"waystone:passage_stone": 3.0, "waystone:planks": 4.0} and player_file["hotbar"][1] == "waystone:passage_stone", "sac et barre : par clé (%s)" % [player_file["inventory"]])
	var tomorrow := func(v: Variant) -> Variant: return JSON.parse_string(JSON.stringify(v).replace("passage_stone", "demain"))
	var bag := Inventory.new()
	bag.load_dict(tomorrow.call(player_file["inventory"]))
	var bar: Array = tomorrow.call(player_file["hotbar"])
	t.check(bag.to_network() == {str(P): 4} and JSON.stringify(bag.to_save(), "", true) == JSON.stringify(tomorrow.call(player_file["inventory"]), "", true).replace(".0", ""), "le sac : gardé sans être montré (%s)" % bag.to_save())
	t.check(Hotbar.to_save(Hotbar.sanitize(bar), Hotbar.unknown_entries(bar)) == bar and Hotbar.sanitize(bar)[1] == Blocks.AIR, "la barre : la case est vide, puis revient")
	# Champs du joueur : inconnus de lui, donc recopiés.
	var old_known: Array[String] = ServerPlayer.KNOWN_KEYS.duplicate()
	for key: String in ["visited_bases", "passages_told"]:
		t.check(old_known.has(key), "%s : une clé connue d'ici" % key)
		old_known.erase(key)
	var kept := SaveData.unknown_fields(player_file, old_known)
	t.check(kept == {"visited_bases": {str(cabin.id): [SKY.x, SKY.y, SKY.z]}, "passages_told": 2}, "où il est venu, ce qui lui a été dit : gardés (%s)" % kept)
	# Le monde rouvert ici : rien n'a bougé.
	server.players.clear()
	t._drop_stub_game(server)
	t._stop_server_only()
	server = t._start_server_only()
	var back := server.new_player(5, "", "Tom", {})
	t.check(server.world.edits.get_raw_block(stone) == 32 and server.travel_keeper.cells() == [stone], "la pierre est dans son morceau de monde")
	t.check(back.inventory.get_count(STONE) == 3 and back.hotbar[1] == STONE and back.visited.has(cabin.id, cabin.totem) and back.passages_told == 2, "le sac, la barre et le reste aussi")
	t._stop_server_only()
	t._cleanup_test_world()
