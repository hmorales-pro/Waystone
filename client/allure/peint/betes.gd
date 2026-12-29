extends RefCounted
## Bêtes à quatre pattes de l'allure peinte : des corps en fuseaux ronds au lieu
## de planches, mêmes mesures et mêmes pivots (AnimalMesh), un poil plus clair
## pour se lire dans l'ombre. Les autres corps gardent leurs pièces, arrondies
## (habit.gd). Couleurs en sRVB.

## Finesse de près, puis de loin : côtés d'un fuseau, tronçons entre deux points.
const PRES := Vector2i(12, 3)
const LOIN := Vector2i(6, 1)

var cotes := PRES.x
var pas := PRES.y
var tapis := Color(0, 0, 0, 0) # mousse posée sur le dos, fondue dans le poil

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()


func maillage() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _nouveau(fin := PRES) -> RefCounted:
	var b := (load("res://client/allure/peint/betes.gd") as GDScript).new() as RefCounted
	b.set("cotes", fin.x)
	b.set("pas", fin.y)
	return b


## Poil du peintre : la même teinte, plus claire et plus chaude.
static func clair(c: Color) -> Color:
	return c if c.v > 0.75 else c.lightened(0.08).lerp(Color("d0a05c"), 0.42)


## La bête entière au repos, d'une seule pièce, pour le loin (à la place
## d'AnimalMesh.far_mesh) ; null si son corps n'est pas sculpté ici.
static func silhouette(def: Dictionary) -> ArrayMesh:
	var p := _formes(def, LOIN)
	if p.is_empty():
		return null
	var pivots: Dictionary = AnimalMesh.measures(def)["pivots"]
	# Assemblée d'après ses formes, jamais relue de la carte graphique : dans un fil, cela
	# attendrait une image, et une partie qui se ferme n'en donne plus.
	var entiere := _nouveau(LOIN)
	for nom: String in p:
		entiere.call("_joindre", p[nom], pivots[nom])
	return entiere.call("maillage")


func _joindre(autre: RefCounted, ou: Vector3) -> void:
	for v: Vector3 in autre.get("pos"):
		pos.append(v + ou)
	nrm.append_array(autre.get("nrm"))
	col.append_array(autre.get("col"))


## Vrai si le corps de l'espèce `def` est sculpté ici.
static func sculptee(def: Dictionary) -> bool:
	return def["body"] == AnimalMesh.QUADRUPED and not (def["look"]["features"] as Array).has("waystone:horns")


## Pièces de l'espèce `def` : {nom : ArrayMesh}, ou vide si son corps n'est pas
## sculpté ici.
static func pieces(def: Dictionary, fin := PRES) -> Dictionary:
	var out := _formes(def, fin)
	for nom: String in out:
		out[nom] = (out[nom] as RefCounted).call("maillage")
	return out


