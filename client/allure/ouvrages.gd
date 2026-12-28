class_name OuvrageMesh
extends RefCounted
## Ouvrages des joueurs : les blocs posés restent sur la grille (collisions,
## visée, règles inchangées) mais se montrent comme une construction : planches
## continues d'un bloc à l'autre, poteaux aux angles, poutre en haut des murs,
## soubassement, vitres jointes dans un seul châssis, toits en pente là où les
## blocs montent en escalier, débord de toit partout ailleurs, lanternes, feux,
## couchettes et blocs sculptés en objets. Calculé dans un thread, avec le relief
## du carré.
##
## Sommets : COLOR (a = lueur), UV (longueurs en blocs : x le long du fil, y en
## travers), CUSTOM0 (genre, hasard, ombre, mousse). Toit moussu : hasard = bosse
## du coussin (1 au sommet) ; BRIN : UV.x 1 pétale, UV.y hauteur (0 à 1).
## TAILLE : des blocs de pierre et leurs joints ; PIERRE : un objet taillé dans une seule.

enum Genre { PLANCHE, POUTRE, TOIT, BRIQUE, TAILLE, METAL, FLAMME, LUEUR, VITRE, BRIN, LAINE, PIERRE }

## Blocs dessinés ici, avec ceux que l'on sculpte (Blocks.is_carved) : `dessine` ; leur
## cube du monde n'est plus dessiné (BlockLibrary).
const DESSINES: Array[int] = [Blocks.PLANKS, Blocks.LOG, Blocks.GLASS, Blocks.BRICKS, Blocks.CUT_STONE,
	Blocks.LANTERN, Blocks.CAMPFIRE, Blocks.BUNK, Blocks.SAIL]
## Blocs pleins qui cachent la face d'un voisin.
const PLEINS: Array[int] = [Blocks.PLANKS, Blocks.BRICKS, Blocks.CUT_STONE]
## Colonnes lues autour du carré (angles, toits, lumière derrière une vitre).
const PORTEE := 6

const POTEAU := 0.17 # côté d'un poteau d'angle
const SAILLIE := 0.045 # ce dont poteaux et poutres dépassent du mur
const SABLIERE := 0.17 # hauteur de la poutre en haut d'un mur
const SOUBASSEMENT := 0.2
const DEBORD := 0.42 # débord d'un toit
const TENU := 127 << 24 # dernière part de CUSTOM0, hors d'un toit : ce coin n'ondule pas (_au_sol)
const TOIT_VOISIN := 2 # blocs : un mur épais, sous le même toit, en est aussi
const TROU := 2 # blocs : un vide de cette largeur au plus, entre deux pans, est un trou du toit
const EPAISSEUR := 0.13 # rive d'un toit
## Ce dont un mur s'arrête sous le pan qu'il porte : l'aventure peinte fait onduler le toit
## trois fois plus que les murs, et leur haut passerait au travers des bardeaux nus.
const SOUS_LE_TOIT := 0.05
const CHASSIS := 0.085 # largeur du châssis d'une vitre
const RONDIN := 0.40 # rayon d'un tronc posé
## Bout scié d'un tronc, du bord au cœur : [part du rayon, ton] ; ton : 0 écorce,
## 1 bois clair, entre les deux un cerne.
const CERNES := [[0.90, 0.0], [0.86, 1.0], [0.60, 0.94], [0.54, 0.5], [0.47, 0.96], [0.22, 0.5]]
const ECORCE := 0.05 # creux de ses sillons, en part du rayon
const SCULPTE_HAUT := 1.04 # haut d'un bloc sculpté, depuis le bas de sa case
const SCULPTE_LARGE := 0.98
const SCULPTE_MAX := 1.45 # on n'étire pas un petit objet au-delà
const SCULPTE_PIED := 0.03 # ce qui touche le sol, dans sa forme
const GRAINS := {Blocks.GRAIN_WOOD: Genre.POUTRE, Blocks.GRAIN_STONE: Genre.PIERRE} # matière d'un bloc sculpté
const LUMIERE_VITRE := 5 # blocs entre une vitre chaude et sa lumière
const PLANCHE_MAX := 5.0 # longueur d'une planche de pont
const LIT_BORD := 0.13 # la couchette : ce qui la sépare du bord de son bloc, sur les côtés
const LIT_DEBORD := 0.32 # ce dont elle dépasse au pied, si la place y est
const LIT_TETE := 0.99 # hauteurs du chevet, du pied, du matelas
const LIT_PIED := 0.80
const LIT_PIED_BAS := 0.61 # sans la place : les pieds de qui y dort passent par-dessus
const LIT_MATELAS := 0.62
const CORDE := Color("cdb78c")

## Toit moussu (Allure.mousse_du_toit) : taille des coussins et des nappes
## (par bloc), épaisseur, part couverte, ourlet qui retombe sur la rive.
const MOUSSE_COUSSIN := 1.35
const MOUSSE_NAPPE := 0.23
const MOUSSE_FOND := 0.05
const MOUSSE_BOSSE := 0.13
const MOUSSE_PART := 0.76
const MOUSSE_OURLET := 0.17
const MOUSSE_SEUIL := 0.42 # au-dessous : bardeaux nus
const FLEURS_TOIT: Array[Color] = [Color("fff3da"), Color("f7c9b4"), Color("f8d777")]

const COTES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

## Surface opaque puis vitres : [positions, normales, couleurs, uv, custom].
var p0 := PackedVector3Array()
var n0 := PackedVector3Array()
var c0 := PackedColorArray()
var u0 := PackedVector2Array()
var k0 := PackedInt32Array()
var p1 := PackedVector3Array()
var n1 := PackedVector3Array()
var c1 := PackedColorArray()
var u1 := PackedVector2Array()

## Feux de camp (haut des flammes, repère du carré) : l'allure y met sa fumée.
var foyers := PackedVector3Array()

var _b: Dictionary
var _relief: ReliefMesh # sol d'origine, ou null (radeau)
var _a_bord := false # sur un radeau : le sol est son pont, l'eau est dessous
var _allure: Allure
var _toits := {} # Vector3i -> bool (gardé)
var _tenus := {} # Vector3i -> bool (gardé)
var _sculptes := {} # id -> Sculpt (gardé)
var _coussins: FastNoiseLite
var _nappes: FastNoiseLite
var _o := Vector3.ZERO # origine du maillage


static func dessine(id: int) -> bool:
	return DESSINES.has(id) or Blocks.is_carved(id)


## Blocs `blocs` (case du monde -> id) dont la colonne est dans `carre`.
func construire(blocs: Dictionary, carre: Rect2i, relief: ReliefMesh, allure: Allure = null) -> void:
	_b = blocs
	_relief = relief
	_allure = allure if allure != null else VisualSettings.allure()
	_o = Vector3(carre.position.x, 0, carre.position.y)
	var cases := blocs.keys()
	cases.sort()
	for c: Vector3i in cases:
		var id: int = blocs[c]
		if dessine(id) and carre.has_point(Vector2i(c.x, c.z)):
			_bloc(c, id)


func _bloc(c: Vector3i, id: int) -> void:
	match id:
		Blocks.LOG:
			_rondin(c)
		Blocks.GLASS:
			_vitre(c)
		Blocks.LANTERN:
			_lanterne(c)
		Blocks.CAMPFIRE:
			_feu(c)
		Blocks.BUNK:
			_couchette(c)
		Blocks.SAIL:
			_pied_de_mat(c)
		_ when Blocks.is_carved(id):
			_sculpte(c, id)
		_:
			_plein(c, id)


## À bord d'un radeau : les blocs `blocs` (case du radeau -> id montré), avec
## les mêmes murs, toits, vitres et feux qu'à terre, sans soubassement de pierre
## ni sol. Rend ceux qu'aucune allure ne dessine : l'appelant les montre en cubes.
func construire_a_bord(blocs: Dictionary, allure: Allure) -> Dictionary:
	_b = blocs
	_a_bord = true
	_allure = allure
	var reste := {}
	var pont: Array[Vector3i] = []
	var cases := blocs.keys()
	cases.sort()
	for c: Vector3i in cases:
		var id: int = blocs[c]
		if c.y == 0 and id == Blocks.PLANKS:
			pont.append(c)
		elif dessine(id):
			_bloc(c, id)
		else:
			reste[c] = id
	_pont(pont)
	return reste


