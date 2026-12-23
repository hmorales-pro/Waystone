extends RefCounted
## Chercheur aveugle des filons, pour tools/vein_sites_check.gd et les tests :
## un marcheur imparfait qui cherche une pierre sans savoir où elle est.
##
## Deux parties qui ne se mélangent pas :
## - Eyes connaît le monde (rochers, pierres, relief) et ne rend que ce qu'un
##   joueur verrait d'où il est : dans son champ, à sa portée, rien devant ;
## - Mind décide avec cela seulement, plus ce qu'un joueur a sous les yeux :
##   le cercle de la carte, la mer et la terre de la carte, ses propres pas.
## Preuve : sans pierres dans Eyes, le chemin est le même jusqu'au moment où la
## pierre aurait été vue (_test_vein_seeker).
##
## Une recherche ne finit que sur la bonne pierre ; une autre pierre trouvée en
## chemin est notée, rallumée, et l'on continue. Les pierres déjà rallumées et
## les rochers de leurs filons (éveillés) sont là, comme dans une vraie partie.
##
## Temps en secondes de jeu. Limites : personne ne s'arrête pour admirer, les
## portées de vue et l'attention sont des hypothèses, pas des mesures.

const STEP := 0.25 # secondes par pas
const GIVE_UP := 1800.0
const SWIM_SPEED := WS.PLAYER_WALK_SPEED * WS.SWIM_SPEED_FACTOR
## Champ de vision (demi-angle) en marchant ; en s'arrêtant, on tourne sur soi.
const HALF_VIEW := 0.95
const LOOK_EVERY := 0.5
const STONE_REACH := 45.0
const STONE_TOP := 2.0

## Les marcheurs. Ce que voient leurs yeux :
## - reach : portée de vue d'un rocher ; stone : d'une pierre (blocs) ;
## - notice : chances par seconde de remarquer ce qui est en vue, à moins de la
##   moitié de la portée (FAR_NOTICE fois moins au-delà) ;
## - awake : distance où un rocher éveillé se reconnaît (0 : jamais) ;
## - blind : ne remarque aucun rocher.
## Ce que fait leur tête :
## - reads : lit le sens de la veine ; flip : chances, à chaque lecture, de la
##   prendre par le mauvais bout ;
## - walk : "corners" (les coins du cercle, l'un après l'autre), "ring" (longe le
##   cercle, puis plus large) ou "stroll" (au hasard) ;
## - knows : sait où est la pierre ; today : le jeu d'aujourd'hui, un cercle
##   autour de la pierre et aucun rocher.
const READER := {"reach": 40.0, "stone": STONE_REACH, "notice": 0.35, "awake": 24.0, "blind": false, "reads": true,
	"flip": 0.0, "walk": "corners", "knows": false, "today": false}
static var KINDS := {
	"ligne droite": _kind({"blind": true, "knows": true}),
	"aujourd'hui": _kind({"blind": true, "today": true}),
	"lecteur": _kind({}),
	"éveillés vus de près": _kind({"awake": WS.VEIN_READ_DISTANCE}),
	"éveillés confondus": _kind({"awake": 0.0}),
	"fatigué": _kind({"reach": 24.0, "notice": 0.21}),
	"nuit": _kind({"reach": 12.0, "stone": 24.0, "awake": 12.0}),
	"se trompe 1 fois sur 5": _kind({"flip": 0.2}),
	"lit à l'envers": _kind({"flip": 1.0}),
	"sans lire": _kind({"reads": false}),
	"longe le cercle": _kind({"blind": true, "walk": "ring"}),
	"reste dans le cercle": _kind({"blind": true}),
	"hasard": _kind({"blind": true, "walk": "stroll"}),
}


static func _kind(changes: Dictionary) -> Dictionary:
	return READER.merged(changes, true)


const FAR_NOTICE := 0.4


