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


# --- Ce que le joueur a choisi ---------------------------------------------------

## {auto, quality, scale (part du côté), cap}, valeurs sûres.
static func chosen(session: Node) -> Dictionary:
	return sanitize({"auto": session.get_option(OPT_AUTO, true), "quality": session.get_option(OPT_QUALITY, WS.QUALITY_DEFAULT),
		"scale": session.get_option(OPT_SCALE, 1.0), "cap": session.get_option(OPT_CAP, WS.IMAGE_CAP_DEFAULT)})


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
		if var_to_str(session.get_option(pair[0], "")) != var_to_str(pair[1]):
			session.set_option(pair[0], pair[1])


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
	return find_trial(session.get_option(OPT_TRIALS, []), p_signature)


static func find_trial(list: Variant, p_signature: String) -> Dictionary:
	if list is Array:
		for t: Variant in list:
			if t is Dictionary and str((t as Dictionary).get("signature")) == p_signature and is_readable(t):
				return t
	return {}


static func is_skipped(t: Dictionary) -> bool:
	return t.get("skipped") is bool and t["skipped"]


## Un essai écrit par une version plus récente, ou abîmé, est à refaire.
static func is_readable(t: Dictionary) -> bool:
	if is_skipped(t):
		return true
	var c: Variant = t.get("choice")
	var models: Variant = t.get("models")
	if not c is Dictionary or not models is Dictionary or not (models as Dictionary).get(ImageChoice.FULL) is Dictionary:
		return false
	for m: Variant in (models as Dictionary).values():
		if not m is Dictionary or not (m as Dictionary).has_all(["fixed", "per_mpx", "cpu", "gpu"]):
			return false
	return WS.QUALITY_LEVELS.has(str((c as Dictionary).get("quality"))) and (c as Dictionary).has_all(["light", "step", "held"])


## La liste avec l'essai `t` en tête, les plus anciens oubliés (pure, testée).
static func with_trial(list: Variant, t: Dictionary) -> Array:
	var out: Array = [t]
	if list is Array:
		for old: Variant in list:
			if out.size() < WS.IMAGE_TRIALS_KEPT and old is Dictionary and str((old as Dictionary).get("signature")) != t["signature"]:
				out.append(old)
	return out


static func remember(session: Node, t: Dictionary) -> void:
	session.set_option(OPT_TRIALS, with_trial(session.get_option(OPT_TRIALS, []), t))


# --- Ce qui s'applique ---------------------------------------------------------------

## {quality, light, top et bottom (rangs des définitions la plus haute et la plus
## basse), cap, auto} dans une fenêtre de `pixels` : le choix du joueur, sinon
## celui de l'essai `t` ({} : aucun), sinon les réglages d'office. En automatique,
## la définition se règle entre `top` et `bottom` (ImagePacer) ; à la main, elle
## est fixe. Fonction pure (testée).
static func plan(c: Dictionary, t: Dictionary, pixels: Vector2i) -> Dictionary:
	if not c["auto"]:
		var step := nearest_step(c["scale"])
		return {"auto": false, "quality": c["quality"], "light": false, "top": step, "bottom": step, "cap": c["cap"]}
	var out := {"auto": true, "quality": WS.QUALITY_DEFAULT, "light": false, "top": 0,
		"bottom": ImageChoice.floor_step(pixels.y), "cap": WS.IMAGE_CAP_DEFAULT}
	if t.is_empty() or is_skipped(t):
		return out
	out["quality"] = t["choice"]["quality"]
	out["light"] = t["choice"]["light"]
	out["top"] = mini(ImageChoice.window_step(t["models"], t["choice"], pixels), out["bottom"])
	return out


## Le plan de cet ordinateur, maintenant.
static func current(session: Node, window: Window) -> Dictionary:
	var c := chosen(session)
	# Un essai vaut pour la qualité qu'il a choisie, pas pour celle du lancement.
	var used: bool = c["auto"] and not VisualSettings.quality_is_explicit()
	return plan(c, trial(session, signature(window)) if used else {}, window.size)


## La qualité du prochain monde ouvert (au menu ; `--qualite=` l'emporte).
static func apply_quality(session: Node, window: Window) -> void:
	var p := current(session, window)
	VisualSettings.choose(p["quality"], p["light"])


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


# --- Dit simplement --------------------------------------------------------------------

static func quality_text(quality: String, light := false) -> String:
	return quality + (" allégée" if light else "")


static func scale_text(scale: float) -> String:
	return "pleine" if scale >= 0.999 else "%d %%" % roundi(scale * 100.0)
