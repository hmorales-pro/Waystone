class_name ArbreTaille
extends RefCounted
## Un arbre qu'on coupe, taillé dans SON dessin (DessinArbre), jamais remplacé par un
## autre : une encoche en coin du côté d'où l'on frappe, entre deux plans ; au dernier
## coup, ce qui tombe et la souche qui reste, coupés aux mêmes endroits ; et la couronne
## qui se creuse là où des feuilles sont parties. Calcul pur sur des tableaux (thread) ;
## marche pour toute allure dont les arbres suivent ArbreMesh.
##
## Tout est dans le repère de l'arbre : origine au milieu de sa colonne, au bas de son
## premier rondin ; y = 1 est donc le dessus du pied, sur la grille.

## Ce que l'on garde du tronc : tout ; tout sauf l'encoche ; ce qui est sous la coupe ; ce
## qui est au-dessus.
enum Garde { TOUT, ENCOCHE, SOUCHE, HAUT }

## Hauteur de la coupe au-dessus du sol montré (blocs) : le dessus du pied sur la grille,
## tant qu'une souche de cette hauteur a l'air d'une souche.
const SOUCHE_BASSE := 0.70
const SOUCHE_HAUTE := 1.05
## Le coin, en parts du diamètre du tronc : de combien il s'ouvre au-dessus et au-dessous
## de son fond, au premier coup puis au plus profond.
const MONTE := Vector2(0.36, 0.62)
const DESCEND := Vector2(0.09, 0.19)
const AUTOUR := 2.4 # rayons du tronc que la coupe peut entamer en hauteur
## Le bois mis à nu : pâle sous une écorce brune, miel sous une écorce claire (sinon
## l'encoche s'y lirait comme un pansement) ; assez chaud pour ne pas virer à la pierre le
## soir. [aubier, cerne, cœur].
const BOIS_NU := [[Color("dcb786"), Color("ad8457"), Color("c39b6b")], [Color("d9b68f"), Color("b48e68"), Color("c6a07a")]]
const ECORCE_CLAIRE := 0.42 # clarté (linéaire) d'où l'on passe de l'un à l'autre
## Bandes d'une coupe, de l'écorce vers le cœur du tronc : [part du rayon, couleur (0 :
## écorce)]. Les cernes sont des traits fins, autour du vrai cœur : on les découvre à
## mesure que l'encoche s'enfonce.
const CERNES := [[1.0, 0], [0.91, 1], [0.74, 2], [0.695, 1], [0.49, 2], [0.445, 1], [0.20, 3], [0.0, 3]]
const NU := [[1.0, 0], [0.91, 1], [0.0, 1]] # sans cerne : le dessus de l'encoche, et de loin
const ECORCHEE := [[1.0, 4], [0.0, 4]]
const LAMES := [0.0, 0.24, 0.50, 0.78, 9.0] # coups de lame sur le dessus de l'encoche (part de sa profondeur)
const AU_FOND := 0.58 # clarté du bois au fond de l'encoche
const ECHARDES := 5
const PRES2 := 4.2 # carré de la portée d'une feuille sur le dessin (blocs)
const TRIANGLES_SEULE := 12 # en dessous, le dessin ne montre pas cette feuille-là (_perdues)
enum { DU_HAUT, DU_BAS, A_PLAT } # les plans de la coupe
enum { TRONC, DEVANT, DERRIERE, AILLEURS } # ce qu'est une tige pour la coupe : _roles
const FUT := 0.6 # une tige qui ne monte pas à cette part de la plus haute n'est pas le tronc

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var pieces := PackedFloat32Array() # CUSTOM0 : DessinArbre.pieces, ou enraciner
var _nu: Array[Color] = [] # écorce au bord de la coupe, aubier, cerne, cœur, écorce (linéaire)
var _traits := {} # plan -> {tige : segments [a, b] du bois coupé là}


