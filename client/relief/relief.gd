class_name ReliefMesh
extends ShownGround
## Relief naturel sans cubes, prêt à dessiner : un carré de SIZE colonnes du sol
## montré (ShownGround : quels coins, quels triangles), avec ce dont une allure a
## besoin à chaque sommet (voir client/allure/) :
##   NORMAL   normale douce du terrain (facettes : dFdx/dFdy dans le shader)
##   COLOR    couleur moyenne du dessus ; a = lueur (mousse luisante)
##   UV       x = pente (0 plat, 1 vertical), y = creux (0 bosse, 0,5 plan, 1 creux ;
##            remué : 0,5 en plein air, 1,3 au plus au fond d'un puits, voir _ombre)
##   CUSTOM0  part de herbe, sable, neige, boue (le reste : roche)
##   CUSTOM1  part de forêt, marais, montagne, plage (le reste : plaine, large)
##   CUSTOM2  argile, mousse luisante, genre (0 naturel, 1 creusé ou posé ; entre
##            0 et SUIE : roche noircie autour d'une veine), terre remuée
## Terre remuée (0 : sol d'origine, 1 : au milieu d'une face creusée ou posée) : elle
## passe doucement du pré au fond d'un trou. La part d'herbe (CUSTOM0.x) y devient de la
## terre, couleur COLOR ; sable, neige, boue, argile et roche restent ce qu'ils sont.
## Tout sommet du bord d'un trou est le même des deux côtés : pas de couture.
## Le minerai (Blocks.ore_color : le charbon) se montre à part, en grappes de
## pierres à facettes (_grappes) : la peau du sol ne connaît que le bloc du dessus
## de chaque colonne, elle le peindrait comme la roche. Elle se noircit seulement
## autour (_noircir). Ces pierres débordent de leur bloc : ce sont elles que l'on
## vise, et chacune donne le sien (grappe_cells, ReliefView.aim).
## Un bloc reste un bloc : une face montrée, ou une pierre, correspond toujours à
## une case et à un côté (cells).

const SIZE := 16
const DOWN := 3 # indice de Vector3i.DOWN dans DIRS
const FLANK_BLEND := 0.25 # part de la normale de la face dans un flanc
const TURF := 0.8 # terre remuée au milieu du flanc d'une motte : l'herbe y retombe
## Ombre d'un creux (UV.y), au plus : au fond (elle vient de PROFOND.x à PROFOND.y blocs
## sous le sol d'origine : un trou d'un bloc n'est jamais noir), sous un plafond, et dans
## l'angle au pied d'une paroi (par bloc dont l'adoucissement le comble, puis au plus).
const OMBRE_FOND := 0.50
const PROFOND := Vector2(1.0, 4.0)
const OMBRE_COUVERT := 0.20
const OMBRE_ANGLE := Vector2(0.45, 0.14)
const FACET := 0.3 # part de la normale de la face au milieu d'une face remuée
## Part d'un bloc dans une couleur de coin (quatre colonnes font 252 sur 255).
const QUART := 63
## Grappes de minerai : pierres toutes taillées (_tailler), tirées parmi MODELES.
## Une face en porte une grosse au milieu, de GROSSE fois le côté du carré de même
## surface (bornée par RAYONS, en blocs), et des petites autour (part de la
## grosse), à ECART du chemin vers les coins. Entre deux charbons qui se touchent,
## une pierre de LIEN fois la plus petite des deux grosses : la veine ne fait
## qu'une. Une veine dont un seul bloc est à nu (pierre de SEULE au moins) s'étire en
## une couture (TRAINE : place le long et en travers, part de la grosse), en biais
## dans la pente (TRAINE_BIAIS, radians) : sans cela, un point noir dans un rond.
## Sous AIRE_MIN (blocs carrés), un morceau de face n'en porte pas : le bloc se
## montre au bord (_au_bord).
const MODELES := 12
const GROSSE := 0.62
const RAYONS := Vector2(0.21, 0.68)
const PETITES: Array[float] = [0.78, 0.64, 0.50]
const ECART := 0.52
const LIEN := 0.86
const LIEN_MAX := 2.2 # blocs entre deux grosses pierres à relier
const SEULE := 0.44
const TRAINE: Array[Vector3] = [Vector3(0.52, 0.10, 0.80), Vector3(0.95, -0.08, 0.60), Vector3(1.28, 0.07, 0.38),
	Vector3(-0.50, -0.14, 0.70), Vector3(-0.88, 0.05, 0.50), Vector3(-1.16, -0.05, 0.30)]
const TRAINE_BIAIS := Vector2(0.55, 1.05)
const TRAINE_CREUX := 0.7 # blocs : au-delà, la pierre serait sur un autre pan
## Bloc à nu que la pente arrondie cache : demi-côté du morceau de sol qui porte ses
## pierres, et distance (blocs) sous laquelle celles d'un voisin le montrent déjà.
const BORD := 0.36
const BORD_LIBRE := 0.55
## Cases qui touchent un bloc, sur une pente : au-dessus, au-dessous, à côté.
const VOISINES: Array[Vector3i] = [Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(1, -1, 0), Vector3i(1, 0, 0), Vector3i(1, 1, 0), Vector3i(-1, -1, 0), Vector3i(-1, 0, 0), Vector3i(-1, 1, 0),
	Vector3i(0, -1, 1), Vector3i(0, 0, 1), Vector3i(0, 1, 1), Vector3i(0, -1, -1), Vector3i(0, 0, -1), Vector3i(0, 1, -1)]
const AIRE_MIN := 0.05
const REDRESSE := 0.30 # ce qu'une pierre se redresse, de la pente vers le ciel
const TEINTES := Vector2(0.55, 1.75) # écart de teinte d'une facette à l'autre
## Roche noircie : la plus forte valeur du genre (sur 255, loin sous un bloc
## creusé), et ce qu'elle perd par bloc en s'éloignant de la veine, à plat et en
## hauteur. À deux colonnes, plus rien : un carré n'en lit pas davantage.
const SUIE := 100
## Et le genre d'une face creusée, d'une face de sol posé : la pierre que l'on pose est
## grise, comme en main ; celle que l'on creuse a la couleur de sa falaise.
const CREUSE := 255 << 16
const POSE := 220 << 16
## Le signe d'une face posée dans le dessin qui s'allège (_tableaux_au_loin) : la part de
## lueur de sa couleur, trop faible pour se voir.
const SIGNE_POSE := 0.06
const SUIE_PERTE := Vector2(0.5, 0.2)
## Cases à sec que la nappe d'eau couvre encore, là où le sol montré est sous la mer (_rive).
const GREVE := 24
## Au bord d'un trou à sec, l'eau descend sur PENTE bloc (moins d'un : elle ne regarde que
## les huit cases d'à côté), en PAS_PENTE pas, de VERSANT blocs au plus ; plus bas, elle
## reste debout.
const PENTE := 0.96
const PAS_PENTE := 5
const VERSANT := 3

