class_name WorldFeatures
extends RefCounted
## Éléments générés : arbres et gisements de charbon.
##
## Règle d'or : un élément est une fonction pure de (seed, coordonnées
## entières). Ni RandomNumberGenerator, ni état partagé : ces fonctions sont
## appelées depuis les threads du générateur.
##
## Le monde est découpé en cellules (WS.TREE_CELL pour les arbres, WS.ORE_CELL
## pour le charbon). Chaque cellule porte au plus un élément, qui tient dans la
## cellule : une colonne ne dépend donc que de sa cellule d'arbre et de sa
## cellule de gisement. Par colonne, chaque élément donne une tranche contiguë
## [début, fin[ de y, ce qui garde le remplissage par tranches du générateur.
## Un arbre ne remplace que de l'air, le charbon que de la pierre.

## Cellule sans arbre (tree_cell) ou sans gisement (ore_cell).
const NONE := Vector4i.ZERO
## Tranche vide.
const EMPTY_TREE := Vector4i.ZERO
const EMPTY_ORE := Vector2i.ZERO


## Hachage entier de (s, a, b) : 0 à 0x7FFFFFFF. Entiers seulement (aucun
## flottant) : identique sur toutes les machines. Valeurs figées par les tests.
static func hash2(s: int, a: int, b: int) -> int:
	# Les multiplications débordent (modulo 2^64), ce qui est voulu.
	var h := s ^ (a * 0x1F1F1F1F) ^ (b * 0x5BD1E995)
	h = (h ^ (h >> 15)) * 0x2C1B3C6D
	h = (h ^ (h >> 12)) * 0x297A2D39
	return (h ^ (h >> 15)) & 0x7FFFFFFF


## Graine des tirages du décor d'un monde : ses éléments, et de quel côté regarde une pierre
## (Waystones.quarter_turn), que le serveur relit pour y mener un voyageur.
static func props_seed(shape: WorldShape) -> int:
	return WorldShape.derive_seed(shape.world_seed, WS.PROPS_SEED_SALT)


## Cellule de taille `size` qui contient la coordonnée `v` (aussi pour v < 0).
static func cell_of(v: int, size: int) -> int:
	return (v - posmod(v, size)) / size


# --- Arbres --------------------------------------------------------------------

## Arbre de la cellule (cx, cz) : Vector4i(x du tronc, z du tronc, pied, sommet)
## — le bois occupe [pied, sommet[ —, ou NONE s'il n'y en a pas. Un appel à
## WorldShape.column.
static func tree_cell(shape: WorldShape, cx: int, cz: int) -> Vector4i:
	var r := hash2(shape.tree_seed, cx, cz)
	var tx := cx * WS.TREE_CELL + WS.TREE_TRUNK_MARGIN + r % WS.TREE_TRUNK_SPREAD
	var tz := cz * WS.TREE_CELL + WS.TREE_TRUNK_MARGIN + (r >> 1) % WS.TREE_TRUNK_SPREAD
	var col := shape.column(tx, tz)
	if (r >> 2) % 1000 >= Biomes.tree_per_mille(col.y):
		return NONE
	# Sur l'herbe ou la boue, hors de la plage et sous la limite des neiges.
	if col.z != Blocks.GRASS and col.z != Blocks.MUD:
		return NONE
	var g := col.x
	if g <= WS.SEA_LEVEL + WS.BEACH_HEIGHT or g > WS.TREE_MAX_GROUND_Y:
		return NONE
	var trunk := WS.TREE_TRUNK_MIN + (r >> 12) % (WS.TREE_TRUNK_MAX - WS.TREE_TRUNK_MIN + 1)
	return Vector4i(tx, tz, g, g + trunk)


## Tranches de l'arbre `cell` (tree_cell) dans la colonne (x, z), de hauteur
## h_col : Vector4i(bois début, bois fin, feuilles début, feuilles fin), fins
## exclues. Bornées à h_col : l'arbre ne remplace que l'air.
## - tronc : bois sur [pied, sommet[, une feuille au-dessus ;
## - à distance 1 (Tchebychev) : feuilles sur [sommet - DROP, sommet + 1[ ;
## - à distance 2, sans les coins : feuilles sur [sommet - DROP, sommet[.
static func tree_span_in(cell: Vector4i, x: int, z: int, h_col: int) -> Vector4i:
	var t := cell.w
	if t == 0:
		return EMPTY_TREE
	var dx := absi(x - cell.x)
	var dz := absi(z - cell.y)
	var d := maxi(dx, dz)
	if d == 0:
		return Vector4i(cell.z, t, t, t + 1)
	var lo := maxi(t - WS.TREE_CROWN_DROP, h_col)
	var hi := t + 1
	if d == WS.TREE_CROWN_RADIUS:
		if dx == dz: # coins arrondis
			return EMPTY_TREE
		hi = t
	elif d > WS.TREE_CROWN_RADIUS:
		return EMPTY_TREE
	if lo >= hi:
		return EMPTY_TREE
	return Vector4i(0, 0, lo, hi)


