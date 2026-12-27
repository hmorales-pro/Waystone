extends Node3D
## Grandes herbes peintes. Un seul semis de 16 × 16 blocs par niveau de détail,
## partagé par tous les carrés (tourné d'un quart de tour de l'un à l'autre) :
## le pied, la longueur et la couleur de chaque touffe se lisent dans la carte
## des hauteurs (carte.gd), dans le shader. Aucune ombre portée, aucun calcul
## par touffe sur le processeur.

const COTE := 16.0
var player: Node3D
var matiere: ShaderMaterial
var matiere_fleurs: ShaderMaterial
## Niveaux de détail, du plus proche au plus lointain : [touffes par carré, brins
## par touffe, pans par brin, début, fin (blocs), largeur d'un brin].
var niveaux: Array = [[1150, 6, 2, 0.0, 15.0, 0.030]]
var portee := Vector2(84.0, 102.0) # où les derniers brins s'effacent
var fleurs := 170 # par carré
var fleurs_loin := 30.0
var grandes := 24 # grandes fleurs par carré, en bouquets
var _semis: Array[MultiMesh] = []
var _semis_fleurs: MultiMesh
var _semis_grandes: MultiMesh
var matiere_grandes: ShaderMaterial
## Où était l'œil au dernier choix des rangs ; INF : à refaire.
var _choisi := Vector2.INF
const CHOIX_PAS := 1.0 # blocs
const BOUQUET := 6 # grandes fleurs par bouquet
var _carres := {} # Vector2i -> Node3D
var _centre := Vector2i(1 << 30, 0)
var _rayon := 104.0


func _ready() -> void:
	for n: Array in niveaux:
		_semis.append(_semer(_touffe(n[1], n[2], n[5]), n[0], 1.0))
	_semis_fleurs = _semer(_fleur(), fleurs, 7.0)
	_semis_grandes = _semer_bouquets(grande_fleur(), grandes)
	_rayon = portee.y + 2.0
	matiere.set_shader_parameter("portee", portee)
	matiere.set_shader_parameter("premier", niveaux[0][4])
	matiere_fleurs.set_shader_parameter("portee", fleurs_loin)
	matiere_grandes.set_shader_parameter("portee", fleurs_loin * 1.25)


static func _semer(mesh: Mesh, nombre: int, decalage: float) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = nombre
	mm.buffer = places(nombre, decalage)
	return mm


## Les touffes d'un carré, au format de MultiMesh.buffer : douze nombres pour la place,
## puis INSTANCE_CUSTOM (rang, trois hasards).
static func places(nombre: int, decalage: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71 + int(decalage)
	var tampon := PackedFloat32Array()
	for i in nombre:
		# Suite à faible écart : n'importe quel début de la suite est bien réparti.
		var x := fposmod(0.5 + (i + decalage) * 0.7548776662, 1.0) * COTE - COTE * 0.5
		var z := fposmod(0.5 + (i + decalage) * 0.5698402910, 1.0) * COTE - COTE * 0.5
		x += rng.randf_range(-0.12, 0.12)
		z += rng.randf_range(-0.12, 0.12)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.80, 1.25))
		tampon.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, 0.0, b.x.z, b.y.z, b.z.z, z,
			float(i) / nombre, rng.randf(), rng.randf(), rng.randf()])
	return tampon


## Grandes fleurs : par bouquets de BOUQUET, serrés autour d'un même point.
## INSTANCE_CUSTOM : rang du bouquet, trois hasards.
static func _semer_bouquets(mesh: Mesh, nombre: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = nombre
	var rng := RandomNumberGenerator.new()
	rng.seed = 211
	for i in nombre:
		var b := i / BOUQUET
		var c := Vector2(fposmod(0.5 + (b + 3) * 0.7548776662, 1.0), fposmod(0.5 + (b + 3) * 0.5698402910, 1.0)) * (COTE - 3.0) - Vector2.ONE * (COTE - 3.0) * 0.5
		var a := i * 2.39996 + rng.randf() * 0.8
		var r := 0.95 * sqrt((i % BOUQUET + 0.3) / BOUQUET)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.82, 1.2)),
			Vector3(c.x + cos(a) * r, 0.0, c.y + sin(a) * r)))
		mm.set_instance_custom_data(i, Color(float(b) * BOUQUET / maxi(nombre, 1), rng.randf(), rng.randf(), rng.randf()))
	return mm


