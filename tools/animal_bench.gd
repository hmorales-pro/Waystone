extends SceneTree
## Banc de la simulation des bêtes (jalon 10, étape 3) : la porte de décision
## du plan (docs/plan_jalon10.md §2.3).
##   godot --headless --path . -s tools/animal_bench.gd
##   … -- --seed=123 --frames=3600 --awake=96 --think=1.0 --rafts=8 --sailing=8
## Un serveur sans affichage sur un vrai relief (monde à part, effacé à la
## fin), WS.MAX_PLAYERS joueurs synthétiques dispersés dans les contrées, qui
## marchent, courent, naviguent ou s'arrêtent tour à tour (réveils, fuites,
## approches), jusqu'à WS.ANIMAL_AWAKE_MAX bêtes éveillées. RAFTS radeaux (un
## monde garde celui de chaque joueur passé), dont SAILING naviguent. On
## chronomètre AnimalKeeper.step à chaque image physique (60 par seconde), une fois les
## premiers troupeaux éveillés, puis le réveil à froid à part. À part aussi : la
## fabrication des instantanés des joueurs (WS.ANIMAL_SYNC_RATE fois par
## seconde, étape 4) et leur poids ; et le retour près du départ quand on a bâti à
## la place du troupeau d'accueil, qui doit en choisir une autre ; et chaque joueur
## suivi de toutes les bêtes à pied qu'il a pu nourrir, qui cherchent leur chemin
## (AnimalPath), là où il y en a un comme là où il n'y en a pas.
## Limites : moyenne d'au plus MEAN_MAX_MS, 95e centile d'au plus P95_MAX_MS ; au
## retour, pire image d'au plus RETURN_MAX_MS ; suivis, FED_MEAN_MAX_MS et
## FED_P95_MAX_MS (une image dure 16,7 ms).
## Au-delà : replis (plafond 96, décision à 1 Hz), qui sont des constantes de
## WS. Code de sortie 0 = dans les limites.

const BENCH_WORLD := "__banc_betes"
const MEAN_MAX_MS := 1.0
const P95_MAX_MS := 3.0
const RETURN_MAX_MS := 8.0
const RETURN_FRAMES := 240
const FED_MEAN_MAX_MS := 2.0
const FED_P95_MAX_MS := 6.0
const FED_FRAMES := 1800
const DELTA := 1.0 / 60.0
## Images de mise en route (non comptées dans la moyenne), puis mesurées.
const WARM_FRAMES := 900
const DEFAULT_FRAMES := 3600
## Joueurs dispersés : au moins autant de blocs entre deux départs.
const SPREAD := 280.0
## Rapports de position (10 par seconde) et changement d'allure (images).
const REPORT_EVERY := 6
const LEG_FRAMES := 420
## Allures tour à tour (blocs/s) : pas, course, arrêt, vol (Balade).
const PACES: Array[float] = [WS.PLAYER_WALK_SPEED, WS.PLAYER_SPRINT_SPEED, 0.0, WS.PLAYER_FLY_SPEED]
## Radeaux dans le monde, et combien d'entre eux naviguent (à pleine vitesse,
## en virant doucement).
const RAFTS := 30
const SAILING := 2
const RAFT_YAW_SPEED := 0.2

var _seed := 123456789
var _frames := DEFAULT_FRAMES
var _awake := WS.ANIMAL_AWAKE_MAX
var _think := WS.ANIMAL_THINK_INTERVAL
var _rafts := RAFTS
var _sailing := SAILING


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var v := arg.get_slice("=", 1)
		if arg.begins_with("--seed="):
			_seed = int(v)
		elif arg.begins_with("--frames="):
			_frames = maxi(60, int(v))
		elif arg.begins_with("--awake="):
			_awake = maxi(1, int(v))
		elif arg.begins_with("--think="):
			_think = maxf(0.1, float(v))
		elif arg.begins_with("--rafts="):
			_rafts = maxi(0, int(v))
		elif arg.begins_with("--sailing="):
			_sailing = maxi(0, int(v))
	_run.call_deferred()


