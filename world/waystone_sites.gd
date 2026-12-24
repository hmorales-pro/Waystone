class_name WaystoneSites
extends RefCounted
## Emplacements des pierres de chemin et de la Pierre-Mère (jalon 9) : la
## seed propose. Logique pure : fonctions statiques, ni nœud, ni RNG, ni
## cache partagé ; seulement WorldShape et WorldFeatures.hash2 (sel
## WS.WAYSTONE_SALT). Sûr depuis plusieurs fils (WorldShape l'est en lecture).
##
## Rien ici ne change le relief, block_at ni l'empreinte : les pierres sont
## posées par le serveur (étape 3), une seule fois par monde, et la sauvegarde
## fait foi ensuite. Le calcul complet (plan + mother_candidates) prend de
## l'ordre de la seconde : il n'est fait qu'une fois par monde.
##
## Un site est un dictionnaire :
## - "key" : clé de la pierre (« waystone:stone.<cx>_<cz> ») ;
## - "cell" : Vector2i du carré (WS.WAYSTONE_CELL) ;
## - "pos" : Vector3i du socle (x, WorldShape.surface_height, z) : le socle
##   repose sur le dessus naturel du sol, le haut est juste au-dessus ;
## - "biome" : id de biome terrestre (Biomes.LAND) ;
## - "region" : contrée (Journal.region_of : îlots, cimes…) ;
## - "distance" : distance horizontale au point d'arrivée (blocs).


## Graine des tirages des pierres, dérivée de la seed du monde.
static func salt_seed(world_seed: int) -> int:
	return WorldShape.derive_seed(world_seed, WS.WAYSTONE_SALT)


## Colonne du point d'arrivée (comme BaseManager.set_spawn).
static func spawn_column(spawn: Vector3) -> Vector2i:
	return Vector2i(floori(spawn.x), floori(spawn.z))


## Clé de la pierre du carré (cx, cz).
static func cell_key(cell: Vector2i) -> String:
	return "%s%d_%d" % [WS.WAYSTONE_KEY_PREFIX, cell.x, cell.y]


## Clé texte d'un biome (« waystone:marsh »).
static func biome_key(biome: int) -> String:
	return WS.BASE_NAMESPACE + str(Biomes.DEFS[biome]["key"]) if Biomes.is_valid(biome) else ""


## Nombre de carrés par côté du monde.
static func cells_per_side() -> int:
	return ceili(float(WS.WORLD_SIZE) / WS.WAYSTONE_CELL)


## Points de la grille de recherche par côté d'un carré.
static func grid_side() -> int:
	return (WS.WAYSTONE_CELL - 2 * WS.WAYSTONE_CELL_MARGIN) / WS.WAYSTONE_SEARCH_STEP + 1


# --- Contrôles d'un point ---------------------------------------------------------

## Pente permise pour un biome (la montagne en permet plus), plus `bonus`
## (secours).
static func max_slope(biome: int, bonus := 0) -> int:
	return (WS.WAYSTONE_MAX_SLOPE_MOUNTAIN if biome == Biomes.MOUNTAINS else WS.WAYSTONE_MAX_SLOPE) + bonus


## Vrai si (x, z) est assez loin du bord du monde et du point d'arrivée.
static func _far_from_edges(x: int, z: int, spawn: Vector2i) -> bool:
	if not WorldShape.is_inside(x, z) or WorldShape.edge_factor(x, z) < 1.0:
		return false
	var dx := x - spawn.x
	var dz := z - spawn.y
	return dx * dx + dz * dz > WS.WAYSTONE_SPAWN_CLEARANCE * WS.WAYSTONE_SPAWN_CLEARANCE


## Vrai si le sol d'une colonne de hauteur h et de dessus `top` peut porter
## un socle : terre ferme, dessus (en h - 1) assez haut au-dessus de la mer.
static func _dry_ground(h: int, top: int) -> bool:
	return h - 1 >= WS.SEA_LEVEL + WS.WAYSTONE_MIN_ABOVE_SEA and Blocks.is_solid(top)


