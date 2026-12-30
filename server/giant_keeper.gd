class_name GiantKeeper
extends RefCounted
## Le géant de mousse chez le serveur (docs/plan_creatures.md §3.3) : quelle nuit il vient,
## par où (GiantNight, dans un fil), devant qui il s'arrête, où il s'assied. Tenu par
## GreatKeeper, dont il prend l'horloge et les messages ; sa marche (GiantWalk) part une
## fois, puis à chaque arrêt. Rien de lui n'est sauvegardé que sa dernière nuit, une fois
## assis : la partie quittée avant, il revient.

const HEARD_TEXT := "Un pas lourd, entre les arbres, %s."
const SIDES: Array[String] = ["devant toi", "sur ta gauche", "derrière toi", "sur ta droite"]
const WELCOME_TEXT := "Il s'arrête, et se penche vers toi."
const HINT_TEXT := "Mets-toi sur son chemin et ne bouge plus : il s'arrêtera peut-être."
## Points gardés devant lui : en deçà, le chemin est celui que tous ont déjà.
const AHEAD := 2
const REFILL := 5
## Le passage fermé juste devant lui : il attend debout tant qu'il cherche, WAITS secondes à
## la fois, SHUT recherches vaines au plus, puis GOES secondes avant de repartir.
const WAITS := 3.0
const SHUT := 3
const GOES := 0.3
const SEAT_TAKEN := 500.0 # ce que vaut quelqu'un à sa place (`_seat_harm`)

var keeper: GreatKeeper
var server: GameServer
## Sa marche en cours, ou la dernière : assis, il en est au bout. Null : il n'est pas là.
var walk: GiantWalk

## Vitesse d'un joueur (blocs par seconde) ; les tests, qui font filer le temps, la donnent.
var pace := func(p: ServerPlayer) -> float: return p.ground_speed(Time.get_ticks_msec())

var _task := -1
var _planned := {}
var _kept := false # un chemin est prêt, mais son dernier pas est trop entamé : à la fin du pas
var _shut := 0 # recherches de suite qui n'ont rien trouvé plus loin
var _upright := 0 # le rang où il attendait debout, reparti : cet arrêt-là n'est pas une révérence
var _sites: GiantSites # ceux de la recherche en cours
var _goal := Vector2.ZERO
var _arrived := false
var _sits := false # c'est l'aube : il a choisi où s'asseoir
var _been: Array[Vector2] = [] # où il est déjà allé cette nuit
var _night := 0 # celle qu'il marche
var _done := 0 # la dernière où il s'est assis
var _stuck := false # assis, il n'a pas pu se relever
var _vain := {} # clé du joueur -> [recherches sans chemin, d'où, quelle nuit]
var _turns := {} # clé du joueur -> la dernière nuit où il est parti pour lui
var _visits := {} # clés de ceux qu'il est venu voir cette nuit -> est-il passé près d'eux ?
var _saw := {} # clé -> distance d'où on l'a vu, avant que sa page s'écrive
var _heard := {} # clés de ceux à qui son pas a été dit
var _still := {} # clé du joueur -> secondes sans bouger
var _welcomed := {} # clé -> horloge jusqu'à laquelle il ne s'arrête plus pour lui
var _since := 0.0
var _next_try := 0.0
var _next_look := 0.0
var _alone := 0.0


func _init(p_keeper: GreatKeeper) -> void:
	keeper = p_keeper
	server = p_keeper.server
	ShownGround.prepare_tables()


## La partie se ferme : la recherche en cours s'arrête, on ne l'attend pas jusqu'au bout.
func close() -> void:
	if _sites != null:
		_sites.stopped = true
	finish()


func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func tick(delta: float) -> void:
	_since += delta
	if _since < WS.GREAT_CHECK:
		return
	var passed := _since
	_since = 0.0
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		finish()
		_take_plan()
	elif _kept:
		_take_plan()
	if walk == null:
		if _task < 0 and keeper.clock >= _next_try and _night_left() >= WS.GREAT_GIANT_LEAST:
			_next_try = keeper.clock + WS.GREAT_GIANT_RETRY
			_come()
		return
	var m := walk.moment(keeper.clock)
	if m.over:
		_sit(m)
		return
	var at := walk.body(m).origin
	_meet(at)
	_watch_people(m, at, passed)
	_watch_way(m)
	_wait_for_way(m)


