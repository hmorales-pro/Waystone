class_name WorldShape
extends RefCounted
## Forme du monde, calculée uniquement à partir de la seed.
##
## C'est la « vérité » du terrain non modifié : le générateur de voxels,
## le calcul du point d'apparition et les tests l'utilisent tous. Même seed
## (et même WS.WORLDGEN_VERSION) = même monde.
##
## Thread-safe en lecture : le générateur l'appelle depuis plusieurs threads.

var world_seed: int
## Sous-seeds des éléments générés (arbres, charbon) : voir world/features.gd.
## Lecture seule après _init.
var tree_seed: int
var ore_seed: int

var _continent := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _mountains := FastNoiseLite.new()
var _humidity := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _islands := FastNoiseLite.new()


func _init(p_seed: int) -> void:
	world_seed = p_seed
	tree_seed = derive_seed(p_seed, 10)
	ore_seed = derive_seed(p_seed, 11)

	# Chaque couche de bruit a sa propre sous-seed, dérivée de la seed du monde.
	_continent.seed = derive_seed(p_seed, 1)
	_continent.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_continent.frequency = WS.CONTINENT_FREQUENCY
	_continent.fractal_type = FastNoiseLite.FRACTAL_FBM
	_continent.fractal_octaves = WS.CONTINENT_OCTAVES

	_hills.seed = derive_seed(p_seed, 2)
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = WS.HILLS_FREQUENCY
	_hills.fractal_type = FastNoiseLite.FRACTAL_FBM
	_hills.fractal_octaves = WS.HILLS_OCTAVES

	_mountains.seed = derive_seed(p_seed, 3)
	_mountains.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_mountains.frequency = WS.MOUNTAINS_FREQUENCY
	_mountains.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_mountains.fractal_octaves = WS.MOUNTAINS_OCTAVES

	_humidity.seed = derive_seed(p_seed, 4)
	_humidity.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_humidity.frequency = WS.HUMIDITY_FREQUENCY
	_humidity.fractal_type = FastNoiseLite.FRACTAL_FBM
	_humidity.fractal_octaves = WS.HUMIDITY_OCTAVES

	_detail.seed = derive_seed(p_seed, 5)
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail.frequency = WS.DETAIL_FREQUENCY
	_detail.fractal_type = FastNoiseLite.FRACTAL_NONE

	_islands.seed = derive_seed(p_seed, 6)
	_islands.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_islands.frequency = WS.ISLAND_FREQUENCY
	_islands.fractal_type = FastNoiseLite.FRACTAL_NONE


## Dérive une sous-seed 32 bits stable à partir de la seed du monde.
static func derive_seed(p_seed: int, salt: int) -> int:
	# Mélange inspiré de splitmix64 : stable, sans dépendre de hash() de Godot.
	# Constantes < 2^63 car les entiers GDScript sont signés sur 64 bits ;
	# les multiplications débordent (modulo 2^64), ce qui est voulu.
	var z := p_seed + salt * 0x7E3779B97F4A7C15
	z = (z ^ (z >> 30)) * 0x3F58476D1CE4E5B9
	z = (z ^ (z >> 27)) * 0x14D049BB133111EB
	z = z ^ (z >> 31)
	return z & 0x7FFFFFFF


## Vrai si (x, z) est dans le monde.
static func is_inside(x: int, z: int) -> bool:
	return x >= 0 and z >= 0 and x < WS.WORLD_SIZE and z < WS.WORLD_SIZE


## Facteur de bord : 0 au bord du monde, 1 à l'intérieur (au-delà de EDGE_FALLOFF).
static func edge_factor(x: int, z: int) -> float:
	var d: int = mini(mini(x, z), mini(WS.WORLD_SIZE - 1 - x, WS.WORLD_SIZE - 1 - z))
	return smoothstep(0.0, 1.0, clampf(float(d) / WS.EDGE_FALLOFF, 0.0, 1.0))


## « Continentalité » : < 0 océan, > 0 terre. Tend vers -1 aux bords du monde.
func continentalness(x: int, z: int) -> float:
	var c := _continent.get_noise_2d(x, z) * WS.CONTINENT_SCALE + WS.CONTINENT_BIAS
	return lerpf(-1.0, c, edge_factor(x, z))