## Pente : les colonnes à WS.WAYSTONE_SLOPE_PROBE blocs dans les 4 directions,
## et celles de la zone protégée (3 × 3), restent à `slope` blocs ou moins de h.
static func _slope_ok(shape: WorldShape, x: int, z: int, h: int, slope: int) -> bool:
	var k := WS.WAYSTONE_SLOPE_PROBE
	for d: Vector2i in [Vector2i(k, 0), Vector2i(-k, 0), Vector2i(0, k), Vector2i(0, -k)]:
		if absi(shape.surface_height(x + d.x, z + d.y) - h) > slope:
			return false
	var g := WS.WAYSTONE_GUARD_HALF
	for dz in range(-g, g + 1):
		for dx in range(-g, g + 1):
			if (dx != 0 or dz != 0) and absi(shape.surface_height(x + dx, z + dz) - h) > slope:
				return false
	return true


## Vrai si aucun bloc solide généré (tronc, feuillage) n'occupe le volume
## protégé : colonnes à `half` ou moins de (x, z), de `foot_y` jusqu'à `top_y`
## compris, au-dessus du sol naturel de chaque colonne (le relief lui-même ne
## compte pas). Même résultat que WorldShape.block_at (vérifié par les
## tests), sans recalculer la colonne pour chaque y.
static func volume_clear(shape: WorldShape, x: int, z: int, half: int, foot_y: int, top_y: int) -> bool:
	return generated_in_volume(shape, x, z, half, half, foot_y, top_y) == 0


## Blocs générés dans le même volume que volume_clear : le nombre de blocs de
## feuillage des colonnes à plus de `inner` de (x, z) (l'anneau extérieur),
## ou -1 s'il y a un tronc, ou un bloc généré dans le carré intérieur.
static func generated_in_volume(shape: WorldShape, x: int, z: int, half: int, inner: int, foot_y: int,
		top_y: int) -> int:
	var leaves := 0
	for dz in range(-half, half + 1):
		for dx in range(-half, half + 1):
			var cx := x + dx
			var cz := z + dz
			var hc := shape.surface_height(cx, cz)
			var lo := maxi(foot_y, hc)
			if lo > top_y or lo >= WS.FEATURE_MAX_Y:
				continue
			# Au-dessus du sol, seul un arbre peut être solide (block_at).
			var s := WorldFeatures.tree_span(shape, cx, cz, hc)
			if _overlap(s.x, s.y, lo, top_y + 1) > 0:
				return -1
			var leaf := _overlap(s.z, s.w, lo, top_y + 1)
			if leaf > 0:
				if absi(dx) <= inner and absi(dz) <= inner:
					return -1
				leaves += leaf
	return leaves


## Longueur commune de [a0, a1[ et [b0, b1[.
static func _overlap(a0: int, a1: int, b0: int, b1: int) -> int:
	return maxi(0, mini(a1, b1) - maxi(a0, b0))


## Haut d'une pierre de chemin dont le socle est en foot_y, puis haut de sa
## zone protégée.
static func stone_top_y(foot_y: int) -> int:
	return foot_y + WS.WAYSTONE_HEIGHT - 1


static func stone_guard_top_y(foot_y: int) -> int:
	return stone_top_y(foot_y) + WS.WAYSTONE_GUARD_ABOVE


## Contrée d'un site de biome `biome` dont le socle est en (x, h, z).
static func region_at(shape: WorldShape, x: int, z: int, biome: int, h: int) -> String:
	var c := shape.continentalness(x, z) if biome == Biomes.BEACH else 1.0
	return Journal.region_of(biome, c, float(h), h)


## Site en (x, z) s'il passe tous les contrôles (sinon {}), pour le biome
## `only_biome` (-1 : tout biome terrestre), avec `slope_bonus` blocs de pente
## en plus. Contrôles du moins cher au plus cher : bord et arrivée, colonne,
## pente, volume protégé.
static func site_at(shape: WorldShape, x: int, z: int, spawn: Vector2i, only_biome := -1,
		slope_bonus := 0) -> Dictionary:
	if not _far_from_edges(x, z, spawn):
		return {}
	var col := shape.column(x, z)
	if not Biomes.LAND.has(col.y) or (only_biome >= 0 and col.y != only_biome):
		return {}
	return _site_from_column(shape, x, z, spawn, col, slope_bonus)


