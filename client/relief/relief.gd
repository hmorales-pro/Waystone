class_name ReliefMesh
extends RefCounted
## Relief naturel sans cubes : la surface est la même que celle des cubes (une
## face entre un bloc plein et une case ouverte), mais chaque COIN de la grille
## est déplacé par une fonction pure de la seed (et des blocs construits qui le
## touchent). Un bloc reste un bloc : une face montrée correspond toujours à
## une case et à un côté.
##
## Chaque sommet porte ce dont une allure a besoin (voir client/allure/) :
##   NORMAL   normale douce du terrain (facettes : dFdx/dFdy dans le shader)
##   COLOR    couleur moyenne du dessus ; a = lueur (mousse luisante)
##   UV       x = pente (0 plat, 1 vertical), y = creux (0 bosse, 0,5 plan, 1 creux)
##   CUSTOM0  part de herbe, sable, neige, boue (le reste : roche)
##   CUSTOM1  part de forêt, marais, montagne, plage (le reste : plaine, large)
##   CUSTOM2  argile, mousse luisante, genre (0 naturel, 1 creusé ou posé), hasard par face

const SIZE := 16
const M := 2 # colonnes lues de chaque côté
const W := SIZE + 2 * M # colonnes x0 - 2 .. x0 + 17
const C := SIZE + 3 # coins x0 - 1 .. x0 + 17
const FADE := 0.25 # part de déplacement perdue par bloc hors de la peau
const JITTER := 0.44 # largeur du décalage horizontal (± la moitié)
const DEEP_JITTER := 0.3
const NET := 0.8 # arrondi des coins saillants (creusé, posé)
const STEEP := 0.55 # normale.y sous laquelle un bloc creusé montre son côté
const FLANK_BLEND := 0.45 # part de la normale de la face dans un flanc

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
## Poids du dessus par bloc, empaquetés comme CUSTOM0 et CUSTOM2 (quarts).
static var _w0 := PackedInt32Array()
static var _w2 := PackedInt32Array()
static var _w1 := PackedInt32Array() # par biome
## Allure.terrain_cache : toute l'eau du carré est dessinée ici, en nappes.
static var _nappe := false
static var _alleger := false # Allure.finesse_au_loin

var x0 := 0
var z0 := 0
var h_ := PackedInt32Array()
var v_ := PackedFloat32Array()
var t_ := PackedInt32Array()
var b_ := PackedInt32Array()
var lo_ := PackedInt32Array()
var hi_ := PackedInt32Array()
var s_ := PackedFloat32Array()
var r_ := PackedFloat32Array()
var jx_ := PackedFloat32Array()
var jz_ := PackedFloat32Array()
var n_ := PackedVector3Array() # normale douce par coin
var creux_ := PackedFloat32Array()
var cc_ := PackedColorArray()
var c0_ := PackedInt32Array()
var c1_ := PackedInt32Array()
var c2_ := PackedInt32Array()
var snap := {}
## Coins touchés par une modification : plus basse et plus haute (y).
var touche_ := {}
## Modifications des colonnes lues (id montré) ; `near` : celles à une case.
var ed := {}
var edited_cols := {}
var cache := {}
var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var cu0 := PackedInt32Array()
var cu1 := PackedInt32Array()
var cu2 := PackedInt32Array()
var cells := PackedInt32Array() # une par triangle : x | z << 4 | y << 8 | côté << 16
var wpos := PackedVector3Array()
## Le même dessin, avec ses rangs éloignés (Allure.finesse_au_loin), ou null.
var allege: ImporterMesh
## Ouvrages des joueurs dans ce carré (OuvrageMesh), ou null.
var ouvrage: OuvrageMesh
var usec := 0