static func _formes(def: Dictionary, fin: Vector2i) -> Dictionary:
	if not sculptee(def):
		return {}
	var m := AnimalMesh.measures(def)
	var look: Dictionary = def["look"]
	var poil := clair(look["coat"])
	var ventre: Color = look["belly"]
	var mousse: Color = look["accent"]
	var w: float = m["half_width"]
	var t: float = m["trunk"]
	var y: float = float(m["belly_y"]) + t * 0.5
	var avant: float = m["front"]
	var arriere: float = m["rear"]
	var l := arriere - avant
	var h := t * 0.5
	var out := {}
	# Corps : croupe ronde, ventre qui remonte, poitrail profond, encolure large.
	var c := _nouveau(fin)
	var moussu: bool = (look["features"] as Array).has("waystone:moss_tufts")
	if moussu:
		c.set("tapis", Color(mousse.lerp(Color("a9b356"), 0.5), 0.9))
	c.call("fuseau", [
		[Vector3(0, y + t * 0.10, arriere + 0.02), w * 0.18, h * 0.22], [Vector3(0, y + t * 0.08, arriere - l * 0.06), w * 0.80, h * 0.80],
		[Vector3(0, y + t * 0.12, arriere - l * 0.20), w * 1.12, h * 1.14], [Vector3(0, y + t * 0.02, arriere - l * 0.47), w * 0.98, h * 0.88],
		[Vector3(0, y - t * 0.01, arriere - l * 0.76), w * 1.14, h * 1.22], [Vector3(0, y + t * 0.08, arriere - l * 0.92), w * 0.90, h * 1.02],
		[Vector3(0, y + t * 0.20, avant - 0.02), w * 0.34, h * 0.52]], poil, ventre, 0.45)
	if moussu: # et quelques touffes sur l'échine
		var g := RandomNumberGenerator.new()
		g.seed = 9
		for i in 9:
			var s := float(i) / 8.0
			var o := Vector3(g.randf_range(-0.10, 0.10) * w * 3.0, y + h * (0.70 + 0.32 * pow(absf(s - 0.52) * 2.0, 1.5)), arriere - l * lerpf(0.10, 0.86, s))
			c.call("boule", o, Vector3(w * g.randf_range(0.34, 0.62), h * g.randf_range(0.30, 0.40), l * g.randf_range(0.07, 0.12)), mousse.lerp(Color("a9b356"), 0.25 + g.randf() * 0.55))
	out["body"] = c
	# Tête : cou souple, front rond, museau fin, grandes oreilles.
	var at: Vector3 = m["head_at"]
	var tete: Vector3 = m["head"]
	var k := _nouveau(fin)
	k.call("fuseau", [
		[Vector3(0, -t * 0.20, t * 0.62), w * 0.20, t * 0.14], [Vector3(0, -t * 0.12, t * 0.38), w * 0.70, t * 0.42], [Vector3(0, 0, t * 0.02), w * 0.74, t * 0.40], [at * 0.55 + Vector3(0, 0, t * 0.03), w * 0.50, t * 0.27],
		[at + Vector3(0, -tete.y * 0.10, tete.z * 0.34), tete.x * 0.42, tete.y * 0.44]], poil, poil.lerp(ventre, 0.75), 0.55)
	k.call("fuseau", [
		[at + Vector3(0, 0, tete.z * 0.56), tete.x * 0.10, tete.y * 0.12], [at + Vector3(0, tete.y * 0.05, tete.z * 0.42), tete.x * 0.46, tete.y * 0.48],
		[at + Vector3(0, tete.y * 0.05, tete.z * 0.10), tete.x * 0.54, tete.y * 0.55], [at + Vector3(0, -tete.y * 0.08, -tete.z * 0.22), tete.x * 0.33, tete.y * 0.37],
		[at + Vector3(0, -tete.y * 0.17, -tete.z * 0.44), tete.x * 0.27, tete.y * 0.28], [at + Vector3(0, -tete.y * 0.19, -tete.z * 0.54), tete.x * 0.10, tete.y * 0.12]],
		poil.lightened(0.05), ventre, 0.35)
	k.call("boule", at + Vector3(0, -tete.y * 0.06, -tete.z * 0.52), Vector3(tete.x * 0.13, tete.y * 0.11, tete.z * 0.05), Color("2b2220"))
	for s: float in [-1.0, 1.0]:
		k.call("boule", at + Vector3(s * tete.x * 0.42, tete.y * 0.14, -tete.z * 0.02), Vector3(tete.x * 0.12, tete.y * 0.15, tete.z * 0.085), Color("2a1f1e"))
		k.call("boule", at + Vector3(s * tete.x * 0.51, tete.y * 0.20, -tete.z * 0.05), Vector3(0.007, 0.009, 0.007), Color("ffffff"))
		k.call("oreille", at + Vector3(s * tete.x * 0.36, tete.y * 0.42, tete.z * 0.30), Vector3(s * 1.0, 0.62, 0.34).normalized(), tete.z * 0.56, tete.z * 0.20,
			poil.darkened(0.08), ventre.lerp(Color("c98f78"), 0.4))
	out["head"] = k
	# Pattes : cuisse pleine, jarret, canon fin, petit sabot.
	var hip: float = m["hip"]
	for p: String in AnimalMesh.LEGS:
		var ar := p.begins_with("leg_b")
		var j := _nouveau(fin)
		var bas := poil.darkened(0.14)
		j.call("fuseau", [
			[Vector3(0, t * (0.34 if ar else 0.22), 0), w * 0.16, w * 0.24], [Vector3(0, t * 0.05, 0), w * (0.44 if ar else 0.32), w * (0.70 if ar else 0.44)],
			[Vector3(0, -hip * 0.26, w * (0.02 if ar else 0.0)), w * (0.32 if ar else 0.26), w * (0.44 if ar else 0.32)], [Vector3(0, -hip * 0.50, w * (0.20 if ar else -0.05)), w * 0.18, w * 0.21],
			[Vector3(0, -hip * 0.72, w * (0.10 if ar else 0.0)), w * 0.135, w * 0.15], [Vector3(0, -hip * 0.90, 0), w * 0.155, w * 0.17]], poil, bas, 0.0)
		j.call("fuseau", [[Vector3(0, -hip * 0.87, 0), w * 0.17, w * 0.19], [Vector3(0, -hip * 0.93, -w * 0.03), w * 0.225, w * 0.26], [Vector3(0, -hip, -w * 0.06), w * 0.25, w * 0.31]],
			Color("5a4236"), Color("5a4236"), 0.0)
		out[p] = j
	var q := _nouveau(fin)
	var ql := float(m["tail"]) + t * 0.12
	q.call("fuseau", [[Vector3(0, 0, -0.03), w * 0.10, w * 0.10], [Vector3(0, -ql * 0.20, ql * 0.35), w * 0.26, w * 0.26], [Vector3(0, -ql * 0.75, ql * 0.62), w * 0.20, w * 0.20],
		[Vector3(0, -ql * 1.1, ql * 0.66), w * 0.03, w * 0.03]], poil, ventre, 0.6)
	out["tail"] = q
	return out


