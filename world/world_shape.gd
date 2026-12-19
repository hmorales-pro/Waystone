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

var _continent := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _mountains := FastNoiseLite.new()


func _init(p_seed: int) -> void:
	world_seed = p_seed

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


## Nombre de blocs pleins dans la colonne (x, z) : le bloc le plus haut est en
## y = surface_height - 1. Hors du monde : 0.
func surface_height(x: int, z: int) -> int:
	if not is_inside(x, z):
		return 0
	var c := continentalness(x, z)

	# Fond marin : de juste sous la mer près des côtes jusqu'à l'océan profond.
	var ocean_h := lerpf(WS.SEA_LEVEL - 3, WS.OCEAN_FLOOR, clampf(-c * WS.OCEAN_SLOPE, 0.0, 1.0))

	# Terre : collines + montagnes (bruit « ridged » qui forme des crêtes).
	var hills := _hills.get_noise_2d(x, z)
	var ridge := clampf((_mountains.get_noise_2d(x, z) - WS.MOUNTAINS_THRESHOLD)
		/ (1.0 - WS.MOUNTAINS_THRESHOLD), 0.0, 1.0)
	var inland := smoothstep(WS.INLAND_START, WS.INLAND_FULL, c)
	var land_h := WS.LAND_BASE + hills * WS.HILLS_AMPLITUDE * lerpf(WS.COAST_HILLS_FACTOR, 1.0, inland) \
		+ ridge * ridge * WS.MOUNTAIN_AMPLITUDE * inland

	# Transition côte : on adoucit autour de c = 0 pour former des plages.
	var land_t := smoothstep(WS.COAST_START, WS.COAST_END, c)
	var coast_h := lerpf(ocean_h, float(WS.SEA_LEVEL + 1), smoothstep(WS.COAST_START, 0.0, c))
	var h := lerpf(coast_h, land_h, land_t)
	return clampi(int(floor(h)), 1, WS.TERRAIN_MAX_Y)


## Type du bloc de surface d'une colonne de hauteur h (bloc en y = h - 1).
static func surface_block_for_height(h: int) -> int:
	if h <= WS.SEA_LEVEL + WS.BEACH_HEIGHT:
		return Blocks.SAND
	if h > WS.STONE_PEAK_Y:
		return Blocks.STONE
	return Blocks.GRASS


## Type du bloc en (x, y, z) dans le monde non modifié.
## Lent (recalcule la hauteur) : réservé aux tests et aux requêtes ponctuelles.
func block_at(x: int, y: int, z: int) -> int:
	if y < 0 or y >= WS.WORLD_HEIGHT or not is_inside(x, z):
		return Blocks.AIR
	var h := surface_height(x, z)
	return column_block(h, y)


## Type du bloc à la hauteur y d'une colonne de hauteur h.
static func column_block(h: int, y: int) -> int:
	if y >= h:
		return Blocks.WATER if y < WS.SEA_LEVEL else Blocks.AIR
	var top := surface_block_for_height(h)
	if y == h - 1:
		return top
	if y >= h - 1 - WS.DIRT_DEPTH:
		return Blocks.SAND if top == Blocks.SAND else (Blocks.STONE if top == Blocks.STONE else Blocks.DIRT)
	return Blocks.STONE


## Cherche un point d'apparition sur la terre ferme, en spirale autour du centre.
## Renvoie la position des pieds (au-dessus du bloc de surface).
## Empreinte du relief : hauteur et bloc de surface sur une grille couvrant
## tout le monde, résumés en SHA-256. Le client la compare à celle de l'hôte :
## si elles diffèrent, les deux machines ne génèrent pas le même terrain
## (bruit en virgule flottante différent entre processeurs, par ex. Mac ARM et
## PC x86) et les joueurs ne verraient pas les mêmes blocs.
func fingerprint() -> String:
	var values := PackedInt32Array()
	var step := WS.WORLD_SIZE / WS.FINGERPRINT_GRID
	for gz in WS.FINGERPRINT_GRID:
		for gx in WS.FINGERPRINT_GRID:
			# Décalage qui varie d'une case à l'autre : on ne tombe pas toujours
			# sur la même position relative.
			var x := gx * step + (gz * 7 + gx * 13) % step
			var z := gz * step + (gx * 11 + gz * 5) % step
			var h := surface_height(x, z)
			values.append(h)
			values.append(block_at(x, h, z))
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(values.to_byte_array())
	return ctx.finish().hex_encode()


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


func _is_good_spawn(x: int, z: int) -> bool:
	var h := surface_height(x, z)
	if h <= WS.SEA_LEVEL + WS.BEACH_HEIGHT or surface_block_for_height(h) != Blocks.GRASS:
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
