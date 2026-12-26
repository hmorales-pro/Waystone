class_name Felling
extends RefCounted
## Essai : un arbre qu'on coupe. Règle pure (seed, coordonnées, modifications), la
## même chez le serveur, qui décide, et chez les joueurs, qui la montrent.
##
## Un coup sur le tronc donne un rondin. Celui qui part est toujours le plus haut
## encore là : il est caché dans la couronne, le tronc reste plein à hauteur
## d'homme, et l'état de l'arbre se lit dans la grille seule (rien de plus à
## garder ni à envoyer). Quand il ne reste que le rondin du pied, l'arbre tombe :
## ses feuilles d'origine s'en vont d'un coup, la souche reste.
##
## Un arbre qui porte quelque chose (un bloc posé dans sa couronne, dessus, ou
## contre son tronc au-dessus du pied) ne tombe pas : il se taille bloc par bloc.

const CROWN := WS.TREE_CROWN_RADIUS
## Coups possibles pour la chute, tout autour.
const WAYS := 16

## Ce que devient un arbre au prochain coup.
enum Next { BLOCK, LOG, FALL }

var tree := Vector4i.ZERO # WorldFeatures.tree_cell
var logs: Array[bool] = [] # du pied au sommet : encore là, et d'origine
var leaves: Array[Vector3i] = [] # feuilles d'origine encore là
var gone: Array[Vector3i] = [] # feuilles d'origine parties
var carries := false # quelqu'un y a posé quelque chose
var kept := false # il touche un endroit protégé (le serveur le sait)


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
			var span := WorldFeatures.tree_span_in(t, t.x + dx, t.y + dz, 0)
			for y in range(span.z, span.w):
				var p := Vector3i(t.x + dx, y, t.y + dz)
				if shape.block_at(p.x, p.y, p.z) != Blocks.LEAVES:
					continue
				if edits.get_raw_block(p) < 0:
					f.leaves.append(p)
				else:
					f.gone.append(p)
	f.carries = _carries(shape, edits, t)
	return f


## Vrai si quelqu'un a posé quelque chose dans l'arbre, dessus, ou contre son
## tronc plus haut que le pied.
static func _carries(_shape: WorldShape, edits: ChunkEdits, t: Vector4i) -> bool:
	var lo := Vector3i(t.x - CROWN, t.z, t.y - CROWN)
	var hi := Vector3i(t.x + CROWN, t.w + 2, t.y + CROWN)
	if not edits.has_edits_in(lo, hi):
		return false
	for y in range(t.z + 1, t.w):
		for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _placed(edits, Vector3i(t.x + d.x, y, t.y + d.y)):
				return true
	for dz in range(-CROWN, CROWN + 1):
		for dx in range(-CROWN, CROWN + 1):
			var span := WorldFeatures.tree_span_in(t, t.x + dx, t.y + dz, 0)
			for y in range(span.z, span.w + 1 if span.w > span.z else span.z):
				if _placed(edits, Vector3i(t.x + dx, y, t.y + dz)):
					return true
	return false


static func _placed(edits: ChunkEdits, p: Vector3i) -> bool:
	var id := edits.get_raw_block(p)
	return id > 0 and Blocks.shown(id) != Blocks.WATER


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
	if carries or kept or leaves.is_empty() or (n == 0 and leaves.size() <= 1):
		return out
	if not on_trunk:
		if n == 0: # une couronne que plus rien ne tient
			out["next"] = Next.FALL
			out["leaves"] = leaves.filter(func(p: Vector3i) -> bool: return p != pos)
		return out
	if not stands(): # sans pied, ou déjà réduit à sa souche : tout vient d'un coup
		for i in logs.size():
			if logs[i] and (i > 0 or n == 1):
				out["logs"].append(Vector3i(tree.x, tree.z + i, tree.y))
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
## `blocked(point: Vector2) -> bool` : une construction, quelqu'un, une bête.
static func way(t: Vector4i, from: Vector3, blocked: Callable) -> int:
	var first := _toward(Vector2(t.x + 0.5 - from.x, t.y + 0.5 - from.z))
	for step in range(0, WAYS / 4 + 1): # jamais du côté de qui frappe
		for s: int in ([0] if step == 0 else [step, -step]):
			var w := posmod(first + s, WAYS)
			if _is_clear(t, w, blocked):
				return w
	return -1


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


## Le bloc que prendra d'abord un coup sur `pos` : lui, ou le plus haut rondin de
## l'arbre (ce que devine un joueur chez lui, en attendant le serveur).
static func first_taken(shape: WorldShape, edits: ChunkEdits, pos: Vector3i) -> Vector3i:
	if edits.get_raw_block(pos) >= 0 or shape.block_at(pos.x, pos.y, pos.z) != Blocks.LOG:
		return pos
	var t := tree_at(shape, pos)
	if t == Vector4i.ZERO:
		return pos
	var hit := read(shape, edits, t).strike(pos, 0)
	return hit["logs"][0] if not (hit["logs"] as Array).is_empty() else pos


## L'arbre avant le dernier coup, pour ceux qui le voient tomber : [cellule, sens,
## qui l'a abattu, rondins encore là, feuilles encore là (un bit par bloc)].
func to_network(way_: int, by: int) -> Array:
	var l := 0
	for i in logs.size():
		l |= int(logs[i]) << i
	var m := 0
	for p in leaves:
		m |= 1 << _bit(p)
	return [WorldFeatures.cell_of(tree.x, WS.TREE_CELL), WorldFeatures.cell_of(tree.y, WS.TREE_CELL), way_, by, l, m]


static func from_network(shape: WorldShape, a: Array) -> Felling:
	var t := WorldFeatures.tree_cell(shape, int(a[0]), int(a[1]))
	if t.w == 0:
		return null
	var f := Felling.new()
	f.tree = t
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
