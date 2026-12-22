extends SceneTree
## Contrôle des troupeaux tirés de la seed (jalon 10) sur de nombreuses
## graines (tests/run_tests.gd n'en contrôle que HERD_SITES_SEEDS) :
##   godot --headless --path . -s tools/herd_sites_check.gd -- --seeds=50
## Mêmes graines et mêmes contrôles que les tests (fonctions statiques de
## tests/run_tests.gd : sol, eau, pente, bord, contrée, troupeau d'accueil),
## calculés en parallèle, puis le critère d'acceptation 1 du plan :
## - une bête du troupeau d'accueil à WS.ANIMAL_WELCOME_SEEN blocs ou moins du
##   départ à chaque réveil, sur au moins WELCOME_SEEN_MIN graines sur 50 ;
## - une bête au moins de ce troupeau en vue directe de l'œil du joueur le jour
##   de l'arrivée (HerdSites.beasts_in_view : relief, arbres, Pierre-Mère), sur
##   au moins WELCOME_IN_VIEW_MIN graines sur 50 ;
## - aucune bête à WS.ANIMAL_SPAWN_KEEP_OUT blocs ou moins (Tchebychev) ;
## - chaque contrée terrestre a un troupeau à REGION_NEAR blocs ou moins du
##   départ sur au moins REGION_NEAR_MIN graines sur 50.
## Code de sortie 0 = tout passe. À lancer avant de valider une étape qui
## touche aux troupeaux ou à animals.json. (Le banc de la simulation,
## `--bench`, viendra avec le gardien des bêtes, étape 3.)

const TESTS_PATH := "res://tests/run_tests.gd"
## Critère d'acceptation 1, pour 50 graines (ramené au nombre de graines).
const REFERENCE_SEEDS := 50
const WELCOME_SEEN_MIN := 48
const WELCOME_IN_VIEW_MIN := 45
const REGION_NEAR := 600.0
const REGION_NEAR_MIN := 45

var _seed_count := REFERENCE_SEEDS


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			_seed_count = maxi(1, int(arg.get_slice("=", 1)))
	_run.call_deferred()


func _run() -> void:
	var tests: GDScript = load(TESTS_PATH)
	var seeds: Array[int] = tests._herd_test_seeds(_seed_count)
	# Le registre se lit ici, une fois, avant les fils.
	var reg := Animals.registry()
	var reports: Array = []
	for s in seeds.slice(0, _seed_count):
		reports.append({"seed": s, "registry": reg})
	var t0 := Time.get_ticks_msec()
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void: tests._herd_seed_report(reports[k]),
		reports.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var elapsed := Time.get_ticks_msec() - t0
	var failures := 0
	var slowest := 0.0
	var counts := Vector2i(1 << 30, 0)
	var per_region := {}
	var near_ok := {}
	var nearest_max := {}
	var seen := 0
	var in_view := 0
	var fallback := 0
	var min_cheb := 1 << 30
	var welcome_dist := Vector2(INF, 0.0)
	var welcome_species := {}
	var regions := Animals.known_regions()
	for r: Dictionary in reports:
		slowest = maxf(slowest, r.get("ms", 0.0))
		var errors: Dictionary = r.get("errors", {"calcul": "rien calculé"})
		for crit: String in errors:
			if not (errors[crit] as String).is_empty():
				failures += 1
				printerr("seed %d, %s : %s" % [r["seed"], crit, errors[crit]])
		var n: int = r.get("count", 0)
		counts = Vector2i(mini(counts.x, n), maxi(counts.y, n))
		for region: String in regions:
			var k: int = r.get("per_region", {}).get(region, 0)
			var mm: Vector2i = per_region.get(region, Vector2i(1 << 30, 0))
			per_region[region] = Vector2i(mini(mm.x, k), maxi(mm.y, k))
		var nearest: Dictionary = r.get("nearest", {})
		for region: String in WS.JOURNAL_LAND_REGIONS:
			var d: float = nearest.get(region, INF)
			if d <= REGION_NEAR:
				near_ok[region] = near_ok.get(region, 0) + 1
			else:
				print("  seed %d : %s à %.0f blocs" % [r["seed"], CarnetContent.name_of(Journal.CONTREES, region), d])
			nearest_max[region] = maxf(nearest_max.get(region, 0.0), d)
		var w: Dictionary = r.get("welcome", {})
		if r.get("seen", false):
			seen += 1
		else:
			print("  seed %d : troupeau d'accueil pas vu dès l'arrivée (%s)" % [r["seed"], w.get("anchor")])
		if r.get("in_view", 0) > 0:
			in_view += 1
		else:
			print("  seed %d : troupeau d'accueil caché du point d'arrivée (%s en %s)" % [r["seed"], w.get("species"), w.get("anchor")])
		if w.get("fallback", false):
			fallback += 1
		min_cheb = mini(min_cheb, r.get("min_cheb", 0))
		var wd: float = w.get("distance", INF)
		welcome_dist = Vector2(minf(welcome_dist.x, wd), maxf(welcome_dist.y, wd))
		var sp: String = w.get("species", "(aucune)")
		welcome_species[sp] = welcome_species.get(sp, 0) + 1
	var scale := float(reports.size()) / REFERENCE_SEEDS
	var seen_min := ceili(WELCOME_SEEN_MIN * scale)
	var in_view_min := ceili(WELCOME_IN_VIEW_MIN * scale)
	var near_min := ceili(REGION_NEAR_MIN * scale)
	print("%d graines, %d troupeaux mal placés, %d ms en parallèle ; la plus lente : %.0f ms" % [
		reports.size(), failures, elapsed, slowest])
	print("  troupeaux par monde : de %d à %d" % [counts.x, counts.y])
	for region: String in regions:
		var mm: Vector2i = per_region[region]
		var names := Animals.for_region(region, reg).map(func(d: Dictionary) -> String: return d["name"])
		print("  %s (%s) : de %d à %d troupeaux" % [CarnetContent.name_of(Journal.CONTREES, region), ", ".join(names), mm.x, mm.y])
	print("  troupeau d'accueil : vu dès l'arrivée sur %d graine(s) (au moins %d) ; de %.1f à %.1f blocs ; repli : %d ; %s" % [
		seen, seen_min, welcome_dist.x, welcome_dist.y, fallback, welcome_species])
	print("  en vue directe : une bête au moins du troupeau d'accueil sur %d graine(s) (au moins %d)" % [in_view, in_view_min])
	print("  bête la plus proche du départ : %d blocs (Tchebychev, plus de %d)" % [min_cheb, WS.ANIMAL_SPAWN_KEEP_OUT])
	var near_fail := 0
	for region: String in WS.JOURNAL_LAND_REGIONS:
		var ok: int = near_ok.get(region, 0)
		print("  %s : un troupeau à %.0f blocs ou moins sur %d graine(s) (au moins %d) ; au pire à %.0f" % [
			CarnetContent.name_of(Journal.CONTREES, region), REGION_NEAR, ok, near_min, nearest_max[region]])
		if ok < near_min:
			near_fail += 1
	var accepted := failures == 0 and seen >= seen_min and in_view >= in_view_min and min_cheb > WS.ANIMAL_SPAWN_KEEP_OUT and near_fail == 0
	print("Critère d'acceptation 1 : %s" % ("respecté" if accepted else "NON RESPECTÉ"))
	quit(0 if accepted else 1)
