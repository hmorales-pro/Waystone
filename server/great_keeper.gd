class_name GreatKeeper
extends Node
## Gardien des grandes créatures (docs/plan_creatures.md §5), côté serveur : nœud enfant de
## GameServer, qui n'existe que si la règle « waystone:great_beasts » est vraie. La seed
## propose leurs lieux (GreatSites, dans un fil : une seconde environ), le serveur les
## retient une fois, great_beasts.json fait foi ensuite. Ni bloc, ni relief.
##
## Pour l'instant (étape G4) : le dragon dort à son nid, se réveille une fois (DragonWaking),
## puis vole (DragonFlight) : sa ronde de l'après-midi, son ombre sur chacun, le soir près
## d'une pierre rallumée. La tortue et le géant ont leur gardien à eux (TurtleKeeper,
## GiantKeeper), et ce qu'un joueur leur demande est lu puis laissé sans effet.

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

## Le dos du dragon là où il est couché, à son nid ou près d'une pierre (en vol : là d'où
## il est parti), son réveil en cours, son vol en cours.
var nest: DragonNest
## Son dos à son nid, une fois relevé : lui parti, dit si l'on a bâti là où il se couche.
var _home_back: DragonNest
var waking: DragonWaking
var flight: DragonFlight

## Ce que fait un bloc refusé (GameServer._EXPLAINED_PREFIXES).
const WARM_REFUSAL := "ce rocher est tiède"
const LYING_REFUSAL := "le dragon est couché là"
const COMING_REFUSAL := "le dragon va se coucher là"
const NEAR_REFUSAL := "trop près d'un rocher qui respire"
const NEAR_AWAKE_REFUSAL := "trop près du dragon"
const BREATH_TEXT := "Quelque chose respire, tout près d'ici."
const STIR_TEXT := "Quelque chose remue, tout près d'ici."
const NIGHT_TEXT := "Quelque chose remue dans son sommeil. Reviens au jour."
const BEHIND_TEXT := "Un souffle tiède, tout près de toi. Retourne-toi."
const SHADOW_TEXT := "Une grande ombre passe sur toi. Lève les yeux."
const ROOM_TEXT := "Il se couche en rond, et te laisse une petite place à côté de lui."
const PUT_DOWN_TEXT := "Le rocher s'étire. Il te repose doucement à terre."
const PUT_DOWN_AWAKE_TEXT := "Le dragon s'étire. Il te repose doucement à terre."

## Le géant et ses nuits ; null tant qu'il ne se montre pas (GreatBeasts.is_met).
var giant: GiantKeeper
## La tortue-île ; null tant qu'elle n'a pas de place, ou si la sienne ne se lit pas.
var turtle: TurtleKeeper

var _extra := {}
var _composing := -1
var _composed: Array[DragonWaking] = []
var _wake_from := 0.0
var _since_check := 0.0
var _may_search := true # bases et pierres se lisent : un lieu peut se chercher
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
	_may_search = not bases_unreadable and not server.waystone_keeper.status in [WaystoneKeeper.Status.UNREADABLE, WaystoneKeeper.Status.DEFERRED]
	var home: Variant = _home()
	if home != null and not _can_lie(home): # on a bâti par là : est-ce dans son corps ?
		var at := Vector3(home) + Vector3(0.5, 0, 0.5)
		_home_back = DragonNest.begin(Transform3D(Basis(Vector3.UP, GreatSites.facing(server.world.shape, Vector2i(home.x, home.z))), at))
		while not survey(_home_back, server.world):
			pass
		_home_back.lay()
	if saved.has(GreatBeasts.DRAGON) and saved.has(GreatBeasts.TURTLE):
		_begin()
	elif not _may_search:
		status = Status.DEFERRED
		push_warning("Grandes créatures : leurs lieux seront cherchés à une prochaine ouverture (bases ou pierres illisibles)")
	else:
		_search()


func _exit_tree() -> void:
	_finish_task()
	if giant != null:
		giant.close()
	if turtle != null:
		turtle.close()
	if _composing >= 0:
		WorkerThreadPool.wait_for_task_completion(_composing)
	if _laying >= 0:
		WorkerThreadPool.wait_for_task_completion(_laying)
	if _planning >= 0:
		WorkerThreadPool.wait_for_task_completion(_planning)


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
	var home: Variant = _home()
	var want_nest := not saved.has(GreatBeasts.DRAGON) or home != null and not _can_lie(home)
	var want_mooring := not saved.has(GreatBeasts.TURTLE)
	var hers := TurtleKeeper.read(saved.get(GreatBeasts.TURTLE))
	var built_on := not hers.is_empty() and not _can_stay(hers["at"])
	var go := TurtleKeeper.is_free.bind(_kept_rects(), server.world.edits)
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
				found["mooring"] = way[GreatSites.mooring(shape, spawn, way, true)]
		if built_on:
			var at := Vector2(hers["at"].x, hers["at"].z)
			for p in GreatSites.loop(shape, go):
				if not found.has("moved") or p.distance_to(at) < at.distance_to(found["moved"]):
					found["moved"] = p, false, "Lieux des grandes créatures")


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


