class_name TurtleKeeper
extends RefCounted
## La tortue-île chez le serveur (docs/plan_creatures.md §9, étape G6) : où elle est, ce qu'elle
## fait, et ce qui est écrit d'elle. Tenue par GreatKeeper, dont elle prend l'horloge et les
## messages ; sa route (TurtleWay) part en entier à chaque changement, daté d'avance.
##
## Pour l'instant : à son mouillage, endormie.

## Ce qui la retient de nager ; toute raison nouvelle s'ajoute dans `why_still`, jamais ailleurs.
enum Still {NO, ASLEEP, WAKING, WAITS, STUCK, SEARCHING, SHUT}

## Plus près que cela devant elle (blocs), personne ne bâtit : on le refuse.
const GAZE := 16.0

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

var _moment: TurtleMoment
var _moment_of := [] # [route, heure] de `_moment`


## Là où la sauvegarde la dit (`read` ne rend pas {}).
func _init(p_keeper: GreatKeeper) -> void:
	keeper = p_keeper
	server = p_keeper.server
	var from: Variant = keeper.saved.get(GreatBeasts.TURTLE)
	var known := read(from)
	sense = known["way"]
	met = from.get("met") is bool and from["met"]
	way = TurtleWay.resting(known["at"], known["yaw"], known["along"])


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
func tick(_delta: float) -> void:
	pass


## La partie se ferme : ce qu'elle cherchait dans un fil s'attend ici.
func close() -> void:
	pass


## Où elle en est à l'heure du gardien : le même objet jusqu'au pas suivant.
func moment() -> TurtleMoment:
	if _moment_of != [way, keeper.clock]:
		_moment_of = [way, keeper.clock]
		_moment = way.moment(keeper.clock)
	return _moment


## Où elle sera dès qu'elle aura vu un radeau et se sera arrêtée ; sa place si elle ne va nulle
## part.
func soon() -> Transform3D:
	if moment().swim > 0.0 or keeper.clock < way.turned_at() or why_still() == Still.STUCK:
		return way.ahead(keeper.clock, WS.GREAT_TURTLE_BRAKE)
	return moment().place


func is_awake() -> bool:
	return moment().awake > 0.0


func why_still() -> Still:
	return Still.NO if is_awake() else Still.ASLEEP


## `p` vient d'appeler son radeau de son dos, et le voilà en `_toward` : elle l'attend.
func wait_for(_p: ServerPlayer, _toward: Vector3) -> void:
	pass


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
