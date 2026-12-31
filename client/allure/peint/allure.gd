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
const Jeunes := preload("res://client/allure/peint/jeunes.gd")
const Prairie := preload("res://client/allure/peint/prairie.gd")
const Roches := preload("res://client/allure/peint/roches.gd")
const Filon := preload("res://client/allure/peint/filon.gd")
const Habit := preload("res://client/allure/peint/habit.gd")
const Lucioles := preload("res://client/allure/peint/lucioles.gd")
const Halte := preload("res://client/allure/peint/halte.gd")
const Greve := preload("res://client/allure/peint/greve.gd")
const Fonds := preload("res://client/allure/peint/fonds.gd")
const Bancs := preload("res://client/allure/peint/bancs.gd")
const PRESENCES_MAX := 12

## La lumière des heures : heure, soleil (ou lune), force, lumière d'ombre,
## rebond du sol, brume, densité, halo du soleil, force du halo, haut du ciel,
## horizon, nuage clair, nuage à l'ombre, chair du nuage (entre les deux).
## De la crème, de la pêche, du miel ; à l'ombre, un bleu tendre, jamais mauve.
const HEURES := [
	[0.000, "b4ccff", 0.25, "384c78", "3a3f58", "2a4068", 0.0040, "7e94b8", 0.35, "142850", "46688e", "8ea4c6", "384e78", "5a739c"],
	[0.200, "bcd2ff", 0.38, "566a94", "52546c", "40597f", 0.0038, "b0a8bc", 0.45, "243f6c", "788fae", "aeb8d0", "4f6490", "7d8eb2"],
	[0.245, "ffb983", 0.44, "97a7c6", "a08c80", "bcc3cf", 0.0040, "ffca9e", 0.90, "6ea2cc", "fbdec4", "ffe8d0", "a9b4cb", "ffcaa4"],
	[0.315, "ffd89c", 1.06, "8ea6c8", "bda384", "b0d2e2", 0.0021, "ffe6b8", 0.80, "4fa4d8", "eef0de", "fffaea", "c4d2de", "ffeed4"],
	[0.500, "ffeed0", 1.04, "95aed2", "bba888", "aad4e6", 0.0021, "fff3da", 0.40, "50a6da", "e2f0ea", "ffffff", "c2d1e2", "f8f1e2"],
	[0.620, "ffdaa0", 1.06, "91a5c6", "c2a37c", "b8d0da", 0.0023, "ffe5b6", 0.75, "5ca8d8", "f6ecd2", "fffaea", "c3cdd8", "ffe9ca"],
	[0.690, "ffc070", 1.00, "8a9bbe", "c69a70", "ccc9c4", 0.0026, "ffd593", 0.95, "70abd3", "ffe8c2", "fff2d4", "bcc3cf", "ffdbb0"],
	[0.755, "ff9c60", 0.52, "8f9ebe", "b28c78", "c3b0b2", 0.0038, "ffb580", 1.00, "587fb4", "fccda6", "ffdcb6", "9fa3bb", "ffbd92"],
	[0.800, "bcd2ff", 0.36, "6074a0", "5e5c76", "546a90", 0.0038, "d2a8a2", 0.60, "2c497a", "979fb6", "bcbccc", "586a92", "9a9ab6"],
	[0.860, "b4ccff", 0.25, "384c78", "3a3f58", "2a4068", 0.0040, "7e94b8", 0.35, "142850", "46688e", "8ea4c6", "384e78", "5a739c"],
	[1.000, "b4ccff", 0.25, "384c78", "3a3f58", "2a4068", 0.0040, "7e94b8", 0.35, "142850", "46688e", "8ea4c6", "384e78", "5a739c"],
]
## Le soleil se lève droit à l'est, à peine au nord : le matin, la forêt ne
## couche pas ses ombres sur la plage d'arrivée.
const SOLEIL_NORD := 0.16
## La relève du soleil et de la lune, tant qu'il est encore sous l'horizon (hauteurs :
## DayCycle.sun_elevation) : la lune, son halo et ses ombres s'effacent, la lumière du
## ciel passe d'un bord à l'autre sans qu'on y voie d'astre, puis le levant s'éclaire. Le
## soir, à l'envers.
const RELEVE_LUNE := -0.45
const RELEVE_SOLEIL := -0.075
## Énergie du soleil (SkyController) où il a remplacé la lune sur le sol.
const SOLEIL_SEUL := 0.25
## Les nuages passent avec le vent (ciel.gdshader) : leur vitesse sur les côtés (rad/s),
## ce que glisse une image du ciel avant qu'une autre la relève (rad), le temps qu'elles
## y mettent (rad), et le décalage de l'une à l'autre (rad).
const DERIVE_NUAGES := 0.0016
const NUAGES_GLISSE := 0.40
const NUAGES_RELEVE := 0.10
const NUAGES_AILLEURS := 2.4
const ARGILE := Color("ad8f80") # argile creusée ou posée : celle du potier, rose à côté de la terre
const TERRE := Color("937759") # terre creusée ou posée : claire et chaude, un trou n'est pas une tache noire
const CHARBON := Color("43464f") # la roche d'un charbon creusé ou posé, entre ses pierres
const HEURE_APERCU := 0.42 # « Mon Passeur » : une matinée
const OMBRE_PRES := 13.0 # blocs : les ombres fines du premier plan

const EAU_CLAIRE := Color("6fd2c6") # l'eau près de la surface, en plein jour
const TEINTE_EAU := Color("dcf6f6") # la brume d'eau fait presque tout : à peine un voile
const REGLAGES := WS.PEINT_PRESETS # par qualité : core/constants.gd
## Les feux et les lanternes s'allument dès la fin de l'après-midi.
const SOIR_DEBUT := 0.60
const SOIR_PLEIN := 0.68
const MATIN_DEBUT := 0.24
const MATIN_FIN := 0.31