## Tout le calcul d'une colonne : Vector3i(hauteur, biome, bloc du dessus).
## La hauteur est le nombre de blocs pleins : le plus haut est en y = h - 1.
## Hors du monde : (0, OCEAN, AIR).
func column(x: int, z: int) -> Vector3i:
	if not is_inside(x, z):
		return Vector3i(0, Biomes.OCEAN, Blocks.AIR)
	# continentalness(), recopiée ici : la fonction est appelée pour chaque colonne.
	var c := lerpf(-1.0, _continent.get_noise_2d(x, z) * WS.CONTINENT_SCALE + WS.CONTINENT_BIAS,
		edge_factor(x, z))

	# Fond marin : de juste sous la mer près des côtes jusqu'à l'océan profond.
	var ocean_h := lerpf(WS.SEA_LEVEL - 3, WS.OCEAN_FLOOR, clampf(-c * WS.OCEAN_SLOPE, 0.0, 1.0))
	if c < WS.COAST_START:
		# Au large : ni collines, ni montagnes, ni marais (leurs poids y sont
		# nuls), seulement des îlots : des bosses dans une bande avant la côte,
		# de sable, avec l'herbe de la plaine ou de la forêt quand ils
		# dépassent la plage.
		var band := smoothstep(WS.ISLAND_C_MIN, WS.ISLAND_C_FULL, c) \
			* (1.0 - smoothstep(WS.ISLAND_C_STOP, WS.COAST_START, c))
		if band > 0.0:
			var bump := clampf((_islands.get_noise_2d(x, z) - WS.ISLAND_THRESHOLD)
				/ (1.0 - WS.ISLAND_THRESHOLD), 0.0, 1.0) * band
			ocean_h = minf(ocean_h + bump * WS.ISLAND_FLANK, float(WS.SEA_LEVEL + WS.ISLAND_HEIGHT))
		var oh := clampi(int(floor(ocean_h)), 1, WS.TERRAIN_MAX_Y)
		if oh < WS.SEA_LEVEL:
			return Vector3i(oh, Biomes.OCEAN, Blocks.SAND)
		if oh <= WS.SEA_LEVEL + WS.BEACH_BIOME_SAND_HEIGHT:
			return Vector3i(oh, Biomes.BEACH, Blocks.SAND)
		var dry := _humidity.get_noise_2d(x, z) <= WS.PLAINS_HUM_MAX
		var ob := Biomes.PLAINS if dry else Biomes.FOREST
		return Vector3i(oh, ob, _top_block(ob, oh, _detail.get_noise_2d(x, z) if dry else 0.0))

	# Terre : collines + montagnes (bruit « ridged » qui forme des crêtes).
	var hills := _hills.get_noise_2d(x, z)
	var ridge := clampf((_mountains.get_noise_2d(x, z) - WS.MOUNTAINS_THRESHOLD)
		/ (1.0 - WS.MOUNTAINS_THRESHOLD), 0.0, 1.0)
	var inland := smoothstep(WS.INLAND_START, WS.INLAND_FULL, c)
	var mountain_w := ridge * ridge * inland
	# Humidité : plaine (sèche, aplatie), forêt, marais (humide, au ras de l'eau).
	var hum := _humidity.get_noise_2d(x, z)
	var w_plain := 1.0 - smoothstep(WS.PLAINS_HUM_MAX - WS.BIOME_BLEND, WS.PLAINS_HUM_MAX + WS.BIOME_BLEND, hum)
	var w_marsh := smoothstep(WS.MARSH_HUM_MIN - WS.BIOME_BLEND, WS.MARSH_HUM_MIN + WS.BIOME_BLEND, hum) \
		* smoothstep(WS.INLAND_START, WS.MARSH_INLAND_FULL, c) \
		* (1.0 - smoothstep(0.0, WS.MARSH_MOUNTAIN_CUTOFF, mountain_w))
	var hills_f := lerpf(1.0, WS.PLAINS_HILLS_FACTOR, w_plain)
	var land_h := WS.LAND_BASE + hills * WS.HILLS_AMPLITUDE * lerpf(WS.COAST_HILLS_FACTOR, 1.0, inland) * hills_f \
		+ mountain_w * WS.MOUNTAIN_AMPLITUDE
	# Détail local (mares, argile) : calculé seulement là où il sert.
	var d := 0.0
	if w_marsh > 0.0:
		d = _detail.get_noise_2d(x, z)
		# Sol du marais juste au-dessus de l'eau, creusé de mares (continues).
		var marsh_h := (WS.SEA_LEVEL + WS.MARSH_RISE) \
			- WS.MARSH_POOL_DEPTH * smoothstep(WS.MARSH_POOL_THRESHOLD, WS.MARSH_POOL_FULL, d)
		land_h = lerpf(land_h, marsh_h, w_marsh)

	# Transition côte : on adoucit autour de c = 0 pour former des plages.
	var land_t := smoothstep(WS.COAST_START, WS.COAST_END, c)
	var coast_h := lerpf(ocean_h, float(WS.SEA_LEVEL + 1), smoothstep(WS.COAST_START, 0.0, c))
	var h := clampi(int(floor(lerpf(coast_h, land_h, land_t))), 1, WS.TERRAIN_MAX_Y)

	# Biome, puis bloc du dessus.
	var biome: int
	if h <= WS.SEA_LEVEL + WS.BEACH_BIOME_SAND_HEIGHT and c < WS.COAST_END:
		biome = Biomes.BEACH
	elif mountain_w > WS.MOUNTAIN_BIOME_MIN:
		biome = Biomes.MOUNTAINS
	elif w_marsh >= 0.5:
		biome = Biomes.MARSH
	elif w_plain >= 0.5:
		biome = Biomes.PLAINS
		if w_marsh <= 0.0:
			d = _detail.get_noise_2d(x, z)
	else:
		biome = Biomes.FOREST
	return Vector3i(h, biome, _top_block(biome, h, d))


