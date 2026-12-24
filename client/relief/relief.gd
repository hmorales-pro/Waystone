class_name ReliefMesh
extends ShownGround
## Relief naturel sans cubes, prêt à dessiner : un carré de SIZE colonnes du sol
## montré (ShownGround : quels coins, quels triangles), avec ce dont une allure a
## besoin à chaque sommet (voir client/allure/) :
##   NORMAL   normale douce du terrain (facettes : dFdx/dFdy dans le shader)
##   COLOR    couleur moyenne du dessus ; a = lueur (mousse luisante)
##   UV       x = pente (0 plat, 1 vertical), y = creux (0 bosse, 0,5 plan, 1 creux)
##   CUSTOM0  part de herbe, sable, neige, boue (le reste : roche)
##   CUSTOM1  part de forêt, marais, montagne, plage (le reste : plaine, large)
##   CUSTOM2  argile, mousse luisante, genre (0 naturel, 1 creusé ou posé), hasard par face
## Un bloc reste un bloc : une face montrée correspond toujours à une case et à
## un côté (cells).

const SIZE := 16
const STEEP := 0.55 # normale.y sous laquelle un bloc creusé montre son côté
const FLANK_BLEND := 0.45 # part de la normale de la face dans un flanc
## Part d'un bloc dans une couleur de coin (quatre colonnes font 252 sur 255).
const QUART := 63

static var _top_col := PackedColorArray()
static var _side_col := PackedColorArray()
## Poids du dessus par bloc, empaquetés comme CUSTOM0 et CUSTOM2 (quarts).
static var _w0 := PackedInt32Array()
static var _w2 := PackedInt32Array()
static var _w1 := PackedInt32Array() # par biome
## Allure.terrain_cache : toute l'eau du carré est dessinée ici, en nappes.
static var _nappe := false
static var _alleger := false # Allure.finesse_au_loin

var n_ := PackedVector3Array() # normale douce par coin
var creux_ := PackedFloat32Array()
var cc_ := PackedColorArray()
var c0_ := PackedInt32Array()
var c1_ := PackedInt32Array()
var c2_ := PackedInt32Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var cu0 := PackedInt32Array()
var cu1 := PackedInt32Array()
var cu2 := PackedInt32Array()
var wpos := PackedVector3Array()
## Le même dessin, avec ses rangs éloignés (Allure.finesse_au_loin), ou null.
var allege: ImporterMesh
## Ouvrages des joueurs dans ce carré (OuvrageMesh), ou null.
var ouvrage: OuvrageMesh
var usec := 0


static func prepare() -> void:
	prepare_tables()
	if not _w1.is_empty():
		return
	var allure := VisualSettings.allure()
	_nappe = allure.terrain_cache()
	_alleger = allure.finesse_au_loin() > 0.0
	for id in Blocks.COUNT:
		var glow := 1.0 if Blocks.is_emissive(id) else 0.0
		var side := allure.couleur_sol(id, false).srgb_to_linear()
		var top := allure.couleur_sol(id, true).srgb_to_linear()
		side.a = glow
		top.a = glow
		_side_col.append(side)
		_top_col.append(top)
		_w0.append({Blocks.GRASS: QUART, Blocks.SAND: QUART << 8, Blocks.SNOW: QUART << 16, Blocks.MUD: QUART << 24}.get(id, 0))
		_w2.append({Blocks.CLAY: QUART, Blocks.GLOWMOSS: QUART << 8}.get(id, 0))
	for b in Biomes.COUNT:
		_w1.append({Biomes.FOREST: QUART, Biomes.MARSH: QUART << 8, Biomes.MOUNTAINS: QUART << 16,
			Biomes.BEACH: QUART << 24}.get(b, 0))


func build(shape: WorldShape, edits: ChunkEdits, key: Vector2i) -> void:
	var t0 := Time.get_ticks_usec()
	read(shape, edits, key.x * SIZE, key.y * SIZE, SIZE, OuvrageMesh.PORTEE)
	_shade_corners()
	build_faces()
	for lz in SIZE:
		for lx in SIZE:
			var i := (lz + MARGIN) * w + lx + MARGIN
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


