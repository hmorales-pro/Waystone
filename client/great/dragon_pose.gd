class_name DragonPose
extends RefCounted
## Une pose du dragon des cimes : des nombres, toujours les mêmes dans le même ordre, pour
## passer d'une pose à l'autre sans que le corps se casse. L'échine se tient par ses
## angles, pas par ses points : en se mêlant à une autre pose, elle se déroule. Pur.
##
## `v` : échine (cap et montée de chaque tronçon, longueur, demi-largeur et demi-hauteur
## de chaque anneau), anneau du poitrail (place, cap), ailes et pattes dans le repère du
## poitrail (pattes arrière : du bassin), tête (cap, montée, penchée), oreilles.

const N := DragonBody.RINGS
const S := N - 1
const CHEST := 15
const HIP := 9
const LAUZES := 5 # par aile
const YAW := 0
const PITCH := YAW + S
const LEN := PITCH + S
const WIDE := LEN + S
const HIGH := WIDE + N
const ROOT := HIGH + N # x, y, z, cap
const HEAD := ROOT + 4 # cap, montée, penchée
const EARS := HEAD + 3
const LEGS := EARS + 2 # quatre pattes : hanche, genou, pied
const WINGS := LEGS + 36 # dix lauzes : cinq points
const SIZE := WINGS + 150

## Os : échine, tête, oreilles, paupières, pattes (haut, bas, pied), lauzes (deux), jardin.
const BONE_HEAD := N
const BONE_EAR := N + 1
const BONE_LID := N + 3
const BONE_LEG := N + 5
const BONE_WING := BONE_LEG + 12
const BONE_GARDEN := BONE_WING + 20
const BONES := BONE_GARDEN + 1

## Les yeux, dans le repère de la tête, et leur axe.
const EYE := Vector3(0.55, 0.33, -0.66)
const EYE_SIZE := 0.43

const FLY_SPINE := [[Vector3(0, -0.6, 14), 0.15, 0.12], [Vector3(0, -0.5, 11), 0.4, 0.38], [Vector3(0, -0.1, 7.4), 0.78, 0.74],
	[Vector3(0, 0.0, 3.8), 1.35, 1.25], [Vector3(0, 0.0, 0.6), 1.7, 1.55], [Vector3(0, 0.3, -2.2), 1.6, 1.5],
	[Vector3(0, 1.0, -4.8), 0.98, 0.98], [Vector3(0, 1.5, -7.2), 0.72, 0.72], [Vector3(0, 1.6, -9), 0.62, 0.62]]
const STAND_SPINE := [[Vector3(3.4, 0.35, 12.5), 0.15, 0.12], [Vector3(3.0, 0.45, 9.5), 0.45, 0.4], [Vector3(1.2, 1.0, 6.8), 0.82, 0.78],
	[Vector3(0.1, 2.3, 3.8), 1.4, 1.3], [Vector3(0, 2.7, 0.6), 1.75, 1.6], [Vector3(0, 3.0, -2.2), 1.6, 1.55],
	[Vector3(0, 4.4, -4.3), 1.0, 1.0], [Vector3(-0.1, 6.0, -5.5), 0.74, 0.74], [Vector3(-0.2, 7.0, -6.6), 0.64, 0.64]]
## Le cou tendu vers quelqu'un, la tête à hauteur de nuage bas : elle descend vers lui.
const BOW_SPINE := [[Vector3(3.4, 0.35, 12.5), 0.15, 0.12], [Vector3(3.0, 0.45, 9.5), 0.45, 0.4], [Vector3(1.2, 1.0, 6.8), 0.82, 0.78],
	[Vector3(0.1, 2.4, 3.8), 1.4, 1.3], [Vector3(0, 2.55, 0.6), 1.75, 1.6], [Vector3(0, 2.45, -2.2), 1.6, 1.55],
	[Vector3(0, 3.0, -4.7), 1.0, 1.0], [Vector3(0, 3.1, -7.2), 0.74, 0.74], [Vector3(0, 2.7, -9.0), 0.64, 0.64]]
const K := 0.925 # les dessins retenus sont un peu plus grands que nature

var v := PackedFloat32Array()


func _init() -> void:
	v.resize(SIZE)