## Ce que le géant évite : les mêmes, là où le dragon est couché ou va se coucher, son nid,
## et les rochers des filons.
func giant_avoids() -> Array[Rect2i]:
	var out := _kept_rects()
	out.append_array(_rock_rects())
	var home: Variant = _home()
	if home != null:
		out.append(_around(Vector2i(home.x, home.z), WS.GREAT_NEST_HALF))
	if server.bases.kept.has(GreatBeasts.DRAGON): # la tortue est au large : elle ne change pas ses nuits
		out.append(server.bases.kept[GreatBeasts.DRAGON][0])
	return out


## Rien n'est-il bâti, creusé ni réservé dans ces colonnes ? Appelée dans un fil aussi :
## `edits` a son verrou, `kept` est une copie.
static func is_free(rect: Rect2i, kept: Array[Rect2i], edits: ChunkEdits) -> bool:
	for r in kept:
		if r.intersects(rect):
			return false
	return not edits.has_edits_in(Vector3i(rect.position.x, 0, rect.position.y), Vector3i(rect.end.x - 1, WS.WORLD_HEIGHT - 1, rect.end.y - 1))


## Peut-il se coucher en `at`, la case au-dessus du sol ? Ni base, ni zone d'une pierre, ni
## rien de posé là où il s'étendrait, ou dans son corps si on le connaît (`back`) : ce qu'on
## a bâti tout contre lui ne le gêne pas. Un trou ou deux non plus.
static func is_bed_free(at: Vector3i, back: DragonNest, kept: Array[Rect2i], edits: ChunkEdits) -> bool:
	var columns := _around(Vector2i(at.x, at.z), WS.GREAT_NEST_HALF)
	for r in kept:
		if r.intersects(columns):
			return false
	var middle := Vector3(at) + Vector3(0.5, 0, 0.5)
	var dug := [0]
	return not edits.has_edits_in(Vector3i(columns.position.x, 0, columns.position.y), Vector3i(columns.end.x - 1, WS.WORLD_HEIGHT - 1, columns.end.y - 1),
		func(cell: Vector3i, id: int) -> bool:
			if not (back.keeps(cell) if back != null else DragonNest.awaits(middle, cell)):
				return true
			dug[0] += int(id == Blocks.AIR)
			return id == Blocks.AIR and dug[0] <= WS.GREAT_NEST_DUG)


func _can_lie(at: Vector3i) -> bool:
	var known := _home_back != null and Vector3i(_home_back.place.origin.floor()) == at
	return is_bed_free(at, _home_back if known else null, _kept_rects(), server.world.edits)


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
			var d := _dragon()
			d["nest"] = [n.x, n.y, n.z]
			if not is_awake(): # endormi, c'est la pierre de ce nid-là qui le réveille
				d["stone"] = _found["stone"]
				d.erase("lit_day")
			saved[GreatBeasts.DRAGON] = d
		else:
			again = true
	if _found.has("mooring"):
		var m: Vector2 = _found["mooring"]
		if is_free(_around(Vector2i(m), WS.GREAT_TURTLE_HALF), kept, server.world.edits):
			saved[GreatBeasts.TURTLE] = {"mooring": [int(m.x), int(m.y)], "met": false, "along": 0.0, "way": 1}
			_turn_her()
		else:
			again = true
	if _found.has("moved"): # on a bâti là où elle dormait, pendant qu'elle n'y était pas
		var m: Vector2 = _found["moved"]
		if _can_stay(Vector3(m.x, 0, m.y)):
			saved[GreatBeasts.TURTLE]["mooring"] = [int(m.x), int(m.y)]
			saved[GreatBeasts.TURTLE].erase("yaw")
			_turn_her()
		else:
			again = true
	if again:
		_search()
		return
	if not saved.has(GreatBeasts.GIANT):
		saved[GreatBeasts.GIANT] = {}
	_begin(true)
	store_file()
	for id: int in server.players: # la règle vient d'être allumée, quelqu'un était là
		var to: Variant = _out_of_them(server.players[id])
		if to != null:
			server.put_player_at(server.players[id], to)
	for key: String in doing:
		_tell(key)


## Neuve à sa place : tournée dans le sens de sa route.
func _turn_her() -> void:
	saved[GreatBeasts.TURTLE]["yaw"] = TurtleKeeper.read(saved[GreatBeasts.TURTLE])["yaw"]


## Peut-elle dormir là ? Ce qu'on a pris n'y change rien.
func _can_stay(at: Vector3) -> bool:
	return TurtleKeeper.is_free(_around(Vector2i(floori(at.x), floori(at.z)), WS.GREAT_TURTLE_BERTH), _kept_rects(), server.world.edits)


static func _around(at: Vector2i, half: int) -> Rect2i:
	return Rect2i(at - Vector2i.ONE * half, Vector2i.ONE * (2 * half + 1))


