extends Node3D
## La vie sous l'eau : herbiers et grandes algues que la houle couche, bouquets de
## coraux, d'éponges et de galets, poussières, bulles et rayons. Des jardins ici, du
## sable nu là : carte.gd le dit (jardin), à partir de la seed, et le shader y lit la
## place et le pied de chaque brin, comme pour la prairie. Un carré sans jardin n'a pas
## de nœud : loin de l'eau, rien ne se calcule et rien ne se dessine.
## Décor sans collision ni visée, jamais dans le monde ni dans la sauvegarde.

const Prairie := preload("res://client/allure/peint/prairie.gd")
const Roches := preload("res://client/allure/peint/roches.gd")
const Carte := preload("res://client/allure/peint/carte.gd")
const COTE := 16.0
const QUART := COTE / 2.0 # l'herbe se dessine par quarts de carré : serrée tout près, et là seulement
const HERBE_MIN := 0.10 # densité sous laquelle un carré n'a pas d'herbier
const HAUTE_MIN := 0.45 # … pas de grandes algues
const MASSIF_MIN := 0.16
const VU_DU_BORD := 0.75 # part de la portée gardée quand l'œil est hors de l'eau
const DU_BORD := 0.6 # part de ce qui pousse que l'on dessine quand l'œil est hors de l'eau : le fond peint fait le reste
const SECOND := 0.55 # portée du second bouquet d'un carré, sous l'eau seulement : les massifs pèsent le plus
const CHOIX_PAS := 1.0
const RELAIS := 3.7 + CHOIX_PAS # blocs où deux rangs d'herbier se dessinent ensemble (fond.gdshader : relais)
const NENUPHARS := 40 # par carré d'eau douce, par groupes de quatre
const PEAU: Array[Color] = [Color("e8735c"), Color("f0a24e"), Color("f2dcb4"), Color("a4557c"), Color("4f9b98"), Color("e9b6a0")]
const GALETS: Array[Color] = [Color("cdbfae"), Color("9d9a94"), Color("e0d0b8"), Color("b59c84"), Color("8f9a9c")]

var carte: Node
var player: Node3D
var herbier: Array = []
var laminaires := 8
var massifs := 8
var portee := Vector2(26.0, 36.0)
var grains := 60
var rayons := 6
var matiere_herbe: ShaderMaterial
var matiere_grande: ShaderMaterial
var matiere_massif: ShaderMaterial
var matiere_second: ShaderMaterial # la même, de moins loin
var matiere_galets: ShaderMaterial
var matiere_nenuphar: ShaderMaterial
var matiere_grain: Material
var matiere_rayon: Material
var dans_l_eau := false
var _semis: Array[MultiMesh] = []
var _semis_grandes: MultiMesh
var _semis_massifs: Array[MultiMesh] = []
var _semis_nenuphars: MultiMesh
var _jardins := {} # Vector2i -> Vector3 : ceux de la carte (carte.gd)
var _carres := {} # Vector2i -> Node3D : ceux à portée, et pas un de plus
var _choisi := Vector3.INF
var _nuages: Array[MultiMeshInstance3D] = [] # poussières et rayons : sous l'eau seulement


func _ready() -> void:
	for n: Array in herbier:
		_semis.append(_semer_quart(_ruban(n[1], n[2], n[5]), int(n[0]) / 4))
	_semis_grandes = _semer_par_touffes(_ruban(6, 8, 0.095, true), laminaires, 4, 0.9)
	for k in 4:
		_semis_massifs.append(_semer_par_touffes(bouquet(k), massifs, 3, 2.4))
	_eclaircir(dans_l_eau)
	_semis_nenuphars = _semer_par_touffes(nenuphar(), NENUPHARS, 4, 1.7)
	for m: ShaderMaterial in [matiere_herbe, matiere_grande, matiere_massif, matiere_nenuphar]:
		m.set_shader_parameter("portee", portee)
	for m: ShaderMaterial in [matiere_second, matiere_galets]:
		m.set_shader_parameter("portee", portee * SECOND)
	if grains > 0:
		matiere_grain.render_priority = 1
		_nuages.append(_nuage(_carre_plat(Vector2.ZERO), grains, matiere_grain))
	if rayons > 0:
		matiere_rayon.render_priority = 1 # par-dessus la surface vue du dessous
		_nuages.append(_nuage(_carre_plat(Vector2(0.5, 0.5)), rayons, matiere_rayon))
	carte.refaite.connect(_revoir)
	if carte.coin.x != 1 << 30:
		_revoir()