static func prepare() -> void:
	if not _nat.is_empty():
		return
	var allure := VisualSettings.allure()
	_nappe = allure.terrain_cache()
	_alleger = allure.finesse_au_loin() > 0.0
	var nat := PackedByteArray()
	for id in Blocks.COUNT:
		var def := Blocks.get_def(id)
		var n: bool = def["solid"] and Blocks.look_of(id) == Blocks.LOOK_NATURAL and id != Blocks.LOG
		nat.append(1 if n else 0)
		# Ce qui n'emplit pas sa case (feuilles, tronc, lanterne, feu) ne cache
		# rien du sol et ne l'aplanit pas.
		_opaque.append(1 if def["solid"] and not def["transparent"]
			and not id in [Blocks.LEAVES, Blocks.LOG, Blocks.LANTERN, Blocks.CAMPFIRE] else 0)
		var glow := 1.0 if Blocks.is_emissive(id) else 0.0
		var side := allure.couleur_sol(id, false).srgb_to_linear()
		var top := allure.couleur_sol(id, true).srgb_to_linear()
		side.a = glow
		top.a = glow
		_side_col.append(side)
		_top_col.append(top)
		# Parts en quarts (63 ou 64 : quatre colonnes font 255).
		_w0.append({Blocks.GRASS: 63, Blocks.SAND: 63 << 8, Blocks.SNOW: 63 << 16, Blocks.MUD: 63 << 24}.get(id, 0))
		_w2.append({Blocks.CLAY: 63, Blocks.GLOWMOSS: 63 << 8}.get(id, 0))
	for b in Biomes.COUNT:
		_w1.append({Biomes.FOREST: 63, Biomes.MARSH: 63 << 8, Biomes.MOUNTAINS: 63 << 16, Biomes.BEACH: 63 << 24}.get(b, 0))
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
			var i := (lz + M) * W + lx + M
			if edited_cols.has(i):
				_edited_column(lx, lz, i)
			else:
				_column(lx, lz, i)
			if not _nappe and _rive(i):
				_nappe_d_eau(lx, lz, 1, 1)
	if _nappe:
		_eau()
	if not ed.is_empty():
		ouvrage = OuvrageMesh.new()
		ouvrage.construire(ed, Rect2i(x0, z0, SIZE, SIZE), self)
	if _alleger and not pos.is_empty():
		allege = AllureOutils.allegeable(tableaux(), ReliefView.FORMAT)
	usec = Time.get_ticks_usec() - t0


## Le dessin du sol, au format des maillages.
func tableaux() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = cu0.to_byte_array()
	a[Mesh.ARRAY_CUSTOM1] = cu1.to_byte_array()
	a[Mesh.ARRAY_CUSTOM2] = cu2.to_byte_array()
	return a


## Libère ce qui ne sert qu'au dessin (positions, cases et hauteurs restent :
## collisions, visée, hauteur montrée).
func liberer_dessin() -> void:
	allege = null
	nrm = PackedVector3Array()
	col = PackedColorArray()
	uv = PackedVector2Array()
	cu0 = PackedInt32Array()
	cu1 = PackedInt32Array()
	cu2 = PackedInt32Array()
	wpos = PackedVector3Array()
	n_ = PackedVector3Array()
	creux_ = PackedFloat32Array()
	cc_ = PackedColorArray()
	c0_ = PackedInt32Array()
	c1_ = PackedInt32Array()
	c2_ = PackedInt32Array()
	v_ = PackedFloat32Array()


