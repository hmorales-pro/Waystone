class_name Raft
extends AnimatableBody3D
## Un radeau : structure de blocs (BlockStructure) qui flotte et se déplace.
## Ce nœud sert à l'affichage et aux collisions, chez tous les joueurs (hôte
## compris). C'est le serveur (VehicleManager) qui calcule où il est ; ici on
## suit en douceur l'état reçu. Comme c'est un AnimatableBody3D déplacé dans
## _physics_process, les joueurs debout dessus sont emportés.
##
## Origine du nœud : centre du pont, au niveau du dessous des planches.
## Avant du radeau : -Z local (comme le joueur).

var raft_id := 0
var owner_name := ""
## Joueur à la barre (peer id), 0 si personne.
var driver_peer := 0
var structure: BlockStructure
var _target_position := Vector3.ZERO
var _target_yaw := 0.0
var _has_state := false
## Pas de physique restant avant de réactiver sync_to_physics après un
## placement d'un coup.
var _resync_frames := 0
## Numéro du dernier placement reçu (voir VehicleManager.RaftData.placement).
var _placement := -1
## Couches de collision, coupées pendant un placement d'un coup.
var _collision_layer_saved := 0


func setup(p_id: int, p_owner_name: String) -> void:
	raft_id = p_id
	owner_name = p_owner_name
	name = "Radeau_%d" % raft_id
	sync_to_physics = true
	structure = make_structure()
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = structure.build_mesh()
	mesh_instance.position = structure.mesh_offset() + local_offset()
	add_child(mesh_instance)
	for cs in structure.build_collision_shapes():
		cs.position += local_offset()
		add_child(cs)


## Les blocs du radeau simple : un pont de planches.
static func make_structure() -> BlockStructure:
	var s := BlockStructure.new()
	for x in WS.RAFT_WIDTH:
		for z in WS.RAFT_LENGTH:
			s.set_block(Vector3i(x, 0, z), Blocks.PLANKS)
	return s


## Décalage des cellules pour que l'origine soit au centre du pont.
static func local_offset() -> Vector3:
	return Vector3(-WS.RAFT_WIDTH / 2.0, 0.0, -WS.RAFT_LENGTH / 2.0)


## Hauteur de l'origine d'un radeau qui flotte.
static func float_height() -> float:
	return WS.SEA_LEVEL - WS.RAFT_DRAFT


## Direction de l'avant pour un cap `yaw`.
static func forward_of(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Points (dans le monde, en x/z) sous le radeau placé en `pos` avec le cap
## `yaw` : on vérifie qu'il y a de l'eau sous chacun.
static func footprint(pos: Vector3, yaw: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var basis := Basis(Vector3.UP, yaw)
	var hw := WS.RAFT_WIDTH / 2.0
	var hl := WS.RAFT_LENGTH / 2.0
	var x := -hw
	while x <= hw + 0.001:
		var z := -hl
		while z <= hl + 0.001:
			var p := pos + basis * Vector3(x, 0.0, z)
			out.append(Vector2(p.x, p.z))
			z += WS.RAFT_FOOTPRINT_STEP
		x += WS.RAFT_FOOTPRINT_STEP
	return out


## Place du barreur (pieds), dans le repère du radeau.
static func seat_local() -> Vector3:
	return Vector3(0.0, WS.RAFT_DECK_HEIGHT, WS.RAFT_SEAT_BACK)


## Place du barreur (pieds), dans le monde.
func seat_global_position() -> Vector3:
	return global_transform * seat_local()


## Vrai si des pieds en `local` (repère du radeau) sont sur son pont : au-dessus
## des planches (au plus PLAYER_RADIUS du bord), à WS.RAFT_DECK_TOLERANCE près
## de leur dessus.
static func deck_contains(local: Vector3) -> bool:
	var r := WS.PLAYER_RADIUS
	return local.is_finite() and absf(local.x) <= WS.RAFT_WIDTH / 2.0 + r \
		and absf(local.z) <= WS.RAFT_LENGTH / 2.0 + r \
		and absf(local.y - WS.RAFT_DECK_HEIGHT) <= WS.RAFT_DECK_TOLERANCE


## Transformation d'un radeau placé en `pos` avec le cap `yaw`.
static func transform_at(pos: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), pos)


## Nouvel état reçu du serveur : [id, position, yaw, driver_peer, placement].
## Un état d'un placement plus ancien que le dernier reçu est ignoré ; un
## placement plus récent fait sauter le radeau à sa place.
func set_state(state: Array, snap: bool = false) -> void:
	if state.size() < 5:
		return
	var placement := int(state[4])
	if placement < _placement:
		return
	if placement > _placement:
		snap = true
		_placement = placement
	_target_position = state[1]
	_target_yaw = state[2]
	driver_peer = state[3]
	if snap or not _has_state:
		# Placement d'un coup. Avec sync_to_physics, AnimatableBody3D annule une
		# position donnée par le code hors du pas de physique (cas des RPC) :
		# le radeau reviendrait à l'ancienne place puis glisserait jusqu'à la
		# nouvelle en emportant ses passagers. On coupe donc la synchronisation
		# et on ne la remet qu'après deux pas de physique. Le moteur physique
		# déduirait aussi une vitesse énorme du saut et l'appliquerait aux
		# joueurs debout dessus : on coupe les collisions pendant ces deux pas.
		if _resync_frames == 0:
			_collision_layer_saved = collision_layer
		collision_layer = 0
		sync_to_physics = false
		global_transform = Transform3D(Basis(Vector3.UP, _target_yaw), _target_position)
		_resync_frames = 2
	_has_state = true


func _physics_process(delta: float) -> void:
	if not _has_state:
		return
	if _resync_frames > 0:
		_resync_frames -= 1
		if _resync_frames == 0:
			sync_to_physics = true
			collision_layer = _collision_layer_saved
		return
	var t := 1.0 - exp(-WS.RAFT_SMOOTHING * delta)
	var yaw := lerp_angle(global_rotation.y, _target_yaw, t)
	var pos := global_position.lerp(_target_position, t)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
