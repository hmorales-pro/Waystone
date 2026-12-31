class_name UiStyle
extends RefCounted
## L'allure de l'interface, et sa seule source : couleurs, polices, tailles,
## boutons, champs, panneaux, cases. Tous les écrans prennent `theme()` ; ce
## qu'ils dessinent eux-mêmes prend ses couleurs et ses boîtes ici. Aucune
## couleur d'interface ne s'écrit ailleurs (testé), sauf ce qui appartient au
## monde ou au carnet : biomes, pierres, tenues, encre et tampons (WS).
##
## La matière est celle du jeu : papier chaud, encre brune, bois clair, ocre et
## vert mousse. Deux façons de parler au joueur, pas plus :
## - ce qu'on lit (panneaux, messages, aides) est un papier à l'encre brune ;
## - ce qui reste à l'écran en jouant (heure, piste, comptes) est écrit sur le
##   monde, crème cerné d'encre (variations WORLD et suivantes).
## Le texte garde un contraste d'au moins TEXT_CONTRAST sur son papier ou son
## cerne, de jour, de nuit et sur la neige (testé). Un état change toujours une
## forme en plus d'une couleur : contour, épaisseur, relief, marque.

const TEXT_CONTRAST := 4.5

# --- Couleurs ---------------------------------------------------------------------

const PAPER := Color("f7eedc")
## Papier un peu plus sombre : cartes, cases, boutons au repos.
const PAPER_SHADE := Color("eddfc4")
const PAPER_DEEP := Color("dfcca6")
## Papier des champs où l'on écrit.
const FIELD := Color("fffaf0")
const CREAM := Color("fff6e3")
const COAL_RIM := Color("dbe6f7") # le liseré d'un charbon visé, plus froid que la craie
const INK := Color("3b2a1d")
const INK_SOFT := Color("6a523c")
const WOOD := Color("b98f5e")
const WOOD_DARK := Color("7a5233")
const OCHRE := Color("e0a43a")
const OCHRE_INK := Color("7d4e0e")
const MOSS := Color("58733a")
const MOSS_DARK := Color("44592c")
const MOSS_INK := Color("47602a")
const RUST := Color("b5452f")
const RUST_INK := Color("93391f")
## Voile posé sur le monde derrière un panneau : du soir, jamais du noir.
const DUSK := Color("2a1d1666")
const SHADOW := Color("2a1d1640")
## L'écran éteint d'un évanouissement, et l'ombre d'une blessure sur les bords.
const NIGHT := Color("1d1510")
const SUN := Color("ffd36b")
const MOON := Color("e3e8f6")
## Le ciel derrière le voile de l'arrivée.
const SKY_TOP := Color("cfe3e2")
const SKY_BOTTOM := Color("f7e6c8")
## Le large derrière un menu sans paysage : le titre crème s'y détache.
const SEA_TOP := Color("7fa9b0")
const SEA_BOTTOM := Color("3d6f7d")
## Cerne des textes écrits sur le monde.
const OUTLINE := Color("33241aeb")
const CLEAR := Color("f7eedc00")

# --- Tailles ----------------------------------------------------------------------

const TINY := 14
const SMALL := 16
const TEXT := 18
const HEADING := 21
const TITLE := 30
const HERO := 92
const OUTLINE_SIZE := 5
## Marges d'un panneau, d'une carte ; écart entre deux éléments.
const PANEL_MARGIN := 22
const CARD_MARGIN := 12
const ROW_MARGIN := 6
const GAP := 10
const PANEL_RADII: Array[int] = [20, 15, 19, 14]
const CARD_RADIUS := 11
const BUTTON_RADIUS := 10
## Épaisseur du bas d'un bouton : on le voit s'enfoncer.
const BUTTON_FOOT := 3
const FOCUS_WIDTH := 2
const COVER_SHADOW := 14

# --- Variations du thème (Control.theme_type_variation) ------------------------------

