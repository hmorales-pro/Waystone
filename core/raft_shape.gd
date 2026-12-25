class_name RaftShape
extends RefCounted
## Forme d'un radeau : ce que ses blocs permettent (où bâtir, où se tient le
## barreur, où l'on tient debout, par où il passe). Logique pure, sans nœud ni
## monde, la même chez le serveur et chez les joueurs. Une forme ne change pas :
## un bloc de plus ou de moins en donne une nouvelle (RaftShape.of).
##
## Repères : une case (x, y, z) occupe un cube d'un bloc. L'origine du radeau
## est au milieu du pont d'origine (OFFSET), au niveau du dessous des planches ;
## elle ne bouge jamais, quelle que soit la forme. Avant = -z.
##
## Eau et passage : le radeau flotte 0,35 bloc sous l'eau, une case de rang k
## touche donc les niveaux 63 + k et 64 + k du monde. Une colonne se résume à un
## masque : bit 0 « de l'eau au niveau 63 », bit i « rien de plein au niveau
## 63 + i ». Sous un pont, tout est demandé jusqu'à son plus haut bloc ; une
## colonne en surplomb ne demande que ses propres niveaux.

## Décalage des cases vers le repère du radeau.
const OFFSET := Vector3(-WS.RAFT_WIDTH / 2.0, 0.0, -WS.RAFT_LENGTH / 2.0)
## Points d'une case par côté (WS.RAFT_FOOTPRINT_STEP).
const STEPS := roundi(1.0 / WS.RAFT_FOOTPRINT_STEP)
## Refus dit à qui n'est pas de l'équipage (deux fois le nom du propriétaire), par
## le serveur comme par l'écran de celui qui clique.
const DECK_ONLY := "le pont se prolonge avec des planches ; le reste se pose dessus"
const NOT_CREW := "tu peux monter sur celui de %s, mais seuls %s et les invités de ses bases y bâtissent"
const SIDES: Array[Vector3i] = [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]

## Cases occupées : Vector3i -> id de bloc, tel que gardé (inconnus compris).
var cells := {}
## Vrai si les cases sont exactement celles du pont d'origine.
var is_default := false
## Vector2i(x, z) -> masque des niveaux du monde que la colonne demande.
var needs := {}
## Tout ce qu'une colonne ou une autre demande.
var all_needs := 0
## Points du contour (repère du radeau, x et z), rangés par ce qu'ils demandent
## (masque -> PackedVector2Array) : ce qui doit passer pour que le radeau avance.
var rim := {}
## Tous les points sous le radeau, pour le poser : de même, puis un à un avec ce que
## chacun demande. Lus à la première question : un bloc de plus n'en a pas besoin.
var grid: Dictionary:
	get:
		_read_grid()
		return grid
var points: PackedVector2Array:
	get:
		_read_grid()
		return points
var point_needs: PackedInt32Array:
	get:
		_read_grid()
		return point_needs
## Large de la coque, WS.RAFT_OPEN_MARGIN plus loin qu'elle : son tour, un point par
## bloc, et toute son étendue. Voir VehicleManager._can_move.
var outline := PackedVector2Array()
var area: PackedVector2Array:
	get:
		if area.is_empty():
			area = _around(WS.RAFT_FOOTPRINT_STEP, true)
		return area
## Boîte de la coque vue de dessus, et distance du centre à son point le plus loin.
var hull := Rect2()
var radius := 0.0
## Boîte du pont seul, au ras de l'eau (l'écume, l'ombre), et ses cases : un masque par
## rang de la grille, bit i pour la colonne WS.RAFT_GRID_MIN.x + i.
var deck := Rect2()
var deck_rows: PackedInt32Array:
	get:
		if deck_rows.is_empty():
			deck_rows.resize(WS.RAFT_GRID_MAX.z - WS.RAFT_GRID_MIN.z + 1)
			for c: Vector3i in cells:
				if c.y == 0 and in_grid(c):
					deck_rows[c.z - WS.RAFT_GRID_MIN.z] |= 1 << (c.x - WS.RAFT_GRID_MIN.x)
		return deck_rows
