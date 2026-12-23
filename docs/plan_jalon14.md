# Jalon 14 « Packs de contenu » : plan de construction

Un **pack** est un dossier d'images et de textes structurés qui ajoute des blocs, des objets, des recettes, des
postes, des bêtes et des pages de carnet à **un monde**, sans aucun programme. L'hôte le choisit à la création
du monde et l'envoie lui-même aux invités, qui acceptent d'un clic. Retirer un pack ne perd rien : ses blocs
deviennent des caisses fantômes, et tout revient quand il revient.

**Base de ce plan.** Lu sur une copie figée du dépôt (jalon 10 aux étapes 1 et 2 sur 12). Le reste du jalon 10
(`docs/plan_jalon10.md`) est pris comme **construit** : registres `Items` et `Animals`, postes par clé,
30 blocs (33 après le socle commun, qui pose les trois du jalon 11). Les numéros de ligne sont ceux de la copie : à revérifier avant l'étape 1. Aucun test, aucune capture,
aucune mesure n'a été lancé pour écrire ce plan (consigne) : tout chiffre de performance est un **objectif à
mesurer**, pas un relevé.

**Unités.** « j » = l'unité de charge des plans précédents (le jalon 10 en compte 20,5), pas une date. Le protocole est noté en
relatif (« +1 »), car l'ordre des jalons 11 à 15 peut changer. « Socle commun » : la courte étape faite juste après
le jalon 10, décrite avec tout ce que plusieurs jalons partagent dans `ordonnancement.md` (§3 et §4).

**Déjà décidé** (`docs/but_personnage_mods.md` §3.4 et §4.6), que ce plan respecte sans y revenir : données
inertes seulement ; packs choisis à la création du monde ; envoyés par l'hôte, avec des plafonds ; caisses
fantômes plutôt que refus d'ouvrir ; packs « monde » à la création seulement, identiques chez tous, dans
l'empreinte du relief ; contenu de base décrit comme un pack quand c'est possible ; **jamais de code envoyé à un
joueur**.

| En bref | |
|---|---|
| Durée | 24,5 j ; 19 j au plus court (§10) |
| Protocole | +1 aux étapes 6, 7, 9 et 10 |
| Format de sauvegarde | reste au 2 ; un champ `packs` et un dossier `packs/` par monde |
| `WORLDGEN_VERSION` | inchangé |
| Mondes sans pack | identiques au pixel et à l'octet près (testé à chaque étape) |

## 1. But, et ce que vit le joueur

### 1.1 En solo

1. Dans le menu, sous « Règles du monde », un bouton **« Packs du monde… »** ouvre la liste des packs trouvés
   dans le dossier `packs` du jeu : nom, auteur, version, licence, poids, une phrase. Une case à cocher par
   pack. Un pack mal fait est grisé, avec la raison en clair (« textures/four.png : 48 × 48, il faut 16, 32 ou
   64 »).
2. Le joueur coche « Le Four à embruns » et crée son monde. Rien d'autre ne change : même île, mêmes règles,
   même totem.
3. À l'établi, une section repliée « Le Four à embruns » propose de monter un four. Le four devient un poste de
   fabrication : verre de mer, lampe de sel, fougasse. La nuit, sur la plage, une bête couverte d'algues remonte
   le sable. Le carnet la note comme les autres.
4. Plus tard, il ouvre le monde sans le pack (retiré dans le menu, ou dossier perdu). Un message le dit une
   fois, ses murs sont des **caisses fantômes** solides, ses sacs gardent leurs lignes. Il remet le pack : tout
   est là, au bloc près.

### 1.2 À plusieurs

1. L'invité n'installe rien. En rejoignant, il voit une carte : « Ce monde utilise 1 pack : *Le Four à embruns*,
   par …, 7 Ko. Ce sont des images et des textes, jamais un programme. » Deux boutons : **Télécharger et
   entrer**, **Retour au menu**. Il lit aussi longtemps qu'il veut : la connexion est fermée pendant ce temps, il
   ne prend la place de personne.
2. Une barre avance (un instant pour un petit pack, environ une minute au plafond de 16 Mo), puis il entre. La
   prochaine fois, rien à télécharger ni à accepter : le pack est reconnu par son empreinte.
3. Refuser ne laisse aucune trace sur son ordinateur.

### 1.3 Pour le créateur, et ce qui ne change pas

Un éditeur de texte et un logiciel de dessin suffisent. Il copie le pack d'exemple, change les noms, clique
« Relire les packs » et voit ses erreurs dans le menu, avec le fichier, la clé et le réglage en cause. L'annexe
C est son guide.

Ne changent pas : les piliers (solo d'abord, chill, serveur autoritaire), les règles du monde, les blocs du jeu,
les pierres de chemin, la Pierre-Mère, le totem. Un pack **ajoute** ; il ne modifie, ne remplace et ne retire
rien du jeu de base. Aucun but du jeu ne dépend d'un pack.

## 2. Ce que j'ai vérifié dans le code

### 2.1 Les blocs sont une liste fixe

- Ids en `const` (`core/blocks.gd:14-50`), `COUNT` (l. 50), `DEFS` (l. 87), `PLACEABLE` (l. 313), `UNLIMITED`
  (l. 323) ; `is_valid` = `0 ≤ id < COUNT` (l. 180), `shown` (l. 186), `text_key` ajoute toujours `waystone:`
  (l. 205), cache `_ids_by_text` (l. 210), `drop_of(id) = id` (l. 427).
- Lus directement hors de `blocks.gd` par `server/server_player.gd:153`, `world/block_library.gd:272, 346, 393`,
  `world/chunk_edits.gd:76, 122`, `world/world_generator.gd:23`, `scenes/game.gd:581`,
  `client/midpoly/midpoly_style.gd:79`, `client/block_icons.gd:42, 55`, `client/journal_panel.gd:857`,
  `client/block_swatch.gd:33`, `client/remote_player.gd:207`, `client/bag_panel.gd:252`,
  `core/block_table.gd:43, 62`, `core/hotbar.gd:26, 41`, `core/journal.gd:325`. **Une quinzaine de fichiers**,
  pas deux cents : les autres usages (`Blocks.STONE`…, environ 1 400 avec les tests) nomment un bloc du jeu et
  restent valables.
- `ChunkEdits` garde déjà l'id d'origine et montre `UNKNOWN` ; fichiers de chunks et canal TYPE en 16 bits ;
  `WS.BASE_BLOCK_IDS` = 1024 (`core/constants.gd:59`), `WS.BLOCK_ID_MAX` = 65535 (l. 63).

### 2.2 L'atlas (R5)

- `ATLAS_TILES` = 16 (`world/block_library.gd:15`) ; `base_tile(id) = (id % 16, id / 16)` (l. 173), `top_tile`
  quatre lignes plus bas (l. 178), quatre cases spéciales à la ligne 8 (l. 35-40) : **64 blocs au plus**, et la
  case vient de l'id.
- Le shader lit déjà le côté de l'atlas dans un paramètre (`atlas_tiles`, `client/midpoly/midpoly_style.gd:182`)
  et les réglages par tuile dans une image `n × 2n` (`build_tile_params`, l. 74-103) : agrandir ne demande pas
  de réécrire le shader.
- Le grain de l'ancien style vient d'**un seul tirage en séquence** (graine 1234, `build_atlas_image`, l. 339) :
  peindre un bloc de plus avant les autres changerait tous les pixels. Les packs se peignent donc après, à part.
- `lib.models` est indexé par l'id (l. 272-280) : un trou dans les ids demande un modèle vide.

### 2.3 Les cas particuliers du rendu (R6)

`block_library.gd:183-205` (herbe, tronc, totem, lanterne) et `_build_style_atlas` (l. 405-426 : planches,
briques, pierre taillée, établi, feu, verre, peints par id) ; `midpoly_style.gd` : `ROCKY` (l. 28, 86), neige
(l. 82), boue (l. 90), sable (l. 92) ; `surface_props.gd:422-450` (`match` sur le dessus), `473`, `488`, `512`,
`520` (tronc et feuillage). Les cas de **règle** (totem, eau, pierres, sous-sol) restent dans le code : un pack
ne les touche pas.

**Piège trouvé** : en mid-poly, tout bloc `look: foliage` prend le matériau effacé près du joueur
(`block_library.gd:274`), remplacé par des boules que `surface_props.gd` ne pose que pour `Blocks.LEAVES`. Un
feuillage de pack serait donc **invisible de près** tant que R6 n'a pas généralisé les boules.

### 2.4 Recettes, postes, carnet, bêtes

- `Recipes.LIST` et `STATIONS` sont des `const` (`core/recipes.gd`) ; lus par `core/journal.gd:331, 354, 362`,
  `client/journal_panel.gd:392`, `client/bag_panel.gd:371` ; `Recipes.find` par `server/game_server.gd:897`.
  `Journal.recipe_key` (l. 340) ajoute toujours `waystone:`.
- `Journal.is_material` parcourt toutes les recettes à chaque appel : à indexer avant d'en avoir 500.
- `BagPanel._rebuild_recipes` reconstruit **toutes** les lignes à chaque changement d'inventaire : même
  remarque. Les nœuds s'appellent `Recipe_<clé>` : un nom de nœud n'accepte pas « : », il faut passer par
  `validate_node_name()` (le carnet le fait déjà à la main, `journal_panel.gd:802`).
- `core/animals.gd` est déjà le bon modèle : `parse(texte, avertissements)`, bornes, `freeze`, espèce inconnue
  neutre. `CarnetContent.parse` aussi, avec les familles (`a.b` prend les textes de `a`).

### 2.5 Sauvegardes

- `BlockTable.check` (`core/block_table.gd:21`) garde les clés inconnues avec leur id et refuse un conflit ; son
  en-tête annonce que « le remappage viendra avec les packs ».
- `WorldSave.from_dict` (`server/world_save.gd:213`) **n'arrête pas** un monde au format plus récent (l. 231 :
  avertissement seulement), mais **refuse** une table de blocs en conflit sans rien réécrire (l. 218). C'est la
  seule serrure qu'une version ancienne respecte ; les packs « monde » s'en servent (§4.13).
- Champs inconnus gardés (`_extra`, `KNOWN_KEYS` l. 59) ; inventaire et barre par clé, inconnus gardés.

### 2.6 Accueil et réseau

- `request_hello` → `receive_hello({"protocol", "world_uid"})` (`game_server.gd:177`) → `request_join` (l. 189)
  → `check_join` (l. 213) → `world_info`. Rien n'est envoyé à un pair avant `request_join` : un invité peut
  rester « en attente » le temps d'un téléchargement sans rien recevoir du jeu. Mais il occupe une des 8
  connexions (`create_server(port, MAX_PLAYERS)`), et tous les contrôles d'entrée sont dans `check_join` : servir
  des colis **avant** donnerait la bande passante de l'hôte à n'importe quel inconnu.
- `scenes/game.gd:131` lance un délai unique de 15 s (`WS.JOIN_TIMEOUT`) qui ramène au menu : il couperait un
  téléchargement ou une lecture de la carte d'accord.
- `World.setup` (`world/world.gd:20-34`) prend la bibliothèque de blocs partagée ; sur un client, il est appelé
  dans `receive_world_info`. Le contenu doit donc être installé **avant** la dernière demande d'entrée.
- Dans le source de Godot (`scene_rpc_interface.cpp:82`), les RPC d'un nœud sont numérotés **par ordre
  alphabétique**. Un RPC ajouté avant `request_hello` ou `request_join` décale leur numéro et casse le message
  « version différente ». Les jalons 10 (`request_eat`, `receive_animals_state`) et 11 (`request_deploy`…) le
  font déjà : le socle commun (`ordonnancement.md` §4, repris du plan du jalon 13) met donc l'accueil sur un
  nœud à part, `Game/Welcome`, qui ne change plus.
  `request_pack_part` et `receive_pack_part` ne vont **jamais** sur ce nœud ; ils sont de toute façon rangés
  après (testé, §6).
- Aucun texte du jeu ne passe par un `RichTextLabel` : pas de balises à injecter.

### 2.7 Caches à vider quand le contenu change

