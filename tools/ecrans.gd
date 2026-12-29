extends SceneTree
## Une image de chaque écran de l'interface, toujours dans le même monde et au
## même endroit : pour voir d'un coup ce que change une retouche du thème
## (client/ui_style.gd).
##   godot --path . --resolution 1280x720 -s tools/ecrans.gd -- --out=DOSSIER
##     [--ecrans=menu,pause,sac] [--qualite=…] [--style=…] [--relief=0]
##     [--echelle=2] (écran Retina : ScreenScale, avec --resolution 2560x1440)
## Menus : menu (monde neuf), menu_monde (monde existant), menu_choix (monde
## Voyage d'avant le corps), menu_mondes et menu_plusieurs (les autres pages),
## passeur, menu_touches, essai (l'essai de l'image, en cours), essai_dit et
## essai_juste (ce qu'il a trouvé), image (l'écran « Image »), image_essai (essai
## fait), image_main (à la main), image_mesure (l'ordinateur se mesure),
## image_compte_rendu (ce qu'elle a donné) ; les pages des mondes : MONDES.NOMS
## (tools/ecrans_mondes.gd ; `--ecrans=mondes*` : toutes). Partie (monde Voyage) :
## arrivee, jour, nuit, soir, message, aide, aide_nuit, pierre, pause, pause_perte (le
## monde n'a pas pu s'enregistrer), message_copie, image_pause,
## image_pause_main (qualité pour le prochain monde), touches,
## sac, carte, carnet, carnet_betes, objets (posés autour d'un totem), base, base_loin,
## roue, texte, evanoui. Pierres de passage (jalon 11) : passage_sac (sa recette attend la
## Pierre-Mère), passage_sac_permis, passage_main (on en tient une), passage_aide,
## passage_liste1, passage_liste5, passage_liste16 (« Où aller ? »). À bord d'un radeau devenu une maison (celle de
## tools/screenshot.gd) : radeau (une case visée), radeau_bord (prolonger le pont),
## radeau_nuit, radeau_barre (et le vent), radeau_lit, radeau_couche, radeau_carte,
## radeau_sac (voile et couchette dans la barre et le sac), radeau_carnet.
## (nécessite un affichage ; sur un serveur Linux : xvfb-run).

const NOM := "__ecrans"
## Le monde neuf que montre le menu (rien n'en est écrit).
const NEUF := "Les trois îles"
const GRAINE := 183137
## Une plage devant un pré, la mer à gauche : ciel, herbe et sable à l'image.
const OEIL := Vector2(817.4, 1082.6)
const VISEE := Vector3(803.0, 70.4, 1076.8)
const JOUR := 1.42
const SOIR := 1.74
const NUIT := 1.95
const POSE := 25
## Dernières images d'une pose, dessinées en entier (reflet du ciel compris).
const IMAGES_3D := 6
const MENUS := ["menu", "menu_monde", "menu_choix", "menu_mondes", "menu_plusieurs", "passeur", "menu_touches",
	"essai", "essai_dit", "essai_juste", "image", "image_essai", "image_main", "image_mesure", "image_compte_rendu", "son"]
const MONDES := preload("res://tools/ecrans_mondes.gd")
const SAC := {"waystone:dirt": 12, "waystone:stone": 24, "waystone:log": 5, "waystone:sand": 9, "waystone:planks": 16,
	"waystone:glass": 4, "waystone:lantern": 2, "waystone:leaves": 7, "waystone:glowmoss": 3, "waystone:clay": 6,
	"waystone:berries": 4, "waystone:workbench": 1, "waystone:feather": 2, "waystone:seed_cake": 1, "waystone:axe": 1}
