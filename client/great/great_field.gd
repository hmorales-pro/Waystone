class_name GreatField
extends Node3D
## Les grandes créatures chez un joueur : ce que le serveur en dit (receive_great), et où
## elles sont à l'instant, d'après leur itinéraire ou leur scène et leur horloge. N'existe
## que si le serveur en a (world_info["great"]). Chacune a son dessin (DragonActor, GiantActor,
## TurtleActor) ; la tortue-île porte, et a donc un corps qui se déplace (TurtleBody).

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
## Le corps de la tortue-île, là dès que l'on sait où elle est, et son dessin.
var turtle: TurtleBody
var turtle_actor: TurtleActor
## Les radeaux affichés (Game.rafts) : ses petits s'en écartent.
var rafts := {}

var _body: StaticBody3D
var _laying := -1
var _preparing := -1
var _preparing_giant := -1
var _preparing_turtle := -1


func setup(info: Dictionary) -> void:
	_set_clock(info.get("clock"))
	for state: Variant in info.get("beasts", []):
		if state is Dictionary:
			receive(state)


func _exit_tree() -> void:
	for task: int in [_laying, _preparing, _preparing_giant, _preparing_turtle]:
		if task >= 0:
			WorkerThreadPool.wait_for_task_completion(task)


## Un message : une créature et l'heure, ou l'heure seule.
func receive(state: Dictionary) -> void:
	_set_clock(state.get("clock"))
	var key: Variant = state.get("key")
	if not key is String:
		return
	var route := GreatRoute.from_network(state.get("route"))
	if key == GreatBeasts.TURTLE:
		_place_turtle(TurtleWay.from_network(state.get("tour")) if route != null else null)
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
		if beasts.is_empty(): # tant que leurs lieux se cherchent, leur temps ne passe pas encore
			clock = GreatRoute.Clock.new()
		clock.set_target(v)
		if turtle != null:
			turtle.clock.set_target(v)


func _process(delta: float) -> void:
	clock.step(delta)
	if world == null or player == null:
		return
	_keep_giant(delta)
	_keep_turtle(delta)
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
	if key == GreatBeasts.TURTLE and turtle != null:
		return turtle.moment.place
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


## Colonnes qu'aucune base ne prend, et ce qui s'en dit : [[Rect2i, refus]]
## (Player.totem_refusal).
func kept_columns() -> Array:
	var out := []
	if beasts.has(GreatBeasts.DRAGON):
		var at: Vector3 = (beasts[GreatBeasts.DRAGON]["route"] as GreatRoute).points[0]
		out.append([Rect2i(Vector2i(floori(at.x), floori(at.z)), Vector2i.ONE).grow(WS.GREAT_NEST_HALF),
			GreatKeeper.NEAR_AWAKE_REFUSAL if is_awake() else GreatKeeper.NEAR_REFUSAL])
	if turtle != null:
		out.append([TurtleRules.columns(turtle.moment), TurtleRules.NEAR_AWAKE if turtle.moment.awake == 1.0 else TurtleRules.NEAR + TurtleRules.TOTEM_MORE])
	return out


## Le bloc `cell` est-il gardé par son corps, ou par la place où il va se coucher ? Le
## serveur refuserait (GreatKeeper.build_refusal).
func keeps(cell: Vector3i) -> bool:
	if is_lying():
		return nest.keeps(cell)
	if not beasts.has(GreatBeasts.DRAGON):
		return false
	var d: Dictionary = beasts[GreatBeasts.DRAGON]
	return (d["flight"] != null or d["scene"] != null) and DragonNest.awaits((d["route"] as GreatRoute).points[0], cell)


## Distance, sur le rayon de visée, du dragon couché, de la butte du géant ou de la tortue-île ;
## INF sinon.
func aim(from: Vector3, dir: Vector3, length: float) -> float:
	var d := dir.normalized()
	var out := nest.ray(from, d, length) if is_lying() else INF
	if giant != null:
		out = minf(out, giant.aim_mound(from, d, length))
	if turtle != null:
		out = minf(out, minf(turtle.ray(from, d, length), _aim_head(from, d, length)))
	return out


## Comme `aim`, et ce qui n'arrête que la caméra de dos : le corps du géant debout, la tête et
## les petits de la tortue-île.
func aim_camera(from: Vector3, dir: Vector3, length: float) -> float:
	var at := aim(from, dir, length)
	if turtle != null and turtle_actor != null:
		at = minf(at, _aim_family(from, dir.normalized(), length))
	return minf(at, giant.aim_body(from, dir.normalized(), length)) if giant != null else at


## La case `cell` est-elle dans la butte du géant ? Refusé ici seulement, comme la roche d'un
## filon : le serveur n'en sait rien.
func fills_mound(cell: Vector3i) -> bool:
	return giant != null and giant.fills_mound(cell)


## Pourquoi le bloc `cell` ne se pose pas à cause de la tortue-île, là où elle est à l'instant ;
## "" : elle ne gêne pas. La même réponse que chez le serveur (GreatKeeper.place_refusal).
func place_refusal(cell: Vector3i) -> String:
	return TurtleRules.place_refusal(turtle.moment, cell) if turtle != null else ""


## Le point `p` est-il dans le corps du dragon couché, ou dans celui de la tortue ?
func fills(p: Vector3) -> bool:
	return is_lying() and nest.fills(p) or turtle != null and GreatShape.holds(TurtleRules.solid(turtle.moment), turtle.moment.place.affine_inverse() * p)


