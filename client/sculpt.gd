class_name Sculpt
extends RefCounted
## Petites formes rondes faites en code, à normales douces : tubes, boules,
## pavés aux bords ronds, lames. De quoi faire la main de la vue subjective
## (ArmMesh) et la matière d'un bloc (MatterMesh). Sans nœud ni état
## partagé : utilisable depuis un thread. Couleurs en sRVB ; alpha GLOW : la face
## luit (toutes les matières des figures le lisent ainsi).
##
## Une pièce est un volume d'un seul tenant : l'icône (BlockIcons) la cerne d'un
## trait, le maillage (mesh) les réunit toutes.

const GLOW := 0.0
## Arrondi des bouts d'un tube : [avancée, largeur], en parts du bout.
const ROUND_TIP := [[0.55, 0.82], [0.95, 0.0]]

class Piece:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var inked := true

var pieces: Array[Piece] = []


## Commence une pièce : ce qui suit s'y ajoute. Un détail posé à plat sur une
## autre (signe, couture, reflet) n'est pas cerné (`inked` faux).
func piece(inked := true) -> void:
	pieces.append(Piece.new())
	pieces[-1].inked = inked


func triangle_count() -> int:
	var n := 0
	for p in pieces:
		n += p.pos.size() / 3
	return n


## Toutes les pièces en un maillage : les faces qui luisent (GLOW) ont le
## matériau `glow`, les autres `plain` (sans face qui luit : une seule surface).
func mesh(plain: Material, glow: Material = null) -> ArrayMesh:
	var out := ArrayMesh.new()
	for bright: bool in [false, true]:
		var pos := PackedVector3Array()
		var nrm := PackedVector3Array()
		var col := PackedColorArray()
		for p in pieces:
			for i in range(0, p.pos.size(), 3):
				if (p.col[i].a < 0.5) != bright:
					continue
				for k in 3:
					pos.append(p.pos[i + k])
					nrm.append(p.nrm[i + k])
					col.append(p.col[i + k])
		if pos.is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pos
		a[Mesh.ARRAY_NORMAL] = nrm
		a[Mesh.ARRAY_COLOR] = col
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, glow if bright and glow != null else plain)
	return out


## Un triangle, tourné vers le dehors (du côté de ses normales) ; rien s'il est
## réduit à un trait.
func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-14:
		return
	var p: Piece = pieces[-1]
	p.pos.append(a)
	p.nrm.append(na)
	p.col.append(ca)
	if n.dot(na + nb + nc) < 0.0:
		p.pos.append_array([c, b])
		p.nrm.append_array([nc, nb])
		p.col.append_array([cc, cb])
	else:
		p.pos.append_array([b, c])
		p.nrm.append_array([nb, nc])
		p.col.append_array([cb, cc])


## Face plane à quatre coins (dans l'ordre), tournée vers `n`.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color) -> void:
	tri(a, b, c, n, n, n, color, color, color)
	tri(a, c, d, n, n, n, color, color, color)


## Forme tournée autour de la verticale, comme sur un tour : `turn` va de point en
## point [hauteur, rayon], le dehors à main droite (il peut monter, passer un bord et
## redescendre dedans), une couleur par point.
func lathe(turn: Array, colors: Array, sides: int) -> void:
	var last := turn.size() - 1
	var at := func(i: int, k: int) -> Vector3:
		return Vector3(cos(TAU * k / sides) * float(turn[i][1]), turn[i][0], sin(TAU * k / sides) * float(turn[i][1]))
	var lean := func(i: int, k: int) -> Vector3:
		var up: float = turn[mini(i + 1, last)][0] - turn[maxi(i - 1, 0)][0]
		var out: float = turn[mini(i + 1, last)][1] - turn[maxi(i - 1, 0)][1]
		return Vector3(cos(TAU * k / sides) * up, -out, sin(TAU * k / sides) * up).normalized()
	for i in last:
		for k in sides:
			var a := [at.call(i, k), at.call(i, k + 1), at.call(i + 1, k + 1), at.call(i + 1, k)]
			var n := [lean.call(i, k), lean.call(i, k + 1), lean.call(i + 1, k + 1), lean.call(i + 1, k)]
			tri(a[0], a[1], a[2], n[0], n[1], n[2], colors[i], colors[i], colors[i + 1])
			tri(a[0], a[2], a[3], n[0], n[2], n[3], colors[i], colors[i + 1], colors[i + 1])


## Taille à la main la dernière pièce : chaque point passe par `warp` (point -> point),
## puis ses faces se montrent une à une (`facet` : 0 lisse, 1 nettes), chacune un peu
## plus claire ou plus sombre (`tone`, tiré de `rng`), comme sous le ciseau.
func hew(warp: Callable, facet: float, tone: float, rng: RandomNumberGenerator) -> void:
	var p: Piece = pieces[-1]
	var shade := 1.0
	for i in p.pos.size():
		p.pos[i] = warp.call(p.pos[i])
	for i in range(0, p.pos.size(), 3):
		var n := (p.pos[i + 2] - p.pos[i]).cross(p.pos[i + 1] - p.pos[i]).normalized()
		if i % 6 == 0: # deux triangles, une face
			shade = 1.0 + rng.randf_range(-tone, tone)
		for k in range(i, i + 3):
			p.nrm[k] = p.nrm[k].lerp(n, facet).normalized()
			p.col[k] = Color(p.col[k].r * shade, p.col[k].g * shade, p.col[k].b * shade, p.col[k].a)


