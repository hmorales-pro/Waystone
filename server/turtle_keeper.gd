class_name TurtleKeeper
extends RefCounted
## La tortue-île chez le serveur (docs/plan_creatures.md §9, étape G6) : où elle est, ce qu'elle
## fait, et ce qui est écrit d'elle. Tenue par GreatKeeper, dont elle prend l'horloge et les
## messages ; sa route (TurtleWay) part en entier à chaque changement, daté d'avance.
##
## Elle dort. Un pied sur elle la réveille ; éveillée, elle nage tant que quelqu'un est là et
## que rien ne la retient (`why_still`). Elle ne change de route qu'à l'arrêt. Chaque décision
## (`_wants`) se prend sur l'état où elle sera quand l'ordre vaudra, et ne part que si elle
## change ce qui est déjà prévu.

## Ce qui la retient de nager ; toute raison nouvelle s'ajoute dans `why_still`, jamais ailleurs.
enum Still {NO, ASLEEP, WAKING, WAITS, STUCK, SEARCHING, SHUT}
## GREETS : la tête levée pour quelqu'un qui la connaît, sans s'éveiller.
enum Mood {ASLEEP, GREETS, AWAKE}

## Plus près que cela devant elle (blocs), personne ne bâtit : on le refuse.
const GAZE := 16.0
## L'eau frémit et rien ne sort encore : son éveil s'y tient tant qu'un radeau est là où
## sortiront sa tête et ses nageoires.
const STIRS := 0.28

const STIR_TEXT := "L'eau frémit. Cet îlot respire."
const LOOK_TEXT := "Regarde, au bout de l'îlot."
const TURNS_TEXT := "Le passage est fermé : elle fait demi-tour."
const BLOCKED_TEXT := "Un radeau lui barre la route : elle fait demi-tour."
const HELD_TEXT := "Un radeau lui barre la route : elle attend qu'il s'écarte."
const SHUT_TEXT := "Plus de passage : elle reste ici, et elle attend."
const WAIT_TEXT := "Elle te tend une nageoire, et t'attend."
const WAITS_TEXT := "Elle attend %s."
const CALLED_TEXT := "Elle s'arrête, le temps que tu montes à bord."
const KNOWS_TEXT := "La tortue-île lève la tête : elle te reconnaît."
const SWIMS_TEXT := "L'îlot s'est mis à nager."

var keeper: GreatKeeper
var server: GameServer
## Sa route en cours, ou son repos.
var way: TurtleWay
## Le sens de son tour (1 ou -1), et quelqu'un a-t-il déjà posé le pied sur elle ?
var sense := 1
var met := false
## Elle s'est éveillée depuis l'ouverture : ce qui est écrit d'elle a changé. Tant qu'elle dort,
## son entrée ne se réécrit pas.
var woken := false
## Elle ne décide plus rien : sa route est à qui la pose (essais, captures).
var frozen := false

var _moment: TurtleMoment
var _moment_of := [] # [route, heure] de `_moment`
var _mood := Mood.ASLEEP
var _since := 0.0
var _stirred := 0.0 # quand sa tête a commencé à sortir
var _alone := 0.0 # secondes sans personne pour qui rester éveillée, ou tête levée

# Qui elle attend, par clé de joueur.
var _waited := {} # ceux pour qui elle s'arrête
var _patience := {} # secondes qu'il leur reste ; absent : toute sa patience
var _rides := {} # secondes de suite sur sa carapace
var _called := {} # [jusqu'à quelle heure, où est le radeau qu'il a appelé de son dos]
var _leaves := {} # monté sur ce radeau-là : il s'en va, on ne l'attend pas
var _on_fin := false # quelqu'un a les pieds sur sa nageoire
var _seen := {} # secondes passées sur elle, la tête sortie

