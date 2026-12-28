extends RefCounted
## Les images des pages des mondes, pour tools/ecrans.gd : de vrais dossiers, dans un
## endroit à part (WorldSave.saves_root), effacé à la fin. Rien des mondes du joueur.

## Dans l'ordre où elles se font.
const NOMS := ["mondes", "mondes_un", "mondes_trois", "mondes_40", "mondes_vide", "mondes_refus", "mondes_muet", "mondes_jete",
	"mondes_accueil", "mondes_accueil_muet", "mondes_accueil_abime", "mondes_accueil_sac", "mondes_accueil_repris", "mondes_plusieurs_muet", "mondes_plusieurs_long",
	"mondes_fiche", "mondes_fiche_ailleurs", "mondes_fiche_muet", "mondes_fiche_abime", "mondes_fiche_seule", "mondes_fiche_double", "mondes_fiche_long", "mondes_fiche_travail",
	"mondes_options", "mondes_nom", "mondes_nom_pris", "mondes_copies", "mondes_revenir", "mondes_revenu", "mondes_corbeille", "mondes_vider", "mondes_reste", "mondes_recupere"]
const BASE := "user://__ecrans_mondes"
const A := "Mon archipel"
const LONG := "Le grand pays des collines bleues et de la mer d'en bas"
const TRES_LONG := "L'archipel des mille et une pierres qui chantent au vent du large"
const AILLEURS := "Chez les cousins"
const ABIME := "La crique aux loutres"
const SEUL := "Île verte"

var outil: Object
var tenus: Array = []


func _init(p_outil: Object) -> void:
	outil = p_outil


func faire() -> void:
	if not NOMS.any(outil._veut):
		return
	WorldSave.saves_root = BASE.path_join("saves")
	WorldHold.patience_ms = 300
	for nom: String in NOMS:
		if outil._veut(nom):
			_neuf()
			await _une(nom.trim_prefix("mondes").trim_prefix("_"), nom)
	_rendre()
	WorldHold.patience_ms = 4000
	SafeFile.erase_tree(BASE)
	WorldSave.saves_root = WS.SAVES_DIR


func _une(quoi: String, nom: String) -> void:
	var session: Node = outil.root.get_node("Session")
	match quoi:
		"un": _monde(A, 0.02, WS.RULES_BALADE, 12)
		"trois":
			for w: Array in [[A, 0.02, 12], ["Chez les cousins", 1.1, 4], ["Essais de maisons", 6.0, 30]]:
				_monde(w[0], w[1], WS.RULES_BALADE, w[2])
		"vide": WorldShelf.throw_away(_monde(A, 0.02, WS.RULES_BALADE, 12))
		"40", "recupere":
			for i in 40:
				_monde("Archipel %d" % (i + 1), i * 1.3, WS.RULES_VOYAGE if i % 3 == 1 else WS.RULES_BALADE, 40 - i)
		"accueil_abime": _abimer(_monde(ABIME, 0.3, WS.RULES_BALADE, 9, 3))
		_: _cinq()
	if quoi in ["muet", "accueil_muet", "plusieurs_muet", "fiche_muet"]:
		_figer(A)
	if quoi.begins_with("accueil_sac") or quoi == "accueil_repris":
		session.last_mode = session.Mode.SOLO
		session.world_name = A
		session.bag_elsewhere = quoi == "accueil_sac"
		session.last_error = WorldTexts.BAG_ELSEWHERE % "Zoé" if quoi == "accueil_sac" else WorldTexts.TAKEN_OVER % A
	var menu: Control = load("res://scenes/main.tscn").instantiate()
	outil.root.add_child(menu)
	await outil._poser(outil.POSE)
	if quoi in ["accueil_muet", "plusieurs_muet"]:
		if quoi == "plusieurs_muet":
			menu.show_page(menu.get_node("%TogetherPage"))
		await menu._launch(quoi == "plusieurs_muet")
	elif not quoi.begins_with("accueil"):
		await menu._open_worlds()
	var fiche: WorldCard = menu.world_card
	match quoi:
		"plusieurs_long":
			menu._world = LONG
			menu._refresh_status()
			menu.show_page(menu.get_node("%TogetherPage"))
		"refus": await menu.open_world(AILLEURS)
		"muet":
			menu.open_world(A)
			await outil._poser(60)
		"jete":
			menu.open_card(ABIME)
			await fiche._throw_away()
		"fiche", "options", "nom", "nom_pris", "copies", "revenir", "revenu": menu.open_card(A)
		"fiche_muet":
			menu.open_card(A)
			await menu._launch(false)
		"fiche_ailleurs": menu.open_card(AILLEURS)
		"fiche_abime": menu.open_card(ABIME)
		"fiche_seule": menu.open_card(SEUL)
		"fiche_long": menu.open_card(_monde(TRES_LONG, 4.0, WS.RULES_BALADE, 7, 2))
		"fiche_double":
			menu.open_card(LONG)
			await fiche._duplicate()
		"fiche_travail":
			menu.open_card(A)
			menu.work(WorldTexts.DUPLICATING % A, func() -> void: OS.delay_msec(4000))
			await outil.create_timer(1.0).timeout
	match quoi:
		"nom", "nom_pris":
			fiche.show_view(WorldCard.View.RENAME)
			if quoi == "nom_pris":
				await outil._poser(3)
				(fiche.get_node("NewName") as LineEdit).text = "la crique aux loutres"
				(fiche.get_node("NewName") as LineEdit).text_changed.emit("")
		"options": fiche.show_view(WorldCard.View.OPTIONS)
		"copies": fiche.show_view(WorldCard.View.COPIES)
		"revenir", "revenu":
			fiche.show_view(WorldCard.View.CONFIRM, WorldShelf.copies(A)[1])
			if quoi == "revenu":
				await fiche._go_back()
		"corbeille", "vider", "reste":
			for w in [LONG, ABIME]:
				WorldShelf.throw_away(w)
			_abimer_corbeille()
			menu.open_trash()
			if quoi == "vider":
				menu.trash_page.show_view(true)
			elif quoi == "reste":
				menu.trash_page.show_view(false, WorldTexts.EMPTY_LEFT % ABIME)
		"recupere":
			var jete: Dictionary = WorldShelf.throw_away("Archipel 38")
			menu.open_trash()
			await outil._poser(3)
			await menu.trash_page.take_back(jete["id"], jete["name"])
	await outil._poser(outil.POSE)
	await outil._photo(nom)
	while menu._working:
		await outil.process_frame
	menu.free()