var carte: Node
var lointain: Node3D
var prairie: Node3D
var halte: Node3D
var greve: Node3D
var fonds: Node3D
var bancs: MultiMeshInstance3D
var _dans_l_eau := false
var _ombre := Vector3(0.3, 0.4, 0.6) # la lumière d'ombre de l'heure
var _jour := Vector3.ONE # celle du soleil
var oiseaux: Node3D
var graines: MultiMeshInstance3D
var _habit: RefCounted
var _fichiers := {} # clé d'une matière peinte -> nom de son shader
var _pinceau := ImageTexture.new()
var _tache_pinceau := -1
var _peint: Array[Image] = []
var _tache_ciel := -1
var _nuages: Image
var _soleil := Vector3(0.4, 0.8, 0.2)
var _astre := 1.0 # ce qu'on voit de lui, de son halo et de ses reflets : 0 au milieu de la relève
var _derive := 0.0
var _derive_montree := -1.0
var _nuages_la := 0.0
var _jeu: Node


func _init() -> void:
	# Le bruit des pinceaux prend près d'une seconde : dans un thread, derrière le
	# voile de l'arrivée ; d'ici là, un gris uni.
	var gris := Image.create(4, 4, true, Image.FORMAT_RGBA8)
	gris.fill(Color(0.5, 0.5, 0.5, 0.5))
	_pinceau.set_image(gris)
	var out := _peint
	_tache_pinceau = WorkerThreadPool.add_task(func() -> void: out.append(Nuages.pinceau()), true)


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and _tache_pinceau >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache_pinceau)


## Le pinceau calculé remplace le gris, une fois.
func _prendre_pinceau() -> void:
	if _tache_pinceau >= 0 and WorkerThreadPool.is_task_completed(_tache_pinceau):
		WorkerThreadPool.wait_for_task_completion(_tache_pinceau)
		_tache_pinceau = -1
		_pinceau.set_image(_peint[0])
		_peint.clear()


## Réglage de la qualité choisie (REGLAGES).
static func reglage(cle: String) -> Variant:
	return VisualSettings.pick(REGLAGES, WS.PEINT_LIGHT, cle)


## Matériau peint : le shader du dossier, avec ses images communes.
func peinte(cle: String, fichier: String, parametres := {}) -> ShaderMaterial:
	_fichiers[cle] = fichier
	return garde(cle, func() -> Material:
		var p := {"pinceau": _pinceau}
		p.merge(parametres, true)
		return matiere(_shader(fichier), p))


## Le shader du dossier ; sans le réglage « detail », sa version allégée : les
## mêmes couleurs, moins de lectures de textures par point (#ifdef PE_SIMPLE).
static func _shader(fichier: String) -> Shader:
	var s: Shader = load(DOSSIER + fichier + ".gdshader")
	if reglage("detail") or not s.code.contains("PE_SIMPLE"):
		return s
	var simple := Shader.new()
	var i := s.code.find("#include")
	simple.code = s.code.insert(i, "#define PE_SIMPLE\n")
	return simple


## Les matières déjà faites prennent les shaders du réglage du moment (l'essai de
## l'image, qui l'allège sans rebâtir sa scène).
func revoir_matieres() -> void:
	for cle: String in _fichiers:
		(_garde[cle] as ShaderMaterial).shader = _shader(_fichiers[cle])


# --- Matières --------------------------------------------------------------------

func matiere_relief() -> Material:
	return peinte("relief", "relief", {"terre_remuee": TERRE, "argile_remuee": ARGILE})


func matiere_minerai() -> Material:
	return peinte("minerai", "charbon")


## L'argile creusée ou posée : une terre grise et chaude, pas le gris mauve du bloc,
## qui ferait une plaque de papier au milieu d'un pré.
func couleur_sol(id: int, dessus: bool) -> Color:
	match id:
		Blocks.CLAY:
			return ARGILE
		Blocks.DIRT:
			return TERRE
		Blocks.COAL_ORE:
			return CHARBON
	return super(id, dessus)


## Rien du terrain voxel ne se voit dans cette allure : ne plus le dessiner.
func terrain_cache() -> bool:
	return true


const TRAITS_VOL := 14 # eau.gdshader, vol_traits
var _vol_montre := false


func ombre_en_vol(points: PackedVector3Array, gros: PackedFloat32Array) -> void:
	if points.is_empty() and not _vol_montre:
		return
	_vol_montre = not points.is_empty()
	var eau: ShaderMaterial = matiere_eau()
	var n := mini(gros.size(), TRAITS_VOL)
	var traits := PackedVector4Array()
	var larges := gros.duplicate()
	var boite := Rect2()
	var biais := Vector2(_soleil.x, _soleil.z) / maxf(_soleil.y, 0.3)
	for i in n:
		var a := points[i * 2]
		var b := points[i * 2 + 1]
		var p := Vector2(a.x, a.z) - biais * (a.y - WS.SEA_LEVEL)
		var q := Vector2(b.x, b.z) - biais * (b.y - WS.SEA_LEVEL)
		traits.append(Vector4(p.x, p.y, q.x, q.y))
		boite = (Rect2(p, Vector2.ZERO) if i == 0 else boite.expand(p)).expand(q)
	traits.resize(TRAITS_VOL)
	larges.resize(TRAITS_VOL)
	boite = boite.grow(3.0)
	eau.set_shader_parameter("vol_boite", Vector4(boite.position.x, boite.position.y, boite.end.x, boite.end.y))
	eau.set_shader_parameter("vol_traits", traits)
	eau.set_shader_parameter("vol_gros", larges)
	eau.set_shader_parameter("nombre_vol", n)


func matiere_eau() -> Material:
	return peinte("eau", "eau")


func teinte_sous_l_eau() -> Color:
	return TEINTE_EAU


func matiere_arbre() -> Material:
	return peinte("arbre", "arbre")


## Un arbre qui tombe (ArbreChute).
func matiere_chute() -> Material:
	return peinte("arbre_chute", "arbre_chute")


func matiere_vegetaux() -> Material:
	return peinte("decor", "decor")


## Du même pinceau que les arbres : un arbre entamé reste un arbre.
func matiere_feuilles() -> Material:
	return matiere_arbre()


func matiere_ouvrage(mobile := false) -> Material:
	if not mobile:
		return peinte("ouvrage", "ouvrage")
	# Le même shader : rien de nouveau à préparer pour la carte graphique.
	_fichiers["ouvrage_mobile"] = "ouvrage"
	return garde("ouvrage_mobile", func() -> Material:
		var m: ShaderMaterial = matiere_ouvrage().duplicate()
		m.set_shader_parameter("mobile", true)
		return m)


