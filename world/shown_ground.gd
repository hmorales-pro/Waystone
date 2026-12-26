class_name ShownGround
extends RefCounted
## Le sol MONTRÉ : la même surface que celle des blocs (une face entre un bloc
## plein et une case ouverte), mais chaque COIN de la grille est déplacé. C'est
## la SEULE définition de cette surface : l'affichage et les collisions
## (ReliefMesh en hérite et n'ajoute que les couleurs), le relevé des chutes du
## serveur, les pieds des bêtes et des autres joueurs la lisent ici, jamais
## ailleurs (World.shown_floor).
##
## Fonction pure de la seed, des modifications (ChunkEdits) et des coordonnées :
## ni nœud, ni état partagé modifiable (calculée aussi dans des threads). Elle ne
## décide de rien d'autre : blocs, visée, zones, sauvegardes et bêtes restent sur
## la grille, et le relief lui-même ne change pas (WORLDGEN_VERSION).
##
## Règles des coins, pour une verticale (cx, cz) entourée de quatre colonnes de
## hauteurs lo à hi :
## - sol d'origine : tous les coins de lo à hi vont à la même hauteur, la moyenne
##   des hauteurs non arrondies : une marche devient une pente ;
## - loin de la peau (galeries, tours) : le décalage s'éteint en quelques blocs,
##   assez lentement pour qu'un passage de deux blocs laisse passer le Passeur ;
## - falaise ENTAMÉE par un joueur (hi - lo de STEPS_FROM ou plus) : ses coins
##   reprennent leurs étages, chaque bloc se voit et se creuse ;
## - sous un toit POSÉ (ou au-dessus d'un plancher, sous la terre) : le sol
##   reprend la grille ; une maison de deux blocs de haut reste habitable sur une
##   pente. Dehors, autour d'un mur, d'un feu ou d'une lanterne, il ne bouge pas ;
## - coin d'un ouvrage (planches, briques, verre…) : exactement sur la grille.

## Colonnes lues de chaque côté de la fenêtre.
const MARGIN := 2
const FADE := 0.25 # part de déplacement perdue par bloc hors de la peau
## Ce qu'un passage peut perdre par bloc de hauteur (sinon le décalage
## s'éteindrait trop vite et le plafond toucherait la tête du joueur).
const SQUEEZE_PER_BLOCK := 0.1
const JITTER := 0.44 # largeur du décalage horizontal (± la moitié)
const DEEP_JITTER := 0.3 # sa part gardée sous terre et là où un joueur est passé
const NET := 0.8 # arrondi des coins saillants (creusé, posé)
const STEPS_FROM := 2
## Hauteur libre (blocs) jusqu'où un toit ou un plancher posé rend sa grille au
## sol naturel d'en face : au-delà, le décalage ne gêne plus personne.
const ROOM := 4
## Un pan creusé n'est plus un sol, à aucune hauteur, sous cette normale.y
## (presque un mur). Rien à voir avec la pente où l'on tient : Foothold.is_steep.
const FLOOR_MIN_NORMAL := 0.2
## Marge (degrés) sur la pente où l'on tient, comme le moteur physique.
const STEEP_MARGIN := 0.6
const THIN := 0.002 # longueur de normale (deux fois l'aire) sous laquelle une face est nulle
const EDGE := 0.0001 # tolérance sur le bord d'un triangle

const DIRS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
const UP := 2 # indice de Vector3i.UP dans DIRS
# Coins de chaque face, dans l'ordre des aiguilles d'une montre vue de dehors.
const RING := [
	[Vector3i(1, 0, 0), Vector3i(1, 0, 1), Vector3i(1, 1, 1), Vector3i(1, 1, 0)],
	[Vector3i(0, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 1, 1), Vector3i(0, 0, 1)],
	[Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(1, 1, 1), Vector3i(0, 1, 1)],
	[Vector3i(0, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(1, 0, 0)],
	[Vector3i(0, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1), Vector3i(1, 0, 1)],
	[Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(1, 1, 0), Vector3i(0, 1, 0)],
]
## Colonnes où chercher un point : la sienne d'abord (le plus souvent la bonne).
const NEAR: Array[Vector2i] = [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1),
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]

