class_name PassageBoats
extends Node3D
## Les petites barques des pierres de passage (docs/plan_jalon11.md §4.2 d). Ce qu'elles
## disent se lit de loin, à la forme : une barque à flot, voile levée, par lieu où la pierre
## mène ce joueur (PassageBook) ; aucune, elle ne le mène nulle part : l'eau dort, une barque
## sans voile est tirée sur le bord. Quelqu'un part, l'une s'éloigne ; quelqu'un arrive, ou un
## lieu de plus s'ouvre à ce joueur, elle revient, et l'eau se ride.
##
## Affichage seul : ni bloc, ni collision, ni message. Cela dépend de qui regarde : ce n'est
## donc ni dans l'id du bloc, ni dans le maillage des ouvrages, qui ne montre que la pierre et
## son eau. Un MultiMesh par pierre proche ; le shader fait tourner les barques
## (barque.gdshaderinc), rien n'est refait tant que rien ne change.

## Ce qu'est un point du maillage (UV.x) ; DECK : le dessus de la coque, que le shader creuse.
enum Part { DECK = -1, HULL, MAST, SAIL, BAND, LAMP, WATER }

## Les mesures qui suivent sont celles de la forme de la vasque (MatterMesh : 1, un bloc).
## Taille des barques et rayon de leur tour, quand elles sont une, deux… : à plusieurs, plus
## petites, pour ne jamais se toucher.
const FLEET := [[1.28, 0.100], [1.22, 0.130], [1.14, 0.175], [1.04, 0.225], [0.94, 0.250]]
## Le mât est plus haut que dans la main : on le voit dépasser du bord, de loin.
const TALL := 1.42
const WATER_RADIUS := 0.36
const WATER_SIDES := 24
const WATER_ABOVE := 0.004 # au-dessus de l'eau du bloc
const DRAUGHT := 0.012 # la coque, au-dessus de l'eau
## La barque tirée sur le bord, dans la vasque puis sur le cube : de quel côté (rad), à quelle
## distance du milieu, à quelle hauteur, tournée d'autant (0 : la proue droit dehors), la proue
## relevée, penchée, sa taille. Couchée en biais sur le bord, elle montre sa longueur et sa toile
## à qui a les yeux à peine plus haut qu'elle ; la proue seule n'avait l'air que d'un éclat.
const ASHORE := [0.95, 0.370, 0.140, 0.80, 0.26, 0.40, 1.38]
const ASHORE_CUBE := [0.62, 0.180, 0.030, 0.0, 0.0, 0.34, 1.28]
## Ce qui part s'écarte d'autant vers le bord.
const FAREWELL := 0.10
## Blocs d'avance sur la distance où elles se voient, et autour d'une pierre où un bloc peut
## la faire monter, descendre ou se tourner.
const AHEAD := 8.0
const TOUCHES := 2

## Une pierre proche et ce qu'elle montre.
class Basin:
	var cell: Vector3i
	var node: MultiMeshInstance3D
	## Le milieu de l'eau, son côté, sa mesure ; null : jamais dessinée.
	var water: Variant = null
	var open := 0
	var covered := false
	## Secondes depuis qu'une barque part ou revient, négatives si elle attend ; NAN : aucune.
	var trip := NAN
	var leaves := false
	## Ce qui est dessiné : [transformation, donnée du shader] par morceau (le serveur de
	## rendu sans affichage des tests ne les rend pas).
	var pieces: Array = []

## Dessins faits depuis le début (tests : rien n'est refait sans raison).
var drawings := 0

var _world: World
var _player: Player
var _book: PassageBook
var _basins := {} # case -> Basin
var _known: Variant = null # les pierres du monde au dernier regard ; null avant le premier
var _dirty := false
var _timer := 0.0
var _lamps := -1.0
var _reach: float = VisualSettings.get_value("props_medium_visibility")


func setup(world: World, player: Player, book: PassageBook) -> void:
	_world = world
	_player = player
	_book = book
	book.changed.connect(func() -> void: _dirty = true)
	world.block_changed.connect(_on_block_changed)
	_dirty = true


