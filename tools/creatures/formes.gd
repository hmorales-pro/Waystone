extends RefCounted
## Les propositions de silhouette, trois par créature. `pose` : "loin" (en vol,
## en route) ou "pres" (posée, accueille). Tailles de docs/plan_creatures.md §6.1.

const V := preload("res://tools/creatures/volumes.gd")
const NOMS := {
	"dragon": ["A", "B", "C"], "tortue": ["A", "B", "C"], "geant": ["A", "B", "C"],
}


static func fait(qui: String, lettre: String, pose: String) -> RefCounted:
	var v := V.new()
	new().call("_%s_%s" % [qui, lettre.to_lower()], v, pose == "pres")
	return v


static func _dos(v: V, c: Array, de: int, a: int, h: float, pas := 2) -> void:
	for i in range(de, a, pas):
		var k := sin(PI * float(i - de + 1) / (a - de + 1))
		var dir: Vector3 = ((c[mini(i + 1, c.size() - 1)][0] as Vector3) - (c[maxi(i - 1, 0)][0] as Vector3)).normalized()
		if dir.z < 0.0:
			dir = -dir
		dir.y *= 0.6
		v.dressee(c[i][0] + Vector3.UP * float(c[i][2]) * 0.8, h * (0.35 + 0.65 * k), 1.5 * (0.5 + 0.5 * k), 0.75, 0.2, dir.normalized())


## Tête ronde, museau rond, deux lauzes couchées en guise d'oreilles.
static func _tete(v: V, o: Vector3, b: Basis, t := 1.0) -> void:
	v.boule(o, Vector3(0.95, 0.85, 1.15) * t, b)
	v.boule(o + b * Vector3(0, -0.22, -1.25) * t, Vector3(0.72, 0.55, 0.95) * t, b)
	for s in [-1.0, 1.0]:
		var p := o + b * Vector3(0.55 * s, 0.45, 0.35) * t
		v.plaque([p, p + b * Vector3(0.5 * s, 0.35, 0.5) * t, p + b * Vector3(0.8 * s, 0.25, 1.25) * t, p + b * Vector3(0.3 * s, 0.1, 1.1) * t, p + b * Vector3(-0.1 * s, 0, 0.6) * t], b * Vector3(0, 0.1, 0) * t)


static func _patte(v: V, h: Vector3, g: Vector3, p: Vector3, r: float) -> void:
	v.fuseau(V.lisse([[h, r * 1.25, r * 1.5], [g, r * 0.8, r * 0.85], [p + Vector3.UP * 0.35, r * 0.65, r * 0.7]]), 7)
	v.boule(p + Vector3(0, 0.25, -0.25), Vector3(r * 1.05, 0.36, r * 1.4), Basis.IDENTITY, 8, 4)


# --- Dragon ------------------------------------------------------------------------