## Pont de planches posé sur des rondins, dans la place de ses blocs (dessus à
## y = 1). Bouts des rondins et des planches dépassent un peu, chacun à sa façon,
## là où rien ne les touche.
func _pont(cases: Array[Vector3i]) -> void:
	var rondin := _couleur(Genre.POUTRE, Blocks.LOG)
	var planche := _couleur(Genre.PLANCHE, Blocks.PLANKS)
	for c in cases:
		if _id(c + Vector3i.FORWARD) != Blocks.PLANKS: # un rondin par file, de l'avant vers l'arrière
			var fin := c
			while _id(fin + Vector3i.BACK) == Blocks.PLANKS:
				fin += Vector3i.BACK
			var bout := 0.10 + 0.14 * float(WorldFeatures.hash2(3, c.x, 1 + maxi(c.z, 0)) & 0xFF) / 255.0
			_cylindre(Vector3(c.x + 0.5, 0.40, c.z - (0.0 if _b.has(c + Vector3i.FORWARD) else bout)),
				Vector3(c.x + 0.5, 0.40, fin.z + 1.0 + (0.0 if _b.has(fin + Vector3i.BACK) else bout)),
				0.41, 0.39, _allure.pans_rondin(), rondin, Genre.POUTRE)
		if _id(c + Vector3i.LEFT) != Blocks.PLANKS: # et trois planches en travers par rang
			var fin := c
			while _id(fin + Vector3i.RIGHT) == Blocks.PLANKS:
				fin += Vector3i.RIGHT
			# Dessous, d'un bord à l'autre : un joint montre du bois sombre, jamais l'eau.
			_boite(Vector3(c.x + 0.01, 0.79, c.z), Vector3(fin.x + 0.99, 0.845, c.z + 1.0), 0, rondin.darkened(0.35), Genre.POUTRE)
			for i in range(c.z * 3, c.z * 3 + 3):
				var h := WorldFeatures.hash2(5, i, 2)
				var x := c.x - (0.0 if _b.has(c + Vector3i.LEFT) else 0.02 + 0.10 * float(h & 0xFF) / 255.0)
				var x1 := fin.x + 1.0 + (0.0 if _b.has(fin + Vector3i.RIGHT) else 0.02 + 0.10 * float((h >> 8) & 0xFF) / 255.0)
				var rang := 0
				while x < x1:
					var r := WorldFeatures.hash2(5, i, 2 + rang)
					# Un pont large demande plusieurs planches bout à bout, sans jour entre elles (il se
					# verrait comme une griffure) : leur ton les distingue.
					var bout := x1 if x1 - x <= PLANCHE_MAX else x + PLANCHE_MAX * (0.5 + 0.35 * float((r >> 4) & 0xFF) / 255.0)
					var ton := 0.88 + 0.2 * float((r >> 16) & 0xFF) / 255.0
					_boite(Vector3(x, 0.83, i / 3.0 + 0.015), Vector3(bout, 1.0, (i + 1) / 3.0 - 0.015), 0,
						Color(planche.r * ton, planche.g * ton, planche.b * ton, 0.0), Genre.POUTRE)
					x = bout
					rang += 1


func est_vide() -> bool:
	return p0.is_empty() and p1.is_empty()


## Maillage de la construction (null : rien). `mobile` : sur un radeau, dont les
## matières suivent le repère.
func maillage(allure: Allure, mobile := false) -> ArrayMesh:
	if est_vide():
		return null
	var m := ArrayMesh.new()
	if not p0.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p0
		a[Mesh.ARRAY_NORMAL] = n0
		a[Mesh.ARRAY_COLOR] = c0
		a[Mesh.ARRAY_TEX_UV] = u0
		a[Mesh.ARRAY_CUSTOM0] = k0.to_byte_array()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
			Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(0, allure.matiere_ouvrage(mobile))
	if not p1.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p1
		a[Mesh.ARRAY_NORMAL] = n1
		a[Mesh.ARRAY_COLOR] = c1
		a[Mesh.ARRAY_TEX_UV] = u1
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, allure.matiere_vitre())
	return m


# --- Voisinage -------------------------------------------------------------------

func _id(c: Vector3i) -> int:
	return _b.get(c, -1)


func _est_plein(c: Vector3i) -> bool:
	return PLEINS.has(_id(c))


## Vrai si la case est du sol d'origine (pas creusé).
func _sol(c: Vector3i) -> bool:
	if _relief == null or _b.has(c):
		return _relief != null and ReliefMesh.is_relief(_id(c))
	return c.y < _relief.hauteur(c.x - _relief.x0, c.z - _relief.z0)


## Vrai si rien n'occupe la case (ni bloc, ni sol, ni mer).
func _air(c: Vector3i) -> bool:
	if _b.has(c):
		return _b[c] == Blocks.AIR
	return not _sol(c) and c.y >= (0 if _a_bord else WS.SEA_LEVEL)


func _couvre(c: Vector3i) -> bool:
	return _est_plein(c) or _sol(c)


# --- Toits ------------------------------------------------------------------------

## Vrai si la planche `c` est en haut d'un toit : rien au-dessus, et du vide sur deux
## blocs sous elle, sous une autre du même étage, tout près, ou sous la marche d'à côté
## si les deux continuent le long du toit. Un haut de mur que le toit ne couvre pas
## encore n'en est pas, ni ce qu'on pose sur un toit, qui n'en défait pas le reste.
func _toit(c: Vector3i) -> bool:
	var v: Variant = _toits.get(c)
	if v != null:
		return v
	var oui := false
	if _planche_nue(c):
		for dz in range(-TOIT_VOISIN, TOIT_VOISIN + 1):
			for dx in range(-TOIT_VOISIN, TOIT_VOISIN + 1):
				oui = oui or _sur_vide(c + Vector3i(dx, 0, dz))
		for d in COTES:
			for cote: Vector3i in [Vector3i(d.z, 0, d.x), Vector3i(-d.z, 0, -d.x)]:
				if oui or not _planche_nue(c + cote):
					continue
				# Le bas d'un pan, sur son mur ; ou le coin d'un toit à quatre pans.
				oui = _marche(c + d + Vector3i.UP, cote) or _planche_nue(c + d) and _sur_vide(c + d + cote + Vector3i.UP)
				# Une faîtière sur un mur, un pan de chaque côté.
				oui = oui or not _sur_vide(c + Vector3i.DOWN) and _marche(c + d + Vector3i.DOWN, cote) and _marche(c - d + Vector3i.DOWN, cote)
	_toits[c] = oui
	return oui


## Vrai si `n` et la suivante, du côté `cote`, sont une marche de toit : du vide sous l'une.
func _marche(n: Vector3i, cote: Vector3i) -> bool:
	return _planche_nue(n) and _planche_nue(n + cote) and (_sur_vide(n) or _sur_vide(n + cote))


func _planche_nue(c: Vector3i) -> bool:
	return _id(c) == Blocks.PLANKS and _b.get(c + Vector3i.UP, Blocks.AIR) == Blocks.AIR


func _sur_vide(c: Vector3i) -> bool:
	return _id(c) == Blocks.PLANKS and _air(c + Vector3i.DOWN) and _air(c + Vector3i(0, -2, 0))


## Hauteur du dessus du toit d'à côté de `c`, du côté `d`, à une marche près, ou NAN.
## Une marche n'est une pente que si elle continue d'un bloc le long du toit : seule,
## une planche dressée à demi ne ressemblerait à rien.
func _dessus(c: Vector3i, d: Vector3i) -> float:
	for dy: int in [0, 1, -1]:
		var n := c + d + Vector3i.UP * dy
		if _toit(n) and (dy == 0 or _pente(c, n, Vector3i(d.z, 0, d.x)) or _pente(c, n, Vector3i(-d.z, 0, -d.x))):
			return n.y + 1.0
	return NAN


## Vrai si le vide à côté du toit `c`, du côté `d`, n'est qu'un trou : le même toit reprend
## en face. Le débord ne va pas au-dessus : il le cacherait à qui bâtit, et ferait une
## fente au plafond.
func _trou(c: Vector3i, d: Vector3i) -> bool:
	for k in range(2, TROU + 2):
		for dy: int in [0, 1, -1]:
			if _toit(c + d * k + Vector3i.UP * dy):
				return true
	return false


func _pente(c: Vector3i, n: Vector3i, cote: Vector3i) -> bool:
	return _toit(c + cote) and _toit(n + cote)


