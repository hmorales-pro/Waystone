extends RefCounted
## Tests du vent et de la voile (jalon 11, étape a4), appelés par tests/run_tests.gd
## dont ils emploient les outils (`t`), avec la mer et le radeau d'essai de
## tests/raft_build_tests.gd (`b`). Mêmes options : --only=radeau.

const P := Blocks.PLANKS
## Voiles -> vitesse (blocs/s) de face ou de travers, et dans le dos (plan §4.1 h).
const SPEEDS := {0: [5.0, 5.0], 1: [6.5, 8.5], 2: [7.12, 9.95], 3: [7.6, 10.0], 5: [7.6, 10.0]}

var t: Object
var b: Object
var v: Object


func _init(tests: Object) -> void:
	t = tests
	b = load("res://tests/raft_build_tests.gd").new(tests)
	v = b.v


func run() -> void:
	t._test("radeau à voile : le vent (pur, sans saut, borné, nommé)", _test_wind)
	t._test("radeau à voile : dresser une voile (cases libres, mât, arche)", _test_raft_sail_rules)
	t._test("radeau à voile : vitesses, selon les voiles et le vent", _test_raft_sail_speeds)
	t._test("radeau à voile : les bêtes jugent un passager sur le pont", _test_animals_raft_speed)
	t._test("radeau à voile : la toile, ses largeurs, ses faces", _test_raft_sail_mesh)
	t._test("radeau à voile : herbe, eau et nuages vont avec le vent, sans saut", _test_wind_look)
	await t._test_async("radeau à voile en partie : barre, voile gonflée, vent dit au barreur", _test_raft_sail_play)


func _test_wind() -> void:
	var s: int = t.TEST_SEED
	t.check(Wind.at(s, 3.21) == Wind.at(s, 3.21) and Wind.at(s, 3.21) != Wind.at(s + 1, 3.21) and Wind.at(s, 3.21) != Wind.at(s, 3.21, 1),
		"même seed, même heure, même bande : même vent ; sinon un autre")
	# Continu : dix jours, une seconde après l'autre ; et il finit par tourner.
	var second := 1.0 / WS.DAY_LENGTH
	var turn := 0.0
	var jump := 0.0
	var least := INF
	var most := 0.0
	var gone := 0.0
	var seen := {}
	var last := Wind.at(s, 0.0)
	for i in range(1, int(10.0 * WS.DAY_LENGTH)):
		var w := Wind.at(s, i * second)
		jump = maxf(jump, absf(last.angle_to(w)))
		gone += last.angle_to(w)
		turn = maxf(turn, absf(gone))
		least = minf(least, w.length())
		most = maxf(most, w.length())
		seen[Wind.name_of(w)] = true
		last = w
	t.check(jump < 0.01 and turn > TAU, "sans saut (%.4f rad au plus en 1 s), plus d'un tour en dix jours (%.1f)" % [jump, turn / TAU])
	t.check(least >= WS.WIND_FORCE_MIN - 0.001 and most <= 1.001 and seen.size() == 8, "force de %.2f à %.2f, les huit vents" % [least, most])
	# D'une seed à l'autre : tous les vents au départ, et il tourne dans les deux sens.
	var first := {}
	var ways := {}
	for i in 60:
		first[Wind.name_of(Wind.at(i, 0.3))] = true
		var a := 0.0
		for k in 40:
			a += Wind.at(i, k * 0.1).angle_to(Wind.at(i, (k + 1) * 0.1))
		ways[signf(a)] = true
	t.check(first.size() == 8 and ways.size() == 2, "d'une seed à l'autre, tout change (%d vents, %d sens)" % [first.size(), ways.size()])
	# Une traversée de cinq minutes garde à peu près son vent.
	var worst := 0.0
	for i in 200:
		var at := i * 0.173
		worst = maxf(worst, absf(Wind.at(s + i, at).angle_to(Wind.at(s + i, at + 300.0 * second))))
	t.check(worst < deg_to_rad(65.0), "en cinq minutes, il tourne de %.0f° au plus" % rad_to_deg(worst))
	t.check(Wind.name_of(Vector2(1, 0)) == "vent d'ouest" and Wind.name_of(Vector2(0, 1)) == "vent du nord"
		and Wind.name_of(Vector2(-0.3, 0.0)) == "vent d'est" and Wind.name_of(Vector2(-1, -1)) == "vent du sud-est", "nommé d'où il vient (nord : -z)")
	var north := Vector2(0, -1)
	t.check(is_equal_approx(Wind.favor(north, 0.0), 1.0) and is_equal_approx(Wind.favor(north, PI), -1.0) and absf(Wind.favor(north, PI / 2.0)) < 0.001
		and Wind.hold_of(1.0) == Wind.BEHIND and Wind.hold_of(0.0) == Wind.ACROSS and Wind.hold_of(-1.0) == Wind.AHEAD and Wind.favor(Vector2.ZERO, 1.0) == 0.0,
		"cap au nord, vent vers le nord : dans le dos")
	var never_less := true
	for n in 6:
		for c in range(-10, 11):
			var boost := Wind.sail_boost(n, c / 10.0)
			never_less = never_less and boost >= 0.0 and boost <= WS.SAIL_BOOST_MAX and (n == 0 or boost >= Wind.sail_boost(n - 1, c / 10.0))
	t.check(never_less, "une voile de plus n'enlève jamais rien, même face au vent")


