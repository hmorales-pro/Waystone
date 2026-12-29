class_name Current
extends RefCounted
## Le courant : où l'eau emmène ce qui dérive, en un lieu, à cette heure. Fonction pure de
## la seed, du lieu et de l'heure du monde (comme Wind) : jamais envoyé, jamais sauvegardé.
##
## Il suit des lignes de niveau : celles d'un champ de collines (un bruit), que la
## profondeur ramène à zéro au bord de l'eau. Une ligne de niveau ne coupe jamais le
## rivage : le courant LONGE les terres, les îlots et le bord du monde, il ne s'y jette
## pas. Seul le serveur s'en sert pour déplacer un radeau (VehicleManager).

var shape: WorldShape
var _hills := FastNoiseLite.new()


func _init(p_shape: WorldShape) -> void:
	shape = p_shape
	_hills.seed = WorldShape.derive_seed(shape.world_seed, WS.CURRENT_SALT)
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = 1.0 / WS.CURRENT_SPAN
	_hills.fractal_type = FastNoiseLite.FRACTAL_NONE


## Profondeur de l'eau (blocs, continue ; négative : à sec).
func depth(x: float, z: float) -> float:
	var c := shape.column_f(floori(x), floori(z))
	return WS.SEA_LEVEL - c.x - c.w


## Hauteur du champ en (x, z) : jamais nulle au large, nulle au bord de l'eau.
func level(x: float, z: float, world_time: float) -> float:
	var n := _hills.get_noise_3d(x, z, world_time * WS.CURRENT_SPAN / WS.CURRENT_TURN_DAYS)
	var edge := minf(minf(x, z), minf(WS.WORLD_SIZE - x, WS.WORLD_SIZE - z))
	return (n + 0.25 * signf(n)) * smoothstep(WS.CURRENT_LEAST_DEPTH, WS.CURRENT_FULL_DEPTH, depth(x, z)) \
		* smoothstep(WS.CURRENT_EDGE.x, WS.CURRENT_EDGE.y, edge)


## Le courant en (x, z) : vers où (x, z), à quelle vitesse (blocs/s).
func at(x: float, z: float, world_time: float) -> Vector2:
	var e := WS.CURRENT_EDGE.x
	var home := Vector2(clampf(x, e, WS.WORLD_SIZE - e) - x, clampf(z, e, WS.WORLD_SIZE - e) - z)
	if home != Vector2.ZERO: # tout au bord du monde : il ramène
		return home.normalized() * WS.CURRENT_SPEED
	var s := WS.CURRENT_STEP
	var d := Vector2(level(x + s, z, world_time) - level(x - s, z, world_time),
		level(x, z + s, world_time) - level(x, z - s, world_time))
	if d.length_squared() < 1e-12:
		return Vector2.ZERO
	return Vector2(-d.y, d.x).normalized() * WS.CURRENT_SPEED
