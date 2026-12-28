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
## Place de base d'un coin (_base), pour une verticale (cx, cz) entourée de quatre
## colonnes de hauteurs lo à hi :
## - sol d'origine : tous les coins de lo à hi vont à la même hauteur, la moyenne
##   des hauteurs non arrondies : une marche devient une pente ;
## - loin de la peau (galeries, tours) : le décalage s'éteint en quelques blocs,
##   assez lentement pour qu'un passage de deux blocs laisse passer le Passeur ;
## - falaise ENTAMÉE par un joueur (hi - lo de STEPS_FROM ou plus) : la tranche où
##   il a creusé reprend ses étages, le reste garde la pente de la falaise ;
## - sous un toit POSÉ (ou au-dessus d'un plancher, sous la terre) : le sol
##   reprend la grille ; une maison de deux blocs de haut reste habitable sur une
##   pente. Dehors, autour d'un mur, d'un feu ou d'une lanterne, il ne bouge pas ;
## - coin d'un ouvrage (planches, briques, verre…) : exactement sur la grille.
##
## Terre remuée, creusée ou posée : une cuvette et une butte, pas une boîte. Un coin
## d'un bloc changé va au milieu des faces qui l'entourent (_coin) : le bord d'un trou
## s'écarte et descend, le pied de ses parois remonte, le sommet d'une butte rentre.
## Chaque face qui en touche un se découpe en éventail, autour de son milieu et des
## milieux de ses bords (_edge_middle) ; le sol d'à côté garde ses coins, et ses deux
## triangles par bloc. Tout cela ne dépend que des cases à deux colonnes au plus : deux
## fenêtres voisines donnent les mêmes points.
##
## Ce qui porte quelque chose ne s'affaisse pas : sous un feu, un totem ou un tronc, les
## quatre coins de la case gardent leur place quand on creuse à côté (_carry), sinon il
## serait en l'air. Un arbre d'origine tient ainsi son sol tant que son rondin du pied est
## là, souche comprise (world/felling.gd).

