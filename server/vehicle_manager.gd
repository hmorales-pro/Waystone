class_name VehicleManager
extends RefCounted
## Radeaux côté serveur : c'est ici qu'ils existent vraiment (position, cap,
## barreur). Les nœuds Raft chez les joueurs ne font qu'afficher l'état envoyé.
##
## Règles :
## - un radeau par joueur pour l'instant (pas encore de fabrication) : l'appeler
##   à nouveau le déplace ;
## - il ne se pose et n'avance que sur l'eau (sous tout son pont), là où rien
##   n'arrête ce qu'on y a bâti (RaftShape, RaftWaters) ;
## - un seul barreur, qui doit être à côté pour prendre la barre ;
## - on bâtit à bord selon RaftShape (la forme) et ce que l'eau et les autres
##   radeaux laissent (room_refusal) ; droits et inventaire : GameServer ;
## - aucun n'entre dans la place de la tortue-île, et elle écarte ceux qui sont sur sa route
##   (_island_gap, _make_way).
##
## Sauvegarde : rafts.json (où ils sont, format inchangé) et vehicles.json (leurs
## blocs, VehicleSave), réunis à l'ouverture (load_save puis load_vehicles).

class RaftData:
	var id := 0
	var owner_key := ""
	var owner_name := ""
	var position := Vector3.ZERO
	var yaw := 0.0
	var speed := 0.0
	var throttle := 0.0
	var turn := 0.0
	var driver_peer := 0
	var last_input_ms := 0
	## Numéro du placement : augmente à chaque appel du radeau. Les clients
	## ignorent un état plus ancien (les états partent en « unreliable » et
	## peuvent arriver après l'annonce d'un nouveau placement).
	var placement := 0
	## Depuis quand (ms) le barreur est trop loin, 0 s'il est à sa place.
	var driver_far_since_ms := 0
	## Champs de rafts.json que cette version ne connaît pas (version plus
	## récente du jeu) : réécrits tels quels.
	var extra := {}
	## Ses blocs, leur forme, et le nombre de fois où ils ont changé.
	var structure := Raft.make_structure()
	var shape := RaftShape.original()
	var revision := 0
	## Entrée de vehicles.json que ce jeu n'a pas su lire, {} sinon : gardée telle
	## quelle. Le radeau montre alors son pont d'origine et l'on n'y bâtit pas.
	var unread := {}
	## Champs de cette entrée que cette version ne connaît pas.
	var vehicle_extra := {}
	## Vitesse maximale à la rame (blocs/s) ; les voiles y ajoutent, vers l'avant.
	var max_speed := WS.RAFT_SPEED
	## RaftWaters.version au dernier pas où il était au large (RaftShape.area), -1 sinon.
	var open_water := -1
	var open_look := 0 # pas avant de regarder s'il y est
	## RaftWaters.version où l'on a vu qu'il tenait là où il est, -1 sinon (_can_free).
	var fits_since := -1
	## À l'ancre : il ne bouge pas d'un doigt. Il ne la lève qu'à la barre, et ne la garde
	## levée que si le barreur se laisse porter, le temps qu'il y a quelqu'un à bord. Rien de
	## cela ne se sauvegarde : un monde s'ouvre toujours avec ses radeaux à l'ancre.
	var anchored := true
	## À la dérive : vers où il file (blocs/s), où le courant le veut, quand le relire, et
	## depuis combien de temps il n'y a plus personne à bord.
	var flow := Vector2.ZERO
	var stream := Vector2.ZERO
	var look := 0.0
	var alone := 0.0
	## Les bases d'autrui où la barre a été lâchée : il a le droit d'en sortir, pas d'y revenir.
	var leaves: Array[Rect2] = []
	## Tant que la tortue-île est près de lui : elle l'écarte de sa route, c'est dit ; et elle
	## a fait demi-tour pour lui, elle ne s'arrête plus à cause de lui.
	var nudged := false
	var passed := false
	## Dernier état envoyé, et combien de fois encore (states_to_send).
	var sent: Array = []
	var sends_left := 0

	## Vrai si ce n'est plus le radeau simple : sa coque compte alors, et plus
	## seulement l'écart entre les centres.
	func has_grown() -> bool:
		return not shape.is_default

	func plan() -> Transform2D:
		return RaftShape.plan_at(position, yaw)

	func state() -> Array:
		return [id, position, yaw, driver_peer, placement, pace()]

	## Comment il avance (Raft.Pace) : ses voiles ne se gonflent que si le barreur va de
	## l'avant.
	func pace() -> int:
		if driver_peer == 0:
			return Raft.Pace.REST if anchored else Raft.Pace.DRIFT
		if throttle > 0.0 and shape.sails > 0:
			return Raft.Pace.SAIL
		return Raft.Pace.ROW if throttle != 0.0 or turn != 0.0 else Raft.Pace.REST

	## Vitesse (blocs/s) où le mène la consigne du barreur, sous ce vent.
	func wanted_speed(wind: Vector2) -> float:
		var boost := Wind.sail_boost(shape.sails, Wind.favor(wind, yaw)) if throttle > 0.0 else 0.0
		return throttle * (max_speed + boost)