static var _top_col := PackedColorArray()
static var _side_col := PackedColorArray()
## Poids du dessus par bloc, empaquetés comme CUSTOM0 et CUSTOM2 (quarts).
static var _w0 := PackedInt32Array()
static var _w2 := PackedInt32Array()
static var _w1 := PackedInt32Array() # par biome
## Matière d'un bloc remué, comme CUSTOM0 et CUSTOM2 (parts de 0 à 1).
static var _m0 := PackedColorArray()
static var _m2 := PackedColorArray()
## _matiere, par bloc, côté et posé ou non : parts, couleur, terre remuée et pente.
static var _f0 := PackedColorArray()
static var _f2 := PackedColorArray()
static var _fc := PackedColorArray()
static var _fr := PackedFloat32Array()
static var _fp := PackedFloat32Array()
static var _ore := PackedColorArray() # couleur du minerai par bloc (a = 0 : aucun)
## Pierres taillées par bloc de minerai : MODELES fois [positions, normales, couleurs].
static var _taillees := {}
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
## Points de la terre remuée, au même rang que ShownGround.fp_ : les canaux d'un sommet,
## et s'il prend la normale de sa face (tenu par un ouvrage, net).
var d0_ := PackedInt32Array()
var d1_ := PackedInt32Array()
var d2_ := PackedInt32Array()
var dc_ := PackedColorArray()
var du_ := PackedVector2Array()
var dh_ := PackedByteArray()
## Ce que _see additionne pour le coin en cours : parts, couleur, puis terre remuée,
## pente, aire de la peau, aire remuée.
var _s0 := Color(0, 0, 0, 0)
var _s2 := Color(0, 0, 0, 0)
var _sc := Color(0, 0, 0, 0)
var _sn := Color(0, 0, 0, 0)
## Le même dessin, avec ses rangs éloignés (Allure.finesse_au_loin), ou null.
var allege: ImporterMesh
## Minerai d'origine par colonne (lx | lz << 4 -> y du bas, y du haut exclu), ce
## que la pente d'origine en met à nu, et ses grappes : triangles, normales et
## couleurs du dessin, et pour chaque triangle le bloc qu'il montre et le côté par
## où il sort (comme cells).
var minerai := {}
var a_nu := {}
var grappe_pos := PackedVector3Array()
var grappe_nrm := PackedVector3Array()
var grappe_col := PackedColorArray()
var grappe_cells := PackedInt32Array()
## Par case montrée (repère du carré) : [premier triangle de sa grappe, le suivant].
var grappes := {}
var _alentour := PackedVector2Array() # eau à GREVE cases du carré au plus (_pres_de_l_eau)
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
		if _ore[id].a > 0.0:
			_taillees[id] = range(MODELES).map(func(k: int) -> Array: return _tailler(k, _ore[id]))
		_w2.append({Blocks.CLAY: QUART, Blocks.GLOWMOSS: QUART << 8}.get(id, 0))
	for id in Blocks.COUNT: # la terre est la part d'herbe d'un sol remué
		_m0.append(_parts(_w0[Blocks.GRASS if id == Blocks.DIRT else id] * 4))
		_m2.append(_parts(_w2[id] * 4))
	for id in Blocks.COUNT:
		for d in 6:
			for pose: bool in [false, true]:
				var m := _matiere(id, d, pose)
				_f0.append(m[0])
				_f2.append(m[1])
				_fc.append(m[2])
				_fr.append(m[3])
				_fp.append(1.0 if m[4] else 0.0)
	for b in Biomes.COUNT:
		_w1.append({Biomes.FOREST: QUART, Biomes.MARSH: QUART << 8, Biomes.MOUNTAINS: QUART << 16,
			Biomes.BEACH: QUART << 24}.get(b, 0))


## Vrai si le genre de ce CUSTOM2 est celui d'une face creusée ou posée.
static func is_worked(v: int) -> bool:
	return v & 0xFF0000 >= POSE


## Les quatre octets d'un canal, de 0 à 1, et l'inverse.
static func _parts(v: int) -> Color:
	return Color((v & 0xFF) / 255.0, ((v >> 8) & 0xFF) / 255.0, ((v >> 16) & 0xFF) / 255.0, ((v >> 24) & 0xFF) / 255.0)


static func _octets(v: Color) -> int:
	return roundi(v.r * 255.0) | (roundi(v.g * 255.0) << 8) | (roundi(v.b * 255.0) << 16) | (roundi(v.a * 255.0) << 24)


## Moyenne, octet par octet.
static func _demi(a: int, b: int) -> int:
	return ((a >> 1) & 0x7F7F7F7F) + ((b >> 1) & 0x7F7F7F7F)


func build(shape: WorldShape, edits: ChunkEdits, key: Vector2i) -> void:
	var t0 := Time.get_ticks_usec()
	read(shape, edits, key.x * SIZE, key.y * SIZE, SIZE, OuvrageMesh.PORTEE)
	_shade_corners()
	_lire_minerai(shape)
	dressed = true
	build_faces()
	_grappes()
	for lz in SIZE:
		for lx in SIZE:
			if not _nappe and _rive(shape, lx, lz):
				_nappe_d_eau(lx, lz, 1, 1)
	if _nappe:
		_eau(shape)
	if not ed.is_empty():
		ouvrage = OuvrageMesh.new()
		ouvrage.construire(ed, Rect2i(x0, z0, SIZE, SIZE), self)
	if _alleger and not pos.is_empty():
		allege = AllureOutils.allegeable(_tableaux_au_loin(), ReliefView.FORMAT)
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


## Le dessin du sol, prêt à s'alléger : de loin, deux sommets au même endroit n'en font
## plus qu'un, d'un côté ou de l'autre du bord d'un trou. Le genre d'une face creusée (1)
## y descendrait vers celui du pré (0) en passant par la roche noircie : un trait noir
## autour de chaque trou. Rien n'y est noirci : 0 dit la même chose, et ce qu'on a posé
## se reconnaît à la lueur de sa couleur (SIGNE_POSE), qui descend vers 0 sans rien croiser.
func _tableaux_au_loin() -> Array:
	var a := tableaux()
	if not ed.is_empty():
		var parts := cu2.duplicate()
		var teintes := col.duplicate()
		for i in parts.size():
			if is_worked(parts[i]):
				if parts[i] & 0xFF0000 == POSE and teintes[i].a < SIGNE_POSE:
					teintes[i] = Color(teintes[i], SIGNE_POSE)
				parts[i] &= ~0xFF0000
		a[Mesh.ARRAY_CUSTOM2] = parts.to_byte_array()
		a[Mesh.ARRAY_COLOR] = teintes
	return a


## Les grappes de minerai, au même format (peintes comme un bloc posé).
func tableaux_grappes() -> Array:
	var n := grappe_pos.size()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = grappe_pos
	a[Mesh.ARRAY_NORMAL] = grappe_nrm
	a[Mesh.ARRAY_COLOR] = grappe_col
	var plats := PackedVector2Array()
	plats.resize(n)
	plats.fill(Vector2(1.0, 0.5))
	a[Mesh.ARRAY_TEX_UV] = plats
	var rien := PackedInt32Array()
	rien.resize(n)
	a[Mesh.ARRAY_CUSTOM0] = rien.to_byte_array()
	a[Mesh.ARRAY_CUSTOM1] = rien.to_byte_array()
	rien.fill(CREUSE)
	a[Mesh.ARRAY_CUSTOM2] = rien.to_byte_array()
	return a


## Libère ce qui ne sert qu'au dessin (positions, cases et hauteurs restent :
## collisions, visée, hauteur montrée, contour).
func liberer_dessin() -> void:
	allege = null
	nrm = PackedVector3Array()
	col = PackedColorArray()
	uv = PackedVector2Array()
	cu0 = PackedInt32Array()
	cu1 = PackedInt32Array()
	cu2 = PackedInt32Array()
	wpos = PackedVector3Array()
	_alentour = PackedVector2Array()
	n_ = PackedVector3Array()
	creux_ = PackedFloat32Array()
	cc_ = PackedColorArray()
	c0_ = PackedInt32Array()
	c1_ = PackedInt32Array()
	c2_ = PackedInt32Array()
	fn_ = PackedVector3Array()
	d0_ = PackedInt32Array()
	d1_ = PackedInt32Array()
	d2_ = PackedInt32Array()
	dc_ = PackedColorArray()
	du_ = PackedVector2Array()
	dh_ = PackedByteArray()
	dressed = false
	v_ = PackedFloat32Array()
	grappe_nrm = PackedVector3Array()
	grappe_col = PackedColorArray()