## Colonnes lues de chaque côté de la fenêtre.
const MARGIN := 2
const FADE := 0.25 # part de déplacement perdue par bloc hors de la peau
## Ce qu'un passage peut perdre par bloc de hauteur (sinon le décalage
## s'éteindrait trop vite et le plafond toucherait la tête du joueur).
const SQUEEZE_PER_BLOCK := 0.1
const JITTER := 0.44 # largeur du décalage horizontal (± la moitié)
const RIM_JITTER := 0.6 # sa part gardée au bord d'un trou, au pied d'une butte
const DEEP_JITTER := 0.4 # et sous terre : un puits d'un bloc laisse passer le Passeur
const STEPS_FROM := 2
## Terre remuée, sa douceur : ce qu'un coin fait du chemin vers le milieu des faces qui
## l'entourent, x en plan (vu de haut, le bord s'arrondit), y en hauteur (la lèvre
## descend, le fond remonte). La lèvre d'un creux est ronde mais descend peu : plus basse,
## on franchirait un mur de deux blocs, et une chute serait comptée de travers. Une butte
## reste plus carrée qu'un creux : on tient debout sur un muret. Dans un puits et sous un
## plafond, presque rien : le Passeur (0,3 de rayon, 1,75 de haut) y passe et y tombe sans
## rien toucher.
const SOFT_RIM := Vector2(0.8, 0.3) # lèvre d'un creux, pied d'une butte
const SOFT_DISH := Vector2(0.8, 0.8) # fond d'un seul bloc
const SOFT_TOP := Vector2(0.65, 0.65) # sommet et étages d'une butte
const SOFT_BOTTOM := Vector2(0.65, 0.65) # angle du fond, à deux blocs ou plus sous le sol
const SOFT_SHAFT := Vector2(0.2, 0.2) # paroi sous terre
const SOFT_COVERED := Vector2(0.30, 0.30) # sous un plafond de terre : galerie, cave
const SOFT_VAULT := Vector2(0.45, 0.30) # l'angle de ce plafond : une voûte, où sa tête est ronde
const SHORE := Vector2(0.1, 0.8) # blocs au-dessus de la mer : de la rive nette au sol doux
const BULGE := 0.35 # ce qu'un milieu de face suit ses bords
## Un bord moins courbé que cela (blocs) reste d'un seul trait ; y : dans un puits ou une
## galerie (douceur en plan plus petite que TIGHT), où le corps passe de justesse.
const STRAIGHT := Vector2(0.08, 0.035)
const TIGHT := 0.5
const FLAT := 0.045 # blocs : une face moins bombée que cela n'a que deux triangles (_fan)
## Hauteur libre (blocs) jusqu'où un toit ou un plancher posé rend sa grille au
## sol naturel d'en face : au-delà, le décalage ne gêne plus personne.
const ROOM := 4
## Un pan creusé n'est plus un sol, à aucune hauteur, sous cette normale.y
## (presque un mur). Rien à voir avec la pente où l'on tient : Foothold.is_steep.
const FLOOR_MIN_NORMAL := 0.2
## Marge (degrés) sur la pente où l'on tient, comme le moteur physique.
const STEEP_MARGIN := 0.6
const THIN := 0.002 # longueur de normale (deux fois l'aire) sous laquelle une face est nulle
const THIN_FAN := 0.0002 # pareil, pour un triangle d'éventail
const MIDDLE := -1 # rang du milieu d'une face remuée, parmi les sommets à habiller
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
## Les faces autour d'un coin, par masque des huit cases qui le touchent (1 : pleine) :
## des suites de FACE entiers. Une face y est dite par son numéro (écart, _sheet), son
## sens, sa case pleine et sa case vide (écarts, _cell) et son côté.
const FACE := 5
static var _around: Array[PackedInt32Array] = []
## Pareil autour du bord d'axe donné qui part d'un coin, par axe puis par masque de ce
## coin : le numéro de la face, son sens.
static var _beside: Array[PackedInt32Array] = []
## Coins de chaque face, dans l'ordre de RING : écarts de clé (_key).
static var _ring: Array[PackedInt32Array] = []
## Bords de chaque face, dans le même ordre, par trois : axe, écart de clé du coin du côté
## bas, 1 si c'est celui d'où part le tour.
static var _sides: Array[PackedInt32Array] = []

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
## Par verticale : sous un toit posé, elle a repris sa grille ; tranche entamée d'une
## falaise (hauteurs de coins ; bas > haut : intacte).
var indoors_ := PackedByteArray()
var dug_lo_ := PackedInt32Array()
var dug_hi_ := PackedInt32Array()
var snap := {}
## Coins qui portent quelque chose (_key) : ils ne s'adoucissent pas. Et, par verticale, de
## quel étage à quel autre ils portent sur le sol d'origine : là, ils restent sur la peau.
var firm := {}
var kept := {}
## Cases modifiées (_cell) : 1 si c'est du sol naturel. Ailleurs, la hauteur le dit.
var full := {}
var touched_ := PackedByteArray() # les colonnes qui en ont, rangées comme h_
var roof := -1 # le plus haut sol naturel posé : au-dessus, rien ne couvre un coin
## Coins des blocs creusés et du sol posé (_key).
var stirred := {}
## Modifications des colonnes lues (id montré).
var ed := {}
## Colonnes à une case d'une modification : plus basse et plus haute (y).
var edited_cols := {}
var cache := {}
## Points de la terre remuée : rang par clé, puis leur place, leur place de base, leur
## douceur (_softness ; nulle : intact), les hauteurs de coins que la peau y réunit (_same)
## et, pour l'affichage (`dressed`), leur normale.
var rank := {}
var fp_ := PackedVector3Array()
var fb_ := PackedVector3Array()
var fw_ := PackedVector2Array()
var fs_ := PackedVector2Array()
var fn_ := PackedVector3Array()
var dressed := false
## Les faces autour de ces points, avant adoucissement : rang par numéro (_sheet), puis leur
## normale longue de leur aire (vers les grands indices), leur aire, leur milieu fois elle.
var sheets := {}
var an_ := PackedVector3Array()
var aa_ := PackedFloat32Array()
var am_ := PackedVector3Array()
## Et les huit cases de chaque coin (_eight), par clé ; les cases sous un plafond (_covered).
var eights := {}
var covers := {}
## Triangles, dans le repère de la fenêtre (y : monde), rangés par colonne :
## ceux de la colonne c vont de starts[c] à starts[c + 1].
var pos := PackedVector3Array()
var cells := PackedInt32Array() # une par triangle : x | z << 4 | y << 8 | côté << 16
var starts := PackedInt32Array()
## Faces à la demande (put_off_faces) : par colonne, son premier triangle et celui d'après,
## -1 tant que personne n'y a rien demandé. Vide : build_faces a tout fait.
var _late := PackedInt32Array()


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
	_prepare_neighbours()
	_nat = nat


## Cases au-dessus d'un coin (de la plus basse qui le touche) où un plafond le couvre.
const COVER := 5
## De la clé d'un coin (_key) à la case de mêmes indices (_cell), et à la plus petite des
## huit qui le touchent.
const CELL_AT := (MARGIN - 1) | ((MARGIN - 1) << 5)
const CORNER_CELL := CELL_AT - 1 - (1 << 5) - (1 << 10)
const UNDER := 0x33 # les quatre cases d'en bas, dans le masque des huit d'un coin (_eight)
const ABOVE := 0xCC # celles d'en haut
## Écarts de clé d'un pas de coin (_key) et de case (_cell) selon chaque axe.
const KEY_STEP: Array[int] = [1, 1 << 10, 1 << 5]
const CELL_STEP: Array[int] = [1, 1 << 10, 1 << 5]