# Sa route.
var _task := -1
var _found := {} # ce que la recherche en cours, ou finie, rend (GreatSites.turtle_tour)
var _ready := false # `_found` attend qu'elle soit à l'arrêt
var _closed := false # on a bâti devant elle, sur celle qu'elle suit
var _shut := false # la dernière recherche n'a rien trouvé
var _told_shut := {} # à qui on l'a dit
var _next_search := 0.0
var _next_gaze := 0.0
var _stuck_for := 0.0
var _untold := false # sa route a changé, personne ne le sait encore


## Là où la sauvegarde la dit (`read` ne rend pas {}).
func _init(p_keeper: GreatKeeper) -> void:
	keeper = p_keeper
	server = p_keeper.server
	var from: Variant = keeper.saved.get(GreatBeasts.TURTLE)
	var known := read(from)
	sense = known["way"]
	met = from.get("met") is bool and from["met"]
	way = TurtleWay.resting(known["at"], known["yaw"], known["along"])
	_keep_clear()


## Ce que dit d'elle son entrée de great_beasts.json : {"at", "yaw", "along", "way"} ; {} si sa
## place ne se lit pas. Le reste, absent ou illisible, a sa valeur de départ : sans cap écrit,
## elle dort tournée dans le sens de sa route, autour du milieu du monde.
static func read(v: Variant) -> Dictionary:
	var at: Variant = v.get("mooring") if v is Dictionary else null
	if not at is Array or at.size() != 2:
		return {}
	for n: Variant in at:
		if not _is_number(n) or n < 0 or n >= WS.WORLD_SIZE:
			return {}
	var place := Vector3(at[0], WS.SEA_LEVEL, at[1])
	var round_: Variant = v.get("way")
	var turns := -1 if _is_number(round_) and round_ == -1 else 1
	var along: Variant = v.get("along")
	var yaw: Variant = v.get("yaw")
	if not _is_number(yaw):
		var out := Vector2(at[0], at[1]) - Vector2.ONE * WS.WORLD_SIZE * 0.5
		var to := turns * Vector2(-out.y, out.x)
		yaw = atan2(-to.x, -to.y)
	return {"at": place, "yaw": float(yaw), "along": float(along) if _is_number(along) and along >= 0 else 0.0, "way": turns}


static func _is_number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(v)


## Écrit son entrée, champs inconnus gardés ; rien tant qu'elle ne s'est pas éveillée.
func to_save() -> void:
	if not woken:
		return
	var m := moment()
	(keeper.saved[GreatBeasts.TURTLE] as Dictionary).merge({"mooring": [m.place.origin.x, m.place.origin.z],
		"yaw": m.place.basis.get_euler().y, "met": met, "along": m.way, "way": sense}, true)


## À chaque pas du gardien ; elle ne regarde autour d'elle que tous les WS.GREAT_CHECK.
func tick(delta: float) -> void:
	_since += delta
	if _since < WS.GREAT_CHECK or frozen:
		return
	var passed := _since
	_since = 0.0
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		finish()
	_watch_mood(passed)
	_watch_people(passed)
	_watch_way(passed)
	_follow_found()
	_order(_wants())
	_tell_people(passed)
	_keep_clear()


## Aucune base ne prend les colonnes où elle est.
func _keep_clear() -> void:
	keeper._keep_clear(GreatBeasts.TURTLE, TurtleRules.columns(moment()), TurtleRules.near(moment()))


## La partie se ferme : ce qu'elle cherchait dans un fil s'attend ici.
func close() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# --- Dort-elle ? ----------------------------------------------------------------------------

func _aboard() -> Array[ServerPlayer]:
	return keeper._near(moment().place.origin, WS.GREAT_TURTLE_WITH).filter(func(p: ServerPlayer) -> bool: return p.raft_id == WS.ABOARD_TURTLE)


