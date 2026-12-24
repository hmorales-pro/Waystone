class_name MapView
extends Control
## Carte simple du monde (touche M) : le relief vu du dessus, calculé à partir
## de la seed (pas des blocs modifiés), avec les bases (zone et nom), le joueur
## et les autres joueurs. Jalon 9 : les pierres de chemin, d'après la liste
## reçue du serveur (waystone_layer : début d'un filon, zone floue d'une pierre,
## traits des rochers notés, losanges des pierres trouvées, vides ou pleins, étoile de la Pierre-Mère),
## leur nom au survol de la souris, et leur légende. Jalon 10 : le repère
## « Là où tu as perdu connaissance » (empreinte en pointillé, en mémoire
## seulement, effacée quand on y revient : scenes/game.gd). Jalon 11 : les radeaux
## (raft_layer).

const BASE_OWN_COLOR := Color("f2c14e")
const BASE_GUEST_COLOR := Color("7bd389")
const BASE_OTHER_COLOR := Color(1, 1, 1, 0.85)
const PLAYER_COLOR := Color("e63946")
const OTHER_PLAYER_COLOR := Color("4cc9f0")
const DEEP_WATER_COLOR := Color("0b2d5b")
const BACKGROUND_COLOR := Color(0, 0, 0, 0.6)
const MARKER_SIZE := 7.0
## Longueur de la flèche du joueur (fois MARKER_SIZE).
const PLAYER_ARROW_SCALE := 1.9
## Forme de la flèche (fractions de sa longueur devant le joueur) : demi-largeur
## et recul des ailes, creux de l'arrière. Longue et creusée : on voit la pointe.
const PLAYER_ARROW_WING := Vector2(0.52, 0.72)
const PLAYER_ARROW_NOTCH := 0.34
const ZONE_LINE_WIDTH := 2.0
const LABEL_FONT_SIZE := 14
## Légende des biomes, à droite de la carte, hors de l'image (px).
const LEGEND_SWATCH := 12.0
const LEGEND_LINE := 20.0
const LEGEND_MARGIN := 10.0
const LEGEND_TEXT_GAP := 6.0
## Fond de la légende quand elle doit passer sur la carte (écran trop étroit).
const LEGEND_BACKGROUND := Color(0, 0, 0, 0.7)
## Rayon des symboles des pierres dans la légende (part de LEGEND_SWATCH).
const LEGEND_SYMBOL_SCALE := 0.45
## Titre (touches selon le clavier, KeyLabels.fill).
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
const RAFT_COLOR := Color("d9a566")
const STONE_INK := Color("15201f")
const STONE_HALO := Color(1, 1, 1, 0.8)
const STONE_HOLLOW := Color(1, 1, 1, 0.3)
const ZONE_COLOR := Color("fdf6e3")
## Cercle autour de l'étoile de la Pierre-Mère (part de son rayon) : elle se
## dessine par-dessus le joueur et les pseudos (elle est près de l'arrivée,
## là où l'on est au début) et reste reconnaissable.
const MOTHER_RING_SCALE := 1.3
## Nom d'une pierre survolée : écart au symbole, marge intérieure, fond et
## liseré (lisible sur le relief), marge au bord de la carte.
const TOOLTIP_GAP := 6.0
const TOOLTIP_PADDING := Vector2(8.0, 5.0)
const TOOLTIP_BACKGROUND := Color(0.04, 0.06, 0.07, 0.86)
const TOOLTIP_BORDER := Color(1, 1, 1, 0.3)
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

## Chez soi à bord, et taille du radeau sous la flèche du joueur (raft_radius).
const HOME_OWN_TEXT := "Ton chez-soi, sur ton radeau"
const HOME_OTHER_TEXT := "Ton chez-soi, sur le radeau de %s"
const RAFT_ABOARD_SCALE := 2.0

## Repère du dernier évanouissement (jalon 10) : une empreinte de pas en
## pointillé (sole et talon), cerclée de clair pour se détacher du relief.
const FAINT_MARK_TEXT := "Là où tu as perdu connaissance"
const FAINT_MARK_INK := Color("15201f")
const FAINT_MARK_HALO := Color(1, 1, 1, 0.85)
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
var _tooltip_style: StyleBoxFlat
var _task_id := -1
var _image: Image


func _ready() -> void:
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
		_image = null


func _exit_tree() -> void:
	if _task_id != -1:
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_task_id = -1


