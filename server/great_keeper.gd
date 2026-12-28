class_name GreatKeeper
extends Node
## Gardien des grandes créatures (docs/plan_creatures.md §5), côté serveur : nœud enfant de
## GameServer, qui n'existe que si la règle « waystone:great_beasts » est vraie. La seed
## propose leurs lieux (GreatSites, dans un fil : une seconde environ), le serveur les
## retient une fois, great_beasts.json fait foi ensuite. Ni bloc, ni relief.
##
## Pour l'instant (étape G3) : le dragon dort à son nid, se réveille une fois (DragonWaking)
## puis y reste couché, les yeux ouverts ; la tortue est à son mouillage, le géant n'est pas
## là, et ce qu'un joueur leur demande est lu puis laissé sans effet.

enum Status {
	## État tenu et sauvegardé.
	ACTIVE,
	## Leurs lieux se cherchent encore : personne, rien d'écrit.
	SEARCHING,
	## great_beasts.json illisible ou plus récent : aucune créature, rien de réécrit.
	UNREADABLE,
	## Pierres ou bases illisibles, un nid pourrait tomber dessus : à une prochaine fois.
	DEFERRED,
}
const KNOWN_KEYS: Array[String] = ["format", "clock", "beasts"]
const ALL: Array[String] = [GreatBeasts.DRAGON, GreatBeasts.TURTLE, GreatBeasts.GIANT]

var server: GameServer
var status := Status.DEFERRED
## Leur horloge (secondes) : elle n'avance que serveur ouvert, sans rapport avec l'heure
## du monde.
var clock := 0.0
## Ce qui est sauvegardé de chacune, clé -> champs tels quels, inconnus compris.
var saved := {}
## Ce qu'elles font : clé -> {"activity", "route": GreatRoute, "passengers"}. Une créature
## qui n'est pas là n'y est pas.
var doing := {}

## Le dos du dragon à son nid (null : il n'y est pas), et son réveil en cours.
var nest: DragonNest
var waking: DragonWaking

## Ce que fait un bloc refusé (GameServer._EXPLAINED_PREFIXES).
const WARM_REFUSAL := "ce rocher est tiède"
const LYING_REFUSAL := "le dragon est couché là"
const NEAR_REFUSAL := "trop près d'un rocher qui respire"
const BREATH_TEXT := "Quelque chose respire, tout près d'ici."
const STIR_TEXT := "Quelque chose remue, tout près d'ici."
const NIGHT_TEXT := "Quelque chose remue dans son sommeil. Reviens au jour."
const BEHIND_TEXT := "Un souffle tiède, tout près de toi. Retourne-toi."
const PUT_DOWN_TEXT := "Le rocher s'étire. Il te repose doucement à terre."

var _extra := {}
var _composing := -1
var _composed: Array[DragonWaking] = []
var _wake_from := 0.0
var _since_check := 0.0
var _said := {} # ce qui n'est dit qu'une fois par partie : [clé du joueur, texte]
var _task := -1
var _found := {}
var _since_told := 0.0


## Après les pierres et les bases, avant toute arrivée de joueur.
func setup(bases_unreadable: bool) -> void:
	GreatBeasts.registry()
	var data: Variant = server.save.load_great_beasts()
	if data is Dictionary:
		if SaveData.int_of(data.get("format")) > WS.GREAT_SAVE_FORMAT or not data.get("beasts", {}) is Dictionary:
			status = Status.UNREADABLE
			push_warning("%s d'une forme que ce jeu ne connaît pas : pas de grandes créatures dans cette partie" % WorldSave.GREAT_FILE)
			return
		_extra = SaveData.unknown_fields(data, KNOWN_KEYS)
		saved = (data.get("beasts", {}) as Dictionary).duplicate(true)
		var t: Variant = data.get("clock")
		clock = maxf(float(t), 0.0) if (t is float or t is int) and is_finite(t) else 0.0
	elif server.save.has_file(WorldSave.GREAT_FILE):
		status = Status.UNREADABLE
		if data != null:
			server.save.keep_hurt(WorldSave.GREAT_FILE)
		push_warning("%s illisible : pas de grandes créatures dans cette partie, et rien n'est réécrit" % WorldSave.GREAT_FILE
			+ " (une copie est en %s.corrompu)" % WorldSave.GREAT_FILE)
		return
	if saved.has(GreatBeasts.DRAGON) and saved.has(GreatBeasts.TURTLE):
		_begin()
	elif bases_unreadable or server.waystone_keeper.status in [WaystoneKeeper.Status.UNREADABLE, WaystoneKeeper.Status.DEFERRED]:
		status = Status.DEFERRED
		push_warning("Grandes créatures : leurs lieux seront cherchés à une prochaine ouverture (bases ou pierres illisibles)")
	else:
		_search()