## Fuseau lisse le long de `points` [centre, demi-largeur, demi-hauteur] ;
## `dessous` prend les faces du bas (part `limite` de la hauteur).
func fuseau(points: Array, dessus: Color, dessous: Color, limite: float) -> void:
	var cs: Array[Vector3] = []
	var rs: Array[Vector2] = []
	for i in points.size() - 1:
		var p0: Array = points[maxi(i - 1, 0)]
		var p1: Array = points[i]
		var p2: Array = points[i + 1]
		var p3: Array = points[mini(i + 2, points.size() - 1)]
		for k in pas + (1 if i == points.size() - 2 else 0):
			var t := float(k) / pas
			cs.append((p1[0] as Vector3).cubic_interpolate(p2[0], p0[0], p3[0], t))
			rs.append(Vector2(maxf(cubic_interpolate(p1[1], p2[1], p0[1], p3[1], t), 0.001), maxf(cubic_interpolate(p1[2], p2[2], p0[2], p3[2], t), 0.001)))
	var ps := []
	var haut := Vector3.UP
	for i in cs.size():
		var axe := (cs[mini(i + 1, cs.size() - 1)] - cs[maxi(i - 1, 0)]).normalized()
		var x := Vector3.RIGHT
		var y := axe.cross(x).normalized()
		# Le premier anneau choisit son haut, les autres le suivent : retournés de
		# l'un à l'autre, ils se croiseraient et pinceraient la patte ou le cou.
		if (y.dot(haut) if i > 0 else y.y + 0.01 * signf(-y.z)) < 0.0:
			y = -y
		haut = y
		var rang: Array[Vector3] = []
		for k in cotes:
			var a := TAU * k / cotes
			rang.append(cs[i] + x * cos(a) * rs[i].x + y * sin(a) * rs[i].y)
		ps.append(rang)
	var ns := []
	for i in cs.size():
		var rang: Array[Vector3] = []
		for k in cotes:
			var n: Vector3 = (ps[mini(i + 1, cs.size() - 1)][k] - ps[maxi(i - 1, 0)][k]).cross(ps[i][(k + 1) % cotes] - ps[i][(k + cotes - 1) % cotes]).normalized()
			rang.append(n if n.dot(ps[i][k] - cs[i]) > 0.0 else -n)
		ns.append(rang)
	for i in cs.size() - 1:
		for k in cotes:
			var l := (k + 1) % cotes
			_face([[i, k], [i, l], [i + 1, l]], ps, ns, cs, dessus, dessous, limite, cs.size())
			_face([[i, k], [i + 1, l], [i + 1, k]], ps, ns, cs, dessus, dessous, limite, cs.size())