## Chacune à sa place, d'après la sauvegarde. Un champ d'une forme inconnue : elle n'est
## pas là dans cette partie, et ce qui est écrit d'elle reste. On a bâti au nid du dragon
## pendant qu'il n'y était pas (règle éteinte, version d'avant), ou là où dort la tortue : une
## autre place se cherche ; sans autre place (`searched`), il n'est pas là non plus.
func _begin(searched := false) -> void:
	var home: Variant = _home()
	var free: bool = home != null and _can_lie(home)
	var hers := TurtleKeeper.read(saved.get(GreatBeasts.TURTLE))
	var floats: bool = not hers.is_empty() and (not _may_search or _can_stay(hers["at"]))
	if not searched and _may_search and (home != null and not free or not hers.is_empty() and not floats):
		_search()
		return
	status = Status.ACTIVE
	if free:
		_rest(GreatBeasts.DRAGON, Vector3(home) + Vector3(0.5, 0, 0.5))
	if floats:
		turtle = TurtleKeeper.new(self)
		var at := turtle.moment().place
		doing[GreatBeasts.TURTLE] = {"activity": GreatRoute.Activity.ASLEEP, "passengers": [],
			"route": GreatRoute.standing(at.origin, at.basis.get_euler().y)}
	if GreatBeasts.is_met(GreatBeasts.GIANT):
		giant = GiantKeeper.new(self)


## `yaw` : comme il s'est couché ; sans rien, celui que la seed donne à cet endroit.
func _rest(key: String, at: Vector3, yaw := INF) -> void:
	var awake := key == GreatBeasts.DRAGON and is_awake()
	doing[key] = {"activity": GreatRoute.Activity.REST if awake else GreatRoute.Activity.ASLEEP, "passengers": [],
		"route": GreatRoute.standing(at, yaw if is_finite(yaw) else GreatSites.facing(server.world.shape, Vector2i(floori(at.x), floori(at.z))))}
	if key == GreatBeasts.DRAGON:
		_lie_down()


# --- Le dragon à son nid -----------------------------------------------------------------

var _laying := -1


## Relève son dos, là où il est couché ; ses colonnes sont à lui, couché ou non.
func _lie_down() -> void:
	if _laying >= 0:
		WorkerThreadPool.wait_for_task_completion(_laying)
		_laying = -1
	var route: GreatRoute = doing[GreatBeasts.DRAGON]["route"]
	var place := route.transform_at(clock)
	nest = DragonNest.begin(place)
	_keep_clear(GreatBeasts.DRAGON, nest.columns(), _near_refusal())


## Relève un peu du sol sous lui, puis son dos dans un fil ; vrai une fois tout relevé.
func _watch_lying() -> void:
	if nest == null or nest.is_laid() and _laying < 0:
		return
	if _laying < 0:
		if survey(nest, server.world):
			_laying = WorkerThreadPool.add_task(nest.lay, false, "Dos du dragon")
	elif WorkerThreadPool.is_task_completed(_laying):
		_know_back()


func _know_back() -> void:
	WorkerThreadPool.wait_for_task_completion(_laying)
	_laying = -1
	if _home() == Vector3i(nest.place.origin.floor()):
		_home_back = nest


## Le même relevé chez le serveur et chez les joueurs, un rang par image : d'un trait, il se
## verrait. Vrai une fois fini.
static func survey(back: DragonNest, world: World) -> bool:
	var high := back.place.origin.y + WS.GREAT_NEST_TOP
	return back.survey(func(x: float, z: float) -> float: return world.shown_floor(x, z, high))


## Aucune base ne prend les colonnes où est, ou va se coucher, la créature `key`.
func _keep_clear(key: String, columns: Rect2i, text: String) -> void:
	server.bases.kept[key] = [columns, text]


func _near_refusal() -> String:
	return NEAR_AWAKE_REFUSAL if is_awake() else NEAR_REFUSAL


## A-t-il déjà ouvert les yeux dans ce monde ?
func is_awake() -> bool:
	return SaveData.int_of(_dragon().get("awake_day")) > 0


func _dragon() -> Dictionary:
	var d: Variant = saved.get(GreatBeasts.DRAGON)
	return d if d is Dictionary else {}


## Couché là, il porte, il arrête, il refuse ; au début de son réveil, il n'a pas bougé.
func _is_lying() -> bool:
	return nest != null and flight == null and nest.is_laid() and (waking == null or clock - waking.start < DragonWaking.STIR)


## Pourquoi le bloc `cell` ne se prend ni ne se pose à cause de lui ; "" : il ne gêne pas.
## En l'air, sa place l'attend : ce qu'on y bâtirait serait sous lui (GreatField.keeps).
func build_refusal(cell: Vector3i) -> String:
	if _is_lying():
		if not nest.keeps(cell):
			return ""
		return LYING_REFUSAL if is_awake() else WARM_REFUSAL
	if nest != null and DragonNest.awaits((doing[GreatBeasts.DRAGON]["route"] as GreatRoute).points[0], cell):
		return COMING_REFUSAL
	return ""