## A : l'éperon ailé. Quatre pattes, long cou, grandes ailes en toit de lauzes.
static func _dragon_a(v: V, pres: bool) -> void:
	var c: Array
	if pres:
		c = V.lisse([[Vector3(3.4, 0.35, 12.5), 0.15, 0.12], [Vector3(3.0, 0.4, 9.5), 0.45, 0.4], [Vector3(1.2, 0.9, 6.8), 0.8, 0.75],
			[Vector3(0.1, 2.2, 3.8), 1.35, 1.25], [Vector3(0, 2.6, 0.6), 1.75, 1.55], [Vector3(0, 2.9, -2.2), 1.55, 1.5],
			[Vector3(0, 4.3, -4.4), 0.95, 0.95], [Vector3(-0.2, 6.0, -5.6), 0.68, 0.68], [Vector3(-0.5, 7.0, -6.9), 0.6, 0.6]])
		_tete(v, Vector3(-0.7, 7.1, -7.7), Basis.from_euler(Vector3(-0.35, 0.35, 0)), 1.1)
		for s in [-1.0, 1.0]:
			_patte(v, Vector3(1.2 * s, 2.5, -2.0), Vector3(1.7 * s, 1.4, -1.5), Vector3(1.6 * s, 0, -2.4), 0.6)
			_patte(v, Vector3(1.2 * s, 2.2, 3.4), Vector3(1.9 * s, 1.5, 2.6), Vector3(1.8 * s, 0, 3.6), 0.7)
		# Aile droite repliée ; aile gauche posée au sol, comme une passerelle.
		v.aile([Vector3(1.4, 4.0, -2.2), Vector3(2.4, 5.6, 0.2), Vector3(2.5, 5.7, 1.8), Vector3(2.3, 5.2, 3.4), Vector3(2.0, 4.5, 5.0), Vector3(1.7, 3.8, 6.6)],
			[Vector3(2.0, 2.2, 1.0), Vector3(2.5, 2.4, 3.2), Vector3(2.5, 2.6, 5.0), Vector3(2.3, 2.7, 6.8), Vector3(2.0, 2.6, 8.4)])
		v.aile([Vector3(-1.4, 4.0, -2.2), Vector3(-3.6, 4.5, -2.8), Vector3(-5.8, 3.7, -3.0), Vector3(-7.8, 2.6, -2.8), Vector3(-9.6, 1.4, -2.2), Vector3(-11.2, 0.3, -1.2)],
			[Vector3(-1.6, 3.2, 3.0), Vector3(-3.9, 3.3, 3.2), Vector3(-6.2, 2.6, 2.9), Vector3(-8.4, 1.6, 2.4), Vector3(-10.4, 0.6, 1.8)])
	else:
		c = V.lisse([[Vector3(0, -0.6, 14), 0.15, 0.12], [Vector3(0, -0.5, 11), 0.4, 0.38], [Vector3(0, 0, 7.4), 0.75, 0.7],
			[Vector3(0, 0.1, 3.8), 1.3, 1.15], [Vector3(0, 0.1, 0.6), 1.7, 1.5], [Vector3(0, 0.4, -2.2), 1.5, 1.4],
			[Vector3(0, 1.2, -4.8), 0.9, 0.9], [Vector3(0, 1.7, -7.2), 0.65, 0.65], [Vector3(0, 1.8, -9), 0.6, 0.6]])
		_tete(v, Vector3(0, 1.8, -9.9), Basis.from_euler(Vector3(-0.12, 0, 0)), 1.1)
		for s in [-1.0, 1.0]:
			_patte(v, Vector3(1.0 * s, -0.4, -1.6), Vector3(1.3 * s, -1.6, 0), Vector3(1.1 * s, -2.1, 1.6), 0.5)
			_patte(v, Vector3(1.0 * s, -0.3, 3.6), Vector3(1.2 * s, -1.2, 5.2), Vector3(1.0 * s, -1.6, 7), 0.55)
			v.aile([Vector3(1.2 * s, 1.0, -2.2), Vector3(3.6 * s, 2.5, -3.2), Vector3(6.0 * s, 3.4, -3.6), Vector3(8.4 * s, 3.8, -3.2), Vector3(10.7 * s, 3.8, -2.2), Vector3(12.7 * s, 3.4, -0.6)],
				[Vector3(1.3 * s, 0.6, 3.6), Vector3(3.8 * s, 1.9, 3.8), Vector3(6.4 * s, 2.7, 3.4), Vector3(9.0 * s, 3.1, 2.8), Vector3(11.5 * s, 3.2, 2.2)])
	v.fuseau(c, 9)
	_dos(v, c, 5, c.size() - 5, 1.2)
	var q: Vector3 = c[0][0]
	v.plaque([q + Vector3(0, 0, -1.6), q + Vector3(1.0, 0, 0.1), q + Vector3(0.6, 0, 1.8), q + Vector3(-0.5, 0, 2.1), q + Vector3(-1.0, 0, 0.3)], Vector3(0, 0.14, 0))


