class_name RegionSketch
extends Control
## Un petit paysage à l'aquarelle, tracé par le code : une contrée dans le carnet de
## route, le rivage où l'on arrive pendant que le pays se prépare (ArrivalVeil).
## Mesures en parts du dessin : x de gauche à droite, y de haut en bas ; la taille
## d'un arbre ou d'une herbe, en parts de sa hauteur.

## Le rivage de l'arrivée : le seul paysage qui n'est pas une contrée.
const ARRIVAL := "arrival"
const COLUMNS := 56 # tranches d'un horizon

# La palette de l'aventure peinte.
const SKY := Color("a9cdd2")
const SKY_GOLD := Color("f3cf8e")
const SKY_MIST := Color("c5d3bf")
const SUN := Color("f6bf5b")
const CLOUD := Color("fffaf0")
const FAR := Color("9bb3b8")
const HILL := Color("8fa974")
const MEADOW := Color("a9b45c")
const GRASS := Color("7f9a45")
const FOREST := Color("55753f")
const LEAF := Color("6f8f3f")
const LEAF_LIGHT := Color("a3b356")
const TRUNK := Color("7a5636")
const SAND := Color("ecd19a")
const SAND_WET := Color("d2ae77")
const SEA := Color("6fb1b3")
const SEA_DEEP := Color("3f7d92")
const FOAM := Color("fdf8ea")
const ROCK := Color("a08f88")
const ROCK_FAR := Color("b9afae")
const ROCK_DARK := Color("7b6a68")
const COAL := Color("41373a")
const SNOW := Color("fbfaf4")
const CLAY := Color("a79a90")
const POND := Color("7fa394")
const GLOW := Color("bfe3a0")
const FLOWERS: Array[Color] = [Color("d9774f"), Color("f1d06a"), Color("f6ead2")]

## Clé de la contrée (Journal.REGION_…, contrées de carnet.json), ou ARRIVAL.
var region := ARRIVAL:
	set(v):
		region = v
		_wash.queue_redraw()
		_ink.queue_redraw()
## Part déjà peinte (0 à 1), de gauche à droite ; l'encre, elle, est là tout de suite.
var drawn := 1.0:
	set(v):
		drawn = v
		(_wash.material as ShaderMaterial).set_shader_parameter("drawn", v)
var _wash: Control
var _ink: Control


static func create(key: String, dimensions: Vector2) -> RegionSketch:
	var s := RegionSketch.new()
	s.region = key
	s.custom_minimum_size = dimensions
	return s


## Vrai si ce paysage est dessiné ; une contrée d'un pack garde sa tache de couleur.
static func has(key: String) -> bool:
	return key == ARRIVAL or key in ["waystone:forest", "waystone:plains", "waystone:marsh", "waystone:mountains", "waystone:beach",
		Journal.REGION_ISLETS, Journal.REGION_OPEN_SEA, Journal.REGION_PEAKS]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wash = _layer(0.0)
	_ink = _layer(1.0)
	_wash.draw.connect(_paint)
	_ink.draw.connect(_draw_ink)


