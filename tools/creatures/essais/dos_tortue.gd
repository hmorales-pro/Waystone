extends SceneTree
## Être sur la tortue-île, avec le vrai jeu : le corps du Passeur (Player), le sien (TurtleBody),
## un vrai radeau, le serveur ; elle dort, nage, tourne et pivote. Des chiffres, là où
## tests/turtle_ride_tests.gd ne dit que oui ou non (les mêmes mesures : `Mesures`).
##   godot --headless --fixed-fps 60 --path . -s tools/creatures/essais/dos_tortue.gd
##     -- [--essais=debout,saut,hisser,nage,radeau,horloge,vivante] [--relief=0]
## Sa route y est posée à la main ; « vivante » la laisse à son gardien : il saute, elle l'attend.
## Code 1 si l'une d'elles sort de ses limites.

const MONDE := "__dos_tortue"
const GRAINE := 2024
const GLISSE := 0.05 # blocs, dans son repère
const ESSAIS := ["debout", "saut", "hisser", "nage", "radeau", "horloge", "vivante"]


## Ce qui se mesure sur elle, dans la partie `game` ouverte ; `tree` : qui fait passer le temps.
class Mesures:
	extends RefCounted
	const PAS := 60 # par seconde
	const BACK := Vector3(3.0, 2.2, -3.0)
	const TOUCHES: Array[String] = ["move_forward", "jump", "sprint", "descend"]

	var tree: SceneTree
	var game: Node
	var player: Player
	var server: GameServer
	var turtle: TurtleKeeper
	var body: TurtleBody

	func _init(p_tree: SceneTree, p_game: Node) -> void:
		tree = p_tree
		game = p_game
		player = game.local_player
		server = game.server
		turtle = server.great_keeper.turtle
		body = game.great_field.turtle

	## Elle est au large, en route depuis `from` (points du tour) ; `turned` : tournée d'autant
	## avant de partir, elle pivote d'abord. `swims` faux : éveillée, à l'arrêt.
	func set_out(from: int, turned := 0.0, swims := true, awake := 1.0) -> void:
		var loop := GreatSites.loop(game.world.shape)
		var points := PackedVector3Array()
		for i in 12:
			var p := loop[(from + i) % loop.size()]
			points.append(Vector3(p.x, WS.SEA_LEVEL, p.y))
		var to := points[1] - points[0]
		var clock := server.great_keeper.clock
		var at := TurtleWay.resting(points[0], atan2(-to.x, -to.z) + turned, 0.0, awake).moment(clock)
		var way := TurtleWay.resting(points[0], atan2(-to.x, -to.z) + turned, 0.0, awake)
		if swims:
			way = TurtleWay.tour(points, at, clock)
			way.then(maxf(way.turned_at(), clock), 1.0, 1.0, 0.0)
		give(way)
		await pas(5)

	## Éveillée et à l'arrêt là où elle est, sa nageoire de ce côté tendue en quai.
	func hold_out(side: int) -> void:
		var at := body.moment.place
		var way := TurtleWay.resting(at.origin, at.basis.get_euler().y, 0.0, 1.0)
		way.then(server.great_keeper.clock, 0.0, 1.0, float(side))
		give(way)
		await pas(int(WS.GREAT_TURTLE_QUAY * PAS) + 30)

	## Sa route est la nôtre : son gardien n'y touche plus (`vivante` la lui rend).
	func give(way: TurtleWay) -> void:
		turtle.frozen = true
		turtle.way = way
		server.great_keeper._tell(GreatBeasts.TURTLE)

	func pas(n: int) -> void:
		for i in n:
			await tree.physics_frame

	func press(keys: Array) -> void:
		for k: String in TOUCHES:
			if k in keys:
				Input.action_press(k)
			else:
				Input.action_release(k)

	## Où il est dans son repère.
	func local() -> Vector3:
		return body.next_transform.affine_inverse() * player.global_position

	## L'y met, d'un coup : en `at`, tourné vers `look` (son repère).
	func put(at: Vector3, look := Vector3.ZERO) -> void:
		press([])
		player.flying = false
		player.hoist = null
		player.waiting_for_terrain = false
		player.velocity = Vector3.ZERO
		player.global_position = body.next_transform * at
		var to := body.next_transform.basis * (look - at)
		player.rotation.y = atan2(-to.x, -to.z)
		player.head.rotation.x = 0.0
		var sp := server.get_player(WS.SERVER_PEER_ID)
		sp.position = player.global_position
		sp.start_tracking(Time.get_ticks_msec())

	## Debout en `at` pendant `seconds` : de combien il s'éloigne au plus de là où il s'est posé.
	func stands(at: Vector3, seconds: float) -> float:
		put(at + Vector3.UP * 0.1)
		await pas(30)
		var there := local()
		var most := 0.0
		for i in int(seconds * PAS):
			await tree.physics_frame
			most = maxf(most, (local() - there).length())
		return most

	## Il saute de son dos à l'eau vers `out` (son repère), y reste `waits` secondes, puis revient vers
	## `back` : [l'attendait-elle, arrêtée, sa nageoire posée de son côté ; combien elle a avancé ; en
	## combien de secondes il est de nouveau debout sur elle (-1 : jamais) ; où].
	func dives(out: Vector3, waits: float, back: Vector3) -> Array:
		put(BACK)
		await pas(60)
		var from := body.moment.way
		await heads(out, ["move_forward", "jump"], 8.0, func() -> bool: return player.in_water)
		await pas(int(waits * PAS))
		var m := body.moment
		var kept := m.swim == 0.0 and body.has_quay() and m.side == (1 if local().x >= 0.0 else -1)
		var gone := m.way - from
		var after := await heads(back, ["move_forward", "jump"], 20.0,
			func() -> bool: return player.hoist == null and player.carrier_under() == body and player.is_on_floor())
		return [kept, gone, after, local()]

	## Va vers `to` (son repère, là où c'est à chaque instant), ces touches tenues, jusqu'à `done` :
	## au bout de combien de secondes ; -1 : jamais.
	func heads(to: Vector3, keys: Array, seconds: float, done: Callable) -> float:
		press(keys)
		var after := -1.0
		for i in int(seconds * PAS):
			if player.hoist == null:
				var way := body.next_transform * to - player.global_position
				player.rotation.y = atan2(-way.x, -way.z)
			await tree.physics_frame
			if done.call():
				after = float(i) / PAS
				break
		press([])
		return after

	## Un saut sur place : [de combien il retombe à côté, le serveur l'y a-t-il gardé, et était-il
	## bien en l'air].
	func jumps() -> Array:
		var sp := server.get_player(WS.SERVER_PEER_ID)
		await pas(10)
		var there := local()
		var top := there.y
		var kept := sp.raft_id == WS.ABOARD_TURTLE
		press(["jump"])
		await pas(3)
		press([])
		for i in 90:
			await tree.physics_frame
			top = maxf(top, local().y)
			kept = kept and sp.raft_id == WS.ABOARD_TURTLE
			if i > 5 and player.is_on_floor():
				break
		await pas(10)
		return [(local() - there).length(), kept, top - there.y > 0.8]

	## À l'eau en `at`, il pousse vers `look`, Espace tenu, `seconds` au plus : [s'est-il hissé, au
	## bout de combien, où il est, porté par elle, le serveur l'y sait].
	func climbs(at: Vector3, look: Vector3, seconds := 12.0) -> Array:
		put(Vector3(at.x, -WS.SWIM_FLOAT, at.z), look)
		await pas(10)
		var began := false
		var after := -1.0
		press(["move_forward", "jump"])
		for i in int(seconds * PAS):
			if player.hoist == null: # il vise le même endroit d'elle, qui avance
				var to := body.next_transform * look - player.global_position
				player.rotation.y = atan2(-to.x, -to.z)
			await tree.physics_frame
			began = began or player.hoist != null
			if began and player.hoist == null:
				after = float(i) / PAS
				break
		press([])
		await pas(60)
		return [began, after, local(), player.carrier_under() == body and player.is_on_floor(),
			server.get_player(WS.SERVER_PEER_ID).raft_id == WS.ABOARD_TURTLE]

	## À l'eau en `at`, sans rien toucher : [en combien de secondes la tête est à l'air, la plus
	## grande entrée dans son corps, sa place à la fin].
	func floats(at: Vector3, seconds: float) -> Array:
		put(at)
		var air := -1.0
		for i in int(seconds * PAS):
			await tree.physics_frame
			var eye := player.global_position + Vector3.UP * WS.PLAYER_EYE_HEIGHT
			if air < 0.0 and eye.y > WS.SEA_LEVEL and not GreatShape.holds(GreatShape.turtle(0), body.next_transform.affine_inverse() * eye):
				air = float(i) / PAS
		return [air, GreatShape.holds(TurtleRules.solid(body.moment), local() + Vector3.UP * WS.GREAT_INSIDE), local()]