var world: World
var waters: RaftWaters
var rafts := {} # id -> RaftData
## Vent du moment (Wind.at), posé par GameServer avant chaque pas.
var wind := Vector2.ZERO
## De même : l'heure du monde (le courant), et qui a quelqu'un à bord (id -> nombre).
var world_time := 0.0
var aboard := {}
## Ancres jetées depuis la dernière lecture : [id, raison ("" : rien à dire), qui est à
## l'eau (peer_id, 0 : personne)].
var moored: Array = []
var current: Current
## Où une dérive n'entre pas : (radeau) -> Array[Rect2], les bases des autres, vues de
## dessus (GameServer). Sans réponse : nulle part.
var kept := Callable()
## La tortue-île : {"moment": TurtleMoment, "soon": Transform3D}, posée avant chaque pas ; {}
## sans elle.
var island := {}
## Radeaux (ids) sur sa route et qui n'ont plus où aller, refaits à chaque pas ; et ceux qu'elle
## vient de pousser, à dire puis à vider.
var stuck: Array[int] = []
var pushed: Array[int] = []
var _next_id := 1
var _all_sent_ms := 0 # dernier envoi de tous les états, même immobiles
## Entrées de rafts.json que ce jeu ne sait pas lire (abîmées, version plus
## récente) : ni montrées ni perdues, réécrites telles quelles.
var _unread: Array = []
## De même pour vehicles.json : entrées (autres véhicules, abîmées), champs du
## fichier, et noms des blocs inconnus.
var _unread_vehicles: Array = []
var _vehicles_extra := {}
var _codec := VehicleSave.new()

## Champs d'un radeau lus par cette version (les autres : RaftData.extra).
const KNOWN_KEYS: Array[String] = ["id", "owner_key", "owner_name", "position", "yaw"]


func _init(p_world: World) -> void:
	world = p_world
	waters = RaftWaters.new(p_world)
	current = Current.new(p_world.shape) if p_world != null and p_world.shape != null else null


func get_raft(id: int) -> RaftData:
	return rafts.get(id)


func raft_of_owner(owner_key: String) -> RaftData:
	for id: int in rafts:
		if rafts[id].owner_key == owner_key:
			return rafts[id]
	return null


func raft_driven_by(peer_id: int) -> RaftData:
	for id: int in rafts:
		if rafts[id].driver_peer == peer_id:
			return rafts[id]
	return null


## États à envoyer maintenant à tous les joueurs (WS.PLAYER_SYNC_RATE fois par
## seconde) : ceux qui ont changé, le dernier plusieurs fois (un paquet perdu
## laisserait le radeau affiché à côté de sa place), et tous de temps en temps. Vide :
## rien à envoyer. Qui arrive les reçoit avec le monde.
func states_to_send(now_ms: int) -> Array:
	var all := now_ms - _all_sent_ms >= int(WS.VEHICLE_IDLE_RESEND * 1000.0)
	if all:
		_all_sent_ms = now_ms
	var out: Array = []
	for id: int in rafts:
		var r: RaftData = rafts[id]
		var state := r.state()
		if state != r.sent:
			r.sent = state
			r.sends_left = WS.VEHICLE_LAST_STATE_SENT
		if all or r.sends_left > 0:
			r.sends_left = maxi(r.sends_left - 1, 0)
			out.append(state)
	return out


## Vrai si un radeau placé là flotte : de l'eau sous chaque point du pont, et
## rien de plein à la hauteur de ses blocs. `shape` : sa forme (celle d'origine
## par défaut).
func can_float_at(pos: Vector3, yaw: float, shape: RaftShape = null) -> bool:
	return waters.fits(shape if shape != null else RaftShape.original(), pos, yaw, true)


## Donne au radeau `raft` les blocs `structure` (droits, inventaire et place :
## à vérifier avant).
func set_structure(raft: RaftData, structure: BlockStructure) -> void:
	raft.structure = structure
	raft.shape = RaftShape.of(structure.get_blocks())
	raft.revision += 1
	raft.open_water = -1
	raft.fits_since = -1


## Pourquoi le bloc `block_id` ne tiendrait pas dans la case `cell`, là où est le
## radeau, "" s'il y tient (RaftWaters.room_refusal, et les autres radeaux).
func room_refusal(raft: RaftData, cell: Vector3i, block_id := Blocks.PLANKS) -> String:
	var refusal := waters.room_refusal(raft.shape, cell, block_id, raft.position, raft.yaw)
	if refusal == "" and not island.is_empty():
		refusal = TurtleRules.raft_refusal(island["moment"], raft.shape, cell, raft.position, raft.yaw)
	if refusal != "":
		return refusal
	var hull := raft.shape.hull.merge(Rect2(RaftShape.point(Vector2i(cell.x, cell.z) * RaftShape.STEPS), Vector2.ONE))
	for id: int in rafts:
		var o: RaftData = rafts[id]
		if id == raft.id:
			continue
		var gap := RaftShape.hull_gap(hull, raft.plan(), o.shape.hull, o.plan())
		if gap < WS.RAFT_HULL_MARGIN and gap < RaftShape.hull_gap(raft.shape.hull, raft.plan(), o.shape.hull, o.plan()):
			return "trop près d'un autre radeau"
	return ""


## Cherche, en spirale autour de `center`, un point d'eau où un radeau tient
## cap au nord et peut avancer de `run` blocs. Renvoie null si rien trouvé.
## Sert aux tests et aux captures d'écran.
func find_open_water(center: Vector3, run: float) -> Variant:
	var step := 8
	for r in range(0, WS.WORLD_SIZE / 2, step):
		for i in range(-r, r + 1, step):
			for c: Vector2i in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
				var p := Vector3(floorf(center.x) + 0.5 + c.x, Raft.float_height(), floorf(center.z) + 0.5 + c.y)
				if can_float_at(p, 0.0) and can_float_at(p + Vector3(0, 0, -run), 0.0) \
						and can_float_at(p + Vector3(0, 0, -run / 2.0), 0.0):
					return p
	return null


## Vrai si un radeau de forme `shape` posé là serait trop près d'un autre que
## `except_id` : WS.RAFT_MIN_SPACING entre les centres et, dès que l'un des deux
## a grandi, WS.RAFT_HULL_MARGIN entre les coques. La tortue-île : _island_gap.
func _too_close_to_another(pos: Vector3, yaw: float, shape: RaftShape, except_id: int) -> bool:
	for id: int in rafts:
		var o: RaftData = rafts[id]
		if id == except_id:
			continue
		if Vector2(pos.x, pos.z).distance_to(Vector2(o.position.x, o.position.z)) < WS.RAFT_MIN_SPACING:
			return true
		if (o.has_grown() or not shape.is_default) \
				and RaftShape.hull_gap(shape.hull, RaftShape.plan_at(pos, yaw), o.shape.hull, o.plan()) < WS.RAFT_HULL_MARGIN:
			return true
	return false