## Le sol, ou un mur contre elle, a changé : elle a pu bouger avec son eau.
func _on_block_changed(at: Vector3i, _id: int) -> void:
	for cell: Vector3i in _basins:
		var gap := (at - cell).abs()
		_dirty = _dirty or maxi(gap.x, maxi(gap.y, gap.z)) <= TOUCHES


func _process(delta: float) -> void:
	if _world == null or not is_instance_valid(_player):
		return
	_timer -= delta
	if _dirty or _timer <= 0.0:
		_look_around()
	for basin: Basin in _basins.values():
		if not is_nan(basin.trip):
			basin.trip += delta
			if basin.trip >= trip_seconds(basin.leaves, basin.open > 0):
				basin.trip = NAN
			_draw(basin)
	_light_lamps()


## Les pierres assez proches, et ce que chacune montre ; seules celles qui ont changé sont
## redessinées. Que deux pierres se répondent enfin, posée ici ou là-bas, se voit : la barque
## du nouveau lieu arrive.
func _look_around() -> void:
	_timer = WS.LIGHT_UPDATE_INTERVAL
	var eye := _player.global_position
	var near := _book.cells().filter(func(c: Vector3i) -> bool: return _center(c).distance_to(eye) <= _reach + AHEAD)
	for cell: Vector3i in _basins.keys():
		if not near.has(cell):
			(_basins[cell] as Basin).node.queue_free()
			_basins.erase(cell)
	for cell: Vector3i in near:
		var watched: bool = _basins.has(cell) or _known != null and not _known.has(cell) # sinon, c'est lui qui s'approche
		if not _basins.has(cell):
			_basins[cell] = _new_basin(cell)
		elif not _dirty:
			continue
		var basin: Basin = _basins[cell]
		var water := _water_of(cell)
		var open := Passages.open_count(_book.base_places(cell))
		var covered := _world.get_block(cell + Vector3i.UP) != Blocks.AIR
		if basin.water != water or basin.open != open or basin.covered != covered:
			if watched and open > basin.open:
				basin.trip = 0.0
				basin.leaves = false
			basin.water = water
			basin.open = open
			basin.covered = covered
			basin.node.transform = water
			_draw(basin)
	_known = _book.cells().duplicate()
	_dirty = false


static func _center(cell: Vector3i) -> Vector3:
	return Vector3(cell) + Vector3.ONE * 0.5


func _new_basin(cell: Vector3i) -> Basin:
	var basin := Basin.new()
	basin.cell = cell
	basin.node = new_node(VeinField.look().matiere_barque())
	basin.node.visibility_range_end = _reach
	add_child(basin.node)
	return basin


## Le milieu de l'eau de la pierre `cell`, tel que les ouvrages la montrent (OuvrageMesh) ;
## avec les anciens cubes, le dessus du bloc.
func _water_of(cell: Vector3i) -> Transform3D:
	if _world.relief == null:
		return Transform3D(Basis.IDENTITY, Vector3(cell) + Vector3(0.5, 1.0, 0.5))
	if not _shape.has_volume():
		_shape = OuvrageMesh.boite(MatterMesh.sculpt(Blocks.PASSAGE_STONE, false).pieces)
	var place := OuvrageMesh.place_sculpte(cell, _shape, _world.support_y(cell), func(c: Vector3i) -> bool:
		var id := _world.get_block(c)
		return OuvrageMesh.PLEINS.has(id) or ShownGround.is_relief(id))
	var scaling: Vector3 = place[1]
	return Transform3D((place[0] as Basis).scaled(Vector3.ONE * scaling.x), place[2] + Vector3.UP * (MatterMesh.BASIN_LEVEL * scaling.y + WATER_ABOVE))


static var _shape := AABB()


# --- Qui part, qui arrive ----------------------------------------------------------------

