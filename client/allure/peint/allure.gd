extends Allure
## « L'aventure peinte » (--allure=peint) : volumes simples et ronds, lumière en
## deux ou trois tons tendres, ombres colorées, bordure de lumière, grandes
## herbes de la couleur du sol, gros nuages lents, lointains bleutés en
## couches. Chez nous seulement : la pierre levée percée d'un œil, et le filon
## d'or qui affleure de roche en roche jusqu'à elle.
## Tout est affichage ; les images des matières sont fabriquées par le code.

const DOSSIER := "res://client/allure/peint/"
const Nuages := preload("res://client/allure/peint/nuages.gd")
const Carte := preload("res://client/allure/peint/carte.gd")
const Lointain := preload("res://client/allure/peint/lointain.gd")
const Arbres := preload("res://client/allure/peint/arbres.gd")
const Prairie := preload("res://client/allure/peint/prairie.gd")
const Roches := preload("res://client/allure/peint/roches.gd")
const Filon := preload("res://client/allure/peint/filon.gd")
const Habit := preload("res://client/allure/peint/habit.gd")
const Lucioles := preload("res://client/allure/peint/lucioles.gd")
const PRESENCES_MAX := 12

## La lumière des heures : heure, soleil (ou lune), force, lumière d'ombre,
## rebond du sol, brume, densité, halo du soleil, force du halo, haut du ciel,
## horizon, nuage clair, nuage à l'ombre, chair du nuage (entre les deux).
## De la crème, de la pêche, du miel ; à l'ombre, un bleu tendre, jamais mauve.
const HEURES := [
	[0.000, "bcd2ff", 0.31, "465c88", "454a62", "3c5880", 0.0034, "98aac4", 0.35, "1a315c", "587c9e", "a3b6d2", "445d88", "6d86ae"],
	[0.200, "bcd2ff", 0.42, "61769e", "585a72", "48648c", 0.0036, "b0a8bc", 0.45, "243f6c", "788fae", "aeb8d0", "4f6490", "7d8eb2"],
	[0.245, "ffb983", 0.44, "97a7c6", "a08c80", "bcc3cf", 0.0040, "ffca9e", 0.90, "6ea2cc", "fbdec4", "ffe8d0", "a9b4cb", "ffcaa4"],
	[0.315, "ffdca4", 0.96, "a4b8cf", "c6b092", "bdd8e2", 0.0029, "ffeac2", 0.85, "61b0dc", "f4f0da", "fffaea", "c4d2de", "ffeed4"],
	[0.500, "fff0d2", 0.95, "a7bcd9", "c0b296", "b4d8e6", 0.0026, "fff3da", 0.40, "50a6da", "e2f0ea", "ffffff", "c2d1e2", "f8f1e2"],
	[0.620, "ffdfa8", 0.98, "a6b6cf", "c9ae88", "c3d5db", 0.0028, "ffe5b6", 0.75, "5ca8d8", "f6ecd2", "fffaea", "c3cdd8", "ffe9ca"],
	[0.690, "ffc67c", 0.90, "a0aec8", "cda67e", "d5d0c6", 0.0031, "ffd593", 0.95, "70abd3", "ffe8c2", "fff2d4", "bcc3cf", "ffdbb0"],
	[0.755, "ff9c60", 0.52, "8f9ebe", "b28c78", "c3b0b2", 0.0038, "ffb580", 1.00, "587fb4", "fccda6", "ffdcb6", "9fa3bb", "ffbd92"],
	[0.800, "bcd2ff", 0.40, "6e82a9", "67657c", "64799c", 0.0036, "d2a8a2", 0.60, "2c497a", "979fb6", "bcbccc", "586a92", "9a9ab6"],
	[0.860, "bcd2ff", 0.31, "465c88", "454a62", "3c5880", 0.0034, "98aac4", 0.35, "1a315c", "587c9e", "a3b6d2", "445d88", "6d86ae"],
	[1.000, "bcd2ff", 0.31, "465c88", "454a62", "3c5880", 0.0034, "98aac4", 0.35, "1a315c", "587c9e", "a3b6d2", "445d88", "6d86ae"],
]
## Le soleil se lève droit à l'est, à peine au nord : le matin, la forêt ne
## couche pas ses ombres sur la plage d'arrivée.
const SOLEIL_NORD := 0.16
const DERIVE_NUAGES := 0.0016 # rad par seconde

