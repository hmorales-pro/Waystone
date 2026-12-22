class_name AnimalView
extends MeshInstance3D
## Une bête telle qu'on la voit (jalon 10) : elle suit en douceur la position
## reçue dans les instantanés (AnimalField), ses pieds recollés au sol que voit
## ce client. Affichage seulement : ni collision, ni règle.
##
## Corps provisoire en boîtes (étape 4 du jalon 10), une par pièce, fondues
## dans un seul maillage gardé par espèce et par posture : taille, proportions
## et couleurs viennent des données de l'espèce ; une espèce inconnue a la
## silhouette neutre de sa définition par défaut. Les vrais corps et leurs
## animations viennent à l'étape 8.
##
## Origine : au sol, entre ses pieds. L'avant est vers -z (cap 0), comme un
## radeau.

## Attitudes dessinées : debout, tête basse (elle broute, elle mange), tête
## haute (alerte, sursaut, regard), couchée.
enum Pose { STAND, GRAZE, WATCH, LIE }

## Écarts de hauteur essayés pour trouver le sol, du plus proche au plus loin
## (au plus WS.ANIMAL_FOOT_PROBE).
const PROBE_ORDER: Array[int] = [0, 1, -1, 2, -2]
## Hauteur du corps couché, et de la tête selon l'attitude (parts de la
## hauteur de la bête).
const LIE_HEIGHT := 0.45
const HEAD_LOW := 0.12
const HEAD_LIE := 0.3
## Pattes : épaisseur, et part de leur longueur cachée dans le corps.
const LEG_THICKNESS := 0.16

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
var pose := Pose.STAND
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
var _alpha := 0.0

static var _meshes := {}
static var _material: StandardMaterial3D
static var _aim_material: StandardMaterial3D


func setup(p_net_id: int, p_generation: int, p_species_key: String, p_world: World = null) -> void:
	net_id = p_net_id
	generation = p_generation
	species_key = p_species_key
	def = Animals.species(species_key)
	world = p_world
	name = "Bete_%d_%d" % [net_id, generation]
	mesh = pose_mesh(def, pose)
	material_override = _shared_material()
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
	_has_state = true
	var wanted := pose_of(activity)
	if wanted != pose:
		pose = wanted
		mesh = pose_mesh(def, pose)


## Fait avancer l'affichage de `delta` secondes. `in_range` : assez près de la
## caméra pour être dessinée ; au loin, une fois effacée, elle n'est ni recollée
## au sol ni dessinée. Faux quand elle a fini de s'effacer.
func advance(delta: float, in_range: bool) -> bool:
	since_puff += delta
	var fade := delta / WS.ANIMAL_FADE_SECONDS
	_alpha = move_toward(_alpha, 0.0 if leaving or not in_range else 1.0, fade)
	transparency = 1.0 - _alpha
	visible = _alpha > 0.0
	if leaving and _alpha <= 0.0:
		return false
	var t := 1.0 - exp(-WS.ANIMAL_SMOOTHING * delta)
	_smooth = _smooth.lerp(target, t)
	rotation.y = lerp_angle(rotation.y, target_yaw, t)
	if in_range or visible:
		_probe()
	else:
		# Pas dessinée : la hauteur reçue. Le sol sera cherché à son retour, là
		# où elle sera.
		_ground = NAN
		_probe_valid = false
	_place(1.0 - exp(-WS.ANIMAL_FOOT_SMOOTHING * delta))
	return true


## Un bloc a changé : le sol est à chercher de nouveau.
func forget_ground() -> void:
	_probe_valid = false


func is_wary() -> bool:
	return flags & AnimalSnapshot.FLAG_WARY != 0


## Vrai si elle a un présent prêt pour ce joueur.
func has_gift() -> bool:
	return flags & AnimalSnapshot.FLAG_GIFT != 0


## Peut-on la viser ? Dessinée, et pas en train de s'effacer.
func can_be_aimed() -> bool:
	return visible and not leaving


## Visée : elle s'éclaircit un peu (WS.ANIMAL_AIM_LIGHTEN), affichage seul ;
## c'est l'aide du HUD qui la nomme.
func set_aimed(on: bool) -> void:
	if on == aimed:
		return
	aimed = on
	material_overlay = _shared_aim_material() if on else null


## Pose le corps : le sol trouvé, suivi de la part `t` (vite, mais en douceur :
## une marche se monte), jamais plus de WS.ANIMAL_FOOT_SINK bloc dans le bloc
## qui la porte ; sans sol, la hauteur reçue, lissée.
func _place(t: float) -> void:
	if is_nan(_ground):
		_ground_y = _smooth.y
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


# --- Corps provisoire -------------------------------------------------------------------

static func pose_of(p_activity: AnimalBrain.Activity) -> Pose:
	match p_activity:
		AnimalBrain.Activity.GRAZE, AnimalBrain.Activity.EAT:
			return Pose.GRAZE
		AnimalBrain.Activity.ALERT, AnimalBrain.Activity.STARTLE, AnimalBrain.Activity.LOOK, AnimalBrain.Activity.HAPPY:
			return Pose.WATCH
		AnimalBrain.Activity.LIE:
			return Pose.LIE
	return Pose.STAND


