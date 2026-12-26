# Jalon 15 « Modes de jeu et dangers » : plan de construction

Document de conception, à construire **après le jalon 10** (bêtes, objets hors
blocs, corps, outils), que ce plan considère comme bâti tel que
`docs/plan_jalon10.md` le décrit. Quelques fichiers purs peuvent être écrits
avant (§14). Lecture faite sur la copie figée du dépôt, jalon 10 aux étapes 1
et 2 : les numéros de ligne cités sont ceux de cette copie et auront bougé.
« Socle commun » : la courte étape faite juste après le jalon 10, décrite avec
tout ce que plusieurs jalons partagent dans `ordonnancement.md` (§3 et §4).

Demande de l'utilisateur, mot pour mot : « On envisagera en jalon 15, l'ajout
de mode de jeu (comme minecraft avec aucun risque de mourir, avec quelques
risques, et hardcore), avec les animaux qui peuvent mourir (option activable),
avec des ennemi qui peuvent apparaître pour voler, ou tuer. Etc »

Traduction retenue :

| Demande | Réponse du plan |
|---|---|
| « aucun risque de mourir » | *Balade* et *Voyage*, **inchangés** |
| « quelques risques » | nouveau préréglage ***Aventure*** |
| « hardcore » | nouveau préréglage ***Sans retour*** (nom à confirmer, question 1) |
| « animaux qui peuvent mourir (option activable) » | option **Chasse**, décochée partout, permise dans les quatre préréglages |
| « ennemis pour voler, ou tuer » | option **Rencontres** à quatre niveaux : aucune, voleurs, voleurs et dangers, rudes |

Règles qui priment sur tout le reste :
1. *Balade* reste le défaut ; un monde existant garde son préréglage.
2. Un monde ne devient jamais plus dur sans un choix explicite de l'hôte.
3. Danger **sans gore** : ni sang, ni rouge, ni cadavre, ni cri de douleur.
4. Rien n'est copié du jeu cité, qui décrit un **genre** (trois niveaux de
   risque) : ni noms, ni créatures, ni objets, ni écrans.

---

## 1. But, et ce que vit le joueur

### 1.1 Seul, en *Aventure*

Première soirée : tout est calme (la première nuit d'un Passeur l'est
toujours). Le lendemain, il marche vers un losange de sa carte, une pierre qui
dort. La nuit tombe. Entre les arbres, un petit tas de racines et de cailloux
se redresse et trottine derrière lui : un **Grappillon**. S'il ne s'en occupe
pas, la bestiole fouille son sac, attrape six bûches et file, les bûches sur le
dos. Il court, la frappe : elle se défait en cailloux, les bûches reviennent
dans le sac. S'il la perd de vue, une marque apparaît sur sa carte : la cache
du Grappillon, au pied de la pierre endormie. Il ira les reprendre demain.

Plus loin, une forme haute sur trois pattes, une cloche de pierre creuse : un
**Éteignoir**. Il est lent. On le sème en marchant, on l'évite en posant une
lanterne, on entre sous un toit, ou on se bat : il se penche une seconde
entière avant de frapper, un pas de côté suffit. S'il touche, les forces
baissent. À zéro, le Passeur s'évanouit et se réveille chez lui ; son
**balluchon** (le sac, sans les outils) est resté là-bas, marqué sur la carte,
sans limite de temps.

Le lendemain, il rallume la pierre : à 64 blocs autour, plus rien ne rôde.
**Rallumer les pierres est ce qui rend l'île sûre.** Le jeu de base (jalon 9)
devient la réponse au danger ; le combat n'est qu'un moyen parmi d'autres.

### 1.2 À plusieurs, en *Aventure*

Quand un Passeur tombe à zéro et qu'un ami est proche, il reste **à terre**
vingt secondes. L'ami s'approche, appuie sur E et reste trois secondes à côté :
il se relève. Sans aide, il s'évanouit comme seul. Le Grappillon rend ce qu'il porte à son
**propriétaire**, quel que soit celui qui l'attrape.

### 1.3 En *Sans retour*

L'écran de création dit tout, sans euphémisme : « Si tes forces tombent à zéro,
ton Passeur est perdu pour de bon. » Chaque jour, un **second souffle** rattrape
une seule fois une chute à zéro. Au-delà, fondu clair, une carte : « Le voyage
de Léa s'arrête ici. Vingt-trois jours, quatre pierres rallumées. » Puis un
bouton : « Un nouveau Passeur arrive par la mer ». Il repart du point
d'arrivée, carnet et outils perdus ; le dernier balluchon attend là où l'autre
est tombé ; les bases, les pierres rallumées, le monde entier restent. Le
carnet garde la page « Ceux d'avant ».

À plusieurs, les autres continuent. Le monde n'est **jamais** effacé ni verrouillé.

### 1.4 Avec l'option Chasse

Le troisième coup abat la bête au lieu de la chasser. Elle se couche et
s'efface. Le chasseur reçoit du gibier et une peau. Le troupeau se méfie de
tout le monde plusieurs jours et n'offre plus de présent au chasseur. La place
reste vide environ six jours, puis une jeune bête revient. On n'a **jamais
besoin** de chasser : le gibier ne nourrit pas mieux que la cuisine du jalon 10,
et la seule recette qui demande une peau accepte aussi une toison.

### 1.5 Ce qui ne change pas

*Balade* et *Voyage* : même comportement, aucun ennemi, aucune perte, mêmes textes.

---

## 2. Ce que j'ai vérifié dans le code

### 2.1 Règles du monde

| Constat | Où | Conséquence |
|---|---|---|
| Le préréglage est stocké, **pas les valeurs** | `core/world_rules.gd` l. 7-11, `to_dict` | toute clé nouvelle doit avoir la valeur **douce** dans *Balade* **et** *Voyage*, sinon les mondes existants durcissent en silence |
| Un préréglage inconnu s'applique comme *Balade* | `value` l. 75, `_preset_value` | un monde *Sans retour* ouvert par un jeu plus ancien est plus doux, jamais plus dur : sûr par construction |
| Un réglage booléen mal typé reprend la valeur du préréglage | `_bool_setting` l. 117 | pour les clés à **niveaux** (texte) : valeur inconnue = niveau le plus doux |
| `to_network` parcourt les clés de *Balade* | l. 168 | toute clé nouvelle doit exister dans *Balade*, sinon elle n'est pas envoyée |
| `body_enabled()` est faux dès que le vol libre est permis | l. 105 | sans corps, « dangers » n'a pas de sens : repli sur « voleurs » |
| Le préréglage passé à `load_or_create` est ignoré pour un monde existant | `server/world_save.gd` l. 158, `_test_world_rules_save` | les options d'un monde existant passent par un autre chemin |
| Un choix unique de l'hôte écrit dans `overrides` existe déjà | `body_choice_due` l. 114, `settle_body_choice` l. 130 | modèle à suivre pour « Options du monde » |
| Un monde garde son préréglage quand le jeu change | `to_dict`, `_preset_value` | un monde *Aventure* créé **pendant** la construction (ou avec 15 A) recevrait les Éteignoirs sans que l'hôte l'ait choisi : le niveau vraiment offert à la création doit être écrit dans `overrides` (§4.3) |
| Le menu ne connaît que deux cartes en dur | `scenes/main.gd` l. 56-75, 137-172 ; `main.tscn` `%BaladeCard`, `%VoyageCard` | à généraliser |
| `receive_hello` porte un dictionnaire extensible | `server/game_server.gd` l. 177-180, `scenes/game.gd` l. 135 | annoncer les règles **avant** `request_join` sans changer de signature |
| Délai d'entrée : 15 s chez le client, bientôt 20 s chez le serveur | `scenes/game.gd` l. 131 ; plan du jalon 13 §4.11 | pas d'écran d'accord **pendant** la connexion : on la ferme, on demande, on se reconnecte |

### 2.2 Corps, chutes, retour chez soi

| Constat | Où | Conséquence |
|---|---|---|
| `Body._hurt` est privé ; à 0, `_faint` est appelé d'un seul endroit | `core/body.gd` l. 224 ; `game_server.gd` `sample_body` l. 1050 | il faut une porte unique après toute perte, `_after_loss(p, crans, cause)` |
| `Body.on_sample` retire **déjà** les crans d'une chute et rend leur nombre | `core/body.gd` l. 187-224 | la porte unique ne doit pas les retirer une seconde fois : elle ne traite que la **suite** (§4.4) |
| Un corps lu ou écrit à 0 repart à 6 | `_health_of` l. 87, `to_save` l. 98 | 0 n'est jamais sauvegardé : la perte d'un Passeur, et l'état « à terre », s'écrivent **ailleurs** (`life`) ; sinon une sauvegarde automatique suivie d'un arrêt relève le joueur gratuitement |
| `_faint` et le retour par H partagent `_send_home` | l. 1030, 1149 | le balluchon se dépose avant `_send_home` |
| Le texte du réveil dit « Rien ne manque dans ton sac. » | `scenes/game.gd` l. 36-37 | faux en *Aventure* : texte à choisir selon la règle |
| `request_go_home` marche partout, tout le temps ; il passe par `start_tracking`, qui **oublie la chute en cours** | l. 1015, 1030 ; `Body.reset_fall` l. 122 | H serait une fuite gratuite du danger, et H en pleine chute annulerait toute chute mortelle : à encadrer (§4.4) |
| Le totem ne coûte rien (`Blocks.UNLIMITED`) et `creation_refusal` ne regarde que la place | `server/base_manager.gd` l. 104-121 | fonder une base en pleine poursuite donnerait un abri immédiat de 33 × 33 blocs : à encadrer (§4.4) |
| Un délai de grâce suit chaque repositionnement | `Body.start_wait` l. 134, `accepts` l. 149 | à réutiliser pour l'immunité à l'arrivée |

### 2.3 Position et triche

| Constat | Où | Conséquence |
|---|---|---|
| Budget horizontal 11 blocs/s sans vol libre, mais **vertical jamais limité** hors du budget total 60 | `server/server_player.gd` l. 224-248 | un client modifié peut planer hors d'atteinte |
| La position bridée n'est **jamais renvoyée** au client | idem, aucun message | il faut un rappel explicite (`receive_teleport`) quand on corrige |
| Le serveur ne regarde pas si la position est dans un bloc plein | idem | un client modifié peut traverser un mur pour échapper à un coup |
| Le client peut taire une chute | `docs/plan_jalon10.md` §2.7 | accepté tant que rien ne tue ; à revoir en *Sans retour* |
| Les positions jointes aux actions ne sont pas ordonnées avec les rapports | `handle_report_position`, commentaire | toute mesure de mouvement se fait sur `report_position` seulement |
| Sous le monde, le client se remonte seul à la surface | `client/player.gd` `_keep_inside_world` | la garde du mouvement doit reconnaître ce saut vers le haut. Le serveur ne voit presque jamais une hauteur sous −16 (le client remonte dans la même image) : il faut se fier à « sous le bas du monde, y < 0 », pas à `FALL_RESCUE_Y` |
| Après un repositionnement par le client, la position du serveur **rattrape** à 60 blocs/s au plus, en ligne droite, à travers le sol | `accept_reported_position` l. 224 | elle peut rester plus d'une seconde « dans un mur » sans faute du joueur : pas de contrôle pendant un rattrapage |
| Sans terrain chargé, le client est figé et **n'envoie aucun rapport** | `client/player.gd` (`waiting_for_terrain`) | une immunité comptée depuis l'arrivée peut finir avant que le joueur voie quelque chose : elle part de son premier rapport |
| Frapper et approcher : portée vérifiée **sans ligne de vue** | plan du jalon 10 §5.6 | accepté quand frapper ne rapporte rien ; plus avec la chasse et les ennemis |
| `World.get_block` répond partout, chargé ou non | `world/world.gd` l. 76 | une ligne de vue serveur courte est possible sans voxel chargé |

### 2.4 Monde et sauvegardes

