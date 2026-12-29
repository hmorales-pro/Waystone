# Plan du jalon 11 — transports avancés

Statut : le lot 11a est construit (§4.1, protocole 37), la pierre de passage aussi (§4.2, étapes
b1.1 à b1.7, protocole 38), et trois livraisons de retours de jeu (§4.8, protocole 39, puis 40 pour le toit
qui touche un arbre, 41 pour la terre remuée, 44 pour l'arbre qui repousse ; §4.9, protocole 45, la mer
vivante). Le voyage entre pierres de
chemin l'est aussi (b2.1 et b2.2, protocole 43), et le lot 11c (§4.3, protocole 47, version 0.18.0).
Restent les lots 11d et 11e, à relire avant de construire : ils ont été écrits d'après une copie figée du dépôt, jalon 10 aux
étapes 1 et 2 sur 12, le reste considéré comme construit d'après `docs/plan_jalon10.md`.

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
| **11b** Les passages | pierre de passage entre ses bases ; voyage entre pierres rallumées (option de l'hôte) | 5,75 j | jalon 10 étapes 3, 5 et 6, puis le socle commun |
| **11c** En main et sur soi | objets dans la barre, objet vu en main par tous, équipement porté | 5,25 j | jalon 10 étapes 5, 6, 7 et 10 |
| **11d** Le compagnon de route | une bête qui se laisse monter | 5,5 j | jalon 10 étapes 3, 4, 6, 8 et 9 |
| **11e** La montgolfière | voler avec le vent, à plusieurs | 4 j | 11a (a1 et a4) ; 11c conseillé |
| **Total** | | **29,25 j** | |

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
3. *Après l'embrasement de la Pierre-Mère.* La pierre de passage attendait dans mon sac depuis le
   premier jour, « une fois la Pierre-Mère embrasée » : je peux enfin la tailler. J'en obtiens deux.
   J'en pose une dans ma première base et l'autre dans celle que j'ai bâtie à l'autre bout du
   monde : une petite barque se met à flot dans chaque vasque. J'appuie sur E : je suis dans l'autre
   maison.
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
| Espace, C | sauter, se hisser hors de l'eau, remonter ; descendre (sous l'eau, en vol, en photo) | dans la nacelle : monter, descendre |

