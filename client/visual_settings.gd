class_name VisualSettings
extends RefCounted
## Style et qualité de l'affichage choisis au lancement (jalon 7) :
##   godot --path . -- --style=blocs        ancien style cubique
##   godot --path . -- --qualite=basse      réglage pour GPU modeste
##   godot --path . -- --relief=0           sol en cubes (repli)
##   godot --path . -- --allure=base        l'allure d'avant l'aventure peinte
##   godot --path . -- --allure=<nom>       une allure de client/allure/
## Purement visuel : ni le serveur, ni la génération, ni les règles, ni le
## réseau ne les lisent (deux joueurs de styles différents jouent ensemble).
## Décidés une fois pour toute la partie (la bibliothèque de blocs est
## construite une fois) : lus au premier appel, depuis les arguments.

static var _known := false
static var _midpoly := WS.MIDPOLY_STYLE
static var _quality := WS.QUALITY_DEFAULT
static var _relief := WS.RELIEF_STYLE
static var _allure_name := WS.ALLURE_DEFAULT
static var _allure: Allure
## Vrai si --qualite= a été donné (sinon le style blocs garde les ombres
## d'avant le jalon 7, celles de scenes/game.tscn).
static var _quality_explicit := false
## Vrai si la qualité vient du joueur (écran « Image ») ou de ce que le jeu a
## constaté : le style blocs la suit alors aussi, comme avec --qualite=.
static var _quality_wanted := false
## « Moyenne » allégée : ce qui coûte sans presque se voir prend les valeurs de
## WS.QUALITY_LIGHT et WS.PEINT_LIGHT (choix de l'essai de l'image, ImageChoice).
static var _light := false
## Réglage pour lequel l'allure gardée a été faite.
static var _allure_setting := []
## Valeurs imposées une à une, par-dessus tout (tools/cout_image.gd).
static var imposed := {}


## Lit les arguments de lancement (après --) : {midpoly : bool, relief : bool,
## allure : nom, quality : nom du réglage, quality_explicit : vrai si
## --qualite= valide est donné, warnings : messages pour les valeurs inconnues, ignorées}.
## Fonction pure (testée).
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out := {"midpoly": WS.MIDPOLY_STYLE, "relief": WS.RELIEF_STYLE, "allure": WS.ALLURE_DEFAULT,
		"quality": WS.QUALITY_DEFAULT, "quality_explicit": false,
		"warnings": PackedStringArray()}
	for arg in args:
		if arg.begins_with(WS.STYLE_ARG):
			var style := arg.trim_prefix(WS.STYLE_ARG)
			if style == WS.STYLE_BLOCKS:
				out["midpoly"] = false
			elif style == WS.STYLE_MIDPOLY:
				out["midpoly"] = true
			else:
				out["warnings"].append("Style inconnu « %s » (%s ou %s) : ignoré." % [style, WS.STYLE_BLOCKS, WS.STYLE_MIDPOLY])
		elif arg == WS.RELIEF_OFF_ARG or arg == WS.RELIEF_ON_ARG:
			out["relief"] = arg == WS.RELIEF_ON_ARG
		elif arg.begins_with(WS.ALLURE_ARG):
			out["allure"] = arg.trim_prefix(WS.ALLURE_ARG)
		elif arg.begins_with(WS.QUALITY_ARG):
			var quality := arg.trim_prefix(WS.QUALITY_ARG)
			if WS.QUALITY_LEVELS.has(quality):
				out["quality"] = quality
				out["quality_explicit"] = true
			else:
				out["warnings"].append("Qualité inconnue « %s » (%s) : ignorée." % [quality, ", ".join(WS.QUALITY_LEVELS)])
	return out


