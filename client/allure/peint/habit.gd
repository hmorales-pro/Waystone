extends RefCounted
## Le Passeur et les bêtes à la manière peinte : leurs maillages arrondis
## (normales douces, puis une division courbe de chaque face), une cape courte
## et une longue écharpe qui prend le vent, un repos moins raide. Affichage
## seulement : ni pivot, ni règle, ni réseau touchés.

const Betes := preload("res://client/allure/peint/betes.gd")
const COS_ARETE := 0.12 # au-delà de 83°, une arête reste vive (boucle, boîte)
const COURBURE := 0.62

var matiere: ShaderMaterial
var etoffe: ShaderMaterial
var _ronds := {} # maillage d'origine -> maillage arrondi


## Habille une fois ce qui apparaît, puis suit chaque image.
## `espece` : définition d'une bête (Animals), vide pour un Passeur.
func suivre(n: Node3D, parts: Array, passeur: bool, espece := {}) -> void:
	for e: Array in parts:
		var mi: MeshInstance3D = e[0]
		var piece: String = e[1]
		if passeur and piece.begins_with("tail_"):
			mi.visible = false # l'écharpe longue les remplace
			continue
		if mi.mesh != null and not mi.mesh.has_meta("rond"):
			mi.mesh = _rond(mi.mesh, piece, passeur, espece)
		if mi.material_override != matiere:
			mi.material_override = matiere
		mi.set_instance_shader_parameter("pied", n.global_position.y)
		mi.set_instance_shader_parameter("poil", 0.0 if passeur else 1.0)
	if passeur:
		_vetir(n)
		_detendre(n)


## Les bêtes d'une espèce vues de loin (AnimalFar) : la même silhouette ronde.
func de_loin(f: MultiMeshInstance3D) -> void:
	if f.material_override != matiere:
		f.material_override = matiere
		f.set_instance_shader_parameter("poil", 1.0)
		var m := Betes.silhouette(Animals.species(f.get("species_key")))
		if m != null:
			f.multimesh.mesh = m
	if f.visible:
		f.set_instance_shader_parameter("pied", f.multimesh.custom_aabb.get_center().y)