func _layer(bare: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://client/region_sketch.gdshader")
	m.set_shader_parameter("bare", bare)
	c.material = m
	c.draw.connect(func() -> void: m.set_shader_parameter("sheet", c.size.max(Vector2.ONE)))
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


## Une touche d'aquarelle de rayon `r` sur `canvas` : la légende de la carte, une
## contrée dans une liste.
static func blot(canvas: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	var edge := PackedVector2Array()
	for i in 13:
		var a := TAU * (i % 12) / 12.0
		edge.append(at + Vector2.from_angle(a) * r * (1.0 + 0.10 * sin(a * 3.0 + color.h * 20.0) + 0.06 * sin(a * 5.0 + color.s * 20.0)))
	canvas.draw_colored_polygon(edge.slice(0, 12), color)
	canvas.draw_polyline(edge, color.darkened(0.25), 1.3, true)


# --- Les paysages ----------------------------------------------------------------------

func _paint() -> void:
	match region:
		"waystone:forest":
			_sky(SKY_MIST, SKY_GOLD.lerp(CLOUD, 0.4), 0.75)
			_ridge(0.42, 0.10, 1.4, 0.7, FAR.lerp(FOREST, 0.35), 0.8)
			_ridge(0.55, 0.08, 2.1, 2.0, HILL.lerp(FOREST, 0.4), 0.9)
			for i in 9:
				_tree(Vector2(0.05 + i * 0.115, 0.70 + 0.03 * sin(i * 2.1)), 0.34 + 0.05 * sin(i * 3.7), FOREST.lerp(HILL, 0.35))
			_ridge(0.74, 0.03, 1.7, 1.0, GRASS, 1.0)
			for t: Array in [[0.14, 0.93, 0.80], [0.80, 0.95, 0.86], [0.47, 0.88, 0.62]]:
				_tree(Vector2(t[0], t[1]), t[2], FOREST)
			for i in 3: # la lumière qui tombe
				var x := 0.28 + i * 0.13
				_fill([Vector2(x + 0.10, 0.02), Vector2(x + 0.14, 0.02), Vector2(x + 0.04, 0.88), Vector2(x - 0.05, 0.88)], Color(CLOUD, 0.20))
			_meadow_tufts(0.90, 14, LEAF_LIGHT)
		"waystone:plains":
			_sky(SKY, SKY_GOLD, 0.8)
			_sun(Vector2(0.72, 0.27), 0.085)
			_cloud(Vector2(0.26, 0.22), 0.13)
			_cloud(Vector2(0.52, 0.14), 0.08)
			_ridge(0.50, 0.07, 1.2, 0.4, FAR, 0.8)
			_ridge(0.60, 0.05, 1.5, 2.4, HILL, 0.9)
			_tree(Vector2(0.18, 0.67), 0.22, LEAF)
			_tree(Vector2(0.235, 0.68), 0.17, LEAF)
			_ridge(0.67, 0.05, 1.1, 1.2, MEADOW, 1.0)
			_blob(Vector2(0.60, 0.80), Vector2(0.24, 0.045), CLAY)
			_ridge(0.84, 0.03, 1.6, 0.2, GRASS, 1.0)
			_meadow_tufts(0.86, 22, GRASS.darkened(0.2))
			_flowers(0.90, 12)
		"waystone:marsh":
			_sky(SKY_MIST, SKY_GOLD.lerp(SKY_MIST, 0.5), 0.8)
			_blob(Vector2(0.66, 0.24), Vector2(0.08, 0.08), Color(CLOUD, 0.75))
			_cloud(Vector2(0.34, 0.24), 0.13)
			_ridge(0.48, 0.05, 1.8, 0.3, FAR.lerp(HILL, 0.3), 0.7)
			for i in 6:
				_tree(Vector2(0.08 + i * 0.17, 0.58), 0.20 + 0.05 * sin(i * 2.9), HILL.lerp(FOREST, 0.4))
			_ridge(0.57, 0.02, 2.0, 1.0, HILL.lerp(POND, 0.3), 0.7)
			_ridge(0.63, 0.0, 1.0, 0.0, POND, 1.0)
			for i in 7: # reflets
				_blob(Vector2(0.10 + i * 0.13, 0.70 + 0.05 * sin(i * 2.3)), Vector2(0.09, 0.010), Color(CLOUD, 0.5))
			_blob(Vector2(0.22, 0.88), Vector2(0.24, 0.10), GRASS)
			_blob(Vector2(0.78, 0.84), Vector2(0.28, 0.09), GRASS)
			for i in 9: # la mousse qui luit
				var at := Vector2(0.09 + fposmod(i * 0.31, 0.86), 0.80 + 0.07 * sin(i * 4.1))
				_blob(at, Vector2(0.075, 0.075), Color(GLOW, 0.30))
				_blob(at, Vector2(0.022, 0.022), GLOW)
			_reeds(0.16, 0.92, 9)
			_reeds(0.84, 0.90, 10)
		"waystone:mountains":
			_sky(SKY, SKY_GOLD.lerp(CLOUD, 0.5), 0.8)
			_peaks(0.70, 0.42, [0.18, 0.46, 0.78], ROCK_FAR, 0.0)
			_peaks(0.92, 0.66, [0.30, 0.64, 0.95], ROCK, 0.0)
			for v: Array in [[0.29, 0.50], [0.63, 0.56], [0.545, 0.68]]: # les veines noires
				for k in 6:
					_blob(Vector2(v[0] + k * 0.011, v[1] + k * 0.024 + 0.006 * sin(k * 2.4)), Vector2(0.030, 0.011), COAL)
			_ridge(0.80, 0.05, 1.3, 2.0, HILL, 1.0)
			for i in 6:
				_tree(Vector2(0.10 + i * 0.05, 0.90 - i * 0.008), 0.15, FOREST)
			_ridge(0.93, 0.02, 1.5, 0.6, GRASS, 1.0)
		Journal.REGION_PEAKS:
			_sky(SKY.lerp(SEA, 0.2), CLOUD, 0.85)
			_peaks(0.70, 0.30, [0.10, 0.40, 0.88], ROCK_FAR.lerp(FAR, 0.4), 0.45)
			_cloud(Vector2(0.24, 0.60), 0.16)
			_peaks(0.96, 0.78, [0.60], ROCK, 0.42)
			_peaks(1.02, 0.42, [0.20, 0.98], ROCK_DARK.lerp(ROCK, 0.5), 0.6)
			_cloud(Vector2(0.80, 0.72), 0.14)
			for i in 16: # la neige qui tombe
				_blob(Vector2(fposmod(i * 0.283, 0.94) + 0.03, fposmod(i * 0.417, 0.8) + 0.06), Vector2(0.010, 0.010), SNOW)
		"waystone:beach":
			_sky(SKY, SKY_GOLD, 0.7)
			_cloud(Vector2(0.60, 0.17), 0.12)
			_water(0.44)
			_ridge(0.45, 0.22, 0.9, 0.7, HILL, 0.60, 0.40)
			_shore()
			_raft(Vector2(0.70, 0.60), 0.20)
			_tree(Vector2(0.10, 0.62), 0.40, LEAF)
			_tree(Vector2(0.21, 0.66), 0.32, LEAF)
			_meadow_tufts(0.72, 7, GRASS, 0.24)
		Journal.REGION_ISLETS:
			_sky(SKY, SKY_GOLD, 0.7)
			_sun(Vector2(0.24, 0.30), 0.07)
			_cloud(Vector2(0.74, 0.18), 0.12)
			_water(0.50)
			_blob(Vector2(0.88, 0.52), Vector2(0.10, 0.03), HILL.lerp(FAR, 0.4))
			_blob(Vector2(0.52, 0.76), Vector2(0.62, 0.11), Color(FOAM, 0.8))
			_blob(Vector2(0.52, 0.74), Vector2(0.55, 0.09), SAND)
			_blob(Vector2(0.50, 0.70), Vector2(0.34, 0.06), GRASS)
			_tree(Vector2(0.45, 0.71), 0.46, LEAF)
			_tree(Vector2(0.57, 0.71), 0.36, LEAF)
			_raft(Vector2(0.84, 0.84), 0.17)
		Journal.REGION_OPEN_SEA:
			_sky(SKY, SKY_GOLD, 0.7)
			_sun(Vector2(0.66, 0.40), 0.09)
			_cloud(Vector2(0.30, 0.20), 0.13)
			_water(0.48)
			for i in 4:
				_blob(Vector2(0.66, 0.53 + i * 0.045), Vector2(0.13 - i * 0.02, 0.008), Color(SUN, 0.8))
			_raft(Vector2(0.36, 0.72), 0.27)
		_:
			_sky(SKY, SKY_GOLD, 0.72)
			_sun(Vector2(0.76, 0.28), 0.075)
			_cloud(Vector2(0.40, 0.15), 0.12)
			_cloud(Vector2(0.62, 0.23), 0.07)
			_water(0.46)
			_ridge(0.42, 0.22, 0.8, 0.3, FAR.lerp(HILL, 0.25), 0.52, 0.62)
			_ridge(0.49, 0.26, 0.9, 0.7, HILL, 0.62, 0.42)
			_stone(Vector2(0.155, 0.39), 0.27)
			_shore()
			_tree(Vector2(0.045, 0.60), 0.34, LEAF)
			_tree(Vector2(0.27, 0.60), 0.26, LEAF)
			_tree(Vector2(0.33, 0.62), 0.20, LEAF)
			_raft(Vector2(0.66, 0.61), 0.19)
			_meadow_tufts(0.72, 7, GRASS, 0.24)


## L'encre : quelques traits de plume par-dessus la couleur, là avant elle.
func _draw_ink() -> void:
	match region:
		"waystone:forest":
			pass
		"waystone:plains":
			_line(0.60, 0.05, 1.5, 2.4)
			_line(0.67, 0.05, 1.1, 1.2)
			_birds(Vector2(0.40, 0.33))
		"waystone:marsh":
			_line(0.63, 0.002, 1.0, 0.0)
		"waystone:mountains":
			_peak_line(0.92, 0.66, [0.30, 0.64, 0.95])
			_birds(Vector2(0.48, 0.16))
		Journal.REGION_PEAKS:
			_peak_line(0.96, 0.78, [0.60])
		"waystone:beach", ARRIVAL:
			_line(0.46 if region == ARRIVAL else 0.44, 0.0, 1.0, 0.0, 0.45)
			_shore_line()
			_birds(Vector2(0.54, 0.30))
		_:
			_line(0.50 if region == Journal.REGION_ISLETS else 0.48, 0.0, 1.0, 0.0)
			_birds(Vector2(0.50, 0.27))


# --- Les touches -----------------------------------------------------------------------

func _p(at: Vector2) -> Vector2:
	return at * size


func _h(part: float) -> float:
	return part * size.y


## Une bande d'un bord à l'autre entre `top` et `foot` (parts, par tranche), de la
## couleur `a` en haut à `b` en bas.
func _band(top: Callable, foot: Callable, a: Color, b: Color, right := 1.0) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in COLUMNS + 1:
		var x := right * i / COLUMNS
		points.append(_p(Vector2(x, top.call(x))))
		points.append(_p(Vector2(x, foot.call(x))))
		colors.append(a)
		colors.append(b)
		if i > 0:
			var k := i * 2
			indices.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	RenderingServer.canvas_item_add_triangle_array(_wash.get_canvas_item(), indices, points, colors)


func _sky(high: Color, low: Color, foot: float) -> void:
	_band(func(_x: float) -> float: return 0.0, func(_x: float) -> float: return foot, Color(high, 0.85), Color(low, 0.55))


## Hauteur d'une ligne de collines en `x`.
static func _wave(x: float, base: float, amp: float, turns: float, phase: float) -> float:
	return base - amp * (0.62 * sin(TAU * turns * x + phase) + 0.26 * sin(TAU * turns * 2.3 * x + phase * 2.0) + 0.12 * sin(TAU * turns * 5.1 * x + phase))


## Des collines, le pigment amassé en haut ; `right` moins de 1 : elles descendent
## dans l'eau avant ce bord.
func _ridge(base: float, amp: float, turns: float, phase: float, color: Color, foot: float, right := 1.0) -> void:
	var top := func(x: float) -> float:
		var y := _wave(x, base, amp, turns, phase)
		return lerpf(y, foot, smoothstep(0.45, 1.0, x / right)) if right < 1.0 else y
	_band(top, func(x: float) -> float: return maxf(foot, top.call(x)), color.darkened(0.06), color.lightened(0.22), right)


static func _peak(x: float, base: float, height: float, tips: Array) -> float:
	var y := base
	for i in tips.size():
		var d := absf(x - float(tips[i])) * (2.5 + 0.5 * (i % 2)) # pente
		var rough := 0.035 * sin(x * 61.0 + i) + 0.02 * sin(x * 127.0)
		y = minf(y, base - height * (1.0 - 0.14 * (i % 3)) * maxf(0.0, 1.0 - d + rough * minf(d * 6.0, 1.0)))
	return y


## Des sommets de `height` au-dessus de `base` ; `snow` : part de neige, du haut.
func _peaks(base: float, height: float, tips: Array, color: Color, snow: float) -> void:
	var top := func(x: float) -> float: return _peak(x, base, height, tips)
	_band(top, func(_x: float) -> float: return base, color.darkened(0.08), color.lightened(0.25))
	if snow > 0.0:
		var line := base - height * (1.0 - snow)
		_band(top, func(x: float) -> float: return maxf(top.call(x), minf(line + 0.05 * sin(x * 70.0) + 0.03 * sin(x * 33.0), base)), SNOW, SNOW.darkened(0.05))


func _water(level: float) -> void:
	_band(func(_x: float) -> float: return level, func(_x: float) -> float: return 1.0, SEA_DEEP.lerp(SEA, 0.35), SEA.lightened(0.15))
	for i in 11:
		var y := level + 0.05 + 0.045 * i
		_blob(Vector2(0.10 + fposmod(i * 0.37, 0.84), y), Vector2(0.10 + 0.05 * sin(i * 1.7), 0.007), Color(FOAM, 0.55))


## La grève où l'on arrive : l'écume, le sable mouillé, le sable.
static func _beach(x: float) -> float:
	return 0.60 + 0.30 * smoothstep(0.18, 0.98, x) + 0.018 * sin(x * 17.0)


func _shore() -> void:
	var foot := func(_x: float) -> float: return 1.0
	_band(func(x: float) -> float: return _beach(x) - 0.022, foot, FOAM, FOAM)
	_band(_beach, foot, SAND_WET, SAND)
	_band(func(x: float) -> float: return _beach(x) + 0.045, foot, SAND, SAND.lightened(0.2))
	_band(func(x: float) -> float: return lerpf(0.66, 1.0, smoothstep(0.10, 0.46, x)), foot, GRASS, LEAF_LIGHT)


## Une tache aux bords irréguliers, plus claire au milieu ; rayons en parts de la hauteur.
func _blob(at: Vector2, radii: Vector2, color: Color) -> void:
	var c := _p(at)
	var points := PackedVector2Array([c])
	var colors := PackedColorArray([Color(color.lightened(0.12), color.a)])
	var indices := PackedInt32Array()
	for i in 18:
		var a := TAU * i / 18.0
		var r := 1.0 + 0.09 * sin(a * 3.0 + at.x * 40.0) + 0.06 * sin(a * 5.0 + at.y * 50.0)
		points.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y) * size.y * r)
		colors.append(Color(color.darkened(0.07), color.a))
		indices.append_array([0, i + 1, (i + 1) % 18 + 1])
	RenderingServer.canvas_item_add_triangle_array(_wash.get_canvas_item(), indices, points, colors)