## Secondes avant qu'il s'asseye ; 0 le jour et le soir.
func _night_left() -> float:
	var phase := DayCycle.phase(server.world_time)
	if phase < WS.GREAT_GIANT_FROM and phase >= WS.GREAT_GIANT_SIT:
		return 0.0
	return fposmod(WS.GREAT_GIANT_SIT - phase, 1.0) * WS.DAY_LENGTH


func _saved() -> Dictionary:
	var d: Variant = keeper.saved.get(GreatBeasts.GIANT)
	if d is Dictionary:
		return d
	return {}


# --- Sa nuit ------------------------------------------------------------------------------

## Vient-il cette nuit, et pour qui : d'abord ceux qui ne l'ont jamais vu.
func _come() -> void:
	var night := DayCycle.night_number(server.world_time)
	if maxi(SaveData.int_of(_saved().get("night")), _done) >= night:
		return
	var waiting := _waiting(true)
	if waiting.is_empty() and GiantNight.comes(server.world.shape.world_seed, night):
		waiting = _waiting(false)
	if waiting.is_empty():
		return
	var who := waiting[0]
	var eyes := []
	for p: ServerPlayer in server.players.values():
		if p.arrived:
			eyes.append([p.eye_position(), p.yaw])
	_night = night
	_visits = {who.key: false}
	_turns[who.key] = night
	_been.clear()
	var target := who.position
	var luck := WorldFeatures.hash2(server.world.shape.world_seed, night, roundi(keeper.clock))
	_goal = _goal_from(target, luck)
	var to := _goal
	var steps := _steps_left()
	_plan(func(sites: GiantSites) -> Dictionary: return GiantNight.plan(sites, target, eyes, to, steps, luck))


## Ceux qui l'attendent en forêt : ceux qui ne l'ont jamais vu avant cette nuit (`never`) :
## la partie rouverte, elle continue ; ou les autres. D'abord celui pour qui il a le moins
## cherché, puis celui pour qui il n'est pas venu depuis le plus longtemps : chacun son tour.
## Trop de recherches sans chemin là où l'on est : plus cette nuit, il y en a d'autres.
func _waiting(never: bool) -> Array[ServerPlayer]:
	var out: Array[ServerPlayer] = []
	var night := DayCycle.night_number(server.world_time)
	for p: ServerPlayer in server.players.values():
		var is_new := SaveData.int_of(p.great.get("giant")) == night if p.great.has("giant") \
			else SaveData.int_of(p.great.get("giant_tries")) < WS.GREAT_GIANT_TRIES
		if p.arrived and is_new == never and _searches(p) < WS.GREAT_GIANT_SEARCHES and GiantNight.in_forest(server.world.shape, p.position):
			out.append(p)
	out.sort_custom(func(a: ServerPlayer, b: ServerPlayer) -> bool: return _rank(a) < _rank(b))
	return out


## Une nuit où il l'a rencontré compte comme son tour, même si la partie a été rouverte.
func _rank(p: ServerPlayer) -> Vector3i:
	return Vector3i(_searches(p), maxi(_turns.get(p.key, 0), SaveData.int_of(p.great.get("giant"))), p.peer_id)


func _searches(p: ServerPlayer) -> int:
	var v: Array = _vain.get(p.key, [0, p.position, 0])
	return v[0] if v[2] == DayCycle.night_number(server.world_time) and p.position.distance_to(v[1]) < WS.GREAT_GIANT_PASS_MOST else 0


## Où aller depuis `at` : jamais là où il a déjà été, ni tout près.
func _goal_from(at: Vector3, luck: int) -> Vector2:
	var goals := _goals().filter(func(g: Vector2) -> bool:
		return g.distance_to(Vector2(at.x, at.z)) > 80.0 and not _been.any(func(b: Vector2) -> bool: return b.distance_to(g) < 40.0))
	return GiantNight.goal(server.world.shape, at, goals, luck)