## Un pied sur elle l'éveille ; qui la connaît lui fait lever la tête. Sans savoir où sont les
## bases, elle n'a pas de route sûre : elle dort.
func _watch_mood(passed: float) -> void:
	if _mood == Mood.ASLEEP and _aims()[1] > 0.0:
		_mood = Mood.AWAKE # sa route fait foi
	var at := moment().place.origin
	if _mood != Mood.AWAKE and keeper._may_search and not _aboard().is_empty():
		if _mood == Mood.ASLEEP:
			_stirred = keeper.clock
		_mood = Mood.AWAKE
		met = true
		woken = true
		_alone = 0.0
		keeper.store_file()
		return
	var friends := keeper._near(at, WS.GREAT_TURTLE_KNOWN).filter(knows)
	if _mood == Mood.ASLEEP and keeper._may_search and not friends.is_empty():
		_mood = Mood.GREETS
		_stirred = keeper.clock
		for p: ServerPlayer in friends:
			keeper._say(p, KNOWS_TEXT)
	var anyone := not (friends if _mood == Mood.GREETS else keeper._near(at, WS.GREAT_TURTLE_WITH)).is_empty()
	_alone = 0.0 if anyone else _alone + passed


## Plus personne depuis assez longtemps : elle s'arrête, puis elle rentre la tête.
func _is_left() -> bool:
	return _alone >= WS.GREAT_TURTLE_ALONE


## A-t-il sa page ? Tant que non, rien de ce qui se dit ne la nomme, ni ne parle d'elle.
static func knows(p: ServerPlayer) -> bool:
	return p.journal.has(Journal.GRANDES, GreatBeasts.TURTLE)


# --- Qui elle attend ------------------------------------------------------------------------

## Est-ce sa carapace qui le porte (en l'air aussi, s'il saute) ? Pas à la racine de sa nageoire,
## qui passe au-dessus, ni au bord : si elle la rentrait, il glisserait à l'eau.
static func _is_on_shell(shell: Array, her: TurtleMoment, at: Vector3) -> bool:
	if not GreatShape.carries(shell, at, INF) or GreatShape.top(TurtleRules.solid(her), at.x, at.z) > GreatShape.top(shell, at.x, at.z):
		return false
	return not her.bears or GreatShape.stands(shell, Vector2(at.x, at.z)) or not GreatShape.carries(GreatShape.fin(her.side), at)


func _watch_people(passed: float) -> void:
	var her := moment()
	var waits := why_still() == Still.WAITS and her.swim == 0.0
	var shell := GreatShape.turtle(0)
	var here := {}
	_on_fin = false
	for p in keeper._near(her.place.origin, WS.GREAT_TURTLE_FORGETS):
		here[p.key] = true
		if p.raft_id == WS.ABOARD_TURTLE:
			_leaves.erase(p.key)
			if _is_on_shell(shell, her, p.raft_local):
				_rides[p.key] = _rides.get(p.key, 0.0) + passed
				if _rides[p.key] >= WS.GREAT_TURTLE_SURE:
					_waited.erase(p.key)
				if _rides[p.key] >= WS.GREAT_TURTLE_RESTED:
					_patience.erase(p.key)
			elif her.quay > 0.0:
				_on_fin = true
				_rides.erase(p.key)
			continue
		_rides.erase(p.key)
		if p.raft_id > 0 and _called.has(p.key):
			_leaves[p.key] = true
			_called.erase(p.key)
		elif p.raft_id == 0:
			_leaves.erase(p.key)
		if waits and _waited.has(p.key):
			_patience[p.key] = _patience.get(p.key, WS.GREAT_TURTLE_STAYS) - passed
		if _mood == Mood.ASLEEP or not _asks(p, her):
			_waited.erase(p.key)
		else:
			_waited[p.key] = true
			if her.awake == 1.0:
				keeper._say(p, WAIT_TEXT)
	# Qui est loin, ou parti, est oublié ; sa patience ne lui revient que bien plus loin : un
	# radeau qui l'escorte l'arrêterait à chaque fois qu'il s'écarte.
	var about := {}
	for p in keeper._near(her.place.origin, WS.GREAT_TURTLE_WITH):
		about[p.key] = true
	for of: Dictionary in [_waited, _patience, _rides, _leaves, _called]:
		for key: String in of.keys():
			if not (about if is_same(of, _patience) else here).has(key) or is_same(of, _called) and keeper.clock >= _called[key][0]:
				of.erase(key)


