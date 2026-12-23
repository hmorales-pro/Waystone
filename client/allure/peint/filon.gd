extends Node3D
## Le filon : on cherche où il affleure, de roche en roche, jusqu'à la source
## (la pierre de chemin). Loin d'elle, quelques paillettes ; puis une veine
## fine, une veine épaisse et ramifiée, enfin des racines d'or au pied de la
## pierre. Les rameaux se rejoignent en Y du côté de la source. Entre deux
## affleurements rien ne se voit : le tracé passe sous terre, et le shader du
## terrain ne le montre que dans la paroi d'un trou.
##
## Chaque pierre de chemin voisine a le sien : il part de l'arrivée si elle est
## tout près, sinon du rivage. Fonction pure de la seed et de la place de la
## pierre (celle que le serveur a envoyée, jamais recalculée) ; calcul dans un
## thread. Décor sans collision, jamais dans le monde ni dans la sauvegarde :
## une roche s'efface dès qu'on creuse ou qu'on bâtit à sa place.

const Roches := preload("res://client/allure/peint/roches.gd")
const Contact := preload("res://client/allure/peint/contact.gd")
const OR := Color("e0a13c")
const PIERRE_CLAIRE := Color("c6baac")
const PIERRE_GRISE := Color("b8ad9d")
const PIERRE_ROUSSE := Color("c2a994")

const PORTEE := 150.0 # distance joueur-pierre où son filon existe (blocs)
const RIVAGE_MAX := 72
const ARRIVEE_MAX := 78.0 # une pierre plus proche du départ : le filon en part
const LONGUEUR_MIN := 16.0
## [étape, distance de la pierre le long du chemin, écart sur le côté] :
## 1 paillettes, 2 veine fine, 3 ramifiée, 4 racine soulevée, 5 gros
## affleurement au pied de la pierre.
const ETAPES := [[5, 7.2, 1.2], [4, 12.5, -2.0], [3, 20.0, 2.4], [2, 29.0, -2.2], [1, 40.0, 1.8]]
const TRACE_MAX := 12 # FI_MAX de filon.gdshaderinc

var world: World
var player: Node3D
var waystones: Waystones
var matiere: Material
var matiere_contact: Material
var finesse := 2.0 # GeometryInstance3D.lod_bias : l'or est fin, il se perd en dernier
var matiere_sol: ShaderMaterial # le terrain : tracé sous la terre
var _jobs := {} # clé de pierre -> [tâche, Travail]
var _faits := {} # clé de pierre -> [Node3D, trace, place]
var _montre := "" # pierre dont le tracé est dans le terrain


class Travail:
	## Une roche ou un bois : [maillage, position, tour, échelle, rayon, nom,
	## ombre de contact].
	var pieces: Array = []
	var trace := PackedVector4Array()


func _ready() -> void:
	world.block_changed.connect(_on_block_changed)
	if matiere_sol != null: # la matière sert à toutes les parties : rien du monde d'avant
		matiere_sol.set_shader_parameter("filon_nombre", 0)


func _exit_tree() -> void:
	for k: String in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()


## Vrai quand le filon des pierres voisines est posé (outils de capture).
func pret() -> bool:
	return _jobs.is_empty() and (waystones == null or player == null or _manquante() == "")


