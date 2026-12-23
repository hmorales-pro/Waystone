class_name MerLointaine
extends MeshInstance3D
## Mer au-delà des blocs chargés : un cadre plat autour du joueur, du bord du
## terrain à l'horizon, dans la matière de l'eau de l'allure. Sans lui, la mer
## s'arrête net à WS.VIEW_DISTANCE et le ciel passe dessous. Affichage seulement.

const PAS := 16.0 # se déplace par sauts d'un chunk
const DEHORS := 4000.0
const SOUS := 0.04 # sous la surface des blocs d'eau
## Demi-côtés des cadres : le premier est le trou, un peu sous la portée du terrain.
const ANNEAUX: Array[float] = [152.0, 220.0, 360.0, 700.0, 1500.0, DEHORS]

var player: Node3D


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Triée derrière toutes les autres transparences (fumée, vitres, eau proche).
	sorting_offset = -DEHORS * 2.0
	extra_cull_margin = PAS
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	for i in ANNEAUX.size() - 1:
		var a := ANNEAUX[i]
		var b := ANNEAUX[i + 1]
		for q in 4:
			var t := Transform3D(Basis(Vector3.UP, q * PI / 2.0), Vector3.ZERO)
			var p := [t * Vector3(-b, 0, -b), t * Vector3(b, 0, -b), t * Vector3(a, 0, -a), t * Vector3(-a, 0, -a)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				pos.append(p[k])
				nrm.append(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = m


func _process(_delta: float) -> void:
	visible = player != null and is_instance_valid(player)
	if visible:
		var p := player.global_position
		position = Vector3(floorf(p.x / PAS) * PAS + PAS * 0.5, WS.SEA_LEVEL - SOUS, floorf(p.z / PAS) * PAS + PAS * 0.5)
