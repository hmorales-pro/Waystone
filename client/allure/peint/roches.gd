extends RefCounted
## Roches taillées et veines d'or, en maillages de code.
## Sommets : COLOR rgb = couleur, a = 1 pour l'or, 0 pour la roche ; UV = (0 au
## bord de la veine, 1 sur la crête ; longueur le long de la veine) ; UV2.x =
## hauteur dans la roche (0 pied, 1 sommet).

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var rng := RandomNumberGenerator.new()
var haut := 1.0
## Pierre levée : bas du maillage, largeur et œil. La Pierre-Mère descend plus
## bas (son socle est un bloc sous elle) et porte plus large.
const OEIL := Vector2(0.10, 2.46)
const SOCLE_HAUT := -2.03 # dessus du socle de la Pierre-Mère
## Enfoncée de PIED blocs de plus : la grève baisse souvent d'un bloc devant elle,
## et l'on verrait le jour, et son ombre, sous une pierre qui flotte.
const PIED := 1.25
var _bas := -1.35
var _carrure := 1.0
var _ouvert := Vector2(0.33, 0.39)


func _init(graine: int) -> void:
	rng.seed = graine


## `allege` : avec des rangs éloignés (AllureOutils.allegeable).
func maillage(allege := false) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	if allege:
		return AllureOutils.allegeable(a).get_mesh()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _s(p: Vector3, n: Vector3, c: Color, u: Vector2) -> void:
	pos.append(p)
	nrm.append(n)
	col.append(c)
	uv.append(u)
	uv2.append(Vector2(clampf(p.y / haut, 0.0, 1.0), 0.0))


## Roche : une boule rabotée par des plans. `r` : demi-axes ; `plans` : combien
## de coups de ciseau.
class Bloc:
	var centre := Vector3.ZERO
	var axes := Vector3.ONE
	var normales: Array[Vector3] = []
	var limites: Array[float] = []
	var couleur := Color.WHITE

	func rayon(d: Vector3) -> float:
		var s := 1.0
		for i in normales.size():
			var k := d.dot(normales[i])
			if k > 0.05:
				var q := limites[i] / k
				# Raccord doux : les arêtes sont émoussées.
				var h := clampf(0.5 + 0.5 * (s - q) / 0.10, 0.0, 1.0)
				s = lerpf(s, q, h) - 0.10 * h * (1.0 - h)
		return s

	func point(d: Vector3) -> Vector3:
		return centre + d * rayon(d) * axes

	func normale(d: Vector3) -> Vector3:
		var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var b := d.cross(t).normalized()
		const E := 0.045
		var p0 := point((d - t * E).normalized())
		var p1 := point((d + t * E).normalized())
		var q0 := point((d - b * E).normalized())
		var q1 := point((d + b * E).normalized())
		var n := (p1 - p0).cross(q1 - q0).normalized()
		return n if n.dot(d) > 0.0 else -n


func bloc(centre: Vector3, axes: Vector3, plans: int, niveau: int, couleur: Color, rude := 0.62) -> Bloc:
	var b := Bloc.new()
	b.centre = centre
	b.axes = axes
	b.couleur = couleur
	for i in plans:
		var y := 1.0 - 2.0 * (i + rng.randf() * 0.8) / plans
		var t := i * 2.39996 + rng.randf() * 0.9
		b.normales.append(Vector3(cos(t) * sqrt(1.0 - y * y), y, sin(t) * sqrt(1.0 - y * y)).normalized())
		b.limites.append(rng.randf_range(rude, 0.90))
	var ico: Array = PropMeshes._icosphere(niveau)
	var ps: Array[Vector3] = []
	var ns: Array[Vector3] = []
	for v: Vector3 in ico[0]:
		var d := v.normalized()
		ps.append(b.point(d))
		ns.append(b.normale(d))
	var c := couleur.srgb_to_linear()
	c.a = 0.0
	for f: Variant in ico[1]:
		var ia: int = f[0]
		var ib: int = f[1]
		var ic: int = f[2]
		if ps[ia].y < -0.5 and ps[ib].y < -0.5 and ps[ic].y < -0.5:
			continue
		if (ps[ic] - ps[ia]).cross(ps[ib] - ps[ia]).dot(ps[ia] - centre) < 0.0:
			var t := ib
			ib = ic
			ic = t
		for k: int in [ia, ib, ic]:
			_s(ps[k], ns[k], c, Vector2.ZERO)
	return b


