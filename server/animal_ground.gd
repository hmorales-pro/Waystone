class_name AnimalGround
extends RefCounted
## Le sol des bêtes (jalon 10, serveur) : ce qu'une bête doit savoir d'une
## colonne pour y poser les pieds, calculé une fois et gardé en mémoire.
##
## Jamais de voxel lu : loin de l'hôte, rien n'est chargé (et un serveur dédié
## ne chargera rien). Le relief vient de WorldShape (un seul column() par
## colonne), les arbres générés de WorldFeatures, les constructions et les
## trous de ChunkEdits. Un bloc d'id inconnu est un mur : ChunkEdits le montre
## comme Blocks.UNKNOWN, plein.
##
## Pieds : sur le plus haut bloc plein qui n'est ni un tronc ni un feuillage
## générés, à WS.ANIMAL_GROUND_PROBE blocs au plus de la surface d'origine
## (dessous si l'on a creusé, dessus si l'on a construit). La colonne est
## fermée si un bloc plein (tronc, feuillage bas) occupe les pieds ou la tête :
## les bêtes passent sous les couronnes et contournent les troncs. Une nageuse
## demande WS.ANIMAL_SWIM_MIN_DEPTH blocs d'eau et rien de construit sur
## WS.ANIMAL_SWIM_HEADROOM blocs au-dessus.
##
## Interdit aux bêtes (mis en cache avec la colonne) : zones de base, zones
## protégées des pierres de chemin, garde du départ. À part, recalculées quand
## un radeau bouge : les colonnes qu'il couvre, même échoué.
##
## Budget : au plus WS.ANIMAL_GROUND_NEW_PER_FRAME appels à column() par image
## physique (begin_frame) ; au-delà, `column` répond PENDING et la bête
## attend. Une colonne dont un bloc change est relue tout de suite, sans
## recalculer son relief.

## Réponses de `column` et de `feet_on` : pas encore calculée ; fermée.
const PENDING := -1
const CLOSED := -2

## Allures : ce que l'eau permet.
enum Moves { WALK, WADE, SWIM }

# Une colonne tient dans un entier : hauteur des pieds, blocs d'eau au-dessus
# d'eux, blocs d'eau d'affilée sous la surface (nageuses ; 0 sous un ponton),
# blocs libres au-dessus des pieds (0 à 2), interdite aux bêtes ou non, et si
# cette interdiction est à jour.
const _FEET_MASK := 0x1FF
const _WATER_SHIFT := 9
const _WATER_MASK := 0xF
const _SWIM_SHIFT := 13
const _SWIM_MASK := 0xF
const _FREE_SHIFT := 17
const _FREE_MASK := 0x3
const _ZONE := 1 << 19
const _ZONE_KNOWN := 1 << 20
## Blocs d'air demandés par la plus haute des bêtes (Animals.body_blocks).
const _BODY_MAX := 2
# Relief d'une colonne : hauteur, et bloc du dessus.
const _H_MASK := 0x3FF
const _TOP_SHIFT := 10

var shape: WorldShape
var edits: ChunkEdits
var bases: BaseManager
## Peut être null (tests) ; sinon sait que ses zones peuvent être inconnues.
var waystones: WaystoneKeeper
var spawn := Vector2i.ZERO
## Augmente à chaque changement (bloc, zone) : une bête ne revérifie sa place
## que s'il a changé, ou si un radeau est sur elle (under_raft).
var version := 0
## Appels à WorldShape.column, tronc des arbres compris (tests, banc).
var shape_calls := 0
## Colonnes nouvelles calculées (banc).
var columns_computed := 0
## Radeaux dont les colonnes ont été relevées (banc, tests).
var rafts_read := 0

var _natural := {} # Vector2i -> int (relief)
var _columns := {} # Vector2i -> int (voir plus haut)
var _trees := {} # cellule d'arbre (Vector2i) -> Vector4i (WorldFeatures.tree_cell)
var _new_left := WS.ANIMAL_GROUND_NEW_PER_FRAME
var _raft_columns := {} # Vector2i -> nombre de radeaux qui la couvrent
var _raft_places := {} # id -> [position, cap, colonnes, révision] du dernier relevé


func _init(p_shape: WorldShape, p_edits: ChunkEdits, p_spawn: Vector3, p_bases: BaseManager = null,
		p_waystones: WaystoneKeeper = null) -> void:
	shape = p_shape
	edits = p_edits
	spawn = HerdSites.spawn_column(p_spawn)
	bases = p_bases
	waystones = p_waystones


