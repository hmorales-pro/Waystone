class_name ReliefMesh
extends RefCounted
## ESSAI « filet déformé » : la surface du relief naturel est la même que celle
## des cubes (une face entre un bloc plein et une case ouverte), mais chaque
## COIN de la grille est déplacé par une fonction pure de la seed (et des blocs
## construits qui le touchent). Un bloc reste un bloc : une face montrée
## correspond toujours à une case et à un côté.

const W := 18 # colonnes x0 - 1 .. x0 + 16
const C := 17 # coins x0 .. x0 + 16
const SIZE := 16
const FADE := 0.25 # part de déplacement perdue par bloc hors de la peau
const JITTER := 0.44 # largeur du décalage horizontal (± la moitié)
const DEEP_JITTER := 0.3
const NET := 0.8 # arrondi des coins saillants (creusé, posé)
const STEEP := 0.55 # normale.y sous laquelle on voit le sous-sol

const DIRS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
# Coins de chaque face, dans l'ordre des aiguilles d'une montre vue de dehors.
const RING := [
	[Vector3i(1, 0, 0), Vector3i(1, 0, 1), Vector3i(1, 1, 1), Vector3i(1, 1, 0)],
	[Vector3i(0, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 1, 1), Vector3i(0, 0, 1)],
	[Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(1, 1, 1), Vector3i(0, 1, 1)],
	[Vector3i(0, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(1, 0, 0)],
	[Vector3i(0, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1), Vector3i(1, 0, 1)],
	[Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(1, 1, 0), Vector3i(0, 1, 0)],
]

static var _nat := PackedByteArray()
static var _opaque := PackedByteArray()
static var _top_col := PackedColorArray()
static var _side_col := PackedColorArray()
static var _net := PackedVector3Array()

var x0 := 0
var z0 := 0
var h_ := PackedInt32Array()
var v_ := PackedFloat32Array()
var t_ := PackedInt32Array()
var lo_ := PackedInt32Array()
var hi_ := PackedInt32Array()
var s_ := PackedFloat32Array()
var r_ := PackedFloat32Array()
var jx_ := PackedFloat32Array()
var jz_ := PackedFloat32Array()
var snap := {}
var ed := {}
var edited_cols := {}
var cache := {}
var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var cells := PackedInt32Array() # une par triangle : x | z << 4 | y << 8 | côté << 16
var wpos := PackedVector3Array()
var usec := 0


static func prepare() -> void:
	if not _nat.is_empty():
		return
	var nat := PackedByteArray()
	for id in Blocks.COUNT:
		var def := Blocks.get_def(id)
		var n: bool = def["solid"] and Blocks.look_of(id) == Blocks.LOOK_NATURAL and id != Blocks.LOG
		nat.append(1 if n else 0)
		_opaque.append(1 if def["solid"] and not def["transparent"] and id != Blocks.LEAVES else 0)
		var side: Color = def["color"]
		var top: Color = def.get("top_color", side)
		var glow := 1.0 if Blocks.is_emissive(id) else 0.0
		side = side.srgb_to_linear()
		top = top.srgb_to_linear()
		side.a = glow
		top.a = glow
		_side_col.append(side)
		_top_col.append(top)
	_side_col[Blocks.SNOW] = _side_col[Blocks.STONE]
	# Arrondi (« surface nets ») : moyenne des arêtes traversées, par masque de 8 cases.
	for m in 256:
		var sum := Vector3.ZERO
		var n := 0
		for i in 8:
			for ax in 3:
				if (i >> ax) & 1:
					continue
				var j := i | (1 << ax)
				if ((m >> i) & 1) != ((m >> j) & 1):
					var p := Vector3(float(i & 1) - 0.5, float((i >> 1) & 1) - 0.5, float((i >> 2) & 1) - 0.5)
					p[ax] = 0.0
					sum += p
					n += 1
		var bits := 0
		for i in 8:
			bits += (m >> i) & 1
		_net.append(sum / n if n > 0 and bits < 4 else Vector3.ZERO)
	_nat = nat


static func is_relief(id: int) -> bool:
	prepare()
	return id >= 0 and id < _nat.size() and _nat[id] == 1


static func jitter(cx: int, cz: int) -> Vector2:
	var h := WorldFeatures.hash2(77, cx, cz)
	return Vector2(float(h & 0xFF) / 255.0 - 0.5, float((h >> 9) & 0xFF) / 255.0 - 0.5) * JITTER


func build(shape: WorldShape, edits: ChunkEdits, key: Vector2i) -> void:
	var t0 := Time.get_ticks_usec()
	x0 = key.x * SIZE
	z0 = key.y * SIZE
	_read(shape, edits)
	_corners()
	for lz in SIZE:
		for lx in SIZE:
			var i := (lz + 1) * W + lx + 1
			if edited_cols.has(i):
				_edited_column(lx, lz, i)
			else:
				_column(lx, lz, i)
			_water(lx, lz, i)
	usec = Time.get_ticks_usec() - t0


func _read(shape: WorldShape, edits: ChunkEdits) -> void:
	h_.resize(W * W)
	v_.resize(W * W)
	t_.resize(W * W)
	var i := 0
	for lz in W:
		for lx in W:
			var c := shape.column_f(x0 - 1 + lx, z0 - 1 + lz)
			h_[i] = int(c.x)
			v_[i] = c.x + c.w
			t_[i] = int(c.z)
			i += 1
	ed = edits.collect_columns(Vector2i(x0 - 1, z0 - 1), Vector2i(x0 + SIZE, z0 + SIZE))
	for p: Vector3i in ed:
		var lx := p.x - x0 + 1
		var lz := p.z - z0 + 1
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var ax := lx + dx
				var az := lz + dz
				if ax >= 0 and az >= 0 and ax < W and az < W:
					var k := az * W + ax
					var r: Vector2i = edited_cols.get(k, Vector2i(100000, -1))
					edited_cols[k] = Vector2i(mini(r.x, p.y - 1), maxi(r.y, p.y + 1))
		var id: int = ed[p]
		if _opaque[id] == 1 and _nat[id] == 0 or id == Blocks.GLASS:
			for k in 8:
				snap[p + Vector3i(k & 1, (k >> 1) & 1, k >> 2)] = true


func _corners() -> void:
	var n := C * C
	lo_.resize(n)
	hi_.resize(n)
	s_.resize(n)
	r_.resize(n)
	jx_.resize(n)
	jz_.resize(n)
	var i := 0
	for cz in C:
		for cx in C:
			var a := cz * W + cx
			var h0 := h_[a]
			var h1 := h_[a + 1]
			var h2 := h_[a + W]
			var h3 := h_[a + W + 1]
			var lo := mini(mini(h0, h1), mini(h2, h3))
			var hi := maxi(maxi(h0, h1), maxi(h2, h3))
			lo_[i] = lo
			hi_[i] = hi
			s_[i] = (v_[a] + v_[a + 1] + v_[a + W] + v_[a + W + 1]) * 0.25 - 0.5
			r_[i] = maxf(0.0, (hi - lo) * 0.5 - 1.0)
			var j := jitter(x0 + cx, z0 + cz)
			jx_[i] = j.x
			jz_[i] = j.y
			i += 1


## Comme corner(), gardé en mémoire (carrés modifiés : un coin sert à 8 cases).
func corner_cached(cx: int, cy: int, cz: int) -> Vector3:
	var k := cx | (cz << 5) | (cy << 10)
	var v: Variant = cache.get(k)
	if v == null:
		v = corner(cx, cy, cz)
		cache[k] = v
	return v


## Coin (cx, cy, cz) déplacé, en coordonnées du carré (y : monde).
func corner(cx: int, cy: int, cz: int) -> Vector3:
	if not snap.is_empty() and snap.has(Vector3i(x0 + cx, cy, z0 + cz)):
		return Vector3(cx, cy, cz)
	var i := cz * C + cx
	var lo := lo_[i]
	var hi := hi_[i]
	var s := s_[i]
	var r := r_[i]
	if cy >= lo and cy <= hi:
		if r > 0.0:
			var u := float(cy - lo) / float(hi - lo)
			var q := WorldFeatures.hash2(cy, x0 + cx, z0 + cz)
			var a := 0.5 * (1.0 - absf(2.0 * u - 1.0))
			return Vector3(cx + jx_[i] + (float(q & 0xFF) / 255.0 - 0.5) * a, s - r + 2.0 * r * u,
				cz + jz_[i] + (float((q >> 8) & 0xFF) / 255.0 - 0.5) * a)
		return Vector3(cx + jx_[i], s, cz + jz_[i])
	var k: float
	var off: float
	if cy > hi:
		k = maxf(0.0, 1.0 - (cy - hi) * FADE)
		off = (s + r - hi) * k
	else:
		k = maxf(0.0, 1.0 - (lo - cy) * FADE)
		off = (s - r - lo) * k
	k = maxf(k, 1.0) * DEEP_JITTER
	var m := 0
	for b in 8:
		if _nat[_id(cx + (b & 1), cy - 1 + ((b >> 1) & 1), cz + (b >> 2))] == 1:
			m |= 1 << b
	var net := _net[m] * NET
	return Vector3(cx + jx_[i] * k + net.x, cy + off + net.y, cz + jz_[i] * k + net.z)


## Bloc de la case, colonnes comptées dans la grille W (sans les arbres).
func _id(wx: int, y: int, wz: int) -> int:
	if not ed.is_empty():
		var e: int = ed.get(Vector3i(x0 - 1 + wx, y, z0 - 1 + wz), -1)
		if e >= 0:
			return e
	var i := wz * W + wx
	return WorldShape.column_block(h_[i], t_[i], y)


## Colonne sans modification autour : son dessus, et les flancs que la peau ne
## referme pas.
func _column(lx: int, lz: int, i: int) -> void:
	var h := h_[i]
	if h <= 0:
		return
	_face(lx, h - 1, lz, 2, t_[i])
	var ci := lz * C + lx
	for side in 4:
		var n: int
		var ra: float
		match side:
			0:
				n = h_[i + 1]
				ra = r_[ci + 1] + r_[ci + C + 1]
			1:
				n = h_[i - 1]
				ra = r_[ci] + r_[ci + C]
			2:
				n = h_[i + W]
				ra = r_[ci + C] + r_[ci + C + 1]
			_:
				n = h_[i - W]
				ra = r_[ci] + r_[ci + 1]
		if n >= h:
			continue
		var d := side if side < 2 else side + 2
		if ra <= 0.0 and snap.is_empty():
			continue # flanc refermé : aire nulle
		for y in range(maxi(n, 0), h):
			_face(lx, y, lz, d, WorldShape.column_block(h, t_[i], y))


func _edited_column(lx: int, lz: int, i: int) -> void:
	var h := h_[i]
	var span: Vector2i = edited_cols[i]
	var lo := mini(mini(h_[i - 1], h_[i + 1]), mini(h_[i - W], h_[i + W]))
	for y in range(maxi(0, mini(mini(lo, h - 1), span.x)), maxi(h, span.y + 1)):
		var id := _id(lx + 1, y, lz + 1)
		if _nat[id] == 0:
			continue
		for d in 6:
			var n := DIRS[d]
			var o := _id(lx + 1 + n.x, y + n.y, lz + 1 + n.z) if y + n.y >= 0 else Blocks.STONE
			if _nat[o] == 1 or _opaque[o] == 1:
				continue
			_face(lx, y, lz, d, id)


func _face(lx: int, y: int, lz: int, d: int, id: int) -> void:
	var ring: Array = RING[d]
	var a := _c(lx, y, lz, ring[0])
	var b := _c(lx, y, lz, ring[1])
	var c := _c(lx, y, lz, ring[2])
	var e := _c(lx, y, lz, ring[3])
	var code := lx | (lz << 4) | (y << 8) | (d << 16)
	# La matière se choisit pour la face entière (sinon des éclats verts et bruns).
	var n := (c - a).cross(b - a) + (e - a).cross(c - a)
	var flat := n.y > STEEP * n.length()
	var k := _top_col[id] if flat else _side_col[id]
	if not flat and id == Blocks.GRASS and not edited_cols.has((lz + 1) * W + lx + 1):
		k = _side_col[Blocks.STONE]
	# Diagonale : celle qui relie les coins de hauteurs les plus proches.
	if absf(a.y - c.y) <= absf(b.y - e.y):
		_tri(a, b, c, k, code)
		_tri(a, c, e, k, code)
	else:
		_tri(a, b, e, k, code)
		_tri(b, c, e, k, code)


func _c(lx: int, y: int, lz: int, o: Vector3i) -> Vector3:
	if edited_cols.is_empty():
		return corner(lx + o.x, y + o.y, lz + o.z)
	return corner_cached(lx + o.x, y + o.y, lz + o.z)


func _tri(a: Vector3, b: Vector3, c: Vector3, k: Color, code: int) -> void:
	var n := (c - a).cross(b - a)
	var l := n.length()
	if l < 0.002:
		return
	n /= l
	pos.append(a)
	pos.append(b)
	pos.append(c)
	nrm.append(n)
	nrm.append(n)
	nrm.append(n)
	var g := 0.95 + 0.1 * float(WorldFeatures.hash2(cells.size(), code, 5) & 0xFF) / 255.0
	k = Color(k.r * g, k.g * g, k.b * g, k.a)
	col.append(k)
	col.append(k)
	col.append(k)
	cells.append(code)


## L'eau dépasse d'une case sous la rive : la ligne d'eau suit la pente.
func _water(lx: int, lz: int, i: int) -> void:
	var h := h_[i]
	if h < WS.SEA_LEVEL or h > WS.SEA_LEVEL + 1:
		return
	var near := false
	for k: int in [i - 1, i + 1, i - W, i + W, i - W - 1, i - W + 1, i + W - 1, i + W + 1]:
		near = near or h_[k] < WS.SEA_LEVEL
	if not near:
		return
	var y := float(WS.SEA_LEVEL)
	var a := Vector3(lx, y, lz)
	for p: Vector3 in [a, a + Vector3(1, 0, 0), a + Vector3(1, 0, 1), a, a + Vector3(1, 0, 1), a + Vector3(0, 0, 1)]:
		wpos.append(p)


# --- Requêtes ponctuelles -------------------------------------------------------

## Hauteur montrée du sol naturel en (x, z) (sans les modifications).
static func surface_y(shape: WorldShape, x: float, z: float) -> float:
	var ix := floori(x)
	var iz := floori(z)
	var fx := x - ix
	var fz := z - iz
	return lerpf(lerpf(_s(shape, ix, iz), _s(shape, ix + 1, iz), fx),
		lerpf(_s(shape, ix, iz + 1), _s(shape, ix + 1, iz + 1), fx), fz)


static func _s(shape: WorldShape, cx: int, cz: int) -> float:
	var sum := 0.0
	for k in 4:
		var c := shape.column_f(cx - 1 + (k & 1), cz - 1 + (k >> 1))
		sum += c.x + c.w
	return sum * 0.25 - 0.5


## Plus bas des quatre coins montrés de la colonne (x, z).
static func lowest_y(shape: WorldShape, x: int, z: int) -> float:
	return minf(minf(_s(shape, x, z), _s(shape, x + 1, z)), minf(_s(shape, x, z + 1), _s(shape, x + 1, z + 1)))