## B : le ruban des crêtes. Pas de pattes : un long corps en arches, trois paires
## d'ailes en feuille, une collerette de lauzes.
static func _dragon_b(v: V, pres: bool) -> void:
	var c: Array
	var ailes: Array
	if pres:
		c = V.lisse([[Vector3(2.0, 0.4, 13.5), 0.12, 0.12], [Vector3(1.6, 0.45, 11), 0.45, 0.45], [Vector3(0.6, 2.6, 8.6), 0.7, 0.7],
			[Vector3(-0.4, 3.3, 6.4), 0.85, 0.85], [Vector3(-0.9, 0.9, 3.9), 1.0, 0.9], [Vector3(-0.6, 3.6, 1.1), 1.1, 1.1],
			[Vector3(0, 4.7, -1.2), 1.15, 1.15], [Vector3(0.4, 1.3, -4.0), 1.2, 1.1], [Vector3(0.3, 1.6, -6.0), 1.1, 1.05],
			[Vector3(0, 4.6, -6.6), 0.9, 0.9], [Vector3(-0.3, 6.6, -7.4), 0.75, 0.75], [Vector3(-0.5, 7.0, -8.6), 0.7, 0.7]], 3)
		ailes = [[Vector3(0, 5.4, -1.2), 6.4, 1.05], [Vector3(-0.4, 3.9, 6.4), 4.6, 1.0], [Vector3(0, 3.7, -6.4), 3.6, 0.7]]
	else:
		c = V.lisse([[Vector3(0.6, 0.6, 15), 0.1, 0.1], [Vector3(1.0, -0.6, 12), 0.35, 0.35], [Vector3(0.4, -1.0, 9), 0.6, 0.6],
			[Vector3(-0.6, 0.7, 6), 0.8, 0.8], [Vector3(-0.8, 1.4, 3), 0.95, 0.95], [Vector3(0, -0.2, 0), 1.05, 1.05],
			[Vector3(0.7, -0.9, -3), 1.05, 1.05], [Vector3(0.4, 0.8, -6), 0.95, 0.95], [Vector3(0, 2.2, -8.4), 0.75, 0.75], [Vector3(0, 2.4, -10), 0.7, 0.7]], 3)
		ailes = [[Vector3(0.6, 0.2, -4.4), 9.5, 0.32], [Vector3(-0.7, 1.4, 2.6), 7.2, 0.4], [Vector3(0.2, -0.6, 8.4), 4.6, 0.3]]
	var tete := Vector3(-0.6, 7.0, -9.3) if pres else Vector3(0, 2.4, -10.8)
	var b := Basis.from_euler(Vector3(-0.3 if pres else -0.05, 0.3 if pres else 0.0, 0))
	v.boule(tete, Vector3(0.95, 0.75, 1.3), b)
	v.boule(tete + b * Vector3(0, -0.1, -1.3), Vector3(0.75, 0.45, 0.95), b)
	for i in 7: # collerette
		var a := PI * (i / 6.0) * 1.15 - 0.23
		var u := b * Vector3(cos(a), sin(a), 0.55).normalized()
		var w := b * Vector3(-sin(a), cos(a), 0)
		var o := tete + b * Vector3(0, 0, 0.7) + u * 0.5
		v.plaque([o - w * 0.35, o - w * 0.55 + u * 1.3, o + u * 1.9, o + w * 0.55 + u * 1.3, o + w * 0.35], u.cross(w) * 0.09)
	for e: Array in ailes:
		for s in [-1.0, 1.0]:
			var o: Vector3 = e[0]
			var u := Vector3(cos(e[2]) * s, sin(e[2]), 0.25).normalized() # vers le bout
			var w := (Vector3.BACK - u * u.dot(Vector3.BACK)).normalized()
			var l: float = e[1]
			v.plaque([o, o + u * l * 0.3 - w * l * 0.13, o + u * l * 0.7 - w * l * 0.12, o + u * l, o + u * l * 0.86 + w * l * 0.2, o + u * l * 0.5 + w * l * 0.28, o + u * l * 0.18 + w * l * 0.14], u.cross(w) * 0.12)
	v.fuseau(c, 9)
	var q: Vector3 = c[0][0]
	for i in 3: # bout de queue en trois lauzes
		var d := Vector3((i - 1) * 0.6, 0.12 * i, 1).normalized()
		v.plaque([q, q + d * 1.4 + Vector3(0.4, 0, 0), q + d * 2.4, q + d * 1.4 - Vector3(0.4, 0, 0)], Vector3(0, 0.1, 0))


