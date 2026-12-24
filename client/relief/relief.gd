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
## Le minerai (Blocks.ore_color : le charbon) se montre à part, en éclats posés
## exactement là où le viseur le trouve (_eclats) : la peau du sol ne connaît que
## le bloc du dessus de chaque colonne, elle le peindrait comme la roche.
## Un bloc reste un bloc : une face montrée correspond toujours à une case et à
## un côté (cells).

const SIZE := 16
const STEEP := 0.55 # normale.y sous laquelle un bloc creusé montre son côté
const FLANK_BLEND := 0.45 # part de la normale de la face dans un flanc
## Part d'un bloc dans une couleur de coin (quatre colonnes font 252 sur 255).
const QUART := 63
## Éclats de minerai : part de la face qu'ils couvrent (du milieu vers le bord ;
## un peu plus que la face : ils se voient de loin), saillie (blocs), écart de
## teinte d'une facette à l'autre, et surface (blocs carrés) sous laquelle un
## morceau de face n'en porte pas.
const ECLAT_BORD := Vector2(0.85, 1.2)
const ECLAT_SAILLIE := Vector2(0.12, 0.28)
const ECLAT_TEINTE := 0.55
const ECLAT_AIRE_MIN := 0.04

static var _top_col := PackedColorArray()
static var _side_col := PackedColorArray()
## Poids du dessus par bloc, empaquetés comme CUSTOM0 et CUSTOM2 (quarts).
static var _w0 := PackedInt32Array()
static var _w2 := PackedInt32Array()
static var _w1 := PackedInt32Array() # par biome
static var _ore := PackedColorArray() # couleur du minerai par bloc (a = 0 : aucun)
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
## Minerai d'origine par colonne (lx | lz << 4 -> y du bas, y du haut exclu), et
## ses éclats : triangles, normales et couleurs du dessin.
var minerai := {}
var eclat_pos := PackedVector3Array()
var eclat_nrm := PackedVector3Array()
var eclat_col := PackedColorArray()
## Case de grille que montre chaque triangle d'éclat (repère du carré).
var eclat_cases: Array[Vector3i] = []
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
		_ore.append(Blocks.ore_color(id).srgb_to_linear())
		_w2.append({Blocks.CLAY: QUART, Blocks.GLOWMOSS: QUART << 8}.get(id, 0))
	for b in Biomes.COUNT:
		_w1.append({Biomes.FOREST: QUART, Biomes.MARSH: QUART << 8, Biomes.MOUNTAINS: QUART << 16,
			Biomes.BEACH: QUART << 24}.get(b, 0))


func build(shape: WorldShape, edits: ChunkEdits, key: Vector2i) -> void:
	var t0 := Time.get_ticks_usec()
	read(shape, edits, key.x * SIZE, key.y * SIZE, SIZE, OuvrageMesh.PORTEE)
	_shade_corners()
	_lire_minerai(shape)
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


## Les éclats de minerai, au même format (peints comme un bloc posé).
func tableaux_eclats() -> Array:
	var n := eclat_pos.size()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = eclat_pos
	a[Mesh.ARRAY_NORMAL] = eclat_nrm
	a[Mesh.ARRAY_COLOR] = eclat_col
	var plats := PackedVector2Array()
	plats.resize(n)
	plats.fill(Vector2(1.0, 0.5))
	a[Mesh.ARRAY_TEX_UV] = plats
	var rien := PackedInt32Array()
	rien.resize(n)
	a[Mesh.ARRAY_CUSTOM0] = rien.to_byte_array()
	a[Mesh.ARRAY_CUSTOM1] = rien.to_byte_array()
	rien.fill(255 << 16)
	a[Mesh.ARRAY_CUSTOM2] = rien.to_byte_array()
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
	eclat_pos = PackedVector3Array()
	eclat_nrm = PackedVector3Array()
	eclat_col = PackedColorArray()
	eclat_cases.clear()


## Minerai d'origine des colonnes du carré (WorldFeatures : un gisement tient
## dans sa cellule, et les cellules dans le carré).
func _lire_minerai(shape: WorldShape) -> void:
	for cz in range(WorldFeatures.cell_of(z0, WS.ORE_CELL), WorldFeatures.cell_of(z0 + SIZE - 1, WS.ORE_CELL) + 1):
		for cx in range(WorldFeatures.cell_of(x0, WS.ORE_CELL), WorldFeatures.cell_of(x0 + SIZE - 1, WS.ORE_CELL) + 1):
			var gisement := WorldFeatures.ore_cell(shape, cx, cz)
			var r := gisement.z
			if r == 0:
				continue
			for lz in range(maxi(gisement.y - r - z0, 0), mini(gisement.y + r - z0, SIZE - 1) + 1):
				for lx in range(maxi(gisement.x - r - x0, 0), mini(gisement.x + r - x0, SIZE - 1) + 1):
					var i := (lz + MARGIN) * w + lx + MARGIN
					var tranche := WorldFeatures.ore_span_in(gisement, x0 + lx, z0 + lz, h_[i], b_[i], t_[i])
					if tranche != WorldFeatures.EMPTY_ORE:
						minerai[lx | (lz << 4)] = tranche


## Bloc de la case (repère du carré), minerai d'origine compris.
func bloc_vrai(c: Vector3i) -> int:
	var id := _id(c.x, c.y, c.z)
	if id == Blocks.STONE and not ed.has(c + Vector3i(x0, 0, z0)):
		var tranche: Vector2i = minerai.get(c.x | (c.z << 4), WorldFeatures.EMPTY_ORE)
		if c.y >= tranche.x and c.y < tranche.y:
			return Blocks.COAL_ORE
	return id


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
	if not minerai.is_empty() and minerai.has(code & 0xFF):
		if nature and code >> 16 == UP:
			_eclats_de_peau(p, q, r, n, code)
		else:
			bloc = bloc_vrai(Vector3i(code & 15, (code >> 8) & 0xFF, (code >> 4) & 15))
	if _ore[bloc].a > 0.0:
		_eclats(PackedVector3Array([p, q, r]), n, bloc, Vector3i(code & 15, (code >> 8) & 0xFF, (code >> 4) & 15))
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