## Pan du sol montré qui porte un point : sa hauteur là, sa normale, le bloc
## dont il est une face, et si c'est celle du dessus.
class Foothold:
	var y := 0.0
	var normal := Vector3.UP
	var cell := Vector3i.ZERO
	var is_top := true

	## Vrai si le Passeur ne tient pas sur ce pan : plus raide que
	## WS.RELIEF_FLOOR_ANGLE (Player.floor_max_angle), il y glisse en tombant.
	func is_steep() -> bool:
		return rad_to_deg(acos(clampf(normal.y, -1.0, 1.0))) > WS.RELIEF_FLOOR_ANGLE + STEEP_MARGIN


## Par bloc : du sol naturel (montré ici), cache la face d'un voisin, plein.
static var _nat := PackedByteArray()
static var _opaque := PackedByteArray()
## Ce qui cache la face du sol contre lui : l'opaque, sauf une pierre habillée et
## son socle (réglages `dress`, `dress_base`), dessinés plus étroits que leurs blocs, et
## un lit (`home`), sur ses pieds : on voit l'herbe dessous, et la paroi derrière.
static var _hides := PackedByteArray()
static var _solid := PackedByteArray()
static var _net := PackedVector3Array()

## Coin de la fenêtre (monde), son côté, et colonnes et coins par rangée.
var x0 := 0
var z0 := 0
var size := 0
var w := 0
var c_ := 0
var _draw_seed := 0
var h_ := PackedInt32Array()
var v_ := PackedFloat32Array() # hauteur non arrondie
var t_ := PackedInt32Array() # bloc du dessus
var b_ := PackedInt32Array() # contrée
var lo_ := PackedInt32Array()
var hi_ := PackedInt32Array()
var s_ := PackedFloat32Array()
var jx_ := PackedFloat32Array()
var jz_ := PackedFloat32Array()
## Par coin : une modification le touche ; il a repris sa grille.
var touched_ := PackedByteArray()
var steps_ := PackedByteArray()
var snap := {}
## Modifications des colonnes lues (id montré).
var ed := {}
## Colonnes à une case d'une modification : plus basse et plus haute (y).
var edited_cols := {}
var cache := {}
## Triangles, dans le repère de la fenêtre (y : monde), rangés par colonne :
## ceux de la colonne c vont de starts[c] à starts[c + 1].
var pos := PackedVector3Array()
var cells := PackedInt32Array() # une par triangle : x | z << 4 | y << 8 | côté << 16
var starts := PackedInt32Array()


static func prepare_tables() -> void:
	if not _nat.is_empty():
		return
	var nat := PackedByteArray()
	for id in Blocks.COUNT:
		var def := Blocks.get_def(id)
		var solid: bool = def["solid"]
		nat.append(1 if solid and Blocks.look_of(id) == Blocks.LOOK_NATURAL and id != Blocks.LOG else 0)
		_solid.append(1 if solid else 0)
		# Ce qui n'emplit pas sa case (feuilles, tronc, lanterne, feu, établi, totem)
		# ne cache rien du sol.
		_opaque.append(1 if solid and not def["transparent"] and not Blocks.is_carved(id)
			and not id in [Blocks.LEAVES, Blocks.LOG, Blocks.LANTERN, Blocks.CAMPFIRE] else 0)
		_hides.append(1 if _opaque[id] == 1 and Blocks.dress_of(id).is_empty() and not Blocks.is_dress_base(id)
			and not Blocks.is_home(id) else 0)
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


## Vrai pour un bloc de sol naturel : montré et touché par sa surface déplacée,
## jamais par son cube.
static func is_relief(id: int) -> bool:
	prepare_tables()
	return id >= 0 and id < _nat.size() and _nat[id] == 1