func _read(shape: WorldShape, edits: ChunkEdits) -> void:
	h_.resize(W * W)
	v_.resize(W * W)
	t_.resize(W * W)
	b_.resize(W * W)
	var i := 0
	for lz in W:
		for lx in W:
			var c := shape.column_f(x0 - M + lx, z0 - M + lz)
			h_[i] = int(c.x)
			v_[i] = c.x + c.w
			b_[i] = int(c.y)
			t_[i] = int(c.z)
			i += 1
	touche_.clear()
	var far := OuvrageMesh.PORTEE
	ed = edits.collect_columns(Vector2i(x0 - far, z0 - far), Vector2i(x0 + SIZE - 1 + far, z0 + SIZE - 1 + far))
	for p: Vector3i in ed:
		var lx := p.x - x0
		var lz := p.z - z0
		for k in 4:
			var cx := lx + 1 + (k & 1)
			var cz := lz + 1 + (k >> 1)
			if cx >= 0 and cz >= 0 and cx < C and cz < C:
				var t: Vector2i = touche_.get(cz * C + cx, Vector2i(100000, -1))
				touche_[cz * C + cx] = Vector2i(mini(t.x, p.y), maxi(t.y, p.y))
		if lx < -1 or lz < -1 or lx > SIZE or lz > SIZE:
			continue
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var k := (lz + dz + M) * W + lx + dx + M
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
	n_.resize(n)
	creux_.resize(n)
	cc_.resize(n)
	c0_.resize(n)
	c1_.resize(n)
	c2_.resize(n)
	var i := 0
	for cz in C:
		for cx in C:
			var a := cz * W + cx
			var b := a + W
			var h0 := h_[a]
			var h1 := h_[a + 1]
			var h2 := h_[b]
			var h3 := h_[b + 1]
			var lo := mini(mini(h0, h1), mini(h2, h3))
			var hi := maxi(maxi(h0, h1), maxi(h2, h3))
			lo_[i] = lo
			hi_[i] = hi
			s_[i] = (v_[a] + v_[a + 1] + v_[b] + v_[b + 1]) * 0.25 - 0.5
			# Une falaise est une pente lisse ; là où un joueur l'a entamée, ses
			# coins reprennent leurs étages (chaque bloc se voit et se creuse).
			var t: Vector2i = touche_.get(i, Vector2i(100000, -1))
			r_[i] = maxf(0.0, (hi - lo) * 0.5 - 1.0) if t.y >= lo - 1 and t.x <= hi + 1 else 0.0
			var j := jitter(x0 - 1 + cx, z0 - 1 + cz)
			jx_[i] = j.x
			jz_[i] = j.y
			var t0 := t_[a]
			var t1 := t_[a + 1]
			var t2 := t_[b]
			var t3 := t_[b + 1]
			cc_[i] = (_top_col[t0] + _top_col[t1] + _top_col[t2] + _top_col[t3]) * 0.25
			c0_[i] = _w0[t0] + _w0[t1] + _w0[t2] + _w0[t3]
			c2_[i] = _w2[t0] + _w2[t1] + _w2[t2] + _w2[t3]
			c1_[i] = _w1[b_[a]] + _w1[b_[a + 1]] + _w1[b_[b]] + _w1[b_[b + 1]]
			i += 1
	for cz in range(1, C - 1):
		for cx in range(1, C - 1):
			i = cz * C + cx
			var e := s_[i + 1]
			var w := s_[i - 1]
			var s := s_[i + C]
			var o := s_[i - C]
			n_[i] = Vector3(w - e, 2.0, o - s).normalized()
			creux_[i] = clampf(0.5 + ((e + w + s + o) * 0.25 - s_[i]) * 0.5, 0.0, 1.0)


## Comme corner(), gardé en mémoire (carrés modifiés : un coin sert à 8 cases).
func corner_cached(cx: int, cy: int, cz: int) -> Vector3:
	var k := (cx + 1) | ((cz + 1) << 5) | (cy << 10)
	var v: Variant = cache.get(k)
	if v == null:
		v = corner(cx, cy, cz)
		cache[k] = v
	return v


## Coin (cx, cy, cz) déplacé, en coordonnées du carré (y : monde).
func corner(cx: int, cy: int, cz: int) -> Vector3:
	if not snap.is_empty() and snap.has(Vector3i(x0 + cx, cy, z0 + cz)):
		return Vector3(cx, cy, cz)
	var i := (cz + 1) * C + cx + 1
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
		if _nat[_id(cx - 1 + (b & 1), cy - 1 + ((b >> 1) & 1), cz - 1 + (b >> 2))] == 1:
			m |= 1 << b
	var net := _net[m] * NET
	return Vector3(cx + jx_[i] * k + net.x, cy + off + net.y, cz + jz_[i] * k + net.z)


