class_name OuvrageMesh
extends RefCounted
## Ouvrages des joueurs : les blocs posés restent sur la grille (collisions,
## visée, règles inchangées) mais se montrent comme une construction : planches
## continues d'un bloc à l'autre, poteaux aux angles, poutre en haut des murs,
## soubassement, vitres jointes dans un seul châssis, toits en pente là où les
## blocs montent en escalier, débord de toit partout ailleurs, lanternes et feux
## en objets. Calculé dans un thread, avec le relief du carré.
##
## Sommets : COLOR (a = lueur), UV (longueurs en blocs : x le long du fil, y en
## travers), CUSTOM0 (genre, hasard, ombre, 0).

enum Genre { PLANCHE, POUTRE, TOIT, BRIQUE, TAILLE, METAL, FLAMME, LUEUR, VITRE }

## Blocs dessinés ici ; leur cube du monde n'est plus dessiné (BlockLibrary).
const DESSINES: Array[int] = [Blocks.PLANKS, Blocks.LOG, Blocks.GLASS, Blocks.BRICKS, Blocks.CUT_STONE,
	Blocks.LANTERN, Blocks.CAMPFIRE]
## Blocs pleins qui cachent la face d'un voisin.
const PLEINS: Array[int] = [Blocks.PLANKS, Blocks.BRICKS, Blocks.CUT_STONE]
## Colonnes lues autour du carré (angles, toits, lumière derrière une vitre).
const PORTEE := 6

const POTEAU := 0.17 # côté d'un poteau d'angle
const SAILLIE := 0.045 # ce dont poteaux et poutres dépassent du mur
const SABLIERE := 0.17 # hauteur de la poutre en haut d'un mur
const SOUBASSEMENT := 0.2
const DEBORD := 0.42 # débord d'un toit
const EPAISSEUR := 0.13 # rive d'un toit
const CHASSIS := 0.085 # largeur du châssis d'une vitre
const RONDIN := 0.40 # rayon d'un tronc posé
const LUMIERE_VITRE := 5 # blocs entre une vitre chaude et sa lumière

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
var _allure: Allure
var _toits := {} # Vector3i -> bool (gardé)
var _o := Vector3.ZERO # origine du maillage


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
		if not DESSINES.has(id) or not carre.has_point(Vector2i(c.x, c.z)):
			continue
		match id:
			Blocks.LOG:
				_rondin(c)
			Blocks.GLASS:
				_vitre(c)
			Blocks.LANTERN:
				_lanterne(c)
			Blocks.CAMPFIRE:
				_feu(c)
			_:
				_plein(c, id)


## Radeau : un pont de planches posé sur des rondins, dans la même place que
## ses blocs (dessus à y = 1). Faux si la structure n'est pas un pont plein.
func construire_radeau(blocs: Dictionary, taille: Vector3i, allure: Allure) -> bool:
	if taille.y != 1 or blocs.size() != taille.x * taille.z:
		return false
	for c: Vector3i in blocs:
		if blocs[c] != Blocks.PLANKS:
			return false
	_b = blocs
	_allure = allure
	var rondin := _couleur(Genre.POUTRE, Blocks.LOG)
	var planche := _couleur(Genre.PLANCHE, Blocks.PLANKS)
	for i in taille.x:
		var bout := 0.10 + 0.14 * float(WorldFeatures.hash2(3, i, 1) & 0xFF) / 255.0
		_cylindre(Vector3(i + 0.5, 0.40, -bout), Vector3(i + 0.5, 0.40, taille.z + bout), 0.41, 0.39, allure.pans_rondin(), rondin, Genre.POUTRE)
	var n := taille.z * 3
	var large := float(taille.z) / n
	for i in n:
		var h := WorldFeatures.hash2(5, i, 2)
		var g := 0.02 + 0.10 * float(h & 0xFF) / 255.0
		var d := 0.02 + 0.10 * float((h >> 8) & 0xFF) / 255.0
		var ton := 0.88 + 0.2 * float((h >> 16) & 0xFF) / 255.0
		_boite(Vector3(-g, 0.83, i * large + 0.015), Vector3(taille.x + d, 1.0, (i + 1) * large - 0.015), 0,
			Color(planche.r * ton, planche.g * ton, planche.b * ton, 0.0), Genre.POUTRE)
	return true


func est_vide() -> bool:
	return p0.is_empty() and p1.is_empty()


## Maillage de la construction (null : rien).
func maillage(allure: Allure) -> ArrayMesh:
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
		m.surface_set_material(0, allure.matiere_ouvrage())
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
	return not _sol(c) and (_relief == null or c.y >= WS.SEA_LEVEL)


func _couvre(c: Vector3i) -> bool:
	return _est_plein(c) or _sol(c)


# --- Toits ------------------------------------------------------------------------

## Vrai si la planche `c` est en haut d'un toit : rien au-dessus, et du vide
## sur deux blocs sous elle ou sous une voisine (à une marche près).
func _toit(c: Vector3i) -> bool:
	var v: Variant = _toits.get(c)
	if v != null:
		return v
	var oui := false
	if _relief != null and _id(c) == Blocks.PLANKS and not _b.get(c + Vector3i.UP, Blocks.AIR) != Blocks.AIR:
		for dy in range(-1, 2):
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var n := c + Vector3i(dx, dy, dz)
					if not oui and _id(n) == Blocks.PLANKS and _b.get(n + Vector3i.UP, Blocks.AIR) == Blocks.AIR \
							and _air(n + Vector3i.DOWN) and _air(n + Vector3i(0, -2, 0)):
						oui = true
	_toits[c] = oui
	return oui


