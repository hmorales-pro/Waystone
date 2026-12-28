class_name MapView
extends Control
## Carte du monde (touche M) : le pays vu du dessus, calculé à partir de la seed
## (pas des blocs modifiés) et montré à l'aquarelle (map_wash.gdshader), avec les bases (zone et nom), le joueur
## et les autres joueurs. Jalon 9 : les pierres de chemin, d'après la liste
## reçue du serveur (waystone_layer : début d'un filon, zone floue d'une pierre,
## traits des rochers notés, losanges des pierres trouvées, vides ou pleins, étoile de la Pierre-Mère),
## leur nom au survol de la souris, et leur légende. Jalon 10 : le repère
## « Là où tu as perdu connaissance » (empreinte en pointillé, en mémoire
## seulement, effacée quand on y revient : scenes/game.gd). Jalon 11 : les radeaux
## (raft_layer), et une petite coupe avec le nom des bases que l'on rejoint par une
## pierre de passage (PassageBook) ; on ne part jamais d'ici.

const BASE_OWN_COLOR := UiStyle.OCHRE
const BASE_GUEST_COLOR := Color("7bd389")
const BASE_OTHER_COLOR := UiStyle.CREAM
const PLAYER_COLOR := Color("e63946")
const OTHER_PLAYER_COLOR := Color("4cc9f0")
const DEEP_WATER_COLOR := Color("2c5d86")
const SHALLOW_WATER_COLOR := Color("63b4bd")
const MARKER_SIZE := 7.0
## Le totem d'une base (px).
const BASE_ICON := 24.0
## Longueur de la flèche du joueur (fois MARKER_SIZE).
const PLAYER_ARROW_SCALE := 1.9
## Forme de la flèche (fractions de sa longueur devant le joueur) : demi-largeur
## et recul des ailes, creux de l'arrière. Longue et creusée : on voit la pointe.
const PLAYER_ARROW_WING := Vector2(0.52, 0.72)
const PLAYER_ARROW_NOTCH := 0.34
const ZONE_LINE_WIDTH := 2.0
const LABEL_FONT_SIZE := UiStyle.SMALL
const LABEL_OUTLINE := 5
## La feuille où la carte est posée : son bord autour de l'image, et la colonne
## de droite (titre, touches, légende), absente d'un écran trop étroit (px).
const SHEET_MARGIN := 14.0
const SIDE_WIDTH := 306.0
const SIDE_GAP := 8.0
const SIDE_LINE := 24.0
const TITLE_SIZE := 27
const TITLE_STROKE := Vector2(130.0, 8.0)
## Rose des vents, au bas de la colonne : son rayon, sa place depuis le coin de la
## carte, et l'écart à la légende sans lequel on s'en passe (px).
const ROSE_RADIUS := 34.0
const ROSE_AT := Vector2(74.0, -64.0)
const ROSE_ROOM := 66.0
## Part de papier dans les couleurs du sol (map_wash.gdshader), légende comprise.
const WASH := 0.2
## Légende des biomes et des pierres, sous le titre (px).
const LEGEND_SWATCH := 14.0
const LEGEND_LINE := 23.0
const LEGEND_MARGIN := 10.0
const LEGEND_TEXT_GAP := 8.0
## Rayon des symboles des pierres dans la légende (part de LEGEND_SWATCH).
const LEGEND_SYMBOL_SCALE := 0.45
## Titre, puis les touches (selon le clavier, KeyLabels.fill) : une ligne pour
## chaque partie dans la colonne.
const TITLE := "Carte du monde — {toggle_map} ou {pause} pour fermer — {go_home} : rentrer chez soi"
## Pierres de chemin : sortes de symboles (waystone_layer), encre, liseré
## clair qui les détache du relief, fond d'un losange vide ; zones floues ;
## plein turquoise des pierres, or blanc de la Mère (WS.*_LIGHT_COLOR).
const LAYER_ZONE := "zone"
const LAYER_VEIN_ZONE := "vein_zone"
const LAYER_VEIN := "vein"
const LAYER_STONE := "stone"
const LAYER_STONE_LIT := "stone_lit"
const LAYER_MOTHER := "mother"
const LAYER_MOTHER_LIT := "mother_lit"
const LAYER_RAFT := "raft"
const LAYER_RAFT_OTHER := "raft_other"
const LAYER_PASSAGE := "passage"
const RAFT_COLOR := UiStyle.WOOD
const STONE_INK := UiStyle.INK
const STONE_HALO := Color(UiStyle.CREAM, 0.85)
const STONE_HOLLOW := Color(UiStyle.CREAM, 0.35)
const ZONE_COLOR := UiStyle.CREAM
## Cercle autour de l'étoile de la Pierre-Mère (part de son rayon) : le joueur, au
## début, est dessus ; elle dépasse autour de sa flèche et reste reconnaissable.
const MOTHER_RING_SCALE := 1.3
## Nom d'une pierre survolée : écart au symbole, marge intérieure, fond et
## liseré (lisible sur le relief), marge au bord de la carte.
const TOOLTIP_GAP := 6.0
const TOOLTIP_PADDING := Vector2(8.0, 5.0)
const TOOLTIP_MARGIN := 6.0
## Légende des pierres (symboles dessinés, pas de caractère Unicode).
const LEGEND_STONES: Array[Dictionary] = [
	{"symbol": LAYER_STONE, "text": "pierre de chemin"},
	{"symbol": LAYER_STONE_LIT, "text": "pierre rallumée"},
	{"symbol": LAYER_MOTHER, "text": "Pierre-Mère"},
	{"symbol": LAYER_VEIN_ZONE, "text": "un filon commence par ici"},
	{"symbol": LAYER_ZONE, "text": "une pierre dort par ici"},
	{"symbol": LAYER_VEIN, "text": "rocher veiné : les brins se rejoignent"},
	{"text": "du côté de la pierre"}, # suite de la ligne d'avant, sans symbole
]