## Hauteurs des quatre coins du toit `c` : [x- z-, x+ z-, x+ z+, x- z+]. Les
## marches se fondent en pente ; au bord, celle qui descend continue.
func _coins(c: Vector3i) -> Array[float]:
	var t := c.y + 1.0
	var out: Array[float] = []
	for s: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		var dx := Vector3i(s.x, 0, 0)
		var dz := Vector3i(0, 0, s.y)
		var hx := _dessus(c, dx)
		var hz := _dessus(c, dz)
		# En biais : par un voisin, puis le sien (le même coin, vu des quatre pans).
		var hd := NAN if is_nan(hx) else _dessus(Vector3i(c.x + s.x, int(hx) - 1, c.z), dz)
		if is_nan(hd) and not is_nan(hz):
			hd = _dessus(Vector3i(c.x, int(hz) - 1, c.z + s.y), dx)
		if is_nan(hx):
			var o := _dessus(c, -dx)
			hx = t if is_nan(o) else minf(2.0 * t - o, t)
		if is_nan(hz):
			var o := _dessus(c, -dz)
			hz = t if is_nan(o) else minf(2.0 * t - o, t)
		if is_nan(hd):
			hd = hx + hz - t
		out.append((t + hx + hz + hd) * 0.25)
	return out


# --- Blocs ------------------------------------------------------------------------

func _plein(c: Vector3i, id: int) -> void:
	var genre: int = {Blocks.BRICKS: Genre.BRIQUE, Blocks.CUT_STONE: Genre.TAILLE}.get(id, Genre.PLANCHE)
	var k := _couleur(genre, id)
	var toit := id == Blocks.PLANKS and _toit(c)
	var y := float(c.y)
	var h: Array[float] = _coins(c) if toit else ([y + 1.0, y + 1.0, y + 1.0, y + 1.0] as Array[float])
	var x := float(c.x)
	var z := float(c.z)
	# Dessus.
	if toit:
		_dessus_toit(c, h)
	elif not _couvre(c + Vector3i.UP):
		_quad(Vector3(x, y + 1, z), Vector3(x + 1, y + 1, z), Vector3(x + 1, y + 1, z + 1), Vector3(x, y + 1, z + 1),
			[Vector2(x, z), Vector2(x + 1, z), Vector2(x + 1, z + 1), Vector2(x, z + 1)], k, genre, 0.5, 0.0)
	# Dessous.
	if not _couvre(c + Vector3i.DOWN):
		_quad(Vector3(x, y, z + 1), Vector3(x + 1, y, z + 1), Vector3(x + 1, y, z), Vector3(x, y, z),
			[Vector2(x, z + 1), Vector2(x + 1, z + 1), Vector2(x + 1, z), Vector2(x, z)], k, genre, 0.5, 0.5)
	# Côtés.
	for d in COTES:
		var n := c + d
		if _couvre(n):
			continue
		var plus_bas := toit and _dessus(c, d) < y + 0.5
		if plus_bas:
			continue # la pente du toit voisin la recouvre
		var a: Vector3 # à gauche vu de dehors, en haut
		var b: Vector3
		match d:
			Vector3i(1, 0, 0):
				a = Vector3(x + 1, h[2], z + 1)
				b = Vector3(x + 1, h[1], z)
			Vector3i(-1, 0, 0):
				a = Vector3(x, h[0], z)
				b = Vector3(x, h[3], z + 1)
			Vector3i(0, 0, 1):
				a = Vector3(x, h[3], z + 1)
				b = Vector3(x + 1, h[2], z + 1)
			_:
				a = Vector3(x + 1, h[1], z)
				b = Vector3(x, h[0], z)
		if toit:
			a.y -= SOUS_LE_TOIT
			b.y -= SOUS_LE_TOIT
		_pan_de_mur(a, b, y, k, genre)
	if id == Blocks.PLANKS:
		_charpente(c, toit)


## Face d'un bloc, de `y` au bord a b (a à gauche, vu de dehors). Ce qui dépasse d'un
## bloc, sous un toit en pente, est coupé là où le mur d'à côté a ses coins : tout ondule
## un peu (peint/ouvrage.gdshader), et un bord d'un seul tenant laisserait voir une fente.
func _pan_de_mur(a: Vector3, b: Vector3, y: float, k: Color, genre: int) -> void:
	var a1 := Vector3(a.x, minf(a.y, y + 1.0), a.z)
	var b1 := Vector3(b.x, minf(b.y, y + 1.0), b.z)
	for q: Array in [[a1, b1, Vector3(b.x, y, b.z), Vector3(a.x, y, a.z)], [a, b, b1, a1]]:
		_quad(q[0], q[1], q[2], q[3], q.map(func(p: Vector3) -> Vector2: return Vector2(p.x + p.z, p.y)), k, genre, 0.5, 0.0)


## Poteaux d'angle, poutre en haut du mur, soubassement (à bord, une lisse de bois
## sur le pont). Un seul rang n'est pas un mur : ses planches restent nues, à bord comme à
## terre (le pont n'est pas un rang), sinon chacune ressemble à une caisse.
func _charpente(c: Vector3i, toit: bool) -> void:
	var y := float(c.y)
	var mur := _est_plein(c + Vector3i.UP) or _est_plein(c + Vector3i.DOWN) and not (_a_bord and c.y == 1)
	if not mur or toit:
		return
	var bois := _couleur(Genre.POUTRE, Blocks.PLANKS)
	var pied := not _est_plein(c + Vector3i.DOWN) and _sol(c + Vector3i.DOWN)
	var fini := not _couvre(c + Vector3i.UP) and _id(c + Vector3i.UP) != Blocks.GLASS
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			if _couvre(c + Vector3i(sx, 0, 0)) or _couvre(c + Vector3i(0, 0, sz)) \
					or _id(c + Vector3i(sx, 0, 0)) == Blocks.GLASS or _id(c + Vector3i(0, 0, sz)) == Blocks.GLASS:
				continue
			var ex := c.x + (1.0 + SAILLIE - POTEAU if sx > 0 else -SAILLIE)
			var ez := c.z + (1.0 + SAILLIE - POTEAU if sz > 0 else -SAILLIE)
			_boite(Vector3(ex, y, ez), Vector3(ex + POTEAU, y + 1.0, ez + POTEAU), 1, bois, Genre.POUTRE)
	for d in COTES:
		var n := c + d
		if _couvre(n) or _id(n) == Blocks.GLASS:
			continue
		if fini:
			_lisse(c, d, y + 1.0 - SABLIERE, y + 1.0 + 0.02, SAILLIE * 1.4, bois, Genre.POUTRE)
		if pied:
			_lisse(c, d, y - 0.05, y + SOUBASSEMENT, SAILLIE * 1.6, _couleur(Genre.TAILLE, Blocks.CUT_STONE).darkened(0.35), Genre.TAILLE)
		elif _a_bord and c.y == 1 and _b.has(c + Vector3i.DOWN):
			_lisse(c, d, y - 0.01, y + SABLIERE * 0.8, SAILLIE * 1.2, bois, Genre.POUTRE)


## Poutre couchée le long du côté `d` de la case, de y0 à y1.
func _lisse(c: Vector3i, d: Vector3i, y0: float, y1: float, saillie: float, k: Color, genre: int) -> void:
	var lo := Vector3(c.x, y0, c.z)
	var hi := Vector3(c.x + 1.0, y1, c.z + 1.0)
	if d.x != 0:
		if d.x > 0:
			lo.x = hi.x - 0.1
			hi.x += saillie
		else:
			hi.x = lo.x + 0.1
			lo.x -= saillie
		if not _couvre(c + Vector3i(0, 0, -1)):
			lo.z -= saillie
		if not _couvre(c + Vector3i(0, 0, 1)):
			hi.z += saillie
	else:
		if d.z > 0:
			lo.z = hi.z - 0.1
			hi.z += saillie
		else:
			hi.z = lo.z + 0.1
			lo.z -= saillie
		if not _couvre(c + Vector3i(-1, 0, 0)):
			lo.x -= saillie
		if not _couvre(c + Vector3i(1, 0, 0)):
			hi.x += saillie
	_boite(lo, hi, 0 if d.x == 0 else 2, k, genre)