func _exit_tree() -> void:
	_finish_task()
	if _composing >= 0:
		WorkerThreadPool.wait_for_task_completion(_composing)
	if _laying >= 0:
		WorkerThreadPool.wait_for_task_completion(_laying)


# --- Leurs lieux ----------------------------------------------------------------------

func _search() -> void:
	status = Status.SEARCHING
	var shape := server.world.shape
	var spawn := server.spawn_point
	var stones: Array[Vector3i] = []
	var keys := _stone_keys()
	for key in keys:
		stones.append((server.waystone_keeper.state.stones[key] as Waystones.Stone).pos)
	var free := is_free.bind(_kept_rects(), server.world.edits)
	var want_nest := not saved.has(GreatBeasts.DRAGON)
	var want_mooring := not saved.has(GreatBeasts.TURTLE)
	var found := {}
	_found = found
	_task = WorkerThreadPool.add_task(func() -> void:
		if want_nest:
			var n := GreatSites.nest(shape, spawn, stones, free)
			if not n.is_empty():
				found["nest"] = n["nest"]
				found["stone"] = keys[n["stone"]] if n["stone"] >= 0 else ""
		if want_mooring:
			var way := GreatSites.loop(shape, free)
			if not way.is_empty():
				found["mooring"] = way[GreatSites.mooring(shape, spawn, way)], false, "Lieux des grandes créatures")


## Clés des pierres posées, triées : le même ordre à chaque ouverture.
func _stone_keys() -> Array[String]:
	var out: Array[String] = []
	var state := server.waystone_keeper.state
	if state != null:
		out.assign(state.stones.keys())
		out.sort()
	return out


## Bases et zones des pierres (colonnes).
func _kept_rects() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for id: int in server.bases.bases:
		out.append(BaseZone.rect((server.bases.bases[id] as BaseManager.BaseData).totem))
	if server.waystone_keeper.state != null:
		out.append_array(server.waystone_keeper.state.guard_rects())
	return out


## Rien n'est-il bâti, creusé ni réservé dans ces colonnes ? Appelée dans un fil aussi :
## `edits` a son verrou, `kept` est une copie.
static func is_free(rect: Rect2i, kept: Array[Rect2i], edits: ChunkEdits) -> bool:
	for r in kept:
		if r.intersects(rect):
			return false
	return not edits.has_edits_in(Vector3i(rect.position.x, 0, rect.position.y), Vector3i(rect.end.x - 1, WS.WORLD_HEIGHT - 1, rect.end.y - 1))


func _finish_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## La recherche est finie : on retient ce qui est encore libre, le reste se recherche.
func _settle() -> void:
	_finish_task()
	var kept := _kept_rects()
	var again := false
	if _found.has("nest"):
		var n: Vector3i = _found["nest"]
		if is_free(_around(Vector2i(n.x, n.z), WS.GREAT_NEST_CLEAR), kept, server.world.edits):
			saved[GreatBeasts.DRAGON] = {"nest": [n.x, n.y, n.z], "stone": _found["stone"]}
		else:
			again = true
	if _found.has("mooring"):
		var m: Vector2 = _found["mooring"]
		if is_free(_around(Vector2i(m), WS.GREAT_TURTLE_HALF), kept, server.world.edits):
			saved[GreatBeasts.TURTLE] = {"mooring": [int(m.x), int(m.y)], "met": false, "along": 0.0, "way": 1}
		else:
			again = true
	if again:
		_search()
		return
	if not saved.has(GreatBeasts.GIANT):
		saved[GreatBeasts.GIANT] = {}
	_begin()
	store_file()
	for key: String in doing:
		_tell(key)


static func _around(at: Vector2i, half: int) -> Rect2i:
	return Rect2i(at - Vector2i.ONE * half, Vector2i.ONE * (2 * half + 1))


## Chacune à sa place, d'après la sauvegarde. Un champ d'une forme inconnue : elle n'est
## pas là dans cette partie, et ce qui est écrit d'elle reste.
func _begin() -> void:
	status = Status.ACTIVE
	var nest: Variant = _ints(GreatBeasts.DRAGON, "nest", 3)
	if nest != null:
		_rest(GreatBeasts.DRAGON, Vector3(nest[0] + 0.5, nest[1], nest[2] + 0.5))
	var mooring: Variant = _ints(GreatBeasts.TURTLE, "mooring", 2)
	if mooring != null:
		_rest(GreatBeasts.TURTLE, Vector3(mooring[0], WS.SEA_LEVEL, mooring[1]))


