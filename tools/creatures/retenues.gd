extends RefCounted
## Les trois silhouettes retenues (docs/plan_creatures.md §6.1), à la taille du
## plan et dans ses budgets (§6.2). Volumes d'essai : rien n'est branché.
## Poses : dragon "dort", "pose", "vol" ; tortue "dort", "route" ; géant
## "marche", "accueille". Distances : "pres", "mi", "loin" (une silhouette).

const V := preload("res://tools/creatures/volumes.gd")
const Formes := preload("res://tools/creatures/formes.gd")
const QUALITES: Array[String] = ["basse", "moyenne", "haute"]
const POSES := {"dragon": ["dort", "pose", "vol"], "tortue": ["dort", "route"], "geant": ["marche", "accueille"]}
## Triangles au plus, par distance puis par qualité.
const BUDGETS := {
	"dragon": {"pres": [3500, 6000, 9000], "mi": [900, 1200, 1800], "loin": [160, 160, 160]},
	"tortue": {"pres": [2200, 3500, 5000], "mi": [900, 1200, 1800], "loin": [160, 160, 160]},
	"geant": {"pres": [2500, 4000, 6000], "mi": [900, 1200, 1800], "loin": [160, 160, 160]},
}
const FINESSES := {
	"dragon": {"pres": [1.0, 1.6, 2.0], "mi": [0.5, 0.6, 0.69]},
	"tortue": {"pres": [0.8, 1.1, 1.35], "mi": [0.5, 0.6, 0.69]},
	"geant": {"pres": [1.0, 1.4, 1.8], "mi": [0.4, 0.5, 0.6]},
}
## Les petits de la tortue : [en route, au repos, taille].
const PETITS := [
	[Vector3(1.0, 0, 12.6), Vector3(-9.4, 0, 5.4), 0.44],
	[Vector3(-0.6, 0, 18.4), Vector3(-4.6, 0, 11.4), 0.34],
	[Vector3(0.8, 0, 23.0), Vector3(-10.4, 0, 11.6), 0.26],
]


## `sol` : hauteur du sol sous un point du repère de la créature (dragon endormi).
static func fait(qui: String, pose: String, distance := "pres", qualite := 1, sol := Callable()) -> V:
	var v := V.new()
	if distance == "loin":
		_au_loin(v, qui, pose, sol)
		return v
	v.fin = FINESSES[qui][distance][qualite]
	match qui:
		"dragon":
			if pose == "dort":
				_dragon_dort(v, sol)
			else:
				Formes._dragon_a(v, pose == "pose")
				if distance == "pres":
					if pose == "pose":
						yeux(v, Vector3(-0.7, 7.1, -7.7), Basis.from_euler(Vector3(-0.35, 0.35, 0)), 1.1, true)
					else:
						yeux(v, Vector3(0, 1.8, -9.9), Basis.from_euler(Vector3(-0.12, 0, 0)), 1.1, true)
				_a_la_taille(v, func(p: Vector3) -> Vector3:
					if pose == "vol" and absf(p.x) > 1.7: # 26 d'envergure
						p.x = signf(p.x) * (1.7 + (absf(p.x) - 1.7) * 1.02)
					return p * 0.925)
		"tortue":
			_tortue(v, pose == "dort", distance == "mi")
		"geant":
			Formes._geant_a(v, pose == "accueille")
			var h := 6.2 if pose == "accueille" else 8.6 # hanches à 9, tête à 12
			_a_la_taille(v, func(p: Vector3) -> Vector3:
				p.y = p.y * 1.047 if p.y < h else h * 1.047 + (p.y - h) * 0.8
				return p)
	return v


static func _a_la_taille(v: V, f: Callable) -> void:
	for i in v.points.size():
		v.points[i] = f.call(v.points[i])