## Relief et arbres d'un monde, calculés par carrés au fil des pas (chaque fil
## a le sien).
class Ground:
	const TILE := WS.TREE_CELL * 8
	const SIDE := WS.WORLD_SIZE
	const MAX_DROP := 4 # on ne saute pas de plus haut

	var shape: WorldShape
	var _h := PackedByteArray()
	var _leaf_lo := PackedByteArray()
	var _leaf_hi := PackedByteArray()
	var _trunk := PackedByteArray()

	func _init(p_shape: WorldShape) -> void:
		shape = p_shape
		_h.resize(SIDE * SIDE)
		_h.fill(0)
		_leaf_lo.resize(SIDE * SIDE)
		_leaf_lo.fill(0)
		_leaf_hi.resize(SIDE * SIDE)
		_leaf_hi.fill(0)
		_trunk.resize(SIDE * SIDE)
		_trunk.fill(0)

	## Hauteur du sol (WorldShape.surface_height) ; 0 hors du monde.
	func height(x: int, z: int) -> int:
		if x < 0 or z < 0 or x >= SIDE or z >= SIDE:
			return 0
		var v := _h[z * SIDE + x]
		if v == 0:
			_load(x / TILE, z / TILE)
			v = _h[z * SIDE + x]
		return v

	## Hauteur où l'on est : le sol, ou la surface de l'eau.
	func surface(p: Vector2) -> int:
		return maxi(height(floori(p.x), floori(p.y)), WS.SEA_LEVEL)

	func is_sea(p: Vector2) -> bool:
		return height(floori(p.x), floori(p.y)) < WS.SEA_LEVEL

	## Un pas d'une colonne à l'autre : un bloc à monter au plus, pas de tronc,
	## pas de grande chute.
	func can_step(a: Vector2, b: Vector2) -> bool:
		var x := floori(b.x)
		var z := floori(b.y)
		if mini(x, z) < WS.VEIN_BORDER or maxi(x, z) >= SIDE - WS.VEIN_BORDER:
			return false
		var rise := surface(b) - surface(a)
		return rise <= 1 and rise >= -MAX_DROP and _trunk[z * SIDE + x] == 0

	## Vrai si l'on peut partir d'ici à pied : au moins `room` colonnes accessibles
	## (ni un trou, ni un piton, ni une place entre des troncs).
	func is_open(at: Vector2, room := 600) -> bool:
		var first := Vector2i(at.floor())
		var known := {first: true}
		var todo: Array[Vector2i] = [first]
		while not todo.is_empty() and known.size() < room:
			var c: Vector2i = todo.pop_back()
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not known.has(c + d) and can_step(Vector2(c) + Vector2(0.5, 0.5), Vector2(c + d) + Vector2(0.5, 0.5)):
					known[c + d] = true
					todo.append(c + d)
		return known.size() >= room

	## Vrai si rien (sol, tronc, feuillage) ne cache `to` depuis `from`.
	func sees(from: Vector3, to: Vector3) -> bool:
		var d := Vector2(to.x - from.x, to.z - from.z).length()
		var n := int(d)
		for i in range(1, n):
			var p := from.lerp(to, float(i) / n)
			var x := floori(p.x)
			var z := floori(p.z)
			if p.y < height(x, z):
				return false
			var j := z * SIDE + x
			if _leaf_hi[j] > 0 and p.y >= _leaf_lo[j] and p.y < _leaf_hi[j]:
				return false
		return true

	func _load(tx: int, tz: int) -> void:
		for z in range(tz * TILE, mini((tz + 1) * TILE, SIDE)):
			for x in range(tx * TILE, mini((tx + 1) * TILE, SIDE)):
				_h[z * SIDE + x] = shape.surface_height(x, z)
		var cells := TILE / WS.TREE_CELL
		for cz in range(tz * cells, (tz + 1) * cells):
			for cx in range(tx * cells, (tx + 1) * cells):
				var tree := WorldFeatures.tree_cell(shape, cx, cz)
				if tree == WorldFeatures.NONE:
					continue
				for dz in range(-WS.TREE_CROWN_RADIUS, WS.TREE_CROWN_RADIUS + 1):
					for dx in range(-WS.TREE_CROWN_RADIUS, WS.TREE_CROWN_RADIUS + 1):
						var x := tree.x + dx
						var z := tree.y + dz
						if x < 0 or z < 0 or x >= SIDE or z >= SIDE:
							continue
						var j := z * SIDE + x
						var span := WorldFeatures.tree_span_in(tree, x, z, _h[j])
						if span == WorldFeatures.EMPTY_TREE:
							continue
						_trunk[j] = 1 if span.y > span.x else 0
						_leaf_lo[j] = span.x if span.y > span.x else span.z
						_leaf_hi[j] = span.w


