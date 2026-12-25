class_name ImageReport
extends Node
## Le compte rendu à recopier : « Mesurer l'ordinateur » (écran « Image ») ou
## `tools/jouer.sh --mesure` refait l'essai de l'image, laisse jouer en relevant une
## ligne toutes les WS.IMAGE_REPORT_STEP secondes, et refait le même essai au retour au
## menu. Le tout s'écrit dans le terminal et dans WS.IMAGE_REPORT_FILE : quelques
## phrases et quoi faire, les chiffres, puis les mêmes phrases (dans un terminal, on
## finit sur le bas). Sans l'un ni l'autre, ce nœud n'existe pas et rien n'est écrit.
##
## Demandée dans l'écran « Image » (`by_hand`), la mesure s'arrête d'elle-même au
## second essai ; avec l'option, elle continue tant que le jeu est ouvert.
##
## Il départage un ordinateur qui chauffe d'un jeu qui s'alourdit : la même scène,
## mesurée au début et à la fin, ne coûte plus cher que si l'ordinateur ralentit ;
## si elle coûte pareil alors que la partie coûte plus, c'est le jeu.
##
## Rien ne sort de l'ordinateur. Ni pseudo, ni nom de monde, ni seed, ni chemin
## dans ce fichier (testé).

const NODE_NAME := "ImageReport"
const TO_DO := "Quoi faire : "
const PLAY_ON := "joue quelques minutes, là où ça ralentit, puis reviens au menu ; la suite s'écrira ici."
const FIGURES_TITLE := "--- Les chiffres ---"
const SHORT_TITLE := "--- En bref ---"
const KEPT_LINE := "définition gardée (%s)"
const EASED_LINE := "qualité trop lourde, même en baissant la définition : plus légère au prochain monde"
## Ce qui allonge une image (same_scene), et comment le dire.
const WHO_TEXTS := {"gpu": "surtout pour la carte graphique", "cpu": "surtout pour le processeur"}
## Le dossier du compte, pour cacher son nom (shown_path) : macOS et Linux, Windows.
const HOME_MARK := "~"
const HOME_MARK_WINDOWS := "%USERPROFILE%"
const HOME_PATTERN := "(?i)^([a-z]:|/[a-z])?/(users|home)/[^/]+(?=/|$)"
## Un petit calcul, toujours le même : son temps ne change que si le processeur
## ralentit.
const GAUGE_LOOPS := 6000
const GAUGE_RUNS := 3
const COLUMNS := "   temps  img/s  pire  script  phys  prépa  carte  défin.  étalon  nœuds  mém.  vidéo  appels  formes  tâches  blocs  où et quand"
const UNITS := "   m:s           ms      ms    ms     ms     ms       %      ms            Mo     Mo            milliers"

## Essais de ce lancement, dans l'ordre (ImageTrial.play) ; {} pour un essai passé.
static var trials: Array[Dictionary] = []
## Lignes relevées depuis le dernier essai.
static var _rows_since := 0
## Mesure demandée dans l'écran « Image », pas encore finie.
static var by_hand := false
## Elle vient de finir, et personne ne l'a encore lue.
static var fresh := false
## Où il s'écrit (les tests et les captures ont le leur).
static var path := WS.IMAGE_REPORT_FILE

var rows: Array[Dictionary] = []
var _lines := PackedStringArray()
## Changements de définition en jouant (note_change), les premiers gardés.
var _changes := PackedStringArray()
var _clock: ImageClock
var _frames := PackedFloat32Array()
var _sums := {"script": 0.0, "physics": 0.0, "render": 0.0, "gpu": 0.0}
var _span := 0.0
var _settled := 0.0
var _began := Time.get_ticks_msec()


## Une mesure est en route.
static func asked(args := OS.get_cmdline_user_args()) -> bool:
	return by_hand or args.has(WS.IMAGE_REPORT_ARG)


## L'écran « Image » demande une mesure : son premier essai se fait au menu
## (ImageTrial.before_playing).
static func start() -> void:
	stop()
	trials.clear()
	_rows_since = 0
	by_hand = true


static func stop() -> void:
	by_hand = false
	fresh = false
	var node := _node()
	if node != null:
		node.free() # il écrit ce qu'il a