## C : le grand toit. Corps et ailes d'une seule pièce ; posé, il fait un abri.
static func _dragon_c(v: V, pres: bool) -> void:
	var y0 := 5.6 if pres else 0.0
	var bord := func(u: float, avant: bool) -> float: # bord avant et arrière de l'aile
		var a := absf(u)
		return -4.6 + 6.2 * pow(a, 1.7) if avant else 6.2 - 4.2 * pow(a, 0.8) + 0.9 * absf(sin(a * PI * 3.0))
	for dessous in [0.0, 1.0]:
		v.nappe(18, 5, func(i: int, j: int) -> Vector3:
			var u := i / 9.0 - 1.0
			var a := absf(u)
			var t := j / 5.0
			var z: float = lerpf(bord.call(u, true), bord.call(u, false), t)
			var ep := (1.5 * pow(1.0 - a, 3.0) + 0.14) * sin(PI * clampf(t, 0.03, 0.97))
			if pres:
				# Un toit : droit de l'arête au sol, le devant relevé en porche.
				var egout := lerpf(2.3, 0.0, smoothstep(0.0, 0.55, t))
				z = lerpf(-4.6 + 1.2 * a * a, 7.0 + 0.8 * absf(sin(a * PI * 3.0)), t)
				return Vector3(8.6 * u, lerpf(y0, egout, pow(a, 0.8)) - 1.4 * t * (1.0 - a) + (ep if dessous == 0.0 else -ep * 0.5), z)
			return Vector3(13.0 * u, 2.6 * sin(a * PI * 0.72) + 0.2 * a + (ep if dessous == 0.0 else -ep * 0.7), z))
	var c: Array
	if pres:
		c = V.lisse([[Vector3(-3.6, 0.3, 14), 0.1, 0.1], [Vector3(-3.0, 0.3, 11.5), 0.25, 0.25], [Vector3(-1.2, 1.6, 8.6), 0.4, 0.4], [Vector3(0, 4.0, 5.6), 0.7, 0.6],
			[Vector3(0, 5.1, 0), 1.2, 0.9], [Vector3(0, 5.2, -4), 1.0, 0.9], [Vector3(0.3, 4.6, -6.6), 0.8, 0.8], [Vector3(1.0, 2.7, -8.4), 0.7, 0.7], [Vector3(1.4, 1.5, -9.4), 0.65, 0.65]])
		for s in [-1.0, 1.0]:
			_patte(v, Vector3(1.3 * s, 4.6, -3.4), Vector3(3.6 * s, 2.6, -3.6), Vector3(4.2 * s, 0, -4.2), 0.5)
		_tete(v, Vector3(1.6, 1.25, -10.3), Basis.from_euler(Vector3(0.05, -0.3, 0)), 1.1)
	else:
		c = V.lisse([[Vector3(0.8, 0.8, 16), 0.08, 0.08], [Vector3(0.3, 0.1, 12.5), 0.2, 0.2], [Vector3(0, -0.2, 8.5), 0.38, 0.38], [Vector3(0, 0, 5), 0.75, 0.6],
			[Vector3(0, 0, 0), 1.6, 1.3], [Vector3(0, 0.1, -4.2), 1.1, 1.0], [Vector3(0, 0.5, -6.2), 0.8, 0.8], [Vector3(0, 0.6, -7.6), 0.7, 0.7]])
		_tete(v, Vector3(0, 0.6, -8.4), Basis.IDENTITY, 1.0)
	v.fuseau(c, 9)
	var q: Vector3 = c[0][0]
	v.plaque([q + Vector3(0, 0, -1.6), q + Vector3(0.95, 0, 0.6), q + Vector3(0, 0, 2.4), q + Vector3(-0.95, 0, 0.6)], Vector3(0, 0.12, 0))
	for i in 5: # faîtage
		v.dressee(Vector3(0, (5.6 - 0.12 * i * i) if pres else (1.0 - 0.15 * i), -3.4 + i * 1.9), 0.4, 1.9, 0.6, 0.3)


# --- Tortue ------------------------------------------------------------------------

static func _tete_tortue(v: V, cou: Array, o: Vector3, b: Basis, r: Vector3) -> void:
	v.fuseau(V.lisse(cou), 9)
	v.boule(o, r, b, 12, 7)
	v.boule(o + b * Vector3(0, -0.12, -0.75) * r, r * Vector3(0.8, 0.72, 0.6), b)
	for s in [-1.0, 1.0]: # paupières lourdes
		v.boule(o + b * (Vector3(0.68 * s, 0.38, -0.35) * r), Vector3(0.36, 0.24, 0.46) * r.x, b, 7, 4)


static func _nageoire(v: V, o: Vector3, bout: Vector3, large: float, leve := 0.0) -> void:
	var d := bout - o
	var w := d.cross(Vector3.UP).normalized() * large
	v.plaque([o - w * 0.55, o + d * 0.45 - w * 0.75, o + d * 0.85 - w * 0.55 + Vector3.UP * leve, bout + Vector3.UP * leve, o + d * 0.8 + w * 0.45 + Vector3.UP * leve, o + d * 0.35 + w * 0.6, o + w * 0.5], Vector3.UP * 0.22)


