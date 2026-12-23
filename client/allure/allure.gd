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
var _garde := {}


## Rend l'objet rangé sous `cle`, en le fabriquant au premier appel.
func garde(cle: String, fabrique: Callable) -> Variant:
	if not _garde.has(cle):
		_garde[cle] = fabrique.call()
	return _garde[cle]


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


## L'eau (surface à y = WS.SEA_LEVEL, sommets sans couleur).
func matiere_eau() -> Material:
	return garde("eau", func() -> Material: return MidPolyStyle.water_material())


## La mer au-delà des blocs chargés, jusqu'à l'horizon (MerLointaine) : la même
## eau, ou une matière plus simple ; null : pas de mer au loin.
func matiere_large() -> Material:
	return matiere_eau()


## Les arbres entiers, bois et feuillage (COLOR.a : 1 feuillage, 0 bois).
func matiere_arbre() -> Material:
	return garde("arbre", func() -> Material:
		return matiere(preload("res://client/allure/arbre.gdshader"), {"bruit": MidPolyStyle.noise_texture()}))


## Herbes, fleurs, roseaux, cailloux, champignons, feuilles posées.
func matiere_vegetaux() -> Material:
	return MidPolyStyle.props_material()


## Les ouvrages : planches, poteaux, toits, briques, pierre taillée, lanternes,
## feux (sommets d'OuvrageMesh).
func matiere_ouvrage() -> Material:
	return garde("ouvrage", func() -> Material:
		return matiere(preload("res://client/allure/ouvrage.gdshader"), {"bruit": MidPolyStyle.noise_texture()}))


## Les vitres jointes (sommets d'OuvrageMesh : COLOR.a = 1 si une lumière est
## tout près derrière).
func matiere_vitre() -> Material:
	return garde("vitre", func() -> Material:
		return matiere(preload("res://client/allure/vitre.gdshader")))


# --- Couleurs --------------------------------------------------------------------

## Couleur d'un bloc du sol, dessus ou côté : relief creusé ou posé, et couleur
## moyenne COLOR du relief (thread).
func couleur_sol(id: int, dessus: bool) -> Color:
	if id == Blocks.SNOW and not dessus:
		return couleur_sol(Blocks.STONE, false)
	var def := Blocks.get_def(id)
	return def.get("top_color", def["color"]) if dessus else def["color"]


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


## Densité de la brume en pleine carte (s'épaissit d'elle-même au bord du monde).
func densite_brume() -> float:
	return WS.FOG_DENSITY


func force_vent() -> float:
	return 0.45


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


## À chaque image (sur le thread principal).
func chaque_image(_delta: float) -> void:
	pass