## Porte ce qui est fait, depuis la pièce `from`, dans le repère `at` (tourné, mis à
## l'échelle sans l'étirer).
func move(at: Transform3D, from := 0) -> void:
	for p: Piece in pieces.slice(from):
		for i in p.pos.size():
			p.pos[i] = at * p.pos[i]
			p.nrm[i] = (at.basis * p.nrm[i]).normalized()


## Tube le long de `axis` (points), de demi-largeurs `radii` (Vector2 : en
## travers, en épaisseur ; float : rond), une couleur par point. `across` : le
## travers du premier point. `start`, `end` : bout arrondi ; sinon ouvert.
## `wave` (rang, angle) -> facteur de la demi-largeur : plis, bosses.
func tube(axis: Array, radii: Array, colors: Array, sides := 8, across := Vector3.RIGHT, start := false, end := true,
		wave := Callable()) -> void:
	var at: Array[Vector3] = []
	var half: Array[Vector2] = []
	var tint: Array[Color] = []
	for i in axis.size():
		at.append(axis[i])
		half.append(radii[i] if radii[i] is Vector2 else Vector2(radii[i], radii[i]))
		tint.append(colors[i])
	if end:
		_round_tip(at, half, tint)
	if start:
		at.reverse()
		half.reverse()
		tint.reverse()
		_round_tip(at, half, tint)
		at.reverse()
		half.reverse()
		tint.reverse()
	var rings: Array = []
	var last := at.size() - 1
	var x := across
	for i in at.size():
		var dir := (at[mini(i + 1, last)] - at[maxi(i - 1, 0)]).normalized()
		x = (x - dir * x.dot(dir)).normalized()
		var y := dir.cross(x)
		var ring: Array[Vector3] = []
		for k in sides:
			var a := TAU * k / sides
			var w: float = wave.call(i - (ROUND_TIP.size() if start else 0), a) if wave.is_valid() else 1.0
			ring.append(at[i] + (x * cos(a) * half[i].x + y * sin(a) * half[i].y) * w)
		rings.append(ring)
	var normals: Array = []
	for i in rings.size():
		var ring: Array[Vector3] = []
		for k in sides:
			var along: Vector3 = rings[mini(i + 1, last)][k] - rings[maxi(i - 1, 0)][k]
			var turn: Vector3 = rings[i][(k + 1) % sides] - rings[i][(k + sides - 1) % sides]
			var n := turn.cross(along).normalized()
			if n.length_squared() < 0.5: # une pointe : droit devant elle
				n = (at[i] - at[i - 1 if i > 0 else 1]).normalized()
			ring.append(n)
		normals.append(ring)
	for i in last:
		for k in sides:
			var l := (k + 1) % sides
			tri(rings[i][k], rings[i][l], rings[i + 1][l], normals[i][k], normals[i][l], normals[i + 1][l], tint[i], tint[i], tint[i + 1])
			tri(rings[i][k], rings[i + 1][l], rings[i + 1][k], normals[i][k], normals[i + 1][l], normals[i + 1][k], tint[i], tint[i + 1], tint[i + 1])


static func _round_tip(at: Array[Vector3], half: Array[Vector2], tint: Array[Color]) -> void:
	var p: Vector3 = at[-1]
	var dir := (p - at[-2]).normalized()
	var r: Vector2 = half[-1]
	for t: Array in ROUND_TIP:
		at.append(p + dir * minf(r.x, r.y) * float(t[0]))
		half.append(r * float(t[1]))
		tint.append(tint[-1])


## Rond plat au bout d'un tube, en anneaux concentriques : [part du rayon,
## couleur], du bord au cœur.
func disc(center: Vector3, normal: Vector3, across: Vector3, radius: float, bands: Array, sides := 10) -> void:
	var y := normal.cross(across).normalized()
	var x := y.cross(normal).normalized()
	for b in bands.size():
		var r0 := radius * float(bands[b][0])
		var r1 := radius * float(bands[b + 1][0]) if b + 1 < bands.size() else 0.0
		var c: Color = bands[b][1]
		for k in sides:
			var u := x * cos(TAU * k / sides) + y * sin(TAU * k / sides)
			var v := x * cos(TAU * (k + 1) / sides) + y * sin(TAU * (k + 1) / sides)
			if r1 > 0.0:
				quad(center + u * r0, center + v * r0, center + v * r1, center + u * r1, normal, c)
			else:
				tri(center + u * r0, center + v * r0, center, normal, normal, normal, c, c, c)