## A : la barque retournée. Quille au sommet, bordés à clins, un arbre penché.
static func _tortue_a(v: V, pres: bool) -> void:
	var demi := func(t: float) -> float: return 6.0 * maxf(1.0 - pow(absf(t), 2.1), 0.0)
	var haut := func(t: float) -> float: return 3.1 * maxf(1.0 - pow(absf(t), 3.6), 0.0)
	const RANGS := 5
	for s in [-1.0, 1.0]:
		for r in RANGS: # chaque bordé recouvre le suivant
			v.nappe(14, 2, func(i: int, j: int) -> Vector3:
				var t := i / 7.0 - 1.0
				var a := (r + (0.0 if j == 0 else 1.0)) / float(RANGS)
				var saillie := 0.0 if j < 1 else 0.28
				var y: float = -0.5 + (haut.call(t) + 0.5) * (1.0 - pow(a, 2.1))
				if j == 2:
					y -= 0.28
					saillie = 0.0
				return Vector3(s * (float(demi.call(t)) * a + saillie * (1.0 - absf(t))), y, 8.0 * t))
	var quille := []
	for i in 15:
		var t := i / 7.0 - 1.0
		quille.append([Vector3(0, float(haut.call(t)) + 0.12, 8.0 * t), 0.24, 0.34])
	quille.push_front([Vector3(0, -0.3, -8.6), 0.22, 0.3])
	quille.append([Vector3(0, -0.3, 8.8), 0.22, 0.3])
	v.fuseau(quille, 6)
	v.arbre(Vector3(0, 3.0, 0.8), 6.0, Vector3(0.3, 0, 1.9))
	_tete_tortue(v, [[Vector3(0, -0.8, -6.5), 1.1, 0.9], [Vector3(0, -0.1, -9.0), 0.95, 0.85], [Vector3(0, 1.2, -10.6), 0.85, 0.85]],
		Vector3(0, 1.7, -11.3), Basis.from_euler(Vector3(-0.08, 0.25 if pres else 0.0, 0)), Vector3(1.25, 1.1, 1.45))
	_nageoire(v, Vector3(-4.2, 0.0, -4.4), Vector3(-10.2, 0.12, -3.2 if pres else -1.4), 1.6)
	_nageoire(v, Vector3(4.2, 0.0, -4.4), Vector3(9.6, 0.0, -1.0), 1.6, 0.0 if pres else 0.5)
	_nageoire(v, Vector3(-3.0, -0.1, 6.0), Vector3(-5.2, -0.1, 9.0), 1.0)
	_nageoire(v, Vector3(3.0, -0.1, 6.0), Vector3(5.2, -0.1, 9.0), 1.0)


## B : l'anse. Une carapace en croissant, ouverte à l'arrière sur un bassin calme.
static func _tortue_b(v: V, pres: bool) -> void:
	# Bourrelet : une bosse devant, une derrière, l'eau entre dans le milieu.
	const N := 28
	var crete := func(a: float) -> float: # 0 : l'avant ; PI / 2 : la droite, ouverte à gauche
		var bosse := 0.5 + 0.5 * cos(2.0 * a)
		return lerpf(-0.9 if sin(a) < 0.0 else 1.2, 3.3 if cos(a) > 0.0 else 2.7, smoothstep(0.12, 0.85, bosse))
	v.nappe(N, 6, func(i: int, j: int) -> Vector3:
		var a := TAU * i / N
		var h: float = crete.call(a)
		var prof: Array = [[1.14, -0.7], [1.07, 0.35], [0.93, 0.85], [0.78, 1.0], [0.62, 0.72], [0.47, 0.15], [0.38, -0.6]][j]
		var y: float = prof[1] * h if prof[1] > 0.0 and h > 0.0 else minf(prof[1], h)
		return Vector3(sin(a) * 6.0 * prof[0], y, -cos(a) * 8.0 * prof[0]))
	for a: float in [-0.35, 0.35, PI - 0.4, PI + 0.4]:
		v.boule(Vector3(sin(a) * 4.4, float(crete.call(a)) - 0.12, -cos(a) * 6.0), Vector3(1.35, 0.4, 1.35), Basis(Vector3.UP, -a), 7, 4)
	v.arbre(Vector3(0.4, 2.3, 6.3), 4.8, Vector3(0.0, 0, -1.6))
	_tete_tortue(v, [[Vector3(0, -0.6, -6.5), 1.3, 0.9], [Vector3(0, -0.1, -9.2), 1.15, 0.8], [Vector3(0, 0.5, -10.4), 1.1, 0.8]],
		Vector3(0, 0.85, -11.2), Basis.from_euler(Vector3(0.02, 0.2 if pres else 0.0, 0)), Vector3(1.6, 0.95, 1.6))
	_nageoire(v, Vector3(-5.0, -0.05, -3.4), Vector3(-10.4, 0.1, -1.6), 1.9)
	_nageoire(v, Vector3(5.0, -0.05, -3.4), Vector3(10.4, 0.0, -0.2), 1.9)


