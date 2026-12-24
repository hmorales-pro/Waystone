# Jalon 8 « Le Passeur et son carnet » : arbitrage des trois conceptions et plan

But du jalon (cadrage §5 bis et §8, `docs/but_personnage_mods.md`) : donner au
jeu un **fil doux** (carnet de route et pistes des 10 premières minutes,
compteur de jours), des **règles du monde** (*Balade* / *Voyage*), et un
**personnage à soi** (troisième personne, bras en vue subjective, mode photo,
personnalisation réduite, émotes), en commençant par les reprises de
sauvegarde **R2** et **R4** qui gardent les mods possibles.

Décisions de l'utilisateur (option recommandée partout) que ce plan respecte :
*Balade* par défaut avec vol libre, *Voyage* sans vol libre (les mondes
existants sont en *Balade*) ; première personne par défaut, troisième sur V,
automatique à la barre ; palette fixe de 16 couleurs, 3 carrures neutres,
quelques coupes, apparence dans le **profil local** et **vérifiée par le
serveur**, la même dans tous les mondes ; souvenirs par biome gardés dans le
profil (jalon 9) ; recettes toutes visibles, le carnet donne des indices ;
carnet personnel plus « découvert d'abord par… » au niveau du monde ; retour
H et carte inchangés.

---

## Ce que j'ai vérifié dans le code (commit `e663abf`)

- **Les écritures sûres sont faites.** `world.json` et `players/<clé>.json`
  passent déjà par `WorldSave._store_json` / `_load_json` (`.tmp` puis
  renommage, reprise du `.tmp`, copie `.corrompu`, `JSON.new().parse()`), et
  leurs champs inconnus sont gardés (`_extra`, `SaveData.unknown_fields`).
  L'« étape 0 » de la conception *archi* et le « point 2 » de *mvp* sont donc
  **déjà acquis** : on bâtit dessus, on ne les refait pas.
- **La lecture de R4 est faite.** `Blocks.id_of_saved` reconnaît déjà
  `"waystone:stone"` dans l'inventaire et la barre, et additionne les deux
  formes d'un même bloc. Le piège signalé par *mvp* (« une clé `waystone:…`
  irait dans `_unknown` ») n'existe plus. R4 se réduit à **écrire** les clés
  texte.
- **Case vide de la barre.** `"waystone:air"` est lu par `id_of_saved` comme
  `AIR`, qui n'est pas posable : la case reste vide sans aucun cas spécial,
  et `Hotbar.unknown_entries` ne la compte pas comme inconnue. On l'écrit
  donc ainsi (et non `""`, proposé par *joueur* et *mvp*).
- **Versions vérifiées à l'identique dans les tests** :
  `tests/run_tests.gd` l. 2518-2519 (`PROTOCOL_VERSION == 12`,
  `SAVE_FORMAT_VERSION == 1`). À passer en « au moins » au premier commit qui
  les change.
- **Le vol libre est purement client** (`Player.flying`, F) ; le serveur bride
  seulement la vitesse à 60 blocs/s (`ServerPlayer.accept_reported_position`).
  Le test réseau fait voler l'hôte (`tests/net_peer.gd`, `_fly_to`) : le monde
  de test doit rester en *Balade*.
- **Le relevé du biome est client seul** (`Hud._update_biome`, toutes les
  0,5 s, délai 3 s). Le carnet a besoin d'un relevé **serveur**.
- **`DayCycle.day_number` et `clock_text` existent**, mais le jour ne
  s'affiche que dans F3 (étiquette en haut à gauche, à ne pas recouvrir).
  L'aube est annoncée par `SkyController` (`DAWN_TEXT`).
- **Visée** : `BlockInteraction` (enfant de `Head/Camera3D`) lit la caméra
  courante, portée 6 blocs. En troisième personne, il faut viser depuis
  l'œil, comme le serveur mesure la portée.
- **Le joueur local** est en `SHADOWS_ONLY` (`Player._ready`) ; joueur local et
  joueurs distants prennent leur allure dans `Appearance.from_nickname` ;
  `Appearance.sanitize(value, nickname)` et toutes les listes
  (`WS.AVATAR_PALETTE`, `AVATAR_BUILDS`, `AVATAR_HAIRCUTS`, peaux, cheveux,
  `AVATAR_KEYS`) existent déjà en clés `waystone:…`.
- **`receive_player_joined(peer_id, nickname, state)`** n'est pas un des trois
  RPC protégés : on peut le passer à un dictionnaire (avec l'incrément du
  protocole).
- **Touches libres** : V, J, G et P (même place en AZERTY et QWERTY). Les
  déplacements sont en touches physiques ; l'aide `Hud.hint_text` écrit
  « Z / S… Q / D » en dur.
- **Biomes** : clés `ocean`, `beach`, `plains`, `forest`, `marsh`,
  `mountains` ; `WorldShape.continentalness` sépare les îlots (plage au
  large, `< WS.COAST_START`) de la côte ; `WorldShape.edge_factor` vaut 1 à
  l'intérieur et tend vers 0 aux bords.

## Notes des trois conceptions

