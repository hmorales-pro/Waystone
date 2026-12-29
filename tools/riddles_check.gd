extends SceneTree
## Contrôle des énigmes des pierres (core/stone_riddles.gd) sur beaucoup de graines :
##   godot --headless --path . -s tools/riddles_check.gd -- --seeds=20
## Marais : la distance de l'eau, la mousse luisante à prendre à MOSS_AROUND blocs ou
## moins de la pierre. Forêt : un joueur nourrit un daguet dans son troupeau et marche
## tout droit jusqu'à la pierre, en l'attendant quand il traîne ; combien arrivent du
## premier coup, et sinon combien en tout, en comptant les autres daguets du troupeau.
## Code de sortie 0 : assez de mousse partout, et la pierre de la forêt se rallume dans
## chaque monde qui a son énigme. `--from=k` : à partir de la k-ième graine. Et ce que
## coûte, au fil principal, de rejuger chaque énigme quand une base change (celle des
## daguets : REVIEW_MAX_MS au plus), et de chercher un troupeau, trouvé ou non.

const TESTS_PATH := "res://tests/run_tests.gd"
const WORLD := "__enigmes"
const NICK := "Tom"
const MOSS_AROUND := 48
## Allure du joueur (blocs par seconde), et temps qu'il donne à un daguet (s).
const WALK := 3.5
const PATIENCE := WS.ANIMAL_FOLLOW_SECONDS
const REVIEW_MAX_MS := 10.0

var _count := 20
var _from := 0
var _tests: GDScript


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			_count = maxi(1, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--from="):
			_from = maxi(0, int(arg.get_slice("=", 1)))
	_run.call_deferred()


func _run() -> void:
	_tests = load(TESTS_PATH)
	var seeds: Array[int] = _tests._herd_test_seeds(_from + _count)
	var moss := 0
	var moss_poor := 0
	var deer := 0
	var first := 0
	var stuck := 0
	var review := {StoneRiddles.MOSS_PATH: 0.0, StoneRiddles.DEER_FOLLOWS: 0.0}
	var search := 0.0
	for i in range(_from, _from + _count):
		var line := "graine %d" % seeds[i]
		_forget()
		var world := World.new()
		var server := GameServer.new()
		server.world = world
		root.add_child(server)
		if server.start(WORLD, seeds[i]) != OK:
			push_error("%s : le serveur ne démarre pas" % line)
			quit(1)
			return
		for key: String in server.waystone_keeper.state.stones:
			var s: Waystones.Stone = server.waystone_keeper.state.stones[key]
			var from_us := Time.get_ticks_usec()
			if review.has(s.riddle):
				server.waystone_keeper._is_feasible(s)
				review[s.riddle] = maxf(review[s.riddle], (Time.get_ticks_usec() - from_us) / 1000.0)
			elif s.biome == WaystoneSites.biome_key(Biomes.FOREST):
				server.waystone_keeper.deer_herd(s.pos)
				search = maxf(search, (Time.get_ticks_usec() - from_us) / 1000.0)
			if s.riddle == StoneRiddles.MOSS_PATH:
				moss += 1
				var r := _moss(world.shape, s.pos)
				line += " | marais : eau à %d, %d mousses" % [r.x, r.y]
				if r.y < r.x:
					moss_poor += 1
			elif s.riddle == StoneRiddles.DEER_FOLLOWS:
				deer += 1
				var tries := _lead(server, s)
				line += " | forêt : à %.0f blocs du troupeau, %s" % [_herd_away(server, s),
					"daguet n° %d" % tries if tries > 0 else "JAMAIS"]
				first += int(tries == 1)
				stuck += int(tries == 0)
		print(line)
		server.free()
		world.free()
	_forget()
	print("ÉNIGMES : %d graines ; marais %d (trop peu de mousse : %d) ; forêt %d (du premier coup : %d, jamais : %d)"
		% [_count, moss, moss_poor, deer, first, stuck])
	print("  rejuger celle du marais : %.1f ms au plus, celle de la forêt : %.1f (limite %.0f) ; chercher un troupeau : %.1f ms" % [
		review[StoneRiddles.MOSS_PATH], review[StoneRiddles.DEER_FOLLOWS], REVIEW_MAX_MS, search])
	quit(0 if moss_poor == 0 and stuck == 0 and review[StoneRiddles.DEER_FOLLOWS] <= REVIEW_MAX_MS else 1)


func _forget() -> void:
	_erase(WorldSave.world_dir(WORLD))


func _erase(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_erase(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


## [distance de l'eau la plus proche, mousses de surface autour].
static func _moss(shape: WorldShape, pos: Vector3i) -> Vector2i:
	var water := MOSS_AROUND
	var n := 0
	for x in range(-MOSS_AROUND, MOSS_AROUND + 1):
		for z in range(-MOSS_AROUND, MOSS_AROUND + 1):
			var h := shape.surface_height(pos.x + x, pos.z + z)
			if h < WS.SEA_LEVEL:
				water = mini(water, maxi(absi(x), absi(z)))
			elif shape.block_at(pos.x + x, h - 1, pos.z + z) == Blocks.GLOWMOSS or shape.block_at(pos.x + x, h, pos.z + z) == Blocks.GLOWMOSS:
				n += 1
	return Vector2i(water, n)


static func _herd_away(server: GameServer, s: Waystones.Stone) -> float:
	return Waystones.horizontal_distance(Vector3(server.waystone_keeper.deer_herd(s.pos)["anchor"]), s.pos)


## Mène un daguet après l'autre jusqu'à la pierre ; rang de celui qui la rallume, 0 : aucun.
func _lead(server: GameServer, s: Waystones.Stone) -> int:
	var stub: Node = _tests.StubGame.new()
	stub.name = "FaussePartie"
	root.add_child(stub)
	set_multiplayer(_tests.RpcLog.new(), stub.get_path())
	server.game = stub
	var shape := server.world.shape
	var p := ServerPlayer.new(7, NICK, "")
	server.players[7] = p
	p.arrived = true
	server.journal_keeper.player_joined(p)
	var herd := server.waystone_keeper.deer_herd(s.pos)
	var animals := server.animal_keeper
	animals._wake(herd)
	var goal := Vector2(s.pos.x + 0.5, s.pos.z + 0.5)
	var now := 1000
	var won := 0
	var beasts: Array = animals.herds[herd["key"]].beasts.duplicate()
	for k in beasts.size():
		var b: AnimalKeeper.Beast = beasts[k]
		var at := Vector2(b.pos.x + 1.0, b.pos.z)
		p.position = Vector3(at.x, shape.surface_height(floori(at.x), floori(at.y)), at.y)
		animals.step(0.1, now)
		animals._feed(p, b)
		for i in int(PATIENCE * 10.0):
			now += 100
			# Il marche, et attend la bête quand elle traîne ; arrivé, il fait
			# les cent pas de l'autre côté de la pierre.
			if Vector2(b.pos.x, b.pos.z).distance_to(at) < 7.0:
				at = at.move_toward(goal, WALK * 0.1)
			p.position = Vector3(at.x, shape.surface_height(floori(at.x), floori(at.y)), at.y)
			animals.step(0.1, now)
			if i % 10 == 9:
				server.waystone_keeper.player_sampled(p)
			if s.lit:
				won = k + 1
				break
		if won > 0:
			break
		animals.stop_following(p)
	server.players.erase(7)
	server.game = null
	set_multiplayer(null, stub.get_path())
	stub.free()
	return won