var _rates := 0
var _m: Mesures
var _loop := PackedVector2Array()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var essais := ESSAIS.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--essais="):
			essais.assign(a.trim_prefix("--essais=").split(","))
	var session: Node = root.get_node("Session")
	_efface()
	session.start_solo(MONDE, GRAINE, WS.RULES_VOYAGE, false, {WS.RULE_ANIMALS: false, WS.RULE_GREAT_BEASTS: true})
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	while game.local_player == null or game.local_player.waiting_for_terrain or game.server.great_keeper.status != GreatKeeper.Status.ACTIVE \
			or game.great_field.turtle == null:
		await physics_frame
	_m = Mesures.new(self, game)
	_loop = GreatSites.loop(game.world.shape)
	for nom: String in essais:
		print("ESSAI ", nom)
		await call("_" + nom)
	print("ESSAI fini : %d échec(s)" % _rates)
	game.free()
	session.stop()
	_efface()
	quit(1 if _rates > 0 else 0)


func _efface() -> void:
	var dir := WorldSave.world_dir(MONDE)
	if DirAccess.dir_exists_absolute(dir):
		_vide(dir)


func _vide(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_vide(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _dit(bon: bool, quoi: String) -> void:
	_rates += 0 if bon else 1
	print("  %s %s" % ["bien  " if bon else "RATÉ  ", quoi])


## Un endroit de son tour où sa route tourne franchement.
func _virage() -> int:
	var best := 0
	var most := 0.0
	for i in _loop.size():
		var a := _loop[i]
		var b := _loop[(i + 4) % _loop.size()]
		var c := _loop[(i + 8) % _loop.size()]
		var turn := absf((b - a).angle_to(c - b))
		if turn > most:
			most = turn
			best = i
	return best


func _debout() -> void:
	for at: Vector3 in [Vector3(0, 2.4, 0), Vector3(3.5, 1.9, -3.0), Vector3(-2.0, 2.1, 5.0)]:
		await _m.set_out(0, 0.0, false)
		var g := await _m.stands(at, 5.0)
		_dit(g <= GLISSE, "à l'arrêt, en %s : glisse de %.4f" % [at, g])
		await _m.set_out(_virage())
		await _m.pas(120)
		g = await _m.stands(at, 60.0)
		_dit(g <= GLISSE and _m.body.moment.swim == 1.0, "elle nage et tourne 60 s : glisse de %.4f (cap %.2f)" % [g, _m.body.moment.place.basis.get_euler().y])
		await _m.set_out(0, 2.4)
		g = await _m.stands(at, 20.0)
		_dit(g <= GLISSE and _m.body.moment.swim < 1.0, "elle pivote 20 s : glisse de %.4f" % g)


func _saut() -> void:
	for quoi: Array in [["à l'arrêt", 0, 0.0, false], ["en marche", _virage(), 0.0, true], ["en pivot", 0, 2.6, true]]:
		await _m.set_out(quoi[1], quoi[2], quoi[3])
		await _m.pas(150)
		_m.put(Vector3(3.0, 2.2, -3.0))
		await _m.pas(30)
		var worst := 0.0
		var kept := true
		for i in 5:
			var r := await _m.jumps()
			worst = maxf(worst, r[0])
			kept = kept and r[1] and r[2]
		_dit(worst <= GLISSE and kept, "%s, cinq sauts : retombe à %.4f au plus, resté du voyage : %s" % [quoi[0], worst, kept])


func _hisser() -> void:
	for en_route: bool in [false, true]:
		await _m.set_out(0, 0.0, en_route)
		await _m.pas(150)
		for k in 8:
			var a := TAU * k / 8.0
			var vers := Vector3(sin(a), 0, -cos(a)) # 0 : devant elle
			var r := await _m.climbs(vers * Vector3(8.2, 0, 9.6), Vector3.ZERO)
			_dit(r[0] and r[3] and r[4], "%s, côté %d° : hissé %s en %.1f s, en %s, porté %s, serveur %s" % ["en route" if en_route else "à l'arrêt", roundi(rad_to_deg(a)), r[0], r[1], r[2], r[3], r[4]])
	for cote: int in [1, -1]:
		await _m.set_out(0, 0.0, false)
		await _m.hold_out(cote)
		for depuis: Vector3 in [Vector3(cote * 14.5, 0, -2.3), Vector3(cote * 12.0, 0, -5.6), Vector3(cote * 12.0, 0, 1.2)]:
			var r := await _m.climbs(depuis, Vector3(cote * 10.0, 0, -2.3))
			_dit(r[0] and r[3] and r[4], "par sa nageoire, côté %d, depuis %s : hissé %s en %.1f s, en %s, porté %s" % [cote, depuis, r[0], r[1], r[2], r[3]])


func _nage() -> void:
	for en_route: bool in [true, false]:
		await _m.set_out(0, 0.0, en_route)
		await _m.pas(400)
		print("  ", "elle nage" if en_route else "elle est arrêtée")
		# Arrêtée, son ventre ne passe pas : il en sort de lui-même avant que le souffle ne baisse.
		await _flotte(20.0 if en_route else WS.BREATH_SECONDS * (1.0 - WS.BREATH_LOW))


func _flotte(most: float) -> void:
	for quoi: Array in [["droit devant", Vector3(0, -WS.SWIM_FLOAT, -13)], ["sous elle", Vector3(0, -3.4, 1)], ["dedans", Vector3(1, 0.4, 2)], ["dedans, au bord", Vector3(5, 0.0, 0)], ["sous la tête", Vector3(0, -1.6, -9.5)]]:
		var r := await _m.floats(quoi[1], 45.0)
		_dit(r[0] >= 0.0 and r[0] < most and not r[1], "%s : à l'air en %.2f s, dedans à la fin : %s, en %s" % [quoi[0], r[0], r[1], r[2]])


func _radeau() -> void:
	var vm := _m.server.vehicles
	# Endormie : il vient contre l'îlot, et saute du pont.
	await _m.set_out(0, 0.0, false, 0.0)
	_m.server.handle_summon_raft(WS.SERVER_PEER_ID, _m.player.global_position, 0.0)
	_m.put(Vector3(0, 2.4, 0))
	await _m.pas(30)
	print("  B : « %s »" % _m.server.handle_summon_raft(WS.SERVER_PEER_ID, _m.body.next_transform * Vector3(9, 0, 0), _m.body.moment.place.basis.get_euler().y))
	var raft := vm.raft_of_owner(_m.server.get_player(WS.SERVER_PEER_ID).key)
	if raft == null:
		_dit(false, "pas de radeau")
		return
	for quoi: Array in [["endormie, par le flanc", 0.0, 0], ["éveillée, par la nageoire", 1.0, 1]]:
		await _m.set_out(0, 0.0, false, quoi[1])
		var m := _m.body.moment
		if quoi[2] != 0:
			await _m.hold_out(1)
		raft.position = m.place * Vector3(16.5, 0, -2.0)
		raft.position.y = Raft.float_height()
		raft.yaw = m.place.basis.get_euler().y
		for i in 600: # poussé contre elle, comme un barreur de côté
			var to := raft.position - m.place.basis.x * 0.02
			if vm._can_move(raft, to, raft.yaw):
				raft.position = to
			await physics_frame
		var node: Raft = _m.game.rafts[raft.id]
		await _m.pas(30)
		var gap := TurtleRules.raft_gap(_m.body.moment, m.place, raft.shape, raft.position, raft.yaw)
		_m.player.global_position = node.next_transform * Vector3(0, WS.RAFT_DECK_HEIGHT + 0.1, 0)
		_m.player.velocity = Vector3.ZERO
		await _m.pas(30)
		var seen: Array = []
		for i in 360:
			var look := _m.body.next_transform * Vector3(0, 0, -1.5) - _m.player.global_position
			_m.player.rotation.y = atan2(-look.x, -look.z)
			_m.press(["move_forward"] if i % 40 > 6 or not _m.player.is_on_floor() else ["move_forward", "jump"])
			await physics_frame
			var by := _m.server.get_player(WS.SERVER_PEER_ID).raft_id
			if seen.is_empty() or seen[-1] != by:
				seen.append(by)
			if _m.local().x < 3.0:
				break
		_m.press([])
		await _m.pas(30)
		_dit(_m.player.carrier_under() == _m.body and seen[-1] == WS.ABOARD_TURTLE and _m.player.is_on_floor(),
			"%s : écart %.2f, monté depuis le pont en %s, porté tour à tour par %s, forces %d" % [quoi[0], gap, _m.local(), seen, _m.server.get_player(WS.SERVER_PEER_ID).body.health])


func _horloge() -> void:
	await _m.set_out(0)
	await _m.pas(300)
	_m.put(Vector3(3.0, 2.2, -3.0))
	await _m.pas(30)
	var there := _m.local()
	var was := _m.body.moment.place.origin
	_m.server.great_keeper.clock += 7.0
	_m.game.great_field.receive({"clock": _m.server.great_keeper.clock})
	await _m.pas(30)
	var held := 0
	while _m.player.waiting_for_terrain and held < 600: # le pays se charge là où elle est
		await _m.pas(1)
		held += 1
	await _m.pas(10)
	_dit((_m.local() - there).length() <= GLISSE and _m.body.moment.place.origin.distance_to(was) > 5.0 and _m.player.is_on_floor(),
		"horloge recalée de 7 s : elle saute de %.1f blocs, lui de %.4f dans son repère, tenu %d pas de plus, au sol %s, forces %d" % [_m.body.moment.place.origin.distance_to(was), (_m.local() - there).length(), held, _m.player.is_on_floor(), _m.server.get_player(WS.SERVER_PEER_ID).body.health])


## Son gardien décide de tout : il plonge de chaque côté, elle s'arrête et lui tend sa nageoire,
## il remonte par son dos ou par là ; puis elle repart.
func _vivante() -> void:
	await _m.set_out(0)
	_m.turtle.frozen = false
	_m.put(Mesures.BACK)
	await _m.pas(900)
	for quoi: Array in [["du flanc droit", Vector3(16, 0, -2), 0.0], ["du flanc gauche", Vector3(-16, 0, -2), -10.0], ["de l'arrière", Vector3(1, 0, 17), 0.0], ["de la tête", Vector3(2, 0, -17), 10.0]]:
		var r := await _m.dives(quoi[1], 16.0, Vector3(quoi[2], 0, -2.3))
		_dit(r[0] and r[1] < 10.0, "plongé %s : elle s'arrête %.1f blocs plus loin, nageoire de son côté : %s" % [quoi[0], r[1], r[0]])
		_dit(r[2] >= 0.0, "  revenu vers %s : debout sur elle en %.1f s, en %s" % ["son dos" if quoi[2] == 0.0 else "sa nageoire", r[2], r[3]])
		if r[2] >= 0.0:
			_m.put(Mesures.BACK)
		await _m.pas(1200)
		_dit(_m.body.moment.swim > 0.0 and _m.body.moment.quay == 0.0, "  elle est repartie, nageoire rentrée")
	# Il l'attend juste là où elle pose sa nageoire : elle le soulève, d'un appui sur Espace.
	_m.put(Vector3(9.5, -WS.SWIM_FLOAT, -2.3))
	for i in 1200:
		_m.player.global_position = _m.body.next_transform * Vector3(9.5, _m.local().y, -2.3)
		await _m.pas(1)
		if _m.body.has_quay():
			break
	await _m.pas(30)
	var under := _m.local()
	_m.press(["jump"])
	await _m.pas(10)
	_m.press([])
	await _m.pas(130)
	_dit(_m.player.carrier_under() == _m.body and _m.player.is_on_floor() and _m.local().y > 0.5, "sous sa nageoire (%s) : elle le soulève, en %s" % [under, _m.local()])