## Légende des radeaux, quand il y en a sur la carte.
const LEGEND_RAFTS: Array[Dictionary] = [
	{"symbol": LAYER_RAFT, "text": "ton radeau, la proue en pointe"},
	{"symbol": LAYER_RAFT_OTHER, "text": "radeau d'un autre"},
]

## Légende des pierres de passage, s'il y a une base que l'on rejoint par l'une d'elles.
const LEGEND_PASSAGES: Array[Dictionary] = [{"symbol": LAYER_PASSAGE, "text": "base reliée"}]
## La petite coupe devant le nom d'une base : demi-hauteur, et ce qu'elle prend au nom (px).
const CUP_SIZE := 7.0
const CUP_ROOM := 19.0

## Chez soi à bord, et taille du radeau sous la flèche du joueur (raft_radius).
const HOME_OWN_TEXT := "Chez toi"
const HOME_OTHER_TEXT := "Chez toi, radeau de %s"
const RAFT_ABOARD_SCALE := 1.6
const RAFT_CLEAR := 0.25

## Repère du dernier évanouissement (jalon 10) : une empreinte de pas en
## pointillé (sole et talon), cerclée de clair pour se détacher du relief.
const FAINT_MARK_TEXT := "Là où tu as perdu connaissance"
const FAINT_MARK_INK := UiStyle.INK
const FAINT_MARK_HALO := UiStyle.CREAM
const FAINT_MARK_SIZE := 12.0
const FAINT_MARK_DASHES := 14
## Écart entre l'empreinte et son texte (px).
const FAINT_MARK_TEXT_GAP := 4.0

var player: Player
## Où le joueur a perdu connaissance (Vector3), null sans repère.
var faint_mark: Variant = null:
	set(v):
		faint_mark = v
		queue_redraw()
## Autres joueurs affichés (peer_id -> RemotePlayer), même dictionnaire que la partie.
var remote_players: Dictionary = {}
## Radeaux affichés (id -> Raft), même dictionnaire que la partie.
var rafts: Dictionary = {}
## Base de réapparition, ou radeau où l'on a son chez-soi (pour le signaler sur la
## carte) ; 0 : ce n'est pas là.
var home_base_getter: Callable
var home_raft_getter: Callable
## Pierre dont le nom est montré quoi qu'il arrive (tools/screenshot.gd : la
## souris n'y est pas) ; "" : celle que la souris survole.
var pinned_hover := ""
## Où était la souris à l'ouverture : tant qu'elle n'a pas bougé, aucun nom
## (libérée au milieu de l'écran, elle tomberait sur la Pierre-Mère, près de
## l'arrivée, au milieu de la carte).
var _open_mouse := Vector2.INF

var _texture: ImageTexture
var _tooltip_style := UiStyle.slip(TOOLTIP_PADDING)
var _sheet := UiStyle.sheet(UiStyle.PANEL_MARGIN, true)
var _stroke: UiStroke
## Le pays, derrière ce que la carte dessine elle-même, et la feuille dessous.
var _wash: TextureRect
var _back: Control
var _task_id := -1
var _image: Image


func _ready() -> void:
	theme = UiStyle.theme()
	_stroke = UiStroke.create(TITLE_STROKE.x)
	_stroke.size = TITLE_STROKE
	add_child(_stroke)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_back = Control.new()
	_back.draw.connect(_draw_sheet)
	_wash = TextureRect.new()
	_wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://client/map_wash.gdshader")
	for colors: Array in [["paper", UiStyle.PAPER], ["ink", UiStyle.INK], ["shallow", SHALLOW_WATER_COLOR], ["deep", DEEP_WATER_COLOR]]:
		paint.set_shader_parameter(colors[0], colors[1])
	paint.set_shader_parameter("wash", WASH)
	_wash.material = paint
	for behind: Control in [_back, _wash]:
		behind.show_behind_parent = true
		behind.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(behind)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(func() -> void:
		if visible and is_inside_tree():
			_open_mouse = get_local_mouse_position())


## Lance le calcul de l'image du relief en arrière-plan (environ 0,3 s).
func start_building(shape: WorldShape) -> void:
	if _task_id != -1 or _texture != null:
		return
	_task_id = WorkerThreadPool.add_task(func() -> void: _image = build_image(shape))


func is_ready() -> bool:
	_poll_task()
	return _texture != null


func _poll_task() -> void:
	if _task_id == -1 or not WorkerThreadPool.is_task_completed(_task_id):
		return
	WorkerThreadPool.wait_for_task_completion(_task_id)
	_task_id = -1
	if _image != null:
		_texture = ImageTexture.create_from_image(_image)
		_wash.texture = _texture
		_image = null


func _exit_tree() -> void:
	if _task_id != -1:
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_task_id = -1


## Image du relief : un pixel pour WS.MAP_SCALE × WS.MAP_SCALE blocs. Couleur
## du bloc de surface teintée par le biome, ombrée selon la pente ; l'eau fonce
## avec la profondeur. Alpha : la hauteur, 0,5 et plus pour la terre, moins sous la
## mer. N'utilise que la seed (appelable depuis un thread).
static func build_image(shape: WorldShape) -> Image:
	var n := WS.WORLD_SIZE / WS.MAP_SCALE
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for z in n:
		var west := shape.surface_height(0, z * WS.MAP_SCALE)
		for x in n:
			var col := shape.column(x * WS.MAP_SCALE, z * WS.MAP_SCALE)
			var h := col.x
			var c: Color
			if h < WS.SEA_LEVEL:
				var depth := clampf(float(WS.SEA_LEVEL - h) / float(WS.SEA_LEVEL - WS.OCEAN_FLOOR), 0.0, 1.0)
				c = SHALLOW_WATER_COLOR.lerp(DEEP_WATER_COLOR, sqrt(depth))
				c.a = 0.49 * (1.0 - depth)
			else:
				c = land_color(col.y, col.z)
				c = c.lightened(clampf((h - west) * WS.MAP_RELIEF_SHADING, 0.0, 0.5)) if h >= west \
					else c.darkened(clampf((west - h) * WS.MAP_RELIEF_SHADING, 0.0, 0.5))
				c.a = 0.51 + 0.49 * clampf(float(h - WS.SEA_LEVEL) / WS.SEA_LEVEL, 0.0, 1.0)
			img.set_pixel(x, z, c)
			west = h
	return img


