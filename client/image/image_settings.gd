class_name ImageSettings
extends RefCounted
## Les réglages de l'image de cet ordinateur : ce que le joueur a choisi (écran
## « Image »), ce que l'essai a trouvé (ImageTrial), et ce qui s'applique. Tout
## vient du profil local (Session, section [options]) ; rien n'en part.
##
## Sans choix du joueur, tout est automatique : la qualité et la définition de
## départ viennent de l'essai, puis ImageKeeper tient la fluidité. Choisis à la
## main, ils ne bougent plus.

## Clés du profil (section [options]).
const OPT_AUTO := "image_auto"
const OPT_QUALITY := "image_qualite"
const OPT_SCALE := "image_definition"
const OPT_CAP := "image_plafond"
const OPT_TRIALS := "image_essais"
const OPT_EASED := "image_plus_legere"

## Ce que le profil n'a pas voulu garder (illisible, il n'est jamais réécrit) :
## vaut jusqu'à la fermeture du jeu.
static var memory := {}

## « Refaire l'essai » demandé pendant une partie : au retour au menu.
static var again := false


## Vrai dans le vrai jeu, à l'écran. Jamais sans écran, ni dans les tests, les
## outils et les captures (lancés par -s) : leurs images ne changent pas.
static func active() -> bool:
	return ArrivalVeil.has_screen() and Engine.get_main_loop() != null and Engine.get_main_loop().get_script() == null


## Le profil (autoload Session), sans son nom : les outils et les tests compilent
## ces scripts avant qu'il existe.
static func profile() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Session")


static func _read(session: Node, key: String, default: Variant) -> Variant:
	return memory[key] if memory.has(key) else session.get_option(key, default)


static func _write(session: Node, key: String, value: Variant) -> void:
	if session.set_option(key, value) == OK:
		memory.erase(key)
	else:
		memory[key] = value


# --- Ce que le joueur a choisi ---------------------------------------------------

## {auto, quality, scale (part du côté), cap}, valeurs sûres.
static func chosen(session: Node) -> Dictionary:
	return sanitize({"auto": _read(session, OPT_AUTO, true), "quality": _read(session, OPT_QUALITY, WS.QUALITY_DEFAULT),
		"scale": _read(session, OPT_SCALE, 1.0), "cap": _read(session, OPT_CAP, WS.IMAGE_CAP_DEFAULT)})


## Un profil retouché à la main ne casse rien : une valeur inconnue reprend celle
## d'office (pure, testée).
static func sanitize(c: Dictionary) -> Dictionary:
	var quality := str(c.get("quality", ""))
	var scale: Variant = c.get("scale")
	var cap: Variant = c.get("cap")
	var auto: Variant = c.get("auto")
	return {"auto": auto if auto is bool else true,
		"quality": quality if WS.QUALITY_LEVELS.has(quality) else WS.QUALITY_DEFAULT,
		"scale": WS.IMAGE_SCALES[nearest_step(float(scale))] if scale is float or scale is int else 1.0,
		"cap": int(cap) if (cap is float or cap is int) and WS.IMAGE_CAPS.has(int(cap)) else WS.IMAGE_CAP_DEFAULT}


static func choose(session: Node, c: Dictionary) -> void:
	var s := sanitize(c)
	for pair: Array in [[OPT_AUTO, s["auto"]], [OPT_QUALITY, s["quality"]], [OPT_SCALE, s["scale"]], [OPT_CAP, s["cap"]]]:
		if var_to_str(_read(session, pair[0], "")) != var_to_str(pair[1]):
			_write(session, pair[0], pair[1])


## Rang de la définition proposée la plus proche de `scale`.
static func nearest_step(scale: float) -> int:
	var best := 0
	for i in WS.IMAGE_SCALES.size():
		if absf(WS.IMAGE_SCALES[i] - scale) < absf(WS.IMAGE_SCALES[best] - scale):
			best = i
	return best


# --- Ce que l'essai a trouvé -------------------------------------------------------

## La plus grande fenêtre possible sur l'écran du jeu, en pixels.
static func screen_pixels(window: Window) -> Vector2i:
	var s := DisplayServer.screen_get_size(window.current_screen)
	return s if s.x > 0 and s.y > 0 else window.size


## Images par seconde de l'écran du jeu ; 0 : le système ne le dit pas.
static func screen_refresh(window: Window) -> float:
	var r := DisplayServer.screen_get_refresh_rate(window.current_screen)
	return r if is_finite(r) and r > 1.0 else 0.0


static func signature(window: Window) -> String:
	return ImageChoice.signature(RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(),
		screen_pixels(window))


## L'essai de cet ordinateur et de cet écran : {models, choice, …} ; {} s'il est à
## faire ; {skipped: true} s'il a été passé.
static func trial(session: Node, p_signature: String) -> Dictionary:
	return find_trial(_read(session, OPT_TRIALS, []), p_signature)


