extends SceneTree
## Contrôle des emplacements des pierres de chemin (jalon 9) sur de
## nombreuses graines (tests/run_tests.gd n'en contrôle que
## WAYSTONE_SITES_SEEDS : environ 0,3 s par graine) :
##   godot --headless --path . -s tools/waystone_sites_check.gd -- --seeds=50
## Mêmes graines et mêmes critères que les tests (fonctions statiques de
## tests/run_tests.gd), calculées en parallèle. Code de sortie 0 = tout passe.
## À lancer avant de valider une étape qui touche aux emplacements.

const TESTS_PATH := "res://tests/run_tests.gd"

var _seed_count := 50


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			_seed_count = maxi(1, int(arg.get_slice("=", 1)))
	_run.call_deferred()


func _run() -> void:
	var tests: GDScript = load(TESTS_PATH)
	var seeds: Array[int] = tests._waystone_test_seeds(_seed_count)
	var reports: Array = []
	for s in seeds.slice(0, _seed_count):
		reports.append({"seed": s})
	var t0 := Time.get_ticks_msec()
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void: tests._waystone_seed_report(reports[k]),
		reports.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var failures := 0
	var slowest := 0.0
	var per_biome := {}
	var leafy := 0
	for r: Dictionary in reports:
		slowest = maxf(slowest, r.get("ms", 0.0))
		if r.get("mother_leaves", 0) > 0:
			leafy += 1
		var errors: Dictionary = r.get("errors", {"calcul": "rien calculé"})
		for crit: String in errors:
			if not (errors[crit] as String).is_empty():
				failures += 1
				printerr("seed %d, %s : %s" % [r["seed"], crit, errors[crit]])
		for b: int in Biomes.LAND:
			var n: int = r.get("per_biome", {}).get(b, 0)
			var mm: Vector2i = per_biome.get(b, Vector2i(99, 0))
			per_biome[b] = Vector2i(mini(mm.x, n), maxi(mm.y, n))
	print("%d graines, %d échec(s), %d ms en parallèle ; la plus lente : %.0f ms" % [
		reports.size(), failures, Time.get_ticks_msec() - t0, slowest])
	for b: int in Biomes.LAND:
		print("  %s : de %d à %d pierres" % [Biomes.get_display_name(b), per_biome[b].x, per_biome[b].y])
	print("  Pierre-Mère dans le feuillage (forêt dense) : %d graine(s)" % leafy)
	quit(1 if failures > 0 else 0)
