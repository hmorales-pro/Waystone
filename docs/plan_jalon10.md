# Jalon 10 « Bêtes, corps et combat léger » : arbitrage des trois conceptions et plan

**État : construit** (les douze étapes du §18, facultatives comprises ;
protocole 29). Là où le code diffère de ce plan, le code et `CLAUDE.md` font
foi. Les écarts sont dits dans les messages des commits « Jalon 10 : … » ; les
principaux : une bête contourne un tronc d'un pas de côté
(`WS.ANIMAL_SIDESTEP`), le troupeau d'accueil est choisi en vue directe du
départ, les tests passent leurs réglages autrement qu'écrit au §21
(`_start_game(world_name, rules, beasts)`,
`_start_server_only(preset, without_body, beasts)`).

But du jalon (cadrage §5 bis et §8, `docs/but_personnage_mods.md` option 2 ★,
feuille de route §4.6) : **peupler l'île**. Chaque contrée a ses **bêtes**,
décrites en **données** et **simulées par le serveur**. On les observe, on les
approche au pas, on tend la main et certaines laissent un **présent** (un œuf,
une plume, un bois de mue). On peut aussi les **frapper** : elles fuient et se
méfient de celui qui a frappé. C'est le « combat léger » décidé (cadrage §11 :
« au minimum les actions sur les animaux »). Personne ne meurt sur l'île, ni
les bêtes ni le Passeur. Le carnet gagne un onglet **« Bêtes »**. Dans un monde
*Voyage*, le Passeur gagne un **corps** :
- des **forces** qui baissent quand il tombe de haut ;
- un **évanouissement** qui le ramène à sa base avec **tout son sac** ;
- un **appétit doux** qui ne blesse jamais, et de quoi **manger**.

Des **outils facultatifs** accélèrent la récolte sans jamais ralentir la main
nue. En *Balade*, on rencontre les mêmes bêtes, sans aucun besoin.