`BlockLibrary` (`_shared_library`, `_shared_materials`, `_structure_materials`), `MidPolyStyle`
(`leaves_material`, `_night_params`, `_dress_material`), `BlockIcons` (`_atlas`, `_icons`),
`FirstPersonArms._block_meshes`, `PasseurMesh._held_cache` (les deux **par id de bloc** : un même id peut
désigner un autre bloc dans un autre monde), `Blocks._ids_by_text`, `CarnetContent._data`, `Animals._registry`
et `_unknown`, et ceux du jalon 10 (`Items`, icônes d'objets, maillages de bêtes).

## 3. Approches comparées

### 3.1 Où vivent les définitions ?

| | A. Tout en données | **B. Façade ★** | C. PCK de Godot |
|---|---|---|---|
| Principe | les blocs du jeu passent aussi en JSON ; plus de `Blocks.STONE` | les blocs du jeu restent dans le code ; ceux des packs s'ajoutent **derrière les mêmes fonctions** (`Blocks.get_def`, `ids()`…) ; recettes, objets, bêtes et carnet du jeu utilisent **exactement** le format des packs | `load_resource_pack` et scènes |
| Coût | ~1 400 usages, tous les `match` | une quinzaine de fichiers | faible |
| Risque | très gros changement pour rien de visible | deux sources de blocs à garder d'accord (testé) | **code exécutable**, fichiers du jeu remplaçables |
| Verdict | non | **retenu** | interdit |

### 3.2 Quel id pour un bloc de pack ?

| | Id tiré de la clé (hachage) | Plage déclarée par le pack | **Table par monde ★** |
|---|---|---|---|
| Collision | possible, impossible à réparer | dès que deux auteurs choisissent la même | jamais |
| Taille de la bibliothèque | jusqu'à 65 536 modèles | grands trous | compacte : 1024, 1025… |
| Déjà en place | non | non | **oui** : `world.json` → `blocks` |

Retenu : la table du monde, remplie par le serveur. Contrepartie : un même pack peut avoir d'autres ids dans un
autre monde ; le contenu s'installe donc **à chaque ouverture de partie** (§4.2).

### 3.3 Agrandir l'atlas

| | **Atlas plus grand, cases distribuées ★** | `Texture2DArray` | Un matériau par pack |
|---|---|---|---|
| Changement | un distributeur de cases, trois tailles possibles | shader, deux styles, radeaux, bras, icônes, UV du modèle cube | aucun shader |
| Coût au dessin | nul (même matériau) | nul | un appel de dessin de plus par pack et par morceau |
| Verdict | retenu | trop de reprises pour le même résultat | plan de secours |

### 3.4 Comment l'invité reçoit les packs

| | **RPC en morceaux, sur son canal ★** | Serveur HTTP de l'hôte | Service en ligne |
|---|---|---|---|
| Pour l'hôte | rien à ouvrir de plus | un second port | un compte, une mise en ligne |
| Hors ligne, réseau local | oui | oui | non |
| Coût d'argent | aucun | aucun | selon le service |

## 4. Architecture, règles, données, réseau

### 4.1 Les pièces

| Fichier | Rôle | Tourne où |
|---|---|---|
| `core/content.gd` (`Content`) | la **photo** du contenu de la partie (blocs, objets, recettes, postes, espèces, textes, éléments générés, packs, empreinte) ; `install`, `reset` ; vide les caches | partout |
| `core/pack_check.gd` (`PackCheck`) | vérifie des fichiers déjà lus en mémoire ; **pur** (ni disque ni nœud) ; rend erreurs et avertissements en français | partout |
| `core/pack_files.gd` (`PackFiles`) | lit un dossier, écrit un dossier (`.tmp` puis renommage), empreinte, colis d'envoi | partout |
| `core/pack_blocks.gd` | réglages JSON d'un bloc → définition de la même forme que `Blocks.DEFS` | partout |
| `world/tile_allocator.gd` | distribue les cases de l'atlas ; pur | client et serveur |
| `world/pack_features.gd` | filons et arbres des packs « monde » ; pur | fils du générateur |
| `server/world_packs.gd` (`WorldPacks`) | packs d'un monde : copie, ajout, retrait, mise à jour, ids | serveur |
| `server/pack_server.gd` (`PackServer`) | envoie les colis, débit plafonné | serveur |
| `client/pack_client.gd` (`PackClient`) | accord, téléchargement, reprise, contrôle | client |
| `client/pack_panel.gd` | « Packs du monde… » | menu |
| `content/waystone/recipes.json` | les recettes du jeu, au format des packs | — |

### 4.2 La photo du contenu : installée une fois, jamais modifiée

```
Hôte (ou solo), dans GameServer.start, AVANT WorldSave.load_or_create :
  1. lire « packs » et « blocks » de world.json sans charger le monde
  2. appliquer la demande du menu (création, ajout, retrait, mise à jour)
  3. lire et vérifier la copie de chaque pack (saves/<monde>/packs/<id>/)
  4. donner un id aux clés de blocs nouvelles (§4.3)
  5. Content.build(...) puis Content.install(photo)
  6. suite inchangée : load_or_create, world.setup…

Invité (détail au §4.12) :
  1. packs manquants → connexion fermée → accord → nouvelle connexion
  2. première demande d'entrée : l'hôte contrôle l'accès, puis donne la table d'ids
  3. téléchargement → vérification complète
  4. Content.build(packs, table d'ids de l'hôte) puis install
  5. dernière demande d'entrée, avec content_hash
```

- **Règle des fils.** `install` **remplace** des dictionnaires en lecture seule, il n'en modifie jamais un.
  `ChunkEdits`, `WorldGenerator` et `SurfaceProps` **prennent leur table à la construction** (comme `_light_ids`
  aujourd'hui) : une tâche de voxels encore en vol après la fin d'une partie finit avec l'ancienne table, sans
  course.
- `install` est refusé (erreur) tant qu'une partie est en cours.
- Même photo que celle déjà en place (même empreinte) : rien à faire, aucun cache vidé. Un monde sans pack garde
  donc exactement le coût d'aujourd'hui.
- `reset()` en quittant vers le menu : contenu du jeu seul.
- Une liste unique `Content.CACHES` nomme chaque classe à vider ; chacune a `forget_content()`. Un test cherche
  les `static var` des fichiers qui lisent `Blocks`, `Items`, `Recipes` ou `Animals` et échoue si l'une n'est ni
  dans la liste ni dans une liste d'exceptions commentée.

**Accesseurs de `Blocks`** (les noms actuels gardent leur sens) :

| Avant | Après |
|---|---|
| `for id in Blocks.COUNT` | `for id in Blocks.ids()` (jeu, puis packs par id croissant) |
| `Blocks.DEFS[id]` | `Blocks.get_def(id)` |
| `Blocks.PLACEABLE` | `Blocks.placeable_ids()` (l'ordre du jeu, puis les packs) |
| `text_key(id)` ajoute `waystone:` | la clé telle quelle si elle a déjà un espace de noms |
| `is_valid(id)` : `id < COUNT` | `id < COUNT`, sinon dans la table des packs (le chemin courant ne change pas) |

`COUNT`, `DEFS` et `PLACEABLE` restent : ce sont **les blocs du jeu**, et les tests qui les figent restent
justes.

### 4.3 Ids : une table par monde

- Un bloc de pack a un id de `WS.BASE_BLOCK_IDS` (1024) à `WS.PACK_BLOCK_ID_MAX` (4095), écrit dans `world.json`
  → `blocks` dès l'installation, **avant** toute pose.
- `BlockTable.allocate(table, clés) -> {table, ajouts, erreur}` (pur) : clés **triées**, id suivant = plus grand
  id de 1024 ou plus déjà présent + 1. Un id n'est **jamais réutilisé**, même quand son pack est retiré : c'est
  ce qui rend la réinstallation sans perte.
- Table pleine : refus clair (« ce monde a déjà connu trop de blocs de packs »), monde inchangé.
- Id sauvegardé = id en mémoire = index du modèle. Pas de remappage à faire dans les chunks.
- L'invité reçoit la table de l'hôte et n'en calcule jamais une.

### 4.4 Atlas : la case n'est plus tirée de l'id (R5)

- `TileAllocator` : côté `n` = 16, 32 ou 64 cases, le plus petit qui suffit. Les **256 premières cases (carré 16
  × 16 en haut à gauche) restent au jeu**, aux mêmes coordonnées et aux mêmes pixels ; `base_tile` et `top_tile`
  ne changent pas. Les packs prennent les cases suivantes, ligne par ligne.
- Demandes triées par clé de bloc puis par face (`side`, `top`, `bottom`) ; deux faces à la même image partagent
  une case. Même entrée, même résultat.
- `BlockLibrary.face_tiles(id)` : inchangé pour le jeu ; pour un pack, les cases distribuées.
  `BlockLibrary.atlas_side()` remplace `ATLAS_TILES` partout où l'on parle du **côté courant**
  (`atlas_size_in_tiles`, `atlas_tiles` du shader, `build_tile_params`, icônes).

| Côté | Image (tuiles de 32 px) | Mémoire vidéo avec réductions | Cases pour les packs |
|---|---|---|---|
| 16 (sans pack) | 512² | 1,3 Mio | 0 |
| 32 | 1024² | 5,3 Mio | 768 (≈ 256 blocs à trois faces) |
| 64 | 2048² | 21,3 Mio | 3 840 |

- Images de pack : 16 px (doublée), 32 px (telle quelle), 64 px (réduite de moitié). Style *blocs* : réduites à
  16 px par moyenne. Collées par `blit_rect`, jamais pixel par pixel.
- Modèles : `lib.models` va jusqu'au plus grand id **vivant** ; tous les trous partagent **un seul** modèle
  vide (le source de Voxel Tools accepte aussi une case nulle, `voxel_blocky_library.cpp`, `bake` ; à préférer si
  la mesure le dit).
- **Porte de décision, au milieu de l'étape 3** : mesurer une bibliothèque de 2 048 modèles, puis de 4 096
  (monde qui a souvent changé de packs). Si 2 048 modèles dépassent 300 ms ou 30 Mo, on baisse
  `PACK_BLOCKS_WORLD_MAX` de 1 024 à 256 et `PACK_BLOCK_ID_MAX` de 4095 à 2047 ; rien d'autre ne change.

### 4.5 Le rendu lit des réglages, plus des ids (R6)

| Réglage nouveau dans `Blocks.DEFS` | Remplace | Valeurs | Ouvert aux packs |
|---|---|---|---|
| `kind` | `ROCKY`, tests sur boue et sable | `plain`, `rock`, `mud`, `sand` | oui |
| `variation` | test sur la neige | nombre | non (déduit de `look`) |
| `pattern` | peintres appelés par id | `planks`, `bricks`, `ashlar`, `bark`, `glass` ; `bench`, `lantern`, `totem`, `fire` réservés au jeu | les cinq premiers |
| `side_tile`, `top_tile`, `bottom` | cases spéciales du tronc, de l'herbe, du totem, de la lanterne | clé de case | déduit (`pattern: bark` met les cernes aux deux bouts) |
| `surface` | `match` de `surface_props.gd:422` | `grass`, `mud`, `glowmoss`, `sand`, `stone` | non en v1 |
| `station` | `Recipes.STATIONS` | `{key, near}` | oui |

- Le tirage de l'ancien style garde son ordre : blocs du jeu d'abord, dans l'ordre des ids, puis les packs avec
  **leur** tirage (graine dérivée de la clé). Test : pixels identiques avant et après.
- Feuillage de pack : les boules sont posées pour tout bloc `look: foliage`, avec sa couleur par instance
  (`INSTANCE_CUSTOM.rgb`, déjà lu par `props.gdshader`) ; le tronc suit la couleur du bois.
- Objets et bêtes : rien à reprendre, le jalon 10 les a déjà faits en réglages.

### 4.6 Recettes, postes (R7 et R8)

- `Recipes.LIST` devient `content/waystone/recipes.json`, au format des packs. `Recipes.list()` lit la photo ;
  `find("planks")` et `find("waystone:planks")` donnent la même recette, donc `request_craft` ne change pas de
  signature.
- Postes : `""` (à la main), `waystone:bench` (établi, totem), `waystone:fire` (feu de camp) ; les formes
  courtes `bench` et `fire` du jalon 10 restent comprises. Un bloc de pack ouvre **son** poste ou sert de poste
  du jeu : `"station": {"key": "waystone:bench"}`.
- Refus composé à partir des données : « il faut être près **d'un four à embruns** ».
- Index calculés dans la photo : recettes par résultat, par ingrédient, par poste.
- **Une recette de pack ne donne que des choses de son pack** (question 7). Ses ingrédients viennent du pack ou
  du jeu. Pas de référence à un autre pack en v1.
- `recipes.json` absent ou illisible : erreur au journal, jeu sans artisanat, monde intact (testé).
- **Condition `needs`** (jalon 11, pierre de passage) : champ facultatif d'une recette, dans la liste fermée
  `Recipes.NEEDS` (`waystone:mother_lit`). Condition inconnue : recette grisée et refusée par le serveur, jamais
  une condition oubliée. Une recette de pack peut l'employer ; `PackCheck` refuse une condition hors liste.

### 4.7 Format d'un pack

Un dossier `user://packs/<id>/`, au nom de l'id du pack :

| Fichier | Contenu | Obligatoire |
|---|---|---|
| `pack.json` | `format` (1), `id`, `kind` (`content` ou `world`), `name`, `version`, `author`, `license`, `description` | oui |
| `blocks.json` | `{"blocks": {clé: réglages}}` | non |
| `items.json` | `{"items": {…}}`, format du jalon 10, plus `icon.image` | non |
| `recipes.json` | `{"recipes": [ {key, in, out, n, station, needs} ]}`, `needs` facultatif (une liste : l'ordre est voulu, un doublon se voit) | non |
| `animals.json` | `{"species": {…}}`, format du jalon 10 | non |
| `carnet.json` | seulement `matieres`, `savoir_faire`, `betes` | non |
| `features.json` | filons et arbres, `kind: world` seulement | non |
| `textures/*.png` | faces (16, 32 ou 64 px), icônes (64 px au plus) | non |
| `LICENSE`, `LISEZMOI.txt` | texte libre, jamais lu par le jeu | non |

**Réglages d'un bloc**

| Réglage | Sens | Bornes, défaut |
|---|---|---|
| `name` | nom affiché | 40 caractères ; obligatoire |
| `color`, `top_color`, `frame` | couleurs `#rrggbb` : style *blocs*, bris, repli si pas d'image | `color` obligatoire |
| `faces` | `{all}` ou `{side, top, bottom}` : noms d'images | sinon peint d'après les couleurs |
| `look` | `natural`, `crafted`, `foliage`, `glass` | `natural` |
| `alpha` | transparence d'un `glass` sans image | 0,2 à 0,9 ; 0,45 |
| `pattern` | motif du jeu, teinté : `planks`, `bricks`, `ashlar`, `bark`, `glass` | aucun |
| `kind`, `speckle` | matière mid-poly ; couleur des pierres de minerai | `plain` ; aucune |
| `light` | `{color, energy, range}` | énergie ≤ 2,0, portée ≤ 12 |
| `emissive` | luit sans éclairer | vrai s'il éclaire |
| `icon` | `cube` ou `lantern` | `cube` (boule pour un feuillage) |
| `station` | `{key, near}` : poste ouvert par le bloc | aucun |
| `cushion`, `family` | jalon 10 : chute amortie, famille d'outils | 0 ; aucune |
| `glean` | objet glané, bloc **généré** seulement | pack « monde » ; ≤ 200 ‰ |
| `sound` | jalon 12, s'il est fait : matière sonore du jeu (`stone`, `wood`, `sand`…) | déduite de `look`, sinon `neutral` |

**Ignorés en v1, avec un avertissement** (réglages d'autres jalons, à ouvrir un par un en les ajoutant ici, à
`PackCheck` et au guide) : blocs `aboard`, `sail`, `clear_above` (jalon 11 : un bloc de pack vaut `both`, il se
pose à terre et à bord), `hum` (12) ; objets `hold`, `use`, `wear` (11), `keep` (15) ; bêtes `mount` (11),
`voice` (12), `hunt` (15).

**Refusés** (pack refusé, avec la raison) : `unbreakable`, `dress`, `dress_base`, `beam`, `mark`, `solid`,
`transparent`, `look: liquid`. Un pack ne peut donc ni poser un bloc que personne ne peut retirer, ni imiter une
pierre de chemin ou une caisse fantôme, ni faire un mur traversable. Tout bloc de pack est solide, cassable et
rend lui-même.

**Clés** : `<id du pack>:<nom>`, minuscules, chiffres et `_`, avec au plus deux suffixes `.xxx` (familles du
carnet). L'id a 3 à 24 caractères et commence par une lettre. Réservés : `waystone`, les noms interdits sous
Windows (`con`, `nul`, `aux`, `prn`, `com1`…). Toute définition d'une clé hors de son espace de noms refuse le
pack.

**Plafonds** (constantes `WS.PACK_*`) :

| Par pack | Par monde |
|---|---|
| 4 Mo, 600 fichiers | 16 Mo, 16 packs |
| 256 Ko par JSON, 12 niveaux d'imbrication | 1 024 blocs vivants |
| 64 Ko par image | 255 espèces, jeu compris (l'indice du jalon 10 tient sur un octet) |
| 256 blocs, 256 objets, 512 recettes, 32 espèces | 8 éléments générés |
| textes : 40 caractères pour un nom, 400 pour une page | |

### 4.8 Vérification : tout refuser d'abord, comprendre ensuite

`PackCheck.check(fichiers: {chemin: octets}) -> {ok, pack, errors, warnings}`, dans cet ordre. La première
famille qui échoue arrête tout : on n'interprète jamais un contenu douteux.

1. **Nombre et poids**, sur les tailles, avant de lire.
2. **Chemins** : comparés à une **liste permise** (`pack.json`, `textures/[a-z0-9_]+.png`…). Pas de nettoyage :
   un chemin absent de la liste est refusé. Donc ni `..`, ni `\`, ni chemin absolu, ni majuscule (macOS et
   Windows les confondent), ni double extension.
3. **JSON** : taille, profondeur comptée sur les octets **avant** `JSON.parse`, UTF-8 valide, dictionnaire à la
   racine, nombres finis.
4. **Images** : signature, premier bloc `IHDR`, carré de 16, 32 ou 64, 8 bits, sans entrelacement ; blocs permis
   `IHDR PLTE tRNS sRGB gAMA pHYs IDAT IEND` ; `IEND` au dernier octet (rien caché derrière). **Ensuite
   seulement** `Image.load_png_from_buffer`, puis dimensions recontrôlées.
5. **Identité** : format connu, id permis, égal au nom du dossier.
6. **Clés, réglages interdits, références** : chaque ingrédient, résultat, poste, présent et image existe ; un
   bloc et un objet n'ont pas la même clé.
7. **Valeurs** : hors bornes, ramenées dans les bornes avec un avertissement (comme `Animals.parse`) ; réglage
   inconnu ignoré avec un avertissement.
8. **Textes** : caractères de contrôle et de sens d'écriture retirés, espaces regroupés, longueur coupée.

**Deux tolérances différentes.** Dans le **dossier du créateur**, un fichier en trop (`.DS_Store`, `dessin.kra`)
est ignoré, nommé dans le menu et **jamais envoyé**. Mais un `.gd`, `.tscn`, `.tres`, `.res`, `.gdshader`,
`.pck`, `.dll`, `.so`, `.dylib`, `.exe`, `.sh`, `.bat` ou un lien symbolique refuse le pack : son auteur a cru
qu'il servirait. Dans un **colis reçu**, tout fichier hors liste refuse le tout.

**Aucune fonction de Godot qui charge une ressource n'est appelée sur un pack** : ni `load`, ni
`ResourceLoader`, ni `ConfigFile`, ni `str_to_var`, ni `bytes_to_var_with_objects`, ni `load_resource_pack`. Un
test cherche ces appels dans les fichiers de packs.

Essayé en Python sur les packs des annexes (`docs/exemples_jalon14/outils/verifier.py`) : les deux packs
passent ; un chemin `../`, un `.tres`, 5 000 crochets ouverts, une image annoncée à 60 000 px, des octets après
`IEND`, une clé `waystone:stone` et un bloc incassable sont refusés, chacun à l'étape prévue.

### 4.9 La vie d'un pack dans un monde

**Le monde garde sa copie** ★ (question 2) : `saves/<monde>/packs/<id>/`, écrite à l'installation. Changer ou
supprimer le dossier `user://packs/<id>` ne touche jamais un monde existant ; copier un monde sur un autre
ordinateur emporte ses packs.

`world.json` gagne un champ (ajouté à `KNOWN_KEYS`, absent sans pack) :

```json
"packs": {
	"active": [{"id": "embruns", "name": "Le Four à embruns", "version": "1.0.0", "kind": "content", "hash": "8b35456e…"}],
	"removed": [{"id": "vergers", "name": "Vergers", "version": "0.3.0", "hash": "…"}]
}
```

| Geste de l'hôte (menu, partie fermée) | Effet |
|---|---|
| **Ajouter** un pack de contenu | copié, ids donnés, prêt à l'ouverture |
| **Retirer** un pack de contenu | passe dans `removed` ; sa copie est mise de côté (`packs/_retires/<id>/`) ; ids gardés pour toujours ; blocs en caisses fantômes |
| **Remettre** | reprend la copie mise de côté et retrouve ses ids par la table : blocs, sacs, barres, carnets reviennent |
| **Mettre à jour** | proposé si `user://packs/<id>` a une autre empreinte, jamais automatique ; un bloc disparu de la nouvelle version devient une caisse fantôme |
| Pack « monde » | choisi à la création ; ni ajout, ni retrait, ni mise à jour |

**Sur un serveur dédié** (jalon 13), pas de menu : `serveur.json` → `packs` est lu à la **création** du monde
seulement. Ensuite, serveur arrêté : `lancer.sh --pack-ajouter=<id>`, `--pack-retirer=<id>` ou
`--pack-maj=<id>`, chacun après une copie du monde. Un id effacé de `serveur.json` par erreur ne retire **jamais**
un pack : une ligne le signale, le monde garde les siens.

**Un `packs` venu d'ailleurs** (monde copié, `world.json` modifié à la main) est contrôlé avant de servir de
chemin : `id` au format du §4.7, `hash` de 64 chiffres hexadécimaux, sinon l'entrée est gardée et ignorée.

**Ordre d'écriture** : copie du pack (`.tmp` puis renommage), puis `world.json`, puis seulement la partie. Un
arrêt brutal entre les deux laisse une copie en trop, jamais un id sans pack.

**Inventaires, barres, carnets, présents des bêtes** : rien de nouveau. Tout est déjà par clé texte et garde
l'inconnu ; ce jalon le prouve par un test d'aller-retour complet.

**Matrice de compatibilité**

| Situation | Résultat |
|---|---|
| Monde d'avant ce jalon | aucun champ `packs` ; s'ouvre à l'identique ; peut recevoir un pack de contenu |
| Monde à packs de contenu, jeu d'un jalon précédent (8 ou plus) | s'ouvre ; caisses fantômes ; `packs` gardé dans `_extra` ; rien de perdu au retour |
| Monde à pack « monde », jeu d'un jalon précédent | **refuse de s'ouvrir**, rien d'écrit (§4.13) |
| Copie d'un pack de contenu absente ou abîmée | reprise dans `user://packs` ou `user://packs_recus` si l'empreinte est la même ; sinon caisses fantômes et message |
| Copie d'un pack « monde » absente ou abîmée | même reprise ; sinon refus d'ouvrir, rien d'écrit |
| Pack au `format` 2 (jeu plus récent) | pack refusé, message « fait pour une version plus récente du jeu » |

### 4.10 Caisses fantômes : dire laquelle

La caisse existe déjà. On ajoute son **origine** : l'id est cherché dans la table du monde, la clé donne l'id du
pack, `packs` donne son nom. Le refus devient « bloc inconnu (du pack *Le Four à embruns*, absent) : gardé tel
quel ». À l'entrée, chaque joueur voit une fois : « Il manque un pack à ce monde : *Le Four à embruns*. Ses
blocs attendent en caisses fantômes. » (`world_info` → `absent_packs`, liste de noms).

### 4.11 Bêtes, objets et carnet venus d'un pack

- **Bêtes** : `Animals.parse` sur `animals.json`, puis fusion. Le tirage du jalon 10 place les espèces par clé :
  un pack ajouté ne change que les cellules qu'il gagne, et le retirer les rend. L'indice sur un octet est
  distribué par le serveur dans `world_info["animals"]["species"]`, déjà prévu.
- **Objets** : `food` et `material` ; pas d'outil en v1. Icône : image du pack, sinon une forme du jeu.
- **Carnet** : textes fusionnés, catégories permises seulement. Un pack n'ajoute ni piste, ni étape, ni
  fragment, ni contrée, ni pierre : le fil du jeu reste celui du jeu. L'étape « toutes les bêtes » ne compte que
  `waystone:` (déjà écrit au plan 10). Dans chaque onglet, les entrées de packs viennent à la fin, sous « D'un
  pack : … ».
- **Offrandes et pierres de packs** : écartées. Une pierre qui demanderait un objet de pack resterait éteinte si
  le pack partait.

### 4.12 Réseau

| Message | Sens | Ce qui change | Étape |
|---|---|---|---|
| `receive_hello(info)` | serveur → invité | champ `packs` (id, nom, auteur, version, licence, sorte, poids, empreinte) ; dans la **seconde** réponse seulement (`need_packs: true`) : `pack_blocks` (clé → id), `content_hash` | 6 |
| `request_join(data)` | invité → serveur | champ `content_hash`, vide à la première demande | 6 |
| `world_info` | serveur → invité | champ `absent_packs` | 7 |
| `request_pack_part(pack_hash: String, part: int)` | invité → serveur | nouveau, canal `WS.PACK_CHANNEL` (2) | 9 |
| `receive_pack_part(pack_hash: String, part: int, data: PackedByteArray)` | serveur → invité | nouveau, même canal | 9 |

- **Signatures de `request_hello`, `receive_hello`, `request_join` : inchangées** (champs de dictionnaire).
  `PROTOCOL_VERSION` : **+1** à chacune des étapes 6, 7, 9 et 10, à partir de la valeur du moment.
- `content_hash` : SHA-256 des couples (id, empreinte) des packs triés et de la table de leurs blocs (packs
  retirés exclus). Vide sans pack. `check_join` compare : une différence refuse l'entrée en clair.
- **Empreinte d'un pack** : SHA-256 de `"WSPK1\n"` puis, par chemin trié, chemin, octet nul, taille (u32),
  SHA-256 du fichier. Indépendante du dossier, de la date et de l'ordinateur.
- **Colis** : en-tête, index JSON des fichiers (chemin, taille, empreinte, 64 Ko au plus), puis les fichiers
  bout à bout. **Sans compression** : pas de bombe de décompression, et les PNG sont déjà compressés. Morceaux
  de 32 Ko.

**Déroulé chez l'invité** (monde sans pack : l'accueil d'aujourd'hui, en un tour)

1. `receive_hello` : protocole, puis liste des packs **nettoyée et plafonnée** avant tout affichage : `id` et
   empreinte au format exact **avant** de servir de chemin, sinon refus. Total annoncé au-dessus de 16 Mo : refus,
   retour au menu.
2. Packs déjà là (même empreinte dans `user://packs_recus/<empreinte>/` ou `user://packs`) : revérifiés puis
   utilisés, sans question ; on passe au point 4.
3. Sinon, le client **ferme la connexion** et montre la carte d'accord. « Télécharger et entrer » note l'accord
   (par empreinte) et se reconnecte ; « Retour au menu » n'écrit rien. C'est `Session.ask_then_rejoin`, la
   fonction commune aux jalons 13, 14 et 15 : une seule fermeture, et les packs demandés **en dernier**, après
   « monde connu ailleurs » (13) et *Sans retour* (15).
4. Demande d'entrée avec `content_hash` vide. L'hôte fait **tous** ses contrôles, dans l'ordre fixé au plan du
   jalon 13 (§4.9 : version, bannis, place, liste ou code, *Sans retour*, identité ; les packs en dernier).
   Refus : la raison, comme d'habitude. Accepté : l'invité est « en arrivée », il occupe sa place, et reçoit une
   `receive_hello` de plus avec la table des blocs. Un code d'invitation est réservé, pas encore consommé. Pour un
   pseudo nouveau, la demande de preuve du 13 s'intercale avant : trois demandes d'entrée en tout.
5. Téléchargement de ce qui manque : 8 morceaux demandés d'avance ; chaque morceau doit avoir exactement la
   longueur attendue ; annulation possible à tout moment ; le délai de 15 s repart à chaque morceau ; 20 s sans
   rien recevoir : message et retour au menu.
6. Empreinte, puis `PackCheck` complet **chez l'invité** : on ne croit jamais l'hôte sur parole.
7. Écriture (`.tmp` puis renommage), `Content.install`, **dernière** demande d'entrée avec `content_hash` ;
   l'hôte ne refait que ce contrôle-là (l'accès et l'identité sont acquis pour cette connexion), envoie
   `world_info` et consomme le code.

**Côté serveur** (`PackServer`) : sert seulement les packs actifs du monde, et **seulement à un invité en
arrivée** ; toute autre demande est ignorée. 256 Ko/s par invité et 512 Ko/s au total ; 16 demandes en attente au
plus par invité, le reste est ignoré ; colis préparés une fois en mémoire. Un canal à part évite qu'un colis
bloque les messages du jeu. Un invité en arrivée qui ne demande rien pendant `WS.ARRIVAL_IDLE_TIMEOUT` (20 s,
la constante du jalon 13) est coupé.

**Ce que l'empreinte prouve, et ce qu'elle ne prouve pas.** Elle prouve que le fichier est bien celui que l'hôte
annonce, pas que l'hôte est honnête : la liaison ENet n'est pas chiffrée. La sûreté vient des formats inertes et
de la vérification, pas de l'empreinte.

**Packs reçus** : gardés par empreinte, 256 Mo au plus (le plus anciennement utilisé part), bouton « Vider les
packs reçus ». Jamais mêlés à `user://packs` : un pack reçu ne se propose pas pour ses propres mondes sans un
geste (« Ajouter à mes packs »).

### 4.13 Packs « monde » : filons et arbres

**Deux gabarits seulement**, avec les formes et les bornes du jeu : `ore` (gisement en losange dans la pierre)
et `tree` (tronc de 4 à 6, couronne du jeu). Ni relief, ni contrée, ni bloc de surface.

```json
{"key": "ambrine:filon", "type": "ore", "block": "ambrine:roche_ambree",
 "regions": ["waystone:mountains"], "per_mille": 140, "radius": [1, 1], "depth": 8}
```

- **Le jeu passe d'abord.** Un élément de pack ne se tire que dans une cellule que le jeu a laissée **vide**.
  Même seed avec ou sans pack : mêmes arbres, même charbon, mêmes collines ; il y a seulement des choses en
  plus.
- Tirage par élément : `hash2(sel dérivé de la seed et de la clé, cellule)`, entiers seulement. Si plusieurs
  gagnent la même cellule, le plus petit hachage l'emporte, puis la clé : l'ordre des packs ne compte pas.
- Part attendue avec l'annexe B : 7,7 % des cellules de gisement en montagne (0,55 vide × 0,14), 8,6 % des
  cellules d'arbre en plaine.
- `WorldShape.new(seed, extras := null)` : un `WorldShapeExtras` en lecture seule (champ `features` ici ; le
  jalon 13 y mettrait ses colonnes fragiles, si son étape 1 trouve un écart). **Un seul point d'entrée** pour l'arbre et le filon d'une colonne,
  utilisé par `world_generator.gd:135-155`, `world_shape.gd:248-252`, `waystone_sites.gd:115`,
  `herd_sites.gd:146`, `surface_props.gd:367, 485` et les outils. Un appelant oublié donnerait un arbre
  fantôme : test « chunk généré = `block_at` » avec le pack d'exemple.
- Un bloc généré ne peut ni éclairer ni être un poste : les lumières et les postes se cherchent dans
  `ChunkEdits` (règle existante). `PackCheck` le refuse.
- **Empreinte du relief** : les packs « monde » (empreinte et ids de leurs blocs) s'ajoutent aux valeurs de
  `fingerprint_values()`, seulement s'il y en a : les empreintes actuelles ne bougent pas.
- **Serrure pour les versions anciennes** : une version d'avant ce jalon ouvrirait ce monde avec un sol
  différent sous les constructions. On écrit donc dans `blocks` une entrée
  `"waystone:pack_de_monde_jeu_plus_recent_requis": 1`. Un jeu ancien y voit un conflit d'id et refuse sans rien
  écrire (§2.5) ; ce jeu la connaît, la retire avant `check` et la réécrit à chaque sauvegarde. Testé avec la
  copie de l'ancien `check`.

### 4.14 À l'écran

- **Menu** : bouton « Packs du monde… (1) » sous les cartes de règles. Panneau : liste, cases, poids total,
  erreurs, « Relire », « Ouvrir le dossier des packs », « Packs reçus : 12 Mo, vider ». Pour un monde existant :
  Ajouter, Retirer, Mettre à jour ; pack « monde » avec un cadenas dessiné et « fixé à la création ». Retirer
  demande une confirmation qui dit le vrai : « Ses blocs deviennent des caisses fantômes. Rien n'est perdu :
  remets le pack pour les retrouver. »
- **Sac** : blocs et objets de packs après ceux du jeu ; l'information d'un bloc finit par « pack : Le Four à
  embruns ». Recettes : une section repliable par pack ; seule la section ouverte est construite.
- **Icônes** : à l'arrivée, seulement les blocs du jeu et ceux de la barre ; les autres à l'ouverture du sac,
  par lots, avec un carré de couleur en attendant.
- Noms de nœuds par `validate_node_name()` ; touches par `KeyLabels`, dans les textes de packs aussi.

### 4.15 Constantes `WS` (un seul bloc, en fin de fichier)

`PACK_FORMAT` 1 ; dossiers `PACKS_DIR`, `PACKS_RECEIVED_DIR` ; un plafond par ligne du tableau du §4.7
(`PACK_…_MAX`, `PACKS_…_MAX`) ; `PACK_IMAGE_SIDES` et `ATLAS_SIDES` [16, 32, 64] ; `PACK_BLOCK_ID_MAX` 4095 ;
envoi : `PACK_CHANNEL` 2, `PACK_PART_BYTES` 32 768, `PACK_WINDOW` 8, `PACK_RATE_PEER`, `PACK_RATE_TOTAL`,
`PACK_QUEUE_MAX` 16, `ARRIVAL_IDLE_TIMEOUT` 20 (partagée avec le jalon 13) ; `FEATURE_SALT` = 17, réservé par le
socle commun et **jamais changé ensuite**.

## 5. Performances

Objectifs à mesurer avec `tools/pack_bench.gd` (nouveau) et `tools/mesh_cost.gd`, sur la machine de référence du
jalon 10.

| Sujet | Coût attendu | Objectif |
|---|---|---|
| **Monde sans pack** | une comparaison d'empreinte à l'ouverture | aucune différence mesurable, pixels identiques |
| Ouvrir un monde avec « embruns » | 13 fichiers, 7 Ko, 5 images collées | +100 ms au plus |
| Ouvrir au plafond (16 packs, 1 024 blocs) | vérification, images, bibliothèque | 1,5 s au plus, avec un texte d'attente |
| Bibliothèque de 2 048 modèles | porte de décision de l'étape 3 | 300 ms, 30 Mo |
| Images par seconde, mémoire vidéo | même matériau, atlas plus grand (§4.4) | à ±2 % près ; 21,3 Mio au plus |
| Génération d'un chunk, pack « monde » | un hachage par cellule vide et par élément, une colonne de plus par gisement gagné | +3 % au plus |
| `is_valid`, `get_def` pour un bloc du jeu | un test de borne, comme aujourd'hui | inchangé |
| Ouvrir le sac avec 500 recettes | une section construite | 50 ms au plus |
| Téléchargement | 256 Ko/s par invité | « embruns » : instantané ; 4 Mo : 16 s ; 16 Mo : 64 s |
| Hôte pendant un envoi | au plus 16 morceaux par seconde | aucun à-coup dans F3 |

## 6. Tests

Fichier à part `tests/pack_tests.gd`, appelé par **une ligne** de `tests/run_tests.gd` (moins de conflits avec
les autres jalons). Les packs d'exemple sont lus dans `exemples/packs/`. Les dossiers de packs sont redirigés
pendant les tests (`PackFiles.root`, comme `Session.profile`) : jamais les vrais.

### Tests figés à revoir

| Où | Ce qu'il fige | Étape | Devient |
|---|---|---|---|
| l. 835-854, 902 (`COUNT`, `DEFS`, modèles) | nombre de blocs du jeu | 1 | inchangé sans pack |
| l. 936, 6169-6192, 7369-7373, 12188 (`Recipes.LIST`, `STATIONS`) | listes en `const` | 2 | `Recipes.list()`, `Recipes.station_blocks(clé)` |
| l. 6623 (`unknown_origin`) | texte « d'un pack absent » | 7 | garde « pack », nom en plus |
| l. 7042, 7054 (table = celle du jeu) | table sans packs | 6 | inchangé sans pack |

### Étape 1 : registre
- Sans pack : `ids()` = 0 à `COUNT - 1` ; `placeable_ids()` = `PLACEABLE` ; empreinte vide.
- Installer un faux bloc 1024 : `is_valid`, `get_def`, `text_key`, `id_of`, `shown` ; puis `reset` : il
  redevient inconnu et ses octets de chunk n'ont pas bougé.
- Deux parties de suite dans le même processus, le même id pour deux blocs : icône, bloc tenu et modèle sont
  ceux de la partie en cours.
- Table capturée : un `ChunkEdits` d'avant `reset` répond encore comme avant.
- Caches : aucun `static var` oublié (§4.2).

### Étape 2 : recettes
- `recipes.json` = l'ancienne liste, recette par recette (copie figée dans le test).
- `find("lantern")` = `find("waystone:lantern")` ; clé inconnue : `{}` ; fichier absent : jeu sans artisanat,
  monde ouvert, message au menu.
- Postes : établi, totem, feu de camp ; refus composé.

### Étapes 3 et 4 : atlas et réglages
- **Pixels des 256 premières cases identiques** (SHA-256 des deux atlas, relevés avant la reprise) ; image des
  réglages identique pour le jeu.
- Distributeur : aucune case en double, aucune dans le carré du jeu, ordre indifférent, taille minimale,
  débordement refusé.
- Ids à trous (1024, 1500) : modèle vide partagé, `build_mesh` sans erreur, radeau et bras compris.
- Aucun `Blocks.X` dans `midpoly_style.gd`, dans les peintres ni dans le feuillage de `surface_props.gd`
  (recherche dans le source).
- Feuillage de pack posé : une boule à sa couleur ; jamais invisible de près.

### Étape 5 : vérification
- Les deux packs d'exemple passent sans avertissement.
- **Corpus hostile**, un cas par ligne : chemin `..`, `\`, absolu, majuscule, nom Windows, double extension,
  `.gd`, `.tres`, lien symbolique ; 601 fichiers ; 4 Mo + 1 ; JSON trop gros, trop profond, tronqué, tableau à
  la racine, `1e999` ; PNG sans signature, 60 000 px, non carré, entrelacé, bloc `zTXt`, octets après `IEND` ;
  clé du jeu, clé d'un autre pack, doublon de recette, bloc et objet homonymes ; `unbreakable`, `mark`, `beam` ;
  recette vers une clé absente ; poste inconnu ; texte de 100 000 caractères ; caractères de sens d'écriture.
- Une image dont seules les données compressées sont abîmées fait écrire une `ERROR:` au moteur, que
  `run_tests.sh` compte comme un échec : ce cas se contrôle à la main avec `tools/pack_check.gd`.
- Aucun appel de chargement de ressource dans les fichiers de packs.
- Deux lectures donnent la même définition, octet pour octet.

### Étapes 6 et 7 : dans un monde
- `allocate` : tri, suite, jamais réutilisé, table pleine, clé déjà connue.
- Créer avec « embruns », poser, fabriquer au four, sauver, rouvrir : tout y est.
- **Aller-retour sans perte** : poser les cinq blocs, remplir sac et barre, noter le carnet, recevoir un
  présent ; retirer le pack, jouer, sauver, fermer ; fichiers de chunks **identiques à l'octet**, entrées des
  joueurs intactes ; caisse incassable et irremplaçable ; remettre : ids, blocs, sac, barre, carnet, recettes et
  poste reviennent.
- Mise à jour qui retire un bloc : caisse ; retour à l'ancienne version : bloc.
- Copie du monde abîmée : reprise par empreinte, sinon caisses.
- Monde à packs ouvert par la version précédente (simulée : `reset` et `KNOWN_KEYS` sans `packs`) : `packs`
  réécrit tel quel.
- Arrêt entre la copie et `world.json` : monde ouvrable.

### Étape 8 : bêtes, objets, carnet
- Traîne-varech : seulement sur la plage ; cellules des autres espèces inchangées sauf celles qu'il gagne ;
  présent, mémoire, page ; « toutes les bêtes » sans lui.
- Catégorie interdite dans un `carnet.json` : ignorée avec avertissement. Manger une fougasse en *Voyage*.

### Étape 9 : envoi
- Colis : aller-retour ; index mensonger (taille, somme, chemin) refusé ; morceau trop long, trop court, en
  double, hors bornes.
- `PackServer` : pack d'un autre monde refusé ; débit et file respectés (horloge simulée) ; **pair non accepté :
  aucun octet de pack, aucune table de blocs**.
- Liste annoncée par l'hôte avec `id` ou empreinte contenant `../`, `/` ou une majuscule : refus avant tout accès
  au disque.
- Invité en arrivée muet 20 s : coupé, place rendue ; carte d'accord ouverte : aucune connexion.
- `request_pack_part` et `receive_pack_part` rangés **après** `request_join` et `receive_join_refused`.

### Étape 10 : packs « monde »
- Chunk généré = `block_at` sur 12 seeds, bords de contrée compris.
- **Sans les blocs du pack, le terrain est celui du jeu** : tout bloc différent est de l'air ou de la pierre
  devenus tronc, feuille ou filon.
- Empreinte : inchangée sans pack ; différente avec ; indifférente à l'ordre des packs.
- Pierres et troupeaux jamais dans un arbre de pack.
- Serrure : l'ancien `check` refuse, le nouveau ouvre, rien n'est écrit au refus.

### Test réseau
Troisième scénario de `tools/run_net_test.sh`, rôles `packs_host` et `packs_client` de `tests/net_peer.gd` :
1. l'invité sans pack **refuse** : retour au menu, dossier des packs reçus vide, aucune connexion ouverte ;
2. il **accepte** : nouvelle connexion, colis reçu, vérifié, entrée ; il voit un four posé par l'hôte, en pose un, fabrique une
   fougasse ;
3. il revient : aucune demande de morceau ;
4. l'hôte (mode test) envoie un morceau abîmé : empreinte fausse, message clair, rien d'écrit ;
5. empreinte de contenu fausse dans `request_join` : refus en clair ;
6. avec « ambrine » : même empreinte de relief des deux côtés.

## 7. Captures

Noms `14…` dans `tools/screenshot.gd`, en mid-poly et, si noté (b), en style *blocs*.

| Capture | Ce qu'on doit y voir |
|---|---|
| `14a_menu_packs` | la liste, un pack coché, un pack refusé avec sa raison |
| `14b_blocs_embruns` (b) | les cinq blocs sur la plage, à côté de pierre, planches et verre du jeu |
| `14c_four_nuit` | le four éclaire, lampes de sel, bras avec un bloc de pack en main |
| `14d_sac_section_pack` | section « Le Four à embruns », icônes, « il faut être près d'un four à embruns » |
| `14e_traine_varech` (b) | la bête à la nuit, présent prêt |
| `14f_carnet_pack` | la page de la bête, « D'un pack : … » |
| `14g_caisses_fantomes` | le même mur que `14b`, pack retiré, message nommant le pack |
| `14h_accord` | la carte de l'invité ; puis la barre |
| `14i_trembles` (b) | trembles en plaine, de près (boules dorées) et de loin |
| `14j_filon` | filon d'ambrine en coupe, à côté du charbon |
| `14k_sans_pack` | même vue qu'une capture d'un jalon précédent, identique |

## 8. Étapes (un commit chacune, messages en français)

**Ordre.** D'abord les reprises, invisibles et sans effet de bord (1 à 4) : si elles changent un pixel ou un
octet, on le sait avant d'avoir un seul pack. Puis la vérification, pure (5). Puis un monde à packs, en solo (6
à 8). Puis l'envoi (9). Les packs « monde » en dernier (10) : le plus risqué et le plus facile à remettre.

| # | Commit | Fichiers principaux | Protocole | Durée |
|---|---|---|---|---|
| 1 | « Jalon 14 : registre de contenu, blocs lus par accesseurs » | `core/content.gd`, `core/blocks.gd`, les 14 fichiers du §2.1, `forget_content()` des caches, `tests/pack_tests.gd`, une ligne dans `tests/run_tests.gd` | — | 2 j |
| 2 | « Jalon 14 : recettes et postes du jeu en données » | `content/waystone/recipes.json`, `core/recipes.gd`, `core/journal.gd`, `server/game_server.gd` (`handle_craft`), `server/journal_keeper.gd`, `client/bag_panel.gd`, `client/journal_panel.gd`, `client/hud.gd` | — | 1,5 j |
| 3 | « Jalon 14 : la case de l'atlas ne dépend plus de l'id » (porte de décision) | `world/tile_allocator.gd`, `world/block_library.gd`, `client/midpoly/midpoly_style.gd`, `client/block_icons.gd`, `tools/pack_bench.gd`, `tools/mesh_cost.gd` | — | 2,5 j |
| 4 | « Jalon 14 : les cas particuliers du rendu deviennent des réglages » | `core/blocks.gd`, `world/block_library.gd`, `client/midpoly/midpoly_style.gd`, `client/midpoly/surface_props.gd` | — | 2 j |
| 5 | « Jalon 14 : lire et vérifier un pack » | `core/pack_check.gd`, `core/pack_files.gd`, `core/pack_blocks.gd`, `core/constants.gd`, `exemples/.gdignore`, `exemples/packs/embruns/`, `tools/pack_check.gd` | — | 2,5 j |
| 6 | « Jalon 14 : un monde avec des packs (menu, ids, copie) » | `server/world_packs.gd`, `core/block_table.gd`, `server/world_save.gd`, `server/game_server.gd` (`start`, accueil), `scenes/game.gd`, `core/session.gd`, `client/pack_panel.gd`, `scenes/main.gd`, `scenes/main.tscn`, `client/bag_panel.gd`, `client/item_icons.gd` | **+1** | 3 j |
| 7 | « Jalon 14 : retirer, remettre et mettre à jour un pack sans rien perdre » | `server/world_packs.gd`, `core/blocks.gd` (`unknown_origin`), `server/game_server.gd`, `scenes/game.gd`, `client/pack_panel.gd` | **+1** | 1,5 j |
| 8 | « Jalon 14 : bêtes et pages de carnet venues d'un pack » | `core/animals.gd`, `core/carnet_content.gd`, `core/content.gd`, `client/journal_panel.gd`, `client/animals/` (cache des maillages) | — | 1,5 j |
| 9 | « Jalon 14 : l'hôte envoie ses packs, avec l'accord du joueur » | `server/pack_server.gd`, `client/pack_client.gd`, `client/pack_consent.gd`, `server/game_server.gd`, `scenes/game.gd` (délai), `tests/net_peer.gd`, `tools/run_net_test.sh` | **+1** | 3 j |
| 10 | « Jalon 14 : packs monde, filons et arbres » | `world/pack_features.gd`, `world/world_shape.gd`, `world/world_generator.gd`, `world/waystone_sites.gd`, `world/herd_sites.gd`, `client/midpoly/surface_props.gd`, `core/block_table.gd` (serrure), `exemples/packs/ambrine/` | **+1** | 3,5 j |
| 11 | « Jalon 14 : guide des créateurs » | `docs/guide_packs.md`, `exemples/packs/LISEZMOI.txt`, relecture des deux packs | — | 1 j |
| 12 | « Jalon 14 : documentation et captures » | `CLAUDE.md`, `README.md`, `docs/cadrage.md`, `tools/screenshot.gd` | — | 0,5 j |

**Durée : 24,5 j**, contre « 3 à 4 semaines » (15 à 20 j) au cadrage. L'écart vient des packs « monde » et de
l'envoi ; le détail de `but_personnage_mods.md` (§3.3, option 2) donnait déjà 5 à 7 semaines.

**Jouable à chaque étape.** Après l'étape 6 et avant la 9, un invité qui n'a pas les mêmes packs est refusé en
clair : « Ce monde utilise des packs que tu n'as pas : Le Four à embruns. Demande-les à l'hôte. »

## 9. Critères d'acceptation

1. `tools/run_tests.sh` et `tools/run_net_test.sh` : 0 échec, aucune ligne `ERROR:`.
2. Sans pack : atlas, réglages par tuile, `world.json`, empreinte du relief et capture `14k` identiques à avant
   le jalon.
3. Le pack d'exemple s'installe en le copiant dans le dossier et en cochant une case. Aucun redémarrage.
4. Ses 5 blocs se posent, se cassent et se rendent ; ses 8 recettes se font ; son four est un poste ; ses 3
   objets, sa bête et ses pages apparaissent, en mid-poly et en style *blocs*.
5. Retirer, jouer, sauver, remettre : chunks identiques à l'octet, inventaires, barres et carnets identiques.
6. Une caisse fantôme nomme son pack, ne se casse pas et ne se remplace pas.
7. Un invité sans rien refuse et ne garde rien, ou accepte et joue ; à sa deuxième visite, aucune question et
   aucun octet de pack.
8. Un morceau abîmé, une taille mensongère ou un fichier hors liste : retour au menu avec la raison, rien
   d'écrit.
9. Tout le corpus hostile est refusé, sans plantage et sans fichier créé.
10. Aucun appel qui charge une ressource Godot dans les fichiers de packs (test).
11. Un hôte à 8 joueurs garde ses performances pendant un envoi (F3).
12. Pack « monde » : chunk = `block_at` sur 12 seeds, même empreinte chez l'hôte et l'invité.
13. Un jeu d'avant ce jalon refuse un monde à pack « monde » sans rien écrire, et ouvre un monde à packs de
    contenu sans rien perdre.
14. Le guide suffit : une personne qui ne connaît pas le code ajoute un bloc et sa recette en moins de 30
    minutes avec l'annexe C.

## 10. Si le jalon déborde (ordre de sacrifice)

| Ordre | On retire | Gain | Ce qui reste |
|---|---|---|---|
| 1 | « Ajouter à mes packs », vider les packs reçus à la main (le plafond reste) | 0,25 j | tout |
| 2 | Images de 16 et 64 px (32 seulement) | 0,25 j | tout |
| 3 | Mise à jour d'un pack dans un monde existant | 0,5 j | ajouter, retirer, remettre |
| 4 | Bêtes venues d'un pack | 1 j | leurs données acceptées, ignorées avec un avertissement |
| 5 | Packs « monde » (étape 10), reportés à un jalon court | 3,5 j | tout le contenu |

Total : 5,5 j, soit **19 j**. **Jamais sacrifiés** : la vérification, les caisses fantômes et l'aller-retour
sans perte, l'accord du joueur, l'identité au pixel sans pack.

## 11. Risques et parades

| Risque | Parade |
|---|---|
| Un pack fait exécuter du code | formats inertes, liste permise de chemins, aucun chargement de ressource, test qui le cherche |
| Un PNG piégé vise une faille du décodeur | dimensions et blocs contrôlés avant décodage, 64 Ko au plus ; suivre les versions de Godot |
| L'hôte envoie des images choquantes | l'accord affiche pack et auteur avant tout téléchargement ; « Vider les packs reçus » ; pas de modération possible en pair à pair, dit dans le guide |
| Une course avec les fils de voxels au changement de contenu | dictionnaires remplacés, jamais modifiés ; tables prises à la construction ; test |
| Un cache oublié montre le bloc d'un autre monde | liste unique et test qui cherche les `static var` |
| Les reprises 1 à 4 changent le jeu sans pack | empreintes d'atlas relevées **avant** l'étape 1 ; capture `14k` ; un commit par reprise |
| La bibliothèque de 2 048 modèles coûte trop | porte de décision à l'étape 3, plafond à 256 blocs |
| Un feuillage de pack invisible de près | traité à l'étape 4, testé |
| `recipes.json` oublié à l'export (les JSON ne partent pas par défaut, `README.md:201`) | message rouge au menu si un fichier du jeu manque ; le filtre `content/*.json` déjà demandé le couvre |
| Godot importe les PNG d'exemple | `exemples/.gdignore` ; packs livrés à côté du jeu |
| Un joueur croit avoir perdu sa maison | la caisse nomme le pack ; confirmation claire au retrait ; copie gardée dans le monde |
| Un pack déséquilibre le jeu | aucun but ne dépend d'un pack ; c'est le choix de l'hôte ; avertissement au-delà de 500 ‰ pour une bête |
| Conflits avec les autres jalons en parallèle | tableau du §14 ; tests et constantes en blocs séparés |
| Les créateurs demandent du soutien | format numéroté, erreurs lisibles dans le menu, guide court ; aucune promesse au-delà du format 1 |
| Un pack copie un autre jeu | le guide et le menu rappellent : seulement ce que tu as fait ou eu le droit d'utiliser ; champ `license` obligatoire |

## 12. Questions à trancher

**Tranché le 22 décembre 2026 : les choix ★ sont retenus**
(`docs/ordonnancement.md` §9).

Chaque ★ permet de construire sans attendre la réponse.

1. **Packs « monde » dans ce jalon ?** ★ Oui, en dernière étape, reportables sans rien casser (3,5 j). Sinon :
   un jalon court plus tard. *Importance haute.*
2. **Le monde garde une copie de ses packs ?** ★ Oui (quelques Ko à 16 Mo par monde) : un monde s'ouvre
   toujours. Sinon : référence seule, plus léger, mais des caisses dès qu'un dossier est rangé. *Haute.*
3. **Comment distribuer les packs ?** ★ Un simple dossier à partager, gratuit et sans compte. Autres voies, plus
   tard et en plus : page itch.io (compte gratuit), mod.io (compte et règles du service), Steam Workshop
   (demande d'être sur Steam, donc payant). *Moyenne.*
4. **Sous quelle licence ?** ★ Le format, le guide et les packs d'exemple en CC0 (libres de tout usage), pour
   que les créateurs partent de là. La licence du **code du jeu** est une autre décision, qui ne bloque rien
   ici. *Moyenne.*
5. **L'accord de l'invité à chaque nouveau pack ?** ★ Oui, une fois par pack et par version. Sinon :
   téléchargement automatique, plus rapide mais sans choix. *Moyenne.*
6. **Taille des images ?** ★ 32 px conseillés, comme le style mid-poly ; 16 et 64 acceptés et convertis. Passer
   à 64 px partout coûterait quatre fois plus de mémoire vidéo. *Moyenne.*
7. **Un pack peut-il changer le jeu de base ?** ★ Non : il ajoute, et ses recettes ne donnent que ses propres
   choses. Sinon : recettes de rechange pour les blocs du jeu, au risque de casser la progression. *Moyenne.*
8. **Installer depuis un `.zip` ?** ★ Pas dans ce jalon : on décompresse soi-même. Le faire bien (index du zip
   relu à la main, tailles vérifiées avant décompression) coûte environ 1 j. *Basse.*
9. **Plafonds ?** ★ 4 Mo par pack, 16 Mo par monde : une minute d'attente au pire. *Basse.*
10. **Le pack d'exemple dans le jeu ?** ★ Livré à côté, dans `exemples/`, jamais coché tout seul. Sinon :
    proposé d'office dans la liste. *Basse.*
11. **Pièces de tenue venues de packs** (« packs d'apparence », feuille de route) ? ★ Après ce jalon :
    l'apparence vient du profil du joueur, pas du monde, et demande un envoi dans l'autre sens (invité → tous).
    *Basse.*
12. **Un pack qui dépend d'un autre ?** ★ Non en v1 : seulement le jeu et soi-même. *Basse.*

## 13. Règles à ajouter à `CLAUDE.md` (dernier commit)

- **Contenu** : `core/content.gd` tient la photo du contenu de la partie, installée avant
  `WorldSave.load_or_create` (serveur) ou `request_join` (client), jamais modifiée ensuite, jamais installée
  pendant une partie. Tout `static var` qui dépend du contenu a un `forget_content()` dans `Content.CACHES`
  (testé).
- **Blocs** : parcourir `Blocks.ids()` et `Blocks.placeable_ids()`, jamais `COUNT`, `DEFS` ou `PLACEABLE` hors
  de `core/blocks.gd` et des tests. Du code qui tourne dans un fil prend sa table à la construction.
- **Atlas** : la case vient de `BlockLibrary.face_tiles(id)`, jamais de l'id. Les 256 premières cases sont au
  jeu, identiques au pixel sans pack (testé) ; les packs sont peints après.
- **Rendu** : aucun `Blocks.X` dans le style, les peintres et le feuillage : un réglage de `DEFS`.
- **Recettes du jeu** : `content/waystone/recipes.json`, au format des packs ; le filtre d'export
  `content/*.json` (README) le prend déjà.
- **Packs** : données inertes. Jamais `load`, `ResourceLoader`, `ConfigFile`, `str_to_var`,
  `bytes_to_var_with_objects` ni `load_resource_pack` sur un fichier de pack (testé). Rien n'est lu avant
  `PackCheck` ; tout réglage nouveau s'ajoute à `PackCheck`, au guide et au corpus hostile. Un changement qui
  casse un pack existant incrémente `WS.PACK_FORMAT`.
- **Ids de packs** : 1024 à `WS.PACK_BLOCK_ID_MAX`, donnés par le serveur dans `world.json` → `blocks`, jamais
  réutilisés, même pack retiré. L'invité reçoit la table, il ne la calcule pas.
- **Un monde a sa copie de ses packs** (`saves/<monde>/packs/`), mise à jour seulement à la demande de l'hôte.
  Pack de contenu absent : caisses fantômes. Pack « monde » absent : monde non ouvert, rien d'écrit.
- **Packs « monde »** : choisis à la création ; tirés seulement dans les cellules que le jeu laisse vides ; tout
  le code passe par le point d'entrée unique de `WorldShape` ; dans l'empreinte du relief ; un bloc généré
  n'éclaire pas et n'est pas un poste.
- **Envoi** : `request_pack_part` et `receive_pack_part` sur `WS.PACK_CHANNEL`, seulement à un invité que
  `check_join` a accepté ; l'invité revérifie tout. L'accord se demande connexion **fermée**. Aucun RPC de pack
  sur le nœud `Game/Welcome`.

## 14. Construire en parallèle

### 14.1 Fichiers partagés

| Fichier | Étapes | Ce qu'on y change | Risque de conflit, et comment l'éviter |
|---|---|---|---|
| `core/constants.gd` | 5, 9, 10 | un bloc « Packs » en fin de fichier ; `PROTOCOL_VERSION` +1 (6, 7, 9, 10) | fort sur le protocole : prendre la valeur du moment + 1 à la fusion ; sel 17, déjà réservé |
| `core/blocks.gd` | 1, 4, 7 | accesseurs, réglages ; `DEFS` retouché ligne par ligne à l'étape 4 | **fort** avec tout jalon qui ajoute un bloc : fusionner l'étape 4 d'un trait, sans la laisser traîner |
| `core/recipes.gd` | 2 | `LIST` part en JSON | fort avec tout jalon qui ajoute une recette : après l'étape 2, on l'ajoute au JSON |
| `world/block_library.gd` | 3, 4 | distributeur, peintres par réglage | fort avec le jalon 10 étape 6 (trois blocs peints) |
| `server/game_server.gd` | 2, 6, 7, 9 | début de `start`, accueil, un RPC, deux messages | moyen : petites zones |
| `scenes/game.gd` | 1, 6, 7, 9 | `receive_hello`, délai d'entrée, un RPC | moyen : l'accueil, que le jalon 13 touche aussi |
| `scenes/main.gd`, `main.tscn` | 6 | un bouton et un panneau à part | moyen : la scène se fusionne mal ; créer le bouton par code |
| `server/world_save.gd` | 6 | `packs` dans `KNOWN_KEYS`, lecture sans charger | faible |
| `core/journal.gd`, `client/journal_panel.gd` | 1, 2, 8 | index des recettes, entrées de packs en fin d'onglet | moyen avec le jalon 10 étape 9 |
| `client/bag_panel.gd` | 1, 2, 6 | sections, recettes repliables | **fort** avec le jalon 10 étapes 5, 7 et 10 |
| `content/waystone/carnet.json`, `project.godot` | — | rien : textes dans les packs, aucune touche nouvelle | aucun |
| `tests/run_tests.gd` | 1, 2 | une ligne d'appel, tests figés du §6 | faible : le reste dans `tests/pack_tests.gd` |
| `tests/net_peer.gd`, `tools/run_net_test.sh`, `tools/screenshot.gd`, `CLAUDE.md` | 9, 12 | un scénario à part, captures `14…` à la fin, dernier commit | faible |

### 14.2 Ce qui dépend d'un autre jalon

| Étape | Attend | Pourquoi |
|---|---|---|
| 1 | jalon 10, étape 6 | les trois derniers blocs du jeu ; sinon double travail sur les mêmes lignes |
| 2 | jalon 10, étapes 5 et 10 | postes par clé, objets dans les recettes, recettes des outils |
| 3, 4 | jalon 10, étape 6 | peintre de la mosaïque |
| 6 | jalon 10, étape 5 | sac et objets |
| 8 | jalon 10, étapes 8 et 9 | maillages des bêtes, onglet « Bêtes » |
| 10 | étapes 1, 4 et 6 de ce plan | blocs de packs, feuillage |

Avec les autres jalons :
- **11 (transports)** : aucune attente. S'il est fait avant, ses réglages d'espèce et d'objet (`mount`, `hold`,
  `wear`…) sont **ignorés** dans un pack en v1, avec un avertissement (liste complète au §4.7) ; son champ de
  recette `needs` est repris au §4.6. Ses recettes ajoutées avant l'étape 2 partent dans `recipes.json` avec les
  autres ; ajoutées après, elles s'écrivent directement là. Un véhicule qui sauvegarde des blocs garde l'**id
  d'origine** ou la clé, comme `ChunkEdits`.
- **12 (sons)** : aucune attente. S'il est fait avant, le réglage de bloc `sound` (une matière du jeu : pierre,
  bois, sable…) s'ajoute à la table du §4.7, une ligne. Des fichiers OGG dans un pack demandent le format 2.
- **13 (serveur dédié)** : pas de dépendance stricte, mais un **vrai point de contact**, que le second des deux
  jalons doit traiter :
  - délais : la garde coupe une connexion sans demande acceptée au bout de 20 s, puis un invité en arrivée qui
    se tait 20 s. L'accord se lisant connexion fermée (§4.12), rien à assouplir ;
  - accès : la première demande d'entrée passe tous les contrôles du 13 (liste, code, identité, `need_proof`)
    **avant** le premier octet de pack ; un code n'est consommé qu'à la dernière, quand `world_info` part. Si le 14 passe avant le 13,
    l'état « en arrivée » se crée ici, et le 13 le reprend pour le monde en morceaux ;
  - `request_pack_part` commence par `GameServer._admit`, comme toute demande : c'est là qu'elle est admise d'un
    joueur en arrivée, et de lui seul (plan du 13, §4.12) ;
  - `request_pack_part` prend sa ligne dans `RPC_LIMITS` (16 par seconde, réserve 32), et `receive_pack_part` se
    déclare dans `GameLink` (`core/game_link.gd`, créé par le socle commun) ;
  - son envoi du monde en morceaux et l'envoi des packs restent deux messages (les packs d'abord, gardés sur le
    disque ; le monde ensuite, non gardé), mais le même modèle (l'invité demande chaque morceau) et le même
    régulateur de débit ;
  - la feuille de route y plaçait « l'envoi des données de contenu aux invités » : ★ c'est l'étape 9 de ce plan
    qui le fait. Le serveur dédié lit la liste des packs dans sa configuration et appelle `WorldPacks`. Un mod
    serveur (du code) et un pack (des données) restent deux dossiers distincts.
- **15 (modes de jeu)** : aucune attente. Son plan annonce `dangers.json` et le réglage `hunt` « au format d'un
  pack » : en v1, `dangers.json` n'est pas dans la liste permise (§4.8) et `hunt` est ignoré avec un
  avertissement. Un pack ne doit pas rendre un monde dangereux sans que l'hôte l'ait choisi : à ouvrir plus tard,
  soumis aux options du monde.
- **Sels**, réservés d'avance par le socle commun : `WIND_SALT` 15 (11), `DANGER_SALT` 16 (15), `FEATURE_SALT` 17.
  `FEATURE_SALT` **ne change plus jamais** : il place des blocs dans des mondes sauvegardés.

### 14.3 Faisable avant la fin du jalon 10

Nouveaux fichiers, ou ajout à un fichier que le jalon 10 ne touche pas : aucun conflit. Les constantes attendent
en tête de `core/pack_check.gd` et rejoignent `WS` à la fusion.
- **Étape 5 entière** (2,5 j) : `pack_check.gd`, `pack_files.gd`, colis, empreinte, corpus hostile. Seule
  attache : les listes de blocs et d'objets du jeu, passées en paramètre.
- `world/tile_allocator.gd` et ses tests (0,5 j de l'étape 3).
- `BlockTable.allocate`, fonction ajoutée à un fichier que le jalon 10 ne touche pas (0,25 j).
- Colis et débit de `PackServer`, sans le brancher (1 j de l'étape 9).
- Tirage pur de `world/pack_features.gd`, comparé à un modèle Python (1 j de l'étape 10).
- Packs d'exemple et guide (1 j) : prêts en annexe.

Soit environ **6 j sur 24,5**. Une règle de prudence : ces morceaux se testent dans `tests/pack_tests.gd`, lancé
à part, sans machine partagée pendant une mesure de performance.

## 15. Hors périmètre

| Reporté | Où | Pourquoi |
|---|---|---|
| Outils, équipement et objets placés dans la barre venus d'un pack | après le jalon 11 | avant son lot 11c, la barre n'accepte que des blocs ; après, `hold`, `use` et `wear` sont à ouvrir et à borner dans `PackCheck` |
| Sons et musiques de packs (OGG) | format 2, après le jalon 12 | même vérification à écrire pour l'audio |
| Modèles glTF (blocs non cubiques, bêtes, décor) | format 2 | un lecteur de modèles non sûr est un gros sujet à lui seul |
| Relief, contrées, blocs de surface venus d'un pack | non prévu | change l'île, demande `WORLDGEN_VERSION` |
| Pierres, offrandes, fragments, pistes de packs | non prévu | le fil du jeu ne doit pas dépendre d'un pack |
| Dépendances entre packs, `.zip`, packs d'apparence | plus tard | questions 8, 11, 12 |
| Vitrine en ligne, mise à jour automatique | plus tard | question 3 |

## Annexe A. Pack d'exemple « Le Four à embruns » (`exemples/packs/embruns/`)

Pack de contenu complet, écrit et dessiné pour ce plan : noms, bête, textes et images ne viennent d'aucun autre
jeu. 13 fichiers, 7 Ko. Il montre chaque possibilité une fois : bloc à trois images, verre, bloc sans image,
lumière, poste, icône dessinée et icône du jeu, recette de famille (`gros_sel.varech` prend le texte de
`gros_sel`), bête, pages de carnet. Les fichiers prêts à copier sont aussi dans `docs/exemples_jalon14/`.

**La boucle de jeu** : briques + pierre taillée + feu de camp → four. Sable → un peu de gros sel. Le varech que
laisse le traîne-varech en donne trois fois plus. Sel + sable → verre de mer ; sel tassé + mousse luisante →
lampe ; graines + sel → fougasse. Aucune recette ne crée de matière en boucle.

```text
=== embruns/pack.json
{
  "format": 1, "id": "embruns", "kind": "content", "name": "Le Four à embruns", "version": "1.0.0",
  "author": "L'équipe de Waystone", "license": "CC0-1.0",
  "description": "Un four de plage, le sel qu'on en tire, et une bête couverte d'algues."
}
=== embruns/blocks.json
{
  "blocks": {
    "embruns:four": {"name": "Four à embruns", "look": "crafted", "color": "#8f7d6d", "top_color": "#6f6257",
      "frame": "#51463d",
      "faces": {"side": "four_cote.png", "top": "four_dessus.png", "bottom": "four_dessus.png"},
      "light": {"color": "#ffb070", "energy": 1.0, "range": 7.0},
      "station": {"key": "embruns:four", "near": "d'un four à embruns"}},
    "embruns:sel_tasse": {"name": "Sel tassé", "look": "crafted", "color": "#e9e4dc", "frame": "#c9c0b4",
      "faces": {"all": "sel_tasse.png"}},
    "embruns:verre_de_mer": {"name": "Verre de mer", "look": "glass", "color": "#8fd0bd", "alpha": 0.45,
      "faces": {"all": "verre_de_mer.png"}},
    "embruns:galets_jointes": {"name": "Galets jointés", "look": "crafted", "color": "#93979a", "frame": "#c6bda9",
      "faces": {"all": "galets.png"}},
    "embruns:lampe_de_sel": {"name": "Lampe de sel", "look": "crafted", "color": "#f4b79a", "frame": "#7a5a48",
      "emissive": true, "icon": "lantern", "light": {"color": "#ffb48c", "energy": 1.4, "range": 9.0}}
  }
}
=== embruns/items.json
{
  "items": {
    "embruns:varech": {"name": "Varech", "kind": "material",
      "icon": {"image": "icone_varech.png", "color": "#5d6b34"}},
    "embruns:gros_sel": {"name": "Gros sel", "kind": "material",
      "icon": {"image": "icone_gros_sel.png", "color": "#efeae0"}},
    "embruns:fougasse": {"name": "Fougasse au sel", "kind": "food", "food": 5,
      "icon": {"shape": "waystone:cake", "color": "#d9a860"}}
  }
}
=== embruns/recipes.json
{
  "recipes": [
    {"key": "embruns:four", "station": "waystone:bench",
      "in": {"waystone:bricks": 6, "waystone:cut_stone": 2, "waystone:campfire": 1}, "out": "embruns:four", "n": 1},
    {"key": "embruns:gros_sel", "station": "waystone:fire", "in": {"waystone:sand": 4}, "out": "embruns:gros_sel",
      "n": 1},
    {"key": "embruns:gros_sel.varech", "station": "embruns:four", "in": {"embruns:varech": 1},
      "out": "embruns:gros_sel", "n": 3},
    {"key": "embruns:sel_tasse", "station": "waystone:bench", "in": {"embruns:gros_sel": 2},
      "out": "embruns:sel_tasse", "n": 2},
    {"key": "embruns:verre_de_mer", "station": "embruns:four", "in": {"waystone:sand": 3, "embruns:gros_sel": 1},
      "out": "embruns:verre_de_mer", "n": 3},
    {"key": "embruns:galets_jointes", "station": "waystone:bench", "in": {"waystone:stone": 4, "waystone:clay": 1},
      "out": "embruns:galets_jointes", "n": 4},
    {"key": "embruns:lampe_de_sel", "station": "embruns:four",
      "in": {"embruns:sel_tasse": 1, "waystone:glowmoss": 1}, "out": "embruns:lampe_de_sel", "n": 2},
    {"key": "embruns:fougasse", "station": "embruns:four", "in": {"waystone:seeds": 4, "embruns:gros_sel": 1},
      "out": "embruns:fougasse", "n": 2}
  ]
}
=== embruns/animals.json
{
  "species": {
    "embruns:traine_varech": {"name": "Traîne-varech", "regions": ["waystone:beach"], "density": 380,
      "herd": [1, 2], "radius": 7, "temper": "waystone:placid", "active": "night", "moves": "wade",
      "speed": {"walk": 0.6, "run": 1.8}, "size": [0.8, 0.5, 0.9],
      "gift": {"item": "embruns:varech", "n": 2, "days": 2}, "likes": ["waystone:berries", "embruns:fougasse"],
      "body": "waystone:crawler",
      "look": {"coat": "#5d6b34", "belly": "#c9b88a", "accent": "#8a4f3a",
        "proportions": {"legs": 0.35, "neck": 0.0, "head": 0.3, "tail": 0.4},
        "features": ["waystone:moss_tufts", "waystone:eyestalks"], "gift_feature": "waystone:moss_tufts"}}
  }
}
=== embruns/carnet.json
{
  "matieres": {
    "embruns:varech": {"name": "Varech",
      "text": "Une algue brune, lourde d'eau. Séchée et passée au four, il n'en reste que du sel.",
      "hint": "Sur la plage, à la nuit, quelqu'un en porte plein le dos.", "where": "sur le dos du traîne-varech",
      "log": "Premier varech."}
  },
  "savoir_faire": {
    "embruns:four": {"name": "Monter un four à embruns",
      "text": "Des briques, une pierre plate, un feu. Il sent la mer dès la première flambée.",
      "log": "Un four à embruns fume."},
    "embruns:gros_sel": {"name": "Tirer du gros sel",
      "text": "Le sable rincé en rend un peu, le varech beaucoup plus.", "log": "Première poignée de gros sel."},
    "embruns:sel_tasse": {"name": "Tasser le sel", "text": "Un bloc clair, doux sous la main.",
      "log": "Du sel, en bloc."},
    "embruns:verre_de_mer": {"name": "Couler du verre de mer",
      "text": "Un verre trouble et vert, comme roulé par les vagues.", "log": "Du verre couleur de vague."},
    "embruns:galets_jointes": {"name": "Jointoyer des galets",
      "text": "Des galets, un peu d'argile : un mur de port.", "log": "Un mur de galets."},
    "embruns:lampe_de_sel": {"name": "Faire une lampe de sel",
      "text": "La mousse luit dedans, le sel rosit autour.", "log": "Une lampe de sel veille."},
    "embruns:fougasse": {"name": "Cuire une fougasse",
      "text": "Des graines, du sel, un four chaud. On la partage.", "log": "Première fougasse."}
  },
  "betes": {
    "embruns:traine_varech": {"name": "Traîne-varech",
      "text": "Il sort de l'eau à la nuit, un tas d'algues sur le dos, et remonte la plage sans se presser.",
      "hint": "Sur la plage, à la nuit, un tas d'algues avance.",
      "log": "Un tas d'algues qui marche : un traîne-varech.",
      "text_close": "De près, on voit deux yeux, sous les algues.",
      "text_petted": "Sa carapace est tiède. Il s'arrête, puis repart.",
      "text_gift": "Il s'ébroue, et laisse tomber une brassée de varech.", "where": "sur la plage"}
  }
}
```

**Images** (`textures/`, 32 × 32, dessinées par un petit script) : `four_cote`, briques brunes décalées, bouche
en arc et braises ; `four_dessus`, mêmes briques et trou rond du conduit ; `sel_tasse`, gros cristaux clairs en
trois tons ; `verre_de_mer`, vert d'eau transparent à deux vagues qui se raccordent ; `galets`, galets gris dans
un mortier sable, raccord bord à bord ; `icone_varech`, trois lanières brunes ; `icone_gros_sel`, un petit tas
de cristaux. En base64, pour que ce plan suffise à les refaire :

```text
four_cote.png iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAAA8UlEQVR42mMIdLP9P5CYYVA4YH5XBVkYZsj8rnKy8KgDRh0weHLBgDpg
48zW/7gwTNGaaU1kYZj+FZPrcWKGeZ3l/3FhmAGz2krIwjD905oLceJRB5DlABUpUayY5g7AZTEuhxDlAGKzC7GWwzBVywFSLSfFEWAHbJ3XiROTazkML+
qtwonhDsCniFIHTKzLxYlHHUCRA/5f6ELBQ9sBxGbBD102cIzuAGQ5UrIi2Q7Ah0lywPoZzf9xYZgDjoRqgTGxDoCphzlgaX8NTswwp6P0Py6M7gBSMcwB
kxvyceJRBxB0AKFsSqisJ+iAEd8sBwDKjac8T87YpAAAAABJRU5ErkJggg==
four_dessus.png iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAAA+0lEQVR42u2XzwqCQBCH9yE6dOs1OnaMTp2TCCLTCiTb/hKRJkKHIK
gHNj2MVOzoOkqbsIdvTzv7+1aZXWW9TjtSCUuGcG2TgEWePieRCuzsIQkQCLhFQgtogVSgKEa/K4TchmWDy4iwcBv3NAJMeniudDiQ1LzXY7DdLH6fCNjO
W82GEOxJXFYmSq6ATHCWSL0FKOEiif8WkG27MgLkc+BnAgGfCqlK4H5eCkkFNpYhpCoBz50IyRWgSsiE10fgW6LIUZwVXkhAJJFHXviHgNLrWPkHyXU/jz
Bg0u3okIB63zVR2GExijBggZMzJgH13BygaAEtwFT/nr8AKlP7fCY5wfEAAAAASUVORK5CYII=
galets.png iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAABV0lEQVR42u2XbUsCQRCA95/3QaywIEJ86TLtqKMTElSiKOhrf8vYg9nGcWZ
nds/EoA+PLOe6z8N5t7Du63O+8Yxupw3D4i6MAZgDVPNFgH5nYfbwFHD+gpdKSGIKnjeezERojIvJaUR/VIhY5FyE655fbDSsARY5jdhrwGnv0szfDOBC8
PWsAP+RIo+RHYBJleZEbL0F2oJlVZvl14OxGrGzD0hSCU4qYYl2KXIaEZNbI3YCrvpDFZh70umq0PWfly+BJgAGvx2AxRhXTMuDBHgPx/EFaBF0rvX/Twq
gMdZ9gHvo1IA2u14OWL71GpbVD9wPBzcTkTZBDospFrkWsX77iAdoD5xFTiO8VCI5oHPWM6PJuYi9B9w/1irHFcBtPnjCwQJiWOXWgNXre8DBABaoF8uAN
YIGW+VNAJzRsJjSZqPBtxyfCcPZEAb0QBo7nObyH8AFfAPnPK6lWNZ/mQAAAABJRU5ErkJggg==
icone_gros_sel.png iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAAAbklEQVR42mNgGAWjYBSMglFARfAfC6C5BYQAXR3w9OF1OD5/bAc
YU9UBd66f+48NwywbdQDNU/mgdwDNcwJdHUBM/kZOdNgwRVEz4A54/+rBf2wY2VB8llMcFUPeAbj0jDqAbg6gWX0wCkYBtQEA0x6kbnUPligAAAAASUVOR
K5CYII=
icone_varech.png iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAAAsklEQVR42mNgGAWjgEgQkqD/H4ZhYrHZJv9hGCaWVmb5H4aHhwO6Z
nn9B2F0B2CzfMAcAFNDM0cQ8j3MATBMdweghxZVQ4HYxIcNUOwIbJbTxQG4Eh6pDiDbEfgsx+YI9FxAlVAg5ABsjsAWinRzAK5opKkDiEkPA+oAmuUCYh0
xIA6genFMTm6gen1AaplA88oInwPo2iLClgDp1iAZ8CYZXRKfs6/af2rgoeuAUTAiAABQLR92XywOqgAAAABJRU5ErkJggg==
sel_tasse.png iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAAAgUlEQVR42mM4eWDL/4HEDCDi9rXzZOOv75/jxS+f3EHByHpHHYDVAYQM
wGcgMfqR5UYdMHgcgM9AQhZSIj/qgKHhAGoWPOh41AGDxwGUWEiqeoIl4agDBsQBpCQiUh1AVEE06oABdwC+yoPUgoYU/aMOGDwOoKQyonmjdGQ4YCAxAO
hEWauHTAwqAAAAAElFTkSuQmCC
verre_de_mer.png iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAAAbklEQVR42mO49unFiYHEDCCi/8LeTGR85M2DabgwulpKMNwB+Cwkh
AfcAZQ4BK8DsGmg1EHoalAcQI4PKA01nImQXg6hmgPIzUU0cwDJiXDUAaMOGHXAqANG2wOj7YHR9sBoe2DUAaMOGHXAQGIA5k4EXKd/vJUAAAAASUVORK5
CYII=
```

## Annexe B. Petit pack « monde » : « Trembles et ambrine » (`exemples/packs/ambrine/`)

5 fichiers, 3 Ko, **aucune image** : tout est peint à partir des couleurs et des motifs du jeu.

```text
=== ambrine/pack.json
{
  "format": 1, "id": "ambrine", "kind": "world", "name": "Trembles et ambrine", "version": "1.0.0",
  "author": "L'équipe de Waystone", "license": "CC0-1.0",
  "description": "Des arbres pâles au feuillage doré, et une roche ambrée sous la montagne."
}
=== ambrine/features.json
{
  "features": [
    {"key": "ambrine:filon", "type": "ore", "block": "ambrine:roche_ambree", "regions": ["waystone:mountains"],
      "per_mille": 140, "radius": [1, 1], "depth": 8},
    {"key": "ambrine:tremble", "type": "tree", "trunk": "ambrine:tronc_pale", "leaves": "ambrine:feuillage_dore",
      "regions": ["waystone:plains", "waystone:mountains"], "per_mille": 90, "height": [5, 6]}
  ]
}
=== ambrine/blocks.json
{
  "blocks": {
    "ambrine:roche_ambree": {"name": "Roche ambrée", "color": "#8a8d91", "speckle": "#d98a2b", "kind": "rock",
      "family": "waystone:stone"},
    "ambrine:tronc_pale": {"name": "Tronc de tremble", "color": "#cfc8b4", "top_color": "#e0cfa0",
      "pattern": "bark", "family": "waystone:wood"},
    "ambrine:feuillage_dore": {"name": "Feuillage doré", "look": "foliage", "color": "#d3a537", "cushion": 0.5},
    "ambrine:planches_pales": {"name": "Planches pâles", "look": "crafted", "color": "#d8c69b",
      "pattern": "planks"},
    "ambrine:carreau_ambre": {"name": "Carreau d'ambre", "look": "glass", "color": "#e8a94a", "alpha": 0.5}
  }
}
=== ambrine/recipes.json
{
  "recipes": [
    {"key": "ambrine:planches_pales", "station": "", "in": {"ambrine:tronc_pale": 1},
      "out": "ambrine:planches_pales", "n": 4},
    {"key": "ambrine:carreau_ambre", "station": "waystone:bench",
      "in": {"ambrine:roche_ambree": 1, "waystone:glass": 2}, "out": "ambrine:carreau_ambre", "n": 2}
  ]
}
=== ambrine/carnet.json
{
  "matieres": {
    "ambrine:roche_ambree": {"name": "Roche ambrée", "text": "Des gouttes de miel prises dans la pierre.",
      "hint": "Sous la montagne, la pierre a des gouttes de miel.", "where": "en montagne",
      "log": "Une pierre pleine d'ambre."},
    "ambrine:tronc_pale": {"name": "Tronc de tremble", "text": "Un bois clair, presque blanc.",
      "hint": "Un arbre pâle, en plaine ou sur les pentes.", "where": "en plaine et en montagne",
      "log": "Premier tronc de tremble."},
    "ambrine:feuillage_dore": {"name": "Feuillage doré", "text": "Il bouge au moindre souffle.",
      "hint": "Des feuilles d'or, loin de la forêt.", "where": "en plaine et en montagne",
      "log": "Des feuilles d'or."}
  },
  "savoir_faire": {
    "ambrine:planches_pales": {"name": "Débiter le tremble",
      "text": "Des planches claires, qui éclairent une pièce.", "log": "Planches pâles."},
    "ambrine:carreau_ambre": {"name": "Teinter le verre à l'ambre", "text": "Le soir y reste plus longtemps.",
      "log": "Un carreau d'ambre."}
  }
}
```

## Annexe C. Guide court des créateurs (deviendra `docs/guide_packs.md`)

**Un pack, c'est un dossier de textes et d'images. Pas de programme.**

### Ton premier bloc en cinq gestes
1. Dans le jeu : « Packs du monde… », puis « Ouvrir le dossier des packs ».
2. Crée un dossier `verger` (3 à 24 caractères : minuscules, chiffres, `_`). C'est l'**id** du pack.
3. Mets-y `pack.json` :
   ```json
   {"format": 1, "id": "verger", "kind": "content", "name": "Le verger", "version": "0.1.0",
    "author": "Ton nom", "license": "CC0-1.0", "description": "Des caisses de fruits."}
   ```
   puis `blocks.json` :
   ```json
   {"blocks": {"verger:cagette": {"name": "Cagette", "look": "crafted", "color": "#b98a52",
                                  "pattern": "planks"}}}
   ```
   et `recipes.json` :
   ```json
   {"recipes": [{"key": "verger:cagette", "station": "waystone:bench",
                 "in": {"waystone:planks": 2}, "out": "verger:cagette", "n": 1}]}
   ```
4. Clique « Relire ». S'il y a une erreur, le menu dit le fichier, la clé et le réglage.
5. Coche le pack, crée un monde, va à l'établi.

Ensuite, copie `exemples/packs/embruns` et change-le : c'est la meilleure documentation.

### Les noms
- Tout ce que tu crées s'appelle `verger:quelque_chose`. Ce qui vient du jeu s'appelle `waystone:…`
  (`waystone:sand`, `waystone:planks`, `waystone:seeds`…).
- **Ne renomme jamais une clé publiée** : pour les mondes des joueurs, ce serait un autre bloc, et l'ancien
  deviendrait une caisse fantôme. Changer `name`, une couleur ou une image est sans danger.
- Une recette de ton pack donne une chose de ton pack.

### Les images
- PNG carrés de **32 × 32** (16 et 64 acceptés), dans `textures/`, noms en minuscules.
- `"faces": {"all": "mur.png"}` ou `{"side": …, "top": …, "bottom": …}`.
- Des aplats et des motifs nets vont mieux avec le jeu que du bruit. Vérifie que le motif se raccorde d'un bloc
  à l'autre, et qu'on reconnaît le bloc sans sa couleur.
- Sans image, le bloc est peint d'après `color`, `frame` et `pattern` (`planks`, `bricks`, `ashlar`, `bark`,
  `glass`). Donne toujours `color` : il sert au style *blocs* et aux éclats.

### Choix utiles
- Lumière : `"light": {"color": "#ffb070", "energy": 1.0, "range": 7}` (2,0 et 12 au plus).
- Poste : `"station": {"key": "verger:pressoir", "near": "d'un pressoir"}`, puis `"station": "verger:pressoir"`
  dans tes recettes. Tu peux aussi utiliser `waystone:bench`, `waystone:fire`, ou `""` pour une recette faite à
  la main.
- Bête : pars de `animals.json` de l'exemple. `density` autour de 300 la rend courante sans chasser les autres.
- Carnet : pour chaque matière, recette et bête, un `name`, un `text` court et un `hint`. Écris comme un carnet
  de voyage : une ou deux phrases, au présent.

### Pack « monde »
`"kind": "world"` et `features.json` : des filons (`ore`) et des arbres (`tree`). Il se choisit à la création du
monde et **ne change plus jamais** dans ce monde : essaie-le longtemps avant de le donner.

### Ce que le jeu refuse
Un programme ou un fichier de Godot (`.gd`, `.tscn`, `.tres`…) ; un bloc incassable, traversable, ou qui imite
une pierre de chemin ; un nom hors de ton espace ; plus de 4 Mo, 256 blocs ou 64 Ko par image.

### Essayer, puis partager
- « Relire » après chaque changement. Un monde déjà créé garde **sa copie** : pour y voir ta nouvelle version,
  ouvre « Packs du monde… » et choisis « Mettre à jour ».
- Essaie de retirer le pack puis de le remettre : tout doit revenir.
- À plusieurs, l'hôte envoie le pack lui-même.
- Partage le dossier (compressé si tu veux), avec un `LISEZMOI.txt`. N'y mets **que ce que tu as fait ou ce que
  tu as le droit de donner**, et choisis une licence : CC0 (libre de tout) ou CC BY (on te cite).