| Constat | Où | Conséquence |
|---|---|---|
| La nuit dure 562 s sur 1 200 (sous `DAWN_DAYLIGHT`), dont 463 s de nuit pleine | calcul sur `core/day_cycle.gd` (`TWILIGHT` 0,25, `DAY_BIAS` −0,1) | plus de la moitié du temps reste sans ennemi |
| « La nuit est courte, claire et sans menace. Une seule règle en dépend : on y dort » | `core/day_cycle.gd` l. 8, `CLAUDE.md` (Lumières) | règle à réécrire, vraie seulement sans rencontres |
| Le carnet dit « Rien à craindre. » et « la nuit est douce, ici » | `content/waystone/carnet.json` l. 226-227 | variante de texte selon les règles |
| Les lumières posées ont leur propre index | `world/chunk_edits.gd` `find_lights_near` l. 275 | « une lumière posée tient à distance » coûte peu |
| Une trentaine de pierres sur 2 048 × 2 048 | `WS.WAYSTONE_TARGET` l. 772 | calcul (tirage au hasard, 40 mondes) : à moins de 96 blocs d'une pierre endormie, **20 %** du monde au début, 13 % avec 20 pierres endormies, 7 % avec 10. C'est la part du **carré entier**, mer comprise ; les pierres étant à terre, la part de **terre ferme** est plus forte, à mesurer sur 50 seeds par `tools/danger_check.gd` (étape 6) |
| Le numéro du jour change **à minuit**, au milieu de la nuit | `DayCycle.day_number` l. 97, `phase` l. 20 | « une fois par nuit » compté par jour donnerait deux fois par nuit : il faut un numéro de nuit (§4.9) |
| `bases.json` illisible : aucune zone de base n'est connue de la partie | `server/game_server.gd` (`_bases_unreadable`), `save_all` l. 1357 | les Mal-dormants entreraient dans les bases : aucune rencontre dans ce cas |
| Le fichier d'un joueur connecté a jusqu'à 30 s de retard | `WS.AUTOSAVE_INTERVAL` l. 1142 | une archive se fait depuis la mémoire (`to_dict`), jamais en copiant le fichier |
| Un fichier de joueur sans `position` place à (0, 0, 0) ; avec `position` mais sans `journal`, il passe pour un joueur d'avant le carnet | `server/server_player.gd` l. 270-300 | la relève écrit un fichier **complet**, pas une version réduite (§4.6) |
| `WaystoneKeeper.state` est `null` si le fichier est illisible | `server/waystone_keeper.gd` l. 89, 592 | sans pierres actives : aucune rencontre |
| `player_keys()` prend tout `*.json` du dossier des joueurs sauf `.migre.json` | `server/world_save.gd` l. 504-511 | une archive `<clé>.tombe.json` deviendrait un **joueur fantôme** dans une version plus ancienne : l'archive va dans un **sous-dossier** |
| Une base appartient à une clé de pseudo | `server/base_manager.gd` l. 21, 95 ; radeau : `vehicle_manager.gd` l. 14, 47 | un nouveau Passeur du même pseudo garde bases et radeau sans code |
| L'inventaire est écrit avec le joueur, dans un seul fichier | `store_player` l. 523 | un dépôt rangé **dans ce même fichier** ne peut ni se perdre ni se doubler |

### 2.5 Moteur des bêtes (jalon 10)

| Constat | Où (plan du jalon 10) | Conséquence |
|---|---|---|
| Points sur une grille de colonnes, sans physique ni recherche de chemin | §2.2 | réutilisable tel quel pour des ennemis |
| Une seule hauteur de marche par colonne : le plus haut bloc plein, cherché à `ANIMAL_GROUND_PROBE` du relief | `walk_y`, §2.2 | un ennemi ne descend pas dans une grotte et n'entre pas sous un toit bas ; sous un toit **plus haut que la sonde**, il pourrait : `DangerGround` ferme toute colonne couverte |
| Zones de base et de pierre interdites, mises en cache | §2.2, §4.6 | protection des bases et des pierres déjà acquise |
| Instantané : 4 bits d'activité, 12 utilisées (codes 0 à 11) ; un drapeau libre | §2.4, §3.4 | les 4 codes libres (**12 à 15**, 15 est le plus grand sur 4 bits) suffisent aux ennemis, sans changer le format. Le plan du jalon 11 prend ce même drapeau pour « compagnon » : son sens dépend de la **famille** de l'espèce (§4.11) |
| Plafond 160 bêtes, banc moyenne ≤ 1 ms, 95e centile ≤ 3 ms | §2.3 | les ennemis entrent **dans** ce budget |
| `request_hit_animal(id, génération, position)` | §5.3 | aucun nouveau message pour frapper un ennemi |
| Rien n'est sauvegardé des troupeaux | §2.5 | les bêtes abattues sont les premiers écarts à la seed à écrire |

### 2.6 Tests figés à mettre à jour

| Ce qu'il fige | Où (copie figée) | Étape |
|---|---|---|
| `to_network()` à l'identique, `summary()` | `tests/run_tests.gd` l. 5908-5935, 8271-8274, 12365 (résumés de *Balade* et *Voyage* : **inchangés**) | 1 |
| Deux cartes, choix désactivé si le monde existe, texte d'état | `_test_menu_rules` l. 8756 | 1 |
| Clés de `ServerPlayer`, de `world.json` | tests des champs inconnus l. 6810 | 2, 11 |
| Nombre de catégories du carnet, de pistes | l. 7384, 7279 | 12 |

---

## 3. Trois approches comparées

### A. Des modes monolithiques

Quatre modes, chacun fixe tout ; aucune option.
- Pour : menu très simple, équilibrage de quatre cas seulement.
- Contre : l'utilisateur demande une « option activable » pour les bêtes ;
  impossible d'avoir des voleurs sans dangers, ni la chasse dans un monde
  tranquille ; les mondes existants n'auraient rien.

### B. Préréglages et options séparées, sur le moteur des bêtes ★

Quatre préréglages, deux options réglables à la création et depuis le menu.
Les ennemis sont des points sur la grille du jalon 10, avec leurs données et
leur cerveau à eux ; un même instantané réseau.
- Pour : répond à la demande ; aucune physique nouvelle ; marche loin de l'hôte
  et sur le futur serveur dédié ; bases, pierres, toits et grottes protégés par
  construction ; débit déjà borné.
- Contre : ennemis simples (pas de saut de mur, pas de grotte) ; dépend d'un
  jalon 10 terminé ; une dizaine de messages réseau de plus.

### C. Ennemis en nœuds physiques

