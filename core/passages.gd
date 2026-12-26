class_name Passages
extends RefCounted
## Les pierres de passage (jalon 11) : quelle pierre pour quelle base, où l'une mène, où elle
## se pose, où l'on arrive, et quand le jeu en parle. Logique pure, la même chez le serveur
## (TravelKeeper) et chez le joueur (PassageBook) : la liste des lieux ne passe donc jamais
## par le réseau.
##
## Une base, dans la forme commune aux deux : {id, name, owner_name, totem: Vector3i,
## mine: bool (à soi), member: bool (à soi, ou invité), seen: bool (déjà venu)}.
## Un lieu où aller : {kind (KIND_BASE), id (celui de la base), key ("" pour une base), name,
## by (chez qui, "" : chez soi), at: Vector3i (sa pierre, son totem si elle n'en a pas),
## shut: Shut}.

## Pourquoi l'on ne peut pas y aller : on le peut ; pas encore de pierre là-bas ; jamais venu.
enum Shut { NO, NO_STONE, NEVER_SEEN }

const KIND_BASE := &"base"

## Refus de poser une pierre de passage, comme ceux de tout bloc (GameServer.refusal_text).
const ASLEEP := "les pierres de passage dorment pour cette partie"
const NO_BASE := "une pierre de passage se pose dans une base, autour d'un totem"
const ALREADY_ONE := "une pierre de passage est déjà là : une par base suffit"
const NO_ROOM := "une pierre de passage demande une place libre à côté d'elle, pour y arriver"

## De quel côté est un lieu, tous les huitièmes de tour, à partir du nord (-z) puis vers
## l'est (+x), comme sur la carte.
const WAYS: Array[String] = ["au nord", "au nord-est", "à l'est", "au sud-est", "au sud", "au sud-ouest", "à l'ouest", "au nord-ouest"]
const CLOSE_BY_TEXT := "tout près"


# --- Les pierres et leurs bases ----------------------------------------------------------

## Tient à jour `cells`, les cases des pierres de passage posées : la case `cell` montre
## maintenant le bloc `id` (World.block_changed). Vrai si une pierre est née ou partie.
static func follow(cells: Array[Vector3i], cell: Vector3i, id: int) -> bool:
	if cells.has(cell) == Blocks.is_passage(id):
		return false
	if Blocks.is_passage(id):
		cells.append(cell)
	else:
		cells.erase(cell)
	return true


## La pierre de la base de totem `totem` parmi `cells`, celle où l'on arrive : la plus
## proche du totem, puis dans l'ordre des coordonnées (un totem refondé en réunit parfois
## deux). null : elle n'en a pas.
static func stone_of(totem: Vector3i, cells: Array) -> Variant:
	var best: Variant = null
	var best_d := 0
	for cell: Vector3i in cells:
		var d := (cell - totem).length_squared()
		if BaseZone.contains(totem, cell.x, cell.z) and (best == null or d < best_d or d == best_d and cell < best):
			best = cell
			best_d = d
	return best