## Ruban bombé le long de `pts` (normales `ns`, demi-largeurs `ls`) : un
## demi-jonc bosselé comme de l'or natif, pris dans une gangue sombre (`couleur` :
## la roche où elle se perd ; UV.x de -1, la roche, à 0, le bord de l'or).
func ruban(pts: Array[Vector3], ns: Array[Vector3], ls: Array[float], couleur: Color) -> void:
	if pts.size() < 2:
		return
	const COUPES := [-2.7, -1.0, -0.62, 0.0, 0.62, 1.0, 2.7]
	const HAUTS := [0.14, 0.24, 0.42, 0.50, 0.42, 0.24, 0.14]
	const CRETE := [-1.0, 0.0, 0.62, 1.0, 0.62, 0.0, -1.0]
	var n_coupes := COUPES.size()
	var c := couleur.srgb_to_linear()
	c.a = 1.0
	var rangs: Array = []
	var long_ := 0.0
	for i in pts.size():
		var axe := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var n := ns[i]
		var cote := axe.cross(n).normalized()
		if i > 0:
			long_ += pts[i].distance_to(pts[i - 1])
		var l := ls[i] * rng.randf_range(0.68, 1.36)
		var rang: Array = []
		for k in n_coupes:
			var p: Vector3 = pts[i] + cote * l * float(COUPES[k]) + n * l * (float(HAUTS[k]) + (rng.randf_range(-0.07, 0.10) if k > 1 and k < 5 else 0.0))
			var nn: Vector3 = (n + cote * clampf(float(COUPES[k]), -1.0, 1.0) * (0.95 if absf(float(COUPES[k])) <= 1.0 else 0.0)).normalized()
			rang.append([p, nn, Vector2(CRETE[k], long_)])
		rangs.append(rang)
	for i in pts.size() - 1:
		for k in n_coupes - 1:
			var a: Array = rangs[i][k]
			var b: Array = rangs[i][k + 1]
			var d: Array = rangs[i + 1][k]
			var e: Array = rangs[i + 1][k + 1]
			var g := (b[0] - a[0]).cross(d[0] - a[0]) as Vector3
			var sens: Array = [a, b, e, a, e, d] if g.dot(ns[i]) < 0.0 else [a, e, b, a, d, e]
			for v: Array in sens:
				_s(v[0], v[1], c, v[2])


## Veine : elle part de `d` (côté source) et descend vers `vers`. Ses affluents
## la rejoignent en Y, de part et d'autre, puis courent dans son sens : comme
## une rivière, la forme dit d'où vient l'or. `pli` : de combien un affluent
## revient dans l'axe à chaque pas.
func veine(b: Bloc, d: Vector3, vers: Vector3, large: float, pas: int, fourches: int, couleur: Color, pli := 0.0) -> void:
	var pts: Array[Vector3] = []
	var ns: Array[Vector3] = []
	var ls: Array[float] = []
	var cap := (vers - d * vers.dot(d)).normalized()
	var derive := rng.randf_range(-0.05, 0.05)
	var points_fourche: Array[int] = []
	for f in fourches:
		points_fourche.append(int(pas * (0.14 + 0.64 * (f + rng.randf() * 0.45) / maxi(fourches, 1))))
	var cote := 1.0 if rng.randf() < 0.5 else -1.0
	for i in pas:
		var u := float(i) / pas
		var n := b.normale(d)
		pts.append(b.point(d) - n * large * 0.12)
		ns.append(n)
		ls.append(maxf(large * (1.0 - 0.74 * u), 0.006) * (0.4 if i == pas - 1 else 1.0))
		if points_fourche.has(i):
			var angle := cote * rng.randf_range(0.70, 0.92)
			veine(b, d, cap.rotated(d, angle), large * (1.0 - 0.74 * u) * 0.66, maxi(6, int((pas - i) * rng.randf_range(0.62, 0.86))),
				1 if fourches > 3 and i < pas / 2 else 0, couleur, -cote * 0.055)
			cap = cap.rotated(d, -angle * 0.16)
			cote = -cote
		derive = clampf(derive + rng.randf_range(-0.10, 0.10), -0.11, 0.11)
		cap = cap.rotated(d, derive + (pli if i < 13 else 0.0))
		var avance := 0.085 / maxf(b.axes.length() * 0.58, 0.3)
		var d2 := (d + cap * avance).normalized()
		cap = (cap - d2 * cap.dot(d2)).normalized()
		d = d2
	ruban(pts, ns, ls, b.couleur)