func _rond(m: Mesh, piece: String, passeur: bool, espece: Dictionary) -> Mesh:
	if _ronds.has(m):
		return _ronds[m]
	if not espece.is_empty():
		var sculpte: ArrayMesh = Betes.pieces(espece).get(piece)
		if sculpte != null:
			sculpte.set_meta("rond", true)
			_ronds[m] = sculpte
			return sculpte
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var col := PackedColorArray()
		if a[Mesh.ARRAY_COLOR] != null:
			col = a[Mesh.ARRAY_COLOR]
		var idx := PackedInt32Array()
		if a[Mesh.ARRAY_INDEX] != null:
			idx = a[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			for i in pos.size():
				idx.append(i)
		var p := PackedVector3Array()
		var c := PackedColorArray()
		for i in idx:
			var v := pos[i]
			if not passeur:
				v = _galbe(v, piece)
			p.append(v)
			c.append(col[i] if not col.is_empty() else Color.WHITE)
		_diviser(out, p, c)
	out.set_meta("rond", true)
	_ronds[m] = out
	return out


## Pattes galbées et corps plein, à partir des pièces de la bête.
static func _galbe(v: Vector3, piece: String) -> Vector3:
	if piece.begins_with("leg"):
		# Cuisse ronde mais fine, canon et sabot plus solides : pas d'entonnoir.
		var k := smoothstep(-0.34, -0.04, v.y)
		return Vector3(v.x * lerpf(1.40, 1.25, k), v.y, v.z * lerpf(1.42, 0.78, k))
	if piece == "body":
		return Vector3(v.x * 1.16, v.y, v.z)
	if piece == "head":
		return Vector3(v.x * 1.12, v.y, v.z)
	return v


static func _cle(p: Vector3) -> Vector3i:
	return Vector3i((p * 4000.0).round())


static func _diviser(out: ArrayMesh, p: PackedVector3Array, c: PackedColorArray) -> void:
	var faces := PackedVector3Array()
	var voisins := {}
	for i in range(0, p.size(), 3):
		var n := (p[i + 2] - p[i]).cross(p[i + 1] - p[i])
		faces.append(n)
		for k in 3:
			var q := _cle(p[i + k])
			if not voisins.has(q):
				voisins[q] = PackedInt32Array()
			voisins[q].append(i / 3)
	var nr := PackedVector3Array()
	for i in p.size():
		var f := faces[i / 3].normalized()
		var s := Vector3.ZERO
		for j: int in voisins[_cle(p[i])]:
			if faces[j].normalized().dot(f) > COS_ARETE:
				s += faces[j]
		nr.append(s.normalized() if s.length_squared() > 1e-14 else f)
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	for i in range(0, p.size(), 3):
		if faces[i / 3].length_squared() < 1e-14:
			continue
		var a := [p[i], p[i + 1], p[i + 2]]
		var n := [nr[i], nr[i + 1], nr[i + 2]]
		var k := [c[i], c[i + 1], c[i + 2]]
		for e in 3:
			var f := (e + 1) % 3
			var m: Vector3 = (a[e] + a[f]) * 0.5
			var pe: Vector3 = m - n[e] * (m - a[e]).dot(n[e])
			var pf: Vector3 = m - n[f] * (m - a[f]).dot(n[f])
			a.append(m.lerp((pe + pf) * 0.5, COURBURE))
			n.append((n[e] + n[f]).normalized())
			k.append((k[e] + k[f]) * 0.5)
		for t: Array in [[0, 3, 5], [3, 1, 4], [5, 4, 2], [3, 4, 5]]:
			for q: int in t:
				pos.append(a[q])
				nrm.append(n[q])
				col.append(k[q])
	if pos.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


# --- Cape et écharpe ----------------------------------------------------------------

func _vetir(n: Node3D) -> void:
	if n.has_meta("cape"):
		(n.get_meta("cape") as Node3D).visible = true
		return
	var dos: Node3D = n.get_pivot("spine")
	var c := Appearance.colors_of(n.appearance)
	var mi := MeshInstance3D.new()
	mi.name = "Cape"
	mi.mesh = _cape(c["coat"], c["scarf"])
	mi.material_override = etoffe
	mi.custom_aabb = AABB(Vector3(-1.5, -1.0, -1.5), Vector3(3.0, 2.4, 3.0))
	dos.add_child(mi)
	n.set_meta("cape", mi)


## Cape courte à capuche tombée, ouverte devant ; deux pans d'écharpe qui
## retombent dans le dos.
## UV : (travers, longueur) ; UV2 : (1 si écharpe, phase).
static func _cape(manteau: Color, echarpe: Color) -> ArrayMesh:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var pose := func(p: Vector3, n: Vector3, c: Color, u: Vector2, v: Vector2) -> void:
		pos.append(p)
		nrm.append(n)
		col.append(c)
		uv.append(u)
		uv2.append(v)
	var clair := manteau.lightened(0.06)
	var sombre := manteau.darkened(0.14)
	# Rangs : hauteur, rayon x, rayon z, décalage z, couleur.
	var rangs := [[0.455, 0.095, 0.085, 0.0], [0.41, 0.200, 0.140, 0.004], [0.34, 0.262, 0.180, 0.012], [0.20, 0.292, 0.212, 0.026],
		[0.04, 0.318, 0.245, 0.046], [-0.12, 0.345, 0.280, 0.070], [-0.20, 0.358, 0.298, 0.082]]
	const PANS := 14
	const OUVERT := 0.62 # demi-ouverture devant (rad)
	var grille: Array = []
	for i in rangs.size():
		var r: Array = rangs[i]
		var u := float(i) / (rangs.size() - 1)
		var rang: Array[Vector3] = []
		for k in PANS + 1:
			# Angle depuis le dos (+z) : la cape se ferme au cou, s'ouvre en bas.
			var t := lerpf(-1.0, 1.0, float(k) / PANS) * (PI - lerpf(0.12, OUVERT, u))
			var pli := 1.0 + 0.045 * u * cos(t * 6.0)
			var bas := -0.10 * u * maxf(cos(t), 0.0) # plus longue derrière
			rang.append(Vector3(sin(t) * r[1] * pli, r[0] + bas, cos(t) * r[2] * pli + r[3]))
		grille.append(rang)
	for i in rangs.size() - 1:
		for k in PANS:
			var q := [[i, k], [i, k + 1], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i + 1, k]]
			for v: Array in q:
				var a: int = v[0]
				var b: int = v[1]
				var g: Vector3 = grille[mini(a + 1, rangs.size() - 1)][b] - grille[maxi(a - 1, 0)][b]
				var h: Vector3 = grille[a][mini(b + 1, PANS)] - grille[a][maxi(b - 1, 0)]
				var n := g.cross(h).normalized()
				var p: Vector3 = grille[a][b]
				if n.dot(Vector3(p.x, 0.12, p.z)) < 0.0:
					n = -n
				var u := float(a) / (rangs.size() - 1)
				var c := clair.lerp(sombre, u)
				if i == rangs.size() - 2: # un galon net, tout en bas
					c = echarpe.lerp(manteau, 0.35).lightened(0.05)
				pose.call(p, n, c, Vector2(float(b) / PANS, u), Vector2(0.0, 0.0))
	# Capuche tombée : un bourrelet dans le dos.
	const G := 8
	for i in 5:
		for k in G:
			var pt := func(a: int, b: int) -> Vector3:
				var t := lerpf(-1.25, 1.25, float(a) / 5.0)
				var s := TAU * b / G
				var r := 0.062 * cos(t * 0.95) + 0.018
				var o := Vector3(sin(t) * 0.150, 0.425 - 0.035 * cos(t), cos(t) * 0.125 + 0.012)
				return o + Vector3(sin(t) * cos(s) * r, sin(s) * r * 0.85, cos(t) * cos(s) * r)
			var o0 := func(a: int) -> Vector3:
				var t := lerpf(-1.25, 1.25, float(a) / 5.0)
				return Vector3(sin(t) * 0.150, 0.425 - 0.035 * cos(t), cos(t) * 0.125 + 0.012)
			for v: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i + 1, k]]:
				var p: Vector3 = pt.call(v[0], v[1])
				pose.call(p, (p - o0.call(v[0])).normalized(), clair.lerp(manteau, 0.5), Vector2(0.5, 0.05), Vector2.ZERO)
	# Écharpe : deux pans souples, posés sur la cape par le shader (etoffe).
	const N := 14
	for e in 2:
		var ancre := Vector3(0.050 - 0.10 * e, 0.455, 0.115)
		for i in N:
			var a := Vector2(-1.0, float(i) / N)
			var b := Vector2(1.0, float(i) / N)
			var d := Vector2(-1.0, float(i + 1) / N)
			var f := Vector2(1.0, float(i + 1) / N)
			for u: Vector2 in [a, b, f, a, f, d]:
				pose.call(ancre, Vector3.UP, echarpe.lightened(0.08).lerp(echarpe.darkened(0.04), u.y), u, Vector2(1.0, float(e)))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# --- Repos ---------------------------------------------------------------------------

