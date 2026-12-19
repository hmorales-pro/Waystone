class_name MapView
extends Control
## Carte simple du monde (touche M) : le relief vu du dessus, calculé à partir
## de la seed (pas des blocs modifiés), avec les bases (zone et nom), le joueur
## et les autres joueurs.

const BASE_OWN_COLOR := Color("f2c14e")
const BASE_GUEST_COLOR := Color("7bd389")
const BASE_OTHER_COLOR := Color(1, 1, 1, 0.85)
const PLAYER_COLOR := Color("e63946")
const OTHER_PLAYER_COLOR := Color("4cc9f0")
const DEEP_WATER_COLOR := Color("0b2d5b")
const BACKGROUND_COLOR := Color(0, 0, 0, 0.6)
const MARKER_SIZE := 7.0
const ZONE_LINE_WIDTH := 2.0
const LABEL_FONT_SIZE := 14
## Légende des biomes, à droite de la carte, hors de l'image (px).
const LEGEND_SWATCH := 12.0
const LEGEND_LINE := 20.0
const LEGEND_MARGIN := 10.0
const LEGEND_TEXT_GAP := 6.0
## Fond de la légende quand elle doit passer sur la carte (écran trop étroit).
const LEGEND_BACKGROUND := Color(0, 0, 0, 0.7)

var player: Player
## Autres joueurs affichés (peer_id -> RemotePlayer), même dictionnaire que la partie.
var remote_players: Dictionary = {}
## Base de réapparition (pour la signaler sur la carte).
var home_base_getter: Callable

var _texture: ImageTexture
var _task_id := -1
var _image: Image


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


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


## Entrées de la légende : [{color, text}], un par biome terrestre.
static func legend_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in Biomes.LAND:
		out.append({"color": Biomes.get_map_color(b), "text": Biomes.legend_text(b)})
	return out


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
	_draw_label(font, r.position + Vector2(8, LABEL_FONT_SIZE + 6),
		"Carte du monde — M ou Échap pour fermer — H : retourner à sa base", Color.WHITE)
	_draw_legend(font, r)
	if player == null or not is_instance_valid(player):
		return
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
	for peer_id: int in remote_players:
		var rp := remote_players[peer_id] as RemotePlayer
		if rp != null and is_instance_valid(rp):
			var q := world_to_screen(rp.position.x, rp.position.z)
			draw_circle(q, MARKER_SIZE * 0.7, OTHER_PLAYER_COLOR)
			_draw_label(font, q + Vector2(MARKER_SIZE, MARKER_SIZE), rp.nickname, OTHER_PLAYER_COLOR)
	_draw_player_arrow(world_to_screen(player.global_position.x, player.global_position.z), player.rotation.y)


## Légende biome → ressource. Elle se place dans la marge à droite de la
## carte pour ne cacher ni la terre ni les repères ; si l'écran est trop
## étroit, elle passe en bas à droite de la carte, sur un fond opaque.
func _draw_legend(font: Font, r: Rect2) -> void:
	var entries := legend_entries()
	var box := legend_rect(font, r, entries)
	if box.intersects(r):
		draw_rect(box, LEGEND_BACKGROUND)
	var y := box.position.y + LEGEND_MARGIN + LEGEND_SWATCH
	for e in entries:
		var at := Vector2(box.position.x + LEGEND_MARGIN, y)
		var sw := Rect2(at - Vector2(0, LEGEND_SWATCH), Vector2(LEGEND_SWATCH, LEGEND_SWATCH))
		draw_rect(sw, e["color"])
		draw_rect(sw, Color.BLACK, false, 1.0)
		_draw_label(font, at + Vector2(LEGEND_SWATCH + LEGEND_TEXT_GAP, 0), e["text"], Color.WHITE)
		y += LEGEND_LINE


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
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-fwd.y, fwd.x)
	var s := MARKER_SIZE * 1.6
	var pts := PackedVector2Array([at + fwd * s, at - fwd * s * 0.6 + side * s * 0.7, at - fwd * s * 0.6 - side * s * 0.7])
	draw_colored_polygon(pts, PLAYER_COLOR)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color.BLACK, 1.5)
