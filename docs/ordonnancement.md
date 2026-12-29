# Jalons 10 à 15 : dans quel ordre, et que peut-on faire en même temps ?

Écrit sur la copie figée du dépôt (jalon 10 aux étapes 1 et 2 sur 12) et sur les
plans des jalons 10 à 15. Rien n'a été lancé : ni jeu, ni tests, ni captures.

- « j » : l'unité de charge des plans. Elle compare les étapes entre elles ; ce
  n'est **pas** une durée réelle. Le dépôt figé n'a pas d'historique, donc la durée
  réelle d'une unité n'est pas mesurée.
- « Chantier » : une copie de travail Git, avec un constructeur dedans.
- « Socle commun » : une étape courte à faire juste après le jalon 10 (§4).
- Les numéros de protocole sont relatifs (« +1 »).

## 0. Réponse courte

**Non, pas tous en même temps.** Deux chantiers au plus.

1. Tous les jalons sauf le 12 réécrivent les deux mêmes fichiers du serveur et de la
   partie (`server/game_server.gd`, `scenes/game.gd`). Cinq versions différentes de
   ces fichiers coûtent plus cher à recoller qu'à écrire l'une après l'autre.
2. La machine a 4 cœurs. Les captures, les bancs de performance et le test réseau
   ont besoin qu'elle ne fasse rien d'autre. Un troisième chantier passe son temps à
   attendre son tour (§8 : il fait gagner **moins** que deux).
3. Les jalons 11, 13, 14 et 15 s'appuient sur des morceaux du jalon 10 qui
   n'existent pas encore.

**Ce qui marche** : une ligne « serveur et règles » (11, puis 13, puis 15) et, à côté,
une ligne « sons puis contenu » (12, puis 14).

**Gain réaliste : environ un quart de la charge** (129 unités restantes, jalon 10
compris, ramenées à 90-97), un tiers si tout se passe bien. Le jalon 15 ne gagne
rien à être découpé. Lancer un second chantier **avant** la fin du jalon 10 ne rapporte
que 2 à 3 % de plus et retarde un peu le jalon 10.

## 1. Charges et dépendances réelles

| Jalon | Charge | Attend vraiment | N'attend pas |
|---|---|---|---|
| 10 animaux, corps, combat | 20,5 (reste ≈ 16,5) | — | — |
| Socle commun | 1,5, **pris** sur 11 et 13 | la fin du 10 | — |
| 11 transports avancés | 27 (29,25 depuis que le 11b est détaillé ; les totaux gardent 27) | 10 (étapes 3 à 10 selon le lot), socle | 12, 13, 14, 15 |
| 12 ambiance sonore | 14,5 | étapes 1 à 6 : rien ; 7 : étape 7 du 10 ; 8 et 11 : fin du 10 | 11, 13, 14, 15 |
| 13 serveur dédié, mods serveur | 22 | 10, socle | 11, 12, 14, 15 (mais mieux après le 11) |
| 14 packs | 24,5 | 10 (étapes 5, 6, 8, 9), socle | 11, 12, 13, 15 (mais mieux après les blocs du 11) |
| 15 modes de jeu et dangers | 24,75 | 10, socle | 11, 12, 13, 14 |

Total après le jalon 10 : 112,75. Avec le reste du jalon 10 : 129,25.

« Mieux après » n'est pas une dépendance ; c'est du travail fait une fois au lieu de
deux :

- **13 après 11** : le tri des envois et les cadences couvrent d'un coup tous les
  transports, au lieu d'être repris.
- **14 (étapes 1 à 4) après les blocs et recettes du 11** (donc après 11c) :
  elles changent la façon de décrire un bloc et déplacent les recettes dans un fichier.
  Un bloc ajouté pendant ce temps dans l'autre chantier devra être réécrit.
- **15 après 13** : la garde réseau, les questions avant d'entrer et la configuration
  du serveur existent déjà. Mais le 15 peut passer juste après le socle si tu préfères
  jouer aux dangers plus tôt : cela ne casse rien.

### Ce qui n'attend pas la fin du jalon 10

