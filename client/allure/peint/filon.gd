extends Node3D
## Le filon : on cherche où il affleure, de roche en roche, jusqu'à la source
## (la pierre de chemin). Loin d'elle, quelques paillettes ; puis une veine
## fine, une veine épaisse et ramifiée, enfin des racines d'or au pied de la
## pierre. Les rameaux se rejoignent en Y du côté de la source. Entre deux
## affleurements rien ne se voit : le tracé passe sous terre, et le shader du
## terrain ne le montre que dans la paroi d'un trou.
##
## Emplacements posés à la main pour l'anse des vues (essai) : décor sans
## collision, jamais dans le monde ni dans la sauvegarde.

const Roches := preload("res://client/allure/peint/roches.gd")
const OR := Color("e0a13c")
const PIERRE_CLAIRE := Color("c6baac")
const PIERRE_GRISE := Color("b8ad9d")
const PIERRE_ROUSSE := Color("c2a994")

## [x, z, étape] : 1 paillettes, 2 veine fine, 3 ramifiée, 4 racine soulevée,
## 5 gros affleurement au pied de la pierre.
const ANSE := [
	[823.4, 1090.0, 1],
	[811.0, 1092.0, 2],
	[811.4, 1079.4, 3],
	[799.4, 1082.2, 4],
	[799.3, 1074.0, 5],
]
const ANSE_PIERRE := Vector2(792.5, 1072.5)

var shape: WorldShape
var matiere: Material
## Tracé sous la terre (xyz, rayon), pour le shader du terrain.
var trace := PackedVector4Array()


func _ready() -> void:
	for i in ANSE.size():
		var e: Array = ANSE[i]
		var ici := Vector2(e[0], e[1])
		var suite := Vector2(ANSE[i + 1][0], ANSE[i + 1][1]) if i + 1 < ANSE.size() else ANSE_PIERRE
		_poser(ici, (suite - ici).normalized(), e[2], 300 + i * 17)
		trace.append(_point(ici, 0.9, lerpf(0.22, 0.60, float(i) / (ANSE.size() - 1))))
		trace.append(_point(ici.lerp(suite, 0.5) + (suite - ici).orthogonal() * 0.10 * (1 if i % 2 == 0 else -1), 1.5, lerpf(0.28, 0.65, float(i) / (ANSE.size() - 1))))
	trace.append(_point(ANSE_PIERRE, 1.0, 0.7))
	_bois_flotte(Vector2(820.7, 1094.4), 0.5, 1.0, 12)
	_bois_flotte(Vector2(808.6, 1100.4), -0.75, 0.62, 21)
	_bois_flotte(Vector2(829.6, 1085.6), 1.35, 0.78, 33)


func _point(p: Vector2, sous: float, r: float) -> Vector4:
	return Vector4(p.x, ReliefMesh.surface_y(shape, p.x, p.y) - sous, p.y, r)


func _poser(p: Vector2, vers: Vector2, etape: int, graine: int) -> void:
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
	var mi := MeshInstance3D.new()
	mi.mesh = r.maillage()
	mi.material_override = matiere
	mi.position = Vector3(p.x, ReliefMesh.surface_y(shape, p.x, p.y) - 0.06, p.y)
	mi.rotation.y = atan2(-vers.y, vers.x)
	mi.name = "Affleurement%d" % etape
	add_child(mi)


## Vieille souche dont les racines soulèvent la roche.
func _souche(r: RefCounted) -> void:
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
func _bois_flotte(p: Vector2, cap: float, taille: float, graine: int) -> void:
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
	var mi := MeshInstance3D.new()
	mi.name = "BoisFlotte"
	mi.mesh = r.maillage()
	mi.material_override = matiere
	mi.position = Vector3(p.x, ReliefMesh.surface_y(shape, p.x, p.y) - 0.03, p.y)
	mi.rotation.y = cap
	mi.scale = Vector3.ONE * taille
	add_child(mi)