static func _site_from_column(shape: WorldShape, x: int, z: int, spawn: Vector2i, col: Vector3i,
		slope_bonus: int) -> Dictionary:
	var h := col.x
	if not _dry_ground(h, col.z):
		return {}
	if not _slope_ok(shape, x, z, h, max_slope(col.y, slope_bonus)):
		return {}
	if not volume_clear(shape, x, z, WS.WAYSTONE_GUARD_HALF, h, stone_guard_top_y(h)):
		return {}
	var cell := Vector2i(WorldFeatures.cell_of(x, WS.WAYSTONE_CELL), WorldFeatures.cell_of(z, WS.WAYSTONE_CELL))
	return {
		"key": cell_key(cell),
		"cell": cell,
		"pos": Vector3i(x, h, z),
		"biome": col.y,
		"region": region_at(shape, x, z, col.y, h),
		"distance": Vector2(x - spawn.x, z - spawn.y).length(),
	}


## Vrai si le site est une plage de côte (un îlot demande le radeau).
static func is_coastal_beach(site: Dictionary) -> bool:
	return site["biome"] == Biomes.BEACH and site["region"] == biome_key(Biomes.BEACH)


# --- Sites d'un carré --------------------------------------------------------------

## Pas de parcours de la grille (n points) : premier entier à partir de
## n / φ premier avec n. Les points essayés à la suite sont éloignés : les
## sites de repli ne sont pas tous voisins du premier (une base de 33 × 33
## ne les couvre pas tous).
static func _stride(n: int) -> int:
	var s := maxi(1, int(n / 1.6180339887))
	while _gcd(s, n) != 1:
		s += 1
	return s


static func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t := a % b
		a = b
		b = t
	return a


## Sites possibles du carré `cell` : biome → Array de sites, dans un ordre
## tiré de la seed, au plus WS.WAYSTONE_SITES_KEPT par biome (le premier, puis
## ceux de repli). Plage : les sites de côte d'abord, puis ceux des îlots (au
## plus WAYSTONE_SITES_KEPT de chaque). `only_biome` et `slope_bonus` : voir
## site_at (secours).
static func candidates_in_cell(shape: WorldShape, cell: Vector2i, spawn: Vector2i, only_biome := -1,
		slope_bonus := 0) -> Dictionary:
	var side := grid_side()
	var n := side * side
	var stride := _stride(n)
	var start := WorldFeatures.hash2(salt_seed(shape.world_seed), cell.x, cell.y) % n
	var x0 := cell.x * WS.WAYSTONE_CELL + WS.WAYSTONE_CELL_MARGIN
	var z0 := cell.y * WS.WAYSTONE_CELL + WS.WAYSTONE_CELL_MARGIN
	var kept := {} # biome -> Array ; plage : côte, puis îlots à part
	var islets: Array = []
	for i in n:
		var k := (start + i * stride) % n
		var x := x0 + (k % side) * WS.WAYSTONE_SEARCH_STEP
		var z := z0 + (k / side) * WS.WAYSTONE_SEARCH_STEP
		if not _far_from_edges(x, z, spawn):
			continue
		var col := shape.column(x, z)
		var b := col.y
		if not Biomes.LAND.has(b) or (only_biome >= 0 and b != only_biome):
			continue
		var list: Array = kept.get(b, [])
		if b != Biomes.BEACH and list.size() >= WS.WAYSTONE_SITES_KEPT:
			continue
		if b == Biomes.BEACH and list.size() >= WS.WAYSTONE_SITES_KEPT \
				and islets.size() >= WS.WAYSTONE_SITES_KEPT:
			continue
		var site := _site_from_column(shape, x, z, spawn, col, slope_bonus)
		if site.is_empty():
			continue
		if b == Biomes.BEACH and not is_coastal_beach(site):
			if islets.size() < WS.WAYSTONE_SITES_KEPT:
				islets.append(site)
			continue
		if list.size() < WS.WAYSTONE_SITES_KEPT:
			list.append(site)
			kept[b] = list
	if not islets.is_empty():
		var beach: Array = kept.get(Biomes.BEACH, [])
		beach.append_array(islets)
		kept[Biomes.BEACH] = beach
	return kept