## ESSAI : comme column(), avec la partie fractionnaire de la hauteur (w).
## La hauteur est le nombre de blocs pleins : le plus haut est en y = h - 1.
## Hors du monde : (0, OCEAN, AIR).
func column_f(x: int, z: int) -> Vector4:
	if not is_inside(x, z):
		return Vector4(0, Biomes.OCEAN, Blocks.AIR, 0.0)
	# continentalness(), recopiée ici : la fonction est appelée pour chaque colonne.
	var c := lerpf(-1.0, _continent.get_noise_2d(x, z) * WS.CONTINENT_SCALE + WS.CONTINENT_BIAS,
		edge_factor(x, z))

	# Fond marin : de juste sous la mer près des côtes jusqu'à l'océan profond.
	var ocean_h := lerpf(WS.SEA_LEVEL - 3, WS.OCEAN_FLOOR, clampf(-c * WS.OCEAN_SLOPE, 0.0, 1.0))
	if c < WS.COAST_START:
		# Au large : ni collines, ni montagnes, ni marais (leurs poids y sont
		# nuls), seulement des îlots : des bosses dans une bande avant la côte,
		# de sable, avec l'herbe de la plaine ou de la forêt quand ils
		# dépassent la plage.
		var band := smoothstep(WS.ISLAND_C_MIN, WS.ISLAND_C_FULL, c) \
			* (1.0 - smoothstep(WS.ISLAND_C_STOP, WS.COAST_START, c))
		if band > 0.0:
			var bump := clampf((_islands.get_noise_2d(x, z) - WS.ISLAND_THRESHOLD)
				/ (1.0 - WS.ISLAND_THRESHOLD), 0.0, 1.0) * band
			ocean_h = minf(ocean_h + bump * WS.ISLAND_FLANK, float(WS.SEA_LEVEL + WS.ISLAND_HEIGHT))
		var oh := clampi(int(floor(ocean_h)), 1, WS.TERRAIN_MAX_Y)
		var ofr := clampf(ocean_h - oh, 0.0, 1.0)
		if oh < WS.SEA_LEVEL:
			return Vector4(oh, Biomes.OCEAN, Blocks.SAND, ofr)
		if oh <= WS.SEA_LEVEL + WS.BEACH_BIOME_SAND_HEIGHT:
			return Vector4(oh, Biomes.BEACH, Blocks.SAND, ofr)
		var dry := _humidity.get_noise_2d(x, z) <= WS.PLAINS_HUM_MAX
		var ob := Biomes.PLAINS if dry else Biomes.FOREST
		return Vector4(oh, ob, _top_block(ob, oh, _detail.get_noise_2d(x, z) if dry else 0.0), ofr)

	# Terre : collines + montagnes (bruit « ridged » qui forme des crêtes).
	var hills := _hills.get_noise_2d(x, z)
	var ridge := clampf((_mountains.get_noise_2d(x, z) - WS.MOUNTAINS_THRESHOLD)
		/ (1.0 - WS.MOUNTAINS_THRESHOLD), 0.0, 1.0)
	var inland := smoothstep(WS.INLAND_START, WS.INLAND_FULL, c)
	var mountain_w := ridge * ridge * inland
	# Humidité : plaine (sèche, aplatie), forêt, marais (humide, au ras de l'eau).
	var hum := _humidity.get_noise_2d(x, z)
	var w_plain := 1.0 - smoothstep(WS.PLAINS_HUM_MAX - WS.BIOME_BLEND, WS.PLAINS_HUM_MAX + WS.BIOME_BLEND, hum)
	var w_marsh := smoothstep(WS.MARSH_HUM_MIN - WS.BIOME_BLEND, WS.MARSH_HUM_MIN + WS.BIOME_BLEND, hum) \
		* smoothstep(WS.INLAND_START, WS.MARSH_INLAND_FULL, c) \
		* (1.0 - smoothstep(0.0, WS.MARSH_MOUNTAIN_CUTOFF, mountain_w))
	var hills_f := lerpf(1.0, WS.PLAINS_HILLS_FACTOR, w_plain)
	var land_h := WS.LAND_BASE + hills * WS.HILLS_AMPLITUDE * lerpf(WS.COAST_HILLS_FACTOR, 1.0, inland) * hills_f \
		+ mountain_w * WS.MOUNTAIN_AMPLITUDE
	# Détail local (mares, argile) : calculé seulement là où il sert.
	var d := 0.0
	if w_marsh > 0.0:
		d = _detail.get_noise_2d(x, z)
		# Sol du marais juste au-dessus de l'eau, creusé de mares (continues).
		var marsh_h := (WS.SEA_LEVEL + WS.MARSH_RISE) \
			- WS.MARSH_POOL_DEPTH * smoothstep(WS.MARSH_POOL_THRESHOLD, WS.MARSH_POOL_FULL, d)
		land_h = lerpf(land_h, marsh_h, w_marsh)

	# Transition côte : on adoucit autour de c = 0 pour former des plages.
	var land_t := smoothstep(WS.COAST_START, WS.COAST_END, c)
	var coast_h := lerpf(ocean_h, float(WS.SEA_LEVEL + 1), smoothstep(WS.COAST_START, 0.0, c))
	var hf := lerpf(coast_h, land_h, land_t)
	var h := clampi(int(floor(hf)), 1, WS.TERRAIN_MAX_Y)

	# Biome, puis bloc du dessus.
	var biome: int
	if h <= WS.SEA_LEVEL + WS.BEACH_BIOME_SAND_HEIGHT and c < WS.COAST_END:
		biome = Biomes.BEACH
	elif mountain_w > WS.MOUNTAIN_BIOME_MIN:
		biome = Biomes.MOUNTAINS
	elif w_marsh >= 0.5:
		biome = Biomes.MARSH
	elif w_plain >= 0.5:
		biome = Biomes.PLAINS
		if w_marsh <= 0.0:
			d = _detail.get_noise_2d(x, z)
	else:
		biome = Biomes.FOREST
	return Vector4(h, biome, _top_block(biome, h, d), clampf(hf - h, 0.0, 1.0))