const SUMMON_NO_WATER := "pas assez d'eau par ici pour le poser, même à côté : va au bord d'une eau plus large"
const SUMMON_WATER_AWAY := "il y a de l'eau pour lui un peu plus loin : approche-toi du bord"
const SUMMON_TOO_FAR := "l'eau est trop loin d'ici : approche-toi du bord, à %d blocs au plus"


## Le joueur appelle son radeau sur l'eau en `point` (cap `yaw`), ramené à
## WS.RAFT_SUMMON_REACH de ses yeux ; s'il n'y tient pas, il se pose au plus près.
## `bodies` : pieds de tous les joueurs, il ne se pose sur personne. Renvoie "", le
## radeau et vrai s'il a fallu le poser nettement ailleurs, ou la raison du refus.
func summon(player: ServerPlayer, point: Vector3, yaw: float, bodies := PackedVector3Array()) -> Array:
	if not point.is_finite() or not is_finite(yaw):
		return ["position invalide", null, false]
	var eye := player.eye_position()
	var down := absf(eye.y - WS.SEA_LEVEL)
	if down > WS.RAFT_SUMMON_REACH:
		return [SUMMON_TOO_FAR % roundi(WS.RAFT_SUMMON_REACH), null, false]
	var out := Vector2(point.x - eye.x, point.z - eye.z).limit_length(sqrt(WS.RAFT_SUMMON_REACH ** 2 - down * down))
	var asked := Vector3(eye.x + out.x, Raft.float_height(), eye.z + out.y)
	var raft := raft_of_owner(player.key)
	var shape := raft.shape if raft != null else RaftShape.original()
	# De son dos, il faut d'abord sortir d'elle et de ses nageoires : une maison va plus loin.
	var search := WS.RAFT_SUMMON_SEARCH + (WS.GREAT_TURTLE_BERTH if player.raft_id == WS.ABOARD_TURTLE else 0)
	var found := _mooring_near(shape, raft, asked, yaw, player.position, bodies, search)
	if found.is_empty():
		return [SUMMON_WATER_AWAY if waters.has_room_near(shape, player.position, WS.RAFT_SHORE_FAR) else SUMMON_NO_WATER, null, false]
	if raft == null:
		raft = RaftData.new()
		raft.id = _next_id
		_next_id += 1
		raft.owner_key = player.key
		raft.owner_name = player.nickname
		rafts[raft.id] = raft
	raft.position = found[0]
	raft.yaw = wrapf(found[1], -PI, PI)
	raft.speed = 0.0
	raft.anchored = true
	raft.open_water = -1
	raft.fits_since = waters.version
	raft.placement += 1
	return ["", raft, asked.distance_to(raft.position) > WS.RAFT_LENGTH]


## Plus aucun radeau là où sa tête et ses nageoires vont sortir ? Même tant qu'elle dort.
func island_is_clear() -> bool:
	if island.is_empty():
		return true
	var out := TurtleMoment.new()
	out.place = (island["moment"] as TurtleMoment).place
	out.awake = 1.0
	return not rafts.values().any(func(r: RaftData) -> bool:
		return _is_by_island(r) and TurtleRules.raft_gap(out, out.place, r.shape, r.position, r.yaw) < 0.0)


## Assez près de la tortue-île pour qu'elle compte, là où elle est ou bientôt ; `more` : ou
## d'autant plus loin (blocs).
func _is_by_island(r: RaftData, more := 0.0) -> bool:
	if island.is_empty():
		return false
	var far := r.shape.radius + WS.GREAT_TURTLE_BERTH + WS.GREAT_TURTLE_BRAKE + more
	return r.position.distance_squared_to((island["moment"] as TurtleMoment).place.origin) < far * far


## Place (blocs) entre elle, là où elle est, et un radeau de forme `shape` en `to`, cap `yaw` ;
## INF : pas de tortue, ou elle est loin.
func _island_gap(shape: RaftShape, to: Vector3, yaw: float) -> float:
	if island.is_empty():
		return INF
	var m: TurtleMoment = island["moment"]
	var far := shape.radius + WS.GREAT_TURTLE_BERTH + WS.RAFT_HULL_MARGIN
	return TurtleRules.raft_gap(m, m.place, shape, to, yaw) if to.distance_squared_to(m.place.origin) < far * far else INF


## Vrai si, en `to`, le radeau serait à moins d'un demi-bloc d'elle, et plus près qu'avant.
func _is_kept_by_island(r: RaftData, to: Vector3, yaw: float) -> bool:
	var gap := _island_gap(r.shape, to, yaw)
	return gap < WS.RAFT_HULL_MARGIN and gap < _island_gap(r.shape, r.position, r.yaw)


## Les écarts qui comptent pour lui céder la place : le plus petit, là où elle est et là où elle
## sera avant d'avoir pu s'arrêter.
func _way_gap(r: RaftData, to: Vector3) -> float:
	var m: TurtleMoment = island["moment"]
	var gap := TurtleRules.raft_gap(m, m.place, r.shape, to, r.yaw)
	return gap if island["soon"] == m.place else minf(gap, TurtleRules.raft_gap(m, island["soon"], r.shape, to, r.yaw))