const OBJETS := {"waystone:berry_tart": 2, "waystone:pickaxe": 1, "waystone:spyglass": 1, "waystone:pocket_lantern": 1, "waystone:walking_boots": 1}
const SAC_A_BORD := {"waystone:sail": 1, "waystone:bunk": 2}
const MAISON := preload("res://tools/screenshot.gd")
const RADEAUX := ["radeau", "radeau_bord", "radeau_nuit", "radeau_barre", "radeau_lit", "radeau_couche", "radeau_carte", "radeau_sac", "radeau_carnet"]
const PASSAGES := ["passage_sac", "passage_sac_permis", "passage_main", "passage_aide", "passage_liste1", "passage_liste5", "passage_liste16"]
## Des bases où aller : [nom, chez qui ("" : à soi), à combien de blocs (x, z)].
const LIEUX := [["La cabane du haut", "", Vector2i(230, -210)], ["Le moulin", "Léa", Vector2i(-90, 40)], ["La tour de guet", "", Vector2i(-600, -900)],
	["Le phare", "Léa", Vector2i(30, 410)], ["Le refuge du bout du lac", "Bartholomé", Vector2i(1200, 80)]]
const BARRE := [Blocks.DIRT, Blocks.STONE, Blocks.LOG, Blocks.SAND, Blocks.PLANKS, Blocks.GLASS,
	Blocks.LANTERN, Blocks.TOTEM, Blocks.AIR]

var out := "/tmp"
var echelle := 0.0
var voulus := PackedStringArray()
var game: Node
var player: Player
var server: GameServer
var hud: Hud


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--ecrans="):
			voulus = a.trim_prefix("--ecrans=").split(",", false)
		elif a.begins_with("--echelle="):
			echelle = a.trim_prefix("--echelle=").to_float()
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var session: Node = root.get_node("Session")
	session.profile = NOM
	session._nickname = "Voyageur 225"
	_effacer()
	if echelle > 0.0:
		var retina := ScreenScale.new()
		retina.name = ScreenScale.NODE_NAME
		retina.screen_scale = echelle
		root.add_child(retina)
	if _veut("menu"):
		var menu := await _menu(NEUF)
		await _photo("menu")
		menu.options_button.pressed.emit()
		await _poser(POSE)
		await _photo("menu_options")
		menu.free()
	for e: Array in [["menu_mondes", "%WorldsButton"], ["menu_plusieurs", "%TogetherButton"]]:
		if _veut(e[0]):
			var menu := await _menu(NEUF)
			(menu.get_node(e[1]) as Button).pressed.emit()
			await _poser(POSE)
			await _photo(e[0])
			menu.free()
	if _veut("passeur"):
		var menu := await _menu(NEUF)
		menu.open_appearance()
		await _poser(60)
		await _photo("passeur")
		menu.free()
	if _veut("menu_touches"):
		var menu := await _menu(NEUF)
		menu.open_keys()
		await _poser(POSE)
		await _photo("menu_touches")
		menu.free()
	await _image()
	await MONDES.new(self).faire()
	var partie := voulus.is_empty()
	for e in voulus:
		partie = partie or not (e in MENUS or e.begins_with("mondes")) or e in ["menu_monde", "menu_choix"]
	if partie:
		await _partie(session)
	if _veut("menu_monde"):
		var menu := await _menu(NOM)
		await _photo("menu_monde")
		menu.free()
	if _veut("menu_choix"):
		_vieillir()
		var menu := await _menu(NOM)
		await _photo("menu_choix")
		menu.free()
	_effacer()
	quit()


## L'essai de l'image, tel qu'il se montre (rien n'est mesuré ici), et l'écran « Image ».
func _image() -> void:
	for e: Array in [["essai", 0.45, ""], ["essai_dit", 1.0, ImageTrial.said(_trouve(true))], ["essai_juste", 1.0, ImageTrial.said(_trouve(false))]]:
		if _veut(e[0]):
			var essai := ImageTrial.new()
			essai._bar.value = e[1]
			if not e[2].is_empty():
				essai._write(e[2], ImageTrial.RESULT_NOTE_TEXT)
			root.add_child(essai)
			await _poser(POSE)
			await _photo(e[0])
			essai.free()
	ImageReport.path = "user://%s_mesure.txt" % NOM # jamais le vrai compte rendu
	for e: Array in [["image", ""], ["image_essai", "essai"], ["image_main", ImagePanel.MANUAL_TEXT], ["image_mesure", "mesure"], ["image_compte_rendu", "fini"]]:
		if _veut(e[0]):
			var menu := await _menu(NEUF)
			if e[1] in ["essai", "mesure", "fini"]:
				ImageSettings.remember(root.get_node("Session"), _trouve(true))
			ImageReport.by_hand = e[1] == "mesure"
			ImageReport.trials.assign([_trouve(true)] if e[1] == "mesure" else [])
			if e[1] == "fini":
				_compte_rendu()
			menu.image_panel.open()
			if e[1] == ImagePanel.MANUAL_TEXT:
				menu.image_panel._choose_way(false)
			await _poser(POSE)
			await _photo(e[0])
			menu.image_panel._choose_way(true)
			menu.free()
	DirAccess.remove_absolute(ImageReport.path)
	ImageReport.path = WS.IMAGE_REPORT_FILE
	if _veut("son"):
		var menu := await _menu(NEUF)
		menu.sound_panel.open()
		await _poser(POSE)
		await _photo("son")
		menu.free()


