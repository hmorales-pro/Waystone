class_name Felling
extends RefCounted
## Un arbre qu'on coupe. Règle pure (seed, coordonnées, modifications), la même chez
## le serveur, qui décide, et chez les joueurs, qui la montrent.
##
## Un coup sur le tronc donne un rondin. Celui qui part est toujours le plus haut
## encore là : il est caché dans la couronne, le tronc reste plein à hauteur
## d'homme, et l'état de l'arbre se lit dans la grille seule (rien de plus à
## garder ni à envoyer). Quand il ne reste que le rondin du pied, l'arbre tombe :
## ses feuilles d'origine s'en vont d'un coup, la souche reste.
##
## Un arbre qui porte quelque chose ne tombe pas : il se taille bloc par bloc. C'est un
## bloc posé contre son tronc au-dessus du pied, sur sa cime, ou qui touche ses feuilles et
## ne tient que par elles : une lanterne pendue le retient ; un feu à son pied, un mur, ou
## le toit d'une maison qui entre dans sa couronne, non.
##
## Une couronne que plus rien ne tient (le bas du tronc pris un jour, bloc par bloc) s'en va
## tout entière au premier coup, sur une feuille comme sur ce qui reste du tronc.

const CROWN := WS.TREE_CROWN_RADIUS
## Coups possibles pour la chute, tout autour.
const WAYS := 16
const SIDES: Array[Vector3i] = [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]
## Pour suivre ce qui est bâti jusqu'au sol : le dernier se regarde d'abord, droit vers le bas.
const TO_GROUND: Array[Vector3i] = [Vector3i.UP, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK, Vector3i.DOWN]

## Ce que devient un arbre au prochain coup.
enum Next { BLOCK, LOG, FALL }

var tree := Vector4i.ZERO # WorldFeatures.tree_cell
var logs: Array[bool] = [] # du pied au sommet : encore là, et d'origine
var leaves: Array[Vector3i] = [] # feuilles d'origine encore là
var gone: Array[Vector3i] = [] # feuilles d'origine parties
var carries := false # quelqu'un y a posé quelque chose
var kept := false # il touche un endroit protégé (le serveur le sait)
var day := 0 # reçu avec sa chute (from_network) : ce jour-là ; 0 : pas de souche


## L'arbre d'origine dont le bloc `pos` fait partie (bois ou feuille, encore là ou
## non), ou ZERO.
static func tree_at(shape: WorldShape, pos: Vector3i) -> Vector4i:
	var t := WorldFeatures.tree_cell(shape, WorldFeatures.cell_of(pos.x, WS.TREE_CELL), WorldFeatures.cell_of(pos.z, WS.TREE_CELL))
	if t.w == 0 or absi(pos.x - t.x) > CROWN or absi(pos.z - t.y) > CROWN or pos.y < t.z or pos.y > t.w:
		return Vector4i.ZERO
	var id := shape.block_at(pos.x, pos.y, pos.z)
	return t if id == Blocks.LOG or id == Blocks.LEAVES else Vector4i.ZERO


static func read(shape: WorldShape, edits: ChunkEdits, t: Vector4i) -> Felling:
	var f := Felling.new()
	f.tree = t
	for y in range(t.z, t.w):
		f.logs.append(edits.get_raw_block(Vector3i(t.x, y, t.y)) < 0)
	for dz in range(-CROWN, CROWN + 1):
		for dx in range(-CROWN, CROWN + 1):
			if absi(dx) + absi(dz) == 2 * CROWN or not WorldShape.is_inside(t.x + dx, t.y + dz):
				continue
			# Comme WorldShape.block_at, une colonne à la fois : elle coûte cher.
			var span := WorldFeatures.tree_span_in(t, t.x + dx, t.y + dz, shape.column(t.x + dx, t.y + dz).x)
			for y in range(span.z, span.w):
				var p := Vector3i(t.x + dx, y, t.y + dz)
				if edits.get_raw_block(p) < 0:
					f.leaves.append(p)
				else:
					f.gone.append(p)
	f.carries = _carries(shape, edits, f)
	return f