## Les yeux : ce qui se voit d'un point.
class Eyes:
	const BUCKET := 48

	var ground: Ground
	## Pierres rallumées : index -> true. Elles ne sont plus un but, et leurs
	## rochers sont éveillés. Une pierre trouvée en chemin s'y ajoute.
	var lit := {}
	var _kind: Dictionary
	var _rocks: Array[Dictionary]
	var _owner: PackedInt32Array # rocher -> pierre de son filon
	var _rock_at := PackedVector2Array()
	var _stone_at := PackedVector2Array()
	var _stone_y := PackedInt32Array()
	var _rock_cells := {}
	var _stone_cells := {}
	## Tirages séparés : remarquer une pierre ne change pas ceux des rochers.
	var _rng := RandomNumberGenerator.new()
	var _stone_rng := RandomNumberGenerator.new()

	func _init(p_ground: Ground, rocks: Array[Dictionary], owner: PackedInt32Array, stones: Array[Vector3i],
			kind: Dictionary, p_seed: int, p_lit := {}) -> void:
		ground = p_ground
		lit = p_lit
		_kind = kind
		_rng.seed = p_seed
		_stone_rng.seed = p_seed + 1
		if not kind["today"]:
			_rocks = rocks
			_owner = owner
		for r in _rocks:
			_rock_at.append(Vector2(r["pos"].x + 0.5, r["pos"].z + 0.5))
		for s in stones:
			_stone_at.append(Vector2(s.x + 0.5, s.z + 0.5))
			_stone_y.append(s.y)
		_fill_cells(_rock_cells, _rock_at)
		_fill_cells(_stone_cells, _stone_at)

	func _fill_cells(cells: Dictionary, at: PackedVector2Array) -> void:
		for i in at.size():
			var c := Vector2i(at[i] / BUCKET)
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var k := c + Vector2i(dx, dz)
					if not cells.has(k):
						cells[k] = []
					cells[k].append(i)

	func _eye(p: Vector2) -> Vector3:
		return Vector3(p.x, ground.surface(p) + WS.PLAYER_EYE_HEIGHT, p.y)

	func _noticed(rng: RandomNumberGenerator, d: float, far: float, seconds: float) -> bool:
		var rate: float = _kind["notice"] * (1.0 if d < far * 0.5 else FAR_NOTICE)
		return rng.randf() < 1.0 - exp(-rate * seconds)

	## Ce qu'on remarque en `seconds` secondes : {"rocks": [{"id", "at"}],
	## "stones": [Vector2]}.
	func look(p: Vector2, cap: float, half: float, seconds: float) -> Dictionary:
		var out := {"rocks": [], "stones": []}
		var cell := Vector2i(p / BUCKET)
		var reach: float = _kind["reach"]
		var stone_reach: float = _kind["stone"]
		for i: int in ([] if _kind["blind"] else _rock_cells.get(cell, [])):
			var d := p.distance_to(_rock_at[i])
			if d <= reach and _facing(p, _rock_at[i], cap, half) and _noticed(_rng, d, reach, seconds):
				var foot: Vector3i = _rocks[i]["pos"]
				if ground.sees(_eye(p), Vector3(_rock_at[i].x, foot.y + WS.VEIN_ROCK_HEIGHT, _rock_at[i].y)):
					out["rocks"].append({"id": i, "at": _rock_at[i]})
		for i: int in _stone_cells.get(cell, []):
			var d := p.distance_to(_stone_at[i])
			if not lit.has(i) and d <= stone_reach and _facing(p, _stone_at[i], cap, half) \
					and _noticed(_stone_rng, d, stone_reach, seconds) \
					and ground.sees(_eye(p), Vector3(_stone_at[i].x, _stone_y[i] + STONE_TOP, _stone_at[i].y)):
				out["stones"].append(_stone_at[i])
		return out

	func _facing(p: Vector2, to: Vector2, cap: float, half: float) -> bool:
		return half >= PI or p.distance_to(to) < 3.0 or absf(angle_difference(cap, (to - p).angle())) <= half

	## La veine d'un rocher, de près seulement : {"form", "cap"}.
	func read(p: Vector2, id: int) -> Dictionary:
		if p.distance_to(_rock_at[id]) > WS.VEIN_READ_DISTANCE:
			return {}
		return {"form": VeinSites.form(_rocks[id]["rank"]), "cap": VeinSites.heading_angle(_rocks[id]["heading"])}

	## Vrai si, d'ici, le rocher se reconnaît comme éveillé : sa pierre est rallumée.
	func is_awake(p: Vector2, id: int) -> bool:
		return lit.has(_owner[id]) and p.distance_to(_rock_at[id]) <= float(_kind["awake"])

	## Pierre endormie découverte en passant (règle du jeu : WAYSTONE_FOUND_DISTANCE), ou -1.
	func found(p: Vector2) -> int:
		for i: int in _stone_cells.get(Vector2i(p / BUCKET), []):
			if not lit.has(i) and p.distance_to(_stone_at[i]) <= WS.WAYSTONE_FOUND_DISTANCE:
				return i
		return -1

	## Rochers du filon de la pierre `stone` que le serveur note quand on est là.
	func noted(p: Vector2, stone: int) -> Array[int]:
		var out: Array[int] = []
		for i: int in _rock_cells.get(Vector2i(p / BUCKET), []):
			if _owner[i] == stone and p.distance_to(_rock_at[i]) <= WS.VEIN_READ_DISTANCE:
				out.append(i)
		return out

	func stone_at(i: int) -> Vector2:
		return _stone_at[i] if i < _stone_at.size() else Vector2.INF

	func rock_stone(id: int) -> int:
		return _owner[id]


