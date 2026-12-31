class_name WS
extends RefCounted
## Constantes partagées par le client et le serveur.
## Règle : aucun nombre magique ailleurs dans le code de jeu, tout vient d'ici.

# --- Version ---------------------------------------------------------------

## Version du format de sauvegarde. À incrémenter si le format change.
## Format 2 (jalon 8) : world.json porte la table des blocs (« blocks » :
## clé texte « waystone:stone » -> id, voir BlockTable), et les fichiers des
## joueurs désignent les blocs de l'inventaire et de la barre par leur clé
## texte, et non plus par leur id. Les fichiers du format 1 (ids) se lisent toujours
## et passent au format 2 à leur première écriture. Un monde d'un format plus
## récent garde son numéro (on ne le rabaisse jamais).
const SAVE_FORMAT_VERSION := 2
## Format des sauvegardes d'avant la table des blocs (world.json sans
## « format_version » ni « blocks », ids dans les fichiers des joueurs).
const SAVE_FORMAT_LEGACY := 1
## Version du générateur de monde. Une même seed avec une autre version peut
## donner un autre monde : on la stocke dans world.json pour le détecter.
const WORLDGEN_VERSION := 2
## Version du protocole réseau : un client et un hôte de versions différentes
## ne peuvent pas jouer ensemble (RPC incompatibles). À incrémenter quand un RPC
## change, ou quand les données échangées changent de sens (jalon 6 : relief
## v2 et blocs 8 à 20 dans les RPC ; 7 : barre de blocs réglable,
## request_set_hotbar et world_info["hotbar"] ; 8 : artisanat, request_craft ;
## 9 : heure du monde, world_info["time"] et receive_time ; 10 : le Passeur,
## objet tenu (request_hold, 5e valeur de l'état d'un joueur) et gestes
## acceptés par le serveur (receive_player_gesture) ; 11 : position d'un
## passager dans le repère de son radeau (report_position, 6e et 7e valeurs de
## l'état d'un joueur) ; 12 : bloc inconnu (id 21) et ids de blocs inconnus
## gardés tels quels dans les modifications envoyées aux joueurs ; 13 : règles
## du monde, world_info["rules"] ; 14 : carnet de route, world_info["journal"],
## ["discoveries"] et ["had_guests"], receive_journal_entry,
## receive_discovery et receive_had_guests ; 15 : le carnet à l'écran,
## request_journal et receive_journal, request_pistes_done,
## world_info["arrival"] ; 16 : Mon Passeur et émotes, "appearance" dans le
## dictionnaire de request_join, world_info["appearance"], "appearance" et
## "emote" dans chaque entrée de la liste des joueurs, receive_player_joined
## qui reçoit une entrée (dictionnaire), request_emote et receive_player_emote,
## dont la clé vide annonce la fin d'une émote en boucle ; 17 : pierres de
## chemin, blocs 22 à 26 dans les modifications et world_info["waystones"] ;
## 18 : rallumer une pierre, request_offer et receive_waystone, catégories
## « pierres » et « fragments » du carnet ; 19 : la Pierre-Mère s'embrase,
## receive_mother, « mother » complet dans world_info["waystones"], avec
## « lit_time », et l'étape « waystone:mother_lit » et son épilogue ; 20 :
## souvenirs, clé « souvenir » dans l'apparence du dictionnaire de
## request_join, de world_info["appearance"] et des entrées de joueurs ; 21 :
## le corps du Passeur en Voyage, réglages « waystone:body » et
## « waystone:appetite » dans les règles, world_info["body"], receive_body et
## receive_fainted ; 22 : réglage « waystone:animals » (les bêtes) dans les
## règles envoyées ; 23 : les joueurs voient les bêtes, world_info["animals"]
## et receive_animals_state, sur son propre canal ANIMAL_CHANNEL ; 24 : les
## objets qui ne sont pas des blocs, par clé texte dans receive_inventory et
## world_info["inventory"], recettes à poste par clé et à sortie objet ; 25 :
## approcher et chasser les bêtes, request_tend_animal et request_hit_animal,
## geste GESTURE_TEND, présent prêt dans les drapeaux de l'instantané, blocs 27
## à 29 ; 26 : l'appétit doux, « appetite » qui baisse dans receive_body et
## world_info["body"], request_eat, geste GESTURE_EAT ; 27 : les bêtes du
## carnet, catégorie « betes » de world_info["journal"], receive_journal_entry
## et receive_discovery, avec ses faits, et receive_journal_fact ; 28 : les
## outils, objets « waystone:axe » et « waystone:pickaxe » et leurs recettes
## dans le registre partagé ; 29 : nourrir une bête par request_tend_animal,
## « te suit » dans les drapeaux de l'instantané ; 30 : l'accueil sur son propre
## nœud, Game/Welcome (WelcomeLink) : request_hello, receive_hello, request_join
## et receive_join_refused, inchangés, quittent Game et Game/Server ; 31 :
## blocs 30 à 32 dans la table des blocs, réservés au jalon 11 ; 32 : les
## filons, « veins » dans world_info["waystones"], signe, rayon et rochers notés
## d'une pierre, événements « vein », « help » et « moved » de receive_waystone ;
## 33 : bâtir à bord du radeau, request_raft_break, request_raft_place et
## request_vehicle_structure, receive_raft_block, receive_vehicle_placed (à la
## place de receive_raft_placed) et world_info["vehicles"] (à la place de "rafts") ;
## 34 : vivre à bord, couchette (bloc 31) et sa recette, request_home_aboard, radeau
## du chez-soi dans receive_home et world_info["home_raft"], radeau et place à bord
## dans receive_teleport, receive_fainted et world_info["aboard"], et
## receive_rafts_state qui ne porte plus que les radeaux qui bougent ;
## 35 : la voile (bloc 30) et sa recette, l'allure d'un radeau dans son état ;
## 36 : sa couchette, à bord, dans receive_home et world_info["home_bed"], et l'émote
## « s'allonger », hors de la roue ;
## 37 : dormir fait passer la nuit, receive_night_passed ;
## 38 : passer d'une base à l'autre, request_passage, receive_base_visited et
## world_info["passages"] ;
## 39 : un arbre qu'on coupe, receive_tree_struck et receive_tree_fell ; le souffle dans
## receive_body ;
## 40 : aucun message nouveau, mais une règle que le joueur devine et que le serveur
## tranche (Felling : un toit qui touche ses feuilles ne retient plus un arbre) : deux
## versions qui la liraient autrement laisseraient des rondins fantômes ;
## 41 : aucun message nouveau, mais le sol remué ne se lit plus pareil (ShownGround) : entre deux
## versions, une chute serait mal comptée et un bloc posé tout près de soi refusé à tort ;
## 42 : jamais mis en ligne ;
## 43 : voyager entre pierres de chemin rallumées, request_waystone_travel et sa règle dans
## world_info["rules"] ; pierres à énigme (champ « riddle » d'une pierre envoyée aux joueurs,
## core/stone_riddles.gd) ;
## 44 : un arbre abattu repousse, receive_tree_back, le jour de la chute à la fin de
## receive_tree_fell, et world_info["stumps"] ;
## 45 : la mer vivante. Un radeau est à l'ancre ou à la dérive : son allure DRIFT dans son
## état, et lâcher la barre dit lequel des deux on veut, request_stop_driving(drift) ;
## 46 : les grandes créatures : receive_great, request_great et world_info["great"] ;
## 47 : en main et sur soi. Un objet dans la barre et dans la main, par sa clé : request_set_hotbar,
## request_hold, world_info["hotbar"] et la 5e valeur de l'état d'un joueur ; ce que l'on
## porte, request_equip, receive_player_equipment et le champ « equipment » d'un joueur ;
## receive_great dit aussi la marche du géant de mousse, « walk » ;
## 48 : dans cette marche, les pas qu'il reprend, « backs » : sans eux, on le verrait ailleurs ;
## 49 : receive_great dit aussi la route de la tortue-île, « tour », et qui est sur elle a pour
## radeau ABOARD_TURTLE).
const PROTOCOL_VERSION := 49

# --- Ids de blocs -------------------------------------------------------------

## Les ids de blocs 0 à BASE_BLOCK_IDS - 1 sont réservés au jeu de base
## (core/blocks.gd) ; les blocs des futurs packs auront des ids au-delà. Un
## bloc de base ne dépassera jamais cette limite (vérifié par les tests).
const BASE_BLOCK_IDS := 1024
## Plus grand id de bloc possible : les modifications l'écrivent sur 16 bits
## (ChunkEdits) et le canal TYPE des voxels de Voxel Tools est en 16 bits
## (vérifié par les tests). Un id inconnu reste gardé tel quel, jusqu'à celui-ci.
const BLOCK_ID_MAX := 65535
## Préfixe des clés texte du jeu de base (« waystone:stone ») ; les packs ont
## le leur. Les sauvegardes désignent les blocs ainsi (table des blocs,
## inventaire, barre : Blocks.text_key) ; les ids des anciens fichiers se
## lisent toujours (Blocks.id_of_saved).
const BASE_NAMESPACE := "waystone:"

# --- Sels du tirage au sort -----------------------------------------------------

# Un sel par tirage (WorldShape.derive_seed), tous différents (testé). Pris :
# 1 à 6, 10 et 11 (relief, arbres, charbon : écrits dans WorldShape), puis les
# constantes en _SALT de ce fichier. Les trois suivants sont réservés d'avance
# à des jalons à venir (docs/ordonnancement.md §3.2) ; rien ne les lit encore.

## Le vent (jalon 11).
const WIND_SALT := 15
## Les dangers (jalon 15).
const DANGER_SALT := 16
## Arbres et filons des packs (jalon 14). Ne change plus jamais : il placera
## des blocs dans des mondes sauvegardés.
const FEATURE_SALT := 17
## Le décalage des coins du sol montré (ShownGround). 18 est aux filons, 19 aux
## grandes créatures (docs/ordonnancement.md §3.2). Le changer ne touche aucun bloc, mais déplace
## de quelques dixièmes de bloc le sol sous les pieds.
const SHOWN_SALT := 20
## Le courant qui emmène un radeau à la dérive (Current). Le changer ne touche aucun bloc.
const CURRENT_SALT := 21

# --- Monde ------------------------------------------------------------------

## Taille du monde en blocs (X et Z). Monde fini : de 0 à WORLD_SIZE - 1.
const WORLD_SIZE := 2048
## Hauteur du monde en blocs. Y va de 0 à WORLD_HEIGHT - 1.
const WORLD_HEIGHT := 256
## Taille d'un chunk (imposée par VoxelTerrain : blocs de 16³).
const CHUNK_SIZE := 16
## Niveau de la mer : les blocs d'eau remplissent tout ce qui est vide
## sous ce niveau (y < SEA_LEVEL).
const SEA_LEVEL := 64

# --- Relief -----------------------------------------------------------------
# ATTENTION : changer une valeur de cette section (ou WORLD_SIZE) change le
# terrain de tous les mondes existants. Incrémenter alors WORLDGEN_VERSION.

## Hauteur du fond de l'océan profond (bords du monde).
const OCEAN_FLOOR := 28
## Hauteur moyenne des plaines.
const LAND_BASE := 70
## Amplitude des collines au-dessus de LAND_BASE.
const HILLS_AMPLITUDE := 22
## Amplitude supplémentaire des montagnes.
const MOUNTAIN_AMPLITUDE := 70
## Largeur (en blocs) de la bande des bords où le relief plonge vers l'océan.
const EDGE_FALLOFF := 384
## Épaisseur de la couche de terre sous l'herbe.
const DIRT_DEPTH := 4
## Les plages : sable jusqu'à cette hauteur au-dessus de la mer.
const BEACH_HEIGHT := 1
## Plus haut point possible du terrain (sert à remplir l'air sans calcul).
const TERRAIN_MAX_Y := LAND_BASE + HILLS_AMPLITUDE + MOUNTAIN_AMPLITUDE + 4
## En montagne, au-dessus de cette hauteur, la surface est de la pierre nue.
const STONE_PEAK_Y := LAND_BASE + HILLS_AMPLITUDE + int(MOUNTAIN_AMPLITUDE * 0.12)

## Bruits (fréquence = 1 / taille caractéristique en blocs).
const CONTINENT_FREQUENCY := 1.0 / 700.0
const CONTINENT_OCTAVES := 3
## Décalage de la continentalité : plus il est grand, plus il y a de terre.
const CONTINENT_BIAS := 0.3
const CONTINENT_SCALE := 0.75
const HILLS_FREQUENCY := 1.0 / 110.0
const HILLS_OCTAVES := 4
const MOUNTAINS_FREQUENCY := 1.0 / 380.0
const MOUNTAINS_OCTAVES := 4
## Seuil du bruit « crêtes » à partir duquel les montagnes apparaissent.
const MOUNTAINS_THRESHOLD := 0.15
## Pente du fond marin : plus c'est grand, plus il plonge vite au large.
const OCEAN_SLOPE := 2.5
## Zone de transition de la côte, en valeur de continentalité.
const COAST_START := -0.06
const COAST_END := 0.12
## Continentalité à partir de laquelle on est « en pleine terre » (relief complet).
const INLAND_START := 0.05
const INLAND_FULL := 0.6
## Les collines près des côtes sont atténuées à cette fraction.
const COAST_HILLS_FACTOR := 0.35

# --- Biomes (jalon 6) : relief v2 ---------------------------------------------------
# Section « Relief » elle aussi : tout changement change le terrain.

## Humidité : grandes zones (plaine sèche, forêt, marais humide).
const HUMIDITY_FREQUENCY := 1.0 / 520.0
const HUMIDITY_OCTAVES := 2
## Détail local : mares du marais, plaques d'argile de la plaine.
const DETAIL_FREQUENCY := 1.0 / 22.0
## Îlots au large des côtes.
const ISLAND_FREQUENCY := 1.0 / 70.0
## Demi-largeur (en humidité) des transitions entre biomes.
const BIOME_BLEND := 0.08
## Plaine : humidité sous ce seuil ; ses collines sont aplaties à cette fraction.
const PLAINS_HUM_MAX := -0.10
const PLAINS_HILLS_FACTOR := 0.35
## Marais : humidité au-dessus de ce seuil, assez loin dans les terres, et
## jamais en montagne (poids de montagne au-delà duquel il disparaît).
const MARSH_HUM_MIN := 0.30
const MARSH_INLAND_FULL := 0.25
const MARSH_MOUNTAIN_CUTOFF := 0.15
## Sol du marais : SEA_LEVEL + MARSH_RISE, creusé de mares là où le détail
## dépasse MARSH_POOL_THRESHOLD, jusqu'à MARSH_POOL_DEPTH blocs plus bas quand
## il atteint MARSH_POOL_FULL.
const MARSH_RISE := 1
const MARSH_POOL_DEPTH := 3.0
const MARSH_POOL_THRESHOLD := 0.30
const MARSH_POOL_FULL := 0.45
## Anneau de mousse luisante autour des mares : détail au-dessus de ce seuil,
## hors de l'eau.
const MOSS_RING_MIN := 0.15
## Épaisseur de boue sous le dessus du marais, d'argile sous les plaques d'argile.
const MUD_DEPTH := 2
const CLAY_PATCH_THRESHOLD := 0.45
const CLAY_DEPTH := 2
## Poids de montagne à partir duquel le biome est « Montagne ».
const MOUNTAIN_BIOME_MIN := 0.20
## Au-dessus de cette hauteur, les montagnes sont enneigées.
const SNOW_Y := LAND_BASE + HILLS_AMPLITUDE + int(MOUNTAIN_AMPLITUDE * 0.36)
## Plage : sable jusqu'à cette hauteur au-dessus de la mer, près des côtes.
const BEACH_BIOME_SAND_HEIGHT := 3
## Îlots : bande de continentalité où ils apparaissent (montée, plein, arrêt
## avant la côte) et seuil du bruit. Un îlot monte du fond marin d'au plus
## ISLAND_FLANK blocs (pente douce), et son sommet est arasé à
## SEA_LEVEL + ISLAND_HEIGHT.
const ISLAND_C_MIN := -0.45
const ISLAND_C_FULL := -0.30
const ISLAND_C_STOP := -0.22
const ISLAND_THRESHOLD := 0.15
const ISLAND_HEIGHT := 5
const ISLAND_FLANK := 45.0

# --- Éléments générés (jalon 6) : arbres et charbon ----------------------------
# Section « Relief » elle aussi : tout changement change le monde.
# Règle : chaque élément tient dans sa cellule (une colonne ne dépend que d'une
# cellule d'arbre et d'une cellule de gisement) et WorldShape.block_at le
# reproduit exactement (voir world/features.gd).

## Arbres : un au plus par cellule de TREE_CELL × TREE_CELL colonnes. Le tronc
## est à TREE_TRUNK_MARGIN + (0 à TREE_TRUNK_SPREAD - 1) du coin de la cellule ;
## la couronne s'étend à TREE_CROWN_RADIUS colonnes autour (elle reste dans la
## cellule : vérifié par les tests).
const TREE_CELL := 6
const TREE_TRUNK_MARGIN := 2
const TREE_TRUNK_SPREAD := 2
const TREE_CROWN_RADIUS := 2
## Hauteur du tronc (blocs de bois), de TREE_TRUNK_MIN à TREE_TRUNK_MAX.
const TREE_TRUNK_MIN := 4
const TREE_TRUNK_MAX := 6
## Un arbre qui tombe (Felling) rend, en plus de ses rondins, un Feuillage pour
## FELL_LEAVES_PER feuilles parties d'un coup.
const FELL_LEAVES_PER := 12
## Pour savoir si ce qui touche ses feuilles tient sans lui, on suit au plus tant de blocs
## bâtis (Felling._hangs).
const FELL_HOLD_MOST := 256
## Encoche du tronc, en part de son diamètre : au premier coup, puis au bord de tomber.
const NOTCH_LEAST := 0.15
const NOTCH_MOST := 0.50
## Ce qu'un coup fait voir : des copeaux (« basse » : PEINT_PRESETS), et la couronne qui
## frissonne CROWN_SHAKE secondes.
const CHIPS := 8
const CROWN_SHAKE := 0.35
## Un arbre abattu repousse de sa souche (Regrowth). Jours du monde après la chute : des tiges
## autour d'elle, un jeune arbre qui la cache (GROVE_YOUNG_SIZE de sa taille), puis l'arbre
## entier, rendu à la grille.
const GROVE_SHOOTS_DAYS := 1
const GROVE_YOUNG_DAYS := 2
const GROVE_BACK_DAYS := 3
const GROVE_YOUNG_SIZE := 0.60
## Une couronne que plus rien ne tient (le bas du tronc pris un jour, avant que les arbres ne
## tombent) se couche d'elle-même quand un joueur passe à moins de GROVE_WAKE blocs de son
## tronc ; une toutes les GROVE_FALL_EVERY secondes au plus.
const GROVE_WAKE := 20
const GROVE_FALL_EVERY := 3.0
## Rendu à moins de GROVE_GROW_NEAR blocs du joueur, il grandit en GROVE_GROW_SECONDS secondes ;
## plus loin, il est là.
const GROVE_GROW_NEAR := 40.0
const GROVE_GROW_SECONDS := 2.0
## Les feuilles autour du tronc commencent à TREE_CROWN_DROP blocs sous son sommet.
const TREE_CROWN_DROP := 2
## Pas d'arbre au-dessus de la limite des neiges (pied du tronc plus haut).
const TREE_MAX_GROUND_Y := SNOW_Y
## Plus haut y (exclu) d'un élément généré : sommet du plus grand arbre au pied
## le plus haut. Doit rester <= TERRAIN_MAX_Y (sortie anticipée du générateur).
const FEATURE_MAX_Y := TREE_MAX_GROUND_Y + TREE_TRUNK_MAX + 1
## Charbon : au plus un gisement par cellule de ORE_CELL × ORE_CELL colonnes
## (ORE_CELL divise CHUNK_SIZE), dans ORE_CELL_PER_MILLE cellules sur mille dont
## la colonne centrale est en montagne. Centre à ORE_CENTER_MARGIN + (0 à
## ORE_CENTER_SPREAD - 1) du coin de la cellule, rayon (distance de Manhattan)
## de ORE_RADIUS_MIN à ORE_RADIUS_MAX, à moins de ORE_MAX_DEPTH blocs sous la
## surface au centre. Le charbon ne remplace que de la pierre, et seulement
## dans les colonnes de montagne (un gisement au bord s'arrête au biome).
const ORE_CELL := 8
const ORE_CELL_PER_MILLE := 450
const ORE_CENTER_MARGIN := 2
const ORE_CENTER_SPREAD := 4
const ORE_RADIUS_MIN := 1
const ORE_RADIUS_MAX := 2
const ORE_MAX_DEPTH := 8
## Affichage d'une veine sur le relief sans cubes (ReliefMesh) : triangles de
## pierres au plus dans un carré de 16, et coût au plus d'un carré à veine, en
## fois celui d'un carré ordinaire (testés).
const ORE_TRIANGLES_MAX := 1500
const ORE_SQUARE_COST_MAX := 1.5

# --- Point d'apparition --------------------------------------------------------

## Pas de la recherche en spirale du point d'apparition.
const SPAWN_SEARCH_STEP := 8
## Écart de hauteur max autour du point d'apparition (terrain pas trop pentu).
const SPAWN_MAX_SLOPE := 2
## Distance des voisins testés pour la pente.
const SPAWN_SLOPE_PROBE := 3
## Chaque biome terrestre doit se trouver à moins de cette distance (blocs) du
## point d'apparition : le voyage compte, mais reste à portée.
const BIOME_MAX_TRAVEL := 900
## Hors montagne, écart de hauteur maximal entre deux colonnes voisines.
const MAX_BIOME_STEP := 4

# --- Affichage ---------------------------------------------------------------

## Distance d'affichage du joueur local (en blocs).
const VIEW_DISTANCE := 160
## Portée du terrain voxel quand il n'est plus dessiné (World.hide_terrain) : la
## visée, les ouvrages qu'on touche et la caméra du mode photo, avec de l'avance
## pour le vol libre.
const HIDDEN_TERRAIN_DISTANCE := 64
## Brume normale, et brume maximale au bord du monde (elle s'épaissit à
## l'approche du bord pour cacher la fin du monde).
const FOG_DENSITY := 0.0035
const EDGE_FOG_DENSITY := 0.012
## Signe peint d'un bloc (réglage « mark », Blocks.mark_color) qui n'a ni
## « mark_color » ni cadre : sa couleur assombrie de cette fraction, dans les
## deux styles. Réglage à part des joints du style mid-poly
## (BlockLibrary.STYLE_JOINT_DARKEN), qui ne règlent que l'atlas mid-poly.
const MARK_DARKEN := 0.35

# --- Joueur ------------------------------------------------------------------

const PLAYER_WALK_SPEED := 4.5
const PLAYER_SPRINT_SPEED := 7.5
const PLAYER_FLY_SPEED := 18.0
const PLAYER_JUMP_VELOCITY := 7.5 # saute un peu plus d'un bloc
const PLAYER_GRAVITY := 22.0
const PLAYER_MOUSE_SENSITIVITY := 0.0025
## Nage. À la surface, le corps flotte de lui-même, les pieds à SWIM_FLOAT sous l'eau (un
## peu moins avec Espace : SWIM_LIFT) ; il plonge si l'on avance en regardant plus bas que
## SWIM_DIVE_TOP_PITCH (rad) pendant SWIM_DIVE_HOLD secondes, ou tout de suite avec la
## touche pour descendre ; sous l'eau il suit le regard, et avancer en regardant plus bas que
## SWIM_DIVE_PITCH suffit. Qui n'a pas plongé
## remonte seul (SWIM_RISE_SPEED) ; qui plonge et ne touche plus à rien reste là, sauf la
## tête hors de l'eau (moins de SWIM_SURFACE plus bas que s'il flottait). L'élan
## (SWIM_GLIDE, par seconde) glisse au lieu de s'arrêter net.
const SWIM_FLOAT := 0.85
const SWIM_LIFT := 0.1
const SWIM_SURFACE := 0.7
const SWIM_DIVE_PITCH := 0.6
const SWIM_DIVE_TOP_PITCH := 0.87
const SWIM_DIVE_HOLD := 0.35
const SWIM_UP_SPEED := 3.5
const SWIM_DOWN_SPEED := 3.0
const SWIM_RISE_SPEED := 1.8
const SWIM_GLIDE := 5.0
const SWIM_SETTLE := 6.0
## Vitesse gardée en tombant à l'eau : on y plonge un peu, sans aller au fond.
const SWIM_PLUNGE := 5.0
const SWIM_SPEED_FACTOR := 0.6
## Se hisser hors de l'eau (Hoist) : sur un bord à HOIST_REACH blocs au plus au-dessus de
## l'eau et HOIST_LEAST au moins au-dessus des pieds, en avançant contre lui depuis
## HOIST_PUSH_SECONDS, ou avec Espace en le regardant. On essaie des appuis de plus en plus
## hauts (HOIST_STEP), puis de plus en plus loin (HOIST_FORWARD) ; durée : HOIST_SECONDS, et
## HOIST_SECONDS_PER_BLOCK par bloc monté ; pas plus d'une recherche par HOIST_SEARCH_EVERY.
const HOIST_REACH := 1.8
const HOIST_LEAST := 0.3
const HOIST_STEP := 0.15
const HOIST_FORWARD: Array[float] = [0.55, 0.8, 1.1]
const HOIST_PUSH_SECONDS := 0.12
const HOIST_SECONDS := 0.3
const HOIST_SECONDS_PER_BLOCK := 0.2
const HOIST_SEARCH_EVERY := 0.1
## Un radeau qui bouge de plus de blocs d'un pas à l'autre n'avance pas : on l'a appelé
## ailleurs, et qui s'y hissait ne le suit pas.
const HOIST_RAFT_LEAP := 1.0
## Un bord se prend, ou aucun, depuis ce temps (s) : l'aide le dit.
const HOIST_TELL_AFTER := 0.2
## Un bord abordé de biais se prend de face tant que cet angle (cosinus) le permet ; on se
## pose sur ce qui affleure à HOIST_WET sous l'eau, pas plus bas ; et l'on se hisse les
## pieds à HOIST_DEEPEST sous l'eau, au plus.
const HOIST_ASKEW := 0.4
const HOIST_WET := 0.6
const HOIST_DEEPEST := 1.5
## Le souffle (Breath) : BREATH_SECONDS la tête sous l'eau, montrées en BREATH_BUBBLES
## bulles ; il revient en BREATH_BACK_SECONDS à l'air. En dessous de BREATH_LOW (part), on
## prévient. À bout, le Passeur remonte seul à BREATH_UP_SPEED s'il n'y a que de l'eau
## au-dessus de lui (regardé toutes les BREATH_LOOK_EVERY s) ; en
## Voyage, après BREATH_GRACE s, il perd un cran de forces par BREATH_HURT_SECONDS.
const BREATH_SECONDS := 45.0
const BREATH_BUBBLES := 9
const BREATH_BACK_SECONDS := 4.0
const BREATH_LOW := 0.34
const BREATH_UP_SPEED := 2.5
const BREATH_LOOK_EVERY := 0.2
const BREATH_GRACE := 3.0
const BREATH_HURT_SECONDS := 3.0
## Jauge : effacée BREATH_HIDE_SECONDS après que tout est revenu ; côté (px) d'une bulle, et
## l'écart entre deux ; le mot « souffle » l'accompagne les BREATH_NAMED premières fois.
const BREATH_HIDE_SECONDS := 1.2
const BREATH_BUBBLE_SIZE := 18.0
const BREATH_BUBBLE_GAP := 4.0
const BREATH_NAMED := 3
const BREATH_VEIL_ALPHA := 0.5
## Hauteur des yeux au-dessus des pieds.
const PLAYER_EYE_HEIGHT := 1.6
## Le joueur ne peut pas sortir du monde : marge par rapport aux bords.
const PLAYER_BORDER_MARGIN := 0.5
## Si le joueur passe sous ce y (sous le monde), on le remonte à la surface.
const FALL_RESCUE_Y := -16.0
## Le joueur ne peut pas monter plus haut que WORLD_HEIGHT + cette marge.
const PLAYER_MAX_ABOVE_WORLD := 32.0
## Rayon de la capsule du joueur et hauteur totale (collisions, validation serveur).
const PLAYER_RADIUS := 0.3
const PLAYER_HEIGHT := 1.75

# --- Interaction avec les blocs ------------------------------------------------

## Portée pour casser / poser, en blocs, depuis les yeux.
const PLAYER_REACH := 6.0
## Tolérance du serveur sur la portée (latence, position un peu en retard).
const REACH_TOLERANCE := 2.0
## Intervalle (s) entre deux actions quand on garde le bouton enfoncé.
const BLOCK_ACTION_REPEAT := 0.22
## Les blocs en dessous de ce y ne peuvent pas être cassés (fond du monde).
const MIN_BREAKABLE_Y := 1
## Nombre maximum d'un même bloc (ou d'un même objet, s'il n'a pas son propre
## « max ») dans l'inventaire.
const STACK_MAX := 999
## Nombre de cases (et de touches, actions slot_1 à slot_9) de la barre de blocs.
const HOTBAR_SIZE := 9
## Durée (s) pendant laquelle le viseur se fie à sa dernière lecture des zones gardées, et de
## ce qui se prend ou se pose à bord d'un radeau.
const ZONE_ANSWER_TIME := 0.5
## Après un changement de la barre, le client l'envoie au serveur (qui la
## sauvegarde) au plus une fois par ce délai (s).
const HOTBAR_SYNC_DELAY := 1.0
## Fréquence (Hz) d'envoi de la position du joueur au serveur.
const POSITION_REPORT_RATE := 10.0
## Temps maximal pris en compte entre deux positions reçues (s).
const MAX_REPORT_GAP := 1.0
## Jeton d'identité du client (sauvegarde du joueur) : longueur autorisée.
const PLAYER_TOKEN_MIN_LENGTH := 8
const PLAYER_TOKEN_MAX_LENGTH := 32
## Un bloc modifié pendant que son chunk se génère est réappliqué au chargement,
## pendant au plus ce délai (s).
const PENDING_EDIT_TIMEOUT := 30.0
## Au-delà de cette vitesse (blocs/s), le serveur bride un saut de position.
const MAX_REPORTED_SPEED := 60.0