const TITLE_LABEL := &"TitleLabel"
const HEADING_LABEL := &"HeadingLabel"
const SOFT_LABEL := &"SoftLabel"
const NOTE_LABEL := &"NoteLabel"
## Ce qui vient de se passer, ou n'a pas marché : à lire tout de suite.
const NEWS_LABEL := &"NewsLabel"
## Ce qui est là, ce qui manque encore : plein et gras, ou fin et pâle.
const DONE_LABEL := &"DoneLabel"
const AWAY_LABEL := &"AwayLabel"
## Textes écrits sur le monde, crème cernée d'encre.
const WORLD_LABEL := &"WorldLabel"
const WORLD_TITLE := &"WorldTitle"
const WORLD_SMALL := &"WorldSmall"
## Encre cernée de crème : l'attente, sur le voile clair ou sur le pays.
const VEIL_LABEL := &"VeilLabel"
## Un message : un petit papier de la largeur de son texte.
const SLIP_LABEL := &"SlipLabel"
const PRIMARY_BUTTON := &"PrimaryButton"
## Un choix parmi d'autres : pris, il a le contour épais d'une carte choisie.
const CHOICE_BUTTON := &"ChoiceButton"
const QUIET_BUTTON := &"QuietButton"
## Bouton d'une ligne serrée (fabriquer, manger).
const SMALL_BUTTON := &"SmallButton"
## Ligne d'une liste qui défile (monde, copie) : un bouton dont le contour du clavier est
## en dedans, pour que la liste ne le coupe pas.
const ROW_BUTTON := &"RowButton"
## Le petit bouton au bout d'une ligne, sans boîte (« ••• »).
const ROW_QUIET := &"RowQuiet"
## Case d'un bloc dans le sac.
const TILE_BUTTON := &"TileButton"
const CARD := &"CardPanel"
const CARD_CHOSEN := &"CardChosenPanel"
## Ligne d'une liste (recette, provision) : la même carte, plus serrée.
const ROW := &"RowPanel"
const SLIP := &"SlipPanel"
## Un nombre dans la barre ou le sac, cerné de papier ; le numéro d'une touche, dessous.
const SLOT_LABEL := &"SlotLabel"
const SLOT_KEY := &"SlotKey"
## Le viseur : un point crème cerné d'encre.
const CROSSHAIR := &"CrosshairPanel"

const FONT_DIR := "res://client/polices/"
const SIGNS := FONT_DIR + "signes.woff2"

static var _theme: Theme
static var _fonts := {}


# --- Polices ------------------------------------------------------------------------

## Alegreya Sans (le texte) et Bellota (les titres), libres (SIL OFL 1.1). Les signes qui
## leur manquent sont dans SIGNS (✎, ✦, flèches : tirés de DejaVu Sans, libre aussi) ou
## dans la police de Godot (Ÿ, ∞), jamais laissés au système : là où il ne les a pas, un
## carré les remplace (testé). Leurs licences sont à côté ; un fichier absent ne fait
## pas d'erreur.
static func font() -> Font:
	return _font("alegreya_sans_medium")


static func bold() -> Font:
	return _font("alegreya_sans_bold")


static func italic() -> Font:
	return _font("alegreya_sans_medium_italic")


static func title_font() -> Font:
	return _font("bellota_bold")


## Le gras des textes écrits sur le monde : un peu espacé, leur cerne ne mange
## pas les lettres voisines.
static func world_font() -> Font:
	return _font("alegreya_sans_bold", 1)


static func _font(file: String, spacing := 0) -> Font:
	var key := "%s %d" % [file, spacing]
	if _fonts.has(key):
		return _fonts[key]
	var out: Font = ThemeDB.fallback_font
	var path := FONT_DIR + file + ".woff2"
	if ResourceLoader.exists(path):
		var v := FontVariation.new()
		v.base_font = load(path)
		v.fallbacks = [load(SIGNS), ThemeDB.fallback_font] if ResourceLoader.exists(SIGNS) else [ThemeDB.fallback_font]
		# Chiffres de la hauteur des capitales : une seed ou un compte se lit
		# mieux qu'avec les chiffres anciens de la police.
		v.opentype_features = {"lnum": 1}
		v.spacing_glyph = spacing
		out = v
	_fonts[key] = out
	return out


# --- Boîtes -------------------------------------------------------------------------

## Boîte unie aux coins ronds : fond, contour (0 : aucun), marges du contenu.
static func box(fill: Color, radius: int, border := Color.TRANSPARENT, width := 0, margin := Vector2.ZERO) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(width)
	s.content_margin_left = margin.x
	s.content_margin_right = margin.x
	s.content_margin_top = margin.y
	s.content_margin_bottom = margin.y
	return s