static func _node() -> ImageReport:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null(NODE_NAME) as ImageReport


## Le dernier compte rendu, "" s'il n'y en a pas.
static func kept() -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


## Ce que conseille le compte rendu `text`, "" s'il ne conseille que de jouer encore
## (mesure arrêtée trop tôt).
static func to_do(text: String) -> String:
	for line in text.split("\n"):
		if line.begins_with(TO_DO):
			return "" if line.ends_with(PLAY_ON) else line
	return ""


## Un essai au début, puis un à chaque retour au menu après avoir assez joué.
static func wants_trial() -> bool:
	return asked() and (trials.is_empty() or _rows_since >= WS.IMAGE_REPORT_ENDS)


static func install(window: Window) -> void:
	if asked() and ImageSettings.active() and not window.has_node(NODE_NAME):
		var node := ImageReport.new()
		node.name = NODE_NAME
		window.add_child.call_deferred(node)


## Un essai vient de finir.
static func note_trial(result: Dictionary) -> void:
	if not asked():
		return
	if by_hand and trials.is_empty() and not usable(result): # passé : rien à comparer
		stop()
		return
	var played := _rows_since >= WS.IMAGE_REPORT_ENDS
	trials.append(result)
	_rows_since = 0
	var node := _node()
	if node != null:
		node.write(true)
	if by_hand and played and usable(result):
		stop()
		fresh = true


## La définition vient de changer en jouant (ImageKeeper) : du rang `from` au rang
## `to`, pour la raison `why` (ImagePacer.WHY_*).
static func note_change(from: int, to: int, why: String) -> void:
	note(change_text(from, to, why))


## Une ligne de plus sous « L'image changée en jouant ».
static func note(text: String) -> void:
	var node := _node()
	if node == null or node._changes.size() >= WS.IMAGE_REPORT_ROWS_MAX:
		return
	node._changes.append(note_text((Time.get_ticks_msec() - node._began) / 1000.0, text))
	print(node._changes[-1])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_clock = ImageClock.new()
	add_child(_clock)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		write(false)


func _process(_delta: float) -> void:
	var game := get_tree().current_scene
	if not ImageKeeper.is_playing(game):
		_settled = 0.0
		_forget()
		return
	_settled += _clock.frame_ms / 1000.0
	if _settled < WS.IMAGE_REPORT_SETTLE:
		_forget()
		return
	_frames.append(_clock.frame_ms)
	_sums["script"] += _clock.script_ms
	_sums["physics"] += _clock.physics_ms
	_sums["render"] += _clock.render_ms
	_sums["gpu"] += _clock.gpu_ms
	_span += _clock.frame_ms / 1000.0
	if _span >= WS.IMAGE_REPORT_STEP:
		_note(_read(game))
		_forget()


func _forget() -> void:
	_frames.clear()
	_span = 0.0
	for key: String in _sums:
		_sums[key] = 0.0


func _note(row: Dictionary) -> void:
	rows.append(row)
	_lines.append(row_text(row))
	if rows.size() > WS.IMAGE_REPORT_ROWS_MAX:
		rows.remove_at(WS.IMAGE_REPORT_ENDS) # le début reste, pour comparer
		_lines.remove_at(WS.IMAGE_REPORT_ENDS)
	_rows_since += 1
	if rows.size() == 1:
		print(COLUMNS)
	print(_lines[-1])
	write(false)


## Une ligne du compte rendu : moyennes des dernières secondes, et l'état du jeu.
func _read(game: Node) -> Dictionary:
	var n := float(_frames.size())
	var window := get_window()
	var player: Player = game.get("local_player")
	var world: World = game.get("world")
	var sky: SkyController = game.get("sky")
	var relief: ReliefView = game.get("relief_view")
	var forest: ForetView = game.get("forest")
	var jobs := world.get_pending_count()
	for view: Node in [relief, forest]:
		if view != null:
			jobs += (view.get("_jobs") as Dictionary).size() + (view.get("_dirty") as Dictionary).size()
	for kind: Variant in (VoxelEngine.get_stats().get("tasks", {}) as Dictionary).values():
		jobs += int(kind)
	var p := player.global_position
	return {"time": (Time.get_ticks_msec() - _began) / 1000.0, "quality": VisualSettings.quality(), "fps": n / _span, "worst": worst(_frames),
		"script": _sums["script"] / n, "physics": _sums["physics"] / n, "render": _sums["render"] / n, "gpu": _sums["gpu"] / n,
		"scale": window.scaling_3d_scale, "pixels": window.size, "gauge": gauge(),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"memory": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"video": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"shapes": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0,
		"jobs": jobs, "edits": world.edits.get_edit_count(),
		"region": Biomes.get_display_name(world.shape.biome_at(floori(p.x), floori(p.z))),
		"hour": sky.clock_text(), "focused": window.has_focus()}


