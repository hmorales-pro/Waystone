class_name GreatField
extends Node3D
## Les grandes créatures chez un joueur : ce que le serveur en dit (receive_great), et où
## elles sont à l'instant, d'après leur itinéraire ou leur scène et leur horloge. N'existe
## que si le serveur en a (world_info["great"]). Le dragon (DragonActor) et le géant de
## mousse (GiantActor) se dessinent ; la tortue viendra.

## Couche de la visée du dragon couché : à part, comme celle des rochers des filons.
const BODY_LAYER := 1
const TAKE_TEXT := "Ce rocher est tiède."
const MOUND_TEXT := "Une butte de mousse, toute tiède. Quelqu'un dort dessous."
const LYING_TEXT := "Il dort à moitié. Laisse-le, il est bien là."

var world: World
var player: Player
## Joueurs affichés (numéro -> RemotePlayer), pour qu'il les regarde.
var others := {}
var sky: SkyController
var clock := GreatRoute.Clock.new()
## Clé -> {"activity", "route": GreatRoute, "passengers", "scene": DragonWaking ou null}.
var beasts := {}
## Le dragon couché : son dos, relevé dans un fil, et le corps qu'il oppose.
var nest: DragonNest
var actor: DragonActor
var giant: GiantActor

var _body: StaticBody3D
var _laying := -1
var _preparing := -1
var _preparing_giant := -1


func setup(info: Dictionary) -> void:
	_set_clock(info.get("clock"))
	for state: Variant in info.get("beasts", []):
		if state is Dictionary:
			receive(state)


func _exit_tree() -> void:
	for task: int in [_laying, _preparing, _preparing_giant]:
		if task >= 0:
			WorkerThreadPool.wait_for_task_completion(task)


## Un message : une créature et l'heure, ou l'heure seule.
func receive(state: Dictionary) -> void:
	_set_clock(state.get("clock"))
	var key: Variant = state.get("key")
	if not key is String:
		return
	var route := GreatRoute.from_network(state.get("route"))
	if route == null:
		beasts.erase(key)
		return
	var on: Variant = state.get("passengers")
	var before: Dictionary = beasts.get(key, {})
	beasts[key] = {"activity": GreatRoute.activity_of(state.get("activity")), "route": route, "passengers": on if on is Array else [],
		"scene": DragonWaking.from_network(state.get("scene")), "flight": null, "next": null,
		"walk": GiantWalk.from_network(state.get("walk"))}
	var way := DragonFlight.from_network(state.get("flight"))
	var old: DragonFlight = before.get("flight")
	var due: DragonFlight = before.get("next")
	if way != null and due != null and way.start > due.start:
		old = due # refait encore une fois : le serveur suit déjà celui-là
	# Un chemin refait en plein vol prend la suite à son heure, pas avant.
	if way != null and way.rolling and old != null and clock.time < way.start:
		beasts[key]["flight"] = old
		beasts[key]["next"] = way
	else:
		beasts[key]["flight"] = way


func _set_clock(v: Variant) -> void:
	if v is float or v is int:
		clock.set_target(v)


func _process(delta: float) -> void:
	clock.step(delta)
	if world == null or player == null:
		return
	_keep_giant(delta)
	if not beasts.has(GreatBeasts.DRAGON):
		return
	var d: Dictionary = beasts[GreatBeasts.DRAGON]
	if d.get("next") != null and clock.time >= (d["next"] as DragonFlight).start:
		d["flight"] = d["next"]
		d["next"] = null
	_keep_nest()
	_keep_actor()
	if actor != null:
		actor.play(clock.time, delta)


## Où est `key` en ce moment ; null si elle n'est pas là.
func place(key: String) -> Variant:
	if not beasts.has(key):
		return null
	var scene: DragonWaking = beasts[key]["scene"]
	var flight: DragonFlight = beasts[key]["flight"]
	var walk: GiantWalk = beasts[key]["walk"]
	if walk != null:
		return walk.body(walk.moment(clock.time))
	if flight != null:
		return flight.transform_at(clock.time)
	return scene.transform_at(clock.time) if scene != null else (beasts[key]["route"] as GreatRoute).transform_at(clock.time)


# --- Le dragon ---------------------------------------------------------------------------

## Dort-il encore, ou est-il seulement couché ?
func is_awake() -> bool:
	return beasts.has(GreatBeasts.DRAGON) and beasts[GreatBeasts.DRAGON]["activity"] != GreatRoute.Activity.ASLEEP


## Couché à son nid : il porte, il arrête, il se vise.
func is_lying() -> bool:
	if nest == null or _body == null or not beasts.has(GreatBeasts.DRAGON) or beasts[GreatBeasts.DRAGON]["flight"] != null:
		return false
	var scene: DragonWaking = beasts[GreatBeasts.DRAGON]["scene"]
	return scene == null or clock.time - scene.start < DragonWaking.STIR


## Colonnes qu'aucune base ne prend (Player.totem_refusal).
func kept_columns() -> Rect2i:
	if not beasts.has(GreatBeasts.DRAGON):
		return Rect2i()
	var at: Vector3 = (beasts[GreatBeasts.DRAGON]["route"] as GreatRoute).points[0]
	return Rect2i(Vector2i(floori(at.x), floori(at.z)) - Vector2i.ONE * WS.GREAT_NEST_HALF, Vector2i.ONE * (2 * WS.GREAT_NEST_HALF + 1))


