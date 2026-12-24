extends RefCounted
## Arbres peints : couronnes en larges boules recouvertes de touches (petits
## losanges à la normale de la boule : un coup de pinceau), troncs évasés.
## Mêmes données que ArbreMesh : COLOR (a : 1 feuillage), UV (souplesse,
## hauteur dans la couronne), pied en y = 0.

const E := ArbreMesh.Essence
## Finesse : de près ; de loin (mêmes boules, moins de touches) ; à l'horizon
## (silhouette nue) ; l'ombre seule (touches larges, la lumière passe entre).
enum { PRES, LOIN, HORIZON, OMBRE }
const BOULES_HORIZON := 7
const DORABLE := 0.8 # COLOR.a du feuillage des élancés (0,5 à 0,9 dans le shader)


static func essence(sorte: int, variante: int, detail: int, part := 1.0) -> ArrayMesh:
	var a := ArbreMesh.new(4177 + sorte * 31 + variante * 7)
	a.set_meta("detail", detail)
	a.set_meta("part", part)
	var loin := detail != PRES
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


## Un bloc de feuilles montré seul (rayon 1) : une boule de couronne et ses
## touches, à mi-hauteur de la lumière d'un arbre (ni pied bleu, ni cime dorée).
static func touffe(loin: bool) -> ArrayMesh:
	var a := ArbreMesh.new(6029)
	a.set_meta("detail", LOIN if loin else PRES)
	a.set_meta("part", 1.0)
	a.boule(Vector3.ZERO, Vector3.ONE)
	_feuillage(a, 0 if loin else 1, Color("7fa648"), 0.42, 0.6, 14, 0.86 if loin else 0.80)
	for i in a.uv.size():
		a.uv[i].y = lerpf(0.28, 0.80, a.uv[i].y)
	return a.maillage()


## Corniche d'un arbre de paroi : un ressaut de la falaise, large et peu
## saillant, dont le dessous rentre aussitôt dans la roche (vide vers +x, paroi
## vers -x, où tout est enfoui). Un tapis d'herbe dessus ; le tronc est planté
## dedans.
static func corniche() -> ArrayMesh:
	var a := ArbreMesh.new(911)
	var g := a.rng
	const N := 9
	var roche := Color("a08c80").srgb_to_linear()
	var vert := Color("6f8d42").srgb_to_linear()
	# Le long de la paroi : lèvre, ventre et pied du ressaut.
	var fond: Array[Vector3] = []
	var levre: Array[Vector3] = []
	var ventre: Array[Vector3] = []
	var pied: Array[Vector3] = []
	for i in N:
		var u := lerpf(-1.0, 1.0, float(i) / (N - 1))
		var large := sqrt(maxf(0.0, 1.0 - u * u * 0.96)) * g.randf_range(0.84, 1.10)
		var z := u * 2.5
		fond.append(Vector3(-2.2, 0.55, z))
		levre.append(Vector3(-0.75 + 1.65 * large, -0.10 - 0.30 * u * u + g.randf_range(-0.07, 0.07), z))
		ventre.append(Vector3(-0.95 + 1.55 * large, -0.10 - 0.62 * large - 0.30 * u * u, z * 0.97))
		pied.append(Vector3(-2.4, -0.5 - 2.6 * large + g.randf_range(-0.3, 0.3), z * 0.86))
	var face := func(q: Array, c: Color, ton: float, brin: float, vers: Vector3) -> void:
		var n: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[2] as Vector3) - q[0])
		for v: int in ([0, 2, 1] if n.dot(vers) > 0.0 else [0, 1, 2]):
			a._sommet(q[v], (n.normalized() * signf(n.dot(vers))).lerp(vers.normalized(), 0.35).normalized(),
				Color(c.r * ton, c.g * ton, c.b * ton, brin), Vector2(0.0, 0.5))
	for i in N - 1:
		for q: Array in [[fond[i], levre[i], levre[i + 1]], [fond[i], levre[i + 1], fond[i + 1]]]:
			face.call(q, vert, 1.0, 1.0, Vector3(0.25, 1.0, 0.0))
		# L'herbe retombe en festons sur la lèvre.
		var bas := (levre[i] + levre[i + 1]) * 0.5 + Vector3(0.05, -g.randf_range(0.16, 0.36), 0.0)
		face.call([levre[i], bas, levre[i + 1]], vert, 0.86, 1.0, Vector3(1.0, 0.5, 0.0))
		for q: Array in [[levre[i], ventre[i], ventre[i + 1]], [levre[i], ventre[i + 1], levre[i + 1]]]:
			face.call(q, roche, 1.0, 0.0, Vector3(1.0, 0.1, 0.0))
		for q: Array in [[ventre[i], pied[i], pied[i + 1]], [ventre[i], pied[i + 1], ventre[i + 1]]]:
			face.call(q, roche, 0.80, 0.0, Vector3(1.0, -0.7, 0.0))
	# Quelques brins au bord du vide.
	for k in 12:
		var i := g.randi_range(1, N - 2)
		var o := levre[i].lerp(fond[i], g.randf_range(0.05, 0.45)) + Vector3(0, 0, g.randf_range(-0.25, 0.25))
		var cote := Vector3(0.0, 0.0, 0.05)
		for v: Vector3 in [o - cote, o + Vector3(g.randf_range(0.05, 0.25), g.randf_range(0.28, 0.55), 0), o + cote]:
			a._sommet(v, Vector3(0.4, 1.0, 0.0).normalized(), Color(vert.r, vert.g, vert.b, 1.0), Vector2(clampf(v.y, 0.0, 0.6), 0.75))
	return a.maillage()