## Sites possibles de tous les carrés : Vector2i (carré) → candidates_in_cell.
## Les carrés sans site sont omis.
static func all_candidates(shape: WorldShape, spawn: Vector2i) -> Dictionary:
	var out := {}
	var side := cells_per_side()
	for cz in side:
		for cx in side:
			var cell := Vector2i(cx, cz)
			if not _cell_can_reach_inside(cell):
				continue
			var c := candidates_in_cell(shape, cell, spawn)
			if not c.is_empty():
				out[cell] = c
	return out


## Faux si la grille du carré est entièrement dans la bande du bord du monde.
static func _cell_can_reach_inside(cell: Vector2i) -> bool:
	var lo := WS.EDGE_FALLOFF
	var hi := WS.WORLD_SIZE - 1 - WS.EDGE_FALLOFF
	var span := (grid_side() - 1) * WS.WAYSTONE_SEARCH_STEP
	for v: int in [cell.x, cell.y]:
		var a := v * WS.WAYSTONE_CELL + WS.WAYSTONE_CELL_MARGIN
		if a + span < lo or a > hi:
			return false
	return true


# --- Choix équilibré ---------------------------------------------------------------

## Les pierres d'un monde : Array de dictionnaires, un par pierre :
## - les champs du premier site ("key", "cell", "pos", "biome", "region",
##   "distance") ;
## - "sites" : le premier site puis ceux de repli, du même biome et du même
##   carré (étape 3 : un monde existant prend la première place libre). Pour
##   une pierre de la garantie de proximité (étape 1 et secours), seulement
##   les sites qui la tiennent aussi (keeps_near : à moins de
##   BIOME_MAX_TRAVEL, plage de côte) : une place de repli ne l'emporte
##   jamais au-delà de 900 blocs ni sur un îlot ;
## - "rank" : son rang parmi les pierres de son biome ;
## - "offering" : clé texte du bloc demandé (offering_of) ; dans un monde neuf, la
##   pose la remplace par OfferingSources.offering_near ;
## - "rescue" : vrai pour une pierre de secours (pente relâchée ou spirale).
## Fonction pure de la seed et du point d'arrivée.
static func plan(shape: WorldShape, spawn: Vector3) -> Array[Dictionary]:
	var sc := spawn_column(spawn)
	return plan_from(shape, sc, all_candidates(shape, sc))