## Moyenne des images les plus lentes (une sur cent, une au moins), en ms.
static func worst(frames: PackedFloat32Array) -> float:
	if frames.is_empty():
		return 0.0
	var sorted := frames.duplicate()
	sorted.sort()
	var count := maxi(1, sorted.size() / 100)
	var sum := 0.0
	for i in count:
		sum += sorted[sorted.size() - 1 - i]
	return sum / count


## Temps (ms) du petit calcul, au mieux de quelques essais.
static func gauge() -> float:
	var best := INF
	for run in GAUGE_RUNS:
		var began := Time.get_ticks_usec()
		var x := 1.0
		for i in GAUGE_LOOPS:
			x = sqrt(x + float(i & 7)) * 1.0001
		best = minf(best, (Time.get_ticks_usec() - began) / 1000.0)
	return best


func write(aloud: bool) -> void:
	if trials.is_empty() and rows.is_empty():
		return
	var text := compose(machine(get_window()) if is_inside_tree() else {}, trials, rows, _lines, _changes)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()
	if aloud:
		print("\n", text, "\nAussi dans ", shown_path(ProjectSettings.globalize_path(path)), "\n")


## Le chemin du fichier, sans le nom du compte de l'ordinateur : le terminal aussi
## se recopie. `homes` : les dossiers du compte, que chaque système écrit à sa façon
## (C:\Users\lea, /c/Users/lea) ; ailleurs, c'est la forme du chemin qui le dit.
static func shown_path(full: String, homes := PackedStringArray([OS.get_environment("HOME"), OS.get_environment("USERPROFILE")])) -> String:
	var plain := full.replace("\\", "/")
	var mark := HOME_MARK_WINDOWS if plain.substr(1, 1) == ":" else HOME_MARK
	for home in homes:
		var start := home.replace("\\", "/").trim_suffix("/") + "/"
		if start.length() > 1 and plain.to_lower().begins_with(start.to_lower()):
			return mark + plain.substr(start.length() - 1)
	return RegEx.create_from_string(HOME_PATTERN).sub(plain, mark)


## Ce qui décrit l'ordinateur, et rien de qui s'en sert.
static func machine(window: Window) -> Dictionary:
	var memory := OS.get_memory_info()
	var screen := ImageSettings.screen_pixels(window)
	var refresh := ImageSettings.screen_refresh(window)
	return {"jeu": "Waystone %s%s" % [ProjectSettings.get_setting("application/config/version"), " (version téléchargée)" if OS.has_feature("template") else ""],
		"système": "%s %s" % [OS.get_name(), OS.get_version()], "processeur": "%s (%d cœurs)" % [OS.get_processor_name(), OS.get_processor_count()],
		"mémoire": "%d Go" % roundi(float(memory.get("physical", 0)) / 1073741824.0),
		"carte graphique": "%s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name()],
		"écran": "%d × %d, %s" % [screen.x, screen.y, "%d images par seconde" % roundi(refresh) if refresh > 0.0 else "cadence inconnue"],
		"fenêtre": "%d × %d" % [window.size.x, window.size.y],
		"réglages": "%s, plafond %s" % [ImageSettings.quality_text(VisualSettings.quality(), VisualSettings.is_light()),
			Engine.max_fps if Engine.max_fps > 0 else "de l'écran"],
		"Godot": str(Engine.get_version_info()["string"])}


# --- Le texte (fonctions pures, testées) ------------------------------------------------