func mix(o: DragonPose, k: float) -> DragonPose:
	if k <= 0.0:
		return self
	if k >= 1.0:
		v = o.v.duplicate()
		return self
	var w := o.v
	for i in SIZE:
		v[i] += (w[i] - v[i]) * k
	return self


func copy() -> DragonPose:
	var p := DragonPose.new()
	p.v = v.duplicate()
	return p


func put(i: int, p: Vector3) -> void:
	v[i] = p.x
	v[i + 1] = p.y
	v[i + 2] = p.z


func take(i: int) -> Vector3:
	return Vector3(v[i], v[i + 1], v[i + 2])


# --- Échine ------------------------------------------------------------------------------

func _set_spine(rings: Array) -> void:
	var before := 0.0
	var yaws := PackedFloat32Array()
	for i in S:
		var d: Vector3 = (rings[i + 1][0] as Vector3) - (rings[i][0] as Vector3)
		var yaw := atan2(-d.x, -d.z)
		if i > 0:
			yaw = before + angle_difference(before, yaw)
		before = yaw
		yaws.append(yaw)
		v[PITCH + i] = atan2(d.y, Vector2(d.x, d.z).length())
		v[LEN + i] = d.length()
	var root := (yaws[CHEST - 1] + yaws[CHEST]) * 0.5
	for i in S:
		v[YAW + i] = yaws[i] - root
	for i in N:
		v[WIDE + i] = rings[i][1]
		v[HIGH + i] = rings[i][2]
	put(ROOT, rings[CHEST][0])
	v[ROOT + 3] = wrapf(root, -PI, PI)


static func _smooth(points: Array) -> Array:
	var out := []
	for i in N:
		var k := mini(i / 3, points.size() - 2)
		var t := i / 3.0 - k
		var a: Array = points[maxi(k - 1, 0)]
		var b: Array = points[k]
		var c: Array = points[k + 1]
		var d: Array = points[mini(k + 2, points.size() - 1)]
		var e := smoothstep(0.0, 1.0, t)
		out.append([(b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t) * K, lerpf(b[1], c[1], e) * K, lerpf(b[2], c[2], e) * K])
	return out


## Direction du tronçon `i` (cap du poitrail compris).
func _dir(i: int) -> Vector3:
	var yaw := v[YAW + i] + v[ROOT + 3]
	var p := v[PITCH + i]
	return Vector3(-sin(yaw) * cos(p), sin(p), -cos(yaw) * cos(p))


## Milieu de chaque anneau.
func spine() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(N)
	out[CHEST] = take(ROOT)
	for i in range(CHEST, S):
		out[i + 1] = out[i] + _dir(i) * v[LEN + i]
	for i in range(CHEST - 1, -1, -1):
		out[i] = out[i + 1] - _dir(i) * v[LEN + i]
	return out


## Repère droit (le haut reste en haut) porté par un anneau.
func _frame(at: Vector3, i: int) -> Transform3D:
	var yaw := v[ROOT + 3] + (0.0 if i == CHEST else (v[YAW + i - 1] + v[YAW + i]) * 0.5)
	return Transform3D(Basis(Vector3.UP, yaw), at)


# --- Les poses ---------------------------------------------------------------------------

static var _made := {}


## En vol, ailes étendues : la pose dans laquelle le maillage est fait.
static func flying() -> DragonPose:
	if not _made.has("fly"):
		var p := DragonPose.new()
		p._set_spine(_smooth(FLY_SPINE))
		for s: int in 2:
			var x := -1.0 if s == 0 else 1.0
			p._leg(s, [Vector3(1.0 * x, -0.4, -1.5), Vector3(1.3 * x, -1.5, 0.2), Vector3(1.1 * x, -1.9, 1.9)])
			p._leg(2 + s, [Vector3(1.0 * x, -0.3, 3.4), Vector3(1.2 * x, -1.1, 5.2), Vector3(1.0 * x, -1.4, 7.1)])
			p._wing(s, [Vector3(1.2 * x, 0.9, -2.2), Vector3(3.6 * x, 2.3, -3.2), Vector3(6.0 * x, 3.1, -3.6), Vector3(8.5 * x, 3.4, -3.2), Vector3(11.0 * x, 3.3, -2.0), Vector3(13.4 * x, 2.8, -0.3)],
				[Vector3(1.3 * x, 0.6, 3.6), Vector3(3.8 * x, 1.8, 3.9), Vector3(6.4 * x, 2.5, 3.6), Vector3(9.1 * x, 2.8, 3.1), Vector3(11.8 * x, 2.7, 2.7)])
		p.v[HEAD + 1] = -0.12
		_made["fly"] = p
	return (_made["fly"] as DragonPose).copy()


