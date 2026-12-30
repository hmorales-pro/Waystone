class_name Allure
extends RefCounted
## L'allure du jeu : TOUT ce qui se voit et rien de ce qui se joue. Cette classe
## est l'allure de base (l'aspect actuel, sur le relief sans cubes). Une autre
## allure vit dans client/allure/<nom>/allure.gd, commence par
## `extends Allure`, ne redéfinit que ce qu'elle change et se choisit au
## lancement : godot --path . -- --allure=<nom>
##
## Un nouveau dossier d'allure ne demande pas d'import : le script est chargé
## par son chemin, sans class_name.
##
## Les matériaux et maillages sont demandés une fois puis gardés : les fonctions
## matiere_…() et maillage_…() doivent rendre toujours le même objet (voir garde).
## Ce qui porte « (thread) » est appelé hors du thread principal : fonctions
## pures, sans nœud ni état modifiable.


## Nom donné à --allure=.
var nom := WS.ALLURE_BASE
## Vent du moment : vers où il souffle (x, z), long de sa force (Wind.at) ; tenu à jour
## chaque image par AllureDonnees.
var vent := Vector2(0.8, 0.6) * Wind.MEAN_FORCE
## Figures d'essai de Prechauffe (Passeur, bête), à habiller comme les vraies.
var exemplaires: Array[Node3D] = []
var _garde := {}


## Rend l'objet rangé sous `cle`, en le fabriquant au premier appel.
func garde(cle: String, fabrique: Callable) -> Variant:
	if not _garde.has(cle):
		_garde[cle] = fabrique.call()
	return _garde[cle]


## Le réglage de qualité vient de s'alléger : les matières déjà faites le prennent
## (l'essai de l'image). Rien ici : aucune n'en dépend.
func revoir_matieres() -> void:
	pass


## Matériau d'un shader et de ses paramètres.
static func matiere(shader: Shader, parametres := {}) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for k: String in parametres:
		mat.set_shader_parameter(k, parametres[k])
	return mat


# --- Matières --------------------------------------------------------------------

## Le terrain (sommets de ReliefMesh : parts de matières, contrée, pente…).
func matiere_relief() -> Material:
	return garde("relief", func() -> Material:
		return matiere(preload("res://client/allure/relief.gdshader"), {
			"bruit": MidPolyStyle.noise_texture(), "niveau_mer": float(WS.SEA_LEVEL),
			"herbe": Color("6f9f47"), "herbe_foret": Color("55863c"), "herbe_marais": Color("71853f"),
			"herbe_montagne": Color("84a063"), "sable": Color("e0cb98"), "sable_mouille": Color("b59b6c"),
			"neige": Color("eef3f8"), "boue": Color("6b5742"), "argile": Color("ab9468"),
			"roche": Color("a39b8e"), "roche_sombre": Color("7d766e"),
			"roche_pente": 0.24, "roche_fondu": 0.12}))


## Les pierres du minerai qui affleure (grappes de ReliefMesh : COLOR, une teinte
## par facette ; le reste des sommets, comme un bloc posé).
func matiere_minerai() -> Material:
	return matiere_relief()


## Ce que le dragon en vol met à l'ombre sur l'eau, qui ne reçoit pas les ombres : des traits
## (monde, deux points chacun) et leur demi-largeur ; rien : il ne vole pas par ici.
func ombre_en_vol(_points: PackedVector3Array, _gros: PackedFloat32Array) -> void:
	pass


## L'eau (surface à y = WS.SEA_LEVEL, sommets sans couleur).
func matiere_eau() -> Material:
	return garde("eau", func() -> Material: return MidPolyStyle.water_material())


## La teinte de l'image quand la caméra est sous l'eau (UnderwaterTint) : elle multiplie.
func teinte_sous_l_eau() -> Color:
	return WS.UNDERWATER_TINT


## Un exemplaire de ce que cette allure ne montre pas à l'arrivée, pour Prechauffe.
func a_prechauffer() -> Array[Node3D]:
	return []


## Vrai : le terrain voxel n'est plus dessiné du tout (il garde collisions et
## visée). ReliefView montre alors aussi l'eau, en grandes nappes, et les blocs
## qui restent des cubes. Bien moins de triangles ; l'eau ne peut plus bouger
## ses sommets. Faux : le terrain voxel dessine l'eau et ces blocs.
func terrain_cache() -> bool:
	return false