func _test_raft_sail_rules() -> void:
	var up := Vector3i.UP
	var mast := Vector3i(1, 1, 0)
	var s := RaftShape.original()
	t.check(s.sails == 0 and s.place_refusal(mast, false, Blocks.SAIL) == "" and s.place_refusal(Vector3i(3, 0, 0), false, Blocks.SAIL) != ""
		and s.place_refusal(Vector3i(3, 0, 0), false, P) == "", "un mât se dresse sur le pont, pas au ras de l'eau")
	# Un toit trop bas ; assez haut.
	for high: int in [1, 2, 3, 4]:
		var cells: Dictionary = s.cells.duplicate()
		cells[mast + up * high] = P
		var why := RaftShape.of(cells).place_refusal(mast, false, Blocks.SAIL)
		t.check((why == "") == (high > 3), "un bloc à %d au-dessus : « %s »" % [high, why])
		t.check(high > 3 or (why.contains("3 cases libres") and RaftShape.of(cells).place_refusal(mast, false, P) == ""), "la raison est dite ; des planches y vont")
	var rigged: Dictionary = s.cells.duplicate()
	rigged[mast] = Blocks.SAIL
	rigged[Vector3i(0, 1, 0)] = P
	rigged[Vector3i(0, 2, 0)] = P
	rigged[Vector3i(0, 3, 0)] = P
	rigged[Vector3i(0, 4, 0)] = P
	rigged[Vector3i(0, 5, 0)] = P
	var r := RaftShape.of(rigged)
	t.check(r.sails == 1 and r.sail_cells == [mast] and r.place_refusal(mast + up) == "il y a une voile ici" and r.place_refusal(mast + up * 3) == "il y a une voile ici"
		and r.place_refusal(mast + up * 4) == "", "sa place reste libre sur trois cases, pas au-dessus")
	t.check(r.break_refusal(mast) == "", "elle se reprend")
	# Le mât demande sa hauteur : il ne passe pas sous une arche où un pont passe.
	var plain: Dictionary = s.cells.duplicate()
	plain[mast] = P
	var col := Vector2i(mast.x, mast.z)
	t.check(s.need_with(mast, Blocks.SAIL) == r.needs[col] and s.need_with(mast) == RaftShape.of(plain).needs[col] and r.needs[col] == (1 << 6) - 1
		and RaftShape.of(plain).needs[col] == (1 << 3) - 1, "elle demande trois niveaux de plus qu'une planche")
	t.check(s.need_with(Vector3i(3, 4, 0), Blocks.SAIL) == 0b1110000, "un mât haut perché s'arrête au bord de la grille")
	# Le serveur : fabriquer, poser, reprendre.
	var all: Array = b._sea()
	var server: GameServer = all[0]
	var raft: VehicleManager.RaftData = all[1]
	var tom: ServerPlayer = b._sailor(server, 5, "Tom", Vector3(0, 1, 1))
	tom.inventory.add(P, 4)
	tom.inventory.add_entry("waystone:fleece", 3)
	tom.inventory.add(Blocks.LOG, 3)
	server._set_raft_block(raft, Vector3i(0, 1, 2), Blocks.WORKBENCH)
	t.check(server.handle_craft(5, "sail", 1) == "" and tom.inventory.has(Blocks.SAIL) and not tom.inventory.has_item("waystone:fleece"), "trois toisons, trois troncs, un établi : une voile")
	t.check(tom.journal.has(Journal.SAVOIR_FAIRE, "waystone:sail"), "elle entre au carnet")
	t.check(server.handle_raft_place(5, 1, mast, Blocks.SAIL) == "" and raft.shape.sails == 1 and not tom.inventory.has(Blocks.SAIL), "dressée à bord")
	t.check(server.handle_raft_place(5, 1, mast + up, P) == "il y a une voile ici", "rien dans la toile")
	t.check(server.handle_place(5, Vector3i(tom.position.floor()) + Vector3i(0, 1, 2), Blocks.SAIL) != "", "jamais à terre")
	t.check(server.handle_raft_break(5, 1, mast) == "" and tom.inventory.has(Blocks.SAIL) and raft.shape.sails == 0, "et reprise")
	b._close(server)