func _run() -> void:
	_remove_world()
	var world := World.new()
	root.add_child(world)
	var server := GameServer.new()
	server.world = world
	root.add_child(server)
	server.set_physics_process(false)
	if server.start(BENCH_WORLD, _seed) != OK:
		printerr("Banc : le monde ne s'ouvre pas (%s)" % server.start_error)
		quit(1)
		return
	var keeper := server.animal_keeper
	keeper.awake_max = _awake
	keeper.think_interval = _think
	server.set_world_time(0.5) # midi
	_place_players(server)
	_place_rafts(server)
	var cold := _simulate(server, WARM_FRAMES, 0)
	keeper.decisions_made = 0
	var wakes := keeper.wakes
	var columns := keeper.ground.columns_computed
	var rafts_read := keeper.ground.rafts_read
	var times := _simulate(server, _frames, WARM_FRAMES)
	var stats := _stats(times[0])
	var seconds := _frames * DELTA
	print("Banc des bêtes : seed %d, %d joueurs, plafond %d, une décision toutes les %.1f s, %d images (%.0f s de jeu)" % [
		_seed, server.players.size(), _awake, _think, _frames, seconds])
	print("  processeur : %s, Godot %s" % [OS.get_processor_name(), Engine.get_version_info()["string"]])
	print("  par image physique : moyenne %.3f ms (au plus %.1f), 95e centile %.3f ms (au plus %.1f), 99e %.3f, pire %.3f" % [
		stats["mean"], MEAN_MAX_MS, stats["p95"], P95_MAX_MS, stats["p99"], stats["max"]])
	print("  bêtes éveillées : %.0f en moyenne, %d au plus ; %.0f décisions/s ; %d troupeaux réveillés" % [
		times[1], times[2], keeper.decisions_made / seconds, keeper.wakes - wakes])
	print("  sol : %d colonnes en mémoire, %.2f colonnes nouvelles par image (au plus %d)" % [
		keeper.ground.cached_count(), float(keeper.ground.columns_computed - columns) / _frames, times[3]])
	_print_snapshots(server)
	print("  radeaux : %d, dont %d naviguent ; %.2f relevés par image" % [
		server.vehicles.rafts.size(), mini(_sailing, _rafts), float(keeper.ground.rafts_read - rafts_read) / _frames])
	var c := _stats(cold[0])
	print("  mise en route (%d images, réveil à froid) : moyenne %.3f ms, 95e centile %.3f ms, pire %.3f ms" % [
		WARM_FRAMES, c["mean"], c["p95"], c["max"]])
	var nodes := keeper.path_nodes
	var fed := _feed_all(server)
	var followed := _simulate(server, FED_FRAMES, WARM_FRAMES + _frames, true)
	var f := _stats(followed[0])
	print("  %d bêtes nourries qui suivent (%d images) : moyenne %.3f ms (au plus %.1f), 95e centile %.3f ms (au plus %.1f), 99e %.3f, pire %.3f ; %.1f colonnes dépliées par image (au plus %d)" % [
		fed, FED_FRAMES, f["mean"], FED_MEAN_MAX_MS, f["p95"], FED_P95_MAX_MS, f["p99"], f["max"],
		float(keeper.path_nodes - nodes) / FED_FRAMES, WS.ANIMAL_PATH_PER_FRAME])
	var back := _come_back(server)
	print("  retour près d'une place d'accueil bâtie : pire image %.3f ms (au plus %.1f)" % [back, RETURN_MAX_MS])
	var ok: bool = stats["mean"] <= MEAN_MAX_MS and stats["p95"] <= P95_MAX_MS and back <= RETURN_MAX_MS \
		and fed > 0 and f["mean"] <= FED_MEAN_MAX_MS and f["p95"] <= FED_P95_MAX_MS
	print("Porte de décision (§2.3) : %s" % ("dans les limites" if ok else "DÉPASSÉE"))
	server.shutdown()
	server.free()
	world.free()
	_remove_world()
	quit(0 if ok else 1)


