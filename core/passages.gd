class_name Passages
extends RefCounted
## Les pierres de passage (jalon 11) : quelle pierre pour quelle base, où l'une mène, où elle
## se pose, où l'on arrive, et quand le jeu en parle. Logique pure, la même chez le serveur
## (TravelKeeper) et chez le joueur (PassageBook) : la liste des lieux ne passe donc jamais
## par le réseau.
##
## Une base, dans la forme commune aux deux : {id, name, owner_name, totem: Vector3i,
## mine: bool (à soi), member: bool (à soi, ou invité), seen: bool (déjà venu)}.
## Un lieu où aller : {kind (KIND_BASE, KIND_STONE), id (celui de la base, 0 pour une pierre de
## chemin), key (celle de la pierre, "" pour une base), name, by (chez qui, "" : chez soi),
## at: Vector3i (sa pierre, son totem si elle n'en a pas), shut: Shut}.

## Pourquoi l'on ne peut pas y aller : on le peut ; pas encore de pierre là-bas ; jamais venu.
enum Shut { NO, NO_STONE, NEVER_SEEN }

const KIND_BASE := &"base"
const KIND_STONE := &"stone"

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
	var rank := func(place: Dictionary) -> Array: return [place["shut"] != Shut.NO, place["by"] != "", _away(eye, place["at"]).length(), place["id"], place["key"]]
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
	var blocks := roundi(away.length() / 10.0) * 10
	return "%s, à %s blocs" % [_side(away), "%d\u00a0%03d" % [blocks / 1000, blocks % 1000] if blocks >= 1000 else str(blocks)]


## De quel côté de `from` est `at`, en mots : « au nord-est ».
static func side_of(from: Vector3, at: Vector3) -> String:
	return _side(Vector2(at.x - from.x, at.z - from.z))


static func _side(away: Vector2) -> String:
	return WAYS[posmod(roundi(atan2(away.x, -away.y) / TAU * WAYS.size()), WAYS.size())]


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


# --- Entre pierres de chemin rallumées ----------------------------------------------------
# Une option du monde (WorldRules.waystone_travel). Une pierre se désigne par sa clé, la
# Pierre-Mère par WS.MOTHER_KEY ; celle-ci, sans bloc, n'est ni départ ni arrivée.

## Où est la pierre `key` (son socle) ; null : inconnue, ou sans bloc.
static func stone_place(ws: Waystones, key: String) -> Variant:
	if key == WS.MOTHER_KEY:
		return ws.mother.pos if ws.mother != null and ws.mother.placed else null
	return (ws.stones[key] as Waystones.Stone).pos if ws.stones.has(key) else null


## Vrai si la pierre `key` est là, et rallumée.
static func burns(ws: Waystones, key: String) -> bool:
	return stone_place(ws, key) != null and (ws.mother.lit if key == WS.MOTHER_KEY else (ws.stones[key] as Waystones.Stone).lit)


## Les cases de la pierre `key` : on en part quand l'une est à portée.
static func stone_cells(ws: Waystones, key: String) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var at: Variant = stone_place(ws, key)
	if at != null:
		for off: Vector3i in WS.MOTHER_SHAPE if key == WS.MOTHER_KEY else [Vector3i.ZERO, Vector3i.UP]:
			out.append(at + off)
	return out


## Les lieux où mène la pierre `from` : les autres pierres rallumées de son propre carnet
## (`known(clé)`). Aucun tant qu'elle dort. Sans ordre (from_here).
static func stone_places(ws: Waystones, from: String, known: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if ws == null or not burns(ws, from):
		return out
	for key: String in ws.stones.keys() + [WS.MOTHER_KEY]:
		if key != from and burns(ws, key) and known.call(key):
			out.append({"kind": KIND_STONE, "id": 0, "key": key, "by": "", "at": stone_place(ws, key), "shut": Shut.NO,
				"name": CarnetContent.name_of(Journal.PIERRES, key) if key == WS.MOTHER_KEY else Waystones.stone_name(ws.stones[key])})
	return out


## La case où l'on arrive au pied de la pierre `key` : un peu en arrière (WS.PASSAGE_STAND_BACK),
## d'où on la voit tout entière et d'où l'on va jusqu'à elle à pied ; sinon plus près, et au bout
## contre elle, dans le volume où personne ne bâtit (Waystones.stone_guard, mother_guard).
## Devant ses veines plutôt que son chant (`turn` : Waystones.quarter_turn), ses côtés avant ses
## coins, à la hauteur la plus proche de son pied ; là où le sol montré suit la grille s'il y en
## a une, comme à l'arrivée dans une base (arrival, et ce que disent `block_at`, `floor_gap`).
## `is_free(case)` : ni dans un radeau, ni dans un rocher, ni chez quelqu'un. null : aucune.
static func stone_foot(ws: Waystones, key: String, block_at: Callable, is_free: Callable, floor_gap: Callable, turn := 0) -> Variant:
	var at: Variant = stone_place(ws, key)
	if at == null:
		return null
	var mother := key == WS.MOTHER_KEY
	var box := Waystones.mother_guard(at, ws.mother.ground) if mother else Waystones.stone_guard(at)
	var close := WS.MOTHER_GUARD_HALF if mother else WS.WAYSTONE_GUARD_HALF
	for ring in range(maxi(WS.PASSAGE_STAND_BACK, close), close - 1, -1):
		var out := ring > close
		var best: Variant = null
		var best_rank := []
		for x in range(-ring, ring + 1):
			for z in range(-ring, ring + 1):
				if maxi(absi(x), absi(z)) != ring:
					continue
				for y: int in (range(at.y - 1, at.y + 2) if out else range(box[0].y, box[1].y + 1)):
					var c := Vector3i(at.x + x, y, at.z + z)
					if not Standing.holds(c, block_at) or not is_free.call(c):
						continue
					var steep: bool = floor_gap.call(c) > WS.PASSAGE_FLOOR_GAP
					# Ni perché sur la cime d'un arbre, ni là d'où l'on n'irait pas à pied jusqu'à elle.
					if out and (steep or block_at.call(c + Vector3i.DOWN) == Blocks.LEAVES or not _walks_up_to(c, at, close, block_at)):
						continue
					var aside := absi(x) > absi(z) if turn % 2 == 0 else absi(z) > absi(x)
					var rank := [steep, aside, absi(y - at.y), x * x + z * z, x, z, y]
					if best == null or rank < best_rank:
						best = c
						best_rank = rank
		if best != null:
			return best
	return null


## Vrai si, de `c`, on va droit jusqu'à `close` colonnes de `at`, d'une place debout à l'autre,
## sans marche de plus d'un bloc.
static func _walks_up_to(c: Vector3i, at: Vector3i, close: int, block_at: Callable) -> bool:
	var y := c.y
	for ring in range(maxi(absi(c.x - at.x), absi(c.z - at.z)) - 1, close - 1, -1):
		var next := Vector3i(clampi(c.x, at.x - ring, at.x + ring), y, clampi(c.z, at.z - ring, at.z + ring))
		var step := [0, -1, 1].filter(func(dy: int) -> bool: return Standing.holds(next + Vector3i(0, dy, 0), block_at))
		if step.is_empty():
			return false
		y += step[0]
	return true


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