## Radeau d'essai avec `n` voiles, dressées de l'avant vers l'arrière.
func _rigged(n: int) -> Dictionary:
	var cells := Raft.make_structure().get_blocks().duplicate()
	for i in n:
		cells[[Vector3i(1, 1, 0), Vector3i(0, 1, 2), Vector3i(2, 1, 2), Vector3i(0, 1, 0), Vector3i(2, 1, 0)][i]] = Blocks.SAIL
	return cells


func _test_raft_sail_speeds() -> void:
	for n: int in SPEEDS:
		var vm := VehicleManager.new(null)
		vm.waters = v.Sea.new()
		var r: VehicleManager.RaftData = v._raft(vm, 1, _rigged(n), v.OFFING)
		for wind: Array in [[Vector2(0, 1), 0], [Vector2(1, 0), 0], [Vector2(0, -0.5), 1], [Vector2.ZERO, 0]]:
			vm.wind = wind[0]
			r.position = v.OFFING
			r.yaw = 0.0
			r.speed = 0.0
			var ms := 1000
			for i in 300:
				ms += 16
				r.throttle = 1.0
				r.last_input_ms = ms
				vm.step(1.0 / 60.0, ms)
			var want: float = SPEEDS[n][wind[1]]
			t.check(absf(r.speed - want) < 0.03, "%d voile(s), vent %s : %.2f blocs/s (%.2f)" % [n, wind[0], r.speed, want])
		t.check(r.state()[5] == (Raft.Pace.SAIL if n > 0 else Raft.Pace.ROW), "allure : %d" % r.state()[5])
		# À reculons, à la rame seule ; sans consigne, arrêté.
		var at := 60000
		for i in 300:
			at += 16
			r.throttle = -1.0
			r.last_input_ms = at
			vm.step(1.0 / 60.0, at)
		t.check(is_equal_approx(r.speed, -WS.RAFT_SPEED) and r.state()[5] == Raft.Pace.ROW, "marche arrière : la voile n'y fait rien")
		vm.step(1.0 / 60.0, at + 5000)
		t.check(r.state()[5] == Raft.Pace.REST, "personne ne barre : au repos")
		vm.rafts.clear()