## Un compte rendu gardé, qui donne le plus long des conseils.
func _compte_rendu() -> void:
	FileAccess.open(ImageReport.path, FileAccess.WRITE).store_string(ImageReport.TO_DO + ImageReport.advice(40.0, false, true, WS.QUALITY_MEDIUM))


## Un essai fini, sur cet écran.
func _trouve(fluide: bool) -> Dictionary:
	return {"signature": ImageSettings.signature(root), "skipped": false, "models": {ImageChoice.FULL: {"fixed": 3.5, "per_mpx": 2.0, "cpu": 3.0, "gpu": true}},
		"choice": {"quality": WS.QUALITY_MEDIUM if fluide else WS.QUALITY_LOW, "light": false, "step": 2, "held": fluide}, "screen": Vector2i(2560, 1600)}


func _veut(nom: String) -> bool:
	return voulus.is_empty() or voulus.has(nom) or nom.begins_with("mondes") and voulus.has("mondes*")


## Le menu, le monde `monde` écrit dans son champ.
func _menu(monde: String) -> Control:
	var menu: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(menu)
	var champ: LineEdit = menu.get_node("%WorldName")
	champ.text = monde
	champ.text_changed.emit(monde)
	await _poser(POSE)
	return menu


func _partie(session: Node) -> void:
	session.start_solo(NOM, GRAINE, WS.RULES_VOYAGE, false, {WS.RULE_ANIMALS: false})
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	while game.local_player == null:
		await process_frame
	player = game.local_player
	server = game.server
	hud = game.hud
	if _veut("arrivee"):
		while hud.veil.up and hud.veil.progress < 0.6:
			await process_frame
		await _photo("arrivee")
	while player.waiting_for_terrain or hud.veil.up:
		await process_frame
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(true)
	hud.set_pistes_shown(true)
	var me: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	await _placer(OEIL, VISEE)
	server.set_world_time(JOUR)
	me.inventory.load_dict(SAC)
	server._send_inventory(me)
	player.interaction.setup_hotbar(BARRE.duplicate(), game.inventory)
	server.handle_set_hotbar(WS.SERVER_PEER_ID, BARRE.duplicate())
	player.interaction.select_slot(4)
	me.body.health = 6
	me.body.appetite = 3
	server._send_body(me, Body.CAUSE_NONE)
	await _cartes_lues() # celles de l'arrivée (règles du monde) passent d'abord
	await _en_jeu(me)
	game.free()


