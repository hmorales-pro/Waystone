class_name MobileStructure
extends AnimatableBody3D
## Des blocs qui se déplacent (le radeau ; plus tard la montgolfière) : maillage,
## collisions et mouvement affichés chez tous les joueurs, hôte compris. C'est le
## serveur qui calcule où elle est ; ici on suit en douceur l'état reçu. Comme
## c'est un AnimatableBody3D déplacé dans _physics_process, les joueurs debout
## dessus sont emportés ; celui qui saute l'est par Player (velocity_at).
##
## Ce qui porte sans être fait de blocs en hérite aussi (le dos de la tortue-île,
## TurtleBody) : `structure` y est nulle, et qui n'a affaire qu'à un porteur ne lit que
## carrier_id, carries, is_above, bed_under et matter_at.

var structure: BlockStructure
## Nombre de fois où les blocs ont changé, d'après le serveur.
var revision := 0
## Où elle va, et le temps (s) qu'elle met encore à y arriver.
var _target_position := Vector3.ZERO
var _target_yaw := 0.0
var _time_left := 0.0
var _has_state := false
## Pas de physique restant avant de réactiver sync_to_physics après un
## placement d'un coup.
var _resync_frames := 0
## Numéro du dernier placement reçu (voir VehicleManager.RaftData.placement).
var _placement := -1
## Couches de collision, coupées pendant un placement d'un coup.
var _collision_layer_saved := 0
## Où elle sera à la fin de ce pas de physique : d'ici là, sync_to_physics lui
## laisse sa place d'avant (global_transform).
var next_transform := Transform3D.IDENTITY
## Où elle était au début de ce pas, et ce qu'il lui fait faire : vitesse (blocs/s),
## rotation (rad/s).
var _from := Vector3.ZERO
var _velocity := Vector3.ZERO
var _spin := 0.0
## Vitesse et rotation du pas d'avant : celles que la physique donne, à ce pas-ci,
## à qui se tient debout dessus.
var _late_velocity := Vector3.ZERO
var _late_spin := 0.0
## Ce qui arrête et ce qui montre : refait quand un bloc change.
var _solid: Array[Node] = []
## Tout ce qu'on en voit, et ce que la houle lui fait (Swell.under), dans son repère :
## affichage seul. Ce qui arrête, ce qui porte et ce que dit le serveur restent à plat.
var afloat := Node3D.new()
var sway := Transform3D.IDENTITY:
	set(value):
		sway = value
		afloat.transform = value
var _seen: Array[Node] = []
## Dessin que calcule un thread (numéro de sa tâche), et celui d'après, ou null.
var _task := -1
var _drawing: BlockStructure.Drawing
var _next: BlockStructure.Drawing


func _init() -> void:
	sync_to_physics = true
	process_physics_priority = -1 # avant ses passagers : ils la suivent au même pas
	afloat.name = "Flottant"
	add_child(afloat)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Son numéro pour le serveur (ServerPlayer.raft_id) ; 0 : elle ne porte personne.
func carrier_id() -> int:
	return 0


## Vrai si des pieds en `local` (son repère) sont à bord : debout sur elle, ou en l'air le
## temps d'un saut.
func carries(_local: Vector3) -> bool:
	return false


## Vrai si elle est quelque part sous ces pieds : qui en vient n'en est pas descendu.
func is_above(_local: Vector3) -> bool:
	return false


## Case du lit sous qui est couché en `local`, ou null.
func bed_under(_local: Vector3) -> Variant:
	return null


## Matière (Blocks.sound_of) sous des pieds en `local`.
func matter_at(_local: Vector3) -> String:
	return ""


## Décalage des cellules vers l'origine du nœud.
func cell_offset() -> Vector3:
	return Vector3.ZERO


## Repère de ses cases, là où elle se verra à la fin de ce pas de physique.
func cells_transform() -> Transform3D:
	return next_transform * sway * Transform3D(Basis.IDENTITY, cell_offset())


## Où se voit, dans le monde, ce qui est en `local` de son repère.
func shown_at(local: Vector3) -> Vector3:
	return global_transform * (sway * local)


## Ce dont la houle écarte de sa place ce qui est en `local` de son repère (monde).
func lift_at(local: Vector3) -> Vector3:
	return global_basis * (sway * local - local)


## Vrai si les collisions se fusionnent en grandes boîtes.
func _merges_boxes() -> bool:
	return true


## Vrai si le dessin est assez simple pour se faire tout de suite.
func _draws_at_once() -> bool:
	return false


## Donne ses blocs à la structure. Les collisions changent tout de suite ; le
## dessin (maillage, fumée des feux) suit quelques images après, calculé dans un
## thread : une cabane et son toit de mousse demandent plus qu'une image.
func set_structure(p_structure: BlockStructure, p_revision := 0) -> void:
	structure = p_structure
	revision = p_revision
	var shapes: Array[Node] = []
	for cs in structure.build_collision_shapes(_merges_boxes()):
		cs.position += cell_offset()
		shapes.append(cs)
	_replace(_solid, shapes, self)
	_next = structure.drawing()
	if _draws_at_once() and _task < 0:
		_next.prepare()
		_show(_next)
		_next = null