## Ce que chaque réglage de qualité montre (le style reste le même : ce sont les
## herbes au loin, la finesse des arbres et la portée des ombres qui changent).
## herbe : touffes par carré, brins, pans, distances, largeur (voir prairie.gd) ;
## portee : où les derniers brins s'effacent ; fleurs : par carré, distance ;
## arbres : distances du maillage simple, puis de la silhouette ; touches : part
## des touches de pinceau du feuillage ; ombres : portée des ombres des arbres ;
## mousse : pas par bloc du toit ; nuit : lucioles.
const REGLAGES := {
	"basse": {
		"herbe": [[960, 5, 1, 0.0, 17.0, 0.040], [600, 4, 1, 17.0, 34.0, 0.062], [260, 3, 1, 34.0, 62.0, 0.125]],
		"portee": Vector2(48.0, 60.0), "fleurs": 90, "fleurs_loin": 22.0,
		"arbres": Vector2(24.0, 74.0), "touches": 0.55, "ombres": 52.0, "mousse": 3, "nuit": false,
	},
	"moyenne": {
		"herbe": [[1300, 6, 2, 0.0, 16.0, 0.029], [1050, 5, 1, 16.0, 32.0, 0.044], [600, 4, 1, 32.0, 58.0, 0.078], [260, 3, 1, 58.0, 92.0, 0.165]],
		"portee": Vector2(74.0, 90.0), "fleurs": 170, "fleurs_loin": 30.0,
		"arbres": Vector2(38.0, 112.0), "touches": 0.8, "ombres": 72.0, "mousse": 5, "nuit": true,
	},
	"haute": {
		"herbe": [[1700, 7, 2, 0.0, 19.0, 0.024], [1400, 6, 1, 19.0, 36.0, 0.036], [860, 4, 1, 36.0, 64.0, 0.068], [400, 4, 1, 64.0, 104.0, 0.13]],
		"portee": Vector2(84.0, 102.0), "fleurs": 280, "fleurs_loin": 42.0,
		"arbres": Vector2(48.0, 136.0), "touches": 1.0, "ombres": 96.0, "mousse": 6, "nuit": true,
	},
}
## Les feux et les lanternes s'allument dès la fin de l'après-midi.
const SOIR_DEBUT := 0.60
const SOIR_PLEIN := 0.68
const MATIN_DEBUT := 0.24
const MATIN_FIN := 0.31

var carte: Node
var lointain: Node3D
var prairie: Node3D
var filon: Node3D
var graines: MultiMeshInstance3D
var _habit: RefCounted
var _pinceau := ImageTexture.new()
var _tache_ciel := -1
var _nuages: Image
var _soleil := Vector3(0.4, 0.8, 0.2)
var _derive := 0.0
var _derive_montree := -1.0
var _nuages_la := 0.0
var _jeu: Node


func _init() -> void:
	_pinceau.set_image(Nuages.pinceau())


## Réglage de la qualité choisie (REGLAGES).
static func reglage(cle: String) -> Variant:
	return REGLAGES.get(VisualSettings.quality(), REGLAGES["moyenne"])[cle]


## Matériau peint : le shader du dossier, avec ses images communes.
func peinte(cle: String, fichier: String, parametres := {}) -> ShaderMaterial:
	return garde(cle, func() -> Material:
		var p := {"pinceau": _pinceau}
		p.merge(parametres, true)
		return matiere(_shader(fichier), p))