func _en_jeu(me: ServerPlayer) -> void:
	hud.clear_notifications()
	if _veut("jour"):
		await _poser(POSE)
		await _photo("jour")
	for e: Array in [["message", JOUR], ["soir", SOIR], ["nuit", NUIT]]:
		if _veut(e[0]):
			server.set_world_time(e[1])
			await _poser(POSE * 2)
			hud.clear_notifications()
			hud.notify("Tom a rejoint la partie")
			hud.notify("Carnet : Tronc, Feuillage ✎")
			hud.notify("Nouvelle recette possible : Lanterne")
			player.interaction.select_slot(1)
			player.interaction.select_slot(4)
			await _poser(6)
			await _photo(e[0])
	hud.clear_notifications()
	var tete := player.head.rotation.x
	for e: Array in [["aide", JOUR], ["aide_nuit", NUIT]]:
		if _veut(e[0]):
			server.set_world_time(e[1])
			hud.lessons.reset()
			player.head.rotation.x = -0.55
			await _poser(POSE * 2)
			await _photo(e[0])
	server.set_world_time(JOUR)
	player.head.rotation.x = tete
	if _veut("pause"):
		hud.open_pause()
		await _poser(POSE)
		await _photo("pause")
		hud.close_pause()
	if _veut("pause_perte"):
		hud.ask_leave(WorldTexts.leave_failed(false, true, "Mon archipel", WorldDates.hour_text(WorldDates.now())))
		await _poser(POSE)
		await _photo("pause_perte")
		hud.leave_settled()
		hud.close_pause()
	if _veut("message_copie"):
		hud.clear_notifications()
		hud.notify(WorldTexts.COPY_FAILED_FULL)
		hud.notify(WorldTexts.save_failed(false, true, "Mon archipel"))
		await _poser(POSE)
		await _photo("message_copie")
		hud.clear_notifications()
	for e: Array in [["image_pause", ""], ["image_pause_main", WS.QUALITY_HIGH]]:
		if _veut(e[0]):
			hud.open_pause()
			hud.image_panel.open()
			if not e[1].is_empty():
				hud.image_panel._choose_way(false)
				hud.image_panel._choose("quality", e[1])
			await _poser(POSE)
			await _photo(e[0])
			hud.image_panel._choose_way(true)
			hud.close_everything()
			hud.close_pause()
	if _veut("touches"):
		hud.open_keys()
		await _poser(POSE)
		await _photo("touches")
		hud.keys_panel.close()
	if _veut("sac_objets"): # une barre de blocs et d'objets, et ce qui se porte
		me.inventory.load_dict(SAC.merged(OBJETS))
		server._send_inventory(me)
		var mixte := BARRE.duplicate()
		mixte[4] = "waystone:axe"
		mixte[5] = "waystone:berry_tart"
		mixte[6] = "waystone:spyglass"
		player.interaction.setup_hotbar(mixte, game.inventory)
		player.interaction.select_slot(4)
		player.toggle_worn("waystone:pocket_lantern")
		await _poser(POSE)
		await _photo("sac_objets_barre")
		hud.open_bag()
		hud.bag_panel.hover("waystone:pocket_lantern")
		await _poser(POSE)
		await _photo("sac_objets")
		hud.bag_panel.close_bag()
		player.toggle_worn("waystone:pocket_lantern")
		me.inventory.load_dict(SAC)
		server._send_inventory(me)
		player.interaction.setup_hotbar(BARRE.duplicate(), game.inventory)
	if _veut("sac"):
		hud.open_bag()
		hud.bag_panel.hover("waystone:seed_cake")
		await _poser(POSE)
		await _photo("sac")
		hud.bag_panel.close_bag()
	if _veut("carte"):
		hud.set_map_visible(true)
		while not hud.map_view.is_ready():
			await process_frame
		await _poser(POSE)
		await _photo("carte")
		hud.set_map_visible(false)
	if _veut("carnet") or _veut("carnet_betes"):
		await _carnet()
	if _veut("roue"):
		hud.emote_wheel.open()
		hud.emote_wheel.move_cursor(Vector2(90, -90))
		await _poser(5)
		await _photo("roue")
		hud.emote_wheel.close()
	if _veut("texte"):
		hud.show_text_card("Fragment", "« J'ai laissé la lampe allumée sur le seuil. Celui qui viendra après moi saura que la porte n'était pas fermée. »")
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 2500:
			await process_frame
		await _photo("texte")
	if _veut("pierre"):
		await _pierre()
	if _veut("base") or _veut("objets") or _veut("base_loin"):
		await _base(me)
	if _veut("evanoui"):
		hud.show_faint("Tu t'évanouis…", "Tu te réveilles chez toi, le sac complet.")
		await _poser(3)
		await _photo("evanoui")
		while hud._faint_screen.visible:
			await process_frame
	if PASSAGES.any(_veut):
		await _passages(me)
	if RADEAUX.any(_veut):
		await _radeau(me)