## Cases des blocs qui éclairent (BlockLights).
var lights: Array[Vector3i] = []
## Voiles dressées à bord (réglage « sail » des blocs), et leurs cases.
var sails := 0
var sail_cells: Array[Vector3i] = []
## Dessus de ce qui bouche la vue du barreur, devant lui (mât et toile à part), dans le
## repère du radeau : la caméra de barre passe au-dessus (CameraRig.helm_rise).
var house_top := WS.RAFT_DECK_HEIGHT
## Case de pont où se tient le barreur, et sa place (pieds).
var seat_cell := Vector3i.ZERO
var seat := Vector3.ZERO

var _grid_known := false
var _tops := {} # Vector2i -> PackedFloat32Array : dessus des blocs où l'on peut se tenir
static var _original: RaftShape


## Forme des cases `blocks` (Vector3i -> id).
static func of(blocks: Dictionary) -> RaftShape:
	var s := RaftShape.new()
	s.cells = blocks.duplicate()
	s._read_columns()
	s._read_rim()
	s.outline = s._around(1.0, false)
	s.seat_cell = seat_cell_in(s.cells)
	s.seat = Vector3(s.seat_cell.x + 0.5 + OFFSET.x, WS.RAFT_DECK_HEIGHT, s.seat_cell.z + 1.0 + OFFSET.z - WS.RAFT_SEAT_EDGE)
	s.house_top = s._house_top()
	return s


## Celle du pont d'origine, partagée par tous les radeaux qui n'ont pas grandi.
static func original() -> RaftShape:
	if _original == null:
		var blocks := {}
		for x in WS.RAFT_WIDTH:
			for z in WS.RAFT_LENGTH:
				blocks[Vector3i(x, 0, z)] = Blocks.PLANKS
		_original = of(blocks)
	return _original


## Vrai pour une des douze planches d'origine : elles ne se défont pas.
static func is_original_cell(cell: Vector3i) -> bool:
	return cell.y == 0 and cell.x >= 0 and cell.x < WS.RAFT_WIDTH and cell.z >= 0 and cell.z < WS.RAFT_LENGTH


static func in_grid(cell: Vector3i) -> bool:
	return cell.clamp(WS.RAFT_GRID_MIN, WS.RAFT_GRID_MAX) == cell


func _read_columns() -> void:
	is_default = cells.size() == WS.RAFT_WIDTH * WS.RAFT_LENGTH and cells.keys().all(is_original_cell)
	var ranks := {} # Vector2i -> rangs occupés, un bit chacun
	var lo := Vector2(INF, INF)
	var hi := -lo
	var deck_lo := lo
	var deck_hi := hi
	for c: Vector3i in cells:
		var col := Vector2i(c.x, c.z)
		ranks[col] = int(ranks.get(col, 0)) | _ranks_of(c, cells[c])
		if not Blocks.light_of(cells[c]).is_empty():
			lights.append(c)
		if Blocks.sails_of(cells[c]) > 0:
			sails += Blocks.sails_of(cells[c])
			sail_cells.append(c)
		if Blocks.is_solid(Blocks.shown(cells[c])) and not Blocks.is_solid(Blocks.shown(cells.get(c + Vector3i.UP, Blocks.AIR))):
			var tops: PackedFloat32Array = _tops.get(col, PackedFloat32Array())
			tops.append(c.y + 1.0)
			_tops[col] = tops
	for col: Vector2i in ranks:
		var bits: int = ranks[col]
		var need := _need_of(bits)
		needs[col] = need
		all_needs |= need
		var a := Vector2(col) + Vector2(OFFSET.x, OFFSET.z)
		lo = lo.min(a)
		hi = hi.max(a + Vector2.ONE)
		if bits & 1 != 0:
			deck_lo = deck_lo.min(a)
			deck_hi = deck_hi.max(a + Vector2.ONE)
		radius = maxf(radius, maxf(a.abs().x, absf(a.x + 1.0)) ** 2 + maxf(a.abs().y, absf(a.y + 1.0)) ** 2)
	radius = sqrt(radius)
	if not cells.is_empty():
		hull = Rect2(lo, hi - lo)
		deck = Rect2(deck_lo, deck_hi - deck_lo) if deck_hi.x > deck_lo.x else hull


func _house_top() -> float:
	var top := WS.RAFT_DECK_HEIGHT
	for c: Vector3i in cells:
		if c.z < seat_cell.z and absi(c.x - seat_cell.x) <= WS.RAFT_VIEW_HALF and Blocks.sails_of(cells[c]) == 0 \
				and Blocks.is_solid(Blocks.shown(cells[c])):
			top = maxf(top, c.y + 1.0)
	return top


