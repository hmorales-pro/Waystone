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