## Attend que les cartes du milieu de l'écran soient passées, celles à venir comprises.
func _cartes_lues() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000 and (not hud.text_card().is_empty() or not hud.queued_text_cards().is_empty() \
			or not hud._notes_after_card.is_empty() or hud.dawn_card_text() != ""):
		await process_frame


## La recette des pierres de passage dans le sac, puis une base et sa pierre : l'aide, et la
## liste à 1, 5 et 16 lieux.
func _passages(me: ServerPlayer) -> void:
	hud.clear_notifications()
	server.set_world_time(JOUR)
	me.inventory.load_dict(SAC.merged({"waystone:cut_stone": 9, "waystone:glowmoss": 4, "waystone:glass": 4}, true))
	server._send_inventory(me)
	for e: Array in [["passage_sac", false], ["passage_sac_permis", true]]:
		server.waystone_keeper.state.mother.lit = e[1]
		game.receive_mother(server.waystone_keeper.state.mother.to_network(), "")
		if _veut(e[0]):
			var pieds := Vector3i(player.global_position.floor())
			server._set_block(pieds + Vector3i(-2, -1, 3), Blocks.WORKBENCH)
			hud.bag_panel.wanted = Hud.PASSAGE_RECIPE
			hud.bag_panel.open_bag()
			await _poser(POSE * 2)
			await _photo(e[0])
			hud.bag_panel.close_bag()
			server._set_block(pieds + Vector3i(-2, -1, 3), Blocks.AIR)
	var pied := _ici_une_base(me)
	var place := pied + Vector3i(3, 0, 1)
	place.y = game.world.standing_y(place.x, place.z)
	if _veut("passage_main"):
		me.inventory.load_dict({"waystone:passage_stone": 2})
		server._send_inventory(me)
		var barre := BARRE.duplicate()
		barre[0] = Blocks.PASSAGE_STONE
		player.interaction.setup_hotbar(barre, game.inventory)
		player.interaction.select_slot(0)
		await _placer(Vector2(place.x + 0.5, place.z - 2.2), Vector3(place) + Vector3(0.5, 0.0, 0.5))
		await _poser(POSE)
		await _photo("passage_main")
		me.inventory.load_dict(SAC)
		server._send_inventory(me)
		player.interaction.setup_hotbar(BARRE.duplicate(), game.inventory)
	server._set_block(place, Blocks.PASSAGE_STONE)
	await _cartes_lues() # l'annonce des pierres de passage, à sa première base
	await _placer(Vector2(place.x + 0.5, place.z - 2.2), Vector3(place) + Vector3(0.5, 0.5, 0.5))
	for n: int in [1, 5, 16]:
		for i in range(server.bases.bases.size() - 1, n):
			_un_lieu(me, i)
		if n == 1 and _veut("passage_aide"):
			hud.clear_notifications()
			await _poser(POSE * 2)
			await _photo("passage_aide")
		if _veut("passage_liste%d" % n):
			hud.open_places(place)
			await _poser(POSE)
			await _photo("passage_liste%d" % n)
			hud.travel_panel.close_panel()


## Une base à soi tout près, sans le panneau ni les messages qui vont avec.
func _ici_une_base(me: ServerPlayer) -> Vector3i:
	var pied := Vector3i(floori(player.global_position.x) + 4, 0, floori(player.global_position.z))
	pied.y = game.world.standing_y(pied.x, pied.z)
	server._set_block(pied, Blocks.TOTEM)
	server._broadcast_base(server.bases.create(me, pied))
	return pied


## Le `i`-ième lieu où aller : sa base et sa pierre. Il reste à aller au phare, et le
## refuge n'a pas de pierre.
func _un_lieu(me: ServerPlayer, i: int) -> void:
	var l: Array = LIEUX[i % LIEUX.size()]
	var ici := Vector3i(player.global_position.floor())
	var pied := ici + Vector3i(l[2].x, 0, l[2].y) + Vector3i(60, 0, 45) * (i / LIEUX.size())
	pied.y = 150 # en l'air, là où personne ne regarde
	var hote := me if l[1] == "" else ServerPlayer.new(50 + i, l[1], "")
	var base := server.bases.create(hote, pied)
	base.name = l[0] if i < LIEUX.size() else "Base %d" % (i + 1)
	if hote != me:
		base.guests = {me.key: me.nickname}
	if i != 3:
		me.visited.note(base.id, pied)
		game.receive_base_visited(base.id)
	if i != 4:
		server._set_block(pied + Vector3i(2, 0, 0), Blocks.PASSAGE_STONE)
	server._broadcast_base(base)


