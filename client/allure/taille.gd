class_name ArbreTaille
extends RefCounted
## Essai : un arbre entamé, taillé dans SON dessin (le maillage de l'allure), jamais
## remplacé par un autre. Le tronc se coupe net à la hauteur d'un bloc, une entaille
## le creuse au-dessus du pied, et la couronne se creuse là où des feuilles sont
## parties. Calcul pur sur des tableaux (thread) ; marche pour toute allure dont les
## arbres suivent ArbreMesh (COLOR.a : 0 bois, plus de 0,45 feuillage).
##
## Tout est dans le repère de l'arbre : origine au milieu de sa colonne, au bas de
## son premier rondin ; y = 1 est donc le dessus du pied, sur la grille.

const ENTAILLE := 0.62 # hauteur du cône de l'entaille, au-dessus du pied (blocs)
const CREUX_MAX := 0.74 # part du rayon ôtée juste avant la chute
const CREUX_MIN := 0.34
## Le bois mis à nu : pâle sous une écorce brune, miel sous une écorce claire (sinon
## l'entaille s'y lirait comme un pansement). [aubier, cerne, cœur].
const BOIS_NU := [[Color("d9c09a"), Color("b28d66"), Color("c4a27a")], [Color("dcb487"), Color("b98c60"), Color("cb9f72")]]
const ECORCE_CLAIRE := 0.42 # clarté (linéaire) d'où l'on passe de l'un à l'autre
## Bandes d'une tranche, du bord au cœur : [part du rayon, couleur (0 : écorce)].
const BANDES := [[1.0, 0], [0.90, 1], [0.66, 2], [0.58, 1], [0.34, 2], [0.26, 3], [0.0, 3]]
enum { BOIS = 1, FEUILLES = 2 }
const PRES2 := 4.2 # carré de la portée d'une feuille sur le dessin (blocs)

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var pieces := PackedFloat32Array() # CUSTOM0 : centre de la touche, hasard (chute)
var _nu: Array[Color] = [] # écorce au bord de la coupe, aubier, cerne, cœur (linéaire)
var _coupes := {} # hauteur -> segments [a, b] du bois coupé là


