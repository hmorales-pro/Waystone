extends RefCounted
## Arbres peints : couronnes en larges boules recouvertes de touches (petits
## losanges à la normale de la boule : un coup de pinceau), troncs évasés.
## Mêmes données que ArbreMesh : COLOR (a : 1 feuillage), UV (souplesse,
## hauteur dans la couronne), pied en y = 0.

const E := ArbreMesh.Essence


static func essence(sorte: int, variante: int, loin: bool) -> ArrayMesh:
	var a := ArbreMesh.new(4177 + sorte * 31 + variante * 7)
	match sorte:
		E.ELANCE:
			_elance(a, variante, loin)
		E.CONIFERE:
			_conifere(a, variante, loin)
		E.SAULE:
			_saule(a, variante, loin)
		E.PARASOL:
			_parasol(a, variante, loin)
		_:
			_rond(a, variante, loin)
	return a.maillage()


## Tronc évasé au pied, avec ses racines (le shader lit la hauteur dans UV.y).
static func _tronc(a: ArbreMesh, points: Array[Vector3], rayons: Array[float], pans: int, c: Color, racines: int) -> void:
	var debut := a.pos.size()
	a.tige(points, rayons, pans, c)
	for k in racines:
		var t := TAU * (k + a.rng.randf() * 0.5) / racines
		var d := Vector3(cos(t), 0.0, sin(t))
		var r: float = rayons[0]
		a.tige([d * r * 0.25 + Vector3(0, 0.75, 0), d * r * 0.95 + Vector3(0, 0.22, 0), d * r * 1.9 + Vector3(0, -0.12, 0), d * r * 2.7 + Vector3(0, -0.6, 0)],
			[r * 0.40, r * 0.34, r * 0.20, r * 0.06], 5, c)
	for i in range(debut, a.pos.size()):
		a.uv[i] = Vector2(0.0, clampf(a.pos[i].y / 5.0, 0.0, 1.0))


## Boules annoncées, puis leurs touches. `touches` par boule, longues de `taille`.
static func _feuillage(a: ArbreMesh, niveau: int, c: Color, rond: float, souple: float, touches: int, taille: float, pend := 0.0) -> void:
	var boules: Array = a._boules.duplicate()
	var bas := INF
	var haut := -INF
	var coeur := Vector3.ZERO
	for b: Array in boules:
		bas = minf(bas, b[0].y - b[1].y)
		haut = maxf(haut, b[0].y + b[1].y)
		coeur += b[0]
	coeur /= boules.size()
	coeur.y = lerpf(bas, haut, 0.35)
	var debut := a.pos.size()
	a.feuillage(niveau, c, 0.05, rond, souple)
	for i in range(debut, a.pos.size()): # seules les touches portent ombre (arbre.gdshader)
		var k := a.col[i]
		k.a = 0.94
		a.col[i] = k
	var cl := c.srgb_to_linear()
	var g := a.rng
	for i in boules.size():
		var o: Vector3 = boules[i][0]
		var r: Vector3 = boules[i][1]
		var n := int(touches * clampf(r.x * r.y / 1.6, 0.45, 2.2))
		for k in n:
			var y := 1.0 - 2.0 * (k + g.randf()) / n
			var t := k * 2.39996 + g.randf() * 0.6
			var d := Vector3(cos(t) * sqrt(1.0 - y * y), y, sin(t) * sqrt(1.0 - y * y))
			var p := o + d * r * g.randf_range(0.93, 1.04)
			var cache := false
			for j in boules.size():
				if j != i and ((p - boules[j][0]) / (boules[j][1] * 0.92)).length_squared() < 1.0:
					cache = true
					break
			if cache:
				continue
			var nr := (d / r).normalized().lerp((p - coeur).normalized(), rond).normalized()
			# Le losange se couche sur la boule, la pointe vers le bas et dehors.
			var axe := (Vector3(0, -1.0 - pend, 0) + d * 0.55 + Vector3(g.randf() - 0.5, g.randf() - 0.5, g.randf() - 0.5) * 1.3).normalized()
			axe = (axe - d * axe.dot(d) * 0.55).normalized()
			var cote := axe.cross(d).normalized()
			var l := taille * g.randf_range(0.7, 1.35) * (1.0 + pend * 0.8)
			var w := l * g.randf_range(0.42, 0.62) / (1.0 + pend * 0.6)
			var h := clampf((p.y - bas) / (haut - bas), 0.0, 1.0)
			var ton := g.randf_range(0.88, 1.16)
			var col := Color(cl.r * ton, cl.g * ton, cl.b * ton, 1.0)
			var u := Vector2(souple * lerpf(0.5, 1.1, h), h)
			var p0 := p - axe * l * 0.42
			var p1 := p + axe * l * 0.62 + d * l * 0.16
			var pa := p + cote * w - axe * l * 0.03
			var pb := p - cote * w - axe * l * 0.03
			for v: Vector3 in [p0, pa, p1, p0, p1, pb]:
				a._sommet(v, nr, col, u)