## Un panneau : une feuille coupée à la main (coins un peu inégaux), posée sur
## le monde avec son grain et son ombre douce (UiPaper).
static func sheet(margin := PANEL_MARGIN, sketched := false) -> UiPaper:
	return UiPaper.create(margin, sketched)


## La couverture d'un livre, posée comme une feuille.
static func cover(color: Color, radius: int) -> StyleBoxFlat:
	var s := box(color, radius)
	s.shadow_color = SHADOW
	s.shadow_size = COVER_SHADOW
	s.shadow_offset = Vector2(0, 4)
	return s


## Un ciel ou une mer peints : `top` en haut, `bottom` en bas.
static func wash(top: Color, bottom: Color) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.gradient = Gradient.new()
	t.gradient.set_color(0, top)
	t.gradient.set_color(1, bottom)
	t.fill_to = Vector2.DOWN
	return t


## Une carte dans un panneau ; choisie : contour épais en plus du papier clair.
static func card(chosen := false, margin := CARD_MARGIN) -> StyleBoxFlat:
	return box(FIELD if chosen else PAPER_SHADE, CARD_RADIUS, MOSS if chosen else Color(WOOD, 0.45), 3 if chosen else 1,
		Vector2(margin, margin))


## Un petit papier posé sur le monde : message, aide.
static func slip(margin := Vector2(12, 5)) -> StyleBoxFlat:
	var s := box(Color(PAPER, 0.94), 9, Color.TRANSPARENT, 0, margin)
	s.corner_radius_top_right = 12
	s.corner_radius_bottom_left = 7
	s.shadow_color = Color(SHADOW, 0.16)
	s.shadow_size = 5
	s.shadow_offset = Vector2(0, 2)
	return s


static func _button(fill: Color, edge: Color, foot := BUTTON_FOOT, margin := Vector2(16, 6)) -> StyleBoxFlat:
	var s := box(fill, BUTTON_RADIUS, edge, 1, margin)
	s.border_width_bottom = foot
	# Le texte descend avec le bouton qui s'enfonce.
	s.content_margin_top = margin.y + BUTTON_FOOT - foot
	s.content_margin_bottom = margin.y + foot - 1
	return s


## Une pastille de couleur (tenue du Passeur) : prise, un contour épais et
## décollé ; survolée, un contour moyen.
static func swatch(color: Color, side: float, chosen := false, hovered := false) -> StyleBoxFlat:
	var s := box(color, int(side / 2.0), INK if chosen else (WOOD_DARK if hovered else Color(INK, 0.4)),
		3 if chosen else (2 if hovered else 1))
	if chosen:
		s.set_corner_radius_all(int(side / 2.0) + 3)
		s.set_expand_margin_all(3)
	return s


## Le tour d'une pastille que le clavier désigne.
static func swatch_focus(side: float) -> StyleBoxFlat:
	return _focus(int(side / 2.0) + 3)


## Contour du contrôle que le clavier désigne : autour, jamais à la place.
static func _focus(radius := BUTTON_RADIUS, out := 3) -> StyleBoxFlat:
	var s := box(Color.TRANSPARENT, radius + out, INK, FOCUS_WIDTH)
	s.draw_center = false
	s.set_expand_margin_all(out)
	return s


# --- Le thème -------------------------------------------------------------------------

## Le thème de tous les écrans : le même objet pour tous, construit une fois.
static func theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = TEXT
	_labels(t)
	_buttons(t)
	_checks(t)
	_sliders(t)
	_fields(t)
	_panels(t)
	_bars(t)
	return t