## Un autre joueur vient de sauter de `from` à `to`. D'une pierre à celle d'une autre base :
## il a pris un passage. Un retour chez soi, un réveil : rien (aucun message ne le dit).
func seen_jump(from: Vector3, to: Vector3) -> void:
	if _book == null:
		return
	var start: Variant = _nearest(from, WS.PASSAGE_JUMP_FROM)
	var end: Variant = _nearest(to, WS.PASSAGE_JUMP_TO)
	if start == null or end == null:
		return
	var here := _book.base_at(start)
	var there := _book.base_at(end)
	if here.is_empty() or there.is_empty() or here["id"] == there["id"]:
		return
	_start(start, true)
	_start(end, false)


## Le joueur vient d'arriver par la pierre `cell` : sa barque accoste, pendant que le voile
## achève de se lever.
func arrived_at(cell: Vector3i) -> void:
	_start(cell, false, WS.ARRIVAL_FADE * 0.5)


func _nearest(at: Vector3, reach: float) -> Variant:
	var best: Variant = null
	for cell in _book.cells():
		if _center(cell).distance_to(at) <= reach and (best == null or _center(cell).distance_to(at) < _center(best).distance_to(at)):
			best = cell
	return best


func _start(cell: Vector3i, leaves: bool, wait := 0.0) -> void:
	_look_around()
	if _basins.has(cell):
		var basin: Basin = _basins[cell]
		basin.trip = -wait
		basin.leaves = leaves
		_draw(basin)


## Combien de temps on suit la barque qui part ou qui revient. Une de celles de la pierre
## (`home`), partie, revient ensuite attendre le prochain ; celle d'un autre voyageur, sur une
## eau qui dort, repart comme elle est venue.
static func trip_seconds(leaves: bool, home: bool) -> float:
	return WS.PASSAGE_BOAT_SECONDS * (2.0 if leaves == home else 1.0)


## Ce qu'on voit d'elle `elapsed` secondes après : 1, elle est là ; 0, elle est loin.
static func nearness(leaves: bool, home: bool, elapsed: float) -> float:
	if is_nan(elapsed) or elapsed >= trip_seconds(leaves, home):
		return 1.0 if home else 0.0
	var out := smoothstep(0.0, 1.0, elapsed / WS.PASSAGE_BOAT_SECONDS)
	var back := smoothstep(0.0, 1.0, elapsed / WS.PASSAGE_BOAT_SECONDS - 1.0)
	return (1.0 - out) + back if leaves else out - back


# --- Le dessin ---------------------------------------------------------------------------

## Barques à flot quand `open` lieux sont ouverts : une par lieu, WS.PASSAGE_BOATS_MAX au plus.
static func fleet(open: int) -> int:
	return clampi(open, 0, WS.PASSAGE_BOATS_MAX)


## Ce que montre la pierre `cell` : {afloat, sails, ashore}, combien de barques à flot,
## combien ont leur voile, combien sont tirées sur le bord ; {} : trop loin, ou pas de pierre.
func shown(cell: Vector3i) -> Dictionary:
	if not _basins.has(cell):
		return {}
	var out := {"afloat": 0, "sails": 0, "ashore": 0}
	for piece: Array in (_basins[cell] as Basin).pieces:
		var info: Color = piece[1]
		if info.r == -1.0:
			out["ashore"] += 1
		elif info.r >= 0.0:
			out["afloat"] += 1
			out["sails"] += int(info.b)
	return out


func _draw(basin: Basin) -> void:
	drawings += 1
	basin.pieces = pieces_of(basin.open, basin.covered, basin.trip, basin.leaves, _world.relief != null)
	show_pieces(basin.node, basin.pieces)


## De quoi montrer une pierre, vide, dans la matière `matter` (Allure.matiere_barque).
static func new_node(matter: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_custom_data = true
	node.multimesh.use_colors = true # sans elle, le moteur Compatibility les montre noires
	node.multimesh.mesh = mesh()
	node.multimesh.instance_count = WS.PASSAGE_BOATS_MAX + 2 # l'eau, celle du bord
	node.material_override = matter
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-0.6, -0.1, -0.6), Vector3(1.2, 0.9, 1.2)) # le shader les promène
	return node