## Tranches d'arbre de la colonne (x, z), de hauteur h_col (voir tree_span_in).
static func tree_span(shape: WorldShape, x: int, z: int, h_col: int) -> Vector4i:
	var cell := tree_cell(shape, cell_of(x, WS.TREE_CELL), cell_of(z, WS.TREE_CELL))
	return tree_span_in(cell, x, z, h_col)


# --- Charbon -------------------------------------------------------------------

## Gisement de la cellule (cx, cz) : Vector4i(x du centre, z du centre, rayon,
## y du centre), ou NONE (rayon 0). Au plus un appel à WorldShape.column.
static func ore_cell(shape: WorldShape, cx: int, cz: int) -> Vector4i:
	var r := hash2(shape.ore_seed, cx, cz)
	if r % 1000 >= WS.ORE_CELL_PER_MILLE:
		return NONE
	var ox := cx * WS.ORE_CELL + WS.ORE_CENTER_MARGIN + r % WS.ORE_CENTER_SPREAD
	var oz := cz * WS.ORE_CELL + WS.ORE_CENTER_MARGIN + (r >> 3) % WS.ORE_CENTER_SPREAD
	var col := shape.column(ox, oz)
	if col.y != Biomes.MOUNTAINS:
		return NONE
	var radius := WS.ORE_RADIUS_MIN + (r >> 6) % (WS.ORE_RADIUS_MAX - WS.ORE_RADIUS_MIN + 1)
	return Vector4i(ox, oz, radius, col.x - 1 - (r >> 8) % WS.ORE_MAX_DEPTH)


## Tranche de charbon [début, fin[ du gisement `cell` (ore_cell) dans la
## colonne (x, z) de hauteur h_col, de biome biome_col et de dessus top_col :
## un losange autour du centre, borné à la pierre de la colonne. Seules les
## colonnes de montagne en reçoivent : un gisement au bord de la montagne
## s'arrête à la limite du biome.
static func ore_span_in(cell: Vector4i, x: int, z: int, h_col: int, biome_col: int, top_col: int) -> Vector2i:
	var k := cell.z - absi(x - cell.x) - absi(z - cell.y)
	if cell.z == 0 or k < 0 or biome_col != Biomes.MOUNTAINS:
		return EMPTY_ORE
	var lo := maxi(cell.w - k, 0)
	var hi := mini(cell.w + k + 1, WorldShape.stone_top(h_col, top_col))
	if lo >= hi:
		return EMPTY_ORE
	return Vector2i(lo, hi)


## Gisement de la cellule (cx, cz) qui affleure, donc que le joueur peut voir (un
## bloc à nu montre toujours ses pierres noires, ReliefMesh._au_bord) : Vector3i(x, z
## d'une colonne où il est à nu, blocs du gisement, enfouis compris : on les prend
## de proche en proche, en suivant le noir ; un sur cent ne tient aux autres que par
## une arête) ; ZERO s'il n'y en a pas, ou si la pente ne le découvre nulle part.
static func ore_outcrop(shape: WorldShape, cx: int, cz: int) -> Vector3i:
	var cell := ore_cell(shape, cx, cz)
	if cell == NONE:
		return Vector3i.ZERO
	var r := cell.z
	var out := Vector3i.ZERO
	var blocks := 0
	for z in range(cell.y - r, cell.y + r + 1):
		for x in range(cell.x - r, cell.x + r + 1):
			if absi(x - cell.x) + absi(z - cell.y) > r:
				continue
			var col := shape.column(x, z)
			var span := ore_span_in(cell, x, z, col.x, col.y, col.z)
			blocks += span.y - span.x
			if out != Vector3i.ZERO or span == EMPTY_ORE:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if shape.surface_height(x + d.x, z + d.y) < span.y:
					out = Vector3i(x, z, 0)
	return Vector3i(out.x, out.y, blocks) if out != Vector3i.ZERO else out


## Tranche de charbon de la colonne (x, z) (voir ore_span_in).
static func ore_span(shape: WorldShape, x: int, z: int, h_col: int, biome_col: int, top_col: int) -> Vector2i:
	var cell := ore_cell(shape, cell_of(x, WS.ORE_CELL), cell_of(z, WS.ORE_CELL))
	return ore_span_in(cell, x, z, h_col, biome_col, top_col)