## L'éperon endormi, couché comme un chat : le corps en anneau, le museau posé sur
## la queue vers l'avant (-Z). Les ailes couchées derrière font les dalles d'un
## rocher : de dos ou de loin, on ne voit qu'elles.
static func _dragon_dort(v: V, sol: Callable) -> void:
	var c := anneaux(sol)
	v.fuseau(c, 9)
	var y := func(p: Vector3) -> float: return sol.call(p.x, p.z) if sol.is_valid() else 0.0
	for i in 8:
		var k := i / 7.0
		var u := _vers(lerpf(3.75, 0.35, k)) # de l'épaule à la hanche
		var w := u.cross(Vector3.UP)
		var o := u * 0.7 + _vers(2.0) * 0.6 # l'arête du toit, au-dessus du creux
		o.y = y.call(o) + 3.7 - 1.3 * absf(k - 0.35) - (0.35 if i % 2 == 1 else 0.0)
		var b := u * (5.7 - 0.6 * absf(k - 0.45) + (0.4 if i % 2 == 1 else 0.0))
		b.y = y.call(b) + 0.1
		var m := u * 4.1
		m.y = y.call(m) + 2.75 - (0.25 if i % 2 == 1 else 0.0)
		v.plaque([o - w * 0.5, o + w * 0.6 + Vector3.UP * 0.15, m + w * 1.35, b + w * 0.8, b - w * 0.9, m - w * 1.3], (u * 0.5 + Vector3.UP).normalized() * 0.15)
	for i in range(7, c.size() - 7, 2): # l'échine
		var t := ((c[i + 1][0] as Vector3) - (c[i - 1][0] as Vector3)).normalized()
		t.y = 0
		var k := sin(PI * float(i - 6) / (c.size() - 13))
		v.dressee(c[i][0] + Vector3.UP * float(c[i][2]) * 0.8, 0.3 + 0.7 * k, 1.2, 0.5, 0.17, t.normalized())
	var cou: Vector3 = c[-1][0]
	var avant := (cou - (c[-3][0] as Vector3))
	avant.y = 0
	avant = avant.normalized()
	var tete := cou + avant * 0.8
	var bt := Basis.looking_at((avant + Vector3.DOWN * 0.12).normalized())
	Formes._tete(v, tete, bt, 1.1)
	yeux(v, tete, bt, 1.1, false)
	for a: float in [4.6, 1.0]: # une patte devant, une derrière, ramenées
		var p := _vers(a) * 3.9
		p.y = y.call(p) + 0.3
		v.boule(p, Vector3(1.1, 0.5, 0.7), Basis(Vector3.UP, -a), 8, 4)
	var q: Vector3 = c[0][0]
	var d := (q - (c[2][0] as Vector3)).normalized()
	var g := d.cross(Vector3.UP).normalized()
	v.plaque([q - d * 1.2, q + g * 0.9, q + d * 1.6 + g * 0.4, q + d * 1.8 - g * 0.4, q - g * 0.9], Vector3.UP * 0.13)


## Yeux : paupière close (un pli sombre), ou œil sombre cerclé d'or.
static func yeux(v: V, o: Vector3, b: Basis, t: float, ouverts: bool) -> void:
	for s in [-1.0, 1.0]:
		var p := o + b * Vector3(0.76 * s, 0.2, -0.62) * t
		var cote := (b * Vector3(1.0 * s, 0.25, -0.45)).normalized()
		if ouverts:
			var be := Basis.looking_at(-cote)
			v.teinte = Color("e0a637")
			v.boule(p, Vector3(0.27, 0.29, 0.1) * t, be, 10, 5)
			v.teinte = Color("1d1a18")
			v.boule(p + cote * 0.05 * t, Vector3(0.21, 0.23, 0.09) * t, be, 9, 5)
			v.teinte = Color("fff6df")
			v.boule(p + cote * 0.12 * t + b * Vector3(0, 0.09, -0.06) * t, Vector3(0.05, 0.05, 0.04) * t, be, 6, 4)
		else:
			v.teinte = Color("1d1a18")
			var l := b * Vector3(-0.12 * s, 0, 0.3) * t
			v.fuseau([[p - l, 0.03, 0.03], [p + Vector3.DOWN * 0.1 * t + cote * 0.03, 0.055, 0.055], [p + l, 0.03, 0.03]], 5)
		v.teinte = Color(0, 0, 0, 0)


static func _vers(a: float) -> Vector3:
	return Vector3(sin(a), 0, -cos(a)).rotated(Vector3.UP, -0.75)


## Milieu et rayons du corps endormi, du bout de la queue à la tête. Chaque anneau
## repose sur le sol qu'il a sous lui, et la tête sur la queue.
static func anneaux(sol: Callable) -> Array:
	var p := []
	for l: Array in [[-1.75, 5.7, 0.14], [-1.35, 5.45, 0.32], [-0.9, 5.0, 0.5], [-0.4, 4.35, 0.75], [0.1, 3.7, 1.1],
			[0.75, 3.25, 1.5], [1.5, 3.1, 1.65], [2.3, 3.1, 1.65], [3.05, 3.2, 1.6], [3.75, 3.35, 1.4],
			[4.3, 3.5, 1.05], [4.75, 3.75, 0.8, 0.25], [5.15, 4.1, 0.68, 0.7]]:
		var o := _vers(l[0]) * float(l[1])
		o.y = (sol.call(o.x, o.z) if sol.is_valid() else 0.0) + float(l[2]) * 0.75 + (float(l[3]) if l.size() > 3 else 0.0)
		p.append([o, l[2], float(l[2]) * 0.95])
	return V.lisse(p, 2)


