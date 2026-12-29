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
var _journal: Journal
var _cells: Array[Vector3i] = []
var _seen := {} # id de base -> true
## Lieux où mène chaque base (id -> liste), 0 : tous ; refaits quand quelque chose a changé.
var _places := {}
## Lieux où mène chaque pierre de chemin (clé -> liste), refaits de même.
var _stone_places := {}
## Contrée de chaque lieu montré (case -> nom, dans une phrase) : elle ne change jamais.
var _regions := {}
## Combien de bases lui sont ouvertes, et combien d'entre elles ont leur pierre ; [] : à refaire.
var _tally: Array[int] = []
## Réponses de placement_refusal (case -> refus), et quand les oublier (ms).
var _answers := {}
var _answers_until := 0


## `bases`, `ws` et les autres sont ceux de la partie, qu'elle tient à jour (touch) ; `info` :
## world_info["passages"] ; `journal` : son carnet, où sont les pierres de chemin trouvées.
func setup(world: World, bases: Dictionary, info: Variant, me: Player, ws: Waystones, journal: Journal, rules: WorldRules) -> void:
	_world = world
	_bases = bases
	_me = me
	_waystones = ws
	_rules = rules
	_journal = journal
	asleep = not info is Dictionary
	if not asleep:
		for id: int in info.get("visited", []):
			_seen[id] = true
		told_at_entry = SaveData.int_of(info.get("told"))
	_cells = world.edits.find_blocks_of(Blocks.passages())
	world.block_changed.connect(_on_block_changed)
	touch()


## Une base, un invité, une pierre de chemin ou son carnet a changé : tout se redemande.
func touch() -> void:
	_places.clear()
	_stone_places.clear()
	_tally.clear()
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


## Les lieux où mène la pierre `cell` (Passages.base_places, et « region » : le nom de leur
## contrée), sans ordre (Passages.from_here) ; rien si l'on n'est pas membre de sa base.
func base_places(cell: Vector3i) -> Array[Dictionary]:
	var base := base_at(cell)
	var none: Array[Dictionary] = []
	return _places_from(base["id"]) if not base.is_empty() and _me.is_member_of(base) else none


## Les pierres de chemin où mène celle de clé `from` (Passages.stone_places), sans ordre ;
## aucune si ce monde n'a pas l'option.
func stone_places(from: String) -> Array[Dictionary]:
	if not _stone_places.has(from):
		var none: Array[Dictionary] = []
		_stone_places[from] = Passages.stone_places(_waystones, from, func(key: String) -> bool: return _journal.has(Journal.PIERRES, key)) \
			if _rules.waystone_travel() else none
	return _stone_places[from]


## Vrai si la pierre de chemin `key` est à portée de `eye`, et mène quelque part.
func stone_in_reach(key: String, eye: Vector3) -> bool:
	return not stone_places(key).is_empty() and Passages.stone_cells(_waystones, key).any(func(cell: Vector3i) -> bool:
		return BlockInteraction.within_reach(eye, cell, WS.REACH_TOLERANCE))


## Vrai si l'on peut rejoindre la base `base_id` par une pierre : elle est ouverte, et une
## autre base dont on est membre a la sienne, d'où partir.
func linked(base_id: int) -> bool:
	var open := func(place: Dictionary) -> bool: return place["id"] == base_id and place["shut"] == Passages.Shut.NO
	var starts := func(place: Dictionary) -> bool: return place["id"] != base_id and place["shut"] != Passages.Shut.NO_STONE
	return _places_from(0).any(open) and _places_from(0).any(starts)


## Combien de bases lui sont ouvertes : il en est membre, il y est déjà venu.
func open_bases() -> int:
	return _tallied()[0]


## Combien d'entre elles ont leur pierre ; à partir de deux, elles se répondent.
func bases_with_stone() -> int:
	return _tallied()[1]


## Demandé à chaque image (Hud.passage_piste) : on ne recompte que si quelque chose a changé.
func _tallied() -> Array[int]:
	if _tally.is_empty():
		var open := _entries().filter(func(base: Dictionary) -> bool: return base["member"] and base["seen"])
		_tally = [open.size(), open.filter(func(base: Dictionary) -> bool: return Passages.stone_of(base["totem"], _cells) != null).size()]
	return _tally


## Ce qu'il est temps de lui dire des pierres de passage (Passages.worth_telling).
func worth() -> int:
	return Passages.worth_telling(Passages.mother_burns(_rules, _waystones), open_bases())


func _places_from(base_id: int) -> Array[Dictionary]:
	if not _places.has(base_id):
		_places[base_id] = Passages.base_places(_entries(), _cells, base_id)
		for place: Dictionary in _places[base_id]:
			place["region"] = _region_of(place["at"])
	return _places[base_id]


## « montagne » : sans nom à elles, deux bases se reconnaissent à leur pays.
func _region_of(at: Vector3i) -> String:
	if not _regions.has(at):
		var key := _world.region_at(Vector3(at))
		_regions[at] = CarnetContent.name_of(Journal.CONTREES, key).to_lower() if key != "" else ""
	return _regions[at]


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


# --- Devant une pierre ---------------------------------------------------------------------

const NOT_MINE := "La pierre de passage de %s."
const PUT_ONE_TOO := "Pose une pierre de passage à « %s » aussi : elles se répondront."
const ASK_OWNER := "Elle mène aux autres bases de %s : demande-lui de t'y inviter."
const FOUND_ANOTHER := "Fonde une autre base (un totem), et poses-y aussi une pierre de passage : elles se répondront."

## Ce que fait E devant la pierre `cell`, vue de `eye`. L'aide et le geste (Hud.passage_hint,
## Player.interact_with_passage) lisent cette même réponse :
## - {go: lieu} : elle y mène, tout de suite ;
## - {choose: [lieux]} : « Où aller ? », dans l'ordre de la liste ;
## - {say: texte} : elle ne mène nulle part ; E ne fait rien, et voici quoi faire.
func at_stone(cell: Vector3i, eye: Vector3) -> Dictionary:
	if asleep:
		return {"say": GameServer.refusal_text(Passages.ASLEEP)}
	var base := base_at(cell)
	if base.is_empty():
		return {"say": TravelKeeper.IN_NO_BASE}
	if not _me.is_member_of(base):
		return {"say": NOT_MINE % base["owner_name"]}
	var places := Passages.from_here(base_places(cell), eye)
	if Passages.goes_at_once(places):
		return {"go": places[0]}
	if Passages.open_count(places) > 0:
		return {"choose": places}
	for shut: Array in [[Passages.Shut.NEVER_SEEN, TravelKeeper.NEVER_SEEN], [Passages.Shut.NO_STONE, PUT_ONE_TOO]]:
		for place in places:
			if place["shut"] == shut[0]:
				return {"say": shut[1] % place["name"]}
	return {"say": ASK_OWNER % base["owner_name"] if _leads_only_them(base) else FOUND_ANOTHER}


## Vrai si la pierre de `base`, celle d'un ami, mène à une autre des siennes où l'on n'est
## pas invité.
func _leads_only_them(base: Dictionary) -> bool:
	var owner_key := Nickname.key_of(base["owner_name"])
	return not _me.is_owner_of(base) and _entries().any(func(other: Dictionary) -> bool:
		return other["id"] != base["id"] and Nickname.key_of(other["owner_name"]) == owner_key \
			and Passages.stone_of(other["totem"], _cells) != null)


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