Un `CharacterBody3D` par ennemi, navigation, collisions.
- Pour : mouvements plus riches, ennemis dans les grottes.
- Contre : un seul `VoxelViewer` existe (celui de l'hôte) ; loin de lui, ni
  collision ni terrain chargé : les ennemis des autres joueurs tomberaient dans
  le vide ; coût bien plus haut ; tout est à refaire au jalon 13.

**Choix : B.** Il garde A comme façade : quatre cartes, options repliées.

### Autres choix de fond

| Question | Écarté | Retenu ★ | Pourquoi |
|---|---|---|---|
| Où vit un objet perdu ou volé ? | objets au sol, coffre dans le monde | **dépôt** dans le fichier du joueur (§4.5) | atomique avec l'inventaire, aucun bloc, aucun objet qui disparaît |
| Où naissent les ennemis ? | partout la nuit | autour des **pierres endormies** | sens dans l'histoire, carte lisible, île qu'on apaise |
| Mort définitive | monde effacé, ou spectateur à vie | **la relève** : un nouveau Passeur | à plusieurs, personne n'est exclu ; rien n'est détruit |
| Défense | épées, arcs, armures | outils du jalon 10 et un **bourdon** qui repousse | pas de course à l'armement ; ton du jeu |
| Bêtes abattues | marquer dans la seed, supprimer le troupeau | **écarts à la seed** dans `herds.json` | le troupeau revient ; le fichier reste petit |

---

## 4. Architecture, règles, données, réseau

### 4.1 Vocabulaire et clés

| Notion | À l'écran | Clé |
|---|---|---|
| préréglage à quelques risques | Aventure | `waystone:aventure` |
| préréglage le plus dur | Sans retour | `waystone:no_return` |
| option bêtes mortelles | Chasse | `waystone:hunting` (réservée au jalon 10) |
| option ennemis | Rencontres | `waystone:hostiles` |
| coût d'une chute à zéro | À zéro | `waystone:fall_cost` |
| famille des ennemis | les **Mal-dormants** | — |
| le voleur | Grappillon | `waystone:pilferer` |
| le dangereux | Éteignoir | `waystone:snuffer` |
| sac laissé sur place | balluchon | dépôt `waystone:bundle` |
| objets volés à reprendre | cache du Grappillon | dépôt `waystone:cache` |
| perte définitive | « Le voyage de … s'arrête ici » | `life.fallen` |
| nouveau personnage | la relève | — |
| carnet | Rencontres (section de l'onglet Bêtes) | catégorie `rencontres` |

Mots **interdits à l'écran** (testés en mots entiers, dans les textes de ce
jalon ; la carte *Voyage* existante garde « sans jamais tuer ») : tuer, mort,
mourir, sang, cadavre, viande, butin, arme, monstre. On écrit : abattre (une
bête), se défaire (un Mal-dormant), s'évanouir, être perdu.

**Pourquoi « Mal-dormants ».** Le carnet le dit en une phrase : « Là où une
pierre dort mal, ses cailloux se relèvent. » Ils ne sont pas vivants, ne souffrent pas, ne laissent pas de
corps : défaits, ils redeviennent cailloux et mousse.

Le nom n'est écrit que dans les données (`dangers.json`, `carnet.json`) et dans
une constante : il reste facile à changer (question 13).

### 4.2 Règles du monde

| Clé | *Balade* | *Voyage* | *Aventure* | *Sans retour* | Accesseur |
|---|---|---|---|---|---|
| `free_flight` | vrai | faux | faux | faux | `free_flight()` |
| `body` | faux | vrai | vrai | vrai | `body_enabled()` |
| `appetite` | faux | vrai | vrai | vrai | `appetite_enabled()` |
| `offering_range` | [4, 6] | [5, 8] | [5, 8] | [5, 8] | `offering_range()` |
| `waystones`, `animals` | vrai | vrai | vrai | vrai | inchangés |
| `hunting` | faux | faux | **faux** | **faux** | `hunting_enabled()` |
| `hostiles` | `waystone:none` | `waystone:none` | `waystone:dangers` | `waystone:harsh` | `hostiles_level()` |
| `fall_cost` | `waystone:nothing` | `waystone:nothing` | `waystone:bundle` | `waystone:end` | `fall_cost()` |

Niveaux **ordonnés du plus doux au plus dur** :
`WS.HOSTILES_LEVELS := ["waystone:none", "waystone:thieves", "waystone:dangers",
"waystone:harsh"]`, `WS.FALL_COSTS := ["waystone:nothing", "waystone:bundle",
"waystone:end"]`.

Règles des accesseurs :
- valeur inconnue ou mal typée : **le niveau le plus doux** (jamais celui du
  préréglage : un niveau d'une version future ne durcit pas un monde) ;
- `hostiles_level()` : « dangers » et « rudes » exigent `body_enabled()`, sinon
  « voleurs » ; exige `waystones_enabled()`, sinon « aucune » ;
- `fall_cost()` : exige `body_enabled()`, sinon « rien » ;
- `hunting_enabled()` : exige `animals_enabled()` ; ne demande **pas** de corps
  (la chasse est permise en *Balade* si l'hôte la coche) ;
- `appetite`, `body` et `free_flight` gardent leurs accesseurs actuels ;
- `is_harsher(key, a, b) -> bool`, pur : compare deux valeurs d'une même clé.
  C'est la seule fonction qui sait ce que « plus dur » veut dire.

L'appétit ne blesse dans **aucun** préréglage. Personne ne perd son Passeur
faute d'avoir mangé.

Résumé affiché (`summary()`), d'après les valeurs résolues :
- *Aventure* : « sans vol libre · forces et appétit · rencontres · balluchon » ;
- *Sans retour* : « … · rencontres rudes · Passeur perdu à zéro » ;
- *Voyage* : **inchangé** ; avec chasse : « … · chasse ».

### 4.3 Choisir, changer, prévenir

**À la création.** Quatre cartes, deux par ligne, construites depuis une liste
`WS.RULES_ORDER` (et non plus deux nœuds en dur). Sous les cartes, une ligne
« Options » repliée : case **Chasse**, liste **Rencontres** (niveaux non
permis grisés, avec la raison). Changer de carte remet les options du
préréglage. Seules les valeurs **différentes du préréglage** vont dans
`overrides`, avec une exception :

**Tant que tout n'est pas construit**, `WS.HOSTILES_READY` dit le niveau le plus
dur qui marche. Un monde créé avant la fin du jalon écrit dans `overrides` le
niveau **réellement offert** (`waystone:none` ou `waystone:thieves`), et sa carte
n'annonce que cela. Sans cette ligne, un monde *Aventure* créé avec 15 A
recevrait l'Éteignoir le jour de la mise à jour, sans choix de l'hôte. Quand le
niveau suivant arrive, « Options du monde » le propose, avec confirmation.

Textes des cartes :
- *Aventure* : « Des rencontres la nuit, près des pierres endormies. À zéro, tu
  te réveilles chez toi ; ton balluchon reste où tu es tombé, tu peux aller le
  reprendre. »
- *Sans retour* : « Comme Aventure, en plus rude. Si tes forces tombent à zéro,
  ton Passeur est perdu pour de bon. Le monde, lui, reste. »

**Pour un monde existant.** Le préréglage ne change pas ; un bouton « Options du
monde… » ouvre le même panneau :
- **adoucir** est toujours permis, sans question, sauf *Sans retour* →
  « balluchon », qui demande une confirmation : c'est le seul changement **sans
  retour possible**, puisque `end` ne se choisit qu'à la création ;
- **durcir** demande une confirmation qui dit ce qui change et que ce sera vrai
  pour tous ceux qui y jouent ;
- « Passeur perdu à zéro » (`waystone:end`) ne se choisit **qu'à la création** :
  jamais proposé pour un monde existant, refusé par `WorldRules.option_refusal` ;
- le corps, l'appétit et le vol libre ne sont pas réglables ici (hors sujet).

Conséquence : dans un monde *Balade* existant, on peut cocher la chasse et les
voleurs, pas les dangers (pas de corps). Dans un *Voyage* existant : tout sauf
la perte définitive. Exception : un *Voyage* dont l'hôte a coupé le corps
(`overrides`, `waystone:body` faux) n'a droit qu'aux voleurs, comme *Balade*.

Deux chemins (`docs/ordonnancement.md` §3.4). Monde fermé : la fiche du monde →
`WorldShelf.set_options(name, options)`, que crée le jalon 11 (b2.1). À la création,
ajouté ici : menu → `Session.start_solo/start_host(…, options)` →
`GameServer.start(…, options)` → `world.json`. Les deux jugent et écrivent par
`WorldRules.option_refusal` (refus en clair) et `with_options`. Un client ne peut
pas envoyer d'option. La table (`WorldRules.OPTIONS`) et la page
(`client/menu/world_options.gd`) sont celles du « voyage entre pierres » du jalon
11 (b2) et de `serveur.json` → `options` du jalon 13 : le premier construit les
crée, les autres ajoutent des lignes.

**Les invités.** `receive_hello` gagne `"rules"` (`to_network()`), envoyé
**avant** toute entrée :
- pas de perte définitive : rien de plus qu'aujourd'hui (la notification
  « Règles du monde : … » à l'arrivée) ;
- `waystone:end` : accord demandé une fois par monde et par profil (profil
  local, par `world_uid`). Sans accord connu, le client **ferme la connexion**
  et le menu affiche : « Ce monde est en Sans retour. … » [Entrer] [Revenir].
  « Entrer » note l'accord et se reconnecte. Aucune connexion ne reste ouverte
  pendant qu'on lit (délais d'entrée du client et du jalon 13). Fonction commune
  aux jalons 13, 14 et 15 : `Session.ask_then_rejoin`, créée par le premier
  construit. Une seule fermeture, trois questions possibles dans cet ordre :
  monde connu ailleurs (13), *Sans retour* (ici), packs à télécharger (14) ;
- `request_join` gagne `"accepts_end": true`. Sans lui, le serveur refuse avec
  un message : la règle n'est pas laissée au client. Contrôle placé après l'accès
  (liste, code) et **avant** l'identité (ordre complet : plan du 13, §4.9) ;
- **l'hôte et le solo** passent par le même `request_join` (peer 1) : ils ont
  accepté en choisissant la carte, leur client envoie donc le champ lui-même.
  Pareil pour `tests/net_peer.gd` et l'outil de captures.

**Mondes d'une version plus récente.** Règle pour l'avenir : durcir
*Aventure* ou *Sans retour* demande une **clé nouvelle**, et les mondes déjà
créés reçoivent la valeur douce dans `overrides` au premier lancement
(mécanisme de `body_offered`). Écrit dans `CLAUDE.md`.

### 4.4 Tomber à zéro : une seule porte

`GameServer._after_loss(p, crans, cause)` remplace l'appel direct à `_faint`. Elle
reçoit des crans **déjà retirés** et décide de la suite ; elle ne retire rien :
- une **chute** : `Body.on_sample` retire et rend le nombre (comme aujourd'hui),
  puis `_after_loss` ;
- un **coup** : `_hurt_player(p, n, cause)` appelle `Body.hurt(n)` (nouvelle
  porte publique de `_hurt`), puis `_after_loss`.

« Rester à 1 cran » est une fonction de `Body` (`spare()` : forces à 1, chute
oubliée) : `wake()` remet 6 crans, ce n'est pas la même chose.

```
crans perdus
  └─ forces > 0 : receive_body(cause)
  └─ forces = 0 :
       règle « rien »       → _faint (comme aujourd'hui)
       règle « balluchon »  → ami proche ? → à terre, sinon balluchon + _faint
       règle « perdu »      → chute incertaine ? → reste à 1 cran
                              second souffle du jour ? → reste à 1 cran
                              ami proche ? → à terre, sinon _lose_passeur
```

**À terre** (`waystone:down`), seulement si un autre joueur **debout** est à
`DOWN_FRIEND_RADIUS` (48) ou moins :
- dure `DOWN_SECONDS` (20) ; position gelée par le serveur (rapports ignorés,
  positions jointes aux actions aussi, sauf sur un radeau : on suit le pont) ; il
  lâche la barre et son émote s'arrête ; plus aucun ennemi ne le vise ;
- un ami à `RAISE_DISTANCE` (3) ou moins appuie sur E : **une seule** demande,
  `request_raise(peer_id, player_pos)`. Rien n'annonce un relâchement au serveur :
  il compte donc `RAISE_SECONDS` (3) tant que l'ami reste à portée et n'agit pas ;
  s'éloigner, agir ou être touché annule. Deux amis à la fois : le premier compte ;
- relevé : forces à `RAISE_HEALTH` (3), dix secondes sans être visé ;
- **H maintenu 1,5 s** : « se laisser aller », on n'attend pas. Un simple appui
  ne suffit pas : en *Sans retour*, il coûterait le Passeur ;
- **écrit dans le fichier** (`life.down: true`) tant que cela dure. Une sauvegarde
  automatique suivie d'un arrêt brutal, ou un hôte qui quitte à ce moment, ne
  relève donc personne gratuitement : au retour (`new_player`), `down` vaut
  évanouissement avec balluchon ;
- fin du délai, plus d'ami debout, ou déconnexion : on applique le coût,
  **sauf** qu'une déconnexion ne perd **jamais** un Passeur : elle vaut
  évanouissement avec balluchon (coupure réseau et départ volontaire ne se
  distinguent pas ; voir question 9).

**Second souffle** (*Sans retour*) : la première chute à zéro de chaque jour
laisse 1 cran, l'immunité de dix secondes, une carte courte. « Jour » se compte
**d'aube à aube** (`DayCycle.night_number`, §4.9), jamais de minuit à minuit :
sinon une même nuit en donnerait deux. `life.breath_night` retient ce numéro ; un
numéro plus grand que le présent compte comme « disponible » (heure qui recule).

**Chute incertaine** : une chute ne peut perdre un Passeur que si sa trace est
propre : aucun trou de plus de `FALL_TRACE_MAX_GAP` (0,5 s) entre rapports,
aucun repositionnement depuis 5 s, aucune correction de la garde du mouvement.
Sinon il reste 1 cran. Une saccade du réseau ne termine jamais un voyage.

**Le retour par H.** Deux refus, chacun dans les seuls mondes concernés :
- `hostiles_level()` dépasse « aucune » : refus pendant `HOME_ENGAGED_SECONDS` (6)
  après avoir reçu un coup ou été fouillé (« Pas maintenant : reprends ton
  souffle. ») ;
- `fall_cost()` dépasse « rien » : refus **en pleine chute**
  (`Body.tracked_fall()` plus grand que `WS.BODY_FALL_SAFE` : « Pas en tombant. »).
  Sans cela, H annulerait toute chute mortelle.

Même contrôle (`_leave_refusal(p)`) pour les passages et le voyage entre pierres
du jalon 11. *Balade* et *Voyage* sans rencontres : inchangés.

**Fonder une base en fuyant.** Dans un monde à rencontres, poser un totem est
refusé quand un Mal-dormant vise le joueur ou l'a touché depuis moins de
`HOME_ENGAGED_SECONDS` (« Pas maintenant : on te cherche. »). Des murs et une
lanterne restent la bonne réponse ; un abri de 33 × 33 blocs gratuit, non.

**Actions d'un joueur à terre ou perdu.** Une seule fonction,
`_can_act(p) -> String`, appelée par `GameServer._admit` (la première ligne commune
de chaque RPC, posée par le socle commun et partagée avec les cadences du
jalon 13), pour tous les RPC d'action : casser,
poser, appeler ou mener un radeau, bases, tenir, émote, barre, fabriquer,
offrande, retour, frapper, approcher, manger, dépôts, relever. Un test parcourt
la liste des RPC du serveur et échoue si l'un d'eux n'est ni contrôlé ni dans la
liste écrite des exceptions (`request_hello`, `request_join`,
`report_position`, `request_journal`, `request_pistes_done`, `request_pause`,
`request_new_passeur`). `request_go_home` a son propre cas : à terre, il veut
dire « se laisser aller » ; perdu, il est refusé.

### 4.5 Les dépôts : balluchon et objets volés

Fichier pur `core/stash.gd` (`Stashes`). Une liste dans `players/<clé>.json`,
clé `stashes` (ajoutée à `KNOWN_KEYS`) :

```json
{"id": 4, "kind": "waystone:bundle", "at": [812, 71, 1190], "day": 9,
 "items": {"waystone:log": 34, "waystone:berries": 6}}
```

- `id` croissant par joueur ; `kind` inconnu : gardé, montré « Dépôt » ;
  `items` par clé texte, entrées et champs inconnus gardés tels quels ;
- **atomique** : retirer de l'inventaire et ajouter au dépôt changent le même
  fichier, écrit tout de suite (`.tmp` puis renommage). Arrêt brutal : l'un ou
  l'autre, jamais les deux, jamais rien ;
- **propriétaire seul**. Les autres ne le voient pas : pas de vol entre
  joueurs, pas de second fichier à écrire ;
- **jamais périmé**. Au plus `STASH_MAX` (8) **de chaque sorte** par joueur ;
  au-delà, le plus ancien de la même sorte **rejoint le nouveau**, à la nouvelle
  place, et le joueur le lit (« Ton plus vieux balluchon a rejoint celui-ci. »).
  Somme bornée à `STACK_MAX` ; le surplus reste dans l'ancien, qui demeure : rien
  n'est jamais perdu, quitte à dépasser 8. Un dépôt de sorte inconnue ne compte
  pas et n'est jamais fusionné ;
- **reprendre** : `request_take_stash(id, player_pos)` à `STASH_REACH` (4) ;
  prise partielle si le sac est plein, le reste demeure. E sert déjà beaucoup :
  l'ordre est ami à terre, base ou pierre visée, bête visée, dépôt, barre ;
  la cache d'un Grappillon se pose **hors** de la zone protégée de la pierre
  (à côté, pas dedans), pour ne jamais disputer E à l'offrande ;
- affiché chez le client par `client/stash_marks.gd` : un petit ballot au sol,
  un losange noué sur la carte (forme propre, pas seulement une couleur).

**Où le balluchon tombe.** Au dernier appui solide connu, puis première place
valable dans un petit rayon : hors d'une base où l'on n'est pas membre, hors
d'une zone de pierre (les autres blocs restent libres : le dépôt n'est **pas**
un bloc), hors de l'eau profonde (sinon la rive la plus proche, `STASH_SHORE`
24, sinon le point d'arrivée). La règle « prenable » est testée : on peut
toujours l'atteindre à pied ou en radeau.

**Ce qu'il contient** : blocs et objets du sac. **Jamais** les outils, le
bourdon, l'équipement du jalon 11 (longue-vue, lanterne de poche, bottes,
montgolfière), le totem, la barre ni le carnet. C'est un réglage de l'objet
(`"keep": true` dans `items.json`), pas une liste dans le code. Les entrées que
cette version ne connaît pas restent avec le joueur. Sac vide : aucun balluchon.

### 4.6 Perdre un Passeur, et la relève (*Sans retour*)

`_lose_passeur(p, cause)`, dans cet ordre (chaque écriture est complète avant
la suivante) :
1. **archive** : `players/perdus/<clé>-<n>.json`, écrite depuis la **mémoire**
   (`p.to_dict()` juste avant la perte), pas en copiant le fichier du disque, qui a
   jusqu'à 30 s de retard. Un **sous-dossier** : `player_keys()` ne le lit pas,
   dans aucune version ;
2. balluchon déposé, puis **remise à neuf** en mémoire (`ServerPlayer.renew`) ;
3. fichier du joueur réécrit tout de suite, par le même `to_dict()` que
   d'habitude ;
4. `world.json` : entrée au mémorial.

**La remise à neuf** se fait à la perte, pas à la relève : le fichier est donc
toujours celui d'un joueur **complet**, qu'une autre version sait lire. Elle met :
inventaire connu vide, barre par défaut, carnet **neuf** (présent, pas absent :
sinon il serait repris comme « joueur d'avant le carnet »), présents et glanage
effacés, corps plein, base de réapparition à 0, position au **point d'arrivée**
(jamais absente : elle vaudrait (0, 0, 0)), `life.fallen` rempli. Elle **garde** :
pseudo, **preuve** (le pseudo reste à lui), `stashes`, le reste de `life`, et tout
ce que cette version ne comprend pas (`_extra`, entrées inconnues du sac et de la
barre, champs inconnus du corps et du carnet) : règle de `CLAUDE.md`.

Coupure entre 1 et 3 : le joueur est encore là, vivant ; l'archive sera écrasée à
la prochaine perte. Coupure entre 3 et 4 : au démarrage d'un monde
`waystone:end` (et de lui seul), une réconciliation ajoute au mémorial tout
`life.fallen` qui n'y est pas, reconnu par la clé du joueur et le numéro de son
Passeur.

```json
"life": {"passeur": 1, "arrived_day": 1, "calm_night": 0, "breath_night": 8,
         "robbed_night": 7, "shards": {"night": 7, "n": 2}, "down": false,
         "fallen": {"day": 23, "cause": "waystone:snuffer",
                    "at": [812, 71, 1190], "region": "waystone:forest"}}
```

Les champs inconnus de `life` sont gardés.

**Pendant ce temps, à l'écran** : fondu clair, carte (nom, jours, pierres
rallumées par lui, cause en une phrase douce), deux boutons :
« Un nouveau Passeur arrive par la mer » et « Regarder encore un peu ». Le
second garde la caméra du mode photo autour du lieu (aucune caméra nouvelle).
Son corps n'est plus montré ni visé ; les autres lisent « Le voyage de Léa
s'arrête ici. ». S'il quitte ici et revient plus tard, `world_info["life"]` lui
redonne `fallen` : l'écran se rouvre au lieu de le lâcher au point d'arrivée sans
un mot.

**La relève** : `request_new_passeur()`, accepté si `life.fallen` existe et
depuis `RELAY_MIN_SECONDS` (3). Tout est déjà remis à neuf : le serveur retire
`fallen`, ajoute 1 à `passeur`, note `arrived_day` et `calm_night`, écrit le
fichier. Restent : bases, radeau, invitations, pierres, dépôts et, si le jalon 11
est là, le **compagnon** (il « ne se perd jamais ») ; partent : équipement, bases
visitées, chez-soi à bord. Un seul message, `receive_new_passeur(info)`. Le pseudo
ne change pas ; l'apparence peut être changée au menu, comme toujours. Un monde
rouvert entre-temps par un jeu plus ancien : son joueur y est simplement un
arrivant neuf ; revenu ici, la relève n'efface **rien** de plus.

Ce qui est vraiment perdu : le carnet (relevés, gestes, voyages), les outils,
la confiance des bêtes, la place de départ. Ce qui demeure : ce qu'il a fait au
monde. Les fragments se relisent aux pierres (`read_fragment` note ceux qui
manquent, `waystone_keeper.gd` l. 673).

**Mémorial** : `world.json`, clé `memorial` (`KNOWN_KEYS`), liste
`{key, nickname, passeur, from_day, day, cause, region, stones}`, au plus
`MEMORIAL_MAX` (256) entrées ; au-delà, la plus ancienne sort de la liste (son
archive reste). `key` sert à la réconciliation et n'est pas envoyée aux clients ;
champs inconnus gardés. Page « Ceux d'avant » du carnet, seulement si la
liste n'est pas vide. Aucun classement, aucun score.

### 4.7 La chasse

**Règle.** Avec `hunting_enabled()`, le troisième coup du même joueur en 30 s
(`ANIMAL_HITS_TO_CHASE`, `ANIMAL_HIT_MEMORY`, déjà comptés) **abat** la bête au
lieu de la chasser. `hunt.hits` (2 à 6, sinon 3) remplace ce seuil pour l'espèce :
elle n'est jamais « chassée » avant d'être abattue. Outil : un coup compte double. Sans l'option : rien ne
change.

**Visible, sans gore.** Activité « se couche » (réutilise « couché »), 1,2 s,
puis fondu ; une bouffée aux couleurs du pelage ; aucun corps, aucun cri.

**Données**, dans `content/waystone/animals.json`, champ facultatif `hunt` :

```json
"hunt": {"hits": 3, "yield": [["waystone:game", 2], ["waystone:hide", 1]]}
```

Absent ou illisible : l'espèce ne s'abat pas (règle sûre pour les packs). La
rainette luisante, le marsouin et les espèces minuscules n'ont pas de `hunt`.
**Une bête qui suit un joueur, ou le compagnon du jalon 11, ne s'abat jamais**,
par personne : la chasser reste le seul effet.

| Objet | Donne | Aussi obtenu par |
|---|---|---|
| Gibier (`waystone:game`) | +1 d'appétit cru | — (seul propre à la chasse) |
| Gibier grillé (`waystone:roast_game`), au feu | +5 | tourte du jalon 10 : 6 ; galette : 3 |
| Peau (`waystone:hide`) | poignée du bourdon | rien d'autre, mais la recette accepte une toison à la place |

**Conséquences** :
- le troupeau se méfie de **tous** `HUNT_WARY_DAYS` (3) jours ;
- aucun présent de ce troupeau au chasseur tant qu'une place est vide ;
- carnet : fait `hunted` (« Tu en as abattu une, le jour 12. Le troupeau s'en
  souvient. »), savoir-faire `hunt`. Une seule fois, sans compteur ;
- troupeau vidé : « La clairière est vide. Ils reviendront. »

**Écarts à la seed** : `herds.json`, fichier nouveau, créé au premier abattage
seulement. Logique pure dans `core/herd_losses.gd` :

```json
{"version": 1, "herds": {"waystone:herd.12_30": {
   "species": "waystone:moss_deer", "wary_until": 15,
   "fallen": {"2": 12.4}}}}
```

- retour d'un rang : `HUNT_RETURN_DAYS` (6) + un tirage haché de 0 à 2 jours ;
  troupeau **entièrement** vidé : le double. Fonction pure de (entrée, clé,
  rang, heure) : rien à programmer ;
- une entrée sans rang manquant ni méfiance est retirée à l'écriture ;
- espèce différente de celle de la seed (pack ajouté) : gardée, ignorée ;
- heure qui recule : un rang tombé « dans le futur » compte comme revenu ;
- illisible : chasse suspendue pour la partie, rien réécrit, message à l'hôte ;
- `bases.json` illisible : aucun troupeau (déjà le cas), et aucune rencontre (§4.9) ;
- **le troupeau d'accueil garde toujours une bête** : la dernière s'enfuit ;
- ordre d'écriture : `herds.json` puis le joueur. Coupure entre les deux : une
  bête absente sans gibier reçu, jamais l'inverse.

### 4.8 Les Mal-dormants

**Données** : `content/waystone/dangers.json`, lu par `core/dangers.gd` (même
forme que `core/animals.gd` : registre figé, définition neutre pour une clé
inconnue, champs bornés).

| | Grappillon | Éteignoir |
|---|---|---|
| Clé | `waystone:pilferer` | `waystone:snuffer` |
| Silhouette | boule de racines et de galets, haute comme un genou, trois longs doigts | cloche de pierre creuse, haute comme un Passeur et demi, sur trois échasses |
| Veut | des matières, pour les mettre en tas | éteindre ce qui bouge avec une lumière |
| Niveau | voleurs | dangers, rudes |
| Points | 2 | 8 (rudes : 10) |
| Vitesse | 5,2 ; en fuite 6,2 | 3,6 |
| Coup | aucun | 2 crans (rudes : 3) |
| Annonce avant le coup | — | 1,0 s (rudes : 0,9 s) |
| Repos après le coup | — | 1,6 s (rudes : 1,4 s) |
| Portée | contact 1,4 | 2,2 |
| Aperçoit à | 16 | 14 ; **28 si l'on tient une lumière** |
| Craint | qui tient une lumière | les lumières **posées** |

À comparer : marche 4,5, course 7,5. Le ventre vide, on ne court plus : 4,5 (le
5,5 du jalon 10 est la bride du serveur, pas l'allure du joueur). On sème un
Éteignoir **en marchant**, même le ventre vide. Un Grappillon rejoint un marcheur,
jamais un coureur ; on le rattrape en courant, sauf le ventre vide.

**Deux règles de lumière, faciles à retenir** (carnet) :
« Une lumière **posée** les tient à distance. Une lumière **portée** éloigne le
voleur, mais attire l'Éteignoir. »

**Le vol.**
1. Il suit, à distance, un joueur à qui il reste quelque chose à prendre.
2. Au contact 1,5 s (`THEFT_SECONDS`), activité « fouille » bien visible et
   message « Un Grappillon fouille ton sac ! ». Courir, le frapper ou tenir une
   lumière l'interrompt ; marcher ne suffit pas.
3. Il prend **au plus 8 unités et au plus un quart** d'un tas, tiré au hachage
   parmi les trois plus gros. Jamais : un outil, le bourdon, le totem, le
   gibier grillé ou tout objet dont on a moins de 4.
4. Au moment du vol, les objets passent **aussitôt** dans un dépôt
   `waystone:cache` au nom du joueur, au pied de la pierre endormie : une
   coupure ne perd rien.
5. Frappé pendant la fuite : il se défait, le dépôt est vidé dans le sac de son
   **propriétaire** (le surplus reste en balluchon sur place).
6. Échappé (40 s, ou 40 blocs d'avance) : la marque de la cache apparaît.
7. Au plus **un vol par joueur et par nuit** (`life.robbed_night`, numéro de nuit
   du §4.9 : pas un par jour, la nuit traverse minuit). Joueur
   parti pendant la fuite : le dépôt l'attend, rien n'est à refaire.

**L'Éteignoir.** Approche → se penche (annonce) → frappe → se redresse. **Son cap
est figé dès qu'il se penche** : le coup ne touche que dans un secteur de 60°
devant lui, à 2,2 blocs au plus. C'est ce qui rend vrai « un pas de côté suffit » :
de face, sortir du secteur demande 1,1 bloc, un quart de seconde de marche sur la
seconde que dure l'annonce. Le coup est jugé à la **fin** de l'annonce, sur la position du serveur la plus
favorable au joueur parmi les `DANGER_FAVOR_MS` (200) dernières millisecondes,
avec ligne de vue et au plus 2 blocs d'écart de hauteur. Touché : crans perdus,
puis 1 s sans pouvoir être touché. Il ne pousse pas le joueur (la position
appartient au client) et ne casse jamais rien.

**Calcul d'équité** (petit modèle, **un seul** Éteignoir, coups toutes les 0,4 s,
sans déplacement ; *Sans retour* peut en avoir deux : à deux, on fuit) :

| Situation | *Aventure* | *Sans retour* |
|---|---|---|
| À mains nues, sans esquiver | gagné en 3,2 s, il reste 8 crans sur 10 | 4,0 s, il reste 4 |
| Avec un outil | 1,6 s, il reste 8 | 2,0 s, il reste 7 |
| Immobile, sans rien faire | à zéro en 11,4 s | à zéro en 7,8 s |

À vérifier en jeu à l'étape 10.

### 4.9 Où, quand, combien

**Où.** Dans un rayon de `DANGER_STONE_RADIUS` (96) autour d'une pierre
**endormie**, trouvée ou non, lue dans `WaystoneKeeper.state` (jamais
recalculée). Pas de pierres actives, ou `bases.json` illisible (les zones des
bases sont alors inconnues) : aucune rencontre dans la partie, dit à l'hôte. Une
colonne n'est jamais permise :

| Interdit | Distance |
|---|---|
| zone de base (n'importe laquelle) | la zone et 8 blocs (`DANGER_BASE_MARGIN`) |
| zone protégée d'une pierre | la zone (déjà interdite aux bêtes) |
| pierre rallumée | 64 (`DANGER_LIT_CALM`) |
| Pierre-Mère : endormie / embrasée | 64 / 128 |
| point d'arrivée | 64 |
| lumière posée à terre (feu, lanterne, mousse luisante) | 12 (`DANGER_LIGHT_CALM`) |
| radeau, eau, grotte | jamais (grille du jalon 10) |
| colonne couverte par un bloc posé | jamais, jusqu'à 24 blocs au-dessus (`DANGER_ROOF_PROBE`) |

Un joueur dans une zone interdite n'est plus visé : les Mal-dormants s'arrêtent
au bord, attendent quelques secondes et s'en vont. Même chose s'il est **hors
d'atteinte** depuis 5 s (dans l'eau, sur un pilier, de l'autre côté d'un mur) : ils
renoncent. C'est une parade permise, et cela évite de les frapper sans risque du
haut d'un pilier : un Mal-dormant qui a renoncé se défait sans laisser d'éclat.

**Qui n'est jamais visé ni touché**, par aucun Mal-dormant, même né pour un autre :
un joueur dans sa première nuit, dans ses dix secondes d'immunité, à terre, perdu,
à bord d'un radeau, ou **muet** (aucun rapport depuis plus d'une seconde : sa connexion a lâché ; il ne peut ni voir ni répondre). Tant qu'il
est muet, ses propres coups sont refusés : se taire ne rend pas intouchable et
armé.

**Quand.** Du coucher complet au lever (phase 0,807 à 0,193, 463 s). À l'aube,
tous se défont.

**Numéro de nuit.** `DayCycle.night_number(t)`, pur : `floori(t − 0,193)`, `t` en
jours. Il va d'une aube à la suivante, donc ne change pas à minuit comme
`day_number`. Tout ce qui est « une fois par nuit » ou « par jour » dans ce plan
s'en sert (vol, second souffle, éclats, première nuit, tirages).

Aucune rencontre :
- la première nuit d'un Passeur : calme jusqu'à `life.calm_night` compris, posé à
  sa première entrée dans un monde qui a des rencontres (un ancien joueur y a
  droit aussi). Arrivé en pleine nuit : cette nuit-là et la suivante.
  `arrived_day` reste pour le mémorial ;
- pendant dix secondes après une arrivée, un retour chez soi, un réveil, une
  aide, une relève, un passage du jalon 11, comptées **depuis son premier
  rapport de position** : tant que le terrain charge, son client est figé et muet ;
- pour un joueur immobile depuis `DANGER_IDLE_SECONDS` (45) : aucun **nouveau**
  Mal-dormants (ceux déjà éveillés continuent ; sinon rester immobile serait une
  parade).

**Combien.** Par fenêtre de 30 s passée dans un territoire, une chance de 35 %
(hachage de la nuit, de la pierre, du joueur et de la fenêtre ; jamais
`randi`), puis 90 s de calme. Calcul (40 000 tirages) :

| Situation | Au moins une rencontre |
|---|---|
| Traverser un territoire en marchant (43 s) | 45 % |
| Le traverser en courant (26 s) | 30 % |
| Rester deux minutes | 82 % |
| Rester toute la nuit | 100 %, 2,7 en moyenne, 4 au plus |

Au plus, en même temps : 1 voleur et 1 Éteignoir par joueur en *Aventure*, 1 et
2 en *Sans retour* ; 24 dans tout le monde. **Un seul** ennemi frappe un même
joueur à la fois en *Aventure*, deux en *Sans retour*.

**Apparition honnête** : de 28 à 56 blocs du joueur, à plus de 28 de tous les
autres, deux secondes d'activité « se relève » avant de bouger. Jamais dans le
dos à dix blocs.

**L'île s'apaise.** Chaque pierre rallumée retire son territoire ; toutes
rallumées, il n'y a plus de rencontre. C'est une fin méritée, pas un défaut ;
le carnet le dit (question 8).

### 4.10 Se défendre

- **Le même geste** que pour une bête : clic gauche, `request_hit_animal`,
  cadence 0,4 s. Main nue 1 point ; hache, pioche ou bourdon 2 (meilleur objet
  du sac, « ceinture » du jalon 10).
- **Le bourdon** (`waystone:staff`), bâton de marche : 2 bûches, 4 éclats de
  borne et 1 peau, ou 1 toison, à l'établi. Deux recettes, deux clés (`staff`,
  `staff_fleece`), un seul savoir-faire du carnet. Il **repousse** le Mal-dormant de
  2,5 blocs et annule son annonce, au plus une fois toutes les 3 s : sinon, au
  rythme de 0,4 s, l'Éteignoir ne pourrait plus jamais frapper. `max: 1`, jamais
  usé, jamais volé.
- **Éclats de borne** (`waystone:stone_shard`) : 1 ou 2 par Mal-dormant défait,
  au plus `SHARD_NIGHT_MAX` (6) par nuit et par joueur, compté dans
  `life.shards` (sauvegardé : quitter et revenir ne remet pas à zéro) : on ne
  « cultive » pas les ennemis. Seul usage dans ce jalon : le bourdon.
- **★ Ni épée, ni arc, ni armure.** Fuir, éclairer, s'abriter et rallumer
  doivent rester de meilleures réponses que frapper.
- Un coup donné par un joueur ne touche **jamais** un autre joueur (aucun
  combat entre joueurs, dans aucun préréglage).

**Ligne de vue** : `core/sight.gd`, pur. Parcours de grille (DDA) de l'œil à la
boîte visée, au plus `PLAYER_REACH + REACH_TOLERANCE + 1` blocs, lecture par
`World.get_block`. Un bloc plein non transparent arrête. Appliquée aux coups
sur un Mal-dormant, à la chasse et aux coups reçus. Le verre arrête aussi : on
ne se bat pas à travers une vitre. *Balade* et *Voyage* sans chasse :
inchangés.

### 4.11 Moteur : ce qui est réutilisé, ce qui est neuf

| Rôle | Fichier | Réutilise |
|---|---|---|
| données | `core/dangers.gd`, `content/waystone/dangers.json` | forme de `core/animals.gd` |
| décisions | `core/danger_brain.gd`, pur : `decide(état, espèce, cibles, lumières, heure, hachage)` | rien de commun avec `AnimalBrain`, mêmes conventions |
| apparition | `core/danger_spawn.gd`, pur : fenêtres, tirages, plafonds | `WorldFeatures.hash2`, `HerdSites.key_hash`, sel `DANGER_SALT` |
| terrain | `server/danger_ground.gd` | `AnimalGround.column` et `walk_y`, plus les disques interdits (recalculés une fois par seconde près des joueurs) et les colonnes couvertes |
| simulation | `server/danger_keeper.gd`, nœud de `GameServer` | pas de grille, ids et génération de l'`AnimalKeeper` |
| réseau | `core/animal_snapshot.gd` | **format inchangé** |
| affichage | `client/dangers/danger_mesh.gd`, `danger_motion.gd` | `AnimalField`, `AnimalView`, fondus |

**Un seul attributeur d'ids réseau** (sorti de l'`AnimalKeeper` :
`server/net_ids.gd`) : une demande `request_hit_animal` trouve son gardien par
l'id. Les espèces des Mal-dormants sont ajoutées **à la suite** de la table
`world_info["animals"]["species"]` ; le client cherche la clé dans les bêtes,
puis dans les dangers. L'envoi des instantanés a lieu si les bêtes **ou** les
rencontres sont actives.

