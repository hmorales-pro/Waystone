# Jalon 6 « Boucle de jeu » : arbitrage des trois conceptions et conception finale

## Ce que j'ai vérifié dans le code

- **`World.get_block` et `block_at` doivent concorder exactement.** Pour un chunk non chargé, `World.get_block` utilise `edits.get_block(pos)`, ou `shape.block_at` à défaut (`world/world.gd:62-68`). `apply_block_change` enregistre la différence par rapport à `shape.block_at` (l.79), et `ChunkEdits.set_block` efface l'entrée quand le bloc posé est égal au bloc naturel. Le client applique aussi `apply_block_change`.
  - Conséquence : tout élément généré doit être reproduit exactement par `block_at`, côté serveur comme côté client. Sinon, des modifications disparaissent ou apparaissent sans le moindre message.
- **L'atlas déborde à partir de l'id 16.** `BlockLibrary.base_tile(id) = Vector2i(id, 0)`, `top_tile = (id, 2)`, `TILE_GRASS_SIDE = (0, 1)`, sur un atlas de 16×16 tuiles.
- **Constantes et sortie anticipée du générateur.** `TERRAIN_MAX_Y = 166`, `STONE_PEAK_Y = 123`, `SEA_LEVEL = 64`, `BEACH_HEIGHT = 1`, `DIRT_DEPTH = 4`. Le générateur saute un chunk si `oy >= TERRAIN_MAX_Y and oy >= SEA_LEVEL`.
  - Un arbre ne pousse que sur l'herbe ou la boue, donc sous 123. Son sommet reste sous 123 + 6 + 1 = 130, en dessous de 166. La sortie anticipée reste juste : il suffit d'un test qui le vérifie.
- **Inventaire et barre de blocs.**
  - `Inventory` ne compte que les blocs de `PLACEABLE` (`can_add`, `add` et `load_dict` filtrent).
  - `PLANKS` n'est pas posable aujourd'hui : il faut l'ajouter à `PLACEABLE`, sinon impossible de fabriquer des planches.
  - La barre de blocs est la constante `Blocks.HOTBAR` (5 cases), utilisée dans `hud.gd:210`, `block_interaction.gd:32-44` et `tools/screenshot.gd:54` (qui se sert même de `PLACEABLE.find`).
  - Les actions `slot_1` à `slot_5` sont définies dans `project.godot`.
- **Ce qui existe déjà et qu'on réutilise.**
  - Les fichiers joueur passent par `ServerPlayer.to_dict()` / `load_dict()`, qui acceptent un champ supplémentaire facultatif.
  - `receive_world_info(info: Dictionary)` se complète par de nouvelles clés, sans toucher à sa signature.
  - `game.gd:116` compare déjà `worldgen_version`.
  - La scène a un `Sun` (`DirectionalLight3D`) et un `WorldEnvironment` avec `ProceduralSkyMaterial`. `_update_edge_fog` règle seulement `fog_density`.
  - Le renderer est Forward+ (par défaut).

### Un point faux dans la conception « tech »

Elle affirme que les arbres débordent de leur cellule. Avec un tronc décalé de 2 à 5 dans une cellule de 8 et un rayon de couronne de 2, la couronne tient dans la cellule (colonnes 0 à 7). Les conceptions « gameplay » et « minimal » l'avaient vu. On en tire une règle simple : **chaque colonne ne dépend que d'une cellule**.

## Notes