## La carte est neuve : ce qui a changé s'en va, ajuster() refait ce qui est à portée.
func _revoir() -> void:
	_jardins = carte._out.get("jardins", {})
	_garder(func(k: Vector2i) -> bool: return _jardins.has(k) and _carres[k].get_meta("jardin") == _jardins[k] and _carres[k].get_meta("quarts") == _quarts(k))
	_choisi = Vector3.INF


func _garder(lequel: Callable) -> void:
	for k: Vector2i in _carres.keys():
		if not lequel.call(k):
			_carres[k].queue_free()
			_carres.erase(k)


## Les carrés à portée de `oeil` ont leurs nœuds ; les autres n'en ont pas.
func _garnir(oeil: Vector3) -> void:
	var c := Vector2i(floori(oeil.x / COTE), floori(oeil.z / COTE))
	var r := ceili(portee.y / COTE)
	_garder(func(k: Vector2i) -> bool: return maxi(absi(k.x - c.x), absi(k.y - c.y)) <= r + 1)
	for z in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var k := Vector2i(x, z)
			if _jardins.has(k) and not _carres.has(k):
				_carres[k] = _carre(k, _jardins[k])


## `j` : le plus dense du carré (herbier, massifs), et 1 s'il a de l'eau douce.
func _carre(k: Vector2i, j: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = Vector3((k.x + 0.5) * COTE, WS.SEA_LEVEL, (k.y + 0.5) * COTE)
	node.rotation.y = float(posmod(k.x * 5 + k.y * 3, 4)) * PI * 0.5
	var quarts := _quarts(k)
	node.set_meta("jardin", j)
	node.set_meta("quarts", quarts)
	add_child(node)
	var h := WorldFeatures.hash2(311, k.x, k.y)
	if j.x > HERBE_MIN:
		for q in 4:
			if quarts & (1 << q) == 0:
				continue
			var ou := node.basis.inverse() * Vector3((q & 1) - 0.5, 0.0, (q >> 1) - 0.5) * QUART
			for i in herbier.size():
				var mi := _instance(node, _semis[i], matiere_herbe, herbier[i][3], herbier[i][4], QUART)
				mi.position = ou
				mi.rotation.y = float((h >> (8 + q * 2)) & 3) * PI * 0.5
				mi.set_meta("rang", i)
				var c := node.transform * ou
				# Du bord, le second rang tient aussi la place du premier (ajuster) : -.
				mi.set_instance_shader_parameter(&"relais", Vector4(c.x, c.z, -herbier[i][3] if i == 1 else herbier[i][3], herbier[i][4] if i + 1 < herbier.size() else 1.0e6))
	if j.x > HAUTE_MIN:
		_instance(node, _semis_grandes, matiere_grande, 0.0, portee.y)
	if j.z > 0.5 and j.x > HERBE_MIN:
		_instance(node, _semis_nenuphars, matiere_nenuphar, 0.0, portee.y).set_meta("flotte", true)
	if j.y > MASSIF_MIN:
		# Deux bouquets par carré : des galets presque partout, et des coraux.
		_instance(node, _semis_massifs[h % 3], matiere_massif, 0.0, portee.y)
		_instance(node, _semis_massifs[3] if h & 0x100 else _semis_massifs[(h + 1) % 3], matiere_galets if h & 0x100 else matiere_second, 0.0, portee.y * SECOND).set_meta("second", j.z > 0.5) # vrai : une mare, dont on voit le fond du bord
	return node


## Les quarts du carré `k` où pousse de l'herbe, un bit chacun ; hors de la carte, on ne
## sait pas : comme s'il y en avait.
func _quarts(k: Vector2i) -> int:
	var out := 0
	for i in 64:
		var p := Vector2i(i % 8, i / 8) * 2 + k * int(COTE) - (carte.coin as Vector2i)
		if p.x < 0 or p.y < 0 or p.x >= Carte.COTE or p.y >= Carte.COTE or Carte.herbier(carte._image.get_pixel(p.x, p.y)) > HERBE_MIN:
			out |= 1 << ((i % 8) / 4 + (i / 32) * 2)
	return out


func _instance(node: Node3D, mm: MultiMesh, mat: Material, de: float, a: float, cote := COTE) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-cote * 0.5 - 1.0, -23.0, -cote * 0.5 - 1.0), Vector3(cote + 2.0, 23.5, cote + 2.0))
	mi.set_meta("plage", Vector2(de, a))
	node.add_child(mi)
	return mi


