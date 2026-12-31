class_name JournalPanel
extends Control
## Le carnet de route à l'écran (touche J, jalon 8) : une double page de
## papier écru, à l'encre brun-noir. Affichage seulement : le carnet est tenu
## par le serveur, on en montre la copie du client (scenes/game.gd), remise à
## jour à l'ouverture (request_journal).
##
## - En-tête : « Carnet de route de Léa » (page de gauche) ; « Jour 12 du
##   monde · 6 jours de voyage » (page de droite).
## - Les onglets en rubans sur le bord droit, chacun avec son nom : Contrées,
##   Matières, Savoir-faire, Pierres, Bêtes, Créatures (seulement quand on en a
##   rencontré une : avant, le carnet n'en dit rien), Voyages.
## - Page de gauche : la liste ; page de droite : le détail de l'entrée
##   choisie. Une entrée notée : icône, nom, « jour N » ; une page encore
##   vide : « …… » puis son indice entre guillemets, au crayon (gris ET
##   italique ET « …… » : jamais d'information par la couleur seule). Aucun
##   pourcentage, aucun « x/y ».
## - Pierres (jalon 9) : la Pierre-Mère en tête (son état en mots, jamais un
##   compte), puis les pierres de chemin vues, par contrée puis par jour ;
##   une page au crayon par contrée terrestre sans pierre vue ; puis les
##   fragments lus, dans l'ordre du fil. Jamais le nombre de pierres du monde.
##   Monde sans pierres : rien à remplir.
## - Bêtes (jalon 10) : les espèces vues (dessin, caractère une fois
##   approchée, présent, faits notés avec leur jour, jamais comptés), puis une
##   page au crayon par espèce des contrées du carnet ; s'il en manque
##   d'autres, une seule ligne. Monde sans bêtes : rien à remplir.
## - Voyages : le journal daté (calculé à partir des jours des entrées, et
##   des pierres rallumées par soi), les chiffres, et les tampons des étapes.
## - Les entrées notées depuis la dernière ouverture portent ✦ (mémoire du
##   client seulement).
## - Clavier : ← → onglet, ↑ ↓ entrée (Voyages : la page de gauche défile),
##   Page ↑ ↓ : la page de droite défile ; J ou Échap ferme. Tant qu'il est
##   ouvert, il garde les touches (comme le sac) ; Tab, M et T le ferment et
##   laissent passer la touche (le sac, la carte ou la page des touches s'ouvre
##   à sa place).
## Entrées et catégories inconnues (pack absent, version plus récente) :
## ignorées à l'affichage.

signal closed
## « Revoir l'aurore » (Pierre-Mère embrasée, onglet Pierres) : le HUD ferme
## le carnet et la partie fait passer l'aurore (client/aurora.gd).
signal aurora_requested

enum Tab { REGIONS, MATERIALS, SKILLS, STONES, BEASTS, GREAT, TRAVELS }
const TAB_NAMES: Array[String] = ["Contrées", "Matières", "Savoir-faire", "Pierres", "Bêtes", "Créatures", "Voyages"]
## Catégorie du carnet listée par chaque onglet ("" : Voyages ; Pierres :
## les pierres, puis les fragments).
const TAB_CATEGORIES: Array[String] = [Journal.CONTREES, Journal.MATIERES, Journal.SAVOIR_FAIRE, Journal.PIERRES,
	Journal.BETES, Journal.GRANDES, ""]
## Couleur de chaque ruban, et de la couverture (palette du Passeur). Pierres :
## le turquoise des pierres de chemin.
const TAB_COLOR_KEYS: Array[String] = ["waystone:rouille", "waystone:sapin", "waystone:marine", "waystone:lagon",
	"waystone:mousse", "waystone:noisette", "waystone:ocre"]
const COVER_COLOR_KEY := "waystone:noisette"
## Plein des symboles d'une pierre rallumée et de la Mère embrasée (le code
## froid / chaud des pierres, assez foncé pour le papier).
const STONE_LIT_COLOR_KEY := "waystone:lagon"
const MOTHER_LIT_COLOR_KEY := "waystone:ocre"
## Geste du savoir-faire -> bloc ou objet qui le représente (son icône).
const GESTURE_ICONS := {
	Journal.FOUND_BASE: Blocks.TOTEM,
	Journal.SUMMON_RAFT: Blocks.PLANKS,
	Journal.TAKE_HELM: Blocks.LOG,
	Journal.DRIFT: "waystone:crab_shell",
	Journal.EXTEND_RAFT: Blocks.GLASS,
	Journal.HOME_ABOARD: Blocks.BUNK,
	Journal.GO_HOME: Blocks.CAMPFIRE,
	Journal.LIGHT_NIGHT: Blocks.LANTERN,
	Journal.WELCOME_GUEST: Blocks.WORKBENCH,
	Journal.RELIGHT_STONE: Blocks.WAYSTONE_LIT,
	Journal.PASS_STONE: Blocks.PASSAGE_STONE,
	Journal.STUMP: Blocks.LOG,
	Journal.TEND_ANIMAL: "waystone:feather",
	Journal.SHOO_ANIMAL: "waystone:shed_antler",
	Journal.FEED_ANIMAL: "waystone:berries",
	Journal.EAT: "waystone:berry_tart",
	Journal.REST_BY_FIRE: Blocks.CAMPFIRE,
}

## Textes fixes.
const BLANK := "……"
const NEW_MARK := "✦"
const GROUP_RECIPES := "Recettes"
const GROUP_GESTURES := "Gestes"
const NUMBERS_TITLE := "En chiffres"
const STAMPS_TITLE := "Étapes"
const EMPTY_LOG_HINT := "Le voyage commence à peine."
## Onglet Pierres : intertitre des fragments, des pierres d'une contrée que
## ce jeu ne connaît pas, et la ligne d'un monde sans pierres.
const GROUP_FRAGMENTS := "Fragments gravés"
const GROUP_ELSEWHERE := "Ailleurs"
const NO_STONES_TEXT := "Pas de pierres de chemin dans ce monde."
## Onglet Bêtes : la ligne d'une partie sans bêtes (monde sans bêtes, ou
## aucune cette fois : game.gd, rules_of), celle des espèces des
## contrées pas encore vues (rien d'autre dans l'onglet : la suivante), et le
## rappel du bas. Page d'une espèce : son présent, ou son absence.
const NO_BEASTS_TEXT := "Pas de bêtes dans cette partie."
const OTHER_BEASTS_TEXT := "D'autres bêtes vivent ailleurs."
const SOME_BEASTS_TEXT := "Des bêtes vivent sur cette île. Va doucement : elles se montrent."
const SCARE_TEXT := "Frapper ({break_block}) fait fuir une bête ; elle se méfiera de toi."
const GIFT_TEXT := "Laisse parfois : %s."
const NO_GIFT_TEXT := "Ne laisse rien : une caresse suffit."
## La Pierre-Mère embrasée (étape 7) : l'épilogue (étape « La Pierre-Mère »
## du carnet), ou la ligne de qui est venu après ; le bouton de l'aurore
## (la touche Entrée aussi, jamais Espace : c'est le saut).
const EPILOGUE_TITLE := "Épilogue"
const MOTHER_BEFORE_TEXT := "Elle brûlait déjà à ton arrivée."
const AURORA_BUTTON_TEXT := "Revoir l'aurore"
## Mots de « découvert d'abord par » selon la catégorie : [un autre, soi].
const DISCOVERY_WORDS := {
	Journal.PIERRES: ["Trouvée d'abord par %s, jour %d.", "Tu es le premier Passeur à l'avoir trouvée."],
	Journal.FRAGMENTS: ["Lu d'abord par %s, jour %d.", "Tu es le premier Passeur à l'avoir lu."],
	Journal.BETES: ["Vue d'abord par %s, jour %d.", "Tu es le premier Passeur à l'avoir vue."],
}
const DISCOVERY_DEFAULT: Array[String] = ["Découvert d'abord par %s, jour %d.", "Tu es le premier Passeur à l'avoir vu."]
const FOOTER_LEFT := "← → : onglet    ↑ ↓ : parcourir"
const FOOTER_RIGHT := "Page ↑ ↓ : défiler    {toggle_journal} ou Échap : fermer"
## Espace insécable des milliers (« 1 204 »).
const NBSP := "\u00a0"

## Mise en page (px).
const SCREEN_MARGIN := 16.0
const COVER_BORDER := 10.0
const PAGE_MARGIN_X := 28
const PAGE_MARGIN_TOP := 18
const PAGE_MARGIN_BOTTOM := 12
const HEADER_HEIGHT := 38.0
const SPINE_SHADE_WIDTH := 30.0
const SPINE_SHADE := 0.13
const COVER_RADIUS := 8
const RIBBON_WIDTH := 132.0
const RIBBON_SELECTED_EXTRA := 16.0
const RIBBON_HEIGHT := 40.0
const RIBBON_GAP := 8.0
const RIBBON_TOP := 64.0
const RIBBON_RADIUS := 6
## Part du papier dans la couleur des rubans : des rubans de tissu, pas des
## boutons vifs, où l'encre se lit partout.
const RIBBON_FADED := 0.52
const RIBBON_PADDING := 14
const ROW_GAP := 2
const ROW_PADDING := 4
const ROW_ICON := 26.0
const DETAIL_ICON := 48.0
## Le paysage d'une contrée, en tête de sa page (px ; toute la largeur).
const REGION_DRAWING := 178.0
## Dessin d'une bête sur sa page (au plus AnimalIcons.SIDE : jamais agrandi).
const BEAST_DRAWING := 112.0
const STAMP_SIDE := 40.0
const STAMP_GAP := 6
const PARAGRAPH_GAP := 10
const RULE_HEIGHT := 1.0
const RULE_ALPHA := 0.35
const SELECTED_BG_ALPHA := 0.08
const SELECTED_BORDER := 3
const META_ALPHA := 0.75
## Contraste minimal (WCAG, texte court et gras d'un bouton : 3:1) entre le
## nom d'un ruban et sa couleur ; en pratique de 4,3:1 (rouille) à 7:1.
const RIBBON_MIN_CONTRAST := UiStyle.TEXT_CONTRAST
## Tailles du texte (le corps : WS.JOURNAL_BODY_FONT_SIZE).
const TITLE_FONT_SIZE := UiStyle.TITLE
## Le titre rapetisse jusque-là pour qu'un long pseudo y tienne en entier.
const TITLE_FONT_SIZE_MIN := UiStyle.HEADING
const HEADER_FONT_SIZE := UiStyle.TEXT
const HEADING_FONT_SIZE := UiStyle.HEADING
const SMALL_FONT_SIZE := UiStyle.SMALL
const DETAIL_TITLE_FONT_SIZE := UiStyle.TITLE
const RIBBON_FONT_SIZE := UiStyle.TEXT

