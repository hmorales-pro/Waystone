class_name AllureOutils
extends RefCounted
## Petits outils communs aux allures : le chemin vers une pierre (tracé doux et
## ruban posé sur le sol montré), un filet de fumée, un vol d'oiseaux. Tout est
## fonction de la seed et des lieux ; rien n'est une règle du jeu.

const PAS := 2 # maille de la recherche du chemin (blocs)
const MARGE := 16 # blocs explorés autour du rectangle des deux bouts


## Chemin de `a` à `b` (points du monde posés sur le sol montré, un par bloc
## environ) qui évite l'eau et les pentes ; vide si aucun n'existe. Quelques
## millisecondes par dizaine de blocs : à appeler dans un thread ou au chargement.
static func sentier(shape: WorldShape, a: Vector3, b: Vector3) -> PackedVector3Array:
	var lo := Vector2i(floori(minf(a.x, b.x)) - MARGE, floori(minf(a.z, b.z)) - MARGE)
	var hi := Vector2i(ceili(maxf(a.x, b.x)) + MARGE, ceili(maxf(a.z, b.z)) + MARGE)
	var n := (hi - lo) / PAS + Vector2i.ONE
	var grille := AStarGrid2D.new()
	grille.region = Rect2i(Vector2i.ZERO, n)
	grille.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grille.update()
	for z in n.y:
		for x in n.x:
			var p := lo + Vector2i(x, z) * PAS
			var c := shape.column_f(p.x, p.y)
			if int(c.x) < WS.SEA_LEVEL:
				grille.set_point_solid(Vector2i(x, z))
				continue
			var h := c.x + c.w
			var dx := shape.column_f(p.x + PAS, p.y)
			var dz := shape.column_f(p.x, p.y + PAS)
			var pente := maxf(absf(dx.x + dx.w - h), absf(dz.x + dz.w - h)) / PAS
			grille.set_point_weight_scale(Vector2i(x, z), 1.0 + pente * pente * 14.0)
	var de := (Vector2i(floori(a.x), floori(a.z)) - lo) / PAS
	var vers := (Vector2i(floori(b.x), floori(b.z)) - lo) / PAS
	grille.set_point_solid(de, false)
	grille.set_point_solid(vers, false)
	var cases := grille.get_id_path(de, vers)
	if cases.size() < 2:
		return PackedVector3Array()
	var pts := PackedVector2Array([Vector2(a.x, a.z)])
	for i in range(2, cases.size() - 2, 3):
		pts.append(Vector2(lo + cases[i] * PAS) + Vector2(0.5, 0.5))
	pts.append(Vector2(b.x, b.z))
	for tour in 3: # coins arrondis (Chaikin)
		var q := PackedVector2Array([pts[0]])
		for i in pts.size() - 1:
			q.append(pts[i].lerp(pts[i + 1], 0.25))
			q.append(pts[i].lerp(pts[i + 1], 0.75))
		q.append(pts[-1])
		pts = q
	var out := PackedVector3Array()
	for p in pts:
		if out.is_empty() or Vector2(out[-1].x, out[-1].z).distance_to(p) > 0.7:
			out.append(Vector3(p.x, ReliefMesh.surface_y(shape, p.x, p.y), p.y))
	return out


## Point du rivage (posé sur le sol montré) le plus proche de `p` à `rayon`
## blocs au plus, ou NAN.
static func rivage(shape: WorldShape, p: Vector3, rayon: int) -> Vector3:
	var mieux := Vector3(NAN, 0, 0)
	var d2 := INF
	var cx := floori(p.x)
	var cz := floori(p.z)
	for z in range(-rayon, rayon + 1, 2):
		for x in range(-rayon, rayon + 1, 2):
			var d := x * x + z * z
			if d >= d2 or d > rayon * rayon:
				continue
			var h := shape.surface_height(cx + x, cz + z)
			if h == WS.SEA_LEVEL + 1:
				# Un vrai rivage : la mer s'ouvre derrière, pas une mare.
				var dir := Vector2(x, z).normalized()
				if shape.surface_height(cx + x + roundi(dir.x * 14.0), cz + z + roundi(dir.y * 14.0)) < WS.SEA_LEVEL - 2:
					d2 = d
					mieux = Vector3(cx + x + 0.5, h, cz + z + 0.5)
	return mieux