## Ses pieds, en `p`, sont-ils sur l'un d'eux ?
func carries(p: Vector3) -> bool:
	return is_lying() and absf(p.y - nest.top_at(p.x, p.z)) <= WS.AVATAR_GROUND_PROBE \
		or turtle != null and GreatShape.carries(TurtleRules.solid(turtle.moment), turtle.moment.place.affine_inverse() * p, WS.AVATAR_GROUND_PROBE)


## On l'a touché : une oreille bouge, et c'est tout. Le géant, sous sa mousse, ne bouge pas.
func touch() -> void:
	if actor != null and not _by_mound() and not _by_turtle():
		actor.flick()


## Ce qu'on dit à qui en touche une ; `placing` : il voulait y poser quelque chose.
func touch_text(placing := false) -> String:
	if _by_turtle():
		return GameServer.refusal_text(TurtleRules.touch(turtle.moment, placing))
	if _by_mound():
		return MOUND_TEXT
	return LYING_TEXT if is_awake() else TAKE_TEXT


## Est-ce la butte du géant que l'on touche, et non le dragon ? Jamais les deux à portée.
func _by_mound() -> bool:
	return giant != null and giant.is_mound() and giant._where.distance_to(giant.me.global_position) < WS.GREAT_GIANT_NEAR


func _by_turtle() -> bool:
	return turtle != null and turtle.moment.place.origin.distance_to(player.global_position) < WS.GREAT_TURTLE_ROOM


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


# --- La tortue-île -----------------------------------------------------------------------

## Sa tête se vise, sans arrêter personne : une boule, comme les autres (GreatShape.ray), dans
## le repère de son os (TurtleMesh._head).
const HEAD_BALL := [[Vector3(0.0, 0.05, -1.15), Vector3(1.15, 1.0, 1.65)]]
## La caméra de dos recule par-dessus l'épaule : à moins de tant de blocs d'elle, une tête
## cacherait le Passeur.
const HEAD_ROOM := 0.9


## Sa route, reçue ; null : elle n'est pas là. Son corps est posé aussitôt : qui revient sur
## son dos n'attend rien.
func _place_turtle(way: TurtleWay) -> void:
	if way == null:
		if turtle != null:
			turtle.queue_free()
			turtle = null
		return
	if turtle != null:
		turtle.way = way
		return
	turtle = TurtleBody.new()
	turtle.clock.set_target(clock.time)
	turtle.way = way
	turtle.set_down.connect(func(was: Transform3D) -> void:
		if player != null:
			player.follow_set_down(turtle, was)
		if turtle_actor != null:
			turtle_actor.follow_set_down(turtle.next_transform * was.affine_inverse()))
	add_child(turtle)


## Son dessin se prépare quand elle est en vue, et prend l'instant de son corps : on marche sur
## ce que l'on voit.
func _keep_turtle(delta: float) -> void:
	if turtle == null:
		if turtle_actor != null:
			turtle_actor.queue_free()
			turtle_actor = null
		return
	if turtle_actor == null:
		if _preparing_turtle < 0:
			if player.global_position.distance_to(turtle.moment.place.origin) < TurtleActor.reach():
				_preparing_turtle = WorkerThreadPool.add_task(TurtleView.prepare.bind(VisualSettings.quality()), true, "Corps de la tortue")
			return
		if not WorkerThreadPool.is_task_completed(_preparing_turtle):
			return
		turtle_actor = TurtleActor.new()
		turtle_actor.field = self
		turtle_actor.me = player
		turtle_actor.rafts = rafts
		add_child(turtle_actor)
	turtle_actor.play(turtle.moment, clock.time, delta)


func _aim_head(from: Vector3, dir: Vector3, length: float) -> float:
	if turtle_actor == null or not turtle_actor.visible or turtle.moment.awake < 1.0 \
			or from.distance_to(turtle.moment.place.origin) > length + TurtleBody.REACH:
		return INF
	var at := GreatShape.ray(HEAD_BALL, _head(), from, dir)
	return at if at <= length else INF


## L'os de sa tête, dans le monde ; `i` : celle d'un petit (1 à 3).
func _head(i := 0) -> Transform3D:
	var place := turtle.moment.place if i == 0 else turtle_actor.brood[i - 1]
	return place * (turtle_actor._poses[i] as TurtlePose).bones()[TurtlePose.HEAD]


## Leurs têtes, d'un peu loin, et ses petits, sur le rayon de la caméra de dos. Qui est déjà
## contre eux et s'en éloigne est libre.
func _aim_family(from: Vector3, dir: Vector3, length: float) -> float:
	var bodies := []
	for small in turtle_actor.brood:
		bodies.append([GreatShape.turtle(0), small])
	if turtle_actor.visible and turtle.moment.awake == 1.0:
		for i in turtle_actor.brood.size() + 1:
			var head := _head(i)
			var room := Vector3.ONE * HEAD_ROOM / head.basis.get_scale().x
			bodies.append([[[HEAD_BALL[0][0], (HEAD_BALL[0][1] as Vector3) + room]], head])
	var out := INF
	for body: Array in bodies:
		var at := GreatShape.ray(body[0], body[1], from, dir)
		if at > 0.0 or dir.dot((body[1] as Transform3D) * (body[0][0][0] as Vector3) - from) > 0.0:
			out = minf(out, at)
	return out if out <= length else INF


## Ce que le carnet en dit (JournalPanel.turtle) : {"side" : « à l'est »…, "asleep"} ; vide : elle
## n'est pas dans ce monde.
func turtle_news() -> Dictionary:
	if turtle == null:
		return {}
	var at := turtle.moment.place.origin
	return {"side": GreatSites.side_of(Vector2(at.x, at.z)), "asleep": turtle.moment.awake == 0.0}
