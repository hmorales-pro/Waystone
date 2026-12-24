class_name ImagePacer
extends RefCounted
## Tenir la fluidité en jeu : quand les images ralentissent pour de bon, la
## définition du monde baisse d'un cran ; quand le calme est revenu depuis
## longtemps, elle remonte. Fonctions pures (testées sur des suites de temps
## d'image) : l'état entre, l'état sort ; ImageKeeper l'applique.
##
## Ne compte que ce qui se voit : les images réellement manquées. Le temps de la
## carte graphique ne fait jamais baisser à lui seul (à l'aise, elle ralentit
## d'elle-même et met plus longtemps) ; il dit seulement si c'est bien l'image qui
## freine, et de combien descendre.
##
## État : step (rang dans WS.IMAGE_SCALES), slow et calm (secondes), wait (calme
## demandé avant de remonter), hold (secondes sans rien changer), raised (secondes
## où une remontée peut encore être dite manquée), before (ms d'image avant la
## descente en cours, 0 : aucune), futile (secondes de repos après une descente
## inutile, doublées à chaque fois), why (dernier changement, WHY_*).

const WHY_NONE := ""
const WHY_SLOW := "ralentit"
const WHY_CALM := "calme"
const WHY_MISSED := "remontée manquée"
const WHY_USELESS := "ce n'est pas l'image"


static func start(step: int) -> Dictionary:
	return {"step": step, "slow": 0.0, "calm": 0.0, "wait": WS.PACER_CALM_TIME, "hold": 0.0, "raised": 0.0,
		"before": 0.0, "futile": 0.0, "why": WHY_NONE}


## Résume une fenêtre d'images : `frames` et `gpus` en ms (gpus vide ou nul : la
## carte graphique ne dit rien), `room` : ms prévues par image. Le temps moyen
## écarte les images les plus longues : un chargement d'un instant n'est pas une
## lenteur. `late` : part des images manquées, que ce temps-là ne montre pas
## quand elles sont rares mais reviennent sans cesse.
static func window(frames: PackedFloat32Array, gpus: PackedFloat32Array, room: float) -> Dictionary:
	var total := 0.0
	var late := 0
	for f in frames:
		total += f
		late += int(f > room * WS.PACER_LATE_FRAME)
	return {"seconds": total / 1000.0, "ms": _trimmed(frames), "gpu": _trimmed(gpus),
		"late": float(late) / maxi(frames.size(), 1)}


static func _trimmed(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var keep := maxi(1, sorted.size() - ceili(sorted.size() * WS.PACER_OUTLIERS))
	var sum := 0.0
	for i in keep:
		sum += sorted[i]
	return sum / keep


## L'état d'après la fenêtre `w` (window). `room` : ms prévues par image ;
## `top` et `bottom` : rangs de la définition la plus haute et la plus basse.
static func next(state: Dictionary, w: Dictionary, room: float, top: int, bottom: int) -> Dictionary:
	var s := state.duplicate()
	var seconds: float = w["seconds"]
	var ms: float = w["ms"]
	var gpu: float = w["gpu"]
	bottom = maxi(bottom, top)
	s["why"] = WHY_NONE
	s["hold"] = maxf(0.0, s["hold"] - seconds)
	s["raised"] = maxf(0.0, s["raised"] - seconds)
	if s["step"] < top or s["step"] > bottom: # la fenêtre a changé de taille
		s["step"] = clampi(s["step"], top, bottom)
		s["before"] = 0.0
	var late: float = w["late"]
	if ms > room * WS.PACER_SLOW or late > WS.PACER_LATE:
		s["slow"] = s["slow"] + minf(seconds, WS.PACER_SLOW_TIME * 0.5)
		s["calm"] = 0.0
	else:
		s["slow"] = maxf(0.0, s["slow"] - seconds)
		if ms <= room * WS.PACER_CALM and late <= WS.PACER_LATE * 0.5:
			s["calm"] = s["calm"] + seconds
			s["before"] = 0.0 # la descente a suffi
	if s["hold"] > 0.0:
		s["slow"] = 0.0
		return s
	if s["slow"] >= WS.PACER_SLOW_TIME:
		s["slow"] = 0.0
		return _lower(s, ms, gpu, room, top, bottom)
	if s["step"] > top and s["calm"] >= s["wait"]:
		return _raise(s, gpu, room)
	return s


static func _lower(s: Dictionary, ms: float, gpu: float, room: float, top: int, bottom: int) -> Dictionary:
	if gpu > 0.0 and gpu < ms * WS.PACER_GPU_SHARE and gpu < room:
		return s # le processeur freine : moins de points n'y changerait rien
	if s["raised"] > 0.0:
		s["wait"] = minf(s["wait"] * 2.0, WS.PACER_CALM_MAX)
		s["raised"] = 0.0
		s["why"] = WHY_MISSED
	else:
		s["why"] = WHY_SLOW
	if s["step"] >= bottom:
		s["why"] = WHY_NONE
		if s["before"] > 0.0 and ms > s["before"] * (1.0 - WS.PACER_USELESS_GAIN):
			s["step"] = top
			s["futile"] = s["futile"] * 2.0 if s["futile"] > 0.0 else WS.PACER_USELESS_HOLD
			s["hold"] = minf(s["futile"], WS.PACER_USELESS_MAX)
			s["before"] = 0.0
			s["why"] = WHY_USELESS
		return s
	if s["before"] <= 0.0:
		s["before"] = ms
	var to: int = s["step"] + 1
	if gpu > 0.0: # d'un coup là où elle devrait tenir : un changement au lieu de trois
		while to < bottom and predicted(gpu, s["step"], to) > room * WS.PACER_GPU_TARGET:
			to += 1
	elif ms > room * WS.PACER_FAR: # très en retard : tout compté par point, faute de mieux
		while to < bottom and predicted(ms, s["step"], to) > room * WS.PACER_SLOW:
			to += 1
	s["step"] = to
	s["hold"] = WS.PACER_HOLD
	s["calm"] = 0.0
	return s


static func _raise(s: Dictionary, gpu: float, room: float) -> Dictionary:
	s["calm"] = 0.0
	if gpu > 0.0 and predicted(gpu, s["step"], s["step"] - 1) > room * WS.PACER_GPU_RAISE:
		return s # on n'y tiendrait pas : on regardera plus tard
	s["step"] = s["step"] - 1
	s["hold"] = WS.PACER_HOLD
	s["raised"] = WS.PACER_RAISE_TRIAL
	s["before"] = 0.0
	s["why"] = WHY_CALM
	return s


## Temps de la carte graphique prévu en passant du rang `from` au rang `to`, tout
## compté par point (prudent en montant, un peu optimiste en descendant).
static func predicted(gpu: float, from: int, to: int) -> float:
	var r := WS.IMAGE_SCALES[to] / WS.IMAGE_SCALES[from]
	return gpu * r * r


## Rejoue une suite d'images {ms, gpu} : les rangs après chaque fenêtre (tests).
static func replay(frames: PackedFloat32Array, room: float, top: int, bottom: int, gpus := PackedFloat32Array(),
		state := {}) -> Array[int]:
	var s := state if not state.is_empty() else start(top)
	var out: Array[int] = []
	var a := PackedFloat32Array()
	var g := PackedFloat32Array()
	var held := 0.0
	for i in frames.size():
		a.append(frames[i])
		held += frames[i] / 1000.0
		if i < gpus.size():
			g.append(gpus[i])
		if held >= WS.PACER_WINDOW:
			s = next(s, window(a, g, room), room, top, bottom)
			out.append(s["step"])
			a.clear()
			g.clear()
			held = 0.0
	return out