## Le shader du dossier ; en qualité basse, sa version allégée : les mêmes
## couleurs, moins de lectures de textures par point (#ifdef PE_SIMPLE).
static func _shader(fichier: String) -> Shader:
	var s: Shader = load(DOSSIER + fichier + ".gdshader")
	if VisualSettings.quality() != "basse" or not s.code.contains("PE_SIMPLE"):
		return s
	var simple := Shader.new()
	var i := s.code.find("#include")
	simple.code = s.code.insert(i, "#define PE_SIMPLE\n")
	return simple


# --- Matières --------------------------------------------------------------------

func matiere_relief() -> Material:
	return peinte("relief", "relief")


## Rien du terrain voxel ne se voit dans cette allure : ne plus le dessiner.
func terrain_cache() -> bool:
	return true


func matiere_eau() -> Material:
	return peinte("eau", "eau")


func matiere_arbre() -> Material:
	return peinte("arbre", "arbre")


func matiere_vegetaux() -> Material:
	return peinte("decor", "decor")


func matiere_ouvrage() -> Material:
	return peinte("ouvrage", "ouvrage")


func matiere_vitre() -> Material:
	return peinte("vitre", "vitre")


func matiere_habillage() -> Material:
	return peinte("levee", "roche", {"levee": 1.0})


# --- Formes ----------------------------------------------------------------------

func maillage_arbre(p_essence: int, variante: int, loin: bool) -> ArrayMesh:
	return garde("arbre_%d_%d_%s" % [p_essence, variante, loin], func() -> ArrayMesh:
		return Arbres.essence(p_essence, variante, Arbres.LOIN if loin else Arbres.PRES, reglage("touches")))


func maillage_arbre_horizon(p_essence: int, variante: int) -> ArrayMesh:
	return garde("horizon_%d_%d" % [p_essence, variante], func() -> ArrayMesh:
		return Arbres.essence(p_essence, variante, Arbres.HORIZON))


## Les arbres ne font pas d'ombre eux-mêmes : une silhouette légère, percée de
## quelques jours, la fait pour eux.
func maillage_arbre_ombre(p_essence: int, variante: int) -> ArrayMesh:
	return garde("ombre_%d_%d" % [p_essence, variante], func() -> ArrayMesh:
		return Arbres.essence(p_essence, variante, Arbres.OMBRE))


func maillage_buisson() -> ArrayMesh:
	return garde("buisson", Arbres.buisson)


## Teintes voisines : du vert d'eau au vert doré, jamais deux arbres pareils.
func teinte_arbre(_contree: int, hasard: int) -> Color:
	var t := float((hasard >> 8) & 0xFF) / 255.0
	return Color(lerpf(0.84, 1.14, t * t), lerpf(0.95, 1.03, t), lerpf(1.18, 0.80, t),
		lerpf(0.88, 1.10, float((hasard >> 16) & 0xFF) / 255.0))


func distance_arbre_loin() -> float:
	return (reglage("arbres") as Vector2).x


func distance_arbre_horizon() -> float:
	return (reglage("arbres") as Vector2).y


func distance_arbre_ombre() -> float:
	return reglage("ombres")


## Un pré plat ne fait d'ombre sur rien : seuls les carrés qui montent en font.
func ombre_du_relief(denivele: float) -> bool:
	return denivele > 2.6


func mousse_du_toit() -> int:
	return reglage("mousse")


func maillage_vegetal(sorte: int) -> ArrayMesh:
	match sorte:
		PropMeshes.Kind.WAYSTONE_DRESS, PropMeshes.Kind.MOTHER_DRESS:
			return garde("levee_%d" % sorte, func() -> ArrayMesh:
				return Roches.new(8 + sorte).pierre_levee(Color("b3aa9e")))
		PropMeshes.Kind.ROCK, PropMeshes.Kind.PEBBLES:
			return garde("galets_%d" % sorte, _galets.bind(sorte))
		PropMeshes.Kind.FERN:
			return garde("fougere", _fougere)
	return super.maillage_vegetal(sorte)