## Debout, les ailes repliées contre lui. `ground` : hauteur du sol (x, z) de son repère.
static func standing(ground := Callable(), bowed := false) -> DragonPose:
	var key := "bow" if bowed else "stand"
	if not _made.has(key):
		var p := DragonPose.new()
		p._set_spine(_smooth(BOW_SPINE if bowed else STAND_SPINE))
		for s: int in 2:
			var x := -1.0 if s == 0 else 1.0
			p._leg(s, [Vector3(1.15 * x, 2.4, -2.0), Vector3(1.75 * x, 1.4, -1.4), Vector3(1.7 * x, 0.0, -2.4)])
			p._leg(2 + s, [Vector3(1.2 * x, 2.2, 3.4), Vector3(2.0 * x, 1.6, 2.5), Vector3(1.9 * x, 0.0, 3.7)])
			# Les lauzes se rangent l'une sur l'autre, le long du flanc.
			p._wing(s, [Vector3(1.2 * x, 4.0, -2.4), Vector3(2.0 * x, 4.9, -0.9), Vector3(2.15 * x, 5.1, 0.6), Vector3(2.05 * x, 4.9, 2.1), Vector3(1.8 * x, 4.5, 3.6), Vector3(1.5 * x, 4.0, 5.2)],
				[Vector3(2.1 * x, 2.0, 0.8), Vector3(2.45 * x, 2.1, 2.9), Vector3(2.4 * x, 2.3, 4.7), Vector3(2.15 * x, 2.4, 6.4), Vector3(1.75 * x, 2.4, 8.1)])
		p.v[HEAD] = 0.0
		p.v[HEAD + 1] = -0.22
		_made[key] = p
	var out := (_made[key] as DragonPose).copy()
	if ground.is_valid():
		out._stand_on(ground)
	return out


## Pieds sur le sol d'ici ; le corps suit leur milieu, la queue ne s'enfonce pas.
func _stand_on(ground: Callable) -> void:
	var at := spine()
	var frames := [_frame(at[CHEST], CHEST), _frame(at[HIP], HIP)]
	var sum := 0.0
	var h := PackedFloat32Array()
	for leg in 4:
		var foot: Vector3 = frames[leg / 2] * take(LEGS + leg * 9 + 6)
		h.append(ground.call(foot.x, foot.z))
		sum += h[leg]
	v[ROOT + 1] += sum / 4.0
	for leg in 4:
		var more := h[leg] - sum / 4.0
		v[LEGS + leg * 9 + 7] += more
		v[LEGS + leg * 9 + 4] += more * 0.5
	at = spine()
	for i in range(HIP - 2, 0, -1): # la queue suit la pente, tronçon par tronçon
		var p := spine()[i]
		var want: float = ground.call(p.x, p.z) + v[HIGH + i] * 0.8 + 0.35 * smoothstep(2.0, HIP - 2.0, i)
		v[PITCH + i] = asin(clampf(sin(v[PITCH + i]) + (p.y - want) / maxf(v[LEN + i], 0.1), -0.8, 0.8))


## Endormi : la pose de DragonBody, telle quelle.
static func asleep(body: DragonBody) -> DragonPose:
	var p := DragonPose.new()
	p._set_spine(body.rings)
	var at := p.spine()
	var chest := p._frame(at[CHEST], CHEST).affine_inverse()
	var hip := p._frame(at[HIP], HIP).affine_inverse()
	for s in 2:
		for l in LAUZES:
			var slab: Array = body.slabs[s * LAUZES + l]
			for k in 5:
				p.put(WINGS + (s * LAUZES + l) * 15 + k * 3, chest * (slab[k if s == 0 else [1, 0, 3, 2, 5][k]] as Vector3)) # le dessus reste dessus
	for leg in 4:
		var paw: Vector3 = body.paws[leg / 2]
		var from := at[17 if leg < 2 else 10]
		if leg % 2 == 0: # celle du dessous ne se voit pas
			paw = from + Vector3.DOWN * 0.5
		var into := chest if leg < 2 else hip
		p.put(LEGS + leg * 9, into * from)
		p.put(LEGS + leg * 9 + 3, into * (from.lerp(paw, 0.55)))
		p.put(LEGS + leg * 9 + 6, into * (paw + Vector3.DOWN * 0.2))
	var e := body.head.basis.get_euler()
	var last := p._dir(S - 1)
	p.v[HEAD] = angle_difference(atan2(-last.x, -last.z), e.y)
	p.v[HEAD + 1] = e.x
	p.v[EARS] = -0.35
	p.v[EARS + 1] = -0.35
	return p