func _process(_delta: float) -> void:
	if waystones == null or player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return
	for k: String in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[k][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
			_montrer(k, _jobs[k][1])
			_jobs.erase(k)
	var ici := Vector2(player.global_position.x, player.global_position.z)
	for k: String in _faits.keys():
		if ici.distance_to(_faits[k][2]) > PORTEE * 1.3:
			(_faits[k][0] as Node).queue_free()
			_faits.erase(k)
	var k := _manquante()
	if k != "" and _jobs.is_empty(): # un à la fois
		var t := Travail.new()
		var shape := world.shape
		ShownGround.prepare_tables() # jamais depuis le thread
		var pos := (waystones.stones[k] as Waystones.Stone).pos
		_jobs[k] = [WorkerThreadPool.add_task(func() -> void: calculer(t, shape, pos)), t]
	_tracer(ici)


func _manquante() -> String:
	var ici := Vector2(player.global_position.x, player.global_position.z)
	var mieux := ""
	var d2 := PORTEE
	for k: String in waystones.stones:
		var s: Waystones.Stone = waystones.stones[k]
		var d := ici.distance_to(Vector2(s.pos.x + 0.5, s.pos.z + 0.5))
		if d < d2 and not _faits.has(k):
			mieux = k
			d2 = d
	return mieux


func _montrer(k: String, t: Travail) -> void:
	if not waystones.stones.has(k):
		return
	var n := Node3D.new()
	n.name = "Filon"
	for e: Array in t.pieces:
		var mi := MeshInstance3D.new()
		mi.mesh = e[0]
		mi.material_override = matiere
		mi.lod_bias = finesse
		mi.position = e[1]
		mi.rotation.y = e[2]
		mi.scale = Vector3.ONE * float(e[3])
		mi.set_meta("rayon", e[4])
		mi.name = e[5]
		var o := MeshInstance3D.new()
		o.mesh = e[6]
		o.material_override = matiere_contact
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(o)
		o.transform = mi.transform.affine_inverse() # l'ombre est déjà à sa place
		mi.visible = intact(world.edits, world.shape, e[1], e[4])
		n.add_child(mi)
	add_child(n)
	var pos := (waystones.stones[k] as Waystones.Stone).pos
	_faits[k] = [n, t.trace, Vector2(pos.x + 0.5, pos.z + 0.5)]


## Le terrain montre le tracé de la pierre la plus proche.
func _tracer(ici: Vector2) -> void:
	var mieux := ""
	var d2 := INF
	for k: String in _faits:
		var d := ici.distance_to(_faits[k][2])
		if d < d2:
			d2 = d
			mieux = k
	if mieux == _montre or matiere_sol == null:
		return
	_montre = mieux
	var pts: PackedVector4Array = _faits[mieux][1].duplicate() if mieux != "" else PackedVector4Array()
	var n := pts.size()
	pts.resize(TRACE_MAX)
	matiere_sol.set_shader_parameter("filon_points", pts)
	matiere_sol.set_shader_parameter("filon_nombre", n)


func _on_block_changed(pos: Vector3i, _id: int) -> void:
	for k: String in _faits:
		for mi: MeshInstance3D in (_faits[k][0] as Node).get_children():
			if Vector2(mi.position.x - pos.x - 0.5, mi.position.z - pos.z - 0.5).length() < float(mi.get_meta("rayon")) + 1.5:
				mi.visible = intact(world.edits, world.shape, mi.position, mi.get_meta("rayon"))


## Vrai si rien n'a été pris ni posé à la surface, à `rayon` blocs de `p`.
static func intact(edits: ChunkEdits, shape: WorldShape, p: Vector3, rayon: float) -> bool:
	for z in range(floori(p.z - rayon), floori(p.z + rayon) + 1):
		for x in range(floori(p.x - rayon), floori(p.x + rayon) + 1):
			if Vector2(x + 0.5 - p.x, z + 0.5 - p.z).length() > rayon + 0.4:
				continue
			var h := shape.column(x, z).x
			if edits.get_block(Vector3i(x, h - 1, z)) >= 0 or edits.get_block(Vector3i(x, h, z)) >= 0:
				return false
	return true


## Tout ce qui accompagne la pierre posée en `pos` (thread ; fonction pure de la
## seed et de `pos`).
static func calculer(t: Travail, shape: WorldShape, pos: Vector3i) -> void:
	var graine := WorldFeatures.hash2(WorldShape.derive_seed(shape.world_seed, WS.LODE_SALT), pos.x, pos.z)
	var pierre := Vector3(pos.x + 0.5, pos.y, pos.z + 0.5)
	var rive := AllureOutils.rivage(shape, pierre, RIVAGE_MAX)
	var depart := shape.find_spawn_point()
	if Vector2(depart.x - pierre.x, depart.z - pierre.z).length() > ARRIVEE_MAX:
		depart = rive
	if is_nan(depart.x): # loin de tout : il vient d'un côté tiré de la seed
		var a := float(graine & 0xFFFF) / 65536.0 * TAU
		depart = pierre + Vector3(cos(a), 0, sin(a)) * 40.0
	var ligne := chemin(shape, pierre, depart)
	var longueur := _longueur(ligne)
	var lieux: Array[Vector2] = []
	for i in ETAPES.size():
		var e: Array = ETAPES[i]
		# Chemin court : les étapes se resserrent, les dernières manquent.
		if float(e[1]) > maxf(longueur - 1.0, LONGUEUR_MIN):
			break
		var p := _place(shape, ligne, float(e[1]), float(e[2]), pierre, lieux)
		if is_nan(p.x):
			continue
		var vers := (lieux[-1] if not lieux.is_empty() else Vector2(pierre.x, pierre.z)) - p
		lieux.append(p)
		var r: Array = [1.9, 1.5, 2.0, 1.2, 1.0]
		var tour := atan2(-vers.y, vers.x)
		t.pieces.append([_roche(int(e[0]), 300 + i * 17), Vector3(p.x, ReliefMesh.surface_y(shape, p.x, p.y) - 0.06 - _pente(shape, p) * 0.22, p.y),
			tour, 1.0, r[i], "Affleurement%d" % int(e[0]), _ombre(shape, p, Vector2(1.25, 0.95) * float(r[i]), tour)])
	# Le tracé, de l'arrivée vers la source.
	for i in range(lieux.size() - 1, -1, -1):
		var suite := lieux[i - 1] if i > 0 else Vector2(pierre.x, pierre.z)
		var k := 1.0 - float(i) / maxi(lieux.size(), 1)
		t.trace.append(_point(shape, lieux[i], 0.9, lerpf(0.22, 0.60, k)))
		t.trace.append(_point(shape, lieux[i].lerp(suite, 0.5) + (suite - lieux[i]).orthogonal() * (0.10 if i % 2 == 0 else -0.10), 1.5, lerpf(0.28, 0.65, k)))
	t.trace.append(_point(shape, Vector2(pierre.x, pierre.z), 1.0, 0.7))
	if not is_nan(rive.x):
		_bois(t, shape, rive, graine)


## Le chemin de la pierre au départ, en points à plat.
static func chemin(shape: WorldShape, pierre: Vector3, depart: Vector3) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in AllureOutils.sentier(shape, pierre, depart):
		out.append(Vector2(p.x, p.z))
	if out.size() < 4:
		out = PackedVector2Array([Vector2(pierre.x, pierre.z), Vector2(depart.x, depart.z)])
	return out


static func _longueur(l: PackedVector2Array) -> float:
	var s := 0.0
	for i in range(1, l.size()):
		s += l[i].distance_to(l[i - 1])
	return s


## Où poser une roche, à `s` blocs de la pierre et sur le côté `ecart` du
## chemin : au sec, sur un sol presque plat, à distance des autres ; ou NAN.
static func _place(shape: WorldShape, l: PackedVector2Array, s: float, ecart: float, pierre: Vector3, prises: Array[Vector2]) -> Vector2:
	for essai in 10:
		var but: float = s + [0.0, 1.5, -1.2, 3.0, 0.0, 1.5, 4.5, -2.0, 3.0, 6.0][essai]
		var cote := ecart * (1.0 if essai < 4 or essai == 6 else -1.0)
		var reste := but
		var p := l[-1]
		var d := (l[-1] - l[-2]).normalized()
		for i in range(1, l.size()):
			var pas := l[i].distance_to(l[i - 1])
			if reste <= pas:
				d = (l[i] - l[i - 1]).normalized()
				p = l[i - 1] + d * reste
				break
			reste -= pas
		p += d.orthogonal() * cote
		var h := ReliefMesh.surface_y(shape, p.x, p.y)
		if h < WS.SEA_LEVEL + 1.4 or p.distance_to(Vector2(pierre.x, pierre.z)) < 5.6:
			continue
		if _pente(shape, p) > 1.3:
			continue
		var libre := true
		for q in prises:
			libre = libre and p.distance_to(q) > 5.5
		if libre:
			return p
	return Vector2(NAN, 0)


## Dénivelé du sol montré à 1,6 bloc de `p`.
static func _pente(shape: WorldShape, p: Vector2) -> float:
	var h := ReliefMesh.surface_y(shape, p.x, p.y)
	var pente := 0.0
	for q: Vector2 in [Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.6)]:
		pente = maxf(pente, absf(ReliefMesh.surface_y(shape, p.x + q.x, p.y + q.y) - h))
	return pente