## Copie du carnet (le serveur fait foi), découvertes du monde, « un second
## pseudo est venu ? », point d'arrivée, pseudo du joueur, heure du monde.
var journal: Journal
var discoveries: Discoveries
var had_guests_getter: Callable
var arrival := Vector3.ZERO
var nickname := ""
## Pierres de chemin reçues (même objet que la partie, Hud.waystones) : onglet
## Pierres, noms des pierres dans le journal daté.
var waystones: Waystones
## Règles du monde reçues (jalon 10) : sans corps, pas de tampon
## « Réveillé chez soi » à attendre ; sans bêtes, ni page ni tampon pour elles
## (null : on ne sait pas, voir page_entries et stamp_keys).
var world_rules: WorldRules
var world_time := 0.0
## Ce que l'on sait de la tortue-île : () -> {"side": « à l'est »…, "asleep"}, {} sans elle.
var turtle: Callable
## Onglet affiché et entrée choisie (rang parmi les entrées de l'onglet).
var tab: int = Tab.REGIONS
var selected := 0
## Entrées déjà vues à une ouverture précédente (« catégorie|clé ») : les
## autres portent ✦.
var _seen := {}
## Entrées de l'onglet (sans les intertitres) et leurs lignes à l'écran.
var _entries: Array[Dictionary] = []
var _rows: Array[Control] = []
## Ligne à amener dans la vue à la prochaine image (_ensure_visible).
var _row_to_show: Control
var _book := Rect2()
var _ribbons: Array[Button] = []
var _left: VBoxContainer
var _right: VBoxContainer
var _title_label: Label
var _day_label: Label
var _tab_heading: Label
var _list_scroll: ScrollContainer
var _list: VBoxContainer
var _detail_scroll: ScrollContainer
var _detail: VBoxContainer
var _footer_left: Label
var _footer_right: Label
## Bouton « Revoir l'aurore » du détail affiché (null sans).
var _aurora_button: Button
var _italic := UiStyle.italic()
var _bold := UiStyle.bold()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiStyle.theme()
	visible = false
	for i in TAB_NAMES.size():
		var b := Button.new()
		b.name = "Ribbon_%d" % i
		b.text = TAB_NAMES[i]
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", RIBBON_FONT_SIZE)
		var text_color := ribbon_text_color(ribbon_color(TAB_COLOR_KEYS[i]))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(state, text_color)
		b.pressed.connect(func() -> void: select_tab(i))
		add_child(b)
		_ribbons.append(b)
	_left = _page_box("LeftPage")
	_right = _page_box("RightPage")
	_title_label = _label("", TITLE_FONT_SIZE, _ink(), UiStyle.title_font())
	_title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_label.custom_minimum_size.y = HEADER_HEIGHT
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_title_label.resized.connect(_fit_title)
	_left.add_child(_title_label)
	_left.add_child(_rule())
	_tab_heading = _label("", HEADING_FONT_SIZE, _ink(META_ALPHA), _bold)
	_left.add_child(_tab_heading)
	_list_scroll = _scroll()
	_list = _scroll_box(_list_scroll, ROW_GAP)
	_left.add_child(_list_scroll)
	_footer_left = _label(FOOTER_LEFT, SMALL_FONT_SIZE, _pencil())
	_footer_left.autowrap_mode = TextServer.AUTOWRAP_OFF
	_left.add_child(_footer_left)
	_day_label = _label("", HEADER_FONT_SIZE, _ink())
	_day_label.custom_minimum_size.y = HEADER_HEIGHT
	_day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_day_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_right.add_child(_day_label)
	_right.add_child(_rule())
	_detail_scroll = _scroll()
	_detail = _scroll_box(_detail_scroll, PARAGRAPH_GAP)
	_right.add_child(_detail_scroll)
	_footer_right = _label("", SMALL_FONT_SIZE, _pencil())
	_footer_right.autowrap_mode = TextServer.AUTOWRAP_OFF
	_footer_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_right.add_child(_footer_right)
	resized.connect(_layout)
	_layout()


# --- Ouvrir, fermer, naviguer ----------------------------------------------------------

## À appeler une fois (arrivée dans le monde) : copie du carnet, découvertes,
## « had_guests », point d'arrivée, pseudo. Ce qui est déjà noté ne porte
## pas ✦.
func setup(p_journal: Journal, p_discoveries: Discoveries, p_had_guests: Callable, p_arrival: Vector3,
		p_nickname: String) -> void:
	journal = p_journal
	discoveries = p_discoveries
	had_guests_getter = p_had_guests
	arrival = p_arrival
	nickname = p_nickname
	mark_all_seen()


func open_journal() -> void:
	visible = true
	refresh()


func close_journal() -> void:
	if visible:
		visible = false
		mark_all_seen()
		closed.emit()


## Tout ce qui est noté devient « déjà vu » (plus de ✦).
func mark_all_seen() -> void:
	if journal == null:
		return
	for cat in Journal.CATEGORIES:
		for key in journal.keys_of(cat):
			_seen[_id(cat, key)] = true


## Vrai si l'entrée est notée et pas encore vue à une ouverture précédente.
func is_new(cat: String, key: String) -> bool:
	return journal != null and journal.has(cat, key) and not _seen.has(_id(cat, key))


## Un autre onglet s'ouvre en haut de ses deux pages (Voyages : le jour le
## plus récent).
func select_tab(t: int) -> void:
	t = posmod(t, TAB_NAMES.size())
	if not is_tab_shown(t): # un ruban absent se saute, dans le sens où l'on va
		t = posmod(t + (-1 if t < tab and tab - t == 1 else 1), TAB_NAMES.size())
	tab = t
	selected = 0
	_list_scroll.scroll_vertical = 0
	_detail_scroll.scroll_vertical = 0
	refresh(false)


func is_tab_shown(t: int) -> bool:
	return t != Tab.GREAT or not great_entries(journal, _turtle_news()).is_empty()


func _turtle_news() -> Dictionary:
	return turtle.call() if turtle.is_valid() else {}


func select_entry(i: int) -> void:
	if _entries.is_empty():
		selected = 0
		return
	selected = clampi(i, 0, _entries.size() - 1)
	_detail_scroll.scroll_vertical = 0
	_update_selection()


## Clé de l'entrée choisie ("" : aucune).
func selected_key() -> String:
	return str(_entries[selected]["key"]) if selected < _entries.size() else ""


func entry_count() -> int:
	return _entries.size()


## Le carnet garde toutes les touches tant qu'il est ouvert. J ou Échap le
## ferment ; Tab (sac) et M (carte) le ferment et passent au HUD, qui ouvre
## l'autre panneau ; ← → changent d'onglet, ↑ ↓ d'entrée, Page ↑ ↓ font
## défiler la page de droite. La molette fait défiler la page qu'elle survole
## (événement souris : pas gardé).
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("toggle_bag") or event.is_action_pressed("toggle_map") \
			or event.is_action_pressed("toggle_keys"):
		close_journal()
		return
	var handled := event is InputEventKey
	if event.is_action_pressed("toggle_journal") or event.is_action_pressed("pause"):
		close_journal()
	elif event.is_action_pressed("ui_left", true):
		select_tab(tab - 1)
	elif event.is_action_pressed("ui_right", true):
		select_tab(tab + 1)
	elif event.is_action_pressed("ui_up", true):
		_step(-1)
	elif event.is_action_pressed("ui_down", true):
		_step(1)
	elif event.is_action_pressed("ui_page_up", true):
		scroll_detail(-1)
	elif event.is_action_pressed("ui_page_down", true):
		scroll_detail(1)
	elif is_enter_key(event) and _aurora_button != null:
		aurora_requested.emit()
	if handled:
		get_viewport().set_input_as_handled()