## Ce que demande une colonne dont les rangs occupés sont `bits` : les niveaux du
## plus bas à celui au-dessus du plus haut, un masque plein moins ce qui est sous
## le surplomb.
static func _need_of(bits: int) -> int:
	var top := 0
	while bits >> (top + 1) != 0:
		top += 1
	var low := 0
	while bits & (1 << low) == 0:
		low += 1
	return (1 << (top + 2)) - (1 << low)


## Rangs que prend le bloc `id` en `cell`, un bit chacun : le sien, et ceux du mât
## au-dessus d'une voile (dans la grille), pour qu'il ne passe pas dans la roche.
static func _ranks_of(cell: Vector3i, id: int) -> int:
	var top := mini(cell.y + Blocks.clear_above(id), WS.RAFT_GRID_MAX.y)
	return (1 << (top + 1)) - (1 << cell.y)


## Ce que demanderait la colonne de `cell` avec le bloc `id` dans cette case.
func need_with(cell: Vector3i, id := Blocks.PLANKS) -> int:
	var bits := _ranks_of(cell, id)
	for y in range(WS.RAFT_GRID_MIN.y, WS.RAFT_GRID_MAX.y + 1):
		var c := Vector3i(cell.x, y, cell.z)
		if cells.has(c):
			bits |= _ranks_of(c, cells[c])
	return _need_of(bits)


func _read_grid() -> void:
	if _grid_known:
		return
	_grid_known = true
	var all := {}
	for col: Vector2i in needs:
		var need: int = needs[col]
		var at := col * STEPS
		for i in STEPS + 1:
			for j in STEPS + 1:
				var p := at + Vector2i(i, j)
				all[p] = int(all.get(p, 0)) | need
	var keys := all.keys()
	keys.sort()
	var at := PackedVector2Array()
	var asked := PackedInt32Array()
	for p: Vector2i in keys:
		at.append(point(p))
		asked.append(all[p])
	points = at
	point_needs = asked
	grid = _by_need(all)


func _read_rim() -> void:
	var edge := {}
	for col: Vector2i in needs:
		var need: int = needs[col]
		var at := col * STEPS
		# Bords qui donnent sur une case vide, ou sur une colonne moins exigeante
		# (une cabane au milieu d'un pont plat).
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var more: int = need & ~int(needs.get(col + d, 0))
			if more == 0:
				continue
			for i in STEPS + 1:
				var p := at + (Vector2i(STEPS if d.x > 0 else 0, i) if d.x != 0 else Vector2i(i, STEPS if d.y > 0 else 0))
				edge[p] = int(edge.get(p, 0)) | more
	rim = _by_need(edge)


## Points tous les `step` blocs de la boîte de la coque agrandie de
## WS.RAFT_OPEN_MARGIN de chaque côté : son tour, ou tout le dedans aussi.
func _around(step: float, filled: bool) -> PackedVector2Array:
	var box := hull.grow(WS.RAFT_OPEN_MARGIN)
	var n := Vector2i((box.size / step).round())
	var out := PackedVector2Array()
	for i in n.x + 1:
		for j in n.y + 1:
			if filled or i == 0 or j == 0 or i == n.x or j == n.y:
				out.append(box.position + Vector2(i, j) * step)
	return out


## Point (repère du radeau) numéro `p` de la grille au pas de WS.RAFT_FOOTPRINT_STEP.
static func point(p: Vector2i) -> Vector2:
	return Vector2(p) * WS.RAFT_FOOTPRINT_STEP + Vector2(OFFSET.x, OFFSET.z)


static func _by_need(from: Dictionary) -> Dictionary:
	var out := {}
	for p: Vector2i in from:
		var need: int = from[p]
		var at: PackedVector2Array = out.get(need, PackedVector2Array())
		at.append(point(p))
		out[need] = at
	return out


## Nombre de points d'un rangement par demande (grid, rim).
static func count(by_need: Dictionary) -> int:
	var n := 0
	for need: int in by_need:
		n += by_need[need].size()
	return n


# --- Le barreur, ceux qui sont à bord ------------------------------------------------