static func _prepare_neighbours() -> void:
	for m in 256:
		var l := PackedInt32Array()
		for i in 8:
			for ax in 3:
				var j := i | (1 << ax)
				if i == j or (m >> i) & 1 == (m >> j) & 1:
					continue
				var u := (ax + 1) % 3
				var v := (ax + 2) % 3
				var corner_low := ((i >> u) & 1) * KEY_STEP[u] - KEY_STEP[u] + ((i >> v) & 1) * KEY_STEP[v] - KEY_STEP[v]
				var low_full := (m >> i) & 1 == 1
				var low := ((i & 1) - 1) * CELL_STEP[0] + (((i >> 1) & 1) - 1) * CELL_STEP[1] + ((i >> 2) - 1) * CELL_STEP[2]
				l.append_array([corner_low * 4 + ax, 1 if low_full else -1, low if low_full else low + CELL_STEP[ax],
					low + CELL_STEP[ax] if low_full else low, ax * 2 + (0 if low_full else 1)])
		_around.append(l)
	for ax in 3:
		for m in 256:
			var l := PackedInt32Array()
			for across: int in [(ax + 1) % 3, (ax + 2) % 3]: # l'axe que la face regarde
				var along := 3 - ax - across
				for side in 2:
					var a := 1 << ax | side << along
					var low_full := (m >> a) & 1
					if low_full != (m >> (a | 1 << across)) & 1:
						l.append_array([(side - 1) * KEY_STEP[along] * 4 + across, 1 if low_full else -1])
			_beside.append(l)
	for d in 6:
		var corners := PackedInt32Array()
		var sides := PackedInt32Array()
		for k in 4:
			var a: Vector3i = RING[d][k]
			var b: Vector3i = RING[d][(k + 1) % 4]
			var low := Vector3i(mini(a.x, b.x), mini(a.y, b.y), mini(a.z, b.z))
			corners.append(a.x * KEY_STEP[0] + a.y * KEY_STEP[1] + a.z * KEY_STEP[2])
			sides.append_array([(b - a).abs().max_axis_index(),
				low.x * KEY_STEP[0] + low.y * KEY_STEP[1] + low.z * KEY_STEP[2], int(low == a)])
		_ring.append(corners)
		_sides.append(sides)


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
		touched_.resize(n)
		ed = edits.collect_columns(Vector2i(x0 - far, z0 - far), Vector2i(x0 + size - 1 + far, z0 + size - 1 + far))
		var trees := {} # leurs cellules, à une case d'une modification
		for p: Vector3i in ed:
			_read_edit(p, ed[p])
			for k in 4:
				trees[Vector2i(WorldFeatures.cell_of(p.x + (k & 1) * 2 - 1, WS.TREE_CELL),
					WorldFeatures.cell_of(p.z + (k >> 1) * 2 - 1, WS.TREE_CELL))] = true
		for cell: Vector2i in trees:
			var t := WorldFeatures.tree_cell(shape, cell.x, cell.y)
			if t != WorldFeatures.NONE and not ed.has(Vector3i(t.x, t.z, t.y)):
				_carry(t.x - x0, t.z, t.y - z0)


## Ce qui est posé dans la case (lx, y, lz) garde le sol naturel qui le porte : ses quatre
## coins ne s'adoucissent pas et, si c'est le sol d'origine, restent sur sa peau.
func _carry(lx: int, y: int, lz: int) -> void:
	if lx < -MARGIN or lz < -MARGIN or lx >= size + MARGIN or lz >= size + MARGIN or _nat[_id(lx, y - 1, lz)] == 0:
		return
	var first := y == h_[(lz + MARGIN) * w + lx + MARGIN]
	for k in 4:
		var cx := lx + 1 + (k & 1)
		var cz := lz + 1 + (k >> 1)
		if cx < 0 or cz < 0 or cx >= c_ or cz >= c_:
			continue
		firm[cx | (cz << 5) | (y << 10)] = true
		if first:
			var i := cz * c_ + cx
			var r: Vector2i = kept.get(i, Vector2i(y, y))
			kept[i] = Vector2i(mini(r.x, y), maxi(r.y, y))


func _place_corners() -> void:
	var n := c_ * c_
	lo_.resize(n)
	hi_.resize(n)
	s_.resize(n)
	jx_.resize(n)
	jz_.resize(n)
	indoors_.resize(n)
	dug_lo_.resize(n)
	dug_lo_.fill(1 << 20)
	dug_hi_.resize(n)
	dug_hi_.fill(-1)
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
	full[_cell(lx, p.y, lz)] = _nat[id]
	touched_[(lz + MARGIN) * w + lx + MARGIN] = 1
	if _nat[id] == 1:
		roof = maxi(roof, p.y)
	var dug := p.y < h_[(lz + MARGIN) * w + lx + MARGIN]
	var placed := _solid[id] == 1 and (not dug or _nat[id] == 0)
	# Un toit de terre n'est pas un ouvrage : il s'arrondit, et ce qu'il couvre se lit comme
	# une galerie (_covered).
	var indoors := placed and _nat[id] == 0 and _makes_room(lx, p.y, lz)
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
			if indoors:
				indoors_[i] = 1
			elif hi - lo >= STEPS_FROM and p.y >= lo - 1 and p.y <= hi + 1:
				dug_lo_[i] = mini(dug_lo_[i], clampi(p.y, lo, hi))
				dug_hi_[i] = maxi(dug_hi_[i], clampi(p.y + 1, lo, hi))
			if dug or placed and _nat[id] == 1:
				var base := cx | (cz << 5)
				stirred[base | (p.y << 10)] = true
				stirred[base | ((p.y + 1) << 10)] = true
	if _bears(id):
		_carry(lx, p.y, lz)
	# Un ouvrage deux colonnes plus loin tient encore un coin qui sert de voisin.
	if _opaque[id] == 1 and _nat[id] == 0 or id == Blocks.GLASS:
		for k in 8:
			snap[p + Vector3i(k & 1, (k >> 1) & 1, k >> 2)] = true
	if lx < -1 or lz < -1 or lx > size or lz > size:
		return
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var k := (lz + dz + MARGIN) * w + lx + dx + MARGIN
			var r: Vector2i = edited_cols.get(k, Vector2i(100000, -1))
			edited_cols[k] = Vector2i(mini(r.x, p.y - 1), maxi(r.y, p.y + 1))