## Vrai pour la touche Entrée (ou celle du pavé numérique) pressée. Pas
## l'action ui_accept : elle comprend Espace, le saut, qu'on presse par
## réflexe en ouvrant le carnet.
static func is_enter_key(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return false
	var code := k.keycode if k.keycode != KEY_NONE else k.physical_keycode
	return code == KEY_ENTER or code == KEY_KP_ENTER


## ↑ ↓ : entrée précédente ou suivante ; sur Voyages (pas d'entrées), la
## page de gauche défile.
func _step(delta: int) -> void:
	if _entries.is_empty():
		_list_scroll.scroll_vertical += delta * int(_list_scroll.size.y / 3.0)
		return
	select_entry(selected + delta)


## Page ↑ ↓ : la page de droite défile d'un tiers de sa hauteur.
func scroll_detail(delta: int) -> void:
	_detail_scroll.scroll_vertical += delta * int(_detail_scroll.size.y / 3.0)


func list_scroll_position() -> int:
	return _list_scroll.scroll_vertical


func detail_scroll_position() -> int:
	return _detail_scroll.scroll_vertical


# --- Contenu (fonctions pures, testées sans affichage) ---------------------------------

## Entrées de l'onglet `t` : [{group, cat, key, noted, day}] — dans chaque
## groupe, les entrées notées (par jour, puis dans l'ordre des données), puis
## les pages encore vides. Savoir-faire : les recettes, puis les gestes ;
## « Accueillir quelqu'un » n'a pas de page vide tant qu'aucun second pseudo
## n'est venu, ni « Manger » et « Se reposer au coin du feu » dans un monde où
## cela n'existe pas (`rules` ; null : on ne sait pas, pas de page vide), ni les
## gestes envers les bêtes dans un monde sans bêtes.
## Pierres : stone_entries (`ws` : les pierres reçues). Bêtes : beast_entries.
## Grandes créatures : great_entries (`news` : où est la tortue).
## Les entrées notées que le contenu du carnet ne décrit pas sont ignorées.
static func page_entries(t: int, j: Journal, had_guests: bool, ws: Waystones = null,
		rules: WorldRules = null, news := {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if t < 0 or t >= TAB_CATEGORIES.size() or TAB_CATEGORIES[t].is_empty():
		return out
	var cat := TAB_CATEGORIES[t]
	if cat == Journal.PIERRES:
		return stone_entries(j, ws)
	if cat == Journal.BETES:
		return beast_entries(j, rules)
	if cat == Journal.GRANDES:
		return great_entries(j, news)
	if cat != Journal.SAVOIR_FAIRE:
		out.append_array(_group_entries(cat, CarnetContent.keys_of(cat), j, ""))
		return out
	var recipes: Array[String] = []
	for r: Dictionary in Recipes.LIST:
		recipes.append(Journal.recipe_key(r["key"]))
	# Gestes qui n'ont pas (encore) lieu d'être dans ce monde.
	var no_beasts := rules != null and not rules.animals_enabled()
	var absent := {
		Journal.TEND_ANIMAL: no_beasts,
		Journal.SHOO_ANIMAL: no_beasts,
		Journal.FEED_ANIMAL: no_beasts,
		Journal.WELCOME_GUEST: not had_guests,
		Journal.EAT: rules == null or not rules.appetite_enabled(),
		Journal.REST_BY_FIRE: rules == null or not rules.body_enabled(),
	}
	var gestures: Array[String] = []
	for key in CarnetContent.keys_of(cat):
		if not recipes.has(key) and (not absent.get(key, false) or (j != null and j.has(cat, key))):
			gestures.append(key)
	out.append_array(_group_entries(cat, recipes, j, GROUP_RECIPES))
	out.append_array(_group_entries(cat, gestures, j, GROUP_GESTURES))
	return out


## Grandes créatures : rien avant d'en avoir rencontré une, puis une page vide pour chacune de
## celles qui se montrent. La tortue suit son `news` ({"side", "asleep"}, vide sans elle), et
## l'on entend parler d'elle avant toute rencontre : au large, ou dès qu'on a pris la barre.
static func great_entries(j: Journal, news: Dictionary) -> Array[Dictionary]:
	if j == null:
		return []
	var cat := Journal.GRANDES
	var keys := CarnetContent.keys_of(cat)
	var met := keys.any(func(k: String) -> bool: return j.has(cat, k))
	var told := met or j.has(Journal.CONTREES, Journal.REGION_OPEN_SEA) or j.has(Journal.SAVOIR_FAIRE, Journal.TAKE_HELM)
	var out := _group_entries(cat, keys.filter(func(k: String) -> bool:
		return j.has(cat, k) or (told and not news.is_empty() if k == GreatBeasts.TURTLE else met and GreatBeasts.is_met(k))), j, "")
	for e in out:
		if e["key"] == GreatBeasts.TURTLE:
			e["hint"] = CarnetContent.turtle_line(CarnetContent.FIELD_HINT, news.get("side", ""))
	return out


static func _group_entries(cat: String, keys: Array[String], j: Journal, group: String) -> Array[Dictionary]:
	var noted: Array[Dictionary] = []
	var blank: Array[Dictionary] = []
	for i in keys.size():
		var key := keys[i]
		var has := j != null and j.has(cat, key)
		var e := {"group": group, "cat": cat, "key": key, "noted": has, "order": i,
			"day": Journal.entry_day(j.entries[cat][key]) if has else 0}
		(noted if has else blank).append(e)
	noted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["day"] < b["day"] or (a["day"] == b["day"] and a["order"] < b["order"]))
	return noted + blank


## Onglet Pierres : [{group, cat, key, noted, order, day, hint?}] —
## - la Pierre-Mère (notée, ou au crayon si le monde a des pierres) ;
##   embrasée, elle est à l'encre pour tous, même sans l'avoir approchée
##   (sa page porte l'épilogue et « Revoir l'aurore ») ;
## - les pierres de chemin du carnet, par contrée (terrestres dans l'ordre
##   de WS.JOURNAL_LAND_REGIONS, puis îlots, cimes, les autres, et celles
##   que la liste reçue ne connaît pas en dernier), puis par jour ; une
##   contrée terrestre qui a une pierre mais aucune de vue : une page au
##   crayon (« Quelque part dans le marais, une pierre dort. », ou « Un filon
##   affleure dans le marais. » dès qu'un de ses rochers est noté, champ
##   « hint ») ;
## - les fragments lus, dans l'ordre du fil (celui des données) ; aucun : une
##   page au crayon, seulement si des pierres sont reçues (une Mère seule
##   n'en donne pas).
## Jamais le nombre de pierres ni de fragments du monde. Sans pierres dans
## le monde (`ws` null ou vide) : seulement ce qui est noté.
static func stone_entries(j: Journal, ws: Waystones) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cat := Journal.PIERRES
	var world := ws != null and ws.has_any()
	var noted_mother := j != null and j.has(cat, WS.MOTHER_KEY)
	var lit_mother := ws != null and ws.mother != null and ws.mother.lit
	if noted_mother or (world and ws.mother != null):
		var e := _entry("", cat, WS.MOTHER_KEY, j, 0)
		e["noted"] = e["noted"] or lit_mother
		out.append(e)
	# Pierres vues, rangées par contrée.
	var by_region := {}
	if j != null:
		for key in j.keys_of(cat):
			if key == WS.MOTHER_KEY or not CarnetContent.has_entry(cat, key):
				continue
			var s: Waystones.Stone = ws.stones.get(key) if ws != null else null
			var region := s.region if s != null else ""
			if not by_region.has(region):
				by_region[region] = []
			(by_region[region] as Array).append(_entry("", cat, key, j, 0))
	var regions: Array[String] = []
	regions.append_array(WS.JOURNAL_LAND_REGIONS)
	for r: String in [Journal.REGION_ISLETS, Journal.REGION_PEAKS]:
		regions.append(r)
	var others: Array = by_region.keys().filter(func(r: String) -> bool: return not regions.has(r) and r != "")
	others.sort()
	for r: String in others:
		regions.append(r)
	regions.append("")
	for region in regions:
		var group := CarnetContent.name_of(Journal.CONTREES, region) if region != "" else GROUP_ELSEWHERE
		var seen: Array = by_region.get(region, [])
		if seen.is_empty():
			if world and WS.JOURNAL_LAND_REGIONS.has(region) and _region_has_stone(ws, region):
				var family := WS.WAYSTONE_KEY_PREFIX.trim_suffix(".")
				var field := CarnetContent.FIELD_HINT_VEIN if _vein_read_in(ws, region) else CarnetContent.FIELD_HINT_REGION
				var hint := CarnetContent.field_of(cat, family, field, CarnetContent.hint_of(cat, family))
				var e := _entry(group, cat, region, null, 0)
				e["hint"] = hint.format({"dans_contree": Waystones.in_region(region)})
				out.append(e)
			continue
		seen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["day"] < b["day"] or (a["day"] == b["day"] and str(a["key"]) < str(b["key"])))
		for e: Dictionary in seen:
			e["group"] = group
			out.append(e)
	# Fragments lus, dans l'ordre du fil.
	var fcat := Journal.FRAGMENTS
	var fragments: Array[Dictionary] = []
	var data_keys := CarnetContent.keys_of(fcat)
	for i in data_keys.size():
		if j != null and j.has(fcat, data_keys[i]):
			fragments.append(_entry(GROUP_FRAGMENTS, fcat, data_keys[i], j, i))
	if fragments.is_empty() and ws != null and not ws.stones.is_empty() and not data_keys.is_empty():
		fragments.append(_entry(GROUP_FRAGMENTS, fcat, data_keys[0], null, 0))
	out.append_array(fragments)
	return out


## Onglet Bêtes : les espèces notées (par jour), puis une page au crayon par
## espèce qui vit dans une contrée déjà au carnet. Les autres ne sont pas
## montrées une à une (beast_notes). Sans bêtes dans le monde (`rules` null ou
## règle fausse) : seulement ce qui est noté. Une espèce que ce jeu ne connaît
## pas (pack absent) reste dans le carnet, sans page.
static func beast_entries(j: Journal, rules: WorldRules) -> Array[Dictionary]:
	var shown: Array[String] = []
	for key in CarnetContent.keys_of(Journal.BETES):
		if (j != null and j.has(Journal.BETES, key)) or (_has_beasts(rules) and _lives_nearby(key, j)):
			shown.append(key)
	return _group_entries(Journal.BETES, shown, j, "")


static func _has_beasts(rules: WorldRules) -> bool:
	return rules != null and rules.animals_enabled()


## Vrai si l'espèce `key` vit dans une contrée du carnet `j`.
static func _lives_nearby(key: String, j: Journal) -> bool:
	return j != null and (Animals.species(key)["regions"] as Array).any(func(region: String) -> bool:
		return j.has(Journal.CONTREES, region))


## Ce que dit le bas de l'onglet Bêtes : [celles qui n'ont pas de page ici
## ("" : aucune), le rappel sur les coups ("" sans bêtes)]. Jamais combien.
static func beast_notes(j: Journal, rules: WorldRules) -> PackedStringArray:
	if not _has_beasts(rules):
		return ["" if not beast_entries(j, rules).is_empty() else NO_BEASTS_TEXT, ""]
	var pages := beast_entries(j, rules).size()
	var others := ""
	if pages == 0:
		others = SOME_BEASTS_TEXT
	elif pages < CarnetContent.keys_of(Journal.BETES).size():
		others = OTHER_BEASTS_TEXT
	return [others, KeyLabels.fill(SCARE_TEXT)]


## « Où : sur les cimes enneigées et dans la montagne. », "" si on ne sait pas.
static func beast_where_text(key: String) -> String:
	var where := PackedStringArray()
	for region: String in Animals.species(key)["regions"]:
		where.append(Waystones.in_region(region))
	return "" if where.is_empty() else "Où : %s." % Journal.join_and(where)


## « Laisse parfois : Bois de mue. », ou qu'une caresse lui suffit.
static func beast_gift_text(key: String) -> String:
	var gift: Dictionary = Animals.species(key)["gift"]
	return NO_GIFT_TEXT if gift.is_empty() else GIFT_TEXT % Items.display_name(gift["item"])


## Faits notés sur l'espèce `key` : [[texte, jour]], dans l'ordre de
## Journal.FACTS (son caractère d'abord). Un fait inconnu, ou sans texte pour
## cette espèce, n'est pas montré.
static func beast_facts(j: Journal, key: String) -> Array:
	var out := []
	if j == null:
		return out
	for fact in Journal.FACTS:
		var text := CarnetContent.fact_text(Journal.BETES, key, fact)
		if j.has_fact(Journal.BETES, key, fact) and not text.is_empty():
			out.append([KeyLabels.fill(text), j.fact_day(Journal.BETES, key, fact)])
	return out


static func _entry(group: String, cat: String, key: String, j: Journal, order: int) -> Dictionary:
	var has := j != null and j.has(cat, key)
	return {"group": group, "cat": cat, "key": key, "noted": has, "order": order,
		"day": Journal.entry_day(j.entries[cat][key]) if has else 0}


## Vrai si une pierre de la liste reçue est dans la contrée `region`.
static func _region_has_stone(ws: Waystones, region: String) -> bool:
	for key: String in ws.stones:
		if (ws.stones[key] as Waystones.Stone).region == region:
			return true
	return false


## Vrai si un rocher du filon d'une pierre endormie de la contrée est noté.
static func _vein_read_in(ws: Waystones, region: String) -> bool:
	for key: String in ws.stones:
		var s: Waystones.Stone = ws.stones[key]
		if s.region == region and not s.lit and not s.seen.is_empty():
			return true
	return false


## Nom d'une entrée : celui des données du carnet ; une recette sans données
## (pack) : le nom de ce qu'elle donne ; un objet sans données : le sien ;
## une pierre de chemin : rempli d'après la liste reçue `ws` (« Pierre de
## chemin du marais » ; absente : « … lointaine »).
static func entry_name(cat: String, key: String, ws: Waystones = null) -> String:
	if cat == Journal.PIERRES and key != WS.MOTHER_KEY:
		var s: Waystones.Stone = ws.stones.get(key) if ws != null else null
		return Waystones.stone_name(s) if s != null else Waystones.fill(CarnetContent.name_of(cat, key), null)
	if not CarnetContent.has_entry(cat, key):
		var r := recipe_of(key)
		if not r.is_empty():
			return Recipes.get_display_name(r)
		if cat == Journal.MATIERES and Items.is_known(key):
			return Items.display_name(key)
	return CarnetContent.name_of(cat, key)


## Recette d'un savoir-faire (« waystone:planks »), {} si ce n'en est pas une.
static func recipe_of(key: String) -> Dictionary:
	return Recipes.find(key.trim_prefix(WS.BASE_NAMESPACE)) if key.begins_with(WS.BASE_NAMESPACE) else {}


## Indice d'une page vide : celui des données, sinon (recette) l'indice
## calculé (Journal.recipe_hint).
static func hint_text(cat: String, key: String) -> String:
	var r := recipe_of(key) if cat == Journal.SAVOIR_FAIRE else {}
	var data_hint: Variant = CarnetContent.data().get(cat, {}).get(key, {}).get(CarnetContent.FIELD_HINT) \
		if CarnetContent.has_entry(cat, key) else null
	if data_hint is String and not (data_hint as String).is_empty():
		return data_hint
	return Journal.recipe_hint(r) if not r.is_empty() else CarnetContent.hint_of(cat, key)


## Couleur de carte d'une contrée : celle de son biome ; îlots = plage,
## le large = océan, les cimes = la neige.
static func region_color(key: String) -> Color:
	match key:
		Journal.REGION_ISLETS:
			return Biomes.get_map_color(Biomes.BEACH)
		Journal.REGION_OPEN_SEA:
			return Biomes.get_map_color(Biomes.OCEAN)
		Journal.REGION_PEAKS:
			return Blocks.get_def(Blocks.SNOW)["color"]
	var b := region_biome(key)
	return Biomes.get_map_color(b) if b >= 0 else UiStyle.INK_SOFT


## Biome dont la contrée `key` porte le nom (« waystone:marsh »), -1 sinon.
static func region_biome(key: String) -> int:
	for b in Biomes.COUNT:
		if key == WS.BASE_NAMESPACE + str(Biomes.DEFS[b]["key"]):
			return b
	return -1


## « On y trouve : mousse luisante » pour les contrées terrestres, "" sinon.
static func region_resource_text(key: String) -> String:
	var b := region_biome(key)
	if b < 0 or not Biomes.LAND.has(b) or str(Biomes.DEFS[b]["resource_name"]).is_empty():
		return ""
	return "On y trouve : %s." % Biomes.DEFS[b]["resource_name"]


## « Se trouve : marais. » d'après la ressource des biomes ; un objet qui se
## glane : « Se glane : feuillage. » ; celui qu'offre une bête : « Présent : chèvre
## des crêtes, dans la montagne. » ; "" sinon.
static func material_found_text(e: Variant) -> String:
	if e is String:
		if Glean.sources(e).is_empty():
			var givers := Animals.givers_text(e)
			return "" if givers.is_empty() else "Présent : %s." % givers
		return "Se glane : %s." % Glean.sources_text(e)
	var region := Journal.region_of_resource(e)
	return "" if region.is_empty() \
		else "Se trouve : %s." % CarnetContent.name_of(Journal.CONTREES, region).to_lower()


## « Sert à : verre et lanterne. », CALCULÉ à partir de Recipes.LIST. Sans
## recette : un bloc sert à bâtir, une provision à grignoter ; pour une autre
## matière, "" (rien à dire).
static func material_uses_text(e: Variant) -> String:
	var names := PackedStringArray()
	for r in Journal.recipes_using(e):
		names.append(Recipes.get_display_name(r).to_lower())
	if not names.is_empty():
		return "Sert à : %s." % Journal.join_and(names)
	if e is int:
		return "Sert à : bâtir, tout simplement."
	return "Sert à : grignoter, ou faire plaisir à une bête." if Items.food_value(str(e)) > 0 else ""


## Ligne « découvert d'abord par » : « Découvert d'abord par Tom, jour 3. »
## si c'est un autre ; « Tu es le premier Passeur à l'avoir vu. » si c'est
## soi et qu'un second pseudo est déjà venu ; "" sinon (en solo, rien).
## Pierres : « Trouvée d'abord par… », fragments : « Lu d'abord par… »
## (DISCOVERY_WORDS).
static func discovery_line(d: Discoveries, cat: String, key: String, own: String, had_guests: bool) -> String:
	if d == null or not d.has(cat, key):
		return ""
	var words: Array = DISCOVERY_WORDS.get(cat, DISCOVERY_DEFAULT)
	var by := d.by_of(cat, key)
	if Nickname.key_of(by) != Nickname.key_of(own): # même joueur, quelle que soit la casse
		return words[0] % [by, d.day_of(cat, key)]
	return words[1] if had_guests else ""


## Contrées, page d'une contrée : l'état des pierres de chemin qu'on y a
## vues (« Pierre de chemin : rallumée. »), en mots, sans nombre ; "" si
## aucune.
static func region_stone_text(region: String, j: Journal, ws: Waystones) -> String:
	if j == null or ws == null:
		return ""
	var lit := 0
	var asleep := 0
	for key in j.keys_of(Journal.PIERRES):
		var s: Waystones.Stone = ws.stones.get(key)
		if s != null and s.region == region:
			if s.lit:
				lit += 1
			else:
				asleep += 1
	if lit + asleep == 0:
		return ""
	if lit + asleep == 1:
		return "Pierre de chemin : %s." % ("rallumée" if lit > 0 else "endormie")
	if asleep == 0:
		return "Pierres de chemin : rallumées."
	if lit == 0:
		return "Pierres de chemin : endormies."
	return "Pierres de chemin : certaines rallumées, d'autres endormies."


## Pierres : l'état d'une pierre vue (« Elle brûle de nouveau. » / « Elle
## dort. »).
static func stone_state_text(s: Waystones.Stone) -> String:
	if s == null:
		return ""
	return "Elle brûle de nouveau." if s.lit else "Elle dort."


## Fragment lu : « Lu le jour 5, sur la pierre de chemin du marais. ».
static func fragment_read_text(entry: Dictionary, day: int, ws: Waystones) -> String:
	var key: Variant = entry.get(Journal.ENTRY_STONE)
	var where := ""
	if key is String and ws != null and ws.stones.has(key):
		where = ", sur la %s" % Waystones.stone_name(ws.stones[key]).to_lower()
	return "Lu le jour %d%s." % [day, where] if day > 0 else ""


## « Jour 12 du monde · 6 jours de voyage ».
static func day_header(world_day: int, travel_days: int) -> String:
	return "Jour %d du monde · %d %s de voyage" % [world_day, travel_days, "jour" if travel_days <= 1 else "jours"]


## Distance en kilomètres, une décimale avec virgule (« 3,2 km »).
static func format_km(blocks: float) -> String:
	var tenths := roundi(maxf(blocks, 0.0) / 100.0)
	if tenths == 0:
		return "0 km"
	return "%s,%d km" % [format_count(tenths / 10), tenths % 10]


## Nombre entier, milliers séparés par une espace insécable (« 1 204 »).
static func format_count(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = NBSP + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out


## Lignes « En chiffres » : [[libellé, valeur]].
static func number_lines(j: Journal) -> Array:
	var highest := int(j.stat(Journal.STAT_HIGHEST)) - WS.SEA_LEVEL if j.stats.has(Journal.STAT_HIGHEST) else 0
	return [
		["À pied", format_km(j.stat(Journal.STAT_ON_FOOT))],
		["En radeau", format_km(j.stat(Journal.STAT_BY_RAFT))],
		["Plus haut", "%s m au-dessus de la mer" % format_count(maxi(highest, 0))],
		["Plus loin", "%s m du point d'arrivée" % format_count(int(j.stat(Journal.STAT_FARTHEST)))],
		["Blocs posés", format_count(int(j.stat(Journal.STAT_PLACED)))],
		["Blocs ramassés", format_count(int(j.stat(Journal.STAT_GATHERED)))],
		["Jours de voyage", format_count(int(j.stat(Journal.STAT_DAYS)))],
	]


## Journal daté en texte : [{"day": "Jour 4", "lines": ["Arrivé dans le marais.", …]}],
## plus récent en haut (Journal.dated_log). Les lignes des pierres de chemin
## sont remplies d'après la liste reçue `ws` (« … la pierre de chemin du
## marais. ») ; les pierres de son carnet rallumées par `own` ajoutent leur
## ligne, CALCULÉE (rien de plus n'est stocké), au jour du rallumage, après
## les pierres et avant les fragments et les bêtes (« Rallumé la pierre de
## chemin du marais. »).
static func dated_log_texts(j: Journal, ws: Waystones = null, own := "") -> Array[Dictionary]:
	var relit := relit_by_day(j, ws, own)
	var by_day := {}
	for d in Journal.dated_log(j):
		var day: int = d["day"]
		var lines := PackedStringArray()
		var relit_done := false
		for e: Array in d["entries"]:
			if (e[0] == Journal.FRAGMENTS or e[0] == Journal.BETES) and not relit_done:
				lines.append_array(relit.get(day, PackedStringArray()))
				relit_done = true
			var text := CarnetContent.log_of(e[0], e[1])
			if e[0] == Journal.PIERRES:
				text = Waystones.fill(text, ws.stones.get(e[1]) if ws != null else null)
			lines.append(KeyLabels.fill(text))
		if not relit_done:
			lines.append_array(relit.get(day, PackedStringArray()))
		by_day[day] = lines
	for day: int in relit:
		if not by_day.has(day):
			by_day[day] = relit[day]
	var days := by_day.keys()
	days.sort()
	days.reverse()
	var out: Array[Dictionary] = []
	for day: int in days:
		out.append({"day": "Jour %d" % day, "lines": by_day[day]})
	return out


## Lignes « Rallumé la pierre de chemin du marais. » par jour : les pierres
## du carnet `j` que `own` a rallumées (liste reçue `ws`), par clé.
static func relit_by_day(j: Journal, ws: Waystones, own: String) -> Dictionary:
	var out := {}
	if j == null or ws == null or own.is_empty():
		return out
	var keys := ws.stones.keys()
	keys.sort()
	for key: String in keys:
		var s: Waystones.Stone = ws.stones[key]
		if not s.lit or s.lit_day <= 0 or not j.has(Journal.PIERRES, key) \
				or Nickname.key_of(s.lit_by) != Nickname.key_of(own):
			continue
		var text := CarnetContent.field_of(Journal.PIERRES, key, CarnetContent.FIELD_LOG_LIT)
		if text.is_empty():
			continue
		var lines: PackedStringArray = out.get(s.lit_day, PackedStringArray())
		lines.append(Waystones.fill(text, s)) # tableau compact : une copie, remise en place
		out[s.lit_day] = lines
	return out


# --- Affichage -------------------------------------------------------------------------

## Reconstruit les deux pages (ouverture, onglet, carnet mis à jour). Avec
## `keep_selection`, l'entrée choisie le reste si elle est encore là (même
## catégorie et même clé : une ligne au crayon de l'onglet Pierres porte la
## clé de sa contrée) ; sans (autre onglet), `selected` est gardé tel quel.
func refresh(keep_selection := true) -> void:
	if _left == null:
		return
	var keep := ""
	if keep_selection and selected < _entries.size():
		keep = _id(_entries[selected]["cat"], _entries[selected]["key"])
	var j := journal if journal != null else Journal.new()
	_title_label.text = "Carnet de route de %s" % nickname
	_fit_title()
	_day_label.text = day_header(DayCycle.day_number(world_time), int(j.stat(Journal.STAT_DAYS)))
	_tab_heading.text = TAB_NAMES[tab].to_upper()
	_footer_right.text = KeyLabels.fill(FOOTER_RIGHT)
	_entries = page_entries(tab, j, _had_guests(), waystones, world_rules, _turtle_news())
	for i in _entries.size():
		if not keep.is_empty() and _id(_entries[i]["cat"], _entries[i]["key"]) == keep:
			selected = i
			break
	selected = clampi(selected, 0, maxi(_entries.size() - 1, 0))
	_clear(_list)
	_rows.clear()
	if tab == Tab.TRAVELS:
		_build_log(j)
	elif tab == Tab.STONES and _entries.is_empty():
		_list.add_child(_label("%s  « %s »" % [BLANK, NO_STONES_TEXT], WS.JOURNAL_BODY_FONT_SIZE, _pencil(), _italic))
	else:
		var group := ""
		for i in _entries.size():
			var e := _entries[i]
			if e["group"] != group:
				group = e["group"]
				_list.add_child(_spacer())
				_list.add_child(_label(group, HEADING_FONT_SIZE - 1, _ink(META_ALPHA), _bold))
			var row := _make_row(e, i)
			_rows.append(row)
			_list.add_child(row)
	if tab == Tab.BEASTS:
		var notes := beast_notes(j, world_rules)
		if not notes[0].is_empty():
			_list.add_child(_label("%s  « %s »" % [BLANK, notes[0]], WS.JOURNAL_BODY_FONT_SIZE, _pencil(), _italic))
		if not notes[1].is_empty():
			_list.add_child(_spacer())
			_list.add_child(_rule())
			_list.add_child(_label(notes[1], SMALL_FONT_SIZE, _ink(META_ALPHA)))
	_layout_ribbons()
	_update_selection()


func _update_selection() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", _row_style(i == selected))
	_clear(_detail)
	_aurora_button = null
	var j := journal if journal != null else Journal.new()
	if tab == Tab.TRAVELS:
		_build_numbers(j)
	elif selected < _entries.size():
		_build_detail(_entries[selected], j)
		_ensure_visible.call_deferred(selected)


## Fait défiler la liste jusqu'à l'entrée choisie, à l'image d'après (appelé en
## différé) : les lignes qui viennent d'être reconstruites (refresh) n'ont pas
## encore leur place, le défilement serait calculé de travers.
func _ensure_visible(i: int) -> void:
	if i >= _rows.size() or not is_inside_tree():
		return
	_row_to_show = _rows[i]
	if not get_tree().process_frame.is_connected(_show_row):
		get_tree().process_frame.connect(_show_row, CONNECT_ONE_SHOT)


## Les lignes ont leur place : rien si la liste a été refaite ou si une autre
## entrée a été choisie entre-temps (elle a demandé son tour). La dernière ligne
## amène avec elle ce qui la suit (bas de l'onglet Bêtes).
func _show_row() -> void:
	if not is_inside_tree() or selected >= _rows.size() or _rows[selected] != _row_to_show:
		return
	if selected == _rows.size() - 1 and selected > 0:
		_list_scroll.ensure_control_visible(_list.get_child(-1))
	_list_scroll.ensure_control_visible(_row_to_show)


func _make_row(e: Dictionary, index: int) -> PanelContainer:
	var cat: String = e["cat"]
	var key: String = e["key"]
	var row := PanelContainer.new()
	row.name = "Row_%s" % key.replace(":", "_")
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", PARAGRAPH_GAP)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	row.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			select_entry(index)
			row.accept_event())
	if e["noted"]:
		line.add_child(_icon(cat, key, ROW_ICON))
		var title := entry_name(cat, key, waystones)
		if is_new(cat, key):
			title += "  " + NEW_MARK
		var name_label := _label(title, WS.JOURNAL_BODY_FONT_SIZE, _ink())
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		if int(e["day"]) > 0:
			var day := _label("jour %d" % e["day"], SMALL_FONT_SIZE, _ink(META_ALPHA))
			day.autowrap_mode = TextServer.AUTOWRAP_OFF
			line.add_child(day)
	else:
		line.add_child(JournalMark.create(JournalMark.Kind.PENCIL_SQUARE, ROW_ICON))
		var hint := _label("%s  « %s »" % [BLANK, entry_hint(e)], WS.JOURNAL_BODY_FONT_SIZE, _pencil(), _italic)
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(hint)
	return row


## Indice d'une page vide (touches remplies) : le sien (« hint » : page au
## crayon d'une contrée, onglet Pierres), sinon celui des données.
static func entry_hint(e: Dictionary) -> String:
	var h: Variant = e.get("hint")
	return KeyLabels.fill(h if h is String else hint_text(e["cat"], e["key"]))


## Icône d'une entrée notée : tache de couleur (contrée), icône du bloc ou de
## l'objet (matière, recette, geste), dessin (bête), losange (pierre de chemin,
## plein si elle est rallumée), étoile (Pierre-Mère), spirale (fragment).
func _icon(cat: String, key: String, side: float) -> Control:
	if cat == Journal.CONTREES:
		return JournalMark.create(JournalMark.Kind.COLOR_BLOT, side, region_color(key))
	if cat == Journal.FRAGMENTS:
		return JournalMark.create(JournalMark.Kind.SPIRAL, side)
	if cat == Journal.GRANDES:
		return JournalMark.create(JournalMark.Kind.STAR_LIT, side, WS.AVATAR_PALETTE[MOTHER_LIT_COLOR_KEY])
	if cat == Journal.BETES:
		return AnimalIcons.swatch(key, side)
	if cat == Journal.PIERRES:
		return JournalMark.create(stone_mark_kind(key, waystones), side,
			WS.AVATAR_PALETTE[MOTHER_LIT_COLOR_KEY if key == WS.MOTHER_KEY else STONE_LIT_COLOR_KEY])
	var shown: Variant = GESTURE_ICONS.get(key)
	if cat == Journal.MATIERES:
		shown = Items.entry_of_saved(key)
	elif not recipe_of(key).is_empty():
		shown = recipe_of(key)["out"]
	if shown == null:
		return JournalMark.create(JournalMark.Kind.PENCIL_SQUARE, side)
	var s := ItemIcons.swatch(shown, Vector2(side, side))
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s


## Symbole d'une pierre du carnet : étoile (Mère), losange ; plein si elle
## brûle (liste reçue `ws` ; absente : vide).
static func stone_mark_kind(key: String, ws: Waystones) -> JournalMark.Kind:
	if key == WS.MOTHER_KEY:
		var lit := ws != null and ws.mother != null and ws.mother.lit
		return JournalMark.Kind.STAR_LIT if lit else JournalMark.Kind.STAR
	var s: Waystones.Stone = ws.stones.get(key) if ws != null else null
	return JournalMark.Kind.DIAMOND_LIT if s != null and s.lit else JournalMark.Kind.DIAMOND


func _build_detail(e: Dictionary, j: Journal) -> void:
	var cat: String = e["cat"]
	var key: String = e["key"]
	if not e["noted"]:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", PARAGRAPH_GAP)
		head.add_child(JournalMark.create(JournalMark.Kind.PENCIL_SQUARE, DETAIL_ICON))
		var blank := _label(BLANK, DETAIL_TITLE_FONT_SIZE, _pencil(), _italic)
		blank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		blank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(blank)
		_detail.add_child(head)
		_detail.add_child(_label("« %s »" % entry_hint(e), WS.JOURNAL_BODY_FONT_SIZE, _pencil(), _italic))
		_detail.add_child(_label("Page encore blanche.", SMALL_FONT_SIZE, _pencil(), _italic))
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", PARAGRAPH_GAP)
	if cat == Journal.CONTREES and RegionSketch.has(key):
		_detail.add_child(RegionSketch.create(key, Vector2(0.0, REGION_DRAWING)))
	else:
		head.add_child(_icon(cat, key, BEAST_DRAWING if cat == Journal.BETES else DETAIL_ICON))
	var title := _label(entry_name(cat, key, waystones), DETAIL_TITLE_FONT_SIZE, _ink(), UiStyle.title_font())
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	_detail.add_child(head)
	var text := entry_text(cat, key, waystones)
	if not text.is_empty():
		_detail.add_child(_label("« %s »" % text, WS.JOURNAL_BODY_FONT_SIZE, _ink(), _italic))
	var day := int(e["day"])
	var r := recipe_of(key) if cat == Journal.SAVOIR_FAIRE else {}
	match cat:
		Journal.CONTREES:
			var res := region_resource_text(key)
			if not res.is_empty():
				_detail.add_child(_label(res, WS.JOURNAL_BODY_FONT_SIZE, _ink()))
			var stones := region_stone_text(key, j, waystones)
			if not stones.is_empty():
				_detail.add_child(_label(stones, WS.JOURNAL_BODY_FONT_SIZE, _ink()))
			var souvenir := Souvenirs.region_text(key)
			if not souvenir.is_empty():
				_detail.add_child(_label(souvenir, WS.JOURNAL_BODY_FONT_SIZE, _ink()))
			if day > 0:
				_detail.add_child(_label(_first_seen_text(j.entry_of(cat, key), day), WS.JOURNAL_BODY_FONT_SIZE, _ink()))
		Journal.BETES:
			for line in [beast_where_text(key), beast_gift_text(key)]:
				if not line.is_empty():
					_detail.add_child(_label(line, WS.JOURNAL_BODY_FONT_SIZE, _ink()))
			for fact: Array in beast_facts(j, key):
				_detail.add_child(_dated_row(fact[0], fact[1]))
			if day > 0:
				_detail.add_child(_label(_first_seen_text(j.entry_of(cat, key), day, "Première rencontre"), WS.JOURNAL_BODY_FONT_SIZE, _ink()))
		Journal.GRANDES:
			var news := _turtle_news()
			if key == GreatBeasts.TURTLE and not news.is_empty():
				_detail.add_child(_label(CarnetContent.turtle_line(CarnetContent.FIELD_ASLEEP if news["asleep"] else CarnetContent.FIELD_SWIMS, news["side"]), WS.JOURNAL_BODY_FONT_SIZE, _ink()))
			if day > 0:
				_detail.add_child(_label(_first_seen_text(j.entry_of(cat, key), day, "Première rencontre"), WS.JOURNAL_BODY_FONT_SIZE, _ink()))
		Journal.PIERRES:
			for line in stone_detail_lines(key, j, waystones, day):
				_detail.add_child(_label(line, WS.JOURNAL_BODY_FONT_SIZE, _ink()))
		Journal.FRAGMENTS:
			var read := fragment_read_text(j.entry_of(cat, key), day, waystones)
			if not read.is_empty():
				_detail.add_child(_label(read, WS.JOURNAL_BODY_FONT_SIZE, _ink()))
		Journal.MATIERES:
			var known: Variant = Items.entry_of_saved(key)
			if known != null:
				for line in [material_found_text(known), material_uses_text(known)]:
					if not line.is_empty():
						_detail.add_child(_label(line, WS.JOURNAL_BODY_FONT_SIZE, _ink()))
			if day > 0:
				_detail.add_child(_label("Ramassé pour la première fois : jour %d." % day, WS.JOURNAL_BODY_FONT_SIZE, _ink()))
		_:
			if not r.is_empty():
				_detail.add_child(_ingredients(r))
				var at: String = Recipes.STATION_AT.get(r["station"], "")
				if not at.is_empty():
					_detail.add_child(_label("%s." % (at.left(1).to_upper() + at.substr(1)), WS.JOURNAL_BODY_FONT_SIZE, _ink()))
			if day > 0:
				var what := "Fabriqué pour la première fois" if not r.is_empty() else "Noté"
				_detail.add_child(_label("%s : jour %d." % [what, day], WS.JOURNAL_BODY_FONT_SIZE, _ink()))
	var disc := discovery_line(discoveries, cat, key, nickname, _had_guests())
	if not disc.is_empty():
		_detail.add_child(_label(disc, WS.JOURNAL_BODY_FONT_SIZE, _ink(), _italic))
	if cat == Journal.PIERRES and key == WS.MOTHER_KEY:
		_build_mother_end(j)


## La Pierre-Mère embrasée : la page Épilogue (si le carnet a l'étape « La
## Pierre-Mère »), puis le bouton « Revoir l'aurore » (pour tous, aussi pour
## qui est venu après).
func _build_mother_end(j: Journal) -> void:
	if waystones == null or waystones.mother == null or not waystones.mother.lit:
		return
	var epilogue := epilogue_of(j, nickname)
	if not epilogue.is_empty():
		_detail.add_child(_spacer())
		_detail.add_child(_label(EPILOGUE_TITLE, HEADING_FONT_SIZE, _ink(META_ALPHA), _bold))
		_detail.add_child(_label(epilogue, WS.JOURNAL_BODY_FONT_SIZE, _ink(), _italic))
	var b := Button.new()
	b.name = "AuroraButton"
	b.text = AURORA_BUTTON_TEXT
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", WS.JOURNAL_BODY_FONT_SIZE)
	var color := ribbon_color(MOTHER_LIT_COLOR_KEY)
	var text_color := ribbon_text_color(color)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, text_color)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, UiStyle.box(color.lightened(0.08) if state.begins_with("hover") else color,
			RIBBON_RADIUS, Color.TRANSPARENT, 0, Vector2(RIBBON_PADDING, ROW_PADDING)))
	b.pressed.connect(func() -> void: aurora_requested.emit())
	_detail.add_child(b)
	_aurora_button = b