## Où l'on coupe un tronc.
class Coupe extends RefCounted:
	var vers := Vector3.RIGHT # du cœur vers qui frappe, à plat
	var coeur := Vector3.ZERO # du tronc, à la hauteur de la coupe
	var fond := Vector3.ZERO # milieu du fond de l'encoche
	var bord := Vector3.ZERO # l'écorce, au milieu de l'encoche : d'où sautent les copeaux
	var rayon := 0.3
	var creux := 0.1 # profondeur de l'encoche
	var tige := 0 # celle du tronc (DessinArbre.tiges)
	var flancs := Vector2(-0.3, 0.3) # d'une écorce à l'autre, juste derrière le fond
	var haut := Plane() # face du haut : le tronc reste au-dessus
	var bas := Plane() # face du bas : l'encoche est au-dessus
	var plat := Plane() # par où il casse
	var y0 := 0.0 # hors de ces hauteurs, le bois n'est pas touché
	var y1 := 0.0


static func en_maillage(p: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, u: PackedVector2Array,
		x: PackedFloat32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	# Toujours là, même vide : une seule façon d'assembler ces maillages, préparée une
	# fois par la carte graphique (Prechauffe).
	if x.size() != p.size() * 4:
		x = PackedFloat32Array()
		x.resize(p.size() * 4)
	a[Mesh.ARRAY_CUSTOM0] = x
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


func maillage() -> ArrayMesh:
	return en_maillage(pos, nrm, col, uv, pieces)


func est_vide() -> bool:
	return pos.is_empty()


func ajouter(autre: ArbreTaille, ici := Vector3.ZERO) -> void:
	pos.append_array(Transform3D(Basis.IDENTITY, ici) * autre.pos if ici != Vector3.ZERO else autre.pos)
	nrm.append_array(autre.nrm)
	col.append_array(autre.col)
	uv.append_array(autre.uv)


## Le bois ajouté depuis la dernière fois tient au sol, son arbre dressé en `ici` : le
## pinceau y retrouve ses racines (arbre.gdshaderinc).
func enraciner(ici := Vector3.ZERO) -> void:
	for i in range(pieces.size() / 4, pos.size()):
		pieces.append_array([ici.x, ici.y, ici.z, 3.0])


func _sommet(p: Vector3, n: Vector3, c: Color, u: Vector2) -> void:
	pos.append(p)
	nrm.append(n)
	col.append(c)
	uv.append(u)


## Un triangle, dans le sens où il se voit du côté de `n`.
func _triangle(a: Vector3, b: Vector3, c: Vector3, n: Vector3, teinte: Color, u: Vector2) -> void:
	var w := (b - a).cross(c - a).dot(n)
	if absf(w) < 1e-9:
		return
	_sommet(a, n, teinte, u)
	_sommet(c if w > 0.0 else b, n, teinte, u)
	_sommet(b if w > 0.0 else c, n, teinte, u)


# --- La coupe -----------------------------------------------------------------------

## Hauteur de la coupe, l'arbre ayant son pied à `sol` (le sol montré).
static func hauteur(sol: float) -> float:
	return sol + clampf(1.0 - sol, SOUCHE_BASSE, SOUCHE_HAUTE)


## La coupe d'un tronc à la hauteur `h`, du côté `cote` (Felling.side), enfoncée de `part`
## de son diamètre ; null s'il n'y a pas de bois là.
static func coupe_de(d: DessinArbre, la: Transform3D, cote: int, part: float, h: float) -> Coupe:
	var p := la * d.bois
	var k := Coupe.new()
	k.rayon = 0.0
	var tour := PackedVector3Array()
	var sections := _sections(d, p, h)
	var cime := 0.0
	for tige: int in sections:
		cime = maxf(cime, d.cimes[tige])
	for tige: int in sections:
		if d.cimes[tige] < cime * FUT:
			continue # une racine : parfois plus grosse que le tronc, sur une pente
		var x: PackedVector3Array = sections[tige]
		var o := Vector3.ZERO
		for q in x:
			o += q / x.size()
		var r := 0.0
		for q in x:
			r = maxf(r, o.distance_to(q))
		if r > k.rayon:
			k.rayon = r
			k.coeur = o
			k.tige = tige
			tour = x
	if tour.is_empty():
		return null
	var v := Vector2.from_angle(TAU * cote / Felling.WAYS)
	k.vers = Vector3(v.x, 0.0, v.y)
	var devant := _devant(tour, k)
	var large := devant
	for q in tour:
		large = maxf(large, devant - (q - k.coeur).dot(k.vers))
	k.creux = maxf(large * part, 0.001)
	var f := clampf(inverse_lerp(WS.NOTCH_LEAST, WS.NOTCH_MOST, part), 0.0, 1.0)
	k.fond = k.coeur + k.vers * (devant - k.creux)
	k.bord = k.coeur + k.vers * devant
	var derriere := devant - k.creux - k.rayon * 0.14
	var large_ := k.vers.cross(Vector3.UP)
	k.flancs = Vector2(INF, -INF)
	for i in range(0, tour.size(), 2):
		var a := (tour[i] - k.coeur).dot(k.vers) - derriere
		var b := (tour[i + 1] - k.coeur).dot(k.vers) - derriere
		if (a >= 0.0) != (b >= 0.0):
			var x := (tour[i].lerp(tour[i + 1], a / (a - b)) - k.coeur).dot(large_)
			k.flancs = Vector2(minf(k.flancs.x, x), maxf(k.flancs.y, x))
	if k.flancs.x > k.flancs.y:
		k.flancs = Vector2.ZERO
	# Le coin s'ouvre jusqu'à l'écorce telle qu'elle est plus haut et plus bas : un tronc
	# penché n'est pas entamé sur toute sa longueur.
	var monte := large * lerpf(MONTE.x, MONTE.y, f)
	var descend := large * lerpf(DESCEND.x, DESCEND.y, f)
	var en_haut := maxf(_devant(_sections(d, p, h + monte).get(k.tige, tour), k) - devant + k.creux, k.creux * 0.3)
	var en_bas := maxf(_devant(_sections(d, p, h - descend).get(k.tige, tour), k) - devant + k.creux, k.creux * 0.3)
	k.haut = Plane((Vector3.UP * en_haut - k.vers * monte).normalized(), k.fond)
	k.bas = Plane((Vector3.UP * en_bas + k.vers * descend).normalized(), k.fond)
	k.plat = Plane(Vector3.UP, k.fond)
	k.y1 = h + monte * 1.3 + 0.02
	k.y0 = h - descend / en_bas * k.rayon * (AUTOUR + 1.0)
	return k


## Où le bois passe la hauteur `h` : tige -> points de son écorce.
static func _sections(d: DessinArbre, p: PackedVector3Array, h: float) -> Dictionary:
	var out := {}
	for i in range(0, p.size(), 3):
		for k in 3:
			var a := p[i + k]
			var b := p[i + (k + 1) % 3]
			if (a.y >= h) != (b.y >= h):
				var tige := d.tiges[i / 3]
				if not out.has(tige):
					out[tige] = PackedVector3Array()
				out[tige].append(a.lerp(b, (h - a.y) / (b.y - a.y)))
	return out


static func _devant(points: PackedVector3Array, k: Coupe) -> float:
	var out := -INF
	for q in points:
		out = maxf(out, (q - k.coeur).dot(k.vers))
	return out


## Bouts de coupe d'un même anneau (tronc, racine, branche), bout à bout.
static func _anneaux(segments: Array) -> Array:
	var de := {} # point -> anneau
	var out := []
	for s: Array in segments:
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
	return out.filter(func(x: Array) -> bool: return x.size() >= 2)


static func _milieu(anneau: Array) -> Vector3:
	var o := Vector3.ZERO
	for s: Array in anneau:
		o += s[0] + s[1]
	return o / (anneau.size() * 2.0)


# --- Bois ---------------------------------------------------------------------------

func _choisir_bois(ecorce: Color) -> void:
	_nu = [ecorce.darkened(0.30)]
	for k: Color in BOIS_NU[int(ecorce.get_luminance() > ECORCE_CLAIRE)]:
		_nu.append(k.srgb_to_linear())
	_nu.append(ecorce)
	for k in _nu.size():
		_nu[k].a = 0.0


## Le bois de l'arbre dressé en `la`, coupé par `k` (null : pas de tronc à cette hauteur, on
## n'en ôte rien) ; `fin` : les cernes et les coups de lame, qu'on ne voit que de près.
static func bois(d: DessinArbre, la: Transform3D, k: Coupe, garde: Garde, fin := true) -> ArbreTaille:
	var t := ArbreTaille.new()
	var p := la * d.bois
	var n := normales(d.bois_n, la)
	if k == null or garde == Garde.TOUT:
		t.pos = p
		t.nrm = n
		t.col = d.bois_c
		t.uv = d.bois_u
		return t
	t._choisir_bois(d.ecorce)
	var roles := _roles(d, p, k)
	for i in range(0, p.size(), 3):
		var bas := minf(p[i].y, minf(p[i + 1].y, p[i + 2].y))
		var haut := maxf(p[i].y, maxf(p[i + 1].y, p[i + 2].y))
		var tige := d.tiges[i / 3]
		var role := roles[tige]
		var entier := role == AILLEURS
		match garde:
			Garde.ENCOCHE:
				entier = entier or haut <= k.y0 or role == DERRIERE or role == TRONC and bas >= k.y1
			Garde.SOUCHE:
				if role == AILLEURS or role != DEVANT and bas >= k.fond.y:
					continue
				entier = haut <= k.y0
			Garde.HAUT:
				if role == DEVANT or role == DERRIERE or role == TRONC and haut <= k.fond.y:
					continue # les racines restent à la souche
				entier = entier or bas >= k.y1
		if entier:
			for j in 3:
				t._sommet(p[i + j], n[i + j], d.bois_c[i + j], d.bois_u[i + j])
			continue
		var poly := []
		for j in 3:
			poly.append([p[i + j], n[i + j], d.bois_c[i + j], d.bois_u[i + j]])
		if role == DEVANT:
			t._poser(t._couper(poly, k.bas, false, DU_BAS, tige))
			continue
		match garde:
			Garde.ENCOCHE:
				t._poser(t._couper(poly, k.haut, true, DU_HAUT, tige))
				t._poser(t._couper(t._couper(poly, k.haut, false), k.bas, false, DU_BAS, tige))
			Garde.SOUCHE:
				poly = t._couper(poly, k.plat, false, A_PLAT, tige)
				t._poser(t._couper(poly, k.bas, false, DU_BAS, tige) if role == TRONC else poly)
			Garde.HAUT:
				t._poser(t._couper(t._couper(poly, k.plat, true, A_PLAT, tige), k.haut, true, DU_HAUT, tige))
	var cernes: Array = CERNES if fin else NU
	if garde != Garde.SOUCHE:
		t._face(DU_HAUT, -k.haut.normal, NU, k, fin)
	if garde != Garde.HAUT:
		t._face(DU_BAS, k.bas.normal, cernes, k, false, AU_FOND if garde == Garde.ENCOCHE else 1.0)
	if garde != Garde.ENCOCHE:
		var sens := 1.0 if garde == Garde.SOUCHE else -1.0
		t._face(A_PLAT, Vector3.UP * sens, cernes, k)
		if fin:
			t._echardes(k, sens)
	return t


## Ce qu'est chaque tige pour la coupe `k` : le tronc ; une racine du côté de l'encoche, qui
## s'arrête à sa face du bas ; une racine derrière ; ou autre chose, qu'on ne touche pas.
static func _roles(d: DessinArbre, p: PackedVector3Array, k: Coupe) -> PackedInt32Array:
	var bas := PackedFloat32Array()
	var haut := PackedVector3Array()
	for i in p.size():
		var tige := d.tiges[i / 3]
		if tige >= bas.size():
			bas.append(INF)
			haut.append(Vector3(0, -INF, 0))
		bas[tige] = minf(bas[tige], p[i].y)
		if p[i].y > haut[tige].y:
			haut[tige] = p[i]
	var out := PackedInt32Array()
	for tige in bas.size():
		if tige == k.tige:
			out.append(TRONC)
		elif bas[tige] >= k.fond.y or haut[tige].y > k.fond.y + 1.0:
			out.append(AILLEURS)
		else:
			out.append(DEVANT if k.vers.dot(haut[tige] - k.coeur) > -0.15 * k.rayon else DERRIERE)
	return out


## Le bois, bloc par bloc (un arbre qui porte quelque chose, ou d'avant) : ce qui reste du
## tronc, [bas, haut] de chaque morceau, coupé droit.
static func bois_en_morceaux(d: DessinArbre, la: Transform3D, morceaux: Array) -> ArbreTaille:
	var t := ArbreTaille.new()
	var p := la * d.bois
	var n := normales(d.bois_n, la)
	t._choisir_bois(d.ecorce)
	for m: Array in morceaux:
		t._traits.clear()
		for i in range(0, p.size(), 3):
			var bas := minf(p[i].y, minf(p[i + 1].y, p[i + 2].y))
			var haut := maxf(p[i].y, maxf(p[i + 1].y, p[i + 2].y))
			if haut <= m[0] or bas >= m[1]:
				continue
			if bas >= m[0] and haut <= m[1]:
				for j in 3:
					t._sommet(p[i + j], n[i + j], d.bois_c[i + j], d.bois_u[i + j])
				continue
			var poly := []
			for j in 3:
				poly.append([p[i + j], n[i + j], d.bois_c[i + j], d.bois_u[i + j]])
			if bas < m[0]:
				poly = t._couper(poly, Plane(Vector3.UP, float(m[0])), true, DU_BAS, d.tiges[i / 3])
			if haut > m[1]:
				poly = t._couper(poly, Plane(Vector3.UP, float(m[1])), false, DU_HAUT, d.tiges[i / 3])
			t._poser(poly)
		t._face(DU_BAS, Vector3.DOWN, CERNES)
		t._face(DU_HAUT, Vector3.UP, CERNES)
	return t


## Les normales, comme un MultiMesh les tourne : l'arbre entamé a l'éclairage de l'arbre
## entier.
static func normales(n: PackedVector3Array, la: Transform3D) -> PackedVector3Array:
	var out := Transform3D(la.basis, Vector3.ZERO) * n
	for i in out.size():
		out[i] = out[i].normalized()
	return out


func _poser(poly: Array) -> void:
	for k in range(1, poly.size() - 1):
		for v: Array in [poly[0], poly[k], poly[k + 1]]:
			_sommet(v[0], v[1], v[2], v[3])


## Le côté de `poly` au-dessus (ou au-dessous) du plan ; `note` : où ranger le trait de
## coupe de sa `tige`, qui sert à refermer (_face).
func _couper(poly: Array, plan: Plane, dessus: bool, note := -1, tige := 0) -> Array:
	var out := []
	var trait_ := []
	for k in poly.size():
		var a: Array = poly[k]
		var b: Array = poly[(k + 1) % poly.size()]
		var da := plan.distance_to(a[0]) * (1.0 if dessus else -1.0)
		var db := plan.distance_to(b[0]) * (1.0 if dessus else -1.0)
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			var f := da / (da - db)
			var m := [a[0].lerp(b[0], f), a[1].lerp(b[1], f).normalized(), a[2].lerp(b[2], f), a[3].lerp(b[3], f)]
			out.append(m)
			trait_.append(m[0])
	if note >= 0 and trait_.size() == 2:
		if not _traits.has(note):
			_traits[note] = {}
		if not _traits[note].has(tige):
			_traits[note][tige] = []
		_traits[note][tige].append(trait_)
	return out


## Referme le bois le long du plan `note`, de normale `n`, par des `bandes` de bois nu. `k` :
## la coupe d'un tronc, dont on ne ferme que ce qui est de ce côté du fond de l'encoche
## (null : coupé droit, en entier). `lames` : chaque coup y a laissé son pan. `fond` : clarté
## au fond de l'encoche.
func _face(note: int, n: Vector3, bandes: Array, k: Coupe = null, lames := false, fond := 1.0) -> void:
	var traits: Dictionary = _traits.get(note, {})
	for tige: int in traits:
		if k == null or tige != k.tige:
			for anneau: Array in _anneaux(traits[tige]):
				var o := _milieu(anneau)
				# Une racine arasée avec le tronc : de l'écorce, un cheveu derrière la coupe. Du
				# bois nu y ferait des éclats de papier autour d'une belle entaille.
				for s: Array in anneau:
					_secteur(o, s, ECORCHEE if k != null else bandes, n, n * (-0.006 if k != null else 0.0))
			continue
		# Le cœur du tronc, dans ce plan ; jamais devant le fond : il y manquerait un coin de bois.
		var coeur := k.coeur - k.vers * maxf(k.vers.dot(k.coeur - k.fond), 0.0)
		coeur -= Vector3.UP * (n.dot(coeur - k.fond) / n.y)
		var borne := Plane(k.vers * (-1.0 if note == A_PLAT else 1.0), k.fond)
		for s: Array in traits[tige]:
			for j in bandes.size() - 1:
				var poly := _rogner(_bande(coeur, s, bandes[j][0], bandes[j + 1][0]), borne)
				var teinte: Color = _nu[bandes[j][1]]
				if j == 0 or not lames:
					_pan(poly, n, teinte, k, fond)
					continue
				for l in LAMES.size() - 1:
					var lame := poly if l == 0 else _rogner(poly, _lame(l, note, k))
					var creuse := (n + k.vers * (0.20 if l % 2 == 0 else -0.16)).normalized()
					var ton := 0.92 + float(WorldFeatures.hash2(l, note, 61) & 0xFF) / 255.0 * 0.13
					_pan(_rogner(lame, -_lame(l + 1, note, k)), creuse, teinte * ton, k, AU_FOND)


## Ce qui est entre les parts `r0` et `r1` du rayon, du milieu `o` au bout d'écorce `s`.
static func _bande(o: Vector3, s: Array, r0: float, r1: float) -> Array:
	var poly := [o.lerp(s[0], r0), o.lerp(s[1], r0), o.lerp(s[1], r1), o.lerp(s[0], r1)]
	if r1 <= 0.0:
		poly.pop_back()
	return poly


func _secteur(o: Vector3, s: Array, bandes: Array, n: Vector3, recul: Vector3) -> void:
	for j in bandes.size() - 1:
		_pan(_bande(o + recul, [s[0] + recul, s[1] + recul], bandes[j][0], bandes[j + 1][0]), n, _nu[bandes[j][1]])


## Où commence le coup de lame `l`, un peu de travers : la main n'est pas une machine.
static func _lame(l: int, note: int, k: Coupe) -> Plane:
	var biais := (float(WorldFeatures.hash2(l, note, 67) & 0xFF) / 255.0 - 0.5) * 0.24
	return Plane(k.vers.rotated(Vector3.UP, biais), k.fond + k.vers * k.creux * LAMES[l])


## Ce que `plan` garde d'un polygone (convexe) : son côté positif.
static func _rogner(poly: Array, plan: Plane) -> Array:
	var out := []
	for i in poly.size():
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[(i + 1) % poly.size()]
		var da := plan.distance_to(a)
		var db := plan.distance_to(b)
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


## Un polygone plat de bois nu, vu du côté de `n` ; plus sombre vers le fond de l'encoche.
func _pan(poly: Array, n: Vector3, teinte: Color, k: Coupe = null, fond := 1.0) -> void:
	if poly.size() < 3:
		return
	var u := Vector2(0.0, clampf(poly[0].y / 5.0, 0.0, 1.0))
	for i in range(1, poly.size() - 1):
		var de := pos.size()
		_triangle(poly[0], poly[i], poly[i + 1], n, teinte, u)
		if k != null and fond < 1.0:
			for v in range(de, pos.size()):
				var c := teinte * lerpf(fond, 1.0, smoothstep(0.0, 0.75, k.vers.dot(pos[v] - k.fond) / k.creux))
				c.a = 0.0
				col[v] = c
		else:
			for v in range(de, pos.size()):
				col[v].a = 0.0


## Là où le tronc a cassé, des languettes de fibres arrachées, derrière le fond de
## l'encoche : inégales, en ciseau, jamais une couronne de pointes.
func _echardes(k: Coupe, sens: float) -> void:
	var large := k.vers.cross(Vector3.UP)
	for i in ECHARDES:
		var h := WorldFeatures.hash2(i, 5, 97)
		var tire := PackedFloat32Array()
		for rang in 5:
			tire.append(float((h >> (rang * 6)) & 0x3F) / 63.0)
		var u := (float(i) + 0.2 + 0.6 * tire[0]) / ECHARDES # d'un flanc à l'autre
		var x := lerpf(k.flancs.x, k.flancs.y, lerpf(0.12, 0.88, u))
		var w := (k.flancs.y - k.flancs.x) * lerpf(0.035, 0.095, tire[1])
		var ep := k.rayon * lerpf(0.05, 0.09, tire[2])
		var haut := k.rayon * lerpf(0.14, 0.52, tire[3]) * (1.0 - 2.0 * (u - 0.5) * (u - 0.5)) * (1.0 if sens > 0.0 else 0.8)
		var o := k.fond + large * x - k.vers * k.rayon * (0.03 + 0.10 * tire[4])
		var a := o - large * w
		var b := o + large * w
		var c := b - k.vers * ep * 2.0
		var d := a - k.vers * ep * 2.0
		var pente := 0.35 + 0.65 * tire[2]
		var dos := -k.vers * (ep + haut * 0.12)
		var e := o - large * w * 0.72 + dos + Vector3.UP * sens * haut * (1.0 if i % 2 == 0 else pente)
		var f := o + large * w * 0.60 + dos + Vector3.UP * sens * haut * (pente if i % 2 == 0 else 1.0)
		# Le jour de la coupe où elles se dressent, plus que celui de leurs flancs.
		var jour := Vector3.UP * sens * 1.3
		_pan([a, b, f, e], (jour + k.vers).normalized(), _nu[1])
		_pan([d, c, f, e], (jour - k.vers).normalized(), _nu[3])
		_pan([b, c, f], (jour + large).normalized(), _nu[2])
		_pan([a, d, e], (jour - large).normalized(), _nu[2])


# --- Feuillage ----------------------------------------------------------------------

## Le feuillage quand des feuilles (`parties`, centres) en sont ôtées : chaque touche se
## tire vers ce qui en reste (`restent`). `seules` reçoit les rangs, dans `restent`, de
## celles que plus rien ne montre (_perdues).
static func feuilles(d: DessinArbre, la: Transform3D, parties: PackedVector3Array, restent: PackedVector3Array,
		seules: Array[int] = []) -> ArbreTaille:
	var t := ArbreTaille.new()
	if restent.is_empty():
		return t
	var p := la * d.pos
	var n := normales(d.nrm, la)
	var parts := PackedInt32Array()
	parts.resize(restent.size())
	var vus := {}
	var i := 0
	for g in d.groupes:
		t._touche(p, n, d, i, g, parties, restent, vus, parts)
		i += g
	seules.append_array(_perdues(restent, parts))
	return t


## Rangs des feuilles qui auront leur boule : celles d'un bouquet (des feuilles qui se
## touchent, coins compris) dont le dessin ne montre plus rien. Une feuille cachée au milieu
## de la couronne n'a presque pas de triangles à elle, dans un arbre entier non plus : tant
## qu'une autre du bouquet se voit, c'est elle qu'on prend d'abord, et la couronne reste peinte.
static func _perdues(restent: PackedVector3Array, parts: PackedInt32Array) -> Array[int]:
	var vues := {}
	var file: Array[int] = []
	for k in restent.size():
		if parts[k] >= TRIANGLES_SEULE:
			vues[k] = true
			file.append(k)
	while not file.is_empty():
		var k: int = file.pop_back()
		for j in restent.size():
			if vues.has(j):
				continue
			var e := (restent[j] - restent[k]).abs()
			if maxf(e.x, maxf(e.y, e.z)) < 1.5:
				vues[j] = true
				file.append(j)
	var out: Array[int] = []
	for k in restent.size():
		if not vues.has(k):
			out.append(k)
	return out


## Une touche, tirée vers ce qui reste de la couronne là où des feuilles manquent.
func _touche(p: PackedVector3Array, n: PackedVector3Array, d: DessinArbre, i: int, g: int,
		parties: PackedVector3Array, restent: PackedVector3Array, vus: Dictionary, parts: PackedInt32Array) -> void:
	var o := Vector3.ZERO
	for k in g:
		o += p[i + k]
	o /= g
	var proche := 0
	if g == 3: # boule : sommet par sommet, elle reste fermée (sinon on voit dedans)
		for k in 3:
			var q := p[i + k]
			if not vus.has(q):
				vus[q] = _tirer(q, parties, restent)
		o = Vector3.ZERO
		for k in 3:
			var v: Array = vus[p[i + k]]
			proche = v[3]
			o += v[0] / 3.0
			_sommet(v[0], n[i + k].lerp(v[2], 0.6 * smoothstep(0.97, 0.55, v[1])).normalized(), d.col[i + k],
				Vector2(d.uv[i + k].x, d.uv[i + k].y * lerpf(0.40, 1.0, v[1])))
		var s := pos.size()
		if (pos[s - 2] - pos[s - 3]).cross(pos[s - 1] - pos[s - 3]).length_squared() < 0.0004:
			g = 0 # refermée sur elle-même : elle ne montre rien
	else:
		var v := _tirer(o, parties, restent)
		if v[1] < 0.16:
			return
		proche = v[3]
		var f := lerpf(0.55, 1.0, v[1])
		var w := 0.6 * smoothstep(0.97, 0.55, v[1]) # la paroi du creux regarde où l'on a pris
		for k in g:
			_sommet(v[0] + (p[i + k] - o) * f, n[i + k].lerp(v[2], w).normalized(), d.col[i + k],
				Vector2(d.uv[i + k].x, d.uv[i + k].y * lerpf(0.50, 1.0, v[1])))
		o = v[0]
	if o.distance_squared_to(restent[proche]) < 1.1:
		parts[proche] += g / 3
	for k in (3 if g == 0 else g):
		pieces.append_array([o.x, o.y, o.z, d.pieces[i * 4 + 3]])


## Où va le point `q` de la couronne : [place, part des feuilles encore là autour, vers le
## vide laissé, rang de la feuille la plus proche].
static func _tirer(q: Vector3, parties: PackedVector3Array, restent: PackedVector3Array) -> Array:
	var manque := 0.0
	var vide := Vector3.ZERO
	for g in parties:
		var d := q.distance_squared_to(g)
		if d < PRES2:
			var e := exp(-d * 1.25)
			manque += e
			vide += g * e
	var la := 0.0
	var poids := 0.0
	var ancre := Vector3.ZERO
	var proche := 0
	var pres := INF
	for k in restent.size():
		var g := restent[k]
		var d := q.distance_squared_to(g)
		if d < pres:
			pres = d
			proche = k
		if manque >= 0.015:
			la += exp(-d * 1.25)
			var w := exp(-d * 0.42)
			poids += w
			ancre += g * w
	if manque < 0.015:
		return [q, 1.0, Vector3.UP, proche]
	var part := la / (la + manque)
	ancre /= poids
	return [ancre.lerp(q, smoothstep(0.0, 0.92, part)), part, (vide / manque - ancre).normalized(), proche]