func _nuage(mesh: Mesh, nombre: int, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = nombre
	for i in nombre:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(fposmod(i * 0.7549, 1.0), fposmod(i * 0.5698, 1.0), fposmod(i * 0.3247, 1.0), fposmod(i * 0.6180, 1.0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-WS.WORLD_SIZE, 0, -WS.WORLD_SIZE), Vector3(WS.WORLD_SIZE * 3, 200, WS.WORLD_SIZE * 3))
	mi.visible = false
	add_child(mi)
	return mi


## Le niveau de chaque carré, par sa distance à plat ; rien tant que l'œil ne bouge pas.
func ajuster(oeil: Vector3, dedans: bool) -> void:
	if dedans != dans_l_eau:
		dans_l_eau = dedans
		_eclaircir(dedans)
		_choisi = Vector3.INF
		for n in _nuages:
			n.visible = dedans
	if (_jardins.is_empty() and _carres.is_empty()) or (_choisi != Vector3.INF and oeil.distance_squared_to(_choisi) < CHOIX_PAS * CHOIX_PAS):
		return
	_choisi = oeil
	_garnir(oeil)
	var part := 1.0 if dedans else VU_DU_BORD
	for k: Vector2i in _carres:
		var n: Node3D = _carres[k]
		var d := Vector2(maxf(absf(n.position.x - oeil.x) - COTE * 0.5, 0.0), maxf(absf(n.position.z - oeil.z) - COTE * 0.5, 0.0)).length()
		n.visible = d < portee.y
		if n.visible:
			for mi: MultiMeshInstance3D in n.get_children():
				var p: Vector2 = mi.get_meta("plage")
				var m := Vector2(n.position.x - oeil.x, n.position.z - oeil.z).length()
				if mi.has_meta("rang"):
					var milieu := n.transform * mi.position
					m = Vector2(milieu.x - oeil.x, milieu.z - oeil.z).length()
					if not dedans and herbier.size() > 1: # l'eau brouille tout : le rang d'après suffit, de plus près
						p = Vector2(p.y, 0.0) if mi.get_meta("rang") == 0 else (Vector2(0.0, p.y) if mi.get_meta("rang") == 1 else p)
					p.x -= RELAIS
				if mi.has_meta("second"):
					mi.visible = (dedans or mi.get_meta("second")) and d < p.y
					continue
				mi.visible = m >= p.x and (m < p.y or p.y >= portee.y - 0.5) and (d < portee.y * part or mi.has_meta("flotte"))


## Du bord, une part seulement de chaque semis : les premières touffes sont déjà bien
## réparties. Les nénuphars, eux, flottent : tous.
func _eclaircir(dedans: bool) -> void:
	for mm: MultiMesh in _semis + _semis_massifs + [_semis_grandes]:
		mm.visible_instance_count = -1 if dedans else ceili(mm.instance_count * DU_BORD)


## Vrai s'il n'y a rien à montrer autour.
func vide() -> bool:
	return _carres.is_empty()


# --- Formes ----------------------------------------------------------------------

## Touffe de rubans : larges au milieu, arrondis au bout. UV : hasard, hauteur ; UV2 : pied.
static func _ruban(brins: int, pans: int, large: float, ondes := false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 101 + brins * 7 + pans
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in brins:
		var t := TAU * (k + rng.randf() * 0.8) / brins
		var d := Vector3(cos(t), 0.0, sin(t))
		var cote := Vector3(-d.z, 0.0, d.x).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7))
		var pied := d * rng.randf_range(0.05, 0.48)
		var h := rng.randf_range(0.55, 1.0)
		var penche := rng.randf_range(0.06, 0.26)
		var g := rng.randf()
		var o := pos.size()
		for i in pans + 1:
			var u := float(i) / pans
			var c := pied + Vector3.UP * h * u + d * penche * u * u
			var demi := large * 0.5 * (0.12 + 1.20 * sin(PI * minf(u * 0.85 + 0.06, 1.0)) if pans > 1 else 1.0) if i < pans else 0.0
			if ondes and i < pans:
				demi *= 1.0 + 0.25 * sin(u * 23.0 + k)
			for s: float in ([-1.0, 1.0] if i < pans else [0.0]):
				pos.append(c + cote * demi * s)
				nrm.append((Vector3.UP * 0.6 + d + cote * s * 0.5).normalized())
				uv.append(Vector2(g, u))
				uv2.append(Vector2(pied.x, pied.z))
		for i in pans - 1:
			var b := o + i * 2
			idx.append_array([b, b + 1, b + 3, b, b + 3, b + 2])
		var e := o + (pans - 1) * 2
		idx.append_array([e, e + 1, e + 2])
	return Prairie._maille(pos, nrm, uv, uv2, idx)


