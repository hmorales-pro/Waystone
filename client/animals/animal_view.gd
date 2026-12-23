class_name AnimalView
extends Node3D
## Une bête telle qu'on la voit (jalon 10) : elle suit en douceur la position
## reçue dans les instantanés (AnimalField), ses pieds recollés au sol que voit
## ce client. Affichage seulement : ni collision, ni règle.
##
## Corps en pièces rigides (AnimalMesh, dans le style de la partie), animé par
## AnimalMotion d'après son activité et la vitesse à laquelle on la voit
## avancer. Seules les plus proches ont ces pièces (« near », AnimalField) : les
## autres sont dessinées toutes ensemble, figées, par AnimalFar. Une espèce
## inconnue a la silhouette neutre de sa définition par défaut.
##
## Origine : au sol, entre ses pieds. L'avant est vers -z (cap 0), comme un
## radeau.

## Écarts de hauteur essayés pour trouver le sol, du plus proche au plus loin
## (au plus WS.ANIMAL_FOOT_PROBE).
const PROBE_ORDER: Array[int] = [0, 1, -1, 2, -2]
## Horloge des animations (s) : décalage d'un numéro de bête au suivant, et durée
## avant de repartir de zéro.
const CLOCK_SPREAD := 1.37
const CLOCK_WRAP := 3600.0
## Boîte qui dit si elle est à l'écran, au large de son corps (sauts, pattes).
const NOTIFIER_MARGIN := 1.0
## Une attitude moins présente que cela n'est plus calculée.
const WEIGHT_MIN := 0.02
## Une bête couchée au loin garde sa pose figée, debout, les pattes dans le sol :
## part de leur longueur enfoncée.
const FAR_LIE_SINK := 0.86

var net_id := 0
var generation := 0
var species_key := ""
var def := {}
## Monde de ce client (sol) ; null : la hauteur reçue (tests).
var world: World
## Dernier état reçu.
var target := Vector3.ZERO
var target_yaw := 0.0
var activity := AnimalBrain.Activity.REST
var flags := 0
## Secondes depuis le dernier état ; vrai si elle s'efface (sans nouvelles, ou
## remplacée).
var age := 0.0
var leaving := false
## Attitude montrée (AnimalMotion.choose_state), et la pose qui en résulte,
## fondus compris (tests).
var state := AnimalMotion.State.STAND
var shown_pose := {}
## Mesures du corps (AnimalMesh.measures).
var shape := {}
## Dessinée en détail, pièce par pièce, et animée ; sinon par AnimalFar.
var near := false
## Projette son ombre (de près seulement).
var shadow := false
## Part visible, de 0 (effacée) à 1.
var alpha := 0.0
## Vitesse à laquelle on la voit avancer (blocs/s, lissée).
var speed := 0.0
## Combien de fois son corps a été animé (tests).
var poses_made := 0
## Visée par le joueur (set_aimed).
var aimed := false
## Secondes depuis sa dernière bouffée de poils ou de plumes (AnimalField.puff).
var since_puff := INF

var _has_state := false
## Position lissée, avant d'être recollée au sol ; hauteur du sol sous elle
## (NAN : aucun, on garde la hauteur reçue) et hauteur où elle va, la marche
## qu'elle s'apprête à monter comprise.
var _smooth := Vector3.ZERO
var _ground := NAN
var _step := NAN
var _ground_y := 0.0
## Colonnes cherchées : sous elle, et juste devant elle.
var _probe_valid := false
var _probe_cell := Vector3i.ZERO
var _probe_ahead := Vector3i.ZERO
## Le corps : son nœud, ses pièces (nom -> MeshInstance3D), faits la première
## fois qu'on la voit de près.
var _body: Node3D
var _parts := {}
var _notifier: VisibleOnScreenNotifier3D
var _gait := AnimalMotion.Gait.WALK
## Poids de chaque attitude (leur somme vaut 1), et depuis combien de temps elle
## a commencé (chacune le sien : celle qui s'efface finit son geste) ; phase du
## pas ; cycles faits, et bond hors de l'eau pendant celui-ci ; horloge (décalée
## d'une bête à l'autre : un troupeau ne respire pas d'un seul souffle).
var _weights := PackedFloat32Array()
var _since := PackedFloat32Array()
var _phase := 0.0
var _cycle := 0
var _leaping := false
var _clock := 0.0

