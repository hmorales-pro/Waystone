class_name Wind
extends RefCounted
## Le vent (jalon 11) : fonction pure de la seed, de l'heure du monde (jours
## écoulés, DayCycle) et d'une bande d'altitude. Le serveur et les joueurs trouvent le
## même sans rien s'envoyer. Il tourne lentement, d'un tour en WS.WIND_TURN_DAYS
## jours, sans jamais sauter.
##
## Il n'enlève jamais rien : une voile vaut toujours mieux que pas de voile
## (sail_boost), même contre le vent.

## Bande d'altitude du ras de l'eau et du sol.
const SEA_BAND := 0
## Finesse des tirages de la seed (parts de tour, décalages) : hash2 rend un entier.
const DRAWS := 1000003
## Sa force, d'ordinaire.
const MEAN_FORCE := (WS.WIND_FORCE_MIN + 1.0) / 2.0
## Noms d'où il vient, tous les huitièmes de tour, à partir du nord (-z) puis vers
## l'est (+x).
const FROM: Array[String] = ["du nord", "du nord-est", "d'est", "du sud-est", "du sud", "du sud-ouest", "d'ouest", "du nord-ouest"]
## Comment il prend la voile, d'après le cosinus de l'angle entre le cap et lui.
const BEHIND := "dans le dos"
const ACROSS := "de travers"
const AHEAD := "de face"


## Vent à l'heure `world_time` : vers où il souffle (x, z), long de sa force
## (WS.WIND_FORCE_MIN à 1). La force ne se voit que dans le pays, elle ne change pas la
## vitesse d'une voile.
static func at(world_seed: int, world_time: float, band := SEA_BAND) -> Vector2:
	var salted := WorldShape.derive_seed(world_seed, WS.WIND_SALT)
	var h := func(i: int) -> float: return WorldFeatures.hash2(salted, band, i) % DRAWS / float(DRAWS)
	# Un tour régulier, dans un sens ou dans l'autre, et deux balancements lents qui ne
	# s'accordent pas : il ne tourne jamais comme une aiguille.
	var way := 1.0 if h.call(1) < 0.5 else -1.0
	var turns: float = h.call(0) + way * world_time / WS.WIND_TURN_DAYS \
		+ WS.WIND_SWAY * (sin(TAU * (world_time * 0.73 + h.call(2))) + 0.6 * sin(TAU * (world_time * 1.31 + h.call(3))))
	var gust: float = 0.5 + 0.3 * sin(TAU * (world_time * 1.7 + h.call(4))) + 0.2 * sin(TAU * (world_time * 2.9 + h.call(5)))
	return Vector2.from_angle(TAU * fposmod(turns, 1.0)) * lerpf(WS.WIND_FORCE_MIN, 1.0, gust)


## Cosinus de l'angle entre le cap `yaw` d'un radeau et le vent : 1, dans le dos ; -1,
## de face.
static func favor(wind: Vector2, yaw: float) -> float:
	if wind.is_zero_approx():
		return 0.0
	return Vector2(-sin(yaw), -cos(yaw)).dot(wind.normalized())


## Ce que `sails` voiles ajoutent à la vitesse d'un radeau (blocs/s), le vent le
## prenant ainsi (favor).
static func sail_boost(sails: int, c: float) -> float:
	var n := clampi(sails, 0, WS.SAILS_MAX)
	return minf(WS.SAIL_BOOST_MAX, (WS.SAIL_BOOST_BASE + WS.SAIL_BOOST_WIND * maxf(0.0, c)) * sqrt(n))


## D'où il vient, en mots : « vent d'ouest ».
static func name_of(wind: Vector2) -> String:
	# Il vient de l'opposé d'où il va ; l'angle part du nord (-z) et tourne vers l'est.
	var angle := atan2(-wind.x, wind.y)
	return "vent " + FROM[posmod(roundi(angle / TAU * FROM.size()), FROM.size())]


## Comment il prend la voile, en mots.
static func hold_of(c: float) -> String:
	return BEHIND if c > WS.WIND_BEHIND else (AHEAD if c < -WS.WIND_BEHIND else ACROSS)