## Le carnet de quelques jours (copie du client : le serveur n'en sait rien).
func _carnet() -> void:
	var panel := hud.journal_panel
	var j: Journal = game.journal
	var ici := [floori(game.arrival.x) + 40, floori(game.arrival.z) - 30]
	for e: Array in [[Journal.CONTREES, "waystone:forest"], [Journal.CONTREES, "waystone:plains"], [Journal.CONTREES, "waystone:beach"],
			[Journal.MATIERES, "waystone:log"], [Journal.MATIERES, "waystone:sand"], [Journal.SAVOIR_FAIRE, "waystone:planks"],
			[Journal.BETES, "waystone:moss_deer"], [Journal.BETES, "waystone:sand_crab"]]:
		j.note(e[0], e[1], {Journal.ENTRY_DAY: 1, Journal.ENTRY_AT: ici})
	for e: Array in [["carnet", JournalPanel.Tab.REGIONS], ["carnet_betes", JournalPanel.Tab.BEASTS]]:
		if not _veut(e[0]):
			continue
		panel.world_time = 3.6
		panel.open_journal()
		panel.select_tab(e[1])
		await _poser(POSE)
		await _photo(e[0])
		panel.close_journal()


## L'aide devant la pierre la plus proche.
func _pierre() -> void:
	var pres: Waystones.Stone = null
	for s: Waystones.Stone in game.waystones.stones.values():
		if pres == null or _loin(s.pos) < _loin(pres.pos):
			pres = s
	if pres == null:
		return
	await _placer(Vector2(pres.pos.x + 3.4, pres.pos.z + 1.2), Vector3(pres.pos) + Vector3(0.5, 1.4, 0.5))
	await _poser(POSE * 2)
	await _photo("pierre")


## Le panneau de base, ouvert devant un totem fondé loin du départ.
func _base(me: ServerPlayer) -> void:
	var c := Vector2i(floori(server.spawn_point.x) + WS.BASE_ZONE_HALF + WS.BASE_SPAWN_CLEARANCE + 1, floori(server.spawn_point.z))
	var shape: WorldShape = game.world.shape
	while shape.surface_height(c.x, c.y) <= WS.SEA_LEVEL + 1 \
			or server.bases.creation_refusal(me, Vector3i(c.x, shape.surface_height(c.x, c.y), c.y)) != "":
		c.x += 1
	var t := Vector3i(c.x, shape.surface_height(c.x, c.y), c.y)
	await _placer(Vector2(c.x + 0.5, c.y - 3.0), Vector3(t) + Vector3(0.5, 0.6, 0.5))
	print("BASE ", server.handle_place(WS.SERVER_PEER_ID, t, Blocks.TOTEM))
	if _veut("objets"):
		for e: Array in [[1, 0, Blocks.WORKBENCH], [-1, 0, Blocks.LOG], [-1, 1, Blocks.LOG], [-2, 0, Blocks.LANTERN], [2, 0, Blocks.LOG], [2, -1, Blocks.LOG]]:
			var at := Vector2i(t.x + e[0], t.z + mini(e[1], 0))
			server.handle_place(WS.SERVER_PEER_ID, Vector3i(at.x, shape.surface_height(at.x, at.y) + maxi(e[1], 0), at.y), e[2])
		await _poser(POSE * 3)
		hud.clear_notifications()
		await _poser(6)
		await _photo("objets")
		if not _veut("base") and not _veut("base_loin"):
			return
	await _poser(POSE * 2)
	for id: int in hud.bases:
		hud.open_base_panel(id)
	await _poser(POSE)
	await _photo("base")
	hud.base_panel.close_panel()
	if _veut("base_loin"):
		await _placer(Vector2(c.x + 0.5, c.y - 24.0), Vector3(t) + Vector3(0.5, 1.5, 0.5))
		await _poser(POSE)
		await _photo("base_loin")