## Galets roulés par la mer : ronds, aplatis, groupés autour d'un plus gros.
func _galets(sorte: int) -> ArrayMesh:
	var r := Roches.new(60 + sorte)
	var teintes: Array[Color] = [Color("cdbfae"), Color("b3ada3"), Color("e0d0b8"), Color("bda88f"), Color("d3c8ba"), Color("a8a097")]
	var tas: Array = [[0.0, 0.0, 0.30], [0.34, 0.16, 0.16], [-0.10, 0.33, 0.12]] if sorte == PropMeshes.Kind.ROCK \
		else [[0.0, 0.0, 0.135], [0.19, 0.08, 0.095], [-0.13, 0.15, 0.080], [-0.05, -0.19, 0.105], [0.25, -0.13, 0.060], [-0.27, -0.03, 0.055], [0.10, 0.27, 0.045]]
	for i in tas.size():
		var g: float = tas[i][2]
		_galet(r, Vector3(tas[i][0], g * 0.20, tas[i][1]), Vector3(g, g * 0.52, g * (0.72 + 0.07 * (i % 4))), i * 1.9, teintes[(i + sorte) % teintes.size()], 1)
	return r.maillage()


static func _galet(r: Roches, o: Vector3, axes: Vector3, tour: float, c: Color, niveau: int) -> void:
	var ico: Array = PropMeshes._icosphere(niveau)
	var b := Basis(Vector3.UP, tour)
	var k := c.srgb_to_linear()
	k.a = 0.0
	for f: Variant in ico[1]:
		var t: Array[Vector3] = []
		for i in 3:
			t.append((ico[0][f[i]] as Vector3).normalized())
		if (t[2] - t[0]).cross(t[1] - t[0]).dot(t[0]) < 0.0:
			t = [t[0], t[2], t[1]]
		for d in t:
			r._s(o + b * (d * axes), (b * (d / axes)).normalized(), k, Vector2.ZERO)


## Fougère : palmes larges qui retombent.
func _fougere() -> ArrayMesh:
	var a := ArbreMesh.new(5)
	var c := Color("5f8f4a").srgb_to_linear()
	for k in 8:
		var t := TAU * (k + a.rng.randf() * 0.5) / 8.0
		var d := Vector3(cos(t), 0, sin(t))
		var cote := Vector3(-d.z, 0, d.x)
		var l := a.rng.randf_range(0.50, 0.78)
		var pts: Array[Vector3] = [Vector3.ZERO, d * l * 0.34 + Vector3(0, l * 0.62, 0), d * l * 0.74 + Vector3(0, l * 0.66, 0), d * l * 1.12 + Vector3(0, l * 0.28, 0)]
		var ls: Array[float] = [0.02, 0.10, 0.085, 0.0]
		for i in 3:
			var p0 := pts[i] - cote * ls[i]
			var p1 := pts[i] + cote * ls[i]
			var q0 := pts[i + 1] - cote * ls[i + 1]
			var q1 := pts[i + 1] + cote * ls[i + 1]
			for v: Vector3 in [p0, p1, q1, p0, q1, q0]:
				a._sommet(v, (Vector3.UP + d * 0.4).normalized(), Color(c.r, c.g, c.b, 1.0), Vector2(clampf(v.y, 0.0, 1.0), 0.0))
	return a.maillage()


## L'herbe et les fleurs viennent de la prairie (prairie.gd) ; ici, seulement
## quelques touches groupées : galets, fougères, champignons, roseaux.
func seme() -> bool:
	return true