func huis_a_bord(blocks: Dictionary, bois: OuvrageMesh) -> ArrayMesh:
	return Halte.huis_a_bord(blocks, bois)


func matiere_seuil() -> Material:
	return peinte("seuil", "seuil")


func matiere_vitre() -> Material:
	return peinte("vitre", "vitre")


func matiere_voile() -> Material:
	return peinte("voile", "voile")


func matiere_barque() -> Material:
	return peinte("barque", "barque")


func part_lampes(t: float) -> float:
	return soir(t)


func pierres_entieres() -> bool:
	return true


func matiere_habillage() -> Material:
	return peinte("levee", "roche", {"levee": 1.0})


func matiere_vue() -> ShaderMaterial:
	return peinte("main", "main")


# --- Filons ----------------------------------------------------------------------
# Les rochers veinés que pose VeinField. L'or endormi est terni ; la nuit, un
# reflet pâle le laisse lire de près.

func maillage_filon(aspect: int, miroir: bool, _eveille: bool) -> Mesh:
	return garde("filon_%d_%s" % [aspect, miroir], Filon.rocher.bind(aspect, miroir)) # l'éveil est dans la matière


func maillage_fleurs_filon(aspect: int, miroir: bool) -> Mesh:
	return garde("fleurs_filon_%d_%s" % [aspect, miroir], Filon.fleurs.bind(aspect, miroir))


func matiere_filon(eveille: bool) -> Material:
	return peinte("filon_%s" % eveille, "roche", {"eveille": 1.0 if eveille else 0.0})


func matiere_fleurs_filon() -> Material:
	return peinte("fleurs_filon", "fleur_filon")


func matiere_dragon() -> ShaderMaterial:
	return peinte("dragon", "dragon")


func matiere_geant() -> ShaderMaterial:
	return peinte("geant", "geant")


func matiere_tortue() -> ShaderMaterial:
	return peinte("tortue", "tortue")


func matiere_frange() -> ShaderMaterial:
	return peinte("frange", "frange")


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


## En pleine paroi, pas d'arbre droit : un arbuste tordu, accroché à la roche.
func maillage_buisson(loin := false) -> ArrayMesh:
	return garde("paroi_%s" % loin, Arbres.de_paroi.bind(loin))


func jeune_arbre(cle: int, forme: int) -> ArbreMesh:
	return Jeunes.fabriquer(cle, forme, reglage("touches"))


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


func finesse_au_loin() -> float:
	return reglage("finesse")


## Un pré plat ne fait d'ombre sur rien : seuls les carrés qui montent en font.
func ombre_du_relief(denivele: float) -> bool:
	return denivele > 2.6


func mousse_du_toit() -> int:
	return reglage("mousse")


func copeaux() -> int:
	return reglage("copeaux")


func maillage_vegetal(sorte: int) -> ArrayMesh:
	match sorte:
		PropMeshes.Kind.WAYSTONE_DRESS:
			return garde("maillage_levee", func() -> ArrayMesh: return Roches.new(8 + sorte).pierre_levee(Color("b3aa9e")))
		PropMeshes.Kind.MOTHER_DRESS:
			return garde("maillage_mere", func() -> ArrayMesh: return Roches.new(8 + sorte).pierre_mere(Color("a99d90")))
		PropMeshes.Kind.GRASS: # l'herbe vient de la prairie : ici, la laisse de mer
			return garde("algues", _algues)
		PropMeshes.Kind.FLOWER:
			return garde("coquillages", _coquillages)
		PropMeshes.Kind.ROCK, PropMeshes.Kind.PEBBLES:
			return garde("galets_%d" % sorte, _galets.bind(sorte))
		PropMeshes.Kind.FERN:
			return garde("fougere", _fougere)
		PropMeshes.Kind.LEAF_BLOB, PropMeshes.Kind.LEAF_BLOB_FAR:
			return garde("touffe_%d" % sorte, Arbres.touffe.bind(sorte == PropMeshes.Kind.LEAF_BLOB_FAR))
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


## Laisse de mer : une poignée de longs rubans de varech, ondulés, l'un sur
## l'autre, avec leurs flotteurs ronds. Assez grands pour se lire de quinze pas.
func _algues() -> ArrayMesh:
	var a := ArbreMesh.new(31)
	var g := a.rng
	var teintes: Array[Color] = [Color("7c5a2c"), Color("8f6e33"), Color("66602f"), Color("a0713a"), Color("5b4a29")]
	const PAS_RUBAN := 6
	for k in 8:
		var t := g.randf_range(-0.95, 0.95) + (PI if k % 2 == 0 else 0.0) # couchés dans le sens du flot
		var o := Vector3(g.randf_range(-0.16, 0.16), 0.02 + 0.012 * k, g.randf_range(-0.14, 0.14))
		var l := g.randf_range(0.55, 1.05)
		var large := g.randf_range(0.045, 0.075)
		var c := teintes[k % teintes.size()].srgb_to_linear()
		c.a = 0.0
		var vire := g.randf_range(-1.1, 1.1)
		var p := o
		var pd := Vector3(cos(t), 0, sin(t))
		var pw := large * 0.5
		for i in PAS_RUBAN:
			var u := float(i + 1) / PAS_RUBAN
			var d := Vector3(cos(t + vire * u + 0.35 * sin(u * 7.0 + k)), 0, sin(t + vire * u + 0.35 * sin(u * 7.0 + k)))
			var q := p + d * l / PAS_RUBAN
			q.y = maxf(o.y * (1.0 - u * 0.7) + 0.035 * absf(sin(u * 5.0 + k * 1.3)), 0.014)
			var w := large * sin(PI * lerpf(0.22, 0.97, u)) * (1.0 + 0.22 * sin(u * 19.0 + k))
			var c0 := Vector3(-pd.z, 0, pd.x) * pw
			var c1 := Vector3(-d.z, 0, d.x) * w
			var ton := 0.86 + 0.30 * u
			for v: Array in [[p - c0, -1.0], [q + c1, 1.0], [p + c0, 1.0], [p - c0, -1.0], [q - c1, -1.0], [q + c1, 1.0]]:
				a._sommet(v[0], (Vector3.UP + (Vector3(-d.z, 0, d.x) * float(v[1])) * 0.45).normalized(),
					Color(c.r * ton, c.g * ton, c.b * ton, 0.0), Vector2.ZERO)
			p = q
			pd = d
			pw = w
		if k % 2 == 1: # flotteur
			var r := g.randf_range(0.030, 0.045)
			var o1 := o + Vector3(cos(t + 0.4), 0, sin(t + 0.4)) * l * 0.42 + Vector3(0, r * 0.8, 0)
			for i in 4:
				var a0 := TAU * i / 4.0
				var a1 := TAU * (i + 1) / 4.0
				for haut: float in [1.0, -0.6]:
					var s: Array[Vector3] = [Vector3(0, haut, 0), Vector3(cos(a0), 0, sin(a0)), Vector3(cos(a1), 0, sin(a1))]
					if haut < 0.0:
						s = [s[0], s[2], s[1]]
					for v in s:
						a._sommet(o1 + v * r, v.normalized(), Color(c.r * 1.5, c.g * 1.4, c.b * 1.1, 0.0), Vector2.ZERO)
	return a.maillage()