## Couleurs, parts de matières, normale douce et creux de chaque coin.
func _shade_corners() -> void:
	var n := c_ * c_
	n_.resize(n)
	creux_.resize(n)
	cc_.resize(n)
	c0_.resize(n)
	c1_.resize(n)
	c2_.resize(n)
	var i := 0
	for cz in c_:
		for cx in c_:
			var a := cz * w + cx
			var b := a + w
			var t0 := t_[a]
			var t1 := t_[a + 1]
			var t2 := t_[b]
			var t3 := t_[b + 1]
			cc_[i] = (_top_col[t0] + _top_col[t1] + _top_col[t2] + _top_col[t3]) * 0.25
			c0_[i] = _w0[t0] + _w0[t1] + _w0[t2] + _w0[t3]
			c2_[i] = _w2[t0] + _w2[t1] + _w2[t2] + _w2[t3]
			c1_[i] = _w1[b_[a]] + _w1[b_[a + 1]] + _w1[b_[b]] + _w1[b_[b + 1]]
			if cx > 0 and cz > 0 and cx < c_ - 1 and cz < c_ - 1:
				var e := s_[i + 1]
				var o := s_[i - 1]
				var s := s_[i + c_]
				var nord := s_[i - c_]
				n_[i] = Vector3(o - e, 2.0, nord - s).normalized()
				creux_[i] = clampf(0.5 + ((e + o + s + nord) * 0.25 - s_[i]) * 0.5, 0.0, 1.0)
			i += 1


## Le triangle de la surface, et ses sommets habillés. `nature` : peau d'origine
## (couleurs mêlées des colonnes, jamais de flanc de terre : la roche affleure
## dans la pente) ; sinon creusé ou posé (couleur du bloc).
func _tri(p: Vector3, q: Vector3, r: Vector3, ip: int, iq: int, ir: int, n: Vector3, bloc: int,
		nature: bool, code: int) -> bool:
	if not super(p, q, r, ip, iq, ir, n, bloc, nature, code):
		return false
	var hasard := (WorldFeatures.hash2(code, x0 + (code & 15), z0 + ((code >> 4) & 15)) & 0xFF) << 24
	if not nature:
		# Une motte d'herbe entamée reste verte sur ses côtés : pas de flanc de terre.
		var k := _top_col[bloc] if n.y > STEEP or bloc == Blocks.GRASS else _side_col[bloc]
		var pente := Vector2(1.0 - maxf(n.y, 0.0), 0.5)
		var base := (((code >> 4) & 15) + 1) * c_ + (code & 15) + 1
		for v in 3:
			nrm.append(n)
			col.append(k)
			uv.append(pente)
			cu0.append(0)
			cu1.append(c1_[base])
			cu2.append(hasard | (255 << 16))
		return true
	var na := n_[ip]
	var nb := n_[iq]
	var nc := n_[ir]
	if code >> 16 != UP:
		na = na.lerp(n, FLANK_BLEND).normalized()
		nb = nb.lerp(n, FLANK_BLEND).normalized()
		nc = nc.lerp(n, FLANK_BLEND).normalized()
	nrm.append(na)
	nrm.append(nb)
	nrm.append(nc)
	col.append(cc_[ip])
	col.append(cc_[iq])
	col.append(cc_[ir])
	uv.append(Vector2(1.0 - na.y, creux_[ip]))
	uv.append(Vector2(1.0 - nb.y, creux_[iq]))
	uv.append(Vector2(1.0 - nc.y, creux_[ir]))
	cu0.append(c0_[ip])
	cu0.append(c0_[iq])
	cu0.append(c0_[ir])
	cu1.append(c1_[ip])
	cu1.append(c1_[iq])
	cu1.append(c1_[ir])
	cu2.append(c2_[ip] | hasard)
	cu2.append(c2_[iq] | hasard)
	cu2.append(c2_[ir] | hasard)
	return true


## L'eau dépasse d'une case sous la rive : la ligne d'eau suit la pente.
func _rive(i: int) -> bool:
	var h := h_[i]
	if h < WS.SEA_LEVEL or h > WS.SEA_LEVEL + 1:
		return false
	for k: int in [i - 1, i + 1, i - w, i + w, i - w - 1, i - w + 1, i + w - 1, i + w + 1]:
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
			var i := (lz + MARGIN) * w + lx + MARGIN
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