## La tête : ne reçoit que des perceptions, applique la table de lecture.
class Mind:
	enum Mode { SEARCH, GO, READ, LOOK, FOLLOW, RETURN, REACH }

	const READ_TIME := 6.0
	const LOOK_TIME := 3.0
	const READ_ERROR := 0.35 # écart type du sens lu (radians)
	const FORM_ERROR := 0.1 # chances de se tromper d'aspect
	const LEG := 60.0 # « plus de rocher depuis 60 blocs : je reviens au dernier »
	const LEG_RICH := 45.0
	const LEG_MORE := 8.0
	const FAN := 0.45 # écart ajouté à chaque nouvel essai, d'un côté puis de l'autre
	const BEHIND := 1.3 # un rocher hors de ce cône n'est pas la suite
	const MAX_TRIES := 6
	const MAX_ROUNDS := 3 # reprises depuis les traits notés sur la carte, avant de revenir au cercle
	const CIRCLE_LEGS := 4 # coins du cercle revus avant de reprendre d'un trait noté
	const ROUND_MORE := 20.0 # on va plus loin à chaque reprise
	const TRIES_ANY := 2 # après tant d'échecs, tout rocher est bon à voir
	const AT_ROCK := 3.0
	const ROAM := 2.5 # au hasard : jusqu'à tant de rayons du cercle
	const RINGS: Array[float] = [1.0, 1.7, 2.35] # tours de qui longe le cercle, en rayons
	const RING_POINTS := 10

	var pos: Vector2
	var cap: float
	var mode := Mode.SEARCH
	var clues := 0 # indices reçus (rocher vu, rocher lu, pierre vue)
	var reads: Array[int] = []
	var lost := 0 # retours au dernier rocher
	var dropped := 0 # rochers vus, jamais atteints

	var _kind: Dictionary
	var _rng := RandomNumberGenerator.new()
	var _sea: Callable # la carte : Callable(Vector2) -> bool
	var _zone: Vector2
	var _radius: float
	var _known := {} # id -> {"at", "done"}
	var _target := -1
	var _goal := Vector2.ZERO
	var _timer := 0.0
	var _leg := 0.0
	var _notes: Array[Dictionary] = [] # traits notés sur la carte : {"at", "vein", "form"}
	var _last := false
	var _last_at := Vector2.ZERO
	var _last_vein := 0.0
	var _last_cap := 0.0 # le sens tel qu'on l'a lu
	var _last_form := 0
	var _tries := 0
	var _rounds := 0
	var _corners := 0
	var _guided := false
	var _awake: Callable # Callable(id) -> bool
	var _ring_side := 0.0
	var _ring_angle := 0.0
	var _ring_n := 0
	var _trail := PackedVector2Array()

	func _init(kind: Dictionary, start: Vector2, zone: Vector2, radius: float, sea: Callable, awake: Callable,
			p_seed: int) -> void:
		_kind = kind
		_awake = awake
		_rng.seed = p_seed
		_sea = sea
		pos = start
		_zone = zone
		_radius = radius
		_search()

	func is_moving() -> bool:
		return mode != Mode.READ and mode != Mode.LOOK

	## Coup de pouce : la carte montre où dort la pierre, puis se resserre.
	func guide(zone: Vector2, radius: float) -> void:
		_zone = zone
		_radius = radius
		_guided = true
		_trail.clear()
		clues += 1
		if mode == Mode.SEARCH or _tries > 0:
			_last = false
			_search()

	## Une autre pierre vient d'être trouvée en chemin : on reprend la recherche.
	func resume() -> void:
		_look()

	## « ligne droite » : on lui dit tout.
	func tell(stone: Vector2) -> void:
		_goal = stone
		mode = Mode.REACH

	## Une décision. `seen` : Eyes.look ; `vein` : Callable(id) -> Eyes.read ;
	## `stopped` : le dernier pas n'a pas pu se faire.
	func think(seen: Dictionary, vein: Callable, stopped: bool, dt: float) -> void:
		if mode == Mode.REACH:
			cap = (_goal - pos).angle()
			_timer -= dt
			if not _kind["knows"] and _timer <= 0.0:
				_look() # pas de passage par là : on la reverra d'ailleurs
			return
		if not seen["stones"].is_empty():
			clues += 1
			_goal = seen["stones"][0]
			_timer = 2.0 * _walk_time(_goal)
			mode = Mode.REACH
			return
		var news := false
		for r: Dictionary in seen["rocks"]:
			if not _known.has(r["id"]):
				_known[r["id"]] = {"at": r["at"], "done": false}
				if not _spent(r["id"]):
					clues += 1
					news = true
		_timer -= dt
		match mode:
			Mode.SEARCH:
				if (news and _go_on()) or not (pos.distance_to(_goal) < AT_ROCK or _timer <= 0.0 or stopped):
					pass
				elif _kind["walk"] == "corners" or _guided:
					_look()
				else:
					_search()
			Mode.GO:
				if _spent(_target):
					_look()
				elif pos.distance_to(_goal) < AT_ROCK:
					mode = Mode.READ
					_timer = READ_TIME
				elif _timer <= 0.0:
					_known[_target]["done"] = true
					dropped += 1
					_look()
			Mode.READ:
				if _timer <= 0.0:
					_read(vein.call(_target))
			Mode.LOOK:
				if _timer <= 0.0 and not _go_on():
					_next()
			Mode.FOLLOW:
				var ahead := Vector2.from_angle(cap)
				if not (news and _go_on()):
					_leg -= WS.PLAYER_WALK_SPEED * dt
					if _leg <= 0.0 or stopped or (_sea.call(pos + ahead * 12.0) and _sea.call(pos + ahead * 24.0)):
						_leg = 0.0
						_look()
			Mode.RETURN:
				if not (news and _go_on()) and (pos.distance_to(_goal) < AT_ROCK or _timer <= 0.0):
					_fan()
		if mode == Mode.SEARCH or mode == Mode.GO or mode == Mode.RETURN:
			cap = (_goal - pos).angle()

	func _look() -> void:
		mode = Mode.LOOK
		_timer = LOOK_TIME

	## Rocher dont il n'y a plus rien à apprendre : lu, laissé, ou éveillé et
	## reconnu d'ici.
	func _spent(id: int) -> bool:
		if not _known[id]["done"] and _awake.call(id):
			_known[id]["done"] = true
		return _known[id]["done"]

	func _walk_time(to: Vector2) -> float:
		return pos.distance_to(to) / WS.PLAYER_WALK_SPEED * 2.5 + 10.0

	func _read(vein: Dictionary) -> void:
		_known[_target]["done"] = true
		if vein.is_empty():
			dropped += 1
			_look()
			return
		clues += 1
		reads.append(_target)
		var form: int = vein["form"]
		if _rng.randf() < FORM_ERROR:
			form = clampi(form + (1 if _rng.randf() < 0.5 else -1), VeinSites.Form.RICH, VeinSites.Form.THIN)
		_notes.append({"at": _known[_target]["at"], "vein": vein["cap"], "form": form})
		_start_from(_notes.size() - 1)
		_rounds = 0
		_leg = -1.0
		_look()

	func _start_from(note: int) -> void:
		_last = true
		_last_at = _notes[note]["at"]
		_last_vein = _notes[note]["vein"]
		_last_form = _notes[note]["form"]
		_tries = 0
		_read_sense()

	## Le sens lu : à peu près celui de la veine, parfois par le mauvais bout ;
	## n'importe lequel si on ne lit pas.
	func _read_sense() -> void:
		if _kind["flip"] > 0.0 and _rng.randf() < _kind["flip"]:
			_last_cap = _last_vein + PI + _rng.randfn(0.0, READ_ERROR)
			return
		_last_cap = _last_vein + _rng.randfn(0.0, READ_ERROR) if _kind["reads"] else _rng.randf_range(0.0, TAU)

	## Après un tour sur soi sans rien de neuf.
	func _next() -> void:
		if not _last:
			_corners += 1
			if not _notes.is_empty() and not _guided and _corners > CIRCLE_LEGS:
				_try_another()
			else:
				_search()
		elif _leg < 0.0: # on vient de lire : on part du côté du gros bout
			cap = _last_cap
			_start_leg()
		elif _guided and _tries > 0:
			_last = false
			_search()
		else:
			lost += 1
			mode = Mode.RETURN
			_goal = _last_at
			_timer = _walk_time(_goal)

	func _start_leg() -> void:
		mode = Mode.FOLLOW
		_leg = (LEG_RICH if _last_form == VeinSites.Form.RICH else LEG) + LEG_MORE * _tries + ROUND_MORE * _rounds

	## De retour au dernier rocher : on le relit et on repart un peu plus à côté.
	func _fan() -> void:
		_tries += 1
		if _tries > MAX_TRIES:
			_try_another()
			return
		_read_sense()
		cap = _last_cap
		if _kind["reads"]:
			cap += (1.0 if _tries % 2 == 1 else -1.0) * FAN * floorf(_tries / 2.0)
		_start_leg()

	## Rien autour de ce rocher : on reprend d'un autre trait de la carte (les
	## plus gros d'abord), plus loin ; après MAX_ROUNDS reprises, le cercle.
	func _try_another() -> void:
		_rounds += 1
		if _rounds % (MAX_ROUNDS + 1) == 0:
			_last = false
			_corners = 0
			_search()
			return
		var order := range(_notes.size())
		order.sort_custom(func(a: int, b: int) -> bool:
			return _notes[a]["form"] < _notes[b]["form"] or (_notes[a]["form"] == _notes[b]["form"] and a > b))
		_start_from(order[(_rounds - 1) % order.size()])
		mode = Mode.RETURN
		_goal = _last_at
		_timer = _walk_time(_goal)

	## Va au rocher connu, pas encore lu, qui a le plus l'air d'être la suite.
	func _go_on() -> bool:
		var best := -1
		var best_cost := INF
		for id: int in _known:
			var at: Vector2 = _known[id]["at"]
			var cost := pos.distance_to(at)
			if cost > 2.0 * float(_kind["reach"]) or _spent(id):
				continue
			if _last and _kind["reads"]:
				var off := absf(angle_difference(_last_cap, (at - _last_at).angle()))
				if off > BEHIND and _tries < TRIES_ANY:
					continue
				cost *= 1.0 + off
			if cost < best_cost:
				best_cost = cost
				best = id
		if best < 0:
			return false
		_target = best
		_goal = _known[best]["at"]
		mode = Mode.GO
		_timer = _walk_time(_goal)
		return true

	## Un coin du cercle où l'on n'est pas encore allé (sur la terre de la
	## carte) ; ou le point suivant du tour ; ou une marche de 40 à 90 blocs au
	## hasard. Une fois aidé, tout le monde fouille le nouveau cercle.
	func _search() -> void:
		mode = Mode.SEARCH
		_trail.append(pos)
		var walk: String = "corners" if _guided else _kind["walk"]
		_goal = _zone
		if walk == "ring":
			_goal = _next_on_ring()
		elif walk == "stroll":
			for i in 12:
				var p := pos + Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(40.0, 90.0)
				if p.distance_to(_zone) <= ROAM * _radius and not _sea.call(p):
					_goal = p
					break
		else:
			var best_far := -1.0
			for i in 12:
				var p := _zone + Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _radius * sqrt(_rng.randf())
				if _sea.call(p):
					continue
				var far := INF
				for q in _trail:
					far = minf(far, p.distance_to(q))
				if far > best_far:
					best_far = far
					_goal = p
		_timer = _walk_time(_goal)

	func _next_on_ring() -> Vector2:
		if _ring_side == 0.0:
			_ring_side = 1.0 if _rng.randf() < 0.5 else -1.0
			_ring_angle = (pos - _zone).angle()
		for i in 4 * RING_POINTS:
			var ring := RINGS[(_ring_n / RING_POINTS) % RINGS.size()]
			var p := _zone + Vector2.from_angle(_ring_angle) * _radius * ring
			_ring_angle += _ring_side * TAU / RING_POINTS
			_ring_n += 1
			if not _sea.call(p):
				return p
		return _zone