## `nombre` touffes sur un quart de carré, comme celles d'un pré.
static func _semer_quart(mesh: Mesh, nombre: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = nombre
	var tampon := Prairie.places(nombre, 13.0)
	for i in nombre:
		tampon[i * 16 + 3] *= QUART / COTE
		tampon[i * 16 + 11] *= QUART / COTE
	mm.buffer = tampon
	return mm


## Semis d'un carré par groupes de `par`, serrés dans `rayon` blocs.
static func _semer_par_touffes(mesh: Mesh, nombre: int, par: int, rayon: float) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = nombre
	var rng := RandomNumberGenerator.new()
	rng.seed = 307 + par
	for i in nombre:
		var b := i / par
		var c := Vector2(fposmod(0.5 + (b + 5) * 0.7548776662, 1.0), fposmod(0.5 + (b + 5) * 0.5698402910, 1.0)) * (COTE - 2.0) - Vector2.ONE * (COTE - 2.0) * 0.5
		var r := Vector2.from_angle(i * 2.39996 + rng.randf()) * rayon * sqrt((i % par + 0.2) / par)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.78, 1.25)), Vector3(c.x + r.x, 0.0, c.y + r.y)))
		mm.set_instance_custom_data(i, Color(float(b) * par / maxi(nombre, 1), rng.randf(), rng.randf(), rng.randf()))
	return mm


static func _carre_plat(milieu: Vector2) -> ArrayMesh:
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		pos.append(Vector3(c.x - 0.5, c.y - 0.5, 0.0) if milieu == Vector2.ZERO else Vector3(c.x, c.y, 0.0))
		uv.append(c)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Quatre bouquets : corail à branches, éponges, éventail, galets et étoiles de mer.
