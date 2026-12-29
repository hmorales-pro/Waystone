extends MultiMeshInstance3D
## Petits bancs de poissons, toujours aux mêmes endroits d'un même monde (fonction pure
## de la seed et des coordonnées), dessinés d'un seul geste ; poisson.gdshader les fait
## nager. Du décor, comme les lucioles : chacun a les siens, ils ne sont ni des bêtes du
## serveur, ni dans le monde, ni dans la sauvegarde ; rien à prendre, rien à chasser. Qui
## nage doucement les approche ; qui se presse les écarte, et ils se referment derrière.

enum Sorte { ARGENTIN, DORE, RAYE }

const CASE := 22 # un banc au plus par carré de ce côté (blocs)
const PART := 74 # pour cent des carrés qui en ont un, si l'eau est assez profonde
const FOND_MIN := 2.6 # blocs d'eau, tout autour
const PAS := 3.0 # déplacement du joueur avant de recompter les bancs
const MARGE := 9.0 # au-delà de la portée : la plus grande boucle, et PAS
const MAX := 300 # poissons posés : 290 au plus sur 576 endroits de trois mondes, en « haute »
const GENS := 4
## Par sorte : poissons, ampleur de la boucle, vitesse, taille, écart à plat, écart en hauteur,
## longueur du banc (blocs).
const BANCS := {
	Sorte.ARGENTIN: [26, 3.6, 1.15, 0.42, 0.95, 0.48, 3.2],
	Sorte.DORE: [11, 2.6, 0.58, 0.56, 0.85, 0.42, 1.9],
	Sorte.RAYE: [4, 2.2, 0.42, 0.62, 0.70, 0.28, 1.5],
}
## Rayon de fuite, au calme et en pleine nage, et le temps qu'ils mettent à se rassurer (s).
const FUITE := Vector2(1.25, 3.0)
const RETARD := 0.45
const VITE := 4.0

var jeu: Node
var portee := 34.0
var part := 1.0
var matiere: ShaderMaterial
var fonds: Node3D # les herbiers, que les nageurs écartent aussi
var suivent: Array[ShaderMaterial] = []
var _ici := Vector2(INF, INF)
var _avant := {} # qui -> [place, vitesse lissée]


func _ready() -> void:
	material_override = matiere
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-WS.WORLD_SIZE, 0, -WS.WORLD_SIZE), Vector3(WS.WORLD_SIZE * 3, 200, WS.WORLD_SIZE * 3))
	matiere.set_shader_parameter("portee", portee)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = poisson()
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	visible = false
	jeu.world.block_changed.connect(func(p: Vector3i, _id: int) -> void:
		if visible and p.y < WS.SEA_LEVEL:
			_ici = Vector2(INF, INF))


func _process(delta: float) -> void:
	if jeu == null or not is_instance_valid(jeu) or jeu.local_player == null or not is_instance_valid(jeu.local_player):
		return
	var p: Vector3 = jeu.local_player.global_position
	var a := Vector2(p.x, p.z)
	if not is_finite(_ici.x) or a.distance_to(_ici) > PAS:
		_ici = a
		_placer()
	if visible or (fonds != null and not fonds.vide()):
		_nageurs(delta)


## Ceux qui sont dans l'eau : les poissons s'en écartent, un peu en retard.
func _nageurs(delta: float) -> void:
	var gens: Array[Node3D] = [jeu.local_player]
	for id: int in jeu.remote_players:
		gens.append(jeu.remote_players[id])
	var ici: Vector3 = jeu.local_player.global_position
	gens = gens.filter(func(n: Node3D) -> bool: return n.global_position.y < WS.SEA_LEVEL and n.global_position.distance_to(ici) < portee)
	gens.sort_custom(func(x: Node3D, y: Node3D) -> bool: return x.global_position.distance_squared_to(ici) < y.global_position.distance_squared_to(ici))
	var l := PackedVector4Array()
	var suite := {}
	for n: Node3D in gens.slice(0, GENS):
		var c := n.global_position + Vector3(0, 0.9, 0)
		var e: Array = _avant.get(n, [c, 0.0, c])
		var vite := (c - (e[0] as Vector3)).length() / maxf(delta, 0.001)
		var k := 1.0 - exp(-delta / RETARD)
		e = [c, lerpf(e[1], minf(vite, VITE * 1.5), k), (e[2] as Vector3).lerp(c, 1.0 - exp(-delta / 0.12))]
		suite[n] = e
		var o: Vector3 = e[2]
		l.append(Vector4(o.x, o.y, o.z, lerpf(FUITE.x, FUITE.y, clampf(e[1] / VITE, 0.0, 1.0))))
	_avant = suite # qui est sorti de l'eau, ou parti, ne se garde pas
	l.resize(GENS)
	matiere.set_shader_parameter("nageurs", l)
	for m in suivent:
		m.set_shader_parameter("nageurs", l)