static func find_trial(list: Variant, p_signature: String) -> Dictionary:
	if list is Array:
		for t: Variant in list:
			if t is Dictionary and str((t as Dictionary).get("signature")) == p_signature and is_readable(t):
				return t
	return {}


static func is_skipped(t: Dictionary) -> bool:
	return t.get("skipped") is bool and t["skipped"]


static func usable(t: Dictionary) -> bool:
	return not t.is_empty() and not is_skipped(t)


## Un essai écrit par une version plus récente, ou abîmé, est à refaire.
static func is_readable(t: Dictionary) -> bool:
	if is_skipped(t):
		return true
	var c: Variant = t.get("choice")
	var models: Variant = t.get("models")
	if not c is Dictionary or not models is Dictionary or not (models as Dictionary).has(ImageChoice.FULL):
		return false
	for m: Variant in (models as Dictionary).values():
		if not m is Dictionary or not m.get("gpu") is bool \
				or not ["fixed", "per_mpx", "cpu"].all(func(k: String) -> bool: return _is_time(m.get(k))):
			return false
	return c.get("quality") is String and WS.QUALITY_LEVELS.has(c["quality"]) and c.get("light") is bool and c.get("held") is bool \
		and c.get("step") is int and c["step"] >= 0 and c["step"] < WS.IMAGE_SCALES.size()