static func _ensure() -> void:
	if _known:
		return
	_known = true
	var parsed := parse_args(OS.get_cmdline_user_args())
	_midpoly = parsed["midpoly"]
	_quality = parsed["quality"]
	_relief = parsed["relief"]
	_allure_name = parsed["allure"]
	_quality_explicit = parsed["quality_explicit"]
	for w: String in parsed["warnings"]:
		push_warning(w)
	var method := RenderingServer.get_current_rendering_method()
	if _midpoly and not midpoly_supported(method):
		push_warning("Style mid-poly : moteur de rendu « %s » non pris en charge, ancien style cubique à la place." % method)
		_midpoly = false


## Impose le style, la qualité et le relief sans cubes (outils de mesure ; avant
## toute construction de la bibliothèque de blocs).
static func configure(midpoly: bool, quality: String, relief_on := WS.RELIEF_STYLE) -> void:
	_known = true
	_midpoly = midpoly
	_relief = relief_on
	_quality = quality if WS.QUALITY_LEVELS.has(quality) else WS.QUALITY_DEFAULT
	_quality_explicit = true
	_light = false


## Qualité choisie par l'écran « Image » ou par l'essai (ImageSettings), au menu :
## elle vaut pour le prochain monde ouvert. `--qualite=` l'emporte toujours.
## `wanted` : voir _quality_wanted.
static func choose(p_quality: String, light := false, wanted := false) -> void:
	_ensure()
	if not _quality_explicit and WS.QUALITY_LEVELS.has(p_quality):
		_quality_wanted = wanted
		_take(p_quality, light and p_quality == WS.QUALITY_MEDIUM)


## L'essai de l'image mesure toujours le même réglage, quel que soit celui du jeu :
## revient ce qu'il faut rendre ensuite à `give_back`.
static func borrow(p_quality: String) -> Array:
	_ensure()
	var own := [_quality, _light]
	_take(p_quality, false)
	return own


static func give_back(own: Array) -> void:
	_take(own[0], own[1])


## Refait l'allure à la prochaine demande, allégée ou non (tools/cout_image.gd).
static func remake(light: bool) -> void:
	_allure = null
	_take(_quality, light)


## « Moyenne » allégée, sans refaire l'allure : qui l'appelle remet lui-même ce
## qui est déjà montré à ce réglage (ImageScene.lighten).
static func lighten() -> void:
	_light = true
	_allure_setting = [_quality, _light]


## L'allure garde ses matières et ses maillages, faits pour un réglage : elle est
## refaite à la prochaine demande s'il change (jamais pendant une partie).
static func _take(p_quality: String, light: bool) -> void:
	_quality = p_quality
	_light = light
	if _allure_setting != [_quality, _light]:
		_allure = null
	if MidPolyStyle.leaves_material != null:
		MidPolyStyle.leaves_material.set_shader_parameter("hide_distance", float(get_value("leaf_hide_distance")))


## Vrai si `--qualite=` a été donné au lancement.
static func quality_is_explicit() -> bool:
	_ensure()
	return _quality_explicit


static func is_light() -> bool:
	return _light


## Vrai si le style mid-poly est actif (faux : ancien style cubique).
static func midpoly() -> bool:
	_ensure()
	return _midpoly


## Vrai si les éléments décoratifs (herbes, boules de feuillage…) sont actifs.
static func props_enabled() -> bool:
	return midpoly() and WS.MIDPOLY_PROPS


## Nom du réglage de qualité (WS.QUALITY_LEVELS).
static func quality() -> String:
	_ensure()
	return _quality


## Valeur `key` (WS.QUALITY_KEYS) du réglage de qualité actif.
static func get_value(key: String) -> Variant:
	return pick(WS.QUALITY_PRESETS, WS.QUALITY_LIGHT, key)


## Valeur `key` d'une table de réglages (`presets` : qualité -> valeurs ; `light` :
## celles que « moyenne » allégée remplace).
static func pick(presets: Dictionary, light: Dictionary, key: String) -> Variant:
	if imposed.has(key):
		return imposed[key]
	if _light and light.has(key):
		return light[key]
	return presets[quality()][key]