## Image du relief : un pixel pour WS.MAP_SCALE × WS.MAP_SCALE blocs. Couleur
## du bloc de surface teintée par le biome, ombrée selon la pente ; l'eau fonce
## avec la profondeur. N'utilise que la seed (appelable depuis un thread).
static func build_image(shape: WorldShape) -> Image:
	var n := WS.WORLD_SIZE / WS.MAP_SCALE
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var water: Color = Blocks.get_def(Blocks.WATER)["color"]
	water.a = 1.0
	for z in n:
		var west := shape.surface_height(0, z * WS.MAP_SCALE)
		for x in n:
			var col := shape.column(x * WS.MAP_SCALE, z * WS.MAP_SCALE)
			var h := col.x
			var c: Color
			if h < WS.SEA_LEVEL:
				var depth := clampf(float(WS.SEA_LEVEL - h) / float(WS.SEA_LEVEL - WS.OCEAN_FLOOR), 0.0, 1.0)
				c = water.lerp(DEEP_WATER_COLOR, depth)
			else:
				c = land_color(col.y, col.z)
				c = c.lightened(clampf((h - west) * WS.MAP_RELIEF_SHADING, 0.0, 0.5)) if h >= west \
					else c.darkened(clampf((west - h) * WS.MAP_RELIEF_SHADING, 0.0, 0.5))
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
## radeaux de `shown_rafts` (raft_layer).
static func legend_entries(stones := false, shown_rafts: Array[Dictionary] = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in Biomes.LAND:
		out.append({"color": Biomes.get_map_color(b), "text": Biomes.legend_text(b)})
	if stones:
		out.append_array(LEGEND_STONES)
	for line in LEGEND_RAFTS:
		if shown_rafts.any(func(e: Dictionary) -> bool: return e["kind"] == line["symbol"]):
			out.append(line)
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
## joueur, en `arrow`, dépasse tout autour d'elle.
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
			var id := Waystones.offering_id(s)
			var wants := "%d × %s" % [s.amount, Blocks.get_display_name(id)] if id >= 0 \
				else "une offrande d'une autre version du jeu"
			return "%s — attend %s" % [Waystones.stone_name(s), wants]
	return ""


func _process(_delta: float) -> void:
	if visible:
		_poll_task()
		queue_redraw()


## Rectangle (écran) où la carte est dessinée.
func map_rect() -> Rect2:
	var side := size.y * WS.MAP_SCREEN_FRACTION
	return Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))