## Coût et poids des instantanés, un envoi à tous les joueurs à la fois.
func _print_snapshots(server: GameServer) -> void:
	const SENDS := 200
	var bytes := 0
	var largest := 0
	var t0 := Time.get_ticks_usec()
	for i in SENDS:
		for id: int in server.players:
			var size := server.animal_keeper.snapshot_for(server.players[id]).size()
			bytes += size
			largest = maxi(largest, size)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / SENDS
	print("  instantanés : %.3f ms par envoi à %d joueurs (%.0f par seconde), %.0f octets par joueur en moyenne, %d au plus ; %.1f Ko/s en tout" % [
		ms, server.players.size(), WS.ANIMAL_SYNC_RATE, float(bytes) / SENDS / server.players.size(), largest,
		float(bytes) / SENDS * WS.ANIMAL_SYNC_RATE / 1024.0])


## Un seul joueur s'éloigne du départ, une planche est posée à deux blocs de
## l'ancre du troupeau d'accueil, puis il revient : pire image du retour (ms).
func _come_back(server: GameServer) -> float:
	var keeper := server.animal_keeper
	var p: ServerPlayer = server.players[1]
	server.players.clear()
	server.players[1] = p
	var now_ms := int((WARM_FRAMES + _frames + FED_FRAMES) * DELTA * 1000.0) + 10000
	var worst := 0.0
	for leg: Array in [[Vector3(WS.WORLD_SIZE * 0.25, 80, WS.WORLD_SIZE * 0.25), false], [server.spawn_point, true]]:
		p.position = leg[0]
		p.start_tracking(now_ms)
		for f in RETURN_FRAMES:
			now_ms += 17
			var t0 := Time.get_ticks_usec()
			keeper.step(DELTA, now_ms)
			if leg[1]:
				worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		if not leg[1]:
			var anchor: Vector3i = keeper._welcome["anchor"]
			server.world.edits.set_block(anchor + Vector3i(2, 0, 0), Blocks.PLANKS, Blocks.AIR)
	if not keeper._welcome_awake():
		printerr("Banc : le troupeau d'accueil ne s'est pas réveillé ailleurs")
	return worst


## Chaque joueur va au troupeau à pied le plus proche de lui et en nourrit toutes les
## bêtes. Rend le nombre de bêtes nourries.
func _feed_all(server: GameServer) -> int:
	var keeper := server.animal_keeper
	var fed := {}
	for id: int in server.players:
		var p: ServerPlayer = server.players[id]
		var best: AnimalKeeper.Herd = null
		for k: String in keeper.herds:
			var h: AnimalKeeper.Herd = keeper.herds[k]
			if h.beasts[0].moves != AnimalGround.Moves.SWIM and not fed.has(k) and (best == null
					or _to_herd(p, h) < _to_herd(p, best)):
				best = h
		if best == null:
			continue
		p.position = best.beasts[0].pos + Vector3(2.0, 0.0, 0.0)
		# Déjà fait un bout de chemin ensemble : le banc n'a personne à qui l'annoncer.
		p.journal.note(Journal.ETAPES, Journal.ANIMAL_FOLLOWS, {})
		for b in best.beasts:
			keeper._feed(p, b)
		fed[best.key] = best.beasts.size()
	return fed.values().reduce(func(a: int, b: int) -> int: return a + b, 0)


func _to_herd(p: ServerPlayer, h: AnimalKeeper.Herd) -> float:
	return h.center.distance_to(Vector2(p.position.x, p.position.z))


## Joueurs dispersés : chacun près d'un troupeau, à SPREAD blocs ou plus des
## autres (le premier au point d'arrivée).
func _place_players(server: GameServer) -> void:
	var places: Array[Vector3] = [server.spawn_point]
	for h in HerdSites.all_herds(server.world.shape, server.spawn_point):
		if places.size() >= WS.MAX_PLAYERS:
			break
		var a: Vector3i = h["anchor"]
		var p := Vector3(a.x + 6.5, a.y, a.z + 0.5)
		if places.all(func(q: Vector3) -> bool: return Vector2(p.x - q.x, p.z - q.z).length() >= SPREAD):
			places.append(p)
	for i in places.size():
		var sp := ServerPlayer.new(i + 1, "Banc %d" % i, "")
		sp.position = places[i]
		sp.start_tracking(0)
		server.players[i + 1] = sp