## Décalage horizontal de la verticale (cx, cz), tiré de `draw_seed` (celle du
## sol montré de ce monde : WS.SHOWN_SALT).
static func jitter(draw_seed: int, cx: int, cz: int) -> Vector2:
	var h := WorldFeatures.hash2(draw_seed, cx, cz)
	return Vector2(float(h & 0xFF) / 255.0 - 0.5, float((h >> 9) & 0xFF) / 255.0 - 0.5) * JITTER


# --- Construction ----------------------------------------------------------------

## Lit les colonnes et les modifications (`edits` nul : sol d'origine) de la
## fenêtre de `p_size` colonnes de côté au coin (ox, oz), et place ses coins.
## `far` : garde aussi les modifications jusqu'à cette distance (affichage).
func read(shape: WorldShape, edits: ChunkEdits, ox: int, oz: int, p_size: int, far := MARGIN) -> void:
	x0 = ox
	z0 = oz
	size = p_size
	w = size + 2 * MARGIN
	c_ = size + 3
	_draw_seed = WorldShape.derive_seed(shape.world_seed, WS.SHOWN_SALT)
	var n := w * w
	h_.resize(n)
	v_.resize(n)
	t_.resize(n)
	b_.resize(n)
	var i := 0
	for lz in w:
		for lx in w:
			var c := shape.column_f(x0 - MARGIN + lx, z0 - MARGIN + lz)
			h_[i] = int(c.x)
			v_[i] = c.x + c.w
			b_[i] = int(c.y)
			t_[i] = int(c.z)
			i += 1
	_place_corners()
	if edits != null:
		ed = edits.collect_columns(Vector2i(x0 - far, z0 - far), Vector2i(x0 + size - 1 + far, z0 + size - 1 + far))
		for p: Vector3i in ed:
			_read_edit(p, ed[p])


func _place_corners() -> void:
	var n := c_ * c_
	lo_.resize(n)
	hi_.resize(n)
	s_.resize(n)
	jx_.resize(n)
	jz_.resize(n)
	touched_.resize(n)
	steps_.resize(n)
	var i := 0
	for cz in c_:
		for cx in c_:
			var a := cz * w + cx
			var b := a + w
			lo_[i] = mini(mini(h_[a], h_[a + 1]), mini(h_[b], h_[b + 1]))
			hi_[i] = maxi(maxi(h_[a], h_[a + 1]), maxi(h_[b], h_[b + 1]))
			s_[i] = (v_[a] + v_[a + 1] + v_[b] + v_[b + 1]) * 0.25 - WS.RELIEF_HALF_STEP
			var j := jitter(_draw_seed, x0 - 1 + cx, z0 - 1 + cz)
			jx_[i] = j.x
			jz_[i] = j.y
			i += 1


## Ce que la modification `p` (bloc `id`) change aux coins qui la touchent.
func _read_edit(p: Vector3i, id: int) -> void:
	var lx := p.x - x0
	var lz := p.z - z0
	if lx < -MARGIN or lz < -MARGIN or lx >= size + MARGIN or lz >= size + MARGIN:
		return
	var dug := p.y < h_[(lz + MARGIN) * w + lx + MARGIN]
	var placed := _solid[id] == 1 and (not dug or _nat[id] == 0)
	var indoors := placed and _makes_room(lx, p.y, lz)
	# Une branche coupée, un feu ou une lanterne sur l'herbe ne changent rien au sol.
	if dug or indoors or placed and (_nat[id] == 1 or _opaque[id] == 1 or id == Blocks.GLASS):
		for k in 4:
			var cx := lx + 1 + (k & 1)
			var cz := lz + 1 + (k >> 1)
			if cx < 0 or cz < 0 or cx >= c_ or cz >= c_:
				continue
			var i := cz * c_ + cx
			var lo := lo_[i]
			var hi := hi_[i]
			touched_[i] = 1
			if indoors or hi - lo >= STEPS_FROM and p.y >= lo - 1 and p.y <= hi + 1:
				steps_[i] = 1
	if lx < -1 or lz < -1 or lx > size or lz > size:
		return
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var k := (lz + dz + MARGIN) * w + lx + dx + MARGIN
			var r: Vector2i = edited_cols.get(k, Vector2i(100000, -1))
			edited_cols[k] = Vector2i(mini(r.x, p.y - 1), maxi(r.y, p.y + 1))
	if _opaque[id] == 1 and _nat[id] == 0 or id == Blocks.GLASS:
		for k in 8:
			snap[p + Vector3i(k & 1, (k >> 1) & 1, k >> 2)] = true