## Coquillages : trois éventails nacrés et un petit galet.
func _coquillages() -> ArrayMesh:
	var a := ArbreMesh.new(47)
	var teintes: Array[Color] = [Color("f3e4d2"), Color("eec3ab"), Color("e6d3c6")]
	for k in 3:
		var o: Vector3 = [Vector3(0, 0.02, 0), Vector3(0.21, 0.02, 0.12), Vector3(-0.17, 0.02, 0.19)][k]
		var tour: float = [0.4, 2.3, 4.4][k]
		var r: float = [0.085, 0.060, 0.052][k]
		var b := Basis(Vector3.UP, tour) * Basis(Vector3.RIGHT, -0.35)
		var c := teintes[k].srgb_to_linear()
		c.a = 0.0
		for i in 6:
			var t0 := lerpf(-1.25, 1.25, i / 6.0)
			var t1 := lerpf(-1.25, 1.25, (i + 1) / 6.0)
			var ton := 0.90 if i % 2 == 0 else 1.05
			var p0 := Vector3(sin(t0), 0.10, cos(t0)) * r
			var p1 := Vector3(sin(t1), 0.10, cos(t1)) * r
			var m := (p0 + p1) * 0.5 * 0.62 + Vector3(0, r * 0.42, 0)
			var pied := Vector3(0, 0.0, -r * 0.30)
			for f: Array in [[pied, p0, m], [pied, m, p1], [m, p0, p1]]:
				for v: Vector3 in f:
					a._sommet(o + b * v, (b * (Vector3.UP * r + Vector3(v.x, 0, v.z))).normalized(), Color(c.r * ton, c.g * ton, c.b * ton, 0.0), Vector2.ZERO)
	return a.maillage()


## Fougère : palmes larges qui retombent.
func _fougere() -> ArrayMesh:
	var a := ArbreMesh.new(5)
	var pied := Color("5f8f45").srgb_to_linear()
	var bout := Color("9aba58").srgb_to_linear()
	for k in 11:
		var t := TAU * (k + a.rng.randf() * 0.6) / 11.0
		var d := Vector3(cos(t), 0, sin(t))
		var cote := Vector3(-d.z, 0, d.x)
		var l := a.rng.randf_range(0.42, 0.80)
		var haut := a.rng.randf_range(0.62, 0.95)
		# L'arc de la fronde : elle monte, puis se couche sans jamais piquer du nez.
		var arc := func(u: float) -> Vector3:
			return d * l * (0.18 * u + 0.86 * u * u) + Vector3(0, l * haut * (1.55 * u - 0.98 * u * u), 0) + cote * 0.05 * sin(u * 3.0 + k)
		for i in 6: # folioles par paires, de plus en plus courtes
			var u := 0.12 + 0.148 * i
			var o: Vector3 = arc.call(u)
			var o1: Vector3 = arc.call(minf(u + 0.17, 1.0))
			var large: float = [0.060, 0.092, 0.105, 0.090, 0.064, 0.034][i] * (0.75 + l * 0.5)
			var c := pied.lerp(bout, u)
			c.a = 1.0
			for s: float in [-1.0, 1.0]:
				var pointe := o.lerp(o1, 0.75) + cote * large * s - Vector3(0, large * 0.28, 0)
				for v: Vector3 in ([o, o1, pointe] if s > 0.0 else [o, pointe, o1]):
					a._sommet(v, (Vector3.UP * 1.3 + d * 0.4).normalized(), c, Vector2(clampf(v.y, 0.0, 1.0), 0.0)) # UV.y : pétales
		var b: Vector3 = arc.call(0.26)
		var c0 := Color(pied.r * 0.8, pied.g * 0.8, pied.b * 0.8, 1.0)
		for v: Vector3 in [-cote * 0.012, b, cote * 0.012]:
			a._sommet(v, (Vector3.UP + d * 0.4).normalized(), c0, Vector2(clampf(v.y, 0.0, 1.0), 0.0))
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
		# Ce que la marée a laissé, par endroits, juste au-dessus du sable mouillé :
		# peu de varech, mais grand ; des coquillages autour.
		if col.x == WS.SEA_LEVEL + 1 and groupe > 42 and h > 800:
			return pose.call(PropMeshes.Kind.GRASS if h < 885 else PropMeshes.Kind.FLOWER, 1.25 if h < 885 else 1.1)
		if col.x == WS.SEA_LEVEL + 2 and h > 978:
			return pose.call(PropMeshes.Kind.FLOWER, 0.9)
		return []
	if col.z == Blocks.MUD and pente < 0.6:
		# Roseaux en grandes touffes, une pierre moussue ici ou là.
		if groupe < 62 and h < 230:
			return pose.call(PropMeshes.Kind.REED, 1.25)
		return pose.call(PropMeshes.Kind.ROCK, 1.1) if groupe > 90 and h < 40 else []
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


