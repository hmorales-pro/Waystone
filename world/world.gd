class_name World
extends VoxelTerrain
## Le terrain voxel. Configuré à partir de la seed (et des modifications)
## reçues du serveur : client et serveur génèrent le même monde chacun de leur
## côté, puis appliquent les mêmes modifications.

signal setup_done
## Émis à chaque bloc changé (par le serveur ou reçu du serveur).
signal block_changed(pos: Vector3i, block_id: int)
## Pareil, juste avant, avec ce qui était montré là ; seulement si cela change.
signal block_replaced(pos: Vector3i, before: int, after: int)

var shape: WorldShape
## Relief sans cubes affiché (client, ReliefView), ou null : anciens cubes, ou
## serveur sans affichage.
var relief: Node3D
var edits := ChunkEdits.new()
var _tool: VoxelTool
## Blocs modifiés alors que leur chunk n'était pas chargé : s'il était en cours
## de génération (le thread a déjà copié les modifications), il arrive sans ce
## changement. On le réapplique quand le chunk apparaît. pos -> heure (ms).
var _pending := {}
## Fenêtres du sol montré déjà calculées (case de la grille de WS.SHOWN_WINDOW
## -> ShownGround), oubliées dès qu'un bloc change tout près.
var _shown := {}


func setup(world_seed: int, p_edits: ChunkEdits = null) -> void:
	shape = WorldShape.new(world_seed)
	if p_edits != null:
		edits = p_edits
	generator = WorldGenerator.new(shape, edits)

	var mesher_blocky := VoxelMesherBlocky.new()
	mesher_blocky.library = BlockLibrary.get_world_library()
	mesher = mesher_blocky

	# Monde fini : rien n'est généré en dehors de ces bornes.
	bounds = AABB(Vector3.ZERO, Vector3(WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE))
	max_view_distance = WS.VIEW_DISTANCE if visible else WS.HIDDEN_TERRAIN_DISTANCE
	generate_collisions = true

	_tool = get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_TYPE
	setup_done.emit()


## Plus rien de ce terrain n'est dessiné (ReliefView et les allures montrent tout) :
## il ne sert plus qu'à viser, à toucher les ouvrages et à lire les blocs tout près
## du joueur ; plus loin, get_block déduit. Bâtir jusqu'à l'horizon des cubes que
## personne ne voit coûte, à chaque pas, du calcul et de la mémoire.
func hide_terrain() -> void:
	visible = false
	max_view_distance = WS.HIDDEN_TERRAIN_DISTANCE


func is_ready_for_play() -> bool:
	return shape != null


static func is_inside_world(pos: Vector3i) -> bool:
	return pos.x >= 0 and pos.z >= 0 and pos.y >= 0 \
		and pos.x < WS.WORLD_SIZE and pos.z < WS.WORLD_SIZE and pos.y < WS.WORLD_HEIGHT


## Hauteur des pieds pour se tenir dans la colonne (x, z) : premier y, en
## partant de la surface, avec deux blocs non solides (pieds et tête). Évite
## les troncs et feuillages générés et les constructions. Les blocs non chargés
## sont déduits de la seed et des modifications (get_block).
func standing_y(x: int, z: int) -> int:
	var y := shape.surface_height(x, z)
	while y < WS.WORLD_HEIGHT - 1:
		var feet := Vector3i(x, y, z)
		if not Blocks.is_solid(get_block(feet)) and not Blocks.is_solid(get_block(feet + Vector3i.UP)):
			return y
		y += 1
	return WS.WORLD_HEIGHT - 1


## Vrai si le terrain autour de `pos` est chargé et maillé (collisions prêtes).
func is_area_loaded(pos: Vector3, radius: int = 2) -> bool:
	var r := Vector3(radius, radius, radius)
	return is_area_meshed(AABB(pos - r, r * 2.0)) and (relief == null or relief.is_ready_at(pos))


## Vrai si le voxel est chargé en mémoire (on peut le lire et le modifier).
func is_block_loaded(pos: Vector3i) -> bool:
	return _tool != null and _tool.is_area_editable(AABB(Vector3(pos), Vector3.ONE))


## Bloc en `pos`. S'il n'est pas chargé, on le déduit de la seed et des
## modifications (toujours juste, juste plus lent).
func get_block(pos: Vector3i) -> int:
	if not is_inside_world(pos) or shape == null:
		return Blocks.AIR
	if is_block_loaded(pos):
		return _tool.get_voxel(pos)
	var edited := edits.get_block(pos)
	return edited if edited >= 0 else shape.block_at(pos.x, pos.y, pos.z)


