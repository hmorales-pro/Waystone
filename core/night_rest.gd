class_name NightRest
extends RefCounted
## Dormir fait passer la nuit : dès que tous les joueurs présents dorment en même temps
## (un seul, s'il est seul), le monde passe au matin. Logique pure, tenue par le serveur
## (NightKeeper) : ni nœud, ni réseau, ni horloge. Un lit n'y est qu'une valeur, la même
## pour le même lit : où il se trouve ne la regarde pas.
##
## Tout se relit à chaque pas, rien ne s'annule : se lever, agir, perdre son lit, partir ou
## arriver changent le compte d'eux-mêmes.

## De jour, s'allonger n'est qu'un repos.
const DAY_TEXT := "Tu te reposes. Dès que la nuit tombe, tu peux dormir jusqu'au matin."
const ALONE_TEXT := "Tu t'endors. La nuit va passer."
const ALL_TEXT := "Vous dormez tous. La nuit va passer."
const WAITING_TEXT := "Tu dors. La nuit passera quand %s aussi."
## Le lit est à quelqu'un d'autre pour l'instant (son pseudo) ; dit aussi par l'aide.
const TAKEN_TEXT := "%s y est déjà : il te faut une autre couchette."

## Couchés : clé du joueur -> son lit, le premier arrivé d'abord. Un lit, un dormeur.
var beds := {}
## Ceux qui viennent de s'endormir au dernier pas, et ceux qui se sont couchés dans le lit
## d'un autre (clé -> clé de cet autre).
var fell_asleep: Array[String] = []
var turned_away := {}
## Depuis quand tous dorment (s).
var settled := 0.0
var _asleep := {} # clé -> vrai
var _away := {} # clé -> le lit déjà pris où il est couché


## Vrai de la tombée de la nuit (celle du carnet et de l'annonce) au lever du soleil.
static func is_night(t: float) -> bool:
	var p := DayCycle.phase(t)
	return p >= DayCycle.nightfall_phase() or p < WS.DAWN_PHASE


## L'heure du réveil qui suit `t`.
static func morning_after(t: float) -> float:
	var at := floorf(t) + WS.WAKE_PHASE
	return at if at > t else at + 1.0


func sleeps(key: String) -> bool:
	return _asleep.has(key)


## Un pas de `delta` secondes, à l'heure `t`. `lying` : pour chaque joueur présent (sa
## clé), le lit où il est couché, ou null. Vrai : tous dorment depuis assez longtemps, la
## nuit passe.
func step(lying: Dictionary, t: float, delta: float) -> bool:
	for key: String in beds.keys():
		if lying.get(key) != beds[key]:
			beds.erase(key)
	fell_asleep.clear()
	turned_away.clear()
	for key: String in lying:
		var bed: Variant = lying[key]
		var holder: Variant = beds.find_key(bed) if bed != null else null
		if bed != null and holder == null:
			beds[key] = bed
		if holder == null or holder == key:
			_away.erase(key)
		elif _away.get(key) != bed:
			_away[key] = bed
			turned_away[key] = holder
	var night := is_night(t)
	for key: String in _asleep.keys():
		if not night or not beds.has(key):
			_asleep.erase(key)
	if night:
		for key: String in beds:
			if not _asleep.has(key):
				_asleep[key] = true
				fell_asleep.append(key)
	# Personne n'est là : personne ne dort.
	settled = settled + delta if not lying.is_empty() and _asleep.size() == lying.size() else 0.0
	if settled < WS.SLEEP_SETTLE:
		return false
	settled = 0.0
	return true


## Ce qu'on dit, la nuit, à qui dort (`sleeps`) ou non : `sleepers` et `awake` sont les
## pseudos des autres, ceux qui dorment et ceux qui sont debout. « Tom dort », et non
## « s'est couché » : la phrase va à tout le monde.
static func line(sleeps_too: bool, sleepers: Array, awake: Array) -> String:
	if not sleeps_too:
		var who := _they(sleepers, "dort", "dorment")
		return "%s. La nuit passera quand tu dormiras aussi." % who if awake.is_empty() \
			else "%s. La nuit passera quand vous dormirez tous : encore %d." % [who, awake.size() + 1]
	if not awake.is_empty():
		return WAITING_TEXT % _they(awake, "dormira", "dormiront")
	return ALONE_TEXT if sleepers.is_empty() else ALL_TEXT


## Vrai pour ce que `line` dit à qui dort : faux dès qu'il se relève.
static func is_sleeper_text(text: String) -> bool:
	return text in [ALONE_TEXT, ALL_TEXT] or text.begins_with(WAITING_TEXT.get_slice("%s", 0))


static func _they(names: Array, one: String, several: String) -> String:
	if names.size() == 1:
		return "%s %s" % [names[0], one]
	return "%s et %s %s" % [names[0], names[1] if names.size() == 2 else "%d autres" % (names.size() - 1), several]