static func _rond(a: ArbreMesh, variante: int, loin: bool) -> void:
	var g := a.rng
	var s := -1.0 if variante == 1 else 1.0
	var bois := Color("8a6b58")
	var p := 0.24 * s
	_tronc(a, [Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.05, 0), Vector3(0.03 * s, 0.7, 0), Vector3(p, 2.1, 0.08 * s), Vector3(p * 0.5, 4.4, 0)],
		[0.62, 0.50, 0.33, 0.25, 0.13], 5 if loin else 8, bois, 0 if loin else 5)
	if not loin:
		a.tige([Vector3(p, 2.1, 0), Vector3(-0.75, 3.1, 0.25), Vector3(-1.35, 4.2, 0.45)], [0.17, 0.12, 0.06], 5, bois)
		a.tige([Vector3(p, 2.5, 0), Vector3(0.85, 3.3, -0.35), Vector3(1.30, 4.3, -0.6)], [0.15, 0.10, 0.05], 5, bois)
	a.boule(Vector3(0, 5.05, 0), Vector3(2.0, 1.45, 2.0))
	a.boule(Vector3(0.35 * s, 6.25, -0.2), Vector3(1.45, 1.10, 1.45))
	for k in 6:
		var t := TAU * k / 6.0 + (0.5 if variante == 1 else 0.0) + g.randf() * 0.4
		var r := g.randf_range(1.05, 1.42)
		a.boule(Vector3(cos(t) * 1.75, 4.15 + g.randf() * 1.0, sin(t) * 1.75), Vector3(r * 1.08, r * 0.82, r * 1.08))
	_feuillage(a, 0 if loin else 1, Color("7fa648"), 0.42, 1.0, 12 if loin else 46, 0.95 if loin else 0.50)


static func _elance(a: ArbreMesh, variante: int, loin: bool) -> void:
	var g := a.rng
	var s := -1.0 if variante == 1 else 1.0
	_tronc(a, [Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.10 * s, 1.6, 0.04), Vector3(-0.06 * s, 3.8, 0.08), Vector3(0.0, 6.4, 0.0)],
		[0.34, 0.25, 0.17, 0.13, 0.05], 5 if loin else 7, Color("e2d6c6"), 0 if loin else 4)
	var n := 6
	for k in n:
		var u := float(k) / (n - 1)
		var r: float = lerpf(1.22, 0.62, u * u) * g.randf_range(0.92, 1.08) * (0.86 if k == 0 else 1.0)
		var t := k * 2.4 + variante
		a.boule(Vector3(cos(t) * 0.42 * (1.0 - u), 2.9 + u * 4.0, sin(t) * 0.42 * (1.0 - u)), Vector3(r, r * 0.95, r))
	_feuillage(a, 0 if loin else 1, Color("a9b84c"), 0.35, 1.2, 12 if loin else 50, 0.75 if loin else 0.40)