static func _is_time(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(v) and v >= 0


## La liste avec l'essai `t` en tête, les plus anciens oubliés (pure, testée).
static func with_trial(list: Variant, t: Dictionary) -> Array:
	var out: Array = [t]
	if list is Array:
		for old: Variant in list:
			if out.size() < WS.IMAGE_TRIALS_KEPT and old is Dictionary and str((old as Dictionary).get("signature")) != t["signature"]:
				out.append(old)
	return out


## Ce qu'on garde après l'essai `t`, quand on avait `old` ({} : aucun). Passé, il
## n'efface jamais un bon essai. Demandé par le joueur (`asked`), il remplace ; fait
## de lui-même, le plus rapide des deux reste (ImageChoice.quicker). `passes` : fois
## où il s'est fait. Fonction pure (testée).
static func settle_trial(old: Dictionary, t: Dictionary, asked: bool) -> Dictionary:
	if is_skipped(t):
		return old if usable(old) else t
	var out := t
	if usable(old) and not asked:
		out = ImageChoice.quicker(old, t, t["screen"])
	out = out.duplicate()
	var before: Variant = old.get("passes")
	out["passes"] = WS.IMAGE_TRIAL_PASSES if asked else (before if before is int else 0) + 1
	return out


## Vrai si l'essai gardé est à confirmer à un autre lancement : il a allégé quelque
## chose, et l'ordinateur était peut-être occupé.
static func to_confirm(t: Dictionary) -> bool:
	var passes: Variant = t.get("passes")
	return usable(t) and ImageChoice.eases(t["choice"]) and (passes if passes is int else 0) < WS.IMAGE_TRIAL_PASSES


static func remember(session: Node, t: Dictionary, asked := false) -> void:
	_write(session, OPT_TRIALS, with_trial(_read(session, OPT_TRIALS, []), settle_trial(trial(session, t["signature"]), t, asked)))
	if asked and not is_skipped(t) and not eased(session).is_empty():
		_write(session, OPT_EASED, "")


# --- Ce que le jeu a constaté --------------------------------------------------------

## En jouant, cette qualité ne tient pas, même au plancher de la définition
## (ImageKeeper) : en automatique, le prochain monde s'ouvre dans celle d'en
## dessous. Un essai demandé par le joueur l'oublie. Rend la nouvelle qualité, ""
## s'il n'y a pas plus léger.
static func ease(session: Node, quality: String) -> String:
	var rank := WS.QUALITY_LEVELS.find(quality)
	if rank <= 0:
		return ""
	_write(session, OPT_EASED, WS.QUALITY_LEVELS[rank - 1])
	return WS.QUALITY_LEVELS[rank - 1]


## La plus haute qualité que l'automatique prend, "" sans limite.
static func eased(session: Node) -> String:
	var q: Variant = _read(session, OPT_EASED, "")
	return q if q is String and WS.QUALITY_LEVELS.has(q) else ""


# --- Ce qui s'applique ---------------------------------------------------------------

## {auto, quality, light, top, start et bottom (rangs des définitions permises et de
## départ), cap, cost (ImagePacer.bounds), gpu (faux : l'essai n'a pas cru le temps que dit
## la carte graphique, le jeu ne le croit pas non plus)} dans une fenêtre de `pixels` : le choix
## du joueur, sinon celui de l'essai `t` ({} : aucun), sinon les réglages d'office ;
## `most` : la plus haute qualité permise (eased). En automatique, la définition
## part de `start` et se règle entre `top` et `bottom` (ImagePacer) ; à la main,
## elle est fixe. Fonction pure (testée).
static func plan(c: Dictionary, t: Dictionary, pixels: Vector2i, most := "") -> Dictionary:
	if not c["auto"]:
		var step := nearest_step(c["scale"])
		return {"auto": false, "quality": c["quality"], "light": false, "top": step, "start": step, "bottom": step, "cap": c["cap"],
			"cost": PackedFloat32Array(), "gpu": true}
	var choice := {"quality": WS.QUALITY_DEFAULT, "light": false}
	if usable(t):
		choice = t["choice"]
	if not most.is_empty() and WS.QUALITY_LEVELS.find(choice["quality"]) > WS.QUALITY_LEVELS.find(most):
		choice = {"quality": most, "light": false}
	var out := {"auto": true, "quality": choice["quality"], "light": choice["light"], "top": 0, "start": 0,
		"bottom": ImageChoice.floor_step(pixels.y), "cap": WS.IMAGE_CAP_DEFAULT, "cost": PackedFloat32Array(), "gpu": true}
	if usable(t):
		out["start"] = mini(ImageChoice.window_step(t["models"], choice, pixels), out["bottom"])
		var m := ImageChoice.model_for(t["models"], choice["quality"], choice["light"])
		out["cost"] = ImageChoice.costs(m, pixels)
		out["gpu"] = m["gpu"]
	return out


## Le plan de cet ordinateur, maintenant.
static func current(session: Node, window: Window) -> Dictionary:
	var c := chosen(session)
	# Un essai vaut pour la qualité qu'il a choisie, pas pour celle du lancement.
	if VisualSettings.quality_is_explicit() or not c["auto"]:
		return plan(c, {}, window.size)
	return plan(c, trial(session, signature(window)), window.size, eased(session))


## La qualité du prochain monde ouvert (au menu ; `--qualite=` l'emporte).
static func apply_quality(session: Node, window: Window) -> void:
	var p := current(session, window)
	VisualSettings.choose(p["quality"], p["light"], not p["auto"] or not eased(session).is_empty())


## Images par seconde données à Engine.max_fps pour un plafond `cap` sur un écran
## qui en montre `refresh` (0 ou moins : inconnu). L'écran tient déjà le plafond
## quand il n'en montre pas plus : deux horloges se gêneraient.
static func max_fps_for(cap: int, refresh: float) -> int:
	return 0 if cap > 0 and refresh > 0.0 and refresh < cap + 1.5 else cap


## Temps prévu pour une image (ms) : le plafond, ou l'écran s'il est plus lent.
static func room_for(cap: int, refresh: float) -> float:
	var per_second := float(cap)
	if refresh > 0.0:
		per_second = minf(per_second, refresh) if cap > 0 else refresh
	return 1000.0 / (per_second if per_second > 0.0 else float(WS.IMAGE_CAP_DEFAULT))


## Comment agrandir l'image du monde à la taille de la fenêtre : MetalFX sur un Mac
## qui le sait, FSR 1 ailleurs en Forward+, sinon le plus simple.
static func upscaler() -> Viewport.Scaling3DMode:
	if not VisualSettings.screen_effects_supported(RenderingServer.get_current_rendering_method()):
		return Viewport.SCALING_3D_MODE_BILINEAR
	var device := RenderingServer.get_rendering_device()
	if device != null and device.has_feature(RenderingDevice.SUPPORTS_METALFX_SPATIAL):
		return Viewport.SCALING_3D_MODE_METALFX_SPATIAL
	return Viewport.SCALING_3D_MODE_FSR


## Règle la définition du monde de `view` (une fenêtre, un Viewport) ; `mode` : comment
## l'agrandir, celui qui convient à `scale` s'il n'est pas dit. MetalFX et FSR ne savent
## qu'agrandir : les deux réglages ne se font jamais dans un ordre où l'un d'eux serait en
## place au-dessus de 1, même une image (Godot s'en plaint dans le journal).
static func set_scale(view: Object, scale: float, mode := -1) -> void:
	if mode < 0:
		mode = Viewport.SCALING_3D_MODE_BILINEAR if scale >= 1.0 else upscaler()
	if mode == Viewport.SCALING_3D_MODE_BILINEAR:
		view.scaling_3d_mode = mode
	view.scaling_3d_scale = scale
	view.scaling_3d_mode = mode


# --- Dit simplement --------------------------------------------------------------------

static func quality_text(quality: String, light := false) -> String:
	return quality + (" allégée" if light else "")


static func scale_text(scale: float) -> String:
	return "pleine" if scale >= 0.999 else "%d %%" % roundi(scale * 100.0)