## Couleur d'une colonne de terre : bloc du dessus mêlé à la teinte du biome.
static func land_color(biome: int, top: int) -> Color:
	var def := Blocks.get_def(top)
	var c: Color = def.get("top_color", def["color"])
	c = c.lerp(Biomes.get_map_color(biome), WS.MAP_BIOME_TINT)
	if biome == Biomes.FOREST:
		c = c.darkened(WS.MAP_FOREST_DARKEN)
	return c


## Entrées de la légende : [{color, text}], un par biome terrestre ; avec
## `stones` (le monde a des pierres de chemin), puis [{symbol, text}], un par
## symbole des pierres ({text} seul : la suite de la ligne d'avant), puis ceux des
## radeaux de `shown_rafts` (raft_layer), et la coupe des bases reliées (`passages`).
static func legend_entries(stones := false, shown_rafts: Array[Dictionary] = [], passages := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in Biomes.LAND:
		out.append({"color": Biomes.get_map_color(b), "text": Biomes.legend_text(b)})
	if stones:
		out.append_array(LEGEND_STONES)
	for line in LEGEND_RAFTS:
		if shown_rafts.any(func(e: Dictionary) -> bool: return e["kind"] == line["symbol"]):
			out.append(line)
	if passages:
		out.append_array(LEGEND_PASSAGES)
	return out


## Les bases que l'on rejoint par une pierre de passage (id -> true).
func linked_bases() -> Dictionary:
	var out := {}
	if player != null and is_instance_valid(player) and player.passages != null:
		for id: int in player.bases:
			if player.passages.linked(id):
				out[id] = true
	return out


## Radeaux à montrer à qui se tient en `eye` : [{kind, id, name, x, z, yaw}]. Le sien
## (`own` : vrai pour un radeau à soi) toujours ; celui d'un autre à
## WS.MAP_RAFT_DISTANCE blocs ou moins. Dans l'ordre du dessin : le sien par-dessus.
static func raft_layer(all: Array, eye: Vector3, own: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mine: Array[Dictionary] = []
	for raft: Raft in all:
		var at := raft.position
		var is_own: bool = own.call(raft)
		if not is_own and Vector2(at.x - eye.x, at.z - eye.z).length() > WS.MAP_RAFT_DISTANCE:
			continue
		(mine if is_own else out).append({"kind": LAYER_RAFT if is_own else LAYER_RAFT_OTHER, "id": raft.raft_id,
			"name": raft.owner_name, "x": at.x, "z": at.z, "yaw": raft.rotation.y})
	return out + mine


## Rayon du symbole d'un radeau en `at` (écran) : celui que cacherait la flèche du
## joueur, en `arrow`, dépasse tout autour d'elle ; il se dessine alors sans son bois : on
## voit l'eau où il est.
static func raft_radius(at: Vector2, arrow: Vector2) -> float:
	return WS.MAP_RAFT_RADIUS * (RAFT_ABOARD_SCALE if at.distance_to(arrow) < WS.MAP_RAFT_RADIUS else 1.0)


## Texte à côté du radeau `e` (raft_layer) si l'on y habite (`home_raft`), "" sinon.
static func raft_label(e: Dictionary, home_raft: int) -> String:
	if e["id"] != home_raft:
		return ""
	return HOME_OWN_TEXT if e["kind"] == LAYER_RAFT else HOME_OTHER_TEXT % e["name"]


## Symboles des pierres de chemin, CALCULÉS à partir de la liste reçue `ws`
## (elle est envoyée en entier : rien de secret) : [{kind, key, x, z}], en
## coordonnées du monde, dans l'ordre du dessin :
## - LAYER_VEIN_ZONE : « un filon commence par ici », cercle de `radius` blocs
##   autour du premier rocher (jamais centré sur lui) ;
## - LAYER_ZONE : « une pierre dort par ici », cercle de `radius` blocs autour
##   de la pierre (jamais centré sur elle), resserré au second coup de pouce ;
## - LAYER_VEIN : trait d'un rocher noté (`angle` : vers sa source, `form`),
##   ni prolongé ni relié : c'est au joueur de relier ;
##   aucun des trois ne se survole, et tous s'effacent quand la pierre est
##   trouvée ;
## - LAYER_STONE / LAYER_STONE_LIT : pierre trouvée (losange vide) ou
##   rallumée (plein) ;
## - LAYER_MOTHER / LAYER_MOTHER_LIT : la Pierre-Mère, toujours (posée).
## Les autres pierres ne se montrent pas.
static func waystone_layer(ws: Waystones) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if ws == null:
		return out
	var keys := ws.stones.keys()
	keys.sort()
	var marks: Array[Dictionary] = []
	var veins: Array[Dictionary] = []
	for key: String in keys:
		var s: Waystones.Stone = ws.stones[key]
		if s.lit or s.found:
			marks.append({"kind": LAYER_STONE_LIT if s.lit else LAYER_STONE, "key": key,
				"x": s.pos.x + 0.5, "z": s.pos.z + 0.5})
			continue
		var hint := Waystones.hint_of(s)
		if hint != Waystones.Hint.NONE:
			out.append({"kind": LAYER_VEIN_ZONE if hint == Waystones.Hint.VEIN else LAYER_ZONE, "key": key,
				"x": s.zone.x, "z": s.zone.y, "radius": s.radius})
		for e: Array in s.seen:
			veins.append({"kind": LAYER_VEIN, "key": key, "x": e[0] + 0.5, "z": e[1] + 0.5,
				"angle": VeinSites.heading_angle(posmod(e[2], WS.VEIN_CAPS)), "form": clampi(e[3], 0, VeinSites.Form.THIN),
				"mirror": VeinRocks.is_mirrored(Vector3i(e[0], 0, e[1]))})
	out.append_array(veins)
	out.append_array(marks)
	if ws.mother != null and ws.mother.placed:
		out.append({"kind": LAYER_MOTHER_LIT if ws.mother.lit else LAYER_MOTHER, "key": WS.MOTHER_KEY,
			"x": ws.mother.pos.x + 0.5, "z": ws.mother.pos.z + 0.5})
	return out


## Nom montré au survol d'un symbole (`e` : entrée de waystone_layer) :
## « Pierre de chemin du marais — rallumée par Tom, jour 5 », « … — attend
## 6 × Argile », « La Pierre-Mère — attend encore » ; une zone : aucun.
static func hover_text(e: Dictionary, ws: Waystones) -> String:
	if ws == null:
		return ""
	match e.get("kind"):
		LAYER_MOTHER:
			return "%s — attend encore" % CarnetContent.name_of(Journal.PIERRES, WS.MOTHER_KEY)
		LAYER_MOTHER_LIT:
			var day := ws.mother.lit_day if ws.mother != null else 0
			return "%s — embrasée%s" % [CarnetContent.name_of(Journal.PIERRES, WS.MOTHER_KEY),
				", jour %d" % day if day > 0 else ""]
		LAYER_STONE, LAYER_STONE_LIT:
			var s: Waystones.Stone = ws.stones.get(e.get("key"))
			if s == null:
				return ""
			if s.lit:
				return "%s — rallumée par %s, jour %d" % [Waystones.stone_name(s), s.lit_by, s.lit_day]
			if Waystones.has_riddle(s):
				return "%s — attend %s" % [Waystones.stone_name(s), StoneRiddles.WAITS[s.riddle]]
			var id := Waystones.offering_id(s)
			var wants := "%d × %s" % [s.amount, Blocks.get_display_name(id)] if id >= 0 \
				else "une offrande d'une autre version du jeu"
			return "%s — attend %s" % [Waystones.stone_name(s), wants]
	return ""


func _process(_delta: float) -> void:
	if visible:
		_poll_task()
		queue_redraw()


## Rectangle (écran) où la carte est dessinée : elle laisse à sa droite la
## colonne du titre et de la légende, l'ensemble au milieu de l'écran.
func map_rect() -> Rect2:
	var side := size.y * WS.MAP_SCREEN_FRACTION
	var column := SIDE_WIDTH if has_column() else 0.0
	return Rect2(Vector2((size.x - side - column) / 2.0, (size.y - side) / 2.0), Vector2(side, side))


## Vrai si l'écran est assez large pour la colonne à droite de la carte.
func has_column() -> bool:
	return size.y * WS.MAP_SCREEN_FRACTION + SIDE_WIDTH + 2.0 * SHEET_MARGIN <= size.x


## Position d'un point du monde (x, z) sur l'écran.
func world_to_screen(x: float, z: float) -> Vector2:
	var r := map_rect()
	return r.position + Vector2(x, z) / float(WS.WORLD_SIZE) * r.size


## Le pays assombri derrière, et la feuille.
func _draw_sheet() -> void:
	var r := map_rect()
	_back.draw_rect(Rect2(Vector2.ZERO, size), UiStyle.DUSK)
	_back.draw_style_box(_sheet, Rect2(r.position, r.size + Vector2(SIDE_WIDTH if has_column() else 0.0, 0.0)).grow(SHEET_MARGIN))


func _draw() -> void:
	var r := map_rect()
	var font := UiStyle.bold()
	_back.queue_redraw()
	_wash.position = r.position
	_wash.size = r.size
	_draw_title(r)
	if _texture == null:
		draw_string(font, Vector2(r.position.x, r.get_center().y), "Carte en préparation…", HORIZONTAL_ALIGNMENT_CENTER, r.size.x,
			UiStyle.HEADING, UiStyle.INK_SOFT)
		return
	if not has_column():
		_draw_slip(font, r.position + Vector2.ONE * LEGEND_MARGIN, KeyLabels.fill(TITLE))
	var ws := _waystones()
	var here := player != null and is_instance_valid(player)
	var floating: Array[Dictionary] = []
	if here:
		floating = raft_layer(rafts.values().filter(is_instance_valid), player.global_position, player.owns)
	var linked := linked_bases()
	_draw_legend(font, r, ws != null and ws.has_any(), floating, not linked.is_empty())
	if not here:
		return
	var layer := waystone_layer(ws)
	_draw_waystones(layer, 0)
	# La Pierre-Mère d'abord : elle est à quelques blocs de l'arrivée, là où l'on se
	# trouve au début et où l'on bâtit souvent. Les bases, les joueurs et la flèche
	# passent devant elle (on se cherche d'abord soi-même ; son cercle dépasse), et un
	# rocher noté devant la flèche : on le note debout à côté, elle le cachait.
	_draw_waystones(layer, 1)
	var kept := _mother_places(layer) # ce qu'aucun nom ne couvre : son étoile, et les bases
	for base: Dictionary in player.bases.values():
		var at := world_to_screen(base["totem"].x + 0.5, base["totem"].z + 0.5)
		kept.append(Vector3(at.x, at.y, BASE_ICON / 2.0))
	var names: Array[Rect2] = [] # ceux déjà écrits
	var home_id: int = home_base_getter.call() if home_base_getter.is_valid() else 0
	for id: int in player.bases:
		var base: Dictionary = player.bases[id]
		var zone := BaseZone.rect(base["totem"])
		var a := world_to_screen(zone.position.x, zone.position.y)
		var b := world_to_screen(zone.end.x, zone.end.y)
		var color := BASE_OWN_COLOR if player.is_owner_of(base) \
			else (BASE_GUEST_COLOR if player.is_member_of(base) else BASE_OTHER_COLOR)
		draw_rect(Rect2(a, b - a), color, false, ZONE_LINE_WIDTH)
		var t: Vector3i = base["totem"]
		var p := world_to_screen(t.x + 0.5, t.z + 0.5)
		draw_texture_rect(BlockIcons.icon(Blocks.TOTEM), Rect2(p - Vector2.ONE * BASE_ICON / 2.0, Vector2.ONE * BASE_ICON), false)
		var text: String = base["name"] + (" (chez toi)" if id == home_id else "")
		_draw_label_near(font, p, text, kept, names, r, FAINT_MARK_SIZE, linked.has(id))
	var home_raft: int = home_raft_getter.call() if home_raft_getter.is_valid() else 0
	var arrow := world_to_screen(player.global_position.x, player.global_position.z)
	for e in floating:
		var at := world_to_screen(e["x"], e["z"])
		var radius := raft_radius(at, arrow)
		_draw_symbol(e["kind"], at, radius, e["yaw"], radius > WS.MAP_RAFT_RADIUS)
		var text := raft_label(e, home_raft)
		if text != "":
			_draw_label_near(font, at, text, kept, names, r, radius)
	for peer_id: int in remote_players:
		var rp := remote_players[peer_id] as RemotePlayer
		if rp != null and is_instance_valid(rp):
			var q := world_to_screen(rp.position.x, rp.position.z)
			draw_circle(q, MARKER_SIZE * 0.7 + 1.5, UiStyle.OUTLINE)
			draw_circle(q, MARKER_SIZE * 0.7, OTHER_PLAYER_COLOR)
			_draw_label_near(font, q, rp.nickname, kept, names, r)
	_draw_player_arrow(arrow, player.rotation.y)
	_draw_waystones(layer, 2)
	# Le repère passe devant elle : on s'évanouit souvent près de l'arrivée, et
	# son étoile cachait l'empreinte et le début du texte.
	if faint_mark is Vector3:
		var fm: Vector3 = faint_mark
		var at := world_to_screen(fm.x, fm.z)
		draw_faint_mark(self, at, FAINT_MARK_SIZE)
		var text_size := font.get_string_size(FAINT_MARK_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
		var box := faint_label_rect(at, text_size, _faint_obstacles(layer), r, FAINT_MARK_SIZE, names)
		_draw_label(font, box.position + Vector2(0.0, font.get_ascent(LABEL_FONT_SIZE)), FAINT_MARK_TEXT)
	# Nom de la pierre survolée, par-dessus tout le reste, sur un fond, gardé
	# dans le cadre de la carte (retourné à gauche ou vers le haut au bord).
	var hovered := hovered_entry(layer)
	var text := hover_text(hovered, ws)
	if not text.is_empty():
		var at := world_to_screen(hovered["x"], hovered["z"])
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
		var radius := WS.MAP_MOTHER_RADIUS if str(hovered["kind"]).begins_with(LAYER_MOTHER) else WS.MAP_STONE_RADIUS
		var box := tooltip_rect(at, radius, text_size, r)
		draw_style_box(_tooltip_style, box)
		var baseline := box.position + Vector2(TOOLTIP_PADDING.x,
			TOOLTIP_PADDING.y + font.get_ascent(LABEL_FONT_SIZE))
		draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, UiStyle.INK)


## Empreinte de pas en pointillé (sole et talon) centrée en `at`, de demi-
## hauteur `r`, sur `canvas` (carte, captures) : un trait clair dessous, des
## tirets sombres dessus, jamais pleine (c'est un repère, pas un lieu).
static func draw_faint_mark(canvas: CanvasItem, at: Vector2, r: float) -> void:
	var sole := _ellipse(at + Vector2(0.0, -r * 0.3), Vector2(r * 0.45, r * 0.65))
	var heel := _ellipse(at + Vector2(r * 0.05, r * 0.68), Vector2(r * 0.32, r * 0.3))
	for loop: PackedVector2Array in [sole, heel]:
		canvas.draw_polyline(loop, FAINT_MARK_HALO, WS.MAP_STONE_LINE * 2.6, true)
		for i in range(0, loop.size() - 1, 2):
			canvas.draw_line(loop[i], loop[i + 1], FAINT_MARK_INK, WS.MAP_STONE_LINE, true)


## Ce que le texte du repère ne doit pas toucher : l'étoile de la Pierre-Mère et
## son cercle, la flèche du joueur (x, y et rayon, à l'écran).
func _faint_obstacles(layer: Array[Dictionary]) -> Array[Vector3]:
	var at := world_to_screen(player.global_position.x, player.global_position.z)
	return [Vector3(at.x, at.y, MARKER_SIZE * PLAYER_ARROW_SCALE)] + _mother_places(layer)


## L'étoile de la Pierre-Mère et son cercle, à l'écran (x, y, rayon).
func _mother_places(layer: Array[Dictionary]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for e in layer:
		if str(e["kind"]).begins_with(LAYER_MOTHER):
			var at := world_to_screen(e["x"], e["z"])
			out.append(Vector3(at.x, at.y, WS.MAP_MOTHER_RADIUS * MOTHER_RING_SCALE + WS.MAP_STONE_LINE * 1.5))
	return out


## Un nom à côté de ce qui est en `at` (de rayon `radius`), là où il ne couvre ni un des
## `obstacles`, ni un des noms déjà écrits (`names`, dont il est ensuite) ; `cup` : une
## petite coupe avec lui (base reliée).
func _draw_label_near(font: Font, at: Vector2, text: String, obstacles: Array[Vector3], names: Array[Rect2], frame: Rect2, radius := FAINT_MARK_SIZE, cup := false) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
	var box := faint_label_rect(at, text_size + Vector2(CUP_ROOM if cup else 0.0, 0.0), obstacles, frame, radius, names)
	names.append(box)
	var lead := 0.0
	if cup:
		var mark := cup_place(at, box)
		lead = CUP_ROOM if mark.x < box.get_center().x else 0.0
		_draw_symbol(LAYER_PASSAGE, mark, CUP_SIZE)
	_draw_label(font, box.position + Vector2(lead, font.get_ascent(LABEL_FONT_SIZE)), text)


## Où se dessine la petite coupe d'un nom écrit dans `box` : au bout le plus proche du lieu
## `at`. À l'autre, on croirait la base là-bas.
static func cup_place(at: Vector2, box: Rect2) -> Vector2:
	return Vector2(box.end.x - CUP_SIZE if box.end.x <= at.x else box.position.x + CUP_SIZE, box.get_center().y)


## Cadre (écran) du texte du repère posé en `at`, de taille `text_size` : à
## droite de l'empreinte (ou d'un symbole de rayon `radius`), sinon à gauche,
## dessous ou dessus, le premier qui tient dans la carte `frame` sans toucher un
## des `obstacles` (x, y, rayon) ni un des `names` ; aucun : à droite, sans sortir de la carte.
static func faint_label_rect(at: Vector2, text_size: Vector2, obstacles: Array[Vector3], frame: Rect2, radius := FAINT_MARK_SIZE, names: Array[Rect2] = []) -> Rect2:
	var gap := radius + FAINT_MARK_TEXT_GAP
	var places := [Vector2(at.x + gap, at.y - text_size.y * 0.5), Vector2(at.x - gap - text_size.x, at.y - text_size.y * 0.5),
		Vector2(at.x - text_size.x * 0.5, at.y + gap), Vector2(at.x - text_size.x * 0.5, at.y - gap - text_size.y)]
	for pos: Vector2 in places:
		var box := Rect2(pos, text_size)
		if frame.encloses(box) and not names.any(func(n: Rect2) -> bool: return n.intersects(box)) and obstacles.all(func(o: Vector3) -> bool:
				var c := Vector2(o.x, o.y)
				return c.distance_to(c.clamp(box.position, box.end)) >= o.z):
			return box
	return Rect2(places[0].clamp(frame.position, (frame.end - text_size).max(frame.position)), text_size)


static func _ellipse(c: Vector2, radii: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in FAINT_MARK_DASHES + 1:
		var a := TAU * i / FAINT_MARK_DASHES
		pts.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return pts


## Cadre (écran) du nom d'un symbole de rayon `radius` en `at`, pour un
## texte de taille `text_size`, dans la carte `frame` : à droite du symbole,
## centré sur lui ; retourné à gauche s'il dépasserait le bord droit, au-dessus
## s'il dépasserait le bas (au-dessous s'il dépasserait le haut) ; toujours
## gardé dans le cadre, à TOOLTIP_MARGIN de ses bords.
static func tooltip_rect(at: Vector2, radius: float, text_size: Vector2, frame: Rect2) -> Rect2:
	var size := text_size + TOOLTIP_PADDING * 2.0
	var inner := frame.grow(-TOOLTIP_MARGIN)
	var pos := Vector2(at.x + radius + TOOLTIP_GAP, at.y - size.y / 2.0)
	if pos.x + size.x > inner.end.x:
		pos.x = at.x - radius - TOOLTIP_GAP - size.x
	if pos.y + size.y > inner.end.y:
		pos.y = at.y - radius - TOOLTIP_GAP - size.y
	elif pos.y < inner.position.y:
		pos.y = at.y + radius + TOOLTIP_GAP
	pos.x = clampf(pos.x, inner.position.x, maxf(inner.end.x - size.x, inner.position.x))
	pos.y = clampf(pos.y, inner.position.y, maxf(inner.end.y - size.y, inner.position.y))
	return Rect2(pos, size)


## Légende biome → ressource, puis les symboles des pierres (`stones`), des radeaux
## (`floating`), des bases reliées (`passages`).
## Elle se place dans la colonne de droite, sous le titre, pour ne cacher ni la terre
## ni les repères, et la rose des vents au-dessous ; si l'écran est trop étroit, elle
## passe en bas à droite de la carte, sur son papier.
func _draw_legend(font: Font, r: Rect2, stones: bool, floating: Array[Dictionary], passages: bool) -> void:
	var entries := legend_entries(stones, floating, passages)
	var box := legend_rect(font, r, entries)
	if box.intersects(r):
		draw_style_box(_tooltip_style, box)
	elif r.end.y + ROSE_AT.y - ROSE_RADIUS >= box.end.y + ROSE_ROOM - ROSE_RADIUS:
		_draw_rose(Vector2(r.end.x, r.end.y) + ROSE_AT)
	var y := box.position.y + LEGEND_MARGIN + LEGEND_SWATCH
	for e in entries:
		var at := Vector2(box.position.x + LEGEND_MARGIN, y)
		var sw := Rect2(at - Vector2(0, LEGEND_SWATCH), Vector2(LEGEND_SWATCH, LEGEND_SWATCH))
		if e.has("symbol"):
			# L'étoile de la Mère et son cercle tiennent dans la case.
			var symbol_scale := LEGEND_SYMBOL_SCALE
			if str(e["symbol"]).begins_with(LAYER_MOTHER):
				symbol_scale /= MOTHER_RING_SCALE
			# Les cercles, clairs, se lisent comme sur la carte : sur le vert.
			if e["symbol"] in [LAYER_ZONE, LAYER_VEIN_ZONE]:
				RegionSketch.blot(self, sw.get_center(), LEGEND_SWATCH * 0.72, Biomes.get_map_color(Biomes.FOREST).lerp(UiStyle.PAPER, WASH))
			_draw_symbol(e["symbol"], sw.get_center(), LEGEND_SWATCH * symbol_scale)
		elif e.has("color"):
			RegionSketch.blot(self, sw.get_center(), LEGEND_SWATCH * 0.62, (e["color"] as Color).lerp(UiStyle.PAPER, WASH))
		draw_string(font, at + Vector2(LEGEND_SWATCH + LEGEND_TEXT_GAP, 0), e["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE,
			UiStyle.INK)
		y += LEGEND_LINE


## La rose des vents : quatre branches à l'encre, le nord en haut (-Z).
func _draw_rose(at: Vector2) -> void:
	draw_arc(at, ROSE_RADIUS * 0.62, 0.0, TAU, 40, Color(UiStyle.INK_SOFT, 0.5), 1.2, true)
	for i in 8:
		var long := ROSE_RADIUS if i % 2 == 0 else ROSE_RADIUS * 0.5
		var a := TAU * i / 8.0 - PI / 2.0
		var tip := at + Vector2.from_angle(a) * long
		for s: float in [-1.0, 1.0]:
			var side := at + Vector2.from_angle(a + s * PI / 4.0) * ROSE_RADIUS * (0.20 if i % 2 == 0 else 0.13)
			var half := PackedVector2Array([at, tip, side])
			draw_colored_polygon(half, UiStyle.INK_SOFT if s > 0.0 else UiStyle.PAPER)
			draw_polyline(PackedVector2Array([tip, side, at]), UiStyle.INK_SOFT, 1.0, true)
	var font := UiStyle.title_font()
	var width := font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.SMALL).x
	draw_string(font, at + Vector2(-width / 2.0, -ROSE_RADIUS - 5.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.SMALL, UiStyle.INK)


## Pierres reçues (celles du joueur local : Player.waystones), null sans.
func _waystones() -> Waystones:
	return player.waystones if player != null and is_instance_valid(player) else null


## Rang où se dessine un symbole (waystone_layer) : 0, les zones et les losanges ; 1,
## l'étoile de la Pierre-Mère, sous les bases et la flèche du joueur ; 2, les rochers notés, par-dessus tout cela.
static func layer_rank(kind: String) -> int:
	return 2 if kind == LAYER_VEIN else int(kind.begins_with(LAYER_MOTHER))


## Les symboles du rang `rank` (layer_rank) de `layer`.
func _draw_waystones(layer: Array[Dictionary], rank: int) -> void:
	var px := map_rect().size.x / float(WS.WORLD_SIZE)
	var mother := Vector2.INF
	for e in layer:
		if layer_rank(e["kind"]) == 1:
			mother = world_to_screen(e["x"], e["z"])
	for e in layer:
		if layer_rank(e["kind"]) != rank:
			continue
		var at := world_to_screen(e["x"], e["z"])
		if e["kind"] == LAYER_ZONE:
			WaystoneMarks.draw_zone(self, at, e["radius"] * px, ZONE_COLOR, WS.MAP_STONE_LINE)
		elif e["kind"] == LAYER_VEIN_ZONE:
			WaystoneMarks.draw_vein_zone(self, at, e["radius"] * px, ZONE_COLOR, STONE_INK, WS.MAP_STONE_LINE, WS.MAP_VEIN_RADIUS,
				sign_place(e, at, mother))
		elif e["kind"] == LAYER_VEIN:
			WaystoneMarks.draw_vein(self, sign_place(e, at, mother), WS.MAP_VEIN_RADIUS, e["angle"], e["form"], STONE_INK, WS.MAP_STONE_LINE * 0.8,
				STONE_HALO, e["mirror"])
		else:
			_draw_symbol(e["kind"], at, WS.MAP_MOTHER_RADIUS if rank == 1 else WS.MAP_STONE_RADIUS)


## Place du trait de `e` (waystone_layer), rocher noté ou cercle « un filon
## commence par ici » centré en `at`, la Pierre-Mère étant en `mother`.
static func sign_place(e: Dictionary, at: Vector2, mother: Vector2) -> Vector2:
	return beside_mother(at, mother, e.get("angle", PI / 2.0))


## Trait et étoile de la Pierre-Mère, l'un sur l'autre, ne se liraient ni l'un ni
## l'autre : le trait s'écarte jusqu'au bord de son anneau, du même côté (`angle`,
## celui de la veine : à l'opposé, juste sur elle).
static func beside_mother(at: Vector2, mother: Vector2, angle: float) -> Vector2:
	var clear := WS.MAP_MOTHER_RADIUS * MOTHER_RING_SCALE + WS.MAP_VEIN_RADIUS
	if not mother.is_finite() or at.distance_to(mother) >= clear:
		return at
	var out := at - mother if at.distance_to(mother) > 0.5 else -Vector2.from_angle(angle)
	return mother + out.normalized() * clear


## Symbole de la sorte `kind` (waystone_layer, raft_layer) centré en `at`, de rayon
## `r` ; `yaw` : cap d'un radeau, `clear` : on voit la carte au travers.
func _draw_symbol(kind: String, at: Vector2, r: float, yaw := 0.0, clear := false) -> void:
	match kind:
		LAYER_RAFT, LAYER_RAFT_OTHER:
			WaystoneMarks.draw_raft(self, at, r, yaw, kind == LAYER_RAFT_OTHER, STONE_INK, Color(RAFT_COLOR, RAFT_CLEAR if clear else 1.0),
				WS.MAP_STONE_LINE, STONE_HALO)
		LAYER_PASSAGE:
			WaystoneMarks.draw_cup(self, at, r, STONE_INK, UiStyle.PAPER, UiStyle.INK_SOFT, WS.MAP_STONE_LINE * 0.8, STONE_HALO)
		LAYER_ZONE:
			WaystoneMarks.draw_zone(self, at, r, ZONE_COLOR, WS.MAP_STONE_LINE)
		LAYER_VEIN_ZONE:
			WaystoneMarks.draw_vein_zone(self, at, r, ZONE_COLOR, STONE_INK, WS.MAP_STONE_LINE)
		LAYER_VEIN:
			WaystoneMarks.draw_vein(self, at, r * 1.3, 0.0, VeinSites.Form.FORK, STONE_INK, WS.MAP_STONE_LINE * 0.8, STONE_HALO)
		LAYER_STONE, LAYER_STONE_LIT:
			WaystoneMarks.draw_diamond(self, at, r, kind == LAYER_STONE_LIT, STONE_INK, WS.WAYSTONE_LIGHT_COLOR,
				WS.MAP_STONE_LINE, STONE_HALO, STONE_HOLLOW)
		LAYER_MOTHER, LAYER_MOTHER_LIT:
			# Entourée : un repère qui se détache même posé sur le joueur.
			var ring := r * MOTHER_RING_SCALE
			draw_arc(at, ring, 0.0, TAU, 32, STONE_HALO, WS.MAP_STONE_LINE * 3.0, true)
			draw_arc(at, ring, 0.0, TAU, 32, STONE_INK, WS.MAP_STONE_LINE, true)
			WaystoneMarks.draw_star(self, at, r, kind == LAYER_MOTHER_LIT, STONE_INK, WS.MOTHER_LIGHT_COLOR,
				WS.MAP_STONE_LINE, STONE_HALO, STONE_HOLLOW)


## Symbole (ni un cercle, ni un trait) survolé : pinned_hover s'il est sur la carte, sinon
## le plus proche de la souris à WS.MAP_HOVER_DISTANCE px ou moins, une fois
## qu'elle a bougé depuis l'ouverture ; {} sinon.
func hovered_entry(layer: Array[Dictionary]) -> Dictionary:
	var mouse := get_local_mouse_position()
	if pinned_hover.is_empty() and mouse.is_equal_approx(_open_mouse):
		return {}
	var best := {}
	var best_d := WS.MAP_HOVER_DISTANCE
	for e in layer:
		if e["kind"] in [LAYER_ZONE, LAYER_VEIN_ZONE, LAYER_VEIN]:
			continue
		if not pinned_hover.is_empty():
			if e["key"] == pinned_hover:
				return e
			continue
		var d := world_to_screen(e["x"], e["z"]).distance_to(mouse)
		if d <= best_d:
			best_d = d
			best = e
	return best


## Rectangle (écran) occupé par la légende : à droite de la carte, sous le titre,
## s'il y a la place, sinon dans son coin bas droit.
func legend_rect(font: Font, r: Rect2, entries: Array[Dictionary]) -> Rect2:
	var text_w := 0.0
	for e in entries:
		text_w = maxf(text_w, font.get_string_size(e["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x)
	var w := LEGEND_MARGIN * 2.0 + LEGEND_SWATCH + LEGEND_TEXT_GAP + text_w
	var h := LEGEND_MARGIN * 2.0 + LEGEND_SWATCH + LEGEND_LINE * (entries.size() - 1)
	if has_column():
		return Rect2(r.end.x + SIDE_GAP, r.position.y + _title_height(), w, h)
	return Rect2(r.end - Vector2(w, h), Vector2(w, h))


## Ce que prennent le titre et les touches, en haut de la colonne (px).
func _title_height() -> float:
	return UiStyle.title_font().get_height(TITLE_SIZE) + TITLE_STROKE.y + SIDE_LINE * (TITLE.count(" — ") + 0.7)


## En haut de la colonne : le titre et son coup de pinceau, puis une ligne par
## touche.
func _draw_title(r: Rect2) -> void:
	_stroke.visible = has_column()
	if not has_column():
		return
	var lines := KeyLabels.fill(TITLE).split(" — ")
	var title := UiStyle.title_font()
	var at := Vector2(r.end.x + SIDE_GAP + LEGEND_MARGIN, r.position.y + title.get_ascent(TITLE_SIZE))
	draw_string(title, at, lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, UiStyle.INK)
	_stroke.position = at + Vector2(0.0, title.get_descent(TITLE_SIZE))
	at.y += title.get_descent(TITLE_SIZE) + TITLE_STROKE.y
	for i in range(1, lines.size()):
		at.y += SIDE_LINE
		draw_string(UiStyle.font(), at, lines[i].left(1).to_upper() + lines[i].substr(1), HORIZONTAL_ALIGNMENT_LEFT, -1,
			LABEL_FONT_SIZE, UiStyle.INK_SOFT)


## Un texte sur son papier, coin haut gauche en `at`.
func _draw_slip(font: Font, at: Vector2, text: String) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
	draw_style_box(_tooltip_style, Rect2(at, text_size + TOOLTIP_PADDING * 2.0))
	draw_string(font, at + TOOLTIP_PADDING + Vector2(0.0, font.get_ascent(LABEL_FONT_SIZE)), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		LABEL_FONT_SIZE, UiStyle.INK)


## Un nom écrit sur la carte, à l'encre, cerné de papier.
func _draw_label(font: Font, at: Vector2, text: String) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, LABEL_OUTLINE, UiStyle.PAPER)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, UiStyle.INK)


## Flèche dans la direction du regard (yaw 0 = vers -Z, le haut de la carte).
func _draw_player_arrow(at: Vector2, yaw: float) -> void:
	var pts := arrow_points(at, yaw, MARKER_SIZE * PLAYER_ARROW_SCALE)
	# Deux moitiés : creusée, la flèche entière n'est pas convexe.
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2]]), PLAYER_COLOR)
	draw_colored_polygon(PackedVector2Array([pts[0], pts[2], pts[3]]), PLAYER_COLOR)
	draw_polyline(pts + PackedVector2Array([pts[0]]), UiStyle.OUTLINE, 2.0, true)


## Pointe, aile, creux de l'arrière et autre aile de la flèche de longueur `s`.
static func arrow_points(at: Vector2, yaw: float, s: float) -> PackedVector2Array:
	var fwd := Vector2(-sin(yaw), -cos(yaw)) * s
	var side := Vector2(-fwd.y, fwd.x) * PLAYER_ARROW_WING.x
	var back := at - fwd * PLAYER_ARROW_WING.y
	return PackedVector2Array([at + fwd, back + side, at - fwd * PLAYER_ARROW_NOTCH, back - side])