## Minerai d'origine des colonnes du carré (WorldFeatures.ore_span_in) et, jusqu'à
## MARGIN colonnes autour, la roche que noircit ce qui en est à nu : deux carrés
## voisins noircissent pareil le bord qu'ils partagent. Elle reste noire tant qu'il
## y a du charbon dans la veine : ses premiers blocs pris, la tache mène encore au
## trou où l'on voit la suite.
func _lire_minerai(shape: WorldShape) -> void:
	if not b_.has(Biomes.MOUNTAINS):
		return
	var bout := SIZE + MARGIN - 1
	for cz in range(WorldFeatures.cell_of(z0 - MARGIN, WS.ORE_CELL), WorldFeatures.cell_of(z0 + bout, WS.ORE_CELL) + 1):
		for cx in range(WorldFeatures.cell_of(x0 - MARGIN, WS.ORE_CELL), WorldFeatures.cell_of(x0 + bout, WS.ORE_CELL) + 1):
			var gisement := WorldFeatures.ore_cell(shape, cx, cz)
			var r := gisement.z
			if r == 0:
				continue
			var reste := _en_reste(shape, gisement)
			for lz in range(maxi(gisement.y - r - z0, -MARGIN), mini(gisement.y + r - z0, bout) + 1):
				for lx in range(maxi(gisement.x - r - x0, -MARGIN), mini(gisement.x + r - x0, bout) + 1):
					var i := (lz + MARGIN) * w + lx + MARGIN
					var tranche := WorldFeatures.ore_span_in(gisement, x0 + lx, z0 + lz, h_[i], b_[i], t_[i])
					if tranche == WorldFeatures.EMPTY_ORE:
						continue
					var nue := _nue(shape, lx, lz, tranche)
					if lx >= 0 and lz >= 0 and lx < SIZE and lz < SIZE:
						minerai[lx | (lz << 4)] = tranche
						if nue.x < nue.y:
							a_nu[lx | (lz << 4)] = nue
					if reste and nue.x < nue.y:
						_noircir(lx, lz, nue)


## Part de la tranche de minerai qu'une pente d'origine découvre (y du bas, y du
## haut exclu) ; vide : (0, 0).
func _nue(shape: WorldShape, lx: int, lz: int, tranche: Vector2i) -> Vector2i:
	var bas := tranche.y
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var x := lx + d.x
		var z := lz + d.y
		# Juste hors de la fenêtre : la colonne se calcule (rare).
		bas = mini(bas, h_[(z + MARGIN) * w + x + MARGIN] if _lue(x, z) else shape.surface_height(x0 + x, z0 + z))
	return Vector2i(maxi(bas, tranche.x), tranche.y) if bas < tranche.y else Vector2i.ZERO


## Vrai si la colonne (lx, lz) est dans la fenêtre lue.
func _lue(lx: int, lz: int) -> bool:
	return lx >= -MARGIN and lz >= -MARGIN and lx < SIZE + MARGIN and lz < SIZE + MARGIN


## Vrai s'il reste du charbon d'origine dans le gisement (WorldFeatures.ore_cell).
## Il tient dans OuvrageMesh.PORTEE colonnes autour du carré : `ed` dit tout de lui.
func _en_reste(shape: WorldShape, gisement: Vector4i) -> bool:
	var r := gisement.z
	var boite := AABB(Vector3(gisement.x - r, gisement.w - r, gisement.y - r), Vector3.ONE * (2 * r))
	var pris := {}
	for p: Vector3i in ed:
		if boite.has_point(Vector3(p)):
			pris[p] = true
	if pris.is_empty():
		return true
	for z in range(gisement.y - r, gisement.y + r + 1):
		for x in range(gisement.x - r, gisement.x + r + 1):
			var i := (z - z0 + MARGIN) * w + x - x0 + MARGIN
			var col := Vector3i(h_[i], b_[i], t_[i]) if _lue(x - x0, z - z0) else shape.column(x, z)
			var tranche := WorldFeatures.ore_span_in(gisement, x, z, col.x, col.y, col.z)
			for y in range(tranche.x, tranche.y):
				if not pris.has(Vector3i(x, y, z)):
					return true
	return false


## Noircit les coins autour de la colonne (lx, lz), dont le minerai est à nu
## entre les hauteurs `nue`.
func _noircir(lx: int, lz: int, nue: Vector2i) -> void:
	for cz in range(maxi(lz - 1, 0), mini(lz + 2, SIZE) + 1):
		for cx in range(maxi(lx - 1, 0), mini(lx + 2, SIZE) + 1):
			var i := (cz + 1) * c_ + cx + 1
			var ecart := Vector2(maxi(maxi(lx - cx, cx - lx - 1), 0), maxi(maxi(lz - cz, cz - lz - 1), 0)).length()
			var haut := maxf(maxf(nue.x - s_[i], s_[i] - nue.y), 0.0)
			var suie := int(SUIE * (1.0 - ecart * SUIE_PERTE.x - haut * SUIE_PERTE.y))
			if suie > (c2_[i] >> 16) & 0xFF:
				c2_[i] = c2_[i] & 0xFFFF | suie << 16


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
	if not nature:
		# Contre un ouvrage : net, d'une seule matière.
		var base := (((code >> 4) & 15) + 1) * c_ + (code & 15) + 1
		var m := _matiere_de(bloc, code)
		var coins := PackedInt32Array([ip, iq, ir])
		var points := PackedVector3Array([p, q, r])
		for v in 3:
			nrm.append(n)
			col.append(_fc[m])
			uv.append(Vector2((1.0 - n_[coins[v]].y) * _fp[m], 0.5 + _ombre(points[v].y, coins[v], false)))
			cu0.append(_octets(_f0[m]))
			cu1.append(c1_[base])
			cu2.append(_octets(_f2[m]) | (POSE if m & 1 else CREUSE) | (roundi(_fr[m] * 255.0) << 24))
		return true
	var na := n_[ip]
	var nb := n_[iq]
	var nc := n_[ir]
	# La pente est celle de la peau, même pour un flanc : il n'y en a qu'au bord
	# d'un trou, où un sol en herbe doit rester de l'herbe (sinon l'allure y peint
	# un éclat de roche).
	uv.append(Vector2(1.0 - na.y, creux_[ip]))
	uv.append(Vector2(1.0 - nb.y, creux_[iq]))
	uv.append(Vector2(1.0 - nc.y, creux_[ir]))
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
	cu0.append(c0_[ip])
	cu0.append(c0_[iq])
	cu0.append(c0_[ir])
	cu1.append(c1_[ip])
	cu1.append(c1_[iq])
	cu1.append(c1_[ir])
	cu2.append(c2_[ip])
	cu2.append(c2_[iq])
	cu2.append(c2_[ir])
	return true