## Le bloc `cell` est-il gardé par son corps, ou par la place où il va se coucher ? Le
## serveur refuserait (GreatKeeper.build_refusal).
func keeps(cell: Vector3i) -> bool:
	if is_lying():
		return nest.keeps(cell)
	if not beasts.has(GreatBeasts.DRAGON):
		return false
	var d: Dictionary = beasts[GreatBeasts.DRAGON]
	return (d["flight"] != null or d["scene"] != null) and DragonNest.awaits((d["route"] as GreatRoute).points[0], cell)


## Distance, sur le rayon de visée, du dragon couché ou de la butte du géant ; INF sinon.
func aim(from: Vector3, dir: Vector3, length: float) -> float:
	var lying := nest.ray(from, dir.normalized(), length) if is_lying() else INF
	return minf(lying, giant.aim_mound(from, dir.normalized(), length)) if giant != null else lying


## Comme `aim`, et le corps du géant debout : la caméra de dos n'y entre pas.
func aim_camera(from: Vector3, dir: Vector3, length: float) -> float:
	var at := aim(from, dir, length)
	return minf(at, giant.aim_body(from, dir.normalized(), length)) if giant != null else at


## La case `cell` est-elle dans la butte du géant ? Refusé ici seulement, comme la roche d'un
## filon : le serveur n'en sait rien.
func fills_mound(cell: Vector3i) -> bool:
	return giant != null and giant.fills_mound(cell)


## Le point `p` est-il dans son corps, couché ?
func fills(p: Vector3) -> bool:
	return is_lying() and nest.fills(p)


## Ses pieds, en `p`, sont-ils sur lui ?
func carries(p: Vector3) -> bool:
	return is_lying() and absf(p.y - nest.top_at(p.x, p.z)) <= WS.AVATAR_GROUND_PROBE


## On l'a touché : une oreille bouge, et c'est tout. Le géant, sous sa mousse, ne bouge pas.
func touch() -> void:
	if actor != null and not _by_mound():
		actor.flick()


func touch_text() -> String:
	if _by_mound():
		return MOUND_TEXT
	return LYING_TEXT if is_awake() else TAKE_TEXT


## Est-ce la butte du géant que l'on touche, et non le dragon ? Jamais les deux à portée.
func _by_mound() -> bool:
	return giant != null and giant.is_mound() and giant._where.distance_to(giant.me.global_position) < WS.GREAT_GIANT_NEAR


## Le relevé de son dos se fait à l'approche, son corps dès qu'il est prêt.
func _keep_nest() -> void:
	var at: Vector3 = (beasts[GreatBeasts.DRAGON]["route"] as GreatRoute).points[0]
	if nest != null and _laying < 0 and Vector2(at.x - nest.place.origin.x, at.z - nest.place.origin.z).length() > 0.1:
		nest = null # il se couche ailleurs, maintenant
		if _body != null:
			_body.queue_free()
			_body = null
	if nest == null:
		if Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() > _view() or not world.is_ready_for_play():
			return
		nest = DragonNest.begin((beasts[GreatBeasts.DRAGON]["route"] as GreatRoute).transform_at(clock.time))
	elif _laying < 0 and _body == null and GreatKeeper.survey(nest, world):
		_laying = WorkerThreadPool.add_task(nest.lay, true, "Dos du dragon")
	elif _laying >= 0 and WorkerThreadPool.is_task_completed(_laying):
		WorkerThreadPool.wait_for_task_completion(_laying)
		_laying = -1
		_body = StaticBody3D.new()
		_body.collision_layer = BODY_LAYER
		_body.collision_mask = 0
		var hull := ConcavePolygonShape3D.new()
		hull.set_faces(nest.faces())
		var shape := CollisionShape3D.new()
		shape.shape = hull
		_body.add_child(shape)
		_body.transform = nest.place
		add_child(_body)
	if _body != null:
		_body.process_mode = Node.PROCESS_MODE_INHERIT if is_lying() else Node.PROCESS_MODE_DISABLED


func _view() -> float:
	return VisualSettings.get_value("great_distance")


func _keep_actor() -> void:
	if actor != null or _body == null and beasts[GreatBeasts.DRAGON]["flight"] == null:
		return
	if _preparing < 0:
		_preparing = WorkerThreadPool.add_task(DragonView.prepare.bind(VisualSettings.quality()), true, "Corps du dragon")
	elif WorkerThreadPool.is_task_completed(_preparing):
		actor = DragonActor.new()
		actor.field = self
		add_child(actor)


# --- Le géant ----------------------------------------------------------------------------

## Il n'est dessiné que tant qu'il est là, et son corps ne se prépare qu'alors.
func _keep_giant(delta: float) -> void:
	var walk: GiantWalk = beasts[GreatBeasts.GIANT]["walk"] if beasts.has(GreatBeasts.GIANT) else null
	if walk == null:
		if giant != null:
			giant.queue_free()
			giant = null
		return
	if giant == null:
		if _preparing_giant < 0:
			_preparing_giant = WorkerThreadPool.add_task(GiantView.prepare.bind(VisualSettings.quality()), true, "Corps du géant")
		if not WorkerThreadPool.is_task_completed(_preparing_giant):
			return
		giant = GiantActor.new()
		giant.field = self
		giant.me = player
		add_child(giant)
		return
	giant.play(walk, clock.time, delta)