## Au large, à bord d'une maison : la même craie, la même aide et la même carte qu'à
## terre, et ce qui n'est qu'à bord (la barre et le vent, le lit).
func _radeau(me: ServerPlayer) -> void:
	hud.clear_notifications()
	server.set_world_time(JOUR)
	var large: Variant = server.vehicles.find_open_water(player.global_position, 40.0)
	if large == null:
		push_warning("pas de large près d'ici : pas d'écrans du radeau")
		return
	player.flying = true
	player.global_position = large + Vector3(0, 6, 0)
	me.position = player.global_position
	me.start_tracking(Time.get_ticks_msec())
	server.handle_summon_raft(WS.SERVER_PEER_ID, large, 0.0)
	await _poser(3)
	var raft: Raft = game.rafts.values()[0]
	var data := server.vehicles.get_raft(raft.raft_id)
	server.vehicles.set_structure(data, BlockStructure.from_blocks(MAISON.raft_home()))
	game.receive_vehicle_placed(data.state(), server._vehicle_info(data))
	while not raft.is_drawn():
		await process_frame
	await _pays_la(player.global_position)
	hud.lessons.reset()
	hud.clear_notifications()
	player.interaction.select_slot(4) # des planches
	for e: Array in [["radeau", JOUR, Vector3(2.2, 1.02, 4.6), Vector3(1.5, 1.9, 2.0)], ["radeau_bord", JOUR, Vector3(2.9, 1.02, 2.4), Vector3(4.1, 0.9, 2.5)],
			["radeau_nuit", NUIT, Vector3(1.6, 1.02, 4.6), Vector3(-0.2, 1.7, 1.0)]]:
		if _veut(e[0]):
			server.set_world_time(e[1])
			await _a_bord(raft, e[2], e[3])
			await _photo(e[0])
	server.set_world_time(JOUR)
	if _veut("radeau_barre"):
		# Le vent de travers, à la rame et à la voile.
		data.yaw = wrapf(atan2(-server.vehicles.wind.x, -server.vehicles.wind.y) + 1.1, -PI, PI)
		await _a_bord(raft, raft.shape.seat + Vector3(0, 0.02, 0), raft.shape.seat + Vector3(0, 1.4, -8))
		server.handle_drive(WS.SERVER_PEER_ID, raft.raft_id)
		await _poser(POSE * 2)
		await _photo("radeau_barre")
		server.vehicles.stop_driving(WS.SERVER_PEER_ID)
		game.receive_drive_status(0)
	if _veut("radeau_lit") or _veut("radeau_couche"):
		await _a_bord(raft, Vector3(0.3, 1.02, 0.9), Vector3(-1.0, 1.6, -0.5))
		await _photo("radeau_lit")
		server.handle_home_aboard(WS.SERVER_PEER_ID, raft.raft_id, Vector3i(0, 1, 1))
		await _poser(6)
		player.interact()
		await _poser(POSE * 3)
		if _veut("radeau_couche"):
			await _photo("radeau_couche")
		player.interact()
		await _poser(POSE)
	if _veut("radeau_carte"):
		server.handle_home_aboard(WS.SERVER_PEER_ID, raft.raft_id, Vector3i(0, 1, 1))
		game.receive_vehicle_placed([991, raft.global_position + Vector3(-10, 0, 120), 1.1, 0, 1, 0], {"kind": VehicleSave.KIND_RAFT, "owner_name": "Léa"})
		await _a_bord(raft, Vector3(1.6, 1.02, 4.6), Vector3(-0.2, 1.7, 1.0))
		hud.set_map_visible(true)
		while not hud.map_view.is_ready():
			await process_frame
		await _poser(POSE)
		await _photo("radeau_carte")
		hud.set_map_visible(false)
	if _veut("radeau_sac"):
		var sac := SAC.duplicate()
		sac.merge(SAC_A_BORD)
		me.inventory.load_dict(sac)
		server._send_inventory(me)
		var barre := BARRE.duplicate()
		barre[0] = Blocks.SAIL
		barre[1] = Blocks.BUNK
		player.interaction.setup_hotbar(barre, game.inventory)
		await _a_bord(raft, Vector3(1.6, 1.02, 4.6), Vector3(-0.2, 1.7, 1.0))
		hud.open_bag()
		hud.bag_panel.hover(Blocks.BUNK)
		await _poser(POSE)
		await _photo("radeau_sac")
		hud.bag_panel.close_bag()
	if _veut("radeau_carnet"):
		await _carnet_a_bord()