static var _aim_material: StandardMaterial3D


func setup(p_net_id: int, p_generation: int, p_species_key: String, p_world: World = null) -> void:
	net_id = p_net_id
	generation = p_generation
	species_key = p_species_key
	def = Animals.species(species_key)
	world = p_world
	name = "Bete_%d_%d" % [net_id, generation]
	shape = AnimalMesh.measures(def)
	_gait = AnimalMotion.gait_of(def)
	_clock = fposmod(net_id * CLOCK_SPREAD, CLOCK_WRAP)
	_phase = fposmod(_clock, TAU)
	_cycle = net_id
	_weights.resize(AnimalMotion.State.size())
	_since.resize(AnimalMotion.State.size())
	visible = false


## Nouvel état reçu.
func set_state(s: AnimalSnapshot.State) -> void:
	age = 0.0
	target = s.pos
	target_yaw = s.yaw
	flags = s.flags
	activity = clampi(s.activity, 0, AnimalBrain.Activity.size() - 1) as AnimalBrain.Activity
	# Premier état, ou saut trop grand : on y va directement.
	if not _has_state or _smooth.distance_to(target) > WS.ANIMAL_SNAP_DISTANCE:
		_smooth = target
		rotation.y = target_yaw
		_probe_valid = false
		_ground = NAN # celui d'avant le saut
		_place(1.0)
		speed = 0.0
	if not _has_state:
		_has_state = true
		_enter(AnimalMotion.choose_state(0.0, activity, _gait))
		_settle_state()
	if _parts.has(AnimalMesh.GIFT):
		(_parts[AnimalMesh.GIFT] as Node3D).visible = has_gift()


## Fait avancer l'affichage de `delta` secondes. `in_range` : assez près de la
## caméra pour être dessinée ; au loin, une fois effacée, elle n'est ni recollée
## au sol ni dessinée. Faux quand elle a fini de s'effacer.
func advance(delta: float, in_range: bool) -> bool:
	since_puff += delta
	var fade := delta / WS.ANIMAL_FADE_SECONDS
	var was := alpha
	alpha = move_toward(alpha, 0.0 if leaving or not in_range else 1.0, fade)
	visible = alpha > 0.0
	if near and alpha != was:
		_fade_parts()
	if leaving and alpha <= 0.0:
		return false
	var t := 1.0 - exp(-WS.ANIMAL_SMOOTHING * delta)
	var before := _smooth
	_smooth = _smooth.lerp(target, t)
	if delta > 0.0:
		var pace := Vector2(_smooth.x - before.x, _smooth.z - before.z).length() / delta
		speed = lerpf(speed, pace, 1.0 - exp(-WS.ANIMAL_SPEED_SMOOTHING * delta))
	rotation.y = lerp_angle(rotation.y, target_yaw, t)
	if in_range or visible:
		_probe()
	else:
		# Pas dessinée : la hauteur reçue. Le sol sera cherché à son retour, là
		# où elle sera.
		_ground = NAN
		_probe_valid = false
	_place(1.0 - exp(-WS.ANIMAL_FOOT_SMOOTHING * delta))
	_animate(delta)
	return true


## Un bloc a changé : le sol est à chercher de nouveau.
func forget_ground() -> void:
	_probe_valid = false


func is_wary() -> bool:
	return flags & AnimalSnapshot.FLAG_WARY != 0


## Vrai si elle a un présent prêt pour ce joueur.
func has_gift() -> bool:
	return flags & AnimalSnapshot.FLAG_GIFT != 0


## Vrai si elle suit ce joueur (il l'a nourrie).
func follows() -> bool:
	return flags & AnimalSnapshot.FLAG_FOLLOWS != 0


## Peut-on la viser ? Dessinée, et pas en train de s'effacer.
func can_be_aimed() -> bool:
	return visible and not leaving


## Visée : elle s'éclaircit un peu (WS.ANIMAL_AIM_LIGHTEN), affichage seul ;
## c'est l'aide du HUD qui la nomme.
func set_aimed(on: bool) -> void:
	if on == aimed:
		return
	aimed = on
	for piece: String in _parts:
		(_parts[piece] as GeometryInstance3D).material_overlay = _shared_aim_material() if on else null


# --- Le corps -------------------------------------------------------------------------------