## Maillage de l'espèce `p_def` dans l'attitude `p_pose`, fait une seule fois.
static func pose_mesh(p_def: Dictionary, p_pose: Pose) -> ArrayMesh:
	var key := "%s/%d" % [p_def["key"], p_pose]
	if not _meshes.has(key):
		_meshes[key] = _build(boxes(p_def, p_pose))
	return _meshes[key]


## Boîtes du corps : [centre, taille, couleur], dans la boîte de l'espèce
## (« size » : largeur, hauteur, longueur), tête comprise.
static func boxes(p_def: Dictionary, p_pose: Pose) -> Array:
	var size: Vector3 = p_def["size"]
	var look: Dictionary = p_def["look"]
	var parts: Dictionary = look["proportions"]
	var coat: Color = look["coat"]
	var belly: Color = look["belly"]
	var accent: Color = look["accent"]
	var lying := p_pose == Pose.LIE
	# Parts de la hauteur : pattes, tronc, puis cou et tête au-dessus. Une bête
	# couchée ou qui nage n'a pas de pattes sous elle.
	var no_legs: bool = lying or p_def["moves"] == "swim"
	var head := clampf(size.z * float(parts["head"]), 0.08, size.y * 0.5)
	var legs := 0.0 if no_legs else clampf(size.y * 0.5 * float(parts["legs"]), 0.03, size.y * 0.5)
	var neck := size.y * 0.35 * minf(float(parts["neck"]), 1.0)
	var trunk := maxf(size.y - legs - neck - head * 0.5, size.y * 0.25)
	if lying:
		trunk = size.y * LIE_HEIGHT
	var trunk_length := maxf(size.z - head, size.z * 0.5)
	var back := legs + trunk
	var out := []
	var z0 := size.z * 0.5
	out.append([Vector3(0, legs + trunk * 0.6, z0 - trunk_length * 0.5), Vector3(size.x, trunk * 0.8, trunk_length), coat])
	out.append([Vector3(0, legs + trunk * 0.2, z0 - trunk_length * 0.5), Vector3(size.x * 0.9, trunk * 0.4, trunk_length * 0.94), belly])
	var head_y := size.y - head * 0.5
	match p_pose:
		Pose.STAND:
			head_y = lerpf(back, size.y - head * 0.5, 0.75)
		Pose.GRAZE:
			head_y = maxf(size.y * HEAD_LOW, head * 0.5)
		Pose.LIE:
			head_y = maxf(size.y * HEAD_LIE, head * 0.5)
	var head_z := -size.z * 0.5 + head * 0.5
	var chest := Vector3(0, legs + trunk * 0.7, z0 - trunk_length)
	var nape := Vector3(0, head_y, head_z)
	# Cou : une boîte qui joint le poitrail à la tête.
	var lo := chest.min(nape)
	var hi := chest.max(nape)
	out.append([(lo + hi) * 0.5, Vector3(size.x * 0.4, maxf(hi.y - lo.y, head * 0.5), maxf(hi.z - lo.z, head * 0.5)), coat])
	out.append([nape, Vector3(minf(head, size.x), head * 0.8, head), coat])
	# Une marque de la couleur d'accent au-dessus de la tête (bois, huppe…) et
	# la queue : de quoi reconnaître l'espèce et voir où elle regarde.
	out.append([nape + Vector3(0, head * 0.5, head * 0.1), Vector3(minf(head, size.x) * 0.7, head * 0.3, head * 0.4), accent])
	var tail := size.z * float(parts["tail"])
	if tail > 0.01:
		out.append([Vector3(0, legs + trunk * 0.8, z0 + tail * 0.5), Vector3(size.x * 0.25, trunk * 0.25, tail), accent])
	if not no_legs:
		var w := maxf(size.x * LEG_THICKNESS, 0.03)
		var two_legs: bool = p_def["body"] == "waystone:walker_bird"
		for x: float in [-1.0, 1.0]:
			for z: float in ([0.5] if two_legs else [0.12, 0.88]):
				out.append([Vector3(x * (size.x * 0.5 - w), legs * 0.5, z0 - trunk_length * z), Vector3(w, legs + 0.02, w), accent.darkened(0.25)])
	return out


static func _build(list: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Array in list:
		_add_box(st, e[0], e[1], e[2])
	return st.commit()


## Une boîte à faces plates, triangles dans le sens des aiguilles d'une montre
## vus de dehors.
static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := n.cross(u)
			var c := center + n * size * 0.5
			var du := u * size * 0.5
			var dv := v * size * 0.5
			for p: Vector3 in [c - du - dv, c + du + dv, c + du - dv, c - du - dv, c - du + dv, c + du + dv]:
				st.set_color(color)
				st.set_normal(n)
				st.add_vertex(p)


static func _shared_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = WS.STYLE_ROUGHNESS
	return _material


## Voile blanc par-dessus la bête visée. Par bête (material_overlay) : le
## matériau du corps est partagé par toutes.
static func _shared_aim_material() -> StandardMaterial3D:
	if _aim_material == null:
		_aim_material = StandardMaterial3D.new()
		_aim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_aim_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_aim_material.albedo_color = Color(1, 1, 1, WS.ANIMAL_AIM_LIGHTEN)
	return _aim_material