func _fill(points: Array, color: Color) -> void:
	var shape := PackedVector2Array()
	for p: Vector2 in points:
		shape.append(_p(p))
	_wash.draw_colored_polygon(shape, color)


func _sun(at: Vector2, r: float) -> void:
	_blob(at, Vector2(r, r) * 2.1, Color(SUN, 0.16))
	_blob(at, Vector2(r, r) * 1.5, Color(SUN, 0.24))
	_blob(at, Vector2(r, r), SUN)


func _cloud(at: Vector2, r: float) -> void:
	var step := size.y / size.x # x compté comme y
	for part: Array in [[-1.1, 0.10, 0.62], [0.0, -0.08, 0.85], [1.05, 0.08, 0.66], [0.1, 0.22, 1.1]]:
		_blob(at + Vector2(part[0] * r * step, part[1] * r), Vector2(r * part[2], r * 0.34), Color(CLOUD, 0.62))


## Un arbre feuillu, son pied en `foot`, haut de `tall`.
func _tree(foot: Vector2, tall: float, color: Color) -> void:
	var step := size.y / size.x
	var half := tall * 0.045
	_fill([foot + Vector2(-half * 1.5 * step, 0.0), foot + Vector2(-half * 0.7 * step, -tall * 0.6), foot + Vector2(half * 0.7 * step, -tall * 0.6),
		foot + Vector2(half * 1.5 * step, 0.0)], TRUNK)
	for part: Array in [[-0.20, 0.56, 0.21, -0.12], [0.20, 0.58, 0.20, -0.10], [0.0, 0.70, 0.27, 0.0], [-0.10, 0.80, 0.18, 0.13], [0.10, 0.84, 0.13, 0.22]]:
		var tone: float = part[3]
		_blob(foot + Vector2(part[0] * tall * step, -part[1] * tall), Vector2(part[2], part[2] * 0.82) * tall,
			color.darkened(-tone) if tone < 0.0 else color.lerp(LEAF_LIGHT, tone * 2.0))