## Matière du bloc `bloc` creusé ou posé (`pose`), vu du côté `d` : [parts de CUSTOM0,
## parts de CUSTOM2, couleur, terre remuée, vrai si la pente d'origine y montre sa roche :
## dans une falaise, la terre aussi a la couleur de la paroi]. L'herbe tient sur le dessus ;
## une motte entamée ou posée montre sa terre de côté, comme dans la main.
static func _matiere(bloc: int, d: int, pose: bool) -> Array:
	match bloc:
		Blocks.GRASS:
			if d == UP:
				return [_m0[bloc], _m2[bloc], _top_col[bloc], 0.0, false]
			return [_m0[bloc], _m2[bloc], _side_col[Blocks.DIRT], TURF, true]
		Blocks.DIRT:
			return [_m0[bloc], _m2[bloc], _side_col[bloc], 1.0, true]
		Blocks.SNOW:
			if not pose and d != UP: # la neige couvre, la pierre est dessous
				return [_m0[Blocks.STONE], _m2[Blocks.STONE], _side_col[Blocks.STONE], 1.0, true]
		Blocks.GLOWMOSS:
			return [_m0[bloc], _m2[bloc], _top_col[bloc], 0.0, false]
	return [_m0[bloc], _m2[bloc], _top_col[bloc] if d == UP else _side_col[bloc], 1.0, bloc == Blocks.STONE]


## Celle de la face `code` (cells), du bloc `bloc` : son rang dans les tables.
func _matiere_de(bloc: int, code: int) -> int:
	return (bloc * 6 + (code >> 16)) * 2 + int(full.has(_cell(code & 15, (code >> 8) & 0xFF, (code >> 4) & 15)))


func _see(plein: int, vide: int, side: int, area: float) -> void:
	var pose := full.has(plein)
	if not pose and vide >> 10 >= h_[((vide >> 5) & 31) * w + (vide & 31)]:
		_sn.b += area
		return
	var m := (_id((plein & 31) - MARGIN, plein >> 10, ((plein >> 5) & 31) - MARGIN) * 6 + side) * 2 + int(pose)
	_s0 += _f0[m] * area
	_s2 += _f2[m] * area
	_sc += _fc[m] * area
	_sn += Color(_fr[m] * area, _fp[m] * area, 0.0, area)


## Ombre d'un point à la hauteur `y`, sous le coin de rang `line` de la peau d'origine.
func _ombre(y: float, line: int, covered: bool) -> float:
	return clampf((s_[line] - y - PROFOND.x) / (PROFOND.y - PROFOND.x), 0.0, 1.0) * OMBRE_FOND + (OMBRE_COUVERT if covered else 0.0)


## Celle de l'angle que l'adoucissement comble au point `r`.
func _angle(r: int) -> float:
	return clampf((fp_[r] - fb_[r]).dot(fn_[r]) * OMBRE_ANGLE.x, 0.0, OMBRE_ANGLE.y)


## Un coin de la terre remuée : la matière des faces qui l'entourent, à proportion de
## leur aire, celle de la peau d'origine comprise.
func _dress_corner(r: int, line: int, held: bool, seen: bool) -> void:
	d1_.append(c1_[line])
	if not seen or _sn.a <= 0.0:
		fn_[r] = n_[line]
		d0_.append(c0_[line])
		d2_.append(c2_[line])
		dc_.append(cc_[line])
		du_.append(Vector2(1.0 - n_[line].y, creux_[line]))
		dh_.append(0)
	else:
		var k := 1.0 / (_sn.b + _sn.a)
		if _sn.b > 0.0:
			_s0 += _parts(c0_[line]) * _sn.b
			_s2 += _parts(c2_[line] & 0xFFFF) * _sn.b
		d0_.append(_octets(_s0 * k))
		d2_.append(_octets(_s2 * k) | c2_[line] & 0xFF0000 | roundi(_sn.r * k * 255.0) << 24)
		dc_.append(_sc / _sn.a)
		fn_[r] = fn_[r].normalized()
		du_.append(Vector2((1.0 - n_[line].y) * (_sn.g + _sn.b) * k, 0.5 + _ombre(fp_[r].y, line, fw_[r] == SOFT_COVERED or fw_[r] == SOFT_VAULT)
			+ _angle(r)))
		dh_.append(1 if held else 0)
	_s0 = Color(0, 0, 0, 0)
	_s2 = _s0
	_sc = _s0
	_sn = _s0


func _dress_side(r: int, a: int, b: int) -> void:
	d0_.append(_demi(d0_[a], d0_[b]))
	d1_.append(_demi(d1_[a], d1_[b]))
	d2_.append(_demi(d2_[a], d2_[b]))
	dc_.append((dc_[a] + dc_[b]) * 0.5)
	fn_[r] = (fn_[r].normalized() + fn_[a] + fn_[b]).normalized()
	du_.append((du_[a] + du_[b]) * 0.5 + Vector2(0.0, maxf(_angle(r) - (_angle(a) + _angle(b)) * 0.5, 0.0)))
	dh_.append(dh_[a] & dh_[b])


## Une face de la terre remuée (ShownGround._fan en a posé les triangles) : chaque sommet
## prend la matière de son point, et le milieu celle du bloc.
func _dress_fan(used: PackedInt32Array, fan: PackedInt32Array, middle: Vector3, lines: PackedInt32Array, bloc: int,
		nature: bool, code: int) -> void:
	var n := Vector3.ZERO
	var nm := Vector3.ZERO
	var creux := 0.0
	var pente := 0.0
	var c := Color(0, 0, 0, 0)
	var q := fp_[fan[-1]]
	for k in fan:
		var p := q
		q = fp_[k]
		n += (middle - p).cross(q - p)
		nm += fn_[k]
		creux += du_[k].y
		pente += du_[k].x
		c += dc_[k]
	n = n.normalized()
	nm = nm.normalized().lerp(n, FACET).normalized()
	var part := 1.0 / fan.size()
	var m0 := 0
	var m2 := 0
	var genre := 0
	if nature:
		m0 = _demi(_demi(c0_[lines[0]], c0_[lines[1]]), _demi(c0_[lines[2]], c0_[lines[3]]))
		m2 = _demi(_demi(c2_[lines[0]], c2_[lines[1]]), _demi(c2_[lines[2]], c2_[lines[3]]))
		c *= part
		pente = 1.0 - (n_[lines[0]].y + n_[lines[1]].y + n_[lines[2]].y + n_[lines[3]].y) * 0.25
	else:
		var m := _matiere_de(bloc, code)
		if code >> 16 == DOWN: # un plafond a la matière de ses parois, pas une raie de terre au milieu
			var t0 := Color(0, 0, 0, 0)
			var t2 := t0
			for k in fan:
				t0 += _parts(d0_[k])
				t2 += _parts(d2_[k])
			m0 = _octets(t0 * part)
			m2 = _octets(t2 * part) & 0xFF00FFFF
			c *= part
		else:
			m0 = _octets(_f0[m])
			m2 = _octets(_f2[m]) | roundi(_fr[m] * 255.0) << 24
			c = _fc[m]
		pente *= part * _fp[m]
		genre = POSE if m & 1 else CREUSE
	m2 |= genre
	var garde := 0xFF00FFFF if genre != 0 else 0xFFFFFFFF # sur une face remuée, son genre ; ailleurs, la suie
	var m1 := _demi(_demi(c1_[lines[0]], c1_[lines[1]]), _demi(c1_[lines[2]], c1_[lines[3]]))
	var um := Vector2(pente, creux * part)
	# Le flanc de ce qu'on a posé est en terre jusqu'au pied : l'herbe pend de son dessus, elle
	# n'y remonte pas d'en bas, à chaque joint et à chaque angle.
	var haut := -INF
	var bas := INF
	if genre == POSE and code >> 16 != UP and code >> 16 != DOWN:
		for k in fan:
			haut = maxf(haut, fp_[k].y)
			bas = minf(bas, fp_[k].y)
	for k in used:
		if k == MIDDLE:
			nrm.append(nm)
			col.append(c)
			uv.append(um)
			cu0.append(m0)
			cu1.append(m1)
			cu2.append(m2)
		else:
			nrm.append(n if dh_[k] == 1 else fn_[k])
			col.append(dc_[k])
			uv.append(du_[k])
			cu0.append(d0_[k])
			cu1.append(d1_[k])
			if haut - fp_[k].y > (haut - bas) * 0.25 and haut > bas:
				cu2.append(d2_[k] & 0xFFFF | genre | 0xFF << 24)
			else:
				cu2.append(d2_[k] & garde | genre)