## Veut-il monter ? Dans l'eau ou sur un radeau, tout près (une fois qu'elle l'attend, un peu
## plus loin aussi) ; ni couché, ni en l'air, ni à terre, et tant qu'elle a de la patience.
func _asks(p: ServerPlayer, her: TurtleMoment) -> bool:
	var far := Vector2(p.position.x - her.place.origin.x, p.position.z - her.place.origin.z).length()
	var at := Vector3i(p.position.floor())
	if _waited.has(p.key):
		at.y = mini(at.y, WS.SEA_LEVEL - 1) # il se hisse : sorti de l'eau, pas encore sur elle
	return far <= (WS.GREAT_TURTLE_FORGETS if _waited.has(p.key) else WS.GREAT_TURTLE_NEAR) \
		and _patience.get(p.key, WS.GREAT_TURTLE_STAYS) > 0.0 and p.emote != WS.REST_EMOTE \
		and (not _leaves.has(p.key) if p.raft_id > 0 else server.world.get_block(at) == Blocks.WATER)


func _is_waiting() -> bool:
	return _on_fin or not _waited.is_empty() or not _called.is_empty()


## `p` vient d'appeler son radeau de son dos, et le voilà en `toward` : elle l'attend. Vrai si
## elle s'arrête pour cela, et qu'on le lui dit.
func wait_for(p: ServerPlayer, toward: Vector3) -> bool:
	var stops := moment().swim > 0.0 and not _called.has(p.key)
	_called[p.key] = [keeper.clock + WS.GREAT_TURTLE_CALLED, toward]
	if stops:
		keeper._say(p, CALLED_TEXT, false)
	return stops


## De quel côté tendre sa nageoire : vers le plus proche de ceux qu'elle attend, sinon vers le
## radeau appelé.
func _side() -> int:
	var m := moment()
	var to := m.place.origin
	var near := INF
	for p in keeper._near(m.place.origin, WS.GREAT_TURTLE_FORGETS):
		var far := p.position.distance_to(m.place.origin)
		if _waited.has(p.key) and far < near:
			near = far
			to = p.position
	if near == INF and not _called.is_empty():
		to = _called.values()[0][1]
	return 1 if (m.place.affine_inverse() * to).x >= 0.0 else -1


# --- Sa route -------------------------------------------------------------------------------

## Elle n'en a pas, elle est au bout de la sienne, ou l'on a bâti dessus.
func _needs_way() -> bool:
	return _closed or way.points.size() < 2 or way.left(keeper.clock) <= WS.GREAT_TURTLE_BRAKE


func _watch_way(passed: float) -> void:
	var clock := keeper.clock
	if _mood == Mood.AWAKE and clock >= _next_gaze and not _needs_way():
		_next_gaze = clock + 1.0
		_closed = is_shut_ahead(way, clock, may_go)
	_stuck_for = _stuck_for + passed if why_still() == Still.STUCK else 0.0
	var blocked := _stuck_for >= WS.GREAT_TURTLE_WAITS
	if _task >= 0 or _ready or clock < _next_search or _aims()[0] > 0.0 or not (_needs_way() or blocked) \
			or not keeper._may_search or keeper._near(moment().place.origin, WS.GREAT_TURTLE_PLAN).is_empty():
		return
	# De là où elle sera arrêtée : rien ne la fait repartir d'ici là.
	var at := way.moment(clock + WS.GREAT_TURTLE_TOLD + WS.GREAT_TURTLE_PACE).place.origin
	var from := Vector2(at.x, at.z)
	var free := is_free.bind(keeper._kept_rects(), server.world.edits)
	var shape := server.world.shape
	var turns := sense
	var skip := sense if not _needs_way() else 0
	var into := {}
	_found = into
	# Pressée : elle dure une seconde, et quelqu'un attend sur son dos.
	_task = WorkerThreadPool.add_task(func() -> void:
		into.merge(GreatSites.turtle_tour(shape, free, from, turns, skip)), true, "Route de la tortue-île")