func _process(_delta: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_show(_drawing) # même si un bloc a changé depuis : en bâtissant vite, on voit ce qu'on bâtit
		_drawing = null
	if _next != null:
		_drawing = _next
		_next = null
		_task = WorkerThreadPool.add_task(_drawing.prepare)


## Vrai si ce qu'on voit est bien ses blocs (aucun dessin en cours).
func is_drawn() -> bool:
	return _task < 0 and _next == null


func _show(drawing: BlockStructure.Drawing) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = drawing.mesh()
	mesh_instance.position = cell_offset()
	var nodes: Array[Node] = [mesh_instance]
	var sills := drawing.sills()
	if sills != null:
		sills.position = cell_offset()
		nodes.append(sills)
	for at in drawing.hearths():
		var smoke := VisualSettings.allure().fumee(at + cell_offset())
		if smoke != null:
			nodes.append(smoke)
	_replace(_seen, nodes, afloat)


## Met les nœuds `fresh`, sous `parent`, à la place de ceux de `list`.
func _replace(list: Array[Node], fresh: Array[Node], parent: Node) -> void:
	for node in list:
		parent.remove_child(node)
		node.queue_free()
	list.assign(fresh)
	for node in fresh:
		parent.add_child(node)


## Transformation d'une structure placée en `pos` avec le cap `yaw`.
static func transform_at(pos: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), pos)


## Vitesse (blocs/s) à laquelle on la voit aller de l'avant ; négative : elle recule.
func headway_seen() -> float:
	return -_velocity.dot(global_basis.z)


## Vitesse (monde, blocs/s) à ce pas du point `at` de la structure : ce que garde
## un passager qui saute. Compté depuis elle, jamais depuis l'origine du monde : à mille
## blocs de là, l'arrondi ferait glisser sans fin qui se tient sur un radeau immobile.
func velocity_at(at: Vector3) -> Vector3:
	var arm := at - _from
	return _velocity + (arm.rotated(Vector3.UP, _spin / Engine.physics_ticks_per_second) - arm) * Engine.physics_ticks_per_second


## Ce qui manque à la physique de Godot pour porter celui qui est debout en `at` :
## elle a un pas de retard, et en virage il glisserait sans fin vers l'extérieur.
func carry_lag_at(at: Vector3) -> Vector3:
	return velocity_at(at) - _late_velocity - Vector3(0.0, _late_spin, 0.0).cross(at - global_position)


## Où elle va, reçu du serveur. Un placement plus ancien que le dernier reçu est
## ignoré (faux) ; un plus récent la fait sauter à sa place.
func _move_to(pos: Vector3, yaw: float, placement: int, snap: bool) -> bool:
	if placement < _placement:
		return false
	if placement > _placement:
		snap = true
		_placement = placement
	_target_position = pos
	_target_yaw = yaw
	_time_left = WS.RAFT_GLIDE
	if snap or not _has_state:
		_put(_target_position, _target_yaw)
	_has_state = true
	return true


## Placée d'un coup. Avec sync_to_physics, AnimatableBody3D annule une
## position donnée par le code hors du pas de physique (cas des RPC) :
## le radeau reviendrait à l'ancienne place puis glisserait jusqu'à la
## nouvelle en emportant ses passagers. On coupe donc la synchronisation
## et on ne la remet qu'après deux pas de physique (_is_settling). Le moteur
## physique déduirait aussi une vitesse énorme du saut et l'appliquerait aux
## joueurs debout dessus : on coupe les collisions pendant ces deux pas.
func _put(pos: Vector3, yaw: float) -> void:
	if _resync_frames == 0:
		_collision_layer_saved = collision_layer
	collision_layer = 0
	sync_to_physics = false
	next_transform = transform_at(pos, yaw)
	global_transform = next_transform
	_from = pos
	_velocity = Vector3.ZERO
	_spin = 0.0
	_late_velocity = Vector3.ZERO
	_late_spin = 0.0
	_resync_frames = 2


## Un pas de physique de plus depuis _put : vrai tant qu'elle ne bouge pas encore.
func _is_settling() -> bool:
	if _resync_frames == 0:
		return false
	_resync_frames -= 1
	if _resync_frames == 0:
		sync_to_physics = true
		collision_layer = _collision_layer_saved
	return true


## Un pas de physique de `delta` secondes, de là où elle est à `pos` : ses passagers la
## suivent.
func _go(pos: Vector3, yaw: float, delta: float) -> void:
	var from := global_position
	var from_yaw := global_rotation.y
	next_transform = transform_at(pos, yaw)
	global_transform = next_transform
	_from = from
	_late_velocity = _velocity
	_late_spin = _spin
	_velocity = (pos - from) / delta
	_spin = angle_difference(from_yaw, yaw) / delta


func _physics_process(delta: float) -> void:
	if not _has_state or _is_settling():
		return
	# Droit vers la place reçue, à vitesse constante, pour y être un peu après
	# l'arrivée de l'état suivant : elle ne s'arrête pas entre deux états, et ne
	# dépasse jamais le dernier.
	var part := clampf(delta / _time_left, 0.0, 1.0) if _time_left > 0.0 else 1.0
	_time_left -= delta
	_go(global_position.lerp(_target_position, part), lerp_angle(global_rotation.y, _target_yaw, part), delta)
