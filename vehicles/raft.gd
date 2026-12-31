class_name Raft
extends MobileStructure
## Un radeau : structure de blocs (BlockStructure, forme RaftShape) qui flotte et
## se déplace. Ce nœud sert à l'affichage et aux collisions, chez tous les
## joueurs ; c'est le serveur (VehicleManager) qui calcule où il est.
##
## Origine du nœud : centre du pont d'origine, au niveau du dessous des planches ;
## elle n'en bouge pas quand le radeau grandit. Avant du radeau : -Z local (comme
## le joueur). Les fonctions statiques prennent la forme du radeau ; sans elle,
## celle d'origine.

## Comment il avance (état reçu du serveur) : à l'ancre, à la rame, à la voile, à la dérive.
## Quelqu'un tient la barre sans rien demander : à l'ancre aussi (driver_peer le dit).
enum Pace { REST, ROW, SAIL, DRIFT }

var raft_id := 0
var owner_name := ""
## Joueur à la barre (peer id), 0 si personne.
var driver_peer := 0
var pace := Pace.REST
var shape: RaftShape
var _sails: Array[Node] = [] # MeshInstance3D, un par voile (VoileMesh)
## Ce que le vent leur fait, à cet instant (réglages de voile.gdshaderinc) : gonflée,
## tournée, tremblante, et le vent dans le repère du radeau. Vide : pas encore.
var _sail_state: Array = []
var _sail_told: Array = [] # celui que la carte graphique connaît


func setup(p_id: int, p_owner_name: String) -> void:
	raft_id = p_id
	owner_name = p_owner_name
	name = "Radeau_%d" % raft_id
	set_structure(make_structure())


func set_structure(p_structure: BlockStructure, p_revision := 0) -> void:
	shape = RaftShape.of(p_structure.get_blocks())
	super(p_structure, p_revision)


## Les blocs, et les voiles dressées au-dessus de leurs pieds de mât.
func _show(drawing: BlockStructure.Drawing) -> void:
	super(drawing)
	var sails: Array[Node] = []
	for cell in shape.sail_cells:
		var sail := MeshInstance3D.new()
		sail.mesh = VoileMesh.maillage(VoileMesh.largeurs(shape.cells, cell))
		sail.material_override = VisualSettings.allure().matiere_voile()
		sail.position = Vector3(cell) + Vector3(0.5, 0.0, 0.5) + cell_offset()
		sails.append(sail)
	_replace(_sails, sails, afloat)
	_sail_told = []
	_set_sails()
	_show_anchor()


## L'ancre à la proue, au fond ou pendue (AncreMesh) : le bord de l'avant, à la planche la
## plus proche du milieu ; en cubes aussi, c'est elle qui dit qu'il ne filera pas.
var _anchor: MeshInstance3D
var _rope: MeshInstance3D # du flotteur au fond
var _roped := Vector3.INF # où l'on était quand on l'a mesurée
## Le pays, pour la longueur de cette corde (Game) ; null : la plus courte.
var world: World
var _bow := Vector3.ZERO
var _swing := 0.0 # part du balancement à l'ancre, prise et quittée en douceur

func _show_anchor() -> void:
	if _anchor == null:
		_anchor = MeshInstance3D.new()
		_anchor.name = "Ancre"
		_anchor.material_override = VisualSettings.allure().matiere_voile()
		afloat.add_child(_anchor)
		_rope = MeshInstance3D.new()
		_rope.name = "Corde"
		_rope.mesh = AncreMesh.corde()
		_rope.material_override = _anchor.material_override
		_rope.position = AncreMesh.FLOTTEUR
		_anchor.add_child(_rope)
	_anchor.mesh = AncreMesh.maillage(is_moored())
	_rope.visible = is_moored()
	var bow := Vector2i(0, 99)
	for c: Vector3i in shape.cells:
		if c.y == 0 and (c.z < bow.y or c.z == bow.y and absi(c.x) < absi(bow.x)):
			bow = Vector2i(c.x, c.z)
	_bow = Vector3(bow.x + 0.5, 1.0, bow.y) + cell_offset()
	_anchor.position = _bow
	_roped = Vector3.INF
	if is_inside_tree():
		_reach_bottom(global_transform)