static func compose(p_machine: Dictionary, p_trials: Array, p_rows: Array, lines: PackedStringArray,
		changes := PackedStringArray()) -> String:
	var said := summary(p_trials, p_rows)
	var out := PackedStringArray(["WAYSTONE : COMMENT TOURNE CET ORDINATEUR", ""])
	out.append_array(said)
	out.append_array(["", FIGURES_TITLE])
	for key: String in p_machine:
		out.append("%s : %s" % [key, p_machine[key]])
	for i in p_trials.size():
		out.append("")
		out.append("Essai %d%s" % [i + 1, "" if usable(p_trials[i]) else " : passé ou interrompu"])
		out.append_array(trial_lines(p_trials[i]))
	if not lines.is_empty():
		out.append_array(["", "En jouant (une ligne toutes les %d secondes)" % roundi(WS.IMAGE_REPORT_STEP), COLUMNS, UNITS])
		out.append_array(lines)
		out.append_array(["", "script, phys, prépa : le processeur (le jeu, les chocs, l'image à préparer) ; carte : la carte graphique (0 : elle ne le dit pas ; elle ralentit d'elle-même quand elle est à l'aise).",
			"étalon : un petit calcul toujours pareil ; s'il s'allonge, le processeur ralentit. blocs : ceux que l'on a changés dans ce monde.",
			"mém. : toujours 0 dans la version à télécharger, elle ne la compte pas. vidéo : la mémoire de la carte graphique."])
	if not changes.is_empty():
		out.append_array(["", "L'image changée en jouant"])
		out.append_array(changes)
	if not lines.is_empty():
		out.append_array(["", SHORT_TITLE])
		out.append_array(said)
	return "\n".join(out) + "\n"


static func change_text(from: int, to: int, why: String) -> String:
	return "%s → %s (%s)" % [ImageSettings.scale_text(WS.IMAGE_SCALES[from]), ImageSettings.scale_text(WS.IMAGE_SCALES[to]), why]


static func note_text(seconds: float, text: String) -> String:
	return "  %d:%02d  %s" % [int(seconds) / 60, int(seconds) % 60, text]


static func usable(trial: Dictionary) -> bool:
	return trial.has("models") and trial.has("choice")