func _test_animals_raft_speed() -> void:
	var p := ServerPlayer.new(5, "Passager", "")
	p.position = Vector3(500, 65, 500)
	p.start_tracking(1000)
	p.set_raft_position(1, Vector3(0, 1, 0))
	var now := 1000
	# Le radeau file à 10 blocs/s ; il se tient debout, puis marche, puis court.
	for walk: float in [0.0, WS.PLAYER_WALK_SPEED, WS.PLAYER_SPRINT_SPEED, 0.0]:
		var local := Vector3(0, 1, 0)
		for i in 20:
			now += 100
			local.x += walk * 0.1 * (1.0 if i % 4 < 2 else -1.0)
			p.accept_reported_position(p.position + Vector3(0, 0, -1.0), now)
			if walk == 0.0 and i % 3 == 0: # une action au même instant : sa position s'y joint
				p.accept_reported_position(p.position + Vector3(0, 0, -0.1), now)
			p.set_raft_position(1, local, "tom")
		t.check(absf(p.ground_speed(now) - walk) < 0.1 and AnimalBrain.is_calm(p.ground_speed(now)) == (walk < WS.PLAYER_SPRINT_SPEED),
			"à bord à 10 blocs/s, %.1f blocs/s sur le pont : %.2f, calme : %s" % [walk, p.ground_speed(now), AnimalBrain.is_calm(p.ground_speed(now))])
	# Il saute à terre et court : vu comme un coureur ; un autre, d'un radeau à l'autre.
	for i in 12:
		now += 100
		p.accept_reported_position(p.position + Vector3(WS.PLAYER_SPRINT_SPEED * 0.1, 0, 0), now)
		p.set_raft_position(0, Vector3.ZERO)
	t.check(absf(p.ground_speed(now) - WS.PLAYER_SPRINT_SPEED) < 0.1, "descendu, il court : %.2f" % p.ground_speed(now))
	p.start_tracking(now)
	p.set_raft_position(2, Vector3(1, 1, 1))
	p.set_raft_position(2, Vector3(9, 1, 1))
	t.check(p.ground_speed(now) == 0.0, "reposé à bord par le serveur : pas une course")


func _test_raft_sail_mesh() -> void:
	var one := _rigged(1)
	var mast := Vector3i(1, 1, 0)
	var wide := Vector2(VoileMesh.LARGE, VoileMesh.LARGE)
	t.check(VoileMesh.largeurs(one, mast) == wide, "seule : toute sa largeur")
	one[Vector3i(2, 2, 0)] = P
	var by_wall := VoileMesh.largeurs(one, mast)
	t.check(by_wall.x == wide.x and by_wall.y < 0.5, "contre un mur à tribord : elle s'y arrête (%s)" % by_wall)
	one.erase(Vector3i(2, 2, 0))
	one[Vector3i(-1, 1, 0)] = Blocks.SAIL
	t.check(VoileMesh.largeurs(one, mast).x < 1.0 and VoileMesh.largeurs(one, Vector3i(-1, 1, 0)).y < 1.0, "deux voiles côte à côte ne se mêlent pas")
	var mesh := VoileMesh.maillage(Vector2(VoileMesh.LARGE, 0.45))
	t.check(mesh == VoileMesh.maillage(Vector2(VoileMesh.LARGE, 0.45)) and mesh.get_surface_count() == 1, "un maillage par largeur, gardé")
	var a := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var kinds: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	t.check(points.size() / 3 < 1400, "%d triangles" % (points.size() / 3))
	var wrong := 0
	var out := 0
	for i in range(0, points.size(), 3):
		var n := (points[i + 2] - points[i]).cross(points[i + 1] - points[i])
		if kinds[i].x < 1.5 and n.length() > 0.00001 and n.dot(normals[i] + normals[i + 1] + normals[i + 2]) <= 0.0:
			wrong += 1
		for k in 3:
			out += int(not mesh.custom_aabb.grow(0.001).has_point(points[i + k]))
	t.check(wrong == 0 and out == 0, "bois tourné vers dehors (%d à l'envers), tout dans sa boîte (%d dehors)" % [wrong, out])
	# Le pied du mât, dans l'allure du jeu : un ouvrage, pas un cube.
	var work := OuvrageMesh.new()
	var left := work.construire_a_bord(_rigged(2), VisualSettings.allure())
	t.check(left.is_empty() and work.maillage(VisualSettings.allure(), true).get_surface_count() >= 1, "pied de mât dessiné par l'allure")
	var allure := Allure.new()
	t.check(allure.matiere_voile() == allure.matiere_voile() and (allure.matiere_voile() as ShaderMaterial).shader != null, "matière de base")