| Jalon | Morceaux | Charge |
|---|---|---|
| 12 | étapes 1 à 6, 9 et 10, sauf la ligne `sound` de chaque bloc et les 2 clés de qualité | ≈ 9,5, plus 1,5 facultatif |
| 14 | étape 5 (vérification des packs) ; cases d'atlas, colis, tirage pur, exemple, guide | ≈ 6 |
| 13 | comparaison de l'île Mac / Linux (étape 1), adresse:port (2), fichiers purs (accès, cadences, copies, chargement des mods) | ≈ 7 |
| 15 | fichiers purs et données des ennemis | ≈ 4,5 |
| 11 | a0 (sauvegardes sûres), a1 (radeau de forme variable), vent ; e1 si la montgolfière est gardée | ≈ 3,75, plus 1,75 |

Cela fait environ 34 unités « possibles », étapes facultatives comprises. Ce chiffre
trompe : il faut quand même les essayer sur une machine que le jalon 10 occupe, et les
morceaux purs ne montrent rien au joueur avant d'être branchés.

## 2. Fichiers partagés

Fort : fonctions réécrites. Moyen : ajouts à plusieurs endroits. Léger : quelques
lignes. Vide : rien.

| Fichier | 10 | 11 | 12 | 13 | 14 | 15 |
|---|---|---|---|---|---|---|
| `server/game_server.gd` | fort | fort | | **très fort** | moyen | fort |
| `scenes/game.gd` | fort | moyen | léger | **très fort** | moyen | moyen |
| `core/constants.gd` | moyen | moyen | moyen | moyen | moyen | moyen |
| `core/blocks.gd` | moyen | moyen | une clé sur chaque ligne | | **fort** | |
| `world/block_library.gd` | moyen | moyen | | | **fort** | |
| `core/recipes.gd` | fort | moyen | | | **fort** (vers un fichier) | léger |
| `core/items.gd`, `items.json` | fort | moyen | | | moyen | léger |
| `core/animals.gd`, `animals.json` | fort | léger | léger | | moyen | léger |
| `server/animal_keeper.gd` | fort | moyen (11d) | | | | moyen |
| `server/vehicle_manager.gd` | | **fort** | | moyen | | |
| `server/server_player.gd` | fort | moyen | | moyen | | moyen |
| `server/world_save.gd` | léger | moyen | | moyen | moyen | moyen |
| `core/world_rules.gd` | moyen | léger | | | | **fort** |
| `server/world_shelf.gd`, `client/menu/world_card.gd` | | moyen (b2) | | | | léger |
| `world/world.gd` | | | léger | fort | | |
| `world/world_shape.gd` | | | | léger, si écart | fort (étape 10) | |
| `client/player.gd`, `block_interaction.gd` | fort | **fort** | léger | | | moyen |
| `client/hud.gd`, `bag_panel.gd` | fort | moyen | léger | | moyen | moyen |
| `client/avatar/` | moyen | fort | | | | moyen |
| `scenes/main.gd`, `main.tscn`, `core/session.gd` | léger | | moyen | fort | moyen | moyen |
| `project.godot` | une touche | | | version, journal | | |
| `tests/net_peer.gd`, `tools/run_net_test.sh` | fort | fort | léger | fort | moyen | fort |
| `tools/screenshot.gd`, `CLAUDE.md`, `docs/cadrage.md` | léger | léger | léger | léger | léger | léger |

Lecture : la colonne 12 est presque vide sur les fichiers du serveur, d'où sa place
idéale à côté d'un autre jalon. Les colonnes 13 et 15 se recouvrent presque ligne par
ligne. Les colonnes 13 et 14 se recouvrent peu **tant que** le 14 reste à ses étapes 1
à 5.

Pour réduire les conflits, chaque jalon met ses tests dans son propre fichier
(`tests/vehicle_tests.gd`, `sound_tests.gd`, `run_server_tests.gd`, `pack_tests.gd`,
`dangers_tests.gd`) et ses constantes dans un bloc à la fin de `constants.gd`.

## 3. Ce que plusieurs jalons partagent : une seule source

Les plans ont été corrigés pour renvoyer ici ou au plan cité.

### 3.1 Ids de blocs

| Ids | Qui | Quand |
|---|---|---|
| 0 à 26 | jeu actuel | fait |
| 27 à 29 | jalon 10 | fait |
| 30 `sail`, 31 `bunk`, 32 `passage_stone` | jalon 11 | **fait, en un seul commit du socle** ; 30 et 31 ouverts par le lot 11a, 32 par le lot 11b |
| 33 et plus | premier qui en a besoin | sur la branche principale seulement |
| 1024 à 4095 | packs (jalon 14) | table propre à chaque monde |