# --- Des mondes ------------------------------------------------------------------------------

func _neuf() -> void:
	_rendre()
	SafeFile.erase_tree(BASE)
	DirAccess.make_dir_recursive_absolute(WorldSave.saves_root)


func _rendre() -> void:
	for t: Object in tenus:
		if t is TCPServer:
			t.stop()
		else:
			t.release()
	tenus.clear()


func _cinq() -> void:
	_monde(A, 0.02, WS.RULES_BALADE, 12, 8)
	_monde(AILLEURS, 1.0, WS.RULES_VOYAGE, 31, 2)
	tenus.append(WorldHold.take(WorldSave.world_dir(AILLEURS)))
	_monde(LONG, 3.1, WS.RULES_BALADE, 4, 1)
	_monde(ABIME, 26.0, WS.RULES_BALADE, 9, 3)
	_abimer(ABIME)
	_monde(SEUL, 130.0, WS.RULES_BALADE, 2)
	_abimer(SEUL)


static func _quand(jours: float) -> String:
	return Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system() - jours * 86400.0))


func _monde(nom: String, jours: float, regles: String, jour: int, copies := 0) -> String:
	var dir := WorldSave.world_dir(nom)
	DirAccess.make_dir_recursive_absolute(dir)
	SafeFile.store(dir.path_join(WorldSave.WORLD_FILE), _contenu(nom, jours, regles, jour))
	if copies > 0:
		var dossier := nom.left(4).strip_edges() + "~1"
		DirAccess.make_dir_recursive_absolute(WorldBackups.root().path_join(dossier))
		SafeFile.store(dir.path_join("copies.json"), JSON.stringify({"format": 1, "dossier": dossier}).to_utf8_buffer())
		for i in copies:
			var pourquoi: String = {2: WorldBackups.BEFORE_RETURN, 4: WorldBackups.CUT, 5: WorldBackups.VERSION}.get(i, WorldBackups.OPENED)
			var fichiers := {WorldSave.WORLD_FILE: _contenu(nom, jours + i * 0.9 + 0.3, regles, maxi(jour - i, 1))}
			var fiche := WorldBackups.describe(fichiers, nom, pourquoi)
			fiche["quand"] = _quand(jours + i * 0.9 + 0.3)
			var ou := WorldBackups.root().path_join(dossier).path_join("%06d_x_%s_x.zip" % [copies - i, pourquoi])
			if i == 6: # d'une version plus récente du jeu
				fiche["format"] = 99
				SafeFile.store(ou, ZipFast.pack({WorldBackups.MANIFEST: JSON.stringify(fiche).to_utf8_buffer()}, [WorldBackups.MANIFEST] as Array[String]))
			else:
				WorldBackups.pack(fichiers, ou, fiche, 0)
	return nom


func _contenu(nom: String, jours: float, regles: String, jour: int) -> PackedByteArray:
	return JSON.stringify({"seed": "5", "uid": "uid_" + nom, "last_played_at": _quand(jours), "world_time": jour - 0.5,
		"rules": {"preset": regles}, "body_offered": true, "had_guests": nom == A}).to_utf8_buffer()


func _abimer(nom: String) -> void:
	var f := FileAccess.open(WorldSave.world_dir(nom).path_join(WorldSave.WORLD_FILE), FileAccess.WRITE)
	f.store_string("{")
	f.close()


## Le dossier d'un monde a disparu : la corbeille montre ses copies.
func _abimer_corbeille() -> void:
	SafeFile.erase_tree(WorldSave.world_dir(A))


## Un jeu qui ne répond plus tient ce monde.
func _figer(nom: String) -> void:
	var s := TCPServer.new()
	s.listen(0, WorldHold.HOST)
	tenus.append(s)
	var prise := WorldSave.world_dir(nom).path_join(".verrou/prise_1")
	DirAccess.make_dir_recursive_absolute(prise)
	var f := FileAccess.open(prise.path_join("fiche.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": 1, "cle": "k", "port": s.get_local_port(), "machine": WorldHold.machine(), "libre": false}))
	f.close()
