extends RefCounted
## Tests de « en main et sur soi » (jalon 11, lot 11c) : des objets dans la barre et dans la
## main, appelés par tests/run_tests.gd dont ils emploient les outils (`t`).
## --only=en main.

const AXE := "waystone:axe"
const TART := "waystone:berry_tart"
const BERRIES := "waystone:berries"
const FEATHER := "waystone:feather"
const GLASS := "waystone:spyglass"
const UNKNOWN := "pack:boussole"
const LAMP := "waystone:pocket_lantern"
const BOOTS := "waystone:walking_boots"
const Corps := preload("res://tests/terre_corps.gd")

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("en main : une barre de blocs et d'objets, lue, rangée, réécrite", _test_hotbar_mixed)
	t._test("en main : ce que l'on tient, montré seulement si on l'a", _test_held)
	t._test("en main : un outil dans la barre ou dans le sac sert pareil", _test_tool_in_bag)
	t._test("en main : une forme par objet, la même chez soi et chez les autres", _test_item_shapes)
	t._test("en main : dans le poing, dans la paume, jusqu'à la bouche", _test_hold_item)
	t._test("en main : la longue-vue, sa recette et son image", _test_spyglass)
	t._test("sur soi : une pièce par place, gardée et rendue telle quelle", _test_equipment)
	t._test("sur soi : lanterne et bottes se voient, sans rien d'autre", _test_equipment_mesh)
	await t._test_async("sur soi : les bottes montent un bloc, pas deux, ni un bord", _test_auto_step)
	await t._test_async("sur soi : avec les bottes, on ne grimpe pas sur les meubles, même de biais", _test_furniture)
	await t._test_async("sur soi : avec les bottes, une pente se monte au pas, sans sautiller", _test_slope)
	await t._test_async("sur soi : ce qu'on n'a plus ne se porte plus, et un flot de demandes ne coûte rien", _test_worn_told)
	await t._test_async("sur soi, à bord : une marche du pont, jamais le bastingage", _test_raft_edge)
	await t._test_async("sur soi, en partie : le sac, la lumière, le retour", _test_worn_play)
	await t._test_async("en main, en partie : la barre, le clic droit, le sac", _test_play)


func _test_hotbar_mixed() -> void:
	# Une barre d'avant : mêmes cases, et réécrite au même mot près.
	var old := ["waystone:stone", "waystone:air", "waystone:mud", "waystone:planks", "waystone:air", "waystone:air", "waystone:air",
		"waystone:air", "waystone:totem"]
	var bar := Hotbar.sanitize(old)
	t.check(bar == [Blocks.STONE, 0, Blocks.MUD, Blocks.PLANKS, 0, 0, 0, 0, Blocks.TOTEM] and Hotbar.to_save(bar, {}) == old, "une barre d'avant s'ouvre pareille")
	# Blocs, objets, doublon, matière, inconnu, objet au totem.
	var raw := [AXE, Blocks.STONE, AXE, FEATHER, UNKNOWN, TART, 9999.0, null, AXE]
	bar = Hotbar.sanitize(raw)
	t.check(bar == [AXE, Blocks.STONE, 0, 0, 0, TART, 0, 0, Blocks.TOTEM], "chaque chose une fois, le totem en 9 (%s)" % [bar])
	var unknown := Hotbar.unknown_entries(raw)
	t.check(unknown == {3: FEATHER, 4: UNKNOWN, 6: 9999, 7: null}, "ce qui ne se tient pas ici est gardé à part (%s)" % unknown)
	var saved := Hotbar.to_save(bar, unknown)
	t.check(saved[0] == AXE and saved[3] == FEATHER and saved[4] == UNKNOWN and saved[5] == TART
		and Hotbar.to_save(Hotbar.sanitize(saved), Hotbar.unknown_entries(saved)) == saved, "réécrite, stable (%s)" % [saved])
	# Un jeu d'avant ce lot : aucun objet dans la barre, il les garde sans les lire.
	var before := Hotbar.sanitize(saved, {})
	t.check(before == [0, Blocks.STONE, 0, 0, 0, 0, 0, 0, Blocks.TOTEM]
		and Hotbar.to_save(before, Hotbar.unknown_entries(saved, {})) == saved, "aller-retour par un jeu qui ne connaît pas ces objets")
	# Ranger, échanger, vider ; jamais une matière, ni rien au totem.
	var h := Hotbar.new()
	t.check(h.assign(4, AXE) and h.find(AXE) == 4 and not h.assign(4, AXE), "la hache en 5")
	t.check(h.assign(0, AXE) and h.slots[0] == AXE and h.slots[4] == Blocks.STONE, "échangée avec la pierre")
	t.check(not h.assign(1, FEATHER) and not h.assign(1, UNKNOWN) and not h.assign(Hotbar.TOTEM_SLOT, AXE) and not h.assign(1, null), "ni matière, ni inconnu, ni au totem")
	t.check(h.assign(0, Blocks.AIR) and h.find(AXE) < 0 and Hotbar.DEFAULT[0] == Blocks.STONE, "ôtée, sans toucher à la barre par défaut")
	# Rien ne s'y range tout seul ; un objet épuisé laisse sa case à un bloc nouveau, pas un autre.
	var inv := Inventory.new()
	inv.add_item(AXE)
	inv.add_item(TART)
	h = Hotbar.new()
	t.check(not h.auto_fill(inv) and h.slots == Hotbar.DEFAULT, "une hache et une tourte dans le sac : la barre ne bouge pas")
	h.slots = [AXE, TART, BERRIES, Blocks.STONE, Blocks.DIRT, Blocks.GRASS, Blocks.SAND, Blocks.LOG, Blocks.TOTEM]
	for id: int in [Blocks.STONE, Blocks.DIRT, Blocks.GRASS, Blocks.SAND, Blocks.LOG]:
		inv.add(id)
	h.auto_fill(inv)
	inv.add(Blocks.GLASS)
	t.check(h.auto_fill(inv) and h.slots[0] == AXE and h.slots[1] == TART and h.slots[2] == Blocks.GLASS, "le verre prend la place des baies finies (%s)" % [h.slots])
	# Le fichier du joueur.
	var p := ServerPlayer.new(2, "Tom", "jeton")
	p.inventory.add_item(AXE)
	p.hotbar = Hotbar.sanitize([AXE, Blocks.STONE])
	p.hotbar_unknown = {3: UNKNOWN}
	var file: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	var back := ServerPlayer.new(2, "Tom", "jeton")
	back.load_dict(file)
	t.check(back.hotbar == p.hotbar and back.hotbar_unknown == {3: UNKNOWN} and back.to_dict()["hotbar"] == p.to_dict()["hotbar"], "barre du joueur relue (%s)" % [back.hotbar])