## Des brins d'herbe le long de `y`, de la gauche à `right`.
func _meadow_tufts(y: float, count: int, color: Color, right := 0.96) -> void:
	for i in count:
		var root := Vector2(0.03 + fposmod(i * 0.6180, 1.0) * (right - 0.03), y + 0.05 * sin(i * 2.7))
		for k in 3:
			var tip := root + Vector2((k - 1) * 0.008 + 0.003 * sin(i * 1.3), -0.045 - 0.015 * sin(i * 3.1 + k))
			_wash.draw_line(_p(root), _p(tip), color, maxf(_h(0.007), 1.0), true)


func _flowers(y: float, count: int) -> void:
	for i in count:
		_blob(Vector2(0.05 + fposmod(i * 0.381, 0.9), y - 0.04 + 0.05 * sin(i * 4.7)), Vector2(0.013, 0.013), FLOWERS[i % FLOWERS.size()])


func _reeds(x: float, y: float, count: int) -> void:
	for i in count:
		var root := Vector2(x + (i - count / 2.0) * 0.016, y + 0.02 * sin(i * 2.0))
		var tip := root + Vector2(0.010 * sin(i * 1.9), -0.26 - 0.09 * sin(i * 2.6))
		_wash.draw_line(_p(root), _p(tip), GRASS.darkened(0.15), maxf(_h(0.009), 1.0), true)
		if i % 2 == 0:
			_blob(tip + Vector2(0.0, 0.02), Vector2(0.011, 0.040), TRUNK)