## De près (en pièces, animée) ou de loin (AnimalFar la dessine).
func set_near(on: bool) -> void:
	if on == near:
		return
	near = on
	if on and _body == null:
		_make_parts()
	if _body != null:
		_body.visible = on
	if on:
		_fade_parts()
		_settle_state()
		_pose()


func set_shadow(on: bool) -> void:
	if on == shadow:
		return
	shadow = on
	for piece: String in _parts:
		(_parts[piece] as GeometryInstance3D).cast_shadow = _shadow_mode()


## Pièces affichées en ce moment (présent compris s'il est prêt).
func parts_shown() -> int:
	var n := 0
	for piece: String in _parts:
		n += int((_parts[piece] as Node3D).visible)
	return n if near else 0


## Pièce `piece` de son corps, ou null (pas de près, ou l'espèce n'en a pas).
func part(piece: String) -> MeshInstance3D:
	return _parts.get(piece) if near else null


## Sa place pour AnimalFar : réduite tant qu'elle apparaît ou s'efface (un
## MultiMesh n'a pas de transparence par instance) ; couchée, les pattes
## enfoncées ; une bête qui nage, à fleur d'eau.
func far_transform() -> Transform3D:
	var y := 0.0
	if state == AnimalMotion.State.LIE:
		y = -float(shape["legs"]) * FAR_LIE_SINK
	if _gait == AnimalMotion.Gait.SWIM:
		y = Animals.body_lift(def)
	return Transform3D(basis.orthonormalized().scaled_local(Vector3.ONE * maxf(smoothstep(0.0, 1.0, alpha), 0.001)),
		position + Vector3(0, y, 0))


func _shadow_mode() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _make_parts() -> void:
	var midpoly := VisualSettings.midpoly()
	var meshes := AnimalMesh.pieces(def, midpoly)
	_body = Node3D.new()
	_body.name = "Corps"
	add_child(_body)
	for piece: String in meshes:
		var node := MeshInstance3D.new()
		node.name = piece
		node.mesh = meshes[piece]
		node.cast_shadow = _shadow_mode()
		_parts[piece] = node
		if piece != AnimalMesh.GIFT:
			_body.add_child(node)
	if _parts.has(AnimalMesh.GIFT):
		var gift: Node3D = _parts[AnimalMesh.GIFT]
		(_parts[AnimalMesh.gift_on(def, midpoly)] as Node3D).add_child(gift)
		gift.visible = has_gift()
	_notifier = VisibleOnScreenNotifier3D.new()
	var size: Vector3 = def["size"]
	var reach := maxf(size.x, size.z) * NOTIFIER_MARGIN
	_notifier.aabb = AABB(Vector3(-reach, -size.y * 0.5, -reach), Vector3(reach * 2.0, size.y * 3.0, reach * 2.0))
	add_child(_notifier)
	if aimed:
		aimed = false
		set_aimed(true)


func _fade_parts() -> void:
	for piece: String in _parts:
		(_parts[piece] as GeometryInstance3D).transparency = 1.0 - alpha


## Change d'attitude ; la précédente s'efface en fondu. Celle qui revient avant
## d'être effacée reprend son geste où il en était, sans à-coup.
func _enter(next: AnimalMotion.State) -> void:
	if next != state and _weights[next] <= WEIGHT_MIN:
		_since[next] = 0.0
	state = next


## L'attitude du moment, sans fondu.
func _settle_state() -> void:
	_weights.fill(0.0)
	_weights[state] = 1.0


func _animate(delta: float) -> void:
	_clock = fposmod(_clock + delta, CLOCK_WRAP)
	for i in _since.size():
		_since[i] += delta
	_enter(AnimalMotion.choose_state(speed, activity, _gait, AnimalMotion.is_moving(state), _leaping))
	_phase += AnimalMotion.phase_step(state, speed, delta, shape)
	if _phase >= TAU:
		_phase = fposmod(_phase, TAU)
		_cycle += 1
		_leaping = AnimalMotion.leaps(speed, _cycle, shape)
	if not near or not visible or not _is_on_screen():
		_settle_state()
		return
	var k := 1.0 - exp(-WS.ANIMAL_STATE_BLEND * delta)
	for i in _weights.size():
		_weights[i] = lerpf(_weights[i], 1.0 if i == state else 0.0, k)
	_pose()


