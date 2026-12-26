class_name ArbreMesh
extends RefCounted
## Fabrique d'arbres entiers : tiges, boules et cônes fondus en un seul
## maillage (une surface, un appel de dessin par sorte et par région). Une
## allure s'en sert dans maillage_arbre() ou fournit ses propres maillages, avec
## les mêmes données : COLOR (a = 1 feuillage, 0 bois), UV (x souplesse au vent,
## y hauteur dans la couronne). Pied en y = 0 (le tronc descend un peu dessous,
## pour les pentes), tronc de 5 blocs, couronne de rayon 2,5.

enum Essence { ROND, ELANCE, CONIFERE, SAULE, PARASOL }

const PIED := -0.9 # bas du tronc, sous le sol montré

const TABLEAUX := &"tableaux"

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var rng := RandomNumberGenerator.new()
## Boules déjà prévues [centre, rayons] : les triangles cachés dedans sautent.
var _boules: Array = []


func _init(graine: int = 1) -> void:
	rng.seed = graine


func maillage() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.set_meta(TABLEAUX, a)
	return m


## Les tableaux de `m`, gardés à sa fabrication : les redemander à la carte graphique
## ferait attendre une image.
static func tableaux(m: ArrayMesh) -> Array:
	return m.get_meta(TABLEAUX) if m.has_meta(TABLEAUX) else m.surface_get_arrays(0)


func _sommet(p: Vector3, n: Vector3, c: Color, u: Vector2) -> void:
	pos.append(p)
	nrm.append(n)
	col.append(c)
	uv.append(u)


## Tige ronde le long de `points`, de rayons `rayons`, à `cotes` pans.
func tige(points: Array[Vector3], rayons: Array[float], cotes: int, couleur: Color) -> void:
	var c := couleur.srgb_to_linear()
	c.a = 0.0
	var anneaux: Array = []
	for i in points.size():
		var axe := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var cote := axe.cross(Vector3.FORWARD if absf(axe.z) < 0.9 else Vector3.RIGHT).normalized()
		var autre := axe.cross(cote).normalized()
		var ring: Array[Vector3] = []
		for k in cotes:
			var t := TAU * k / cotes
			ring.append(cote * cos(t) + autre * sin(t))
		anneaux.append(ring)
	for i in points.size() - 1:
		for k in cotes:
			var l := (k + 1) % cotes
			var a: Vector3 = anneaux[i][k]
			var b: Vector3 = anneaux[i][l]
			var d: Vector3 = anneaux[i + 1][k]
			var e: Vector3 = anneaux[i + 1][l]
			var pa := points[i] + a * rayons[i]
			var pb := points[i] + b * rayons[i]
			var pd := points[i + 1] + d * rayons[i + 1]
			var pe := points[i + 1] + e * rayons[i + 1]
			for v: Array in [[pa, a], [pe, e], [pb, b], [pa, a], [pd, d], [pe, e]]:
				_sommet(v[0], v[1], c, Vector2.ZERO)


## Annonce une boule de feuillage (dessinée par feuillage()).
func boule(centre: Vector3, rayons: Vector3) -> void:
	_boules.append([centre, rayons])


## Dessine les boules annoncées : `niveau` 0 (20 faces), 1 (80) ou 2 (320),
## bosselées de `bosse`, normales tirées de `rond` (0 à 1) vers celles de la
## couronne entière (volume plus doux).
func feuillage(niveau: int, couleur: Color, bosse: float, rond: float, souple := 1.0) -> void:
	var c := couleur.srgb_to_linear()
	c.a = 1.0
	var bas := INF
	var haut := -INF
	var coeur := Vector3.ZERO
	for b: Array in _boules:
		bas = minf(bas, b[0].y - b[1].y)
		haut = maxf(haut, b[0].y + b[1].y)
		coeur += b[0]
	coeur /= maxi(_boules.size(), 1)
	coeur.y = lerpf(bas, haut, 0.35)
	var ico: Array = PropMeshes._icosphere(niveau)
	var verts: Array[Vector3] = ico[0]
	var faces: Array = ico[1]
	for i in _boules.size():
		var o: Vector3 = _boules[i][0]
		var r: Vector3 = _boules[i][1]
		var tourne := Basis(Vector3(rng.randf() - 0.5, 1.0, rng.randf() - 0.5).normalized(), rng.randf() * TAU)
		var ps := PackedVector3Array()
		var ns := PackedVector3Array()
		var ton := 1.0 + (rng.randf() - 0.5) * 0.14
		for v in verts:
			var d := tourne * v.normalized()
			var p := o + d * r * (1.0 + (rng.randf() - 0.5) * 2.0 * bosse)
			ps.append(p)
			var n := (d / r).normalized()
			ns.append(n.lerp((p - coeur).normalized(), rond).normalized())
		for f: Variant in faces:
			var ia: int = f[0]
			var ib: int = f[1]
			var ic: int = f[2]
			if _cache(ps[ia], ps[ib], ps[ic], i):
				continue
			# Sens des aiguilles d'une montre vu de dehors.
			if (ps[ic] - ps[ia]).cross(ps[ib] - ps[ia]).dot(ps[ia] - o) < 0.0:
				var t := ib
				ib = ic
				ic = t
			for k: int in [ia, ib, ic]:
				var h := clampf((ps[k].y - bas) / (haut - bas), 0.0, 1.0)
				_sommet(ps[k], ns[k], Color(c.r * ton, c.g * ton, c.b * ton, 1.0), Vector2(souple * lerpf(0.4, 1.0, h), h))
	_boules.clear()


