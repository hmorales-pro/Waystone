class_name DragonBody
extends RefCounted
## Le dragon endormi, roulé comme un chat, le museau sur la queue (docs/plan_creatures.md
## §3.1 et §6) : la seule définition de cette pose. Le dessin (DragonPose), l'appui, la
## visée et les refus (GreatShape) la lisent tous. Pur. Repère du corps : origine au nid,
## -z vers la tête ; `ground` : Callable(x, z) -> hauteur du sol dans ce repère. Chaque
## anneau est posé sur le sol qu'il a sous lui.

## Anneaux du bout de la queue à la tête : le même nombre dans toutes ses poses.
const RINGS := 25
const SLABS := 10
## [angle, distance du milieu, rayon, relevé], deux pas de RINGS entre deux lignes.
const COIL := [[-1.75, 5.7, 0.14, 0.0], [-1.35, 5.45, 0.32, 0.0], [-0.9, 5.0, 0.5, 0.0], [-0.4, 4.35, 0.75, 0.0],
	[0.1, 3.7, 1.1, 0.0], [0.75, 3.25, 1.5, 0.0], [1.5, 3.1, 1.65, 0.0], [2.3, 3.1, 1.65, 0.0], [3.05, 3.2, 1.6, 0.0],
	[3.75, 3.35, 1.4, 0.0], [4.3, 3.5, 1.05, 0.0], [4.75, 3.75, 0.8, 0.25], [5.15, 4.1, 0.68, 0.7]]
const TURN := -0.75
## Le jardin qu'il porte au creux : milieu (au sol) et demi-tailles.
const GARDEN := [Vector3(0.15, 0.0, -0.35), Vector3(2.5, 2.05, 2.7)]
const PAWS: Array[float] = [4.6, 1.0]
const PAW := Vector3(1.1, 0.5, 0.8)

var ground: Callable
## [milieu, demi-largeur, demi-hauteur] par anneau.
var rings: Array = []
## Lauzes des ailes, couchées en toit : [bord haut a, b, pli a, b, bas a, b].
var slabs: Array = []
var head := Transform3D.IDENTITY
var paws: Array[Vector3] = []


static func way(a: float) -> Vector3:
	return Vector3(sin(a), 0.0, -cos(a)).rotated(Vector3.UP, TURN)


static func flat(_x: float, _z: float) -> float:
	return 0.0


static func asleep(p_ground := Callable()) -> DragonBody:
	var b := DragonBody.new()
	b.ground = p_ground if p_ground.is_valid() else flat
	b._lay()
	return b


func _floor(p: Vector3) -> float:
	return ground.call(p.x, p.z)


func _lay() -> void:
	var points: Array = []
	for l: Array in COIL:
		var o := way(l[0]) * float(l[1])
		o.y = _floor(o) + float(l[2]) * 0.75 + float(l[3])
		points.append([o, l[2]])
	for i in RINGS:
		var k := mini(i / 2, points.size() - 2)
		var t := i / 2.0 - k
		var a: Array = points[maxi(k - 1, 0)]
		var b: Array = points[k]
		var c: Array = points[k + 1]
		var d: Array = points[mini(k + 2, points.size() - 1)]
		var r := lerpf(b[1], c[1], smoothstep(0.0, 1.0, t))
		rings.append([(b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t), r, r * 0.95])
	for i in SLABS:
		var k := i / (SLABS - 1.0)
		var u := way(lerpf(3.8, 0.3, k)) # de l'épaule à la hanche
		var w := u.cross(Vector3.UP)
		var odd := i % 2 == 1
		var o := u * 0.7 + way(2.0) * 0.6 # l'arête du toit, au-dessus du creux
		o.y = _floor(o) + 3.7 - 1.3 * absf(k - 0.35) - (0.22 if odd else 0.0)
		var m := u * 4.1
		m.y = _floor(m) + 2.78 - (0.2 if odd else 0.0)
		var e := u * (5.7 - 0.6 * absf(k - 0.45) + (0.35 if odd else 0.0))
		e.y = _floor(e) + 0.12
		slabs.append([o - w * 0.42, o + w * 0.5 + Vector3.UP * 0.1, m - w * 1.05, m + w * 1.1, e - w * 0.72, e + w * 0.7])
	var neck: Vector3 = rings[-1][0]
	var ahead: Vector3 = neck - (rings[-3][0] as Vector3)
	ahead.y = 0.0
	ahead = ahead.normalized()
	head = Transform3D(Basis.looking_at((ahead + Vector3.DOWN * 0.1).normalized()), neck + ahead * 0.55)
	for a in PAWS:
		var p := way(a) * 4.1
		p.y = _floor(p) + 0.25
		paws.append(p)


## Dessus du corps au point (x, z), -INF à côté.
func top(x: float, z: float) -> float:
	var out := -INF
	var p := Vector2(x, z)
	for i in RINGS - 1:
		var a: Vector3 = rings[i][0]
		var b: Vector3 = rings[i + 1][0]
		var a2 := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - a2
		var t := clampf((p - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var r := lerpf(rings[i][1], rings[i + 1][1], t)
		var d := p.distance_squared_to(a2 + ab * t) / (r * r)
		if d < 1.0:
			out = maxf(out, lerpf(a.y, b.y, t) + r * 0.95 * sqrt(1.0 - d))
	for s: Array in slabs:
		for f: Array in [[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4]]:
			out = maxf(out, _over(s[f[0]], s[f[1]], s[f[2]], p) + SLAB_THICK)
	out = maxf(out, _dome(garden_at(), GARDEN[1], 0.0, p))
	for i in paws.size():
		out = maxf(out, _dome(paws[i], PAW, -PAWS[i] - TURN, p))
	var yaw := head.basis.get_euler().y
	out = maxf(out, _dome(head.origin, Vector3(1.0, 0.95, 1.2), yaw, p))
	return maxf(out, _dome(head * Vector3(0.0, -0.2, -1.4), Vector3(0.8, 0.62, 1.05), yaw, p))


const SLAB_THICK := 0.13


func garden_at() -> Vector3:
	var g: Vector3 = GARDEN[0]
	return Vector3(g.x, _floor(g), g.z)


static func _over(a: Vector3, b: Vector3, c: Vector3, p: Vector2) -> float:
	var u := Vector2(b.x - a.x, b.z - a.z)
	var v := Vector2(c.x - a.x, c.z - a.z)
	var w := p - Vector2(a.x, a.z)
	var det := u.cross(v)
	if absf(det) < 1e-6:
		return -INF
	var s := w.cross(v) / det
	var t := u.cross(w) / det
	return a.y + (b.y - a.y) * s + (c.y - a.y) * t if s >= 0.0 and t >= 0.0 and s + t <= 1.0 else -INF


static func _dome(o: Vector3, h: Vector3, yaw: float, p: Vector2) -> float:
	var l := Vector3(p.x - o.x, 0.0, p.y - o.z).rotated(Vector3.UP, -yaw)
	var k := 1.0 - pow(l.x / h.x, 2) - pow(l.z / h.z, 2)
	return o.y + h.y * sqrt(k) if k > 0.0 else -INF