## Contour de ce que le sol montre de la case `c` (repère du carré) : deux points
## par trait, relevés de `releve` blocs (ReliefContour).
func contour(c: Vector3i, releve: float) -> PackedVector3Array:
	return ReliefContour.trace(reperes(c), releve)


# --- Grappes de minerai -----------------------------------------------------------

## Une grappe sur chaque bloc de minerai que l'on peut prendre : à nu dans une pente
## d'origine, découvert en creusant, ou posé.
func _grappes() -> void:
	var colonnes := {} # lx | lz << 4 -> hauteurs où il peut s'en montrer
	for c: int in a_nu: # un bloc plus bas : le bas d'une face est à son voisin d'en face
		colonnes[c] = Vector2i(a_nu[c].x - 1, a_nu[c].y)
	if not ed.is_empty():
		for c: int in minerai:
			if edited_cols.has(((c >> 4) + MARGIN) * w + (c & 15) + MARGIN):
				colonnes[c] = Vector2i(0, WS.WORLD_HEIGHT)
		for p: Vector3i in ed:
			var c := p - Vector3i(x0, 0, z0)
			if _ore[ed[p]].a > 0.0 and c.x >= 0 and c.z >= 0 and c.x < SIZE and c.z < SIZE:
				colonnes[c.x | (c.z << 4)] = Vector2i(0, WS.WORLD_HEIGHT)
	var par_case := {} # case -> {face (cells) -> morceaux [[sommets, normale, code des pierres], …]}
	for c: int in colonnes:
		_ranger(c & 15, c >> 4, colonnes[c], par_case)
	var milieux: Array[Vector3] = [] # des faces qui portent une grosse pierre
	for c: Vector3i in par_case.keys():
		for face: int in par_case[c].keys():
			var mesure := _mesurer(par_case[c][face])
			if mesure[0] < AIRE_MIN:
				par_case[c].erase(face)
			else:
				milieux.append(mesure[1])
		if par_case[c].is_empty():
			par_case.erase(c)
	var par_veine := {} # cellule du gisement -> blocs que la pente d'origine met à nu
	for c: int in a_nu:
		_au_bord(c & 15, c >> 4, a_nu[c], par_case, milieux)
		var veine := Vector2i(c & 15, c >> 4) / WS.ORE_CELL
		par_veine[veine] = int(par_veine.get(veine, 0)) + a_nu[c].y - a_nu[c].x
	var grosses := {} # case -> [milieu, axe, rayon, normale du sol] de ses grosses pierres
	for c: Vector3i in par_case:
		var debut := grappe_pos.size() / 3
		var seule: bool = c.y == a_nu.get(c.x | (c.z << 4), Vector2i(-1, -1)).x and par_veine[Vector2i(c.x, c.z) / WS.ORE_CELL] == 1
		_grappe(c, bloc_vrai(c), par_case[c], grosses, SEULE if seule else RAYONS.x)
		if seule:
			_trainee(c, bloc_vrai(c), par_case[c].values()[0][0][2], grosses[c][0])
		grappes[c] = Vector2i(debut, grappe_pos.size() / 3)


## Range dans `par_case` les morceaux du sol de la colonne (lx, lz) qui montrent
## du minerai entre les hauteurs `entre`.
func _ranger(lx: int, lz: int, entre: Vector2i, par_case: Dictionary) -> void:
	for t in range(starts[lz * SIZE + lx], starts[lz * SIZE + lx + 1]):
		for m: Array in _tranches(t, entre):
			if _ore[bloc_vrai(m[0])].a > 0.0:
				(par_case.get_or_add(m[0], {}).get_or_add(cells[t], []) as Array).append([m[1], m[2], _code(m[0], m[4])])


static func _code(c: Vector3i, cote: Vector3i) -> int:
	return c.x | (c.z << 4) | (c.y << 8) | (DIRS.find(cote) << 16)


## Range dans `par_case` les blocs à nu de la colonne (lx, lz), hauteurs `nue`, que
## la pente arrondie ne montre pas (elle passe devant, ou le viseur y prend le bloc
## du dessus) : un petit morceau de sol tout contre, au plus près du côté ouvert,
## ajouté à `milieux`.
func _au_bord(lx: int, lz: int, nue: Vector2i, par_case: Dictionary, milieux: Array[Vector3]) -> void:
	for y in range(nue.x, nue.y):
		var c := Vector3i(lx, y, lz)
		if par_case.has(c) or _ore[bloc_vrai(c)].a == 0.0:
			continue
		var place := [] # [ce qui le sépare de la hauteur du bloc, son avancée, point, normale, côté]
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if _solid[_id(lx + d.x, y, lz + d.z)] == 0:
				var ici := _sur_la_peau(c, d)
				if place.is_empty() or [ici[0], ici[1]] < [place[0], place[1]]:
					place = ici
		if place.is_empty():
			continue
		var o: Vector3 = place[2]
		if milieux.any(func(m: Vector3) -> bool: return o.distance_to(m) < BORD_LIBRE):
			continue
		milieux.append(o)
		var n: Vector3 = place[3]
		var u := n.cross(Vector3(place[4]).cross(Vector3.UP)).normalized() * BORD
		var v := n.cross(u)
		var code := _code(c, place[4])
		par_case[c] = {code: [[PackedVector3Array([o - u - v, o + u - v, o + u + v, o - u + v]), n, code]]}


## Point de la peau à la hauteur du bloc `c`, en avançant de lui vers le côté `d` :
## de son bord d'en face au bout de la colonne voisine.
func _sur_la_peau(c: Vector3i, d: Vector3i) -> Array:
	var haut := c.y + 0.5
	var bords := [] # [milieu du bord, normale de la peau]
	for pas in 3:
		var a := Vector3i(c.x + (d.x * pas if d.x > 0 else 1 + d.x * pas), c.y + 1, c.z + (d.z * pas if d.z > 0 else 1 + d.z * pas))
		if d.x == 0:
			a.x = c.x
		else:
			a.z = c.z
		var b := a + Vector3i(absi(d.z), 0, absi(d.x))
		var ia := (a.z + 1) * c_ + a.x + 1
		var ib := (b.z + 1) * c_ + b.x + 1
		# Entre lo_ et hi_, un coin est sur la peau (ShownGround.corner).
		bords.append([(corner(a.x, clampi(a.y, lo_[ia], hi_[ia]), a.z)
			+ corner(b.x, clampi(b.y, lo_[ib], hi_[ib]), b.z)) * 0.5, n_[ia] + n_[ib]])
	var best := []
	for k in 2:
		var p: Vector3 = bords[k][0]
		var q: Vector3 = bords[k + 1][0]
		var t := clampf((p.y - haut) / (p.y - q.y), 0.0, 1.0) if absf(p.y - q.y) > 0.01 else (1.0 if k == 0 else 0.0)
		var o := p.lerp(q, t)
		var n := (bords[k][1] as Vector3).lerp(bords[k + 1][1], t)
		var ici := [snappedf(absf(o.y - haut), 0.01), absf(k + t - 1.0), o, n.normalized() if n.length() > 0.01 else Vector3.UP, d]
		if best.is_empty() or [ici[0], ici[1]] < [best[0], best[1]]:
			best = ici
	return best