## La mer au-delà des blocs chargés, jusqu'à l'horizon (MerLointaine) : la même
## eau, ou une matière plus simple ; null : pas de mer au loin.
func matiere_large() -> Material:
	return matiere_eau()


## La voile d'un radeau (sommets de VoileMesh, forme dans voile.gdshaderinc) ; ses
## réglages sont ceux de chaque voile (« instance uniform », Raft.blow).
func matiere_voile() -> Material:
	return garde("voile", func() -> Material:
		return matiere(preload("res://client/allure/voile.gdshader")))


## Les barques d'une pierre de passage et l'eau où elles tournent (PassageBoats), voir
## barque.gdshaderinc.
func matiere_barque() -> Material:
	return garde("barque", func() -> Material:
		return matiere(preload("res://client/allure/barque.gdshader")))


## Les arbres entiers, bois et feuillage (COLOR.a : 1 feuillage, 0 bois).
func matiere_arbre() -> Material:
	return garde("arbre", func() -> Material:
		return matiere(preload("res://client/allure/arbre.gdshader"), {"bruit": MidPolyStyle.noise_texture()}))


## Un arbre qui tombe (ArbreChute) : la même, qui sait aussi l'effeuiller (`vol`,
## `sol`, CUSTOM0) ; sans cela, il s'amincit seulement.
func matiere_chute() -> Material:
	return matiere_arbre()


## Copeaux qu'un coup sur un tronc fait voler (ForetView.frapper).
func copeaux() -> int:
	return WS.CHIPS


## Herbes, fleurs, roseaux, cailloux, champignons, feuilles posées.
func matiere_vegetaux() -> Material:
	return MidPolyStyle.props_material()


## Les feuilles montrées une à une : posées par un joueur, ou restées d'un arbre
## entamé (maillage_vegetal, LEAF_BLOB et LEAF_BLOB_FAR ; données d'instance :
## clarté dans l'alpha, pas de teinte).
func matiere_feuilles() -> Material:
	return matiere_vegetaux()


## Les pierres de chemin habillées (sommets de PropMeshes.Kind.WAYSTONE_DRESS et
## MOTHER_DRESS, données d'instance : voir client/midpoly/dress.gdshader).
func matiere_habillage() -> Material:
	return MidPolyStyle.dress_material()


## Les ouvrages : planches, poteaux, toits, briques, pierre taillée, lanternes,
## feux (sommets d'OuvrageMesh). `mobile` : à bord d'un radeau, une matière dont
## les motifs dépendent du lieu les lit dans le repère du radeau, sinon ils
## glisseraient sur le bois. Celle-ci n'en dépend pas.
func matiere_ouvrage(_mobile := false) -> Material:
	return garde("ouvrage", func() -> Material:
		return matiere(preload("res://client/allure/ouvrage.gdshader"), {"bruit": MidPolyStyle.noise_texture()}))


## Les vitres jointes (sommets d'OuvrageMesh : COLOR.a = 1 si une lumière est
## tout près derrière).
func matiere_vitre() -> Material:
	return garde("vitre", func() -> Material:
		return matiere(preload("res://client/allure/vitre.gdshader")))


## La main du joueur en vue subjective, sa manche et ce qu'il tient : un shader
## qui inclut client/avatar/viewmodel_shade.gdshaderinc. null : la lumière du
## moteur (client/avatar/viewmodel.gdshader).
func matiere_vue() -> ShaderMaterial:
	return null


# --- Couleurs --------------------------------------------------------------------

## Couleur d'un bloc du sol, dessus ou côté : relief creusé ou posé, et couleur
## moyenne COLOR du relief (thread).
func couleur_sol(id: int, dessus: bool) -> Color:
	if id == Blocks.SNOW and not dessus:
		return couleur_sol(Blocks.STONE, false)
	var def := Blocks.get_def(id)
	return def.get("top_color", def["color"]) if dessus else def["color"]


## Portes et volets d'un radeau (thread) : ajoutés à `bois`, ses ouvrages ; rend
## le dedans peint derrière les portes (matiere_seuil), ou null.
func huis_a_bord(_blocks: Dictionary, _bois: OuvrageMesh) -> ArrayMesh:
	return null