## Il cède la place à la tortue-île : poussé dehors et de côté, tout doucement, cap, ancre et
## passagers inchangés. N'a-t-il plus où aller, il est dans `stuck`, et c'est elle qui s'arrête.
## Vrai s'il a bougé.
func _make_way(r: RaftData, delta: float) -> bool:
	if not _is_by_island(r):
		if not _is_by_island(r, WS.RAFT_LENGTH): # poussé jusqu'au bord, il ne l'apprend pas deux fois
			r.nudged = false
			r.passed = false
		return false
	var m: TurtleMoment = island["moment"]
	var gap := _way_gap(r, r.position)
	if gap >= WS.RAFT_HULL_MARGIN - PUSH_LEAST:
		return false
	# Elle s'éveille : la place de sa tête et de ses nageoires se libère plus vite.
	var speed := WS.GREAT_TURTLE_PUSH if m.awake in [0.0, 1.0] else WAKING_PUSH
	var far := minf(speed * delta, WS.RAFT_HULL_MARGIN - gap)
	var here := TurtleRules.raft_gap(m, m.place, r.shape, r.position, r.yaw) <= gap
	var way := _out_of_island(m, m.place if here else island["soon"], r.position)
	for aside in DRIFT_ASIDE:
		var side := way.rotated(aside) * far
		var step := Vector3(side.x, 0.0, side.y)
		if _way_gap(r, r.position + step) > gap and _shove(r, step):
			return true
	if not r.passed:
		stuck.append(r.id)
	return false


## Pousse le radeau `r` d'un pas ; un autre qui le retient s'écarte d'abord, du même pas. Jamais
## dans une rive, ni dans la base d'un autre. `behind` : ceux qui poussent. Vrai s'il a bougé.
func _shove(r: RaftData, step: Vector3, behind: Array[RaftData] = []) -> bool:
	var to := r.position + step
	if _is_kept_by_island(r, to, r.yaw) or not _floats_at(r, to, r.yaw) \
			or _kept_zones(r).any(func(zone: Rect2) -> bool:
				var after := _zone_gap(r, to, zone)
				return after < WS.RAFT_HULL_MARGIN and after < _zone_gap(r, r.position, zone)):
		return false
	var chain := behind.duplicate()
	chain.append(r)
	for id: int in rafts:
		var other: RaftData = rafts[id]
		if other != r and _is_kept_by(r, to, r.yaw, other) and (behind.has(other) or not _shove(other, step, chain)):
			return false
	r.position = to
	if not r.nudged and _is_by_island(r):
		r.nudged = true
		pushed.append(r.id)
	return true


## La tortue-île a fait demi-tour à cause d'eux. Un radeau pris entre elle et une rive l'est
## encore après : elle s'en va quand même, sinon elle tournerait là sans fin. Il ne perd rien.
func let_stuck_be() -> void:
	for id in stuck:
		(rafts[id] as RaftData).passed = true


## Vers où pousser ce qui est en `pos`, elle étant en `at` : dehors, par le bord le plus proche de
## son contour, et de côté ; droit devant elle, il serait poussé sans fin.
static func _out_of_island(m: TurtleMoment, at: Transform3D, pos: Vector3) -> Vector2:
	var line := TurtleRules.hull(m)
	var local := at.affine_inverse() * pos
	var p := Vector2(local.x, local.z)
	var out := Vector2.ZERO
	var best := -INF
	for i in line.size():
		var side := (line[(i + 1) % line.size()] - line[i]).normalized()
		side = Vector2(side.y, -side.x)
		if (p - line[i]).dot(side) > best:
			best = (p - line[i]).dot(side)
			out = side
	out = (out + Vector2(1.0 if p.x >= 0.0 else -1.0, 0.0)).normalized()
	var to := at.basis * Vector3(out.x, 0.0, out.y)
	return Vector2(to.x, to.z)


## Vrai si un radeau de forme `shape` peut se poser là. `own` : celui qu'on déplace, ou
## null.
func _can_moor(pos: Vector3, yaw: float, shape: RaftShape, own: RaftData, bodies: PackedVector3Array) -> bool:
	var to_raft := Raft.transform_at(pos, yaw).affine_inverse()
	for feet in bodies:
		if shape.hits_body(to_raft * feet, WS.PLAYER_RADIUS + WS.RAFT_SUMMON_CLEARANCE):
			return false
	return not _too_close_to_another(pos, yaw, shape, own.id if own != null else 0) \
		and _island_gap(shape, pos, yaw) >= WS.RAFT_HULL_MARGIN and can_float_at(pos, yaw, shape)


## Place la plus proche de `pos` où tient ce radeau, plutôt en s'éloignant du joueur en
## `from` (droit devant, de côté, puis derrière lui) : [position, cap], ou [] s'il n'y
## en a pas à `search` blocs. Le cap le plus proche de celui demandé d'abord.
func _mooring_near(shape: RaftShape, own: RaftData, pos: Vector3, yaw: float, from: Vector3, bodies: PackedVector3Array, search := WS.RAFT_SUMMON_SEARCH) -> Array:
	var away := Vector3(pos.x - from.x, 0.0, pos.z - from.z)
	away = away.normalized() if away.length_squared() > 0.01 else Raft.forward_of(yaw)
	for distance in search + 1:
		for side in (8 if distance > 0 else 1):
			var at := pos + away.rotated(Vector3.UP, PI / 4.0 * _alternate(side)) * distance
			if waters.column(floori(at.x), floori(at.z)) & 1 == 0: # sa case du milieu, à sec
				continue
			for i in WS.RAFT_SUMMON_HEADINGS:
				var turned := yaw + TAU / WS.RAFT_SUMMON_HEADINGS * _alternate(i)
				if _can_moor(at, turned, shape, own, bodies):
					return [at, turned]
	return []


## 0, 1, -1, 2, -2… : d'un côté, puis de l'autre, de plus en plus loin.
static func _alternate(i: int) -> int:
	return (i + 1) / 2 * (1 if i % 2 == 1 else -1)