func semer(x: int, z: int, col: Vector3i, pente: float, r: int) -> Array:
	var groupe := WorldFeatures.hash2(907, x >> 3, z >> 3) % 100
	var h := r % 1000
	var pose := func(sorte: int, echelle: float) -> Array:
		return [{"kind": sorte, "dx": float((r >> 10) & 0xFF) / 255.0 - 0.5, "dz": float((r >> 18) & 0xFF) / 255.0 - 0.5,
			"angle": float((r >> 6) & 0xFF) / 255.0 * TAU, "echelle": echelle * (0.75 + float((r >> 14) & 0xFF) / 255.0 * 0.6), "couleur": Color(1, 1, 1, 1)}]
	if col.z == Blocks.SAND:
		if groupe < 34 and h < 90:
			return pose.call(PropMeshes.Kind.PEBBLES if h < 72 else PropMeshes.Kind.ROCK, 1.0)
		return []
	if col.z != Blocks.GRASS or pente > 0.35:
		return []
	match col.y:
		Biomes.FOREST:
			if groupe < 45 and h < 150:
				return pose.call(PropMeshes.Kind.FERN, 1.1)
			if groupe > 90 and h < 60:
				return pose.call(PropMeshes.Kind.MUSHROOM, 1.0)
		Biomes.MARSH:
			if groupe < 50 and h < 220:
				return pose.call(PropMeshes.Kind.REED, 1.0)
	if groupe > 88 and h > 985:
		return pose.call(PropMeshes.Kind.ROCK, 1.3)
	return []


func pans_rondin() -> int:
	return 18


## Filet de fumée peint : peu de volutes, ourlées de lumière.
func fumee(at: Vector3) -> Node3D:
	var mi := AllureOutils.fumee(at, 3.8, 9)
	mi.material_override = peinte("fumee", "fumee")
	return mi


func couleur_ouvrage(genre: int, id: int) -> Color:
	match genre:
		OuvrageMesh.Genre.POUTRE:
			return Color("8d6446")
		OuvrageMesh.Genre.TOIT:
			return Color("a5876a")
		OuvrageMesh.Genre.METAL:
			return Color("5a4c48")
		OuvrageMesh.Genre.LUEUR:
			return Color("ffd07a")
		OuvrageMesh.Genre.FLAMME:
			return Color("ff9a3d")
		OuvrageMesh.Genre.VITRE:
			return Color("bfe0e6")
	if id == Blocks.PLANKS:
		return Color("d9bb88")
	if id == Blocks.CUT_STONE:
		return Color("c9bca4")
	return super.couleur_ouvrage(genre, id)


# --- Lumière ---------------------------------------------------------------------

func regler_environnement(env: Environment, soleil: DirectionalLight3D) -> void:
	# Assez fins pour garder l'ombre des jambes du Passeur.
	soleil.shadow_normal_bias = 1.8
	soleil.shadow_bias = 0.08
	soleil.shadow_blur = 1.6
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.ssao_enabled = false
	env.fog_enabled = false # chaque matière peint sa brume (pe_brume)
	env.glow_hdr_threshold = 0.96
	env.glow_intensity = 0.42
	env.glow_bloom = 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var ciel := Sky.new()
	ciel.sky_material = peinte("ciel", "ciel")
	ciel.radiance_size = Sky.RADIANCE_SIZE_32
	ciel.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = ciel
	_tache_ciel = WorkerThreadPool.add_task(func() -> void: _nuages = Nuages.nuages())