## Tronc évasé au pied, avec ses racines (le shader lit la hauteur dans UV.y).
static func _tronc(a: ArbreMesh, points: Array[Vector3], rayons: Array[float], pans: int, c: Color, racines: int) -> void:
	var debut := a.pos.size()
	if int(a.get_meta("detail")) >= HORIZON:
		points = [points[0], points[points.size() / 2], points[-1]]
		rayons = [rayons[1], rayons[rayons.size() / 2], rayons[-1]]
		pans = 3 if int(a.get_meta("detail")) == HORIZON else 4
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
## Une touche : un coup de pinceau à cinq côtés, couché sur la boule. Elles sont
## tirées au large les unes des autres, sans jamais s'aligner.
static func _feuillage(a: ArbreMesh, niveau: int, c: Color, rond: float, souple: float, touches: int, taille: float, pend := 0.0) -> void:
	var detail: int = a.get_meta("detail")
	if detail == PRES: # de près, des touches plus fines et plus nombreuses
		touches = int(touches * 1.7)
		taille *= 0.76
	var part: float = a.get_meta("part")
	touches = maxi(6, int(touches * part))
	# Peu de touches (réglage bas) : elles se collent à la boule, sans pointe qui
	# dépasse (des éclats dans le ciel), et la couronne prend la lumière d'un seul
	# volume (sans quoi, ses facettes se voient : du papier froissé).
	var colle := smoothstep(0.75, 0.55, part)
	rond = lerpf(rond, maxf(rond, 0.72), colle)
	if detail == HORIZON:
		# Les plus grosses boules suffisent, un peu gonflées.
		a._boules.sort_custom(func(x: Array, y: Array) -> bool: return x[1].x * x[1].y > y[1].x * y[1].y)
		while a._boules.size() > BOULES_HORIZON:
			a._boules.pop_back()
		for b: Array in a._boules:
			b[1] *= 1.06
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
	var cl := c.srgb_to_linear()
	var g := a.rng
	if detail == OMBRE:
		a._boules.clear()
		for b: Array in boules:
			var o: Vector3 = b[0]
			var r: Vector3 = b[1]
			var n := clampi(int(6.0 * r.x), 4, 9)
			for k in n:
				# Des feuilles plates, de biais : la tache d'ombre reste ronde et percée.
				var t := TAU * (k + g.randf() * 0.7) / n
				var d := Vector3(cos(t), g.randf_range(-0.5, 0.7), sin(t))
				var p := o + d * r * g.randf_range(0.30, 0.78)
				var u0 := Vector3(cos(t + 1.2), 0.45, sin(t + 1.2)).normalized() * r.x * g.randf_range(0.42, 0.62)
				var v0 := Vector3(-sin(t + 0.7), 0.55, cos(t + 0.7)).normalized() * r.x * g.randf_range(0.42, 0.62)
				for v: Vector3 in [p - u0, p + v0, p + u0, p - u0, p + u0, p - v0]:
					a._sommet(v, Vector3.UP, Color(cl.r, cl.g, cl.b, 1.0), Vector2(souple * 0.8, 0.5))
		return
	a.feuillage(niveau, c, 0.05, rond, souple)
	if detail == HORIZON:
		return
	for i in boules.size():
		var o: Vector3 = boules[i][0]
		var r: Vector3 = boules[i][1]
		var n := int(touches * clampf(r.x * r.y / 1.6, 0.45, 2.2))
		var faites: Array[Vector3] = []
		for k in n:
			# La plus éloignée de quelques places au hasard : ni rang, ni paquet.
			var d := Vector3.UP
			var ecart := -1.0
			for essai in 6:
				var y := g.randf_range(-1.0, 1.0)
				var t := g.randf() * TAU
				var e := Vector3(cos(t) * sqrt(1.0 - y * y), y, sin(t) * sqrt(1.0 - y * y))
				var m := 9.0
				for f in faites:
					m = minf(m, e.distance_squared_to(f))
				if m > ecart:
					ecart = m
					d = e
			faites.append(d)
			var p := o + d * r * lerpf(g.randf_range(0.95, 1.03), 0.965, colle)
			var cache := false
			for j in boules.size():
				if j != i and ((p - boules[j][0]) / (boules[j][1] * 0.92)).length_squared() < 1.0:
					cache = true
					break
			if cache:
				continue
			var nr := (d / r).normalized().lerp((p - coeur).normalized(), rond).normalized()
			# La touche se couche sur la boule, la pointe vers le bas et dehors.
			var axe := (Vector3(0, -1.0 - pend, 0) + d * 0.5 + Vector3(g.randf() - 0.5, g.randf() - 0.5, g.randf() - 0.5) * 1.5).normalized()
			axe = (axe - d * axe.dot(d) * 0.75).normalized()
			var cote := axe.cross(d).normalized()
			var l := taille * g.randf_range(0.75, 1.40) * (1.0 + pend * 0.8)
			var w := l * g.randf_range(0.40, 0.56) / (1.0 + pend * 0.6)
			var h := clampf((p.y - bas) / (haut - bas), 0.0, 1.0)
			var ton := g.randf_range(0.93, 1.10)
			var col := Color(cl.r * ton, cl.g * ton, cl.b * ton, 1.0)
			var u := Vector2(souple * lerpf(0.5, 1.1, h), h)
			var h0 := p - axe * l * 0.44 + cote * w * 0.42
			var h1 := p - axe * l * 0.40 - cote * w * 0.50
			var pa := p + cote * w + axe * l * 0.08 - d * l * 0.05
			var pb := p - cote * w + axe * l * 0.02 - d * l * 0.05
			var bout := p + axe * l * lerpf(0.60, 0.50, colle) + d * l * lerpf(0.15, -0.05, colle)
			for v: Vector3 in [h0, pa, bout, h0, bout, pb, h0, pb, h1]:
				# La lumière glisse sur la boule entière ; chaque touche n'y garde qu'un
				# rien de sa propre pente (sinon, des éclats de pierre).
				var nv := ((v - o) / (r * r)).normalized().lerp((v - coeur).normalized(), rond)
				a._sommet(v, nv.lerp(nr, 0.28).normalized(), col, u)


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
	_feuillage(a, 0 if loin else 1, Color("7fa648"), 0.42, 1.0, 9 if loin else 25, 1.05 if loin else 0.72)