func matiere_seuil() -> Material:
	return null


## Couleur d'une matière d'ouvrage : clés de OuvrageMesh.Genre (thread).
func couleur_ouvrage(genre: int, id: int) -> Color:
	match genre:
		OuvrageMesh.Genre.POUTRE:
			return Color("8a5f3a")
		OuvrageMesh.Genre.TOIT:
			return Color("9a6b45")
		OuvrageMesh.Genre.METAL:
			return Color("4a4038")
		OuvrageMesh.Genre.LUEUR:
			return Color("ffcf7a")
		OuvrageMesh.Genre.FLAMME:
			return Color("ff9a3d")
		OuvrageMesh.Genre.VITRE:
			return Color("bfe0e6")
	if id == Blocks.PLANKS:
		return Color("bf9566")
	return Blocks.get_def(id)["color"]


## Le sentier du rivage à la pierre (SentiersView), ou null : pas de sentier.
func matiere_sentier() -> Material:
	return null


func largeur_sentier() -> float:
	return 1.8


# --- Arbres ----------------------------------------------------------------------

## Essence de l'arbre d'une contrée (thread) ; `hasard` : entier tiré de la seed.
func essence(contree: int, hasard: int) -> int:
	var r := hasard % 100
	match contree:
		Biomes.MOUNTAINS:
			return ArbreMesh.Essence.CONIFERE if r < 85 else ArbreMesh.Essence.ELANCE
		Biomes.MARSH:
			return ArbreMesh.Essence.SAULE if r < 80 else ArbreMesh.Essence.ELANCE
		Biomes.BEACH:
			return ArbreMesh.Essence.PARASOL
		Biomes.FOREST:
			return ArbreMesh.Essence.ROND if r < 62 else (ArbreMesh.Essence.ELANCE if r < 85 else ArbreMesh.Essence.CONIFERE)
	return ArbreMesh.Essence.ROND if r < 70 else ArbreMesh.Essence.ELANCE


## Teinte d'instance (multiplie la couleur du feuillage) et clarté (a) (thread).
func teinte_arbre(_contree: int, hasard: int) -> Color:
	var t := float((hasard >> 8) & 0xFF) / 255.0
	return Color(lerpf(0.90, 1.16, t), lerpf(0.97, 1.04, t), lerpf(1.02, 0.84, t),
		lerpf(0.90, 1.08, float((hasard >> 16) & 0xFF) / 255.0))


## Maillage d'un arbre de taille moyenne (tronc de 5 blocs, pied en y = 0,
## couronne de rayon 2,5 environ) : `variante` 0 ou 1 ; `loin` : la même
## silhouette avec moins de triangles.
func maillage_arbre(p_essence: int, variante: int, loin: bool) -> ArrayMesh:
	return garde("arbre_%d_%d_%s" % [p_essence, variante, loin], func() -> ArrayMesh:
		return ArbreMesh.essence_de_base(p_essence, variante, loin))


## Distance (blocs) où les arbres passent à leur version lointaine (réglage de
## qualité).
func distance_arbre_loin() -> float:
	return VisualSettings.get_value("tree_lod_distance")


## Distance où ils passent à leur silhouette d'horizon ; 0 : jamais.
func distance_arbre_horizon() -> float:
	return 0.0


func maillage_arbre_horizon(p_essence: int, variante: int) -> ArrayMesh:
	return maillage_arbre(p_essence, variante, true)


## Distance où s'arrêtent les ombres des arbres quand un maillage à part les
## fait (maillage_arbre_ombre) ; 0 : chaque arbre fait la sienne.
func distance_arbre_ombre() -> float:
	return 0.0


func maillage_arbre_ombre(p_essence: int, variante: int) -> ArrayMesh:
	return maillage_arbre(p_essence, variante, true)


## Arbuste accroché à la roche, montré à la place d'un arbre poussé en pleine
## paroi : un maillage (origine au pied de l'arbre, +x vers le vide, tronc de 5
## blocs) ou null (l'arbre se montre partout). Affichage seulement.
func maillage_buisson(_loin := false) -> ArrayMesh:
	return null