## La corde descend jusqu'au fond, sous le flotteur ; `at` : où le radeau est à l'ancre.
func _reach_bottom(at: Transform3D) -> void:
	if not is_moored() or at.origin.is_equal_approx(_roped):
		return
	_roped = at.origin
	var float_at := at * (_bow + AncreMesh.FLOTTEUR)
	var bottom := world.shown_floor(float_at.x, float_at.z, WS.SEA_LEVEL) if world != null else NAN
	_rope.scale.y = maxf(float_at.y - bottom, 0.0) + AncreMesh.ENFOUI if is_finite(bottom) else AncreMesh.COURTE


## Où elle est tombée, dans le monde : là où l'on voit son flotteur.
func anchor_place() -> Vector3:
	return shown_at(_bow + Vector3.FORWARD * AncreMesh.LOIN)


## À l'ancre : personne à la barre, et il ne file pas.
func is_moored() -> bool:
	return pace == Pace.REST and driver_peer == 0


func has_sails() -> bool:
	return not _sails.is_empty()


## Le vent prend les voiles (affichage seul) : pleines quand le barreur va de l'avant,
## surtout s'il l'a dans le dos ; lâches sinon. Les vergues s'orientent vers lui.
func blow(wind: Vector2, delta: float) -> void:
	var c := Wind.favor(wind, global_rotation.y)
	var along := wind.normalized().rotated(global_rotation.y) # repère du radeau (x, z)
	var full := WS.SAIL_FULL_LEAST + (1.0 - WS.SAIL_FULL_LEAST) * maxf(c, 0.0) if pace == Pace.SAIL else WS.SAIL_SLACK
	var shiver := (0.22 if pace == Pace.SAIL else 0.45) * wind.length() * (1.5 - 0.5 * c)
	var brace := -clampf(atan2(along.x, -along.y) * 0.5, -WS.SAIL_BRACE_MAX, WS.SAIL_BRACE_MAX)
	var want := [full, brace, shiver, along]
	if _sail_state.is_empty():
		_sail_state = want
	else:
		var part := 1.0 - exp(-delta / WS.SAIL_FILL_SECONDS)
		for i in want.size():
			_sail_state[i] = lerp(_sail_state[i], want[i], part)
	_set_sails()


func _set_sails() -> void:
	if _sail_state.is_empty() or _sail_told.size() == _sail_state.size() and range(_sail_state.size()).all(func(i: int) -> bool:
			return _gap(_sail_state[i], _sail_told[i]) < WS.SAIL_STILL):
		return
	_sail_told = _sail_state.duplicate()
	for sail: MeshInstance3D in _sails:
		sail.set_instance_shader_parameter("gonfle", _sail_state[0])
		sail.set_instance_shader_parameter("brasse", _sail_state[1])
		sail.set_instance_shader_parameter("fremit", _sail_state[2])
		sail.set_instance_shader_parameter("souffle", _sail_state[3])


## Part de la houle là où il est (Swell.calm_at) : relue quand il a bougé d'un bloc.
var _calm := -1.0 # -1 : jamais lue ; suivie en douceur
var _calm_to := 1.0
var _calm_seen := Vector3.INF


