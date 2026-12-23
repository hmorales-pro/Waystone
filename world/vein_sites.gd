class_name VeinSites
extends RefCounted
## Filons des pierres de chemin : les rochers veinés qui percent le sol autour
## de chaque pierre, en rameaux qui se rejoignent vers elle. Chaque rocher porte
## une veine dont le gros bout regarde la source : on cherche, on lit, on repart.
##
## Logique pure : fonctions statiques de la seed, des positions SAUVEGARDÉES
## des pierres (Vector3i du socle, waystones.json), du point d'arrivée et du
## relief naturel (WorldShape). Ni nœud, ni RNG, ni cache ; sûr depuis
## plusieurs fils. Rien n'est posé dans le monde : ni block_at, ni l'empreinte,
## ni ChunkEdits ne connaissent les rochers, et WORLDGEN_VERSION ne change pas.
##
## Le résultat ne dépend jamais de l'ordre des pierres : tout tirage part de la
## position de la pierre, jamais de son rang. Entiers partout, sauf une racine
## carrée (exacte sur toutes les machines).
##
## Un rocher est un dictionnaire :
## - "pos" : Vector3i(x, hauteur du sol, z), comme le socle d'une pierre ;
## - "rank" : 0 au plus près de la pierre, puis 1, 2… en s'éloignant ;
## - "heading" : cap du gros bout de la veine, 0 à WS.VEIN_CAPS - 1 ;
## - "branch" : rameau, 0 à WS.VEIN_BRANCHES - 1 ;
## - "shore" : vrai pour un rocher de grève (le bout du rameau de rive).

## Aspect d'un rocher : grosse veine ramifiée (on y est presque), deux brins
## qui se rejoignent (on approche), un seul trait (on est loin).
enum Form { RICH, FORK, THIN }

## Les caps sont des vecteurs entiers de longueur 1 << UNIT_SHIFT.
const UNIT_SHIFT := 10

static var _dirs: Array[Vector2i] = _make_dirs()


static func _make_dirs() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in WS.VEIN_CAPS:
		var a := TAU * i / WS.VEIN_CAPS
		out.append(Vector2i(roundi(cos(a) * (1 << UNIT_SHIFT)), roundi(sin(a) * (1 << UNIT_SHIFT))))
	out.make_read_only()
	return out


## Graine des tirages des filons, dérivée de la seed du monde.
static func salt_seed(world_seed: int) -> int:
	return WorldShape.derive_seed(world_seed, WS.VEIN_SALT)


## Cap entier le plus proche de la direction (dx, dz).
static func heading_of(dx: int, dz: int) -> int:
	var best := 0
	var best_dot := _dirs[0].x * dx + _dirs[0].y * dz
	for i in range(1, WS.VEIN_CAPS):
		var dot := _dirs[i].x * dx + _dirs[i].y * dz
		if dot > best_dot:
			best_dot = dot
			best = i
	return best


## Angle (radians, comme Vector2.angle sur le plan x, z) d'un cap entier.
static func heading_angle(heading: int) -> float:
	return TAU * heading / WS.VEIN_CAPS


## Aspect d'un rocher selon son rang.
static func form(rank: int) -> Form:
	return mini(rank, Form.THIN) as Form


## Rochers de toutes les pierres, dans l'ordre de `stones`.
static func all_rocks(shape: WorldShape, stones: Array[Vector3i], spawn: Vector2i) -> Array:
	var out: Array = []
	for k in stones.size():
		out.append(rocks(shape, stones, k, spawn))
	return out