## Pan de toit, avec son débord et sa rive sur les bords libres.
func _dessus_toit(c: Vector3i, h: Array[float]) -> void:
	var k := _couleur(Genre.TOIT, Blocks.PLANKS)
	var rive := _couleur(Genre.POUTRE, Blocks.PLANKS)
	var x := float(c.x)
	var z := float(c.z)
	var gx := ((h[1] + h[2]) - (h[0] + h[3])) * 0.5
	var gz := ((h[2] + h[3]) - (h[0] + h[1])) * 0.5
	var bord := {}
	var avance := {}
	for d in COTES:
		bord[d] = is_nan(_dessus(c, d)) and not _couvre(c + d) and not _toit(c + d + Vector3i.UP) # ni sous plus haut que lui
		avance[d] = DEBORD if bord[d] and not _trou(c, d) else 0.0
	# Bornes du pan, débords compris, et hauteur en tout point (bilinéaire prolongée).
	var x0: float = x - avance[Vector3i(-1, 0, 0)]
	var x1: float = x + 1.0 + avance[Vector3i(1, 0, 0)]
	var z0: float = z - avance[Vector3i(0, 0, -1)]
	var z1: float = z + 1.0 + avance[Vector3i(0, 0, 1)]
	var y_ := func(px: float, pz: float) -> float:
		var fx := px - x
		var fz := pz - z
		return lerpf(lerpf(h[0], h[1], fx), lerpf(h[3], h[2], fx), fz) + 0.03
	var le_long_x := absf(gz) > absf(gx) # le fil des bardeaux suit la faîtière
	var raide := sqrt(1.0 + maxf(gx * gx, gz * gz))
	var uv_ := func(p: Vector3) -> Vector2:
		if le_long_x:
			return Vector2(p.x, (p.z if gz <= 0.0 else -p.z) * raide)
		return Vector2(p.z, (p.x if gx <= 0.0 else -p.x) * raide)
	var a := Vector3(x0, y_.call(x0, z0), z0)
	var b := Vector3(x1, y_.call(x1, z0), z0)
	var e := Vector3(x1, y_.call(x1, z1), z1)
	var f := Vector3(x0, y_.call(x0, z1), z1)
	var pas := _allure.mousse_du_toit()
	if pas > 0:
		_toit_moussu(c, pas, [x0, x1, z0, z1], y_, uv_, k, bord)
	else:
		_quad(a, b, e, f, [uv_.call(a), uv_.call(b), uv_.call(e), uv_.call(f)], k, Genre.TOIT, 0.5, 0.0)
	var bas := Vector3(0, -EPAISSEUR, 0)
	if x0 < x or x1 > x + 1.0 or z0 < z or z1 > z + 1.0:
		_quad(f + bas, e + bas, b + bas, a + bas, [Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0)],
			rive, Genre.PLANCHE, 0.5, 0.75)
	for q: Array in [[Vector3i(1, 0, 0), e, b], [Vector3i(-1, 0, 0), a, f], [Vector3i(0, 0, 1), f, e], [Vector3i(0, 0, -1), b, a]]:
		if not bord[q[0]]:
			continue
		var g: Vector3 = q[1]
		var i: Vector3 = q[2]
		var l := g.x + g.z
		_quad(g, i, i + bas, g + bas, [Vector2(l, EPAISSEUR), Vector2(l + g.distance_to(i), EPAISSEUR),
			Vector2(l + g.distance_to(i), 0), Vector2(l, 0)], rive, Genre.POUTRE, 0.5, 0.0)


## Mousse au point (x, z) du monde : [part couverte, bosse du coussin].
## Fonction pure du lieu : deux pans voisins se rejoignent sans fente.
func _mousse(x: float, z: float) -> Vector2:
	if _coussins == null:
		_coussins = FastNoiseLite.new()
		_coussins.seed = 57
		_coussins.noise_type = FastNoiseLite.TYPE_CELLULAR
		_coussins.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		_coussins.fractal_type = FastNoiseLite.FRACTAL_NONE
		_coussins.frequency = MOUSSE_COUSSIN
		_nappes = FastNoiseLite.new()
		_nappes.seed = 58
		_nappes.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_nappes.fractal_octaves = 3
		_nappes.fractal_gain = 0.6
		_nappes.frequency = MOUSSE_NAPPE
	var d := (_coussins.get_noise_2d(x, z) + 1.0) / 0.80
	return Vector2(clampf(MOUSSE_PART + _nappes.get_noise_2d(x, z) * 1.25, 0.0, 1.0), clampf(1.0 - d * d, 0.0, 1.0))


static func _epaisseur_mousse(m: Vector2) -> float:
	return smoothstep(MOUSSE_SEUIL - 0.08, 0.72, m.x) * (MOUSSE_FOND + MOUSSE_BOSSE * m.y)


## Pan de toit en petites mailles : les coussins de mousse sont de vrais
## volumes, qui débordent un peu sur la rive ; entre eux, le pan reste nu.
func _toit_moussu(c: Vector3i, pas: int, bornes: Array, y_: Callable, uv_: Callable, k: Color, bord: Dictionary) -> void:
	var xs := _mailles(c.x, bornes[0], bornes[1], pas)
	var zs := _mailles(c.z, bornes[2], bornes[3], pas)
	const E := 0.07
	var pts: Array = []
	for pz: float in zs:
		var rang: Array = []
		for px: float in xs:
			var m := _mousse(px, pz)
			var e := _epaisseur_mousse(m)
			var p := Vector3(px, y_.call(px, pz) + e, pz)
			var dx: float = (y_.call(px + E, pz) - y_.call(px - E, pz)) * 0.5
			var dz: float = (y_.call(px, pz + E) - y_.call(px, pz - E)) * 0.5
			if e > 0.0:
				dx += (_epaisseur_mousse(_mousse(px + E, pz)) - _epaisseur_mousse(_mousse(px - E, pz))) * 0.5
				dz += (_epaisseur_mousse(_mousse(px, pz + E)) - _epaisseur_mousse(_mousse(px, pz - E))) * 0.5
			rang.append([p, Vector3(-dx, E, -dz).normalized(), uv_.call(p), _custom(Genre.TOIT, m.y, 0.0, m.x), m])
		pts.append(rang)
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			# Pliée le long des bosses, jamais toujours dans le même sens : sinon
			# la mousse se raie en diagonale.
			var a: Array = pts[j][i]
			var b: Array = pts[j][i + 1]
			var d: Array = pts[j + 1][i]
			var e: Array = pts[j + 1][i + 1]
			if absf((a[4] as Vector2).y - (e[4] as Vector2).y) <= absf((b[4] as Vector2).y - (d[4] as Vector2).y):
				for q: Array in [a, b, e, a, e, d]:
					_pose(q, k)
			else:
				for q: Array in [a, b, d, b, e, d]:
					_pose(q, k)
	# Ourlet : la mousse retombe sur la rive des bords libres.
	var nx := xs.size() - 1
	var nz := zs.size() - 1
	for d: Vector3i in bord:
		if not bord[d]:
			continue
		var ligne: Array = []
		if d.x != 0:
			for j in nz + 1:
				ligne.append(pts[j][nx if d.x > 0 else 0])
		else:
			for i in nx + 1:
				ligne.append(pts[nz if d.z > 0 else 0][i])
		# Au coin de deux bords libres, les deux ourlets se rejoignent en biais.
		var coins: Array[Vector3] = []
		coins.resize(ligne.size())
		var autre := Vector3i(absi(d.z), 0, absi(d.x))
		if bord[-autre]:
			coins[0] = -Vector3(autre)
		if bord[autre]:
			coins[-1] = Vector3(autre)
		if d.x < 0 or d.z > 0:
			ligne.reverse()
			coins.reverse()
		# Trois rangs : le bord, le ventre qui dépasse, le bas rentré sous la rive.
		var rangs: Array = [ligne, [], []]
		for r in ligne.size():
			var q: Array = ligne[r]
			var dehors := Vector3(d) + coins[r]
			var m: Vector2 = q[4]
			var part := smoothstep(MOUSSE_SEUIL, 0.62, m.x)
			var p: Vector3 = q[0]
			var info := _custom(Genre.TOIT, m.y * 0.75, 0.0, m.x)
			var tombe := part * MOUSSE_OURLET * (0.55 + 0.75 * m.y)
			var v := p + dehors * (0.012 + 0.075 * part) - Vector3.UP * tombe * 0.45
			var w := p + dehors * (0.006 + 0.030 * part) - Vector3.UP * (tombe + 0.02)
			rangs[1].append([v, (dehors + Vector3.UP * 0.35).normalized(), q[2], info, m])
			rangs[2].append([w, (dehors - Vector3.UP * 0.55).normalized(), q[2], _custom(Genre.TOIT, 0.12, 0.35, m.x), m])
		for g in 2:
			for i in ligne.size() - 1:
				if (ligne[i][4] as Vector2).x < MOUSSE_SEUIL - 0.06 and (ligne[i + 1][4] as Vector2).x < MOUSSE_SEUIL - 0.06:
					continue
				for q: Array in [rangs[g][i + 1], rangs[g][i], rangs[g + 1][i], rangs[g][i + 1], rangs[g + 1][i], rangs[g + 1][i + 1]]:
					_pose(q, k)
	_herbes_du_toit(c, y_)