## Boule de demi-axes `r`, plus sombre dessous (`low`) ; `lump` : bosses (part
## du rayon, tirées de `rng`) ; `facet` : 0 lisse, 1 à facettes nettes.
func ball(center: Vector3, r: Vector3, color: Color, low: Color, detail := 1, lump := 0.0, facet := 0.0, rng: RandomNumberGenerator = null) -> void:
	var ico: Array = PropMeshes._icosphere(detail)
	var pts: Array[Vector3] = []
	var smooth: Array[Vector3] = []
	for v: Vector3 in ico[0]:
		var k := 1.0 + (rng.randf_range(-lump, lump) if rng != null else 0.0)
		pts.append(v * r * k)
		smooth.append(Vector3.ZERO)
	var flat: Array[Vector3] = []
	for f: Vector3i in ico[1]:
		var n := (pts[f.z] - pts[f.x]).cross(pts[f.y] - pts[f.x])
		n = n if n.dot(pts[f.x] + pts[f.y] + pts[f.z]) > 0.0 else -n
		flat.append(n.normalized())
		for i: int in [f.x, f.y, f.z]:
			smooth[i] += n
	for i in ico[1].size():
		var f: Vector3i = ico[1][i]
		var ns: Array[Vector3] = []
		var cs: Array[Color] = []
		for j: int in [f.x, f.y, f.z]:
			var n: Vector3 = smooth[j].normalized().lerp(flat[i], facet).normalized()
			ns.append(n)
			cs.append(color.lerp(low, smoothstep(0.35, -0.85, n.y)))
		tri(center + pts[f.x], center + pts[f.y], center + pts[f.z], ns[0], ns[1], ns[2], cs[0], cs[1], cs[2])


## Pavé aux bords ronds, posé dans le repère `at` : `size` hors tout, `bevel` :
## largeur du bord arrondi ; couleurs du dessus, des côtés, du dessous.
func block(at: Transform3D, size: Vector3, bevel: float, top: Color, side: Color, low: Color) -> void:
	var h := size * 0.5
	var i := Vector3(maxf(h.x - bevel, 0.0), maxf(h.y - bevel, 0.0), maxf(h.z - bevel, 0.0))
	var p := func(s: Vector3, axis: int) -> Vector3: # coin `s`, sur la face de l'axe
		var v := s * i
		v[axis] = s[axis] * h[axis]
		return at * v
	var n := func(s: Vector3, axis: int) -> Vector3:
		var v := Vector3.ZERO
		v[axis] = s[axis]
		return (at.basis * v).normalized()
	var c := func(s: Vector3, axis: int) -> Color:
		return side if axis != 1 else (top if s.y > 0.0 else low)
	var emit := func(q: Array) -> void: # sommets [coin, axe]
		var v: Array[Vector3] = []
		var m: Array[Vector3] = []
		var k: Array[Color] = []
		for e: Array in q:
			v.append(p.call(e[0], e[1]))
			m.append(n.call(e[0], e[1]))
			k.append(c.call(e[0], e[1]))
		tri(v[0], v[1], v[2], m[0], m[1], m[2], k[0], k[1], k[2])
		if q.size() == 4:
			tri(v[0], v[2], v[3], m[0], m[2], m[3], k[0], k[2], k[3])
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for s: float in [-1.0, 1.0]:
			var q: Array = []
			for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var corner := Vector3.ZERO
				corner[axis] = s
				corner[u] = e.x
				corner[w] = e.y
				q.append([corner, axis])
			emit.call(q)
			for t: float in [-1.0, 1.0]: # les quatre arêtes le long de `w`
				var a := Vector3.ZERO
				a[axis] = s
				a[u] = t
				a[w] = -1.0
				var b := a
				b[w] = 1.0
				emit.call([[a, axis], [b, axis], [b, u], [a, u]])
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				emit.call([[s, 0], [s, 1], [s, 2]])


## Lame (brin, feuille) de `root` à `tip`, la plus large (`width`, demi) à la part
## `belly` de sa longueur, creusée de `rib` le long du milieu ; vue des deux côtés.
func blade(root: Vector3, tip: Vector3, across: Vector3, width: float, belly: float, rib: float, color: Color, end: Color) -> void:
	var side := (across - (tip - root).normalized() * across.dot((tip - root).normalized())).normalized()
	var up := side.cross(tip - root).normalized()
	var mid := root.lerp(tip, belly)
	var l := mid - side * width
	var r := mid + side * width
	var m := mid - up * rib
	var cm := color.lerp(end, belly)
	for f: float in [1.0, -1.0]:
		var nl := (up + side * 0.45).normalized() * f
		var nr := (up - side * 0.45).normalized() * f
		var n := up * f
		tri(root, l, m, n, nl, n, color, cm, cm)
		tri(l, tip, m, nl, n, n, cm, end, cm)
		tri(root, r, m, n, nr, n, color, cm, cm)
		tri(r, tip, m, nr, n, n, cm, end, cm)


## Un repère posé en `origin`, tourné de `yaw` autour de la verticale puis
## penché de `pitch` et `roll` (rad).
static func place(origin: Vector3, yaw := 0.0, pitch := 0.0, roll := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll), origin)
