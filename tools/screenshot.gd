extends SceneTree
## Lance une partie solo et enregistre des captures d'écran depuis plusieurs
## points de vue. Utile pour vérifier le rendu sans jouer :
##   godot --path . -s tools/screenshot.gd -- --seed=123 --out=/tmp/shots
## (nécessite un affichage ; sur un serveur Linux : xvfb-run).
## --time=0.95 fixe l'heure du monde (en jours : 0 = minuit, 0,5 = midi) de
## toutes les captures de jour ; le crépuscule et la nuit ont les leurs.
## --only=1d_radeau,1m_nuit ne prend que ces captures (noms séparés par des
## virgules) : le monde est préparé de la même façon (constructions, radeau,
## base, pierres rallumées par 9f et 9q…), mais les attentes des autres
## captures sont sautées. Les captures
## des caméras remettent Léa (1c) et le radeau (1d) à leur place, que les
## captures du Passeur et des émotes aient été prises ou non.
## --qualite=basse|moyenne|haute et --style=blocs|midpoly (lus par
## VisualSettings) : réglage d'affichage des captures.

const WORLD := "__captures"
## Monde en règles Voyage (8d_vol_refuse, captures du corps), créé puis
## effacé à la fin.
const WORLD_VOYAGE := "__captures_voyage"
## Jalon 10 : le corps du Passeur en Voyage. La carte d'annonce (première
## entrée) d'abord, puis une chute de 12 blocs (jauge et voile), une de 40
## (évanoui, repère sur la carte), une autre en mode photo, et le menu (carte
## Voyage, choix unique d'un monde d'avant). Le Passeur tombe d'une colonne
## dégagée à BODY_DROP_MIN_DISTANCE blocs au moins de l'arrivée (le repère
## de la carte reste, à l'écart de l'arrivée et de la Pierre-Mère) ; images
## d'attente du voile et de l'écran noir (rendu logiciel : peu d'images par
## seconde, le voile ne dure que WS.BODY_HURT_SECONDS).
const BODY_SHOTS := ["10f_annonce_voyage", "10b_chute_voile", "10a_jauge_forces", "10a_jauge_forces_nuit", "10c_evanoui",
	"10d_carte_repere_evanouissement", "10c2_evanoui_mode_photo", "10e_menu_voyage", "10e_menu_voyage_choix"]
const BODY_DROP_MIN_DISTANCE := 60
const BODY_HURT_DROP := 12
const BODY_FAINT_DROP := 40
const BODY_VEIL_FRAMES := 1
const BODY_FAINT_FRAMES := 3
const BODY_WAIT_MAX_FRAMES := 900
## Carte d'annonce : attendue au plus (images), puis l'effacement.
const TEXT_CARD_MAX_FRAMES := 1200
## Jalon 10 : l'appétit doux, dans le même monde Voyage, au même endroit que
## 10a. 10n : les deux jauges entamées, de jour puis de nuit ; 10o : le sac, un
## bouton « Manger » sur chaque nourriture.
const APPETITE_SHOTS := ["10n_jauges_voyage", "10n_jauges_voyage_nuit", "10o_sac_manger"]
const APPETITE_SHOT_HEALTH := 6
const APPETITE_SHOT_PIPS := 3
## Objets qui ne sont pas des blocs (jalon 10) : le sac et ses provisions, la
## cuisine près du feu de camp.
const ITEM_SHOTS := ["10h_sac_provisions", "10i_recette_feu"]
## Outils (jalon 10). 10w : le sac, la hache et la pioche dans leur section, et
## ce que fait celle qu'on survole. 10x : un arbre d'origine d'au moins
## TOOL_TREE_HEIGHT troncs, vu à TOOL_TREE_GAP blocs, la hache en main (tenue
## là le temps de l'image), avant puis après un seul clic ; l'arbre est remis.
const TOOL_SHOTS := ["10w_sac_outils", "10x_hache_tronc_avant", "10x_hache_tronc_apres"]
const TOOL_TREE_HEIGHT := 5
const TOOL_TREE_GAP := 4
const TOOL_TREE_SEARCH := 40
const TOOL_HOLD_SECONDS := 1000.0
## Jalon 10 : les bêtes, d'après les instantanés du serveur, sur l'île encore
## intacte. Le gardien est figé dans toutes les captures (AnimalKeeper.frozen :
## chacune à sa place du jour, couchée hors de ses heures), donc les mêmes à
## chaque fois ; elles ne bougent que là où une capture le demande. 10f : le
## troupeau d'accueil vu du point d'arrivée, avec la distance d'affichage de la
## qualité basse (les autres réglages restent ceux du lancement), de jour puis
## de nuit. 10g : des troupeaux au loin, vus de ANIMALS_HIGH_EYE blocs au-dessus
## du départ, vers le côté (sur ANIMALS_HIGH_DIRECTIONS) où l'on en voit le plus
## entre ANIMALS_HIGH_MIN blocs et la distance d'affichage du lancement. Aucune
## bête en vue : la capture est ratée (code de sortie).
const ANIMAL_SHOTS := ["10f_troupeau_accueil", "10f2_troupeau_accueil_nuit", "10g_troupeaux_au_loin"]
## 10j à 10l : la bête du troupeau d'accueil la mieux dégagée, à TOUCH_GAP blocs
## de l'œil. 10j : visée (elle s'éclaire, l'aide dit le geste) ; 10k : la main
## approchée (E), son présent annoncé, TEND_SHOT_SECONDS après ; 10l : frappée
## (clic), la bouffée de poils et le sursaut, PUFF_SHOT_SECONDS après.
const TOUCH_SHOTS := ["10j_viser_bete", "10k_present", "10l_frapper"]
const TOUCH_GAP := 2.0
const TOUCH_SIDES := 16
const TEND_SHOT_SECONDS := 0.45
const PUFF_SHOT_SECONDS := 0.4
## 10s : une bête de chaque espèce, de près, la première bien dégagée d'un des
## BEAST_HERDS_TRIED troupeaux les plus proches du départ (HerdSites, donc la
## seed ; vue de trois quarts de face), de jour ; la rainette de nuit aussi.
## 10t : une bête alertée au milieu des autres qui broutent ; une chèvre au
## présent prêt, puis donné. 10z : des bêtes couchées la nuit, puis des
## rainettes qui luisent. 10p : un troupeau vu à la distance du passage au
## dessin lointain (la moitié en détail), et 10q la même vue en qualité basse.
## 10za : le mode photo, la caméra loin du joueur, l'interface masquée.
const BEAST_SHOTS := ["10s_bete_moss_deer", "10s_bete_bustard", "10s_bete_glow_frog", "10s_bete_glow_frog_nuit",
	"10s_bete_crest_goat", "10s_bete_sand_crab", "10s_bete_tern", "10s_bete_ptarmigan", "10s_bete_porpoise",
	"10t_bete_alerte", "10t_bete_present_pret", "10t_bete_present_donne", "10z_troupeau_nuit", "10z2_rainettes_nuit",
	"10p_troupeau_lod", "10q_betes_qualite_basse", "10za_photo_betes"]
## À la fin des captures (elles posent un radeau, un totem et des planches) :
## 10r : des marsouins près du radeau ; 10zb : une bête curieuse venue voir le
## joueur, arrêtée au bord de la zone d'une base (planches au bord, le joueur à
## BASE_EDGE_INSIDE blocs dedans, BASE_EDGE_SECONDS de vie des bêtes) ; 10y :
## une bête que le joueur vient de nourrir, venue derrière lui FOLLOW_SHOT_WALK
## blocs plus loin, au pas et en ligne droite (« … te suit »).
const BEAST_LATE_SHOTS := ["10r_marsouins_radeau", "10zb_bord_de_base", "10y_bete_suit"]
const FOLLOW_SHOT := "10y_bete_suit"
const FOLLOW_SHOT_WALK := 12
const FOLLOW_SHOT_SECONDS := 7.0
const BEAST_HERDS_TRIED := 12
const BEAST_VIEW_SIDES := 24
## Vue de trois quarts : angle voulu entre l'avant de la bête et l'œil.
const BEAST_VIEW_ANGLE := 0.75
## Recul de l'œil : tant de fois la longueur de la bête, plus un reste.
const BEAST_VIEW_LENGTHS := 1.25
const BEAST_VIEW_GAP := 1.0
const BEAST_VIEW_RISE := 0.55
## Vue d'un troupeau : distance au milieu et hauteur de l'œil.
const HERD_VIEW_DISTANCE := 7.0
const HERD_VIEW_RISE := 2.2
const PHOTO_BEAST_AWAY := 14.0
## Une nageuse est prise quand son corps est à tant de fois sa hauteur de
## surface (AnimalMotion._swimmer : de 0,58 à 1,42).
const SURFACED_RISE := 1.3
const BASE_EDGE_INSIDE := 3
const BASE_EDGE_SECONDS := 60.0
const BASE_EDGE_PLANKS := 6
const BEAST_LIFE_FRAME := 1.0 / 60.0
## 10m : les blocs faits avec les présents (coussin, feutre, mosaïque), par deux
## pour montrer les joints, entre des planches, de la neige et de la pierre
## taillée.
const GIFT_BLOCKS_SHOT := "10m_blocs_nouveaux"
const GIFT_BLOCKS_COLUMNS := [
	[Blocks.PLANKS, Blocks.PLANKS],
	[Blocks.FEATHER_CUSHION, Blocks.FEATHER_CUSHION],
	[Blocks.FEATHER_CUSHION, Blocks.SNOW],
	[Blocks.FELT, Blocks.FELT],
	[Blocks.FELT, Blocks.STONE],
	[Blocks.SHELL_MOSAIC, Blocks.SHELL_MOSAIC],
	[Blocks.SHELL_MOSAIC, Blocks.CUT_STONE],
]
## Jalon 11 : le radeau devient une maison. 11a1 : tel qu'on l'appelle ; 11a2 : ce
## que l'on vise au bord du pont ; 11a3 et 11a4 : la maison, de jour puis de nuit ;
## 11a5 : la voile, vent dans le dos puis de travers (Léa à la barre, radeau tenu sur
## place) ; 11a6 : la carte, le sien et celui d'un autre. Au large, à RAFT_SHOTS_RUN
## blocs d'eau devant lui, donc loin de toute zone protégée.
const RAFT_SHOTS := ["11a1_radeau_origine", "11a2_contour_pose", "11a3_maison_a_bord", "11a3_maison_dedans", "11a4_maison_nuit",
	"11a5_voile_gonflee", "11a5_voile_de_travers", "11a6_carte_radeau"]
const RAFT_SHOTS_RUN := 24.0
const RAFT_SHOTS_TIME := 0.36
const RAFT_SHOTS_SAIL_FRAMES := 90
const RAFT_SHOTS_OTHER := Vector3(34.0, 0.0, -22.0)
const RAFT_SHOTS_FAR := 991
## Jalon 11 : les pierres de passage, chez soi, dans l'île encore intacte. 11b1 : la recette
## et ce qu'elle attend ; 11b2 : la vasque d'une base, au repos puis avec trois barques ;
## 11b3 : « Où aller ? », Le phare étant à visiter d'abord ; 11b5 : la nuit ; 11b6 : ce qu'on
## voit en arrivant, la barque qui accoste ; 11b7 : la carte. Avec --relief=0, les noms de
## PASSAGE_CUBE_SHOTS finissent par « _en_cubes ».
const PASSAGE_SHOTS := ["11b1_recette", "11b2_pierre_passage_repos", "11b2_pierre_passage", "11b3_ou_aller", "11b5_nuit",
	"11b6_arrivee", "11b7_carte", "11b2_pierre_passage_repos_en_cubes", "11b2_pierre_passage_en_cubes", "11b5_nuit_en_cubes"]
const PASSAGE_CUBE_SHOTS := ["11b2_pierre_passage_repos", "11b2_pierre_passage", "11b5_nuit"]
const PASSAGE_SHOTS_TIME := 0.36
## Jalon 11 : en main et sur soi, sur du plat près du départ. 11c1 : une barre où se mêlent
## blocs et objets ; 11c2 : trois Passeurs, la hache, la longue-vue et la tourte en main ;
## 11c3 : la pioche dans sa propre main ; 11c4 : bottes et lanterne de poche, de nuit. À
## prendre aussi avec --style=blocs.
const HELD_SHOTS := ["11c1_barre_mixte", "11c2_objets_en_main", "11c3_bras_outil", "11c4_equipement"]
const HELD_SHOTS_KEYS: Array[String] = ["waystone:axe", "waystone:spyglass", "waystone:berry_tart"]
const HELD_SHOTS_GAP := 1.5
const HELD_SHOTS_EYE := Vector3(0.0, 1.7, 3.6)
## Les bases, la première d'abord ; on n'est jamais allé à la dernière, celle de Léa.
const PASSAGE_SHOTS_HOMES: Array[String] = ["La cabane du lac", "La tour de guet", "Le moulin", "Le refuge", "Le phare"]
## Jusqu'où les bâtir, combien les sépare (leurs noms se lisent sur la carte) et le plat
## qu'il faut autour, en blocs.
const PASSAGE_SHOTS_REACH := 900
const PASSAGE_SHOTS_APART := 170.0
const PASSAGE_SHOTS_FLAT := 5
## L'œil devant une vasque, et ce qu'il regarde, depuis le bas de son bloc.
const PASSAGE_SHOTS_EYE := Vector3(-0.9, 1.75, 2.6)
const PASSAGE_SHOTS_AT := Vector3(0.15, 0.75, 0.0)
## La barque qui accoste, arrêtée à cette part de son retour.
const PASSAGE_SHOTS_DOCKING := 0.55
## Motifs des blocs du jalon 11 (voile, couchette, pierre de passage) en cubes,
## parmi des blocs auxquels on pourrait les confondre.
const JALON_11_BLOCKS_SHOT := "11a_blocs"
const JALON_11_BLOCKS_COLUMNS := [
	[Blocks.PLANKS, Blocks.FEATHER_CUSHION],
	[Blocks.SAIL, Blocks.SAIL],
	[Blocks.SAIL, Blocks.SAIL],
	[Blocks.BUNK],
	[Blocks.BUNK, Blocks.BUNK],
	[Blocks.PASSAGE_STONE],
	[Blocks.PASSAGE_STONE, Blocks.PASSAGE_STONE],
	[Blocks.CUT_STONE, Blocks.WORKBENCH],
]
const ANIMALS_HIGH_EYE := 22.0
const ANIMALS_HIGH_MIN := 40.0
const ANIMALS_HIGH_DIRECTIONS := 16
## Demi-champ (horizontal) où une bête compte, et images au plus pour attendre
## les bêtes, puis pour que l'affichage se pose.
const ANIMALS_HIGH_SPREAD := 0.8
## Le regard passe au-dessus des bêtes visées (blocs ; deux fois plus d'en haut).
const ANIMALS_LOOK_ABOVE := 1.5
const ANIMALS_WAIT_FRAMES := 900
const ANIMALS_SETTLE_FRAMES := 60
## Jalon 8 : heure de la carte de l'aube (juste après le lever du 3e jour ;
## l'horloge saute deux jours, une seule carte) et de la ligne du jour (3e
## jour, après-midi). Images au plus pour attendre la carte bien visible.
const DAWN_SHOT_TIME := 2.27
const DAY_LINE_SHOT_TIME := 2.6
const DAWN_CARD_MAX_FRAMES := 600
## Pseudo du joueur local pendant les captures (son allure : manteau de lin,
## peau claire).
const CAPTURE_NICKNAME := "Voyageur 225"
## Profil local des captures (Session.profile), effacé au début et à la fin :
## les souvenirs gagnés en chemin et les options ne touchent jamais le vrai
## profil, et les captures n'en dépendent pas.
const CAPTURE_PROFILE := "__captures"
## Horizon chargé avant la carte de l'aube (_wait_horizon) : rayon et
## demi-hauteur (blocs) autour de l'œil, attente maximale (images).
const HORIZON_LOAD_RADIUS := 96.0
const HORIZON_LOAD_HEIGHT := 24.0
const HORIZON_LOAD_MAX_FRAMES := 1800
## Pistes (jalon 8) : masquées dans toutes les captures sauf les leurs.
## Heure de la piste du soir (1er jour, 16 h 48), écart (blocs, vers -Z) du
## bloc cassé pour la note du carnet, trait d'encre attendu sur la capture
## (part de la largeur), images au plus pour attendre une piste.
const PISTE_SHOTS := ["8e_piste_debut", "8g_note_carnet", "8f_piste_soir"]
const PISTE_EVENING_SHOT_TIME := 0.70
const PISTE_BREAK_AHEAD := 3
const PISTE_STROKE_SHOT := 0.7
const PISTE_MAX_FRAMES := 600
## Touches : l'aide sous le viseur et la page des touches (masquées dans toutes
## les autres captures : Hud.learning_shown). 0a : au menu ; puis en partie, dès
## l'arrivée : 0b sac vide, « prendre » et la ligne de la page ; 0c clic droit
## sans rien à poser ; 0d un bloc en main, les deux gestes ; 0e pareil en
## troisième personne ; 0f la page, 0g la même sur Mac ; 0h la pause ; 0i, prise
## la première : un clic regard à l'horizontale, aucun bloc à portée. Regard
## ensuite vers le sol (LEARN_PITCH), jusqu'à viser un bloc.
const LEARN_SHOTS := ["0i_aucun_bloc_a_portee", "0b_aide_main_vide", "0c_rien_a_poser", "0d_aide_bloc_en_main", "0e_aide_troisieme_personne",
	"0f_page_touches", "0g_page_touches_mac", "0h_pause"]
const LEARN_PITCH := -0.5
const LEARN_SETTLE_FRAMES := 40
const LEARN_MAX_FRAMES := 600
const LEARN_MESH_SECONDS := 4.0
## Menu (8a_menu_regles) : images avant la capture (mise en page).
const MENU_SETTLE_FRAMES := 10
## Heure des captures « de jour » (10 h), sauf --time : fixe, pour qu'elles
## soient reproductibles (sinon l'heure avance pendant les captures).
const DAY_TIME := 0.42
## Crépuscule (le soleil vient de se coucher) et pleine nuit.
const DUSK_TIME := 0.785
const NIGHT_TIME := 0.95
## Images à attendre après un changement d'heure (reflet du ciel recalculé).
const SKY_SETTLE_FRAMES := 30
## Boue vue de près : demi-côté du carré de colonnes de boue cherché, et
## caméra (hauteur au-dessus du sol, recul) ; le bas de l'image n'est alors
## que de la boue.
const MUD_PATCH_HALF := 3
const MUD_EYE_HEIGHT := 3.2
const MUD_EYE_BACK := 3.0
## Bande de l'image mesurée (fractions de la hauteur) : sous l'horizon,
## au-dessus de la barre de blocs.
const MEASURE_TOP := 0.5
const MEASURE_BOTTOM := 0.85
## Eau vue de dessous : yeux à UNDERWATER_EYE_DEPTH blocs sous la surface,
## devant le radeau (vers le large), à la première distance d'au moins
## UNDERWATER_EYE_MIN blocs (au plus UNDERWATER_EYE_MAX) où il y a assez
## d'eau ; ils regardent le radeau.
const UNDERWATER_EYE_DEPTH := 1.3
const UNDERWATER_EYE_MIN := 4
const UNDERWATER_EYE_MAX := 12
## Mur des blocs à motif (1n_murs_fabriques) : une colonne par bloc, hauteur,
## recul de la caméra (blocs), hauteur des yeux au-dessus du sol, inclinaison.
const PATTERN_WALL: Array[int] = [Blocks.PLANKS, Blocks.PLANKS, Blocks.BRICKS, Blocks.BRICKS, Blocks.CUT_STONE,
	Blocks.CUT_STONE, Blocks.GLASS, Blocks.GLASS, Blocks.LOG, Blocks.COAL_ORE, Blocks.COAL_ORE, Blocks.LEAVES]
const PATTERN_WALL_HEIGHT := 3
const PATTERN_WALL_DISTANCE := 6
const PATTERN_WALL_EYE := 3.6
const PATTERN_WALL_PITCH := -0.22
## Blocs inconnus (1o_blocs_inconnus) : colonnes de deux blocs, ids d'origine
## (planches et pierre taillée connues autour ; le dernier id du jeu de base :
## version plus récente ; 1500 et 4000 : packs absents), recul de la caméra,
## hauteur des yeux, inclinaison. Images entre la demande de casser et la
## capture (message).
const UNKNOWN_SHOT_IDS: Array[int] = [Blocks.PLANKS, WS.BASE_BLOCK_IDS - 1, 1500, 4000, Blocks.CUT_STONE]
const UNKNOWN_SHOT_HEIGHT := 2
const UNKNOWN_SHOT_DISTANCE := 4
const UNKNOWN_SHOT_EYE := 2.4
const UNKNOWN_SHOT_PITCH := -0.25
const UNKNOWN_SHOT_MESSAGE_FRAMES := 5
## Où (blocs vers +X depuis la base) : sur la plage, sans buisson devant.
const UNKNOWN_SHOT_SHIFT := 44
## Blocs des pierres de chemin (jalon 9, 9a en mid-poly, 9b en style blocs,
## selon --style) : au même endroit que 1o, colonnes de deux blocs (de bas en
## haut) : deux socles, puis un socle sous chacun des hauts (pierre endormie,
## rallumée, Pierre-Mère endormie, embrasée). Le serveur refuse de casser la
## pierre endormie (message à l'écran).
const WAYSTONE_BLOCK_SHOTS := ["9a_blocs_pierres", "9b_blocs_pierres_style_blocs"]
const WAYSTONE_SHOT_COLUMNS := [[Blocks.WAYSTONE_FOOT, Blocks.WAYSTONE_FOOT],
	[Blocks.WAYSTONE_FOOT, Blocks.WAYSTONE_DORMANT], [Blocks.WAYSTONE_FOOT, Blocks.WAYSTONE_LIT],
	[Blocks.WAYSTONE_FOOT, Blocks.MOTHER_DORMANT], [Blocks.WAYSTONE_FOOT, Blocks.MOTHER_LIT]]
## Pierres de chemin posées par le serveur (jalon 9, étape 3) : la Pierre-Mère
## vue du point d'arrivée, la pierre la plus proche (vue à WAYSTONE_NEAR_VIEW
## blocs), puis la plus proche de chaque biome terrestre (9s_site_<biome>, vue
## à WAYSTONE_SITE_VIEW blocs : falaise, bord de l'eau, arbre devant ?). La vue
## est prise du côté le plus dégagé (WAYSTONE_VIEW_SAMPLES points sur la ligne
## de visée), l'œil au-dessus du sol (WAYSTONE_VIEW_EYE).
const WAYSTONE_SHOTS := ["9c_arrivee_pierre_mere", "9d_pierre_endormie", "9e_aide_offrande", "9f_fragment_carte",
	"9g_pierre_rallumee_nuit", "9h_ecouter_mere"]
## Rallumer une pierre (jalon 9, étape 4), la plus proche du point
## d'arrivée : l'aide devant elle (RELIGHT_SHOT_HAVE offrandes en main, moins
## que demandé), la carte du fragment après l'offrande (le serveur décide,
## comme pour E), la pierre rallumée la nuit (vue à WAYSTONE_NEAR_VIEW
## blocs), puis la Pierre-Mère écoutée (E, carte de texte). Une carte de
## texte est prise une fois apparue en entier (WS.FRAGMENT_CARD_FADE_IN,
## plus TEXT_CARD_MARGIN secondes), au moins TEXT_CARD_MIN_FRAMES images.
const RELIGHT_SHOTS := ["9e_aide_offrande", "9f_fragment_carte", "9g_pierre_rallumee_nuit", "9h_ecouter_mere"]
const RELIGHT_SHOT_HAVE := 2
const TEXT_CARD_MARGIN := 0.3
const TEXT_CARD_MIN_FRAMES := 5
const WAYSTONE_SITE_PREFIX := "9s_site_"
## Les pierres à l'écran (jalon 9, étape 5) : l'onglet Pierres du carnet,
## vide puis rempli, la carte des pierres, la piste des pierres. Carnet,
## découvertes et pierres factices (copies du client, remises comme avant
## ensuite ; le serveur n'en sait rien) : une pierre rallumée par soi le
## 3e jour, une trouvée d'abord par un autre (endormie), une rallumée par
## lui ; dans le carnet, la Pierre-Mère choisie ; sur la carte, la pierre
## rallumée par soi porte son nom (survol épinglé). Vue de l'arrivée, vers
## la Pierre-Mère.
const WAYSTONE_CARNET_SHOTS := ["9j_carnet_pierres_vide", "9i_carnet_pierres", "9k_carte_pierres", "9l_piste_pierres"]
const WAYSTONE_NEAR_VIEW := 6
const WAYSTONE_SITE_VIEW := 10
const WAYSTONE_VIEW_SAMPLES := 12
## Directions essayées, distances (part de la vue demandée) et marge de part
## et d'autre de la ligne de visée (blocs).
const WAYSTONE_VIEW_DIRECTIONS := 16
const WAYSTONE_VIEW_RANGES := [1.0, 0.7, 0.5]
const WAYSTONE_VIEW_MARGIN := 0.8
## Blocs autour de l'œil (et jusqu'à deux fois plus haut) comptés pour ne pas
## prendre la vue sous un arbre.
const WAYSTONE_VIEW_CLEARANCE := 2
const WAYSTONE_VIEW_EYE := 1.0
## Attente du terrain autour d'une pierre vue (images au plus), puis de
## l'affichage.
const WAYSTONE_LOAD_MAX_FRAMES := 1200
const WAYSTONE_SETTLE_FRAMES := 60
## Lueurs (« rayons » dans les noms des captures), habillage et allumage. Au loin :
## copie du client factice où toutes les pierres sont rallumées (remise
## ensuite ; le serveur n'en sait rien), de nuit. 9m : la pierre la plus
## proche de l'arrivée vue à BEAM_FAR_VIEW blocs (direction la plus dégagée
## parmi WAYSTONE_VIEW_DIRECTIONS, yeux à BEAM_FAR_EYE blocs au-dessus du
## sol, visée BEAM_FAR_LOOK_UP blocs au-dessus de son pied). 9n et 9o : l'île
## vue d'en haut (BEAMS_ISLAND_HEIGHT), d'un coin du monde sans le brouillard
## du bord (BEAMS_ISLAND_CORNERS : part du côté du monde, la première hors du
## bord), vers le centre ; plafond des rayons du réglage haut, puis bas
## (seul ce plafond change : les autres réglages restent ceux du lancement).
## 9p : la pierre endormie la plus proche de l'arrivée, hors celle de 9d à
## 9h (même pierre avec ou sans --only), de jour, de près (MENHIR_VIEW
## blocs) ; 9q : la même rallumée (vraie offrande, faite même sans 9q : elle
## reste rallumée pour la suite), de nuit, au milieu de son allumage (figé),
## vue à IGNITE_VIEW blocs.
const WAYSTONE_DISPLAY_SHOTS := ["9m_rayon_au_loin", "9n_rayons_ile", "9o_rayons_qualite_basse", "9p_menhir",
	"9q_allumage"]
const BEAM_FAR_VIEW := 400
const BEAM_FAR_EYE := 6.0
const BEAM_FAR_LOOK_UP := 10.0
const BEAMS_ISLAND_HEIGHT := 140.0
const BEAMS_ISLAND_CORNERS: Array[float] = [0.12, 0.16, 0.2, 0.25, 0.3]
const MENHIR_VIEW := 4
const IGNITE_VIEW := 8
## Attente de la fin d'un allumage (_wait_ignited) : sa durée, plus cette
## marge (secondes).
const IGNITE_WAIT_MARGIN := 1.0
## La Pierre-Mère s'embrase (jalon 9, étape 7), en dernier : ni l'aurore ni
## le rayon doré ne paraissent dans les captures d'avant. Une pierre endormie
## de chaque biome terrestre qui ne brûle pas encore est rallumée par
## MOTHER_OTHER_GIVER (pas dans la partie), au crépuscule (l'aurore passe
## donc cette nuit-là). 9r : la carte de texte et le rayon doré (allumage
## fini), vus du sud à MOTHER_VIEW blocs (côté le plus dégagé à ±
## MOTHER_VIEW_SPREAD du sud, yeux à MOTHER_VIEW_EYE blocs au-dessus du sol,
## visée MOTHER_LOOK_UP blocs au-dessus du cœur) ; 9t : l'aurore, de nuit,
## du même côté et plus haut (MOTHER_AURORA_EYE), regard levé
## (MOTHER_AURORA_PITCH) vers le nord ; 9v : la Mère embrasée de jour, à
## MOTHER_DAY_VIEW blocs ; 9u : le carnet sur la page de la Mère (épilogue,
## « Revoir l'aurore »).
const MOTHER_SHOTS := ["9r_embrasement", "9t_aurore", "9u_epilogue", "9v_pierre_mere_embrasee_jour"]
const MOTHER_OTHER_GIVER := "Léa"
const MOTHER_VIEW := 26
const MOTHER_VIEW_SPREAD := PI / 3.0
const MOTHER_VIEW_EYE := 3.0
const MOTHER_LOOK_UP := 12.0
const MOTHER_AURORA_EYE := 10.0
const MOTHER_AURORA_PITCH := 0.3
const MOTHER_DAY_VIEW := 10
## --only : images attendues à la place de celles d'une capture sautée (le
## temps que le serveur local et l'affichage suivent).
const SKIP_SETTLE_FRAMES := 5
## Le Passeur (jalon 7), vu de près (positions par rapport au joueur, qui
## regarde vers +X) : inclinaison du regard ; trajet de la marche (vers nous,
## de biais) ; où l'on creuse (cap, regard vers le sol, moment du geste
## capturé : bras levé) ; où l'on montre son bloc (cap) ; le groupe de trois
## (centre, écart) ; l'ombre du soir (heure : soleil bas, regard vers le sol).
## Caméras (jalon 8) : troisième personne sur la terre ferme (regard), à la
## barre d'un radeau qui avance (même cap et même durée que 7c), dos à une
## falaise (dénivelé minimal cherché, rayon de recherche ; à défaut un mur
## posé ; le joueur à CLIFF_BACK_GAP case devant), bras contre la falaise
## (écart du corps à la paroi, un peu plus que son rayon), mode photo
## (caméra posée devant le joueur, hauteur, regard). Les photos prises sont
## effacées ensuite.
const CAMERA_SHOTS := ["8m_troisieme_personne", "8n_barre_auto", "8o_3p_contre_falaise", "8p_bras_bloc_en_main",
	"8p_bras_bloc_nuit", "8q_bras_contre_mur", "8r_mode_photo"]