## Bouton « Revoir l'aurore » affiché (tests ; null sans).
func aurora_button() -> Button:
	return _aurora_button


## L'épilogue du carnet `j` de `me` (étape « La Pierre-Mère »), "" s'il ne
## l'a pas.
static func epilogue_of(j: Journal, me := "") -> String:
	if j == null or not j.has(Journal.ETAPES, Journal.MOTHER_LIT):
		return ""
	return epilogue_text(j.entry_of(Journal.ETAPES, Journal.MOTHER_LIT), me)


## Texte de l'épilogue d'une entrée de l'étape « La Pierre-Mère » (valeurs
## du serveur, morceaux du carnet : CarnetContent.FIELD_EPILOGUE…), en
## contrées, jamais en nombre de pierres : « Jour 23. La Pierre-Mère s'est
## embrasée. Les pierres brûlent en forêt, … et sur les plages. Tu avais
## marché 3,2 km et navigué 1,4 km. Étaient du voyage : Léa et Tom. L'île ne
## s'arrête pas là. » Sans radeau, la marche seule ; sans distance du tout
## (moins de 50 blocs), pas de phrase de route ; seul à avoir rallumé
## des pierres (`me`, celui qui lit), pas de compagnons ; absent ce soir-là,
## sa ligne avant la fin.
static func epilogue_text(entry: Dictionary, me := "") -> String:
	var lit_day: Variant = entry.get(Journal.ENTRY_LIT_DAY)
	var day := maxi(int(lit_day), 0) if (lit_day is int or lit_day is float) and is_finite(float(lit_day)) \
		else Journal.entry_day(entry)
	var regions := PackedStringArray()
	var raw_regions: Variant = entry.get(Journal.ENTRY_REGIONS)
	if raw_regions is Array:
		for r: Variant in raw_regions:
			if r is String and not (r as String).is_empty():
				regions.append(Waystones.in_region(r))
	var people := PackedStringArray()
	var raw_people: Variant = entry.get(Journal.ENTRY_PARTICIPANTS)
	if raw_people is Array:
		for n: Variant in raw_people:
			if n is String and not (n as String).is_empty():
				people.append(n)
	var on_foot := format_km(_distance(entry.get(Journal.ENTRY_ON_FOOT)))
	var by_raft := format_km(_distance(entry.get(Journal.ENTRY_BY_RAFT)))
	var fields := [CarnetContent.FIELD_EPILOGUE]
	# Route : rien quand les deux distances s'arrondissent à zéro (jamais
	# « Tu avais marché 0 km »), la marche seule sans radeau.
	var no_distance := format_km(0.0)
	if by_raft != no_distance:
		fields.append(CarnetContent.FIELD_EPILOGUE_TRAVEL)
	elif on_foot != no_distance:
		fields.append(CarnetContent.FIELD_EPILOGUE_WALK)
	if people.size() >= 2 or (people.size() == 1 and Nickname.key_of(people[0]) != Nickname.key_of(me)):
		fields.append(CarnetContent.FIELD_EPILOGUE_WITH)
	if entry.get(Journal.ENTRY_ABSENT) == true:
		fields.append(CarnetContent.FIELD_EPILOGUE_ABSENT)
	fields.append(CarnetContent.FIELD_EPILOGUE_END)
	var parts := PackedStringArray()
	for f: String in fields:
		var t := CarnetContent.field_of(Journal.ETAPES, Journal.MOTHER_LIT, f)
		if not t.is_empty():
			parts.append(t)
	# Les pseudos en dernier : ce qu'ils contiennent n'est jamais relu comme
	# un gabarit.
	return " ".join(parts).format({"day": day, "regions": Journal.join_and(regions), "on_foot": on_foot,
		"by_raft": by_raft, "participants": Journal.join_and(people)})