## Vrai si le moteur de rendu `method` (RenderingServer.get_current_rendering_method)
## fournit le tampon des normales lu par la passe des arêtes et la SSAO.
static func screen_effects_supported(method: String) -> bool:
	return method == WS.RENDERER_FORWARD_PLUS


## Vrai si le style mid-poly s'affiche correctement avec le moteur de rendu
## `method` (Forward+ ou Mobile ; pas Compatibility).
static func midpoly_supported(method: String) -> bool:
	return method != WS.RENDERER_COMPATIBILITY


## Points lus par la passe des arêtes (0 : pas de passe). Hors Forward+, la
## passe est sautée avec un avertissement (pas d'erreur).
static func edge_samples() -> int:
	if not midpoly() or not WS.MIDPOLY_EDGES:
		return 0
	var samples: int = get_value("edge_samples")
	if samples > 0 and not screen_effects_supported(RenderingServer.get_current_rendering_method()):
		push_warning("Arêtes du style mid-poly : moteur de rendu « %s » sans tampon des normales, passe sautée (Forward+ requis)."
			% RenderingServer.get_current_rendering_method())
		return 0
	return samples


## Vrai si le réglage de qualité règle les ombres du soleil (portée, carte,
## douceur) : toujours en mid-poly ; en style blocs, seulement si la qualité a été
## demandée (--qualite=, ou _quality_wanted ; sinon l'ancien aspect : réglages de
## scenes/game.tscn et du projet). Fonction pure (testée).
static func shadows_from_quality(is_midpoly: bool, wanted: bool) -> bool:
	return is_midpoly or wanted


## Réglages de rendu du réglage de qualité : ombres du soleil (portée, carte,
## douceur ; voir shadows_from_quality), occlusion ambiante d'écran.
static func apply_rendering(sun: DirectionalLight3D) -> void:
	if not shadows_from_quality(midpoly(), _quality_explicit or _quality_wanted):
		return
	if sun != null:
		sun.directional_shadow_max_distance = get_value("sun_shadow_distance")
	RenderingServer.directional_shadow_atlas_set_size(get_value("shadow_atlas"), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(get_value("soft_shadow_quality"))
	RenderingServer.environment_glow_set_use_bicubic_upscale(get_value("glow_smooth"))
	if ssao_enabled():
		RenderingServer.environment_set_ssao_quality(get_value("ssao_quality"), WS.SSAO_HALF_SIZE,
			WS.SSAO_ADAPTIVE_TARGET, WS.SSAO_BLUR_PASSES, WS.SSAO_FADEOUT_FROM, WS.SSAO_FADEOUT_TO)


## Vrai si la SSAO est demandée et possible avec ce moteur de rendu.
static func ssao_enabled() -> bool:
	return int(get_value("ssao_quality")) >= 0 \
		and screen_effects_supported(RenderingServer.get_current_rendering_method())


## Relief sans cubes, arbres entiers et ouvrages de l'allure : par défaut
## (WS.RELIEF_STYLE). Faux avec --relief=0, le style blocs, ou le moteur
## Compatibility (qui prend ce style) : les cubes, comme avant.
static func relief() -> bool:
	_ensure()
	return _relief and _midpoly


## L'allure de la partie (--allure=<nom>, sinon WS.ALLURE_DEFAULT), la même du
## début à la fin. Inconnue ou illisible : l'allure de base, avec un
## avertissement.
static func allure() -> Allure:
	_ensure()
	if _allure == null:
		_allure = charger_allure(_allure_name)
		_allure_setting = [_quality, _light]
	return _allure


static func charger_allure(nom: String) -> Allure:
	if nom != WS.ALLURE_BASE:
		var chemin := WS.ALLURE_PATH % nom
		if nom.is_valid_filename() and ResourceLoader.exists(chemin):
			var script := load(chemin) as GDScript
			if script != null and script.can_instantiate():
				var a := script.new() as Allure
				if a != null:
					a.nom = nom
					return a
		push_warning("Allure inconnue « %s » : allure de base." % nom)
	return Allure.new()