## Position d'un point du monde (x, z) sur l'écran.
func world_to_screen(x: float, z: float) -> Vector2:
	var r := map_rect()
	return r.position + Vector2(x, z) / float(WS.WORLD_SIZE) * r.size


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND_COLOR)
	var r := map_rect()
	var font := get_theme_default_font()
	if _texture == null:
		draw_string(font, r.get_center(), "Carte en préparation…", HORIZONTAL_ALIGNMENT_CENTER, -1, LABEL_FONT_SIZE * 2)
		return
	draw_texture_rect(_texture, r, false)
	_draw_label(font, r.position + Vector2(8, LABEL_FONT_SIZE + 6), KeyLabels.fill(TITLE), Color.WHITE)
	var ws := _waystones()
	var here := player != null and is_instance_valid(player)
	var floating: Array[Dictionary] = []
	if here:
		floating = raft_layer(rafts.values().filter(is_instance_valid), player.global_position, player.owns)
	_draw_legend(font, r, ws != null and ws.has_any(), floating)
	if not here:
		return
	var layer := waystone_layer(ws)
	_draw_waystones(layer, 0)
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
		draw_circle(p, MARKER_SIZE * 0.6, color)
		var text: String = base["name"] + (" (réapparition)" if id == home_id else "")
		_draw_label(font, p + Vector2(MARKER_SIZE, -MARKER_SIZE), text, color)
	var home_raft: int = home_raft_getter.call() if home_raft_getter.is_valid() else 0
	for e in floating:
		var at := world_to_screen(e["x"], e["z"])
		var radius := raft_radius(at, world_to_screen(player.global_position.x, player.global_position.z))
		_draw_symbol(e["kind"], at, radius, e["yaw"])
		var text := raft_label(e, home_raft)
		if text != "":
			_draw_label(font, at + Vector2(radius, -MARKER_SIZE), text, BASE_OWN_COLOR)
	for peer_id: int in remote_players:
		var rp := remote_players[peer_id] as RemotePlayer
		if rp != null and is_instance_valid(rp):
			var q := world_to_screen(rp.position.x, rp.position.z)
			draw_circle(q, MARKER_SIZE * 0.7, OTHER_PLAYER_COLOR)
			_draw_label(font, q + Vector2(MARKER_SIZE, MARKER_SIZE), rp.nickname, OTHER_PLAYER_COLOR)
	# La Pierre-Mère par-dessus les pseudos : elle est à quelques blocs de
	# l'arrivée, là où l'on se trouve au début. La flèche passe devant elle (on se
	# cherche d'abord soi-même ; son cercle dépasse), et un rocher noté devant la
	# flèche : on le note debout à côté, elle le cachait.
	_draw_waystones(layer, 1)
	_draw_player_arrow(world_to_screen(player.global_position.x, player.global_position.z), player.rotation.y)
	_draw_waystones(layer, 2)
	# Le repère passe devant elle : on s'évanouit souvent près de l'arrivée, et
	# son étoile cachait l'empreinte et le début du texte.
	if faint_mark is Vector3:
		var fm: Vector3 = faint_mark
		var at := world_to_screen(fm.x, fm.z)
		draw_faint_mark(self, at, FAINT_MARK_SIZE)
		var text_size := font.get_string_size(FAINT_MARK_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
		var box := faint_label_rect(at, text_size, _faint_obstacles(layer), r)
		_draw_label(font, box.position + Vector2(0.0, font.get_ascent(LABEL_FONT_SIZE)), FAINT_MARK_TEXT, Color.WHITE)
	# Nom de la pierre survolée, par-dessus tout le reste, sur un fond, gardé
	# dans le cadre de la carte (retourné à gauche ou vers le haut au bord).
	var hovered := hovered_entry(layer)
	var text := hover_text(hovered, ws)
	if not text.is_empty():
		var at := world_to_screen(hovered["x"], hovered["z"])
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
		var radius := WS.MAP_MOTHER_RADIUS if str(hovered["kind"]).begins_with(LAYER_MOTHER) else WS.MAP_STONE_RADIUS
		var box := tooltip_rect(at, radius, text_size, r)
		if _tooltip_style == null:
			_tooltip_style = StyleBoxFlat.new()
			_tooltip_style.bg_color = TOOLTIP_BACKGROUND
			_tooltip_style.border_color = TOOLTIP_BORDER
			_tooltip_style.set_border_width_all(1)
			_tooltip_style.set_corner_radius_all(4)
		draw_style_box(_tooltip_style, box)
		var baseline := box.position + Vector2(TOOLTIP_PADDING.x,
			TOOLTIP_PADDING.y + font.get_ascent(LABEL_FONT_SIZE))
		draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, Color.WHITE)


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
	var out: Array[Vector3] = [Vector3(at.x, at.y, MARKER_SIZE * PLAYER_ARROW_SCALE)]
	for e in layer:
		if str(e["kind"]).begins_with(LAYER_MOTHER):
			at = world_to_screen(e["x"], e["z"])
			out.append(Vector3(at.x, at.y, WS.MAP_MOTHER_RADIUS * MOTHER_RING_SCALE + WS.MAP_STONE_LINE * 1.5))
	return out


## Cadre (écran) du texte du repère posé en `at`, de taille `text_size` : à
## droite de l'empreinte, sinon à gauche, dessous ou dessus, le premier qui
## tient dans la carte `frame` sans toucher un des `obstacles` (x, y, rayon) ;
## aucun : à droite.
static func faint_label_rect(at: Vector2, text_size: Vector2, obstacles: Array[Vector3], frame: Rect2) -> Rect2:
	var gap := FAINT_MARK_SIZE + FAINT_MARK_TEXT_GAP
	var places := [Vector2(at.x + gap, at.y - text_size.y * 0.5), Vector2(at.x - gap - text_size.x, at.y - text_size.y * 0.5),
		Vector2(at.x - text_size.x * 0.5, at.y + gap), Vector2(at.x - text_size.x * 0.5, at.y - gap - text_size.y)]
	for pos: Vector2 in places:
		var box := Rect2(pos, text_size)
		if frame.encloses(box) and obstacles.all(func(o: Vector3) -> bool:
				var c := Vector2(o.x, o.y)
				return c.distance_to(c.clamp(box.position, box.end)) >= o.z):
			return box
	return Rect2(places[0], text_size)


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