func _test_held() -> void:
	for e: Variant in [AXE, TART, BERRIES, Blocks.PLANKS, Blocks.TOTEM]:
		t.check(Items.same_entry(Hotbar.held_of(e), e), "se tient : %s" % [e])
	for e: Variant in [FEATHER, UNKNOWN, "", null, -1, 9999, NAN, [AXE], {"a": 1}, Blocks.WATER, true]:
		t.check(Items.same_entry(Hotbar.held_of(e), Blocks.AIR), "ne se tient pas : %s" % [e])
	var p := ServerPlayer.new(2, "Tom", "jeton")
	p.set_held_choice(AXE)
	t.check(Items.same_entry(p.held_choice, AXE) and Items.same_entry(p.held_entry(), Blocks.AIR), "une hache que l'on n'a pas : main vide")
	p.inventory.add_item(AXE)
	t.check(Items.same_entry(p.held_entry(), AXE) and Items.same_entry(p.network_state()[4], AXE), "on l'a : les autres la voient")
	p.set_held_choice(UNKNOWN)
	t.check(Items.same_entry(p.held_entry(), Blocks.AIR), "un objet inconnu : main vide")
	p.inventory.add_item(FEATHER)
	p.set_held_choice(FEATHER)
	t.check(Items.same_entry(p.held_entry(), Blocks.AIR), "une plume, qu'on a mais qui ne se tient pas : main vide")


## Ce qui se tient a sa forme à lui, reconnaissable à sa silhouette.
func _test_item_shapes() -> void:
	var seen := {}
	var sizes := []
	for key in Items.keys():
		if not Items.goes_in_bar(key):
			continue
		var mesh := ItemMesh.of(key)
		var n := PasseurMesh.mesh_triangles(mesh)
		sizes.append(n)
		t.check(n > 0 and n <= WS.MATTER_TRIANGLES_MAX and not seen.has(mesh) and mesh.surface_get_material(0) != null, "%s : %d triangles, une forme à lui" % [key, n])
		seen[mesh] = true
		var box := mesh.get_aabb()
		if ItemMesh.in_fist(key):
			t.check(box.size.x > 2.0 * box.size.y and box.position.x < 0.0 and box.end.x > 0.15, "%s : un manche dans le poing (%s)" % [key, box])
		else:
			t.check(AABB(Vector3.ONE * -0.55, Vector3.ONE * 1.1).encloses(box) and box.get_longest_axis_size() > 0.55, "%s : tient dans la paume (%s)" % [key, box])
	t.check(seen.size() >= 9 and ItemMesh.of(AXE) == ToolMesh.mesh(AXE) and ItemMesh.of(Blocks.STONE) == MatterMesh.mesh(Blocks.STONE), "le même maillage partout (%s)" % [sizes])
	t.check(ItemMesh.of(Blocks.AIR) == null and PasseurMesh.mesh_triangles(ItemMesh.of(UNKNOWN)) > 0 and not ItemMesh.in_fist(Blocks.PLANKS), "rien, un objet inconnu, un bloc")


func _test_hold_item() -> void:
	var arms := FirstPersonArms.new()
	arms.setup(Appearance.from_nickname("Yuki"))
	var settle := func(n: int = 20) -> void:
		for i in n:
			arms.update_motion(0.05, {})
	arms.set_held(AXE)
	settle.call()
	t.check(arms._tool.visible and not arms._held.visible and arms._tool.mesh == ItemMesh.of(AXE) and arms._hand_mesh.mesh == arms._fp_parts[ArmMesh.GRIP], "la hache dans le poing, sans geste")
	arms.play_gesture(WS.GESTURE_DIG)
	settle.call()
	t.check(arms._tool.visible and arms.tool == AXE, "un coup sans elle : elle reste")
	arms.play_gesture(WS.GESTURE_DIG, "waystone:pickaxe")
	settle.call(6)
	t.check(arms._tool.visible and arms.tool == "waystone:pickaxe", "sur la roche, la pioche du sac prend sa place")
	settle.call(30)
	t.check(arms._tool.visible and arms.tool == AXE, "puis la hache revient")
	arms.set_held(TART)
	settle.call()
	t.check(arms._held.visible and not arms._tool.visible and arms._hand_mesh.mesh == arms._fp_parts[ArmMesh.HOLD], "la tourte dans la paume")
	arms.play_gesture(WS.GESTURE_EAT)
	arms.set_held(Blocks.AIR)
	var seen := true
	for i in 7:
		arms.update_motion(0.1, {})
		seen = seen and arms._held.visible and arms._held_pivot.scale.is_equal_approx(Vector3.ONE)
	t.check(seen, "mangée jusqu'au bout, la dernière aussi")
	settle.call()
	t.check(not arms._held.visible and Items.same_entry(arms.held, Blocks.AIR), "puis la main est vide")
	arms.set_held(Blocks.STONE)
	settle.call()
	arms.play_gesture(WS.GESTURE_EAT)
	settle.call(8)
	t.check(not arms._held.visible, "une pierre ne se porte jamais à la bouche")
	arms.free()
	var p := Passeur.new()
	p.setup(Appearance.from_nickname("Tom"))
	var still := {"velocity": Vector3.ZERO, "on_ground": true}
	for e: Variant in [AXE, TART, Blocks.PLANKS]:
		p.set_held(e)
		for i in 20:
			p.update_motion(0.05, still)
		var up: Vector3 = p.joint_transform("hand_r").basis * p._held.basis.x.normalized()
		t.check(p.is_holding() and p._held.visible and p._held.mesh == ItemMesh.of(e) and (not ItemMesh.in_fist(e) or up.y > 0.5), "le Passeur tient %s (%s)" % [e, up])
	p.set_held(TART)
	p.play_gesture(WS.GESTURE_EAT)
	p.update_motion(0.05, still)
	p.set_held(Blocks.AIR)
	p.update_motion(0.3, still)
	t.check(p._held.visible and Items.same_entry(p.held, TART), "il finit sa bouchée")
	for i in 30:
		p.update_motion(0.05, still)
	p.set_held(Blocks.AIR)
	p.update_motion(0.05, still)
	t.check(not p._held.visible, "puis n'a plus rien")
	p.free()