func _rest(key: String, at: Vector3) -> void:
	var awake := key == GreatBeasts.DRAGON and is_awake()
	doing[key] = {"activity": GreatRoute.Activity.REST if awake else GreatRoute.Activity.ASLEEP, "passengers": [],
		"route": GreatRoute.standing(at, GreatSites.facing(server.world.shape, Vector2i(floori(at.x), floori(at.z))))}
	if key == GreatBeasts.DRAGON:
		_lie_down()


# --- Le dragon à son nid -----------------------------------------------------------------

var _laying := -1


## Relève son dos, là où il est couché ; ses colonnes sont à lui, couché ou non.
func _lie_down() -> void:
	var route: GreatRoute = doing[GreatBeasts.DRAGON]["route"]
	var place := route.transform_at(clock)
	nest = nest_at(server.world, place)
	server.bases.kept_columns = nest.columns()
	_laying = WorkerThreadPool.add_task(nest.lay, false, "Dos du dragon")


## Le même chez le serveur et chez les joueurs.
static func nest_at(world: World, place: Transform3D) -> DragonNest:
	var high := place.origin.y + WS.GREAT_NEST_TOP
	return DragonNest.make(place, func(x: float, z: float) -> float: return world.shown_floor(x, z, high))


## A-t-il déjà ouvert les yeux dans ce monde ?
func is_awake() -> bool:
	return SaveData.int_of(_dragon().get("awake_day")) > 0


func _dragon() -> Dictionary:
	var d: Variant = saved.get(GreatBeasts.DRAGON)
	return d if d is Dictionary else {}


## Couché là, il porte, il arrête, il refuse.
func _is_lying() -> bool:
	return nest != null and waking == null and nest.is_laid()


## Pourquoi le bloc `cell` ne se prend ni ne se pose à cause de lui ; "" : il ne gêne pas.
func build_refusal(cell: Vector3i) -> String:
	if not _is_lying() or not nest.keeps(cell):
		return ""
	return LYING_REFUSAL if is_awake() else WARM_REFUSAL


## Hauteur de son dos sous l'un des `points` (pieds d'un joueur), à `reach` au plus sous
## `feet` ; -INF : rien.
func back_under(points: Array, feet: float, reach: float) -> float:
	var out := -INF
	if _is_lying():
		for p: Vector2 in points:
			var y := nest.top_at(p.x, p.y)
			if y <= feet + WS.BODY_EDGE_SINK and feet - y <= reach:
				out = maxf(out, y)
	return out


static func is_day(world_time: float) -> bool:
	var phase := DayCycle.phase(world_time)
	return phase >= WS.GREAT_DAY_FROM and phase <= WS.GREAT_DAY_TO


## Pied de sa pierre, ou null : il n'en a pas, ou ce monde n'en a plus.
func _stone() -> Waystones.Stone:
	var state := server.waystone_keeper.state
	if state == null or not server.waystone_keeper.is_active():
		return null
	return state.stones.get(str(_dragon().get("stone", "")))


func _near(at: Vector3, distance: float) -> Array[ServerPlayer]:
	var out: Array[ServerPlayer] = []
	var ids := server.players.keys()
	ids.sort()
	for id: int in ids:
		var p: ServerPlayer = server.players[id]
		if p.arrived and Vector2(p.position.x - at.x, p.position.z - at.z).length() <= distance:
			out.append(p)
	return out


func _say(p: ServerPlayer, text: String, once := true) -> void:
	if once:
		if _said.has([p.key, text]):
			return
		_said[[p.key, text]] = true
	server.game.receive_message.rpc_id(p.peer_id, text)


# --- Son réveil --------------------------------------------------------------------------

## Une seule condition : sa pierre est rallumée, il fait jour, quelqu'un est près d'elle.
## Sans pierre (monde sans pierres), quelqu'un près de lui.
func _watch_sleep() -> void:
	var at: Vector3 = nest.place.origin
	var stone := _stone()
	var middle := at if stone == null else Vector3(stone.pos) + Vector3(0.5, 0, 0.5)
	var near := _near(middle, WS.GREAT_WAKE_DISTANCE)
	if stone != null and not stone.lit:
		for p in near:
			if not p.great.has("breath"):
				p.great["breath"] = true
				_say(p, BREATH_TEXT)
		return
	var day := DayCycle.day_number(server.world_time)
	var d := _dragon()
	if SaveData.int_of(d.get("lit_day")) <= 0:
		d["lit_day"] = day
		store_file()
	if not is_day(server.world_time):
		for p in near:
			_say(p, NIGHT_TEXT)
	elif not near.is_empty():
		wake(stone)
	elif stone != null and day >= SaveData.int_of(d["lit_day"]) + WS.GREAT_ALONE_DAYS:
		_open_eyes([]) # personne n'est venu : il se réveille sans témoin
		_rest(GreatBeasts.DRAGON, at)
		_tell(GreatBeasts.DRAGON)