static func _ombre(shape: WorldShape, p: Vector2, axes: Vector2, tour: float) -> ArrayMesh:
	var c := Contact.new()
	c.nappe(p, axes, tour, func(x: float, z: float) -> float: return ReliefMesh.surface_y(shape, x, z))
	return c.maillage()


## Bois flottés : deux ou trois troncs au bord de l'eau, près du rivage du filon.
static func _bois(t: Travail, shape: WorldShape, rive: Vector3, graine: int) -> void:
	var pris: Array[Vector2] = []
	for k in 40:
		if pris.size() >= 3:
			return
		var h := WorldFeatures.hash2(graine, k, 5)
		var a := float(h & 0xFFFF) / 65536.0 * TAU
		var p := Vector2(rive.x, rive.z) + Vector2(cos(a), sin(a)) * (4.0 + float((h >> 16) & 0xFF) / 255.0 * 22.0)
		var y := ReliefMesh.surface_y(shape, p.x, p.y)
		if y < WS.SEA_LEVEL + 0.75 or y > WS.SEA_LEVEL + 1.9:
			continue
		# Couché le long de l'eau : en travers de la pente.
		var pente := Vector2(ReliefMesh.surface_y(shape, p.x + 1.5, p.y) - ReliefMesh.surface_y(shape, p.x - 1.5, p.y),
			ReliefMesh.surface_y(shape, p.x, p.y + 1.5) - ReliefMesh.surface_y(shape, p.x, p.y - 1.5))
		if pente.length() < 0.15 or pente.length() > 1.6:
			continue
		var libre := true
		for q in pris:
			libre = libre and p.distance_to(q) > 9.0
		for e: Array in t.pieces:
			libre = libre and Vector2(e[1].x - p.x, e[1].z - p.y).length() > 3.5
		if not libre:
			continue
		var taille: float = [1.0, 0.72, 0.85][pris.size()]
		pris.append(p)
		var tour := -pente.angle() + PI * 0.5 + 0.35 * sin(float(h & 0xFF))
		t.pieces.append([_bois_flotte(12 + pris.size() * 9), Vector3(p.x, y - 0.03, p.y), tour, taille, 1.2 * taille,
			"BoisFlotte%d" % pris.size(), _ombre(shape, p, Vector2(2.05, 0.78) * taille, tour)])


