class_name Copeaux
extends MultiMeshInstance3D
## Ce qu'un coup sur un tronc fait voler : des copeaux de la couleur de son bois, du côté
## d'où l'on frappe, et deux ou trois feuilles qui descendent de la couronne. PLACES
## morceaux pour toute la forêt, dans un seul maillage ; au-delà, les plus anciens cèdent la
## leur. Rien que de l'image, et rien à faire tant que personne ne frappe.

const PLACES := 40
const NOMBRES := 20 # par morceau : sa place (12), sa couleur (4), sa teinte (4)
const TIENT := 1.5 # secondes, un copeau dans l'herbe
const RENTRE := 0.45 # secondes qu'il met à disparaître
const POIDS := 9.0 # blocs par s²
const DESCENTE := 1.15 # blocs par seconde, une feuille
const PRES := 1.2 # blocs au-dessus du sol attendu où chacun regarde celui qui est sous lui
const MARCHE := 0.2 # au-delà, c'est une paroi

## Le sol que l'on touche sous un point : {position, normal}, ou {} (rayon). Sans lui, tout
## retombe à la hauteur donnée : au bord d'un trou, ce serait en l'air.
var sol_sous := Callable()

## Un morceau : {feuille, pos, vit, axe, tour, angle, assise, taille, sol, epais, pose, age,
## fin, couleur, teinte}.
var _morceaux: Array[Dictionary] = []
var _rang := 0
var _tampon := PackedFloat32Array()
var _g := RandomNumberGenerator.new() # de l'image seulement : aucune règle n'en dépend


func _init(matiere: Material) -> void:
	name = "Copeaux"
	_g.seed = 7
	_tampon.resize(PLACES * NOMBRES)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _eclat()
	multimesh.mesh.surface_set_material(0, matiere)
	multimesh.instance_count = PLACES
	multimesh.buffer = _tampon
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Un éclat : un losange bombé, plus épais d'un bout. Le même, aplati, fait une feuille.
static func _eclat() -> ArrayMesh:
	var a := Vector3(-0.5, 0.0, 0.0)
	var b := Vector3(0.05, 0.0, 0.34)
	var c := Vector3(0.5, 0.0, 0.0)
	var d := Vector3(0.0, 0.0, -0.30)
	var haut := Vector3(0.14, 0.5, 0.02)
	var bas := Vector3(-0.10, -0.5, 0.0)
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	for f: Array in [[a, b, haut], [b, c, haut], [c, d, haut], [d, a, haut], [b, a, bas], [c, b, bas], [d, c, bas], [a, d, bas]]:
		var p: Vector3 = f[0]
		var q: Vector3 = f[1]
		var s: Vector3 = f[2]
		var n := (s - p).cross(q - p).normalized()
		var dehors := n.dot(p + q + s) > 0.0 # face avant : dans le sens des aiguilles d'une montre
		if not dehors:
			n = -n
		for v: Vector3 in ([p, q, s] if dehors else [p, s, q]):
			pos.append(v)
			nrm.append(n)
			col.append(Color.WHITE)
			uv.append(Vector2(0.0, 0.55))
	return ArbreTaille.en_maillage(pos, nrm, col, uv, PackedFloat32Array())


## `n` copeaux sautent de `de` vers `vers` (à plat), et retombent à la hauteur `sol`.
func eclater(de: Vector3, vers: Vector3, n: int, bois: Color, sol: float) -> void:
	var cote := vers.cross(Vector3.UP)
	for i in n:
		var c := bois * _g.randf_range(0.86, 1.10)
		c.a = 0.0
		var long := _g.randf_range(0.085, 0.165)
		_ajouter({"feuille": false, "pos": de + cote * _g.randf_range(-0.12, 0.12) + Vector3.UP * _g.randf_range(-0.05, 0.12),
			"vit": vers * _g.randf_range(0.9, 2.5) + cote * _g.randf_range(-1.2, 1.2) + Vector3.UP * _g.randf_range(0.9, 2.5),
			"tour": _g.randf_range(7.0, 15.0), "taille": Vector3(long, long * 0.26, long * _g.randf_range(0.55, 0.85)),
			"sol": sol + 0.03, "epais": 0.03, "fin": TIENT + _g.randf_range(-0.3, 0.3), "couleur": c, "teinte": Color(1, 1, 1, 1)})