Aucune touche nouvelle pour les transports (C, `descend`, est venue avec le §4.8) (l'action de B garde son nom interne,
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
  `tests/run_tests.gd:5980` vérifie qu'elle n'est dans aucun préréglage. L'étape b2.1 change ce
  test exprès.
- `server/world_save.gd:130` `settle_body_choice()` et `scenes/main.gd:155-168` : un choix de
  l'hôte sur un monde existant, posé au menu juste avant d'ouvrir. L'option du voyage entre pierres,
  elle, se change monde fermé, autant de fois qu'on veut (§4.2 i).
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
depuis n'importe où. H (retour à la base) reste permis de partout ; il n'arrive plus de l'autre côté
d'un mur (§4.2 f).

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
| `form`, `carved` | la forme de l'objet, en main, sur l'icône et posé ; la voile, la couchette et la pierre de passage (`"basin"`) ont la leur. `dress` ne sert qu'aux pierres de chemin |
| `grain` | matière d'un bloc sculpté : `"wood"` par défaut, `"stone"` (pierre de passage) |
| `passage` | vrai pour la pierre de passage : règles de pose et de voyage du §4.2 |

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

Deux livraisons, dans cet ordre : **b1**, la pierre de passage, **construite** (a à g, j et k ;
protocole 38) ; **b2**, le voyage entre pierres de chemin rallumées, option du monde éteinte par
défaut, **construite** (h et i ; protocole 43). b1 est entière sans b2. Dans les deux cas le
serveur décide **au moment de partir**, jamais d'après ce que l'écran montrait.

#### a) Fabriquer, poser, prendre

- Bloc `waystone:passage_stone` (32), `aboard: "never"`, casse normale. On retire `reserved`, on
  l'ajoute à `PLACEABLE`.
- **Recette** : 8 pierres taillées, 4 mousses luisantes, 2 verres, 4 argiles, 2 troncs → **2
  pierres**, à l'établi ou au totem. Une seule ne mènerait nulle part : on en taille deux qui se
  répondent.
- **Condition** : champ `needs: "waystone:mother_lit"`, liste **fermée** `Recipes.NEEDS`, jugée par
  une seule fonction pure (`Recipes.need_of`) chez le serveur et dans le sac.

| La Pierre-Mère | La recette | Refus du serveur (« Fabrication : %s. ») |
|---|---|---|
| dort | attend | « une pierre de passage se fabrique une fois la Pierre-Mère embrasée » |
| est embrasée (`mother.lit`, même sans bloc) | permise | — |
| la **règle** des pierres est coupée, qu'il y ait des pierres ou non | permise | — |
| inconnue (`waystones.json` illisible, pose reportée) | attend | « les pierres de chemin dorment pour cette partie » |
| condition d'une version plus récente | refusée, jamais oubliée | « cette recette vient d'une version plus récente du jeu » |

Dans le sac, la ligne est là dès le premier jour, sans bouton, avec à droite « une fois la
Pierre-Mère embrasée » ; « Nouvelle recette possible » ne la nomme pas tant qu'elle attend.

- **Poser** : après les refus de tout bloc (chez un autre, zone d'une pierre de chemin, à bord), un
  bloc au réglage `passage` demande :

| Cas | Refus |
|---|---|
| `bases.json` illisible | « Les pierres de passage dorment pour cette partie. » |
| hors de toute base | « Une pierre de passage se pose dans une base, autour d'un totem. » |
| il y en a déjà une dans cette base | « Une pierre de passage est déjà là : une par base suffit. » |
| aucune place debout autour, sans traverser de mur | « Une pierre de passage demande une place libre à côté d'elle, pour y arriver. » |

La même fonction pure chez le joueur : l'aide, le repère à la craie et le clic disent ce que dira le
serveur. Elle se demande plusieurs fois par image et cherche une place : sa réponse est gardée par
case (`WS.ZONE_ANSWER_TIME`), oubliée dès qu'un bloc change. On ne dit jamais « chez toi » : pour
qui vit sur son radeau, chez lui, c'est à bord.

- **Prendre** : tout membre de la base, comme tout bloc d'une base ; n'importe qui si elle n'est
  plus dans aucune base. Elle va dans le sac de qui la prend.
- Deux pierres dans une base arrivent quand même (totem retiré puis refondé autour). On **part** des
  deux ; on **arrive** à la plus proche du totem, puis dans l'ordre des coordonnées.

#### b) Où elle mène

Aux bases dont on est **membre** (propriétaire ou invité), où l'on est **déjà venu**, et qui ont une
pierre de passage. Être membre suffit aussi pour partir : devant la pierre de Zoé, son invité voit
**ses propres** destinations. Savoir si une base est la sienne ne sert qu'à l'ordre de la liste.

- **Déjà venu** : *le serveur t'y a vu*, au relevé d'une fois par seconde (`JournalKeeper`), d'où
  que tu viennes, invité ou non ; sa propre base compte toujours. Un ami invité pendant qu'il est là
  n'a donc rien à refaire. Rien n'est relevé pendant l'attente qui suit un déplacement (§ f).
- **Monde d'avant ce lot** : à la première entrée d'un joueur dont le fichier existe sans
  `visited_bases`, toutes les bases où il est membre comptent comme déjà vues : l'ami qui a bâti la
  maison n'a pas à y retourner. Un pseudo invité d'avance et jamais entré n'a pas de fichier : il
  fera la route.
- H ne doit pas ouvrir de trou : `handle_set_home` refuse une base d'ami où l'on n'est jamais venu
  (« Va d'abord à « %s » : ensuite, elle pourra être ton chez-toi. »). À l'écran on choisit son
  chez-soi en visant le totem : ce refus ne s'y voit pas.
- La liste **ne passe pas par le réseau** : le joueur a tous les blocs posés et toutes les bases, il
  la déduit par la même fonction pure que le serveur (`Passages`). Seul « déjà venu » lui est
  envoyé.

#### c) Passer : les contrôles du serveur

Dans l'ordre ; le premier qui refuse parle, et l'on ne bouge pas.

| # | Contrôle | Phrase |
|---|---|---|
| 0 | le joueur n'est pas encore arrivé d'un déplacement (§ f), ou il est parti il y a moins d'une seconde | muet : c'est un second appui |
| 1 | `_leave_refusal(p)` (vide ici ; le jalon 15 la remplit) | celle du jalon 15 |
| 2 | à la barre d'un radeau | muet : E lâche la barre |
| 3 | `bases.json` illisible | « Les pierres de passage dorment pour cette partie. » |
| 4 | à portée de l'œil : la distance seule, rien n'est modifié | « Approche-toi de la pierre de passage. » |
| 5 | c'est bien une pierre de passage | « Cette pierre n'est plus là. » |
| 6 | elle est dans une base | « Cette pierre n'est dans aucune base : reprends-la, et pose-la près d'un totem. » |
| 7 | dont on est membre | « Cette pierre est celle de %s : il faut y être invité. » |
| 8 | la destination existe | « Cette base n'est plus là. » |
| 9 | on en est membre | « Tu n'es plus invité dans cette base. » |
| 10 | ce n'est pas la même | muet |
| 11 | elle a une pierre | « « %s » n'a pas encore de pierre de passage. » |
| 12 | déjà venu | « Va une première fois à « %s » : ensuite, la pierre t'y mènera. » |
| 13 | une place à l'arrivée | « Il n'y a plus de place à côté de la pierre de « %s ». » |

**Une seule attente**, d'une seconde (`WS.MOVE_REST`), muette, commune à H, aux passages et au
voyage entre pierres : aucun compte à rebours, on revient aussitôt si l'on veut. Un refus ne la
relance pas. Elle est dans les `request_*`, pas dans les `handle_*`.

Permis exprès : passager d'un radeau amarré à portée, assis, couché, en l'air (la chute s'oublie),
le ventre vide. Le radeau et la bête qui suivait **ne suivent pas** ; au lot 11d, on descend de sa
monture avant de partir (`_move_player_to`).

#### d) La forme, et ce qu'elle dit

Une **vasque** de pierre claire à hauteur de taille, au bord irrégulier, un peu d'eau peinte, et une
petite barque par lieu où elle mène. Ni or, ni œil, ni turquoise : ce sont les signes des pierres de
chemin.

| Pour qui regarde | Ce qu'on voit |
|---|---|
| elle ne mène nulle part, ou il n'est pas membre de cette base | l'eau dort ; une barque sans voile tirée sur le bord |
| elle mène à n lieux | n barques à flot, voile levée, qui tournent ; cinq au plus |
| quelqu'un part, quelqu'un arrive | une barque s'éloigne ; une barque revient ; l'eau se ride |
| un lieu de plus s'ouvre à lui, sous ses yeux (sa seconde pierre posée, une invitation) | sa barque arrive, comme au retour de quelqu'un |
| la nuit | une lampe ambre en tête de mât, une petite lumière autour |

- L'état se lit par la forme, jamais par la couleur seule. Il dépend de qui regarde : il n'est **ni
  dans l'id du bloc, ni dans le maillage des ouvrages**, mais dans un nœud du client
  (`client/passage_boats.gd`), un MultiMesh par vasque proche, tourné par le shader et refait
  seulement quand la liste change.
- Un bloc posé juste au-dessus : barques sans voile (les mâts le traverseraient). Le nœud écoute
  donc aussi la case au-dessus de chaque pierre (`World.block_changed`).
- **Les autres** : un joueur qui saute de plus de 8 blocs est déjà replacé d'un coup
  (`RemotePlayer.set_state`). Départ et arrivée se montrent seulement si les **deux** bouts du saut
  sont près d'une vasque, dans deux bases différentes ; un retour par H ou un évanouissement ne
  montre rien. Aucun message de plus.
- Réglages du bloc : `form: "basin"` et `carved` (comme l'établi : il se pose tel que son icône le
  montre), `grain: "stone"` (un bloc sculpté a sinon le fil du bois), `passage`, `light` avec une
  hauteur `height` (0,5 par défaut). En main et sur l'icône, la vasque **et une barque**.
- **En cubes** : le cube marqué reste, son motif devient une petite barque dans les deux atlas ; les
  barques à flot se posent sur son dessus.

#### e) E, l'aide et « Où aller ? »

Ordre de E et de l'aide : se relever, totem, pierre de chemin, **pierre de passage**, bête, lit,
barre.

| Devant une pierre de passage | L'aide | E |
|---|---|---|
| un seul lieu ouvert, aucun autre qui demande d'y aller d'abord | `E` rejoindre « La cabane du haut » | on part |
| plusieurs lieux, ou un seul et une base « où aller une première fois » | `E` choisir où aller | la liste |
| rien d'ouvert, une base reliée où l'on n'est jamais venu | « Va une première fois à « Base de Zoé » : ensuite, la pierre t'y mènera. » | — |
| rien, mais on est membre d'une autre base, sans pierre | « Pose une pierre de passage à « La cabane du haut » aussi : elles se répondront. » | — |
| rien ; c'est la base d'un ami, dont les autres bases reliées ne nous sont pas ouvertes | « Elle mène aux autres bases de Zoé : demande-lui de t'y inviter. » | — |
| rien, et aucune autre base | « Fonde une autre base (un totem), et poses-y aussi une pierre de passage : elles se répondront. » | — |
| dans une base dont on n'est pas membre | « La pierre de passage de Zoé. » | — |
| dans aucune base | « Cette pierre n'est dans aucune base : reprends-la, et pose-la près d'un totem. » | — |
| `bases.json` illisible, avant toute autre ligne | « Les pierres de passage dorment pour cette partie. » | — |

— : E ne fait rien, l'aide le dit déjà ; il ne passe pas à la suite (la barre n'est pas proposée non
plus).

**Le pied compte pour la pierre.** Là où le sol montré est plus bas que la grille (la boue d'un
marais), le regard touchait sous elle le sol qu'elle couvre : l'aide disait « prendre », et l'on
prenait la terre. Viser le pied d'un bloc sculpté (`carved`), c'est le viser (`ReliefView.aim`) ;
pas celui du totem, où qui creuse perdrait sa base.

- **« Où aller ? »** (`client/travel_panel.gd`, modèle `base_panel.gd`) : une ligne par lieu, son
  nom et « montagne · au nord-est, à 320 blocs » (« chez Zoé · … » pour un ami, « tout près » sous 20
  blocs) : sans nom choisi, deux bases se reconnaissent à leur contrée.
  Ses bases d'abord, puis celles des amis, de la plus proche à la plus lointaine ; puis les lieux
  fermés, en texte, avec leur raison : « vas-y une première fois », « pas encore de pierre de
  passage ». Flèches, Entrée, Échap ou E. La liste suit ce qui change et se ferme si elle se vide.
  Jamais deux panneaux ouverts : elle entre dans chaque liste de `Hud` (`is_panel_open`,
  `close_everything`…) ; une carte de texte, qui passe au même endroit, attend qu'elle se ferme.
- **Carte** : une petite coupe avec le nom des bases que l'on peut rejoindre, au bout le plus proche
  de la base, et sa légende seulement s'il y en a une. Un nom ne couvre ni un autre nom, ni une
  autre base, tant qu'il reste une place autour. On ne part jamais de la carte.

#### f) Départ, arrivée, et une seule porte

- **`GameServer._move_player_to`** est la seule porte de tout déplacement décidé par le serveur : H,
  évanouissement, passages, voyages, essai du filon. Elle lâche la barre et le dit, pose à terre ou
  à bord, reprend le suivi, finit l'émote, laisse la bête, oublie la marche des filons. L'appelant
  envoie ensuite `receive_teleport` ou `receive_fainted`. `_leave_refusal(p) -> String` est demandée
  **avant** par H, les passages et le voyage : ici toujours `""` ; le jalon 15 y met ses refus. Un
  seul endroit, sinon un passage servirait à s'échapper là où H est refusé.
- **Rapports d'avant** : à terre, un rapport de position parti avant le déplacement tirait le joueur
  en arrière chez le serveur (mesuré : 24 blocs à 400 ms de retard en *Balade*). Le serveur retient
  d'où l'on part et ignore, le temps de `WS.BODY_TELEPORT_GRACE` au plus, un rapport **plus proche
  du départ que de l'arrivée** (`ServerPlayer.waits_ashore`, à part de `waits_aboard`) : un paquet
  perdu en plein vol ne bloque donc rien.
- **La place** (`core/standing.gd`, pur, le même calcul que pour se relever d'un lit) : de proche en
  proche depuis la pierre, ses côtés d'abord, 3 cases au plus, **sans traverser un bloc** : deux
  cases d'air sur un sol plein, dans la zone de cette base, pas dans un radeau, ni sur la pierre, ni
  sur la tête du totem. D'abord là où le sol montré est à un demi-bloc de la grille au plus.
- **H n'arrive plus de l'autre côté du mur** : même recherche depuis le totem, à sa hauteur ou plus
  bas d'abord, puis plus haut, et sur sa tête en dernier ; rien de libre, celle d'aujourd'hui.
- **À l'écran** : après un passage ou un voyage, le voile de l'arrivée se pose **toujours**, bases
  voisines comprises (l'image ne saute jamais), avec « Vers « La cabane du haut »… » et le petit
  paysage de la contrée. Il se retire dès que relief et forêt sont là, sans attendre le lointain.
  Après H, il ne vient que si le pays manque, comme aujourd'hui, et dit aussi où l'on va ; au point
  de départ, sans base ni pierre sous les pieds, « Le pays se dessine… ».
- **On arrive tourné vers la vasque** : la barque qui accoste se voit. H garde le regard qu'on
  avait. La demande retenue pour cela est consommée par tout déplacement reçu, oubliée par H et par
  un évanouissement, et ne sert que si l'on est posé près du lieu demandé.
- **Un lieu à la fois** : au départ, les messages qui disaient où l'on était s'en vont ; à l'arrivée,
  « Te revoilà à « … ». », et la contrée seulement si le carnet ne la connaît pas (le voile vient de
  la montrer).

#### g) Comment le jeu l'apprend

*Une base ouverte* est une base où l'on est membre et déjà venu.

| Quand | Quoi |
|---|---|
| dès le premier jour | la recette dans le sac, avec sa condition |
| Pierre-Mère embrasée **et** une base ouverte au moins | « La Pierre-Mère brûle : tu peux maintenant tailler des pierres de passage ({toggle_bag}). Deux pierres se répondent, d'une base à l'autre. », sur une **carte de texte** (« Pierres de passage »), après les autres : dite une seule fois, elle ne se presse pas dans la file des messages |
| Pierre-Mère embrasée **et** deux bases ouvertes au moins, tant qu'aucun lieu n'est ouvert | une piste : « Près d'un totem, dans ton sac ({toggle_bag}) : taille deux pierres de passage, pour relier deux bases. » ; pierre dans le sac, aucune posée : « Pose une pierre de passage dans une base, près du totem. » ; une posée : « Pose l'autre pierre de passage dans une autre base : elles se répondront. » |
| devant la première pierre posée | l'aide dit le geste suivant (§ e) |
| premier passage | le geste `waystone:pass_stone` au carnet |

- **Dit une fois, pendant une seule partie** : l'annonce à la première partie où sa condition est
  remplie, la piste de même. Le serveur le retient dans le fichier du joueur (`passages_told` : 0
  rien, 1 l'annonce, 2 la piste), au relevé d'une fois par seconde ; le client reçoit la valeur **à
  l'entrée** et fait le même calcul (`Passages.worth_telling`). La piste ne compte pour dite qu'une
  fois les conseils du début finis (`Journal.pistes_done`) : avant, elle ne s'est pas montrée. Une
  seule règle couvre donc qui
  était là le soir de l'embrasement, qui était absent, qui est venu après, et le monde déjà embrasé
  avant ce lot. Qui n'a aucune base n'est pas dérangé.
- La piste passe après les conseils du début, le soir et les pierres trouvées qui attendent. Elle se
  montre aussi à qui a fini les conseils (`Journal.pistes_done`) : `Hud.current_piste` la demande
  même quand le guide est vide, et `_piste_is_done` a sa réponse (un lieu ouvert) : jamais barrée
  sans être faite.
- Elle met la recette en tête du sac. L'annonce vaut « Nouvelle recette possible » : pas de doublon.
- Règle des pierres coupée : ni annonce ni piste, la recette est simplement là.
- Au carnet : « Pierre de passage » et « Passer d'une base à l'autre » ; indice de la seconde :
  « Deux pierres qui se répondent, et l'autre maison n'est plus si loin. » Le gain de temps est
  mince en *Balade*, où l'on vole et où H ramène déjà : ce qu'on y gagne, c'est l'aller, l'objet et
  la maison de l'ami.

#### h) Le voyage entre pierres rallumées

Règle `waystone:waystone_travel`, **fausse dans les deux préréglages**.
`WorldRules.waystone_travel()` n'est vrai que si les pierres le sont aussi ; `summary()` ajoute
« voyage entre pierres » quand elle est vraie.

- Option vraie, devant une pierre **rallumée** (ou la Pierre-Mère embrasée), s'il y en a une autre à
  rejoindre : l'aide dit « relire la pierre, ou voyager » (« écouter la Pierre-Mère, ou voyager »)
  et E ouvre « Où aller ? » avec « Relire la pierre » en tête, même pour un seul lieu.
- Destinations : les pierres rallumées **de son propre carnet**. La Pierre-Mère suit la même règle ;
  sans bloc, elle n'est ni départ ni arrivée. Un nouveau venu ne profite pas des kilomètres des
  autres.
- **Arrivée à quelques pas de la pierre** (`Passages.stone_foot`), devant l'une de ses deux grandes
  faces, où courent ses veines : contre elle, elle remplissait l'écran. On cherche de
  `WS.PASSAGE_STAND_BACK` blocs jusqu'à elle, sur un sol libre d'où l'on rejoint la pierre à pied,
  hors de toute base, d'un radeau et d'un rocher de filon. En dernier recours, **dans la zone
  protégée**, contre la pierre (8 cases, 16 pour la Mère), à la hauteur la plus proche de son pied
  dans le volume gardé (`Waystones.stone_guard`, `mother_guard`) : personne n'y bâtit, donc personne
  ne la bouche. On regarde la pierre, un peu de côté (`Player.STONE_LOOK_ASIDE`).
- Partir ferme la carte de texte qu'on relisait ; une autre carte attend que le voile se lève.
- Option éteinte : rien ne change, au mot près.

| # | Contrôle | Phrase |
|---|---|---|
| 0 à 2 | comme en c) | |
| 3 | option vraie | « Dans ce monde, on ne voyage pas de pierre en pierre. » |
| 4 | pierres éveillées | « Les pierres de chemin dorment pour cette partie. » |
| 5 | à portée de la pierre de départ | « Approche-toi de la pierre. » |
| 6 | départ rallumé | « Cette pierre dort encore. » |
| 7 | arrivée connue, rallumée, autre que le départ | « Rien ne te répondrait : cette pierre dort encore. » |
| 8 | arrivée dans son carnet | « Cette pierre n'est pas dans ton carnet : trouve-la d'abord. » |
| 9 | une place au pied | « Il n'y a pas de place au pied de cette pierre. » |

#### i) L'option d'un monde

Sur la **fiche du monde** seulement, « Ses options… » : avant deux pierres rallumées elle ne
servirait à rien, la page d'un monde neuf n'en parle donc pas. Une case, réglable autant de fois
qu'on veut, monde fermé :

> ☐ **Voyager entre les pierres de chemin**
> Pour tous : d'une pierre rallumée à une autre, déjà trouvée.

- **Un seul chemin pour toutes les options** d'un monde : table `WorldRules.OPTIONS`, contrôle
  `WorldRules.option_refusal(options, current)`, résultat `with_options`, écriture
  `WorldShelf.set_options(name, options)`, page `client/menu/world_options.gd`. Le jalon 15 ajoute
  ses lignes, et le chemin des options choisies **à la création** ; le jalon 13, celui de
  `serveur.json`.
- Le geste, dans l'ordre : prendre le monde (`WorldHold`, jamais de force) ; relire `world.json`
  sous la prise, refuser s'il est illisible ou à réparer ; juger le dictionnaire d'un coup ; s'il
  n'y a **aucune** copie lisible, en faire une ; ne changer que `rules`, relire et vérifier que le
  reste est identique ; `SafeFile.store`. Un seul fichier, un seul renommage : une coupure laisse
  l'ancien ou le nouveau.
- La copie « avant la mise à jour du jeu » se fait toujours à l'ouverture suivante : ce qui en
  décide passe dans une fonction commune avec `WorldGuard` (`WorldBackups.reason_for_opening`).
- Refus propres : « Ouvre-le d'abord une fois : ses options se liront ensuite. » ; « Ce monde n'a
  pas de pierres de chemin. » ; « Réglage d'une version plus récente du jeu : gardé tel quel. »

#### j) Code et réseau

- Pur : `core/standing.gd` (`Standing`), `core/passages.gd` (`Passages` : quelle pierre pour quelle
  base, la liste, les refus de pose, l'arrivée, ce qui se dit), `core/visited_bases.gd`
  (`VisitedBases`).
- Serveur : `server/travel_keeper.gd` (`TravelKeeper`) : les deux voyages, leurs refus, « déjà
  venu ».
- Joueur : `client/passage_book.gd` (`PassageBook`, ce que lisent l'aide, la liste, la carte et les
  barques), `client/travel_panel.gd`, `client/passage_boats.gd`, `client/menu/world_options.gd`.

| Message | Sens | Étape |
|---|---|---|
| `request_passage(from: Vector3i, base_id: int, player_pos: Vector3)` | joueur → serveur | b1.4 |
| `receive_base_visited(base_id: int)` | serveur → lui seul, une fois par base | b1.4 |
| `world_info["passages"]` : `{"visited", "told"}`, `null` si `bases.json` est illisible | à l'entrée | b1.4 |
| `request_waystone_travel(from_key: String, to_key: String, player_pos: Vector3)` | joueur → serveur | b2.2 |

Les deux demandes commencent par `_admit`. Rien ne part à la pose, à la prise, ni pour montrer un
départ.

#### k) Sauvegardes

| Quoi | Où |
|---|---|
| la pierre posée ; dans le sac, la barre | chunks, comme tout bloc ; clé texte |
| « déjà venu » | `players/<clé>.json` → `visited_bases` : `{"12": [x, y, z]}`, la base et **son totem** ; écrit même vide (son absence veut dire « monde d'avant ») |
| ce qui a été dit | `players/<clé>.json` → `passages_told` ; d'une forme inconnue : compté pour rien, gardé tel quel |
| l'option | `world.json` → `rules.overrides`, absente si éteinte |

- Rien n'est ajouté à `bases.json` : l'état se **déduit des blocs** (`ChunkEdits.find_blocks_of` à
  l'ouverture, `World.block_changed` ensuite).
- Le totem avec le numéro : un `bases.json` repris d'une copie plus ancienne peut redonner un
  numéro. Une base retirée s'oublie des deux côtés, et à la lecture du fichier ; aucun plafond.
  `bases.json` illisible : rien n'est noté, ni oublié, ni tenu pour vu.
- Aucun fichier nouveau dans un monde, aucune conversion, aucun sel, relief et formats inchangés.
  Rouvert par une version d'avant ce lot, le monde garde tout : pierre montrée mais incassable, sac
  et champs gardés à part.

### 4.3 Lot 11c : en main et sur soi

**État : construit** (c1 à c4). Ce qui diffère de ce qui suit, et pourquoi :

- **Pas de champ `hold`** : la forme tenue est celle de l'icône (`icon.shape`), comme pour les
  blocs. Une seule forme par objet, partout.
- L'usage s'appelle `act` (`waystone:eat`, d'office pour la nourriture ; `waystone:look_far`) :
  `use` dit déjà en mots à quoi sert un objet.
- Ce qui se porte (`wear`) ne va pas dans la barre. « Sur moi » ne montre que les pièces que l'on a ;
  on clique pour mettre ou ôter. Rien ne se met tout seul.
- **Les bottes sautent juste ce qu'il faut**, jamais plus haut que le saut ordinaire, au lieu d'un
  saut entier : on monte, on ne bondit pas. Elles ne montent ni sur un meuble, ni là où le sol ne
  continue pas : le bastingage d'un radeau retient toujours.
  Une pente où l'on tient n'est pas une marche : on la monte en marchant, comme sans elles.
- Lanternes des autres : aucune en « basse », 3 en « moyenne », 6 en « haute » (`carried_lights`).
- Formats : `equipment` s'ajoute au fichier du joueur, absent s'il est vide ; la barre garde ses clés
  texte. Une version d'avant met de côté ce qu'elle ne connaît pas et le rend.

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
- **Pilotage** : Espace chauffe (monte à 3 blocs/s), C laisse refroidir (descend à 3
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
  pont d'origine : comptés sur le radeau, pas un compteur de poses), « Plus haut que les
  oiseaux » (montgolfière au-dessus de la neige). Le premier passage est un geste du savoir-faire
  (`waystone:pass_stone`), pas une étape.
- Pistes : agrandir le radeau après `summon_raft` ; la voile quand on connaît la toison (condition
  `when` d'une piste, `Journal.piste_ready` : tant qu'elle n'est pas remplie, la piste se tait) ; la
  pierre de passage après le dénouement, une piste calculée par le `Hud` et non lue dans
  `carnet.json` (§4.2 g) : les conseils du carnet sont finis depuis longtemps ce jour-là.
- Tous ces textes sont à relire : ils font la voix du jeu.

### 4.7 Récapitulatif des protocoles

Douze étapes touchent au réseau, chacune **+1** par rapport à la précédente intégrée : a2, a3,
a4, b1.4, b2.2, c1, c2 (registre d'objets), c3, d1, d2, d3, e2. `request_hello`, `receive_hello` et
`request_join` ne changent jamais. Les tests vérifient « au moins » la valeur de l'étape, jamais
une égalité.

**Garder leur signature ne suffit pas** : Godot numérote les RPC d'un nœud par ordre alphabétique
(`scene_rpc_interface.cpp:82`). `request_balloon_input`, `request_deploy` ou `request_equip` passent
avant `request_hello` et décalent son numéro : entre deux versions, le joueur ne lit plus « version
différente » mais « L'hôte ne répond pas » après 15 s. Le jalon 10 le fait déjà. Le remède
(plan du jalon 13, §4.2 : l'accueil seul sur son nœud `Game/Welcome`) passe dans le **socle commun**,
juste après le jalon 10 et **avant a2** (`ordonnancement.md` §4).

`SAVE_FORMAT_VERSION` et `WORLDGEN_VERSION` ne changent pas.

### 4.8 Retours de jeu : l'arbre tombe et repousse, on sort de l'eau (fait, protocoles 39, 40 et 42)

Demandé après avoir joué : un arbre qu'on casse changeait d'un coup de dessin ; de l'eau, le saut ne
suffisait pas pour remonter à bord, et l'on finissait sur E ; rien ne disait le souffle.

**Couper un arbre** (`world/felling.gd`, `server/grove_keeper.gd`). Un coup sur le tronc, où que l'on
vise, donne un rondin, le plus haut encore là, caché dans la couronne ; quand il ne reste que le pied,
l'arbre tombe et laisse sa souche. *n* rondins en *n* coups, souche comprise ; la hache l'abat d'un seul.

| L'arbre… | Un coup sur le tronc |
|---|---|
| entier, ou entaillé, debout sur son pied | un rondin, puis la chute |
| porte quelque chose (bloc posé contre son tronc, sur sa cime, ou qui touche ses feuilles et ne tient que par elles) | bloc par bloc, à la hache aussi ; il ne tombe jamais, et l'aide le dit dès qu'on le vise |
| touche la base d'un autre, la zone d'une pierre, un chunk qu'on ne sait pas lire | de même |
| touche le toit d'une maison, ou un mur, qui tiennent sans lui | comme un arbre entier : il tombe, la maison ne bouge pas |
| coupé au pied avant cette version, couronne en l'air | ce qui reste de tronc vient, il tombe |
| n'a plus que sa couronne, et parfois un bout de tronc caché dedans | tout s'en va à la première feuille prise |

- Feuillage de la chute : un pour douze feuilles qui partent vraiment, un au moins ; quatre pour un
  arbre entier.
- Il tombe à l'opposé de qui frappe, sur rien ni personne (une maison de terre ou de pierre compte aussi) ; s'il n'y a de place nulle part, il
  s'affaisse sur place.
- Une feuille prise ne change que là où elle était : la couronne reste peinte, et ne passe aux boules des
  feuilles posées que là où son dessin ne montre plus rien.
- L'encoche s'ouvre d'un seul côté, celui du premier coup, de 15 à 50 % du tronc : le serveur le garde
  en mémoire, qui arrive après voit un côté tiré de la case de l'arbre. Le jour de la chute se garde
  dans `world.json` (`felled`), pour la repousse (plus bas).

**Sortir de l'eau** (`client/hoist.gd`). On nage contre le bord, et l'on se hisse, en 0,5 à 0,9 s ;
Espace fait la même chose, et d'une brassée d'un radeau, sans même le regarder. Jusqu'à 1,8 bloc au-dessus
de l'eau : un garde-corps se passe, un mur de deux blocs non. E reste là où aucun bord ne se prend ; un
ami à la barre, il fait monter à bord. Rien par le réseau : les autres voient le geste d'après les positions.

**Nager et plonger** (`Player._swim`). On flotte. Regarder le fond ne fait plus plonger : il faut baisser
les yeux de plus de 50° en avançant, un tiers de seconde, ou appuyer sur C. À plat, la vitesse d'avant.

**Le souffle** (`core/breath.gd`, `client/breath_gauge.gd`). 45 secondes, neuf bulles, plein en 4 s à l'air.

| La tête sous l'eau | Balade | Voyage |
|---|---|---|
| dernier tiers, la surface libre | « Espace : remonter respirer » | pareil |
| dernier tiers, un toit au-dessus | « cherche un passage vers la surface » | pareil |
| à bout, la surface libre | il remonte seul | il remonte seul |
| à bout, un toit au-dessus | rien ne se perd | après 3 s, un cran de forces toutes les 3 s, puis le réveil chez soi, sac intact |
| en pause, seul dans son monde | retenu | retenu |
| en pause, à plusieurs | il remonte seul | il remonte seul |
| en mode photo | retenu | il passe ; au dernier tiers, le mode se ferme |

**L'arbre qui repousse** (livraison 2, protocole 44 ; `world/regrowth.gd`, `server/grove_keeper.gd`).
Sa souche laissée, un arbre abattu revient : des tiges le lendemain, un jeune arbre le jour d'après,
l'arbre entier le troisième. Prendre la souche, c'est dire non. Les arbres abattus par les versions déjà
en ligne repoussent aussi : leur jour était noté.

Ce qu'on en voit (`client/allure/repousses.gd`) n'est qu'un dessin : on le traverse, et c'est la souche que
l'on vise. Le jeune arbre a sa propre forme, jamais celle de l'arbre en petit. À `WS.GROVE_GROW_NEAR`
blocs ou moins, l'arbre rendu grandit en deux secondes ; plus loin, il est là. Un jour de plus commence à
l'aube, jamais à minuit, et l'arbre rendu attend pour grandir qu'on le regarde, sans rien devant : debout, au
jour, une minute au plus. Sinon il pousserait dans le dos de tout le monde, ou derrière le mur de qui dort.
Dès qu'on pose quelque chose sur la souche ou contre elle, ses tiges restent plus basses qu'elle. La souche
d'un jeune arbre prise, il se couche. En cubes : la souche, puis l'arbre.

À l'écran, selon ce que l'on regarde : la souche (« si tu la prends, il ne reviendra pas »), le jeune arbre
(« sera grand demain »), et, le jour venu, à qui se tient dans ses branches, « recule un peu ».

Le jour venu, il attend tant que l'une de ces lignes est vraie (la première dit pourquoi), puis il revient :

| Dans l'ordre | Ce qui se passe |
|---|---|
| la souche n'est plus là, ou l'arbre a été remis debout bloc par bloc | son jour s'oublie, plus rien ne reviendra |
| un de ses blocs, ou la terre sous lui, est dans un chunk qu'on ne sait pas lire | il attend |
| quelque chose est posé dans une de ses cases, contre son tronc ou sur sa cime | il attend, à l'état de tiges |
| un lit est juste sous l'une de ses feuilles : elle le fermerait | il attend, à l'état de tiges |
| un de ses blocs est dans la zone d'une pierre de chemin | il attend |
| un de ses blocs est dans une base dont celui qui l'a abattu n'est pas membre (personne de connu : toute base) | il attend |
| un joueur, ou un radeau même échoué, est dans ses colonnes | il attend |
| la terre sous la souche est creusée | il attend |
| un autre arbre vient de revenir à ce passage | au passage suivant, une seconde après |

Un mur, un pilier ou un toit bâti dessous, même tout contre ses feuilles, ne le fait pas attendre : elles
ne prennent la place de rien.

Le jeu coupé pendant qu'il enregistre ne laisse ni moitié d'arbre ni souche oubliée : ce qui est tombé ou
revenu depuis la dernière sauvegarde est marqué dans `world.json` (une troisième valeur dans son entrée de
`felled`) jusqu'à ce que ses blocs soient écrits, et la réouverture finit le geste. Une pierre rallumée ou
une base fondée, qui écrit les blocs entre deux sauvegardes, passe par le même chemin. Une version d'avant garde
une entrée marquée telle quelle, sans la comprendre.

Tous ses blocs d'origine reviennent d'un coup, et plus rien n'en est gardé dans la sauvegarde. Une bête
ne le retient pas : elle s'écarte, comme d'un bloc posé. Ni une pierre de passage posée contre la
souche : l'arrivée contourne le tronc.

Ce que cela rapporte : *n* − 1 rondins (3 à 5) et 4 feuillages au plus par arbre, une fois tous les
trois jours du monde, soit une heure de jeu, ou une demi-heure environ en dormant toutes les nuits.
Une forêt porte déjà un arbre sur quatre cases de cinq (six blocs sur six), qui en donnent autant tout de
suite : garder ses souches n'enrichit pas, c'est le pays qui se referme derrière soi. Le glanage garde
son plafond d'une journée.

**Les couronnes suspendues** des mondes d'avant (le bas du tronc pris bloc par bloc) se couchent toutes
seules quand un joueur passe à moins de vingt blocs, une toutes les trois secondes au plus, à l'opposé de
lui ; personne n'y gagne rien, et celle qui a encore sa souche repoussera. Jamais dans une base, quelle
qu'elle soit, ni dans la zone d'une pierre, ni si elle porte quelque chose, ni si l'on a posé quoi que ce
soit dans ses colonnes et celles d'à côté, à toute hauteur, ni sur quelqu'un : une couronne gardée exprès
au-dessus d'un banc, d'un chemin ou d'une pièce creusée y reste.

Mesuré (`_test_cost` de `tests/regrow_tests.gd`, machine partagée), un passage par seconde : 0,02 à
0,03 ms quand rien n'est mûr, avec 0, 100 ou 2 000 souches ; 1,4 à 2,8 ms une seule fois, le jour où
les 2 000 mûrissent ensemble ; 0,35 ms tant que des arbres mûrs attendent ; 1,3 ms pour en rendre un (3 au
pire). Dans une vraie partie, dessin compris chez l'hôte (`_test_cost` de `tests/regrow_look_tests.gd`,
réglage « moyenne ») : 4,3 à 4,7 ms au milieu, 5,4 à 6,2 au pire, une fois par arbre rendu, contre 11 à 13 quand les
filons, la grève et les repousses relisaient tout à chacun de ses blocs. C'est encore un peu plus que les
4 ms que l'on vise : ce qui reste est la pose des cinquante blocs elle-même et la forêt.

### 4.9 Retours de jeu : la mer vivante (fait, protocole 45)

Demandé après avoir joué : rien ne vivait sous l'eau, et le radeau restait immobile sur une mer qui bouge.

**Le fond de la mer** (`client/allure/peint/fonds.gd`, `carte.gd`). Des jardins, et du sable nu entre eux :
herbiers de 1,5 à 14 blocs d'eau, grandes algues dès 4, coraux de 2 à 22 ; dans les mares, herbes rares,
galets, nénuphars. Du décor : ni bloc, ni collision, ni visée, ni message, ni sauvegarde, et rien à deux
cases de ce qu'on bâtit ou creuse. Debout sur un pont, on devine le jardin par 3 à 6 blocs d'eau, à
l'endroit même où sont ses brins : la surface lit le jardin au point du fond que l'on voit (`au_fond`,
`eau.gdshader`), pas à sa verticale ; en rasant, où l'on ne voit plus au travers, sa nappe se fond
dans l'eau (`raide`) : découpée net, elle tachait la mer. Le soir et au petit jour, le sable vu sous l'eau se teinte de mer
(`braise`, `relief.gdshader`) : sa lumière rousse sous une eau verte ferait du gris.

« L'œil est-il sous l'eau ? » n'a qu'une réponse, `UnderwaterTint.is_under` : une case d'eau, ou celle d'un
bloc du fond là où le fond montré passe plus bas (la caméra de dos s'y pose).

**Les poissons** (`bancs.gd`, `poisson.gdshader`). Argentins au large, dorés et rayés dans les jardins ; chaque
jardin d'au moins 2,6 blocs d'eau a son banc, cinq poissons au moins, en « basse » aussi. Leur place ne
dépend que de la seed et de l'heure du monde : tous voient le même banc au même endroit. Pas de pêche.

| Le nageur | Ils s'écartent de |
|---|---|
| immobile depuis 3 s | 0,6 bloc |
| à la nage ordinaire (2,7 blocs/s) | 1,5 bloc |
| qui plonge ou remonte vite (3 et plus) | 3 blocs |

**La houle** (`core/swell.gd`). L'eau et le radeau lisent la même fonction ; affichage seul, tout ce qui se
joue reste plat. Le pont d'origine monte et descend de 11 cm et penche de 2,4° au plus, une maison de 5 cm et
1,1° (en plus fort : 16 cm et 3,5°, 7 cm et 1,6°) ; aucun coin ne s'écarte de plus de 20 cm. L'œil suit le
pont sans pencher. Près d'une rive, un tiers ; échoué, rien.

Combien elle balance, chacun le choisit chez soi. Deux films côte à côte, une houle de 0,11 bloc et une de
0,16, devaient servir à n'en garder qu'une ; la personne qui fait le jeu a répondu : « Je ne sais pas, on peut
avoir les deux types ? » Oui : dans la pause, « Balancement du radeau : doux », puis « plus fort », puis
« aucun » (`WS.SWELL_CHOICES`, gardé au profil).

| Le choix | Les vagues | Radeaux et nageurs |
|---|---|---|
| doux, sans rien choisir | 0,11 bloc | suivent |
| plus fort | 0,16 | suivent, moitié plus |
| aucun | 0,11 | à plat |

La mer met une seconde environ à passer de l'un à l'autre, derrière la pause aussi. La borne de 20 cm se
compte après le poids du radeau : comptée avant, elle retenait une grande maison d'un coup sec, un instant
sur trois en plus fort. `tools/houle.gd --hauteur=0.11,0.16` montre d'autres forces sans rien changer au jeu.

**L'ancre et le courant** (`core/current.gd`, `server/vehicle_manager.gd`). En avançant, lâcher la barre, c'est
se laisser porter ; sinon, c'est jeter l'ancre. L'aide dit lequel des deux, et c'est ce qui est demandé.

| On fait | L'aide, avant | Ce qui se passe | Le jeu dit |
|---|---|---|---|
| lâcher la barre sans avancer | « jeter l'ancre » | l'ancre | rien, le flotteur se voit |
| la lâcher en avançant (0,5 bloc/s et plus) | « te laisser porter » | le courant l'emmène | « Le radeau file avec le courant. » |
| pareil, sans place devant | « te laisser porter » | l'ancre | « L'ancre est jetée : la rive est tout près. » |
| quelqu'un tombe à l'eau pendant qu'il file | | l'ancre | « L'ancre est jetée : Lina est à l'eau. » |
| la rive, une base d'un autre, un autre radeau approchent | | il s'écarte, sinon l'ancre | « L'ancre est jetée : la rive est tout près. » |
| plus personne à bord depuis 1,5 s | | l'ancre | rien |
| la nuit passe en dormant | | l'ancre | « L'ancre est jetée : tu dormais. » |
| le barreur perd la connexion, H, passage, évanouissement | | l'ancre | rien |
| on rouvre le monde, on l'appelle | | à l'ancre | rien |
| la touche avancer encore tenue en se levant de la barre | | on reste debout ; la relâcher, puis marcher | rien |

La base d'un autre se compte par la coque entière : ni un coin du radeau, ni un coin de la base ne se
touchent. Lâché chez quelqu'un, il a le droit d'en sortir, plus d'y revenir. La corde de l'ancre descend
jusqu'au fond, et se voit aussi sans le relief.

Fermer le jeu : le moteur ne se ferme plus s'il reste des calculs peu pressés en file, les nôtres ou les
siens (il prépare ainsi ses matières pendant l'arrivée). `Session.finish_tasks` les attend.

Le courant fait 0,6 bloc/s, longe les côtes, et ne s'envoie ni ne se sauvegarde (sel 21). L'écume du radeau
se range selon sa vitesse vraie : c'est elle qui dit où il va, même contre le vent.

Le vocabulaire des versions d'avant est gardé : `rafts.json` et `vehicles.json` ne changent pas, et la 0.15.0
rouvre un monde quitté en pleine dérive, à l'ancre (essayé).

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
| Cinq vasques en vue, barques comprises (§4.2 d) | +0,1 ms par image, réglage moyen ; au-delà, moins de barques d'abord | `tools/cout_image.gd` |
| Chercher une place d'arrivée | 0,2 ms ; à la pose, réponse gardée par case | test |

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

Un test par règle dans `tests/run_tests.gd`. Pour limiter les conflits avec les autres chantiers,
les tests purs du jalon vont dans des fichiers à part, appelés par une seule ligne chacun :
`tests/vehicle_tests.gd` (et `tests/raft_build_tests.gd`, a2), `tests/travel_tests.gd` (et
`travel_view_tests.gd`, `passage_look_tests.gd`, 11b), `tests/gear_tests.gd`,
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

Les titres commencent par « passage : » ou « voyage entre pierres : » (`--only=passage`).

| Test | Ce qu'il prouve |
|---|---|
| une place debout sans traverser un mur | côtés d'abord, 3 cases, jamais derrière un mur, rien si tout est plein ; on se relève d'un lit comme avant |
| une seule porte, à terre et à bord | barre lâchée et dite, radeau quitté, émote finie, bête laissée, marche des filons oubliée |
| un rapport d'avant ne tire plus en arrière | plus proche du départ : oublié ; plus proche de l'arrivée : pris, **même un paquet perdu en plein vol** ; 2 s au plus ; *Balade* et *Voyage* |
| H et les murs | totem contre un mur : dedans ; sur un socle, entre des meubles : au sol, pas sur sa tête ; enfoui, à bord : comme avant ; deux appuis dans la seconde : un seul départ |
| la recette attend l'embrasement | chaque ligne du tableau §4.2 a, serveur et sac ; elle donne deux pierres |
| où se pose la pierre | chaque refus, dit à l'écran ; invité permis ; le joueur et le serveur disent pareil |
| déjà venu | relevé, sa base, H, attente ; fichier d'avant ce lot : bases où l'on est membre ; pseudo neuf invité d'avance : non ; base retirée : oubliée des deux côtés ; même numéro, autre totem : non |
| d'une base à l'autre | propriétaire, **et invité, retour compris** ; geste au carnet, aucune distance, aucune chute comptée, le radeau reste |
| chaque refus | les 13 lignes du §4.2 c, une par une : la phrase, et l'on n'a pas bougé |
| deux appuis sur E | la seconde demande, partie de l'ancienne place, se tait |
| l'arrivée | murée : refus ; pièce close : dedans ; base voisine, radeau échoué, sous l'eau, jamais sur la pierre |
| totem retiré, refondé, deux pierres | orpheline : ne mène plus ; on part des deux, on arrive à la plus proche |
| `bases.json` illisible | tout dort et le dit, chez le joueur aussi ; rien n'est noté ni perdu |
| ce que dit l'aide, ce que fait E | chaque ligne du §4.2 e, **invité d'une base sur deux** et « un lieu ouvert, un autre à visiter » compris ; même ordre dans `interact` et `_first_hint` |
| une pierre en main | l'aide, le repère à la craie, le clic et le bouton gardé : ce que répond le serveur, chaque fois ; relief et cubes |
| viser le pied de la pierre | là où le sol montré est plus bas que la grille : c'est elle ; un totem ou un mur : le sol |
| « Où aller ? » | ordre, raisons, clavier, suit ce qui change ; jamais deux panneaux ouverts |
| ce que le jeu en dit | une seule partie ; **conseils du début finis** ; **Mère déjà embrasée à l'entrée** ; une base, deux bases, aucune ; jamais barré sans être fait ; **une piste qui n'a pas pu se montrer ne compte pas pour dite** |
| où l'on est, dit une fois | au départ, les mots de l'endroit d'avant s'en vont ; une contrée du carnet ne se redit pas à l'arrivée |
| le voile et le regard | posé après chaque passage, retiré sans le lointain ; il dit où l'on va, et l'oublie ; on arrive tourné vers la vasque, H garde le regard, un refus aussi |
| les barques | combien ; au repos ; bloc posé dessus ; les autres : deux vasques de deux bases, jamais pour H ; un lieu de plus : elle arrive ; rien refait sans changement |
| la vasque | forme, triangles, ressemblance, grain, lumière, motif des deux atlas, montrée une seule fois |
| relu par la version d'avant | sac, barre, bloc et champs gardés |
| options d'un monde | ce qui se peut ; le reste de `world.json` intact ; chaque coupure et chaque refus du disque (la liste des gestes de `world_shelf_tests.gd`) ; dix changements ne chassent aucune copie |
| voyage entre pierres | chaque refus ; son carnet seulement, la Pierre-Mère comprise ; au pied de la pierre, pour toutes celles d'un monde ; option éteinte : rien ne change, au mot près |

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
6. Passage entre deux bases de l'hôte, par l'invité : refusé avant d'y être venu, puis accepté,
   aller et retour. L'option du voyage entre pierres, vue par l'invité.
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
| `11b1_recette` | la recette et sa condition, avant l'embrasement | non |
| `11b2_pierre_passage_repos`, `11b2_pierre_passage` | la vasque dans une base : au repos, puis trois barques (avec `--relief=0` : les mêmes noms et `_en_cubes`) | oui |
| `11b3_ou_aller` | la liste, avec une base à visiter d'abord | non |
| `passage_liste1`, `passage_liste5`, `passage_liste16`… | la liste à 1, 5 et 16 lieux, le sac, l'aide (`tools/ecrans.gd`, de 540 à 1080 de haut) | non |
| `11b4_options` | « Ses options » sur la fiche d'un monde (`tools/ecrans.gd`) | non |
| `11b5_nuit` | la vasque, de nuit (`11b5_nuit_en_cubes`) | oui |
| `11b6_arrivee` | ce qu'on voit en arrivant : la barque qui accoste | non |
| `11b7_carte` | la coupe des bases reliées, et sa légende | non |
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

### Lot 11b — 5,75 j

La pierre d'abord, entière et livrable (**b1**, 4,25 j) ; l'option ensuite (**b2**, 1,5 j). Le bloc
reste **réservé** jusqu'à b1.5 : avant, rien ne se voit.

| # | Commit | Fichiers principaux | Après | Protocole | Effort |
|---|---|---|---|---|---|
| b1.1 | « Passages : fichiers de tests et constantes » | `core/constants.gd`, `tests/travel_tests.gd`, `travel_view_tests.gd`, `passage_look_tests.gd`, `run_tests.gd` (`SUITES`) | — | — | 0,25 |
| b1.2 | « Une seule porte pour tout déplacement ; H ne traverse plus les murs » | `core/standing.gd`, `core/bed.gd`, `server/game_server.gd`, `server/server_player.gd`, `client/veins/vein_trial.gd` | b1.1 | — | 0,75 |
| b1.3 | « La vasque : forme, lumière, motif » | `core/blocks.gd`, `client/matter_mesh.gd`, `client/allure/ouvrages.gd`, `client/block_lights.gd`, `world/block_library.gd` | b1.1 | — | 0,5 |
| b1.4 | « Le serveur sait passer d'une base à l'autre » | `core/passages.gd`, `core/visited_bases.gd`, `core/recipes.gd` (`needs`), `core/game_link.gd`, `server/travel_keeper.gd`, `server/game_server.gd`, `server/server_player.gd`, `server/journal_keeper.gd`, `client/passage_book.gd`, `scenes/game.gd` | b1.2, b1.3 | +1 | 0,75 |
| b1.5 | « La pierre de passage relie ses bases » | `core/blocks.gd`, `core/recipes.gd`, `core/journal.gd`, `carnet.json`, `server/travel_keeper.gd` (le geste), `client/travel_panel.gd`, `client/player.gd`, `client/block_interaction.gd`, `client/hud.gd`, `client/bag_panel.gd`, `tests/net_peer.gd` | b1.4 | — | 1 |
| b1.6 | « Les barques, le voile et la carte » | `client/passage_boats.gd`, `client/remote_player.gd`, `client/arrival_veil.gd`, `client/allure/prechauffe.gd`, `scenes/game.gd`, `client/map_view.gd`, `client/waystone_marks.gd` | b1.4 | — | 0,75 |
| b1.7 | « Passages : essai, captures, documentation » | `client/passage_trial.gd`, `tools/jouer.sh`, `tools/screenshot.gd`, `tools/ecrans.gd`, `CLAUDE.md`, `docs/` | b1.5, b1.6 | — | 0,25 |
| b2.1 | « Options d'un monde, changées monde fermé » | `core/world_rules.gd`, `core/constants.gd`, `core/world_texts.gd`, `server/world_shelf.gd`, `server/world_guard.gd`, `server/world_backups.gd`, `client/menu/world_options.gd`, `client/menu/world_card.gd` | b1.1 ; se réunit après b1.7 | — | 0,75 |
| b2.2 | « Voyager entre les pierres de chemin rallumées » | `core/passages.gd`, `server/travel_keeper.gd`, `server/game_server.gd`, `client/passage_book.gd`, `client/player.gd`, `client/hud.gd`, `client/travel_panel.gd`, `client/menu/world_card.gd` (le bouton), `tests/net_peer.gd`, `CLAUDE.md`, `docs/` | b1.7, b2.1 | +1 | 0,75 |

En même temps, par deux personnes : b1.2 et b1.3 ; b1.5 et b1.6 ; b2.1 à côté de toute la série b1,
sauf quand b1.4 tient `core/constants.gd`. b2.1 seule ne montre rien : le bouton de la fiche arrive
avec b2.2.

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
2. Quelqu'un qui n'a rien lu comprend devant sa première vasque ce qu'il lui reste à faire, et sait
   revenir d'où il vient sans attendre.
3. On passe d'une base à l'autre en 2 s environ, bases voisines comprises, debout, face à la vasque,
   jamais dans un mur ni de l'autre côté.
4. L'invité d'un ami part de chez lui, et en revient, par les mêmes gestes.
5. Un monde déjà embrasé avant ce lot l'annonce une fois, et une seule.
6. Aucun message ne compte les secondes.
7. Option éteinte (cas par défaut) : aucune trace du voyage entre pierres en jeu.
8. Option allumée : seules les pierres de son propre carnet sont proposées.
9. Changer l'option, le courant coupé à n'importe quel instant : le monde s'ouvre, avec l'ancien
   réglage ou le nouveau, et rien d'autre n'a changé.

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
4. Le voyage entre pierres, b2 (−1,5 j) : éteint par défaut, peu le verront. La pierre de passage
   n'en dépend pas.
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
| La pierre de passage tue le voyage | moyenne | après le dénouement seulement, entre des bases où l'on est membre et déjà venu, les deux bouts portés par soi ; le vol libre et H existent déjà |
| Joueur monté : collisions, caméra, pose de blocs faux d'une hauteur | moyenne | une seule source pour la hauteur (`ServerPlayer` et `Player` lisent la même fonction pure) ; tests d'œil et de corps |
| Trop de mécaniques d'un coup | moyenne | lots séparés ; chaque nouveauté annoncée par une piste du carnet, une à la fois |
| Un déplacement par le serveur tiré en arrière par un rapport en route, ou posé derrière un mur | haute | une seule porte (`_move_player_to`), attente à terre, place cherchée sans traverser un bloc (b1.2, avant tout passage) |
| Changer une option abîme un monde fermé, ou celui de quelqu'un d'autre | haute | prise du monde, un seul renommage, le reste relu à l'identique, chaque coupure jouée (b2.1) |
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
| 7 | La pierre de passage : quand, et vers où ? | **Après l'embrasement ; vers ses bases et celles où l'on est invité et déjà venu** ; recette visible avant, avec sa condition | seulement ses propres bases ; ou disponible dès le début | moyenne |
| 8 | Le voyage entre pierres : réglable sur un monde existant ? | **Oui, sur la fiche du monde ; éteint par défaut dans les deux préréglages** | seulement à la création | moyenne |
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
- **Voyages** : tout déplacement d'un joueur décidé par le serveur passe par
  `GameServer._move_player_to`, après `_leave_refusal` quand c'est lui qui le demande ; à terre, un
  rapport plus proche du départ que de l'arrivée est oublié (`waits_ashore`). Où se tenir debout
  sans traverser un mur : `Standing`, et rien d'autre. Un raccourci ne relie que des lieux où le
  joueur est allé, et part toujours d'une pierre. `waystone:waystone_travel` : faux par défaut.
- **Pierre de passage** : elle relie les bases dont on est **membre** (propriétaire ou invité) et où
  l'on est déjà venu ; jamais « la sienne » dans une règle. Rien n'est sauvegardé que
  `visited_bases` et `passages_told` (fichier du joueur) : l'état vient des blocs et des bases, par
  `Passages`, la même fonction des deux côtés. `visited_bases` s'écrit même vide : son absence veut
  dire « monde d'avant ce lot ». Ce que montre une vasque dépend de qui la regarde : jamais dans
  l'id du bloc ni dans le maillage des ouvrages.
- **Options d'un monde** : `WorldRules.OPTIONS` et `option_refusal`, écrites monde fermé par
  `WorldShelf.set_options`, jamais ailleurs. Une option nouvelle entre dans les **deux**
  préréglages.
- **Recettes** : condition par `needs` (clé texte), jugée par `Recipes.need_of` chez le serveur et
  dans le sac ; montrée avec sa condition, sans bouton, jamais cachée.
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
| `core/constants.gd` | RAFT_*, vent | `MOVE_REST`, barques ; règle des préréglages (b2) | équipement, qualité | monture | montgolfière | moyen : un bloc par lot, en fin de fichier |
| `core/blocks.gd` | 2 blocs, `aboard` | `form`, `grain`, `passage`, puis ouvert (b1.3, b1.5) | — | — | — | **fort** : les trois ids (30 à 32) sont posés d'avance par le socle commun ; restent les réglages |
| `core/recipes.gd` | poste à bord, 2 recettes | `needs`, 1 recette | 3 recettes | — | 1 recette | fort avec le jalon 10 (étapes 5, 6 et 10) |
| `server/game_server.gd` | construire, retour à bord | `_move_player_to`, attente à terre, deux demandes | barre, main, équipement | monter | déployer | **fort** avec tous les jalons |
| `server/server_player.gd` | `aboard`, `ground_speed` | `waits_ashore`, `visited_bases`, `passages_told` | barre, `equipment` | `companion` | — | fort avec le jalon 10 |
| `server/vehicle_manager.gd`, `vehicles/*` | tout | — | — | — | e1, e2 | faible : le jalon 10 n'y touche presque pas |
| `server/world_save.gd`, `base_manager.gd` | a0, a2 | — (`world_shelf.gd`, `world_guard.gd`, `world_backups.gd` en b2.1) | — | — | — | faible avec le jalon 10, moyen avec le jalon 13 |
| `scenes/game.gd` | messages | messages | messages | messages | messages | moyen : ajouts, peu de réécritures |
| `client/player.gd` | barre, B | E, refus de pose, regard à l'arrivée | marche auto | **réécrit en partie** | pilotage | fort |
| `client/block_interaction.gd` | visée à bord | refus de pose | main, clic droit | — | — | fort avec le jalon 10 (étape 6) |
| `client/hud.gd`, `bag_panel.gd` | aides | aides, liste, piste, recette et sa condition | barre, « Sur moi » | aides | aides | moyen |
| `client/avatar/*` | allure | — | objets, pièces | pose montée | — | moyen |
| `client/block_lights.gd`, `map_view.gd`, `camera_rig.gd` | oui | hauteur d'une lampe, coupe sur la carte | ceinture, zoom | caméra | carte | faible ; moyen avec le jalon 12 (qui s'attache aux mêmes objets) |
| `world/block_library.gd` | 2 motifs | 1 motif | — | — | — | faible |
| `content/waystone/*.json` | carnet | carnet | objets | bêtes, carnet | objets, carnet | moyen : ajouts en fin de section |
| `tests/run_tests.gd` | 1 ligne d'appel par fichier de tests, tests figés du §2.6 | trois lignes d'appel, tests figés | idem | idem | idem | fort si l'on écrit dedans, faible avec les fichiers à part |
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
| Liste des passages déduite des blocs (`core/passages.gd`, 0,25 j de b1.4) | tout de suite | fichier neuf, pur |
| e1, simulation de la montgolfière | après a1 et `wind.gd` | fichier neuf, pur ; à ne lancer que si la question 11 est tranchée « oui » |

Soit environ **3,75 j** sans attendre, **5,5 j** avec e1. **Rien de ceci ne doit être mesuré ni
testé sur la machine pendant que le jalon 10 y mesure ses performances.**

### 14.3 Ce qui attend, et quoi

| Étape | Attend |
|---|---|
| a2 (visée et pose) | jalon 10 étape 6 (`block_interaction.gd`, visée des bêtes), puis le socle commun |
| a3 | jalon 10 étape 5 (postes de recette par clé) et étape 7 (repos au coin du feu) ; le réveil est déjà là (étape 2) |
| a4 | jalon 10 étape 3 (`ground_speed`) et étape 6 (la toison existe à l'étape 5 mais ne s'obtient qu'en approchant une chèvre) |
| b1 | jalon 10 étape 5 (recettes) et le commit des trois blocs (socle commun) : fait |
| b2 | jalon 10 étape 3 (`session_overrides` dans `world_rules.gd`) et les mondes protégés (`WorldShelf`, `WorldHold`) : fait ; b2.2 attend b1 |
| c1, c2, c3 | jalon 10 étapes 5, 6, 7 et 10 |
| d1 à d3 | jalon 10 étapes 3, 4, 6, 8 et 9 ; pas la 11 |
| e2 | a4 ; mieux après c2 (objet utilisable en main) |

Entre lots : 11a et 11b peuvent se construire **en même temps**. 11d ne dépend pas de 11c, mais
tous deux touchent fort `client/avatar/` et `client/player.gd` : l'un après l'autre.

Avec les autres jalons : le 12 (sons) ne bloque rien ici et avance très bien **en même temps** que
11a et 11b. Celui qui passe en second branche les sons de bord : `receive_raft_block` appelle
`BlockSounds`, le feu et les pas suivent la structure du radeau, une entrée `movers` par transport
(plan du 12, §4.8). Le 13 (serveur dédié) profite de a0 et a2 (véhicules sauvés sans client), mais
touche aussi l'envoi des radeaux : un seul filtre et un seul rappel, pour tous les véhicules. Le
socle commun a déjà posé `GameLink` et l'entrée unique des RPC (`_admit`) : chaque `receive_*` d'ici
s'y déclare, chaque `request_*` commence par elle. S'il est passé avant, chaque RPC prend sa ligne
dans `RPC_LIMITS` (bâtir à bord **partage** le seau de casser et poser), et bâtir à bord émet les
**mêmes** événements que bâtir à terre (`block.break?`, `block.place?`), avec le champ `vehicle` en
plus : sinon un mod qui interdit de casser serait contourné. Le 14 (packs) **ignore** `mount`,
`hold` et `wear` dans sa première version, avec un avertissement ; s'il est passé avant, les
recettes sont dans `recipes.json`, qui connaît `needs`. Le 15 exclut l'équipement et la montgolfière
du balluchon, remplit `_leave_refusal`, met ses options sur la page de b2.1 et ajoute celles qui se
choisissent à la création.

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