## Compose la scène dans un fil : elle a dix secondes devant elle avant qu'il remue.
func wake(stone: Waystones.Stone) -> void:
	if _composing >= 0 or waking != null or nest == null:
		return
	_wake_from = clock
	var shape := server.world.shape
	var place := nest.place
	var yaw := place.basis.get_euler().y
	var has_stone := stone != null
	var foot := stone.pos if has_stone else Vector3i.ZERO
	var kept := _kept_rects()
	var eyes: Array[Vector3] = []
	var people := Vector3.INF
	if has_stone:
		for p in _near(Vector3(foot), WS.GREAT_WAKE_DISTANCE):
			eyes.append(p.eye_position())
		for eye in eyes:
			people = (people if people.is_finite() else Vector3.ZERO) + eye / eyes.size()
	for id: int in server.players: # jamais sur quelqu'un
		var p: Vector3 = server.players[id].position
		kept.append(_around(Vector2i(floori(p.x), floori(p.z)), int(WS.GREAT_PERCH_PEOPLE) - WS.GREAT_PERCH_HALF))
	var free := is_free.bind(kept, server.world.edits)
	var from := clock
	var into := _composed
	into.clear()
	_composing = WorkerThreadPool.add_task(func() -> void:
		var spot := {}
		var up := 0.0
		if has_stone:
			spot = GreatSites.stage(shape, foot, free, eyes)
			if spot.is_empty():
				spot = {"pos": Vector3(foot) + Vector3(0.5, WS.GREAT_HOVER_HIGH, 0.5), "lands": false}
			up = GreatSites.rise(shape, foot, place.origin)
		var ground := func(x: float, z: float) -> float: return shape.surface_height(floori(x), floori(z))
		into.append(DragonWaking.compose(from, place.origin, yaw, spot, Vector3(foot) + Vector3(0.5, 0, 0.5), ground, up, people)),
		true, "Réveil du dragon")


func _watch_waking() -> void:
	if waking == null:
		if _composing < 0 or not WorkerThreadPool.is_task_completed(_composing):
			return
		WorkerThreadPool.wait_for_task_completion(_composing)
		_composing = -1
		waking = _composed.pop_back()
		waking.start = maxf(_wake_from, clock - DragonWaking.STIR + 0.5)
		doing[GreatBeasts.DRAGON]["activity"] = GreatRoute.Activity.WAKING
		_tell(GreatBeasts.DRAGON)
		return
	var t := clock - waking.start
	if t >= DragonWaking.STIR and not _said.has("stir"):
		_said["stir"] = true
		_put_down_riders()
		var heard := _near(waking.stage, WS.GREAT_HEARD_DISTANCE)
		for p in _near(waking.nest, WS.GREAT_HEARD_DISTANCE):
			if not heard.has(p):
				heard.append(p)
		for p in heard:
			_say(p, STIR_TEXT)
	if not is_finite(waking.opened):
		var since := t - waking.landed()
		if since < WS.GREAT_OPEN_LEAST:
			return
		var near := _near(waking.stage, WS.GREAT_LOOK_DISTANCE)
		var away := near.filter(func(p: ServerPlayer) -> bool: return not _looks_at(p, waking.stage + Vector3.UP * WS.GREAT_NEST_TOP))
		for p: ServerPlayer in away:
			_say(p, BEHIND_TEXT)
		if away.is_empty() or since >= WS.GREAT_OPEN_WAIT:
			_open_eyes(near)
	elif t >= waking.ends():
		waking = null
		_rest(GreatBeasts.DRAGON, nest.place.origin)
		_tell(GreatBeasts.DRAGON)


## Il ouvre les yeux : c'est fait, une fois pour toutes, et c'est écrit tout de suite.
func _open_eyes(near: Array[ServerPlayer]) -> void:
	_dragon()["awake_day"] = maxi(DayCycle.day_number(server.world_time), 1)
	store_file()
	if waking == null:
		return
	waking.opened = clock + 0.3
	waking.watch.clear()
	for p in near:
		waking.watch.append(p.peer_id)
		server.journal_keeper.note(p, Journal.GRANDES, GreatBeasts.DRAGON)
	_tell(GreatBeasts.DRAGON)