## C : la famille d'îlots. Une mère basse et large comme un galet, trois petits
## qui suivent, chacun avec son arbuste.
static func _tortue_c(v: V, pres: bool) -> void:
	_galet(v, Vector3.ZERO, 1.0)
	v.arbre(Vector3(-0.8, 2.3, 0.8), 3.4, Vector3(0, 0, 0.7))
	var places := [[Vector3(1.0, 0, 12.6), 0.44], [Vector3(-0.6, 0, 18.4), 0.34], [Vector3(0.8, 0, 23.0), 0.26]]
	if pres:
		places = [[Vector3(-7.8, 0, 7.4), 0.44], [Vector3(-3.0, 0, 12.2), 0.34], [Vector3(-9.0, 0, 13.2), 0.26]]
	for p: Array in places:
		_galet(v, p[0], p[1])
		v.arbre(p[0] + Vector3(0, 2.4 * p[1], 1.0 * p[1]), 5.6 * p[1], Vector3(0, 0, 1.0 * p[1]))


static func _galet(v: V, o: Vector3, t: float) -> void:
	v.boule(o + Vector3(0, -0.3, 0) * t, Vector3(6.0, 2.7, 7.6) * t, Basis.IDENTITY, 14 if t > 0.9 else 9, 8 if t > 0.9 else 5)
	if t > 0.9: # grandes écailles rondes
		for i in 5:
			var z := -4.6 + i * 2.3
			v.boule(o + Vector3(0, 2.35 * sqrt(1.0 - z * z / 60.0) - 0.42, z), Vector3(1.5, 0.5, 1.05), Basis(Vector3.RIGHT, z * 0.07), 7, 4)
	_tete_tortue(v, [[o + Vector3(0, -0.5, -6.4) * t, 1.0 * t, 0.9 * t], [o + Vector3(0, 0.6, -8.4) * t, 0.85 * t, 0.85 * t], [o + Vector3(0, 2.0, -9.4) * t, 0.8 * t, 0.8 * t]],
		o + Vector3(0, 2.6, -10.0) * t, Basis.from_euler(Vector3(-0.05, 0.0, 0)), Vector3(1.25, 1.1, 1.4) * t * (1.0 if t > 0.9 else 1.35))
	_nageoire(v, o + Vector3(-4.6, 0.02, -3.8) * t, o + Vector3(-9.6, 0.1, -1.8) * t, 1.6 * t)
	_nageoire(v, o + Vector3(4.6, 0.02, -3.8) * t, o + Vector3(9.6, 0.1, -1.8) * t, 1.6 * t)


# --- Géant -------------------------------------------------------------------------

## Deux mains jointes en coupe autour de `o`.
static func _mains(v: V, o: Vector3, t := 1.0) -> void:
	for s in [-1.0, 1.0]:
		v.boule(o + Vector3(0.55 * s, 0, 0) * t, Vector3(0.72, 0.28, 0.85) * t, Basis(Vector3.BACK, 0.5 * s), 8, 4)
		for i in 4:
			var p := o + Vector3((0.35 + 0.28 * i) * s, 0.05 + 0.13 * i, -0.75 + 0.1 * i) * t
			v.fuseau([[p, 0.15 * t, 0.15 * t], [p + Vector3(0.05 * s, 0.3, -0.3) * t, 0.13 * t, 0.13 * t], [p + Vector3(0, 0.62, -0.34) * t, 0.08 * t, 0.08 * t]], 5)


static func _jambe(v: V, h: Vector3, g: Vector3, p: Vector3, r: float) -> void:
	v.fuseau(V.lisse([[h, r * 1.3, r * 1.3], [g, r * 0.8, r * 0.8], [p + Vector3.UP * 0.8, r * 1.05, r * 1.05], [p, r * 1.5, r * 1.6]]), 8)