func _steps_left() -> int:
	return clampi(floori(_night_left() / WS.GREAT_GIANT_STEP), 0, WS.GREAT_ROUTE_POINTS_MAX - 8)


## En forêt : les cercles de la carte où une pierre se cherche encore ; à défaut, les
## pierres rallumées. Rien que la carte ne montre déjà.
func _goals() -> Array:
	var state := server.waystone_keeper.state
	if state == null or not server.waystone_keeper.is_active():
		return []
	var sought := []
	var lit := []
	for key in keeper._stone_keys():
		var s: Waystones.Stone = state.stones[key]
		var at := s.zone if not s.found else Vector2(s.pos.x, s.pos.z)
		if server.world.shape.biome_at(floori(at.x), floori(at.y)) != Biomes.FOREST:
			continue
		if s.revealed and not s.found:
			sought.append(at)
		elif s.lit:
			lit.append(at)
	return sought if not sought.is_empty() else lit


func _plan(work: Callable) -> void:
	var free := is_free.bind(keeper.giant_avoids(), server.world.edits, server.world.shape)
	var sites := GiantSites.make(server.world.shape, free, server.world.edits)
	_sites = sites
	var into := {}
	_planned = into
	# Pressée : elle dure des secondes, et la file peu pressée n'a parfois qu'un fil, celui
	# qui dessine le pays devant nous.
	_task = WorkerThreadPool.add_task(func() -> void:
		into.merge(work.call(sites)), true, "Chemin du géant")


## Rien n'est-il bâti, creusé ni gardé dans ces colonnes ? Un arbre abattu ne le gêne pas :
## une forêt où l'on vit reste la sienne. Appelée dans un fil aussi (GreatKeeper.is_free).
static func is_free(rect: Rect2i, kept: Array[Rect2i], edits: ChunkEdits, shape: WorldShape) -> bool:
	for r in kept:
		if r.intersects(rect):
			return false
	return not edits.has_edits_in(Vector3i(rect.position.x, 0, rect.position.y), Vector3i(rect.end.x - 1, WS.WORLD_HEIGHT - 1, rect.end.y - 1),
		func(cell: Vector3i, id: int) -> bool: return id == Blocks.AIR and shape.block_at(cell.x, cell.y, cell.z) in [Blocks.LOG, Blocks.LEAVES])


## Un chemin est prêt : il part, il se relève, ou il va plus loin.
func _take_plan() -> void:
	_kept = false
	if _night_left() <= 0.0:
		return # la nuit a passé pendant qu'il cherchait
	var points: PackedVector3Array = _planned.get("points", PackedVector3Array())
	if walk == null:
		if points.size() < 4: # on essaie encore, ou pour quelqu'un d'autre
			for key: String in _visits:
				var p := keeper._by_key(key)
				if p != null:
					_vain[key] = [_searches(p) + 1, p.position, _night]
			return
		if not _visits.keys().any(func(key: String) -> bool: return keeper._by_key(key) != null):
			return # parti entre-temps : sa nuit est à un autre
		walk = GiantWalk.make(points, keeper.clock + 0.5)
		_arrived = _planned["arrived"]
		_shut = 0
		_upright = 0
		_show(GreatRoute.Activity.MOVING)
		return
	var m := walk.moment(keeper.clock)
	if _planned.get("rises", false):
		var shift := SaveData.int_of(_planned.get("shift"))
		_stuck = points.size() < shift + 4
		if _stuck:
			return
		# Il part de ses deux pieds, chacun là où il est.
		walk = GiantWalk.make(points, keeper.clock - shift * WS.GREAT_GIANT_STEP, {1 + shift: GiantWalk.SIT}, {}, 1 + shift)
		_arrived = _planned["arrived"]
		_shut = 0
		_upright = 0
		_welcomed.clear()
		_still.clear()
		_show(GreatRoute.Activity.MOVING)
		return
	var old := walk.points
	if m.over:
		return
	if points.size() <= old.size():
		_arrived = true
		_shut += 1
		if not _planned.get("arrived", false): # rien ne part de ce bout-là : d'un pas plus tôt
			_cut(old.size() - 1)
		return
	for i in old.size():
		if old[i] != points[i]:
			return
	var kept := keeper.giant_avoids()
	for i in range(old.size(), mini(m.step + AHEAD + REFILL, points.size())):
		if not _is_open(points[i], kept): # on y a bâti pendant qu'il cherchait : il cherche encore
			_shut += 1
			return
	# Son dernier pas trop entamé, la suite le changerait sous ses pieds : il le finit.
	if m.step + AHEAD >= old.size() and m.waiting < 0.0 and (m.back >= 0.0 or m.t > GiantWalk.EARLY):
		_kept = true
		return
	_arrived = _planned["arrived"]
	_shut = 0
	if m.step > walk.steps(): # il attendait debout : il repart
		walk.halts[m.step] = m.waiting + GOES
		_upright = m.step
	else:
		walk.halts.erase(walk.steps() + 1) # prêt avant la fin de son pas : il n'attend pas
	walk.points = points
	walk.count()
	_show()


