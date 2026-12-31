class_name Boots
extends RefCounted
## Les bottes de marche (jalon 11, lot 11c) : en poussant contre une marche d'un bloc, on la
## monte sans appuyer sur Espace. C'est un saut que le jeu fait à la place du joueur, jamais
## plus haut que le sien : elles ne mènent donc nulle part où l'on n'irait pas sans elles.
##
## La marche se cherche avec le corps lui-même (test_move, comme Hoist), contre ce qui
## l'arrête vraiment : sol montré ou cubes, ouvrages, pont d'un radeau. Elles ne sautent pas
## par-dessus un bord : au-delà de la marche, il faut encore du sol. Une pente où l'on tient
## n'est pas une marche, si raide soit-elle : on la monte en marchant.

## Jusqu'où, devant soi, on touche la marche ; de combien on avance dessus ; et ce qu'il doit
## y avoir de sol au-delà (blocs).
const TOUCH := 0.2
const OVER: Array[float] = [0.45, 0.7, 0.95]
const BEYOND := 1.4
## Marche la plus basse (en dessous, on la monte en marchant) et la plus haute (blocs) ; et de
## combien le saut la dépasse.
const LEAST := 0.3
const MOST := 1.1
const ABOVE := 0.12
## De combien on entre dans ce qu'on touche pour lire son bloc.
const INSIDE := 0.1
## On pousse contre elle depuis tout ce temps (s) : on ne saute pas pour l'avoir frôlée.
const PUSH_SECONDS := 0.08
## Ce que Godot accorde à la pente où l'on tient (CharacterBody3D, radians) : au-delà, un mur.
const FLOOR_SLACK := 0.01
## Au-delà de la marche, le sol n'est pas plus bas que cela sous les pieds (blocs).
const DROP := 1.1
## Et pas plus bas que cela sous la mer.
const WET := 0.3

## Le joueur les laisse faire (case de « Sur moi », options du profil).
var on := true
var _push := 0.0


## Vitesse vers le haut à donner à `body`, qui a les pieds au sol et va vers `dir` (à plat,
## longueur 1, nul : il ne pousse pas) ; 0 : rien à monter. Elle remplace celle qu'il a, comme
## un saut : ajoutée, elle grandirait d'un saut à l'autre.
func lift(body: CharacterBody3D, dir: Vector3, delta: float, world: World = null) -> float:
	_push = _push + delta if on and dir != Vector3.ZERO and _is_stopped(body, dir) else 0.0
	if _push < PUSH_SECONDS:
		return 0.0
	var rise := rise_to(body, dir, world)
	if rise <= 0.0:
		return 0.0
	_push = 0.0
	return minf(sqrt(2.0 * WS.PLAYER_GRAVITY * (rise + ABOVE)), WS.PLAYER_JUMP_VELOCITY)


## Vrai si quelque chose arrête `body`, allant vers `dir` : un mur, jamais un sol où il tient ;
## contre une marche arrondie, cela va et vient, et c'est de n'avancer plus, ni devant soi ni
## vers le haut, qui le dit.
static func _is_stopped(body: CharacterBody3D, dir: Vector3) -> bool:
	for i in body.get_slide_collision_count():
		var n := body.get_slide_collision(i).get_normal()
		if n.y < cos(body.floor_max_angle + FLOOR_SLACK) and n.dot(dir) < -WS.HOIST_ASKEW:
			return true
	var v := body.get_real_velocity()
	return Vector2(v.dot(dir), maxf(v.y, 0.0)).length() < WS.PLAYER_WALK_SPEED * 0.5


## Hauteur de la marche devant `body` ; 0 : aucune qui se monte.
static func rise_to(body: CharacterBody3D, dir: Vector3, world: World = null) -> float:
	var at := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(at, dir * TOUCH, hit):
		return 0.0
	var n := hit.get_normal()
	var straight := Vector3(-n.x, 0.0, -n.z).normalized()
	if straight.dot(dir) < WS.HOIST_ASKEW:
		return 0.0
	var near := hit.get_travel()
	var up := Vector3.UP * (MOST + ABOVE)
	if body.test_move(at, up):
		return 0.0 # le plafond
	for way: Vector3 in [dir, straight]: # abordée de biais, ou entre deux parois
		var rise := _rise(body, at, way, Vector3(near.x, 0.0, near.z), up, world)
		if rise > 0.0:
			return rise
	return 0.0


## Monté de `up`, le dessus de la marche vers `way`, de plus en plus loin : une marche creusée
## est arrondie, il commence après son bord.
static func _rise(body: CharacterBody3D, at: Transform3D, way: Vector3, near: Vector3, up: Vector3, world: World) -> float:
	var hit := KinematicCollision3D.new()
	var raised := at.translated(up)
	for far in OVER:
		if body.test_move(raised, near + way * far):
			return 0.0 # un mur plus haut
		var there := raised.translated(near + way * far)
		if not body.test_move(there, -up + Vector3.UP * LEAST, hit) or hit.get_normal().y < cos(body.floor_max_angle):
			continue
		var feet := there.origin + hit.get_travel()
		# Ce que le corps touche, un peu à l'intérieur : de biais, ce n'est pas sous son milieu.
		if _is_step(hit.get_collider(), hit.get_position() - hit.get_normal() * INSIDE, world) and _goes_on(body, Transform3D(at.basis, feet), way, at.origin.y):
			return feet.y - at.origin.y
		return 0.0
	return 0.0


## Vrai si l'on y monte : du sol ou un bloc de construction, pas un meuble (établi, feu,
## lit…), dont on s'approche pour s'en servir.
static func _is_step(on_what: Object, at: Vector3, world: World) -> bool:
	if on_what is TurtleBody: # un dos n'a pas de marche, et la grille n'y a que de l'eau
		return false
	var raft := on_what as Raft
	if raft != null:
		var cell := Vector3i((raft.to_local(at) - raft.cell_offset()).floor())
		return Blocks.is_step(raft.shape.cells.get(cell, Blocks.AIR))
	return world == null or Blocks.is_step(world.get_block(Vector3i(at.floor())))


## Vrai si le sol continue au-delà : ni le vide, ni l'eau d'un bord de radeau.
static func _goes_on(body: CharacterBody3D, there: Transform3D, way: Vector3, from_y: float) -> bool:
	if body.test_move(there.translated(Vector3.UP * MOST), way * BEYOND):
		return true # un mur : on ne tombera pas
	var far := there.origin + way * BEYOND
	var low := maxf(from_y - DROP, minf(from_y, WS.SEA_LEVEL - WET))
	var q := PhysicsRayQueryParameters3D.create(far + Vector3.UP * MOST, Vector3(far.x, low, far.z), body.collision_mask, [body.get_rid()])
	return not body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