## Paillettes : petits grains d'or pris dans la roche, semés le long d'une ligne
## qu'on devine.
func paillettes(b: Bloc, d: Vector3, vers: Vector3, nombre: int, taille: float, couleur: Color) -> void:
	var c := couleur.srgb_to_linear()
	c.a = 1.0
	var cap := (vers - d * vers.dot(d)).normalized()
	for i in nombre:
		var e := (d + cap * (float(i) / nombre) * 1.3 + Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.16, 0.16), rng.randf_range(-0.16, 0.16))).normalized()
		var n := b.normale(e)
		var p := b.point(e)
		var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized().rotated(n, rng.randf() * TAU)
		var q := n.cross(t)
		var r := taille * rng.randf_range(0.45, 1.3)
		for k in 5:
			var a0 := TAU * k / 5.0
			var a1 := TAU * (k + 1) / 5.0
			var v0 := t * cos(a0) + q * sin(a0) * 0.7
			var v1 := t * cos(a1) + q * sin(a1) * 0.7
			var tri := [[p + n * r * 0.55, n, 1.0], [p + v1 * r - n * r * 0.1, (n + v1).normalized(), 0.35], [p + v0 * r - n * r * 0.1, (n + v0).normalized(), 0.35]]
			if (tri[1][0] - tri[0][0]).cross(tri[2][0] - tri[0][0]).dot(n) > 0.0:
				tri = [tri[0], tri[2], tri[1]]
			for v: Array in tri:
				_s(v[0], v[1], c, Vector2(v[2], float(i)))


## La Pierre-Mère : la grande pierre à l'œil large, et contre elle deux pierres
## plus basses qui s'y appuient. Contient la colonne ± 0,5 de y = -2 à 1. Son
## socle de 3 × 3 blocs (y = -3 à -2) est un cercle de grosses pierres au dessus
## usé, là où l'on marche ; il descend assez pour une pente d'un bloc.
func pierre_mere(couleur: Color) -> ArrayMesh:
	_bas = -2.45
	_carrure = 1.26
	_ouvert = Vector2(0.44, 0.52)
	pierre_levee(couleur)
	for e: Array in [[Vector3(-1.22, -1.80, 0.34), Vector3(0.54, 2.40, 0.50), 0.11], [Vector3(1.26, -1.80, 0.22), Vector3(0.46, 1.70, 0.46), -0.16]]:
		var de := pos.size()
		var b := bloc(Vector3.ZERO, e[1], 13, 3, couleur.darkened(0.04), 0.74)
		veine(b, Vector3(0.1, 0.9, 0.42).normalized(), Vector3(0.12 * signf(e[2]), -1.0, 0.1), 0.055, 34, 2, Color("e0a13c"))
		var t := Transform3D(Basis(Vector3.BACK, -float(e[2])), e[0])
		for i in range(de, pos.size()): # penchée contre la grande
			pos[i] = t * pos[i]
			nrm[i] = t.basis * nrm[i]
			uv2[i] = Vector2(clampf(pos[i].y / haut, 0.0, 1.0), 0.0)
	# Le sol n'est pas dessiné sous le socle : elles en couvrent tout le carré, les
	# coins surtout, sans trop déborder (rien n'y arrête le joueur ni sa caméra).
	var marches: Array = [[Vector3(0.0, -3.6, 0.0), Vector3(1.75, 1.8, 1.75)]]
	for k in 8:
		var coin := k % 2 == 1
		var c := Vector2.from_angle(TAU * k / 8.0) * (1.60 if coin else 1.06)
		var large := 0.86 if coin else 0.76
		marches.append([Vector3(c.x, -3.6 - rng.randf() * 0.12, c.y),
			Vector3(large + rng.randf() * 0.08, 1.8, large + rng.randf() * 0.08)])
	for e: Array in marches:
		var de := pos.size()
		bloc(Vector3.ZERO, e[1], 11, 2, couleur.darkened(rng.randf_range(0.02, 0.12)), 0.80)
		for i in range(de, pos.size()):
			pos[i] += e[0]
			var trop := pos[i].y - SOCLE_HAUT
			if trop > 0.0: # usé à hauteur du pas
				pos[i].y = SOCLE_HAUT + trop * 0.12
				nrm[i] = nrm[i].lerp(Vector3.UP, 0.85).normalized()
			uv2[i] = Vector2.ZERO
	return maillage()