static func bouquet(sorte: int) -> ArrayMesh:
	var a := ArbreMesh.new(400 + sorte * 13)
	match sorte:
		0:
			_corail(a, Vector3(0, 0, 0), 0.95, PEAU[0], 6)
			_corail(a, Vector3(0.62, 0, 0.30), 0.55, PEAU[1], 4)
			_boule(a, Vector3(-0.50, 0.10, 0.34), Vector3(0.34, 0.22, 0.30), PEAU[5])
			_galet(a, Vector3(-0.28, 0.0, -0.52), 0.20, 1)
			_galet(a, Vector3(0.30, 0.0, -0.44), 0.13, 2)
		1:
			for e: Array in [[0.0, 0.0, 0.78, 0.15], [0.27, 0.10, 0.54, 0.12], [-0.22, 0.17, 0.60, 0.125], [0.05, -0.27, 0.40, 0.11]]:
				_eponge(a, Vector3(e[0], 0, e[1]), e[2], e[3], PEAU[4])
			_boule(a, Vector3(0.66, 0.08, -0.20), Vector3(0.36, 0.26, 0.33), PEAU[1])
			_eponge(a, Vector3(-0.62, 0, -0.30), 0.30, 0.13, PEAU[2])
			_eponge(a, Vector3(-0.44, 0, -0.50), 0.22, 0.10, PEAU[2])
			_galet(a, Vector3(0.34, 0.0, 0.56), 0.17, 0)
		2:
			_eventail(a, Vector3.ZERO, 0.95, PEAU[3])
			_eventail(a, Vector3(0.50, 0, 0.28), 0.55, PEAU[0])
			_boule(a, Vector3(-0.46, 0.06, 0.30), Vector3(0.27, 0.19, 0.27), PEAU[2])
			_etoile(a, Vector3(0.36, 0.05, -0.50), 0.20, PEAU[1])
			_galet(a, Vector3(-0.50, 0.0, -0.30), 0.16, 3)
		_:
			for e: Array in [[0.0, 0.0, 0.34], [0.46, 0.16, 0.22], [-0.38, 0.30, 0.17], [0.12, 0.48, 0.13], [-0.30, -0.34, 0.24], [0.38, -0.36, 0.11], [-0.62, 0.02, 0.09]]:
				_galet(a, Vector3(e[0], 0, e[1]), e[2], int(absf(e[0]) * 17.0))
			_etoile(a, Vector3(0.62, 0.04, -0.12), 0.17, PEAU[0])
	return a.maillage()


## Corail à branches rondes, aux bouts plus clairs.
static func _corail(a: ArbreMesh, o: Vector3, h: float, c: Color, branches: int) -> void:
	for k in branches:
		var t := TAU * (k + a.rng.randf() * 0.5) / branches
		var d := Vector3(cos(t), 0, sin(t))
		var l := h * a.rng.randf_range(0.72, 1.05)
		var coude := o + d * l * 0.24 + Vector3(0, l * 0.42, 0)
		var bout := coude + d * l * a.rng.randf_range(0.10, 0.24) + Vector3(0, l * 0.52, 0)
		_branche(a, [o - Vector3(0, 0.08, 0), coude, bout], [0.085 * h, 0.066 * h, 0.050 * h], c)
		var f := d.rotated(Vector3.UP, 1.1 if k % 2 == 0 else -1.1)
		_branche(a, [coude, coude + f * l * 0.17 + Vector3(0, l * 0.18, 0), coude + f * l * 0.22 + Vector3(0, l * 0.38, 0)], [0.056 * h, 0.048 * h, 0.040 * h], c)


## Tige à bout rond, qui s'éclaircit vers le haut.
static func _branche(a: ArbreMesh, pts: Array, rs: Array, c: Color) -> void:
	var points: Array[Vector3] = []
	var rayons: Array[float] = []
	for i in pts.size():
		points.append(pts[i])
		rayons.append(rs[i])
	var vers: Vector3 = (points[-1] - points[-2]).normalized()
	points.append(points[-1] + vers * rayons[-1] * 0.8)
	rayons.append(rayons[-1] * 0.45)
	var n := a.pos.size()
	a.tige(points, rayons, 5, c)
	var bas := points[0].y
	var clair := c.lerp(Color("fff0d8"), 0.62).srgb_to_linear()
	for i in range(n, a.col.size()):
		var u := clampf((a.pos[i].y - bas) / maxf(points[-1].y - bas, 0.01), 0.0, 1.0)
		var k := a.col[i].lerp(clair, smoothstep(0.55, 1.0, u) * 0.75)
		a.col[i] = Color(k.r, k.g, k.b, 0.0)