## Case de pont du barreur : dans l'axe, la plus à l'arrière qui tient sans trou
## au pont d'origine et a WS.RAFT_SEAT_CLEARANCE cases libres au-dessus d'elle.
static func seat_cell_in(blocks: Dictionary) -> Vector3i:
	var free: Variant = _free_seat_in(blocks)
	return free if free != null else Vector3i(WS.RAFT_SEAT_COLUMN, 0, WS.RAFT_LENGTH - 1)


## La même, ou null si tout est bâti dans l'axe : plus personne ne peut barrer.
static func _free_seat_in(blocks: Dictionary) -> Variant:
	var rear := WS.RAFT_LENGTH - 1
	while blocks.has(Vector3i(WS.RAFT_SEAT_COLUMN, 0, rear + 1)):
		rear += 1
	for z in range(rear, -1, -1):
		var free := true
		for i in WS.RAFT_SEAT_CLEARANCE:
			free = free and not blocks.has(Vector3i(WS.RAFT_SEAT_COLUMN, 1 + i, z))
		if free:
			return Vector3i(WS.RAFT_SEAT_COLUMN, 0, z)
	return null


## Vrai si la case doit rester libre : le barreur s'y tient.
func is_seat_room(cell: Vector3i) -> bool:
	return cell.x == seat_cell.x and cell.z == seat_cell.z and cell.y > 0 and cell.y <= WS.RAFT_SEAT_CLEARANCE


## Hauteur du bloc du radeau qui porte des pieds en `local` (repère du radeau),
## au plus `above` au-dessus de lui et à PLAYER_RADIUS du bord ; NAN : aucun.
func support_under(local: Vector3, above := WS.RAFT_DECK_TOLERANCE) -> float:
	if not local.is_finite():
		return NAN
	var best := NAN
	for col in _columns_under(local):
		for top: float in _tops.get(col, PackedFloat32Array()):
			var over := local.y - top
			if over >= -WS.RAFT_DECK_TOLERANCE and over <= above and (is_nan(best) or top > best):
				best = top
	return best


## Amorti (0 à 1, Blocks.cushion_of) du sol de hauteur `top` sous ces pieds : le
## plus doux des blocs qui les portent.
func cushion_under(local: Vector3, top: float) -> float:
	var best := 0.0
	for col in _columns_under(local):
		if _tops.get(col, PackedFloat32Array()).has(top):
			best = maxf(best, Blocks.cushion_of(Blocks.shown(cells[Vector3i(col.x, roundi(top) - 1, col.y)])))
	return best


## Colonnes dont le bord est à PLAYER_RADIUS ou moins de ces pieds.
static func _columns_under(local: Vector3) -> Array[Vector2i]:
	var x := local.x - OFFSET.x
	var z := local.z - OFFSET.z
	var out: Array[Vector2i] = []
	for i in range(ceili(x - WS.PLAYER_RADIUS) - 1, floori(x + WS.PLAYER_RADIUS) + 1):
		for j in range(ceili(z - WS.PLAYER_RADIUS) - 1, floori(z + WS.PLAYER_RADIUS) + 1):
			out.append(Vector2i(i, j))
	return out


## Vrai si ces pieds tiennent sur le radeau.
func stands(local: Vector3) -> bool:
	return not is_nan(support_under(local))


## Vrai si l'on est à bord : debout, ou en l'air le temps d'un saut.
func is_aboard(local: Vector3) -> bool:
	return not is_nan(support_under(local, WS.RAFT_ABOARD_HEIGHT))


## Vrai si l'un de ses blocs est quelque part sous ces pieds : qui descend d'un toit est
## encore du voyage (Player.raft_under, GameServer.raft_position_valid).
func is_above(local: Vector3) -> bool:
	return not is_nan(support_under(local, INF))


## Vrai si un des blocs `ids` est à `reach` cases ou moins (Tchebychev) de celle où
## sont les yeux `eye`, dans le repère du radeau : un établi, un feu.
func has_block_near(eye: Vector3, reach: int, ids: Array[int]) -> bool:
	if not eye.is_finite() or Vector2(eye.x, eye.z).length() > radius + (reach + 1) * 2.0:
		return false
	var at := Vector3i((eye - OFFSET).floor())
	for c: Vector3i in cells:
		var d := (c - at).abs()
		if maxi(d.x, maxi(d.y, d.z)) <= reach and ids.has(cells[c]):
			return true
	return false