## Change un bloc : enregistre la modification (pour la sauvegarde et les
## chunks rechargés plus tard) puis met à jour le terrain affiché.
## N'effectue AUCUNE validation : c'est le rôle du serveur. Un id inconnu est
## gardé tel quel dans le registre et montré comme Blocks.UNKNOWN.
func apply_block_change(pos: Vector3i, block_id: int) -> void:
	if not is_inside_world(pos) or shape == null:
		return
	# D'abord le registre : si le chunk est en cours de génération dans un
	# thread, il lira déjà la nouvelle valeur.
	var origin := shape.block_at(pos.x, pos.y, pos.z) # une seule lecture : c'est ce qui coûte
	var before := edits.get_block(pos)
	if before < 0:
		before = origin
	edits.set_block(pos, block_id, origin)
	var shown := Blocks.shown(block_id)
	if is_block_loaded(pos):
		_tool.set_voxel(pos, shown)
		_pending.erase(pos)
	else:
		_pending[pos] = Time.get_ticks_msec()
	_forget_shown(pos)
	if before != shown:
		block_replaced.emit(pos, before, shown)
	block_changed.emit(pos, shown)


# --- Sol montré (relief sans cubes, ShownGround) --------------------------------

## Hauteur montrée du sol naturel à la verticale de (x, z) : le pan le plus haut
## sous `y_max`, modifications comprises, NAN s'il n'y en a pas. Même valeur
## partout, serveur et clients, qu'on affiche ce relief ou les anciens cubes :
## elle ne dépend que de la seed et des modifications.
func shown_floor(x: float, z: float, y_max: float) -> float:
	var f := foothold(x, z, y_max)
	return NAN if f == null else f.y


## Comme shown_floor, avec la pente et le bloc de ce pan ; null s'il n'y en a pas.
func foothold(x: float, z: float, y_max: float) -> ShownGround.Foothold:
	if shape == null:
		return null
	var cx := floori(x)
	var cz := floori(z)
	var own := _shown_ground(cx, cz)
	var best := own.foothold(x, z, y_max)
	if best != null and own.edited_cols.is_empty():
		return best
	# Un pan de la colonne voisine peut déborder ici : fenêtres d'à côté aussi.
	var seen: Array[ShownGround] = [own]
	for k in 4:
		var g := _shown_ground(cx - 1 + 2 * (k & 1), cz - 1 + 2 * (k >> 1))
		if seen.has(g):
			continue
		seen.append(g)
		var f := g.foothold(x, z, y_max)
		if f != null and (best == null or f.y > best.y):
			best = f
	return best


## Contrée sous la position `pos` (clé du carnet, Journal.region_of), "" s'il n'y en a pas.
func region_at(pos: Vector3) -> String:
	var x := floori(pos.x)
	var z := floori(pos.z)
	var col := shape.column(x, z)
	return Journal.region_of(col.y, shape.continentalness(x, z), pos.y, col.x)


## Où se tiennent, ici, les pieds de ce qui est debout en (x, z) sur la face que
## la grille met à la hauteur `y` : sur le sol montré si un bloc naturel la porte
## et que ce relief est affiché, sinon `y` (ouvrage, tronc, anciens cubes).
func feet_y(x: float, z: float, y: int) -> float:
	if relief == null or not ShownGround.is_relief(get_block(Vector3i(floori(x), y - 1, floori(z)))):
		return y
	return shown_top(x, z, y)


## Hauteur montrée, ici, de ce qui porte l'objet posé dans la case `cell`.
func support_y(cell: Vector3i) -> float:
	return _shown_ground(cell.x, cell.z).appui(cell.x, cell.y, cell.z) if relief != null else float(cell.y)


## Hauteur montrée, en (x, z), de la face du dessus que la grille met à `y`.
func shown_top(x: float, z: float, y: int) -> float:
	var cell := Vector3i(floori(x), y, floori(z))
	var r := _shown_ground(cell.x, cell.z).top_range(cell.x, y, cell.z)
	var s := shown_floor(x, z, r.y + WS.SHOWN_TOUCH)
	return (r.x + r.y) * 0.5 if is_nan(s) or s < r.x - WS.RELIEF_HALF_STEP else s


## Hauteur des pieds, telle qu'affichée ici, de la place debout la plus proche
## de `p` dans sa colonne, à WS.SHOWN_GAP blocs au plus ; NAN s'il n'y en a pas.
func nearest_stand(p: Vector3) -> float:
	var best := NAN
	var x := floori(p.x)
	var z := floori(p.z)
	var gap := ceili(WS.SHOWN_GAP)
	for y in range(maxi(1, floori(p.y) - gap), mini(ceili(p.y) + gap, WS.WORLD_HEIGHT) + 1):
		if not Blocks.is_solid(get_block(Vector3i(x, y - 1, z))) or Blocks.is_solid(get_block(Vector3i(x, y, z))):
			continue
		var f := feet_y(p.x, p.z, y)
		if absf(f - p.y) <= WS.SHOWN_GAP and (is_nan(best) or absf(f - p.y) < absf(best - p.y)):
			best = f
	return best