static func lineaire(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


## Réglages de l'heure `t` (0 à 1), entre les deux lignes voisines de HEURES.
static func heure_de(t: float) -> Array:
	t = fposmod(t, 1.0)
	var i := 0
	while i < HEURES.size() - 2 and t >= float(HEURES[i + 1][0]):
		i += 1
	var a: Array = HEURES[i]
	var b: Array = HEURES[i + 1]
	var k := smoothstep(0.0, 1.0, (t - float(a[0])) / (float(b[0]) - float(a[0])))
	var out := []
	for j in range(1, a.size()):
		if a[j] is String:
			out.append(lineaire(Color(a[j])).lerp(lineaire(Color(b[j])), k))
		else:
			out.append(lerpf(a[j], b[j], k))
	return out


static func _couleur(v: Vector3) -> Color:
	return Color(v.x, v.y, v.z).linear_to_srgb()


static func vers_soleil(t: float) -> Vector3:
	var d := DayCycle.sun_direction(t)
	d.z -= SOLEIL_NORD * smoothstep(-0.15, 0.9, d.x)
	return d.normalized()


func appliquer_heure(ciel: SkyController, env: Environment) -> void:
	var r := heure_de(ciel.time)
	var jour := ciel.sun.visible
	if ciel.dim > 0.0: # « Revoir l'aurore » : le ciel de minuit
		var n := heure_de(0.0)
		for i in r.size():
			r[i] = lerp(r[i], n[i], ciel.dim)
	var haut := DayCycle.sky_up()
	if jour:
		_soleil = vers_soleil(ciel.time)
		ciel.sun.basis = Basis.looking_at(-_soleil, haut)
		ciel.sun.light_color = _couleur(r[0])
		ciel.sun.light_energy = float(r[1]) * clampf(ciel.sun.light_energy / 0.25, 0.0, 1.0)
		ciel.sun.light_specular = 0.0
	else:
		_soleil = ciel.moon.basis.z
	if ciel.moon.visible:
		ciel.moon.light_color = Color("bcd2ff")
		ciel.moon.light_energy = (float(r[1]) if not jour else 0.0) * clampf(ciel.moon.light_energy / WS.MOON_ENERGY, 0.0, 1.0)
		ciel.moon.light_specular = 0.0
		ciel.moon.shadow_enabled = not ciel.sun.shadow_enabled
		ciel.moon.shadow_normal_bias = ciel.sun.shadow_normal_bias
		ciel.moon.shadow_blur = 2.2
		ciel.moon.directional_shadow_mode = ciel.sun.directional_shadow_mode
		ciel.moon.directional_shadow_max_distance = ciel.sun.directional_shadow_max_distance
	var pose := func(nom: String, v: Vector3, a: float) -> void:
		RenderingServer.global_shader_parameter_set(nom, Vector4(v.x, v.y, v.z, a))
	pose.call("peint_ombre", r[2], 1.0)
	pose.call("peint_rebond", r[3], 1.0)
	pose.call("peint_brume", r[4], maxf(r[5], env.fog_density if env.fog_density > WS.FOG_DENSITY * 1.2 else 0.0))
	pose.call("peint_halo", r[6], r[7])
	pose.call("peint_haut", r[8], 1.0)
	pose.call("peint_bas", r[9], 1.0)
	var c: ShaderMaterial = env.sky.sky_material
	c.set_shader_parameter("nuage_clair", _couleur(r[10]))
	c.set_shader_parameter("nuage_ombre", _couleur(r[11]))
	c.set_shader_parameter("nuage_chair", _couleur(r[12]))
	env.ambient_light_color = _couleur(r[2])
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = lerpf(1.10, 0.92, smoothstep(0.30, -0.05, DayCycle.sun_direction(ciel.time).y))


func force_vent() -> float:
	return 0.55


## Pas de traits d'arêtes : les formes se lisent par la lumière.
func post_traitement() -> Node3D:
	return null


# --- Scène -----------------------------------------------------------------------

func preparer_scene(jeu: Node) -> void:
	_jeu = jeu
	jeu.allure_data.process_priority = 100 # après les animations du Passeur
	jeu.waystone_beams.visible = false # le filon guide, plus de rayon
	carte = Carte.new()
	carte.name = "CartePeinte"
	carte.world = jeu.world
	carte.player = jeu.local_player
	jeu.add_child(carte)
	lointain = Lointain.new()
	lointain.name = "Lointain"
	lointain.shape = jeu.world.shape
	lointain.matiere = peinte("lointain", "lointain")
	jeu.add_child(lointain)
	prairie = Prairie.new()
	prairie.name = "Prairie"
	prairie.player = jeu.local_player
	prairie.niveaux = reglage("herbe")
	prairie.portee = reglage("portee")
	prairie.fleurs = reglage("fleurs")
	prairie.fleurs_loin = reglage("fleurs_loin")
	prairie.matiere = peinte("herbe", "herbe")
	prairie.matiere_fleurs = peinte("fleur", "fleur")
	jeu.add_child(prairie)
	filon = Filon.new()
	filon.name = "Filon"
	filon.shape = jeu.world.shape
	filon.matiere = peinte("roche", "roche")
	jeu.add_child(filon)
	var relief: ShaderMaterial = matiere_relief()
	relief.set_shader_parameter("filon_points", filon.trace)
	relief.set_shader_parameter("filon_nombre", filon.trace.size())
	for m: ShaderMaterial in [relief, matiere_eau(), matiere_ouvrage(), prairie.matiere, prairie.matiere_fleurs, filon.matiere, matiere_habillage()]:
		m.set_shader_parameter("carte", carte.texture)
	matiere_eau().set_shader_parameter("carte_large", carte.texture_large)
	graines = _graines()
	jeu.add_child(graines)
	jeu.add_child(_halos())
	if reglage("nuit"):
		var lucioles := Lucioles.new()
		lucioles.name = "Lucioles"
		lucioles.jeu = jeu
		lucioles.material_override = peinte("lucioles", "lucioles")
		lucioles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lucioles.extra_cull_margin = 3.0
		jeu.add_child(lucioles)
	var vol := AllureOutils.oiseaux(Vector3(776, 104, 1052), 9, 17.0, 0.9)
	jeu.add_child(vol)


func prete() -> bool:
	return carte != null and carte.prete() and lointain.pret() and _tache_ciel < 0


func chaque_image(delta: float) -> void:
	RenderingServer.global_shader_parameter_set("allure_soleil", Vector4(_soleil.x, _soleil.y, _soleil.z, 1.0))
	if _tache_ciel >= 0 and WorkerThreadPool.is_task_completed(_tache_ciel):
		WorkerThreadPool.wait_for_task_completion(_tache_ciel)
		_tache_ciel = -1
		peinte("ciel", "ciel").set_shader_parameter("nuages", ImageTexture.create_from_image(_nuages))
		_nuages = null
	var ciel := peinte("ciel", "ciel")
	if _tache_ciel < 0 and _nuages_la < 1.0:
		_nuages_la = minf(1.0, _nuages_la + maxf(delta, 0.05) * 0.8)
		ciel.set_shader_parameter("nuages_la", _nuages_la)
	_derive += delta * DERIVE_NUAGES
	if absf(_derive - _derive_montree) > 0.0004:
		_derive_montree = _derive
		ciel.set_shader_parameter("derive", _derive)
	_figures()
	_presences()
	_feux()


## Part allumée des feux et des lanternes à l'heure `t` : dès la fin de
## l'après-midi, jusqu'au petit matin.
static func soir(t: float) -> float:
	t = fposmod(t, 1.0)
	return maxf(smoothstep(SOIR_DEBUT, SOIR_PLEIN, t), 1.0 - smoothstep(MATIN_DEBUT, MATIN_FIN, t))


## Les lumières des blocs (BlockLights) réchauffent la halte avant la nuit : plus
## fortes tant que le soleil est là, plus rouges, posées un peu plus haut pour
## prendre l'herbe, le mur et les gens. Affichage seulement.
func _feux() -> void:
	if _jeu == null or not is_instance_valid(_jeu) or _jeu.block_lights == null:
		return
	var b: BlockLights = _jeu.block_lights
	var part := soir(_jeu.sky.time)
	var t := Time.get_ticks_msec() * 0.001
	for i in b._lights.size():
		if i >= b._sources.size():
			break
		var l := b._lights[i]
		var id: int = _jeu.world.edits.get_block(b._sources[i])
		if id != Blocks.CAMPFIRE and id != Blocks.LANTERN:
			continue
		var feu := id == Blocks.CAMPFIRE
		l.visible = part > 0.01
		l.light_color = Color("ff9038") if feu else Color("ffb45c")
		l.omni_range = 11.0 if feu else 8.0
		l.position = Vector3(b._sources[i]) + Vector3(0.5, 1.15 if feu else 0.6, 0.5)
		# Le feu respire : à peine, jamais un clignotement.
		var souffle := 1.0 + (0.07 * sin(t * 5.3 + i) + 0.05 * sin(t * 8.9 + i * 2.0) if feu else 0.0)
		l.light_energy = b._base_energy[i] * part * lerpf(1.35 if feu else 1.0, 1.30 if feu else 0.62, _jeu.sky.daylight) * souffle


## Aigrettes portées par le vent, autour de l'œil : à peine quelques points de
## lumière (tout se calcule dans le shader).
func _graines() -> MultiMeshInstance3D:
	var m := QuadMesh.new()
	m.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = 70
	for i in 70:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(fposmod(i * 0.7549, 1.0), fposmod(i * 0.5698, 1.0), fposmod(i * 0.3247, 1.0), 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = matiere(load(DOSSIER + "graine.gdshader"))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	return mi


## Lueur douce dans l'œil des pierres rallumées, surtout la nuit : on la voit
## de loin, sans rayon dans le ciel.
func _halos() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			st.set_uv(c)
			st.set_uv2(Vector2(i, 0))
			st.add_vertex(Vector3.ZERO)
	var mi := MeshInstance3D.new()
	mi.name = "Halos"
	mi.mesh = st.commit()
	mi.material_override = matiere(load(DOSSIER + "halo.gdshader"))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-WS.WORLD_SIZE, -100, -WS.WORLD_SIZE), Vector3(WS.WORLD_SIZE * 3, 400, WS.WORLD_SIZE * 3))
	return mi