## La recherche est finie (attendue ici s'il le faut).
func finish() -> void:
	close()
	_ready = not _found.is_empty()
	_shut = not _ready and _needs_way()
	_next_search = keeper.clock + (0.0 if _ready else WS.GREAT_TURTLE_AGAIN)
	if not _ready and why_still() == Still.STUCK:
		for p in _aboard():
			keeper._say(p, HELD_TEXT)


## Elle prend la route trouvée, une fois éveillée, arrêtée et la nageoire rentrée.
func _follow_found() -> void:
	if not _ready or _mood != Mood.AWAKE:
		return
	var why := why_still()
	if why == Still.NO: # le radeau s'est écarté : elle garde la sienne
		_ready = false
	if not why in [Still.STUCK, Still.SEARCHING, Still.SHUT]:
		return
	var h := keeper.clock + WS.GREAT_TURTLE_TOLD
	var next := way.moment(h)
	if next.swim > 0.0 or next.quay > 0.0 or next.awake < 1.0 or h < way.turned_at():
		return
	_ready = false
	var points: PackedVector3Array = _found["points"]
	if points[0].distance_to(next.place.origin) > 0.1:
		return # elle n'est pas là d'où cette route part : elle en refait une
	way = way.follow(points, h)
	_closed = false
	_shut = false
	_told_shut.clear()
	_untold = true
	_stuck_for = 0.0
	_next_gaze = h
	if _found["way"] != sense:
		sense = _found["way"]
		for p in _aboard():
			keeper._say(p, BLOCKED_TEXT if why == Still.STUCK else TURNS_TEXT, false)
		if why == Still.STUCK:
			server.vehicles.let_stuck_be()
		keeper.store_file()


# --- Ce qu'elle fait -------------------------------------------------------------------------

## Ce qui est prévu pour elle : [nage, éveil, quai].
func _aims() -> PackedFloat64Array:
	return way.start.slice(2, 5) if way.beats.is_empty() else way.beats[-1].slice(1)


func _wants() -> PackedFloat64Array:
	var h := keeper.clock + WS.GREAT_TURTLE_TOLD
	var next := way.moment(h)
	var up := _head(next)
	var still := PackedFloat64Array([0.0, up, 0.0])
	if _mood != Mood.ASLEEP and _is_left():
		return still if moment().swim > 0.0 or next.quay > 0.0 else PackedFloat64Array([0.0, 0.0, 0.0])
	match why_still():
		Still.ASLEEP:
			return still if _mood == Mood.GREETS else PackedFloat64Array([0.0, 0.0, 0.0])
		Still.WAITS:
			if next.swim > 0.0 or h < way.turned_at():
				return still
			var side: float = _aims()[2] if _aims()[2] != 0.0 else next.side * 1.0 if next.quay > 0.0 else _side() * 1.0
			return PackedFloat64Array([0.0, 1.0, side])
		Still.NO:
			if next.quay == 0.0:
				return PackedFloat64Array([1.0, 1.0, 0.0])
	return still


## Jusqu'où monte sa tête : l'eau frémit d'abord, et rien ne sort tant qu'un radeau est à cette
## place ; elle ne l'attend pas sans fin. On ne le demande qu'une fois l'eau déjà émue : avant,
## les radeaux ne savent pas encore qu'elle s'éveille.
func _head(next: TurtleMoment) -> float:
	var clear := _aims()[1] == 1.0 or next.awake > STIRS or keeper.clock - _stirred >= WS.GREAT_TURTLE_WAITS \
		or moment().awake > STIRS * 0.4 and server.vehicles.island_is_clear()
	return 1.0 if clear else STIRS