func _cache(a: Vector3, b: Vector3, c: Vector3, sauf: int) -> bool:
	for j in _boules.size():
		if j == sauf:
			continue
		var o: Vector3 = _boules[j][0]
		var r: Vector3 = _boules[j][1] * 0.86
		if ((a - o) / r).length_squared() < 1.0 and ((b - o) / r).length_squared() < 1.0 \
				and ((c - o) / r).length_squared() < 1.0:
			return true
	return false


## Jupe de conifère : cône de rayon `r` de y0 à y1 autour de `axe`, bord retombant.
func jupe(axe: Vector2, y0: float, y1: float, r: float, cotes: int, couleur: Color, bas: float, haut: float) -> void:
	var c := couleur.srgb_to_linear()
	c.a = 1.0
	var tour := rng.randf() * TAU
	var bord: Array[Vector3] = []
	var dirs: Array[Vector3] = []
	for k in cotes:
		var t := tour + TAU * k / cotes
		var d := Vector3(cos(t), 0.0, sin(t))
		dirs.append(d)
		bord.append(Vector3(axe.x, y0 - (0.16 if k % 2 == 0 else 0.0), axe.y) + d * r * (1.0 if k % 2 == 0 else 0.86))
	var pointe := Vector3(axe.x, y1, axe.y)
	var creux := Vector3(axe.x, lerpf(y0, y1, 0.25), axe.y)
	var pente := (y1 - y0) / r
	for k in cotes:
		var l := (k + 1) % cotes
		var na := (dirs[k] * pente + Vector3.UP).normalized()
		var nb := (dirs[l] * pente + Vector3.UP).normalized()
		var hb := clampf((y0 - bas) / (haut - bas), 0.0, 1.0)
		var hh := clampf((y1 - bas) / (haut - bas), 0.0, 1.0)
		_sommet(bord[k], na, c, Vector2(0.5, hb + 0.25))
		_sommet(bord[l], nb, c, Vector2(0.5, hb + 0.25))
		_sommet(pointe, (na + nb).normalized(), c, Vector2(0.5, hh * 0.6))
		_sommet(bord[l], -Vector3.UP, c, Vector2(0.5, 0.0))
		_sommet(bord[k], -Vector3.UP, c, Vector2(0.5, 0.0))
		_sommet(creux, -Vector3.UP, c, Vector2(0.5, 0.0))


# --- Essences de l'allure de base ---------------------------------------------------