## Nouvelle image physique : le budget de colonnes nouvelles est rendu.
func begin_frame() -> void:
	_new_left = WS.ANIMAL_GROUND_NEW_PER_FRAME


func cached_count() -> int:
	return _natural.size()


# --- Lire une colonne ------------------------------------------------------------------

## La colonne `c` (à passer à feet_on, in_zone, water_depth), ou PENDING si
## elle n'est pas encore calculée et que le budget de l'image est épuisé
## (`force` : la calculer quand même, sur le budget ; réservé au réveil d'un
## troupeau, à une bête coincée et à celle qui cherche une place libre).
func column(c: Vector2i, force := false) -> int:
	var v: int = _columns.get(c, PENDING)
	if v >= 0 and (v & _ZONE_KNOWN) != 0:
		return v
	if v < 0:
		if not WorldShape.is_inside(c.x, c.y):
			return 0 # rien de libre : fermée à toutes
		v = _read(c, force)
		if v < 0:
			return v
	v &= ~_ZONE
	if forbidden(c, v & _FEET_MASK):
		v |= _ZONE
	v |= _ZONE_KNOWN
	_columns[c] = v
	return v


## Hauteur des pieds d'une bête d'allure `moves` et de `body` blocs de haut
## (Animals.body_blocks) sur la colonne `v`, ou CLOSED (tronc, mur, eau qui ne
## convient pas).
static func feet_on(v: int, moves: Moves, body: int) -> int:
	if moves == Moves.SWIM:
		return WS.SEA_LEVEL - WS.ANIMAL_SWIM_DROP if (v >> _SWIM_SHIFT) & _SWIM_MASK >= WS.ANIMAL_SWIM_MIN_DEPTH else CLOSED
	if (v >> _FREE_SHIFT) & _FREE_MASK < body:
		return CLOSED
	if (v >> _WATER_SHIFT) & _WATER_MASK > (WS.ANIMAL_WADE_MAX_DEPTH if moves == Moves.WADE else 0):
		return CLOSED
	return v & _FEET_MASK


## Vrai si la colonne `v` est interdite aux bêtes (base, pierre de chemin,
## garde du départ).
static func in_zone(v: int) -> bool:
	return v & _ZONE != 0


## Vrai si la colonne `c` est dans la garde du départ.
func near_spawn(c: Vector2i) -> bool:
	return HerdSites.chebyshev(c, spawn) <= WS.ANIMAL_SPAWN_KEEP_OUT


## Hauteur des pieds sur la colonne, ouverte ou non (le plus haut bloc plein).
static func walk_y(v: int) -> int:
	return v & _FEET_MASK


## Blocs d'eau au-dessus du sol de la colonne `v`.
static func water_depth(v: int) -> int:
	return (v >> _WATER_SHIFT) & _WATER_MASK


## Allure d'une espèce pour `feet_on`.
static func moves_of(def: Dictionary) -> Moves:
	match def["moves"]:
		"swim":
			return Moves.SWIM
		"wade":
			return Moves.WADE
	return Moves.WALK


## Vrai si une bête à pied tient encore en `feet` sur la colonne `c` : un bloc
## plein sous elle, rien dans son corps, une eau qui lui convient. Pour une
## bête passée sous un toit (posé au-dessus d'elle) : le sol de la colonne est
## alors le toit, mais elle n'est prise dans rien.
func holds(c: Vector2i, feet: int, moves: Moves, body: int) -> bool:
	if moves == Moves.SWIM or not _solid(c, feet - 1):
		return false
	for i in body:
		if _solid(c, feet + i):
			return false
	var depth := 0
	for y in range(feet, WS.SEA_LEVEL):
		if _block(c, y) == Blocks.WATER:
			depth += 1
	return depth <= (WS.ANIMAL_WADE_MAX_DEPTH if moves == Moves.WADE else 0)


# --- Ce qui change ---------------------------------------------------------------------

## World.block_changed : la colonne du bloc est à relire (son relief est gardé).
## Même absente du cache (oubliée depuis), une bête peut s'y tenir.
func block_changed(pos: Vector3i, _block_id: int) -> void:
	_columns.erase(Vector2i(pos.x, pos.z))
	version += 1


## Une base est née ou a disparu : les interdictions des colonnes de sa zone
## `rect` sont à revoir.
func zones_changed(rect: Rect2i) -> void:
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, z)
			var v: int = _columns.get(c, PENDING)
			if v >= 0:
				_columns[c] = v & ~_ZONE_KNOWN
	version += 1


