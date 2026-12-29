class_name BlockStructure
extends RefCounted
## Petite grille de blocs qui n'appartient pas au terrain : les blocs d'une
## structure mobile (radeau, et plus tard la montgolfière).
## Les blocs sont affichés comme ceux du terrain (mêmes ouvrages, même
## bibliothèque) et ont leurs propres collisions. Coordonnées locales : la
## cellule (x, y, z) occupe le cube [x, x+1] × [y, y+1] × [z, z+1].
##
## Un bloc inconnu de ce jeu garde son id d'origine (get_raw_block) et se montre
## en caisse fantôme (Blocks.UNKNOWN), comme dans ChunkEdits.

var _blocks := {} # Vector3i -> id de bloc, d'origine
var _bounds := AABB()
var _bounds_known := false


## Dessin des blocs. `prepare` fait tout le calcul, sans rien envoyer à la carte
## graphique : un thread peut s'en charger. `mesh` envoie (thread principal).
class Drawing:
	var _shown: Dictionary # Vector3i -> id montré
	var _allure: Allure # null : en cubes
	var _work: OuvrageMesh
	var _left: Dictionary # ce qu'aucune allure ne dessine
	var _sills: ArrayMesh # le dedans peint derrière les portes

	func _init(shown: Dictionary, allure: Allure) -> void:
		_shown = shown
		_allure = allure

	func prepare() -> void:
		_left = _shown
		if _allure != null:
			_work = OuvrageMesh.new()
			_left = _work.construire_a_bord(_shown, _allure)
			_sills = _allure.huis_a_bord(_shown, _work)

	func mesh() -> Mesh:
		return BlockStructure._cubes(_left, _work.maillage(_allure, true) if _work != null else null)

	## Le dedans peint des portes, à montrer à part (il ne porte pas d'ombre), ou null.
	func sills() -> MeshInstance3D:
		if _sills == null:
			return null
		var mi := MeshInstance3D.new()
		mi.mesh = _sills
		mi.material_override = _allure.matiere_seuil()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi

	## Feux allumés (haut des flammes, coordonnées locales) : leur fumée s'y met.
	func hearths() -> PackedVector3Array:
		return _work.foyers if _work != null else PackedVector3Array()


## Structure faite des blocs `blocks` (Vector3i -> id).
static func from_blocks(blocks: Dictionary) -> BlockStructure:
	var s := BlockStructure.new()
	s._blocks = blocks.duplicate()
	return s


## Octets par bloc sur le réseau : la case (x, y, z), puis l'id sur 16 bits.
const BYTES_PER_BLOCK := 5


## Les blocs pour le réseau, ids d'origine compris ; relus par from_bytes.
func to_bytes() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_blocks.size() * BYTES_PER_BLOCK)
	var at := 0
	for c: Vector3i in _blocks:
		out.encode_s8(at, c.x)
		out.encode_s8(at + 1, c.y)
		out.encode_s8(at + 2, c.z)
		out.encode_u16(at + 3, _blocks[c])
		at += BYTES_PER_BLOCK
	return out


static func from_bytes(bytes: PackedByteArray) -> BlockStructure:
	var s := BlockStructure.new()
	for at in range(0, bytes.size() - BYTES_PER_BLOCK + 1, BYTES_PER_BLOCK):
		s.set_block(Vector3i(bytes.decode_s8(at), bytes.decode_s8(at + 1), bytes.decode_s8(at + 2)), bytes.decode_u16(at + 3))
	return s


func set_block(cell: Vector3i, block_id: int) -> void:
	_bounds_known = false
	if block_id == Blocks.AIR:
		_blocks.erase(cell)
	else:
		_blocks[cell] = block_id


## Bloc tel qu'on le montre.
func get_block(cell: Vector3i) -> int:
	return Blocks.shown(_blocks.get(cell, Blocks.AIR))


## Id d'origine, même inconnu de ce jeu.
func get_raw_block(cell: Vector3i) -> int:
	return _blocks.get(cell, Blocks.AIR)


## Toutes les cellules occupées : Vector3i -> id d'origine (copie).
func get_blocks() -> Dictionary:
	return _blocks.duplicate()


func get_block_count() -> int:
	return _blocks.size()


## Boîte englobante des cellules occupées (coordonnées locales).
func get_bounds() -> AABB:
	if _bounds_known or _blocks.is_empty():
		return _bounds if _bounds_known else AABB()
	var lo := Vector3i(1 << 30, 1 << 30, 1 << 30)
	var hi := -lo
	for c: Vector3i in _blocks:
		lo = lo.min(c)
		hi = hi.max(c)
	_bounds = AABB(Vector3(lo), Vector3(hi - lo + Vector3i.ONE))
	_bounds_known = true
	return _bounds