static func _labels(t: Theme) -> void:
	t.set_color("font_color", "Label", INK)
	# La police de secours, plus haute, écarte déjà les lignes.
	t.set_constant("line_spacing", "Label", -1)
	_label(t, TITLE_LABEL, TITLE, INK, title_font())
	_label(t, HEADING_LABEL, HEADING, INK, bold())
	_label(t, SOFT_LABEL, TEXT, INK_SOFT, font())
	_label(t, NOTE_LABEL, SMALL, INK_SOFT, font())
	_label(t, NEWS_LABEL, TEXT, INK, bold())
	_label(t, DONE_LABEL, SMALL, MOSS_INK, bold())
	_label(t, AWAY_LABEL, SMALL, OCHRE_INK, italic())
	_label(t, SLIP_LABEL, TEXT, INK, font())
	t.set_stylebox("normal", SLIP_LABEL, slip())
	_label(t, SLOT_LABEL, SMALL, INK, bold())
	_outline(t, SLOT_LABEL, PAPER)
	_label(t, SLOT_KEY, TINY, INK_SOFT, bold())
	for e: Array in [[WORLD_LABEL, TEXT, world_font()], [WORLD_TITLE, TITLE, title_font()], [WORLD_SMALL, SMALL, world_font()]]:
		_label(t, e[0], e[1], CREAM, e[2])
		_outline(t, e[0], OUTLINE)
	_label(t, VEIL_LABEL, HEADING, INK, title_font())
	_outline(t, VEIL_LABEL, SKY_BOTTOM)


static func _outline(t: Theme, name: StringName, color: Color) -> void:
	t.set_color("font_outline_color", name, color)
	t.set_constant("outline_size", name, OUTLINE_SIZE)


static func _label(t: Theme, name: StringName, size: int, color: Color, f: Font) -> void:
	t.set_type_variation(name, "Label")
	t.set_font_size("font_size", name, size)
	t.set_font("font", name, f)
	t.set_color("font_color", name, color)


static func _buttons(t: Theme) -> void:
	_button_type(t, "Button", INK, {"normal": _button(PAPER_SHADE, WOOD), "hover": _button(FIELD, WOOD_DARK),
		"pressed": _button(PAPER_DEEP, WOOD_DARK, 1), "disabled": _button(Color(PAPER_SHADE, 0.45), Color(WOOD, 0.35), 1)})
	t.set_font("font", "Button", bold())
	t.set_constant("h_separation", "Button", 8)
	t.set_type_variation(PRIMARY_BUTTON, "Button")
	var wide := Vector2(20, 11)
	_button_type(t, PRIMARY_BUTTON, CREAM, {"normal": _button(MOSS, MOSS_DARK, 4, wide), "hover": _button(MOSS_DARK, INK, 4, wide),
		"pressed": _button(MOSS_DARK, INK, 1, wide), "disabled": _button(Color(PAPER_DEEP, 0.7), WOOD, 1, wide)})
	t.set_font_size("font_size", PRIMARY_BUTTON, HEADING)
	t.set_type_variation(QUIET_BUTTON, "Button")
	var small := Vector2(12, 5)
	_button_type(t, QUIET_BUTTON, INK, {"normal": box(CLEAR, BUTTON_RADIUS, CLEAR, 1, small),
		"hover": box(PAPER_SHADE, BUTTON_RADIUS, WOOD, 1, small), "pressed": box(PAPER_DEEP, BUTTON_RADIUS, WOOD_DARK, 1, small),
		"disabled": box(CLEAR, BUTTON_RADIUS, CLEAR, 1, small)})
	t.set_type_variation(SMALL_BUTTON, "Button")
	var tight := Vector2(11, 2)
	_button_type(t, SMALL_BUTTON, INK, {"normal": _button(FIELD, WOOD, 2, tight), "hover": _button(FIELD, WOOD_DARK, 2, tight),
		"pressed": _button(PAPER_DEEP, WOOD_DARK, 1, tight), "disabled": _button(CLEAR, Color(WOOD, 0.35), 1, tight)})
	t.set_font_size("font_size", SMALL_BUTTON, SMALL)
	t.set_type_variation(ROW_BUTTON, "Button")
	t.set_stylebox("focus", ROW_BUTTON, _focus(BUTTON_RADIUS, 0))
	t.set_type_variation(ROW_QUIET, QUIET_BUTTON)
	t.set_stylebox("focus", ROW_QUIET, _focus(BUTTON_RADIUS, 0))
	t.set_type_variation(CHOICE_BUTTON, "Button")
	var word := Vector2(9, 3)
	_button_type(t, CHOICE_BUTTON, INK, {"normal": box(CLEAR, BUTTON_RADIUS, Color(WOOD, 0.5), 1, word),
		"hover": box(PAPER_SHADE, BUTTON_RADIUS, WOOD_DARK, 1, word), "pressed": box(FIELD, BUTTON_RADIUS, MOSS, 3, word),
		"disabled": box(CLEAR, BUTTON_RADIUS, CLEAR, 1, word)})
	t.set_font_size("font_size", CHOICE_BUTTON, SMALL)
	t.set_type_variation(TILE_BUTTON, "Button")
	var none := Vector2.ZERO
	_button_type(t, TILE_BUTTON, INK, {"normal": box(PAPER_SHADE, CARD_RADIUS, Color(WOOD, 0.45), 1, none),
		"hover": box(FIELD, CARD_RADIUS, WOOD_DARK, 2, none), "pressed": box(PAPER_DEEP, CARD_RADIUS, WOOD_DARK, 2, none),
		"disabled": box(PAPER_SHADE, CARD_RADIUS, Color(WOOD, 0.3), 1, none)})