## Bloc du dessus d'une colonne selon son biome, sa hauteur et le détail local.
static func _top_block(biome: int, h: int, d: float) -> int:
	var shore := h <= WS.SEA_LEVEL + WS.BEACH_HEIGHT
	match biome:
		Biomes.PLAINS:
			if d > WS.CLAY_PATCH_THRESHOLD or h < WS.SEA_LEVEL:
				return Blocks.CLAY
			return Blocks.SAND if shore else Blocks.GRASS
		Biomes.FOREST:
			return Blocks.SAND if shore else Blocks.GRASS
		Biomes.MARSH:
			if h >= WS.SEA_LEVEL and d > WS.MOSS_RING_MIN:
				return Blocks.GLOWMOSS
			return Blocks.MUD
		Biomes.MOUNTAINS:
			if h > WS.SNOW_Y:
				return Blocks.SNOW
			if h > WS.STONE_PEAK_Y:
				return Blocks.STONE
			return Blocks.SAND if shore else Blocks.GRASS
	return Blocks.SAND # océan, plage et îlots


## Nombre de blocs pleins dans la colonne (x, z) : le bloc le plus haut est en
## y = surface_height - 1. Hors du monde : 0.
func surface_height(x: int, z: int) -> int:
	return column(x, z).x


func biome_at(x: int, z: int) -> int:
	return column(x, z).y


