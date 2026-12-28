extends RefCounted
## Volumes simples pour les silhouettes d'essai des grandes créatures
## (docs/plan_creatures.md §8, essai 0). Rien n'est branché dans le jeu.
## Repère d'une créature : l'avant vers -Z, l'origine au sol (ou au ras de l'eau).

var points := PackedVector3Array()
## Finesse : 1 comme dessiné ; plus, des ronds plus ronds ; sous 0,7, des anneaux
## et des tranches en moins (mi-distance).
var fin := 1.0
## Couleur imposée (alpha : sa force) ; sans elle, pierre et mousse.
var teinte := Color(0, 0, 0, 0)
var teintes := PackedColorArray()
var ronds := PackedInt32Array()
var _rond := -1


func triangles() -> int:
	return points.size() / 3


func tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	points.append_array([a, b, c])
	for i in 3:
		teintes.append(teinte)
		ronds.append(_rond)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tri(a, b, c)
	tri(a, c, d)


## Courbe douce par des points [Vector3, demi-largeur, demi-hauteur], `k` pas
## entre deux points.
static func lisse(p: Array, k := 3) -> Array:
	var r := []
	for i in p.size() - 1:
		var a: Array = p[maxi(i - 1, 0)]
		var b: Array = p[i]
		var c: Array = p[i + 1]
		var d: Array = p[mini(i + 2, p.size() - 1)]
		for j in k:
			var t := float(j) / k
			r.append([(b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t),
				lerpf(b[1], c[1], smoothstep(0, 1, t)), lerpf(b[2], c[2], smoothstep(0, 1, t))])
	r.append(p[-1])
	return r


## Corps en fuseau le long d'une courbe, `n` côtés, fermé aux deux bouts.
func fuseau(c: Array, n := 8, cote := Vector3.RIGHT) -> void:
	n = maxi(3, roundi(n * fin))
	_rond = 0
	if fin < 0.7 and c.size() > 6:
		var moins := []
		for i in range(0, c.size() - 1, 3):
			moins.append(c[i])
		moins.append(c[-1])
		c = moins
	var avant: Array[Vector3] = []
	for i in c.size():
		var t := ((c[mini(i + 1, c.size() - 1)][0] as Vector3) - (c[maxi(i - 1, 0)][0] as Vector3)).normalized()
		cote = (cote - t * cote.dot(t)).normalized()
		var haut := cote.cross(t).normalized()
		var rang: Array[Vector3] = []
		for j in n:
			var a := TAU * j / n
			rang.append(c[i][0] + cote * cos(a) * float(c[i][1]) + haut * sin(a) * float(c[i][2]))
		for j in n:
			if i > 0:
				quad(avant[j], avant[(j + 1) % n], rang[(j + 1) % n], rang[j])
			if i == 0 or i == c.size() - 1:
				tri(c[i][0], rang[j], rang[(j + 1) % n])
		avant = rang
	_rond = -1


func boule(o: Vector3, r: Vector3, b := Basis.IDENTITY, n := 10, m := 6) -> void:
	n = maxi(4, roundi(n * fin))
	m = maxi(3, roundi(m * fin))
	_rond = 0
	for i in m:
		for j in n:
			var q := []
			for e: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1), Vector2i(i + 1, j)]:
				var f := PI * e.x / m
				var a := TAU * e.y / n
				q.append(o + b * (Vector3(sin(f) * cos(a), cos(f), sin(f) * sin(a)) * r))
			if i > 0:
				tri(q[0], q[1], q[2])
			if i < m - 1:
				tri(q[0], q[2], q[3])
	_rond = -1


## Plaque plate et épaisse (une lauze) : contour, épaisseur vers `e`.
func plaque(p: Array, e: Vector3) -> void:
	for i in range(1, p.size() - 1):
		tri(p[0] + e, p[i] + e, p[i + 1] + e)
		if fin >= 0.7:
			tri(p[0] - e, p[i + 1] - e, p[i] - e)
	for i in p.size() if fin >= 0.7 else 0:
		var a: Vector3 = p[i]
		var b: Vector3 = p[(i + 1) % p.size()]
		quad(a - e, b - e, b + e, a + e)


## Lauze dressée sur un dos : pied, hauteur, longueur, penchée vers l'arrière.
func dressee(o: Vector3, h: float, l: float, penche := 0.5, ep := 0.16, dir := Vector3.BACK) -> void:
	var u := Vector3.UP * h + dir * h * penche
	plaque([o - dir * l * 0.5, o - dir * l * 0.3 + u * 0.75, o + u, o + dir * l * 0.35 + u * 0.9, o + dir * l * 0.55],
		dir.cross(Vector3.UP).normalized() * ep)


## Aile en lauzes qui se recouvrent : bord d'attaque `a`, bout arrière `b` de
## chaque lauze (même nombre), pas à pas de l'épaule à la pointe.
func aile(a: Array, b: Array, ep := 0.12, large := 1.18) -> void:
	for i in a.size() - 1:
		var p0: Vector3 = a[i]
		var p1: Vector3 = p0.lerp(a[i + 1], large)
		var q0: Vector3 = b[i]
		var q1: Vector3 = p1 + (q0 - p0) * 0.93
		var e := (p1 - p0).cross(q0 - p0).normalized() * ep
		var dec := e * (0.8 if i % 2 == 0 else -0.8)
		plaque([p0 + dec, p1 + dec, q1 + dec, q1.lerp(q0, 0.5) + (q0 - p0) * 0.07 + dec, q0 + dec], e)
	var os := []
	for i in a.size():
		var g := lerpf(0.5, 0.14, float(i) / (a.size() - 1))
		os.append([a[i], g, g])
	fuseau(os, 6, Vector3.BACK)


## Surface en grille : `f` donne le point (i, j) ; fermée ou non en j.
func nappe(ni: int, nj: int, f: Callable) -> void:
	for i in ni:
		for j in nj:
			quad(f.call(i, j), f.call(i, j + 1), f.call(i + 1, j + 1), f.call(i + 1, j))


## Petit arbre penché, à la manière du jeu : tronc et boules de feuillage.
func arbre(o: Vector3, h: float, penche: Vector3) -> void:
	var t := o + Vector3.UP * h * 0.62 + penche
	fuseau(lisse([[o - Vector3.UP * 0.4, h * 0.07, h * 0.07], [o + Vector3.UP * h * 0.3 + penche * 0.3, h * 0.05, h * 0.05], [t, h * 0.03, h * 0.03]]), 6)
	boule(t + Vector3.UP * h * 0.1, Vector3(0.32, 0.22, 0.3) * h, Basis.IDENTITY, 8, 5)
	boule(t + penche * 0.35 + Vector3(0.1, -0.02, 0.16) * h, Vector3(0.22, 0.15, 0.22) * h, Basis.IDENTITY, 7, 4)
	boule(t - penche * 0.3 + Vector3(-0.08, 0.2, -0.1) * h, Vector3(0.2, 0.15, 0.2) * h, Basis.IDENTITY, 7, 4)


func maillage() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		s.set_smooth_group(ronds[i])
		s.set_color(teintes[i])
		s.add_vertex(points[i])
	s.generate_normals()
	return s.commit()
