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
		hand.select_slot(5)
		said.clear()
		if preset == WS.RULES_VOYAGE:
			me.body.appetite = 2.0
			t.check(hand.press_place() and me.inventory.get_item(BERRIES) == 1 and said.is_empty(), "Voyage : clic droit, une bouchée")
			t.check(not hand.try_place() and me.inventory.get_item(BERRIES) == 1, "bouton gardé : une seule")
			me.last_eat_ms = -1
			hand.press_place()
			await t._frames(1)
			t.check(me.inventory.get_item(BERRIES) == 0 and hand.is_hand_empty() and hand.hotbar.find(BERRIES) == 5, "la dernière mangée : main vide, la case la garde")
		else:
			t.check(not hand.press_place() and me.inventory.get_item(BERRIES) == 2 and said.size() == 1 and "pas besoin de manger" in said[0],
				"Balade : rien ne se mange, et on le dit (%s)" % [said])
		# Un bloc pris va dans la main vide, pas à la place de la hache.
		hand.select_slot(4)
		hand.step_slot(1)
		t.check(hand.selected_slot == (5 if preset == WS.RULES_DEFAULT else Hotbar.TOTEM_SLOT), "la molette passe par les objets que l'on a (%d)" % hand.selected_slot)
		# La longue-vue : le temps du bouton gardé, chez soi seulement.
		me.inventory.add_item(GLASS)
		game.server._send_inventory(me)
		hand.select_slot(3)
		hand.assign_to_selected(GLASS)
		said.clear()
		var rig := player.camera_rig
		var own := player.camera.fov
		rig.set_preferred(CameraRig.Mode.THIRD)
		Input.action_press("place_block")
		hand.press_place()
		await t.create_timer(WS.SPYGLASS_RAISE_TIME * 2.0).timeout
		t.check(rig.look_far == 1.0 and is_equal_approx(player.camera.fov, WS.SPYGLASS_FOV) and rig.mode == CameraRig.Mode.FIRST and rig.look_scale() < 0.3
			and not player.arms.visible and said.is_empty(), "bouton gardé : on voit loin (%s, %s, %s)" % [rig.look_far, player.camera.fov, said])
		Input.action_release("place_block")
		await t.create_timer(WS.SPYGLASS_RAISE_TIME * 2.0).timeout
		t.check(rig.look_far == 0.0 and is_equal_approx(player.camera.fov, own) and rig.mode == CameraRig.Mode.THIRD and rig.look_scale() == 1.0, "relâché : comme avant")
		rig.set_preferred(CameraRig.Mode.FIRST)
		hand.refused.disconnect(note)
		await t._stop_game()
		t._remove_world(world)
