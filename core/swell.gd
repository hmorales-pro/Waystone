class_name Swell
extends RefCounted
## La houle : comment la mer se soulève en un lieu, à un instant, sous ce vent.
## Fonction pure, la même pour l'image de l'eau (peint/eau.gdshader reçoit les vagues de
## waves) et pour ce qui flotte dessus (under) : une crête claire arrive, le radeau monte.
##
## AFFICHAGE SEUL. Rien de ce qui se joue ne la connaît : la mer du jeu est plate, le
## radeau du serveur et ses collisions aussi. Seul ce que l'on voit d'un radeau, et de qui
## est dessus, se balance (MobileStructure.sway).
##
## Les vagues vont dans des sens FIXES : le vent, en tournant, passe de l'une à l'autre.
## Un sens qui tournerait ferait glisser tout le pays (al_long, commun.gdshaderinc).

## Sens (huitièmes de tour), longueur (blocs), tours en WS.SWELL_CYCLE secondes, décalage.
const WAVES: Array[Vector4] = [
	Vector4(0, 17.0, 32, 0.00), Vector4(1, 11.5, 39, 0.31), Vector4(2, 21.0, 29, 0.57), Vector4(3, 13.0, 37, 0.83),
	Vector4(4, 18.5, 31, 0.12), Vector4(5, 12.0, 38, 0.45), Vector4(6, 23.0, 28, 0.70), Vector4(7, 14.5, 35, 0.94)]
## Au plus tant de vagues à la fois (les autres sont en travers du vent, ou contre lui).
const SHOWN := 4


## L'horloge de la houle (s), qui rattrape doucement celle du monde : la même chez tous à
## quelques instants près. Une nuit passée en dormant ne l'emballe pas, et rien ne saute.
static func clock(now: float, world_time: float, delta: float) -> float:
	now += delta
	var gap := wrapf(world_time * WS.DAY_LENGTH - now, -WS.SWELL_CYCLE / 2.0, WS.SWELL_CYCLE / 2.0)
	return now + clampf(gap, -WS.SWELL_CATCHUP * delta, WS.SWELL_CATCHUP * delta)


## Les vagues de l'instant `t` : quatre Vector4 (kx, kz, phase, hauteur en blocs), les
## dernières nulles s'il y en a moins. `strength` : autant de fois WS.SWELL_HEIGHT.
static func waves(t: float, wind: Vector2, strength := 1.0) -> PackedVector4Array:
	var out := PackedVector4Array()
	var force := wind.length()
	var total := 0.0
	if force > 0.001:
		for w in WAVES:
			var way := Vector2.from_angle(w.x * TAU / 8.0)
			var part := maxf(way.dot(wind / force), 0.0) ** 2
			if part < 0.01:
				continue
			var k := way * TAU / w.y
			out.append(Vector4(k.x, k.y, fposmod(w.w - fposmod(t, WS.SWELL_CYCLE) * w.z / WS.SWELL_CYCLE, 1.0) * TAU, part))
			total += part
	for i in out.size():
		out[i].w *= WS.SWELL_HEIGHT * strength * lerpf(0.6, 1.0, force) / total
	out.resize(SHOWN)
	return out


## Le choix gardé au profil (WS.SWELL_CHOICES). Avant lui, c'était oui ou non : non, c'est
## « aucun ». Ce qu'on ne sait pas lire compte comme rien de choisi.
static func choice_of(kept: Variant) -> String:
	if kept is String and WS.SWELL_CHOICES.has(kept):
		return kept
	return WS.SWELL_NONE if kept is bool and not kept else WS.SWELL_CHOICES.keys()[0]


## Celui d'après, quand on appuie sur le bouton.
static func choice_after(choice: String) -> String:
	var all := WS.SWELL_CHOICES.keys()
	return all[(all.find(choice) + 1) % all.size()]


## Ce que ce choix donne : (la hauteur des vagues, en fois WS.SWELL_HEIGHT ; la part qu'en prend ce
## qui flotte).
static func given(choice: String) -> Vector2:
	var c: Dictionary = WS.SWELL_CHOICES[choice_of(choice)]
	return Vector2(c["height"] / WS.SWELL_HEIGHT, c["part"])


static func height(at: Vector2, sea: PackedVector4Array) -> float:
	var h := 0.0
	for w in sea:
		if w.w != 0.0:
			h += sin(at.x * w.x + at.y * w.y + w.z) * w.w
	return h


## Ce que la houle fait à un radeau de forme `shape` placé en `at` : de combien il monte,
## et de combien il penche, dans son repère. `calm` : 1 au large, moins là où le fond est
## tout près, 0 échoué. Un grand pont repose sur plusieurs vagues à la fois, et il
## pèse : il bouge moins. Aucun coin ne s'écarte de plus de WS.SWELL_HULL_MAX de sa place : l'eau ne passe
## ni sous la coque, ni sur le pont.
static func under(shape: RaftShape, at: Transform3D, sea: PackedVector4Array, calm := 1.0) -> Transform3D:
	var middle := shape.deck.get_center()
	var half := shape.deck.size * 0.5
	var h := func(x: float, z: float) -> float:
		var p := at * Vector3(middle.x + half.x * x, 0.0, middle.y + half.y * z)
		return height(Vector2(p.x, p.z), sea)
	var left: float = h.call(-0.6, 0.0)
	var right: float = h.call(0.6, 0.0)
	var front: float = h.call(0.0, -0.6)
	var back: float = h.call(0.0, 0.6)
	var rise := (left + right + front + back) * 0.25
	var roll := (right - left) / (half.x * 1.2)
	var pitch := (front - back) / (half.y * 1.2)
	var worst := absf(rise) + absf(roll) * half.x + absf(pitch) * half.y
	# Une grande maison pèse : elle suit moins qu'un simple pont. La borne compte après : avant,
	# elle la retiendrait d'un coup sec, un instant sur trois dans une houle plus forte.
	var part := calm * minf(sqrt(minf(1.0, WS.RAFT_TURN_RADIUS / shape.radius)), WS.SWELL_HULL_MAX / maxf(worst, 0.0001))
	var turn := Basis(Vector3.RIGHT, atan(pitch * part)) * Basis(Vector3.BACK, atan(roll * part))
	var pivot := Vector3(middle.x, 0.0, middle.y)
	return Transform3D(turn, pivot + Vector3.UP * rise * part - turn * pivot)


## À l'ancre, il pivote doucement autour de sa proue (`bow`, repère du radeau). `phase` :
## chacun à son moment.
static func swing(shape: RaftShape, bow: Vector3, t: float, phase: float) -> Transform3D:
	var turn := Basis(Vector3.UP, WS.SWELL_SWING * sqrt(minf(1.0, WS.RAFT_TURN_RADIUS / shape.radius))
		* sin(TAU * (t * WS.SWELL_SWINGS / WS.SWELL_CYCLE + phase)))
	return Transform3D(turn, bow - turn * bow)


## Part de la houle là où est le radeau, d'après la profondeur `depth` (blocs) la plus
## faible sous lui.
static func calm_at(depth: float) -> float:
	return lerpf(WS.SWELL_SHALLOW, 1.0, smoothstep(1.0, 5.0, depth)) if depth > 0.0 else 0.0
