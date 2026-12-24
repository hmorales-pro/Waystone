extends Node3D
## Terres lointaines : tout le monde de la seed, à grands pas (8 blocs), par
## dalles que l'œil écarte. Fabriqué une fois, en tâches de fond ; purement
## visuel (rien n'est lu des voxels). Le shader ne montre que ce qui dépasse le
## terrain dessiné.

const PAS := 8
const DALLE := 32 # cases par côté d'une dalle
const RAVINES := 18.0 # creux des ravines sur les pentes de roche les plus raides (blocs)
const RAVINE_RAIDE := 2.4 # pente où elles sont les plus profondes
const SOUS := 1.6 # un peu sous le vrai sol, pour ne jamais le percer

const TACHES := 2 # dalles calculées à la fois
const TACHES_PRESSEES := 12 # derrière le voile de l'arrivée

var taches_max := TACHES
var shape: WorldShape
var matiere: Material
var finesse := 1.0 # GeometryInstance3D.lod_bias
var _taches: Array = []
var _suite: Array[Vector2i] = []


func _ready() -> void:
	var n := ceili(float(WS.WORLD_SIZE) / (PAS * DALLE))
	for z in n:
		for x in n:
			_suite.append(Vector2i(x, z))


func pret() -> bool:
	return _suite.is_empty() and _taches.is_empty()


func _process(_d: float) -> void:
	for i in range(_taches.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_taches[i][0]):
			WorkerThreadPool.wait_for_task_completion(_taches[i][0])
			_montrer(_taches[i][1])
			_taches.remove_at(i)
	while _taches.size() < taches_max and not _suite.is_empty():
		var out := []
		var k: Vector2i = _suite.pop_front()
		var s := shape
		_taches.append([WorkerThreadPool.add_task(func() -> void: _dalle(s, k, out), taches_max > TACHES), out])
	if pret():
		set_process(false)


func _exit_tree() -> void:
	for t: Array in _taches:
		WorkerThreadPool.wait_for_task_completion(t[0])
	_taches.clear()


func _montrer(out: Array) -> void:
	if out.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = (out[0] as ImporterMesh).get_mesh()
	mi.lod_bias = finesse
	mi.material_override = matiere
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Point du monde (blocs) d'un nœud de la grille, un peu écarté de sa place : une
## montagne ne montre ni quadrillage ni arête droite. Le même vu de deux dalles.
static func _point(gx: int, gz: int) -> Vector2i:
	var t := WorldFeatures.hash2(92, gx, gz)
	var p := Vector2i(gx * PAS + (t & 0xFF) % 7 - 3, gz * PAS + ((t >> 8) & 0xFF) % 7 - 3)
	return p.clamp(Vector2i.ZERO, Vector2i.ONE * (WS.WORLD_SIZE - 1))