## plan() à partir de sites déjà calculés (all_candidates) : les tests en
## retirent un biome pour exercer le secours. `relax` faux : pas de secours
## à pente relâchée (seulement la spirale).
static func plan_from(shape: WorldShape, spawn: Vector2i, cells: Dictionary, relax := true) -> Array[Dictionary]:
	var salt := salt_seed(shape.world_seed)
	var stones: Array[Dictionary] = []
	var taken := {} # carré -> vrai
	var counts := {}
	for b: int in Biomes.LAND:
		counts[b] = 0
	var keys: Array = cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))

	# 1. Garantie de proximité : pour chaque biome, les WAYSTONE_NEAR_MIN carrés
	# les plus proches qui l'offrent à moins de BIOME_MAX_TRAVEL (plage : de
	# côte). Les biomes offerts par le moins de carrés choisissent d'abord.
	var near := {}
	for b: int in Biomes.LAND:
		var list: Array = []
		for cell: Vector2i in keys:
			var sites: Array = cells[cell].get(b, [])
			if sites.is_empty():
				continue
			var first: Dictionary = sites[0]
			if b == Biomes.BEACH and not is_coastal_beach(first):
				continue
			if first["distance"] <= WS.BIOME_MAX_TRAVEL:
				list.append([first["distance"], cell])
		list.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		near[b] = list
	var order: Array = Biomes.LAND.duplicate()
	order.sort_custom(func(a: int, b: int) -> bool:
		var na: int = near[a].size()
		var nb: int = near[b].size()
		return na < nb or (na == nb and Biomes.LAND.find(a) < Biomes.LAND.find(b)))
	for b: int in order:
		var got := 0
		for e: Array in near[b]:
			if got >= WS.WAYSTONE_NEAR_MIN:
				break
			var cell: Vector2i = e[1]
			if taken.has(cell):
				continue
			_take(stones, taken, counts, cells[cell][b], false, true)
			got += 1

	# Les pierres proches qui manquent encore viendront du secours (l'étape 2
	# n'en ajoute aucune : un carré qui offre un biome proche est dans near et
	# a déjà été pris) ; on leur garde leur place dans WAYSTONE_TARGET.
	var reserve := 0
	for b: int in Biomes.LAND:
		reserve += maxi(0, WS.WAYSTONE_NEAR_MIN - near_count(stones, b))

	# 2. Équilibre : les autres carrés, dans un ordre tiré de la seed, prennent
	# le biome offert le moins servi jusque-là (égalité : tirage).
	var rest: Array = []
	for cell: Vector2i in keys:
		if not taken.has(cell):
			rest.append(cell)
	rest.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var ha := WorldFeatures.hash2(salt, a.x, a.y)
		var hb := WorldFeatures.hash2(salt, b.x, b.y)
		return ha < hb or (ha == hb and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	for cell: Vector2i in rest:
		if stones.size() >= WS.WAYSTONE_TARGET - reserve:
			break
		var best := -1
		var best_tie := 0
		for b: int in Biomes.LAND:
			if not cells[cell].has(b):
				continue
			var tie := WorldFeatures.hash2(salt, cell.x * WS.WAYSTONE_CELL + cell.y, b)
			if best < 0 or counts[b] < counts[best] or (counts[b] == counts[best] and tie < best_tie):
				best = b
				best_tie = tie
		if best >= 0:
			_take(stones, taken, counts, cells[cell][best], false)

	# 3. Secours : un biome sans ses WAYSTONE_NEAR_MIN pierres proches. D'abord
	# la pente relâchée d'un bloc dans les carrés libres, puis la spirale.
	for b: int in Biomes.LAND:
		var missing := WS.WAYSTONE_NEAR_MIN - near_count(stones, b)
		if missing <= 0:
			continue
		if relax:
			var found: Array = []
			for cell: Vector2i in _all_cells():
				if taken.has(cell) or not _cell_can_reach_inside(cell):
					continue
				var c := candidates_in_cell(shape, cell, spawn, b, 1)
				var sites: Array = c.get(b, [])
				if sites.is_empty() or (b == Biomes.BEACH and not is_coastal_beach(sites[0])):
					continue
				if sites[0]["distance"] <= WS.BIOME_MAX_TRAVEL:
					found.append([sites[0]["distance"], sites])
			found.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
			for e: Array in found:
				if missing <= 0:
					break
				_take(stones, taken, counts, e[1], true, true)
				missing -= 1
		if missing > 0:
			missing = _rescue_spiral(shape, spawn, b, stones, counts, missing, 1 if relax else 0)
		if missing > 0:
			push_warning("Pierres de chemin : seed %d, %d pierre(s) de %s manquent à moins de %d blocs de l'arrivée"
				% [shape.world_seed, missing, biome_key(b), WS.BIOME_MAX_TRAVEL])

	# Offrandes : rotation par biome (chaque ressource demandée à peu près
	# autant), dans l'ordre des pierres.
	var rank := {}
	for s: Dictionary in stones:
		var b: int = s["biome"]
		s["rank"] = rank.get(b, 0)
		s["offering"] = offering_of(shape.world_seed, b, s["rank"])
		rank[b] = rank.get(b, 0) + 1
	return stones


static func _all_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cz in cells_per_side():
		for cx in cells_per_side():
			out.append(Vector2i(cx, cz))
	return out


## Ajoute la pierre du premier de `sites` ; `near` : pierre de la garantie
## de proximité, ses sites de repli qui ne la tiennent pas sont écartés (le
## premier la tient toujours).
static func _take(stones: Array[Dictionary], taken: Dictionary, counts: Dictionary, sites: Array,
		rescue: bool, near := false) -> void:
	var first: Dictionary = sites[0]
	var stone := first.duplicate()
	stone["sites"] = sites.filter(keeps_near) if near else sites.duplicate()
	stone["rescue"] = rescue
	stones.append(stone)
	taken[first["cell"]] = true
	counts[first["biome"]] = counts.get(first["biome"], 0) + 1


## Vrai si le site compte pour la garantie de proximité : à moins de
## BIOME_MAX_TRAVEL du point d'arrivée, et de côte pour une plage.
static func keeps_near(site: Dictionary) -> bool:
	if site["distance"] > WS.BIOME_MAX_TRAVEL:
		return false
	return site["biome"] != Biomes.BEACH or is_coastal_beach(site)


## Pierres du biome `biome` à moins de BIOME_MAX_TRAVEL du point d'arrivée
## (plage : de côte seulement).
static func near_count(stones: Array[Dictionary], biome: int) -> int:
	var n := 0
	for s: Dictionary in stones:
		if s["biome"] == biome and keeps_near(s):
			n += 1
	return n


## Secours en spirale (carrés de Tchebychev croissants, pas
## WAYSTONE_RESCUE_STEP) depuis l'arrivée : `missing` sites du biome à moins
## de BIOME_MAX_TRAVEL, à plus de WAYSTONE_CELL / 2 de toute autre pierre.
## Clé : celle du carré, suivie de « .s<n> ». Rend le nombre de pierres qui
## manquent encore (0 : toutes trouvées).
static func _rescue_spiral(shape: WorldShape, spawn: Vector2i, biome: int, stones: Array[Dictionary],
		counts: Dictionary, missing: int, slope_bonus: int) -> int:
	var step := WS.WAYSTONE_RESCUE_STEP
	var apart := WS.WAYSTONE_CELL / 2
	var r := step
	while r <= WS.BIOME_MAX_TRAVEL and missing > 0:
		for i in range(-r, r, step):
			for p: Vector2i in [Vector2i(i, -r), Vector2i(r, i), Vector2i(-i, r), Vector2i(-r, -i)]:
				if missing <= 0:
					return 0
				var x := spawn.x + p.x
				var z := spawn.y + p.y
				if Vector2(p).length() > WS.BIOME_MAX_TRAVEL:
					continue
				var site := site_at(shape, x, z, spawn, biome, slope_bonus)
				if site.is_empty() or (biome == Biomes.BEACH and not is_coastal_beach(site)):
					continue
				var crowded := false
				for s: Dictionary in stones:
					var q: Vector3i = s["pos"]
					if Vector2(q.x - x, q.z - z).length() <= apart:
						crowded = true
						break
				if crowded:
					continue
				var n := 1
				for s: Dictionary in stones:
					if s["rescue"] and str(s["key"]).contains(WS.WAYSTONE_RESCUE_SUFFIX):
						n += 1
				site["key"] = "%s%s%d" % [site["key"], WS.WAYSTONE_RESCUE_SUFFIX, n]
				var stone := site.duplicate()
				stone["sites"] = [site]
				stone["rescue"] = true
				stones.append(stone)
				counts[biome] = counts.get(biome, 0) + 1
				missing -= 1
		r += step
	return missing


# --- Offrande ----------------------------------------------------------------------

## Matières qu'une pierre du biome `biome` peut demander : les ressources des
## autres biomes terrestres (une pierre de plage ne demande jamais de sable),
## dans l'ordre de Biomes.LAND.
static func offerings_for(biome: int) -> Array[String]:
	var out: Array[String] = []
	for b: int in Biomes.LAND:
		if b != biome and Biomes.resource_of(b) >= 0:
			out.append(Blocks.text_key(Biomes.resource_of(b)))
	return out


## Offrande de la `rank`-ième pierre (à partir de 0) du biome `biome` : les
## autres ressources à tour de rôle, à partir d'un rang tiré de la seed.
static func offering_of(world_seed: int, biome: int, rank: int) -> String:
	var options := offerings_for(biome)
	if options.is_empty():
		return ""
	var start := WorldFeatures.hash2(salt_seed(world_seed), biome, -1) % options.size()
	return options[(start + rank) % options.size()]


## Quantité demandée par la pierre `key` pour l'offrande `offering` : un point
## de la plage `amounts` (WorldRules.offering_range) tiré de la seed, moins
## l'écart des ressources rares (WS.OFFERING_RARITY), toujours dans
## [WAYSTONE_OFFERING_FLOOR, WAYSTONE_OFFERING_CEIL].
static func amount_of(world_seed: int, key: String, offering: String, amounts: Vector2i) -> int:
	var lo := clampi(mini(amounts.x, amounts.y), WS.WAYSTONE_OFFERING_FLOOR, WS.WAYSTONE_OFFERING_CEIL)
	var hi := clampi(maxi(amounts.x, amounts.y), WS.WAYSTONE_OFFERING_FLOOR, WS.WAYSTONE_OFFERING_CEIL)
	var h := WorldFeatures.hash2(salt_seed(world_seed), SeedUtil.hash_text(key), 1)
	var n := lo + h % (hi - lo + 1) + int(WS.OFFERING_RARITY.get(offering, 0))
	return clampi(n, WS.WAYSTONE_OFFERING_FLOOR, WS.WAYSTONE_OFFERING_CEIL)


# --- Pierre-Mère ---------------------------------------------------------------------

## Places possibles de la Pierre-Mère, dans l'ordre où les essayer : chacune
## {"pos": Vector3i du centre du socle (y : sur le sol le plus haut du socle),
## "ring": distance de Tchebychev à l'arrivée, "spread": écart de hauteur sur
## sa zone protégée, "flat": vrai si spread ≤ MOTHER_MAX_SLOPE, "leaves":
## blocs de feuillage généré dans sa zone protégée, hors du socle}.
## 1. les places presque plates et dégagées de l'anneau [MOTHER_RING_MIN,
##    MOTHER_RING_MAX], en spirale (départ tiré de la seed), puis celles de
##    l'anneau jusqu'à MOTHER_FALLBACK_MAX ;
## 2. les autres places dégagées, de la moins pentue à la plus pentue (socle
##    avec fondation) ;
## 3. en forêt dense (aucune place dégagée) : du feuillage dans l'anneau
##    extérieur de la zone protégée, jamais au-dessus du socle ni de tronc, du
##    moins feuillu au plus feuillu (le serveur décide quoi en faire à la pose).
## Toujours sur la terre ferme, jamais sur la colonne d'arrivée.
static func mother_candidates(shape: WorldShape, spawn: Vector3) -> Array[Dictionary]:
	var sc := spawn_column(spawn)
	var salt := salt_seed(shape.world_seed)
	var reach := WS.MOTHER_FALLBACK_MAX + WS.MOTHER_GUARD_HALF
	# Hauteurs autour de l'arrivée (tableau local : pas de cache partagé).
	var side := 2 * reach + 1
	var heights := PackedInt32Array()
	var biomes := PackedInt32Array()
	var tops := PackedInt32Array()
	heights.resize(side * side)
	biomes.resize(side * side)
	tops.resize(side * side)
	for dz in side:
		for dx in side:
			var col := shape.column(sc.x - reach + dx, sc.y - reach + dz)
			heights[dz * side + dx] = col.x
			biomes[dz * side + dx] = col.y
			tops[dz * side + dx] = col.z
	var flat_ring: Array[Dictionary] = []
	var flat_far: Array[Dictionary] = []
	var others: Array = [] # [écart, feuillage, anneau, rang, site]
	var g := WS.MOTHER_GUARD_HALF
	var heart_dy: int = WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1].y
	for r in range(WS.MOTHER_RING_MIN, WS.MOTHER_FALLBACK_MAX + 1):
		var ring := _ring(r)
		var start := WorldFeatures.hash2(salt, r, -2) % ring.size()
		for i in ring.size():
			var p: Vector2i = ring[(start + i) % ring.size()]
			var lx := p.x + reach
			var lz := p.y + reach
			var ok := true
			var foot := 0
			for o: Vector3i in WS.MOTHER_SHAPE:
				if o.y != 0:
					continue
				var j := (lz + o.z) * side + lx + o.x
				if not Biomes.LAND.has(biomes[j]) or not _dry_ground(heights[j], tops[j]):
					ok = false
					break
				foot = maxi(foot, heights[j])
			if not ok:
				continue
			var lo := foot
			var hi := foot
			for dz in range(-g, g + 1):
				for dx in range(-g, g + 1):
					var hh := heights[(lz + dz) * side + lx + dx]
					lo = mini(lo, hh)
					hi = maxi(hi, hh)
			var x := sc.x + p.x
			var z := sc.y + p.y
			var leaves := generated_in_volume(shape, x, z, g, 1, foot, foot + heart_dy + WS.WAYSTONE_GUARD_ABOVE)
			if leaves < 0:
				continue
			var spread := hi - lo
			var site := {"pos": Vector3i(x, foot, z), "ring": r, "spread": spread,
				"flat": spread <= WS.MOTHER_MAX_SLOPE, "leaves": leaves}
			if leaves == 0 and site["flat"] and r <= WS.MOTHER_RING_MAX:
				flat_ring.append(site)
			elif leaves == 0 and site["flat"]:
				flat_far.append(site)
			else:
				others.append([leaves, spread, r, others.size(), site])
	# Tri stable : d'abord sans feuillage, puis le moins feuillu, le moins
	# pentu, le plus proche.
	others.sort_custom(func(a: Array, b: Array) -> bool:
		for k in 4:
			if a[k] != b[k]:
				return a[k] < b[k]
		return false)
	var out: Array[Dictionary] = []
	out.append_array(flat_ring)
	out.append_array(flat_far)
	for e: Array in others:
		out.append(e[4])
	return out