## [durées (ms), bêtes éveillées en moyenne, au plus, colonnes nouvelles au
## plus par image]. `led` : chacun au pas, assez près pour être suivi.
func _simulate(server: GameServer, frames: int, first: int, led := false) -> Array:
	var keeper := server.animal_keeper
	var times := PackedFloat32Array()
	var awake_sum := 0.0
	var awake_max := 0
	var columns_max := 0
	for f in range(first, first + frames):
		var now_ms := int(f * DELTA * 1000.0)
		if f % REPORT_EVERY == 0:
			for id: int in server.players:
				_walk(server.players[id], id, f, now_ms, led)
		server.world_time += DELTA / WS.DAY_LENGTH
		_sail(server)
		var columns := keeper.ground.columns_computed
		var t0 := Time.get_ticks_usec()
		keeper.step(DELTA, now_ms)
		times.append((Time.get_ticks_usec() - t0) / 1000.0)
		columns_max = maxi(columns_max, keeper.ground.columns_computed - columns)
		awake_sum += keeper.awake_count()
		awake_max = maxi(awake_max, keeper.awake_count())
	return [times, awake_sum / frames, awake_max, columns_max]


## Le joueur avance (allure et direction par étapes, décalées entre joueurs).
func _walk(p: ServerPlayer, id: int, frame: int, now_ms: int, led := false) -> void:
	var leg := (frame + id * 97) / LEG_FRAMES
	var h := WorldFeatures.hash2(_seed, id, leg)
	var pace := PACES[0] if led else PACES[(leg + id) % PACES.size()]
	var step := Vector2.from_angle((h % 360) * TAU / 360.0) * pace * REPORT_EVERY * DELTA
	var to := WorldShape.clamp_to_world(p.position + Vector3(step.x, 0.0, step.y))
	p.accept_reported_position(to, now_ms)


## Radeaux posés sur l'eau, dispersés (tirés de la seed).
func _place_rafts(server: GameServer) -> void:
	var shape := server.world.shape
	var i := 0
	while server.vehicles.rafts.size() < _rafts:
		i += 1
		var h := WorldFeatures.hash2(_seed, i, 77)
		var c := Vector2i(h % WS.WORLD_SIZE, (h >> 12) % WS.WORLD_SIZE)
		if shape.surface_height(c.x, c.y) > WS.SEA_LEVEL - 2:
			continue
		var r := VehicleManager.RaftData.new()
		r.id = server.vehicles.rafts.size() + 1
		r.position = Vector3(c.x + 0.5, Raft.float_height(), c.y + 0.5)
		r.yaw = float(h % 360) * TAU / 360.0
		server.vehicles.rafts[r.id] = r


## Les premiers radeaux naviguent, en rond (sans collision : seul compte ce
## qu'il en coûte aux bêtes de les relever).
func _sail(server: GameServer) -> void:
	for id in range(1, mini(_sailing, _rafts) + 1):
		var r: VehicleManager.RaftData = server.vehicles.rafts[id]
		r.yaw = wrapf(r.yaw + RAFT_YAW_SPEED * DELTA, -PI, PI)
		r.position = WorldShape.clamp_to_world(r.position + Raft.forward_of(r.yaw) * WS.RAFT_SPEED * DELTA)


func _stats(times: PackedFloat32Array) -> Dictionary:
	var sum := 0.0
	for t in times:
		sum += t
	var sorted := times.duplicate()
	sorted.sort()
	return {"mean": sum / times.size(), "p95": sorted[int(sorted.size() * 0.95)], "p99": sorted[int(sorted.size() * 0.99)],
		"max": sorted[-1]}


func _remove_world() -> void:
	var dir := WorldSave.world_dir(BENCH_WORLD)
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		for file in DirAccess.get_files_at(dir.path_join(sub)):
			DirAccess.remove_absolute(dir.path_join(sub).path_join(file))
		DirAccess.remove_absolute(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)
