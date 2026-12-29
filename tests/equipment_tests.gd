extends RefCounted
## Tests de « en main et sur soi » (jalon 11, lot 11c) : des objets dans la barre et dans la
## main, appelés par tests/run_tests.gd dont ils emploient les outils (`t`).
## --only=en main.

const AXE := "waystone:axe"
const TART := "waystone:berry_tart"
const BERRIES := "waystone:berries"
const FEATHER := "waystone:feather"
const UNKNOWN := "pack:boussole"

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("en main : une barre de blocs et d'objets, lue, rangée, réécrite", _test_hotbar_mixed)
	t._test("en main : ce que l'on tient, montré seulement si on l'a", _test_held)
	t._test("en main : un outil dans la barre ou dans le sac sert pareil", _test_tool_in_bag)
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
		hand.refused.disconnect(note)
		await t._stop_game()
		t._remove_world(world)
