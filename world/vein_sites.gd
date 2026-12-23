class_name VeinSites
extends RefCounted
## Filons des pierres de chemin : les rochers veinés qui percent le sol autour
## de chaque pierre, en rameaux qui se rejoignent vers elle. Chaque rocher porte
## une veine dont les brins se rejoignent du côté de la source : on cherche, on
## lit, on repart. La seed tire la forme de chaque filon (un à trois rameaux de
## deux à quatre rochers, écarts, coudes), la contrée lui donne son caractère
## (STYLES). Le dessin des veines : core/vein_marks.gd.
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
## - "heading" : cap de la source le long de la veine, 0 à WS.VEIN_CAPS - 1 ;
## - "branch" : rameau, 0 au plus à deux ;
## - "shore" : vrai pour un rocher de grève (le bout du rameau de rive) ;
## - "rough" : vrai en pente raide ou au flanc d'un relief (WS.VEIN_CLIMB).

## Aspect d'un rocher : grosse veine ramifiée (on y est presque), quelques
## brins (on approche), deux brins fins (le filon commence).
enum Form { RICH, FORK, THIN }

## Caractère du filon selon la contrée de sa pierre :
## - "gap" : blocs ajoutés à chaque écart ;
## - "turn" : 64es de tour ajoutés à chaque coude ;
## - "height" : blocs de distance que vaut un bloc de haut (rochers perchés) ;
## - "along" : les rameaux longent la rive la plus proche.
const PLAIN_STYLE := {"gap": 0, "turn": 0, "height": 4, "along": false}
const STYLES := {
	Biomes.PLAINS: {"gap": 6, "turn": 0, "height": 4, "along": false}, # on voit loin : plus espacé
	Biomes.FOREST: {"gap": -6, "turn": 2, "height": 4, "along": false}, # serré et sinueux
	Biomes.MARSH: {"gap": -3, "turn": 1, "height": 8, "along": false}, # de butte en butte
	Biomes.MOUNTAINS: {"gap": 0, "turn": 0, "height": 6, "along": false}, # sur les crêtes
	Biomes.BEACH: {"gap": 0, "turn": 0, "height": 3, "along": true}, # le long de la grève
}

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
	var stone := stones[k]
	var h := WorldFeatures.hash2(salt_seed(shape.world_seed), stone.x, stone.z)
	var style: Dictionary = STYLES.get(shape.column(stone.x, stone.z).y, PLAIN_STYLE)
	var count: int = WS.VEIN_BRANCH_ODDS[(h >> 8) % WS.VEIN_BRANCH_ODDS.size()]
	var axis := h % WS.VEIN_CAPS
	var out: Array[Dictionary] = []
	var taken: Array[int] = [] # caps des rameaux déjà tracés
	var welcome := _is_nearest(stones, k, spawn)
	var coast := Vector2i(-1, 0) if welcome else shore(shape, stone, WS.VEIN_SHORE_MIN)
	if welcome:
		axis = heading_of(spawn.x - stone.x, spawn.y - stone.z)
		var far := int(sqrt(float(_dist2(stone, spawn.x, spawn.y))))
		out = _aimed_branch(shape, stones, k, spawn, axis, far - WS.VEIN_WELCOME_GAP, h, style, true)
	elif coast.x >= 0:
		axis = coast.x
		out = _aimed_branch(shape, stones, k, spawn, axis, coast.y - WS.VEIN_SHORE_BACK, h, style, false)
	if not out.is_empty():
		taken.append(axis)
		count = maxi(count, 2)
	elif style["along"]:
		var sea := shore(shape, stone, 0)
		if sea.x >= 0:
			axis = sea.x + WS.VEIN_CAPS / 4
			count = 2 # d'un côté et de l'autre de la grève
	for b in range(taken.size(), count):
		var hb := WorldFeatures.hash2(h, b, 1)
		var cap := axis + b * WS.VEIN_CAPS / count + _spread(hb, WS.VEIN_BRANCH_JITTER)
		var want := WS.VEIN_ROCKS_MIN + (hb >> 8) % (WS.VEIN_ROCKS_MAX - WS.VEIN_ROCKS_MIN + 1)
		var best: Array[Dictionary] = []
		var best_cap := cap
		for turn in WS.VEIN_BRANCH_TRIES:
			var at := cap + turn
			if taken.any(func(c: int) -> bool: return _turn_between(c, at) < WS.VEIN_BRANCH_APART):
				continue
			var branch := _free_branch(shape, stones, k, spawn, at, want, b, hb, style)
			if branch.size() > best.size():
				best = branch
				best_cap = at
			if best.size() == want:
				break
		if not best.is_empty():
			out.append_array(best)
			taken.append(best_cap)
	_bow(out, stone)
	return out