## Pierre levée percée d'un œil : un anneau fermé (face, chant, dos, tunnel).
## Contient la colonne ± 0,5 de y = -1 à 1.
func pierre_levee(couleur: Color) -> ArrayMesh:
	var r := self
	r.haut = 3.9
	const TOURS := 32
	const S := [0.0, 0.10, 0.34, 0.66, 0.88, 1.0]
	const Z := [0.80, 1.0, 1.04, 0.98, 0.84, 0.50]
	var rangs: Array = []
	for i in TOURS:
		var t := TAU * i / TOURS
		for cote: float in [-1.0, 1.0]: # deux rayons vont aux coins du pied, sinon il finirait en pointe
			var coin := (Vector2(cote * 0.855 * _carrure - 0.03, _bas - PIED + 0.01) - OEIL).angle()
			if absf(angle_difference(t, coin)) < PI / TOURS:
				t = coin
		var dir := Vector2(cos(t), sin(t))
		var bord := OEIL + dir * _ouvert * (1.0 + 0.05 * sin(t * 3.0 + 1.0))
		# Contour : on marche depuis l'œil jusqu'à sortir du profil.
		var l := 0.30
		while _dans(OEIL + dir * l) and l < 7.0:
			l += 0.02
		l *= 1.0 + r.rng.randf_range(-0.018, 0.018)
		var dehors := OEIL + dir * l
		var rang: Array[Vector3] = []
		for k in 6:
			var q := bord.lerp(dehors, S[k])
			var e: float = _epaisseur(q.y) * Z[k] * (1.0 + 0.05 * sin(q.x * 5.0 + q.y * 3.1) + 0.04 * sin(q.y * 7.0 - q.x * 3.0))
			rang.append(Vector3(q.x, q.y, e))
		rang.append(Vector3(OEIL.x + dir.x * l * 1.035, OEIL.y + dir.y * l * 1.035, 0.0))
		for k in 6:
			var q := bord.lerp(dehors, S[5 - k])
			var e: float = _epaisseur(q.y) * Z[5 - k] * (1.0 + 0.05 * sin(q.x * 4.0 - q.y * 3.7) + 0.04 * cos(q.y * 6.0 + q.x * 4.0))
			rang.append(Vector3(q.x, q.y, -e))
		var dedans := OEIL + dir * _ouvert * 0.91
		rang.append(Vector3(dedans.x, dedans.y, 0.0))
		rangs.append(rang)
	var n := 14
	var normales: Array = []
	for i in TOURS:
		var l: Array[Vector3] = []
		for k in n:
			var a: Vector3 = rangs[(i + 1) % TOURS][k]
			var b: Vector3 = rangs[(i + TOURS - 1) % TOURS][k]
			var c: Vector3 = rangs[i][(k + 1) % n]
			var d: Vector3 = rangs[i][(k + n - 1) % n]
			l.append((a - b).cross(d - c).normalized())
		normales.append(l)
	# Sens : la face avant regarde +z.
	var signe := 1.0 if normales[0][2].z > 0.0 else -1.0
	var coul := couleur.srgb_to_linear()
	coul.a = 0.0
	for i in TOURS:
		var j := (i + 1) % TOURS
		for k in n:
			var m := (k + 1) % n
			var q := [[i, k], [j, k], [j, m], [i, k], [j, m], [i, m]]
			var p0: Vector3 = rangs[i][k]
			var fn := (rangs[j][k] - p0).cross(rangs[j][m] - p0) as Vector3
			if fn.dot(normales[i][k] * signe) > 0.0:
				q = [[i, k], [j, m], [j, k], [i, k], [i, m], [j, m]]
			for v: Array in q:
				r._s(rangs[v[0]][v[1]], normales[v[0]][v[1]] * signe, coul, Vector2.ZERO)
	# La source : des racines d'or montent du sol, se rejoignent sous l'œil, puis
	# s'écartent de part et d'autre et filent vers les épaules. Jamais d'anneau.
	for face: float in [1.0, -1.0]:
		var o := _ouvert / Vector2(0.33, 0.39)
		r._sur_pierre([Vector2(0.02, 1.70), Vector2(0.16, 1.88) , OEIL + Vector2(0.34, -0.50) * o, OEIL + Vector2(0.50, -0.22) * o, OEIL + Vector2(0.47, 0.14) * o,
			OEIL + Vector2(0.52, 0.42) * o, OEIL + Vector2(0.36, 0.74) * o, OEIL + Vector2(0.30, 1.02) * o], face, 0.080, 0.020, couleur)
		r._sur_pierre([Vector2(0.02, 1.72), OEIL + Vector2(-0.22, -0.60) * o, OEIL + Vector2(-0.42, -0.40) * o, OEIL + Vector2(-0.52, -0.12) * o, OEIL + Vector2(-0.68, 0.10) * o],
			face, 0.064, 0.018, couleur)
		r._sur_pierre([OEIL + Vector2(0.51, 0.36) * o, OEIL + Vector2(0.62, 0.50) * o, OEIL + Vector2(0.64, 0.70) * o], face, 0.030, 0.012, couleur)
		var tronc: Array[Vector2] = [Vector2(0.03, 1.72), Vector2(0.12, 1.42), Vector2(0.02, 1.12), Vector2(-0.05, 0.80), Vector2(0.05, 0.46), Vector2(0.0, 0.10), Vector2(-0.10, -0.25), Vector2(-0.06, -0.7), Vector2(-0.12, -1.1), Vector2(-0.10, -1.9)]
		r._sur_pierre(tronc, face, 0.070, 0.105, couleur)
		r._sur_pierre([Vector2(0.10, 1.42), Vector2(0.27, 1.18), Vector2(0.36, 0.86), Vector2(0.50, 0.55), Vector2(0.52, 0.18), Vector2(0.62, -0.25), Vector2(0.60, -0.8), Vector2(0.64, -1.7)], face, 0.036, 0.062, couleur)
		r._sur_pierre([Vector2(-0.04, 0.82), Vector2(-0.24, 0.58), Vector2(-0.33, 0.24), Vector2(-0.50, -0.08), Vector2(-0.55, -0.6), Vector2(-0.62, -1.5)], face, 0.034, 0.060, couleur)
		r._sur_pierre([Vector2(0.42, 0.72), Vector2(0.30, 0.42), Vector2(0.33, 0.10), Vector2(0.26, -0.35)], face, 0.022, 0.034, couleur)
	return r.maillage()