func vitre_au_dehors() -> float:
	return 0.33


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
	# Une maison ou un arbre seul garde son ombre au loin : sans elle, il flotte.
	soleil.directional_shadow_max_distance = reglage("portee_ombres")
	soleil.directional_shadow_split_1 = OMBRE_PRES / float(reglage("portee_ombres"))
	soleil.directional_shadow_fade_start = 0.88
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
	if _tache_ciel < 0 and _nuages_la <= 0.0: # les mêmes pour toutes les parties : peints une fois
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


## Les couleurs de l'heure `r` (heure_de), lues par toutes les matières.
static func _poser(r: Array, brume_min: float) -> void:
	var pose := func(nom: String, v: Vector3, a: float) -> void:
		RenderingServer.global_shader_parameter_set(nom, Vector4(v.x, v.y, v.z, a))
	pose.call("peint_ombre", r[2], 1.0)
	pose.call("peint_rebond", r[3], 1.0)
	pose.call("peint_brume", r[4], maxf(r[5], brume_min))
	pose.call("peint_halo", r[6], r[7])
	pose.call("peint_haut", r[8], 1.0)
	pose.call("peint_bas", r[9], 1.0)


## La lumière d'une matinée dans le pays : les couleurs que l'on choisit au menu sont
## celles que l'on portera.
func regler_apercu(env: Environment, soleil: DirectionalLight3D) -> void:
	var r := heure_de(HEURE_APERCU)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.ambient_light_color = _couleur(r[2])
	env.ambient_light_energy = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.10
	soleil.light_color = _couleur(r[0])
	soleil.light_energy = r[1]
	soleil.light_specular = 0.0
	_poser(r, 0.0)


func habiller_apercu(passeur: Passeur) -> void:
	_prendre_pinceau()
	_tailleur().suivre(passeur, passeur._parts, true)


func appliquer_heure(ciel: SkyController, env: Environment) -> void:
	var r := heure_de(ciel.time)
	var jour := ciel.sun.visible
	if ciel.dim > 0.0: # « Revoir l'aurore » : le ciel de minuit
		var n := heure_de(0.0)
		for i in r.size():
			r[i] = lerp(r[i], n[i], ciel.dim)
	var haut := DayCycle.sky_up()
	var part := clampf(ciel.sun.light_energy / SOLEIL_SEUL, 0.0, 1.0) if jour else 0.0
	var vers := vers_soleil(ciel.time)
	if jour:
		ciel.sun.basis = Basis.looking_at(-vers, haut)
		ciel.sun.light_color = _couleur(r[0])
		ciel.sun.light_energy = float(r[1]) * part
		ciel.sun.light_specular = 0.0
	var releve := clampf(inverse_lerp(RELEVE_LUNE, RELEVE_SOLEIL, DayCycle.sun_elevation(ciel.time)), 0.0, 1.0) * (1.0 - ciel.dim)
	_soleil = ciel.moon.basis.z.slerp(vers, smoothstep(0.35, 0.65, releve))
	_astre = smoothstep(0.15, 0.50, absf(releve - 0.5))
	r[7] *= _astre
	if ciel.moon.visible:
		ciel.moon.light_color = Color("bcd2ff")
		ciel.moon.light_energy = float(r[1]) * (1.0 - part) * clampf(ciel.moon.light_energy / WS.MOON_ENERGY, 0.0, 1.0)
		ciel.moon.light_specular = 0.0
		ciel.moon.shadow_opacity = 1.0 - smoothstep(0.0, 0.5, releve)
		ciel.moon.shadow_enabled = ciel.moon.shadow_opacity > 0.0
		ciel.moon.shadow_normal_bias = ciel.sun.shadow_normal_bias
		ciel.moon.shadow_blur = 2.2
		ciel.moon.directional_shadow_mode = ciel.sun.directional_shadow_mode
		ciel.moon.directional_shadow_max_distance = ciel.sun.directional_shadow_max_distance
		ciel.moon.directional_shadow_split_1 = ciel.sun.directional_shadow_split_1
		ciel.moon.directional_shadow_fade_start = ciel.sun.directional_shadow_fade_start
	_ombre = r[2]
	_jour = (r[0] as Vector3) * float(r[1])
	_poser(r, env.fog_density if env.fog_density > WS.FOG_DENSITY * 1.2 else 0.0)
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
	carte = Carte.new()
	carte.name = "CartePeinte"
	carte.world = jeu.world
	carte.player = jeu.local_player
	carte.rochers = jeu.vein_field
	jeu.add_child(carte)
	lointain = Lointain.new()
	lointain.name = "Lointain"
	lointain.shape = jeu.world.shape
	lointain.matiere = peinte("lointain", "lointain")
	lointain.finesse = finesse_au_loin()
	jeu.add_child(lointain)
	prairie = Prairie.new()
	prairie.name = "Prairie"
	prairie.player = jeu.local_player
	prairie.niveaux = reglage("herbe")
	prairie.portee = reglage("portee")
	prairie.fleurs = reglage("fleurs")
	prairie.fleurs_loin = reglage("fleurs_loin")
	prairie.grandes = reglage("grandes")
	prairie.matiere = peinte("herbe", "herbe")
	prairie.matiere_fleurs = peinte("fleur", "fleur")
	prairie.matiere_grandes = peinte("grande_fleur", "fleur", {"grande": 1.0})
	jeu.add_child(prairie)
	greve = Greve.new()
	greve.name = "Greve"
	greve.world = jeu.world
	greve.player = jeu.local_player
	greve.rochers = jeu.vein_field
	greve.matiere = peinte("greve", "roche", {"mousse": 0.0})
	greve.matiere_etoffe = peinte("etoffe", "etoffe")
	greve.matiere_contact = _contact()
	jeu.add_child(greve)
	bancs = Bancs.new()
	bancs.name = "Bancs"
	bancs.jeu = jeu
	bancs.portee = reglage("bancs")
	bancs.part = reglage("poissons")
	bancs.matiere = peinte("poisson", "poisson")
	jeu.add_child(bancs)
	fonds = Fonds.new()
	fonds.name = "Fonds"
	fonds.carte = carte
	fonds.herbier = reglage("herbier")
	fonds.laminaires = reglage("laminaires")
	fonds.massifs = reglage("massifs")
	fonds.portee = reglage("fonds")
	fonds.grains = reglage("grains")
	fonds.rayons = reglage("rayons")
	fonds.matiere_herbe = peinte("herbier", "fond")
	fonds.matiere_grande = peinte("laminaire", "fond", {"grande": 1.0})
	fonds.matiere_massif = peinte("massif", "massif")
	fonds.matiere_second = peinte("second_massif", "massif")
	fonds.matiere_galets = peinte("galets_fond", "massif", {"partout": 1.0})
	fonds.matiere_nenuphar = peinte("nenuphar", "massif", {"partout": 1.0, "flotte": 1.0})
	fonds.matiere_grain = peinte("grain_eau", "grain_eau")
	fonds.matiere_rayon = peinte("rayon", "rayon")
	fonds.matiere_nenuphar.set_shader_parameter("berce", WS.SWIMMER_BOB)
	jeu.add_child(fonds)
	fonds.tree_exiting.connect(quitter_l_eau) # la partie se ferme : l'allure, elle, reste
	bancs.fonds = fonds
	bancs.suivent.assign([fonds.matiere_herbe, fonds.matiere_grande])
	halte = Halte.new()
	halte.name = "Halte"
	halte.allure = self
	halte.world = jeu.world
	halte.player = jeu.local_player
	halte.part = reglage("halte")
	halte.matiere_roche = peinte("roche", "roche")
	halte.matiere_etoffe = peinte("etoffe", "etoffe")
	halte.matiere_vegetal = matiere_vegetaux()
	halte.matiere_fleur = prairie.matiere_grandes
	halte.matiere_contact = _contact()
	halte.matiere_seuil = matiere_seuil()
	halte.fougere = garde("fougere", _fougere)
	halte.fleur = Prairie.grande_fleur()
	halte.sols.assign([matiere_relief(), prairie.matiere])
	jeu.add_child(halte)
	var relief: ShaderMaterial = matiere_relief()
	for m: ShaderMaterial in [relief, matiere_eau(), matiere_ouvrage(), matiere_ouvrage(true), prairie.matiere, prairie.matiere_fleurs, prairie.matiere_grandes, peinte("roche", "roche"), matiere_filon(false), matiere_filon(true), greve.matiere, matiere_habillage(), matiere_arbre(), matiere_chute(), matiere_geant(),
			bancs.matiere, fonds.matiere_herbe, fonds.matiere_grande, fonds.matiere_massif, fonds.matiere_second, fonds.matiere_galets, fonds.matiere_nenuphar]:
		m.set_shader_parameter("carte", carte.texture)
	matiere_eau().set_shader_parameter("carte_large", carte.texture_large)
	relief.set_shader_parameter("herbier_loin", reglage("fonds"))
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
	oiseaux = AllureOutils.oiseaux(Vector3.ZERO, 9, 17.0, 0.9)
	jeu.add_child(oiseaux)