static func _dalle(s: WorldShape, k: Vector2i, out: Array) -> void:
	# Ravines : la roche raide se creuse, jamais au-dessus du vrai relief.
	var creux := FastNoiseLite.new()
	creux.seed = 77
	creux.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	creux.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	creux.fractal_octaves = 2
	creux.frequency = 0.013
	# Crêtes entaillées : jamais une pointe en triangle parfait.
	var dents := FastNoiseLite.new()
	dents.seed = 78
	dents.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	dents.fractal_octaves = 2
	dents.frequency = 0.034
	var w := DALLE + 5
	var h := PackedFloat32Array()
	var cc := PackedColorArray()
	var mer := true
	for z in w:
		for x in w:
			var v := _point(k.x * DALLE + x - 2, k.y * DALLE + z - 2)
			var gx := v.x
			var gz := v.y
			var c := s.column(gx, gz)
			var y := float(c.x)
			var t := float(WorldFeatures.hash2(91, gx, gz) & 0xFF) / 255.0
			var couleur := Color(0.27, 0.40, 0.11)
			match c.y:
				Biomes.FOREST:
					couleur = Color(0.13, 0.26, 0.10)
				Biomes.MARSH:
					couleur = Color(0.26, 0.30, 0.10)
				Biomes.MOUNTAINS:
					couleur = Color(0.33, 0.38, 0.20)
				Biomes.BEACH:
					couleur = Color(0.72, 0.56, 0.36)
			if c.z == Blocks.SNOW:
				couleur = Color(0.86, 0.88, 0.94)
			elif c.z == Blocks.STONE:
				couleur = Color(0.46, 0.405, 0.345)
			elif c.z == Blocks.SAND:
				couleur = Color(0.72, 0.56, 0.36)
			# Cimes des bois : le relief se bombe, inégal.
			if c.y == Biomes.FOREST and c.x > WS.SEA_LEVEL:
				y += 2.5 + t * 4.5
			h.append(y)
			cc.append(couleur)
			mer = mer and c.x < WS.SEA_LEVEL - 1
	if mer:
		return
	var brut := h.duplicate()
	var fonds := PackedFloat32Array() # part de ravine, 0 à 1 (COLOR.a)
	fonds.resize(w * w)
	for z in range(1, w - 1):
		for x in range(1, w - 1):
			var i := z * w + x
			var pente := Vector2(brut[i + 1] - brut[i - 1], brut[i + w] - brut[i - w]).length() / (2.0 * PAS)
			var v := _point(k.x * DALLE + x - 2, k.y * DALLE + z - 2)
			var gx := v.x
			var gz := v.y
			fonds[i] = smoothstep(0.45, 1.1, pente) * clampf(0.5 - 0.5 * creux.get_noise_2d(gx, gz), 0.0, 1.0) \
				* clampf(pente / RAVINE_RAIDE, 0.35, 1.0)
			var cime := smoothstep(WS.SEA_LEVEL + 38.0, WS.SEA_LEVEL + 70.0, brut[i]) * smoothstep(0.20, 0.60, pente)
			fonds[i] = minf(1.0, fonds[i] + cime * clampf(0.35 + 0.65 * dents.get_noise_2d(gx, gz), 0.0, 1.0) * 0.55)
			# Une aiguille perdue au loin s'émousse : elle dépasse de tous ses voisins.
			var voisins := (brut[i - 1] + brut[i + 1] + brut[i - w] + brut[i + w]) * 0.25
			fonds[i] = minf(1.0, fonds[i] + 0.42 * smoothstep(8.0, 30.0, brut[i] - voisins))
			h[i] -= fonds[i] * RAVINES
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var place := PackedInt32Array()
	place.resize(w * w)
	for z in range(2, w - 2):
		for x in range(2, w - 2):
			var i := z * w + x
			var n := Vector3(h[i - 1] - h[i + 1], 2.0 * PAS, h[i - w] - h[i + w]).normalized()
			var c := cc[i]
			var raide := smoothstep(0.16, 0.34, 1.0 - n.y)
			c = c.lerp(Color(0.45, 0.40, 0.345), raide * (0.55 if c.r > 0.8 else 1.0))
			c.a = fonds[i]
			place[i] = pos.size()
			var v := _point(k.x * DALLE + x - 2, k.y * DALLE + z - 2)
			pos.append(Vector3(v.x, h[i] - SOUS, v.y))
			nrm.append(n)
			col.append(c)
	for z in range(2, w - 3):
		for x in range(2, w - 3):
			var i := z * w + x
			if maxf(maxf(h[i], h[i + 1]), maxf(h[i + w], h[i + w + 1])) < WS.SEA_LEVEL - 0.5:
				continue
			var a := place[i]
			var b := place[i + 1]
			var c := place[i + w]
			var d := place[i + w + 1]
			if absf(h[i] - h[i + w + 1]) < absf(h[i + 1] - h[i + w]):
				idx.append_array([a, b, d, a, d, c])
			else:
				idx.append_array([a, b, c, b, d, c])
	if idx.is_empty():
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = idx
	out.append(AllureOutils.allegeable(a))