## Bloc de la case, en coordonnées du carré (de -2 à 17 ; sans les arbres).
func _id(lx: int, y: int, lz: int) -> int:
	if not ed.is_empty():
		var e: int = ed.get(Vector3i(x0 + lx, y, z0 + lz), -1)
		if e >= 0:
			return e
	var i := (lz + M) * W + lx + M
	return WorldShape.column_block(h_[i], t_[i], y)


## Hauteur de la colonne d'origine (coordonnées du carré, de -2 à 17).
func hauteur(lx: int, lz: int) -> int:
	return h_[(clampi(lz, -M, SIZE + M - 1) + M) * W + clampi(lx, -M, SIZE + M - 1) + M]


## Colonne sans modification autour : son dessus, et les flancs que la peau ne
## referme pas.
func _column(lx: int, lz: int, i: int) -> void:
	var h := h_[i]
	if h <= 0:
		return
	_face(lx, h - 1, lz, 2, t_[i], true)
	var ci := (lz + 1) * C + lx + 1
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
			_face(lx, y, lz, d, t_[i], true)


func _edited_column(lx: int, lz: int, i: int) -> void:
	var h := h_[i]
	var span: Vector2i = edited_cols[i]
	var lo := mini(mini(h_[i - 1], h_[i + 1]), mini(h_[i - W], h_[i + W]))
	for y in range(maxi(0, mini(mini(lo, h - 1), span.x)), maxi(h, span.y + 1)):
		var id := _id(lx, y, lz)
		if _nat[id] == 0:
			continue
		var pose := ed.has(Vector3i(x0 + lx, y, z0 + lz))
		for d in 6:
			var n := DIRS[d]
			var o := _id(lx + n.x, y + n.y, lz + n.z) if y + n.y >= 0 else Blocks.STONE
			if _nat[o] == 1 or _opaque[o] == 1:
				continue
			# Peau d'origine : le bloc est naturel et la case l'était déjà ouverte.
			_face(lx, y, lz, d, id, not pose and y + n.y >= h_[i + n.x + n.z * W])


## Face `d` du bloc : `nature` si elle fait partie de la peau d'origine (jamais
## de flanc de terre : la roche affleure dans la pente), sinon creusée ou posée
## (couleur du bloc).
func _face(lx: int, y: int, lz: int, d: int, id: int, nature: bool) -> void:
	var ring: Array = RING[d]
	var o0: Vector3i = ring[0]
	var o1: Vector3i = ring[1]
	var o2: Vector3i = ring[2]
	var o3: Vector3i = ring[3]
	var a := _c(lx, y, lz, o0)
	var b := _c(lx, y, lz, o1)
	var c := _c(lx, y, lz, o2)
	var e := _c(lx, y, lz, o3)
	var code := lx | (lz << 4) | (y << 8) | (d << 16)
	var n := (c - a).cross(b - a) + (e - a).cross(c - a)
	var l := n.length()
	if l < 0.002:
		return
	n /= l
	var base := (lz + 1) * C + lx + 1
	var i0 := base + o0.x + o0.z * C
	var i1 := base + o1.x + o1.z * C
	var i2 := base + o2.x + o2.z * C
	var i3 := base + o3.x + o3.z * C
	var hasard := (WorldFeatures.hash2(code, x0 + lx, z0 + lz) & 0xFF) << 24
	# Diagonale : celle qui relie les coins de hauteurs les plus proches.
	var abc := absf(a.y - c.y) <= absf(b.y - e.y)
	if nature:
		if abc:
			_tri(a, b, c, i0, i1, i2, n, d, hasard, code)
			_tri(a, c, e, i0, i2, i3, n, d, hasard, code)
		else:
			_tri(a, b, e, i0, i1, i3, n, d, hasard, code)
			_tri(b, c, e, i1, i2, i3, n, d, hasard, code)
		return
	# Une motte d'herbe entamée reste verte sur ses côtés : pas de flanc de terre.
	var k := _top_col[id] if n.y > STEEP or id == Blocks.GRASS else _side_col[id]
	var c1 := c1_[base]
	var c2 := hasard | (255 << 16)
	var pente := Vector2(1.0 - maxf(n.y, 0.0), 0.5)
	for p: Array in ([[a, b, c], [a, c, e]] if abc else [[a, b, e], [b, c, e]]):
		if (p[2] - p[0]).cross(p[1] - p[0]).length() < 0.002:
			continue
		for v: Vector3 in p:
			pos.append(v)
			nrm.append(n)
			col.append(k)
			uv.append(pente)
			cu0.append(0)
			cu1.append(c1)
			cu2.append(c2)
		cells.append(code)


