extends "res://tests/world_shelf_tests.gd"
## Tests des pages du menu qui montrent les mondes : la liste, la fiche, les copies, la
## corbeille, par de vraies touches et de vrais clics, sur de vrais dossiers. Puis en vrai :
## insister pour ouvrir, reprendre son sac, partir quand rien ne s'enregistre.

const ONE := "Mon archipel"
const TWO := "Chez les cousins"
const THREE := "La crique"
const WAIT_MS := 20_000

var _menu: Control
var _size := Vector2i.ZERO


func run() -> void:
	_add("écran, au clavier : la liste, la fiche, renommer, revenir en arrière, Échap", _test_keys)
	_add("écran : les options d'un monde, au clavier et à la souris, et ce qui ne se change pas", _test_options_page)
	_add("écran, à la souris : dupliquer, jeter, récupérer, vider en deux gestes", _test_mouse)
	_add("écran : ouvert ailleurs, dit partout, rien d'éteint, relu au retour de la fenêtre", _test_elsewhere)
	_add("écran : effacer ne se fait ni d'un double-clic, ni d'après une liste périmée", _test_erasing)
	_add("écran : le contour du clavier suit d'une page à l'autre ; un titre long se lit en entier", _test_seen_well)
	_add("écran : un monde abîmé, un monde qui ne s'ouvre plus", _test_broken)
	_add("écran : la liste se refait sans déplacer le clavier ; un monde parti se dit", _test_review)
	_add("écran : à plusieurs on choisit, un nom déjà pris est ce monde, le choix suit un nouveau nom", _test_choosing)
	_add("écran : ce qu'un jeu coupé a laissé se finit avant la liste", _test_unfinished)
	_add("écran : 0, 1 et 40 mondes, quatre fenêtres, tout tient", _test_sizes)
	_add("écran : chaque raison a sa phrase, sans mot technique", _test_words)
	_add("en vrai : insister ouvre un monde muet ; « c'est moi » reprend son sac", _test_insist)
	_add("en vrai : partir sans pouvoir enregistrer se demande deux fois", _test_leaving)


func _fresh() -> void:
	super()
	if _size == Vector2i.ZERO:
		_size = t.root.size
	t.root.size = Vector2i(1280, 720) # de quoi cliquer


func _leave() -> void:
	t.root.size = _size
	if _menu != null and is_instance_valid(_menu):
		_menu.free()
	_menu = null
	super()


# --- Un joueur d'essai ----------------------------------------------------------------------

static func _ago(days: float) -> String:
	return Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system() - days * 86400.0))


func _plain(name: String, days: float, preset := WS.RULES_BALADE, day := 12, tag := "un") -> void:
	var files := _world(tag)
	files["world.json"] = JSON.stringify({"seed": "5", "uid": "uid_" + name, "last_played_at": _ago(days), "world_time": day - 0.5,
		"rules": {"preset": preset}, "body_offered": true}).to_utf8_buffer()
	_lay(WorldSave.world_dir(name), files)


func _open_menu() -> void:
	_menu = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(_menu)
	await _settled()


## Le menu a fini ce qu'il faisait dans un fil, et montre la suite.
func _settled() -> void:
	await t.process_frame
	await t.process_frame
	var start := Time.get_ticks_msec()
	while is_instance_valid(_menu) and (_menu._working or not _menu.is_node_ready()) and Time.get_ticks_msec() - start < WAIT_MS:
		await t.process_frame
	await t.process_frame


func _press(key: Key, unicode := 0) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.unicode = unicode if down else 0
		e.pressed = down
		t.root.push_input(e)
	await _settled()


func _type(text: String) -> void:
	for c in text:
		await _press(KEY_NONE, c.unicode_at(0))


## Un clic au milieu de `c`, après le temps d'arrêt d'une page neuve (`now` : tout de suite).
func _click(c: Control, button := MOUSE_BUTTON_LEFT, now := false) -> void:
	if not now:
		await _ms(_menu.PAGE_GUARD_MS + 20)
	await _click_at(c.get_global_transform_with_canvas() * (c.size / 2.0), button)


func _erase() -> void:
	await _ms(_menu.ERASE_GUARD_MS)
	await _click(_button("Effacer pour de bon"))