func _test_spyglass() -> void:
	var r := Recipes.find("spyglass")
	t.check(r["out"] == GLASS and r["in"] == {Blocks.GLASS: 2, Blocks.PLANKS: 1} and Items.max_of(GLASS) == 1 and Items.goes_in_bar(GLASS), "deux verres, une planche")
	t.check(Items.act_of(GLASS) == WS.ITEM_ACT_LOOK_FAR and Items.act_of(TART) == WS.ITEM_ACT_EAT and Items.act_of(AXE) == "" and Items.act_of(UNKNOWN) == "", "un usage par objet")
	var warnings := []
	t.check(Items.item_def("pack:x", {"act": "pack:voler"}, warnings)["act"] == "" and warnings.size() == 1, "usage inconnu : aucun, avec un avertissement")
	for act: String in WS.ITEM_ACTS:
		t.check(BlockInteraction.USES.has(act), "usage « %s » : fait quelque chose" % act)
	t.check(is_equal_approx(CameraRig.far_fov(80.0, 0.0), 80.0) and is_equal_approx(CameraRig.far_fov(80.0, 1.0), WS.SPYGLASS_FOV), "de sa focale à celle de la longue-vue")
	var last := 81.0
	for i in 21:
		var fov := CameraRig.far_fov(80.0, i / 20.0)
		t.check(fov <= last, "sans à-coup")
		last = fov


## Retirer un objet de la barre ne change rien à ce que l'on peut faire.
func _test_tool_in_bag() -> void:
	var inv := Inventory.new()
	inv.add_item(AXE)
	inv.add_item("waystone:pickaxe")
	for id: int in [Blocks.LOG, Blocks.STONE, Blocks.DIRT]:
		var alone := ToolEffects.tool_for(inv, id)
		var h := Hotbar.new()
		h.assign(0, AXE)
		h.assign(1, "waystone:pickaxe")
		t.check(ToolEffects.tool_for(inv, id) == alone, "%s : le même outil, rangé ou pas (« %s »)" % [Blocks.get_display_name(id), alone])
	t.check(ToolEffects.tool_for(inv, Blocks.LOG) == AXE and ToolEffects.tool_for(inv, Blocks.DIRT) == "", "la hache pour le tronc, la main pour la terre")


