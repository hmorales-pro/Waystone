# Jalon 7 « Style mid-poly » : approche retenue, greffes et coûts

Le style visuel ne change **aucune règle de jeu** : on creuse et on construit
toujours bloc par bloc, les collisions et la visée restent des cubes exacts,
le serveur, la génération (`WS.WORLDGEN_VERSION`), le réseau
(`WS.PROTOCOL_VERSION`) et les sauvegardes sont inchangés. Deux joueurs de
styles ou de réglages différents jouent ensemble sans le savoir.

## Approche retenue : prototype C « détails et végétation », avec des greffes

Trois prototypes ont été comparés en captures (cadrage §8) :

| Prototype | Idée | Verdict |
|---|---|---|
| A « blocs biseautés » | chaque bloc devient un polyèdre chanfreiné (`VoxelBlockyModelMesh`) | la meilleure eau ; chanfreins coûteux (× 5 triangles), sillons et tunnels entre blocs, collisions qui suivent les chanfreins |
| B « relief facetté » | même maillage, sommets décalés par le shader, normales plates | idées d'ambiance et d'apparence par bloc ; la déformation des sommets faisait onduler les murs des joueurs |
| **C « détails et végétation »** | même maillage cubique, peint par des shaders ; détails à part (herbes, fleurs, roseaux, cailloux, boules de feuillage, troncs à pans) | **choisi** |

Le relief reste fait de cubes, mais il ne se lit plus comme tel : couleurs
unies variées dans l'espace du monde, bordure d'herbe ondulée, strates,
rides de sable, flaques de boue, biseau simulé, arêtes soulignées à l'écran,
végétation par-dessus.

### Ce qui vient de C (`client/midpoly/`)

- `terrain.gdshader` / `terrain.gdshaderinc` : peinture du terrain (une texel
  de paramètres par tuile de l'atlas : sorte, biseau, variations, minerai).
- `terrain_leaves.gdshader` : feuillage effacé près du joueur (fondu tramé),
  remplacé par des boules de feuillage.
- `surface_props.gd` + `prop_meshes.gd` + `props.gdshader` : éléments
  décoratifs en `MultiMeshInstance3D` par carré de 16 × 16 colonnes, calculés
  dans un thread. Chaque élément est une **fonction pure de la seed et des
  coordonnées entières** (`WorldFeatures.hash2`) et n'existe que sur le dessus
  d'origine d'une colonne, intact, avec de l'air au-dessus : casser le bloc
  dessous ou poser dessus le retire (le carré est recalculé tout de suite).
  Ni collision, ni visée.
- `edge_overlay.gdshader` : arêtes du relief soulignées à l'écran (tampons de
  profondeur et de normales), largeur en blocs.
- `midpoly_style.gd` : matériaux, réglages jour/nuit, environnement.

### Greffé du prototype A