## Distance lue d'une entrée (blocs), 0 si ce n'est pas un nombre.
static func _distance(v: Variant) -> float:
	return maxf(float(v), 0.0) if (v is int or v is float) and is_finite(float(v)) else 0.0


## Texte d'une entrée notée (touches remplies). Pierre de chemin : rempli
## d'après la liste reçue (endormie : ce qu'elle attend ; rallumée : par
## qui) ; absente de la liste : aucun.
static func entry_text(cat: String, key: String, ws: Waystones) -> String:
	if cat == Journal.PIERRES and key == WS.MOTHER_KEY and ws != null and ws.mother != null and ws.mother.lit:
		return KeyLabels.fill(CarnetContent.field_of(cat, key, CarnetContent.FIELD_TEXT_LIT, CarnetContent.text_of(cat, key)))
	if cat == Journal.PIERRES and key != WS.MOTHER_KEY:
		var s: Waystones.Stone = ws.stones.get(key) if ws != null else null
		if s == null:
			return ""
		var field := CarnetContent.FIELD_TEXT_LIT if s.lit \
			else CarnetContent.FIELD_TEXT_RIDDLE if Waystones.has_riddle(s) else CarnetContent.FIELD_TEXT
		return Waystones.fill(CarnetContent.field_of(cat, key, field, CarnetContent.text_of(cat, key)), s)
	return KeyLabels.fill(CarnetContent.text_of(cat, key))