## Sa nuit est faite.
func _saved_night() -> void:
	_done = _night
	if not keeper.saved.get(GreatBeasts.GIANT) is Dictionary:
		if keeper.saved.has(GreatBeasts.GIANT):
			return # écrit par une autre version : on n'y touche pas
		keeper.saved[GreatBeasts.GIANT] = {}
	keeper.saved[GreatBeasts.GIANT]["night"] = _night
	keeper.store_file()


func _show(activity := GreatRoute.Activity.MOVING) -> void:
	keeper.doing[GreatBeasts.GIANT] = {"activity": activity, "passengers": [], "walk": walk,
		"route": GreatRoute.standing(walk.points[walk.points.size() - 1])}
	keeper._tell(GreatBeasts.GIANT)


# --- Ceux qu'il croise -----------------------------------------------------------------------

func _meet(at: Vector3) -> void:
	for p in keeper._near(at, WS.GREAT_GIANT_HEARD):
		if p.great.has("giant"):
			continue
		if not _heard.has(p.key):
			_heard[p.key] = true
			var side := angle_difference(p.yaw, atan2(p.position.x - at.x, p.position.z - at.z))
			keeper._say(p, HEARD_TEXT % SIDES[posmod(roundi(side / (PI * 0.5)), 4)], false)
		var d := p.position.distance_to(at)
		if _visits.has(p.key) and d <= WS.GREAT_GIANT_PASS_MOST:
			_visits[p.key] = true
		var head := at + Vector3.UP * 9.0
		var seen := d <= WS.GREAT_GIANT_SEEN and GreatKeeper._looks_at(p, head) and _sees(p, head)
		if seen:
			_saw[p.key] = minf(d, _saw.get(p.key, INF))
		# Sa page s'écrit quand il est là, ou quand il s'éloigne : le plus près qu'il soit venu.
		if seen and d <= WS.GREAT_GIANT_MET or d > float(_saw.get(p.key, INF)) + WS.TREE_CELL:
			_known(p)
			keeper._say(p, HINT_TEXT)


## `p` voit-il ce point, dans le pays tel qu'il est : murs bâtis, arbres abattus ?
func _sees(p: ServerPlayer, at: Vector3) -> bool:
	return HerdSites.sight_clear(server.world.shape, p.eye_position(), at, {}, server.world.edits)


func _known(p: ServerPlayer) -> void:
	if p.great.has("giant"):
		return
	p.great["giant"] = _night
	p.great.erase("giant_tries")
	server.journal_keeper.note(p, Journal.GRANDES, GreatBeasts.GIANT)


## Penché à `place`, `p` est-il devant lui, à `most` blocs au plus, et le voit-il ?
func _faces(place: Transform3D, p: ServerPlayer, most: float) -> bool:
	var to := place.affine_inverse() * p.position
	return Vector2(to.x, to.z).length() <= most and absf(atan2(to.x, -to.z)) <= WS.GREAT_GIANT_FACES \
		and GiantNight.is_shown(server.world.shape, server.world.edits, p.eye_position(), place)