| Critère (sur 10) | joueur | archi | mvp |
|---|---|---|---|
| Fidélité aux décisions et aux piliers | 8 (ajoute un changement des règles en partie et une apparence modifiable en jeu, non demandés) | 9 | 9 |
| Expérience du joueur (textes, maquettes, ton, accessibilité) | **10** | 6 (carnet et pistes minces) | 7 |
| Faisabilité et risques | 6 (vol vérifié par « hauteur au-dessus du sol » : faux positifs ; vignettes, filtres, écran de réglages) | **9** (visée depuis l'œil, caméra par rayon voxel, bras mis à l'échelle) | 8 (garde-fou horizontal simple) |
| Testabilité | 7 | **9** | 8 |
| Périmètre et ordre | 4 (12 étapes, 8 émotes, mode photo complet) | 6 (13 étapes, dont une déjà faite) | **9** (6 commits, ordre de sacrifice, critères d'acceptation) |
| **Total** | **7,0** | **7,8** | **8,2** |

La synthèse prend :
- de **mvp** : le **découpage en 6 commits** et leur ordre (données → règles →
  carnet serveur → carnet à l'écran → caméras → apparence et émotes), les
  critères d'acceptation, l'ordre de sacrifice, le **garde-fou du vol par
  vitesse horizontale** (sans faux positif sur les chutes), les indices de
  recettes **calculés** à partir de `Recipes.LIST` (ils marcheront pour les
  recettes des packs), et la règle « les captures marquent les pistes comme
  finies » ;
- d'**archi** : la conversion clé ↔ id dans `Blocks`, `to_save()` /
  `to_network()`, le refus d'ouvrir un monde dont la table contredit le jeu,
  `WorldRules` en logique pure, le **carnet tenu par le serveur** dans un
  fichier à part (`server/journal_keeper.gd`), la **visée depuis l'œil**
  (`aim_ray`), la **caméra par rayon voxel**, les **bras mis à l'échelle vers
  la caméra** (ni shader ni passage dans les murs), `receive_player_joined`
  en dictionnaire, un incrément du protocole par commit et des tests de
  version « au moins » ;
- de **joueur** : le **contenu** (8 contrées dont îlots, large et cimes ;
  11 matières ; recettes et gestes ; étapes), les **textes** et le **ton**,
  la liste des **pistes** avec la piste du soir, la ligne « Jour N ·
  moment » et la carte de l'aube, la roue des émotes, les noms des couleurs,
  les touches affichées **selon le clavier**, le **contenu en données**
  (`content/waystone/carnet.json`).

---

# Plan

## 1. Vocabulaire et clés

Tout ce qui est nouveau est désigné par une **clé texte avec espace de noms**
(`waystone:…`), jamais par un indice. Les catégories du carnet sont fixées par
le jeu (texte simple) ; leurs entrées sont des clés `waystone:…`. Les clés sont
en anglais court (comme les blocs et les biomes), les textes en français.

| Chose | Clés |
|---|---|
| Blocs (R2, R4) | `Blocks.text_key(id)` = `"waystone:" + DEFS[id].key` (`waystone:stone`, `waystone:air`, `waystone:unknown`) |
| Règles | préréglages `waystone:balade`, `waystone:voyage` ; réglage `waystone:free_flight` |
| Contrées | `waystone:forest`, `waystone:plains`, `waystone:marsh`, `waystone:mountains`, `waystone:beach`, `waystone:islets`, `waystone:open_sea`, `waystone:peaks` |
| Matières | clé du bloc (`waystone:log`…) |
| Savoir-faire : recettes | `"waystone:" + clé de la recette` (`waystone:planks`…) ; les RPC gardent la clé courte (`request_craft("planks")`) |
| Savoir-faire : gestes | `waystone:found_base`, `waystone:summon_raft`, `waystone:take_helm`, `waystone:go_home`, `waystone:light_night`, `waystone:welcome_guest` |
| Étapes | `waystone:first_night`, `waystone:one_km`, `waystone:long_voyage`, `waystone:underground`, `waystone:world_edge`, `waystone:all_regions`, `waystone:one_week` |
| Statistiques | `waystone:on_foot`, `waystone:by_raft`, `waystone:highest`, `waystone:farthest`, `waystone:placed`, `waystone:gathered`, `waystone:days` |
| Pistes | `waystone:piste.break`, `.wood`, `.planks`, `.workbench`, `.totem`, `.raft`, `.helm`, `.evening`, `.elsewhere`, `.journal` |
| Émotes | `waystone:wave`, `waystone:point`, `waystone:clap`, `waystone:sit`, `waystone:stargaze` |

À l'écran, on ne dit jamais « biome » ni « craft » : contrée, matière,
savoir-faire, carnet de route, Passeur, totem, radeau.

## 2. Sauvegardes : R2 et R4 (format 2)

### `world.json`
```json
{
  "format_version": 2,
  "blocks": {"waystone:air": 0, "waystone:stone": 1, "…": 0, "waystone:unknown": 21},
  "rules": {"preset": "waystone:voyage", "overrides": {}},
  "discoveries": {
    "contrees": {"waystone:marsh": {"by": "Tom", "day": 3}},
    "matieres": {"waystone:log": {"by": "Léa", "day": 1}}
  },
  "had_guests": true
}
```
(Champs existants inchangés ; ceux-ci s'ajoutent au fil des commits.)

- **`blocks`** (R2) : table « clé → id » du jeu, plus les entrées inconnues
  lues (bloc d'une version plus récente, pack), gardées sans écraser un id
  déjà pris. Monde de format 1 sans table : la table implicite est
  l'identité (les ids n'ont jamais bougé) ; il la reçoit à la première
  écriture. **Une clé connue sous un autre id** = conflit : `push_warning`,
  le monde **n'est pas ouvert** et rien n'est écrit (message dans le menu).
  Le remappage des ids attend le jalon 14 (point d'accroche :
  `BlockTable.check(...)`).
- `format_version` écrit = le plus grand de la version lue et de
  `WS.SAVE_FORMAT_VERSION` (on ne rabaisse jamais un monde plus récent).

### `players/<clé>.json`
```json
{
  "inventory": {"waystone:stone": 21, "monmod:marbre": 4},
  "hotbar": ["waystone:stone", "waystone:dirt", "waystone:air", "…", "waystone:totem"],
  "journal": { "…": "voir §5" }
}
```
- Inventaire : `Inventory.to_save()` (clés texte, entrées inconnues
  intactes) et `Inventory.to_network()` (ids en texte, sans inconnues :
  **le réseau ne change pas**, pas d'incrément du protocole).
- Barre : `Hotbar.to_save(bar, unknown)` écrit des clés texte, case vide
  `"waystone:air"` ; les entrées inconnues sont remises comme aujourd'hui
  (`with_unknown`).
- Les anciens fichiers (ids) se lisent toujours ; un fichier passé par une
  ancienne version qui a ajouté `"1": 5` à côté de `"waystone:stone": 12`
  donne 17 (somme plafonnée à `WS.STACK_MAX`, déjà en place).

## 3. Règles du monde

- `core/world_rules.gd` (`class_name WorldRules`, logique pure) :
  `WS.RULES_PRESETS = {"waystone:balade": {"waystone:free_flight": true},
  "waystone:voyage": {"waystone:free_flight": false}}`,
  `WS.RULES_DEFAULT := "waystone:balade"`.
  `from_dict(v)` / `to_dict()` gardent les clés, préréglages et
  `overrides` inconnus ; `value(key)` ; `to_network()` donne
  `{"preset", "values"}` résolues ; `display_name()` (« Balade »,
  « Voyage ») ; `summary()` (« vol libre permis » / « sans vol libre »).
- **On stocke le préréglage, pas les valeurs** : au jalon 10, un monde
  *Voyage* recevra la santé et l'appétit doux, conformément à la définition
  de *Voyage*. Un réglage explicite passera par `overrides` (pas d'interface
  au jalon 8).
- Un monde sans `rules` est en *Balade*. Un préréglage inconnu (version plus
  récente) est gardé tel quel, appliqué comme *Balade*, avec `push_warning`.
- Les règles sont **choisies à la création** et ne changent pas en partie au
  jalon 8.

### Maquette : menu principal, nouveau monde
```
  Pseudo  [ Léa            ]   [ Mon Passeur… ]            (commit 6)
  Nom du monde [ monde ]       Seed (nouveau monde) [            ]

  Règles du monde
  ┌──────────────────────────┐  ┌──────────────────────────┐
  │ ◉ Balade                 │  │ ○ Voyage                 │
  │ Explorer et bâtir sans   │  │ Le voyage compte : à     │
  │ aucun besoin. Vol libre  │  │ pied et en radeau, sans  │
  │ permis (F).              │  │ vol libre.               │
  └──────────────────────────┘  └──────────────────────────┘
  [ Solo ]  [ Héberger ]     Adresse IP de l'hôte [127.0.0.1] [Rejoindre]
  Nouveau monde. Seed vide = aléatoire.
```
Monde existant : choix désactivé, statut « Le monde « île » existe : il sera
repris (règles : Voyage, sans vol libre). » (`WorldSave.stored_rules(name)`,
lecture seule comme `stored_worldgen_version`). À l'entrée, une notification
par session : « Règles du monde : Balade — vol libre permis. » F dans un monde
sans vol : « Le vol libre n'est pas permis dans ce monde (règles : Voyage). »
Le menu pause affiche « Règles du monde : Voyage ».

### Garde-fou serveur (vol en *Voyage*)
Le client refuse F ; le serveur rend le vol **inutile pour voyager** : en
*Voyage*, hors radeau (`raft_id ≠ 0`) et hors barre, la vitesse
**horizontale** acceptée est bridée à `WS.VOYAGE_MAX_HORIZONTAL_SPEED` (≈ 11
blocs/s : la course fait 7,5, le vol 18), avec un budget comme celui de
`accept_reported_position`. Les chutes (verticales) ne sont jamais touchées ;
une téléportation (H, sauvetage) repart de `start_tracking`. Pas de remise au
sol, pas de message punitif. Une détection « en l'air trop longtemps »
(`FlightGuard` d'*archi*) est reportée : elle demande une longue liste de cas
sans faux positif (radeau, eau, feuilles, retard réseau).

## 4. Compteur de jours

- En haut à gauche, discret : icône dessinée (soleil ou lune sur un petit
  arc, en `_draw`, sans caractère Unicode) et « **Jour N · moment** »
  (`DayCycle.day_number`, heure du serveur). Pas d'heure exacte (elle reste
  dans F3). Masquée quand F3 est ouvert (même coin).
- Moments selon `DayCycle.phase` (seuils `WS.DAY_MOMENTS`) : nuit (< 0,22 ou
  ≥ 0,80), aube (0,22), matin (0,30), midi (0,45), après-midi (0,55), soir
  (0,70).
- **Carte de l'aube** : à chaque lever du soleil, « **Jour 4** » en grand au
  tiers supérieur, « Le soleil se lève. » dessous (fondu 0,8 s, reste 2,5 s,
  s'efface en 1,2 s ; `WS.DAWN_CARD_*`). Elle **remplace** la notification
  `DAWN_TEXT`. Un saut de plusieurs jours n'en montre qu'une
  (`DayCycle.dawn_crossed(t_prev, t_now)`, fonction pure). « La nuit tombe. »
  reste une notification.
- Aucun changement réseau.

## 5. Carnet de route

### 5.1 Principes
- **Journal de voyage, pas liste de tâches** : aucun pourcentage, aucun
  « 7/18 », aucune récompense. On dit « noté », jamais « débloqué ».
- **Tenu par le serveur seul** (`server/journal_keeper.gd`), logique pure dans
  `core/journal.gd`. Personnel (par joueur et par monde, dans
  `players/<clé>.json`) ; « découvert d'abord par… » dans `world.json`
  (`discoveries`, le premier seulement, jamais réécrit).
- **Contenu en données** : `content/waystone/carnet.json` (noms, textes,
  indices, pistes, en français), lu une fois avec `JSON.new().parse()` puis
  figé (`core/carnet_content.gd`). C'est déjà l'exemple des packs du
  jalon 14. Une entrée sans texte dans les données (pack, version future)
  s'affiche avec un texte générique calculé ; une entrée inconnue du jeu est
  gardée et jamais affichée. À l'export, inclure `content/*.json` dans les
  fichiers non-ressources si Godot ne les prend pas d'office (à noter dans le
  README).

### 5.2 Format (dans `players/<clé>.json`, champ `"journal"`)
```json
{
  "version": 1,
  "entries": {
    "contrees":     {"waystone:forest": {"day": 1, "at": [1024, 980]}},
    "matieres":     {"waystone:log": {"day": 1}},
    "savoir_faire": {"waystone:planks": {"day": 1}, "waystone:found_base": {"day": 1}},
    "etapes":       {"waystone:first_night": {"day": 1}}
  },
  "stats": {"waystone:on_foot": 1834.2, "waystone:by_raft": 412.0, "waystone:highest": 96,
            "waystone:farthest": 940, "waystone:placed": 120, "waystone:gathered": 310,
            "waystone:days": 3},
  "pistes_done": false
}
```
Catégories, entrées et statistiques inconnues gardées telles quelles ;
`WS.JOURNAL_MAX_ENTRIES` par catégorie (un fichier gonflé ne coûte rien).
Le « journal » daté de l'onglet Voyages est **calculé** à partir des jours
des entrées : rien de plus à stocker.

### 5.3 Qui note quoi (serveur)
| Événement | Point d'accroche | Entrée |
|---|---|---|
| Contrée sous le joueur, relevée toutes les `WS.JOURNAL_SAMPLE_INTERVAL` (1 s), la même pendant `WS.JOURNAL_REGION_DWELL` (3 s) | `GameServer._physics_process` → `JournalKeeper.tick` | `contrees` (avec `at`) |
| Casse acceptée | `handle_break` | `matieres` (`drop_of`) ; `waystone:gathered` +1 |
| Pose acceptée | `handle_place` | `waystone:placed` +1 ; bloc avec `"light"` (hors totem) → `waystone:light_night` |
| Fabrication réussie | `handle_craft` | `savoir_faire` `waystone:<recette>` ; `matieres` du produit s'il est une matière |
| Base fondée | `_create_base` | `waystone:found_base` |
| Radeau appelé, barre prise | `handle_summon_raft`, `handle_drive` | `waystone:summon_raft`, `waystone:take_helm` |
| Retour à la base | `handle_go_home` | `waystone:go_home` |
| Invitation acceptée | `handle_base_guest` (ajout) | `waystone:welcome_guest` (pour l'hôte de la base) |
| Déplacement accepté | `_update_position`, jamais après `start_tracking` | `waystone:on_foot` ou `waystone:by_raft` (`raft_id ≠ 0` ou barre) ; `highest`, `farthest` (du point d'apparition) ; étapes `one_km`, `long_voyage`, `underground`, `world_edge` |
| La nuit tombe (heure du serveur) | `GameServer` (passage sous `DAWN_DAYLIGHT` en descendant) | étape `waystone:first_night` pour les présents |
| Nouveau jour du monde | idem | `waystone:days` +1 pour les présents (1 à l'arrivée) ; `one_week` à 7 |
| Les 5 contrées terrestres vues | après une contrée | `waystone:all_regions` |

Contrée d'une position (fonction pure `Journal.region_of(biome,
continentalness, foot_y, ground_h)`) : `peaks` si montagne et pieds ≥
`WS.SNOW_Y` ; `islets` si plage et continentalité < `WS.COAST_START` ;
`open_sea` si océan et fond ≤ `SEA_LEVEL - WS.OPEN_SEA_DEPTH` ; sinon la clé
du biome (l'océan près des côtes ne compte pas). Étape `underground` : pieds
sous `SEA_LEVEL - WS.UNDERGROUND_DEPTH` **et** au moins
`WS.UNDERGROUND_COVER` blocs de terrain au-dessus (plonger en mer ne compte
pas). `world_edge` : `WorldShape.edge_factor` ≤ `WS.WORLD_EDGE_FACTOR`.

Toute nouvelle entrée appelle `Discoveries.claim(cat, key, pseudo, jour)` ;
`had_guests` passe à vrai dès qu'un deuxième pseudo entre dans le monde.

**Joueurs d'avant le carnet** (fichier sans `"journal"`, avec une position) :
`matieres` reçoit le contenu de l'inventaire, `waystone:found_base` s'il
possède une base, sa contrée actuelle, `pistes_done = true`, jour = jour
courant. Les découvertes d'un monde existant commencent à la mise à jour
(pas rétroactives).

### 5.4 Contenu

**Contrées (8)** — découverte : relevé serveur ≥ 3 s sur place.
| Clé | Nom | Texte | Indice (page vide) |
|---|---|---|---|
| `waystone:forest` | Forêt | « Des troncs larges comme des tours, une lumière verte qui tombe en flaques. Le bois y est partout. » | « Là où les arbres se serrent, le bois ne manque pas. » |
| `waystone:plains` | Plaine | « L'herbe rase file jusqu'à l'horizon. Sous les plaques grises, l'argile attend. » | « Dans les terres sèches et plates, une terre grise colle aux doigts. » |
| `waystone:marsh` | Marais | « L'eau dort entre les roseaux. Au bord des mares, une mousse luit doucement, même à midi. » | « Quelque part, une mousse luit au bord de mares tranquilles. » |
| `waystone:mountains` | Montagne | « La roche nue, le vent, et des veines noires dans la pierre : du charbon. » | « Les veines noires se cachent dans la roche des hauteurs. » |
| `waystone:beach` | Plage | « Le sable chaud, l'écume, et la mer qui t'a déposé ici. » | « Le long de la côte, le sable attend le verrier. » |
| `waystone:islets` | Îlots | « Un bout de sable et deux arbres au milieu de l'eau. On n'y vient qu'en radeau. » | « Au large, de petites terres attendent un radeau. » |
| `waystone:open_sea` | Le large | « Plus de rivage en vue. Rien que l'eau, le ciel et ton radeau. » | « Loin des côtes, l'eau devient profonde et sombre. » |
| `waystone:peaks` | Les cimes enneigées | « Si haut que la neige ne fond jamais. D'ici, on voit presque toute l'île. » | « Tout là-haut, au-dessus des pentes de pierre, il neige. » |

Les 5 terrestres ajoutent « On y trouve : … » (`Biomes.DEFS.resource_name`).
Le jalon 9 y ajoutera « Pierre de chemin : endormie / rallumée ».

**Matières (11)** — notées à la première entrée dans l'inventaire. « Se
trouve » d'après `Biomes.biome_of_resource` ; « Sert à » **calculé** à partir
de `Recipes.LIST` (juste pour les recettes des packs).
| Clé | Nom | Texte |
|---|---|---|
| `waystone:stone` | Pierre | « Partout sous tes pieds, et à nu sur les hauteurs. » |
| `waystone:dirt` | Terre | « Brune et meuble, juste sous l'herbe. » |
| `waystone:grass` | Herbe | « On la ramasse en motte entière, telle quelle, pour décorer. » |
| `waystone:sand` | Sable | « Fin et chaud. Fondu, il devient verre. » |
| `waystone:log` | Tronc | « Du bois franc, qui sent la résine. » |
| `waystone:leaves` | Feuillage | « Doux à poser : haies, toits, cachettes. » |
| `waystone:clay` | Argile | « Grise et lourde. Cuite, elle fait de belles briques. » |
| `waystone:mud` | Boue | « Sombre, lourde, elle garde la trace des pas. » |
| `waystone:glowmoss` | Mousse luisante | « Elle luit sans chaleur, même cueillie. » |
| `waystone:coal_ore` | Charbon | « De la pierre veinée de noir. Il chauffe le four de l'établi. » |
| `waystone:snow` | Neige | « Elle ne fond pas, même posée au soleil. » |

Les ouvrages fabriqués (planches, établi, verre…) vont dans Savoir-faire, pas
dans Matières.

**Savoir-faire : recettes (7)** — notées à la première fabrication réussie.
Avant : page « au crayon » avec un **indice**. Indice des données s'il existe,
sinon `Journal.recipe_hint(recipe)` calculé (ingrédients, contrée de chaque
matière de contrée, « se fabrique » pour un produit d'une autre recette,
« à l'établi ou au totem » si besoin).
| Clé | Nom | Texte | Indice |
|---|---|---|---|
| `waystone:planks` | Planches | « Un tronc donne quatre planches. Tout commence là. » | « Un tronc, quatre planches : c'est le premier geste. » |
| `waystone:workbench` | Établi | « Quatre planches, et l'on peut tailler, cuire, assembler. » | « Avec quatre planches, on se fait un plan de travail. » |
| `waystone:campfire` | Feu de camp | « Deux troncs, trois pierres : de quoi passer la nuit au chaud. » | « Du bois, des pierres, et la nuit est moins noire. » |
| `waystone:cut_stone` | Pierre taillée | « À l'établi, la pierre brute devient un bloc net. » | « La pierre se taille près d'un établi ou d'un totem. » |
| `waystone:bricks` | Briques | « L'argile des plaines, cuite au charbon des montagnes. » | « L'argile cuit bien, si l'on rapporte du charbon. » |
| `waystone:glass` | Verre | « Le sable du rivage, fondu au charbon : on y voit à travers. » | « Le sable et le charbon, réunis à l'établi… » |
| `waystone:lantern` | Lanterne | « Un peu de verre, un brin de mousse luisante, une planche : une lumière qui ne s'éteint pas. » | « Une mousse qui luit, enfermée dans du verre… » |

**Savoir-faire : gestes (6)**
| Clé | Nom | Texte |
|---|---|---|
| `waystone:found_base` | Fonder une base | « Pose ton totem où tu veux : une zone de 33 × 33 blocs devient la tienne. » (taille calculée avec `BASE_ZONE_HALF`) |
| `waystone:summon_raft` | Appeler son radeau | « Face à l'eau, {summon_raft} : ton radeau arrive. » |
| `waystone:take_helm` | Tenir la barre | « {interact} près du radeau. {move_forward}/{move_back} pour avancer, {move_left}/{move_right} pour tourner. » |
| `waystone:go_home` | Rentrer chez soi | « {go_home}, de n'importe où : retour au totem où tu réapparais. » |
| `waystone:light_night` | Allumer la nuit | « Une lanterne ou un feu de camp posé repousse un peu la nuit. » |
| `waystone:welcome_guest` | Accueillir quelqu'un | « Invite un compagnon dans ta base : il pourra y bâtir et y réapparaître. » (pas de page vide tant que `had_guests` est faux) |

**Étapes (7)**, en tampons :
| Clé | Nom | Franchie quand | Texte |
|---|---|---|---|
| `waystone:first_night` | Première nuit | la nuit tombe pendant qu'on est là | « La nuit est tombée, claire et calme. Rien à craindre. » |
| `waystone:one_km` | Un kilomètre | 1 000 blocs à pied (`WS.JOURNAL_KM`) | « Mille pas, un peu plus. Les jambes connaissent l'île. » |
| `waystone:long_voyage` | Au long cours | 1 000 blocs en radeau | « Un kilomètre sur l'eau, la barre en main. » |
| `waystone:underground` | Sous la terre | §5.3 | « Seize mètres sous le niveau de la mer. Il fait frais, ici. » |
| `waystone:world_edge` | Le bord du monde | §5.3 | « La brume se referme. Au-delà, il n'y a que la mer. » |
| `waystone:all_regions` | Le tour des contrées | forêt, plaine, marais, montagne, plage vues | « Forêt, plaine, marais, montagne, plage : tu as tout vu une fois. » |
| `waystone:one_week` | Une semaine sur l'île | 7 jours de voyage | « Sept jours. L'île commence à te ressembler. » |

Indices des tampons vides : « Quelque part, la brume se referme… », etc.
(dans les données).

### 5.5 Pistes des 10 premières minutes
Une seule ligne à la fois, en haut à gauche **sous la ligne du jour** (jamais
dans l'aide contextuelle du bas, qui reste prioritaire en bas). Quand elle
est faite : trait d'encre puis effacement (1,5 s). Pas de flèche, pas de
balise, pas de « Bravo ». Ordre et conditions en données
(`content/waystone/carnet.json`), touches entre accolades remplacées par le
libellé **selon la disposition du clavier** (`client/key_labels.gd`,
`KeyLabels.of(action)`). Une piste déjà faite est sautée. La piste du soir
passe devant les autres quand `DayCycle.phase ≥ WS.PISTE_EVENING_PHASE`
(0,66) ou la nuit.

| # | Clé | Texte | Faite quand |
|---|---|---|---|
| 1 | `waystone:piste.break` | Vise un bloc : {break_block} pour le prendre, {place_block} pour poser celui que tu tiens. | une matière notée |
| 2 | `waystone:piste.wood` | Les arbres donnent du bois : abats un tronc. | matière `waystone:log` |
| 3 | `waystone:piste.planks` | Ouvre ton sac ({toggle_bag}) et transforme ce tronc en planches. | recette `waystone:planks` |
| 4 | `waystone:piste.workbench` | Avec quatre planches, fabrique un établi. | recette `waystone:workbench` |
| 5 | `waystone:piste.totem` | Trouve un coin qui te plaît et poses-y ton totem (case 9, {place_block}) : ce sera ta base. | `waystone:found_base` |
| 6 | `waystone:piste.raft` | Face à l'eau, appelle ton radeau ({summon_raft}). | `waystone:summon_raft` |
| 7 | `waystone:piste.helm` | Prends la barre ({interact}) et longe la côte un moment. | `waystone:take_helm` |
| ★ | `waystone:piste.evening` | Le soir vient. Un feu de camp (deux troncs, trois pierres) éclaire la nuit. (la nuit tombée, champ `night` : Il fait nuit. Un feu de camp (deux troncs, trois pierres) éclaire tout autour.) | `waystone:light_night` |
| 8 | `waystone:piste.elsewhere` | Rapporte une matière d'une autre contrée : sable, argile, bois, mousse ou charbon. | 2 de ces matières notées |
| 9 | `waystone:piste.journal` | Tout ceci est noté dans ton carnet de route ({toggle_journal}). La suite est à toi. | carnet ouvert (commit 4) |

Les pistes sont **de l'affichage** calculé chez le client à partir de sa copie
du carnet (`Journal.next_piste(journal, phase)`, fonction pure) : aucune règle
de jeu côté client. `pistes_done` (serveur) les coupe : vétérans, et dernière
piste faite (`request_pistes_done`). Le joueur peut aussi les masquer (profil
local, `[options] pistes=false`, bouton dans la pause). Au jalon 9, une piste
« Une pierre de chemin dort dans chaque contrée… » s'ajoutera avant la
dernière.

### 5.6 Notifications
« Carnet : Tronc ✎ » via `HUD.notify` ; plusieurs entrées en moins de
`WS.JOURNAL_NOTIFY_GROUP` (1 s) sont regroupées (« Carnet : Tronc,
Feuillage ✎ »). Une contrée : « Carnet : Marais ✎ » (l'annonce du biome
existante reste).

### 5.7 Le carnet à l'écran (touche J)
```
╔══════════════════════════════════════════════════════════════════════════╗
║ Carnet de route de Léa                   Jour 12 du monde · 6 jours de voyage ║▌Contrées
║────────────────────────────────────┬─────────────────────────────────────║▌Matières
║ CONTRÉES                           │  MARAIS                              ║▌Savoir-faire
║ ▪ Forêt                    jour 1  │  « L'eau dort entre les roseaux.     ║▌Voyages
║ ▪ Plaine                   jour 1  │    Au bord des mares, une mousse     ║
║ ▪ Plage                    jour 2  │    luit doucement, même à midi. »    ║
║ ▪ Marais ✦                 jour 4  │  On y trouve : mousse luisante       ║
║ · ……  « Les veines noires se       │  Vu pour la première fois : jour 4,  ║
║         cachent dans la roche      │  à 610 m du point d'arrivée.         ║
║         des hauteurs. »            │  Découvert d'abord par Tom, jour 3.  ║
╚════════════════════════════════════╧═════════════════════════════════════╝
     J ou Échap : fermer    ← → : onglet    ↑ ↓ : parcourir
```
- Papier écru (`waystone:ecru` #eee4cf), encre brun-noir #2c2a26, pages
  vides « au crayon » (gris #8a8378, italique **et** « …… » devant : jamais
  par la couleur seule). Onglets en rubans sur le bord droit, avec leur nom.
  Corps du texte ≥ 16 px, lisible en 1280 × 720, défilement si besoin.
- Icônes : contrée = carré de sa couleur de carte ; matière et recette =
  `BlockIcons` ; geste = icône d'un bloc qui le représente ; étape = tampon
  rond dessiné.
- « Découvert d'abord par Tom, jour 3. » si c'est un autre ; « Tu es le
  premier Passeur à l'avoir vu. » si c'est toi **et** `had_guests` ; rien en
  solo.
- Les entrées nouvelles depuis la dernière ouverture portent ✦ (mémoire du
  client seulement).
- **Voyages** : à gauche le journal daté (calculé, regroupé par jour, plus
  récent en haut : « Jour 4 · Arrivé dans le marais. · Fabriqué la première
  lanterne. ») ; à droite « En chiffres » (à pied 3,2 km, en radeau 1,4 km,
  plus haut 61 m au-dessus de la mer, plus loin 940 m du point d'arrivée,
  blocs posés « 1 204 » avec espace insécable, jours de voyage) et les
  tampons des étapes.
- J ferme le sac et la carte ; le sac et la carte ferment le carnet ; souris
  libérée tant qu'il est ouvert ; bouton « Carnet de route (J) » dans la
  pause. Ouvrir le carnet demande les chiffres à jour (`request_journal`,
  bridé) et fait la dernière piste.

## 6. Caméras (client seul : aucune règle, aucun RPC)

- **`client/camera_rig.gd`** (`CameraRig`) : sa propre `Camera3D` ; la caméra
  de tête reste l'**œil** (visée, `summon_point`), non courante hors première
  personne. Modes `FIRST`, `THIRD`, `PHOTO` ; raisons de forcer la troisième
  personne : `helm` (commit 5), `emote` (commit 6). Préférence V gardée dans
  le profil (`[options] vue`).
- **Troisième personne** : pivot à l'œil, épaule `WS.THIRD_PERSON_SHOULDER`
  (0,5 à droite, 0,3 au-dessus), recul `WS.THIRD_PERSON_DISTANCE` (3,2).
  Collision par **rayon voxel** du pivot vers l'arrière (`VoxelTool.raycast`,
  ignore les radeaux) : distance = touché − `WS.THIRD_PERSON_MARGIN`, au moins
  `WS.THIRD_PERSON_MIN_DISTANCE` ; on se rapproche tout de suite, on repart en
  douceur. Au-dessus de l'eau, la caméra reste à `SEA_LEVEL +
  WS.THIRD_PERSON_WATER_CLEARANCE` au moins sauf si le joueur plonge. Pivot
  lissé (`WS.THIRD_PERSON_FOLLOW_SMOOTHING`) pour ne pas saccader au radeau.
  Le Passeur local passe d'« ombre seule » à visible ; trop près, sa tête se
  cache.
- **À la barre** : troisième personne automatique, plus haute et plus loin
  (`WS.THIRD_PERSON_HELM_DISTANCE`, `_HELM_HEIGHT`) ; lâcher la barre rend le
  mode d'avant ; V reste permis.
- **Visée depuis l'œil** (`BlockInteraction`) : fonction pure
  `BlockInteraction.aim_ray(cam_pos, cam_dir, eye) -> [origin, length]` :
  l'origine est le point du rayon de la caméra le plus proche de l'œil ; un
  bloc touché n'est gardé que si sa distance à l'œil (point le plus proche,
  comme `_check_common` du serveur) est ≤ `PLAYER_REACH`. En première
  personne, comportement identique à aujourd'hui.
- **Bras en vue subjective** (`client/avatar/first_person_arms.gd`) : bras
  droit (manche du manteau, main à la peau, pièces et couleurs de
  `PasseurMesh`) et bloc tenu (`held_mesh`), enfant de la caméra de tête,
  **mis à l'échelle autour de l'œil** (`WS.FP_ARMS_SCALE` ≈ 0,3 : même image,
  mais à moins de 0,2 bloc de l'œil, donc jamais dans un mur), au-delà du plan
  proche. Pose pure `FirstPersonArms.pose(gesture, t, bob)` : respiration,
  balancement au pas, creuser (`AVATAR_DIG_TIME`), poser
  (`AVATAR_PLACE_TIME`), main qui s'abaisse au changement de case. Sans
  ombre ; cachés en troisième personne, en photo, au chargement, et si le
  réglage « bras » est coupé (pause). À vérifier en capture : voile des
  arêtes et SSAO sur les bras (sinon les sortir du voile).
- **Mode photo** (P) : interface masquée (N : noms des joueurs), caméra libre
  (ZQSD, souris, Espace / Ctrl, molette = focale 30 à 100) dans un rayon de
  `WS.PHOTO_MAX_DISTANCE` (16) autour du joueur, **sans passer à travers le
  terrain** (rayon voxel de l'œil à la caméra : pas de regard dans la base
  d'un autre). Le Passeur ne bouge plus mais continue d'envoyer sa position ;
  l'heure n'est pas modifiable. Clic ou Entrée : PNG dans
  `user://photos/waystone_AAAA-MM-JJ_HH-MM-SS.png`, puis notification
  « Photo enregistrée. » au retour. P ou Échap : sortie.
- Touches ajoutées (`project.godot`) : `toggle_view` V, `toggle_journal` J,
  `photo_mode` P, `emote_menu` G.

## 7. Mon Passeur et émotes

### 7.1 Apparence
```
┌ Mon Passeur ──────────────────────────────────────────────────────────┐
│ ┌──────────────────────────────┐  Carrure   ( Fine ) [Moyenne] (Robuste)│
│ │  aperçu 3D (SubViewport,     │  Coupe     [Courte] ( Queue ) (Bonnet) │
│ │  monde à lui), le Passeur    │  Peau      ● ● ● ● ● ●     Miel         │
│ │  tourne lentement ; glisser  │  Cheveux   ● ● ● ● ● ●     Châtains     │
│ │  pour tourner                │  Manteau   ●●●●●●●●●●●●●●●● Sapin       │
│ │                              │  Écharpe   ●●●●●●●●●●●●●●●● Ocre        │
│ └──────────────────────────────┘  Pantalon  ●●●●●●●●●●●●●●●● Lin         │
│                                   L'écharpe se voit peu sur ce manteau.  │
│                [ Au hasard ] [ Allure de mon pseudo ] [ Annuler ] [ Valider ]│
└───────────────────────────────────────────────────────────────────────┘
```
- Choix = exactement `Appearance.choices_of` (16 couleurs pour manteau,
  écharpe, pantalon). Chaque pastille a son **nom** (survol et à droite de la
  ligne) : `WS.AVATAR_CHOICE_NAMES` — palette : Rouille, Corail, Ocre, Paille,
  Mousse, Sapin, Lagon, Ciel, Marine, Iris, Prune, Rose, Noisette, Lin,
  Ardoise, Écru ; peaux : Claire, Dorée, Miel, Cuivrée, Brune, Ébène ;
  cheveux : Noirs, Châtains, Cuivre, Blonds, Roux, Gris ; carrures : Fine,
  Moyenne, Robuste ; coupes : Courte, Queue de cheval, Bonnet.
- Conseil sans blocage si `Appearance.contrasts` est faux. « Au hasard » ne
  tire que des combinaisons contrastées. « Allure de mon pseudo » =
  `from_nickname`.
- **Profil** : `user://profil.cfg` (ou le profil `--profil=`), section
  `[apparence]`, une clé texte par choix ; rien n'est écrit tant que le
  joueur n'a rien validé (l'allure suit alors le pseudo, comme aujourd'hui) ;
  écriture sûre (`.tmp` puis renommage). Section `[souvenirs]` réservée au
  jalon 9. Même apparence dans tous les mondes.
- Modifiable **depuis le menu principal** seulement au jalon 8.

### 7.2 Réseau et vérification
`request_join` reçoit `"appearance"` **dans son dictionnaire** (signature
inchangée). Le serveur la passe par `Appearance.sanitize(v, pseudo)` (clés
connues seulement, valeurs hors listes remplacées par l'allure du pseudo,
rien refusé), la garde sur `ServerPlayer.appearance`, **ne la sauvegarde
pas** (le profil fait foi), et l'envoie : `world_info["appearance"]` (le
joueur local montre la version vérifiée : ombre, bras, troisième personne),
et `"appearance"` dans chaque entrée de la liste des joueurs.
`receive_player_joined(entry: Dictionary)` prend la même forme qu'une entrée
de la liste (`{id, nickname, state, appearance, emote}`).

### 7.3 Émotes (G)
```
                    Saluer
        Montrer              Applaudir
                     ✋
     Regarder les étoiles   S'asseoir
```
- G maintenu : roue au centre, la souris choisit une part, relâcher joue
  l'émote (relâcher au centre annule) ; touches 1 à 5 tant qu'elle est
  ouverte. La vue ne tourne pas pendant ce temps.
- `WS.EMOTES` (clé → durée, en boucle ou non, permise à la barre) :
  `waystone:wave` 2 s (barre : oui), `waystone:point` 2,5 s, bras tendu dans
  la direction du regard (oui), `waystone:clap` 2 s (oui), `waystone:sit` en
  boucle, en tailleur (non), `waystone:stargaze` en boucle, allongé sur le
  dos, mains sous la tête (non). Poses pures `AvatarMotion.emote_pose(key, t,
  look_pitch)`.
- Le client joue l'émote tout de suite, puis `request_emote(key: String)` ;
  le serveur vérifie la clé, l'intervalle (`WS.EMOTE_MIN_INTERVAL`) et la
  barre, relaie `receive_player_emote(peer_id, key)` aux
  `gesture_recipients` et émet `emote_relayed`. Il garde l'émote en boucle
  en cours sur `ServerPlayer.emote` (effacée dès un déplacement de plus de
  `WS.EMOTE_LOOP_STOP_DISTANCE`, une action ou la barre) : un joueur qui
  arrive voit Tom déjà assis (champ `emote` de l'entrée).
- Une émote en boucle s'arrête dès que le joueur bouge, sur chaque machine
  (`AvatarMotion.emote_should_stop`), sans message « fin d'émote ». Chez soi,
  elle passe en troisième personne (raison `emote`) jusqu'au premier pas.

## 8. Réseau : récapitulatif

| Message | Sens | Commit | Protocole |
|---|---|---|---|
| (aucun : R2, R4 ; inventaire réseau toujours en ids) | — | 1 | 12 |
| `world_info["rules"]` = `{preset, values}` | serveur → client | 2 | **13** |
| `world_info["journal"]`, `["discoveries"]`, `["had_guests"]` ; `receive_journal_entry(category: String, key: String, entry: Dictionary)` au joueur ; `receive_discovery(category: String, key: String, by: String, day: int)` à tous ; `receive_had_guests()` aux joueurs déjà là quand un second pseudo entre | serveur → client | 3 | **14** |
| `request_journal()` → `receive_journal(journal: Dictionary)` (bridé, `WS.JOURNAL_REQUEST_INTERVAL`) ; `request_pistes_done()` | aller-retour | 4 | **15** |
| `request_join` : `"appearance"` (dans le dictionnaire) ; `world_info["appearance"]` ; entrées de la liste `appearance`, `emote` ; `receive_player_joined(entry: Dictionary)` ; `request_emote(key: String)` → `receive_player_emote(peer_id: int, key: String)` | les deux | 6 | **16** |

`request_hello`, `receive_hello` et `request_join` gardent leur signature. Si
la valeur courante a bougé entre-temps, on repart de la valeur courante +1.

## 9. Constantes `WS` (commentaires en français)
`SAVE_FORMAT_VERSION := 2` ; `RULES_PRESETS`, `RULES_DEFAULT`,
`VOYAGE_MAX_HORIZONTAL_SPEED` ; `DAY_MOMENTS`, `DAWN_CARD_FADE_IN`,
`_HOLD`, `_FADE_OUT` ; `JOURNAL_SAMPLE_INTERVAL`, `JOURNAL_REGION_DWELL`,
`JOURNAL_MAX_ENTRIES`, `JOURNAL_KM`, `OPEN_SEA_DEPTH`, `UNDERGROUND_DEPTH`,
`UNDERGROUND_COVER`, `WORLD_EDGE_FACTOR`, `JOURNAL_WEEK_DAYS`,
`JOURNAL_NOTIFY_GROUP`, `JOURNAL_REQUEST_INTERVAL`, `PISTE_EVENING_PHASE`,
`PISTE_DONE_FADE` ; `THIRD_PERSON_*`, `FP_ARMS_SCALE`, `PHOTO_MAX_DISTANCE`,
`PHOTO_FOV_MIN/MAX`, `PHOTO_DIR` ; `AVATAR_CHOICE_NAMES` ; `EMOTES`,
`EMOTE_MIN_INTERVAL`, `EMOTE_LOOP_STOP_DISTANCE`.

## 10. Tests (`tests/run_tests.gd`, un par règle) et test réseau

- **Commit 1** : `text_key`/`id_of` aller-retour et clés uniques ;
  `_test_world_save` (format 1 → table et format 2 ; entrée inconnue gardée ;
  conflit refusé, fichier identique octet pour octet ; format 9 relu reste 9) ;
  inventaire `{"1": 12}` réécrit `{"waystone:stone": 12}`, inconnues
  gardées, `to_network` en ids ; barre en ids réécrite en clés,
  `"waystone:air"` = case vide ; joueur complet aller-retour à l'identique ;
  `_test_hotbar_saved` lit des clés texte sur le disque ; versions en « au
  moins ».
- **Commit 2** : `WorldRules` (défaut, préréglages, inconnu, `overrides`
  inconnus gardés) ; monde sans `rules` = *Balade* ; aller-retour *Voyage* ;
  garde-fou horizontal (bridé en *Voyage*, course et chute libres, radeau et
  barre libres, *Balade* inchangé, téléportation non bridée) ;
  `DayCycle.dawn_crossed` (aube franchie, non franchie, plusieurs jours = une
  fois) ; moments ; F refusé en *Voyage* (joueur sans voler). Réseau : le
  client reçoit `rules` *Balade* et l'hôte vole toujours.
- **Commit 3** : `Journal` (note une seule fois, inconnues gardées,
  plafond, aller-retour JSON) ; `region_of` (îlots, large, cimes, côte) ;
  `Discoveries` (le premier seulement) ; `next_piste` (ordre, sauts, soir
  prioritaire, `pistes_done`) ; données `carnet.json` (lisible, clés
  uniques, toutes les contrées/matières/recettes du jeu couvertes, aucune
  clé sans espace de noms) ; serveur : casse, fabrication réussie / refusée,
  base, radeau, barre, lumière posée, relevé de contrée une fois et pas plus
  d'une fois par seconde, distances qui ignorent H, première nuit ;
  migration d'un vétéran ; rechargement. Réseau : le client casse un bloc
  et reçoit `receive_journal_entry` ; l'hôte reçoit `receive_discovery`
  avec le pseudo du client.
- **Commit 4** : `recipe_hint` pour toutes les recettes ; « sert à »
  calculé ; panneau construit sans erreur avec un carnet vide, complet, ou
  avec des clés inconnues ; `request_journal` bridé et réservé au demandeur ;
  `request_pistes_done`. Réseau : aller-retour `request_journal`, distance
  > 0.
- **Commit 5** : position de caméra pure (recul contre un mur, garde
  au-dessus de l'eau) ; transitions (V, barre puis retour au mode d'avant,
  même si on était déjà en troisième) ; `aim_ray` (bloc à 5 de l'œil visé,
  à 7 non, bloc entre caméra et joueur ignoré) ; casser en visant en
  troisième personne ; bras : projection conservée par la mise à l'échelle,
  distance à l'œil < `PLAYER_RADIUS`, cachés hors `FIRST`, triangles bornés ;
  photo : rayon borné, pas dans un bloc, PNG écrit puis supprimé.
- **Commit 6** : `sanitize` (hors palette, mauvais type, clé inconnue,
  dictionnaire géant) ; profil aller-retour, absent → allure du pseudo,
  abîmé → défaut ; `request_join` avec apparence invalide → version
  nettoyée dans la liste, sans champ → allure du pseudo ; émotes (clé
  inconnue, trop rapprochées, boucle à la barre refusées ; `emote_pose` fini
  sur toute la durée ; `emote_should_stop` ; émote en boucle transmise à un
  arrivant). Réseau : l'hôte voit l'apparence du profil `test_client` ;
  l'émote du client est relayée une fois, une clé inconnue jamais.

## 11. Captures

Dans `/tmp/claude-0/s/543511914412/scratchpad/j8/<étape>/`, comparées à
`…/scratchpad/caps7_final` (`1_sol_vue_joueur`, `1h_sac`, `1i_fabrication`,
`1g_carte`, `7c_passeur_barre`, `7g_trois_passeurs`). À partir du commit 3,
`tools/screenshot.gd` met `pistes_done` pour son joueur, sauf dans les captures
de pistes (les anciennes restent comparables ; seule la ligne du jour
diffère, à signaler).

| Commit | Captures |
|---|---|
| 1 | aucune nouvelle ; contrôle `1_sol_vue_joueur`, `1h_sac`, `1o_blocs_inconnus` identiques |
| 2 | `8a_menu_regles`, `8b_jour_hud`, `8c_aube_jour`, `8d_vol_refuse` |
| 3 | `8e_piste_debut`, `8f_piste_soir`, `8g_note_carnet` |
| 4 | `8h_carnet_contrees`, `8i_carnet_matieres`, `8j_carnet_savoir_faire`, `8k_carnet_voyages`, `8l_carnet_vide` |
| 5 | `8m_troisieme_personne`, `8n_barre_auto`, `8o_3p_contre_falaise`, `8p_bras_bloc_en_main`, `8q_bras_contre_mur`, `8r_mode_photo` |
| 6 | `8s_mon_passeur`, `8t_trois_passeurs_perso`, `8u_roue_emotes`, `8v_emote_saluer`, `8w_emotes_nuit` |

## 12. Commits (un par étape, messages en français)

Avant chaque commit : `tools/run_tests.sh` (0 échec, aucune ligne `ERROR:`)
et `tools/run_net_test.sh` (code 0).

| # | Commit | Protocole | Durée |
|---|---|---|---|
| 1 | « Jalon 8 : sauvegardes par clé texte (table des blocs, inventaire et barre) » | 12 | 1 j |
| 2 | « Jalon 8 : règles du monde (Balade, Voyage) et compteur de jours » | 13 | 1,5 j |
| 3 | « Jalon 8 : carnet de route tenu par le serveur, et pistes » | 14 | 2,5 j |
| 4 | « Jalon 8 : le carnet de route (J) » | 15 | 2 j |
| 5 | « Jalon 8 : troisième personne, bras en vue subjective et mode photo » | inchangé (15) | 3 j |
| 6 | « Jalon 8 : Mon Passeur, émotes, documentation » | 16 | 3 j |

### Critères d'acceptation
1. Un monde du jalon 7 s'ouvre sans perte (inventaire, barre, chunks) ; après
   sauvegarde, `world.json` a la table et le format 2, `players/*.json` des
   clés texte ; rouvert, le monde redonne exactement le même état ; le
   réseau est inchangé (test réseau vert sans modification).
2. Un ancien monde s'ouvre en *Balade*, F vole comme avant ; un nouveau monde
   *Voyage* refuse F avec le message et bride un vol forcé ; « Jour N ·
   moment » visible ; la carte de l'aube passe à N+1 ; le choix des règles
   n'apparaît que pour un monde nouveau.
3. Dans un nouveau monde, les pistes s'enchaînent en une dizaine de minutes,
   une seule à la fois ; un vétéran n'en voit aucune ; le carnet survit au
   rechargement ; en multi, la première découverte porte le bon pseudo chez
   tous.
4. J ouvre et ferme le carnet (Échap aussi), qui ne s'ouvre jamais par-dessus
   le sac ou la carte ; ton de journal, aucun pourcentage ; les indices ne
   verrouillent rien.
5. V marche à pied et à la nage ; la barre passe en troisième personne et la
   lâcher rend le mode d'avant ; on casse et pose en troisième personne le
   bloc du réticule ; la caméra ne traverse pas une falaise ; le bras tient le
   bloc choisi et ne traverse pas un mur collé ; la photo masque l'interface,
   reste dans son rayon et écrit le PNG ; aucun surcoût mesurable
   (`tools/mesh_cost.gd`).
6. L'apparence choisie se retrouve en jeu chez soi et chez les autres, dans
   tous les mondes ; un profil trafiqué est ramené aux choix connus ; les 5
   émotes sont lisibles de loin ; « assis » et « étoiles » durent jusqu'au
   premier pas ; personne ne peut inonder le serveur d'émotes ; README,
   `CLAUDE.md` et `docs/cadrage.md` à jour.

### Si le jalon déborde (ordre de sacrifice)
1. La roue des émotes devient une rangée de 5 boutons ; puis les émotes
   passent au jalon 9.
2. Les bras en vue subjective passent en polish.
3. L'enregistrement PNG du mode photo (garder interface masquée et caméra
   libre).
4. L'onglet Voyages se réduit à l'en-tête et aux étapes.

On ne sacrifie jamais les commits 1 à 4 : ce sont le but et les données.

## 13. Règles à ajouter dans `CLAUDE.md` (dernier commit)
- **Carnet** : tenu par le serveur seul (`server/journal_keeper.gd`), logique
  pure dans `core/journal.gd`, textes dans `content/waystone/carnet.json` ;
  entrées par clé texte `waystone:…`, inconnues gardées ; contrée relevée au
  plus une fois par seconde ; carnet dans `players/<clé>.json`, découvertes
  dans `world.json`. Les pistes ne sont que de l'affichage calculé à partir
  du carnet.
- **Règles du monde** (`core/world_rules.gd`, `world.json` → `rules`) :
  préréglage stocké (pas les valeurs), choisi à la création, *Balade* par
  défaut et pour les mondes existants ; appliquées par le serveur ; le client
  ne fait qu'afficher et refuser F.
- **Sauvegardes** : table `blocks` dans `world.json` (format 2) ; inventaire et
  barre sauvegardés par clé texte, réseau par id.
- **Apparence** : vient du profil du joueur, passe dans le dictionnaire de
  `request_join`, nettoyée par `Appearance.sanitize`, jamais sauvegardée par
  le serveur. Émotes par clé texte, relayées seulement après validation.
- **Caméras, bras, mode photo** : client seul ; la visée part toujours de
  l'œil avec la portée du serveur (`BlockInteraction.aim_ray`).
- **Textes à l'écran** : touches via `KeyLabels.of(action)`, jamais écrites
  en dur.

## Hors périmètre (reporté)

- Changer les règles d'un monde en partie (hôte), réglages fins
  (`overrides`) à l'écran ; détection « en l'air trop longtemps »
  (`FlightGuard`) ;
- souvenirs par biome (jalon 9 ; section `[souvenirs]` du profil réservée),
  onglets « Pierres » (jalon 9) et « Bêtes » (jalon 10), étape « Compagnon de
  route » ;
- apparence modifiable en partie (`request_set_appearance`), pièces de tenue
  supplémentaires ;
- écran de réglages complet (taille du texte, champ de vision, durée des
  messages, mouvement réduit), réaffectation des touches ;
- mode photo : flou de profondeur, filtres, roulis, cadre « page de carnet »,
  retardateur, F12, bouton « ouvrir le dossier des photos » ;
- notes personnelles dans le carnet, vignettes de carte dans les pages ;
- émotes supplémentaires (danser, hausser les épaules, réfléchir) ;
- lanterne tenue qui éclaire ; remappage des ids par la table (jalon 14).