12, 13 et 15 n'ajoutent aucun bloc. Raison du commit unique : le jeu refuse d'ouvrir un
monde où un bloc connu a changé d'id. Deux chantiers qui prendraient chacun « le
prochain » rendraient leurs mondes illisibles l'un pour l'autre. Le jalon 10 a bien
fini à 29 : aucun décalage.

### 3.2 Sels du tirage au sort

Déjà pris : 1 à 6, 10 à 14, 7001, 7013, 9173, et 7201, 7207, 7211, 7213, 7219,
7229, 7237 (décor de l'aventure peinte : lucioles, filon peint d'avant les rochers veinés,
halte, oiseaux, grève, fond de la mer, poissons).
Réservés par le socle (fait) : `WIND_SALT` **15** (11), `DANGER_SALT` **16** (15),
`FEATURE_SALT` **17** (14). Ce dernier ne change plus jamais : il place des blocs dans des
mondes sauvegardés. `VEIN_SALT` **18** : les filons des pierres de chemin
(`world/vein_sites.gd`, décor calculé, aucun bloc posé). `GREAT_SALT` **19** : les
grandes créatures (`world/great_sites.gd`, aucun bloc posé) ; `SHOWN_SALT` **20** décale les coins du sol montré (relief sans cubes),
sans toucher un bloc ; `CURRENT_SALT` **21** : le courant qui emmène un radeau à la dérive
(`core/current.gd`), sans toucher un bloc. Prochain libre : 22. Un test vérifie que tous les sels sont différents.

« Filon » désigne désormais ces rochers veinés. Les filons de minerai des packs du jalon 14
(`docs/plan_jalon14.md`) s'appelleront **gisements** à l'écran et dans leurs textes.

### 3.3 L'entrée dans un monde

Le nœud `Game/Welcome` porte quatre messages et n'en gagne jamais d'autre ; les jalons
n'ajoutent que des **champs** dans les dictionnaires.

| Message | Champs du 13 | du 14 | du 15 |
|---|---|---|---|
| `receive_hello` | `game_version`, `server_name`, `access`, `nonce`, `need_proof` | `packs`, `need_packs`, `pack_blocks`, `content_hash` | `rules` |
| `request_join` | `invite`, `password_answer`, `answer`, `proof` | `content_hash` | `accepts_end` |

Ordre des contrôles du serveur (source : plan du 13, §4.9) : version, bannissement,
place libre, liste ou code ou mot de passe, accord *Sans retour*, identité, packs. Un
code d'invitation est **réservé** à la première demande et **consommé** à l'entrée réelle.

Questions au joueur, connexion fermée, par la seule fonction `Session.ask_then_rejoin`
et en **une seule** fermeture : monde connu ailleurs (13), *Sans retour* (15), packs à
télécharger (14).

### 3.4 Options d'un monde et configuration

- Un dictionnaire `options` (clé de règle → valeur), une table et un contrôle
  (`WorldRules.OPTIONS`, `option_refusal`, `with_options`), une page
  (`client/menu/world_options.gd`). Créés par le premier de 11 (b2.1) ou 15 (étape 1).
- Deux moments, deux écritures. **Monde fermé** : `WorldShelf.set_options`, sous la prise du monde,
  créée par le 11 (b2.1). **À la création** : le 11 n'en a pas besoin ; le 15 (ou l'étape
  « grandes créatures ») ajoute le chemin, qui passe par les mêmes contrôle et résultat.
- `serveur.json` est décrit **seulement** au plan du 13 (§4.4) ; `options` y passe par le
  même contrôle ; le 14 ajoute `packs`.

### 3.5 Constantes, fonctions, événements