## Vrai si le point `p` est dans ce qui se voit plein ici : un bloc, ou, avec le
## relief sans cubes, le dessous du sol montré.
func is_solid_seen(p: Vector3) -> bool:
	var c := Vector3i(p.floor())
	var id := get_block(c)
	var inside := Blocks.is_solid(id)
	if relief == null or inside and not ShownGround.is_relief(id):
		return inside
	# Face du sol la plus proche, au-dessus du point s'il est dans un bloc
	# naturel, au-dessous sinon : de quel côté du sol montré est-il ?
	for k in range(1, ceili(WS.SHOWN_GAP) + 1):
		var next := get_block(c + Vector3i(0, k if inside else -k, 0))
		if Blocks.is_solid(next) == inside:
			if inside and not ShownGround.is_relief(next):
				return true
			continue
		var face := c.y + k if inside else c.y - k + 1
		return (inside or ShownGround.is_relief(next)) and p.y < shown_top(p.x, p.z, face)
	return inside


## Ce qu'il faut ajouter à la hauteur des pieds `feet` d'un joueur du relief
## sans cubes pour les lire dans le repère de la grille : là où le sol montré est
## un demi-bloc sous la face du bloc qui porte, sauter puis poser sous soi compte
## comme si on sautait de cette face. 0 loin du sol naturel (ouvrage, tronc, eau).
func shift_to_grid(feet: Vector3) -> float:
	var f := foothold(feet.x, feet.z, feet.y + WS.SHOWN_TOUCH)
	if f == null or feet.y - f.y > WS.SHOWN_GAP:
		return 0.0
	for y in range(f.cell.y + 1, floori(feet.y) + 1):
		if Blocks.is_solid(get_block(Vector3i(floori(feet.x), y, floori(feet.z)))):
			return 0.0 # posé sur un ouvrage au-dessus de ce sol
	if f.is_top:
		return f.cell.y + 1.0 - f.y
	# Sur le flanc arrondi d'un trou ou d'une butte : le dessus du bloc sous les pieds.
	for y: int in [f.cell.y, f.cell.y - 1]:
		if Blocks.is_solid(get_block(Vector3i(floori(feet.x), y, floori(feet.z)))):
			return maxf(y + 1.0 - f.y, 0.0)
	return 0.0


## Vrai si un corps `box`, les pieds en `feet`, occupe la case `pos`, qu'on lise sa
## hauteur telle quelle ou dans le repère de la grille (shift_to_grid) : une case
## prise dans une seule des deux lectures ne l'est pas. Le serveur et le client du
## relief sans cubes jugent ainsi « sa propre place » de la même façon.
func body_fills(box: AABB, feet: Vector3, pos: Vector3i) -> bool:
	var block := AABB(Vector3(pos), Vector3.ONE)
	if not box.intersects(block):
		return false
	box.position.y += shift_to_grid(feet)
	return box.intersects(block)


## Fenêtre du sol montré qui contient la colonne (x, z) : le carré affiché s'il
## est à jour, sinon une petite, calculée une fois.
func _shown_ground(x: int, z: int) -> ShownGround:
	if relief != null:
		var square: ShownGround = relief.square_at(x, z)
		if square != null:
			return square
	var n := WS.SHOWN_WINDOW
	var key := Vector2i(floori(float(x) / n), floori(float(z) / n))
	var g: ShownGround = _shown.get(key)
	if g == null:
		if _shown.size() >= WS.SHOWN_WINDOWS_MAX:
			_shown.clear()
		ShownGround.prepare_tables()
		g = ShownGround.new()
		g.read(shape, edits, key.x * n, key.y * n, n)
		g.put_off_faces()
		_shown[key] = g
	return g


func _forget_shown(pos: Vector3i) -> void:
	if _shown.is_empty():
		return
	var n := WS.SHOWN_WINDOW
	var m := ShownGround.MARGIN
	for z in range(floori(float(pos.z - m) / n), floori(float(pos.z + m) / n) + 1):
		for x in range(floori(float(pos.x - m) / n), floori(float(pos.x + m) / n) + 1):
			_shown.erase(Vector2i(x, z))


func _process(_delta: float) -> void:
	if not _pending.is_empty():
		_apply_pending()


## Réapplique les modifications faites pendant la génération de leur chunk.
## Un chunk qui ne se charge pas : la génération lira le registre, on oublie.
func _apply_pending() -> void:
	var now := Time.get_ticks_msec()
	for pos: Vector3i in _pending.keys():
		if is_block_loaded(pos):
			var wanted := edits.get_block(pos)
			if wanted < 0:
				wanted = shape.block_at(pos.x, pos.y, pos.z)
			if _tool.get_voxel(pos) != wanted:
				_tool.set_voxel(pos, wanted)
			_pending.erase(pos)
		elif now - int(_pending[pos]) > int(WS.PENDING_EDIT_TIMEOUT * 1000.0):
			_pending.erase(pos)


func get_pending_count() -> int:
	return _pending.size()