## Le triangle `t` coupé par blocs : [case que le viseur y prend (case_visee),
## sommets, normale, y, côté], pour ce qui touche les hauteurs `entre`. Une seule face
## couvre plusieurs blocs dans une pente raide ; ailleurs, un seul morceau.
func _tranches(t: int, entre := Vector2i(0, WS.WORLD_HEIGHT)) -> Array:
	var p := pos[t * 3]
	var q := pos[t * 3 + 1]
	var r := pos[t * 3 + 2]
	var code := cells[t]
	var n := (r - p).cross(q - p).normalized()
	var tout := PackedVector3Array([p, q, r])
	if code >> 16 != UP:
		return [[Vector3i(code & 15, (code >> 8) & 0xFF, (code >> 4) & 15), tout, n, 0, DIRS[code >> 16]]]
	var out := []
	var bas := floori(minf(p.y, minf(q.y, r.y)))
	var haut := floori(maxf(p.y, maxf(q.y, r.y)))
	for y in range(maxi(bas, entre.x), mini(haut, entre.y - 1) + 1):
		var part := tout if bas == haut else _entre(tout, y, y + 1)
		if part.size() < 3:
			continue
		var vise := case_visee(code, _milieu(part), n)
		if not out.is_empty() and out[-1][0] == vise[0]: # la même case : un seul morceau
			out[-1][1] = _entre(tout, out[-1][3], y + 1)
		else:
			out.append([vise[0], part, n, y, vise[1]])
	return out


## Morceaux du sol montré où le viseur prend la case `c` (repère du carré) :
## [sommets, normale, face (cells)].
func morceaux(c: Vector3i) -> Array:
	var out := []
	for t in range(starts[c.z * SIZE + c.x], starts[c.z * SIZE + c.x + 1]):
		for m: Array in _tranches(t):
			if m[0] == c:
				out.append([m[1], m[2], cells[t]])
	return out


## Les morceaux de la case `c` que le repère de visée cerne et peint. Un minerai se
## montre par ses pierres : un éclat de face trop petit pour en porter (AIRE_MIN) ne
## ferait qu'un petit triangle perdu à côté d'elles.
func reperes(c: Vector3i) -> Array:
	var tous := morceaux(c)
	if not grappes.has(c):
		return tous
	var faces := {} # face (cells) -> ses morceaux
	for m: Array in tous:
		(faces.get_or_add(m[2], []) as Array).append(m)
	var out := []
	for face: Array in faces.values():
		if _mesurer(face)[0] >= AIRE_MIN:
			out.append_array(face)
	return out


## Aire, milieu, normale moyenne et sommets de morceaux [[sommets, normale, …], …].
static func _mesurer(morceaux_: Array) -> Array:
	var aire := 0.0
	var milieu := Vector3.ZERO
	var n := Vector3.ZERO
	var coins := PackedVector3Array()
	for m: Array in morceaux_:
		var part: PackedVector3Array = m[0]
		var centre := _milieu(part)
		var a := 0.0
		for k in part.size():
			a += (part[k] - centre).cross(part[(k + 1) % part.size()] - centre).length() * 0.5
		aire += a
		milieu += centre * a
		n += (m[1] as Vector3) * a
		coins.append_array(part)
	return [aire, milieu / aire if aire > 0.0 else milieu, n.normalized(), coins]


## La grappe de la case `c`, bloc `id` : sur chaque face qui la montre, une grosse
## pierre (de rayon `mini_` au moins) et quelques petites autour, à demi prises dans
## la roche.
func _grappe(c: Vector3i, id: int, faces: Dictionary, grosses: Dictionary, mini_: float) -> void:
	var tirage := WorldFeatures.hash2(c.y, x0 + c.x, z0 + c.z)
	var ici := []
	for face: int in faces:
		var mesure := _mesurer(faces[face])
		var code: int = faces[face][0][2]
		var milieu: Vector3 = mesure[1]
		var coins: PackedVector3Array = mesure[3]
		var axe := (mesure[2] as Vector3).lerp(Vector3.UP, REDRESSE).normalized()
		var grosse := clampf(sqrt(mesure[0]) * GROSSE, mini_, RAYONS.y)
		_pierre(id, milieu, axe, grosse, tirage, code)
		ici.append([milieu, axe, grosse, mesure[2]])
		var pas := maxi(coins.size() / PETITES.size(), 1)
		for k in PETITES.size():
			tirage = WorldFeatures.hash2(tirage, k, face)
			_pierre(id, milieu.lerp(coins[((tirage & 0xFF) % pas + k * pas) % coins.size()], ECART), axe,
				grosse * PETITES[k], tirage, code)
	grosses[c] = ici
	for d: Vector3i in VOISINES:
		for a: Array in grosses.get(c + d, []):
			var b: Array = ici[0]
			if (a[0] as Vector3).distance_to(b[0]) < LIEN_MAX:
				tirage = WorldFeatures.hash2(tirage, d.x + d.z, d.y)
				_pierre(id, (a[0] as Vector3).lerp(b[0], 0.5), ((a[1] as Vector3) + (b[1] as Vector3)).normalized(),
					minf(a[2], b[2]) * LIEN, tirage, faces.values()[0][0][2])
				break


## Une veine dont un seul bloc est à nu : autour de sa grosse pierre `g` ([milieu, axe,
## rayon, normale du sol]), une couture de pierres plus petites, en biais dans la pente.
func _trainee(c: Vector3i, id: int, code: int, g: Array) -> void:
	var n: Vector3 = g[3]
	var plat := n.cross(Vector3.UP)
	plat = plat.normalized() if plat.length() > 0.05 else Vector3.RIGHT
	var tirage := WorldFeatures.hash2(code, x0 + c.x, z0 + c.z)
	var biais := lerpf(TRAINE_BIAIS.x, TRAINE_BIAIS.y, (tirage & 0xFF) / 255.0) * (1.0 if tirage & 0x100 else -1.0)
	var le_long := plat.rotated(n, biais)
	for t in TRAINE:
		var o := _plaquer((g[0] as Vector3) + le_long * t.x + n.cross(le_long) * t.y, n)
		if o != Vector3.INF:
			tirage = WorldFeatures.hash2(tirage, c.y, code)
			_pierre(id, o, g[1], g[2] * t.z, tirage, code)


## Point du sol montré le plus près de `o` le long de `n`, à TRAINE_CREUX blocs au
## plus ; Vector3.INF s'il n'y en a pas dans ce carré.
func _plaquer(o: Vector3, n: Vector3) -> Vector3:
	var a := o + n * TRAINE_CREUX
	var b := o - n * TRAINE_CREUX
	var best := Vector3.INF
	for lz in range(maxi(floori(minf(a.z, b.z)), 0), mini(floori(maxf(a.z, b.z)), SIZE - 1) + 1):
		for lx in range(maxi(floori(minf(a.x, b.x)), 0), mini(floori(maxf(a.x, b.x)), SIZE - 1) + 1):
			for t in range(starts[lz * SIZE + lx], starts[lz * SIZE + lx + 1]):
				var ici: Variant = Geometry3D.segment_intersects_triangle(a, b, pos[t * 3], pos[t * 3 + 1], pos[t * 3 + 2])
				if ici != null and o.distance_to(ici) < o.distance_to(best):
					best = ici
	return best