func prete() -> bool:
	return _tache_pinceau < 0 and carte != null and carte.prete() and lointain.pret() and _tache_ciel < 0 and halte.prete() and greve.prete() \
		and (_habit == null or _habit.pret())


func presser(oui: bool) -> void:
	if lointain != null and is_instance_valid(lointain):
		lointain.taches_max = Lointain.TACHES_PRESSEES if oui else Lointain.TACHES


func chaque_image(delta: float) -> void:
	_prendre_pinceau()
	RenderingServer.global_shader_parameter_set("allure_soleil", Vector4(_soleil.x, _soleil.y, _soleil.z, _astre))
	if _tache_ciel >= 0 and WorkerThreadPool.is_task_completed(_tache_ciel):
		_prendre_nuages()
	var ciel := peinte("ciel", "ciel")
	if _tache_ciel < 0 and _nuages_la < 1.0:
		_nuages_la = minf(1.0, _nuages_la + maxf(delta, 0.05) * 0.8)
		ciel.set_shader_parameter("nuages_la", _nuages_la)
	_derive += delta * DERIVE_NUAGES
	if absf(_derive - _derive_montree) > 0.0004:
		_derive_montree = _derive
		var n := nuages_a(_derive)
		ciel.set_shader_parameter("vent_az", vent.angle())
		ciel.set_shader_parameter("nappes", n[0])
		ciel.set_shader_parameter("releve", n[1])
	_sous_l_eau()
	_figures()
	_presences()
	_flotteurs()
	_vol()
	_feux()


## L'œil passe la surface : la mer se dessine par-dessous (eau_dessous.gdshader), tout
## prend la brume de l'eau, et ce qui ne vit qu'à l'air ne se dessine plus.
func _sous_l_eau() -> void:
	if _jeu == null or not is_instance_valid(_jeu) or fonds == null:
		return
	var filme: Camera3D = _jeu.get_viewport().get_camera_3d()
	if filme == null:
		return
	var oeil := filme.global_position
	var dedans := UnderwaterTint.is_under(_jeu.world, oeil)
	if dedans != _dans_l_eau:
		_passer_la_surface(dedans)
		prairie.visible = not dedans
		graines.visible = not dedans
	var c := lineaire(EAU_CLAIRE)
	var lum: Vector3 = _ombre * 0.95 + _jour * 0.54 * (1.0 - DayCycle.night_factor(_jeu.sky.time))
	RenderingServer.global_shader_parameter_set("peint_eau", Vector4(c.x * lum.x, c.y * lum.y, c.z * lum.z, maxf(WS.SEA_LEVEL - oeil.y, 0.01) if dedans else 0.0))
	fonds.ajuster(oeil, dedans)


## Les nuages peints dans un fil, attendus s'il le faut.
func _prendre_nuages() -> void:
	if _tache_ciel < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_tache_ciel)
	_tache_ciel = -1
	peinte("ciel", "ciel").set_shader_parameter("nuages", ImageTexture.create_from_image(_nuages))
	_nuages = null


func _passer_la_surface(dedans: bool) -> void:
	_dans_l_eau = dedans
	(matiere_eau() as ShaderMaterial).shader = _shader("eau_dessous" if dedans else "eau")


## La partie se ferme, l'œil peut-être sous l'eau : le menu et la partie d'après retrouvent
## l'air. Matières et réglages du pays servent d'une partie à l'autre.
func quitter_l_eau() -> void:
	_prendre_nuages() # un calcul laissé en file, et le programme ne se fermerait plus
	if _habit != null:
		_habit.finir()
	if _dans_l_eau:
		_passer_la_surface(false)
	RenderingServer.global_shader_parameter_set("peint_eau", Vector4.ZERO)