static func _conifere(a: ArbreMesh, variante: int, loin: bool) -> void:
	var g := a.rng
	var c := Color("4f8068").srgb_to_linear()
	c.a = 1.0
	_tronc(a, [Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.03, 2.5, 0), Vector3(0, 6.4, 0)],
		[0.40, 0.29, 0.20, 0.05], 5 if loin else 7, Color("7a5f55"), 0 if loin else 4)
	var etages := (5 if variante == 0 else 6) if loin else (8 if variante == 0 else 9)
	var bas := 1.1
	var haut := 8.0
	for k in etages:
		var u := float(k) / (etages - 1)
		var y := lerpf(1.75, 7.1, pow(u, 0.92))
		var r := lerpf(2.15, 0.42, pow(u, 0.85)) * g.randf_range(0.92, 1.08)
		var hc := lerpf(1.35, 0.95, u)
		# Cœur sombre de l'étage : une cloche.
		var pans := 6 if loin else 9
		var h0 := clampf((y - bas) / (haut - bas), 0.0, 1.0)
		var sombre := Color(c.r * 0.72, c.g * 0.78, c.b * 0.88, 1.0)
		for i in pans:
			var t0 := TAU * i / pans
			var t1 := TAU * (i + 1) / pans
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			for v: Array in [[Vector3(0, y + hc, 0), (d0 + d1 + Vector3.UP).normalized()], [Vector3(0, y - 0.12, 0) + d1 * r * 0.72, (d1 + Vector3.UP * 0.6).normalized()],
					[Vector3(0, y - 0.12, 0) + d0 * r * 0.72, (d0 + Vector3.UP * 0.6).normalized()]]:
				a._sommet(v[0], v[1], sombre, Vector2(0.4, h0 * 0.8))
		# Rameaux : palmes tombantes, la pointe relevée.
		var nb := maxi(5, int(lerpf(8, 5, u))) if loin else maxi(6, int(lerpf(13, 6, u)))
		var tour := g.randf() * TAU
		for i in nb:
			var t := tour + TAU * (i + g.randf_range(-0.25, 0.25)) / nb
			var d := Vector3(cos(t), 0, sin(t))
			var cote := Vector3(-d.z, 0, d.x)
			var l := r * g.randf_range(0.88, 1.14)
			var w := r * g.randf_range(0.30, 0.42) * (1.25 if loin else 1.0)
			var ton := g.randf_range(0.90, 1.14)
			var cc := Color(c.r * ton, c.g * ton, c.b * ton, 1.0)
			var o := Vector3(0, y + hc * 0.42, 0)
			var m := Vector3(0, y + hc * 0.10, 0) + d * l * 0.55
			var bout := Vector3(0, y - 0.26, 0) + d * l
			var ga := m + cote * w + Vector3(0, -0.16, 0)
			var dr := m - cote * w + Vector3(0, -0.16, 0)
			var nh := (d * 0.75 + Vector3.UP).normalized()
			for v: Array in [[o, nh], [ga, (nh + cote * 0.7).normalized()], [m, nh], [o, nh], [m, nh], [dr, (nh - cote * 0.7).normalized()],
					[m, nh], [ga, (nh + cote * 0.7).normalized()], [bout, (d + Vector3.UP * 0.5).normalized()],
					[m, nh], [bout, (d + Vector3.UP * 0.5).normalized()], [dr, (nh - cote * 0.7).normalized()]]:
				var pt: Vector3 = v[0]
				var ext := Vector2(pt.x, pt.z).length() / r
				a._sommet(pt, v[1], cc, Vector2(0.55 * ext, clampf(h0 * 0.62 + ext * 0.42, 0.0, 1.0)))


static func _saule(a: ArbreMesh, variante: int, loin: bool) -> void:
	var g := a.rng
	var s := -1.0 if variante == 1 else 1.0
	_tronc(a, [Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.18 * s, 1.3, 0.05), Vector3(0.48 * s, 2.7, 0.0), Vector3(0.3 * s, 4.3, 0.0)],
		[0.66, 0.50, 0.33, 0.25, 0.12], 5 if loin else 8, Color("84715e"), 0 if loin else 5)
	a.boule(Vector3(0.25 * s, 5.1, 0), Vector3(2.05, 1.20, 2.05))
	for k in 9:
		var t := TAU * k / 9.0 + g.randf() * 0.4
		var d := 1.75 + g.randf() * 0.4
		a.boule(Vector3(0.25 * s + cos(t) * d, 3.75 - g.randf() * 0.5, sin(t) * d), Vector3(0.68, 1.40 + g.randf() * 0.4, 0.68))
	_feuillage(a, 0 if loin else 1, Color("9aaa5a"), 0.5, 1.5, 8 if loin else 34, 0.8 if loin else 0.5, 0.9)


static func _parasol(a: ArbreMesh, variante: int, loin: bool) -> void:
	var s := -1.0 if variante == 1 else 1.0
	var bois := Color("93705c")
	_tronc(a, [Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.12 * s, 1.2, 0.0), Vector3(0.45 * s, 2.8, 0.1), Vector3(0.9 * s, 4.7, 0.1)],
		[0.46, 0.33, 0.23, 0.17, 0.10], 5 if loin else 7, bois, 0 if loin else 4)
	if not loin:
		a.tige([Vector3(0.42 * s, 2.8, 0.1), Vector3(-0.1 * s, 3.7, 0.3), Vector3(-0.45 * s, 4.5, 0.6)], [0.12, 0.09, 0.05], 5, bois)
		a.tige([Vector3(0.52 * s, 3.2, 0.1), Vector3(1.2 * s, 4.0, -0.2), Vector3(1.7 * s, 4.7, -0.5)], [0.11, 0.08, 0.05], 5, bois)
	a.boule(Vector3(0.75 * s, 5.25, 0.0), Vector3(1.95, 0.72, 1.85))
	a.boule(Vector3(-0.5 * s, 4.85, 0.75), Vector3(1.30, 0.55, 1.2))
	a.boule(Vector3(1.75 * s, 4.95, -0.8), Vector3(1.30, 0.55, 1.2))
	a.boule(Vector3(0.9 * s, 4.75, 1.2), Vector3(1.0, 0.45, 0.95))
	_feuillage(a, 0 if loin else 1, Color("7ea868"), 0.3, 0.8, 12 if loin else 62, 0.8 if loin else 0.42)
