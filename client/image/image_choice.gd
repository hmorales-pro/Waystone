class_name ImageChoice
extends RefCounted
## Du temps d'image mesuré au réglage choisi. Fonctions pures (testées) : rien
## n'est lu de l'écran ni du profil ici.
##
## Une image coûte une part fixe (les formes à placer, les ombres) et une part
## par point dessiné. Deux mesures du même endroit, à deux définitions, donnent
## les deux ; on en déduit la définition qui tient dans le temps voulu, pour
## n'importe quelle taille de fenêtre.
##
## Modèle : {fixed, per_mpx (ms, carte graphique), cpu (ms, processeur), gpu
## (vrai si la carte graphique a donné son temps, sinon : temps réel d'une image)}.

const MEGA := 1000000.0

## Les réglages essayés, du plus beau au plus léger : [qualité, allégée].
## « Moyenne » allégée passe avant « basse » : elle garde le pays de « moyenne ».
const FULL := "pleine"
const LIGHT := "allegee"


## Le modèle tiré de mesures {scale, gpu, cpu, frame (ms)} prises dans une
## fenêtre de `pixels` ; {} sans mesure. Avec une seule (ordinateur très lent),
## tout est compté par point : prudent au-dessus de cette définition.
##
## `screen_ms` : temps entre deux images de l'écran (0 : inconnu). Une carte qui
## ne dit pas son temps, sur un système qui attend l'écran quand même, montre ce
## temps-là dès qu'elle tient la cadence, on ne sait pas de combien. À toute
## définition : compté comme juste ce qu'il faut, le jeu s'adaptera. À la plus
## basse seulement : elle ne dit pas la part fixe, on s'en tient à la plus haute,
## tout compté par point.
static func model(samples: Array, pixels: Vector2i, screen_ms := 0.0) -> Dictionary:
	if samples.is_empty():
		return {}
	var known := true
	var cpu := INF
	for s: Dictionary in samples:
		known = known and float(s.get("gpu", 0.0)) > 0.0
		cpu = minf(cpu, float(s.get("cpu", 0.0)))
	var first: Dictionary = samples[0]
	var last: Dictionary = samples[-1]
	# Un temps de carte graphique qui n'explique pas des images que la définition
	# allonge pourtant : il est faux.
	if known and float(first["frame"]) > float(last["frame"]) * WS.IMAGE_ODD_GROWTH \
			and float(first["frame"]) * WS.IMAGE_ODD_SHARE > float(first["gpu"]) + float(first["cpu"]):
		known = false
	var key := "gpu" if known else "frame"
	var high := megapixels(pixels, first["scale"])
	var low := megapixels(pixels, last["scale"])
	var per := float(last[key]) / maxf(low, 0.0001)
	if high - low > 0.0001:
		per = maxf(0.0, (float(first[key]) - float(last[key])) / (high - low))
	var waits := func(s: Dictionary) -> bool: return not known and waits_for_screen(s["frame"], screen_ms)
	if samples.all(waits):
		return {"fixed": 0.0, "per_mpx": frame_ms(WS.IMAGE_CAP_DEFAULT) * WS.IMAGE_BUDGET_SHARE * 0.99 / maxf(high, 0.0001), "cpu": cpu, "gpu": false}
	if waits.call(last):
		return {"fixed": 0.0, "per_mpx": float(first["frame"]) / maxf(high, 0.0001), "cpu": cpu, "gpu": false}
	return {"fixed": maxf(0.0, float(last[key]) - per * low), "per_mpx": per, "cpu": cpu, "gpu": known}


## Vrai si une image de `frame` ms n'a fait qu'attendre l'écran (`screen_ms` entre deux
## images, 0 : inconnu).
static func waits_for_screen(frame: float, screen_ms: float) -> bool:
	return screen_ms > 0.0 and absf(frame - screen_ms) < screen_ms * WS.IMAGE_SCREEN_MARGIN


## Points dessinés (millions) dans une fenêtre de `pixels` à la définition `scale`.
static func megapixels(pixels: Vector2i, scale: float) -> float:
	return float(pixels.x) * float(pixels.y) * scale * scale / MEGA


## Temps d'une image (ms) prévu par le modèle.
static func time_at(m: Dictionary, pixels: Vector2i, scale: float) -> float:
	return float(m["fixed"]) + float(m["per_mpx"]) * megapixels(pixels, scale)


## Temps d'une image (ms) à `cap` images par seconde (0 : 60, faute de mieux).
static func frame_ms(cap: int) -> float:
	return 1000.0 / float(cap if cap > 0 else WS.IMAGE_CAP_DEFAULT)


## Rang (WS.IMAGE_SCALES) de la plus basse définition permise dans une fenêtre de
## cette hauteur.
static func floor_step(height: int) -> int:
	var least := clampf(WS.IMAGE_FLOOR_LINES / float(maxi(height, 1)), WS.IMAGE_FLOOR_MIN, WS.IMAGE_FLOOR_MAX)
	for i in range(WS.IMAGE_SCALES.size() - 1, -1, -1):
		if WS.IMAGE_SCALES[i] >= least - 0.001:
			return i
	return 0


## Coût relatif d'une image à chaque définition (WS.IMAGE_SCALES) dans une fenêtre
## de `pixels`, 1 à la pleine (ImagePacer.bounds).
static func costs(m: Dictionary, pixels: Vector2i) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var whole := maxf(time_at(m, pixels, 1.0), 0.0001)
	for s in WS.IMAGE_SCALES:
		out.append(time_at(m, pixels, s) / whole)
	return out