| Chose | Valeur ou rôle | Créée par | Employée par |
|---|---|---|---|
| `WS.VEHICLE_IDLE_RESEND` | 5 s ; un arrêt part tout de suite | 11 (a3) ou 13 (étape 9) | 11, 13 |
| `WS.ARRIVAL_IDLE_TIMEOUT` | 20 s sans rien demander pendant l'arrivée | 13 (étapes 8 et 9) ou 14 (étape 9) | 13, 14 |
| `GameServer._admit(nom)` | première ligne de chaque `request_*` et de `report_position` | **socle** | cadences (13), à terre (15) |
| `GameLink` | tous les `receive_*`, déclarés une fois | **socle** | tous |
| `_move_player_to` | tout déplacement décidé par le serveur | 11 (b1.2) | 11, 15 |
| `Standing` | où se tenir debout sans traverser un mur : lits, H, passages | 11 (b1.2) | 11, 15 |
| `_leave_refusal(p)` | peut-on partir par H, passage, voyage ? | 11 (b1.2), vide | 15 la remplit |
| `Recipes.NEEDS` | liste fermée des conditions de recette | 11 (b1.4) | 11, 14 |
| `WorldShapeExtras` | le seul paramètre de plus de `WorldShape` | premier de 13 ou 14 | 13, 14 |
| `waystone:block.break?`, `waystone:block.place?` | à terre et à bord (`vehicle` et `cell` en plus) | 13 (étape 5) | 11, 13 |
| `block_replaced` | émis avant `block_changed` | 12 (étape 4) | 12, gardé par le 13 |
| Canaux réseau | 0 jeu, 1 bêtes, 2 packs | 10, 14 | — |
| Plafond de joueurs | 8 = référence des budgets ; 16 = à prouver au banc du 13 (étape 12) | — | tous |

### 3.6 Réglages de données : qui les ajoute

- `items.json` : `hold`, `use`, `wear` (11) ; `keep` (15) ; `icon.image` (14).
- `animals.json` : `mount` (11) ; `voice` (12) ; `hunt` (15).
- `Blocks.DEFS` : `aboard`, `sail`, `clear_above` (11) ; `sound`, `hum` (12).
- Dans un pack v1, tous sont ignorés avec un avertissement, sauf `sound` et `icon.image`
  (liste : plan du 14, §4.7).

## 4. Le socle commun (1,5, juste après le jalon 10)

**Terminé** (S1 à S4). Fait **seul**, aucun autre chantier ne touchant le serveur ni la
partie.

| # | Contenu | Protocole | Charge | Prise sur |
|---|---|---|---|---|
| S1 | L'accueil seul sur son nœud `Game/Welcome` | +1 | 0,5 | 13, étape 6 |
| S2 | `core/game_link.gd` : les messages du serveur déclarés une seule fois | = | 0,5 | 13, étape 3 |
| S3 | Les trois blocs du 11 et les trois sels, en un commit | +1 | 0,25 | 11, a3 |
| S4 | `_admit`, première ligne commune de chaque demande | = | 0,25 | 13, étape 8 |

Pourquoi maintenant : Godot numérote les messages d'un nœud par ordre alphabétique.
Chaque message ajouté peut décaler ceux de l'accueil, et deux versions différentes du
jeu ne savent alors plus se dire « versions différentes ». Les jalons 11, 13, 14 et 15
en ajoutent environ 35. Plus on attend, plus le déplacement est gros.

**Vérifié avant S2** (Godot 4.8) : un script qui hérite de `GameLink` et redéfinit une
fonction sans répéter `@rpc` garde bien son réglage réseau. Une annotation répétée
l'emporterait sans rien dire : un test la refuse.

## 5. En même temps ou non

| Paire | Verdict | Raison concrète |
|---|---|---|
| **12 (1 à 6) et le reste du 10** | possible, gain faible | aucun fichier du serveur ; mais les mesures du 10 veulent la machine seule |
| **12 et 11a / 11b** | **bon** | 4 à 6 lignes communes dans `scenes/game.gd`, une dans `block_interaction.gd` |
| **14 (étape 5 et morceaux purs) et 11 ou 13** | **bon** | fichiers nouveaux |
| **14 (étapes 1 à 4) et 13** | **bon** | le 13 ne touche ni blocs, ni recettes, ni atlas |
| 14 (étapes 1 à 4) et 11 | non avant la fin de 11c, oui ensuite | même table de blocs, mêmes recettes, même atlas ; 11d n'y touche pas, 11e n'ajoute qu'une recette |
| 14 (étapes 6 à 9) et 13 (étapes 6 à 9) | **non** | même entrée dans un monde, même envoi en morceaux, même sauvegarde |
| 14 (étapes 6 à 9) et 15 | possible, une fusion à la fois | se croisent sur l'entrée dans un monde, le menu et `game_server.gd`, surtout aux étapes 1 et 11 du 15 : les décaler |
| 14 (étape 10) et 15 | acceptable | relief d'un côté, règles de l'autre ; le 14 touche peu le serveur à ce moment |
| 13 et 11 | non | envois des véhicules, `game_server.gd`, test réseau |
| 13 et 15 | **non** | presque les mêmes fichiers, et tous deux règlent ce qu'un joueur a le droit de faire |
| 11 et 15 | non | mouvement du joueur, main, barre, retour à la base, bêtes |
| 11a et 11b | possible, gain faible | même serveur, mêmes recettes ; à garder si un chantier est libre |
| 11c et 11d | non | `player.gd` et l'avatar réécrits par les deux |
| Deux étapes du 15 | **non** | chaque étape s'appuie sur la précédente |

**Ce que rapporte le découpage d'un jalon à lui seul** (calcul du §8) : 12 ≈ 25 %,
13 ≈ 20 % (grâce à ses fichiers purs seulement), 14 et 11 ≈ 15 %, **15 : rien**. C'est
en mettant côte à côte deux jalons **différents** qu'on gagne.

## 6. Fusionner sans casse

1. **Étape par étape**, jamais un jalon entier. Avant de fusionner : reprendre la
   branche principale dans la copie, relancer les tests là, puis fusionner.
2. **Ordre** : l'étape qui touche le serveur passe d'abord, l'autre s'adapte. Jamais deux
   fusions à la suite sans les tests entre elles.
3. **Protocole** : `WS.PROTOCOL_VERSION` = valeur de la branche principale **+ 1**, écrite
   dans le commit de fusion. Une branche n'écrit jamais son numéro à l'avance. Repère :
   le jalon 10 finit à 29 (28 sans son étape 11 facultative) ; ensuite +2 (socle), +12
   (11), 0 (12), +3 (13), +4 (14), +11 (15).
4. **Ids de blocs et sels** : seulement sur la branche principale (§3.1, §3.2). Un monde
   d'essai né dans une branche se jette.
5. **Fichiers communs** (`CLAUDE.md`, `docs/cadrage.md`, `docs/`) : écrits dans l'étape de
   documentation du jalon, sur la branche principale, pas dans la branche.

### Tests après chaque fusion

| Toujours | En plus, si l'étape touche… |
|---|---|
| `tools/run_tests.sh` | les bêtes : banc du jalon 10 |
| `tools/run_net_test.sh` (deux scénarios) | les véhicules : `vehicle_bench.gd` |
| lancement d'un monde **créé avant** la fusion | le rendu ou l'atlas : `tools/mesh_cost.gd`, puis les captures concernées (`--only=`) |
| | le son : le banc du 12 et l'essai avec le pilote muet |
| | l'entrée ou les cadences : `tests/net_abuse.gd` et le test du serveur sans joueur (13) |
| | les règles : un monde *Balade* et un *Voyage* existants gardent leurs règles |

À la fin de chaque jalon : toute la série de captures, une fois, machine libre.

## 7. La machine : 4 cœurs, une seule file

- **Un seul verrou pour tout ce qui lance Godot**, partagé par les copies :
  `flock <dossier commun>/godot.lock tools/run_tests.sh`, de même pour le test réseau,
  les captures et les bancs. Sans lui, un banc de l'un mesure le travail de l'autre.
- **Mesures et captures** : seules. Aucune compilation, aucun import, aucun test à côté.
- **Test réseau** : port fixe (24699) et délais courts. Deux à la fois échouent, même
  dans deux copies.
- **Tests simples** : deux séries à la fois se partagent les mêmes profils et mondes
  d'essai dans `user://`, un dossier commun à toutes les copies. Le verrou suffit ; pour
  plus de sûreté, un `XDG_DATA_HOME` par copie (Linux).
- **Nouvelle copie de travail** : `addons/zylann.voxel/` n'est pas versionné, le fournir ;
  `.godot/` se refait au premier lancement, à compter une fois par copie.
- **Priorité** : le jalon 10 d'abord, puis la ligne « serveur », puis l'autre.
- Certaines vérifications ne se font pas ici : l'île sur Mac (13, étape 1), l'écoute des
  sons (12), le rendu sur une vraie carte graphique.

## 8. Calendrier recommandé et gain

### 8.1 Ordre