func _watch_people(m: GiantWalk.Moment, at: Vector3, passed: float) -> void:
	var around := 0
	var calm: Array[ServerPlayer] = []
	for p in keeper._near(at, WS.GREAT_GIANT_HEARD):
		var speed: float = pace.call(p)
		_still[p.key] = float(_still.get(p.key, 0.0)) + passed if speed < WS.GREAT_GIANT_STILL_SPEED else 0.0
		around += int(Vector2(p.position.x - at.x, p.position.z - at.z).length() <= WS.GREAT_GIANT_LEFT)
		if _still[p.key] >= WS.GREAT_GIANT_SOON and keeper.clock >= float(_welcomed.get(p.key, 0.0)):
			calm.append(p)
	if m.waiting >= 0.0:
		if m.step == walk.rises or m.step > walk.steps() or m.step == _upright:
			return
		if walk.halts.erase(m.step + 1): # décidé avant qu'il se ravise : une révérence suffit
			walk.count()
			_show()
		var place := walk.halted(m.step)
		for p in keeper._near(at, WS.GREAT_GIANT_LEFT): # tous ceux qui en profitent
			_welcomed[p.key] = keeper.clock + m.wait_left + WS.GREAT_GIANT_AGAIN
			if _faces(place, p, WS.GREAT_GIANT_LEFT):
				_known(p)
				keeper._say(p, WELCOME_TEXT)
		_alone = _alone + passed if around == 0 else 0.0
		# Seul, ou le jour levé : il se redresse, et s'en va.
		if (_alone >= 5.0 or _night_left() <= 0.0) and m.wait_left > GiantWalk.BOW + 0.5 and m.waiting > GiantWalk.BOW:
			walk.halts[m.step] = m.waiting + GiantWalk.BOW
			for key: String in _welcomed: # son temps compte de la vraie fin de cet arrêt
				_welcomed[key] = minf(_welcomed[key], keeper.clock + GiantWalk.BOW + WS.GREAT_GIANT_AGAIN)
			walk.count()
			_show()
		return
	_alone = 0.0
	if m.back >= 0.0:
		return
	if _night_left() > 0.0 and (_goes_back(m, calm) or _halts_next(m, calm)):
		walk.count()
		_show(GreatRoute.Activity.WELCOMING)
		return
	_watch_feet(m)


## Quelqu'un vient de s'arrêter devant lui, et ce pas le passerait : il repose son pied d'où
## il vient, et se penche là.
func _goes_back(m: GiantWalk.Moment, calm: Array[ServerPlayer]) -> bool:
	var i := m.step
	if m.t > (0.5001 if walk.lifts.has(i) else GiantWalk.LATE) or i == walk.rises or walk.halts.has(i) or not calm.any(func(p: ServerPlayer) -> bool: return _stops_for(i, p)):
		return false
	if walk.lifts.has(i) and m.t > GiantWalk.SLOWS - 0.04: # le pied déjà retenu en l'air
		walk.backs[i] = Vector3(GiantWalk.SLOWS, GiantWalk.EASES, maxf(keeper.clock - walk.begins(i) - WS.GREAT_GIANT_STEP * (GiantWalk.SLOWS + GiantWalk.EASES), 0.0))
	elif m.t > 0.05:
		walk.backs[i] = Vector3(m.t + 0.02, GiantWalk.TURNS, 0.0)
	walk.lifts.erase(i)
	walk.halts[i] = WS.GREAT_GIANT_WELCOME
	return true