Les quatre codes d'activité libres deviennent : « se relève », « fouille /
s'annonce », « frappe », « se défait » (12, 13, 14, 15). Drapeaux propres au
destinataire : pour un Mal-dormant, le drapeau réservé veut dire **te vise**, et
« présent prêt », **porte ton bien**. Pour une bête, le jalon 11 prend ce drapeau
réservé pour « compagnon » : pas de conflit, **le client lit d'abord la famille de
l'espèce, puis le drapeau**. Aucun octet de plus ; il ne reste plus de code
d'activité libre après ce jalon (le dire dans `CLAUDE.md`).

**Pause en solo.** Aujourd'hui Échap n'arrête pas le monde : sans danger, c'était
sans importance. Ici, `request_pause(on)`, accepté seulement s'il n'y a **qu'un
joueur** et si les rencontres sont actives, fige bêtes, Mal-dormants et heure du
monde. Le jeu du client, lui, n'est pas figé : tout déplacement ou toute action
reçus lèvent donc la pause, sinon on bâtirait et on fuirait dans un monde arrêté.
Un second joueur qui entre la lève aussi. Jamais sur le serveur dédié.

### 4.12 La garde du mouvement

`core/motion_guard.gd`, pur, nourri par `report_position` seulement. Actif
**uniquement** sans vol libre, et si `hostiles_level()` dépasse « aucune » ou
`fall_cost()` dépasse « rien ». *Balade* et *Voyage* : aucun changement.

