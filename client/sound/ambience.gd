class_name Ambience
extends Node
## L'air du pays : vent, feuillage, mer, nuit, dessous de l'eau, feux et radeaux, et de
## temps en temps un oiseau, une goutte, un caillou. Tout se lit dans ce que l'image
## montre déjà (contrée, vent, heure). Aucun de ces bruits n'est celui d'une bête du jeu :
## on ne la chercherait pour rien.

const LOOK_EVERY := 0.4
## Contrée -> [feuilles, herbe, vent, large, insectes].
const AIR := {
	"plains": [0.22, 1.0, 0.2, 0.0, 0.9], "forest": [1.0, 0.35, 0.12, 0.0, 0.75], "marsh": [0.3, 0.75, 0.12, 0.0, 1.0],
	"mountains": [0.15, 0.4, 0.75, 0.0, 0.25], "peaks": [0.0, 0.0, 1.0, 0.0, 0.0], "beach": [0.1, 0.35, 0.35, 0.25, 0.35],
	"islets": [0.1, 0.35, 0.45, 0.5, 0.2], "open_sea": [0.0, 0.0, 0.5, 1.0, 0.0], "": [0.0, 0.0, 0.4, 0.7, 0.0]}
const BEDS: Array[String] = ["leaves", "grass", "wind", "sea", "night"]
const RAYS := 16
const RAYS_PER_FRAME := 1
const RAY_STEPS: Array[float] = [2.0, 4.0, 7.0, 11.0, 16.0, 22.0, 30.0, 40.0]
## Sons de passage : [clé, contrées, quand (jour, nuit, dessous), poids].
const VISITS := [
	["air.bird_a", ["plains", "forest", "marsh", "mountains", "beach"], "day", 3.0], ["air.bird_b", ["plains", "forest", "beach"], "day", 2.5],
	["air.dove", ["forest", "plains", "beach"], "day", 1.4], ["air.owl", ["forest", "plains", "marsh"], "night", 1.6],
	["air.bough", ["forest"], "any", 0.8], ["air.pebble", ["mountains"], "any", 0.8],
	["air.drip", [], "deep", 3.0], ["air.pebble", [], "deep", 0.6]]
const VISIT_EVERY := Vector2(6.0, 17.0)
## L'ancre qui tombe : la chute d'un corps à l'eau, en bien plus petit (dB).
const ANCHOR_DB := -7.0
## Le petit matin, les oiseaux se répondent.
const DAWN_HASTE := 0.6

var field: SoundField
var game: Node
var region := ""
var covered := false
var deep := false
var under := false
var sea_gap := INF
var _air: Array[SoundField.Nappe] = []
var _water := {}
var _fires: Array[SoundField.Nappe] = []
var _rafts := {}
var _look := 0.0
var _visit := 5.0
var _ray := 0
var _guest := "" # le dernier venu : pas deux fois de suite le même
var _reach: Array = [] # par direction : [distance de l'eau, vrai si c'est la mer]


func _ready() -> void:
	for key in BEDS:
		_air.append(field.add_bed(SoundCatalog.PREFIX + "bed." + key))
	for key: String in ["under", "cave"]:
		_water[key] = field.add_bed(SoundCatalog.PREFIX + "bed." + key)
	for key: String in ["shore", "lap"]:
		_water[key] = field.add_bed(SoundCatalog.PREFIX + "bed." + key, true)
	_water["under"].fade = 0.4
	for i in RAYS:
		_reach.append([INF, false])


func _process(delta: float) -> void:
	var player: Player = game.local_player
	var ear := field.ear()
	if player == null or not game.world.is_ready_for_play() or player.waiting_for_terrain or not ear.is_finite():
		return
	under = UnderwaterTint.is_under(game.world, ear)
	SoundMixer.follow_water(under, delta)
	_scan_water(ear)
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_EVERY
		_read(ear, player)
		_follow_fires(ear)
	_follow_rafts(delta, ear, player)
	_visit -= delta
	if _visit <= 0.0:
		var at_dawn: bool = absf(game.sky.time - floorf(game.sky.time) - WS.WAKE_PHASE) < 0.06
		_visit = randf_range(VISIT_EVERY.x, VISIT_EVERY.y) * (DAWN_HASTE if at_dawn and not deep else 1.0)
		_welcome(ear)


