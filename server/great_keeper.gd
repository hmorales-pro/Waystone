class_name GreatKeeper
extends Node
## Gardien des grandes créatures (docs/plan_creatures.md §5), côté serveur : nœud enfant de
## GameServer, qui n'existe que si la règle « waystone:great_beasts » est vraie. La seed
## propose leurs lieux (GreatSites, dans un fil : une seconde environ), le serveur les
## retient une fois, great_beasts.json fait foi ensuite. Ni bloc, ni relief.
##
## Pour l'instant (étape G1) : le dragon dort à son nid, la tortue à son mouillage, le géant
## n'est pas là, et ce qu'un joueur leur demande est lu puis laissé sans effet.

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

var _extra := {}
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
	doing[key] = {"activity": GreatRoute.Activity.ASLEEP, "passengers": [],
		"route": GreatRoute.standing(at, GreatSites.facing(server.world.shape, Vector2i(floori(at.x), floori(at.z))))}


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
	return {"key": key, "activity": d["activity"], "route": (d["route"] as GreatRoute).to_network(), "clock": clock,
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
