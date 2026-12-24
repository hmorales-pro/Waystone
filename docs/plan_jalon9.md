# Jalon 9 « Les pierres de chemin » : arbitrage des trois conceptions et plan

But du jalon (cadrage §5 bis et §8, `docs/but_personnage_mods.md` option 2 ★) :
donner au jeu son **but doux et facultatif**. Une trentaine de **pierres de
chemin** dorment dans les contrées. Les emplacements sont tirés de la seed et
les pierres **posées par le serveur**. On les **rallume** avec une **offrande
rapportée d'une autre contrée**. Une pierre rallumée luit, se voit de loin la
nuit, apparaît sur la carte et grave un court **fragment** dans le carnet.
Quand une pierre brûle dans chacune des cinq contrées terrestres, la
**Pierre-Mère** s'embrase près du point d'arrivée (aurore, épilogue), puis la
partie continue. Le jalon ajoute aussi les **souvenirs par contrée** du
Passeur. Sans suivre ce fil, le jeu reste le bac à sable du jalon 8.

Décisions de l'utilisateur (option recommandée partout, `but_personnage_mods.md`
§1.4 et §2.4) que ce plan respecte :
- dénouement doux, puis on continue ;
- téléportation entre pierres : option du monde, désactivée par défaut ;
  H inchangé ;
- offrande d'un **autre** biome ;
- progression **partagée**, carnet **personnel** ;
- courts fragments gravés ;
- les mondes existants reçoivent les pierres, hors des bases et des
  constructions ; un totem ne peut pas englober une pierre ;
- île du Milieu plus tard ;
- carte entièrement visible, avec des zones floues ;
- souvenirs dans le profil, vérifiés par le serveur (choix connus seulement) ;
- recettes toutes visibles.

---

## Ce que j'ai vérifié dans le code (commit `66ceda8`, revérifié sur `d909517`)

Relevé en lecture seule, croisé avec les trois conceptions et leurs deux
relectures. Le chantier sur l'avatar (`client/avatar/first_person_arms.gd`,
`passeur_mesh.gd`) est commité depuis (`d909517`, « bras en vue subjective
en volume ») et l'arbre de travail est propre ; un autre travail peut
encore y commiter : **aucune étape n'y touche avant l'étape 8**, et l'étape 8
commence par un `git status` / `git log` sur `client/avatar/`.

- **Blocs** : `UNKNOWN := 21`, `COUNT := 22`. Les ids 22 et suivants sont
  libres. L'atlas (`BlockLibrary.base_tile`) tient 64 blocs (27 après ce
  jalon). `Blocks.is_breakable(id)` vaut `is_solid(id) and id != UNKNOWN` :
  c'est un cas particulier à transformer en réglage. `BlockInteraction.try_break`
  traite aussi `UNKNOWN` à part : pas de prédiction, une demande par bloc
  pour recevoir l'explication. `STYLE_MARKS` ne connaît que `"?"`, et il
  n'est peint **que dans l'atlas mid-poly** (`_build_style_atlas`) :
  l'atlas du style *blocs* (`build_atlas_image(false)`, tuiles de 16 px) ne
  peint que `frame`. Une spirale en `mark` serait donc invisible en style
  *blocs* (§8.1).