## Il s'arrêtera avant son pas suivant. Cela se décide au début ou au milieu d'un pas : là,
## rien ne change à ce qui est déjà fait. Au milieu, c'est la dernière fois : qui ne bouge
## plus depuis peu compte aussi.
func _halts_next(m: GiantWalk.Moment, calm: Array[ServerPlayer]) -> bool:
	var i := m.step + 1
	if i > walk.steps() or walk.halts.has(i) or not (m.t < 0.1 or absf(m.t - 0.5) < 0.05):
		return false
	if not calm.any(func(p: ServerPlayer) -> bool: return (m.t > 0.4 or _still[p.key] >= WS.GREAT_GIANT_STILL) and _stops_for(i, p)):
		return false
	walk.halts[i] = WS.GREAT_GIANT_WELCOME
	return true


## S'arrête-t-il avant son pas `i` pour `p` ? S'il en sera encore à bonne distance au pas
## suivant, il s'approche d'abord.
func _stops_for(i: int, p: ServerPlayer) -> bool:
	var here := walk.halted(i)
	if not _faces(here, p, WS.GREAT_GIANT_NEAR) or _away(p, here) < WS.GREAT_GIANT_BENEATH:
		return false
	var next := walk.halted(mini(i + 1, walk.steps()))
	return _away(p, next) < WS.GREAT_GIANT_CLOSE or not _faces(next, p, WS.GREAT_GIANT_NEAR)


static func _away(p: ServerPlayer, place: Transform3D) -> float:
	return Vector2(p.position.x - place.origin.x, p.position.z - place.origin.z).length()


## Quelqu'un là où son pied va se poser : il attend, le pied en l'air ; moins longtemps
## qui ne bouge pas : il ne partira pas de là.
func _watch_feet(m: GiantWalk.Moment) -> void:
	var under := keeper._near(walk.spot(m.step + 1), WS.GREAT_GIANT_UNDER)
	if not walk.lifts.has(m.step):
		if not under.is_empty() and m.t > 0.05 and m.t < GiantWalk.SLOWS - 0.06:
			walk.lifts[m.step] = 2.0
			walk.count()
			_show()
		return
	if m.t < 0.5 - 0.0001 or m.t > 0.5001 or under.all(func(p: ServerPlayer) -> bool: return float(_still.get(p.key, 0.0)) >= WS.GREAT_GIANT_STILL):
		return
	var held := float(walk.lifts[m.step])
	if held < WS.GREAT_GIANT_PATIENT and _lift_left(m) < 1.0:
		walk.lifts[m.step] = held + 2.0
		walk.count()
		_show()


## Ce qui reste du pied en l'air, au pas `m.step`.
func _lift_left(m: GiantWalk.Moment) -> float:
	return walk.begins(m.step) + WS.GREAT_GIANT_STEP * (GiantWalk.SLOWS + GiantWalk.EASES) + float(walk.lifts[m.step]) - keeper.clock


# --- Son chemin ------------------------------------------------------------------------------

func _watch_way(m: GiantWalk.Moment) -> void:
	# Bâti, creusé, gardé depuis : il s'arrête avant, et cherche un autre passage ; à l'aube,
	# une autre place, si l'on a bâti à la sienne ou si quelqu'un s'y tient.
	if keeper.clock >= _next_look:
		_next_look = keeper.clock + 1.0
		var kept := keeper.giant_avoids()
		for i in range(m.step + AHEAD, mini(m.step + AHEAD + REFILL, walk.points.size())):
			if not _is_open(walk.points[i], kept):
				_cut(i)
				_arrived = false
				_sits = false
				break
		if _sits and walk.points.size() > m.step + AHEAD + 1 and _seat_harm(walk.points.size(), kept) >= SEAT_TAKEN:
			_sits = false
	if _night_left() <= 0.0:
		if not _sits:
			_sits = true
			_cut(_seat_rank(m.step + AHEAD))
		return
	_sits = false
	if walk.points.size() - m.step - 1 > REFILL or _task >= 0 or _kept or m.step >= walk.steps() and _shut >= SHUT:
		return
	if _arrived: # il lui reste de la nuit : il va ailleurs
		_been.append(_goal)
		var end := walk.points[walk.points.size() - 1]
		_goal = _goal_from(end, WorldFeatures.hash2(server.world.shape.world_seed, _night, _been.size()))
		_arrived = false
	var points := walk.points.duplicate()
	var to := _goal
	var steps := points.size() + _steps_left() + WS.GREAT_GIANT_SEAT_LOOKS # de quoi choisir où s'asseoir
	_plan(func(sites: GiantSites) -> Dictionary:
		sites.stand(points[points.size() - 1])
		return GiantNight.onward(sites, points, to, mini(steps, WS.GREAT_ROUTE_POINTS_MAX - 8)))