- **Eau à facettes** (`water.gdshader`) : vagues anguleuses sur deux couches,
  écume nette au bord, couleur selon l'épaisseur d'eau, plus sombre et moins
  saturée la nuit. Surface fixe (le radeau et la nage n'en dépendent pas).
- **Ambiance chaude** : soleil haut plus chaud, ambiance de jour moins tirée du
  ciel (ombres moins bleues), ombres plus douces, tonemapping ACES, SSAO,
  lueur.
- **`tools/mesh_cost.gd`**, adapté (terrain et éléments par réglage).

### Greffé du prototype B

- **Apparence par bloc** : clé `look` de `Blocks.DEFS` (`LOOK_NATURAL`,
  `FOLIAGE`, `CRAFTED`, `GLASS`, `LIQUID`) ; le matériau, le biseau et la
  force des variations en dépendent.
- **Minerai dessiné par le shader** (pierres à facettes, au moins une par
  face) et **joints des planches et des briques** dans l'atlas du style
  (`BlockLibrary.build_atlas_image(true)`, tuiles de 32 px, mipmaps).
- **Halo** des blocs qui éclairent la nuit (`halo.gdshader`), **brume
  éclairée par le soleil et teintée par le ciel**.
- **Bascule `--style=blocs`** au lancement (ancien style cubique, pour comparer
  ou pour une machine très modeste).
- Non repris : la déformation des sommets (les murs des joueurs ondulaient).

## Réglages de qualité et bascule de style

`client/visual_settings.gd` lit les arguments de lancement (après `--`) :

```bash
godot --path . -- --qualite=basse      # basse | moyenne (défaut) | haute
godot --path . -- --style=blocs        # blocs | midpoly (défaut)
```

Une valeur inconnue est ignorée avec un avertissement. Les valeurs sont dans
`WS.QUALITY_PRESETS` ; les tests vérifient que chaque réglage est complet
(`WS.QUALITY_KEYS`), que `basse ≤ moyenne ≤ haute` en coût pour chaque valeur,
et la cohérence de chacun (feuilles effacées toujours remplacées, distances
croissantes).

| | basse | moyenne | haute |
|---|---|---|---|
| Carrés d'éléments autour du joueur (rayon) | 4 (9 × 9) | 5 (11 × 11) | 6 (13 × 13) |
| Éléments au sol gardés | 50 % | 75 % | 100 % |
| Dessinés jusqu'à (petits / moyens / arbres, blocs) | 24 / 40 / 72 | 32 / 52 / 96 | 40 / 64 / 112 |
| Feuilles remplacées par des boules jusqu'à | 56 blocs | 72 blocs | 88 blocs |
| Boules détaillées (80 faces) jusqu'à | 24 blocs | 36 blocs | 48 blocs |
| Ombres des éléments (carrés autour du joueur) | 1 (16 à 32 blocs) | 2 (32 à 48 blocs) | 6 (tous) |
| Passe des arêtes | aucune | 4 points (en croix) | 8 points (en étoile) |
| SSAO | aucune | basse | moyenne |
| Lueur, halo | non | oui | oui |
| Ombres du soleil : portée, carte, douceur | 64 blocs, 2 048 px, basse | 96 blocs, 4 096 px, basse | 120 blocs, 4 096 px, moyenne |

Entre la zone où les feuilles sont remplacées et la distance où les boules
disparaissent, cubes de feuilles et boules se mêlent (une boule est dessinée
selon la distance du centre de son carré, jusqu'à un demi-carré de plus, puis
en fondu) : ce mélange est gardé au-delà de 56 blocs même en basse, où la
brume l'adoucit (à 40 blocs, des cubes perçaient les couronnes).

Le réglage moyen est celui à essayer d'abord sur un Mac (Metal par MoltenVK) ;
le réglage bas si l'image saccade.

**Ombres des éléments au-delà de quelques carrés.** À moins de
`props_shadow_chunks` carrés du joueur, les éléments projettent leur ombre en
détail (`SurfaceProps.update_shadows`, par carré). Au-delà, les boules de
feuillage projettent celle de leur version simple (20 faces au lieu de 80),
les roseaux et les troncs à pans aucune (le bloc de bois a déjà la sienne).
Les boules fines (à moins de `leaf_lod_distance` du centre de la boîte de
leur carré) n'ont alors pas d'ombre : une « ombre seule » de la version
simple les remplace, qui partage le `MultiMesh` des boules simples, et
seulement dans l'anneau de carrés où ce cas peut arriver
(`SurfaceProps.shadow_proxy_needed` : l'anneau 2 en basse, 3 en moyenne,
aucun en haute, où les ombres détaillées couvrent toute la portée des boules
fines). La boule simple est à l'intérieur de la
boule fine : son ombre ne la tache pas. Essai écarté : laisser les blocs de
feuilles (cubes) projeter l'ombre au loin ; leurs coins dépassent des boules
et y faisaient des taches sombres.

**Moteurs de rendu Mobile et Compatibility.** La passe des arêtes et la SSAO
lisent le tampon des normales, qui n'existe qu'en Forward+ : en Mobile, elles
sont sautées avec un avertissement (`VisualSettings.edge_samples`,
`ssao_enabled`), le reste du style s'affiche (vérifié en capture). En
Compatibility (OpenGL), les shaders du style ne sont pas justes (éléments
noirs, eau blanche) : l'ancien style cubique est pris à la place, avec un
avertissement (`VisualSettings.midpoly_supported`). Jamais d'erreur. Le projet
reste en Forward+ (le défaut, y compris sur Mac par MoltenVK).

## L'image selon l'ordinateur (essai, tenue en jeu, compte rendu)

Ajouté après le jalon 10, sur un retour d'essai : « ça finit par ramer » en
moyenne, fluide en basse. Tout est dans `client/image/`, rien ne change dans les
règles du jeu, le réseau ou les sauvegardes.

- **L'essai** (`ImageTrial`, une vingtaine de secondes au plus, Échap pour
  passer) dessine un coin du jeu peint, toujours le même, à deux définitions, à la
  taille de l'écran. On en tire la part fixe et la part par point (`ImageChoice`),
  puis le réglage le plus beau qui tient 60 images par seconde en n'y passant que
  60 % du temps (`WS.IMAGE_BUDGET_SHARE` : la marge pour la chaleur et les lieux
  plus chers) : d'abord moins de définition, puis « moyenne » allégée, enfin
  « basse ». Il dit ce qu'il a trouvé pendant quatre secondes. Sur un ordinateur
  très lent, trois images par mesure suffisent et l'allégée n'est pas mesurée. Une
  mesure attend que la carte ait fini de préparer ses programmes (`is_warm`).