static func _button_type(t: Theme, name: StringName, color: Color, boxes: Dictionary) -> void:
	for state: String in boxes:
		t.set_stylebox(state, name, boxes[state])
	t.set_stylebox("hover_pressed", name, boxes["pressed"])
	t.set_stylebox("focus", name, _focus())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, name, color)
	t.set_color("font_disabled_color", name, INK_SOFT)


## Cases à cocher et choix : rond vide ou plein, carré vide ou coché.
static func _checks(t: Theme) -> void:
	var margin := Vector2(6, 4)
	for name: StringName in [&"CheckBox", &"CheckButton"]:
		for state in ["normal", "disabled"]:
			t.set_stylebox(state, name, box(CLEAR, BUTTON_RADIUS, Color.TRANSPARENT, 0, margin))
		for state in ["hover", "pressed", "hover_pressed"]:
			t.set_stylebox(state, name, box(Color(PAPER_DEEP, 0.55 if state != "pressed" else 0.0), BUTTON_RADIUS, Color.TRANSPARENT, 0, margin))
		t.set_stylebox("focus", name, _focus(BUTTON_RADIUS - 2))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(state, name, INK)
		t.set_color("font_disabled_color", name, INK_SOFT)
		t.set_font("font", name, bold())
		t.set_constant("h_separation", name, 9)
	for off: String in ["", "_disabled"]:
		var line := INK_SOFT if off != "" else INK
		var fill := FIELD if off == "" else PAPER_SHADE
		var mark := MOSS if off == "" else INK_SOFT
		t.set_icon("radio_unchecked" + off, "CheckBox", _svg('<circle cx="11" cy="11" r="8.5" fill="#%s" stroke="#%s" stroke-width="2"/>', [fill, line]))
		t.set_icon("radio_checked" + off, "CheckBox", _svg('<circle cx="11" cy="11" r="8.5" fill="#%s" stroke="#%s" stroke-width="2"/><circle cx="11" cy="11" r="4.8" fill="#%s"/>', [fill, line, mark]))
		t.set_icon("unchecked" + off, "CheckBox", _svg('<rect x="2.5" y="2.5" width="17" height="17" rx="5" fill="#%s" stroke="#%s" stroke-width="2"/>', [fill, line]))
		t.set_icon("checked" + off, "CheckBox", _svg('<rect x="2.5" y="2.5" width="17" height="17" rx="5" fill="#%s" stroke="#%s" stroke-width="2"/><path d="M6.5 11.5 L10 15 L16 7.5" fill="none" stroke="#%s" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>', [fill, line, mark]))


## Glissière : un trait d'encre, sa part prise en mousse, un galet qu'on pousse.
static func _sliders(t: Theme) -> void:
	var rail := box(PAPER_DEEP, 3, Color(WOOD, 0.7), 1, Vector2(0, 3))
	var taken := box(MOSS, 3, MOSS, 1, Vector2(0, 3))
	t.set_stylebox("slider", "HSlider", rail)
	t.set_stylebox("grabber_area", "HSlider", taken)
	t.set_stylebox("grabber_area_highlight", "HSlider", taken)
	t.set_stylebox("focus", "HSlider", _focus(BUTTON_RADIUS, 4))
	for state: Array in [["grabber", FIELD, INK], ["grabber_highlight", PAPER_SHADE, WOOD_DARK], ["grabber_disabled", PAPER_SHADE, INK_SOFT]]:
		t.set_icon(state[0], "HSlider", _svg('<circle cx="11" cy="11" r="8.5" fill="#%s" stroke="#%s" stroke-width="2.5"/>', [state[1], state[2]]))