static func _point(shape: WorldShape, p: Vector2, sous: float, r: float) -> Vector4:
	return Vector4(p.x, ReliefMesh.surface_y(shape, p.x, p.y) - sous, p.y, r)


static func _roche(etape: int, graine: int) -> ArrayMesh:
	var r := Roches.new(graine)
	# Repère de la roche : +x regarde la source. Les veines partent du dessus,
	# de son côté, et descendent en s'ouvrant vers celui qui arrive.
	match etape:
		1:
			r.haut = 0.85
			var b := r.bloc(Vector3(0, 0.22, 0), Vector3(0.80, 0.60, 0.66), 13, 3, PIERRE_GRISE, 0.76)
			r.paillettes(b, Vector3(0.3, 0.8, -0.4).normalized(), Vector3(-0.8, -0.2, -0.7), 16, 0.042, OR)
			r.paillettes(b, Vector3(0.1, 0.45, -0.85).normalized(), Vector3(-0.8, -0.35, 0.1), 12, 0.034, OR)
			r.bloc(Vector3(-0.35, 0.05, 1.02), Vector3(0.42, 0.30, 0.36), 9, 2, PIERRE_CLAIRE)
			r.bloc(Vector3(0.75, 0.02, 0.72), Vector3(0.26, 0.19, 0.30), 8, 2, PIERRE_ROUSSE)
			r.bloc(Vector3(-1.0, 0.0, 0.42), Vector3(0.22, 0.15, 0.19), 8, 1, PIERRE_ROUSSE)
		2:
			r.haut = 1.0
			var b := r.bloc(Vector3(0, 0.25, 0), Vector3(1.05, 0.80, 0.84), 12, 3, PIERRE_CLAIRE)
			r.veine(b, Vector3(0.70, 0.66, 0.20).normalized(), Vector3(-0.75, 0.0, 0.62), 0.044, 34, 2, OR)
			r.paillettes(b, Vector3(-0.4, 0.5, 0.75).normalized(), Vector3(-0.6, -0.6, 0.1), 8, 0.026, OR)
			r.bloc(Vector3(0.9, 0.0, 0.85), Vector3(0.40, 0.26, 0.34), 9, 2, PIERRE_GRISE)
			r.bloc(Vector3(-1.05, 0.0, 0.70), Vector3(0.28, 0.18, 0.24), 8, 1, PIERRE_ROUSSE)
		3:
			r.haut = 1.45
			var b := r.bloc(Vector3(0, 0.32, 0), Vector3(1.55, 1.14, 1.10), 14, 3, PIERRE_CLAIRE)
			r.veine(b, Vector3(0.50, 0.84, 0.05).normalized(), Vector3(-1.0, 0.0, 0.30), 0.092, 40, 5, OR)
			r.veine(b, Vector3(0.50, 0.84, -0.12).normalized(), Vector3(-0.8, 0.0, -0.75), 0.060, 30, 2, OR)
			var b2 := r.bloc(Vector3(-1.45, 0.10, 0.55), Vector3(0.72, 0.52, 0.58), 11, 3, PIERRE_GRISE)
			r.veine(b2, Vector3(0.6, 0.8, -0.1).normalized(), Vector3(-1, 0.0, -0.4), 0.026, 14, 1, OR)
			r.bloc(Vector3(1.55, 0.0, 0.75), Vector3(0.45, 0.30, 0.38), 9, 2, PIERRE_ROUSSE)
		4:
			r.haut = 1.2
			_souche(r)
			var b := r.bloc(Vector3(0.25, 0.10, 0.62), Vector3(1.05, 0.56, 0.80), 11, 3, PIERRE_CLAIRE)
			r.veine(b, Vector3(0.75, 0.65, 0.1).normalized(), Vector3(-0.75, 0.0, 0.65), 0.066, 36, 3, OR)
			r.veine(b, Vector3(0.55, 0.80, 0.2).normalized(), Vector3(-0.25, 0.0, 1.0), 0.046, 26, 2, OR)
		5:
			r.haut = 1.9
			var b := r.bloc(Vector3(0, 0.36, 0), Vector3(1.60, 1.22, 1.20), 15, 3, PIERRE_GRISE)
			r.veine(b, Vector3(0.50, 0.84, 0.05).normalized(), Vector3(-1.0, 0.0, 0.35), 0.115, 46, 6, OR)
			r.veine(b, Vector3(0.50, 0.84, -0.10).normalized(), Vector3(-0.8, 0.0, -0.8), 0.080, 36, 3, OR)
			var b2 := r.bloc(Vector3(1.75, 0.10, 0.70), Vector3(0.85, 0.58, 0.66), 11, 3, PIERRE_CLAIRE)
			r.veine(b2, Vector3(0.6, 0.8, -0.2).normalized(), Vector3(-1, 0.0, -0.3), 0.080, 18, 2, OR)
			r.bloc(Vector3(-1.75, 0.0, 0.75), Vector3(0.52, 0.36, 0.44), 9, 2, PIERRE_ROUSSE)
	return r.maillage(true)