## Vrai si un corps debout tient, pieds en `local` : sur un bloc, et dans aucun.
func has_room(local: Vector3) -> bool:
	return stands(local) and not hits_body(local, WS.PLAYER_RADIUS)


## Vrai si un des blocs entre dans un corps debout, pieds en `local`, large de `around`
## de chaque côté.
func hits_body(local: Vector3, around: float) -> bool:
	var a := Vector3i((local - OFFSET + Vector3(-around, WS.RAFT_DECK_TOLERANCE, -around)).floor())
	var b := Vector3i((local - OFFSET + Vector3(around, WS.PLAYER_HEIGHT, around)).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				if cells.has(Vector3i(x, y, z)):
					return true
	return false


## Place où un corps tient debout la plus proche de la case `near` (pieds, repère du
## radeau, au milieu d'une case) : plutôt à son niveau, et pas celle du barreur s'il
## en reste une autre. null : plus aucune.
func place_near(near: Vector3i) -> Variant:
	var best: Variant = null
	var best_d := INF
	var cols := _tops.keys()
	cols.sort()
	for col: Vector2i in cols:
		for top: float in _tops[col]:
			var feet := Vector3(col.x + 0.5, top, col.y + 0.5) + Vector3(OFFSET.x, 0.0, OFFSET.z)
			var d := Vector3(col.x - near.x, (top - near.y) * 2.0, col.y - near.z).length()
			if col == Vector2i(seat_cell.x, seat_cell.z):
				d += WS.RAFT_SEAT_AVOID
			if d < best_d and has_room(feet):
				best = feet
				best_d = d
	return best


## Où remettre à bord quelqu'un qui était en `local` : là s'il y tient encore
## (reposé s'il sautait), sinon au plus près. null : plus de place.
func place_at(local: Vector3) -> Variant:
	var top := support_under(local, WS.RAFT_ABOARD_HEIGHT)
	var feet := Vector3(local.x, top, local.z)
	return feet if not is_nan(top) and has_room(feet) else place_near(Vector3i((local - OFFSET).floor()))


## Où l'on se réveille à bord : la place la plus proche de sa couchette (réglage
## « home ») : `bed`, celle qu'on a choisie ; si elle n'y est plus, une autre. null :
## pas de couchette, ou plus de place.
func home_place(bed: Variant = null) -> Variant:
	if bed is Vector3i and cells.has(bed) and Blocks.is_home(cells[bed]):
		return place_near(bed)
	var beds: Array = cells.keys().filter(func(c: Vector3i) -> bool: return Blocks.is_home(cells[c]))
	beds.sort()
	return place_near(beds[0]) if not beds.is_empty() else null


## Milieu du lit `cell` (réglage « home »), là où l'on y est couché.
static func lying_in(cell: Vector3i) -> Vector3:
	return Vector3(cell) + Vector3(0.5, 1.0, 0.5) + OFFSET


## Le lit où l'on est couché quand on est en `local` (sa case), ou null.
func bed_under(local: Vector3) -> Variant:
	var cell := Vector3i((local - OFFSET + Vector3.DOWN * 0.5).floor())
	return cell if cells.has(cell) and Blocks.is_home(cells[cell]) and local.distance_to(lying_in(cell)) <= WS.BED_REACH else null


# --- Bâtir (règles de forme ; droits, inventaire et eau : le serveur) ------------------

## Vrai si la case `cell`, vide, au ras de l'eau, touche le pont par un côté.
func prolongs_deck(cell: Vector3i) -> bool:
	return cell.y == 0 and not cells.has(cell) and SIDES.any(func(d: Vector3i) -> bool: return d.y == 0 and cells.has(cell + d))


## Pourquoi le bloc `id` ne peut pas se poser en `cell`, "" s'il le peut. `helm_held` :
## quelqu'un tient la barre, sa place ne bouge pas.
func place_refusal(cell: Vector3i, helm_held := false, id := Blocks.PLANKS) -> String:
	if not in_grid(cell):
		return "le radeau ne va pas plus loin de ce côté"
	if cells.has(cell):
		return "il y a déjà un bloc ici"
	if cells.size() >= WS.RAFT_MAX_BLOCKS:
		return "le radeau est complet (%d blocs)" % WS.RAFT_MAX_BLOCKS
	if is_seat_room(cell):
		return "c'est la place de la barre"
	# Au ras de l'eau, un pont se prolonge bord à bord ; plus haut, toute face tient.
	if not SIDES.any(func(d: Vector3i) -> bool: return cells.has(cell + d) and (cell.y > 0 or d.y == 0)):
		return "il faut toucher un bloc du radeau"
	if is_mast_room(cell):
		return "il y a une voile ici"
	if cell.y == 0 and not Blocks.is_deck(id):
		return DECK_ONLY
	for i in range(1, Blocks.clear_above(id) + 1):
		if cells.has(cell + Vector3i.UP * i):
			return "il faut %d cases libres au-dessus (%s)" % [Blocks.clear_above(id), Blocks.get_display_name(id)]
	if helm_held:
		var after := cells.duplicate()
		after[cell] = Blocks.PLANKS
		if seat_cell_in(after) != seat_cell:
			return "la barre est tenue"
	return ""


## Vrai si la case doit rester libre : le mât et la toile d'une voile, plus bas dans
## la même colonne, y montent.
func is_mast_room(cell: Vector3i) -> bool:
	return sail_cells.any(func(c: Vector3i) -> bool:
		return c.x == cell.x and c.z == cell.z and cell.y > c.y and cell.y <= c.y + Blocks.clear_above(cells[c]))


## Pourquoi le bloc `cell` ne peut pas se prendre, "" s'il le peut.
func break_refusal(cell: Vector3i, helm_held := false) -> String:
	if not cells.has(cell):
		return "il n'y a pas de bloc ici"
	if is_original_cell(cell):
		return "le pont d'origine ne se défait pas"
	var after := cells.duplicate()
	after.erase(cell)
	if not holds_together(after):
		return "d'autres blocs tiennent à celui-ci"
	if helm_held and seat_cell_in(after) != seat_cell:
		return "la barre est tenue"
	# Le pont recule avec cette planche : la barre n'aurait plus où aller.
	if _free_seat_in(after) == null and _free_seat_in(cells) != null:
		return "c'est la dernière place pour la barre"
	return ""


## Vrai si tout tient, de face en face, au pont d'origine.
static func holds_together(blocks: Dictionary) -> bool:
	var todo: Array[Vector3i] = []
	for c: Vector3i in blocks:
		if is_original_cell(c):
			todo.append(c)
	var seen := {}
	for c in todo:
		seen[c] = true
	while not todo.is_empty():
		var c: Vector3i = todo.pop_back()
		for d in SIDES:
			var n := c + d
			if blocks.has(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen.size() == blocks.size()


# --- Naviguer ------------------------------------------------------------------------

## Repère du radeau vers le monde, vu de dessus (x et z).
static func plan_at(pos: Vector3, yaw: float) -> Transform2D:
	var c := cos(yaw)
	var s := sin(yaw)
	return Transform2D(Vector2(c, -s), Vector2(s, c), Vector2(pos.x, pos.z))


## Vitesse de rotation (rad/s) : un grand radeau tourne moins vite, au plus
## deux fois moins que celui d'origine.
func turn_speed() -> float:
	return WS.RAFT_TURN_SPEED * clampf(WS.RAFT_TURN_RADIUS / radius, WS.RAFT_TURN_MIN, 1.0)


## Place libre (blocs) entre deux coques, vues de dessus : la plus grande de
## celles que montrent les quatre axes des deux boîtes ; négative : elles se
## chevauchent.
static func hull_gap(a: Rect2, at_a: Transform2D, b: Rect2, at_b: Transform2D) -> float:
	var between := at_b * b.get_center() - at_a * a.get_center()
	var gap := -INF
	for axis: Vector2 in [at_a.x, at_a.y, at_b.x, at_b.y]:
		gap = maxf(gap, absf(between.dot(axis)) - _reach(a, at_a, axis) - _reach(b, at_b, axis))
	return gap


## Demi-largeur de la boîte `r` le long de `axis`.
static func _reach(r: Rect2, at: Transform2D, axis: Vector2) -> float:
	return (absf(at.x.dot(axis)) * r.size.x + absf(at.y.dot(axis)) * r.size.y) * 0.5