## Ce qui repousse de la souche d'un arbre de la clé `cle` (ForetView.pose_de) : l'un des
## dessins de JeuneArbre.Forme, dans le repère de cet arbre (thread).
func jeune_arbre(cle: int, forme: int) -> ArbreMesh:
	return JeuneArbre.de_base(cle, forme)


## Vrai si un carré de relief de ce dénivelé (blocs) porte ombre.
func ombre_du_relief(_denivele: float) -> bool:
	return true


## De combien une vitre s'avance vers le dehors du mur (0 : au milieu ; blocs) (thread).
func vitre_au_dehors() -> float:
	return 0.0


## Le relief éloigné s'allège : GeometryInstance3D.lod_bias (plus petit, plus
## tôt), ou 0 pour garder toute la finesse partout.
func finesse_au_loin() -> float:
	return 0.0


## Mousse des toits : pas du maillage par bloc (0 : pas de mousse). Coussins,
## brins et fleurs sont faits par OuvrageMesh (thread).
func mousse_du_toit() -> int:
	return 0


# --- Herbes, fleurs, rochers -------------------------------------------------------

## Maillage d'une sorte de décor (PropMeshes.Kind).
func maillage_vegetal(sorte: int) -> ArrayMesh:
	return PropMeshes.get_mesh(sorte)


## Vrai si l'allure sème elle-même ses décors (semer) ; faux : répartition de
## base (SurfaceProps.plan_column).
func seme() -> bool:
	return false


## Décors de la colonne (thread) : tableau de {kind, dx, dz (-0,5 à 0,5), angle,
## echelle, couleur (rgb des pétales, a = clarté)}, vide pour rien. `col` :
## hauteur, contrée, bloc du dessus ; `pente` : 0 à 1 ; `r` : entier tiré de la
## seed. Plusieurs petites touffes par colonne sont permises (prairie).
func semer(_x: int, _z: int, _col: Vector3i, _pente: float, _r: int) -> Array:
	return []


## Pans d'un tronc posé (thread).
func pans_rondin() -> int:
	return 10


## Fumée d'un feu de camp posé en `at` (repère du carré), ou null.
func fumee(at: Vector3) -> Node3D:
	return AllureOutils.fumee(at)


# --- Filons -------------------------------------------------------------------------
# Rochers veinés autour des pierres de chemin (client/veins/vein_field.gd, qui
# décide où, quand et dans quel sens). Repère : x vers la source, y = 0 au sol,
# rocher enfoncé d'un demi-bloc au moins (pentes), WS.VEIN_ROCK_HEIGHT de haut au
# plus. Les brins viennent de VeinMarks.strands(aspect, miroir) : le dessin de la
# carte, que le joueur a appris à lire.

## Rocher d'un filon : `aspect` VeinSites.Form (le plus riche est le plus près de
## la pierre), `miroir` : dessin retourné en travers, `eveille` : pierre
## rallumée.
func maillage_filon(aspect: int, miroir: bool, eveille: bool) -> Mesh:
	return garde("filon_%d_%s_%s" % [aspect, miroir, eveille], func() -> Mesh:
		return VeinMesh.rock(aspect, miroir, eveille))


## Fleurs d'un rocher éveillé (VeinField les fait pousser), ou null.
func maillage_fleurs_filon(aspect: int, miroir: bool) -> Mesh:
	return garde("fleurs_filon_%d_%s" % [aspect, miroir], func() -> Mesh:
		return VeinMesh.flowers(aspect, miroir))


## Matière du rocher et de ses veines. Un ShaderMaterial reçoit « night » (0 le
## jour, 1 la nuit) : un filon endormi garde un reflet pâle, lisible à une dizaine
## de blocs ; un éveillé, une lueur courte.
func matiere_filon(eveille: bool) -> Material:
	return garde("matiere_filon_%s" % eveille, func() -> Material:
		return matiere(preload("res://client/veins/vein.gdshader"), {
			"night_color": Color("ffdf9c") if eveille else Color("c6dbff"),
			"night_glow": 0.55 if eveille else 0.24, "night_reach": 22.0 if eveille else 14.0}))