func _placer() -> void:
	var n := 0
	for b: Dictionary in autour(jeu.world.shape, jeu.world.edits, _ici, portee + MARGE):
		var d: Array = BANCS[b["sorte"]]
		var nombre := combien(b, part)
		if n + nombre > MAX:
			break # jamais un banc coupé ; les plus proches d'abord
		for i in nombre:
			var h := WorldFeatures.hash2(b["tirage"], i, 3)
			var g := Vector3(float(h & 0xFF), float((h >> 8) & 0xFF), float((h >> 16) & 0xFF)) / 127.5 - Vector3.ONE
			var t := Transform3D(Basis(Vector3(b["ampleur"], d[2], float(d[3]) * float(b["taille"])),
				Vector3(g.x * d[4], g.y * d[5], g.z * d[4]), Vector3(0.0, d[6], 0.0)), b["milieu"])
			multimesh.set_instance_transform(n, t)
			multimesh.set_instance_custom_data(n, Color(float(i) / nombre, float((h >> 24) & 0x7F) / 127.0, b["sorte"], b["phase"]))
			n += 1
	multimesh.visible_instance_count = n
	visible = n > 0


## Les poissons du banc `b`, au réglage `part`.
static func combien(b: Dictionary, part_: float) -> int:
	return maxi(roundi(float(BANCS[b["sorte"]][0]) * part_ * float(b["part"])), 2)


## Les bancs à moins de `loin` blocs de `ici` (x, z), le plus proche d'abord.
static func autour(shape: WorldShape, edits: ChunkEdits, ici: Vector2, loin: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var graine := WorldShape.derive_seed(shape.world_seed, WS.FISH_SALT)
	var c := Vector2i(floori(ici.x / CASE), floori(ici.y / CASE))
	var r := ceili(loin / CASE)
	for z in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var b := banc(shape, graine, Vector2i(x, z))
			if b.is_empty() or Vector2(b["milieu"].x, b["milieu"].z).distance_to(ici) > loin:
				continue
			var q := Vector2i(floori(b["milieu"].x), floori(b["milieu"].z))
			var bati := false
			for p: Vector3i in edits.collect_columns(q - Vector2i(3, 3), q + Vector2i(4, 4)):
				bati = bati or p.y < WS.SEA_LEVEL
			if not bati:
				out.append(b)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2(a["milieu"].x, a["milieu"].z).distance_squared_to(ici) < Vector2(b["milieu"].x, b["milieu"].z).distance_squared_to(ici))
	return out