static func _carries(shape: WorldShape, edits: ChunkEdits, f: Felling) -> bool:
	var t := f.tree
	var out := CROWN + 1 # une case autour de la couronne, dessous et dessus
	if not edits.has_edits_in(Vector3i(t.x - out, t.z, t.y - out), Vector3i(t.x + out, t.w + 1, t.y + out)):
		return false
	for y in range(t.z + 1, t.w):
		for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _placed(edits, Vector3i(t.x + d.x, y, t.y + d.y)):
				return true
	if _placed(edits, Vector3i(t.x, t.w, t.y)) or _placed(edits, Vector3i(t.x, t.w + 1, t.y)): # sa cime
		return true
	var crown := {} # ses feuilles d'origine -> encore là
	for p in f.leaves:
		crown[p] = true
	for p in f.gone:
		crown[p] = false
	var held := {} # ce qu'on a déjà suivi jusqu'au sol
	for dz in range(-out, out + 1):
		for dx in range(-out, out + 1):
			if absi(dx) + absi(dz) > out + 1: # ces colonnes ne touchent aucune feuille
				continue
			for y in range(t.w - WS.TREE_CROWN_DROP - 1, t.w + 2):
				var p := Vector3i(t.x + dx, y, t.y + dz)
				if _placed(edits, p) and (crown.has(p) or crown.has(p + Vector3i.DOWN)
						or SIDES.any(func(d: Vector3i) -> bool: return crown.get(p + d, false))) and _hangs(shape, edits, p, held):
					return true
	return false


## Vrai si le bloc posé en `p` ne tient à rien de plein : de bloc posé en bloc posé, on
## n'arrive jamais au sol. L'eau et les arbres ne portent pas. Au-delà de WS.FELL_HOLD_MOST
## blocs, ce n'est plus à une feuille que cela pend. `held` : des blocs dont on sait déjà
## qu'ils tiennent ; ceux d'ici s'y ajoutent.
static func _hangs(shape: WorldShape, edits: ChunkEdits, p: Vector3i, held := {}) -> bool:
	if held.has(p):
		return false
	var seen := {p: true}
	var todo: Array[Vector3i] = [p]
	var heights := {} # WorldShape.column coûte cher
	var holds := false
	while not holds and not todo.is_empty():
		var at: Vector3i = todo.pop_back()
		for d in TO_GROUND:
			var next := at + d
			if seen.has(next):
				continue
			var raw := edits.get_raw_block(next)
			if _is_placed(raw):
				holds = held.has(next) or seen.size() >= WS.FELL_HOLD_MOST
				seen[next] = true
				todo.append(next)
			elif raw < 0:
				var c := Vector2i(next.x, next.z)
				if not heights.has(c):
					heights[c] = shape.column(c.x, c.y).x
				holds = next.y < heights[c]
			if holds:
				break
	if holds:
		held.merge(seen)
	return not holds


static func _placed(edits: ChunkEdits, p: Vector3i) -> bool:
	return _is_placed(edits.get_raw_block(p))


static func _is_placed(raw: int) -> bool:
	return raw > 0 and Blocks.shown(raw) != Blocks.WATER


## Vrai s'il reste de l'arbre `t` autre chose que son pied (un bout de tronc, ou la feuille
## du sommet) : sa couronne est encore dans le passage.
static func is_up(edits: ChunkEdits, t: Vector4i) -> bool:
	return range(t.z + 1, t.w + 1).any(func(y: int) -> bool: return edits.get_raw_block(Vector3i(t.x, y, t.y)) < 0)


## Tous ses blocs d'origine encore là.
func cells() -> Array[Vector3i]:
	var out := leaves.duplicate()
	for i in logs.size():
		if logs[i]:
			out.append(Vector3i(tree.x, tree.z + i, tree.y))
	return out


func log_count() -> int:
	return logs.count(true)


func is_whole() -> bool:
	return log_count() == logs.size() and gone.is_empty()


## Debout sur son pied : les rondins qui restent se suivent depuis le sol, il y en a
## au moins deux, et il a encore des feuilles.
func stands() -> bool:
	var n := log_count()
	return n >= 2 and not leaves.is_empty() and logs.slice(0, n).all(func(l: bool) -> bool: return l)