## Lignes du détail d'une pierre du carnet : la Mère, son état en mots ;
## une pierre de chemin, son état, le fragment qu'on y a lu, le jour où on
## l'a trouvée.
static func stone_detail_lines(key: String, j: Journal, ws: Waystones, day: int) -> PackedStringArray:
	var out := PackedStringArray()
	if key == WS.MOTHER_KEY:
		var status := ws.mother_status() if ws != null else ""
		if not status.is_empty():
			out.append(status)
		# Embrasée sans qu'on l'ait vue (venu après, ou monde d'avant) : pas
		# d'épilogue, cette ligne.
		if ws != null and ws.mother != null and ws.mother.lit and (j == null or not j.has(Journal.ETAPES, Journal.MOTHER_LIT)):
			out.append(MOTHER_BEFORE_TEXT)
		if day > 0:
			out.append("Vue pour la première fois : jour %d." % day)
		return out
	var s: Waystones.Stone = ws.stones.get(key) if ws != null else null
	if s != null:
		out.append(stone_state_text(s))
		if s.lit and not s.fragment.is_empty() and j != null and j.has(Journal.FRAGMENTS, s.fragment):
			out.append("Elle garde un fragment : « %s »." % CarnetContent.name_of(Journal.FRAGMENTS, s.fragment))
	if day > 0:
		out.append("Trouvée pour la première fois : jour %d." % day)
	return out