## La page de la couchette, quand on habite à bord (copie du client).
func _carnet_a_bord() -> void:
	var panel := hud.journal_panel
	for cle: String in ["waystone:planks", "waystone:summon_raft", "waystone:take_helm", "waystone:extend_raft", "waystone:bunk", "waystone:home_aboard"]:
		game.journal.note(Journal.SAVOIR_FAIRE, cle, {Journal.ENTRY_DAY: 2, Journal.ENTRY_AT: [floori(player.global_position.x), floori(player.global_position.z)]})
	panel.open_journal()
	panel.select_tab(JournalPanel.Tab.SKILLS)
	for i in panel.entry_count():
		panel.select_entry(i)
		if panel.selected_key() == "waystone:home_aboard":
			break
	await _poser(POSE)
	await _photo("radeau_carnet")
	panel.close_journal()


## Debout en `ou`, le regard vers `vers` (repère du radeau).
func _a_bord(raft: Raft, ou: Vector3, vers: Vector3) -> void:
	var me: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	for i in 8: # le radeau a rejoint sa place
		await physics_frame
	player.flying = false
	player.global_position = raft.global_transform * ou
	player.velocity = Vector3.ZERO
	me.position = player.global_position
	me.start_tracking(Time.get_ticks_msec())
	var d := raft.global_transform * vers - player.global_position - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await _poser(POSE * 2)


func _loin(p: Vector3i) -> float:
	return Vector2(p.x - OEIL.x, p.z - OEIL.y).length()


func _placer(ou: Vector2, vers: Vector3) -> void:
	player.flying = true
	var y: float = game.world.shape.surface_height(floori(ou.x), floori(ou.y)) + 1.2
	var p := Vector3(ou.x, y, ou.y)
	var me: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	me.position = p
	me.start_tracking(Time.get_ticks_msec())
	player.global_position = p
	player.velocity = Vector3.ZERO
	var d := vers - p - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await _pays_la(p)
	player.flying = false
	await _poser(POSE)


## Attend que le pays autour de `p` soit bâti, sans le dessiner.
func _pays_la(p: Vector3) -> void:
	root.disable_3d = true
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000 and not (game.world.is_area_meshed(AABB(p - Vector3(20, 8, 20), Vector3(40, 16, 40))) \
			and (game.world.relief == null or (game.world.relief.is_idle() and game.forest.is_idle())) and VisualSettings.allure().prete()):
		await process_frame
	root.disable_3d = false


## Laisse l'image se poser. Les premières sans dessin 3D : beaucoup plus court
## en rendu logiciel, et l'interface s'anime pareil.
func _poser(images: int) -> void:
	for i in images:
		root.disable_3d = i < images - IMAGES_3D
		await process_frame
	root.disable_3d = false


func _photo(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(nom + ".png"))
	print("ECRAN ", nom)


## Le monde tel qu'avant le corps du Passeur : le menu propose son choix.
func _vieillir() -> void:
	var chemin := WS.SAVES_DIR.path_join(NOM).path_join("world.json")
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if d is Dictionary:
		(d as Dictionary).erase("body_offered")
		var f := FileAccess.open(chemin, FileAccess.WRITE)
		f.store_string(JSON.stringify(d))


## Le profil et le monde de l'outil, et eux seuls.
func _effacer() -> void:
	var session: Node = root.get_node("Session")
	for base: String in [session.PROFILE_FILE, session.PLAYER_TOKEN_FILE]:
		var p := ProjectSettings.globalize_path(session._profile_path(base))
		if p.contains(NOM) and FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	_vider(ProjectSettings.globalize_path(WS.SAVES_DIR.path_join(NOM)))


func _vider(d: String) -> void:
	if not d.contains(NOM) or not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_vider(d.path_join(s))
	DirAccess.remove_absolute(d)