## Relève les colonnes couvertes par les radeaux (une fois par image, après
## VehicleManager.step) : seulement celles d'un radeau qui a bougé ou grandi, est
## apparu ou a disparu (un monde garde un radeau par joueur passé, presque tous à
## l'arrêt).
func update_rafts(vehicles: VehicleManager) -> void:
	for id: int in vehicles.rafts:
		var r: VehicleManager.RaftData = vehicles.rafts[id]
		var was: Variant = _raft_places.get(id)
		if was != null:
			if was[0] == r.position and was[1] == r.yaw and was[3] == r.revision:
				continue
			_uncover(was[2])
		var columns := {}
		for p in Raft.footprint(r.position, r.yaw, r.shape):
			columns[Vector2i(floori(p.x), floori(p.y))] = true
		for c: Vector2i in columns:
			_raft_columns[c] = int(_raft_columns.get(c, 0)) + 1
		_raft_places[id] = [r.position, r.yaw, columns, r.revision]
		rafts_read += 1
	if _raft_places.size() > vehicles.rafts.size():
		for id: int in _raft_places.keys():
			if not vehicles.rafts.has(id):
				_uncover(_raft_places[id][2])
				_raft_places.erase(id)


## Un radeau n'est plus sur ces colonnes (un autre peut y être encore).
func _uncover(columns: Dictionary) -> void:
	for c: Vector2i in columns:
		var left := int(_raft_columns[c]) - 1
		if left > 0:
			_raft_columns[c] = left
		else:
			_raft_columns.erase(c)


## Vrai si un radeau couvre la colonne.
func under_raft(c: Vector2i) -> bool:
	return _raft_columns.has(c)


## Oublie les colonnes à `radius` blocs ou moins (carré) de `center` : un
## troupeau s'endort.
func free_around(center: Vector2i, radius: int) -> void:
	for x in range(center.x - radius, center.x + radius + 1):
		for z in range(center.y - radius, center.y + radius + 1):
			var c := Vector2i(x, z)
			if _natural.erase(c):
				_columns.erase(c)
	var lo := _tree_cell_of(center - Vector2i(radius, radius))
	var hi := _tree_cell_of(center + Vector2i(radius, radius))
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			_trees.erase(Vector2i(x, z))


# --- Calcul ----------------------------------------------------------------------------

## Colonne interdite aux bêtes, des pieds en `feet` : garde du départ, base, zone
## protégée d'une pierre.
func forbidden(c: Vector2i, feet: int) -> bool:
	if near_spawn(c):
		return true
	if bases != null and bases.base_at(c.x, c.y) != null:
		return true
	return waystones != null and not waystones.build_refusal(Vector3i(c.x, feet, c.y)).is_empty()


static func _tree_cell_of(c: Vector2i) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(c.x, WS.TREE_CELL), WorldFeatures.cell_of(c.y, WS.TREE_CELL))


## Relief de la colonne `c` (et l'arbre de sa cellule), calculé une fois ;
## PENDING si le budget ne le permet pas.
func _relief(c: Vector2i, force: bool) -> int:
	var nat: int = _natural.get(c, PENDING)
	if nat >= 0:
		return nat
	var cell := _tree_cell_of(c)
	var cost := 1 if _trees.has(cell) else 2
	if not force and _new_left < cost:
		return PENDING
	if _natural.size() >= WS.ANIMAL_GROUND_CACHE_MAX:
		_evict()
		cost = 2 # les arbres sont partis aussi
	_new_left -= cost
	shape_calls += cost
	columns_computed += 1
	if cost == 2:
		_trees[cell] = WorldFeatures.tree_cell(shape, cell.x, cell.y)
	var col := shape.column(c.x, c.y)
	nat = col.x | (col.z << _TOP_SHIFT)
	_natural[c] = nat
	return nat


## Fait de la place : les colonnes les plus anciennes partent.
func _evict() -> void:
	var old: Array[Vector2i] = []
	for c: Vector2i in _natural:
		old.append(c)
		if old.size() >= WS.ANIMAL_GROUND_EVICT:
			break
	for c in old:
		_natural.erase(c)
		_columns.erase(c)
	_trees.clear()


## Tranches de l'arbre généré de la colonne (WorldFeatures.tree_span_in), de
## hauteur `h`.
func _tree(c: Vector2i, h: int) -> Vector4i:
	var cell := _tree_cell_of(c)
	if not _trees.has(cell):
		shape_calls += 1
		_trees[cell] = WorldFeatures.tree_cell(shape, cell.x, cell.y)
	return WorldFeatures.tree_span_in(_trees[cell], c.x, c.y, h)