## Vrai pour ce qui se pose sur le sol montré sans rien lui cacher : tronc, feu, lanterne,
## établi, totem. Un ouvrage, lui, remet son sol sur la grille.
static func _bears(id: int) -> bool:
	return _solid[id] == 1 and _nat[id] == 0 and _opaque[id] == 0 and id != Blocks.GLASS and id != Blocks.LEAVES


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
			_build_column(lx, lz)
	starts[c] = cells.size()


func _build_column(lx: int, lz: int) -> void:
	var i := (lz + MARGIN) * w + lx + MARGIN
	if edited_cols.has(i):
		_edited_column(lx, lz, i)
	elif h_[i] > 0:
		# Sans modification autour, la peau referme les flancs : il ne reste que le dessus.
		_skin_face(lx, h_[i] - 1, lz, t_[i])


## Au lieu de build_faces, pour qui n'interroge que quelques colonnes (World, sur le fil
## principal) : chacune se fait quand on la demande. Le compte des triangles n'est alors pas
## celui de la fenêtre ; `starts` reste vide.
func put_off_faces() -> void:
	_late.resize(size * size * 2)
	_late.fill(-1)


## Triangles de la colonne `c` : le premier, et celui d'après le dernier.
func _faces_of(c: int) -> Vector2i:
	if _late.is_empty():
		return Vector2i(starts[c], starts[c + 1])
	if _late[c * 2] < 0:
		_late[c * 2] = cells.size()
		_build_column(c % size, c / size)
		_late[c * 2 + 1] = cells.size()
	return Vector2i(_late[c * 2], _late[c * 2 + 1])


func _edited_column(lx: int, lz: int, i: int) -> void:
	var h := h_[i]
	var own := touched_[i] == 1
	var span: Vector2i = edited_cols[i]
	var lo := mini(mini(h_[i - 1], h_[i + 1]), mini(h_[i - w], h_[i + w]))
	var beside := PackedInt32Array([i + 1, i - 1, i, i, i + w, i - w])
	for y in range(maxi(0, mini(mini(lo, h - 1), span.x)), maxi(h, span.y + 1)):
		var id := _id(lx, y, lz)
		if _nat[id] == 0:
			continue
		var pose := own and ed.has(Vector3i(x0 + lx, y, z0 + lz))
		for d in 6:
			var n := DIRS[d]
			var j := beside[d]
			if touched_[j] == 0 and y + n.y < h_[j]:
				continue # une colonne intacte est pleine jusqu'à son sol
			var o := _id(lx + n.x, y + n.y, lz + n.z) if y + n.y >= 0 else Blocks.STONE
			if _nat[o] == 1 or _hides[o] == 1:
				continue
			# Peau d'origine : le bloc est naturel et la case l'était déjà ouverte.
			_face(lx, y, lz, d, id, not pose and y + n.y >= h_[j])


## Le dessus d'une colonne intacte.
func _skin_face(lx: int, y: int, lz: int, id: int) -> void:
	var a := (lz + 1) * c_ + lx + 1
	var b := a + 1
	var c := b + c_
	var d := a + c_
	_quad(Vector3(lx + jx_[a], s_[a], lz + jz_[a]), Vector3(lx + 1 + jx_[b], s_[b], lz + jz_[b]),
		Vector3(lx + 1 + jx_[c], s_[c], lz + 1 + jz_[c]), Vector3(lx + jx_[d], s_[d], lz + 1 + jz_[d]),
		a, b, c, d, id, true, lx | (lz << 4) | (y << 8) | (UP << 16))


## Face `d` du bloc : `nature` si elle fait partie de la peau d'origine, sinon
## creusée ou posée.
func _face(lx: int, y: int, lz: int, d: int, id: int, nature: bool) -> void:
	var at := _key(lx, y, lz)
	var r := _ring[d].duplicate()
	var lines := PackedInt32Array([0, 0, 0, 0]) # leurs verticales
	var soft := false
	var deep := true # tout entière sous la peau
	for k in 4:
		var key := at + r[k]
		lines[k] = ((key >> 5) & 31) * c_ + (key & 31)
		deep = deep and key >> 10 < lo_[lines[k]]
		var p: int = rank.get(key, -1)
		if p < 0:
			p = _point(key)
		r[k] = p
		soft = soft or fw_[p].x > 0.0
	var code := lx | (lz << 4) | (y << 8) | (d << 16)
	if not soft:
		_quad(fp_[r[0]], fp_[r[1]], fp_[r[2]], fp_[r[3]], lines[0], lines[1], lines[2], lines[3], id, nature, code)
		return
	if r[0] == r[1] and r[2] == r[3] or r[1] == r[2] and r[3] == r[0]:
		return # la peau couvre toute sa hauteur : rien qu'une ligne, même si elle se courbe
	var fan := _outline(at, d, r)
	if fan.size() == 4 and (fp_[r[2]] - fp_[r[0]]).cross(fp_[r[3]] - fp_[r[1]]).length_squared() < THIN * THIN:
		return
	_fan(fan, _middle(r, fan), lines, id, nature, code, nature or deep)