func _read(ear: Vector3, player: Player) -> void:
	region = game.world.region_at(ear).trim_prefix(SoundCatalog.PREFIX)
	covered = player.is_covered()
	deep = covered and ear.y < game.world.shape.surface_height(floori(ear.x), floori(ear.z)) - 1.0
	var levels := air_levels(region, clampf(game.wind().length(), 0.0, 1.0), 1.0 - game.sky.daylight, covered, deep or under)
	for i in _air.size():
		_air[i].level = levels[i]
	_water["under"].level = 1.0 if under else 0.0
	_water["cave"].level = 1.0 if deep and not under else 0.0


## Volume des nappes de BEDS. Pur (testé).
static func air_levels(where: String, wind: float, night: float, inside: bool, away: bool) -> Array[float]:
	var row: Array = AIR.get(where, AIR[""])
	var blow := 0.3 + 0.7 * wind
	var out: Array[float] = [row[0] * blow, row[1] * blow, row[2] * (0.45 + 0.55 * wind), row[3], row[4] * smoothstep(0.55, 0.95, night)]
	for i in out.size():
		out[i] *= 0.0 if away else (0.45 if inside else 1.0)
	return out


## Où est l'eau, une direction par image : la rive la plus proche se fait entendre de là
## où elle est.
func _scan_water(ear: Vector3) -> void:
	var shape: WorldShape = game.world.shape
	for n in RAYS_PER_FRAME:
		_ray = (_ray + 1) % RAYS
		var dir := Vector2.from_angle(TAU * _ray / RAYS)
		var hit := [INF, false]
		for d in RAY_STEPS:
			var col := shape.column(floori(ear.x + dir.x * d), floori(ear.z + dir.y * d))
			if col.x < WS.SEA_LEVEL:
				hit = [d, col.y == Biomes.OCEAN]
				break
		_reach[_ray] = hit
	if _ray != 0:
		return
	for sea: bool in [true, false]:
		var best := INF
		var toward := Vector2.ZERO
		for i in RAYS:
			if _reach[i][1] == sea and _reach[i][0] < INF:
				best = minf(best, _reach[i][0])
				toward += Vector2.from_angle(TAU * i / RAYS) / _reach[i][0]
		var bed: SoundField.Nappe = _water["shore" if sea else "lap"]
		if sea:
			sea_gap = best
		bed.level = 0.0 if best > WS.SOUND_SHORE_DISTANCE or under or deep else (0.6 if covered else 1.0)
		if best < INF:
			# Au large, plus de rive : le ressac s'efface devant le clapot.
			if sea and best <= RAY_STEPS[0] and _reach.all(func(r: Array) -> bool: return r[0] <= RAY_STEPS[1]):
				bed.level *= 0.25
			var to := toward.normalized() * minf(toward.length() * best, 1.0) * best
			bed.place = Vector3(ear.x + to.x, maxf(WS.SEA_LEVEL, ear.y - best * 0.5), ear.z + to.y)