func _leg(k: int, points: Array) -> void:
	var at := spine()
	var into := (_frame(at[CHEST], CHEST) if k < 2 else _frame(at[HIP], HIP)).affine_inverse()
	for i in 3:
		put(LEGS + k * 9 + i * 3, into * ((points[i] as Vector3) * K))


## Aile : bord d'attaque `a` (six points), bout arrière `b` de chaque lauze.
func _wing(s: int, a: Array, b: Array) -> void:
	var into := _frame(spine()[CHEST], CHEST).affine_inverse()
	for l in LAUZES:
		var p0: Vector3 = a[l]
		var p1: Vector3 = p0.lerp(a[l + 1], 1.2)
		var q0: Vector3 = b[l]
		var fold := p0.lerp(q0, 0.5) + (p1 - p0).cross(q0 - p0).normalized() * (0.18 if s == 0 else -0.18)
		var five := [p0, p1, fold, fold + (p1 - p0) * 0.96, q0]
		for k in 5:
			put(WINGS + (s * LAUZES + l) * 15 + k * 3, into * ((five[k] as Vector3) * K))


# --- Gestes, posés par-dessus une pose -------------------------------------------------------

## Battement d'ailes : `phase` en tours, `force` en radians à la pointe.
func beat(phase: float, force: float) -> void:
	if force <= 0.0:
		return
	for s in 2:
		var x := -1.0 if s == 0 else 1.0
		var shoulder := take(WINGS + s * LAUZES * 15)
		for l in LAUZES:
			var wave := sin(TAU * phase - 0.42 * l)
			var turn := Basis(Vector3.BACK, x * force * (0.55 + 0.13 * l) * wave) \
				* Basis(Vector3.RIGHT, -0.22 * force * cos(TAU * phase - 0.42 * l))
			for k in 5:
				var i := WINGS + (s * LAUZES + l) * 15 + k * 3
				put(i, shoulder + turn * (take(i) - shoulder))
	v[ROOT + 1] -= force * 0.55 * sin(TAU * phase - 0.3)


## Une onde le long de la queue et du cou : il vole, ou il est content.
func sway(phase: float, side: float, up: float) -> void:
	for i in S:
		var far := absf(i - CHEST) / CHEST
		var w := sin(TAU * phase - i * 0.33)
		v[YAW + i] += side * far * w
		v[PITCH + i] += up * far * cos(TAU * phase - i * 0.33)


## Respiration (0 à 1) : les flancs se soulèvent, et le dos avec eux.
func breathe(k: float) -> void:
	for i in range(HIP - 1, CHEST + 3):
		var part := 1.0 - absf(i - 12.0) / 6.0
		v[WIDE + i] *= 1.0 + 0.035 * k * part
		v[HIGH + i] *= 1.0 + 0.055 * k * part


## Tourne la tête et le cou vers `yaw`, `pitch` (repère du corps), pour la part `k`.
func look(yaw: float, pitch: float, k: float) -> void:
	yaw = clampf(yaw, -1.9, 1.9) * k
	var from := 18
	for i in range(from, S): # le cou en prend les deux tiers
		var part := float(i - from + 1) / (S - from)
		v[YAW + i] += yaw * 0.62 * part
	v[HEAD] += yaw * 0.38
	v[HEAD + 1] = lerpf(v[HEAD + 1], pitch, k)