## Une recherche entière de la pierre `goal` : part de `start`, cercle (zone,
## radius) sur la carte. `help` : coups de pouce (WS.VEIN_PATIENCE) ; le premier
## montre le cercle de la pierre, `stone_zone`, le suivant le resserre. `rivals` :
## centres des autres cercles de la carte. Renvoie
## {"t", "ok" (faux : abandon), "others" (autres pierres trouvées en chemin,
## désormais rallumées dans eyes.lit), "helped" (coups de pouce reçus),
## "first" (premier rocher vu), "gap" (plus long temps sans indice), "reads"
## (ids lus), "lost", "dropped", "swim", "seen_stone", "blank" (part du temps,
## après la première lecture, sans but en vue), "away" (secondes à en chercher
## une autre), "path" (un point par seconde)}.
static func seek(eyes: Eyes, kind: Dictionary, goal: int, start: Vector2, zone: Vector2, radius: float, p_seed: int,
		stone_zone := Vector2.ZERO, help := false, limit := GIVE_UP, rivals := PackedVector2Array()) -> Dictionary:
	var ground := eyes.ground
	var here := {"pos": start}
	var mind := Mind.new(kind, start, zone, radius, ground.is_sea,
		func(id: int) -> bool: return eyes.is_awake(here["pos"], id), p_seed + 2) # Eyes prend p_seed et p_seed + 1
	if kind["knows"]:
		mind.tell(eyes.stone_at(goal))
	var vein := func(id: int) -> Dictionary: return eyes.read(mind.pos, id)
	var out := {"t": limit, "ok": false, "others": [], "helped": 0, "first": -1.0, "gap": 0.0, "swim": 0.0,
		"seen_stone": -1.0, "blank": 0.0, "away": 0.0}
	var noted := {}
	var searched := 0.0 # secondes de recherche depuis le dernier rocher noté
	var mine := true # on cherche cette pierre, pas celle d'un autre cercle traversé
	var path := PackedVector2Array([start])
	var nothing := {"rocks": [], "stones": []}
	var t := 0.0
	var look_in := 0.0
	var last_clue := 0.0
	var clues := 0
	var bias := 0.0
	var side := 1.0
	var stuck := 0.0
	var next_point := 1.0
	var since := 0.0 # secondes depuis la première lecture
	while t < limit:
		# On cherche la pierre du cercle où l'on est (le plus proche centre s'ils se croisent), sinon du dernier.
		var nearest := mind.pos.distance_to(zone)
		if nearest <= radius:
			mine = true
		for other in rivals:
			var d := mind.pos.distance_to(other)
			if d <= radius and d < nearest:
				mine = false
		if mine:
			searched += STEP
		else:
			out["away"] += STEP
		if help and out["helped"] < WS.VEIN_PATIENCE.size() and searched >= WS.VEIN_PATIENCE[out["helped"]]:
			searched = 0.0
			var tight := pow(0.5, out["helped"]) # 1, puis la moitié, autour de la pierre
			out["helped"] += 1
			zone = eyes.stone_at(goal) + (stone_zone - eyes.stone_at(goal)) * tight
			mind.guide(zone, radius * tight)
		var seen := nothing
		look_in -= STEP
		if look_in <= 0.0:
			look_in = LOOK_EVERY
			var turning := mind.mode == Mind.Mode.LOOK
			seen = eyes.look(mind.pos, mind.cap, PI if turning else HALF_VIEW, LOOK_EVERY * (2.0 if turning else 1.0))
			for id in eyes.noted(mind.pos, goal):
				if not noted.has(id):
					noted[id] = true
					searched = 0.0
		here["pos"] = mind.pos
		mind.think(seen, vein, stuck >= 4.0, STEP)
		if stuck >= 4.0:
			stuck = 0.0
		if not mind.reads.is_empty():
			since += STEP
			out["blank"] += STEP * float(mind.mode != Mind.Mode.GO and mind.mode != Mind.Mode.REACH)
		if mind.mode == Mind.Mode.REACH and out["seen_stone"] < 0.0:
			out["seen_stone"] = t
		if mind.clues != clues:
			clues = mind.clues
			out["gap"] = maxf(out["gap"], t - last_clue)
			last_clue = t
			if out["first"] < 0.0 and not mind._known.is_empty():
				out["first"] = t
		if mind.is_moving():
			# Un obstacle se contourne : on tourne du même côté jusqu'à passer.
			var swims := ground.is_sea(mind.pos)
			var d := (SWIM_SPEED if swims else WS.PLAYER_WALK_SPEED) * STEP
			if swims:
				out["swim"] += STEP
			var moved := false
			for i in 8:
				var to := mind.pos + Vector2.from_angle(mind.cap + bias) * d
				if ground.can_step(mind.pos, to):
					mind.pos = to
					moved = true
					break
				if bias == 0.0:
					side = 1.0 if ground.can_step(mind.pos, mind.pos + Vector2.from_angle(mind.cap + 0.8) * d) else -1.0
				bias += side * 0.4
			if not moved or absf(bias) > 3.0:
				side = -side
				bias = 0.0
				stuck += STEP * 4.0
			else:
				bias = move_toward(bias, 0.0, 0.08)
				if absf(bias) > 1.0:
					stuck += STEP
				else:
					stuck = maxf(0.0, stuck - STEP)
		t += STEP
		if t >= next_point:
			next_point += 1.0
			path.append(mind.pos)
		var stone := eyes.found(mind.pos)
		if stone == goal:
			out["ok"] = true
			out["t"] = t
			break
		elif stone >= 0:
			eyes.lit[stone] = true
			out["others"].append(stone)
			if not kind["knows"]:
				mind.resume()
	out["gap"] = maxf(out["gap"], t - last_clue)
	out["blank"] = out["blank"] / since if since > 0.0 else -1.0
	out["reads"] = mind.reads
	out["lost"] = mind.lost
	out["dropped"] = mind.dropped
	out["path"] = path
	return out
