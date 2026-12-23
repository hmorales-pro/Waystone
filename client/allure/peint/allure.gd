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
const PRESENCES_MAX := 12

## La lumière des heures : heure, soleil (ou lune), force, lumière d'ombre,
## rebond du sol, brume, densité, halo du soleil, force du halo, haut du ciel,
## horizon, nuage clair, nuage à l'ombre.
const HEURES := [
	[0.000, "bcd2ff", 0.31, "465a8a", "414969", "3b5582", 0.0034, "8fa9cc", 0.35, "1a2f5c", "5578a2", "9db2d6", "42568a"],
	[0.200, "bcd2ff", 0.42, "6072a0", "505878", "46618f", 0.0036, "a7a8c6", 0.45, "223a6a", "7287ad", "a5b4d6", "4c5e90"],
	[0.245, "ffb888", 0.42, "9196c6", "8f7f8c", "b2b2d0", 0.0040, "ffc7a0", 0.90, "6c94cc", "f6d6c4", "ffe0cc", "9d99c4"],
	[0.315, "ffdfae", 0.94, "98a7d2", "b0a392", "aecde6", 0.0030, "ffe9c4", 0.80, "5fafe0", "e9f0e2", "fff8ea", "b3c0e2"],
	[0.500, "fff1d6", 0.94, "9dafd8", "b0ac98", "aed3ea", 0.0026, "fff3da", 0.40, "4ea3dd", "dcefef", "ffffff", "b9c9e8"],
	[0.620, "ffe3b2", 0.97, "9aa6d6", "b4a692", "b3cde6", 0.0028, "ffe6bc", 0.70, "58a4dc", "f0ecd8", "fff9ea", "b7bfe0"],
	[0.690, "ffcd8a", 1.02, "9498cc", "b89f8c", "bcc6e2", 0.0031, "ffd89c", 0.95, "68a4d9", "ffe8c8", "fff0d2", "b1abd6"],
	[0.755, "ff9d68", 0.50, "8a88c2", "9b8390", "a99fcb", 0.0038, "ffb48a", 1.00, "4f72b6", "f9c8ac", "ffd6b6", "8f86ba"],
	[0.800, "bcd2ff", 0.40, "6d7cab", "5c5f80", "5b719f", 0.0036, "c09db4", 0.60, "2a4176", "8a92b8", "b4b4d4", "545f92"],
	[0.860, "bcd2ff", 0.31, "465a8a", "414969", "3b5582", 0.0034, "8fa9cc", 0.35, "1a2f5c", "5578a2", "9db2d6", "42568a"],
	[1.000, "bcd2ff", 0.31, "465a8a", "414969", "3b5582", 0.0034, "8fa9cc", 0.35, "1a2f5c", "5578a2", "9db2d6", "42568a"],
]
## Le soleil se lève un peu au nord : la lumière du matin croise les plages.
const SOLEIL_NORD := 0.66
const DERIVE_NUAGES := 0.0016 # rad par seconde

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


## Matériau peint : le shader du dossier, avec ses images communes.
func peinte(cle: String, fichier: String, parametres := {}) -> ShaderMaterial:
	return garde(cle, func() -> Material:
		var p := {"pinceau": _pinceau}
		p.merge(parametres, true)
		return matiere(load(DOSSIER + fichier + ".gdshader"), p))


# --- Matières --------------------------------------------------------------------

func matiere_relief() -> Material:
	return peinte("relief", "relief")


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
		return Arbres.essence(p_essence, variante, loin))


## Teintes voisines : du vert d'eau au vert doré, jamais deux arbres pareils.
func teinte_arbre(_contree: int, hasard: int) -> Color:
	var t := float((hasard >> 8) & 0xFF) / 255.0
	return Color(lerpf(0.80, 1.34, t * t), lerpf(0.94, 1.06, t), lerpf(1.22, 0.62, t),
		lerpf(0.88, 1.10, float((hasard >> 16) & 0xFF) / 255.0))


func distance_arbre_loin() -> float:
	return 46.0