func _sur_pierre(trace: Array[Vector2], face: float, l0: float, l1: float, couleur: Color) -> void:
	var pts: Array[Vector3] = []
	var ns: Array[Vector3] = []
	var ls: Array[float] = []
	for i in trace.size():
		var q := trace[i]
		var e := _face(q)
		pts.append(Vector3(q.x, q.y, e * face))
		var pente := (_epaisseur(q.y - 0.1) - _epaisseur(q.y + 0.1)) / 0.2
		ns.append(Vector3(q.x * 0.35, pente, face).normalized())
		ls.append(lerpf(l0, l1, float(i) / (trace.size() - 1)))
	ruban(pts, ns, ls, couleur)


## Profondeur de la face de la pierre levée en `q`.
func _face(q: Vector2) -> float:
	const S := [0.0, 0.10, 0.34, 0.66, 0.88, 1.0]
	const Z := [0.80, 1.0, 1.04, 0.98, 0.84, 0.50]
	var o := OEIL
	var d := q - o
	var dir := d.normalized()
	var l := 0.30
	while _dans(o + dir * l) and l < 7.0:
		l += 0.02
	var b := (dir * _ouvert).length()
	var s := clampf((d.length() - b) / maxf(l - b, 0.01), 0.0, 1.0)
	for k in 5:
		if s <= S[k + 1]:
			return _epaisseur(q.y) * lerpf(Z[k], Z[k + 1], (s - S[k]) / (S[k + 1] - S[k]))
	return _epaisseur(q.y) * 0.5


func _epaisseur(y: float) -> float:
	return (lerpf(0.60, 0.53, smoothstep(-1.0, 1.0, y)) if y < 1.0 else lerpf(0.53, 0.20, smoothstep(0.8, 4.1, y))) * lerpf(1.0, _carrure, 0.7)


func _dans(q: Vector2) -> bool:
	if q.y < _bas - PIED:
		return false
	var u := clampf((q.y - _bas) / (3.90 - _bas), 0.0, 1.0)
	var axe := lerpf(-0.03, 0.16, u * u)
	# Large au pied, taille à mi-hauteur, épaules rondes, tête penchée.
	var w := lerpf(0.86, 0.66, smoothstep(0.0, 0.45, u)) + 0.07 * smoothstep(0.45, 0.74, u)
	w *= sqrt(maxf(0.0, 1.0 - pow(maxf(u - 0.70, 0.0) / 0.30, 2.2))) * _carrure
	var x := q.x - axe
	return x < w * (1.0 - 0.06 * smoothstep(0.75, 1.0, u)) and x > -w * (1.0 - 0.16 * smoothstep(0.70, 0.95, u))