## Tout ce qui vit sous l'eau, pour le voile de l'arrivée.
func a_prechauffer() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if fonds == null:
		return out
	var dessous := MeshInstance3D.new()
	dessous.mesh = QuadMesh.new()
	dessous.material_override = matiere(_shader("eau_dessous"), {"pinceau": _pinceau})
	out.append(dessous)
	for p: Array in [[fonds._semis_grandes, fonds.matiere_grande], [fonds._semis_massifs[0], fonds.matiere_massif], [bancs.multimesh, bancs.matiere]] \
			+ fonds._nuages.map(func(n: MultiMeshInstance3D) -> Array: return [n.multimesh, n.material_override]):
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = p[0]
		mi.material_override = p[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(mi)
	return out


## Où en sont les nuages après avoir dérivé de `d` rad : glissement et place de l'image
## du ciel qu'on voit, puis de celle qui la relève (Vector4), et la part de celle-ci. Au
## moment où elle prend la suite, rien ne saute (testé).
static func nuages_a(d: float) -> Array:
	var k := floorf(d / NUAGES_GLISSE + 0.5)
	var glisse := d - k * NUAGES_GLISSE
	return [Vector4(glisse, fposmod(k * NUAGES_AILLEURS, TAU), glisse - NUAGES_GLISSE, fposmod((k + 1.0) * NUAGES_AILLEURS, TAU)),
		smoothstep(NUAGES_GLISSE * 0.5 - NUAGES_RELEVE, NUAGES_GLISSE * 0.5, glisse)]


## Part allumée des feux et des lanternes à l'heure `t` : dès la fin de
## l'après-midi, jusqu'au petit matin.
static func soir(t: float) -> float:
	t = fposmod(t, 1.0)
	return maxf(smoothstep(SOIR_DEBUT, SOIR_PLEIN, t), 1.0 - smoothstep(MATIN_DEBUT, MATIN_FIN, t))


## Les lumières des blocs (BlockLights) réchauffent la halte avant la nuit : plus
## fortes tant que le soleil est là, plus rouges, posées un peu plus haut pour
## prendre l'herbe, le mur et les gens. Affichage seulement.
func _feux() -> void:
	if _parti() or _jeu.block_lights == null:
		return
	var b: BlockLights = _jeu.block_lights
	var part := soir(_jeu.sky.time)
	var t := Time.get_ticks_msec() * 0.001
	var sources := b.lit_sources()
	for i in sources.size():
		var l := b._lights[i]
		var id := sources[i].id
		var feu := id == Blocks.CAMPFIRE
		if i < b._halos.size():
			b._halos[i].position.y = {Blocks.CAMPFIRE: -0.35, Blocks.LANTERN: -0.2}.get(id, 0.0) # la lueur, elle, reste sur la flamme
		if id != Blocks.CAMPFIRE and id != Blocks.LANTERN:
			continue
		l.visible = part > 0.01
		l.light_color = Color("ff9038") if feu else Color("ffb45c")
		l.omni_range = (15.0 if feu else 9.0) * sources[i].part
		l.position = sources[i].place(Vector3(0.5, 1.15 if feu else 0.6, 0.5))
		# Le feu respire : à peine, jamais un clignotement.
		var souffle := 1.0 + (0.07 * sin(t * 5.3 + i) + 0.05 * sin(t * 8.9 + i * 2.0) if feu else 0.0)
		l.light_energy = b._base_energy[i] * part * lerpf(2.05 if feu else 1.25, 1.30 if feu else 0.62, _jeu.sky.daylight) * souffle
	# Dehors, sous les fenêtres éclairées : un peu de leur lumière tombe au sol.
	for l: OmniLight3D in halte.lueurs:
		l.visible = part > 0.01 and l.get_meta("place", false)
		l.light_energy = part * lerpf(0.85, 0.30, _jeu.sky.daylight)


func _contact() -> Material:
	return garde("contact", func() -> Material: return matiere(load(DOSSIER + "contact.gdshader")))


## Vrai si la partie se ferme, ou n'est pas encore là : l'hôte parti, le joueur s'en va avant elle.
func _parti() -> bool:
	return _jeu == null or not is_instance_valid(_jeu) or not is_instance_valid(_jeu.local_player)


## Un vol d'oiseaux par grande région, toujours au même endroit d'un même monde ;
## le plus proche du joueur se montre, haut au-dessus de la terre.
const VOL_CARRE := 192.0
func _vol() -> void:
	if _parti() or oiseaux == null:
		return
	var p: Vector3 = _jeu.local_player.global_position
	var c := Vector2i(floori(p.x / VOL_CARRE), floori(p.z / VOL_CARRE))
	if oiseaux.get_meta("carre", Vector2i(1 << 30, 0)) == c:
		return
	oiseaux.set_meta("carre", c)
	var shape: WorldShape = _jeu.world.shape
	var h := WorldFeatures.hash2(WorldShape.derive_seed(shape.world_seed, WS.BIRDS_SALT), c.x, c.y)
	var at := (Vector2(c) + Vector2(0.25 + 0.5 * float(h & 0xFF) / 255.0, 0.25 + 0.5 * float((h >> 8) & 0xFF) / 255.0)) * VOL_CARRE
	oiseaux.position = Vector3(at.x, maxf(shape.surface_height(floori(at.x), floori(at.y)), WS.SEA_LEVEL) + 26.0, at.y)


## Radeaux et rames : l'eau s'ourle d'écume autour d'eux (eau.gdshader), le
## sable garde leur ombre (relief.gdshader).
func _flotteurs() -> void:
	if _parti():
		return
	var r := PackedVector4Array()
	var tailles := PackedVector4Array()
	var vitesses := PackedVector2Array()
	var coins := PackedVector4Array()
	var assis := PackedVector4Array() # ce que la houle leur fait : monté au milieu, pentes en x et en z
	var rangs := PackedInt32Array()
	var ici: Vector3 = _jeu.local_player.global_position
	var proches: Array = _jeu.rafts.values().filter(func(n: Node3D) -> bool: return n.global_position.distance_to(ici) < 90.0)
	proches.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(ici) < b.global_position.distance_squared_to(ici))
	for n: Node3D in proches.slice(0, 4):
		var cap := n.global_rotation.y
		var p := n.global_position
		var avant: Vector3 = n.get_meta("avant", p)
		var dt := maxf(_jeu.get_process_delta_time(), 0.001)
		var vers: Vector2 = (n.get_meta("vers", Vector2.ZERO) as Vector2).lerp((Vector2(p.x - avant.x, p.z - avant.z) / dt).limit_length(8.0), 0.08)
		if vers.length() <= 0.01:
			vers = Vector2.ZERO
		n.set_meta("avant", p)
		n.set_meta("vers", vers)
		vitesses.append(vers)
		var pont := (n as Raft).shape.deck
		var milieu := n.global_transform * Vector3(pont.get_center().x, 0.0, pont.get_center().y)
		r.append(Vector4(milieu.x, milieu.z, cos(cap), sin(cap)))
		tailles.append(Vector4(pont.size.x * 0.5, pont.size.y * 0.5, vers.length(), 1.0))
		var coin := RaftShape.point(Vector2i(WS.RAFT_GRID_MIN.x, WS.RAFT_GRID_MIN.z) * RaftShape.STEPS) - pont.get_center()
		coins.append(Vector4(coin.x, coin.y, 0.0, 0.0))
		var s := (n as Raft).sway
		assis.append(Vector4((s * Vector3(pont.get_center().x, 0.0, pont.get_center().y)).y, s.basis.x.y, s.basis.z.y, 0.0))
		rangs.append_array((n as Raft).shape.deck_rows)
	var perches := PackedVector4Array()
	var mer := WS.SEA_LEVEL + 0.0
	var gens: Array = [_jeu.local_player.avatar]
	for id: int in _jeu.remote_players:
		gens.append(_jeu.remote_players[id].avatar)
	for a: Passeur in gens:
		var rame := a.get_oar()
		if perches.size() >= 4 or rame == null or not rame.is_visible_in_tree():
			continue
		var haut := rame.global_position
		var bas := rame.global_transform * Vector3(0, -PasseurMesh.OAR_OUTBOARD, 0)
		if bas.y < mer and haut.y > mer:
			var q := haut.lerp(bas, (haut.y - mer) / (haut.y - bas.y))
			perches.append(Vector4(q.x, q.z, 0.10, 0.0))
	var n_r := r.size()
	var n_p := perches.size()
	var eau: ShaderMaterial = matiere_eau()
	if not _jeu.swell_sea.is_empty():
		assis.resize(4)
		eau.set_shader_parameter("houle", _jeu.swell_sea)
		fonds.matiere_nenuphar.set_shader_parameter("houle", _jeu.swell_sea)
		for tortue: ShaderMaterial in [matiere_tortue(), matiere_frange()]:
			tortue.set_shader_parameter("houle", _jeu.swell_sea)
		eau.set_shader_parameter("radeaux_houle", assis)
	var sol: ShaderMaterial = matiere_relief()
	var montre := [r, tailles, vitesses, coins, rangs, perches] # un radeau amarré ne redit rien
	if montre == eau.get_meta("flotteurs", [r.slice(0, 0), r.slice(0, 0), PackedVector2Array(), r.slice(0, 0), PackedInt32Array(), r.slice(0, 0)]):
		return
	eau.set_meta("flotteurs", montre.map(func(a: Variant) -> Variant: return a.duplicate()))
	r.resize(4)
	tailles.resize(4)
	vitesses.resize(4)
	coins.resize(4)
	rangs.resize(4 * (WS.RAFT_GRID_MAX.z - WS.RAFT_GRID_MIN.z + 1))
	perches.resize(4)
	for m: ShaderMaterial in [eau, sol]: # tiré au bord, il pose aussi son ombre sur le sable
		m.set_shader_parameter("radeaux", r)
		m.set_shader_parameter("radeaux_taille", tailles)
		m.set_shader_parameter("radeaux_vitesse", vitesses)
		m.set_shader_parameter("radeaux_coin", coins)
		m.set_shader_parameter("radeaux_rangs", rangs)
		m.set_shader_parameter("nombre_radeaux", n_r)
	eau.set_shader_parameter("perches", perches)
	eau.set_shader_parameter("nombre_perches", n_p)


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
## de loin, sans rayon dans le ciel ; à leur pied, elle s'efface.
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
	mi.material_override = matiere(load(DOSSIER + "halo.gdshader"), {"avance": WS.HALO_FORWARD_STONE, "pres": WS.HALO_NEAR_STONE})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-WS.WORLD_SIZE, -100, -WS.WORLD_SIZE), Vector3(WS.WORLD_SIZE * 3, 400, WS.WORLD_SIZE * 3))
	return mi