## Bloc juste sous le dessus, sur subsoil_depth(top) blocs.
static func subsoil_of(top: int) -> int:
	match top:
		Blocks.SAND:
			return Blocks.SAND
		Blocks.CLAY:
			return Blocks.CLAY
		Blocks.MUD, Blocks.GLOWMOSS:
			return Blocks.MUD
		Blocks.STONE, Blocks.SNOW:
			return Blocks.STONE
	return Blocks.DIRT


## Épaisseur de subsoil_of(top) sous le dessus ; plus bas, de la terre
## jusqu'à la pierre.
static func subsoil_depth(top: int) -> int:
	match top:
		Blocks.CLAY:
			return WS.CLAY_DEPTH
		Blocks.MUD, Blocks.GLOWMOSS:
			return WS.MUD_DEPTH
	return WS.DIRT_DEPTH


## Premier y qui n'est plus de la pierre (la pierre occupe [0, stone_top[).
static func stone_top(h: int, top: int) -> int:
	if top == Blocks.STONE or top == Blocks.SNOW:
		return maxi(0, h - 1)
	return maxi(0, h - 1 - WS.DIRT_DEPTH)


## Type du bloc en (x, y, z) dans le monde non modifié, arbres et charbon
## compris : toujours exactement ce que donne le générateur (vérifié par les
## tests). Lent (jusqu'à trois calculs de colonne) : réservé aux requêtes
## ponctuelles (modifications, blocs des chunks non chargés, tests).
func block_at(x: int, y: int, z: int) -> int:
	if y < 0 or y >= WS.WORLD_HEIGHT or not is_inside(x, z):
		return Blocks.AIR
	var col := column(x, z)
	var b := column_block(col.x, col.z, y)
	if b == Blocks.STONE:
		var o := WorldFeatures.ore_span(self, x, z, col.x, col.y, col.z)
		if y >= o.x and y < o.y:
			return Blocks.COAL_ORE
	elif b == Blocks.AIR and y < WS.FEATURE_MAX_Y:
		var s := WorldFeatures.tree_span(self, x, z, col.x)
		if y >= s.x and y < s.y:
			return Blocks.LOG
		if y >= s.z and y < s.w:
			return Blocks.LEAVES
	return b


## Type du bloc à la hauteur y d'une colonne de hauteur h et de dessus `top`,
## sans les éléments générés (arbres, charbon).
static func column_block(h: int, top: int, y: int) -> int:
	if y >= h:
		return Blocks.WATER if y < WS.SEA_LEVEL else Blocks.AIR
	if y == h - 1:
		return top
	if y < stone_top(h, top):
		return Blocks.STONE
	if y >= h - 1 - subsoil_depth(top):
		return subsoil_of(top)
	return Blocks.DIRT