## Vrai si le bloc posé à la hauteur `y` ferme une pièce avec le sol naturel :
## son toit (de l'air dessous, puis du sol naturel à ROOM cases au plus) ou son
## plancher (de l'air dessus, puis un plafond naturel).
func _makes_room(lx: int, y: int, lz: int) -> bool:
	for way: int in [-1, 1]:
		if _solid[_id(lx, y + way, lz)] == 1:
			continue
		for n in range(2, ROOM + 2):
			var next := _id(lx, y + way * n, lz) if y + way * n >= 0 else Blocks.STONE
			if _solid[next] == 1:
				if _nat[next] == 1:
					return true
				break
	return false


## Pose les triangles des colonnes de la fenêtre.
func build_faces() -> void:
	starts.resize(size * size + 1)
	var c := 0
	for lz in size:
		for lx in size:
			starts[c] = cells.size()
			c += 1
			var i := (lz + MARGIN) * w + lx + MARGIN
			if edited_cols.has(i):
				_edited_column(lx, lz, i)
			elif h_[i] > 0:
				# Sans modification autour, la peau referme les flancs : il ne
				# reste que le dessus.
				_face(lx, h_[i] - 1, lz, UP, t_[i], true)
	starts[c] = cells.size()


func _edited_column(lx: int, lz: int, i: int) -> void:
	var h := h_[i]
	var span: Vector2i = edited_cols[i]
	var lo := mini(mini(h_[i - 1], h_[i + 1]), mini(h_[i - w], h_[i + w]))
	for y in range(maxi(0, mini(mini(lo, h - 1), span.x)), maxi(h, span.y + 1)):
		var id := _id(lx, y, lz)
		if _nat[id] == 0:
			continue
		var pose := ed.has(Vector3i(x0 + lx, y, z0 + lz))
		for d in 6:
			var n := DIRS[d]
			var o := _id(lx + n.x, y + n.y, lz + n.z) if y + n.y >= 0 else Blocks.STONE
			if _nat[o] == 1 or _hides[o] == 1:
				continue
			# Peau d'origine : le bloc est naturel et la case l'était déjà ouverte.
			_face(lx, y, lz, d, id, not pose and y + n.y >= h_[i + n.x + n.z * w])


## Face `d` du bloc : `nature` si elle fait partie de la peau d'origine, sinon
## creusée ou posée.
func _face(lx: int, y: int, lz: int, d: int, id: int, nature: bool) -> void:
	var ring: Array = RING[d]
	var o0: Vector3i = ring[0]
	var o1: Vector3i = ring[1]
	var o2: Vector3i = ring[2]
	var o3: Vector3i = ring[3]
	var p0 := _c(lx, y, lz, o0)
	var p1 := _c(lx, y, lz, o1)
	var p2 := _c(lx, y, lz, o2)
	var p3 := _c(lx, y, lz, o3)
	var n := (p2 - p0).cross(p1 - p0) + (p3 - p0).cross(p2 - p0)
	var l := n.length()
	if l < THIN:
		return
	n /= l
	var base := (lz + 1) * c_ + lx + 1
	var i0 := base + o0.x + o0.z * c_
	var i1 := base + o1.x + o1.z * c_
	var i2 := base + o2.x + o2.z * c_
	var i3 := base + o3.x + o3.z * c_
	var code := lx | (lz << 4) | (y << 8) | (d << 16)
	# Diagonale : celle qui relie les coins de hauteurs les plus proches.
	if absf(p0.y - p2.y) <= absf(p1.y - p3.y):
		_tri(p0, p1, p2, i0, i1, i2, n, id, nature, code)
		_tri(p0, p2, p3, i0, i2, i3, n, id, nature, code)
	else:
		_tri(p0, p1, p3, i0, i1, i3, n, id, nature, code)
		_tri(p1, p2, p3, i1, i2, i3, n, id, nature, code)