- **Gardé** dans le profil par carte graphique, écran et version de l'essai. Un
  essai peut être trop lent par accident (ordinateur occupé, déjà chaud), jamais
  trop rapide : s'il a allégé quelque chose, il se refait une fois, à un autre
  lancement, et le plus rapide des deux reste. Échap ne remplace jamais un bon
  essai. Avec un profil illisible (jamais réécrit), tout vaut jusqu'à la fermeture.
- **En jeu** (`ImageKeeper`, `ImagePacer`) : 60 images par seconde au plus ; quatre
  secondes de vrai ralentissement baissent la définition d'un cran ou plus,
  quarante-cinq secondes de calme la remontent, de plus en plus rarement si elle
  ne tient pas. Elle peut dépasser celle de l'essai si la carte graphique dit
  qu'elle y garde sa marge. Une carte qui ne dit pas son temps (Metal, sans doute),
  ou dont l'essai n'a pas cru le temps, ne la dépasse jamais : des images à l'heure
  ne disent pas si elle est à l'aise ou à bout, et cette marge est celle de la
  chaleur et des lieux plus chers. Un essai pris un mauvais jour se refait au
  lancement suivant, ou par « Refaire l'essai ». Un chargement ne compte pas ;
  si le processeur freine, on n'y touche pas.