## Grande fleur des prés, haute d'un bloc avant réduction : tige courbe, larges
## feuilles au pied, une corolle ouverte et un bouton. UV.x : 1 pétale, 0 tige
## et feuilles, 0,5 cœur ; UV.y : 0 au cœur ou au pied, 1 au bord.
static func grande_fleur() -> ArrayMesh:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var pose := func(v: Vector3, n: Vector3, u: Vector2) -> void:
		pos.append(v)
		nrm.append(n)
		uv.append(u)
		uv2.append(Vector2.ZERO)
	var tige: Array[Vector3] = [Vector3.ZERO, Vector3(0.05, 0.50, 0.0), Vector3(0.13, 0.93, 0.0)]
	for i in 2:
		for v: Vector3 in [tige[i] - Vector3(0, 0, 0.017), tige[i] + Vector3(0, 0, 0.017), tige[i + 1] + Vector3(0, 0.02, 0)]:
			pose.call(v, Vector3.UP, Vector2(0.0, v.y))
	for k in 4: # feuilles : longues, larges, arquées
		var t := TAU * k / 4.0 + 0.5
		var d := Vector3(cos(t), 0, sin(t))
		var c := Vector3(-d.z, 0, d.x) * 0.062
		var m := d * 0.17 + Vector3(0, 0.27 - 0.05 * (k % 2), 0)
		var b := d * 0.42 + Vector3(0, 0.19 + 0.09 * (k % 2), 0)
		for v: Vector3 in [Vector3.ZERO, m - c, m + c, m - c, b, m + c]:
			pose.call(v, (Vector3.UP + d * 0.3).normalized(), Vector2(0.0, v.y))
	# La corolle, un peu tournée vers le ciel et vers celui qui passe.
	var axe := Vector3(0.45, 0.88, 0.10).normalized()
	var x := axe.cross(Vector3.FORWARD).normalized()
	var z := axe.cross(x).normalized()
	var o := tige[2]
	const R := 0.150
	for k in 6:
		var t := TAU * k / 6.0
		var d := (x * cos(t) + z * sin(t)) * 0.92 + axe * 0.36
		var g := (x * cos(t - 0.47) + z * sin(t - 0.47)) * 0.76 + axe * 0.21
		var e := (x * cos(t + 0.47) + z * sin(t + 0.47)) * 0.76 + axe * 0.21
		for v: Array in [[o, 0.0], [o + g * R, 0.75], [o + d * R, 1.0], [o, 0.0], [o + d * R, 1.0], [o + e * R, 0.75]]:
			pose.call(v[0], (axe + d * 0.25).normalized(), Vector2(1.0, v[1]))
	for k in 5:
		var t := TAU * k / 5.0
		var t1 := TAU * (k + 1) / 5.0
		for v: Vector3 in [o + axe * 0.055, o + (x * cos(t) + z * sin(t)) * 0.048 + axe * 0.012, o + (x * cos(t1) + z * sin(t1)) * 0.048 + axe * 0.012]:
			pose.call(v, axe, Vector2(0.5, 1.0))
	# Un bouton, plus bas, sur sa petite tige.
	var p := tige[1]
	var q := Vector3(-0.10, 0.74, 0.06)
	for v: Vector3 in [p - Vector3(0, 0, 0.016), p + Vector3(0, 0, 0.016), q + Vector3(0, 0.02, 0)]:
		pose.call(v, Vector3.UP, Vector2(0.0, v.y))
	for k in 3:
		var d := Vector3(cos(TAU * k / 3.0), 0.0, sin(TAU * k / 3.0))
		var e := Vector3(cos(TAU * (k + 1) / 3.0), 0.0, sin(TAU * (k + 1) / 3.0))
		# Un calice vert, dont seul le bout montre la couleur de la fleur.
		for v: Array in [[q - Vector3(0, 0.02, 0), 0.0], [q + d * 0.027 + Vector3(0, 0.035, 0), 0.0], [q + e * 0.027 + Vector3(0, 0.035, 0), 0.0],
				[q + d * 0.027 + Vector3(0, 0.035, 0), 0.0], [q + Vector3(0, 0.085, 0), 1.0], [q + e * 0.027 + Vector3(0, 0.035, 0), 0.0]]:
			pose.call(v[0], (Vector3.UP + d).normalized(), Vector2(v[1], 0.8))
	return _maille(pos, nrm, uv, uv2)