## Pourquoi le bloc `cell` ne se pose pas à cause d'eux. La tortue ne regarde que la pose :
## prendre un bloc près d'elle ne la gêne jamais.
func place_refusal(cell: Vector3i) -> String:
	var refusal := build_refusal(cell)
	return TurtleRules.place_refusal(turtle.moment(), cell) if refusal == "" and turtle != null else refusal


## Hauteur du dos de l'un d'eux sous l'un des `points` (pieds d'un joueur), à `reach` au plus
## sous `feet` ; -INF : rien.
func back_under(points: Array, feet: float, reach: float) -> float:
	var out := -INF
	if _is_lying():
		for p: Vector2 in points:
			var y := nest.top_at(p.x, p.y)
			if y <= feet + WS.BODY_EDGE_SINK and feet - y <= reach:
				out = maxf(out, y)
	return maxf(out, turtle.back_under(points, feet, reach)) if turtle != null else out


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
	kept.append_array(_rock_rects())
	if giant != null:
		kept.append_array(giant.columns())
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
		var near := _witnesses()
		if near.is_empty() and since < WS.GREAT_OPEN_WAIT:
			return
		var away := near.filter(func(p: ServerPlayer) -> bool: return not _looks_at(p, waking.stage + Vector3.UP * WS.GREAT_NEST_TOP))
		for p: ServerPlayer in away:
			_say(p, BEHIND_TEXT)
		if near.is_empty():
			_go_back()
		elif away.is_empty() or since >= WS.GREAT_OPEN_WAIT:
			_open_eyes(near)
	elif t >= waking.ends():
		waking = null
		_rest(GreatBeasts.DRAGON, nest.place.origin)
		_put_down_riders(ROOM_TEXT, true)
		_tell(GreatBeasts.DRAGON)


## Ceux devant qui il ouvrira les yeux : près de lui, ou près de sa pierre, là où l'on est
## quand on le réveille.
func _witnesses() -> Array[ServerPlayer]:
	var out := _near(waking.stage, WS.GREAT_LOOK_DISTANCE)
	var stone := _stone()
	for p: ServerPlayer in _near(Vector3(stone.pos), WS.GREAT_WAKE_DISTANCE) if stone != null else []:
		if not out.has(p):
			out.append(p)
	return out


## Tout le monde est parti : il rentre se coucher sans avoir ouvert les yeux, et ce sera à
## refaire à la prochaine visite.
func _go_back() -> void:
	waking.missed = true
	waking.opened = clock - DragonWaking.GAZE + DragonWaking.MISSED
	_dragon()["lit_day"] = DayCycle.day_number(server.world_time)
	for said: Variant in _said.keys():
		if said is String or said[1] == STIR_TEXT:
			_said.erase(said)
	store_file()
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
		_note(p)
	_tell(GreatBeasts.DRAGON)


## Sa page est à qui l'a vu éveillé : à son réveil, couché devant soi, ou son ombre sur soi.
func _note(p: ServerPlayer) -> void:
	if not p.journal.has(Journal.GRANDES, GreatBeasts.DRAGON):
		server.journal_keeper.note(p, Journal.GRANDES, GreatBeasts.DRAGON)


static func _looks_at(p: ServerPlayer, at: Vector3) -> bool:
	var ahead := Basis(Vector3.UP, p.yaw) * Basis(Vector3.RIGHT, p.pitch) * Vector3.FORWARD
	return ahead.angle_to(at - p.eye_position()) <= WS.GREAT_OPEN_ANGLE


## Qui se tient sur lui se retrouve au sol, à côté : ni chute, ni forces perdues.
func _put_down_riders(text := "", all := false) -> void:
	if text == "":
		text = PUT_DOWN_AWAKE_TEXT if is_awake() else PUT_DOWN_TEXT
	for p in _near(nest.place.origin, DragonNest.HALF * 1.5):
		var top := nest.top_at(p.position.x, p.position.z)
		if all: # personne ne reste dessous
			var up := p.position.y - nest.place.origin.y
			if not nest.columns().has_point(Vector2i(floori(p.position.x), floori(p.position.z))) or up > 6.0 \
					or up < -WS.GREAT_NEST_DROP_MOST - 1.0: # dans sa galerie, sous la montagne
				continue
		elif absf(p.position.y - top) > 3.0:
			continue
		var to: Variant = _beside(p.position)
		if to == null:
			continue
		server.put_player_at(p, to)
		_say(p, text, false)


## Où se tenir debout à côté de lui, en s'écartant depuis `from` ; null : nulle part.
func _beside(from: Vector3) -> Variant:
	var out := from - nest.place.origin
	out.y = 0.0
	out = (out if out.length() > 0.5 else Vector3.RIGHT).normalized() * (DragonNest.HALF + 2.5)
	var to := nest.place.origin + out
	var cell := Vector3i(floori(to.x), server.world.shape.surface_height(floori(to.x), floori(to.z)), floori(to.z))
	var stand: Variant = Standing.nearest(cell, server.world.get_block,
		func(c: Vector3i) -> bool: return not nest.columns().has_point(Vector2i(c.x, c.z)))
	return Vector3(stand) + Vector3(0.5, 0, 0.5) if stand != null else null