## Au repos : le poids sur une jambe, l'autre fléchie, une main près de la
## sangle, le regard un peu ailleurs. S'ajoute à la pose du jeu, qui la réécrit
## à chaque image.
const REPOS := {
	"hips": Vector3(0.0, 0.10, 0.055), "spine": Vector3(-0.03, -0.16, -0.085), "head": Vector3(0.02, 0.22, 0.05),
	"hip_l": Vector3(-0.02, 0.10, -0.06), "hip_r": Vector3(0.24, -0.16, 0.05), "knee_r": Vector3(-0.42, 0.0, 0.0),
	"shoulder_l": Vector3(0.10, 0.0, -0.05), "elbow_l": Vector3(0.28, 0.0, 0.0),
	"shoulder_r": Vector3(-0.10, 0.0, 0.10), "elbow_r": Vector3(0.36, 0.0, 0.0),
}


func _detendre(n: Node3D) -> void:
	if n.state != AvatarMotion.State.IDLE or n.current_emote() != "" or n.current_gesture() != 0:
		return
	var pose: Dictionary = n.get_meta("repos", {})
	for j: String in REPOS:
		var p: Node3D = n.get_pivot(j)
		if pose.has(j) and p.rotation.is_equal_approx(pose[j]):
			continue
		p.rotation += REPOS[j]
		pose[j] = p.rotation
	n.set_meta("repos", pose)