## Un triangle de la surface (ReliefMesh y ajoute ce dont le dessin a besoin).
func _tri(p: Vector3, q: Vector3, r: Vector3, _ip: int, _iq: int, _ir: int, _n: Vector3, _bloc: int,
		_nature: bool, code: int) -> bool:
	if (r - p).cross(q - p).length() < THIN:
		return false
	pos.append(p)
	pos.append(q)
	pos.append(r)
	cells.append(code)
	return true


func _c(lx: int, y: int, lz: int, o: Vector3i) -> Vector3:
	if edited_cols.is_empty():
		return corner(lx + o.x, y + o.y, lz + o.z)
	return corner_cached(lx + o.x, y + o.y, lz + o.z)


## Comme corner(), gardé en mémoire (fenêtres modifiées : un coin sert à 8 cases).
func corner_cached(cx: int, cy: int, cz: int) -> Vector3:
	var k := (cx + 1) | ((cz + 1) << 5) | (cy << 10)
	var v: Variant = cache.get(k)
	if v == null:
		v = corner(cx, cy, cz)
		cache[k] = v
	return v


## Hauteur montrée du sol sous un objet posé dans la case (x, y, z) (monde) :
## milieu du dessus du bloc naturel qui le porte, sinon `y`.
func appui(x: int, y: int, z: int) -> float:
	var lx := x - x0
	var lz := z - z0
	if lx < 0 or lz < 0 or lx >= size or lz >= size or _nat[_id(lx, y - 1, lz)] == 0:
		return y
	return (corner_cached(lx, y, lz).y + corner_cached(lx + 1, y, lz).y + corner_cached(lx, y, lz + 1).y
		+ corner_cached(lx + 1, y, lz + 1).y) * 0.25


## Le plus bas de ce même sol : sur une pente, un pied qui s'arrêterait à `appui`
## laisserait voir le jour du côté d'en bas.
func appui_bas(x: int, y: int, z: int) -> float:
	var lx := x - x0
	var lz := z - z0
	if lx < 0 or lz < 0 or lx >= size or lz >= size or _nat[_id(lx, y - 1, lz)] == 0:
		return y
	return minf(minf(corner_cached(lx, y, lz).y, corner_cached(lx + 1, y, lz).y), minf(corner_cached(lx, y, lz + 1).y, corner_cached(lx + 1, y, lz + 1).y))


## Coin (cx, cy, cz) déplacé, dans le repère de la fenêtre (y : monde).
func corner(cx: int, cy: int, cz: int) -> Vector3:
	if not snap.is_empty() and snap.has(Vector3i(x0 + cx, cy, z0 + cz)):
		return Vector3(cx, cy, cz)
	var i := (cz + 1) * c_ + cx + 1
	var off := 0.0
	if steps_[i] == 0:
		var s := s_[i]
		if cy >= lo_[i] and cy <= hi_[i]:
			var k := 1.0 if touched_[i] == 0 else DEEP_JITTER
			return Vector3(cx + jx_[i] * k, s, cz + jz_[i] * k)
		if cy > hi_[i]:
			off = _fade(s - hi_[i], cy - hi_[i], s > hi_[i])
		else:
			off = _fade(s - lo_[i], lo_[i] - cy, s < lo_[i])
	var m := 0
	for b in 8:
		if _nat[_id(cx - 1 + (b & 1), cy - 1 + ((b >> 1) & 1), cz - 1 + (b >> 2))] == 1:
			m |= 1 << b
	var net := _net[m] * NET
	return Vector3(cx + jx_[i] * DEEP_JITTER + net.x, cy + off + net.y, cz + jz_[i] * DEEP_JITTER + net.z)