## La place de la Pierre-Mère (premier de mother_candidates), ou {} si aucune.
static func mother_site(shape: WorldShape, spawn: Vector3) -> Dictionary:
	var c := mother_candidates(shape, spawn)
	return c[0] if not c.is_empty() else {}


## Colonnes à distance de Tchebychev r de l'origine, en tournant.
static func _ring(r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in range(-r, r):
		out.append(Vector2i(i, -r))
	for i in range(-r, r):
		out.append(Vector2i(r, i))
	for i in range(-r, r):
		out.append(Vector2i(-i, r))
	for i in range(-r, r):
		out.append(Vector2i(-r, -i))
	return out


# --- Zone floue ----------------------------------------------------------------------

## Centre de la zone floue de la pierre `key` (socle en `pos`) sur la carte :
## décalé de la pierre de WAYSTONE_HINT_OFFSET_MIN à WAYSTONE_HINT_OFFSET fois
## WAYSTONE_HINT_RADIUS, dans une direction tirée de la seed et de la clé.
## La pierre est toujours dans le cercle, jamais au milieu, et le décalage est
## le même à chaque calcul (affichage seulement).
static func hint_center(world_seed: int, key: String, pos: Vector3i) -> Vector2:
	var h := WorldFeatures.hash2(salt_seed(world_seed), SeedUtil.hash_text(key), 2)
	var t := float(h & 0xFFFF) / float(0xFFFF)
	var frac := lerpf(WS.WAYSTONE_HINT_OFFSET_MIN, WS.WAYSTONE_HINT_OFFSET, t)
	var angle := TAU * float((h >> 16) & 0x3FFF) / float(0x4000)
	return Vector2(pos.x + 0.5, pos.z + 0.5) + Vector2(cos(angle), sin(angle)) * frac * WS.WAYSTONE_HINT_RADIUS