## Le joueur `p` revient là où il avait quitté la partie, et l'un d'eux y est depuis : debout à
## côté du dragon, à l'eau contre la tortue. Il n'en sortirait pas seul. Sur leur dos, il y reste.
func unstick(p: ServerPlayer) -> void:
	var to: Variant = _out_of_them(p)
	if to != null:
		p.position = to


func _out_of_them(p: ServerPlayer) -> Variant:
	var to: Variant = _out_of_him(p)
	return turtle.beside(p) if to == null and turtle != null else to


## Où mettre `p` s'il est dans le corps du dragon ; null : il n'y est pas.
func _out_of_him(p: ServerPlayer) -> Variant:
	if nest == null or flight != null or not nest.columns().has_point(Vector2i(floori(p.position.x), floori(p.position.z))):
		return null
	while _laying >= 0 or not nest.is_laid(): # le voile de l'arrivée cache ce temps-là
		if _laying >= 0:
			_know_back()
		elif survey(nest, server.world):
			_laying = WorkerThreadPool.add_task(nest.lay, true, "Dos du dragon")
	return _beside(p.position) if _is_lying() and nest.fills(p.position + Vector3.UP * WS.GREAT_INSIDE) else null


# --- Ses vols ------------------------------------------------------------------------------

## Vol en préparation dans un fil, et ce qu'il en sort : "flight", "passes", "stops", et "to"
## (où il se couchera), "nest" (son nouveau nid) pour un départ.
var _planning := -1
var _planned := {}
## Ceux que son ombre doit encore toucher dans ce vol : [{"key", "at", "t"}], dans l'ordre ;
## et ses étapes, pour refaire le chemin.
var _passes: Array = []
var _stops: Array = []
var _aimed := 0.0
var _left_at := 0.0
var _seen_at := {} # clé du joueur -> [place, horloge] au regard d'avant
var _new_nest: Variant = null
var _perch_day := 0


func _watch_flights() -> void:
	if _planning >= 0:
		if not WorkerThreadPool.is_task_completed(_planning):
			return
		WorkerThreadPool.wait_for_task_completion(_planning)
		_planning = -1
		_take_off() if flight == null else _bend()
	if flight != null:
		_watch_shadow()
		if clock - flight.start >= flight.duration():
			_land()
		return
	var phase := DayCycle.phase(server.world_time)
	var day := DayCycle.day_number(server.world_time)
	var home: Variant = _home()
	if home == null:
		return
	var top := nest.place.origin + Vector3.UP * WS.GREAT_NEST_TOP
	for p in _near(top, WS.GREAT_LOOK_DISTANCE):
		if not p.journal.has(Journal.GRANDES, GreatBeasts.DRAGON) and _looks_at(p, top) \
				and HerdSites.sight_clear(server.world.shape, p.eye_position(), top):
			_note(p)
	var away := Vector2(nest.place.origin.x - home.x - 0.5, nest.place.origin.z - home.z - 0.5).length() > 1.0
	if phase >= WS.GREAT_ROUND_FROM and _round_time() >= WS.GREAT_ROUND_LEAST:
		if SaveData.int_of(_dragon().get("round_day")) < day and _prepare_round(day, home):
			return
	if phase >= WS.GREAT_PERCH_FROM and phase <= WS.GREAT_PERCH_TO:
		if _perch_day != day and _prepare_perch():
			_perch_day = day
	elif away and is_day(server.world_time):
		if _can_lie(home):
			_prepare(home, [], INF)
		elif SaveData.int_of(_dragon().get("stay_day")) < day:
			_prepare(home, [], INF, 0, true) # on a bâti chez lui : il se cherche un autre nid


## Son nid (la case au-dessus du sol), ou null s'il ne se lit pas.
func _home() -> Variant:
	var v: Variant = _ints(GreatBeasts.DRAGON, "nest", 3)
	return Vector3i(v[0], v[1], v[2]) if v != null else null


## Secondes qui restent pour une ronde aujourd'hui.
func _round_time() -> float:
	return minf((WS.GREAT_ROUND_TO - DayCycle.phase(server.world_time)) * WS.DAY_LENGTH, WS.GREAT_ROUND_MOST)


## Ceux qui n'ont pas encore eu son ombre sur eux.
func _without_shadow() -> Array:
	var out := []
	var ids := server.players.keys()
	ids.sort()
	for id: int in ids:
		var p: ServerPlayer = server.players[id]
		if p.arrived and not p.great.has("shadow") and SaveData.int_of(p.great.get("shadow_tries")) < WS.GREAT_SHADOW_TRIES:
			out.append({"key": p.key, "at": p.position})
	return out