| Faute | Seuil | Comparaison |
|---|---|---|
| planer | 2 s sans appui, sans eau, sans radeau, en ayant descendu de moins de 2 blocs | un saut dure 0,68 s ; une vraie chute de 2 s fait 44 blocs. L'appui se cherche ici sous le **rayon entier** du corps plus 0,1 : les points de `_support_at` sont à 0,9 rayon, et un joueur arrêté tout au bord d'un bloc semblerait planer |
| monter sans appui | plus de 2,5 blocs au-dessus du dernier appui | un saut fait 1,28 bloc |
| être dans un mur | pieds **et** tête dans des blocs pleins depuis 1 s | un bloc posé sur soi laisse le temps de sortir |

Réponse : retour au dernier appui (`receive_teleport`), **sans dégât, sans
exclusion, sans message accusateur**. Suspendue :
- après tout repositionnement, jusqu'au premier rapport proche de la nouvelle
  place puis 2 s. Elle tient **sa propre attente**, armée par
  `ServerPlayer.start_tracking` : `Body.is_waiting` ne suffit pas, un *Voyage* au
  corps coupé, avec voleurs, n'a pas de `Body` ;
- tant que la position du serveur **rattrape** celle du client
  (`accept_reported_position` rend faux), 3 s au plus : elle traverse alors le sol
  en ligne droite sans faute de personne. Au-delà de 3 s, le rappel est envoyé ;
- quand la position du serveur est sous le bas du monde (y < 0) : le client se
  remonte lui-même à la surface ;
- à la barre, sur un pont, ou à moins de 2 blocs d'un radeau (à bord d'un radeau
  qui bouge, `raft_position_valid` peut refuser un rapport ou deux) ;
- quand deux rapports sont séparés de plus de 0,5 s.

Les structures mobiles du jalon 11 (radeau agrandi, montgolfière) passent déjà par
`raft_id`, donc sans contrôle ; sa monture aussi doit être déclarée (saut
automatique d'une marche, yeux plus hauts) : une fonction `exempt(raison)` attend
le reste.

**Ce que le serveur ne peut pas prouver, et qu'on accepte** : un client modifié
qui raconte une chute plus courte ; un aimant de visée ; se taire pour ne pas être
touché (ses coups sont alors refusés) ; couper la partie en tombant ; une
copie du dossier de sauvegarde en solo. Ce qu'on **n'accepte plus** : décider soi-même d'un coup
évité, frapper à travers un mur, rester en l'air, ne pas perdre son Passeur en
coupant la partie **après** la perte (le fichier est déjà écrit).

### 4.13 Carnet

- Catégorie `rencontres` (à la fin de `Journal.CATEGORIES`), **sans onglet
  nouveau** : section « Les Mal-dormants » au bas de l'onglet Bêtes, montrée
  seulement si le monde en a ou si l'on en a déjà vu.
- Entrée par espèce, notée à moins de 12 blocs ; faits `robbed`, `recovered`,
  `undone`, `escaped` (`Journal.note_fact`, jalon 10).
- Faits des bêtes : `hunted`. Savoir-faire : `hunt`, `staff`, `raise_friend`.
  Un seul savoir-faire `staff` pour ses deux recettes. Étapes : `first_stolen`, `calm_shore` (une contrée dont toutes les pierres
  brûlent), `took_over` (la relève).
- Variantes de texte : un champ `text_when` dans une entrée
  (`[{"rule": "waystone:hostiles", "text": …}]`), choisi par une fonction pure
  de `CarnetContent` selon les règles reçues. Touchées : « Première nuit »,
  « Réveillé chez soi ». En *Balade* et *Voyage*, texte inchangé au caractère
  près (testé).
- Piste `waystone:piste.sleeping_stone`, seulement si les rencontres sont
  actives : « Là où une pierre dort, la nuit n'est pas sûre. Rallume-la. »
- « Ceux d'avant » : page du mémorial.
- Aucun compteur de Mal-dormants défaits, aucun succès de chasse.

### 4.14 Sauvegardes et mondes existants

| Fichier | Ce qui change |
|---|---|
| `world.json` | `rules` (préréglages et `overrides` nouveaux), `memorial` (`KNOWN_KEYS`), écrit seulement après une perte |
| `players/<clé>.json` | `stashes`, `life` (`KNOWN_KEYS`), écrits seulement s'ils servent ; objets nouveaux dans `inventory` ; catégorie `rencontres` |
| `players/perdus/` | archives des Passeurs perdus, jamais relues par le jeu |
| `herds.json` | nouveau, seulement après une première bête abattue |
| format | `SAVE_FORMAT_VERSION` et `WORLDGEN_VERSION` **inchangés** |

| Situation | Résultat |
|---|---|
| Monde *Balade* ou *Voyage* d'avant | identique ; aucun fichier nouveau, aucune clé nouvelle écrite tant que rien ne change |
| Monde *Sans retour* ouvert par un jeu plus ancien | appliqué comme *Balade* ; `rules`, `memorial`, `stashes`, `life` réécrits tels quels. Revenu dans le jeu récent : l'écran de fin d'un Passeur perdu revient, et la relève ne lui retire rien de ce qu'il a ramassé entre-temps |
| Niveau d'une version future (`waystone:hostiles: "x:cauchemar"`) | gardé, appliqué comme « aucune » |
| `life` illisible | traité comme un Passeur vivant, valeur gardée telle quelle : une erreur ne perd personne |
| `stashes` : une entrée illisible | gardée, non montrée, réécrite |
| `herds.json` illisible | chasse suspendue, copie `.corrompu`, rien réécrit |
| `waystones.json` ou `bases.json` illisible | aucune rencontre dans la partie, rien réécrit |
| Monde *Aventure* créé avant l'Éteignoir (15 A, ou une étape en cours) | reste « voleurs » (`overrides`) ; l'hôte choisit les dangers s'il le veut |
| *Voyage* au corps coupé par l'hôte (`waystone:body` faux) | pas de dangers, pas de balluchon ; voleurs possibles |
| Arrêt brutal pendant qu'un joueur est à terre | `life.down` relu : évanouissement et balluchon à son retour, jamais une perte |
| Monde déjà rempli de lumières et de bases | rien à faire : ces lieux sont interdits aux Mal-dormants dès la première nuit |
| Option chasse décochée après coup | les écarts continuent de se refermer, plus rien n'est abattu |
| Espèce de Mal-dormants inconnue (version future) | jamais tirée ; son entrée du carnet est gardée |

### 4.15 Réseau

Protocole : **« +1 » par étape** qui change un message ou le sens d'une donnée,
à partir de la valeur du moment (l'ordre des jalons 11 à 15 peut changer).
Tests de version en « au moins ». `request_hello`, `receive_hello` et
`request_join` gardent leur signature.

| Message ou champ | Sens | Étape | Protocole |
|---|---|---|---|
| clés `hunting`, `hostiles`, `fall_cost` dans les règles ; `receive_hello["rules"]` | serveur → client | 1 | +1 |
| `world_info["stashes"]`, `receive_stashes(list)`, `request_take_stash(id, player_pos)` ; `receive_fainted` lu avec la règle du monde | les deux | 2 | +1 |
| `receive_player_life(peer_id, state)`, champ `life` d'une entrée de joueur, `request_raise(peer_id, player_pos)`, `receive_raise(progress)` | les deux | 3 | +1 |
| objets `game`, `roast_game`, `hide` ; fait `hunted` | registre | 5 | +1 |
| espèces ajoutées à la table, codes d'activité 12 à 15, drapeaux | serveur → client | 8 | +1 |
| `receive_theft(species, item, n)`, `request_pause(on)`, dépôt `cache` | les deux | 9 | +1 |
| cause `waystone:blow` de `receive_body` | serveur → client | 10a | +1 |
| objets `staff`, `stone_shard` | registre | 10b | +1 |
| `request_join["accepts_end"]` ; `receive_passeur_lost(info)`, `world_info["memorial"]`, `world_info["life"]` (Passeur perdu à la connexion) | les deux | 11a | +1 |
| `request_new_passeur()`, `receive_new_passeur(info)` | les deux | 11b | +1 |
| catégorie `rencontres` | serveur → client | 12 | +1 |

Les clés texte reçues (préréglage, niveau, cause, sorte de dépôt) sont vérifiées à
l'arrivée ; inconnues, elles s'affichent avec un texte neutre. Si le jalon 13 est
fait, chaque `request_*` a sa ligne dans `WS.RPC_LIMITS` et chaque `receive_*` est
déclaré dans `core/game_link.gd`.

Le client n'envoie que des intentions : frapper, relever, reprendre, repartir.
Jamais un dégât, un vol, une position d'ennemi ni une option de règle.

### 4.16 Affichage et accessibilité

- Tout état se lit par la **silhouette et le mouvement** : l'Éteignoir penché
  est deux fois plus bas ; le Grappillon porte sur son dos un ballot de la
  forme de ce qu'il a pris.
- **Te vise** hors de l'écran : une petite encoche au bord de l'écran, du bon
  côté, forme et texte (« Éteignoir »), sans clignoter. Réglage du profil
  « Prévenir des dangers » : discret, normal, appuyé.
- Coup reçu : voile **sombre** du jalon 10, plus un bref cercle qui se referme ;
  ni rouge, ni secousse.
- Aucune information par le son seul (le jalon 12 ajoutera un souffle).
- Mode photo : le monde continue ; on y est toujours visé. À l'entrée du mode
  photo, si un ennemi vise le joueur : « Pas maintenant : on te cherche. »
- Style *blocs* : mêmes silhouettes en boîtes. Compatibility : pas de halo.

---

## 5. Performances

| Poste | Coût attendu | Parade et mesure |
|---|---|---|
| Mal-dormants éveillés | ≤ 24, **pris dans** les 160 bêtes (les troupeaux les plus lointains s'endorment d'abord) | banc du jalon 10, options `--dangers=24` : mêmes limites, moyenne ≤ 1 ms, 95e centile ≤ 3 ms |
| Décisions | 4 par seconde quand un joueur est visé, 2 sinon | ≤ 100 par seconde au total |
| Lieux interdits | par joueur et par seconde : bases, pierres, lumières proches ; par colonne nouvelle : 24 lectures au-dessus (toit) | `find_lights_near` parcourt l'index des sources ; toits gardés dans le cache de terrain, vidé comme lui quand un bloc change |
| Ligne de vue | ≤ 9 blocs par coup, ≤ 24 coups/s au pire | ~200 `get_block` par seconde |
| Garde du mouvement | ≤ 10 `get_block` par rapport, 100 par seconde et par joueur | une seule passe : l'appui au rayon entier d'abord ; `_support_at` du corps n'est relu que s'il y a un corps |
| Réseau | 12 octets par ennemi, dans le même paquet | plafond 96 inchangé, taille testée |
| Dessin | ≤ 8 pièces et ≤ 400 triangles par Mal-dormant ; au plus 3 près d'un joueur | `tools/mesh_cost.gd` étendu |
| Monde sans rencontres | **zéro** : `DangerKeeper` et la garde ne sont pas créés | testé : nœuds absents |

**Porte de décision, fin de l'étape 7**, avant tout affichage : si le banc
dépasse les limites, plafond 12, décisions à 2 par seconde, un seul Éteignoir
par joueur.

---

## 6. Tests

Un test par règle, dans un fichier à part `tests/dangers_tests.gd` appelé par une
ligne de `tests/run_tests.gd` (même choix que les plans 11 à 14 : ce fichier de
13 500 lignes est disputé par tous) ; `tools/run_tests.sh` et
`tools/run_net_test.sh` avant chaque commit. Les mondes de test restent sans
bêtes ni rencontres sauf demande (`_start_game(beasts, dangers)`, réglages de
session du jalon 10).

**Règles (étape 1)**
- `_test_no_preset_got_harsher` : *Balade* et *Voyage* résolus valent
  exactement « aucune », « rien », « faux » ; **ce test ne doit jamais être
  modifié** pour laisser passer un durcissement ;
- niveau inconnu ou mal typé : le plus doux ; « dangers » sans corps :
  « voleurs » ; sans pierres : « aucune » ;
- `is_harsher` sur tous les couples de niveaux ;
- options : `overrides` ne garde que les écarts ; `end` refusé sur un monde
  existant ; adoucir toujours accepté ; préréglage inconnu relu, réécrit ;
- **monde créé avec un `HOSTILES_READY` plus bas** : son niveau reste celui de sa
  création quand la constante monte ;
- *Voyage* au corps coupé : « dangers » grisé, « voleurs » permis ;
- menu : quatre cartes, options grisées avec raison, monde existant ; confirmation
  d'un durcissement et de la sortie de *Sans retour*, de rien d'autre.

**Dépôts et zéro (étapes 2 et 3)**
- aller-retour, entrées et champs inconnus gardés, fusion au-delà de 8, somme
  des objets **invariante** sur 1 000 suites d'opérations tirées au hachage
  (sac + dépôts = constante) ;
- placement : jamais dans une base étrangère, dans l'eau profonde ni dans un
  mur ; outils et totem jamais déposés ;
- arrêt entre deux écritures simulé (copie du dossier à chaque étape) : ni
  perte ni double ;
- *Voyage* : évanouissement identique à aujourd'hui, au message près ; une chute
  retire ses crans **une** fois ;
- à terre : seulement avec un ami debout ; aide interrompue, réussie, délai
  écoulé, ami qui part, déconnexion, barreur ; H bref sans effet, H maintenu ;
- à terre puis `save_all`, monde relu : évanoui avec balluchon, forces à 6 ;
- H en pleine chute : refusé en *Aventure*, permis en *Voyage* ;
- **chaque RPC d'action** passe par `_can_act` (liste comparée au code).

**Mouvement et vue (étape 4)**
- traces rejouées sans aucune correction : marche, course, sauts, escaliers,
  pentes, pilier monté sous soi, nage, radeau, chute de 40, sauvetage sous le
  monde, paquets perdus, téléportation, **arrêt au bord extrême d'un bloc**,
  position du serveur qui rattrape le client à travers le sol, monde sans `Body` ;
- traces fautives corrigées : planer, monter, traverser un mur ;
- garde absente en *Balade* et *Voyage* ;
- ligne de vue : mur, coin, verre, porte à hauteur d'œil, bloc inconnu (plein).

**Chasse (étape 5)**
- option fausse : trois coups chassent, rien n'est abattu, rien n'est écrit ;
- vraie : la bête tombe, objets reçus, sac plein (reste en balluchon), troupeau
  méfiant, retour au bon jour, troupeau vidé, heure qui recule, autre espèce,
  fichier illisible, dernière bête du troupeau d'accueil ;
- espèce sans `hunt` : jamais abattue.

**Mal-dormants (étapes 6, 7, 9, 10)**
- cerveau pur : chaque transition, à entrées égales mêmes décisions ;
- `night_number` : constant du coucher au lever, minuit compris ; +1 à chaque aube ;
- `bases.json` illisible : aucune rencontre, aucun nœud `DangerKeeper` ;
- part de la **terre ferme** à moins de 96 blocs d'une pierre endormie, imprimée par
  `tools/danger_check.gd` sur 50 seeds (nombre à reporter au §2.4) ;
- apparition : 50 seeds et 5 nuits, **aucune** colonne interdite, jamais à
  moins de 28 blocs, première nuit vide, plafonds, fréquences du §4.9 à 5
  points près ;
- maison à toit bas, à toit de 20 blocs, porte ouverte, grotte : jamais atteints ;
- lumière posée, retirée, tenue ; pierre rallumée pendant une poursuite ;
- vol : quantité bornée, jamais un outil, un par nuit, interrompu, rattrapé,
  échappé, propriétaire déconnecté pendant la fuite ;
- coup : cap figé à l'annonce, esquivé d'un pas de côté, à travers un mur, deux
  ennemis à la fois, 1 s d'immunité, position la plus favorable ;
- jamais visé : première nuit (même par un Mal-dormant né pour un autre), dix
  secondes après le **premier rapport**, joueur muet, à terre, sur un radeau ;
- H dans les 6 s après un coup, ou une fouille : refusé ; totem posé par un joueur
  visé : refusé ; les deux permis en *Balade* et en *Voyage* ;
- hors d'atteinte sur un pilier : il renonce, sans éclat ; bourdon répété : il
  frappe quand même ;
- un seul vol et un seul second souffle dans une nuit qui passe minuit ;
- aube : plus aucun Mal-dormant ; aucun bloc du monde changé par eux
  (`ChunkEdits` identique avant et après une nuit simulée) ;
- éclats : plafond par nuit, gardé après une reconnexion ;
- drapeau réservé : « te vise » pour un Mal-dormant, jamais pour une bête.

**Sans retour (étape 11)**
- `request_join` sans accord dans un monde `end` : refusé, message clair ; l'hôte
  et le solo entrent sans écran de plus ;
- second souffle une fois par jour ; chute incertaine jamais perdante ;
- perte : archive (état en mémoire, pas celui du disque), fichier, mémorial, dans
  l'ordre ; coupure entre chaque écriture ; preuve du pseudo gardée (un autre ne
  peut pas le prendre) ;
- fichier après la perte : relu par `ServerPlayer.load_dict`, il donne un joueur au
  point d'arrivée, un carnet neuf (`journal_missing` faux), tous les champs
  inconnus d'avant ;
- perdu, déconnecté, revenu : l'écran de fin se rouvre (`world_info["life"]`) ;
- `player_keys()` ne voit pas les archives ; `absent_keys` non plus ;
- relève : ce qui reste et ce qui part, à la clé près ; entrées inconnues
  gardées ; seconde perte, second Passeur.

**Test réseau** : un troisième scénario dans `tools/run_net_test.sh`
(`--role=aventure_host`, `aventure_client`), monde *Aventure*, heure fixée à la
nuit, une pierre endormie proche :
1. l'invité lit les règles dans `receive_hello` ;
2. il voit un Grappillon, se fait voler, le rattrape, retrouve ses objets ;
3. il tombe à zéro près de l'hôte, est relevé ; retombe seul, son balluchon
   existe, il le reprend ;
4. il se déconnecte à terre et revient : évanoui, rien de perdu.

Puis un scénario court *Sans retour* : entrée refusée sans accord, acceptée
avec, perte, relève, mémorial reçu par les deux.

---

## 7. Captures

Préfixe `15`, ajoutées à `tools/screenshot.gd`, Mal-dormants figés
(`DangerKeeper.frozen`) :

| Nom | Montre | Étape |
|---|---|---|
| `15a_menu_quatre_cartes` | les quatre préréglages, options repliées | 1 |
| `15b_menu_options_monde` | options d'un monde existant, confirmation | 1 |
| `15c_accord_sans_retour` | écran d'accord de l'invité | 11a |
| `15d_balluchon_jour`, `15e_balluchon_carte` | dépôt au sol, sur la carte | 2 |
| `15f_a_terre` | Passeur à terre, ami qui le relève | 3 |
| `15g_grappillon_planche`, `15h_eteignoir_planche` | trois vues et poses, mid-poly et *blocs* | 8 |
| `15i_nuit_pierre_endormie` | Éteignoir au loin près d'une pierre, nuit | 8 |
| `15j_eteignoir_penche` | l'annonce du coup, lisible sans couleur | 8 |
| `15k_fouille`, `15l_grappillon_charge` | vol, ballot sur le dos | 9 |
| `15m_lanterne_tient` | Mal-dormants arrêtés au bord d'une lumière posée | 9 |
| `15n_bourdon` | bras en première personne, bourdon | 10b |
| `15o_encoche_danger` | indicateur hors de l'écran | 10a |
| `15p_voyage_termine`, `15q_ceux_d_avant` | carte de fin, page du carnet | 11b, 12 |
| `15r_carnet_sans_lueur` | section du carnet | 12 |

Aucune capture *Balade* ou *Voyage* existante ne doit changer.

---

## 8. Étapes

Un commit chacune, message en français, le jeu reste jouable. Durées en « jours »
**de charge**, l'unité relative des plans précédents : elles servent à comparer
et à sacrifier, pas à annoncer une date.

| # | Commit | Fichiers principaux | Protocole | Charge |
|---|---|---|---|---|
| 1 | « Jalon 15 : préréglages Aventure et Sans retour, options du monde » | `core/constants.gd`, `core/world_rules.gd`, `core/session.gd`, `server/world_shelf.gd` (`set_options`), `server/game_server.gd` (`start`, hello, join), `scenes/main.gd`, `scenes/main.tscn`, `client/menu/world_options.gd` (la page), tests | +1 | 1,5 j |
| 2 | « Jalon 15 : le balluchon » | `core/stash.gd`, `core/body.gd` (`hurt`), `server/server_player.gd`, `server/game_server.gd` (`_after_loss`, `_leave_refusal`), `client/stash_marks.gd`, `client/map_view.gd`, `client/hud.gd`, `scenes/game.gd` | +1 | 2 j |
| 3 | « Jalon 15 : à terre, se relever à deux » | `server/game_server.gd` (`_can_act`, aide), `server/server_player.gd` (`life`), `client/remote_player.gd`, `client/avatar/avatar_motion.gd`, `client/player.gd`, `client/hud.gd` | +1 | 1,5 j |
| 4 | « Jalon 15 : garde du mouvement et ligne de vue » | `core/motion_guard.gd`, `core/sight.gd`, `server/game_server.gd`, `server/server_player.gd` (attente) | — | 1,5 j |
| 5 | « Jalon 15 : la chasse, option du monde » | `core/herd_losses.gd`, `server/animal_keeper.gd`, `server/world_save.gd` (`herds.json`), `content/waystone/animals.json`, `items.json`, `core/recipes.gd`, `client/animals/animal_motion.gd`, `carnet.json` | +1 | 2 j |
| 6 | « Jalon 15 : les Mal-dormants en données » | `content/waystone/dangers.json`, `core/dangers.gd`, `core/danger_brain.gd`, `core/danger_spawn.gd`, `core/day_cycle.gd` (`night_number`), `tools/danger_check.gd` | — | 1,5 j |
| 7 | « Jalon 15 : le serveur fait vivre les Mal-dormants » | `server/danger_keeper.gd`, `server/danger_ground.gd`, `server/net_ids.gd`, `server/animal_keeper.gd`, `server/game_server.gd`, `tools/animal_bench.gd` ; **porte de décision** | — | 2,5 j |
| 8 | « Jalon 15 : les joueurs voient les Mal-dormants » | `core/animal_snapshot.gd` (codes), `client/animals/animal_field.gd`, `client/dangers/danger_mesh.gd`, `danger_motion.gd`, `scenes/game.gd`, `tools/mesh_cost.gd` | +1 | 2,5 j |
| 9 | « Jalon 15 : le Grappillon vole et se laisse rattraper ; pause en solo » | `server/danger_keeper.gd`, `core/stash.gd`, `server/game_server.gd`, `client/hud.gd`, `client/stash_marks.gd`, `tests/net_peer.gd`, `tools/run_net_test.sh` | +1 | 1,5 j |
| — | **Coupure possible** : tout ce qui précède est livrable seul | | | **16,5 j** |
| 10a | « Jalon 15 : l'Éteignoir et l'équité » | `server/danger_keeper.gd`, `server/game_server.gd` (retour et totem en fuite), `client/danger_notch.gd`, `client/hud.gd` | +1 | 2 j |
| 10b | « Jalon 15 : le bourdon et les éclats de borne » | `core/items.gd` et `items.json`, `core/recipes.gd`, `client/avatar/first_person_arms.gd` | +1 | 0,75 j |
| 11a | « Jalon 15 : Sans retour, accord et perte sûre » (pas encore proposé au menu) | `scenes/game.gd` et `scenes/main.gd` (accord), `server/game_server.gd`, `server/world_save.gd` (archives, mémorial), `server/server_player.gd` (`renew`) | +1 | 1,75 j |
| 11b | « Jalon 15 : la relève et la fin d'un voyage à l'écran » | `server/game_server.gd`, `client/voyage_end.gd`, `scenes/game.gd`, `client/camera_rig.gd`, carte au menu | +1 | 1,5 j |
| 12 | « Jalon 15 : les rencontres au carnet » | `core/journal.gd`, `core/carnet_content.gd`, `server/journal_keeper.gd`, `client/journal_panel.gd`, `carnet.json` | +1 | 1 j |
| 13 | « Jalon 15 : équilibrage, captures et documentation » | données, `tools/screenshot.gd`, `CLAUDE.md`, `docs/cadrage.md`, README | — | 1,25 j |

**Total : environ 24,75 jours de charge** (jalon 10 : 20,5), d'où la coupure.
« Étape 10 » et « étape 11 » ailleurs dans ce plan désignent leurs deux moitiés.

État du jeu à chaque étape :
- avant l'étape 9, aucun niveau ne marche ; de l'étape 9 à l'étape 10a, seulement
  « voleurs ». Le menu ne montre que les niveaux qui marchent
  (`WS.HOSTILES_READY`), et un monde créé alors **garde** ce niveau, écrit dans
  `overrides` (§4.3) ;
- jusqu'à l'étape 11b, la carte *Sans retour* n'est **pas proposée** : personne
  ne crée un monde dont la règle principale n'existe pas encore ;
- la carte *Aventure* apparaît à l'étape 2 (balluchon), puis s'enrichit.

---

## 9. Critères d'acceptation

1. **Rien ne durcit.** Un monde *Balade* et un monde *Voyage* créés avant ce
   jalon s'ouvrent, se jouent une nuit entière et se referment : aucun ennemi,
   aucun fichier nouveau, mêmes règles résolues, mêmes captures.
2. Chaque préréglage se choisit à la création ; chaque option se règle à part ;
   un monde existant se durcit seulement après une confirmation de l'hôte. Un monde
   *Aventure* créé à l'étape 9 et rouvert à l'étape 13 n'a toujours que des voleurs.
3. `waystone:end` est impossible à activer sur un monde existant, y compris en
   éditant `Session` à la main (refus de `WorldRules.option_refusal`).
4. En *Aventure*, après évanouissement, le balluchon contient exactement ce que
   le sac a perdu ; il est atteignable à pied ou en radeau sur 50 seeds.
5. Vol : l'objet volé se retrouve à 100 % (rattrapé ou à la cache). Aucun outil
   n'est jamais volé.
6. Personne n'est visé dans une base, sous un toit, dans une grotte, à moins de
   64 blocs d'une pierre rallumée, ni la première nuit : 50 seeds × 5 nuits
   simulées, zéro exception.
7. Aucun bloc du monde n'est changé par un Mal-dormant.
8. Un joueur qui s'en éloigne en marchant n'est **jamais** rattrapé par un
   Éteignoir, ni un coureur par un Grappillon ; un pas de côté pendant l'annonce évite le
   coup, avec 200 ms de latence simulée.
9. Chasse décochée : comportement du jalon 10 au coup près. Cochée : la place
   d'une bête abattue se remplit au jour prévu, après un redémarrage aussi.
10. *Sans retour* : un arrêt brutal à n'importe quel moment de la perte laisse
    soit un Passeur vivant, soit un Passeur perdu avec son archive ; jamais un
    pseudo volable, jamais un monde illisible.
11. Ni une déconnexion, ni l'arrêt de l'hôte ne perdent un Passeur ; aucun des deux
    ne relève gratuitement un joueur à terre. H n'annule jamais une chute mortelle.
12. Banc : 160 points dont 24 Mal-dormants, 8 joueurs, moyenne ≤ 1 ms, 95e
    centile ≤ 3 ms.
13. Garde du mouvement : zéro correction sur les traces légitimes et sur une
    partie réseau de 20 minutes.
14. Aucun mot interdit ni état lisible par la couleur seule ; ni rouge ni secousse.
15. Le fichier d'un Passeur perdu ou relevé contient encore, à l'identique, les
    champs inconnus d'une version plus récente qu'il portait avant.
16. `tools/run_tests.sh` et les quatre scénarios de `tools/run_net_test.sh`
    passent, sans erreur Godot.

---

## 10. Ordre de sacrifice

Du premier retiré au dernier :

1. Réglage « Prévenir des dangers » (un seul cran reste) : −0,25 j.
2. Étape 10b (bourdon et éclats) ; les outils du jalon 10 suffisent : −0,75 j.
3. Étapes et piste du carnet propres au jalon, sauf la page Mal-dormants : −0,5 j.
4. À terre et relever ; à deux, on s'évanouit comme seul : −1,5 j. Le second
   souffle reste.
5. Niveau « rudes » ; *Sans retour* prend les dangers d'*Aventure* : −0,5 j.
6. Étapes 11a et 11b (*Sans retour*) reportées : −3,25 j ; la carte n'apparaît pas.
7. Étape 10a (Éteignoir) reportée : −2 j ; *Aventure* a ses voleurs et son
   balluchon.

**Jamais sacrifié** : la règle « aucun monde ne durcit seul », les dépôts
atomiques, la protection des bases, la ligne de vue, la première nuit calme, le
test réseau.

---

## 11. Risques et parades

| Risque | Parade |
|---|---|
| Le jeu perd son ton tranquille | défaut inchangé ; dangers liés à un lieu et à la nuit ; quatre parades sans combat (marcher, éclairer, s'abriter, rallumer) ; l'île s'apaise |
| Une mise à jour durcit des mondes sans le dire | valeurs douces dans *Balade* et *Voyage*, test intouchable, clé nouvelle obligatoire ; niveau offert à la création écrit dans `overrides` tant que le jalon n'est pas fini |
| Échapper au coût par une porte dérobée (H en tombant, totem en fuite, arrêt à terre) | refus de H et des passages, refus de fonder, `life.down` écrit ; un test chacun |
| Un nom rappelle un jeu connu | noms en données seulement, question 13 avant l'étape 6 |
| Perte injuste en *Sans retour* (réseau, saccade, bogue) | second souffle, chute incertaine, déconnexion jamais perdante, jugement favorable, joueur muet jamais touché, archive récupérable à la main |
| Objets perdus ou doublés | un seul fichier, écriture immédiate, test d'invariance sur suites tirées |
| Balluchon inaccessible | dernier appui, rive, repli au point d'arrivée ; test sur 50 seeds |
| Ennemis coincés, ridicules, dans un mur | grille du jalon 10, déjà éprouvée ; bloqué : il se défait ; série de captures |
| Un joueur « cultive » les Mal-dormants | éclats plafonnés, aucun objet précieux, aucun compteur |
| Vol jugé pénible | ≤ 8 unités, une fois par nuit, toujours récupérable, annulable en courant ou par une lumière |
| Chasse qui vide l'île | retour en 6 à 8 jours, troupeau d'accueil jamais vide, présents plus intéressants |
| Faux positifs de la garde du mouvement | seuils très larges, aucun dégât, traces légitimes rejouées, exemptions |
| Triche en *Sans retour* à plusieurs | coups décidés par le serveur ; chute déclarée par le client acceptée et **écrite** dans la documentation ; monde entre amis |
| Le jalon dérape | porte de décision à l'étape 7, coupure après la 9 |

---

## 12. Questions à trancher

**Tranché le 22 décembre 2026 : les choix ★ sont retenus**
(`docs/ordonnancement.md` §9).

Chaque recommandation ★ permet de construire sans attendre.

1. **Nom du mode le plus dur ?** (haute)
   ★ **« Sans retour »**. Autres : « Grand Voyage », « Dernier souffle ».
   « Hardcore » est un mot anglais, étranger au ton. La clé
   (`waystone:no_return`) ne dépend pas du nom affiché.
2. **Que devient un joueur dont le Passeur est perdu ?** (haute)
   ★ **La relève** : un nouveau Passeur, sans carnet ni outils ; bases, pierres
   et dernier balluchon restent. Autres : la relève sans balluchon (plus dur,
   même code) ; spectateur pour toujours dans ce monde (+0,75 j, une caméra qui
   suit les autres).
3. **Coût d'un évanouissement en *Aventure* ?** (haute)
   ★ **Le balluchon reste sur place, sans limite de temps, outils gardés.**
   Autres : rien (comme *Voyage*) ; il disparaît après trois jours (contraire
   au ton).
4. **Chasse : cochée d'office quelque part ?** (moyenne)
   ★ **Non, décochée partout**, conforme à « option activable ». Autre :
   cochée en *Sans retour*.
5. **Peut-on ajouter des rencontres à un monde existant ?** (moyenne)
   ★ **Oui, depuis le menu, avec confirmation ; jamais la perte définitive.**
   Autre : options figées à la création.
6. **Des armes ?** (moyenne)
   ★ **Non : outils et bourdon.** Autre : une vraie famille d'armes, qui
   demanderait un équilibrage et un équipement (après le jalon 11).
7. **Les Mal-dormants suivent-ils les pierres, ou toute la nuit de l'île ?**
   (haute)
   ★ **Les pierres endormies** : environ un cinquième du monde au début, moins à
   chaque pierre rallumée. Autre : partout la nuit, plus dur et sans lien avec
   l'histoire.
8. **L'île entièrement apaisée quand toutes les pierres brûlent ?** (basse)
   ★ **Oui.** Autre : quelques rencontres restent au large et dans les îlots.
9. **Se déconnecter à terre sauve la vie ?** (moyenne)
   ★ **Oui : évanouissement et balluchon, jamais une perte.** On ne sait pas
   distinguer une coupure d'un départ. Autre : perte à la déconnexion
   (injuste à la première coupure de réseau).
10. **Reprendre l'objet volé ou le balluchon d'un autre ?** (basse)
    ★ **Non : propriétaire seul.** Autre : permis aux amis (risque d'objets
    doublés, et porte ouverte au vol entre joueurs).
11. **Combat entre joueurs ?** (basse)
    ★ **Jamais**, dans aucun préréglage. Autre : option plus tard.
12. **Livrer en deux fois ?** (moyenne) — les mondes *Aventure* de 15 A restent
    « voleurs » jusqu'à ce que l'hôte choisisse les dangers (§4.3).
    ★ **Oui : 15 A (étapes 1 à 9 : options, balluchon, chasse, voleurs), puis
    15 B (Éteignoir, *Sans retour*).** On règle l'équilibrage des voleurs avant
    d'ajouter ce qui fait mal. Autre : tout d'un coup.
13. **Le nom « Mal-dormants » ?** (haute, avant l'étape 6)
    ★ **« Les Mal-dormants »** (« Là où une pierre dort mal, ses cailloux se
    relèvent. »). Le premier nom de travail, « Sans-lueur », a été écarté : trop
    proche de « Sans-éclat », nom français des personnages d'un jeu très connu. À
    éviter aussi : « les Ternes » ou « les Ternis ». Autres : « les Éteints », ou un nom
    choisi par l'utilisateur ; seuls les données, une constante et des textes
    changent, aucune clé. Même vérification, à faire à la main, pour « Grappillon »,
    « Éteignoir », « bourdon », « second souffle » et « à terre » : ce sont des mots
    courants, mais les deux derniers ensemble rappellent un jeu de tir ; autres mots
    possibles : « sursis » et « au sol ».

Ce jalon ne demande aucun service payant ni compte. Sons : jalon 12.

---

## 13. Règles à ajouter à `CLAUDE.md`

Au dernier commit ; **remplace** = modifie une règle existante.

- Préréglages : *Balade*, *Voyage*, *Aventure*, *Sans retour*. Toute clé
  nouvelle de `WorldRules` a sa valeur douce dans *Balade* **et** *Voyage*
  (`_test_no_preset_got_harsher`, jamais assoupli). Durcir *Aventure* ou *Sans
  retour* : clé nouvelle, et valeur douce écrite dans `overrides` des mondes
  déjà créés.
- Niveaux (`hostiles`, `fall_cost`) : listes ordonnées, valeur inconnue = la
  plus douce, comparaison par `WorldRules.is_harsher` seulement.
- `waystone:end` ne se choisit qu'à la création ; un invité donne son accord
  avant d'entrer (`accepts_end`, vérifié par le serveur).
- Toute perte de forces finit par `GameServer._after_loss`, et par elle seule ; elle
  ne retire rien (la chute l'a déjà fait dans `Body.on_sample`, un coup dans
  `Body.hurt`). Tout RPC d'action commence par `_can_act`. Tout moyen de quitter les
  lieux (H, passages) passe par `_leave_refusal`.
- « Une fois par nuit » se compte par `DayCycle.night_number` (d'aube à aube),
  jamais par `day_number`, qui change à minuit.
- Tant qu'un niveau n'est pas construit (`WS.HOSTILES_READY`), un monde créé écrit
  le niveau offert dans `overrides`.
- Dépôts (`core/stash.gd`) : dans le fichier du joueur, donc écrits avec
  l'inventaire ; jamais périmés, jamais perdus, propriétaire seul.
- Un Passeur perdu : archive dans `players/perdus/` (jamais à côté des
  joueurs), écrite depuis la mémoire, puis fichier du joueur, puis `memorial`. Le
  fichier reste complet (position, carnet neuf) et garde la preuve et tout champ
  inconnu. Une déconnexion ne perd jamais un Passeur ; « à terre » est écrit
  (`life.down`).
- `herds.json` : seulement les écarts à la seed ; illisible = chasse suspendue,
  rien réécrit ; écrit avant le joueur.
- **Remplace** « Le jour et la nuit ne changent aucune règle de jeu, sauf dormir » : le
  jour et la nuit ne changent une règle que par le sommeil (jalon 11) et par les
  rencontres, dans les mondes qui en ont.
- **Remplace** « frapper ne rapporte jamais rien » : vrai sans l'option Chasse.
- Mal-dormants (`server/danger_keeper.gd`) : naissent près des pierres
  **endormies** ; ne changent jamais un bloc ; jamais dans une base, une zone
  de pierre, sous un toit, près d'une lumière posée. Tirages par hachage. Même
  instantané et même message de coup que les bêtes ; le sens du drapeau réservé
  dépend de la famille de l'espèce ; plus aucun code d'activité libre. Nœud absent
  sans rencontres, ou si `bases.json` ou `waystones.json` est illisible.
- Garde du mouvement (`core/motion_guard.gd`) : active seulement avec
  rencontres ou coût ; corrige, ne punit pas. Tout nouveau moyen de transport
  s'y déclare (`exempt`).
- Ton : mots interdits testés ; ni sang, ni rouge, ni secousse, ni cri ; aucun
  combat entre joueurs.

---

## 14. Construire en parallèle

### 14.1 Fichiers partagés touchés

| Fichier | Ce que le jalon 15 y change | Étapes | Risque de conflit | Façon de faire |
|---|---|---|---|---|
| `core/constants.gd` | un bloc « Dangers » à la fin, `RULES_PRESETS` (2 préréglages, 3 clés), `DANGER_SALT`, `PROTOCOL_VERSION` | 1 à 11 | fort | bloc délimité ; version résolue à la fusion ; sel **16**, réservé par le socle commun (15 : `WIND_SALT` du 11 ; 17 : `FEATURE_SALT` du 14) |
| `core/blocks.gd`, `project.godot` | **rien** : aucun bloc ni touche nouvelle | — | nul | choix voulu : les ids 30 à 32 sont au jalon 11 (posés par le socle commun), les suivants libres |
| `core/world_rules.gd` | accesseurs, `is_harsher`, `summary` ; `option_refusal`, commun avec le jalon 11 (b2) | 1 | moyen (option de voyage du jalon 11) | ajouts en fin de section |
| `server/game_server.gd` | `_after_loss`, `_can_act` (une ligne par RPC), `_leave_refusal`, crochets | 1 à 11 | **fort** | logique dans `danger_keeper`, `stash`, `motion_guard` ; `_can_act` se branche dans `_admit` (socle commun) : plus une ligne par RPC, une seule fonction |
| `server/server_player.gd` | `stashes`, `life`, `renew` | 2, 3, 11 | moyen | `KNOWN_KEYS` : ajouter à la fin |
| `server/world_save.gd` | `herds.json`, `memorial`, archives ; les options passent par `server/world_shelf.gd` (`set_options`, étape 1) | 1, 5, 11 | moyen | fonctions nouvelles |
| `server/animal_keeper.gd` | ids partagés, abattage | 5, 7 | fort tant que le jalon 10 n'est pas fini | attendre |
| `scenes/game.gd` | 7 RPC de réception, retour au menu pour l'accord | 1 à 11 | moyen | un bloc « Dangers » ; chaque `receive_*` se déclare dans `core/game_link.gd` (socle commun) |
| `scenes/main.gd`, `main.tscn` | quatre cartes, options | 1 | moyen (jalons 13 et 14 : serveurs, packs) | cartes construites par code : la scène ne garde qu'un conteneur |
| `client/hud.gd` | aide, encoche, aide à terre | 2, 3, 9, 10 | fort (tous les jalons) | composants à part, une ligne d'ajout chacun |
| `client/map_view.gd` | marques des dépôts | 2 | faible | fonction de dessin à part |
| `content/waystone/carnet.json` | section `rencontres`, `text_when`, `hunt` | 5, 12 | moyen | sections entières ajoutées |
| `items.json`, `animals.json` | 5 objets, `keep`, champ `hunt` | 5, 10 | faible | clés ajoutées |
| `core/recipes.gd` | 3 recettes | 5, 10b | moyen | si l'étape 2 du jalon 14 est faite : dans `content/waystone/recipes.json` |
| `core/day_cycle.gd` | `night_number` | 6 | nul | fonction ajoutée |
| `tests/run_tests.gd` | une ligne d'appel, les tests figés du §2.6 | toutes | faible | ~55 tests dans `tests/dangers_tests.gd` |
| `tests/net_peer.gd`, `run_net_test.sh` | deux scénarios | 9, 11 | moyen | fonctions `_run_aventure_*` |
| `tools/screenshot.gd` | 18 captures | 1 à 12 | moyen | liste `DANGER_SHOTS` |
| `CLAUDE.md`, `docs/cadrage.md` | règles, §8 | 13 | moyen | un seul commit final |

### 14.2 Dépendances

| Dépend de | Pourquoi | Bloque |
|---|---|---|
| jalon 10, étapes 3 et 4 | `AnimalKeeper`, grille, instantané | 5, 7, 8, 9, 10 |
| jalon 10, étape 5 | objets hors blocs, recettes à poste | contenu complet du balluchon, 5, 10 |
| jalon 10, étape 6 | `request_hit_animal` | 5, 9, 10 |
| jalon 10, étape 7 | gibier et appétit | 5 |
| jalon 10, étape 9 | faits du carnet | 12 |
| jalon 10, étape 10 | outils (coup double) | 10 ; repli : main nue 1, bourdon 2 |

| Ne dépend pas de, mais se coordonne avec | Point à surveiller |
|---|---|
| jalon 11 (transports, équipement) | son plan prépare trois prises (`_leave_refusal`, le panneau des options, le drapeau lu selon la famille) ; tout le reste est à faire ici. Cavalier (10 blocs/s) : jamais fouillé, mais un Éteignoir peut le toucher ; il descend de sa bête à zéro ; compagnon : jamais abattu, gardé à la relève ; lanterne de poche : lumière **portée** ; lumières d'un radeau : ne comptent pas comme posées ; chez-soi à bord : `_send_home` garde son nom et appelle `_move_player_to`, leur point commun ; `_leave_refusal`, créée vide par le 11 (b1), se remplit ici (H, passage, voyage entre pierres), avec dix secondes d'immunité ; `keep` pour l'équipement ; drapeau « compagnon » : même bit que « te vise », lu selon la famille ; bourdon : visible en main |
| jalon 12 (sons) | souffle avant le coup, grattement du Grappillon ; jamais seul porteur de l'information ; jamais un cri |
| jalon 13 (serveur dédié) | `serveur.json` → `options` et la commande `options` sont prévus chez lui, avec `option_refusal` : ajouter nos clés (jamais `end` sur un monde existant) ; ses copies prennent tout le dossier du monde, donc `players/perdus/` et `herds.json` ; ses cadences (`WS.RPC_LIMITS`) exigent une ligne par RPC : ajouter relever, reprendre, pause, relève ; son défi d'identité relit la preuve : elle est gardée à la perte ; refus de fonder en fuyant : dans le serveur, avant la demande `waystone:base.create?` ; pas de pause en jeu |
| jalon 14 (packs) | son `PackCheck` ignore `hunt` et refuse `dangers.json` tant qu'on ne les y ajoute pas. ★ Ouvrir `hunt` (bornes : 2 à 6 coups, 3 objets, 8 unités) quand les deux jalons sont faits ; **laisser `dangers.json` fermé** : un pack reçu ne doit pas pouvoir rendre un monde plus dur. Son écran d'accord ferme la connexion, comme le nôtre : une seule fermeture et `Session.ask_then_rejoin` pour les deux, l'accord *Sans retour* d'abord, les packs ensuite (inutile de télécharger pour un monde qu'on refuse) |

Il peut passer avant 11, 12, 13 ou 14 : il n'attend que le jalon 10.

### 14.3 Faisable avant la fin du jalon 10

Fichiers **neufs et purs**, sans toucher un fichier partagé, écrits et testés
dans une branche à part (tests dans `tests/dangers_tests.gd`, lancé seul d'ici
la fusion) :

| Fichier | Étape | Remarque |
|---|---|---|
| `core/stash.gd` | 2 | travaille sur des dictionnaires « clé → nombre » : indépendant de l'`Inventory` |
| `core/motion_guard.gd` | 4 | l'appui lui est donné ; `Body.Support` existe déjà |
| `core/sight.gd` | 4 | lecture de bloc passée en paramètre (`Callable`) |
| `core/herd_losses.gd` | 5 | seulement les clés de troupeau, déjà figées (jalon 10, étape 1) |
| `core/dangers.gd`, `dangers.json` | 6 | même forme que `core/animals.gd`, déjà écrit |
| `core/danger_brain.gd`, `core/danger_spawn.gd` | 6 | entrées en valeurs simples |
| `client/dangers/danger_mesh.gd` (maillages purs) | 8 | à mettre d'accord avec `animal_mesh.gd` (jalon 10, étape 8) avant de l'intégrer |
| textes de `carnet.json`, en brouillon | 12 | fichier à part, versé plus tard |

Soit environ **4,5 jours de charge sur 24,75**. L'étape 1 (règles et menu) devient
possible une fois l'étape 7 du jalon 10 terminée (les règles n'y bougent plus).
**Rien d'autre** : les étapes 2 à 13 modifient des fichiers que le jalon 10 change.
Ne pas toucher aux fichiers partagés, ni lancer tests ou captures pendant ses mesures.

---

## Hors périmètre

Ennemis dans les grottes, en mer ou de jour ; donjons ; combat ou vol entre
joueurs ; armures, épées, arcs ; dégâts de faim. Et **jamais** : un ennemi qui casse
des blocs.

**À décider à ce jalon** : depuis le jalon 11, dormir fait passer la nuit quand tous les
présents dorment (`server/night_keeper.gd`). Dans un monde à rencontres, peut-on dormir une
nuit dangereuse, près d'une pierre endormie, ou pendant une rencontre ? Le lieu d'une réponse :
`NightKeeper.bed_of` (ce qui compte comme un lit où l'on dort).