## Vieille souche dont les racines soulèvent la roche.
static func _souche(r: RefCounted) -> void:
	var a := ArbreMesh.new(77)
	var bois := Color("a5866f")
	var o := Vector3(-0.55, 0, -0.35)
	a.tige([o + Vector3(0, -0.4, 0), o + Vector3(0, 0.25, 0), o + Vector3(0.03, 0.75, 0.02), o + Vector3(0.05, 1.02, 0.03)], [0.62, 0.46, 0.36, 0.34], 9, bois)
	a.tige([o + Vector3(0.05, 1.00, 0.03), o + Vector3(0.06, 1.06, 0.03), o + Vector3(0.06, 1.07, 0.03)], [0.34, 0.26, 0.01], 9, Color("c9ab88"))
	for k in 6:
		var t := TAU * k / 6.0 + 0.3 + 0.35 * a.rng.randf()
		var d := Vector3(cos(t), 0, sin(t))
		var l := 1.35 + 0.55 * a.rng.randf()
		var leve := 0.34 if d.dot(Vector3(0.6, 0, 0.8)) > 0.3 else 0.05
		a.tige([o + d * 0.22 + Vector3(0, 0.34, 0), o + d * l * 0.45 + Vector3(0, leve + 0.12, 0), o + d * l * 0.78 + Vector3(0, leve * 0.75, 0), o + d * l + Vector3(0, 0.02, 0), o + d * l * 1.18 + Vector3(0, -0.4, 0)],
			[0.27, 0.19, 0.14, 0.09, 0.03], 7, bois)
	for i in a.pos.size():
		r._s(a.pos[i], a.nrm[i], a.col[i], Vector2.ZERO)


## Bois flotté : un tronc blanchi que la mer a laissé.
static func _bois_flotte(graine: int) -> ArrayMesh:
	var a := ArbreMesh.new(graine)
	var bois := Color("dccdb4")
	a.tige([Vector3(-1.35, 0.05, 0.05), Vector3(-1.2, 0.13, 0.03), Vector3(-0.4, 0.17, -0.06), Vector3(0.5, 0.15, 0.03), Vector3(1.15, 0.22, 0.16), Vector3(1.55, 0.42, 0.22)],
		[0.03, 0.15, 0.16, 0.13, 0.09, 0.03], 8, bois)
	a.tige([Vector3(0.35, 0.18, 0.0), Vector3(0.62, 0.42, -0.22), Vector3(0.74, 0.72, -0.30)], [0.07, 0.05, 0.015], 6, bois)
	a.tige([Vector3(-0.55, 0.16, 0.0), Vector3(-0.80, 0.20, 0.32), Vector3(-0.88, 0.14, 0.62)], [0.06, 0.04, 0.012], 6, bois)
	var r := Roches.new(5)
	r.haut = 0.4
	for i in a.pos.size():
		r._s(a.pos[i], a.nrm[i], a.col[i], Vector2.ZERO)
	return r.maillage()