static func _tortue(v: V, dort: bool, mi: bool) -> void:
	var fin := v.fin
	_ilot(v, Vector3.ZERO, 1.0, dort, mi)
	v.arbre(Vector3(-0.8, 2.3, 0.8), 3.4, Vector3(0, 0, 0.7))
	v.fin = fin * (0.62 if not mi else 0.8)
	for p: Array in PETITS:
		var t: float = p[2]
		var o: Vector3 = p[1] if dort else p[0]
		_ilot(v, o, t, dort, mi)
		var haut := o + Vector3(0, 2.4, 1.0) * t
		v.fuseau([[haut - Vector3.UP * 0.3 * t, 0.4 * t, 0.4 * t], [haut + Vector3(0, 3.6, 1.0) * t, 0.2 * t, 0.2 * t]], 6)
		v.boule(haut + Vector3(0, 4.0, 1.1) * t, Vector3(2.0, 1.4, 1.9) * t, Basis.IDENTITY, 9, 5)


## Un galet : dormante, il ne reste que le dos, et le bout du nez au ras de l'eau.
static func _ilot(v: V, o: Vector3, t: float, dort: bool, mi: bool) -> void:
	var mere := t > 0.9
	v.boule(o + Vector3(0, -0.3, 0) * t, Vector3(6.0, 2.7, 7.6) * t, Basis.IDENTITY, 14, 8)
	if mere and not mi:
		for i in 5:
			var z := -4.6 + i * 2.3
			v.boule(o + Vector3(0, 2.35 * sqrt(1.0 - z * z / 60.0) - 0.42, z), Vector3(1.5, 0.5, 1.05), Basis(Vector3.RIGHT, z * 0.07), 7, 4)
	if dort:
		if mere:
			v.boule(o + Vector3(0.6, -0.25, -8.4), Vector3(1.2, 0.75, 1.3), Basis.IDENTITY, 9, 5)
		return
	var g := t * (1.0 if mere else 1.35) # les petits ont la tête plus grosse
	v.fuseau(V.lisse([[o + Vector3(0, -0.5, -6.4) * t, 1.0 * t, 0.9 * t], [o + Vector3(0, 0.6, -8.4) * t, 0.85 * t, 0.85 * t], [o + Vector3(0, 2.0, -9.4) * t, 0.8 * t, 0.8 * t]], 3 if mere else 1), 9)
	var tete := o + Vector3(0, 2.6, -10.0) * t
	v.boule(tete, Vector3(1.25, 1.1, 1.4) * g, Basis.IDENTITY, 11, 7)
	if mere:
		v.boule(tete + Vector3(0, -0.13, -1.05) * g, Vector3(1.0, 0.8, 0.84) * g)
		if not mi:
			for s in [-1.0, 1.0]: # paupières lourdes
				v.boule(tete + Vector3(0.85 * s, 0.42, -0.49), Vector3(0.45, 0.3, 0.57), Basis.IDENTITY, 7, 4)
	for s in [-1.0, 1.0]:
		Formes._nageoire(v, o + Vector3(4.6 * s, 0.02, -3.8) * t, o + Vector3(9.6 * s, 0.1, -1.8) * t, 1.6 * t)