## Tour d'une face remuée, de clé `at` et de côté `d` : les rangs de ses coins `r`, et des
## milieux de ses bords qui se courbent.
func _outline(at: int, d: int, r: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var sides := _sides[d]
	for k in 4:
		var a := r[k]
		var b := r[(k + 1) & 3]
		out.append(a)
		if a == b or fw_[a].x == 0.0 and fw_[b].x == 0.0:
			continue
		var both := -((a << 20) | b) - 1 if a < b else -((b << 20) | a) - 1
		var m: int = rank.get(both, -2)
		if m == -2:
			var low := sides[k * 3 + 2] == 1
			m = _edge_middle(sides[k * 3], at + sides[k * 3 + 1], a if low else b, b if low else a)
			rank[both] = m
		if m >= 0:
			out.append(m)
	return out


## Milieu d'une face remuée : celui de ses coins de base, un peu vers son tour montré.
func _middle(r: PackedInt32Array, fan: PackedInt32Array) -> Vector3:
	var base := (fb_[r[0]] + fb_[r[1]] + fb_[r[2]] + fb_[r[3]]) * 0.25
	var sum := Vector3.ZERO
	for k in fan:
		sum += fp_[k]
	return base.lerp(sum / fan.size(), BULGE)


## Deux triangles entre quatre coins.
func _quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, i0: int, i1: int, i2: int, i3: int, id: int,
		nature: bool, code: int) -> void:
	var n := (p2 - p0).cross(p1 - p0) + (p3 - p0).cross(p2 - p0)
	var l := n.length()
	if l < THIN:
		return
	n /= l
	# Diagonale : celle qui relie les coins de hauteurs les plus proches.
	if absf(p0.y - p2.y) <= absf(p1.y - p3.y):
		_tri(p0, p1, p2, i0, i1, i2, n, id, nature, code)
		_tri(p0, p2, p3, i0, i2, i3, n, id, nature, code)
	else:
		_tri(p0, p1, p3, i0, i1, i3, n, id, nature, code)
		_tri(p1, p2, p3, i1, i2, i3, n, id, nature, code)


## Les triangles d'une face remuée, de tour `fan`, autour de son milieu ; deux seulement si
## elle est presque plate et `plain` : une face creusée ou posée qui touche la peau y change
## de matière, il lui faut son milieu pour montrer la sienne. Le seul endroit où ils se
## décident : ReliefMesh n'habille que leurs sommets (_dress_fan).
func _fan(fan: PackedInt32Array, middle: Vector3, lines: PackedInt32Array, bloc: int, nature: bool, code: int,
		plain: bool) -> void:
	var used := PackedInt32Array()
	if plain and fan.size() == 4 and _is_flat(fan, middle):
		# La même diagonale que _quad.
		var k := int(absf(fp_[fan[0]].y - fp_[fan[2]].y) > absf(fp_[fan[1]].y - fp_[fan[3]].y))
		for ends: Vector2i in [Vector2i(k + 1, k + 2), Vector2i(k + 2, (k + 3) & 3)]:
			var p := fp_[fan[k]]
			var q := fp_[fan[ends.x]]
			var r := fp_[fan[ends.y]]
			if (r - p).cross(q - p).length_squared() >= THIN_FAN * THIN_FAN:
				pos.append(p)
				pos.append(q)
				pos.append(r)
				cells.append(code)
				used.append_array([fan[k], fan[ends.x], fan[ends.y]])
		if dressed and not used.is_empty():
			_dress_fan(used, fan, middle, lines, bloc, nature, code)
		return
	var a := fan[-1]
	for b in fan:
		if (middle - fp_[a]).cross(fp_[b] - fp_[a]).length_squared() >= THIN_FAN * THIN_FAN:
			pos.append(fp_[a])
			pos.append(fp_[b])
			pos.append(middle)
			cells.append(code)
			if dressed:
				used.append(a)
				used.append(b)
				used.append(MIDDLE)
		a = b
	if not used.is_empty():
		_dress_fan(used, fan, middle, lines, bloc, nature, code)


## Vrai si une face à quatre points n'est bombée nulle part de FLAT : ni entre ses deux
## diagonales, ni vers `middle`.
func _is_flat(fan: PackedInt32Array, middle: Vector3) -> bool:
	var one := fp_[fan[0]] + fp_[fan[2]]
	var two := fp_[fan[1]] + fp_[fan[3]]
	return (one - two).length_squared() < 16.0 * FLAT * FLAT \
		and (middle - (one + two) * 0.25).length_squared() < FLAT * FLAT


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


static func _key(cx: int, cy: int, cz: int) -> int:
	return (cx + 1) | ((cz + 1) << 5) | (cy << 10)


## Case (lx, y, lz), rangée comme _key : celle d'indices plus petits qui touche un coin
## (cx, cy, cz) est à _key(cx, cy, cz) + MARGIN - 1 pas de chaque axe, moins un.
static func _cell(lx: int, y: int, lz: int) -> int:
	return (lx + MARGIN) | ((lz + MARGIN) << 5) | (y << 10)


## Vrai si la case (_cell) est du sol naturel, modifications comprises.
func _is_full(cell: int) -> bool:
	var i := ((cell >> 5) & 31) * w + (cell & 31)
	if touched_[i] == 1:
		var e: int = full.get(cell, -1)
		if e >= 0:
			return e == 1
	return cell >> 10 < h_[i]