## Une pierre taillée de rayon `r`, plantée en `o` le long de `axe` ; `code` : le bloc
## qu'elle montre et son côté.
func _pierre(id: int, o: Vector3, axe: Vector3, r: float, tirage: int, code: int) -> void:
	var cote := axe.cross(Vector3.RIGHT if absf(axe.x) < 0.7 else Vector3.BACK).normalized()
	var b := Basis(cote, axe, cote.cross(axe)) * Basis(Vector3.UP, (tirage >> 8 & 0xFF) / 255.0 * TAU)
	var modele: Array = _taillees[id][(tirage >> 16) % MODELES]
	grappe_pos.append_array(Transform3D(b.scaled(Vector3.ONE * r), o) * (modele[0] as PackedVector3Array))
	grappe_nrm.append_array(Transform3D(b, Vector3.ZERO) * (modele[1] as PackedVector3Array))
	grappe_col.append_array(modele[2])
	for t in (modele[2] as PackedColorArray).size() / 3:
		grappe_cells.append(code)


## Les pierres de la case `c` gonflées de `releve` blocs : un liseré tout autour, une
## fois dessinées par leur envers. Le contour du sol, lui, passe dessous.
func coque(c: Vector3i, releve: float) -> PackedVector3Array:
	var plage: Vector2i = grappes.get(c, Vector2i.ZERO)
	var part := grappe_pos.slice(plage.x * 3, plage.y * 3)
	var dehors := {} # sommet -> somme des normales de ses facettes
	for i in range(0, part.size(), 3):
		var n := (part[i + 2] - part[i]).cross(part[i + 1] - part[i]).normalized()
		for k in 3:
			dehors[part[i + k]] = dehors.get(part[i + k], Vector3.ZERO) + n
	for i in part.size():
		part[i] += (dehors[part[i]] as Vector3).normalized() * releve
	return part


## Une pierre de rayon 1, pied sous le sol (y < 0) : l'enveloppe de quelques points
## tirés de `k`, donc des facettes nettes comme une cassure, plus claires vers le
## haut. [positions, normales, couleurs], sans dessous.
static func _tailler(k: int, couleur: Color) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741 + k
	var pts: Array[Vector3] = []
	for rang: Array in [[5, 0.86, 1.06, -0.55, -0.50], [4, 0.58, 0.92, 0.12, 0.42], [2, 0.12, 0.46, 0.52, 0.78]]:
		var tour := rng.randf() * TAU
		for i: int in rang[0]:
			var a: float = tour + TAU * (i + rng.randf_range(-0.22, 0.22)) / float(rang[0])
			pts.append(Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(rang[1], rang[2]) + Vector3.UP * rng.randf_range(rang[3], rang[4]))
	var out := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			for l in range(j + 1, pts.size()):
				var n := (pts[l] - pts[i]).cross(pts[j] - pts[i]).normalized()
				var d := pts.map(func(p: Vector3) -> float: return n.dot(p - pts[i]))
				if d.max() > 0.0001 and d.min() < -0.0001:
					continue # une face a tous les autres points du même côté
				var face: Array[Vector3] = [pts[i], pts[j], pts[l]]
				if d.max() > 0.0001:
					n = -n
					face = [pts[i], pts[l], pts[j]]
				if n.y < -0.6:
					continue
				var teinte := couleur * lerpf(TEINTES.x, TEINTES.y, clampf(0.45 * n.y + rng.randf() * 0.6, 0.0, 1.0))
				teinte.a = 0.0
				for p in face:
					out[0].append(p)
					out[1].append(n)
					out[2].append(teinte)
	return out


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


## Vrai si la colonne (lx, lz), à sec sur la grille, montre son sol plus bas que la mer,
## à GREVE cases de l'eau au plus : la nappe passe dessus aussi. La ligne d'eau suit alors
## la pente, jusqu'au bout d'une grève ; arrêtée à une case de l'eau, elle y faisait un
## escalier. Une cuvette de pré sans eau tout près reste à sec.
func _rive(shape: WorldShape, lx: int, lz: int) -> bool:
	var h := h_[(lz + MARGIN) * w + lx + MARGIN]
	if edited_cols.has((lz + MARGIN) * w + lx + MARGIN):
		# Du sol, d'origine ou posé dans l'eau : ses flancs s'arrondissent, la nappe d'à côté
		# s'arrêterait avant eux.
		return _nat[_id(lx, WS.SEA_LEVEL - 1, lz)] == 1 \
			and (_touche_l_eau(lx, lz) or _top(lx, maxi(h, WS.SEA_LEVEL), lz).y < WS.SEA_LEVEL and _pres_de_l_eau(shape, lx, lz))
	if h < WS.SEA_LEVEL:
		return false
	for k in 4:
		var cx := lx + (k & 1)
		var cz := lz + (k >> 1)
		# Le coin d'origine d'abord : il écarte presque tout, sans calcul.
		if s_[(cz + 1) * c_ + cx + 1] < WS.SEA_LEVEL and corner(cx, h, cz).y < WS.SEA_LEVEL:
			return _pres_de_l_eau(shape, lx, lz)
	return false


func _pres_de_l_eau(shape: WorldShape, lx: int, lz: int) -> bool:
	for z in range(lz - MARGIN, lz + MARGIN + 1):
		for x in range(lx - MARGIN, lx + MARGIN + 1):
			if h_[(z + MARGIN) * w + x + MARGIN] < WS.SEA_LEVEL:
				return true
	if _alentour.is_empty(): # rare : une colonne sur deux dans chaque sens, une fois
		_alentour.append(Vector2.INF)
		for z in range(-GREVE, SIZE + GREVE, 2):
			for x in range(-GREVE, SIZE + GREVE, 2):
				if (h_[(z + MARGIN) * w + x + MARGIN] if _lue(x, z) else shape.surface_height(x0 + x, z0 + z)) < WS.SEA_LEVEL:
					_alentour.append(Vector2(x, z))
	for p in _alentour:
		if p.distance_squared_to(Vector2(lx, lz)) <= GREVE * GREVE:
			return true
	return false


func _nappe_d_eau(lx: int, lz: int, dx: int, dz: int) -> void:
	var a := Vector3(lx, WS.SEA_LEVEL, lz)
	var b := a + Vector3(dx, 0, dz)
	for p: Vector3 in [a, Vector3(b.x, a.y, a.z), b, a, b, Vector3(a.x, a.y, b.z)]:
		wpos.append(p)


## Toute l'eau du carré : le dessus en grands rectangles (deux triangles au large au lieu
## de deux par bloc) ; au bord d'un trou à sec, elle s'arrondit et descend jusqu'à lui
## (_nappe_penchee) ; dans ce qu'un joueur a ouvert plus bas, sous un plafond, une face par
## bloc d'eau découvert.
func _eau(shape: WorldShape) -> void:
	var haut := WS.SEA_LEVEL - 1
	var la := PackedByteArray()
	la.resize(SIZE * SIZE)
	for lz in SIZE:
		for lx in SIZE:
			var eau := _en_eau(lx, lz)
			if not eau and not _rive(shape, lx, lz):
				continue
			if not _touche_un_trou(lx, lz):
				la[lz * SIZE + lx] = 1
			elif eau or _touche_l_eau(lx, lz) or _pres_d_un_trou_ouvert(lx, lz):
				_nappe_penchee(lx, lz)
			else:
				_nappe_au_bord(lx, lz)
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
		if c.x < 0 or c.z < 0 or c.x >= SIZE or c.z >= SIZE or p.y > haut or _opaque[ed[p]] == 1 or _mouille(c.x, c.y, c.z):
			continue
		for d in 6:
			if _mouille(c.x + DIRS[d].x, c.y + DIRS[d].y, c.z + DIRS[d].z):
				if DIRS[d].y == 0 and _decouvert(c.x, c.z, c.x + DIRS[d].x, c.z + DIRS[d].z) > haut - p.y:
					continue # la nappe descend jusque-là
				var r: Array = RING[d]
				for k: int in [0, 1, 2, 0, 2, 3]:
					wpos.append(Vector3(c + r[k]))