## Couche chaque veine le long de la courbe qui passe par les rochers de son
## rameau : à mi-tour entre l'arrivée et le départ, et au bout du rameau comme si
## la courbe continuait ; jamais au point de tourner le dos à la pierre.
## Jusque-là, "heading" vise le rocher suivant.
static func _bow(list: Array[Dictionary], stone: Vector3i) -> void:
	var caps: Array[int] = []
	for r in list:
		caps.append(r["heading"])
	for i in list.size():
		var r := list[i]
		var bend := 0
		if i + 1 < list.size() and list[i + 1]["branch"] == r["branch"]:
			bend = _turn_to(caps[i], caps[i + 1])
		elif r["rank"] > 0:
			bend = _turn_to(caps[i - 1], caps[i])
		@warning_ignore("integer_division")
		var bowed := posmod(caps[i] + clampi(bend / 2, -WS.VEIN_BOW, WS.VEIN_BOW), WS.VEIN_CAPS)
		@warning_ignore("integer_division")
		if absi(_turn_to(heading_of(stone.x - r["pos"].x, stone.z - r["pos"].z), bowed)) < WS.VEIN_CAPS / 4:
			r["heading"] = bowed


## Rameau libre de `want` rochers, de proche en proche depuis la pierre. Il
## s'arrête où la place manque (la mer, une autre pierre) : jamais de trou.
static func _free_branch(shape: WorldShape, stones: Array[Vector3i], k: int, spawn: Vector2i, cap: int, want: int,
		branch: int, h: int, style: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var from := stones[k]
	var dir := cap
	for i in want:
		var hi := WorldFeatures.hash2(h, i, 2)
		var last := i == want - 1
		var gap := WS.VEIN_NEAR
		if i > 0:
			gap = WS.VEIN_FAR_GAP if last else WS.VEIN_GAP
			var bend := WS.VEIN_FAR_TURN if last else WS.VEIN_TURN
			var turn: int = bend[0] + (hi >> 8) % (bend[1] + 1) + int(style["turn"])
			if (hi >> 16) & 1 == 1:
				turn = -turn
			if absi(dir + turn - cap) > WS.VEIN_LEAN:
				turn = -turn
			dir += turn
		var near := _along(from, dir, gap[0] + hi % (gap[1] + 1) + (int(style["gap"]) if i > 0 else 0))
		var at := _place(shape, stones, k, spawn, near, WS.VEIN_OWN_PERCENT, style)
		if at.y <= 0:
			break
		out.append(_rock(shape, at, from, i, branch, false))
		from = at
	return out


## Rameau qui va vers un but (l'arrivée ou la rive), à `goal` blocs dans le cap
## `cap` : presque droit, un rocher tous les WS.VEIN_AIM_STEP blocs environ.
static func _aimed_branch(shape: WorldShape, stones: Array[Vector3i], k: int, spawn: Vector2i, cap: int, goal: int, h: int,
		style: Dictionary, welcome: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var stone := stones[k]
	var from := stone
	var near := WS.VEIN_NEAR[0] + (h >> 12) % (WS.VEIN_NEAR[1] + 1)
	var steps := maxi(0, (goal - near + WS.VEIN_AIM_STEP / 2) / WS.VEIN_AIM_STEP)
	for i in steps + 1:
		var last := i == steps
		var c := _along(stone, cap, goal if last else near + i * (goal - near) / steps)
		var at: Vector3i
		if last and welcome:
			at = _welcome_place(shape, stones, k, spawn, cap + WS.VEIN_CAPS / 2, style)
		else:
			if not last:
				var side := _spread(WorldFeatures.hash2(h, i, 3), WS.VEIN_SWAY)
				c = _along(Vector3i(c.x, 0, c.y), cap + WS.VEIN_CAPS / 4, side)
			# Vers l'arrivée, il suffit d'être plus près de sa pierre que d'une autre.
			at = _place(shape, stones, k, spawn, c, 100 if welcome else WS.VEIN_OWN_PERCENT, style)
		if at.y > 0:
			out.append(_rock(shape, at, from, out.size(), 0, last and not welcome))
			from = at
	return out


static func _rock(shape: WorldShape, at: Vector3i, from: Vector3i, rank: int, branch: int, on_shore: bool) -> Dictionary:
	return {"pos": at, "rank": rank, "heading": heading_of(from.x - at.x, from.z - at.z), "branch": branch,
		"shore": on_shore, "rough": _is_rough(shape, at)}


## Rive de mer la plus proche de `p` : Vector2i(cap, distance du dernier point
## au sec), ou (-1, 0) s'il n'y en a pas entre `least` et VEIN_SHORE_MAX.
static func shore(shape: WorldShape, p: Vector3i, least: int) -> Vector2i:
	var wide := WS.VEIN_SHORE_STEP * WS.VEIN_SHORE_WET
	var best := Vector2i(-1, WS.VEIN_SHORE_MAX + 1)
	for cap in range(0, WS.VEIN_CAPS, WS.VEIN_SHORE_CAP_STEP):
		var wet := 0
		for r in range(least, best.y + wide, WS.VEIN_SHORE_STEP):
			var c := _along(p, cap, r)
			if not _inside(c.x, c.y):
				break
			wet = wet + 1 if shape.surface_height(c.x, c.y) < WS.SEA_LEVEL - WS.VEIN_SHORE_DEPTH else 0
			if wet == WS.VEIN_SHORE_WET:
				if r - wide < best.y:
					best = Vector2i(cap, r - wide)
				break
	return best if best.x >= 0 else Vector2i(-1, 0)


## Début du filon : le bout de rameau le plus proche de `from`. Le signe de la
## carte l'entoure, et la pierre reste à chercher. Jamais le rocher qui touche
## la pierre, ni un rocher rude, si un autre rameau en offre un meilleur.
## {} si la liste est vide.
static func lead(list: Array[Dictionary], from: Vector2i) -> Dictionary:
	var ends := {} # rameau -> son dernier rocher (la liste va du plus près au plus loin)
	for r in list:
		ends[r["branch"]] = r
	var best := {}
	var best_note := 0
	for b: int in ends:
		var r: Dictionary = ends[b]
		var note := (0 if r["rank"] > 0 else 2) + int(r["rough"])
		if best.is_empty() or note < best_note or (note == best_note
				and _dist2(r["pos"], from.x, from.y) < _dist2(best["pos"], from.x, from.y)):
			best = r
			best_note = note
	return best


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


## Plus petit écart entre deux caps (0 à un demi-tour).
static func _turn_between(a: int, b: int) -> int:
	var d := posmod(a - b, WS.VEIN_CAPS)
	return mini(d, WS.VEIN_CAPS - d)


## De combien tourner, du cap `a` au cap `b` (signé, un demi-tour au plus).
static func _turn_to(a: int, b: int) -> int:
	var d := posmod(b - a, WS.VEIN_CAPS)
	return d - WS.VEIN_CAPS if d * 2 > WS.VEIN_CAPS else d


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
static func _welcome_place(shape: WorldShape, stones: Array[Vector3i], k: int, spawn: Vector2i, cap: int,
		style: Dictionary) -> Vector3i:
	var eye := Vector3(spawn.x + 0.5, shape.surface_height(spawn.x, spawn.y) + WS.PLAYER_EYE_HEIGHT, spawn.y + 0.5)
	var first := Vector3i.ZERO
	for turn in WS.VEIN_WELCOME_TURNS:
		var c := _along(Vector3i(spawn.x, 0, spawn.y), cap + turn, WS.VEIN_WELCOME_GAP)
		var at := _place(shape, stones, k, spawn, c, 100, style)
		if at == Vector3i.ZERO:
			continue
		if HerdSites.sight_clear(shape, eye, Vector3(at.x + 0.5, at.y + WS.VEIN_ROCK_HEIGHT, at.z + 0.5)):
			return at
		if first == Vector3i.ZERO:
			first = at
	return first


## Meilleure place près de la colonne `near` : Vector3i(x, hauteur du sol, z),
## la plus haute et la plus proche, au sec, hors des arbres et de l'arrivée,
## plus près de sa pierre que d'une autre ; bien assise (WS.VEIN_FLAT_SLOPE),
## sinon en pente douce, sinon en pente raide. Vector3i.ZERO s'il n'y en a pas.
static func _place(shape: WorldShape, stones: Array[Vector3i], k: int, spawn: Vector2i, near: Vector2i,
		own_percent: int, style: Dictionary) -> Vector3i:
	var found: Array[Vector4i] = []
	var height: int = style["height"]
	for dz in range(-WS.VEIN_WINDOW, WS.VEIN_WINDOW + 1, WS.VEIN_WINDOW_STEP):
		for dx in range(-WS.VEIN_WINDOW, WS.VEIN_WINDOW + 1, WS.VEIN_WINDOW_STEP):
			var x := near.x + dx
			var z := near.y + dz
			if not _inside(x, z) or maxi(absi(x - spawn.x), absi(z - spawn.y)) < WS.VEIN_SPAWN_CLEARANCE:
				continue
			var ground := shape.surface_height(x, z)
			if ground > WS.SEA_LEVEL:
				var far := roundi(256.0 * sqrt(float(dx * dx + dz * dz)))
				found.append(Vector4i(far - ground * height * 256, x, z, ground))
	found.sort() # note, puis x, puis z : jamais l'ordre de parcours
	var gentle := Vector3i.ZERO
	var steep := Vector3i.ZERO
	for c in found:
		if not _is_own(stones, k, c.y, c.z, own_percent) or not _is_bare(shape, c.y, c.z, c.w):
			continue
		var at := Vector3i(c.y, c.w, c.z)
		var slope := _seat(shape, at)
		if slope <= WS.VEIN_FLAT_SLOPE:
			return at
		if slope <= WS.VEIN_MAX_SLOPE and gentle == Vector3i.ZERO:
			gentle = at
		if steep == Vector3i.ZERO:
			steep = at
	return gentle if gentle != Vector3i.ZERO else steep


static func _is_bare(shape: WorldShape, x: int, z: int, ground: int) -> bool:
	return WorldFeatures.tree_span(shape, x, z, ground) == WorldFeatures.EMPTY_TREE


## Plus grand écart de hauteur sous le rocher (8 directions) ; un arbre qui le
## touche compte comme une pente raide.
static func _seat(shape: WorldShape, at: Vector3i) -> int:
	var worst := 0
	for i in 8:
		var c := _along(at, i * WS.VEIN_CAPS / 8, WS.VEIN_SLOPE_PROBE)
		var ground := shape.surface_height(c.x, c.y)
		worst = maxi(worst, absi(ground - at.y))
		if worst <= WS.VEIN_MAX_SLOPE and not _is_bare(shape, c.x, c.y, ground):
			return WS.VEIN_MAX_SLOPE + 1
	return worst


## Rocher rude : mal assis, ou au flanc d'un relief qu'il faut contourner.
static func _is_rough(shape: WorldShape, at: Vector3i) -> bool:
	if _seat(shape, at) > WS.VEIN_MAX_SLOPE:
		return true
	for i in 8:
		var c := _along(at, i * WS.VEIN_CAPS / 8, WS.VEIN_CLIMB_PROBE)
		if absi(shape.surface_height(c.x, c.y) - at.y) > WS.VEIN_CLIMB:
			return true
	return false