## Masque des huit cases autour du coin de clé `key` : x, puis y, puis z.
func _eight(key: int) -> int:
	var known: int = eights.get(key, -1)
	if known >= 0:
		return known
	var low := key + CORNER_CELL
	var at := ((low >> 5) & 31) * w + (low & 31)
	var y := low >> 10
	var m := 0
	for b in 4:
		var c := at + (b & 1) + (b >> 1) * w
		var under := h_[c] > y
		var over := h_[c] > y + 1
		if touched_[c] == 1:
			var cell := low + (b & 1) + ((b >> 1) << 5)
			var e: int = full.get(cell, -1)
			if e >= 0:
				under = e == 1
			e = full.get(cell + (1 << 10), -1)
			if e >= 0:
				over = e == 1
		var bit := (b & 1) | ((b >> 1) << 2)
		if under:
			m |= 1 << bit
		if over:
			m |= 4 << bit
	eights[key] = m
	return m


## Vrai si la case (_cell), ou celle du dessus, est ouverte sous du sol naturel.
func _covered(cell: int) -> bool:
	var known: int = covers.get(cell, -1)
	if known >= 0:
		return known == 1
	var open := false
	var out := false
	for up in COVER:
		var plein := _is_full(cell + (up << 10))
		out = open and plein
		open = open or not plein
		if out or up == 1 and not open:
			break
	covers[cell] = int(out)
	return out


## Rang de la face de numéro `id` : quatre fois la clé de son coin du côté des petits
## indices, plus l'axe qu'elle regarde.
func _sheet(id: int) -> int:
	var ax := id & 3
	var u := KEY_STEP[(ax + 1) % 3]
	var v := KEY_STEP[(ax + 2) % 3]
	var key := id >> 2
	var a := _base_at(key)
	var b := _base_at(key + u)
	var c := _base_at(key + u + v)
	var d := _base_at(key + v)
	var n := (c - a).cross(d - b) * 0.5
	var area := n.length()
	var r := aa_.size()
	an_.append(n)
	aa_.append(area)
	am_.append((a + b + c + d) * (area * 0.25))
	sheets[id] = r
	return r


## Coin (cx, cy, cz) montré, dans le repère de la fenêtre (y : monde).
func corner(cx: int, cy: int, cz: int) -> Vector3:
	return _base(cx, cy, cz) if edited_cols.is_empty() else fp_[_coin(cx, cy, cz)]


## Rang du coin montré (cx, cy, cz).
func _coin(cx: int, cy: int, cz: int) -> int:
	var key := _key(cx, cy, cz)
	var r: int = rank.get(key, -1)
	return r if r >= 0 else _point(key)


## Milieu du dessus du bloc (lx, y - 1, lz), puis plus bas et plus haut points de ce
## dessus.
func _top(lx: int, y: int, lz: int) -> Vector3:
	if edited_cols.is_empty():
		var a := _base(lx, y, lz).y
		var b := _base(lx + 1, y, lz).y
		var c := _base(lx, y, lz + 1).y
		var d := _base(lx + 1, y, lz + 1).y
		return Vector3((a + b + c + d) * 0.25, minf(minf(a, b), minf(c, d)), maxf(maxf(a, b), maxf(c, d)))
	var r := PackedInt32Array()
	var soft := false
	for o: Vector3i in RING[UP]:
		var k := _coin(lx + o.x, y - 1 + o.y, lz + o.z)
		r.append(k)
		soft = soft or fw_[k].x > 0.0
	var tour := _outline(_key(lx, y - 1, lz), UP, r) if soft else r
	var middle := _middle(r, tour).y
	var out := Vector3(middle, middle, middle)
	for k in tour:
		out.y = minf(out.y, fp_[k].y)
		out.z = maxf(out.z, fp_[k].y)
	return out


## Hauteur montrée du sol sous un objet posé dans la case (x, y, z) (monde) :
## milieu du dessus du bloc naturel qui le porte, sinon `y`.
func appui(x: int, y: int, z: int) -> float:
	var lx := x - x0
	var lz := z - z0
	if lx < 0 or lz < 0 or lx >= size or lz >= size or _nat[_id(lx, y - 1, lz)] == 0:
		return y
	return _top(lx, y, lz).x


## Le plus bas de ce même sol : sur une pente, un pied qui s'arrêterait à `appui`
## laisserait voir le jour du côté d'en bas.
func appui_bas(x: int, y: int, z: int) -> float:
	var lx := x - x0
	var lz := z - z0
	if lx < 0 or lz < 0 or lx >= size or lz >= size or _nat[_id(lx, y - 1, lz)] == 0:
		return y
	return _top(lx, y, lz).y


## Hauteurs de coins que la peau montre au même point que (cx, cy, cz), de la verticale
## `i` : une seule hors d'elle, sur la grille ou dans une tranche entamée.
func _same(i: int, cx: int, cy: int, cz: int) -> Vector2i:
	var lo := lo_[i]
	var hi := hi_[i]
	if cy < lo or cy > hi or lo == hi or indoors_[i] == 1:
		return Vector2i(cy, cy)
	if not snap.is_empty():
		for y in range(lo, hi + 1):
			if snap.has(Vector3i(x0 + cx, y, z0 + cz)):
				return Vector2i(cy, cy)
	if dug_lo_[i] > dug_hi_[i]:
		return Vector2i(lo, hi)
	var here := _skin_y(i, cy)
	var out := Vector2i(cy, cy)
	while out.x > lo and _skin_y(i, out.x - 1) == here:
		out.x -= 1
	while out.y < hi and _skin_y(i, out.y + 1) == here:
		out.y += 1
	return out