## Éponge en tuyau, évasée, creuse.
static func _eponge(a: ArbreMesh, o: Vector3, h: float, r: float, c: Color) -> void:
	var penche := Vector3(a.rng.randf_range(-0.12, 0.12), 0, a.rng.randf_range(-0.12, 0.12)) * h
	a.tige([o - Vector3(0, 0.08, 0), o + Vector3(0, h * 0.35, 0) + penche * 0.3, o + Vector3(0, h * 0.85, 0) + penche, o + Vector3(0, h, 0) + penche * 1.15, o + Vector3(0, h * 0.97, 0) + penche * 1.15],
		[r * 0.72, r * 0.86, r * 1.06, r * 0.96, r * 0.62], 8, c)
	var noir := c.darkened(0.62).srgb_to_linear()
	noir.a = 0.0
	var m := o + Vector3(0, h * 0.90, 0) + penche * 1.15
	for k in 8:
		var t0 := TAU * k / 8.0
		var t1 := TAU * (k + 1) / 8.0
		for v: Vector3 in [m, m + Vector3(cos(t1), 0, sin(t1)) * r * 0.70, m + Vector3(cos(t0), 0, sin(t0)) * r * 0.70]:
			a._sommet(v + Vector3(0, h * 0.05, 0), Vector3.UP, noir, Vector2.ZERO)


## Éventail de mer : un plan de branches fines, souple.
static func _eventail(a: ArbreMesh, o: Vector3, h: float, c: Color) -> void:
	var tour := a.rng.randf() * PI
	var x := Vector3(cos(tour), 0, sin(tour))
	var n := a.pos.size()
	for k in 7:
		var t := lerpf(-1.05, 1.05, k / 6.0)
		var l := h * (1.0 - 0.22 * absf(t))
		var pts: Array[Vector3] = [o - Vector3(0, 0.06, 0), o + (x * sin(t * 0.55) + Vector3.UP * cos(t * 0.55)) * l * 0.42, o + (x * sin(t * 0.85) + Vector3.UP * cos(t * 0.85)) * l * 0.80, o + (x * sin(t) + Vector3.UP * cos(t)) * l]
		a.tige(pts, [0.040 * h, 0.030 * h, 0.022 * h, 0.014 * h], 4, c)
	for e: Array in [[0.46, 0.55], [0.66, 0.72], [0.86, 0.90]]: # la trame
		var arc: Array[Vector3] = []
		var rs: Array[float] = []
		for k in 9:
			var t := lerpf(-1.0, 1.0, k / 8.0) * float(e[1])
			arc.append(o + (x * sin(t) + Vector3.UP * cos(t)) * h * float(e[0]) * (1.0 - 0.12 * absf(t)))
			rs.append(0.014 * h)
		a.tige(arc, rs, 3, c.lightened(0.18))
	for i in range(n, a.col.size()):
		a.col[i].a = 1.0