## Décalage `d` de la peau, à `n` blocs d'elle ; `squeezes` : il resserre les
## passages (sol relevé plus que le plafond, ou plafond abaissé plus que le
## sol) : il s'éteint alors assez lentement pour les laisser ouverts.
static func _fade(d: float, n: int, squeezes: bool) -> float:
	var f := FADE
	if squeezes:
		f = minf(FADE, SQUEEZE_PER_BLOCK / absf(d))
	return d * maxf(0.0, 1.0 - n * f)


## Bloc de la case, dans le repère de la fenêtre (de -MARGIN à size + MARGIN - 1 ;
## sans les arbres d'origine).
func _id(lx: int, y: int, lz: int) -> int:
	if not ed.is_empty():
		var e: int = ed.get(Vector3i(x0 + lx, y, z0 + lz), -1)
		if e >= 0:
			return e
	var i := (lz + MARGIN) * w + lx + MARGIN
	return WorldShape.column_block(h_[i], t_[i], y)


# --- Requêtes --------------------------------------------------------------------

## Hauteur de la colonne d'origine (repère de la fenêtre).
func hauteur(lx: int, lz: int) -> int:
	return h_[(clampi(lz, -MARGIN, size + MARGIN - 1) + MARGIN) * w + clampi(lx, -MARGIN, size + MARGIN - 1) + MARGIN]


## Hauteur montrée du sol naturel à la verticale de (x, z) (monde) : le pan le
## plus haut qui ne dépasse pas `y_max`, parmi les colonnes de cette fenêtre ;
## NAN s'il n'y en a pas. Un coin déplacé peut faire déborder un pan chez la
## colonne voisine : près du bord, interroger aussi les fenêtres voisines
## (World.shown_floor le fait).
func floor_below(x: float, z: float, y_max: float) -> float:
	var t := _find_below(x, z, y_max)
	return NAN if t < 0 else _height_in(t, x - x0, z - z0)


## Comme floor_below, avec la pente et le bloc de ce pan ; null s'il n'y en a pas.
func foothold(x: float, z: float, y_max: float) -> Foothold:
	var t := _find_below(x, z, y_max)
	if t < 0:
		return null
	var out := Foothold.new()
	out.y = _height_in(t, x - x0, z - z0)
	out.normal = (pos[t * 3 + 2] - pos[t * 3]).cross(pos[t * 3 + 1] - pos[t * 3]).normalized()
	var code := cells[t]
	out.cell = Vector3i(x0 + (code & 15), (code >> 8) & 0xFF, z0 + ((code >> 4) & 15))
	out.is_top = code >> 16 == UP
	return out


## Triangle qui porte (x, z) sous `y_max`, le plus haut ; -1 s'il n'y en a pas.
func _find_below(x: float, z: float, y_max: float) -> int:
	var fx := x - x0
	var fz := z - z0
	var cx := floori(fx)
	var cz := floori(fz)
	var best := -1
	var best_y := -INF
	for near in NEAR:
		var lx := cx + near.x
		var lz := cz + near.y
		if lx < 0 or lz < 0 or lx >= size or lz >= size:
			continue
		var c := lz * size + lx
		for t in range(starts[c], starts[c + 1]):
			var y := _height_in(t, fx, fz)
			if is_nan(y) or y > y_max or y <= best_y:
				continue
			if edited_cols.is_empty():
				return t # sol d'origine : un seul pan par point
			best = t
			best_y = y
	return best