## Ruban de largeur `large` le long de `points`, posé sur le sol montré. UV : x
## en travers (-1 à 1), y longueur depuis le départ (blocs) ; UV2.x : 0 au
## départ, 1 à l'arrivée. Le matériau vient de l'allure.
static func ruban(shape: WorldShape, points: PackedVector3Array, large: float, dessus := 0.05) -> ArrayMesh:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var long_ := 0.0
	const TRAVERS := 5
	for i in points.size():
		var d := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var cote := Vector3(-d.z, 0, d.x).normalized()
		if i > 0:
			long_ += points[i].distance_to(points[i - 1])
		for k in TRAVERS:
			var t := float(k) / (TRAVERS - 1) * 2.0 - 1.0
			var p := points[i] + cote * t * large * 0.5
			p.y = ReliefMesh.surface_y(shape, p.x, p.z) + dessus
			pos.append(p)
			nrm.append(Vector3.UP)
			uv.append(Vector2(t, long_))
			uv2.append(Vector2(float(i) / maxi(points.size() - 1, 1), 0))
			if i > 0 and k > 0:
				var q := i * TRAVERS + k
				idx.append_array([q - TRAVERS - 1, q, q - TRAVERS, q - TRAVERS - 1, q - 1, q])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	if not pos.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Filet de fumée posé en `at` (monde) : un seul appel de dessin.
static func fumee(at: Vector3, hauteur := 4.5, bouffees := 14) -> MeshInstance3D:
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i in bouffees:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			pos.append(Vector3.ZERO)
			uv.append(c)
			uv2.append(Vector2(float(i) / bouffees, 0))
	var mi := _maille(pos, uv, uv2, preload("res://client/allure/fumee.gdshader"), {"hauteur": hauteur})
	mi.position = at
	mi.custom_aabb = AABB(Vector3(-hauteur, -0.5, -hauteur), Vector3(hauteur * 2, hauteur + 1.5, hauteur * 2))
	return mi


## Vol de `nombre` oiseaux qui tournent autour de `at`.
static func oiseaux(at: Vector3, nombre := 7, rayon := 22.0, taille := 1.0) -> MeshInstance3D:
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i in nombre:
		var k := float(i) / nombre
		for s: float in [-1.0, 1.0]:
			for p: Vector3 in [Vector3(0, 0, -0.16), Vector3(0, 0, 0.2), Vector3(0.62 * s, 0.10, 0.10)]:
				pos.append(p * taille)
				uv.append(Vector2.ZERO)
				uv2.append(Vector2(k, 1.0 if p.x != 0.0 else 0.0))
	var mi := _maille(pos, uv, uv2, preload("res://client/allure/oiseaux.gdshader"), {"rayon": rayon})
	mi.position = at
	mi.custom_aabb = AABB(Vector3(-rayon, -4, -rayon) * 1.4, Vector3(rayon * 2, 14, rayon * 2) * 1.4)
	return mi


## Maillage qui s'allège avec la distance (rangs choisis par Godot d'après
## l'erreur à l'écran ; voir GeometryInstance3D.lod_bias). Les bords ne bougent
## pas : deux pièces voisines restent jointes. Sans index, chaque sommet se
## désigne lui-même. Utilisable dans une tâche.
static func allegeable(tableaux: Array, format := 0) -> ImporterMesh:
	var a := tableaux.duplicate()
	if a[Mesh.ARRAY_INDEX] == null:
		var idx := PackedInt32Array()
		idx.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		for i in idx.size():
			idx[i] = i
		a[Mesh.ARRAY_INDEX] = idx
	var m := ImporterMesh.new()
	m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", format)
	m.generate_lods(60.0, 25.0, [])
	return m


static func _maille(pos: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, shader: Shader,
		parametres: Dictionary) -> MeshInstance3D:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Allure.matiere(shader, parametres)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