## Le banc du carré `k`, ou rien : jamais là où l'eau manque.
static func banc(shape: WorldShape, graine: int, k: Vector2i) -> Dictionary:
	var h := WorldFeatures.hash2(graine, k.x, k.y)
	if h % 100 >= PART:
		return {}
	var p := (Vector2(k) + Vector2(0.2 + 0.6 * float((h >> 8) & 0xFF) / 255.0, 0.2 + 0.6 * float((h >> 16) & 0xFF) / 255.0)) * CASE
	var c := shape.column(floori(p.x), floori(p.y))
	if c.x >= WS.SEA_LEVEL - 2 or c.z == Blocks.AIR:
		return {}
	var prof := float(WS.SEA_LEVEL - c.x)
	var moins := prof
	for d: Vector2i in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(0, -4)]:
		moins = minf(moins, WS.SEA_LEVEL - shape.surface_height(floori(p.x) + d.x, floori(p.y) + d.y))
	if moins < FOND_MIN:
		return {}
	var tire := float((h >> 24) & 0x7F) / 127.0
	var sorte: int = Sorte.ARGENTIN if moins > 7.0 and tire < 0.72 else (Sorte.DORE if tire < 0.62 else Sorte.RAYE)
	var y: float = {Sorte.ARGENTIN: lerpf(1.5, minf(moins * 0.42, 4.5), fposmod(tire * 7.3, 1.0)), Sorte.DORE: lerpf(1.3, moins * 0.62, fposmod(tire * 5.1, 1.0)),
		Sorte.RAYE: minf(moins - 1.1, 9.0)}[sorte]
	return {"milieu": Vector3(p.x, WS.SEA_LEVEL - y, p.y), "sorte": sorte, "tirage": h, "phase": fposmod(float(h & 0xFFFF) / 977.0, 1.0),
		"ampleur": float(BANCS[sorte][1]) * clampf(moins / 6.0, 0.55, 1.15), "taille": lerpf(0.85, 1.15, fposmod(tire * 3.7, 1.0)), "part": lerpf(0.7, 1.1, fposmod(tire * 11.9, 1.0))}


## Un poisson, nez vers +z, long d'un bloc : corps à six pans, queue, nageoires. UV : du
## nez (0) à la queue (1), du ventre (0) au dos (1).
static func poisson() -> ArrayMesh:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var coupes: Array = [[0.0, 0.012, 0.018], [0.10, 0.055, 0.085], [0.28, 0.092, 0.150], [0.50, 0.082, 0.140], [0.68, 0.045, 0.080], [0.82, 0.018, 0.038]]
	const PANS := 6
	for i in coupes.size() - 1:
		for k in PANS:
			var f: Array = []
			for e: Array in [[i, k], [i + 1, k + 1], [i + 1, k], [i, k], [i, k + 1], [i + 1, k + 1]]:
				var q: Array = coupes[e[0]]
				var t: float = TAU * (int(e[1]) % PANS) / PANS + TAU / 12.0
				f.append([Vector3(cos(t) * q[1], sin(t) * q[2], 0.5 - q[0]), Vector3(cos(t) / q[1], sin(t) / q[2], 0.0).normalized(), Vector2(q[0], 0.5 + 0.5 * sin(t))])
			for s: Array in f:
				pos.append(s[0])
				nrm.append(s[1])
				uv.append(s[2])
	var plat := func(a: Array, n: Vector3) -> void:
		for s: Array in a:
			pos.append(s[0])
			nrm.append(n)
			uv.append(s[1])
	# Queue fourchue, nageoire du dos, nageoire du ventre.
	plat.call([[Vector3(0, 0.0, -0.30), Vector2(0.84, 0.5)], [Vector3(0, 0.135, -0.52), Vector2(1.0, 0.62)], [Vector3(0, 0.0, -0.42), Vector2(0.94, 0.5)]], Vector3.RIGHT)
	plat.call([[Vector3(0, 0.0, -0.30), Vector2(0.84, 0.5)], [Vector3(0, 0.0, -0.42), Vector2(0.94, 0.5)], [Vector3(0, -0.125, -0.51), Vector2(1.0, 0.38)]], Vector3.RIGHT)
	plat.call([[Vector3(0, 0.140, 0.24), Vector2(0.87, 0.9)], [Vector3(0, 0.205, 0.02), Vector2(0.95, 1.0)], [Vector3(0, 0.105, -0.12), Vector2(0.90, 0.9)]], Vector3.RIGHT)
	plat.call([[Vector3(0, -0.125, 0.02), Vector2(0.87, 0.1)], [Vector3(0, -0.075, -0.15), Vector2(0.90, 0.1)], [Vector3(0, -0.175, -0.12), Vector2(0.95, 0.0)]], Vector3.RIGHT)
	for c: float in [-1.0, 1.0]:
		plat.call([[Vector3(0.080 * c, -0.02, 0.24), Vector2(0.88, 0.45)], [Vector3(0.155 * c, -0.07, 0.10), Vector2(0.95, 0.4)], [Vector3(0.080 * c, -0.06, 0.16), Vector2(0.88, 0.4)]], Vector3(c, 0.4, 0.0).normalized())
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = pos
	t[Mesh.ARRAY_NORMAL] = nrm
	t[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m