## Touffe de brins courbes, effilés. UV : hasard du brin, hauteur ; UV2 : pied
## du brin (x, z) dans la touffe.
static func _touffe(brins: int, pans: int, large: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19 + brins * 7 + pans
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in brins:
		var t := TAU * (k + rng.randf() * 0.7) / brins
		var d := Vector3(cos(t), 0.0, sin(t))
		var cote := Vector3(-d.z, 0.0, d.x)
		var pied := d * rng.randf_range(0.03, 0.24)
		var h := rng.randf_range(0.62, 1.12)
		var courbe := rng.randf_range(0.18, 0.55)
		var l := large * rng.randf_range(0.8, 1.25)
		var g := rng.randf()
		var o := pos.size()
		for i in pans + 1:
			var u := float(i) / pans
			var c := pied + Vector3.UP * h * (u - 0.16 * u * u) + d * courbe * u * u * h
			var demi := l * (1.0 - u * 0.42) if i < pans else 0.0
			for s: float in ([-1.0, 1.0] if i < pans else [0.0]):
				pos.append(c + cote * demi * s)
				nrm.append((Vector3.UP + d * 0.35).normalized())
				uv.append(Vector2(g, u))
				uv2.append(Vector2(pied.x, pied.z))
		if pans == 2:
			idx.append_array([o, o + 1, o + 3, o, o + 3, o + 2, o + 2, o + 3, o + 4])
		else:
			idx.append_array([o, o + 1, o + 2])
	return _maille(pos, nrm, uv, uv2, idx)


## Petite fleur ronde sur sa tige. UV.x : 1 pétale, 0 tige, 0,5 cœur.
static func _fleur() -> ArrayMesh:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var n := Vector3.UP
	for v: Vector3 in [Vector3(-0.012, 0, 0), Vector3(0.012, 0, 0), Vector3(0, 1.0, 0)]:
		pos.append(v)
		nrm.append(n)
		uv.append(Vector2(0.0, v.y))
		uv2.append(Vector2.ZERO)
	var r := 0.052
	for k in 5:
		var t := TAU * k / 5.0
		var d := Vector3(cos(t) * 0.92, 0.62, sin(t) * 0.92)
		var g := Vector3(cos(t - 0.55), 0.34, sin(t - 0.55))
		var e := Vector3(cos(t + 0.55), 0.34, sin(t + 0.55))
		var o := Vector3(0, 1.0, 0)
		for v: Vector3 in [o, o + g * r * 0.72, o + d * r, o, o + d * r, o + e * r * 0.72]:
			pos.append(v)
			nrm.append((Vector3.UP + Vector3(d.x, 0, d.z) * 0.3).normalized())
			uv.append(Vector2(1.0, (v - o).length() / r))
			uv2.append(Vector2.ZERO)
	for k in 5: # cœur bombé
		var t := TAU * k / 5.0
		var t1 := TAU * (k + 1) / 5.0
		var o := Vector3(0, 1.045, 0)
		for v: Vector3 in [o, o + Vector3(cos(t), -0.9, sin(t)) * 0.020, o + Vector3(cos(t1), -0.9, sin(t1)) * 0.020]:
			pos.append(v)
			nrm.append(n)
			uv.append(Vector2(0.5, 1.0))
			uv2.append(Vector2.ZERO)
	return _maille(pos, nrm, uv, uv2)


static func _maille(pos: PackedVector3Array, nrm: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array,
		idx := PackedInt32Array()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	if not idx.is_empty():
		a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var at := Vector2(player.global_position.x, player.global_position.z)
	var c := Vector2i(floori(at.x / COTE), floori(at.y / COTE))
	if c == _centre:
		return
	_centre = c
	var n := ceili(_rayon / COTE)
	var voulu := {}
	for z in range(-n, n + 1):
		for x in range(-n, n + 1):
			if Vector2(x, z).length() * COTE <= _rayon + COTE * 0.5:
				voulu[c + Vector2i(x, z)] = true
	for k: Vector2i in _carres.keys():
		if not voulu.has(k):
			_carres[k].queue_free()
			_carres.erase(k)
	for k: Vector2i in voulu:
		if not _carres.has(k):
			_carres[k] = _carre(k)
	_choisi = Vector2.INF


func _carre(k: Vector2i) -> Node3D:
	var node := Node3D.new()
	node.position = Vector3((k.x + 0.5) * COTE, WS.SEA_LEVEL, (k.y + 0.5) * COTE)
	node.rotation.y = float(posmod(k.x * 3 + k.y * 7, 4)) * PI * 0.5
	add_child(node)
	for i in niveaux.size():
		_instance(node, _semis[i], matiere, niveaux[i][3], niveaux[i][4], i)
	_instance(node, _semis_fleurs, matiere_fleurs, 0.0, fleurs_loin, -1)
	_instance(node, _semis_grandes, matiere_grandes, 0.0, fleurs_loin * 1.25, -1)
	return node


func _instance(node: Node3D, mm: MultiMesh, mat: Material, de: float, a: float, niveau: int) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Le relief va loin au-dessus et au-dessous du nœud : boîte haute.
	mi.custom_aabb = AABB(Vector3(-COTE * 0.5 - 1.0, -4.0, -COTE * 0.5 - 1.0), Vector3(COTE + 2.0, 90.0, COTE + 2.0))
	mi.set_meta("plage", Vector2(de, a))
	mi.set_instance_shader_parameter("niveau", float(niveau))
	node.add_child(mi)


## Le niveau de chaque carré suit la distance à plat (la boîte haute fausserait
## visibility_range). Rien à refaire tant que l'œil ne s'est pas éloigné d'un bloc.
func ajuster(oeil: Vector3) -> void:
	var ici := Vector2(oeil.x, oeil.z)
	if _choisi != Vector2.INF and ici.distance_squared_to(_choisi) < CHOIX_PAS * CHOIX_PAS:
		return
	_choisi = ici
	for k: Vector2i in _carres:
		var n: Node3D = _carres[k]
		var d := Vector2(n.position.x - oeil.x, n.position.z - oeil.z).length()
		for mi: MultiMeshInstance3D in n.get_children():
			var p: Vector2 = mi.get_meta("plage")
			mi.visible = d >= p.x and d < p.y