static func _mailles(debut: int, lo: float, hi: float, pas: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if lo < debut - 0.001:
		out.append_array([lo, (lo + debut) * 0.5])
	for i in pas + 1:
		out.append(debut + float(i) / pas)
	if hi > debut + 1.001:
		out.append_array([(hi + debut + 1.0) * 0.5, hi])
	return out


func _pose(q: Array, k: Color) -> void:
	p0.append((q[0] as Vector3) - _o)
	n0.append(q[1])
	c0.append(k)
	u0.append(q[2])
	k0.append(q[3])


## Brins et petites fleurs : au faîte surtout, quelques-uns dans les coussins.
func _herbes_du_toit(c: Vector3i, y_: Callable) -> void:
	var faite := true
	var plus_bas := 0
	for d in COTES:
		var v := _dessus(c, d)
		if not is_nan(v):
			faite = faite and v <= c.y + 1.001
			plus_bas += int(v < c.y + 0.5)
	faite = faite and plus_bas > 0
	var h := WorldFeatures.hash2(611, c.x, c.z)
	var touffes := 4 if faite else int(h % 100 < 22)
	for i in touffes:
		var r := WorldFeatures.hash2(612 + i, c.x, c.z)
		var px := c.x + float(r & 0xFF) / 255.0
		var pz := c.z + float((r >> 8) & 0xFF) / 255.0
		var m := _mousse(px, pz)
		if m.x < 0.55 and not faite:
			continue
		var o := Vector3(px, y_.call(px, pz) + _epaisseur_mousse(m) - 0.03, pz)
		var fleur := i % 2 == 1 or (not faite and r % 3 == 0)
		_touffe_toit(o, r, 1.0 if faite else 0.7, FLEURS_TOIT[(r >> 20) % FLEURS_TOIT.size()] if fleur else Color.BLACK)


func _touffe_toit(o: Vector3, r: int, taille: float, petale: Color) -> void:
	var vert := Color(0.30, 0.44, 0.11, 0.0)
	var brins := 5
	for b in brins:
		var g := WorldFeatures.hash2(640 + b, r & 0xFFFF, r >> 16)
		var t := TAU * (b + float(g & 0xFF) / 255.0) / brins
		var d := Vector3(cos(t), 0.0, sin(t))
		var cote := Vector3(-d.z, 0.0, d.x)
		var haut := taille * lerpf(0.17, 0.36, float((g >> 8) & 0xFF) / 255.0)
		var pied := o + d * 0.035
		var milieu := pied + d * haut * 0.22 + Vector3.UP * haut * 0.62
		var bout := pied + d * haut * 0.62 + Vector3.UP * haut
		var info := _custom(Genre.BRIN, float((g >> 16) & 0xFF) / 255.0, 0.0)
		for v: Array in [[pied - cote * 0.015, 0.0], [pied + cote * 0.015, 0.0], [milieu + cote * 0.012, 0.6],
				[pied - cote * 0.015, 0.0], [milieu + cote * 0.012, 0.6], [milieu - cote * 0.012, 0.6],
				[milieu - cote * 0.012, 0.6], [milieu + cote * 0.012, 0.6], [bout, 1.0]]:
			_pose([v[0], (Vector3.UP + d * 0.3).normalized(), Vector2(0.0, v[1]), info], vert)
	if petale == Color.BLACK:
		return
	var k := petale.srgb_to_linear()
	k.a = 0.0
	var a := float(r & 0x3F) / 63.0 * TAU
	var tete := o + Vector3(cos(a) * 0.05, taille * 0.27, sin(a) * 0.05)
	var face := (Vector3(cos(a), 1.1, sin(a))).normalized()
	var u := face.cross(Vector3.RIGHT).normalized()
	var w := face.cross(u)
	var info := _custom(Genre.BRIN, 0.5, 0.0)
	var tige := Vector3(-sin(a), 0.0, cos(a)) * 0.008
	for v: Array in [[o - tige, 0.0], [o + tige, 0.0], [tete, 0.8]]:
		_pose([v[0], Vector3.UP, Vector2(0.0, v[1]), info], vert)
	for i in 6:
		var p := tete + (u * cos(TAU * i / 6.0) + w * sin(TAU * i / 6.0)) * 0.060
		var q := tete + (u * cos(TAU * (i + 1) / 6.0) + w * sin(TAU * (i + 1) / 6.0)) * 0.060
		for v: Vector3 in [tete + face * 0.012, p, q]:
			_pose([v, face, Vector2(1.0, 0.8 if v == p or v == q else 1.0), info], k)


## Tronc posé : un rondin debout, ou couché s'il en touche un autre à plat.
func _rondin(c: Vector3i) -> void:
	var axe := 1
	if _id(c + Vector3i.UP) != Blocks.LOG and _id(c + Vector3i.DOWN) != Blocks.LOG:
		if _id(c + Vector3i(1, 0, 0)) == Blocks.LOG or _id(c + Vector3i(-1, 0, 0)) == Blocks.LOG:
			axe = 0
		elif _id(c + Vector3i(0, 0, 1)) == Blocks.LOG or _id(c + Vector3i(0, 0, -1)) == Blocks.LOG:
			axe = 2
	var o := Vector3(c) + Vector3.ONE * 0.5
	var dir := Vector3.ZERO
	dir[axe] = 0.5
	var pied := o - dir
	if axe == 1:
		pied.y = minf(pied.y, _appui(c) - 0.15) # va chercher le sol montré
	var pas := Vector3i.ZERO
	pas[axe] = 1
	_buche(pied, o + dir, not _bouche(c - pas), not _bouche(c + pas))


## Vrai si ce qui est en `c` cache le bout du tronc qui le touche.
func _bouche(c: Vector3i) -> bool:
	return _couvre(c) or _id(c) == Blocks.LOG


## Un tronc de `a` à `b` : l'écorce en sillons, et ses cernes aux bouts que l'on voit.
func _buche(a: Vector3, b: Vector3, bout_a: bool, bout_b: bool) -> void:
	var axe := (b - a).normalized()
	var u := axe.cross(Vector3.FORWARD if absf(axe.z) < 0.9 else Vector3.RIGHT).normalized()
	var v := axe.cross(u)
	var ecorce := _couleur(Genre.POUTRE, Blocks.LOG)
	var coeur := Color(Blocks.get_def(Blocks.LOG)["top_color"]).srgb_to_linear()
	coeur = Color(coeur.lightened(0.32), 0.0)
	var n := _allure.pans_rondin() # une arête sur deux est un creux
	var info := _custom(Genre.POUTRE, 0.4, 0.0)
	var tour: Array[Vector3] = []
	var rayon: Array[float] = []
	for i in n:
		var t := TAU * i / n
		tour.append(u * cos(t) + v * sin(t))
		rayon.append(RONDIN * (1.0 - (ECORCE if i % 2 == 1 else ECORCE * 0.4 * (1.0 + sin(i * 2.6)))))
	for i in n:
		var j := (i + 1) % n
		var ki := _ton(ecorce, 0.62 if i % 2 == 1 else 1.12)
		var kj := _ton(ecorce, 0.62 if j % 2 == 1 else 1.12)
		var l := a.distance_to(b)
		for e: Array in [[a, i, 0.0], [b, j, l], [a, j, 0.0], [a, i, 0.0], [b, i, l], [b, j, l]]:
			_pose([(e[0] as Vector3) + tour[e[1]] * rayon[e[1]], tour[e[1]], Vector2(e[2], RONDIN * TAU * i / n), info], ki if e[1] == i else kj)
	for bout: Array in [[a, -axe, bout_a], [b, axe, bout_b]]:
		if not bout[2]:
			continue
		var o: Vector3 = bout[0]
		var dehors: Vector3 = bout[1]
		for s in n:
			var i := s if dehors.dot(axe) < 0.0 else (s + 1) % n
			var j := (s + 1) % n if dehors.dot(axe) < 0.0 else s
			var de := 1.0 # part du rayon, au bord de l'anneau
			var ton := 0.0
			for c in CERNES.size() + 1:
				var vers: float = CERNES[c][0] if c < CERNES.size() else 0.0
				var suite: float = CERNES[c][1] if c < CERNES.size() else ton
				var coins := [[o + tour[i] * rayon[i] * de, ton], [o + tour[j] * rayon[j] * de, ton],
					[o + tour[j] * rayon[j] * vers, suite], [o + tour[i] * rayon[i] * vers, suite]]
				for k: int in ([0, 1, 2, 0, 2, 3] if vers > 0.0 else [0, 1, 2]):
					var p: Vector3 = coins[k][0]
					_pose([p, dehors, Vector2((p - o).dot(u), (p - o).dot(v)), info], _ton(ecorce, 0.7).lerp(coeur, coins[k][1]))
				de = vers
				ton = suite


static func _ton(k: Color, f: float) -> Color:
	return Color(k.r * f, k.g * f, k.b * f, k.a)


## Bloc sculpté (Blocks.is_carved) : l'objet de son icône (MatterMesh) à la taille du
## cube, posé sur le sol montré et tourné vers un côté libre, le même tant que rien
## ne vient s'y mettre. Sur une pente, son pied s'allonge jusqu'au sol le plus bas.
func _sculpte(c: Vector3i, id: int) -> void:
	if not _sculptes.has(id):
		_sculptes[id] = MatterMesh.sculpt(id, false)
	var pieces: Array = (_sculptes[id] as Sculpt).pieces
	var place := boite(pieces)
	var ici := place_sculpte(c, place, _appui(c), _couvre)
	var tour: Basis = ici[0]
	var ech: Vector3 = ici[1]
	var o: Vector3 = ici[2]
	var pied := o.y + place.position.y * ech.y
	var enfoui := maxf(pied - _relief.appui_bas(c.x, c.y, c.z), 0.0) if _relief != null else 0.0
	var genre: int = GRAINS[Blocks.carved_grain(id)]
	for i in pieces.size():
		var piece: Sculpt.Piece = pieces[i]
		var info := _custom(genre, fposmod(i * 0.381, 1.0), 0.0)
		for k in piece.pos.size():
			var p := piece.pos[k] * ech
			if piece.pos[k].y < place.position.y + SCULPTE_PIED:
				p.y -= enfoui
			var n := (piece.nrm[k] / ech).normalized()
			var teinte := piece.col[k].srgb_to_linear()
			teinte.a = 1.0 if piece.col[k].a < 0.5 else 0.0 # ce qui luit
			_pose([o + tour * p, tour * n, Vector2(p.x, p.z) if absf(n.y) > 0.6 else Vector2(p.y, p.x + p.z), info], teinte)


## Ce que tient la forme de ces pièces (Sculpt).
static func boite(pieces: Array) -> AABB:
	var place := AABB(pieces[0].pos[0], Vector3.ZERO)
	for piece: Sculpt.Piece in pieces:
		for p in piece.pos:
			place = place.expand(p)
	return place


## Où se dresse un bloc sculpté de la case `c`, de forme `place` (boite) : [le côté où il
## regarde (Basis), son échelle, son milieu]. `appui` : hauteur montrée de ce qui le porte ;
## `couvre` (case -> vrai) : un mur ou de la terre l'y cache. Les barques d'une pierre de
## passage se posent d'après elle (PassageBoats).
static func place_sculpte(c: Vector3i, place: AABB, appui: float, couvre: Callable) -> Array:
	var face := COTES[0]
	var h := WorldFeatures.hash2(c.y, c.x, c.z)
	for i in COTES.size():
		face = COTES[(h + i) % COTES.size()]
		if not couvre.call(c + face):
			break
	var pied := maxf(appui, c.y - 0.5)
	var large := minf(SCULPTE_MAX, SCULPTE_LARGE / maxf(place.size.x, place.size.z))
	var ech := Vector3(large, (c.y + SCULPTE_HAUT - pied) / place.size.y, large)
	return [Basis(Vector3.UP, atan2(face.x, face.z)), ech, Vector3(c.x + 0.5, pied - place.position.y * ech.y, c.z + 0.5)]


## Hauteur montrée de ce qui porte la case `c`.
func _appui(c: Vector3i) -> float:
	return _relief.appui(c.x, c.y, c.z) if _relief != null else float(c.y)


func _vitre(c: Vector3i) -> void:
	var en_x := _tient(c + Vector3i(1, 0, 0)) or _tient(c + Vector3i(-1, 0, 0))
	var en_z := _tient(c + Vector3i(0, 0, 1)) or _tient(c + Vector3i(0, 0, -1))
	var axe := Vector3i(1, 0, 0) if en_x or not en_z else Vector3i(0, 0, 1) # sens de la largeur
	var ep := Vector3(0, 0, 1) if axe.x != 0 else Vector3(1, 0, 0)
	var o := Vector3(c) + ep * 0.5
	var milieu := o
	var avance := _allure.vitre_au_dehors()
	if avance > 0.0: # vers le seul côté sans toit
		var e3 := Vector3i(ep)
		var devant := _abrite(c + e3)
		if devant != _abrite(c - e3):
			o += ep * avance * (-1.0 if devant else 1.0)
	var l := Vector3(axe)
	var k := _couleur(Genre.VITRE, Blocks.GLASS)
	k.a = 1.0 if _lumiere_pres(c) else 0.0
	var u := float(c.x + c.z)
	var a := o + Vector3.UP
	var b := o + l + Vector3.UP
	for v: Array in [[a, Vector2(u, c.y + 1)], [b, Vector2(u + 1, c.y + 1)], [o + l, Vector2(u + 1, c.y)],
			[a, Vector2(u, c.y + 1)], [o + l, Vector2(u + 1, c.y)], [o, Vector2(u, c.y)]]:
		p1.append(v[0] - _o)
		n1.append(ep)
		c1.append(k)
		u1.append(v[1])
	# Châssis : seulement au tour de l'ensemble des vitres.
	var bois := _couleur(Genre.POUTRE, Blocks.PLANKS)
	var e := ep * 0.07
	if _id(c + axe) != Blocks.GLASS:
		_boite(o + l * (1.0 - CHASSIS) - e, o + l + Vector3.UP + e, 1, bois, Genre.POUTRE)
	if _id(c - axe) != Blocks.GLASS:
		_boite(o - e, o + l * CHASSIS + Vector3.UP + e, 1, bois, Genre.POUTRE)
	if _id(c + Vector3i.UP) != Blocks.GLASS:
		_boite(o + Vector3.UP * (1.0 - CHASSIS) - e, o + l + Vector3.UP + e, 0 if axe.x != 0 else 2, bois, Genre.POUTRE)
	if _id(c + Vector3i.DOWN) != Blocks.GLASS:
		# Appui, qui dépasse des deux côtés du mur.
		var s := ep * (0.5 + SAILLIE * 2.2)
		_boite(milieu - s, milieu + l + Vector3.UP * 0.07 + s, 0 if axe.x != 0 else 2, bois, Genre.POUTRE)


## Vrai si quelque chose de bâti couvre la case, à PORTEE blocs au plus.
func _abrite(c: Vector3i) -> bool:
	for k in PORTEE:
		if _couvre(c + Vector3i(0, k, 0)):
			return true
	return false


func _tient(c: Vector3i) -> bool:
	return _couvre(c) or _id(c) == Blocks.GLASS or _id(c) == Blocks.LOG


func _lumiere_pres(c: Vector3i) -> bool:
	var r := LUMIERE_VITRE
	for p: Vector3i in _b:
		if (_b[p] == Blocks.LANTERN or _b[p] == Blocks.CAMPFIRE) and (p - c).length_squared() <= r * r:
			return true
	return false


func _lanterne(c: Vector3i) -> void:
	var o := Vector3(c.x + 0.5, _appui(c), c.z + 0.5)
	var metal := _couleur(Genre.METAL, Blocks.LANTERN)
	var lueur := _couleur(Genre.LUEUR, Blocks.LANTERN)
	lueur.a = 1.0
	if not _couvre(c + Vector3i.DOWN) and _tient(c + Vector3i.UP): # pendue
		o.y += 0.28
		_boite(o + Vector3(-0.02, 0.58, -0.02), o + Vector3(0.02, 0.73, 0.02), 1, metal, Genre.METAL)
	_boite(o + Vector3(-0.19, 0.0, -0.19), o + Vector3(0.19, 0.07, 0.19), 0, metal, Genre.METAL)
	_boite(o + Vector3(-0.125, 0.07, -0.125), o + Vector3(0.125, 0.41, 0.125), 1, lueur, Genre.LUEUR)
	for sx: float in [-0.15, 0.15]:
		for sz: float in [-0.15, 0.15]:
			_boite(o + Vector3(sx - 0.022, 0.05, sz - 0.022), o + Vector3(sx + 0.022, 0.43, sz + 0.022), 1, metal, Genre.METAL)
	_cylindre(o + Vector3(0, 0.41, 0), o + Vector3(0, 0.57, 0), 0.27, 0.06, 8, metal, Genre.METAL)
	_boite(o + Vector3(-0.05, 0.56, -0.05), o + Vector3(0.05, 0.62, 0.05), 1, metal, Genre.METAL)


func _feu(c: Vector3i) -> void:
	var o := Vector3(c.x + 0.5, _appui(c), c.z + 0.5)
	var pierre := _couleur(Genre.TAILLE, Blocks.CUT_STONE)
	for i in 8:
		var t := TAU * i / 8.0
		var g := float(WorldFeatures.hash2(c.y + i, c.x, c.z) & 0xFF) / 255.0
		var p := o + Vector3(cos(t), 0.02, sin(t)) * 0.44
		var r := 0.11 + g * 0.045
		_caillou(p + Vector3.UP * 0.01, Vector3(r * 1.15, r * (0.75 + g * 0.3), r), t, Color(pierre.lerp(Color("8a8074").srgb_to_linear(), 0.75).darkened(g * 0.22), 0.0)) # alpha 0 : sans lueur
	var bois := _couleur(Genre.POUTRE, Blocks.LOG)
	for i in 3:
		var t := TAU * i / 3.0 + 0.4
		var d := Vector3(cos(t), 0.0, sin(t))
		_cylindre(o + d * 0.36 + Vector3.UP * 0.05, o - d * 0.08 + Vector3.UP * 0.34, 0.07, 0.055, 6, bois, Genre.POUTRE)
	var feu := _couleur(Genre.FLAMME, Blocks.CAMPFIRE)
	feu.a = 1.0
	for i in 4:
		var t := TAU * i / 4.0
		var d := Vector3(cos(t), 0.0, sin(t)) * (0.10 if i > 0 else 0.0)
		var haut: float = [0.78, 0.55, 0.48, 0.6][i]
		var k := feu if i > 0 else Color(1.0, 0.85, 0.45, 1.0)
		_flamme(o + d + Vector3.UP * 0.08, haut, 0.13 if i > 0 else 0.1, k, i)
	foyers.append(o - _o + Vector3.UP * 0.6)


## Couchette : un châlit bas sur ses pieds, un matelas, un oreiller et une couverture de
## laine bordée. La tête est toujours du même côté (−z : à bord, vers l'avant) : rien de ce
## qu'on pose à côté ne la tourne, et l'oreiller y a toujours la même place : c'est là que
## se couche le Passeur (AvatarMotion.REST_ROOT). Son pied dépasse de son bloc là où rien
## ne gêne et où le sol continue, sinon elle serait plus large que longue ; bout à bout,
## deux n'en font qu'une, longue, et côte à côte, un grand lit.
func _couchette(c: Vector3i) -> void:
	var suite := func(d: Vector3i) -> bool: return _b.get(c + d, Blocks.AIR) == Blocks.BUNK
	var tete: bool = not suite.call(Vector3i.FORWARD)
	var bout: bool = not suite.call(Vector3i.BACK)
	var devant := c + Vector3i.BACK
	var sous := devant + Vector3i.DOWN
	var longue: bool = _b.get(devant, Blocks.AIR) == Blocks.AIR and not _sol(devant) \
		and (_sol(sous) or Blocks.is_solid(_b.get(sous, Blocks.AIR)))
	var o := Vector3(c)
	var pied := _appui(c) - c.y
	var x0 := 0.0 if suite.call(Vector3i.LEFT) else LIT_BORD
	var x1 := 1.0 if suite.call(Vector3i.RIGHT) else 1.0 - LIT_BORD
	var z0 := 0.02 if tete else 0.0
	var z1 := 1.0 if not bout else (1.0 + LIT_DEBORD if longue else 0.98)
	var bois := _couleur(Genre.POUTRE, Blocks.LOG)
	var clair := _couleur(Genre.PLANCHE, Blocks.PLANKS)
	var laine := func(k: Color) -> Color: return Color(k.srgb_to_linear(), 0.0)
	var pose := func(lo: Vector3, hi: Vector3, sens: int, k: Color, genre: int) -> void: _boite(o + lo, o + hi, sens, k, genre)
	# Chevets : deux montants, des planches entre eux, une traverse ronde ; le pied, plus bas.
	for chevet: Array in [[tete, z0, LIT_TETE], [bout, z1 - 0.09, LIT_PIED if longue else LIT_PIED_BAS]]:
		if not chevet[0]:
			continue
		var z: float = chevet[1]
		var haut: float = chevet[2]
		for x: float in [x0, x1 - 0.09]:
			pose.call(Vector3(x, pied, z), Vector3(x + 0.09, haut, z + 0.09), 1, bois, Genre.POUTRE)
		pose.call(Vector3(x0 + 0.06, 0.36, z + 0.025), Vector3(x1 - 0.06, haut - 0.07, z + 0.065), 0, clair, Genre.PLANCHE)
		_cylindre(o + Vector3(x0 - 0.02, haut - 0.03, z + 0.045), o + Vector3(x1 + 0.02, haut - 0.03, z + 0.045), 0.042, 0.042, 8, bois, Genre.POUTRE)
	# Longerons, fond, matelas.
	for x: float in [x0 + 0.01, x1 - 0.06]:
		pose.call(Vector3(x, 0.30, z0 + 0.05 * float(tete)), Vector3(x + 0.05, 0.47, z1 - 0.05 * float(bout)), 2, bois.lightened(0.04), Genre.POUTRE)
	var m0 := z0 + (0.08 if tete else 0.0)
	var m1 := z1 - (0.08 if bout else 0.0)
	pose.call(Vector3(x0 + 0.03, 0.40, m0), Vector3(x1 - 0.03, 0.45, m1), 2, clair, Genre.POUTRE)
	pose.call(Vector3(x0 + 0.02, 0.45, m0), Vector3(x1 - 0.02, LIT_MATELAS, m1), 2, laine.call(MatterMesh.LINEN), Genre.LAINE)
	# Couverture qui retombe des deux côtés, drap rabattu, bandes tissées d'un bord à l'autre.
	var c0 := m0 + (0.40 if tete else 0.0)
	pose.call(Vector3(x0 - 0.02, 0.36, c0), Vector3(x1 + 0.02, LIT_MATELAS + 0.045, m1), 2, laine.call(Color(Blocks.get_def(Blocks.BUNK)["top_color"])), Genre.LAINE)
	if tete:
		pose.call(Vector3(x0 - 0.026, 0.42, c0 - 0.07), Vector3(x1 + 0.026, LIT_MATELAS + 0.056, c0 + 0.04), 0, laine.call(MatterMesh.LINEN), Genre.LAINE)
	var bandes := maxi(roundi((m1 - c0) / 0.25), 1)
	for i in bandes:
		var z := lerpf(c0 + 0.04 * float(tete), m1, (i + 0.65) / bandes)
		pose.call(Vector3(x0 - 0.025, 0.37, z), Vector3(x1 + 0.025, LIT_MATELAS + 0.051, z + 0.045), 0, laine.call(MatterMesh.STRIPE), Genre.LAINE)
	if tete:
		_caillou(o + Vector3((x0 + x1) * 0.5, LIT_MATELAS + 0.045, m0 + 0.17), Vector3((x1 - x0) * 0.40, 0.10, 0.145), 0.0,
			laine.call(MatterMesh.LINEN.lightened(0.3)), Genre.LAINE)


## Pied du mât d'une voile (le mât et la toile : VoileMesh) : un râtelier de bois
## autour, ses cabillots, et la corde lovée qui y pend.
func _pied_de_mat(c: Vector3i) -> void:
	var o := Vector3(c) + Vector3(0.5, 0.0, 0.5)
	var pied := _appui(c) - c.y
	var bois := _couleur(Genre.POUTRE, Blocks.LOG)
	var clair := _couleur(Genre.PLANCHE, Blocks.PLANKS)
	var corde := Color(CORDE.srgb_to_linear(), 0.0)
	_cylindre(o + Vector3.UP * pied, o + Vector3.UP, 0.115, 0.088, 8, bois, Genre.POUTRE)
	_boite(o + Vector3(-0.21, pied, -0.21), o + Vector3(0.21, 0.13, 0.21), 0, bois.darkened(0.1), Genre.POUTRE)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var p := o + Vector3(x * 0.38, 0.0, z * 0.38)
			_boite(p + Vector3(-0.055, pied, -0.055), p + Vector3(0.055, 0.80, 0.055), 1, bois, Genre.POUTRE)
			_boite(p + Vector3(-0.07, 0.80, -0.07), p + Vector3(0.07, 0.845, 0.07), 0, clair, Genre.POUTRE)
	for cote in 4:
		var d := Vector3(COTES[cote])
		var long := Vector3(absf(d.z), 0.0, absf(d.x))
		var m := o + d * 0.38
		var demi := long * 0.33 + d.abs() * 0.05
		_boite(m - demi + Vector3.UP * 0.60, m + demi + Vector3.UP * 0.70, 0 if long.x > 0.0 else 2, clair, Genre.POUTRE)
		for i: int in [-1, 0, 1]:
			var q := m + long * 0.20 * i
			_cylindre(q + Vector3.UP * 0.52, q + Vector3.UP * 0.82, 0.017, 0.026, 5, bois.lightened(0.05), Genre.POUTRE)
			if (i + cote) % 2 == 0:
				_corde_lovee(q + d * 0.075 + Vector3.UP * 0.45, long, 0.075 + 0.012 * cote, 0.19, corde)


## Une corde lovée qui pend, à plat dans le plan de `long` et de la verticale.
func _corde_lovee(o: Vector3, long: Vector3, large: float, haut: float, k: Color) -> void:
	const TOUR := 9
	for i in TOUR:
		var a := TAU * i / TOUR
		var b := TAU * (i + 1) / TOUR
		_cylindre(o + long * sin(a) * large + Vector3.UP * cos(a) * haut, o + long * sin(b) * large + Vector3.UP * cos(b) * haut,
			0.024, 0.024, 4, k, Genre.LAINE)


## Pierre ronde du foyer (ou oreiller).
func _caillou(o: Vector3, r: Vector3, tour: float, k: Color, genre := Genre.METAL) -> void:
	var b := Basis(Vector3.UP, -tour)
	var info := _custom(genre, 0.5, 0.0)
	const C := 8
	for i in range(1, 5):
		for j in C:
			var q: Array = []
			for v: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i - 1, j + 1), Vector2i(i, j), Vector2i(i - 1, j + 1), Vector2i(i - 1, j)]:
				var h := lerpf(-0.35, 1.0, v.x / 4.0) * PI * 0.5
				var a := TAU * v.y / C
				var d := Vector3(cos(h) * cos(a), sin(h), cos(h) * sin(a))
				q.append([o + b * (d * r), (b * (d / r)).normalized(), Vector2(v.y, v.x) * 0.1, info])
			for v: Array in q:
				_pose(v, k)