const CAMERA_PITCH := -0.15
const CLIFF_MIN_RISE := 4
const CLIFF_SEARCH := 160
const CLIFF_WALL_HEIGHT := 5
const CLIFF_WALL_HALF := 2
const CLIFF_FACE_GAP := 0.32
const CLIFF_BACK_GAP := 1
const HELM_SHOT_PITCH := -0.32
## Le radeau vu de derrière (1d) : où est la caméra par rapport au point où
## il est appelé (le radeau pointe vers -Z).
const RAFT_VIEW_OFFSET := Vector3(0, 4.5, 7.5)
## 8n : images au plus pour que la caméra automatique se pose derrière le
## barreur (là où CameraRig.free_camera la met, à HELM_CAMERA_TOLERANCE
## bloc près : le pivot suit le radeau avec un peu de retard).
const HELM_CAMERA_MAX_FRAMES := 240
const HELM_CAMERA_TOLERANCE := 0.5
## 8n : traversée avant la capture (secondes de physique), puis attente de
## la caméra ; trajet rejoué pour choisir gaz et barre (_helm_plan), plus
## long que tout cela.
const HELM_SHOT_SAIL_TIME := 2.1
const HELM_SHOT_PLAN_TIME := 6.0
const PHOTO_SHOT_AHEAD := 3.2
const PHOTO_SHOT_SIDE := 1.4
const PHOTO_SHOT_RISE := 0.4
const PHOTO_SHOT_ZOOM := -2
const PASSEUR_PITCH := -0.12
const PASSEUR_WALK_FROM := Vector3(4.2, 0.0, 4.5)
const PASSEUR_WALK_TO := Vector3(2.4, 0.0, -1.5)
const PASSEUR_POSE_AT := Vector3(3.0, 0.0, 0.3)
const PASSEUR_DIG_YAW := PI / 2.0 + 0.9
const PASSEUR_DIG_PITCH := -0.7
const PASSEUR_DIG_SHOT_T := 0.34
const PASSEUR_HOLD_AT := Vector3(2.4, 0.0, 0.2)
const PASSEUR_HOLD_YAW := PI / 2.0 + 0.25
const PASSEUR_GROUP_AT := Vector3(4.2, 0.0, 0.0)
const PASSEUR_GROUP_GAP := 1.3
## Le groupe : pseudos aux manteaux et écharpes bien distincts ; celui qui
## marche part de PASSEUR_GROUP_WALK (par rapport au groupe) et passe devant
## les deux autres, de profil (PASSEUR_GROUP_STRIDE blocs) ; on le saisit au
## grand pas entre PASSEUR_GROUP_SHOT_Z et PASSEUR_GROUP_LAST_Z (écart au
## groupe, sur z), à côté des deux autres.
const PASSEUR_GROUP := ["Yuki", "Tom", "Inès"]
const PASSEUR_GROUP_WALK := Vector3(-1.5, 0.0, 9.0)
const PASSEUR_GROUP_STRIDE := Vector3(0.0, 0.0, -10.0)
const PASSEUR_GROUP_SHOT_Z := 4.2
const PASSEUR_GROUP_LAST_Z := 1.6
## Il flâne (fraction de PLAYER_WALK_SPEED) : plus longtemps à côté des autres.
const PASSEUR_GROUP_STROLL := 0.6
## Ombre du soir : soleil bas (21° au-dessus de l'horizon), regard vers le
## sol ; sur une île de sable plate posée en mer (rien autour pour couvrir
## l'ombre) : demi-côté (blocs), écart au radeau.
const PASSEUR_SHADOW_TIME := 0.69
const PASSEUR_SHADOW_PITCH := -0.55
const PASSEUR_SHADOW_ISLAND := 5
const PASSEUR_SHADOW_AWAY := 14.0
## Recul du joueur depuis le centre de l'île (dos au soleil).
const PASSEUR_SHADOW_BACK := 2.0
## Regard tourné de côté par rapport à l'ombre (elle part en biais).
const PASSEUR_SHADOW_TURN := 0.45
## Nage le long du radeau : écart au radeau, longueur, pieds sous le niveau
## de la mer ; caméra (écart, hauteur, avance par rapport au nageur).
const PASSEUR_SWIM_SIDE := 3.5
const PASSEUR_SWIM_LENGTH := 8.0
const PASSEUR_SWIM_DEPTH := 0.8
const PASSEUR_SWIM_VIEW := Vector3(3.5, 2.0, 1.5)
## À la barre, radeau en marche : caméra de côté (à droite, en haut, en arrière
## du siège), point visé (en arrière du siège : la rame), consignes du barreur
## (gaz, barre), durée de la traversée avant la capture (secondes de
## physique, radeau parti à l'arrêt : une quinzaine de blocs, au large),
## passager debout sur le pont (repère du radeau).
const PASSEUR_HELM_VIEW := Vector3(5.0, 1.4, -0.6)
const PASSEUR_HELM_AIM := Vector3(0.0, 0.5, 0.5)
const PASSEUR_HELM_THROTTLE := 1.0
const PASSEUR_HELM_TURN := 0.3
const PASSEUR_HELM_SAIL_TIME := 3.5
const PASSEUR_HELM_PASSENGER := Vector3(0.5, WS.RAFT_DECK_HEIGHT, -1.0)
## Chemin minimal du radeau pendant la traversée (blocs), vérifié.
const PASSEUR_HELM_MIN_TRAVEL := 2.0
## Le radeau avance encore pendant la capture (quelques images) : marge
## (secondes de physique) ajoutée au trajet rejoué par _helm_plan.
const PASSEUR_HELM_SHOT_MARGIN := 0.5
## Eau libre autour de l'arrivée de chaque trajet : anneaux de huit points,
## espacés de PASSEUR_HELM_OPEN_STEP blocs.
const PASSEUR_HELM_OPEN_RINGS := 3
const PASSEUR_HELM_OPEN_STEP := 3.0
## Capture au grand pas : attente minimale, maximale (s), tolérance de phase.
const PASSEUR_STRIDE_MIN := 0.7
const PASSEUR_STRIDE_WAIT := 3.0
const PASSEUR_STRIDE_TOLERANCE := 0.2
## Le carnet à l'écran (jalon 8) : captures, carnet factice (la copie du
## client, remise ensuite comme avant) ; heure du monde affichée dans
## l'en-tête (6e jour) ; découvreur factice d'une contrée ; images avant la
## capture (mise en page).
const CARNET_SHOTS := ["8l_carnet_vide", "8h_carnet_contrees", "8i_carnet_matieres", "8j_carnet_savoir_faire",
	"8k_carnet_voyages", "10u_carnet_betes", "10v_carnet_betes_vide"]
const CARNET_WORLD_TIME := 5.42
const CARNET_OTHER_FINDER := "Tom"
const CARNET_SETTLE_FRAMES := 8
## Mon Passeur et émotes (jalon 8) : trois tenues choisies dans « Mon
## Passeur », un salut vu de loin, une nuit à la lanterne (l'un assis, vu en
## troisième personne, l'autre allongé à regarder les étoiles).
const EMOTE_SHOTS := ["8t_trois_passeurs_perso", "8u_roue_emotes", "8v_emote_saluer", "8w_emotes_nuit"]
const CUSTOM_LOOKS := [
	{"build": "waystone:robuste", "haircut": "waystone:courte", "skin": "waystone:peau_ebene",
		"hair": "waystone:cheveux_noirs", "coat": "waystone:ocre", "scarf": "waystone:marine", "trousers": "waystone:ardoise"},
	{"build": "waystone:fine", "haircut": "waystone:queue", "skin": "waystone:peau_claire",
		"hair": "waystone:cheveux_roux", "coat": "waystone:lagon", "scarf": "waystone:paille", "trousers": "waystone:ecru"},
	{"build": "waystone:moyenne", "haircut": "waystone:bonnet", "skin": "waystone:peau_miel",
		"hair": "waystone:cheveux_blonds", "coat": "waystone:prune", "scarf": "waystone:ciel", "trousers": "waystone:noisette"},
]
const CUSTOM_NAMES := ["Aya", "Bruno", "Maëlle"]
## Les trois, côte à côte face à nous (décalage depuis le joueur, écart).
const CUSTOM_AT := Vector3(3.6, 0.0, 0.9)
const CUSTOM_GAP := 1.25
const CUSTOM_TURN := 0.35
## Frames d'attente du panneau « Mon Passeur » (aperçu rendu, qui tourne).
const APPEARANCE_PANEL_FRAMES := 90
## Où pointe la roue (vers la première part, Saluer).
const WHEEL_POINT := Vector2(30.0, -120.0)
## Salut vu de loin : où (depuis le joueur), à quel moment de l'émote.
const WAVE_AT := Vector3(8.0, 0.0, 6.5)
const WAVE_SHOT_T := 0.95
## Nuit : la lanterne et l'ami allongé (depuis le joueur), sa direction.
const NIGHT_LANTERN_AT := Vector3(1.6, 0.0, -1.4)
const NIGHT_FRIEND_AT := Vector3(2.4, 0.0, 1.0)
const NIGHT_FRIEND_YAW := 0.3
const NIGHT_PITCH := -0.3
const NIGHT_SHOT_TIME := 0.93
## Souvenirs (jalon 9) : cinq Passeurs côte à côte, chacun avec le sien
## (milieu du rang depuis le joueur, qui le regarde : à droite des branches
## qui pendent à gauche de 8t ; rang face à lui, écart, tour vers nous) ; « Mon Passeur » avec
## trois souvenirs rapportés, le chapeau de paille porté sur un bonnet.
const SOUVENIR_SHOTS := ["9w_souvenirs", "9x_mon_passeur_souvenir"]
const SOUVENIR_NAMES := ["Aya", "Bruno", "Maëlle", "Tom", "Inès"]
const SOUVENIR_AT := Vector3(3.2, 0.0, 1.5)
const SOUVENIR_GAP := 0.9
const SOUVENIR_TURN := 0.2
## Tenue de chacun (index de CUSTOM_LOOKS) : son souvenir s'y détache (gland
## sur le prune, plume sur des cheveux roux, mousse sur l'écharpe marine…).
const SOUVENIR_LOOK_OF := [2, 1, 0, 1, 2]
const SOUVENIR_OWNED := [WS.SOUVENIR_ACORN, WS.SOUVENIR_STRAW_HAT, WS.SOUVENIR_SHELL_NECKLACE]
const PASSEUR_SHOTS := ["7a_passeur_marche", "7b_passeur_nage", "7c_passeur_barre", "7d_passeur_creuse",
	"7e_passeur_bloc_en_main", "7f_ombre_du_soir", "7g_trois_passeurs"]

var _seed := 123456789
var _out := "user://captures"
var _time := DAY_TIME
## Captures demandées par --only (vide : toutes).
var _only := PackedStringArray()
var _game: Node
## Vérifications échouées (le script se termine alors avec le code 1).
var _failures := 0
## Dernière capture prise.
var _last_shot: Image
## Vrai tant qu'un joueur simulé marche (_walk_remote).
var _walking := false
## Vrai tant que le radeau de la capture 7c avance (_sail).
var _sailing := false
## Arrivée de Léa (1c), refaite avant les captures des caméras : elle y est
## quelles que soient les captures prises avant (--only), à la même place.
var _lea_entry := {}
## Où le radeau a été appelé (1d) ; null sans eau. Il y est rappelé avant
## 8n : 7c l'a déplacé, ou pas (--only).
var _raft_water: Variant = null


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = arg.trim_prefix("--seed=").to_int()
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
		elif arg.begins_with("--time="):
			_time = DayCycle.sanitize(arg.trim_prefix("--time=").to_float(), DAY_TIME)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("Session").profile = CAPTURE_PROFILE
	_remove_capture_profile()
	_remove_world() # captures reproductibles : on repart d'un monde neuf
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_VOYAGE))
	var session: Node = root.get_node("Session")
	# Même Passeur d'une capture à l'autre (pseudo par défaut tiré au hasard
	# sinon) : manteau de lin sur peau claire, le cas où la main se fondrait
	# dans la manche. Pas enregistré dans le profil. Avant le menu, qui le montre.
	if not session.has_appearance():
		session._nickname = CAPTURE_NICKNAME
	# Jalon 8 : le menu principal seul (scène Control), nouveau monde : le
	# choix des règles (Balade, Voyage) est visible.
	if _wants(["8a_menu_regles"]):
		var menu: Control = load("res://scenes/main.tscn").instantiate()
		root.add_child(menu)
		var name_edit: LineEdit = menu.get_node("%WorldName")
		name_edit.text = WORLD
		name_edit.text_changed.emit(WORLD)
		await _settle(MENU_SETTLE_FRAMES)
		await _shot_ui("8a_menu_regles")
		menu.free()
	if _wants(["0a_menu_touches"]):
		var menu: Control = load("res://scenes/main.tscn").instantiate()
		root.add_child(menu)
		await _settle(MENU_SETTLE_FRAMES)
		menu.open_keys()
		await _settle(MENU_SETTLE_FRAMES)
		await _shot_ui("0a_menu_touches")
		menu.free()
	# Mon Passeur : le panneau ouvert depuis le menu, l'aperçu qui tourne.
	if _wants(["8s_mon_passeur"]):
		var menu: Control = load("res://scenes/main.tscn").instantiate()
		root.add_child(menu)
		await _settle(MENU_SETTLE_FRAMES)
		var panel: AppearancePanel = menu.appearance_panel
		panel.open(CUSTOM_LOOKS[1], CUSTOM_NAMES[1])
		await _settle(APPEARANCE_PANEL_FRAMES)
		await _shot_ui("8s_mon_passeur")
		menu.free()
	if _wants(["9x_mon_passeur_souvenir"]):
		var menu: Control = load("res://scenes/main.tscn").instantiate()
		root.add_child(menu)
		await _settle(MENU_SETTLE_FRAMES)
		var panel: AppearancePanel = menu.appearance_panel
		var look: Dictionary = CUSTOM_LOOKS[2].duplicate()
		look["souvenir"] = WS.SOUVENIR_STRAW_HAT
		panel.open(look, CUSTOM_NAMES[2], SOUVENIR_OWNED)
		await _settle(APPEARANCE_PANEL_FRAMES)
		await _shot_ui("9x_mon_passeur_souvenir")
		menu.free()
	session.start_solo(WORLD, _seed)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_game = game
	root.add_child(game)
	game.server.animal_keeper.frozen = true # voir ANIMAL_SHOTS
	while game.local_player == null:
		await process_frame
	var player: Player = game.local_player
	var cam: Camera3D = player.camera
	while player.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	# Vue subjective et bras visibles, quel que soit le profil (non retenu) :
	# les captures restent comparables d'une machine à l'autre.
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(true)
	# Pistes et annonces du carnet masquées, sauf dans leurs captures
	# (préférence non retenue) : les autres restent comparables d'un jalon à
	# l'autre.
	game.hud.set_pistes_shown(false)
	game.hud.carnet_notices_shown = false
	game.hud.learning_shown = false # aide à apprendre : ses captures seulement
	await _settle_for(["1_sol_vue_joueur"], 120)
	await _shot("1_sol_vue_joueur")
	if _wants(PISTE_SHOTS):
		await _piste_shots(game, player)
	if _wants(LEARN_SHOTS):
		await _learn_shots(game, player)
	# Jalon 8 : la carte de l'aube (le 3e jour se lève), puis la ligne du
	# jour seule l'après-midi. Les captures suivantes reprennent leur heure.
	if _wants(["8c_aube_jour", "8b_jour_hud"]):
		# Le large d'abord (îlots au loin) : la carte de l'aube n'attend pas.
		await _wait_horizon(game.world, player.head.global_position)
		game.server.set_world_time(DAWN_SHOT_TIME)
		var waited := 0
		while (game.hud._dawn_card.modulate.a < 0.99 or not game.hud._dawn_card.visible) and waited < DAWN_CARD_MAX_FRAMES:
			await process_frame
			waited += 1
		if game.hud.dawn_card_text() == "":
			_failures += 1
			push_error("8c_aube_jour : pas de carte de l'aube")
		elif _wants(["8c_aube_jour"]):
			await _shot_ui("8c_aube_jour")
		while game.hud.dawn_card_text() != "" and waited < 2 * DAWN_CARD_MAX_FRAMES:
			await process_frame
			waited += 1
		await _shot("8b_jour_hud", DAY_LINE_SHOT_TIME)
	if _wants(ANIMAL_SHOTS + TOUCH_SHOTS):
		await _animal_shots(game, player)
	if _wants(BEAST_SHOTS):
		await _beast_shots(game, player)
	# --only : rien d'autre à prendre, le reste du monde n'est pas préparé.
	if _only_among(ANIMAL_SHOTS + TOUCH_SHOTS + BEAST_SHOTS + LEARN_SHOTS + RAFT_SHOTS + PASSAGE_SHOTS + HELD_SHOTS + ["0a_menu_touches", "8a_menu_regles"]):
		if _wants(RAFT_SHOTS):
			await _raft_shots(game, player)
		if _wants(PASSAGE_SHOTS):
			await _passage_shots(game, player)
		if _wants(HELD_SHOTS):
			await _held_shots(game, player)
		game.free()
		_finish()
		return

	# Jalon 2 : construire un petit mur devant le joueur, en passant par le
	# serveur, puis viser un bloc (contour + barre de blocs visibles).
	var server: GameServer = game.server
	var me := WS.SERVER_PEER_ID
	server.get_player(me).inventory.add(Blocks.STONE, 30)
	server.get_player(me).inventory.add(Blocks.SAND, 12)
	var base := Vector3i(player.global_position.floor())
	var forward := Vector3i(0, 0, -3) # la caméra regarde vers -Z
	for dx in range(-2, 3):
		for dy in range(0, 3):
			var pos := base + forward + Vector3i(dx, dy, 0)
			while game.world.get_block(pos + Vector3i.DOWN) == Blocks.AIR and pos.y > 1:
				pos += Vector3i.DOWN
			server.handle_place(me, pos, Blocks.STONE if dy < 2 else Blocks.SAND)
	server.handle_break(me, base + forward + Vector3i(0, 1, 0)) # une fenêtre
	player.head.rotation.x = -0.12
	player.interaction.select_slot(player.interaction.hotbar.slots.find(Blocks.STONE))
	await _settle_for(["1b_construction"], 90)
	await _shot("1b_construction")

	# Jalon 3 : un autre joueur (simulé), en face, avec son pseudo.
	player.rotate_y(-PI / 2.0) # regarde vers +X
	var other_pos := player.global_position + Vector3(4.5, 0, 0.6)
	other_pos.y = game.world.shape.surface_height(floori(other_pos.x), floori(other_pos.z)) + 1
	_lea_entry = {"id": 42, "nickname": "Léa", "state": [42, other_pos, PI / 2.0 + 0.3, 0.15]} # tournée vers nous
	game.receive_player_joined(_lea_entry)
	player.head.rotation.x = -0.1
	await _settle_for(["1c_autre_joueur"], 30)
	await _shot("1c_autre_joueur")
	player.rotate_y(PI / 2.0)

	# Jalon 4 : le radeau, appelé sur l'eau la plus proche, vu de derrière.
	var land_pos := player.global_position
	var water: Variant = server.vehicles.find_open_water(land_pos, 6.0)
	_raft_water = water
	if water != null:
		player.flying = true
		_place(server, player, water + RAFT_VIEW_OFFSET)
		server.handle_summon_raft(me, water, 0.0)
		player.head.rotation.x = -0.45
		await _settle_for(["1d_radeau"], 240)
		await _shot("1d_radeau")
		# À la barre : vue depuis le siège, consignes de pilotage affichées.
		var raft: Raft = game.rafts.values()[0]
		player.flying = false
		_place(server, player, raft.seat_global_position())
		server.handle_drive(me, raft.raft_id)
		player.head.rotation.x = -0.3
		await _settle_for(["1e_a_la_barre"], 60)
		await _shot("1e_a_la_barre")
		server.request_stop_driving.rpc_id(me, false)
		await _settle(5)
		player.flying = true
		# Sous la surface, devant le radeau : l'eau vue de dessous (nage).
		if _wants(["1e_sous_l_eau"]):
			var eye := Vector3.INF
			for k in range(UNDERWATER_EYE_MIN, UNDERWATER_EYE_MAX + 1):
				var e := raft.global_position + Vector3(0, 0, -k)
				e.y = WS.SEA_LEVEL - UNDERWATER_EYE_DEPTH
				var cell := Vector3i(e.floor())
				if game.world.get_block(cell) == Blocks.WATER and game.world.get_block(cell + Vector3i.DOWN) == Blocks.WATER:
					eye = e
					break
			if eye.is_finite():
				_place(server, player, eye - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0))
				var d := raft.global_position - eye
				player.rotation.y = atan2(-d.x, -d.z)
				player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
				await _settle(60)
				await _shot("1e_sous_l_eau")
			else:
				push_warning("pas assez d'eau devant le radeau : pas de capture sous l'eau")
		_place(server, player, land_pos)
		player.flying = false
		await _settle(30)
	else:
		push_warning("pas d'eau près du point d'apparition : pas de capture du radeau")

	# Jalon 5 : un totem derrière le joueur fonde une base ; on se retourne
	# pour le viser (nom de la base, aide « E : gérer la base »), puis la carte.
	# Pas de base près du point de départ : on s'en éloigne jusqu'à la terre.
	var shape: WorldShape = game.world.shape
	var tx := floori(server.spawn_point.x) + WS.BASE_ZONE_HALF + WS.BASE_SPAWN_CLEARANCE + 1
	var tz := floori(server.spawn_point.z)
	# Ni sur l'eau, ni là où le serveur refuserait le totem (zone d'une pierre
	# de chemin).
	while shape.surface_height(tx, tz) <= WS.SEA_LEVEL + 1 or shape.surface_height(tx, tz - 4) <= WS.SEA_LEVEL + 1 \
			or server.bases.creation_refusal(server.get_player(me), Vector3i(tx, shape.surface_height(tx, tz), tz)) != "":
		tx += 1
	player.flying = true
	_place(server, player, Vector3(tx + 0.5, shape.surface_height(tx, tz - 4) + 1.0, tz - 3.5))
	player.flying = false
	await _settle(30)
	var totem := Vector3i(tx, shape.surface_height(tx, tz), tz)
	while game.world.get_block(totem) != Blocks.AIR:
		totem += Vector3i.UP
	var totem_refusal := server.handle_place(me, totem, Blocks.TOTEM)
	if totem_refusal != "":
		push_warning("1f_base : totem refusé en %s (%s)" % [totem, totem_refusal])
	player.rotation.y = PI # regarde vers +Z
	player.head.rotation.x = -0.08
	await _settle_for(["1f_base"], 90)
	await _shot("1f_base")
	if _wants(["1g_carte"]):
		game.hud.set_map_visible(true)
		while not game.hud.map_view.is_ready():
			await process_frame
		await _settle(10)
		await _shot("1g_carte")
		game.hud.set_map_visible(false)

	# Jalon 6 : le sac (Tab), avec des ressources de plusieurs biomes ; la
	# mousse luisante survolée dit où la trouver.
	var sp: ServerPlayer = server.get_player(me)
	for id: int in [Blocks.LOG, Blocks.CLAY, Blocks.GLOWMOSS, Blocks.COAL_ORE, Blocks.MUD, Blocks.LEAVES,
			Blocks.PLANKS, Blocks.SNOW, Blocks.DIRT, Blocks.GRASS]:
		sp.inventory.add(id, 3 + id)
	server._send_inventory(sp)
	player.interaction.select_slot(5)
	game.hud.open_bag()
	game.hud.bag_panel.hover(Blocks.GLOWMOSS)
	await _settle_for(["1h_sac"], 10)
	await _shot("1h_sac")
	game.hud.bag_panel.close_bag()
	if _wants(CARNET_SHOTS):
		await _carnet_shots(game)

	# Jalon 6 : artisanat. On fabrique (par le serveur) un établi, un feu de
	# camp et une lanterne, on les pose devant le totem, puis le sac montre la
	# colonne Fabrication près de l'établi.
	sp.inventory.add(Blocks.LOG, 6)
	sp.inventory.add(Blocks.STONE, 3)
	sp.inventory.add(Blocks.SAND, 3)
	sp.inventory.add(Blocks.COAL_ORE, 1)
	sp.inventory.add(Blocks.GLOWMOSS, 1)
	for step: Array in [["planks", 2], ["workbench", 1], ["campfire", 1]]:
		server.handle_craft(me, step[0], step[1])
	var bench := _ground_cell(game.world, Vector2i(totem.x - 2, totem.z - 1))
	server.handle_place(me, bench, Blocks.WORKBENCH)
	for step: Array in [["glass", 1], ["lantern", 1]]:
		server.handle_craft(me, step[0], step[1])
	server.handle_place(me, _ground_cell(game.world, Vector2i(totem.x + 2, totem.z - 1)), Blocks.CAMPFIRE)
	server.handle_place(me, bench + Vector3i.UP, Blocks.LANTERN)
	player.interaction.select_slot(0)
	game.hud.open_bag()
	await _settle_for(["1i_fabrication"], 10)
	await _shot("1i_fabrication")
	game.hud.bag_panel.close_bag()
	if _wants(ITEM_SHOTS):
		await _item_shots(game)
	if _wants(TOOL_SHOTS):
		await _tool_shots(game, player)
	# Les blocs fabriqués, posés devant le totem, vus d'un peu plus loin.
	player.flying = true
	_place(server, player, Vector3(tx + 0.5, shape.surface_height(tx, tz - 7) + 2.0, tz - 6.5))
	player.head.rotation.x = -0.3
	await _settle_for(["1j_blocs_fabriques", "1l_crepuscule", "1m_nuit"], 60)
	await _shot("1j_blocs_fabriques")
	# Les mêmes au crépuscule puis de nuit : le totem, le feu de camp et la
	# lanterne éclairent, la nuit reste claire.
	await _shot("1l_crepuscule", DUSK_TIME)
	await _shot("1m_nuit", NIGHT_TIME)
	# Loin de tout établi : les recettes à l'établi le disent.
	var here := player.global_position
	_place(server, player, Vector3(tx + 40.5, shape.surface_height(tx + 40, tz) + 3.0, tz + 0.5))
	await _settle(5)
	game.hud.open_bag()
	await _settle_for(["1k_fabrication_sans_etabli"], 10)
	await _shot("1k_fabrication_sans_etabli")
	game.hud.bag_panel.close_bag()
	# Jalon 7 : murs des blocs à motif (planches, briques, pierre taillée,
	# verre, tronc, charbon, feuillage), pour juger leur motif et la grille des
	# blocs. Le joueur se déplace près de chaque colonne (portée du serveur).
	# Tout est remis comme avant (regard, inventaire, barre, monde) : les
	# captures suivantes restent celles des séries précédentes.
	if _wants(["1n_murs_fabriques"]):
		var yaw := player.rotation.y
		var pitch := player.head.rotation.x
		var inventory := sp.inventory.to_save()
		var bar := player.interaction.hotbar.slots.duplicate()
		var wall := await _build_pattern_wall(server, player, Vector2i(tx + 40, tz))
		await _settle_for(["1n_murs_fabriques"], 60)
		await _shot("1n_murs_fabriques")
		_remove_pattern_wall(server, player, wall)
		sp.inventory.load_dict(inventory)
		server._send_inventory(sp)
		player.interaction.hotbar.slots = bar
		player.interaction.hotbar_changed.emit()
		player.rotation.y = yaw
		player.head.rotation.x = pitch
	# Sauvegardes sûres : blocs d'une version plus récente ou d'un pack absent,
	# gardés avec leur id d'origine et montrés en caisses fantômes ; casser
	# est refusé, avec l'explication. Tout est remis comme avant.
	if _wants(["1o_blocs_inconnus"]):
		var yaw := player.rotation.y
		var pitch := player.head.rotation.x
		var columns := []
		for id: int in UNKNOWN_SHOT_IDS:
			var column := []
			column.resize(UNKNOWN_SHOT_HEIGHT)
			column.fill(id)
			columns.append(column)
		var ghosts := _build_block_columns(player, Vector2i(tx + UNKNOWN_SHOT_SHIFT, tz), columns)
		await _settle_for(["1o_blocs_inconnus"], 60)
		server.handle_break(WS.SERVER_PEER_ID, ghosts[2])
		await _settle_for(["1o_blocs_inconnus"], UNKNOWN_SHOT_MESSAGE_FRAMES)
		await _shot("1o_blocs_inconnus")
		_clear_block_columns(ghosts, columns)
		player.rotation.y = yaw
		player.head.rotation.x = pitch
	# Pierres de chemin (jalon 9) : les cinq blocs, une prise par style.
	if _wants(WAYSTONE_BLOCK_SHOTS):
		var yaw := player.rotation.y
		var pitch := player.head.rotation.x
		var stones := _build_block_columns(player, Vector2i(tx + UNKNOWN_SHOT_SHIFT, tz), WAYSTONE_SHOT_COLUMNS)
		var shot_name: String = WAYSTONE_BLOCK_SHOTS[0 if VisualSettings.midpoly() else 1]
		await _settle_for([shot_name], 60)
		server.handle_break(WS.SERVER_PEER_ID, stones[1] + Vector3i.UP)
		await _settle_for([shot_name], UNKNOWN_SHOT_MESSAGE_FRAMES)
		await _shot(shot_name)
		_clear_block_columns(stones, WAYSTONE_SHOT_COLUMNS)
		player.rotation.y = yaw
		player.head.rotation.x = pitch
	# Blocs faits avec les présents des bêtes (jalon 10) ; blocs du jalon 11.
	for wall: Array in [[GIFT_BLOCKS_SHOT, GIFT_BLOCKS_COLUMNS], [JALON_11_BLOCKS_SHOT, JALON_11_BLOCKS_COLUMNS]]:
		if not _wants([wall[0]]):
			continue
		var yaw := player.rotation.y
		var pitch := player.head.rotation.x
		var feet := _build_block_columns(player, Vector2i(tx + UNKNOWN_SHOT_SHIFT, tz), wall[1])
		_look_at(player, Vector3(feet[feet.size() / 2]) + Vector3(0.5, 0.0, 0.5))
		await _settle(60)
		await _shot(wall[0])
		_clear_block_columns(feet, wall[1])
		player.rotation.y = yaw
		player.head.rotation.x = pitch
	# Pierres posées par le serveur : toujours (même avec --only), car 9f et
	# 9q en rallument deux, qui le restent (leurs rayons se voient dans les
	# captures de nuit suivantes) ; regard, inventaire et barre remis comme
	# avant, rien de visé (pas d'aide d'une pierre restée en vue).
	var waystone_yaw := player.rotation.y
	var waystone_pitch := player.head.rotation.x
	var waystone_inventory := sp.inventory.to_save()
	var waystone_bar := player.interaction.hotbar.slots.duplicate()
	await _waystone_shots(game, player)
	if _wants(WAYSTONE_CARNET_SHOTS):
		await _waystone_carnet_shots(game, player)
	await _waystone_display_shots(game, player)
	_place(server, player, here)
	player.flying = false
	player.rotation.y = waystone_yaw
	player.head.rotation.x = waystone_pitch
	sp.inventory.load_dict(waystone_inventory)
	server._send_inventory(sp)
	player.interaction.hotbar.slots = waystone_bar
	player.interaction.hotbar_changed.emit()
	player.interaction.target = null
	player.interaction.target_place = null
	game.hud.clear_notifications()
	player.rotate_y(PI)

	# Vue du haut, en regardant vers le bas, puis vue lointaine.
	player.flying = true
	player.set_physics_process(false)
	player.interaction.set_physics_process(false)
	player.global_position += Vector3(0, 40, 0)
	player.head.rotation.x = -0.6
	await _settle_for(["2_vue_aerienne"], 240)
	await _shot("2_vue_aerienne")

	player.rotate_y(PI)
	await _settle_for(["3_vue_aerienne_retour"], 120)
	await _shot("3_vue_aerienne_retour")

	# Vers un bord du monde : océan profond, brume qui s'épaissit.
	var spawn := player.global_position
	player.global_position = Vector3(WS.EDGE_FALLOFF / 2.0, WS.SEA_LEVEL + 20, spawn.z)
	player.rotation.y = PI / 2.0 # regarde vers -X (le bord)
	player.head.rotation.x = -0.25
	await _settle_for(["4_bord_du_monde"], 400)
	await _shot("4_bord_du_monde")

	# Jalon 6 : une vue par biome (le plus proche du point de départ), et un îlot.
	for b in Biomes.LAND:
		# Montagne : on vise un sommet enneigé.
		var target := _find_biome(shape, spawn, func(col: Vector3i, _c: float) -> bool: return col.z == Blocks.SNOW, 0) \
			if b == Biomes.MOUNTAINS \
			else _find_biome(shape, spawn, func(col: Vector3i, _c: float) -> bool: return col.y == b, 16)
		if target == Vector2i(-1, -1):
			push_warning("biome %s introuvable" % Biomes.get_display_name(b))
			continue
		var biome_shot := "5_biome_%s" % Biomes.DEFS[b]["key"]
		if _wants([biome_shot]):
			await _view(game, shape, target, 22.0 if b != Biomes.MOUNTAINS else 45.0)
			await _shot(biome_shot)
	var islet := _find_biome(shape, spawn, func(col: Vector3i, c: float) -> bool:
		return c < WS.COAST_START and col.x > WS.SEA_LEVEL + 2, 0)
	if islet != Vector2i(-1, -1) and _wants(["5_ilot"]):
		await _view(game, shape, islet, 26.0)
		await _shot("5_ilot")
	# Le marais de nuit : la mousse luisante brille.
	var marsh := _find_biome(shape, spawn, func(col: Vector3i, _c: float) -> bool: return col.z == Blocks.GLOWMOSS, 0)
	if marsh != Vector2i(-1, -1) and _wants(["5_marais_nuit"]):
		await _view(game, shape, marsh, 16.0)
		await _shot("5_marais_nuit", NIGHT_TIME)
	# La boue (le sol le plus sombre) de près, de jour, au crépuscule et de
	# nuit : elle doit rester lisible (luminance au moins
	# SkyController.night_min_luminance()), crépuscule compris.
	var mud: Variant = _find_mud_patch(shape, spawn)
	if mud != null and _wants(["5_boue_jour", "5_boue_crepuscule", "5_boue_nuit"]):
		var m: Vector2i = mud
		var mh := float(shape.surface_height(m.x, m.y))
		var top := Vector3(m.x + 0.5, mh, m.y + 0.5)
		await _look(game, top + Vector3(0, WS.PLAYER_EYE_HEIGHT + MUD_EYE_HEIGHT, MUD_EYE_BACK), top)
		# Toujours prise (même avec --only) : elle met l'heure du jour avant
		# celles du crépuscule et de la nuit, comme dans la série complète.
		await _shot("5_boue_jour", -1.0, true)
		print("  boue de jour : luminance %.3f" % _ground_luminance())
		var min_lum := SkyController.night_min_luminance()
		for dark: Array in [["5_boue_crepuscule", DUSK_TIME], ["5_boue_nuit", NIGHT_TIME]]:
			await _shot(dark[0], dark[1], true)
			var lum := _ground_luminance()
			print("  %s : luminance %.3f (minimum %.3f)" % [dark[0], lum, min_lum])
			if lum < min_lum:
				_failures += 1
				push_error("%s trop sombre : luminance %.3f (minimum %.3f)" % [dark[0], lum, min_lum])
	elif mud == null:
		push_warning("pas de boue près du point de départ")

	# Jalon 6 : arbres de près, au-dessus des couronnes, et charbon sur une falaise.
	var grove := _find_biome(shape, spawn, func(col: Vector3i, _c: float) -> bool: return col.y == Biomes.FOREST, 24)
	if grove != Vector2i(-1, -1) and _wants(["6_foret_arbres"]):
		var gh := shape.surface_height(grove.x, grove.y)
		var eye := Vector3(grove.x + 0.5, gh + WS.TREE_TRUNK_MAX + 5.0, grove.y + 14.5)
		await _look(game, eye, Vector3(grove.x + 0.5, gh + 2.0, grove.y + 0.5))
		await _shot("6_foret_arbres")
	var coal: Variant = _find_coal_face(shape, spawn) if _wants(["6_montagne_charbon"]) else null
	if coal != null:
		var face: Vector3i = coal[0]
		var dir: Vector3i = coal[1]
		var target := Vector3(face) + Vector3(0.5, 0.5, 0.5)
		var eye := target + Vector3(dir) * 7.0 + Vector3(0, 2.0, 0)
		# Recule dans l'air libre : pas de caméra dans la roche.
		while game.world.shape.block_at(floori(eye.x), floori(eye.y), floori(eye.z)) != Blocks.AIR \
				or game.world.shape.block_at(floori(eye.x), floori(eye.y) + 1, floori(eye.z)) != Blocks.AIR:
			eye.y += 1.0
		await _look(game, eye, target)
		await _shot("6_montagne_charbon")
	elif _wants(["6_montagne_charbon"]):
		push_warning("pas de charbon visible près du point de départ")

	if _wants(PASSEUR_SHOTS):
		await _passeur_shots(game, land_pos)
	if _wants(EMOTE_SHOTS + ["9w_souvenirs"]):
		await _emote_shots(game, land_pos)
	if _wants(CAMERA_SHOTS):
		await _camera_shots(game, land_pos)
	if _wants(MOTHER_SHOTS):
		await _mother_shots(game, player)
	if _wants(BEAST_LATE_SHOTS):
		await _beast_late_shots(game, player)
		if _wants([FOLLOW_SHOT]):
			await _follow_shot(game, player)
	if _wants(RAFT_SHOTS):
		await _raft_shots(game, player)
	if _wants(PASSAGE_SHOTS):
		await _passage_shots(game, player)
	if _wants(HELD_SHOTS):
		await _held_shots(game, player)

	game.free() # sauvegarde à la sortie, puis on efface le monde de test
	_remove_world()
	if _wants(["8d_vol_refuse"] + BODY_SHOTS + APPETITE_SHOTS):
		await _voyage_shots(session)
	_finish()


func _finish() -> void:
	_remove_world()
	_remove_capture_profile()
	print("Captures enregistrées dans ", ProjectSettings.globalize_path(_out))
	quit(1 if _failures > 0 else 0)


# --- Le radeau qui devient une maison (jalon 11) ---------------------------------

## Une maison à bord : pont de 7 × 11, cabane au toit en pente, vitres, couchette et
## lanterne dedans, établi, feu et lanterne derrière, voile devant.
static func raft_home() -> Dictionary:
	var out := Raft.make_structure().get_blocks().duplicate()
	for x in range(-2, 5):
		for z in range(-4, 7):
			out[Vector3i(x, 0, z)] = Blocks.PLANKS
	for x in range(-1, 4):
		var roof: int = [3, 4, 5, 4, 3][x + 1]
		for z in range(0, 4):
			out[Vector3i(x, roof, z)] = Blocks.PLANKS
			if x in [-1, 3] or z in [0, 3]:
				for y in range(1, roof):
					out[Vector3i(x, y, z)] = Blocks.PLANKS
	for y in [1, 2]:
		out.erase(Vector3i(1, y, 3)) # la porte, vers la barre
	for c: Vector3i in [Vector3i(-1, 2, 1), Vector3i(-1, 2, 2), Vector3i(3, 2, 1), Vector3i(3, 2, 2), Vector3i(1, 2, 0)]:
		out[c] = Blocks.GLASS
	out[Vector3i(0, 1, 1)] = Blocks.BUNK
	out[Vector3i(1, 4, 1)] = Blocks.LANTERN
	out[Vector3i(-2, 1, 5)] = Blocks.WORKBENCH
	out[Vector3i(4, 1, 5)] = Blocks.CAMPFIRE
	out[Vector3i(-2, 1, -4)] = Blocks.LANTERN
	out[Vector3i(1, 1, -2)] = Blocks.SAIL
	return out


func _raft_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var me := WS.SERVER_PEER_ID
	var water: Variant = server.vehicles.find_open_water(player.global_position, RAFT_SHOTS_RUN)
	if water == null:
		push_warning("pas de large près du départ : pas de captures du radeau")
		return
	player.flying = true
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(false)
	_place(server, player, water + RAFT_VIEW_OFFSET)
	server.handle_summon_raft(me, water, 0.0)
	await _settle(3)
	var raft: Raft = game.rafts.values()[0]
	var data := server.vehicles.get_raft(raft.raft_id)
	await _wait_horizon(game.world, player.head.global_position)
	await _raft_shot("11a1_radeau_origine", raft, Vector3(5.5, 3.6, 5.5), Vector3(0.0, 0.8, 0.0))
	if _wants(["11a2_contour_pose"]):
		# Debout au bord, des planches en main, le regard sur l'eau juste devant.
		server.get_player(me).inventory.add(Blocks.PLANKS, 30)
		server._send_inventory(server.get_player(me))
		player.interaction.select_slot(0)
		player.interaction.assign_to_selected(Blocks.PLANKS)
		await _raft_shot("11a2_contour_pose", raft, Vector3(0.0, 1.0 + WS.PLAYER_EYE_HEIGHT, 1.2), Vector3(2.0, 1.0, 1.0))
	server.vehicles.set_structure(data, BlockStructure.from_blocks(raft_home()))
	game.receive_vehicle_placed(data.state(), server._vehicle_info(data))
	var waited := 0
	while not raft.is_drawn() and waited < HORIZON_LOAD_MAX_FRAMES:
		await process_frame
		waited += 1
	await _raft_shot("11a3_maison_a_bord", raft, Vector3(8.0, 4.2, 9.0), Vector3(0.0, 1.9, 0.5))
	await _raft_shot("11a3_maison_dedans", raft, Vector3(0.6, 2.62, 1.35), Vector3(-0.9, 1.5, -0.6))
	await _raft_shot("11a4_maison_nuit", raft, Vector3(-8.0, 3.2, 8.0), Vector3(0.0, 1.8, 0.5), NIGHT_TIME)
	if _wants(["11a5_voile_gonflee", "11a5_voile_de_travers"]):
		server.set_world_time(RAFT_SHOTS_TIME)
		data.driver_peer = 43
		for side: Array in [["11a5_voile_gonflee", 0.0], ["11a5_voile_de_travers", PI / 2.0]]:
			if not _wants([side[0]]):
				continue
			var wind := Wind.at(server.world.shape.world_seed, RAFT_SHOTS_TIME)
			data.yaw = wrapf(atan2(-wind.x, -wind.y) + side[1], -PI, PI)
			# Ce que la voile donne, la rame l'enlève : il tient sa place sous l'œil.
			data.max_speed = -Wind.sail_boost(data.shape.sails, Wind.favor(wind, data.yaw))
			var seat := Raft.transform_at(data.position, data.yaw) * data.shape.seat
			game.receive_player_joined({"id": 43, "nickname": "Léa", "state": [43, seat, data.yaw, -0.05, Blocks.AIR, raft.raft_id, data.shape.seat]})
			_sailing = true
			_hold_helm(server.vehicles, 43, Vector2(1.0, 0.0))
			await _settle(RAFT_SHOTS_SAIL_FRAMES)
			await _raft_shot(side[0], raft, Vector3(8.5, 3.4, -5.5), Vector3(0.0, 2.2, 0.0), RAFT_SHOTS_TIME)
			_sailing = false
			await _settle(2)
			game.receive_player_left(43)
		data.driver_peer = 0
		data.max_speed = WS.RAFT_SPEED
	if _wants(["11a6_carte_radeau"]):
		game.receive_vehicle_placed([RAFT_SHOTS_FAR, raft.global_position + RAFT_SHOTS_OTHER, 1.1, 0, 1, 0],
			{"kind": VehicleSave.KIND_RAFT, "owner_name": "Léa"})
		game.hud.set_map_visible(true)
		while not game.hud.map_view.is_ready():
			await process_frame
		await _settle(10)
		await _shot_ui("11a6_carte_radeau")
		game.hud.set_map_visible(false)


## Capture `shot_name` prise de `eye` vers `at`, dans le repère du radeau.
func _raft_shot(shot_name: String, raft: Raft, eye: Vector3, at: Vector3, t := RAFT_SHOTS_TIME) -> void:
	if not _wants([shot_name]):
		return
	var player: Player = _game.local_player
	_aim(_game.server, player, raft.global_transform * eye, raft.global_transform * at)
	await _settle(SKY_SETTLE_FRAMES)
	await _shot(shot_name, t)


# --- Les pierres de passage (jalon 11) --------------------------------------------

func _passage_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var hud: Hud = game.hud
	var me := server.get_player(WS.SERVER_PEER_ID)
	var mother := server.waystone_keeper.state.mother
	var bag := me.inventory.to_save()
	player.flying = true
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(false)
	var homes := _passage_homes(server, me)
	if homes.size() < PASSAGE_SHOTS_HOMES.size():
		_failures += 1
		push_error("11b : pas la place de %d bases près du départ" % PASSAGE_SHOTS_HOMES.size())
		return
	var stone := homes[0]
	_place(server, player, Vector3(stone) + Vector3(0.5, 0.5, 3.0))
	await _wait_horizon(game.world, player.head.global_position)
	if _wants(["11b1_recette"]):
		_place(server, player, Vector3(stone) + Vector3(2.0, 0.5, 1.2)) # le totem tient lieu d'établi
		me.inventory.load_dict({"waystone:cut_stone": 8, "waystone:glowmoss": 4, "waystone:glass": 1, "waystone:clay": 4, "waystone:log": 6, "waystone:planks": 12})
		server._send_inventory(me)
		var was_lit := mother.lit
		mother.lit = false # après 9r, elle brûle déjà
		game.receive_mother(mother.to_network(), "")
		hud.bag_panel.wanted = Hud.PASSAGE_RECIPE # comme quand la piste la demande
		hud.bag_panel.open_bag()
		await _settle(30)
		await _shot("11b1_recette", PASSAGE_SHOTS_TIME)
		hud.bag_panel.close_bag()
		mother.lit = was_lit
		game.receive_mother(mother.to_network(), "")
	hud.clear_notifications()
	player.interaction.select_slot(Hotbar.TOTEM_SLOT - 1) # rien en main devant la vasque
	await _passage_shot("11b2_pierre_passage_repos", stone, PASSAGE_SHOTS_TIME)
	for home: Vector3i in homes.slice(1):
		server._set_block(home, Blocks.PASSAGE_STONE)
	await _passage_shot("11b2_pierre_passage", stone, PASSAGE_SHOTS_TIME)
	await _passage_shot("11b5_nuit", stone, NIGHT_TIME)
	if _wants(["11b3_ou_aller"]):
		hud.open_places(stone)
		await _settle(20)
		await _shot("11b3_ou_aller", PASSAGE_SHOTS_TIME)
		hud.travel_panel.close_panel()
	if _wants(["11b7_carte"]):
		hud.set_map_visible(true)
		while not hud.map_view.is_ready():
			await process_frame
		await _settle(10)
		await _shot("11b7_carte", PASSAGE_SHOTS_TIME)
		hud.set_map_visible(false)
	if _wants(["11b6_arrivee"]):
		player.flying = false
		_place(server, player, Vector3(stone) + Vector3(0.5, 0.0, 2.0))
		me.position = player.global_position
		await _settle(20)
		player.travel(stone, player.passages.base_places(stone).filter(func(e: Dictionary) -> bool: return e["at"] == homes[1])[0])
		if player.landing != homes[1]:
			_failures += 1
			push_error("11b6 : le passage est refusé (%s)" % [hud.get_notification_texts()])
		while player.landing != null: # le voile levé, sa barque accoste
			await process_frame
		var boats: PassageBoats = game.passage_boats
		boats.set_process(false) # une image de ce rendu dure plus que son retour
		boats._basins[homes[1]].trip = WS.PASSAGE_BOAT_SECONDS * PASSAGE_SHOTS_DOCKING
		boats._draw(boats._basins[homes[1]])
		await _settle(SKY_SETTLE_FRAMES)
		await _shot("11b6_arrivee", PASSAGE_SHOTS_TIME)
		boats.set_process(true)
		player.flying = true
	me.inventory.load_dict(bag)
	server._send_inventory(me)


## Ce qu'on tient et ce qu'on porte (HELD_SHOTS).
func _held_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var hud: Hud = game.hud
	var me := server.get_player(WS.SERVER_PEER_ID)
	var bag := me.inventory.to_save()
	var bar: Array = player.interaction.hotbar.slots.duplicate()
	var spot: Variant = _passage_spot(server, me, WaystoneSites.spawn_column(server.spawn_point), [])
	if spot == null:
		_failures += 1
		push_error("11c : pas de plat près du départ")
		return
	var foot := Vector3(spot) + Vector3(0.5, 0.0, 0.5)
	player.flying = true
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(true)
	me.inventory.load_dict({"waystone:planks": 30, "waystone:cut_stone": 12, "waystone:axe": 1, "waystone:pickaxe": 1, "waystone:berry_tart": 2, "waystone:totem": 1})
	server._send_inventory(me)
	player.interaction.setup_hotbar([Blocks.PLANKS, Blocks.CUT_STONE, "waystone:axe", "waystone:pickaxe", "waystone:berry_tart", 0, 0, 0, Blocks.TOTEM], game.inventory)
	_aim(server, player, foot + HELD_SHOTS_EYE, foot + Vector3(0.0, 1.0, 0.0))
	await _wait_horizon(game.world, player.head.global_position)
	hud.clear_notifications()
	for shot: Array in [["11c1_barre_mixte", 2], ["11c3_bras_outil", 3]]:
		if _wants([shot[0]]):
			player.interaction.select_slot(shot[1])
			await _settle(40)
			await _shot(shot[0], PASSAGE_SHOTS_TIME)
	player.camera_rig.set_arms_shown(false)
	for night: bool in [false, true]:
		var called := "11c4_equipement" if night else "11c2_objets_en_main"
		if not _wants([called]):
			continue
		for i in HELD_SHOTS_KEYS.size():
			var at := foot + Vector3((i - 1) * HELD_SHOTS_GAP, 0.0, 0.0)
			at.y = game.world.feet_y(at.x, at.z, floori(at.y))
			var worn := {WS.EQUIP_BELT: "waystone:pocket_lantern", WS.EQUIP_FEET: "waystone:walking_boots"} if night and i == 1 else {}
			game.receive_player_joined({"id": 50 + i, "nickname": CUSTOM_NAMES[i], "appearance": CUSTOM_LOOKS[i], "equipment": worn,
				"state": [50 + i, at, PI + (i - 1) * 0.35, 0.0, Blocks.AIR if night else HELD_SHOTS_KEYS[i]]})
		await _settle(60)
		hud.clear_notifications()
		await _shot(called, NIGHT_TIME if night else PASSAGE_SHOTS_TIME)
		for i in HELD_SHOTS_KEYS.size():
			game.receive_player_left(50 + i)
		await _settle(2)
	me.inventory.load_dict(bag)
	server._send_inventory(me)
	player.interaction.setup_hotbar(bar, game.inventory)


## La vasque `stone`, à l'heure `t` ; en cubes, sous l'autre nom de la capture.
func _passage_shot(shot_name: String, stone: Vector3i, t: float) -> void:
	var called := shot_name if VisualSettings.relief() else shot_name + "_en_cubes"
	if not _wants([called]):
		return
	var foot := Vector3(stone) + Vector3(0.5, 0.0, 0.5)
	_aim(_game.server, _game.local_player, foot + PASSAGE_SHOTS_EYE, foot + PASSAGE_SHOTS_AT)
	_game.server.set_world_time(t)
	await _settle(SKY_SETTLE_FRAMES)
	_game.hud.clear_notifications()
	await _shot(called, t)


## Les bases de PASSAGE_SHOTS_HOMES : la place de leur pierre. Fondées par les fonctions du
## serveur, chacune sur du plat ; seule la première a déjà sa pierre, et une lanterne.
func _passage_homes(server: GameServer, me: ServerPlayer) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var world: World = server.world
	var from := WaystoneSites.spawn_column(server.spawn_point)
	for home_name in PASSAGE_SHOTS_HOMES:
		var spot: Variant = _passage_spot(server, me, from, out)
		if spot == null:
			return out
		var stone: Vector3i = spot
		var totem := _ground_cell(world, Vector2i(stone.x + 3, stone.z - 2))
		var own := out.size() < PASSAGE_SHOTS_HOMES.size() - 1
		var base := server.bases.create(me if own else ServerPlayer.new(0, "Léa", ""), totem)
		base.name = home_name
		server._set_block(totem, Blocks.TOTEM)
		if own:
			me.visited.note(base.id, totem)
			_game.receive_base_visited(base.id)
		else:
			base.guests = {me.key: me.nickname}
		server._broadcast_base(base)
		if out.is_empty():
			server._set_block(stone, Blocks.PASSAGE_STONE)
			server._set_block(_ground_cell(world, Vector2i(stone.x - 3, stone.z - 1)), Blocks.LANTERN)
		out.append(stone)
	return out


## La place la plus proche du départ où fonder une base de plus, loin des `others` : du plat,
## au sec, sans arbre, ni pierre de chemin ; null s'il n'y en a pas.
func _passage_spot(server: GameServer, me: ServerPlayer, from: Vector2i, others: Array[Vector3i]) -> Variant:
	var shape: WorldShape = server.world.shape
	for r in range(WS.BASE_SPAWN_CLEARANCE, PASSAGE_SHOTS_REACH, 3):
		for k in 48:
			var c := from + Vector2i((Vector2.from_angle(TAU * k / 48.0) * r).round())
			var near := func(o: Vector3i) -> bool: return Vector2(c.x - o.x, c.y - o.z).length() < PASSAGE_SHOTS_APART
			if not WorldShape.is_inside(c.x, c.y) or others.any(near):
				continue
			var h := shape.surface_height(c.x, c.y)
			if h <= WS.SEA_LEVEL + 2 or not _is_open_flat(shape, c, h):
				continue
			var cell := _ground_cell(server.world, c)
			if server.waystone_keeper.build_refusal(cell) == "" and server.bases.creation_refusal(me, cell + Vector3i(3, 0, -2)) == "":
				return cell
	return null


static func _is_open_flat(shape: WorldShape, c: Vector2i, h: int) -> bool:
	for dx in range(-PASSAGE_SHOTS_FLAT, PASSAGE_SHOTS_FLAT + 1):
		for dz in range(-PASSAGE_SHOTS_FLAT, PASSAGE_SHOTS_FLAT + 1):
			var g := shape.surface_height(c.x + dx, c.y + dz)
			if absi(g - h) > 1 or g != h and maxi(absi(dx), absi(dz)) < 4 \
					or WorldFeatures.tree_span(shape, c.x + dx, c.y + dz, g) != WorldFeatures.EMPTY_TREE:
				return false
	return true


# --- Caméras, bras et mode photo (jalon 8) ---------------------------------------

## Troisième personne (V) sur la terre ferme, à la barre (automatique), dos à
## une falaise (la caméra reste devant la paroi) ; bras en vue subjective, bloc
## en main, puis tout contre la paroi ; mode photo, la caméra posée devant le
## joueur (interface masquée), et une vraie photo enregistrée puis effacée.
func _camera_shots(game: Node, land_pos: Vector3) -> void:
	var server: GameServer = game.server
	var player: Player = game.local_player
	var world: World = game.world
	var rig: CameraRig = player.camera_rig
	var me := WS.SERVER_PEER_ID
	server.set_world_time(_time)
	player.flying = true
	_place(server, player, land_pos + Vector3(0, 1, 0))
	var waited := 0
	while not world.is_area_loaded(land_pos, 4) and waited < 1200:
		await process_frame
		waited += 1
	player.flying = false
	var ground := Vector3(_ground_cell(world, Vector2i(floori(land_pos.x), floori(land_pos.z)))) + Vector3(0.5, 0, 0.5)
	_place(server, player, ground)
	player.rotation.y = -PI / 2.0 # regarde vers +X
	player.head.rotation.x = CAMERA_PITCH
	player.interaction.select_slot(player.interaction.hotbar.slots.find(Blocks.PLANKS))
	# Léa revient à sa place de 1c (les captures du Passeur et des émotes,
	# prises ou non selon --only, l'ont déplacée ou fait partir).
	if not _lea_entry.is_empty():
		game.receive_player_left(42)
		await _settle(2)
		game.receive_player_joined(_lea_entry)
		await _settle(2)
		game.hud.clear_notifications()

	if _wants(["8p_bras_bloc_en_main"]):
		await _settle(60)
		await _shot("8p_bras_bloc_en_main")
	# Le même bloc en main la nuit : sa teinte reste lisible (pas d'aplat bleu).
	if _wants(["8p_bras_bloc_nuit"]):
		await _settle(60)
		await _shot("8p_bras_bloc_nuit", NIGHT_TIME)

	if _wants(["8m_troisieme_personne"]):
		rig.set_preferred(CameraRig.Mode.THIRD)
		await _settle(60)
		await _shot("8m_troisieme_personne")
		rig.set_preferred(CameraRig.Mode.FIRST)
		await _settle(2)

	if _wants(["8r_mode_photo"]):
		var eye := player.head.global_position
		var fwd := -player.global_basis.z
		var side := fwd.cross(Vector3.UP)
		rig.enter_photo()
		var at := eye + fwd * PHOTO_SHOT_AHEAD + side * PHOTO_SHOT_SIDE + Vector3(0, PHOTO_SHOT_RISE, 0)
		for i in 30: # pas à pas, comme au clavier (glisse le long du relief)
			rig.move_photo_camera(rig.camera.global_position.lerp(at, (i + 1) / 30.0))
		var d := eye + Vector3(0, -0.5, 0) - rig.camera.global_position
		rig.look_photo(atan2(d.y, Vector2(d.x, d.z).length()), atan2(-d.x, -d.z))
		rig.zoom(PHOTO_SHOT_ZOOM)
		await _settle(30)
		await _shot("8r_mode_photo")
		var path: String = await rig.take_photo()
		if path.is_empty() or not FileAccess.file_exists(path):
			_failures += 1
			push_error("8r : photo non enregistrée")
		else:
			var img := Image.load_from_file(path)
			print("  photo %s : %dx%d" % [ProjectSettings.globalize_path(path), img.get_width(), img.get_height()])
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		rig.leave_photo()
		await _settle(5)

	if _wants(["8o_3p_contre_falaise", "8q_bras_contre_mur"]):
		var cliff: Variant = _find_cliff(world.shape, ground)
		var wall: Array[Vector3i] = []
		var foot: Vector3i
		var dir: Vector3i
		if cliff != null:
			foot = cliff[0]
			dir = cliff[1]
		else:
			push_warning("pas de falaise près du point de départ : mur posé")
			# Terrain d'arrivée maillé d'abord (sinon le mur posé peut
			# manquer à l'image).
			await _settle(SKY_SETTLE_FRAMES)
			foot = Vector3i(ground.floor())
			dir = Vector3i(1, 0, 0)
			for dy in CLIFF_WALL_HEIGHT:
				for k in range(-CLIFF_WALL_HALF, CLIFF_WALL_HALF + 1):
					var c := foot + dir + Vector3i(dir.z, dy, dir.x) * Vector3i(k, 1, k)
					if not _guarded(c):
						wall.append(c)
						server._set_block(c, Blocks.STONE)
		player.flying = true
		_place(server, player, Vector3(foot) + Vector3(0.5, 1, 0.5))
		waited = 0
		while not world.is_area_loaded(Vector3(foot), 4) and waited < 1200:
			await process_frame
			waited += 1
		player.flying = false
		var dv := Vector3(dir)
		# Dos à la paroi, CLIFF_BACK_GAP case devant elle : la caméra, derrière,
		# est ramenée devant la paroi.
		_place(server, player, Vector3(foot - dir * CLIFF_BACK_GAP) + Vector3(0.5, 0, 0.5))
		player.rotation.y = atan2(dv.x, dv.z)
		player.head.rotation.x = CAMERA_PITCH
		if _wants(["8o_3p_contre_falaise"]):
			rig.set_preferred(CameraRig.Mode.THIRD)
			await _settle(60)
			print("  8o : caméra à %.2f de l'œil" % rig.camera.global_position.distance_to(player.head.global_position))
			await _shot("8o_3p_contre_falaise")
			rig.set_preferred(CameraRig.Mode.FIRST)
			await _settle(2)
		# Face à la paroi, tout contre : les bras restent devant elle.
		_place(server, player, Vector3(foot) + Vector3(0.5, 0, 0.5) + dv * (0.5 - CLIFF_FACE_GAP))
		player.rotation.y = atan2(-dv.x, -dv.z)
		player.head.rotation.x = 0.0
		await _settle_for(["8q_bras_contre_mur"], 60)
		await _shot("8q_bras_contre_mur")
		for c in wall:
			server._set_block(c, Blocks.AIR)

	if _wants(["8n_barre_auto"]) and not game.rafts.is_empty():
		var raft: Raft = game.rafts.values()[0]
		var data: VehicleManager.RaftData = server.vehicles.rafts[raft.raft_id]
		# Rappelé là où 1d l'a posé, cap d'origine : la même scène que 7c
		# l'ait déplacé ou non (--only). Sinon, la rive pouvait se trouver
		# devant lui : il reculait et la caméra le prenait de face.
		if _raft_water != null:
			var water: Vector3 = _raft_water
			player.flying = true
			_place(server, player, water + RAFT_VIEW_OFFSET)
			waited = 0
			while not world.is_area_loaded(water, 4) and waited < 1200:
				await process_frame
				waited += 1
			var refused := server.handle_summon_raft(me, water, 0.0)
			if refused != "":
				push_warning("8n : radeau non rappelé (%s)" % refused)
			await _settle(5)
		player.flying = true
		_place(server, player, raft.seat_global_position() + Vector3(0, 1, 0))
		waited = 0
		while not world.is_area_loaded(raft.global_position, 4) and waited < 1200:
			await process_frame
			waited += 1
		player.flying = false
		_place(server, player, raft.seat_global_position())
		server.handle_drive(me, raft.raft_id)
		await _settle(5)
		var plan := _helm_plan(server.vehicles, data, HELM_SHOT_PLAN_TIME)
		var frames := 0
		var start := data.position
		var physics_start := Engine.get_physics_frames()
		var sail_steps := HELM_SHOT_SAIL_TIME * Engine.physics_ticks_per_second
		# Comme le client à la barre (physique coupée ici) : consignes au
		# serveur (à chaque pas de physique, _hold_helm), joueur à sa place,
		# chez lui et pour le serveur (_keep_seat), jusqu'à la fin de l'image.
		# Puis on attend que la caméra se soit posée derrière lui.
		_sailing = true
		_hold_helm(server.vehicles, me, plan)
		_keep_seat(server, player, raft, data)
		while Engine.get_physics_frames() - physics_start < sail_steps \
				or (not _helm_camera_behind(rig, player) and frames < HELM_CAMERA_MAX_FRAMES):
			await process_frame
			frames += 1
		print("  8n : mode %s, gaz %.1f, barre %.1f, caméra à %.2f de l'œil%s, radeau à %.1f blocs du départ" % [
			CameraRig.Mode.keys()[rig.mode], plan.x, plan.y, rig.camera.global_position.distance_to(player.head.global_position),
			"" if _helm_camera_behind(rig, player) else " (pas derrière le barreur)", data.position.distance_to(start)])
		if not _helm_camera_behind(rig, player):
			_failures += 1
			push_error("8n : la caméra n'est pas derrière le barreur")
		game.hud.clear_notifications() # contrée survolée ou atteinte en chemin
		await _shot("8n_barre_auto")
		_sailing = false
		# Après l'image : il pouvait lâcher la barre pendant qu'elle se faisait.
		if rig.mode != CameraRig.Mode.THIRD or server.vehicles.raft_driven_by(me) != data:
			_failures += 1
			push_error("8n : plus à la barre, ou pas en troisième personne (mode %s)" % CameraRig.Mode.keys()[rig.mode])
		server.request_stop_driving.rpc_id(me, false)
		await _settle(5)


## 8n : tant que _sailing, le joueur local est à la barre de `raft`, à l'image et
## pour le serveur (place exacte du radeau simulé `data` : sinon il le croit
## resté en arrière, et lui fait lâcher la barre quand le rendu est lent) ;
## regard dans l'axe du radeau, vers l'avant même s'il recule (le Passeur vu de
## dos).
func _keep_seat(server: GameServer, player: Player, raft: Raft, data: VehicleManager.RaftData) -> void:
	while _sailing:
		player.global_position = raft.seat_global_position()
		player.rotation.y = raft.global_rotation.y
		player.head.rotation.x = HELM_SHOT_PITCH
		server.get_player(WS.SERVER_PEER_ID).position = Raft.transform_at(data.position, data.yaw) * Raft.seat_local()
		await process_frame


## 8n : vrai si la caméra automatique est posée derrière le barreur, là où
## CameraRig.free_camera la met à la barre (à HELM_CAMERA_TOLERANCE près).
func _helm_camera_behind(rig: CameraRig, player: Player) -> bool:
	var wanted := player.global_transform * CameraRig.free_camera(player.head.rotation.x, true).origin
	return rig.camera.global_position.distance_to(wanted) <= HELM_CAMERA_TOLERANCE


## Pied d'une falaise près de `from` : une colonne de terre ferme dont la
## voisine (direction rendue) est plus haute d'au moins CLIFF_MIN_RISE blocs,
## et la suivante aussi (paroi, pas un pic isolé). Rend [pied (case d'air),
## direction de la paroi], ou null.
func _find_cliff(shape: WorldShape, from: Vector3) -> Variant:
	var c0 := Vector2i(floori(from.x), floori(from.z))
	for r in range(1, CLIFF_SEARCH):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var x := c0.x + dx
				var z := c0.y + dz
				var h := shape.surface_height(x, z)
				if h <= WS.SEA_LEVEL + 1:
					continue
				for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
					if shape.surface_height(x + d.x, z + d.z) >= h + CLIFF_MIN_RISE \
							and shape.surface_height(x + 2 * d.x, z + 2 * d.z) >= h + CLIFF_MIN_RISE \
							and shape.surface_height(x - d.x, z - d.z) == h \
							and shape.block_at(x, h, z) == Blocks.AIR and shape.block_at(x, h + 1, z) == Blocks.AIR \
							and shape.block_at(x - d.x, h, z - d.z) == Blocks.AIR \
							and shape.block_at(x - d.x, h + 1, z - d.z) == Blocks.AIR:
						return [Vector3i(x, h, z), d]
	return null

# --- Mon Passeur et émotes (jalon 8) -------------------------------------------

## Trois Passeurs habillés dans « Mon Passeur » (apparence reçue avec leur
## arrivée) ; la roue des émotes ouverte ; un ami qui salue au loin ; la nuit,
## assis (troisième personne) près d'un ami allongé qui regarde les étoiles.
func _emote_shots(game: Node, land_pos: Vector3) -> void:
	var server: GameServer = game.server
	var player: Player = game.local_player
	var world: World = game.world
	player.flying = true
	_place(server, player, land_pos + Vector3(0, 1, 0))
	var waited := 0
	while not world.is_area_loaded(land_pos, 4) and waited < 1200:
		await process_frame
		waited += 1
	player.flying = false
	_place(server, player, Vector3(_ground_cell(world, Vector2i(floori(land_pos.x), floori(land_pos.z)))) + Vector3(0.5, 0, 0.5))
	player.rotation.y = -PI / 2.0 # regarde vers +X
	player.head.rotation.x = PASSEUR_PITCH
	game.receive_player_left(42) # Léa (1c)
	await _settle(30)
	game.hud.clear_notifications()
	var me := player.global_position

	if _wants(["8t_trois_passeurs_perso"]):
		for i in 3:
			var id := 50 + i
			var at := _on_ground(world, me + CUSTOM_AT + Vector3(0, 0, (i - 1) * CUSTOM_GAP))
			var held := Blocks.LANTERN if i == 2 else Blocks.AIR
			game.receive_player_joined({"id": id, "nickname": CUSTOM_NAMES[i], "appearance": CUSTOM_LOOKS[i],
				"state": [id, at, PI / 2.0 + (1 - i) * CUSTOM_TURN, 0.05, held]})
		await _settle(90)
		await _shot("8t_trois_passeurs_perso")
		for i in 3:
			game.receive_player_left(50 + i)
		await _settle(2)
		game.hud.clear_notifications()

	if _wants(["9w_souvenirs"]):
		var souvenirs: Array = WS.SOUVENIRS.values()
		var turn := atan2(SOUVENIR_AT.z, SOUVENIR_AT.x)
		for i in souvenirs.size():
			var id := 60 + i
			var look: Dictionary = CUSTOM_LOOKS[SOUVENIR_LOOK_OF[i]].duplicate()
			look["souvenir"] = souvenirs[i]
			var across := Vector3(-SOUVENIR_AT.z, 0.0, SOUVENIR_AT.x).normalized() * (i - 2) * SOUVENIR_GAP
			var at := _on_ground(world, me + SOUVENIR_AT + across)
			game.receive_player_joined({"id": id, "nickname": SOUVENIR_NAMES[i], "appearance": look,
				"state": [id, at, PI / 2.0 - turn + (2 - i) * SOUVENIR_TURN, 0.05, Blocks.AIR]})
		player.rotation.y = -PI / 2.0 - turn
		await _settle(90)
		await _shot("9w_souvenirs")
		player.rotation.y = -PI / 2.0
		for i in souvenirs.size():
			game.receive_player_left(60 + i)
		await _settle(2)
		game.hud.clear_notifications()

	if _wants(["8u_roue_emotes"]):
		var wheel: EmoteWheel = game.hud.emote_wheel
		wheel.open()
		wheel.move_cursor(WHEEL_POINT)
		await _settle(5)
		await _shot("8u_roue_emotes")
		wheel.close()
		await _settle(2)

	if _wants(["8v_emote_saluer"]):
		var at := _on_ground(world, me + WAVE_AT)
		var d := at - me
		game.receive_player_joined({"id": 53, "nickname": CUSTOM_NAMES[0], "appearance": CUSTOM_LOOKS[0],
			"state": [53, at, atan2(d.x, d.z), 0.0, Blocks.AIR]}) # tournée vers nous
		var rp: RemotePlayer = game.remote_players[53]
		player.rotation.y = atan2(-d.x, -d.z) # on la regarde
		player.head.rotation.x = 0.0
		await _settle(60)
		game.receive_player_emote(53, "waystone:wave")
		while rp.avatar.current_emote() == "waystone:wave" and rp.avatar._shot_t < WAVE_SHOT_T:
			await process_frame
		rp.set_process(false)
		await _shot("8v_emote_saluer")
		rp.set_process(true)
		game.receive_player_left(53)
		await _settle(2)
		game.hud.clear_notifications()
		player.rotation.y = -PI / 2.0

	if _wants(["8w_emotes_nuit"]):
		var lantern := Vector3i(_on_ground(world, me + NIGHT_LANTERN_AT).floor())
		var lantern_set := not _guarded(lantern)
		if lantern_set:
			server._set_block(lantern, Blocks.LANTERN)
		var at := _on_ground(world, me + NIGHT_FRIEND_AT)
		game.receive_player_joined({"id": 54, "nickname": CUSTOM_NAMES[2], "appearance": CUSTOM_LOOKS[2],
			"state": [54, at, NIGHT_FRIEND_YAW, 0.0, Blocks.AIR], "emote": "waystone:stargaze"})
		player.head.rotation.x = NIGHT_PITCH
		# Le joueur doit être posé au sol (physique coupée depuis les vues
		# aériennes) : sinon l'émote en boucle s'arrête aussitôt.
		player.set_physics_process(true)
		await _settle(20)
		if player.emote("waystone:sit") != "":
			_failures += 1
			push_error("8w : le joueur ne peut pas s'asseoir")
		await _settle(90)
		if player.camera_rig.mode != CameraRig.Mode.THIRD:
			_failures += 1
			push_error("8w : pas de troisième personne pendant l'émote")
		await _shot("8w_emotes_nuit", NIGHT_SHOT_TIME)
		player.avatar.stop_emote()
		player.set_physics_process(false)
		game.receive_player_left(54)
		if lantern_set:
			server._set_block(lantern, Blocks.AIR)
		await _settle(10)
	player.head.rotation.x = PASSEUR_PITCH


# --- Règles du monde (jalon 8) -------------------------------------------------

## Un second monde, en règles Voyage : F (vol libre) est refusé, avec son
## message (et celui des règles à l'entrée). Le monde est effacé ensuite.
func _voyage_shots(session: Node) -> void:
	session.stop()
	session.start_solo(WORLD_VOYAGE, _seed, WS.RULES_VOYAGE)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_game = game
	root.add_child(game)
	game.server.animal_keeper.frozen = true # voir ANIMAL_SHOTS
	while game.local_player == null:
		await process_frame
	var player: Player = game.local_player
	while player.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	# Jalon 10 : à la première entrée, la carte d'annonce du Voyage ; on la
	# capture, puis on attend qu'elle s'efface (8d reste comparable).
	var waited := 0
	while game.hud.text_card().is_empty() and waited < TEXT_CARD_MAX_FRAMES:
		await process_frame
		waited += 1
	if game.hud.text_card().is_empty() or game.hud.text_card()[0] != game.VOYAGE_NOTICE_TITLE:
		_failures += 1
		push_error("10f_annonce_voyage : carte d'annonce absente (%s)" % [game.hud.text_card()])
	await _wait_text_card()
	await _shot("10f_annonce_voyage")
	while not game.hud.text_card().is_empty() and waited < TEXT_CARD_MAX_FRAMES * 2:
		await process_frame
		waited += 1
	await _settle(60)
	if player.toggle_fly() or player.flying:
		_failures += 1
		push_error("8d_vol_refuse : le vol devrait être refusé en Voyage")
	await _settle(5)
	await _shot("8d_vol_refuse")
	if _wants(BODY_SHOTS + APPETITE_SHOTS):
		# Pistes et annonces du carnet masquées (comme les autres captures).
		game.hud.set_pistes_shown(false)
		game.hud.carnet_notices_shown = false
		game.hud.learning_shown = false
		await _body_shots(game, player)
	game.free()
	if _wants(["10e_menu_voyage", "10e_menu_voyage_choix"]):
		await _body_menu_shots()
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_VOYAGE))


# --- Le corps du Passeur (jalon 10) ---------------------------------------------

## Chute de 12 blocs (voile, jauge de jour et de nuit), de 40 (écran noir,
## repère sur la carte), puis une autre en mode photo (fermé d'abord).
func _body_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var ground := _body_drop_column(game.world, server.spawn_point, BODY_FAINT_DROP)
	if not ground.is_finite():
		_failures += 1
		push_error("10 : aucune colonne dégagée près de l'arrivée")
		return
	server.set_world_time(_time)
	await _body_drop(game, player, ground, BODY_HURT_DROP, "bodies_received")
	# Le voile ne dure que WS.BODY_HURT_SECONDS : en rendu logiciel, une ou
	# deux images. Il est tenu à son plus sombre le temps de la capture.
	var gauges: BodyGauges = game.hud.body_gauges
	if gauges._veil_tween != null:
		gauges._veil_tween.kill()
	gauges.veil.visible = true
	gauges.veil.modulate.a = WS.BODY_HURT_VEIL_ALPHA
	await _settle(BODY_VEIL_FRAMES)
	await _shot_ui("10b_chute_voile")
	gauges.veil.visible = false
	if game.body.get("health") != WS.BODY_HEALTH_MAX - 2:
		_failures += 1
		push_error("10b : forces %s après 12 blocs" % [game.body])
	# Regard vers l'arrivée, la jauge au-dessus de la barre.
	_look_at(player, server.spawn_point + Vector3(0, 1.5, 0))
	await _settle(30)
	await _shot("10a_jauge_forces")
	await _shot("10a_jauge_forces_nuit", NIGHT_TIME)
	if _wants(APPETITE_SHOTS):
		await _appetite_shots(game)
		if not _wants(BODY_SHOTS):
			return
	server.set_world_time(_time)
	await _settle(SKY_SETTLE_FRAMES)
	await _body_drop(game, player, ground, BODY_FAINT_DROP, "faints_received")
	await _settle(BODY_FAINT_FRAMES)
	await _shot_ui("10c_evanoui")
	if game.hud.faint_card().is_empty():
		_failures += 1
		push_error("10c : écran d'évanouissement absent")
	var t0 := Time.get_ticks_msec()
	while not game.hud.faint_card().is_empty() and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	if _wants(["10d_carte_repere_evanouissement"]):
		game.hud.set_map_visible(true)
		while not game.hud.map_view.is_ready():
			await process_frame
		await _settle(10)
		await _shot_ui("10d_carte_repere_evanouissement")
		game.hud.set_map_visible(false)
		await _settle(5)
	# En mode photo : il se ferme avant l'écran noir.
	sp.body.health = 1
	player.camera_rig.enter_photo()
	await _settle(10)
	await _body_drop(game, player, ground, BODY_HURT_DROP, "faints_received")
	await _settle(BODY_FAINT_FRAMES)
	await _shot_ui("10c2_evanoui_mode_photo")
	if player.camera_rig.mode == CameraRig.Mode.PHOTO:
		_failures += 1
		push_error("10c2 : le mode photo devrait être fermé")


## Les deux jauges entamées (jour, nuit), puis le sac et ses boutons
## « Manger » ; le corps et le sac sont remis comme avant.
func _appetite_shots(game: Node) -> void:
	var server: GameServer = game.server
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var bag: BagPanel = game.hud.bag_panel
	var health := sp.body.health
	var appetite := sp.body.appetite
	var inventory := sp.inventory.to_save()
	sp.body.health = APPETITE_SHOT_HEALTH
	sp.body.appetite = APPETITE_SHOT_PIPS
	server._send_body(sp, Body.CAUSE_NONE)
	game.hud.clear_notifications()
	await _settle(5)
	await _shot("10n_jauges_voyage")
	await _shot("10n_jauges_voyage_nuit", NIGHT_TIME)
	sp.inventory.load_dict({"waystone:stone": 12, "waystone:log": 5, "waystone:berries": 4,
		"waystone:mushroom": 3, "waystone:egg": 2, "waystone:baked_egg": 1, "waystone:seed_cake": 2, "waystone:berry_tart": 1,
		"waystone:seeds": 5, "waystone:feather": 2, "waystone:axe": 1})
	server._send_inventory(sp)
	game.hud.clear_notifications()
	game.hud.open_bag()
	bag.hover("waystone:berry_tart")
	await _settle_for(["10o_sac_manger"], 10)
	await _shot("10o_sac_manger")
	if bag.get_eat_button("waystone:berry_tart") == null or bag.get_eat_button("waystone:seeds") != null:
		_failures += 1
		push_error("10o : « Manger » attendu sur la nourriture, et sur elle seule")
	bag.close_bag()
	sp.body.health = health
	sp.body.appetite = appetite
	server._send_body(sp, Body.CAUSE_NONE)
	sp.inventory.load_dict(inventory)
	server._send_inventory(sp)
	game.hud.clear_notifications()


## Le serveur place le Passeur `height` blocs au-dessus de `ground` (comme
## un retour à la base), puis on attend le message du corps (`counter`).
func _body_drop(game: Node, player: Player, ground: Vector3, height: int, counter: String) -> void:
	var sp: ServerPlayer = game.server.get_player(WS.SERVER_PEER_ID)
	var target := ground + Vector3(0, height, 0)
	var before: int = game.get(counter)
	sp.position = target
	sp.start_tracking(Time.get_ticks_msec())
	game.receive_teleport(target, 0, Vector3.ZERO)
	var waited := 0
	while game.get(counter) == before and waited < BODY_WAIT_MAX_FRAMES:
		await physics_frame
		waited += 1
	if game.get(counter) == before:
		_failures += 1
		push_error("10 : chute de %d blocs sans effet" % height)


## Colonne de chute près de `around`, à BODY_DROP_MIN_DISTANCE au moins : sol
## de pierre, de terre ou d'herbe, voisins pas plus hauts, rien au-dessus sur
## `height` blocs. Le pied posé sur ce sol ; Vector3.INF sans colonne.
func _body_drop_column(world: World, around: Vector3, height: int) -> Vector3:
	var c := Vector2i(floori(around.x), floori(around.z))
	for r in range(BODY_DROP_MIN_DISTANCE, BODY_DROP_MIN_DISTANCE + 20):
		for i in range(-r, r + 1):
			for col: Vector2i in [c + Vector2i(i, -r), c + Vector2i(i, r), c + Vector2i(-r, i), c + Vector2i(r, i)]:
				var y := world.standing_y(col.x, col.y)
				if not [Blocks.STONE, Blocks.DIRT, Blocks.GRASS].has(world.get_block(Vector3i(col.x, y - 1, col.y))):
					continue
				var clear := true
				for dx in range(-1, 2):
					for dz in range(-1, 2):
						var n := Vector3i(col.x + dx, y, col.y + dz)
						if world.standing_y(n.x, n.z) > y:
							clear = false
						for k in height + 3:
							if clear and world.get_block(n + Vector3i(0, k, 0)) != Blocks.AIR:
								clear = false
				if clear:
					return Vector3(col.x + 0.5, y, col.y + 0.5)
	return Vector3.INF


## Le menu : la carte Voyage choisie pour un nouveau monde ; puis le monde
## Voyage des captures tel qu'un monde d'avant le jalon 10 (sans
## « body_offered ») : le choix unique de l'hôte.
func _body_menu_shots() -> void:
	var menu: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(menu)
	var name_edit: LineEdit = menu.get_node("%WorldName")
	name_edit.text = WORLD_VOYAGE + "_neuf"
	name_edit.text_changed.emit(name_edit.text)
	(menu.get_node("%VoyageChoice") as CheckBox).button_pressed = true
	await _settle(MENU_SETTLE_FRAMES)
	await _shot_ui("10e_menu_voyage")
	var path := WS.SAVES_DIR.path_join(WORLD_VOYAGE).path_join("world.json")
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d is Dictionary:
		(d as Dictionary).erase("body_offered")
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
	name_edit.text = WORLD_VOYAGE
	name_edit.text_changed.emit(name_edit.text)
	await _settle(MENU_SETTLE_FRAMES)
	if not (menu.get_node("%BodyChoice") as Control).visible:
		_failures += 1
		push_error("10e_menu_voyage_choix : le choix des forces devrait être montré")
	await _shot_ui("10e_menu_voyage_choix")
	menu.free()


# --- Le Passeur (jalon 7) -------------------------------------------------------

## Autres joueurs simulés, vus de près : marche, nage, barre, creuse, bloc
## en main, trois pseudos différents ; puis l'ombre du joueur local au soir.
## Tout se passe près du point de départ (et du radeau), après les autres
## captures : elles ne changent pas.
func _passeur_shots(game: Node, land_pos: Vector3) -> void:
	var server: GameServer = game.server
	var player: Player = game.local_player
	var world: World = game.world
	player.flying = true
	_place(server, player, land_pos + Vector3(0, 1, 0))
	await _settle(30)
	var waited := 0
	while not world.is_area_loaded(land_pos, 4) and waited < 1200:
		await process_frame
		waited += 1
	player.flying = false
	_place(server, player, Vector3(_ground_cell(world, Vector2i(floori(land_pos.x), floori(land_pos.z)))) + Vector3(0.5, 0, 0.5))
	player.rotation.y = -PI / 2.0 # regarde vers +X
	player.head.rotation.x = PASSEUR_PITCH
	await _settle(60)
	var me := player.global_position
	game.receive_player_left(42) # Léa (1c) : on la refait venir ici
	await _settle(2)

	# Léa marche vers nous, de biais ; capture au grand pas.
	if _wants(["7a_passeur_marche"]):
		var from := me + PASSEUR_WALK_FROM
		var to := me + PASSEUR_WALK_TO
		game.receive_player_joined({"id": 42, "nickname": "Léa", "state": [42, _on_ground(world, from), 0.0, 0.0, Blocks.AIR]})
		var rp: RemotePlayer = game.remote_players[42]
		_walking = true
		_walk_remote(game, 42, from, to, WS.PLAYER_WALK_SPEED, Blocks.AIR)
		await _wait_stride(rp)
		rp.set_process(false)
		await _shot("7a_passeur_marche")
		rp.set_process(true)
		_walking = false
		await _settle(2)
		game.receive_player_left(42)
		await _settle(2)

	# Léa creuse le sol devant elle (geste reçu du serveur), bras levé.
	if _wants(["7d_passeur_creuse"]):
		var at := _on_ground(world, me + PASSEUR_POSE_AT)
		game.receive_player_joined({"id": 42, "nickname": "Léa", "state": [42, at, PASSEUR_DIG_YAW, PASSEUR_DIG_PITCH, Blocks.AIR]})
		var rp: RemotePlayer = game.remote_players[42]
		await _settle(60)
		for attempt in 12:
			game.receive_player_gesture(42, WS.GESTURE_DIG)
			while rp.avatar._gesture_t < PASSEUR_DIG_SHOT_T:
				await process_frame
			if rp.avatar._gesture_t < PASSEUR_DIG_SHOT_T + 0.15:
				break
			await _settle(30)
		rp.set_process(false)
		await _shot("7d_passeur_creuse")
		rp.set_process(true)
		game.receive_player_left(42)
		await _settle(2)

	# Léa, au repos, nous montre le bloc qu'elle tient (5e valeur de son état).
	if _wants(["7e_passeur_bloc_en_main"]):
		var at := _on_ground(world, me + PASSEUR_HOLD_AT)
		game.receive_player_joined({"id": 42, "nickname": "Léa", "state": [42, at, PASSEUR_HOLD_YAW, 0.1, Blocks.PLANKS]})
		await _settle(90)
		await _shot("7e_passeur_bloc_en_main")
		game.receive_player_left(42)
		await _settle(2)

	# Trois joueurs aux pseudos différents : trois allures, trois tenues ; l'un
	# marche vers nous (bloc en main), un autre creuse, le troisième attend,
	# sa lanterne à la main.
	if _wants(["7g_trois_passeurs"]):
		var base := me + PASSEUR_GROUP_AT
		var walker := 44
		game.receive_player_joined({"id": 45, "nickname": PASSEUR_GROUP[1], "state": [45, _on_ground(world, base), PI / 2.0, 0.0, Blocks.LANTERN]})
		var dig_at := _on_ground(world, base + Vector3(0, 0, -PASSEUR_GROUP_GAP))
		game.receive_player_joined({"id": 46, "nickname": PASSEUR_GROUP[2], "state": [46, dig_at, PASSEUR_DIG_YAW, PASSEUR_DIG_PITCH, Blocks.AIR]})
		var from := base + PASSEUR_GROUP_WALK
		game.receive_player_joined({"id": walker, "nickname": PASSEUR_GROUP[0], "state": [walker, _on_ground(world, from), 0.0, 0.0, Blocks.PLANKS]})
		await _settle(60)
		var digger: RemotePlayer = game.remote_players[46]
		var rp: RemotePlayer = game.remote_players[walker]
		_walking = true
		_walk_remote(game, walker, from, from + PASSEUR_GROUP_STRIDE, WS.PLAYER_WALK_SPEED * PASSEUR_GROUP_STROLL, Blocks.PLANKS)
		# Au grand pas, on fige celui qui marche ; puis l'autre creuse (geste
		# reçu du serveur) et on le fige bras levé.
		while rp.position.z - base.z > PASSEUR_GROUP_LAST_Z:
			var ph: float = fmod(rp.avatar._phase * 2.0, 1.0)
			if rp.position.z - base.z < PASSEUR_GROUP_SHOT_Z and absf(ph - 0.5) < PASSEUR_STRIDE_TOLERANCE:
				break
			await process_frame
		rp.set_process(false)
		game.receive_player_gesture(46, WS.GESTURE_DIG)
		while digger.avatar._gesture_t < PASSEUR_DIG_SHOT_T:
			await process_frame
		for id: int in [walker, 45, 46]:
			game.remote_players[id].set_process(false)
		await _shot("7g_trois_passeurs")
		_walking = false
		for id: int in [walker, 45, 46]:
			game.remote_players[id].set_process(true)
			game.receive_player_left(id)
		await _settle(2)

	# Au radeau : Bastien nage à côté, puis tient la barre (driver_peer).
	if game.rafts.is_empty() or not _wants(["7b_passeur_nage", "7c_passeur_barre", "7f_ombre_du_soir"]):
		return
	var raft: Raft = game.rafts.values()[0]
	var fwd := Raft.forward_of(raft.global_rotation.y)
	var right := fwd.cross(Vector3.UP)
	player.flying = true
	if _wants(["7b_passeur_nage"]):
		# Du côté du radeau où il y a de l'eau sur tout le trajet.
		var side := right
		for s: Vector3 in [right, -right]:
			var open := true
			for k in range(0, int(PASSEUR_SWIM_LENGTH) + 1):
				var q := raft.global_position + s * PASSEUR_SWIM_SIDE + fwd * (k - PASSEUR_SWIM_LENGTH * 0.5)
				open = open and world.get_block(Vector3i(floori(q.x), WS.SEA_LEVEL - 1, floori(q.z))) == Blocks.WATER
			if open:
				side = s
				break
		var start := raft.global_position + side * PASSEUR_SWIM_SIDE - fwd * PASSEUR_SWIM_LENGTH * 0.5
		start.y = WS.SEA_LEVEL - PASSEUR_SWIM_DEPTH
		var end := start + fwd * PASSEUR_SWIM_LENGTH
		var mid := (start + end) * 0.5
		var eye := mid + side * PASSEUR_SWIM_VIEW.x + fwd * PASSEUR_SWIM_VIEW.z + Vector3(0, PASSEUR_SWIM_VIEW.y, 0)
		_aim(server, player, eye, mid + Vector3(0, 0.6, 0))
		await _settle(60)
		game.receive_player_joined({"id": 43, "nickname": "Bastien", "state": [43, start, 0.0, 0.0, Blocks.AIR]})
		var rp: RemotePlayer = game.remote_players[43]
		_walking = true
		_walk_remote(game, 43, start, end, WS.PLAYER_WALK_SPEED * WS.SWIM_SPEED_FACTOR, Blocks.AIR, false)
		await _wait_stride(rp)
		rp.set_process(false)
		await _shot("7b_passeur_nage")
		rp.set_process(true)
		_walking = false
		await _settle(2)
		game.receive_player_left(43)
		await _settle(2)
	if _wants(["7c_passeur_barre"]):
		# Bastien tient la barre (driver_peer) et le radeau avance ; Yuki, debout
		# sur le pont, voyage avec lui (6e et 7e valeurs de son état). La
		# caméra suit le radeau, de côté.
		var data: VehicleManager.RaftData = server.vehicles.rafts[raft.raft_id]
		var plan := _helm_plan(server.vehicles, data, PASSEUR_HELM_SAIL_TIME + PASSEUR_HELM_SHOT_MARGIN)
		data.driver_peer = 43
		game.receive_player_joined({"id": 43, "nickname": "Bastien", "state": [43, raft.seat_global_position(), raft.global_rotation.y, -0.1, Blocks.AIR]})
		var on_deck := raft.global_transform * PASSEUR_HELM_PASSENGER
		game.receive_player_joined({"id": 44, "nickname": "Yuki", "state": [44, on_deck, raft.global_rotation.y, 0.0, Blocks.AIR, raft.raft_id, PASSEUR_HELM_PASSENGER]})
		var start := data.position
		# Les Passeurs se posent et le ciel se met à l'heure de la capture,
		# radeau à l'arrêt ; puis il part, toujours pour le même trajet (en
		# temps de physique, quelle que soit la durée des images), et la
		# capture le prend aussitôt (pas de saut d'heure dans _shot).
		_sailing = true
		_sail(game, raft)
		server.set_world_time(_time)
		await _settle(SKY_SETTLE_FRAMES)
		_hold_helm(server.vehicles, 43, plan)
		await _sail_for(PASSEUR_HELM_SAIL_TIME)
		await _shot("7c_passeur_barre")
		_sailing = false
		print("  7c : gaz %.1f, barre %.1f, radeau à %.1f blocs du départ" % [plan.x, plan.y, data.position.distance_to(start)])
		if data.position.distance_to(start) < PASSEUR_HELM_MIN_TRAVEL:
			push_error("7c : le radeau n'a pas avancé (%.1f blocs)" % data.position.distance_to(start))
			_failures += 1
		data.driver_peer = 0
		game.receive_player_left(43)
		game.receive_player_left(44)
		await _settle(2)
	# Son ombre en fin d'après-midi : on ne se voit pas (vue subjective), mais
	# son ombre, bloc en main, s'allonge devant soi sur une île de sable plate
	# posée en mer (rien autour pour la cacher ou la brouiller). Dos au soleil.
	if _wants(["7f_ombre_du_soir"]):
		server.set_world_time(PASSEUR_SHADOW_TIME)
		await _settle(SKY_SETTLE_FRAMES)
		var travel: Vector3 = -game.sky.sun.global_basis.z
		var flat := Vector3(travel.x, 0.0, travel.z).normalized()
		var center := Vector3i.ZERO
		var found := false
		for dir: Vector3 in [right, -right, fwd, -fwd]:
			var c := raft.global_position + dir * PASSEUR_SHADOW_AWAY
			center = Vector3i(floori(c.x), WS.SEA_LEVEL - 1, floori(c.z))
			if _open_water(world, center, PASSEUR_SHADOW_ISLAND + 1):
				found = true
				break
		if not found:
			push_warning("pas d'eau libre pour l'île de l'ombre du soir")
			return
		for dx in range(-PASSEUR_SHADOW_ISLAND, PASSEUR_SHADOW_ISLAND + 1):
			for dz in range(-PASSEUR_SHADOW_ISLAND, PASSEUR_SHADOW_ISLAND + 1):
				for dy in 2:
					if not _guarded(center + Vector3i(dx, dy, dz)):
						server._set_block(center + Vector3i(dx, dy, dz), Blocks.SAND)
		var top := Vector3(center.x + 0.5, center.y + 2, center.z + 0.5)
		player.flying = false
		_place(server, player, top - flat * PASSEUR_SHADOW_BACK)
		player.rotation.y = atan2(-flat.x, -flat.z) + PASSEUR_SHADOW_TURN
		player.head.rotation.x = PASSEUR_SHADOW_PITCH
		player.interaction.select_slot(player.interaction.hotbar.slots.find(Blocks.STONE))
		await _settle(90)
		await _shot("7f_ombre_du_soir", PASSEUR_SHADOW_TIME)


## Touches (LEARN_SHOTS) : comme un joueur qui arrive, par ses propres clics.
## Le bloc, l'inventaire, la barre et la vue sont ensuite remis comme avant.
func _learn_shots(game: Node, player: Player) -> void:
	var hud: Hud = game.hud
	var server: GameServer = game.server
	var hand := player.interaction
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var bar_before := hand.hotbar.slots.duplicate()
	var pitch_before := player.head.rotation.x
	hud.learning_shown = true
	hud.set_pistes_shown(true)
	server.set_world_time(_time)
	await _wait_piste(hud, "waystone:piste.break")
	if _wants(["0i_aucun_bloc_a_portee"]):
		player.head.rotation.x = 0.0
		await _settle(LEARN_SETTLE_FRAMES)
		hand.press_break()
		if hud.aim_help.message() != BlockInteraction.NO_BLOCK_TEXT:
			_failures += 1
			push_error("0i_aucun_bloc_a_portee : un bloc est visé (%s)" % [hand.target])
		await _settle(LEARN_SETTLE_FRAMES / 2)
		await _shot_ui("0i_aucun_bloc_a_portee")
	player.head.rotation.x = LEARN_PITCH
	await _wait_gestures(hud, 1, "0b_aide_main_vide")
	await _shot("0b_aide_main_vide")
	hand.press_place()
	await _settle(LEARN_SETTLE_FRAMES / 2)
	await _shot_ui_wanted("0c_rien_a_poser")
	var cell: Vector3i = hand.target
	var original: int = game.world.get_block(cell)
	hand.press_break()
	if hand.held_block() != Blocks.drop_of(original):
		_failures += 1
		push_error("0d_aide_bloc_en_main : la case n'a pas suivi le bloc pris")
	# Le trou doit se voir : sur une machine chargée, le maillage tarde.
	await _wait_seconds(LEARN_MESH_SECONDS)
	await _wait_gestures(hud, 2, "0d_aide_bloc_en_main")
	await _shot("0d_aide_bloc_en_main")
	player.camera_rig.set_preferred(CameraRig.Mode.THIRD)
	await _settle(LEARN_SETTLE_FRAMES)
	await _wait_gestures(hud, 2, "0e_aide_troisieme_personne")
	await _shot("0e_aide_troisieme_personne")
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	hud.open_keys()
	await _settle(LEARN_SETTLE_FRAMES)
	await _shot_ui_wanted("0f_page_touches")
	hud.keys_panel.os_name = "macOS"
	hud.open_keys()
	await _settle(LEARN_SETTLE_FRAMES)
	await _shot_ui_wanted("0g_page_touches_mac")
	hud.keys_panel.os_name = OS.get_name()
	hud.keys_panel.close()
	hud.open_pause()
	await _settle(LEARN_SETTLE_FRAMES)
	await _shot_ui_wanted("0h_pause")
	hud.close_pause()
	# Remis comme avant.
	server._set_block(cell, original)
	sp.inventory.remove(Blocks.drop_of(original))
	server._send_inventory(sp)
	hand.setup_hotbar(bar_before, game.inventory)
	server.handle_set_hotbar(WS.SERVER_PEER_ID, bar_before)
	hand.select_slot(0)
	player.head.rotation.x = pitch_before
	hud.lessons.reset()
	hud.learning_shown = false
	hud.set_pistes_shown(false)
	hud.clear_notifications()


## Attend que l'aide sous le viseur montre `count` gestes, puis que l'image se
## pose ; sinon la capture `shot_name` est ratée.
func _wait_gestures(hud: Hud, count: int, shot_name: String) -> void:
	var waited := 0
	while hud.aim_help.texts().size() != count and waited < LEARN_MAX_FRAMES:
		await process_frame
		waited += 1
	if hud.aim_help.texts().size() != count:
		_failures += 1
		push_error("%s : aide inattendue (%s)" % [shot_name, hud.aim_help.texts()])
	await _settle(LEARN_SETTLE_FRAMES)


## _shot_ui, si --only la demande.
func _shot_ui_wanted(shot_name: String) -> void:
	if _wants([shot_name]):
		await _shot_ui(shot_name)


## Jalon 8 : les pistes, sous la ligne du jour. La première (« casser ») ;
## un bloc cassé : la note du carnet et le trait d'encre sur la piste ; le
## soir, la piste du soir. Le bloc, l'inventaire et la barre sont ensuite
## remis comme avant (les captures suivantes n'en dépendent pas).
func _piste_shots(game: Node, player: Player) -> void:
	var hud: Hud = game.hud
	var server: GameServer = game.server
	var me := WS.SERVER_PEER_ID
	hud.set_pistes_shown(true)
	hud.carnet_notices_shown = true
	server.set_world_time(_time)
	await _wait_piste(hud, "waystone:piste.break")
	await _shot("8e_piste_debut")
	var feet := Vector3i(player.global_position.floor())
	var cell := _ground_cell(game.world, Vector2i(feet.x, feet.z - PISTE_BREAK_AHEAD)) + Vector3i.DOWN
	var original: int = game.world.get_block(cell)
	var bar_before := player.interaction.hotbar.slots.duplicate()
	var refusal := server.handle_break(me, cell)
	if refusal != "":
		_failures += 1
		push_error("8g_note_carnet : bloc %s non cassé (%s)" % [cell, refusal])
	var waited := 0
	while (not hud.is_piste_finishing() or hud._piste_line.stroke < PISTE_STROKE_SHOT) and waited < PISTE_MAX_FRAMES:
		await process_frame
		waited += 1
	if not hud.is_piste_finishing():
		_failures += 1
		push_error("8g_note_carnet : la piste n'est pas barrée")
	await _shot_ui("8g_note_carnet")
	hud.carnet_notices_shown = false
	hud.clear_notifications() # la note de 8g ne passe pas dans 8f
	# Remis comme avant.
	server._set_block(cell, original)
	var sp: ServerPlayer = server.get_player(me)
	sp.inventory.remove(Blocks.drop_of(original))
	server._send_inventory(sp)
	player.interaction.setup_hotbar(bar_before, game.inventory)
	server.handle_set_hotbar(me, bar_before)
	server.set_world_time(PISTE_EVENING_SHOT_TIME)
	await _wait_piste(hud, "waystone:piste.evening")
	await _shot("8f_piste_soir", PISTE_EVENING_SHOT_TIME)
	hud.set_pistes_shown(false)
	hud.clear_notifications()
	server.set_world_time(_time)


## Le carnet à l'écran : vide (premier jour), puis un carnet de quelques
## jours (contrées dont une découverte d'abord par un autre, matières,
## savoir-faire avec recettes au crayon, voyages). C'est la copie du client
## qui est montrée : elle est remise comme avant ensuite (le serveur n'a rien
## noté de tout ça). Le panneau est ouvert directement (sans demander le
## carnet au serveur, qui remplacerait la copie factice).
func _carnet_shots(game: Node) -> void:
	var hud: Hud = game.hud
	var panel := hud.journal_panel
	var j: Journal = game.journal
	var disc: Discoveries = game.discoveries
	var saved: Dictionary = j.to_save()
	var saved_disc: Variant = disc.to_save()
	var saved_guests: bool = game.had_guests
	# Premier jour : rien de noté.
	j.load_save({"stats": {Journal.STAT_DAYS: 1}})
	disc.load_save(null)
	panel.mark_all_seen()
	panel.world_time = DAY_TIME
	panel.open_journal()
	panel.select_tab(JournalPanel.Tab.REGIONS)
	await _settle(CARNET_SETTLE_FRAMES)
	if _wants(["8l_carnet_vide"]):
		await _shot_ui("8l_carnet_vide")
	# Jalon 10 : l'onglet Bêtes le même jour, trois contrées déjà au carnet
	# (bêtes au crayon). Règles d'un monde avec ses bêtes : le monde des
	# captures n'en a pas toujours.
	var saved_rules: WorldRules = panel.world_rules
	panel.world_rules = WorldRules.with_preset(WS.RULES_DEFAULT)
	for region: String in ["waystone:forest", "waystone:plains", "waystone:beach"]:
		j.note(Journal.CONTREES, region, {Journal.ENTRY_DAY: 1})
	panel.select_tab(JournalPanel.Tab.BEASTS)
	await _settle(CARNET_SETTLE_FRAMES)
	if _wants(["10v_carnet_betes_vide"]):
		await _shot_ui("10v_carnet_betes_vide")
	panel.close_journal()
	# Quelques jours de voyage.
	var me: String = game.local_player.nickname
	var at := func(dx: int, dz: int) -> Array:
		return [floori(game.arrival.x) + dx, floori(game.arrival.z) + dz]
	var noted := {
		Journal.CONTREES: [["waystone:forest", 1, at.call(40, -30)], ["waystone:plains", 1, at.call(-120, 60)],
			["waystone:beach", 2, at.call(210, 150)], ["waystone:marsh", 4, at.call(-380, 480)]],
		Journal.MATIERES: [["waystone:dirt", 1], ["waystone:log", 1], ["waystone:leaves", 1], ["waystone:stone", 1],
			["waystone:sand", 2], ["waystone:clay", 3]],
		Journal.SAVOIR_FAIRE: [["waystone:planks", 1], ["waystone:workbench", 1], [Journal.FOUND_BASE, 1],
			["waystone:campfire", 2], [Journal.SUMMON_RAFT, 2], [Journal.TAKE_HELM, 2], [Journal.LIGHT_NIGHT, 2],
			["waystone:glass", 3]],
		Journal.ETAPES: [[Journal.FIRST_NIGHT, 1], [Journal.ONE_KM, 3]],
		Journal.BETES: [["waystone:moss_deer", 1, at.call(62, -41)], ["waystone:sand_crab", 2, at.call(214, 160)],
			["waystone:bustard", 3, at.call(-130, 75)]],
	}
	j.load_save(null)
	for cat: String in noted:
		for e: Array in noted[cat]:
			var entry := {Journal.ENTRY_DAY: e[1]}
			if e.size() > 2:
				entry[Journal.ENTRY_AT] = e[2]
			j.note(cat, e[0], entry)
			disc.claim(cat, e[0], me, e[1])
	# Découverts d'abord par un autre : le marais (Tom, la veille) et le daguet.
	disc.entries[Journal.CONTREES].erase("waystone:marsh")
	disc.claim(Journal.CONTREES, "waystone:marsh", CARNET_OTHER_FINDER, 3)
	disc.entries[Journal.BETES].erase("waystone:moss_deer")
	disc.claim(Journal.BETES, "waystone:moss_deer", CARNET_OTHER_FINDER, 1)
	# Ce qu'on a vécu avec elles.
	for key: String in j.entries[Journal.BETES]:
		j.entries[Journal.BETES][key][Journal.ENTRY_REGION] = Animals.species(key)["regions"][0]
	for fact: Array in [[Journal.FACT_CLOSE, 1], [Journal.FACT_WATCHED, 2], [Journal.FACT_PETTED, 2], [Journal.FACT_GIFT, 4]]:
		j.note_fact(Journal.BETES, "waystone:moss_deer", fact[0], fact[1])
	game.had_guests = true
	panel.mark_all_seen()
	# Notés depuis la dernière ouverture : ✦.
	j.note(Journal.MATIERES, "waystone:glowmoss", {Journal.ENTRY_DAY: 4})
	j.note(Journal.SAVOIR_FAIRE, "waystone:lantern", {Journal.ENTRY_DAY: 4})
	j.note(Journal.ETAPES, Journal.UNDERGROUND, {Journal.ENTRY_DAY: 4})
	j.stats = {Journal.STAT_ON_FOOT: 3214.0, Journal.STAT_BY_RAFT: 1388.0, Journal.STAT_HIGHEST: WS.SEA_LEVEL + 61,
		Journal.STAT_FARTHEST: 940, Journal.STAT_PLACED: 1204, Journal.STAT_GATHERED: 310, Journal.STAT_DAYS: 4}
	panel.world_time = CARNET_WORLD_TIME
	panel.open_journal()
	for step: Array in [["8h_carnet_contrees", JournalPanel.Tab.REGIONS, "waystone:marsh"],
			["8i_carnet_matieres", JournalPanel.Tab.MATERIALS, "waystone:sand"],
			["8j_carnet_savoir_faire", JournalPanel.Tab.SKILLS, "waystone:lantern"],
			["10u_carnet_betes", JournalPanel.Tab.BEASTS, "waystone:moss_deer"],
			["8k_carnet_voyages", JournalPanel.Tab.TRAVELS, ""]]:
		panel.select_tab(step[1])
		for i in panel.entry_count():
			panel.select_entry(i)
			if panel.selected_key() == step[2]:
				break
		await _settle(CARNET_SETTLE_FRAMES)
		if _wants([step[0]]):
			await _shot_ui(step[0])
	panel.close_journal()
	# Remis comme avant.
	panel.world_rules = saved_rules
	j.load_save(saved)
	disc.load_save(saved_disc)
	game.had_guests = saved_guests
	panel.mark_all_seen()
	await _settle(SKIP_SETTLE_FRAMES)


## Attend que la piste `key` soit affichée en entier (fondu terminé).
func _wait_piste(hud: Hud, key: String) -> void:
	var waited := 0
	while (hud.piste_key() != key or hud.piste_text() == "" or hud._piste_line.modulate.a < WS.PISTE_ALPHA - 0.01) \
			and waited < PISTE_MAX_FRAMES:
		await process_frame
		waited += 1
	if hud.piste_key() != key:
		_failures += 1
		push_error("piste « %s » attendue, « %s » affichée" % [key, hud.piste_key()])


## Vrai si les colonnes à `half` blocs autour de `center` sont de l'eau à la
## hauteur de `center` (sous la surface).
func _open_water(world: World, center: Vector3i, half: int) -> bool:
	for dx in range(-half, half + 1):
		for dz in range(-half, half + 1):
			if world.get_block(center + Vector3i(dx, 0, dz)) != Blocks.WATER:
				return false
	return true


## Tant que _sailing est vrai : Bastien (43) barre le radeau (consignes au
## serveur, comme son client) ; l'état des deux joueurs à bord arrive à
## WS.PLAYER_SYNC_RATE, comme celui de vrais joueurs (positions du serveur,
## Yuki dans le repère du radeau) ; la caméra (le joueur local, en vol) suit
## le radeau affiché, de côté.
func _sail(game: Node, raft: Raft) -> void:
	var server: GameServer = game.server
	var data: VehicleManager.RaftData = server.vehicles.rafts[raft.raft_id]
	var next_sync := 0
	while _sailing:
		var now := Time.get_ticks_msec()
		if now >= next_sync:
			next_sync = now + int(1000.0 / WS.PLAYER_SYNC_RATE)
			var xf := Raft.transform_at(data.position, data.yaw)
			game.receive_players_state([
				[43, xf * Raft.seat_local(), data.yaw, -0.1, Blocks.AIR, raft.raft_id, Raft.seat_local()],
				[44, xf * PASSEUR_HELM_PASSENGER, data.yaw, 0.0, Blocks.AIR, raft.raft_id, PASSEUR_HELM_PASSENGER]])
		var yaw := raft.global_rotation.y
		var f := Raft.forward_of(yaw)
		var r := f.cross(Vector3.UP)
		var seat := raft.seat_global_position()
		var eye := seat + r * PASSEUR_HELM_VIEW.x + f * PASSEUR_HELM_VIEW.z + Vector3(0, PASSEUR_HELM_VIEW.y, 0)
		_aim(server, game.local_player, eye, raft.global_transform * (Raft.seat_local() + PASSEUR_HELM_AIM))
		await process_frame

## Tient la barre de `peer` tant que _sailing : consignes (gaz, barre :
## `plan`) redonnées à chaque pas de physique, juste avant
## VehicleManager.step (physics_frame précède les _physics_process). Une
## fois par image ne suffisait pas : dès qu'une image prenait plus de
## WS.RAFT_INPUT_TIMEOUT à se dessiner (rendu logiciel chargé), le serveur
## coupait les gaz à chaque pas et le radeau n'avançait presque plus.
func _hold_helm(vehicles: VehicleManager, peer: int, plan: Vector2) -> void:
	while _sailing:
		vehicles.set_input(peer, plan.x, plan.y, Time.get_ticks_msec())
		await physics_frame


## Attend `seconds` de physique (et non d'images : leur durée est plafonnée
## à Engine.max_physics_steps_per_frame pas quand elles sont lentes).
func _sail_for(seconds: float) -> void:
	var start := Engine.get_physics_frames()
	while Engine.get_physics_frames() - start < seconds * Engine.physics_ticks_per_second:
		await process_frame


## Gaz et barre (x, y) de 7c et 8n : parmi les couples (en avant d'abord,
## virant d'un bord puis de l'autre, puis en arrière) dont le trajet, rejoué
## avec les règles de VehicleManager.step pendant `seconds`, ne touche
## jamais la rive, celui qui finit le plus au large (le premier à égalité).
## Tester seulement le point d'arrivée en ligne droite laissait le radeau
## virer droit sur elle.
func _helm_plan(vehicles: VehicleManager, data: VehicleManager.RaftData, seconds: float) -> Vector2:
	var dt := 1.0 / Engine.physics_ticks_per_second
	var plans: Array[Vector2] = [Vector2(PASSEUR_HELM_THROTTLE, PASSEUR_HELM_TURN),
		Vector2(PASSEUR_HELM_THROTTLE, -PASSEUR_HELM_TURN), Vector2(-PASSEUR_HELM_THROTTLE, PASSEUR_HELM_TURN),
		Vector2(-PASSEUR_HELM_THROTTLE, -PASSEUR_HELM_TURN)]
	var best := plans[0]
	var best_score := -1
	for plan in plans:
		var pos := data.position
		var yaw := data.yaw
		var speed := data.speed
		var clear := true
		for i in int(seconds / dt):
			speed = move_toward(speed, plan.x * WS.RAFT_SPEED, WS.RAFT_ACCELERATION * dt)
			var new_yaw := wrapf(yaw + plan.y * WS.RAFT_TURN_SPEED * dt, -PI, PI)
			if vehicles.can_float_at(pos, new_yaw):
				yaw = new_yaw
			var new_pos := pos + Raft.forward_of(yaw) * speed * dt
			if not vehicles.can_float_at(new_pos, yaw):
				clear = false
				break
			pos = new_pos
		if not clear:
			continue
		# Au large : points d'eau libre autour de l'arrivée.
		var score := 0
		for ring in range(1, PASSEUR_HELM_OPEN_RINGS + 1):
			for k in 8:
				var around := pos + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8.0) * ring * PASSEUR_HELM_OPEN_STEP
				if vehicles.can_float_at(around, yaw):
					score += 1
		if score > best_score:
			best = plan
			best_score = score
	if best_score < 0:
		push_warning("radeau : la rive de tous les côtés, il avance quand même")
	return best


## Pieds de quelqu'un debout au-dessus de `p` (sol, constructions comprises).
func _on_ground(world: World, p: Vector3) -> Vector3:
	var cell := _ground_cell(world, Vector2i(floori(p.x), floori(p.z)))
	return Vector3(p.x, cell.y, p.z)