Décisions déjà prises que ce plan respecte :
- *Balade* sans aucun besoin (défaut, mondes existants) ; *Voyage* avec santé
  (« forces » à l'écran), chutes non mortelles, appétit doux, sans vol libre ;
- on ne meurt jamais : on s'évanouit et on revient chez soi avec tout ;
- les chutes sont calculées par le serveur à partir des positions envoyées par
  le client : elles sont approximatives et trichables, et c'est accepté
  **parce qu'elles ne tuent jamais** ;
- outils qui ne s'usent pas, qui accélèrent sans ralentir la main nue
  (décision 9, variante douce) ; recettes toutes visibles ;
- tout contenu nouveau (bêtes, objets, entrées du carnet) est désigné par une
  clé texte `waystone:…`, jamais par un numéro ; les objets ne prennent jamais
  d'id de bloc (§4.4-6) ;
- « le jour et la nuit ne changent aucune règle de jeu » (`CLAUDE.md`) reste
  vrai : ils ne changent que le comportement et l'image des bêtes ;
- bêtes muettes (sons au jalon 12) ; mods serveur au jalon 13 ; packs au
  jalon 14 (on prépare seulement des formats inertes).

---

## Ce que j'ai vérifié dans le code (commit `7231f1e`, arbre propre)

Relevé en lecture seule. Il croise les trois conceptions, leurs deux
relectures et la carte du code. Les points d'accroche ci-dessous ont été
revérifiés sur ce commit ; les numéros de ligne sont ceux de ce commit.

- **Versions** : `PROTOCOL_VERSION = 20`, `SAVE_FORMAT_VERSION = 2`,
  `WORLDGEN_VERSION = 2` (**inchangé** par ce jalon), `JOURNAL_VERSION = 1`.
- **Règles du monde** (`core/world_rules.gd`, `WS.RULES_PRESETS` l. 540) :
  *Balade* = `{free_flight: true, waystones: true, offering_range: [4, 6]}`,
  *Voyage* = `{false, true, [5, 8]}` ; `waystone_travel` réservée sans code.
  `to_network()` envoie toutes les clés du préréglage *Balade*. **Deux tests le
  comparent à l'identique** (`tests/run_tests.gd` l. 5229 et l. 11098) ;
  `summary()` est figé l. 5203 et l. 7530. `start_solo(nom, seed, préréglage)`
  (`core/session.gd` l. 238) ne prend pas encore de réglages explicites ;
  `WorldRules.overrides` existe déjà.
- **Joueur serveur** (`server/server_player.gd`) : `KNOWN_KEYS` (l. 69) =
  `nickname, proof, token, position, yaw, inventory, hotbar, home_base,
  journal`, le reste va dans `_extra` et est réécrit tel quel.
  `accept_reported_position` : réserve de 60 blocs/s plafonnée à 1 s ; en
  *Voyage*, l'horizontale est bridée à `VOYAGE_MAX_HORIZONTAL_SPEED` (11) ;
  **la verticale ne l'est jamais**. `start_tracking(now)` remet les réserves à
  zéro (entrée, retour à la base).
- **Serveur** (`server/game_server.gd`) :
  - `report_position` (l. 378) est `unreliable_ordered` à 10 Hz, puis
    `_update_position` (l. 408) ; `request_break` et `request_place` passent
    aussi par `_update_position` ;
  - `_broadcast_player_states` (l. 436, 10 Hz) envoie les radeaux et les
    joueurs **à tous** : aucun filtre par distance n'existe encore ;
  - `_physics_process` (l. 450) : heure, carnet, barreurs, `vehicles.step` ;
  - `handle_go_home` (l. 983) : appartenance, `home_position`, barre lâchée,
    position, `start_tracking`, `_end_emote`, `receive_teleport`, geste du
    carnet : c'est le cœur réutilisable de l'évanouissement ;
  - `handle_break` (l. 1048) : ordre des refus ; `_EXPLAINED_PREFIXES` (l. 601) ;
    **aucun contrôle de cadence des casses** (le client répète à 0,22 s, rien ne
    l'impose au serveur) ;
  - `_set_block` (l. 1176) passe par `world.apply_block_change`, qui émet
    **`World.block_changed`** (`world/world.gd` l. 9) : c'est le signal qui
    invalidera le cache du sol des bêtes ;
  - `world_info_for` (l. 312) ; `save_all` (l. 1197) ;
  - recettes : l. 873, `not r["station"] or Recipes.station_near(…)`.
- **Monde** :
  - `World.get_block` (l. 76) lit le voxel s'il est chargé, sinon `ChunkEdits`,
    sinon `WorldShape.block_at` (juste mais lent) ;
  - `WorldShape.column(x, z)` rend `(hauteur, biome, bloc du dessus)` en un seul
    calcul ; `column_block(h, top, y)` et `WorldFeatures.tree_span` donnent
    le reste sans recalcul ;
  - `World.standing_y` monte au-dessus des arbres : **inutilisable** pour les
    bêtes ;
  - `ChunkEdits.get_raw_block` et `has_edits_near` existent.
  `Journal.region_of(biome, continentalness, foot_y, ground_h)` est statique.
  `DayCycle.day_number(t)` existe, `DAY_LENGTH` = 1 200 s (un jour = 20 min).
- **Physique du Passeur** (`core/constants.gd`) : marche 4,5, course 7,5,
  saut 7,5, gravité 22, `FALL_RESCUE_Y` = −16 (le client se replace).
- **Sels de `derive_seed` pris** : 1 à 6, 10, 11, 12, 7001, 7013, 9173.
  **13 et 14 sont libres.**
- **Inventaire** (`core/inventory.gd`) : `can_add` et `add` exigent un bloc
  posable ; `load_dict` range **toute clé qui n'est pas un bloc** dans
  `_unknown`, réécrite telle quelle. Un jeu du jalon 9 garde donc déjà intactes
  des clés d'objets qu'il ne connaît pas.
- **Barre** (`core/hotbar.gd`) : `PackedInt32Array` d'ids de blocs posables ;
  `request_set_hotbar`, `request_hold` et la 5e valeur de `network_state()`.
  Y mettre des objets toucherait trois RPC, l'état des joueurs et les bras.
- **Recettes** (`core/recipes.gd`) : `in` = `{id: n}`, `out` = id, `station`
  **booléen** (établi ou totem). Lu en booléen : `server/game_server.gd` l. 873,
  `client/bag_panel.gd` l. 402, `client/journal_panel.gd` l. 931, tests
  l. 5484 à 5486 et l. 6830. Le test l. 5467 exige « sortie = bloc posable » ;
  les l. 898, 5452, 5521, 5904, 6665 et 10954 lisent `r["out"]` comme un id.
- **Blocs** (`core/blocks.gd`) : 0 à 26, `COUNT = 27` (test l. 815),
  `UNKNOWN = 21`, pierres 22 à 26 ; `LOG` 8, `LEAVES` 9, `MUD` 11, `SNOW` 14,
  `GRASS` 3, `CAMPFIRE` 20 ; `drop_of(id) = id` ; l'atlas tient 64 blocs.
  `TREE_TRUNK_MAX` = 6.
- **Carnet** : `Journal.CATEGORIES` = 6 catégories ; une catégorie inconnue est
  gardée (`_unknown_categories`) ; `Journal.note` n'écrit jamais deux fois.
  `JournalKeeper._sample_region` (l. 254) tourne une fois par seconde et par
  joueur. Onglets : `enum Tab { REGIONS, MATERIALS, SKILLS, STONES, TRAVELS }`,
  figé par l. 10040 (`size() == 5`) et l. 6927 (`page_entries(9, …)`) ;
  11 pistes (l. 6724), ordre l. 6742 ; savoir-faire = recettes + 6 (l. 6922),
  + 7 avec invités (l. 6926).
- **Gestes** : `GESTURE_DIG = 1`, `GESTURE_PLACE = 2`, figés par l. 3376.
  **Émotes** : « purement visuelles : aucune règle de jeu n'en dépend »
  (`core/constants.gd`).
- **Qualité** : l. 2970 exige toutes les clés de `QUALITY_KEYS` dans chaque
  réglage. **Sac** : `BagPanel.item_ids()` (l. 250 ; `block_ids()` depuis le jalon 10) désigne des **blocs**,
  figé l. 10750.
- **Tests d'intégration** : `_start_game()` (l. 7461) n'a pas de paramètre,
  13 appels ; il lance `start_solo(TEST_WORLD, TEST_SEED)`.
- **Pierres** : `guard_contains(cell)` est une **méthode d'instance**
  (`core/waystones.gd` l. 472), appelée sur `waystone_keeper.state`.
- **Touches libres** : R, Q, X, C, Z, T, Y, U, I, O, K, L.
- **Copie de travail** : `.claude/worktrees/` contient une ancienne copie du
  dépôt ; l'exclure des recherches (`grep --exclude-dir=.claude`).
- **Machines** : tout ce qui est mesuré ici l'est sur Linux ; l'hôte des
  parties est le Mac. Les bancs sont refaits sur le Mac (§15).

Relevé de la critique de complétude (même commit), qui a corrigé le plan :
- **`ChunkEdits.set_block` efface l'entrée quand on repose le bloc d'origine**
  (`block_id == natural_id`, `world/chunk_edits.gd` l. 71-80) : un feuillage
  cassé puis reposé à sa place **redevient « d'origine »**. « Aucune entrée
  dans `ChunkEdits` » ne prouve donc pas qu'on n'a jamais glané là (§6.5) ni
  qu'un bloc n'a jamais été posé (§8).
- **Le préréglage n'est appliqué qu'à la création** (`WorldSave.load_or_create`,
  test l. 5307 « le préréglage demandé est ignoré ») : un réglage passé au
  démarrage d'un monde **existant** n'aurait aucun effet (§11, tests).
- **`waystone_keeper.state` vaut `null` hors de l'état `ACTIVE`**
  (`waystones.json` illisible, pose reportée, règle fausse) :
  `state.guard_contains` y planterait ; `WaystoneKeeper.build_refusal(cell)`
  fait déjà le test (§4.3).
- **`Blocks.is_solid(id)` est faux pour un id inconnu** (`is_valid` d'abord) ;
  `ChunkEdits.get_block` (et `World.get_block`) rendent le bloc **montré**
  (`Blocks.UNKNOWN`, plein) : le sol des bêtes doit lire celui-là (§2.2).
- **`handle_report_position` appelle `_update_position` avant
  `set_raft_position`** (l. 382-388) : dans `_update_position`, `p.raft_id` a
  un rapport de retard. Les positions jointes aux actions (`request_break`,
  `request_place`…) sont **fiables**, donc **pas ordonnées** avec
  `report_position` (non fiable ordonné) : une position plus ancienne peut
  arriver après une plus récente (§7.2).
- **Mode photo** : « le Passeur ne bouge plus (il retombe s'il était en
  l'air) mais sa position part toujours au serveur » (`client/player.gd`
  l. 533) ; l'interface est masquée ; `BlockInteraction` est coupé
  (l. 203) ; caméra libre à `PHOTO_MAX_DISTANCE` (16) au plus. On peut donc
  **tomber, et s'évanouir, en mode photo** (§5.6, §7.3).
- **`RAFT_SPEED` = 5** (< `ANIMAL_CALM_SPEED` 6) : un passager immobile sur un
  radeau en marche est « calme » (§3.2).
- **Radeaux échoués** : un radeau peut couvrir des colonnes de terre
  (`vehicles.covers_columns`, l. 200) ; la carte n'affiche pas les radeaux ;
  `summon` déplace le radeau du propriétaire d'où qu'il soit.
- **L'heure peut reculer** (`set_world_time`, test l. 11121 « commande
  d'administration ») : un jour mémorisé peut être plus grand qu'aujourd'hui.
- **`_remove_player`** (l. 238) prévient `journal_keeper.player_left` et lâche
  la barre : le gardien des bêtes doit y être branché aussi.
- **Tests qui démarrent un serveur sans scène** : `_start_server_only(preset)`
  (l. 2218, pierres) en plus des 13 `_start_game()`.
- **Le test réseau fonde la base de l'hôte avant l'arrivée du client** et
  celle du client à environ 33 blocs à l'ouest du départ (`tests/net_peer.gd`
  l. 255, l. 807) : dans l'anneau du troupeau d'accueil (28 à 44).
- **`ENetMultiplayerPeer.create_server(port, MAX_PLAYERS)`** : nombre de canaux
  par défaut ; les trois messages `unreliable_ordered` existants
  (`receive_players_state`, `receive_rafts_state`, `receive_time`) partagent
  le canal 0.

## Notes des trois conceptions

Deux relectures indépendantes (juge 1 / juge 2) :

| Critère (sur 10) | joueur | technique | minimal |
|---|---|---|---|
| Fidélité au cadrage et aux décisions | 8 / 8,5 | **8,5 / 9** | 6,5 / 7 (frapper = récolter, outils et objets reportés) |
| Faisabilité et risques | 5 / 6 (trop large, règle jour et nuit réécrite) | 7 / 7,5 (18 j, étape 2 trop grosse) | **8,5 / 8,5** |
| Plaisir de jeu | **9 / 9** | 8 / 8 | 6 / 6 |
| Gagnant désigné | — | **juges 1 et 2** | — |

Les deux juges désignent le plan **technique** et convergent sur les mêmes
corrections. La synthèse prend :
- de **technique** : la colonne vertébrale :
  - troupeaux ancrés proposés par la seed, réveillés autour des joueurs ;
  - simulation sur une grille, sans physique, décisions pures sans aléa ;
  - **un seul message non fiable**, un instantané autosuffisant de 12 octets
    par bête, filtré par joueur, sous la MTU ;
  - banc et **porte de décision** avant tout affichage soigné ;
  - les objets par la **ceinture** (barre, `request_hold` et `network_state`
    intacts) ; les présents obtenus en approchant, **jamais en frappant** ;
  - le corps calculé par le serveur, `_send_home` sorti de `handle_go_home` ;
  - les règles `animals`, `body`, `appetite` ; le coussin de plumes ;
  - la liste exacte des tests figés ;
- de **joueur** :
  - la **méfiance par joueur** ;
  - la **lisibilité par la posture et le mouvement**, jamais par la couleur ;
  - le **glanage** sur plusieurs blocs naturels (feuillage, boue, herbe) ;
  - les **outils décidés par le serveur** (la hache abat la colonne de tronc
    naturel) ;
  - les **postes par clé** (`bench`, `fire`) ;
  - les **faits du carnet** par espèce (approchée, caressée, présent) ;
  - `Items.best_food` ;
  - la carte « Ce monde est en Voyage… », une seule fois ;
  - le **repère « là où tu as perdu connaissance »** sur la carte ;
  - les jauges qui s'estompent ;
  - nourrir une bête qui suit quelques minutes, en étape facultative ;
- de **minimal** :
  - le corps **tôt**, en étape indépendante (Voyage livré même si les bêtes
    glissent) ;
  - `_start_game(beasts := false)` par défaut et une garde autour du départ :
    les tests existants et le test réseau restent stables ;
  - le sol des bêtes **sous les feuillages** ;
  - `receive_fainted` à la place de `receive_teleport` ;
  - le corps dans un dictionnaire `body` du fichier joueur, jamais relu à 0 ;
  - les textes du présent en données ; deux scénarios réseau (*Balade*,
    *Voyage*) ; `GESTURE_DIG` réutilisé pour frapper ; l'outil de contrôle
    des emplacements avec `--bench`.

Corrections qu'aucune des trois conceptions ne faisait :
- **chutes** : le défaut commun aux trois plans (des contacts au sol ratés à
  10 Hz font « tomber » de 15 à 30 blocs en dévalant une pente) est corrigé par
  la règle de la **remontée** et l'**appui proche**, simulés : la hauteur
  mesurée colle à la vraie (§7.2) ;
- **troupeau d'accueil visible dès l'arrivée** : à moins de 56 blocs, la plus
  petite distance d'affichage des bêtes (§4.2) ;
- **méfiance, chasse et présents par joueur** : les coups de l'un ne gâchent
  pas l'approche patiente de l'autre, et chacun reçoit son présent (§5) ;
- **aucun fichier de bêtes dans le monde** : les troupeaux sont un tirage pur
  qui ne dépend pas de l'ordre du registre (tirage « par rendez-vous », §4.1) ;
  la mémoire des présents est dans le **fichier du joueur**, écrite avec son
  inventaire : un arrêt brutal ne perd ni ne double jamais un présent (§2.5) ;
- **outils décidés par le serveur**, pas par une cadence côté client (§8) ;
- étape 2 du plan technique **coupée en deux** (simulation sans affichage,
  puis réplication) ; sol des bêtes à **un seul `column()` par colonne**, avec
  un budget de colonnes nouvelles par image ;
- `guard_contains` appelé sur `waystone_keeper.state` (méthode d'instance) ;
  bancs refaits sur le Mac.

---

# Plan

## 0. Le jalon vu par le joueur

- **Balade, la première minute.** Depuis le point d'arrivée, on voit déjà un
  **troupeau d'accueil** à quelques dizaines de blocs : des outardes curieuses
  qui s'approchent, ou des crabes placides. On s'approche **au pas** et on tend
  la main (E) : la bête est contente et laisse parfois un **présent** (un œuf,
  une plume, un bois de mue). Le carnet ouvre l'onglet **Bêtes**.
- **Frapper.** Un coup (clic gauche) fait sursauter la bête, qui s'enfuit et se
  **méfie de toi** une minute. Trois coups la **chassent** : elle file au bout
  de son territoire et **t'évite jusqu'au lendemain**. Ton amie, elle, peut
  toujours l'approcher. Rien ne meurt, et frapper ne rapporte rien.
- **Glaner.** En cassant le feuillage, la boue ou l'herbe d'origine, on trouve
  parfois des baies, des champignons, des graines. On cuisine au feu de camp.
- **Voyage.** Deux petites jauges, **Forces** et **Appétit**, s'affichent
  au-dessus de la barre et s'effacent quand tout est plein. Sauter d'une
  corniche de 8 blocs ne fait rien ; de 12 blocs, deux crans s'éteignent. Une
  très grande chute fait s'évanouir : l'écran s'éteint, « Tu t'es évanoui… »,
  puis on se réveille près de son totem, **le sac au complet**, et la carte
  garde la trace de l'endroit de la chute. L'appétit baisse doucement ; vide,
  on ne court plus et les forces ne reviennent plus, mais **on n'est jamais
  blessé par la faim**.
- **À deux.** Les deux joueurs voient le même troupeau aux mêmes places. Chacun
  reçoit **son** présent de la même bête, chacun a sa méfiance. « Vue d'abord
  par… » dans le carnet.
- **Le voyage compte.** Chaque contrée a sa bête et son présent. La hache et
  la pioche demandent un bois de mue (forêt) ; le coussin de plumes, qui amortit
  les chutes, demande des plumes (îlots, cimes).

## 1. Vocabulaire et clés

À l'écran : **bête**, **troupeau**, **approcher la main**, **présent**,
**frapper**, **chasser** (au sens de « faire partir »), **forces**,
**appétit**, **s'évanouir**, **manger**, **glaner**, **outil**. **Jamais** à
l'écran : « animal », « mob », « santé », « faim », « points de vie », « PV »,
« dégâts », « tuer », « mort », « viande », « butin », ni pourcentage ni total
(« 3 sur 8 ») ; mots relus par `_test_vocabulary` dans les données et le code. Dans le code : `animal` (fichiers, classes), `body` (corps),
`item` (objet qui n'est pas un bloc).

| Chose | Clés |
|---|---|
| Espèces (8) | `waystone:moss_deer`, `waystone:bustard`, `waystone:glow_frog`, `waystone:crest_goat`, `waystone:sand_crab`, `waystone:tern`, `waystone:ptarmigan`, `waystone:porpoise` |
| Tempéraments | `waystone:shy` (craintif), `waystone:curious` (curieux), `waystone:placid` (placide, le « neutre » du cadrage) |
| Corps (archétypes de maillage) | `waystone:quadruped`, `waystone:walker_bird`, `waystone:hopper`, `waystone:crawler`, `waystone:swimmer` |
| Allures | `walk`, `hop`, `wade` (patauge), `swim` |
| Troupeau | `waystone:herd.<cx>_<cz>` (cellule de 64 × 64 où il est proposé) ; une bête : `<clé du troupeau>/<rang>` |
| Objets (13) | `waystone:berries`, `waystone:mushroom`, `waystone:seeds`, `waystone:egg`, `waystone:baked_egg`, `waystone:berry_tart`, `waystone:seed_cake`, `waystone:shed_antler`, `waystone:feather`, `waystone:fleece`, `waystone:crab_shell`, `waystone:axe`, `waystone:pickaxe` |
| Blocs (27 à 29, à la fin) | `waystone:feather_cushion`, `waystone:felt`, `waystone:shell_mosaic` |
| Familles de blocs (outils) | `waystone:wood`, `waystone:stone` |
| Effets d'outil | `waystone:column` (la colonne au-dessus), `waystone:behind` (le bloc derrière) |
| Postes de recette | `""` (aucun), `bench` (établi ou totem, l'ancien `true`), `fire` (feu de camp) |
| Recettes (clés courtes, comme aujourd'hui) | `baked_egg`, `berry_tart`, `seed_cake`, `feather_cushion`, `felt`, `shell_mosaic`, `axe`, `pickaxe` |
| Catégorie du carnet | `betes` (`Journal.BETES`), entrées par clé d'espèce ; faits `close`, `petted`, `gift`, `watched`, `fed` |
| Savoir-faire | `waystone:tend_animal` (« Approcher une bête »), `waystone:shoo_animal` (« Chasser une bête »), `waystone:eat` (« Manger »), `waystone:rest_by_fire` (« Se reposer au coin du feu »), `waystone:feed_animal` (« Nourrir une bête », étape 11) ; les recettes par `Journal.recipe_key` |
| Étapes du carnet | `waystone:first_faint` (« Réveillé chez soi »), `waystone:all_animals` (toutes les espèces du jeu de base vues), `waystone:animal_follows` (étape 11) |
| Piste | `waystone:piste.animal` (avant `waystone:piste.journal`) |
| Règles du monde | `waystone:animals` (vrai partout, sans interface), `waystone:body`, `waystone:appetite` ; `waystone:hunting` **réservée sans code** |
| Gestes | `GESTURE_DIG` réutilisé pour frapper ; `GESTURE_TEND` (3), `GESTURE_EAT` (4) |
| Action de saisie | `eat` (« Manger », R par défaut, lettre suivant le clavier) |
| Fichiers | `content/waystone/animals.json`, `content/waystone/items.json` (données du jeu) ; **aucun fichier nouveau dans le dossier du monde** ; `body` et `animal_gifts` dans `players/<clé>.json` |

## 2. Architecture : les choix qui portent le risque

### 2.1 Population : des troupeaux proposés par la seed, réveillés autour des joueurs ★

| Option | Pour | Contre |
|---|---|---|
| **A ★ Troupeaux ancrés, proposés par la seed** (une cellule de 64 × 64 a 0 ou 1 troupeau ; espèce, taille et ancre tirées de la seed), **réveillés** seulement autour des joueurs | reproductible et testable ; géographie animale stable (« les chèvres du col ») ; le carnet peut dire où chercher ; rien à simuler loin des joueurs ; rien à sauvegarder dans le monde | cache du sol, liste de réveil, plafond |
| B Apparition aléatoire autour des joueurs, disparition derrière eux | simple | jamais deux fois pareil ; deux joueurs proches ne voient pas les mêmes bêtes ; « celle qui m'a donné une plume » impossible ; tests flous |
| C Population fixe entièrement simulée et sauvegardée | fidèle | coût CPU de tout le monde à chaque pas ; fichier lourd |

Choix : **A**. Environ 1 024 cellules, densité réglée par espèce en données :
de l'ordre de **400 troupeaux** dans un monde, **3 à 6 réveillés** autour d'un
joueur isolé, soit **10 à 25 bêtes** près de lui.

### 2.2 Simulation sur une grille, sans physique ni recherche de chemin

Un seul `VoxelViewer` existe (le joueur de l'hôte) ; loin de lui, ni voxels
chargés ni collisions ; un futur serveur dédié (jalon 13) n'en aura aucun.
Donc :
- une bête est un **point** qui va de **colonne en colonne** (8 voisines), à la
  hauteur de pieds donnée par le **cache du sol** (`server/animal_ground.gd`) ;
- **pas** permis si la colonne voisine est au plus 1 bloc plus haut et au plus
  2 blocs plus bas, sans eau pour une bête terrestre (`wade` : 1 bloc d'eau au
  plus ; `swim` : 3 blocs d'eau au moins), hors d'une zone de base, d'une zone
  protégée de pierre et de la garde du départ (§4.6), dans la **laisse** du
  troupeau ;
- **décision** toutes les 0,5 s par bête (décalées entre elles), tout de suite
  sur une alerte (joueur proche, coup) ; **mouvement** intégré à 10 Hz le long
  du segment en cours ;
- pas **glouton** : parmi les 8 voisines permises, celle qui rapproche le plus
  du but, départagées par un hachage (jamais d'aléa) ; pas de coin coupé en
  diagonale ; bloquée trois décisions de suite, la bête change de but ;
- **aucun `move_and_slide`, aucun `CharacterBody3D`** côté serveur.

**Le sol des bêtes** (`AnimalGround`, corrigé selon les relectures) :
- **un seul `shape.column(x, z)` par colonne** ; les blocs viennent ensuite de
  `edits.get_block` (constructions ; bloc **montré** : un id inconnu compte
  comme `Blocks.UNKNOWN`, plein, jamais comme de l'air — `Blocks.is_solid`
  d'un id brut inconnu est faux), sinon de `WorldShape.column_block`
  (relief) et de `WorldFeatures.tree_span` (arbres générés). **Jamais de voxel
  lu** : le résultat est le même que le voxel chargé, et le serveur dédié fera
  pareil ;
- **interdictions mises en cache avec la colonne** : zone de base
  (`bases.base_at`), zone protégée de pierre (`waystone_keeper.build_refusal`
  sur la case des pieds, qui sait que `state` peut être `null`), garde du
  départ, colonne couverte par un radeau (ensemble des colonnes couvertes
  recalculé une fois par pas de `vehicles.step`, jamais une boucle sur les
  radeaux par voisine). Cache des interdictions vidé à la fondation ou au
  retrait d'une base (les zones de pierres ne changent pas en jeu : posées au
  démarrage). Sans ce cache, 320 décisions/s × 8 voisines × (bases + pierres)
  dépasseraient le budget du §2.3 ;
- `walk_y(x, z)` : pieds sur le plus haut bloc plein **qui n'est ni un tronc
  ni un feuillage générés**, cherché de `surface_height − ANIMAL_GROUND_PROBE`
  (si l'on a creusé) à `surface_height + ANIMAL_GROUND_PROBE` (si l'on a
  construit) ; colonne **fermée** si un bloc plein (tronc, construction,
  feuillage bas) occupe les pieds ou la tête (1 ou 2 blocs selon la hauteur de
  l'espèce). Les bêtes passent donc **sous les couronnes** et contournent les
  troncs ;
- `water_depth(x, z)` pour l'eau ;
- calcul **paresseux** (seules les colonnes regardées), mémorisé par colonne
  (`Vector2i`), plafonné à `ANIMAL_GROUND_CACHE_MAX` entrées, colonnes libérées
  quand un troupeau s'endort ;
- **budget** : au plus `ANIMAL_GROUND_NEW_PER_FRAME` (48) colonnes nouvelles
  par image physique ; une bête dont la colonne suivante n'est pas encore
  calculée attend sur place (activité « repos ») : pas de pic au réveil
  (radeau rapide, arrivée d'un joueur) ;
- **invalidé** par `World.block_changed` (colonne du bloc changé).

### 2.3 Budget CPU, banc et porte de décision

| Grandeur | Valeur | Pourquoi |
|---|---|---|
| Réveil | à moins de `ANIMAL_WAKE_RADIUS` (128) d'un joueur ; sommeil au-delà de `ANIMAL_SLEEP_RADIUS` (160) | au-delà de la distance d'affichage (≤ 96) : on ne voit jamais une bête apparaître |
| Plafond | `ANIMAL_AWAKE_MAX` 160 bêtes éveillées en tout, troupeaux les plus proches d'un joueur d'abord | 8 joueurs dispersés |
| Liste de réveil | recalculée une fois par seconde | quelques cellules par joueur |
| Décision | 2 Hz par bête, décalées | 160 bêtes = 320 décisions/s ≈ 5 par image |
| Mouvement | 10 Hz, interpolation linéaire | 1 600 petits calculs/s |
| Banc (étape 3) | **moyenne ≤ 1 ms par image physique, 95e centile ≤ 3 ms**, 160 bêtes et 8 joueurs synthétiques, vrai relief | sinon : plafond 96 et décision à 1 Hz |

L'étape 3 se termine par une **porte de décision**, avant tout affichage : si
le banc dépasse ces valeurs après les deux replis, on réduit le jalon (5
espèces terrestres, plafond 64) avant d'aller plus loin. Le banc est mesuré ici
(Linux), puis relancé par l'utilisateur sur le Mac
(`godot --headless --path . -s tools/animal_bench.gd`) **avant l'étape 8** :
s'il dépasse sur le Mac, les replis sont des constantes.

### 2.4 Réplication : un instantané compact, filtré par joueur

C'est le premier « intérêt par zone » du jeu ; il servira au serveur dédié.

- Un seul message, **`receive_animals_state(data: PackedByteArray)`**, en
  `unreliable_ordered`, à **5 Hz** (`ANIMAL_SYNC_RATE`), à chaque joueur, avec
  les bêtes à moins de `ANIMAL_SEND_RADIUS` (**112** = plus grande
  `animal_distance` 96 + `PHOTO_MAX_DISTANCE` 16 : la caméra du mode photo et
  de la troisième personne s'écarte du Passeur, et c'est d'elle que se mesure
  la distance de dessin ; testé, et < `ANIMAL_WAKE_RADIUS`) de lui (grille des
  bêtes en cellules de 16, jamais une boucle sur toutes les bêtes), les plus
  proches d'abord.
- **Canal à part** (`WS.ANIMAL_CHANNEL` = 1 dans l'annotation `@rpc`) : sur un
  même canal, ENet jette un paquet ordonné plus vieux que le dernier reçu,
  quel que soit le message ; les instantanés de bêtes ne doivent ni faire
  jeter un état de joueurs ou de radeaux arrivé dans le désordre, ni l'être
  par lui. `OfflineMultiplayerPeer` ignore le canal (solo inchangé). Vérifié
  par le test réseau (étape 4).
- En-tête de 4 octets (version du format, nombre de bêtes, numéro de paquet),
  puis **12 octets par bête** (`core/animal_snapshot.gd`, pur et testé) :

| Champ | Taille | Codage |
|---|---|---|
| id réseau | 2 | entier attribué au réveil, recyclé |
| génération | 1 | augmente quand l'id est repris : un état ou une demande périmés sont ignorés (comme `Raft.placement`) |
| espèce | 1 | rang dans la table `world_info["animals"]["species"]` (clés), ≤ 255 espèces |
| x, z | 2 + 2 | `round(x × 16)`, **non signé** (`encode_u16` : 2 048 × 16 = 32 768 dépasse un `s16`) |
| y | 2 | `round(y × 64)`, non signé (1/64 de bloc ; 256 × 64 = 16 384) |
| cap | 1 | 256 pas |
| état | 1 | 4 bits d'**activité** (§3.4) + 4 bits de **drapeaux propres au destinataire** : méfiante envers toi, présent prêt pour toi, te suit (étape 11), réservé |

- Plafond **96 bêtes par paquet** (`ANIMAL_SNAPSHOT_MAX`) : 1 156 octets,
  **sous la MTU** (≈ 1 400) ; au-delà, les plus lointaines attendent le paquet
  suivant (tourniquet). Le test vérifie la taille.
- **Instantané autosuffisant** : il porte l'espèce, donc aucun message fiable
  « entrée ou sortie de zone ». Le client crée une bête au premier état reçu et
  l'efface en fondu quand elle n'a plus d'état depuis `ANIMAL_STALE_SECONDS`
  (1 s, cinq paquets).
- L'instantané est **construit pour chaque joueur** : les drapeaux disent ce
  que la bête pense **de lui** (la méfiance de l'un ne se voit pas chez
  l'autre).
- Le sursaut, le contentement et le repas sont des **activités** gardées au
  moins `ANIMAL_EVENT_HOLD` (0,6 s, trois paquets), pas des messages à part :
  **un seul message serveur → client pour les bêtes**. Un paquet perdu ne coûte
  qu'un cinquième de seconde de mouvement ; au pire, un sursaut n'est pas vu
  (affichage seulement).
- Chez le client : lissage exponentiel vers l'état reçu (`ANIMAL_SMOOTHING`,
  comme les radeaux), saut au-delà de `ANIMAL_SNAP_DISTANCE`, pieds recollés au
  sol **vu par le client** (sonde, comme `RemotePlayer._probe`) ; animation
  déduite du mouvement et de l'activité.
- L'hôte joue aussi : il reçoit son instantané par `rpc_id(1)` en `call_local`.
- Débit : 20 bêtes proches = 244 octets × 5 = **1,2 Ko/s par joueur** ; au
  pire (96 bêtes) 5,8 Ko/s ; l'hôte avec 8 joueurs : 10 à 46 Ko/s.

### 2.5 Mémoire : rien dans le dossier du monde, les présents dans le fichier du joueur ★

Ce qui doit durer, et où :
- **troupeaux** : un tirage pur de la seed (§4.1), refait à chaque réveil ;
  **rien n'est sauvegardé**. Le tirage « par rendez-vous » ne dépend pas de
  l'ordre du registre : un registre réordonné ne change rien, une espèce
  ajoutée ou retirée (pack) ne change que les cellules qu'elle gagne ou perd ;
- **positions** : jamais sauvegardées. Au réveil, les bêtes se placent autour
  de l'ancre (fonction pure de la seed, du troupeau, du rang et du jour) ;
- **présents** : **par bête et par joueur**, dans le fichier du joueur
  (`animal_gifts` : `{"waystone:herd.12_30/2": {"day": 41, "species":
  "waystone:moss_deer"}}`, clé de la bête → jour du dernier présent et espèce
  ; une valeur mal formée est gardée telle quelle et ne bloque aucun
  présent). Le présent et l'inventaire sont dans **le même
  fichier**, écrit d'un coup (`.tmp` puis renommage) : un arrêt brutal ne
  perd ni ne double jamais un présent. Entrées plus vieilles que
  `ANIMAL_GIFT_MEMORY_DAYS` (16) retirées à l'écriture ;
- **méfiance, chasse, bête qui suit** : par paire (bête, joueur), **en
  mémoire seulement**. Un redémarrage les efface : les bêtes pardonnent. Le
  joueur y est désigné par sa **clé** (`ServerPlayer.key`), jamais par son
  numéro de connexion : se reconnecter ne remet pas à zéro « t'évitera
  jusqu'à demain ». `animal_keeper.player_left(p)` est appelé par
  `_remove_player` : la bête qui le suivait le lâche et rentre ; méfiance et
  chasse restent jusqu'au lendemain (puis sont élaguées, comme les entrées
  d'un joueur absent) ;
- **mémoire des présents et espèce** : chaque entrée d'`animal_gifts` garde
  aussi l'espèce (`{"day": 41, "species": "waystone:moss_deer"}`) ; si la
  cellule a changé d'espèce (pack ajouté ou retiré, densité changée),
  l'entrée ne s'applique pas à la nouvelle bête (au pire, un présent un jour
  plus tôt, jamais un présent bloqué) ;
- **heure qui recule** (commande d'administration, `set_world_time`) : un jour
  mémorisé plus grand qu'aujourd'hui compte comme « présent prêt » et « plus
  chassée » ; l'élagage à 16 jours prend l'écart absolu.

Conséquences : aucun fichier de bêtes dans le dossier du monde, aucun ordre
d'écriture à respecter avec les fichiers joueurs, aucun cas « illisible », et
la matrice de compatibilité se réduit au fichier joueur (§12). L'autre choix
(inscription au premier réveil, sur le modèle des pierres) est la question 2
du §20.

### 2.6 Objets qui ne sont pas des blocs : « la ceinture » ★

C'est le prérequis caché de la nourriture, des présents et des outils.

| Option | Ce qui change | Coût | Protocole |
|---|---|---|---|
| **A ★ La ceinture** : objets dans l'**inventaire** et le **sac** seulement. Les outils servent **tout seuls** quand on les a ; on mange depuis le sac ou par une touche (`eat`) | registre `Items`, `Inventory`, recettes, sac, icônes, carnet | ~2,5 j | 1 incrément |
| B Objets dans la barre, tenus en main, vus des autres | en plus : `Hotbar` (tableau mixte), `request_set_hotbar`, `request_hold`, 5e valeur de `network_state`, bras, `RemotePlayer`, sauvegarde de la barre | +2,5 j | +1 incrément |

Choix : **A**. La barre et le bloc tenu ne changent pas. Le jalon 11 prévoit
l'**équipement porté** : c'est là que l'option B trouve sa place.

Règles de l'option A :
- objets **par clé texte partout**, sauvegarde **et** réseau (aucun numéro
  réseau, aucune table à synchroniser) ; les blocs gardent leurs ids sur le
  réseau ;
- l'inventaire garde **un seul dictionnaire sauvegardé** : blocs par clé,
  objets par clé, inconnus intacts. **Pas de nouveau format de sauvegarde** ;
- aucune clé d'objet n'est une clé de bloc (test).

### 2.7 Le corps : calculé par le serveur, à partir des positions

- **Forces** (10 crans) et **appétit** (10 crans) vivent dans `core/body.gd`
  (logique pure, testée sans serveur), portés par `ServerPlayer`.
- **Chutes** suivies sur les seuls rapports `report_position` (ordonnés), à
  la fin de `handle_report_position`, après `accept_reported_position` et
  `set_raft_position` ; jamais sur les positions jointes aux actions (§7.2).
  Le serveur ne sait pas si le client touche le sol : il le **déduit du
  monde**, sans drapeau de plus dans `report_position` (ce RPC ne change
  pas).
- **Forces seulement sans vol libre** : `body_enabled()` est faux si le vol
  libre est permis (sinon une descente en vol compterait comme une chute).

### 2.8 Données et mods

- `content/waystone/animals.json` (espèces) et `content/waystone/items.json`
  (objets) : lus **une fois**, puis **figés** (comme `CarnetContent`) avant le
  démarrage du serveur ; lecture seule ensuite, donc sûrs depuis n'importe
  quel fil.
- Comportement **par paramètres**, jamais par espèce : 3 tempéraments, 4
  allures, 5 archétypes, tous désignés par clé ; une valeur inconnue retombe
  sur un défaut (`placid`, `walk`, `quadruped`) avec un `push_warning`, jamais
  une erreur.
- Tout cas particulier d'affichage est un **réglage** dans les données de
  l'espèce (`glow`, `features`, `gift_feature`), jamais un « si c'est la
  rainette » dans le code. Côté blocs : réglages `cushion`, `family`, `glean`
  dans `Blocks.DEFS`.
- Espèce ou objet d'un pack absent : **gardé**, jamais perdu (mémoire des
  présents gardée ; objet dans `_unknown` ; entrée du carnet gardée).
- Les recettes restent dans le code (`Recipes.LIST`), désignées par clé ; leur
  passage en données est la reprise R7-R8 du jalon Packs.

### 2.9 Ce qu'on évite (aucune copie d'un jeu précis)

- Pas de rangée de cœurs ni de cuisses de poulet : deux **jauges à crans**
  discrètes qui s'effacent quand tout est plein.
- Pas de mise à mort, de cadavre, de viande, de butin pour avoir frappé ; pas
  de cisailles ni de laine qui repousse, pas de seau de lait, pas d'élevage en
  nourrissant deux bêtes, pas de créatures hostiles la nuit, pas d'écran de
  mort ni d'objets répandus au sol, pas d'usure d'outils.
- **Ton** : **jamais de sang**, de rouge qui gicle, de bête qui boite, de
  clignotement rouge ni de secousse de l'écran ; la bouffée d'un coup est aux
  couleurs du pelage ou du plumage (`look.coat`), le voile d'une chute est
  **sombre**, jamais rouge. Bêtes **muettes** à ce jalon ; au jalon 12, leurs
  voix restent des chants et des appels, **jamais un cri de douleur ou de
  détresse**, même frappées (à reporter dans le plan du jalon 12).
- Récolte propre au jeu : le **présent** d'une bête approchée au pas, propre à
  chaque bête et à chaque joueur ; le **glanage** des blocs d'origine.
- Noms et créatures inventés pour ce monde (daguet moussu, rainette luisante,
  chèvre des crêtes…).

## 3. Les bêtes

### 3.1 Liste par contrée

| Contrée | Bête (clé) | Corps, allure | Tempérament | Troupeau | Active | Présent (E) |
|---|---|---|---|---|---|---|
| Forêt | Daguet moussu (`moss_deer`) | quadrupède, marche | craintif | 2 à 4 | jour | Bois de mue, tous les 3 jours |
| Plaine | Outarde des prés (`bustard`) | oiseau marcheur, marche | curieuse | 3 à 6 | jour | Œuf, chaque jour |
| Marais | Rainette luisante (`glow_frog`) | sauteur, patauge | placide | 3 à 6 | nuit (luit la nuit) | aucun : elle se laisse caresser |
| Montagne | Chèvre des crêtes (`crest_goat`) | quadrupède, marche | curieuse | 2 à 5 | toujours | Toison, tous les 2 jours |
| Plage | Crabe des sables (`sand_crab`) | crabe, marche | placide | 2 à 5 | toujours | Mue de crabe, tous les 2 jours |
| Îlots | Sterne des îlots (`tern`) | oiseau marcheur, marche | craintive | 3 à 6 | jour | Plume, chaque jour |
| Cimes | Lagopède (`ptarmigan`) | oiseau marcheur, marche | craintif | 2 à 3 | jour | Plume, tous les 2 jours |
| Le large | Marsouin (`porpoise`) | nageur, nage | curieux | 2 à 4 | toujours | aucun : il accompagne les radeaux |

Aucune bête hostile. Aucune ne vole vraiment : les oiseaux fuient en courant et
en sautillant (battements d'ailes dessinés). Le marsouin suit un radeau à moins
de 24 blocs et saute à côté (animation ; sacrifiable, §18).

### 3.2 Tempéraments (paramètres dans `WS.ANIMAL_TEMPERS`, remplaçables par espèce)

La vitesse d'un joueur est estimée par le serveur à partir des positions
acceptées (moyenne glissante sur ~0,7 s, `ServerPlayer.ground_speed()`, non
sauvegardée). Un joueur est **calme** s'il va au plus à `ANIMAL_CALM_SPEED`
(6 : entre la marche 4,5 et la course 7,5, avec de la marge au-dessus du
radeau quand la latence varie). **Marcher suffit** : aucune
touche nouvelle n'est à apprendre.

| Tempérament | Comportement | Paramètres |
|---|---|---|
| craintif (`shy`) | se fige ~½ s (« alerte ») puis fuit un joueur **pas calme** à moins de `flee` (12), ou tout joueur arrivant à moins de `alarm` (4) en courant ; **approché au pas, il reste** et broute ; l'alarme gagne le troupeau à moins de 8 (fuite devant **ce** joueur) | `alarm`, `flee` |
| curieux (`curious`) | s'approche d'un joueur calme à moins de `approach` (16), s'arrête à `stop` (2,5), le regarde ; ne le suit pas hors de sa laisse ni dans une base | `approach`, `stop` |
| placide (`placid`) | ignore les joueurs ; s'écarte d'un pas si on lui marche dessus (`bump` 1,5) | `bump` |

**Méfiance et chasse, par joueur** (en mémoire seulement) :
- un coup → sursaut (0,6 s), puis fuite loin du frappeur 6 s ; le **troupeau
  se méfie de ce joueur** `ANIMAL_WARY_SECONDS` (60 s) : il le traite comme
  pas calme (un curieux garde ses distances, un craintif fuit dès `flee`) ;
- au `ANIMAL_HITS_TO_CHASE`-ième coup (3) du même joueur en
  `ANIMAL_HIT_MEMORY` (30 s), la bête est **chassée par lui** : elle file au
  bout de sa laisse (× `ANIMAL_FLEE_LEASH_FACTOR` 1,6), opposé à lui, puis
  **l'évite** jusqu'au lendemain (`DayCycle.day_number`) : elle le fuit dès
  `ANIMAL_SHOO_DISTANCE` (24), quelle que soit sa vitesse ;
- **les autres joueurs ne sont pas concernés** : ils voient la bête fuir,
  mais peuvent toujours l'approcher au pas.

**Radeaux** : `RAFT_SPEED` (5) < `ANIMAL_CALM_SPEED` (6) ; un passager ou un
barreur **immobile** sur un radeau en marche est donc calme (c'est ce qui fait
venir le marsouin curieux le long du radeau, sans code de plus), un passager
qui marche sur le pont d'un radeau en marche ne l'est pas. Testé
(`ANIMAL_CALM_SPEED > RAFT_SPEED`) : si l'on accélère un jour les radeaux, il
faudra mesurer la vitesse **par rapport au radeau** (`raft_local`).

**Émotes** : elles ne changent **jamais** le comportement d'une bête (elles
sont purement visuelles, `CLAUDE.md`). Un Passeur assis est calme parce qu'il
ne bouge pas, pas parce qu'il est assis ; le serveur ne lit jamais
`p.emote` pour décider.

### 3.3 Données : `content/waystone/animals.json`

```json
{
  "_comment": "Bêtes du jeu de base (jalon 10). Clés avec espace de noms. Textes du carnet dans carnet.json (section betes).",
  "version": 1,
  "species": {
    "waystone:moss_deer": {
      "name": "Daguet moussu",
      "regions": ["waystone:forest"],
      "density": 420,
      "herd": [2, 4],
      "radius": 14,
      "temper": "waystone:shy",
      "active": "day",
      "moves": "walk",
      "speed": {"walk": 1.4, "run": 6.5},
      "size": [0.7, 1.45, 1.5],
      "gift": {"item": "waystone:shed_antler", "n": 1, "days": 3},
      "likes": ["waystone:berries"],
      "body": "waystone:quadruped",
      "look": {
        "coat": "#8a5a3a", "belly": "#d9c2a0", "accent": "#5f8a4a",
        "proportions": {"legs": 0.9, "neck": 0.6, "head": 0.35, "tail": 0.15},
        "features": ["waystone:antlers", "waystone:moss_tufts"],
        "gift_feature": "waystone:antlers"
      }
    }
  }
}
```

| Champ | Sens | Défaut si absent ou illisible |
|---|---|---|
| `name` | nom affiché (le carnet a le même, testé) | nom tiré de la clé |
| `regions` | contrées (clés de `Journal.region_of`) | aucune : jamais proposée |
| `density` | ‰ de chances qu'une cellule de cette contrée réclame un troupeau de cette espèce (§4.1) | 0 |
| `herd` | nombre de bêtes [min, max], 1 à 6 | [1, 1] |
| `radius` | laisse autour de l'ancre (blocs), 4 à 16 | `ANIMAL_RADIUS_DEFAULT` |
| `temper` | clé de tempérament (+ `senses` facultatif pour remplacer ses distances) | `placid` |
| `active` | `day`, `night`, `always` : **comportement et animation seulement** (§3.7) | `always` |
| `moves` | `walk`, `hop`, `wade`, `swim` | `walk` |
| `speed` | blocs/s au pas et en fuite (0,3 à 8) | constantes `WS` |
| `size` | largeur, hauteur, longueur : boîte de visée et placement | `[0.6, 0.8, 0.8]` |
| `gift` | objet, nombre, jours entre deux présents (1 à 16) ; `null` : caresse seulement | `null` |
| `likes` | objets qu'elle accepte qu'on lui donne (étape 11) | `[]` |
| `body` | archétype du maillage | `quadruped` |
| `look` | couleurs, proportions, éléments (`features`, clés d'une petite liste codée), `gift_feature` (élément montré seulement quand le présent est prêt pour toi), `glow` (`{color, night_only}`) | gris neutre |

Registre `core/animals.gd` (`Animals`) : `parse(text) -> Dictionary` (pur,
testé avec des fichiers faux), `registry()` (lu une fois puis figé),
`species(key)`, `keys()`, `for_region(region)`, `is_known(key)`. Fichier du jeu
de base absent ou illisible : `push_error`, registre vide, **le jeu continue
sans bêtes** (testé).

### 3.4 Lisibilité : lire une bête sans la couleur

Chaque état se lit par la **posture** et le **mouvement**, jamais par une
couleur seule (règle du projet). L'activité (4 bits de l'instantané) :

| Activité | Ce qu'on voit |
|---|---|
| repos, marche, course | allures (la course : foulées longues, tête basse) |
| broute | tête basse, petits pas ; **la craintive qui t'accepte** se remet à brouter |
| alerte | elle se fige, tête haute, oreilles dressées, ~½ s avant de fuir |
| regarde | la curieuse s'arrête à deux pas, tête penchée vers toi |
| couché | hors de ses heures, près de l'ancre, respiration lente |
| nage, saut | roulis, bond |
| sursaut | recul et écrasement (frappée) |
| contente | tête haute, petit saut (caressée, présent donné) |
| mange | tête vers la main (nourrie, étape 11) |

Drapeaux propres au destinataire : **méfiante envers toi** (elle s'écarte de
toi plus tôt ; l'aide dit « … se méfie de toi ») ; **présent prêt pour toi**
(`gift_feature` visible sur son corps : les bois du daguet, une plume dressée ;
l'aide dit « … a quelque chose pour toi ») ; **te suit** (étape 11 ; l'aide dit
« … te suit »).

L'aide du HUD (touches par `KeyLabels.fill`) nomme la bête visée et le geste
possible : « Daguet moussu — {interact} : approcher la main ». Frapper n'est
pas proposé par l'aide : il existe, et la page Bêtes du carnet l'explique.

### 3.5 Apparence : archétypes, mid-poly et blocs, budget

- Maillages en **pièces rigides** (comme le Passeur), construits par du code pur
  à partir de l'archétype et des données `look`, mis en cache par espèce et par
  style (`client/animals/animal_mesh.gd`). Ils réutilisent les aides de
  maillage du Passeur (`client/avatar/passeur_mesh.gd` : tours, boîtes,
  anneaux, compte des triangles) **appelées telles quelles** : on ne les
  déplace pas à ce jalon, le Passeur ne change pas.
- **Deux styles** :
  - mid-poly (`VisualSettings.midpoly()`) : tours et boîtes biseautées,
    couleurs dans les sommets, le matériau partagé du Passeur ;
  - *blocs* : les mêmes pièces en boîtes pleines, mêmes pivots, mêmes
    animations. Le moteur Compatibility prend ce style (règle existante).
- **Budgets** (testés pour chaque espèce et chaque style) :

| | Près | Loin |
|---|---|---|
| Triangles, mid-poly | ≤ `ANIMAL_TRIANGLES_MAX` 600 (daguet ~520, crabe ~260) | ≤ `ANIMAL_FAR_TRIANGLES_MAX` 120, une seule pièce |
| Triangles, *blocs* | ≤ 12 boîtes, ≤ 144 triangles | une seule pièce |
| Pièces animées | ≤ `ANIMAL_PARTS_MAX` 8 (corps, tête, 4 pattes, queue, élément) | 0 (pose figée) |
| Matériaux | 1 partagé ; 1 de lueur pour les bêtes à `glow` | idem |

- Au loin (au-delà de `animal_lod_distance`) : **un `MultiMeshInstance3D` par
  espèce** (pose figée, transformations mises à jour à 5 Hz), comme les
  éléments décoratifs (sacrifiable : une pièce par bête lointaine).
- La rainette luit la nuit par le réglage `glow` : **aucun** `if` sur l'espèce.
- Espèce inconnue chez le client (pack absent chez lui) : silhouette neutre
  de l'archétype par défaut, jamais d'erreur.

### 3.6 Animations (pures, `client/animals/animal_motion.gd`)

Sur le modèle d'`AvatarMotion` : `choose_state(vitesse, activité, allure)`,
`pose(état, phase, proportions) -> transformations des pièces`, mélange entre
états. Cadence réduite au loin (comme `AVATAR_FAR_UPDATE_RATE`), rien hors de
l'écran (`VisibleOnScreenNotifier3D`).

### 3.7 Jour et nuit

`CLAUDE.md` : « Le jour et la nuit ne changent aucune règle de jeu ». Donc
`active` ne change que le **comportement et l'image** : hors de ses heures, une
bête se couche près de l'ancre et ne flâne plus. Elle **reste visée, caressée,
et donne son présent** comme le jour. Couchée, elle **réagit comme le jour**
(mêmes distances `alarm`, `flee`, `approach`, même méfiance) : elle se relève
puis fuit ou s'approche. Approcher une bête n'est donc ni plus facile ni plus
difficile la nuit (testé : mêmes entrées sauf la phase du jour → même
décision de fuite). La lueur de la rainette n'est qu'un affichage : un
**matériau émissif**, jamais une `OmniLight3D` (les lumières restent celles
des blocs, `BlockLights`).

## 4. Emplacements et vie des troupeaux

### 4.1 Proposition pure (`world/herd_sites.gd`, `HerdSites`)

Fonctions statiques sur le modèle de `world/waystone_sites.gd` : seulement
`WorldShape`, `WorldFeatures.hash2`, `Journal.region_of` et le registre figé.
**Rien dans `WorldGenerator`** : relief, `block_at`, empreinte et
`WORLDGEN_VERSION` inchangés ; les bêtes ne sont jamais des voxels. Le client
du jeu ne calcule jamais les troupeaux (les tests et les captures, si).

- Cellules de `ANIMAL_CELL` 64 × 64 (32 × 32 dans le monde). Graine
  `g = WorldShape.derive_seed(seed, WS.ANIMAL_SALT)` avec
  **`ANIMAL_SALT` = 13**.
- **Ancres candidates** : jusqu'à `ANIMAL_SITE_TRIES` (4) points de la cellule,
  à `ANIMAL_CELL_MARGIN` (8) de son bord, tirés de `hash2(g, cx, cz)` ; à plus
  de `ANIMAL_EDGE_MARGIN` (48) du bord du monde et à plus de
  `ANIMAL_SPAWN_CLEARANCE` (40, Tchebychev) du départ.
- Pour une candidate : contrée `Journal.region_of(…)` de sa colonne, puis
  **tirage par rendez-vous** entre les espèces de cette contrée :
  1. chaque espèce `s` **réclame** la cellule si
     `hash2(hash2(g, cx, cz), key_hash(s), 1) % 1000 < density(s)` ;
  2. parmi celles qui réclament, la gagnante a le plus petit
     `hash2(hash2(g, cx, cz), key_hash(s), 2)` ;
  3. aucune ne réclame : pas de troupeau.
  `key_hash` = FNV-1a 32 bits sur les octets UTF-8 de la clé (pur, valeurs
  figées dans les tests ; jamais `String.hash()`, qui peut changer avec le
  moteur). **L'ordre du registre ne compte pas.** Une espèce ajoutée ne prend
  que les cellules qu'elle réclame et gagne ; retirée, elle les rend.
- **Ancre valable** pour l'espèce gagnante : terrestre → `walk_y` sur la terre,
  pente ≤ `ANIMAL_MAX_SLOPE` (2) sur une sonde de 3 × 3 ; nageur → eau d'au
  moins `ANIMAL_SWIM_MIN_DEPTH` (3) ; patauge → terre ou eau ≤ 1. Sinon,
  candidate suivante (sa contrée peut différer).
- Taille du troupeau dans `herd`, tirée de `hash2`.
- `HerdSites.herd_in_cell(shape, spawn, cx, cz) -> Dictionary` (vide s'il n'y a
  rien) ; `herds_near(shape, spawn, pos, radius)` ;
  `scatter(seed, clé, rang, jour, laisse) -> Vector2i` (place de réveil).
- `tools/herd_sites_check.gd` (comme `waystone_sites_check.gd`) : sur 50 seeds,
  troupeaux par contrée, distance du troupeau d'accueil, première cellule de
  chaque contrée terrestre, aucun dans l'eau ni au bord, temps de calcul ;
  `--bench` mesure aussi un pas de simulation de 160 bêtes sur le vrai relief.
  Les tests n'en gardent que 12 seeds.

### 4.2 Troupeau d'accueil : visible dès l'arrivée

`HerdSites.welcome_herd(shape, spawn) -> Dictionary`, pur :
- ancres cherchées sur des anneaux autour du départ, à une distance
  **euclidienne** de `ANIMAL_WELCOME_MIN` (28) à `ANIMAL_WELCOME_MAX` (44)
  (pas de 4 blocs, angles de 15°, ordre fixe) ;
- espèce : une espèce **curieuse ou placide** de la contrée de l'ancre (tirage
  par rendez-vous entre elles) ; si aucune ancre du disque n'en a, l'espèce de
  la contrée (le daguet craintif d'une forêt profonde apprend alors
  l'approche au pas) ;
- laisse ramenée à `ANIMAL_WELCOME_LEASH` (10) : ses bêtes restent entre 18 et
  54 blocs du départ, donc **dessinées dès l'arrivée même en qualité basse**
  (`animal_distance` 56) ;
- il **remplace** le troupeau ordinaire de sa cellule (même clé de cellule) ;
- aucune ancre valable dans l'anneau : la plus proche jusqu'à 96 (repli, à
  compter dans l'outil).
- **dans un monde existant**, l'anneau est parcouru dans le même ordre fixe,
  mais chaque candidate passe aussi les contrôles du §4.3 (bases,
  constructions, zones de pierres) : un monde du jalon 9 dont une base touche
  l'anneau (une base doit être à 16 du départ au moins, sa zone fait 32 × 32 :
  c'est fréquent) prend la candidate suivante. Le critère « visible dès
  l'arrivée » ne vaut que pour un **monde neuf** ; ailleurs, au mieux.
- **décidé après l'étape 4, à faire à l'étape 8 : « visible » veut dire « vue »,
  pas seulement « assez près ».** Mesuré à l'étape 4 sur 51 seeds : une bête en
  vue directe du point d'arrivée sur 25 seulement (rainettes 0 fois sur 11,
  crabes 2 fois sur 6), le reste caché par le relief, les arbres ou la
  Pierre-Mère. `welcome_herd` préfère donc, dans l'anneau, une ancre d'où des
  bêtes sont en vue directe de l'œil du joueur au départ (pur, blocs de
  `WorldShape.block_at`, Pierre-Mère comprise), et à vue égale une espèce assez
  haute pour dépasser l'herbe ; sans ancre dégagée, l'ordre d'avant. La vue
  préfère, elle ne supprime jamais le troupeau. Rien n'est sauvegardé : aucun
  monde existant n'est touché. La vue se juge aux places du **jour de
  l'arrivée**, le jour 1 (`HerdSites.first_day`) : jugée au jour 0 jusqu'aux
  reprises finales, elle ne valait que pour 43 graines sur 50 dans le monde
  réel ; 50 sur 50 depuis.

### 4.3 Contrôles au réveil : le monde tel qu'il est

À chaque réveil d'une cellule, le serveur vérifie l'ancre proposée dans le
monde tel qu'il est, sinon il prend la candidate valable suivante :
- hors d'une zone de base (`bases.base_at`) ;
- hors d'une zone protégée de pierre (`waystone_keeper.build_refusal(case)`
  vide ; **jamais `state.guard_contains` directement** : `state` est `null`
  hors de l'état `ACTIVE`) ;
- loin des constructions : `ChunkEdits.has_edits_near(ancre,
  ANIMAL_CLEAR_RADIUS)` (4) faux (aucun troupeau ne naît dans une maison
  sans totem) ;
- hors d'un chunk verrouillé.
Aucune candidate valable : pas de troupeau ce réveil-là (une base retirée rend
la place aux bêtes). Rien n'est écrit.

États dégradés (sur le modèle de la pose des pierres) :
- **`bases.json` illisible** (`_bases_unreadable`) : zones des bases
  inconnues, donc **aucun troupeau réveillé** pour cette partie (un
  `push_warning` au démarrage) ; rien n'est écrit, tout revient quand le
  fichier est réparé ;
- **`waystones.json` illisible ou pose reportée** (`state` `null`) : zones
  protégées inconnues ; les blocs de pierres (pleins, incassables) restent des
  colonnes fermées. Les troupeaux vivent (le serveur ne protège alors aucune
  zone non plus), mais **aucune ancre à moins de `WAYSTONE_CLEAR_RADIUS` (4)
  d'un bloc de pierre** (ids 22 et plus, déjà couverts par
  `has_edits_near` : ce sont des modifications) ;
- **registre des bêtes vide** (fichier absent ou illisible) : aucun troupeau,
  aucun instantané, `world_info["animals"]["enabled"]` faux.

### 4.4 Réveil, sommeil, positions

- Toutes les secondes (`ANIMAL_WAKE_INTERVAL`) : cellules à moins de 128 d'un
  joueur → réveil ; plus aucun joueur à moins de 160 → sommeil (les bêtes sont
  retirées ; la mémoire par joueur reste jusqu'au lendemain).
- Positions au réveil : `HerdSites.scatter(seed, clé, rang, jour, laisse)` →
  un point de la laisse ramené sur une colonne permise (sinon l'ancre). Le
  **jour** entre dans le tirage : d'un jour à l'autre, le troupeau n'est pas
  au même endroit.
- Plafond `ANIMAL_AWAKE_MAX` : troupeaux triés par distance au joueur le plus
  proche.
- Pour les captures et les tests : `AnimalKeeper.frozen` (simulation à
  l'arrêt, positions de réveil seulement), positions calculables à l'avance.

**Déterministe ou non : ce qui l'est, et ce que cela implique**

| Quoi | Déterministe ? | Conséquence |
|---|---|---|
| Troupeau d'une cellule (espèce, taille, ancre proposée) | oui : seed + registre (rendez-vous) | même île pour tous et à chaque partie ; testable ; le carnet peut dire « en forêt » ; rien à sauvegarder |
| Ancre retenue | seed **et** monde tel qu'il est (bases, constructions, zones) | une base fondée ou retirée déplace le troupeau au réveil suivant ; jamais de fichier à réconcilier |
| Places au réveil | oui : seed, troupeau, rang, **jour** | un troupeau endormi puis réveillé le même jour revient aux mêmes places (hors de vue : au-delà de 128) ; le lendemain ailleurs dans sa laisse |
| Décisions | oui **à entrées égales** (hachage, jamais d'aléa) | tests purs de `AnimalBrain` ; mais les entrées (positions des joueurs, instant d'arrivée des paquets) ne se rejouent pas : deux parties ne donnent jamais les mêmes trajets |
| Trajets vus par les joueurs | non, mais **un seul** : le serveur | deux joueurs voient la même bête au même endroit (critère 4) ; un client ne calcule jamais une bête |
| Identité d'une bête | oui : `<clé du troupeau>/<rang>` | « celle qui m'a donné une plume » existe d'une partie à l'autre (mémoire des présents) ; l'id réseau, lui, change à chaque réveil |
| Méfiance, chasse, suivi | non sauvegardés | un redémarrage les efface (les bêtes pardonnent) ; un sommeil du troupeau non (mémoire du gardien jusqu'au lendemain) |

Ce qu'on s'interdit pour garder ces propriétés : `randi()`/`randf()` dans la
simulation, `String.hash()`, l'ordre d'un `Dictionary` de bêtes pour
départager (toujours la clé), lire un voxel, et faire dépendre une décision
d'une émote, de la couleur ou de l'apparence d'un Passeur.

### 4.5 Le pas de simulation

- `core/animal_brain.gd` (`AnimalBrain`, pur) : `decide(bête, espèce, joueurs
  proches, ancre, phase du jour, hachage) -> {activité, but, vitesse}`. Chaque
  joueur proche arrive avec sa position, sa vitesse et ce que la bête pense de
  lui (méfiante, chassée par lui, suivi). Entrées seulement des valeurs :
  testable sans serveur.
- `server/animal_keeper.gd` (`AnimalKeeper`, nœud enfant de `GameServer`, créé
  dans `start()` après le `WaystoneKeeper`, dont il lit les zones) : réveil,
  sommeil, décisions, mouvement, grille des bêtes (cellules de 16), mémoire par
  joueur, instantanés, actions. Inactif si `rules().animals_enabled()` est faux
  ou si le registre est vide.
- Branché dans `GameServer._physics_process` **après** `vehicles.step`
  (`animal_keeper.step(delta, now_ms)`), et dans la minuterie de
  `_broadcast_player_states` (`animal_keeper.broadcast()` un tick sur deux :
  5 Hz).
- Hachage des décisions : `hash2(graine, clé de la bête, n° de décision)`
  (aucun `randi`, aucun état aléatoire partagé).
- Laisse : `radius` de l'espèce ; en fuite jusqu'à 1,6 fois ; ensuite retour
  vers l'ancre.

### 4.6 Bases, pierres, départ, radeaux, eau

- **Les bêtes n'entrent jamais** dans une zone de base (32 × 32 autour d'un
  totem), dans une zone protégée de pierre, ni dans la **garde du départ**
  (colonnes à Tchebychev ≤ `ANIMAL_SPAWN_KEEP_OUT` 16 du départ : la
  Pierre-Mère et sa zone, les actions du test réseau à départ ± 1, le bloc
  inconnu à départ + (−6, 30, −6)). Conséquences : jamais une bête dans sa
  maison ou dans celle d'un autre ; **aucun refus de zone n'est nécessaire
  pour frapper ou approcher** ; un curieux s'arrête au bord.
- Un totem posé sur des bêtes : elles sortent de la zone au pas suivant
  (passage permis vers l'extérieur seulement).
- **Bloc posé sur une bête** : permis (une bête n'a pas de collision ;
  `handle_place` ne teste que la boîte des joueurs, il ne change pas). Sa
  colonne devient fermée (`World.block_changed`) : au pas suivant, la bête
  passe sur la colonne permise la plus proche (au plus
  `ANIMAL_UNSTICK_RADIUS` 3, sans animation de chute) ; aucune : son troupeau
  est rendormi puis réveillé au prochain relevé (hors de vue s'il le faut,
  sinon à la candidate suivante). Jamais une bête dans un bloc, jamais un
  message. Même règle pour un trou creusé sous elle (elle suit `walk_y` si la
  marche est permise, sinon elle est déplacée).
- **Pas de collision** avec les joueurs ni avec les radeaux.
- **Radeaux** : aucune bête n'entre sur une colonne couverte par un radeau,
  y compris **un radeau échoué sur une plage** (terrestres et pataugeuses), ni
  sous son pont (nageuses). Un radeau qui avance sur une bête : elle s'écarte
  au pas suivant comme ci-dessus. Les bêtes ne montent jamais à bord.
- `home_position` (réveil d'un évanoui) n'a pas à éviter les bêtes.

## 5. Ce qu'on fait avec les bêtes

### 5.1 Viser une bête (client seul, aucune règle)

- `core/animal_aim.gd` (pur, partagé par le client et le serveur) : boîte
  orientée de la bête (`size`, cap), `ray_distance(origin, dir, boîte)`,
  `distance_to(œil, boîte)` (point le plus proche).
- Dans `BlockInteraction._update_target`, après le lancer sur les voxels (même
  `aim_ray`, depuis l'œil, portée du serveur) : la plus proche gagne entre le
  bloc visé et la bête visée (au plus 96 boîtes). Bête visée : pas de cadre de
  bloc, la bête s'éclaircit légèrement (`next_pass`, affichage seul), l'aide la
  nomme (§3.4).
- Clic gauche sur une bête : **un clic, un coup** (le bouton maintenu ne répète
  que sur un bloc). Le geste (`GESTURE_DIG`) et une petite bouffée de poils ou
  de plumes jouent tout de suite chez soi ; la réaction attend le serveur (pas
  de prédiction sur une cible qui bouge).
- E : `Player.interact()` essaie dans l'ordre base visée, pierre visée, **bête
  visée**, barre du radeau ; `Hud.hint_text()` suit le même ordre.
- Un clic pris par la roue des émotes ne frappe rien (règle existante).

### 5.2 Approcher la main (E) : présent et caresse

`request_tend_animal(net_id: int, generation: int, player_pos: Vector3)`,
fiable. Contrôles du serveur, dans l'ordre :
1. `_update_position(sender, player_pos)` ; `_end_emote(p)` (c'est une action) ;
2. bête éveillée avec cet id **et** cette génération, sinon rien (muet) ;
3. portée : œil (position **du serveur**) → boîte de la bête (position du
   serveur), ≤ `PLAYER_REACH` + `REACH_TOLERANCE` + `ANIMAL_REACH_TOLERANCE` (1 :
   la bête bouge entre le clic et la réception) ; sinon muet ;
4. cadence : une demande par `ANIMAL_TEND_INTERVAL` (0,5 s) et par joueur ;
5. bête qui fuit, méfiante envers ce joueur ou chassée par lui : « Trop
   farouche : approche-la au pas. » ;
6. espèce sans présent : **caresse** acceptée (activité « contente »), fait
   `petted` ;
7. présent pas encore prêt **pour ce joueur** (`animal_gifts[bête] + days >
   aujourd'hui`) : caresse acceptée **et**, au plus une fois par bête et par
   minute (`ANIMAL_EMPTY_NOTE_SECONDS`), le texte `empty_log` de l'espèce
   (« Le daguet moussu n'a rien pour toi aujourd'hui. ») ;
8. sac plein pour cet objet : caresse acceptée **et** « Ton sac est plein : le
   présent attendra. » (mémoire inchangée) ;
9. sinon : l'objet × n entre dans l'inventaire, `animal_gifts[bête] =
   aujourd'hui`, `_send_inventory`, notification `gift_log` (« + 1 Œuf, présent
   de l'outarde »), carnet (matière, savoir-faire `tend_animal`, fait `gift`).

Dans tous les cas acceptés : `GESTURE_TEND` aux autres joueurs, activité
« contente ». « Aujourd'hui » = `DayCycle.day_number(world_time)` (serveur).
Les présents sont **propres à chaque bête et à chaque joueur** : à deux, chacun
reçoit le sien.

### 5.3 Frapper (clic gauche) : le combat léger, chasser

`request_hit_animal(net_id: int, generation: int, player_pos: Vector3)`,
fiable. Contrôles 1 à 3 comme ci-dessus, puis cadence `ANIMAL_HIT_INTERVAL`
(0,4 s, muet). Accepté :
- `GESTURE_DIG` aux autres ; la bête **sursaute**, puis **fuit** loin du
  frappeur ; son troupeau **se méfie de ce joueur** 60 s (§3.2) ; une bête qui
  le suivait cesse de le suivre ;
- au troisième coup du même joueur en 30 s : la bête est **chassée par lui**
  (§3.2), message au frappeur « Le daguet moussu s'enfuit loin de toi. Il
  t'évitera jusqu'à demain. », savoir-faire `shoo_animal` la première fois ;
- **frapper ne rapporte jamais rien** (ni objet, ni forces, ni mort) : seul le
  présent rapporte. Frapper sert à faire partir (un curieux qui colle, un
  passage à dégager) : c'est le « chasser » du cadrage.

Permis en *Balade* comme en *Voyage*. Aucun refus de zone (§4.6). Retour
visuel : bras qui balaie (première personne et chez les autres), bouffée de
poils ou de plumes (forme et mouvement, aux couleurs de `look.coat`), recul et
écrasement, puis fuite. Ni flash, ni secousse de l'écran.

### 5.4 Nourrir et se faire suivre (étape 11, facultative)

- Ordre de E sur une bête : **présent** s'il est prêt pour toi ; sinon
  **nourrir** si tu portes un objet de ses `likes` et qu'elle ne te suit pas
  déjà (un seul objet donné, le premier de `likes` que tu as) ; sinon
  **caresse**.
- Nourrie, elle **te suit** `ANIMAL_FOLLOW_SECONDS` (150 s) à
  `ANIMAL_FOLLOW_GAP` (2,5 blocs), jamais au-delà de deux fois sa laisse, jamais
  dans une base ni une zone protégée. Elle te lâche si tu t'éloignes à plus de
  `ANIMAL_FOLLOW_MAX` (28), si tu prends la barre d'un radeau, si tu
  t'évanouis ou si tu la frappes ; puis elle rentre. Mémoire par joueur.
- Elle rentre comme après une fuite, pas à pas et sans recherche de chemin : un
  relief en cul-de-sac peut la retenir hors de sa laisse (mesuré sur les
  troupeaux d'une île : environ une bête sur cent après 120 s), jamais à une
  place interdite ; elle réessaie, au plus jusqu'au sommeil du troupeau.
- Un danger passe avant son repas : elle guette et fuit, à l'image aussi.
- Savoir-faire `feed_animal` et fait `fed` quand elle mange ; étape
  `animal_follows` la première fois qu'elle a fait `ANIMAL_FOLLOW_NOTED` (5)
  blocs derrière toi. Permis en *Balade* (la nourriture y sert aux bêtes et
  aux recettes).

### 5.5 Messages

Les refus et remarques sur les bêtes partent par `receive_message`
directement (ce ne sont pas des actions sur un bloc) : aucun préfixe nouveau
dans `_EXPLAINED_PREFIXES`. Hors de portée, cadence, bête partie : muets. Les
textes propres à une espèce (`gift_log`, `empty_log`, `shoo_log`) sont dans
`content/waystone/carnet.json`, section `betes`, avec un gabarit commun en repli.

### 5.6 Mode photo, émotes, panneaux, triche

- **Mode photo** (client seul, aucune règle) : les bêtes continuent de vivre
  (le serveur ne sait rien du mode photo) et restent dessinées ; la distance
  de dessin et le passage près / loin se mesurent depuis **la caméra**
  (d'où `ANIMAL_SEND_RADIUS` 112, §2.4) ; `animal_near_max` prend les plus
  proches de la caméra. On ne vise, ne frappe ni ne caresse rien en mode
  photo (`BlockInteraction` y est déjà coupé ; le clic y prend la photo). N
  (pseudos) ne concerne pas les bêtes : aucune étiquette sur une bête, jamais.
  Capture `10za_photo_betes`.
- **Émotes** : jouées et relayées comme avant ; elles n'ont **aucun effet**
  sur les bêtes (§3.2). Frapper ou approcher la main est une action : l'émote
  en boucle prend fin (`_end_emote`), comme pour casser ou poser. Un clic pris
  par la roue ne frappe rien.
- **Évanoui en mode photo ou panneau ouvert** : `receive_fainted` ferme
  d'abord le mode photo (`CameraRig.leave_photo`, la photo en cours
  d'enregistrement finit d'abord, comme pour P), la roue des émotes, le sac,
  le carnet, la carte et le panneau de base, puis montre la carte de texte
  (sinon elle serait masquée avec l'interface). Testé (§16, étape 2).
- **Accessibilité de la visée** : la bête visée est **nommée** par l'aide
  (« Daguet moussu — {interact} : approcher la main », touche par `KeyLabels.fill`) ; l'éclaircissement n'est
  qu'un plus. Aucun état d'une bête ne se lit par la couleur seule (§3.4).
- **Triche** : le client n'envoie que des intentions (id, génération, sa
  position bridée comme toutes les autres). Le serveur vérifie la portée
  depuis l'œil **sans ligne de vue** (comme `request_break`) : un client
  modifié peut caresser à travers une vitre à portée de main ; accepté (un
  présent par bête, par joueur et par jour, et frapper ne rapporte rien).
  La vitesse « calme » est tirée des positions du client : un client modifié
  peut paraître calme ; accepté pour la même raison.

## 6. Objets qui ne sont pas des blocs (option A, « la ceinture »)

### 6.1 Registre : `core/items.gd` et `content/waystone/items.json`

```json
{
  "version": 1,
  "items": {
    "waystone:berries": {"name": "Baies", "kind": "food", "food": 1, "icon": {"shape": "waystone:berries", "color": "#7a2a4a"}},
    "waystone:mushroom": {"name": "Champignons des mares", "kind": "food", "food": 1, "icon": {"shape": "waystone:mushroom"}},
    "waystone:seeds": {"name": "Graines d'herbes", "kind": "material", "icon": {"shape": "waystone:seeds"}},
    "waystone:egg": {"name": "Œuf", "kind": "food", "food": 1, "icon": {"shape": "waystone:egg", "color": "#efe6d2"}},
    "waystone:baked_egg": {"name": "Œuf cuit", "kind": "food", "food": 3, "icon": {"shape": "waystone:baked_egg"}},
    "waystone:berry_tart": {"name": "Tourte aux baies", "kind": "food", "food": 6, "icon": {"shape": "waystone:tart"}},
    "waystone:seed_cake": {"name": "Galette de graines", "kind": "food", "food": 3, "icon": {"shape": "waystone:cake"}},
    "waystone:shed_antler": {"name": "Bois de mue", "kind": "material", "icon": {"shape": "waystone:antler"}},
    "waystone:feather": {"name": "Plume", "kind": "material", "icon": {"shape": "waystone:feather"}},
    "waystone:fleece": {"name": "Toison", "kind": "material", "icon": {"shape": "waystone:fleece"}},
    "waystone:crab_shell": {"name": "Mue de crabe", "kind": "material", "icon": {"shape": "waystone:shell"}},
    "waystone:axe": {"name": "Hache", "kind": "tool", "max": 1, "tool": {"family": "waystone:wood", "effect": "waystone:column", "extra": 5}, "icon": {"shape": "waystone:axe"}},
    "waystone:pickaxe": {"name": "Pioche", "kind": "tool", "max": 1, "tool": {"family": "waystone:stone", "effect": "waystone:behind", "extra": 1}, "icon": {"shape": "waystone:pickaxe"}}
  }
}
```

- `Items.parse(text)` (pur, testé), `registry()` (figé), `is_known`, `def`,
  `display_name`, `kind`, `food_value`, `tool_of`, `max_of`, `keys()`.
  Effet d'outil inconnu : aucun effet, `push_warning`.
- `Items.best_food(inventory, appetite) -> String` (pur, testé) : la
  nourriture qui comble le mieux le creux **sans gaspiller** (la plus grande
  valeur ≤ creux ; sinon la plus petite), pour ne pas manger une tourte quand
  une baie suffit.
- Une « entrée » d'inventaire ou de recette est **un id de bloc (`int`) ou une
  clé d'objet (`String`)** : aides `Items.entry_name(e)`,
  `Items.entry_save_key(e)`, `Items.entry_of_saved(v)` (id, clé, ou `null`),
  `Items.same_entry(a, b)` (jamais `==` entre un id et une clé). Aucune clé
  d'objet n'est une clé de bloc (test).

### 6.2 Inventaire (`core/inventory.gd`)

- `_items` (clé → nombre) à côté de `_counts` (blocs) et `_unknown`.
- `get_item`, `has_item`, `can_add_item` (objet connu, nombre ≤
  `min(STACK_MAX, max)`), `add_item`, `remove_item` ; et par entrée :
  `count_of(e)`, `can_add_entry`, `add_entry`, `remove_entry`.
- `to_save()` : un seul dictionnaire, blocs **et** objets par clé texte, plus
  les inconnus intacts.
- `to_network()` : blocs par `"<id>"` (inchangé), objets par `"<clé>"`.
- `load_dict` : entier → bloc ; texte → clé de bloc, sinon objet connu, sinon
  `_unknown`. `is_empty()` compte les objets.

### 6.3 Recettes et postes par clé (`core/recipes.gd`)

- `in` : clés entières (blocs) ou textes (objets) ; `out` : bloc ou objet.
- `station` devient une **clé texte** : `""`, `"bench"` (établi ou totem,
  l'ancien `true`), `"fire"` (feu de camp). `Recipes.STATIONS = {"bench":
  [WORKBENCH, TOTEM], "fire": [CAMPFIRE]}` (un pack ajoutera ses postes par
  clé) ; `station_near(edits, eye, station)` (un feu de camp éclaire, il est
  donc toujours posé, donc dans `ChunkEdits`). Refus « il faut être près d'un
  feu de camp ». Lus aujourd'hui en booléen : `game_server.gd` l. 873,
  `bag_panel.gd` l. 402, `journal_panel.gd` l. 931, tests l. 5484-5486 et
  l. 6830 (mis à jour à l'étape 5).
- Outil déjà possédé (`max` atteint) : refus « tu as déjà une hache »
  (préfixe expliqué existant).
- `request_craft(key, times, player_pos)` **ne change pas de signature**.
- Carnet : `Journal.is_material(e)` accepte une entrée : un objet `material` ou
  `food` qu'aucune recette ne produit est une matière (baies, champignons,
  graines, œuf, bois de mue, plume, toison, mue de crabe) ; le reste passe par
  le savoir-faire de sa recette. `recipes_using(e)` et `recipe_hint` suivent.

| Clé | Ingrédients | Résultat | Poste | Étape |
|---|---|---|---|---|
| `baked_egg` | 1 Œuf | 1 Œuf cuit | `fire` | 5 |
| `berry_tart` | 4 Baies, 1 Œuf | 1 Tourte aux baies | `fire` | 5 |
| `seed_cake` | 4 Graines d'herbes | 1 Galette de graines | `fire` | 5 |
| `feather_cushion` | 4 Plumes, 1 Planches | 2 Coussins de plumes | `bench` | 6 |
| `felt` | 2 Toisons | 2 Feutres | `bench` | 6 |
| `shell_mosaic` | 2 Mues de crabe, 2 Pierres taillées | 4 Mosaïques de nacre | `bench` | 6 |
| `axe` | 2 Planches, 1 Pierre taillée, 1 Bois de mue | 1 Hache | `bench` | 10 |
| `pickaxe` | 2 Planches, 2 Pierres taillées, 1 Bois de mue | 1 Pioche | `bench` | 10 |

### 6.4 Sac et icônes

- `BagPanel` : `item_ids()` renommé **`block_ids()`** (le mot « objet » désigne
  désormais autre chose) ; nouvelle section **« Provisions et trouvailles »**
  (avec le nombre), puis « Outils » ; bouton **« Manger »** sur la nourriture
  **en *Voyage* seulement** ; en *Balade*, une note : « Dans ce monde, on n'a
  pas besoin de manger. Les bêtes, elles, aiment bien. » ; recettes à ingrédients mêlés,
  poste vérifié pour chaque recette.
- `client/item_icons.gd` : icônes dessinées par du code à partir de
  `icon.shape` (une petite liste de formes, `WS.ITEM_ICON_SHAPES`) et des
  couleurs ; forme inconnue (pack) : une bourse générique. Aucune image
  obligatoire.
- Notifications « + 2 Baies » : celles des blocs, avec le nom de l'objet.

### 6.5 Glanage : le réglage `glean` des blocs

- Réglage générique de `Blocks.DEFS` (jamais « si c'est le feuillage ») :
  `"glean": {"item": "waystone:berries", "per_mille": 120}` sur `LEAVES` ;
  `MUD` → champignons, 200 ‰ ; `GRASS` → graines, 150 ‰.
- `core/glean.gd` (pur) : `item_at(world_seed, block_id, pos) -> String`, par
  `hash2` sur `derive_seed(seed, WS.GLEAN_SALT)` (**14**) et les coordonnées
  entières.
- **Blocs d'origine seulement** : aucune entrée dans `ChunkEdits` à cette
  position **avant** le cassage (`get_raw_block(pos) < 0`). Un bloc **d'un
  autre id** posé là ne donne rien.
- **Correction de la critique : cela ne suffit pas.** `ChunkEdits.set_block`
  **efface** l'entrée quand on repose le bloc d'origine à sa place
  (`block_id == natural_id`) : casser un feuillage qui donne une baie, le
  reposer, le recasser… redonnerait la même baie **à l'infini** (le tirage
  ne dépend que de la position). Deux gardes, sans fichier nouveau dans le
  monde :
  1. **mémoire du serveur** : positions glanées (`Vector3i` → jour), en
     mémoire seulement, élaguées au changement de jour ; une position déjà
     glanée **ce jour-là** ne donne plus rien, quel que soit le joueur ;
  2. **plafond par joueur et par jour** : `GLEAN_DAILY_MAX` (24) objets glanés
     par jour de jeu, compteur `glean` (`{"day", "n"}`) dans
     `players/<clé>.json` (ajouté à `KNOWN_KEYS`, écrit avec l'inventaire),
     pour qu'un redémarrage (qui vide la mémoire 1) ne rende pas la ferme
     possible. Plafond atteint : rien, sans message (le glanage reste une
     surprise, jamais un compteur à l'écran).
  Le tirage reste une fonction pure de la seed et de la position ; seul le
  droit d'en profiter est mémorisé. Le jalon 9 garde `glean` dans `_extra`.
- Dans `handle_break`, après un cassage accepté : l'objet entre dans le sac
  s'il y a de la place (sinon rien, sans refus).
- Carnet : le premier de chaque objet est une matière. Ce n'est pas de la
  génération : `WORLDGEN_VERSION` ne change pas.

### 6.6 Nouveaux blocs (ids 27 à 29, à la fin, dans `PLACEABLE`)

| Id | Clé | Nom | Réglages |
|---|---|---|---|
| 27 | `feather_cushion` | Coussin de plumes | ivoire, cadre lin, `look: crafted`, **`cushion: 1.0`** |
| 28 | `felt` | Feutre | gris laine chaud, `look: crafted`, `cushion: 0.5` |
| 29 | `shell_mosaic` | Mosaïque de nacre | nacre irisée en motif (dessiné dans les **deux** atlas) |

Réglage **`cushion`** (0 à 1, part des dégâts d'une chute amortie, §7.2) :
aussi `0.5` sur `LEAVES` et `SNOW` (dès l'étape 2). Réglage **`family`**
(outils, étape 10, §8) : `waystone:wood` sur `LOG`, `waystone:stone` sur
`STONE` et `COAL_ORE`. Jamais un « si c'est le coussin » dans le code.
Ids < 1 024 ; un jeu du jalon 9 les voit en caisses fantômes, ids gardés.

### 6.7 Ce qui ne change pas

La barre, le bloc tenu, `request_hold`, `request_set_hotbar`, `network_state`,
`RemotePlayer.is_valid_held`, les bras (sauf deux gestes nouveaux et l'outil
montré pendant le geste, §8). Les objets n'entrent jamais dans la barre à ce
jalon.

## 7. Le corps du Passeur (*Voyage*)

### 7.1 Règles

- `waystone:body` et `waystone:appetite` : faux en *Balade*, vrais en
  *Voyage*. `WorldRules.body_enabled()` = réglage vrai **et** pas de vol libre ;
  `appetite_enabled()` = réglage vrai **et** `body_enabled()`.
- Un monde *Voyage* créé au jalon 8 ou 9 reçoit le corps à sa réouverture (on
  stocke le préréglage). Un joueur dont le fichier n'a pas encore de `body`
  arrive plein, avec une carte de texte **une seule fois**
  (`world_info["body"]["new"]`) : « Ce monde est en Voyage : une chute fait
  mal, au pire tu t'évanouis et te réveilles chez toi ; et l'appétit vient en
  marchant. Tu ne perdras jamais rien. »
- **Qui ne veut pas de santé** : *Balade* (défaut, et tout monde sans règles
  ou d'un préréglage inconnu) n'a **aucun** corps, aucune jauge, aucun
  message, aucun champ `body` écrit. Un monde *Voyage* d'avant le jalon 10
  a été choisi pour « à pied et en radeau, sans vol libre » (texte du menu au
  jalon 9), pas pour la santé : voir la **question 11** (§20) ; recommandé,
  un choix unique proposé à l'hôte dans le menu, écrit comme réglage
  explicite (`overrides`, mécanisme existant et sauvegardé), jamais un
  changement de préréglage.

### 7.2 Forces et chutes (serveur, `core/body.gd`)

`Body` (`RefCounted`, ni nœud ni réseau) : `health` (entier, 0 à
`BODY_HEALTH_MAX` 10), `appetite` (réel, 0 à `BODY_APPETITE_MAX` 10, affiché en
crans), état de chute (`top`, `low`, `prev_y`, `prev_t`, position du plus bas),
accumulateurs, `_extra` (champs inconnus gardés). **Jamais sauvegardé à 0** :
relu à 0 ou mal formé, il vaut `BODY_FAINT_HEALTH` (6).

**Quels échantillons** (correction de la critique) : le corps n'est relevé
**que sur `report_position`**, à la fin de `handle_report_position`, **après
`set_raft_position`** (sinon `raft_id` a un rapport de retard), si
`body_enabled()`. Les positions jointes aux actions (`request_break`,
`request_place`, `request_tend_animal`…) passent toujours par
`_update_position` (portée, bride) mais **ne sont jamais des échantillons de
chute** : elles sont fiables, donc pas ordonnées avec `report_position` ;
une position plus ancienne arrivée après une plus récente ferait une fausse
« remontée » et couperait une chute en deux (ou, en l'air, ferait croire à
un appui). `report_position` est non fiable **ordonné** : un rapport plus
vieux que le dernier reçu est jeté par ENet.

**Après un repositionnement par le serveur** (entrée, H, évanouissement,
`unstick`) : `start_tracking` appelle `body.reset_fall()` **et** ouvre une
attente. Les rapports déjà en route depuis l'ancienne place arrivent encore
pendant un aller-retour ; la position du serveur fait alors quelques blocs
vers l'ancienne place (réserve de 60 blocs/s depuis zéro) et pourrait
« tomber » d'une hauteur à l'autre. Le corps **ignore les échantillons**
jusqu'au premier rapport à moins de `BODY_TELEPORT_ACK_DISTANCE` (2) du point
fixé par le serveur, ou pendant `BODY_TELEPORT_GRACE` (2 s) au plus. Testé :
réveil après évanouissement, puis trois rapports périmés de l'ancienne place
→ aucun cran perdu, aucun second évanouissement. (Correction de la relecture
de l'étape 2 : la distance se mesure sur la position **reçue**, pas sur celle
du serveur, que la bride n'avance que d'un pas vers l'ancienne place ; testé
par `handle_report_position`.)

À chaque échantillon retenu, `GameServer._support_at(p)` rend l'**appui** et
son amorti (0 à 1), ou « en l'air » :
- passager d'un radeau ou à sa barre : appui, amorti 0 (le pont est dur) ;
- eau aux pieds ou au corps : appui, amorti 1 (aucun dégât) ;
- **appui au sol** : un des **cinq points du pied** (centre et quatre coins à
  0,9 × `PLAYER_RADIUS`) à au plus `BODY_GROUND_EPSILON` (0,2) au-dessus de la
  face du haut d'un bloc plein ; amorti = le plus grand `cushion` de ces
  blocs ;
- **appui proche** (correction des relectures) : à au plus
  `BODY_NEAR_GROUND` (1,5) au-dessus d'un bloc plein **et** en descente à au
  plus `BODY_NEAR_GROUND_SPEED` (16 blocs/s) ; même amorti. Une chute qui
  blesse (≥ 9 blocs) arrive toujours plus vite que 16 blocs/s à 1,5 bloc du
  sol : cette règle ne raccourcit que des chutes sans effet ;
- sinon : en l'air.

Corrections de la relecture de l'étape 2 : une vitesse verticale inconnue
(deux rapports traités dans la même milliseconde) compte comme rapide, donc
sans appui proche ; un appui recouvert d'eau (cherché au travers de l'eau)
amortit tout ; l'appui se cherche à partir de `BODY_EDGE_SINK` (0,15) au-dessus
des pieds (posée sur une arête, la capsule du client descend jusqu'à ~0,1 sous
la face du bloc qui la porte).

`Body.on_sample(y, t, appui) -> crans perdus` :
1. **appui** : chute = `top − y`, puis `top = low = y` ;
2. en l'air et **remontée** (correction des relectures : `y > prev_y + 0,05`) :
   - montée de plus de `BODY_RESET_RISE` (4) depuis l'échantillon précédent :
     **repositionnement** (sauvetage du client sous `FALL_RESCUE_Y`, saut de
     position bridé) → `top = low = y`, aucun dégât ;
   - sinon : sans vol libre, on ne monte qu'en prenant appui ; la remontée
     **prouve un appui** au point le plus bas vu depuis `top` → chute = `top −
     low` (amorti lu sous la position de `low`), puis `top = low = y` ;
3. en l'air et en descente : `top = max(top, y)`, `low = min(low, y)` ;
4. dégâts = `floor(max(0, chute − BODY_FALL_SAFE) / BODY_FALL_BLOCKS_PER_POINT
   × (1 − amorti))`, avec **`BODY_FALL_SAFE` = 6** et
   **`BODY_FALL_BLOCKS_PER_POINT` = 3** (arrondi vers le bas).

| Chute | Crans perdus (sur 10) |
|---|---|
| saut (1,3), escalier, 8 blocs | 0 |
| 9 à 11 blocs | 1 |
| 12 blocs | 2 |
| 20 blocs | 4 |
| 30 blocs | 8 |
| ≥ 36 blocs (depuis plein) | 10 : évanouissement |
| n'importe laquelle dans l'eau ou sur un coussin de plumes | 0 |
| sur le feuillage, la neige, le feutre | la moitié, arrondie vers le bas |

Ce que la règle donne (simulé sur le modèle du client, 10 Hz, phases
aléatoires : `sim_chute4.py`, `sim_chute6.py` dans le dossier de travail du
plan) :
- dévaler une pente 1:1 en courant sans sauter : 4 blocs mesurés (6 réels au
  pire) → **rien** (sans la règle de la remontée : jusqu'à 15 blocs comptés) ;
- en sautant sans cesse : ~11 blocs **réels** par bond (on vole vraiment au-dessus
  de la pente), 2 bonds sur 30 blocs de descente → 2 crans : c'est une vraie
  chute, mesurée juste ;
- falaises de 10, 20, 30 et 40 blocs : mesurées à ±0,2 bloc.

Autres pièges traités :
- **positions perdues** (non fiables, 10 Hz) : le plus haut est un maximum sur
  ce qui arrive ; l'atterrissage est vu au premier appui reçu ou à la première
  remontée ;
- **sol différent chez le client** (bloc posé à l'instant) : le seuil de 6
  absorbe l'écart ;
- **repositionnement par le serveur** (entrée, H, évanouissement,
  téléportation) : `ServerPlayer.start_tracking` appelle `body.reset_fall()` ;
- **très longues chutes** (> ~82 blocs) : la position du serveur, bridée à
  60 blocs/s, arrive en retard ; la chute est vue plus tard, une seule fois ;
- **un client qui se tait** ou **modifié** (qui vole en *Voyage*) ne fait que
  s'éviter des chutes : accepté (rien ne tue, décidé).

**Régénération** : +1 cran de forces par `BODY_REGEN_SECONDS` (30 s) si
l'appétit n'est pas vide ; × `BODY_REST_REGEN_FACTOR` (3) près d'un feu de camp
ou de son totem (§7.5). `body_tick(delta)` tourne dans `_physics_process`
(calcul pur) ; le voisinage du feu est relu une fois par seconde.

### 7.3 Évanouissement

`GameServer._send_home(p) -> Vector3` : le cœur de `handle_go_home` sorti dans
une fonction (appartenance à la base, `home_position`, barre lâchée et
`receive_drive_status(0)`, position, `start_tracking`, `_end_emote`), **sans**
`receive_teleport`. `handle_go_home` = `_send_home` + `receive_teleport` +
geste du carnet : comportement inchangé, tests existants intacts.

`_faint(p)`, appelé quand les forces tombent à 0 :
1. `var home := _send_home(p)` ;
2. `receive_fainted(home: Vector3, base_name: String, where: Vector3)` au seul
   joueur, **à la place** de `receive_teleport` : chez lui, l'écran s'éteint
   **dans la même image** que le saut (aucune ancienne position n'est
   renvoyée), carte de texte pendant `BODY_FAINT_SCREEN_SECONDS` (2,5 s,
   commandes ignorées : affichage seul), puis retour de l'image en fondu (1 s) ;
3. forces à `BODY_FAINT_HEALTH` (6), appétit inchangé, chute oubliée ;
   `receive_body` ;
4. carnet : étape `first_faint` (une fois) ; une bête qui le suivait le lâche ;
5. **inventaire, barre, bloc tenu et carnet intacts** (test : `to_save()`
   identiques avant et après).

Texte : « Tu t'es évanoui… Tu te réveilles près du totem de « {base} ». Rien ne
manque dans ton sac. » (sans base : « … au point d'arrivée. »). Les autres
joueurs le voient seulement partir (comme un retour par H). Un barreur évanoui
lâche la barre, le radeau reste où il est. **Aucun coût caché** (pas d'heure
qui passe : en multijoueur, l'heure est à tous) : le seul prix est le chemin du
retour.

Cas à couvrir (tous testés, §16 étape 2) :
- **sans base**, base retirée ou invitation retirée pendant la partie :
  `_send_home` refait le contrôle d'appartenance de `handle_go_home` →
  point d'arrivée (`home_position(null)`) ;
- **invité** : réveil à la base dont il est membre (`home_base`), le texte
  nomme cette base ;
- **à plusieurs** : seul l'évanoui part ; ses passagers éventuels (s'il était
  à la barre) restent sur le radeau arrêté ; les autres le voient disparaître
  et réapparaître comme après H ; aucune annonce aux autres (« X s'est
  évanoui » serait une mise en scène de la blessure, contraire au ton) ;
- **sur le radeau** : la chute se mesure jusqu'au pont (amorti 0) ; un
  barreur lâche la barre (`receive_drive_status(0)`). Le radeau reste au pied
  de la falaise, près du repère de la carte, et **son propriétaire peut
  toujours l'appeler** (B, `vehicles.summon` le déplace d'où qu'il soit) :
  rien n'est perdu ;
- **en mode photo, roue des émotes ou panneau ouvert** : fermés d'abord, puis
  la carte de texte (§5.6) ;
- **pendant une émote** : finie (`_end_emote`, dans `_send_home`) ;
- **rapports périmés** de l'ancienne place après le réveil : ignorés (§7.2),
  jamais un second évanouissement ;
- **terrain du point de réveil pas encore chargé** chez le client :
  `teleport` met déjà `waiting_for_terrain` ; la carte de texte couvre
  l'attente.

**Repère sur la carte** (affichage seul, client) : « Là où tu as perdu
connaissance », une empreinte en pointillé au point `where`, en mémoire
seulement ; effacée quand on y revient (à `FAINT_MARK_CLEAR_DISTANCE` 8) ou à
l'évanouissement suivant.

### 7.4 Appétit et nourriture (étape 7)

- −1 cran par `BODY_APPETITE_SECONDS` (300 s de jeu, joueur connecté) : un
  appétit plein dure ~50 minutes.
- **Ne blesse jamais** : à 0, les forces ne baissent pas.
- **Vide** : plus de régénération, et **plus de course** : le client désactive
  la course (il lit `receive_body`), le serveur ramène sa bride horizontale de
  *Voyage* à `BODY_HUNGRY_MAX_SPEED` (5,5). Message à l'entrée dans le vide :
  « Ton ventre est vide : tu ne cours plus, et la fatigue ne passe plus. ({eat} :
  manger) ». Repli prêt si la partie d'essai le trouve pénible :
  `BODY_HUNGRY_NO_SPRINT = false` (seulement plus de régénération).
- Bas (≤ `BODY_LOW_APPETITE` 2) : « Ton ventre gargouille. Mange quelque chose
  ({eat}). », une fois par passage sous le seuil.
- **Manger** : `request_eat(item_key: String)`, fiable. Contrôles : appétit
  actif (sinon muet : le client ne l'envoie jamais en *Balade*), objet connu et
  nourriture, dans le sac, appétit pas plein (« Ton ventre est plein. »), cadence
  `BODY_EAT_INTERVAL` (0,8 s). Effet : −1 objet, appétit + `food` (plafonné),
  `_send_inventory`, `receive_body`, `GESTURE_EAT` aux autres, `_end_emote`,
  savoir-faire `eat`.
- Touche `eat` (R) : `Items.best_food` choisit. Le sac permet de choisir.
- Valeurs : baies 1, champignons 1, œuf 1, œuf cuit 3, galette 3, tourte 6.

### 7.5 Repos au coin du feu (sacrifiable)

À moins de `BODY_REST_REACH` (4) d'un feu de camp ou d'un totem dont on est
membre, les forces reviennent 3 fois plus vite. **Ne dépend pas de l'émote
« S'asseoir »** (les émotes sont purement visuelles). Savoir-faire
`rest_by_fire` au premier cran regagné ainsi.

### 7.6 À l'écran (`client/body_gauges.gd`)

- Deux jauges de 10 crans au-dessus de la barre, à gauche : **Forces** (icône de
  souffle) et **Appétit** (icône de bol, étape 7). Cran plein = forme pleine,
  cran vide = contour seul : **jamais la couleur seule**.
- Visibles seulement si `body_enabled()` ; s'effacent après
  `BODY_GAUGES_HIDE_SECONDS` (5 s) quand tout est plein, reviennent au moindre
  changement.
- Blessure : la jauge pulse et un léger voile sombre passe sur les bords
  (0,4 s), sans flash ; « Tu t'es fait mal en tombant. ».
- Ligne des règles du HUD : « Voyage — sans vol libre · forces et appétit ».
- F3 : forces, appétit, hauteur de chute suivie (serveur, en solo).

## 8. Outils facultatifs, décidés par le serveur (étape 10)

Correction des relectures : la cadence côté client du plan technique donnait
« l'outil » à un client modifié et faisait d'une règle de jeu une affaire de
client. Ici, **l'effet est décidé par le serveur**, à partir de l'inventaire
du joueur, et la main nue n'est jamais ralentie.

- Hache et pioche : objets `tool`, `max: 1`, **jamais usés**, rangés dans le
  sac ; ils servent d'eux-mêmes (ceinture).
- Dans `handle_break`, après un cassage accepté d'un bloc **d'origine** (aucune
  entrée dans `ChunkEdits` avant le cassage) dont le réglage `family` est celui
  d'un outil du joueur :
  - **hache** (`waystone:column`) : les blocs d'origine du **même id** juste
    au-dessus, dans la même colonne, jusqu'à `extra` (5) : un tronc tombe d'un
    clic ;
  - **pioche** (`waystone:behind`) : le bloc d'origine du même id juste
    derrière, sur l'axe principal du regard (œil → centre du bloc), `extra` 1 :
    on creuse deux fois plus vite. Un bloc **à côté du joueur et à hauteur de
    son corps** (son centre entre les pieds et l'œil) se creuse toujours à
    plat : à moins de 0,6 bloc du mur, l'œil plonge vers le bloc du bas d'un
    tunnel, et l'axe principal prendrait le sol au lieu du bloc de derrière.
- Chaque bloc en plus repasse **les mêmes refus** que `handle_break` (refus
  communs, bloc inconnu, incassable, zone d'une pierre, base d'un autre, sac
  plein ; les contrôles de `handle_break` sont sortis dans une fonction). Le
  premier refus arrête la série, **sans message** de plus.
- Les blocs posés par des joueurs ne sont **jamais** concernés : l'outil ne
  gêne pas la construction. Seule exception, voulue et sans gain : un bloc
  reposé **à l'identique à sa place d'origine** redevient « d'origine »
  (`ChunkEdits.set_block` efface l'entrée, §6.5) ; la hache peut donc
  reprendre un tronc qu'on a remis où il était. Rien n'est gagné (chaque bloc
  cassé rend le bloc qu'il était) ; les tests le disent ainsi plutôt que
  « jamais un bloc posé ».
- **Aucun RPC nouveau** : le client prédit seulement son bloc ; les autres
  arrivent par `_set_block` (diffusion habituelle). Le glanage ne s'applique
  qu'au bloc visé.
- Les bras en première personne montrent l'outil pendant le geste (client
  seul, d'après le sac). Les autres voient le geste habituel (l'outil en main
  chez les autres viendra avec l'équipement porté, jalon 11).
- Carnet : savoir-faire des recettes `axe` et `pickaxe`.

## 9. Carnet : l'onglet « Bêtes »

- `Journal.BETES := "betes"`, ajoutée **à la fin** de `CATEGORIES`. Une version
  plus ancienne la garde (`_unknown_categories`).
- **Entrée** par clé d'espèce (`day`, `at` [x, z], `region`), notée quand le
  joueur passe à moins de `ANIMAL_SEEN_DISTANCE` (12) d'une bête éveillée de
  l'espèce. Relevé dans `JournalKeeper._sample_region` (1 Hz) par
  `animal_keeper.player_sampled(p)` : cellules de 16 autour du joueur
  seulement. Vaut aussi depuis un radeau (marsouin).
- « Vue d'abord par… » : `save.discoveries` (comme les contrées), message
  `receive_discovery` avant `receive_journal_entry`.
- **Faits** (repris du plan joueur) : `Journal.note_fact(cat, key, fact, day)
  -> bool` écrit `entry["facts"][fact] = day`, une seule fois ;
  `JournalKeeper.note_fact` envoie **`receive_journal_fact(cat, key, fact,
  day)`** (et note l'entrée d'abord si elle manque). Faits : `close` (calme à
  moins de `ANIMAL_CLOSE_DISTANCE` 3 d'une bête qui ne fuit pas), `petted`,
  `gift`, `watched` (`ANIMAL_WATCH_SECONDS` 20 s calme à moins de 16, relevé
  1 Hz, sacrifiable), `fed` (étape 11). Les faits arrivent aussi dans
  `world_info["journal"]` (dans l'entrée). Un onglet vivant, **sans compteur**.
- `carnet.json`, section `betes` : `name` (le même qu'`animals.json`, testé),
  `text`, `hint`, `log`, une ligne par fait (`text_close`, `text_petted`,
  `text_gift`, `text_watched`, `text_fed`), `gift_log`, `empty_log`,
  `shoo_log`, `where`. Exemples :
  - Daguet moussu : « Un jeune cerf aux bois couverts de mousse. Il fuit au
    moindre pas pressé ; approché au pas, il continue de brouter. » Indice :
    « Sous les grands arbres, va lentement. »
  - Rainette luisante : « Une petite grenouille des mares, qui s'allume à la
    tombée du jour. Elle se laisse caresser. » Indice : « Dans les marais,
    quelque chose luit la nuit. »
  - Marsouin : « Il suit les radeaux et saute à côté, puis s'en va. » Indice :
    « Au large, quelqu'un aime la compagnie des radeaux. »
- Savoir-faire : `tend_animal`, `shoo_animal`, `eat`, `rest_by_fire`,
  `feed_animal`, plus les recettes. Étapes : `first_faint`, `all_animals` (toutes
  les espèces `waystone:` du registre, **comptées dans le registre et non
  figées à 8** : si le marsouin est sacrifié, 7 suffisent ; jamais celles d'un
  pack), `animal_follows`.
- Piste `waystone:piste.animal` : « Approche une bête au pas, puis tends la main
  ({interact}). », faite par `{cat: savoir_faire, key: waystone:tend_animal}`,
  placée avant `waystone:piste.journal` (qui reste la dernière).
- Onglet : `enum Tab { REGIONS, MATERIALS, SKILLS, STONES, BEASTS, TRAVELS }`,
  « Bêtes » avant « Voyages » (qui reste le bilan), couleur `waystone:mousse`.
- Page : pour chaque espèce vue, sa silhouette (`client/animals/animal_icons.gd`,
  d'après l'archétype et les couleurs), son nom, son texte, « Où : en forêt »,
  le mot du tempérament une fois le fait `close` noté (« Craintif : approche-le
  au pas. »), son présent (« Il laisse parfois : Bois de mue. » ou « Il se
  laisse caresser. »), ses faits, « Vue d'abord par … le jour … ». Puis les
  pages au crayon, avec leur indice, pour les espèces des contrées déjà au
  carnet ; enfin une seule ligne s'il en manque : « D'autres bêtes vivent
  ailleurs. » En bas de l'onglet : « Frapper ({break_block}) fait fuir une
  bête ; elle se méfiera de toi. » **Aucun compte, aucun x/y.**
- Espèce d'un pack absent : entrée gardée, pas montrée.

## 10. Affichage client : récapitulatif

| Fichier | Rôle |
|---|---|
| `client/animals/animal_field.gd` | reçoit les instantanés, tient `{id réseau: AnimalView}`, lisse, efface les bêtes sans état, visée (`ray_hit`), compte pour F3 |
| `client/animals/animal_view.gd` | une bête proche : pivots, passage près / loin, ombre selon la distance, notificateur d'écran ; boîtes du style *blocs* jusqu'à l'étape 8 |
| `client/animals/animal_far.gd` | un `MultiMeshInstance3D` par espèce pour les bêtes lointaines |
| `client/animals/animal_mesh.gd` | maillages purs par archétype et par style, en cache |
| `client/animals/animal_motion.gd` | poses pures |
| `client/animals/animal_puff.gd` | bouffée de poils ou de plumes (quelques quads, valable en Compatibility) |
| `client/animals/animal_icons.gd` | silhouettes pour le carnet |
| `client/item_icons.gd` | icônes des objets |
| `client/body_gauges.gd` | jauges Forces et Appétit, voile de blessure, carte d'évanouissement |
| `client/map_view.gd` | repère de l'évanouissement |

Nouvelles clés de `WS.QUALITY_PRESETS` (et de `QUALITY_KEYS`), ordonnées en coût
et testées comme les autres :

| Clé | Basse | Moyenne | Haute |
|---|---|---|---|
| `animal_distance` (dessinées jusqu'à) | 56 | 80 | 96 |
| `animal_lod_distance` (au-delà : une pièce, `MultiMesh`) | 16 | 24 | 32 |
| `animal_shadow_distance` | 0 | 16 | 24 |
| `animal_near_max` (bêtes animées pleinement) | 8 | 16 | 24 |

`ANIMAL_SEND_RADIUS` (112 = 96 + `PHOTO_MAX_DISTANCE`, §2.4) reste plus grand
que la plus grande `animal_distance` augmentée de `PHOTO_MAX_DISTANCE`, et `ANIMAL_WELCOME_MAX` + `ANIMAL_WELCOME_LEASH` (54) plus
petit que la plus petite (tests). Carte : pas de bêtes (question 9).

## 11. Règles du monde

| Clé | *Balade* | *Voyage* | Accesseur |
|---|---|---|---|
| `waystone:free_flight` | vrai | faux | `free_flight()` |
| `waystone:waystones` | vrai | vrai | `waystones_enabled()` |
| `waystone:offering_range` | [4, 6] | [5, 8] | `offering_range()` |
| `waystone:body` (nouveau, étape 2) | faux | vrai | `body_enabled()` (et pas de vol libre) |
| `waystone:animals` (nouveau, sans interface, étape 3) | vrai | vrai | `animals_enabled()` |
| `waystone:appetite` (nouveau, étape 7) | faux | vrai | `appetite_enabled()` (et corps actif) |
| `waystone:hunting` | réservée sans code (comme `waystone_travel`) | | |

- Valeur mal typée : celle du préréglage (comme `waystones_enabled`).
- `to_network()` envoie les clés nouvelles ; **les deux tests qui le comparent
  à l'identique (l. 5229, l. 11098) sont mis à jour** à chaque étape qui en
  ajoute une.
- `summary()` : *Balade* inchangé ; *Voyage* « sans vol libre · forces »
  (étape 2), puis « sans vol libre · forces et appétit » (étape 7) ; tests
  l. 5203 et l. 7530 mis à jour.
- Menu (`scenes/main.gd` / `main.tscn`), carte *Voyage* : « Le voyage compte :
  à pied et en radeau, sans vol libre. Une chute fait mal mais ne tue jamais :
  on s'évanouit et on se réveille chez soi, le sac au complet. L'appétit vient
  en marchant. »
- `summary()` suit les valeurs résolues, pas le nom du préréglage : un
  *Voyage* dont le corps est coupé par un réglage explicite (question 11)
  reste « sans vol libre ».
- `waystone:animals` faux (réglage explicite) : aucun troupeau, aucun
  instantané, onglet vide. **C'est le défaut des tests d'intégration**.
  **Correction de la critique** : le préréglage n'est appliqué qu'à la
  **création** d'un monde (`WorldSave.load_or_create`, test l. 5307), et
  `TEST_WORLD` existe déjà quand la plupart des `_start_game()` tournent ; un
  réglage passé « à la création » serait donc ignoré. On ajoute des
  **réglages de session** : `WorldRules.session_overrides` (priment sur
  `overrides` et sur le préréglage, **jamais écrits** : absents de
  `to_dict()`, donc jamais dans `world.json`), posés à **chaque démarrage**
  par `GameServer.start(nom, seed, préréglage, session_overrides := {})`.
  `Session.start_solo(nom, seed, préréglage, session_overrides := {})` les
  transmet (`scenes/game.gd` l. 103). `_start_game(beasts := false)` et
  `_start_server_only(preset, beasts := false)` passent
  `{"waystone:animals": false}` sauf si on leur demande des bêtes. Les 13
  appels existants de `_start_game()` et ceux de `_start_server_only` ne
  changent pas et tournent sans bêtes. `to_network()` envoie les valeurs
  résolues (session comprise) : le client applique ce que le serveur a
  décidé. Testé : un monde existant démarré avec la session « sans bêtes »
  n'en a pas, et son `world.json` relu n'a aucune trace de ce réglage.

## 12. Sauvegardes et compatibilité

| Fichier | Ce qui change |
|---|---|
| `players/<clé>.json` | clés **`body`** (`{"health", "appetite"}` + inconnus, jamais `health` 0), **`animal_gifts`** (clé de bête → `{day, species}`) et **`glean`** (`{day, n}`, plafond du glanage, §6.5) **ajoutées à `KNOWN_KEYS`** ; objets dans `inventory` (même dictionnaire, par clé) ; catégorie `betes` (et ses `facts`) dans `journal` |
| `world.json` | rien de nouveau (règles par préréglage ; « vue d'abord par » dans `discoveries`) ; si la question 11 est retenue : la clé `waystone:body` dans `rules.overrides` (mécanisme existant) et un drapeau `body_offered` (ajouté à `WorldSave.KNOWN_KEYS`) ; les réglages de session des tests n'y sont **jamais** écrits |
| dossier du monde | **aucun fichier nouveau** (aucun fichier de bêtes) |

- `body` écrit seulement si `body_enabled()` ou s'il était déjà là (gardé tel
  quel même si la règle est fausse : un réglage changé à la main ne perd rien).
- `animal_gifts` : entrées de plus de `ANIMAL_GIFT_MEMORY_DAYS` (16) retirées à
  l'écriture ; clés inconnues (troupeau d'un pack absent) gardées jusque-là.
- Le présent et l'inventaire sont dans le même fichier : après un arrêt
  brutal, **ni présent perdu ni présent doublé** (au pire, les deux reviennent
  à la dernière sauvegarde automatique, ensemble).

Matrice de compatibilité :

| Situation | Résultat |
|---|---|
| Monde du jalon 9 en *Balade*, ouvert au jalon 10 | troupeaux proposés à chaque réveil, hors bases, zones de pierres, garde du départ et constructions ; relief, empreinte et `WORLDGEN_VERSION` inchangés ; aucun fichier nouveau ; aucun corps |
| Monde du jalon 9 en *Voyage* | idem ; forces et appétit pleins à l'entrée, carte d'annonce une fois par joueur ; si la question 11 est retenue, l'hôte a d'abord choisi dans le menu (garder le corps, ou *Voyage* sans forces ni appétit) |
| Monde du jalon 9 avec une base près du départ | le troupeau d'accueil prend la candidate suivante de l'anneau, sinon le repli à 96 ; il peut ne pas être visible dès l'arrivée (critère 1 : monde neuf seulement) |
| `bases.json` illisible | aucun troupeau réveillé pour la partie (zones inconnues), rien d'écrit ; tout revient une fois le fichier réparé |
| `waystones.json` illisible, pose reportée | troupeaux vivants ; aucune ancre près d'un bloc de pierre ; rien d'écrit |
| Feuillage glané, reposé, recassé | rien de plus le même jour (mémoire du serveur) ; plafond par joueur et par jour même après un redémarrage |
| Monde du jalon 10 rouvert par un jalon 9 | objets gardés dans `_unknown` (invisibles, réécrits) ; `body`, `animal_gifts` et `glean` dans `_extra` (réécrits) ; catégorie `betes` gardée (carnet et `discoveries`) ; blocs 27 à 29 montrés en bloc inconnu et gardés ; `body_offered` dans `world.json` gardé (`_extra`) ; règles `waystone:body`, `animals`, `appetite` inconnues du jalon 9 : gardées dans `overrides` (inconnues), sans effet chez lui |
| Espèce d'un pack absent | ses cellules reviennent aux espèces du jeu de base (rien n'était sauvegardé) ; mémoire de présents gardée 16 jours ; entrée du carnet gardée, pas montrée ; objet gardé dans `_unknown` |
| Registre plus récent (une espèce de plus, une densité changée) | seules les cellules que l'espèce gagne ou perd changent ; l'ordre du fichier ne compte pas |
| Arrêt brutal | présent et inventaire cohérents (même fichier) ; méfiance et chasse oubliées (les bêtes pardonnent) |
| Sauvegarde pendant un évanouissement | impossible à voir : le retour est immédiat ; forces sauvegardées (6) |

## 13. Réseau : récapitulatif

| Message | Sens | Fiabilité | Étape | Protocole |
|---|---|---|---|---|
| aucun (données et emplacements purs) | — | — | 1 | 20 |
| règle `waystone:body` dans `rules` ; `world_info["body"]` (`{health, appetite, new}`, `null` sans corps) ; `receive_body(state: Dictionary)` ; `receive_fainted(home: Vector3, base_name: String, where: Vector3)` | serveur → client | fiable | 2 | **21** |
| règle `waystone:animals` dans `rules` | serveur → client | fiable | 3 | **22** |
| `world_info["animals"] = {"enabled", "species": [clés]}` ; `receive_animals_state(data: PackedByteArray)` | serveur → client | non fiable ordonné | 4 | **23** |
| objets par clé dans `receive_inventory` et `world_info["inventory"]` ; recettes à poste par clé et à sortie objet | serveur → client | fiable | 5 | **24** |
| `request_tend_animal(net_id: int, generation: int, player_pos: Vector3)`, `request_hit_animal(…)` ; geste 3 (`GESTURE_TEND`) ; blocs 27 à 29 | client → serveur, et gestes | fiable (demandes) | 6 | **25** |
| règle `waystone:appetite` ; `appetite` dans `receive_body` ; `request_eat(item_key: String)` ; geste 4 (`GESTURE_EAT`) | les deux | fiable | 7 | **26** |
| aucun (rendu client) | — | — | 8 | 26 |
| catégorie `betes` (`world_info["journal"]`, `receive_journal_entry`, `receive_discovery`) ; `receive_journal_fact(cat: String, key: String, fact: String, day: int)` | serveur → client | fiable | 9 | **27** |
| objets `axe` et `pickaxe`, recettes (aucun RPC changé : le registre partagé change) | — | — | 10 | **28** |
| drapeau « te suit » de l'instantané ; nourrir par `request_tend_animal` | — | — | 11 (facultative) | **29** |
| aucun (documentation) | — | — | 12 | 29 (28 sans l'étape 11) |

- `request_hello`, `receive_hello` et `request_join` gardent leur signature ;
  rien n'est ajouté à leurs dictionnaires dans ce jalon. `report_position` ne
  change pas.
- Si la valeur courante a bougé entre-temps, on repart de la valeur courante +
  1. Tests de version en « au moins ».
- `receive_body` : `{"health", "appetite", "cause"}` (`cause` ∈ `""`, `fall`,
  `regen`, `eat`, `faint`, `join`), envoyé **seulement au joueur concerné et
  seulement quand un cran change**.
- Aucun message de bête n'est fiable côté serveur → client.
- `receive_animals_state` sur son **canal** (`WS.ANIMAL_CHANNEL`, §2.4) ; les
  autres messages gardent le canal 0.
- Le client n'envoie que des **intentions** : `request_tend_animal`,
  `request_hit_animal`, `request_eat` (et, inchangés, `report_position` et
  les demandes de blocs) ; jamais une position de bête, un dégât, un état du
  corps ni un objet glané. `report_position` ne gagne aucun champ.
- Une demande de bête reçue pour un `net_id` recyclé (génération différente)
  ou d'un joueur absent du gardien : ignorée sans message.

## 14. Constantes `WS` (commentaires en français)

| Usage | Constantes |
|---|---|
| Règles | `RULE_BODY`, `RULE_ANIMALS`, `RULE_APPETITE`, `RULE_HUNTING` (réservée) et leurs valeurs dans `RULES_PRESETS` |
| Emplacements | `ANIMAL_SALT` (13), `ANIMAL_CELL`, `ANIMAL_CELL_MARGIN`, `ANIMAL_EDGE_MARGIN`, `ANIMAL_SITE_TRIES`, `ANIMAL_MAX_SLOPE`, `ANIMAL_SPAWN_CLEARANCE`, `ANIMAL_SPAWN_KEEP_OUT`, `ANIMAL_WELCOME_MIN`, `ANIMAL_WELCOME_MAX`, `ANIMAL_WELCOME_LEASH`, `ANIMAL_CLEAR_RADIUS`, `ANIMAL_RADIUS_DEFAULT` |
| Simulation | `ANIMAL_STEP_RATE`, `ANIMAL_THINK_INTERVAL`, `ANIMAL_MAX_STEP_UP`, `ANIMAL_MAX_DROP`, `ANIMAL_SWIM_MIN_DEPTH`, `ANIMAL_WADE_MAX_DEPTH`, `ANIMAL_FLEE_LEASH_FACTOR`, `ANIMAL_FLEE_SECONDS`, `ANIMAL_WARY_SECONDS`, `ANIMAL_SHOO_DISTANCE`, `ANIMAL_ALARM_SPREAD`, `ANIMAL_CALM_SPEED`, `ANIMAL_TEMPERS`, `ANIMAL_TEMPER_DEFAULT`, `ANIMAL_GROUND_PROBE`, `ANIMAL_GROUND_CACHE_MAX`, `ANIMAL_GROUND_NEW_PER_FRAME`, `ANIMAL_UNSTICK_RADIUS` |
| Réveil | `ANIMAL_WAKE_RADIUS`, `ANIMAL_SLEEP_RADIUS`, `ANIMAL_WAKE_INTERVAL`, `ANIMAL_AWAKE_MAX` |
| Réseau | `ANIMAL_SYNC_RATE`, `ANIMAL_SEND_RADIUS`, `ANIMAL_SNAPSHOT_MAX`, `ANIMAL_SNAPSHOT_HEADER_BYTES`, `ANIMAL_SNAPSHOT_ENTRY_BYTES`, `ANIMAL_POS_SCALE`, `ANIMAL_Y_SCALE`, `ANIMAL_SPECIES_MAX`, `ANIMAL_STALE_SECONDS`, `ANIMAL_EVENT_HOLD`, `ANIMAL_SMOOTHING`, `ANIMAL_SNAP_DISTANCE`, `ANIMAL_CHANNEL` |
| Actions | `ANIMAL_REACH_TOLERANCE`, `ANIMAL_HIT_INTERVAL`, `ANIMAL_TEND_INTERVAL`, `ANIMAL_HITS_TO_CHASE`, `ANIMAL_HIT_MEMORY`, `ANIMAL_EMPTY_NOTE_SECONDS`, `ANIMAL_GIFT_MEMORY_DAYS`, `ANIMAL_FOLLOW_SECONDS`, `ANIMAL_FOLLOW_GAP`, `ANIMAL_FOLLOW_MAX`, `ANIMAL_FOLLOW_NOTED`, `GESTURE_TEND`, `GESTURE_EAT` (ajoutés à `GESTURES`) |
| Carnet | `ANIMAL_SEEN_DISTANCE`, `ANIMAL_CLOSE_DISTANCE`, `ANIMAL_WATCH_SECONDS`, `ANIMAL_WATCH_DISTANCE` |
| Affichage | `ANIMAL_TRIANGLES_MAX`, `ANIMAL_FAR_TRIANGLES_MAX`, `ANIMAL_PARTS_MAX`, `ANIMAL_BOX_PARTS_MAX`, `ANIMAL_FAR_UPDATE_RATE` ; `animal_distance`, `animal_lod_distance`, `animal_shadow_distance`, `animal_near_max` dans `QUALITY_KEYS` et `QUALITY_PRESETS` ; `FAINT_MARK_CLEAR_DISTANCE` |
| Corps | `BODY_HEALTH_MAX`, `BODY_APPETITE_MAX`, `BODY_FALL_SAFE`, `BODY_FALL_BLOCKS_PER_POINT`, `BODY_GROUND_EPSILON`, `BODY_EDGE_SINK`, `BODY_NEAR_GROUND`, `BODY_NEAR_GROUND_SPEED`, `BODY_RESET_RISE`, `BODY_REGEN_SECONDS`, `BODY_REST_REGEN_FACTOR`, `BODY_REST_REACH`, `BODY_APPETITE_SECONDS`, `BODY_LOW_APPETITE`, `BODY_HUNGRY_MAX_SPEED`, `BODY_HUNGRY_NO_SPRINT`, `BODY_FAINT_HEALTH`, `BODY_FAINT_SCREEN_SECONDS`, `BODY_EAT_INTERVAL`, `BODY_GAUGES_HIDE_SECONDS`, `BODY_TELEPORT_ACK_DISTANCE`, `BODY_TELEPORT_GRACE` |
| Objets | `GLEAN_SALT` (14), `GLEAN_DAILY_MAX` ; `ITEM_ICON_SHAPES` |

## 15. Performances

| Poste | Coût attendu | Parade, mesure |
|---|---|---|
| Proposition d'une cellule | ≤ 4 ancres × (1 `column()` + sonde 3 × 3) ; à chaque réveil d'une cellule | négligeable ; `tools/herd_sites_check.gd` (50 seeds) |
| Cache du sol | 1 `column()` par colonne nouvelle, ≤ 48 par image | plafond `ANIMAL_GROUND_CACHE_MAX`, libéré au sommeil ; banc |
| Décisions et mouvement | 160 bêtes : ~5 décisions et 160 pas courts par image | **banc `tools/animal_bench.gd` : moyenne ≤ 1 ms, 95e centile ≤ 3 ms** (8 joueurs synthétiques) ; refait sur le Mac ; replis : plafond 96, décision à 1 Hz |
| Grille des bêtes | mise à jour au changement de cellule de 16 | aucune boucle « toutes les bêtes × tous les joueurs » |
| Interdictions de colonne (bases, pierres, départ, radeaux) | calculées une fois par colonne, avec le sol | cache vidé à la fondation ou au retrait d'une base ; colonnes couvertes par les radeaux recalculées une fois par `vehicles.step` ; jamais « bases × pierres » par voisine |
| Instantanés | 12 octets par bête, ≤ 96 par paquet, construits par joueur, rayon 112 | test de taille ; tourniquet au-delà ; +16 % de bêtes envoyées par rapport à 104 (au pire inchangé : plafond 96) |
| Relevés du carnet (vue, `close`, `watched`) | 1 Hz par joueur, cellules voisines | négligeable |
| Client : lissage, visée | ≤ 96 bêtes, ≤ 96 boîtes | négligeable |
| Client : sonde du sol | une sonde par bête **seulement quand sa colonne ou sa hauteur reçue change** (comme `RemotePlayer._probe`, gardée en cache) ; rien hors de `animal_distance` | compte dans F3 |
| Client : dessin | près : ≤ 24 bêtes × ≤ 8 pièces (haute) ; loin : un `MultiMesh` par espèce | `animal_near_max`, `tools/mesh_cost.gd` étendu |
| Ombres | ≤ 24 blocs en haute, aucune en basse | `animal_shadow_distance` |
| Corps | calcul pur à chaque `report_position` retenu (10 Hz par joueur en *Voyage*, rien en *Balade*) ; ≤ 10 `get_block` (5 points, appui proche) | négligeable |
| Glanage | une entrée de mémoire par position glanée, vidée chaque jour | négligeable |
| Outils | ≤ 5 blocs de plus par cassage, mêmes contrôles | négligeable |
| Tests | 12 seeds dans `run_tests.gd` ; 50 seeds et le banc dans des outils | `run_tests.sh` sans hausse sensible |

## 16. Tests (`tests/run_tests.gd`, un par règle) et test réseau

Avant chaque commit : `tools/run_tests.sh` (0 échec, aucune ligne `ERROR:` ni
`SCRIPT ERROR`) et `tools/run_net_test.sh` (code 0). Les tests et les captures
utilisent leur profil à part (`Session.profile`), jamais le vrai. Les tests
d'intégration tournent **sans bêtes par défaut** (`_start_game(beasts :=
false)` et `_start_server_only(preset, beasts := false)`, par un **réglage de
session** jamais écrit, §11) ; seuls les tests des bêtes les réveillent. Les
mondes de test *Voyage* sont créés à part (`WorldRules.with_preset`). Le
test l. 11128 (bride de *Voyage* via `_update_position`) ne bouge pas : le
corps n'est relevé que sur `report_position` (§7.2).

### Tests figés à mettre à jour (vérifiés au commit `7231f1e`)

| Ligne | Ce qu'il fige | Étape | Nouvelle valeur |
|---|---|---|---|
| 5229, 11098 | `to_network()` des règles à l'identique | 2, 3, 7 | avec `body`, puis `animals`, puis `appetite` |
| 5203, 7530 | `summary()` | 2, 7 | « sans vol libre · forces », puis « · forces et appétit » |
| 5467 | sortie de recette = bloc posable | 5 | bloc posable **ou** objet connu |
| 898, 5452, 5521, 5904, 6665, 10954 | `r["out"]` lu comme un id de bloc | 5 | `count_of(e)` et `Items.same_entry` |
| 5484 à 5486, 6830 | `r["station"]` booléen | 5 | `""`, `"bench"`, `"fire"` |
| 10750 | `bag.item_ids()` = `PLACEABLE` | 5 | `block_ids()` |
| 815 | `COUNT == 27` | 6 | 30 |
| 3376 | `GESTURES == [DIG, PLACE]` | 6, 7 | `[DIG, PLACE, TEND]`, puis `[…, EAT]` |
| 6922, 6926 | savoir-faire = recettes + 6 (+ 7) | 6, 7, 11 | + `tend_animal`, `shoo_animal`, puis `eat`, `rest_by_fire`, puis `feed_animal` |
| 2970 | clés de `QUALITY_KEYS` dans chaque réglage | 8 | + 4 clés |
| 6724, 6742 | 11 pistes, ordre | 9 | 12, `piste.animal` avant `piste.journal` |
| 10040, 6927 | `TAB_NAMES.size() == 5`, `page_entries(9, …)` | 9 | 6, « Bêtes » avant « Voyages » ; indice hors bornes 10 |

### Étape 1 : données et emplacements
- `Animals.parse` sur le fichier du jeu de base : clés uniques avec espace de
  noms ; contrées connues ; tempérament, allure et archétype connus ; `herd`
  = [min ≤ max], 1 à 6 ; `density` de 0 à 1 000 ; `gift.days` de 1 à 16 ;
  tailles > 0 ; chaque `gift_feature` est dans `features`.
- Fichier faux (texte du test) : valeur inconnue → défaut et avertissement ;
  fichier absent ou illisible → registre vide, aucun troupeau, pas d'erreur de
  script. Registre figé : deux lectures donnent le même dictionnaire.
- `key_hash` : valeurs figées pour trois clés.
- `HerdSites` pur : deux appels identiques ; valeurs figées pour la seed 123 sur
  trois cellules ; terrestres jamais dans l'eau ; nageurs dans 3 blocs d'eau au
  moins ; pente ≤ 2 ; contrée de l'ancre dans `regions` ; aucune ancre
  ordinaire à moins de 40 du départ ; `scatter` reste dans la laisse.
- **Rendez-vous** : avec un registre de test **réordonné**, toutes les
  cellules sont identiques ; avec une espèce de test **ajoutée**, seules
  changent les cellules qu'elle gagne (comparaison des 1 024 cellules).
- **Troupeau d'accueil** sur 12 seeds : ancre à 28 à 44 blocs, une bête au
  moins à ≤ 56 du départ au réveil, aucune à moins de 16 (Tchebychev).
- `ANIMAL_SALT` et `GLEAN_SALT` différents de tous les sels pris ; empreinte du
  relief identique à celle du jalon 9 (valeur figée).

### Étape 2 : le corps
- `Body` (pur) : le tableau des chutes du §7.2 ; amorti (eau, coussin,
  feuillage) ; radeau ; saut ; positions perdues ; remise à zéro par
  `start_tracking` ; montée de sauvetage (> 4) sans dégât ; chute de plus de
  82 blocs à travers la bride de 60 blocs/s ; jamais sous 0 ; jamais relu à 0
  (→ 6) ; aller-retour avec champ inconnu.
- **Traces à 10 Hz** (générées dans le test par le modèle de `sim_chute4.py` :
  gravité 22, saut 7,5, marche 4,5, course 7,5, phases décalées) :
  - descente d'une pente 1:1 et 1:2 de 30 blocs en marchant et en courant, sans
    sauter : **aucun cran** ;
  - en sautant sans cesse sur 1:1 en courant : au plus 1 cran par bond, jamais
    d'évanouissement depuis la moitié des forces ;
  - falaises de 10, 20, 30, 40 blocs : 1, 4, 8 crans, puis évanouissement.
- Règles : `body_enabled` faux en *Balade* et avec le vol libre, vrai en
  *Voyage* ; un monde *Voyage* du jalon 9 (joueur sans `body`) → plein et
  `new` vrai une fois ; `KNOWN_KEYS` contient `body`.
- *Balade* : chute de 100 blocs → rien ne change, aucun `receive_body`.
- Évanouissement (partie solo *Voyage*) : position = `home_position` (ou le
  départ sans base) ; `to_save()` de l'inventaire, de la barre et du carnet
  **identiques** ; barre du radeau lâchée ; émote finie ; `receive_fainted`
  reçu, pas `receive_teleport` ; étape `first_faint` une seule fois ; forces à
  6 ; `handle_go_home` inchangé (tests existants).
- Régénération : un cran toutes les 30 s ; jamais au-dessus de 10.
- **Échantillons** : seuls les `report_position` comptent ; une demande de
  casse portant une position plus ancienne, arrivée après un rapport plus
  récent pendant une chute, ne coupe pas la chute (crans identiques à la
  trace sans elle) ; sauter de 12 blocs sur le pont d'un radeau : 2 crans,
  mesurés sur le premier rapport qui porte le radeau.
- **Après un repositionnement** : réveil d'un évanouissement puis trois
  rapports périmés de l'ancienne place (plus bas de 30 blocs) → aucun cran,
  aucun second évanouissement ; le premier rapport à moins de 2 blocs du
  point fixé rouvre le suivi ; au plus 2 s d'attente.
- **Cas de l'évanouissement** : invité (réveil à la base dont il est membre,
  nommée) ; base retirée pendant la partie (point d'arrivée) ; barreur avec un
  passager (le passager reste à bord, le radeau s'arrête et reste appelable
  par son propriétaire) ; en mode photo (le client sort du mode photo, la
  carte de texte est visible) ; sac ou carnet ouvert (fermés) ; émote en
  boucle (finie).
- **Balade** : aucun champ `body` écrit dans le fichier du joueur, aucune
  jauge, aucun `receive_body`, même après une chute de 100 blocs.
- **Réglages de session** : un monde existant démarré avec
  `{"waystone:animals": false}` n'a aucun troupeau ; `world.json` relu n'en
  garde aucune trace ; redémarré sans, il en a.
- **Question 11** (si retenue) : un monde *Voyage* sans `body_offered` montre
  le choix une fois ; « sans forces ni appétit » écrit
  `overrides["waystone:body"] = false`, `body_enabled()` faux, `summary()`
  « sans vol libre » ; un monde *Voyage* créé au jalon 10 ne le montre pas.
- **Test réseau, nouveau scénario `voyage`** (lancé par
  `tools/run_net_test.sh` après le premier, monde `__test_reseau_voyage`) : le
  client envoie lui-même deux positions (en l'air à +12, puis au sol, à 1 s
  d'écart) → `receive_body`, forces 8, cause `fall` ; puis +40 →
  `receive_fainted`, inventaire identique.

### Étape 3 : simulation côté serveur (sans affichage)
- `AnimalBrain` : un craintif fuit un joueur qui court à 10 blocs et reste à 3
  blocs d'un joueur au pas ; il passe par « alerte » avant de fuir ; un curieux
  approche et s'arrête à `stop` ; un placide s'écarte à 1,5 ; laisse respectée
  (1,6 fois en fuite) ; couché hors de ses heures ; mêmes entrées, même
  décision.
- **Méfiance par joueur** : après un coup de A, le troupeau fuit A au pas et
  laisse B approcher au pas ; chassée par A : fuit A à 24 blocs jusqu'au
  lendemain (jour suivant simulé), B toujours accepté.
- `AnimalGround` (monde de test) : +1 bloc oui, +2 non ; −2 oui, −3 non ; eau
  refusée (marche), ≤ 1 (patauge), ≥ 3 (nage) ; mur de deux blocs posé →
  colonne fermée après `block_changed` ; trou creusé → hauteur suivie ; tronc
  infranchissable ; **sous une couronne, colonne ouverte** ; un seul
  `column()` par colonne (compteur) ; budget de 48 colonnes nouvelles par
  image respecté.
- Zones : aucune colonne choisie dans une zone de base, une zone protégée ni la
  garde du départ ; un totem posé sur une bête : elle en sort ; ancre à moins de
  4 d'une construction → candidate suivante.
- **Correctifs de la critique** : un id de bloc inconnu (≥ `COUNT`) dans
  `ChunkEdits` est un mur pour les bêtes ; le cache des interdictions est
  vidé à la fondation et au retrait d'une base ; `bases.json` illisible →
  aucun troupeau ; `waystones.json` illisible (`state` `null`) → aucun plantage,
  aucune ancre près d'un bloc de pierre ; bloc posé sur une bête → elle est à
  3 blocs au plus au pas suivant, jamais dans un bloc ; radeau échoué : aucune
  bête sur ses colonnes ; bête couchée (hors de ses heures) : même décision
  de fuite que le jour ; un joueur assis par émote et un joueur immobile :
  même décision ; chassée par A, A se déconnecte et revient (autre numéro de
  connexion) : toujours évitée jusqu'au lendemain ;
  `ANIMAL_CALM_SPEED > RAFT_SPEED`.
- **Troupeau d'accueil dans un monde existant** : une base fondée sur l'anneau
  avant le réveil → la candidate suivante de l'anneau, jamais dans la base.
- Partie solo (`_start_game(true)`) : réveil autour du joueur, sommeil au-delà
  de 160, plafond respecté (troupeaux les plus proches) ; aucune bête à moins de
  16 du départ ; règle `waystone:animals` fausse → aucun troupeau ; **aucun
  fichier nouveau dans le dossier du monde** après `save_all`.
- **Banc** (`tools/animal_bench.gd`, hors de `run_tests.sh`) : moyenne et 95e
  centile par image physique, colonnes du cache, colonnes nouvelles par image ;
  résultats recopiés dans le message de commit. C'est la **porte de décision**
  du §2.3.

### Étape 4 : réplication
- `AnimalSnapshot` : aller-retour (1/16 de bloc en x et z, 1/64 en y, cap à 256
  pas) ; 12 octets par bête + 4 d'en-tête ; 96 bêtes ≤ 1 156 octets ; bords du
  monde (x = 2 047,9 : entier non signé, pas de débordement) ; espèce au-delà
  de 255 refusée ; drapeaux par destinataire.
- `ANIMAL_SEND_RADIUS` ≥ plus grande `animal_distance` + `PHOTO_MAX_DISTANCE`,
  et < `ANIMAL_WAKE_RADIUS` ; `receive_animals_state` déclaré sur
  `WS.ANIMAL_CHANNEL`.
- Client : bête créée au premier état, effacée après `ANIMAL_STALE_SECONDS` ;
  génération périmée ignorée ; espèce inconnue → silhouette neutre, sans
  erreur.
- **Test réseau** (scénario *Balade*, bêtes actives) : le client vole vers le
  troupeau d'accueil (calculé chez lui par `HerdSites.welcome_herd`, pur) ; il
  reçoit des instantanés en moins de 3 s ; chaque paquet fait au plus
  1 156 octets ; chaque bête reçue est dans la laisse (× 1,6) de l'ancre
  calculée ; il s'éloigne de 250 blocs : plus aucune bête affichée après
  `ANIMAL_STALE_SECONDS` + 0,5 s. Les actions existantes (départ ± 1, bases à
  + 64 et − 33) passent sans changement.
  **Attention** : la base de l'hôte est fondée avant l'arrivée du client et
  celle du client à environ 33 blocs à l'ouest, dans l'anneau du troupeau
  d'accueil : l'ancre « pure » peut différer de l'ancre retenue par le
  serveur. Le test vérifie donc soit l'ancre recalculée **avec les mêmes
  contrôles** (bases connues du client par `world_info`), soit la borne
  lâche « toute bête reçue à moins de `ANIMAL_WELCOME_MAX` +
  `ANIMAL_WELCOME_LEASH` × 1,6 du départ » ; jamais l'ancre pure seule.
  **Même bête, même place** : l'hôte (son propre `AnimalField`) et le client
  comparent, pour un même id réseau et une même génération, la position
  lissée au repos : écart ≤ 1 bloc (critère 4).

### Étape 5 : objets
- `Items.parse` : clés uniques avec espace de noms, **aucune clé de bloc**,
  `kind` connu, `food` > 0 pour la nourriture, outils avec famille et effet
  connus et `max` 1, formes d'icônes connues (sinon la bourse) ; chaque
  présent d'`animals.json` et chaque `likes` désigne un objet connu ;
  `best_food` (creux de 1 : baie plutôt que tourte ; creux de 7 : tourte).
- `Inventory` : ajout, retrait, plafond `max` ; `to_save` mêle blocs et objets
  par clé ; `load_dict` relit ; objet inconnu gardé et réécrit ; **un registre
  vide** (version sans objets) garde les clés dans `_unknown` et les réécrit à
  l'identique ; `to_network` et aller-retour chez le client.
- `Recipes` : ingrédients mêlés, « il manque : 1 Œuf », tout ou rien, poste
  `fire` et `bench` (`station_near` par clé), « tu as déjà une hache », sortie
  objet.
- Glanage : réglage `glean` lu ; même position, même résultat ; ~12 % sur
  10 000 positions de feuillage (± 2 %) ; bloc d'un autre id posé puis
  recassé : rien ; sac plein : rien, sans refus.
- **Glanage, correctif de la critique** : feuillage qui donne une baie, cassé,
  **reposé à l'identique** (l'entrée de `ChunkEdits` disparaît), recassé →
  rien le même jour ; le lendemain → de nouveau ; `GLEAN_DAILY_MAX` atteint →
  rien ; serveur redémarré le même jour → le plafond tient (compteur `glean`
  du fichier joueur) ; un fichier joueur relu par une version sans glanage
  garde `glean` dans `_extra`.
- Carnet : `is_material` d'un objet ; première baie notée.
- **Test réseau** : le client casse un feuillage d'origine qui donne une baie
  (position trouvée par `Glean.item_at` près du départ, hors zones protégées) ;
  `receive_inventory` contient `waystone:berries` ; le sac l'affiche.

### Étape 6 : approcher et frapper
- Visée : bête plus proche que le bloc → la bête ; derrière un bloc → le bloc ;
  hors de portée → rien ; boîte orientée selon le cap.
- Frapper : hors de portée refusé ; génération périmée ignorée ; cadence ;
  accepté → sursaut, fuite, troupeau méfiant **envers ce joueur seulement** ;
  3 coups en 30 s → chassée par lui ; 3 coups en 40 s → non ; jamais d'objet ni
  de mort.
- Approcher : présent (objet, `animal_gifts`) ; même jour → caresse et
  `empty_log` (une fois par minute) ; sac plein → présent gardé ; méfiante →
  « Trop farouche » ; sans présent → caresse ; **à deux : chacun reçoit son
  présent de la même bête le même jour** ; `animal_gifts` élagué à 16 jours ;
  aller-retour du fichier joueur ; entrée d'une **autre espèce** pour la même
  clé de bête → ignorée (présent prêt) ; jour mémorisé **plus grand
  qu'aujourd'hui** (heure reculée) → présent prêt ; valeur mal formée → gardée,
  ne bloque rien.
- Gestes : envoyés aux autres seulement, et seulement acceptés ; l'émote en
  boucle prend fin à un coup ou à une caresse.
- Blocs 27 à 29 : clés, `PLACEABLE`, tuiles distinctes dans les deux atlas,
  réglage `cushion`.
- **Test réseau** : le client marche (nouvel outil `_walk_to`, 4 blocs/s : sous
  `ANIMAL_CALM_SPEED`) vers une bête du troupeau d'accueil, E → reçoit son
  présent s'il y en a un ; l'hôte reçoit `GESTURE_TEND` ; un coup → le drapeau
  « méfiante » est dans l'instantané du client **et pas dans celui de
  l'hôte** ; un coup depuis 12 blocs → aucune réaction.

### Étape 7 : appétit, manger, cuisine
- `Body` : −1 cran par 300 s ; **appétit vide pendant 2 h simulées : forces
  inchangées** ; plus de régénération à vide ; près du feu × 3 ; manger
  (plafond, « Ton ventre est plein », pas de la nourriture).
- Appétit vide : bride horizontale du serveur à 5,5 ; `BODY_HUNGRY_NO_SPRINT`
  faux → pas de bride.
- *Balade* : `request_eat` muet ; pas de bouton « Manger ».
- **Test réseau** (scénario `voyage`) : manger avec l'appétit plein → « Ton
  ventre est plein. ».

### Étape 8 : apparence
- Pour chaque espèce et chaque style : triangles ≤ budget près et loin,
  pièces ≤ `ANIMAL_PARTS_MAX`, cache ; poses finies, démarche périodique,
  `choose_state` ; chaque activité du §3.4 donne une pose différente (lisible
  sans couleur) ; clés de qualité complètes et ordonnées en coût ;
  `ANIMAL_SEND_RADIUS` > la plus grande `animal_distance` ; troupeau d'accueil
  < la plus petite ; dans chaque réglage `animal_lod_distance` <
  `animal_distance`, `animal_shadow_distance` ≤ `animal_lod_distance`,
  `animal_near_max` > 0 ; Compatibility → style *blocs* avec `push_warning`,
  sans erreur ; `glow` → matériau émissif seulement, **aucun nœud de
  lumière** ; triangles du Passeur inchangés.
- `tools/mesh_cost.gd` : une section « bêtes ».

### Étape 9 : carnet
- Catégorie `betes` : gardée par une version qui ne la connaît pas
  (`_unknown_categories`) ; notée une fois ; à 12 blocs oui, à 13 non ; « vue
  d'abord par » ; chaque espèce a son entrée, au même nom qu'`animals.json` ;
  entrée inconnue gardée, pas montrée ; `all_animals` après toutes les espèces
  `waystone:` du registre (registre de test à 2 espèces : 2 suffisent ; une
  espèce d'un autre espace de noms ne compte pas) ;
  page sans compte.
- Faits : `note_fact` une seule fois ; `receive_journal_fact` ; faits dans
  `world_info["journal"]` ; `close` à 3 blocs au pas, pas en courant.
- **Test réseau** : le client s'approche du troupeau d'accueil →
  `receive_discovery` puis `receive_journal_entry` (catégorie `betes`), puis
  `receive_journal_fact` (`close`).

### Étape 10 : outils
- Hache : casser un tronc d'origine casse les troncs d'origine au-dessus (≤ 5) ;
  un tronc posé ailleurs qu'à sa place d'origine (ou un autre id) n'est jamais
  concerné ; un tronc reposé à l'identique à sa place d'origine l'est (voulu,
  sans gain) ; la série s'arrête au premier refus
  (zone d'une pierre, base d'un autre, sac plein) ; sans hache, rien de plus.
- Pioche : le bloc d'origine de même id derrière, sur l'axe du regard ; jamais
  un bloc posé ni un autre id ; debout collé au mur, le bloc du bas d'un tunnel
  donne celui de derrière, jamais le sol.
- Jamais consommés ; un seul de chaque ; main nue inchangée (même cadence).

### Étape 11 : nourrir (facultative)
- E : présent prêt d'abord, puis nourrir, puis caresse ; un seul objet donné ;
  la bête suit 150 s, jamais dans une base, la laisse au-delà de 28, à la barre,
  à l'évanouissement, au coup ; drapeau « te suit » pour ce joueur seulement.

## 17. Captures

Dans `/tmp/claude-0/s/543511914412/scratchpad/j10/<étape>/`, seed 123, familles
`ANIMAL_SHOTS` et `BODY_SHOTS` (`--only` compatible), comparées aux captures du
jalon 9.
- **Reproductibles** : `AnimalKeeper.frozen` (simulation à l'arrêt), positions
  de réveil pures, heure fixée. L'outil trouve un troupeau de chaque espèce
  avec `HerdSites` (pur) et s'y place.
- À partir de l'étape 4, `1_sol_vue_joueur`, `1g_carte` et les vues proches du
  départ **montrent le troupeau d'accueil** : à signaler à chaque comparaison,
  pas à masquer ; les nouvelles deviennent la référence.
- Les écritures directes de l'outil (sans passer par le serveur) évitent
  toujours les zones protégées (`Waystones.guard_contains` sur
  `waystone_keeper.state`, **après** avoir vérifié que `state` n'est pas
  `null`, ou `waystone_keeper.build_refusal`).
- **Les deux styles et les deux moments** : chaque capture de bête existe en
  `--style=midpoly` **et** `--style=blocs`, et les familles qui montrent des
  bêtes ont une version **de nuit** (`NIGHT_TIME`, comme `1m_nuit`) : bêtes
  couchées lisibles par la posture, rainette qui luit sans éclairer, aucune
  bête noire sur fond noir. Les jauges sont aussi prises de nuit (lisibles
  sur un ciel sombre, formes pleines et contours).
- **Captures existantes touchées** : `1m_nuit` et les vues proches du départ
  montrent le troupeau d'accueil (couché la nuit) ; les captures *Voyage*
  existantes (`_voyage_shots`, monde `__captures_voyage`) montrent désormais
  la carte d'annonce « Ce monde est en Voyage… » à l'entrée et les jauges :
  l'outil attend la fin de la carte avant ses images (ou la ferme), et le
  signale à la comparaison.
- **Compatibility** aux étapes 8 et 12 :
  `godot --rendering-method gl_compatibility --path . -s tools/screenshot.gd
  -- --seed=123 --out=…/j10/<étape>/compat --only=10s_bete_moss_deer,10p_troupeau_lod,10b_chute_voile`
  (aucune ligne `ERROR:`).

| Étape | Captures |
|---|---|
| 1 | aucune ; sortie de `tools/herd_sites_check.gd` (50 seeds) jointe au commit |
| 2 | `10a_jauge_forces` (de jour et de nuit), `10b_chute_voile`, `10c_evanoui` (carte de texte), `10c2_evanoui_mode_photo` (sorti du mode photo, carte visible), `10d_carte_repere_evanouissement`, `10e_menu_voyage` (et le choix de la question 11 si retenue) ; contrôle : `1_sol_vue_joueur` en *Balade*, sans jauge |
| 3 | aucune ; sortie de `tools/animal_bench.gd` jointe au commit |
| 4 | `10f_troupeau_accueil` (vu du point d'arrivée, **qualité basse**, boîtes), `10f2_troupeau_accueil_nuit`, `10g_troupeaux_au_loin` (en hauteur) |
| 5 | `10h_sac_provisions` (section, baies, champignons, recette à ingrédients mêlés), `10i_recette_feu` |
| 6 | `10j_viser_bete` (aide « E : approcher la main »), `10k_present`, `10l_frapper` (bouffée, sursaut), `10m_blocs_nouveaux` (deux styles) |
| 7 | `10n_jauges_voyage` (forces et appétit), `10o_sac_manger` |
| 8 | série `10s_bete_<espèce>` (8 espèces, de près, de jour ; la rainette de nuit) en `--style=midpoly` et `--style=blocs` ; `10z_troupeau_nuit` (couchés, rainettes qui luisent) dans les deux styles ; `10za_photo_betes` (mode photo, interface masquée, bêtes dessinées depuis la caméra) ; `10zb_bord_de_base` (une curieuse arrêtée au bord d'une zone de base) ; `10p_troupeau_lod`, `10q_betes_qualite_basse`, `10r_marsouins_radeau`, `10t_bete_alerte` et `10t_bete_present_pret` (lisibilité sans couleur) ; sur 6 seeds : `for s in 123 1 -999 42 7 2026; do godot --path . -s tools/screenshot.gd -- --seed=$s --out=…/j10/8/$s --only=10s_bete_moss_deer,10s_bete_crest_goat,10s_bete_sand_crab,10f_troupeau_accueil; done` (**à regarder avant de valider** : bête dans un mur, flottante, dans l'eau, troupeau d'accueil invisible) |
| 9 | `10u_carnet_betes` (faits, silhouette), `10v_carnet_betes_vide` |
| 10 | `10w_sac_outils`, `10x_hache_tronc` (avant / après) |
| 11 | `10y_bete_suit` |
| 12 | toutes les `10…` dans les deux styles et les trois qualités |

## 18. Étapes (un commit chacune, messages en français)

### Pourquoi cet ordre

1. **Les données d'abord** (pur, sans effet de bord), puis **le corps tout de
   suite** : il ne dépend de rien, et *Voyage* est livré même si les bêtes
   glissent.
2. **Le risque ensuite** : la simulation côté serveur **sans affichage**, avec
   un banc et une **porte de décision** au bout de ~5,5 jours ; puis la
   réplication, avec des boîtes pour rendu et le test réseau.
3. Puis **les objets** (gros mais sans inconnue, prérequis des présents, de la
   nourriture et des outils), **les actions**, **l'appétit**, **l'apparence**
   (les boîtes suffisent jusque-là), **le carnet**, **les outils**, **nourrir**
   (facultatif), **la documentation**.

Chaque étape laisse le jeu jouable.

| # | Commit | Fichiers principaux | Protocole | Durée |
|---|---|---|---|---|
| 1 | « Jalon 10 : bêtes en données et troupeaux tirés de la seed » | `content/waystone/animals.json`, `core/animals.gd`, `world/herd_sites.gd`, `core/constants.gd`, `tools/herd_sites_check.gd`, tests | 20 | 1,5 j |
| 2 | « Jalon 10 : le corps du Passeur en Voyage (forces, chutes, évanouissement) » | `core/body.gd`, `core/world_rules.gd`, `core/constants.gd`, `server/server_player.gd`, `server/game_server.gd` (`_support_at`, `_send_home`, `_faint`, relevé à la fin de `handle_report_position`), `core/blocks.gd` (`cushion` du feuillage et de la neige), `server/journal_keeper.gd`, `scenes/game.gd` (`receive_body`, `receive_fainted`), `client/body_gauges.gd`, `client/camera_rig.gd` et `client/hud.gd` (sortie du mode photo et des panneaux à l'évanouissement), `client/map_view.gd`, `scenes/main.gd`, `scenes/main.tscn` (et le choix de la question 11 si retenue, `server/world_save.gd` `KNOWN_KEYS`), `content/waystone/carnet.json`, `tests/net_peer.gd`, `tools/run_net_test.sh` | **21** | 2,5 j |
| 3 | « Jalon 10 : le serveur fait vivre les troupeaux » | `core/animal_brain.gd`, `server/animal_keeper.gd`, `server/animal_ground.gd`, `server/server_player.gd` (`ground_speed`), `server/game_server.gd` (`start`, `_physics_process`), `core/world_rules.gd` (`session_overrides`, jamais écrits), `core/session.gd` et `scenes/game.gd` (réglages de session transmis à `GameServer.start`), `tests/run_tests.gd` (`_start_game(beasts)`, `_start_server_only(preset, beasts)`), `server/game_server.gd` (`_remove_player` → `animal_keeper.player_left`, cache vidé à la fondation et au retrait d'une base), `tools/animal_bench.gd` | **22** | 2,5 j |
| 4 | « Jalon 10 : les joueurs voient les bêtes » | `core/animal_snapshot.gd`, `server/animal_keeper.gd` (`broadcast`), `server/game_server.gd` (synchronisation, `world_info`), `scenes/game.gd`, `client/animals/animal_field.gd`, `client/animals/animal_view.gd` (boîtes), `tools/screenshot.gd` (gel), `tests/net_peer.gd` | **23** | 1,5 j |
| 5 | « Jalon 10 : objets qui ne sont pas des blocs (registre, inventaire, sac, postes, cuisine, glanage) » | `content/waystone/items.json`, `core/items.gd`, `core/inventory.gd`, `core/recipes.gd`, `core/glean.gd`, `core/blocks.gd` (`glean`), `core/journal.gd`, `server/game_server.gd` (mémoire des positions glanées), `server/server_player.gd` (`glean`, `KNOWN_KEYS`), `server/journal_keeper.gd`, `client/bag_panel.gd`, `client/item_icons.gd`, `client/journal_panel.gd`, `client/hud.gd`, `content/waystone/carnet.json` | **24** | 2,75 j |
| 6 | « Jalon 10 : approcher et chasser les bêtes ; présents et blocs nouveaux » | `core/animal_aim.gd`, `client/block_interaction.gd`, `client/player.gd`, `client/animals/animal_field.gd`, `client/animals/animal_puff.gd`, `server/game_server.gd`, `server/animal_keeper.gd`, `server/server_player.gd` (`animal_gifts`), `core/constants.gd`, `client/avatar/avatar_motion.gd` (geste), `core/blocks.gd`, `world/block_library.gd`, `core/recipes.gd`, `client/hud.gd`, `content/waystone/carnet.json` | **25** | 2 j |
| 7 | « Jalon 10 : l'appétit doux, manger et se reposer au coin du feu » | `core/body.gd`, `core/world_rules.gd`, `server/game_server.gd` (`request_eat`, repos), `server/server_player.gd` (bride), `client/player.gd` (course), `client/body_gauges.gd`, `client/bag_panel.gd`, `project.godot` (action `eat`), `client/key_labels.gd`, `client/avatar/avatar_motion.gd` (geste) | **26** | 1,5 j |
| 8 | « Jalon 10 : les bêtes en mid-poly et en blocs, animées » | `client/animals/animal_mesh.gd`, `animal_motion.gd`, `animal_view.gd`, `animal_far.gd`, `client/visual_settings.gd`, `WS.QUALITY_PRESETS`, `tools/mesh_cost.gd` ; **et le troupeau d'accueil en vue directe** (fin du §4.2, critère 1) : `world/herd_sites.gd`, `tools/herd_sites_check.gd`, tests | 26 | 2,5 j |
| 9 | « Jalon 10 : l'onglet Bêtes du carnet » | `core/journal.gd` (`note_fact`), `content/waystone/carnet.json`, `server/journal_keeper.gd`, `server/animal_keeper.gd` (`player_sampled`), `scenes/game.gd`, `client/journal_panel.gd`, `client/animals/animal_icons.gd` | **27** | 1,5 j |
| 10 | « Jalon 10 : outils facultatifs (hache et pioche) » | `content/waystone/items.json`, `core/recipes.gd`, `core/blocks.gd` (`family`), `server/game_server.gd` (`handle_break`), `client/avatar/first_person_arms.gd`, `client/bag_panel.gd` | **28** | 1 j |
| 11 | « Jalon 10 : nourrir une bête qui suit un moment » (facultative) | `server/animal_keeper.gd`, `core/animal_brain.gd`, `core/animal_snapshot.gd`, `client/hud.gd`, `content/waystone/carnet.json` | **29** | 0,75 j |
| 12 | « Jalon 10 : documentation et captures » | `CLAUDE.md`, `docs/cadrage.md` §8, README, `docs/plan_jalon10.md` | 29 | 0,5 j |

**Durée : environ 20,5 jours** avec toutes les étapes (21 avec le choix de la
question 11), contre « environ 3 semaines » (15 jours) au cadrage. La critique
de complétude a ajouté ~1,25 j de correctifs (glanage borné, échantillons de
chute et attente après un repositionnement, réglages de session, cache des
interdictions, bête sous un bloc ou un radeau, évanouissement en mode
photo) ; ils ne sont pas sacrifiables : ce sont des corrections. L'ordre de sacrifice ci-dessous retire
jusqu'à 4,25 jours **sans toucher au noyau** ; la porte de décision de l'étape 3
peut aussi réduire le jalon tôt.

### Critères d'acceptation

1. **Monde neuf** :
   - dès l'arrivée, une bête du troupeau d'accueil est à 56 blocs ou moins du
     départ (dessinée en qualité basse) sur au moins 48 des 50 seeds de
     l'outil ;
   - dès l'arrivée, au moins une bête du troupeau d'accueil est **en vue
     directe** du point d'arrivée : viser 45 des 50 seeds (compté par
     `tools/herd_sites_check.gd`) ; en dessous, dire le chiffre obtenu et ce
     qui cache les bêtes, sans toucher au relief ;
   - aucune bête à moins de 16 blocs (Tchebychev) du départ ;
   - chaque contrée terrestre a un troupeau à moins de 600 blocs du départ sur
     au moins 45 des 50 seeds.
2. **Monde du jalon 9** : il s'ouvre sans perte, et **aucun fichier nouveau**
   n'apparaît dans son dossier. Aucune bête dans une base, une zone de pierre
   ou à 4 blocs ou moins d'une construction à son réveil. Relief, empreinte et
   `WORLDGEN_VERSION` sont inchangés. `bases.json` ou `waystones.json`
   illisibles : la partie se lance, rien n'est écrit (§4.3).
3. **Simulation** : banc dans les limites (§2.3) sur Linux, refait sur le Mac.
   Aucune bête ne traverse un mur de deux blocs, ne descend une falaise de
   trois, n'entre dans l'eau (sauf pataugeuse et nageuse). La série `10s_*` sur
   6 seeds ne montre aucune bête dans un mur ni en l'air.
4. **Réseau** :
   - paquets de 1 156 octets ou moins ;
   - une bête disparaît chez un joueur parti au loin en 1,5 s ou moins ;
   - deux joueurs voient le même troupeau aux mêmes places (écart ≤ 1 bloc au
     repos) ;
   - la méfiance de l'un ne se voit jamais dans l'instantané de l'autre.
5. **Actions** :
   - en solo, sans documentation, on approche une bête craintive au pas et on
     reçoit son présent en moins de 10 minutes depuis l'arrivée ;
   - frapper la fait fuir ; trois coups la chassent loin du frappeur jusqu'au
     lendemain, pas loin des autres ;
   - **rien ne meurt jamais**, et frapper ne rapporte rien ;
   - à deux, chacun reçoit son propre présent de la même bête le même jour.
6. ***Balade*** : aucune jauge ; une chute de 100 blocs ne change rien ; pas de
   bouton « Manger » ; R ne fait rien ; aucun champ `body` dans les fichiers
   des joueurs. Qui ne veut pas de santé ne voit **rien** de nouveau du corps.
7. ***Voyage*** :
   - 8 blocs de chute sans effet ; 12 blocs : 2 crans ; 36 blocs depuis plein :
     évanouissement, réveil chez soi, **sac, barre et carnet identiques** ;
   - dévaler une pente de 30 blocs en courant sans sauter (trace à 10 Hz) : aucun
     cran ;
   - l'appétit vide ne blesse jamais (2 h simulées) ;
   - un monde *Voyage* du jalon 9 reçoit le corps avec une carte d'annonce, une
     seule fois par joueur (ou selon le choix de l'hôte, question 11) ;
   - évanoui en mode photo ou sac ouvert : la carte de texte est vue ; aucun
     second évanouissement causé par les rapports périmés.
8. **Outils et glanage** : la hache abat d'un clic la colonne de tronc
   d'origine ; jamais un bloc posé ailleurs qu'à sa place d'origine ; la main
   nue n'est jamais ralentie ; les refus de zone tiennent pour chaque bloc de
   plus. Reposer et recasser un feuillage ne fait jamais glaner deux fois le
   même jour.
9. **Carnet** : onglet Bêtes, une entrée par espèce vue, ses faits, « vue
   d'abord par… », aucun compte ni pourcentage.
10. **Affichage** : deux styles, trois qualités et Compatibility sans erreur ;
    **de jour et de nuit** (captures de nuit dans les deux styles) ; mode
    photo sans pop des bêtes ; `tools/mesh_cost.gd` dans les budgets ;
    touches par `KeyLabels` ; chaque état du §3.4 se lit sans la couleur
    (captures `10t_*`) ; ni sang, ni rouge, ni secousse, ni cri.
11. **Compatibilité** : un jalon 9 rouvre un monde du jalon 10 sans rien perdre
    (objets, corps, présents, carnet gardés ; blocs nouveaux en caisses
    fantômes).
12. **Tests** : `tools/run_tests.sh` sans échec ni erreur ; `tools/run_net_test.sh`
    (scénarios *Balade* et *Voyage*) code 0 ; les tests existants tournent sans
    bêtes par défaut.
13. **Documentation** : `CLAUDE.md`, `docs/cadrage.md` et README à jour.

### Si le jalon déborde (ordre de sacrifice)

1. Étape 11, nourrir et se faire suivre : −0,75 j.
2. Feutre et mosaïque de nacre (le coussin de plumes reste) : −0,5 j.
3. Fait `watched` et repos au coin du feu : −0,5 j.
4. Marsouin et allure `swim` (7 espèces ; le large sans bête) : −0,75 j.
5. `MultiMesh` au loin (une seule pièce par bête lointaine à la place) : −0,5 j.
6. Activité de nuit et lueur de la rainette (active « toujours ») : −0,25 j.
7. Outils (étape 10) : la décision 9 passe au jalon 11, avec l'équipement
   porté : −1 j.

On ne sacrifie jamais les étapes 1 à 4 (données, corps, simulation,
réplication), les objets, approcher et frapper, l'appétit (décidé pour
*Voyage*), l'onglet Bêtes, le style *blocs* des bêtes ni la compatibilité.

## 19. Risques

| Risque | Parade |
|---|---|
| Simulation trop chère (GDScript, relief recalculé hors de la zone chargée) | un `column()` par colonne, cache paresseux, budget de 48 colonnes nouvelles par image ; décisions à 2 Hz décalées ; plafond 160 ; **banc et porte de décision à l'étape 3**, refaits sur le Mac ; replis (96 bêtes, 1 Hz, 5 espèces) |
| Débit de l'hôte avec 8 joueurs | 12 octets par bête, filtre par joueur, ≤ 96 par paquet, 5 Hz ; mesuré au banc |
| Paquet non fiable trop gros | plafond testé sous la MTU ; tourniquet |
| Sursaut ou contentement manqué (paquets perdus) | activités gardées 0,6 s (trois paquets) ; affichage seulement |
| Bêtes qui traversent un mur, flottent, entrent dans l'eau | cache invalidé par `World.block_changed` ; sonde du sol chez le client ; tests ; série `10s_*` sur 6 seeds |
| Bêtes qui gênent les tests existants | `_start_game(beasts := false)` par défaut ; garde de 16 autour du départ ; test réseau inchangé pour ses actions |
| Troupeau d'accueil invisible à l'arrivée | ancre à 28-44, laisse 10 (≤ 54 < 56) ; test sur 12 seeds, outil sur 50 ; capture `10f` sur 6 seeds |
| Chutes faussement comptées (escaliers, pentes, sauts, positions perdues) | appui sur cinq points, appui proche, **règle de la remontée** (simulée) ; seuil 6, arrondi vers le bas ; traces à 10 Hz dans les tests ; partie d'essai avant de valider l'étape 2 |
| Chute très longue vue en retard (bride à 60 blocs/s) | acceptée : vue une fois, plus tard ; testée |
| *Voyage* trop dur (chutes, faim) | jauges qui s'effacent ; appétit ~50 min ; jamais de blessure par la faim ; repli `BODY_HUNGRY_NO_SPRINT` ; repos au coin du feu |
| Coups de l'un qui gâchent l'approche de l'autre | méfiance et chasse **par joueur** ; présents par joueur |
| Triche (client modifié : chutes évitées, vol) | accepté : rien ne tue ; présents bornés par bête, par joueur et par jour, validés par le serveur ; outils décidés par le serveur |
| Espèces qui changent quand le registre change | tirage par rendez-vous : l'ordre ne compte pas, seules les cellules gagnées ou perdues changent (testé) ; question 2 si l'on veut figer |
| Présent perdu ou doublé après un arrêt brutal | mémoire des présents dans le fichier du joueur, avec l'inventaire |
| Objets mêlés aux blocs dans le code (`is_placeable`, sac, carnet, recettes) | aides « entrée » uniques dans `Items` ; tests d'aller-retour ; `block_ids()` ; liste des tests figés |
| Postes passés de booléen à clé | lieux listés (§6.3) ; tests mis à jour à l'étape 5 |
| Le joueur voudrait les objets dans la barre | option B (§2.6) au jalon 11 avec l'équipement porté |
| Mac plus lent que Linux | budgets de qualité ; bancs refaits sur le Mac |
| Captures de référence changées (troupeau d'accueil près du départ) | signalé, nouvelle référence |
| Copie involontaire d'un jeu connu | §2.9 ; noms inventés ; relecture des textes |
| Ferme de glanage (reposer à l'identique efface la modification) | mémoire des positions glanées du jour + plafond `GLEAN_DAILY_MAX` par joueur et par jour, dans son fichier (§6.5) ; testé |
| Fausse chute ou double évanouissement par des positions désordonnées ou périmées | relevé sur `report_position` seul (ordonné), après `set_raft_position` ; attente après un repositionnement (§7.2) ; testés |
| Réglage de test ignoré dans un monde déjà créé | réglages de session jamais écrits (§11) ; testé |
| Monde *Voyage* du jalon 9 qui n'avait pas choisi la santé | carte d'annonce ; question 11 (choix unique de l'hôte) |
| Bête coincée sous un bloc posé, sous un radeau échoué, dans un id inconnu | dégagement à 3 blocs, sinon rendormie ; colonnes des radeaux interdites ; id inconnu = mur (§4.6, §2.2) |
| Fichiers de zones illisibles (`bases.json`, `waystones.json`) | aucun troupeau, ou aucune ancre près des blocs de pierre ; rien d'écrit (§4.3) |
| Bêtes qui « poppent » en mode photo | rayon d'envoi 112 (= 96 + `PHOTO_MAX_DISTANCE`), distances mesurées depuis la caméra (§2.4, §5.6) |
| Instantanés qui retardent les messages fiables (canal ENet partagé) | canal à part `WS.ANIMAL_CHANNEL` (§2.4) ; vérifié par le test réseau |
| Évanouissement caché par le mode photo ou un panneau | `receive_fainted` ferme d'abord mode photo, roue et panneaux (§5.6) ; capture `10c2` |
| Ton qui glisse vers la violence (frapper) | §2.9 « Ton » : ni sang, ni rouge, ni secousse, ni cri ; bouffée aux couleurs du pelage ; critère 10 |
| Durée (20,5 j pour ~15) | ordre de sacrifice (−4,25 j), porte de décision à l'étape 3, corps livré tôt |

## 20. Questions à trancher (avec la recommandation)

Les réponses ★ permettent de construire sans attendre.

1. **La chasse abat-elle la bête ?** **Non ★** : frapper fait fuir ; trois coups
   chassent la bête loin du frappeur jusqu'au lendemain ; seul le présent
   rapporte. La règle `waystone:hunting` est réservée sans code.
2. **Où vivent les troupeaux ?** **Tirage pur par rendez-vous, rien sauvegardé
   dans le monde ★** : l'ordre du registre ne compte pas, et un pack ajouté
   peuple aussi les contrées déjà parcourues. Autre choix : inscription au
   premier réveil dans `animals.json` (+0,5 j) ; un troupeau rencontré ne
   change alors jamais, mais un pack ne touche que les cellules jamais visitées.
3. **Présents partagés ou par joueur ?** **Par bête et par joueur, dans le
   fichier du joueur ★** (chacun le sien ; jamais perdu ni doublé). Autre
   choix : partagés (le premier arrivé le prend).
4. **Chiffres du corps ?** **10 crans ; rien jusqu'à 8 blocs (seuil 6, 3 blocs
   par cran, arrondi vers le bas) ; évanoui à 36 depuis plein ; +1 cran par
   30 s ; réveil à 6 ★.** À rejouer en partie d'essai avant de valider
   l'étape 2.
5. **Appétit vide ?** **Plus de régénération ni de course ★** (jamais de
   blessure). Repli d'une constante : seulement plus de régénération.
6. **Objets dans la barre ?** **Non, la ceinture ★** ; au jalon 11 avec
   l'équipement porté.
7. **Outils ?** **Hache (la colonne de tronc) et pioche (le bloc derrière),
   décidées par le serveur, avec un bois de mue ★.** Autre choix : pas d'outils
   au jalon 10 (−1 j).
8. **Quelles bêtes ?** **Les 8 du §3.1 ★** ; le marsouin est sacrifiable.
9. **Bêtes sur la carte ?** **Non ★** : on les découvre en marchant ; le carnet
   dit où.
10. **Nourrir une bête qui suit ?** **Oui, en étape 11 facultative ★**, première
    sacrifiée.

Questions ajoutées par la critique de complétude :

11. **Mondes *Voyage* créés avant le jalon 10 : santé imposée ?** Au jalon 9, la
    carte *Voyage* disait seulement « à pied et en radeau, sans vol libre » ;
    stocker le préréglage leur donne la santé d'office (décision du plan du
    jalon 8). **Recommandé ★ : la garder, mais proposer une seule fois à
    l'hôte, dans le menu, à la première ouverture au jalon 10, « Garder les
    forces et l'appétit » (défaut) ou « *Voyage* sans forces ni appétit »**,
    écrit comme réglage explicite (`overrides`, mécanisme existant), avec un
    drapeau `body_offered` dans `world.json` (+0,25 j, à l'étape 2). Les
    mondes *Voyage* créés au jalon 10 ne voient pas ce choix (le menu l'a
    annoncé). Autre choix : rien (la carte d'annonce suffit), plus simple
    mais impose une règle à qui ne l'a pas choisie.
12. **Plafond du glanage par jour ?** **24 objets par joueur et par jour de
    jeu ★** (assez pour ne jamais être gêné par une cueillette normale :
    ~200 feuillages cassés à 12 %, bien au-delà d'une journée de jeu ; assez
    bas pour qu'une ferme ne vaille rien). Autre choix : aucun plafond, mémoire
    du jour seule (une ferme reste possible en redémarrant le serveur).
13. **Canal ENet à part pour les instantanés ?** **Oui ★, canal 1** (aucun
    coût ; les messages fiables n'attendent plus derrière un instantané
    perdu, et inversement). À vérifier au test réseau ; si `rpc_config` du
    moteur pose problème, repli canal 0 (comportement du jalon 9 pour les
    états des joueurs).
14. **Rayon d'envoi : 104 ou 112 ?** **112 ★** (96 + `PHOTO_MAX_DISTANCE`) :
    pas de bête qui apparaît en mode photo ; coût borné par le plafond de 96
    par paquet. Autre choix : 104 et un fondu de 8 blocs en mode photo.
15. **Annoncer aux autres qu'un joueur s'est évanoui ?** **Non ★** : il part
    comme après H ; une annonce mettrait la blessure en scène. Autre choix :
    une ligne neutre « X est rentré se reposer » dans le fil des messages.

## 21. Règles à ajouter dans `CLAUDE.md` (dernier commit)

- **Jalon en cours** : « Jalons 1 à 10 terminés » avec le résumé du jalon 10
  (bêtes `world/herd_sites.gd`, `core/animals.gd`, `core/animal_brain.gd`,
  `server/animal_keeper.gd`, `server/animal_ground.gd`,
  `core/animal_snapshot.gd`, `client/animals/` ; objets `core/items.gd` ; corps
  `core/body.gd`, `client/body_gauges.gd` ; conception : `docs/plan_jalon10.md`).
  Prochain : **Jalon 11 — transports avancés**.
- **Bêtes** : *la seed propose* (`world/herd_sites.gd`, pur, sel
  `WS.ANIMAL_SALT`, cellules de `WS.ANIMAL_CELL`, tirage par rendez-vous :
  l'ordre du registre ne compte jamais, `key_hash` FNV-1a et jamais
  `String.hash()`), *le serveur vérifie à chaque réveil* (zones, garde du
  départ, constructions). **Rien n'est sauvegardé dans le monde** ; positions
  jamais sauvegardées. Jamais dans le relief : `WORLDGEN_VERSION` inchangé. Le
  client du jeu ne calcule jamais les troupeaux.
- **Simulation** : le serveur seul, sur une grille (`server/animal_ground.gd` :
  un `column()` par colonne, jamais de voxel lu, budget de colonnes nouvelles
  par image, invalidé par `World.block_changed`), jamais avec la physique de
  Godot ; seulement autour des joueurs (`WS.ANIMAL_WAKE_RADIUS`), plafond
  `WS.ANIMAL_AWAKE_MAX` ; décisions pures (`core/animal_brain.gd`), sans aléa
  (hachage).
- **Réplication** : un seul message, `receive_animals_state`, instantané
  compact (`core/animal_snapshot.gd`, 12 octets par bête), construit pour
  chaque joueur (drapeaux propres au destinataire), sous la MTU, non fiable ;
  le client crée et efface les bêtes d'après les instantanés, lisse, recolle au
  sol ; animations déduites, jamais envoyées ; un événement est une activité
  gardée `WS.ANIMAL_EVENT_HOLD`, jamais un message à part.
- **Bêtes et zones** : jamais dans une zone de base, une zone protégée de
  pierre, ni à `WS.ANIMAL_SPAWN_KEEP_OUT` ou moins du départ ; pas de
  collision. Le troupeau d'accueil reste plus près du départ que la plus petite
  `animal_distance` (testé).
- **Actions** : `request_hit_animal` et `request_tend_animal` validés par le
  serveur (portée depuis l'œil, génération, cadence) ; frapper ne rapporte
  jamais rien et ne tue jamais ; **méfiance, chasse et bête qui suit par
  joueur, en mémoire seulement** ; présents par bête et par joueur, mémoire
  `animal_gifts` dans le fichier du joueur (avec l'inventaire). Le jour et la
  nuit ne changent que le comportement et l'image. Chaque état d'une bête se
  lit par la posture et le mouvement, jamais par la couleur.
- **Données** : espèces dans `content/waystone/animals.json`, objets dans
  `content/waystone/items.json`, lus une fois puis figés ; comportement par
  paramètres (tempérament, allure, archétype), jamais par espèce ; valeur
  inconnue → défaut avec avertissement ; espèce, objet ou entrée inconnus
  gardés.
- **Objets** : clé texte partout (sauvegarde **et** réseau), jamais d'id ;
  inventaire en un seul dictionnaire par clé ; jamais dans la barre à ce jalon
  (ceinture) ; aucune clé d'objet n'est une clé de bloc ; une entrée est un id
  de bloc ou une clé d'objet, comparées par `Items.same_entry`.
- **Recettes** : postes par clé texte (`""`, `bench`, `fire` ;
  `Recipes.STATIONS`), jamais un booléen.
- **Réglages de blocs** : `cushion` (amorti des chutes), `family` (outils),
  `glean` (objet glané, tiré de la seed, sel `WS.GLEAN_SALT`, **blocs
  d'origine seulement** : aucune entrée dans `ChunkEdits` avant le cassage ;
  comme reposer le bloc d'origine à sa place **efface** l'entrée, le serveur
  garde aussi les positions glanées du jour et un plafond par joueur et par
  jour `WS.GLEAN_DAILY_MAX`, compteur `glean` du fichier joueur). « Aucune
  entrée dans `ChunkEdits` » ne prouve jamais qu'un bloc n'a pas été touché.
- **Corps** : seulement si `WorldRules.body_enabled()` (jamais avec le vol
  libre) ; calculé par le serveur (`core/body.gd` : appui sur cinq points,
  appui proche, règle de la remontée, remis à zéro par `start_tracking`) ; on
  ne meurt jamais : `_faint` = `_send_home` + `receive_fainted` + forces à
  `WS.BODY_FAINT_HEALTH`, inventaire, barre et carnet intacts ; l'appétit ne
  blesse jamais ; `body` jamais sauvegardé à 0 ; `body`, `animal_gifts` et
  `glean` dans `KNOWN_KEYS`. Les émotes ne changent jamais le corps. Le corps
  ne se relève que sur `report_position` (non fiable ordonné), après
  `set_raft_position`, jamais sur les positions jointes aux actions (fiables,
  pas ordonnées avec les rapports) ; après tout repositionnement par le
  serveur, il attend un rapport proche du point fixé (`WS.BODY_TELEPORT_ACK_DISTANCE`,
  `WS.BODY_TELEPORT_GRACE`). `receive_fainted` ferme d'abord le mode photo, la
  roue et les panneaux. En *Balade*, rien du corps n'existe (ni champ, ni
  message, ni jauge). Ni sang, ni rouge, ni secousse, ni cri : frapper fait
  fuir, jamais souffrir.
- **Outils** : effet décidé par le serveur dans `handle_break` (blocs d'origine
  du même id, mêmes refus pour chaque bloc de plus, jamais un bloc posé
  ailleurs qu'à sa place d'origine) ;
  aucune cadence décidée par le client ; jamais usés.
- **Carnet** : catégorie `betes` à la fin de `CATEGORIES`, notée à
  `WS.ANIMAL_SEEN_DISTANCE` dans le relevé à 1 Hz ; faits par
  `Journal.note_fact` (une seule fois) et `receive_journal_fact` ; onglet
  « Bêtes » avant « Voyages » ; aucun compte.
- **Tests** : `_start_game(beasts := false)` et
  `_start_server_only(preset, beasts := false)` par défaut (règle
  `waystone:animals` fausse par un **réglage de session**,
  `WorldRules.session_overrides`, posé à chaque démarrage et jamais écrit :
  le préréglage d'un monde existant n'est jamais relu) ; seuls les tests des
  bêtes les réveillent ; scénarios réseau *Balade* et *Voyage* ; le test
  réseau ne compare jamais l'ancre pure du troupeau d'accueil quand une base
  est dans l'anneau.
- **Bêtes, déterminisme** : proposition, ancre retenue et décisions sont des
  fonctions pures de la seed, des coordonnées, du registre, de l'état du monde
  au réveil et de l'heure ; jamais `randi`/`randf`, `String.hash()`, l'ordre
  d'un `Dictionary`, un voxel lu, une émote, une couleur ou une apparence.
  Une bête n'est jamais sur les colonnes d'un radeau (échoué compris) ni à
  bord ; un bloc posé sur elle la déplace (`WS.ANIMAL_UNSTICK_RADIUS`) ; un id
  de bloc inconnu est un mur. Mémoire par joueur rangée par `ServerPlayer.key`,
  jamais par numéro de connexion. Instantanés sur `WS.ANIMAL_CHANNEL`.

## Hors périmètre (reporté)

| Reporté | Où | Pourquoi |
|---|---|---|
| Apprivoiser pour de bon, monture | jalon 11 (transports avancés) | la monture est un transport |
| Élever des bêtes | plus tard, sans jalon (`docs/plan_jalon11.md` §15) | l'élevage demande des bêtes dans les bases |
| Objets dans la barre, outil vu en main des autres, équipement porté | jalon 11 | §2.6 |
| Chasse qui abat (`waystone:hunting`), bêtes farouches qui bousculent | plus tard, si les questions 1 et 2 changent | tonalité chill |
| Cris, pas et bruits des bêtes | jalon 12 | ambiance sonore |
| Cadence des casses vérifiée par le serveur | jalon 13 | serveur dédié, joueurs inconnus |
| Bêtes et objets ajoutés par un pack ; recettes en données ; maillages glTF | jalon 14 | `animals.json`, `items.json`, archétypes, postes et clés sont prêts |
| Buissons de baies générés | un jalon qui change le relief | il faudrait incrémenter `WORLDGEN_VERSION` |
| Oiseaux qui volent vraiment ; pêche ; sommeil du Passeur | plus tard | coût |
| Bêtes sur la carte | polish | question 9 |

## La suite : vue d'ensemble des jalons (cadrage §8)

- **11. Transports avancés** : radeau agrandissable, monture ou chariot,
  montgolfière ou voilier ; pierre de passage et téléportation entre pierres
  (option du monde) ; **équipement porté** (et, si on le veut, objets dans la
  barre ; outils si l'étape 10 est sacrifiée).
- **12. Ambiance sonore** : pas, blocs, eau, contrées, jour et nuit ; chant des
  pierres ; **voix des bêtes**.
- **13. Serveur dédié et mods serveur** : la simulation des bêtes et l'intérêt
  par zone du jalon 10 y servent tels quels (aucun voxel lu) ; cadence des
  actions au serveur.
- **14. Packs** : reprises R5 à R8 ; bêtes, objets, postes et recettes venus des
  packs (le tirage par rendez-vous les place aussi dans les contrées déjà
  parcourues).
- Ensuite : polish (réglages d'accessibilité, mode photo étendu, pièces de
  tenue).
