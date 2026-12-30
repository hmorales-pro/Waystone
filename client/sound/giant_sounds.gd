class_name GiantSounds
extends Node
## Le géant de mousse, à l'oreille : un pas grave et mou là où son pied se pose, les
## feuilles qui se referment derrière lui, le bois qui ploie quand il se penche ou se
## relève, la mousse qui se tasse quand il s'assied. Déduit de sa marche (GiantWalk) et de
## l'horloge des grandes créatures, comme son image : aucun message. Il n'a pas de voix, et
## ses lucioles se taisent.

const STEP := SoundCatalog.PREFIX + "giant.step"
const LEAVES := SoundCatalog.PREFIX + "giant.leaves"
const BOW := SoundCatalog.PREFIX + "giant.bow"
const SIT := SoundCatalog.PREFIX + "giant.sit"
## Blocs au-dessus du sol : les feuilles qu'il frôle, et son dos.
const CROWN := Vector3(0, 5, 0)
const BACK := Vector3(0, 6, 0)
## Un arrêt plus vieux que cela (secondes) ne se dit plus : on arrive, ou l'image a sauté.
const LATE := 1.0

var field: SoundField
var game: Node
var _walk: GiantWalk
var _told := 0 # le dernier `beat` dit, ou passé sans nous


func _process(_delta: float) -> void:
	var great: GreatField = game.great_field
	var player: Player = game.local_player
	if great != null and player != null and game.world.is_ready_for_play() and not player.waiting_for_terrain:
		follow(great.beasts.get(GreatBeasts.GIANT, {}).get("walk"), great.clock.time)


## Où il en est, en un nombre : 2 n quand un pied s'est posé au point n, 2 n + 1 quand il
## s'arrête là, 2 n + 2 quand il s'y assied. Le même chez une marche refaite en route : ses
## points gardent leur rang.
static func beat(m: GiantWalk.Moment) -> int:
	return 2 * (m.step + int(m.t >= GiantWalk.LAND)) + int(m.waiting >= 0.0) + int(m.over)


## Dit ce qui vient d'arriver à l'heure `clock`, une fois, et jamais ce qu'on a manqué.
func follow(walk: GiantWalk, clock: float) -> void:
	if walk == null or clock < walk.start:
		return
	if _walk == null or _walk.start != walk.start: # une autre nuit
		_told = 0
	_walk = walk
	var m := walk.moment(clock)
	var now := beat(m)
	if now <= _told:
		return
	_told = now
	if m.waiting >= 0.0:
		# Il attend debout, ou il repart aussitôt : rien ne ploie.
		if m.waiting < LATE and (m.over or m.step <= walk.steps() and m.waiting + m.wait_left > GiantWalk.BOW):
			field.play(SIT if m.over else BOW, walk.body(m).origin + BACK)
	elif m.t >= GiantWalk.LAND:
		var foot := walk.spot(m.step + 1)
		field.play(STEP, foot)
		field.play(LEAVES, foot + CROWN)