## Un vrai clic au milieu de `on`, la souris venue de sa gauche (la case qui le porte).
func _click(on: Control) -> void:
	var at := on.get_global_rect().get_center()
	t.root.notify_mouse_entered()
	for from_left: float in [on.size.x, 0.0]:
		var move := InputEventMouseMotion.new()
		move.position = at + Vector2.LEFT * from_left
		t.root.push_input(move, true)
	for down: bool in [true, false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		press.position = at
		t.root.push_input(press, true)


func _test_play() -> void:
	for preset: String in [WS.RULES_DEFAULT, WS.RULES_VOYAGE]:
		var world: String = t.TEST_WORLD if preset == WS.RULES_DEFAULT else t.TEST_WORLD_VOYAGE
		t._remove_world(world)
		var player: Player = await t._start_game(world, preset)
		if player == null:
			t.check(false, "partie ouverte")
			return
		var game: Node = t._game
		var hand := player.interaction
		var me: ServerPlayer = game.server.get_player(WS.SERVER_PEER_ID)
		me.inventory.load_dict({"waystone:stone": 3, AXE: 1, BERRIES: 2, FEATHER: 1})
		game.server._send_inventory(me)
		await t._frames(2)
		t.check(hand.hotbar.find(AXE) < 0 and hand.hotbar.find(BERRIES) < 0, "%s : reçus, ils restent dans le sac" % preset)
		var hud: Hud = game.hud
		hand.select_slot(4)
		hud.open_bag()
		await t._frames(2)
		var bag: BagPanel = hud.bag_panel
		(bag.find_child("Provision_%s" % BagPanel.node_key(AXE), true, false) as Button).pressed.emit()
		hand.select_slot(5)
		t.check(bag.click_item(BERRIES) and not bag.click_item(FEATHER), "un clic les range ; une plume, non")
		await t._frames(1)
		t.check("touche 5" in t._label_texts(bag) and "2\ntouche 6" in t._label_texts(bag) and bag._clear_button.text == "Ôter « Baies » de la barre",
			"le sac dit leur touche (%s)" % [t._label_texts(bag)])
		if preset == WS.RULES_VOYAGE: # le ventre plein, une bouchée refusée ne range rien
			var headless_size: Vector2i = t.root.size
			t.root.size = Vector2i(1280, 720) # sans affichage, 64 pixels : aucun clic n'atteindrait le bouton
			hand.select_slot(4)
			await t._frames(3)
			var bar := hand.hotbar.slots.duplicate()
			var eaten := []
			var on_eat := func(_peer: int, key: String, refusal: String) -> void: eaten.append([key, refusal])
			game.server.eat_action.connect(on_eat)
			_click(bag.get_eat_button(BERRIES))
			t.check(eaten == [[BERRIES, GameServer.EAT_REFUSAL_FULL]] and hand.hotbar.slots == bar, "« Manger » ne touche pas à la barre (%s, %s)" % [eaten, hand.hotbar.slots])
			t.check(Items.same_entry(bag._hovered, BERRIES), "la case reste survolée sous le bouton (%s)" % [bag._hovered])
			game.server.eat_action.disconnect(on_eat)
			hand.hotbar.slots = bar
			t.root.size = headless_size
		bag.close_bag()
		await t._frames(2)
		hand.flush_hotbar_sync()
		t.check(me.hotbar == hand.hotbar.slots and hud.get_hotbar_counts()[4] == "" and hud.get_hotbar_counts()[5] == "2", "le serveur garde la barre ; l'outil ne se compte pas")
		var said: Array[String] = []
		var note := func(text: String) -> void: said.append(text)
		hand.refused.connect(note)
		hand.select_slot(4)
		t.check(hand.held_item() == AXE and hand.held_block() == Blocks.AIR and not hand.is_hand_empty() and not hand.can_place_held()
			and hud.get_slot_label_text() == "Hache", "la hache en main : rien à poser")
		t.check(not hand.press_place() and said.size() == 1 and "ne se pose pas" in said[0], "clic droit : on dit pourquoi (%s)" % [said])
		t.check(not hand.try_place() and said.size() == 1, "bouton gardé : une seule fois")
		await t.create_timer(WS.HELD_SYNC_DELAY * 2.0).timeout
		t.check(Items.same_entry(me.held_entry(), AXE), "le serveur sait qu'il la tient")
		hud.lessons.reset()
		await t._frames(2)
		t.check(not "manger" in str(hud.aim_gestures()), "la hache en main : rien à manger")
		hand.select_slot(5)
		await t._frames(2)
		t.check((Hud.EAT_HELP % "Baies" in str(hud.aim_gestures())) == (preset == WS.RULES_VOYAGE), "des baies en main : l'aide dit de les manger, en Voyage (%s)" % [hud.aim_gestures()])
		said.clear()
		if preset == WS.RULES_VOYAGE:
			for i in WS.LESSON_SUCCESSES:
				hand.press_place()
			t.check(me.inventory.get_item(BERRIES) == 2 and not hud.lessons.knows(GestureLessons.EAT), "le ventre plein : refusé, et l'aide n'en tient pas compte")
			me.body.appetite = 2.0
			t.check(hand.press_place() and me.inventory.get_item(BERRIES) == 1 and said.is_empty() and hud.lessons._done[GestureLessons.EAT] == 1, "Voyage : clic droit, une bouchée")
			t.check(not hand.try_place() and me.inventory.get_item(BERRIES) == 1, "bouton gardé : une seule")
			me.inventory.add_item(TART) # bien plus nourrissante : c'est pourtant ce qu'il tient qu'il mange
			game.server._send_inventory(me)
			me.last_eat_ms = -1
			hand.press_place()
			t.check(me.inventory.get_item(TART) == 1, "la tourte du sac reste au sac")
			me.inventory.remove_entry(TART)
			await t._frames(1)
			t.check(me.inventory.get_item(BERRIES) == 0 and hand.is_hand_empty() and hand.hotbar.find(BERRIES) == 5, "la dernière mangée : main vide, la case la garde")
		else:
			t.check(not hand.press_place() and me.inventory.get_item(BERRIES) == 2 and said.size() == 1 and "pas besoin de manger" in said[0] and not "bêtes" in said[0],
				"Balade : rien ne se mange, et on le dit ; sans bêtes ici, on n'en parle pas (%s)" % [said])
			var beasts := {}
			player.rules = WorldRules.new() # celles d'un monde qui a des bêtes
			for key: String in [BERRIES, "waystone:mushroom", "waystone:egg", "waystone:baked_egg", TART, "waystone:seed_cake"]:
				said.clear()
				hand._new_press()
				hand.use_item(key)
				beasts[key] = "bêtes" in str(said)
			t.check(beasts.keys().filter(func(k: String) -> bool: return beasts[k]) == [BERRIES, "waystone:mushroom"], "les bêtes : seulement pour ce qu'elles aiment (%s)" % beasts)
		# Un bloc pris va dans la main vide, pas à la place de la hache.
		hand.select_slot(4)
		hand.step_slot(1)
		t.check(hand.selected_slot == (5 if preset == WS.RULES_DEFAULT else Hotbar.TOTEM_SLOT), "la molette passe par les objets que l'on a (%d)" % hand.selected_slot)
		# La longue-vue : le temps du bouton gardé, chez soi seulement.
		me.inventory.add_item(GLASS)
		game.server._send_inventory(me)
		hand.select_slot(3)
		hand.assign_to_selected(GLASS)
		await t._frames(2)
		t.check(Hud.LOOK_FAR_HELP in str(hud.aim_gestures()), "la longue-vue en main : l'aide dit quoi en faire (%s)" % [hud.aim_gestures()])
		said.clear()
		var rig := player.camera_rig
		var own := player.camera.fov
		rig.set_preferred(CameraRig.Mode.THIRD)
		var press := InputEventAction.new()
		press.action = &"place_block"
		press.pressed = true
		Input.action_press("place_block")
		player.set_mouse_captured(true)
		hand._held_action = BlockInteraction.HELD_PLACE
		hand._unhandled_input(press)
		t.check(hand._held_action == BlockInteraction.HELD_NONE, "bouton pris par la longue-vue : passer à un bloc n'en pose aucun")
		await t.create_timer(WS.SPYGLASS_RAISE_TIME * 2.0).timeout
		t.check(rig.look_far == 1.0 and is_equal_approx(player.camera.fov, WS.SPYGLASS_FOV) and rig.mode == CameraRig.Mode.FIRST and rig.look_scale() < 0.3
			and not player.arms.visible and said.is_empty(), "bouton gardé : on voit loin (%s, %s, %s)" % [rig.look_far, player.camera.fov, said])
		hand.select_slot(0)
		await t.create_timer(WS.SPYGLASS_RAISE_TIME * 2.0).timeout
		t.check(rig.look_far == 0.0 and me.inventory.get_count(Blocks.STONE) == 3, "une pierre en main, bouton gardé : on ne voit plus loin, et rien n'est posé")
		hand.select_slot(3)
		await t._frames(3)
		t.check(rig.look_far == 0.0, "revenu à elle sans relâcher : il faut un nouvel appui")
		hand._unhandled_input(press)
		await t.create_timer(WS.SPYGLASS_RAISE_TIME * 2.0).timeout
		t.check(rig.look_far == 1.0 and hud.aim_gestures().is_empty(), "un nouvel appui : on revoit loin, sans aide devant l'œil")
		Input.action_release("place_block")
		await t.create_timer(WS.SPYGLASS_RAISE_TIME * 2.0).timeout
		t.check(rig.look_far == 0.0 and is_equal_approx(player.camera.fov, own) and rig.mode == CameraRig.Mode.THIRD and rig.look_scale() == 1.0, "relâché : comme avant")
		rig.set_preferred(CameraRig.Mode.FIRST)
		hud.lessons.reset()
		for i in WS.LESSON_SUCCESSES:
			hand.press_place() # à peine appuyé : il n'a rien vu
			await t._frames(2)
		t.check(Hud.LOOK_FAR_HELP in str(hud.aim_gestures()), "trois appuis trop brefs : l'aide dit encore de garder le bouton")
		for i in WS.LESSON_SUCCESSES:
			Input.action_press("place_block")
			hand.press_place()
			await t.create_timer(WS.SPYGLASS_RAISE_TIME * 2.0).timeout
			Input.action_release("place_block")
			await t.create_timer(WS.SPYGLASS_RAISE_TIME * 2.0).timeout
		t.check(not Hud.LOOK_FAR_HELP in str(hud.aim_gestures()), "vu loin trois fois : l'aide n'en dit plus rien")
		hand.refused.disconnect(note)
		await t._stop_game()
		t._remove_world(world)


func _test_equipment() -> void:
	var inv := Inventory.new()
	inv.add_item(LAMP)
	inv.add_item(BOOTS)
	inv.add_item(AXE)
	var both := {WS.EQUIP_BELT: LAMP, WS.EQUIP_FEET: BOOTS}
	t.check(Equipment.worn(both, inv) == both and Equipment.worn({WS.EQUIP_FEET: LAMP, WS.EQUIP_BELT: AXE, "pack:dos": BOOTS}, inv) == {}, "chaque pièce à sa place, et là seulement")
	t.check(Equipment.worn(both, Inventory.new()) == {} and Equipment.worn(null) == {} and Equipment.worn({WS.EQUIP_BELT: 4}) == {}, "rien sans l'avoir, ni d'illisible")
	t.check(not Items.goes_in_bar(LAMP) and not Items.goes_in_bar(BOOTS) and Hotbar.sanitize([LAMP])[0] == 0, "ce qui se porte ne va pas dans la barre")
	t.check(Equipment.light(both) == 0.85 and Equipment.climbs(both) and Equipment.light({WS.EQUIP_FEET: BOOTS}) == 0.0 and not Equipment.climbs({WS.EQUIP_BELT: LAMP}), "la lanterne éclaire, les bottes montent")
	var warnings := []
	var odd := Items.item_def("pack:x", {"wear": "pack:dos", "effect": "pack:voler", "light": "fort"}, warnings)
	t.check(odd["wear"] == "" and odd["effect"] == "" and odd["light"] == 0.0 and warnings.size() == 2, "place ou effet inconnu : aucun (%s)" % [warnings])
	for r: Array in [["pocket_lantern", {Blocks.LANTERN: 1, "waystone:shed_antler": 1}], ["walking_boots", {"waystone:fleece": 2}]]:
		t.check(Recipes.find(r[0])["in"] == r[1] and Recipes.find(r[0])["station"] == Recipes.STATION_BENCH, "%s : sa recette" % r[0])
	# Le fichier du joueur : aller-retour, inconnus gardés, rien d'écrit sans rien porter.
	var p := ServerPlayer.new(1, "Tom", "")
	t.check(not p.to_dict().has("equipment"), "rien porté : rien d'écrit")
	p.inventory.load_dict({LAMP: 1, BOOTS: 1})
	var saved := {WS.EQUIP_BELT: LAMP, WS.EQUIP_FEET: "pack:palmes", "pack:dos": "pack:cape"}
	var d := p.to_dict()
	d["equipment"] = saved
	var q := ServerPlayer.new(1, "Tom", "")
	q.load_dict(d)
	t.check(q.worn() == {WS.EQUIP_BELT: LAMP} and q.to_dict()["equipment"] == saved, "inconnus gardés, jamais montrés (%s)" % q.to_dict()["equipment"])
	q.equipment[WS.EQUIP_FEET] = BOOTS
	q.equipment_unknown.erase(WS.EQUIP_FEET)
	t.check(q.to_dict()["equipment"] == {WS.EQUIP_BELT: LAMP, WS.EQUIP_FEET: BOOTS, "pack:dos": "pack:cape"}, "remplacé par ce qu'il choisit")
	q.inventory.load_dict({LAMP: 1})
	t.check(q.worn() == {WS.EQUIP_BELT: LAMP} and q.network_entry()["equipment"] == q.worn(), "plus dans le sac : plus sur lui")
	d["equipment"] = "autre chose"
	q.load_dict(d)
	t.check(q.worn() == {} and q.to_dict()["equipment"] == "autre chose", "illisible : gardé tel quel")


func _test_equipment_mesh() -> void:
	var a := Appearance.from_nickname("Tom")
	t.check(not Appearance.sanitize(a.merged({Appearance.WORN: "waystone:boots"}), "Tom").has(Appearance.WORN), "jamais pris dans une apparence reçue")
	var bare := PasseurMesh.triangle_count(a, false)
	for piece: Array in [[LAMP, WS.EQUIP_BELT, "pelvis"], [BOOTS, WS.EQUIP_FEET, "shin"]]:
		var look := a.duplicate()
		look[Appearance.WORN] = Equipment.look({piece[1]: piece[0]})
		var more := (PasseurMesh.triangle_count(look, false) - bare) / (2 if piece[2] == "shin" else 1)
		t.check(more > 0 and more <= WS.EQUIP_TRIANGLES_MAX, "%s : %d triangles de plus" % [piece[0], more])
		t.check(PasseurMesh.triangle_count(look, true) == PasseurMesh.triangle_count(a, true), "%s : rien de plus au loin" % piece[0])
		t.check(PasseurMesh.parts(look, false)[piece[2]].get_aabb() != PasseurMesh.parts(a, false)[piece[2]].get_aabb(), "%s : sa silhouette change" % piece[0])
	PasseurMesh.release(a)
	var p := Passeur.new()
	p.setup(a)
	p.set_worn({WS.EQUIP_BELT: LAMP, WS.EQUIP_FEET: BOOTS})
	var dressed := p._look
	t.check(PasseurMesh.is_cached(dressed) and not PasseurMesh.is_cached(a) and p.appearance == a, "il les porte, l'ancien dessin est oublié")
	p.set_worn({})
	t.check(p._look.get(Appearance.WORN) == "" and not PasseurMesh.is_cached(dressed), "ôtées : comme avant")
	p.free()


## Le vrai corps, dans un sol qu'on creuse et qu'on bâtit (plus de lieux : tools/passages.gd).
func _test_auto_step() -> void:
	var world := World.new()
	world.shape = WorldShape.new(183137)
	world.edits = ChunkEdits.new()
	var corps := Corps.new(t, world)
	var flat := Corps.places(world.shape, 6, 0, 0)
	corps.boots = Boots.new()
	var one := await corps.walls(flat, 1, 1, false)
	t.check(one["bad"] >= one["n"] - 1, "un bloc : monté en marchant (%s)" % one)
	var said := {"deux blocs": await corps.walls(flat, 2, 1, false), "une fosse de deux blocs": await corps.pits(flat, 3, false),
		"un muret au bord du vide": await corps.parapets(flat)}
	for what: String in said:
		t.check(said[what]["bad"] == 0, "%s : jamais passé (%s)" % [what, said[what]])
	var stairs := await corps.stairs(flat, false)
	t.check(stairs["bad"] == 0, "un escalier : monté (%s)" % stairs)
	var slopes := await corps.slopes(Corps.places(world.shape, 12, 2, 4) + Corps.places(world.shape, 12, 4, 7))
	t.check(slopes["n"] >= 8 and slopes["bad"] == 0, "un versant : monté au pas, sans sautiller (%s)" % slopes)
	corps.boots.on = false
	var off := await corps.walls(flat, 1, 1, false)
	t.check(off["bad"] <= 1, "case décochée : on s'arrête (%s)" % off)
	corps.put_away()
	world.free()
	for id: int in [Blocks.WORKBENCH, Blocks.CAMPFIRE, Blocks.LANTERN, Blocks.BUNK, Blocks.TOTEM]:
		t.check(not Blocks.is_step(id), "%s : on s'en approche sans monter dessus" % Blocks.get_display_name(id))
	t.check(Blocks.is_step(Blocks.DIRT) and Blocks.is_step(Blocks.PLANKS) and Blocks.is_step(Blocks.CUT_STONE), "la terre, une planche : une marche")


func _test_worn_play() -> void:
	t._remove_world(t.TEST_WORLD)
	var player: Player = await t._start_game(t.TEST_WORLD, WS.RULES_DEFAULT)
	if player == null:
		t.check(false, "partie ouverte")
		return
	var game: Node = t._game
	var me: ServerPlayer = game.server.get_player(WS.SERVER_PEER_ID)
	var hud: Hud = game.hud
	hud.open_bag()
	await t._frames(1)
	var bag: BagPanel = hud.bag_panel
	t.check(not BagPanel.WORN_TITLE in t._label_texts(bag), "rien à porter : le sac n'en parle pas")
	me.inventory.load_dict({LAMP: 1, BOOTS: 1, "waystone:stone": 2})
	game.server._send_inventory(me)
	await t._frames(2)
	t.check(BagPanel.WORN_TITLE in t._label_texts(bag) and t._label_texts(bag).count(BagPanel.WORN_AWAY) == 2 and player.worn() == {}
		and not BagPanel.PROVISIONS_TITLE in t._label_texts(bag), "reçues : dans « Sur moi », pas mises toutes seules (%s)" % [t._label_texts(bag)])
	for key: String in [LAMP, BOOTS]:
		(bag.find_child("Provision_%s" % BagPanel.node_key(key), true, false) as Button).pressed.emit()
		await t._frames(2)
	t.check(me.worn() == {WS.EQUIP_BELT: LAMP, WS.EQUIP_FEET: BOOTS} and player.worn() == me.worn() and "à la ceinture" in t._label_texts(bag)
		and "aux pieds" in t._label_texts(bag) and me.inventory.get_item(LAMP) == 1, "un clic les met, elles restent dans le sac")
	var box := bag.find_child("Boots", true, false) as CheckBox
	var was: bool = player.boots.on
	box.button_pressed = not was
	t.check(player.boots.on != was, "la case règle les bottes")
	box.button_pressed = was
	t.check(game.server.handle_equip(1, WS.EQUIP_FEET, AXE) != "" and game.server.handle_equip(1, "pack:dos", LAMP) != "" and game.server.handle_equip(99, WS.EQUIP_FEET, "") != ""
		and me.worn().size() == 2, "le serveur refuse le reste")
	bag.close_bag()
	await t.create_timer(WS.NOTE_AFTER_CARD_DELAY + 0.3).timeout
	t.check(t._count_notifications("clique dessus") == 0, "déjà mises : on ne dit plus comment")
	# La nuit, elle éclaire autour de soi, et suit ; ce n'est une lumière pour aucune règle.
	game.server.world_time = 0.0
	game.sky.sync_time(0.0)
	await t._frames(3)
	var lights: BlockLights = game.block_lights
	lights.refresh()
	var own := lights.lit_sources().filter(func(s: BlockLights.Source) -> bool: return s.carrier == player.avatar)
	t.check(own.size() == 1 and lights.get_sources().is_empty() and lights.get_visible_count() == 1 and lights.get_halo_count() == 0, "une lampe, sur soi (%d)" % own.size())
	if own.size() == 1:
		var i := lights.lit_sources().find(own[0])
		t.check(lights._lights[i].position.distance_to(player.avatar.lamp_place()) < 0.2 and lights._lights[i].position.distance_to(player.global_position) < 1.6, "elle est là où il est")
	# Dix amis autour de lui, tous leur lanterne : pas plus de lampes que le réglage n'en veut.
	var friends: Array[Passeur] = [player.avatar]
	for k in 10:
		var other := Passeur.new()
		other.setup(Appearance.from_nickname("Ami %d" % k))
		other.set_worn({WS.EQUIP_BELT: LAMP})
		game.add_child(other)
		other.global_position = player.global_position + Vector3(2.0 + k, 0, 0)
		friends.append(other)
	var carriers := lights.carriers
	lights.carriers = func() -> Array[Passeur]: return friends
	var shown: Array[Passeur] = lights._lit_carriers()
	var most: int = VisualSettings.get_value("carried_lights")
	t.check(shown == friends.slice(0, 1 + most), "la sienne, et les %d plus proches (%d)" % [most, shown.size() - 1])
	lights.carriers = carriers
	for k in range(1, friends.size()):
		friends[k].free()
	# Un ami de la partie : ce qu'il porte arrive avec lui, puis change quand le serveur le dit.
	game.receive_player_joined({"id": 77, "nickname": "Ami", "state": [77, player.global_position + Vector3(2, 0, 0), 0.0, 0.0], "equipment": {WS.EQUIP_FEET: BOOTS}})
	var friend: Passeur = (game.remote_players[77] as RemotePlayer).avatar
	t.check(friend.worn == {WS.EQUIP_FEET: BOOTS} and lights._lit_carriers() == [player.avatar], "un ami arrive en bottes, sans lampe (%s)" % friend.worn)
	game.receive_player_equipment(77, {WS.EQUIP_BELT: LAMP})
	t.check(friend.worn == {WS.EQUIP_BELT: LAMP} and friend in game._passeurs(), "il met sa lanterne, ôte ses bottes : cela se voit (%s)" % friend.worn)
	game.receive_player_left(77)
	await t._stop_game()
	player = await t._start_game(t.TEST_WORLD, WS.RULES_DEFAULT)
	t.check(player != null and player.worn() == {WS.EQUIP_BELT: LAMP, WS.EQUIP_FEET: BOOTS}, "au retour, il les porte toujours")
	if player != null:
		player.toggle_worn(LAMP)
		await t._frames(2)
		t._game.block_lights.refresh()
		t.check(player.worn() == {WS.EQUIP_FEET: BOOTS} and t._game.block_lights.lit_sources().is_empty(), "ôtée : plus de lumière")
		await t._stop_game()
	t._remove_world(t.TEST_WORLD)


## Au bord d'un radeau, un muret d'un bloc retient aussi qui porte ses bottes : derrière,
## c'est l'eau.
func _test_raft_edge() -> void:
	t._remove_world(t.TEST_WORLD)
	var player: Player = await t._start_game(t.TEST_WORLD, WS.RULES_DEFAULT)
	if player == null:
		t.check(false, "partie ouverte")
		return
	var server: GameServer = t._game.server
	var center: Vector3 = preload("res://tests/vehicle_tests.gd").open_sea(server.vehicles, 90.0)
	player.flying = true
	t._teleport(player, center + Vector3(0, 1, 0))
	server.handle_summon_raft(WS.SERVER_PEER_ID, center, 0.0)
	var raft: Raft = t._game.rafts.values()[0]
	var r := server.vehicles.get_raft(raft.raft_id)
	player.flying = false
	server.get_player(WS.SERVER_PEER_ID).inventory.add_item(BOOTS)
	server._send_inventory(server.get_player(WS.SERVER_PEER_ID))
	player.toggle_worn(BOOTS)
	t._teleport(player, raft.global_transform * Vector3(0.9, 1.05, 0.0))
	await t._frames(10)
	for z in 4:
		server._set_raft_block(r, Vector3i(0, 1, z), Blocks.PLANKS)
	var walk := func(way: Vector3) -> Vector3: # dans le repère du radeau
		player.rotation.y = raft.global_rotation.y + atan2(-way.x, -way.z)
		Input.action_press("move_forward")
		await t.create_timer(1.2).timeout
		Input.action_release("move_forward")
		await t._frames(5)
		return raft.global_transform.affine_inverse() * player.global_position
	player.set_mouse_captured(true)
	var at: Vector3 = await walk.call(Vector3.LEFT)
	t.check(Equipment.climbs(player.worn()) and at.y < 1.3 and at.x > -0.5 and at.x < 0.2, "contre le bastingage : il reste à bord (%s)" % at)
	server._set_raft_block(r, Vector3i(2, 1, 1), Blocks.PLANKS)
	t._teleport(player, raft.global_transform * Vector3(1.0, 1.05, 1.5))
	await t._frames(10)
	var top := [0.0]
	var watch := func() -> void: top[0] = maxf(top[0], player.global_position.y - raft.global_position.y)
	t.physics_frame.connect(watch)
	await walk.call(Vector3.FORWARD)
	t.physics_frame.disconnect(watch)
	t.check(top[0] > 1.9, "une caisse au milieu du pont : il monte dessus (%.2f)" % top[0])
	# Le radeau file, un autre à la barre : pareil dans les quatre sens ; un établi, jamais.
	server._set_raft_block(r, Vector3i(2, 1, 1), Blocks.AIR)
	for z in 4:
		server._set_raft_block(r, Vector3i(0, 1, z), Blocks.AIR)
	var middle := Vector3i(1, 1, 1)
	r.driver_peer = 5
	var helm := func() -> void:
		r.throttle = 1.0
		r.last_input_ms = Time.get_ticks_msec()
	t.physics_frame.connect(helm)
	for id: int in [Blocks.PLANKS, Blocks.WORKBENCH]:
		server._set_raft_block(r, middle, id)
		var tops: Array[float] = []
		for way: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
			for i in 60: # il prend sa vitesse, le Passeur au bord
				t._teleport(player, raft.next_transform * (Vector3(middle) + raft.cell_offset() + Vector3(0.5, 0.05, 0.5) - way * 0.95))
				await t.physics_frame
			t.check(absf(r.speed) > 2.0, "il file (%.1f)" % r.speed)
			player.rotation.y = raft.global_rotation.y + atan2(-way.x, -way.z)
			Input.action_press("move_forward")
			var most := 0.0
			for i in 25:
				await t.physics_frame
				most = maxf(most, player.global_position.y - raft.global_position.y)
			Input.action_release("move_forward")
			tops.append(snappedf(most, 0.01))
		if id == Blocks.PLANKS:
			t.check(tops.min() > 1.9, "radeau lancé, une planche se monte dans tous les sens (%s)" % [tops])
		else:
			t.check(tops.max() < 1.7, "radeau lancé, un établi jamais (%s)" % [tops])
	t.physics_frame.disconnect(helm)
	await t._stop_game()
	t._remove_world(t.TEST_WORLD)


## Un établi, un lit, une lanterne au milieu d'un pré, abordés de travers : le corps s'y
## arrête, ou le contourne. Une planche, elle, se monte sous les mêmes angles.
func _test_furniture() -> void:
	t._remove_world(t.TEST_WORLD)
	var player: Player = await t._start_game(t.TEST_WORLD, WS.RULES_DEFAULT)
	if player == null:
		t.check(false, "partie ouverte")
		return
	await t._relief_settled()
	var world: World = t._game.world
	var here := player.global_position
	var near := Corps.places(world.shape, 60, 0, 0)
	near.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return Vector3(a).distance_to(here) < Vector3(b).distance_to(here))
	var c := near[0]
	player.flying = true
	t._teleport(player, Vector3(c) + Vector3(0.5, 3.0, 0.5))
	player.waiting_for_terrain = true
	var t0 := Time.get_ticks_msec()
	while player.waiting_for_terrain and Time.get_ticks_msec() - t0 < 30000:
		await t.physics_frame
	player.flying = false
	var me: ServerPlayer = t._game.server.get_player(WS.SERVER_PEER_ID)
	me.inventory.load_dict({BOOTS: 1})
	t._game.server._send_inventory(me)
	player.toggle_worn(BOOTS)
	player.set_mouse_captured(true)
	for id: int in [Blocks.WORKBENCH, Blocks.BUNK, Blocks.LANTERN, Blocks.PLANKS]:
		world.apply_block_change(c, id)
		await t._relief_settled()
		var up := 0
		for way: Array in [[0, 0.6], [20, 0.35], [35, 0.0], [50, 0.0]]: # sous quel angle, de combien à côté
			var dir := Vector3(cos(deg_to_rad(way[0])), 0.0, sin(deg_to_rad(way[0])))
			t._teleport(player, Vector3(c) + Vector3(0.0, 0.1, 0.5 + way[1]) - dir)
			await t._frames(3)
			player.rotation.y = atan2(-dir.x, -dir.z)
			Input.action_press("move_forward")
			var top := 0.0
			for i in 40:
				await t.physics_frame
				top = maxf(top, player.global_position.y - c.y)
			Input.action_release("move_forward")
			up += int(top > 0.6)
		t.check(up == (4 if id == Blocks.PLANKS else 0), "%s : monté %d fois sur 4" % [Blocks.get_display_name(id), up])
		world.apply_block_change(c, Blocks.AIR)
	await t._stop_game()
	t._remove_world(t.TEST_WORLD)