## La ronde du jour, s'il y en a une : d'abord ceux qui attendent son ombre ; sinon, un
## jour sur deux, son chemin à lui. Une base trop près de son nid, ou quelque chose dedans :
## il finit au nouveau.
func _prepare_round(day: int, home: Vector3i) -> bool:
	var people := _without_shadow()
	var free := _can_lie(home)
	var crowded := (_is_crowded(home) or not free) and SaveData.int_of(_dragon().get("stay_day")) < day
	if people.is_empty() and not crowded and day - SaveData.int_of(_dragon().get("round_day")) < WS.GREAT_ROUND_EVERY:
		return false
	if not server.players.values().any(func(p: ServerPlayer) -> bool: return p.arrived):
		return false # personne pour le voir : ce sera dès que quelqu'un vient
	if not free and not crowded:
		return false # nulle part où finir
	_prepare(home, people, _round_time() - 1.5, day, crowded)
	return true


func _is_crowded(home: Vector3i) -> bool:
	for id: int in server.bases.bases:
		var rect := BaseZone.rect((server.bases.bases[id] as BaseManager.BaseData).totem)
		if rect.grow(WS.GREAT_NEST_BASE).has_point(Vector2i(home.x, home.z)):
			return true
	return false


## Prépare un départ vers `to` dans un fil. `day` : une ronde de ce jour-là. `move` : vers
## un nouveau nid, s'il s'en trouve un.
func _prepare(to: Vector3i, people: Array, limit: float, day := 0, move := false) -> void:
	var shape := server.world.shape
	var from := {"pos": nest.place.origin, "yaw": nest.place.basis.get_euler().y}
	var start := clock + 0.5
	var time := server.world_time + 0.5 / WS.DAY_LENGTH
	var built := _is_built.bind(server.world.edits)
	var def := GreatBeasts.beast(GreatBeasts.DRAGON)
	var kept := _kept_rects()
	for id: int in server.bases.bases:
		kept.append(BaseZone.rect((server.bases.bases[id] as BaseManager.BaseData).totem).grow(WS.GREAT_NEST_BASE + 1))
	var free := is_free.bind(kept, server.world.edits)
	var stones: Array[Vector3i] = []
	if move:
		for key in _stone_keys():
			stones.append((server.waystone_keeper.state.stones[key] as Waystones.Stone).pos)
	var spawn := server.spawn_point
	var into := {"day": day}
	var stays := not move or _can_lie(to) # sans nouveau nid, l'ancien ira
	_planned = into
	_planning = WorkerThreadPool.add_task(func() -> void:
		var end := to
		if move:
			var n := GreatSites.nest(shape, spawn, stones, free)
			if n.is_empty():
				into["stay"] = true
				if not stays:
					return
			else:
				end = n["nest"]
				into["nest"] = end
		var place := Transform3D(Basis(Vector3.UP, GreatSites.facing(shape, Vector2i(end.x, end.z))), Vector3(end) + Vector3(0.5, 0, 0.5))
		var stops := DragonRound.order(people, from["pos"], (limit - 20.0) * float(def["speed"])) if not people.is_empty() else []
		if day > 0: # après eux, ou sans eux, son chemin à lui
			stops.append_array(DragonRound.ring(shape, place.origin, day))
		into.merge(DragonRound.plan(shape, from, place, start, time, stops, limit, built, def["speed"], def["turn"]))
		into["to"] = place, false, "Vol du dragon")


static func _is_built(at: Vector2, above: float, edits: ChunkEdits) -> bool:
	var c := Vector2i(at.floor())
	return edits.has_edits_in(Vector3i(c.x - 6, maxi(floori(above), 0), c.y - 6), Vector3i(c.x + 6, WS.WORLD_HEIGHT - 1, c.y + 6))


## Le soir : près de la pierre rallumée la plus proche d'un joueur, s'il s'y trouve un
## replat libre ; sinon il reste où il est. Faux : personne n'est là, ce n'est pas réglé.
func _prepare_perch() -> bool:
	var state := server.waystone_keeper.state
	if state == null or not server.waystone_keeper.is_active():
		return true
	var anyone := false
	var best := INF
	var foot := Vector3i.ZERO
	var kept := _kept_rects()
	for id: int in server.players:
		var p: ServerPlayer = server.players[id]
		if not p.arrived:
			continue
		anyone = true
		kept.append(_around(Vector2i(floori(p.position.x), floori(p.position.z)), 3))
		for key in _stone_keys():
			var s: Waystones.Stone = state.stones[key]
			var d := Vector2(s.pos.x - p.position.x, s.pos.z - p.position.z).length()
			if s.lit and d < best:
				best = d
				foot = s.pos
	if not is_finite(best):
		return anyone
	kept.append_array(_rock_rects())
	if giant != null:
		kept.append_array(giant.columns())
	var free := is_free.bind(kept, server.world.edits)
	var shape := server.world.shape
	var from := {"pos": nest.place.origin, "yaw": nest.place.basis.get_euler().y}
	var start := clock + 0.5
	var built := _is_built.bind(server.world.edits)
	var time := server.world_time
	var def := GreatBeasts.beast(GreatBeasts.DRAGON)
	var into := {}
	_planned = into
	_planning = WorkerThreadPool.add_task(func() -> void:
		var spot := GreatSites.perch(shape, foot, free)
		if spot.x < 0:
			return
		# La tête du côté de la pierre : c'est de là qu'on vient le voir.
		var yaw := atan2(spot.x - foot.x, spot.z - foot.z) - DragonNest.HEAD_YAW
		var place := Transform3D(Basis(Vector3.UP, yaw), Vector3(spot) + Vector3(0.5, 0, 0.5))
		into.merge(DragonRound.plan(shape, from, place, start, time, [], INF, built, def["speed"], def["turn"]))
		into["to"] = place, false, "Le dragon, le soir")
	return true