## Petit dessin net à toutes les échelles (écran Retina compris).
static func _svg(body: String, colors: Array) -> Texture2D:
	var hex := colors.map(func(c: Color) -> String: return c.to_html(false))
	return DPITexture.create_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22">%s</svg>' % (body % hex))


static func _fields(t: Theme) -> void:
	var margin := Vector2(12, 6)
	t.set_stylebox("normal", "LineEdit", box(FIELD, BUTTON_RADIUS, WOOD, 1, margin))
	t.set_stylebox("read_only", "LineEdit", box(PAPER_SHADE, BUTTON_RADIUS, Color(WOOD, 0.5), 1, margin))
	var on := box(Color.TRANSPARENT, BUTTON_RADIUS, INK, FOCUS_WIDTH)
	on.draw_center = false
	t.set_stylebox("focus", "LineEdit", on)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_uneditable_color", "LineEdit", INK_SOFT)
	t.set_color("font_placeholder_color", "LineEdit", INK_SOFT)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", Color(OCHRE, 0.55))
	t.set_color("font_selected_color", "LineEdit", INK)
	t.set_constant("caret_width", "LineEdit", 2)


static func _panels(t: Theme) -> void:
	t.set_stylebox("panel", "PanelContainer", sheet())
	t.set_stylebox("panel", "Panel", sheet())
	for e: Array in [[CARD, card()], [CARD_CHOSEN, card(true)], [ROW, card(false, ROW_MARGIN)], [SLIP, slip()]]:
		t.set_type_variation(e[0], "PanelContainer")
		t.set_stylebox("panel", e[0], e[1])
	t.set_type_variation(CROSSHAIR, "Panel")
	t.set_stylebox("panel", CROSSHAIR, box(CREAM, 5, OUTLINE, 2))
	t.set_stylebox("panel", "TooltipPanel", box(FIELD, 8, WOOD, 1, Vector2(10, 5)))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font_size("font_size", "TooltipLabel", SMALL)
	t.set_font("font", "TooltipLabel", font())
	t.set_color("font_outline_color", "TooltipLabel", Color.TRANSPARENT)
	t.set_constant("outline_size", "TooltipLabel", 0)


## Traits de séparation, ascenseurs, barre d'attente.
static func _bars(t: Theme) -> void:
	for name: StringName in [&"HSeparator", &"VSeparator"]:
		var line := StyleBoxLine.new()
		line.color = Color(WOOD, 0.5)
		line.thickness = 1
		line.vertical = name == &"VSeparator"
		t.set_stylebox("separator", name, line)
		t.set_constant("separation", name, 9)
	for name: StringName in [&"VScrollBar", &"HScrollBar"]:
		t.set_stylebox("scroll", name, box(Color(PAPER_DEEP, 0.5), 4, Color.TRANSPARENT, 0, Vector2(4, 4)))
		t.set_stylebox("scroll_focus", name, box(PAPER_DEEP, 4, Color.TRANSPARENT, 0, Vector2(4, 4)))
		t.set_stylebox("grabber", name, box(WOOD, 4))
		t.set_stylebox("grabber_highlight", name, box(WOOD_DARK, 4))
		t.set_stylebox("grabber_pressed", name, box(WOOD_DARK, 4))
	t.set_stylebox("background", "ProgressBar", box(Color(WOOD_DARK, 0.2), 3))
	t.set_stylebox("fill", "ProgressBar", box(WOOD_DARK, 3))


# --- Outils des écrans ------------------------------------------------------------------

## Un texte prêt à poser : `kind` est une variation ci-dessus.
static func label(text: String, kind: StringName = &"Label", size := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = kind
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	return l


## Un nom écrit dans le monde (joueur, base) : comme les textes WORLD, et par-dessus ce que la
## mer dessine en dernier (l'écume de la tortue-île, les rayons du fond).
static func world_sign(l: Label3D) -> void:
	l.render_priority = 3
	l.outline_render_priority = 2
	l.font = world_font()
	l.modulate = CREAM
	l.outline_modulate = OUTLINE


## Rapport de contraste (WCAG) entre deux couleurs pleines, de 1 à 21.
static func contrast(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance()
	var lb := b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## `c` vu par-dessus `under` (une couleur transparente ne se juge pas seule).
static func over(c: Color, under: Color) -> Color:
	return under.lerp(Color(c, 1.0), c.a)