## Le joueur (en vol) regarde `target` depuis `eye`.
func _aim(server: GameServer, player: Player, eye: Vector3, target: Vector3) -> void:
	_place(server, player, eye - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0))
	var d := target - eye
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Le joueur simulé `peer` va de `from` à `to` à `speed` blocs/s (sur le sol
## si `on_ground`), tant que _walking est vrai : son état arrive à
## WS.PLAYER_SYNC_RATE, comme celui d'un vrai joueur (lissé, animé par
## RemotePlayer).
func _walk_remote(game: Node, peer: int, from: Vector3, to: Vector3, speed: float, held: int,
		on_ground: bool = true) -> void:
	var d := to - from
	var yaw := atan2(-d.x, -d.z)
	# Temps du jeu (somme des pas d'image), pas l'horloge : sur une machine
	# lente, le moteur plafonne le pas d'image, et les avatars mesurent les
	# vitesses avec ce temps-là.
	var elapsed := 0.0
	var next_sync := 0.0
	while _walking:
		if elapsed >= next_sync:
			next_sync = elapsed + 1.0 / WS.PLAYER_SYNC_RATE
			var k := minf(elapsed * speed / d.length(), 1.0)
			var p := from.lerp(to, k)
			if on_ground:
				p = _on_ground(game.world, p)
			game.receive_players_state([[peer, p, yaw, 0.0, held]])
		await process_frame
		elapsed += game.get_process_delta_time()


## Attend PASSEUR_STRIDE_MIN (allure établie), puis que `rp` soit au plus
## grand de son pas (phase 1/4 ou 3/4), au plus PASSEUR_STRIDE_WAIT (temps
## du jeu, comme _walk_remote).
func _wait_stride(rp: RemotePlayer) -> void:
	var elapsed := 0.0
	while elapsed < PASSEUR_STRIDE_WAIT:
		var ph: float = fmod(rp.avatar._phase * 2.0, 1.0)
		if elapsed > PASSEUR_STRIDE_MIN and absf(ph - 0.5) < PASSEUR_STRIDE_TOLERANCE:
			return
		await process_frame
		elapsed += rp.get_process_delta_time()


## Colonne la plus proche de `from` (recherche en carrés de pas 8) qui vérifie
## `pred(col, c)`, ainsi que les quatre colonnes à `margin` blocs autour
## (on vise le cœur du biome). (-1, -1) si rien à moins de 1 200 blocs.
func _find_biome(shape: WorldShape, from: Vector3, pred: Callable, margin: int) -> Vector2i:
	var cx := floori(from.x)
	var cz := floori(from.z)
	for r in range(0, 1200, 8):
		for i in range(-r, r + 1, 8):
			for p: Vector2i in [Vector2i(cx + i, cz - r), Vector2i(cx + i, cz + r), Vector2i(cx - r, cz + i), Vector2i(cx + r, cz + i)]:
				if not WorldShape.is_inside(p.x, p.y) or not pred.call(shape.column(p.x, p.y), shape.continentalness(p.x, p.y)):
					continue
				var ok := true
				for d: Vector2i in [Vector2i(margin, 0), Vector2i(-margin, 0), Vector2i(0, margin), Vector2i(0, -margin)]:
					var q := p + d
					if not pred.call(shape.column(q.x, q.y), shape.continentalness(q.x, q.y)):
						ok = false
						break
				if ok:
					return p
	return Vector2i(-1, -1)


## Colonne de boue la plus proche de `from` (pas de 8) entourée d'un carré de
## boue de demi-côté MUD_PATCH_HALF, hors de l'eau (sous elle, c'est l'eau qu'on
## mesurerait : celle de l'aventure peinte cache le fond), ou null à plus de
## 1 200 blocs.
func _find_mud_patch(shape: WorldShape, from: Vector3) -> Variant:
	var cx := floori(from.x)
	var cz := floori(from.z)
	for r in range(0, 1200, 8):
		for i in range(-r, r + 1, 8):
			for p: Vector2i in [Vector2i(cx + i, cz - r), Vector2i(cx + i, cz + r), Vector2i(cx - r, cz + i), Vector2i(cx + r, cz + i)]:
				if _is_mud_patch(shape, p):
					return p
	return null


func _is_mud_patch(shape: WorldShape, p: Vector2i) -> bool:
	for dx in range(-MUD_PATCH_HALF, MUD_PATCH_HALF + 1):
		for dz in range(-MUD_PATCH_HALF, MUD_PATCH_HALF + 1):
			var col := shape.column(p.x + dx, p.y + dz)
			if col.z != Blocks.MUD or col.x != shape.surface_height(p.x, p.y) or col.x <= WS.SEA_LEVEL:
				return false
	return true


## Luminance moyenne (0 à 1) de la bande MEASURE_TOP – MEASURE_BOTTOM de la
## dernière capture (le sol devant le joueur, sans la barre de blocs).
func _ground_luminance() -> float:
	var img := _last_shot
	var w := img.get_width()
	var h := img.get_height()
	var sum := 0.0
	var n := 0
	for y in range(int(h * MEASURE_TOP), int(h * MEASURE_BOTTOM)):
		for x in w:
			sum += img.get_pixel(x, y).get_luminance()
			n += 1
	return sum / maxi(n, 1)


## Caméra à `dist` blocs au sud de la colonne visée et au-dessus, qui la regarde.
func _view(game: Node, shape: WorldShape, target: Vector2i, dist: float) -> void:
	var player: Player = game.local_player
	var th := float(shape.surface_height(target.x, target.y))
	var cam := Vector3(target.x + 0.5, 0.0, target.y + 0.5 + dist)
	cam.y = maxf(th + dist * 0.5, shape.surface_height(floori(cam.x), floori(cam.z)) + 4.0)
	cam.y = maxf(cam.y, WS.SEA_LEVEL + 4.0)
	# Rien entre la caméra et la cible : au-dessus du relief sur tout le trajet.
	for i in range(1, int(dist)):
		var q := Vector2(target.x, target.y).lerp(Vector2(cam.x, cam.z), float(i) / dist)
		cam.y = maxf(cam.y, shape.surface_height(floori(q.x), floori(q.y)) + 3.0)
	player.global_position = cam
	var d := Vector3(target.x + 0.5, th, target.y + 0.5) - (cam + Vector3(0, WS.PLAYER_EYE_HEIGHT, 0))
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await _settle(30)
	var waited := 0
	while not game.world.is_area_loaded(Vector3(target.x, th, target.y), 4) and waited < 1200:
		await process_frame
		waited += 1
	await _settle(240)


## Caméra (yeux du joueur) en `eye`, qui regarde `target` ; attend le terrain.
func _look(game: Node, eye: Vector3, target: Vector3) -> void:
	var player: Player = game.local_player
	player.global_position = eye - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	var d := target - eye
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await _settle(30)
	var waited := 0
	while not game.world.is_area_loaded(target, 4) and waited < 1200:
		await process_frame
		waited += 1
	await _settle(240)


## Un bloc de charbon qui affleure (de l'air à côté, et devant sur quelques
## blocs) près de `from` : [position, direction de l'air], ou null.
func _find_coal_face(shape: WorldShape, from: Vector3) -> Variant:
	var c0 := WorldFeatures.cell_of(floori(from.x), WS.ORE_CELL)
	var c1 := WorldFeatures.cell_of(floori(from.z), WS.ORE_CELL)
	for r in range(0, 150):
		for i in range(-r, r + 1):
			for c: Vector2i in [Vector2i(c0 + i, c1 - r), Vector2i(c0 + i, c1 + r), Vector2i(c0 - r, c1 + i), Vector2i(c0 + r, c1 + i)]:
				var cell := WorldFeatures.ore_cell(shape, c.x, c.y)
				if cell.z == 0:
					continue
				for dx in range(-cell.z, cell.z + 1):
					for dz in range(-cell.z, cell.z + 1):
						var x := cell.x + dx
						var z := cell.y + dz
						var col := shape.column(x, z)
						var span := WorldFeatures.ore_span_in(cell, x, z, col.x, col.y, col.z)
						for y in range(span.x, span.y):
							for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
								var open := true
								for k in range(1, 4):
									if shape.block_at(x + d.x * k, y, z + d.z * k) != Blocks.AIR:
										open = false
										break
								if open:
									return [Vector3i(x, y, z), d]
	return null


## Case d'air posée sur le sol de la colonne `c` (constructions comprises).
func _ground_cell(world: World, c: Vector2i) -> Vector3i:
	var cell := Vector3i(c.x, world.shape.surface_height(c.x, c.y), c.y)
	while world.get_block(cell) != Blocks.AIR:
		cell += Vector3i.UP
	while not Blocks.is_solid(world.get_block(cell + Vector3i.DOWN)):
		cell += Vector3i.DOWN
	return cell


## Mur de PATTERN_WALL_HEIGHT blocs de haut devant `center` (vers -Z), une
## colonne par entrée de PATTERN_WALL, posé par le serveur ; la caméra se
## place ensuite face au mur, à PATTERN_WALL_DISTANCE blocs. Rend le pied de
## chaque colonne (pour _remove_pattern_wall).
func _build_pattern_wall(server: GameServer, player: Player, center: Vector2i) -> Array[Vector3i]:
	var feet: Array[Vector3i] = []
	var game_world: World = _game.world
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	for id: int in PATTERN_WALL:
		sp.inventory.add(id, PATTERN_WALL_HEIGHT)
	var z := center.y - PATTERN_WALL_DISTANCE
	var x0 := center.x - PATTERN_WALL.size() / 2
	for i in PATTERN_WALL.size():
		var cell := _ground_cell(game_world, Vector2i(x0 + i, z))
		feet.append(cell)
		_place(server, player, Vector3(cell) + Vector3(0.5, 1.0, PATTERN_WALL_DISTANCE / 2.0))
		for dy in PATTERN_WALL_HEIGHT:
			server.handle_place(WS.SERVER_PEER_ID, cell + Vector3i(0, dy, 0), PATTERN_WALL[i])
	var ground := game_world.shape.surface_height(center.x, z)
	_place(server, player, Vector3(center.x + 0.5, ground + PATTERN_WALL_EYE, center.y + 0.5))
	player.rotation.y = 0.0 # regarde vers -Z
	player.head.rotation.x = PATTERN_WALL_PITCH
	await _settle(5)
	return feet


## Colonnes de blocs (`columns` : ids de bas en haut) devant `center` (vers
## -Z), écrites dans le monde comme si on l'avait chargé d'une sauvegarde (ids
## inconnus gardés tels quels) ou comme le serveur pose les pierres de chemin ;
## la caméra se place face à elles. Rend le pied de chaque colonne.
func _build_block_columns(player: Player, center: Vector2i, columns: Array) -> Array[Vector3i]:
	var feet: Array[Vector3i] = []
	var game_world: World = _game.world
	var z := center.y - UNKNOWN_SHOT_DISTANCE
	# Écrits sans passer par les règles du serveur : jamais dans la zone d'une
	# pierre de chemin (plus loin vers +X).
	while _columns_guarded(game_world, Vector2i(center.x - columns.size() / 2, z), columns):
		center.x += columns.size() + 1
	var x0 := center.x - columns.size() / 2
	for i in columns.size():
		var cell := _ground_cell(game_world, Vector2i(x0 + i, z))
		feet.append(cell)
		for dy in (columns[i] as Array).size():
			game_world.apply_block_change(cell + Vector3i(0, dy, 0), columns[i][dy])
	var ground := game_world.shape.surface_height(center.x, z)
	_place(_game.server, player, Vector3(center.x + 0.5, ground + UNKNOWN_SHOT_EYE, center.y + 0.5))
	player.rotation.y = 0.0 # regarde vers -Z
	player.head.rotation.x = UNKNOWN_SHOT_PITCH
	return feet


## Vrai si une colonne de `columns` posée à partir de `start` (vers +X)
## tomberait dans la zone protégée d'une pierre de chemin.
func _columns_guarded(game_world: World, start: Vector2i, columns: Array) -> bool:
	for i in columns.size():
		var cell := _ground_cell(game_world, Vector2i(start.x + i, start.y))
		for dy in (columns[i] as Array).size():
			if _guarded(cell + Vector3i(0, dy, 0)):
				return true
	return false


## Vrai si `cell` est dans la zone protégée d'une pierre de chemin : les
## captures qui écrivent des blocs sans passer par les règles du serveur
## (_set_block, apply_block_change) n'y touchent pas.
func _guarded(cell: Vector3i) -> bool:
	var keeper: WaystoneKeeper = _game.server.waystone_keeper
	if keeper.build_refusal(cell) == "":
		return false
	push_warning("capture : %s est dans la zone d'une pierre de chemin, pas de bloc posé" % cell)
	return true


## Noms des captures des sites (9s_site_forest…), dans l'ordre de Biomes.LAND.
static func _waystone_site_shots() -> Array:
	var out := []
	for b: int in Biomes.LAND:
		out.append(WAYSTONE_SITE_PREFIX + str(Biomes.DEFS[b]["key"]))
	return out


## Captures des pierres posées par le serveur (WAYSTONE_SHOTS et les sites).
## Le rallumage de 9e à 9h est fait même sans ces captures (--only).
func _waystone_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var world: World = game.world
	var keeper := server.waystone_keeper
	if not keeper.is_active():
		if _wants(WAYSTONE_SHOTS + _waystone_site_shots()):
			_failures += 1
			push_error("9c, 9d, 9s : pas de pierres de chemin dans ce monde")
		return
	var st := keeper.state
	var spawn := server.spawn_point
	player.flying = true
	if _wants(["9c_arrivee_pierre_mere"]):
		if st.mother.placed:
			_place(server, player, spawn)
			await _wait_loaded(world, Vector3(st.mother.pos))
			_look_at(player, Vector3(st.mother.heart()) + Vector3(0.5, 0.0, 0.5))
			await _settle(WAYSTONE_SETTLE_FRAMES)
			print("  9c : Pierre-Mère en %s, à %.1f blocs de l'arrivée"
				% [st.mother.pos, Vector2(st.mother.pos.x + 0.5 - spawn.x, st.mother.pos.z + 0.5 - spawn.z).length()])
			await _shot("9c_arrivee_pierre_mere")
		else:
			push_warning("9c : la Pierre-Mère n'a pas de bloc dans ce monde")
	var nearest := _nearest_stone(st, spawn, "")
	if _wants(["9d_pierre_endormie"]) and nearest != null:
		await _view_stone(server, player, nearest, WAYSTONE_NEAR_VIEW, "9d_pierre_endormie")
	if nearest != null:
		await _relight_shots(game, player, nearest)
	for b: int in Biomes.LAND:
		var shot_name: String = WAYSTONE_SITE_PREFIX + str(Biomes.DEFS[b]["key"])
		if not _wants([shot_name]):
			continue
		var s := _nearest_stone(st, spawn, WaystoneSites.biome_key(b))
		if s == null:
			push_warning("%s : aucune pierre dans ce biome" % shot_name)
			continue
		await _view_stone(server, player, s, WAYSTONE_SITE_VIEW, shot_name)


## Rallumer la pierre `s` (RELIGHT_SHOTS). L'offrande est toujours faite
## (préparation du monde, comme avec --only) ; sans ces captures, ni
## attente ni Pierre-Mère écoutée (rien côté serveur), et la carte de
## texte est fermée.
func _relight_shots(game: Node, player: Player, s: Waystones.Stone) -> void:
	var server: GameServer = game.server
	var world: World = game.world
	var me := WS.SERVER_PEER_ID
	var sp: ServerPlayer = server.get_player(me)
	var id := Waystones.offering_id(s)
	if id < 0:
		push_warning("9e à 9h : l'offrande de %s est inconnue de ce jeu" % s.key)
		return
	var top := s.top()
	player.flying = true
	_place(server, player, _offer_spot(world, s))
	if _wants(RELIGHT_SHOTS):
		await _wait_loaded(world, Vector3(s.pos))
	_look_at(player, Vector3(top) + Vector3(0.5, 0.5, 0.5))
	sp.inventory.remove(id, sp.inventory.get_count(id))
	sp.inventory.add(id, RELIGHT_SHOT_HAVE)
	server._send_inventory(sp)
	game.hud.clear_notifications()
	await _settle_for(["9e_aide_offrande"], WAYSTONE_SETTLE_FRAMES)
	print("  9e : %s, aide « %s »" % [s.key, game.hud.hint_text()])
	await _shot("9e_aide_offrande")
	sp.inventory.add(id, s.amount - RELIGHT_SHOT_HAVE)
	server._send_inventory(sp)
	game.hud.clear_notifications()
	var refusal := server.handle_offer(me, top)
	if refusal != "":
		_failures += 1
		push_error("9f : offrande refusée à %s (%s)" % [s.key, refusal])
		return
	game.hud._text_queue_from = 0 # la carte tout de suite, sans attendre que la pierre s'allume
	if _wants(["9f_fragment_carte"]):
		await _wait_text_card()
		print("  9f : fragment %s, carte %s" % [s.fragment, game.hud.text_card()])
		await _shot("9f_fragment_carte")
	await _wait_ignited(top)
	if not _wants(["9f_fragment_carte"]):
		game.hud._text_card.visible = false
		game.hud.clear_notifications()
	if _wants(["9g_pierre_rallumee_nuit"]):
		game.hud.clear_notifications()
		await _view_stone(server, player, s, WAYSTONE_NEAR_VIEW, "9g_pierre_rallumee_nuit", NIGHT_TIME)
	if not _wants(["9h_ecouter_mere"]):
		return
	var m := server.waystone_keeper.state.mother
	if not m.placed:
		push_warning("9h : la Pierre-Mère n'a pas de bloc dans ce monde")
		return
	var heart := m.heart()
	var beside_z := heart.z + WS.MOTHER_GUARD_HALF + 1
	_place(server, player, Vector3(heart.x + 0.5, maxi(heart.y - 1, world.standing_y(heart.x, beside_z)), beside_z - 0.5))
	await _wait_loaded(world, Vector3(heart))
	_look_at(player, Vector3(heart) + Vector3(0.5, 0.5, 0.5))
	await _settle_for(["9h_ecouter_mere"], WAYSTONE_SETTLE_FRAMES)
	game.hud.clear_notifications()
	if player.targeted_stone() != WS.MOTHER_KEY:
		player.interaction.target = heart
	player.interact()
	await _wait_text_card()
	print("  9h : %s" % [game.hud.text_card()])
	await _shot("9h_ecouter_mere")


## Devant la pierre `s`, à deux blocs, côté libre, à portée de son haut.
static func _offer_spot(world: World, s: Waystones.Stone) -> Vector3:
	var top := s.top()
	for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		var y := world.standing_y(top.x + d.x, top.z + d.y)
		if y <= top.y + 1:
			return Vector3(top.x + d.x + 0.5, maxi(y, top.y - 1), top.z + d.y + 0.5)
	return Vector3(top.x + 2.5, top.y + 1, top.z + 0.5)


## Le sac avec des provisions (ITEM_SHOTS), devant le totem, l'établi et le feu
## de camp : d'abord quelques trouvailles (il manque de quoi cuire la tourte),
## puis un sac plus léger avec de quoi cuisiner, une galette déjà faite et une
## hache (toutes les sections à la fois). L'inventaire est remis comme avant.
func _item_shots(game: Node) -> void:
	var server: GameServer = game.server
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var bag: BagPanel = game.hud.bag_panel
	var inventory := sp.inventory.to_save()
	var finds := {"waystone:berries": 3, "waystone:mushroom": 2, "waystone:seeds": 5, "waystone:feather": 1}
	for key: String in finds:
		sp.inventory.add_item(key, finds[key])
	server._send_inventory(sp)
	game.hud.clear_notifications()
	game.hud.open_bag()
	bag.hover("waystone:berries")
	await _settle_for(["10h_sac_provisions"], 10)
	await _shot("10h_sac_provisions")
	sp.inventory.load_dict({"waystone:stone": 12, "waystone:log": 5, "waystone:planks": 8, "waystone:berries": 4,
		"waystone:mushroom": 2, "waystone:seeds": 5, "waystone:egg": 2, "waystone:axe": 1})
	server.handle_craft(WS.SERVER_PEER_ID, "seed_cake", 1)
	game.hud.clear_notifications()
	bag.hover("waystone:seed_cake")
	await _settle_for(["10i_recette_feu"], 10)
	var row := bag.get_recipe_row("seed_cake")
	bag._recipe_scroll.ensure_control_visible(row)
	await _settle(2)
	await _shot("10i_recette_feu")
	if not bag._recipe_scroll.get_global_rect().grow(1.0).encloses(row.get_global_rect()):
		_failures += 1
		push_error("10i : la recette au feu n'est pas dans la partie visible de la liste")
	bag.close_bag()
	sp.inventory.load_dict(inventory)
	server._send_inventory(sp)
	game.hud.clear_notifications()


## Les outils (TOOL_SHOTS) : le sac, puis un arbre coupé d'un clic. Le joueur,
## l'inventaire et l'arbre sont remis comme avant.
func _tool_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var bag: BagPanel = game.hud.bag_panel
	var inventory := sp.inventory.to_save()
	var journal := sp.journal.to_save()
	sp.inventory.load_dict({"waystone:stone": 12, "waystone:log": 5, "waystone:planks": 8, "waystone:cut_stone": 4,
		"waystone:berries": 4, "waystone:shed_antler": 1, "waystone:feather": 2, "waystone:axe": 1, "waystone:pickaxe": 1})
	server._send_inventory(sp)
	if _wants(["10w_sac_outils"]):
		game.hud.clear_notifications()
		game.hud.open_bag()
		bag.hover("waystone:axe")
		await _settle(10)
		await _shot("10w_sac_outils")
		bag.close_bag()
	if _wants(["10x_hache_tronc_avant", "10x_hache_tronc_apres"]):
		var back := player.global_position
		var yaw := player.rotation.y
		var pitch := player.head.rotation.x
		var flying := player.flying
		var view := _tool_tree(game)
		if view.is_empty():
			push_warning("10x_hache_tronc : aucun arbre dégagé")
		else:
			var foot: Vector3i = view["foot"]
			player.flying = true
			_place(server, player, view["from"])
			var to := Vector3(foot) + Vector3(0.5, float(view["height"]) * 0.5, 0.5) \
				- (player.global_position + Vector3(0, WS.PLAYER_EYE_HEIGHT, 0))
			player.rotation.y = atan2(-to.x, -to.z)
			player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
			await _wait_horizon(game.world, player.global_position)
			game.hud.clear_notifications()
			player.arms.play_gesture(WS.GESTURE_DIG, "waystone:axe")
			player.arms._tool_left = TOOL_HOLD_SECONDS
			await _settle(30)
			await _shot("10x_hache_tronc_avant")
			player.interaction.target = foot
			player.interaction.try_break()
			player.arms._tool_left = TOOL_HOLD_SECONDS
			await _settle(30)
			await _shot("10x_hache_tronc_apres")
			player.arms._tool_left = 0.0
			for i in int(view["height"]):
				server._set_block(foot + Vector3i(0, i, 0), Blocks.LOG)
		player.flying = flying
		_place(server, player, back)
		player.rotation.y = yaw
		player.head.rotation.x = pitch
	sp.inventory.load_dict(inventory)
	server._send_inventory(sp)
	sp.journal.load_save(journal)
	game.journal.load_save(sp.journal.to_network())
	game.hud.clear_notifications()


## Arbre d'origine proche du joueur, d'au moins TOOL_TREE_HEIGHT troncs, libre
## d'être cassé et vu d'une place de plain-pied sans rien entre les deux :
## {"foot", "height", "from"}, ou {}.
func _tool_tree(game: Node) -> Dictionary:
	var world: World = game.world
	var server: GameServer = game.server
	var from: Vector3 = game.local_player.global_position
	var ccx := WorldFeatures.cell_of(floori(from.x), WS.TREE_CELL)
	var ccz := WorldFeatures.cell_of(floori(from.z), WS.TREE_CELL)
	var key := server.get_player(WS.SERVER_PEER_ID).key
	for r in TOOL_TREE_SEARCH:
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var t := WorldFeatures.tree_cell(world.shape, ccx + dx, ccz + dz)
				if t.w - t.z < TOOL_TREE_HEIGHT:
					continue
				var foot := Vector3i(t.x, t.z, t.y)
				var free := true
				for i in t.w - t.z:
					var pos := foot + Vector3i(0, i, 0)
					free = free and world.edits.get_raw_block(pos) < 0 and server.waystone_keeper.build_refusal(pos).is_empty() \
						and server.bases.build_refusal(key, pos).is_empty()
				if not free:
					continue
				for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
					var clear := world.shape.surface_height(t.x + d.x * TOOL_TREE_GAP, t.y + d.y * TOOL_TREE_GAP) == t.z
					for k in range(1, TOOL_TREE_GAP + 1):
						for y in range(t.z, t.z + 3):
							clear = clear and not Blocks.is_solid(world.get_block(Vector3i(t.x + d.x * k, y, t.y + d.y * k)))
					if clear:
						return {"foot": foot, "height": t.w - t.z,
							"from": Vector3(t.x + d.x * TOOL_TREE_GAP + 0.5, t.z, t.y + d.y * TOOL_TREE_GAP + 0.5)}
	return {}


## Les bêtes (ANIMAL_SHOTS), vues d'abord du point d'arrivée ; le joueur y est
## remis ensuite, tourné comme avant.
func _animal_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var world: World = game.world
	var keeper := server.animal_keeper
	var field: AnimalField = game.animal_field
	var home := player.global_position
	var yaw := player.rotation.y
	var pitch := player.head.rotation.x
	var waited := 0
	while (not keeper._welcome_awake() or field.views.is_empty()) and waited < ANIMALS_WAIT_FRAMES:
		await process_frame
		waited += 1
	if not keeper._welcome_awake():
		_failures += 1
		push_error("10f : le troupeau d'accueil ne s'est pas éveillé")
		return
	var herd: AnimalKeeper.Herd = keeper.herds[keeper._welcome["key"]]
	if _wants(["10f_troupeau_accueil", "10f2_troupeau_accueil_nuit"]):
		await _wait_loaded(world, _herd_middle(herd))
		# Vers celles qui se voient d'ici : aucune, la capture est ratée.
		var eye := player.head.global_position
		var in_view := herd.beasts.filter(func(b: AnimalKeeper.Beast) -> bool: return _beast_in_view(world, eye, b))
		if in_view.is_empty():
			_failures += 1
			push_error("10f : aucune bête du troupeau d'accueil n'est en vue du point d'arrivée")
		var middle := Vector3.ZERO
		for b: AnimalKeeper.Beast in in_view:
			middle += b.pos / in_view.size()
		# Un peu au-dessus d'elles : le viseur cacherait une petite bête.
		_look_at(player, (middle if not in_view.is_empty() else _herd_middle(herd)) + Vector3(0, ANIMALS_LOOK_ABOVE, 0))
		field.draw_distance = WS.QUALITY_PRESETS[WS.QUALITY_LOW]["animal_distance"]
		await _settle(ANIMALS_SETTLE_FRAMES)
		await _shot("10f_troupeau_accueil")
		await _shot("10f2_troupeau_accueil_nuit", NIGHT_TIME)
		for b in herd.beasts:
			var v := field.view_of(b.net_id, b.generation)
			var clear := in_view.has(b)
			print("  10f : %s à %.0f blocs, %s, %s%s" % [b.key, b.pos.distance_to(eye),
				"dessinée" if v != null and v.visible else "PAS dessinée",
				"à l'écran en %s" % player.camera.unproject_position(b.pos).round() if clear else "cachée par un bloc",
				", derrière %d élément(s) décoratif(s)" % _props_between(world, eye, [b.pos + Vector3.UP * 0.2, b.pos + Vector3.UP * _beast_height(b)]) if clear else ""])
			if v == null or not v.visible:
				_failures += 1
				push_error("10f : %s pas dessinée en qualité basse" % b.key)
		field.draw_distance = VisualSettings.get_value("animal_distance")
	if _wants(["10g_troupeaux_au_loin"]):
		player.flying = true
		var eye := home + Vector3(0, ANIMALS_HIGH_EYE, 0)
		_place(server, player, eye)
		await _settle(ANIMALS_SETTLE_FRAMES)
		var best := 0
		var target := herd.beasts[0].pos
		var clear := keeper.all_beasts().filter(func(b: AnimalKeeper.Beast) -> bool: return _beast_in_view(world, eye + Vector3.UP * WS.PLAYER_EYE_HEIGHT, b))
		for i in ANIMALS_HIGH_DIRECTIONS:
			var dir := Vector2.from_angle(TAU * i / ANIMALS_HIGH_DIRECTIONS)
			var middle := Vector3.ZERO
			var n := 0
			for b: AnimalKeeper.Beast in clear:
				var to := Vector2(b.pos.x - eye.x, b.pos.z - eye.z)
				if to.length() >= ANIMALS_HIGH_MIN and b.pos.distance_to(eye) <= field.draw_distance and absf(dir.angle_to(to)) <= ANIMALS_HIGH_SPREAD:
					middle += b.pos
					n += 1
			if n > best:
				best = n
				target = middle / n
		await _wait_loaded(world, target)
		_look_at(player, target + Vector3(0, ANIMALS_LOOK_ABOVE * 2.0, 0))
		await _settle(ANIMALS_SETTLE_FRAMES)
		await _shot("10g_troupeaux_au_loin")
		print("  10g : %d bêtes en vue devant (%d de tous les côtés), %s" % [best, clear.size(), field.debug_text()])
		if best == 0:
			_failures += 1
			push_error("10g : aucune bête en vue entre %d blocs et la distance d'affichage" % ANIMALS_HIGH_MIN)
	if _wants(TOUCH_SHOTS):
		player.flying = true
		await _touch_shots(game, player, herd)
	_place(server, player, home)
	player.flying = false
	player.rotation.y = yaw
	player.head.rotation.x = pitch
	await _wait_loaded(world, home)
	await _settle(ANIMALS_SETTLE_FRAMES)


## Une bête du troupeau `herd` visée, approchée puis frappée (TOUCH_SHOTS).
func _touch_shots(game: Node, player: Player, herd: AnimalKeeper.Herd) -> void:
	var server: GameServer = game.server
	var interaction := player.interaction
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var inventory := sp.inventory.to_save()
	var beast: AnimalView = null
	for b in herd.beasts:
		var size: Vector3 = b.herd.def["size"]
		var heart := b.pos + Vector3.UP * size.y * 0.5
		for i in TOUCH_SIDES:
			var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / TOUCH_SIDES)
			var eye := b.pos + out * (maxf(size.x, size.z) * 0.5 + TOUCH_GAP) + Vector3.UP * WS.PLAYER_EYE_HEIGHT
			var side := out.cross(Vector3.UP) * maxf(size.x, size.z) * 0.5
			if beast != null or not [-side, Vector3.ZERO, side].all(func(off: Vector3) -> bool: return _open_between(game.world, eye, heart + off)):
				continue
			_place(server, player, eye - Vector3.UP * WS.PLAYER_EYE_HEIGHT)
			await _wait_loaded(game.world, heart)
			_look_at(player, heart)
			await _settle(ANIMALS_SETTLE_FRAMES)
			if interaction.beast() == game.animal_field.view_of(b.net_id, b.generation):
				beast = interaction.beast()
	if beast == null:
		_failures += 1
		push_error("10j : aucune bête du troupeau d'accueil n'est visible de près")
		return
	game.hud.clear_notifications()
	await _shot("10j_viser_bete")
	print("  10j : %s, « %s »" % [beast.species_key, game.hud.hint_text()])
	player.interact()
	await _wait_seconds(TEND_SHOT_SECONDS)
	if _wants(["10k_present"]):
		await _shot_ui("10k_present")
	print("  10k : %s" % [game.hud.get_notification_texts()])
	await _wait_seconds(WS.AVATAR_TEND_TIME)
	game.hud.clear_notifications()
	interaction.hit_beast()
	await _wait_seconds(PUFF_SHOT_SECONDS)
	if _wants(["10l_frapper"]):
		await _shot_ui("10l_frapper")
	print("  10l : « %s », %d bouffée(s)" % [game.hud.hint_text(), game.animal_field.puffs_made])
	await _wait_seconds(AnimalPuff.LIFE)
	sp.inventory.load_dict(inventory)
	server._send_inventory(sp)
	game.hud.clear_notifications()