## Légende biome → ressource, puis les symboles des pierres (`stones`).
## Elle se place dans la marge à droite de la carte pour ne cacher ni la
## terre ni les repères ; si l'écran est trop étroit, elle passe en bas à
## droite de la carte, sur un fond opaque.
func _draw_legend(font: Font, r: Rect2, stones: bool, floating: Array[Dictionary]) -> void:
	var entries := legend_entries(stones, floating)
	var box := legend_rect(font, r, entries)
	if box.intersects(r):
		draw_rect(box, LEGEND_BACKGROUND)
	var y := box.position.y + LEGEND_MARGIN + LEGEND_SWATCH
	for e in entries:
		var at := Vector2(box.position.x + LEGEND_MARGIN, y)
		var sw := Rect2(at - Vector2(0, LEGEND_SWATCH), Vector2(LEGEND_SWATCH, LEGEND_SWATCH))
		if e.has("symbol"):
			# L'étoile de la Mère et son cercle tiennent dans la case.
			var symbol_scale := LEGEND_SYMBOL_SCALE
			if str(e["symbol"]).begins_with(LAYER_MOTHER):
				symbol_scale /= MOTHER_RING_SCALE
			_draw_symbol(e["symbol"], sw.get_center(), LEGEND_SWATCH * symbol_scale)
		elif e.has("color"):
			draw_rect(sw, e["color"])
			draw_rect(sw, Color.BLACK, false, 1.0)
		_draw_label(font, at + Vector2(LEGEND_SWATCH + LEGEND_TEXT_GAP, 0), e["text"], Color.WHITE)
		y += LEGEND_LINE


## Pierres reçues (celles du joueur local : Player.waystones), null sans.
func _waystones() -> Waystones:
	return player.waystones if player != null and is_instance_valid(player) else null


## Rang où se dessine un symbole (waystone_layer) : 0, les zones et les losanges,
## sous les bases et les joueurs ; 1, l'étoile de la Pierre-Mère, sous la flèche du
## joueur ; 2, les rochers notés, par-dessus tout cela.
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
## `r` ; `yaw` : cap d'un radeau.
func _draw_symbol(kind: String, at: Vector2, r: float, yaw := 0.0) -> void:
	match kind:
		LAYER_RAFT, LAYER_RAFT_OTHER:
			WaystoneMarks.draw_raft(self, at, r, yaw, kind == LAYER_RAFT_OTHER, STONE_INK, RAFT_COLOR, WS.MAP_STONE_LINE, STONE_HALO)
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


## Rectangle (écran) occupé par la légende : collé au bas de la carte, à sa
## droite s'il y a la place, sinon dans son coin bas droit.
func legend_rect(font: Font, r: Rect2, entries: Array[Dictionary]) -> Rect2:
	var text_w := 0.0
	for e in entries:
		text_w = maxf(text_w, font.get_string_size(e["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x)
	var w := LEGEND_MARGIN * 2.0 + LEGEND_SWATCH + LEGEND_TEXT_GAP + text_w
	var h := LEGEND_MARGIN * 2.0 + LEGEND_SWATCH + LEGEND_LINE * (entries.size() - 1)
	var x := r.end.x + LEGEND_MARGIN
	if x + w > size.x:
		x = r.end.x - w
	return Rect2(x, r.end.y - h, w, h)


func _draw_label(font: Font, at: Vector2, text: String, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, 4, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, color)


## Flèche dans la direction du regard (yaw 0 = vers -Z, le haut de la carte).
func _draw_player_arrow(at: Vector2, yaw: float) -> void:
	var pts := arrow_points(at, yaw, MARKER_SIZE * PLAYER_ARROW_SCALE)
	# Deux moitiés : creusée, la flèche entière n'est pas convexe.
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2]]), PLAYER_COLOR)
	draw_colored_polygon(PackedVector2Array([pts[0], pts[2], pts[3]]), PLAYER_COLOR)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color.BLACK, 1.5)


## Pointe, aile, creux de l'arrière et autre aile de la flèche de longueur `s`.
static func arrow_points(at: Vector2, yaw: float, s: float) -> PackedVector2Array:
	var fwd := Vector2(-sin(yaw), -cos(yaw)) * s
	var side := Vector2(-fwd.y, fwd.x) * PLAYER_ARROW_WING.x
	var back := at - fwd * PLAYER_ARROW_WING.y
	return PackedVector2Array([at + fwd, back + side, at - fwd * PLAYER_ARROW_NOTCH, back - side])