func _test_wind_look() -> void:
	# Nuages : une image relève l'autre sans que rien ne saute.
	var look: Script = load("res://client/allure/peint/allure.gd")
	var start: Array = look.nuages_a(0.0)
	t.check(start[0].x == 0.0 and start[0].y == 0.0 and start[1] == 0.0, "à l'arrivée : le ciel d'avant, une seule image")
	var jump := 0.0
	var double := 0
	var last: Array = start
	for i in range(1, 4000):
		var now: Array = look.nuages_a(i * 0.0004)
		# Ce qu'on voit : la première image, ou la seconde quand elle a pris le dessus.
		if now[0].y != last[0].y:
			jump = maxf(jump, absf(last[1] - 1.0) + absf(now[1]) + absf(now[0].y - last[0].w) + absf(now[0].x - last[0].z - 0.0004))
		else:
			jump = maxf(jump, absf(now[0].x - last[0].x - 0.0004) + maxf(0.0, absf(now[1] - last[1]) - 0.02))
		double += int(now[1] > 0.0)
		last = now
	t.check(jump < 0.001 and double < 4000 * 0.27, "relève sans saut (%.5f), deux lectures %d %% du temps" % [jump, double / 40])
	# Le vent tourne : ce qui traverse le pays ne glisse pas sous le joueur.
	var data := AllureDonnees.new()
	data.allure = Allure.new()
	var who := Node3D.new()
	t.root.add_child(who)
	who.global_position = Vector3(1500, 70, -900)
	data.player = who
	var here := Vector2(1500, -900)
	var reads := []
	for angle: float in [0.0, 0.4, 1.3, 1.31]:
		data.allure.vent = Vector2.from_angle(angle)
		data._vent(0.016)
		var w := data.allure.vent
		reads.append(Vector2(here.dot(w), here.dot(Vector2(-w.y, w.x))) + data._lieu)
	t.check(reads.all(func(r: Vector2) -> bool: return r.distance_to(reads[0]) < 0.01), "rafales et vagues tournent autour du joueur (%s)" % [reads])
	t.check(data._chemin.length() > 0.0 and data._chemin.length() < 0.1, "chemin de l'air (%s)" % data._chemin)
	who.free()
	data.free()