func _follow_fires(ear: Vector3) -> void:
	var places: Array[Vector3] = []
	var ids: Array[int] = []
	ids.assign(range(Blocks.COUNT).filter(func(id: int) -> bool: return Blocks.hum_of(id) == "fire"))
	for cell: Vector3i in game.world.edits.find_blocks_near(Vector3i(ear.floor()), WS.SOUND_FIRE_DISTANCE, ids):
		places.append(Vector3(cell) + Vector3.ONE * 0.5)
	for id: int in game.rafts:
		var raft: Raft = game.rafts[id]
		if is_instance_valid(raft) and raft.global_position.distance_to(ear) < WS.SOUND_FIRE_DISTANCE:
			var blocks: Dictionary = raft.structure.get_blocks()
			for cell: Vector3i in blocks:
				if ids.has(blocks[cell]):
					places.append(raft.cells_transform() * (Vector3(cell) + Vector3.ONE * 0.5))
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(ear) < b.distance_squared_to(ear))
	while _fires.size() < mini(places.size(), WS.SOUND_FIRES_MAX):
		_fires.append(field.add_bed(SoundCatalog.PREFIX + "bed.fire", true))
	for i in _fires.size():
		_fires[i].fade = 0.8
		_fires[i].pitch = 1.0 - 0.04 * i
		_fires[i].level = 1.0 if i < places.size() and not under else 0.0
		if i < places.size():
			_fires[i].place = places[i]


func _follow_rafts(delta: float, ear: Vector3, player: Player) -> void:
	for id: int in _rafts.keys():
		if not is_instance_valid(game.rafts.get(id)):
			field.drop_bed(_rafts[id][0])
			_rafts.erase(id)
	for id: int in game.rafts:
		var raft: Raft = game.rafts[id]
		if not is_instance_valid(raft):
			continue
		if not _rafts.has(id):
			_rafts[id] = [field.add_bed(SoundCatalog.PREFIX + "bed.raft", true), randf_range(3.0, 9.0), 0.0, raft.global_position, raft.is_moored()]
		var row: Array = _rafts[id]
		# L'ancre : une pierre qui tombe à l'eau, devant la proue.
		if raft.is_moored() and not row[4] and not under:
			field.play(SoundCatalog.PREFIX + "water.splash", raft.anchor_place(), ANCHOR_DB)
		row[4] = raft.is_moored()
		var speed: float = minf((raft.global_position - row[3]).length() / maxf(delta, 0.001), 12.0)
		row[3] = raft.global_position
		var near := raft.global_position.distance_to(ear) < 28.0
		row[0].place = raft.global_position
		row[0].fade = 1.2
		row[0].level = 0.0 if not near or under else clampf(0.18 + speed / 6.0, 0.0, 1.0)
		if not near:
			continue
		row[1] -= delta * (1.0 + speed)
		if row[1] <= 0.0:
			row[1] = randf_range(9.0, 24.0)
			if player._carrier == raft or speed > 0.5:
				field.play(SoundCatalog.PREFIX + "raft.creak", raft.global_position)
		if raft.pace == Raft.Pace.ROW and speed > 0.3:
			row[2] -= delta
			if row[2] <= 0.0:
				row[2] = randf_range(1.6, 2.1)
				field.play(SoundCatalog.PREFIX + "raft.oar", raft.global_position)
		else:
			row[2] = 0.2


func _welcome(ear: Vector3) -> void:
	if under:
		return
	var choices := visits_for(region, 1.0 - game.sky.daylight, deep)
	var total := 0.0
	if choices.size() > 1:
		choices = choices.filter(func(c: Array) -> bool: return c[0] != _guest)
	for c: Array in choices:
		total += c[1]
	var draw := randf() * total
	for c: Array in choices:
		draw -= c[1]
		if draw <= 0.0:
			_guest = c[0]
			var away := Vector3(randf_range(8.0, 24.0), 0.0, 0.0).rotated(Vector3.UP, randf() * TAU) * (0.4 if deep else 1.0)
			field.play(SoundCatalog.PREFIX + c[0], ear + away + Vector3.UP * randf_range(1.0, 6.0), -5.0 if covered and not deep else 0.0)
			return


## Ce qui peut passer ici : [clé, poids]. Pur (testé).
static func visits_for(where: String, night: float, below: bool) -> Array:
	var out := []
	for v: Array in VISITS:
		var fits: bool = below if v[2] == "deep" else not below and (v[1] as Array).has(where) \
			and (v[2] == "any" or v[2] == "day" and night < 0.35 or v[2] == "night" and night > 0.75)
		if fits:
			out.append([v[0], v[3]])
	return out