## Quelques phrases : ce que tient l'ordinateur, ce qui a changé en jouant, et quoi
## faire.
static func summary(p_trials: Array, p_rows: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var good := p_trials.filter(usable)
	if good.is_empty():
		out.append("L'essai n'a pas eu lieu en entier : refais la mesure, sans toucher à rien.")
	else:
		out.append(verdict(good[0]))
	var seen := p_rows.filter(func(r: Dictionary) -> bool: return r["focused"])
	if seen.size() < WS.IMAGE_REPORT_ENDS * 2:
		var fps := INF
		if not seen.is_empty():
			fps = _mean(seen, func(r: Dictionary) -> float: return r["fps"])
			out.append("En jouant : %d images par seconde en moyenne, sur %d secondes. C'est trop court pour dire si ça ralentit."
				% [roundi(fps), roundi(seen.size() * WS.IMAGE_REPORT_STEP)])
		if fps < WS.IMAGE_CAP_DEFAULT * WS.IMAGE_REPORT_FALL:
			out.append(TO_DO + advice(fps, false, false, seen[-1]["quality"]))
		else:
			out.append(TO_DO + PLAY_ON)
		return out
	var c := compare(good, seen)
	out.append("En jouant : %d images par seconde au début, %d à la fin." % [roundi(c["fps_start"]), roundi(c["fps_end"])])
	var hot := false
	if good.size() >= 2:
		var scene: Dictionary = c["scene"]
		hot = not scene["waits"] and scene["more"] >= WS.IMAGE_REPORT_RISE - 1.0 and scene["ms"] >= WS.IMAGE_REPORT_LEAST_MS
		out.append(same_scene_text(scene, _few_frames(good)))
	else:
		if c["gauge"] >= WS.IMAGE_REPORT_RISE:
			hot = true
			out.append("Le même petit calcul prend %d %% de temps en plus à la fin : ton ordinateur chauffe sans doute." % roundi((c["gauge"] - 1.0) * 100.0))
		out.append("Reviens au menu : l'essai se refera, et dira si ton ordinateur chauffe.")
	var slower: bool = c["fps_end"] < c["fps_start"] * WS.IMAGE_REPORT_FALL
	var heavier := PackedStringArray()
	if c["cpu"] / maxf(c["gauge"], 1.0) >= WS.IMAGE_REPORT_RISE and c["cpu_ms"] >= WS.IMAGE_REPORT_LEAST_MS:
		heavier.append("le processeur (%d %% de plus)" % roundi((c["cpu"] - 1.0) * 100.0))
	# À l'aise, une carte graphique ralentit d'elle-même et met plus longtemps :
	# son temps ne dit quelque chose que si les images ralentissent aussi.
	if c["gpu"] / maxf(c["scene"]["gpu"], 1.0) >= WS.IMAGE_REPORT_RISE and slower:
		heavier.append("la carte graphique (%d %% de plus, à définition égale)" % roundi((c["gpu"] - 1.0) * 100.0))
	if not heavier.is_empty():
		out.append("Le jeu demande plus à la fin qu'au début : %s. C'est le lieu, ou ce qui s'est accumulé ; nœuds %+d %%, %sappels de dessin %+d %%."
			% [" et ".join(heavier), roundi((c["nodes"] - 1.0) * 100.0), "mémoire %+d %%, " % roundi((c["memory"] - 1.0) * 100.0) if c["memory_known"] else "",
				roundi((c["draws"] - 1.0) * 100.0)])
	elif not slower or hot:
		out.append("Le jeu ne s'est pas alourdi entre le début et la fin.")
	elif c["gpu_known"]:
		out.append("Les images ralentissent, sans que le processeur ni la carte graphique demandent nettement plus : les chiffres disent quand.")
	else:
		out.append("Les images ralentissent, et ce n'est pas le processeur : la carte graphique, sans doute, mais elle ne dit pas son temps.")
	out.append(TO_DO + advice(c["fps_end"], hot, slower or not heavier.is_empty(), seen[-1]["quality"]))
	return out


## Ce que la même scène demande de plus au dernier essai qu'au premier : `more` (part)
## et `ms`, sur le temps d'une image entière ; `who`, ce qui l'allonge (WHO_TEXTS, ou
## ""), `gpu` et `cpu`, leur temps rapporté au début. `waits` : les deux fois, l'écran
## a retenu les images (l'essai demande de ne pas l'attendre, un système peut refuser) :
## leur temps ne dit rien, on s'en remet à ce que chacun annonce.
static func same_scene(first: Dictionary, last: Dictionary) -> Dictionary:
	var a := _widest(first)
	var b := _widest(last)
	# Une autre taille de fenêtre entre-temps : ramené au même nombre de points.
	var m: Dictionary = last["models"][ImageChoice.FULL]
	var points := ImageChoice.time_at(m, first["window"], a["scale"]) / maxf(ImageChoice.time_at(m, last["window"], b["scale"]), 0.001)
	var was := {"frame": float(a["frame"]), "gpu": float(a["gpu"]), "cpu": float(a["cpu"])}
	var now := {"frame": float(b["frame"]) * points, "gpu": float(b["gpu"]) * points, "cpu": float(b["cpu"])}
	if was["gpu"] <= 0.0 or now["gpu"] <= 0.0:
		was["gpu"] = 0.0
		now["gpu"] = 0.0
	var gap := func(key: String) -> float: return now[key] - was[key]
	var who := "gpu" if gap.call("gpu") >= gap.call("cpu") else "cpu"
	var waits := ImageChoice.waits_for_screen(a["frame"], first.get("screen_ms", 0.0)) and ImageChoice.waits_for_screen(b["frame"], last.get("screen_ms", 0.0))
	var key := who if waits else "frame"
	return {"more": now[key] / was[key] - 1.0 if was[key] > 0.0 else 0.0, "ms": gap.call(key), "from": was[key], "to": now[key],
		"who": who if gap.call(who) > 0.0 and gap.call(who) >= gap.call(key) * 0.5 else "", "waits": waits and was["gpu"] <= 0.0,
		"gpu": now["gpu"] / was["gpu"] if was["gpu"] > 0.0 else 1.0, "cpu": now["cpu"] / was["cpu"] if was["cpu"] > 0.0 else 1.0}


## La mesure de « moyenne » pleine à la plus haute définition.
static func _widest(trial: Dictionary) -> Dictionary:
	var out: Dictionary = trial["measured"][0]
	for s: Dictionary in trial["measured"]:
		if s["kind"] == ImageChoice.FULL and s["scale"] > out["scale"]:
			out = s
	return out


## La même scène, mesurée avant et après (same_scene). On ne dit « le même temps » que
## de près, et un écart que personne ne sentirait n'accuse pas l'ordinateur ; entre les
## deux, il est dit tel quel, avec ce qui l'explique.
static func same_scene_text(scene: Dictionary, few: bool) -> String:
	var more: float = scene["more"]
	var percent := roundi(absf(more) * 100.0)
	var figures := (" (%.1f → %.1f ms)" % [scene["from"], scene["to"]]).replace(".", ",")
	var why: String = figures + (", " + WHO_TEXTS[scene["who"]] if WHO_TEXTS.has(scene["who"]) else "")
	var out := "La même scène, mesurée avant et après, demande "
	if absf(more) <= WS.IMAGE_REPORT_SAME:
		out += "le même temps, à %d %% près : ton ordinateur ne ralentit pas." % roundi(WS.IMAGE_REPORT_SAME * 100.0)
	elif absf(scene["ms"]) < WS.IMAGE_REPORT_LEAST_MS:
		out += "le même temps, à %d ms près%s : ton ordinateur ne ralentit pas." % [ceili(WS.IMAGE_REPORT_LEAST_MS), figures]
	elif more < 0.0:
		out += "%d %% de temps en moins%s : ton ordinateur ne ralentit pas." % [percent, figures]
	elif more < WS.IMAGE_REPORT_RISE - 1.0:
		out += "%d %% de temps en plus%s : ton ordinateur ralentit un peu. La chaleur, peut-être, ou un autre programme." % [percent, why]
	else:
		out += "%d %% de temps en plus%s : ton ordinateur chauffe et ralentit." % [percent, why]
	if scene["waits"]:
		out = "La même scène, mesurée avant et après, tient la cadence de l'écran les deux fois : ton ordinateur ne ralentit pas au point que ça se voie."
	return out + (" (Très peu d'images mesurées : l'écart peut être du hasard.)" if few else "")


static func _few_frames(good: Array) -> bool:
	for t: Dictionary in good:
		for s: Dictionary in t["measured"]:
			if s["frames"] < WS.IMAGE_REPORT_FEW:
				return true
	return false


## Une chose à essayer, la plus utile d'abord ; `quality` : celle où l'on jouait, on ne
## conseille pas ce qui est déjà fait.
static func advice(fps_end: float, hot: bool, heavier: bool, quality: String) -> String:
	if fps_end >= WS.IMAGE_CAP_DEFAULT * WS.IMAGE_REPORT_FALL:
		return "rien, le jeu est fluide."
	if hot:
		return "branche l'ordinateur et laisse-le respirer ; dans « Image », 30 images par seconde le font moins chauffer."
	var low := quality == WS.QUALITY_LOW
	if heavier:
		return "garde ce compte rendu, il dit où chercher. En attendant, quitte le monde et rouvre-le ; si rien ne change, c'est le lieu : %s dans « Image »." % [
			"baisse la définition" if low else "prends la qualité « basse »"]
	return "dans « Image », " + ("baisse la définition, ou choisis 30 images par seconde." if low else "choisis la qualité « basse », puis rouvre ton monde.")


static func verdict(trial: Dictionary) -> String:
	var c: Dictionary = trial["choice"]
	var step: int = c["step"]
	return ("Ton ordinateur tient %d images par seconde en qualité %s, le monde dessiné %s." if c["held"]
		else "Ton ordinateur aura du mal à tenir %d images par seconde, même en qualité %s, le monde dessiné %s.") % [
		WS.IMAGE_CAP_DEFAULT, ImageSettings.quality_text(c["quality"], c["light"]),
		"en pleine définition" if step == 0 else "à %s de sa définition en plein écran" % ImageSettings.scale_text(WS.IMAGE_SCALES[step])]


static func trial_lines(trial: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if not usable(trial):
		return out
	for s: Dictionary in trial["measured"]:
		out.append("  moyenne%s, %.2f millions de points : carte %s, processeur %.1f ms, une image toutes les %.1f ms (%d images)" % [
			" allégée" if s["kind"] == ImageChoice.LIGHT else "", ImageChoice.megapixels(trial["window"], s["scale"]),
			"%.1f ms" % s["gpu"] if s["gpu"] > 0.0 else "inconnue", s["cpu"], s["frame"], s["frames"]])
	for kind: String in trial["models"]:
		var m: Dictionary = trial["models"][kind]
		out.append("  soit (%s) : %.2f ms de part fixe, %.2f ms par million de points" % [kind.replace("allegee", "allégée"), m["fixed"], m["per_mpx"]])
	out.append("  choix : %s, définition %s en plein écran ; scène %s, %.0f s" % [
		ImageSettings.quality_text(trial["choice"]["quality"], trial["choice"]["light"]),
		ImageSettings.scale_text(WS.IMAGE_SCALES[trial["choice"]["step"]]), "entière" if trial["whole"] else "incomplète", trial["seconds"]])
	if not trial["whole"]:
		out.append("  (scène incomplète : elle n'a pas fini de se bâtir dans le temps donné ; les mesures sont comptées %d %% plus lourdes)" % roundi((WS.IMAGE_UNFINISHED_FACTOR - 1.0) * 100.0))
	return out


## La fin rapportée au début : 1 quand rien ne change. `gpu` est ramené à la même
## définition par le premier essai, et ne vaut que si `gpu_known` (la carte dit son
## temps) ; `cpu_ms` : ce que le processeur prend de plus, en ms ; `scene` compare le
## premier et le dernier essai (rien ne change s'il n'y en a qu'un).
static func compare(good: Array, seen: Array) -> Dictionary:
	var ends := WS.IMAGE_REPORT_ENDS
	var start := seen.slice(0, ends)
	var end := seen.slice(-ends)
	var m: Dictionary = good[0]["models"][ImageChoice.FULL] if not good.is_empty() else {}
	var cpu := func(r: Dictionary) -> float: return r["script"] + r["physics"] + r["render"]
	var gpu := func(r: Dictionary) -> float:
		var expected := ImageChoice.time_at(m, r["pixels"], r["scale"]) if not m.is_empty() else 1.0
		return r["gpu"] / maxf(expected, 0.001)
	var of := func(key: String) -> Callable: return func(r: Dictionary) -> float: return float(r[key])
	var known := _mean(start, of.call("gpu")) > 0.0 and _mean(end, of.call("gpu")) > 0.0
	var out := {"fps_start": _mean(start, of.call("fps")), "fps_end": _mean(end, of.call("fps")),
		"cpu": _ratio(start, end, cpu), "cpu_ms": _mean(end, cpu) - _mean(start, cpu), "gpu": _ratio(start, end, gpu) if known else 1.0,
		"gpu_known": known, "scene": {"gpu": 1.0},
		# La version à télécharger ne compte pas sa mémoire : 0.
		"memory_known": _mean(start, of.call("memory")) > 0.0}
	for key: String in ["gauge", "nodes", "memory", "draws"]:
		out[key] = _ratio(start, end, of.call(key))
	if good.size() >= 2:
		out["scene"] = same_scene(good[0], good[-1])
	return out


static func _mean(some: Array, value: Callable) -> float:
	var sum := 0.0
	for r: Dictionary in some:
		sum += value.call(r)
	return sum / maxi(some.size(), 1)


static func _ratio(start: Array, end: Array, value: Callable) -> float:
	var a := _mean(start, value)
	return _mean(end, value) / a if a > 0.0 else 1.0


static func row_text(r: Dictionary) -> String:
	var t := int(r["time"])
	return "%5d:%02d  %5.1f  %4.0f  %6.1f  %4.1f  %5.1f  %5.1f  %6d  %6.2f  %5d  %4.0f  %5.0f  %6d  %6.0f  %6d  %5d  %s, %s%s" % [
		t / 60, t % 60, r["fps"], r["worst"], r["script"], r["physics"], r["render"], r["gpu"], roundi(r["scale"] * 100.0),
		r["gauge"], r["nodes"], r["memory"], r["video"], r["draws"], r["shapes"], r["jobs"], r["edits"],
		r["region"], r["hour"], "" if r["focused"] else " (fenêtre à l'écart)"]
