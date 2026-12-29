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
	# Le trou est carré, le sol montré est rond : ses quatre coins, en cases d'un chunk.
	for c in coins():
		var o := Vector3(c.x, 0, c.y) * PAS
		var d := PAS * 0.5
		var p := [o + Vector3(-d, 0, -d), o + Vector3(d, 0, -d), o + Vector3(d, 0, d), o + Vector3(-d, 0, d)]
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


## Cases du trou que le relief ne montre pas (ReliefView.squares_around), comptées de celle
## du joueur : sans elles, le ciel se voit au travers de la mer.
static func coins() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var rond := {}
	var loin := WS.WORLD_SIZE / int(PAS) / 2 # au milieu du monde : aucun bord n'en ôte
	for k in ReliefView.squares_around(Vector2i.ONE * loin, WS.VIEW_DISTANCE / int(PAS)):
		rond[k - Vector2i.ONE * loin] = true
	var n := floori(ANNEAUX[0] / PAS)
	for z in range(-n, n + 1):
		for x in range(-n, n + 1):
			if not rond.has(Vector2i(x, z)):
				out.append(Vector2i(x, z))
	return out


func _process(_delta: float) -> void:
	visible = player != null and is_instance_valid(player)
	if visible:
		var p := player.global_position
		position = Vector3(floorf(p.x / PAS) * PAS + PAS * 0.5, WS.SEA_LEVEL - SOUS, floorf(p.z / PAS) * PAS + PAS * 0.5)