## Hauteur de la peau au coin de hauteur `cy` (de lo à hi) de la verticale `i`. Elle monte
## avec `cy`, jamais l'inverse : une face ne se retourne pas.
func _skin_y(i: int, cy: int) -> float:
	var s := s_[i]
	var a := dug_lo_[i]
	var b := dug_hi_[i]
	if a > b:
		return s
	var y := cy - WS.RELIEF_HALF_STEP
	if cy < a:
		y = minf(s, a - WS.RELIEF_HALF_STEP)
	elif cy > b:
		y = maxf(s, b - WS.RELIEF_HALF_STEP)
	if not kept.is_empty() and kept.has(i):
		var r: Vector2i = kept[i]
		if cy <= r.y:
			y = minf(y, s)
		if cy >= r.x:
			y = maxf(y, s)
	return y


## Vrai si l'une des hauteurs `same` de la verticale (cx, cz) est dans `of` (stirred, firm).
static func _is_among(of: Dictionary, cx: int, cz: int, same: Vector2i) -> bool:
	if of.is_empty():
		return false
	var key := _key(cx, 0, cz)
	for y in range(same.x, same.y + 1):
		if of.has(key | (y << 10)):
			return true
	return false


## Place d'un coin avant tout adoucissement, dans le repère de la fenêtre (y : monde).
func _base(cx: int, cy: int, cz: int) -> Vector3:
	if not snap.is_empty() and snap.has(Vector3i(x0 + cx, cy, z0 + cz)):
		return Vector3(cx, cy, cz)
	var i := (cz + 1) * c_ + cx + 1
	var k := DEEP_JITTER
	var y := float(cy)
	if indoors_[i] == 0:
		var lo := lo_[i]
		var hi := hi_[i]
		if cy >= lo and cy <= hi:
			k = 1.0
			if not stirred.is_empty():
				var same := _same(i, cx, cy, cz)
				if _is_among(stirred, cx, cz, same) and not (kept.has(i) and _is_among(firm, cx, cz, same)):
					k = RIM_JITTER
			y = _skin_y(i, cy)
		elif cy > hi:
			var d := _skin_y(i, hi) - hi
			y += _fade(d, cy - hi, d > 0.0)
		else:
			var d := _skin_y(i, lo) - lo
			y += _fade(d, lo - cy, d < 0.0)
	return Vector3(cx + jx_[i] * k, y, cz + jz_[i] * k)


## Comme _base, gardé en mémoire, par clé (_key) : un coin sert à toutes les faces qui
## l'entourent.
func _base_at(key: int) -> Vector3:
	var v: Variant = cache.get(key)
	if v == null:
		v = _base((key & 31) - 1, key >> 10, ((key >> 5) & 31) - 1)
		cache[key] = v
	return v


## Douceur du coin `key`, de la verticale `i`, dont les huit cases font `mask` (_eight) : en
## plan, en hauteur (SOFT_…). Au bord de l'eau, le sol d'origine garde sa hauteur, où la
## nappe s'arrête, et sa place si l'eau du large le touche ; un tas et le fond d'un trou s'y
## arrondissent comme ailleurs.
func _softness(key: int, i: int, mask: int) -> Vector2:
	var soft := _dry_softness(key, i, mask)
	if s_[i] >= WS.SEA_LEVEL + SHORE.y or key >> 10 > hi_[i] or key >> 10 < lo_[i]:
		return soft
	var dry := smoothstep(WS.SEA_LEVEL + SHORE.x, WS.SEA_LEVEL + SHORE.y, s_[i])
	return Vector2(soft.x * (dry if lo_[i] < WS.SEA_LEVEL else 1.0), soft.y * dry)


func _dry_softness(key: int, i: int, mask: int) -> Vector2:
	if indoors_[i] == 1:
		return Vector2.ZERO # à l'abri de ce qu'on a posé : la grille
	var low := key + CORNER_CELL # la case d'en bas, du côté des petits indices
	if maxi(hi_[i] - 1, roof) > low >> 10:
		for b in 4:
			var c := low + (b & 1) + ((b >> 1) << 5)
			if touched_[((c >> 5) & 31) * w + (c & 31)] == 0:
				continue # rien n'y a été creusé ni posé : pas de plafond
			if _covered(c):
				return SOFT_VAULT if mask & ABOVE == ABOVE else SOFT_COVERED
	var y := key >> 10
	if y > hi_[i]:
		return SOFT_TOP
	if y >= lo_[i]:
		return SOFT_RIM
	if mask & UNDER & ~(mask >> 2): # le fond, ou un angle entre deux parois
		return SOFT_DISH if y == lo_[i] - 1 else SOFT_BOTTOM
	return SOFT_SHAFT