## Un radeau de rondins vu de côté et sa lanterne, large de `wide`.
func _raft(at: Vector2, wide: float) -> void:
	var step := size.y / size.x
	_blob(at + Vector2(0.0, wide * 0.10), Vector2(wide * 0.62, wide * 0.055), Color(SEA_DEEP, 0.45))
	var logs := 5
	for i in logs:
		_blob(at + Vector2((i - (logs - 1) / 2.0) * wide * 0.2 * step, wide * 0.04), Vector2(wide * 0.12, wide * 0.085), TRUNK.lerp(SAND, 0.12 * (i % 2)))
	_fill([at + Vector2(-wide * 0.55 * step, -wide * 0.07), at + Vector2(wide * 0.55 * step, -wide * 0.07),
		at + Vector2(wide * 0.52 * step, wide * 0.01), at + Vector2(-wide * 0.52 * step, wide * 0.01)], TRUNK.lerp(SAND, 0.45))
	_wash.draw_line(_p(at + Vector2(wide * 0.38 * step, -wide * 0.05)), _p(at + Vector2(wide * 0.38 * step, -wide * 0.62)), TRUNK, maxf(_h(wide * 0.05), 1.0), true)
	_blob(at + Vector2(wide * 0.38 * step, -wide * 0.62), Vector2(wide * 0.26, wide * 0.26), Color(SUN, 0.3))
	_blob(at + Vector2(wide * 0.38 * step, -wide * 0.62), Vector2(wide * 0.09, wide * 0.11), SUN)