## Le dit à chacun, daté d'avance, si cela change ce qui était prévu.
func _order(to: PackedFloat64Array) -> void:
	var h := keeper.clock + WS.GREAT_TURTLE_TOLD
	var changed := to != _aims()
	if changed:
		way.fold(keeper.clock)
		way.then(maxf(h, way.turned_at()) if to[0] > 0.0 else h, to[0], to[1], to[2])
	if to[1] == 0.0 and _mood != Mood.ASLEEP:
		_mood = Mood.ASLEEP
		_alone = 0.0
		if woken:
			keeper.store_file()
	var activity := _activity()
	if changed or _untold or activity != keeper.doing[GreatBeasts.TURTLE]["activity"]:
		_untold = false
		var place := moment().place
		keeper.set_doing(GreatBeasts.TURTLE, activity, GreatRoute.standing(place.origin, place.basis.get_euler().y))


func _activity() -> GreatRoute.Activity:
	match why_still():
		Still.ASLEEP:
			return GreatRoute.Activity.REST if _mood == Mood.GREETS else GreatRoute.Activity.ASLEEP
		Still.WAKING:
			return GreatRoute.Activity.WAKING
		Still.WAITS:
			return GreatRoute.Activity.WELCOMING
		Still.NO:
			return GreatRoute.Activity.MOVING
	return GreatRoute.Activity.REST


# --- Ce qui se dit ---------------------------------------------------------------------------

func _tell_people(passed: float) -> void:
	var m := moment()
	if _mood == Mood.AWAKE:
		for p in keeper._near(m.place.origin, WS.GREAT_TURTLE_WITH):
			if p.raft_id != WS.ABOARD_TURTLE:
				if m.swim > 0.0 and not knows(p):
					keeper._say(p, SWIMS_TEXT)
				continue
			if not knows(p):
				_show_head(p, m, passed)
			elif m.swim > 0.0:
				keeper._say(p, TurtleRules.GOING)
			elif why_still() == Still.WAITS:
				for other in keeper._near(m.place.origin, WS.GREAT_TURTLE_FORGETS):
					if _waited.has(other.key) and other.raft_id != WS.ABOARD_TURTLE:
						keeper._say(p, WAITS_TEXT % other.nickname)
			if why_still() == Still.SHUT and not _told_shut.has(p.key):
				_told_shut[p.key] = true
				keeper._say(p, SHUT_TEXT, false)
	for id: int in server.players:
		_hint(server.players[id])


## Sa page est à qui voit sa tête, de son dos ; à qui regarde ailleurs, au bout d'un moment.
func _show_head(p: ServerPlayer, m: TurtleMoment, passed: float) -> void:
	if m.awake < 1.0:
		keeper._say(p, STIR_TEXT)
		return
	_seen[p.key] = _seen.get(p.key, 0.0) + passed
	if keeper._looks_at(p, m.place * GreatShape.face()) or _seen[p.key] >= WS.GREAT_TURTLE_LOOK:
		server.journal_keeper.note(p, Journal.GRANDES, GreatBeasts.TURTLE)
	else:
		keeper._say(p, LOOK_TEXT)


## Sur un radeau, le large déjà à son carnet, et rien d'elle : on raconte où elle est, une fois
## pour toutes.
func _hint(p: ServerPlayer) -> void:
	if p.arrived and p.raft_id > 0 and not p.great.has("islet") and not knows(p) and p.journal.has(Journal.CONTREES, Journal.REGION_OPEN_SEA):
		p.great["islet"] = true
		var at := moment().place.origin
		keeper._say(p, CarnetContent.turtle_line(CarnetContent.FIELD_HINT, GreatSites.side_of(Vector2(at.x, at.z))), false)


# --- Où elle est, ce qu'elle refuse ----------------------------------------------------------

## Où elle en est à l'heure du gardien : le même objet jusqu'au pas suivant.
func moment() -> TurtleMoment:
	if _moment_of != [way, keeper.clock]:
		_moment_of = [way, keeper.clock]
		_moment = way.moment(keeper.clock)
	return _moment


## Où elle sera dès qu'elle aura vu un radeau et se sera arrêtée ; sa place si elle ne va nulle
## part.
func soon() -> Transform3D:
	if moment().swim > 0.0 or _aims()[0] > 0.0 or keeper.clock < way.turned_at() or why_still() == Still.STUCK:
		return way.ahead(keeper.clock, WS.GREAT_TURTLE_BRAKE)
	return moment().place