static func _elance(a: ArbreMesh, variante: int, loin: bool) -> void:
	var g := a.rng
	var s := -1.0 if variante == 1 else 1.0
	_tronc(a, [Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.10 * s, 1.6, 0.04), Vector3(-0.06 * s, 3.8, 0.08), Vector3(0.0, 6.4, 0.0)],
		[0.34, 0.25, 0.17, 0.13, 0.05], 5 if loin else 7, Color("e2d6c6"), 0 if loin else 4)
	var n := 6
	for k in n:
		# Une flamme : des volumes étirés qui se fondent, pas des boules empilées.
		var u := float(k) / (n - 1)
		var r: float = lerpf(1.16, 0.50, u * u) * g.randf_range(0.92, 1.08) * (0.84 if k == 0 else 1.0)
		var t := k * 2.4 + variante
		a.boule(Vector3(cos(t) * 0.40 * (1.0 - u), 2.9 + u * 3.7, sin(t) * 0.40 * (1.0 - u)), Vector3(r, r * lerpf(1.05, 1.85, u), r))
	_feuillage(a, 0 if loin else 1, Color("97b058"), 0.55, 1.2, 9 if loin else 26, 0.86 if loin else 0.60)
	# Marque des élancés : l'arbre.gdshader en dore environ un sur trois.
	for i in a.col.size():
		if a.col[i].a > 0.9:
			a.col[i].a = DORABLE


static func _conifere(a: ArbreMesh, variante: int, loin: bool) -> void:
	var g := a.rng
	var c := Color("568662").srgb_to_linear()
	c.a = 1.0
	_tronc(a, [Vector3(0, ArbreMesh.PIED, 0), Vector3(0, 0.1, 0), Vector3(0.03, 2.5, 0), Vector3(0, 6.4, 0)],
		[0.40, 0.29, 0.20, 0.05], 5 if loin else 7, Color("7a5f55"), 0 if loin else 4)
	var detail: int = a.get_meta("detail")
	# De loin aussi, une robe serrée : cinq jupes plates se comptaient.
	var etages := (7 if variante == 0 else 8) if loin else (8 if variante == 0 else 9)
	if detail >= HORIZON:
		etages = 6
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
				var v0: Vector3 = v[0]
				if detail == HORIZON: # la cloche seule fait l'étage : plus large, plus haute
					v0 = Vector3(v0.x * 1.36, v0.y + (0.55 if v0.y > y else -0.10), v0.z * 1.36)
				a._sommet(v0, v[1], sombre if detail != HORIZON else c, Vector2(0.4, h0 * 0.8))
		if detail == HORIZON:
			continue
		# Rameaux : palmes tombantes, la pointe relevée.
		var nb := 5 if detail == OMBRE else maxi(5, int(lerpf(9, 5, u))) if loin else maxi(6, int(lerpf(13, 6, u)))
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
	_feuillage(a, 0 if loin else 1, Color("9aaa5a"), 0.5, 1.5, 7 if loin else 20, 0.9 if loin else 0.66, 0.9)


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
	_feuillage(a, 0 if loin else 1, Color("7ea868"), 0.3, 0.8, 9 if loin else 32, 0.9 if loin else 0.62)