## Hauteur du triangle `t` en (fx, fz) (repère de la fenêtre), NAN hors de lui
## ou s'il ne porte pas les pieds (mur, plafond).
func _height_in(t: int, fx: float, fz: float) -> float:
	var p := pos[t * 3]
	var q := pos[t * 3 + 1]
	var r := pos[t * 3 + 2]
	var qx := q.x - p.x
	var qz := q.z - p.z
	var rx := r.x - p.x
	var rz := r.z - p.z
	var area := rz * qx - rx * qz # composante y de la normale (vers le haut : positive)
	if area < THIN:
		return NAN
	var dx := fx - p.x
	var dz := fz - p.z
	var u := (dx * rz - dz * rx) / area
	var v := (dz * qx - dx * qz) / area
	if u < -EDGE or v < -EDGE or u + v > 1.0 + EDGE:
		return NAN
	if cells[t] >> 16 != UP and area < FLOOR_MIN_NORMAL * (r - p).cross(q - p).length():
		return NAN
	return p.y + u * (q.y - p.y) + v * (r.y - p.y)


## Hauteurs montrées des quatre coins de la face du dessus que la grille met à
## la hauteur `y` dans la colonne (x, z) (monde) : (0, 0), (1, 0), (0, 1), (1, 1).
func top_corners(x: int, y: int, z: int) -> Vector4:
	var lx := x - x0
	var lz := z - z0
	return Vector4(_c(lx, y, lz, Vector3i.ZERO).y, _c(lx, y, lz, Vector3i(1, 0, 0)).y,
		_c(lx, y, lz, Vector3i(0, 0, 1)).y, _c(lx, y, lz, Vector3i(1, 0, 1)).y)


## Plus bas et plus haut de ces quatre coins.
func top_range(x: int, y: int, z: int) -> Vector2:
	var c := top_corners(x, y, z)
	return Vector2(minf(minf(c.x, c.y), minf(c.z, c.w)), maxf(maxf(c.x, c.y), maxf(c.z, c.w)))


## Hauteur montrée du sol en (x, z), modifications comprises (`edits` nul : sol
## d'origine) : le pan le plus haut sous `y_max`, NAN s'il n'y en a pas. Lit tout
## à chaque appel : dans une partie, World.shown_floor rend la même valeur en
## gardant ses fenêtres.
static func floor_at(shape: WorldShape, edits: ChunkEdits, x: float, z: float, y_max := INF) -> float:
	prepare_tables()
	# Sol d'origine : la colonne du point suffit le plus souvent ; sinon, et dès
	# qu'une modification est tout près, avec ses voisines.
	var g := ShownGround.new()
	if edits == null:
		g.read(shape, null, floori(x), floori(z), 1)
		g.build_faces()
		var y := g.floor_below(x, z, y_max)
		if not is_nan(y):
			return y
		g = ShownGround.new()
	g.read(shape, edits, floori(x) - 1, floori(z) - 1, 3)
	g.build_faces()
	return g.floor_below(x, z, y_max)


## Hauteur montrée du sol D'ORIGINE en (x, z) (sans les modifications).
static func surface_y(shape: WorldShape, x: float, z: float) -> float:
	var y := floor_at(shape, null, x, z)
	return float(shape.surface_height(floori(x), floori(z))) if is_nan(y) else y


## Hauteur montrée du coin (cx, cz) du sol d'origine.
static func _s(shape: WorldShape, cx: int, cz: int) -> float:
	var sum := 0.0
	for k in 4:
		var c := shape.column_f(cx - 1 + (k & 1), cz - 1 + (k >> 1))
		sum += c.x + c.w
	return sum * 0.25 - WS.RELIEF_HALF_STEP


## Plus bas des quatre coins montrés de la colonne (x, z) (sol d'origine).
static func lowest_y(shape: WorldShape, x: int, z: int) -> float:
	return minf(minf(_s(shape, x, z), _s(shape, x + 1, z)),
		minf(_s(shape, x, z + 1), _s(shape, x + 1, z + 1)))
