extends SceneTree
## Le Passeur passe-t-il partout où ses blocs le laissent passer, et nulle part où ils
## l'arrêtent ? Son corps contre le sol montré, avec la vraie physique, dans un monde qu'on
## creuse et qu'on bâtit : galeries, puits, tournants, murs, fosses, marches, piles sous
## soi, chutes. Les essais de tests/terre_tests.gd, sur bien plus de lieux ; à lancer si on
## touche à ShownGround ou au corps du joueur (deux minutes). Code 1 si l'un sort de ses
## limites.
##   godot --headless --path . -s tools/passages.gd [-- --seed=183137 --lieux=24 --sauf=chutes]
const Corps := preload("res://tests/terre_corps.gd")
const WORLD := "__passages"
## La graine où tout a été réglé tient les limites les plus serrées. Ailleurs, sur trois
## autres graines (4242, 90210, 60606) : un puits où l'on reste perché sur soixante, à un
## bloc du bord (un pas vers le milieu, et l'on descend) ; au bord d'une pente, 32 chutes
## de travers sur 768, d'un cran et de 0,40 bloc au plus.
const HOME := 183137
const RIM_MOST := [36, 20] # une chute de travers sur tant, chez elle et ailleurs
const SLACK_MOST := [0.26, 0.41]

var _faults := 0


func _initialize() -> void:
	_run.call_deferred()


func _say(what: String, r: Dictionary, most: int) -> void:
	var bad: bool = r["bad"] > most
	_faults += int(bad)
	print("%s %-52s %3d sur %4d, %d au plus%s" % ["FAUTE" if bad else "  ok ", what, r["bad"], r["n"], most, "" if r["bad"] == 0 else "   " + str(r["where"])])


func _run() -> void:
	var world_seed := HOME
	var many := 24
	var skipped := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			world_seed = a.get_slice("=", 1).to_int()
		elif a.begins_with("--lieux="):
			many = maxi(2, a.get_slice("=", 1).to_int())
		elif a.begins_with("--sauf="):
			skipped = a.get_slice("=", 1)
	SafeFile.erase_tree(WorldSave.world_dir(WORLD))
	var world := World.new()
	var server := GameServer.new()
	server.world = world
	root.add_child(server)
	if server.start(WORLD, world_seed, WS.RULES_VOYAGE) != OK:
		printerr("Le monde ne s'ouvre pas.")
		quit(1)
		return
	server.process_mode = Node.PROCESS_MODE_DISABLED
	var corps := Corps.new(self, world)
	var level := Corps.places(world.shape, many / 2, 0, 0)
	var flat := Corps.places(world.shape, many / 2, 0, 1)
	var spots := flat + Corps.places(world.shape, many - many / 2, 2, 4)
	print("%d lieux, graine %d" % [spots.size(), world_seed])
	var away := int(world_seed != HOME)
	_say("galerie d'un bloc sur deux : arrêté", await corps.galleries(spots), 0)
	_say("la même, qui tourne : arrêté", await corps.bends(spots), 0)
	_say("galerie creusée devant soi : arrêté", await corps.galleries_played(spots), 0)
	_say("puits creusé sous soi : perché", await corps.wells_played(spots), away * ceili(spots.size() / 60.0))
	if world_seed == HOME:
		_say("lieux difficiles : arrêté", await corps.hard_spots(), Corps.HARD_MOST)
	for id: int in [Blocks.DIRT, Blocks.SAND, Blocks.STONE]:
		_say("pile sous soi (%s) : ratée" % Blocks.get_display_name(id), await corps.piles_played(spots, id), 0)
	_say("mur d'un bloc : passé en marchant", await corps.walls(level, 1, 1, false), ceili(level.size() / 8.0))
	_say("mur de deux blocs : passé en sautant", await corps.walls(level, 2, 1, true), ceili(level.size() / 8.0))
	_say("mur de deux blocs, épais de deux : passé en sautant", await corps.walls(level, 2, 2, true), ceili(level.size() / 8.0))
	_say("fosse de deux blocs : quittée en sautant", await corps.pits(level, 3), ceili(level.size() / 8.0))
	_say("marches d'un bloc : pas montées en sautant", await corps.stairs(level), 0)
	# Avec les bottes de marche : une marche se monte, rien d'autre ne s'ouvre.
	corps.boots = Boots.new()
	var short := await corps.walls(level, 1, 1, false)
	short["bad"] = short["n"] - short["bad"]
	_say("bottes : mur d'un bloc, pas monté en marchant", short, ceili(level.size() / 8.0))
	_say("bottes : marches d'un bloc, pas montées en marchant", await corps.stairs(level, false), 0)
	_say("bottes : mur de deux blocs, passé", await corps.walls(level, 2, 1, false), 0)
	_say("bottes : fosse de deux blocs, quittée", await corps.pits(level, 3, false), 0)
	_say("bottes : muret au bord du vide, passé", await corps.parapets(level), 0)
	_say("bottes : versant naturel, monté en sautillant", await corps.slopes(spots + Corps.places(world.shape, many, 4, 7)), 0)
	_say("bottes : galerie d'un bloc sur deux, arrêté", await corps.galleries(spots), 0)
	_say("bottes : la même, qui tourne, arrêté", await corps.bends(spots), 0)
	corps.boots = null
	if skipped != "chutes":
		var speeds := [1.5, WS.PLAYER_WALK_SPEED]
		_say("chute dans une fosse : comptée de travers", await corps.falls(server, spots.slice(0, 16), [6, 8, 10, 13], speeds), 0)
		var rim := await corps.falls(server, spots.slice(0, 16), [6, 8, 10, 13], speeds, true)
		_say("chute au bord d'une pente : comptée de travers", rim, rim["n"] / RIM_MOST[away])
		# Une chute qui tombe pile sur un cran passe d'un côté ou de l'autre : un quart de bloc.
		print("        trop : %d ; pas assez : %d ; au plus de %d cran, à %.2f bloc près" % [rim["over"], rim["under"], rim["most"], rim["slack"]])
		_faults += int(rim["most"] > 1 or rim["slack"] > SLACK_MOST[away])
	corps.put_away()
	server.free()
	world.free()
	SafeFile.erase_tree(WorldSave.world_dir(WORLD))
	print("%d faute(s)" % _faults)
	quit(1 if _faults > 0 else 0)