## La mer `sea` (Swell.waves), à l'instant `t` de la houle, le balance (affichage seul).
## `ground` : le relief, pour la profondeur sous lui.
func ride(sea: PackedVector4Array, ground: WorldShape, strength: float, t: float, delta: float) -> void:
	if not global_position.is_equal_approx(_calm_seen) and global_position.distance_to(_calm_seen) > 1.0:
		_calm_seen = global_position
		var least := INF
		var middle := shape.deck.get_center()
		for corner: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var p := global_transform * Vector3(middle.x + corner.x * shape.deck.size.x * 0.5, 0.0, middle.y + corner.y * shape.deck.size.y * 0.5)
			var c := ground.column_f(floori(p.x), floori(p.z))
			least = minf(least, WS.SEA_LEVEL - c.x - c.w)
		_calm_to = Swell.calm_at(least)
		if _calm < 0.0:
			_calm = _calm_to
	_calm = lerpf(_calm, _calm_to, 1.0 - exp(-delta))
	_swing = move_toward(_swing, 1.0 if is_moored() else 0.0, delta / WS.SWELL_SWING_SECONDS)
	var part := _swing * _calm * strength
	sway = Swell.under(shape, global_transform, sea, _calm * strength)
	if part > 0.0:
		sway *= Transform3D.IDENTITY.interpolate_with(Swell.swing(shape, _bow, t, raft_id * 0.37), part)
	if _anchor != null: # le flotteur reste sur l'eau, c'est la proue qui monte
		_anchor.rotation.x = -lift_at(_bow + Vector3.FORWARD * AncreMesh.LOIN).y / AncreMesh.LOIN if is_moored() else 0.0


static func _gap(a: Variant, b: Variant) -> float:
	return (a as Vector2).distance_to(b) if a is Vector2 else absf(a - b)


func cell_offset() -> Vector3:
	return local_offset()


## Le pont d'origine garde une boîte par planche.
func _merges_boxes() -> bool:
	return not shape.is_default


func _draws_at_once() -> bool:
	return shape.is_default


## Les blocs du radeau simple : un pont de planches.
static func make_structure() -> BlockStructure:
	return BlockStructure.from_blocks(RaftShape.original().cells)


## Décalage des cellules pour que l'origine soit au centre du pont d'origine.
static func local_offset() -> Vector3:
	return RaftShape.OFFSET


## Case du monde où est le milieu de la case `cell` d'un radeau placé en `at`.
static func world_cell(at: Transform3D, cell: Vector3i) -> Vector3i:
	return Vector3i((at * (Vector3(cell) + local_offset() + Vector3.ONE * 0.5)).floor())


## Vrai si un corps, les pieds en `feet` (repère du radeau), est dans la case `cell` ;
## à WS.RAFT_DECK_TOLERANCE près sous ses pieds : il a pu finir son saut entre-temps.
static func body_fills(feet: Vector3, cell: Vector3i) -> bool:
	var low := feet + Vector3(-WS.PLAYER_RADIUS, WS.RAFT_DECK_TOLERANCE, -WS.PLAYER_RADIUS)
	return AABB(low, Vector3(WS.PLAYER_RADIUS * 2.0, WS.PLAYER_HEIGHT - WS.RAFT_DECK_TOLERANCE, WS.PLAYER_RADIUS * 2.0)) \
		.intersects(AABB(Vector3(cell) + local_offset(), Vector3.ONE))


## Hauteur de l'origine d'un radeau qui flotte.
static func float_height() -> float:
	return WS.SEA_LEVEL - WS.RAFT_DRAFT


