# Jalon 13 « Serveur dédié et mods serveur » : plan de construction

But du jalon (cadrage §7 et §8, `docs/but_personnage_mods.md` option 2 ★ des
mods) : un monde Waystone peut vivre **sans que personne ne joue dessus**, sur
une machine Linux sans écran. Des amis, puis des inconnus invités, y entrent
quand ils veulent. Celui qui l'héberge l'administre depuis un terminal et peut
y ajouter ses **règles douces** avec des mods qui ne tournent que chez lui.

Décisions déjà prises, que ce plan respecte :
- serveur autoritaire, solo compris (rien ne change pour le solo) ;
- mods serveur en GDScript, **installés par l'hôte seul**, avec un
  avertissement clair, **jamais envoyés aux joueurs** ;
- petite interface stable et versionnée ; les commandes d'administration sont
  écrites avec elle, ce qui la teste ; la protection des bases est le premier
  utilisateur du bus d'événements ;
- pas de contenu nouveau (blocs, objets, sons) dans ce jalon : c'est le
  jalon 14 (packs).

Ce que plusieurs jalons partagent (accueil, `GameLink`, sels, options du monde,
questions avant d'entrer, constantes communes) est tenu dans `ordonnancement.md`
(§3 et §4) ; ce plan reste la seule description de `serveur.json`, de l'ordre des
contrôles d'entrée et du bus d'événements.

Conventions de ce document :
- écrit sur la copie figée du dépôt (jalon 10 aux étapes 1 et 2 sur 12), en
  considérant `docs/plan_jalon10.md` comme construit ;
- les numéros de protocole sont **relatifs** (« +1 ») : on part de la valeur
  de `WS.PROTOCOL_VERSION` au moment du commit ;
- « à vérifier (étape 1) » : le point vient de la documentation ou du
  raisonnement et n'a pas été exécuté. Aucun Godot, test ni banc n'a été lancé
  pour écrire ce plan : **tous les chiffres de coût sont des estimations** ;
- une durée en « j » est la même unité que dans `plan_jalon10.md` §18, à
  recaler sur le rythme réel constaté au jalon 10.

## 1. But, et ce que vivent les gens
### 1.1 En solo
Rien ne change : ni menu, ni règle, ni sauvegarde. Les cadences (§4.12) ne
s'appliquent pas au joueur local (peer 1).

### 1.2 Chez un ami qui héberge depuis le jeu (« Héberger »)
Rien ne change à l'usage. En plus, sans rien régler :
- on peut écrire `adresse:port` dans « Rejoindre » (aujourd'hui le port est
  toujours 24680) ;
- la partie résiste à un paquet abîmé, à une connexion muette et à un client
  trop bavard ;
- le personnage est protégé contre le vol d'identité (§4.10).

### 1.3 Sur un serveur dédié
1. L'hôte donne une adresse (`jeu.exemple.fr` ou `203.0.113.7:24680`) et un
   **code d'invitation** à usage unique.
2. Le joueur met l'adresse, son pseudo et le code dans « Rejoindre ». Il est
   inscrit pour toujours ; le code ne sert plus à personne. Les fois
   suivantes, il n'écrit plus le code.
3. Il joue comme chez un ami. Personne n'a besoin d'être là : ses bases, son
   radeau et son carnet l'attendent.
4. **Quand le serveur est vide, le temps s'arrête** : on ne rate ni jours ni
   nuits, et personne ne trouve « Jour 214 » en revenant de vacances.
5. Avant un arrêt, un message prévient : « Le serveur s'arrête dans 60 s
   (mise à jour). Tout est sauvegardé. »
6. Refusé, il sait pourquoi, en une phrase : serveur plein, pas inscrit, code
   déjà utilisé, version différente, écarté jusqu'au…

### 1.4 Pour celui qui héberge
- Il dépose un dossier sur sa machine Linux, remplit `serveur.json`, démarre
  le service. `waystone-ctl etat` répond « 3 joueurs, 41 jours, dernière
  copie il y a 2 h ».
- Il apporte un monde existant en copiant son dossier de sauvegarde.
- Il ajoute un mod (un dossier), l'active dans la configuration, redémarre.
- Il met à jour avec une procédure de quatre commandes, qui fait une copie
  avant de toucher à quoi que ce soit.

## 2. Ce que j'ai vérifié
### 2.1 Ce qui aide déjà
| Constat | Où |
|---|---|
| Le serveur ne suppose **pas** de joueur 1 : tout boucle sur `players`. Les cas `SERVER_PEER_ID` sont des exceptions pour l'hôte joueur | `server/game_server.gd:201`, `:230`, `:269`, `:456`, `:1203`, `:1341`, `:1347` |
| Le serveur lit le monde **sans voxel chargé** : `get_block` prend le voxel s'il est chargé, sinon les modifications, sinon `shape.block_at` | `world/world.gd:76` |
| `GameServer` ne connaît la partie que par `@export var game: Node` et n'y appelle **que** des RPC `receive_*` | `server/game_server.gd:48` |
| Un seul endroit construit le chemin des sauvegardes | `server/world_save.gd:73` (`world_dir`) |
| `receive_join_refused(reason)` ramène au menu avec la raison, **à tout moment** : sert aussi à expulser et à annoncer l'arrêt, sans nouveau RPC | `scenes/game.gd:258` |
| Une partie complète tourne déjà en `--headless` avec Voxel Tools (hôte et client du test réseau) | `tests/net_peer.gd`, `tools/run_net_test.sh` |
| Les bêtes (jalon 10) sont simulées sans voxel ni collision, envoyées par zone (rayon 112) | `docs/plan_jalon10.md` §2.2, §2.4 |
| `receive_message` affiche dans un `Label` : pas de balises interprétées | `client/hud.gd:297` |
| Sauvegardes écrites en `.tmp` puis renommées ; champs inconnus gardés | `server/world_save.gd:452`, `KNOWN_KEYS` |

### 2.2 Ce qui bloque un serveur sans joueur
| Constat | Où |
|---|---|
| La scène de partie crée ciel, rayons, aurore, interface, puis **se connecte à elle-même** (`request_hello.rpc_id(1)`) : un joueur local entre toujours | `scenes/game.gd:100` à `:130` |
| `World.setup` crée générateur, mailleur, bibliothèque de blocs et collisions | `world/world.gd:20` |
| Hors voxel chargé, chaque bloc changé reste 30 s dans `_pending`, relu à chaque image | `world/world.gd:89`, `:104`, `PENDING_EDIT_TIMEOUT` |
| La sauvegarde à la fermeture dépend de `NOTIFICATION_WM_CLOSE_REQUEST`, qui vient d'une fenêtre | `scenes/game.gd:161` |
| L'heure avance même sans joueur | `server/game_server.gd:481` |
| `start` se lance avec le nom du monde lu dans `Session` ; chemins en `user://` | `scenes/game.gd:119`, `core/constants.gd:1916` |
| Aucun `export_presets.cfg` ; `content/**/*.json` hors de l'export par défaut | racine, `README.md` « Points d'attention » |

### 2.3 Ce qu'un inconnu peut faire aujourd'hui
| Abus | Pourquoi | Où |
|---|---|---|
| **Remplir le serveur avec 8 connexions muettes** | `create_server(port, MAX_PLAYERS)` compte les connexions, pas les joueurs ; aucun délai pour demander à entrer (`_on_peer_connected` n'écrit qu'une ligne) | `core/session.gd:257`, `server/game_server.gd:163` |
| **Figer le serveur avec un gros paquet** | ENet accepte 32 Mio par paquet ; Godot décode les arguments **avant** notre code | §2.4 |
| Créer des milliers de fichiers joueurs | un fichier dès l'entrée, un pseudo nouveau par connexion | `server/game_server.gd:294` (`_add_player`) |
| Écrire sur le disque en boucle | poser et retirer un totem (illimité) écrit chunks et `bases.json` à chaque fois | `server/game_server.gd:644`, `:661` |
| Faire calculer le serveur en boucle | retour à la base (jusqu'à 343 places × 3 lectures), rappel du radeau (126 lectures), artisanat : aucune cadence | `server/game_server.gd:1011`, `:1165`, `server/vehicle_manager.gd:70` |
| Casser plus vite que la main | la cadence n'existe que chez le client | `client/block_interaction.gd:169` |
| Écrire n'importe quoi dans le journal | le pseudo **brut** est imprimé au refus | `server/game_server.gd:199` |
| Coût d'un pseudo géant | `split` avant de vérifier la longueur | `core/nickname.gd:11` |
| **Voler un personnage** | la preuve `sha256(jeton:uid)` est fixe, envoyée en clair, donc rejouable ; et l'`uid` est donné à quiconque dit bonjour : un faux serveur peut annoncer l'`uid` d'un autre monde et récolter la preuve valable là-bas | `core/player_token.gd:21`, `server/game_server.gd:177`, `scenes/game.gd:136` |

Seuls `request_emote` et `request_journal` ont une cadence.

### 2.4 Le moteur (source de Godot, étiquette `4.8-stable`, lue)
| Constat | Fichier du moteur |
|---|---|
| **SIGTERM n'est pas intercepté** (aucun gestionnaire sous Linux) ; SIGINT ne l'est que si le débogueur est actif. `systemctl stop`, `docker stop` et Ctrl+C **tuent sans sauvegarder** | `drivers/unix/os_unix.cpp`, `platform/linuxbsd/*` |
| L'export « serveur dédié » (`dedicated_server`) force affichage et son nuls | `main/main.cpp:2281` |
| `user://` suit `XDG_DATA_HOME` s'il est absolu | `platform/linuxbsd/os_linuxbsd.cpp:906` |
| `Engine.max_fps` endort la boucle, aussi sans affichage | `core/os/os.cpp:706` |
| Taille maximale d'un paquet reçu : 32 Mio, **aucun réglage exposé** par Godot | `thirdparty/enet/host.c:104` |
| Le décodage des arguments (`decode_and_decompress_variants`) précède l'appel | `modules/multiplayer/scene_rpc_interface.cpp` |
| `server_relay` vaut `true` : un client peut faire **relayer** des paquets aux autres par le serveur | `modules/multiplayer/scene_multiplayer.cpp`, `SYS_COMMAND_RELAY` |
| Un paquet mal formé écrit une ligne `ERROR:` : le journal peut être noyé | idem |
| `MultiplayerPeerExtension` est prévu pour GDScript (`_get_packet_script`, `_put_packet_script`) | `doc/classes/MultiplayerPeerExtension.xml` |
| Les annotations `@rpc` d'un script de base sont **héritées** ; les ids viennent des noms triés, donc les deux côtés doivent déclarer le même ensemble | `modules/gdscript/gdscript_compiler.cpp:2840`, `scene_rpc_interface.cpp` |
| **Un RPC ajouté décale l'id de tous ceux qui le suivent dans l'alphabet.** `request_eat` et `receive_animals_state` (jalon 10), huit `request_*` du jalon 11 passent avant `request_hello` ou `receive_hello` : entre deux versions, le refus « version différente » n'arrive **jamais** ; le joueur attend 15 s et lit « L'hôte ne répond pas (version du jeu différente ?) » | `scene_rpc_interface.cpp:82` (`names.sort_custom`, id = rang) ; `scenes/game.gd`, `_on_join_timeout` |
| **Les erreurs de GDScript ne sont détectées que dans l'éditeur et le gabarit `template_debug`.** En `template_release`, un appel raté n'écrit rien et la fonction **continue** ; appeler une méthode sur un objet absent peut planter | `modules/gdscript/gdscript_vm.cpp` (tout est sous `DEBUG_ENABLED`) |
| L'écriture d'un fichier va jusqu'au système (`fflush`), pas jusqu'au disque (pas de `fsync`) | `drivers/unix/file_access_unix.cpp:331` |
| `UDSServer` et `StreamPeerUDS` (socket Unix) existent ; pas sous Windows | `doc/classes/UDSServer.xml` |
| `Crypto.hmac_digest`, `Crypto.constant_time_compare`, `ZIPPacker`, `OS.add_logger` existent | sources correspondantes |
| Processeur **SSE4.2** exigé sur x86_64 | `platform/linuxbsd/godot_linuxbsd.cpp` |
| Le filtre d'export `content/*.json` couvre les sous-dossiers (`matchn`) | `editor/export/editor_export_platform.cpp:505` |

### 2.5 Voxel Tools
- Les binaires Linux x86_64 `editor` et `template_debug` ont déjà été compilés
  pour ce projet ; **pas** `template_release`, ni ARM. La documentation du
  greffon prévient que toutes les combinaisons ne sont pas fournies. Cela
  tombe bien : le serveur se livre en `template_debug` (§4.15).
- `World extends VoxelTerrain` : le greffon reste nécessaire pour ouvrir la
  scène, même si le serveur n'affiche ni ne maille rien.

### 2.6 Ce qui n'est pas vérifié, et compte
1. **Le relief est-il identique sur Mac ARM et Linux x86_64 ?** Le bruit est
   en virgule flottante. `README.md:203` le dit : « pas encore vérifié sur un
   vrai couple Mac / PC ». Avec un serveur Linux et des joueurs sur Mac, c'est
   **le premier risque du jalon** : un écart d'un bloc, et le joueur voit un
   sol que le serveur ne voit pas. L'empreinte envoyée à l'arrivée ne regarde
   que 2 304 colonnes sur 4,2 millions : des écarts rares lui échappent.
   D'où l'étape 1 et sa porte de décision.
2. Le coût réel d'un `block_at` et la mémoire d'un serveur sans affichage.
3. Le chargement d'un script `.gd` placé **hors** de `res://` dans un jeu
   exporté.

## 3. Approches comparées, et choix
### 3.1 Faire tourner le serveur sans joueur

| | A. Même scène, sans joueur local | **B. Scène serveur à part, mêmes chemins ★** | C. Serveur sans Voxel Tools |
|---|---|---|---|
| Idée | `game.tscn` partout, avec des « si dédié » autour du ciel, de l'interface, du joueur | `scenes/dedicated.tscn` : racine `Game`, enfants `World` (données seules) et `Server`, rien d'autre | comme B, mais `World` devient une classe pure, sans `VoxelTerrain` |
| Avantage | peu de fichiers | rien du client n'est chargé ; ce qui manque se voit tout de suite | plus léger, ARM possible (petit ordinateur) |
| Défaut | chaque ajout au client (sons, transports) peut casser le serveur ; du code d'affichage tourne pour rien | il faut déclarer les RPC `receive_*` à un seul endroit commun | `World` est utilisé partout avec son type ; gros remaniement, deux mondes à garder égaux |
| Coût | 1,5 j | 2,5 j | 5 j et plus |

**Choix : B.** Les RPC de Godot passent par le chemin du nœud (`/root/Game`,
`/root/Game/Server`) : il suffit que les chemins et les déclarations soient les
mêmes. L'héritage des `@rpc` est lu dans la source du moteur (§2.4). C reste
possible plus tard, sans rien défaire (question 11).

Repli si B échoue à l'étape 1 : A, avec un test qui refuse tout nœud client
dans l'arbre en mode dédié.

### 3.2 Filtrer ce qui arrive du réseau

| | A. Contrôles dans chaque RPC | **B. Une garde devant Godot ★ + cadences dans les RPC** | C. Pare-feu du système seulement |
|---|---|---|---|
| Voit | des arguments déjà décodés | chaque paquet, **avant** décodage | des paquets UDP, sans savoir à qui |
| Arrête un paquet de 30 Mio | non | oui (avant décodage ; ENet l'a déjà reçu) | en partie |
| Coût | faible | un fichier, un passage GDScript par paquet | hors du jeu, à refaire par chaque hôte |

**Choix : B**, et on donne aussi une règle de pare-feu d'exemple (C) dans la
documentation. La garde est une classe `NetGuard extends
MultiplayerPeerExtension` qui enveloppe `ENetMultiplayerPeer`.

Repli si l'enveloppe en GDScript ne tient pas (étape 1) : A, plus
`server_relay = false`, le délai d'entrée et `MemoryMax` dans le service. Le
risque du gros paquet est alors noté comme connu.

`SceneMultiplayer.auth_callback` est écarté : il couperait la réponse
« version différente » que tout client, même ancien, doit pouvoir lire.

### 3.3 Interface des mods serveur

| | A. Le mod reçoit `GameServer` | **B. Un objet `ModApi` étroit et un bus d'événements ★** | C. Un langage isolé (Lua, WebAssembly) |
|---|---|---|---|
| Puissance | totale | celle qu'on ouvre | celle qu'on ouvre |
| Stabilité | nulle : tout changement interne casse les mods | promesse courte, numérotée, testée | idem |
| Sécurité | aucune | aucune (GDScript peut tout) mais dite clairement | réelle |
| Coût | 0,5 j | 4 j avec le bus | plusieurs semaines, une dépendance native par système |

**Choix : B.** La vraie protection contre un mod malveillant n'est pas dans le
jeu : c'est l'**isolement du service** (utilisateur sans droits, §4.5). C'est
écrit dans l'avertissement. C ne se justifie que si on veut un jour installer
des mods d'inconnus sans les lire.

## 4. Architecture, règles et données
### 4.1 Les fichiers

```
core/game_link.gd                 classe GameLink : tous les receive_* en @rpc, corps vides
core/welcome_link.gd              nœud Welcome : les quatre RPC de l'accueil, figés
core/net_address.gd               « hôte:port », IPv6 entre crochets (pur)
core/player_token.gd              + réponse au défi (HMAC)
scenes/dedicated.tscn             Game (dedicated_game.gd) / World / Server / Welcome
server/dedicated/dedicated_game.gd  démarrage, boucle, arrêt
server/dedicated/server_config.gd   serveur.json (pur)
server/dedicated/console.gd         socket Unix, commandes
server/dedicated/backups.gd         copies, rotation, vérification
server/net_guard.gd               garde réseau (enveloppe d'ENet)
server/rate_limiter.gd            seaux à jetons (pur)
server/access_list.gd             inscrits, invitations, bannis (pur)
server/events/event_bus.gd        bus d'événements (pur)
server/events/mod_events.gd       noms des événements
server/mods/server_mod.gd         classe de base d'un mod
server/mods/mod_api.gd            l'interface versionnée
server/mods/mod_loader.gd         lecture, contrôle, activation
server/mods/core_commands.gd      commandes d'administration (écrites comme un mod)
tools/serveur/                    lanceur, service systemd, exemple de config
tools/server_bench.gd, tools/terrain_match.gd
docs/heberger.md, docs/mods_serveur.md
examples/mods/                    trois mods d'exemple
```

### 4.2 `GameLink` : les RPC à un seul endroit
- `core/game_link.gd` (`class_name GameLink extends Node`) déclare **tous** les
  `receive_*` avec leur annotation `@rpc` et un corps vide.
- `scenes/game.gd` devient `extends GameLink` et redéfinit chaque fonction
  **sans** répéter `@rpc` : une seule source de vérité.
- `dedicated_game.gd extends GameLink` ne redéfinit rien : ces fonctions ne
  sont jamais appelées sur le serveur dédié (aucun joueur 1).
- Aucun nom de RPC ne change : **protocole inchangé** à cette étape. Un test
  compare les deux ensembles (nom, mode, fiabilité, canal).

**Fait au socle commun** (`ordonnancement.md` §4) : ces deux reprises (`GameLink`, et
l'accueil sur son nœud) sont passées juste après le jalon 10, avant tout autre RPC,
pour ne pas rallonger le déplacement ni casser une fois de plus le refus « version
différente ».
L'étape 3 ne garde ici que la scène dédiée et `World` en données seules.

**L'accueil sur son propre nœud (socle commun).** Garder la signature de
`request_hello` ne suffit pas : son numéro bouge dès qu'on ajoute un RPC rangé
avant lui (§2.4). Les quatre RPC que deux versions différentes doivent
comprendre (`request_hello`, `receive_hello`, `request_join`,
`receive_join_refused`) vont donc, sans changer de signature, sur un nœud
`/root/Game/Welcome` présent dans les deux scènes. **Rien ne s'y ajoute jamais**
(testé) : leurs numéros ne bougent plus. Entre une version d'avant le socle et
une version d'après, on lit une dernière fois « L'hôte ne répond pas (version
différente ?) », comme aujourd'hui.

### 4.3 `World` en données seules
`World.setup(seed, edits, data_only := false)`. Avec `data_only` :
- ni générateur, ni mailleur, ni bibliothèque de blocs, ni collisions, ni
  `VoxelTool` : `is_block_loaded` répond toujours non, et `get_block` suit le
  chemin « modifications, sinon seed », exact par construction (test existant :
  chunks générés = `block_at`) ;
- `apply_block_change` n'écrit pas dans `_pending` ; `set_process(false)` ;
- un **cache des blocs générés** : le relief est une fonction pure de la seed,
  et les modifications sont lues **avant** lui ; ce cache n'a donc jamais
  besoin d'être invalidé. Morceaux de 16 × 16 × 16, remplis par colonne à la
  demande (un seul `column()` pour 16 blocs), au plus
  `WS.DATA_CACHE_CHUNKS` (1 024, soit 8 Mio), les plus anciens oubliés.

Le mode normal (solo, hôte joueur) garde exactement le chemin d'aujourd'hui.

### 4.4 Démarrage et configuration
Deux façons de lancer, le même code :

```bash
# Depuis les sources (développement, tests)
godot --headless --path . scenes/dedicated.tscn -- --donnees=/srv/waystone
# Exporté
./waystone-serveur.x86_64 -- --donnees=/srv/waystone
```

- `--donnees=<dossier>` : tout y est (`serveur.json`, `acces.json`, `saves/`,
  `copies/`, `mods/`, `console.sock`). `WorldSave.saves_root` (variable
  statique, `WS.SAVES_DIR` par défaut) reçoit `<dossier>/saves`. Sans
  l'option : `user://serveur/`.
- Dans l'export, `run/main_scene.dedicated_server` désigne la scène dédiée
  (à vérifier, étape 1 ; repli : `scenes/main.gd` y renvoie si
  `OS.has_feature("dedicated_server")`).
- Boucle : `Engine.max_fps = 30`, `physics_ticks_per_second = 20` (tout avance déjà
  selon `delta` ; à revérifier pour les bêtes du jalon 10, testé à 20 et 60).
- `serveur.json` absent : le serveur écrit l'exemple commenté dans la
  documentation, dit quoi faire et s'arrête (code 2). Il ne crée jamais un
  monde par surprise.

```json
{
  "format": 1,
  "nom": "Le hameau du mardi",
  "monde": "hameau",
  "seed": "",
  "regles": "balade", "options": {},
  "port": 24680, "ecoute": "*", "joueurs_max": 8,
  "acces": "liste", "mot_de_passe": "",
  "pause_si_vide": true,
  "message_accueil": "",
  "copies": {"heures": 6, "garder": 8, "garder_jours": 7},
  "mods": [],
  "mods_reglages": {}
}
```

- Clés inconnues **gardées** et signalées une fois. Valeur hors bornes :
  refus de démarrer avec la phrase exacte (« joueurs_max : 40, attendu 1 à
  16 »), jamais une correction silencieuse.
- `seed`, `regles` et `options` ne servent qu'à la **création** du monde, comme
  dans le menu ; ignorés ensuite, avec une ligne d'information si elles diffèrent.
- `options` : clé de règle → valeur (voyage entre pierres du jalon 11, chasse et
  dangers du jalon 15), par les mêmes `WorldRules.option_refusal` et `with_options`
  que le menu (`docs/ordonnancement.md` §3.4) ; une option refusée arrête le démarrage
  avec sa raison. Pour un monde existant : commande `options` (§4.8). Le jalon 14
  ajoute `packs`. Ce plan est la **seule** description de `serveur.json`.
- **Monde *Voyage* d'avant le jalon 10** : le menu pose une question unique
  (« avec ou sans forces ni appétit »), et `settle_body_choice` y répond « avec »
  sans rien dire quand on passe à côté du menu. Le serveur dédié ne tranche pas
  à la place de l'hôte : si `WorldSave.body_choice_due(monde)`, il s'arrête
  (code 2) et demande `--corps=oui` ou `--corps=non`, une seule fois.
- Le mot de passe est en clair dans ce fichier : droits `0600`, vérifiés au
  démarrage (avertissement).
- **Un seul serveur par dossier** : au démarrage, on tente de se connecter à
  `console.sock`. Quelqu'un répond : refus (code 4). Personne : reste d'un
  plantage, on efface et on continue. Un chemin de socket fait 107 octets au
  plus sous Linux : dossier trop profond, refus avec cette raison.

Codes de sortie : 0 arrêt propre ; 1 monde illisible ; 2 configuration ;
3 port occupé ; 4 déjà lancé ; 5 dernière sauvegarde incomplète.

Au démarrage, une ligne par point : version du jeu, protocole, format de
sauvegarde, version du relief, empreinte, monde, règles, port, accès, mods
actifs.

### 4.5 Arrêt propre
Le moteur ne voit pas SIGTERM (§2.4). On ne s'appuie donc jamais dessus.

**Suite d'arrêt** (`dedicated_game.stop(reason, delay)`) :
1. refuser les nouvelles connexions ;
2. prévenir à 60, 30, 10 et 5 s (`receive_message`), sauf arrêt immédiat ;
3. événement `server.stopping` pour les mods ;
4. `save_all()`, qui **renvoie maintenant son erreur** (aujourd'hui elle est
   seulement écrite) ;
5. `receive_join_refused("Le serveur s'est arrêté : …")` à chacun, délai
   `REFUSED_DISCONNECT_DELAY`, fermeture ;
6. effacer le socket, sortir avec 0 ou 5.

**Qui la déclenche :**
- `waystone-ctl arreter [secondes] [raison]` ;
- le **lanceur** `tools/serveur/lancer.sh` : il démarre le serveur, intercepte
  SIGTERM et SIGINT, envoie `arreter 5` à la console, attend la fin (60 s, puis
  tue le jeu). C'est lui que lance systemd, et c'est lui qui rend Ctrl+C sûr.
  Dans un conteneur, il doit être le premier processus ; aucun `Dockerfile`
  n'est livré ;
- un `SIGKILL` ou un plantage : on perd au plus `AUTOSAVE_INTERVAL` (30 s) de
  jeu, les fichiers restent lisibles (`.tmp` puis renommage). C'est déjà le cas
  aujourd'hui ;
- une **coupure de courant** : même perte en général, mais rien ne le garantit.
  Godot ne force pas l'écriture sur le disque (§2.4) : selon le système de
  fichiers, un fichier renommé juste avant peut revenir vide (`.corrompu` gardé,
  contenu perdu). Le guide conseille ext4 avec ses réglages par défaut, qui
  protège ce cas ; la vraie parade est la copie (§4.7).

**Service systemd fourni** (`tools/serveur/waystone.service`) :

```ini
[Service]
User=waystone
ExecStart=/opt/waystone/lancer.sh --donnees=/var/lib/waystone
KillMode=mixed
TimeoutStopSec=90
Restart=on-failure
RestartSec=10
RestartPreventExitStatus=1 2 4
UMask=0077
StateDirectory=waystone
Environment=XDG_DATA_HOME=/var/lib/waystone/godot
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
MemoryMax=1G
LogRateLimitIntervalSec=30
LogRateLimitBurst=500
```

`KillMode=mixed` n'envoie SIGTERM qu'au lanceur, qui arrête le jeu
proprement. Les lignes `Protect…` sont la vraie limite de ce qu'un mod
malveillant peut atteindre.

Le journal du serveur va sur la sortie standard, donc dans `journald`, qui
tourne tout seul. Le fichier `godot.log` de Godot est **désactivé** pour
l'export dédié : il ne tourne qu'au démarrage et grossirait sans fin.

### 4.6 Quand personne n'est là
Avec `pause_si_vide` (★ vrai) et aucun joueur :
- heure du monde, carnet, radeaux, bêtes et corps ne sont pas simulés
  (`_physics_process` rend la main tout de suite) ; `waystone:tick` et `every`
  s'arrêtent aussi, sinon un mod changerait le monde sans témoin ;
- plus de sauvegarde automatique après celle du dernier départ, sauf si une
  commande ou un mod a changé quelque chose ;
- les copies programmées sautent si rien n'a changé depuis la précédente ;
- la console et le réseau restent à l'écoute.

Le premier arrivant reprend le monde à l'heure exacte où il l'a laissé.

### 4.7 Copies, vérification, restauration
`server/dedicated/backups.gd`.
> Depuis, le jeu fait déjà les copies de chaque monde (`server/world_backups.gd`,
> `server/world_guard.gd`) : archive relue, rotation, reflet en mémoire, un seul jeu par
> monde. Ce jalon n'a plus qu'à les commander (raisons `commande` et `mise_a_jour`,
> `garder`, `garder_jours`, `waystone-ctl`) ; la lecture « d'un seul coup » n'a plus lieu
> d'être, et la forme des noms est celle de `WorldBackups`.

- **Cohérence** : `save_all()`, puis lecture de tous les fichiers du monde en
  mémoire **d'un seul coup** sur le fil principal, puis compression dans un fil
  (`ZIPPacker`). Pas de verrou à gérer, pas de copie à moitié ancienne. Visé
  < 50 ms pour 1 000 fichiers ; un vieux monde a un fichier **par chunk
  modifié**, donc des milliers. Au-delà de 200 ms mesurées : lecture dans le
  fil, sauvegardes retenues pendant ce temps.
- Tout le dossier du monde y est, y compris `mods/` et, au jalon 14, `packs/`
  (jusqu'à 16 Mo par copie, à compter dans la place sur le disque).
- Nom : `copies/<monde>/<AAAA-MM-JJTHH-MM-SS>_<raison>.zip` (raisons :
  `auto`, `commande`, `mise_a_jour`), écrit en `.tmp` puis renommé.
- `copie.json` dedans : version du jeu, protocole, format, version du relief,
  empreinte, liste des fichiers avec leur SHA-256.
- **Rotation** : les `garder` dernières, plus une par jour sur
  `garder_jours` jours, plus les 3 dernières `mise_a_jour`. On n'efface une
  ancienne qu'**après** avoir relu la nouvelle.
- `waystone-ctl verifier <copie>` relit l'archive et compare les empreintes.
- **Restaurer** se fait serveur arrêté (`lancer.sh --restaurer=<copie>`) :
  vérifie, renomme le monde actuel en `<monde>.avant-<date>` (jamais
  effacé), extrait, relit `world.json`. Tout chemin de l'archive qui sort du
  dossier du monde est refusé.
- Disque presque plein ou copie en échec : ligne claire dans le journal et dans
  `etat` ; le jeu continue.
- Copie **ailleurs** que sur la machine : hors du jeu, un exemple `rsync` dans
  la documentation. Sans cela, une copie ne protège pas d'un disque mort ; la
  documentation le dit en premier.

Les copies contiennent les preuves d'identité des joueurs : mêmes droits
`0600` que le monde.

### 4.8 Console et commandes
- Socket Unix `console.sock` (droits `0600`) : qui peut l'ouvrir est
  administrateur. **Aucun port d'administration sur le réseau** : à distance,
  on passe par SSH.
- `waystone-ctl <commande>` relance le même binaire en mode client du socket
  (environ une seconde) : aucune dépendance à installer. Sans commande, il
  ouvre une session interactive ; c'est lui qui lit le clavier, jamais le
  serveur (une lecture bloquante empêcherait de s'arrêter).
- Le socket appartient à l'utilisateur du service : on écrit
  `sudo -u waystone waystone-ctl …` (dit dans le guide et par le message d'échec).
- Protocole du socket : une ligne de texte, une réponse, 4 Kio au plus.

| Commande | Effet |
|---|---|
| `aide [commande]` | liste, y compris les commandes des mods |
| `etat` | joueurs, jour, durée, mémoire, temps par image, dernière copie, mods, paquets refusés |
| `joueurs` | connectés (pseudo, durée, adresse) ; `joueurs tous` : fichiers du monde |
| `dire <texte>` | message à tous |
| `expulser <pseudo> [raison]` | ramené au menu avec la raison |
| `bannir <pseudo> [jours] [raison]`, `debannir <pseudo>` | §4.9 |
| `inviter [pseudo] [jours]` | donne un code à usage unique |
| `liste`, `liste ajouter <pseudo>`, `liste retirer <pseudo>`, `liste importer` | inscrits ; `ajouter` seulement pour un pseudo qui a déjà un fichier joueur ; `importer` inscrit tous ceux du monde (§4.9) |
| `options`, `options <clé> <valeur>` | lit ou change une option du monde existant (jalons 11 et 15), avec les refus du menu ; la perte définitive ne s'ajoute jamais après coup |
| `sauver` | sauvegarde tout de suite |
| `copie`, `copies`, `verifier <copie>` | §4.7 |
| `heure [matin\|midi\|soir\|nuit]` | lit ou change l'heure |
| `base retirer <n°>` | retire une base abandonnée (constructions intactes) |
| `mods` | liste, version, état, erreurs |
| `arreter [secondes] [raison]` | §4.5 |

- Elles sont écrites dans `core_commands.gd` avec **la même `ModApi`** que les
  mods. Ce qui leur manque est ajouté à l'interface ou refusé, jamais contourné
  (seules exceptions, marquées : copies, accès et arrêt, réservés au serveur).
- Chaque commande est notée dans le journal avec l'heure.
- Un pseudo est toujours affiché **assaini** : lettres permises seulement, au
  plus 16 caractères.

### 4.9 Qui peut entrer
`acces.json` (écrit en `.tmp` puis renommé, champs inconnus gardés, illisible :
on **refuse tout le monde** et on le dit, on n'ouvre jamais par défaut).

| Mode | Règle |
|---|---|
| `liste` ★ | seuls les inscrits, et les porteurs d'un code d'invitation |
| `mot_de_passe` | tous ceux qui l'ont ; bannis exclus |
| `ouvert` | tout le monde ; bannis exclus ; plafond de nouveaux pseudos par adresse |

- **Code d'invitation** : 10 caractères sans ambiguïté (ni O ni 0), valable 7
  jours, un seul usage, gardé **haché**. Il inscrit le pseudo et sa preuve d'un
  coup : personne ne peut prendre la place d'un pseudo annoncé à l'avance. Un
  code peut être réservé à un pseudo.
- Un inscrit est désigné par la clé de son pseudo (`j_…`) ; son identité est
  prouvée comme aujourd'hui, par la preuve gardée dans son fichier joueur.
- `liste ajouter` refuse un pseudo **sans fichier joueur** : aucune preuve n'est
  encore gardée, donc le premier venu qui connaît le pseudo prendrait la place.
  La réponse propose `inviter <pseudo>`.
- **Ordre des contrôles à l'entrée**, le même pour tous les jalons :
  1. version (protocole, puis relief) ; 2. bannissement ; 3. place libre ;
  4. liste, code ou mot de passe ; 5. accord *Sans retour* (`accepts_end`,
  jalon 15) ; 6. identité (§4.10) ; 7. packs (`content_hash`, jalon 14). Un
  inconnu ne se voit jamais demander sa preuve, ni donner un octet de pack.
- **Un code** est vérifié et **réservé** à la première demande, puis **consommé à
  l'entrée réelle**, quand `world_info` part : l'entrée d'un nouveau se fait en
  deux demandes (trois avec des packs), et une coupure entre elles, ou pendant un
  téléchargement, ne doit pas le brûler. Départ avant : la réservation tombe.
- **Bannir** touche la clé du pseudo et, pour un temps, l'adresse. À dire
  franchement : une identité est gratuite, donc en mode `ouvert` un banni peut
  revenir sous un autre pseudo. **La liste est la vraie protection.**
- Un monde existant posé sur un serveur : `liste importer` inscrit tous les
  pseudos qui ont déjà un fichier joueur (proposé au premier démarrage,
  jamais fait en silence). Il ne lit que `players/*.json`, jamais
  `players/perdus/` (jalon 15).
- **Vie privée** : les adresses ne sont écrites que pour un bannissement
  (effacées au bout de 30 jours par défaut) et dans le journal système. La
  documentation donne à l'hôte une phrase à dire à ses joueurs. Aucune preuve,
  aucun code, aucun mot de passe dans un journal.

### 4.10 Identité : ne plus envoyer le secret à chaque fois
Aujourd'hui la preuve est fixe et passe en clair à chaque entrée (§2.3). On
garde les fichiers joueurs **tels quels** (champ `proof`), et on change
seulement la façon de prouver qu'on la connaît.

1. `receive_hello` gagne `nonce` : 32 octets au hasard, valables pour cette
   connexion et une seule fois.
2. `request_join` porte `answer = HMAC-SHA256(preuve, nonce + ":" + clé du
   pseudo)`, sans la preuve.
3. Pseudo connu : le serveur refait le calcul avec la preuve gardée et compare
   en temps constant. Une écoute du réseau ne donne plus rien de rejouable.
4. Pseudo **nouveau** dans ce monde : le serveur n'a rien à comparer. Il
   renvoie `receive_hello` avec `need_proof: true` et un nouveau `nonce` ; le
   client répond par un second `request_join` avec `proof`. La preuve ne passe
   donc en clair **qu'une fois par monde**.

Les trois signatures protégées ne changent pas : on n'ajoute que des clés.

**Contre un faux serveur** qui annonce l'`uid` d'un autre monde, le client
tient dans son profil la section `[mondes]` : `uid → {nom, adresse, port,
pseudo, dernière visite}`.
- **Premier lancement** : la section est vide alors que le joueur a déjà des
  mondes. On y met l'`uid` de chaque monde de `saves/` (« ici »), puis on y note
  tout monde ouvert en solo ou hébergé. Sans cela, n'importe quel serveur
  pourrait annoncer l'`uid` de **ton** monde et recevoir ta preuve.
- `uid` jamais vu : on entre, on note.
- `uid` connu, même adresse, ou ancienne et nouvelle adresses toutes deux
  privées (réseau de la maison) : rien à dire.
- `uid` connu ailleurs : question avant d'envoyer quoi que ce soit : « Tu
  connais ce monde à l'adresse A. Celle-ci est B. C'est normal si l'hôte a
  déménagé. Continuer ? ».
- `need_proof` pour un monde où l'on est déjà inscrit : même question (cas
  honnête : monde restauré d'une copie plus ancienne que ton inscription).
- **Pas de question connexion ouverte** : les délais d'entrée courent (15 s chez
  le client, 20 s à la garde). Le client ferme la connexion, demande, note la
  réponse et se reconnecte. Une seule fonction (`Session.ask_then_rejoin`),
  créée par le premier des jalons 13, 14 ou 15 construit et reprise par les
  autres. La première `receive_hello` dit déjà tout ce qu'il faut demander :
  **une seule fermeture**, les questions l'une après l'autre dans cet ordre :
  monde connu ailleurs (13), *Sans retour* (15), packs à télécharger (14). Un
  « non » ramène au menu sans poser la suivante.

Règle du profil inchangée : illisible, il n'est jamais écrasé.

**Ce que cela ne couvre pas**, à écrire dans la documentation :
- le contenu des parties n'est pas chiffré ; quelqu'un sur le trajet peut lire la
  première inscription ou modifier le trafic (DTLS : question 6) ;
- un faux serveur qui **relaie en direct** le défi du vrai se fait passer pour toi
  le temps d'une partie, si tu as répondu « Continuer » ;
- un monde d'ami visité **avant** cette version n'est pas dans la liste : la
  première rencontre se fait sans question.

### 4.11 La garde réseau (`NetGuard`)
Une enveloppe autour d'`ENetMultiplayerPeer`, posée par le serveur dédié **et**
par « Héberger ». À chaque `_poll`, elle vide ENet, trie, et ne laisse à Godot
que ce qui passe.

| Contrôle | Limite proposée |
|---|---|
| Taille d'un paquet avant l'entrée | 4 Kio (la demande d'entrée en fait environ 1) |
| Taille d'un paquet après l'entrée | 8 Kio |
| Paquets par joueur | 120 par seconde, réserve 240 (usage normal : moins de 40) |
| Octets par joueur | 32 Kio par seconde, réserve 64 |
| Genre de paquet | appels RPC et chemins de nœuds seulement ; relais, brut, apparition et synchronisation refusés (3 premiers bits de l'octet 0) |
| Connexions en même temps par adresse | 4 (une famille), réglable ; IPv6 compté par /64 |
| Connexions nouvelles par adresse | 20 par minute (une question posée au joueur coûte une connexion de plus) |
| Entrées refusées par adresse | 5 par minute, puis 10 minutes d'attente |
| **Délai pour entrer** | 20 s entre la connexion et une demande d'entrée **acceptée** (le client abandonne à 15 s) ; ensuite, `WS.ARRIVAL_IDLE_TIMEOUT` (20 s) sans demander la suite, monde (§4.13) ou packs (jalon 14) : une seule constante |
| Places | `joueurs_max` + 24 connexions en attente ; au-delà, refus par ENet |

- Dépassement court : le paquet est jeté et compté. Dépassement pendant 3 s, ou
  paquet trop gros : coupure immédiate.
- `server_relay = false`, et `_is_server_relay_supported()` répond non.
- La file d'un joueur qui part est vidée : sinon Godot écrit une erreur par
  paquet restant.
- Un joueur refusé est coupé après `REFUSED_DISCONNECT_DELAY` comme
  aujourd'hui ; il ne compte pas dans `joueurs_max`, qui se vérifie à l'entrée
  (« Le serveur est plein (8 sur 8) »).
- `NetGuard` ne connaît aucune règle du jeu : `GameServer` lui dit seulement
  `mark_entered(peer)`, **dès que la demande est acceptée**, donc avant l'envoi
  du monde : sinon une connexion lente serait coupée à 20 s en plein transfert.
- Entre l'acceptation et `world_info`, le joueur est **« en arrivée »** : il
  occupe une place de `joueurs_max` et son pseudo, une seconde demande d'entrée
  est ignorée (sauf celle qui clôt l'envoi des packs, jalon 14), aucun autre RPC
  que la suite du monde ne lui répond, et tout est oublié s'il se déconnecte ou
  se tait `WS.ARRIVAL_IDLE_TIMEOUT` (20 s).
- L'enveloppe transmet le **canal** et le mode de chaque paquet dans les deux
  sens (`WS.ANIMAL_CHANNEL`, puis celui des packs), et `disconnect_peer`.

Limite honnête : ENet a déjà assemblé le gros paquet en mémoire avant qu'on le
voie (jusqu'à 32 Mio par connexion). Avec 32 connexions, `MemoryMax` et le
redémarrage automatique sont le dernier filet. Une vraie attaque par volume
(DDoS) se traite chez l'hébergeur, pas dans le jeu.

### 4.12 Les cadences
`RateLimiter` (pur) : un seau à jetons par joueur et par action, table
`WS.RPC_LIMITS`. Le contrôle est dans les `request_*`, jamais dans les
`handle_*` : les tests, les mods et le joueur local ne sont pas freinés.
Il se branche dans `GameServer._admit(rpc)`, première ligne de chaque
`request_*`, posée par le socle commun : expéditeur connu, partie en cours, puis
cadence (ici), puis « à terre ou perdu » (`_can_act`, jalon 15). Une seule ligne
par RPC, un seul test qui les parcourt.

Trois cas à part :
- **Casser et poser** (`request_break`, `request_place`) : `_admit` ne reçoit que le
  nom de la demande, donc ne peut pas rendre le bloc. La réponse est dans la
  demande : `_reject(_sender(), pos)` entre `if not _admit(…):` et `return`. Elle
  vaut pour la cadence comme pour « à terre », et un inconnu n'obtient toujours
  rien (`_reject` ne répond qu'à un joueur entré). L'inventaire n'est pas renvoyé :
  le client ne prédit que le bloc. `_test_requests_admitted` exige aujourd'hui un
  simple `return` : l'accepter pour ces deux demandes seulement. À bord (jalon 11),
  rien n'est prédit : le simple `return` suffit.
- **`request_world_part`**, et `request_pack_part` (jalon 14) : l'expéditeur est
  « en arrivée », pas encore dans `players`. `_admit` choisit d'après le nom : ces
  demandes sont admises d'un joueur en arrivée seulement, toutes les autres d'un
  joueur entré seulement. Un inconnu reste refusé partout (`_test_admit`).
- **`request_hello`, `request_join`** : sur le nœud `Welcome`, sans `_admit`. Leur
  cadence se vérifie dans `GameServer._on_hello_requested` et `_on_join_requested`.

| Demandes | Par seconde | Réserve |
|---|---|---|
| `request_break`, `request_place`, et à bord `request_raft_break`, `request_raft_place` (jalon 11) (ensemble) | 8 | 16 |
| `report_position`, `request_raft_input` (chacun) | 15 | 30 |
| `request_hold` | 10 | 20 |
| `request_craft`, `request_set_hotbar` (chacun) | 4 | 8 |
| `request_tend_animal`, `request_hit_animal` (ensemble) | 5 | 10 |
| `request_drive`, `request_stop_driving`, `request_eat` (chacun) | 2 | 4 |
| `request_offer`, `request_base_rename`, `request_base_guest`, `request_set_home` (chacun) | 1 | 5 |
| `request_go_home` | 0,2 | 2 |
| `request_summon_raft` | 0,3 | 2 |
| fonder ou retirer une base (dans `handle_place`, `handle_break`) | 0,1 | 3 |
| `request_emote`, `request_journal`, `request_pistes_done` | contrôle existant, plus 2 | 4 |
| `request_hello`, `request_join` (avant l'entrée) | 1 | 4 |
| `request_world_part` (en arrivée seulement) | 16 | 32 |

- Un RPC `any_peer` **sans** ligne dans la table fait échouer un test : aucun
  futur RPC (transports, sons, modes) ne peut être oublié.
- Casser ou poser trop vite : `_reject` renvoie le vrai bloc, comme pour tout
  refus ; sinon le joueur verrait un trou qui n'existe pas (où : voir plus haut).
  Aucun message.
- Les valeurs sont **au-dessus** de tout usage normal (clic répété : 4,5 par
  seconde ; clics à la main : moins de 10 en rafale, que la réserve absorbe).
  Les outils du jalon 10 n'y changent rien : c'est le serveur qui casse les blocs
  de plus, pour une seule demande.
- Plus de 200 refus de cadence en 10 s : expulsion avec la raison.
- `bases.json` : la première écriture reste immédiate ; les suivantes sont
  regroupées, au plus une toutes les 2 s, et toujours avant un arrêt. Le totem
  (chunks) et sa base (`bases.json`) restent **ensemble** : une écriture de
  chunks pendant l'attente (`WaystoneKeeper.store_now`) écrit aussi `bases.json`.
  Sinon un arrêt brutal laisserait un totem sans base.
  `waystones.json` reste écrit à chaque changement (règle du jalon 9).
- `Nickname.normalize` refuse un texte de plus de 64 caractères **avant**
  tout traitement ; les lettres restent celles d'aujourd'hui (aucun joueur
  existant n'est exclu). Les pseudos qui se ressemblent (« а » cyrillique) :
  un avertissement à l'hôte dans `inviter` et `liste`, pas un refus.

### 4.13 Envoyer moins, et le monde en morceaux
**Joueurs** (`receive_players_state`) : 88 octets par joueur. À 16 joueurs, un
paquet fait 1 424 octets : il dépasse la taille d'un paquet internet
(≈ 1 400) et se coupe en deux. On envoie donc à chaque joueur :
- à 10 Hz ceux à moins de `WS.PLAYER_NEAR_RADIUS` (192 : au-delà de la
  distance d'affichage) ;
- à 1 Hz les autres (la carte les montre).

**Radeaux** (`receive_rafts_state`) : 60 octets chacun, **tous** envoyés à tous
10 fois par seconde, même ceux d'absents. Cent radeaux font 59 Ko/s par
joueur. On envoie : ceux qui ont bougé depuis moins de 1 s et qui sont à moins
de 192 blocs, à 10 Hz ; les autres à tour de rôle, chacun au moins toutes les
5 s (`WS.VEHICLE_IDLE_RESEND`). Le jalon 11 (a3) fait déjà le tri par mouvement,
pour tous les véhicules et avec la même constante : s'il est passé, il ne reste
ici que la distance. Le client ne supprime jamais un radeau absent d'un envoi (déjà vrai,
`scenes/game.gd:333`).

**Le monde à l'arrivée** : toutes les modifications partent en un seul message.
Un million de blocs modifiés font 4 Mo, soit 16 s à 2 Mbit/s : plus que
`JOIN_TIMEOUT` (15 s), le joueur **ne pourrait plus entrer**. On fait :
1. à l'acceptation, le serveur fige la **liste** des chunks modifiés et la coupe en
   parties de 48 Kio au plus avant compression (un chunk plein en fait 16) ;
2. le client **demande** chaque partie, quatre d'avance : `request_world_part(index)`,
   réponse `receive_world_part(index, total, data)`, compressée (Zstandard).
   C'est lui qui donne le rythme : rien ne s'entasse chez l'hôte, et chaque
   partie relance les délais des deux côtés. Il affiche « Le monde arrive…
   60 % ». La taille annoncée est bornée **avant** de décompresser ;
3. un chunk n'est encodé qu'au moment où sa partie est demandée. Tout encoder
   d'un coup, comme aujourd'hui, est une boucle GDScript d'un million de tours :
   de l'ordre de la seconde, serveur figé pour tous (à mesurer) ;
4. les chunks modifiés depuis l'acceptation sont notés et partent dans
   `world_info["edits"]`, qui garde sa forme. **Y compris un chunk revenu à son
   état d'origine** : `ChunkEdits.to_network` ne le liste plus, et l'invité
   garderait l'ancienne version. On l'envoie vide (`encode_chunk` donne « 0
   entrée », que `decode_chunk` comprend déjà comme un effacement) ;
5. le joueur entre dans `players` au moment de `world_info`, comme
   aujourd'hui : aucune modification ne peut se perdre entre les deux.

Un petit monde (une seule partie) garde un seul message, comme aujourd'hui.

**Calcul** : `VehicleManager.step` et `home_position` profitent du cache de
§4.3 sans changer de code.

### 4.14 Le bus d'événements
`server/events/event_bus.gd`, pur, testé seul. Deux sortes d'événements.

**Demandes** (avant l'action) : chaque abonné répond `""` (pas d'avis) ou une
raison ; la première raison gagne, les suivants ne sont pas appelés.

| Clé | Données (copies, valeurs simples) |
|---|---|
| `waystone:block.break?` | `player`, `pos`, `block` |
| `waystone:block.place?` | `player`, `pos`, `block` |
| les deux mêmes, à bord d'un véhicule (jalon 11) | en plus : `vehicle` (`{kind, owner}`) et `cell` ; `pos` est la case du monde à cet instant. Pas d'événement à part : un mod qui interdit de casser l'interdit aussi à bord |
| `waystone:base.create?` | `player`, `pos` |
| `waystone:craft?` | `player`, `recipe`, `times` |
| `waystone:offer?` | `player`, `stone` |
| `waystone:join?` | `player`, `nickname`, `new` |

**Faits** (après l'action) : tous les abonnés sont appelés, la réponse est
ignorée.

| Clé | Quand |
|---|---|
| `waystone:player.joined`, `waystone:player.left` | entrée (après `world_info`), départ |
| `waystone:block.broken`, `waystone:block.placed` | après diffusion |
| `waystone:base.created`, `waystone:base.removed` | |
| `waystone:crafted` | |
| `waystone:stone.relit`, `waystone:mother.lit` | signaux existants `relit`, `mother_lit` |
| `waystone:journal.noted` | signal existant `noted` |
| `waystone:player.fainted` | *Voyage*, signal existant |
| `waystone:day.started`, `waystone:night.started` | |
| `waystone:tick` | une fois par seconde, jamais plus vite |
| `waystone:server.started`, `waystone:server.stopping` | |

**Ordre fixe** des demandes de blocs, dans l'esprit de la règle existante :
1. contrôles du serveur (portée, bloc cassable, voisin solide…), inchangés ;
2. priorité 0 : `WaystoneKeeper.build_refusal` ;
3. priorité 10 : `BaseManager.build_refusal` ou `creation_refusal` ;
4. « inventaire plein » au cassage : `handle_break` le teste aujourd'hui **après**
   les protections ; le mettre avant changerait le message lu dans la base d'un
   autre ;
5. priorité 100 et plus : les mods, dans l'ordre de la configuration.

Les blocs que l'outil casse en plus (jalon 10) passent par la même suite, un par
un, sans message.

Un mod peut donc **interdire en plus**, jamais autoriser ce que le jeu
refuse. Retirer **son propre** totem reste toujours permis : pas de demande.

Les deux protections deviennent de vrais abonnés, avec les données que
reçoivent les mods : c'est la preuve que l'interface suffit. Le comportement
est identique à aujourd'hui (tests existants inchangés). Le bus sert dans tous
les modes ; seuls les mods sont réservés au serveur dédié.

Un refus de mod est toujours expliqué au joueur, même hors de
`_EXPLAINED_PREFIXES`, et porte le nom du mod :
« Refusé : cette parcelle est à Léa (Jardin commun) ».

### 4.15 Les mods serveur
**Un mod** est un dossier `mods/<id>/` avec `mod.json` et `mod.gd` :

```json
{
  "id": "jardin_commun", "nom": "Jardin commun",
  "version": "1.0.0", "api": "1.0", "auteur": "…",
  "description": "Une parcelle où chacun peut planter, personne casser.",
  "reglages": {"rayon": 12}
}
```

```gdscript
extends ServerMod

func _mod_start() -> void:
	api.on_request(ModEvents.BLOCK_BREAK, _may_break)
	api.on(ModEvents.PLAYER_JOINED, _welcome)
	api.add_command("jardin", "Où est le jardin ?", _cmd_garden)

func _may_break(e: Dictionary) -> String:
	return "on ne casse rien au jardin" if _inside(e["pos"]) else ""
```

**Activation** : un dossier posé ne suffit pas. L'`id` doit être dans
`serveur.json` → `mods`. Au premier démarrage avec un mod nouveau ou
**modifié** (empreinte SHA-256 du dossier), le serveur s'arrête (code 2) et
affiche :

> Le mod « Jardin commun » 1.0.0 est nouveau. Un mod serveur est un programme :
> il peut lire et modifier tout ce que l'utilisateur « waystone » peut lire et
> modifier sur cette machine, et communiquer sur le réseau. N'installe que ceux dont tu as lu le code ou
> dont tu connais l'auteur. Pour accepter : `lancer.sh --accepter-mod=jardin_commun`.

L'acceptation est notée dans `mods/acceptes.json`. Un mod mis à jour se
ré-accepte.

**L'interface `ModApi` 1.0**, volontairement petite :

| Groupe | Fonctions |
|---|---|
| Événements | `on_request(clé, fonction)`, `on(clé, fonction)`, `every(secondes, fonction)` (1 s au moins) |
| Commandes | `add_command(nom, aide, fonction(args) -> String)` |
| Joueurs | `players() -> Array[Dictionary]`, `player(clé) -> Dictionary` : clé, pseudo, position, règles, base ; **jamais** la preuve ni l'adresse |
| Messages | `tell(clé, texte)`, `tell_all(texte)` : 200 caractères, texte simple |
| Monde | `block(pos) -> String` (clé texte), `set_block(pos, clé) -> String` (raison ou `""`), `biome(pos)`, `ground(x, z)`, `time()`, `day()` |
| Bases | `base_at(pos) -> Dictionary` |
| Objets | `give(clé joueur, clé objet, nombre) -> int` (ce qui a tenu dans le sac) |
| Données | `data() -> Dictionary`, `save_data()`, `setting(clé, défaut)` |
| Journal | `log(texte)`, `api_version()` |

- `set_block` passe par le serveur (validation, diffusion, `ChunkEdits`) et
  refuse : bloc inconnu, chunk verrouillé, bloc incassable, zone d'une pierre,
  totem (posé ou retiré), **zone de base d'un joueur**, case où se tient un
  joueur, un radeau ou un autre transport ; 64 blocs par image au plus et par mod.
- Tout est désigné par **clé texte** ; aucune fonction ne rend un nœud ou un
  objet du jeu.
- Joueur absent, clé inconnue : réponse vide et une ligne de journal, jamais
  une erreur.

**Version** : `api` = `majeur.mineur`. Même majeur et mineur inférieur ou égal
à celui du jeu : chargé. Sinon : refusé avec la phrase exacte. Ajouter une
fonction : mineur + 1. En changer une : majeur + 1, et l'ancienne reste une
version entière avec un avertissement. Un test fige la liste des fonctions et
des événements (nom, arguments).

**Données** : `saves/<monde>/mods/<id>.json`, écrites avec `_store_json`,
sauvegardées et copiées avec le monde, 1 Mio au plus. Mod absent : fichier
**gardé tel quel**. Illisible : copie `.corrompu`, le mod n'est pas lancé.

**Quand un mod se trompe** : GDScript n'a pas de « try ». Dans l'éditeur et en
`template_debug`, une erreur arrête la fonction et rend `null`. En
`template_release`, elle **n'est pas vue** : la fonction continue sur des valeurs
fausses, ou le serveur plante (§2.4). Les tests, lancés avec l'éditeur, ne le
montreraient pas. Donc :
- le serveur dédié se livre **exporté en `template_debug`** (sans débogueur
  attaché, une erreur n'arrête pas le programme). C'est aussi le seul binaire de
  Voxel Tools déjà compilé pour Linux ; le banc de l'étape 12 mesure ce gabarit.
  `OS.is_debug_build()` faux : les mods ne sont pas chargés, avec la raison ;
- une demande qui ne rend pas un texte compte comme « pas d'avis » et ajoute
  une erreur ;
- un fait, un `every` ou une commande n'ont pas de réponse à contrôler : les
  erreurs se comptent par un `Logger` (`OS.add_logger`), type « script », fichier
  dans le dossier du mod. Il est appelé depuis n'importe quel fil : verrou, et
  rien d'autre qu'un compteur ;
- 10 erreurs en une minute, ou 5 appels de plus de 50 ms : le mod est
  **désactivé** jusqu'au redémarrage, l'hôte est prévenu, le monde continue ;
- **un mod qui boucle sans fin bloque le serveur**, et rien ne peut
  l'interrompre. `waystone-ctl etat` ne répond plus : c'est ainsi qu'on le
  voit. C'est écrit dans la documentation.

**Trois mods d'exemple**, qui sont aussi des tests :
1. `accueil` : message à l'arrivée, rappel des règles du lieu, commande ;
2. `jardin_commun` : une zone où tout le monde plante et où seul celui qui a
   posé un bloc le reprend (données par monde) ;
3. `cadeau_de_saison` : un petit objet à la première venue de chaque mois.

### 4.16 Port, box et adresse
- **UDP 24680** (`WS.DEFAULT_PORT`), un seul port.
- Sur une machine louée : ouvrir le port dans le pare-feu de la machine **et**
  dans celui de l'hébergeur. Commandes `ufw` et `nftables` données.
- À la maison : redirection de port UDP sur la box vers une adresse locale
  fixe. Certaines lignes partagent leur adresse (CGNAT) : la redirection ne
  marche pas ; solutions gratuites décrites : IPv6, ou un réseau privé entre
  amis. Aucune n'est supposée ni imposée.
- **UPnP** (ouverture automatique) : non dans ce jalon (question 7).
- `NetAddress` comprend `hôte`, `hôte:port`, `[2001:db8::1]:24680` et
  `2001:db8::1` ; messages clairs pour un port hors de 1 à 65535.
- Le serveur dit au démarrage sur quoi il écoute. Il **ne peut pas** savoir
  s'il est joignable du dehors : la documentation explique le test à faire
  depuis un autre réseau.
- Échec de connexion : aujourd'hui un seul message ; il citera l'adresse et le
  port essayés, et les trois causes habituelles.

### 4.17 Mettre à jour
1. `waystone-ctl arreter 60 "mise à jour"` ;
2. `lancer.sh --copie=mise_a_jour` ;
3. remplacer le programme (l'ancien reste à côté, `waystone-<version>/`, lien
   `courant`) ;
4. démarrer.

- **Version différente** : le refus clair est écrit des deux côtés, mais il ne
  s'affiche que si aucun RPC n'a été ajouté entre les deux versions (§2.4). Le
  nœud `Welcome` (§4.2) le rend sûr à partir du socle commun. Tous
  les joueurs doivent mettre à jour en même temps que le serveur ; on n'essaie
  pas d'accepter deux protocoles.
- Au démarrage, si le format ou la version du relief du monde sont plus
  **anciens** que ceux du programme et qu'aucune copie `mise_a_jour` n'existe
  depuis la dernière partie : le serveur la fait lui-même avant d'ouvrir.
- Si `WORLDGEN_VERSION` a changé : il s'arrête (code 2) et demande
  `--accepter-relief`, car le relief change autour des constructions de tout le
  monde. Personne n'est là pour lire un avertissement.
- **Revenir en arrière** : les formats plus récents sont gardés tels quels
  (règle existante), mais la voie sûre est de restaurer la copie.
- `config/version` est ajouté à `project.godot`, affiché dans le menu et envoyé
  dans `receive_hello` : « le serveur est en 0.13.2, toi en 0.13.1 ».

### 4.18 Sauvegardes et compatibilité

| Cas | Ce qui se passe |
|---|---|
| Monde solo ou hébergé d'avant ce jalon | s'ouvre sans conversion ; `SAVE_FORMAT_VERSION` inchangé |
| Le même monde déplacé sur un serveur | l'hôte y retrouve son personnage : la preuve dépend du jeton et de l'`uid`, tous deux inchangés |
| Monde *Voyage* d'avant le jalon 10, jamais rouvert depuis | le serveur s'arrête et demande `--corps=oui\|non` (§4.4) |
| Monde d'avant les pseudos (`hote.json`) | seul le joueur local peut le reprendre (`game_server.gd:269`) : l'ouvrir une fois en solo avant ; signalé au démarrage |
| Fichier joueur avec `token` au lieu de `proof` | toujours lu (`server_player.gd:134`) |
| Monde ramené du serveur en solo | s'ouvre ; le dossier `mods/` du monde est ignoré et gardé |
| `serveur.json`, `acces.json`, `acceptes.json` avec des champs inconnus | gardés |
| `world.json` | aucune clé nouvelle ; ni accès, ni mods, ni adresses n'y entrent |
| Version plus ancienne du jeu qui rouvre le monde | rien à perdre : aucun champ nouveau dans le monde |

### 4.19 Réseau : récapitulatif

| Changement | Étape | Protocole |
|---|---|---|
| `GameLink` (mêmes RPC, déclarés ailleurs) | socle | inchangé |
| Nœud `Welcome` : les quatre RPC de l'accueil changent de nœud, signatures intactes | socle | **+1** |
| `receive_hello` : `game_version`, `server_name`, `access`, `nonce` ; `request_join` : `invite`, `password_answer` | 6 | **+1** |
| `receive_hello` : `need_proof` ; `request_join` : `answer`, `proof` seulement à la demande | 7 | **+1** |
| Garde et cadences (aucun message changé) | 8 | inchangé |
| `request_world_part`, `receive_world_part` ; états des joueurs et des radeaux partiels | 9 | **+1** |
| Mods, copies, console | 5, 10, 11 | inchangé |

- `request_hello`, `receive_hello`, `request_join` : signatures intactes.
- Le refus de version est lu **avant** toute clé nouvelle, des deux côtés.
- `receive_animals_state` garde son canal (`WS.ANIMAL_CHANNEL`).
- `password_answer` = HMAC du nonce par le SHA-256 du mot de passe : il ne
  passe pas en clair, mais un mot de passe court reste devinable par qui
  écoute (d'où l'invitation, ★).

### 4.20 Constantes (`WS`)
`GUARD_*` (tailles, débits, délais, connexions par adresse), `RPC_LIMITS`,
`RPC_ABUSE_MAX`, `DEDICATED_FPS`, `DEDICATED_PHYSICS_RATE`,
`DEDICATED_MAX_PLAYERS` (16), `DATA_CACHE_CHUNKS`, `PLAYER_NEAR_RADIUS`,
`PLAYER_FAR_RATE`, `VEHICLE_IDLE_RESEND` (jalon 11), `ARRIVAL_IDLE_TIMEOUT`, `WORLD_PART_BYTES`, `WORLD_PART_WINDOW`, `INVITE_LENGTH`,
`INVITE_DAYS`, `BAN_ADDRESS_DAYS`, `STORE_NOW_INTERVAL`, `MOD_API_MAJOR`,
`MOD_API_MINOR`, `MOD_*` (limites), `CONSOLE_MAX_BYTES`.

Les constantes propres au dédié vont dans `server/dedicated/ded.gd` si
`core/constants.gd` est très disputé au moment de la construction (§14).

## 5. Performances

Tout ce tableau est **estimé** ; `tools/server_bench.gd` (étape 12) mesure.
Les budgets des jalons 10, 11 et 12 sont écrits pour **8 joueurs**
(`WS.MAX_PLAYERS`). Les 16 de `DEDICATED_MAX_PLAYERS` sont un plafond **à
mériter** : l'étape 12 rejoue à 16 les bancs des bêtes, des véhicules et du son ;
si l'un d'eux déborde, le plafond redescend.

| Poste | Estimation | Parade |
|---|---|---|
| Boucle à vide, en pause | proche de 0 % d'un cœur à 30 images/s | `max_fps`, pause |
| Réseau, 8 joueurs groupés | 7 Ko/s de positions par joueur, plus 1 à 6 Ko/s de bêtes ; 0,5 à 1 Mbit/s en tout | — |
| Réseau, 16 joueurs groupés, sans filtre | 14 Ko/s par joueur, 1,8 Mbit/s en tout, paquets coupés | filtre §4.13 : 2 à 3 fois moins si les joueurs sont dispersés |
| 100 radeaux au repos, 8 joueurs | 59 Ko/s par joueur aujourd'hui | moins de 2 Ko/s après §4.13 |
| Radeau en virage | 252 lectures de blocs par pas ; 2,5 à 4 ms sans voxel chargé si une lecture coûte 10 à 16 µs | cache §4.3 ; 20 pas par seconde au lieu de 60 |
| Retour à la base | jusqu'à environ 1 000 lectures, 10 à 20 ms d'un coup | cache ; cadence |
| Garde réseau | 40 paquets/s par joueur en entrée, environ 40 en sortie : 1 300 passages GDScript par seconde à 16 joueurs, moins de 1 % d'un cœur | — |
| Bêtes (jalon 10) | 1 ms en moyenne par image, 3 ms au 95e centile (cible du jalon 10) | déjà mesuré par `animal_bench.gd` |
| Sauvegarde automatique | quelques fichiers, plus un par joueur | sautée si rien n'a changé |
| Mémoire | 80 à 120 Mo pour Godot sans affichage ; 70 à 100 octets par bloc modifié (1 million : environ 100 Mo) ; cache 8 Mo | bench à 0, 100 000 et 1 000 000 de blocs |

**Cibles** (porte de décision de l'étape 12), sur un cœur ordinaire de machine
louée, 8 joueurs synthétiques répartis, 4 radeaux en mouvement, bêtes
éveillées :
- pas de simulation : moyenne ≤ 5 ms, 95e centile ≤ 15 ms (sur 50 ms) ;
- mémoire ≤ 400 Mo avec 100 000 blocs modifiés ;
- débit sortant ≤ 1 Mbit/s ;
- 24 h de marche : mémoire stable à 5 % près.

Si une cible est manquée : baisser `joueurs_max` par défaut, puis envoyer les
positions à 5 Hz au lieu de 10 ; **jamais** réduire un contrôle du serveur.

**Machine conseillée**, à confirmer par le bench : 1 cœur et 1 Go pour 8
joueurs ; 2 cœurs et 2 Go pour 16 ; 2 Go de disque ; Linux x86_64 avec SSE4.2.
Une vieille machine à la maison suffit.

## 6. Tests
### 6.1 Où les écrire
Un fichier à part, `tests/run_server_tests.gd`, lancé par `tools/run_tests.sh`
à la suite de l'autre. `run_tests.gd` (13 582 lignes) est modifié par tous les
jalons : on n'y touche que pour les règles qui y sont déjà.

### 6.2 Un test par règle
**Scène et monde (étape 3)**
- `game.gd` et `dedicated_game.gd` déclarent exactement les mêmes RPC (nom,
  mode, fiabilité, canal, appel local).
- L'arbre du serveur dédié ne contient ni caméra, ni lumière, ni `CanvasLayer`,
  ni `VoxelViewer`, ni joueur local.
- `World` en données seules rend les mêmes blocs que `World` normal sur 5 000
  positions (bord, arbres, charbon, eau, blocs modifiés, bloc inconnu).
- Le cache respecte son plafond et une modification passe avant lui.
- `_pending` reste vide en données seules.
- Heure, carnet, radeaux et bêtes immobiles quand le serveur est vide ; reprise
  à la même heure.
- `serveur.json` : chaque champ hors bornes est refusé avec sa phrase ; champs
  inconnus gardés ; absent : aucun monde créé.
- `--donnees` : rien n'est écrit dans `user://saves`.
- Monde *Voyage* sans `body_offered` : arrêt code 2, `world.json` inchangé à
  l'octet ; avec `--corps=non`, le réglage est écrit une fois.

**Arrêt et console (étape 4)**
- Deux serveurs sur le même dossier : le second refuse (code 4) ; un socket
  orphelin est repris.
- Arrêt : ordre des étapes, sauvegarde faite, code 5 si l'écriture échoue.
- Ligne trop longue, commande inconnue, texte vide : réponse claire.

**Bus (étape 5)**
- Ordre : pierre, base, puis mods ; la première raison gagne ; les suivants
  ne sont pas appelés.
- Un mod ne peut pas autoriser ce que le jeu refuse.
- Un abonné qui rend `null` : pas d'avis, une erreur comptée.
- Tous les tests de protection des jalons 5 et 9 passent sans être modifiés.

**Accès (étape 6)**
- Chaque mode : inscrit, non inscrit, banni, code bon, périmé, déjà utilisé,
  réservé à un autre pseudo.
- `acces.json` illisible : tout le monde refusé, rien réécrit.
- Code bon, puis coupure avant la fin de l'entrée : il sert encore ; après
  l'entrée, plus jamais. `liste ajouter` d'un pseudo sans fichier : refusé.
- **Accueil entre deux versions** : `Welcome` déclare exactement quatre RPC ; un
  client d'essai dont `Server` et `Game` ont un RPC de plus, rangé en premier,
  reçoit bien le refus avec les deux numéros, dans les deux sens.
- Le code n'est jamais écrit en clair ; ni preuve ni code dans les journaux
  (recherche dans la sortie du test).
- Pseudo refusé avec des retours à la ligne : une seule ligne de journal.

**Identité (étape 7)**
- Bonne réponse acceptée ; réponse rejouée avec un autre `nonce` refusée ;
  réponse d'un autre pseudo refusée.
- Pseudo connu : la preuve n'est jamais demandée.
- Fichier joueur du jalon 3 (`token`) : accepté.
- Client : `uid` connu à une autre adresse publique : question posée, rien
  envoyé avant la réponse, connexion fermée pendant la question ; adresses
  privées : pas de question ; `uid` d'un monde de `saves/` annoncé par un
  serveur distant au premier lancement : question.

**Garde et cadences (étape 8)**
- Paquet trop gros, trop de paquets, genre interdit : jeté ou coupé, compté.
- Connexion muette coupée au délai ; un joueur déjà entré ne l'est pas, un
  joueur en arrivée ne l'est que s'il se tait 20 s ; sa place est rendue.
- Les canaux 0, 1 et 2 traversent l'enveloppe sans être mélangés.
- 8 connexions muettes n'empêchent pas un joueur d'entrer.
- Chaque RPC `any_peer` a une ligne dans `RPC_LIMITS`.
- Casser à 4,5 par seconde pendant 5 minutes : aucun refus. À 50 par seconde :
  refus, et le vrai bloc renvoyé.
- Le joueur local n'est jamais freiné.
- Totem posé et retiré 100 fois : au plus une écriture toutes les 2 s, et la
  dernière version sur le disque à l'arrêt. Chunks écrits par une pierre pendant
  l'attente : `bases.json` écrit avec.

**Diffusion (étape 9)**
- Joueur proche à 10 Hz, lointain à 1 Hz, tous présents en 1 s.
- Radeau au repos : dernière position juste reçue en 5 s au plus.
- Monde de 300 000 modifications reçu en morceaux égal à l'original, avec des
  blocs changés pendant l'envoi, dont un chunk **revenu à son état d'origine**.
- Partie hors bornes, taille annoncée trop grande : refusée sans décompresser.

**Copies (étape 10)**
- Copie puis restauration : dossier identique octet par octet.
- Archive abîmée ou qui sort de son dossier : refusée.
- La rotation garde les bonnes et n'efface rien si la nouvelle est illisible.

**Mods (étape 11)**
- Liste figée des fonctions et des événements de l'interface.
- Mod d'un majeur différent, `mod.json` faux, `id` avec `/` ou `..` : refusé.
- Mod nouveau ou modifié : non lancé sans acceptation.
- Données d'un mod absent : gardées telles quelles.
- Mod qui se trompe 10 fois, dans une demande, un fait et un `every` : désactivé,
  le serveur continue. À refaire **sur le programme exporté**, pas seulement dans
  l'éditeur.
- `set_block` refuse zone de pierre, base d'un joueur, totem, bloc inconnu, chunk
  verrouillé, case occupée par un joueur.
- Les trois mods d'exemple marchent.

### 6.3 Tests réseau (`tools/run_net_test.sh`)
Les scénarios existants ne changent pas. On ajoute :
1. **dédié** : la vraie scène dédiée dans un processus (dossier temporaire),
   **deux** clients avec un code chacun. Ils se voient, cassent, posent,
   fondent une base ; une commande passe par le socket ; arrêt par la console ;
   le monde sauvegardé contient tout ; code de sortie 0.
2. **retour** : même dossier relancé, les clients reviennent **sans** code.
3. **SIGTERM** : `kill -TERM` sur le lanceur, sauvegarde faite.
4. **hostile** (`tests/net_abuse.gd`) : connexions muettes, paquets de 1 Mio,
   octets au hasard, 1 000 demandes par seconde, faux pseudo de 100 000
   lettres, pendant qu'un client honnête joue : il n'est ni ralenti (un bloc
   cassé en moins de 300 ms) ni coupé. Les lignes `ERROR:` du moteur sont
   attendues dans **ce seul** scénario, et comptées (plafond).

### 6.4 À la main
- Mac (ARM) et serveur Linux x86_64 : une heure de jeu, relief compris.
- Depuis un autre réseau (partage de connexion d'un téléphone).
- 24 h de marche avec un client synthétique qui va et vient.
- Débrancher la machine pendant la partie, relancer : le monde s'ouvre, ou une
  copie le rend.

## 7. Captures

Le serveur n'affiche rien ; les captures montrent ce que voit le joueur
(`tools/screenshot.gd`, `--seed=123`).

| Nom | Contenu |
|---|---|
| `13a_rejoindre` | menu : adresse avec port, champ code, serveurs récents si gardés |
| `13b_refus_liste`, `13b2_refus_plein`, `13b3_refus_version` | menu avec la raison |
| `13c_monde_deplace` | question « tu connais ce monde à une autre adresse » |
| `13d_arrivee_morceaux` | « Le monde arrive… 60 % » |
| `13e_arret_annonce` | message d'arrêt en jeu |
| `13f_refus_mod` | refus portant le nom du mod |
| `13g_accueil_mod` | message d'accueil du mod d'exemple |

Textes joints au commit (pas des images) : journal de démarrage, sortie de
`etat`, de `aide`, avertissement d'un mod nouveau, sortie du bench.

## 8. Étapes

Un commit chacune, message en français, `tools/run_tests.sh` et
`tools/run_net_test.sh` verts, jeu jouable en solo et à plusieurs après chaque
étape.

| # | Commit | Fichiers | Protocole | Durée |
|---|---|---|---|---|
| 1 | « Jalon 13 : vérifier le relief entre machines et les paris techniques » | `tools/terrain_match.gd`, essais jetables hors dépôt | = | 1 j |
| 2 | « Jalon 13 : rejoindre une adresse avec son port » | `core/net_address.gd`, `scenes/main.gd`, `scenes/main.tscn`, tests | = | 0,5 j |
| 3 | « Jalon 13 : un serveur sans joueur » | `scenes/game.gd`, `scenes/dedicated.tscn`, `server/dedicated/dedicated_game.gd`, `server_config.gd`, `world/world.gd`, `server/world_save.gd`, `server/game_server.gd` (pause, `save_all` rend son erreur) | = | 2 j, plus 0,5 au socle |
| 4 | « Jalon 13 : export Linux, console locale et arrêt propre » | `export_presets.cfg`, `project.godot`, `server/dedicated/console.gd`, `tools/serveur/*`, `.gitignore`, `tools/run_net_test.sh` | = | 2 j |
| 5 | « Jalon 13 : bus d'événements, les protections en premiers abonnés » | `server/events/*`, `server/game_server.gd`, `server/waystone_keeper.gd`, `server/base_manager.gd` | = | 1 j |
| 6 | « Jalon 13 : invitations, liste, bannis et commandes » | `scenes/dedicated.tscn`, `server/access_list.gd`, `server/mods/mod_api.gd` (première partie), `core_commands.gd`, `server/game_server.gd`, `scenes/game.gd`, `scenes/main.*`, `core/session.gd` | **+1** | 1,75 j, plus 0,5 au socle |
| 7 | « Jalon 13 : prouver son identité sans envoyer son secret » | `core/player_token.gd`, `server/game_server.gd`, `server/server_player.gd`, `scenes/game.gd`, `core/session.gd` (section `[mondes]`, question puis reconnexion) | **+1** | 1,75 j |
| 8 | « Jalon 13 : garde réseau et cadences » | `server/net_guard.gd`, `server/rate_limiter.gd`, `core/session.gd`, `core/constants.gd`, `core/nickname.gd`, `server/game_server.gd` (dans `_admit`), `tests/net_abuse.gd` | = | 2,25 j, plus 0,25 au socle |
| 9 | « Jalon 13 : envoyer moins, et le monde en morceaux » | `server/game_server.gd`, `core/game_link.gd`, `scenes/game.gd`, `world/chunk_edits.gd`, `server/vehicle_manager.gd` | **+1** | 2 j |
| 10 | « Jalon 13 : copies, restauration et mise à jour » | `server/dedicated/backups.gd`, `tools/serveur/lancer.sh`, `core_commands.gd` | = | 1,5 j |
| 11 | « Jalon 13 : mods serveur, interface 1.0 » | `server/mods/*`, `examples/mods/*`, `docs/mods_serveur.md` | = | 3 j |
| 12 | « Jalon 13 : banc, longue durée et guide d'hébergement » | `tools/server_bench.gd`, `docs/heberger.md`, corrections | = | 1,5 j |
| 13 | « Jalon 13 : documentation et captures » | `CLAUDE.md`, `docs/cadrage.md` §8, `README.md`, `tools/screenshot.gd` | = | 0,5 j |

**Total : 22 j** (environ 4,5 semaines), dont 1,25 j passés d'avance dans le
socle commun ; environ 17 j avec tous les sacrifices du §10. À l'étape 4, la console ne connaît que `etat`, `dire`,
`sauver` et `arreter` ; l'étape 6 les réécrit avec `ModApi`. **Aucun serveur
n'est ouvert à des inconnus avant l'étape 8** (garde et cadences).

**Porte de décision de l'étape 1.** Quatre paris, chacun avec son repli :
1. *Relief identique Mac ARM / Linux x86_64* : `terrain_match.gd` calcule
   **toutes** les colonnes (2 048 × 2 048 = 4,2 millions ; hauteur, contrée, bloc
   du dessus) de 5 seeds, avec un condensé par carré de 16 × 16 ; on compare les
   deux fichiers. Un échantillon ne suffit pas : zéro écart sur 200 000 colonnes
   laisse encore possibles une soixantaine de colonnes fausses par monde.
   **Égal** : on continue. **Différent** : relever chaque colonne et sa distance au
   seuil le plus proche (partie entière de la hauteur, limite de contrée, bloc du
   dessus), puis :
   - ★ **écarts rares et tous collés à un seuil** (le cas attendu : les machines
     ne diffèrent qu'aux derniers chiffres) : le serveur fait foi pour ces seules
     colonnes. Il calcule une fois, dans un fil, la liste des **colonnes
     fragiles** du monde (à moins de cent fois le plus grand écart mesuré d'un
     seuil), la garde sur le disque et l'envoie à l'arrivée avec le monde.
     `WorldShape` la reçoit à sa construction, en lecture seule (objet
     `WorldShapeExtras`, commun avec les éléments générés du jalon 14 : un seul
     paramètre, jamais deux), et `column()` la regarde en premier : arbres, charbon et bêtes suivent, puisqu'ils partent
     tous de `column()`. Ni `WORLDGEN_VERSION`, ni un bloc des mondes existants ne
     change. 2 à 3 j de plus ; taille et coût à mesurer ;
   - **écarts nombreux** : le secours déjà prévu par le `README.md`, le serveur
     envoie le terrain (1 à 2 semaines).

   **Écarté : refaire le bruit en entiers.** Ce ne serait plus le même bruit, donc
   plus la même île : bases enterrées ou en l'air dans **tous** les mondes
   existants, pierres de chemin à reprendre par une fondation (règle du jalon 9),
   et une génération bien plus lente en GDScript (13 couches par colonne).
   Arrondir le résultat ne corrige rien : cela déplace le seuil. On ne livre pas
   un serveur Linux pour des joueurs sur Mac sans cette réponse.
2. *Garde en GDScript* : un petit client traverse l'enveloppe. Repli §3.2.
3. *RPC hérités* : deux scènes différentes, mêmes chemins. Repli §3.1.
4. *Export* : exporter le serveur Linux en `template_debug` (§4.15), avec le
   binaire de Voxel Tools déjà compilé, et le lancer. Repli : livrer « Godot +
   sources », chemin que les tests réseau empruntent déjà. On vérifie au passage
   qu'un script hors de `res://` se charge une fois exporté, et qu'une erreur dans
   ce script est comptée sans arrêter le programme.

## 9. Critères d'acceptation

1. Sur une machine Linux x86_64 **sans écran**, en suivant `docs/heberger.md`
   sans autre aide, un monde est joignable en moins de 30 minutes.
2. Deux joueurs sur Mac jouent une heure sur ce serveur : aucun écart de
   terrain, aucune ligne `ERROR:`.
3. Un monde créé en solo, déplacé sur le serveur, rend à son propriétaire son
   sac, son carnet et sa base ; ramené en solo, il s'ouvre aussi.
4. `systemctl stop`, `kill -TERM` sur le lanceur et Ctrl+C sauvegardent : le
   dernier bloc posé est là au redémarrage.
5. `kill -9` : au plus 30 s perdues, le monde s'ouvre.
6. Serveur vide pendant une nuit : même jour, même heure au retour, processeur
   proche de zéro.
7. Un inconnu sans code n'entre pas ; avec un code il entre une fois ; le code
   ne sert plus à un autre.
8. Le scénario hostile n'empêche pas un joueur honnête de jouer.
9. Une capture du trafic d'une seconde entrée ne contient pas la preuve.
10. Restaurer la copie d'hier prend moins de 5 minutes et garde le monde
    d'aujourd'hui à côté.
11. Une version différente est refusée avec les deux numéros, dans les deux sens,
    **même si un RPC a été ajouté entre les deux** (à partir du socle commun).
12. Les trois mods d'exemple s'installent en suivant `docs/mods_serveur.md` ; un
    mod en erreur n'arrête pas le monde.
13. Aucune ligne de code de mod n'est présente dans ce que reçoit un joueur
    (vérifié sur la capture du trafic et par lecture des RPC).
14. Les cibles du §5 sont tenues, ou l'écart est écrit avec sa parade.
15. Solo et « Héberger » : tests existants verts sans être affaiblis.

## 10. Ordre de sacrifice

Du premier au dernier retiré :
1. serveurs récents dans le menu ;
2. mod d'exemple `cadeau_de_saison` ;
3. modes `mot_de_passe` et `ouvert` (il reste la liste) : 0,5 j ;
4. `verifier` et rotation par jour (il reste « garder les N dernières ») :
   0,5 j ;
5. filtre des joueurs lointains (les radeaux restent filtrés) : 0,5 j ;
6. monde en morceaux (il reste compressé, en un message) : 1 j, à noter comme
   limite à environ 1 million de blocs ;
7. code d'invitation : 0,5 j. Il reste le mot de passe (à garder alors, sacrifice
   3) : inscrire un pseudo neuf à la main ne prouve pas qui l'utilise (§4.9) ;
8. mods d'autrui : garder le bus et les commandes, publier l'interface plus
   tard : 2,5 j.

**Jamais sacrifiés** : étape 1, arrêt propre, garde et cadences, défi
d'identité, copie avant mise à jour, avertissement des mods.

## 11. Risques et parades

| Risque | Gravité | Parade |
|---|---|---|
| Relief différent entre Mac et Linux | haute | étape 1, avant tout, sur des mondes entiers ; repli qui ne touche pas aux mondes existants |
| Serveur en `template_debug` plus lent | moyenne | c'est lui que le banc mesure ; sans mods, un `template_release` reste possible plus tard |
| Erreur de mod invisible dans un export `release` | haute | mods refusés hors `template_debug` ; test sur le programme exporté |
| `game_server.gd` modifié par les jalons 10 et 11 en même temps | haute | fichiers neufs d'abord, branchements après (§14) |
| Une cadence trop basse gêne un joueur honnête | moyenne | réserves larges, compteurs dans `etat`, test « 5 minutes de casse » |
| La garde jette un paquet légitime d'un futur jalon | moyenne | limite de taille testée contre la plus grande demande réelle ; `RPC_LIMITS` obligatoire |
| Mod malveillant | haute | jamais activé sans acceptation, avertissement, service isolé, pas de copie vers les joueurs |
| Mod en boucle infinie | moyenne | non évitable en GDScript ; dit clairement ; `SIGKILL` par systemd après 90 s |
| L'interface devient une charge | moyenne | petite, numérotée, figée par un test ; ce qui n'y est pas n'est pas promis |
| Copie seulement sur le même disque | haute | dit en premier dans la documentation, exemple `rsync` |
| Fuite de mémoire sur plusieurs jours | moyenne | essai de 24 h ; `MemoryMax` ; redémarrage propre hebdomadaire possible |
| Données personnelles (adresses) | moyenne | durée courte, écrites au minimum, phrase pour les joueurs |

## 12. Questions à trancher

**Tranché le 22 décembre 2026 : les choix ★ sont retenus**
(`docs/ordonnancement.md` §9).

Chacune a une recommandation ★ : on construit avec elle sans attendre.

1. **Où tournera le premier serveur ?** ★ sur une machine Linux déjà là, ou
   une vieille machine à la maison (gratuit) ; le guide couvre aussi une
   machine louée. Rien n'est loué sans ton accord. *Importance : haute.*
2. **Qui peut entrer par défaut ?** ★ liste et codes d'invitation / mot de
   passe / ouvert à tous. *Haute.*
3. **Si le relief diffère entre Mac et Linux :** ★ le serveur envoie les quelques
   colonnes où les machines hésitent, sans rien changer aux mondes existants (2 à
   3 j) / il envoie tout le terrain (1 à 2 semaines) / serveur sur Mac seulement.
   Ne se pose que si l'étape 1 trouve un écart. *Haute.*
4. **Le temps s'arrête quand le serveur est vide :** ★ oui, réglable / non.
   *Moyenne.*
5. **Combien de joueurs ?** ★ 8 par défaut, 16 au plus, à confirmer par le
   banc / viser plus. *Moyenne.*
6. **Chiffrer les échanges (DTLS) ?** ★ pas maintenant : certificats à gérer
   par chaque hôte, refus de version moins clair ; le défi d'identité couvre le
   vol de personnage / oui, 2 à 3 j. *Moyenne.*
7. **Ouvrir la box toute seule (UPnP) ?** ★ non : peu fiable, et ouvre un port
   sans que l'hôte le voie ; un guide à la place / oui pour « Héberger ».
   *Basse.*
8. **Administrer depuis le jeu ?** ★ non, terminal seulement : aucune porte
   d'administration sur le réseau / un rôle « gardien » avec expulser et
   prévenir, plus tard. *Moyenne.*
9. **Mods aussi en solo et chez « Héberger » ?** ★ serveur dédié seulement
   pour commencer / oui, avec le même avertissement dans le menu. *Basse.*
10. **Licence de l'interface et des exemples de mods ?** ★ exemples et
    documentation sous licence libre très permissive (MIT), jeu inchangé ;
    chacun choisit la licence de son mod / décider au jalon 14. *Moyenne.*
11. **Serveur sur ARM** (petit ordinateur, certaines machines louées) **?** ★
    pas dans ce jalon : Voxel Tools à compiler et relief à revérifier / oui,
    2 à 3 j. *Basse.*
12. **Que fait-on des bases abandonnées ?** ★ rien d'automatique, commande
    `base retirer` pour l'hôte / libérées après N mois. *Basse.*

## 13. Règles à ajouter à `CLAUDE.md`

- **Serveur dédié (jalon 13)** : `scenes/dedicated.tscn` (racine `Game`, enfants
  `World`, `Server` et `Welcome`, rien du client), `World` en données seules
  (`data_only` : ni maillage, ni collision, ni voxel chargé). Aucun code de
  `server/` ne suppose un joueur 1, un voxel chargé, une fenêtre ou `Session`.
- **RPC serveur vers client** : déclarés une seule fois, dans
  `core/game_link.gd` ; `scenes/game.gd` les redéfinit sans répéter `@rpc`.
- **Accueil entre versions** : `request_hello`, `receive_hello`, `request_join`
  et `receive_join_refused` sont seuls sur le nœud `Game/Welcome`
  (`core/welcome_link.gd`). Ne jamais y ajouter un RPC : Godot numérote ceux d'un
  nœud par ordre alphabétique, un nouveau décalerait les autres et le refus
  « version différente » n'arriverait plus. Tout le reste va sur `Game` ou
  `Game/Server`.
- **RPC client vers serveur** : tout nouveau `request_*` a sa ligne dans
  `WS.RPC_LIMITS` (testé). La cadence se contrôle dans `request_*`, jamais dans
  `handle_*`. Un refus de cadence sur un bloc renvoie le vrai bloc.
- **Joueurs inconnus** : ne jamais lire, écrire sur le disque ou calculer
  longtemps à la demande d'un client sans borne ni cadence. Une longueur se
  vérifie avant tout traitement. Un pseudo est assaini avant d'aller dans un
  journal. Ni preuve, ni code, ni mot de passe dans un journal.
- **Identité** : la preuve ne passe qu'à la première entrée dans un monde,
  quand le serveur la demande (`need_proof`) ; ensuite, réponse au défi. Une
  question au joueur se pose toujours connexion fermée (`Session.ask_then_rejoin`).
- **Arrêt** : Godot ne voit pas SIGTERM. Toujours passer par la console
  (`waystone-ctl arreter`) ou le lanceur.
- **Chemins** : les sauvegardes passent par `WorldSave.world_dir`, jamais par
  `WS.SAVES_DIR` directement.
- **Bus d'événements** : toute interdiction de casser, poser ou fonder est un
  abonné, dans l'ordre pierre, base, mods. Un mod interdit en plus, il
  n'autorise jamais.
- **Interface des mods** (`ModApi`) : ajouter = mineur + 1 ; changer ou retirer
  = majeur + 1. Clés texte et copies seulement, jamais un nœud. Les commandes
  d'administration s'écrivent avec elle. Aucun code de mod ne part chez un
  joueur. Le serveur dédié s'exporte en `template_debug` : ailleurs, les erreurs
  de GDScript ne sont pas détectées.
- **Relief** : après tout changement de `world_shape.gd`, relancer
  `tools/terrain_match.gd` (mondes entiers) sur Mac et sur Linux.

La règle « Bases » existante est complétée : « … par le bus, qui appelle
`WaystoneKeeper.build_refusal` puis `BaseManager.build_refusal` ».

## 14. Construire en parallèle
### 14.1 Fichiers partagés touchés

| Fichier | Étapes | Ampleur | Conflit probable avec |
|---|---|---|---|
| `server/game_server.gd` | 3, 5, 6, 7, 8, 9 | **forte** : accueil, une ligne par RPC, diffusion, casser et poser | jalon 10 (étapes 3 à 11), jalon 11 |
| `scenes/game.tscn` | socle | un nœud (`Welcome`) | faible |
| `scenes/game.gd` | 3, 6, 7, 9 | **forte** : accueil, morceaux (les `@rpc` sont déjà déplacés, au socle) | jalons 10, 11, 12 |
| `core/constants.gd` | 6, 8, 9 | un bloc à la fin ; `PROTOCOL_VERSION` | tous |
| `core/session.gd` | 6, 7, 8 | moyenne | jalon 10 étape 3 |
| `world/world.gd` | 3 | moyenne | jalon 12 (étape 4 : signal `block_replaced`, émis **avant** `block_changed` ; à garder dans la version récrite, y compris avec `data_only`) |
| `server/world_save.gd` | 3 | une variable | jalon 14 |
| `server/vehicle_manager.gd` | 9 | choix des radeaux à envoyer | **jalon 11** |
| `server/server_player.gd`, `world/chunk_edits.gd` | 7, 9 | faible | jalon 10 |
| `server/base_manager.gd`, `server/waystone_keeper.gd` | 5 | faible | jalon 11 (pierre de passage) |
| `scenes/main.gd`, `scenes/main.tscn` | 2, 6, 7 | moyenne | jalons 12 (volume), 14 (packs) |
| `project.godot` | 4 | version, scène dédiée, journal | jalon 10 seulement (action `eat`, son étape 7) ; les jalons 11, 12, 14 et 15 n'y touchent pas |
| `tests/run_tests.gd` | — | seulement des tests figés à ajuster | tous ; d'où le fichier à part (§6.1) |
| `tests/net_peer.gd`, `tools/run_net_test.sh` | 4, 6, 8, 9 | scénarios ajoutés | jalon 10 |
| `tools/screenshot.gd` | 13 | captures ajoutées | tous |
| `content/waystone/carnet.json`, `core/blocks.gd` | — | **aucune** | — |

### 14.2 Dépendances avec les autres jalons

| Jalon | Lien |
|---|---|
| **10** | fort : mêmes fichiers. Le registre d'objets (`give`), l'envoi par zone et `session_overrides` sont utilisés ici. Les étapes 3 à 11 de ce plan demandent un jalon 10 fini, ou au moins ses étapes 3 à 7 |
| **11** | moyen : le filtre des radeaux (étape 9) doit porter sur **tous** les transports. Celui qui passe en second reprend le travail du premier. Une seule cadence au repos, 5 s dans les deux plans (`WS.VEHICLE_IDLE_RESEND`) ; un arrêt est toujours envoyé tout de suite. Ses 16 `request_*` ont chacun leur ligne dans `RPC_LIMITS`, casser et poser à bord partageant le seau de casser et poser ; construire à bord émet les **mêmes** événements qu'à terre, avec `vehicle` en plus (§4.14). Une carte ou une île nouvelle change le relief : relancer `terrain_match.gd` |
| **12** | faible : le serveur dédié n'a pas de son, et le 12 n'ajoute aucun RPC. Trois points de contact : `block_replaced` dans `world/world.gd` (étape 3), les 4 à 6 appels de son dans `scenes/game.gd`, le bouton « Son… » du menu |
| **14** | l'envoi des packs suit le même modèle (l'invité demande chaque morceau) et passe la garde comme « en arrivée » : seulement après les contrôles d'accès (§4.9), avec le même `WS.ARRIVAL_IDLE_TIMEOUT` et le même régulateur de débit. `serveur.json` gagne `packs`, lu à la création du monde |
| **15** | ses options (chasse, dangers, sans retour) passent par `serveur.json` → `options` et la commande `options` (§4.4, §4.8), aux mêmes contrôles que le menu ; accord de *Sans retour* par `Session.ask_then_rejoin` ; ses RPC dans `RPC_LIMITS` ; sa « pause en solo » est refusée sur un serveur dédié, même avec un seul joueur |

### 14.3 Faisable avant la fin du jalon 10
Dans une branche ou un dossier de travail à part, **fichiers neufs
seulement**, sans rien brancher :

| Morceau | Fichiers | Attention |
|---|---|---|
| Étape 1 en entier | `tools/terrain_match.gd`, essais | lancer Godot quand aucun banc ne tourne ; il faut un Mac ARM |
| Étape 2 | `core/net_address.gd` ; branchement dans `scenes/main.gd`, que le jalon 10 ne touche plus après son étape 2 | petit commit indépendant, utile tout de suite |
| Moitié pure des étapes 4 à 8 | `server_config.gd`, `access_list.gd`, `rate_limiter.gd`, `event_bus.gd`, `net_guard.gd`, réponse au défi | testés par `run_server_tests.gd` |
| Étape 10 (cœur) | `backups.gd` | ne lit que des dossiers |
| Étape 11 (cœur) | `mod_loader.gd`, `server_mod.gd`, exemples | l'interface se fige après le jalon 10 (objets) |
| Documentation | `docs/heberger.md`, `docs/mods_serveur.md` | brouillon |

Cela représente environ **7 j sur 22**. Le reste (branchements dans
`game_server.gd` et `scenes/game.gd`, protocole, cadences des RPC du
jalon 10) attend.

### 14.4 Si deux jalons avancent ensemble
- Le déplacement de tous les `@rpc` dans `GameLink` est au socle commun, fait
  **d'un coup**, quand aucun autre chantier n'est ouvert. Après lui, un RPC ajouté dans
  `scenes/game.gd` seulement fait échouer un test qui dit où l'écrire.
- Protocole : chaque commit prend la valeur courante + 1 au moment de la
  fusion.
- Une seule machine de mesure : un banc à la fois.

## Hors périmètre

| Sujet | Où |
|---|---|
| Envoi de contenu (blocs, textures, sons) aux invités | jalon 14, qui le porte dans le cadrage §8 (`but_personnage_mods.md` §4.6 le plaçait ici) |
| Chat, rôles en jeu, liste publique de serveurs, comptes | pas décidé |
| Plusieurs mondes dans un seul processus | non : un processus par monde |
| Journal de tous les blocs et « annuler les actions de X » | à concevoir si le mode `ouvert` sert vraiment ; d'ici là, les copies |
| Contrôle du vol et des murs par le serveur | les positions restent bornées en vitesse, pas en collision ; à revoir au jalon 15 |
| Serveur sous Windows | non testé ; pas de socket Unix |
| Code de mod chez les joueurs | jamais dans ce jalon |