func _flamme(o: Vector3, haut: float, r: float, k: Color, rang: int) -> void:
	var debut := p0.size()
	_cylindre(o, o + Vector3.UP * haut * 0.35, r * 0.7, r, 6, k, Genre.FLAMME)
	_cylindre(o + Vector3.UP * haut * 0.35, o + Vector3.UP * haut, r, 0.0, 6, k, Genre.FLAMME)
	for i in range(debut, p0.size()):
		u0[i] = Vector2(0, (p0[i].y + _o.y - o.y) / haut)
		k0[i] = _custom(Genre.FLAMME, rang * 0.23, 0.0)


# --- Primitives ---------------------------------------------------------------------

func _couleur(genre: int, id: int) -> Color:
	var k := _allure.couleur_ouvrage(genre, id).srgb_to_linear()
	k.a = 0.0
	return k


static func _custom(genre: int, hasard: float, ombre: float, mousse := 0.0) -> int:
	return genre | (int(clampf(hasard, 0.0, 1.0) * 255.0) << 8) | (int(clampf(ombre, 0.0, 1.0) * 255.0) << 16) \
		| (int(clampf(mousse, 0.0, 1.0) * 127.0) << 24)


## Quadrilatère a b c d, dans le sens des aiguilles d'une montre vu de dehors.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uvs: Array, k: Color, genre: int, hasard: float,
		ombre: float) -> void:
	var n := (c - a).cross(b - a) + (d - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	var info := _custom(genre, hasard, ombre)
	var mur := genre == Genre.PLANCHE or genre == Genre.BRIQUE or genre == Genre.TAILLE
	for i: int in [0, 1, 2, 0, 2, 3]:
		var p := a if i == 0 else (b if i == 1 else (c if i == 2 else d))
		p0.append(p - _o)
		n0.append(n)
		c0.append(k)
		u0.append(uvs[i])
		k0.append(info | TENU if mur and _au_sol(p) else info)


## Vrai si `p` est un coin de la grille que touche le sol. Tout ondule d'un doigt à
## l'image (peint/ouvrage.gdshader), sauf là : contre un ouvrage, le sol est à sa place
## exacte, et rien n'est dessiné entre eux ; un doigt d'écart y montrait le ciel.
func _au_sol(p: Vector3) -> bool:
	if _relief == null or p != p.round():
		return false
	var c := Vector3i(p)
	if not _tenus.has(c):
		var tient := false
		for i in 8:
			tient = tient or _sol(c - Vector3i(i & 1, (i >> 1) & 1, i >> 2))
		_tenus[c] = tient
	return _tenus[c]


## Boîte de lo à hi, fil le long de `axe` (0 x, 1 y, 2 z).
func _boite(lo: Vector3, hi: Vector3, axe: int, k: Color, genre: int) -> void:
	var g := float(WorldFeatures.hash2(roundi(lo.y * 8.0), roundi(lo.x * 8.0), roundi(lo.z * 8.0)) & 0xFF) / 255.0
	for f in 6:
		var a := f / 2
		var s := f % 2
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		var q: Array[Vector3] = []
		for m: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
			var p := Vector3.ZERO
			p[a] = hi[a] if s == 1 else lo[a]
			p[u] = hi[u] if m.x == 1 else lo[u]
			p[v] = hi[v] if m.y == 1 else lo[v]
			q.append(p)
		if s == 0:
			q.reverse()
		var uvs := []
		for p in q:
			uvs.append(Vector2(p[axe], p[u] if u != axe else p[v]) if a != axe else Vector2(p[u], p[v]))
		_quad(q[0], q[1], q[2], q[3], uvs, k, genre, g, 0.0)


## Tronc de cône de `a` (rayon ra) à `b` (rayon rb), bouts fermés.
func _cylindre(a: Vector3, b: Vector3, ra: float, rb: float, cotes: int, k: Color, genre: int) -> void:
	var axe := (b - a).normalized()
	var u := axe.cross(Vector3.FORWARD if absf(axe.z) < 0.9 else Vector3.RIGHT).normalized()
	var v := axe.cross(u).normalized()
	var l := a.distance_to(b)
	var g := float(WorldFeatures.hash2(roundi(a.y * 8.0), roundi(a.x * 8.0), roundi(a.z * 8.0)) & 0xFF) / 255.0
	var info := _custom(genre, g, 0.0)
	var penche := (ra - rb) / maxf(l, 0.001)
	for i in cotes:
		var t0 := TAU * i / cotes
		var t1 := TAU * (i + 1) / cotes
		var d0 := u * cos(t0) + v * sin(t0)
		var d1 := u * cos(t1) + v * sin(t1)
		var m0 := (d0 + axe * penche).normalized()
		var m1 := (d1 + axe * penche).normalized()
		var x0 := t0 * maxf(ra, rb)
		var x1 := t1 * maxf(ra, rb)
		for e: Array in [[a + d0 * ra, m0, Vector2(0, x0)], [b + d1 * rb, m1, Vector2(l, x1)], [a + d1 * ra, m1, Vector2(0, x1)],
				[a + d0 * ra, m0, Vector2(0, x0)], [b + d0 * rb, m0, Vector2(l, x0)], [b + d1 * rb, m1, Vector2(l, x1)],
				[b, axe, Vector2(0, 0)], [b + d1 * rb, axe, Vector2(x1, 0)], [b + d0 * rb, axe, Vector2(x0, 0)],
				[a, -axe, Vector2(0, 0)], [a + d0 * ra, -axe, Vector2(x0, 0)], [a + d1 * ra, -axe, Vector2(x1, 0)]]:
			p0.append((e[0] as Vector3) - _o)
			n0.append(e[1])
			c0.append(k)
			u0.append(e[2])
			k0.append(info)