## La pierre levée des feuilles de papier (UiPaper), son pied en `foot`.
func _stone(foot: Vector2, tall: float) -> void:
	var step := size.y / size.x
	var shape := []
	for p in UiPaper.STONE:
		shape.append(foot + Vector2((p.x - 0.41) * tall * step, -p.y * tall))
	_fill(shape, ROCK_DARK.lerp(ROCK, 0.4))
	for part: Array in [[2.6, Color(SUN, 0.3)], [1.0, SKY_GOLD]]: # rallumée
		_blob(foot + Vector2((UiPaper.EYE.x - 0.41) * tall * step, -UiPaper.EYE.y * tall), Vector2.ONE * UiPaper.EYE_RADIUS * tall * part[0], part[1])


# --- La plume --------------------------------------------------------------------------

func _stroke(y: Callable, right := 1.0) -> void:
	var line := PackedVector2Array()
	for i in COLUMNS + 1:
		line.append(_p(Vector2(right * i / COLUMNS, y.call(right * i / COLUMNS))))
	_ink.draw_polyline(line, Color(UiStyle.INK, 0.5), 1.3, true)


## Le trait des collines de `_ridge` ; `from` : seulement à droite de ce point.
func _line(base: float, amp: float, turns: float, phase: float, from := 0.0) -> void:
	var line := PackedVector2Array()
	for i in COLUMNS + 1:
		var x := lerpf(from, 1.0, float(i) / COLUMNS)
		line.append(_p(Vector2(x, _wave(x, base, amp, turns, phase))))
	_ink.draw_polyline(line, Color(UiStyle.INK, 0.5), 1.3, true)


func _peak_line(base: float, height: float, tips: Array) -> void:
	_stroke(func(x: float) -> float: return _peak(x, base, height, tips))


func _shore_line() -> void:
	_stroke(func(x: float) -> float: return _beach(x))


func _birds(at: Vector2) -> void:
	for b: Vector3 in [Vector3(0.0, 0.0, 1.0), Vector3(0.05, -0.05, 0.75), Vector3(-0.045, -0.035, 0.6)]:
		var c := _p(at + Vector2(b.x, b.y))
		var w := _h(0.035) * b.z
		_ink.draw_polyline(PackedVector2Array([c + Vector2(-w, -w * 0.45), c + Vector2(-w * 0.45, -w * 0.55), c, c + Vector2(w * 0.45, -w * 0.55), c + Vector2(w, -w * 0.4)]),
			Color(UiStyle.INK, 0.65), 1.3, true)
