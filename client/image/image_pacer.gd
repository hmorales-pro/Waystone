class_name ImagePacer
extends RefCounted
## Tenir la fluidité en jeu : quand les images ralentissent pour de bon, la
## définition du monde baisse d'un cran ou plus ; quand le calme est revenu depuis
## longtemps, elle remonte. Fonctions pures (testées sur des suites de temps
## d'image) : l'état entre, l'état sort ; ImageKeeper l'applique.
##
## Ne compte que ce qui se voit : les images réellement manquées. Le temps de la
## carte graphique ne fait jamais baisser à lui seul (à l'aise, elle ralentit
## d'elle-même et met plus longtemps) ; il dit seulement si c'est bien l'image qui
## freine, et de combien descendre.
##
## Tout en bas et toujours en retard, on ne devine pas si baisser a servi (le lieu
## a pu changer entre-temps) : on rend la définition trois secondes et l'on
## compare, au même endroit.
##
## État : step (rang dans WS.IMAGE_SCALES), slow et calm (secondes), long (calme
## sans interruption), peak (carte graphique, ms, au plus depuis ce calme), wait
## (calme demandé avant de remonter), hold (secondes sans rien changer), raised
## (secondes où une remontée peut encore être dite manquée), proof (preuve en
## cours : {ms, gpu, left, sums, count}, sinon {}), rest (secondes avant une autre
## preuve), rested (dernier repos), helps (la dernière preuve dit que baisser
## sert), heavy (secondes de retard que la définition ne rattrape plus), why
## (dernier changement, WHY_*).

const WHY_NONE := ""
const WHY_SLOW := "ralentit"
const WHY_CALM := "calme"
const WHY_MISSED := "remontée manquée"
const WHY_PROOF := "pour comparer"
const WHY_SHORT := "baisser aide, sans suffire"
const WHY_USELESS := "baisser ne change presque rien"


static func start(step: int) -> Dictionary:
	return {"step": step, "slow": 0.0, "calm": 0.0, "long": 0.0, "peak": 0.0, "wait": WS.PACER_CALM_TIME, "hold": 0.0,
		"raised": 0.0, "proof": {}, "rest": 0.0, "rested": 0.0, "helps": true, "heavy": 0.0, "why": WHY_NONE}


## Entre quelles définitions se tenir (rangs) : `from`, celle de départ (l'essai) ;
## `bottom`, la plus basse ; `top`, la plus haute, permise au-dessus du départ si
## la carte graphique y garde sa marge (muette : _raise). `cost` : coût relatif d'une
## image à chaque rang (ImageChoice.costs) ; vide : tout compté par point.
## `trial_ms` : temps que l'essai prévoit au départ (0 : inconnu).
static func bounds(from: int, bottom: int, top := 0, cost := PackedFloat32Array(), trial_ms := 0.0) -> Dictionary:
	var costs := cost
	if costs.is_empty():
		costs = PackedFloat32Array() # jamais dans le tableau reçu : c'est celui du plan
		for s in WS.IMAGE_SCALES:
			costs.append(s * s)
	return {"start": from, "bottom": maxi(bottom, from), "top": mini(top, from), "cost": costs, "trial_ms": trial_ms}