static func essence_de_base(essence: int, variante: int, loin: bool) -> ArrayMesh:
	var a := ArbreMesh.new(977 + essence * 31 + variante)
	var g := a.rng
	var pans := 4 if loin else 7
	var bois := Color("6f4c33")
	var s := -1.0 if variante == 1 else 1.0
	match essence:
		Essence.ELANCE:
			a.tige([Vector3(0, PIED, 0), Vector3(0.05 * s, 1.5, 0.04), Vector3(-0.08 * s, 3.6, 0.08), Vector3(0.0, 6.2, 0.0)],
				[0.19, 0.15, 0.12, 0.05], pans, Color("d8cfc0"))
			for k in 4:
				var y := 3.3 + k * 1.05
				var r: float = [1.05, 1.28, 1.08, 0.74][k]
				a.boule(Vector3((g.randf() - 0.5) * 0.7, y, (g.randf() - 0.5) * 0.7), Vector3(r, 0.98, r))
			a.feuillage(1, Color("93b04c"), 0.05, 0.35)
		Essence.CONIFERE:
			a.tige([Vector3(0, PIED, 0), Vector3(0.04 * s, 3.0, 0), Vector3(0, 6.0, 0)], [0.24, 0.17, 0.05], pans, Color("5f4433"))
			var etages := 5 if variante == 0 else 4
			for k in etages:
				var t := float(k) / etages
				a.jupe(Vector2(0.03 * s * k, 0.0), 1.35 + t * 5.0, 1.35 + t * 5.0 + 2.3 - t * 0.5,
					lerpf(1.95, 0.75, t), 7 if loin else 12, Color("3f6b4d").lerp(Color("5d8a5c"), t), 1.2, 7.8)
		Essence.SAULE:
			a.tige([Vector3(0, PIED, 0), Vector3(0.16 * s, 1.3, 0.05), Vector3(0.45 * s, 2.7, 0.0), Vector3(0.3 * s, 4.3, 0.0)],
				[0.38, 0.27, 0.22, 0.12], pans, Color("66523c"))
			a.boule(Vector3(0.25 * s, 5.0, 0), Vector3(2.0, 1.15, 2.0))
			for k in 9:
				var t := TAU * k / 9.0 + g.randf() * 0.4
				var d := 1.75 + g.randf() * 0.4
				a.boule(Vector3(0.25 * s + cos(t) * d, 3.75 - g.randf() * 0.5, sin(t) * d),
					Vector3(0.62, 1.35 + g.randf() * 0.35, 0.62))
			a.feuillage(0 if loin else 1, Color("8a9d52"), 0.05, 0.5, 1.4)
		Essence.PARASOL:
			a.tige([Vector3(0, PIED, 0), Vector3(0.10 * s, 1.2, 0.0), Vector3(0.42 * s, 2.8, 0.1), Vector3(0.85 * s, 4.6, 0.1)],
				[0.25, 0.19, 0.16, 0.10], pans, Color("7d5a3e"))
			if not loin:
				a.tige([Vector3(0.42 * s, 2.9, 0.1), Vector3(-0.35 * s, 4.5, 0.5)], [0.10, 0.05], 5, Color("7d5a3e"))
				a.tige([Vector3(0.52 * s, 3.3, 0.1), Vector3(1.6 * s, 4.7, -0.4)], [0.09, 0.05], 5, Color("7d5a3e"))
			a.boule(Vector3(0.75 * s, 5.15, 0.0), Vector3(1.75, 0.62, 1.65))
			a.boule(Vector3(-0.35 * s, 4.75, 0.65), Vector3(1.15, 0.48, 1.05))
			a.boule(Vector3(1.55 * s, 4.85, -0.7), Vector3(1.15, 0.48, 1.05))
			a.feuillage(1, Color("6f9a52"), 0.05, 0.3, 0.7)
		_:
			var penche := 0.18 * s
			a.tige([Vector3(0, PIED, 0), Vector3(0.02, 0.35, 0), Vector3(penche, 2.2, 0.06 * s), Vector3(penche * 0.6, 4.6, 0)],
				[0.42, 0.27, 0.20, 0.11], pans, bois)
			if not loin:
				a.tige([Vector3(penche, 2.5, 0), Vector3(-1.15, 4.0, 0.35)], [0.12, 0.06], 5, bois)
				a.tige([Vector3(penche, 2.8, 0), Vector3(1.1, 4.2, -0.5)], [0.11, 0.05], 5, bois)
			a.boule(Vector3(0, 4.95, 0), Vector3(1.85, 1.45, 1.85))
			a.boule(Vector3(0.25 * s, 6.05, -0.15), Vector3(1.2, 0.98, 1.2))
			var n := 5
			for k in n:
				var t := TAU * k / n + (0.5 if variante == 1 else 0.0) + g.randf() * 0.35
				var r := 1.12 + g.randf() * 0.32
				a.boule(Vector3(cos(t) * 1.42, 4.2 + g.randf() * 0.75, sin(t) * 1.42), Vector3(r, r * 0.86, r))
			a.feuillage(0 if loin else 1, Color("6b9a41"), 0.05, 0.45)
	return a.maillage()