## Le dragon des cimes (DragonView) : COLOR et CUSTOM0/1 comme DragonMesh les donne ; doit
## inclure client/great/dragon_os.gdshaderinc, qui pose ses os.
func matiere_dragon() -> ShaderMaterial:
	return garde("dragon", func() -> Material: return matiere(preload("res://client/great/dragon.gdshader")))


## Le géant de mousse (GiantView) : COLOR et CUSTOM0/1 comme GiantMesh les donne ; doit
## inclure client/great/geant_os.gdshaderinc, qui pose ses os et fait pendre ses mousses.
func matiere_geant() -> ShaderMaterial:
	return garde("geant", func() -> Material: return matiere(preload("res://client/great/geant.gdshader")))


## La tortue-île et ses petits (TurtleView) : COLOR et CUSTOM0/1 comme TurtleMesh les donne ;
## doit inclure client/great/tortue_os.gdshaderinc, qui pose ses os.
func matiere_tortue() -> ShaderMaterial:
	return garde("tortue", func() -> Material: return matiere(preload("res://client/great/tortue.gdshader")))


## L'eau autour d'elle, à plat sur la mer (TurtleView) : frange.gdshaderinc.
func matiere_frange() -> ShaderMaterial:
	return garde("frange", func() -> Material: return matiere(preload("res://client/great/frange.gdshader")))


## Matière des fleurs ; la même que le rocher éveillé par défaut.
func matiere_fleurs_filon() -> Material:
	return matiere_filon(true)


# --- Lumière ----------------------------------------------------------------------

## Réglages faits une fois, après ceux du style (tonemap, lueur, brume…).
func regler_environnement(_env: Environment, soleil: DirectionalLight3D) -> void:
	# Le sol est lissé par ses normales : sans cette marge, ses pans rasés par
	# le soleil se couvrent de hachures d'ombre.
	soleil.shadow_normal_bias = 4.0


## Ciel et lumière de l'heure, après SkyController.apply (chaque image) : on
## peut tout y remplacer (ciel.sun, ciel.moon, env, ciel.time, ciel.daylight).
func appliquer_heure(_ciel: SkyController, _env: Environment) -> void:
	pass


## Part allumée (0 à 1) des petites lampes à l'heure `t` : celles des barques.
func part_lampes(t: float) -> float:
	return DayCycle.night_factor(t)


## Densité de la brume en pleine carte (s'épaissit d'elle-même au bord du monde).
func densite_brume() -> float:
	return WS.FOG_DENSITY


## Force moyenne du vent dans ce qui bouge (0 à 1) : les heures la font varier.
func force_vent() -> float:
	return 0.45


## « Mon Passeur », au menu : la lumière sous laquelle il se montre (`env` et
## `soleil` ne servent qu'à lui, et aucune partie n'est en cours).
func regler_apercu(_env: Environment, _soleil: DirectionalLight3D) -> void:
	pass


## « Mon Passeur » : à chaque image, l'habit que ce Passeur aura dans le pays.
func habiller_apercu(_passeur: Passeur) -> void:
	pass


# --- Image et scène ----------------------------------------------------------------

## Nœud de post-traitement, enfant de la caméra (quad plein écran), ou null.
## L'allure de base souligne les arêtes des ouvrages, jamais celles du terrain.
func post_traitement() -> Node3D:
	var points := VisualSettings.edge_samples()
	return MidPolyStyle.make_edge_overlay(points) if points > 0 else null


## Une fois la partie prête à s'afficher : ajouter ses nœuds (sentier, fumée,
## oiseaux…) sous `jeu`.
func preparer_scene(_jeu: Node) -> void:
	pass


## Vrai si le maillage d'une pierre de chemin (et de la Pierre-Mère, socle
## compris) la montre en entier : ses cubes ne se dessinent plus, ni de près ni de
## loin. Une pierre à qui il manque un bloc garde ses cubes.
func pierres_entieres() -> bool:
	return false


## Vrai quand les nœuds de l'allure ont fini de se préparer (voile de l'arrivée,
## outils de capture).
func prete() -> bool:
	return true


## Derrière le voile de l'arrivée (`oui`) : préparer au plus vite.
func presser(_oui: bool) -> void:
	pass


## À chaque image (sur le thread principal).
func chaque_image(_delta: float) -> void:
	pass