## Silhouettes au loin : 160 triangles au plus, les mêmes masses.
static func _au_loin(v: V, qui: String, pose: String, sol: Callable) -> void:
	v.fin = 1.0
	match qui + " " + pose:
		"dragon dort":
			var c := anneaux(sol)
			var moins := []
			for i in range(0, c.size(), 3):
				moins.append(c[i])
			v.fuseau(moins, 5)
			for i in 4:
				var u := _vers(3.6 - i * 0.95)
				var w := u.cross(Vector3.UP)
				v.quad(u * 3.1 - w + Vector3.UP * (3.0 - i * 0.3), u * 3.1 + w * 1.1 + Vector3.UP * (2.9 - i * 0.3), u * 5.8 + w, u * 5.8 - w)
		"dragon vol", "dragon pose":
			var haut := 5.2 if pose == "pose" else 0.0
			v.fuseau([[Vector3(0, haut * 0.1, 14.5), 0.2, 0.2], [Vector3(0, haut * 0.2, 7), 0.75, 0.7], [Vector3(0, haut * 0.5, 0.6), 1.6, 1.5],
				[Vector3(0, haut * 0.7, -3.4), 1.1, 1.1], [Vector3(0, haut * 1.2 + 1.5, -8), 0.6, 0.6], [Vector3(0, haut * 1.3 + 1.6, -9.6), 1.0, 0.9], [Vector3(0, haut * 1.25 + 1.4, -11.5), 0.5, 0.4]], 6)
			for s in [-1.0, 1.0]:
				if pose == "vol":
					v.quad(Vector3(1.2 * s, 0.9, -2.0), Vector3(6.6 * s, 3.1, -3.4), Vector3(7 * s, 2.5, 3.2), Vector3(1.2 * s, 0.5, 3.4))
					v.quad(Vector3(6.6 * s, 3.1, -3.4), Vector3(13.4 * s, 3.1, -0.6), Vector3(12.4 * s, 2.9, 2.1), Vector3(7 * s, 2.5, 3.2))
				else:
					v.quad(Vector3(1.4 * s, 3.8, -2.2), Vector3(2.4 * s, 5.2, 1.8), Vector3(2 * s, 2.5, 8), Vector3(2 * s, 2, 1))
					for z: float in [-2.2, 3.4]:
						v.fuseau([[Vector3(1.2 * s, 2.4, z), 0.7, 0.7], [Vector3(1.6 * s, 0, z), 0.45, 0.45]], 3)
			if pose == "vol":
				_a_la_taille(v, func(p: Vector3) -> Vector3: return Vector3(p.x, p.y * 0.925, p.z * 0.98))
			else:
				_a_la_taille(v, func(p: Vector3) -> Vector3: return p * 0.95)
		"tortue dort", "tortue route":
			var dort := pose == "dort"
			for i in 4:
				var t: float = 1.0 if i == 0 else PETITS[i - 1][2]
				var o: Vector3 = Vector3.ZERO if i == 0 else PETITS[i - 1][1 if dort else 0]
				var n := 7 if i == 0 else 5
				var avant := Vector3.ZERO
				for j in n + 1: # un dôme, sans dessous
					var a := TAU * j / n
					var p := o + Vector3(cos(a) * 6.0, 0, sin(a) * 7.6) * t
					if j > 0:
						v.quad(avant, o + (avant - o) * 0.6 + Vector3.UP * 1.9 * t, o + (p - o) * 0.6 + Vector3.UP * 1.9 * t, p)
						v.tri(o + (avant - o) * 0.6 + Vector3.UP * 1.9 * t, o + Vector3.UP * 2.5 * t, o + (p - o) * 0.6 + Vector3.UP * 1.9 * t)
					avant = p
				if not dort:
					var q := o + Vector3(0, 0, -9.8) * t
					v.fuseau([[q + Vector3(0, -0.4, 1.6) * t, 0.9 * t, 0.9 * t], [q + Vector3(0, 2.4, 0) * t, 1.4 * t, 1.3 * t]], 4)
				var b := o + Vector3(0, 2.3, 1.2) * t
				var h := 3.0 * t if i == 0 else 5.0 * t
				for s in [-1.0, 1.0]: # l'arbuste : deux ailettes croisées
					v.quad(b, b + Vector3(0.9 * s, 0.7, 0.0) * h * 0.5, b + Vector3.UP * h, b + Vector3(0, 0.7, 0.9 * s) * h * 0.5)
		_:
			var pres := pose == "accueille"
			var h := 6.5 if pres else 9.0
			v.fuseau([[Vector3(0, h - 1.0, 0.8), 1.3, 1.1], [Vector3(0, h + 1.6, 0.2), 2.7, 1.9], [Vector3(0, h + 1.7, -1.9), 2.1, 1.5], [Vector3(0, h + 0.9, -4.0), 0.9, 0.7]], 6)
			var m := Vector3(0, 1.8, -5.6) if pres else Vector3(0, h - 3.6, -4.4)
			for s in [-1.0, 1.0]:
				var z: float = (0.4 if pres else 2.0) * s
				v.fuseau([[Vector3(0.8 * s, h, 0.4), 0.9, 0.9], [Vector3(1.5 * s, h * 0.55, z * 0.4 - (1.2 if pres else 0.3)), 0.5, 0.5], [Vector3(1.3 * s, 0, z), 0.85, 0.9]], 4)
				v.fuseau([[Vector3(2.1 * s, h + 1.5, -0.9), 1.0, 1.0], [Vector3(2.9 * s, (h + m.y) * 0.5, -1.8), 0.7, 0.7], [m + Vector3(0.5 * s, 0, 0), 0.6, 0.5]], 4)