## Premier bloc touché par un rayon (coordonnées locales) de `length` blocs au
## plus : {cell, normal (face touchée, nulle si l'on part de dedans), distance},
## ou {} si rien ne l'est.
func raycast(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	if not from.is_finite() or not dir.is_finite() or dir.is_zero_approx():
		return {}
	var d := dir.normalized()
	# D'abord la boîte : la plupart des rayons passent à côté.
	var box := get_bounds()
	if not box.has_point(from) and box.intersects_segment(from, from + d * length) == null:
		return {}
	var cell := Vector3i(from.floor())
	var step := Vector3i(d.sign())
	# Distance le long du rayon à la prochaine face de chaque axe, et entre deux faces.
	var next := Vector3(INF, INF, INF)
	var each := Vector3(INF, INF, INF)
	for i in 3:
		if step[i] != 0:
			each[i] = absf(1.0 / d[i])
			next[i] = (cell[i] + (1 if step[i] > 0 else 0) - from[i]) / d[i]
	var normal := Vector3i.ZERO
	var travelled := 0.0
	while travelled <= length:
		if _blocks.has(cell):
			return {"cell": cell, "normal": normal, "distance": travelled}
		var axis := next.min_axis_index()
		travelled = next[axis]
		next[axis] += each[axis]
		cell[axis] += step[axis]
		normal = Vector3i.ZERO
		normal[axis] = -step[axis]
	return {}


## Dessin des blocs, à préparer. Avec le relief sans cubes, l'allure les dessine en
## ouvrages, comme à terre ; ce qu'elle ne dessine pas reste en cubes.
func drawing() -> Drawing:
	var shown := {}
	for c: Vector3i in _blocks:
		shown[c] = Blocks.shown(_blocks[c])
	return Drawing.new(shown, VisualSettings.allure() if VisualSettings.relief() else null)


## Maillage des blocs, tout de suite.
func build_mesh() -> Mesh:
	var d := drawing()
	d.prepare()
	return d.mesh()


## Ajoute à `mesh` les blocs `blocks` en cubes (faces cachées retirées par le
## mesher de Voxel Tools), aux coordonnées locales.
static func _cubes(blocks: Dictionary, mesh: ArrayMesh) -> ArrayMesh:
	if blocks.is_empty():
		return mesh
	var lo := Vector3i(1 << 30, 1 << 30, 1 << 30)
	var hi := -lo
	for c: Vector3i in blocks:
		lo = lo.min(c)
		hi = hi.max(c)
	# Le mesher demande une bordure d'une cellule vide autour des données, et la
	# retire lui-même : son maillage commence à la première cellule de données.
	var size := hi - lo + Vector3i.ONE * 3
	var buffer := VoxelBuffer.new()
	buffer.create(size.x, size.y, size.z)
	for c: Vector3i in blocks:
		var p := c - lo + Vector3i.ONE
		buffer.set_voxel(blocks[c], p.x, p.y, p.z, VoxelBuffer.CHANNEL_TYPE)
	var mesher := VoxelMesherBlocky.new()
	mesher.library = BlockLibrary.get_shared_library()
	var cubes := mesher.build_mesh(buffer, BlockLibrary.get_structure_materials())
	if cubes == null:
		return mesh
	var out := mesh if mesh != null else ArrayMesh.new()
	for i in cubes.get_surface_count():
		var arrays := cubes.surface_get_arrays(i)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, Vector3(lo)) * at
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, cubes.surface_get_format(i) & ~Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
		out.surface_set_material(out.get_surface_count() - 1, cubes.surface_get_material(i))
	return out


## Formes de collision des blocs solides : une boîte par bloc, ou, `merged`, le
## moins de boîtes possible, sans arête au milieu d'un pont ni d'un mur.
func build_collision_shapes(merged := false) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for box: AABB in solid_boxes(merged):
		var shape := BoxShape3D.new()
		shape.size = box.size
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = box.get_center()
		out.append(cs)
	return out


## Boîtes pleines de la structure (coordonnées locales). Fusion : chaque boîte
## grandit en largeur, puis en longueur, puis en hauteur.
func solid_boxes(merged: bool) -> Array[AABB]:
	var solid: Array[Vector3i] = []
	for c: Vector3i in _blocks:
		if Blocks.is_solid(Blocks.shown(_blocks[c])):
			solid.append(c)
	var out: Array[AABB] = []
	if not merged:
		for c in solid:
			out.append(AABB(Vector3(c), Vector3.ONE))
		return out
	# Les cases pleines qui restent, à plat : rangée par rangée, étage par étage (un
	# bloc de plus à bord doit tenir dans une image, docs/plan_jalon11.md §5.2).
	var from := Vector3i(get_bounds().position)
	var size := Vector3i(get_bounds().size)
	var left := PackedByteArray()
	left.resize(size.x * size.y * size.z)
	for c in solid:
		var p := c - from
		left[p.x + size.x * (p.z + size.z * p.y)] = 1
	var i := left.find(1) # de bas en haut : les ponts d'abord
	while i >= 0:
		var p := Vector3i(i % size.x, i / (size.x * size.z), (i / size.x) % size.z)
		out.append(AABB(Vector3(from + p), Vector3(_take_box(left, size, p, i))))
		i = left.find(1, i)
	return out


## Retire de `left` la plus grande boîte qui y commence en `p` (rang `at`), et rend
## sa taille.
static func _take_box(left: PackedByteArray, size: Vector3i, p: Vector3i, at: int) -> Vector3i:
	var row := size.x
	var floor_size := size.x * size.z
	var box := Vector3i.ONE
	while p.x + box.x < size.x and left[at + box.x] == 1:
		box.x += 1
	while p.z + box.z < size.z and _is_full(left, at + box.z * row, box.x, 1, row):
		box.z += 1
	while p.y + box.y < size.y and _is_full(left, at + box.y * floor_size, box.x, box.z, row):
		box.y += 1
	for y in box.y:
		for z in box.z:
			for x in box.x:
				left[at + x + z * row + y * floor_size] = 0
	return box


## Vrai si les `wide` × `long` cases d'un même étage, à partir du rang `at`, sont pleines.
static func _is_full(left: PackedByteArray, at: int, wide: int, long: int, row: int) -> bool:
	for z in long:
		for x in wide:
			if left[at + x + z * row] == 0:
				return false
	return true