## Vrai si `pos` est à moins de `distance` du radeau (à l'horizontale comme
## en hauteur) : de son centre, ou de la place du barreur, à l'arrière d'un
## grand pont.
static func is_near(raft: RaftData, pos: Vector3, distance: float) -> bool:
	return Raft.helm_in_reach(Raft.transform_at(raft.position, raft.yaw), raft.shape, pos, distance)


## Le joueur prend la barre du radeau `raft_id`. Le propriétaire peut reprendre
## la barre de son radeau à quelqu'un d'autre (l'appelant prévient l'ancien
## barreur : lire driver_peer avant l'appel). À portée : de sa place, du milieu du pont, ou
## de tout autour, pour un nageur (Player.nearest_raft).
func start_driving(player: ServerPlayer, raft_id: int) -> String:
	var raft := get_raft(raft_id)
	if raft == null:
		return "radeau inconnu"
	if raft.driver_peer != 0 and raft.driver_peer != player.peer_id and raft.owner_key != player.key:
		return "quelqu'un est déjà à la barre"
	if not is_near(raft, player.position, WS.RAFT_BOARD_DISTANCE) \
			and not Raft.hull_in_reach(Raft.transform_at(raft.position, raft.yaw), raft.shape, player.position):
		return "trop loin du radeau"
	if raft.driver_peer != player.peer_id:
		stop_driving(player.peer_id)
	if raft.driver_peer == 0 and not raft.anchored: # il filait : il garde son élan
		raft.speed = _headway(raft)
	raft.driver_peer = player.peer_id
	raft.driver_far_since_ms = 0
	raft.throttle = 0.0
	raft.turn = 0.0
	raft.last_input_ms = Time.get_ticks_msec()
	return ""


## Lâche la barre : l'ancre, toujours, sauf si le barreur se laisse porter (`drift`), qu'il
## avance et qu'il a la place devant lui. Renvoie l'id du radeau lâché, ou 0.
func stop_driving(peer_id: int, drift := false) -> int:
	var raft := raft_driven_by(peer_id)
	if raft == null:
		return 0
	raft.driver_peer = 0
	raft.driver_far_since_ms = 0
	raft.throttle = 0.0
	raft.turn = 0.0
	raft.flow = Vector2(-sin(raft.yaw), -cos(raft.yaw)) * raft.speed
	raft.look = 0.0
	raft.alone = 0.0
	var zones := _kept_zones(raft)
	raft.leaves = zones.filter(func(zone: Rect2) -> bool: return _zone_gap(raft, raft.position, zone) < 0.0)
	var stops := _sea_refusal(raft, raft.flow, zones) if drift else ""
	if drift and raft.speed > WS.DRIFT_LEAST_SPEED and stops == "":
		raft.anchored = false
		raft.speed = 0.0
	else:
		_moor(raft, "" if not drift else stops if stops != "" else MOORED_SHORE)
	return raft.id


## Consignes du barreur : avancer/reculer et tourner, entre -1 et 1.
func set_input(peer_id: int, throttle: float, turn: float, now_ms: int) -> void:
	var raft := raft_driven_by(peer_id)
	if raft == null or not is_finite(throttle) or not is_finite(turn):
		return
	raft.throttle = clampf(throttle, -1.0, 1.0)
	raft.turn = clampf(turn, -1.0, 1.0)
	raft.last_input_ms = now_ms


## Vrai si le bloc `cell` du terrain recouperait un radeau (sous la ligne de
## flottaison, à hauteur du pont ou de ce qu'on y a bâti) : y poser un bloc
## bloquerait le radeau.
func occupies_block(cell: Vector3i) -> bool:
	return rafts.values().any(func(r: RaftData) -> bool: return Raft.fills(r.position, r.yaw, r.shape, cell))


## Vrai si un radeau a une partie au-dessus d'une colonne du rectangle
## `rect` (x, z), quelle que soit la hauteur : un radeau échoué sur une plage
## n'est jamais pris dans une pierre de chemin posée par le serveur.
func covers_columns(rect: Rect2i) -> bool:
	for id: int in rafts:
		var r: RaftData = rafts[id]
		for p in Raft.footprint(r.position, r.yaw, r.shape):
			if rect.has_point(Vector2i(floori(p.x), floori(p.y))):
				return true
	return false


## Vrai si le radeau `r` passant en `to`, cap `yaw`, se rapprocherait d'un autre
## radeau déjà trop près (s'éloigner reste possible, tourner aussi) : à moins de
## RAFT_MIN_SPACING entre les centres ou, dès que l'un des deux a grandi, de
## RAFT_HULL_MARGIN entre les coques. De même de la tortue-île.
func _move_blocked(r: RaftData, to: Vector3, yaw: float) -> bool:
	if _is_kept_by_island(r, to, yaw):
		return true
	for other_id: int in rafts:
		if other_id != r.id and _is_kept_by(r, to, yaw, rafts[other_id]):
			return true
	return false


## Le même, pour cet autre radeau seul.
func _is_kept_by(r: RaftData, to: Vector3, yaw: float, other: RaftData) -> bool:
	# Presque toujours : loin. (Deux radeaux simples : 5,5 blocs, plus que
	# RAFT_MIN_SPACING.)
	var near := r.shape.radius + other.shape.radius + WS.RAFT_HULL_MARGIN
	if to.distance_squared_to(other.position) > near * near:
		return false
	var o := Vector2(other.position.x, other.position.z)
	var new_d := Vector2(to.x, to.z).distance_to(o)
	if new_d < WS.RAFT_MIN_SPACING and new_d < Vector2(r.position.x, r.position.z).distance_to(o):
		return true
	if not r.has_grown() and not other.has_grown():
		return false
	var gap := RaftShape.hull_gap(r.shape.hull, RaftShape.plan_at(to, yaw), other.shape.hull, other.plan())
	return gap < WS.RAFT_HULL_MARGIN and gap < RaftShape.hull_gap(r.shape.hull, r.plan(), other.shape.hull, other.plan())