func _is_on_screen() -> bool:
	# Sans affichage (tests), rien n'est jamais « à l'écran » : tout est animé.
	return DisplayServer.get_name() == "headless" or _notifier.is_on_screen()


func _pose() -> void:
	shown_pose = {}
	for i in _weights.size():
		if _weights[i] > WEIGHT_MIN:
			AnimalMotion.add(shown_pose, AnimalMotion.pose(i as AnimalMotion.State, _clock, _since[i], _phase, shape), _weights[i])
	AnimalMotion.apply(shown_pose, shape, _body, _parts)
	poses_made += 1


# --- Le sol ---------------------------------------------------------------------------------


## Pose le corps : le sol trouvé, suivi de la part `t` (vite, mais en douceur :
## une marche se monte), jamais plus de WS.ANIMAL_FOOT_SINK bloc dans le bloc
## qui la porte ; sans sol, la hauteur reçue, lissée.
func _place(t: float) -> void:
	if is_nan(_ground):
		_ground_y = _smooth.y
	elif world != null and is_instance_valid(world) and world.relief != null:
		# Relief sans cubes : les pieds suivent le sol dessiné, pas la grille.
		_ground_y = lerpf(_ground_y, world.relief.montre_y(_smooth.x, _smooth.z, _ground), minf(1.0, t * 2.0))
	else:
		_ground_y = maxf(lerpf(_ground_y, _step, t), _ground - WS.ANIMAL_FOOT_SINK)
	position = Vector3(_smooth.x, _ground_y, _smooth.z)


## Sol sous ses pieds, là où on la voit, et dans la colonne où elle va, à
## WS.ANIMAL_FOOT_AHEAD bloc : une marche se monte avant le bord du bloc, pas
## une fois dedans. Cherché de nouveau seulement quand elle change de colonne ou
## de hauteur, ou qu'un bloc a changé. Une bête qui nage n'en a pas.
func _probe() -> void:
	if world == null or not is_instance_valid(world) or not world.is_ready_for_play() or def["moves"] == "swim":
		_ground = NAN
		return
	var way := Vector2(target.x - _smooth.x, target.z - _smooth.z).limit_length(WS.ANIMAL_FOOT_AHEAD)
	var cell := Vector3i(floori(_smooth.x), roundi(_smooth.y), floori(_smooth.z))
	var ahead := Vector3i(floori(_smooth.x + way.x), cell.y, floori(_smooth.z + way.y))
	if _probe_valid and cell == _probe_cell and ahead == _probe_ahead:
		return
	_probe_valid = true
	_probe_cell = cell
	_probe_ahead = ahead
	var is_solid := func(p: Vector3i) -> bool: return Blocks.is_solid(world.get_block(p))
	_ground = find_ground(cell, is_solid)
	# Plus haut qu'une marche : un mur dont elle coupe le coin (le lissage ne
	# suit pas exactement son chemin), elle n'y monte pas.
	if _ground > cell.y + WS.ANIMAL_MAX_STEP_UP:
		_ground = NAN
	_step = _ground
	if ahead != cell and not is_nan(_ground):
		var next := find_ground(ahead, is_solid)
		if next > _ground and next <= _ground + WS.ANIMAL_MAX_STEP_UP:
			_step = next


## Hauteur du sol (le dessus d'un bloc plein, libre au-dessus) la plus proche
## de `cell.y` dans la colonne de `cell`, à WS.ANIMAL_FOOT_PROBE blocs au plus,
## ou NAN. `is_solid` : Callable(Vector3i) -> bool.
static func find_ground(cell: Vector3i, is_solid: Callable) -> float:
	for dy in PROBE_ORDER:
		if absi(dy) > WS.ANIMAL_FOOT_PROBE:
			continue
		var p := cell + Vector3i(0, dy, 0)
		if is_solid.call(p + Vector3i.DOWN) and not is_solid.call(p):
			return float(p.y)
	return NAN


## Voile blanc par-dessus la bête visée. Par bête (material_overlay) : le
## matériau du corps est partagé par toutes.
static func _shared_aim_material() -> StandardMaterial3D:
	if _aim_material == null:
		_aim_material = StandardMaterial3D.new()
		_aim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_aim_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_aim_material.albedo_color = Color(1, 1, 1, WS.ANIMAL_AIM_LIGHTEN)
	return _aim_material