## « ·  Il s'est laissé caresser.        jour 3 »
func _dated_row(text: String, day: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", PARAGRAPH_GAP)
	var l := _label("·  " + text, WS.JOURNAL_BODY_FONT_SIZE, _ink())
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if day > 0:
		var d := _label("jour %d" % day, SMALL_FONT_SIZE, _ink(META_ALPHA))
		d.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(d)
	return row


## « Vu pour la première fois : jour 4, à 610 m du point d'arrivée. » ; une
## bête, avec sa contrée (« Première rencontre : jour 4, en forêt, à… »).
func _first_seen_text(entry: Dictionary, day: int, seen := "Vu pour la première fois") -> String:
	var at: Variant = entry.get(Journal.ENTRY_AT)
	var region: Variant = entry.get(Journal.ENTRY_REGION)
	var when := "%s : jour %d" % [seen, day]
	if region is String and CarnetContent.has_entry(Journal.CONTREES, region):
		when += ", " + Waystones.in_region(region)
	if at is Array and (at as Array).size() == 2 and (at[0] is int or at[0] is float) and (at[1] is int or at[1] is float):
		var d := roundi(Vector2(float(at[0]) - arrival.x, float(at[1]) - arrival.z).length())
		return "%s, à %s m du point d'arrivée." % [when, format_count(d)]
	return when + "."


## « Il faut : » puis chaque ingrédient avec son icône (« Argile ×3 »).
func _ingredients(r: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_child(_label("Il faut :", WS.JOURNAL_BODY_FONT_SIZE, _ink()))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", PARAGRAPH_GAP * 2)
	var ingredients: Dictionary = r["in"]
	for e: Variant in ingredients:
		var item := HBoxContainer.new()
		var s := ItemIcons.swatch(e, Vector2(ROW_ICON, ROW_ICON))
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(s)
		var l := _label("%s ×%d" % [Items.entry_name(e), ingredients[e]], WS.JOURNAL_BODY_FONT_SIZE, _ink())
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		item.add_child(l)
		flow.add_child(item)
	box.add_child(flow)
	return box


## Voyages, page de gauche : le journal daté, plus récent en haut.
func _build_log(j: Journal) -> void:
	var days := dated_log_texts(j, waystones, nickname)
	if days.is_empty():
		_list.add_child(_label("%s  « %s »" % [BLANK, EMPTY_LOG_HINT], WS.JOURNAL_BODY_FONT_SIZE, _pencil(), _italic))
		return
	for d in days:
		_list.add_child(_spacer())
		_list.add_child(_label(d["day"], WS.JOURNAL_BODY_FONT_SIZE + 1, _ink(), _bold))
		for line: String in d["lines"]:
			_list.add_child(_label("·  " + line, WS.JOURNAL_BODY_FONT_SIZE, _ink()))


## Voyages, page de droite : les chiffres, puis les tampons des étapes.
func _build_numbers(j: Journal) -> void:
	_detail.add_child(_label(NUMBERS_TITLE, HEADING_FONT_SIZE, _ink(META_ALPHA), _bold))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", PARAGRAPH_GAP * 2)
	for line: Array in number_lines(j):
		var l := _label(line[0], WS.JOURNAL_BODY_FONT_SIZE, _ink(META_ALPHA))
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		grid.add_child(l)
		var v := _label(line[1], WS.JOURNAL_BODY_FONT_SIZE, _ink(), _bold)
		v.autowrap_mode = TextServer.AUTOWRAP_OFF
		grid.add_child(v)
	_detail.add_child(grid)
	_detail.add_child(_spacer())
	_detail.add_child(_label(STAMPS_TITLE, HEADING_FONT_SIZE, _ink(META_ALPHA), _bold))
	var stamps := VBoxContainer.new()
	stamps.add_theme_constant_override("separation", STAMP_GAP)
	for key in stamp_keys(j, waystones, world_rules):
		stamps.add_child(_stamp_cell(j, key))
	_detail.add_child(stamps)


## Étapes dont Voyages montre le tampon : toutes celles des données, sauf
## « La Pierre-Mère » pour qui ne l'a pas alors qu'elle brûle déjà (venu
## après : ce tampon lui est impossible, son indice au futur mentirait), et
## ceux qu'on ne peut pas franchir dans ce monde : « Réveillé chez soi » sans
## corps du Passeur (Balade), « Toutes les bêtes » et « Un bout de chemin
## ensemble » sans bêtes (`rules` ; null : on ne sait pas, montrés) ; « Un
## premier filon » dans un monde reçu sans aucun filon.
static func stamp_keys(j: Journal, ws: Waystones, rules: WorldRules = null) -> Array[String]:
	var out: Array[String] = []
	var burning := ws != null and ws.mother != null and ws.mother.lit
	var no_body := rules != null and not rules.body_enabled()
	var no_beasts := rules != null and not rules.animals_enabled()
	for key in CarnetContent.keys_of(Journal.ETAPES):
		var noted := j != null and j.has(Journal.ETAPES, key)
		if key == Journal.MOTHER_LIT and burning and not noted:
			continue
		if key == Journal.FIRST_FAINT and no_body and not noted:
			continue
		if (key == Journal.ALL_ANIMALS or key == Journal.ANIMAL_FOLLOWS) and no_beasts and not noted:
			continue
		if key == Journal.FIRST_VEIN and ws != null and ws.veins.is_empty() and not noted:
			continue
		out.append(key)
	return out


## Un tampon (une ligne, toute la largeur de la page) : franchi, à l'encre
## avec son nom et son jour ; sinon cercle en pointillés, « …… » et l'indice
## au crayon. Le cercle s'aligne sur la première ligne du texte.
func _stamp_cell(j: Journal, key: String) -> Control:
	var cell := HBoxContainer.new()
	cell.name = "Stamp_%s" % key.replace(":", "_")
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", PARAGRAPH_GAP)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	var mark: JournalMark
	if j.has(Journal.ETAPES, key):
		var day := Journal.entry_day(j.entries[Journal.ETAPES][key])
		mark = JournalMark.create(JournalMark.Kind.STAMP, STAMP_SIDE, UiStyle.RUST_INK, day)
		var stamp_name := CarnetContent.name_of(Journal.ETAPES, key)
		if is_new(Journal.ETAPES, key):
			stamp_name += "  " + NEW_MARK
		text.add_child(_label(stamp_name, SMALL_FONT_SIZE, _ink(), _bold))
		if day > 0:
			text.add_child(_label("jour %d" % day, SMALL_FONT_SIZE, _ink(META_ALPHA)))
	else:
		mark = JournalMark.create(JournalMark.Kind.STAMP_EMPTY, STAMP_SIDE)
		text.add_child(_label("%s  « %s »" % [BLANK, CarnetContent.hint_of(Journal.ETAPES, key)], SMALL_FONT_SIZE,
			_pencil(), _italic))
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cell.add_child(mark)
	cell.add_child(text)
	return cell


# --- Textes affichés (tests) -----------------------------------------------------------

## Textes visibles du carnet (en-têtes, liste, détail, rubans).
func get_texts() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_texts(self, out)
	return out


## Textes de la page de gauche, puis de la page de droite.
func get_list_texts() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_texts(_list, out)
	return out


func get_detail_texts() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_texts(_detail, out)
	return out


func _collect_texts(node: Node, out: PackedStringArray) -> void:
	for c in node.get_children():
		if c.is_queued_for_deletion() or c is Button and c in _ribbons and not c.visible:
			continue
		if c is Label and c.visible:
			out.append(c.text)
		elif c is Button and not c.text.is_empty():
			out.append(c.text)
		_collect_texts(c, out)


## Rectangle du livre (couverture comprise) et des rubans, à l'écran.
func get_book_rect() -> Rect2:
	return _book


func get_ribbon_rect(i: int) -> Rect2:
	return _ribbons[i].get_global_rect()


# --- Mise en page et dessin --------------------------------------------------------------

func _layout() -> void:
	if _left == null:
		return
	var view := size
	var height := view.y * WS.JOURNAL_HEIGHT_FRACTION
	var width := minf(WS.JOURNAL_MAX_WIDTH, view.x - 2.0 * SCREEN_MARGIN - RIBBON_WIDTH - RIBBON_SELECTED_EXTRA)
	width = maxf(width, 0.0)
	var x := (view.x - width - RIBBON_WIDTH) / 2.0
	_book = Rect2(Vector2(x, (view.y - height) / 2.0), Vector2(width, height))
	var pages := _book.grow(-COVER_BORDER)
	var half := pages.size.x / 2.0
	_place(_left, Rect2(pages.position, Vector2(half, pages.size.y)))
	_place(_right, Rect2(pages.position + Vector2(half, 0.0), Vector2(half, pages.size.y)))
	_layout_ribbons()
	queue_redraw()


func _place(page: Control, r: Rect2) -> void:
	var margin := page.get_parent() as MarginContainer
	margin.position = r.position
	margin.size = r.size


func _fit_title() -> void:
	var font_size := TITLE_FONT_SIZE
	while font_size > TITLE_FONT_SIZE_MIN and UiStyle.title_font().get_string_size(_title_label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > _title_label.size.x:
		font_size -= 1
	_title_label.add_theme_font_size_override("font_size", font_size)


func _layout_ribbons() -> void:
	var row := 0
	for i in _ribbons.size():
		var b := _ribbons[i]
		b.visible = is_tab_shown(i)
		var on := i == tab
		var w := RIBBON_WIDTH + (RIBBON_SELECTED_EXTRA if on else 0.0)
		b.position = Vector2(_book.end.x - COVER_BORDER / 2.0, _book.position.y + RIBBON_TOP + row * (RIBBON_HEIGHT + RIBBON_GAP))
		row += int(b.visible)
		b.size = Vector2(w, RIBBON_HEIGHT)
		var color := ribbon_color(TAB_COLOR_KEYS[i])
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var st := UiStyle.box(color.lightened(0.08) if state.begins_with("hover") else color, 0)
			st.corner_radius_top_right = RIBBON_RADIUS
			st.corner_radius_bottom_right = RIBBON_RADIUS
			st.content_margin_left = COVER_BORDER + RIBBON_PADDING
			st.content_margin_right = RIBBON_PADDING
			if on:
				st.border_color = _paper()
				st.border_width_left = 0
				st.border_width_right = SELECTED_BORDER
			b.add_theme_stylebox_override(state, st)
		b.add_theme_font_override("font", _bold if on else get_theme_default_font())


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.DUSK)
	if _book.size.x <= 0.0:
		return
	var cover: Color = WS.AVATAR_PALETTE[COVER_COLOR_KEY]
	draw_style_box(UiStyle.cover(cover, COVER_RADIUS), _book)
	var pages := _book.grow(-COVER_BORDER)
	var paper := _paper()
	draw_rect(pages, paper)
	# Ombre de la reliure : le papier fonce vers le pli, des deux côtés.
	var spine := pages.position.x + pages.size.x / 2.0
	var dark := paper.darkened(SPINE_SHADE)
	var top := pages.position.y
	var bottom := pages.end.y
	draw_polygon(PackedVector2Array([Vector2(spine - SPINE_SHADE_WIDTH, top), Vector2(spine, top),
		Vector2(spine, bottom), Vector2(spine - SPINE_SHADE_WIDTH, bottom)]),
		PackedColorArray([paper, dark, dark, paper]))
	draw_polygon(PackedVector2Array([Vector2(spine, top), Vector2(spine + SPINE_SHADE_WIDTH, top),
		Vector2(spine + SPINE_SHADE_WIDTH, bottom), Vector2(spine, bottom)]),
		PackedColorArray([dark, paper, paper, dark]))
	draw_line(Vector2(spine, top), Vector2(spine, bottom), _ink(RULE_ALPHA), RULE_HEIGHT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		_layout()


# --- Petites briques ---------------------------------------------------------------------

func _page_box(node_name: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.name = node_name
	margin.add_theme_constant_override("margin_left", PAGE_MARGIN_X)
	margin.add_theme_constant_override("margin_right", PAGE_MARGIN_X)
	margin.add_theme_constant_override("margin_top", PAGE_MARGIN_TOP)
	margin.add_theme_constant_override("margin_bottom", PAGE_MARGIN_BOTTOM)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", PARAGRAPH_GAP)
	margin.add_child(box)
	return box


func _scroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.y = HEADER_HEIGHT
	return s


func _scroll_box(s: ScrollContainer, gap: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", gap)
	s.add_child(box)
	return box


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = _ink(RULE_ALPHA)
	r.custom_minimum_size.y = RULE_HEIGHT
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _spacer() -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = PARAGRAPH_GAP / 2.0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _label(text: String, font_size: int, color: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


func _row_style(on: bool) -> StyleBoxFlat:
	var st := UiStyle.box(_ink(SELECTED_BG_ALPHA) if on else Color.TRANSPARENT, 0, Color.TRANSPARENT, 0, Vector2(ROW_PADDING, ROW_PADDING))
	st.content_margin_left += SELECTED_BORDER
	if on:
		st.border_color = _ink()
		st.border_width_left = SELECTED_BORDER
	return st


func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free() # pas free() : on peut être appelé depuis une de ses lignes


func _had_guests() -> bool:
	return had_guests_getter.is_valid() and had_guests_getter.call() == true


static func _id(cat: String, key: String) -> String:
	return cat + "|" + key


## Couleur d'un ruban : celle de la palette du Passeur, passée au soleil.
static func ribbon_color(key: String) -> Color:
	return (WS.AVATAR_PALETTE[key] as Color).lerp(UiStyle.PAPER_SHADE, RIBBON_FADED)


## Couleur du nom d'un ruban : l'encre sur un ruban clair, le papier sur un
## ruban foncé (celle des deux qui contraste le plus).
static func ribbon_text_color(ribbon: Color) -> Color:
	var ink := _ink()
	var paper := _paper()
	return ink if contrast_ratio(ink, ribbon) >= contrast_ratio(paper, ribbon) else paper


## Rapport de contraste WCAG entre deux couleurs (1 à 21).
static func contrast_ratio(a: Color, b: Color) -> float:
	return UiStyle.contrast(a, b)


static func _paper() -> Color:
	return UiStyle.PAPER


static func _ink(alpha: float = 1.0) -> Color:
	return Color(UiStyle.INK, alpha)


static func _pencil() -> Color:
	return UiStyle.INK_SOFT