## Un arbre taillé. `a` : tableaux du maillage de l'allure ; `la` : où il se dresse,
## dans le repère de l'arbre ; `tranches` : ce qui reste du tronc, [bas, haut, part
## creusée au pied (0 : coupe droite)] ; `parties`, `restent` : feuilles (centres).
static func tailler(a: Array, la: Transform3D, tranches: Array, parties: PackedVector3Array,
		restent: PackedVector3Array, quoi := BOIS | FEUILLES, avec_pieces := false) -> ArbreTaille:
	var t := ArbreTaille.new()
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n := (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate() # `a` est gardé d'un arbre à l'autre
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	p = la * p
	var bn := la.basis.inverse().transposed()
	for i in n.size():
		n[i] = (bn * n[i]).normalized()
	t._choisir_bois(c)
	var i := 0
	var feuillage := not restent.is_empty() and quoi & FEUILLES
	var vus := {}
	while i < p.size():
		if c[i].a < 0.45:
			if quoi & BOIS:
				t._bois(p, n, c, u, i, tranches)
			i += 3
			continue
		var g := _groupe(p, c, i)
		if feuillage:
			t._touche(p, n, c, u, i, g, parties, restent, vus, avec_pieces)
		i += g
	t._fermer(tranches)
	return t


func _choisir_bois(c: PackedColorArray) -> void:
	var e := Color(0, 0, 0)
	var n := 0
	for i in range(0, c.size(), 3):
		if c[i].a < 0.45:
			e += c[i]
			n += 1
	e = e / maxi(n, 1)
	_nu = [e.darkened(0.30)]
	for k: Color in BOIS_NU[int(e.get_luminance() > ECORCE_CLAIRE)]:
		_nu.append(k.srgb_to_linear())
	for k in 4:
		_nu[k].a = 0.0


## Sommets de la touche qui commence en `i` : un coup de pinceau (9), un rameau (12),
## une face de boule (3).
static func _groupe(p: PackedVector3Array, c: PackedColorArray, i: int) -> int:
	if i + 9 <= p.size() and p[i] == p[i + 3] and p[i] == p[i + 6] and c[i + 8].a > 0.45:
		return 9
	if i + 12 <= p.size() and p[i] == p[i + 3] and p[i + 2] == p[i + 4] and p[i + 2] == p[i + 6] and p[i + 2] == p[i + 9]:
		return 12
	return 3


func est_vide() -> bool:
	return pos.is_empty()


func maillage() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	if pieces.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	else:
		a[Mesh.ARRAY_CUSTOM0] = pieces
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


func _sommet(p: Vector3, n: Vector3, c: Color, u: Vector2) -> void:
	pos.append(p)
	nrm.append(n)
	col.append(c)
	uv.append(u)


# --- Bois ---------------------------------------------------------------------------

func _bois(p: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, u: PackedVector2Array, i: int,
		tranches: Array) -> void:
	var bas := minf(p[i].y, minf(p[i + 1].y, p[i + 2].y))
	var haut := maxf(p[i].y, maxf(p[i + 1].y, p[i + 2].y))
	for t: Array in tranches:
		if haut <= t[0] or bas >= t[1]:
			continue
		var poly := [[p[i], n[i], c[i], u[i]], [p[i + 1], n[i + 1], c[i + 1], u[i + 1]], [p[i + 2], n[i + 2], c[i + 2], u[i + 2]]]
		if bas < t[0]:
			poly = _couper(poly, t[0], true)
		if haut > t[1]:
			poly = _couper(poly, t[1], false)
		var creux: float = t[2]
		if creux > 0.0 and bas < t[0] + ENTAILLE:
			# Deux bandes suffisent : le cône, et le tronc au-dessus.
			if haut > t[0] + ENTAILLE:
				_poser(_couper(poly, t[0] + ENTAILLE, true, false))
				poly = _couper(poly, t[0] + ENTAILLE, false, false)
			for v: Array in poly:
				var k := 1.0 - clampf((v[0].y - t[0]) / ENTAILLE, 0.0, 1.0)
				v[1] = (v[1] + Vector3.DOWN * creux * 0.9).normalized()
				v[2] = _nu[0].lerp(_nu[1], smoothstep(0.0, 0.30, k))
				v[3] = Vector2(-1.0 - k, v[3].y) # à creuser, une fois l'axe connu (_fermer)
		_poser(poly)


func _poser(poly: Array) -> void:
	for k in range(1, poly.size() - 1):
		for v: Array in [poly[0], poly[k], poly[k + 1]]:
			_sommet(v[0], v[1], v[2], v[3])


## Le côté de `poly` au-dessus (ou au-dessous) du plan `y` ; `noter` : le trait de
## coupe sert à fermer la tranche.
func _couper(poly: Array, y: float, dessus: bool, noter := true) -> Array:
	var out := []
	var trait_ := []
	for k in poly.size():
		var a: Array = poly[k]
		var b: Array = poly[(k + 1) % poly.size()]
		var da: float = (a[0].y - y) * (1.0 if dessus else -1.0)
		var db: float = (b[0].y - y) * (1.0 if dessus else -1.0)
		if da >= 0.0:
			out.append(a.duplicate())
		if (da >= 0.0) != (db >= 0.0):
			var f := da / (da - db)
			var m := [a[0].lerp(b[0], f), a[1].lerp(b[1], f).normalized(), a[2].lerp(b[2], f), a[3].lerp(b[3], f)]
			m[0].y = y
			out.append(m)
			trait_.append(m[0])
	if noter and trait_.size() == 2:
		var cle := roundi(y * 100.0) * (1 if dessus else -1)
		if not _coupes.has(cle):
			_coupes[cle] = []
		_coupes[cle].append(trait_)
	return out


## Creuse l'entaille autour de l'axe du tronc, puis ferme les tranches (cernes).
func _fermer(tranches: Array) -> void:
	for cle: int in _coupes:
		var y := absf(cle / 100.0)
		for anneau: Array in _anneaux(_coupes[cle]):
			var o := Vector3.ZERO
			for s: Array in anneau:
				o += s[0] + s[1]
			o /= anneau.size() * 2.0
			var r := 0.0
			for s: Array in anneau:
				r = maxf(r, o.distance_to(s[0]))
			if r < 0.05:
				continue
			var serre := 1.0
			for t: Array in tranches:
				if cle > 0 and is_equal_approx(t[0], y): # le bas du tronc, taillé en pointe
					serre = 1.0 - float(t[2])
			if serre < 1.0:
				for i in pos.size():
					if uv[i].x <= -1.0 and Vector2(pos[i].x - o.x, pos[i].z - o.z).length() < r * 2.2:
						var k := -1.0 - uv[i].x
						var f := 1.0 - (1.0 - serre) * k
						pos[i] = Vector3(o.x + (pos[i].x - o.x) * f, pos[i].y, o.z + (pos[i].z - o.z) * f)
						uv[i].x = 0.0
			_tranche(anneau, o, serre, cle < 0)
	for i in uv.size():
		uv[i].x = maxf(uv[i].x, 0.0)


## Traits de coupe d'un même anneau (tronc, branche) : bout à bout.
func _anneaux(traits: Array) -> Array:
	var de := {} # point -> anneau
	var out := []
	for s: Array in traits:
		var ka := Vector3i((s[0] * 500.0).round())
		var kb := Vector3i((s[1] * 500.0).round())
		var a: Variant = de.get(ka)
		var b: Variant = de.get(kb)
		if a == null and b == null:
			a = []
			out.append(a)
		elif a == null:
			a = b
		elif b != null and not is_same(a, b):
			for x: Array in b:
				a.append(x)
			for k: Vector3i in de:
				if is_same(de[k], b):
					de[k] = a
			b.clear()
		a.append(s)
		de[ka] = a
		de[kb] = a
	return out.filter(func(x: Array) -> bool: return x.size() >= 3)


func _tranche(anneau: Array, o: Vector3, serre: float, dessus: bool) -> void:
	var n := Vector3.UP if dessus else Vector3.DOWN
	var u := Vector2(0.0, clampf(o.y / 5.0, 0.0, 1.0))
	for s: Array in anneau:
		for k in BANDES.size() - 1:
			var r0: float = BANDES[k][0] * serre
			var r1: float = BANDES[k + 1][0] * serre
			var c := _nu[BANDES[k][1]]
			var a0: Vector3 = o + (s[0] - o) * r0
			var b0: Vector3 = o + (s[1] - o) * r0
			var a1: Vector3 = o + (s[0] - o) * r1
			var b1: Vector3 = o + (s[1] - o) * r1
			for v: Vector3 in ([a0, b0, b1] if r1 <= 0.0 else [a0, b0, b1, a0, b1, a1]):
				_sommet(v, n, c, u)


# --- Feuillage ----------------------------------------------------------------------

## Une touche, tirée vers ce qui reste de la couronne là où des feuilles manquent.
func _touche(p: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, u: PackedVector2Array, i: int, g: int,
		parties: PackedVector3Array, restent: PackedVector3Array, vus: Dictionary, avec_pieces: bool) -> void:
	var o := Vector3.ZERO
	for k in g:
		o += p[i + k]
	o /= g
	var debut := pos.size()
	if parties.is_empty():
		for k in g:
			_sommet(p[i + k], n[i + k], c[i + k], u[i + k])
	elif g == 3: # boule : sommet par sommet, elle reste fermée (sinon on voit dedans)
		for k in 3:
			var q := p[i + k]
			if not vus.has(q):
				vus[q] = _tirer(q, parties, restent)
		for k in 3:
			var v: Array = vus[p[i + k]]
			_sommet(v[0], n[i + k].lerp(v[2], 0.6 * smoothstep(0.97, 0.55, v[1])).normalized(), c[i + k],
				Vector2(u[i + k].x, u[i + k].y * lerpf(0.40, 1.0, v[1])))
	else:
		var v := _tirer(o, parties, restent)
		if v[1] < 0.16:
			return
		var f := lerpf(0.55, 1.0, v[1])
		var w := 0.6 * smoothstep(0.97, 0.55, v[1]) # la paroi du creux regarde où l'on a pris
		for k in g:
			_sommet(v[0] + (p[i + k] - o) * f, n[i + k].lerp(v[2], w).normalized(), c[i + k],
				Vector2(u[i + k].x, u[i + k].y * lerpf(0.50, 1.0, v[1])))
		o = v[0]
	if avec_pieces:
		var h := float(WorldFeatures.hash2(i, g, 7) % 1000) / 1000.0
		for k in pos.size() - debut:
			pieces.append_array([o.x, o.y, o.z, h + (2.0 if g == 3 else 0.0)])


## Où va le point `q` de la couronne : [place, part des feuilles encore là autour,
## vers le vide laissé].
static func _tirer(q: Vector3, parties: PackedVector3Array, restent: PackedVector3Array) -> Array:
	var manque := 0.0
	var vide := Vector3.ZERO
	for g in parties:
		var d := q.distance_squared_to(g)
		if d < PRES2:
			var e := exp(-d * 1.25)
			manque += e
			vide += g * e
	if manque < 0.015:
		return [q, 1.0, Vector3.UP]
	var la := 0.0
	var poids := 0.0
	var ancre := Vector3.ZERO
	for g in restent:
		var d := q.distance_squared_to(g)
		la += exp(-d * 1.25)
		var w := exp(-d * 0.42)
		poids += w
		ancre += g * w
	var part := la / (la + manque)
	ancre /= poids
	return [ancre.lerp(q, smoothstep(0.0, 0.92, part)), part, (vide / manque - ancre).normalized()]