## Les rochers des filons, qu'il ne recouvre pas.
func _rock_rects() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var state := server.waystone_keeper.state
	for rocks: Array in state.veins.values() if state != null else []:
		for rock: Dictionary in rocks:
			var pos: Vector3i = rock["pos"]
			out.append(_around(Vector2i(pos.x, pos.z), 1))
	return out


## Le vol est prêt : il s'en va.
func _take_off() -> void:
	if _planned.has("stay"):
		_dragon()["stay_day"] = DayCycle.day_number(server.world_time)
	var day: int = _planned.get("day", 0)
	if day > 0 and not _planned.has("flight"):
		_dragon()["round_day"] = day
	if not _planned.has("flight"):
		return
	var to: Transform3D = _planned["to"]
	if not _can_lie(Vector3i(to.origin.floor())): # on vient d'y bâtir : il cherchera mieux
		_perch_day = 0
		return
	if day > 0:
		_dragon()["round_day"] = day
	flight = _planned["flight"]
	flight.start = maxf(flight.start, clock)
	_passes = _planned["passes"]
	_stops = _planned["stops"]
	_new_nest = _planned.get("nest")
	_seen_at.clear()
	_aimed = clock
	_left_at = flight.start
	_put_down_riders()
	doing[GreatBeasts.DRAGON] = {"activity": GreatRoute.Activity.MOVING, "passengers": [],
		"route": GreatRoute.standing(to.origin, to.basis.get_euler().y)}
	_keep_clear(GreatBeasts.DRAGON, _around(Vector2i(floori(to.origin.x), floori(to.origin.z)), WS.GREAT_NEST_HALF), _near_refusal())
	store_file()
	_tell(GreatBeasts.DRAGON)


## Le chemin refait remplace la suite de celui qu'il suit, à l'instant prévu pour cela, chez
## les joueurs comme ici : ils le reçoivent avant (GreatField.receive).
func _bend() -> void:
	if not _planned.has("flight") or clock > (_planned["flight"] as DragonFlight).start:
		return # trop tard : il garde son chemin, et l'on recommence
	_next = _planned
	_tell(GreatBeasts.DRAGON)


var _next := {}


## Où en est son ombre : qui la reçoit, qui la manque, vers qui il se tourne.
func _watch_shadow() -> void:
	if not _next.is_empty() and clock >= (_next["flight"] as DragonFlight).start:
		flight = _next["flight"]
		_passes = _next["passes"]
		_stops = _next["stops"]
		_next = {}
	var t := clock - flight.start
	if t < flight.leaves():
		return
	var body := flight.position_at(t)
	for id: int in server.players:
		var p: ServerPlayer = server.players[id]
		if not p.arrived or p.great.has("shadow") or not _is_sunny() \
				or DragonRound.miss(body, p.position, server.world_time) > WS.GREAT_SHADOW_NEAR:
			continue
		if _is_in_the_open(p):
			p.great["shadow"] = DayCycle.day_number(server.world_time)
			p.great.erase("shadow_tries")
			_say(p, SHADOW_TEXT)
			_note(p)
	while not _passes.is_empty() and t > float(_passes[0]["t"]) + 1.0:
		var p := _by_key(_passes[0]["key"])
		if p != null and not p.great.has("shadow"):
			p.great["shadow_tries"] = SaveData.int_of(p.great.get("shadow_tries")) + 1
		_drop_stop(_passes[0]["key"])
		_passes.pop_front()
	if clock - _aimed >= WS.GREAT_AIM_EVERY and _next.is_empty() and _planning < 0:
		_aimed = clock
		_aim(t)


func _drop_stop(key: String) -> void:
	for i in _stops.size():
		if _stops[i].get("key", "") == key:
			_stops = _stops.slice(i + 1)
			return


func _by_key(key: String) -> ServerPlayer:
	for id: int in server.players:
		if (server.players[id] as ServerPlayer).key == key:
			return server.players[id]
	return null


func _is_sunny() -> bool:
	var phase := DayCycle.phase(server.world_time)
	return phase >= WS.GREAT_DAY_FROM and phase <= WS.GREAT_DAY_TO


