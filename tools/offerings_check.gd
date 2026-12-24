extends SceneTree
## Ce que demandent les pierres de chemin et où on le trouve, sur beaucoup de
## graines : l'ancien tour de rôle (mondes existants) puis la règle des mondes
## neufs (OfferingSources) :
##   godot --headless --path . -s tools/offerings_check.gd -- --seeds=50
## Par règle : distance de la matière demandée la plus proche (médiane, 9 sur 10,
## la plus grande), pierres au-delà de WS.OFFERING_REACH, part de chaque matière.
## Code de sortie 1 si, dans un monde neuf, une pierre demande une matière trop
## loin alors qu'une autre est plus près. À lancer si on touche aux emplacements,
## aux contrées ou au charbon.

const TESTS_PATH := "res://tests/run_tests.gd"


func _initialize() -> void:
	var count := 50
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			count = maxi(1, int(arg.get_slice("=", 1)))
	quit(1 if report(count) > 0 else 0)


## Imprime la mesure sur `count` graines ; rend le nombre de pierres mal servies.
static func report(count: int) -> int:
	var tests: GDScript = load(TESTS_PATH)
	var seeds: Array[int] = tests._waystone_test_seeds(count)
	var reports: Array = []
	for s in seeds.slice(0, count):
		reports.append({"seed": s})
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void: _measure(reports[k]), reports.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var wrong := 0
	var ms: Array = []
	for rule: String in ["avant", "neuf"]:
		var all: Array = []
		var share := {} # matière -> distances
		var far := 0
		var least := 99
		for r: Dictionary in reports:
			var here := {}
			for one: Array in r[rule]:
				all.append(one[1])
				(share.get_or_add(one[0], []) as Array).append(one[1])
				here[one[0]] = int(here.get(one[0], 0)) + 1
				far += int(one[1] > WS.OFFERING_REACH)
			for b: int in Biomes.LAND:
				least = mini(least, int(here.get(Blocks.text_key(Biomes.resource_of(b)), 0)))
			if rule == "neuf":
				wrong += int(r["wrong"])
				ms.append(r["ms"])
		all.sort()
		print("%s : %d pierres ; la matière la plus proche à %.0f blocs (médiane), %.0f (9 sur 10), %.0f au plus ; %d à plus de %d" % [
			rule, all.size(), all[all.size() / 2], all[all.size() * 9 / 10], all[-1], far, WS.OFFERING_REACH])
		var parts := PackedStringArray()
		for b: int in Biomes.LAND:
			var key := Blocks.text_key(Biomes.resource_of(b))
			var away: Array = share.get(key, [INF])
			away.sort()
			parts.append("%s %.0f %% (à %.0f blocs, %.0f au plus)" % [Blocks.get_display_name(Biomes.resource_of(b)),
				100.0 * away.size() / all.size(), away[away.size() / 2], away[-1]])
		print("  %s ; chaque matière au moins %d fois par monde" % [", ".join(parts), least])
	ms.sort()
	print("%d graines ; choix d'un monde : %.0f ms (médiane), %.0f au plus ; %d pierre(s) mal servie(s)" % [
		reports.size(), ms[ms.size() / 2], ms[-1], wrong])
	return wrong


static func _measure(report: Dictionary) -> void:
	var shape := WorldShape.new(report["seed"])
	var stones := WaystoneSites.plan(shape, shape.find_spawn_point())
	var t0 := Time.get_ticks_usec()
	var sources := OfferingSources.new(shape)
	for st: Dictionary in stones:
		st["near"] = sources.offering_near(st["biome"], st["rank"], st["pos"])
	report["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	report["avant"] = []
	report["neuf"] = []
	report["wrong"] = 0
	for st: Dictionary in stones:
		for rule: Array in [["avant", st["offering"]], ["neuf", st["near"]]]:
			(report[rule[0]] as Array).append([rule[1], sources.distance(st["pos"], rule[1], WS.WORLD_SIZE)])
		var away: float = report["neuf"][-1][1]
		if away > WS.OFFERING_REACH:
			for key in WaystoneSites.offerings_for(st["biome"]):
				report["wrong"] += int(sources.distance(st["pos"], key, WS.WORLD_SIZE) < away)