## Qui se tient dans l'herbe : elle s'écarte autour.
func _presences() -> void:
	if _jeu == null or not is_instance_valid(_jeu) or prairie == null:
		return
	var l := PackedVector4Array()
	for id: int in _jeu.remote_players:
		var p: Vector3 = _jeu.remote_players[id].global_position
		l.append(Vector4(p.x, p.y, p.z, 0.75))
	var moi: Player = _jeu.local_player
	if moi.avatar.is_visible_in_tree():
		l.append(Vector4(moi.global_position.x, moi.global_position.y, moi.global_position.z, 0.75))
	for id: int in _jeu.animal_field.views:
		var p: Vector3 = _jeu.animal_field.views[id].global_position
		l.append(Vector4(p.x, p.y, p.z, 0.8))
	for p: Vector3i in _jeu.block_lights.get_sources():
		l.append(Vector4(p.x + 0.5, p.y, p.z + 0.5, 1.9)) # un feu : pas d'ombre au pied (relief.gdshader)
	var n := mini(l.size(), PRESENCES_MAX)
	l.resize(PRESENCES_MAX)
	for m: ShaderMaterial in [prairie.matiere, matiere_relief()]:
		m.set_shader_parameter("presences", l)
		m.set_shader_parameter("nombre_presences", n)
	graines.global_position = _jeu.local_player.camera.global_position
	prairie.ajuster(_jeu.local_player.camera.global_position)


## Le Passeur et les bêtes prennent la matière peinte et leurs formes rondes.
func _figures() -> void:
	if _jeu == null or not is_instance_valid(_jeu):
		return
	if _habit == null:
		_habit = Habit.new()
		_habit.matiere = peinte("figure", "figure")
		_habit.etoffe = peinte("etoffe", "etoffe")
	for id: int in _jeu.remote_players:
		var a: Passeur = _jeu.remote_players[id].avatar
		_habit.suivre(a, a._parts, true)
	_habit.suivre(_jeu.local_player.avatar, _jeu.local_player.avatar._parts, true)
	for id: int in _jeu.animal_field.views:
		var v: AnimalView = _jeu.animal_field.views[id]
		var pieces: Array = []
		for p: String in v._parts:
			pieces.append([v._parts[p], p])
		_habit.suivre(v, pieces, false, v.def)
	for cle: String in _jeu.animal_field._far:
		_habit.de_loin(_jeu.animal_field._far[cle])