## Empreinte du relief : version du générateur, puis hauteur, biome et bloc
## de surface sur une grille couvrant tout le monde, résumés en SHA-256. Le
## client la compare à celle de l'hôte : si elles diffèrent, les deux machines
## ne génèrent pas le même terrain (bruit en virgule flottante différent entre
## processeurs, par ex. Mac ARM et PC x86) et les joueurs ne verraient pas les
## mêmes blocs.
func fingerprint() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(fingerprint_values().to_byte_array())
	return ctx.finish().hex_encode()


## Valeurs résumées par fingerprint() : [version, puis (h, biome, dessus) par case].
func fingerprint_values() -> PackedInt32Array:
	var values := PackedInt32Array([WS.WORLDGEN_VERSION])
	for p in fingerprint_points():
		var col := column(p.x, p.y)
		values.append(col.x)
		values.append(col.y)
		values.append(col.z)
	return values


## Colonnes échantillonnées par l'empreinte, une par case de la grille.
static func fingerprint_points() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var step := WS.WORLD_SIZE / WS.FINGERPRINT_GRID
	for gz in WS.FINGERPRINT_GRID:
		for gx in WS.FINGERPRINT_GRID:
			# Décalage qui varie d'une case à l'autre : on ne tombe pas toujours
			# sur la même position relative.
			out.append(Vector2i(gx * step + (gz * 7 + gx * 13) % step, gz * step + (gx * 11 + gz * 5) % step))
	return out


## Cherche un point d'apparition sur la terre ferme, en spirale autour du centre.
## Renvoie la position des pieds (au-dessus du bloc de surface).
func find_spawn_point() -> Vector3:
	var center := WS.WORLD_SIZE / 2
	var step := WS.SPAWN_SEARCH_STEP
	var max_radius := WS.WORLD_SIZE / 2 - WS.EDGE_FALLOFF / 2
	var r := 0
	while r <= max_radius:
		# Parcours du carré de rayon r (périmètre uniquement).
		for i in range(-r, r + 1, step):
			for p: Vector2i in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
				var x := center + p.x
				var z := center + p.y
				if _is_good_spawn(x, z):
					return Vector3(x + 0.5, surface_height(x, z) + 0.05, z + 0.5)
		r += step
	# Monde entièrement sous l'eau (inatteignable avec le relief actuel) :
	# on apparaît au-dessus de l'eau et on nage jusqu'à la surface.
	return Vector3(center + 0.5, WS.SEA_LEVEL + 2, center + 0.5)


## On apparaît en plaine ou en forêt, sur l'herbe, avec de la place pour se
## tenir (block_at compte les arbres : jamais dans un tronc ni sous une branche).
func _is_good_spawn(x: int, z: int) -> bool:
	var col := column(x, z)
	var h := col.x
	if h <= WS.SEA_LEVEL + WS.BEACH_HEIGHT or col.z != Blocks.GRASS:
		return false
	if col.y != Biomes.PLAINS and col.y != Biomes.FOREST:
		return false
	if block_at(x, h, z) != Blocks.AIR or block_at(x, h + 1, z) != Blocks.AIR:
		return false
	# Terrain pas trop pentu autour.
	var k := WS.SPAWN_SLOPE_PROBE
	for d: Vector2i in [Vector2i(k, 0), Vector2i(-k, 0), Vector2i(0, k), Vector2i(0, -k)]:
		if absi(surface_height(x + d.x, z + d.y) - h) > WS.SPAWN_MAX_SLOPE:
			return false
	return true


## Ramène une position (pieds d'un joueur) dans les limites du monde.
## Partagé par le client (mouvement) et le serveur (positions reçues).
static func clamp_to_world(p: Vector3) -> Vector3:
	var lo := WS.PLAYER_BORDER_MARGIN
	var hi := WS.WORLD_SIZE - WS.PLAYER_BORDER_MARGIN
	return Vector3(clampf(p.x, lo, hi), minf(p.y, WS.WORLD_HEIGHT + WS.PLAYER_MAX_ABOVE_WORLD), clampf(p.z, lo, hi))