static func show_pieces(node: MultiMeshInstance3D, pieces: Array) -> void:
	for i in pieces.size():
		node.multimesh.set_instance_transform(i, pieces[i][0])
		node.multimesh.set_instance_custom_data(i, pieces[i][1])
		node.multimesh.set_instance_color(i, Color.WHITE)
	node.multimesh.visible_instance_count = pieces.size()


## Les morceaux d'une pierre, dans le repère de son eau : [transformation, INSTANCE_CUSTOM]
## (barque.gdshaderinc). Pure. `watered` : l'eau se peint (sur un cube, elle est dans son
## image).
static func pieces_of(open: int, covered: bool, trip: float, leaves: bool, watered: bool) -> Array:
	var out: Array = []
	var home := open > 0
	var count := fleet(open)
	var away := nearness(leaves, home, trip)
	var travels := not is_nan(trip)
	var afloat := maxi(count, int(travels))
	var size: float = FLEET[maxi(afloat, 1) - 1][0]
	var radius: float = FLEET[maxi(afloat, 1) - 1][1]
	if watered:
		out.append([Transform3D.IDENTITY, Color(-2.0, afloat + (0.5 * away if travels else 0.5), radius,
			clampf(trip / WS.PASSAGE_BOAT_SECONDS, 0.0, 1.0) if travels else 0.0)])
	if not home:
		var a: Array = ASHORE if watered else ASHORE_CUBE
		var side := Vector3(cos(a[0]), 0.0, sin(a[0]))
		var tilt := Basis(Vector3.UP, float(a[3]) - float(a[0])) * Basis(Vector3.BACK, a[4]) * Basis(Vector3.RIGHT, a[5]) * Basis.from_scale(Vector3.ONE * float(a[6]))
		out.append([Transform3D(tilt, side * float(a[1]) + Vector3.UP * float(a[2])), Color(-1.0, 0.0, 0.0, 0.0)])
	for i in afloat:
		var here := away if travels and i == 0 else 1.0
		if here > 0.02:
			var s := size * here
			out.append([Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.UP * DRAUGHT),
				Color(float(i) / afloat, (radius + FAREWELL * (1.0 - here)) / s, 0.0 if covered else 1.0, i)])
	return out


## Les lampes suivent l'heure, comme les autres petites lumières de l'allure.
func _light_lamps() -> void:
	var sky := _player.sky
	var part := VeinField.look().part_lampes(sky.time) if sky != null else 0.0
	if absf(part - _lamps) >= 0.01:
		_lamps = part
		(VeinField.look().matiere_barque() as ShaderMaterial).set_shader_parameter("lampes", part)


static var _mesh: ArrayMesh


## Une barque, celle qu'on voit sur l'icône et dans la main, et l'eau d'une vasque, en un
## maillage : chaque instance ne montre que l'une ou l'autre.
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var s := Sculpt.new()
	# Toile et bandeau se reconnaissent à leur opacité.
	MatterMesh.boat(s, Transform3D(Basis.from_scale(Vector3(1.0, TALL, 1.0)), Vector3.ZERO), Color(MatterMesh.LINEN, 0.9), Color(MatterMesh.LINEN, 0.7))
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	for i in s.pieces.size():
		var piece: Sculpt.Piece = s.pieces[i]
		pos.append_array(piece.pos)
		nrm.append_array(piece.nrm)
		col.append_array(piece.col)
		for v in piece.pos.size():
			uv.append(Vector2([Part.DECK if piece.nrm[v].y > 0.9 else Part.HULL, Part.MAST, Part.BAND if piece.col[v].a < 0.8 else Part.SAIL, Part.LAMP][i], 0.0))
	for k in WATER_SIDES:
		var a := Vector3(cos(TAU * k / WATER_SIDES), 0.0, sin(TAU * k / WATER_SIDES)) * WATER_RADIUS
		var b := Vector3(cos(TAU * (k + 1) / WATER_SIDES), 0.0, sin(TAU * (k + 1) / WATER_SIDES)) * WATER_RADIUS
		pos.append_array([Vector3.ZERO, a, b])
		for v in 3:
			nrm.append(Vector3.UP)
			col.append(Color.WHITE)
			uv.append(Vector2(Part.WATER, 0.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_TEX_UV] = uv
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh
