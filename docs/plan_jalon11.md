# Plan du jalon 11 — transports avancés

Statut : proposition, à relire avant de construire. Rien n'est codé. Base de lecture : copie
figée du dépôt, jalon 10 aux étapes 1 et 2 sur 12. Le reste du jalon 10 (bêtes simulées, objets
hors blocs, corps, outils) est considéré comme construit d'après `docs/plan_jalon10.md`.

- Aucun jeu, test ni capture n'a été lancé pour écrire ce plan : les chiffres de coût sont des
  **calculs**, à confirmer par les bancs prévus au §5.
- « j » est la même unité d'effort que dans les plans précédents (le jalon 10 en compte 20,5).
  Elle sert à comparer, ce n'est pas une promesse de date.
- Les numéros de protocole sont **relatifs** (« +1 ») : l'ordre des jalons peut changer.
- Le symbole ★ marque le choix retenu si personne ne tranche.
- Ce que plusieurs jalons partagent (ids de blocs, sels, accueil, options du monde, questions avant
  d'entrer) est décidé une seule fois, dans `ordonnancement.md` (§3) ; ce plan y renvoie.

## Résumé et découpage

Cinq lots, livrables séparément. Chacun laisse le jeu complet et jouable.

| Lot | Contenu | Effort | Dépend de |
|---|---|---|---|
| **11a** Le radeau devient une maison | sauvegardes sûres, radeau à structure variable, construire à bord, vivre à bord, vent et voile | 8,75 j | a0 et a1 : de rien ; a2 : jalon 10 étape 6, puis le socle commun ; a3 : étapes 5 et 7 ; a4 : étapes 3 et 6 |
| **11b** Les passages | pierre de passage entre ses bases ; voyage entre pierres rallumées (option de l'hôte) | 3,5 j | jalon 10 étapes 3, 5 et 6, puis le socle commun |
| **11c** En main et sur soi | objets dans la barre, objet vu en main par tous, équipement porté | 5,25 j | jalon 10 étapes 5, 6, 7 et 10 |
| **11d** Le compagnon de route | une bête qui se laisse monter | 5,5 j | jalon 10 étapes 3, 4, 6, 8 et 9 |
| **11e** La montgolfière | voler avec le vent, à plusieurs | 4 j | 11a (a1 et a4) ; 11c conseillé |
| **Total** | | **27 j** | |

Ordre conseillé : 11a, 11b, 11c, 11d, 11e. C'est aussi l'ordre de sacrifice à l'envers : ce qui
vient en dernier se coupe en premier (§10).

## 1. But et ce que vit le joueur

### 1.1 But

Aujourd'hui, le radeau est une planche de 3 × 4 qui va à 5 blocs/s, et à pied on court à 7,5. Le
jalon 11 donne **trois façons différentes de voyager**, chacune avec son terrain et sa raison
d'être :

| Où | Transport | Ce qu'il apporte | Vitesse visée |
|---|---|---|---|
| Eau | radeau agrandi, puis à voile | sa maison avec soi, des passagers | 5 à la rame ; 6,5 à 10 à la voile |
| Terre | compagnon de route | franchir les plaines sans courir | 7 au trot, 10 au galop |
| Air | montgolfière | voir le monde d'en haut, passer les montagnes | 4 à 8, dans le sens du vent |

Le vol libre (18 blocs/s, *Balade*) reste le plus rapide. Aucun transport ne le dépasse ni ne le
remplace.

Et deux raccourcis, qui ne s'ouvrent qu'**après** avoir voyagé :

- la **pierre de passage**, entre des lieux où l'on s'est installé soi-même ;
- le **voyage entre pierres rallumées**, éteint par défaut, au choix de l'hôte.

### 1.2 Les piliers, et comment ce plan les respecte

| Pilier (`docs/cadrage.md`) | Conséquence ici |
|---|---|
| Chill avant tout | pas de carburant, pas de casse du radeau, pas de naufrage ; le vent n'est jamais une punition ; une bête ne meurt jamais |
| Liberté de s'installer | on peut vivre sur l'eau : cabane, lumière, établi, chez-soi à bord |
| Le voyage compte | un raccourci relie seulement des endroits où l'on est **déjà allé par ses propres moyens** |
| Ensemble ou seul | un grand radeau porte tout le monde ; les invités d'une base peuvent bâtir le radeau de leur hôte |

### 1.3 Seul

1. *Le premier soir.* Je pose le regard sur l'eau à côté du radeau, un contour s'allume, je
   clique : une planche de plus. Dix minutes après, j'ai une petite cabane avec un toit, une
   lanterne qui éclaire l'eau et un établi. Je pose une couchette, j'appuie sur E : « Ton
   chez-toi est maintenant à bord de ton radeau. »
2. *Quelques jours après.* Je reviens de la montagne avec trois toisons : une voile de laine sur le mât. Le vent souffle vers l'est : je file. Face au
   vent je vais moins vite, mais toujours plus vite qu'à la rame.
3. *Après l'embrasement de la Pierre-Mère.* La recette de la pierre de passage, grise depuis le
   début dans mon sac, s'allume. J'en pose une dans ma première base et une dans celle que j'ai
   bâtie à l'autre bout du monde. Les deux sont reliées.
4. *En plaine.* J'approche doucement un ambleur, je lui tends trois galettes. Il me suit. Je lui
   donne un nom. Sur la terre ferme, B l'appelle.
5. *Plus tard.* Une montgolfière. Je monte de quelques blocs pour attraper un vent qui va vers
   la montagne.

### 1.4 À plusieurs

- **Le radeau du groupe.** L'hôte nous a invités dans sa base : nous pouvons donc bâtir sur son
  radeau pendant qu'il tient la barre. Un visiteur, lui, peut monter, se promener et prendre la
  barre comme aujourd'hui, mais pas démonter la cabane.
- **On se voit faire.** L'autre tient vraiment une hache, une longue-vue ou une tourte. Sa
  lanterne de poche éclaire le chemin de tout le groupe.
- **On se rejoint.** La pierre de passage mène aussi aux bases où l'on est invité, une fois
  qu'on y est venu soi-même.
- **Quelqu'un se déconnecte à bord.** Il revient à bord, même si le radeau a traversé la mer
  entre-temps.

### 1.5 Commandes

| Touche | Aujourd'hui | Après le jalon 11 |
|---|---|---|
| B | appeler son radeau | selon ce qu'on vise : eau → radeau ; terre → compagnon (d3) |
| E | barre, totem, pierre | en plus : couchette, pierre de passage, monter ou descendre de sa bête |
| Clic gauche, clic droit | casser, poser dans le monde | pareil sur le radeau ; clic droit avec un objet en main : l'utiliser (manger, regarder au loin) |
| Espace, Ctrl | sauter, descendre | dans la nacelle : monter, descendre |

Aucune touche nouvelle : `project.godot` ne change pas (l'action de B garde son nom interne,
`summon_raft`). Toutes les aides passent par `KeyLabels`.

## 2. Ce que j'ai vérifié dans le code

### 2.1 Le radeau est figé à 3 × 4

- `vehicles/raft.gd:45` `make_structure()` remplit 3 × 4 planches ; `:54` `local_offset()`
  centre la structure en (−1,5 ; 0 ; −2) ; `:70` `footprint()` teste une grille de points au pas
  de 0,5 (63 points) ; `:87` `seat_local()` place le barreur à 1,2 derrière le centre ; `:99`
  `deck_contains()` ne connaît qu'un rectangle et **un seul niveau**. Toutes ces fonctions sont
  statiques et lisent `WS.RAFT_WIDTH` et `WS.RAFT_LENGTH` (`core/constants.gd:303-304`).
- `vehicles/block_structure.gd` sait déjà tenir des blocs quelconques (`set_block:12`), en faire
  un maillage (`build_mesh:40`, avec les matériaux de `BlockLibrary.get_structure_materials()`,
  `world/block_library.gd:236`) et des collisions (`build_collision_shapes:66`, **une boîte par
  bloc**). Il ne sait pas montrer un bloc inconnu.
- La hauteur de flottaison est 63,65 (`raft.gd:59`) : la rangée `k` de la structure touche donc
  les niveaux du monde `63 + k` et `64 + k`. Le dessus du pont est à 64,65.
- La rame est posée d'après `RAFT_LENGTH / 2 − RAFT_SEAT_BACK`
  (`client/avatar/passeur.gd:407-408`, testé `tests/run_tests.gd:4339`) : si le pont s'allonge
  vers l'arrière et que le siège ne recule pas, la rame traverse le plancher.

### 2.2 Le serveur et les radeaux

- `server/vehicle_manager.gd:223` `step()` : à chaque pas, un test de flottaison pour tourner et
  un pour avancer. `can_float_at:70` lit deux blocs par point.
- `:98` et `:211` : l'écart entre radeaux est un simple cercle de 5 blocs (`RAFT_MIN_SPACING`),
  faux dès que le pont grandit.
- `:184` `occupies_block()` ne protège que les niveaux 63 et 64 : on pourrait poser un bloc du
  monde au milieu d'une cabane.
- `:248-257` `to_save()` et `load_save()` : seuls `id`, `owner_key`, `owner_name`, `position`,
  `yaw` sont gardés. **Un champ inconnu est perdu.**
- `server/world_save.gd:375` `load_rafts()` rend `[]` si le fichier est illisible : les radeaux
  disparaissent, puis `save_all` (`server/game_server.gd:1367`) écrit la liste vide. **Défaut
  déjà présent aujourd'hui**, que ce jalon rendrait grave (on y perdrait une maison). Les bases
  ont déjà la bonne parade (`game_server.gd:101-106`, `_bases_unreadable`), mais `BaseData`
  (`server/base_manager.gd:12`) perd elle aussi les champs inconnus.
  **Corrigé à l'étape a0** : fichier illisible jamais réécrit (`GameServer._rafts_unreadable`),
  champs et entrées inconnus gardés pour les radeaux, les bases et le fichier des bases, et du
  JSON correct d'une autre forme (`WorldSave._load_shaped`) compte comme illisible.
- `game_server.gd:467-471` : l'état de **tous** les radeaux part à **tous** les joueurs dix fois
  par seconde, même s'ils ne bougent pas.
- `game_server.gd:429` `raft_position_valid()` accepte la position d'un passager dans le repère
  du radeau (`Raft.deck_contains`), et `server/server_player.gd:204` `horizontal_limited()` lève
  la bride de vitesse pour lui. **C'est déjà la bonne base pour tout véhicule** : `raft_id` peut
  désigner n'importe quelle structure mobile sans changer `report_position`.
- `deck_contains` tolère 0,3 bloc au-dessus du pont : un passager qui **saute** redevient « à
  pied » le temps du saut. Sans effet à 5 blocs/s ; à 10 blocs/s en *Voyage*, la bride (11
  blocs/s, `constants.gd:565`) le ferait prendre du retard.
- `game_server.gd:1085` `_support_at()` : dès qu'un rapport porte un `raft_id`, l'appui est **la
  hauteur des pieds**, quelle qu'elle soit, et la chute est comptée jusque-là (testé,
  `run_tests.gd:8338` : 12 blocs sur un pont, 2 crans). C'est juste tant que la tolérance est de
  0,3 bloc ; l'élargir raccourcirait les chutes (§4.1 g). Du toit d'une cabane au pont : 5 blocs,
  sous `BODY_FALL_SAFE` (6), donc sans effet.

### 2.3 Le client

- `client/block_interaction.gd:199` `_update_target()` vise le terrain seulement : les radeaux
  sont transparents pour la visée. `client/camera_rig.gd:367` `_ray_distance` les ignore aussi
  (la caméra à la troisième personne traverserait une cabane).
- `client/block_lights.gd` cherche les lumières dans `ChunkEdits` (`world/chunk_edits.gd:275`
  `find_lights_near`) : une lanterne posée à bord n'éclairerait pas. La réserve est de 12 lampes
  (`WS.MAX_BLOCK_LIGHTS`, `constants.gd:654`).
- `core/recipes.gd:103` `station_near()` lit aussi `ChunkEdits` : un établi à bord serait
  ignoré. Même chose côté serveur (`game_server.gd:905`).
- `client/map_view.gd:255` : les radeaux ne sont pas sur la carte.
- `client/player.gd:470` `nearest_raft()` : barre à 3,5 blocs **du centre** : trop court pour un
  pont de 12 blocs.

### 2.4 Barre, main, équipement

- `core/hotbar.gd:18` : `slots` est un `PackedInt32Array` ; `request_set_hotbar`
  (`game_server.gd:868`) et `request_hold` (`:791`) n'acceptent que des entiers ;
  `client/remote_player.gd:206` `is_valid_held` vérifie un id de bloc.
- **Bonne nouvelle** : la barre est sauvegardée par clé texte et garde les entrées qu'elle ne
  comprend pas (`hotbar.gd:84`, `:100`). Une clé d'objet y survit déjà.
- `client/avatar/passeur_mesh.gd:482` `held_mesh()` fait un petit cube du bloc, et les souvenirs
  (jalon 9) sont fondus dans les maillages de la tête et du tronc : c'est le modèle à suivre
  pour des bottes ou une lanterne de poche.
- `server_player.gd:126` `network_entry()` est un dictionnaire : on peut y ajouter des champs.
  `network_state()` (`:175`) part dix fois par seconde : je n'y ajoute rien.

### 2.5 Bêtes, règles, passages

- `content/waystone/animals.json` : la plus grande bête du jalon 10, le daguet moussu, fait 0,7
  × 1,45 × 1,5. Aucune ne peut porter un Passeur de 1,75. **Il faut une espèce nouvelle.**
- Plan du jalon 10 : l'état d'une bête a un bit réservé (§2.4) ; les bêtes ne vont jamais dans
  une base ni à bord (§4.6) ; `RAFT_SPEED` (5) est sous `ANIMAL_CALM_SPEED` (5,5) exprès, avec
  la consigne « si les radeaux accélèrent, mesurer la vitesse par rapport au radeau » (§3.2).
- La toison ne vient que de la chèvre des crêtes (montagne) : une par bête, par joueur et tous
  les deux jours, troupeaux de 2 à 5. **Un troupeau visité donne donc 2 à 5 toisons** : les
  recettes du §4 sont réglées là-dessus.
- `core/constants.gd:541` : `RULE_WAYSTONE_TRAVEL` est réservée sans valeur, et
  `tests/run_tests.gd:5980` vérifie qu'elle n'est dans aucun préréglage. L'étape b2 change ce
  test exprès.
- `server/world_save.gd:130` `settle_body_choice()` et `scenes/main.gd:155-168` : un choix de
  l'hôte sur un monde existant, posé au menu avant d'ouvrir. C'est le modèle pour l'option du
  voyage entre pierres.
- `game_server.gd:1011-1048` (`request_go_home`, `_send_home`) : une téléportation propre existe
  déjà (place libre cherchée, chute oubliée, barre lâchée).
- **Aucun coffre n'existe** dans le code (le cadrage en parle au §4). Il reste hors périmètre
  (§15).
- Sels de tirage déjà pris : 1 à 6, 10 à 14, 7001, 7013, 9173. Premier libre : 15.

### 2.6 Tests figés à surveiller

`tests/run_tests.gd` : 854 (nombre de blocs), 4089-4106 (bloc tenu), 4116-4135 (position sur le
radeau), 4339 (rame), 5935 et 12365 (règles envoyées), 5980 (règle réservée), 6109 (blocs
lumineux), 8338 (chute sur un pont), 9471-9534 (passager affiché), 10741-11018 (radeau : 12
blocs, dimensions, écart), 12060 (barre), 12990-13000 (`JournalKeeper.moved`, §4.6). Réseau : `tests/net_peer.gd` 268-297, 358-360, 525, 623-635, 1161-1189.
Captures : `tools/screenshot.gd` 529-574, 974-1022, 1475-1554, 1731-1748.

## 3. Approches comparées et choix

### 3.1 Agrandir le radeau

| Approche | Pour | Contre |
|---|---|---|
| A. Tailles toutes faites (petit, moyen, grand) achetées par recette | très simple, peu de tests | ce n'est pas bâtir ; rien d'une base mobile |
| **B. ★ Blocs posés à bord, dans une grille bornée, autour du pont d'origine** | on construit comme à terre ; `BlockStructure` est prêt ; bornes connues donc coût borné | visée, collisions et sauvegarde à étendre |
| C. Tout assemblage flottant devient un bateau | liberté totale | détection, équilibre, bateaux géants, coût non borné, vol de constructions |

Choix **B**. Grille : 9 de large, 12 de long, 6 de haut, 240 blocs au plus.

### 3.2 Avancer plus vite sur l'eau

| Approche | Pour | Contre |
|---|---|---|
| A. Voilier : un véhicule à part | silhouette nette | deux bateaux à entretenir ; on quitte sa maison pour aller vite |
| **B. ★ La voile est un bloc du radeau** | la maison navigue ; un seul système ; prépare le vent de la montgolfière | le radeau à voile n'est pas « un vrai voilier » |

Choix **B** : le « voilier » du cadrage est un radeau qui a une voile.

### 3.3 Sur terre : chariot ou monture

| Critère | Chariot | Monture comme véhicule du serveur | ★ Monture comme **état du joueur** |
|---|---|---|---|
| Relief en cubes | bloqué à chaque marche d'un bloc : il faut des routes | le serveur doit simuler la marche et les sauts | la physique du joueur sait déjà faire ; saut automatique d'une marche |
| Latence | visible (le barreur attend le serveur) | visible | aucune : le joueur se déplace comme à pied |
| Bride de *Voyage* (11 blocs/s) | à contourner | à contourner | 10 blocs/s : rien à changer |
| Réutilise le jalon 10 | non | en partie | oui : espèce, approche, présents, carnet |
| À plusieurs | deux places possibles | une place | une place |
| Risque | **élevé** | moyen | **modéré** |
| Effort estimé | ~8 j et des routes à inventer | ~7,5 j | **5,5 j** |

Choix : **la monture comme état du joueur**. Le chariot est écarté : dans un monde de cubes sans
routes, il serait coincé à la première marche. Il redeviendra intéressant si un jour le jeu a
des chemins et des coffres à transporter (§15).

### 3.4 Dans les airs : montgolfière ou voilier volant, ou rien

| Approche | Pour | Contre |
|---|---|---|
| **A. ★ Montgolfière portée par le vent** | originale, calme, à plusieurs ; on choisit son cap en changeant d'altitude ; reprend la structure mobile et le vent | chargement du terrain vu de haut, 4 j |
| B. Planeur porté sur le dos | léger | rend la marche inutile en *Voyage* ; affaiblit la peur du vide voulue au jalon 10 |
| C. Rien dans ce jalon | économise 4 j | le cadrage la promet |

Choix **A**, construite **en dernier** : c'est la première chose à couper.

### 3.5 Les raccourcis

| Approche | Pour | Contre |
|---|---|---|
| A. Voyage rapide depuis la carte, vers toute pierre rallumée | confortable | tue le pilier « le voyage compte » |
| **B. ★ Pierre de passage entre ses bases, et voyage de pierre à pierre en option éteinte** | on relie ce qu'on a bâti ; l'hôte décide du reste | deux petits systèmes |
| C. Un seul passage par joueur | très strict | frustrant avec trois bases |

Choix **B**. Dans les deux cas il faut **être devant une pierre** : jamais depuis la carte ni
depuis n'importe où. H (retour à la base) reste tel quel.

### 3.6 Où écrire les blocs du radeau

| Approche | Pour | Contre |
|---|---|---|
| A. Des champs de plus dans `rafts.json` | un seul fichier | une version plus ancienne du jeu lit le fichier, **jette les champs qu'elle ne connaît pas** (§2.2) et le réécrit : la cabane est perdue |
| **B. ★ Nouveau fichier `vehicles.json`, et `rafts.json` gardé comme ombre lisible par les anciennes versions** | rien n'est perdu dans un sens ni dans l'autre | une jointure à la lecture |
| C. Un fichier par véhicule | bien isolé | beaucoup de petits fichiers pour peu de données |

## 4. Architecture, règles, données, sauvegardes, réseau

### 4.0 Vocabulaire et clés

| Chose | Clé ou nom |
|---|---|
| Blocs nouveaux | `waystone:sail` (Voile), `waystone:bunk` (Couchette), `waystone:passage_stone` (Pierre de passage) |
| Objets nouveaux | `waystone:pocket_lantern`, `waystone:walking_boots`, `waystone:spyglass`, `waystone:balloon` |
| Emplacements d'équipement | `waystone:belt` (ceinture), `waystone:feet` (pieds) |
| Bête nouvelle | `waystone:ambler` (l'ambleur) |
| Règle du monde | `waystone:waystone_travel` (déjà réservée) |
| Sortes de véhicules | `waystone:raft`, `waystone:balloon` |
| Savoir-faire du carnet | `waystone:extend_raft`, `waystone:sail`, `waystone:bunk`, `waystone:pass_stone`, `waystone:ride`, `waystone:companion`, `waystone:balloon` |
| Statistiques | `waystone:by_mount`, `waystone:by_air` (en plus de `on_foot` et `by_raft`) |

Les trois blocs prennent les **premiers ids libres après ceux du jalon 10** (30 `sail`, 31 `bunk`,
32 `passage_stone`), à la fin de `Blocks.DEFS`, et sont ajoutés **ensemble, en un seul commit** du
socle commun (`ordonnancement.md` §4), même s'ils ne servent que plus tard : sans recette, personne
ne peut encore en avoir. Raison : `BlockTable.check` (`core/block_table.gd:21`)
refuse d'ouvrir un monde où un bloc connu a un autre id. Deux branches qui prendraient chacune
« le prochain id » rendraient leurs mondes d'essai illisibles l'une pour l'autre. L'atlas (16 ×
16 tuiles) a la place.

**Fait au socle** : noms, collisions, motifs provisoires dans les deux atlas, et le réglage `reserved`
(`Blocks.is_reserved`). Tant qu'il est là, le bloc ne se gagne, ne se pose ni ne se casse (refus :
« bloc d'une version plus récente du jeu »), et une sauvegarde qui en contient les garde. Pour
ouvrir un bloc (étapes a3, a4, b1) : retirer `reserved`, l'ajouter à `Blocks.PLACEABLE`, puis sa
recette, son habillage et ses réglages ci-dessous ; `_test_reserved_blocks` suit. Ancien style :
le grain des autres tuiles ne change pas (`BlockLibrary.GRAIN_SHARED_BLOCKS`).

Nouveaux réglages de `Blocks.DEFS`, lus par le rendu et le serveur (jamais « si c'est tel
bloc ») :

| Réglage | Sens |
|---|---|
| `aboard` | `"both"` par défaut (monde et radeau), `"only"` (voile ; la couchette aussi à l'origine, ouverte à terre depuis), `"never"` (totem, pierre de passage, pierres de chemin) |
| `sail` | nombre de voiles que le bloc vaut (1) |
| `clear_above` | cases libres demandées au-dessus à la pose (voile : 3) ; elles le restent ensuite, et comptent dans la hauteur du radeau sous une arche (`RaftShape.is_mast_room`) |
| `dress` | habillage mid-poly : `"sail"`, `"bunk"`, `"passage"` ajoutés à `DRESSES` |

### 4.1 Lot 11a : le radeau

#### a) Fichiers

- `core/raft_shape.gd` (`RaftShape`, **logique pure**, sans nœud ni monde) : cellules permises,
  validité d'une pose ou d'une casse, siège, hauteurs par colonne, contour, « est-ce que ce
  point est sur un pont ? », boîte au sol.
- `vehicles/block_structure.gd` : garde l'id d'origine des blocs inconnus et montre
  `Blocks.UNKNOWN` ; `raycast(from, dir, length)` par parcours de cubes ; collisions en boîtes
  fusionnées dès a1 pour un radeau qui a grandi ; le pont d'origine garde une boîte par planche
  (un test actuel les compte) ; `to_bytes` et `from_bytes` : la structure sur le réseau (a2).
- `server/vehicle_save.gd` (`VehicleSave`, pur, a2) : une entrée de `vehicles.json` et ses
  blocs ; un bloc inconnu y garde sa clé texte.
- **À bord, les ouvrages peints** (depuis le relief sans cubes, que ce plan ne connaissait
  pas) : `OuvrageMesh.construire_a_bord` (`client/allure/ouvrages.gd`) dessine les blocs du
  radeau comme à terre — murs charpentés, toit de mousse, vitres jointes, lanterne, feu —, pose
  le pont sur ses rondins et rend les blocs qu'aucune allure ne dessine, montrés en cubes. Leur
  matière est `Allure.matiere_ouvrage(true)` : ses motifs suivent le radeau, pas le monde.
  Sans relief (`--relief=0`), tout reste en cubes.
- `vehicles/mobile_structure.gd` (`MobileStructure`, extrait de `raft.gd`) : nœud
  `AnimatableBody3D`, mouvement vers l'état reçu, révision de la structure. `Raft` en hérite ; la
  montgolfière aussi au lot 11e. Le lissage exponentiel d'avant ralentissait entre deux états
  (vitesse affichée à ± 50 %) : on va droit vers la place reçue, à vitesse constante
  (`WS.RAFT_GLIDE`), et `velocity_at` donne à celui qui saute l'élan du radeau. La physique de
  Godot porte celui qui est debout avec un pas de retard ; en virage il glissait vers
  l'extérieur (5 blocs par minute à 10 blocs/s) : `Player` ajoute ce qui manque
  (`carry_lag_at`). Le dessin d'un grand radeau se calcule dans un thread (§5.1).
- `core/raft_waters.gd` (`RaftWaters`, partagé : le client y lit le même refus que le serveur
  avant de proposer de poser) : eau et hauteur libre de chaque colonne, lues dans la
  seed et `ChunkEdits` (jamais un voxel), gardées, oubliées par `World.block_changed`.
- `server/vehicle_manager.gd` : `RaftData.structure`, `shape`, `revision`, `max_speed`, `extra`.
- `core/wind.gd` (`Wind`, pur) : §4.1 h.

#### b) Repères

L'origine du nœud, `transform_at()` et les 12 cellules d'origine (x 0 à 2, y 0, z 0 à 3) **ne
bougent pas** : un radeau d'aujourd'hui garde sa place au centimètre.

Grille permise : x de −3 à 5, z de −4 à 7, y de 0 à 5. Elle est centrée sur l'origine : le
radeau tourne autour de son milieu, quelle que soit sa forme. Avant = −z, comme aujourd'hui.

#### c) Règles de construction à bord

Poser (`request_raft_place`) est accepté si, dans l'ordre :

0. le radeau existe et la case est à portée de l'œil (§ e), comme `_check_common` à terre ;
1. le joueur est de l'**équipage** : propriétaire, ou invité d'une des bases du propriétaire.
   Sinon : « Radeau : tu peux monter sur celui de Tom, mais seuls Tom et les invités de ses
   bases y bâtissent » (`RaftShape.NOT_CREW`, le même texte chez le joueur et au serveur) ;
2. le bloc est permis à bord (`aboard`), le joueur en a un ; **au ras de l'eau, des planches et
   rien d'autre** (réglage `deck`, `RaftShape.DECK_ONLY`) : un tronc posé là donnait un poteau à
   côté du pont ;
3. la cellule est dans la grille, vide, et il reste de la place (240 blocs) ;
4. elle touche un bloc du radeau **par une face** (au niveau 0 : un bloc du pont) ;
5. elle n'est pas une des cases libres du siège (§ d), ni dans un joueur ;
6. au niveau 0, la nouvelle colonne flotte ; à tout niveau, elle n'entre pas dans le terrain ni
   dans un autre radeau ;
7. la colonne du monde sous la case n'est ni protégée par une pierre ni dans la base d'un autre :
   `WaystoneKeeper.build_refusal` puis `BaseManager.build_refusal`, comme **toute** action sur un
   bloc (règle de `CLAUDE.md`). Amarré chez un autre, on s'écarte d'abord.

Casser (`request_raft_break`) passe les mêmes contrôles 0, 1 et 7, et demande en plus que :

- la cellule n'est **pas une des 12 planches d'origine** : elles ne se cassent pas et ne se
  remplacent pas. Un radeau n'est donc jamais vide ni en deux morceaux, et on ne gagne pas 12
  planches gratuites en appelant puis démontant son radeau ;
- le bloc est connu et cassable (`Blocks.is_breakable`, comme à terre) ;
- **il reste de la place dans le sac** (« inventaire plein », sinon le bloc serait perdu :
  `handle_break` le vérifie déjà à terre) ;
- **rien ne se détache** : tout ce qui reste est relié par des faces au pont d'origine. Sinon :
  « d'autres blocs tiennent à celui-ci » ;
- le siège reste possible (« c'est la dernière place pour la barre »).

**Cadence** : prendre, poser et appeler passent par `ServerPlayer.takes_raft_turn`, dans
`GameServer._admit` : 12 d'un coup, puis 10 par seconde (`WS.RAFT_ACTIONS_BURST`, `RAFT_ACTIONS_RATE`), plus qu'aucune main. Chaque
geste refait la forme du radeau et part chez tous ; à terre, cette cadence attend le jalon 13.
Une structure redemandée part au plus une fois par envoi de l'état des joueurs.

Un bloc de bord n'est jamais « d'origine » : **ni glanage, ni effet de la hache ou de la pioche**
(jalon 10 §6.5 et §8). Sinon un feuillage posé puis cassé à bord donnerait des baies sans fin, et
la hache détacherait un mât. Pas de blocs sous la ligne d'eau, pas de poids, pas d'équilibre, pas
de dégâts.

#### d) Le siège du barreur

Calculé, jamais choisi : dans la colonne x = 1 (l'axe), le bloc de pont **le plus à l'arrière**
relié sans trou au pont d'origine, avec deux cases libres au-dessus. Le barreur est à 0,8 bloc
du bord arrière, ce qui redonne exactement 1,2 derrière le centre pour 3 × 4 : la rame reste à
la poupe et `passeur.gd` ne change pas.

- Les deux cases au-dessus du siège doivent rester libres.
- Il reste toujours une place : ni une pose ni une prise ne ferme la dernière de l'axe.
- Tant que quelqu'un tient la barre, la colonne x = 1 ne s'allonge ni ne se raccourcit (« la
  barre est tenue »).
- La barre se prend à 3,5 blocs du siège **ou** du centre : jamais plus strict qu'aujourd'hui.
  Le lâcher à distance se mesure depuis le siège.
- L'écran ne la propose, et E ne la prend, qu'à sa place (1,3 bloc) ou en la regardant : à portée
  de tout un pont, « E : prendre la barre » restait affiché en permanence. De dos, E dit où elle est.
  À l'eau, au contraire, elle s'offre de tout autour du pont (1,5 bloc), murs ou pas : on ne
  remonte à bord que par elle, un nageur n'atteint pas le dessus du pont.
- **La vue du barreur** passe par-dessus ce qui est bâti devant lui (`CameraRig.helm_rise`,
  `RaftShape.house_top`) ; le mât et sa toile ne comptent pas.

#### e) Viser à bord

`BlockInteraction` fait aujourd'hui un rayon dans le terrain. On ajoute, pour chaque radeau à
moins de 6 + 7,5 blocs, le même rayon **passé dans le repère du radeau** puis
`BlockStructure.raycast`. Le plus proche gagne entre terrain, radeau et bête.

Cas particulier utile : debout sur le pont, on ne voit pas la tranche extérieure des planches.
Si le rayon ne touche rien et coupe le plan du dessus du pont dans une case vide **voisine**
d'un bloc de pont, cette case devient la cible de pose. Le repère à la craie en pointillé la montre
(forme, pas seulement couleur).

La portée (6 blocs) est mesurée dans le repère du radeau. Pour un joueur à bord, le serveur
prend `raft_local`, déjà reçu et vérifié ; pour un joueur à terre ou à la nage, sa position
transformée. Le retard du réseau ne change donc rien pour ceux qui sont à bord.

**Pas de prédiction** du bloc : le geste est joué tout de suite, le bloc apparaît à la réponse.
En solo la réponse est immédiate.

#### f) Navigation avec une forme quelconque

- **Hauteur** : une colonne dont le bloc le plus haut est au rang `k` demande que les niveaux 64
  à `64 + k` soient libres. Une cabane ne passe pas sous une arche basse ; un pont plat, si.
- **Flottaison** : on teste le **contour** au pas de 0,5 au lieu de la grille pleine. Le contour,
  ce sont les bords qui donnent sur une case vide (trous compris) **ou sur une colonne plus
  basse** : une branche passe au-dessus d'un pont plat puis touche la cabane du milieu, que le
  seul bord du pont ne verrait jamais. Le reste est déjà bon : il était libre au pas précédent, et
  `occupies_block` interdit d'y poser quoi que ce soit. La grille pleine sert au moment de placer.
  Le contrôle se fait à chaque pas, une fois pour le virage et l'avance ensemble (deux de plus
  seulement s'il échoue) : la sonde tous les 0,25 bloc n'a pas été nécessaire (§5.1). **Au
  large**, un radeau qui a grandi ne regarde que le tour de sa coque, un demi-bloc plus loin,
  un point par bloc : si rien n'y entre, rien ne touche la coque, quelle que soit sa forme.
- **Autres radeaux** : 5 blocs entre les centres comme aujourd'hui ; si l'un des deux a grandi,
  en plus, deux boîtes orientées (axes séparateurs) avec une marge de 0,5. Deux radeaux
  d'origine gardent donc exactement leur règle. S'éloigner est toujours permis.
- **`occupies_block`** : regarde la vraie forme, à tous les niveaux (aujourd'hui, rien n'est
  testé à plus de 5 blocs du centre, `vehicle_manager.gd:189`).
- **Virage** : `RAFT_TURN_SPEED × clamp(2,5 / demi-diagonale, 0,5, 1)`. Le radeau de base tourne
  comme avant ; le plus grand, deux fois moins vite.
- **Bloqué contre une rive** : le radeau agrandi pourrait ne plus pouvoir tourner dans une
  crique. Marche arrière permise (elle existe déjà) et B le remet au large. **Pris dedans** (une
  ancienne version l'y a mené, la rive a été bâtie) : il bouge si son pont d'origine reste à flot
  et qu'il n'y entre pas plus (`VehicleManager._can_free`).

#### g) Vivre à bord

- **Lumières** : `BlockLights` ajoute aux blocs posés ceux des radeaux affichés
  (`RaftShape.lights`). Même réserve de 12 lampes, mêmes règles de distance ; la lampe suit son
  radeau, avec le halo et le vacillement que lui donne l'allure.
- **Établi, feu et repos** : `Recipes.station_aboard(shape, eye, station)` (pur, la portée d'à
  terre, dans le repère du radeau) s'ajoute à `Recipes.station_near`, côté serveur
  (`GameServer._has_raft_by`) comme côté client (`Player.is_near_craft_station`), avec la clé de
  poste du jalon 10 ; le repos au coin du feu (jalon 10 §7.5) le lit aussi. L'œil d'un passager
  part de sa place à bord : sa position dans le monde est en retard sur un radeau qui file. Le
  totem reste interdit à bord : une zone protégée ne se déplace pas.
- **Dessin** : la couchette est un ouvrage de l'aventure peinte (`OuvrageMesh._couchette`), à terre
  comme à bord : châlit bas qui déborde un peu de sa case, chevet, matelas, couverture de laine, la
  tête toujours vers l'avant (−z) : elle ne tourne pas quand on bâtit à côté. Deux bout à bout
  font un seul lit, deux côte à côte un grand.
- **Couchette** : E à bord d'un radeau dont on est l'équipage → « Ton chez-toi est maintenant à
  bord ». H et le réveil après un évanouissement y ramènent. Reposer E sur un totem redonne un
  chez-soi à terre. Une seule maison à la fois : la dernière choisie, et **la couchette choisie**
  (sa case), une autre du même radeau si elle n'est plus là. Si la place à bord n'est
  pas libre ou si l'on n'est plus de l'équipage : la base, sinon le point d'arrivée. E sur la sienne
  (ou sur celle d'un radeau où l'on est en visite) fait **s'y allonger** (sur le côté,
  pelotonné : il tient sur un bloc), jusqu'au premier pas : l'émote `WS.REST_EMOTE`, hors de la
  roue. Rien n'invitait sinon à s'en servir, et l'on croyait à une panne.
- **Dormir fait passer la nuit** (décidé après coup, à la demande du porteur du projet ; ce plan
  prévoyait le contraire). Seul, ou quand **tous les joueurs présents** dorment en même temps, la
  nuit, le monde passe au matin suivant (6 h 43) au bout de trois secondes ; un seul debout suffit
  à ce qu'elle garde son rythme. De jour, s'allonger reste un repos. Le serveur ne croit que ce
  qu'il voit : sur une vraie couchette, une personne par couchette. Qui charge encore le pays
  n'est pas attendu. L'appétit ne bouge pas, les forces reviennent de ce que la nuit aurait
  rendu ; ni radeau ni bête n'avance pendant ce temps. À l'écran, la nuit file en sept secondes.
  La nuit de l'aurore passe comme une autre (« Revoir l'aurore » reste au carnet). Pas de règle
  du monde : cela vaut partout. Protocole 37.
- **Lits à terre** (décidé après coup, à la demande du porteur du projet) : la même couchette se
  pose dans une maison, selon les règles de tous les blocs. E : on s'y allonge tout de suite ;
  elle ne change pas de chez-soi (à terre, c'est le totem, et le carnet le dit). Une seule notion
  de lit, `core/bed.gd` : une couchette où rien n'est posé juste au-dessus, désignée par
  `[radeau ou 0, case]` ; le serveur, le joueur et ceux qui le voient la lisent tous. On dort l'un
  à terre, l'autre à bord. On se relève d'où l'on venait, sinon là où l'on peut sortir sans
  traverser un mur, sinon sur le lit. Le soir, une fois le feu et l'établi connus, une piste la
  propose (`waystone:piste.bunk`). Aucun message nouveau : une version d'avant ouvre ce monde,
  garde le lit et le montre ; on ne s'y couche pas.
- **Arriver à bord** (H, réveil, reconnexion) : la place est cherchée dans la structure
  (`home_position` ne lit que le monde), et le message porte **l'id du radeau et la place dans son
  repère**. Une position du monde laisserait le joueur dans le sillage d'un radeau en marche.
  `receive_teleport`, `receive_fainted` et `world_info["aboard"]` portent ces deux valeurs ;
  l'attente du corps (`Body.accepts`) se mesure dans le même repère ; la carte du réveil dit « à
  bord du radeau de Tom ». **Le serveur le tient à bord en attendant** (`ServerPlayer.waits_aboard`,
  `GameServer._carry_waiting`) : tant que son jeu n'a pas donné de ses nouvelles depuis ce radeau
  (`WS.BODY_TELEPORT_GRACE` au plus), il avance avec lui et ses vieux rapports ne comptent pas ;
  sinon, dans un monde *Voyage*, la bride de marche ne lui laisserait jamais rattraper un
  radeau qui file à 10 blocs/s.
- **Carte** : symbole du radeau (coque et proue, orienté) : le sien où qu'il soit, puisque B et H
  le retrouvent ; pointillé pour ceux des autres, seulement à moins de 160 blocs (ce qu'on voit
  déjà à l'œil).
- **Appel (B)** : au point visé d'abord, ramené à portée (24 blocs) ; s'il n'y a pas la place, pour
  un grand radeau comme pour un petit, on cherche autour (12 blocs au plus, 8 côtés, 8 caps),
  jamais sur un nageur, et on le dit s'il est à plus d'une longueur. Un refus dit quoi faire.
  À bord de son propre radeau, B ne fait rien et le dit : une vraie partie l'a montré, un appui de
  trop retirait la maison de sous ses pieds. **Nouveau** (fait dès a2, avec la construction) : refusé si quelqu'un d'autre de l'équipage est à bord (« Léa est à bord de ton radeau »). Aujourd'hui le radeau part de sous
  ses pieds ; avec une maison dessus, ce serait brutal. Un simple visiteur, lui, ne peut pas
  bloquer l'appel : il tombe à l'eau, comme aujourd'hui. Un invité qui s'incruste : lui retirer
  l'invitation suffit.
- **Saut à bord** : deux notions, à ne pas mélanger. **À bord** (position, bride) : jusqu'à 1,6
  bloc au-dessus d'un pont ; un passager qui saute, ou qui descend d'un toit, le reste tant qu'il
  est au-dessus du radeau (`RaftShape.is_above`) (§2.2). **Appui** (chutes, *Voyage*) :
  le dessus du bloc du radeau sous les pieds, à 0,3 bloc au plus, avec l'amorti de ce bloc
  (`cushion`) ; plus haut, on est en l'air. Avec une seule tolérance de 1,6, une chute de 12 blocs
  sur le pont en compterait 10,4 : 1 cran au lieu de 2.
- **Caméra** : `CameraRig._ray_distance` tient compte des radeaux.

#### h) Le vent et la voile

`Wind.at(seed, world_time, band) -> Vector2`, fonction pure de la seed, de l'heure du monde et
d'une bande d'altitude (`WS.WIND_SALT` = 15, réservé). La direction tourne lentement (un tour en
plusieurs jours de jeu), sans saut entre deux instants. Client et serveur trouvent la même valeur sans rien
s'envoyer : la seed et l'heure sont déjà connues des deux. Pendant qu'on tient la barre d'un
radeau à voile, l'afficheur (`client/wind_vane.gd`) montre un petit radeau vu de dessus, le vent
qui passe dessus, et des mots : « vent d'ouest, dans le dos » (« de travers », « de face »). La
**force** (0,5 à 1) ne sert qu'à l'image : elle n'entre pas dans la vitesse, donc on ne la dit
pas (le plan écrivait « soutenu », qui aurait laissé croire à une règle).

**Le vent se voit partout** (allure peinte, écrite depuis ce plan) : `Allure.vent` est ce même
vent ; l'herbe se couche, la fumée et les graines partent, les vagues courent et les nuages
glissent dans son sens. Quand il tourne, `allure_vent_lieu` recale les rafales autour du joueur :
rien ne balaie le pays. La toile (`client/allure/voile.gd`, une vergue, une voile de laine, une
flamme au mât) a une matière par allure (`Allure.matiere_voile`) ; elle se gonfle et brasse dans
le shader, sans refaire de maillage. Le pied du mât est un ouvrage comme les autres. Le mât
n'arrête pas le joueur, seul son pied a une collision.

Vitesse maximale, avec `n` voiles (3 comptent au plus) et `c` = cosinus de l'angle entre le cap
et le vent :

```
apport = min(5, (1,5 + 2 × max(0, c)) × racine(n))
vitesse_max = RAFT_SPEED + apport
```

| Voiles | Contre le vent ou de travers | Vent dans le dos |
|---|---|---|
| 0 | 5 | 5 |
| 1 | 6,5 | 8,5 |
| 2 | 7,1 | 9,95 |
| 3 | 7,6 | 10 |

Le vent **n'enlève jamais rien** : une voile vaut toujours mieux que pas de voile. La voile se
gonfle selon l'apport, sans dépendre de la couleur.

Recettes, à l'établi : `sail` = 3 toisons + 3 troncs ; `bunk` = 2 feuillages + 4 planches. La toison
est le présent de la chèvre des crêtes (jalon 10) : la première voile demande une visite en
montagne, à peu près un troupeau. C'est voulu : on marche d'abord, on navigue ensuite.

Avec des radeaux plus rapides, les bêtes jugent la vitesse d'un passager **par rapport au pont**
(`raft_local`), pas par rapport au monde : un radeau qui accoste n'effraie pas une plage
entière. `ServerPlayer.ground_speed()` du jalon 10 change en conséquence.

#### i) Réseau (11a)

| Message | Sens | Contenu |
|---|---|---|
| `request_raft_break(raft_id, cell, player_pos)` | client → serveur | casser à bord |
| `request_raft_place(raft_id, cell, block_id, player_pos)` | client → serveur | poser à bord |
| `receive_raft_block(raft_id, cell, block_id, revision)` | serveur → tous, fiable | un bloc a changé |
| `receive_vehicle_placed(state, info)` | serveur → tous, fiable | remplace `receive_raft_placed` : `info` = `{kind, owner_name, structure, revision}` |
| `request_vehicle_structure(id)` | client → serveur | si une révision a sauté |
| `request_home_aboard(raft_id, cell, player_pos)` | client → serveur | couchette |
| `receive_home(base_id, raft_id, bed)` | serveur → client | où est son chez-soi (0 : pas là), et la case de sa couchette (aussi `world_info["home_bed"]`) |
| `receive_teleport(pos, raft_id, local)`, `receive_fainted(…, raft_id, local)` | serveur → client | arrivée à bord, dans le repère du radeau |
| `world_info["vehicles"]` | serveur → arrivant | état, structure et révision de chacun (remplace `world_info["rafts"]`, `game_server.gd:342`) |

- `structure` : `PackedByteArray`, 5 octets par bloc (x, y, z, id sur 16 bits), 1,2 Ko au plus.
  Ids au-dessus de 1023 possibles (packs).
- L'état d'un véhicule gagne une valeur, la dernière : l'**allure** (`Raft.Pace` : 0 arrêt,
  1 rame, 2 voile), pour que les autres voient la voile gonflée. La longue rame du barreur est
  devenue une rame de gouverne : il la garde sous voile.
- Les états ne partent que pour les véhicules qui ont changé, plus un rappel complet toutes les
  5 s (`WS.VEHICLE_IDLE_RESEND`, créée ici et reprise telle quelle par le jalon 13, qui n'ajoute que
  le filtre de distance) ; le dernier état avant l'arrêt part trois fois, pour qu'un
  message perdu ne laisse pas un radeau décalé jusqu'au rappel.
- Droits et portée : un refus à bord s'explique toujours, par le message « Radeau : … » des
  autres refus du radeau (`_raft_refusal`), sans passer par `_EXPLAINED_PREFIXES`.
- Protocole de l'étape a2 : 33 (le filon a pris 32) ; a3 : 34 ; a4 : 35 ; a5 : 36 ; dormir : 37.

#### j) Sauvegardes (11a)

`vehicles.json`, écrit **avant** `rafts.json` :

```json
{"format": 1,
 "vehicles": [
  {"kind": "waystone:raft", "id": 1, "owner_key": "tom", "owner_name": "Tom",
   "position": [812.5, 63.65, 1040.5], "yaw": 1.57,
   "palette": ["waystone:planks", "waystone:lantern", "waystone:sail"],
   "cells": [[0, 0, 0, 0], [3, 0, 1, 0], [1, 2, 0, 1]]}]}
```

Une cellule est `[x, y, z, rang dans la palette]`. Les clés sont celles de `Blocks.text_key`
(`core/blocks.gd:205`).

`rafts.json` garde son format exact d'aujourd'hui : c'est l'ombre que les anciennes versions
savent lire.

| Situation | Résultat |
|---|---|
| Monde d'avant le jalon 11 (pas de `vehicles.json`) | chaque radeau reçoit le pont d'origine ; rien ne change à l'écran |
| Les deux fichiers présents | jointure par (`id`, `owner_key`), sinon par `owner_key` seul (un radeau par personne : une ancienne version a pu lui donner un autre numéro) ; la position de `rafts.json` gagne (une ancienne version a pu déplacer le radeau) |
| Radeau dans `rafts.json` seulement | pont d'origine |
| Radeau dans `vehicles.json` seulement (arrêt brutal entre les deux écritures) | gardé tel quel, `rafts.json` complété à la sauvegarde suivante |
| `vehicles.json` d'un `format` plus récent | comme illisible : pont d'origine, on ne bâtit pas à bord, fichier jamais réécrit |
| La place ne suffit plus (déplacé par une ancienne version, rive bâtie) | chargé quand même, à sa place ; il ne peut que s'éloigner, et B le remet au large |
| `rafts.json` illisible, `vehicles.json` bon | radeaux repris de `vehicles.json`, avertissement ; ils y sont gardés, `rafts.json` n'est pas réécrit |
| Une entrée de `vehicles.json` qui ne se lit pas toute entière, ou que les règles de cette version refuseraient | ce radeau-là au pont d'origine, on n'y bâtit pas et on le dit ; l'entrée est réécrite à l'identique |
| `vehicles.json` illisible | copie `.corrompu`, radeaux au pont d'origine, construire à bord refusé avec l'explication, `vehicles.json` **jamais réécrit** pendant la partie |
| Les deux illisibles | aucun radeau chargé, aucun des deux réécrit ; qui en appelle un apprend qu'il ne sera pas gardé |
| Bloc de la palette inconnu | gardé tel quel, montré `Blocks.UNKNOWN`, ne se casse pas |
| Véhicule d'une sorte inconnue (`kind`) | gardé tel quel, jamais montré, réécrit à l'identique |
| Champ inconnu | gardé (`RaftData.extra`, `BaseData.extra`), pour les radeaux et pour les bases |
| Monde du jalon 11 ouvert par une ancienne version | radeau 3 × 4 à la bonne place ; la cabane revient en rouvrant avec la bonne version |

Fichier du joueur, champs nouveaux dans `KNOWN_KEYS` :

- `aboard` : `{"kind": "waystone:raft", "owner": <clé du propriétaire>, "local": [x, y, z],
  "at": <sa position dans le monde>}`,
  écrit s'il est à bord d'un véhicule, montgolfière comprise. `at` n'est plus la position du
  fichier : une version plus ancienne l'a mené ailleurs depuis, sa position vaut mieux. À son
  retour il est posé sur le pont, là où il était si la place est libre, sinon ailleurs sur le
  pont, sinon à sa position sauvegardée comme aujourd'hui.
- `home_aboard` : `{"kind", "owner": <clé du propriétaire du radeau>, "bed": [x, y, z], "base":
  <sa base au même moment>}`, absent sinon. `base` a changé : il a choisi une base depuis avec
  une version plus ancienne, c'est elle. Une sorte inconnue est gardée telle quelle.

Une référence durable à un radeau passe **toujours par la clé du propriétaire**, jamais par
`id`.

### 4.2 Lot 11b : les passages

#### a) La pierre de passage

- Bloc `waystone:passage_stone`, casse normale, `aboard: "never"`, motif `mark` peint dans les
  deux atlas.
- **Condition de la recette** : champ `needs: "waystone:mother_lit"` dans la recette. Liste
  **fermée** de conditions (`Recipes.NEEDS`, une seule ici) ; une condition inconnue refuse la
  recette et la grise, elle n'est jamais oubliée. Vérifiée par le serveur : `waystone_keeper.is_active()` **d'abord**, puis `state.mother.lit` (`state` est
  `null` hors de l'état `ACTIVE`, `waystone_keeper.gd:59`). La recette est **visible mais grisée**
  tant que la Pierre-Mère dort (« se fabrique une fois la Pierre-Mère embrasée ») : les recettes
  sont toutes visibles depuis le début (décision 10 de `docs/but_personnage_mods.md`). Règle des
  pierres coupée (`DISABLED`) : la condition tombe. `waystones.json` illisible ou pose reportée :
  refus expliqué (« les pierres de chemin dorment pour cette partie »), jamais une erreur.
- **Recette** : 8 pierres taillées, 4 mousses luisantes, 2 verres, 4 argiles, 2 troncs, à
  l'établi. Elle demande d'être passé dans plusieurs contrées.
- **Pose** : seulement dans une base dont on est membre, une par base. Refus expliqués.
- **Usage** : E ouvre une petite liste : ses bases, puis celles où l'on est invité, qui ont une
  pierre de passage ; nom de la base, direction et distance. Une base sans pierre apparaît en
  gris avec « pas encore de pierre de passage ».
- **Y être déjà venu** : une base où l'on est invité ne s'ouvre qu'après y être entré une fois
  par ses propres moyens (« vas-y une première fois »). Le serveur le note dans le fichier du
  joueur (`visited_bases`, liste d'ids de bases, jamais réutilisés : `base_manager.gd:183`) quand
  deux positions acceptées de suite passent **de dehors à dedans**. Une arrivée par H, réveil ou
  passage ne compte pas : `handle_set_home` ne contrôle pas la distance, un invité peut choisir de
  loin une base où il n'est jamais allé, puis appuyer sur H. Monde existant : y repasser une fois.
- **Refus** : à la barre, monté, à plus de 6 blocs, moins de 5 s depuis le dernier passage, plus
  membre d'une des deux bases, pas de place à l'arrivée.
- Le radeau et le compagnon **ne suivent pas** : on arrive à pied.

L'état se **déduit des blocs** : au démarrage, `ChunkEdits.find_blocks_of` donne les pierres de
passage, chacune rangée dans la base qui la contient. Rien n'est ajouté à `bases.json`. Si la
base disparaît (totem retiré), la pierre reste un bloc décoratif.

#### b) Le voyage entre pierres rallumées

- Règle `waystone:waystone_travel`, **fausse dans les deux préréglages**. L'hôte l'active au
  menu : une case à cocher à la création du monde, et la même case pour un monde existant. Elle
  est écrite dans `world.json` → `rules.overrides`.
- **Un seul chemin pour toutes les options d'un monde**, repris par le jalon 15 : panneau
  `client/world_options.gd`, dictionnaire `options` (clé de règle → valeur) passé à
  `GameServer.start`, contrôle `WorldRules.option_refusal`, écriture `WorldSave.apply_options`. Le
  premier des deux jalons construit le crée ; l'autre ajoute ses lignes.
- Si elle est vraie, E sur une pierre **rallumée** (ou la Pierre-Mère embrasée) propose
  « Voyager » en plus de « Relire ». Destinations : les pierres rallumées **présentes dans son
  propre carnet**. Un nouveau venu ne profite donc pas des kilomètres des autres : il doit aller
  voir chaque pierre une fois.
- Arrivée à côté de la zone protégée, sur un sol libre.
- `WorldRules.waystone_travel()` est l'accesseur typé ; `summary()` ajoute « voyage entre
  pierres » quand elle est vraie. Un ancien monde n'a pas la règle : elle est fausse.

#### c) Code et réseau

- `server/travel_keeper.gd` (`TravelKeeper`) : les deux voyages, leurs refus, leur liste.
  `_send_home` est découpé : `_move_player_to(p, pos)` fait la partie commune (barre lâchée,
  monture quittée, émote finie, `start_tracking`, `receive_teleport`).
- `_leave_refusal(p) -> String`, appelée par H, les passages et le voyage entre pierres **avant**
  tout déplacement. Ici elle rend toujours `""` ; le jalon 15 y met ses refus (coup reçu à
  l'instant, chute en cours) et ses dix secondes d'immunité à l'arrivée. Un seul endroit : sinon un
  passage servirait à s'échapper là où H est refusé.
- `request_passage(from: Vector3i, base_id: int)`, `request_waystone_travel(from_key: String,
  to_key: String)`.
- `receive_passages(bases_ids: PackedInt32Array)` : quelles bases ont une pierre (déduit des
  blocs, envoyé à l'arrivée et à chaque changement).
- `client/travel_panel.gd` : la liste, une seule interface pour les deux.
- Fondu court à l'arrivée ; le terrain se charge comme après H.

### 4.3 Lot 11c : en main et sur soi

#### a) La barre mixte

- `Hotbar.slots` devient un `Array` dont chaque case est `Blocks.AIR`, un **id de bloc** ou une
  **clé d'objet**. La case 9 garde le totem.
- `Hotbar.sanitize` accepte les deux, refuse les doublons, ramène un objet inconnu à une case
  vide **chez le joueur** mais le garde pour la sauvegarde (`unknown_entries`, déjà là). Les
  anciennes barres (ids ou clés de blocs) se lisent sans conversion.
- Ce qui peut aller dans la barre : nourriture, outils, équipement qui se tient en main
  (longue-vue, montgolfière pliée). Les matières (toison, plume…) n'y vont pas : on n'en fait
  rien en main.
- `auto_fill` ne range jamais un objet tout seul.
- **Un outil dans le sac continue de servir** exactement comme au jalon 10. Le mettre dans la
  barre ne fait que le montrer.

#### b) Montrer ce qu'on tient

- `Items` gagne `hold` dans `content/waystone/items.json` : une forme (`tool_axe`,
  `tool_pickaxe`, `food_round`, `food_cup`, `tube`, `bundle`) et ses couleurs.
  `PasseurMesh.held_mesh(entry)` prend un bloc ou un objet. Formes faites en code, aucun fichier
  importé.
- La 5e valeur de `network_state()` est un id **ou** une clé. `RemotePlayer.set_held` vérifie
  avant d'afficher : forme inconnue → main vide.
- Les bras en vue subjective (`first_person_arms.gd:257`) et le Passeur à la troisième personne
  utilisent le même maillage.

#### c) Se servir d'un objet (clic droit)

| Objet | Effet | Où c'est décidé |
|---|---|---|
| Nourriture | manger, comme la touche du jalon 10 | serveur (le message existant) |
| Longue-vue | zoom tant que le bouton est tenu | client seul, aucune règle |
| Montgolfière pliée | la déployer (lot 11e) | serveur |
| Outil | rien de plus : il agit déjà en cassant | — |

Une table de fonctions par clé d'usage (`use: "waystone:eat"`), pas un `match` sur l'objet.
Recette de la longue-vue (à ajuster) : 2 verres et 1 planche, à l'établi. Un objet et une recette
de plus changent le registre partagé : c2 vaut donc **+1**, comme l'étape 10 du jalon 10.

#### d) L'équipement porté

- Deux emplacements : ceinture et pieds. **Une pièce par emplacement.**
- L'objet dit où il se porte dans `items.json` : `"wear": "waystone:feet"`.
- `equipment` : dictionnaire « emplacement → clé d'objet » dans le fichier du joueur. La pièce
  **reste dans l'inventaire** ; l'emplacement y fait seulement référence. Si le dernier
  exemplaire part, l'emplacement se vide. Emplacements et objets inconnus gardés.

| Pièce | Emplacement | Effet, volontairement doux | Recette (à ajuster) |
|---|---|---|---|
| Lanterne de poche | ceinture | éclaire autour de soi, vue par les autres | 1 lanterne, 1 bois de mue |
| Bottes de marche | pieds | franchir une marche d'un bloc sans sauter | 2 toisons |

- La marche automatique est un saut déclenché par le client, avec la hauteur de saut normale
  (1,28 bloc) : aucune règle du serveur ne change. Une case du sac (« Sur moi ») la
  coupe.
- La lanterne passe par `BlockLights` comme une source mobile (§4.1 g). Au plus une lampe par
  joueur ; en qualité basse, seulement la sienne.
- Pièces **fondues dans les maillages** du tronc et des jambes, comme les souvenirs, 60
  triangles au plus chacune, absentes au loin.
- RPC : `request_equip(slot: String, item: String)` (vide : retirer),
  `receive_player_equipment(peer_id, worn)`, champ `equipment` dans `network_entry()`.
- Le sac gagne une rangée « Sur moi ».

**Refusé exprès** : bonus de vitesse à pied, armure, planeur, objets qui s'usent.

### 4.4 Lot 11d : le compagnon de route

#### a) L'ambleur

Espèce originale de la plaine : corps bas en tonneau, dos large et plat, cou court, quatre
pattes épaisses, touffes de joncs qui poussent sur les épaules et fleurissent. Ni cheval, ni
animal d'un autre jeu. Taille 1,1 × 1,3 × 1,9 au garrot 1,0. Marche 1,2, trot 7, galop 10.

Il vit en petits troupeaux sauvages comme les autres bêtes (données dans `animals.json`,
archétype `waystone:quadruped` du jalon 10, lieu tiré de la seed). Les touffes de joncs sont un
élément de plus dans la petite liste codée des `features`. Le tirage par rendez-vous du jalon 10
accueille une espèce de plus : l'ambleur **prend** les cellules de plaine qu'il gagne (des
troupeaux d'outardes s'effacent), les autres troupeaux gardent leur place et leur clé. Rien n'est
sauvegardé par cellule, et `animal_gifts` garde l'espèce : aucun présent bloqué.
`tools/herd_sites_check.gd` compte ce qui change. Réglage nouveau dans les données :

```json
"mount": {"seat": [0, 1.0, 0.1], "walk": 7.0, "run": 10.0, "gift": "waystone:seed_cake", "gifts": 3}
```

Toute espèce peut porter ce réglage (celles des packs quand le jalon 14 l'ouvrira, §14.3). Le code
ne connaît pas l'ambleur.

#### b) Le gagner

1. L'approcher calmement (règles du jalon 10).
2. Lui offrir trois galettes de graines (E, une à la fois), sans l'effrayer. Pour une espèce qui
   a `mount`, ce geste remplace « nourrir » du jalon 10 ; il ne dépend pas de son étape 11, qui
   est facultative.
3. « Un jeune ambleur te suit. » On choisit son nom (mêmes règles que les pseudos).

Le troupeau sauvage **ne perd personne** : le compagnon est une bête en plus, à soi. Un seul
compagnon par joueur. En gagner un autre demande de saluer le premier (il repart vers la plaine,
avec un message). Il n'est jamais blessé, ne meurt jamais, ne se perd jamais.

#### c) Le monter

- E à moins de 3 blocs : monter. E de nouveau : descendre, sur une place libre à côté.
- C'est un **état du joueur** : le client se déplace avec sa physique habituelle, avec les
  vitesses de la bête et le saut automatique d'une marche. La vitesse maximale (10) reste sous
  la bride (11). **Une seule règle change** : l'estomac vide ramène la bride de *Voyage* à 5,5
  (`BODY_HUNGRY_MAX_SPEED`, jalon 10 §7.4), ce qui tirerait sans cesse le cavalier en arrière.
  Monté, la bride reste à 11 : c'est la bête qui marche.
- Le serveur connaît l'état et en déduit la hauteur des yeux (+0,9), la boîte du corps (poser un
  bloc, place libre) et la portée.
- Il faut 3 blocs libres en hauteur ; sinon on ne passe pas, et l'aide dit « E : descendre ».
- L'eau : il nage à la vitesse de nage du joueur. Il ne monte ni sur un radeau ni dans la
  nacelle : à la barre ou à bord, on est à pied.
- Casser et poser restent permis. Vol libre : on descend d'abord.
- Chute : mesurée comme à pied, avec un amorti de 0,5 (la bête encaisse, sans dommage).
- Évanouissement, H, passage, déconnexion : on descend d'abord ; le compagnon attend au prochain
  appel.
- Les bêtes sauvages fuient un cavalier, au trot comme au galop (7 et 10 dépassent
  `ANIMAL_CALM_SPEED`, 5,5) : on descend pour approcher.

#### d) À côté de soi

Descendu, le compagnon est une vraie bête du `AnimalKeeper`, marquée « compagnon » (le bit
réservé de l'état). Le client lit d'abord la **famille** de l'espèce, puis ce bit : le jalon 15 lui
donne un autre sens pour ses créatures. Il reste à moins de 12 blocs, broute, et va dormir la nuit. Par exception
aux règles du jalon 10, il **peut entrer dans les bases dont son maître est membre**. B en
visant la terre l'appelle : il arrive en trottant s'il est proche, sinon il apparaît hors de la
vue, derrière.

Trois cas que le moteur du jalon 10 ne prévoit pas :

- **Pas de troupeau** : ni cellule ni clé. Il se réveille et s'endort avec son maître, ne donne
  aucun présent (rien dans `animal_gifts`) et ne compte pas dans `ANIMAL_AWAKE_MAX`.
- **Frappé, par n'importe qui** : un sursaut, et c'est tout. Ni méfiance, ni chasse jusqu'au
  lendemain, ni abattage au jalon 15. Les autres peuvent le caresser.
- **Entrer chez son maître** : la grille des interdictions (`AnimalGround`) est commune à toutes
  les bêtes. Elle doit garder la **raison** « base » à part de « mur » ou « eau » ; l'exception se
  lit au passage, jamais en effaçant la case pour tous.

#### e) Données et réseau

Fichier du joueur, champ `companion` : `{"species": "waystone:ambler", "name": "Jonc", "coat":
2, "day": 14}`, champs inconnus gardés. Espèce inconnue (pack absent) : gardée, pas montrée,
« ton compagnon attend un contenu qui manque ». Rien dans le dossier du monde.

| Message | Sens |
|---|---|
| `request_befriend(animal_id, generation, player_pos)`, puis `request_name_companion(name)` | client → serveur |
| `request_ride()` / `request_dismount()` | client → serveur |
| `request_call_companion(at: Vector3)` / `request_farewell()` | client → serveur |
| `receive_player_mount(peer_id, mount)` | serveur → tous, fiable (`mount` vide : à pied) |
| `network_entry()["mount"]` et `["companion"]` | pour les arrivants |

`network_state()` et l'instantané des bêtes gardent leur taille.

### 4.5 Lot 11e : la montgolfière

- **Objet** `waystone:balloon` : 8 toisons, 6 planches, 1 lanterne, à l'établi (deux ou trois
  troupeaux de chèvres, ou les toisons mises en commun). Clic droit en visant un sol dégagé (9 ×
  9, 12 de haut) : elle se gonfle. **L'objet reste dans le sac**, comme une pièce portée ; la
  nacelle dépliée n'en est que l'image, une par joueur. L'objet est dans le fichier du joueur et
  la nacelle dans `vehicles.json` : s'il passait de l'un à l'autre, un arrêt brutal le perdrait ou
  le doublerait. E depuis le sol, par son propriétaire, replie la nacelle vide. La déplier
  ailleurs retire l'ancienne si elle est posée, sans personne de l'équipage à bord : on ne la perd
  jamais au sommet d'une montagne.
- **Qui la mène** : E dedans prend ou lâche les commandes. Seul l'**équipage** (§4.1 c) pilote ; un
  visiteur est passager. Il ne peut donc ni l'emporter ni la garder en l'air : sans pilote, elle
  se pose, et son propriétaire la récupère.
- **Structure** : `MobileStructure` à forme fixe, plancher 3 × 3 et rebord. On ne bâtit pas
  dessus. L'enveloppe est un maillage décoratif, sans collision pour les joueurs.
- **Pilotage** : Espace chauffe (monte à 3 blocs/s), Ctrl laisse refroidir (descend à 3
  blocs/s), sinon elle tient son altitude. **Le cap vient du vent** : `Wind.at` donne une
  direction par bande de 16 blocs d'altitude, 4 à 8 blocs/s. Un petit souffle (A et D, 1,5
  bloc/s) permet de choisir où se poser et évite de rester coincé.
- **Sans carburant.** Si personne ne la tient, elle descend tout droit, doucement, et se pose. Sur
  l'eau aussi : elle y flotte.
- **Bord du monde** : au-delà, `World.get_block` rend de l'air, rien n'arrêterait donc la nacelle.
  L'arrêt se teste à part (`WorldShape.is_inside`, avec une marge) ; elle peut toujours revenir.
- **Plafond** : 45 blocs au-dessus du sol survolé. Au-dessus, on verrait le bord du terrain
  chargé (`VIEW_DISTANCE` = 160).
- **Collisions**, par lecture de blocs seulement (pas de moteur physique au serveur) : dessous
  de la nacelle (9 points), 8 points autour de l'enveloppe. Contre une falaise, elle s'arrête et
  peut toujours monter.
- **Passagers** : `raft_id` désigne tout véhicule ; `report_position` est inchangé. Quatre
  personnes à l'aise. Quitter en plein vol : `aboard` (§4.1 j) ramène dans la nacelle, qui finit
  de se poser ; sans lui, on reviendrait en plein ciel.
- **Même table que les radeaux** : `raft_of_owner`, `summon` et l'écart entre radeaux filtrent par
  `kind`. Sinon B sur l'eau déplacerait la montgolfière.
- **Tomber de la nacelle** : une chute ordinaire (*Voyage* : évanouissement, jamais de perte ;
  *Balade* : rien).
- **Sauvegarde** : `vehicles.json`, `kind: "waystone:balloon"`. `rafts.json` n'en parle pas. Si
  un id est pris par un radeau créé avec une ancienne version, la montgolfière en reçoit un
  autre au chargement.
- **Réseau** : états et structure par les messages de 11a ; `request_deploy(item, at)`,
  `request_fold(id)`, `request_balloon_input(id, lift, drift)`.

### 4.6 Le carnet

- `JournalKeeper.moved(p, from, accepted, by_raft: bool)` devient `moved(p, from, accepted,
  means: String)` : à pied, radeau, monture, air. Le trajet par passage ou par téléportation ne
  compte nulle part, comme H.
- Entrées de savoir-faire (§4.0) avec nom, texte, indice et phrase de journal dans
  `content/waystone/carnet.json`. L'ambleur entre dans l'onglet « Bêtes » par le code du jalon
  10.
- Étapes nouvelles, douces : « Une maison sur l'eau » (30 blocs de plus que le
  pont d'origine : comptés sur le radeau, pas un compteur de poses), « À deux endroits
  à la fois » (premier passage), « Plus haut que les oiseaux » (montgolfière au-dessus de la
  neige).
- Pistes : agrandir le radeau après `summon_raft` ; la voile quand on connaît la toison
  (condition `when` d'une piste, `Journal.piste_ready` : tant qu'elle n'est pas remplie, la piste
  se tait) ; la pierre de passage après le dénouement.
- Tous ces textes sont à relire : ils font la voix du jeu.

### 4.7 Récapitulatif des protocoles

Douze étapes touchent au réseau, chacune **+1** par rapport à la précédente intégrée : a2, a3,
a4, b1, b2, c1, c2 (registre d'objets), c3, d1, d2, d3, e2. `request_hello`, `receive_hello` et
`request_join` ne changent jamais. Les tests vérifient « au moins » la valeur de l'étape, jamais
une égalité.

**Garder leur signature ne suffit pas** : Godot numérote les RPC d'un nœud par ordre alphabétique
(`scene_rpc_interface.cpp:82`). `request_balloon_input`, `request_deploy` ou `request_equip` passent
avant `request_hello` et décalent son numéro : entre deux versions, le joueur ne lit plus « version
différente » mais « L'hôte ne répond pas » après 15 s. Le jalon 10 le fait déjà. Le remède
(plan du jalon 13, §4.2 : l'accueil seul sur son nœud `Game/Welcome`) passe dans le **socle commun**,
juste après le jalon 10 et **avant a2** (`ordonnancement.md` §4).

`SAVE_FORMAT_VERSION` et `WORLDGEN_VERSION` ne changent pas.

## 5. Performances

### 5.1 Ce que coûte un grand radeau (calculé avant, mesuré à l'étape a1)

| Mesure | 3 × 4 avant a1 | 9 × 12 sans rien faire | 9 × 12 depuis a1 |
|---|---|---|---|
| Points testés par contrôle | 63 | 475 | au large 46 (le tour de la coque, un par bloc) ; près d'une rive 84 pour un pont plat, ~140 avec une cabane, 475 pour la pire forme (peigne) |
| Contrôles par seconde (avance et tourne) | 120 | 120 | 60 (virage et avance ensemble), jusqu'à 180 en frottant une rive |
| Colonnes lues par pas, pour 8 radeaux à 10 blocs/s | — | — | 3 à 8 : les autres sont déjà connues |
| Boîtes de collision | 12 | jusqu'à 240 | ~10 à 40 après fusion ; toujours 12 pour le pont d'origine |
| Dessin | une fois | — | un radeau à la fois, seulement quand un bloc change, dans un thread (23 à 39 ms) |

Trois moyens, dans l'ordre : contour, cache « eau libre jusqu'à telle hauteur » par colonne, vidé
par `World.block_changed` (`RaftWaters`), et au large le tour de la coque seulement. Le contrôle
tous les 0,25 bloc avec sonde en avance, prévu ici, n'a pas été nécessaire : on regarde à chaque
pas, le radeau s'arrête au ras de la rive comme avant.

### 5.2 Budgets à tenir

| Quoi | Budget | Outil |
|---|---|---|
| Serveur, 8 grands radeaux qui avancent et tournent, **dont 4 loin de l'hôte** (voxels non chargés : `World.get_block` retombe sur `WorldShape.block_at`, bien plus lent) | 0,3 ms par pas de physique ; 0,5 pour la pire forme (peigne) | `tools/vehicle_bench.gd` |
| Client, 8 grands radeaux à l'écran | +0,5 ms par image, réglage moyen | à mesurer sur une vraie carte graphique (pas fait en a1) |
| Un bloc posé à bord : forme et collisions, puis envoi du maillage sur une autre image | 4 ms chacune | `tools/vehicle_bench.gd` |
| Visée avec 4 radeaux proches | 0,05 ms | idem |
| Réseau, radeaux immobiles | un état toutes les 5 s au lieu de 10 par seconde | test |
| Réseau, 16 véhicules en marche | ~10 Ko/s par joueur au plus | calcul, puis test réseau |
| Lampes | toujours 12 au plus, blocs, bord et ceintures compris | test |
| Compagnons | 8 bêtes de plus au pire : dans le budget du jalon 10 | `tools/animal_bench.gd` |
| Montgolfière | 17 lectures par contrôle ; 0,05 ms | banc |

Mesuré en a1, sur 4 cœurs à 2,8 GHz partagés avec d'autres travaux (chaque pas compte pour le plus
court de quatre passages) : 0,17 ms par pas pour 8 radeaux d'origine, 0,23 pour 8 maisons au large,
0,25 contre une rive, 0,29 pour 8 peignes ; un bloc de plus à bord 2,4 ms puis 1,6 ; visée
0,008 ms. Sans ces quatre passages, la même machine chargée a donné jusqu'à 0,45 ms pour les
maisons : le budget tient, sans grande marge.

Ces budgets valent pour 8 joueurs (`WS.MAX_PLAYERS`). Les 16 d'un serveur dédié ne sont promis
qu'après le banc du jalon 13 (son étape 12), qui rejoue `vehicle_bench.gd` à 16.

Un bloc de plus à bord : 4 ms sur cette machine **au repos** ; partagée, le même code a donné de
2,8 à 5,8 ms. La fusion des boîtes de collision allégée (a5) : 3,1 ms, puis 1,2 sur une autre image.

Budget du serveur dépassé : réduire la grille (7 × 10) avant de multiplier les caches.

### 5.3 Chargement du terrain

À 10 blocs/s (voile, galop), parcourir les 160 blocs chargés prend 16 s ; le vol libre, déjà
permis, le fait en 9 s. Ces deux transports n'ajoutent donc rien de nouveau. La montgolfière va
moins vite mais **voit plus de terrain**, d'où le plafond de 45 blocs.

`WS.QUALITY_PRESETS` gagne deux entrées, croissantes en coût et testées comme les autres :
lampes portées par les autres joueurs (0, 2, 4) et détail de l'enveloppe (triangles).

## 6. Tests

Un test par règle dans `tests/run_tests.gd`. Pour limiter les conflits avec les autres
chantiers, les tests purs du jalon vont dans des fichiers à part, appelés par une seule ligne
chacun : `tests/vehicle_tests.gd` (et `tests/raft_build_tests.gd`, a2), `tests/travel_tests.gd`, `tests/gear_tests.gd`,
`tests/mount_tests.gd`.

### 6.1 Lot 11a

| Test | Ce qu'il prouve |
|---|---|
| `_test_vehicle_save_matrix` | chaque ligne du tableau §4.1 j, fichiers écrits à la main ; `vehicles.json` illisible : octets inchangés après `save_all` |
| `_test_vehicle_save_unreadable` (a0) | `rafts.json` et `bases.json` illisibles ou d'une autre forme : octets inchangés après `save_all` ; un radeau appelé là est gardé par `vehicles.json` (a2) |
| `_test_vehicle_save_unknown` | champs inconnus (radeau **et** base) et entrées illisibles relus puis réécrits à l'identique (a0) ; bloc inconnu, sorte inconnue (a2) |
| `_test_raft_shape_default` | la forme d'origine redonne exactement siège (1,2), points au sol, `deck_contains` et place d'aujourd'hui |
| `_test_raft_shape_rules` | bornes de la grille, 240 blocs, pose par une face, casse qui détacherait refusée, 12 planches intouchables |
| `_test_raft_seat` | le siège recule avec le pont ; ses deux cases restent libres ; colonne figée pendant la barre |
| `_test_raft_contour` | sur 200 formes tirées au hasard (graine fixe) : contour et grille pleine donnent la même réponse, un bloc de roche glissant par pas de 0,25 **à chaque niveau** (sous le pont, puis suspendu : il doit arrêter une cabane posée au milieu) |
| `_test_raft_open_water` | au large, ne regarder que le tour de la coque mène exactement la même route que tout le contour, 90 s entre des écueils, blocs posés à côté compris |
| `_test_raft_clearance` | une cabane haute s'arrête sous une arche, un pont plat passe |
| `_test_raft_sat` | deux boîtes tournées : contact, frôlement, éloignement toujours permis |
| `_test_raft_raycast` | cellule et face visées, radeau tourné ; pose sur la tranche du pont depuis le pont |
| `_test_raft_build_rights` | propriétaire oui, invité d'une base oui, visiteur non (avec message), invité retiré non ; trop loin, base d'un autre et zone d'une pierre sous la case : non |
| `_test_raft_occupies` | un bloc du monde ne se pose pas dans une cabane, à aucun niveau |
| `_test_raft_aboard_only` | voile refusée à terre ; totem et pierre de passage refusés à bord |
| `_test_raft_nothing_lost` | 3 000 poses et prises au hasard par trois amis : à chaque geste, sacs + radeau font le même compte, tout tient, la copie faite des seuls messages est celle du serveur ; relu de la sauvegarde : pareil |
| `_test_raft_play` | vraie partie, sur le relief puis en cubes : prolonger le pont, bâtir, prendre, refus dits une fois, radeau d'un autre, révision manquée, monde rouvert |
| `_test_raft_inventory` | poser retire un bloc, casser le rend, un refus ne change rien ; sac plein : casse refusée ; ni glanage ni hache à bord |
| `_test_raft_station_light` | établi à bord utilisable ; lanterne à bord dans les sources ; jamais plus de 12 lampes |
| `_test_raft_rejoin` | déconnecté à bord, radeau déplacé, retour sur le pont ; pont plein : place voisine ; radeau absent : position d'avant |
| `_test_raft_recall` | appel refusé si l'équipage est à bord, permis avec un visiteur ; un grand radeau trouve sa place au large |
| `_test_raft_home` | couchette, H, réveil à bord, radeau immobile **et à 10 blocs/s** ; plus de l'équipage : base ; pas de base : point d'arrivée |
| `_test_raft_sail_aboard` | vraie partie, radeau devenu maison, 10 blocs/s en virant : debout il ne glisse pas (3 cm au plus en 1 s), il saute et retombe à sa place, il marche et saute contre les murs dedans et dehors sans passer au travers ; le dessin suit les blocs sans retenir l'image |
| `_test_raft_jump_aboard` | un saut à 10 blocs/s en *Voyage* garde le passager « à bord » ; une chute de 12 blocs sur le pont coûte toujours 2 crans, premier rapport à 1,5 bloc compris |
| `_test_wind` | même seed et même heure : même vent ; continu ; borné ; nommé d'où il vient ; apport jamais négatif |
| `_test_raft_sail_speeds` | la table §4.1 h, tenue par le serveur ; en arrière, la voile n'y fait rien |
| `_test_raft_sail_rules` | sur le pont, trois cases libres au-dessus qui le restent, hauteur sous une arche, recette, reprise |
| `_test_raft_sail_mesh`, `_test_wind_look` | la toile (largeur entre deux murs, faces, budget de triangles) ; nuages, rafales et vagues suivent un vent qui tourne sans saut |
| `tests/raft_home_tests.gd` (a5) | d'après une vraie partie : la barre garde une place, l'appel épargne les nageurs, se dégager d'une rive, cadence, sa couchette et pas une autre, aller-retour par une version plus ancienne, ce qui se dessine (pont sans jour, toit commencé, lit) ; et en partie : agrandir, la barre, s'allonger, descendre du toit en marche |
| `tests/night_tests.gd` | dormir : la règle, ce qui se dit, seul, de jour, un vrai lit, à deux, un départ, une arrivée, le corps, le jour nouveau, la nuit qui file ; et en partie. Le réseau : `tests/net_peer.gd`, scénario du radeau (l'hôte dort à terre, son invité à bord) |
| `tests/bed_tests.gd` | lits à terre : la définition, la même qu'à bord ; se relever ; la pose, comme une planche ; la nuit, l'un à terre et l'autre à bord ; le corps en *Voyage* ; le dessin ; vu des autres ; et en partie, sur le plat, dans une pente, en cabane, muré, sur le relief puis en cubes |
| `_test_raft_sail_play` | vraie partie : elle se gonfle, retombe, la vergue tourne, le vent est dit au barreur |
| `_test_animals_raft_speed` | passager immobile d'un radeau à 10 blocs/s : calme ; qui court sur le pont : non |
| `_test_raft_states_sparse` | radeau immobile depuis 1 s : au plus un état toutes les 5 s |

Les tests existants du radeau (§2.6) doivent passer **sans être modifiés** à la fin de l'étape
a1 : c'est son contrôle principal. Deux conséquences : les fonctions statiques de `Raft` gardent
leur signature (la forme est un argument facultatif), et un `RaftData.new()` sans structure a le
pont d'origine. Tenu, y compris les
12 boîtes du pont d'origine : la fusion ne sert qu'à un radeau qui a grandi.

### 6.2 Lot 11b

| Test | Ce qu'il prouve |
|---|---|
| `_test_passage_recipe` | refusée par le serveur avant l'embrasement, permise après, permise si la règle des pierres est coupée ; `waystones.json` illisible : refus expliqué, aucune erreur |
| `_test_passage_place` | hors base, base d'un autre, deuxième dans la même base : refus expliqués |
| `_test_passage_travel` | propriétaire et invité passent ; invité jamais venu **ou venu seulement par H**, invité retiré, à la barre, trop loin, avant 5 s : refus |
| `_test_passage_derived` | rechargement : la liste vient des blocs ; totem retiré : destination retirée |
| `_test_passage_arrival` | arrivée murée : autre place libre, sinon refus ; chute oubliée ; pas de distance au carnet |
| `_test_waystone_travel_rule` | fausse dans les deux préréglages et dans un ancien monde ; choix de l'hôte écrit dans `overrides` et relu |
| `_test_waystone_travel` | pierre absente de **son** carnet refusée, même rallumée par un autre ; arrivée hors de la zone protégée |

### 6.3 Lot 11c

| Test | Ce qu'il prouve |
|---|---|
| `_test_hotbar_mixed` | ancienne barre lue ; objet, bloc, inconnu ; pas de doublon ; case 9 intacte ; aller-retour de sauvegarde |
| `_test_hold_item` | on ne montre que ce qu'on a ; clé inconnue : main vide ; dernier exemplaire mangé : main vide |
| `_test_item_shapes` | chaque objet qui a `hold` a un maillage, sous le plafond de triangles |
| `_test_tool_in_bag` | les outils servent depuis le sac, comme au jalon 10 |
| `_test_equipment` | mauvais emplacement, objet absent, objet jeté, inconnus gardés |
| `_test_equipment_mesh` | mêmes surfaces et mêmes pièces qu'avant, 60 triangles au plus par pièce |
| `_test_auto_step` | une marche d'un bloc franchie avec les bottes, deux blocs non ; coupé par l'option |

### 6.4 Lot 11d

| Test | Ce qu'il prouve |
|---|---|
| `_test_mount_data` | toute espèce avec `mount` a siège, vitesses et cadeau ; galop < bride de *Voyage* |
| `_test_befriend` | trois galettes ; effrayé entre deux : on garde le compte du jour ; déjà un compagnon : refus |
| `_test_companion_save` | aller-retour ; espèce inconnue gardée ; rien dans le dossier du monde hors du fichier du joueur |
| `_test_ride_rules` | place en hauteur ; pas à la barre, pas à bord ; H, passage et évanouissement font descendre |
| `_test_ride_eye` | portée, pose dans son propre corps et place libre calculées avec la hauteur montée |
| `_test_ride_speed` | en *Voyage*, 10 s de galop acceptées sans bride, l'estomac vide compris ; à pied, la bride de 5,5 revient |
| `_test_companion_ground` | entre dans la base de son maître, pas dans celle d'un inconnu ; les bêtes sauvages n'y entrent toujours pas |
| `_test_companion_hit` | trois coups, du maître ou d'un autre : sursaut seul, ni méfiance ni fuite du lendemain ; aucun présent |

### 6.5 Lot 11e

| Test | Ce qu'il prouve |
|---|---|
| `_test_balloon_climb` | montée, descente, plafond, posée ; descend seule sans pilote |
| `_test_balloon_wind` | le cap change avec la bande d'altitude ; jamais coincée contre une falaise ; ne sort jamais du monde ; se pose sur l'eau |
| `_test_balloon_fold` | place dégagée exigée ; repli par le propriétaire ; un visiteur ne pilote pas ; déplier ailleurs refusé en vol ou avec l'équipage à bord, permis si un visiteur seul est posé ; toujours un objet et une nacelle au plus, à chaque point d'arrêt entre les deux fichiers |
| `_test_balloon_save` | rechargée à sa place, un passager parti en vol y revient ; B sur l'eau ne la touche pas ; ids en collision réattribués ; ancienne version : ignorée |
| `_test_balloon_fall` | tombé de la nacelle : chute mesurée depuis la hauteur de la nacelle |

### 6.6 Test réseau

`tests/net_peer.gd` et `tools/run_net_test.sh`, dans les deux scénarios existants (*Balade*,
*Voyage*) et, pour 4 et 5, dans un troisième (`raft_host`, `raft_client`). Le client joue
l'invité, l'hôte le propriétaire.

1. L'arrivant reçoit la structure d'un radeau agrandi par l'hôte **avant** son arrivée.
2. L'invité pose et casse à bord ; l'hôte voit les mêmes cellules et la même révision.
3. Un visiteur est refusé avec le message.
4. L'hôte barre à la voile ; l'invité marche et saute sur le pont ; écart entre les deux écrans
   sous 0,5 bloc.
5. L'invité se déconnecte à bord, l'hôte déplace le radeau, l'invité revient à bord.
6. Passage entre deux bases de l'hôte, par l'invité.
7. Hache puis tourte en main : vues par l'autre. Bottes portées : vues par l'arrivant.
8. L'invité monte sur son compagnon : l'autre le voit monté, à la bonne hauteur, et un arrivant
   aussi.
9. Tous deux dans la nacelle pendant 20 s (*Voyage*), sans décrochage.

## 7. Captures

`tools/screenshot.gd`, mêmes prises dans les deux styles (mid-poly et blocs) quand la colonne le
dit. `--only=` accepte ces noms.

| Nom | Sujet | Deux styles |
|---|---|---|
| `11a1_radeau_origine` | le radeau 3 × 4, identique à `1d_radeau` | oui |
| `11a2_contour_pose` | contour en pointillé sur l'eau au bord du pont | oui |
| `11a3_maison_a_bord`, `11a3_maison_dedans` | cabane, établi, feu, voile ; dedans, la couchette | oui |
| `11a4_maison_nuit` | la même de nuit, feu et lanternes | oui |
| `11a5_voile_gonflee`, `11a5_voile_de_travers` | voile vent dans le dos, puis de travers (la forme change, pas la couleur) | oui |
| `11a6_carte_radeau` | symboles sur la carte, le sien et celui d'un autre | non |
| `11b1_recette_grise` | recette de passage grisée avec sa condition | non |
| `11b2_pierre_passage` | la pierre dans une base | oui |
| `11b3_liste_passages` | la liste, avec une base sans pierre | non |
| `11b4_menu_option` | case du voyage entre pierres au menu | non |
| `11c1_barre_mixte` | blocs, hache, tourte et totem | non |
| `11c2_objets_en_main` | trois Passeurs : hache, longue-vue, tourte | oui |
| `11c3_bras_outil` | vue subjective avec la pioche | oui |
| `11c4_equipement` | bottes et lanterne de poche, de nuit | oui |
| `11d1_ambleurs` | troupeau en plaine | oui |
| `11d2_monte` | galop, vue de côté | oui |
| `11d3_compagnon_base` | le compagnon broute près du totem | oui |
| `11e1_montgolfiere_sol` | gonflée au sol, deux Passeurs à côté | oui |
| `11e2_en_vol` | au-dessus de la forêt | oui |
| `11e3_vue_nacelle` | vue de la nacelle : le terrain chargé va jusqu'à la brume | non |

Règles de prise : jamais dans une zone protégée d'une pierre, profil de joueur à part, monde et
heure fixés.

## 8. Étapes

Un commit par étape, message en français. Après chacune, `tools/run_tests.sh` et
`tools/run_net_test.sh` passent et le jeu reste jouable en solo et à plusieurs. « Protocole » :
+1 par rapport à l'étape intégrée avant elle.

### Lot 11a — 8,75 j

| # | Commit | Fichiers principaux | Protocole | Effort |
|---|---|---|---|---|
| a0 | « Sauvegardes : un fichier de radeaux illisible n'est plus écrasé » | `server/world_save.gd`, `server/vehicle_manager.gd`, `server/base_manager.gd`, `server/game_server.gd` (`start`, `save_all`), `tests/vehicle_tests.gd`, `run_tests.gd` (1 ligne) | — | 0,5 |
| a1 | « Radeau : une structure de blocs variable (même radeau qu'avant) » | `core/raft_shape.gd`, `vehicles/block_structure.gd`, `vehicles/mobile_structure.gd`, `vehicles/raft.gd`, `server/vehicle_manager.gd`, `core/raft_waters.gd`, `client/player.gd` (barre, sauts à bord), `client/allure/ouvrages.gd` (ouvrages à bord), `tools/vehicle_bench.gd` | — | 2 |
| a2 | « Construire à bord du radeau » | `server/game_server.gd`, `server/vehicle_manager.gd`, `server/world_save.gd` et `server/vehicle_save.gd` (`vehicles.json`), `client/block_interaction.gd`, `client/hud.gd`, `scenes/game.gd`, `core/blocks.gd` (`aboard`), `server/journal_keeper.gd`, `carnet.json`, `tests/net_peer.gd` | +1 | 2,5 |
| a3 | « Vivre à bord : lumière, établi, couchette, carte, retour à bord » | `client/block_lights.gd`, `core/recipes.gd`, `client/player.gd`, `client/map_view.gd`, `client/camera_rig.gd`, `client/allure/ouvrages.gd`, `core/blocks.gd` (`bunk`), `core/raft_shape.gd` (places à bord), `core/body.gd`, `server/server_player.gd` (`aboard`, `home_aboard`), `server/game_server.gd`, `server/vehicle_manager.gd` (états clairsemés), `scenes/game.gd`, `carnet.json`, `tests/raft_life_tests.gd`, `tests/net_peer.gd` | +1 | 1,75, dont 0,25 au socle (les trois blocs) |
| a4 | « Le vent et la voile » | `core/wind.gd`, `core/blocks.gd` (`sail`, `clear_above`), `core/raft_shape.gd` (mât), `core/recipes.gd`, `server/vehicle_manager.gd`, `server/server_player.gd` (`ground_speed`), `vehicles/raft.gd` (toile), `client/hud.gd` et `client/wind_vane.gd`, `client/allure/` (voile, vent de l'herbe, de l'eau et du ciel), `carnet.json`, `tests/raft_sail_tests.gd`, `tests/net_peer.gd` | +1 | 1,5 |
| a5 | « Documentation et captures du radeau » | `docs/`, `vehicles/README.md`, `CLAUDE.md`, `tools/screenshot.gd` | — | 0,5 |

### Lot 11b — 3,5 j

| # | Commit | Fichiers principaux | Protocole | Effort |
|---|---|---|---|---|
| b1 | « La pierre de passage relie ses bases » | `server/travel_keeper.gd`, `server/game_server.gd` (`_move_player_to`), `core/blocks.gd`, `core/recipes.gd` (`needs`), `client/travel_panel.gd`, `client/bag_panel.gd`, `client/player.gd`, `scenes/game.gd`, `world/block_library.gd`, `carnet.json` | +1 | 2 |
| b2 | « Option de l'hôte : voyager entre les pierres rallumées » | `client/world_options.gd`, `core/world_rules.gd`, `core/constants.gd`, `server/world_save.gd`, `scenes/main.gd`, `scenes/main.tscn`, `core/session.gd`, `server/travel_keeper.gd`, `client/travel_panel.gd`, `run_tests.gd` (ligne 5980) | +1 | 1,25 |
| b3 | « Documentation et captures des passages » | `docs/`, `CLAUDE.md`, `tools/screenshot.gd` | — | 0,25 |

### Lot 11c — 5,25 j

| # | Commit | Fichiers principaux | Protocole | Effort |
|---|---|---|---|---|
| c1 | « Des objets dans la barre » | `core/hotbar.gd`, `server/server_player.gd`, `server/game_server.gd` (`request_set_hotbar`, `request_hold`), `client/block_interaction.gd`, `client/hud.gd`, `client/bag_panel.gd`, `client/remote_player.gd` | +1 | 1,5 |
| c2 | « Ce qu'on tient se voit, et s'utilise » | `core/items.gd`, `content/waystone/items.json`, `client/avatar/passeur_mesh.gd`, `passeur.gd`, `first_person_arms.gd`, `client/block_interaction.gd`, `client/camera_rig.gd` (longue-vue), `core/recipes.gd` | +1 | 1,5 |
| c3 | « Bottes et lanterne de poche » | `server/server_player.gd`, `server/game_server.gd`, `client/avatar/passeur_mesh.gd`, `client/block_lights.gd`, `client/player.gd`, `client/bag_panel.gd`, `core/constants.gd` (`QUALITY_PRESETS`) | +1 | 2 |
| c4 | « Documentation et captures de l'équipement » | `docs/`, `CLAUDE.md`, `tools/screenshot.gd` | — | 0,25 |

Si les outils du jalon 10 (son étape 10) ont été sacrifiés, ils entrent ici avant c2 : +1,5 j et
+1 protocole, d'après son plan.

### Lot 11d — 5,5 j

| # | Commit | Fichiers principaux | Protocole | Effort |
|---|---|---|---|---|
| d1 | « L'ambleur, et comment gagner un compagnon » | `content/waystone/animals.json`, `core/animals.gd` (`mount`), `client/animals/`, `server/animal_keeper.gd`, `server/server_player.gd` (`companion`), `server/game_server.gd`, `carnet.json` | +1 | 1,5 |
| d2 | « Monter son compagnon » | `client/player.gd`, `client/player.tscn`, `client/remote_player.gd`, `client/avatar/passeur.gd`, `avatar_motion.gd`, `client/camera_rig.gd`, `server/server_player.gd`, `server/game_server.gd` | +1 | 2,5 |
| d3 | « Il reste près de nous et vient quand on l'appelle » | `server/animal_keeper.gd`, `server/animal_ground.gd`, `client/player.gd` (B), `client/hud.gd`, `server/journal_keeper.gd` (`by_mount`), `carnet.json` | +1 | 1,25 |
| d4 | « Documentation et captures du compagnon » | `docs/`, `CLAUDE.md`, `tools/screenshot.gd` | — | 0,25 |

Après d2 seul, le compagnon disparaît quand on descend et revient quand on le rappelle :
jouable, moins vivant.

### Lot 11e — 4 j

| # | Commit | Fichiers principaux | Protocole | Effort |
|---|---|---|---|---|
| e1 | « Montgolfière : le serveur la fait voler » | `server/balloon_sim.gd` (pur), `server/vehicle_manager.gd`, `vehicles/balloon.gd`, `core/wind.gd` (bandes), `tools/vehicle_bench.gd` | — | 1,75 |
| e2 | « Montgolfière : la gonfler, la piloter, embarquer » | `content/waystone/items.json`, `core/recipes.gd`, `server/game_server.gd`, `client/player.gd`, `client/hud.gd`, `client/map_view.gd`, `scenes/game.gd`, `server/journal_keeper.gd` (`by_air`), `carnet.json` | +1 | 1,75 |
| e3 | « Documentation et captures de la montgolfière » | `docs/`, `CLAUDE.md`, `tools/screenshot.gd` | — | 0,5 |

## 9. Critères d'acceptation

**11a**
1. Un monde d'avant le jalon s'ouvre : même radeau, même place, tests existants du radeau verts
   sans modification à la fin de a1.
2. En partant d'un radeau neuf, on bâtit en jeu une cabane fermée de 30 blocs sans sortir du
   pont.
3. On ferme et on rouvre : chaque bloc, la lanterne allumée et le joueur à bord sont là.
4. `vehicles.json` abîmé à la main : le jeu s'ouvre, le dit, et le fichier reste intact.
5. Quatre joueurs marchent sur un radeau à 10 blocs/s sans décrocher (écart < 0,5 bloc).
6. Banc : 8 grands radeaux sous 0,3 ms par pas ; 0,5 pour la pire des formes, un pont tout en
   dents (§5.2).
7. Un visiteur ne peut ni casser ni poser à bord ; il peut monter et barrer.

**11b**
1. Impossible de fabriquer la pierre avant l'embrasement, même avec un client modifié.
2. On passe d'une base à l'autre en moins de 2 s, sur un sol libre, à pied.
3. Option éteinte (cas par défaut) : aucune trace du voyage entre pierres à l'écran.
4. Option allumée : seules les pierres de son propre carnet sont proposées.

**11c**
1. Une barre d'avant s'ouvre à l'identique ; une barre avec objets survit à un aller-retour par
   une version sans ce lot.
2. Hache, longue-vue et tourte sont reconnaissables à 10 blocs, dans les deux styles.
3. Retirer tous les objets de la barre ne change rien à ce qu'on peut faire.

**11d**
1. De la rencontre au premier galop en moins de 10 minutes, sans lire de documentation.
2. Un galop de 200 blocs en plaine sans s'arrêter à une marche d'un bloc.
3. Aucun moyen de perdre ou de blesser son compagnon (déconnexion, chute, H, évanouissement,
   base retirée).

**11e**
1. Un trajet choisi d'avance (plaine → montagne) se fait en changeant deux fois d'altitude.
2. Trois joueurs volent 5 minutes en *Voyage* sans décrocher de la nacelle.
3. La montgolfière oubliée se récupère toujours.

**Partout** : aucune erreur ni avertissement nouveau, tests et test réseau verts, solo et hôte
identiques, textes sans touche écrite en dur, captures relues dans les deux styles.

**Comment vérifier** : le test réseau n'a que deux processus (`tools/run_net_test.sh`). Au-delà de
deux joueurs, les autres sont simulés au serveur, comme dans les bancs du jalon 10. Les critères
en minutes (11d 1, 11e 1) se jugent en partie d'essai, à la main.

## 10. Ordre de sacrifice

Du premier coupé au dernier :

1. **11e** en entier (−4 j). Le vent reste utile à la voile.
2. Longue-vue, puis marche automatique des bottes (−0,5 j).
3. Le compagnon au sol, d3 (−1,25 j) : il n'existe que monté.
4. Le voyage entre pierres, b2 (−1,25 j) : éteint par défaut, peu le verront.
5. La couchette et le chez-soi à bord (−0,5 j).
6. L'équipement porté, c3 (−2 j).
7. **11d** en entier.
8. La voile, a4 : le radeau reste à 5 blocs/s, mais on l'habite.

**Jamais sacrifiés** : a0 (il corrige un défaut présent), les lignes du tableau de sauvegarde,
les droits de construction, le contrôle « rien ne se détache », le test réseau de chaque lot
livré.

## 11. Risques et parades

| Risque | Gravité | Parade |
|---|---|---|
| Murs d'une cabane en mouvement qui poussent ou coincent le joueur | haute | essayer dès a1 un radeau bâti par le test, à 10 blocs/s et en virage ; boîtes fusionnées ; joueur coincé remis sur le pont le plus proche |
| Un passager « glisse » à grande vitesse (retard du réseau) | haute | position dans le repère du radeau déjà en place ; saut compté à bord ; mesure dans le test réseau |
| Une construction perdue par une sauvegarde | haute | a0 avant tout ; `vehicles.json` écrit avant ; matrice testée ligne par ligne |
| Test de flottaison trop cher ou troué | moyenne | contour comparé à la grille pleine sur 200 formes ; banc |
| Radeau géant coincé dans une crique | moyenne | marche arrière, B qui cherche au large, virage qui vérifie avant de tourner |
| Vol ou destruction par un visiteur | moyenne | droits par l'équipage ; barre d'un visiteur permise comme aujourd'hui (question 4) |
| La pierre de passage tue le voyage | moyenne | après le dénouement seulement, entre ses propres bases, les deux bouts portés à pied |
| Joueur monté : collisions, caméra, pose de blocs faux d'une hauteur | moyenne | une seule source pour la hauteur (`ServerPlayer` et `Player` lisent la même fonction pure) ; tests d'œil et de corps |
| Trop de mécaniques d'un coup | moyenne | lots séparés ; chaque nouveauté annoncée par une piste du carnet, une à la fois |
| La montgolfière montre le bord du terrain | moyenne | plafond relatif de 45 blocs, brume ; capture `11e3` |
| `run_tests.gd` et `game_server.gd` touchés par plusieurs chantiers | moyenne | §14 : fichiers de tests à part, `TravelKeeper` et `balloon_sim` hors de `game_server.gd` |
| Ressemblance avec un jeu existant | basse | l'ambleur, la voile de laine et le vent par bandes sont décrits ici ; noms et formes relus à d1 et e1 |

## 12. Questions à trancher

**Tranché le 22 décembre 2026 : les choix ★ sont retenus**
(`docs/ordonnancement.md` §9).

Sans réponse, la construction suit l'option ★. Aucune n'exige de service payant ni de compte
externe.

| # | Question | ★ Recommandation | Autre choix | Poids |
|---|---|---|---|---|
| 1 | Dans quel ordre livrer ? | **11a, 11b, 11c, 11d, 11e**, chacun livré seul | commencer par la monture (elle attend la fin du jalon 10) | haute |
| 2 | Sur terre : monture ou chariot ? | **Monture**, comme état du joueur (§3.3) | chariot : plus cher, demande des routes | haute |
| 3 | Peut-on avoir son chez-soi sur le radeau (H et réveil à bord) ? | **Oui**, par la couchette, pour l'équipage, une seule maison à la fois | non : le radeau reste un transport | haute |
| 4 | Qui peut bâtir sur un radeau ? | **Le propriétaire et les invités de ses bases** ; les autres montent et barrent | tout le monde ; ou une liste d'invités propre au radeau (+0,75 j) | moyenne |
| 5 | Taille maximale ? | **9 × 12 au sol, 6 de haut, 240 blocs** | 7 × 10 si le banc le demande | moyenne |
| 6 | Le vent peut-il ralentir ? | **Jamais** : une voile aide toujours | vent contraire vraiment gênant | basse |
| 7 | La pierre de passage : quand, et vers où ? | **Après l'embrasement ; vers ses bases et celles où l'on est invité et déjà venu** ; recette visible en gris avant | seulement ses propres bases ; ou disponible dès le début | moyenne |
| 8 | Le voyage entre pierres : réglable sur un monde existant ? | **Oui, par l'hôte au menu ; éteint par défaut dans les deux préréglages** | seulement à la création | moyenne |
| 9 | Jusqu'où va l'équipement ? | **Deux emplacements, effets doux** (lumière, marche d'un bloc) | purement décoratif ; ou plus d'emplacements plus tard | moyenne |
| 10 | La bête de monte et son nom | **L'ambleur**, bête de plaine aux épaules de joncs | un autre nom ou une autre silhouette, à dire avant d1 | moyenne |
| 11 | Garde-t-on la montgolfière dans ce jalon ? | **Oui, en dernier**, coupée sans regret si le reste déborde | la reporter dès maintenant (−4 j) | moyenne |

## 13. Règles à ajouter à `CLAUDE.md`

À écrire dans le dernier commit de chaque lot.

- **Véhicules** : `raft_id` d'un joueur désigne **toute** structure mobile. Une référence
  durable à un radeau passe par la clé de son propriétaire, jamais par son id. Formes et règles
  dans `core/raft_shape.gd` (pur) ; le pont d'origine (12 planches) ne se casse ni ne se
  remplace ; rien ne se détache jamais. Bâtir à bord passe aussi par les deux `build_refusal`,
  pour la colonne sous la case. « À bord » (1,6 bloc) n'est pas « appui » (0,3 bloc). Une arrivée à
  bord se donne dans le repère du véhicule. Tout parcours des véhicules filtre par `kind`.
- **Sauvegarde des véhicules** : `vehicles.json` (structure, palette de clés texte) écrit avant
  `rafts.json`, qui garde son format d'origine pour les anciennes versions ; position de
  `rafts.json` prioritaire ; fichier illisible jamais réécrit.
- **Bloc permis à bord** : réglage `aboard` de `Blocks.DEFS` (`both`, `only`, `never`). Tout ce
  qui cherche un bloc posé (poste, lumière) regarde aussi les radeaux.
- **Vent** : `Wind.at` (pur : seed, heure, bande d'altitude) ; jamais envoyé ; il ne
  pénalise jamais.
- **Voyages** : toute téléportation décidée par le serveur passe par
  `GameServer._move_player_to`. Un raccourci ne relie que des lieux où le joueur est allé, et
  part toujours d'une pierre. `waystone:waystone_travel` : faux par défaut.
- **Recettes** : condition par `needs` (clé texte), vérifiée par le serveur, montrée en gris et
  jamais cachée.
- **Barre** : une case est `AIR`, un id de bloc ou une clé d'objet. Un objet dans le sac sert
  autant que dans la barre. Ce qui est montré en main ou porté est vérifié à l'arrivée ; la
  pièce portée reste dans l'inventaire.
- **Monture** : état du joueur (réglage `mount` de l'espèce), jamais un véhicule ; hauteur de
  l'œil et du corps par une seule fonction partagée ; vitesse sous
  `VOYAGE_MAX_HORIZONTAL_SPEED`. Le compagnon est dans le fichier du joueur et ne peut être ni
  perdu ni blessé ; un coup ne lui fait qu'un sursaut.
- **Deux fichiers, jamais un transfert** : un objet qui se déploie dans le monde reste dans
  l'inventaire ; ce qui est dehors n'en est que l'image.
- **Tests** : les tests purs d'un domaine peuvent vivre dans un fichier à part, appelé par
  `tests/run_tests.gd`.

## 14. Construire en parallèle

### 14.1 Fichiers partagés touchés

| Fichier | 11a | 11b | 11c | 11d | 11e | Risque de conflit |
|---|---|---|---|---|---|---|
| `core/constants.gd` | RAFT_*, vent | passage | équipement, qualité | monture | montgolfière | moyen : un bloc par lot, en fin de fichier |
| `core/blocks.gd` | 2 blocs, `aboard` | 1 bloc | — | — | — | **fort** : les trois ids (30 à 32) sont posés d'avance par le socle commun ; restent les réglages |
| `core/recipes.gd` | poste à bord, 2 recettes | `needs` | 3 recettes | — | 1 recette | fort avec le jalon 10 (étapes 5, 6 et 10) |
| `server/game_server.gd` | construire, retour à bord | `_move_player_to` | barre, main, équipement | monter | déployer | **fort** avec tous les jalons |
| `server/server_player.gd` | `aboard`, `ground_speed` | — | barre, `equipment` | `companion` | — | fort avec le jalon 10 |
| `server/vehicle_manager.gd`, `vehicles/*` | tout | — | — | — | e1, e2 | faible : le jalon 10 n'y touche presque pas |
| `server/world_save.gd`, `base_manager.gd` | a0, a2 | b2 | — | — | — | faible avec le jalon 10, moyen avec le jalon 13 |
| `scenes/game.gd` | messages | messages | messages | messages | messages | moyen : ajouts, peu de réécritures |
| `client/player.gd` | barre, B | E | marche auto | **réécrit en partie** | pilotage | fort |
| `client/block_interaction.gd` | visée à bord | — | main, clic droit | — | — | fort avec le jalon 10 (étape 6) |
| `client/hud.gd`, `bag_panel.gd` | aides | recette grise | barre, « Sur moi » | aides | aides | moyen |
| `client/avatar/*` | allure | — | objets, pièces | pose montée | — | moyen |
| `client/block_lights.gd`, `map_view.gd`, `camera_rig.gd` | oui | — | ceinture, zoom | caméra | carte | faible ; moyen avec le jalon 12 (qui s'attache aux mêmes objets) |
| `world/block_library.gd` | 2 motifs | 1 motif | — | — | — | faible |
| `content/waystone/*.json` | carnet | carnet | objets | bêtes, carnet | objets, carnet | moyen : ajouts en fin de section |
| `tests/run_tests.gd` | 1 ligne d'appel par fichier de tests, tests figés du §2.6 | idem | idem | idem | idem | fort si l'on écrit dedans, faible avec les fichiers à part |
| `tests/net_peer.gd`, `tools/screenshot.gd` | oui | oui | oui | oui | oui | moyen |
| `project.godot` | — | — | — | — | — | aucun : pas de touche nouvelle |
| `CLAUDE.md`, `docs/cadrage.md` | fin de lot | fin de lot | fin de lot | fin de lot | fin de lot | faible |

### 14.2 Faisable avant la fin du jalon 10

| Travail | Quand | Pourquoi c'est sûr |
|---|---|---|
| **a0** entière | tout de suite | le jalon 10 ne touche ni aux radeaux ni aux bases sur disque ; une petite fusion dans `game_server.gd` |
| **a1** entière | tout de suite | `vehicles/*` et `vehicle_manager.gd`. Seul point commun : les colonnes couvertes par un radeau, lues par `animal_ground` (étape 3 du jalon 10) : garder le nom et le sens de `covers_columns` |
| `core/wind.gd` et ses tests (0,25 j de a4) | tout de suite | fichier neuf, pur |
| Droits d'équipage, encodage et `vehicles.json` (0,75 j de a2) | après a1 | serveur seul, sans interface |
| Liste des passages déduite des blocs (0,25 j de b1) | tout de suite | fichier neuf, pur |
| e1, simulation de la montgolfière | après a1 et `wind.gd` | fichier neuf, pur ; à ne lancer que si la question 11 est tranchée « oui » |

Soit environ **3,75 j** sans attendre, **5,5 j** avec e1. **Rien de ceci ne doit être mesuré ni
testé sur la machine pendant que le jalon 10 y mesure ses performances.**

### 14.3 Ce qui attend, et quoi

| Étape | Attend |
|---|---|
| a2 (visée et pose) | jalon 10 étape 6 (`block_interaction.gd`, visée des bêtes), puis le socle commun |
| a3 | jalon 10 étape 5 (postes de recette par clé) et étape 7 (repos au coin du feu) ; le réveil est déjà là (étape 2) |
| a4 | jalon 10 étape 3 (`ground_speed`) et étape 6 (la toison existe à l'étape 5 mais ne s'obtient qu'en approchant une chèvre) |
| b1 | jalon 10 étape 5 (recettes) et le commit des trois blocs (socle commun) |
| b2 | jalon 10 étape 3 (`session_overrides` dans `world_rules.gd`) |
| c1, c2, c3 | jalon 10 étapes 5, 6, 7 et 10 |
| d1 à d3 | jalon 10 étapes 3, 4, 6, 8 et 9 ; pas la 11 |
| e2 | a4 ; mieux après c2 (objet utilisable en main) |

Entre lots : 11a et 11b peuvent se construire **en même temps**. 11d ne dépend pas de 11c, mais
tous deux touchent fort `client/avatar/` et `client/player.gd` : l'un après l'autre.

Avec les autres jalons : le 12 (sons) ne bloque rien ici et avance très bien **en même temps** que
11a et 11b. Celui qui passe en second branche les sons de bord : `receive_raft_block` appelle
`BlockSounds`, le feu et les pas suivent la structure du radeau, une entrée `movers` par transport
(plan du 12, §4.8). Le 13 (serveur dédié) profite de a0 et a2
(véhicules sauvés sans client), mais touche aussi l'envoi des radeaux : un seul filtre et un seul
rappel, pour tous les véhicules. Le socle commun a déjà posé `GameLink` et l'entrée unique des RPC
(`_admit`) : chaque `receive_*` d'ici s'y déclare, chaque `request_*` commence par elle. S'il est
passé avant, chaque RPC prend sa ligne dans `RPC_LIMITS` (bâtir à bord **partage** le seau de casser
et poser), et bâtir à bord émet les **mêmes** événements que bâtir à terre (`block.break?`,
`block.place?`), avec le champ `vehicle` en plus : sinon un mod qui interdit de casser serait
contourné. Le 14 (packs) **ignore** `mount`, `hold` et `wear` dans sa première
version, avec un avertissement ; s'il est passé avant, les recettes sont dans `recipes.json`, qui
connaît `needs`. Le 15 exclut l'équipement et la montgolfière du balluchon, remplit
`_leave_refusal` et met ses options dans le panneau de b2.

### 14.4 Règles d'intégration

1. Une branche et un dossier de travail par lot ; intégration **étape par étape**, jamais un lot
   entier d'un coup.
2. `PROTOCOL_VERSION` : à l'intégration, valeur de la branche principale + 1, jamais un numéro
   écrit à l'avance. `WIND_SALT` : 15, réservé une fois pour toutes (`ordonnancement.md` §3.2).
3. Ids de blocs : les trois du jalon (30 `sail`, 31 `bunk`, 32 `passage_stone`) en un seul commit
   du socle, sur la branche principale, une fois le jalon 10 fini. Un monde d'essai créé avec
   d'autres ids ne s'ouvrira plus (§4.0) : le jeter.
4. En cas de conflit dans `run_tests.gd`, garder les deux côtés, puis relancer la suite complète
   et le test réseau avant de valider.
5. Un seul chantier à la fois lance Godot sur la machine de mesure.

## 15. Hors périmètre

| Reporté | Pourquoi |
|---|---|
| Coffres, à terre ou à bord | aucun coffre n'existe ; c'est un sujet entier (droits, transferts, sauvegarde) qui mérite son étape |
| Chariot, routes | §3.3 ; à revoir avec les coffres |
| Élevage, reproduction, plusieurs compagnons | un seul suffit au transport |
| Zone protégée à bord (totem) | une zone qui bouge croiserait celles des autres |
| Sons de la voile, de l'ambleur, du brûleur | jalon 12 |
| Météo, tempête | le vent reste doux ; plus tard s'il y a une météo |