## Calcule la colonne `c`, sans son interdiction.
func _read(c: Vector2i, force: bool) -> int:
	var nat := _relief(c, force)
	if nat < 0:
		return PENDING
	var h := nat & _H_MASK
	var top := nat >> _TOP_SHIFT
	var lo := maxi(h - WS.ANIMAL_GROUND_PROBE, 0)
	var hi := mini(h + WS.ANIMAL_GROUND_PROBE, WS.WORLD_HEIGHT - 1)
	var edited := _has_edits(c, lo, hi + _BODY_MAX)
	var feet := h
	var free := 0
	if edited:
		feet = PENDING
		for y in range(hi, lo - 1, -1):
			var e := edits.get_block(Vector3i(c.x, y, c.y))
			if Blocks.is_solid(e if e >= 0 else WorldShape.column_block(h, top, y)):
				feet = y + 1
				break
	if feet >= 0:
		# Ni tronc, ni feuillage bas, ni bloc posé à hauteur des pieds et de la tête.
		var tree := _tree(c, h)
		while free < _BODY_MAX and not _body_blocked(c, feet + free, tree, edited):
			free += 1
	else:
		feet = h # creusée trop profond : pas de sol à portée, fermée
	var water := maxi(0, WS.SEA_LEVEL - feet)
	var swim := water
	if h < WS.SEA_LEVEL and (edited or _has_edits(c, WS.SEA_LEVEL - WS.ANIMAL_SWIM_MIN_DEPTH,
			WS.SEA_LEVEL + WS.ANIMAL_SWIM_HEADROOM - 1)):
		water = 0
		for y in range(feet, WS.SEA_LEVEL):
			if _block_in(c, y, h, top) == Blocks.WATER:
				water += 1
		var roofed := false
		for i in WS.ANIMAL_SWIM_HEADROOM:
			roofed = roofed or Blocks.is_solid(_block_in(c, WS.SEA_LEVEL + i, h, top))
		swim = 0
		while not roofed and swim < WS.ANIMAL_SWIM_MIN_DEPTH and _block_in(c, WS.SEA_LEVEL - 1 - swim, h, top) == Blocks.WATER:
			swim += 1
	elif h >= WS.SEA_LEVEL:
		# Creusé sous le niveau de la mer : un trou à sec (l'eau ne coule pas).
		water = 0
		swim = 0
	return feet | (mini(water, _WATER_MASK) << _WATER_SHIFT) | (mini(swim, _SWIM_MASK) << _SWIM_SHIFT) \
		| (free << _FREE_SHIFT)


## Vrai si la colonne a un bloc modifié possible entre `lo` et `hi` : son
## chunk en a (la plupart n'en ont aucun, rien d'autre n'est alors lu).
func _has_edits(c: Vector2i, lo: int, hi: int) -> bool:
	var first := ChunkEdits.chunk_of(Vector3i(c.x, lo, c.y))
	var last := ChunkEdits.chunk_of(Vector3i(c.x, hi, c.y))
	for y in range(first.y, last.y + 1):
		if edits.has_chunk(Vector3i(first.x, y, first.z)):
			return true
	return false


func _body_blocked(c: Vector2i, y: int, tree: Vector4i, edited: bool) -> bool:
	if edited:
		var e := edits.get_block(Vector3i(c.x, y, c.y))
		if e >= 0:
			return Blocks.is_solid(e)
	return (y >= tree.x and y < tree.y) or (y >= tree.z and y < tree.w)


## Bloc de la colonne, de relief (h, top), en y : posé, sinon du relief (sans
## arbre ni charbon : ni eau, ni air).
func _block_in(c: Vector2i, y: int, h: int, top: int) -> int:
	var e := edits.get_block(Vector3i(c.x, y, c.y))
	return e if e >= 0 else WorldShape.column_block(h, top, y)


func _block(c: Vector2i, y: int) -> int:
	var nat := _relief(c, true)
	return _block_in(c, y, nat & _H_MASK, nat >> _TOP_SHIFT)


## Vrai si le bloc en y est plein, arbres générés compris.
func _solid(c: Vector2i, y: int) -> bool:
	var e := edits.get_block(Vector3i(c.x, y, c.y))
	if e >= 0:
		return Blocks.is_solid(e)
	var nat := _relief(c, true)
	var h := nat & _H_MASK
	if y < h:
		return Blocks.is_solid(WorldShape.column_block(h, nat >> _TOP_SHIFT, y))
	var tree := _tree(c, h)
	return (y >= tree.x and y < tree.y) or (y >= tree.z and y < tree.w)