## Rien n'est-il bâti ni gardé autour de ce point de son chemin ? Les colonnes mêmes que sa
## recherche a jugées : autrement, elle rendrait sans fin un chemin refusé ici.
func _is_open(at: Vector3, kept: Array[Rect2i]) -> bool:
	return is_free(GiantSites.around(GiantSites.corner_near(Vector2(at.x, at.z))), kept, server.world.edits, server.world.shape)


## À son dernier pas, tant qu'il cherche encore : il ne s'assied pas, il attend debout.
func _wait_for_way(m: GiantWalk.Moment) -> void:
	if _task < 0 and not _kept or _night_left() <= 0.0 or m.step < walk.steps():
		return
	var rank := walk.steps() + 1
	var held := float(walk.halts.get(rank, 0.0))
	if (m.wait_left < 1.0 if m.step == rank else held <= 0.0 and m.waiting < 0.0):
		walk.halts[rank] = held + WAITS
		walk.count()
		_show()


## Combien de points garder pour s'asseoir le plus tôt possible, mais ni contre ce qu'on a
## bâti, ni sur quelqu'un, ni sur un arbre, et dans l'herbe : à défaut, au moins mal.
func _seat_rank(from: int) -> int:
	var kept := keeper.giant_avoids()
	var shape := server.world.shape
	var out := from
	var least := INF
	for count in range(from, mini(from + WS.GREAT_GIANT_SEAT_LOOKS, walk.points.size() + 1)):
		var at := _seat_at(count)
		var bad := count - from + _seat_harm(count, kept) + seat_cost(shape, Vector2i(floori(at.x), floori(at.z)))
		if bad < least:
			least = bad
			out = count
	return out


## Là où il s'assiérait en ne gardant que `count` points.
func _seat_at(count: int) -> Vector3:
	return walk.points[count - 1].lerp(walk.points[count - 2], 0.5)


## Ce qui l'en empêche : ce qu'on y a bâti, quelqu'un qui s'y tient.
func _seat_harm(count: int, kept: Array[Rect2i]) -> float:
	var at := _seat_at(count)
	var out := SEAT_TAKEN * float(not keeper._near(at, WS.GREAT_GIANT_SEAT_CLEAR).is_empty())
	if not is_free(GreatKeeper._around(Vector2i(floori(at.x), floori(at.z)), WS.GREAT_GIANT_SEAT_ROOM), kept, server.world.edits, server.world.shape):
		out += SEAT_TAKEN * 2.0
	return out


## Ce que sa butte aurait contre elle, là : des troncs qui y entrent, du sable, de la boue ou
## de l'eau au lieu de l'herbe. Se compte en pas de plus qu'il ferait pour s'en passer.
static func seat_cost(shape: WorldShape, at: Vector2i) -> float:
	var out := 0.0
	for near in range(WS.GREAT_GIANT_SEAT_ROOM - 3, WS.GREAT_GIANT_SEAT_ROOM): # le dernier : tout au bord
		out += (40.0 if near < WS.GREAT_GIANT_SEAT_ROOM - 1 else 20.0) * int(GreatSites.has_tree(shape, at, near))
	for i in 8:
		var q := at + Vector2i((Vector2.from_angle(TAU * i / 8.0) * (WS.GREAT_GIANT_SEAT_ROOM - 1)).round())
		out += 10.0 * int(shape.column(q.x, q.y).z != Blocks.GRASS)
	return out


## Ne garde que `count` points ; jamais moins que ce qu'il a déjà entamé.
func _cut(count: int) -> void:
	var m := walk.moment(keeper.clock)
	count = maxi(count, m.step + AHEAD)
	if count >= walk.points.size():
		return
	walk.points = walk.points.slice(0, count)
	_shut = 0
	walk.halts.erase(walk.steps() + 1) # un arrêt décidé pour un pas qu'il ne fera pas
	walk.count()
	_show()