## Franges de mousse pendues : cônes tournés vers le bas.
static func _frange(v: V, o: Vector3, l: float, r: float) -> void:
	v.fuseau([[o, r, r], [o + Vector3.DOWN * l * 0.7, r * 0.95, r * 0.95], [o + Vector3.DOWN * l, r * 0.45, r * 0.45]], 6)


## A : le voûté. Jambes en échasses, petit torse penché, longs bras.
static func _geant_a(v: V, pres: bool) -> void:
	var h := 6.2 if pres else 8.6 # hanches ; près, il plie les genoux
	var av := -0.4 if pres else 0.0
	_jambe(v, Vector3(-0.8, h, 0.4), Vector3(-1.5, h * 0.55, -1.6 if pres else -0.7), Vector3(-1.3, 0, 0.2 if pres else -2.0), 0.55)
	_jambe(v, Vector3(0.8, h, 0.4), Vector3(1.5, h * 0.52, -1.4 if pres else 0.1), Vector3(1.3, 0, 0.8 if pres else 2.0), 0.55)
	v.fuseau(V.lisse([[Vector3(0, h - 1.0, 0.8), 1.3, 1.1], [Vector3(0, h + 0.4, 0.9), 1.9, 1.7], [Vector3(0, h + 2.0, 0.1 + av), 2.7, 2.0], [Vector3(0, h + 2.3, -1.7 + av), 2.1, 1.6]]), 10)
	# La tête : une bosse de mousse, à peine sortie des épaules.
	v.boule(Vector3(0, h + 1.35, -2.75 + av), Vector3(1.65, 1.15, 1.5), Basis(Vector3.RIGHT, 0.35), 9, 6)
	for i in 9: # échine hirsute
		var a := i * 0.31 - 0.35
		_frange(v, Vector3(0.9 * sin(i * 2.6), h + 1.5 + 2.1 * cos(a), -0.3 + av + 2.3 * sin(a)) , 1.5, 0.55)
	v.arbre(Vector3(0.3, h + 3.7, 0.4 + av), 1.8, Vector3(0, 0, 0.5))
	for s in [-1.0, 1.0]: # culotte de mousse
		v.boule(Vector3(0.95 * s, h - 0.7, 0.4), Vector3(1.05, 1.7, 1.15), Basis.IDENTITY, 8, 5)
	var m := Vector3(0, 1.7, -5.6) if pres else Vector3(0, h - 3.4, -4.4)
	for s in [-1.0, 1.0]:
		v.fuseau(V.lisse([[Vector3(2.1 * s, h + 1.9, -0.9 + av), 1.0, 1.0], [Vector3(2.9 * s, (h + m.y) * 0.5 + 0.2, -1.6 + av), 0.65, 0.65], [m + Vector3(0.8 * s, 0, 0.6), 0.42, 0.42]]), 7)
		for i in 3:
			_frange(v, Vector3((1.9 + 0.25 * i) * s, h + 1.6 - 0.9 * i, -1.0 - 0.15 * i + av), 1.5 - 0.2 * i, 0.32)
	for i in 6:
		_frange(v, Vector3(-1.5 + 0.6 * i, h + 0.8, 0.9 - absf(i - 2.5) * 0.15), 1.7 - absf(i - 2.5) * 0.25, 0.36)
	_mains(v, m)