## Les bêtes de près et en troupeau (BEAST_SHOTS), sur l'île encore intacte ;
## le joueur est remis au départ ensuite, tourné comme avant.
func _beast_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var keeper := server.animal_keeper
	var field: AnimalField = game.animal_field
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var home := player.global_position
	var yaw := player.rotation.y
	var pitch := player.head.rotation.x
	player.flying = true
	for key in Animals.keys():
		var name := "10s_bete_" + key.get_slice(":", 1)
		if not _wants([name, name + "_nuit"]):
			continue
		var b := await _go_to_beast(game, player, key, name)
		if b != null:
			if b.moves == AnimalGround.Moves.SWIM:
				await _shot_surfaced(field, b, name)
			else:
				await _shot(name)
			if BEAST_SHOTS.has(name + "_nuit"):
				await _shot(name + "_nuit", NIGHT_TIME)
	if _wants(["10t_bete_alerte"]):
		var b := await _go_to_beast(game, player, "waystone:moss_deer", "10t_bete_alerte", 1.8)
		if b != null:
			for other in b.herd.beasts:
				other.activity = AnimalBrain.Activity.GRAZE
			b.activity = AnimalBrain.Activity.ALERT
			await _settle(ANIMALS_SETTLE_FRAMES)
			await _shot("10t_bete_alerte")
			for other in b.herd.beasts:
				other.activity = AnimalBrain.Activity.REST
	if _wants(["10t_bete_present_pret", "10t_bete_present_donne"]):
		var b := await _go_to_beast(game, player, "waystone:crest_goat", "10t_bete_present")
		if b != null:
			await _shot("10t_bete_present_pret")
			var gifts: Variant = sp.animal_gifts.to_save()
			sp.animal_gifts.note(b.key, b.herd.def["key"], DayCycle.day_number(server.world_time))
			await _settle(ANIMALS_SETTLE_FRAMES)
			await _shot("10t_bete_present_donne")
			sp.animal_gifts.load_save(gifts)
	if _wants(["10z_troupeau_nuit"]):
		if await _go_to_herd(game, player, "waystone:bustard", HERD_VIEW_DISTANCE, "10z_troupeau_nuit") != null:
			await _shot("10z_troupeau_nuit", NIGHT_TIME)
	if _wants(["10z2_rainettes_nuit"]):
		if await _go_to_herd(game, player, "waystone:glow_frog", HERD_VIEW_DISTANCE, "10z2_rainettes_nuit") != null:
			await _shot("10z2_rainettes_nuit", NIGHT_TIME)
	if _wants(["10p_troupeau_lod", "10q_betes_qualite_basse"]):
		var herd := await _go_to_herd(game, player, "waystone:bustard", field.lod_distance, "10p_troupeau_lod")
		if herd != null:
			# Le passage au dessin lointain, au milieu du troupeau.
			var eye := player.camera.global_position
			var far: Array = herd.beasts.map(func(b: AnimalKeeper.Beast) -> float: return b.pos.distance_to(eye))
			far.sort()
			field.clear()
			field.lod_distance = (float(far[far.size() / 2 - 1]) + float(far[far.size() / 2])) * 0.5
			await _settle(ANIMALS_SETTLE_FRAMES)
			await _shot("10p_troupeau_lod")
			print("  10p : %s ; passage à %.0f blocs, troupeau de %.0f à %.0f" % [field.debug_text(), field.lod_distance, far[0], far[-1]])
			field.apply_quality(WS.QUALITY_LOW)
			await _settle(ANIMALS_SETTLE_FRAMES)
			await _shot("10q_betes_qualite_basse")
			print("  10q : %s" % field.debug_text())
			field.apply_quality(VisualSettings.quality())
	if _wants(["10za_photo_betes"]):
		var herd := await _go_to_herd(game, player, "waystone:bustard", PHOTO_BEAST_AWAY, "10za_photo_betes")
		if herd != null:
			var rig := player.camera_rig
			var middle := _herd_middle(herd)
			rig.enter_photo()
			var from := rig.camera.global_position
			var at := middle + (from - middle).normalized() * HERD_VIEW_DISTANCE * 0.7
			at.y = maxf(at.y, middle.y + 1.0)
			for i in 40:
				rig.move_photo_camera(from.lerp(at, (i + 1) / 40.0))
			var d := middle + Vector3(0, 0.5, 0) - rig.camera.global_position
			rig.look_photo(atan2(d.y, Vector2(d.x, d.z).length()), atan2(-d.x, -d.z))
			await _settle(ANIMALS_SETTLE_FRAMES)
			await _shot("10za_photo_betes")
			print("  10za : caméra à %.1f blocs du joueur, %s" % [rig.camera.global_position.distance_to(from), field.debug_text()])
			rig.leave_photo()
	_place(server, player, home)
	player.flying = false
	player.rotation.y = yaw
	player.head.rotation.x = pitch
	await _wait_loaded(game.world, home)
	await _settle(ANIMALS_SETTLE_FRAMES)
	game.hud.clear_notifications()


## Capture d'une bête qui nage au moment où son dos sort de l'eau (elle roule d'un
## creux à l'autre : un instant pris au hasard ne montrerait que son aileron).
func _shot_surfaced(field: AnimalField, b: AnimalKeeper.Beast, shot_name: String) -> void:
	if not _wants([shot_name]):
		return
	_game.server.set_world_time(_time)
	await _settle(SKY_SETTLE_FRAMES)
	var v := field.view_of(b.net_id, b.generation)
	var up := WS.ANIMAL_SWIM_RISE * (b.herd.def["size"] as Vector3).y * SURFACED_RISE
	var frames := 0
	while frames < ANIMALS_WAIT_FRAMES and (v == null or not is_instance_valid(v) or v.part(AnimalMesh.BODY) == null
			or (v.part(AnimalMesh.BODY).get_parent() as Node3D).position.y < up):
		await process_frame
		v = field.view_of(b.net_id, b.generation)
		frames += 1
	if frames >= ANIMALS_WAIT_FRAMES:
		_failures += 1
		push_error("%s : %s n'est pas remontée" % [shot_name, b.key])
	await _shot_ui(shot_name)


## Des marsouins près du radeau, puis une curieuse au bord d'une base
## (BEAST_LATE_SHOTS).
func _beast_late_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var world: World = game.world
	var keeper := server.animal_keeper
	player.flying = true
	if _wants(["10r_marsouins_radeau"]):
		var herd := await _go_to_herd(game, player, "waystone:porpoise", HERD_VIEW_DISTANCE, "10r_marsouins_radeau")
		if herd != null:
			var eye := player.head.global_position
			var middle := _herd_middle(herd)
			var side := (eye - middle).slide(Vector3.UP).normalized()
			# Le radeau à côté d'elles, pas dessus ; l'œil au-dessus du pont.
			var at := middle + side * HERD_VIEW_DISTANCE
			at.y = WS.SEA_LEVEL
			_place(server, player, at + Vector3(0, 2, 0))
			var refusal := server.handle_summon_raft(WS.SERVER_PEER_ID, at, atan2(side.x, side.z))
			if not refusal.is_empty():
				_failures += 1
				push_error("10r : %s" % refusal)
			_place(server, player, at + side * 4.0 + Vector3(0, 2.6, 0))
			_look_at(player, middle + side * 2.0)
			await _settle(ANIMALS_SETTLE_FRAMES)
			game.hud.clear_notifications()
			var nearest := herd.beasts[0]
			for b in herd.beasts:
				if b.pos.distance_to(eye) < nearest.pos.distance_to(eye):
					nearest = b
			await _shot_surfaced(game.animal_field, nearest, "10r_marsouins_radeau")
	if _wants(["10zb_bord_de_base"]):
		var herd := await _go_to_herd(game, player, "waystone:bustard", HERD_VIEW_DISTANCE, "10zb_bord_de_base")
		var totem := Vector3i.MAX
		var out := Vector3i.ZERO
		if herd != null:
			var a: Vector3i = herd.data["anchor"]
			for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var cell := a - d * (WS.BASE_ZONE_HALF + 4)
				cell.y = world.shape.surface_height(cell.x, cell.z)
				if totem == Vector3i.MAX and cell.y > WS.SEA_LEVEL and server.bases.creation_refusal(server.get_player(WS.SERVER_PEER_ID), cell).is_empty():
					totem = cell
					out = d
		if totem == Vector3i.MAX:
			_failures += 1
			push_error("10zb : aucune place pour une base près d'un troupeau curieux")
			return
		var rect := BaseZone.rect(totem)
		server.bases.create(ServerPlayer.new(77, "Fleur", ""), totem)
		keeper.zones_changed(rect)
		# Au bord de la zone, une rangée de planches (dans la zone).
		var anchor: Vector3i = herd.data["anchor"]
		var edge := Vector3i(clampi(anchor.x, rect.position.x, rect.end.x - 1), 0, clampi(anchor.z, rect.position.y, rect.end.y - 1))
		var across := Vector3i(out.z, 0, out.x)
		for i in range(-BASE_EDGE_PLANKS, BASE_EDGE_PLANKS + 1):
			var p := edge + across * i
			p.y = world.shape.surface_height(p.x, p.z) - 1
			if not _guarded(p):
				server._set_block(p, Blocks.PLANKS)
		var stand := edge - out * BASE_EDGE_INSIDE
		stand.y = world.shape.surface_height(stand.x, stand.z)
		_place(server, player, Vector3(stand) + Vector3(0.5, 0, 0.5))
		_look_at(player, Vector3(edge + out) + Vector3(0.5, 0.6, 0.5) + Vector3.UP * stand.y)
		await _settle(ANIMALS_SETTLE_FRAMES)
		var sp := server.get_player(WS.SERVER_PEER_ID)
		var now := Time.get_ticks_msec()
		keeper.frozen = false
		for i in roundi(BASE_EDGE_SECONDS / BEAST_LIFE_FRAME):
			now += roundi(BEAST_LIFE_FRAME * 1000.0)
			if i % 6 == 0:
				sp.accept_reported_position(player.global_position, now)
			keeper.step(BEAST_LIFE_FRAME, now)
			if i % 600 == 0:
				await process_frame
		keeper.frozen = true
		var nearest: AnimalKeeper.Beast = null
		for b in herd.beasts:
			if nearest == null or b.pos.distance_to(player.global_position) < nearest.pos.distance_to(player.global_position):
				nearest = b
			if BaseZone.contains(totem, b.column.x, b.column.y):
				_failures += 1
				push_error("10zb : %s dans la zone de base" % b.key)
			for other in herd.beasts:
				if other.rank < b.rank and not other.moving and not b.moving and other.column == b.column:
					_failures += 1
					push_error("10zb : %s et %s l'une dans l'autre" % [other.key, b.key])
		_look_at(player, nearest.pos + Vector3(0, 0.5, 0))
		await _settle(ANIMALS_SETTLE_FRAMES)
		game.hud.clear_notifications()
		await _shot("10zb_bord_de_base")
		print("  10zb : %s à %.1f blocs du joueur, %d de la zone" % [nearest.key, nearest.pos.distance_to(player.global_position),
			maxi(absi(nearest.column.x - edge.x) * absi(out.x), absi(nearest.column.y - edge.z) * absi(out.z))])


## Une bête nourrie qui suit (FOLLOW_SHOT) : son présent déjà donné, le joueur
## a de quoi la nourrir (l'aide le dit), E, puis il s'éloigne du troupeau.
func _follow_shot(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var world: World = game.world
	var keeper := server.animal_keeper
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var inventory := sp.inventory.to_save()
	var gifts: Variant = sp.animal_gifts.to_save()
	player.flying = true
	var b := await _go_to_beast(game, player, "waystone:moss_deer", FOLLOW_SHOT)
	if b == null:
		return
	var path: Array[Vector3] = []
	var away := Vector2(b.pos.x - b.herd.center.x, b.pos.z - b.herd.center.y).normalized()
	var best := -INF
	for i in BEAST_VIEW_SIDES:
		var dir := Vector2.from_angle(TAU * i / BEAST_VIEW_SIDES)
		var steps := _follow_path(keeper, world, b, dir)
		if steps.size() > FOLLOW_SHOT_WALK and dir.dot(away) > best:
			best = dir.dot(away)
			path = steps
	if path.is_empty():
		_failures += 1
		push_error("10y : aucun chemin dégagé depuis %s" % b.pos)
		return
	sp.animal_gifts.note(b.key, b.herd.def["key"], DayCycle.day_number(server.world_time))
	sp.inventory.add_item(b.herd.def["likes"][0])
	server._send_inventory(sp)
	# Il vise de nouveau (arrêté pour les captures des paysages).
	player.set_physics_process(true)
	player.interaction.set_physics_process(true)
	await _settle(ANIMALS_SETTLE_FRAMES)
	var before: String = game.hud.hint_text()
	player.interact()
	await _settle(ANIMALS_SETTLE_FRAMES)
	print("  10y : « %s », puis « %s »" % [before, game.hud.hint_text()])
	if not AnimalKeeper.follows(b, sp.key):
		_failures += 1
		push_error("10y : %s ne le suit pas" % b.key)
		return
	var fed_at := b.pos
	var now := Time.get_ticks_msec()
	keeper.frozen = false
	for i in roundi(FOLLOW_SHOT_SECONDS / BEAST_LIFE_FRAME):
		now += roundi(BEAST_LIFE_FRAME * 1000.0)
		var along := minf(2.0 + WS.PLAYER_WALK_SPEED * BEAST_LIFE_FRAME * i, FOLLOW_SHOT_WALK)
		var at := path[floori(along)].lerp(path[mini(floori(along) + 1, path.size() - 1)], along - floorf(along))
		if i % 6 == 0:
			sp.accept_reported_position(at, now)
		keeper.step(BEAST_LIFE_FRAME, now)
	keeper.frozen = true
	_place(server, player, path[FOLLOW_SHOT_WALK])
	var size: Vector3 = b.herd.def["size"]
	_look_at(player, b.pos + Vector3.UP * size.y * 0.6)
	await _wait_loaded(world, b.pos)
	await _settle(ANIMALS_SETTLE_FRAMES)
	game.hud.clear_notifications()
	await _shot(FOLLOW_SHOT)
	print("  10y : « %s », %.1f blocs parcourus, à %.1f blocs du joueur, à %.1f de l'ancre (laisse %.0f)" % [game.hud.hint_text(),
		b.pos.distance_to(fed_at), b.pos.distance_to(player.global_position), Vector2(b.pos.x, b.pos.z).distance_to(b.herd.center), b.herd.leash])
	player.set_physics_process(false)
	player.interaction.set_physics_process(false)
	sp.inventory.load_dict(inventory)
	server._send_inventory(sp)
	sp.animal_gifts.load_save(gifts)
	game.hud.clear_notifications()


## Les pieds du joueur tous les blocs depuis la bête `b`, vers `dir`, tant qu'un
## joueur y marche et qu'elle peut l'y suivre.
func _follow_path(keeper: AnimalKeeper, world: World, b: AnimalKeeper.Beast, dir: Vector2) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var y := b.feet
	for i in FOLLOW_SHOT_WALK + 1:
		var at := Vector2(b.pos.x, b.pos.z) + dir * i
		var c := Vector2i(at.floor())
		var column := keeper.ground.column(c, true)
		var feet := AnimalGround.feet_on(column, b.moves, b.body)
		if feet < 0 or absi(feet - y) > 1 or AnimalGround.in_zone(column) \
				or range(3).any(func(up: int) -> bool: return Blocks.is_solid(world.get_block(Vector3i(c.x, feet + up, c.y)))):
			break
		y = feet
		out.append(Vector3(at.x, feet, at.y))
	return out


static func _herd_middle(herd: AnimalKeeper.Herd) -> Vector3:
	var middle := Vector3.ZERO
	for b in herd.beasts:
		middle += b.pos / herd.beasts.size()
	return middle


## Troupeaux de l'espèce `key`, du plus proche au plus loin du départ (les
## BEAST_HERDS_TRIED premiers), chacun réveillé en allant au-dessus : appelle
## `use` (Herd → place de l'œil et but regardé [œil, but], ou []) et s'y
## installe. Rend le troupeau, ou null (échec noté).
func _visit_herds(game: Node, player: Player, key: String, shot_name: String, use: Callable) -> AnimalKeeper.Herd:
	var server: GameServer = game.server
	var keeper := server.animal_keeper
	var list := HerdSites.all_herds(game.world.shape, server.spawn_point).filter(
		func(h: Dictionary) -> bool: return h["species"] == key)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] < b["distance"])
	for data: Dictionary in list.slice(0, BEAST_HERDS_TRIED):
		var a: Vector3i = data["anchor"]
		_place(server, player, Vector3(a) + Vector3(0.5, 12.0, 0.5))
		await _wait_loaded(game.world, Vector3(a))
		var waited := 0
		while not keeper.herds.has(data["key"]) and waited < ANIMALS_WAIT_FRAMES:
			await process_frame
			waited += 1
		var herd: AnimalKeeper.Herd = keeper.herds.get(data["key"])
		if herd == null or herd.def["key"] != key:
			continue
		var view: Array = use.call(herd)
		if view.is_empty():
			continue
		_place(server, player, view[0] - Vector3.UP * WS.PLAYER_EYE_HEIGHT)
		_look_at(player, view[1])
		await _wait_loaded(game.world, view[1])
		await _settle(ANIMALS_SETTLE_FRAMES)
		game.hud.clear_notifications()
		return herd
	_failures += 1
	push_error("%s : aucune bête bien dégagée (%s)" % [shot_name, key])
	return null


## Installe l'œil devant la bête la mieux dégagée de l'espèce `key`, de trois
## quarts, à `back` fois le recul ordinaire : ni bloc, ni fougère ou touffe, ni
## autre bête devant elle, des pieds à la tête (les mêmes angles dans les deux
## styles). Rend la bête, ou null.
func _go_to_beast(game: Node, player: Player, key: String, shot_name: String, back := 1.0) -> AnimalKeeper.Beast:
	var found: Array = []
	var world: World = game.world
	var herd := await _visit_herds(game, player, key, shot_name, func(h: AnimalKeeper.Herd) -> Array:
		var size: Vector3 = h.def["size"]
		var length := maxf(size.x, size.z)
		var best: Array = []
		for b in h.beasts:
			var heart := b.pos + Vector3.UP * (size.y * 0.5 + Animals.body_lift(h.def))
			var ahead := Vector3.FORWARD.rotated(Vector3.UP, b.yaw)
			for i in BEAST_VIEW_SIDES:
				var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / BEAST_VIEW_SIDES)
				var eye := b.pos + out * (length * BEAST_VIEW_LENGTHS + BEAST_VIEW_GAP) * back + Vector3.UP * (size.y + BEAST_VIEW_RISE + Animals.body_lift(h.def))
				var side := out.cross(Vector3.UP) * length * 0.5
				var off := absf(ahead.angle_to(out) - BEAST_VIEW_ANGLE)
				if (best.is_empty() or off < best[0]) and not Blocks.is_solid(world.get_block(Vector3i((eye + Vector3.DOWN * 0.4).floor()))) \
						and [-side, Vector3.ZERO, side].all(func(o: Vector3) -> bool: return _clear_line(world, eye, heart + o)) \
						and (h.def["moves"] == "swim" or _clear_line(world, eye, b.pos + out * 0.2 + Vector3.UP * 0.1)) \
						and h.beasts.all(func(o: AnimalKeeper.Beast) -> bool: return o == b or _aside(o.pos, eye, b.pos, length)) \
						and _props_between(world, eye, [heart, heart - side, heart + side, heart + Vector3.DOWN * size.y * 0.3]) == 0:
					best = [off, b, eye, heart]
		if best.is_empty():
			return []
		found.assign([best[1]])
		return [best[2], best[3]])
	return found[0] if herd != null else null


## Vrai si une bête en `other` ne gêne pas la vue de `eye` sur une autre en `at`,
## de longueur `length` : ni sur la ligne, ni contre elle, ni juste derrière.
static func _aside(other: Vector3, eye: Vector3, at: Vector3, length: float) -> bool:
	var from := Vector2(eye.x, eye.z)
	var to := Vector2(at.x, at.z)
	var beyond := to + (to - from).normalized() * length * 2.0
	var p := Vector2(other.x, other.z)
	return Geometry2D.get_closest_point_to_segment(p, from, beyond).distance_to(p) > length * 1.2


## Installe l'œil à `distance` du milieu d'un troupeau de l'espèce `key`, du
## côté d'où l'on en voit le plus. Rend le troupeau, ou null.
func _go_to_herd(game: Node, player: Player, key: String, distance: float, shot_name: String) -> AnimalKeeper.Herd:
	var world: World = game.world
	return await _visit_herds(game, player, key, shot_name, func(h: AnimalKeeper.Herd) -> Array:
		var middle := _herd_middle(h)
		var height: float = (h.def["size"] as Vector3).y
		var best := 1
		var view: Array = []
		for i in BEAST_VIEW_SIDES:
			var eye := middle + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / BEAST_VIEW_SIDES) * distance
			var column := Vector2i(floori(eye.x), floori(eye.z))
			eye.y = maxf(middle.y, maxi(world.shape.surface_height(column.x, column.y), WS.SEA_LEVEL)) + HERD_VIEW_RISE
			var seen := 0
			for b in h.beasts:
				seen += int(_clear_line(world, eye, b.pos + Vector3.UP * height * 0.7))
			if seen > best and not Blocks.is_solid(world.get_block(Vector3i(eye.floor()))):
				best = seen
				view = [eye, middle + Vector3.UP * height * 0.5]
		return view)


## Hauteur du corps d'une bête qu'on doit voir (comme HerdSites.beasts_in_view).
static func _beast_height(b: AnimalKeeper.Beast) -> float:
	return (b.herd.def["size"] as Vector3).y * WS.ANIMAL_SIGHT_BODY


## Vrai si aucun bloc du monde ne cache la bête à l'œil `eye`.
func _beast_in_view(world: World, eye: Vector3, b: AnimalKeeper.Beast) -> bool:
	return _clear_line(world, eye, b.pos + Vector3.UP * _beast_height(b))


## Nombre d'éléments décoratifs (SurfaceProps : fougères, touffes, roseaux…)
## dont la boîte coupe une des lignes de `eye` à `points`. Calculés d'après la
## seed, affichés ou non : le style blocs prend les mêmes vues.
func _props_between(world: World, eye: Vector3, points: Array) -> int:
	var area := AABB(eye, Vector3.ZERO)
	for p: Vector3 in points:
		area = area.expand(p)
	var prop_seed := WorldShape.derive_seed(world.shape.world_seed, WS.PROPS_SEED_SALT)
	var out := 0
	for x in range(floori(area.position.x) - 1, floori(area.end.x) + 2):
		for z in range(floori(area.position.z) - 1, floori(area.end.z) + 2):
			var prop := SurfaceProps.plan_column(world.shape, world.edits, prop_seed, x, z, VisualSettings.get_value("props_density"))
			if prop.is_empty():
				continue
			var box: AABB = prop["transform"] * PropMeshes.get_mesh(prop["kind"]).get_aabb()
			out += int(points.any(func(p: Vector3) -> bool: return box.intersects_segment(eye, p) != null))
	return out


## Vrai si rien de plein ne sépare `eye` de `at`.
func _clear_line(world: World, eye: Vector3, at: Vector3) -> bool:
	var steps := ceili(eye.distance_to(at) * 4.0)
	for i in steps + 1:
		if Blocks.is_solid(world.get_block(Vector3i(eye.lerp(at, float(i) / steps).floor()))):
			return false
	return true


## Vrai si rien de plein ne sépare `eye` de `at`, et si l'on tient debout là.
func _open_between(world: World, eye: Vector3, at: Vector3) -> bool:
	if not _clear_line(world, eye, at):
		return false
	for down: float in [0.5, 1.5]:
		if world.get_block(Vector3i((eye + Vector3.DOWN * down).floor())) != Blocks.AIR:
			return false
	return true


## Attend `seconds` de jeu (une machine lente fait moins d'images).
func _wait_seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