## Les rondins encore là, du rang `first` au sommet.
func _logs_above(first: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for i in range(first, logs.size()):
		if logs[i]:
			out.append(Vector3i(tree.x, tree.z + i, tree.y))
	return out


## Encoche du tronc, en part de son diamètre : 0 (intact), WS.NOTCH_LEAST au premier coup,
## WS.NOTCH_MOST quand le prochain l'abat.
func notch() -> float:
	var taken := logs.size() - log_count()
	if taken == 0 or carries or not stands():
		return 0.0
	var more := logs.size() - 3 # coups entre la première encoche et la plus profonde
	return lerpf(WS.NOTCH_LEAST, WS.NOTCH_MOST, float(taken - 1) / more) if more > 0 else WS.NOTCH_MOST


## Côté (0 à WAYS - 1, comme `way`) d'où l'on frappe l'arbre `t`, de `from`.
static func side(t: Vector4i, from: Vector3) -> int:
	return _toward(Vector2(from.x - t.x - 0.5, from.z - t.y - 0.5))


## Côté de l'encoche pour qui n'a pas vu le premier coup (arrivé après, monde rouvert) :
## tiré de la case de l'arbre, le même pour tous.
static func own_side(t: Vector4i) -> int:
	return posmod(WorldFeatures.hash2(0, t.x, t.y), WAYS)


static func _toward(dir: Vector2) -> int:
	return posmod(roundi(dir.angle() / TAU * WAYS), WAYS)


## Feuillages gagnés quand `n` feuilles s'en vont avec l'arbre.
static func leaves_given(n: int) -> int:
	return maxi(1, n / WS.FELL_LEAVES_PER) if n > 0 else 0


## Ce que donne un coup sur le bloc d'origine `pos` de l'arbre, `more` rondins de
## plus à la fois (la hache), `room` de place dans le sac : {next, logs (cases
## prises), leaves (cases qui s'en vont sans rien donner)}.
func strike(pos: Vector3i, more: int, room := 99) -> Dictionary:
	var on_trunk := pos.x == tree.x and pos.z == tree.y and pos.y < tree.w
	var out := {"next": Next.BLOCK, "logs": [] as Array[Vector3i], "leaves": [] as Array[Vector3i]}
	var n := log_count()
	if carries or kept or leaves.is_empty():
		return out
	if not on_trunk:
		if stands():
			return out
		# Plus rien ne la tient, même s'il reste un bout de tronc caché dedans : il vient avec.
		var rest := _logs_above(1)
		var others := leaves.filter(func(p: Vector3i) -> bool: return p != pos)
		if rest.size() <= room and not (rest.is_empty() and others.is_empty()):
			out["next"] = Next.FALL
			out["logs"] = rest
			out["leaves"] = others
		return out
	if not stands(): # sans pied, ou déjà réduit à sa souche : tout vient d'un coup
		out["logs"] = _logs_above(0 if n == 1 else 1)
		if (out["logs"] as Array).size() > room: # le sac se remplit : le reste ne bouge pas
			(out["logs"] as Array).resize(room)
			out["next"] = Next.LOG
			return out
		out["next"] = Next.FALL
		out["leaves"] = leaves
		return out
	var left := maxi(n - mini(1 + more, room), 1)
	for i in range(n - 1, left - 1, -1):
		out["logs"].append(Vector3i(tree.x, tree.z + i, tree.y))
	out["next"] = Next.LOG
	if left == 1:
		out["next"] = Next.FALL
		out["leaves"] = leaves
	return out


## Direction (0 à WAYS - 1) où l'arbre tombe : à l'opposé de `from` (qui a donné le
## dernier coup), écartée le moins possible jusqu'à ne passer sur rien de ce que
## `blocked` refuse ; -1 s'il n'y a de place nulle part (il s'affaisse sur place).
## `blocked(point: Vector2) -> bool` : une construction, quelqu'un, une bête, un radeau.
## `neighbour(point: Vector2) -> bool` : un autre arbre ; évité quand une autre place est
## libre, traversé sinon.
static func way(t: Vector4i, from: Vector3, blocked: Callable, neighbour: Callable) -> int:
	var first := _toward(Vector2(t.x + 0.5 - from.x, t.y + 0.5 - from.z))
	for alone: bool in [true, false]: # d'abord sans autre arbre
		for step in range(0, WAYS / 4 + 1): # jamais du côté de qui frappe
			for s: int in ([0] if step == 0 else [step, -step]):
				var w := posmod(first + s, WAYS)
				if (not alone or _is_clear(t, w, neighbour)) and _is_clear(t, w, blocked):
					return w
	return -1


## Pour `way` : la couronne d'un autre arbre encore debout, à portée de sa chute.
static func others(shape: WorldShape, edits: ChunkEdits, t: Vector4i) -> Callable:
	var near := {} # case -> son arbre, NONE s'il n'y en a pas ou s'il ne gêne pas
	return func(at: Vector2) -> bool:
		var c := Vector2i(at.floor())
		var cell := Vector2i(WorldFeatures.cell_of(c.x, WS.TREE_CELL), WorldFeatures.cell_of(c.y, WS.TREE_CELL))
		if not near.has(cell):
			var o := WorldFeatures.tree_cell(shape, cell.x, cell.y)
			var stands_there := o.w != 0 and o != t and o.w > t.z - CROWN and o.z <= t.w and is_up(edits, o)
			near[cell] = o if stands_there else WorldFeatures.NONE
		return WorldFeatures.tree_span_in(near[cell], c.x, c.y, 0) != WorldFeatures.EMPTY_TREE


static func _is_clear(t: Vector4i, w: int, blocked: Callable) -> bool:
	var dir := Vector2.from_angle(TAU * w / WAYS)
	var foot := Vector2(t.x + 0.5, t.y + 0.5)
	var side := dir.orthogonal()
	for k in range(1, t.w - t.z + CROWN + 1):
		for s in range(-CROWN, CROWN + 1):
			if absi(s) > 1 and k < 3:
				continue
			if blocked.call(foot + dir * k + side * s):
				return false
	return true


## Ce que devine un joueur d'un coup sur `pos`, en attendant le serveur (`more` et `room`
## comme `strike`) : {first (le bloc qui part d'abord : lui, ou le plus haut rondin de
## l'arbre), tree (l'arbre où l'on prend du bois, ou null), falls (il tombe)}. `keeps(f)` :
## vrai si l'arbre touche un endroit protégé (`kept`), pour ce que le joueur en sait.
static func guess(shape: WorldShape, edits: ChunkEdits, pos: Vector3i, more := 0, room := 99, keeps := Callable()) -> Dictionary:
	var out := {"first": pos, "tree": null, "falls": false}
	if edits.get_raw_block(pos) >= 0 or shape.block_at(pos.x, pos.y, pos.z) != Blocks.LOG:
		return out
	var t := tree_at(shape, pos)
	if t == Vector4i.ZERO:
		return out
	var f := read(shape, edits, t)
	f.kept = keeps.is_valid() and keeps.call(f)
	var hit := f.strike(pos, more, room)
	if not (hit["logs"] as Array).is_empty():
		out = {"first": hit["logs"][0], "tree": f, "falls": hit["next"] == Next.FALL}
	return out


## Le bloc que prendra d'abord un coup sur `pos` (guess).
static func first_taken(shape: WorldShape, edits: ChunkEdits, pos: Vector3i) -> Vector3i:
	return guess(shape, edits, pos)["first"]


## L'arbre avant le dernier coup, pour ceux qui le voient tomber : [cellule, sens,
## qui l'a abattu, rondins encore là, feuilles encore là (un bit par bloc), jour de la chute
## (0 : il ne laisse pas de souche, rien ne repoussera)].
func to_network(way_: int, by: int, on_day := 0) -> Array:
	var l := 0
	for i in logs.size():
		l |= int(logs[i]) << i
	var m := 0
	for p in leaves:
		m |= 1 << _bit(p)
	return [WorldFeatures.cell_of(tree.x, WS.TREE_CELL), WorldFeatures.cell_of(tree.y, WS.TREE_CELL), way_, by, l, m, on_day]


static func from_network(shape: WorldShape, a: Array) -> Felling:
	var t := WorldFeatures.tree_cell(shape, int(a[0]), int(a[1]))
	if t.w == 0:
		return null
	var f := Felling.new()
	f.tree = t
	f.day = int(a[6]) if a.size() > 6 else 0
	for i in t.w - t.z:
		f.logs.append((int(a[4]) >> i) & 1 == 1)
	for p in read(shape, ChunkEdits.new(), t).leaves:
		if (int(a[5]) >> f._bit(p)) & 1:
			f.leaves.append(p)
		else:
			f.gone.append(p)
	return f


## Rang d'une feuille parmi les 63 places possibles : trois étages de vingt-et-une.
func _bit(p: Vector3i) -> int:
	var d := Vector2i(p.x - tree.x, p.z - tree.y)
	var row: int = [0, 3, 8, 13, 18][d.y + 2]
	return (p.y - (tree.w - WS.TREE_CROWN_DROP)) * 21 + row + (d.x + 1 if absi(d.y) == 2 else d.x + 2)