## La plus forte pente naturelle où l'on tient, près du départ, montée d'un trait : les
## bottes n'y font rien, ce n'est pas une marche.
func _test_slope() -> void:
	t._remove_world(t.TEST_WORLD)
	var player: Player = await t._start_game(t.TEST_WORLD, WS.RULES_DEFAULT)
	if player == null:
		t.check(false, "partie ouverte")
		return
	const LENGTH := 14
	var world: World = t._game.world
	var path: Array = t._shown_descent(world, LENGTH)
	t.check(not path.is_empty(), "une vraie pente près du départ (%s)" % [path])
	var me: ServerPlayer = t._game.server.get_player(WS.SERVER_PEER_ID)
	me.inventory.load_dict({BOOTS: 1})
	t._game.server._send_inventory(me)
	player.toggle_worn(BOOTS)
	player.set_mouse_captured(true)
	var foot := Vector2(path[0].x + LENGTH + 0.5, path[0].y + 0.5)
	var up := [0.0]
	var watch := func() -> void: up[0] = maxf(up[0], player.velocity.y)
	t.physics_frame.connect(watch)
	for sprint: bool in [false, true]:
		var air := {}
		for on: bool in [false, true]:
			player.boots.on = on
			await t._settle_at(player, Vector3(foot.x, world.shown_floor(foot.x, foot.y, INF) + 0.05, foot.y))
			up[0] = 0.0
			var walked: Array = await t._walk_slope(player, path[0].x + 0.5, sprint, 600)
			air[on] = walked[0]
			t.check(player.global_position.x <= path[0].x + 0.6 and up[0] < 0.1, "%d blocs montés %s %s bottes : l'élan vers le haut est de %.1f" % [path[1],
				"en courant" if sprint else "en marchant", "avec" if on else "sans", up[0]])
		t.check(air[true] <= air[false] + 2, "pas plus en l'air avec elles (%s)" % air)
	t.physics_frame.disconnect(watch)
	player.boots.on = true
	await t._stop_game()
	t._remove_world(t.TEST_WORLD)