func _c(lx: int, y: int, lz: int, o: Vector3i) -> Vector3:
	if edited_cols.is_empty():
		return corner(lx + o.x, y + o.y, lz + o.z)
	return corner_cached(lx + o.x, y + o.y, lz + o.z)


func _tri(a: Vector3, b: Vector3, c: Vector3, ia: int, ib: int, ic: int, n: Vector3, d: int, hasard: int, code: int) -> void:
	if (c - a).cross(b - a).length_squared() < 0.000004:
		return
	pos.append(a)
	pos.append(b)
	pos.append(c)
	var na := n_[ia]
	var nb := n_[ib]
	var nc := n_[ic]
	if d != 2:
		na = na.lerp(n, FLANK_BLEND).normalized()
		nb = nb.lerp(n, FLANK_BLEND).normalized()
		nc = nc.lerp(n, FLANK_BLEND).normalized()
	nrm.append(na)
	nrm.append(nb)
	nrm.append(nc)
	col.append(cc_[ia])
	col.append(cc_[ib])
	col.append(cc_[ic])
	uv.append(Vector2(1.0 - na.y, creux_[ia]))
	uv.append(Vector2(1.0 - nb.y, creux_[ib]))
	uv.append(Vector2(1.0 - nc.y, creux_[ic]))
	cu0.append(c0_[ia])
	cu0.append(c0_[ib])
	cu0.append(c0_[ic])
	cu1.append(c1_[ia])
	cu1.append(c1_[ib])
	cu1.append(c1_[ic])
	cu2.append(c2_[ia] | hasard)
	cu2.append(c2_[ib] | hasard)
	cu2.append(c2_[ic] | hasard)
	cells.append(code)


## L'eau dépasse d'une case sous la rive : la ligne d'eau suit la pente.
func _rive(i: int) -> bool:
	var h := h_[i]
	if h < WS.SEA_LEVEL or h > WS.SEA_LEVEL + 1:
		return false
	for k: int in [i - 1, i + 1, i - W, i + W, i - W - 1, i - W + 1, i + W - 1, i + W + 1]:
		if h_[k] < WS.SEA_LEVEL:
			return true
	return false


func _nappe_d_eau(lx: int, lz: int, dx: int, dz: int) -> void:
	var a := Vector3(lx, WS.SEA_LEVEL, lz)
	var b := a + Vector3(dx, 0, dz)
	for p: Vector3 in [a, Vector3(b.x, a.y, a.z), b, a, b, Vector3(a.x, a.y, b.z)]:
		wpos.append(p)