## Direction de l'avant pour un cap `yaw`.
static func forward_of(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Points (dans le monde, en x/z) sous le radeau placé en `pos` avec le cap
## `yaw`, dans l'ordre de RaftShape.points.
static func footprint(pos: Vector3, yaw: float, of_shape: RaftShape = null) -> PackedVector2Array:
	return RaftShape.plan_at(pos, yaw) * _shape(of_shape).points


## Vrai si un radeau placé en `pos` avec le cap `yaw` remplit la case `cell` du monde :
## sous la ligne de flottaison, à hauteur du pont ou de ce qu'on y a bâti.
static func fills(pos: Vector3, yaw: float, of_shape: RaftShape, cell: Vector3i) -> bool:
	var level := cell.y - RaftWaters.LEVEL
	if level < 0 or level >= RaftWaters.LEVELS or Vector2(cell.x + 0.5, cell.z + 0.5).distance_to(Vector2(pos.x, pos.z)) \
			> of_shape.radius + 1.0: # la demi-diagonale d'un bloc, et un peu
		return false
	var at := footprint(pos, yaw, of_shape)
	for i in at.size():
		if of_shape.point_needs[i] & (1 << level) != 0 and floori(at[i].x) == cell.x and floori(at[i].y) == cell.z:
			return true
	return false


## Place du barreur (pieds), dans le repère du radeau.
static func seat_local(of_shape: RaftShape = null) -> Vector3:
	return _shape(of_shape).seat


## Place du barreur (pieds), dans le monde, là où le radeau se voit.
func seat_global_position() -> Vector3:
	return global_transform * shape.seat


## Vrai si des pieds en `local` (repère du radeau) tiennent sur lui : au-dessus
## d'un de ses blocs (au plus PLAYER_RADIUS du bord), à WS.RAFT_DECK_TOLERANCE
## près de son dessus.
static func deck_contains(local: Vector3, of_shape: RaftShape = null) -> bool:
	return _shape(of_shape).stands(local)


func carrier_id() -> int:
	return raft_id


## Vrai si des pieds en `local` sont à bord : debout sur lui, ou en l'air le
## temps d'un saut (WS.RAFT_ABOARD_HEIGHT).
func carries(local: Vector3) -> bool:
	return shape.is_aboard(local)


func is_above(local: Vector3) -> bool:
	return shape.is_above(local)


func bed_under(local: Vector3) -> Variant:
	return shape.bed_under(local)


## Le premier bloc plein sous ces pieds ; entre deux, du bois.
func matter_at(local: Vector3) -> String:
	var cell := Vector3i((local + Vector3.DOWN * 0.2 - cell_offset()).floor())
	for y in 3:
		var id := structure.get_block(cell + Vector3i.DOWN * y)
		if Blocks.is_solid(id):
			return Blocks.sound_of(id)
	return "wood"


## Vrai si `pos` est à `distance` ou moins (à l'horizontale comme en hauteur) du
## centre d'un radeau placé en `at`, ou de la place de son barreur, qui recule
## avec le pont.
static func helm_in_reach(at: Transform3D, of_shape: RaftShape, pos: Vector3, distance: float) -> bool:
	if absf(pos.y - at.origin.y) > distance:
		return false
	var seat := at * _shape(of_shape).seat
	return minf(Vector2(pos.x, pos.z).distance_to(Vector2(at.origin.x, at.origin.z)),
		Vector2(pos.x, pos.z).distance_to(Vector2(seat.x, seat.z))) <= distance


## Vrai si un nageur en `pos` est contre le pont d'un radeau placé en `at`, de quelque
## côté que ce soit.
static func hull_in_reach(at: Transform3D, of_shape: RaftShape, pos: Vector3) -> bool:
	var local := at.affine_inverse() * pos
	var p := Vector2(local.x, local.z)
	var deck := _shape(of_shape).deck
	return absf(local.y) <= WS.RAFT_BOARD_DISTANCE and p.distance_to(p.clamp(deck.position, deck.end)) <= WS.RAFT_SWIM_REACH


static func _shape(of_shape: RaftShape) -> RaftShape:
	return of_shape if of_shape != null else RaftShape.original()


## Nouvel état reçu du serveur : [id, position, yaw, driver_peer, placement, allure (Pace)].
## Un état d'un placement plus ancien que le dernier reçu est ignoré ; un
## placement plus récent fait sauter le radeau à sa place.
func set_state(state: Array, snap: bool = false) -> void:
	if state.size() >= 5 and _move_to(state[1], state[2], int(state[4]), snap):
		driver_peer = state[3]
		pace = clampi(int(state[5]), Pace.REST, Pace.DRIFT) as Pace if state.size() > 5 else Pace.REST
		if _anchor != null and _anchor.mesh != AncreMesh.maillage(is_moored()):
			_show_anchor()
		if _anchor != null:
			_reach_bottom(transform_at(state[1], state[2]))