## Sa silhouette en quatorze traits, pour son ombre sur l'eau : [deux points par trait (repère
## du corps), demi-largeurs]. Le corps en quatre, puis chaque lauze des ailes.
func strokes() -> Array:
	var points := PackedVector3Array()
	var wide := PackedFloat32Array()
	var at := spine()
	for part: Array in [[0, 5, 0.35], [5, HIP, 0.75], [HIP, CHEST + 2, 1.2], [CHEST + 2, S, 0.7]]:
		points.append(at[part[0]])
		points.append(at[part[1]])
		wide.append(part[2])
	var f := _frame(at[CHEST], CHEST)
	for l in 2 * LAUZES:
		var i := WINGS + l * 15
		var a := f * take(i)
		var b := f * take(i + 3)
		var half := a.distance_to(b) * 0.5
		var front := (a + b) * 0.5
		var back := f * take(i + 12)
		var way := (back - front).normalized()
		points.append(front + way * half * 0.7) # le bout arrondi ne dépasse pas le bord
		points.append(back)
		wide.append(half)
	return [points, wide]


# --- Os ------------------------------------------------------------------------------------

## Repères des os dans celui du corps. `eyes` : 0 fermés, 1 ouverts.
func bones(eyes := 1.0, garden := Vector3.ZERO, grown := 1.0) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	out.resize(BONES)
	var at := spine()
	for i in N:
		var a := _dir(maxi(i - 1, 0))
		var b := _dir(mini(i, S - 1))
		var d := (a + b).normalized()
		var side := Vector3(-d.z, 0.0, d.x)
		side = side.normalized() if side.length_squared() > 1e-6 else Vector3.RIGHT
		out[i] = Transform3D(Basis(side * v[WIDE + i], side.cross(d) * v[HIGH + i], -d), at[i])
	var last := _dir(S - 1)
	var hb := Basis(Vector3.UP, atan2(-last.x, -last.z) + v[HEAD]) * Basis(Vector3.RIGHT, v[HEAD + 1]) * Basis(Vector3.BACK, v[HEAD + 2])
	var h := Transform3D(hb, at[S] - hb.z * 0.55)
	out[BONE_HEAD] = h
	for s in 2:
		var x := -1.0 if s == 0 else 1.0
		out[BONE_EAR + s] = h * Transform3D(Basis(Vector3.RIGHT, v[EARS + s]) * Basis(Vector3.BACK, -x * v[EARS + s] * 0.5), Vector3(0.52 * x, 0.6, 0.35))
		var axis := Vector3(0.80 * x, 0.14, -1.0).normalized() # vers où l'œil regarde
		var eb := Basis.looking_at(axis)
		out[BONE_LID + s] = h * Transform3D(eb * Basis(Vector3.RIGHT, lerpf(0.0, 2.25, eyes)), Vector3(EYE.x * x, EYE.y, EYE.z))
	var frames := [_frame(at[CHEST], CHEST), _frame(at[HIP], HIP)]
	for leg in 4:
		var f: Transform3D = frames[leg / 2]
		var a := f * take(LEGS + leg * 9)
		var b := f * take(LEGS + leg * 9 + 3)
		var c := f * take(LEGS + leg * 9 + 6)
		out[BONE_LEG + leg * 3] = _along(a, b, f.basis.x)
		out[BONE_LEG + leg * 3 + 1] = _along(b, c, f.basis.x)
		out[BONE_LEG + leg * 3 + 2] = Transform3D(f.basis, c)
	for l in 2 * LAUZES:
		var i := WINGS + l * 15
		var f: Transform3D = frames[0]
		var p0 := f * take(i)
		var p1 := f * take(i + 3)
		var m0 := f * take(i + 6)
		var m1 := f * take(i + 9)
		var q0 := f * take(i + 12)
		out[BONE_WING + l * 2] = _plate(p0, p1, m0)
		out[BONE_WING + l * 2 + 1] = _plate(m0, m1, q0)
	out[BONE_GARDEN] = Transform3D(Basis.from_scale(Vector3.ONE * maxf(grown, 0.0001)), garden)
	return out


static func _along(a: Vector3, b: Vector3, side: Vector3) -> Transform3D:
	var y := a - b
	var n := y.normalized()
	var x := (side - n * side.dot(n)).normalized()
	return Transform3D(Basis(x, y, x.cross(n)), a)


## Repère d'une lauze : x le long du bord, z vers son bout, y son épaisseur.
static func _plate(a: Vector3, b: Vector3, c: Vector3) -> Transform3D:
	var x := b - a
	var z := c - a
	return Transform3D(Basis(x, z.cross(x).normalized(), z), a)