## Vrai si le radeau peut passer de sa place à `to`, cap `yaw`.
func _can_move(r: RaftData, to: Vector3, yaw: float) -> bool:
	return not _move_blocked(r, to, yaw) and _floats_at(r, to, yaw)


## Vrai si l'eau y est pour lui.
func _floats_at(r: RaftData, to: Vector3, yaw: float) -> bool:
	if not r.has_grown():
		return waters.fits(r.shape, to, yaw, false)
	# Au large, rien ne dépassait sous sa coque ni tout près au pas d'avant : il
	# suffit que rien n'entre par ce large tour, quelle que soit sa forme.
	if r.open_water == waters.version and waters.all_open(r.shape.outline, to, yaw):
		return true
	r.open_water = -1
	if not waters.fits(r.shape, to, yaw, false):
		return _can_free(r, to, yaw)
	r.fits_since = waters.version
	r.open_look -= 1
	if r.open_look <= 0:
		r.open_look = WS.RAFT_OPEN_LOOK_STEPS
		if waters.all_open(r.shape.area, to, yaw):
			r.open_water = waters.version
	return true


## Un radeau dont la maison est prise dans une rive (une version plus ancienne du jeu,
## qui ne voyait que son pont d'origine, l'y a mené) : vrai s'il s'en dégage en allant
## en `to`, cap `yaw`, ou au moins n'y entre pas plus, son pont d'origine à flot.
func _can_free(r: RaftData, to: Vector3, yaw: float) -> bool:
	if r.fits_since == waters.version:
		return false
	if waters.fits(r.shape, r.position, r.yaw, false):
		r.fits_since = waters.version
		return false
	return waters.fits(RaftShape.original(), to, yaw, false) \
		and waters.blocked_points(r.shape, to, yaw) <= waters.blocked_points(r.shape, r.position, r.yaw)


## Avance la simulation. Renvoie vrai si un radeau a bougé.
func step(delta: float, now_ms: int) -> bool:
	var moved := false
	stuck.clear()
	for id: int in rafts:
		var r: RaftData = rafts[id]
		moved = _make_way(r, delta) or moved # à l'ancre aussi
		if r.driver_peer == 0 and not r.anchored:
			moved = _drift(r, delta) or moved
			continue
		if r.driver_peer == 0 or now_ms - r.last_input_ms > int(WS.RAFT_INPUT_TIMEOUT * 1000.0):
			r.throttle = 0.0
			r.turn = 0.0
		if r.driver_peer == 0 and not aboard.has(r.id): # sans personne à bord, pas même sur son élan
			r.speed = 0.0
		r.speed = move_toward(r.speed, r.wanted_speed(wind), WS.RAFT_ACCELERATION * delta)
		var goes := absf(r.speed) > 0.001
		if not goes and r.turn == 0.0:
			continue
		var new_yaw := r.yaw
		if r.turn != 0.0:
			new_yaw = wrapf(r.yaw + r.turn * r.shape.turn_speed() * delta, -PI, PI)
		# En eau libre, un seul contrôle pour le virage et l'avance ; s'il échoue,
		# l'un des deux peut encore passer sans l'autre.
		var new_pos := r.position + Raft.forward_of(new_yaw) * r.speed * delta if goes else r.position
		if _can_move(r, new_pos, new_yaw):
			r.yaw = new_yaw
			r.position = new_pos
			moved = true
			continue
		if r.turn != 0.0 and goes and _can_move(r, r.position, new_yaw):
			r.yaw = new_yaw
			moved = true
		if goes:
			new_pos = r.position + Raft.forward_of(r.yaw) * r.speed * delta
			if _can_move(r, new_pos, r.yaw):
				r.position = new_pos
				moved = true
			else:
				r.speed = 0.0 # échoué contre la rive, un autre radeau ou la tortue : on s'arrête
	return moved


const MOORED_SHORE := "la rive est tout près"
const MOORED_ISLAND := "l'îlot est tout près" # tant que sa tête n'est pas sortie
const MOORED_TURTLE := "la tortue est tout près"
const MOORED_ALONE := ""
const MOORED_NIGHT := "tu dormais"
const MOORED_OVERBOARD := "%s est à l'eau"
## Quand la place manque droit devant, de combien il s'écarte (rad), d'un côté puis de l'autre.
const DRIFT_ASIDE: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]
## S'écarter n'est jamais faire demi-tour (cosinus) : au fond d'une anse, il irait et viendrait.
const ABOUT_TURN := -0.5
## Tous les combien (blocs) il regarde si sa coque toucherait la base d'un autre : assez serré
## pour ne pas en manquer le coin.
const DRIFT_ZONE_STEP := 0.5
## Il est sur son élan tant qu'il va plus vite que tant de fois le courant.
const RUSH := 1.5
## La tortue-île ne pousse pas un radeau pour moins (blocs) ; et ceux qui sont là où sa tête et
## ses nageoires vont sortir, elle les écarte à cette vitesse (blocs/s).
const PUSH_LEAST := 0.001
const WAKING_PUSH := 3.0