## Toute l'eau du carré : le dessus en grands rectangles (deux triangles au
## large au lieu de deux par bloc) et, autour de ce qu'un joueur a ouvert sous
## l'eau, une face par bloc d'eau découvert, comme le ferait le terrain voxel.
func _eau() -> void:
	var haut := WS.SEA_LEVEL - 1
	var la := PackedByteArray()
	la.resize(SIZE * SIZE)
	for lz in SIZE:
		for lx in SIZE:
			var i := (lz + M) * W + lx + M
			var eau := h_[i] <= haut
			if edited_cols.has(i):
				var dessus := _id(lx, haut + 1, lz)
				eau = _id(lx, haut, lz) == Blocks.WATER and (dessus == Blocks.AIR or _opaque[dessus] == 0)
			la[lz * SIZE + lx] = 1 if eau or (_rive(i) and not ed.has(Vector3i(x0 + lx, haut, z0 + lz))) else 0
	for lz in SIZE:
		for lx in SIZE:
			if la[lz * SIZE + lx] == 0:
				continue
			var dx := 1
			while lx + dx < SIZE and la[lz * SIZE + lx + dx] == 1:
				dx += 1
			var dz := 1
			while lz + dz < SIZE and _rangee(la, lx, lz + dz, dx):
				dz += 1
			for z in range(lz, lz + dz):
				for x in range(lx, lx + dx):
					la[z * SIZE + x] = 0
			_nappe_d_eau(lx, lz, dx, dz)
	for p: Vector3i in ed:
		var c := p - Vector3i(x0, 0, z0)
		if c.x < 0 or c.z < 0 or c.x >= SIZE or c.z >= SIZE or p.y > haut or _opaque[ed[p]] == 1 or ed[p] == Blocks.WATER:
			continue
		for d in 6:
			if _id(c.x + DIRS[d].x, c.y + DIRS[d].y, c.z + DIRS[d].z) == Blocks.WATER:
				var r: Array = RING[d]
				for k: int in [0, 1, 2, 0, 2, 3]:
					wpos.append(Vector3(c + r[k]))


static func _rangee(la: PackedByteArray, lx: int, lz: int, dx: int) -> bool:
	for x in range(lx, lx + dx):
		if la[lz * SIZE + x] == 0:
			return false
	return true


# --- Requêtes ponctuelles -------------------------------------------------------

## Hauteur montrée du sol d'origine en (x, z) (monde), dans ce carré ; NAN si
## la colonne ou une voisine a été modifiée.
func montre_y(x: float, z: float) -> float:
	var fx := x - x0
	var fz := z - z0
	var lx := clampi(floori(fx), 0, SIZE - 1)
	var lz := clampi(floori(fz), 0, SIZE - 1)
	if edited_cols.has((lz + M) * W + lx + M):
		return NAN
	var i := (lz + 1) * C + lx + 1
	var h := h_[(lz + M) * W + lx + M]
	return lerpf(lerpf(_haut(i, h), _haut(i + 1, h), fx - lx), lerpf(_haut(i + C, h), _haut(i + C + 1, h), fx - lx), fz - lz)


## Vrai si le bloc `p` (monde) est du sol d'origine ouvert du côté `d`.
func visable(p: Vector3i, d: Vector3i) -> bool:
	return not ed.has(p) and _nat[_id(p.x - x0, p.y, p.z - z0)] == 1 \
		and _nat[_id(p.x + d.x - x0, p.y, p.z + d.z - z0)] == 0


## Hauteur montrée du sol sous un objet posé dans la case (x, y, z) (monde) :
## milieu du dessus du bloc naturel qui le porte, sinon `y`.
func appui(x: int, y: int, z: int) -> float:
	var lx := x - x0
	var lz := z - z0
	if lx < 0 or lz < 0 or lx >= SIZE or lz >= SIZE or _nat[_id(lx, y - 1, lz)] == 0:
		return y
	return (corner_cached(lx, y, lz).y + corner_cached(lx + 1, y, lz).y + corner_cached(lx, y, lz + 1).y
		+ corner_cached(lx + 1, y, lz + 1).y) * 0.25


func _haut(i: int, h: int) -> float:
	if r_[i] <= 0.0:
		return s_[i]
	return s_[i] - r_[i] + 2.0 * r_[i] * float(h - lo_[i]) / float(hi_[i] - lo_[i])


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