static func _looks_at(p: ServerPlayer, at: Vector3) -> bool:
	var ahead := Basis(Vector3.UP, p.yaw) * Basis(Vector3.RIGHT, p.pitch) * Vector3.FORWARD
	return ahead.angle_to(at - p.eye_position()) <= WS.GREAT_OPEN_ANGLE


## Qui se tient sur lui se retrouve au sol, à côté : ni chute, ni forces perdues.
func _put_down_riders() -> void:
	for p in _near(nest.place.origin, DragonNest.HALF * 1.5):
		var top := nest.top_at(p.position.x, p.position.z)
		if absf(p.position.y - top) > 3.0:
			continue
		var out := p.position - nest.place.origin
		out.y = 0.0
		out = (out if out.length() > 0.5 else Vector3.RIGHT).normalized() * (DragonNest.HALF + 2.5)
		var to := nest.place.origin + out
		var cell := Vector3i(floori(to.x), server.world.shape.surface_height(floori(to.x), floori(to.z)), floori(to.z))
		var stand: Variant = Standing.nearest(cell, server.world.get_block,
			func(c: Vector3i) -> bool: return not nest.columns().has_point(Vector2i(c.x, c.z)))
		if stand == null:
			continue
		server.put_player_at(p, Vector3(stand) + Vector3(0.5, 0, 0.5))
		_say(p, PUT_DOWN_TEXT, false)


## Liste de `count` entiers du champ `field` de `key`, dans le monde ; sinon null.
func _ints(key: String, field: String, count: int) -> Variant:
	var d: Variant = saved.get(key)
	var v: Variant = d.get(field) if d is Dictionary else null
	if not v is Array or v.size() != count:
		return null
	for n: Variant in v:
		if not (n is float or n is int) or not is_finite(n) or n < 0 or n >= WS.WORLD_SIZE:
			return null
	return v.map(func(n: Variant) -> int: return int(n))


# --- Le temps, les messages -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if status == Status.SEARCHING and WorkerThreadPool.is_task_completed(_task):
		_settle()
	if status != Status.ACTIVE:
		return
	clock += delta
	_since_told += delta
	if _since_told >= WS.GREAT_CLOCK_INTERVAL:
		_since_told = 0.0
		_send({"clock": clock})
	_since_check += delta
	if _since_check >= WS.GREAT_CHECK and nest != null:
		_since_check = 0.0
		if _composing >= 0 or waking != null:
			_watch_waking()
		elif not is_awake():
			_watch_sleep()


## Change ce que fait `key`, et le dit à chacun.
func set_doing(key: String, activity: GreatRoute.Activity, route: GreatRoute, passengers := []) -> void:
	doing[key] = {"activity": activity, "route": route, "passengers": passengers}
	_tell(key)


func _tell(key: String) -> void:
	_send(entry(key))


## Aux joueurs entrés seulement.
func _send(state: Dictionary) -> void:
	for id: int in server.players:
		server.game.receive_great.rpc_id(id, state)


## Une créature, telle qu'elle part (receive_great).
func entry(key: String) -> Dictionary:
	var d: Dictionary = doing[key]
	var scene: Variant = waking.to_network() if key == GreatBeasts.DRAGON and waking != null else null
	return {"scene": scene, "key": key, "activity": d["activity"], "route": (d["route"] as GreatRoute).to_network(), "clock": clock,
		"passengers": d["passengers"]}


## Pour qui entre (world_info["great"]).
func network_state() -> Dictionary:
	return {"clock": clock, "beasts": doing.keys().map(entry)}


## Un joueur leur demande quelque chose. "" si c'est accepté, sinon pourquoi, pour le
## journal et les tests : rien n'est dit au joueur. `value` : un cap ("point").
func ask(_p: ServerPlayer, key: String, request: String, value: float) -> String:
	if not doing.has(key):
		return "créature absente"
	if not WS.GREAT_REQUESTS.has(request) or not is_finite(value):
		return "demande inconnue"
	return "pas encore"


# --- Sauvegarde ---------------------------------------------------------------------------

func to_save() -> Dictionary:
	var d := _extra.duplicate(true)
	d.merge({"format": WS.GREAT_SAVE_FORMAT, "clock": clock, "beasts": saved}, true)
	return d


func store_file() -> Error:
	return server.save.store_great_beasts(to_save()) if status == Status.ACTIVE else OK