## Le plancher quand rien ne tient ; la pleine définition si s'y rendre ne fait
## presque rien gagner : une image moins nette pour rien.
static func last_step(m: Dictionary, pixels: Vector2i) -> int:
	var least := floor_step(pixels.y)
	return least if costs(m, pixels)[least] <= 1.0 - WS.IMAGE_LEAST_GAIN else 0


## Rang de la plus haute définition qui tient en `budget` ms ; -1 si même le
## plancher n'y tient pas.
static func step_for(m: Dictionary, pixels: Vector2i, budget: float) -> int:
	for i in floor_step(pixels.y) + 1:
		if time_at(m, pixels, WS.IMAGE_SCALES[i]) <= budget:
			return i
	return -1


## Le choix : {quality, light, step, held}. `models` : FULL et, si elle a été
## mesurée, LIGHT ; `screen` : la plus grande fenêtre possible. On baisse d'abord
## la définition jusqu'à son plancher, puis ce qui coûte sans presque se voir, et
## la qualité en dernier. `held` faux : même « basse » n'est pas sûre de tenir.
static func choose(models: Dictionary, screen: Vector2i, cap := WS.IMAGE_CAP_DEFAULT) -> Dictionary:
	var room := frame_ms(cap)
	var full: Dictionary = models.get(FULL, {})
	if full.is_empty():
		return {"quality": WS.QUALITY_DEFAULT, "light": false, "step": 0, "held": true}
	if time_at(full, screen, 1.0) <= room * WS.IMAGE_HIGH_SHARE and float(full["cpu"]) <= room * WS.IMAGE_HIGH_SHARE:
		return {"quality": WS.QUALITY_HIGH, "light": false, "step": 0, "held": true}
	for kind: String in [FULL, LIGHT]:
		var m: Dictionary = models.get(kind, {})
		if m.is_empty() or float(m["cpu"]) > room * WS.IMAGE_CPU_SHARE:
			continue
		var step := step_for(m, screen, room * WS.IMAGE_BUDGET_SHARE)
		if step >= 0:
			return {"quality": WS.QUALITY_MEDIUM, "light": kind == LIGHT, "step": step, "held": true}
	# « Basse » n'est pas mesurée (il faudrait rebâtir la scène) : elle coûte moins
	# que ce qu'on a mesuré de plus léger.
	var least: Dictionary = models.get(LIGHT, full)
	var last := step_for(least, screen, room)
	return {"quality": WS.QUALITY_LOW, "light": false, "step": last if last >= 0 else last_step(least, screen), "held": last >= 0}


## Le modèle qui parle pour cette qualité : « basse », jamais mesurée, prend celui
## de « moyenne » allégée, sinon de la pleine.
static func model_for(models: Dictionary, quality: String, light: bool) -> Dictionary:
	return models[LIGHT] if (light or quality == WS.QUALITY_LOW) and models.has(LIGHT) else models[FULL]


## Rang de la définition dans une fenêtre de `pixels`, une fois la qualité choisie
## (`choice` : choose) : plus nette dans une petite fenêtre qu'en plein écran.
static func window_step(models: Dictionary, choice: Dictionary, pixels: Vector2i, cap := WS.IMAGE_CAP_DEFAULT) -> int:
	if choice["quality"] == WS.QUALITY_HIGH:
		return 0
	var m := model_for(models, choice["quality"], choice["light"])
	var step := step_for(m, pixels, frame_ms(cap) * (1.0 if choice["quality"] == WS.QUALITY_LOW else WS.IMAGE_BUDGET_SHARE))
	return step if step >= 0 else last_step(m, pixels)


## Vrai s'il faut aussi mesurer « moyenne » allégée : la pleine ne tient pas, de
## peu. Bien au-delà, l'allégée ne tiendrait pas non plus.
static func needs_light(full: Dictionary, screen: Vector2i, cap := WS.IMAGE_CAP_DEFAULT) -> bool:
	return choose({FULL: full}, screen, cap)["quality"] == WS.QUALITY_LOW and float(full["cpu"]) <= frame_ms(cap) * WS.IMAGE_CPU_SHARE * WS.IMAGE_LIGHT_REACH \
		and time_at(full, screen, WS.IMAGE_SCALES[floor_step(screen.y)]) <= frame_ms(cap) * WS.IMAGE_BUDGET_SHARE * WS.IMAGE_LIGHT_REACH


## La mesure de « moyenne » allégée se tient : elle ne coûte pas plus que la
## pleine. Sinon la carte préparait encore ses programmes, et elle ne dit rien.
static func light_makes_sense(full: Dictionary, light: Dictionary, screen: Vector2i) -> bool:
	return time_at(light, screen, 1.0) <= time_at(full, screen, 1.0) * (1.0 + WS.IMAGE_LEAST_GAIN)


## De deux essais du même écran, celui qui a trouvé l'ordinateur le plus rapide :
## un essai peut être trop lent par accident (ordinateur occupé, déjà chaud),
## jamais trop rapide.
static func quicker(a: Dictionary, b: Dictionary, screen: Vector2i) -> Dictionary:
	return b if time_at(b["models"][FULL], screen, 1.0) < time_at(a["models"][FULL], screen, 1.0) else a


## Vrai si l'essai a dû alléger quelque chose.
static func eases(choice: Dictionary) -> bool:
	return choice["step"] > 0 or choice["light"] or choice["quality"] == WS.QUALITY_LOW


## Ce qui a produit un essai : s'il change, on le refait.
static func signature(card: String, driver: String, screen: Vector2i) -> String:
	return "%d|%s|%s|%dx%d" % [WS.IMAGE_TRIAL_VERSION, card, driver, screen.x, screen.y]