func _click_at(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	t.root.push_input(move, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = at
		e.pressed = down
		t.root.push_input(e, true)
	await _settled()


func _ms(ms: int) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < ms:
		await t.process_frame


func _on() -> String:
	var f: Control = t.root.gui_get_focus_owner()
	if f == null:
		return "rien"
	var row := f.get_parent() as WorldRow
	if row != null:
		return row.world if f == row.open_button else "••• de " + row.world
	return (f as Button).text if f is Button else str(f.name)


func _page() -> String:
	for p: String in ["HomePage", "WorldsPage", "TogetherPage"]:
		if (_menu.get_node("%" + p) as Control).visible:
			return p
	return "corbeille" if _menu.trash_page.visible else "fiche %d" % _menu.world_card.view


func _button(text: String) -> Button:
	for b: Button in _menu.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func _status() -> String:
	return (_menu.get_node("%Status") as Label).text


func _row(name: String) -> WorldRow:
	for r: WorldRow in _menu.get_node("%WorldList").get_children():
		if r.world == name:
			return r
	return null


## Tout ce que la page montrée écrit.
func _shown_text() -> String:
	var out := PackedStringArray()
	for l: Label in _menu.get_node("%Pages").find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			out.append(l.text)
	return " | ".join(out).replace("\u00a0", " ")


func _back_to_window() -> void:
	_menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _settled()


## Un jeu figé tient `name`.
func _freeze(name: String) -> TCPServer:
	var s := _listener()
	_leave_claim(WorldSave.world_dir(name), 1, {"port": s.get_local_port()})
	return s


# --- Les pages ------------------------------------------------------------------------------

func _test_keys() -> void:
	_plain(ONE, 0.01)
	_plain(TWO, 1.0, WS.RULES_VOYAGE, 31)
	_backup("A~1", YESTERDAY, "hier", ONE)
	_put(WorldSave.world_dir(ONE).path_join("copies.json"), '{"format": 1, "dossier": "A~1"}')
	await _open_menu()
	t.check(_page() == "HomePage" and _on() == "Continuer « %s »" % ONE, "l'accueil, prêt pour Entrée (%s)" % _on())
	t.check(_status() == "« %s » t'attend là où tu l'as laissé. Balade : %s." % [ONE, WorldRules.from_dict({"preset": WS.RULES_BALADE}).summary()], "et ce qui attend (%s)" % _status())
	await _press(KEY_DOWN)
	t.check(_on() == "Mes mondes…", "bas : ses mondes (%s)" % _on())
	await _press(KEY_ENTER)
	t.check(_page() == "WorldsPage" and _on() == ONE, "Entrée : la liste, sur le dernier joué (%s, %s)" % [_page(), _on()])
	var note := RegEx.create_from_string("^(aujourd'hui|hier) à \\d+ h \\d\\d · Balade$")
	t.check(note.search(_row(ONE).note.text.replace("\u00a0", " ")) != null, "sa dernière partie, heure comprise, et ses règles (%s)" % _row(ONE).note.text)
	t.check(not (_menu.get_node("%TrashButton") as Control).visible, "corbeille vide : pas de bouton")
	await _press(KEY_DOWN)
	t.check(_on() == TWO, "bas : le suivant (%s)" % _on())
	await _press(KEY_UP)
	await _press(KEY_RIGHT)
	t.check(_on() == "••• de " + ONE, "droite : « ••• » (%s)" % _on())
	await _press(KEY_ENTER)
	t.check(_page() == "fiche 0" and _on() == "Reprendre", "Entrée : sa fiche (%s, %s)" % [_page(), _on()])
	t.check(_shown_text().contains("Balade · jour 12 · dernière partie") and _shown_text().contains("Une copie gardée, faite"), "règles, jour, copies (%s)" % _shown_text())
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	var field: LineEdit = _menu.world_card.get_node_or_null("NewName")
	t.check(_page() == "fiche 1" and field != null and field.has_focus() and field.get_selected_text() == ONE, "bas, Entrée : renommer, l'ancien nom choisi d'avance (%s)" % _on())
	await _type("chez les COUSINS")
	var line: Label = _menu.world_card.get_node("NameLine")
	t.check(line.text == "Tu as déjà un monde « %s »." % TWO and _button("Valider").disabled, "nom pris, à une majuscule près (%s)" % line.text)
	await _press(KEY_ENTER)
	t.check(_page() == "fiche 1", "Entrée n'y fait rien")
	await _press(KEY_ESCAPE)
	t.check(_page() == "fiche 0" and _menu.world_card.world == ONE and WorldShelf.list().size() == 2, "Échap : la fiche, rien de changé")
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	await _type("Île: verte")
	line = _menu.world_card.get_node("NameLine")
	var kept := WorldShelf.clean_name("Île: verte")
	t.check(line.text == "Il s'appellera « %s »." % kept, "signe refusé par un ordinateur : dit avant (%s)" % line.text)
	await _press(KEY_ENTER)
	t.check(_page() == "fiche 0" and _menu.world_card.world == kept and not WorldShelf.entry(kept).is_empty() and WorldShelf.entry(ONE).is_empty(), "renommé, pour de vrai (%s)" % _menu.world_card.world)
	await _press(KEY_DOWN)
	await _press(KEY_DOWN)
	await _press(KEY_RIGHT)
	t.check(_on() == "Revenir en arrière…", "bas, bas, droite : revenir en arrière (%s)" % _on())
	await _press(KEY_ENTER)
	t.check(_page() == "fiche 2" and _shown_text().contains("jour 5"), "ses copies, sur la plus récente (%s : %s)" % [_on(), _shown_text()])
	await _press(KEY_ENTER)
	t.check(_page() == "fiche 3" and _on() == "Ne rien changer" and _shown_text().contains("au jour 5") and _shown_text().contains("Ceux qui y jouent") == false, "ce que ça change, le clavier sur « non » (%s : %s)" % [_on(), _shown_text()])
	await _press(KEY_RIGHT)
	await _press(KEY_ENTER)
	t.check(_page() == "fiche 0" and _menu.world_card.news.said().begins_with("Le voilà comme il était") and WorldShelf.entry(kept)["day"] == 5, "revenu, et dit (%s)" % _menu.world_card.news.said())
	t.check(WorldShelf.copies(kept).size() == 2 and WorldShelf.copies(kept)[0]["why"] == WorldBackups.BEFORE_RETURN, "ce qu'il était juste avant est devenu une copie")
	await _press(KEY_ESCAPE)
	t.check(_page() == "WorldsPage" and _on() == "••• de " + kept, "Échap : la liste, d'où l'on venait (%s)" % _on())
	await _press(KEY_ESCAPE)
	t.check(_page() == "HomePage" and (_menu.get_node("%SoloButton") as Button).text == "Continuer « %s »" % kept, "Échap : l'accueil, qui suit le nouveau nom")


func _test_options_page() -> void:
	var travels := func(w: String) -> bool: return WorldShelf.options(w)["values"][WS.RULE_WAYSTONE_TRAVEL]
	var name: String = WorldTexts.OPTIONS[WS.RULE_WAYSTONE_TRAVEL][0]
	t.check(WorldTexts.OPTIONS.keys() == WorldRules.OPTIONS, "chaque option a ses mots")
	_plain(ONE, 0.01)
	_backup("A~1", YESTERDAY, "hier", ONE)
	_put(WorldSave.world_dir(ONE).path_join("copies.json"), '{"format": 1, "dossier": "A~1"}')
	await _open_menu()
	_menu.open_card(ONE)
	await _settled()
	for i in 2:
		await _press(KEY_DOWN)
	t.check(_on() == "Ses options…", "bas, bas : ses options (%s)" % _on())
	await _press(KEY_ENTER)
	t.check(_on() == WorldTexts.OPTIONS[WS.RULE_GREAT_BEASTS][0] and not WorldShelf.options(ONE)["values"][WS.RULE_GREAT_BEASTS], "un monde d'avant : les grandes créatures s'y proposent, éteintes (%s)" % _on())
	await _press(KEY_DOWN)
	t.check(_page() == "fiche 4" and _on() == name and not travels.call(ONE), "bas : la case suivante (%s, %s)" % [_page(), _on()])
	await _press(KEY_ENTER)
	t.check(travels.call(ONE) and (_button(name) as CheckBox).button_pressed and _on() == name and _menu.world_card.news.said() == WorldTexts.OPTION_KEPT, "cochée, écrite, dite, et le clavier y reste (%s)" % _on())
	await _press(KEY_ESCAPE)
	t.check(_page() == "fiche 0", "Échap : la fiche")
	await _click(_button("Ses options…"))
	await _click(_button(name))
	t.check(not travels.call(ONE) and not (_button(name) as CheckBox).button_pressed, "à la souris : décochée")
	_fail(0, 9999)
	await _click(_button(name))
	_calm()
	t.check(not travels.call(ONE) and not (_button(name) as CheckBox).button_pressed and not _menu.world_card.news.said() in ["", WorldTexts.OPTION_KEPT], "le disque refuse : dit, et la case revient (%s)" % _menu.world_card.news.said())
	WorldHold.patience_ms = 50
	var frozen := _listener()
	_leave_claim(WorldSave.world_dir(ONE), 50, {"port": frozen.get_local_port()})
	await _click(_button(name))
	t.check(not travels.call(ONE) and _menu.world_card.news.said() == WorldTexts.SILENT % ONE, "ouvert entre-temps par un jeu qui ne répond plus : jamais de force (%s)" % _menu.world_card.news.said())
	frozen.stop()
	# Ce qui ne se change pas se lit, et la case ne se prend pas.
	for e: Array in [[{"preset": WS.RULES_BALADE, "overrides": {WS.RULE_WAYSTONES: false}}, WorldTexts.WHY_NO_STONES], [{"preset": 3}, WorldTexts.WHY_NEWER]]:
		_put(WorldSave.world_dir(TWO).path_join("world.json"), JSON.stringify({"seed": "5", "rules": e[0]}))
		_menu.open_card(TWO)
		await _settled()
		await _click(_button("Ses options…"))
		t.check(_button(name).disabled and _shown_text().contains(e[1]), "%s (%s)" % [e[1], _shown_text()])
	WorldHold.patience_ms = WS.HOLD_ANSWER_WAIT_MS


func _test_mouse() -> void:
	_plain(ONE, 0.01)
	_plain(THREE, 3.0, WS.RULES_BALADE, 4)
	await _open_menu()
	await _click(_menu.get_node("%WorldsButton"))
	await _click(_row(THREE).open_button, MOUSE_BUTTON_RIGHT)
	t.check(_page() == "fiche 0" and _menu.world_card.world == THREE, "clic droit : la fiche (%s)" % _page())
	await _click(_button("Dupliquer"))
	t.check(_menu.world_card.world == THREE + " 2" and WorldShelf.list().size() == 3 and _menu.world_card.news.said() == "Voici un double de « %s ». Les deux vivent maintenant chacun de leur côté." % THREE,
		"dupliqué : la fiche du double (%s)" % _menu.world_card.news.said())
	SafeFile.probe = func(_what: String, _path: String) -> Error: return ERR_OUT_OF_MEMORY
	await _click(_button("Dupliquer"))
	t.check(_menu.world_card.world == THREE + " 2" and not _menu.world_card.news.said().is_empty() and WorldShelf.list().size() == 3, "refusé par le disque : dit, rien de changé (%s)" % _menu.world_card.news.said())
	_calm()
	await _click(_button("Mettre à la corbeille"))
	var news: MenuNews = _menu.worlds_news
	t.check(_page() == "WorldsPage" and WorldShelf.list().size() == 2 and news.said() == "« %s 2 » est à la corbeille." % THREE, "jeté : la liste le dit (%s)" % news.said())
	t.check((_menu.get_node("%TrashButton") as Button).text == "Corbeille (1)" and (_menu.get_node("%TrashButton") as Button).is_visible_in_tree(), "la corbeille se montre")
	await _click(news.buttons()[0], MOUSE_BUTTON_LEFT, true)
	t.check(WorldShelf.bin().size() == 1, "la fin d'un double-clic ne compte pas")
	await _click(news.buttons()[0])
	t.check(WorldShelf.bin().is_empty() and WorldShelf.list().size() == 3 and news.said() == "« %s 2 » est de retour." % THREE and _on() == THREE + " 2"
		and not (_menu.get_node("%TrashButton") as Control).visible, "récupéré aussitôt, le clavier dessus (%s, %s)" % [news.said(), _on()])
	# Jeté, un autre du même nom, puis récupéré ; et vider.
	WorldShelf.throw_away(THREE)
	WorldShelf.throw_away(THREE + " 2")
	_plain(THREE, 0.0)
	await _back_to_window()
	t.check((_menu.get_node("%TrashButton") as Button).text == "Corbeille (2)", "jetés depuis une autre fenêtre : au retour, la liste le sait")
	await _click(_menu.get_node("%TrashButton"))
	t.check(_page() == "corbeille" and _shown_text().contains("jeté aujourd'hui · Balade · jour 4"), "la corbeille : quand, règles, jour (%s)" % _shown_text())
	var second: Array = _menu.trash_page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Récupérer")
	t.check(second.size() == 2, "un bouton chacun")
	_menu.trash_page.take_back(WorldShelf.bin().filter(func(e: Dictionary) -> bool: return e["name"] == THREE)[0]["id"], THREE)
	await _settled()
	t.check(news.said() == "« %s » est de retour, sous le nom « %s 2 » : tu avais déjà un monde de ce nom." % [THREE, THREE], "nom repris entre-temps (%s)" % news.said())
	await _click(_menu.get_node("%TrashButton"))
	await _click(_button("Vider la corbeille…"))
	t.check(_menu.trash_page.asking and WorldShelf.bin().size() == 1 and _on() == "Tout garder", "vider se demande, le clavier sur « non » (%s)" % _on())
	await _press(KEY_ESCAPE)
	t.check(_page() == "corbeille" and not _menu.trash_page.asking and WorldShelf.bin().size() == 1, "Échap : rien d'effacé")
	await _click(_button("Vider la corbeille…"))
	await _erase()
	t.check(WorldShelf.bin().is_empty() and _page() == "WorldsPage" and news.said() == "La corbeille est vide.", "vidée au second geste (%s)" % news.said())


func _test_elsewhere() -> void:
	_plain(ONE, 0.01)
	_backup("A~1", YESTERDAY, "hier", ONE)
	_put(WorldSave.world_dir(ONE).path_join("copies.json"), '{"format": 1, "dossier": "A~1"}')
	_plain(TWO, 1.0)
	var other := WorldHold.take(WorldSave.world_dir(ONE))
	_busy.append(other)
	await _open_menu()
	var solo: Button = _menu.get_node("%SoloButton")
	t.check(_status() == WorldTexts.HOME_OPEN_ELSEWHERE % ONE and not solo.disabled and _on() == solo.text, "l'accueil le dit, sans rien éteindre (%s)" % _status())
	await _click(solo)
	t.check(_page() == "HomePage" and _status() == WorldTexts.WHY_OPEN_ELSEWHERE % ONE and not _menu.offers.visible, "le clic regarde, et dit non (%s)" % _status())
	await _click(_menu.get_node("%WorldsButton"))
	t.check(_row(ONE).note.text == "ouvert dans une autre fenêtre" and _row(TWO).note.text.contains("hier"), "la liste le dit à la place de la date (%s)" % _row(ONE).note.text)
	t.check(_row(ONE).note.theme_type_variation == UiStyle.AWAY_LABEL and not _row(ONE).open_button.disabled, "autre forme de lettres, ligne toujours cliquable")
	await _click(_row(ONE).open_button)
	t.check(_page() == "WorldsPage" and _menu.worlds_news.said() == WorldTexts.WHY_OPEN_ELSEWHERE % ONE and _menu.worlds_news.buttons().is_empty()
		and not (_menu.get_node("%Status") as Control).is_visible_in_tree(), "refusé, et dit là, une seule fois (%s)" % _menu.worlds_news.said())
	await _click(_row(ONE).more_button)
	t.check(_page() == "fiche 0" and _shown_text().contains(WorldTexts.CARD_OPEN_ELSEWHERE), "la fiche aussi")
	await _click(_button("Mettre à la corbeille"))
	t.check(_page() == "fiche 0" and _menu.world_card.news.said() == WorldTexts.WHY_OPEN_ELSEWHERE % ONE and WorldShelf.bin().is_empty() and other.is_mine(), "ni jeté (%s)" % _menu.world_card.news.said())
	await _click(_button("Reprendre"))
	t.check(_page() == "fiche 0" and _menu.world_card.news.said() == WorldTexts.WHY_OPEN_ELSEWHERE % ONE, "ni ouvert")
	for asked: String in ["Renommer", "Revenir en arrière…"]:
		_menu.open_card(ONE)
		await _click(_button(asked))
		t.check(_page() == "fiche 0" and _menu.world_card.news.said() == WorldTexts.WHY_OPEN_ELSEWHERE % ONE, "« %s » : refusé tout de suite, pas au bout (%s)" % [asked, _page()])
	other.release()
	await _back_to_window()
	t.check(_page() == "fiche 0" and _shown_text().contains("dernière partie") and not _menu.world_card.news.visible, "refermé là-bas : de retour ici, la fiche redevient ordinaire (%s)" % _shown_text())
	# Un jeu figé : la phrase, « Réessayer » d'abord, « L'ouvrir quand même » plus discret.
	WorldHold.patience_ms = 250
	var frozen := _freeze(ONE)
	await _click(_button("Reprendre"))
	var labels: Array = _menu.world_card.news.buttons().map(func(b: Button) -> String: return b.text)
	t.check(_menu.world_card.news.said() == WorldTexts.SILENT % ONE and labels == ["Réessayer", "L'ouvrir quand même"] and _on() == "Réessayer", "muet : deux choix, le clavier sur le premier (%s, %s)" % [labels, _on()])
	await _press(KEY_ESCAPE)
	await _click(_row(ONE).open_button)
	var walked := [_on()]
	for key: Key in [KEY_RIGHT, KEY_LEFT]:
		await _press(key)
		walked.append(_on())
	t.check(walked == ["Réessayer", "L'ouvrir quand même", "Réessayer"], "dans la liste, droite et gauche vont d'un choix à l'autre, pas au monde d'en dessous (%s)" % [walked])
	await _press(KEY_ESCAPE)
	await _click(_menu.get_node("%SoloButton"))
	labels = _menu.offers.get_children().map(func(b: Button) -> String: return b.text)
	t.check(_status() == WorldTexts.SILENT % ONE and labels == ["Réessayer", "L'ouvrir quand même"] and _menu.offers.is_visible_in_tree() and _on() == "Réessayer", "à l'accueil aussi (%s, %s)" % [labels, _on()])
	await _press(KEY_ENTER)
	t.check(_status() == WorldTexts.SILENT % ONE and _on() == "Réessayer", "toujours muet : la même réponse")
	var asked := Time.get_ticks_msec()
	WorldHold.patience_ms = 900
	_menu._launch(false)
	await _ms(600)
	t.check(_shown_text().contains("Un instant…") and _menu._working, "un examen qui dure se dit")
	await _click_at((_menu.get_node("%WorldsButton") as Control).get_global_rect().get_center())
	t.check(_page() == "HomePage" and Time.get_ticks_msec() - asked < 5000, "et rien ne se clique en attendant")
	frozen.stop()
	WorldHold.patience_ms = 4000
	await _back_to_window()
	t.check(_status().contains("t'attend") and not _menu.offers.visible, "mort : il s'ouvre de nouveau, sans rien toucher (%s)" % _status())


func _test_erasing() -> void:
	_plain(ONE, 0.01)
	_plain(TWO, 1.0)
	_plain(THREE, 2.0)
	WorldShelf.throw_away(THREE)
	await _open_menu()
	await _click(_menu.get_node("%WorldsButton"))
	await _click(_menu.get_node("%TrashButton"))
	await _click(_button("Vider la corbeille…"))
	# Un double-clic lent : 440 ms entre les deux, sur ce que la page a mis là.
	await _ms(440)
	await _click(_button("Effacer pour de bon"), MOUSE_BUTTON_LEFT, true)
	t.check(WorldShelf.bin().size() == 1 and _menu.trash_page.asking, "le second clic d'un double-clic lent n'efface rien")
	await _ms(300)
	await _click(_button("Effacer pour de bon"), MOUSE_BUTTON_LEFT, true)
	t.check(WorldShelf.bin().size() == 1, "ni le troisième, avant une seconde")
	# Jeté d'une autre fenêtre pendant que la question attend : elle ne le nommait pas.
	WorldShelf.throw_away(TWO)
	await _erase()
	t.check(WorldShelf.bin().size() == 1 and WorldShelf.bin()[0]["name"] == TWO and _page() == "corbeille" and not _menu.trash_page.asking
		and _menu.trash_page.news.said() == WorldTexts.EMPTIED_BUT and _shown_text().contains(TWO), "effacé ce que la question nommait ; l'autre est là, et ça se dit (%s)" % _shown_text())
	await _click(_button("Vider la corbeille…"))
	WorldShelf.throw_away(ONE)
	await _back_to_window()
	t.check(not _menu.trash_page.asking and _shown_text().contains(ONE) and _shown_text().contains(TWO) and WorldShelf.bin().size() == 2, "au retour de la fenêtre, la question périmée laisse la place à la liste (%s)" % _shown_text())
	# Le clic qui ramène à cette fenêtre visait la liste d'avant.
	for i in 6:
		_plain("Monde %d" % i, i)
	_menu.show_page(_menu.get_node("%WorldsPage"))
	await _back_to_window()
	await _ms(_menu.PAGE_GUARD_MS + 20)
	var at := _row("Monde 1").more_button.get_global_rect().get_center()
	WorldShelf.throw_away("Monde 0")
	_menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _settled() # la liste neuve est à sa place, et « Monde 2 » sous la souris
	t.check(_row("Monde 2").more_button.get_global_rect().has_point(at), "une ligne a pris la place d'une autre")
	await _click_at(at)
	t.check(_page() == "WorldsPage", "le clic qui ramène à la fenêtre ne tombe pas sur la ligne qui a pris la place (%s)" % _page())
	await _click(_row("Monde 2").more_button)
	t.check(_page() == "fiche 0" and _menu.world_card.world == "Monde 2", "le suivant compte")


func _outlined() -> bool:
	var f: Control = t.root.gui_get_focus_owner()
	return f != null and f.has_focus(true)


func _test_seen_well() -> void:
	var long := "Un très long nom d'archipel, 32".rpad(WS.WORLD_NAME_MAX, "e")
	_plain(ONE, 0.01)
	_plain(long, 1.0)
	await _open_menu()
	t.check(not _outlined(), "on arrive : pas de contour")
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	t.check(_page() == "WorldsPage" and _outlined(), "au clavier, la page d'après montre où l'on est (%s)" % _on())
	await _press(KEY_RIGHT)
	await _press(KEY_ENTER)
	t.check(_page() == "fiche 0" and _outlined(), "la fiche aussi (%s)" % _on())
	await _press(KEY_ESCAPE)
	t.check(_page() == "WorldsPage" and _outlined(), "et au retour")
	await _click(_row(long).more_button)
	t.check(_page() == "fiche 0" and not _outlined(), "à la souris : pas de contour")
	var title: Label = _menu.world_card.get_child(0).get_node("Text")
	var wide_title := title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
	t.check(title.text.contains("archipel") and title.get_visible_line_count() == title.get_line_count() and wide_title <= title.size.x * title.get_line_count(), "le nom le plus long se lit en entier (%s : %d lignes sur %d)" % [title.text, title.get_visible_line_count(), title.get_line_count()])
	# Trop long pour le bouton d'à côté : il s'y lit quand même, dessous.
	_plain("Les MMMMMMMMMMMMM", 2.0)
	for name: String in [long, "Les MMMMMMMMMMMMM", ONE]:
		_menu._world = name
		_menu.show_page(_menu.get_node("%TogetherPage"))
		await t.process_frame
		var host: Button = _menu.get_node("%HostButton")
		var room := host.size.x - host.get_theme_stylebox("normal").get_minimum_size().x
		var wide := host.get_theme_font("font").get_string_size(host.text, HORIZONTAL_ALIGNMENT_LEFT, -1, host.get_theme_font_size("font_size")).x
		t.check(_shown_text().contains("« %s »" % name) if name != ONE else host.text.contains(name), "le monde à héberger se lit en entier (%s)" % host.text)
		t.check(wide <= room, "et tient dans le bouton : « %s » %d sur %d" % [host.text, wide, room])
	_menu.open_card(long)
	# Un signe de trop se dit, dans la fiche comme pour un monde neuf.
	await _click(_button("Renommer"))
	await _type("a".repeat(WS.WORLD_NAME_MAX + 1))
	t.check((_menu.world_card.get_node("NameLine") as Label).text == WorldTexts.NAME_LONGEST % WS.WORLD_NAME_MAX, "un signe de trop se dit (%s)" % (_menu.world_card.get_node("NameLine") as Label).text)
	# Un nom d'avant, plus long : la limite dite reste celle d'un nom neuf.
	var older := "Un très long nom d'archipel, au loin, avec tous ses îlots et ses récifs"
	_plain(older, 3.0)
	_menu.open_card(older)
	await _settled()
	title = _menu.world_card.get_child(0).get_node("Text")
	t.check(title.get_line_count() == MenuPage.TITLE_LINES and title.get_visible_line_count() == title.get_line_count(), "un nom d'avant, sur trois lignes, se lit en entier (%d lignes sur %d)" % [title.get_visible_line_count(), title.get_line_count()])
	await _click(_button("Renommer"))
	await _type("a".repeat(older.length() + 1))
	t.check((_menu.world_card.get_node("NameLine") as Label).text == WorldTexts.NAME_LONGEST % WS.WORLD_NAME_MAX, "un nom d'avant, plus long : la même limite se dit (%s)" % (_menu.world_card.get_node("NameLine") as Label).text)
	await _press(KEY_ESCAPE)
	await _press(KEY_ESCAPE)
	var field: LineEdit = _menu.get_node("%WorldName")
	field.grab_focus()
	await _type("a".repeat(WS.WORLD_NAME_MAX + 1))
	t.check(_shown_text().contains(WorldTexts.NAME_LONGEST % WS.WORLD_NAME_MAX), "pour un monde neuf aussi (%s)" % _shown_text())


func _test_broken() -> void:
	_plain(ONE, 0.01)
	_put(WorldSave.world_dir(ONE).path_join("world.json"), "{\"coup")
	await _open_menu()
	t.check(_status() == WorldTexts.UNREADABLE % ONE and (_menu.get_node("%SoloButton") as Button).text == "Voir ce monde", "sans copie : dit dès l'accueil (%s)" % _status())
	await _press(KEY_ENTER)
	t.check(_page() == "fiche 0" and _shown_text().contains(WorldTexts.CARD_UNREADABLE) and _button("Reprendre") == null and _on() == "Montrer son dossier"
		and _button("Mettre à la corbeille") != null, "sa fiche : ce qui reste à faire (%s)" % _on())
	await _press(KEY_ESCAPE)
	t.check(_page() == "WorldsPage" and _row(ONE).note.text == "ne s'ouvre plus", "dans la liste (%s)" % _row(ONE).note.text)
	await _click(_row(ONE).open_button)
	t.check(_page() == "fiche 0", "un clic : sa fiche")
	_backup("A~1", YESTERDAY, "hier", ONE)
	_put(WorldSave.world_dir(ONE).path_join("copies.json"), '{"format": 1, "dossier": "A~1"}')
	await _back_to_window()
	t.check(_button("Reprendre") != null and _shown_text().contains(WorldTexts.HOME_MEND), "avec une copie, il s'ouvre comme les autres")
	await _press(KEY_ESCAPE)
	t.check(_row(ONE).note.text == WorldTexts.ROW_MEND, "et la liste le dit (%s)" % _row(ONE).note.text)
	await _press(KEY_ESCAPE)
	t.check(_status().ends_with(WorldTexts.HOME_MEND) and (_menu.get_node("%SoloButton") as Button).text.begins_with("Continuer"), "l'accueil aussi (%s)" % _status())


func _test_review() -> void:
	for i in 12:
		_plain("Monde %02d" % i, i)
	await _open_menu()
	await _click(_menu.get_node("%WorldsButton"))
	var scroll: ScrollContainer = _menu.get_node("%Scroll")
	_row("Monde 09").more_button.grab_focus()
	await _settled()
	var at := scroll.scroll_vertical
	WorldShelf.throw_away("Monde 11")
	await _back_to_window()
	t.check(_row("Monde 11") == null and _on() == "••• de Monde 09" and scroll.scroll_vertical == at and at > 0, "refaite, le clavier et le défilement n'ont pas bougé (%s, %d/%d)" % [_on(), scroll.scroll_vertical, at])
	var line := _row("Monde 09")
	await _back_to_window()
	t.check(_row("Monde 09") == line, "rien n'a changé : rien n'est refait")
	WorldShelf.throw_away("Monde 09")
	await _back_to_window()
	t.check(_on() == "Monde 00", "le sien parti : le clavier sur le premier (%s)" % _on())
	# Celui qui revient se voit, même tout en bas, et même sans contour du clavier.
	scroll.scroll_vertical = 0
	_menu.open_trash()
	await _settled()
	_menu.trash_page.take_back(WorldShelf.bin().filter(func(e: Dictionary) -> bool: return e["name"] == "Monde 11")[0]["id"], "Monde 11")
	await _settled()
	await t.process_frame
	t.check(_on() == "Monde 11" and scroll.scroll_vertical > 0 and scroll.get_global_rect().grow(1.0).encloses(_row("Monde 11").get_global_rect()), "récupéré : la liste va jusqu'à lui (%s, %d)" % [_on(), scroll.scroll_vertical])
	_menu.open_card("Monde 05")
	WorldShelf.throw_away("Monde 05")
	await _back_to_window()
	t.check(_page() == "WorldsPage" and _menu.worlds_news.said() == WorldTexts.WHY_GONE % "Monde 05", "sa fiche ouverte, jeté d'ailleurs : la liste le dit (%s)" % _menu.worlds_news.said())
	await _press(KEY_ESCAPE)
	SafeFile.erase_tree(WorldSave.world_dir("Monde 00"))
	await _click(_menu.get_node("%SoloButton"))
	t.check(_page() == "HomePage" and _status().begins_with(WorldTexts.WHY_GONE % "Monde 00") and not DirAccess.dir_exists_absolute(WorldSave.world_dir("Monde 00"))
		and (_menu.get_node("%SoloButton") as Button).text == "Continuer « Monde 01 »", "à l'accueil : dit, aucun autre n'est commencé à sa place (%s)" % _status())


func _test_choosing() -> void:
	_plain(ONE, 0.01)
	_plain(TWO, 1.0)
	await _open_menu()
	await _click(_menu.get_node("%TogetherButton"))
	await _click(_menu.get_node("%HostWorldsButton"))
	t.check((_menu.get_node("%WorldsLabel") as Label).text == "Lequel ouvrir aux autres ?", "la question")
	await _click(_row(TWO).more_button)
	await _click(_button("Choisir ce monde"))
	t.check(_page() == "TogetherPage" and (_menu.get_node("%HostButton") as Button).text == "Héberger « %s »" % TWO, "pris, pas ouvert")
	await _click(_menu.get_node("%HostWorldsButton"))
	(_menu.get_node("%WorldName") as LineEdit).text = "mon ARCHIPEL"
	(_menu.get_node("%WorldName") as LineEdit).text_changed.emit("mon ARCHIPEL")
	t.check(_menu._world == ONE and (_menu.get_node("%ChooseButton") as Button).text == "Choisir ce monde", "un nom déjà pris, à une majuscule près : c'est lui (%s)" % _menu._world)
	await _click(_menu.get_node("%ChooseButton"))
	t.check(_page() == "TogetherPage" and (_menu.get_node("%HostButton") as Button).text == "Héberger « %s »" % ONE, "il se choisit")
	# Le monde choisi change de nom, puis part.
	await _click(_menu.get_node("%HostWorldsButton"))
	await _click(_row(ONE).more_button)
	await _click(_button("Renommer"))
	await _type("Ailleurs")
	await _press(KEY_ENTER)
	await _press(KEY_ESCAPE)
	await _press(KEY_ESCAPE)
	t.check(_page() == "TogetherPage" and (_menu.get_node("%HostButton") as Button).text == "Héberger « Ailleurs »", "renommé : le choix le suit (%s)" % _menu._world)
	await _click(_menu.get_node("%HostWorldsButton"))
	await _click(_row("Ailleurs").more_button)
	await _click(_button("Mettre à la corbeille"))
	await _press(KEY_ESCAPE)
	t.check((_menu.get_node("%HostButton") as Button).text == "Héberger « %s »" % TWO, "jeté : celui d'avant (%s)" % _menu._world)
	# Un nom trop long, ou fait de signes refusés.
	_menu.show_page(_menu.get_node("%HomePage"))
	await _click(_menu.get_node("%WorldsButton"))
	var field: LineEdit = _menu.get_node("%WorldName")
	field.grab_focus()
	await _type("Le pays/des")
	t.check(_menu._world == WorldShelf.clean_name("Le pays/des") and (_menu.get_node("%ChooseButton") as Button).text == "Commencer ce monde", "un nom neuf (%s)" % _menu._world)
	await _press(KEY_ENTER)
	t.check(_page() == "HomePage" and _status().begins_with("Nouveau monde « %s »" % WorldShelf.clean_name("Le pays/des")) and _on() == "Commencer", "ses règles, et le clavier sur « Commencer » (%s)" % _status())


func _test_unfinished() -> void:
	# Coupé au milieu d'un retour en arrière, à chaque geste où il laisse du travail.
	var found := 0
	for step in range(1, 40):
		_set_scene()
		_cut(step)
		WorldShelf.go_back(HERE, YESTERDAY)
		_calm()
		if not WorldShelf.is_unfinished():
			continue
		found += 1
		if found % 4 != 1: # chacun est déjà joué, sans écran, par « à chaque geste »
			continue
		await _open_menu()
		var names: Array = WorldShelf.list().map(func(e: Dictionary) -> String: return e["name"])
		t.check(not WorldShelf.is_unfinished() and names.has(HERE) and _page() == "HomePage" and _menu._world in names and _on() != "rien",
			"geste %d : fini avant l'accueil (%s, %s)" % [step, names, _on()])
		_menu.free()
	t.check(found > 2, "(%d coupures laissaient du travail)" % found)


func _test_sizes() -> void:
	var long := "Un nom qui n'en finit pas de s'allonger %02d"
	var bad := []
	for n: int in [0, 1, 40]:
		_fresh()
		for i in n:
			_plain(long % i, i, WS.RULES_VOYAGE, 200)
		for i in range(1, 9):
			_backup("A~1", "%06d_2026-12-%02dT21-14-00_ouverture_aaaa.zip" % [i, i], "h%d" % i, long % 0)
		if n > 0:
			_put(WorldSave.world_dir(long % 0).path_join("copies.json"), '{"format": 1, "dossier": "A~1"}')
		for s: Vector2i in [Vector2i(960, 540), Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1920, 1080)]:
			t.root.size = s
			await _open_menu()
			await _menu._open_worlds()
			bad.append_array(await _overflow("%s, %d mondes" % [s, n]))
			if n > 0:
				for v: Array in [["fiche", _menu.open_card.bind(long % 0)], ["nom", _menu.world_card.show_view.bind(WorldCard.View.RENAME)],
						["options", _menu.world_card.show_view.bind(WorldCard.View.OPTIONS, {}, WorldTexts.SILENT % (long % 0))],
						["copies", _menu.world_card.show_view.bind(WorldCard.View.COPIES)],
						["revenir", _menu.world_card.show_view.bind(WorldCard.View.CONFIRM, WorldShelf.copies(long % 0)[0])]]:
					(v[1] as Callable).call()
					bad.append_array(await _overflow("%s, %s" % [s, v[0]]))
			if n == 40 and s.x == 1920:
				t.check((_menu.get_node("%Scroll") as Control).custom_minimum_size.y > 500.0, "une grande fenêtre en montre plus")
			_menu.free()
	_plain(ONE, 50.0)
	# Le plus long des refus, dans une petite fenêtre : la devise laisse sa place, puis le
	# titre du jeu, qui la reprend avec la page d'après.
	t.root.size = Vector2i(960, 540)
	await _open_menu()
	var title: Control = _menu.get_node("%Title")
	var choices := [[WorldTexts.RETRY, func() -> void: pass], [WorldTexts.OPEN_ANYWAY, func() -> void: pass]]
	for turn: Array in [["accueil", _menu.show_page.bind(_menu.get_node("%HomePage"))], ["mondes", _menu._open_worlds], ["fiche", _menu.open_card.bind(ONE)]]:
		await (turn[1] as Callable).call()
		for i in 4:
			await t.process_frame
		var calm := title.visible
		_menu._refuse(WorldTexts.SILENT % (long % 0), choices)
		bad.append_array(await _overflow("refus, %s" % turn[0], 40.0))
		t.check(calm and title.visible == (turn[0] == "accueil") and not (_menu.get_node("%Subtitle") as Control).visible,
			"%s : la devise, puis le titre, ne cèdent leur place qu'au refus (%s, %s)" % [turn[0], calm, title.visible])
	_menu.free()
	for i in 20:
		WorldShelf.throw_away(long % i)
	await _open_menu()
	await _menu._open_worlds()
	_menu.open_trash()
	bad.append_array(await _overflow("corbeille"))
	_menu.trash_page.show_view(true)
	bad.append_array(await _overflow("vider"))
	t.check(bad.is_empty(), "la feuille tient, une seule liste défile, par lignes entières (%s)" % "\n".join(bad))


## Ce qui ne tient pas dans la fenêtre, sur la page montrée.
func _overflow(what: String, least := 90.0) -> Array:
	for i in 4:
		await t.process_frame
	var out := []
	var paper := (_menu.get_node("%Card") as Control).get_global_rect()
	if paper.position.y < 0.0 or paper.end.y > _menu.size.y or absf(paper.size.x - _menu.CARD_WIDTH) > 0.5:
		out.append("%s : feuille %s sur %s" % [what, paper, _menu.size])
	if (_menu.get_node("%Sheet") as ScrollContainer).get_v_scroll_bar().visible:
		out.append("%s : la feuille défile" % what)
	var list: ScrollContainer = _menu._shown_list()
	if list != null and list.size.y < least and list.get_child(0).get_child_count() > 1:
		out.append("%s : liste de %d" % [what, list.size.y])
	return out


func _test_words() -> void:
	var said := {}
	for why: String in WorldShelf.Why:
		var text := WorldTexts.why(WorldShelf.Why[why], ONE)
		t.check(text.is_empty() == (why == "NONE"), "%s : « %s »" % [why, text])
		said[text] = true
	t.check(said.size() == WorldShelf.Why.size(), "une phrase chacune")
	for found: int in [WorldHold.Found.OPEN_HERE, WorldHold.Found.SILENT, WorldHold.Found.ELSEWHERE, WorldHold.Found.IMPOSSIBLE]:
		t.check(WorldTexts.refusal(found, ONE).contains(ONE), "ouvrir, refusé (%d) : %s" % [found, WorldTexts.refusal(found, ONE)])
	var words := RegEx.create_from_string("(?i)verrou|\\buid|json|fichier|erreur|processus|chunk|backup|restaur|instance|\\bvous\\b|\\bvotre")
	var texts: Dictionary = (WorldTexts as GDScript).get_script_constant_map()
	var caught := texts.values().filter(func(v: Variant) -> bool: return v is String and words.search(v) != null)
	t.check(not texts.values().any(func(v: Variant) -> bool: return v is String and v.contains("supprim")), "un monde se met à la corbeille, il ne se « supprime » pas")
	t.check(texts.size() > 80 and caught.is_empty(), "%d textes, aucun mot technique (%s)" % [texts.size(), caught])
	t.check(WorldTexts.empty_text(["A", "B", "C", "D", "E", "F"]) == "6 mondes et leurs copies seront effacés pour de bon : « A », « B », « C », « D » et 2 autres. Personne ne pourra les retrouver.",
		WorldTexts.empty_text(["A", "B", "C", "D", "E", "F"]))
	t.check(WorldTexts.empty_text(["A", "B"]).contains("2 mondes et leurs copies") and WorldTexts.empty_text(["A", "B"]).contains("« A » et « B »") and WorldTexts.empty_text(["A"]).begins_with("« A » et ses copies"),
		"deux, un seul (%s)" % WorldTexts.empty_text(["A", "B"]))
	t.check(WorldTexts.empty_failed(["B"], 3, WorldShelf.Why.IN_USE) == WorldTexts.EMPTY_LEFT % "B" and WorldTexts.empty_failed(["B", "C"], 3, WorldShelf.Why.IN_USE).begins_with("« B » et « C » sont encore là"), "vidée en partie : ce qui reste")
	t.check(WorldTexts.leave_failed(false, true, ONE, "18 h 05").contains("le disque est plein. Si tu pars maintenant") and WorldTexts.leave_failed(true, false, ONE, "18 h 05").contains(ONE), "partir : pourquoi, et ce qu'on risque")
	var notes := {}
	for c: Dictionary in [{"why": WorldBackups.OPENED}, {"why": WorldBackups.BEFORE_RETURN}, {"why": WorldBackups.CUT}, {"why": WorldBackups.VERSION}, {"newer": true, "readable": false}, {"readable": false}]:
		c.merge({"day": 12, "newer": false, "readable": true, "why": WorldBackups.OPENED, "made_at": ""})
		notes[WorldTexts.copy_note(c).replace("\u00a0", " ")] = true
	t.check(notes.keys() == ["jour 12", "jour 12 · avant ton retour en arrière", "jour 12 · partie interrompue", "jour 12 · avant la mise à jour du jeu", "d'une version plus récente du jeu", "ne se lit plus"], "au bout d'une copie (%s)" % [notes.keys()])


# --- En vrai --------------------------------------------------------------------------------

## Le menu est la scène du jeu, comme au lancement.
func _start_at_menu() -> void:
	await _open_menu()
	t.current_scene = _menu


## Attend que la scène montrée ait le fichier `path`.
func _scene(path: String) -> Node:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < WAIT_MS:
		await t.process_frame
		var s: Node = t.current_scene
		if s != null and s.scene_file_path == path and s.is_node_ready():
			return s
	return null


func _test_insist() -> void:
	var session: Node = t.root.get_node("Session")
	WorldHold.patience_ms = 250
	_peek_open(WORLD)
	_freeze(WORLD)
	await _start_at_menu()
	await _click(_menu.get_node("%SoloButton"))
	t.check(_status() == WorldTexts.SILENT % WORLD, "muet (%s)" % _status())
	await _click(_menu.offers.get_child(1))
	var game := await _scene("res://scenes/game.tscn")
	t.check(game != null and game.server.is_running() and game.server.guard.hold.is_mine() and not session.force_open, "« L'ouvrir quand même » : ouvert, le monde est à ce jeu")
	if game == null:
		return
	t.check(not t.auto_accept_quit, "fermer la fenêtre passera par le jeu")
	game.quit_to_menu()
	_menu = await _scene("res://scenes/main.tscn")
	t.check(_menu != null and _status().contains("t'attend") and t.auto_accept_quit, "et refermé comme d'habitude (%s)" % (_status() if _menu != null else "pas de menu"))
	# Le sac de ce pseudo est à un autre ordinateur, et d'autres y ont joué.
	var file := WorldSave.world_dir(WORLD).path_join(WorldSave.player_file(Nickname.key_of(session.get_nickname())))
	var bag: Dictionary = SafeFile.read_json(file)
	bag["proof"] = "ailleurs"
	_put(file, JSON.stringify(bag))
	var world_file := WorldSave.world_dir(WORLD).path_join("world.json")
	var data: Dictionary = SafeFile.read_json(world_file)
	data["had_guests"] = true
	_put(world_file, JSON.stringify(data))
	await _click(_menu.get_node("%SoloButton"))
	await t.process_frame
	_menu = await _scene("res://scenes/main.tscn")
	t.check(_menu != null and _status() == WorldTexts.BAG_ELSEWHERE % session.get_nickname() and _menu.offers.is_visible_in_tree(), "son sac est ailleurs : dit au menu (%s)" % (_status() if _menu != null else ""))
	if _menu == null or not _menu.offers.visible:
		return
	await _click(_menu.offers.get_child(0))
	game = await _scene("res://scenes/game.tscn")
	t.check(game != null and game.server.is_running() and not session.claim_local, "« C'est moi, reprendre son sac » : on entre")
	if game == null:
		return
	game.quit_to_menu()
	_menu = await _scene("res://scenes/main.tscn")
	t.check(SafeFile.read_json(file).get("proof") != "ailleurs", "et le sac est à cet ordinateur maintenant")
	session.stop()


func _test_leaving() -> void:
	var session: Node = t.root.get_node("Session")
	_peek_open(WORLD)
	await _start_at_menu()
	await _click(_menu.get_node("%SoloButton"))
	var game := await _scene("res://scenes/game.tscn")
	if game == null:
		t.check(false, "la partie s'ouvre")
		return
	var start := Time.get_ticks_msec()
	while game.local_player == null and Time.get_ticks_msec() - start < WAIT_MS:
		await t.process_frame
	t.check(game.local_player != null, "le Passeur est là")
	var hud: Hud = game.hud
	var quit: Button = hud.get_node("%QuitButton")
	var ordinary := quit.text
	hud.open_pause()
	t.check(not hud._leave_text.visible and not hud._leave_button.visible, "la pause ordinaire")
	SafeFile.probe = func(_what: String, _path: String) -> Error: return ERR_FILE_CANT_WRITE
	Engine.print_error_messages = false # le jeu le note à chaque essai : c'est ce qu'on veut
	quit.pressed.emit()
	await t.process_frame
	t.check(t.current_scene == game and hud.pause_panel.visible and hud._leave_text.is_visible_in_tree() and hud._leave_text.text.begins_with("Ton monde n'a pas pu s'enregistrer")
		and hud._leave_text.text.contains(WorldDates.TIED + "h") and quit.text == "Réessayer et revenir au menu" and quit.has_focus(), "pas enregistré : on reste, et on sait pourquoi (%s)" % hud._leave_text.text)
	var sheet: Control = hud.get_node("Pause/Center/Panel")
	var journal: Button = hud.pause_panel.find_child("JournalButton", true, false)
	await t.process_frame
	t.check(not journal.is_visible_in_tree() and sheet.size.y < 500.0, "une question à la fois, qui tient dans une petite fenêtre (%s)" % sheet.size)
	hud.close_pause()
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await t.process_frame
	t.check(t.current_scene == game and hud.pause_panel.visible and hud._leave_button.is_visible_in_tree() and game._close_asked, "fermer la fenêtre : demandé une fois aussi")
	_calm()
	t.check(game.server.save_all() == OK and not hud._leave_text.visible and journal.is_visible_in_tree() and quit.text == ordinary and not game._close_asked, "arrangé : la pause redevient ordinaire, et la question est oubliée")
	SafeFile.probe = func(_what: String, _path: String) -> Error: return ERR_FILE_CANT_WRITE
	quit.pressed.emit()
	await t.process_frame
	(hud._leave_button as Button).pressed.emit()
	_menu = await _scene("res://scenes/main.tscn")
	Engine.print_error_messages = true
	t.check(_menu != null, "« Partir sans enregistrer » : au menu")
	session.stop()