## Hauteur du dessus du toit de la colonne voisine (à une marche de `y`), ou NAN.
func _dessus(x: int, y: int, z: int) -> float:
	for dy: int in [0, 1, -1]:
		if _toit(Vector3i(x, y + dy, z)):
			return y + dy + 1.0
	return NAN


## Hauteurs des quatre coins du toit `c` : [x- z-, x+ z-, x+ z+, x- z+]. Les
## marches se fondent en pente ; au bord, la pente continue.
func _coins(c: Vector3i) -> Array[float]:
	var t := c.y + 1.0
	var out: Array[float] = []
	for s: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		var hx := _dessus(c.x + s.x, c.y, c.z)
		if is_nan(hx):
			var o := _dessus(c.x - s.x, c.y, c.z)
			hx = t if is_nan(o) else 2.0 * t - o
		var hz := _dessus(c.x, c.y, c.z + s.y)
		if is_nan(hz):
			var o := _dessus(c.x, c.y, c.z - s.y)
			hz = t if is_nan(o) else 2.0 * t - o
		var hd := _dessus(c.x + s.x, c.y, c.z + s.y)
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
		var plus_bas := toit and _toit(n + Vector3i.DOWN)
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
		var ua := a.x + a.z if d.x == 0 else a.z + a.x
		var ub := b.x + b.z if d.x == 0 else b.z + b.x
		_quad(a, b, Vector3(b.x, y, b.z), Vector3(a.x, y, a.z),
			[Vector2(ua, a.y), Vector2(ub, b.y), Vector2(ub, y), Vector2(ua, y)], k, genre, 0.5, 0.0)
	if _relief != null and id == Blocks.PLANKS:
		_charpente(c, toit)


## Poteaux d'angle, poutre en haut du mur, soubassement.
func _charpente(c: Vector3i, toit: bool) -> void:
	var y := float(c.y)
	var mur := _est_plein(c + Vector3i.UP) or _est_plein(c + Vector3i.DOWN)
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
			_lisse(c, d, y - 0.05, y + SOUBASSEMENT, SAILLIE * 1.6, _couleur(Genre.TAILLE, Blocks.CUT_STONE), Genre.TAILLE)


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
	for d in COTES:
		bord[d] = is_nan(_dessus(c.x + d.x, c.y, c.z + d.z)) and not _couvre(c + d)
	# Bornes du pan, débords compris, et hauteur en tout point (bilinéaire prolongée).
	var x0 := x - (DEBORD if bord[Vector3i(-1, 0, 0)] else 0.0)
	var x1 := x + 1.0 + (DEBORD if bord[Vector3i(1, 0, 0)] else 0.0)
	var z0 := z - (DEBORD if bord[Vector3i(0, 0, -1)] else 0.0)
	var z1 := z + 1.0 + (DEBORD if bord[Vector3i(0, 0, 1)] else 0.0)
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
	_cylindre(pied, o + dir, RONDIN, RONDIN, _allure.pans_rondin(), _couleur(Genre.POUTRE, Blocks.LOG), Genre.POUTRE)


## Hauteur montrée de ce qui porte la case `c`.
func _appui(c: Vector3i) -> float:
	return _relief.appui(c.x, c.y, c.z) if _relief != null else float(c.y)


func _vitre(c: Vector3i) -> void:
	var en_x := _tient(c + Vector3i(1, 0, 0)) or _tient(c + Vector3i(-1, 0, 0))
	var en_z := _tient(c + Vector3i(0, 0, 1)) or _tient(c + Vector3i(0, 0, -1))
	var axe := Vector3i(1, 0, 0) if en_x or not en_z else Vector3i(0, 0, 1) # sens de la largeur
	var ep := Vector3(0, 0, 1) if axe.x != 0 else Vector3(1, 0, 0)
	var o := Vector3(c) + ep * 0.5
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
		_boite(o - s, o + l + Vector3.UP * 0.07 + s, 0 if axe.x != 0 else 2, bois, Genre.POUTRE)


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
		var r := 0.10 + g * 0.05
		_cylindre(p - Vector3.UP * 0.08, p + Vector3.UP * (0.07 + g * 0.05), r * 1.15, r * 0.6, 6,
			pierre.darkened(0.15 + g * 0.2), Genre.METAL)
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


static func _custom(genre: int, hasard: float, ombre: float) -> int:
	return genre | (int(clampf(hasard, 0.0, 1.0) * 255.0) << 8) | (int(clampf(ombre, 0.0, 1.0) * 255.0) << 16)


## Quadrilatère a b c d, dans le sens des aiguilles d'une montre vu de dehors.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uvs: Array, k: Color, genre: int, hasard: float,
		ombre: float) -> void:
	var n := (c - a).cross(b - a) + (d - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	var info := _custom(genre, hasard, ombre)
	for i: int in [0, 1, 2, 0, 2, 3]:
		p0.append((a if i == 0 else (b if i == 1 else (c if i == 2 else d))) - _o)
		n0.append(n)
		c0.append(k)
		u0.append(uvs[i])
		k0.append(info)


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