## Rayons, habillage et allumage (WAYSTONE_DISPLAY_SHOTS).
func _waystone_display_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var world: World = game.world
	var beams: WaystoneBeams = game.waystone_beams
	var real: Waystones = game.waystones
	var st := server.waystone_keeper.state
	if real == null or real.stones.is_empty() or not server.waystone_keeper.is_active():
		if _wants(WAYSTONE_DISPLAY_SHOTS):
			_failures += 1
			push_error("9m à 9q : pas de pierres de chemin dans ce monde")
		return
	var spawn := server.spawn_point
	player.flying = true
	if _wants(["9m_rayon_au_loin", "9n_rayons_ile", "9o_rayons_qualite_basse"]):
		var fake := Waystones.from_network(real.to_network())
		for key: String in fake.stones:
			(fake.stones[key] as Waystones.Stone).lit = true
		beams.waystones = fake
		var s := _nearest_stone(real, spawn, "")
		var base := Vector3(s.top()) + Vector3(0.5, 1.0, 0.5)
		if _wants(["9m_rayon_au_loin"]):
			var eye := _far_view(world.shape, base, BEAM_FAR_VIEW)
			_place(server, player, eye)
			await _wait_loaded(world, eye)
			_look_at(player, base + Vector3(0.0, BEAM_FAR_LOOK_UP, 0.0))
			await _settle(WAYSTONE_SETTLE_FRAMES)
			await _shot("9m_rayon_au_loin", NIGHT_TIME)
			print("  9m : rayon de %s vu de %s (%.0f blocs), %d rayons dessinés" % [s.key, eye,
				Vector2(eye.x - base.x, eye.z - base.z).length(), beams.get_drawn_count()])
		if _wants(["9n_rayons_ile", "9o_rayons_qualite_basse"]):
			var corner := BEAMS_ISLAND_CORNERS[BEAMS_ISLAND_CORNERS.size() - 1]
			for f: float in BEAMS_ISLAND_CORNERS:
				var c := roundi(WS.WORLD_SIZE * f)
				if WorldShape.edge_factor(c, c) >= 1.0:
					corner = f
					break
			var eye := Vector3(WS.WORLD_SIZE * corner, BEAMS_ISLAND_HEIGHT, WS.WORLD_SIZE * corner)
			_place(server, player, eye)
			await _wait_loaded(world, eye)
			_look_at(player, Vector3(WS.WORLD_SIZE / 2.0, WS.SEA_LEVEL, WS.WORLD_SIZE / 2.0))
			for shot: Array in [["9n_rayons_ile", WS.QUALITY_HIGH], ["9o_rayons_qualite_basse", WS.QUALITY_LOW]]:
				if not _wants([shot[0]]):
					continue
				beams.max_distance = float(WS.QUALITY_PRESETS[shot[1]]["beam_distance"])
				await _settle(WAYSTONE_SETTLE_FRAMES)
				await _shot(shot[0], NIGHT_TIME)
				print("  %s : vu de %s, plafond %.0f, %d rayons dessinés" % [shot[0], eye, beams.max_distance,
					beams.get_drawn_count()])
			beams.max_distance = VisualSettings.get_value("beam_distance")
		beams.waystones = real
	# La pierre endormie la plus proche de l'arrivée (la copie du serveur),
	# hors celle de 9d à 9h : la même, que 9f l'ait rallumée ou non.
	var relit := _nearest_stone(st, spawn, "")
	var dormant: Waystones.Stone = null
	var keys := st.stones.keys()
	keys.sort()
	for key: String in keys:
		var c: Waystones.Stone = st.stones[key]
		if c != relit and not c.lit and Waystones.offering_id(c) >= 0 and not Waystones.has_riddle(c) and (dormant == null
				or Vector2(c.pos.x - spawn.x, c.pos.z - spawn.z).length() < Vector2(dormant.pos.x - spawn.x, dormant.pos.z - spawn.z).length()):
			dormant = c
	if dormant == null:
		_failures += 1
		push_error("9p, 9q : aucune pierre endormie")
		return
	if _wants(["9p_menhir"]):
		await _view_stone(server, player, dormant, MENHIR_VIEW, "9p_menhir")
	# 9q : l'offrande est faite même sans la capture (préparation du monde).
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var id := Waystones.offering_id(dormant)
	_place(server, player, _offer_spot(world, dormant))
	if _wants(["9q_allumage"]):
		await _wait_loaded(world, Vector3(dormant.pos))
	sp.inventory.add(id, dormant.amount)
	server._send_inventory(sp)
	server.set_world_time(NIGHT_TIME)
	var refusal := server.handle_offer(WS.SERVER_PEER_ID, dormant.top())
	if refusal != "":
		_failures += 1
		push_error("9q : offrande refusée à %s (%s)" % [dormant.key, refusal])
		return
	if _wants(["9q_allumage"]):
		# Milieu de l'allumage, figé ; ni carte de texte ni messages devant.
		beams.freeze_elapsed = (WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS) / 2.0
		await _settle(3)
		game.hud._text_card.visible = false
		game.hud.clear_notifications()
		await _view_stone(server, player, dormant, IGNITE_VIEW, "9q_allumage", NIGHT_TIME)
		print("  9q : allumage de %s figé à %.2f s (%s)" % [dormant.key, beams.freeze_elapsed,
			WaystoneBeams.ignition(beams.freeze_elapsed)])
		beams.freeze_elapsed = -1.0
	await _wait_ignited(dormant.top())
	game.hud._text_card.visible = false
	game.hud.clear_notifications()


## La Pierre-Mère s'embrase (MOTHER_SHOTS), en dernier.
func _mother_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var world: World = game.world
	var hud: Hud = game.hud
	var keeper := server.waystone_keeper
	if not keeper.is_active() or not keeper.state.mother.placed:
		_failures += 1
		push_error("9r à 9v : pas de Pierre-Mère posée dans ce monde")
		return
	var st := keeper.state
	var m := st.mother
	var heart := m.heart()
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	player.flying = true
	player.interaction.target = null
	player.interaction.target_place = null
	hud.visible = true
	# La Mère au carnet (vue de l'arrivée), puis l'embrasement au crépuscule.
	server.journal_keeper.note(sp, Journal.PIERRES, WS.MOTHER_KEY, {Journal.ENTRY_AT: [m.pos.x, m.pos.z]})
	var eye := _mother_view(world, heart, MOTHER_VIEW)
	_place(server, player, eye + Vector3(0, MOTHER_VIEW_EYE, 0))
	await _wait_loaded(world, Vector3(heart))
	_look_at(player, Vector3(heart) + Vector3(0.5, MOTHER_LOOK_UP, 0.5))
	server.set_world_time(DUSK_TIME)
	await _settle(SKY_SETTLE_FRAMES)
	var burning := {}
	for key: String in st.stones:
		if (st.stones[key] as Waystones.Stone).lit:
			burning[(st.stones[key] as Waystones.Stone).biome] = true
	var giver := ServerPlayer.new(WS.SERVER_PEER_ID + 1000, MOTHER_OTHER_GIVER, "")
	var keys := st.stones.keys()
	keys.sort()
	for b in Waystones.land_biome_keys():
		if burning.has(b):
			continue
		for key: String in keys:
			var s: Waystones.Stone = st.stones[key]
			if s.biome == b and keeper._top_dormant(s):
				keeper.relight(key, giver)
				break
	if not m.lit:
		_failures += 1
		push_error("9r à 9v : la Pierre-Mère ne s'est pas embrasée")
		return
	print("  Pierre-Mère embrasée (jour %d, heure %.3f), rallumées par %s" % [m.lit_day, m.lit_time, ", ".join(m.participants)])
	await _wait_ignited(heart)
	var consts := (game.get_script() as Script).get_script_constant_map()
	# 9r : la carte (montrée de nouveau : l'allumage est plus long que son
	# apparition) et le rayon doré, sans les messages des rallumages.
	if _wants(["9r_embrasement"]):
		server.set_world_time(DUSK_TIME)
		await _settle(SKY_SETTLE_FRAMES)
		hud.clear_notifications()
		hud.show_text_card(consts["MOTHER_LIT_TITLE"], consts["MOTHER_LIT_TEXT"])
		await _wait_text_card()
		await _shot("9r_embrasement", DUSK_TIME)
	hud._text_card.visible = false
	hud.clear_notifications()
	# 9t : l'aurore, la nuit même, vers le nord, regard levé.
	if _wants(["9t_aurore"]):
		_place(server, player, eye + Vector3(0, MOTHER_AURORA_EYE, 0))
		_look_at(player, Vector3(heart) + Vector3(0.5, MOTHER_LOOK_UP, 0.5))
		player.head.rotation.x = MOTHER_AURORA_PITCH
		await _shot("9t_aurore", NIGHT_TIME)
		print("  9t : aurore à %.2f, vue de %s" % [game.aurora.shown_strength, player.global_position])
	# 9v : de jour, de près.
	if _wants(["9v_pierre_mere_embrasee_jour"]):
		var near := _mother_view(world, heart, MOTHER_DAY_VIEW)
		_place(server, player, near + Vector3(0, MOTHER_VIEW_EYE, 0))
		await _wait_loaded(world, Vector3(heart))
		_look_at(player, Vector3(heart) + Vector3(0.5, 0.0, 0.5))
		await _settle(WAYSTONE_SETTLE_FRAMES)
		await _shot("9v_pierre_mere_embrasee_jour", DAY_TIME)
	# 9u : le carnet, page de la Mère : l'épilogue et « Revoir l'aurore ».
	if _wants(["9u_epilogue"]):
		var panel := hud.journal_panel
		hud.clear_notifications()
		panel.mark_all_seen()
		panel.world_time = server.world_time
		panel.open_journal()
		panel.select_tab(JournalPanel.Tab.STONES)
		for i in panel.entry_count():
			panel.select_entry(i)
			if panel.selected_key() == WS.MOTHER_KEY:
				break
		await _settle(CARNET_SETTLE_FRAMES)
		print("  9u : %s" % [panel.get_detail_texts()])
		await _shot_ui("9u_epilogue")
		panel.close_journal()


## Côté le plus dégagé autour du cœur de la Pierre-Mère `heart`, à `dist`
## blocs, à ± MOTHER_VIEW_SPREAD du sud (on regarde vers le nord, où passe
## l'aurore) : pieds sur le sol (ou sur la mer).
static func _mother_view(world: World, heart: Vector3i, dist: int) -> Vector3:
	var target := Vector3(heart) + Vector3(0.5, 1.0, 0.5)
	var best := Vector3(heart.x + 0.5, heart.y + 1.0, heart.z + 0.5 + dist)
	var best_score := INF
	for i in WAYSTONE_VIEW_DIRECTIONS + 1:
		var a := lerpf(-MOTHER_VIEW_SPREAD, MOTHER_VIEW_SPREAD, float(i) / WAYSTONE_VIEW_DIRECTIONS)
		var c := Vector2i(roundi(heart.x + sin(a) * dist), roundi(heart.z + cos(a) * dist))
		var feet := Vector3(c.x + 0.5, maxi(world.standing_y(c.x, c.y), WS.SEA_LEVEL + 1), c.y + 0.5)
		var eye := feet + Vector3(0, WS.PLAYER_EYE_HEIGHT + MOTHER_VIEW_EYE, 0)
		var blocked := 0
		for k in range(1, WAYSTONE_VIEW_SAMPLES):
			if world.get_block(Vector3i(eye.lerp(target, float(k) / WAYSTONE_VIEW_SAMPLES).floor())) != Blocks.AIR:
				blocked += 1
		var score := blocked * WS.WORLD_HEIGHT + absf(feet.y - heart.y) + absf(a)
		if score < best_score:
			best_score = score
			best = feet
	return best


## Yeux à `dist` blocs (à plat) du point `target`, dans le monde, dans la
## direction la plus dégagée (le relief sur la ligne de visée, lu dans la
## seed), à BEAM_FAR_EYE blocs au-dessus du sol (ou de la mer).
static func _far_view(shape: WorldShape, target: Vector3, dist: int) -> Vector3:
	var best := Vector3(target.x, BEAMS_ISLAND_HEIGHT, target.z)
	var best_blocked := INF
	for i in WAYSTONE_VIEW_DIRECTIONS:
		var a := TAU * i / WAYSTONE_VIEW_DIRECTIONS
		var x := roundi(target.x + cos(a) * dist)
		var z := roundi(target.z + sin(a) * dist)
		if not WorldShape.is_inside(x, z):
			continue
		var eye := Vector3(x + 0.5, maxi(shape.surface_height(x, z), WS.SEA_LEVEL) + BEAM_FAR_EYE, z + 0.5)
		var blocked := 0
		for k in range(1, dist):
			var p := eye.lerp(target, float(k) / dist)
			if shape.surface_height(floori(p.x), floori(p.z)) > p.y:
				blocked += 1
		if blocked < best_blocked:
			best_blocked = blocked
			best = eye
	return best


## Les pierres à l'écran (WAYSTONE_CARNET_SHOTS) : copies du client
## factices, remises comme avant ensuite.
func _waystone_carnet_shots(game: Node, player: Player) -> void:
	var server: GameServer = game.server
	var hud: Hud = game.hud
	var panel := hud.journal_panel
	var real: Waystones = game.waystones
	if real == null or real.stones.size() < 3:
		_failures += 1
		push_error("9i à 9l : pas assez de pierres de chemin dans ce monde")
		return
	var j: Journal = game.journal
	var disc: Discoveries = game.discoveries
	var saved: Dictionary = j.to_save()
	var saved_disc: Variant = disc.to_save()
	var saved_guests: bool = game.had_guests
	var me: String = player.nickname
	# Vue de l'arrivée, vers la Pierre-Mère (ou vers le nord sans elle).
	var spawn := server.spawn_point
	player.flying = true
	_place(server, player, spawn)
	if real.mother != null and real.mother.placed:
		await _wait_loaded(game.world, Vector3(real.mother.pos))
		_look_at(player, Vector3(real.mother.pos) + Vector3(0.5, 2.0, 0.5))
	await _settle_for(WAYSTONE_CARNET_SHOTS, WAYSTONE_SETTLE_FRAMES)
	# Copie factice : trois pierres de trois contrées terrestres, les plus
	# proches de l'arrivée.
	var fake := Waystones.from_network(real.to_network())
	var picked: Array[Waystones.Stone] = []
	var regions := {}
	var keys := fake.stones.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var sa: Waystones.Stone = fake.stones[a]
		var sb: Waystones.Stone = fake.stones[b]
		return Vector2(sa.pos.x - spawn.x, sa.pos.z - spawn.z).length() < Vector2(sb.pos.x - spawn.x, sb.pos.z - spawn.z).length())
	for key: String in keys:
		var st: Waystones.Stone = fake.stones[key]
		st.found = false
		st.lit = false
		if picked.size() < 3 and WS.JOURNAL_LAND_REGIONS.has(st.region) and not regions.has(st.region):
			regions[st.region] = true
			picked.append(st)
	if picked.size() < 3:
		_failures += 1
		push_error("9i à 9l : moins de trois contrées terrestres avec une pierre")
		return
	var mine := picked[0]
	var toms := picked[1]
	var toms_lit := picked[2]
	for e: Array in [[mine, me, 2, me, 3, "waystone:fragment.01"], [toms, CARNET_OTHER_FINDER, 3, "", 0, ""],
			[toms_lit, CARNET_OTHER_FINDER, 4, CARNET_OTHER_FINDER, 4, "waystone:fragment.02"]]:
		var st: Waystones.Stone = e[0]
		st.found = true
		st.found_by = e[1]
		st.found_day = e[2]
		st.lit = not str(e[3]).is_empty()
		st.lit_by = e[3]
		st.lit_day = e[4]
		st.fragment = e[5]
	# Une voisine révélée par rallumage (comme le serveur).
	for st: Waystones.Stone in [mine, toms_lit]:
		var n := fake.neighbor_to_reveal(st.key)
		if n != "":
			(fake.stones[n] as Waystones.Stone).revealed = true
	hud.waystones = fake
	player.waystones = fake
	# 9j : carnet vide (premier jour), onglet Pierres.
	j.load_save({"stats": {Journal.STAT_DAYS: 1}})
	disc.load_save(null)
	panel.mark_all_seen()
	panel.world_time = DAY_TIME
	panel.open_journal()
	panel.select_tab(JournalPanel.Tab.STONES)
	await _settle(CARNET_SETTLE_FRAMES)
	if _wants(["9j_carnet_pierres_vide"]):
		await _shot_ui("9j_carnet_pierres_vide")
	panel.close_journal()
	# 9i : le carnet de quelques jours ; la pierre trouvée d'abord par Tom.
	# [catégorie, clé, jour noté, découvert d'abord par, jour de la découverte] ;
	# les deux dernières notées depuis la dernière ouverture (✦).
	j.load_save(null)
	var noted := [[Journal.PIERRES, WS.MOTHER_KEY, 1, me, 1], [Journal.PIERRES, mine.key, 2, me, 2],
		[Journal.SAVOIR_FAIRE, Journal.RELIGHT_STONE, 3, me, 3], [Journal.ETAPES, Journal.FIRST_STONE, 3, me, 3],
		[Journal.FRAGMENTS, "waystone:fragment.01", 3, me, 3], [Journal.PIERRES, toms.key, 4, CARNET_OTHER_FINDER, 3],
		[Journal.PIERRES, toms_lit.key, 4, CARNET_OTHER_FINDER, 4],
		[Journal.FRAGMENTS, "waystone:fragment.02", 4, CARNET_OTHER_FINDER, 4]]
	for i in noted.size():
		var e: Array = noted[i]
		if i == noted.size() - 2:
			panel.mark_all_seen()
		var entry := {Journal.ENTRY_DAY: e[2]}
		if e[0] == Journal.FRAGMENTS:
			entry[Journal.ENTRY_STONE] = mine.key if e[1] == "waystone:fragment.01" else toms_lit.key
		j.note(e[0], e[1], entry)
		disc.claim(e[0], e[1], e[3], e[4])
	j.stats = {Journal.STAT_DAYS: 4}
	game.had_guests = true
	panel.world_time = CARNET_WORLD_TIME
	panel.open_journal()
	panel.select_tab(JournalPanel.Tab.STONES) # en haut : la Pierre-Mère, son état en mots
	await _settle(CARNET_SETTLE_FRAMES)
	if _wants(["9i_carnet_pierres"]):
		print("  9i : %s" % [panel.get_detail_texts()])
		await _shot_ui("9i_carnet_pierres")
	panel.close_journal()
	# 9k : la carte (zones floues, losanges, étoile, légende), la pierre
	# rallumée par soi survolée.
	if _wants(["9k_carte_pierres"]):
		hud.set_map_visible(true)
		while not hud.map_view.is_ready():
			await process_frame
		hud.map_view.pinned_hover = mine.key
		await _settle(10)
		await _shot("9k_carte_pierres")
		hud.map_view.pinned_hover = ""
		hud.set_map_visible(false)
	# 9l : la piste des pierres (toutes les pistes d'avant faites).
	if _wants(["9l_piste_pierres"]):
		j.load_save(null)
		for e: Array in [[Journal.MATIERES, "waystone:log"], [Journal.MATIERES, "waystone:sand"],
				[Journal.SAVOIR_FAIRE, "waystone:planks"], [Journal.SAVOIR_FAIRE, "waystone:workbench"],
				[Journal.SAVOIR_FAIRE, Journal.FOUND_BASE], [Journal.SAVOIR_FAIRE, Journal.SUMMON_RAFT],
				[Journal.SAVOIR_FAIRE, Journal.TAKE_HELM], [Journal.SAVOIR_FAIRE, Journal.EXTEND_RAFT],
				[Journal.SAVOIR_FAIRE, Journal.LIGHT_NIGHT], [Journal.PIERRES, WS.MOTHER_KEY]]:
			j.note(e[0], e[1], {Journal.ENTRY_DAY: 1})
		hud.clear_notifications()
		hud.set_pistes_shown(true)
		server.set_world_time(_time)
		await _wait_piste(hud, "waystone:piste.waystones")
		print("  9l : « %s »" % hud.piste_text())
		await _shot("9l_piste_pierres")
		hud.set_pistes_shown(false)
	# Remis comme avant.
	hud.waystones = real
	player.waystones = real
	j.load_save(saved)
	disc.load_save(saved_disc)
	game.had_guests = saved_guests
	panel.mark_all_seen()
	await _settle(SKIP_SETTLE_FRAMES)


## Attend qu'une carte de texte qui vient de s'ouvrir soit apparue en entier
## (en temps, pas en images : elle ne reste que quelques secondes).
func _wait_text_card() -> void:
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while frames < TEXT_CARD_MIN_FRAMES or Time.get_ticks_msec() - t0 < (WS.FRAGMENT_CARD_FADE_IN + TEXT_CARD_MARGIN) * 1000.0:
		await process_frame
		frames += 1


## Pierre la plus proche de `spawn` (de ce biome, ou toutes si "").
static func _nearest_stone(st: Waystones, spawn: Vector3, biome: String) -> Waystones.Stone:
	var best: Waystones.Stone = null
	var best_d := INF
	var keys := st.stones.keys()
	keys.sort()
	for key: String in keys:
		var s: Waystones.Stone = st.stones[key]
		if biome != "" and s.biome != biome:
			continue
		if biome == "" and Waystones.has_riddle(s):
			continue # celle-ci se rallume par une vraie offrande
		var d := Vector2(s.pos.x + 0.5 - spawn.x, s.pos.z + 0.5 - spawn.z).length()
		if d < best_d:
			best_d = d
			best = s
	return best


## Vue d'une pierre à `dist` blocs (ou plus près si rien n'est dégagé), du
## côté le plus dégagé : moins de blocs sur la ligne de visée et à
## WAYSTONE_VIEW_MARGIN autour (les troncs et les feuillages du style
## mid-poly débordent de leur bloc), puis moins de blocs autour de l'œil
## (WAYSTONE_VIEW_CLEARANCE : pas sous un arbre), puis la distance demandée,
## puis le sol le plus proche du socle ; à l'heure `t` (-1 : celle des
## captures de jour).
func _view_stone(server: GameServer, player: Player, s: Waystones.Stone, dist: int, shot_name: String,
		t: float = -1.0) -> void:
	var world: World = server.world
	var target := Vector3(s.pos) + Vector3(0.5, 1.0, 0.5)
	var best := Vector3.ZERO
	var best_score := INF
	for r: float in WAYSTONE_VIEW_RANGES:
		for i in WAYSTONE_VIEW_DIRECTIONS:
			var a := TAU * i / WAYSTONE_VIEW_DIRECTIONS
			var c := Vector2i(roundi(s.pos.x + cos(a) * dist * r), roundi(s.pos.z + sin(a) * dist * r))
			var feet := Vector3(c.x + 0.5, world.standing_y(c.x, c.y), c.y + 0.5)
			var eye := feet + Vector3(0, WS.PLAYER_EYE_HEIGHT + WAYSTONE_VIEW_EYE, 0)
			var side := Vector3(-(target - eye).z, 0, (target - eye).x).normalized() * WAYSTONE_VIEW_MARGIN
			var blocked := 0
			for k in range(1, WAYSTONE_VIEW_SAMPLES):
				var p := eye.lerp(target, float(k) / WAYSTONE_VIEW_SAMPLES)
				for q: Vector3 in [p, p + side, p - side]:
					if world.get_block(Vector3i(q.floor())) != Blocks.AIR:
						blocked += 1
			var around := 0
			var e := Vector3i(eye.floor())
			var cr := WAYSTONE_VIEW_CLEARANCE
			for x in range(e.x - cr, e.x + cr + 1):
				for z in range(e.z - cr, e.z + cr + 1):
					for y in range(e.y, e.y + 2 * cr + 1):
						if world.get_block(Vector3i(x, y, z)) != Blocks.AIR:
							around += 1
			var score := (blocked * 4 + around) * WS.WORLD_HEIGHT + (1.0 - r) * WS.WORLD_HEIGHT + absf(feet.y - s.pos.y)
			if score < best_score:
				best_score = score
				best = feet + Vector3(0, WAYSTONE_VIEW_EYE, 0)
	_place(server, player, best)
	await _wait_loaded(world, Vector3(s.pos))
	_look_at(player, target)
	await _settle(WAYSTONE_SETTLE_FRAMES)
	print("  %s : %s (%s, contrée %s) en %s, offrande %d × %s, vue de %s" % [shot_name, s.key, s.biome, s.region, s.pos,
		s.amount, s.offering, best])
	await _shot(shot_name, t)


## Attend la fin de l'allumage du bloc `cell` (WaystoneBeams : spirale puis
## rayon, en temps réel), au plus sa durée et IGNITE_WAIT_MARGIN : les
## captures suivantes ne dépendent pas de --only.
func _wait_ignited(cell: Vector3i) -> void:
	var beams: WaystoneBeams = _game.waystone_beams
	var t0 := Time.get_ticks_msec()
	var limit := (WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS + IGNITE_WAIT_MARGIN) * 1000.0
	await _settle(2) # la pierre rallumée reçue
	while beams.is_igniting(cell) and Time.get_ticks_msec() - t0 < limit:
		await process_frame


## Attend que le terrain soit chargé autour de `pos` et du joueur.
func _wait_loaded(world: World, pos: Vector3) -> void:
	var waited := 0
	while (not world.is_area_loaded(pos, 4) or not world.is_area_loaded(_game.local_player.global_position, 4)) \
			and waited < WAYSTONE_LOAD_MAX_FRAMES:
		await process_frame
		waited += 1


## Tourne le joueur (corps et tête) vers `target`.
static func _look_at(player: Player, target: Vector3) -> void:
	var d := target - player.head.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Rend au relief les blocs de chaque colonne posée par _build_block_columns
## (`columns` : les mêmes colonnes, chacune nettoyée sur sa hauteur).
func _clear_block_columns(feet: Array[Vector3i], columns: Array) -> void:
	for i in feet.size():
		var cell := feet[i]
		for dy in (columns[i] as Array).size():
			var p := cell + Vector3i(0, dy, 0)
			_game.world.apply_block_change(p, _game.world.shape.block_at(p.x, p.y, p.z))


## Casse (par le serveur) les colonnes posées par _build_pattern_wall, en
## s'approchant de chacune (portée du serveur).
func _remove_pattern_wall(server: GameServer, player: Player, feet: Array[Vector3i]) -> void:
	for cell in feet:
		_place(server, player, Vector3(cell) + Vector3(0.5, 1.0, PATTERN_WALL_DISTANCE / 2.0))
		for dy in range(PATTERN_WALL_HEIGHT - 1, -1, -1):
			var refusal := server.handle_break(WS.SERVER_PEER_ID, cell + Vector3i(0, dy, 0))
			if not refusal.is_empty():
				push_warning("mur des blocs à motif : %s" % refusal)


## Place le joueur d'un coup, côté affichage et côté serveur.
func _place(server: GameServer, player: Player, pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	sp.position = pos
	sp.start_tracking(Time.get_ticks_msec())


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


## Vrai si l'une des captures `names` est demandée (toutes sans --only).
func _wants(names: Array) -> bool:
	if _only.is_empty():
		return true
	for n: String in names:
		if _only.has(n):
			return true
	return false


## Vrai si --only ne demande que des captures de `names`.
func _only_among(names: Array) -> bool:
	for n in _only:
		if not names.has(n):
			return false
	return not _only.is_empty()


## Attend `frames` images si l'une des captures `names` est demandée, au plus
## SKIP_SETTLE_FRAMES sinon (--only : on prépare le monde sans attendre).
func _settle_for(names: Array, frames: int) -> void:
	await _settle(frames if _wants(names) else mini(frames, SKIP_SETTLE_FRAMES))


## Attend que le terrain soit chargé et maillé autour de `pos` (comme les
## autres vues : is_area_loaded), puis jusqu'à HORIZON_LOAD_RADIUS blocs
## (l'horizon : rives et îlots au loin), au plus HORIZON_LOAD_MAX_FRAMES
## images en tout ; puis l'affichage se pose. Terrain caché (World.hide_terrain) : il
## ne se bâtit que tout près, l'horizon est celui du relief et de la forêt.
func _wait_horizon(world: World, pos: Vector3) -> void:
	var waited := 0
	while not world.is_area_loaded(pos, 4) and waited < HORIZON_LOAD_MAX_FRAMES:
		await process_frame
		waited += 1
	var r := Vector3(HORIZON_LOAD_RADIUS, HORIZON_LOAD_HEIGHT, HORIZON_LOAD_RADIUS)
	var there := func() -> bool:
		if world.visible:
			return world.is_area_meshed(AABB(pos - r, r * 2.0))
		return _game.relief_view.shown_part() >= 1.0 and _game.forest.avancement() >= 1.0
	while not there.call() and waited < HORIZON_LOAD_MAX_FRAMES:
		await process_frame
		waited += 1
	print("  horizon chargé en %d images%s" % [waited, " (délai dépassé)" if waited >= HORIZON_LOAD_MAX_FRAMES else ""])
	await _settle(SKY_SETTLE_FRAMES)


## Capture d'écran à l'heure `t` (par défaut celle des captures de jour).
## Sautée si elle n'est pas demandée par --only, sauf `always` (mesures).
func _shot(shot_name: String, t: float = -1.0, always: bool = false) -> void:
	if not always and not _wants([shot_name]):
		return
	var wanted := t if t >= 0.0 else _time
	var jump := absf(_game.sky.time - wanted) > WS.TIME_SNAP
	_game.server.set_world_time(wanted)
	# Ciel, lune et lumières des blocs à jour ; après un saut d'heure, le
	# reflet du ciel (calculé sur plusieurs images) aussi.
	await _settle(SKY_SETTLE_FRAMES if jump else 3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_last_shot = img
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("  ", path)


## Capture de l'écran tel quel (sans changer l'heure) : menus, cartes.
func _shot_ui(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_last_shot = img
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("  ", path)


func _remove_world() -> void:
	_remove_dir(WS.SAVES_DIR.path_join(WORLD))


## Fichiers du profil des captures (CAPTURE_PROFILE) : profil et jeton.
func _remove_capture_profile() -> void:
	var session: Node = root.get_node("Session")
	for base: String in [session.PROFILE_FILE, session.PLAYER_TOKEN_FILE]:
		var path := ProjectSettings.globalize_path(session._profile_path(base))
		for p: String in [path, path + ".tmp"]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)


func _remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_remove_dir(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