## Rang du coin montré de clé `at` (_key) : à sa place de base, ou, si un bloc changé le
## touche, vers le milieu des faces qui l'entourent, à proportion de leur aire (celles
## que la pente referme ne comptent pas). Les coins que la peau réunit n'en font qu'un.
func _point(at: int) -> int:
	var cx := (at & 31) - 1
	var cy := at >> 10
	var cz := ((at >> 5) & 31) - 1
	var i := (cz + 1) * c_ + cx + 1
	var same := _same(i, cx, cy, cz)
	var key := at + ((same.x - cy) << 10)
	var r := fp_.size()
	for y in range(same.y - same.x + 1):
		rank[key + (y << 10)] = r
	var base := _base_at(key)
	var held := not snap.is_empty() and snap.has(Vector3i(x0 + cx, cy, z0 + cz))
	var moved := not held and _is_among(stirred, cx, cz, same)
	var mask := _eight(key)
	var soft := _softness(key, i, mask) if moved and not _is_among(firm, cx, cz, same) else Vector2.ZERO
	var place := base
	var normal := Vector3.ZERO
	var seen := soft.x > 0.0 or dressed and (held or moved)
	if seen:
		var sum := Vector3.ZERO
		var total := 0.0
		for y in range(same.y - same.x + 1):
			at = key + (y << 10)
			var faces := _around[mask if y == 0 else _eight(at)]
			for f in range(0, faces.size(), FACE):
				var id := at * 4 + faces[f]
				var s: int = sheets.get(id, -1)
				if s < 0:
					s = _sheet(id)
				var area := aa_[s]
				if area <= 0.0:
					continue
				sum += am_[s]
				total += area
				normal += an_[s] * faces[f + 1]
				if dressed:
					_see(at + CELL_AT + faces[f + 2], at + CELL_AT + faces[f + 3], faces[f + 4], area)
		if total > THIN:
			place = _toward(base, sum / total, soft)
	fp_.append(place)
	fb_.append(base)
	fw_.append(soft)
	fs_.append(Vector2(same))
	if dressed:
		fn_.append(normal)
		_dress_corner(r, i, held, seen)
	return r


## De `from` vers `to`, de la part `soft` du chemin : en plan, en hauteur.
static func _toward(from: Vector3, to: Vector3, soft: Vector2) -> Vector3:
	return from + (to - from) * Vector3(soft.x, soft.y, soft.x)


## Rang du milieu montré du bord d'axe `ax` parti du coin de clé `low`, entre les points de
## rangs `a` (ce coin) et `b` : vers le milieu des faces qui s'y rejoignent, comme ses deux
## bouts ; -1 s'il ne courbe pas le bord.
func _edge_middle(ax: int, low: int, a: int, b: int) -> int:
	var from := low >> 10
	var to := from
	if ax != 1: # les hauteurs que la peau montre au même endroit
		from = int(maxf(fs_[a].x, fs_[b].x))
		to = int(minf(fs_[a].y, fs_[b].y))
	var sum := Vector3.ZERO
	var total := 0.0
	var normal := Vector3.ZERO
	var middle := (fb_[a] + fb_[b]) * 0.5
	for y in range(from, to + 1):
		var at := (low & 1023) | (y << 10)
		var faces := _beside[ax * 256 + _eight(at)]
		for f in range(0, faces.size(), 2):
			var id := at * 4 + faces[f]
			var s: int = sheets.get(id, -1)
			if s < 0:
				s = _sheet(id)
			sum += am_[s]
			total += aa_[s]
			normal += an_[s] * faces[f + 1]
	var soft := (fw_[a] + fw_[b]) * 0.5
	var place := _toward(middle, sum / total, soft) if total > THIN else middle
	if place.distance_to((fp_[a] + fp_[b]) * 0.5) < (STRAIGHT.y if soft.x < TIGHT else STRAIGHT.x):
		return -1
	var r := fp_.size()
	fp_.append(place)
	fb_.append(middle)
	fw_.append(soft)
	fs_.append(Vector2.ZERO)
	if dressed:
		fn_.append(normal)
		_dress_side(r, a, b)
	return r


## Pour l'affichage (ReliefMesh). Une face d'aire `area` autour du coin en cours : sa case
## pleine, sa case vide (_cell) et son côté ; puis la matière de ce coin, d'après elles si
## `seen`, sinon celle de la peau ; celle du milieu d'un bord ; enfin celle d'une face
## remuée, dont `used` dit les sommets, trois par triangle, dans l'ordre de `pos` (le rang
## d'un point, ou MIDDLE).
func _see(_plein: int, _vide: int, _side: int, _area: float) -> void:
	pass


func _dress_corner(_r: int, _line: int, _held: bool, _seen: bool) -> void:
	pass


func _dress_side(_r: int, _a: int, _b: int) -> void:
	pass


func _dress_fan(_used: PackedInt32Array, _tour: PackedInt32Array, _middle_at: Vector3, _lines: PackedInt32Array, _bloc: int,
		_nature: bool, _code: int) -> void:
	pass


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
	var i := (lz + MARGIN) * w + lx + MARGIN
	if not touched_.is_empty() and touched_[i] == 1:
		var e: int = ed.get(Vector3i(x0 + lx, y, z0 + lz), -1)
		if e >= 0:
			return e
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
		var some := _faces_of(lz * size + lx)
		for t in range(some.x, some.y):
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
	return Vector4(corner(lx, y, lz).y, corner(lx + 1, y, lz).y, corner(lx, y, lz + 1).y, corner(lx + 1, y, lz + 1).y)


## Plus bas et plus haut points de cette face.
func top_range(x: int, y: int, z: int) -> Vector2:
	var t := _top(x - x0, y, z - z0)
	return Vector2(t.y, t.z)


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