- **Tests qui figent l'état des blocs** (à mettre à jour à l'étape 1) :
  `tests/run_tests.gd` l. 759 (`COUNT == 22`), l. 785 (« posable = tout sauf
  air, eau, totem, inconnu » : faux pour 22 à 26), l. 3042
  (`light_sources()`), l. 3282 (`framed == 4` : 7 avec les cadres des
  pierres), l. 3625 (**`UNKNOWN == COUNT - 1`** « ajouté à la fin » : faux dès
  qu'on ajoute après lui ; devient `UNKNOWN == 21`, jamais déplacé).
- **Refus expliqués** : `GameServer._EXPLAINED_PREFIXES = ["zone de", "seul ",
  "trop près", "tu as déjà", "bloc inconnu"]`, envoyés au joueur sous la forme
  « Refusé : … ». Un refus sans l'un de ces préfixes reste muet. Aujourd'hui
  un bloc solide non cassable (autre que l'inconnu) donne « rien à casser »,
  muet.
- **Démarrage** (`GameServer.start`) : sauvegarde → `world.setup` →
  `spawn_point` → radeaux → bases (`set_spawn`, `load_save`,
  `_drop_bases_without_totem`) → `JournalKeeper`. Les pierres se posent
  **entre les bases et le `JournalKeeper`**, avant toute arrivée de joueur.
  Les joueurs reçoivent alors les blocs par `world_info["edits"]`.
  `world.json` (et sa table `blocks`, qui contient déjà les ids 22 à 26 du
  programme) est écrit par `WorldSave.load_or_create` **avant** la pose :
  aucun chunk ne peut contenir un id absent de la table.
- **Arrivée d'un joueur** (`_add_player`) : `journal_keeper.player_joined(p)`
  tourne **avant** l'envoi de `world_info` ; ce qu'il note part dans
  `world_info["journal"]`, sans `receive_journal_entry`. Le client ne peut
  donc pas savoir qu'une entrée ainsi notée est nouvelle (§5.4).
- **Carnet** : `Journal.note` n'écrit **jamais** deux fois la même entrée
  (« une entrée n'est jamais réécrite »). Une entrée `pierres/<clé>` ne peut
  donc pas recevoir plus tard un champ « vue allumée ».
- **Pose par le serveur** : `World.apply_block_change` écrit dans `ChunkEdits`
  même si le chunk n'est pas chargé ; `GameServer._set_block` diffuse en plus.
  `ChunkEdits` a déjà `get_raw_block`, `is_locked_at`, `find_blocks_near`
  (sous le mutex) et `find_lights_near`.
- **Bases** : un totem est refusé à Tchebychev ≤ 32 du départ
  (`BASE_ZONE_HALF` 16 + `BASE_SPAWN_CLEARANCE` 16,
  `BaseZone.too_close_to_spawn`). Un totem permis à 33 a une zone qui commence
  à **17** : seules les colonnes à **16 ou moins** du départ sont sûres. La
  Pierre-Mère **et sa zone protégée** doivent y tenir.
  `_bases_unreadable` (`bases.json` illisible : ni chargé ni réécrit) existe
  déjà, ainsi que `_store_bases_now` et `WorldSave.has_file` /
  `player_keys()`.
- **Carnet** : `Journal.to_network` (l. 181-193) et `JournalKeeper.note`
  (l. 147, `receive_journal_entry`) ne laissent passer que les entrées que
  `CarnetContent.has_entry(cat, key)` décrit. Des clés de pierres propres à
  chaque monde (`waystone:stone.3_5`) **n'arriveraient jamais chez le
  client**. Il faut donc une règle de **famille de clés** (§7.1).
  `Journal.condition_met` connaît `{ui}` (seulement `UI_JOURNAL`),
  `{cat, any}`, `{cat, key}` et `{cat, keys, min}`. Une catégorie inconnue est
  déjà gardée par les versions plus anciennes (`_unknown_categories`).
- **Pas de secret possible** : `world_info["edits"]` envoie déjà tous les
  blocs posés, pierres comprises. On ne promet donc aucun secret sur les
  positions : la carte n'affiche simplement pas ce qu'on n'a pas trouvé.
- **Lumières et vue** : `BlockLights` prend les 12 sources posées les plus
  proches (`MAX_BLOCK_LIGHTS`) à 48 blocs : une pierre allumée avec `"light"`
  éclaire **sans code de plus**. Terrain à 160 blocs, caméra `far = 600`
  (`client/player.tscn`) : un rayon au-delà de 600 doit être dessiné plus près.
- **Recettes** : `"station"` est un booléen (établi ou totem). **Gestes** :
  `GESTURE_DIG`, `GESTURE_PLACE`. L'offrande réutilise `GESTURE_PLACE`.
- **Test réseau** (`tests/net_peer.gd`) : l'hôte et le client cassent à
  départ ± 1 et un bloc inconnu est posé à départ + `(-6, 30, -6)`. La
  Pierre-Mère et sa zone protégée restent donc à **7 blocs ou plus** du
  départ. **Il fonde aussi deux bases** : l'hôte sur la première terre à
  `x` = départ + 64 et au-delà (`_found_host_base`, échec si le totem est
  refusé), le client à départ − 33 et au-delà vers l'ouest. Une pierre (à
  64 ou plus du départ) peut tomber dans ces zones selon la seed 424242 :
  ces deux recherches doivent sauter les cases refusées (§13, étape 3).
  `_fly_to` avance de 0,4 bloc par image (24 blocs/s).
- **Tests d'intégration qui fondent des bases** : l. 6687 pose un totem à
  départ + 2 et attend **exactement** « trop près du point de départ du
  monde » (la zone de ce totem touche la garde de la Mère : l'ordre des
  refus compte, §5.1) ; l. 6690 pose un totem à départ + 33 puis plus à l'est
  sans demander `creation_refusal` (même risque que le test réseau). Les
  recherches de l. 7180 passent déjà par `creation_refusal`.
- **Règles** : `WorldRules.to_network()` envoie toutes les clés du
  préréglage *Balade* ; l. 2992 et l. 7403 comparent ce dictionnaire **à
  l'identique** (`{free_flight}`) : à mettre à jour quand les réglages des
  pierres s'ajoutent. `value(key)` renvoie l'override tel quel, sans contrôle
  de type ; seul `free_flight()` se protège d'une valeur mal typée.
- **Outil de captures** (`tools/screenshot.gd`) : il pose un totem à départ
  + 33 et au-delà (résultat non vérifié), et écrit certains blocs
  **sans passer par les refus** (`server._set_block`, `apply_block_change` :
  murs, île de sable, blocs inconnus). Il pourrait écraser une pierre.
- **Versions** : `PROTOCOL_VERSION = 16`, `SAVE_FORMAT_VERSION = 2`,
  `WORLDGEN_VERSION = 2` (**inchangé** par ce jalon), `JOURNAL_VERSION = 1`.
  Les tests qui comptent les modifications comparent un avant et un après
  (`tests/run_tests.gd` l. 4945 et 4972) : le risque est faible, à vérifier
  dès l'étape 3.
- **Profil** : `core/session.gd` l. 102 réserve la section `[souvenirs]`.
  `Appearance.sanitize` jette une clé inconnue : un jalon 8 qui reçoit
  `souvenir` l'ignore sans erreur.
- **Mesure** (banc du plan technique, `bench/sites_bench.gd`, 12 seeds, et
  banc du juge, `juge/strict.gd`, 8 seeds) :

| Méthode | Montagne | Plage | Temps |
|---|---|---|---|
| « premier site du carré » | **0 à 4** (0 sur 2 seeds sur 12) | **0 à 6** (0 sur 1 seed sur 12) | 18 à 31 ms |
| critères stricts (3 × 3 plat), carrés utiles à moins de 900 blocs | 3 à 7 | — | — |
| tout le carré, un site par biome, pente 2 en montagne | 21 à 27 possibles | 11 à 21 | 0,26 à 0,48 s |

  Conclusion : un choix **équilibré par biome**, avec une pente de 2 en
  montagne, est nécessaire. Sinon certains mondes n'ont pas de dénouement
  possible. Le calcul se fait **une seule fois par monde**, et son résultat
  est sauvegardé.

  **Limite de la mesure** (`bench/sites_all.gd`) : elle ne contrôle que 2
  `block_at` par point et garde un seul site par biome. Le plan demande en
  plus le volume protégé (3 × 3 sur ~6 de haut, ~54 `block_at`), la hauteur
  au-dessus de la mer et une liste de repli de 8 sites : **le coût réel est
  à remesurer à l'étape 2** avec l'algorithme définitif (contrôles du moins
  cher au plus cher, `block_at` en dernier). Mesure faite sur Linux, pas sur
  le Mac.
- **Sels de `derive_seed` déjà pris** : 1 à 6 (bruits), 10 (arbres), 11
  (charbon), et `WS.PROPS_SEED_SALT` 7001 / `PROPS_DENSITY_SALT` 7013
  (éléments décoratifs). 12 est libre.

## Notes des trois conceptions

Deux relectures indépendantes (juge 1 / juge 2) :

| Critère (sur 10) | joueur | technique | minimal |
|---|---|---|---|
| Fidélité au cadrage et aux décisions | 8,5 / 8 | 9 / 8 | 6 / 7 (reporte souvenirs et récompense) |
| Faisabilité et risques | 6 / 6 (bug `has_entry`, placement trop strict, pas de reconstruction) | 7 / 8 (étape 2 trop grosse, Mère jusqu'à 18 du départ) | **9 / 9** |
| Plaisir de jeu | **9 / 9** | 7 / 7 (30 zones d'emblée, compteur, récit sec) | 7 / 7 |
| Gagnant désigné | juge 1 | — | juge 2 |

Les deux juges convergent sur une même synthèse : **l'expérience de *joueur*,
l'architecture de *technique* dessous, le découpage et la discipline de
*minimal***.

La synthèse prend :
- de **joueur** : toute la partie « expérience », qui sert de critères
  d'acceptation :
  - la boucle, la première heure, la soirée à deux, le rythme ;
  - la Pierre-Mère visible et **écoutable** dès la minute 0 ;
  - le code **froid / chaud** (turquoise des pierres, or blanc de la Mère,
    ambre des lumières des Passeurs), jamais par la couleur seule ;
  - l'aide du bas avec « tu en as N » et « on en trouve dans les plaines » ;
  - les **témoins** à 32 blocs ; le fragment **lu à la pierre** par l'absent ;
    « Pendant ton absence… » ;
  - les zones floues **progressives** (5 au départ, puis une voisine par
    pierre rallumée), la « trouvée » partagée sur la carte et personnelle dans
    le carnet ;
  - les **gravures par contrée** au-delà du dernier fragment ;
  - l'épilogue en mots sans compteur, les quantités selon les règles et la
    rareté ;
  - la Pierre-Mère en socle et colonne, son rayon doré visible de jour ;
  - les noms des souvenirs, la série de captures par site ;
- de **technique** : la colonne vertébrale :
  - *la seed propose, le serveur décide une fois, la sauvegarde fait foi*,
    avec `layout_version` ;
  - le choix **équilibré par biome** (pente 2 en montagne), le banc, le test
    sur 50 seeds ;
  - l'ordre « `waystones.json` puis chunks », la réconciliation au démarrage,
    la **reconstruction depuis les blocs** si le fichier manque ;
  - `has_edits_near` de rayon 4, l'écart aux **positions sauvegardées** des
    joueurs ;
  - la Mère **sans bloc** en dernier secours ;
  - la matrice de compatibilité, `GESTURE_PLACE`, le premier commit sans
    hausse du protocole, la règle `waystone:waystones` sans interface, le
    tableau des performances ;
  - les souvenirs visibles des autres à la **prochaine entrée** (sans
    `request_set_appearance`) ;
- de **minimal** : le découpage en étapes livrables et jouables une à une
  (sites purs séparés de la pose) ; la **famille de clés** du carnet ;
  l'**adoption** des colonnes existantes ; le joueur coincé remonté par
  `World.standing_y` ; un seul bloc qui éclaire par pierre ; plusieurs
  fragments (la barque gravée, « Il commence comme le tien », « Bienvenue,
  Passeur ») ; l'ordre de sacrifice ; le récapitulatif des jalons suivants.

Corrections qu'aucune des trois conceptions ne faisait :
- `bases.json` illisible au premier démarrage du jalon 9 : la pose est
  **reportée** (§4.3) ;
- Pierre-Mère **et** sa zone protégée à 16 blocs ou moins du départ, et à
  7 ou plus pour le test réseau (§3.4) ;
- aucun « secret » promis (§8.4) ;
- condition de piste qui ignore la Pierre-Mère (§7.4) ;
- refus de l'offrande dits sans « Refusé : » (§5.3).

Corrections de la relecture de complétude (revérifiées dans le code) :
- style *blocs* : `mark` peint aussi dans l'atlas classique, sinon endormie
  et allumée ne diffèrent que par la couleur (§2.2, §8.1) ;
- refus « incassable » générique, tiré du nom du bloc (§2.2, §5.1) ;
- ordre des refus du totem, tests et outils qui fondent des bases (test
  réseau, l. 6690, captures) adaptés aux zones protégées (§5.1, §13, §14) ;
- pas de « vue allumée » dans `pierres/<clé>` (`Journal.note` n'écrit
  jamais deux fois) ; fragment noté à la pierre dès qu'il manque (§5.2) ;
- épilogue de l'absent envoyé après `world_info`, nouveaux venus exclus
  (`absent_keys`, §5.4) ;
- accesseurs typés des règles, mondes du jalon 8 en *Voyage*, tests des
  règles comparés à l'identique (§6) ;
- radeaux sauvegardés, `.tmp` seul, réconciliation sans écraser, adoption
  qui reprend le fil des fragments (§4.2) ;
- fichier du donneur écrit tout de suite (§4.3) ; tableau « qui reçoit
  quoi » (§5.3) ; coût réel du choix à remesurer (§3, §12) ; tests figés
  listés (§13) ; passe Compatibility des captures (§14).

---

# Plan

## 1. Vocabulaire et clés

À l'écran : **pierre de chemin**, **Pierre-Mère**, **rallumer**, **offrande**,
**fragment**, **gravure**, **s'embraser**, **aurore**, **épilogue**,
**souvenir**, **contrée**. On n'écrit jamais « biome », « waystone »,
« quête » ni de pourcentage. Toute clé nouvelle a un espace de noms.

| Chose | Clés |
|---|---|
| Blocs (ids 22 à 26) | `waystone:waystone_foot`, `waystone:waystone_dormant`, `waystone:waystone_lit`, `waystone:mother_dormant`, `waystone:mother_lit` |
| Une pierre | `waystone:stone.<cx>_<cz>` (carré de 256 où elle est proposée : la clé reste stable si la pierre a dévié dans son carré) ; secours : `waystone:stone.<cx>_<cz>.s<n>` |
| Pierre-Mère | `waystone:mother` |
| Offrande | clé du bloc dans la sauvegarde (`waystone:clay`) ; id sur le réseau (comme l'inventaire) |
| Contrée d'une pierre | clé de contrée existante (`waystone:marsh`, `waystone:islets`…) ; `biome` = clé de biome terrestre (pour le dénouement) |
| Catégories du carnet | `pierres` (clés de pierres et `waystone:mother`), `fragments` (texte simple, comme les autres) |
| Fragments | `waystone:fragment.01` … `.15`, puis `waystone:engraving.<contrée>` |
| Savoir-faire | `waystone:relight_stone` (« Rallumer une pierre ») |
| Étapes | `waystone:first_stone`, `waystone:mother_lit` (l'épilogue) |
| Piste | `waystone:piste.waystones` (avant `waystone:piste.journal`) |
| Règles du monde | `waystone:waystones` (pierres dans ce monde, vrai partout) ; `waystone:offering_range` ; réservé sans code : `waystone:waystone_travel` |
| Souvenirs | `waystone:souvenir.acorn`, `.straw_hat`, `.glowmoss_sprig`, `.grey_feather`, `.shell_necklace` ; aucun : `waystone:none` |
| Fichier | `waystones.json` dans `user://saves/<monde>/` |

## 2. Les blocs

### 2.1 Forme : vrais blocs (collisions en cubes exacts), habillés en mid-poly

Soit `g` le dessus naturel du sol.
- **Pierre de chemin** = colonne de **2 blocs** : `waystone_foot` en `g + 1`,
  `waystone_dormant` (puis `waystone_lit`) en `g + 2`. Elle est plus haute
  que le Passeur, se vise sans se baisser, et seul le haut change d'état.
- **Pierre-Mère** = **socle 3 × 3** de `waystone_foot` en `g + 1`, puis au
  centre `waystone_foot` en `g + 2` et `g + 3`, et le **cœur**
  `mother_dormant` (puis `mother_lit`) en `g + 4`. Les décalages sont dans
  `WS.MOTHER_SHAPE`.
- Sous un socle, un creux d'un bloc (deux en montagne) est comblé de
  `waystone_foot` (« fondation »). On ne creuse ni n'aplanit jamais.
- **Un seul bloc éclaire par pierre** (le haut) : la réserve de 12 lumières
  suffit. La Mère n'a qu'un cœur, donc une seule source.

### 2.2 Ids et définitions (à la fin, jamais réordonnés ; hors `PLACEABLE` et `UNLIMITED`)

| Id | Clé | Nom | Réglages de `DEFS` |
|---|---|---|---|
| 22 | `waystone_foot` | Socle gravé | `solid`, `unbreakable`, `look: crafted`, pierre claire `#b9b4a8`, `frame` sombre |
| 23 | `waystone_dormant` | Pierre de chemin | `solid`, `unbreakable`, ardoise `#4d5866`, `frame`, `mark: "spiral"`, `dress: "waystone"` |
| 24 | `waystone_lit` | Pierre de chemin rallumée | idem mais `mark: "spiral_lit"`, + `emissive`, `light {turquoise #9fe8d8, énergie 1,4, portée 10}`, `beam {color, width, height}` |
| 25 | `mother_dormant` | Pierre-Mère | `solid`, `unbreakable`, cœur noir, `mark: "spiral"`, `dress: "mother"` |
| 26 | `mother_lit` | Pierre-Mère embrasée | idem mais `mark: "spiral_lit"`, + `emissive`, `light {or blanc #ffe9a8, énergie 2,4, portée 16}`, `beam {…, always: true}` |

Nouveaux **réglages génériques** (règle Mods : jamais « si c'est la pierre »
dans le code) :
- `"unbreakable": true` : lu par `Blocks.is_breakable`. **`UNKNOWN` passe au
  même réglage**, et son cas en dur disparaît de `is_breakable` et de
  `try_break`. Le refus du bloc inconnu garde son message propre (testé en
  premier dans `handle_break`). Pour tout autre bloc incassable, le message
  est **générique**, construit depuis la définition : « ne se casse pas
  (Pierre de chemin) » (`"ne se casse pas (%s)" % nom`), préfixe
  `"ne se casse pas"` ajouté à `_EXPLAINED_PREFIXES`. Jamais un texte « si
  c'est la pierre » dans `handle_break` (règle Mods : un bloc incassable
  d'un pack aura le bon message).
- `"dress"` : habillage mid-poly du haut d'une colonne (§8.1).
- `"beam"` : rayon visible de loin (§8.2) ; `always` = visible le jour.
- `mark: "spiral"` (endormie) et `mark: "spiral_lit"` (allumée : spirale
  pleine et rayons, une forme différente) : nouvelles entrées de
  `BlockLibrary.STYLE_MARKS`. **Le réglage `mark` est aussi peint dans
  l'atlas du style *blocs*** (`build_atlas_image(false)`, rectangles de
  `STYLE_MARKS` ramenés de `STYLE_DESIGN_PX` 32 à `TILE_PX` 16) : c'est un
  réglage générique, il ne doit pas dépendre du style. Effet de bord voulu,
  à signaler : le bloc inconnu prend son « ? » en style *blocs* aussi
  (capture `1o_blocs_inconnus --style=blocs` changée, test de l'atlas
  classique étendu).

`light_sources()` devient `[TOTEM, LANTERN, CAMPFIRE, WAYSTONE_LIT,
MOTHER_LIT]`. Aucune n'est générée par le relief (le test existant le vérifie
toujours). Les ids 22 à 26 restent < 1024 (`WS.BASE_BLOCK_IDS`).

Un monde du jalon 9 rouvert par le jeu du jalon 8 voit les ids 22 à 26 comme
des **caisses fantômes incassables**, avec leur id gardé (R3). Socle compris :
contrairement à un socle en `CUT_STONE`, il ne peut pas être cassé par une
version plus ancienne.

## 3. Emplacements : la seed propose (`world/waystone_sites.gd`, logique pure)

`class_name WaystoneSites`, fonctions statiques, sans nœud, ni RNG ni cache
partagé ; seulement `WorldShape` et `WorldFeatures.hash2`, avec le sel
`WorldShape.derive_seed(seed, WS.WAYSTONE_SALT)` (12 : les sels 1 à 6, 10,
11, 7001 et 7013 sont pris). **Rien dans `WorldGenerator`** : relief, `block_at` et
empreinte sont inchangés.

### 3.1 Sites possibles d'un carré
Le monde est découpé en carrés de `WS.WAYSTONE_CELL` = 256 (8 × 8 = 64).
`candidates_in_cell(shape, cx, cz)` parcourt une grille de pas
`WAYSTONE_SEARCH_STEP` (8), à `WAYSTONE_CELL_MARGIN` (24) des bords, dans un
ordre décalé par `hash2`. Un point convient si :
- `edge_factor` vaut 1, le biome est terrestre (`Biomes.LAND`), le dessus est
  naturel et non liquide, et `g ≥ SEA_LEVEL + WAYSTONE_MIN_ABOVE_SEA` (2) ;
- la pente reste ≤ `WAYSTONE_MAX_SLOPE` (1) à `WAYSTONE_SLOPE_PROBE` (2) blocs
  dans les 4 directions ; `WAYSTONE_MAX_SLOPE_MOUNTAIN` (2) en montagne ;
- le **volume protégé** (3 × 3, de `g + 1` jusqu'au haut + la garde
  au-dessus, §5.1) ne contient aucun bloc solide généré (`block_at` : ni tronc
  ni feuillage). Sinon, une feuille resterait coincée dans une zone où l'on ne
  casse rien ;
- il est à plus de `WAYSTONE_SPAWN_CLEARANCE` (64) du départ.

Ordre des contrôles, du moins cher au plus cher : `column` (biome, dessus,
hauteur), bord du monde, distance au départ, pente (4 sondes), et le volume
protégé (`block_at`, le plus lent : ≤ 3 calculs de colonne chacun) en
dernier, seulement pour un point qui a passé le reste.

On garde **le premier site par biome** du carré, plus une **liste de repli**
(les sites suivants du même biome, au plus `WAYSTONE_SITES_KEPT` = 8) pour
les mondes existants. Chaque site porte sa clé, sa position, son biome, sa
contrée (`Journal.region_of` : îlots, cimes) et sa distance au départ.

### 3.2 Choix équilibré (`plan(shape, spawn)`)
1. **Garantie de proximité** (idée de *minimal*) : pour chaque biome
   terrestre, les `WAYSTONE_NEAR_MIN` (2) carrés **les plus proches du
   départ** qui offrent ce biome à moins de `BIOME_MAX_TRAVEL` (900) le
   prennent. Pour la plage, seule une **plage de côte** compte : un îlot
   demande le radeau, il vient en plus. Les sites de repli de ces pierres
   (et de celles du secours) sont **filtrés** de la même façon (à moins de
   900, plage de côte) : à l'étape 3, la « première place libre » d'un monde
   existant tient encore la garantie.
2. **Équilibre** (idée de *technique*) : les autres carrés, dans un ordre tiré
   de la seed, prennent le biome disponible **le moins servi** jusque-là
   (égalité : `hash2`), jusqu'à `WAYSTONE_TARGET` = 30 pierres, moins la
   place gardée pour les pierres proches qui manquent encore après
   l'étape 1 (elles viendront du secours ; le total reste ≤ 30). Attendu :
   environ 6 par contrée, au moins `WAYSTONE_MIN_PER_BIOME` = 4.
3. **Secours** : si un biome n'a toujours pas ses 2 pierres à moins de 900,
   on relâche la pente de 1 pour ce biome seul. Sinon on cherche en spirale
   depuis le départ (pas `WAYSTONE_RESCUE_STEP`), à plus de `WAYSTONE_CELL / 2`
   de toute autre pierre (clé `….s<n>`). Sur le banc, ce cas n'arrive jamais ;
   le test sur 50 seeds le surveille. Si la spirale elle-même échoue :
   `push_warning` (seed, biome, nombre manquant).

### 3.3 Offrande et quantité (fonction pure, fixée à la pose)
- **Matière** : la ressource d'un des **4 autres** biomes terrestres (sable,
  argile, bois, mousse luisante, charbon), tirée par `hash2` **avec rotation**
  pour que chacune soit demandée à peu près autant. Une pierre de plage (îlots
  compris) ne demande jamais de sable.
- **Quantité** : un point de la plage `waystone:offering_range` du préréglage
  (*Balade* 4 à 6, *Voyage* 5 à 8, §6), choisi par `hash2`, puis réduite
  pour les ressources rares (`WS.OFFERING_RARITY = {"waystone:glowmoss": -1,
  "waystone:coal_ore": -1}`, par clé texte), **jamais sous 4**
  (`WS.WAYSTONE_OFFERING_FLOOR`). On reste toujours dans les « 4 à 8 »
  décidés. La plage est lue par un accesseur typé
  (`WorldRules.offering_range()`, §6) : un override mal formé prend la valeur
  du préréglage, et le résultat est toujours borné à [4, 8].
- **Matières** : bois = `waystone:log` (la ressource de la forêt est le
  tronc, `Biomes.DEFS`), charbon = `waystone:coal_ore` (`drop_of` rend le
  bloc lui-même). Aucune n'est un bloc des pierres (22 à 26).

**Depuis « le charbon en veine » (mondes neufs seulement).** Le tour de rôle passe
les matières qu'on ne trouve pas à `WS.OFFERING_REACH` blocs de la pierre ou moins
(`world/offering_sources.gd`, pur : gisements à nu, plaques d'argile, mousse,
arbres de la forêt, sable, en quantité suffisante) ; si toutes sont trop loin, la
plus proche. Champ `near_offerings` de `world.json`, écrit à la création : les
mondes d'avant gardent leurs offrandes, même reconstruites depuis les blocs.
Mesure sur beaucoup de graines : `tools/offerings_check.gd`.

### 3.4 Pierre-Mère (`mother_site(shape, spawn)`)
- Premier site, en spirale, dans l'anneau de Tchebychev
  [`MOTHER_RING_MIN` = 9, `MOTHER_RING_MAX` = 12] autour du départ. Le
  socle 3 × 3 doit être presque plat (pente ≤ 1 sur 5 × 5), sans rien de
  généré dans son volume protégé, et jamais sur la colonne d'arrivée. À
  défaut, on prend le moins pentu de l'anneau (avec fondation).
- **Bornes testées** :
  - `MOTHER_FALLBACK_MAX` (14) + `MOTHER_GUARD_HALF` (2) ≤
    `BASE_SPAWN_CLEARANCE` (16) : la Mère et sa zone protégée ne touchent
    jamais une zone de base, existante ou future ;
  - `MOTHER_RING_MIN` − `MOTHER_GUARD_HALF` > 6 : départ ± 1 et
    `UNKNOWN_OFFSET` de `tests/net_peer.gd` restent libres.
- À 9 à 12 blocs, la Mère est en vue dès l'arrivée.

### 3.5 Zone floue (`hint_center(seed, key, pos)`)
Le centre est décalé de la vraie position d'au plus `WAYSTONE_HINT_OFFSET`
(0,6) × `WAYSTONE_HINT_RADIUS` (64), par `hash2`. La pierre est toujours dans
le cercle, jamais au milieu, et le décalage est le même à chaque calcul.

Coût visé : < 1 s par monde (mesuré : 0,26 à 0,48 s), une seule fois. Le
calcul tourne dans `start()` ; il passe dans un `WorkerThreadPool` si la
mesure dépasse 1 s sur le Mac (`WorldShape` est sûr en lecture depuis
plusieurs fils, comme pour la carte).

## 4. Pose par le serveur : il décide une fois, la sauvegarde fait foi

### 4.1 `core/waystones.gd` et `server/waystone_keeper.gd`
- `core/waystones.gd` (`class_name Waystones`, logique pure) contient l'état
  (pierres, Mère, fragment suivant), la lecture et l'écriture avec les
  inconnus gardés (`KNOWN_KEYS`, `_extra`, `SaveData.unknown_fields`), et :
  - `entry_for_network` ;
  - `stone_at_column(pos)` (colonne, socle compris ; partagé client et
    serveur) ;
  - `guard_contains(cell)` ;
  - `mother_ready()` ;
  - `next_fragment()` ;
  - `neighbor_to_reveal(key)` ;
  - `regions_lit()`.
- `server/waystone_keeper.gd` (`class_name WaystoneKeeper`), nœud enfant de
  `GameServer` comme `JournalKeeper`, pose, rallume, embrase et sauvegarde.

### 4.2 Au démarrage (après `_drop_bases_without_totem()`, avant le `JournalKeeper`)
1. **Lire** `waystones.json` (`save.load_waystones()`).
2. **Illisible** (fichier présent, `_load_json` renvoie null) :
   `_waystones_unreadable`, `push_warning`, copie `.corrompu` (déjà faite).
   On ne pose rien, on ne réconcilie rien et on ne réécrit rien de toute la
   partie. L'offrande est refusée : « les pierres de chemin dorment pour cette
   partie ». Surtout ne pas reposer : on doublerait les pierres.
3. **Absent**, `bases.json` illisible (`_bases_unreadable`) : la pose est
   **reportée** à une prochaine ouverture (`push_warning`, rien d'écrit),
   sinon une pierre pourrait tomber dans une base inconnue. L'offrande est
   refusée avec le même message.

   « Absent » = `_load_json` rend null **et** ni `waystones.json` ni
   `waystones.json.tmp` n'existent, ou seul un `.tmp` illisible existe
   (coupure pendant la toute première écriture : les chunks, écrits après,
   n'ont alors rien reçu). Dans ce dernier cas, l'adoption ci-dessous
   empêche tout doublon si des blocs existent quand même.
4. **Absent**, des blocs 22 à 26 déjà dans les modifications (fichier
   supprimé à la main, ou arrêt brutal avant l'écriture du fichier) :
   l'**état est reconstruit depuis ces blocs**, sans reposer. Chaque colonne
   est **adoptée** :
   - clé du carré ;
   - endormie ou allumée selon le bloc du haut ;
   - offrande recalculée par `offering_of` ;
   - pas de fragment ni d'auteur connu (« rallumée autrefois ») ;
   - deux colonnes dans le même carré : la seconde prend une clé de secours
     `….s<n>` ;
   - `next_fragment` reprend à 1 + le nombre de pierres adoptées allumées,
     pour que le fil continue sans trou ni doublon ; les adoptées allumées
     ne comptent pas dans les `participants` de l'épilogue.

   L'état est ensuite écrit, et les pierres du plan encore manquantes sont
   posées normalement (étape 5). Nouvelle requête :
   `ChunkEdits.find_blocks_of(ids)`, un parcours des seules modifications.
5. **Absent** et règle `waystone:waystones` vraie (lue par l'accesseur typé
   `WorldRules.waystones_enabled()`, §6) : **poser**. Règle fausse : on ne
   pose rien et on **n'écrit rien** ; la règle est relue à chaque ouverture
   tant que `waystones.json` n'existe pas. Si elle devient vraie plus tard,
   la pose se fait comme pour un monde existant (tous les contrôles). Si elle
   devient fausse après la pose, les pierres restent (on ne retire jamais un
   bloc posé). Pour chaque
   pierre de `WaystoneSites.plan`, on prend la première place de sa liste
   (premier site, puis repli) qui passe **tous** les contrôles. Sinon on
   essaie un autre biome du même carré, s'il reste équilibré. Sinon on
   **renonce** (`skipped`, jamais retenté). Contrôles :
   - aucune colonne de la zone protégée n'est dans une zone de base
     (`bases.base_at`) ;
   - **aucune modification** dans le cube de rayon `WAYSTONE_CLEAR_RADIUS` (4)
     autour de la colonne : ni maison, ni trou. Nouvelle requête
     `ChunkEdits.has_edits_near(center, radius)` sous le mutex, sur le modèle
     de `find_blocks_near` ;
   - aucun chunk verrouillé touché (`is_locked_at`) ;
   - à plus de `WAYSTONE_PLAYER_CLEARANCE` (3) blocs de la **position
     sauvegardée** d'un joueur (`save.player_keys()`, l'ancien hôte `hote`
     compris), sinon un joueur qui revient se retrouverait dans la pierre.
     Un fichier joueur illisible n'a pas de position connue : avertissement
     dans le journal du serveur, et c'est le filet « joueur coincé » qui le
     protège une fois le fichier réparé ;
   - aucun **radeau sauvegardé** dans le volume (`vehicles.occupies_block`,
     radeaux chargés avant les bases dans `start()`) : un radeau échoué sur
     une plage ne se retrouve pas dans une pierre.

   **Pierre-Mère** : mêmes contrôles dans son anneau, puis jusqu'à
   `MOTHER_FALLBACK_MAX` (14). Si rien ne passe (on a beaucoup bâti près du
   départ), **pas de bloc de Pierre-Mère**. Le dénouement se fait alors par
   l'aurore et l'épilogue seuls (`mother.pos = null`), cas signalé dans le
   journal du serveur et testé. On ne remplace **jamais** un bloc posé.

   Les blocs sont écrits par `world.apply_block_change` (aucun joueur n'est
   encore là), puis `_store_waystones_now()` : **`waystones.json` d'abord,
   chunks touchés ensuite**.
6. **Présent** : charger puis **réconcilier**. Pour chaque pierre, si le bloc
   brut (`get_raw_block`) du socle ou du haut n'est pas celui attendu
   (endormie ou allumée) et que le chunk n'est pas verrouillé, on le repose et
   on le note dans le journal du serveur. Cela couvre l'arrêt brutal entre le
   fichier et les chunks. **On ne repose que sur une case sans modification
   de joueur** : relief naturel, air, ou l'autre état de la même pierre
   (endormie / allumée). Une case qui porte un autre bloc posé (chunk restauré
   à la main, sauvegarde mélangée) reste telle quelle, avec un avertissement :
   la pierre garde ses données mais aucun bloc n'est écrasé. Un bloc posé dans
   la zone protégée par une version plus ancienne reste en place : on
   n'efface jamais un bloc de joueur.

   Même chose pour les découvertes : une pierre notée dans `discoveries`
   (`pierres/<clé>`, `world.json`) mais pas `found` dans `waystones.json`
   (les deux fichiers ne s'écrivent pas au même moment) passe `found`, avec
   le pseudo et le jour de la découverte. `waystones.json` fait foi pour la
   carte, `discoveries` pour « trouvée d'abord par… » dans le carnet.
7. Donner à `BaseManager` les zones protégées (`bases.set_waystone_guards(...)`,
   comme `set_spawn`) pour le refus du totem. Les pierres d'un espace de
   noms inconnu qui ont une `pos` lisible y sont **comprises** (le serveur
   protège leur zone ; elles ne sont pas envoyées, §10, et une prédiction du
   client y est annulée par `_reject`, comme dans une base).

`layout_version` (`WS.WAYSTONE_LAYOUT_VERSION` = 1) : une version future de
l'algorithme ne repose **rien** dans un monde déjà servi. Elle ne pourra
qu'**ajouter** ce qui manque (pierres d'un pack), jamais déplacer.

**Joueur coincé** (dernier filet) : à `request_join`, une position
sauvegardée dans un bloc solide d'une pierre ou de sa zone protégée est
remontée au-dessus (`World.standing_y`).

**Annonce aux vétérans** : voir §7.5 (affichage seulement).

### 4.3 `waystones.json` (fichier à part, comme `bases.json`)
```json
{
  "version": 1,
  "layout_version": 1,
  "placed_day": 1,
  "stones": {
    "waystone:stone.3_5": {
      "pos": [842, 71, 1360], "biome": "waystone:marsh", "region": "waystone:marsh",
      "offering": "waystone:sand", "amount": 5,
      "revealed": true, "found": true, "found_by": "Tom", "found_day": 4,
      "lit": true, "lit_by": "Tom", "lit_day": 5, "fragment": "waystone:fragment.02"
    }
  },
  "skipped": ["waystone:stone.6_1"],
  "mother": {"pos": [1031, 66, 998], "lit": false, "lit_day": 0, "lit_time": 0.0,
             "participants": [], "absent_keys": []},
  "next_fragment": 3
}
```
- Pourquoi un fichier à part : l'état change à chaque rallumage et s'écrit
  **tout de suite** (comme une base). Il peut être déclaré illisible sans
  bloquer le monde, et un pack pourra y ajouter ses pierres. `world.json` ne
  change pas (ni `KNOWN_KEYS` ni `SAVE_FORMAT_VERSION`) ; seules les
  catégories `pierres` et `fragments` s'ajoutent dans `discoveries`, qui est
  déjà générique (`JournalKeeper.note` y réclame toute entrée notée).
- `pos` = position du **socle**. Offrande par **clé texte**. Une offrande
  inconnue (pack absent) garde la pierre, montrée, mais on ne peut pas la
  rallumer : « offrande d'une autre version du jeu ».
- Pierres d'un espace de noms inconnu, champs inconnus d'une pierre, de
  `mother` ou du fichier : gardés tels quels. `version` plus grande : lu pour
  ce qui est compris, jamais rabaissé. `layout_version` plus grande : rien
  n'est reposé.
- Écriture `.tmp` puis renommage (`_store_json`) ; lecture avec reprise du
  `.tmp` et copie `.corrompu` (`_load_json`). Écrit tout de suite après la
  pose, une découverte, un rallumage, l'embrasement, et dans `save_all()`
  (sauf s'il était illisible au démarrage, ou si la pose est reportée ou la
  règle fausse : rien à écrire). Les entiers relus du JSON (positions,
  jours, quantités) sont reconvertis en `int` ; `lit_time` s'écrit en
  pleine précision (`full_precision`, comme l'heure du monde).
- Après un rallumage accepté, le **fichier du donneur** est écrit aussi
  (`save.store_player`) : sinon, après un arrêt brutal, la pierre resterait
  allumée (fichier écrit) et l'offrande reviendrait dans son inventaire
  (fichier joueur de la dernière sauvegarde automatique).
- `absent_keys` (rempli à l'embrasement) : clés des joueurs **déjà venus
  dans ce monde** (`save.player_keys()`) et absents ce soir-là. Seuls eux
  recevront l'épilogue « absent » (§5.4) ; un joueur arrivé plus tard n'est
  pas un absent.

### 4.4 Compatibilité (matrice)

| Situation | Ce qui se passe |
|---|---|
| Monde neuf | pose à la création (contrôles trivialement vrais) |
| Monde du jalon 8 ouvert au jalon 9 | `waystones.json` absent → pose hors bases, constructions, radeaux et joueurs ; règles du monde inchangées : un monde d'avant le jalon 8 est en *Balade*, un monde créé au jalon 8 **garde son préréglage** (*Voyage* : quantités 5 à 8) ; pierres permises dans les deux |
| Base fondée par le jalon 8 autour d'une pierre (rouvert au jalon 8 entre-temps) | base gardée telle quelle ; la garde de la pierre est vérifiée **avant** `bases.build_refusal`, et l'offrande ne consulte jamais `build_refusal` : la pierre reste à tous |
| `WORLDGEN_VERSION` changé par un jalon futur | les pierres sont des modifications : elles restent à leur place même si le relief dessous change (pierre en l'air ou enterrée). Ce jalon-là devra le traiter (réconciliation qui ajoute une fondation, jamais un déplacement) : noté dans `CLAUDE.md` |
| Même cas avec `bases.json` illisible | pose reportée, rien d'écrit, message dans le journal du serveur |
| Monde du jalon 9 rouvert au jalon 8 | blocs 22 à 26 en caisses fantômes incassables ; `waystones.json` ignoré et intact ; catégories `pierres` et `fragments` gardées ; `[souvenirs]` ignoré ; clé d'apparence `souvenir` jetée par `sanitize` |
| Retour au jalon 9 ensuite | réconciliation (§4.2-6) |
| `waystones.json` supprimé, blocs présents | état reconstruit depuis les blocs (adoption), aucun doublon |
| `waystones.json` illisible | inertes : rien posé ni réécrit, offrande refusée ; à réparer à la main (comme `bases.json`) |
| Chunk d'une pierre verrouillé (format plus récent) | pierre gardée telle quelle, offrande refusée (message existant « morceau de monde d'une version plus récente ») |
| Override `waystone:waystones` faux avant la première ouverture | aucune pierre, rien d'écrit ; carte, carnet et piste sans pierres ; si l'override est retiré plus tard, pose comme pour un monde existant |
| Override `waystone:waystones` passé à faux après la pose | pierres gardées (jamais retirées) ; règles inchangées pour elles |
| Joueur arrivé **après** l'embrasement | pas d'épilogue « absent » ni « Pendant ton absence » ; la Mère est notée embrasée dans « Pierres » (« Elle brûlait déjà à ton arrivée. ») et l'aurore se revoit depuis le carnet |

## 5. Règles serveur

### 5.1 Incassable, zone protégée, totem
- **Incassable** : `handle_break` refuse « ne se casse pas (Pierre de
  chemin) », message générique tiré du nom du bloc (§2.2, préfixe
  `"ne se casse pas"`). Le bloc inconnu garde son message.
- **Zone protégée** : colonnes à ≤ `WAYSTONE_GUARD_HALF` (1, donc 3 × 3) de la
  pierre, ou à ≤ `MOTHER_GUARD_HALF` (2, donc 5 × 5) de la Mère, de `g`
  (le sol sous le socle) jusqu'au haut + `WAYSTONE_GUARD_ABOVE` (3). On n'y
  casse ni n'y pose rien. On ne peut donc ni enterrer, ni emmurer, ni faire
  flotter une pierre : elle reste à tous. Bâtir à 2 blocs reste libre.
  `WaystoneKeeper.build_refusal(cell)`, appelé dans `handle_break` et
  `handle_place` **avant** `bases.build_refusal`, renvoie « autour d'une
  pierre de chemin, le sol reste libre » (préfixe `"autour d'une pierre"`,
  **ajouté à `_EXPLAINED_PREFIXES`**). Dans `handle_place`, le contrôle vaut
  aussi pour le totem (avant `creation_refusal`).
- **Totem** : `BaseManager.creation_refusal` refuse une zone qui toucherait
  une zone protégée : « trop près d'une pierre de chemin : elle doit rester à
  tous » (préfixe existant `"trop près"`). Ce contrôle vient **en dernier**,
  après « hors du monde », « trop près du point de départ », « tu as déjà… »
  et le chevauchement de bases : un totem près du départ garde son message
  actuel (test l. 6687), alors que sa zone touche aussi la garde de la Mère.
- **Autres écritures du serveur** : seuls `handle_break`, `handle_place` et
  l'offrande changent des blocs au nom d'un joueur (`_set_block`). Le retrait
  d'une base sans totem et les radeaux n'écrivent aucun bloc. Rien d'autre à
  protéger.
- **Client** : `BlockInteraction.try_break` traite **tout bloc incassable**
  et toute cellule d'une zone protégée (`Waystones.guard_contains` sur la
  liste reçue) comme le bloc inconnu aujourd'hui : pas de prédiction, une
  demande par bloc pour l'explication. `try_place` ne prédit pas dans une zone
  protégée.

### 5.2 Trouver une pierre
`JournalKeeper.tick` (déjà au plus une fois par seconde, avec la contrée)
regarde les pierres à ≤ `WAYSTONE_FOUND_DISTANCE` (20, horizontal) du joueur,
soit une trentaine de distances.
- Première fois **pour lui** : entrée `pierres/<clé>` `{day, at}` et
  `Discoveries.claim` (« trouvée d'abord par… »).
- Première fois **pour le monde** : `found`, `found_by`, `found_day` dans
  `waystones.json`, et `receive_waystone(entry, "found")` à tous : la carte de
  chacun montre le losange (la recherche est partagée).
- Pierre **allumée** à ≤ 20 dont il n'a **pas encore le fragment** : on
  note `fragments/<fragment>` (`{day, stone}`), **indépendamment de
  `pierres/<clé>`**. C'est ainsi qu'un absent le lit, même s'il avait trouvé
  la pierre endormie avant qu'un autre la rallume : le récit attend sur
  place. (`Journal.note` n'écrit jamais deux fois une entrée : l'état « vu
  allumée » ne se garde donc pas dans `pierres/<clé>`, mais se lit dans
  `fragments` ; l'état du monde vient de la liste reçue.)
- La Pierre-Mère est notée de la même façon (`pierres/waystone:mother`) dès
  l'arrivée (elle est à 9 à 14 du départ, donc à ≤ 20). Mère **sans bloc**
  (`mother.pos` nul) : notée à l'entrée dans le monde
  (`WaystoneKeeper.player_entered`, §5.4).

### 5.3 Rallumer (`request_offer(pos: Vector3i, player_pos: Vector3)` → `handle_offer`)
1. `_end_emote(p)` ; `_check_common` (portée depuis l'œil, chunk verrouillé).
2. `Waystones.stone_at_column(pos)` : la colonne visée, socle compris ;
   sinon rien (non montré).
3. État illisible ou pose reportée : « les pierres de chemin dorment pour
   cette partie ». Déjà allumée : « Cette pierre brûle déjà. » (le second de
   deux joueurs simultanés garde ses blocs). Offrande inconnue : message
   ci-dessus.
4. `p.inventory.has(offrande, n)`, sinon « Il faut 6 × Argile (tu en as 2) —
   on en trouve dans les plaines. ».
5. **Tout ou rien**, comme `handle_craft` :
   - `inventory.remove`, `_send_inventory` ;
   - `_set_block(haut, WAYSTONE_LIT)`, `_broadcast_gesture(GESTURE_PLACE)` ;
   - état `lit`, `lit_by`, `lit_day`, et `fragment` = `next_fragment()` ;
   - **révélation de la zone voisine** (`neighbor_to_reveal` : la pierre la
     plus proche ni révélée, ni trouvée, ni allumée) ;
   - `_store_waystones_now()`.
6. Diffusion à tous : `receive_waystone(entry, "lit")` et, s'il y a lieu,
   `receive_waystone(voisine, "revealed")`. Message : « Pierre de chemin
   rallumée. » pour soi, « Tom a rallumé la pierre de chemin du Marais. » pour
   les autres.
7. Carnet du donneur **et des témoins** (≤ `WAYSTONE_WITNESS_DISTANCE` = 32,
   positions connues du serveur) : `pierres/<clé>` (s'ils ne l'avaient pas),
   `fragments/<fragment>`. Pour le donneur
   seulement : `savoir_faire/waystone:relight_stone` et
   `etapes/waystone:first_stone` (premiers seulement).
8. Test du **dénouement** (§5.4).

Les réponses de l'offrande sont envoyées par `receive_message` avec leur
propre texte, **sans « Refusé : »** : le ton reste doux. Rien n'est retiré
avant l'acceptation. Il n'y a pas d'offrande partielle (pas de « 3/6 »).

**Côté client** : aucune prédiction (comme `handle_craft`) ; l'inventaire
change à `receive_inventory`. À l'appui sur E, le client arrête sa propre
émote (`avatar.stop_emote()`, comme `try_break`). Son geste « poser » et
celui de ses bras se jouent à la réponse acceptée (`receive_waystone(…,
"lit")` dont `lit_by` est lui), jamais pour un refus. Le serveur écrit
`waystones.json` puis le fichier du donneur (§4.3).

**Qui reçoit quoi** (deux joueurs ou plus) :

| Qui | Pierre trouvée (1re fois du monde) | Pierre rallumée | Mère embrasée |
|---|---|---|---|
| Le joueur concerné | `pierres/<clé>` (carnet), `receive_discovery`, `receive_waystone(found)` | message « Pierre de chemin rallumée. », `receive_inventory`, carnet (`pierres`, `fragments`, `relight_stone`, `first_stone`), `receive_waystone(lit)` et voisine `revealed` | carte de texte, étape + épilogue (`receive_journal_entry`), `receive_mother(lit)` |
| Témoins connectés à ≤ 32 | `receive_waystone(found)` (carte), `receive_discovery` | message « Tom a rallumé… », `receive_waystone`, carnet `pierres/<clé>` et `fragments/<fragment>` | idem le joueur concerné (tous les présents) |
| Autres connectés | `receive_waystone(found)`, `receive_discovery` | message, `receive_waystone` (carte, rayon) ; rien dans le carnet | idem (tous les présents) |
| Absents (déjà venus) | état dans `world_info` à l'entrée | état dans `world_info` ; fragment noté en passant à ≤ 20 | épilogue « absent » envoyé **après** `world_info` à l'entrée (§5.4) |
| Nouveaux venus | état dans `world_info` | idem absents | pas d'épilogue ; Mère notée embrasée |

Deux offrandes à la même pierre : le serveur les traite l'une après
l'autre. La première passe ; la seconde reçoit « Cette pierre brûle déjà. »
et garde ses blocs, mais son auteur, s'il est à ≤ 32, est **témoin** de la
première et reçoit le fragment. Deux offrandes à deux pierres différentes
dans la même image : fragments k et k + 1 dans l'ordre de traitement ; si la
seconde complète les cinq contrées, elle embrase la Mère (une fois) et les
deux donneurs sont dans `participants`. Le donneur est noté avant les
témoins (« trouvée d'abord par » lui revient).

### 5.4 Dénouement
`Waystones.mother_ready()` est vrai quand les **biomes** des pierres
allumées couvrent `Biomes.LAND` (un îlot compte comme plage, une cime comme
montagne). Vrai pour la première fois (après une offrande, ou à la
réconciliation d'un monde rouvert) :
- si `mother.pos` existe : `_set_block(cœur, MOTHER_LIT)` ;
- `mother = {lit: true, lit_day, lit_time (heure du monde), participants
  (pseudos distincts des lit_by, dans l'ordre)}` ; écriture immédiate ;
- `receive_mother(state, "lit")` à tous ;
- étape `waystone:mother_lit` avec l'instantané de l'épilogue (§7.3) pour
  chaque présent ; `absent_keys` = joueurs déjà venus (`save.player_keys()`)
  qui ne sont pas connectés. Un **absent** la reçoit à sa prochaine entrée,
  avec la mention « absent », par un nouvel appel
  `WaystoneKeeper.player_entered(p)` fait dans `_add_player` **après**
  l'envoi de `world_info` (et non dans `player_joined`, qui tourne avant :
  l'entrée partirait dans `world_info["journal"]` et le client ne saurait pas
  qu'elle est nouvelle). Elle arrive donc par `receive_journal_entry`, ce
  qui déclenche « Pendant ton absence… » une seule fois. Un joueur absent
  de `absent_keys` (venu après) ne la reçoit pas ;
- une seule fois par monde. Rien n'est retiré ensuite : les pierres restantes
  se rallument toujours (repères, fragments).

**Écouter la Pierre-Mère** (E en la visant) se fait côté client seul,
calculé depuis la liste reçue (§8.5). Le serveur n'en sait rien.

## 6. Règles du monde (*Balade* / *Voyage*)

| Réglage | *Balade* | *Voyage* | Remarque |
|---|---|---|---|
| `waystone:waystones` | vrai | vrai | lu à chaque ouverture **tant que `waystones.json` n'existe pas** (§4.2-5), plus ensuite. Sans interface (comme les `overrides` du jalon 8) : il sert à la décision 1.4-7 « non » et aux tests qui veulent un monde sans pierres (override écrit dans le `world.json` préparé par le test) |
| `waystone:offering_range` | [4, 6] | [5, 8] | quantité fixée **à la pose** et écrite dans `waystones.json` ; un monde d'avant le jalon 8 est en *Balade*, un monde du jalon 8 garde son préréglage |
| `waystone:waystone_travel` | — | — | **réservé**, aucun code au jalon 9 (pas de réglage sans effet) |

On stocke toujours le préréglage, pas les valeurs (`WorldRules`). Le jour et
la nuit ne changent aucune règle : l'aurore n'est qu'un affichage.

- **Accesseurs typés**, sur le modèle de `free_flight()` (`value()` rend
  l'override tel quel, sans contrôle) : `waystones_enabled()` (un override
  qui n'est pas un booléen compte comme le préréglage) et
  `offering_range()` (deux entiers `a ≤ b`, sinon le préréglage ; bornés à
  [4, 8]). Le serveur ne lit jamais `value()` directement pour ces réglages.
- `to_network()` envoie toutes les clés de *Balade* : les deux réglages
  partent chez le client (sans effet chez lui). Les tests l. 2992 et l. 7403
  qui comparent ce dictionnaire à l'identique sont mis à jour à l'étape 3.
- `summary()` (« vol libre permis ») et la notification « Règles du monde :
  Balade — vol libre permis. » ne changent pas (test l. 4866).

## 7. Carnet de route

### 7.1 Données
- `Journal.CATEGORIES` += `pierres`, `fragments`. Les versions d'avant les
  gardent déjà : pas de hausse de `JOURNAL_VERSION`.
- **Famille de clés** (`CarnetContent.entry_key`) : une clé `a.b` sans
  données propres prend les textes de `a`. Ainsi `waystone:stone.3_5` prend
  ceux de `waystone:stone`. `has_entry`, `name_of`, `text_of` passent par
  elle. La règle est générale (un pack en profitera) et testée. Elle corrige
  le filtre de `Journal.to_network` et de `JournalKeeper.note`.
- Les textes d'une pierre sont des **gabarits** (`{de_contree}`,
  `{offrande}`, `{amount}`, `{lieu_offrande}`), remplis par le client depuis
  la liste reçue.
- Entrées : `pierres/<clé>` = `{day, at}` (une entrée n'est jamais
  réécrite : pas de champ « vue allumée ») ;
  `fragments/<clé>` = `{day, stone}` ; épilogue (étape `waystone:mother_lit`)
  = `{day, regions, lit_count, on_foot, by_raft, participants, absent}`.
- **Fragment donné à une pierre** : le k-ième rallumage **du monde** reçoit
  `waystone:fragment.k`. Le fil se lit dans l'ordre quel que soit le chemin,
  et il reste cohérent en multi. Au-delà du 15e, c'est la **gravure** de la
  contrée de la pierre (`waystone:engraving.` + la clé de contrée sans son
  espace de noms : `waystone:marsh` → `waystone:engraving.marsh`). Deux
  pierres de la même contrée au-delà du 15e partagent la même gravure : elle
  n'est notée qu'une fois par joueur (`stone` = la première), et se relit à
  chacune.

### 7.2 Contenu (`content/waystone/carnet.json`, à relire)

| Clé | Nom | Texte |
|---|---|---|
| `pierres/waystone:stone` | Pierre de chemin {de_contree} | endormie : « Une pierre levée, froide, couverte de spirales. Elle attend {amount} × {offrande}, rapportés d'ailleurs — on en trouve {lieu_offrande}. » ; rallumée : « Rallumée par {lit_by}, le jour {lit_day}. Sa lueur se voit de loin, la nuit. » |
| `pierres/waystone:mother` | La Pierre-Mère | « Près de l'arrivée, la plus grande des pierres dort. Elle attend que chaque contrée lui parle. » |
| `savoir_faire/waystone:relight_stone` | Rallumer une pierre | « Une offrande venue d'ailleurs, et la pierre se souvient. » |
| `etapes/waystone:first_stone` | Première lueur | « Une pierre brûle de nouveau, et c'est toi qui l'as rallumée. » |
| `etapes/waystone:mother_lit` | La Pierre-Mère | « Cinq contrées ont parlé. La Pierre-Mère a répondu. » (+ épilogue §7.3) |
| `pistes/waystone:piste.waystones` | — | « Dans chaque contrée dort une pierre de chemin. La carte ({toggle_map}) montre où chercher. » |

**Fragments** (2 à 3 lignes, ton doux, rien d'obligatoire ; mélange des
conceptions *joueur* et *minimal*) :

| # | Texte |
|---|---|
| 01 | « Si tu lis ceci, la pierre t'a reconnu. Nous les avons levées pour ceux qui viendraient après nous. » |
| 02 | « Une pierre seule ne sert à rien. C'est le chemin entre deux pierres qui compte. » |
| 03 | « Nous sommes arrivés par la mer, nous aussi. La première nuit, nous avons dormi contre cette pierre. Elle était tiède. » |
| 04 | « Chaque pierre a faim d'ailleurs. Elle ne s'allume qu'avec ce qui vient de loin. » |
| 05 | « Ici, quelqu'un a gravé une barque, puis une seconde, plus petite. » |
| 06 | « Le soir, nous comptions les lueurs sur les crêtes. Tant qu'il y en avait une, personne n'était perdu. » |
| 07 | « On s'est disputés pour savoir laquelle était la plus belle. Personne n'a gagné. Elles brillaient toutes. » |
| 08 | « La Pierre-Mère écoute les autres. Quand toutes les contrées lui parlent, elle répond. » |
| 09 | « Un nom est gravé là, effacé par la pluie. Il commence comme le tien. » |
| 10 | « Si tu voyages à plusieurs, laisse les autres allumer aussi. Une lueur partagée dure plus longtemps. » |
| 11 | « Il n'y a pas de bon ordre. Il y a l'ordre dans lequel tu marches. » |
| 12 | « Nous n'avons jamais su le nom de l'île. Nous l'appelions « ici », et cela suffisait. » |
| 13 | « Quand la dernière s'est éteinte, nous sommes partis sans bruit. Nous savions que d'autres viendraient. » |
| 14 | « Tu es de ceux-là. Bienvenue, Passeur. » |
| 15 | « Tu as presque fini notre chemin. Le tien commence où tu veux. » |

**Gravures** (`waystone:engraving.<contrée>`) :

| Contrée | Gravure |
|---|---|
| Forêt | « Sous les arbres, la pierre garde la fraîcheur du matin. » |
| Plaine | « Le vent passe ici sans jamais s'arrêter. » |
| Marais | « L'eau dort, la mousse veille. » |
| Montagne | « Plus haut, toujours un peu plus haut. » |
| Plage | « La mer a apporté la pierre ; la pierre attend la mer. » |
| Îlots | « On ne vient ici qu'exprès. » |
| Cimes | « D'ici, on voit toutes les lueurs. » |

### 7.3 Épilogue (gabarit en données, valeurs calculées par le serveur)
> « Jour {day}. La Pierre-Mère s'est embrasée. Les pierres brûlent dans
> {regions}. Tu avais marché {on_foot} et navigué {by_raft}. {participants}
> L'île ne s'arrête pas là. »

`{participants}` est vide en solo ; à plusieurs : « Étaient du voyage : Léa,
Tom et Inès. ». Pour un absent, on ajoute : « Tu n'étais pas là ce soir-là ;
la lumière, elle, t'attendait. » Les nombres de pierres restent hors du texte :
l'épilogue parle en contrées.

### 7.4 Piste
`waystone:piste.waystones`, placée avant `waystone:piste.journal`, est faite
quand une **pierre de chemin** (pas la Mère, notée dès l'arrivée) est dans le
carnet. Nouvelle forme de condition, générale et testée : `{"cat": "pierres",
"prefix": "waystone:stone."}` (au moins une clé qui commence ainsi), ajoutée
à `condition_met` et `is_known_condition`. La forme `{ui}` (carte ouverte)
n'est pas ajoutée.

### 7.5 À l'écran (J)
- **5e onglet « Pierres »**, entre « Savoir-faire » et « Voyages »
  (`TAB_NAMES`, `TAB_CATEGORIES`) :
  - en tête **la Pierre-Mère** : « attend encore — Brûlent : forêt,
    marais. Dorment : plaine, montagne, plage. », en mots, sans compte ;
    embrasée : la page **Épilogue** et le bouton « Revoir l'aurore » ;
  - puis les pierres **que j'ai vues**, par contrée puis par jour (◆ rallumée,
    ◇ endormie avec son offrande et « on en trouve… », « trouvée d'abord
    par… ») ;
  - puis les fragments lus, dans l'ordre du fil.
- **Pages au crayon** : une ligne par contrée terrestre sans pierre vue
  (« Quelque part dans la plaine, une pierre dort. »). On n'affiche jamais le
  total de pierres du monde.
- **Ailleurs** :
  - page d'une contrée terrestre : « Pierre de chemin : endormie / rallumée »
    et le souvenir rapporté ;
  - onglet Voyages : « Jour 5 · Rallumé la pierre de chemin du marais. »
    (calculé).
- L'état « rallumée par » vient de la liste du monde, le reste du carnet
  personnel : aucune règle côté client.
- **Vétérans** (`pistes_done`, aucune pierre de chemin dans le carnet, monde
  avec pierres) : une carte de texte, une fois par session et calculée chez
  le client : « Des pierres de chemin dorment dans les contrées. La carte
  ({toggle_map}) montre où chercher. »
- **« Pendant ton absence »** : à la réception (`receive_journal_entry`,
  donc après `world_info`) de l'étape `waystone:mother_lit` avec `absent` :
  « Pendant ton absence, la Pierre-Mère s'est embrasée (jour 23). Ton carnet
  en parle. » Jamais calculé depuis `world_info["journal"]` (il resservirait
  à chaque entrée).

## 8. Affichage client (style mid-poly **et** style blocs)

Le style ne change aucune règle : collisions et visée restent les cubes
exacts, et tout se lit dans des réglages de `Blocks.DEFS`.

### 8.1 La pierre de près
- **Style blocs** (et Compatibility) : cubes texturés (`frame`, `mark`),
  grâce au `mark` désormais peint dans l'atlas classique (§2.2) ; sans cela
  endormie et allumée ne différeraient que par la couleur. Allumée :
  spirale pleine (`spiral_lit`) et dessus turquoise, `emissive`, lumière par
  `BlockLights` (rien à écrire), halo existant.
- **Mid-poly** : `SurfaceProps._plan_dressed_blocks` (à côté de
  `_plan_placed_leaves`) trouve dans `ChunkEdits` les blocs qui ont `dress`.
  Il ajoute :
  - un **menhir à facettes** qui enveloppe la colonne jusqu'au socle (au plus
    `WS.DRESS_OVERHANG` = 0,15 hors du cube), avec des pierres tombées et du
    lichen au pied ;
  - pour la Mère, des **éclats** autour de la colonne.

  Le tout est construit par code (`PropMeshes`), sans collision ni visée.
  L'habillage disparaît quand le bloc change (`ChunkEdits` relu), dans
  `props_radius`. Il passe à l'ancien style si `VisualSettings.midpoly()` est
  faux.
- **Animation d'allumage** (client seul, à `receive_waystone(…, "lit")`) : la
  spirale s'éclaire de bas en haut en 1,5 s (paramètre du shader de
  l'habillage), puis le rayon monte en 2 s. En style blocs : fondu de la
  lueur et du rayon. Sacrifiable.

### 8.2 Le rayon visible de loin (`client/waystone_beams.gd`, les deux styles)
- **Forme et source** : un prisme vertical ouvert par bloc à réglage `beam`
  de la liste reçue (pas besoin du chunk chargé), dans un seul
  `MultiMeshInstance3D`. Matériau `unshaded`, additif, dégradé vertical,
  **sans brouillard** (`disable_fog`), sans écriture de profondeur.
- **Clarté** : invisible en plein jour (`DayCycle.daylight ≥
  WS.BEAM_HIDE_DAYLIGHT`), fondu au crépuscule, franc la nuit. La Pierre-Mère
  embrasée (`always`) est dorée, plus large, visible aussi le jour (plus
  pâle) : on sait toujours où est l'arrivée.
- **Au-delà de la caméra** (`far = 600`) : le rayon est dessiné rapproché à
  `WS.BEAM_PROXY_DISTANCE` (500) dans la même direction, mis à l'échelle pour
  garder sa taille apparente (comme le soleil).
- **Qualité** : clé `beam_distance` dans `WS.QUALITY_PRESETS` et
  `QUALITY_KEYS` (basse 768, moyenne 1 280, haute 2 900 = l'île entière),
  ordonnée en coût et testée. Le rayon de la Mère ignore ce plafond.
- Coût : au plus 31 prismes, un appel de dessin, mesuré par
  `tools/mesh_cost.gd`.

### 8.3 Code froid / chaud, jamais par la couleur seule

| Chose | Dans le monde | Sur la carte | Dans le carnet |
|---|---|---|---|
| Pierre endormie | menhir de 2 blocs, spirale éteinte | losange **vide** | « dort » + offrande |
| Pierre rallumée | spirale turquoise, rayon de nuit | losange **plein** avec un trait vertical | « brûle » + fragment |
| Zone floue | — | cercle **tramé** (pointillé), sans nom | — |
| Pierre-Mère endormie | socle 3 × 3 et colonne de 4 | étoile à 8 branches **vide** | « attend » + contrées |
| Pierre-Mère embrasée | cœur or blanc, éclats, rayon doré jour et nuit | étoile **pleine** | épilogue |
| Lumières des Passeurs (inchangées) | ambre, orange | — | — |

### 8.4 La carte (M)
- **Ce qui s'affiche** (calque de `client/map_view.gd`, construit depuis la
  liste reçue) :
  - pierre **révélée** non trouvée : zone floue, centre `zone` reçu,
    rayon 64 ;
  - **trouvée** (par quelqu'un) : losange ;
  - **rallumée** : losange plein ;
  - **Pierre-Mère** : toujours dessinée.

  La carte reste entière (décision 1.4-10). Au survol : « Pierre de chemin du
  Marais — rallumée par Tom, jour 5 » ou « — attend 6 × Argile ».
- **Quelles zones floues** (question 1) : au départ, la pierre la plus proche
  du départ dans chacune des **5 contrées terrestres** (plage de côte). Puis
  **une voisine par rallumage**. Cet ensemble est celui du monde, partagé par
  tous.
- **Légende** : « ◇ pierre de chemin · ◆ rallumée · ☆ Pierre-Mère · zone
  tramée : une pierre dort par là ». Les symboles sont dessinés, pas des
  caractères Unicode.
- **Pas de secret promis** : la liste complète (positions comprises) est
  envoyée, puisque `world_info["edits"]` contient déjà les blocs. La carte
  n'affiche simplement pas ce qu'on n'a pas trouvé ni révélé. C'est un jeu
  coopératif et doux, pas une course.

### 8.5 HUD
- **Aide du bas** (`Hud.hint_text`, touches par `KeyLabels`). Le socle
  renvoie à la pierre qu'il porte.

| Visé | Aide |
|---|---|
| Pierre endormie, assez de blocs | « {interact} : offrir 6 × Argile (tu en as 9) » |
| Pierre endormie, pas assez | « Cette pierre attend 6 × Argile (tu en as 2) — on en trouve dans les plaines. » |
| Pierre rallumée | « {interact} : relire la pierre » |
| Pierre-Mère | « {interact} : écouter la Pierre-Mère » |

- `hint_text()` suit **le même ordre** que `interact()` : aujourd'hui le
  radeau proche passe avant tout ce qui n'est pas un totem ; la pierre visée
  s'insère entre le totem et le radeau (une pierre de plage près d'un radeau
  amarré montre l'aide de la pierre quand on la vise).
- **`Player.interact()` (E)** : barre, sinon totem visé, sinon **colonne de
  pierre visée** (`Waystones.stone_at_column`), sinon radeau :
  - pierre endormie → `request_offer` ;
  - pierre rallumée → **relire** : carte du fragment, client seul ;
  - Pierre-Mère → **écouter** : client seul. Avant toute pierre : « Une
    pierre froide, couverte de spirales. Elle attend que chaque contrée lui
    parle. » Ensuite : « Brûlent déjà : forêt, plage. Dorment encore :
    plaine, marais, montagne. » En mots, jamais de compteur.
- **Cartes de texte** (même composant que la carte de l'aube, durées
  `WS.FRAGMENT_CARD_*`) pour le fragment (≈ 7 s, effacée au premier pas,
  relisible), l'écoute, l'embrasement (« **La Pierre-Mère s'embrase.** /
  Cette nuit, le ciel s'en souviendra. », chez tous les présents) et les
  annonces du §7.5.

### 8.6 Aurore (`client/aurora.gd`)
- **Quand** : voiles ondulants vert-turquoise et or, très hauts au nord, la
  nuit de l'embrasement s'il a lieu de nuit, sinon la suivante. Fonction pure
  `Aurora.visible(t, lit_time)` sur l'horloge locale de `SkyController`,
  recalée par `receive_time`.
- **Rendu** : matériau additif animé, sans brouillard, valable en
  Compatibility.
- **Revoir l'aurore** (carnet) : 30 s chez soi, ciel assombri, quelle que
  soit l'heure. Aucune règle : l'heure et le ciel des autres ne changent pas.
- **Carte de l'aube suivante** : « Jour 24 — La Pierre-Mère brûle. »

## 9. Souvenirs par contrée (étape 8, après le commit du chantier sur l'avatar)

| Contrée | Clé | Souvenir | Où il se porte |
|---|---|---|---|
| Forêt | `waystone:souvenir.acorn` | Gland de bois | à la sangle du sac |
| Plaine | `waystone:souvenir.straw_hat` | Chapeau de paille | sur la tête (remplace la coupe à l'écran) |
| Marais | `waystone:souvenir.glowmoss_sprig` | Brin de mousse luisante | épinglé à l'écharpe, émissif, sans lumière |
| Montagne | `waystone:souvenir.grey_feather` | Plume de crête | dans les cheveux ou le chapeau |
| Plage | `waystone:souvenir.shell_necklace` | Collier de coquillages | au cou |

- **Gagné chez le client** à la réception d'une contrée terrestre
  (`receive_journal_entry("contrees", key)`). Pour les vétérans, à l'arrivée,
  d'après `world_info["journal"]`, en un seul message. Le client fait alors
  `Session.add_souvenir` et affiche « Souvenir : collier de coquillages (Mon
  Passeur). ».
- **Profil** : section `[souvenirs]`, une clé par souvenir (jour du monde pour
  l'ordre) ; les clés inconnues restent, on n'efface jamais la section.
- **Porté** : un seul, nouvelle clé d'apparence `souvenir` (`WS.AVATAR_KEYS`,
  défaut `waystone:none`, jamais tiré du pseudo), choisi dans « Mon Passeur »
  parmi ceux du profil (pastilles grisées « pas encore rapporté »).
- **Vérifié** par `Appearance.sanitize` : choix connu seulement. Un tricheur
  peut s'en donner un, sans effet en jeu (décision 2.4-7).
- **Visible des autres à la prochaine entrée** dans un monde. Pas de
  `request_set_appearance` au jalon 9.
- **Maillage** : pièce rigide de `passeur_mesh.gd`, ≤
  `WS.SOUVENIR_TRIANGLES_MAX` (60) près, cachée au loin. Le budget total reste
  ≤ `AVATAR_TRIANGLES_MAX` et `AVATAR_FAR_TRIANGLES_MAX` (tests existants).

## 10. Réseau : récapitulatif

| Message | Sens | Étape | Protocole |
|---|---|---|---|
| aucun (blocs 22 à 26 définis, jamais posés) | — | 1 | 16 |
| ids 22 à 26 dans les modifications ; `world_info["waystones"] = {"stones": [entrée…], "mother": {…}}` | serveur → client | 3 | **17** |
| `request_offer(pos: Vector3i, player_pos: Vector3)` ; `receive_waystone(entry: Dictionary, event: String)` (`"found"`, `"revealed"`, `"lit"`) ; catégories `pierres` et `fragments` dans le carnet | les deux | 4 | **18** |
| `receive_mother(state: Dictionary, event: String)` (`"lit"`) ; `mother` complet dans `world_info` | serveur → client | 7 | **19** |
| clé `souvenir` dans l'apparence (dictionnaire de `request_join`, `world_info["appearance"]`, entrées de joueurs) | les deux | 8 | **20** |

Une entrée de la liste contient : `key`, `pos` (socle, `Vector3i`), `top`,
`region`, `biome` (clés), `offering` (id ; `Blocks.UNKNOWN` si l'offrande est
inconnue), `amount`, `zone` (centre de la zone floue), `revealed`, `found`,
`found_by`, `found_day`, `lit`, `lit_by`, `lit_day`, `fragment`. Les pierres
`skipped` et celles d'un espace de noms inconnu ne sont pas envoyées (le
serveur protège quand même leur zone, §4.2-7). Le client garde la liste dans
`Player.waystones` (comme `Player.bases`). Pose reportée, état illisible ou
règle fausse : `{"stones": [], "mother": null}` (le client n'affiche alors
ni onglet rempli, ni annonce aux vétérans, ni piste). `mother` envoyé :
`pos` (ou null), `lit`, `lit_day`, `lit_time`, `participants` ; jamais
`absent_keys` (clés de fichiers des joueurs, inutiles au client).

Les diffusions (`receive_waystone`, `receive_mother`) partent vers
`server.players`, comme `_set_block` : un joueur qui entre reçoit
`world_info` d'abord (même image, RPC fiables et ordonnés), puis les
événements suivants. Aucun événement n'est perdu ni reçu en double.

`request_hello`, `receive_hello` et `request_join` gardent leur signature. Si
la valeur courante a bougé entre-temps, on repart de la valeur courante + 1.
Tests de version en « au moins ».

## 11. Constantes `WS` (commentaires en français)

| Usage | Constantes |
|---|---|
| Emplacements | `WAYSTONE_SALT`, `WAYSTONE_CELL`, `WAYSTONE_SEARCH_STEP`, `WAYSTONE_CELL_MARGIN`, `WAYSTONE_SITES_KEPT`, `WAYSTONE_MIN_ABOVE_SEA`, `WAYSTONE_MAX_SLOPE`, `WAYSTONE_MAX_SLOPE_MOUNTAIN`, `WAYSTONE_SLOPE_PROBE`, `WAYSTONE_SPAWN_CLEARANCE`, `WAYSTONE_TARGET`, `WAYSTONE_MIN_PER_BIOME`, `WAYSTONE_NEAR_MIN`, `WAYSTONE_RESCUE_STEP` |
| Pierre-Mère | `MOTHER_RING_MIN`, `MOTHER_RING_MAX`, `MOTHER_FALLBACK_MAX`, `MOTHER_SHAPE`, `MOTHER_GUARD_HALF` |
| Pose et sauvegarde | `WAYSTONE_GUARD_HALF`, `WAYSTONE_GUARD_ABOVE`, `WAYSTONE_CLEAR_RADIUS`, `WAYSTONE_PLAYER_CLEARANCE`, `WAYSTONE_LAYOUT_VERSION`, `WAYSTONES_FILE_VERSION` |
| Offrande | `WAYSTONE_OFFERING_FLOOR`, `OFFERING_RARITY`, `RULE_WAYSTONES`, `RULE_OFFERING_RANGE` (et leurs valeurs dans `RULES_PRESETS`), `RULE_WAYSTONE_TRAVEL` (réservé) |
| Carnet et carte | `WAYSTONE_FOUND_DISTANCE`, `WAYSTONE_WITNESS_DISTANCE`, `WAYSTONE_HINT_RADIUS`, `WAYSTONE_HINT_OFFSET`, `WAYSTONE_INITIAL_ZONES`, `FRAGMENT_COUNT`, `FRAGMENT_CARD_FADE_IN`, `_HOLD`, `_FADE_OUT` |
| Couleurs | `WAYSTONE_LIGHT_COLOR`, `MOTHER_LIGHT_COLOR` |
| Rayons | `BEAM_WIDTH`, `BEAM_HEIGHT`, `BEAM_PROXY_DISTANCE`, `BEAM_HIDE_DAYLIGHT` ; `beam_distance` dans `QUALITY_KEYS` et `QUALITY_PRESETS` |
| Habillage et aurore | `DRESS_OVERHANG`, `AURORA_HEIGHT`, `AURORA_REPLAY_SECONDS` |
| Souvenirs | `SOUVENIRS` (contrée → clé), `SOUVENIR_TRIANGLES_MAX`, `AVATAR_KEYS` + `"souvenir"` |

## 12. Performances

| Poste | Coût | Parade |
|---|---|---|
| Choix des emplacements | 0,26 à 0,48 s **mesurés sans le volume protégé ni le repli** (à remesurer à l'étape 2), une fois par monde | contrôles du moins cher au plus cher ; jamais rejoué (sauvegardé) ; `WorkerThreadPool` si > 1 s sur le Mac |
| Tests (50 seeds) | 50 × le coût ci-dessus, soit 15 à 50 s ajoutées à `run_tests.sh` | seeds calculées en parallèle (`WorkerThreadPool`, une tâche par seed : `WorldShape` est sûr en lecture) ; au-delà de 10 s, 12 seeds dans `run_tests.gd` et les 50 dans un outil `tools/waystone_sites_check.gd` lancé avant de valider l'étape 2 et l'étape 3 |
| Parties de test | 9 `_start_game` dans `run_tests.gd` et l'hôte du test réseau : la pose ne se calcule qu'à l'ouverture d'un monde sans `waystones.json`, donc au plus 9 + 1 fois | quelques secondes ; l'hôte du test réseau ouvre son port ENet avant `start()` et efface son monde à chaque lancement : la connexion du client (2 s après) attend la fin du calcul, dans la limite de `WS.CONNECT_TIMEOUT` ; à vérifier dès l'étape 3 |
| Contrôles d'un monde existant | ≤ 31 × `has_edits_near` (rayon 4) + positions des joueurs | un verrou par appel, seuls les chunks touchés |
| Démarrage normal | JSON de ~6 Ko + ~70 lectures de blocs (réconciliation) | négligeable |
| Pierre trouvée | ~31 distances par joueur et par seconde | négligeable |
| Réseau | ~80 blocs de plus dans `edits` (4 octets), liste ~3 Ko à l'arrivée, un message par événement | négligeable |
| Lumières | une source par pierre allumée, parmi les 12 plus proches | inchangé |
| Rayons, habillage | ≤ 31 instances (1 appel de dessin) ; menhirs de 80 à 120 triangles, Mère ~200, `visibility_range` | `tools/mesh_cost.gd` |
| Souvenirs | ≤ 60 triangles près, 0 au loin | budgets de l'avatar (tests existants) |

## 13. Tests (`tests/run_tests.gd`, un par règle) et test réseau

Avant chaque commit : `tools/run_tests.sh` (0 échec, aucune ligne `ERROR:`)
et `tools/run_net_test.sh` (code 0).

- **Étape 1** :
  - `COUNT == 27`, clés uniques, `text_key`/`id_of` aller-retour, ids <
    `BASE_BLOCK_IDS` ; atlas (tuiles distinctes) ; aucun dans `PLACEABLE` ;
  - `light_sources()` à 5, aucune dans le relief généré ;
  - `is_breakable` faux pour 22 à 26 et `UNKNOWN`, vrai pour tout autre
    bloc solide ;
  - serveur : casser un bloc 23 posé à la main est refusé et expliqué
    (« ne se casse pas (Pierre de chemin) », message tiré du nom),
    l'inventaire ne change pas ; bloc inconnu : message inchangé ;
  - client : `try_break` ne prédit pas un bloc incassable ;
  - atlas du style *blocs* : le réglage `mark` y est peint (spirale,
    spirale pleine, « ? ») ; endormie et allumée diffèrent aussi en
    niveaux de gris ;
  - la table `blocks` d'un monde reçoit les 5 clés ;
  - **tests existants mis à jour** : l. 759 (`COUNT`), l. 785 (posables :
    22 à 26 exclus), l. 3042 (`light_sources`), l. 3282 (`framed` : 7),
    l. 3625 (`UNKNOWN == 21` au lieu de `COUNT - 1`).
- **Étape 2** :
  - `plan` et `mother_site` **purs** (deux appels, deux `WorldShape` et deux
    threads : même résultat ; valeurs figées pour `TEST_SEED`) ;
  - **sur 50 seeds** (dont `TEST_SEED`, 1, -999) :
    - entre 25 et 32 pierres ; au moins 4 par biome terrestre ; au moins 2
      par biome à moins de 900 blocs (plages de côte) ;
    - aucune dans l'eau, sur un tronc, au bord du monde ; une par carré au
      plus (hors secours) ; volume protégé sans bloc généré ; pente
      respectée ;
    - offrande d'un autre biome, quantité dans [4, 8] (*Balade* et
      *Voyage*), chaque ressource demandée au moins 3 fois ;
  - Mère : dans [9, 12] ou [9, 14] en secours, hors de la colonne
    d'arrivée ; bornes `MOTHER_FALLBACK_MAX + MOTHER_GUARD_HALF ≤
    BASE_SPAWN_CLEARANCE` et `MOTHER_RING_MIN − MOTHER_GUARD_HALF >
    max(|UNKNOWN_OFFSET.x|, |UNKNOWN_OFFSET.z|)` ;
  - `hint_center` : contient la pierre, jamais centré, stable ;
  - secours exercé en retirant un biome à la main ;
  - banc < 1 s (signalé, pas bloquant, comme `GEN_BENCH_*`), mesuré avec
    l'algorithme complet (volume protégé et repli compris) ;
  - les 50 seeds en parallèle (`WorkerThreadPool`) ; durée ajoutée à
    `run_tests.sh` affichée ; au-delà de 10 s, 12 seeds ici et les 50 dans
    `tools/waystone_sites_check.gd` (§12) ;
  - `offering_range()` et `waystones_enabled()` : override mal typé → valeur
    du préréglage, plage bornée à [4, 8].
- **Étape 3** :
  - **Monde neuf** : pierres, socles, Mère posés et `waystones.json` écrit ;
    **rechargement = aucune pose de plus** (modifications identiques).
  - **Monde existant simulé** (base, maison et joueur sauvegardé sur des
    candidats) :
    - pierres déviées dans leur carré ou `skipped`, jamais dans une zone de
      base ni à moins de 4 d'une modification ni sur un joueur ; aucune
      modification écrasée ;
    - Mère sans place → dénouement sans bloc prévu (`mother.pos` nul) ;
    - chunk verrouillé : candidat sauté ;
    - radeau sauvegardé sur un candidat : candidat sauté ;
    - monde du jalon 8 en *Voyage* : quantités dans [5, 8].
  - **Fichier et blocs** :
    - `bases.json` illisible : pose reportée, rien d'écrit ;
    - `waystones.json` illisible : rien posé ni réécrit, `.corrompu`
      présent ;
    - fichier supprimé, blocs présents : état reconstruit, aucun doublon,
      `next_fragment` repris après les adoptées allumées ;
    - seul un `waystones.json.tmp` illisible : traité comme absent, aucun
      doublon (adoption) ;
    - réconciliation : socle ou haut retiré des modifications → reposé ;
      case occupée par un autre bloc posé → **rien d'écrasé**, avertissement ;
      ordre « fichier puis chunks » respecté ;
    - `discoveries` a une pierre que `waystones.json` ne dit pas trouvée →
      `found` après le démarrage ;
    - override `waystone:waystones` faux puis retiré : aucune pierre, rien
      d'écrit, puis pose à l'ouverture suivante.
  - **Protection** :
    - zone protégée : casser et poser refusés et expliqués, à 2 blocs
      permis, sol sous le socle refusé ;
    - totem refusé si sa zone touche une zone protégée, permis juste
      au-delà ; un totem près du départ garde « trop près du point de départ
      du monde » (ordre des refus, test existant l. 6687) ;
    - zone d'une pierre d'un espace de noms inconnu : protégée aussi ;
    - joueur sauvegardé dans une pierre → remonté.
  - **Tests existants à adapter** : l. 2992 et l. 7403 (`to_network` des
    règles, comparé à l'identique) ; l. 6690 (totem à départ + 33 et
    au-delà : la recherche saute les cases que `creation_refusal` refuse,
    comme l. 7180) ; tout test qui pose ou casse près du départ est relu
    contre la garde de la Mère (9 à 16 blocs).
  - **Données** : champs et pierres inconnus gardés à l'octet près
    (aller-retour) ; override `waystone:waystones` faux → aucune pierre ;
    5 zones révélées au départ, une par contrée terrestre ; tests de comptes
    de modifications revérifiés.
  - **Réseau** : le client reçoit la liste (Mère comprise) ; son essai de
    casser la Mère est refusé avec le message. **`tests/net_peer.gd` à
    adapter** : `_found_host_base` (départ + 64 et au-delà) et le totem du
    client (départ − 33 et au-delà) avancent à la case suivante quand le
    totem serait refusé à cause d'une pierre, au lieu d'échouer (l'hôte
    demande `creation_refusal` ; le client évite les zones de
    `Player.waystones`). Le journal du test affiche où sont tombés les deux
    totems.
- **Étape 4** :
  - **Trouver** : pierre trouvée à 20, pas à 21, une seule fois, pas plus
    d'une fois par seconde ; « trouvée d'abord par » au premier ; `found`
    diffusé.
  - **Refus de l'offrande** (trop loin, pas assez, déjà allumée, illisible,
    offrande inconnue, chunk verrouillé), **sans rien retirer**, message sans
    « Refusé : ». Deux offrandes simultanées : une seule acceptée, l'autre
    garde ses blocs et, à ≤ 32, reçoit le fragment comme témoin. Aucune
    prédiction côté client (inventaire inchangé jusqu'à `receive_inventory`).
  - **Offrande acceptée** :
    - inventaire retiré exactement, bloc allumé diffusé ;
    - `lit_by`/`lit_day` sauvés tout de suite (relus après un « arrêt
      brutal » simulé) ; source de lumière indexée (`find_lights_near`) ;
    - fragment k au k-ième rallumage du monde, quel que soit le joueur ;
      gravure de la contrée après le 15e ;
    - voisine révélée et diffusée ;
    - carnet du donneur et des témoins à 32, pas des autres ; l'absent qui
      s'approche lit le fragment, **y compris s'il avait déjà trouvé la
      pierre endormie** ; émote en boucle arrêtée ;
    - fichier du donneur écrit tout de suite (relu après un « arrêt
      brutal » simulé : offrande partie).
  - **Carnet** : famille de clés (`has_entry`, `to_network`,
    `receive_journal_entry` passent pour `waystone:stone.3_5`) ; `carnet.json`
    couvre 15 fragments, 7 gravures, gabarits, toutes les clés en
    `waystone:`.
  - **Réseau** : le client vole jusqu'à la pierre la plus proche (comme
    `_fly_to`, 24 blocs/s, sans limite de temps : distance et durée
    affichées dans le journal du test) avec l'offrande donnée par l'hôte, la
    rallume ; l'hôte reçoit `receive_waystone(…, "lit")` avec le pseudo du
    client.
- **Étape 5** :
  - panneau construit sans erreur (carnet vide, plein, clés de pierres
    d'un autre monde) ;
  - aucun total ni pourcentage (test existant étendu) ; pages au crayon ;
    écouter la Mère : texte en mots, cinq contrées nommées ;
  - condition `prefix` : piste faite par une pierre, **pas** par la Mère ;
    piste placée avant `journal` ;
  - annonce aux vétérans une seule fois par session, jamais s'ils ont déjà
    une pierre ;
  - carte construite avec 0, 1 et 31 pierres : seules les révélées ont une
    zone ;
  - journal daté contient le rallumage.
- **Étape 6** :
  - `beam_distance` présent et ordonné dans `QUALITY_PRESETS` ;
  - rayon rapproché (direction gardée, taille apparente égale) ; caché de
    jour, visible de nuit, Mère visible de jour ;
  - habillage : colonne posée → un menhir, colonne retirée → plus rien ;
    triangles bornés ; rien en style blocs ni en Compatibility
    (`push_warning`, pas d'erreur).
- **Étape 7** :
  - 4 biomes allumés → rien ; deux pierres d'un même biome → rien ; îlot =
    plage, cime = montagne ;
  - 5e biome → Mère embrasée **une fois**, même en rallumant d'autres
    pierres ; `participants` distincts et dans l'ordre ;
  - absent : épilogue « absent » à l'entrée, reçu par
    `receive_journal_entry` **après** `world_info`, jamais deux fois ;
    rechargement sans second épilogue ; **nouveau venu** (pas dans
    `absent_keys`) : ni épilogue ni « Pendant ton absence » ; Mère sans bloc
    → dénouement quand même ;
  - `Aurora.visible` : nuit en cours, nuit suivante, pas la nuit d'avant ;
    offrande toujours possible après.
  - **Réseau** : l'hôte rallume quatre contrées par la fonction interne de
    rallumage (celle de `handle_offer`, sans inventaire), le client rallume
    la cinquième ; l'hôte reçoit `receive_mother`.
- **Étape 8** :
  - `sanitize` (souvenir inconnu → `waystone:none`, jamais tiré du pseudo) ;
  - profil aller-retour, clé inconnue de `[souvenirs]` gardée ;
  - gain à la contrée, une fois ; vétéran complété à l'arrivée ;
  - triangles sous les budgets avec chaque souvenir ;
  - **Réseau** : l'hôte voit le souvenir du profil `test_client`.
  - tests existants sur `AVATAR_KEYS` (l. 1086, 1140, 1359, 1372, 1482,
    5319 : tailles et ordre des clés) relus avec la clé `souvenir`.

## 14. Captures

Dans `/tmp/claude-0/s/543511914412/scratchpad/j9/<étape>/`, seed 123,
nouvelle liste `WAYSTONE_SHOTS` (`--only` compatible), comparées aux captures
du jalon 8.
- Les captures `9…` existent en `--style=midpoly` et `--style=blocs`.
- À partir de l'étape 3, `1_sol_vue_joueur`, `1g_carte` et `7g_*` **peuvent
  montrer la Pierre-Mère** : à signaler à chaque comparaison, pas à masquer ;
  les nouvelles deviennent la référence.
- **`tools/screenshot.gd` à adapter à l'étape 3** : sa base (totem à départ
  + 33 et au-delà, résultat non vérifié) saute les cases que
  `creation_refusal` refuse et signale un totem refusé ; ses écritures
  directes (`server._set_block`, `apply_block_change` : mur de falaise, île
  de sable, blocs inconnus, mur de motifs) évitent les zones protégées
  (`WaystoneKeeper.guard_contains`), sinon une capture pourrait écraser une
  pierre.
- **Compatibility** : à l'étape 6 et à l'étape 7, une passe
  `godot --rendering-method gl_compatibility --path . -s tools/screenshot.gd
  -- --seed=123 --out=…/j9/<étape>/compat --only=9g_pierre_rallumee_nuit,9m_rayon_au_loin,9t_aurore`
  (aucune ligne `ERROR:`, ancien style et `push_warning` attendus).
- À l'étape 1, `1o_blocs_inconnus --style=blocs` **change** (le « ? » est
  maintenant peint dans l'atlas classique, §2.2) : à signaler, nouvelle
  référence ; en mid-poly elle reste identique.

| Étape | Captures |
|---|---|
| 1 | `9a_blocs_pierres` (les 5 blocs en rang, comme `1o_blocs_inconnus`), `9b_blocs_pierres_style_blocs` ; contrôle `1o_blocs_inconnus` identique en mid-poly, changé (« ? » peint) en style *blocs* |
| 2 | aucune (rien n'est posé) |
| 3 | `9c_arrivee_pierre_mere`, `9d_pierre_endormie` ; **série** `9s_site_<contrée>` (pierre la plus proche de chaque contrée terrestre, vue à 10 blocs) sur 6 seeds : `for s in 123 1 -999 42 7 2026; do godot --path . -s tools/screenshot.gd -- --seed=$s --out=…/j9/3/$s --only=9s_site_forest,9s_site_plains,9s_site_marsh,9s_site_mountains,9s_site_beach; done`. **À regarder avant de valider** (falaise, bord de l'eau, arbre) |
| 4 | `9e_aide_offrande` (« tu en as 2 »), `9f_fragment_carte`, `9g_pierre_rallumee_nuit`, `9h_ecouter_mere` |
| 5 | `9i_carnet_pierres`, `9j_carnet_pierres_vide`, `9k_carte_pierres` (zones, losanges, étoile, légende), `9l_piste_pierres` |
| 6 | `9m_rayon_au_loin` (nuit, à 400 blocs), `9n_rayons_ile` (nuit, en hauteur, qualité haute), `9o_rayons_qualite_basse`, `9p_menhir` (jour, de près), `9q_allumage` (milieu de l'animation) |
| 7 | `9r_embrasement` (carte de texte et rayon doré), `9t_aurore`, `9u_epilogue`, `9v_pierre_mere_embrasee_jour` |
| 8 | `9w_souvenirs` (cinq Passeurs, un souvenir chacun), `9x_mon_passeur_souvenir` |

## 15. Étapes (un commit chacune, messages en français)

Chaque étape laisse le jeu jouable.

| # | Commit | Fichiers principaux | Protocole | Durée |
|---|---|---|---|---|
| 1 | « Jalon 9 : blocs des pierres de chemin, réglage incassable » | `core/blocks.gd`, `world/block_library.gd`, `client/block_interaction.gd`, `server/game_server.gd`, tests | 16 | 1 j |
| 2 | « Jalon 9 : emplacements des pierres de chemin, tirés de la seed » | `world/waystone_sites.gd`, `core/constants.gd`, tests | 16 | 1,5 j |
| 3 | « Jalon 9 : le serveur pose les pierres et la Pierre-Mère, dans les nouveaux et les anciens mondes » | `core/waystones.gd`, `server/waystone_keeper.gd`, `server/world_save.gd` (`load/store_waystones`), `world/chunk_edits.gd` (`has_edits_near`, `find_blocks_of`), `server/base_manager.gd`, `server/game_server.gd` (`start`, refus, `world_info`, joueur coincé), `core/world_rules.gd`, `scenes/game.gd`, `client/player.gd`, `tests/net_peer.gd`, `tools/screenshot.gd` | **17** | 2,5 j |
| 4 | « Jalon 9 : rallumer une pierre, fragments et carnet » | `server/game_server.gd` (`request_offer`), `server/waystone_keeper.gd`, `server/journal_keeper.gd`, `core/journal.gd`, `core/carnet_content.gd` (familles), `content/waystone/carnet.json`, `client/player.gd` (`interact`), `client/hud.gd` (aide, cartes de texte, écoute) | **18** | 2,5 j |
| 5 | « Jalon 9 : l'onglet Pierres du carnet, la carte et la piste » | `client/journal_panel.gd`, `client/map_view.gd`, `core/journal.gd` (condition `prefix`), `client/hud.gd` (annonces) | 18 | 1,5 j |
| 6 | « Jalon 9 : rayons, habillage et allumage » | `client/waystone_beams.gd`, `client/midpoly/surface_props.gd`, `prop_meshes.gd`, `client/visual_settings.gd`, `WS.QUALITY_PRESETS`, `tools/mesh_cost.gd` | 18 | 2 j |
| 7 | « Jalon 9 : la Pierre-Mère s'embrase, l'aurore et l'épilogue » | `server/waystone_keeper.gd` (`player_entered`, `absent_keys`), `server/game_server.gd` (`_add_player` : appel après `world_info`), `server/journal_keeper.gd`, `scenes/game.gd` (`receive_mother`), `client/aurora.gd`, `client/sky_controller.gd`, `client/journal_panel.gd` | **19** | 1,5 j |
| 8 | « Jalon 9 : souvenirs par contrée ; documentation » (après le commit du chantier sur l'avatar) | `core/session.gd`, `core/appearance.gd`, `core/constants.gd`, `client/avatar/passeur_mesh.gd`, `client/appearance_panel.gd`, `CLAUDE.md`, `docs/cadrage.md` §8, README | **20** | 1,5 j + ½ j |

Durée : étapes 1 à 7 = **12,5 jours** (les 2,5 semaines du cadrage) ;
avec les souvenirs et la documentation, **14,5 jours**. D'où l'ordre de
sacrifice. Si les souvenirs partent au jalon 10, la documentation rejoint
l'étape 7.

### Critères d'acceptation
1. **Monde neuf** : 25 à 32 pierres, dont au moins 2 par contrée terrestre à
   moins de 900 blocs, et une Pierre-Mère visible à l'arrivée. Sur six seeds,
   la série `9s_site_*` ne montre aucune pierre sur une falaise, dans l'eau ou
   dans un arbre.
2. **Monde du jalon 8** : il s'ouvre sans perte et reçoit ses pierres. Aucune
   n'est dans une base, une maison ou sur un joueur. Rouvert, rien ne bouge.
   Relief, empreinte et `WORLDGEN_VERSION` sont inchangés.
3. **Protection** : personne ne peut casser, enterrer, emmurer ni englober
   une pierre ; chaque refus dit pourquoi.
4. **En solo** :
   - minute 0 : la Mère s'écoute ;
   - une pierre se trouve, se lit et se rallume en moins d'une heure depuis
     l'arrivée, sans documentation ;
   - l'offrande se fait d'un coup ou pas du tout ;
   - la nuit, le rayon se voit depuis la base, et une zone voisine apparaît.
5. **À deux** : le rallumage de l'un apparaît chez l'autre (message, carte,
   rayon) ; l'absent lit le fragment à la pierre.
6. **Dénouement** : la cinquième contrée embrase la Mère une seule fois,
   chez tous. L'aurore passe la nuit dite. L'épilogue se relit et l'aurore se
   revoit depuis le carnet, aussi par un absent (« Pendant ton absence… »). La
   partie continue.
7. **Affichage** :
   - aucun pourcentage ni total de pierres à l'écran ; les touches suivent
     le clavier ; le code froid / chaud se lit aussi sans les couleurs ;
   - style *blocs*, mid-poly, trois qualités et Compatibility sans erreur ;
   - `tools/mesh_cost.gd` sans hausse sensible.
8. **Souvenirs** : ils se gagnent en voyageant, restent d'un monde à l'autre
   et se voient chez les autres à la prochaine entrée ; un profil trafiqué
   est ramené aux choix connus.
9. **Documentation** : README, `CLAUDE.md` et `docs/cadrage.md` à jour.

### Si le jalon déborde (ordre de sacrifice)
1. L'animation d'allumage (la lueur et le rayon suffisent).
2. « Revoir l'aurore » depuis le carnet (l'épilogue reste relisible) et la
   carte de l'aube « La Pierre-Mère brûle ».
3. Les fragments réduits à 8, plus les gravures (le mécanisme ne change pas).
4. L'habillage mid-poly réduit au menhir seul (sans pierres tombées ni
   éclats).
5. Les souvenirs (étape 8) passent au jalon 10, avec le corps du Passeur (la
   section `[souvenirs]` reste réservée).

On ne sacrifie jamais les étapes 1 à 5, le rayon, la Pierre-Mère ni
l'épilogue : ce sont les données, la compatibilité et le but lui-même.

## 16. Risques

| Risque | Parade |
|---|---|
| Biome rare (montagne, plage) sans pierre → dénouement impossible | choix équilibré, garantie de proximité, pente 2 en montagne, secours ; test sur 50 seeds |
| Pierres mal placées (falaise, bord d'eau, arbre) | pente sur sonde, volume protégé sans bloc généré, hauteur au-dessus de la mer ; série `9s_site_*` sur 6 seeds avant de valider l'étape 3 |
| Pierres en double (fichier perdu ou illisible) | illisible : rien posé ; absent avec blocs présents : reconstruction (adoption) |
| Fichier et chunks en désaccord après un arrêt brutal | fichier écrit avant les chunks, réconciliation au démarrage |
| Pierre dans une base inconnue (`bases.json` illisible) | pose reportée |
| Pierre sur une maison ou un joueur | `has_edits_near` (rayon 4), positions sauvegardées, joueur coincé remonté |
| Mère ou sa zone qui touche une zone de base, ou les cibles du test réseau | anneau 9 à 12 (14 en secours), garde 2, bornes testées ; Mère sans bloc en dernier recours |
| Corvée (mousse, charbon) | 4 à 6 en *Balade*, −1 pour les ressources rares (jamais sous 4) ; partie d'essai en solo avant de valider l'étape 4 |
| Rayon coupé (`far = 600`) ou noyé dans le brouillard | rayon rapproché à 500, `disable_fog`, capture `9m` |
| Fil narratif trop présent | cartes courtes effacées au premier pas, relecture libre, pas de compteur |
| Un seul joueur allume tout en multi | fragment lu à la pierre par chacun, témoins, participants à l'épilogue, souvenirs personnels |
| Tests existants (comptes de modifications, constructions près du départ) | comptes avant / après (risque faible) ; override `waystone:waystones` faux pour un monde vide ; tous les tests passés dès l'étape 3 ; liste précise des tests figés en §2 « vérifié » et §13 |
| Totem des tests (l. 6690, test réseau, captures) refusé selon la seed à cause d'une pierre | recherches qui sautent les cases refusées ; ordre des refus de `creation_refusal` (garde en dernier) |
| Endormie et allumée indistinctes en style *blocs* (`mark` jamais peint dans l'atlas classique) | `mark` peint dans les deux atlas, forme différente pour l'allumée (§2.2) |
| Offrande rendue après un arrêt brutal (fichier joueur plus vieux que `waystones.json`) | fichier du donneur écrit tout de suite après l'offrande |
| « Pendant ton absence » jamais montré ou montré à chaque entrée (entrée notée avant `world_info`) | épilogue de l'absent envoyé après `world_info` par `receive_journal_entry` ; nouveaux venus exclus (`absent_keys`) |
| Fragment jamais lu par celui qui avait trouvé la pierre endormie avant qu'un autre la rallume | fragment noté à ≤ 20 d'une pierre allumée dès qu'il manque, indépendamment de `pierres/<clé>` |
| 50 seeds qui allongent `run_tests.sh` | calcul en parallèle ; sinon 12 seeds dans les tests et 50 dans un outil |
| Captures de référence changées | signalé, accepté comme nouvelle référence |
| Conflit avec le chantier en cours sur l'avatar | commité (`d909517`) ; rien dans `client/avatar/` avant l'étape 8, qui commence par `git status` / `git log` sur ce dossier |
| Fragments non relus à temps | textes en données ; sacrifice 3 |

## 17. Questions à trancher (avec la recommandation)

1. **Zones floues** : **5 au départ (une par contrée terrestre), puis une
   voisine par pierre rallumée, partagées par le monde ★**. C'est le texte de
   l'option 2 (« une zone floue indique où dort une pierre voisine ») : le
   fil avance à chaque rallumage, et la carte ne ressemble pas à une liste à
   cocher. L'autre option, toutes les pierres non trouvées dès le départ,
   suit la lettre de la décision 1.4-10 ; elle tient en une ligne
   (`revealed` vrai à la pose).
2. **Pierre de passage** (récompense nommée par le cadrage) : **au jalon 11,
   avec les transports ★**. Elle double H et demande une recette à station
   nouvelle ; au jalon 9, la récompense est l'aurore, le rayon doré et
   l'épilogue. Si on la veut au jalon 9 : étape 9 facultative (1,5 j,
   protocole 21) :
   - recette **visible dès le départ**, fabriquée près de la Pierre-Mère
     embrasée (`"station"` accepte une liste de blocs, `MOTHER_LIT`) ;
   - posée seulement dans une base dont on est membre ;
   - E → ses autres bases qui en ont une.
3. **Souvenirs** : **au jalon 9, étape 8, après le commit du chantier sur
   l'avatar, visibles des autres à la prochaine entrée ★** (décision 2.4-7,
   section réservée) ; ou au jalon 10 avec le corps du Passeur (gain : 2
   jours).
4. **Quantités d'offrande** : **4 à 6 en *Balade*, 5 à 8 en *Voyage*, une de
   moins pour la mousse et le charbon, jamais sous 4 ★** ; ou 4 à 8 partout,
   sans règle de plus.
5. **Protection** : **zone protégée 3 × 3 (5 × 5 pour la Mère), ni casser ni
   poser ★** (on ne peut ni enterrer ni emmurer une pierre) ; ou seulement la
   pierre et le bloc dessous (plus simple, mais on peut l'emmurer).
6. **« Trouvée »** : **partagée sur la carte (losange chez tous), personnelle
   dans le carnet (on lit soi-même la pierre) ★** ; ou entièrement
   personnelle.

## 18. Règles à ajouter dans `CLAUDE.md` (dernier commit)

- **Pierres de chemin** : *la seed propose* (`world/waystone_sites.gd`, pur,
  sel `WAYSTONE_SALT`), *le serveur décide une fois*
  (`server/waystone_keeper.gd`), *la sauvegarde fait foi*
  (`waystones.json`, logique dans `core/waystones.gd`). Elles sont posées dans
  `ChunkEdits`, jamais générées avec le relief : `WORLDGEN_VERSION` inchangé.
  Jamais reposées ni déplacées (`layout_version` : on ne fait qu'ajouter) ; le
  client ne recalcule jamais les emplacements. Un futur changement de relief
  (`WORLDGEN_VERSION`) laisse les pierres où elles sont : ce jalon-là devra
  traiter les pierres en l'air ou enterrées (fondation, jamais
  déplacement).
- **`waystones.json`** :
  - écrit avant les chunks, tout de suite à chaque changement, puis
    réconcilié au démarrage ;
  - illisible : rien posé ni réécrit ; absent avec des blocs 22+ : état
    reconstruit depuis les blocs ; `bases.json` illisible : pose reportée ;
  - pierres et champs inconnus gardés.
- **Placement dans un monde existant** : jamais dans une zone de base, ni à
  moins de 4 blocs d'une modification, ni sur la position sauvegardée d'un
  joueur.
- **Protection** : incassable = réglage `"unbreakable"` de `Blocks.DEFS`
  (bloc inconnu compris), refus générique « ne se casse pas (nom) ». Zone
  protégée : `WaystoneKeeper.build_refusal`, appelé avant
  `BaseManager.build_refusal`. Un totem n'englobe jamais une zone protégée
  (refus testé en dernier dans `creation_refusal`). La Pierre-Mère et sa zone
  restent à 16 blocs ou moins du départ. Tout test, outil ou capture qui
  fonde une base ou écrit des blocs sans passer par le serveur évite les
  zones protégées.
- **Réglage `mark`** : peint dans les deux atlas (mid-poly et *blocs*) ; un
  état d'un bloc ne se lit jamais par la couleur seule.
- **Offrande et dénouement** : offrande tout ou rien, validée par le serveur,
  quantité fixée à la pose selon le préréglage (accesseurs typés de
  `WorldRules`, jamais `value()` directement). Fragments dans l'ordre de
  rallumage du monde, puis gravures ; un fragment se note à la pierre dès
  qu'il manque au carnet. Dénouement une seule fois par monde ; l'épilogue
  d'un absent (`absent_keys`) part après `world_info`. L'aurore n'est qu'un
  affichage. Après une offrande, `waystones.json` puis le fichier du donneur
  sont écrits tout de suite.
- **Carnet** : une clé `a.b` sans données prend les textes de `a` (familles,
  `CarnetContent.entry_key`) ; condition de piste `{cat, prefix}`.
- **Client** : la liste des pierres est entière, sans secret promis. Carte,
  rayons, écoute et relecture ne sont que de l'affichage. Habillage et rayon
  sont les réglages `dress` et `beam` ; la distance des rayons est dans
  `WS.QUALITY_PRESETS`.
- **Souvenirs** : profil `[souvenirs]`, gagnés chez le client, portés par la
  clé d'apparence `souvenir` vérifiée par `Appearance.sanitize`.

## Hors périmètre (reporté)

| Reporté | Où | Pourquoi |
|---|---|---|
| Pierre de passage (si la question 2 suit la recommandation) | jalon 11 | c'est un transport ; elle concurrence H |
| Téléportation entre pierres (règle réservée `waystone:waystone_travel`) | jalon 11 | aucun réglage sans effet |
| Île du Milieu et le Cœur | jalon 11, si un jour retenue | elle change le relief |
| Chant des pierres, plus fort au fil des rallumages ; lucioles des pierres endormies | jalon 12 | ambiance sonore |
| Pierres et offrandes ajoutées par un pack | jalon 14 | `waystones.json`, `layout_version` et les familles de clés sont prêts |
| `request_set_appearance` (porter un souvenir tout de suite) ; souvenirs des îlots, du large, des cimes ; plusieurs souvenirs portés | plus tard | confort |
| Offrandes partielles ou coopératives ; réglages de l'offrande à l'écran ; carte de debug des emplacements | polish | — |

## La suite : vue d'ensemble des jalons (cadrage §8)

- **10. Animaux, corps et combat léger** (~3 semaines) : bêtes en données,
  simulées par le serveur, et onglet « Bêtes » du carnet. En *Voyage* :
  santé, chutes non mortelles, évanouissement qui ramène à la base avec tout
  l'inventaire, appétit doux. Outils facultatifs. Les **souvenirs** y
  passent s'ils sont sacrifiés ici.
- **11. Transports avancés** : radeau agrandissable (base mobile), monture ou
  chariot, montgolfière ou voilier ; **pierre de passage** et
  **téléportation entre pierres** (option du monde) ; île du Milieu si elle
  est retenue un jour.
- **12. Ambiance sonore** : pas, blocs, eau, contrées, jour et nuit ;
  **chant des pierres**.
- **13. Serveur dédié et mods serveur** : serveur sans affichage, petite
  interface stable et versionnée pour les mods GDScript installés par
  l'hôte, administration.
- **14. Packs** : reprises R5 à R8 (atlas séparé des ids, rendu en données,
  registre), packs de contenu puis packs « monde » inclus dans l'empreinte ;
  **pierres ajoutées par un pack**.
- Ensuite : polish (réglages d'accessibilité, mode photo étendu, pièces de
  tenue).