func _face(q: Array, ps: Array, ns: Array, cs: Array[Vector3], dessus: Color, dessous: Color, limite: float, total: int) -> void:
	var a: Vector3 = ps[q[0][0]][q[0][1]]
	var b: Vector3 = ps[q[1][0]][q[1][1]]
	var c: Vector3 = ps[q[2][0]][q[2][1]]
	if (c - a).cross(b - a).dot(ns[q[0][0]][q[0][1]] + ns[q[1][0]][q[1][1]] + ns[q[2][0]][q[2][1]]) < 0.0:
		q = [q[0], q[2], q[1]]
	for v: Array in q:
		var n: Vector3 = ns[v[0]][v[1]]
		var part := smoothstep(-0.10, -0.70, n.y) if limite > 0.0 else smoothstep(0.35, 0.8, float(v[0]) / total)
		pos.append(ps[v[0]][v[1]])
		nrm.append(n)
		var p: Vector3 = ps[v[0]][v[1]]
		var haut := dessus.lightened(0.10 * maxf(n.y, 0.0))
		if tapis.a > 0.0:
			haut = haut.lerp(Color(tapis, 1.0), tapis.a * smoothstep(0.50, 0.95, n.y + 0.22 * sin(p.z * 19.0 + p.x * 27.0)))
		col.append(haut.lerp(dessous, part * (limite * 1.6 if limite > 0.0 else 1.0)))


func boule(o: Vector3, r: Vector3, c: Color) -> void:
	var ico: Array = PropMeshes._icosphere((2 if r.x > 0.03 else 1) if cotes >= PRES.x else (1 if r.x > 0.03 else 0))
	for f: Variant in ico[1]:
		var t: Array[Vector3] = []
		for i in 3:
			t.append((ico[0][f[i]] as Vector3).normalized())
		if ((t[2] - t[0]) * r).cross((t[1] - t[0]) * r).dot(t[0]) < 0.0:
			t = [t[0], t[2], t[1]]
		for d in t:
			pos.append(o + d * r)
			nrm.append((d / r).normalized())
			col.append(c.darkened(0.18 * maxf(-d.y, 0.0)))


## Oreille en feuille : dos couleur du poil, dedans clair.
func oreille(o: Vector3, vers: Vector3, l: float, w: float, dos: Color, dedans: Color) -> void:
	# Ouverte vers l'avant et de côté : jamais une simple baguette de profil.
	var cote := vers.cross(Vector3(signf(vers.x) * 0.85, 0.1, -0.55)).normalized()
	var n := cote.cross(vers).normalized()
	if n.z > 0.0:
		n = -n
	const M := 6
	for i in M:
		for s: float in [-1.0, 1.0]:
			var q: Array[Vector3] = []
			for v: Vector2 in [Vector2(i, 0), Vector2(i, 1), Vector2(i + 1, 1), Vector2(i, 0), Vector2(i + 1, 1), Vector2(i + 1, 0)]:
				var t := v.x / M
				var g := w * sin(PI * clampf(0.16 + t * 0.84, 0.0, 1.0))
				q.append(o + vers * l * t + cote * s * g * v.y + n * w * 0.55 * v.y - n * w * 0.3)
			for face: float in [1.0, -1.0]:
				for j in [0, 3]:
					var tri: Array[Vector3] = [q[j], q[j + 1], q[j + 2]]
					if (tri[2] - tri[0]).cross(tri[1] - tri[0]).dot(n * face) < 0.0:
						tri = [tri[0], tri[2], tri[1]]
					for p in tri:
						pos.append(p + n * face * 0.002)
						nrm.append((n * face + cote * s * 0.3).normalized())
						col.append(dedans if face > 0.0 else dos)