| Phase | Ligne A : serveur et règles | Ligne B : sons et contenu |
|---|---|---|
| 0 | fin du jalon 10 | au choix : 12 étapes 1 à 6, **sans** passer devant le 10 |
| 1 | **socle commun**, seul | rien qui touche le serveur |
| 2 | 11a, puis 11b | fin du 12 |
| 3 | 11c | 14 : étape 5 et morceaux purs |
| 4 | 11d, puis 11e | 14 : étapes 1 à 4 (les blocs et recettes du 11 sont alors fixés, sauf une recette de 11e) |
| 5 | 13 | fichiers purs du 13, puis données du 15 ; les étapes 6 à 9 du 14 attendent celles du 13 |
| 6 | 15, première moitié (sans ce qui tue) | 14 : étapes 6 à 9, une fusion à la fois |
| 7 | 15, seconde moitié | 14 : étapes 10 à 12 |

Le jeu reste jouable et livrable à la fin de chaque ligne du tableau.

Le socle, le 15 et l'entrée des packs sont les trois moments où il vaut mieux ralentir la
ligne B que la faire se battre avec la ligne A.

### 8.2 Le calcul

Petit programme d'ordonnancement (non versionné) : charges des plans,
dépendances du §1, fichiers du §2 réservés à un chantier à la fois, une seule machine.
**Deux hypothèses, non mesurées** : la part de chaque étape qui occupe la machine seule,
et le surcoût pour recoller (10 % à deux, 20 % à trois, 30 % à quatre).

Fin de tout, en unités, jalon 10 compris (à la suite : 129) :

| Part machine | 2 chantiers | 3 chantiers | 4 chantiers | 2, mais seulement après le jalon 10 |
|---|---|---|---|---|
| 25 % | 82 (−37 %) | 83 (−36 %) | 87 (−33 %) | 84 (−35 %) |
| 40 % | 85 (−35 %) | 90 (−30 %) | 96 (−26 %) | 87 (−32 %) |
| 55 % | 92 (−29 %) | 102 (−21 %) | 109 (−16 %) | 95 (−26 %) |

Deux chantiers, part machine 40 %, si recoller coûte plus cher que prévu : 20 % de
surcoût → −29 % ; 30 % → −26 %.

Ce que cela dit :

- **Deux chantiers font aussi bien ou mieux que trois**, dans tous les cas.
- **Commencer avant la fin du jalon 10** gagne 2 à 3 points, et la fin du jalon 10
  recule (de 16,5 à 18-22 unités) si l'autre chantier lance aussi le jeu.
- Le calcul est **optimiste** : il ne compte ni une étape refaite, ni une porte de
  décision qui échoue (12 étape 1, 14 étape 3, 15 étape 7), ni l'attente d'une réponse
  ou d'une écoute. Je retiens donc **un quart**, et pas plus d'un tiers.
- En temps réel, je ne peux pas chiffrer : aucune durée réelle n'a été relevée.

### 8.3 Par jalon, honnêtement

| Jalon | Le parallèle aide-t-il ? |
|---|---|
| 10 | Non : il est en cours, d'un seul tenant, et ses mesures veulent la machine. |
| 11 | Peu. Il est la colonne de la ligne A. Seuls a0, a1 et e1 se détachent. |
| 12 | **Oui.** Il tient presque entièrement à côté d'un autre. |
| 13 | Très peu une fois ses fichiers purs écrits : ses étapes 3 à 9 bloquent tout le monde. |
| 14 | **Oui pour les étapes 1 à 5 et 10**, non pour 6 à 9. |
| 15 | Non : il ne se découpe pas. Il gagne seulement d'avoir le 14 à côté de lui. |

### 8.4 Autres ordres possibles

- **Les dangers plus tôt** : 10, socle, 15, puis 11 et 13. Même charge à peu près. Prix : la
  garde du mouvement, réglée sur la marche et le radeau, est à reprendre pour la monture
  et la montgolfière ; les questions avant d'entrer sont créées par le 15.
- **Un serveur ouvert en permanence plus tôt** : 10, socle, 13, puis 11 et 15. Prix : chaque
  nouveau transport ajoute ses lignes à la table des cadences.
- **Tout à la suite** : le plus simple et le plus sûr. 129 unités au lieu de
  90 à 97.

## 9. Questions à l'utilisateur (réglées)

Tous les plans ont un choix par défaut (★) : on peut construire sans réponse. Ces six-là
changent vraiment le résultat ou l'ordre.