func _test_raft_sail_play() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	if player == null:
		t.check(false, "partie d'essai")
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var me := WS.SERVER_PEER_ID
	var center: Variant = v.open_sea(server.vehicles, 90.0)
	player.flying = true
	t._teleport(player, center + Vector3(0, 1, 0))
	server.handle_summon_raft(me, center, 0.0)
	var raft: Raft = game.rafts.values()[0]
	var r := server.vehicles.get_raft(raft.raft_id)
	server._set_raft_block(r, Vector3i(1, 1, 0), Blocks.SAIL)
	player.flying = false
	t._teleport(player, raft.global_transform * Vector3(0.0, 1.05, 0.9))
	var waited := 0
	while not raft.is_drawn() and waited < 300:
		await t.process_frame
		waited += 1
	t.check(raft.has_sails() and raft._sails.size() == 1, "la voile se dresse")
	var hud: Hud = game.hud
	await t._frames(10)
	t.check(not hud.wind_vane.visible, "sans barreur, rien n'est dit du vent")
	# Le vent dans le dos : on choisit l'heure et le cap.
	r.yaw = atan2(-server.vehicles.wind.x, -server.vehicles.wind.y)
	t.check(is_equal_approx(Wind.favor(server.vehicles.wind, r.yaw), 1.0), "cap au vent")
	server.handle_drive(me, raft.raft_id)
	await t._frames(20)
	t.check(player.driving_raft == raft and hud.wind_vane.visible and hud.wind_vane.text().begins_with("vent ") and hud.wind_vane.text().ends_with(Wind.BEHIND),
		"à la barre : « %s »" % hud.wind_vane.text())
	var said := Rect2(hud.wind_vane.global_position, hud.wind_vane.get_combined_minimum_size())
	var above := hud.top_left.get_children().filter(func(l: Control) -> bool: return l.visible and l.global_position.y > said.position.y)
	t.check(not said.intersects(Rect2(hud._hint.global_position, hud._hint.get_combined_minimum_size())) and above.is_empty(),
		"dit sous la piste, à l'écart de l'aide de la barre (%s)" % said)
	# Rien n'est redit tant que rien ne tourne : ni le cadran, ni la toile.
	var vane := WindVane.new()
	hud.add_child(vane)
	vane.visible = true
	vane.follow(Vector2(0.6, 0.0), 0.2)
	await t._frames(3)
	var redrawn := [0]
	vane._dial.draw.connect(func() -> void: redrawn[0] += 1)
	for i in 3:
		vane.follow(Vector2(0.6, 0.0), 0.2)
		await t.process_frame
	t.check(redrawn[0] == 0, "même vent, même cap : le cadran n'est pas refait (%d)" % redrawn[0])
	vane.follow(Vector2(0.6, 0.0), 0.5)
	await t._frames(2)
	t.check(redrawn[0] == 1, "le cap tourne : il l'est une fois (%d)" % redrawn[0])
	vane.free()
	raft._set_sails()
	var told := raft._sail_told
	raft._set_sails()
	t.check(is_same(raft._sail_told, told), "ni la toile, si le vent la tient pareil")
	t.check(hud.wind_vane._label.theme_type_variation == UiStyle.WORLD_LABEL, "écrit sur le monde comme l'heure et la piste")
	var slack: float = raft._sail_state[0]
	Input.action_press("move_forward")
	for i in 200:
		await t.physics_frame
	t.check(raft.pace == Raft.Pace.SAIL and r.speed > 7.5 and raft._sail_state[0] > 0.9 and slack < 0.3 and absf(raft._sail_state[1]) < 0.1,
		"elle se gonfle et pousse : %.1f blocs/s, gonflée %.2f (avant : %.2f), vergue %.2f" % [r.speed, raft._sail_state[0], slack, raft._sail_state[1]])
	Input.action_release("move_forward")
	for i in 260:
		await t.physics_frame
	t.check(raft.pace == Raft.Pace.REST and raft._sail_state[0] < 0.2 and r.speed == 0.0, "lâchée, elle retombe (%.2f)" % raft._sail_state[0])
	# De travers : la vergue tourne vers lui.
	r.yaw += PI / 2.0
	Input.action_press("move_forward")
	for i in 200:
		await t.physics_frame
	t.check(absf(raft._sail_state[1]) > 0.55 and raft._sail_state[0] < 0.6 and r.speed > 6.0 and hud.wind_vane.text().ends_with(Wind.ACROSS),
		"de travers : vergue %.2f, gonflée %.2f, « %s »" % [raft._sail_state[1], raft._sail_state[0], hud.wind_vane.text()])
	Input.action_release("move_forward")
	t._stop_game()
	await t.process_frame
	t._cleanup_test_world()