## `n` feuilles se détachent autour de `autour`, à `rayon` au plus.
func effeuiller(autour: Vector3, rayon: float, n: int, feuille: Color, teinte: Color, sol: float) -> void:
	for i in n:
		var t := _g.randf() * TAU
		var r := rayon * sqrt(_g.randf_range(0.25, 1.0))
		var at := autour + Vector3(cos(t) * r, _g.randf_range(-0.3, 0.3), sin(t) * r)
		var long := _g.randf_range(0.17, 0.25)
		_ajouter({"feuille": true, "pos": at, "vit": Vector3.ZERO, "tour": _g.randf_range(1.6, 3.0),
			"taille": Vector3(long, long * 0.05, long * 0.80), "sol": sol + 0.05, "epais": 0.05, "fin": (at.y - sol) / DESCENTE + 0.8,
			"couleur": feuille * _g.randf_range(0.95, 1.12), "teinte": teinte})


func _ajouter(m: Dictionary) -> void:
	m["age"] = 0.0
	m["pose"] = false
	m["assise"] = Basis.IDENTITY
	m["axe"] = Vector3(_g.randf() - 0.5, _g.randf() - 0.5, _g.randf() - 0.5).normalized()
	m["angle"] = _g.randf() * TAU
	if m["feuille"]:
		m["couleur"].a = 1.0 if m["couleur"].a > 0.9 else 0.8
	if _morceaux.size() < PLACES:
		_morceaux.append(m)
	else:
		_rang = (_rang + 1) % PLACES
		_morceaux[_rang] = m
	visible = true


func compte() -> int:
	return _morceaux.size()


## `vent` : vers où l'air pousse, en blocs par seconde. Rien ne se passe s'il n'y a rien.
func avancer(delta: float, vent: Vector2) -> void:
	if _morceaux.is_empty():
		return
	for i in range(_morceaux.size() - 1, -1, -1):
		var m := _morceaux[i]
		m["age"] += delta
		if m["age"] >= m["fin"] + RENTRE:
			_morceaux.remove_at(i)
			_rang = 0
			continue
		var p: Vector3 = m["pos"]
		if m["pose"]:
			continue
		if m["feuille"]:
			var a: float = m["age"]
			p += Vector3(vent.x + sin(a * 3.1 + m["angle"]) * 0.7, -DESCENTE * (0.8 + 0.4 * sin(a * 4.3)), vent.y + cos(a * 2.7) * 0.7) * delta
		else:
			m["vit"] += Vector3.DOWN * POIDS * delta
			p += m["vit"] * delta
		m["angle"] += m["tour"] * delta
		if p.y < m["sol"] + PRES and sol_sous.is_valid():
			p = _chercher_le_sol(m, p)
		if p.y <= m["sol"]:
			p.y = m["sol"]
			m["pose"] = true
			m["axe"] = Vector3(m["axe"].x * 0.12, 1.0, m["axe"].z * 0.12).normalized() # à plat, ou presque
		m["pos"] = p
	_tampon.fill(0.0)
	var boite := AABB()
	for i in _morceaux.size():
		var m := _morceaux[i]
		var t := smoothstep(0.0, 0.05, m["age"]) * (1.0 - smoothstep(m["fin"], m["fin"] + RENTRE, m["age"]))
		var b: Basis = (m["assise"] as Basis) * Basis(m["axe"], m["angle"]).scaled_local((m["taille"] as Vector3) * t)
		var p: Vector3 = m["pos"]
		var c: Color = m["couleur"]
		var k: Color = m["teinte"]
		var o := i * NOMBRES
		var v := [b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z, c.r, c.g, c.b, c.a, k.r, k.g, k.b, k.a]
		for j in NOMBRES:
			_tampon[o + j] = v[j]
		boite = AABB(p, Vector3.ZERO) if i == 0 else boite.expand(p)
	multimesh.buffer = _tampon
	multimesh.custom_aabb = boite.grow(0.3)
	visible = not _morceaux.is_empty()


## Le morceau `m` arrive en `p`, près du sol attendu : le vrai, au bord d'un trou ou sur une
## butte, est plus bas ou plus haut, et penche. Rend sa place : une paroi l'arrête, il
## glisse le long.
func _chercher_le_sol(m: Dictionary, p: Vector3) -> Vector3:
	var sol: Dictionary = sol_sous.call(p)
	if sol.is_empty() or sol["position"].y > p.y + MARCHE:
		m["vit"] = Vector3(0.0, m["vit"].y, 0.0)
		p = Vector3(m["pos"].x, p.y, m["pos"].z)
		sol = sol_sous.call(p)
		if sol.is_empty():
			return p
	var y: float = sol["position"].y + m["epais"]
	if m["feuille"]:
		m["fin"] += maxf(m["sol"] - y, 0.0) / DESCENTE
	m["sol"] = y
	m["assise"] = Basis(Quaternion(Vector3.UP, sol["normal"]))
	return p