## B : le saule qui marche. Une large cape de mousse en rideaux, deux jambes, deux
## mains qui sortent.
static func _geant_b(v: V, pres: bool) -> void:
	var y := 8.4 if pres else 10.2
	v.boule(Vector3(0, y, 0), Vector3(3.6, 1.7, 3.4), Basis(Vector3.RIGHT, 0.12), 12, 6)
	v.boule(Vector3(1.0, y + 0.9, 1.0), Vector3(2.2, 1.2, 2.0), Basis.IDENTITY, 9, 5)
	v.boule(Vector3(-0.9, y + 0.7, -1.2), Vector3(2.0, 1.0, 1.7), Basis.IDENTITY, 9, 5)
	v.fuseau(V.lisse([[Vector3(0, y - 3.2, 0.3), 1.5, 1.3], [Vector3(0, y - 1.4, 0.2), 1.1, 1.0], [Vector3(0, y, 0), 1.5, 1.4]]), 8)
	for i in 30: # rameaux de saule : ils s'écartent, puis tombent
		var a := TAU * i / 30.0 # 0 : l'avant, laissé ouvert
		var ouvert := absf(wrapf(a, -PI, PI))
		var l := lerpf(1.5, y - 2.6, smoothstep(0.25, 1.1, ouvert)) * (0.78 + 0.22 * sin(i * 2.4))
		var u := Vector3(sin(a), 0, -cos(a))
		var ecart := 1.0 + 0.12 * sin(i * 4.1)
		v.fuseau([[u * 2.6 + Vector3.UP * (y + 0.6), 0.5, 0.5], [u * 4.3 * ecart + Vector3.UP * (y - 0.3), 0.46, 0.46],
			[u * 5.0 * ecart + Vector3.UP * (y - 0.3 - l * 0.55), 0.36, 0.36], [u * 5.0 * ecart + Vector3.UP * (y - 0.3 - l), 0.12, 0.12]], 5)
	_jambe(v, Vector3(-0.8, y - 2.4, 0.3), Vector3(-1.2, y * 0.42, -0.7), Vector3(-1.2, 0, 0.1 if pres else -1.8), 0.72)
	_jambe(v, Vector3(0.8, y - 2.4, 0.3), Vector3(1.2, y * 0.42, 0.2), Vector3(1.2, 0, 0.6 if pres else 1.8), 0.72)
	var m := Vector3(0, 1.8, -7.4) if pres else Vector3(0, 6.0, -6.8)
	for s in [-1.0, 1.0]:
		v.fuseau(V.lisse([[Vector3(1.6 * s, y - 0.6, -1.8), 0.7, 0.7], [Vector3(2.0 * s, (y + m.y) * 0.47, -4.8), 0.52, 0.52], [m + Vector3(0.8 * s, 0, 0.6), 0.45, 0.45]]), 7)
	_mains(v, m, 1.1)


## C : l'arche. Il marche sur ses jambes et ses très longs bras ; la tête pend
## dessous, et l'on passe sous son dos.
static func _geant_c(v: V, pres: bool) -> void:
	var b := -1.6 if pres else 0.0 # il s'abaisse vers l'avant
	v.fuseau(V.lisse([[Vector3(0, 7.2, 5.4), 0.9, 0.8], [Vector3(0, 9.2, 4.2), 1.5, 1.3], [Vector3(0, 11.0 + b * 0.3, 0.8), 1.7, 1.2], [Vector3(0, 10.6 + b, -2.8), 2.3, 1.5], [Vector3(0, 9.0 + b, -4.8), 1.5, 1.2]]), 10)
	v.fuseau(V.lisse([[Vector3(0, 9.4 + b, -4.4), 0.9, 0.9], [Vector3(0, 7.9 + b, -5.6), 0.7, 0.7], [Vector3(0, 6.6 + b, -5.6), 1.15, 1.1], [Vector3(0, 5.4 + b, -5.5), 0.8, 0.75], [Vector3(0, 4.9 + b, -5.5), 0.3, 0.3]]), 9)
	for s in [-1.0, 1.0]:
		var pas: float = s * (0.3 if pres else 1.3)
		_jambe(v, Vector3(1.0 * s, 8.4, 4.4), Vector3(1.9 * s, 4.8, 3.6 + pas * 0.5), Vector3(1.7 * s, 0, 5.2 + pas), 0.65)
		if pres and s < 0.0: # main ouverte, posée devant nous
			v.fuseau(V.lisse([[Vector3(-1.9, 8.8, -3.2), 0.95, 0.95], [Vector3(-3.0, 4.6, -4.6), 0.6, 0.6], [Vector3(-2.4, 0.9, -7.4), 0.5, 0.5]]), 8)
			_mains(v, Vector3(-2.3, 0.5, -8.3), 1.25)
		else:
			_jambe(v, Vector3(1.9 * s, 10.4 + b, -3.2), Vector3(2.9 * s, 5.2, -3.4 - pas * 0.5), Vector3(2.3 * s, 0, -5.4 - pas), 0.7)
	for i in 7: # rideau de mousse sous l'arche
		_frange(v, Vector3(1.3 if i % 2 == 0 else -1.3, 9.6 + b * 0.5 - absf(i - 3) * 0.12, 3.6 - i * 1.0), 2.4 - absf(i - 3) * 0.35, 0.5)
