class_name PassageBook
extends RefCounted
## Ce que ce joueur sait des pierres de passage (jalon 11) : où elles sont, où chacune le
## mènerait, ce que le serveur dirait. Tout se déduit de ce qu'il a déjà, les blocs posés et
## les bases, par les fonctions du serveur (Passages) ; seul « déjà venu » lui est envoyé.
## L'aide, la liste, les barques et la carte lisent ce livre ; aucune règle n'est ici, le
## serveur décide au moment de partir (TravelKeeper).

## Quelque chose a changé : une pierre, la case juste au-dessus de l'une d'elles (ses mâts),
## une base, un invité, une première venue, une pierre de chemin.
signal changed

## Vrai si bases.json est illisible chez l'hôte : les pierres de passage dorment.
var asleep := false
## Ce que le jeu lui en avait déjà dit avant cette partie (Passages.worth_telling).
var told_at_entry := 0

var _world: World
var _bases := {}
var _me: Player
var _waystones: Waystones
var _rules: WorldRules
var _cells: Array[Vector3i] = []
var _seen := {} # id de base -> true
## Lieux où mène chaque base (id -> liste), 0 : tous ; refaits quand quelque chose a changé.
var _places := {}
## Réponses de placement_refusal (case -> refus), et quand les oublier (ms).
var _answers := {}
var _answers_until := 0


## `bases`, `ws` et les autres sont ceux de la partie, qu'elle tient à jour (touch) ; `info` :
## world_info["passages"]. `_journal` : le carnet, que lira le voyage entre pierres de chemin.
func setup(world: World, bases: Dictionary, info: Variant, me: Player, ws: Waystones, _journal: Journal, rules: WorldRules) -> void:
	_world = world
	_bases = bases
	_me = me
	_waystones = ws
	_rules = rules
	asleep = not info is Dictionary
	if not asleep:
		for id: int in info.get("visited", []):
			_seen[id] = true
		told_at_entry = SaveData.int_of(info.get("told"))
	_cells = world.edits.find_blocks_of(Blocks.passages())
	world.block_changed.connect(_on_block_changed)
	touch()


## Une base, un invité ou une pierre de chemin a changé : tout se redemande.
func touch() -> void:
	_places.clear()
	_answers.clear()
	changed.emit()


## Le serveur l'a vu dans la base `base_id`.
func note_visit(base_id: int) -> void:
	_seen[base_id] = true
	touch()


## La base `base_id` n'est plus.
func forget_base(base_id: int) -> void:
	_seen.erase(base_id)
	touch()


func _on_block_changed(cell: Vector3i, id: int) -> void:
	_answers.clear()
	if Passages.follow(_cells, cell, id) or _cells.has(cell + Vector3i.DOWN):
		touch()


# --- Où elles mènent ---------------------------------------------------------------------

## Les pierres de passage du monde.
func cells() -> Array[Vector3i]:
	return _cells


## La base dont la zone contient `cell`, {} s'il n'y en a pas.
func base_at(cell: Vector3i) -> Dictionary:
	return _me.base_at(cell.x, cell.z)


## Les lieux où mène la pierre `cell` (Passages.base_places), sans ordre (Passages.from_here) ;
## rien si l'on n'est pas membre de sa base.
func base_places(cell: Vector3i) -> Array[Dictionary]:
	var base := base_at(cell)
	var none: Array[Dictionary] = []
	return _places_from(base["id"]) if not base.is_empty() and _me.is_member_of(base) else none


## Vrai si l'on peut rejoindre la base `base_id` par une pierre : elle est ouverte, et une
## autre base dont on est membre a la sienne, d'où partir.
func linked(base_id: int) -> bool:
	var open := func(place: Dictionary) -> bool: return place["id"] == base_id and place["shut"] == Passages.Shut.NO
	var starts := func(place: Dictionary) -> bool: return place["id"] != base_id and place["shut"] != Passages.Shut.NO_STONE
	return _places_from(0).any(open) and _places_from(0).any(starts)


## Combien de bases lui sont ouvertes : il en est membre, il y est déjà venu.
func open_bases() -> int:
	return _entries().filter(func(base: Dictionary) -> bool: return base["member"] and base["seen"]).size()


## Ce qu'il est temps de lui dire des pierres de passage (Passages.worth_telling).
func worth() -> int:
	return Passages.worth_telling(Passages.mother_burns(_rules, _waystones), open_bases())


func _places_from(base_id: int) -> Array[Dictionary]:
	if not _places.has(base_id):
		_places[base_id] = Passages.base_places(_entries(), _cells, base_id)
	return _places[base_id]


## Les bases du monde, vues de ce joueur, dans la forme de Passages.
func _entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in _bases:
		out.append(_entry(_bases[id]))
	return out


func _entry(base: Dictionary) -> Dictionary:
	var mine := _me.is_owner_of(base)
	return {"id": base["id"], "name": base["name"], "owner_name": base["owner_name"], "totem": base["totem"],
		"mine": mine, "member": _me.is_member_of(base), "seen": mine or _seen.has(base["id"])}


# --- Poser -------------------------------------------------------------------------------

## Pourquoi une pierre de passage ne tiendrait pas en `cell`, dit comme le dirait le serveur
## (GameServer.refusal_text) ; "" : elle s'y pose. Demandé plusieurs fois par image pour la
## même case, et la place se cherche : la réponse sert WS.ZONE_ANSWER_TIME secondes, tant
## qu'aucun bloc ne change.
func placement_refusal(cell: Vector3i) -> String:
	var now := Time.get_ticks_msec()
	if now >= _answers_until:
		_answers.clear()
		_answers_until = now + int(WS.ZONE_ANSWER_TIME * 1000.0)
	if not _answers.has(cell):
		var base := base_at(cell)
		var refusal := Passages.ASLEEP if asleep else Passages.placement_refusal(cell, _entry(base) if not base.is_empty() else {}, _cells,
			_world.get_block, func(c: Vector3i) -> bool: return not _me.raft_fills(c) and not _me.raft_fills(c + Vector3i.UP))
		_answers[cell] = GameServer.refusal_text(refusal) if refusal != "" else ""
	return _answers[cell]