## Le soleil tombe-t-il sur ce joueur ? Relief, arbres, et ce qui est bâti au-dessus.
func _is_in_the_open(p: ServerPlayer) -> bool:
	var eye := p.eye_position()
	var sun := DayCycle.sun_direction(server.world_time)
	if not HerdSites.sight_clear(server.world.shape, eye, eye + sun * 160.0):
		return false
	for k in range(1, 48):
		var c := Vector3i((eye + sun * (k * 0.5)).floor())
		if c.y < WS.WORLD_HEIGHT and Blocks.is_solid(server.world.edits.get_block(c)):
			return false
	return true


## Celui qu'il cherche a marché : il infléchit son chemin, sans à-coup.
func _aim(t: float) -> void:
	if _passes.is_empty() or t < flight.leaves() + DragonFlight.UP and not flight.rolling:
		return
	var moved := false
	var fresh := {}
	for i in _passes.size():
		var p := _by_key(_passes[i]["key"])
		if p == null:
			continue
		var before: Array = _seen_at.get(p.key, [p.position, clock - 1.0])
		_seen_at[p.key] = [p.position, clock]
		var speed: Vector3 = (p.position - before[0]) / maxf(clock - before[1], 0.1)
		speed.y = 0.0
		if speed.length() > 12.0: # rentré chez lui d'un coup, pas en courant
			speed = Vector3.ZERO
		var left := float(_passes[i]["t"]) - t
		var there := p.position + speed * clampf(left, 0.0, 3.0)
		fresh[p.key] = there
		if i == 0:
			if left < 2.5:
				return
			moved = there.distance_to(_passes[i]["at"]) > maxf(WS.GREAT_AIM_SLACK, left * flight.route.speed * WS.GREAT_AIM_PART)
	if not moved:
		return
	var stops := []
	for s: Dictionary in _stops:
		stops.append({"key": s["key"], "at": fresh.get(s["key"], s["at"])} if s.has("at") else s)
	var ahead := 1.0
	var way := flight.way_at(t + ahead)
	var from := {"pos": flight.position_at(t + ahead), "yaw": atan2(-way.x, -way.z), "rolling": true}
	var route: GreatRoute = doing[GreatBeasts.DRAGON]["route"]
	var place := route.transform_at(clock)
	var shape := server.world.shape
	var start := clock + ahead
	var time := server.world_time + ahead / WS.DAY_LENGTH
	var limit := minf((WS.GREAT_ROUND_TO - DayCycle.phase(server.world_time)) * WS.DAY_LENGTH, WS.GREAT_ROUND_MOST - (clock - _left_at)) - ahead
	var built := _is_built.bind(server.world.edits)
	var def := GreatBeasts.beast(GreatBeasts.DRAGON)
	var into := {}
	_planned = into
	_planning = WorkerThreadPool.add_task(func() -> void:
		into.merge(DragonRound.plan(shape, from, place, start, time, stops, limit, built, def["speed"], def["turn"]))
		into["to"] = place, true, "Vol du dragon, la suite")


## Il se couche ; qui se trouvait là a sa place à côté.
func _land() -> void:
	flight = null
	_next = {}
	_passes = []
	_stops = []
	if _new_nest != null:
		_dragon()["nest"] = [_new_nest.x, _new_nest.y, _new_nest.z]
		_new_nest = null
		store_file()
	var route: GreatRoute = doing[GreatBeasts.DRAGON]["route"]
	_rest(GreatBeasts.DRAGON, route.points[0], route.yaw)
	_put_down_riders(ROOM_TEXT, true)
	_tell(GreatBeasts.DRAGON)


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
	_watch_lying()
	_since_told += delta
	if _since_told >= WS.GREAT_CLOCK_INTERVAL:
		_since_told = 0.0
		_send({"clock": clock})
	if giant != null:
		giant.tick(delta)
	if turtle != null:
		turtle.tick(delta)
	_since_check += delta
	if _since_check >= WS.GREAT_CHECK and nest != null:
		_since_check = 0.0
		if _composing >= 0 or waking != null:
			_watch_waking()
		elif not is_awake():
			_watch_sleep()
		else:
			_watch_flights()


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
	var follows: DragonFlight = _next.get("flight", flight)
	var way: Variant = follows.to_network() if key == GreatBeasts.DRAGON and follows != null else null
	var tour: Variant = turtle.way.to_network() if key == GreatBeasts.TURTLE and turtle != null else null
	return {"scene": scene, "flight": way, "walk": d["walk"].to_network() if d.has("walk") else null, "tour": tour, "key": key, "activity": d["activity"], "route": (d["route"] as GreatRoute).to_network(), "clock": clock,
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
	if turtle != null:
		turtle.to_save()
	var d := _extra.duplicate(true)
	d.merge({"format": WS.GREAT_SAVE_FORMAT, "clock": clock, "beasts": saved}, true)
	return d


func store_file() -> Error:
	return server.save.store_great_beasts(to_save()) if status == Status.ACTIVE else OK