## Le minerai qu'une pente d'origine découvre : une seule face y couvre plusieurs
## blocs, chacun a sa part, à sa hauteur (case_visee).
func _eclats_de_peau(p: Vector3, q: Vector3, r: Vector3, n: Vector3, code: int) -> void:
	var tranche: Vector2i = minerai[code & 0xFF]
	var haut := (code >> 8) & 0xFF
	var bas := maxi(tranche.x, floori(minf(p.y, minf(q.y, r.y))))
	for y in range(bas, mini(tranche.y, haut)):
		var c := Vector3i(code & 15, y, (code >> 4) & 15)
		var id := bloc_vrai(c)
		if _ore[id].a <= 0.0:
			continue
		var part := _entre(PackedVector3Array([p, q, r]), y, y + 1)
		if part.size() < 3:
			continue
		var milieu := _milieu(part)
		if case_visee(code, milieu, n)[0] == c:
			_eclats(part, n, id, c)


## Un éclat de minerai sur le morceau de face `part` (plan, de normale `n`) du
## bloc `id` : une pierre à facettes, noire, qui sort un peu de la roche.
func _eclats(part: PackedVector3Array, n: Vector3, id: int, c: Vector3i) -> void:
	var milieu := _milieu(part)
	var aire := 0.0
	for k in part.size():
		aire += (part[k] - milieu).cross(part[(k + 1) % part.size()] - milieu).length() * 0.5
	if aire < ECLAT_AIRE_MIN:
		return
	var tirage := WorldFeatures.hash2(c.y * 8 + eclat_pos.size() % 8, x0 + c.x, z0 + c.z)
	var sommet := milieu + n * lerpf(ECLAT_SAILLIE.x, ECLAT_SAILLIE.y, (tirage & 0xFF) / 255.0)
	var bord := PackedVector3Array()
	for k in part.size():
		# Deux points par côté : un contour cassé, jamais un carré.
		for u: float in [0.0, 0.5]:
			tirage = WorldFeatures.hash2(tirage, k, int(u * 2.0))
			var a := part[k].lerp(part[(k + 1) % part.size()], u)
			bord.append(milieu + (a - milieu) * lerpf(ECLAT_BORD.x, ECLAT_BORD.y, (tirage & 0xFF) / 255.0) + n * 0.01)
	for k in bord.size():
		var a := bord[k]
		var b := bord[(k + 1) % bord.size()]
		var facette := (b - sommet).cross(a - sommet).normalized()
		if facette.dot(n) < 0.0:
			facette = -facette
			var t := a
			a = b
			b = t
		tirage = WorldFeatures.hash2(tirage, k, 7)
		var teinte := _ore[id] * (1.0 + ((tirage & 0xFF) / 255.0 - 0.4) * ECLAT_TEINTE * 2.0)
		teinte.a = 0.0
		for v: Vector3 in [sommet, a, b]:
			eclat_pos.append(v)
			eclat_nrm.append(facette)
			eclat_col.append(teinte)
		eclat_cases.append(c)


static func _milieu(part: PackedVector3Array) -> Vector3:
	var out := Vector3.ZERO
	for v in part:
		out += v
	return out / part.size()


## Part du polygone `poly` entre les hauteurs `bas` et `haut`.
static func _entre(poly: PackedVector3Array, bas: float, haut: float) -> PackedVector3Array:
	for coupe: Vector2 in [Vector2(1.0, bas), Vector2(-1.0, -haut)]:
		var out := PackedVector3Array()
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			var da := a.y * coupe.x - coupe.y
			var db := b.y * coupe.x - coupe.y
			if da >= 0.0:
				out.append(a)
			if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
				out.append(a.lerp(b, da / (da - db)))
		poly = out
	return poly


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


## Bloc visé au point `point` (repère du carré ou monde pour y), de normale
## `normal`, de la face `code` (cells) : [sa case dans le carré, le côté touché].
## Dans une pente raide, une seule face couvre plusieurs blocs : celui qu'on vise
## est à la hauteur du point touché, ouvert sur le côté.
func case_visee(code: int, point: Vector3, normal: Vector3) -> Array[Vector3i]:
	var cell := Vector3i(code & 15, (code >> 8) & 0xFF, (code >> 4) & 15)
	var side := DIRS[code >> 16]
	if side == Vector3i.UP:
		var top := cell
		var best := normal.y * 0.5
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var low := hauteur(top.x + d.x, top.z + d.z)
			var y := maxi(floori(point.y), low)
			var facing := normal.dot(Vector3(d))
			if y < top.y and facing > best and visable(Vector3i(x0 + top.x, y, z0 + top.z), d):
				best = facing
				side = d
				cell = Vector3i(top.x, y, top.z)
	return [cell, side]


## Hauteur montrée du sol sous un objet posé dans la case (x, y, z) (monde) :
## milieu du dessus du bloc naturel qui le porte, sinon `y`.
func appui(x: int, y: int, z: int) -> float:
	var lx := x - x0
	var lz := z - z0
	if lx < 0 or lz < 0 or lx >= SIZE or lz >= SIZE or _nat[_id(lx, y - 1, lz)] == 0:
		return y
	return (corner_cached(lx, y, lz).y + corner_cached(lx + 1, y, lz).y + corner_cached(lx, y, lz + 1).y
		+ corner_cached(lx + 1, y, lz + 1).y) * 0.25