# --- Assis -------------------------------------------------------------------------------------

func _sit(m: GiantWalk.Moment) -> void:
	var at := walk.body(m).origin
	if keeper.doing[GreatBeasts.GIANT]["activity"] != GreatRoute.Activity.REST:
		for key: String in _saw:
			if keeper._by_key(key) != null:
				_known(keeper._by_key(key))
		for key: String in _visits: # il n'est passé près de personne (on a dormi) : cela ne compte pas
			var p := keeper._by_key(key)
			if _visits[key] and p != null and not p.great.has("giant"):
				p.great["giant_tries"] = clampi(SaveData.int_of(p.great.get("giant_tries")), 0, WS.GREAT_GIANT_TRIES) + 1
		_visits.clear()
		_saw.clear()
		_saved_night()
		_show(GreatRoute.Activity.REST)
	var night := DayCycle.night_number(server.world_time)
	var evening := night > _night and _night_left() >= WS.GREAT_GIANT_LEAST
	var elsewhere: Array[ServerPlayer] = []
	if evening:
		elsewhere = _waiting(true)
	elsewhere = elsewhere.filter(func(p: ServerPlayer) -> bool: return p.position.distance_to(at) > WS.GREAT_GIANT_SEEN)
	# Il s'efface quand plus personne n'est là. Si quelqu'un l'attend ailleurs, ou s'il n'a
	# pas pu se relever, il suffit qu'on ne le voie pas faire.
	var reach := WS.GREAT_GIANT_SEEN if _stuck or not elsewhere.is_empty() else WS.GREAT_GIANT_STAYS
	if m.waiting > GiantWalk.SIT and _task < 0 and keeper._near(at, reach).is_empty() \
			and keeper._near(at, WS.GREAT_GIANT_STAYS).all(func(p: ServerPlayer) -> bool:
				return not GreatKeeper._looks_at(p, at + Vector3.UP * 3.0) or not _sees(p, at + Vector3.UP * 3.0)):
		walk = null
		_stuck = false
		_still.clear()
		_welcomed.clear()
		keeper.doing.erase(GreatBeasts.GIANT)
		keeper._send({"key": GreatBeasts.GIANT, "route": null, "clock": keeper.clock})
		return
	# La nuit d'après, il se relève et s'en va, vers qui l'attend.
	if not evening or m.waiting < GiantWalk.SIT * 2.0 or _task >= 0 or keeper.clock < _next_try:
		return
	_next_try = keeper.clock + WS.GREAT_GIANT_RETRY
	_night = night
	_visits.clear()
	if not elsewhere.is_empty():
		_visits[elsewhere[0].key] = false
		_turns[elsewhere[0].key] = night
	_been.clear()
	var n := walk.points.size()
	var shift := n % 2 # le pied gauche reste aux rangs pairs
	var points := walk.points.slice(n - 2 - shift)
	var luck := WorldFeatures.hash2(server.world.shape.world_seed, night, roundi(keeper.clock))
	_goal = _goal_from(at, luck) if elsewhere.is_empty() else Vector2(elsewhere[0].position.x, elsewhere[0].position.z)
	var to := _goal
	var steps := _steps_left()
	_plan(func(sites: GiantSites) -> Dictionary:
		var out := GiantNight.onward(sites, points, to, steps)
		out["rises"] = true
		out["shift"] = shift
		return out)


## Ses colonnes, où le dragon ne se couche pas : sa butte, ou ce qu'il ne peut plus éviter.
func columns() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if walk != null:
		var step := walk.moment(keeper.clock).step
		for i in range(maxi(step - 1, 0), mini(step + AHEAD + 1, walk.points.size())):
			out.append(GreatKeeper._around(Vector2i(floori(walk.points[i].x), floori(walk.points[i].z)), WS.GREAT_GIANT_SEAT_ROOM))
	return out