func is_awake() -> bool:
	return moment().awake > 0.0


func why_still() -> Still:
	if _mood == Mood.ASLEEP or _is_left():
		return Still.ASLEEP
	if _mood == Mood.GREETS:
		return Still.WAITS if moment().awake == 1.0 and _is_waiting() else Still.ASLEEP
	if moment().awake < 1.0:
		return Still.WAKING
	if _is_waiting():
		return Still.WAITS
	if not server.vehicles.stuck.is_empty():
		return Still.STUCK
	if _needs_way():
		return Still.SHUT if _shut else Still.SEARCHING
	return Still.NO


## Ces colonnes sont-elles libres pour elle ? Ni base, ni zone d'une pierre, ni bloc posé.
func may_go(rect: Rect2i) -> bool:
	return is_free(rect, keeper._kept_rects(), server.world.edits)


## La même, pour un fil : `kept` est une copie. Ce qu'on a pris ne la gêne pas, ni ce qui est
## plus bas qu'elle.
static func is_free(rect: Rect2i, kept: Array[Rect2i], edits: ChunkEdits) -> bool:
	for r in kept:
		if r.intersects(rect):
			return false
	return not edits.has_edits_in(Vector3i(rect.position.x, WS.SEA_LEVEL - WS.GREAT_TURTLE_DEPTH, rect.position.y),
		Vector3i(rect.end.x - 1, WS.WORLD_HEIGHT - 1, rect.end.y - 1), func(_cell: Vector3i, id: int) -> bool: return id == Blocks.AIR)


## A-t-on bâti devant elle, de GAZE à GREAT_TURTLE_AHEAD blocs le long de sa route ? Aux mêmes
## places, et dans un carré qui n'est jamais plus grand, que lorsque sa route s'est faite : plus
## sévère, elle en chercherait une autre sans fin.
static func is_shut_ahead(way: TurtleWay, clock: float, free: Callable) -> bool:
	var gone := way.moment(clock).way - way.begins
	var step := WS.GREAT_LOOP_CHECK
	for d in range(ceili((gone + GAZE) / step) * step, floori(gone + minf(WS.GREAT_TURTLE_AHEAD, way.left(clock))) + 1, step):
		var at := way.ahead(clock, d - gone).origin
		if not free.call(GreatKeeper._around(Vector2i(Vector2(at.x, at.z).round()), WS.GREAT_TURTLE_BERTH)):
			return true
	return false


## Hauteur de son dos sous l'un des `points`, à `reach` au plus sous `feet` ; -INF : rien.
func back_under(points: Array, feet: float, reach: float) -> float:
	var m := moment()
	var shape := TurtleRules.solid(m)
	var inverse := m.place.affine_inverse()
	var out := -INF
	for p: Vector2 in points:
		var l := inverse * Vector3(p.x, feet, p.y)
		var y := GreatShape.top(shape, l.x, l.z)
		if y > -INF and y <= l.y + WS.BODY_EDGE_SINK and l.y - y <= reach:
			out = maxf(out, m.place.origin.y + y)
	return out


## Où mettre `p`, à l'eau contre elle, s'il est pris dans son corps ; null : il n'y est pas.
func beside(p: ServerPlayer) -> Variant:
	var m := moment()
	var shape := TurtleRules.solid(m)
	var feet := m.place.affine_inverse() * p.position
	if GreatShape.carries(shape, feet, INF) or not GreatShape.holds(shape, feet + Vector3.UP * WS.GREAT_INSIDE):
		return null
	var out := Vector2(feet.x, feet.z)
	var away := out.normalized() if out.length() > 0.01 else Vector2.RIGHT
	while Geometry2D.is_point_in_polygon(out, TurtleRules.hull(m)):
		out += away * WS.PLAYER_RADIUS
	out += away * WS.PLAYER_RADIUS * 2.0
	return m.place * Vector3(out.x, -WS.SWIM_FLOAT, out.y)