**Tranché le 22 décembre 2026 : les six choix ★ sont retenus.** L'ordre du §8 s'applique
donc tel quel : socle commun, puis la ligne 11, 13, 15 et, à côté, la ligne 12, 14.

1. **(12) D'où viennent les sons ?** ★ Fabriqués par le jeu, gratuit, et tu écoutes deux
   courtes séries d'extraits. Autres : sons libres trouvés en ligne ; service payant.
2. **(13) Où tournera le serveur toujours allumé ?** ★ Une machine Linux déjà à toi,
   gratuit. Autres : une machine louée ; pas besoin de serveur permanent pour l'instant,
   le 13 passe alors après le 15.
3. **(15) Dans le mode le plus dur, que se passe-t-il quand on perd son personnage ?**
   ★ On recommence avec un nouveau personnage dans le même monde. Autres : pareil mais en
   perdant aussi ses affaires ; on ne fait plus que regarder.
4. **(15) Quels noms ?** ★ « Sans retour » pour le mode et « les Mal-dormants » pour les
   créatures (le premier nom de travail ressemblait trop à celui d'un jeu connu).
5. **(11) Sur terre et dans les airs ?** ★ Une bête à monter, puis la montgolfière en
   dernier. Autres : sans montgolfière (4 unités de moins) ; un chariot à la place.
6. **(15) Les dangers avant ou après le serveur et les packs ?** ★ Après. Autre : juste
   après le jalon 10.

La question des packs qui ajoutent arbres et filons (14) reste au choix ★ de son plan :
dernière étape, reportable sans rien casser.

## 10. Contradictions réglées dans les plans

| Sujet | Avant | Maintenant | Plans changés |
|---|---|---|---|
| Sel du tirage | 11, 14 et 15 visaient tous 15 | 15, 16, 17 réservés | 11, 14, 15 |
| Accueil et `GameLink` | dans le 13, alors que le 11 en a besoin avant | socle commun | 11, 13, 14, 15 |
| Ids des trois blocs du 11 | « début de a2 », ordre libre | 30, 31, 32, dans le socle | 11, 12, 14, 15 |
| Rappel des véhicules à l'arrêt | le 13 citait 2 s pour le 11 et avait sa propre constante de radeau | 5 s, une constante | 11, 13 |
| Bâtir à bord, vu des mods | deux événements à part | les mêmes qu'à terre | 11, 13 |
| Options d'un monde | 11 et 15 avaient chacun leur chemin ; le 13 n'en lisait pas | un chemin, un panneau, un contrôle | 11, 13, 15 |
| Écran d'accord | le 15 croyait que le 14 gardait la connexion ouverte | fermée partout, une fois, ordre fixé | 13, 14, 15 |
| Code d'invitation | brûlé à l'acceptation ou à la seconde demande | réservé, puis consommé à l'entrée réelle | 13, 14 |
| Ordre des contrôles d'entrée | incomplet sans 14 ni 15 | sept contrôles, au plan du 13 | 13, 14, 15 |
| Condition d'une recette | créée par le 11, inconnue du 14 | liste fermée commune | 11, 14 |
| Départ refusé après un coup | le 15 l'imposait, le 11 l'ignorait | `_leave_refusal`, vide dans le 11 | 11, 15 |
| Drapeau « compagnon » et « te vise » | même bit, sens non dit dans le 11 | famille lue d'abord | 11 |
| Cadences et « à terre » | deux contrôles en tête des mêmes demandes | une entrée commune | 11, 13, 15 |
| Délai d'arrivée | deux constantes de 20 s | une | 13, 14 |
| Paramètre de `WorldShape` | deux paramètres différents | un objet | 13, 14 |
| Réglages du 11, 12, 15 dans un pack | en partie dits « lus tels quels » | ignorés, liste écrite | 14 |
| 8 ou 16 joueurs | budgets à 8, serveur à 16 | 8 = référence, 16 à prouver | 11, 12, 13 |
| `world.gd`, `project.godot` | le 13 disait « aucun conflit connu », ou citait trois jalons à tort | jalon 12 ; jalon 10 seulement | 13 |
| Sens de « j » | « une journée » dans le 14 | unité de charge | 14 |

Les totaux des plans n'ont pas changé : les étapes allégées disent « plus … au socle ».