## Trois feuilles de nénuphar, dont une avec sa fleur.
static func nenuphar() -> ArrayMesh:
	var a := ArbreMesh.new(77)
	var verts: Array[Color] = [Color("6f9f4e"), Color("84b25a"), Color("5b8c4a")]
	for i in 3:
		var o: Vector3 = [Vector3.ZERO, Vector3(0.52, 0.004, 0.20), Vector3(-0.16, 0.006, 0.50)][i]
		var r: float = [0.34, 0.24, 0.20][i]
		var tour: float = [0.3, 2.6, 4.9][i]
		var c := verts[i].srgb_to_linear()
		c.a = 0.0
		var bord := verts[i].lightened(0.16).srgb_to_linear()
		bord.a = 0.0
		for k in 10: # l'échancrure : un onzième du tour
			var t0 := tour + TAU * (k + 0.5) / 11.0
			var t1 := tour + TAU * (k + 1.5) / 11.0
			var p0 := o + Vector3(cos(t0) * r, 0.016, sin(t0) * r)
			var p1 := o + Vector3(cos(t1) * r, 0.016, sin(t1) * r)
			a._sommet(o, Vector3.UP, c, Vector2.ZERO)
			a._sommet(p0, Vector3(cos(t0) * 0.2, 1, sin(t0) * 0.2).normalized(), bord, Vector2.ZERO)
			a._sommet(p1, Vector3(cos(t1) * 0.2, 1, sin(t1) * 0.2).normalized(), bord, Vector2.ZERO)
	var f := Vector3(0.10, 0.02, -0.06)
	for rang in 2:
		for k in 7:
			var t := TAU * (k + 0.5 * rang) / 7.0
			var d := Vector3(cos(t), 0, sin(t))
			var cote := Vector3(-d.z, 0, d.x)
			var l: float = [0.135, 0.095][rang]
			var h: float = [0.055, 0.115][rang]
			var blanc := (Color("f0a9b8") if rang == 0 else Color("fbe6e2")).srgb_to_linear()
			blanc.a = 0.0
			for q: Vector3 in [f, f + d * l * 0.62 + cote * 0.034 + Vector3(0, h * 0.7, 0), f + d * l + Vector3(0, h, 0), f, f + d * l + Vector3(0, h, 0), f + d * l * 0.62 - cote * 0.034 + Vector3(0, h * 0.7, 0)]:
				a._sommet(q, (Vector3.UP + d * 0.4).normalized(), blanc, Vector2.ZERO)
	_boule(a, f + Vector3(0, 0.045, 0), Vector3(0.026, 0.026, 0.026), Color("f2b640"))
	return a.maillage()


static func _boule(a: ArbreMesh, o: Vector3, axes: Vector3, c: Color) -> void:
	var ico: Array = PropMeshes._icosphere(1)
	var k := c.srgb_to_linear()
	k.a = 0.0
	for f: Variant in ico[1]:
		var t: Array[Vector3] = []
		for i in 3:
			t.append((ico[0][f[i]] as Vector3).normalized())
		if (t[2] - t[0]).cross(t[1] - t[0]).dot(t[0]) < 0.0:
			t = [t[0], t[2], t[1]]
		for d in t:
			a._sommet(o + d * axes, (d / axes).normalized(), k, Vector2.ZERO)


static func _galet(a: ArbreMesh, o: Vector3, r: float, k: int) -> void:
	_boule(a, o + Vector3(0, r * 0.22, 0), Vector3(r, r * 0.55, r * (0.76 + 0.06 * (k % 4))), GALETS[k % GALETS.size()])


## Étoile de mer posée à plat, bombée.
static func _etoile(a: ArbreMesh, o: Vector3, r: float, c: Color) -> void:
	var k := c.srgb_to_linear()
	k.a = 0.0
	var clair := c.lightened(0.35).srgb_to_linear()
	clair.a = 0.0
	var m := o + Vector3(0, r * 0.32, 0)
	for i in 5:
		var t := TAU * i / 5.0 + 0.3
		var bout := o + Vector3(cos(t), 0, sin(t)) * r
		var g := o + Vector3(cos(t - TAU / 10.0), 0, sin(t - TAU / 10.0)) * r * 0.42
		var d := o + Vector3(cos(t + TAU / 10.0), 0, sin(t + TAU / 10.0)) * r * 0.42
		var arete := m.lerp(bout, 0.55) + Vector3(0, r * 0.05, 0)
		for f: Array in [[m, arete, g], [arete, bout, g], [m, d, arete], [arete, d, bout]]:
			var n: Vector3 = (f[2] - f[0]).cross(f[1] - f[0]).normalized()
			if n.y < 0.0:
				n = -n
			for v: Vector3 in f:
				a._sommet(v, (n + Vector3.UP * 0.6).normalized(), clair if v == m or v == arete else k, Vector2.ZERO)