# --- Radeau (jalon 4) -------------------------------------------------------------
## Taille du pont en blocs : largeur (x) et longueur (z, vers l'avant = -z).
const RAFT_WIDTH := 3
const RAFT_LENGTH := 4
## Partie du radeau sous l'eau (blocs) : le dessous est à SEA_LEVEL - RAFT_DRAFT.
const RAFT_DRAFT := 0.35
## Vitesse maximale (blocs/s), accélération (blocs/s²), rotation (rad/s).
const RAFT_SPEED := 5.0
const RAFT_ACCELERATION := 3.0
const RAFT_TURN_SPEED := 1.0
## Distance max (depuis les yeux) pour appeler son radeau sur l'eau visée.
const RAFT_SUMMON_REACH := 10.0
## Un radeau qui n'a pas la place sur l'eau visée se pose à côté, plutôt plus loin du
## joueur, à cette distance (blocs) au plus, sous un de ces caps, et sans qu'aucun de
## ses blocs vienne à moins de cette marge d'un nageur.
const RAFT_SUMMON_SEARCH := 12
const RAFT_SUMMON_HEADINGS := 8
const RAFT_SUMMON_CLEARANCE := 0.5
## Chercher de l'eau où il tiendrait (RaftWaters.has_room_near) : tant de directions, un
## regard tous les tant de blocs. Au bord de l'eau, à RAFT_SHORE_REACH blocs ou moins, le
## conseil du radeau vient, et reste jusqu'à RAFT_SHORE_LEAVE ; appelé trop loin d'elle, le
## refus la signale à RAFT_SHORE_FAR blocs ou moins.
const RAFT_SHORE_LOOKS := 16
const RAFT_SHORE_STEP := 4.0
const RAFT_SHORE_REACH := 8.0
const RAFT_SHORE_LEAVE := 16.0
const RAFT_SHORE_FAR := 48.0
## Distance max (joueur → centre du radeau) pour prendre la barre.
const RAFT_BOARD_DISTANCE := 3.5
## Il ne la prend que s'il est à sa place ou presque (blocs), ou s'il la regarde (cosinus
## de l'angle au plus grand) : à bord, la touche ne doit pas servir à ça sans le vouloir.
const RAFT_HELM_AT_HAND := 1.3
const RAFT_HELM_LOOK := 0.8
## À l'eau, il la prend de tout autour, à tant de blocs du pont : elle le hisse à bord.
const RAFT_SWIM_REACH := 1.5
## La barre prise, le regard se tourne vers la proue : tangage (rad), et rapidité (par
## seconde) ; il y est en une demi-seconde. Un cap changé de plus que ça (rad) entre deux
## images : le joueur a tourné la tête, on la lui laisse.
const RAFT_HELM_PITCH := -0.15
const RAFT_HELM_LOOK_TURN := 7.0
const RAFT_HELM_LOOK_KEPT := 0.0001
## Vue du barreur : ce qui est bâti devant lui, à tant de cases de côté, la bouche ; la
## caméra passe alors à tant de blocs au-dessus.
const RAFT_VIEW_HALF := 2
const RAFT_VIEW_OVER := 1.1
## Un barreur qui s'éloigne plus que ça du radeau (côté serveur) lâche la barre.
const RAFT_HELM_RELEASE_DISTANCE := 6.0
## Il ne la lâche que s'il reste trop loin pendant ce délai (s) : la position
## qu'il envoie a toujours un peu de retard sur le radeau.
const RAFT_HELM_RELEASE_DELAY := 2.0
## Sans consigne du barreur pendant ce délai (s), le radeau lâche les gaz.
const RAFT_INPUT_TIMEOUT := 0.5
## Écart minimal entre les centres de deux radeaux (blocs).
const RAFT_MIN_SPACING := 5.0
## Pas (blocs) des points testés sous le radeau pour vérifier qu'il flotte.
const RAFT_FOOTPRINT_STEP := 0.5
## Place du barreur : à l'arrière du pont (distance au centre, blocs).
const RAFT_SEAT_BACK := 1.2
## Hauteur du dessus du pont au-dessus de l'origine du radeau (dessous des
## planches), en blocs : là où se tiennent les pieds de ceux qui sont dessus.
const RAFT_DECK_HEIGHT := 1.0
## Un passager est « sur le pont » si ses pieds sont à moins de cette hauteur
## (blocs) du dessus du pont, et au plus à PLAYER_RADIUS du bord.
const RAFT_DECK_TOLERANCE := 0.3
## Le serveur ne relaie la position d'un passager dans le repère de son radeau
## que si elle tombe à moins de cette distance (blocs) de sa position dans le
## monde : sa position a toujours un peu de retard sur le radeau.
const RAFT_PASSENGER_TOLERANCE := 6.0
## Temps (s) que met un radeau affiché à rejoindre la place reçue : un peu plus
## que l'intervalle entre deux états, pour ne pas s'arrêter si l'un tarde.
const RAFT_GLIDE := 1.5 / PLAYER_SYNC_RATE
## Radeau agrandi (jalon 11, RaftShape). Cases permises, bornes comprises :
## centrées sur l'origine, le radeau tourne donc autour de son milieu ; et
## nombre de blocs au plus.
const RAFT_GRID_MIN := Vector3i(-3, 0, -4)
const RAFT_GRID_MAX := Vector3i(5, 5, 7)
const RAFT_MAX_BLOCKS := 240
## Le barreur se tient dans la colonne du milieu, à cette distance (blocs) du
## bord arrière du pont, avec ce nombre de cases libres au-dessus du pont.
const RAFT_SEAT_COLUMN := 1
const RAFT_SEAT_EDGE := RAFT_LENGTH / 2.0 - RAFT_SEAT_BACK
const RAFT_SEAT_CLEARANCE := 2
## Arrivé à bord (rentrer, s'éveiller, revenir dans la partie), on n'est posé à la
## place du barreur que si toute autre est plus loin de ce nombre de blocs.
const RAFT_SEAT_AVOID := 6.0
## États des radeaux : envoyés quand ils changent, le dernier ce nombre de fois de
## suite (un paquet se perd), et tous, même immobiles, à cet intervalle (s).
const VEHICLE_LAST_STATE_SENT := 3
const VEHICLE_IDLE_RESEND := 5.0
## Vent (jalon 11, Wind) : jours qu'il met à faire un tour, balancement autour de ce
## tour régulier (tours), et force la plus douce (la plus vive vaut 1).
const WIND_TURN_DAYS := 6.0
const WIND_SWAY := 0.05
const WIND_FORCE_MIN := 0.5
## Il est « dans le dos » (ou « de face ») quand le cosinus de l'angle entre le cap et
## lui dépasse ceci : un tiers de tour chacun.
const WIND_BEHIND := 0.5
## Voiles qui comptent au plus, et ce qu'elles ajoutent à la vitesse du radeau
## (blocs/s) : autant de face que de travers, davantage dans le dos,
## jamais plus que SAIL_BOOST_MAX.
const SAILS_MAX := 3
const SAIL_BOOST_BASE := 1.5
const SAIL_BOOST_WIND := 2.0
const SAIL_BOOST_MAX := 5.0
## Voiles à l'écran (Raft.blow) : ce qu'elles se gonflent, de face ou de travers et au
## repos (1 : pleines, vent dans le dos) ; ce que leur vergue tourne au plus (rad), et
## le temps qu'elles mettent à prendre le vent (s).
const SAIL_FULL_LEAST := 0.45
const SAIL_SLACK := 0.10
const SAIL_BRACE_MAX := 0.7
const SAIL_FILL_SECONDS := 0.9
## Changement sous lequel une voile ne le redit pas à la carte graphique.
const SAIL_STILL := 0.002
## Houle (Swell, affichage seul) : hauteur des vagues (blocs, la mer au repos étant à 0) ;
## secondes au bout desquelles elle recommence ; part de seconde qu'elle rattrape par
## seconde ; ce qu'un coin de radeau s'écarte au plus de sa place (il cale de RAFT_DRAFT) ;
## part qui en reste là où le fond est tout près ; vitesse (1/s) à laquelle on la suit en
## montant à bord ou en en descendant.
const SWELL_HEIGHT := 0.11
const SWELL_CYCLE := 180.0
const SWELL_CATCHUP := 0.2
const SWELL_HULL_MAX := 0.20
const SWELL_SHALLOW := 0.35
const SWELL_FOLLOW := 9.0
## « Balancement du radeau », dans la pause : l'affichage de chacun, chez soi. Une clé du profil
## ([options] swell), dans l'ordre du bouton -> le mot qu'il montre, la hauteur des vagues
## (blocs), la part qu'en prend ce qui flotte. Sans choix : le premier. Et le temps (s) que la
## mer met à passer d'un choix à l'autre.
const SWELL_SOFT := "doux"
const SWELL_STRONG := "fort"
const SWELL_NONE := "aucun"
const SWELL_CHOICES := {
	SWELL_SOFT: {"word": "doux", "height": SWELL_HEIGHT, "part": 1.0},
	SWELL_STRONG: {"word": "plus fort", "height": 0.16, "part": 1.0},
	SWELL_NONE: {"word": "aucun", "height": SWELL_HEIGHT, "part": 0.0},
}
const SWELL_CHANGE_SECONDS := 1.5
## Part de cette houle que prend ce qui flotte sans être un radeau, vu d'ici : un nageur,
## un nénuphar (affichage seul).
const SWIMMER_BOB := 0.5
## À l'ancre, il pivote un peu autour d'elle : jusqu'à cet angle (rad), tant de fois par
## SWELL_CYCLE ; et le temps (s) qu'il met à s'y prendre.
const SWELL_SWING := 0.022
const SWELL_SWINGS := 5
const SWELL_SWING_SECONDS := 4.0
## Courant (Current) : taille de ses boucles (blocs), jours qu'elles mettent à changer,
## vitesse (blocs/s : à la nage, 2,7), profondeurs où il n'est rien et où il est tout,
## écart entre deux lectures.
const CURRENT_SPAN := 260.0
const CURRENT_TURN_DAYS := 8.0
const CURRENT_SPEED := 0.6
const CURRENT_LEAST_DEPTH := 2.0
const CURRENT_FULL_DEPTH := 16.0
const CURRENT_STEP := 3.0
## Distances (blocs) au bord du monde : plus près que la première, dans la brume du large,
## il ramène vers les terres ; au-delà de la seconde, il est tout entier.
const CURRENT_EDGE := Vector2(90.0, 220.0)
## À la dérive : au moins cette vitesse (blocs/s) en lâchant la barre, sinon il mouille ;
## ce qu'il met à prendre le courant (blocs/s²) et à s'y tourner (rad/s) ; relu et gardé
## tous les tant de secondes ; ce qu'il lui faut de large devant lui (blocs) ; secondes sans
## personne à bord avant que l'ancre ne tombe. Le serveur se contente de DRIFT_LEAST_SPEED :
## ce que l'on voit du radeau est un peu en retard sur lui. Descendu depuis moins de
## DRIFT_OVERBOARD secondes et les pieds dans l'eau, on est tombé de ce radeau-là.
const DRIFT_LEAVE_SPEED := 0.5
const DRIFT_LEAST_SPEED := 0.1
const DRIFT_ACCELERATION := 1.5
const DRIFT_TURN := 0.02
const DRIFT_LOOK := 0.5
const DRIFT_CLEARANCE := 3.0
const DRIFT_ALONE := 1.5
const DRIFT_OVERBOARD := 3.0
## Étape « Une maison sur l'eau » du carnet : blocs de plus que le pont d'origine.
const RAFT_HOUSE_BLOCKS := 30
## Prises, poses et appels de radeau que le serveur accepte d'un joueur : tant d'un
## coup, puis tant par seconde. Bien plus qu'une main (BLOCK_ACTION_REPEAT), assez peu
## pour que refaire la forme du radeau à chaque fois ne pèse pas sur les autres.
const RAFT_ACTIONS_BURST := 12.0
const RAFT_ACTIONS_RATE := 10.0
## « À bord » jusqu'à cette hauteur (blocs) au-dessus d'un bloc du radeau : un
## passager qui saute reste du voyage. Debout : RAFT_DECK_TOLERANCE.
const RAFT_ABOARD_HEIGHT := 1.6
## Pas de physique de suite, debout ailleurs que sur le radeau, avant qu'il ne porte plus
## (Player._stands_elsewhere) : un pont où l'on est resté, pas le bord d'un toit.
const RAFT_OFF_TICKS := 3
## Un radeau tourne à RAFT_TURN_SPEED tant que son bord le plus loin est à ce
## rayon (blocs) ou moins, puis de moins en moins vite, jusqu'à cette part.
const RAFT_TURN_RADIUS := 2.5
const RAFT_TURN_MIN := 0.5
## Dès qu'un des deux radeaux a grandi, leurs coques gardent aussi cet écart (blocs).
const RAFT_HULL_MARGIN := 0.5
## Colonnes d'eau gardées en mémoire par le serveur (RaftWaters) : au-delà, on
## oublie tout et on relit.
const RAFT_WATERS_CACHE_MAX := 65536
## Au large, un grand radeau ne regarde que le tour de sa coque, plus loin qu'elle de
## cette marge, un point par bloc : entre deux points, le coin d'un bloc n'entre pas
## de plus d'un demi-bloc, il est donc vu avant de toucher la coque.
const RAFT_OPEN_MARGIN := 0.5
## Un grand radeau sorti du large regarde s'il y est revenu tous les N pas.
const RAFT_OPEN_LOOK_STEPS := 15

# --- Bases (jalon 5) -------------------------------------------------------------

## Une base revendique un carré de (2 × BASE_ZONE_HALF + 1) blocs de côté centré
## sur son totem, sur toute la hauteur du monde.
const BASE_ZONE_HALF := 16
## Nombre de bases par joueur (limite douce, cadrage §4).
const BASE_MAX_PER_PLAYER := 16
## Invités par base.
const BASE_MAX_GUESTS := 16
## Longueur max du nom d'une base.
const BASE_NAME_MAX_LENGTH := 24
## Rayon (blocs) de recherche d'une place libre près du totem pour réapparaître.
const BASE_RESPAWN_SEARCH := 3
## Marge (blocs) entre le point d'apparition du monde et toute zone de base : les
## nouveaux venus ne doivent jamais apparaître dans la zone de quelqu'un.
const BASE_SPAWN_CLEARANCE := 16
## Hauteur (au-dessus du totem) de l'étiquette affichant le nom de la base.
const BASE_LABEL_HEIGHT := 2.6
## Elle garde la même taille à l'écran, celle du pseudo des autres joueurs. Tout près
## (blocs), elle s'efface : on est chez soi, on le sait. Très loin aussi : la carte
## montre où est la base.
const BASE_LABEL_FADE := Vector2(5.0, 9.0)
const BASE_LABEL_FAR := Vector2(80.0, 110.0)

# --- Artisanat (jalon 6) ---------------------------------------------------------

## Nombre maximum de fabrications d'une même recette en une demande.
const CRAFT_MAX_BATCH := 64
## Les recettes « à l'établi » demandent un établi ou un totem posé à au plus
## cette distance (blocs, Tchebychev) du bloc où sont les yeux du joueur.
const CRAFT_STATION_REACH := 4
## Nombre de fabrications du second bouton d'une recette (« ×5 »).
const CRAFT_BATCH_BUTTON := 5
## Sac ouvert : intervalle (s) entre deux vérifications de l'établi à portée
## (un autre joueur peut le casser).
const CRAFT_STATION_CHECK_INTERVAL := 0.5

# --- Cycle jour/nuit (jalon 6) ---------------------------------------------------
# L'heure du monde se compte en jours écoulés (un flottant : 3,6 = 4e jour,
# 14 h 24). Phase = partie décimale : 0 = minuit, 0,25 = lever du soleil,
# 0,5 = midi, 0,75 = coucher. Voir core/day_cycle.gd.

## Durée d'un jour complet (s) : 20 minutes.
const DAY_LENGTH := 1200.0
## Heure d'un monde neuf (et d'un world.json sans heure) : le matin, 7 h 12.
const NEW_WORLD_TIME := 0.30
## Jour (daylight) en fonction de la hauteur du soleil (sinus, de -1 à 1) :
## nuit pleine sous DAY_BIAS - TWILIGHT, plein jour au-dessus de
## DAY_BIAS + TWILIGHT. Le centre sous l'horizon allonge le jour : la nuit
## pleine dure environ 39 % du cycle (vérifié par les tests : 30 à 40 %).
const DAY_BIAS := -0.1
const TWILIGHT := 0.25
## Lumière ambiante en plein jour et en pleine nuit (jamais en dessous : on
## voit toujours où l'on marche ; mais la nuit est une vraie nuit, où les
## lanternes ressortent : 0,6 avant la fin du jalon 8, trop clair).
const DAY_AMBIENT := 0.7
const NIGHT_AMBIENT := 0.32
## Couleur de l'ambiance de jour (noire : toute l'ambiance vient alors du
## ciel) et de nuit (mêlée à celle du ciel nocturne, très sombre). Réglées,
## avec MOON_ENERGY, pour que la boue du marais (le sol le plus sombre) reste
## lisible de nuit : voir NIGHT_MIN_LUMINANCE. Celle de la nuit, comme la
## lune, est un bleu-gris doux (saturation au plus NIGHT_LIGHT_MAX_SATURATION) :
## un bleu vif (9aaee0) teignait les blocs gris, le bloc tenu et le Passeur
## en bleu marine.
const DAY_AMBIENT_COLOR := Color.BLACK
const NIGHT_AMBIENT_COLOR := Color("a6aec0")
const NIGHT_LIGHT_MAX_SATURATION := 0.2
## Les blocs qui brillent et éclairent (lanterne, feu de camp) ont au moins
## NIGHT_LIGHT_CONTRAST fois la lumière de la nuit (ambiance, renforcée en
## mid-poly, plus lune) : ils ressortent (1,3 fois avant la fin du jalon 8).
const NIGHT_LIGHT_CONTRAST := 2.0
## En mid-poly, la lueur propre de ces blocs la nuit (MIDPOLY_LIGHT_NIGHT_ENERGY,
## émission de leur couleur) et le centre de leur halo (HALO_STRENGTH, ajouté
## à l'image) valent au moins ces multiples de la lumière de la nuit qui
## tombe sur une surface (la même : ambiance renforcée plus lune) : le bloc
## et son halo sont plus clairs que le sol voisin éclairé par la nuit seule
## (0,6 et 0,55 avant la fin du jalon 8 : en dessous).
const NIGHT_EMISSION_CONTRAST := 1.25
const NIGHT_HALO_CONTRAST := 1.0
## Part du ciel dans la lumière ambiante, de jour et de nuit (le reste vient
## de la couleur d'ambiance).
const DAY_SKY_CONTRIBUTION := 0.5
const NIGHT_SKY_CONTRIBUTION := 0.2
## Saturation de l'image en pleine nuit (1 : celle du jour), voir
## SkyController.night_saturation.
const NIGHT_SATURATION := 0.75
## Énergie du soleil (montée de SUN_RISE_START à SUN_RISE_FULL de hauteur
## du soleil) et de la lune (en pleine nuit). Le soleil n'éclaire jamais de
## sous l'horizon (SUN_RISE_START = 0), et le ciel n'est celui du plein jour
## que quand le soleil est à pleine énergie (SUN_RISE_FULL = DAY_BIAS +
## TWILIGHT) : pas de ciel de jour au-dessus d'un sol sans soleil. Lune
## à 0,45 avant la fin du jalon 8 (nuit trop claire).
const SUN_ENERGY := 1.0
const SUN_RISE_START := 0.0
const SUN_RISE_FULL := DAY_BIAS + TWILIGHT
const MOON_ENERGY := 0.28
## Luminance moyenne minimale (0 à 1, couleurs de l'écran) de la boue du
## marais vue de près au crépuscule et en pleine nuit : vérifiée par
## tools/screenshot.gd (captures 5_boue_crepuscule et 5_boue_nuit), qui
## échoue en dessous. Avec l'ambiance de nuit 0,45 et la lune 0,22 (ancienne
## couleur), elle tombait vers 0,08 (sol presque noir). Nuit assombrie à la
## fin du jalon 8 (ambiance 0,32, lune 0,28) : mesurée vers 0,10 la nuit
## (0,115 avant), boue et flaques encore bien lisibles ; le minimum suit, en
## gardant la marge. Ancien style cubique ; pour le style mid-poly, voir
## MIDPOLY_NIGHT_MIN_LUMINANCE.
const NIGHT_MIN_LUMINANCE := 0.095
## La même pour le style mid-poly (boue éclaircie, flaques sans
## assombrissement la nuit) : mesurée vers 0,11 au crépuscule comme la nuit
## (0,14 avant la nuit assombrie). Au moins celle de l'ancien style : un
## réglage de l'ambiance, de la brume ou de la boue qui la ferait
## redescendre se voit.
const MIDPOLY_NIGHT_MIN_LUMINANCE := 0.1
## Le soleil (et la lune) ne passent pas au zénith : leur course est inclinée
## de cet angle (rad) vers le sud.
const SUN_TILT := 0.45
## La lune est à l'opposé du soleil, mais relevée vers le zénith (direction
## + MOON_LIFT × haut) : même au crépuscule, elle éclaire le sol d'au moins
## 0,4 de hauteur. Doit rester sous 1 / cos(SUN_TILT) (sinon sa direction
## peut devenir parallèle à DayCycle.sky_up()).
const MOON_LIFT := 0.6
## Sous ce niveau de jour, le soleil ne projette plus d'ombres.
const SHADOW_MIN_DAYLIGHT := 0.05
## Couleurs du soleil près de l'horizon et haut dans le ciel (à partir de
## SUN_WHITE_ELEVATION de hauteur), et de la lune.
const SUN_LOW_COLOR := Color("ffb36b")
const SUN_HIGH_COLOR := Color("ffffff")
const SUN_WHITE_ELEVATION := 0.5
const MOON_COLOR := Color("b6c1d9")
## Palettes du ciel (haut, horizon) : jour, crépuscule (au milieu de la
## transition), nuit. Le brouillard prend la couleur de l'horizon.
const SKY_DAY_TOP := Color("5290d9")
const SKY_DAY_HORIZON := Color("b8d1eb")
const SKY_DUSK_TOP := Color("3a4f8a")
const SKY_DUSK_HORIZON := Color("f2a07b")
const SKY_NIGHT_TOP := Color("0d1430")
const SKY_NIGHT_HORIZON := Color("26335c")
## Le serveur envoie l'heure à tous les joueurs à cet intervalle (s).
const TIME_SYNC_INTERVAL := 5.0
## Écart (en jours, ~12 s) au-delà duquel l'horloge d'un client se recale
## d'un coup ; en dessous, elle rattrape en douceur en TIME_CATCHUP s.
const TIME_SNAP := 0.01
const TIME_CATCHUP := 2.0
## Annonces « Le soleil se lève » / « La nuit tombe » : passage de ce niveau
## de jour, avec une marge pour ne pas annoncer deux fois de suite.
const DAWN_DAYLIGHT := 0.5
const DAYLIGHT_HYSTERESIS := 0.1

# --- Dormir -------------------------------------------------------------------------
# Tous les joueurs présents dorment en même temps, la nuit : le matin vient (NightRest).

## Phase du réveil, 6 h 43 : juste après la carte de l'aube (DAWN_PHASE), en plein jour
## (le soleil éclaire autant qu'à midi à partir de SUN_RISE_FULL).
const WAKE_PHASE := 0.28
## Tous couchés depuis ce temps (s), la nuit passe : de quoi se raviser.
const SLEEP_SETTLE := 3.0
## Ce qu'elle met à filer à l'écran (s) ; une image en retard ne la fait pas avancer de plus
## de NIGHT_PASS_STEP (s) : jamais une coupure.
const NIGHT_PASS_SECONDS := 7.0
const NIGHT_PASS_STEP := 0.1
## On est couché dans un lit à cette distance de son milieu ou moins (blocs).
const BED_REACH := 0.3

# --- Compteur de jours (jalon 8) ---------------------------------------------------

## Moments de la journée affichés en haut à gauche (« Jour 4 · matin ») :
## [phase de début (voir DayCycle.phase), nom], dans l'ordre. Avant la
## première phase (et après la dernière, qui y revient), c'est la nuit.
const DAY_MOMENTS: Array = [
	[0.22, "aube"],
	[0.30, "matin"],
	[0.45, "midi"],
	[0.55, "après-midi"],
	[0.70, "soir"],
	[0.80, "nuit"],
]
## Nom du moment de la nuit (avant la première phase de DAY_MOMENTS).
const DAY_MOMENT_NIGHT := "nuit"
## Phase du lever du soleil (hauteur du soleil nulle) : la carte de l'aube
## (« Jour 4 — Le soleil se lève. ») s'affiche quand l'horloge la franchit.
const DAWN_PHASE := 0.25
## Carte de l'aube : apparition, maintien, effacement (s).
const DAWN_CARD_FADE_IN := 0.8
const DAWN_CARD_HOLD := 2.5
const DAWN_CARD_FADE_OUT := 1.2
## Taille du texte de la carte de l'aube (« Jour 4 ») et de sa ligne du dessous.
const DAWN_CARD_FONT_SIZE := 46
const DAWN_CARD_SUBTITLE_FONT_SIZE := 20
## Hauteur de la carte de l'aube (fraction de la hauteur de l'écran, depuis
## le haut) : au tiers supérieur.
const DAWN_CARD_TOP := 0.22
## Ligne « Jour N · moment » : taille de l'icône dessinée (soleil ou lune sur un
## petit arc), écart icône-texte.
const DAY_ICON_SIZE := Vector2(30, 18)
const DAY_ICON_GAP := 6

# --- Règles du monde (jalon 8) -----------------------------------------------------
# Choisies à la création du monde (menu), stockées dans world.json
# (« rules » : {"preset": …, "overrides": {…}}). On stocke le préréglage, pas
# les valeurs : un monde Voyage recevra les règles qu'on ajoutera à Voyage
# (santé et appétit doux au jalon 10). Voir core/world_rules.gd.

## Préréglages : Balade (aucun besoin, vol libre permis) et Voyage (le voyage
## compte : à pied et en radeau, sans vol libre).
const RULES_BALADE := "waystone:balade"
const RULES_VOYAGE := "waystone:voyage"
## Réglage : vol libre (F) permis.
const RULE_FREE_FLIGHT := "waystone:free_flight"
## Réglage (jalon 9) : pierres de chemin dans ce monde (lu tant qu'elles ne
## sont pas posées ; sans interface : un override faux donne un monde sans
## pierres).
const RULE_WAYSTONES := "waystone:waystones"
## Réglage (jalon 9) : quantité demandée par une offrande, [min, max], fixée à
## la pose (WorldRules.offering_range, bornée à WAYSTONE_OFFERING_FLOOR..CEIL).
const RULE_OFFERING_RANGE := "waystone:offering_range"
## Réglage (jalon 11) : voyager d'une pierre de chemin rallumée à une autre. Faux dans les
## deux préréglages : c'est une option du monde (WorldRules.OPTIONS), jamais sans les pierres
## (WorldRules.waystone_travel).
const RULE_WAYSTONE_TRAVEL := "waystone:waystone_travel"
## Réglage (jalon 10) : le corps du Passeur (forces, chutes, évanouissement).
## Jamais avec le vol libre (WorldRules.body_enabled). Un override faux (choix
## unique de l'hôte pour un monde Voyage d'avant le jalon 10) le coupe.
const RULE_BODY := "waystone:body"
## Réglage (jalon 10) : l'appétit doux (jamais sans le corps :
## WorldRules.appetite_enabled). Un override faux laisse les forces seules.
const RULE_APPETITE := "waystone:appetite"
## Réglage (jalon 10) : les bêtes (sans interface ; un override faux donne un
## monde sans bêtes, un réglage de session faux une partie sans bêtes :
## WorldRules.session_overrides, le défaut des tests).
const RULE_ANIMALS := "waystone:animals"
## Réservé : la chasse (aucun code, aucune valeur dans les préréglages : rien
## ne meurt jamais).
const RULE_HUNTING := "waystone:hunting"
## Réglage : les grandes créatures (docs/plan_creatures.md). Faux dans les préréglages, pour
## qu'un monde qui existe ne change pas de lui-même : c'est une option (WorldRules.OPTIONS),
## cochée d'avance pour un monde neuf (WorldRules.NEW_WORLD). Fausse, rien ne s'en montre.
const RULE_GREAT_BEASTS := "waystone:great_beasts"
## Valeur de chaque réglage selon le préréglage.
const RULES_PRESETS := {
	RULES_BALADE: {RULE_FREE_FLIGHT: true, RULE_WAYSTONES: true, RULE_OFFERING_RANGE: [4, 6],
		RULE_BODY: false, RULE_APPETITE: false, RULE_ANIMALS: true, RULE_WAYSTONE_TRAVEL: false,
		RULE_GREAT_BEASTS: false},
	RULES_VOYAGE: {RULE_FREE_FLIGHT: false, RULE_WAYSTONES: true, RULE_OFFERING_RANGE: [5, 8],
		RULE_BODY: true, RULE_APPETITE: true, RULE_ANIMALS: true, RULE_WAYSTONE_TRAVEL: false,
		RULE_GREAT_BEASTS: false},
}
## Préréglage d'un nouveau monde (et d'un monde d'avant les règles).
const RULES_DEFAULT := RULES_BALADE
## Sans vol libre, le serveur bride la vitesse HORIZONTALE acceptée d'un
## joueur à pied (blocs/s) : la course fait PLAYER_SPRINT_SPEED (7,5), le vol
## PLAYER_FLY_SPEED (18). Les chutes ne sont jamais bridées ; ni les
## passagers d'un radeau, ni le barreur.
const VOYAGE_MAX_HORIZONTAL_SPEED := 11.0

# --- Carnet de route (jalon 8) -----------------------------------------------------
# Tenu par le serveur seul (server/journal_keeper.gd), logique pure dans
# core/journal.gd, textes dans content/waystone/carnet.json (CarnetContent).
# Aucun pourcentage, aucune récompense : on note, on ne débloque rien.

## Contenu du carnet (noms, textes, indices, pistes), lu une fois.
const CARNET_CONTENT_PATH := "res://content/waystone/carnet.json"
## Version du format du carnet dans players/<clé>.json (« journal »). Un
## carnet d'une version plus récente garde son numéro.
const JOURNAL_VERSION := 1
## Le serveur relève la contrée sous chaque joueur à cet intervalle (s), au
## plus ; elle est notée quand elle reste la même pendant JOURNAL_REGION_DWELL (s).
const JOURNAL_SAMPLE_INTERVAL := 1.0
const JOURNAL_REGION_DWELL := 3.0
## Entrées au plus par catégorie du carnet (un fichier gonflé ne coûte rien
## de plus : le reste est ignoré à la lecture).
const JOURNAL_MAX_ENTRIES := 512
## Distance (blocs, à l'horizontale) des étapes « Un kilomètre » (à pied) et
## « Au long cours » (en radeau).
const JOURNAL_KM := 1000.0
## Contrée « Le large » : océan dont le fond est à au moins OPEN_SEA_DEPTH
## blocs sous le niveau de la mer (les eaux côtières ne comptent pas).
const OPEN_SEA_DEPTH := 24
## Étape « Sous la terre » : pieds à UNDERGROUND_DEPTH blocs sous le niveau de
## la mer, avec au moins UNDERGROUND_COVER blocs de terrain au-dessus de la
## tête (plonger en mer ne compte pas).
const UNDERGROUND_DEPTH := 16
const UNDERGROUND_COVER := 4
## Étape « Le bord du monde » : facteur de bord (WorldShape.edge_factor) à
## partir duquel la brume se referme.
const WORLD_EDGE_FACTOR := 0.15
## Étape « Une semaine sur l'île » : jours de voyage.
const JOURNAL_WEEK_DAYS := 7
## Contrées terrestres de l'étape « Le tour des contrées ».
const JOURNAL_LAND_REGIONS: Array[String] = ["waystone:forest", "waystone:plains", "waystone:marsh",
	"waystone:mountains", "waystone:beach"]
## Notifications « Carnet : Tronc ✎ » : celles qui arrivent à moins de cet
## écart (s) de la précédente la rejoignent (« Carnet : Tronc, Feuillage ✎ »).
const JOURNAL_NOTIFY_GROUP := 1.0
## Au plus ce nombre de noms par notification du carnet : au-delà, un nouveau
## message (une longue suite de fabrications ne fait pas une ligne sans fin).
const JOURNAL_NOTIFY_MAX_NAMES := 3
## Le carnet à l'écran (J) demande au serveur le carnet à jour
## (request_journal) : au plus une réponse par JOURNAL_REQUEST_INTERVAL (s) et
## par joueur ; le reste du temps, les entrées arrivent une à une.
const JOURNAL_REQUEST_INTERVAL := 1.0
## Le carnet occupe JOURNAL_HEIGHT_FRACTION de la hauteur de l'écran et au
## plus JOURNAL_MAX_WIDTH px de large (rubans des onglets en plus) ; texte
## courant de JOURNAL_BODY_FONT_SIZE px (16 au moins : lisible en 1280 × 720).
const JOURNAL_HEIGHT_FRACTION := 0.9
const JOURNAL_MAX_WIDTH := 1040.0
const JOURNAL_BODY_FONT_SIZE := 19
## Textes à touches (« {interact} : … ») gardés remplis par KeyLabels.fill :
## au-delà, la mémoire est vidée (les textes du jeu sont bien moins nombreux).
const KEY_LABELS_MAX_TEXTS := 256
## Pistes (une seule ligne, sous « Jour N · moment ») : la piste du soir passe
## devant les autres à partir de cette phase du jour (DayCycle.phase) et la
## nuit, jusqu'à l'aube (DAY_MOMENTS).
const PISTE_EVENING_PHASE := 0.66
## Piste faite : trait d'encre puis effacement, en tout PISTE_DONE_FADE s ;
## le trait prend PISTE_STROKE_PART de ce temps. La suivante apparaît en
## PISTE_FADE_IN s.
const PISTE_DONE_FADE := 1.5
const PISTE_STROKE_PART := 0.4
const PISTE_FADE_IN := 0.4
## Ligne de piste : opacité, épaisseur du trait.
const PISTE_ALPHA := 0.9
const PISTE_INK_WIDTH := 2.0

# --- Lumières des blocs (jalon 6) --------------------------------------------------
# Voxel Tools ne propage pas la lumière : chaque source posée (lanterne, feu de
# camp, totem : toujours posées par des joueurs, donc dans les modifications)
# reçoit une OmniLight3D, prise dans une réserve fixe.

## Les sources sont cherchées à cette distance (blocs, Tchebychev) du joueur.
const BLOCK_LIGHT_VIEW := 48
## Nombre maximal de lumières allumées (les sources les plus proches).
const MAX_BLOCK_LIGHTS := 12
## Intervalle (s) entre deux vérifications ; on ne cherche à nouveau que si
## le joueur a bougé de plus de LIGHT_REFRESH_DISTANCE blocs (ou si une
## source a été posée ou cassée).
const LIGHT_UPDATE_INTERVAL := 0.5
const LIGHT_REFRESH_DISTANCE := 4.0
## Part de l'énergie des lumières gardée en plein jour (0 : éteintes), et
## niveau de jour au-dessus duquel elles sont cachées.
const DAY_LIGHT_FACTOR := 0.0
const LIGHT_HIDE_DAYLIGHT := 0.95
## Lanternes portées : la sienne toujours, et celles des « carried_lights » joueurs les plus
## proches (QUALITY_PRESETS). Où elle éclaire, dans le repère du bassin du Passeur : devant
## lui, jamais au-delà de son corps (un mur la cacherait).
const CARRIED_LAMP_AT := Vector3(-0.1, 0.05, -0.24)

# --- Pierres de chemin (jalon 9) ---------------------------------------------------
# Blocs 22 à 26 (core/blocks.gd) : socle gravé, pierre de chemin endormie et
# rallumée, Pierre-Mère endormie et embrasée. Code froid / chaud : turquoise
# pour les pierres, or blanc pour la Mère, ambre pour les lumières des Passeurs.

## Lumière d'une pierre de chemin rallumée et de la Pierre-Mère embrasée.
const WAYSTONE_LIGHT_COLOR := Color("9fe8d8")
const MOTHER_LIGHT_COLOR := Color("ffe9a8")
## Lueur ronde visible de loin (réglage « beam » des blocs allumés, dessinée par
## le client, à la place du rayon vertical du jalon 9) : diamètre en blocs ; celle
## de la Mère est plus grande.
const BEAM_SIZE := 7.0
const MOTHER_BEAM_SIZE := 13.0
## Lueurs à l'écran (client/waystone_beams.gd, les deux styles) : franches la
## nuit (niveau de jour DayCycle.daylight à BEAM_NIGHT_DAYLIGHT ou moins),
## en fondu au crépuscule, cachées en plein jour (à partir de
## BEAM_HIDE_DAYLIGHT). Une lueur « always » (la Pierre-Mère embrasée) reste
## visible le jour, à BEAM_DAY_STRENGTH de sa force de nuit, et à toute
## distance. Les autres ne sont dessinées qu'à beam_distance blocs ou moins
## de la caméra (WS.QUALITY_PRESETS) et s'effacent sur les
## BEAM_DISTANCE_FADE derniers blocs.
const BEAM_NIGHT_DAYLIGHT := 0.3
const BEAM_HIDE_DAYLIGHT := 0.9
const BEAM_DAY_STRENGTH := 0.5
const BEAM_DISTANCE_FADE := 96.0
## Une lueur à plus de BEAM_PROXY_DISTANCE blocs de la
## caméra (portée far : 600, client/player.tscn) est dessinée rapprochée à
## cette distance, dans la même direction et réduite d'autant : même taille à
## l'écran (comme le soleil). Jamais au-delà de BEAM_PROXY_FAR_PART de la
## portée d'une caméra plus courte.
const BEAM_PROXY_DISTANCE := 500.0
const BEAM_PROXY_FAR_PART := 0.9
## De près, la lueur s'efface : rien à BEAM_NEAR.x blocs de son centre, entière à
## BEAM_NEAR.y (la pierre se voit, l'écran n'est pas teinté).
const BEAM_NEAR := Vector2(4.0, 22.0)
## Aspect d'une lueur (client/waystone_beam.gdshader) : intensité de sa couleur,
## cœur (part du diamètre, force), halo (exposant de sa décroissance), souffle
## (part de la force, vitesse), avancée vers la caméra (blocs : la pierre ne la
## coupe pas), taille apparente minimale (radians : une dizaine de pixels en 720
## lignes, comme une grosse étoile).
const BEAM_INTENSITY := 0.9
const BEAM_CORE := 0.3
const BEAM_CORE_STRENGTH := 0.45
const BEAM_HALO_FALLOFF := 2.2
const BEAM_SHIMMER := 0.08
const BEAM_SHIMMER_SPEED := 0.9
const BEAM_FORWARD := 1.2
const BEAM_MIN_ANGLE := 0.018
## Allumage (client seul, à une pierre rallumée reçue du serveur) : la
## spirale de l'habillage s'éclaire de bas en haut et la lumière du bloc
## monte en IGNITE_SPIRAL_SECONDS, puis la lueur s'ouvre en
## IGNITE_BEAM_SECONDS. Aucune règle n'en dépend.
const IGNITE_SPIRAL_SECONDS := 1.5
const IGNITE_BEAM_SECONDS := 2.0
## Habillage mid-poly des pierres (réglage « dress » des blocs,
## client/midpoly/surface_props.gd et prop_meshes.gd) : le menhir enveloppe
## la colonne en débordant d'au plus DRESS_OVERHANG bloc hors des cubes (les
## collisions et la visée restent les cubes) ; au plus ce nombre de
## triangles par habillage ; lueur de la spirale rallumée et du dessus, de
## jour et de nuit (part du dessus).
const DRESS_OVERHANG := 0.15
const DRESS_WAYSTONE_TRIANGLES_MAX := 160
const DRESS_MOTHER_TRIANGLES_MAX := 320
const DRESS_GLOW_DAY_ENERGY := 0.7
const DRESS_GLOW_NIGHT_ENERGY := 2.4
const DRESS_CAP_GLOW := 0.35
## Pierres tombées au pied d'un habillage (cailloux du style, réduits) : sur
## les côtés de plain-pied, échelle, part des côtés qui en ont une (pour
## mille) et distance à l'axe de la colonne (blocs). Tirages : sel
## DRESS_SALT ajouté à la seed des éléments décoratifs (quart de tour du
## menhir, pierres tombées).
const DRESS_SALT := 9173
const DRESS_DEBRIS_SCALE := 0.45
const DRESS_DEBRIS_PER_MILLE := 600
const DRESS_DEBRIS_DISTANCE := 0.86

# Emplacements (world/waystone_sites.gd, logique pure) : la seed propose, le
# serveur décide une fois (étape 3), la sauvegarde fait foi. Rien de tout cela
# ne change le relief : WORLDGEN_VERSION reste le même.

## Sel de WorldShape.derive_seed pour les pierres (1 à 6, 10, 11, 7001 et
## 7013 sont pris par le relief, les arbres, le charbon et les décors).
const WAYSTONE_SALT := 12
## Le monde est découpé en carrés de WAYSTONE_CELL blocs : une pierre au plus
## par carré (hors secours). La clé d'une pierre est celle de son carré.
const WAYSTONE_CELL := 256
## Dans un carré, on essaie une grille de pas WAYSTONE_SEARCH_STEP, à
## WAYSTONE_CELL_MARGIN blocs des bords.
const WAYSTONE_SEARCH_STEP := 8
const WAYSTONE_CELL_MARGIN := 24
## Sites gardés par contrée et par carré : le premier, puis ceux de repli
## (un monde existant où le premier est pris par une base ou une maison).
const WAYSTONE_SITES_KEPT := 8
## Le dessus naturel du sol sous le socle (y = surface_height - 1) est au
## moins en SEA_LEVEL + WAYSTONE_MIN_ABOVE_SEA : jamais au bord de l'eau.
const WAYSTONE_MIN_ABOVE_SEA := 2
## Pente : écart de hauteur maximal entre la colonne et les colonnes à
## WAYSTONE_SLOPE_PROBE blocs (4 directions) ; la montagne en permet plus.
const WAYSTONE_MAX_SLOPE := 1
const WAYSTONE_MAX_SLOPE_MOUNTAIN := 2
const WAYSTONE_SLOPE_PROBE := 2
## Aucune pierre à moins de cette distance (blocs) du point d'arrivée.
const WAYSTONE_SPAWN_CLEARANCE := 64
## Nombre de pierres visé, et minimum attendu par biome terrestre.
const WAYSTONE_TARGET := 30
const WAYSTONE_MIN_PER_BIOME := 4
## Garantie de proximité : chaque biome terrestre a au moins ce nombre de
## pierres à moins de BIOME_MAX_TRAVEL du point d'arrivée (plage : de côte).
const WAYSTONE_NEAR_MIN := 2
## Secours (biome sans ses pierres proches) : recherche en spirale autour de
## l'arrivée, de pas WAYSTONE_RESCUE_STEP, à plus de WAYSTONE_CELL / 2 de
## toute autre pierre.
const WAYSTONE_RESCUE_STEP := 16
## Clés des pierres (« waystone:stone.<cx>_<cz> », secours « ….s<n> ») et
## de la Pierre-Mère.
const WAYSTONE_KEY_PREFIX := "waystone:stone."
const WAYSTONE_RESCUE_SUFFIX := ".s"
const MOTHER_KEY := "waystone:mother"
## Pierre de chemin : colonne de 2 blocs (socle, puis le haut) posée sur le
## sol ; zone protégée de (2 × WAYSTONE_GUARD_HALF + 1)² colonnes, jusqu'à
## WAYSTONE_GUARD_ABOVE blocs au-dessus du haut.
const WAYSTONE_HEIGHT := 2
const WAYSTONE_GUARD_HALF := 1
const WAYSTONE_GUARD_ABOVE := 3
## Pierre-Mère : premier site d'un anneau (distance de Tchebychev au point
## d'arrivée) de MOTHER_RING_MIN à MOTHER_RING_MAX, puis jusqu'à
## MOTHER_FALLBACK_MAX. Socle 3 × 3 (MOTHER_SHAPE : décalages depuis le centre
## du socle, le cœur en dernier), zone protégée de 5 × 5. Elle et sa zone
## restent à BASE_SPAWN_CLEARANCE ou moins de l'arrivée (aucune base ne les
## touche) et à plus de 6 blocs (cibles du test réseau) : bornes testées.
const MOTHER_RING_MIN := 9
const MOTHER_RING_MAX := 12
const MOTHER_FALLBACK_MAX := 14
const MOTHER_GUARD_HALF := 2
## Pente du socle de la Mère : écart maximal avec le centre sur sa zone (5 × 5).
const MOTHER_MAX_SLOPE := 1
const MOTHER_SHAPE: Array[Vector3i] = [
	Vector3i(-1, 0, -1), Vector3i(0, 0, -1), Vector3i(1, 0, -1),
	Vector3i(-1, 0, 0), Vector3i(0, 0, 0), Vector3i(1, 0, 0),
	Vector3i(-1, 0, 1), Vector3i(0, 0, 1), Vector3i(1, 0, 1),
	Vector3i(0, 1, 0), Vector3i(0, 2, 0), Vector3i(0, 3, 0),
]
## Offrande : jamais moins de WAYSTONE_OFFERING_FLOOR, jamais plus de
## WAYSTONE_OFFERING_CEIL ; les ressources rares en demandent moins (clé
## texte du bloc → écart).
const WAYSTONE_OFFERING_FLOOR := 4
const WAYSTONE_OFFERING_CEIL := 8
const OFFERING_RARITY := {"waystone:glowmoss": -1, "waystone:coal_ore": -1}
## Mondes neufs : une pierre ne demande qu'une matière qu'on trouve à moins de
## OFFERING_REACH blocs d'elle (à plat, moins d'une minute de marche ;
## OfferingSources). Colonnes lues : une tous les OFFERING_SCAN_STEP blocs
## (multiple de ORE_CELL et de OFFERING_SCAN_FINE), puis une tous les
## OFFERING_SCAN_FINE là où la contrée donne la matière.
const OFFERING_REACH := 224
const OFFERING_SCAN_STEP := 16
const OFFERING_SCAN_FINE := 4
## Zone floue de la carte : cercle de WAYSTONE_HINT_RADIUS blocs dont le
## centre est décalé de la pierre d'une fraction du rayon entre
## WAYSTONE_HINT_OFFSET_MIN et WAYSTONE_HINT_OFFSET (jamais au milieu, toujours
## dedans).
const WAYSTONE_HINT_RADIUS := 64.0
const WAYSTONE_HINT_OFFSET := 0.6
const WAYSTONE_HINT_OFFSET_MIN := 0.2

# Filons (world/vein_sites.gd, logique pure) : autour de chaque pierre, des
# rochers rayés d'une veine dont les brins se rejoignent du côté de la source.
# Fonction de la seed, des positions SAUVEGARDÉES des pierres et du relief :
# jamais dans block_at, l'empreinte ni ChunkEdits. Valeurs réglées avec
# tools/vein_sites_check.gd (chercheur aveugle) : le relancer si on y touche.
# Ce que la contrée y change : VeinSites.STYLES.

## Sel de WorldShape.derive_seed (15 à 17 : réservés, docs/ordonnancement.md §3.2).
const VEIN_SALT := 18
## Caps possibles d'une veine (un tour) : les angles des filons sont en 64es de tour.
const VEIN_CAPS := 64
## Rameaux d'une pierre, tirés de la seed (deux au moins si l'un d'eux va vers
## l'arrivée ou la rive), à VEIN_CAPS / nombre les uns des autres, plus un écart
## d'au plus VEIN_BRANCH_JITTER. Un rameau qui n'a pas la place de ses rochers
## essaie d'autres caps (VEIN_BRANCH_TRIES), à VEIN_BRANCH_APART au moins des autres.
const VEIN_BRANCH_ODDS: Array[int] = [1, 2, 2, 3, 3]
const VEIN_BRANCH_JITTER := 5
const VEIN_BRANCH_TRIES: Array[int] = [0, 7, -7, 14, -14, 21, -21, 28]
const VEIN_BRANCH_APART := 9
## Rochers d'un rameau : de VEIN_ROCKS_MIN à VEIN_ROCKS_MAX.
const VEIN_ROCKS_MIN := 2
const VEIN_ROCKS_MAX := 4
## Écarts (blocs) d'un rocher au suivant, [le plus petit, ce qui s'y ajoute au
## plus] : de la pierre au premier, entre deux, et au bout du rameau. Le filon
## se trouve par ce bout : après le premier rocher, il faut chercher.
const VEIN_NEAR: Array[int] = [28, 8]
const VEIN_GAP: Array[int] = [34, 8]
const VEIN_FAR_GAP: Array[int] = [50, 8]
## La veine tourne à chaque rocher, d'un côté ou de l'autre (64es de tour, [le
## moins, ce qui s'y ajoute au plus]) ; franchement au bout du rameau. Elle ne
## s'écarte jamais de plus de VEIN_LEAN de son premier cap.
const VEIN_TURN: Array[int] = [1, 4]
const VEIN_FAR_TURN: Array[int] = [6, 4]
const VEIN_LEAN := 8
## La veine est une courbe qui passe par ses rochers : elle montre par où
## repartir, pas où se trouve le suivant. Écart au plus (64es de tour).
const VEIN_BOW := 6
## Rameau qui a un but (l'arrivée, la rive) : un rocher tous les VEIN_AIM_STEP
## blocs environ, à VEIN_SWAY blocs au plus de la ligne droite.
const VEIN_AIM_STEP := 46
const VEIN_SWAY := 15
## La pierre la plus proche de l'arrivée tend un rameau vers elle, jusqu'à
## VEIN_WELCOME_GAP blocs (hors de VEIN_SPAWN_CLEARANCE, même en diagonale) :
## ce dernier rocher se place, si possible, en vue directe de l'arrivée, d'un
## côté ou de l'autre de l'axe (VEIN_WELCOME_TURNS, en caps).
const VEIN_WELCOME_GAP := 34
const VEIN_WELCOME_TURNS: Array[int] = [0, 4, -4, 8, -8, 12, -12]
## Rameau de rive : vers la mer la plus proche, si la rive est entre
## VEIN_SHORE_MIN et VEIN_SHORE_MAX blocs de la pierre ; le dernier rocher est à
## VEIN_SHORE_BACK blocs de l'eau. La mer : VEIN_SHORE_WET points de suite, tous
## les VEIN_SHORE_STEP blocs, à plus de VEIN_SHORE_DEPTH blocs de fond.
const VEIN_SHORE_MIN := 60
const VEIN_SHORE_MAX := 144
const VEIN_SHORE_BACK := 3
const VEIN_SHORE_CAP_STEP := 4
const VEIN_SHORE_STEP := 4
const VEIN_SHORE_WET := 4
const VEIN_SHORE_DEPTH := 2
## Place d'un rocher : la meilleure case (haute, proche) d'un carré de
## VEIN_WINDOW blocs de demi-côté, tous les VEIN_WINDOW_STEP blocs. Un bloc de
## haut vaut « height » blocs de distance (VeinSites.STYLES).
const VEIN_WINDOW := 8
const VEIN_WINDOW_STEP := 2
## Assise : les colonnes à VEIN_SLOPE_PROBE blocs (8 directions) sont à
## VEIN_FLAT_SLOPE blocs de haut au plus et sans arbre ; à défaut à
## VEIN_MAX_SLOPE ; à défaut n'importe où (rocher « rude »). Rude aussi, un
## rocher dont le sol change de plus de VEIN_CLIMB blocs à VEIN_CLIMB_PROBE
## blocs : un filon ne commence pas par lui s'il a un autre bout.
const VEIN_FLAT_SLOPE := 1
const VEIN_MAX_SLOPE := 2
const VEIN_SLOPE_PROBE := 2
const VEIN_CLIMB := 8
const VEIN_CLIMB_PROBE := 10
## Jamais à moins de VEIN_SPAWN_CLEARANCE blocs de l'arrivée (carré), ni de
## VEIN_BORDER blocs du bord du monde ; et toujours plus près de sa pierre que
## d'une autre, avec une marge (VEIN_OWN_PERCENT, en pour cent).
const VEIN_SPAWN_CLEARANCE := 24
const VEIN_BORDER := 4
const VEIN_OWN_PERCENT := 115
## Un joueur lit (et note) un rocher à cette distance ou moins (blocs, en 3D).
const VEIN_READ_DISTANCE := 10.0
## Haut d'un rocher au-dessus du sol (blocs).
const VEIN_ROCK_HEIGHT := 1.2
## Ni herbe, ni fleur, ni caillou à moins de tant de blocs de sa roche : ils
## cacheraient la veine (affichage seulement).
const VEIN_CLEARING := 2.0
## Coups de pouce : après tant de secondes de recherche sans noter de nouveau
## rocher de ce filon, la carte se précise. D'abord le cercle passe du début du
## filon à la pierre ; puis il se resserre de moitié autour d'elle. On cherche une
## seule pierre à la fois : celle du dernier cercle où l'on est entré, où qu'on
## aille ensuite (qui s'égare loin du cercle est aidé aussi).
const VEIN_PATIENCE: Array[float] = [300.0, 180.0]
## Chercher, c'est marcher : le temps ne court que pour un joueur qui s'est
## éloigné de VEIN_SEARCH_STEP blocs (à plat) d'où il était, et encore
## VEIN_SEARCH_PAUSE secondes après (il regarde sa carte, il souffle). Qui reste
## sur place (il bâtit, il a posé sa souris) ne cherche pas.
const VEIN_SEARCH_STEP := 8.0
const VEIN_SEARCH_PAUSE := 20.0
## Part du rayon que garde le cercle resserré.
const VEIN_TIGHT := 0.5
## Distance d'affichage d'un rocher (blocs) : la même dans les trois qualités, ce
## qu'on peut lire ne dépend pas de la machine.
const VEIN_ROCK_VIEW := 160.0
## Une pierre se rallume : la lueur gagne ses rochers à VEIN_WAKE_SPEED blocs par
## seconde, et les fleurs de chacun s'ouvrent en VEIN_BLOOM_TIME secondes.
const VEIN_WAKE_SPEED := 12.0
const VEIN_BLOOM_TIME := 1.6
## Essai du filon (--essai-filon, client/veins/vein_trial.gd) : mondes joués l'un
## après l'autre, et distance entre le joueur déposé et le début d'un filon.
const VEIN_TRIAL_SEEDS: Array[int] = [3, 12, 11, 2025, 90210]
const VEIN_TRIAL_DISTANCE := 45.0

# Pose par le serveur (server/waystone_keeper.gd, état core/waystones.gd,
# fichier waystones.json) : il décide une fois, la sauvegarde fait foi.

## Version de l'algorithme de pose : une version plus récente ne repose rien
## dans un monde déjà servi (elle ne pourra qu'ajouter, jamais déplacer).
const WAYSTONE_LAYOUT_VERSION := 1
## Version du fichier waystones.json (jamais rabaissée à la relecture).
const WAYSTONES_FILE_VERSION := 1
## Monde existant : aucune modification (maison, trou) à WAYSTONE_CLEAR_RADIUS
## blocs ou moins de la pierre (du socle de la Mère), aucun joueur sauvegardé
## ni radeau à WAYSTONE_PLAYER_CLEARANCE blocs ou moins de sa zone protégée.
const WAYSTONE_CLEAR_RADIUS := 4
const WAYSTONE_PLAYER_CLEARANCE := 3
## Fragments du carnet (étape 4) : « waystone:fragment.01 » à
## FRAGMENT_COUNT, au k-ième rallumage du monde ; au-delà, la gravure de la
## contrée (WAYSTONE_ENGRAVING_PREFIX + clé de la contrée sans son espace de
## noms).
const FRAGMENT_COUNT := 15
const WAYSTONE_FRAGMENT_PREFIX := "waystone:fragment."
const WAYSTONE_ENGRAVING_PREFIX := "waystone:engraving."
## Rallumer (étape 4) : une pierre est « trouvée » par un joueur à
## WAYSTONE_FOUND_DISTANCE blocs ou moins (distance horizontale à sa
## colonne, relevée avec la contrée, au plus une fois par seconde) ; à son
## rallumage, les joueurs à WAYSTONE_WITNESS_DISTANCE ou moins en sont
## témoins (la pierre et son fragment entrent dans leur carnet).
const WAYSTONE_FOUND_DISTANCE := 20.0
const WAYSTONE_WITNESS_DISTANCE := 32.0

## Énigme du chemin de lueur (core/stone_riddles.gd) : la mousse compte « au
## pied » à RIDDLE_FOOT_REACH colonnes ou moins du socle (la zone protégée en
## prend une ; trois : à l'œil, on y est), jusqu'à RIDDLE_FOOT_BELOW blocs plus bas ; le chemin ne s'éloigne
## pas de plus de RIDDLE_REACH colonnes. La pierre choisie a son eau à une
## distance comprise entre RIDDLE_WATER_MIN et RIDDLE_WATER_MAX colonnes.
const RIDDLE_FOOT_REACH := 3
const RIDDLE_FOOT_BELOW := 2
const RIDDLE_REACH := 24
const RIDDLE_WATER_MIN := 6
const RIDDLE_WATER_MAX := 16
## Le compagnon (forêt) : la pierre choisie a un troupeau de daguets à
## RIDDLE_HERD_MAX blocs ou moins de son ancre, avec un chemin jusqu'à elle
## (cherché sur RIDDLE_PATH_NODES colonnes au plus) ; un daguet nourri peut
## s'éloigner de son troupeau jusqu'à elle, avec RIDDLE_DETOUR blocs de marge
## pour contourner. Il la réveille à RIDDLE_BEAST_NEAR blocs ou moins.
## RIDDLE_HERD_STRAIGHT : la règle d'avant la 0.16 (à tant de blocs, tout droit) ;
## une énigme donnée d'après elle le reste.
const RIDDLE_HERD_MAX := 64.0
const RIDDLE_HERD_STRAIGHT := 32.0
const RIDDLE_PATH_NODES := 6000
const RIDDLE_DETOUR := 12.0
const RIDDLE_BEAST_NEAR := 8.0
## Relire une gravure n'en dit plus que si l'on s'est éloigné de plus de tant de blocs, ou si
## la nuit est tombée, ou le jour levé, depuis.
const RIDDLE_AWAY := 24.0
## Carte de texte d'un fragment, de la relecture d'une pierre et de l'écoute
## de la Pierre-Mère (comme la carte de l'aube) : apparition, tenue,
## effacement (s) ; effacée plus tôt dès que le joueur s'éloigne de
## FRAGMENT_CARD_STEP blocs de l'endroit où il s'est arrêté pour la lire
## (« au premier pas »), mais pas avant FRAGMENT_CARD_MIN_READ secondes.
## Arrêté = resté à FRAGMENT_CARD_STILL_RADIUS blocs ou moins d'un point
## pendant FRAGMENT_CARD_STILL_TIME secondes : une carte reçue en marchant
## (fragment lu en passant à 20 blocs, témoin qui court) tient jusqu'au bout
## tant qu'il ne s'arrête pas.
const FRAGMENT_CARD_FADE_IN := 0.8
const FRAGMENT_CARD_HOLD := 7.0
const FRAGMENT_CARD_FADE_OUT := 1.2
const FRAGMENT_CARD_STEP := 1.0
const FRAGMENT_CARD_MIN_READ := 1.0
const FRAGMENT_CARD_STILL_RADIUS := 0.25
const FRAGMENT_CARD_STILL_TIME := 0.3
## Un message qui suit une carte de texte attend au moins ce temps (s).
const NOTE_AFTER_CARD_DELAY := 1.0
## Une pierre s'allume sous les yeux du joueur : les cartes de texte attendent tant de
## secondes, le temps que la lueur monte (IGNITE_SPIRAL_SECONDS) et qu'il la voie.
const CARD_AFTER_LIGHT := 2.5
const FRAGMENT_CARD_TITLE_SIZE := 28
const FRAGMENT_CARD_TEXT_SIZE := 20
const FRAGMENT_CARD_WIDTH := 620.0
## Haut de la carte de texte (fraction de la hauteur de l'écran).
const FRAGMENT_CARD_TOP := 0.2
## Annonce aux anciens (« Des pierres de chemin dorment… », étape 5) : une
## fois par session, ce temps (s) après l'arrivée du terrain.
const VETERAN_NOTICE_DELAY := 3.0
## L'aurore (client/aurora.gd, étape 7) : voiles vert-turquoise et or, très
## hauts au nord (-Z), la nuit de l'embrasement de la Pierre-Mère s'il a lieu
## de nuit, sinon la suivante (de la tombée de la nuit au lever). Affichage
## seulement. Dessinés autour de la caméra, comme un rayon rapproché, à
## AURORA_DISTANCE blocs (jamais au-delà de BEAM_PROXY_FAR_PART de sa portée) :
## AURORA_HEIGHT = élévation (radians) du bas et du haut des voiles,
## AURORA_SPAN = demi-largeur (radians) de part et d'autre du nord ;
## AURORA_CURTAINS voiles de AURORA_SEGMENTS pans, décalées de
## AURORA_CURTAIN_STEP (radians, en élévation et en azimut) l'une de l'autre.
const AURORA_HEIGHT := Vector2(0.22, 0.8)
const AURORA_SPAN := 1.2
const AURORA_DISTANCE := 450.0
const AURORA_CURTAINS := 3
const AURORA_SEGMENTS := 96
const AURORA_CURTAIN_STEP := 0.07
## Apparition au début de la nuit, effacement avant le lever (jours du monde :
## 0,02 jour, soit 24 s réelles).
const AURORA_FADE := 0.02
## Embrasée de nuit moins de AURORA_MIN_NIGHT jour avant le lever (0,1 jour,
## soit 2 min réelles) : l'aurore attend la nuit suivante (quelques secondes
## avant l'aube, elle passerait inaperçue, et la carte de l'aube la suivrait
## aussitôt).
const AURORA_MIN_NIGHT := 0.1
## Aspect (client/aurora.gdshader) : couleur du bas (vert-turquoise) et du
## haut (or), intensité, ondulation (vitesse, amplitude en radians), rais
## verticaux (nombre sur la largeur d'une voile, vitesse).
const AURORA_LOW_COLOR := Color("4ff0bf")
const AURORA_HIGH_COLOR := Color("ffcf66")
const AURORA_INTENSITY := 0.6
const AURORA_WAVE_SPEED := 0.35
const AURORA_WAVE_AMOUNT := 0.025
const AURORA_RAYS := 70.0
const AURORA_RAY_SPEED := 0.6
## « Revoir l'aurore » (carnet) : AURORA_REPLAY_SECONDS s chez soi, ciel
## assombri, quelle que soit l'heure (apparition et effacement en
## AURORA_REPLAY_FADE s). Aucune règle : l'heure des autres ne change pas.
const AURORA_REPLAY_SECONDS := 30.0
const AURORA_REPLAY_FADE := 3.0

# --- Objets qui ne sont pas des blocs (jalon 10) -------------------------------------
# Provisions, matières et outils : décrits en données
# (content/waystone/items.json, core/items.gd, lues une fois puis figées),
# désignés partout par leur clé texte (sauvegardes et réseau). Ils vont dans
# le sac ; ceux qui se tiennent en main, aussi dans la barre.

## Objets du jeu (lus une fois, puis figés).
const ITEMS_CONTENT_PATH := "res://content/waystone/items.json"
## Sortes d'objets : nourriture, matière de recette, outil. Une sorte
## inconnue est traitée comme ITEM_KIND_DEFAULT.
const ITEM_KIND_FOOD := "food"
const ITEM_KIND_MATERIAL := "material"
const ITEM_KIND_TOOL := "tool"
const ITEM_KIND_GEAR := "gear"
const ITEM_KINDS: Array[String] = [ITEM_KIND_FOOD, ITEM_KIND_MATERIAL, ITEM_KIND_TOOL, ITEM_KIND_GEAR]
## Celles qui se tiennent en main et vont dans la barre (Items.goes_in_bar).
const ITEM_KINDS_IN_HAND: Array[String] = [ITEM_KIND_FOOD, ITEM_KIND_TOOL, ITEM_KIND_GEAR]
const ITEM_KIND_DEFAULT := ITEM_KIND_MATERIAL
## Crans d'appétit d'une nourriture : de 1 à toute la jauge (BODY_APPETITE_MAX).
const ITEM_FOOD_MAX := 10
## Ce que fait le clic droit avec l'objet en main (« act » ; BlockInteraction.USES) : une
## provision se mange, sans avoir à le dire. Usage inconnu : il ne fait rien de plus.
const ITEM_ACT_EAT := "waystone:eat"
const ITEM_ACT_LOOK_FAR := "waystone:look_far"
const ITEM_ACTS: Array[String] = [ITEM_ACT_EAT, ITEM_ACT_LOOK_FAR]
## Effets d'outils connus : la colonne de blocs au-dessus de celui qu'on casse
## (hache), le bloc derrière (pioche), et leur nombre de blocs en plus. Un
## effet inconnu (pack) : l'outil ne fait rien de plus que la main.
const TOOL_EFFECT_COLUMN := "waystone:column"
const TOOL_EFFECT_BEHIND := "waystone:behind"
const TOOL_EFFECTS: Array[String] = [TOOL_EFFECT_COLUMN, TOOL_EFFECT_BEHIND]
const TOOL_EXTRA_MAX := 16
## Formes des icônes d'objets, dessinées par du code (client/item_icons.gd) ;
## une forme inconnue prend ITEM_ICON_DEFAULT, une bourse nouée.
const ITEM_ICON_DEFAULT := "waystone:pouch"
const ITEM_ICON_SHAPES: Array[String] = ["waystone:berries", "waystone:mushroom", "waystone:seeds", "waystone:egg",
	"waystone:baked_egg", "waystone:tart", "waystone:cake", "waystone:antler", "waystone:feather", "waystone:fleece",
	"waystone:shell", "waystone:axe", "waystone:pickaxe", "waystone:spyglass", "waystone:lantern",
	"waystone:boots", ITEM_ICON_DEFAULT]
## Places de ce que l'on porte sur soi (core/equipment.gd), dans l'ordre de « Sur moi » ; et
## ce que peut faire une pièce portée (« effect » d'items.json).
const EQUIP_BELT := "waystone:belt"
const EQUIP_FEET := "waystone:feet"
const EQUIP_SLOTS: Array[String] = [EQUIP_BELT, EQUIP_FEET]
const WEAR_EFFECT_STEP := "waystone:step"
const WEAR_EFFECTS: Array[String] = [WEAR_EFFECT_STEP]
## Triangles qu'une pièce portée ajoute au Passeur, au plus (comme un souvenir).
const EQUIP_TRIANGLES_MAX := 60
## Ce qu'un joueur porte se redit à tous, qui refont son dessin : tant de fois d'un coup, puis
## tant par seconde. Au-delà, rien n'est refusé : seul le dernier état part, un peu plus tard.
const EQUIP_TOLD_BURST := 6.0
const EQUIP_TOLD_RATE := 4.0
## Glanage (core/glean.gd) : objets glanés au plus par joueur et par jour de
## jeu. Atteint : plus rien jusqu'au lendemain, sans message (le glanage reste
## une surprise, jamais un compteur). GLEAN_SALT : sel de
## WorldShape.derive_seed du tirage (voir ANIMAL_SALT pour les sels pris).
const GLEAN_DAILY_MAX := 24
const GLEAN_SALT := 14
const GLEAN_PER_MILLE_MAX := 1000

# --- Bêtes (jalon 10) : données et emplacements ------------------------------------
# Espèces décrites en données (content/waystone/animals.json, core/animals.gd,
# lues une fois puis figées), comportement par paramètres (tempérament,
# allure, archétype de corps : clés texte), jamais par espèce. Troupeaux
# proposés par la seed (world/herd_sites.gd, logique pure) : rien n'est
# sauvegardé dans le monde, rien ne change le relief (WORLDGEN_VERSION reste
# le même), les bêtes ne sont jamais des voxels.

## Espèces du jeu (lues une fois, puis figées).
const ANIMALS_CONTENT_PATH := "res://content/waystone/animals.json"
## Sel de WorldShape.derive_seed des troupeaux (1 à 6, 10, 11, 12, 7001, 7013
## et 9173 sont pris par le relief, les arbres, le charbon, les pierres et les
## décors). GLEAN_SALT (14) est celui du glanage.
const ANIMAL_SALT := 13
## Le monde est découpé en cellules de ANIMAL_CELL × ANIMAL_CELL blocs : au
## plus un troupeau par cellule (« waystone:herd.<cx>_<cz> » ; une bête :
## « <clé du troupeau>/<rang> »).
const ANIMAL_CELL := 64
const ANIMAL_HERD_KEY_PREFIX := "waystone:herd."
const ANIMAL_BEAST_SEPARATOR := "/"
## Ancres candidates d'une cellule : au plus ANIMAL_SITE_TRIES points tirés de
## la seed, à ANIMAL_CELL_MARGIN blocs ou plus des bords de la cellule, à
## ANIMAL_EDGE_MARGIN blocs ou plus du bord du monde, et à plus de
## ANIMAL_SPAWN_CLEARANCE blocs (Tchebychev) du point d'arrivée (le troupeau
## d'accueil, lui, est plus près : ANIMAL_WELCOME_MIN).
const ANIMAL_SITE_TRIES := 4
const ANIMAL_CELL_MARGIN := 8
const ANIMAL_EDGE_MARGIN := 48
const ANIMAL_SPAWN_CLEARANCE := 40
## Garde du départ : aucune bête sur les colonnes à ANIMAL_SPAWN_KEEP_OUT
## blocs ou moins (Tchebychev) du point d'arrivée (la Pierre-Mère et sa zone,
## les actions du test réseau). Une place de réveil qui y tombe prend l'ancre.
const ANIMAL_SPAWN_KEEP_OUT := 16
## Ancre d'un troupeau terrestre : écart de hauteur d'au plus ANIMAL_MAX_SLOPE
## blocs avec les 8 colonnes voisines.
const ANIMAL_MAX_SLOPE := 2
## Eau : une bête qui patauge (« wade ») a au plus ANIMAL_WADE_MAX_DEPTH bloc
## d'eau aux pieds ; une bête qui nage (« swim ») au moins
## ANIMAL_SWIM_MIN_DEPTH blocs, et ses pieds sont ANIMAL_SWIM_DROP bloc sous
## la surface (y = SEA_LEVEL - ANIMAL_SWIM_DROP).
const ANIMAL_WADE_MAX_DEPTH := 1
const ANIMAL_SWIM_MIN_DEPTH := 3
const ANIMAL_SWIM_DROP := 1
## Une bête qui nage est dessinée, visée et touchée ANIMAL_SWIM_RISE fois sa
## hauteur au-dessus de ces pieds : son dos affleure et l'aileron dépasse
## (Animals.body_lift).
const ANIMAL_SWIM_RISE := 1.0
## Rien de plein sur ANIMAL_SWIM_HEADROOM blocs au-dessus de l'eau : elle y sort
## la tête et y bondit, et ne traverse donc ni ponton ni pont bas.
const ANIMAL_SWIM_HEADROOM := 2
## Troupeau d'accueil (visible dès l'arrivée, world/herd_sites.gd) : ancres
## sur des anneaux de ANIMAL_WELCOME_MIN à ANIMAL_WELCOME_MAX blocs
## (euclidien) du départ, de ANIMAL_WELCOME_RING_STEP en
## ANIMAL_WELCOME_RING_STEP blocs, tous les ANIMAL_WELCOME_ANGLE_STEP degrés,
## dans un ordre fixe (premier angle tiré de la seed), espèce curieuse ou
## placide d'abord ; laisse ramenée à ANIMAL_WELCOME_LEASH ; aucune ancre
## dans l'anneau : la plus proche jusqu'à ANIMAL_WELCOME_FALLBACK_MAX (repli).
## Ses bêtes restent à ANIMAL_WELCOME_SEEN blocs ou moins du départ : la plus
## petite distance d'affichage des bêtes (animal_distance, qualité basse) ne
## descend jamais en dessous (testé).
const ANIMAL_WELCOME_MIN := 28
const ANIMAL_WELCOME_MAX := 44
const ANIMAL_WELCOME_RING_STEP := 4
const ANIMAL_WELCOME_ANGLE_STEP := 15
const ANIMAL_WELCOME_LEASH := 10
const ANIMAL_WELCOME_FALLBACK_MAX := 96
const ANIMAL_WELCOME_SEEN := 56
## « Visible » veut dire « vue » : dans l'anneau, une ancre d'où l'œil du
## joueur, au point d'arrivée, voit une bête en ligne droite passe d'abord
## (HerdSites.beasts_in_view). La ligne va jusqu'à ANIMAL_SIGHT_BODY de la
## hauteur de la bête. Entre deux ancres en vue : une espèce curieuse ou placide,
## puis le lieu le plus dégagé, puis une espèce d'au moins ANIMAL_WELCOME_TALL
## bloc de haut (l'herbe ne la cache pas).
const ANIMAL_SIGHT_BODY := 0.8
const ANIMAL_WELCOME_TALL := 0.9
## Au réveil (serveur, étape 3), aucune ancre à ANIMAL_CLEAR_RADIUS blocs ou
## moins de ce qu'on a bâti ou creusé (une maison sans totem ; pas un arbre coupé).
const ANIMAL_CLEAR_RADIUS := 4
## Laisse d'un troupeau autour de son ancre (blocs) : réglage « radius » de
## l'espèce, de ANIMAL_RADIUS_MIN à ANIMAL_RADIUS_MAX, ANIMAL_RADIUS_DEFAULT
## s'il manque.
const ANIMAL_RADIUS_MIN := 4
const ANIMAL_RADIUS_MAX := 16
const ANIMAL_RADIUS_DEFAULT := 10
## Une place de réveil (HerdSites.scatter) est tirée au plus
## ANIMAL_SCATTER_TRIES fois dans le carré de la laisse, jusqu'à tomber dans
## son disque (sinon l'ancre) : entiers seulement, même place sur toutes les
## machines.
const ANIMAL_SCATTER_TRIES := 8

# Réglages d'une espèce (core/animals.gd) : bornes et valeurs par défaut. Une
# valeur absente, mal typée ou inconnue prend le défaut, avec un avertissement.

## Chances (pour mille) qu'une cellule de la contrée réclame un troupeau de
## l'espèce (« density ») : de 0 à ANIMAL_DENSITY_MAX.
const ANIMAL_DENSITY_MAX := 1000
## Nombre de bêtes d'un troupeau (« herd » : [min, max]) : de 1 à ANIMAL_HERD_MAX.
const ANIMAL_HERD_MAX := 6
## Vitesses (blocs/s) au pas et en fuite (« speed » : walk, run), bornées.
const ANIMAL_SPEED_MIN := 0.3
const ANIMAL_SPEED_MAX := 8.0
const ANIMAL_WALK_SPEED_DEFAULT := 1.2
const ANIMAL_RUN_SPEED_DEFAULT := 5.0
## Taille (« size » : largeur, hauteur, longueur, blocs) : boîte de visée et
## place ; une bête de plus de ANIMAL_TALL_HEIGHT bloc demande deux blocs
## d'air au-dessus du sol, sinon un seul.
const ANIMAL_SIZE_DEFAULT := Vector3(0.6, 0.8, 0.8)
const ANIMAL_SIZE_MIN := 0.1
const ANIMAL_SIZE_MAX := 3.0
const ANIMAL_TALL_HEIGHT := 1.0
## Présent (« gift » : objet, nombre, jours entre deux présents).
const ANIMAL_GIFT_COUNT_MAX := 4
const ANIMAL_GIFT_DAYS_MAX := 16
## Tempéraments (clés texte) et leurs distances (blocs), remplaçables par
## espèce (« senses ») : craintif (fige puis fuit un joueur pas calme à moins
## de « flee », tout joueur qui court à moins de « alarm »), curieux
## (s'approche d'un joueur calme à moins de « approach », s'arrête à « stop »),
## placide (s'écarte d'un pas à « bump »). Inconnu : ANIMAL_TEMPER_DEFAULT.
const ANIMAL_TEMPERS := {
	"waystone:shy": {"alarm": 4.0, "flee": 12.0},
	"waystone:curious": {"approach": 16.0, "stop": 2.5},
	"waystone:placid": {"bump": 1.5},
}
const ANIMAL_TEMPER_DEFAULT := "waystone:placid"
## Une distance de « senses » est bornée à ANIMAL_SENSE_MAX blocs.
const ANIMAL_SENSE_MAX := 32.0
## Heures d'activité (« active » : comportement et image seulement, jamais une
## règle de jeu), allures (« moves ») et archétypes de corps (« body ») ; le
## premier de chaque liste est le défaut (toujours, au pas, quadrupède).
const ANIMAL_ACTIVE := ["always", "day", "night"]
const ANIMAL_MOVES := ["walk", "hop", "wade", "swim"]
const ANIMAL_BODIES := ["waystone:quadruped", "waystone:walker_bird", "waystone:hopper", "waystone:crawler",
	"waystone:swimmer"]
## Éléments dessinés sur le corps (« look.features », petite liste codée ;
## inconnu : ignoré). « gift_feature » : l'élément montré seulement quand le
## présent est prêt pour soi.
const ANIMAL_FEATURES := ["waystone:antlers", "waystone:moss_tufts", "waystone:crest", "waystone:whiskers",
	"waystone:glow_spots", "waystone:throat_sac", "waystone:horns", "waystone:beard", "waystone:fleece_ruff",
	"waystone:claws", "waystone:eyestalks", "waystone:loose_shell", "waystone:cap", "waystone:forked_tail",
	"waystone:plume", "waystone:feather_feet", "waystone:dorsal_fin"]
## Couleurs par défaut (« look » : pelage, ventre, accent) : gris neutre.
const ANIMAL_COLOR_DEFAULT := Color("8c8a86")
## Proportions (« look.proportions », de 0 à ANIMAL_PROPORTION_MAX) : défauts.
const ANIMAL_PROPORTIONS_DEFAULT := {"legs": 0.5, "neck": 0.3, "head": 0.3, "tail": 0.1}
const ANIMAL_PROPORTION_MAX := 2.0
## Espèces inconnues (pack absent) : leurs définitions neutres sont gardées en
## mémoire, au plus ANIMAL_UNKNOWN_CACHE_MAX clés (au-delà, on recommence).
const ANIMAL_UNKNOWN_CACHE_MAX := 256

# --- Bêtes (jalon 10) : réveil et simulation ----------------------------------------
# Le serveur seul fait vivre les bêtes (server/animal_keeper.gd), sur une
# grille de colonnes (server/animal_ground.gd), sans physique ni recherche de
# chemin ; ses décisions (core/animal_brain.gd) sont pures et sans aléa. Banc :
# tools/animal_bench.gd (moyenne d'au plus 1 ms par image physique, 95e
# centile d'au plus 3 ms) ; s'il dépasse sur une machine, on baisse ici
# ANIMAL_AWAKE_MAX (96) et on passe ANIMAL_THINK_INTERVAL à 1,0.

## Un troupeau s'éveille quand un joueur est à ANIMAL_WAKE_RADIUS blocs ou
## moins de son ancre, et s'endort quand il n'y en a plus à
## ANIMAL_SLEEP_RADIUS ; liste revue toutes les ANIMAL_WAKE_INTERVAL secondes.
const ANIMAL_WAKE_RADIUS := 128.0
const ANIMAL_SLEEP_RADIUS := 160.0
const ANIMAL_WAKE_INTERVAL := 1.0
## Bêtes éveillées en tout, au plus (les troupeaux les plus proches d'un
## joueur d'abord).
const ANIMAL_AWAKE_MAX := 160
## Mouvement (fois par seconde et par bête) et temps entre deux décisions
## d'une bête (secondes).
const ANIMAL_STEP_RATE := 10.0
const ANIMAL_THINK_INTERVAL := 0.5
## Un pas mène à une colonne voisine au plus ANIMAL_MAX_STEP_UP bloc plus
## haut et ANIMAL_MAX_DROP blocs plus bas.
const ANIMAL_MAX_STEP_UP := 1
const ANIMAL_MAX_DROP := 2
## Une bête contourne un obstacle (un tronc, un pan de mur) par des pas de
## côté : chacun l'éloigne de son but d'au plus ANIMAL_SIDESTEP bloc, sans
## revenir d'où elle vient. Après ANIMAL_DETOUR_MAX pas de suite sans être plus
## près de son but que jamais (un but déplacé de ANIMAL_SAME_GOAL blocs au plus
## reste le même), elle est bloquée ; ANIMAL_BLOCKED_MAX décisions de suite,
## elle change de but.
const ANIMAL_SIDESTEP := 0.6
const ANIMAL_DETOUR_MAX := 6
const ANIMAL_SAME_GOAL := 2
const ANIMAL_BLOCKED_MAX := 3
## Sol des bêtes : le sol d'une colonne est cherché à ANIMAL_GROUND_PROBE
## blocs au plus de la surface d'origine ; au plus
## ANIMAL_GROUND_NEW_PER_FRAME colonnes nouvelles calculées par image
## physique ; au plus ANIMAL_GROUND_CACHE_MAX gardées (au-delà, les
## ANIMAL_GROUND_EVICT plus anciennes partent).
const ANIMAL_GROUND_PROBE := 8
const ANIMAL_GROUND_NEW_PER_FRAME := 48
const ANIMAL_GROUND_CACHE_MAX := 16384
const ANIMAL_GROUND_EVICT := 2048
## Une bête prise dans un bloc (posé sur elle), au-dessus d'un trou ou sous un
## radeau passe sur la colonne permise la plus proche, à
## ANIMAL_UNSTICK_RADIUS blocs au plus ; aucune : son troupeau se rendort. Aussi
## jusqu'où une curieuse cherche une place libre quand la sienne est prise par
## une autre bête.
const ANIMAL_UNSTICK_RADIUS := 3
## Un joueur est calme s'il va au plus à ANIMAL_CALM_SPEED blocs/s : entre la
## marche (PLAYER_WALK_SPEED) et la course (PLAYER_SPRINT_SPEED). Vitesse
## mesurée par le serveur sur ANIMAL_SPEED_WINDOW secondes (ServerPlayer.
## ground_speed), à bord d'un radeau par rapport à son pont : immobile, ou à la barre,
## on reste calme, si vite qu'il aille. La marge au-dessus de la marche couvre un
## rapport perdu quand la latence varie.
const ANIMAL_CALM_SPEED := 6.0
const ANIMAL_SPEED_WINDOW := 0.7
## Avant de fuir, une bête se fige ANIMAL_ALERT_SECONDS (alerte) ; elle fuit
## ANIMAL_FLEE_SECONDS, jusqu'à sa laisse × ANIMAL_FLEE_LEASH_FACTOR ; une
## craintive alarme celles de son troupeau à ANIMAL_ALARM_SPREAD blocs.
const ANIMAL_ALERT_SECONDS := 0.5
const ANIMAL_FLEE_SECONDS := 6.0
const ANIMAL_FLEE_LEASH_FACTOR := 1.6
const ANIMAL_ALARM_SPREAD := 8.0
## Une bête touchée sursaute (gardé au moins ANIMAL_EVENT_HOLD secondes) puis
## fuit ; son troupeau se méfie de ce joueur ANIMAL_WARY_SECONDS : une
## craintive le fuit même au pas, une autre garde ANIMAL_WARY_DISTANCE blocs.
const ANIMAL_EVENT_HOLD := 0.6
const ANIMAL_WARY_SECONDS := 60.0
const ANIMAL_WARY_DISTANCE := 6.0
## Touchée ANIMAL_HITS_TO_CHASE fois par le même joueur en ANIMAL_HIT_MEMORY
## secondes, elle est chassée par lui : elle l'évite dès ANIMAL_SHOO_DISTANCE
## blocs, quelle que soit sa vitesse, jusqu'au lendemain.
const ANIMAL_HITS_TO_CHASE := 3
const ANIMAL_HIT_MEMORY := 30.0
const ANIMAL_SHOO_DISTANCE := 24.0
## Approcher la main d'une bête (E) ou la frapper (clic gauche) : le serveur
## accorde ANIMAL_REACH_TOLERANCE bloc de plus que pour un bloc (elle a bougé
## entre l'appui et sa réception). Au plus une demande par ANIMAL_TEND_INTERVAL
## (approcher) ou ANIMAL_HIT_INTERVAL (frapper) secondes, chez le client comme
## chez le serveur, qui tolère ANIMAL_INTERVAL_TOLERANCE de moins (gigue du
## réseau).
const ANIMAL_REACH_TOLERANCE := 1.0
const ANIMAL_TEND_INTERVAL := 0.5
const ANIMAL_HIT_INTERVAL := 0.4
const ANIMAL_INTERVAL_TOLERANCE := 0.1
## « Elle n'a rien pour toi aujourd'hui » : dit au plus une fois par bête, par
## joueur et par ANIMAL_EMPTY_NOTE_SECONDS secondes.
const ANIMAL_EMPTY_NOTE_SECONDS := 60.0
## Présents reçus (fichier du joueur, AnimalGifts) : oubliés au-delà de
## ANIMAL_GIFT_MEMORY_DAYS jours. Jamais moins que ANIMAL_GIFT_DAYS_MAX : un
## présent reviendrait plus tôt (testé).
const ANIMAL_GIFT_MEMORY_DAYS := 16
## Nourrie (E, avec un de ses « likes »), une bête mange ANIMAL_EAT_SECONDS, puis
## suit ce joueur jusqu'à ANIMAL_FOLLOW_SECONDS après, arrêtée à
## ANIMAL_FOLLOW_GAP blocs de lui, sans s'éloigner de son ancre de plus que sa
## laisse × ANIMAL_FOLLOW_LEASH_FACTOR ; elle le lâche au-delà de
## ANIMAL_FOLLOW_MAX blocs. En mémoire seulement. Au bout de
## ANIMAL_FOLLOW_NOTED blocs derrière lui (plus que pour le rejoindre quand il
## l'a nourrie du bout du bras), l'étape « Un bout de chemin ensemble ».
const ANIMAL_EAT_SECONDS := 1.5
const ANIMAL_FOLLOW_SECONDS := 150.0
const ANIMAL_FOLLOW_GAP := 2.5
const ANIMAL_FOLLOW_LEASH_FACTOR := 2.0
const ANIMAL_FOLLOW_MAX := 28.0
const ANIMAL_FOLLOW_NOTED := 5.0
## Une bête nourrie cherche son chemin (AnimalPath) : au plus ANIMAL_PATH_NODES
## colonnes dépliées, dont ANIMAL_PATH_PER_FRAME par image physique pour toutes les
## bêtes ensemble (la suite aux images d'après) ; elle le refait quand son but s'est
## écarté de plus d'ANIMAL_PATH_STALE colonnes, et attend ANIMAL_PATH_REST secondes
## après une recherche sans issue. En rentrant, elle peut s'éloigner de
## ANIMAL_PATH_DETOUR blocs de plus de son ancre, pour contourner.
const ANIMAL_PATH_NODES := 900
const ANIMAL_PATH_PER_FRAME := 96
const ANIMAL_PATH_STALE := 2
const ANIMAL_PATH_REST := 1.0
const ANIMAL_PATH_DETOUR := 12.0

## Bêtes du carnet (serveur, relevé toutes les WS.JOURNAL_SAMPLE_INTERVAL
## secondes ; distances à l'horizontale, et autant au plus en hauteur ; jamais
## une bête de la surface pour qui a UNDERGROUND_COVER blocs de terrain
## au-dessus de la tête) : une espèce y entre quand une de ses bêtes éveillées
## est à ANIMAL_SEEN_DISTANCE blocs ou moins, même vue d'un radeau. Faits, une
## fois chacun : « close », approchée calmement (ANIMAL_CALM_SPEED) à
## ANIMAL_CLOSE_DISTANCE blocs sans qu'elle fuie ni se méfie ; « watched »,
## regardée ANIMAL_WATCH_SECONDS secondes de suite, calme, à
## ANIMAL_WATCH_DISTANCE blocs ou moins.
const ANIMAL_SEEN_DISTANCE := 12.0
const ANIMAL_CLOSE_DISTANCE := 3.0
const ANIMAL_WATCH_DISTANCE := 16.0
const ANIMAL_WATCH_SECONDS := 20.0
## Un troupeau ne regarde que les joueurs qui peuvent compter pour lui : à sa
## laisse de fuite (ou de suite, une fois une bête nourrie) + ANIMAL_SENSE_MAX + ANIMAL_NEAR_MARGIN blocs de son ancre
## (la marge : ce qu'un joueur parcourt entre deux relevés).
const ANIMAL_NEAR_MARGIN := 20.0
## Grille des bêtes éveillées (AnimalKeeper.beasts_near) : cellules de
## ANIMAL_GRID blocs.
const ANIMAL_GRID := 16

# --- Bêtes (jalon 10) : ce que chaque joueur en voit ---------------------------------
# Un seul message serveur → client, l'instantané (core/animal_snapshot.gd),
# construit pour chaque joueur : les bêtes autour de lui et ce qu'elles pensent
# de lui. Le client n'en déduit que de l'affichage (client/animals/).

## Instantanés envoyés par seconde à chaque joueur, sur leur propre canal
## ENet : un paquet « ordonné » arrivé en retard y est jeté, et les bêtes ne
## doivent faire jeter ni l'état des joueurs ni celui des radeaux.
const ANIMAL_SYNC_RATE := 5.0
const ANIMAL_CHANNEL := 1
## Bêtes envoyées à un joueur : celles à ANIMAL_SEND_RADIUS blocs ou moins de
## lui (à l'horizontale) ; au moins la plus grande animal_distance de
## QUALITY_PRESETS + PHOTO_MAX_DISTANCE (la caméra s'écarte du Passeur), et
## moins que ANIMAL_WAKE_RADIUS (testé).
const ANIMAL_SEND_RADIUS := 112.0
## Au plus ANIMAL_SNAPSHOT_MAX bêtes par paquet : ANIMAL_SNAPSHOT_HEADER_BYTES
## + 96 × ANIMAL_SNAPSHOT_ENTRY_BYTES = 1 156 octets, sous la MTU (environ
## 1 400). Au-delà, les ANIMAL_SNAPSHOT_NEAR plus proches partent toujours, les
## autres à tour de rôle : avec ANIMAL_AWAKE_MAX bêtes, chacune revient tous
## les trois paquets au plus, bien avant ANIMAL_STALE_SECONDS (testé).
const ANIMAL_SNAPSHOT_MAX := 96
const ANIMAL_SNAPSHOT_NEAR := 64
const ANIMAL_SNAPSHOT_HEADER_BYTES := 4
const ANIMAL_SNAPSHOT_ENTRY_BYTES := 12
## Positions en entiers non signés de 2 octets : 1 / ANIMAL_POS_SCALE bloc en x
## et z (WORLD_SIZE × 16 = 32 768), 1 / ANIMAL_Y_SCALE en y (WORLD_HEIGHT × 64).
const ANIMAL_POS_SCALE := 16
const ANIMAL_Y_SCALE := 64
## Espèces d'un monde, au plus : dans l'instantané, une espèce est son rang (un
## octet) dans la table de world_info["animals"]["species"].
const ANIMAL_SPECIES_MAX := 255
## Clé d'une bête dont le rang n'est pas dans cette table (jamais dans le
## registre) : la silhouette neutre des espèces inconnues.
const ANIMAL_UNKNOWN_KEY := "waystone:unknown_animal"
## Chez le client : une bête sans nouvelles depuis ANIMAL_STALE_SECONDS (cinq
## paquets) s'efface en ANIMAL_FADE_SECONDS (elle apparaît de même).
const ANIMAL_STALE_SECONDS := 1.0
const ANIMAL_FADE_SECONDS := 0.3
## Lissage vers la position reçue (plus grand = suit plus vite), comme les
## autres joueurs ; au-delà de ANIMAL_SNAP_DISTANCE blocs, la bête est replacée
## d'un coup. Ses pieds sont recollés au sol que voit le client, cherché à
## ANIMAL_FOOT_PROBE blocs au plus de la hauteur lissée et suivi plus vite
## (ANIMAL_FOOT_SMOOTHING). Une marche se monte ANIMAL_FOOT_AHEAD bloc avant son
## bord ; à toute vitesse, elle entre au plus de ANIMAL_FOOT_SINK bloc dedans.
const ANIMAL_SMOOTHING := 6.0
const ANIMAL_SNAP_DISTANCE := 8.0
const ANIMAL_FOOT_PROBE := 2
const ANIMAL_FOOT_SMOOTHING := 18.0
const ANIMAL_FOOT_AHEAD := 0.5
const ANIMAL_FOOT_SINK := 0.2
## Bête visée : elle s'éclaircit de cette part (blanc par-dessus, affichage
## seul ; l'aide du HUD la nomme).
const ANIMAL_AIM_LIGHTEN := 0.06
## Corps des bêtes (client/animals/animal_mesh.gd) : pièces rigides, comme le
## Passeur, dans les deux styles. Budgets d'une espèce, tous ses éléments
## compris, vérifiés par les tests :
## - de près : ANIMAL_TRIANGLES_MAX triangles en mid-poly, ANIMAL_BOX_PARTS_MAX
##   boîtes en style blocs, et ANIMAL_PARTS_MAX pièces animées ;
## - au loin (au-delà de animal_lod_distance) : une seule pièce figée,
##   ANIMAL_FAR_TRIANGLES_MAX triangles, un MultiMesh par espèce.
const ANIMAL_TRIANGLES_MAX := 600
const ANIMAL_FAR_TRIANGLES_MAX := 120
const ANIMAL_BOX_PARTS_MAX := 12
const ANIMAL_PARTS_MAX := 8
## Les bêtes au loin sont redessinées à leur place ANIMAL_FAR_UPDATE_RATE fois
## par seconde. Bien plus que les instantanés (ANIMAL_SYNC_RATE) : leur place
## est lissée entre deux, et à 16 blocs (qualité basse) on verrait une bête qui
## court avancer par bonds de plus d'un bloc.
const ANIMAL_FAR_UPDATE_RATE := 30.0
## Marge (blocs) autour des distances de détail et d'ombre : pas de va-et-vient
## au seuil.
const ANIMAL_LOD_HYSTERESIS := 1.5
## Animations (client/animals/animal_motion.gd), déduites du mouvement affiché :
## une bête marche au-dessus de ANIMAL_WALK_MIN_SPEED (blocs/s), s'arrête sous
## ANIMAL_WALK_STOP_SPEED ; vitesse lissée et fondu entre deux attitudes, par
## seconde.
const ANIMAL_WALK_MIN_SPEED := 0.3
const ANIMAL_WALK_STOP_SPEED := 0.15
const ANIMAL_SPEED_SMOOTHING := 6.0
const ANIMAL_STATE_BLEND := 9.0
## Lueur des bêtes à « glow » (matériau émissif, jamais une lumière) : énergie
## de nuit et de jour (« night_only » : nulle le jour).
const ANIMAL_GLOW_NIGHT_ENERGY := 1.1
const ANIMAL_GLOW_DAY_ENERGY := 0.5
## Couleur de la lueur plus vive que celle des données (part ajoutée à la
## saturation) : très claire à l'écran, elle tournerait au blanc.
const ANIMAL_GLOW_SATURATION := 0.3

# --- Le corps du Passeur (jalon 10, Voyage) ---------------------------------------
# Calculé par le serveur seul (core/body.gd, server/game_server.gd), à partir
# des positions envoyées par report_position. En Balade : rien du tout.
# Une chute fait mal mais ne tue jamais : à 0, on s'évanouit et on se
# réveille chez soi, le sac au complet.

## Forces : crans entiers, de 0 à BODY_HEALTH_MAX. Appétit : réel, de 0 à
## BODY_APPETITE_MAX, compté en crans (Body.appetite_pips : un cran entamé
## compte encore).
const BODY_HEALTH_MAX := 10
const BODY_APPETITE_MAX := 10.0
## Chutes : rien jusqu'à BODY_FALL_SAFE blocs, puis un cran perdu par
## BODY_FALL_BLOCKS_PER_POINT blocs de plus, arrondi vers le bas (8 blocs :
## rien ; 12 : 2 crans ; 30 : 8 ; 36 depuis plein : évanouissement).
const BODY_FALL_SAFE := 6.0
const BODY_FALL_BLOCKS_PER_POINT := 3.0
## Marge (blocs) ajoutée à une chute mesurée : le Passeur posé sur un bloc
## flotte d'un poil au-dessus (marge des collisions) ; une chute de 12 blocs
## mesurée 11,999 compte pour 12.
const BODY_FALL_TOLERANCE := 0.05
## Appui au sol : un des cinq points du pied (centre et quatre coins à
## BODY_FOOT_SPREAD × PLAYER_RADIUS) à au plus BODY_GROUND_EPSILON bloc
## au-dessus de la face du haut d'un bloc plein.
const BODY_GROUND_EPSILON := 0.2
const BODY_FOOT_SPREAD := 0.9
## Posé sur une arête, la capsule arrondie du client descend sous la face du
## haut du bloc qui la porte (jusqu'à ~0,1 bloc avant de glisser) : l'appui se
## cherche à partir de BODY_EDGE_SINK bloc au-dessus des pieds (sinon ce bloc
## serait sauté et la chute comptée jusqu'au bloc d'en dessous).
const BODY_EDGE_SINK := 0.15
## Appui proche : à au plus BODY_NEAR_GROUND bloc au-dessus d'un bloc plein, en
## descendant à au plus BODY_NEAR_GROUND_SPEED blocs/s (une chute qui blesse
## arrive toujours plus vite : cette règle ne raccourcit que des chutes sans
## effet).
const BODY_NEAR_GROUND := 1.5
const BODY_NEAR_GROUND_SPEED := 16.0
## Un corps tombe encore tant qu'il descend d'au moins cette part de ce que
## ferait une chute libre partie du plus haut vu ; en dessous, quelque chose l'a
## arrêté. Le long d'un flanc de WS.RELIEF_FLOOR_ANGLE degrés ou plus, il garde
## plus de 0,8 de la vitesse d'une chute libre ; reparti d'un arrêt, bien moins
## de la moitié (Body.keeps_falling).
const BODY_FALLING_PART := 0.5
## Hauteur (blocs) d'une chute à partir de laquelle un arrêt se reconnaît ainsi.
const BODY_STOP_FALL := 1.0
## Sans vol libre, on ne monte qu'en prenant appui : un échantillon en l'air
## plus haut que le précédent de plus de BODY_RISE_EPSILON prouve un appui au
## point le plus bas vu depuis le sommet. Une montée de plus de
## BODY_RESET_RISE blocs entre deux échantillons est un repositionnement
## (sauvetage sous le monde, position bridée qui rattrape) : aucun dégât.
const BODY_RISE_EPSILON := 0.05
const BODY_RESET_RISE := 4.0
## Amorti cherché sous le point le plus bas d'une chute vue à la remontée :
## jusqu'à BODY_CUSHION_PROBE blocs plus bas.
const BODY_CUSHION_PROBE := 3
## Régénération : +1 cran de forces toutes les BODY_REGEN_SECONDS secondes.
const BODY_REGEN_SECONDS := 30.0
## Au coin du feu : à BODY_REST_REACH blocs ou moins d'un feu de camp ou d'un
## totem dont on est membre, les forces reviennent BODY_REST_REGEN_FACTOR fois
## plus vite. Le voisinage n'est relu que toutes les BODY_REST_CHECK_SECONDS
## secondes.
const BODY_REST_REACH := 4
const BODY_REST_REGEN_FACTOR := 3.0
const BODY_REST_CHECK_SECONDS := 1.0
## Appétit doux : −1 cran toutes les BODY_APPETITE_SECONDS secondes (joueur
## connecté), soit ~50 minutes d'un ventre plein à un ventre vide. Il ne blesse
## JAMAIS : bas (BODY_LOW_APPETITE crans ou moins), un mot le dit ; vide, les
## forces ne reviennent plus et l'on ne court plus (le client coupe la course,
## le serveur bride la vitesse horizontale à BODY_HUNGRY_MAX_SPEED blocs/s :
## entre la marche et la course). BODY_HUNGRY_NO_SPRINT faux : repli où un
## ventre vide n'empêche que les forces de revenir.
const BODY_APPETITE_SECONDS := 300.0
const BODY_LOW_APPETITE := 2
const BODY_HUNGRY_NO_SPRINT := true
const BODY_HUNGRY_MAX_SPEED := 5.5
## Marge (crans) sous laquelle un cran entamé est fini : les pas de temps
## s'additionnent à un poil près.
const BODY_APPETITE_EPSILON := 0.001
## Le serveur n'accepte qu'une bouchée par BODY_EAT_INTERVAL secondes.
const BODY_EAT_INTERVAL := 0.8
## Forces au réveil d'un évanouissement (et d'un corps relu à 0 ou illisible).
const BODY_FAINT_HEALTH := 6
## Évanouissement, chez le joueur : écran noir avec la carte de texte pendant
## BODY_FAINT_SCREEN_SECONDS, puis retour de l'image en BODY_FAINT_FADE_SECONDS.
const BODY_FAINT_SCREEN_SECONDS := 2.5
const BODY_FAINT_FADE_SECONDS := 1.0
## Jauges : effacées BODY_GAUGES_HIDE_SECONDS après que tout est plein ; une
## blessure les fait pulser, avec un léger voile sombre sur les bords
## (BODY_HURT_SECONDS, opacité au plus BODY_HURT_VEIL_ALPHA), sans flash.
const BODY_GAUGES_HIDE_SECONDS := 5.0
const BODY_GAUGES_FADE_SECONDS := 0.6
const BODY_HURT_SECONDS := 0.4
const BODY_HURT_VEIL_ALPHA := 0.28
## Après un repositionnement par le serveur (entrée, H, évanouissement,
## dégagement), les rapports encore en route depuis l'ancienne place sont
## ignorés jusqu'au premier à BODY_TELEPORT_ACK_DISTANCE blocs ou moins du
## point fixé, et pendant BODY_TELEPORT_GRACE secondes au plus.
const BODY_TELEPORT_ACK_DISTANCE := 2.0
const BODY_TELEPORT_GRACE := 2.0
## Repère de la carte « Là où tu as perdu connaissance » : effacé quand on y
## revient (à FAINT_MARK_CLEAR_DISTANCE blocs ou moins, à l'horizontale).
const FAINT_MARK_CLEAR_DISTANCE := 8.0
## Jauges à l'écran : taille d'un cran (px), écart entre deux crans et entre
## les deux jauges, hauteur au-dessus de la barre de blocs.
const BODY_GAUGE_PIP_SIZE := 14.0
const BODY_GAUGE_PIP_GAP := 4.0
const BODY_GAUGE_ROW_GAP := 6.0
const BODY_GAUGE_ABOVE_HOTBAR := 10.0

# --- Carte (jalon 5) -------------------------------------------------------------

## Blocs par pixel de la carte (le monde fait WORLD_SIZE / MAP_SCALE pixels de côté).
const MAP_SCALE := 4
## Taille d'affichage de la carte (fraction de la hauteur de l'écran).
const MAP_SCREEN_FRACTION := 0.9
## Ombrage du relief sur la carte (par bloc de différence avec le voisin).
const MAP_RELIEF_SHADING := 0.06
## Part de la couleur du biome mêlée à celle du sol, et assombrissement des forêts.
const MAP_BIOME_TINT := 0.45
const MAP_FOREST_DARKEN := 0.15
## Pierres de chemin sur la carte (jalon 9) : demi-hauteur des losanges et
## rayon de l'étoile de la Mère (px), épaisseur de leur trait ; le nom d'une
## pierre s'affiche quand la souris passe à MAP_HOVER_DISTANCE px ou moins.
const MAP_STONE_RADIUS := 8.0
const MAP_MOTHER_RADIUS := 11.0
const MAP_STONE_LINE := 1.6
## Trait d'un rocher de filon noté : demi-longueur (px).
const MAP_VEIN_RADIUS := 7.0
const MAP_HOVER_DISTANCE := 12.0
## Radeaux : demi-longueur de la coque (px) ; celui d'un autre ne se montre qu'à
## MAP_RAFT_DISTANCE blocs ou moins, là où l'œil le voit déjà.
const MAP_RAFT_RADIUS := 13.0
const MAP_RAFT_DISTANCE := 160.0

# --- Sauvegarde automatique ------------------------------------------------------

## Intervalle (s) entre deux sauvegardes automatiques côté serveur.
const AUTOSAVE_INTERVAL := 30.0

# --- Réseau ------------------------------------------------------------------

const DEFAULT_PORT := 24680
const DEFAULT_ADDRESS := "127.0.0.1"
## Délai max (s) de connexion à un hôte avant d'abandonner.
const CONNECT_TIMEOUT := 8.0
const MAX_PLAYERS := 8
## Identifiant réseau du serveur (convention Godot).
const SERVER_PEER_ID := 1
## Fréquence (Hz) à laquelle le serveur envoie la position des joueurs à tous.
const PLAYER_SYNC_RATE := 10.0
## Lissage de l'affichage des autres joueurs (plus grand = suit plus vite).
const REMOTE_PLAYER_SMOOTHING := 12.0
## Au-delà de cet écart (blocs), un autre joueur est replacé d'un coup.
const REMOTE_PLAYER_SNAP_DISTANCE := 8.0
## Pseudo au-dessus des autres joueurs.
const REMOTE_LABEL_OFFSET := 0.35
const REMOTE_LABEL_FONT_SIZE := 32
const REMOTE_LABEL_PIXEL_SIZE := 0.0012
## Délai avant de couper un client refusé (le temps que le message arrive), s.
const REFUSED_DISCONNECT_DELAY := 0.5
## Délai max (s) pour entrer dans la partie après la connexion.
const JOIN_TIMEOUT := 15.0
## L'hôte coupé du réseau rouvre sa partie après ce délai (s), doublé à chaque échec : assez
## court pour que l'ami qui frappe (ENet redemande à 0,5 s, 1,5 s…) trouve la porte ouverte.
const HOST_REOPEN_DELAY := 0.2
## Durée d'affichage des messages « X a rejoint la partie » (s).
const NOTIFICATION_DURATION := 5.0
const NOTIFICATION_WIDTH := 390.0
## Marge de l'interface par rapport aux bords de l'écran (px).
const HUD_MARGIN := 16.0
## Hauteur de l'aide contextuelle au-dessus du bas de l'écran (px).
const HINT_BOTTOM_OFFSET := 180.0
## Sous l'eau, l'image est multipliée par cette teinte (UnderwaterTint).
const UNDERWATER_TINT := Color(0.42, 0.78, 0.88)
## En troisième personne (barre comprise), l'aide passe en haut de l'écran,
## à cette fraction de sa hauteur (le Passeur est sous le centre de l'image).
const HINT_THIRD_PERSON_TOP := 0.12
## Aide sous le viseur (prendre, poser), le temps d'apprendre : un geste cesse
## d'y être montré après LESSON_SUCCESSES appuis réussis (comptés dans le
## profil local, GestureLessons), à la place de l'aide contextuelle. Elle apparaît et s'efface en AIM_HELP_FADE s ; ce qu'elle
## répond à un clic sans effet y reste AIM_MESSAGE_SECONDS s.
const LESSON_SUCCESSES := 3
const AIM_HELP_FADE := 0.15
const AIM_MESSAGE_SECONDS := 3.0
## Au-delà de ce délai (s), une prise ou une pose demandée au serveur n'attend
## plus sa confirmation (l'inventaire reçu ; BlockInteraction).
const BLOCK_CONFIRM_SECONDS := 3.0
## Nom du bloc choisi, affiché juste au-dessus de la barre (px depuis le bas)
## pendant HOTBAR_LABEL_TIME secondes après un changement de case.
const HOTBAR_LABEL_BOTTOM_OFFSET := 120.0
const HOTBAR_LABEL_TIME := 1.5
## Le sac (Tab) reste au-dessus du nom du bloc et de la barre (px depuis le bas).
const BAG_BOTTOM_OFFSET := HOTBAR_LABEL_BOTTOM_OFFSET
## Là où le Passeur a ses jauges (Voyage), le sac s'arrête un peu au-dessus (px).
const BAG_ABOVE_GAUGES := 12.0
## Annonce du biome : relevé sous le joueur (s), et durée pendant laquelle il
## doit rester le même avant d'être annoncé (s).
const BIOME_CHECK_INTERVAL := 0.5
const BIOME_ANNOUNCE_DELAY := 3.0
## Énergie d'émission des blocs lumineux (mousse luisante, lanterne…) : assez
## pour les voir la nuit, pas assez pour les blanchir en plein jour.
const EMISSIVE_ENERGY := 0.3

# --- Style mid-poly (jalon 7, approche C « détails et végétation ») -------------
# Purement visuel, côté client : les blocs, les collisions, la visée, le
# serveur et la génération ne changent pas. Désactiver MIDPOLY_STYLE (ou
# lancer avec -- --style=blocs) rend l'ancien style (couleurs unies à grain).
# Le style et la qualité choisis au lancement : client/visual_settings.gd.

## Style mid-poly par défaut (shaders du terrain et de l'eau, éléments
## décoratifs, arêtes adoucies, lumière) ; --style=blocs ou --style=midpoly
## au lancement le remplace.
const MIDPOLY_STYLE := true
## Éléments décoratifs (herbes, fougères, roseaux, cailloux, feuillage arrondi).
const MIDPOLY_PROPS := true
## Arêtes du relief soulignées à l'écran (passe plein écran, Forward+ seulement).
const MIDPOLY_EDGES := true
## Arguments de lancement (après --) : style et qualité.
const STYLE_ARG := "--style="
## Allure choisie au lancement : client/allure/<nom>/allure.gd, ou l'allure de
## base (client/allure/allure.gd) ; sans l'argument, ALLURE_DEFAULT.
const ALLURE_ARG := "--allure="
const ALLURE_BASE := "base"
const ALLURE_PEINT := "peint"
const ALLURE_PATH := "res://client/allure/%s/allure.gd"
## Allure d'une partie lancée sans --allure= (un dossier de client/allure/, ou
## ALLURE_BASE).
const ALLURE_DEFAULT := ALLURE_PEINT
const STYLE_BLOCKS := "blocs"
const STYLE_MIDPOLY := "midpoly"
const QUALITY_ARG := "--qualite="

## Relief sans cubes (client/relief/, sol montré : world/shown_ground.gd) : le
## sol naturel est montré et touché par sa surface adoucie, les arbres et les
## ouvrages d'un seul tenant. Affichage par défaut du style mid-poly ;
## --relief=0 rend les cubes (repli et comparaison), que prennent aussi le style
## blocs et le moteur Compatibility. Il ne change AUCUNE règle : blocs, visée du
## serveur, zones, bêtes et sauvegardes restent sur la grille.
const RELIEF_STYLE := true
const RELIEF_OFF_ARG := "--relief=0"
const RELIEF_ON_ARG := "--relief=1"
## Le sol montré passe à mi-hauteur du dernier bloc : en terrain plat, à un
## demi-bloc au plus de la face de la grille.
const RELIEF_HALF_STEP := 0.5
## Écart au plus (blocs) entre une face de la grille et le même endroit du sol
## montré, au bord d'une falaise. Deux mondes entiers balayés, colonne par colonne
## (tools/ecart.gd -- --mondes=1,123456789) : de −4,6 à +4,9, le reste est de la
## marge. À balayer de nouveau si l'on touche au sol montré.
const SHOWN_GAP := 6.0
## Tolérance (blocs) d'un contact avec le sol montré.
const SHOWN_TOUCH := 0.05
## Fenêtres du sol montré gardées par World pour les demandes d'un point (pieds,
## chutes) : colonnes de côté, et nombre avant de tout oublier.
const SHOWN_WINDOW := 4
const SHOWN_WINDOWS_MAX := 512
## Marche du Passeur sur ce relief : pente la plus raide qu'on monte et où l'on
## tient (degrés), et marche descendue sans décoller (blocs).
const RELIEF_FLOOR_ANGLE := 58.0
const RELIEF_FLOOR_SNAP := 0.45
## Pousser contre une pente trop raide : dit au bout de STEEP_SECONDS sans avoir
## gagné STEEP_GAIN blocs vers elle (en marchant, il en ferait quatre fois plus ;
## de biais, on en grignote toujours un peu), dont STEEP_TOUCH_PART contre elle (un saut en
## décolle), puis plus rien pendant STEEP_QUIET_SECONDS. En deçà de
## STEEP_NORMAL_MIN (part verticale de la normale), c'est un mur.
const STEEP_SECONDS := 3.0
const STEEP_GAIN := 3.0
const STEEP_TOUCH_PART := 0.3
const STEEP_QUIET_SECONDS := 60.0
const STEEP_NORMAL_MIN := 0.08
## Sans appui, les pieds enfoncés de plus que cela sous le sol montré (blocs)
## sont remis dessus : on ne tombe jamais à travers le sol.
const RELIEF_SUNK := 0.3
## La visée touche le sol montré à WS.PLAYER_REACH blocs de l'œil au plus ; le
## bloc de la grille qu'il montre peut être un peu plus loin : cette marge-là,
## prise sur la tolérance du serveur (REACH_TOLERANCE).
const RELIEF_REACH_MARGIN := 1.0
## Carrés de relief (ReliefMesh.SIZE colonnes) autour du joueur dont le sol se
## touche.
const RELIEF_COLLISION_RADIUS := 2

## Réglages de qualité (jalon 7), pour les GPU modestes (Mac : Metal par
## MoltenVK). Rien ne change hors de l'affichage. Du moins coûteux au plus
## coûteux ; chaque valeur d'un réglage coûte au moins autant que celle du
## réglage précédent (vérifié par les tests).
const QUALITY_LOW := "basse"
const QUALITY_MEDIUM := "moyenne"
const QUALITY_HIGH := "haute"
const QUALITY_LEVELS: Array[String] = [QUALITY_LOW, QUALITY_MEDIUM, QUALITY_HIGH]
const QUALITY_DEFAULT := QUALITY_MEDIUM
## Contenu de chaque réglage :
## - props_radius : éléments décoratifs gardés à moins de ce nombre de carrés
##   (de PROPS_CHUNK colonnes, Tchebychev) du joueur ;
## - props_density : part (pour mille) des éléments au sol gardés (herbes,
##   fleurs, fougères, roseaux, cailloux ; jamais les arbres habillés) ;
## - props_small_visibility, props_medium_visibility, props_tree_visibility :
##   distances (blocs) où ils ne sont plus dessinés : petits (herbes, fleurs,
##   champignons, cailloux de plage), moyens (fougères, roseaux, rochers),
##   arbres habillés (boules de feuillage, troncs) ;
## - leaf_hide_distance : les blocs de feuilles s'effacent à moins de cette
##   distance (blocs) du joueur, les boules de feuillage les remplacent (au
##   delà, cubes et boules se mêlent jusqu'à props_tree_visibility : assez
##   loin pour que la brume l'adoucisse, même en basse) ;
## - leaf_lod_distance : au-delà (blocs, jusqu'au carré entier), les boules
##   passent à leur version simple (20 faces au lieu de 80), d'un coup ;
## - props_shadow_chunks : à moins de ce nombre de carrés du joueur, les
##   éléments projettent leur ombre en détail ; au-delà, les boules de
##   feuillage projettent celle de leur version simple, les roseaux et les
##   troncs à pans aucune (voir SurfaceProps.update_shadows) ;
## - avatar_lod_distance : au-delà (blocs), les autres joueurs passent à la
##   version simplifiée du Passeur (PasseurMesh, moins de triangles) ;
## - avatar_shadow_distance : seuls les personnages plus proches (blocs)
##   projettent leur ombre (le sien est toujours à distance nulle) ;
## - edge_samples : points lus autour de chaque pixel par la passe des arêtes
##   (0 : pas de passe, 4 : en croix, 8 : en étoile) ;
## - ssao_quality : occlusion ambiante d'écran (-1 : aucune, sinon
##   RenderingServer.EnvironmentSSAOQuality) ;
## - glow : lueur des zones très claires ; halo : halo des blocs qui éclairent ;
##   glow_smooth : lueur agrandie avec douceur (12 lectures par point au lieu de
##   3, à peine de différence : ses étages sont déjà flous) ;
## - sun_shadow_distance : portée des ombres du soleil (blocs) ;
## - shadow_atlas : côté (pixels) de la carte des ombres du soleil ;
## - soft_shadow_quality : douceur des ombres (RenderingServer.ShadowQuality) ;
## - beam_distance : les rayons des pierres de chemin rallumées (jalon 9) ne
##   sont dessinés qu'à cette distance (blocs) ou moins ; celui de la
##   Pierre-Mère embrasée ignore ce plafond. Haute : l'île entière ;
## - animal_distance : les bêtes (jalon 10) sont dessinées à cette distance
##   (blocs) de la caméra ou moins ; toujours plus loin que le troupeau
##   d'accueil (ANIMAL_WELCOME_MAX + ANIMAL_WELCOME_LEASH) ;
## - animal_lod_distance : au-delà (blocs, de la caméra), une bête passe à sa
##   version simple, d'une seule pièce figée ;
## - great_distance, great_lod_distance : jusqu'où une grande créature se dessine, et
##   au-delà de quoi (sauf pendant son réveil) elle passe à sa version simple ;
## - animal_shadow_distance : seules les bêtes plus proches (blocs) projettent
##   leur ombre (0 : aucune) ; jamais plus loin que animal_lod_distance ;
## - animal_near_max : au plus ce nombre de bêtes animées en détail à la fois,
##   les plus proches de la caméra ; les autres prennent la version simple ;
## - relief_jobs : carrés du relief sans cubes calculés à la fois (threads) ;
## - relief_per_frame : carrés calculés mis en place par image, au plus (le
##   relief a la même portée dans les trois réglages : au-delà il n'y a que la
##   mer, on verrait un trou) ;
## - tree_lod_distance : au-delà (blocs), un arbre entier prend sa version
##   lointaine, à moins de triangles ;
## - sound_voices : sons placés dans le pays entendus à la fois.
const QUALITY_KEYS: Array[String] = ["props_radius", "props_density", "props_small_visibility",
	"props_medium_visibility", "props_tree_visibility", "leaf_hide_distance", "leaf_lod_distance",
	"props_shadow_chunks", "edge_samples", "ssao_quality", "glow", "glow_smooth", "halo", "sun_shadow_distance",
	"shadow_atlas", "soft_shadow_quality", "avatar_lod_distance", "avatar_shadow_distance", "beam_distance",
	"animal_distance", "animal_lod_distance", "animal_shadow_distance", "animal_near_max",
	"relief_jobs", "relief_per_frame", "tree_lod_distance", "sound_voices", "carried_lights", "great_distance", "great_lod_distance"]
const QUALITY_PRESETS := {
	QUALITY_LOW: {
		"props_radius": 4, "props_density": 500, "props_small_visibility": 24.0,
		"props_medium_visibility": 40.0, "props_tree_visibility": 72.0, "leaf_hide_distance": 56.0,
		"leaf_lod_distance": 24.0, "props_shadow_chunks": 1, "edge_samples": 0, "ssao_quality": -1,
		"glow": false, "glow_smooth": false, "halo": false, "sun_shadow_distance": 64.0, "shadow_atlas": 2048,
		"soft_shadow_quality": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"avatar_lod_distance": 28.0, "avatar_shadow_distance": 16.0, "beam_distance": 768.0,
		"animal_distance": 56.0, "animal_lod_distance": 16.0, "animal_shadow_distance": 0.0,
		"animal_near_max": 8, "relief_jobs": 2, "relief_per_frame": 2, "tree_lod_distance": 40.0, "sound_voices": 14,
		"carried_lights": 0,
		"great_distance": 600.0, "great_lod_distance": 32.0,
	},
	QUALITY_MEDIUM: {
		"props_radius": 5, "props_density": 750, "props_small_visibility": 32.0,
		"props_medium_visibility": 52.0, "props_tree_visibility": 96.0, "leaf_hide_distance": 72.0,
		"leaf_lod_distance": 36.0, "props_shadow_chunks": 2, "edge_samples": 4,
		"ssao_quality": RenderingServer.ENV_SSAO_QUALITY_LOW,
		"glow": true, "glow_smooth": false, "halo": true, "sun_shadow_distance": 96.0, "shadow_atlas": 4096,
		"soft_shadow_quality": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"avatar_lod_distance": 40.0, "avatar_shadow_distance": 32.0, "beam_distance": 1280.0,
		"animal_distance": 80.0, "animal_lod_distance": 24.0, "animal_shadow_distance": 16.0,
		"animal_near_max": 16, "relief_jobs": 4, "relief_per_frame": 4, "tree_lod_distance": 52.0, "sound_voices": 22,
		"carried_lights": 3,
		"great_distance": 1000.0, "great_lod_distance": 48.0,
	},
	QUALITY_HIGH: {
		"props_radius": 6, "props_density": PER_MILLE, "props_small_visibility": 40.0,
		"props_medium_visibility": 64.0, "props_tree_visibility": 112.0, "leaf_hide_distance": 88.0,
		"leaf_lod_distance": 48.0, "props_shadow_chunks": 6, "edge_samples": 8,
		"ssao_quality": RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
		"glow": true, "glow_smooth": true, "halo": true, "sun_shadow_distance": 120.0, "shadow_atlas": 4096,
		"soft_shadow_quality": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		"avatar_lod_distance": 56.0, "avatar_shadow_distance": 48.0, "beam_distance": 2900.0,
		"animal_distance": 96.0, "animal_lod_distance": 32.0, "animal_shadow_distance": 24.0,
		"animal_near_max": 24, "relief_jobs": 6, "relief_per_frame": 6, "tree_lod_distance": 64.0, "sound_voices": 32,
		"carried_lights": 6,
		"great_distance": 1200.0, "great_lod_distance": 64.0,
	},
}
## Allure « l'aventure peinte » : ce que chaque réglage de qualité montre en plus
## de QUALITY_PRESETS (testé : complet, ordonné en coût). Le style reste le
## même ; ce sont les herbes au loin, la finesse des arbres et la portée des
## ombres qui changent.
## - herbe : rangs [touffes par carré, brins, pans, début, fin (blocs), largeur]
##   (client/allure/peint/prairie.gd) ; portee : où les derniers s'effacent ;
## - fleurs, fleurs_loin : petites fleurs par carré, distance ; grandes : grandes
##   fleurs par carré (multiple de 6, un bouquet) ;
## - arbres : distances du maillage simple, puis de la silhouette ; touches :
##   part des touches de pinceau du feuillage ; ombres : portée de leurs ombres ;
## - portee_ombres : distance (blocs) où les ombres du soleil et de la lune
##   s'arrêtent ; celles des arbres ne vont pas plus loin ;
## - finesse : lod_bias du relief, des terres lointaines et des roches ;
## - mousse : pas par bloc du toit ; nuit : lucioles ; halte : part des pierres
##   et des plantes au pied des murs ;
## - copeaux : ce que chaque coup sur un tronc fait voler (CHIPS) ;
## - detail : toutes les lectures de textures des shaders (faux : PE_SIMPLE).
const PEINT_PRESETS := {
	QUALITY_LOW: {
		"herbe": [[1240, 6, 1, 0.0, 17.0, 0.040], [640, 4, 1, 17.0, 33.0, 0.062], [220, 3, 1, 33.0, 58.0, 0.135]],
		"portee": Vector2(44.0, 56.0), "fleurs": 90, "fleurs_loin": 22.0, "grandes": 12,
		"arbres": Vector2(18.0, 54.0), "touches": 0.55, "ombres": 44.0, "portee_ombres": 64.0, "finesse": 0.30, "mousse": 3, "nuit": false, "halte": 0.45, "copeaux": 5, "detail": false,
		"herbier": [[1120, 5, 2, 0.0, 11.0, 0.085], [1000, 3, 1, 11.0, 17.0, 0.150]], "laminaires": 6, "massifs": 7, "fonds": Vector2(11.0, 17.0), "bancs": 20.0, "poissons": 0.6, "grains": 0, "rayons": 0,
	},
	QUALITY_MEDIUM: {
		"herbe": [[1250, 6, 2, 0.0, 14.0, 0.030], [960, 5, 1, 14.0, 30.0, 0.046], [520, 4, 1, 30.0, 54.0, 0.082], [240, 3, 1, 54.0, 88.0, 0.17]],
		"portee": Vector2(70.0, 86.0), "fleurs": 160, "fleurs_loin": 30.0, "grandes": 18,
		"arbres": Vector2(34.0, 88.0), "touches": 0.75, "ombres": 88.0, "portee_ombres": 112.0, "finesse": 0.50, "mousse": 4, "nuit": true, "halte": 0.7, "copeaux": CHIPS, "detail": true,
		"herbier": [[1000, 6, 3, 0.0, 12.0, 0.048], [600, 5, 2, 12.0, 24.0, 0.068], [260, 4, 1, 24.0, 36.0, 0.115]], "laminaires": 8, "massifs": 8, "fonds": Vector2(26.0, 36.0), "bancs": 34.0, "poissons": 0.8, "grains": 60, "rayons": 12,
	},
	QUALITY_HIGH: {
		"herbe": [[1560, 7, 2, 0.0, 18.0, 0.026], [1350, 6, 1, 18.0, 35.0, 0.037], [710, 4, 1, 35.0, 62.0, 0.077], [320, 4, 1, 62.0, 100.0, 0.150]],
		"portee": Vector2(82.0, 98.0), "fleurs": 270, "fleurs_loin": 42.0, "grandes": 30,
		"arbres": Vector2(48.0, 114.0), "touches": 1.0, "ombres": 116.0, "portee_ombres": 152.0, "finesse": 0.70, "mousse": 6, "nuit": true, "halte": 1.0, "copeaux": CHIPS, "detail": true,
		"herbier": [[1300, 6, 3, 0.0, 15.0, 0.044], [780, 5, 2, 15.0, 28.0, 0.062], [340, 4, 1, 28.0, 44.0, 0.105]], "laminaires": 12, "massifs": 11, "fonds": Vector2(34.0, 44.0), "bancs": 40.0, "poissons": 1.0, "grains": 100, "rayons": 18,
	},
}
## « Moyenne » allégée (VisualSettings.is_light) : le pays de « moyenne », moins ce
## qui coûte sans presque se voir. Un choix de l'essai de l'image, jamais un
## quatrième réglage ; chaque valeur entre « basse » et « moyenne » (testé).
const QUALITY_LIGHT := {"shadow_atlas": 2048, "avatar_shadow_distance": 16.0}
const PEINT_LIGHT := {"portee_ombres": 96.0, "ombres": 72.0, "detail": false}
## Moteur de rendu requis par la passe des arêtes et la SSAO (tampon des
## normales) : ailleurs (Mobile, Compatibility), elles sont sautées.
const RENDERER_FORWARD_PLUS := "forward_plus"
## Moteur de rendu Compatibility (OpenGL) : les shaders du style mid-poly n'y
## sont pas justes (éléments noirs, eau blanche) ; l'ancien style le remplace.
const RENDERER_COMPATIBILITY := "gl_compatibility"
## Réglages de la SSAO gardés (ceux du projet par défaut) : demi-résolution,
## cible adaptative, passes de flou, fondu (distances en blocs).
const SSAO_HALF_SIZE := true
const SSAO_ADAPTIVE_TARGET := 0.5
const SSAO_BLUR_PASSES := 2
const SSAO_FADEOUT_FROM := 50.0
const SSAO_FADEOUT_TO := 300.0

## Texture de bruit partagée (variations de couleur) : côté en pixels, graine
## fixe (même image partout), fréquence et octaves.
const STYLE_NOISE_SIZE := 256
const STYLE_NOISE_SEED := 7
const STYLE_NOISE_FREQUENCY := 0.02
const STYLE_NOISE_OCTAVES := 3
## Échelles du bruit dans le monde (répétitions par bloc) : grandes taches de
## teinte (~40 blocs) et petites taches claires / sombres (~4 blocs).
const STYLE_LARGE_SCALE := 0.025
const STYLE_SMALL_SCALE := 0.23
## Force des variations : luminosité (±) et teinte (mélange vers les teintes
## chaude et froide).
const STYLE_VALUE_VARIATION := 0.09
const STYLE_HUE_VARIATION := 0.35
const STYLE_WARM_TINT := Color(0.56, 0.52, 0.40)
const STYLE_COOL_TINT := Color(0.44, 0.50, 0.52)
## Force des variations par sorte de bloc : naturel, construit, neige.
const STYLE_VARIATION_NATURAL := 1.0
const STYLE_VARIATION_BUILT := 0.35
const STYLE_VARIATION_SNOW := 0.4
## Bordure d'herbe sur les côtés : hauteur moyenne (fraction du bloc), ondulation,
## fréquence le long de la face.
const STYLE_GRASS_BAND := 0.3
const STYLE_GRASS_WAVE := 0.22
const STYLE_GRASS_WAVE_SCALE := 0.9
## Strates de la roche : fréquence (radians par bloc) et contraste.
const STYLE_STRATA_SCALE := 5.0
const STYLE_STRATA_STRENGTH := 0.06
## Feuillage : taches claires / sombres (fréquence, contraste).
const STYLE_LEAF_SCALE := 0.6
const STYLE_LEAF_STRENGTH := 0.18
## Sable : rides (radians par bloc, contraste).
const STYLE_RIPPLE_FREQUENCY := 9.0
const STYLE_RIPPLE_STRENGTH := 0.035
## Boue : flaques (échelle du bruit, seuil, assombrissement, rugosité).
const STYLE_WET_SCALE := 0.12
const STYLE_WET_THRESHOLD := 0.55
const STYLE_WET_DARKEN := 0.25
const STYLE_WET_ROUGHNESS := 0.25
## La nuit, les flaques reflètent le ciel : assombrissement (de nuit) nul.
## Boue éclaircie (fraction) : lisible la nuit (voir MIDPOLY_NIGHT_MIN_LUMINANCE).
const STYLE_WET_DARKEN_NIGHT := 0.0
const STYLE_MUD_LIGHTEN := 0.12
## Biseau simulé des blocs construits : largeur (fraction du bloc) et pente.
const STYLE_BEVEL_WIDTH := 0.12
const STYLE_BEVEL_TILT := 0.8
## Occlusion ambiante du mesher gardée (0 : aucune, 1 : toute).
const STYLE_AO_STRENGTH := 0.85
const STYLE_ROUGHNESS := 0.92
const STYLE_SPECULAR := 0.25
## Relief lointain (affichage seul, blocs d'aspect naturel : ni radeau ni
## bloc Blocks.LOOK_CRAFTED ; le shader ne distingue pas un bloc posé d'un
## bloc généré, un mur de joueur en pierre ou en troncs s'estompe donc
## aussi) : entre STYLE_FAR_START et STYLE_FAR_END blocs de l'œil, les
## marches de cubes s'estompent : la normale des côtés penche vers le haut
## (part, les flancs prennent la lumière des dessus), la bordure d'herbe
## couvre tout le côté (part), l'occlusion du mesher faiblit (part retirée)
## et le biseau des côtés s'éteint (il y dessinerait une maçonnerie).
## Le début reste bien au-delà de la portée de visée (PLAYER_REACH) : le
## proche ne change pas. Un calcul de distance par pixel : pas de réglage de
## qualité.
const STYLE_FAR_START := 32.0
const STYLE_FAR_END := 110.0
const STYLE_FAR_FLANK_NORMAL := 0.7
const STYLE_FAR_GRASS_SIDE := 1.0
const STYLE_FAR_AO := 0.9

## Eau à facettes (greffée du prototype A) : couleurs avec opacité (rive,
## large), écume, épaisseur d'eau (blocs) qui fait passer de l'une à l'autre
## (exponentielle : 63 % du chemin à WATER_DEPTH_FADE blocs).
const WATER_SHALLOW_COLOR := Color(0.30, 0.66, 0.72, 0.55)
const WATER_DEEP_COLOR := Color(0.10, 0.30, 0.55, 0.88)
## Les mêmes en pleine nuit (mêlées selon DayCycle.night_factor) : plus
## sombres et moins saturées, l'ambiance de nuit bleue suffit à les teinter
## (sinon l'eau devient un aplat bleu électrique, sans facettes).
const WATER_SHALLOW_COLOR_NIGHT := Color(0.24, 0.36, 0.40, 0.6)
const WATER_DEEP_COLOR_NIGHT := Color(0.08, 0.13, 0.20, 0.9)
const WATER_FOAM_COLOR := Color(0.93, 0.97, 1.0)
const WATER_DEPTH_FADE := 4.0
## Écume : épaisseur d'eau (blocs) sous laquelle elle apparaît, force (part de
## sa couleur) et opacité.
const WATER_FOAM_WIDTH := 0.35
const WATER_FOAM_STRENGTH := 0.8
const WATER_FOAM_ALPHA := 0.92
## Vagues à facettes : cellules par bloc, pente des facettes, vitesse de
## glissement (cellules par seconde) ; seconde couche plus fine (échelle
## relative, poids).
const WATER_WAVE_SCALE := 0.18
const WATER_WAVE_STRENGTH := 0.22
const WATER_WAVE_SPEED := 0.35
const WATER_WAVE_DETAIL_SCALE := 2.3
const WATER_WAVE_DETAIL_WEIGHT := 0.4
const WATER_ROUGHNESS := 0.08
const WATER_SPECULAR := 0.6
## Reflet de nuit (moins fort : le ciel nocturne uniforme, reflété, ferait de
## l'eau un aplat bleu vif).
const WATER_SPECULAR_NIGHT := 0.15
## Ombrage des facettes peint dans la couleur de l'eau (fraction, de jour et
## de nuit) et direction (xz, normée) d'où il semble venir : de jour, les
## reflets du ciel suffisent ; de nuit, sans eux, l'eau serait un aplat.
const WATER_FACET_SHADE_DAY := 0.0
const WATER_FACET_SHADE_NIGHT := 0.5
const WATER_FACET_SHADE_DIR := Vector2(0.6, 0.8)

## Arêtes à l'écran : largeur (blocs), plafond (pixels), éclaircissement des
## arêtes saillantes, assombrissement des creux, seuil d'écart des normales
## (cosinus), distance où l'effet s'éteint ; vu à travers la surface de
## l'eau : atténuation juste sous la surface, épaisseur d'eau (blocs) où il
## s'éteint (l'eau n'écrit pas la profondeur : sans cela, les marches du fond
## seraient dessinées par-dessus les facettes).
const EDGE_WIDTH := 0.14
const EDGE_MAX_PIXELS := 14.0
const EDGE_CONVEX_LIGHT := 0.35
const EDGE_CONCAVE_DARK := 0.25
const EDGE_NORMAL_THRESHOLD := 0.8
const EDGE_FADE_DISTANCE := 90.0
const EDGE_UNDERWATER_FACTOR := 0.3
const EDGE_UNDERWATER_FADE_DEPTH := 1.0

## Éléments décoratifs : chunks de PROPS_CHUNK colonnes de côté, gardés à
## moins de props_radius chunks (Tchebychev, voir QUALITY_PRESETS) du joueur,
## au plus PROPS_BUILDS_PER_FRAME calculs lancés par image, retirés au-delà
## de props_radius + 1. Distances de dessin, niveau de détail des boules de
## feuillage et ombres : QUALITY_PRESETS.
const PROPS_CHUNK := 16
const PROPS_BUILDS_PER_FRAME := 2
## Densités et parts exprimées pour mille.
const PER_MILLE := 1000
## Sel du hachage qui éclaircit les éléments au sol (props_density).
const PROPS_DENSITY_SALT := 7013
## Graine dérivée pour les éléments décoratifs (sel de WorldShape.derive_seed).
const PROPS_SEED_SALT := 7001
## Allure « l'aventure peinte » (affichage seul) : lucioles, objets posés autour
## d'une halte, vols d'oiseaux, ce que la mer a laissé. LODE_SALT a servi à un filon peint, remplacé par
## les rochers veinés (VEIN_SALT) : gardé pour ne pas être repris.
const FIREFLY_SALT := 7201
const LODE_SALT := 7207
const HALT_DECOR_SALT := 7211
const BIRDS_SALT := 7213
const SHORE_DECOR_SALT := 7219
## Ce qui pousse sous la mer, et les bancs de poissons (affichage seulement).
const SEABED_SALT := 7229
const FISH_SALT := 7237
## Les poissons se placent d'après l'heure du monde, la même pour tous, repliée à ce nombre
## de secondes (un shader compte mal les grands nombres) : une boucle y tient un nombre
## entier de fois, sinon le pli ferait sauter les bancs.
const FISH_CYCLE := 21600.0
## Densités (pour mille colonnes) par sol.
const PROPS_GRASS_TUFT_PER_MILLE := 420
const PROPS_FLOWER_PER_MILLE := 45
const PROPS_FERN_PER_MILLE := 220
const PROPS_ROCK_PER_MILLE := 25
const PROPS_MOUNTAIN_ROCK_PER_MILLE := 90
const PROPS_PEBBLE_PER_MILLE := 40
const PROPS_REED_PER_MILLE := 300
const PROPS_MUSHROOM_PER_MILLE := 18
## Décalage maximal d'un élément dans sa colonne (blocs) et échelle (min, max).
const PROPS_JITTER := 0.3
const PROPS_SCALE_MIN := 0.75
const PROPS_SCALE_MAX := 1.25
## Boules de feuillage autour de chaque bloc de feuilles naturel : rayon (blocs)
## et variation d'échelle, décalage maximal.
const LEAF_BLOB_RADIUS := 0.95
const LEAF_BLOB_SCALE_MIN := 0.9
const LEAF_BLOB_SCALE_MAX := 1.15
const LEAF_BLOB_JITTER := 0.12
## Débord (blocs) des boules de feuillage d'un carré hors de ses colonnes :
## couronne d'un arbre dont le pied est au bord, plus un bloc (centre de la
## boule et décalage). Sert à savoir jusqu'où des boules fines restent à
## portée (SurfaceProps.shadow_proxy_needed).
const PROPS_CROWN_OVERHANG := TREE_CROWN_RADIUS + 1.0
## Les blocs de feuilles s'effacent à moins de leaf_hide_distance blocs du
## joueur (QUALITY_PRESETS ; fondu tramé sur LEAF_HIDE_FADE blocs) : les
## boules de feuillage les remplacent. Doit rester sous props_radius ×
## PROPS_CHUNK moins le rayon d'une couronne (l'arbre est alors toujours
## calculé).
const LEAF_HIDE_FADE := 4.0
## Vent : amplitude (blocs, à la pointe), vitesse, échelle spatiale.
const PROPS_SWAY_AMOUNT := 0.06
const PROPS_SWAY_SPEED := 1.6
const PROPS_SWAY_SCALE := 0.35
const PROPS_HUE_VARIATION := 0.3
const PROPS_UP_NORMAL_BLEND := 0.6
const PROPS_SPECULAR := 0.05
## Luminosité par instance (min, max) : chaque touffe un peu différente.
const PROPS_BRIGHTNESS_MIN := 0.85
const PROPS_BRIGHTNESS_MAX := 1.12

## Lumière du style (ambiance chaude, greffée du prototype A) : couleur du
## soleil haut (chaude), occlusion ambiante d'écran (rayon en blocs,
## intensité), lueur (seuil HDR, intensité, part de toute l'image),
## exposition, flou des ombres (plus doux).
const MIDPOLY_SUN_HIGH_COLOR := Color("fff0d6")
const MIDPOLY_SSAO_RADIUS := 1.2
const MIDPOLY_SSAO_INTENSITY := 1.6
const MIDPOLY_GLOW_THRESHOLD := 1.1
const MIDPOLY_GLOW_INTENSITY := 0.5
const MIDPOLY_GLOW_BLOOM := 0.0
const MIDPOLY_EXPOSURE := 0.95
const MIDPOLY_SHADOW_BLUR := 2.0
## Lumière ambiante (ciel) renforcée : les ombres restent colorées, pas noires.
const MIDPOLY_AMBIENT_FACTOR := 1.25
## Ambiance de jour : couleur propre (chaude) et part du ciel (bleu) réduite :
## les ombres ne virent pas au bleu.
const MIDPOLY_DAY_AMBIENT_COLOR := Color("9c8a70")
const MIDPOLY_DAY_SKY_CONTRIBUTION := 0.3
## Brume (greffée du prototype B) : éclairée par le soleil quand on le regarde,
## et teintée par le ciel au loin (perspective aérienne, 0 à 1).
const MIDPOLY_FOG_SUN_SCATTER := 0.25
const MIDPOLY_FOG_AERIAL := 0.35
## Blocs qui brillent sans éclairer (mousse luisante) : couleur éteinte
## (saturation, 1 : celle de l'atlas) et lueur de jour (la nuit :
## EMISSIVE_ENERGY).
const MIDPOLY_GLOW_SATURATION := 0.7
const MIDPOLY_GLOW_DAY_ENERGY := 0.1
## Blocs qui éclairent (lanterne, feu de camp) : émission de jour et de nuit
## (0,6 la nuit avant la fin du jalon 8 : la lanterne ressort davantage dans
## la nuit assombrie).
const MIDPOLY_LIGHT_DAY_ENERGY := 0.3
const MIDPOLY_LIGHT_NIGHT_ENERGY := 0.9
## Leur halo la nuit (idée du prototype B, client/midpoly/halo.gdshader) :
## diamètre (blocs), avancée vers la caméra (blocs, pour sortir du bloc),
## courbe de décroissance, force en pleine nuit (suit la lumière du bloc).
const HALO_SIZE := 3.0
const HALO_FORWARD := 0.9
## Celui d'une pierre de chemin rallumée : une avancée qui sort de sa roche (sinon un pan
## resterait noir devant lui), et les distances où il est éteint, puis entier (blocs).
const HALO_FORWARD_STONE := 1.8
const HALO_NEAR_STONE := Vector2(3.0, 14.0)
const HALO_FALLOFF := 2.2
const HALO_STRENGTH := 0.7

## Blocs à motif dans le style (jalon 7) : l'atlas mid-poly a des tuiles de
## STYLE_TILE_PX pixels (motifs nets : joints, cadres, sans grain) ; il est
## lu avec ses mipmaps (pas de scintillement des joints au loin).
const STYLE_TILE_PX := 32
## Minerai (charbon) : pierres à facettes dessinées par le shader du terrain
## (terrain.gdshaderinc).
## Grille de ORE_STONE_GRID × ORE_STONE_GRID cellules par face ; part des cellules qui
## portent une pierre (au moins une par face) ; rayon des pierres (fraction de
## la cellule, min et max) ; côtés du polygone et leur irrégularité (angles
## et distances au centre, fraction) ; part du rayon occupée par le plateau
## central.
const ORE_STONE_GRID := 3
const ORE_STONE_SHARE := 0.4
const ORE_STONE_RADIUS_MIN := 0.34
const ORE_STONE_RADIUS_MAX := 0.46
const ORE_STONE_SIDES := 6
const ORE_STONE_IRREGULAR := 0.35
const ORE_STONE_TABLE := 0.45
## Teinte des facettes : couleur de la facette la plus éclairée (mêlée à celle
## du minerai), part de cette couleur sur le plateau ; ombre portée sur la
## roche (décalage, fraction du rayon ; assombrissement) ; pente des facettes
## pour la lumière du soleil ; direction (dans la face, normée) d'où vient la
## lumière peinte (en haut à gauche).
const ORE_STONE_HIGHLIGHT := Color(0.42, 0.44, 0.49)
const ORE_STONE_TABLE_LIGHT := 0.45
const ORE_STONE_SHADOW_OFFSET := 0.35
const ORE_STONE_SHADOW_DARKEN := 0.3
const ORE_STONE_FACET_TILT := 0.6
const ORE_STONE_LIGHT_DIR := Vector2(-0.6, 0.8)
## Liseré clair des pierres sur leurs arêtes tournées vers la lumière peinte :
## largeur (fraction de la cellule) et couleur, plus claire que la roche, pour
## que les pierres se détachent même sur une face à l'ombre.
const ORE_STONE_RIM := 0.07
const ORE_STONE_RIM_COLOR := Color(0.8, 0.82, 0.86)
## Icônes des blocs et des objets (barre, sac, recettes) : côté de l'image
## (pixels ; deux fois la plus grande pastille, pour un écran Retina),
## suréchantillonnage de celles des blocs (bords lisses).
const ICON_PX := 96
const ICON_SUPERSAMPLE := 2
## Matière d'un bloc tenue en main (MatterMesh) : triangles au plus.
const MATTER_TRIANGLES_MAX := 560

# --- Le Passeur : avatar des joueurs (jalon 7) -----------------------------------
# Un corps mid-poly en pièces rigides (client/avatar/), sans squelette.
# Purement visuel : ni la collision, ni la portée, ni le serveur ne changent.
# Les animations de déplacement sont déduites du mouvement sur chaque machine
# (AvatarMotion) ; seuls l'objet tenu et les gestes acceptés par le serveur
# passent par le réseau.

## Budget de triangles d'un personnage complet (toutes ses pièces) : version
## détaillée (entre min et max) et version simplifiée, au-delà de
## avatar_lod_distance (QUALITY_PRESETS). Vérifiés par les tests.
const AVATAR_TRIANGLES_MIN := 1000
const AVATAR_TRIANGLES_MAX := 1500
const AVATAR_FAR_TRIANGLES_MAX := 450
## Pièces affichées d'un personnage (une seule surface, donc un appel de
## dessin chacune, doublé par la passe d'ombre ; comptées en surfaces), hors
## rame et bloc tenu : de près, au loin. Un souvenir n'en ajoute aucune.
const AVATAR_PARTS_MAX := 17
const AVATAR_FAR_PARTS_MAX := 11
## Marge (blocs) autour des seuils de version simplifiée et d'ombre, pour ne
## pas basculer sans cesse quand un joueur reste à la limite.
const AVATAR_LOD_HYSTERESIS := 2.0
## Choix de l'animation (AvatarMotion.choose_state), vitesses en blocs/s,
## avec une marge pour ne pas osciller entre deux allures au seuil : on se
## met à marcher au-dessus de AVATAR_WALK_MIN_SPEED et on revient au repos
## sous AVATAR_WALK_STOP_SPEED ; on se met à courir au-dessus de
## AVATAR_RUN_MIN_SPEED (entre la marche, PLAYER_WALK_SPEED, et la course,
## PLAYER_SPRINT_SPEED) et on revient à la marche sous AVATAR_RUN_STOP_SPEED.
## Au-dessus de AVATAR_RISE_MIN_SPEED de vitesse verticale, on saute même si
## le sol est encore sous les pieds.
const AVATAR_WALK_MIN_SPEED := 0.6
const AVATAR_WALK_STOP_SPEED := 0.4
const AVATAR_RUN_MIN_SPEED := 6.0
const AVATAR_RUN_STOP_SPEED := 5.2
const AVATAR_RISE_MIN_SPEED := 1.5
## Sorti de l'eau en montant entre ces deux vitesses, sans rien sous les pieds : il se hisse.
const AVATAR_CLIMB_SPEEDS := Vector2(0.5, 8.0)
## Vitesse d'un autre joueur : écart entre la première et la dernière des
## AVATAR_SPEED_SAMPLES positions reçues du serveur, divisé par le temps
## écoulé entre leurs arrivées (jamais d'après la position affichée, lissée).
## Sans nouvelle position pendant AVATAR_SPEED_STALE_TIME (s), il est arrêté.
const AVATAR_SPEED_SAMPLES := 4
const AVATAR_SPEED_STALE_TIME := 0.35
## Sous AVATAR_SWIM_MIN_SPEED dans l'eau, on fait du surplace (sinon on nage).
const AVATAR_SWIM_MIN_SPEED := 0.8
## Un autre joueur est au sol si un bloc solide (ou un radeau) est à moins de
## cette profondeur sous ses pieds.
const AVATAR_GROUND_PROBE := 0.3
## Distance parcourue (blocs) pendant un cycle de pas (deux pas) : marche,
## course ; et pendant un cycle de brasse (nage).
const AVATAR_STRIDE_WALK := 2.0
const AVATAR_STRIDE_RUN := 2.9
const AVATAR_STRIDE_SWIM := 1.7
## Fondu entre deux animations (par seconde ; ~0,25 s pour changer d'allure).
const AVATAR_STATE_BLEND := 9.0
## Lissage de la vitesse déduite des positions reçues (par seconde).
const AVATAR_VELOCITY_SMOOTHING := 10.0
## Le corps traîne derrière le regard : la tête tourne seule tant que l'écart
## reste sous AVATAR_BODY_TURN_THRESHOLD (rad, moins que Passeur.HEAD_YAW_MAX) ;
## au-delà, ou dès qu'on se déplace, le corps rattrape le regard (lissage par
## seconde) jusqu'à moins de AVATAR_BODY_TURN_DONE (rad), d'un petit pas sur
## place : chaque radian tourné fait avancer le pas comme AVATAR_TURN_STEP
## blocs de marche.
const AVATAR_BODY_TURN_THRESHOLD := 0.85
const AVATAR_BODY_TURN_SMOOTHING := 7.0
const AVATAR_BODY_TURN_DONE := 0.06
const AVATAR_TURN_STEP := 0.5
## Les autres joueurs au-delà de avatar_lod_distance, ou hors de l'écran mais
## dont l'ombre peut s'y voir, ne sont animés que AVATAR_FAR_UPDATE_RATE fois
## par seconde ; hors de l'écran et sans ombre, pas du tout.
const AVATAR_FAR_UPDATE_RATE := 15.0
## Vitesse de virage du radeau (rad/s) qui fait pousser la barre à fond.
const AVATAR_HELM_FULL_TURN := 1.0
## Durée des gestes (s) : creuser (un coup), poser, approcher la main d'une
## bête (plus lent : la main s'arrête sur elle), manger (la main reste à la
## bouche le temps de quelques bouchées ; pas plus long que BODY_EAT_INTERVAL).
const AVATAR_DIG_TIME := 0.32
const AVATAR_PLACE_TIME := 0.36
const AVATAR_TEND_TIME := 0.9
const AVATAR_EAT_TIME := 0.8
## Côté (blocs) de ce qu'il tient en main.
const AVATAR_HELD_SIZE := 0.17
## Un objet dans la paume, un peu plus grand ; un outil dans le poing (ToolMesh, fait à la
## taille du bras en vue subjective), agrandi d'autant : ils se reconnaissent à dix blocs.
const AVATAR_ITEM_SIZE := 0.27
const AVATAR_FLAT_LEAN := 0.75
const AVATAR_TOOL_SCALE := 2.1
## Longue-vue : focale (degrés), et temps pour la porter à l'œil (s).
const SPYGLASS_FOV := 18.0
const SPYGLASS_RAISE_TIME := 0.22
## Écharpe : raideur et amortissement du ressort de ses pans (par seconde),
## vitesse (blocs/s) qui les soulève à l'horizontale.
const AVATAR_SCARF_STIFFNESS := 60.0
const AVATAR_SCARF_DAMPING := 9.0
const AVATAR_SCARF_FULL_SPEED := 8.0
## Gestes des joueurs, relayés par le serveur seulement après une action
## acceptée (receive_player_gesture) : casser (creuser, frapper une bête),
## poser, approcher la main d'une bête et manger (jalon 10).
const GESTURE_DIG := 1
const GESTURE_PLACE := 2
const GESTURE_TEND := 3
const GESTURE_EAT := 4
const GESTURES: Array[int] = [GESTURE_DIG, GESTURE_PLACE, GESTURE_TEND, GESTURE_EAT]
## Le client envoie le bloc qu'il tient (request_hold) au plus une fois par
## ce délai (s) : tourner la molette n'inonde pas le serveur.
const HELD_SYNC_DELAY := 0.15
## Apparence (Appearance) : choisie dans « Mon Passeur » (menu principal),
## gardée dans le profil local du joueur, sinon tirée du pseudo. Tous les
## choix sont désignés (et enregistrés dans le profil) par une clé texte
## avec espace de noms, jamais par un indice : on peut en ajouter (ou un mod)
## sans rien renuméroter.
## Palette fixe de 16 couleurs pour les vêtements et l'écharpe.
const AVATAR_PALETTE := {
	"waystone:rouille": Color("b5452f"), "waystone:corail": Color("e07a5f"),
	"waystone:ocre": Color("e0a43a"), "waystone:paille": Color("e8cf6a"),
	"waystone:mousse": Color("6f8f3e"), "waystone:sapin": Color("2f6b4f"),
	"waystone:lagon": Color("2f8f8c"), "waystone:ciel": Color("6fa8dc"),
	"waystone:marine": Color("2c4a7a"), "waystone:iris": Color("5b4a8f"),
	"waystone:prune": Color("8e4466"), "waystone:rose": Color("d98cab"),
	"waystone:noisette": Color("7a5233"), "waystone:lin": Color("cdb592"),
	"waystone:ardoise": Color("5d6470"), "waystone:ecru": Color("eee4cf"),
}
## Couleurs vives de la palette, parmi lesquelles l'écharpe prend celle dont
## la teinte est la plus proche de la couleur du pseudo (Nickname.color_of).
const AVATAR_SCARF_CHOICES: Array[String] = ["waystone:rouille", "waystone:corail", "waystone:ocre",
	"waystone:paille", "waystone:mousse", "waystone:sapin", "waystone:lagon", "waystone:ciel", "waystone:marine",
	"waystone:iris", "waystone:prune", "waystone:rose"]
## Couleurs de la palette pour le manteau et pour le pantalon.
const AVATAR_COAT_CHOICES: Array[String] = ["waystone:rouille", "waystone:ocre", "waystone:mousse",
	"waystone:sapin", "waystone:lagon", "waystone:marine", "waystone:iris", "waystone:prune", "waystone:noisette",
	"waystone:lin", "waystone:ardoise"]
const AVATAR_TROUSERS_CHOICES: Array[String] = ["waystone:sapin", "waystone:marine", "waystone:noisette",
	"waystone:lin", "waystone:ardoise", "waystone:ecru"]
## L'écharpe, signe du Passeur, doit se détacher du manteau : leurs teintes
## s'écartent d'au moins AVATAR_CONTRAST_HUE (sur le cercle des teintes, de 0
## à 0,5) si les deux sont assez colorées (saturation d'au moins
## AVATAR_CONTRAST_SATURATION), et leurs luminances d'au moins
## AVATAR_CONTRAST_LUMA dans tous les cas (Appearance.contrasts).
const AVATAR_CONTRAST_HUE := 0.1
const AVATAR_CONTRAST_SATURATION := 0.3
const AVATAR_CONTRAST_LUMA := 0.12
## Écart de couleur (OKLab, voir Appearance.color_distance) en dessous duquel une
## écharpe se perd sur son manteau : le conseil de « Mon Passeur », pas un tirage.
const AVATAR_SCARF_DISTANCE := 0.125
## Teintes de peau et couleurs de cheveux.
const AVATAR_SKIN_TONES := {
	"waystone:peau_claire": Color("f3d2b5"), "waystone:peau_doree": Color("e5b48f"),
	"waystone:peau_miel": Color("c98e66"), "waystone:peau_cuivree": Color("a26b47"),
	"waystone:peau_brune": Color("7a4c32"), "waystone:peau_ebene": Color("5a3726"),
}
## Visage du Passeur (Appearance.face_colors) : pupille sombre sur un blanc
## de l'œil, lisibles sur toutes les peaux, à l'ombre aussi. Contrastes
## minimaux (rapports de luminance, Appearance.contrast_ratio) : l'œil sur la
## peau (pupille ou blanc), la pupille sur son blanc, les sourcils sur la
## peau ; pas d'assombrissement des sourcils ; lumière parasite ajoutée aux
## deux luminances.
const FACE_PUPIL_COLOR := Color("1f1a17")
const FACE_EYE_WHITE := Color("f2ece2")
const FACE_EYE_CONTRAST := 3.0
const FACE_PUPIL_CONTRAST := 4.5
const FACE_BROW_CONTRAST := 1.6
const FACE_BROW_STEP := 0.05
const FACE_CONTRAST_FLARE := 0.05
## Revers de la manche (Appearance.cuff_color) : contraste minimal avec la
## peau (même mesure que le visage), pas d'assombrissement ou d'éclaircissement.
const AVATAR_CUFF_CONTRAST := 2.0
const AVATAR_CUFF_STEP := 0.05
const AVATAR_HAIR_COLORS := {
	"waystone:cheveux_noirs": Color("2b2019"), "waystone:cheveux_chatains": Color("5a3a22"),
	"waystone:cheveux_cuivre": Color("8a5a2b"), "waystone:cheveux_blonds": Color("c9a066"),
	"waystone:cheveux_roux": Color("a0452a"), "waystone:cheveux_gris": Color("d8d4cc"),
}
## Carrures neutres (largeur des épaules et du tronc, épaisseur des membres) et
## coupes.
const AVATAR_BUILDS: Array[String] = ["waystone:fine", "waystone:moyenne", "waystone:robuste"]
const AVATAR_HAIRCUTS: Array[String] = ["waystone:courte", "waystone:queue", "waystone:bonnet"]
## Souvenirs (jalon 9) : une petite pièce rapportée de chaque contrée
## terrestre (contrée -> clé du souvenir), gagnée chez le client quand la
## contrée entre dans son carnet, gardée dans son profil local (section
## [souvenirs], d'un monde à l'autre) ; un seul porté (clé d'apparence
## « souvenir », SOUVENIR_NONE : aucun, jamais tiré du pseudo). Îlots, cimes
## et large n'en donnent pas (plus tard).
const SOUVENIR_NONE := "waystone:none"
const SOUVENIR_ACORN := "waystone:souvenir.acorn"
const SOUVENIR_STRAW_HAT := "waystone:souvenir.straw_hat"
const SOUVENIR_GLOWMOSS_SPRIG := "waystone:souvenir.glowmoss_sprig"
const SOUVENIR_GREY_FEATHER := "waystone:souvenir.grey_feather"
const SOUVENIR_SHELL_NECKLACE := "waystone:souvenir.shell_necklace"
const SOUVENIRS := {
	"waystone:forest": SOUVENIR_ACORN, "waystone:plains": SOUVENIR_STRAW_HAT,
	"waystone:marsh": SOUVENIR_GLOWMOSS_SPRIG, "waystone:mountains": SOUVENIR_GREY_FEATHER,
	"waystone:beach": SOUVENIR_SHELL_NECKLACE,
}
## Mot court de chaque souvenir sur son bouton de « Mon Passeur » (le nom
## entier, AVATAR_CHOICE_NAMES, est écrit à droite de la ligne).
const SOUVENIR_LABELS := {
	SOUVENIR_NONE: "Aucun", SOUVENIR_ACORN: "Gland", SOUVENIR_STRAW_HAT: "Chapeau",
	SOUVENIR_GLOWMOSS_SPRIG: "Mousse", SOUVENIR_GREY_FEATHER: "Plume", SOUVENIR_SHELL_NECKLACE: "Collier",
}
## Triangles d'un souvenir porté (version détaillée seulement : au loin, il
## est caché). Le Passeur qui le porte reste dans AVATAR_TRIANGLES_MAX.
const SOUVENIR_TRIANGLES_MAX := 60
## Le brin de mousse luisante brille (sans éclairer) : énergie d'émission.
const SOUVENIR_GLOW_ENERGY := 0.6
## Clés du dictionnaire d'apparence (Appearance) ; chaque valeur est une clé
## texte d'un des choix ci-dessus.
const AVATAR_KEYS: Array[String] = ["build", "haircut", "skin", "hair", "coat", "scarf", "trousers", "souvenir"]
## Nom français de chaque choix (clé texte -> nom), écrit à côté des pastilles
## de « Mon Passeur » (on ne choisit jamais par la couleur seule).
const AVATAR_CHOICE_NAMES := {
	"waystone:rouille": "Rouille", "waystone:corail": "Corail", "waystone:ocre": "Ocre",
	"waystone:paille": "Paille", "waystone:mousse": "Mousse", "waystone:sapin": "Sapin",
	"waystone:lagon": "Lagon", "waystone:ciel": "Ciel", "waystone:marine": "Marine",
	"waystone:iris": "Iris", "waystone:prune": "Prune", "waystone:rose": "Rose",
	"waystone:noisette": "Noisette", "waystone:lin": "Lin", "waystone:ardoise": "Ardoise",
	"waystone:ecru": "Écru",
	"waystone:peau_claire": "Claire", "waystone:peau_doree": "Dorée", "waystone:peau_miel": "Miel",
	"waystone:peau_cuivree": "Cuivrée", "waystone:peau_brune": "Brune", "waystone:peau_ebene": "Ébène",
	"waystone:cheveux_noirs": "Noirs", "waystone:cheveux_chatains": "Châtains",
	"waystone:cheveux_cuivre": "Cuivre", "waystone:cheveux_blonds": "Blonds",
	"waystone:cheveux_roux": "Roux", "waystone:cheveux_gris": "Gris",
	"waystone:fine": "Fine", "waystone:moyenne": "Moyenne", "waystone:robuste": "Robuste",
	"waystone:courte": "Courte", "waystone:queue": "Queue de cheval", "waystone:bonnet": "Bonnet",
	SOUVENIR_NONE: "Aucun", SOUVENIR_ACORN: "Gland de bois", SOUVENIR_STRAW_HAT: "Chapeau de paille",
	SOUVENIR_GLOWMOSS_SPRIG: "Brin de mousse luisante", SOUVENIR_GREY_FEATHER: "Plume de crête",
	SOUVENIR_SHELL_NECKLACE: "Collier de coquillages",
}

# --- Émotes (jalon 8, touche G) -----------------------------------------------------
# Désignées par leur clé texte (jamais un indice), relayées par le serveur
# seulement après vérification (GameServer.handle_emote). Purement visuelles,
# sauf REST_EMOTE, la nuit et dans un vrai lit (NightKeeper).

## Émotes connues, dans l'ordre de la roue (touches 1 à 5 quand elle est
## ouverte) : nom affiché, durée (s ; 0 : en boucle jusqu'au premier pas),
## en boucle ou non, permise à la barre d'un radeau.
const EMOTES := {
	"waystone:wave": {"name": "Saluer", "duration": 2.0, "loop": false, "helm": true},
	"waystone:point": {"name": "Montrer", "duration": 2.5, "loop": false, "helm": true},
	"waystone:clap": {"name": "Applaudir", "duration": 2.0, "loop": false, "helm": true},
	"waystone:sit": {"name": "S'asseoir", "duration": 0.0, "loop": true, "helm": false},
	"waystone:stargaze": {"name": "Regarder les étoiles", "duration": 0.0, "loop": true, "helm": false},
	REST_EMOTE: {"name": "S'allonger", "duration": 0.0, "loop": true, "helm": false, "wheel": false},
}
## Hors de la roue (« wheel » faux) : celle de qui est couché dans un lit (core/bed.gd).
const REST_EMOTE := "waystone:rest"
## Il y est depuis ce temps (s) quand il se pelotonne : les autres l'y ont vu aller.
const REST_SETTLE := 0.3
## Il le redit au serveur de temps en temps (s) : des positions perdues en route, ou deux
## demandes trop serrées, et on le croirait debout toute la nuit.
const REST_REPEAT := 3.0
## Allongé : hauteur des yeux au-dessus du lit (blocs), sous un toit bas, et regard un
## peu plongeant (rad) de la caméra, qui se met du côté dégagé (cases regardées).
const REST_EYE_HEIGHT := 0.35
const REST_PITCH := -0.15
const REST_CLEAR_CELLS := 3
## Recul de la caméra (blocs) sous lequel, dans une alcôve, le dormeur s'efface : sa cape
## couvrirait l'image.
const REST_CLOSE := 0.9
## Dans une pièce, elle ne recule pas sous le linteau de la porte, qui prendrait le haut de
## l'image : ce qu'il lui faut de libre au-dessus d'elle (blocs), si ce recul lui reste.
const REST_HEADROOM := 0.5
const REST_VIEW_LEAST := 2.0
## Au plus une émote par EMOTE_MIN_INTERVAL secondes (client et serveur) ; le
## serveur tolère EMOTE_INTERVAL_TOLERANCE de moins (gigue du réseau).
const EMOTE_MIN_INTERVAL := 1.0
const EMOTE_INTERVAL_TOLERANCE := 0.15
## Une émote en boucle prend fin (serveur) quand le joueur s'est éloigné de
## plus de cette distance (blocs) de là où il l'a commencée (sur le pont d'un
## radeau : dans le repère du radeau).
const EMOTE_LOOP_STOP_DISTANCE := 0.75

# --- Caméras, bras et mode photo (jalon 8) ------------------------------------------
# Client seul : aucune règle de jeu, aucun RPC, aucune sauvegarde de monde. La
# visée et la portée restent celles de l'œil (le serveur vérifie depuis là).

## Troisième personne (V ; automatique à la barre). Pivot : l'œil, décalé
## à droite de l'épaule (x à droite, y vers le haut, dans le repère du regard
## à plat) ; la caméra recule derrière le pivot, dans l'axe du regard
## (blocs). Le Passeur se tient ainsi dans le tiers bas du milieu de l'écran,
## au-dessus de la barre de blocs, à gauche du réticule, quel que soit le
## regard (vérifié par les tests : CameraRig.avatar_screen_rect).
const THIRD_PERSON_SHOULDER := Vector3(0.7, 0.0, 0.0)
const THIRD_PERSON_DISTANCE := 3.8
## Marge gardée entre la caméra et le premier bloc touché par le rayon tiré
## du pivot vers l'arrière (blocs) : elle ne regarde jamais à travers la roche.
const THIRD_PERSON_MARGIN := 0.25
## En dessous de ce recul (blocs), la caméra est trop près : la tête du
## Passeur se cache (elle boucherait la vue).
const THIRD_PERSON_MIN_DISTANCE := 0.8
## Caméra poussée par un mur : le Passeur s'efface (son ombre reste) selon
## la place qu'il prend à l'écran (CameraRig.avatar_fade) : effacé dès qu'il
## toucherait la barre de blocs ou dépasserait THIRD_PERSON_FADE_HEIGHT de
## la hauteur de l'écran ; le fondu commence à THIRD_PERSON_FADE_FROM du
## chemin entre le cadrage libre (opaque) et ces limites.
const THIRD_PERSON_FADE_HEIGHT := 0.45
const THIRD_PERSON_FADE_FROM := 0.5
## Un coin du corps à moins de cette profondeur devant la caméra (blocs) :
## le Passeur couvrirait tout l'écran.
const THIRD_PERSON_NEAR_BODY := 0.05
## Vitesse (blocs/s) à laquelle la caméra repart en arrière une fois le mur
## passé (elle se rapproche, elle, tout de suite).
const THIRD_PERSON_RETURN_SPEED := 4.0
## Au-dessus de l'eau, la caméra reste au moins à cette hauteur au-dessus du
## niveau de la mer (blocs), sauf si le joueur est lui-même sous l'eau.
const THIRD_PERSON_WATER_CLEARANCE := 0.4
## Lissage du pivot (par seconde, dans _process : pas de saccade au radeau)
## et retard maximal sur l'œil (blocs).
const THIRD_PERSON_FOLLOW_SMOOTHING := 20.0
const THIRD_PERSON_FOLLOW_MAX_LAG := 0.5
## À la barre : recul plus grand, pivot au-dessus de l'œil et décalé vers la
## gauche (repère du regard à plat) : le barreur se tient au milieu de
## l'écran, au-dessus de la barre de blocs, et sa rame part vers la droite
## sans le couvrir ; on voit le radeau et l'eau devant.
const THIRD_PERSON_HELM_DISTANCE := 6.0
const THIRD_PERSON_HELM_OFFSET := Vector3(-0.6, 1.1, 0.0)

## Bras droit en vue subjective (FirstPersonArms) : le bras, construit à
## taille réelle devant l'œil, est mis à cette échelle autour de l'œil. La
## caméra en voit exactement la même image, mais il tient à moins de 0,26 bloc
## de l'œil (dans le corps, de rayon PLAYER_RADIUS, même sur un écran très
## large) : il ne rentre jamais dans un mur. Rien de plus près que le plan
## proche de la caméra n'est dessiné.
const FP_ARMS_SCALE := 0.15
## Place du bras à l'écran : le poignet au repos est à FP_VIEW_ANCHOR (x :
## distance au bord droit, y : distance au haut, en hauteurs d'écran), à
## FP_VIEW_DEPTH blocs devant l'œil (taille réelle), et le bras garde la
## taille qu'il a avec la focale FP_VIEW_FOV (degrés, celle du jeu) quelle que
## soit la focale. À côté de la barre de blocs (Hud.hotbar_rect), il est tout
## en bas ; si l'écran est étroit et que la barre arrive à moins de
## FP_VIEW_REACH_LEFT (hauteurs d'écran) du poignet, il passe au-dessus d'elle :
## le poignet remonte pour que le bras (qui descend au plus de
## FP_VIEW_REACH_BELOW sous le poignet, main sortie comprise) la laisse voir,
## et encore de FP_VIEW_BAR_SLOPE fois ce qu'elle dépasse (la manche descend en
## biais vers la droite). Le bras ne va jamais dans le tiers central de l'écran
## (FP_VIEW_MIN_X : sa limite gauche, part de la largeur), ni au-dessus de
## FP_VIEW_HIGHEST (part de la hauteur depuis le haut : fenêtre minuscule).
const FP_VIEW_ANCHOR := Vector2(0.235, 0.80)
const FP_VIEW_DEPTH := 0.72
const FP_VIEW_FOV := 80.0
const FP_VIEW_REACH_LEFT := 0.16
const FP_VIEW_REACH_BELOW := 0.21
const FP_VIEW_BAR_SLOPE := 0.6
const FP_VIEW_HIGHEST := 0.5
const FP_VIEW_MIN_X := 2.0 / 3.0
## Ordre de dessin (passe transparente) : le voile des arêtes du relief, puis
## les bras en vue subjective, tout à la fin (ils sont devant tout).
const EDGE_OVERLAY_RENDER_PRIORITY := Material.RENDER_PRIORITY_MAX - 1
const FP_ARMS_RENDER_PRIORITY := Material.RENDER_PRIORITY_MAX
## Changement de case : la main s'abaisse puis remonte (s), le nouveau bloc
## arrive au plus bas.
const FP_ARMS_SWITCH_TIME := 0.15
## Outil montré dans la main pendant qu'il sert (hache, pioche) : le bloc tenu
## s'efface et l'outil arrive (s) ; il reste un instant après le geste (s), plus
## que BLOCK_ACTION_REPEAT : clic maintenu, il ne quitte pas la main.
const FP_TOOL_SWITCH_TIME := 0.1
const FP_TOOL_LINGER := 0.35
## Bras dessiné (manche et main) : triangles au plus, avec l'outil du sac ; un bloc
## tenu s'y ajoute (MATTER_TRIANGLES_MAX).
const ARMS_MAX_TRIANGLES := 740
## Bras en vue subjective discret : au repos, bloc tenu, il couvre au plus
## cette part de l'écran (pixels, écran 16:9, focale du jeu, toutes carrures).
const FP_ARMS_MAX_SCREEN_SHARE := 0.022
## Lumière du bras en vue subjective : il ne reçoit pas les ombres (collé à
## l'œil, il serait dans celle de la tête du Passeur), il les imite. Si un
## bloc cache le soleil à l'œil (rayon vers le soleil d'au plus
## FP_ARMS_COVER_HEIGHT blocs), le soleil ne l'éclaire plus ; sous un toit,
## une voûte ou des feuilles (un bloc plein au-dessus de l'œil, au plus à
## FP_ARMS_COVER_HEIGHT blocs), l'ambiance du ciel baisse à
## FP_ARMS_COVER_SHADE. Relevé toutes les FP_ARMS_COVER_INTERVAL s, fondu à
## FP_ARMS_SHADE_SPEED (par seconde).
const FP_ARMS_COVER_HEIGHT := 24
const FP_ARMS_COVER_SHADE := 0.55
const FP_ARMS_COVER_INTERVAL := 0.25
const FP_ARMS_SHADE_SPEED := 4.0
## Pas (blocs) du rayon tiré de l'œil vers le soleil (Player.is_blocked_towards).
const FP_ARMS_RAY_STEP := 0.25

## Mode photo (P) : caméra libre autour du joueur, au plus à cette distance
## de l'œil (blocs), jamais dans un bloc plein ni de l'autre côté du terrain
## (rayon de l'œil à la caméra), à au moins PHOTO_WALL_MARGIN d'un bloc.
const PHOTO_MAX_DISTANCE := 16.0
const PHOTO_WALL_MARGIN := 0.2
## Vitesse de la caméra libre (blocs/s).
const PHOTO_MOVE_SPEED := 5.0
## Focale (champ vertical, degrés) réglée à la molette, par pas.
const PHOTO_FOV_MIN := 30.0
const PHOTO_FOV_MAX := 100.0
const PHOTO_FOV_STEP := 5.0
## Dossier des photos (PNG « waystone_AAAA-MM-JJ_HH-MM-SS.png »), créé au
## besoin ; flash blanc après une photo (s).
const PHOTO_DIR := "user://photos"
const PHOTO_FLASH_TIME := 0.3

# --- Arrivée (client/arrival_veil.gd) ----------------------------------------------
## Le rivage qui s'y peint : sa taille, et de combien il monte au-dessus du milieu de
## l'écran pour laisser la place à la phrase (pixels).
const ARRIVAL_SKETCH_SIZE := Vector2(640.0, 300.0)
const ARRIVAL_SKETCH_UP := 34.0
## Images d'affilée où tout est là avant qu'il se lève ; durée du fondu (s).
const ARRIVAL_CALM_FRAMES := 10
const ARRIVAL_FADE := 0.7
## Secondes après que le sol est là où il se lève quoi qu'il manque.
const ARRIVAL_PATIENCE := 25.0
## Replacé (retour à la base) : le voile ne revient que si moins de cette part du
## pays est déjà montrée autour de la destination.
const ARRIVAL_SEEN_ENOUGH := 0.8
## Derrière le voile : carrés du relief calculés à la fois, mis en place par image.
const ARRIVAL_JOBS := 16
const ARRIVAL_PER_FRAME := 24