| Critère (sur 10) | gameplay | tech | minimal |
|---|---|---|---|
| Fidélité aux piliers (chill, le voyage compte) | **9** | 7 (cuivre et tourbe : plus d'une ressource par biome ; le marais ne sert à rien pour la lanterne) | 7 (fabrication enfermée dans les bases ; champignon cubique posé sur le sol) |
| Faisabilité et risque | 7 (éléments dans une seule cellule ; station vérifiée dans les `edits` ; mais migration du format d'inventaire) | 8 (pièges listés, mesures réelles ; une erreur sur le débordement des arbres) | **8** (cellule alignée, peu de pièces) |
| Performance | 7 (estimations seulement, seuil de 12 ms trop lâche) | **9** (mesuré : 868 µs par chunk, 1,17 µs par colonne) | 8 |
| Testabilité | **9** | 8 | 7 |
| Périmètre | 6 (22 blocs, fleurs, retours d'interface nombreux) | 7 | **9** (mais barre de blocs non sauvegardée) |
| **Total** | **7,6** | **7,8** | **7,8** |

La synthèse prend la **structure et les mesures de « tech »**, le **contenu, les recettes et l'expérience de « gameplay »**, et les **coupes de périmètre de « minimal »**.

---

# Conception finale

## 0. La boucle de jeu visée

1. On apparaît en plaine ou en forêt.
2. Avec le bois et la pierre proches, on fait des planches, un établi, puis un feu de camp : c'est la première lumière.
3. La carte (M) montre les biomes avec une légende biome → ressource. Les recettes indiquent « se trouve : marais ».
4. La lanterne, objectif du jalon, demande quatre biomes : plage, montagne, marais et forêt.
5. La nuit est courte, claire et sans menace. Le marais brille, le totem et les lanternes éclairent.

Une seule ressource dominante par biome :

| Biome | Ressource dominante |
|---|---|
| Forêt | Tronc |
| Plaine | Argile |
| Marais | Mousse luisante |
| Montagne | Minerai de charbon |
| Plage et îlots | Sable |

## 1. Biomes

### `world/biomes.gd` (`class_name Biomes`)

Les ids de biome ne sont pas sauvegardés, mais ils entrent dans l'empreinte du relief : on les garde stables.

```
const OCEAN := 0, BEACH := 1, PLAINS := 2, FOREST := 3, MARSH := 4, MOUNTAINS := 5
const DEFS := [
 {"key":"ocean","name":"Océan","map_color":Color("1d4f91"),"resource":-1,"tree_per_mille":0},
 {"key":"beach","name":"Plage et îlots","map_color":Color("e3d29a"),"resource":Blocks.SAND,"tree_per_mille":60},
 {"key":"plains","name":"Plaine","map_color":Color("9cc96b"),"resource":Blocks.CLAY,"tree_per_mille":40},
 {"key":"forest","name":"Forêt","map_color":Color("3f7d3a"),"resource":Blocks.LOG,"tree_per_mille":800},
 {"key":"marsh","name":"Marais","map_color":Color("5f6b3a"),"resource":Blocks.GLOWMOSS,"tree_per_mille":120},
 {"key":"mountains","name":"Montagne","map_color":Color("9a9da1"),"resource":Blocks.COAL_ORE,"tree_per_mille":120},
]
static func get_display_name(id) -> String
static func tree_per_mille(id) -> int
static func biome_of_resource(block_id) -> int   # pour le texte « se trouve : … », -1 sinon
```

### Bruits ajoutés dans `WorldShape._init`

Chaque bruit a sa sous-seed dérivée.

| Bruit | Sous-seed | Type | Octaves | Fréquence | Évalué |
|---|---|---|---|---|---|
| `_humidity` | `derive_seed(seed, 4)` | SIMPLEX_SMOOTH, FBM | 2 | `WS.HUMIDITY_FREQUENCY = 1.0/520.0` | partout |
| `_detail` | 5 | SIMPLEX_SMOOTH | 1 | `WS.DETAIL_FREQUENCY = 1.0/22.0` | seulement si `w_plain > 0` ou `w_marsh > 0` (mares, plaques d'argile, mousse) |
| `_islands` | 6 | SIMPLEX_SMOOTH | 1 | `WS.ISLAND_FREQUENCY = 1.0/70.0` | seulement si `c < WS.COAST_START` |

Le reste vit dans une nouvelle classe `world/features.gd` (`class_name WorldFeatures`, fonctions statiques uniquement) :

- `tree_seed := derive_seed(seed, 10)` et `ore_seed := derive_seed(seed, 11)`, calculés une fois et stockés sur `WorldShape` (champs en lecture seule).
- Le hachage entier pur, figé par un test :

```gdscript
static func hash2(s: int, a: int, b: int) -> int:   # 0..0x7FFFFFFF, entiers seulement
	var h := s ^ (a * 0x1F1F1F1F) ^ (b * 0x5BD1E995)
	h = (h ^ (h >> 15)) * 0x2C1B3C6D
	h = (h ^ (h >> 12)) * 0x297A2D39
	return (h ^ (h >> 15)) & 0x7FFFFFFF
```

### API de `WorldShape`

- `column(x, z) -> Vector3i(h, biome, top_block)` fait tout le calcul d'une colonne.
- `surface_height(x, z)` renvoie `column(x, z).x`, pour ne casser aucun appelant ni aucun test.
- `biome_at(x, z)` renvoie `column(x, z).y`.
- `static column_block(h, top, y)` remplace `column_block(h, y)`. L'ancienne signature reste comme enveloppe, avec `top = surface_block_for_height(h)`, pour les anciens tests.
- `static subsoil_of(top)`.
- `static stone_top(h, top)` : premier y qui n'est plus de la pierre. Il vaut `h - 1` pour un dessus STONE ou SNOW, et `max(0, h - 1 - DIRT_DEPTH)` sinon.

### Relief v2 dans `column`

Toutes les transitions sont continues, sans falaise aux frontières.

```
c, hills, ridge, inland                                    # inchangés
mountain_w = ridge*ridge*inland
hum        = _humidity(x,z)
w_plain    = 1 - smoothstep(PLAINS_HUM_MAX - BIOME_BLEND, PLAINS_HUM_MAX + BIOME_BLEND, hum)
w_marsh    = smoothstep(MARSH_HUM_MIN - BIOME_BLEND, MARSH_HUM_MIN + BIOME_BLEND, hum)
             * smoothstep(INLAND_START, MARSH_INLAND_FULL, c) * (1 - smoothstep(0, MARSH_MOUNTAIN_CUTOFF, mountain_w))
hills_f    = lerp(1, PLAINS_HILLS_FACTOR, w_plain)
land_h     = LAND_BASE + hills*HILLS_AMPLITUDE*lerp(COAST_HILLS_FACTOR,1,inland)*hills_f + mountain_w*MOUNTAIN_AMPLITUDE
if w_marsh > 0:
    d = _detail(x,z)
    marsh_h = (SEA_LEVEL + MARSH_RISE) - MARSH_POOL_DEPTH * smoothstep(MOSS_RING_MIN, MARSH_POOL_THRESHOLD, d)
    land_h = lerp(land_h, marsh_h, w_marsh)                # mares de 1 à 2 blocs de fond, continues
ocean_h : formule actuelle, puis îlots si c < COAST_START :
    band = smoothstep(ISLAND_C_MIN, ISLAND_C_FULL, c) * (1 - smoothstep(ISLAND_C_STOP, COAST_START, c))
    bump = clamp((isl - ISLAND_THRESHOLD)/(1 - ISLAND_THRESHOLD), 0, 1) * band
    ocean_h = lerp(ocean_h, SEA_LEVEL + ISLAND_HEIGHT, smoothstep(0, 1, bump*ISLAND_SHARPNESS))
h = mélange côtier actuel, clampi(1, TERRAIN_MAX_Y)
```

### Choix du biome, dans cet ordre

1. Si `h < SEA_LEVEL` et `c < COAST_START` : OCEAN.
2. Si `h <= SEA_LEVEL + BEACH_BIOME_SAND_HEIGHT` et que `c < COAST_END` ou qu'on est sur un îlot (`c < COAST_START`) : BEACH.
3. Si `mountain_w > MOUNTAIN_BIOME_MIN` : MOUNTAINS.
4. Si `w_marsh >= 0.5` : MARSH.
5. Si `w_plain >= 0.5` : PLAINS.
6. Sinon : FOREST.

### Bloc de dessus et sous-sol

| Biome | Bloc de dessus | Sous-sol |
|---|---|---|
| OCEAN, BEACH | SAND | SAND |
| PLAINS | CLAY si `d > CLAY_PATCH_THRESHOLD` ou sous l'eau ; SAND si `h <= SEA_LEVEL + BEACH_HEIGHT` ; sinon GRASS | DIRT sous GRASS ; CLAY sur `CLAY_DEPTH` blocs puis DIRT sous CLAY |
| FOREST | SAND au bord de l'eau ou dessous, sinon GRASS | DIRT |
| MARSH | MUD si `h < SEA_LEVEL` (fond de mare) ; GLOWMOSS si `MOSS_RING_MIN < d <= MARSH_POOL_THRESHOLD` (anneaux lumineux autour des mares) ; sinon MUD | MUD sur `MUD_DEPTH` blocs puis DIRT |
| MOUNTAINS | SNOW si `h > SNOW_Y` ; STONE si `h > STONE_PEAK_Y` ; sinon GRASS | STONE sous STONE et SNOW |

`surface_block_for_height(h)` reste en place pour la compatibilité, mais la génération ne l'utilise plus.

### Point d'apparition

`_is_good_spawn` exige en plus :

- un biome PLAINS ou FOREST ;
- un dessus GRASS ;
- `block_at(x, h, z) == AIR` et `block_at(x, h + 1, z) == AIR`, pour ne pas apparaître dans un tronc.

### Nouvelles constantes WS (section Relief)

```gdscript
const WORLDGEN_VERSION := 2
const HUMIDITY_FREQUENCY := 1.0 / 520.0
const HUMIDITY_OCTAVES := 2
const DETAIL_FREQUENCY := 1.0 / 22.0
const ISLAND_FREQUENCY := 1.0 / 70.0
const BIOME_BLEND := 0.08
const PLAINS_HUM_MAX := -0.10
const PLAINS_HILLS_FACTOR := 0.35
const MARSH_HUM_MIN := 0.30
const MARSH_INLAND_FULL := 0.25
const MARSH_MOUNTAIN_CUTOFF := 0.15
const MARSH_RISE := 1
const MARSH_POOL_DEPTH := 3.0          # SEA+1 → SEA-2 au cœur des mares
const MARSH_POOL_THRESHOLD := 0.30
const MOSS_RING_MIN := 0.12
const MUD_DEPTH := 2
const CLAY_PATCH_THRESHOLD := 0.45
const CLAY_DEPTH := 2
const MOUNTAIN_BIOME_MIN := 0.20
const SNOW_Y := LAND_BASE + HILLS_AMPLITUDE + int(MOUNTAIN_AMPLITUDE * 0.7)   # 141
const BEACH_BIOME_SAND_HEIGHT := 3
const ISLAND_C_MIN := -0.45
const ISLAND_C_FULL := -0.30
const ISLAND_C_STOP := -0.12
const ISLAND_THRESHOLD := 0.35
const ISLAND_HEIGHT := 5
const ISLAND_SHARPNESS := 2.5
```

Ce sont des valeurs de départ, à régler au commit 5 avec le test de répartition et les captures d'écran.

## 2. Éléments générés : arbres et charbon

### Règle d'or

Un élément est une fonction pure de `(seed, coordonnées entières)`. Il n'y a ni `RandomNumberGenerator`, ni `static var`, ni cache partagé ; seuls des caches locaux à un appel `_generate_block` sont permis.

**Une colonne ne dépend que d'une cellule d'arbre et d'une cellule de minerai.** Chaque élément produit, par colonne, **une seule tranche contiguë**, ce qui garde le remplissage par tranches. Deux règles empêchent tout conflit :

- un arbre ne remplace que l'AIR ;
- le minerai ne remplace que la PIERRE.

### Arbres (`WS.TREE_CELL = 6`)

- **Cellule.** `cx = floori(x / 6)`, `cz = floori(z / 6)`, `r = hash2(tree_seed, cx, cz)`.
- **Tronc.** Il est en `tx = cx*6 + 2 + (r & 1)`, `tz = cz*6 + 2 + ((r >> 1) & 1)`. Avec un rayon de couronne de 2, la couronne reste dans les colonnes 0 à 5 de la cellule.
- **Condition d'existence.**
  - `col = column(tx, tz)` ;
  - `(r >> 2) % 1000 < Biomes.tree_per_mille(col.y)` ;
  - `col.z` vaut GRASS ou MUD ;
  - `col.x > SEA_LEVEL + BEACH_HEIGHT`.
- **Dimensions.** Le tronc mesure `WS.TREE_TRUNK_MIN (4) + (r >> 12) % (WS.TREE_TRUNK_MAX (6) - WS.TREE_TRUNK_MIN + 1)`. Avec `g = col.x` et `t = g + trunk`, chaque colonne reçoit une seule tranche :

| Colonne | Tranche |
|---|---|
| Tronc | LOG sur `[g, t)`, puis LEAVES sur `[t, t+1)` (deux tranches qui se suivent) |
| Distance de Tchebychev 1 | LEAVES sur `[t-2, t+1)` |
| Distance de Tchebychev 2, sans les 4 coins | LEAVES sur `[t-2, t)` |

- **Bornage.** La tranche commence à `max(début, h_colonne)` : le feuillage ne remplace que l'air. Les feuilles sont toujours au-dessus de y = 68, donc jamais dans l'eau.
- **Fonction pure.** `WorldFeatures.tree_span(shape, x, z, h_col) -> Vector4i(log_y0, log_y1, leaf_y0, leaf_y1)` renvoie des tranches vides s'il n'y a rien.
- **`WS.FEATURE_MAX_Y`.** Il vaut `STONE_PEAK_Y + TREE_TRUNK_MAX + 1`, soit 130. Un test garantit `FEATURE_MAX_Y <= TERRAIN_MAX_Y`, ce qui garde valable la sortie anticipée du générateur.

### Charbon (`WS.ORE_CELL = 8`, qui divise 16)

- **Cellule.** `r = hash2(ore_seed, cx, cz)`. Le gisement existe si `r % 1000 < WS.ORE_CELL_PER_MILLE (450)` et que le biome de la colonne centrale est MOUNTAINS.
- **Forme.**
  - centre en `(cx*8 + 2 + r % 4, cz*8 + 2 + (r >> 3) % 4)` ;
  - rayon `1 + (r >> 6) % 2` ;
  - hauteur `cy = h_centre - 1 - (r >> 8) % WS.ORE_MAX_DEPTH (8)`.
- **Par colonne.** À une distance de Manhattan `m <= rayon`, la tranche est `[cy-(rayon-m), cy+(rayon-m)+1)`, bornée à `[0, stone_top(h_col, top_col))`, et vide si la colonne n'est pas en MOUNTAINS (un gisement au bord de la montagne s'arrête à la limite du biome).
- **Visibilité.** Le gisement affleure sur les falaises de pierre, au-dessus de 123. Ailleurs, il reste à moins de 8 blocs sous la surface.
- **Fonction pure.** `WorldFeatures.ore_span(shape, x, z, h_col, biome_col, top_col) -> Vector2i`.

### Générateur (`world/world_generator.gd`)

- `_generate_natural` construit en variables locales :
  - un cache des arbres, au plus 4×4 cellules par chunk, avec un `column()` par tronc ;
  - un cache des gisements, 2×2 cellules par chunk, avec un `column()` par centre.
- `_fill_column(buffer, lx, lz, oy, sy, col: Vector3i, tree: Vector4i, ore: Vector2i)` remplit dans l'ordre :
  1. STONE ;
  2. COAL_ORE, par-dessus la pierre ;
  3. le sous-sol ;
  4. le bloc de dessus ;
  5. WATER ;
  6. LOG ;
  7. LEAVES.
- `edits.apply_to_buffer` reste en dernier.

### `WorldShape.block_at` : toujours exact, lent mais ponctuel

```
col = column(x,z); b = column_block(col.x, col.z, y)
if b == STONE: o = ore_span(...); if o.x <= y < o.y: return COAL_ORE
elif b == AIR and y < FEATURE_MAX_Y: s = tree_span(...); if s.x<=y<s.y: return LOG; if s.z<=y<s.w: return LEAVES
return b
```

Cela coûte au plus 3 appels à `column`, soit environ 6 µs. `World.get_block`, `apply_block_change`, `_apply_pending` et `fingerprint` restent justes sans changement. `fingerprint` ajoute le biome aux valeurs.

## 3. Blocs : ids ajoutés à la fin, `COUNT := 21`

| id | Constante | Nom | Couleur / dessus | Particularités | Commit |
|---|---|---|---|---|---|
| 8 | LOG | Tronc | `6b4a2b` / `b08850` | | 1 |
| 9 | LEAVES | Feuillage | `3f7d3a` | opaque, solide | 1 |
| 10 | CLAY | Argile | `a3a9b5` | | 1 |
| 11 | MUD | Boue | `4e3b2a` / `5a4a32` | | 1 |
| 12 | GLOWMOSS | Mousse luisante | `3e6b45` / `8fe3a1` | `"emissive": true` | 1 |
| 13 | COAL_ORE | Charbon | `8a8d91`, mouchetures `2b2b2b` | `"speckle"` | 1 |
| 14 | SNOW | Neige | `f2f5f7` | | 1 |
| 15 | WORKBENCH | Établi | `a7773f` / `7a5530` | station | 4 |
| 16 | GLASS | Verre | `Color(0.85,0.95,1,0.35)` | transparent et solide | 4 |
| 17 | BRICKS | Briques | `b5523b` | | 4 |
| 18 | CUT_STONE | Pierre taillée | `9da0a4` | | 4 |
| 19 | LANTERN | Lanterne | `f6d27a` | `emissive`, `"light":{"color":Color("ffd08a"),"energy":1.6,"range":10.0}` | 4 |
| 20 | CAMPFIRE | Feu de camp | `5a3a22` / `ff9a3c` | `emissive`, `"light":{"color":Color("ff9a3c"),"energy":2.0,"range":12.0}` | 4 |

**Note sur les commits.** Tous les ids sont figés dès le commit 1 : on peut aussi déclarer les blocs 15 à 20 dès ce commit, car ils ne coûtent rien. **Choix retenu : on déclare tout au commit 1**, pour qu'aucun commit ne renumérote.

- `TOTEM` reçoit `"light": {"color": Color("f2a33a"), "energy": 1.2, "range": 8.0}`, pour qu'on retrouve sa base la nuit.
- `PLACEABLE` contient tous les ids sauf AIR, WATER et TOTEM. Il est construit dans l'ordre d'affichage et inclut PLANKS.
- `drop_of` reste l'identité, sans changement de code : on récupère le feuillage pour faire des haies, et le minerai pour l'artisanat.
- Nouvelles fonctions : `Blocks.light_of(id) -> Dictionary` (vide si le bloc n'éclaire pas) et `Blocks.is_emissive(id)`.

### `world/block_library.gd`

- Nouvelle disposition de l'atlas :
  - `base_tile(id) = Vector2i(id % 16, id / 16)`, sur les lignes 0 à 3 ;
  - `top_tile(id) = Vector2i(id % 16, 4 + id / 16)`, sur les lignes 4 à 7 ;
  - tuiles spéciales à partir de la ligne 8 : `TILE_GRASS_SIDE = (0, 8)`, `TILE_LOG_SIDE = (1, 8)` (écorce).
  - Cela suffit pour 64 blocs. L'atlas n'est pas sauvegardé, donc ce changement est sans risque.
- Les côtés « herbe » ne s'appliquent plus qu'à GRASS. Un bloc avec `top_color` mais sans tuile de côté garde sa couleur de base sur les côtés. Le LOG utilise `TILE_LOG_SIDE`.
- `_paint_speckles(img, rng, tile, color)` dessine les mouchetures, avec le RNG à seed fixe existant.
- Un 3e matériau, `emissive` : la copie de l'opaque avec `emission_enabled`, `emission_texture = atlas` et `emission_energy_multiplier = WS.EMISSIVE_ENERGY (1.0)`. Il s'applique aux blocs `emissive`. La mousse du marais brille ainsi la nuit sans aucune lumière.

## 4. Inventaire et barre de blocs

- `Inventory` ne change pas, à part que `PLACEABLE` s'élargit.
- **Nouveau `core/hotbar.gd` (`class_name Hotbar`)**, de la logique pure :
  - `slots: PackedInt32Array`, de taille `WS.HOTBAR_SIZE = 9`. `Blocks.AIR` signifie « case vide ». La case 9 vaut toujours `TOTEM`.
  - `const DEFAULT := [STONE, DIRT, GRASS, SAND, AIR, AIR, AIR, AIR, TOTEM]`.
  - `auto_fill(inv: Inventory) -> bool` : chaque bloc possédé absent de la barre va dans la première case vide. Une case qui retombe à 0 **garde son bloc**, grisé : rien ne se décale.
  - `assign(slot, id)` : pour `slot < 8`, un id posable ou AIR ; si l'id est déjà dans une autre case, on échange.
  - `static sanitize(arr) -> PackedInt32Array` : impose la taille 9, des ids posables ou AIR, le TOTEM en case 9 et aucun doublon.
- **Qui décide de la barre.** C'est une préférence d'affichage : **le client l'arrange, le serveur la sauvegarde**. Pour la pose, le serveur valide comme aujourd'hui (`is_placeable` plus l'inventaire).
  - RPC `request_set_hotbar(slots: PackedInt32Array)`, `any_peer`, `reliable`. Le serveur applique `Hotbar.sanitize`, range le résultat dans `ServerPlayer.hotbar` et l'écrit dans `to_dict()["hotbar"]`.
  - Il renvoie la barre dans `world_info["hotbar"]`. Un fichier joueur ancien, sans ce champ, donne `DEFAULT` puis `auto_fill`.
  - Le client envoie la barre au plus une fois par `WS.HOTBAR_SYNC_DELAY = 1.0` s après une modification.
- **Client.**
  - `BlockInteraction` porte `hotbar: Hotbar` et appelle `auto_fill` sur `inventory.changed`.
  - `get_selected_block()` renvoie `hotbar.slots[selected_slot]`. Une case vide, ou un compte à 0 pour un bloc limité, ne pose rien.
  - Signal `hotbar_changed`.
  - Actions `slot_6` à `slot_9` dans `project.godot`.
  - `hud.gd` construit 9 cases. Au changement de sélection, le nom du bloc s'affiche au-dessus de la barre pendant `WS.HOTBAR_LABEL_TIME = 1.5` s.
  - `tools/screenshot.gd` sélectionne la case de STONE avec `hotbar.slots.find(STONE)`.
- **Panneau « Sac »** (`client/bag_panel.gd`, action `toggle_bag` sur Tab, construit par code sur le modèle de `base_panel.gd` : souris libérée, Échap ferme). Deux colonnes :
  - **Inventaire** : une grille de pastilles avec nombre et nom, et au survol « se trouve : <biome> » (via `Biomes.biome_of_resource`). Un clic affecte le bloc à la case sélectionnée.
  - **Fabrication** : voir §5.

## 5. Artisanat

### `core/recipes.gd` (`class_name Recipes`)

Les recettes sont identifiées par leur clé texte, jamais par leur index.

```
const LIST := [
 {"key":"planks",    "in":{Blocks.LOG:1},                                    "out":Blocks.PLANKS,    "n":4, "station":false},
 {"key":"workbench", "in":{Blocks.PLANKS:4},                                 "out":Blocks.WORKBENCH, "n":1, "station":false},
 {"key":"campfire",  "in":{Blocks.LOG:2, Blocks.STONE:3},                    "out":Blocks.CAMPFIRE,  "n":1, "station":false},
 {"key":"cut_stone", "in":{Blocks.STONE:4},                                  "out":Blocks.CUT_STONE, "n":4, "station":true},
 {"key":"bricks",    "in":{Blocks.CLAY:3, Blocks.COAL_ORE:1},                "out":Blocks.BRICKS,    "n":4, "station":true},
 {"key":"glass",     "in":{Blocks.SAND:3, Blocks.COAL_ORE:1},                "out":Blocks.GLASS,     "n":3, "station":true},
 {"key":"lantern",   "in":{Blocks.GLASS:1, Blocks.GLOWMOSS:1, Blocks.PLANKS:1}, "out":Blocks.LANTERN, "n":2, "station":true},
]
static func find(key: String) -> Dictionary                                  # {} si inconnue
static func refusal(inv: Inventory, r: Dictionary, times: int, station_ok: bool) -> String
static func apply(inv: Inventory, r: Dictionary, times: int) -> bool          # tout vérifier, retirer, ajouter : tout ou rien
```

`refusal` contrôle, dans l'ordre :

1. `times` dans `[1, WS.CRAFT_MAX_BATCH = 64]` ;
2. la station ;
3. les ingrédients multipliés par `times`, avec un message du type « il manque : 2 Verre » ;
4. `inv.can_add(out, n * times)`, sinon « inventaire plein ».

### Où fabriquer

- Les recettes `station: true` demandent un **WORKBENCH ou un TOTEM** à moins de `WS.CRAFT_STATION_REACH = 4` blocs (Tchebychev) des yeux du joueur.
- Ce sont toujours des blocs posés par un joueur, donc présents dans les `edits` : on ne fait jamais appel à `block_at`.
- Nouvelle méthode `ChunkEdits.find_blocks_near(center: Vector3i, radius: int, ids: Array[int]) -> Array[Vector3i]` : un seul verrouillage, et seulement les chunks qui recoupent la boîte (au plus 8).
- On écarte l'obligation d'être dans une base (proposée par « minimal ») : elle va contre le pilier chill. Le totem compte comme établi, ce qui donne quand même un rôle à la base.

### Serveur (`server/game_server.gd`)

```gdscript
@rpc("any_peer", "call_local", "reliable")
func request_craft(key: String, times: int) -> void: handle_craft(_sender(), key, times)
func handle_craft(peer_id: int, key: String, times: int) -> String
```

- Refus possibles : « joueur inconnu », « recette inconnue », puis ceux de `Recipes.refusal`.
- Si la fabrication réussit : `Recipes.apply` puis `_send_inventory(p)`.
- En cas de refus : `_block_refusal_message`, comme pour les blocs.
- Signal `craft_action(peer_id, key, refusal)` pour les tests.
- Pas de prédiction côté client : il attend `receive_inventory`.

### Interface (colonne Fabrication du Sac)

- Toutes les recettes sont visibles dès le départ.
- Chaque ingrédient s'affiche en `possédé/requis`, en vert s'il y en a assez, sinon en gris avec « (marais) ».
- Si la station manque, la mention « près d'un établi ou d'un totem » s'affiche. Le client la calcule sur ses propres `edits`, uniquement pour l'affichage.
- Boutons « ×1 » et « ×5 ».
- `hud.notify("Nouvelle recette possible : Lanterne")` s'affiche une fois par session et par recette.

## 6. Cycle jour et nuit

### `core/day_cycle.gd` (`class_name DayCycle`, fonctions pures)

Le temps `t` se compte en **jours écoulés** (un float ; 3,6 = jour 3, 14 h 24). `phase = fposmod(t, 1)` : 0 = minuit, 0,25 = lever, 0,5 = midi.

```
sun_elevation(t) = sin((phase - 0.25) * TAU)
daylight(t)      = smoothstep(DAY_BIAS - TWILIGHT, DAY_BIAS + TWILIGHT, sun_elevation)   # nuit pleine ≈ 35 %
ambient_energy(t)= lerp(NIGHT_AMBIENT, DAY_AMBIENT, daylight)
day_number(t), clock_text(t) -> "Jour 3, 14:24"
```

Constantes WS :

```gdscript
const DAY_LENGTH := 1200.0          # 20 min
const NEW_WORLD_TIME := 0.30
const DAY_BIAS := -0.30
const TWILIGHT := 0.15
const DAY_AMBIENT := 0.7
const NIGHT_AMBIENT := 0.38
const SUN_ENERGY := 1.0
const MOON_ENERGY := 0.22
const TIME_SYNC_INTERVAL := 5.0
const TIME_SNAP := 0.01             # jour (~12 s)
```

### Serveur

- `GameServer.world_time` avance de `delta / DAY_LENGTH` dans `_physics_process`.
- Il est sauvegardé dans `world.json` par `WorldSave.world_time`, champ facultatif valant `NEW_WORLD_TIME` par défaut. `SAVE_FORMAT_VERSION` ne change pas.
- Il est envoyé dans `world_info["time"]`, puis par `game.receive_time(t: float)` (`authority`, `unreliable_ordered`) toutes les 5 s aux joueurs distants.
- `set_world_time(t)` sert aux tests et aux captures.

### Client : `client/sky_controller.gd`, nœud de `game.tscn`

- **Horloge.** Elle avance localement. À chaque `receive_time`, elle se recale d'un coup si l'écart dépasse `TIME_SNAP`, sinon elle rattrape en douceur.
- **Soleil.** `Sun` tourne avec `sun_elevation`. Énergie `SUN_ENERGY * smoothstep(-0.05, 0.15, elev)`. Couleur `ffb36b` près de l'horizon, blanche au zénith. Ombres coupées quand `daylight < 0.05`.
- **Lune.** Nouveau `Moon` (`DirectionalLight3D`, couleur `9db4ff`, sans ombres) à l'opposé du soleil, d'énergie `MOON_ENERGY * (1 - daylight)`.
- **Ciel.** Les couleurs du `ProceduralSkyMaterial` (haut et horizon) se mélangent entre trois palettes :
  - jour : `5290d9` / `b8d1eb` ;
  - crépuscule : `3a4f8a` / `f2a07b`, pondéré par `1 - abs(2*daylight - 1)` ;
  - nuit : `0d1430` / `26335c`.
- **Brouillard.** `fog_light_color` suit l'horizon. `_update_edge_fog` ne change pas.
- **Nuit chill.** L'ambiance reste au-dessus de `NIGHT_AMBIENT` : on voit toujours où l'on marche, et aucune mécanique ne s'attache à la nuit.
- **Interface.** Le debug (F3) affiche « Jour 3, 14:24 ». Les messages « Le soleil se lève » et « La nuit tombe » apparaissent une fois par transition.

### Lumières des blocs : `client/block_lights.gd`

Voxel Tools ne propage pas la lumière pour le mesher blocky, d'où ce module.

- **Sources.** Tous les blocs dont `Blocks.light_of` n'est pas vide : LANTERN, CAMPFIRE et TOTEM, toujours posés par des joueurs.
- **Suivi.** On les trouve avec `ChunkEdits.find_blocks_near(joueur, WS.BLOCK_LIGHT_VIEW = 48, ids)`. Le calcul se refait toutes les `WS.LIGHT_UPDATE_INTERVAL = 0.5` s si le joueur a bougé de plus de 4 blocs, et à chaque `World.block_changed` qui touche une source.
- **Pool.** `WS.MAX_BLOCK_LIGHTS = 12` `OmniLight3D` sans ombres, réutilisées et attribuées aux sources les plus proches.
- **Intensité.** `energy *= lerp(1.0, WS.DAY_LIGHT_FACTOR (0.0), daylight)`. Elles sont cachées quand `daylight > 0.95`.
- **Mousse luisante.** Elle n'a que son matériau émissif, aucune `OmniLight3D`.
- **Captures.** `tools/screenshot.gd --time=0.95` fixe l'heure.

## 7. Carte

- `MapView.build_image` utilise `shape.column()`. Sur terre, la couleur est un mélange de la couleur du bloc de dessus et de `Biomes.DEFS[b].map_color`, avec `WS.MAP_BIOME_TINT = 0.45`. La forêt est assombrie de `WS.MAP_FOREST_DARKEN = 0.15`. L'ombrage du relief reste.
- Une légende est dessinée dans `_draw`, en bas à gauche, avec par exemple « Forêt — bois » et « Marais — mousse luisante ».
- Coût estimé : environ 0,7 s dans le thread existant (contre 0,51 s mesuré aujourd'hui).
- **Annonce d'un biome.** Deux fois par seconde, `hud` lit `world.shape.biome_at()` sous le joueur. Si le biome reste le même pendant `WS.BIOME_ANNOUNCE_DELAY = 3.0` s, il affiche « Marais — on y trouve de la mousse luisante ». C'est un simple affichage.

## 8. Budget de performance

Mesures de « tech » : 868 µs par chunk de terre, 1,17 µs par colonne, 0,1 µs par bruit à 1 ou 2 octaves, 0,11 µs par hachage.

| Poste | Budget |
|---|---|
| `column` | ≤ 1,8 µs, soit ≤ 460 µs par chunk |
| Arbres (≤ 16 `column` + tranches) | ≤ 150 µs par chunk |
| Charbon (4 `column`) | ≤ 30 µs par chunk |
| **Chunk de terre** | **≤ 1,3 ms** (environ +35 %) |
| `block_at` | ≤ 10 µs |
| Fabrication | ≤ 1 ms |
| Lumières | ≤ 12 `OmniLight3D`, aucune le jour |

- **Garde-fous.**
  - Aucun bruit 3D ni traitement voxel par voxel.
  - `_detail` et `_islands` ne sont évalués que dans leur zone.
  - Repli si c'est trop lent : `HUMIDITY_OCTAVES = 1`.
- **Banc d'essai** `_test_generation_benchmark` :
  - il appelle `_generate_natural` sur 64 chunks de surface répartis dans les biomes et affiche les ms par chunk ;
  - il échoue au-delà de `GEN_BENCH_MAX_MS := 5.0`, une constante du fichier de test volontairement large pour la CI et lavapipe ;
  - **il est ajouté en tête du commit 1 sur le générateur v1**, et la valeur de référence est notée dans le message de commit.

## 9. Tests à ajouter (`tests/run_tests.gd`)

### Génération

1. `_test_biomes_distribution` : sur 3 seeds et une grille de 64², chaque biome terrestre fait entre 3 % et 60 % de la terre, des îlots existent, et deux `WorldShape` de même seed donnent le même `column`.
2. `_test_biome_travel` : chaque ressource dominante apparaît à moins de `WS.BIOME_MAX_TRAVEL = 900` blocs du point d'apparition (recherche grossière, 3 seeds).
3. `_test_biome_continuity` : hors montagne, l'écart de hauteur entre colonnes voisines reste ≤ `WS.MAX_BIOME_STEP = 4` ; le fond des mares est ≤ `SEA_LEVEL - 1`.
4. `_test_features_match_shape` : on cherche un chunk de forêt avec un arbre à cheval sur deux chunks, un chunk de montagne avec du charbon, un marais avec mares et mousse, et un îlot. On compare chaque voxel du générateur à `block_at`, et on vérifie la présence de LOG, LEAVES, COAL_ORE, GLOWMOSS, CLAY, MUD et SNOW.
5. `_test_trees` : la couronne reste dans sa cellule, aucun arbre ne remplace du terrain ou de l'eau, aucun arbre sur le sable ou la pierre, et `FEATURE_MAX_Y <= TERRAIN_MAX_Y`.
6. `_test_ores` : du charbon seulement en biome MONTAGNE (biome vérifié pour chaque colonne de charbon, pas seulement le centre), seulement dans la pierre, à moins de `ORE_MAX_DEPTH + 2` blocs sous la surface.
7. `_test_hash_stable` : valeurs de `hash2` codées en dur.
8. `_test_spawn` étendu : biome PLAINS ou FOREST, pas dans un tronc.
9. `_test_fingerprint` : l'empreinte contient le biome et change avec la version.
10. `_test_generation_benchmark`.

### Données

11. `_test_block_ids` : les ids 0 à 7 n'ont pas bougé, `COUNT == DEFS.size()`, les tuiles d'atlas sont uniques et dans les limites, chaque bloc `light` a sa couleur, son énergie et sa portée, et la bibliothèque contient `COUNT` modèles.
12. `_test_hotbar` : `auto_fill`, `assign` avec échange, `sanitize` (TOTEM en case 9, doublons, ids invalides), et une case à 0 qui garde son bloc.
13. `_test_recipes` :
    - clés uniques ;
    - ingrédients et résultats dans PLACEABLE, aucun résultat qui soit son propre ingrédient ;
    - chaque ressource dominante est utilisée ;
    - la lanterne dépend, directement ou non, de 3 biomes ou plus (règle « le voyage compte ») ;
    - `apply` est atomique quand il manque un ingrédient ou que l'inventaire est plein.

### Solo

14. `_test_solo_craft` :
    - des planches réussissent sans station ;
    - le verre est refusé sans station ;
    - avec un établi posé à 3 blocs, il réussit ; à 6 blocs, il est refusé ;
    - un totem sert de station ;
    - une recette inconnue, `times = 0` ou `times = 65` sont refusés ;
    - l'inventaire est intact après un refus.
15. `_test_solo_break_features` : casser un tronc donne un tronc, et la modification est enregistrée dans `edits` (différence avec `block_at`).
16. `_test_hotbar_saved` : `request_set_hotbar`, puis `save_all`, rechargement, et la barre revient dans `world_info`.
17. `_test_day_cycle` :
    - `daylight(0.5) == 1` et `daylight(0.0) == 0` ;
    - continuité au passage de 1 à 0 ;
    - la nuit dure entre 30 et 40 % du cycle ;
    - l'ambiance ≥ `NIGHT_AMBIENT`.
18. `_test_solo_time` : le temps avance, `world_info` contient `time`, `save_all` puis rechargement donnent la même valeur, et un ancien `world.json` donne `NEW_WORLD_TIME`.
19. `_test_block_lights` : `find_blocks_near` est juste, poser puis casser une lanterne ajoute puis retire une source, et le nombre de lumières reste ≤ `MAX_BLOCK_LIGHTS`.
20. `_test_map_image` étendu : un pixel de forêt est plus vert et plus sombre qu'un pixel de plaine, et la légende contient 5 entrées.

### Réseau (`tools/run_net_test.sh`)

`request_craft`, `request_set_hotbar` et `receive_time` entre deux processus. `PROTOCOL_VERSION` à jour.

### Captures

Une vue par biome (on cherche une colonne du biome autour du point d'apparition), une au crépuscule et une de nuit (`--time=0.95`) avec feu de camp et lanterne.

## 10. Mondes existants

- `WORLDGEN_VERSION` passe à 2. L'avertissement existant s'affiche, et le menu ajoute « le relief a changé autour de tes constructions ».
- Les modifications des joueurs (ids absolus) sont conservées. Il n'y a pas de générateur v1 : ce sont probablement des mondes de test.
- Le README conseille de recréer un monde.

## 11. Plan en 5 commits

Avant chaque commit : `tools/run_tests.sh`, plus `tools/run_net_test.sh` si un RPC change. Messages en français.

1. **« Jalon 6 : biomes et relief par biome »**
   - Banc d'essai v1 d'abord, avec sa valeur dans le message.
   - `world/biomes.gd`, bruits, `WorldShape.column`, `column_block(h, top, y)`, `subsoil_of`, `stone_top`.
   - Blocs 8 à 20 déclarés, ids figés. PLANKS posable.
   - Nouvelle disposition de l'atlas, mouchetures, côté écorce, matériau émissif.
   - Générateur : dessus et sous-sol par biome. `WORLDGEN_VERSION = 2`. Point d'apparition par biome. Empreinte avec le biome.
   - Carte : teinte de biome et légende. Biome dans le debug et annonce d'entrée.
   - Tests 1 à 3, 8 à 11 et 20. Captures par biome.
2. **« Jalon 6 : arbres et charbon générés par la seed »**
   - `world/features.gd` (`hash2`, `tree_span`, `ore_span`), sous-seeds dans `WorldShape`.
   - Caches locaux et tranches dans `_fill_column`, reproduction dans `block_at`, `FEATURE_MAX_Y`, point d'apparition hors des arbres.
   - Tests 4 à 7 et 15. Nouvelle mesure dans le message.
3. **« Jalon 6 : barre de 9 cases et sac »**
   - `core/hotbar.gd`, `BlockInteraction` et `hud` sur 9 cases, touches 6 à 9.
   - `request_set_hotbar`, sauvegarde dans le fichier joueur, `world_info["hotbar"]`.
   - `client/bag_panel.gd` (colonne inventaire, Tab), `screenshot.gd`.
   - `PROTOCOL_VERSION = 6`. Tests 12 et 16, plus le test réseau.
4. **« Jalon 6 : artisanat »**
   - `core/recipes.gd`, `ChunkEdits.find_blocks_near`, `request_craft` / `handle_craft` (établi ou totem).
   - Colonne Fabrication, « nouvelle recette possible ».
   - `PROTOCOL_VERSION = 7`. Tests 13 et 14, plus le test réseau.
5. **« Jalon 6 : cycle jour/nuit, lumières et réglages »**
   - `core/day_cycle.gd`, `world_time` côté serveur et sa sauvegarde, `receive_time`.
   - `client/sky_controller.gd`, nœud `Moon`, `client/block_lights.gd`, `--time` dans les captures.
   - `PROTOCOL_VERSION = 8`. Tests 17 à 19, plus le test réseau. Captures de crépuscule et de nuit.
   - Réglage des seuils d'après les tests de répartition et les captures.
   - README (biomes, recettes, Tab, touches 1 à 9, nuit) et `CLAUDE.md` :
     - jalon 6 terminé ;
     - nouvelles règles : un élément généré tient dans une cellule et est reproduit par `block_at` ; les recettes se désignent par leur clé ; les sources de lumière sont toujours posées par des joueurs.

## Hors périmètre

Notés pour plus tard :

- herbe fleurie et modèles croisés (fleurs, roseaux) ;
- cuivre et tourbe ;
- feuillage transparent ;
- repousse des arbres ;
- sommeil ;
- faim et fatigue ;
- coffre du totem ;
- radeau payé en planches ;
- propagation de la lumière dans les voxels ;
- créatures.