- **Tout en bas et toujours en retard** : on ne compare jamais avec le début de la
  descente (le lieu a pu changer), on rend la définition trois secondes et l'on
  compare sur place. Baisser fait gagner 6 % ou plus (`WS.IMAGE_LEAST_GAIN`, la
  même règle que l'essai) : on reste en bas ; sinon la définition est rendue.
- **Quand la définition n'y peut plus rien** depuis trente secondes de retard : le
  prochain monde s'ouvre une qualité en dessous (`ImageSettings.ease`), et le jeu
  le dit. « Refaire l'essai » l'oublie. Jamais en pleine partie : tout le pays
  montré serait à rebâtir.
- **L'écran « Image »** (`ImagePanel`), au menu et dans la pause, dans le papier
  des autres écrans (`UiStyle`). Sa place ne bouge pas quand on change un choix.
  L'essai y dit son résultat en une phrase, sans chiffre (`ImageTrial.said`).
- **`tools/jouer.sh --mesure`** (`ImageReport`) : l'essai avant et après avoir joué
  dit si l'ordinateur chauffe (la même scène coûte plus) ou si le jeu s'alourdit
  (la partie coûte plus, pas la scène), processeur et carte graphique à part.
  L'écart entre les deux essais, sur le temps d'une image entière, est dit tel
  quel, en millisecondes, « le même temps » à 5 % ou à une milliseconde près
  seulement : trois dixièmes de milliseconde de plus n'accusent pas l'ordinateur.
  Chaque changement en jouant y est noté avec sa raison, et le compte rendu finit
  par quoi faire.

**Avec `--qualite=`**, l'essai ne se fait pas : la qualité est donnée. L'écran
« Image » le dit.

**Pas encore vérifié sur un Mac** : le temps que Metal donne pour la carte
graphique, l'agrandissement MetalFX, le coût du lissage des bords, la chaleur, et
si le ralentissement ressenti a disparu. Le premier `--mesure` rendu par le
créateur dira si l'ordre et la marge sont bons.

**Ce que le jeu gardait en marchant** (`tools/derive.gd`, sans écran) : le sol à
collision passait de 37 carrés à l'arrivée à 111 dès le deuxième tour, puis n'en
bougeait plus ; il reste entre 36 et 42. Le terrain voxel, que l'aventure peinte
cache, se bâtissait encore jusqu'à l'horizon (160 blocs) ; il s'arrête à 64. Gain
mesuré ici : environ un demi-millième de seconde par image, et un tiers de
processeur en moins pendant les trajets. C'est un gaspillage retiré, trop petit
pour expliquer à lui seul un jeu qui rame. Rien d'autre ne monte de tour en tour.
En allant à chaque fois dans un pays nouveau (`--court --neuf --tours=5`), seules
deux petites réserves se remplissent, chacune avec sa limite : les fenêtres de sol
montré (16, puis 137 au cinquième tour, vidées à 512) et la place des rochers
veinés (56 ; une par forme et par cap, 192 au plus). Au retour au départ, la mémoire gagne 2 Mo
sur 272 du deuxième au cinquième tour. Cette marche-là a montré un travail de
chaque image qui montait avec la partie : la ligne d'aide à l'écran écrivait une
phrase par pierre de chemin trouvée et endormie, pour n'en montrer qu'une (136 µs,
puis 320 avec cinq pierres ; un monde en a trente). Elle n'écrit plus que la sienne
(`Hud.stone_piste`, testé).

**Ce que « moyenne » ajoute à « basse »**, une famille de réglages à la fois
(`tools/cout_image.gd`, scène de l'essai, le soir ; une carte graphique simulée :
les comptes sont justes, les temps n'y disent rien d'un Mac) :

| « moyenne », avec de « basse »… | triangles vus | triangles d'ombre | appels vus | appels d'ombre | écart d'image |
|---|---|---|---|---|---|
| rien (la référence) | 258 000 | 38 000 | 316 | 149 | 1,7 à 1,9 (l'herbe et le feu bougent) |
| ses ombres d'avant (136 blocs) | 258 000 | 44 000 | 316 | 171 | 1,8 : aucun |
| la portée des ombres (64 blocs) | 258 000 | 26 000 | 316 | 82 | 1,9 : pentes lointaines éclaircies |
| l'herbe | 177 000 | 44 000 | 296 | 171 | 4,8 : visible |
| les fleurs | 241 000 | 44 000 | 309 | 171 | 1,6 |
| les arbres, la finesse, le décor | 256 000 à 258 000 | 43 000 à 44 000 | 314 à 316 | 171 | faible |
| la lueur (aucune) | 258 000 | 44 000 | 316 | 171 | 1,9 le soir ; manque la nuit |
| les shaders simples (`detail`) | 258 000 | 38 000 | 316 | 149 | 2,4 (6,2 sans les dunes molles) |
| « moyenne » allégée | 258 000 | 33 000 | 316 | 126 | 2,8 |
| tout (« basse ») | 154 000 | 24 000 | 284 | 82 | 7,2 |

(Les lignes à 44 000 triangles d'ombre ont été relevées avant l'allégement des
ombres. Écart moyen sur 255, image de 960 × 540.)

- La part fixe, c'est l'herbe d'abord (les trois quarts des triangles de plus),
  puis les fleurs et les ombres du soleil.
- La part par point : sol en herbe 9 lectures de texture au lieu de 6, sable 13 au
  lieu de 10, roche 24 au lieu de 19, ciel et nuages 9 à 10 au lieu de 6 à 7 ; la
  lueur ajoute ses passes de flou. La SSAO et les arêtes ne servent pas dans
  l'aventure peinte (coût nul).
- Le lissage des bords (MSAA 2×) est le même dans les trois réglages. Sur un écran
  Retina, c'est lui et la taille de l'image qui remplissent la mémoire partagée
  d'un Mac : seule la définition l'allège. D'où l'ordre choisi.
- Allégé dans « moyenne » (donc aussi dans ses captures), sans différence à l'œil : portée des ombres 136 → 112
  blocs, celles des arbres 104 → 88 ; agrandissement de la lueur (`glow_smooth`) :
  3 lectures de texture par point au lieu de 12, regardé de nuit devant un feu et
  une pierre rallumée. Dans « moyenne » allégée et « basse » : les
  dunes molles du sol, relevées aux coins des blocs et non à chaque point (elles
  manquaient en « basse », dont l'image change donc un peu).

## Règles de Voxel Tools apprises

- **Le mesher blocky ne retire que les « côtés »** : les triangles posés sur une
  face du cube, quand le voisin la cache. Toute autre géométrie d'un modèle
  (chanfrein, boule, touffe) est « intérieure » et n'est **jamais retirée**,
  même enterrée (prototype A : × 5 triangles, sillons et tunnels en losange
  entre blocs chanfreinés). D'où le choix de C : cubes pour le terrain,
  détails dans des `MultiMesh` à part, qu'on peut filtrer (sol intact, air
  au-dessus) et éclaircir.
- **Le maillage de collision est construit à partir du maillage rendu** :
  changer la géométrie des blocs change les collisions. C ne touche pas au
  maillage : collisions identiques au pixel près. La visée (`collision_aabbs`
  et le raycast de Voxel Tools) ne voit que les blocs, jamais les éléments.
- **Un décalage de sommets dans le shader ne change ni les collisions ni la
  visée**, mais il se voit sur les blocs posés (prototype B : murs qui
  ondulent) : à éviter, ou à réserver au relief naturel.
- **Une seule passe de matériau par modèle** (`material_override` par
  surface) : un bloc qui doit changer de rendu (feuillage effacé, blocs qui
  éclairent, eau) a son propre matériau ; les paramètres par tuile passent par
  une petite texture (une texel par tuile), pas par des matériaux en plus.
- **Le mesher fournit l'occlusion ambiante dans `COLOR`** : gardée à 85 %
  (`WS.STYLE_AO_STRENGTH`), elle marque les creux sans SSAO.
- **`WorldGenerator._generate_block` tourne dans des threads** ; le calcul des
  éléments aussi (`WorkerThreadPool`) : il ne lit que la seed et les
  modifications (`ChunkEdits`, sûr entre threads), jamais les nœuds.
- **Structures mobiles** : le motif peint dans l'espace du monde glisserait
  sur un radeau qui avance ; ses matériaux sont des copies en espace du
  modèle, partagées par tous les radeaux.

## Coûts mesurés

`tools/mesh_cost.gd` (seed 123456789, un cœur Linux, sans GPU) :

```bash
godot --headless --path . -s tools/mesh_cost.gd -- --seed=123456789
```

**Terrain** (704 chunks : 64 colonnes de 11 chunks réparties sur le monde) :

| | blocs | mid-poly |
|---|---|---|
| Triangles par colonne de chunks (moyenne) | 1 141 | 1 141 |
| Triangles par chunk non vide (moyenne / max) | 641 / 2 266 | 641 / 2 266 |
| Mesher, par chunk | 0,06 ms | 0,06 ms |

(Prototype A, pour comparer : 5 816 triangles par colonne, × 5,1.)

**Éléments décoratifs** (moyenne sur 12 points de vue sur la terre ferme,
tous les carrés calculés autour du joueur ; triangles dessinés selon les
distances de dessin, sur un tour complet : la caméra n'en voit qu'une
partie ; dans la passe d'ombre, seulement ceux à portée des ombres du
soleil, `sun_shadow_distance`) :

| | basse | moyenne | haute |
|---|---|---|---|
| Carrés calculés | 81 | 121 | 169 |
| Éléments | 10 979 | 19 802 | 33 466 |
| Triangles dessinés | 197 000 | 384 000 | 598 000 |
| Triangles dans la passe d'ombre | 87 000 | 216 000 | 360 000 |
| Calcul d'un carré (thread, un cœur) | 2,6 ms | 3,5 ms | 3,8 ms |

Lecture :

- Le terrain coûte la même chose dans les deux styles (mêmes cubes) ;
  le surcoût mid-poly est dans les shaders (par pixel) et les éléments.
- Avec une vue de 160 blocs (≈ 314 colonnes de chunks), le terrain fait
  environ 0,36 million de triangles ; les éléments en ajoutent
  0,2 (basse), 0,38 (moyenne) ou 0,6 million (haute) dans un
  tour complet (la caméra n'en voit qu'une partie), plus les ombres.
- Les passes plein écran coûtent par pixel, quel que soit le relief : la
  passe des arêtes lit 2 textures par point (8 lectures par pixel en moyen,
  16 en haut) ; la SSAO est en demi-résolution. Sur un écran Retina, c'est
  le poste à couper en premier (réglage bas).

## Limites connues

- **Relief lointain encore en marches** : au loin, sans éléments ni arêtes,
  les collines restent des escaliers de cubes peints. Les adoucir demande un
  mesher qui connaît les voisins (pentes, coins arrondis), à faire plus tard,
  sans toucher aux collisions.
- **Collisions inchangées** : on marche sur des cubes même là où l'herbe et
  les boules de feuillage suggèrent des formes douces (voulu : les règles
  restent celles des blocs).
- Les éléments n'existent que sur le relief d'origine intact : une
  construction en terre ou en herbe posée par un joueur reste nue (les
  feuilles posées ont quand même leur boule).
- Là où les feuilles cessent d'être remplacées par des boules, les cubes
  reviennent en fondu tramé (`WS.LEAF_HIDE_FADE`) : un pointillé visible sur
  un arbre à 56 blocs en réglage bas (à 88 en haut, dans la brume).
- Réglage bas : carte des ombres plus petite, un léger grain d'ombre sur les
  grandes boules de feuillage.
- Les boules de feuillage passent d'un niveau de détail à l'autre d'un coup
  (un fondu les rendrait transparentes : les arêtes derrière apparaîtraient).
- La carte et l'ancien style gardent leurs couleurs unies ; les icônes de la
  barre et du sac suivent le style.
- Les réglages de qualité se choisissent au lancement (pas encore de menu).
- Moteur Compatibility (OpenGL) : seulement l'ancien style, et encore
  imparfait (sable surexposé, fines coutures entre blocs, vu sur llvmpipe) ;
  ce n'est pas une cible, le jeu tourne en Forward+.

## Pour plus tard

- Mesher voisin-conscient pour le relief lointain (pentes, arêtes arrondies).
- Choix du style et de la qualité dans le menu (enregistré dans le profil),
  et distance de vue (`WS.VIEW_DISTANCE`) par réglage, après vérification du
  côté serveur.
- Mesures sur un vrai Mac (images par seconde par réglage), pour ajuster les
  valeurs de `WS.QUALITY_PRESETS`.
- Éléments sur les blocs naturels posés par les joueurs (herbe replantée).