## Rochers du filon de la pierre stones[k]. `stones` : positions de toutes les
## pierres de chemin du monde ; `spawn` : colonne du point d'arrivée.
static func rocks(shape: WorldShape, stones: Array[Vector3i], k: int, spawn: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var stone := stones[k]
	var salt := salt_seed(shape.world_seed)
	var h := WorldFeatures.hash2(salt, stone.x, stone.z)
	var welcome := _is_nearest(stones, k, spawn)
	var coast := Vector2i(-1, 0) if welcome else shore(shape, stone)
	var aimed := welcome or coast.x >= 0
	var axis := h % WS.VEIN_CAPS
	var goal := 0 # distance où s'arrête le rameau qui a un but
	if welcome:
		axis = heading_of(spawn.x - stone.x, spawn.y - stone.z)
		goal = int(sqrt(float(_dist2(stone, spawn.x, spawn.y)))) - WS.VEIN_WELCOME_GAP
	elif aimed:
		axis = coast.x
		goal = coast.y - WS.VEIN_SHORE_BACK
	for b in WS.VEIN_BRANCHES:
		var hb := WorldFeatures.hash2(salt, h, b)
		var straight := aimed and b == 0
		var cap := axis + b * WS.VEIN_CAPS / WS.VEIN_BRANCHES
		if not straight:
			cap += _spread(hb, WS.VEIN_BRANCH_JITTER)
		var from := stone
		var i := 0
		var last := false
		while not last:
			var r := _radius(i)
			var turn := WorldFeatures.hash2(salt, hb, i)
			var c: Vector2i
			if straight:
				last = r + WS.VEIN_MERGE > goal
				c = _along(stone, cap, goal if last else r)
				if not last:
					c = _along(Vector3i(c.x, 0, c.y), cap + WS.VEIN_CAPS / 4, _spread(turn, WS.VEIN_SWAY))
			else:
				last = i == WS.VEIN_RADII.size() - 1
				cap += _spread(turn, WS.VEIN_TURN)
				c = _along(stone, cap, r)
			var at: Vector3i
			if last and straight and welcome:
				at = _welcome_place(shape, stones, k, spawn, cap + WS.VEIN_CAPS / 2)
			else:
				# Vers l'arrivée, il suffit d'être plus près de sa pierre que d'une autre.
				at = _place(shape, stones, k, spawn, c, 100 if straight and welcome else WS.VEIN_OWN_PERCENT)
			if at.y > 0:
				out.append({"pos": at, "rank": i, "heading": heading_of(from.x - at.x, from.z - at.z), "branch": b,
					"shore": last and straight and not welcome})
				from = at
			i += 1
	return out


## Distance à la pierre du rocher de rang i (avant d'en chercher la place).
static func _radius(i: int) -> int:
	var n := WS.VEIN_RADII.size()
	return WS.VEIN_RADII[i] if i < n else WS.VEIN_RADII[n - 1] + (i - n + 1) * WS.VEIN_STEP


## Rive de mer la plus proche de `p` : Vector2i(cap, distance du dernier point
## au sec), ou (-1, 0) s'il n'y en a pas entre VEIN_SHORE_MIN et VEIN_SHORE_MAX.
static func shore(shape: WorldShape, p: Vector3i) -> Vector2i:
	var wide := WS.VEIN_SHORE_STEP * WS.VEIN_SHORE_WET
	var best := Vector2i(-1, WS.VEIN_SHORE_MAX + 1)
	for cap in range(0, WS.VEIN_CAPS, WS.VEIN_SHORE_CAP_STEP):
		var wet := 0
		for r in range(WS.VEIN_SHORE_MIN, best.y + wide, WS.VEIN_SHORE_STEP):
			var c := _along(p, cap, r)
			if not _inside(c.x, c.y):
				break
			wet = wet + 1 if shape.surface_height(c.x, c.y) < WS.SEA_LEVEL - WS.VEIN_SHORE_DEPTH else 0
			if wet == WS.VEIN_SHORE_WET:
				if r - wide < best.y:
					best = Vector2i(cap, r - wide)
				break
	return best if best.x >= 0 else Vector2i(-1, 0)


## Début du filon : le bout de rameau le plus proche de `from`, parmi ceux d'un
## seul trait (sinon, parmi les plus éloignés de la pierre) : le cercle de la
## carte l'entoure, et la pierre reste à chercher. Un rameau troué (la mer, le
## plus souvent) n'ouvre un filon que s'il n'y en a pas d'entier. {} si la liste
## est vide.
static func lead(list: Array[Dictionary], from: Vector2i) -> Dictionary:
	var ends := {} # rameau -> son dernier rocher (la liste va du plus près au plus loin)
	var top := 0
	for r in list:
		ends[r["branch"]] = r
		top = maxi(top, r["rank"])
	var best := {}
	var best_whole := false
	for b in WS.VEIN_BRANCHES:
		var r: Dictionary = ends.get(b, {})
		if r.is_empty() or r["rank"] < mini(top, Form.THIN):
			continue
		var whole := is_whole(list, b)
		if best.is_empty() or (whole and not best_whole) or (whole == best_whole
				and _dist2(r["pos"], from.x, from.y) < _dist2(best["pos"], from.x, from.y)):
			best = r
			best_whole = whole
	return best


## Vrai si aucun rocher ne manque dans le rameau `branch`, de la pierre à son bout.
static func is_whole(list: Array[Dictionary], branch: int) -> bool:
	var next := 0
	for r in list:
		if r["branch"] == branch:
			if r["rank"] != next:
				return false
			next += 1
	return true


## Vrai si aucune pierre n'est plus proche du point d'arrivée que stones[k].
static func _is_nearest(stones: Array[Vector3i], k: int, spawn: Vector2i) -> bool:
	var own := _dist2(stones[k], spawn.x, spawn.y)
	for s in stones:
		if _dist2(s, spawn.x, spawn.y) < own:
			return false
	return true


## Écart entre -`most` et +`most`, tiré de `h`.
static func _spread(h: int, most: int) -> int:
	return h % (2 * most + 1) - most


## Colonne à `r` blocs de `p` dans le cap `cap` (ramené dans un tour).
static func _along(p: Vector3i, cap: int, r: int) -> Vector2i:
	var d := _dirs[posmod(cap, WS.VEIN_CAPS)]
	return Vector2i(p.x + ((d.x * r) >> UNIT_SHIFT), p.z + ((d.y * r) >> UNIT_SHIFT))


static func _dist2(p: Vector3i, x: int, z: int) -> int:
	return (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z)


static func _inside(x: int, z: int) -> bool:
	return mini(x, z) >= WS.VEIN_BORDER and maxi(x, z) < WS.WORLD_SIZE - WS.VEIN_BORDER


## Vrai si (x, z) est plus près de stones[k] que de toute autre pierre, avec
## une marge (`percent` : 100 sans marge).
static func _is_own(stones: Array[Vector3i], k: int, x: int, z: int, percent: int) -> bool:
	var own := _dist2(stones[k], x, z) * percent * percent
	for j in stones.size():
		if j != k and _dist2(stones[j], x, z) * 100 * 100 <= own:
			return false
	return true


## Dernier rocher du rameau de l'arrivée : à VEIN_WELCOME_GAP blocs d'elle, en
## vue directe si une des places essayées l'est, sinon la première. `cap` : de
## l'arrivée vers la pierre.
static func _welcome_place(shape: WorldShape, stones: Array[Vector3i], k: int, spawn: Vector2i, cap: int) -> Vector3i:
	var eye := Vector3(spawn.x + 0.5, shape.surface_height(spawn.x, spawn.y) + WS.PLAYER_EYE_HEIGHT, spawn.y + 0.5)
	var first := Vector3i.ZERO
	for turn in WS.VEIN_WELCOME_TURNS:
		var c := _along(Vector3i(spawn.x, 0, spawn.y), cap + turn, WS.VEIN_WELCOME_GAP)
		var at := _place(shape, stones, k, spawn, c, 100)
		if at == Vector3i.ZERO:
			continue
		if HerdSites.sight_clear(shape, eye, Vector3(at.x + 0.5, at.y + WS.VEIN_ROCK_HEIGHT, at.z + 0.5)):
			return at
		if first == Vector3i.ZERO:
			first = at
	return first


## Meilleure place près de la colonne `near` : Vector3i(x, hauteur du sol, z), la plus
## haute et la plus proche, au sec, hors des arbres et de l'arrivée, plus près
## de sa pierre que d'une autre, en pente douce (sinon la première en pente
## raide). Vector3i.ZERO s'il n'y en a pas.
static func _place(shape: WorldShape, stones: Array[Vector3i], k: int, spawn: Vector2i, near: Vector2i,
		own_percent: int) -> Vector3i:
	var found: Array[Vector4i] = []
	for dz in range(-WS.VEIN_WINDOW, WS.VEIN_WINDOW + 1, WS.VEIN_WINDOW_STEP):
		for dx in range(-WS.VEIN_WINDOW, WS.VEIN_WINDOW + 1, WS.VEIN_WINDOW_STEP):
			var x := near.x + dx
			var z := near.y + dz
			if not _inside(x, z) or maxi(absi(x - spawn.x), absi(z - spawn.y)) < WS.VEIN_SPAWN_CLEARANCE:
				continue
			var ground := shape.surface_height(x, z)
			if ground > WS.SEA_LEVEL:
				var far := roundi(256.0 * sqrt(float(dx * dx + dz * dz)))
				found.append(Vector4i(far - ground * WS.VEIN_HEIGHT_WEIGHT * 256, x, z, ground))
	found.sort() # note, puis x, puis z : jamais l'ordre de parcours
	var steep := Vector3i.ZERO
	for c in found:
		if _is_own(stones, k, c.y, c.z, own_percent) and WorldFeatures.tree_span(shape, c.y, c.z, c.w) == WorldFeatures.EMPTY_TREE:
			var at := Vector3i(c.y, c.w, c.z)
			if _is_gentle(shape, at):
				return at
			if steep == Vector3i.ZERO:
				steep = at
	return steep


static func _is_gentle(shape: WorldShape, at: Vector3i) -> bool:
	var d := WS.VEIN_SLOPE_PROBE
	for o: Vector2i in [Vector2i(d, 0), Vector2i(-d, 0), Vector2i(0, d), Vector2i(0, -d)]:
		if absi(shape.surface_height(at.x + o.x, at.z + o.y) - at.y) > WS.VEIN_MAX_SLOPE:
			return false
	return true