func _test_worn_told() -> void:
	t._remove_world(t.TEST_WORLD)
	var player: Player = await t._start_game(t.TEST_WORLD, WS.RULES_DEFAULT)
	if player == null:
		t.check(false, "partie ouverte")
		return
	var server: GameServer = t._game.server
	var me := server.get_player(WS.SERVER_PEER_ID)
	me.inventory.load_dict({LAMP: 1, BOOTS: 1})
	server._send_inventory(me)
	player.toggle_worn(LAMP)
	t.check(player.worn() == {WS.EQUIP_BELT: LAMP}, "mise : montrée tout de suite")
	me.inventory.load_dict({BOOTS: 1})
	server._send_inventory(me)
	await t.create_timer(0.1).timeout
	t.check(player.worn() == {}, "la lanterne a quitté le sac : elle n'est plus à la ceinture (%s)" % player.worn())
	me.inventory.add_item(LAMP)
	await t._frames(3)
	t.check(me.worn() == {} and player.worn() == {}, "une autre lanterne, plus tard : elle ne se met pas toute seule")
	me.equipment_unknown = {WS.EQUIP_FEET: "pack:palmes", "pack:dos": "pack:cape"}
	server.handle_equip(WS.SERVER_PEER_ID, WS.EQUIP_FEET, BOOTS)
	t.check(me.equipment_unknown == {"pack:dos": "pack:cape"} and me.to_dict()["equipment"] == {WS.EQUIP_FEET: BOOTS, "pack:dos": "pack:cape"},
		"une pièce choisie remplace celle qu'on ne sait pas lire à sa place, elle seule")
	server.handle_equip(WS.SERVER_PEER_ID, WS.EQUIP_FEET, "")
	var told := [0]
	var count := func() -> void: told[0] += 1
	player.worn_changed.connect(count)
	for i in 1001:
		server.request_equip.rpc_id(WS.SERVER_PEER_ID, WS.EQUIP_FEET, BOOTS if i % 2 == 0 else "")
	t.check(told[0] <= WS.EQUIP_TOLD_BURST, "mille demandes d'un coup : redites %d fois" % told[0])
	await t.create_timer(1.5 / WS.EQUIP_TOLD_RATE).timeout
	t.check(player.worn() == {WS.EQUIP_FEET: BOOTS} and me.worn() == player.worn(), "et le dernier choix l'emporte")
	player.worn_changed.disconnect(count)
	await t._stop_game()
	t._remove_world(t.TEST_WORLD)