## Résume une fenêtre d'images : `frames`, `gpus` et `cpus` en ms (gpus vide ou
## nul : la carte graphique ne dit rien), `room` : ms prévues par image. Le temps
## moyen écarte les images les plus longues : un chargement d'un instant n'est pas
## une lenteur. `late` : part des images manquées, que ce temps-là ne montre pas
## quand elles sont rares mais reviennent sans cesse.
static func window(frames: PackedFloat32Array, gpus: PackedFloat32Array, room: float, cpus := PackedFloat32Array()) -> Dictionary:
	var total := 0.0
	var late := 0
	for f in frames:
		total += f
		late += int(f > room * WS.PACER_LATE_FRAME)
	return {"seconds": total / 1000.0, "ms": _trimmed(frames), "gpu": _trimmed(gpus), "cpu": _trimmed(cpus),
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


## L'état d'après la fenêtre `w` (window). `room` : ms prévues par image ; `b` :
## bounds.
static func next(state: Dictionary, w: Dictionary, room: float, b: Dictionary) -> Dictionary:
	var s := state.duplicate()
	var seconds: float = w["seconds"]
	var ms: float = w["ms"]
	s["why"] = WHY_NONE
	for key: String in ["hold", "raised", "rest"]:
		s[key] = maxf(0.0, s[key] - seconds)
	if s["step"] < b["top"] or s["step"] > b["bottom"]: # la fenêtre a changé de taille
		s["step"] = clampi(s["step"], b["top"], b["bottom"])
		s["proof"] = {}
	if not (s["proof"] as Dictionary).is_empty():
		return _prove(s, w, room, b)
	var late: float = w["late"]
	if ms > room * WS.PACER_SLOW or late > WS.PACER_LATE:
		var counted := minf(seconds, WS.PACER_SLOW_TIME * 0.5)
		s["slow"] += counted
		if processor_slows(w, room) or not can_lower(s, b):
			s["heavy"] += counted
		_not_calm(s)
	else:
		s["slow"] = maxf(0.0, s["slow"] - seconds)
		if ms <= room * WS.PACER_CALM and late <= WS.PACER_LATE * 0.5:
			s["calm"] += seconds
			s["long"] += seconds
			s["peak"] = maxf(s["peak"], w["gpu"])
			s["heavy"] = maxf(0.0, s["heavy"] - seconds)
	if s["hold"] > 0.0:
		s["slow"] = 0.0
		return s
	if s["slow"] >= WS.PACER_SLOW_TIME:
		s["slow"] = 0.0
		return _lower(s, w, room, b)
	if s["step"] > b["top"] and s["calm"] >= s["wait"]:
		return _raise(s, room, b)
	return s


static func _not_calm(s: Dictionary) -> void:
	s["calm"] = 0.0
	s["long"] = 0.0
	s["peak"] = 0.0


## Le processeur freine : moins de points n'y changerait rien. Une carte graphique
## muette ne peut pas le dire ; le temps du processeur, si.
static func processor_slows(w: Dictionary, room: float) -> bool:
	if w["gpu"] > 0.0:
		return w["gpu"] < w["ms"] * WS.PACER_SHARE and w["gpu"] < room
	return w["cpu"] >= w["ms"] * WS.PACER_SHARE or w["cpu"] > room * WS.PACER_SLOW


## Vrai si descendre peut encore servir : pas tout en bas, et rien ne dit que c'est
## inutile (la dernière preuve, ou les coûts mesurés par l'essai).
static func can_lower(s: Dictionary, b: Dictionary) -> bool:
	return s["step"] < b["bottom"] and (s["helps"] or s["rest"] <= 0.0) \
		and predicted(1.0, s["step"], b["bottom"], b) <= 1.0 - WS.IMAGE_LEAST_GAIN


static func _lower(s: Dictionary, w: Dictionary, room: float, b: Dictionary) -> Dictionary:
	var ms: float = w["ms"]
	var gpu: float = w["gpu"]
	if processor_slows(w, room):
		return s
	if not can_lower(s, b):
		if s["step"] > b["start"] and s["step"] == b["bottom"] and s["rest"] <= 0.0:
			s["proof"] = {"ms": ms, "gpu": gpu, "left": WS.PACER_PROOF_TIME, "ms_sum": 0.0, "gpu_sum": 0.0, "count": -1}
			s["step"] = b["start"]
			s["why"] = WHY_PROOF
		return s
	if s["raised"] > 0.0:
		s["wait"] = minf(s["wait"] * 2.0, WS.PACER_CALM_MAX)
		s["raised"] = 0.0
		s["why"] = WHY_MISSED
	else:
		s["why"] = WHY_SLOW
	var to: int = s["step"] + 1
	if gpu > 0.0: # d'un coup là où elle devrait tenir : un changement au lieu de trois
		while to < b["bottom"] and predicted(gpu, s["step"], to, b) > room * WS.PACER_GPU_TARGET:
			to += 1
	elif ms > room * WS.PACER_FAR: # très en retard : faute de mieux, tout compté sur la carte
		while to < b["bottom"] and predicted(ms, s["step"], to, b) > room * WS.PACER_SLOW:
			to += 1
	s["step"] = to
	s["hold"] = WS.PACER_HOLD
	return s


## La définition de départ est rendue, le temps de comparer avec celle du bas.
static func _prove(s: Dictionary, w: Dictionary, room: float, b: Dictionary) -> Dictionary:
	var p: Dictionary = (s["proof"] as Dictionary).duplicate()
	s["proof"] = p
	p["left"] -= w["seconds"]
	p["count"] += 1 # la première fenêtre porte encore le changement : elle ne compte pas
	if p["count"] > 0:
		p["ms_sum"] += w["ms"]
		p["gpu_sum"] += w["gpu"]
	if p["left"] > 0.0 or p["count"] < 1:
		return s
	s["proof"] = {}
	s["slow"] = 0.0
	s["hold"] = WS.PACER_HOLD
	_not_calm(s)
	var high: float = p["ms_sum"] / p["count"]
	if high <= room * WS.PACER_SLOW: # le lieu s'est allégé entre-temps : rien n'est prouvé
		s["why"] = WHY_CALM
		return s
	var known: bool = p["gpu"] > 0.0 and p["gpu_sum"] > 0.0
	if known:
		high = p["gpu_sum"] / p["count"]
	s["helps"] = float(p["gpu"] if known else p["ms"]) <= high * (1.0 - WS.IMAGE_LEAST_GAIN)
	s["rested"] = clampf(s["rested"] * 2.0, WS.PACER_REST, WS.PACER_REST_MAX)
	s["rest"] = s["rested"]
	if s["helps"]:
		s["step"] = b["bottom"]
	s["why"] = WHY_SHORT if s["helps"] else WHY_USELESS
	return s


## Un cran de mieux, s'il tient. Au-dessus du départ (l'essai, pris un mauvais jour ?),
## la carte doit montrer qu'elle y garde la marge de l'essai. Muette, elle ne peut pas :
## un long calme, et seulement là où l'essai lui-même voyait encore un peu de marge. Des
## images à l'heure ne disent pas si la carte est à l'aise ou à bout ; sans cette
## limite, elle finirait par travailler à plein, et par chauffer.
static func _raise(s: Dictionary, room: float, b: Dictionary) -> Dictionary:
	var to: int = s["step"] - 1
	var gpu := predicted(s["peak"], s["step"], to, b)
	var patient: bool = s["long"] >= s["wait"] * WS.PACER_DOUBT
	var fits: bool
	if to < b["start"] and gpu > 0.0:
		fits = gpu <= room * WS.IMAGE_BUDGET_SHARE
	elif to < b["start"]:
		fits = patient and b["trial_ms"] > 0.0 and predicted(b["trial_ms"], b["start"], to, b) <= room * WS.PACER_GPU_RAISE
	else:
		fits = gpu <= room * WS.PACER_GPU_RAISE or patient
	s["calm"] = 0.0
	s["peak"] = 0.0
	if not fits:
		return s # on regardera plus tard
	s["step"] = to
	s["long"] = 0.0
	s["hold"] = WS.PACER_HOLD
	s["raised"] = WS.PACER_RAISE_TRIAL
	s["why"] = WHY_CALM
	return s


## Temps `ms` ramené du rang `from` au rang `to`, d'après les coûts de `b`.
static func predicted(ms: float, from: int, to: int, b: Dictionary) -> float:
	return ms * b["cost"][to] / b["cost"][from]


## Rejoue une suite d'images {ms, gpu} : les rangs après chaque fenêtre (tests).
static func replay(frames: PackedFloat32Array, room: float, b: Dictionary, gpus := PackedFloat32Array()) -> Array[int]:
	var s := start(b["start"])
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
			s = next(s, window(a, g, room), room, b)
			out.append(s["step"])
			a.clear()
			g.clear()
			held = 0.0
	return out
