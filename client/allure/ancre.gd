class_name AncreMesh
extends RefCounted
## L'ancre d'un radeau : une pierre ronde prise dans sa corde, à la proue. Pendue au ras
## du pont quand il va ; au fond quand il est à l'ancre, où l'on ne voit plus que la corde
## molle et son flotteur de liège. La forme le dit, sans rien d'écrit. En dehors du pont :
## elle ne gêne aucun bloc. Matière : celle de la voile (Sorte.BOIS : rien ne la bouge).
## Repère : le bord de la proue, au-dessus des planches, à l'origine ; avant en -z.

const CORDE := Color("c9b48a")
const PIERRE := Color("8d8b84")
const PIERRE_BAS := Color("6f6c69")
const LIEGE := Color("d9b483")
const BANDE := Color("c4553f")
## Du bord au flotteur (blocs), et sa place dans ce repère.
const LOIN := 1.4
const FLOTTEUR := Vector3(-0.0413, WS.RAFT_DRAFT - 1.0 + 0.085, -LOIN)
## La corde plonge un peu dans le fond, où on la perd ; sa longueur quand on ne sait rien de lui.
const ENFOUI := 0.6
const COURTE := 3.0
## Ce qu'elle s'écarte en descendant (blocs).
const MOU := 0.8

static var _garde := {}


## Du flotteur (à l'origine) au fond, un bloc plus bas : à étirer en hauteur. Coupée en
## pleine eau, on la verrait pendre du vide.
static func corde() -> ArrayMesh:
	if not _garde.has("corde"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts: Array[Vector3] = []
		for i in 7:
			var u := i / 6.0
			pts.append(Vector3(0.10 * sin(u * 4.0), -u, -MOU * u * u))
		_corde(st, pts, 0.021)
		_garde["corde"] = st.commit()
	return _garde["corde"]


## `mouillee` : à l'ancre. L'eau est à WS.RAFT_DRAFT - 1 sous le dessus du pont.
static func maillage(mouillee: bool) -> ArrayMesh:
	if not _garde.has(mouillee):
		_garde[mouillee] = _fabrique(mouillee)
	return _garde[mouillee]


static func _fabrique(mouillee: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var eau := WS.RAFT_DRAFT - 1.0
	# Le tour de corde à la planche de proue.
	_corde(st, [Vector3(-0.09, 0.02, 0.30), Vector3(-0.09, 0.05, -0.03), Vector3(-0.07, -0.20, -0.06)], 0.030)
	_corde(st, [Vector3(0.09, 0.02, 0.30), Vector3(0.09, 0.05, -0.03), Vector3(0.07, -0.20, -0.06)], 0.030)
	if mouillee:
		# Elle tombe de la proue, molle, court à fleur d'eau jusqu'au flotteur, puis plonge.
		var pts: Array[Vector3] = []
		for i in 11:
			var u := i / 10.0
			pts.append(Vector3(0.16 * sin(u * 3.4), lerpf(eau + 0.035, 0.03, pow(1.0 - u, 3.2)), -0.05 - 1.25 * u))
		_corde(st, pts, 0.021)
		var a := FLOTTEUR
		_boule(st, a, Vector3(0.19, 0.17, 0.19), LIEGE, LIEGE.darkened(0.3))
		_boule(st, a + Vector3(0, 0.03, 0), Vector3(0.197, 0.045, 0.197), BANDE, BANDE)
		_boule(st, a + Vector3(0, 0.17, 0), Vector3(0.045, 0.045, 0.045), CORDE, CORDE)
	else:
		_corde(st, [Vector3(0, 0.04, 0.16), Vector3(0, 0.05, -0.04), Vector3(0, -0.10, -0.13)], 0.032)
		var o := Vector3(0.0, -0.30, -0.17)
		_boule(st, o, Vector3(0.21, 0.19, 0.15), PIERRE, PIERRE_BAS)
		for tour: float in [0.0, PI / 2.0]:
			var pts: Array[Vector3] = []
			for i in 13:
				var t := TAU * i / 12.0
				pts.append(o + Vector3(sin(t) * cos(tour) * 0.218, cos(t) * 0.20, sin(t) * sin(tour) * 0.158))
			_corde(st, pts, 0.022)
	return st.commit()


static func _corde(st: SurfaceTool, pts: Array, r: float) -> void:
	for i in pts.size() - 1:
		VoileMesh._perche(st, VoileMesh.Sorte.BOIS, pts[i], pts[i + 1], r, r, CORDE.darkened(0.08 * (i % 2)))


static func _boule(st: SurfaceTool, o: Vector3, r: Vector3, haut: Color, bas: Color) -> void:
	var rangs := 5
	var cotes := 9
	for i in rangs:
		for j in cotes:
			var q: Array[Vector3] = []
			for p: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var a := PI * p.x / rangs
				var b := TAU * p.y / cotes
				q.append(Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)))
			for n in q:
				st.set_color(Color(bas.lerp(haut, smoothstep(-0.7, 0.6, n.y)), 1.0))
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2(VoileMesh.Sorte.BOIS, 0.0))
				st.set_normal((n / r).normalized())
				st.add_vertex(o + n * r)