## Qui se tient dans l'herbe : elle s'écarte autour.
func _presences() -> void:
	if _parti() or prairie == null:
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


func _habiller_bete(v: AnimalView) -> void:
	var pieces: Array = []
	for p: String in v._parts:
		pieces.append([v._parts[p], p])
	_habit.suivre(v, pieces, false, v.def)


func _tailleur() -> RefCounted:
	if _habit == null:
		_habit = Habit.new()
		_habit.matiere = peinte("figure", "figure")
		_habit.etoffe = peinte("etoffe", "etoffe")
	return _habit


## Le Passeur et les bêtes prennent la matière peinte et leurs formes rondes.
func _figures() -> void:
	if _parti():
		return
	_tailleur()
	for id: int in _jeu.remote_players:
		var a: Passeur = _jeu.remote_players[id].avatar
		_habit.suivre(a, a._parts, true)
	_habit.suivre(_jeu.local_player.avatar, _jeu.local_player.avatar._parts, true)
	for n in exemplaires:
		if n is Passeur:
			_habit.suivre(n, n._parts, true)
		else:
			_habiller_bete(n)
	for id: int in _jeu.animal_field.views:
		_habiller_bete(_jeu.animal_field.views[id])
	for cle: String in _jeu.animal_field._far:
		_habit.de_loin(_jeu.animal_field._far[cle])