# --- Image : l'essai avant de jouer, la fluidité en jeu (client/image/) ---------------
## Lancement : refaire l'essai et tenir le compte rendu (ImageReport).
const IMAGE_REPORT_ARG := "--mesure"
## Version de l'essai : à augmenter quand sa scène, ses réglages ou son choix
## changent ; chacun le refait alors une fois.
const IMAGE_TRIAL_VERSION := 3
## Essais gardés dans le profil, un par couple carte graphique et écran.
const IMAGE_TRIALS_KEPT := 4
## Fois où un essai se fait de lui-même, chacune à un lancement différent, quand
## il a dû alléger quelque chose : un ordinateur occupé ou déjà chaud peut faire
## croire à une carte lente, rien ne fait croire à une carte rapide. On garde le
## meilleur.
const IMAGE_TRIAL_PASSES := 2
## Scène de l'essai : toujours le même monde (jamais créé ni sauvegardé), l'œil et
## ce qu'il regarde (y : au-dessus du sol montré), le champ (degrés), l'heure.
const IMAGE_TRIAL_SEED := 183137
const IMAGE_TRIAL_EYE := Vector3(780.5, 1.9, 1119.5)
const IMAGE_TRIAL_LOOK := Vector3(772.5, 1.5, 1106.0)
const IMAGE_TRIAL_FOV := 80.0
const IMAGE_TRIAL_TIME := 0.69
## Durées (s) : l'essai entier au plus ; la scène a ce temps-là pour se bâtir ;
## une mesure ; la même en chauffant avant (tampons neufs, programmes préparés).
const IMAGE_TRIAL_TIMEOUT := 18.0
const IMAGE_TRIAL_BUILD_TIME := 10.0
const IMAGE_TRIAL_SAMPLE_TIME := 1.1
const IMAGE_TRIAL_WARM_TIME := 0.35
const IMAGE_TRIAL_WARM_FRAMES := 6
const IMAGE_TRIAL_SAMPLE_FRAMES := 5
## Images d'une mesure (et de sa chauffe) quand chacune prend plus de ce temps
## (ms) : la réponse est évidente, inutile de faire attendre.
const IMAGE_TRIAL_LEAST_FRAMES := 3
const IMAGE_TRIAL_LONG_FRAME := 100.0
## La chauffe dure tant que la dernière image prend ce facteur de plus que la plus
## courte : la carte prépare encore ses programmes.
const IMAGE_TRIAL_WARM_CALM := 1.5
## Secondes où l'essai montre ce qu'il a trouvé (une touche suffit pour passer).
const IMAGE_TRIAL_RESULT_TIME := 4.0
## Définitions mesurées : deux suffisent à séparer la part fixe d'une image de la
## part par point.
const IMAGE_TRIAL_SCALES: Array[float] = [1.0, 0.5]
## Définitions du monde (part du côté de la fenêtre), de la pleine à la plus
## basse. L'interface est toujours à pleine définition.
const IMAGE_SCALES: Array[float] = [1.0, 0.85, 0.77, 0.67, 0.59, 0.5]
## Lignes du monde sous lesquelles l'automatique ne descend pas, bornées entre
## ces deux définitions : un écran Retina a plus de points à céder qu'un autre.
const IMAGE_FLOOR_LINES := 800.0
const IMAGE_FLOOR_MIN := 0.5
const IMAGE_FLOOR_MAX := 0.77
## Images par seconde : plafonds proposés (0 : celles de l'écran), le premier choix.
const IMAGE_CAPS: Array[int] = [30, 60, 120, 0]
const IMAGE_CAP_DEFAULT := 60
## Part du temps d'une image que l'essai s'autorise. Il mesure un ordinateur
## encore frais, à pleine vitesse, sans bêtes ni amis : le reste est la marge
## pour la chaleur et pour ce qui vit dans une vraie partie.
const IMAGE_BUDGET_SHARE := 0.6
## « Moyenne » allégée ne se mesure que si la pleine, au plancher de la définition,
## ne dépasse pas ce facteur du temps voulu : au-delà, elle ne tiendrait pas non plus.
const IMAGE_LIGHT_REACH := 2.0
## Baisser la définition vaut la peine si l'image y gagne au moins cette part de
## son temps : la même règle pour l'essai (ImageChoice) et en jeu (ImagePacer).
const IMAGE_LEAST_GAIN := 0.06
## La même pour le processeur, et ce que l'essai ajoute quand sa scène n'a pas eu
## le temps d'être entière.
const IMAGE_CPU_SHARE := 0.55
const IMAGE_UNFINISHED_FACTOR := 1.25
## Un temps de carte graphique est tenu pour faux si, avec celui du processeur, il
## explique moins que cette part d'images que la définition allonge d'autant ;
## écart toléré autour du temps de l'écran (ImageChoice.model).
const IMAGE_ODD_SHARE := 0.5
const IMAGE_ODD_GROWTH := 1.15
const IMAGE_SCREEN_MARGIN := 0.04
## « Haute » d'elle-même seulement si « moyenne » ne prend, à pleine définition,
## que cette part du temps d'une image.
const IMAGE_HIGH_SHARE := 0.22
## En jeu (ImagePacer) : secondes laissées à un monde qui s'ouvre. Puis une
## fenêtre d'une seconde est lente quand ses images durent ce facteur de plus que
## prévu (calme en dessous de l'autre), les plus longues écartées ; ou quand une
## part d'entre elles est manquée (une image manquée : ce facteur de plus que prévu).
const PACER_SETTLE := 8.0
const PACER_WINDOW := 1.0
const PACER_SLOW := 1.12
const PACER_CALM := 1.05
const PACER_FAR := 1.6 # très en retard : plusieurs crans d'un coup
const PACER_OUTLIERS := 0.15
const PACER_LATE := 0.1
const PACER_LATE_FRAME := 1.5
## Secondes lentes avant de baisser, délai après un changement, calme demandé
## avant de remonter, doublé à chaque remontée manquée jusqu'au plafond ; une
## remontée est manquée si l'on ralentit dans ce délai-là.
const PACER_SLOW_TIME := 4.0
const PACER_HOLD := 4.0
const PACER_CALM_TIME := 45.0
const PACER_CALM_MAX := 900.0
const PACER_RAISE_TRIAL := 60.0
## Tout en bas et toujours en retard : la définition de départ est rendue pendant
## la preuve (secondes ; sa première fenêtre ne compte pas), et l'on compare, au
## même endroit, l'une juste après l'autre. Si baisser ne fait rien gagner
## (IMAGE_LEAST_GAIN), elle reste rendue. Repos avant de refaire la preuve, doublé
## à chaque fois jusqu'au plafond.
const PACER_PROOF_TIME := 3.0
const PACER_REST := 300.0
const PACER_REST_MAX := 2400.0
## Le processeur ou la carte graphique est en cause s'il prend cette part de
## l'image ; part du temps prévu visée après une baisse, et permise avant une
## remontée (au-dessus du départ de l'essai : IMAGE_BUDGET_SHARE, sa marge).
const PACER_SHARE := 0.7
const PACER_GPU_TARGET := 0.85
const PACER_GPU_RAISE := 0.8
## Une carte à l'aise ralentit d'elle-même et annonce un temps plus long. Quand ce
## temps refuse la remontée mais que le calme dure ce facteur de l'attente, on
## essaie quand même, jusqu'au départ de l'essai, jamais au-dessus.
const PACER_DOUBT := 4.0
## Secondes de retard que la définition ne peut plus rattraper (moins celles de
## calme) avant de prendre une qualité plus légère au prochain monde ouvert.
const PACER_HEAVY_TIME := 30.0
## Secondes entre deux regards à l'écran : sa cadence peut changer sans que la
## fenêtre bouge (économie d'énergie, autre écran).
const IMAGE_SCREEN_POLL := 1.0
## Rang de passage des sondes d'ImageClock : avant et après tout le reste.
const IMAGE_CLOCK_PRIORITY := 1 << 30
## Compte rendu (--mesure) : fichier de cet ordinateur, secondes entre deux
## lignes, premières secondes d'un monde laissées de côté, lignes comparées au
## début et à la fin, lignes gardées, écart qui compte.
const IMAGE_REPORT_FILE := "user://mesure.txt"
const IMAGE_REPORT_STEP := 10.0
const IMAGE_REPORT_SETTLE := 20.0
const IMAGE_REPORT_ENDS := 6
const IMAGE_REPORT_ROWS_MAX := 2160
const IMAGE_REPORT_RISE := 1.15
const IMAGE_REPORT_SAME := 0.05 # « le même temps » : pas plus d'écart que cela
const IMAGE_REPORT_LEAST_MS := 1.0 # et un écart de moins que cela n'accuse personne, quelle que soit sa part
const IMAGE_REPORT_FEW := 20 # images d'une mesure : en dessous, le hasard y pèse
const IMAGE_REPORT_FALL := 0.95 # images par seconde, fin sur début : en dessous, ça ralentit

# --- Pseudos -----------------------------------------------------------------
const NICKNAME_MIN_LENGTH := 2
const NICKNAME_MAX_LENGTH := 16
const DEFAULT_NICKNAME := "Voyageur"

# --- Empreinte du relief (déterminisme Mac / Linux) ------------------------------
## Nombre de colonnes échantillonnées sur chaque axe du monde.
const FINGERPRINT_GRID := 48

# --- Sauvegarde --------------------------------------------------------------

## Dossier des sauvegardes. user:// car res:// est en lecture seule une fois
## le jeu exporté. Sur Mac : ~/Library/Application Support/Godot/app_userdata/Waystone/saves
const SAVES_DIR := "user://saves"
const DEFAULT_WORLD_NAME := "Mon archipel"
## Mondes des outils et des tests : jamais proposés dans le menu.
const TOOL_WORLD_PREFIX := "__"

# --- Mondes rangés : écrire sans perdre, un seul jeu à la fois, copies, corbeille ----

## Dossiers à côté de saves/, jamais dedans : une version plus ancienne du jeu n'y
## verrait que des mondes (WorldShelf, WorldBackups).
const COPIES_FOLDER := "copies"
const TRASH_FOLDER := "corbeille"
const YARD_FOLDER := "chantier"
## Un antivirus, l'Explorateur ou une synchronisation tient parfois un fichier un court
## moment : essais, et attente entre deux (ms) pour poser un fichier, puis pour en ouvrir
## un ou déplacer un dossier.
const FILE_TRIES := 10
const FILE_RETRY_MS := 10
const DIR_RETRY_MS := 100
## Un seul jeu par monde (WorldHold), en ms : attente d'une fiche qui s'écrit ; d'un jeu
## qui ne répond pas (au clic, puis dans la liste) ; entre deux regards du témoin ; d'un
## visiteur muet. Prises tentées avant de renoncer. Prendre de force laisse au jeu figé le
## temps de finir son fichier ; un monde disparu si longtemps est perdu pour ce jeu.
const HOLD_NOTE_WAIT_MS := 2000
const HOLD_ANSWER_WAIT_MS := 4000
const HOLD_LOOK_WAIT_MS := 150
const HOLD_TICK_MS := 50
const HOLD_GUEST_MS := 3000
const HOLD_TRIES := 40
const HOLD_FORCED_WAIT_MS := 300
const HOLD_GONE_MS := 5000
## Le jeu vérifie que le monde est toujours à lui toutes les tant de secondes ; un
## world.json changé par un autre se relit tant de fois, à tant de ms, avant d'y croire.
const HOLD_CHECK_INTERVAL := 1.0
const HOLD_DOUBT_READS := 3
const HOLD_DOUBT_MS := 50
## Copies de secours (WorldBackups) : une toutes les tant de secondes de jeu ; restent
## les dernières, la première de chacun des derniers jours et des dernières semaines où
## l'on a joué, et les dernières d'avant une nouvelle version du jeu. Pas de copie s'il
## resterait moins de place (octets) sur le disque. Un « .tmp » plus vieux que cela
## (secondes) est celui d'un jeu arrêté.
const BACKUP_INTERVAL := 1800.0
const BACKUP_RECENT := 5
const BACKUP_DAYS := 7
const BACKUP_WEEKS := 4
const BACKUP_VERSIONS := 3
const BACKUP_SPACE_KEPT := 100_000_000
const BACKUP_TMP_AGE := 3600
## Un système met jusqu'à une minute à poser sur le disque ce qu'on écrit. Après tant de
## secondes de jeu, le monde remis par un retour en arrière y est (WorldShelf.live_in).
const BACKUP_LANDED_AFTER := 90.0
## Un fichier inconnu, dans le dossier d'un monde, plus gros que cela (octets) n'entre pas
## dans ses copies : elles se préparent en mémoire.
const BACKUP_FILE_MAX := 256_000_000
## Un enregistrement raté se redit toutes les tant de secondes.
const SAVE_FAILED_REMINDER := 120.0
## Longueur du nom d'un monde neuf ou renommé (un nom d'avant, plus long, reste).
const WORLD_NAME_MAX := 32
## Moins de place que cela (octets) : un fichier refusé l'est faute de place.
const DISK_FULL_LEFT := 1_000_000

# --- Passages (docs/plan_jalon11.md §4.2) ------------------------------------

## Entre deux déplacements demandés par un joueur (H, pierre de passage, voyage), une
## seconde : un second appui ne le renvoie pas d'où il vient. Muette.
const MOVE_REST := 1.0
## Écart (blocs) entre le sol montré et la grille là où un passage pose le joueur, s'il y a le
## choix : un demi-bloc, l'ordinaire d'un terrain plat.
const PASSAGE_FLOOR_GAP := 0.5
## On arrive à tant de colonnes du pied d'une pierre de chemin, s'il y a la place : contre
## elle, on n'aurait que de la roche sous les yeux.
const PASSAGE_STAND_BACK := 3
## Un lieu à moins de cela (blocs, à plat) est « tout près ».
const PASSAGE_CLOSE_BY := 20.0
## Barques à flot dans une vasque, une par lieu où elle mène ; et durée (s) d'une barque qui
## s'éloigne ou qui revient.
const PASSAGE_BOATS_MAX := 5
const PASSAGE_BOAT_SECONDS := 1.2
## Un autre joueur a pris un passage quand il saute d'à moins de PASSAGE_JUMP_FROM blocs d'une
## vasque à moins de PASSAGE_JUMP_TO d'une autre.
const PASSAGE_JUMP_FROM := 8.0
const PASSAGE_JUMP_TO := 4.0

# --- Grandes créatures (docs/plan_creatures.md) --------------------------------

## Sel de leurs tirages (WorldShape.derive_seed). Aucun bloc n'en dépend.
const GREAT_SALT := 19
## Nid du dragon (blocs) : demi-largeur du corps endormi, hauteur où l'on cherche à le
## voir, dénivelé permis dessous (puis en repli), distance sans aucun tronc, pas de la
## recherche, distances à sa pierre (la plus loin en repli) et à l'arrivée.
const GREAT_NEST_HALF := 6
const GREAT_NEST_TOP := 3.5
const GREAT_NEST_DROP := 4
const GREAT_NEST_DROP_MOST := 5
const GREAT_NEST_CLEAR := 9
## Blocs pris là où il se couche, au-delà desquels il va ailleurs ; un seul posé suffit.
const GREAT_NEST_DUG := 8
const GREAT_NEST_STEP := 8
const GREAT_NEST_NEAR := 72.0
const GREAT_NEST_FAR := 160
const GREAT_NEST_FAR_MOST := 240
const GREAT_NEST_SPAWN_CLEARANCE := 150.0
## Devant sa pierre : où se tient qui regarde, à quelle distance il se pose, sinon à
## quelle hauteur et à quelle distance il plane. Directions essayées sur un tour.
const GREAT_WATCH_STEP := 2.0
const GREAT_PERCH_NEAR := 14
const GREAT_PERCH_FAR := 40
const GREAT_PERCH_STEP := 3
const GREAT_PERCH_HALF := 5
## Sa tête levée, une fois posé : devant lui, et au-dessus du sol.
const GREAT_HEAD_AHEAD := 6.0
const GREAT_HEAD_HIGH := 5.5
const GREAT_HOVER_LOW := 6
const GREAT_HOVER_HIGH := 18
const GREAT_HOVER_AWAY := 12.0
const GREAT_STAGE_SIDES := 16
## Tortue-île : profondeur d'eau sous elle, demi-longueur, distance gardée aux bases et
## aux rives, pas du balayage et du contrôle de sa boucle, essais, et distance où une
## terre se voit de son mouillage.
const GREAT_TURTLE_DEPTH := 10
const GREAT_TURTLE_HALF := 12
const GREAT_TURTLE_ROOM := 24
const GREAT_LOOP_CELL := 16
const GREAT_LOOP_CHECK := 4
const GREAT_LOOP_TRIES := 60
const GREAT_SHORE_FAR := 88
## raft_id de qui est sur le dos de la tortue-île ; -1 est réservé au dragon.
const ABOARD_TURTLE := -2
## Quelqu'un à tant de blocs : elle nage pour lui ; sans personne depuis tant de secondes,
## elle s'arrête et se rendort.
const GREAT_TURTLE_WITH := 160.0
const GREAT_TURTLE_ALONE := 20.0
## Sa route se prépare quand on approche d'elle endormie ; de plus près, elle lève la tête
## pour qui la connaît.
const GREAT_TURTLE_PLAN := 300.0
const GREAT_TURTLE_KNOWN := 48.0
## Secondes : l'eau frémit puis la tête sort ; sa page vient, même à qui n'a pas regardé la
## tête ; de l'arrêt à pleine allure ; sa nageoire sort ou rentre. Posée, elle porte encore,
## quand elle rentre, jusqu'à cette part de sa course.
const GREAT_TURTLE_HEAD := 9.0
const GREAT_TURTLE_LOOK := 20.0
const GREAT_TURTLE_PACE := 8.0
const GREAT_TURTLE_QUAY := 4.0
const GREAT_TURTLE_BEARS := 0.5
## Blocs pour voir un radeau, le dire, s'arrêter, et un demi de marge.
const GREAT_TURTLE_BRAKE := 6.0
## Elle attend qui est à NEAR blocs, pas dessus, jusqu'à ce qu'il soit à FORGETS ; STAYS
## secondes par personne au plus, refaites par RESTED secondes sur son dos.
const GREAT_TURTLE_NEAR := 24.0
const GREAT_TURTLE_FORGETS := 48.0
const GREAT_TURTLE_STAYS := 120.0
const GREAT_TURTLE_RESTED := 60.0
## Secondes : sur elle, hors de la nageoire, avant d'être tenu pour monté ; pour rejoindre le
## radeau que l'on a appelé de son dos.
const GREAT_TURTLE_SURE := 2.0
const GREAT_TURTLE_CALLED := 30.0
## Sa route : demi-côté libre autour d'elle tout près de son départ (GREAT_TURTLE_ROOM plus
## loin), jusqu'où elle regarde devant, la plus courte, points du tour sautés d'un coup.
const GREAT_TURTLE_BERTH := 14
const GREAT_TURTLE_AHEAD := 64.0
const GREAT_TURTLE_LEAST := 32.0
const GREAT_TURTLE_ROPE := 10
## Secondes : devant un radeau coincé ; entre deux recherches quand tout est fermé.
const GREAT_TURTLE_WAITS := 10.0
const GREAT_TURTLE_AGAIN := 60.0
## Elle pivote sur place (rad/s) ; elle écarte un radeau (blocs/s) ; tout changement est dit
## tant de secondes avant de commencer, et s'oublie tant de secondes après.
const GREAT_TURTLE_PIVOT := 0.08
const GREAT_TURTLE_PUSH := 1.5
const GREAT_TURTLE_TOLD := 1.0
const GREAT_TURTLE_PAST := 3.0
## Changements d'allure lus au plus dans une route reçue (TurtleWay).
const GREAT_TURTLE_BEATS_MAX := 32
const GREAT_CONTENT_PATH := "res://content/waystone/great_beasts.json"
## Ce que great_beasts.json ne dit pas d'une créature.
const GREAT_DEFAULTS := {"speed": 1.0, "turn": 0.0, "seen": 200.0}
const GREAT_ROUTE_POINTS_MAX := 512
## On ne creuse pas à moins de tant de blocs sous un corps posé.
const GREAT_KEEP_BELOW := 3
## Les pieds à plus de tant de blocs sous son dos, on est dans son corps, pas dessus.
const GREAT_INSIDE := 0.3
## Réveil du dragon : de combien il s'élève au moins au-dessus de son nid, distance au
## sol en vol, rayon de son tour autour de la pierre.
const GREAT_WAKE_RISE := 16.0
const GREAT_WAKE_RISE_MOST := 52.0
const GREAT_WAKE_CLEAR := 9.0
const GREAT_WAKE_TOUR := 40.0
## Il fait jour pour lui entre ces deux parts du jour (6 h 30 à 17 h 30).
const GREAT_DAY_FROM := 6.5 / 24.0
const GREAT_DAY_TO := 17.5 / 24.0
## À cette distance de sa pierre rallumée, un joueur le réveille ; à celle-ci, on l'entend
## remuer ; de celle-ci, il voit les gens et les regarde.
const GREAT_WAKE_DISTANCE := 48.0
const GREAT_HEARD_DISTANCE := 96.0
const GREAT_LOOK_DISTANCE := 64.0
## Il attend au plus ce temps qu'on se tourne vers lui, au moins celui-là une fois posé ;
## on le regarde quand il est à moins de cet angle du milieu de l'écran.
const GREAT_OPEN_WAIT := 9.0
const GREAT_OPEN_LEAST := 1.8
const GREAT_OPEN_ANGLE := 0.75
## Secondes entre deux regards du serveur ; place gardée autour de chacun quand il se pose.
const GREAT_CHECK := 0.25
const GREAT_PERCH_PEOPLE := 14.0
## Jours sans personne, pierre rallumée, au bout desquels il se réveille seul.
const GREAT_ALONE_DAYS := 3
## Ses vols, une fois éveillé. Sa ronde de l'après-midi : entre ces deux parts du jour
## (12 h 30 à 15 h 30), GREAT_ROUND_MOST secondes au plus, pas la peine à moins de
## GREAT_ROUND_LEAST ; sans première ombre à donner, un jour sur GREAT_ROUND_EVERY.
const GREAT_ROUND_FROM := 12.5 / 24.0
const GREAT_ROUND_TO := 15.5 / 24.0
const GREAT_ROUND_MOST := 150.0
const GREAT_ROUND_LEAST := 60.0
const GREAT_ROUND_EVERY := 2
## Blocs au-dessus du sol, et au moins au-dessus de ce qui est bâti ; pentes de son chemin,
## en route et près de là où il est couché.
const GREAT_ROUND_HIGH := 60.0
const GREAT_ROUND_OVER := 20.0
const GREAT_ROUND_SLOPE := 0.25
const GREAT_ROUND_CLIMB := 0.5
## Sa promenade à lui : rayon du rond, étapes, et de combien il s'en écarte pour une crête.
const GREAT_ROUND_RING := 170.0
const GREAT_ROUND_STOPS := 6
const GREAT_ROUND_SEEK := 36.0
## L'ombre est sur quelqu'un quand elle tombe à cette distance ; nombre d'essais, s'il est
## à l'abri ; il corrige son chemin si celui qu'il cherche a bougé de tant (blocs, ou part
## du chemin qui reste), une fois par GREAT_AIM_EVERY secondes.
const GREAT_SHADOW_NEAR := 8.0
const GREAT_SHADOW_TRIES := 3
const GREAT_AIM_SLACK := 2.5
const GREAT_AIM_PART := 0.1
const GREAT_AIM_EVERY := 1.0
## Le soir, il va dormir près d'une pierre rallumée (17 h 30 à 20 h), et rentre au matin.
const GREAT_PERCH_FROM := 17.5 / 24.0
const GREAT_PERCH_TO := 20.0 / 24.0
## Une base à cette distance de son nid : éveillé, il en change.
const GREAT_NEST_BASE := 48
## Le géant de mousse marche d'un coin de cellule d'arbre au suivant (TREE_CELL), un pas par
## GREAT_GIANT_STEP secondes. Demi-largeur d'un pied, dénivelé sous lui et entre deux pas,
## ce qui peut flotter ; ce que coûtent un virage et un tronc tout près, comptés en pas, et coins regardés au plus.
const GREAT_GIANT_STEP := 6.0
const GREAT_GIANT_FOOT := 0.83
const GREAT_GIANT_UNEVEN := 1.0
const GREAT_GIANT_RISE := 4.0
const GREAT_GIANT_FLOAT := 0.27
const GREAT_GIANT_TURN := 1.6
const GREAT_GIANT_TIGHT := 0.4
const GREAT_GIANT_LOOKS := 4000
## Le géant, ses nuits : une sur GREAT_GIANT_EVERY, et la première de chacun en forêt (ou à
## GREAT_GIANT_FOREST blocs d'elle ; essayée GREAT_GIANT_TRIES fois) ; il part après FROM,
## s'assied à SIT (phases du jour), et ne part pas s'il lui reste moins de LEAST secondes.
const GREAT_GIANT_EVERY := 3
const GREAT_GIANT_FOREST := 30
const GREAT_GIANT_TRIES := 3
const GREAT_GIANT_FROM := 0.80
const GREAT_GIANT_SIT := 0.235
const GREAT_GIANT_LEAST := 180.0
const GREAT_GIANT_RETRY := 10.0
## Recherches sans chemin pour quelqu'un, une même nuit, avant de ne plus chercher là où il est.
const GREAT_GIANT_SEARCHES := 3
## D'où il part et où il passe (blocs, autour de celui qu'il vient voir).
const GREAT_GIANT_AWAY_LEAST := 100.0
const GREAT_GIANT_AWAY_MOST := 140.0
const GREAT_GIANT_PASS_LEAST := 30.0
const GREAT_GIANT_PASS_CLOSE := 16.0 # blocs : là où les arbres le cacheraient de plus loin
const GREAT_GIANT_PASS_MOST := 60.0
## Quelqu'un d'immobile (moins de STILL_SPEED) depuis STILL secondes à GREAT_GIANT_NEAR
## blocs : il s'arrête et se penche WELCOME secondes ; ensuite il ne s'arrête plus pour les
## mêmes avant AGAIN secondes. Personne à LEFT blocs depuis un moment : il repart.
const GREAT_GIANT_NEAR := 12.0
## Seulement qui serait alors devant lui, à FACES radians de son cap au plus : son buste et sa
## tête se tournent jusque-là. Il s'approche tant qu'il en reste à CLOSE blocs ; à moins de
## BENEATH, on est entre ses pieds, et ses mains seraient derrière nous.
const GREAT_GIANT_FACES := 1.25
const GREAT_GIANT_CLOSE := 6.0
const GREAT_GIANT_BENEATH := 4.0
const GREAT_GIANT_STILL := 4.0
const GREAT_GIANT_SOON := 1.0 # secondes sans bouger qui suffisent, s'il allait passer cette personne
const GREAT_GIANT_STILL_SPEED := 1.0
const GREAT_GIANT_WELCOME := 120.0
const GREAT_GIANT_AGAIN := 90.0
const GREAT_GIANT_LEFT := 24.0
## Quelqu'un à UNDER blocs de là où son pied va se poser : il le garde en l'air, PATIENT
## secondes au plus, et STILL si cette personne ne bouge pas.
const GREAT_GIANT_UNDER := 2.0
const GREAT_GIANT_SEAT_ROOM := 6 # blocs autour de lui sans rien de bâti : sa butte (GiantMesh.MOUND)
const GREAT_GIANT_SEAT_CLEAR := 8.0 # blocs : il ne s'assied pas si près de quelqu'un
const GREAT_GIANT_SEAT_LOOKS := 16 # pas où il regarde s'il peut s'asseoir
const GREAT_GIANT_PATIENT := 30.0
## On le voit entre les arbres à SEEN blocs ; sa page s'écrit quand on le regarde à MET blocs
## ou moins, sinon quand il s'éloigne. Assis, il reste tant que quelqu'un est à STAYS blocs.
const GREAT_GIANT_SEEN := 64.0
const GREAT_GIANT_MET := 40.0
const GREAT_GIANT_HEARD := 80.0
const GREAT_GIANT_STAYS := 200.0
## Leur horloge : rappel du serveur (secondes), vitesses de celle d'un joueur qui la
## rejoint, écart (secondes) au-delà duquel elle saute.
const GREAT_CLOCK_INTERVAL := 5.0
const GREAT_CLOCK_SLOW := 0.9
const GREAT_CLOCK_FAST := 1.1
const GREAT_CLOCK_JUMP := 5.0
## Format de great_beasts.json (sauvegarde), et ce qu'un joueur peut leur demander.
const GREAT_SAVE_FORMAT := 1
const GREAT_REQUESTS: Array[String] = ["greet", "mount", "point", "leave"]


# --- Son (jalon 12) : client seul, aucune règle de jeu n'en dépend ---------------------

## Pas de celui qui marche, et de celui qui court (blocs entre deux pas à l'oreille), et
## brasses : un pied sur deux, une brasse sur deux de ce qu'on lui voit faire. Tous, cela
## ferait plus de quatre pas par seconde.
const SOUND_STEP_WALK := AVATAR_STRIDE_WALK
const SOUND_STEP_RUN := AVATAR_STRIDE_RUN
const SOUND_STROKE := AVATAR_STRIDE_SWIM * 2.0
## Pas entendus autour de soi (blocs) : autres joueurs.
const SOUND_STEP_DISTANCE := 18.0
## Vitesse de chute (blocs/s) à partir de laquelle se poser s'entend, et tomber à l'eau
## éclabousse.
const SOUND_LAND_SPEED := 4.0
const SOUND_SPLASH_SPEED := 5.0
## Le même son au même endroit ne se redit pas avant (ms) : un bouton gardé, un écho.
const SOUND_SAME_MS := 45
## Fondu des ambiances (secondes pour l'essentiel du chemin).
const SOUND_BED_FADE := 2.5
## Jusqu'où l'on cherche la mer autour de soi (blocs).
const SOUND_SHORE_DISTANCE := 40.0
## Feux de camp entendus à la fois, et leur portée.
const SOUND_FIRES_MAX := 3
const SOUND_FIRE_DISTANCE := 20
## Pierres de chemin entendues à la fois ; une pierre rallumée s'entend jusque-là, une
## endormie jusqu'où l'on peut la trouver (WAYSTONE_FOUND_DISTANCE).
const SOUND_STONES_MAX := 3
const SOUND_STONE_DISTANCE := 44.0
## Ce que chaque pierre rallumée du monde ajoute à toutes (dB au plus, et combien il en
## faut pour l'essentiel).
const SOUND_STONE_GROWTH_DB := 4.0
const SOUND_STONE_GROWTH_COUNT := 8.0
## Bêtes : secondes entre deux appels d'une même bête (de, à), et entre deux appels de
## tout le voisinage.
const SOUND_VOICE_EVERY := Vector2(35.0, 90.0)
const SOUND_VOICE_GAP := 9.0
## Un arbre qui tombe touche le sol après (secondes, voir ArbreChute).
const SOUND_TREE_LANDS := 1.8