## Un pas d'un radeau à la dérive : il prend le courant, s'y tourne à peine, longe ce qui le
## gêne, et mouille de lui-même s'il n'a plus de place, ou plus personne à bord.
func _drift(r: RaftData, delta: float) -> bool:
	r.alone = 0.0 if aboard.has(r.id) else r.alone + delta
	if r.alone > WS.DRIFT_ALONE:
		_moor(r, MOORED_ALONE)
		return false
	r.look -= delta
	if r.look <= 0.0:
		r.look = WS.DRIFT_LOOK
		var zones := _kept_zones(r)
		r.leaves = r.leaves.filter(func(zone: Rect2) -> bool: return _zone_gap(r, r.position, zone) < 0.0)
		# Encore sur son élan : c'est droit devant qu'il va, pas où va le courant.
		var stops := _sea_refusal(r, r.flow, zones) if r.flow.length() > WS.CURRENT_SPEED * RUSH else ""
		if stops != "":
			_moor(r, stops)
			return false
		var way := current.at(r.position.x, r.position.z, world_time) if current != null else Vector2.ZERO
		if way == Vector2.ZERO:
			way = r.flow.limit_length(WS.CURRENT_SPEED)
		# Il longe une rive ; contre la tortue-île, il s'arrête : on y montera peut-être.
		stops = _sea_refusal(r, way, zones)
		var found := false
		for aside in DRIFT_ASIDE:
			if stops in [MOORED_ISLAND, MOORED_TURTLE]:
				break
			if aside != 0.0 and way.rotated(aside).normalized().dot(r.flow.normalized()) < ABOUT_TURN:
				continue
			if (stops if aside == 0.0 else _sea_refusal(r, way.rotated(aside), zones)) == "":
				r.stream = way.rotated(aside)
				found = true
				break
		if not found:
			_moor(r, stops)
			return false
	r.flow = r.flow.move_toward(r.stream, WS.DRIFT_ACCELERATION * delta)
	var to := r.position + Vector3(r.flow.x, 0.0, r.flow.y) * delta
	var yaw := wrapf(r.yaw + clampf(angle_difference(r.yaw, atan2(-r.flow.x, -r.flow.y)), -WS.DRIFT_TURN * delta, WS.DRIFT_TURN * delta), -PI, PI)
	if _can_move(r, to, yaw):
		r.yaw = yaw
	elif not _can_move(r, to, r.yaw):
		_moor(r, _island_word() if _is_kept_by_island(r, to, r.yaw) else MOORED_SHORE)
		return false
	r.position = to
	return true


## Les bases d'autrui assez près pour compter dans une dérive.
func _kept_zones(r: RaftData) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not kept.is_valid():
		return out
	var far := r.shape.radius + _look_ahead(maxf(r.flow.length(), WS.CURRENT_SPEED))
	var around := Rect2(r.position.x - far, r.position.z - far, far * 2.0, far * 2.0)
	for zone: Rect2 in kept.call(r):
		if zone.intersects(around, true):
			out.append(zone)
	return out


## Place (blocs) entre la coque du radeau, passé en `pos`, et `zone` ; négative : un bout y est.
func _zone_gap(r: RaftData, pos: Vector3, zone: Rect2) -> float:
	return RaftShape.hull_gap(r.shape.hull, RaftShape.plan_at(pos, r.yaw), zone, Transform2D.IDENTITY)


## Jusqu'où regarder devant soi, à cette vitesse : un peu de large, et de quoi s'arrêter.
static func _look_ahead(speed: float) -> float:
	return WS.DRIFT_CLEARANCE + speed * speed / (2.0 * WS.RAFT_ACCELERATION)


func _island_word() -> String:
	return MOORED_TURTLE if (island["moment"] as TurtleMoment).awake == 1.0 else MOORED_ISLAND


## "" si, allant à la vitesse `way` (blocs/s), il garde un peu de large devant lui, et de quoi
## s'arrêter si l'ancre tombait ; sinon ce qui le retient, tel qu'on le dit. `zones` : les bases
## où il n'entre pas (_kept_zones), sa coque entière, leurs coins compris ; sauf celles d'où il
## s'en va (RaftData.leaves).
func _sea_refusal(r: RaftData, way: Vector2, zones: Array[Rect2]) -> String:
	var ahead := _look_ahead(way.length())
	var looks := maxi(2, ceili(ahead / WS.DRIFT_CLEARANCE))
	for i in looks:
		var step := way.normalized() * ahead * (i + 1) / looks
		var to := r.position + Vector3(step.x, 0.0, step.y)
		if _is_kept_by_island(r, to, r.yaw):
			return _island_word()
		if _too_close_to_another(to, r.yaw, r.shape, r.id) or not waters.fits(r.shape, to, r.yaw, false):
			return MOORED_SHORE
	for zone in zones:
		if r.leaves.has(zone):
			continue
		var now := _zone_gap(r, r.position, zone)
		var steps := ceili(ahead / DRIFT_ZONE_STEP)
		for i in steps:
			var step := way.normalized() * ahead * (i + 1) / steps
			var gap := _zone_gap(r, r.position + Vector3(step.x, 0.0, step.y), zone)
			if gap < WS.RAFT_HULL_MARGIN and gap < now: # la longer, s'en éloigner : toujours
				return MOORED_SHORE
	return ""


## Tout le monde a dormi : les radeaux qui filaient ont mouillé.
func moor_all() -> void:
	for id: int in rafts:
		if not rafts[id].anchored and rafts[id].driver_peer == 0:
			_moor(rafts[id], MOORED_NIGHT)


## Quelqu'un (`who`) est tombé à l'eau de ce radeau qui file : il l'attend.
func moor_for(r: RaftData, who: int) -> void:
	_moor(r, MOORED_OVERBOARD, who)


## L'ancre tombe : elle le freine sur ce qu'il lui reste d'élan (step), et il ne bouge plus.
## `why` : ce qui se dit à bord, "" : rien.
func _moor(r: RaftData, why: String, who := 0) -> void:
	r.anchored = true
	r.speed = _headway(r)
	r.flow = Vector2.ZERO
	moored.append([r.id, why, who])


## Ce que `flow` lui donne de vitesse vers l'avant (blocs/s).
func _headway(r: RaftData) -> float:
	return r.flow.dot(Vector2(-sin(r.yaw), -cos(r.yaw)))