## Les lieux où mène une pierre de la base `from_base` : les autres bases dont on est membre,
## ouvertes ou non. Sans ordre (from_here).
static func base_places(bases: Array[Dictionary], cells: Array, from_base: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for base in bases:
		if not base["member"] or base["id"] == from_base:
			continue
		var stone: Variant = stone_of(base["totem"], cells)
		var shut := Shut.NO_STONE if stone == null else (Shut.NO if base["seen"] else Shut.NEVER_SEEN)
		out.append({"kind": KIND_BASE, "id": base["id"], "key": "", "name": base["name"], "by": "" if base["mine"] else base["owner_name"],
			"at": base["totem"] if stone == null else stone, "shut": shut})
	return out


## `places` dans l'ordre de la liste, vus de `eye` : les ouverts, puis les fermés ; chez soi,
## puis chez les autres ; du plus proche au plus lointain.
static func from_here(places: Array[Dictionary], eye: Vector3) -> Array[Dictionary]:
	var out := places.duplicate()
	var rank := func(place: Dictionary) -> Array: return [place["shut"] != Shut.NO, place["by"] != "", _away(eye, place["at"]).length(), place["id"]]
	out.sort_custom(func(a: Dictionary, z: Dictionary) -> bool: return rank.call(a) < rank.call(z))
	return out


static func open_count(places: Array[Dictionary]) -> int:
	return places.filter(func(place: Dictionary) -> bool: return place["shut"] == Shut.NO).size()


## Vrai si l'on part sans rien demander : un seul lieu ouvert, et aucun qui demande d'y aller
## une première fois (celui-là, la liste le montre).
static func goes_at_once(places: Array[Dictionary]) -> bool:
	return open_count(places) == 1 and not places.any(func(place: Dictionary) -> bool: return place["shut"] == Shut.NEVER_SEEN)


## Où est la case `at` vue de `eye`, en mots : « au nord-est, à 320 blocs » (à la dizaine),
## « tout près ».
static func way_text(eye: Vector3, at: Vector3i) -> String:
	var away := _away(eye, at)
	if away.length() < WS.PASSAGE_CLOSE_BY:
		return CLOSE_BY_TEXT
	var side := WAYS[posmod(roundi(atan2(away.x, -away.y) / TAU * WAYS.size()), WAYS.size())]
	var blocks := roundi(away.length() / 10.0) * 10
	return "%s, à %s blocs" % [side, "%d\u00a0%03d" % [blocks / 1000, blocks % 1000] if blocks >= 1000 else str(blocks)]


## De `eye` au milieu de la case `at`, à plat (x, z).
static func _away(eye: Vector3, at: Vector3i) -> Vector2:
	return Vector2(at.x + 0.5 - eye.x, at.z + 0.5 - eye.z)


# --- Poser, arriver ----------------------------------------------------------------------

## Pourquoi une pierre de passage ne tiendrait pas en `cell`, après les refus de tout bloc ;
## "" : elle s'y pose. `base` : celle dont la zone contient `cell`, {} s'il n'y en a pas ;
## `cells` : les pierres déjà posées ; `block_at` et `is_free` : voir arrival.
static func placement_refusal(cell: Vector3i, base: Dictionary, cells: Array, block_at: Callable, is_free: Callable) -> String:
	if base.is_empty():
		return NO_BASE
	if stone_of(base["totem"], cells) != null:
		return ALREADY_ONE
	# Comme si elle y était déjà : on ne tiendra pas dessous, la tête dedans.
	var once_there := func(c: Vector3i) -> int: return Blocks.PASSAGE_STONE if c == cell else block_at.call(c)
	return "" if _beside(cell, base["totem"], once_there, is_free) != null else NO_ROOM


## La case où l'on arrive par la pierre `cell`, celle de la base de totem `totem` : la place
## debout la plus proche d'elle sans traverser un bloc (Standing.nearest), dans la zone de
## cette base, jamais sur la pierre même ni sur la tête du totem ; là où le sol montré suit la grille
## (WS.PASSAGE_FLOOR_GAP) s'il y en a une, sinon la première. null : aucune.
## `block_at(case)` : le bloc d'une case. `is_free(case)` : ni pieds ni tête dans un radeau.
## `floor_gap(case)` : écart (blocs) entre les pieds de qui s'y tient et le sol montré.
static func arrival(cell: Vector3i, totem: Vector3i, block_at: Callable, is_free: Callable, floor_gap: Callable) -> Variant:
	var level: Variant = _beside(cell, totem, block_at, func(c: Vector3i) -> bool: return is_free.call(c) and floor_gap.call(c) <= WS.PASSAGE_FLOOR_GAP)
	return level if level != null else _beside(cell, totem, block_at, is_free)


static func _beside(cell: Vector3i, totem: Vector3i, block_at: Callable, also: Callable) -> Variant:
	return Standing.nearest(cell, block_at, func(c: Vector3i) -> bool:
		return c != cell + Vector3i.UP and c != totem + Vector3i.UP and BaseZone.contains(totem, c.x, c.z) and also.call(c))


# --- Ce que le jeu en dit ----------------------------------------------------------------

## Vrai si la Pierre-Mère brûle et que la règle des pierres est en vigueur (`ws` : null si
## leur état manque).
static func mother_burns(rules: WorldRules, ws: Waystones) -> bool:
	return rules.waystones_enabled() and ws != null and ws.mother != null and ws.mother.lit


## Ce qu'il est temps de dire des pierres de passage à qui a `open_bases` bases ouvertes (il
## en est membre, il y est déjà venu) : 0, rien ; 1, l'annonce ; 2, la piste (il en faut deux
## pour qu'elles se répondent).
static func worth_telling(mother_lit: bool, open_bases: int) -> int:
	return clampi(open_bases, 0, 2) if mother_lit else 0