static func _rangee(la: PackedByteArray, lx: int, lz: int, dx: int) -> bool:
	for x in range(lx, lx + dx):
		if la[lz * SIZE + x] == 0:
			return false
	return true


## Vrai si la colonne (lx, lz) a de l'eau à découvert au ras de la mer. Sous une motte
## posée sur l'eau, il y en a aussi : ses angles arrondis laissent voir le dessous.
func _en_eau(lx: int, lz: int) -> bool:
	var haut := WS.SEA_LEVEL - 1
	var i := (lz + MARGIN) * w + lx + MARGIN
	if not edited_cols.has(i):
		return h_[i] <= haut
	var dessus := _id(lx, haut + 1, lz)
	return _mouille(lx, haut, lz) and (_opaque[dessus] == 0 or _nat[dessus] == 1)


## Vrai si la case est pleine d'eau, ou si l'on y a posé dans l'eau de quoi ne pas l'emplir
## (un pieu, une lanterne…) : la mer passe autour.
func _mouille(lx: int, y: int, lz: int) -> bool:
	var id := _id(lx, y, lz)
	return id == Blocks.WATER or _bears(id) and y >= h_[(lz + MARGIN) * w + lx + MARGIN]


## Vrai si l'une des huit colonnes autour de (lx, lz) a de l'eau à découvert.
func _touche_l_eau(lx: int, lz: int) -> bool:
	for d in NEAR:
		if d != Vector2i.ZERO and _en_eau(lx + d.x, lz + d.y):
			return true
	return false


## Vrai si un joueur a ouvert la colonne (lx, lz) au ras de la mer : un trou à sec, l'eau
## n'y coule pas.
func _troue(lx: int, lz: int) -> bool:
	var id: int = ed.get(Vector3i(x0 + lx, WS.SEA_LEVEL - 1, z0 + lz), Blocks.WATER)
	return id != Blocks.WATER and _opaque[id] == 0 and not _mouille(lx, WS.SEA_LEVEL - 1, lz)


## Vrai si la colonne (lx, lz) touche un tel trou, même par un coin.
func _touche_un_trou(lx: int, lz: int) -> bool:
	if not edited_cols.has((lz + MARGIN) * w + lx + MARGIN):
		return false
	for d in NEAR:
		if _troue(lx + d.x, lz + d.y):
			return true
	return false


## Vrai si un trou d'à côté de (lx, lz) touche l'eau du large.
func _pres_d_un_trou_ouvert(lx: int, lz: int) -> bool:
	for d in NEAR:
		if _troue(lx + d.x, lz + d.y) and _touche_l_eau(lx + d.x, lz + d.y):
			return true
	return false


## La nappe d'une case de grève au bord d'un trou : elle s'arrête où s'arrête le sol
## montré, dont la lèvre a reculé ; le carré entier laisserait un ruban d'eau en l'air
## dans le trou. Un coin que touche aussi l'eau du large garde sa place, comme elle.
func _nappe_au_bord(lx: int, lz: int) -> void:
	var y := h_[(lz + MARGIN) * w + lx + MARGIN] - 1
	var r := PackedInt32Array()
	for o: Vector3i in RING[UP]:
		r.append(_coin(lx + o.x, y + o.y, lz + o.z))
	var bord := PackedVector3Array()
	var tour := _outline(_key(lx, y, lz), UP, r)
	var k := 0
	for q in tour:
		var ici := Vector3(fp_[q].x, WS.SEA_LEVEL, fp_[q].z)
		var a: Vector3i = RING[UP][k & 3]
		if k < 4 and q == r[k]:
			k += 1
			var trou := false
			var large := false
			for m in 4:
				var cx := lx + a.x - (m & 1)
				var cz := lz + a.z - (m >> 1)
				trou = trou or _troue(cx, cz)
				large = large or _en_eau(cx, cz)
			bord.append(ici if trou and not large else Vector3(lx + a.x, WS.SEA_LEVEL, lz + a.z))
		else: # le milieu d'un côté : seul celui du trou n'est partagé avec aucune nappe
			var avant: Vector3i = RING[UP][k - 1]
			if _troue(lx + a.x + avant.x - 1, lz + a.z + avant.z - 1):
				bord.append(ici)
	var milieu := Vector3(lx + 0.5, WS.SEA_LEVEL, lz + 0.5)
	for i in bord.size():
		wpos.append(bord[i - 1])
		wpos.append(bord[i])
		wpos.append(milieu)


## Blocs de haut, depuis la mer, où le trou (lx, lz) touche l'eau de la colonne (ex, ez) :
## la hauteur que la nappe descend. VERSANT au plus.
func _decouvert(lx: int, lz: int, ex: int, ez: int) -> int:
	for k in VERSANT:
		var y := WS.SEA_LEVEL - 1 - k
		var id := _id(lx, y, lz)
		if _opaque[id] == 1 or _mouille(lx, y, lz) or not _mouille(ex, y, ez):
			return k
	return VERSANT


## La nappe d'une case au bord d'un trou que touche l'eau du large. L'eau n'y coule pas
## (WorldShape : un trou reste à sec) : arrêtée net, elle se tenait debout, comme une
## vitre. Elle s'arrondit, et descend en pente jusqu'au pied du trou. Sa hauteur ne dépend
## que de la distance aux trous d'à côté : deux cases voisines, ou deux carrés, se joignent.
func _nappe_penchee(lx: int, lz: int) -> void:
	var trous := PackedVector3Array() # coin de la case, et ce que l'eau y descend
	for d in NEAR:
		var x := lx + d.x
		var z := lz + d.y
		if d == Vector2i.ZERO or not _troue(x, z):
			continue
		var chute := 1
		for c: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			chute = maxi(chute, _decouvert(x, z, x + c.x, z + c.y))
		trous.append(Vector3(x, chute, z))
	var points := PackedVector3Array()
	for k in (PAS_PENTE + 1) * (PAS_PENTE + 1):
		var x := lx + float(k % (PAS_PENTE + 1)) / PAS_PENTE
		var z := lz + float(k / (PAS_PENTE + 1)) / PAS_PENTE
		var bas := 0.0
		for t in trous:
			var loin := Vector2(maxf(maxf(t.x - x, x - t.x - 1.0), 0.0), maxf(maxf(t.z - z, z - t.z - 1.0), 0.0)).length()
			bas = maxf(bas, t.y * (1.0 - smoothstep(0.0, PENTE, loin)))
		points.append(Vector3(x, WS.SEA_LEVEL - bas, z))
	for r in PAS_PENTE:
		for c in PAS_PENTE:
			var a := r * (PAS_PENTE + 1) + c
			var b := a + PAS_PENTE + 2
			for k: int in [a, a + 1, b, a, b, b - 1]:
				wpos.append(points[k])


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