## Pour la sauvegarde (rafts.json) : les radeaux, avec leurs champs inconnus,
## puis les entrées que ce jeu ne sait pas lire.
func to_save() -> Array:
	var out: Array = []
	for id: int in rafts:
		var r: RaftData = rafts[id]
		var d := r.extra.duplicate(true)
		d.merge({"id": r.id, "owner_key": r.owner_key, "owner_name": r.owner_name,
			"position": [r.position.x, r.position.y, r.position.z], "yaw": r.yaw}, true)
		out.append(d)
	out.append_array(_unread.duplicate(true))
	return out


func load_save(data: Array) -> void:
	rafts.clear()
	_unread.clear()
	for entry: Variant in data:
		var r := _read_raft(entry)
		if r == null or rafts.has(r.id):
			_unread.append(SaveData.as_read(entry))
			if entry is Dictionary: # son numéro ne sert à aucun autre radeau
				_next_id = maxi(_next_id, SaveData.int_of(entry.get("id")) + 1)
			continue
		rafts[r.id] = r
		_next_id = maxi(_next_id, r.id + 1)
	if not _unread.is_empty():
		push_warning("%s : %d entrée(s) que cette version ne sait pas lire, gardée(s) telle(s) quelle(s)."
			% [WorldSave.RAFTS_FILE, _unread.size()])


## Radeau décrit par une entrée de rafts.json, ou null si elle ne se lit pas.
func _read_raft(entry: Variant) -> RaftData:
	if not entry is Dictionary or not SaveData.is_numbers(entry.get("position"), 3):
		return null
	var p: Array = entry["position"]
	var r := RaftData.new()
	r.id = SaveData.int_of(entry.get("id"))
	r.owner_key = str(entry.get("owner_key", ""))
	r.owner_name = str(entry.get("owner_name", ""))
	r.position = Vector3(float(p[0]), Raft.float_height(), float(p[2]))
	r.yaw = float(entry["yaw"]) if SaveData.is_number(entry.get("yaw")) else 0.0
	r.extra = SaveData.unknown_fields(entry, KNOWN_KEYS)
	return null if r.id <= 0 or r.owner_key.is_empty() else r


## Pour la sauvegarde (vehicles.json) : les blocs de chaque radeau, puis ce que ce
## jeu ne sait pas lire.
func vehicles_to_save() -> Dictionary:
	var out: Array = []
	for id: int in rafts:
		var r: RaftData = rafts[id]
		if not r.unread.is_empty():
			out.append(r.unread.duplicate(true))
			continue
		var d := r.vehicle_extra.duplicate(true)
		d.merge({"kind": VehicleSave.KIND_RAFT, "id": r.id, "owner_key": r.owner_key, "owner_name": r.owner_name,
			"position": [r.position.x, r.position.y, r.position.z], "yaw": r.yaw}, true)
		d.merge(_codec.write_cells(r.shape.cells), true)
		out.append(d)
	out.append_array(_unread_vehicles.duplicate(true))
	var file := _vehicles_extra.duplicate(true)
	file.merge({"format": VehicleSave.FORMAT, "vehicles": out}, true)
	return file


## Rend leurs blocs aux radeaux (après load_save) d'après vehicles.json ; un radeau
## qui n'est que là est repris aussi. `blocks_unknown` : WorldSave.blocks_unknown.
## Chaque entrée va au radeau de même numéro et de même propriétaire, sinon à celui
## de ce propriétaire (il n'en a qu'un) : une version plus ancienne du jeu a pu
## refaire rafts.json entre-temps.
func load_vehicles(data: Dictionary, blocks_unknown := {}) -> void:
	_codec = VehicleSave.new(blocks_unknown)
	_vehicles_extra = SaveData.unknown_fields(data, VehicleSave.KNOWN_FILE_KEYS)
	_unread_vehicles.clear()
	var entries: Array = data["vehicles"]
	for entry: Variant in entries: # aucun de ces numéros ne sert à un autre
		if entry is Dictionary:
			_next_id = maxi(_next_id, SaveData.int_of(entry.get("id")) + 1)
	var given := {} # radeaux qui ont leurs blocs
	for entry: Variant in entries:
		if not entry is Dictionary or str(entry.get("kind")) != VehicleSave.KIND_RAFT:
			_unread_vehicles.append(SaveData.as_read(entry))
			continue
		var owner := str(entry.get("owner_key", ""))
		var raft := get_raft(SaveData.int_of(entry.get("id")))
		if raft == null or raft.owner_key != owner:
			raft = raft_of_owner(owner)
		if raft == null:
			raft = _read_raft(entry)
			if raft != null:
				raft.extra = {} # ils sont à vehicles.json
				if rafts.has(raft.id):
					raft.id = _next_id
					_next_id += 1
				rafts[raft.id] = raft
		if raft == null or given.has(raft.id):
			_unread_vehicles.append(SaveData.as_read(entry))
			continue
		given[raft.id] = true
		var cells: Variant = _codec.read_cells(entry)
		if cells == null:
			raft.unread = SaveData.as_read(entry)
			push_warning("%s : ce que « %s » a bâti sur son radeau ne se lit pas, gardé tel quel."
				% [WorldSave.VEHICLES_FILE, raft.owner_name])
			continue
		raft.vehicle_extra = SaveData.unknown_fields(entry, VehicleSave.KNOWN_KEYS)
		if cells != raft.shape.cells:
			set_structure(raft, BlockStructure.from_blocks(cells))
	if not _unread_vehicles.is_empty():
		push_warning("%s : %d entrée(s) que cette version ne sait pas lire, gardée(s) telle(s) quelle(s)."
			% [WorldSave.VEHICLES_FILE, _unread_vehicles.size()])


## Clé texte d'un bloc inconnu de ce jeu, à bord, "" s'il en est un connu.
func unknown_block_name(id: int) -> String:
	return _codec.block_names.get(id, "")