func maillage_vegetal(sorte: int) -> ArrayMesh:
	match sorte:
		PropMeshes.Kind.WAYSTONE_DRESS, PropMeshes.Kind.MOTHER_DRESS:
			return garde("levee_%d" % sorte, func() -> ArrayMesh:
				return Roches.new(8 + sorte).pierre_levee(Color("aaa4a8")))
		PropMeshes.Kind.ROCK, PropMeshes.Kind.PEBBLES:
			return garde("galets_%d" % sorte, _galets.bind(sorte))
		PropMeshes.Kind.FERN:
			return garde("fougere", _fougere)
	return super.maillage_vegetal(sorte)


## Quelques galets ronds, groupés autour d'un plus gros.
func _galets(sorte: int) -> ArrayMesh:
	var r := Roches.new(60 + sorte)
	if sorte == PropMeshes.Kind.ROCK:
		r.bloc(Vector3(0, 0.06, 0), Vector3(0.36, 0.24, 0.30), 9, 2, Color("a49fa6"))
		r.bloc(Vector3(0.36, 0.0, 0.18), Vector3(0.17, 0.11, 0.14), 7, 1, Color("b3a69c"))
	else:
		for k in 5:
			var t := k * 2.4
			var d := 0.10 + 0.09 * k
			var g := 0.13 - 0.016 * k
			r.bloc(Vector3(cos(t) * d, 0.0, sin(t) * d), Vector3(g, g * 0.55, g * 0.85), 6, 1,
				[Color("b7a99f"), Color("9d9aa6"), Color("c9b9a8"), Color("a79a9a"), Color("bfb4b0")][k])
	return r.maillage()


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
		if groupe < 26 and h < 60:
			return pose.call(PropMeshes.Kind.PEBBLES if h < 44 else PropMeshes.Kind.ROCK, 1.0)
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
			return Color("86604a")
		OuvrageMesh.Genre.TOIT:
			return Color("7c8f98")
		OuvrageMesh.Genre.METAL:
			return Color("51485a")
		OuvrageMesh.Genre.LUEUR:
			return Color("ffd07a")
		OuvrageMesh.Genre.FLAMME:
			return Color("ff9a3d")
		OuvrageMesh.Genre.VITRE:
			return Color("bfe0e6")
	if id == Blocks.PLANKS:
		return Color("d2ad7a")
	if id == Blocks.CUT_STONE:
		return Color("c2b7a4")
	return super.couleur_ouvrage(genre, id)


# --- Lumière ---------------------------------------------------------------------

func regler_environnement(env: Environment, soleil: DirectionalLight3D) -> void:
	soleil.shadow_normal_bias = 3.0
	soleil.shadow_bias = 0.16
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
	env.ambient_light_color = _couleur(r[2])
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = lerpf(1.12, 0.92, smoothstep(0.30, -0.05, DayCycle.sun_direction(ciel.time).y))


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
	graines = _graines()
	jeu.add_child(graines)
	jeu.add_child(_halos())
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


## Aigrettes portées par le vent, autour de l'œil : à peine quelques points de
## lumière (tout se calcule dans le shader).
func _graines() -> MultiMeshInstance3D:
	var m := QuadMesh.new()
	m.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = 70
	for i in 70:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(fposmod(i * 0.7549, 1.0), fposmod(i * 0.5698, 1.0), fposmod(i * 0.3247, 1.0))))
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
	for id: int in _jeu.animal_field.views:
		var p: Vector3 = _jeu.animal_field.views[id].global_position
		l.append(Vector4(p.x, p.y, p.z, 0.8))
	for p: Vector3i in _jeu.block_lights.get_sources():
		l.append(Vector4(p.x + 0.5, p.y, p.z + 0.5, 1.5))
	var n := mini(l.size(), PRESENCES_MAX)
	l.resize(PRESENCES_MAX)
	peinte("herbe", "herbe").set_shader_parameter("presences", l)
	peinte("herbe", "herbe").set_shader_parameter("nombre_presences", n)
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
		_habit.suivre(v, pieces, false)
